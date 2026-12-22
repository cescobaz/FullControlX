//! Windows tray app (Win32, C). Windows-only, so the default target is
//! x86_64-windows-gnu: a plain `zig build` here cross-compiles from Linux or
//! macOS with nothing installed (Zig ships the MinGW headers and import libs).
//! Output: zig-out/bin/FullControlX.exe
const std = @import("std");

/// Called by `zig build`: declares the options, artifacts and steps above.
pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{
        .default_target = .{ .cpu_arch = .x86_64, .os_tag = .windows, .abi = .gnu },
    });
    const optimize = b.standardOptimizeOption(.{});

    const mod = b.createModule(.{
        .target = target,
        .optimize = optimize,
        .link_libc = true,
    });
    mod.addCSourceFiles(.{
        .files = &.{ "FullControlX.c", "MainWindow.c", "NotifyIcon.c" },
    });
    // Icon + comctl32 v6 manifest (Zig compiles .rc files itself).
    mod.addWin32ResourceFile(.{ .file = b.path("Resorces.rc") });
    mod.linkSystemLibrary("user32", .{});
    mod.linkSystemLibrary("shell32", .{});
    mod.linkSystemLibrary("comctl32", .{});
    mod.linkSystemLibrary("gdi32", .{}); // TextOut in the window paint

    const exe = b.addExecutable(.{
        .name = "FullControlX",
        .root_module = mod,
    });
    // GUI app: WinMain entry, no console window.
    exe.subsystem = .windows;
    b.installArtifact(exe);
}
