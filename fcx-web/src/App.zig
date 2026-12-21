//! The one fcxd instance the whole server shares: the input devices and the
//! Runner driving them, behind a FIFO lock. Every HTTP request and WebSocket
//! message goes through `exec`, so commands run one at a time, in the order
//! they reached the lock.
//!
//! Only the command itself runs under the lock. Its responses are copied
//! into the caller's buffer and sent after the lock is released, so a slow
//! client never holds up the others.
const std = @import("std");
const Io = std.Io;
const Allocator = std.mem.Allocator;
const fcxd = @import("fcxd");
const FifoMutex = @import("FifoMutex.zig");

const App = @This();

mutex: FifoMutex = .init,
devices: fcxd.Devices,
runner: fcxd.Runner,

/// Initializes in place: the Runner keeps pointers to `devices`.
/// `gpa` must be thread-safe; the Runner uses it only under the lock.
pub fn init(app: *App, gpa: Allocator) void {
    app.* = .{ .devices = fcxd.Devices.init(), .runner = undefined };
    app.runner = app.devices.runner(gpa);
}

pub fn deinit(app: *App) void {
    app.runner.deinit();
    app.devices.deinit();
}

/// Runs NUL-framed requests (the fcxd stdin protocol) and appends each
/// response to `out`, NUL-terminated (the fcxd stdout protocol).
///
/// `input` should end on a frame boundary (a NUL). Bytes after the last NUL
/// stay in the shared parser and would be glued onto the next caller's
/// input, so callers always terminate their input.
pub fn exec(app: *App, io: Io, gpa: Allocator, input: []const u8, out: *std.ArrayList(u8)) !void {
    var sink: Sink = .{ .gpa = gpa, .out = out };
    app.mutex.lock(io);
    defer app.mutex.unlock(io);
    try app.runner.handle(input, Sink.write, &sink);
    if (sink.failed) return error.OutOfMemory;
}

/// Runner write callback: copies response bytes out of the Runner's arena,
/// which is reset when `handle` returns.
const Sink = struct {
    gpa: Allocator,
    out: *std.ArrayList(u8),
    failed: bool = false,

    fn write(ctx: *anyopaque, bytes: []const u8) void {
        const s: *Sink = @ptrCast(@alignCast(ctx));
        s.out.appendSlice(s.gpa, bytes) catch {
            s.failed = true;
        };
    }
};

/// Iterates the NUL-terminated frames in an `exec` output buffer.
pub fn frames(out: []const u8) std.mem.TokenIterator(u8, .scalar) {
    return std.mem.tokenizeScalar(u8, out, 0);
}

test "frames splits on NUL" {
    var it = frames("{\"id\":1}\x00{\"id\":2}\x00");
    try std.testing.expectEqualStrings("{\"id\":1}", it.next().?);
    try std.testing.expectEqualStrings("{\"id\":2}", it.next().?);
    try std.testing.expect(it.next() == null);
}
