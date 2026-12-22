//! One command for the devices, with its typed params. Building one from
//! the wire (JSON) is FullControlX-lib-json's job.
const Request = @This();

/// Chosen by the client; the Response carries it back.
id: u32,
/// The command and its params.
payload: Payload,

/// Every command. Used as the tag type of Payload, so the union below is
/// *forced* to define a params struct for each one — add a command here and
/// it won't compile until Payload covers it.
pub const Cmd = enum {
    /// Move the pointer.
    mouse_move,
    /// Move the pointer while the left button is down.
    mouse_drag,
    /// Press the left button and hold it.
    mouse_left_down,
    /// Release the left button.
    mouse_left_up,
    /// Click the left button.
    mouse_left_click,
    /// Click the right button.
    mouse_right_click,
    /// Click the left button twice.
    mouse_double_click,
    /// Scroll by one wheel step.
    mouse_scroll_wheel,
    /// Type a text.
    keyboard_type_text,
    /// Press and release a key given by name.
    keyboard_type_symbol,
    /// Change the layout text is typed with. Linux only.
    keyboard_set_layout,
    /// Read the system details and the capabilities.
    system_info,
    /// List the running GUI apps. Not implemented.
    ui_apps,
    /// Watch the running GUI apps. Not implemented.
    apps_observe,
    /// Not implemented.
    ignore_all,
};

/// A distance in pixels: `x` to the right, `y` downwards. For the wheel only
/// the sign and the larger of the two count.
pub const XY = struct { x: i32, y: i32 };
/// UTF-8 text to type.
pub const Text = struct { text: []const u8 };
/// A key name, one of `Response.Capabilities.Keyboard.symbols`.
pub const Symbol = struct { symbol: []const u8 };
/// xkb "layout" or "layout(variant)", e.g. "it", "de(nodeadkeys)".
pub const Layout = struct { layout: []const u8 };
/// For the commands without params.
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
