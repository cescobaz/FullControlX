# FullControl X - Driver

`fcxd` simulates a keyboard and a mouse. It is two things:

* a Zig library (the `fcxd` module), which the web server (`../fcx-web`)
  embeds;
* a standalone program that takes requests on standard input and writes the
  responses to standard output (described below).

Request parsing and handling are written in Zig (`src/*.zig`); the
OS-specific device code is C or Objective-C (`src/linux`, `src/mac`,
`src/windows`).

Current OS support:

* Linux: mouse, keyboard, system info
* macOS: mouse, keyboard, system info
* Windows: mouse and system info; keyboard not implemented yet

## Usage

Launch the executable, write requests to its standard input and read the
responses from its standard output. Log messages (info, warnings, errors,
debug) go to standard error.

### Request

A request is a JSON array, followed by a NUL byte (`\0`):

```
[ <id>, "command", <arg_1>, <arg_2>, ... ]\0
```

* `<id>` is a non-negative integer (32-bit). The response carries the same id.
* Every request must end with `\0`. A request can arrive split across several
  reads; nothing is handled until its `\0` arrives.
* Arguments are positional, and their number and types are checked.

Commands (see `Request.Cmd` and `Request.Payload` in
[src/Request.zig](src/Request.zig)):

| Command | Arguments |
|---|---|
| `mouse_move` | `x`, `y` (integers, relative move in pixels) |
| `mouse_drag` | `x`, `y` (integers, relative) |
| `mouse_scroll_wheel` | `x`, `y` (integers; the larger one picks the axis) |
| `mouse_left_down`, `mouse_left_up`, `mouse_left_click` | none |
| `mouse_right_click`, `mouse_double_click` | none |
| `keyboard_type_text` | `text` (string, UTF-8) |
| `keyboard_type_symbol` | `symbol` (string: a key name such as `left`, `volumeup`, `playpause`) |
| `keyboard_set_layout` | `layout` (string: an xkb layout, `it`, or `layout(variant)`, `de(nodeadkeys)`) |
| `system_info` | none |

**Keyboard layout (Linux).** The virtual keyboard sends key codes; the
desktop or console turns them back into characters with *its* layout. So
fcxd must know that layout to pick the right keys: it reads it from
libxkbcommon and xkeyboard-config, starting with `us`, and
`keyboard_set_layout` changes it for every client (it is not saved). An
unknown layout fails and keeps the old one. `keyboard_type_text` types every
character the layout has a key for (with Shift and/or AltGr) and fails if it
had to skip some: characters that need dead keys or Compose, for example
`é` on `us`. On macOS and Windows, `keyboard_set_layout` always fails: macOS
follows the system's input source.

`ui_apps`, `apps_observe` and `ignore_all` are accepted but answer
`"command not implemented"`: listing apps is a future feature (see the note
on top of [src/fcx_apps.h](src/fcx_apps.h)).

Example:

```sh
printf '[1,"system_info"]\0[2,"mouse_move",100,0]\0' | zig-out/bin/FullControlX | tr '\0' '\n'
```

### Response

One JSON object per request, followed by a NUL byte:

```
{"id": <id>, "error": null, "payload": null}\0
```

* `error` is `null` on success, or a message: `"unknown command"`,
  `"invalid params"`, `"invalid request"`, `"command not implemented"`, or
  `"<command> failed"` when the OS call failed.
* `payload` is `null`, or the command's data. `system_info` returns
  `os_version`, `username`, `full_user_name`, `home_directory`, `hostname`.
* A bad request never stops `fcxd`. Malformed JSON, or a request without a
  valid id, gets no response (it is logged to standard error and skipped).

### Warning

* The keyboard layout is fixed to US for now.
* The interface is not stable yet and may change.

## Build

### Requirements

* [Zig](https://ziglang.org/) 0.17
* Linux: `libxkbcommon` and `xkeyboard-config` (Arch: packages of the same names)
* macOS: minimum deployment target 10.11 (set by `build.zig`)
* Windows: nothing; cross-compile it (see below)

### Build with Zig

```sh
zig build
```

or use the script [build.sh](build.sh). Then run `zig-out/bin/FullControlX`.

From the repository root, `zig build` also builds `fcxd` (into the root
`zig-out/bin/`) together with `fcx-web`.

### Windows

Cross-compile from Linux or macOS. Zig ships the MinGW headers and import
libraries, so nothing else is needed:

```sh
zig build -Dtarget=x86_64-windows-gnu
```

Output: `zig-out/bin/FullControlX.exe`.

### Tests

```sh
zig build test    # every Zig test, plus the xkb layout tables on Linux
```

`test.sh` and `test/test.input` are out of date (see
`../tasks/test-input-missing-nul.md`).

## Project metadata

* Vendor: Francesco Burelli (https://cescobaz.com)
* Website: https://fullcontrol.cescobaz.com
* Maintainer: Francesco Burelli
* Description: A web remote for your PC/Mac

## Where are framework headers?

```
/Library/Developer/CommandLineTools/SDKs/MacOSX.sdk/System/Library/Frameworks
```
