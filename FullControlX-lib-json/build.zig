//! FullControlX-lib-json: FullControlX-lib's Request and Response to and from
//! JSON, as the "FullControlX-lib-json" module. No I/O.
//!   zig build test   -> the Zig tests
const std = @import("std");

/// Called by `zig build`: declares the options, artifacts and steps above.
pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    // Forward optimize always. Forward target only when one was asked for
    // (-Dtarget): left alone, FullControlX-lib keeps its own default (the
    // macOS 10.11 deployment target on darwin hosts). Dependents must pass
    // the same options as they pass to FullControlX-lib, so both get the same
    // FullControlX-lib (one Request type, not two).
    const lib_dep = if (b.user_input_options.contains("target"))
        b.dependency("fullcontrolx_lib", .{ .target = target, .optimize = optimize })
    else
        b.dependency("fullcontrolx_lib", .{ .optimize = optimize });
    const lib_mod = lib_dep.module("FullControlX-lib");

    const json_mod = b.addModule("FullControlX-lib-json", .{
        .root_source_file = b.path("src/root.zig"),
        // Must match FullControlX-lib's module target.
        .target = lib_mod.resolved_target orelse target,
        .optimize = optimize,
    });
    json_mod.addImport("FullControlX-lib", lib_mod);

    const tests = b.addTest(.{ .root_module = json_mod });
    const test_step = b.step("test", "Run the Zig unit tests");
    test_step.dependOn(&b.addRunArtifact(tests).step);
}
