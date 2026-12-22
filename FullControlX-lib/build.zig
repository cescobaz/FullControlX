//! FullControlX-lib: the device code (C / Objective-C per OS) and the Zig
//! Request/Response core, as the "FullControlX-lib" module. No executable.
//!   zig build test   -> the Zig tests (plus the xkb layout tables on Linux)
const std = @import("std");

/// Called by `zig build`: declares the options, artifacts and steps above.
pub fn build(b: *std.Build) void {
    const host_is_darwin = @import("builtin").os.tag.isDarwin();

    // macOS deployment target is 12, the same as the Mac app's. The OS tag must
    // be set explicitly (.macos) alongside os_version_min, otherwise the target
    // resolves to an unspecified "native" OS. Gated to darwin hosts so native Linux builds are unaffected. This
    // stamps the binary's minimum macOS version (12) so it can actually run on that
    // deployment target.
    const default_target: std.Target.Query = if (host_is_darwin)
        .{
            .os_tag = .macos,
            .os_version_min = .{ .semver = .{ .major = 12, .minor = 0, .patch = 0 } },
        }
    else
        .{};
    const target = b.standardTargetOptions(.{ .default_target = default_target });
    const optimize = b.standardOptimizeOption(.{});

    const is_darwin = target.result.os.tag.isDarwin();
    const is_windows = target.result.os.tag == .windows;

    // Pinning os_version_min makes the target "non-native", so Zig no longer
    // auto-injects the macOS SDK for system headers, frameworks and libSystem. Point
    // each module at the active SDK explicitly. A global sysroot is no way out: Zig
    // 0.17 has no b.sysroot, and the --sysroot flag reaches compile steps but not
    // translate-c.
    var sdk_frameworks: ?std.Build.LazyPath = null;
    var sdk_include: ?std.Build.LazyPath = null;
    var sdk_lib: ?std.Build.LazyPath = null;
    if (host_is_darwin and is_darwin) {
        const sdk = std.mem.trimEnd(u8, b.run(&.{ "xcrun", "--show-sdk-path" }), " \n\r");
        sdk_frameworks = .{ .cwd_relative = b.pathJoin(&.{ sdk, "System/Library/Frameworks" }) };
        sdk_include = .{ .cwd_relative = b.pathJoin(&.{ sdk, "usr/include" }) };
        sdk_lib = .{ .cwd_relative = b.pathJoin(&.{ sdk, "usr/lib" }) };
    }

    // Stay on strict ISO c99. On glibc (Linux), strict c99 (__STRICT_ANSI__) hides the
    // POSIX/BSD extensions the sources use (gmtime_r, clock_gettime, struct timespec,
    // CLOCK_* ids), so define _DEFAULT_SOURCE to re-expose them — it's exactly the
    // feature-test macro gnu99 would auto-define. Darwin's libc exposes these by default
    // and ignores _DEFAULT_SOURCE, so it's a no-op there and we leave it off.
    // Windows (MinGW) gates gmtime_r and friends behind _POSIX_C_SOURCE instead.
    const cflags: []const []const u8 = if (is_darwin)
        &.{"-std=c99"}
    else if (is_windows)
        &.{ "-std=c99", "-D_POSIX_C_SOURCE=200809L" }
    else
        &.{ "-std=c99", "-D_DEFAULT_SOURCE" };

    // FCX_LOG_LEVEL: 4 (debug) in Debug builds, 3 (info) otherwise. logger.h has no
    // default, so leaving it undefined would disable all logging.
    const log_level = if (optimize == .debug) "4" else "3";

    const lib_mod = b.createModule(.{
        .target = target,
        .optimize = optimize,
        .link_libc = true,
    });
    // System libraries are linked on the Zig module below, not here: linking them
    // on the static-library module bakes the system .so files into the archive
    // as members, which the final link then rejects ("neither ET_REL nor LLVM
    // bitcode"). The lib's sources still compile because all required headers
    // (xkbcommon) live under the default /usr/include search path.
    //
    // fcx_apps (ui_apps / apps_observe) is a future feature: its sources
    // (fcx_apps.h, mac/fcx_apps.m, linux/fcx_apps.c) are kept but not built.
    lib_mod.addCMacro("FCX_LOG_LEVEL", log_level);
    lib_mod.addCSourceFiles(.{
        .root = b.path("src"),
        .files = &.{
            "logger.c",
        },
        .flags = cflags,
    });
    if (is_darwin) {
        if (sdk_frameworks) |p| lib_mod.addSystemFrameworkPath(p);
        if (sdk_include) |p| lib_mod.addSystemIncludePath(p);
        lib_mod.linkFramework("CoreFoundation", .{});
        lib_mod.linkFramework("CoreGraphics", .{});
        lib_mod.linkFramework("AppKit", .{});
        lib_mod.linkFramework("IOKit", .{});
        lib_mod.linkFramework("Carbon", .{});
        lib_mod.addCSourceFiles(.{
            .root = b.path("src/mac"),
            .files = &.{
                "fcx_mouse.c",
                "fcx_system.m",
                "fcx_keyboard_symbols_map.c",
                "fcx_keyboard.c",
                "fcx_io_hid.c",
            },
            .flags = cflags,
        });
    } else if (is_windows) {
        lib_mod.addCSourceFiles(.{
            .root = b.path("src/windows"),
            .files = &.{
                "fcx_mouse.c",
                "fcx_system.c",
                "fcx_keyboard.c",
            },
            .flags = cflags,
        });
    } else {
        lib_mod.addCSourceFiles(.{
            .root = b.path("src/linux"),
            .files = &.{
                "fcx_mouse.c",
                "fcx_system.c",
                "fcx_keyboard_map.c",
                "fcx_xkb_table.c",
                "fcx_keyboard.c",
            },
            .flags = cflags,
        });
    }

    const lib = b.addLibrary(.{
        .name = "fcx_c",
        .root_module = lib_mod,
        .linkage = .static,
    });

    // The C headers the Zig sources need (src/c.h), translated into a "c" module
    // that they @import("c"). Zig 0.17 removed @cImport, so this replaces it. The
    // fcx_* symbols resolve at the final link against the C lib above.
    const c_headers = b.addTranslateC(.{
        .root_source_file = b.path("src/c.h"),
        .target = target,
        .optimize = optimize,
    });
    c_headers.addIncludePath(b.path("src"));
    if (is_windows) {
        c_headers.defineCMacro("_POSIX_C_SOURCE", "200809L");
    } else if (!is_darwin) {
        c_headers.defineCMacro("_DEFAULT_SOURCE", null);
    }
    if (sdk_frameworks) |p| c_headers.addSystemFrameworkPath(p);
    if (sdk_include) |p| c_headers.addSystemIncludePath(p);
    const c_mod = c_headers.createModule();

    // The library for other Zig packages (FullControlX-lib-json,
    // FullControlX-web): `dep.module("FullControlX-lib")`. Root is
    // src/root.zig (Request, Response, Devices, c). It carries the C lib and
    // the system libraries, so importing it is enough to link. Its target is
    // this package's, so dependents pass `.target` through.
    const fcx_mod = b.addModule("FullControlX-lib", .{
        .root_source_file = b.path("src/root.zig"),
        .target = target,
        .optimize = optimize,
        .link_libc = true,
    });
    fcx_mod.addImport("c", c_mod);
    fcx_mod.linkLibrary(lib);
    if (is_darwin) {
        if (sdk_frameworks) |p| fcx_mod.addSystemFrameworkPath(p);
        if (sdk_include) |p| fcx_mod.addSystemIncludePath(p);
        if (sdk_lib) |p| fcx_mod.addLibraryPath(p);
    } else if (is_windows) {
        fcx_mod.linkSystemLibrary("user32", .{});
        fcx_mod.linkSystemLibrary("advapi32", .{});
    } else {
        fcx_mod.linkSystemLibrary("xkbcommon", .{});
    }

    // `zig build test`: unit tests of the Zig pipeline, through the module.
    const lib_tests = b.addTest(.{ .root_module = fcx_mod });
    const test_step = b.step("test", "Run the Zig unit tests");
    test_step.dependOn(&b.addRunArtifact(lib_tests).step);
}
