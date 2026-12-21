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
* [Node.js](https://nodejs.org/) and [pnpm](https://pnpm.io/), at build time
  only, for the web UI (skip them with `-Dui=false`)
* Linux: `libxkbcommon` and `xkeyboard-config`, and write access to
  `/dev/uinput`

No other C libraries are needed: `fcxd` has no json-c dependency any more.

## Usage

From the repository root:

```sh
zig build run
```

This builds `fcxd` and `fcx-web` into `zig-out/bin/` and starts `fcx-web`.
It prints the URL, with a random password in its path. By default it only
listens on 127.0.0.1; to reach it from your phone on the local network:

```sh
zig build run -- --host 0.0.0.0
```

Then open the printed URL with your machine's LAN address, or open it on the
computer and scan the QR code on the Info page. See
[fcx-web/README.md](fcx-web/README.md) for the port, the password and the
other options.

`zig build` alone builds everything without starting the server, and
`zig build test` runs the tests. On Arch Linux, the `fcx-web` AUR package
(`aur/fcx-web`) installs it with a systemd user service.

### Windows (cross-compiled from Linux or macOS)

The root build does not target Windows yet. Build the Windows programs on
their own; they cross-compile with nothing else installed (Node.js and pnpm
only for the web UI):

```sh
cd fcx-web && zig build -Dtarget=x86_64-windows-gnu  # fcx-web/zig-out/bin/fcx-web.exe
cd fcxd && zig build -Dtarget=x86_64-windows-gnu     # fcxd/zig-out/bin/FullControlX.exe
cd windows/FullControlX && zig build                   # tray app, zig-out/bin/FullControlX.exe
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
│  fcx-web  │
│ ┌───────┐ │
│ │ fcxd  │ │  (Zig library)
│ └───────┘ │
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
* `fcxd` also builds as a standalone program that takes NUL-framed JSON requests on standard input
* `fcx-web` (FullControlX WebApp): the web server and phone UI, in Zig and Preact; it embeds `fcxd` as a library
* `xcode`: the macOS wrapper app (status bar menu) that bundles and starts `fcx-web`
* `aur/fcx-web`: the Arch Linux (AUR) package of `fcx-web`
* `windows/FullControlX`: the Windows tray app, the future Windows wrapper (still a skeleton)
* `tasks`: known problems and planned work, one markdown file each

If you need more details please read the README.md in each subfolder.

## Roadmap

* Publish a Mac App release ready to use for Intel and Apple Silicon (a .dmg image)
* Finish Windows support: keyboard, and a tray app that runs `fcx-web` (see `tasks/`)
