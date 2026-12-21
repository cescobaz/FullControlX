//! fcx-web-zig: fcxd over HTTP, with fcxd embedded as a Zig library.
//!
//!   GET /<password>/     -> the web UI (trackpad, keyboard, tools, info)
//!   GET /<password>/info -> the system_info response, exactly as fcxd
//!                 writes it for `[0,"system_info"]` (without the NUL).
//!   GET /<password>/ws   -> WebSocket mirroring fcxd's stdin/stdout
//!                 protocol: each text (or binary) message holds one or
//!                 more requests (`[id,"cmd",...params]`, NUL-separated;
//!                 the trailing NUL is optional), and every response comes
//!                 back as its own text message.
//!
//! Any other path, a wrong password included, is a plain 404. The password
//! comes from --password, else $FCX_PASSWORD, else is generated at start.
//! Host and port likewise: --host, else $FCX_HOST, else 127.0.0.1;
//! --port, else $FCX_PORT, else 4043.
//!
//! One fcxd instance (App) is shared by all connections; see App.zig and
//! FifoMutex.zig for how access is serialized.
const std = @import("std");
const Io = std.Io;
const net = Io.net;
const http = std.http;
const Allocator = std.mem.Allocator;
const App = @import("App.zig");
const Password = @import("Password.zig");

const log = std.log.scoped(.web);

/// The web UI (ui/, built by Vite into one self-contained HTML file), or a
/// placeholder page when built with -Dui=false. See build.zig.
const ui_index_html = @embedFile("ui_index_html");

const default_host = "127.0.0.1";
const default_port: u16 = 4043;

/// Socket buffer sizes. The read buffer also caps the HTTP head size and
/// the size of one WebSocket message.
const read_buffer_len = 64 * 1024;
const write_buffer_len = 16 * 1024;

const password_env = "FCX_PASSWORD";
const host_env = "FCX_HOST";
const port_env = "FCX_PORT";

const usage =
    \\Usage: fcx-web-zig [--host ADDR] [--port PORT] [--password PW]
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
    \\
;

const Options = struct {
    host: ?[]const u8 = null,
    port: ?u16 = null,
    password: ?[]const u8 = null,
};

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
        } else {
            return error.UnknownArgument;
        }
    }
    return opts;
}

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

    var app: App = undefined;
    app.init(gpa);
    defer app.deinit();
    const ctx: Ctx = .{ .app = &app, .io = io, .gpa = gpa, .password = &password };

    const address = net.IpAddress.parse(host, port) catch {
        log.err("invalid host address: {s}", .{host});
        std.process.exit(2);
    };
    var server = try address.listen(io, .{ .reuse_address = true });
    defer server.deinit(io);
    log.info("listening on {s}:{d}", .{ host, port });
    log.info("web UI:    http://{s}:{d}/{s}/", .{ host, port, password.text });
    log.info("info:      http://{s}:{d}/{s}/info", .{ host, port, password.text });
    log.info("websocket: ws://{s}:{d}/{s}/ws", .{ host, port, password.text });

    var group: Io.Group = .init;
    defer group.cancel(io);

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
        var out: std.ArrayList(u8) = .empty;
        defer out.deinit(gpa);
        try app.exec(io, gpa, "[0,\"system_info\"]\x00", &out);
        var it = App.frames(out.items);
        const json = it.next() orelse return error.NoResponse;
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

fn respondText(request: *http.Server.Request, status: http.Status, body: []const u8) !void {
    try request.respond(body, .{
        .status = status,
        .extra_headers = &.{.{ .name = "content-type", .value = "text/plain; charset=utf-8" }},
    });
}

/// The WebSocket loop: read a message, run its requests on the shared
/// fcxd, send back one text message per response. Returns when the client
/// closes or the connection fails.
fn serveWebSocket(app: *App, io: Io, gpa: Allocator, ws: *http.Server.WebSocket) void {
    var input: std.ArrayList(u8) = .empty;
    defer input.deinit(gpa);
    var out: std.ArrayList(u8) = .empty;
    defer out.deinit(gpa);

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

        // Copy out of the socket buffer and make sure the input ends with a
        // NUL, so no partial frame is left in the shared parser.
        input.clearRetainingCapacity();
        out.clearRetainingCapacity();
        input.appendSlice(gpa, message.data) catch return;
        if (input.items.len == 0 or input.items[input.items.len - 1] != 0)
            input.append(gpa, 0) catch return;

        app.exec(io, gpa, input.items, &out) catch |err| {
            log.err("exec failed: {s}", .{@errorName(err)});
            return;
        };

        var it = App.frames(out.items);
        var sent: usize = 0;
        while (it.next()) |json| : (sent += 1)
            ws.writeMessageUnflushed(json, .text) catch return;
        if (sent > 0) ws.flush() catch return;
    }
}

test {
    _ = @import("FifoMutex.zig");
    _ = App;
    _ = Password;
}

test "parseArgs" {
    const d = try parseArgs(&.{"fcx-web-zig"});
    try std.testing.expect(d.host == null);
    try std.testing.expect(d.port == null);

    const o = try parseArgs(&.{ "fcx-web-zig", "-H", "0.0.0.0", "--port", "9000" });
    try std.testing.expectEqualStrings("0.0.0.0", o.host.?);
    try std.testing.expectEqual(@as(u16, 9000), o.port.?);
    try std.testing.expect(o.password == null);

    const pw = try parseArgs(&.{ "fcx-web-zig", "--password", "abc" });
    try std.testing.expectEqualStrings("abc", pw.password.?);

    try std.testing.expectError(error.BadPort, parseArgs(&.{ "x", "-p", "70000" }));
    try std.testing.expectError(error.MissingValue, parseArgs(&.{ "x", "-p" }));
    try std.testing.expectError(error.UnknownArgument, parseArgs(&.{ "x", "--nope" }));
}
