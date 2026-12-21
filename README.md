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

No other C libraries are needed.

## Usage

From the repository root:

```sh
zig build run
```

This builds `FullControlX-web` into `zig-out/bin/` and starts it.
It prints the URL, with a random password in its path. By default it only
listens on 127.0.0.1; to reach it from your phone on the local network:

```sh
zig build run -- --host 0.0.0.0
```

Then open the printed URL with your machine's LAN address, or open it on the
computer and scan the QR code on the Info page. See
[FullControlX-web/README.md](FullControlX-web/README.md) for the port, the password and the
other options.

`zig build` alone builds everything without starting the server, and
`zig build test` runs the tests. On Arch Linux, the `fullcontrolx-web` AUR
package (`aur/fullcontrolx-web`) installs it with a systemd user service.

### Windows (cross-compiled from Linux or macOS)

The root build does not target Windows yet. Build the Windows programs on
their own; they cross-compile with nothing else installed (Node.js and pnpm
only for the web UI):

```sh
cd FullControlX-web && zig build -Dtarget=x86_64-windows-gnu  # zig-out/bin/FullControlX-web.exe
cd windows/FullControlX && zig build                            # tray app, zig-out/bin/FullControlX.exe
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
┌─────▼───────────────────────┐
│ FullControlX-web            │
│ ┌─────────────────────────┐ │
│ │ FullControlX-lib-json   │ │  JSON <-> Request / Response
│ └────────────┬────────────┘ │
│ ┌────────────▼────────────┐ │
│ │ FullControlX-lib        │ │  Request -> devices -> Response
│ └─────────────────────────┘ │
└─────┬───────────────────────┘
      │
      │ C API
┌─────▼─────┐
│           │
│    OS     │
│           │
└───────────┘
```

## Repository structure

* `FullControlX-lib`: the core. It talks to the OS to move the mouse and type, and takes a typed `Request` and gives a typed `Response`. No I/O, no JSON. Zig, with C (Linux, Windows) and Objective-C (macOS) for the OS code
* `FullControlX-lib-json`: `Request` and `Response` to and from JSON. No I/O
* `FullControlX-web`: the web server and phone UI, in Zig and Preact, on the two libraries above
* `xcode`: the macOS wrapper app (status bar menu) that bundles and starts `FullControlX-web`
* `aur/fullcontrolx-web`: the Arch Linux (AUR) package of `FullControlX-web`
* `windows/FullControlX`: the Windows tray app, the future Windows wrapper (still a skeleton)
* `tasks`: known problems and planned work, one markdown file each

If you need more details please read the README.md in each subfolder.

## Roadmap

* Publish a Mac App release ready to use for Intel and Apple Silicon (a .dmg image)
* Finish Windows support: keyboard, and a tray app that runs `FullControlX-web` (see `tasks/`)
