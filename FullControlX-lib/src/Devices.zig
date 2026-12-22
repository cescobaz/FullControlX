//! The input devices (mouse and keyboard) and the code that runs a Request
//! on them. Each Request gives one Response; a failed OS call is a failure
//! Response, not an error.
const std = @import("std");
const builtin = @import("builtin");
const Request = @import("Request.zig");
const Response = @import("Response.zig");

const c = @import("c");

const Devices = @This();

/// Null when the device failed to open: its commands then answer with an
/// error Response.
mouse: ?*c.fcx_mouse_t,
keyboard: ?*c.fcx_keyboard_t,

/// Sets the process locale (the keyboard code relies on it) and creates
/// both devices. The keyboard starts with the `us` layout.
pub fn init() Devices {
    _ = c.setlocale(c.LC_ALL, "en_US.UTF-8");
    return .{
        .mouse = c.fcx_mouse_create(),
        .keyboard = c.fcx_keyboard_create("us"),
    };
}

/// Frees both devices.
pub fn deinit(self: *Devices) void {
    if (self.keyboard) |k| c.fcx_keyboard_free(k);
    if (self.mouse) |m| c.fcx_mouse_free(m);
    self.* = undefined;
}

/// Runs `request` and returns its Response. Strings in the Response (and
/// the copies made to pass strings to C) come from `allocator`: use an
/// arena. Only running out of memory is an error.
pub fn handle(self: *Devices, allocator: std.mem.Allocator, request: Request) std.mem.Allocator.Error!Response {
    const mouse = self.mouse;
    const keyboard = self.keyboard;
    // C device functions return 0 on success, non-zero on failure. Bail out
    // with an error Response as soon as one fails; otherwise fall through to
    // the ok Response below.
    const id = request.id;
    switch (request.payload) {
        // Mouse
        .mouse_move => |p| if (c.fcx_mouse_move(mouse, p.x, p.y) != 0)
            return Response.failure(id, "mouse_move failed"),
        .mouse_drag => |p| if (c.fcx_mouse_drag(mouse, p.x, p.y) != 0)
            return Response.failure(id, "mouse_drag failed"),
        .mouse_scroll_wheel => |p| if (c.fcx_mouse_scroll_wheel(mouse, p.x, p.y) != 0)
            return Response.failure(id, "mouse_scroll_wheel failed"),
        .mouse_left_down => if (c.fcx_mouse_left_down(mouse) != 0)
            return Response.failure(id, "mouse_left_down failed"),
        .mouse_left_up => if (c.fcx_mouse_left_up(mouse) != 0)
            return Response.failure(id, "mouse_left_up failed"),
        .mouse_left_click => if (c.fcx_mouse_left_click(mouse) != 0)
            return Response.failure(id, "mouse_left_click failed"),
        .mouse_right_click => if (c.fcx_mouse_right_click(mouse) != 0)
            return Response.failure(id, "mouse_right_click failed"),
        .mouse_double_click => if (c.fcx_mouse_double_click(mouse) != 0)
            return Response.failure(id, "mouse_double_click failed"),

        // Keyboard
        .keyboard_type_text => |p| {
            const text = try allocator.dupeSentinel(u8, p.text, 0);
            if (c.fcx_keyboard_type_text(keyboard, text.ptr) != 0)
                return Response.failure(id, "keyboard_type_text failed");
        },
        .keyboard_type_symbol => |p| {
            const symbol = try allocator.dupeSentinel(u8, p.symbol, 0);
            if (c.fcx_keyboard_type_symbol(keyboard, symbol.ptr) != 0)
                return Response.failure(id, "keyboard_type_symbol failed");
        },
        .keyboard_set_layout => |p| {
            const layout = try allocator.dupeSentinel(u8, p.layout, 0);
            if (c.fcx_keyboard_set_layout(keyboard, layout.ptr) != 0)
                return Response.failure(id, "keyboard_set_layout failed");
        },

        // System
        .system_info => return self.systemInfo(allocator, id),

        // Apps: a future feature (see fcx_apps.h).
        .ui_apps,
        .apps_observe,
        .ignore_all,
        => return Response.failure(id, "command not implemented"),
    }
    return Response.ok(id);
}

/// Only Linux can change the layout (see fcx_keyboard_set_layout).
const can_set_layout = builtin.os.tag == .linux;

/// Whether `handle` runs `cmd` for real, rather than answering "command not
/// implemented" or calling a device that is missing or a stub that always
/// fails. Keep in step with the switch in `handle`: adding a Cmd breaks the
/// build here until it is listed.
pub fn supports(self: *const Devices, cmd: Request.Cmd) bool {
    return switch (cmd) {
        .mouse_move,
        .mouse_drag,
        .mouse_scroll_wheel,
        .mouse_left_down,
        .mouse_left_up,
        .mouse_left_click,
        .mouse_right_click,
        .mouse_double_click,
        => self.mouse != null,

        .keyboard_type_text,
        .keyboard_type_symbol,
        => self.keyboard != null,
        .keyboard_set_layout => can_set_layout and self.keyboard != null,

        .system_info => true,

        .ui_apps,
        .apps_observe,
        .ignore_all,
        => false,
    };
}

/// What this build can do, allocated from `allocator`.
pub fn capabilities(self: *const Devices, allocator: std.mem.Allocator) !Response.Capabilities {
    var commands: std.ArrayList([]const u8) = .empty;
    for (std.enums.values(Request.Cmd)) |cmd| {
        if (self.supports(cmd)) try commands.append(allocator, @tagName(cmd));
    }
    const keyboard: ?Response.Capabilities.Keyboard = if (self.keyboard) |k| .{
        .symbols = try keyboardSymbols(allocator),
        .layout = if (c.fcx_keyboard_layout(k)) |l| try allocator.dupe(u8, std.mem.span(l)) else null,
    } else null;
    return .{ .commands = try commands.toOwnedSlice(allocator), .keyboard = keyboard };
}

/// fcx_keyboard_symbols, without the names listed twice. The strings are
/// static in C, so only the slice is allocated.
fn keyboardSymbols(allocator: std.mem.Allocator) ![]const []const u8 {
    const count: usize = @intCast(@max(c.fcx_keyboard_symbols(null, 0), 0));
    const ptrs = try allocator.alloc([*c]const u8, count);
    _ = c.fcx_keyboard_symbols(ptrs.ptr, @intCast(count));
    var names: std.ArrayList([]const u8) = try .initCapacity(allocator, count);
    outer: for (ptrs) |p| {
        const name = std.mem.span(p);
        for (names.items) |seen| if (std.mem.eql(u8, seen, name)) continue :outer;
        names.appendAssumeCapacity(name);
    }
    return names.toOwnedSlice(allocator);
}

/// Read system info from the C API and copy it into an allocator-owned
/// Response (the C struct is stack-local, so its strings must be duped).
fn systemInfo(self: *const Devices, allocator: std.mem.Allocator, id: u32) !Response {
    var info: c.fcx_system_info_t = undefined;
    c.fcx_system_info(&info);
    return .{ .id = id, .payload = .{ .system_info = .{
        .os_version = try dupeCStr(allocator, &info.os_version),
        .username = try dupeCStr(allocator, &info.username),
        .full_user_name = try dupeCStr(allocator, &info.full_user_name),
        .home_directory = try dupeCStr(allocator, &info.home_directory),
        .hostname = try dupeCStr(allocator, &info.hostname),
        .capabilities = try self.capabilities(allocator),
    } } }; // err defaults to null
}

/// Dupe a fixed-size, NUL-terminated C char buffer into an owned slice.
fn dupeCStr(allocator: std.mem.Allocator, buf: []const u8) ![]const u8 {
    return allocator.dupe(u8, std.mem.sliceTo(buf, 0));
}

test "capabilities without devices list only system_info" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const none: Devices = .{ .mouse = null, .keyboard = null };
    const caps = try none.capabilities(arena.allocator());
    try std.testing.expectEqual(@as(usize, 1), caps.commands.len);
    try std.testing.expectEqualStrings("system_info", caps.commands[0]);
    try std.testing.expect(caps.keyboard == null);
}

test "unimplemented commands are never supported" {
    // A fake non-null pointer: supports() only checks for null.
    const fake: *c.fcx_mouse_t = @ptrFromInt(0x1000);
    const all: Devices = .{ .mouse = fake, .keyboard = @ptrCast(fake) };
    for ([_]Request.Cmd{ .ui_apps, .apps_observe, .ignore_all }) |cmd|
        try std.testing.expect(!all.supports(cmd));
    try std.testing.expect(all.supports(.mouse_move));
    try std.testing.expect(all.supports(.keyboard_type_text));
    try std.testing.expectEqual(can_set_layout, all.supports(.keyboard_set_layout));
}

test "keyboard symbols have no duplicates" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const names = try keyboardSymbols(arena.allocator());
    if (builtin.os.tag != .windows) try std.testing.expect(names.len > 0);
    for (names, 0..) |a, i| for (names[i + 1 ..]) |b|
        try std.testing.expect(!std.mem.eql(u8, a, b));
}
