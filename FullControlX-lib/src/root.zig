//! FullControlX-lib: the core of FullControlX. It moves the mouse, types on
//! the keyboard and reads system info, driven by typed Request values and
//! answering with typed Response values. No I/O and no JSON: front ends
//! (FullControlX-web) bring the transport, and FullControlX-lib-json the wire
//! format.
//!
//!   var devices = fcx.Devices.init();
//!   defer devices.deinit();
//!   const response = try devices.handle(arena, .{
//!       .id = 1,
//!       .payload = .{ .mouse_move = .{ .x = 10, .y = 0 } },
//!   });
//!
//! Nothing here is thread-safe: callers that share one Devices across
//! threads must serialize access themselves.
const std = @import("std");

/// The C API (src/c.h), translated by build.zig.
pub const c = @import("c");
/// One command for the devices.
pub const Request = @import("Request.zig");
/// The answer to one Request.
pub const Response = @import("Response.zig");
/// The mouse and keyboard, and the code that runs a Request on them.
pub const Devices = @import("Devices.zig");

test {
    std.testing.refAllDecls(@This());
    if (@import("builtin").os.tag == .linux) _ = @import("linux/xkb_table_test.zig");
}
