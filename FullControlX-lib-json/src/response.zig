//! Response to JSON. The wire shape is an object:
//! `{"id": <id>, "error": null | "<msg>", "payload": null | {...}}`.
const std = @import("std");
const fcx = @import("FullControlX-lib");
const Response = fcx.Response;
const request = @import("request.zig");

/// `response` as JSON, allocated from `allocator`.
pub fn stringifyAlloc(allocator: std.mem.Allocator, response: Response) std.mem.Allocator.Error![]u8 {
    return std.json.Stringify.valueAlloc(allocator, Json{ .response = response }, .{});
}

/// The reply to a request `request.decode` found invalid: no id could be
/// read, so the id is null, as JSON-RPC does:
/// `{"id":null,"error":"invalid JSON","payload":null}`.
pub fn stringifyInvalidAlloc(allocator: std.mem.Allocator, reason: request.Invalid) std.mem.Allocator.Error![]u8 {
    return std.json.Stringify.valueAlloc(allocator, .{
        .id = null,
        .@"error" = reason.message(),
        .payload = null,
    }, .{});
}

/// Wraps a Response so std.json writes it in the wire shape: use it to
/// write a Response with your own std.json.Stringify.
pub const Json = struct {
    response: Response,

    /// Called by std.json.Stringify.
    pub fn jsonStringify(self: Json, jw: anytype) !void {
        const r = self.response;
        try jw.beginObject();
        try jw.objectField("id");
        try jw.write(r.id);
        try jw.objectField("error");
        try jw.write(r.err); // ?[]const u8 -> null or escaped string
        try jw.objectField("payload");
        if (r.payload) |payload| switch (payload) {
            .system_info => |si| try jw.write(si),
        } else {
            try jw.write(null);
        }
        try jw.endObject();
    }
};

test "json shape ok and failure" {
    const ok_json = try stringifyAlloc(std.testing.allocator, Response.ok(42));
    defer std.testing.allocator.free(ok_json);
    try std.testing.expectEqualStrings("{\"id\":42,\"error\":null,\"payload\":null}", ok_json);

    const fail_json = try stringifyAlloc(std.testing.allocator, Response.failure(7, "bad"));
    defer std.testing.allocator.free(fail_json);
    try std.testing.expectEqualStrings("{\"id\":7,\"error\":\"bad\",\"payload\":null}", fail_json);
}

test "json shape system_info" {
    const r = Response{ .id = 3, .payload = .{ .system_info = .{
        .os_version = "macOS 15.0",
        .username = "buro",
        .full_user_name = "Francesco",
        .home_directory = "/Users/buro",
        .hostname = "mac",
        .capabilities = .{
            .commands = &.{ "mouse_move", "keyboard_type_symbol", "system_info" },
            .keyboard = .{ .symbols = &.{ "up", "volumeup" } },
        },
    } } };
    const json = try stringifyAlloc(std.testing.allocator, r);
    defer std.testing.allocator.free(json);
    try std.testing.expectEqualStrings(
        "{\"id\":3,\"error\":null,\"payload\":{\"os_version\":\"macOS 15.0\",\"username\":\"buro\",\"full_user_name\":\"Francesco\",\"home_directory\":\"/Users/buro\",\"hostname\":\"mac\",\"capabilities\":{\"version\":1,\"commands\":[\"mouse_move\",\"keyboard_type_symbol\",\"system_info\"],\"keyboard\":{\"symbols\":[\"up\",\"volumeup\"],\"layout\":null}}}}",
        json,
    );
}

test "json shape of an invalid request" {
    const a = std.testing.allocator;
    const bad_json = try stringifyInvalidAlloc(a, .invalid_json);
    defer a.free(bad_json);
    try std.testing.expectEqualStrings("{\"id\":null,\"error\":\"invalid JSON\",\"payload\":null}", bad_json);

    const no_id = try stringifyInvalidAlloc(a, .invalid_request);
    defer a.free(no_id);
    try std.testing.expectEqualStrings("{\"id\":null,\"error\":\"invalid request\",\"payload\":null}", no_id);
}

test "json shape system_info without a keyboard" {
    const r = Response{ .id = 1, .payload = .{ .system_info = .{
        .os_version = "Windows 11",
        .username = "u",
        .full_user_name = "U",
        .home_directory = "C:\\Users\\u",
        .hostname = "pc",
        .capabilities = .{ .commands = &.{"system_info"} },
    } } };
    const json = try stringifyAlloc(std.testing.allocator, r);
    defer std.testing.allocator.free(json);
    try std.testing.expect(std.mem.endsWith(u8, json,
        "\"capabilities\":{\"version\":1,\"commands\":[\"system_info\"],\"keyboard\":null}}}",
    ));
}
