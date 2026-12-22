# FullControlX

FullControlX is the official Open Source "spinoff" of the commercial app [FullControl](https://fullcontrol.cescobaz.com).
It is a web remote control for your PC/Mac: open a page on your phone and use it as a trackpad and keyboard.
It works on Linux, macOS and Windows (no installer for Windows yet).

## Features

* Linux support via `uinput`, so it works on every display server: vconsole, Wayland and Xorg/X11
* macOS support via `HID API`, starting from macOS 10.11 (the Mac app needs macOS 12)
* Windows support via `SendInput`, with a tray app that runs the server
* Keyboard based on a configured layout (Linux and macOS)
* Mouse with multitouch support for movement, click, double click, right click, scroll and drag
* Special keyboard commands: volume up/down, mute, play/pause, back, forward, brightness up/down and arrows

## Screenshots

<div style="display: flex;">
<img src="assets/screenshots/Tools.PNG" width="200" />
<img src="assets/screenshots/Trackpad.PNG" width="200" />
<img src="assets/screenshots/Keyboard.PNG" width="200" />
</div>

## Requirements

* [Zig](https://ziglang.org/) 0.17
* [bun](https://bun.sh/), at build time only, for the web UI (skip it with
  `-Dui=false`)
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

The root build does not target Windows yet. Build the tray app, which builds
the server too; they cross-compile with nothing else installed (bun only for
the web UI):

```sh
cd windows/FullControlX && zig build  # zig-out/bin/FullControlX.exe and FullControlX-web.exe
```

Copy both programs to the same folder on Windows and run `FullControlX.exe`: it
starts the server on port 4043 and shows an icon in the notification area,
whose menu opens the web app or quits. The password in the URL is created once
and kept in `%LOCALAPPDATA%\FullControlX\password.txt`; to change it, edit the
file and start the app again.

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
* `windows/FullControlX`: the Windows tray app that bundles and starts `FullControlX-web`
* `tasks`: known problems and planned work, one markdown file each

If you need more details please read the README.md in each subfolder.

## Roadmap

* Publish a Mac App release ready to use for Intel and Apple Silicon (a .dmg image)
* A signed installer for Windows (see `tasks/windows-installer.md`)
