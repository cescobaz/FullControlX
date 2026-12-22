# FullControlX - Xcode Mac App

This is the Xcode Mac App project. It is just a "wrapper app" that includes `FullControlX-web` and exposes a minimal UI for the end user.
It is an App without Dock icon, but with a status bar menu.
It runs on macOS 12 and later: Xcode no longer builds for older deployment targets.

The build phase runs `zig build -Doptimize=ReleaseSafe` in
`../FullControlX-web` (so Zig and bun must be in
`/opt/homebrew/bin` or on the `PATH`) once per arch in `ARCHS` (arm64 for
macOS 11+, x86_64 for 10.11+), merges the builds with `lipo` into one
universal binary and copies it into the app bundle. `FullControlX-web` has the device code built in, so there is no separate
driver binary. The phase also signs `FullControlX-web` with the app's identity
and the hardened runtime: notarization rejects a bundle with an unsigned binary.

## Build without opening Xcode

```sh
xcode/build.sh app          # Debug -> xcode/build/Debug/FullControlX.app
xcode/build.sh app --run    # the same, then run it with its logs here
xcode/build.sh dmg          # Release, Developer ID -> xcode/build/FullControlX-<version>.dmg
```

`dmg` notarizes and staples when it finds credentials. Save them once with
`xcrun notarytool store-credentials fcx-notary`, then run
`NOTARY_PROFILE=fcx-notary xcode/build.sh dmg`. `SIGN_IDENTITY=-` builds
ad hoc, without a cert. The other options are at the top of `build.sh`.

CI (`.github/workflows/ci.yml`) runs `build.sh dmg` too. The secrets it needs
are listed at the top of that file.

On launch it starts `FullControlX-web` (see `FullControlX/AppDelegate.swift`) on
`0.0.0.0:4043`, so phones on the local network can reach it, with a random
URL password generated once per install and kept in the user defaults. The
menu opens the web app (`http://localhost:4043/<password>/`; its Info page
shows the QR code for the phone) or quits, which also stops the server.

Not tested on a Mac yet: the macOS build of `FullControlX-lib` is unverified (see
`../tasks/macos-build-untested.md`), and `FullControlX-web` has only been built and
run on Linux.
