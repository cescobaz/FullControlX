//! FullControlX-web: FullControlX over HTTP, on FullControlX-lib (the devices) and
//! FullControlX-lib-json (the JSON wire format).
//!
//!   GET /<password>/     -> the web UI (trackpad, keyboard, tools, info)
//!   GET /<password>/info -> the JSON response to `[0,"system_info"]`.
//!   GET /<password>/ws   -> WebSocket for the JSON requests: each text
//!                 (or binary) message holds one request
//!                 (`[id,"cmd",...params]`), and its response comes back as
//!                 one text message.
//!
//! Any other path, a wrong password included, is a plain 404. The password
//! comes from --password, else $FCX_PASSWORD, else is generated at start.
//! Host and port likewise: --host, else $FCX_HOST, else 127.0.0.1;
//! --port, else $FCX_PORT, else 4043.
//!
//! With --exit-on-stdin-eof the server exits when its stdin reaches end of
//! file: a parent app passes a pipe it never writes to, and the kernel closes
//! it when the parent dies, even from SIGKILL or a crash.
//!
//! One App (the devices) is shared by all connections; see App.zig and
//! FifoMutex.zig for how access is serialized.
const std = @import("std");
const builtin = @import("builtin");
const Io = std.Io;
const net = Io.net;
const http = std.http;
const Allocator = std.mem.Allocator;
const fcx_json = @import("FullControlX-lib-json");
const App = @import("App.zig");
const Password = @import("Password.zig");

const log = std.log.scoped(.web);

/// The web UI (ui/, built by Vite into one self-contained HTML file), or a
/// placeholder page when built with -Dui=false. See build.zig.
const ui_index_html = @embedFile("ui_index_html");

/// Where to listen without flags or environment: this computer only.
const default_host = "127.0.0.1";
const default_port: u16 = 4043;

/// Socket buffer sizes. The read buffer also caps the HTTP head size and
/// the size of one WebSocket message.
const read_buffer_len = 64 * 1024;
const write_buffer_len = 16 * 1024;

/// Environment variables, used when the flag is not given.
const password_env = "FCX_PASSWORD";
const host_env = "FCX_HOST";
const port_env = "FCX_PORT";

/// The --help text.
const usage =
    \\Usage: FullControlX-web [--host ADDR] [--port PORT] [--password PW]
    \\                        [--exit-on-stdin-eof]
    \\
    \\  -H, --host ADDR      address to listen on (0.0.0.0 to accept other
    \\                       devices on the network). Default: $FCX_HOST,
    \\                       else 127.0.0.1.
    \\  -p, --port PORT      port to listen on. Default: $FCX_PORT,
    \\                       else 4043.
    \\  -P, --password PW    URL password: routes are /PW/info and /PW/ws.
    \\                       Letters, digits and - . _ ~ only. Default:
    \\                       $FCX_PASSWORD, else a random one, printed
    \\                       at start.
    \\  --exit-on-stdin-eof   exit when stdin reaches end of file, so a parent
    \\                       that passes a pipe stops the server by dying.
    \\
;

/// The command line flags. Null: not given.
const Options = struct {
    host: ?[]const u8 = null,
    port: ?u16 = null,
    password: ?[]const u8 = null,
    /// Exit when stdin reaches end of file: see `watchStdin`.
    exit_on_stdin_eof: bool = false,
};

/// Reads the flags, skipping the program name. `error.Help` when help is
/// asked for.
fn parseArgs(args: []const [:0]const u8) !Options {
    var opts: Options = .{};
    var i: usize = 1;
    while (i < args.len) : (i += 1) {
        const arg = args[i];
        if (std.mem.eql(u8, arg, "-h") or std.mem.eql(u8, arg, "--help")) {
            return error.Help;
        } else if (std.mem.eql(u8, arg, "-H") or std.mem.eql(u8, arg, "--host")) {
            i += 1;
            if (i >= args.len) return error.MissingValue;
            opts.host = args[i];
        } else if (std.mem.eql(u8, arg, "-p") or std.mem.eql(u8, arg, "--port")) {
            i += 1;
            if (i >= args.len) return error.MissingValue;
            opts.port = std.fmt.parseInt(u16, args[i], 10) catch return error.BadPort;
        } else if (std.mem.eql(u8, arg, "-P") or std.mem.eql(u8, arg, "--password")) {
            i += 1;
            if (i >= args.len) return error.MissingValue;
            opts.password = args[i];
        } else if (std.mem.eql(u8, arg, "--exit-on-stdin-eof")) {
            opts.exit_on_stdin_eof = true;
        } else {
            return error.UnknownArgument;
        }
    }
    return opts;
}

/// Reads the settings, creates the devices, and serves until the process is
/// stopped. Bad settings exit with status 2.
pub fn main(init: std.process.Init) !void {
    const io = init.io;
    const gpa = init.gpa;

    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const opts = parseArgs(args) catch |err| {
        if (err != error.Help) log.err("bad arguments: {s}", .{@errorName(err)});
        std.debug.print("{s}", .{usage});
        std.process.exit(if (err == error.Help) 0 else 2);
    };

    const host: []const u8 = opts.host orelse init.environ_map.get(host_env) orelse default_host;
    const port: u16 = opts.port orelse if (init.environ_map.get(port_env)) |text|
        std.fmt.parseInt(u16, text, 10) catch {
            log.err("invalid ${s}: {s}", .{ port_env, text });
            std.process.exit(2);
        }
    else
        default_port;

    var generated: [Password.generated_len]u8 = undefined;
    const password = if (opts.password orelse init.environ_map.get(password_env)) |text|
        Password.fromText(text) catch {
            log.err("invalid password: use letters, digits and - . _ ~ only", .{});
            std.process.exit(2);
        }
    else
        try Password.generate(io, &generated);

    var app: App = .init();
    defer app.deinit();
    const ctx: Ctx = .{ .app = &app, .io = io, .gpa = gpa, .password = &password };

    const address = net.IpAddress.parse(host, port) catch {
        log.err("invalid host address: {s}", .{host});
        std.process.exit(2);
    };
    // POSIX needs this to restart right after a stop. On Windows it would let
    // two servers take the same port, instead of failing here.
    var server = try address.listen(io, .{ .reuse_address = builtin.os.tag != .windows });
    defer server.deinit(io);
    log.info("listening on {s}:{d}", .{ host, port });
    log.info("web UI:    http://{s}:{d}/{s}/", .{ host, port, password.text });
    log.info("info:      http://{s}:{d}/{s}/info", .{ host, port, password.text });
    log.info("websocket: ws://{s}:{d}/{s}/ws", .{ host, port, password.text });

    var group: Io.Group = .init;
    defer group.cancel(io);

    if (opts.exit_on_stdin_eof) {
        group.concurrent(io, watchStdin, .{io}) catch |err| {
            log.err("cannot watch stdin: {s}", .{@errorName(err)});
            std.process.exit(1);
        };
    }

    while (true) {
        const stream = server.accept(io) catch |err| switch (err) {
            error.Canceled => return,
            else => {
                log.warn("accept failed: {s}", .{@errorName(err)});
                continue;
            },
        };
        // One task per connection. `concurrent`, not `async`: a connection
        // blocks on its socket for its whole life.
        group.concurrent(io, serveConnection, .{ &ctx, stream }) catch |err| {
            log.warn("dropping connection: {s}", .{@errorName(err)});
            stream.close(io);
        };
    }
}

/// Reads and drops stdin until it ends, then exits the process. The parent
/// app holds the write end of a pipe and never closes it: end of file means
/// the parent is gone, however it died. A read error exits too: without
/// stdin the server cannot tell that the parent is alive.
fn watchStdin(io: Io) Io.Cancelable!void {
    const stdin: Io.File = .stdin();
    var buf: [256]u8 = undefined;
    while (true) {
        _ = stdin.readStreaming(io, &.{&buf}) catch |err| switch (err) {
            error.Canceled => return error.Canceled,
            error.EndOfStream => {
                log.info("stdin closed: the parent is gone, exiting", .{});
                std.process.exit(0);
            },
            else => {
                log.err("stdin read failed: {s}, exiting", .{@errorName(err)});
                std.process.exit(1);
            },
        };
    }
}

/// What every connection task needs. Lives in main for the whole run.
const Ctx = struct {
    app: *App,
    io: Io,
    gpa: Allocator,
    password: *const Password,
};

/// Serves HTTP requests on one connection until it closes, or hands it over
/// to the WebSocket loop on an upgrade.
fn serveConnection(ctx: *const Ctx, stream: net.Stream) void {
    const io = ctx.io;
    const gpa = ctx.gpa;
    defer stream.close(io);

    const read_buffer = gpa.alloc(u8, read_buffer_len) catch return;
    defer gpa.free(read_buffer);
    const write_buffer = gpa.alloc(u8, write_buffer_len) catch return;
    defer gpa.free(write_buffer);

    var stream_reader = stream.reader(io, read_buffer);
    var stream_writer = stream.writer(io, write_buffer);
    var server = http.Server.init(&stream_reader.interface, &stream_writer.interface);

    while (true) {
        var request = server.receiveHead() catch |err| {
            if (err != error.HttpConnectionClosing) log.debug("receive head: {s}", .{@errorName(err)});
            return;
        };
        const keep_going = handleRequest(ctx, &request) catch |err| {
            log.debug("request failed: {s}", .{@errorName(err)});
            return;
        };
        if (!keep_going) return;
    }
}

/// Returns false when the connection must not serve another request.
fn handleRequest(ctx: *const Ctx, request: *http.Server.Request) !bool {
    const app = ctx.app;
    const io = ctx.io;
    const gpa = ctx.gpa;
    const target = request.head.target;
    const full_path = target[0 .. std.mem.indexOfScalar(u8, target, '?') orelse target.len];
    // Wrong or missing password: same 404 as any unknown path.
    const path = ctx.password.route(full_path) orelse {
        // `/<password>` without the slash: the page's relative URLs (ws,
        // info) need the slash, so send the browser there.
        if (full_path.len > 1 and ctx.password.matches(full_path[1..])) {
            var location_buf: [Password.max_len + 2]u8 = undefined;
            const location = std.fmt.bufPrint(&location_buf, "{s}/", .{full_path}) catch unreachable;
            try request.respond("", .{
                .status = .moved_permanently,
                .extra_headers = &.{.{ .name = "location", .value = location }},
            });
            return true;
        }
        try respondText(request, .not_found, "not found\n");
        return true;
    };

    if (std.mem.eql(u8, path, "/")) {
        if (request.head.method != .GET and request.head.method != .HEAD) {
            try respondText(request, .method_not_allowed, "method not allowed\n");
            return true;
        }
        try request.respond(ui_index_html, .{
            .extra_headers = &.{
                .{ .name = "content-type", .value = "text/html; charset=utf-8" },
                .{ .name = "cache-control", .value = "no-cache" },
                // The URL holds the password: never leak it to linked sites.
                .{ .name = "referrer-policy", .value = "no-referrer" },
            },
        });
        return true;
    }

    if (std.mem.eql(u8, path, "/ws")) {
        switch (request.upgradeRequested()) {
            .websocket => |maybe_key| {
                const key = maybe_key orelse {
                    try respondText(request, .bad_request, "missing Sec-WebSocket-Key\n");
                    return false;
                };
                var ws = try request.respondWebSocket(.{ .key = key });
                try ws.flush();
                serveWebSocket(app, io, gpa, &ws);
                return false; // the connection belonged to the WebSocket
            },
            .other, .none => {
                try respondText(request, .bad_request, "expected a WebSocket upgrade\n");
                return true;
            },
        }
    }

    if (std.mem.eql(u8, path, "/info")) {
        if (request.head.method != .GET and request.head.method != .HEAD) {
            try respondText(request, .method_not_allowed, "method not allowed\n");
            return true;
        }
        var arena = std.heap.ArenaAllocator.init(gpa);
        defer arena.deinit();
        const a = arena.allocator();
        const response = try app.run(io, a, .{ .id = 0, .payload = .system_info });
        const json = try fcx_json.response.stringifyAlloc(a, response);
        try request.respond(json, .{
            .extra_headers = &.{
                .{ .name = "content-type", .value = "application/json" },
                .{ .name = "cache-control", .value = "no-store" },
            },
        });
        return true;
    }

    try respondText(request, .not_found, "not found\n");
    return true;
}

/// Answers with a plain text body.
fn respondText(request: *http.Server.Request, status: http.Status, body: []const u8) !void {
    try request.respond(body, .{
        .status = status,
        .extra_headers = &.{.{ .name = "content-type", .value = "text/plain; charset=utf-8" }},
    });
}

/// The WebSocket loop: read a message, run its request on the shared
/// devices, send back the response as one text message. Returns when the
/// client closes or the connection fails.
fn serveWebSocket(app: *App, io: Io, gpa: Allocator, ws: *http.Server.WebSocket) void {
    // Per message: the parsed request and the response JSON. Reset after
    // each message, keeping its memory.
    var arena = std.heap.ArenaAllocator.init(gpa);
    defer arena.deinit();

    while (true) {
        const message = ws.readSmallMessage() catch |err| {
            switch (err) {
                // Echo the close frame back, as RFC 6455 asks.
                error.ConnectionClose => ws.writeMessage("", .connection_close) catch {},
                error.EndOfStream => {},
                else => log.debug("websocket read: {s}", .{@errorName(err)}),
            }
            return;
        };
        switch (message.opcode) {
            .ping => {
                ws.writeMessage(message.data, .pong) catch return;
                continue;
            },
            .text, .binary => {},
            else => continue,
        }

        defer _ = arena.reset(.retain_capacity);
        const json = app.runJson(io, arena.allocator(), message.data) catch |err| {
            log.err("request failed: {s}", .{@errorName(err)});
            return;
        };
        ws.writeMessage(json, .text) catch return;
    }
}

test {
    _ = @import("FifoMutex.zig");
    _ = App;
    _ = Password;
}

test "parseArgs" {
    const d = try parseArgs(&.{"FullControlX-web"});
    try std.testing.expect(d.host == null);
    try std.testing.expect(d.port == null);

    const o = try parseArgs(&.{ "FullControlX-web", "-H", "0.0.0.0", "--port", "9000" });
    try std.testing.expectEqualStrings("0.0.0.0", o.host.?);
    try std.testing.expectEqual(@as(u16, 9000), o.port.?);
    try std.testing.expect(o.password == null);
    try std.testing.expect(!o.exit_on_stdin_eof);

    const e = try parseArgs(&.{ "FullControlX-web", "--exit-on-stdin-eof" });
    try std.testing.expect(e.exit_on_stdin_eof);

    const pw = try parseArgs(&.{ "FullControlX-web", "--password", "abc" });
    try std.testing.expectEqualStrings("abc", pw.password.?);

    try std.testing.expectError(error.BadPort, parseArgs(&.{ "x", "-p", "70000" }));
    try std.testing.expectError(error.MissingValue, parseArgs(&.{ "x", "-p" }));
    try std.testing.expectError(error.UnknownArgument, parseArgs(&.{ "x", "--nope" }));
}
