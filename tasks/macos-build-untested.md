# macOS build untested after json-c removal and the Zig 0.17 port

## Problem

On branch `remove-json-c`, these changes were built and tested on Linux only:

- json-c removed: `fcx_request_handler.c/.h` deleted; `mac/fcx_apps.m` no
  longer built; the pkg-config json-c include lookup removed from
  `fcxd/build.zig` (now `FullControlX-lib/build.zig`).
- Zig 0.17 port: `@cImport` replaced by `src/c.h`, translated in `build.zig`
  (`addTranslateC`) into a `c` module.
- Later: the standalone fcxd program (`src/mac/main.m`, `RunnerC.zig`,
  `fcx_app.c`) was removed; only FullControlX-web is left.

What can break on macOS:

- `src/c.h` includes `locale.h`, `fcx_keyboard.h`, `fcx_mouse.h` and
  `fcx_system.h`. translate-c gets the SDK include and framework paths, but the mac
  headers may pull in more (Carbon, IOKit) than translate-c can handle.
- Check that nothing built in `mac/` includes the deleted
  `fcx_request_handler.h`, `fcx_app.h` or `fcx_apps.h`.
- The comment in `build.zig` says a global `b.sysroot` may work now that json-c
  is gone. Not tried.

## Fix

On a Mac, from the repository root: `zig build`, then `zig build run`, then try mouse, keyboard and
`system_info` from the web UI.

Also check, on a Mac:

- `FullControlX-web` never runs a `CFRunLoop` on the main thread, while the old
  standalone fcxd (`src/mac/main.m`, now removed) did. Check that mouse and
  keyboard events still work without it.
- The Xcode wrapper app (`xcode/`) builds `FullControlX-web` in its build phase and
  starts it on launch. Build it, launch it, open the menu's URL.
