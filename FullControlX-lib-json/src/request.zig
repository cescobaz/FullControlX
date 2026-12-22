//! Request from JSON. The wire shape is an array, `[id, "cmd", ...params]`:
//! the params are positional and fill the command's params struct in field
//! order, with their number and types checked.
const std = @import("std");
const fcx = @import("FullControlX-lib");
const Request = fcx.Request;
const Payload = Request.Payload;

/// Why `fromJson` rejects a value: the wrong shape, a command that does not
/// exist, or params of the wrong number or type.
pub const Error = error{ InvalidRequest, UnknownCommand, InvalidParams };

/// What `decode` makes of one JSON text.
pub const Decoded = union(enum) {
    /// A valid request: run it.
    request: Request,
    /// A request with a usable id that was rejected: send this back.
    failure: fcx.Response,
    /// Not JSON, or no usable id: answer with
    /// `response.stringifyInvalidAlloc` (an error with a null id).
    invalid: Invalid,
};

/// Why `decode` gave up before finding an id.
pub const Invalid = enum {
    /// The text does not parse as JSON.
    invalid_json,
    /// Valid JSON, but not an array starting with a valid id.
    invalid_request,

    /// Message for the "error" field of the reply.
    pub fn message(self: Invalid) []const u8 {
        return switch (self) {
            .invalid_json => "invalid JSON",
            .invalid_request => "invalid request",
        };
    }
};

/// One JSON request text to a Request, or to the failure Response that
/// answers it. Everything (strings included) is allocated from `allocator`,
/// so the result does not alias `json`: use an arena.
pub fn decode(allocator: std.mem.Allocator, json: []const u8) std.mem.Allocator.Error!Decoded {
    const value = std.json.parseFromSliceLeaky(std.json.Value, allocator, json, .{
        .allocate = .alloc_always,
    }) catch |err| switch (err) {
        error.OutOfMemory => return error.OutOfMemory,
        else => return .{ .invalid = .invalid_json },
    };
    if (fromJson(value)) |request| {
        return .{ .request = request };
    } else |err| {
        const id = idOf(value) orelse return .{ .invalid = .invalid_request };
        return .{ .failure = fcx.Response.failure(id, errorMessage(err)) };
    }
}

/// Parse a raw `[id, cmd, ...params]` JSON value into a typed Request: requires
/// an array, pops id (integer) and cmd (string), maps cmd -> enum, then fills
/// the matching params struct from the tail, checking count and element types.
/// `[]const u8` fields alias `value`, so the arena behind it must outlive
/// the result.
pub fn fromJson(value: std.json.Value) Error!Request {
    if (value != .array) return Error.InvalidRequest;
    const array = value.array;

    if (array.items.len < 2) return Error.InvalidRequest;
    const id = switch (array.items[0]) {
        .integer => |n| std.math.cast(u32, n) orelse return Error.InvalidRequest,
        else => return Error.InvalidRequest,
    };
    if (array.items[1] != .string) return Error.InvalidRequest;

    const cmd = std.meta.stringToEnum(Request.Cmd, array.items[1].string) orelse return Error.UnknownCommand;
    const params = array.items[2..];
    const payload: Payload = switch (cmd) {
        inline else => |tag| @unionInit(
            Payload,
            @tagName(tag),
            try parseStruct(@FieldType(Payload, @tagName(tag)), params),
        ),
    };
    return .{ .id = id, .payload = payload };
}

/// The request id of a raw `[id, cmd, ...]` value, if it has a valid one. Lets
/// the caller answer a request that fromJson() rejected.
pub fn idOf(value: std.json.Value) ?u32 {
    if (value != .array or value.array.items.len == 0) return null;
    return switch (value.array.items[0]) {
        .integer => |n| std.math.cast(u32, n),
        else => null,
    };
}

/// Message for the "error" field of the response to a rejected request.
pub fn errorMessage(err: Error) []const u8 {
    return switch (err) {
        Error.InvalidRequest => "invalid request",
        Error.UnknownCommand => "unknown command",
        Error.InvalidParams => "invalid params",
    };
}

/// Fill struct `T` from the params slice, one field per element in order.
fn parseStruct(comptime T: type, params: []const std.json.Value) Error!T {
    const info = @typeInfo(T).@"struct";
    if (params.len != info.field_names.len) return Error.InvalidParams;
    var out: T = undefined;
    inline for (info.field_names, info.field_types, 0..) |name, ftype, i| {
        @field(out, name) = try coerce(ftype, params[i]);
    }
    return out;
}

/// Convert one JSON value to a field type, or InvalidParams on a type mismatch.
fn coerce(comptime T: type, v: std.json.Value) Error!T {
    switch (@typeInfo(T)) {
        .int => {
            if (v != .integer) return Error.InvalidParams;
            return std.math.cast(T, v.integer) orelse Error.InvalidParams;
        },
        .float => return switch (v) {
            .float => |x| @floatCast(x),
            .integer => |n| @floatFromInt(n),
            else => Error.InvalidParams,
        },
        .bool => {
            if (v != .bool) return Error.InvalidParams;
            return v.bool;
        },
        .pointer => { // []const u8
            if (v != .string) return Error.InvalidParams;
            return v.string;
        },
        else => @compileError("unsupported param type: " ++ @typeName(T)),
    }
}


/// Build a JSON array Value from Value literals for tests.
fn jsonArray(allocator: std.mem.Allocator, values: []const std.json.Value) !std.json.Value {
    var arr = std.json.Array.init(allocator);
    try arr.appendSlice(values);
    return .{ .array = arr };
}

test "fromJson mouse_move gives typed x, y" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const v = try jsonArray(arena.allocator(), &.{
        .{ .integer = 42 },
        .{ .string = "mouse_move" },
        .{ .integer = 200 },
        .{ .integer = 300 },
    });

    const req = try fromJson(v);
    try std.testing.expectEqual(@as(u32, 42), req.id);
    try std.testing.expectEqual(@as(i32, 200), req.payload.mouse_move.x);
    try std.testing.expectEqual(@as(i32, 300), req.payload.mouse_move.y);
}

test "fromJson keyboard_type_text gives typed string" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const v = try jsonArray(arena.allocator(), &.{
        .{ .integer = 1 },
        .{ .string = "keyboard_type_text" },
        .{ .string = "ciao" },
    });

    const req = try fromJson(v);
    try std.testing.expectEqualStrings("ciao", req.payload.keyboard_type_text.text);
}

test "fromJson keyboard_set_layout gives the layout" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const v = try jsonArray(arena.allocator(), &.{
        .{ .integer = 2 },
        .{ .string = "keyboard_set_layout" },
        .{ .string = "de(nodeadkeys)" },
    });

    const req = try fromJson(v);
    try std.testing.expectEqualStrings("de(nodeadkeys)", req.payload.keyboard_set_layout.layout);
}

test "fromJson no-param command" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const v = try jsonArray(arena.allocator(), &.{ .{ .integer = 5 }, .{ .string = "system_info" } });

    const req = try fromJson(v);
    try std.testing.expectEqual(Request.Cmd.system_info, req.payload);
}

test "fromJson rejects non-array" {
    try std.testing.expectError(Error.InvalidRequest, fromJson(.{ .integer = 7 }));
}

test "fromJson rejects wrong arity" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const v = try jsonArray(arena.allocator(), &.{ .{ .integer = 1 }, .{ .string = "mouse_move" }, .{ .integer = 200 } });
    try std.testing.expectError(Error.InvalidParams, fromJson(v));
}

test "fromJson rejects wrong type" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const v = try jsonArray(arena.allocator(), &.{ .{ .integer = 1 }, .{ .string = "mouse_move" }, .{ .integer = 200 }, .{ .string = "x" } });
    try std.testing.expectError(Error.InvalidParams, fromJson(v));
}

test "fromJson rejects unknown command" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const v = try jsonArray(arena.allocator(), &.{ .{ .integer = 1 }, .{ .string = "fly_to_moon" } });
    try std.testing.expectError(Error.UnknownCommand, fromJson(v));
}

test "idOf finds the id of a rejected request" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const v = try jsonArray(arena.allocator(), &.{ .{ .integer = 9 }, .{ .string = "fly_to_moon" } });
    try std.testing.expectEqual(@as(?u32, 9), idOf(v));
    try std.testing.expectEqual(@as(?u32, null), idOf(.{ .integer = 7 }));
    const no_id = try jsonArray(arena.allocator(), &.{ .null, .{ .string = "system_info" } });
    try std.testing.expectEqual(@as(?u32, null), idOf(no_id));
}

test "fromJson rejects bad envelope" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const v = try jsonArray(arena.allocator(), &.{.{ .string = "no_id" }}); // missing id+cmd shape
    try std.testing.expectError(Error.InvalidRequest, fromJson(v));
}

test "decode gives a request, a failure or invalid" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();

    const ok = try decode(a, "[4,\"mouse_move\",10,-3]");
    try std.testing.expectEqual(@as(u32, 4), ok.request.id);
    try std.testing.expectEqual(@as(i32, -3), ok.request.payload.mouse_move.y);

    const rejected = try decode(a, "[5,\"fly_to_moon\"]");
    try std.testing.expectEqual(@as(u32, 5), rejected.failure.id);
    try std.testing.expectEqualStrings("unknown command", rejected.failure.err.?);

    try std.testing.expectEqual(Invalid.invalid_json, (try decode(a, "[1 2]")).invalid);
    try std.testing.expectEqual(Invalid.invalid_json, (try decode(a, "")).invalid);
    try std.testing.expectEqual(Invalid.invalid_request, (try decode(a, "[\"no_id\"]")).invalid);
    try std.testing.expectEqual(Invalid.invalid_request, (try decode(a, "{\"id\":1}")).invalid);
    try std.testing.expectEqual(Invalid.invalid_request, (try decode(a, "[-1,\"system_info\"]")).invalid);
}

test "decode copies strings out of the input" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    var buf = "[1,\"keyboard_type_text\",\"ciao\"]".*;
    const d = try decode(arena.allocator(), &buf);
    @memset(&buf, 'x');
    try std.testing.expectEqualStrings("ciao", d.request.payload.keyboard_type_text.text);
}
