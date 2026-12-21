const std = @import("std");

// fcx-web-zig: HTTP server exposing fcxd (web UI, /info, WebSocket /ws).
//   zig build             -> zig-out/bin/fcx-web-zig, web UI embedded
//   zig build -Dui=false  -> same, without the web UI (no Node.js needed)
//   zig build run -- -p 4043
//   zig build test        -> Zig tests, plus the UI's type check and tests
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

    const with_ui = b.option(bool, "ui", "Build and embed the web UI (needs Node.js and pnpm; default true)") orelse true;
    // `pnpm install`, shared by every UI step below.
    const pnpm_install = if (with_ui) pnpm(b, &.{ "install", "--frozen-lockfile" }) else null;

    // The page served at /<password>/: ui/ built by Vite into one HTML
    // file, or a placeholder with -Dui=false.
    const ui_index_html = if (pnpm_install) |install| blk: {
        const vite = pnpm(b, &.{ "exec", "vite", "build", "--emptyOutDir", "--outDir" });
        const dist = vite.addOutputDirectoryArg("ui-dist");
        vite.step.dependOn(&install.step);
        break :blk dist.path(b, "index.html");
    } else b.path("src/ui_placeholder.html");

    const exe_mod = b.createModule(.{
        .root_source_file = b.path("src/main.zig"),
        // Must match fcxd's module target, which owns the C side.
        .target = fcxd_mod.resolved_target orelse target,
        .optimize = optimize,
        .link_libc = true,
    });
    exe_mod.addImport("fcxd", fcxd_mod);
    exe_mod.addAnonymousImport("ui_index_html", .{ .root_source_file = ui_index_html });

    const exe = b.addExecutable(.{ .name = "fcx-web-zig", .root_module = exe_mod });
    b.installArtifact(exe);

    const run_cmd = b.addRunArtifact(exe);
    run_cmd.step.dependOn(b.getInstallStep());
    run_cmd.addPassthruArgs();
    b.step("run", "Run the web server").dependOn(&run_cmd.step);

    const tests = b.addTest(.{ .root_module = exe_mod });
    const test_step = b.step("test", "Run unit tests");
    test_step.dependOn(&b.addRunArtifact(tests).step);
    if (pnpm_install) |install| {
        for ([_][]const []const u8{
            &.{ "exec", "tsc", "--noEmit" },
            &.{ "exec", "vitest", "run" },
        }) |args| {
            const ui_step = pnpm(b, args);
            ui_step.step.dependOn(&install.step);
            test_step.dependOn(&ui_step.step);
        }
    }
}

/// A `pnpm <args>` run in ui/. Always re-run: Zig does not track the UI
/// sources, and pnpm/Vite are quick when nothing changed.
fn pnpm(b: *std.Build, args: []const []const u8) *std.Build.Step.Run {
    const run = b.addSystemCommand(&.{"pnpm"});
    run.addArgs(args);
    run.setCwd(b.path("ui"));
    run.has_side_effects = true;
    return run;
}
