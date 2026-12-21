# macOS build untested after json-c removal and the Zig 0.17 port

## Problem

On branch `remove-json-c`, these changes were built and tested on Linux only:

- json-c removed: `fcx_request_handler.c/.h` deleted; `mac/fcx_apps.m` no
  longer built; the pkg-config json-c include lookup removed from
  `fcxd/build.zig`.
- Zig 0.17 port: `@cImport` replaced by `src/c.h`, translated in `build.zig`
  (`addTranslateC`) into a `c` module that `RunnerC.zig` imports on macOS.

What can break on macOS:

- `src/c.h` includes `fcx_keyboard.h`, `fcx_mouse.h`, `fcx_system.h` and
  `unistd.h`. translate-c gets the SDK include and framework paths, but the mac
  headers may pull in more (Carbon, IOKit) than translate-c can handle.
- `main.m` still includes `fcx_app.h`. Check that nothing else in `mac/`
  includes the deleted `fcx_request_handler.h` or `fcx_apps.h`.
- The comment in `build.zig` says a global `b.sysroot` may work now that json-c
  is gone. Not tried.

## Fix

On a Mac: `zig build`, then `zig build run`, then try mouse, keyboard and
`system_info` from the web UI.

Also check, on a Mac:

- `fcx-web` embeds fcxd as a library and never runs a `CFRunLoop` on the main
  thread, while the standalone fcxd (`src/mac/main.m`) does. Check that mouse
  and keyboard events still work without it.
- The Xcode wrapper app (`xcode/`) builds `fcx-web` in its build phase and
  starts it on launch. Build it, launch it, open the menu's URL.
