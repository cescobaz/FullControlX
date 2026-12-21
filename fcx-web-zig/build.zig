const std = @import("std");

// fcx-web-zig: HTTP server exposing fcxd over GET /info and a WebSocket at /ws.
//   zig build             -> zig-out/bin/fcx-web-zig
//   zig build run -- -p 4043
//   zig build test
pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    // Forward optimize always. Forward target only when one was asked for
    // (-Dtarget): left alone, fcxd keeps its own default (the macOS 10.11
    // deployment target on darwin hosts, see fcxd/build.zig).
    const fcxd_dep = if (b.user_input_options.contains("target"))
        b.dependency("fcxd", .{ .target = target, .optimize = optimize })
    else
        b.dependency("fcxd", .{ .optimize = optimize });
    const fcxd_mod = fcxd_dep.module("fcxd");

    const exe_mod = b.createModule(.{
        .root_source_file = b.path("src/main.zig"),
        // Must match fcxd's module target, which owns the C side.
        .target = fcxd_mod.resolved_target orelse target,
        .optimize = optimize,
        .link_libc = true,
    });
    exe_mod.addImport("fcxd", fcxd_mod);

    const exe = b.addExecutable(.{ .name = "fcx-web-zig", .root_module = exe_mod });
    b.installArtifact(exe);

    const run_cmd = b.addRunArtifact(exe);
    run_cmd.step.dependOn(b.getInstallStep());
    run_cmd.addPassthruArgs();
    b.step("run", "Run the web server").dependOn(&run_cmd.step);

    const tests = b.addTest(.{ .root_module = exe_mod });
    b.step("test", "Run unit tests").dependOn(&b.addRunArtifact(tests).step);
}
