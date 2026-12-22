//! Root build: the whole project.
//!   zig build                -> zig-out/bin/FullControlX-web (web UI embedded)
//!   zig build -Dui=false     -> same, without the web UI (no Node.js)
//!   zig build run            -> the above, then start FullControlX-web
//!   zig build run -- --host 0.0.0.0   (flags go to FullControlX-web, see its README)
//!   zig build test           -> the tests of every package
//!
//! Packages: FullControlX-lib (the core), FullControlX-lib-json (its JSON
//! wire format) and FullControlX-web (the web server, on both).
const std = @import("std");

/// Called by `zig build`: declares the options, artifacts and steps above.
pub fn build(b: *std.Build) void {
    const optimize = b.standardOptimizeOption(.{});
    const ui = b.option(bool, "ui", "Build and embed FullControlX-web's web UI (needs Node.js and pnpm; default true)") orelse true;

    // Forward optimize only -- NOT target -- so FullControlX-lib's own
    // default target (darwin 10.11 deployment, see its build.zig) still
    // applies. Every package gets the same options, so they all share one
    // FullControlX-lib.
    const lib = b.dependency("fullcontrolx_lib", .{ .optimize = optimize });
    const json = b.dependency("fullcontrolx_lib_json", .{ .optimize = optimize });
    const web = b.dependency("fullcontrolx_web", .{ .optimize = optimize, .ui = ui });
    const web_exe = web.artifact("FullControlX-web");
    b.installArtifact(web_exe); // -> zig-out/bin/FullControlX-web

    const run = b.addRunArtifact(web_exe);
    run.step.dependOn(b.getInstallStep());
    run.addPassthruArgs();
    b.step("run", "Build everything and start FullControlX-web").dependOn(&run.step);

    const test_step = b.step("test", "Run the tests of every package");
    for ([_]*std.Build.Dependency{ lib, json, web }) |dep|
        test_step.dependOn(&dep.builder.top_level_steps.get("test").?.step);
}
