const std = @import("std");

// Although this function looks imperative, note that its job is to
// declaratively construct a build graph that will be executed by an external
// runner.
pub fn build(b: *std.Build) void {
    const host_is_darwin = @import("builtin").os.tag.isDarwin();

    // macOS deployment target is 10.11. The OS tag must be set explicitly (.macos)
    // alongside os_version_min, otherwise the target resolves to an unspecified
    // "native" OS. Gated to darwin hosts so native Linux builds are unaffected. This
    // stamps the binary's LC_VERSION_MIN_MACOSX = 10.11 so it can actually run on that
    // deployment target.
    const default_target: std.Target.Query = if (host_is_darwin)
        .{
            .os_tag = .macos,
            .os_version_min = .{ .semver = .{ .major = 10, .minor = 11, .patch = 0 } },
        }
    else
        .{};
    const target = b.standardTargetOptions(.{ .default_target = default_target });
    const optimize = b.standardOptimizeOption(.{});

    const is_darwin = target.result.os.tag.isDarwin();
    const is_windows = target.result.os.tag == .windows;

    // Pinning os_version_min makes the target "non-native", so Zig no longer
    // auto-injects the macOS SDK for system headers, frameworks and libSystem. Point
    // each module at the active SDK explicitly. (Per-module paths were chosen because a
    // global b.sysroot rebased json-c's homebrew -L path under the SDK. json-c is gone
    // now, so b.sysroot may work, but that is untested.)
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
    // System libraries are linked on the executable module, not here: linking them
    // on the static-library module bakes the system .so files into libFullControlX_s.a
    // as archive members, which the final link then rejects ("neither ET_REL nor LLVM
    // bitcode"). The lib's sources still compile because all required headers
    // (keymap, kbdfile) live under the default /usr/include search path.
    //
    // fcx_apps (ui_apps / apps_observe) is a future feature: its sources
    // (fcx_apps.h, mac/fcx_apps.m, linux/fcx_apps.c) are kept but not built.
    lib_mod.addCMacro("FCX_LOG_LEVEL", log_level);
    lib_mod.addCSourceFiles(.{
        .root = b.path("src"),
        .files = &.{
            "logger.c",
            "fcx_app.c",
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
                "fcx_keyboard.c",
            },
            .flags = cflags,
        });
    }

    const lib = b.addLibrary(.{
        .name = "FullControlX_s",
        .root_module = lib_mod,
        .linkage = .static,
    });
    b.installArtifact(lib);

    const exe_mod = b.createModule(.{
        // On darwin the entry point stays ObjC (main.m, added below as a C source
        // with no Zig root); the Zig pipeline is linked in as a static library
        // (runner_lib) and called over its C ABI. On Linux main is Zig (main.zig),
        // so it is the module root and imports the Runner directly — no C shim.
        .root_source_file = if (is_darwin) null else b.path("src/main.zig"),
        .target = target,
        .optimize = optimize,
        .link_libc = true,
    });
    exe_mod.addCMacro("FCX_LOG_LEVEL", log_level);
    exe_mod.linkLibrary(lib);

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

    // fcxd as a Zig library, for other Zig programs (fcx-web-zig) that take
    // this package as a dependency: `dep.module("fcxd")`. Root is
    // src/fcxd.zig (Runner, Request, Response, Devices, c). It carries the C
    // lib and the system libraries, so importing it is enough to link.
    // Its target is this package's, so dependents pass `.target` through.
    const fcxd_mod = b.addModule("fcxd", .{
        .root_source_file = b.path("src/fcxd.zig"),
        .target = target,
        .optimize = optimize,
        .link_libc = true,
    });
    fcxd_mod.addImport("c", c_mod);
    fcxd_mod.linkLibrary(lib);
    if (is_darwin) {
        if (sdk_frameworks) |p| fcxd_mod.addSystemFrameworkPath(p);
        if (sdk_include) |p| fcxd_mod.addSystemIncludePath(p);
        if (sdk_lib) |p| fcxd_mod.addLibraryPath(p);
    } else if (is_windows) {
        fcxd_mod.linkSystemLibrary("user32", .{});
        fcxd_mod.linkSystemLibrary("advapi32", .{});
    } else {
        fcxd_mod.linkSystemLibrary("keymap", .{});
        fcxd_mod.linkSystemLibrary("kbdfile", .{});
    }

    // `zig build test`: unit tests of the Zig pipeline, through the module.
    const lib_tests = b.addTest(.{ .root_module = fcxd_mod });
    const test_step = b.step("test", "Run the Zig unit tests");
    test_step.dependOn(&b.addRunArtifact(lib_tests).step);

    if (is_darwin) {
        if (sdk_frameworks) |p| exe_mod.addSystemFrameworkPath(p);
        if (sdk_include) |p| exe_mod.addSystemIncludePath(p);
        if (sdk_lib) |p| exe_mod.addLibraryPath(p);
        // main.m's #include "../fcx_app.h" needs src/ on the include path.
        exe_mod.addIncludePath(b.path("src"));
        exe_mod.addCSourceFile(.{ .file = b.path("src/mac/main.m"), .flags = cflags });

        // Zig request pipeline as a static library, called from main.m via its
        // C ABI (RunnerC.zig / fcx_runner.h). It imports the "c" module.
        const runner_mod = b.createModule(.{
            .root_source_file = b.path("src/RunnerC.zig"),
            .target = target,
            .optimize = optimize,
            .link_libc = true,
        });
        runner_mod.addImport("c", c_mod);
        const runner_lib = b.addLibrary(.{
            .name = "fcx_runner",
            .root_module = runner_mod,
            .linkage = .static,
        });
        exe_mod.linkLibrary(runner_lib);
    } else if (is_windows) {
        // SendInput / GetCursorPos (user32), GetUserNameA (advapi32). Zig ships
        // the MinGW import libs, so this cross-compiles with nothing installed.
        exe_mod.linkSystemLibrary("user32", .{});
        exe_mod.linkSystemLibrary("advapi32", .{});
        exe_mod.addImport("c", c_mod);
    } else {
        exe_mod.linkSystemLibrary("keymap", .{});
        exe_mod.linkSystemLibrary("kbdfile", .{});
        // main.zig (and the Runner it imports) import the "c" module.
        exe_mod.addImport("c", c_mod);
    }

    const exe = b.addExecutable(.{
        .name = "FullControlX",
        .root_module = exe_mod,
    });
    b.installArtifact(exe);

    const run_cmd = b.addRunArtifact(exe);
    run_cmd.step.dependOn(b.getInstallStep());
    run_cmd.addPassthruArgs();
    const run_step = b.step("run", "Run the app");
    run_step.dependOn(&run_cmd.step);
}
