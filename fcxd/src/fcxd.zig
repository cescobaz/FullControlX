//! fcxd as a Zig library: the request pipeline (Runner) plus the input
//! devices it drives. Exposed by build.zig as the "fcxd" module, so other
//! Zig programs (fcx-web-zig) can embed fcxd without spawning the binary.
//!
//!   var devices = fcxd.Devices.init();
//!   defer devices.deinit();
//!   var runner = devices.runner(gpa);
//!   defer runner.deinit();
//!   try runner.handle("[1,\"system_info\"]\x00", writeFn, ctx);
//!
//! Nothing here is thread-safe: callers that share one Runner across threads
//! must serialize access themselves.
const std = @import("std");

pub const c = @import("c");
pub const Runner = @import("Runner.zig");
pub const Request = @import("Request.zig");
pub const Response = @import("Response.zig");
pub const JsonParser = @import("JsonParser.zig");

/// The mouse and keyboard handles, created the same way fcx_app_init does
/// but without taking over stdin/stdout.
pub const Devices = struct {
    mouse: ?*c.fcx_mouse_t,
    keyboard: ?*c.fcx_keyboard_t,

    /// Sets the process locale (as fcx_app_init does; the keyboard code
    /// relies on it) and creates both devices. A device that fails to open
    /// is null: its commands then answer with an error.
    pub fn init() Devices {
        _ = c.setlocale(c.LC_ALL, "en_US.UTF-8");
        return .{
            .mouse = c.fcx_mouse_create(),
            .keyboard = c.fcx_keyboard_create("us"),
        };
    }

    pub fn deinit(self: *Devices) void {
        if (self.keyboard) |k| c.fcx_keyboard_free(k);
        if (self.mouse) |m| c.fcx_mouse_free(m);
        self.* = undefined;
    }

    /// A Runner that borrows these devices. The devices must outlive it.
    pub fn runner(self: *Devices, allocator: std.mem.Allocator) Runner {
        return Runner.init(allocator, self.mouse, self.keyboard);
    }
};

test {
    std.testing.refAllDecls(@This());
    if (@import("builtin").os.tag == .linux) _ = @import("linux/xkb_table_test.zig");
}
