//! FullControlX-lib-json: FullControlX-lib's Request and Response to and
//! from JSON. No I/O: it works on bytes and std.json values. One JSON text
//! holds one request or one response; framing is the transport's job.
//!
//!   switch (try fcx_json.request.decode(arena, bytes)) {
//!       .request => |request| {
//!           const response = try devices.handle(arena, request);
//!           send(try fcx_json.response.stringifyAlloc(arena, response));
//!       },
//!       .failure => |response| send(try fcx_json.response.stringifyAlloc(arena, response)),
//!       .invalid => |reason| send(try fcx_json.response.stringifyInvalidAlloc(arena, reason)),
//!   }
const std = @import("std");

/// Request from JSON.
pub const request = @import("request.zig");
/// Response to JSON.
pub const response = @import("response.zig");

test {
    std.testing.refAllDecls(@This());
}
