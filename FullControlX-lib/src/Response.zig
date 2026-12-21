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
    capabilities: Capabilities,
};

/// What this build can do, so a client can hide what would fail. An object
/// so fields can be added; clients treat a missing one as "unknown".
pub const Capabilities = struct {
    /// Bumped when the meaning of a field changes.
    version: u32 = 1,
    /// Every request name answered for real: not "command not implemented"
    /// and not a stub that always fails.
    commands: []const []const u8,
    /// Null when there is no keyboard.
    keyboard: ?Keyboard = null,

    pub const Keyboard = struct {
        /// The names `keyboard_type_symbol` accepts.
        symbols: []const []const u8,
        /// The layout text is typed with; null when layouts can't be set
        /// (macOS, Windows) or none is loaded.
        layout: ?[]const u8 = null,
    };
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
