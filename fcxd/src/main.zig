//! Linux entry point. Unlike macOS (which keeps an ObjC main.m and reaches the
//! Zig pipeline over the C ABI in RunnerC.zig), Linux drives the Runner
//! directly: main is Zig, so it imports Runner and calls it natively.
//!
//! fcx_app (C) owns the locale setup, IO fds, buffer and the mouse/keyboard
//! devices; the runner borrows app.mouse / app.keyboard.
const std = @import("std");
const Runner = @import("Runner.zig");

const c = @import("c");

/// Runner write callback: ctx points at the output fd.
fn writeResponse(ctx: *anyopaque, bytes: []const u8) void {
    const fd: *const c_int = @ptrCast(@alignCast(ctx));
    // @intCast: MinGW's write() takes an unsigned int count, POSIX a size_t.
    _ = c.write(fd.*, bytes.ptr, @intCast(bytes.len));
}

pub fn main(init: std.process.Init.Minimal) !void {
    // C-style argv for fcx_app_init. toSlice() decodes Windows' UTF-16 args
    // into UTF-8; on POSIX it just wraps the existing pointers.
    var args_arena = std.heap.ArenaAllocator.init(std.heap.c_allocator);
    defer args_arena.deinit();
    const aa = args_arena.allocator();
    const args = try init.args.toSlice(aa);
    const argv = try aa.alloc([*c]u8, args.len + 1);
    for (args, 0..) |arg, i| argv[i] = @constCast(arg.ptr);
    argv[args.len] = null;

    const app = c.fcx_app_init(@intCast(args.len), argv.ptr) orelse return error.AppInitFailed;
    defer c.fcx_app_free(app);

    var runner = Runner.init(std.heap.c_allocator, app.*.mouse, app.*.keyboard);
    defer runner.deinit();

    while (true) {
        const r = c.read(app.*.input, app.*.buffer, @intCast(app.*.buffer_size));
        if (r == 0) {
            std.log.info("input ends, terminating", .{});
            break;
        }
        if (r < 0) {
            std.log.err("read from input failed", .{});
            std.process.exit(1);
        }
        const chunk = app.*.buffer[0..@intCast(r)];
        runner.handle(chunk, writeResponse, &app.*.output) catch |err| {
            std.log.err("runner handle error: {}", .{err});
            std.process.exit(1);
        };
    }
}
