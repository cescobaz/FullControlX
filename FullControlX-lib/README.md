# FullControlX-lib

The core of FullControlX: it moves the mouse, types on the keyboard and
reads system info. It is a Zig library (the `FullControlX-lib` module) with
no I/O and no JSON. You give it a typed `Request` and get back a typed
`Response`. The transport is the front end's job (`../FullControlX-web`).
The JSON wire format is in `../FullControlX-lib-json`.

The Zig code is in `src/*.zig`. The OS device code is C or Objective-C
(`src/linux`, `src/mac`, `src/windows`).

Current OS support:

* Linux: mouse, keyboard, system info
* macOS: mouse, keyboard, system info
* Windows: mouse, keyboard, system info. No brightness keys: Windows has no
  virtual key for them

## Usage

```zig
const fcx = @import("FullControlX-lib");

var devices = fcx.Devices.init(); // sets the locale, opens mouse and keyboard
defer devices.deinit();

var arena = std.heap.ArenaAllocator.init(gpa);
defer arena.deinit();
const response = try devices.handle(arena.allocator(), .{
    .id = 1,
    .payload = .{ .mouse_move = .{ .x = 100, .y = 0 } },
});
// response.err is null on success, else a message.
```

`Devices` is not thread-safe: callers that share one must serialize access.

### Request

`Request` is `{ id, payload }`. `payload` is a tagged union with one params
struct per command (see `Request.Cmd` and `Request.Payload` in
[src/Request.zig](src/Request.zig)):

| Command | Params |
|---|---|
| `mouse_move` | `x`, `y` (`i32`, relative move in pixels) |
| `mouse_drag` | `x`, `y` (`i32`, relative) |
| `mouse_scroll_wheel` | `x`, `y` (`i32`; the larger one picks the axis) |
| `mouse_left_down`, `mouse_left_up`, `mouse_left_click` | none |
| `mouse_right_click`, `mouse_double_click` | none |
| `keyboard_type_text` | `text` (UTF-8) |
| `keyboard_type_symbol` | `symbol` (a key name such as `left`, `volumeup`, `playpause`) |
| `keyboard_set_layout` | `layout` (an xkb layout, `it`, or `layout(variant)`, `de(nodeadkeys)`) |
| `system_info` | none |

`ui_apps`, `apps_observe` and `ignore_all` exist but answer
`"command not implemented"`: listing apps is a future feature (see the note
on top of [src/fcx_apps.h](src/fcx_apps.h)).

### Response

`Response` is `{ id, err, payload }` ([src/Response.zig](src/Response.zig)):

* `id` is the request's id.
* `err` is null on success, or a message: `"<command> failed"` when the OS
  call failed, `"command not implemented"`.
* `payload` is null, or the command's data. `system_info` returns
  `os_version`, `username`, `full_user_name`, `home_directory`, `hostname`.

A failed command is a failure `Response`, not a Zig error. `handle` only
returns an error when it runs out of memory.

### Keyboard layout (Linux)

The virtual keyboard sends key codes; the desktop or console turns them back
into characters with *its* layout. So the library must know that layout to
pick the right keys: it reads it from libxkbcommon and xkeyboard-config,
starting with `us`, and `keyboard_set_layout` changes it (it is not saved).
An unknown layout fails and keeps the old one. `keyboard_type_text` types
every character the layout has a key for (with Shift and/or AltGr) and fails
if it had to skip some: characters that need dead keys or Compose, for
example `é` on `us`. On macOS and Windows, `keyboard_set_layout` always
fails: macOS follows the system's input source, and Windows types any
character without a layout.

## Build

### Requirements

* [Zig](https://ziglang.org/) 0.17
* Linux: `libxkbcommon` and `xkeyboard-config` (Arch: packages of the same names)
* macOS: minimum deployment target 10.11 (set by `build.zig`)
* Windows: nothing; cross-compile it (`-Dtarget=x86_64-windows-gnu`). Zig
  ships the MinGW headers and import libraries.

### Use it from another package

In `build.zig.zon`:

```zig
.fullcontrolx_lib = .{ .path = "../FullControlX-lib" },
```

In `build.zig`:

```zig
const lib = b.dependency("fullcontrolx_lib", .{ .optimize = optimize });
exe_mod.addImport("FullControlX-lib", lib.module("FullControlX-lib"));
```

The module carries the C code and the system libraries, so importing it is
enough to link. Its target is this package's (the macOS 10.11 deployment
target on darwin hosts): pass `.target` only when the user asked for one,
and build your module for `lib.module(...).resolved_target`.

### Tests

```sh
zig build test    # every Zig test, plus the xkb layout tables on Linux
```

## Project metadata

* Vendor: Francesco Burelli (https://cescobaz.com)
* Website: https://fullcontrol.cescobaz.com
* Maintainer: Francesco Burelli
* Description: A web remote for your PC/Mac

## Where are framework headers?

```
/Library/Developer/CommandLineTools/SDKs/MacOSX.sdk/System/Library/Frameworks
```
