//! Windows tray app (Win32, C), with the FullControlX-web.exe it runs.
//! Windows-only, so the default target is x86_64-windows-gnu: a plain
//! `zig build` here cross-compiles from Linux or macOS (Zig ships the MinGW
//! headers and import libs).
//!   zig build             -> zig-out/bin/FullControlX.exe and
//!                            FullControlX-web.exe, web UI embedded
//!   zig build -Dui=false  -> same, without the web UI (no bun needed)
const std = @import("std");

/// Called by `zig build`: declares the options, artifacts and steps above.
pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{
        .default_target = .{ .cpu_arch = .x86_64, .os_tag = .windows, .abi = .gnu },
    });
    const optimize = b.standardOptimizeOption(.{});
    const ui = b.option(bool, "ui", "Build and embed the web UI (needs bun; default true)") orelse true;

    const mod = b.createModule(.{
        .target = target,
        .optimize = optimize,
        .link_libc = true,
    });
    mod.addCSourceFiles(.{
        .files = &.{ "FullControlX.c", "MainWindow.c", "NotifyIcon.c", "Password.c", "Server.c" },
        .flags = &.{ "-Wall", "-Wextra" },
    });
    // Icon + comctl32 v6 manifest (Zig compiles .rc files itself).
    mod.addWin32ResourceFile(.{ .file = b.path("Resorces.rc") });
    mod.linkSystemLibrary("user32", .{});
    mod.linkSystemLibrary("shell32", .{});
    mod.linkSystemLibrary("comctl32", .{});
    mod.linkSystemLibrary("bcrypt", .{}); // the random password

    const exe = b.addExecutable(.{
        .name = "FullControlX",
        .root_module = mod,
    });
    // GUI app: WinMain entry, no console window.
    exe.subsystem = .windows;
    b.installArtifact(exe);

    // The server the tray app starts: it looks for it in its own folder.
    const web = b.dependency("fullcontrolx_web", .{ .target = target, .optimize = optimize, .ui = ui });
    b.installArtifact(web.artifact("FullControlX-web"));
}
