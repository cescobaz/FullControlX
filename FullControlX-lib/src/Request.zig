//! One command for the devices, with its typed params. Building one from
//! the wire (JSON) is FullControlX-lib-json's job.
const Request = @This();

/// Chosen by the client; the Response carries it back.
id: u32,
payload: Payload,

/// Every command. Used as the tag type of Payload, so the union below is
/// *forced* to define a params struct for each one — add a command here and
/// it won't compile until Payload covers it.
pub const Cmd = enum {
    mouse_move,
    mouse_drag,
    mouse_left_down,
    mouse_left_up,
    mouse_left_click,
    mouse_right_click,
    mouse_double_click,
    mouse_scroll_wheel,
    keyboard_type_text,
    keyboard_type_symbol,
    keyboard_set_layout,
    system_info,
    ui_apps,
    apps_observe,
    ignore_all,
};

pub const XY = struct { x: i32, y: i32 };
pub const Text = struct { text: []const u8 };
pub const Symbol = struct { symbol: []const u8 };
/// xkb "layout" or "layout(variant)", e.g. "it", "de(nodeadkeys)".
pub const Layout = struct { layout: []const u8 };
pub const None = struct {};

/// Typed params per command. `union(Cmd)` means the compiler requires one
/// field for every Cmd value — that's the compile-time completeness check.
pub const Payload = union(Cmd) {
    mouse_move: XY,
    mouse_drag: XY,
    mouse_left_down: None,
    mouse_left_up: None,
    mouse_left_click: None,
    mouse_right_click: None,
    mouse_double_click: None,
    mouse_scroll_wheel: XY,
    keyboard_type_text: Text,
    keyboard_type_symbol: Symbol,
    keyboard_set_layout: Layout,
    system_info: None,
    ui_apps: None,
    apps_observe: None,
    ignore_all: None,
};
