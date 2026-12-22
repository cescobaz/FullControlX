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
    /// Answers `system_info`.
    system_info: SystemInfo,
};

/// System details, as in fcx_system.h: a string is empty when not known.
pub const SystemInfo = struct {
    /// Name and version of the OS.
    os_version: []const u8,
    /// Account name.
    username: []const u8,
    /// Name of the person. On Windows the account name.
    full_user_name: []const u8,
    /// Path of the home directory.
    home_directory: []const u8,
    /// Name of the computer.
    hostname: []const u8,
    /// What the devices can do.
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

    /// What the keyboard can type.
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
