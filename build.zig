const std = @import("std");

// Root build: builds both programs into zig-out/bin/.
//   zig build                -> fcxd (FullControlX) + fcx-web (web UI embedded)
//   zig build -Dui=false     -> same, fcx-web without its web UI (no Node.js)
//   zig build run            -> the above, then start fcx-web
//   zig build run -- --host 0.0.0.0   (flags go to fcx-web, see its README)
//   zig build test           -> fcxd and fcx-web tests
//
// fcx-web embeds fcxd as a Zig library: it does not need the fcxd binary.
// fcxd is still installed for other front ends that talk to it over std I/O.
pub fn build(b: *std.Build) void {
    const optimize = b.standardOptimizeOption(.{});
    const ui = b.option(bool, "ui", "Build and embed fcx-web's web UI (needs Node.js and pnpm; default true)") orelse true;

    // Forward optimize only -- NOT target -- so fcxd's own default target
    // (darwin 10.11 deployment, see fcxd/build.zig) still applies.
    const fcxd = b.dependency("fcxd", .{ .optimize = optimize });
    b.installArtifact(fcxd.artifact("FullControlX")); // -> zig-out/bin/FullControlX

    const web = b.dependency("fcx_web", .{ .optimize = optimize, .ui = ui });
    const web_exe = web.artifact("fcx-web");
    b.installArtifact(web_exe); // -> zig-out/bin/fcx-web

    const run = b.addRunArtifact(web_exe);
    run.step.dependOn(b.getInstallStep());
    run.addPassthruArgs();
    b.step("run", "Build everything and start fcx-web").dependOn(&run.step);

    const test_step = b.step("test", "Run the fcxd and fcx-web tests");
    test_step.dependOn(&fcxd.builder.top_level_steps.get("test").?.step);
    test_step.dependOn(&web.builder.top_level_steps.get("test").?.step);
}
