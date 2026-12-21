# FullControlX

FullControlX is the official Open Source "spinoff" of the commercial app [FullControl](https://fullcontrol.cescobaz.com).
It is a web remote control for your PC/Mac: open a page on your phone and use it as a trackpad and keyboard.
It works on Linux and macOS; Windows support is in progress.

## Features

* Linux support via `uinput`, so it works on every display server: vconsole, Wayland and Xorg/X11
* macOS support via `HID API`, starting from macOS 10.11
* Windows support via `SendInput` (in progress: mouse and system info work, keyboard not yet)
* Keyboard based on a configured layout (Linux and macOS)
* Mouse with multitouch support for movement, click, double click, right click, scroll and drag
* Special keyboard commands: volume up/down, mute, play/pause, back, forward, brightness up/down and arrows

## Screenshots

<div style="display: flex;">
<img src="screenshots/Tools.PNG" width="200" />
<img src="screenshots/Trackpad.PNG" width="200" />
<img src="screenshots/Keyboard.PNG" width="200" />
</div>

## Requirements

* [Zig](https://ziglang.org/) 0.17
* [Elixir](https://elixir-lang.org/) 1.14 or newer, with Erlang/OTP
* Linux: the `keymap` and `kbdfile` libraries (package `kbd`), and write
  access to `/dev/uinput`

No other C libraries are needed: `fcxd` has no json-c dependency any more.

## Usage

From the repository root:

```sh
zig build run
```

This builds `fcxd` into `zig-out/bin/`, fetches and compiles the web app
dependencies (`mix deps.get`, `mix compile`) and starts the Phoenix server.
When it is up, it prints a QR code and the URL in the console: scan it with
your phone or open the URL in a browser. The server listens on port 4042, on
all network interfaces, so your phone can reach it on the local network.

`zig build` alone builds everything without starting the server.

### Windows (cross-compiled from Linux or macOS)

The root build does not target Windows yet. Build the two Windows programs on
their own; both cross-compile with nothing else installed:

```sh
cd fcxd && zig build -Dtarget=x86_64-windows-gnu   # fcxd/zig-out/bin/FullControlX.exe
cd windows/FullControlX && zig build                 # tray app, zig-out/bin/FullControlX.exe
```

## Architecture

```
┌───────────┐
│           │
│  browser  │
│           │
└─────┬─────┘
      │
      │ HTTP websocket
┌─────▼─────┐
│           │
│  fcx-web  │
│           │
└─────┬─────┘
      │
      │ std I/O (NUL-framed JSON)
┌─────▼─────┐
│           │
│   fcxd    │
│           │
└─────┬─────┘
      │
      │ C API
┌─────▼─────┐
│           │
│    OS     │
│           │
└───────────┘
```

## Repository structure

* `fcxd` (FullControlX Driver): talks to the OS to move the mouse and type. Request handling is in Zig; the OS-specific code is C (Linux, Windows) and Objective-C (macOS)
* `fcx-web` (FullControlX WebApp): an Elixir Phoenix LiveView web app that launches `fcxd` and talks to it
* `xcode`: the macOS wrapper app (status bar menu) that embeds `fcxd` and `fcx-web`
* `windows/FullControlX`: the Windows tray app, the future Windows wrapper (still a skeleton)
* `tasks`: known problems and planned work, one markdown file each

If you need more details please read the README.md in each subfolder.

## Roadmap

* Publish a Mac App release ready to use for Intel and Apple Silicon (a .dmg image)
* Finish Windows support: keyboard, and a tray app that runs `fcx-web` and `fcxd` (see `tasks/`)
