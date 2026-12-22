//! The one instance the whole server shares: the input devices, behind a
//! FIFO lock. Every HTTP request and WebSocket message goes through `run`
//! (or `runJson`), so commands run one at a time, in the order they reached
//! the lock.
//!
//! Only the device call runs under the lock. JSON parsing and writing happen
//! outside it, and the response is sent after it is released, so a slow
//! client never holds up the others.
const std = @import("std");
const Io = std.Io;
const Allocator = std.mem.Allocator;
const fcx = @import("FullControlX-lib");
const fcx_json = @import("FullControlX-lib-json");
const FifoMutex = @import("FifoMutex.zig");

const log = std.log.scoped(.app);

const App = @This();

/// Held while a command runs on the devices.
mutex: FifoMutex = .init,
/// The mouse and keyboard. Use them through `run`, never directly.
devices: fcx.Devices,

/// Creates the devices.
pub fn init() App {
    return .{ .devices = fcx.Devices.init() };
}

/// Frees the devices. No request may be running.
pub fn deinit(app: *App) void {
    app.devices.deinit();
}

/// Runs one request on the devices. The Response's strings come from
/// `arena`.
pub fn run(app: *App, io: Io, arena: Allocator, request: fcx.Request) Allocator.Error!fcx.Response {
    app.mutex.lock(io);
    defer app.mutex.unlock(io);
    return app.devices.handle(arena, request);
}

/// Runs one JSON request (`[id,"cmd",...params]`) and returns its JSON
/// response, allocated from `arena`. Every request gets one: a request
/// rejected before it runs (unknown command, bad params) gets a failure
/// response with its id; text that is not JSON, or has no usable id, gets
/// an error with a null id.
pub fn runJson(app: *App, io: Io, arena: Allocator, json: []const u8) Allocator.Error![]const u8 {
    const response = switch (try fcx_json.request.decode(arena, json)) {
        .request => |request| try app.run(io, arena, request),
        .failure => |failure| blk: {
            log.warn("request {d} rejected: {s}", .{ failure.id, failure.err.? });
            break :blk failure;
        },
        .invalid => |reason| {
            log.warn("request without an id rejected: {s}", .{reason.message()});
            return fcx_json.response.stringifyInvalidAlloc(arena, reason);
        },
    };
    return try fcx_json.response.stringifyAlloc(arena, response);
}
