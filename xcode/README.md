# FullControlX - Xcode Mac App

This is the Xcode Mac App project. It is just a "wrapper app" that includes `FullControlX-web` and exposes a minimal UI for the end user.
It is an App without Dock icon, but with a status bar menu.

The build phase runs `zig build -Doptimize=ReleaseSafe` in
`../FullControlX-web` (so Zig, Node.js and pnpm must be in
`/opt/homebrew/bin` or on the `PATH`) and copies `FullControlX-web` into the app
bundle. `FullControlX-web` has the device code built in, so there is no separate
driver binary.

On launch it starts `FullControlX-web` (see `FullControlX/AppDelegate.swift`) on
`0.0.0.0:4043`, so phones on the local network can reach it, with a random
URL password generated once per install and kept in the user defaults. The
menu opens the web app (`http://localhost:4043/<password>/`; its Info page
shows the QR code for the phone) or quits, which also stops the server.

Not tested on a Mac yet: the macOS build of `FullControlX-lib` is unverified (see
`../tasks/macos-build-untested.md`), and `FullControlX-web` has only been built and
run on Linux.
