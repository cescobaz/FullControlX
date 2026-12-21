//! The answer to one Request. Turning it into JSON is
//! FullControlX-lib-json's job.
const std = @import("std");

const Response = @This();

/// Echoes the id of the request this answers.
id: u32,
/// Error message, or null on success.
err: ?[]const u8 = null,
/// Optional data payload (null when the command returns no data).
payload: ?Payload = null,

/// Data content per response kind. A union so it can grow.
pub const Payload = union(enum) {
    system_info: SystemInfo,
};

pub const SystemInfo = struct {
    os_version: []const u8,
    username: []const u8,
    full_user_name: []const u8,
    home_directory: []const u8,
    hostname: []const u8,
};

/// Successful response with no data.
pub fn ok(id: u32) Response {
    return .{ .id = id };
}

/// Failure response carrying a message.
pub fn failure(id: u32, message: []const u8) Response {
    return .{ .id = id, .err = message };
}

test "ok response has null error" {
    const r = Response.ok(42);
    try std.testing.expectEqual(@as(u32, 42), r.id);
    try std.testing.expect(r.err == null);
    try std.testing.expect(r.payload == null);
}

test "failure response carries message" {
    const r = Response.failure(7, "mouse failed");
    try std.testing.expectEqual(@as(u32, 7), r.id);
    try std.testing.expectEqualStrings("mouse failed", r.err.?);
}
