# Auto-update for the macOS and Windows apps

## Problem

The tray apps never learn about a new version. Users keep the one they
installed, security fixes included, until they look at the repo by themselves.
That matters here: the app opens a port on the LAN that controls the computer.

## Goal

Both tray apps check for a new version, show what is new, and install it with
one click, then start again. The tray menu gets `Check for Updates…`.

Linux is out of scope: the AUR package updates with the system.

## Needs first

- `github-release-on-tag.md`: published releases, where the updates are
  downloaded from. The Mac job in `ci.yml` is disabled now: turn it on again.
- `windows-installer.md`: the update on Windows *is* the new setup.exe.

macOS does not need the Windows installer: it can ship first.

## Suggested: Sparkle and WinSparkle

| | macOS | Windows |
| --- | --- | --- |
| Library | [Sparkle 2](https://sparkle-project.org/documentation/) | [WinSparkle](https://github.com/vslavik/winsparkle) 0.9 or later (MIT) |
| Added as | Swift package or framework | prebuilt `WinSparkle.dll` with a C API |
| Update file | the dmg we already build | the NSIS setup.exe |
| Feed | appcast (XML) | appcast (XML), same format |
| Signature | EdDSA | EdDSA, compatible with Sparkle's |

Same model on both: an **appcast**, an XML file with the versions, the download
links and their signatures. The app has the public key built in and refuses a
file not signed with the private key.

Not chosen: our own updater (download, verify, replace a running app: easy to
get wrong, and a hole there gives away the computer).

## Hosting: GitHub Releases, no server of ours

Attach the appcasts to every release. This URL always points to the latest one
(drafts and pre-releases excluded):

- `https://github.com/cescobaz/FullControlX/releases/latest/download/appcast-macos.xml`
- `https://github.com/cescobaz/FullControlX/releases/latest/download/appcast-windows.xml`

Two files, so each job makes its own. The links inside point to the files of
the release tag. The feed URL is built into every shipped app: it cannot
change later without breaking the updates of the old versions.

## What to implement

### 1. Signing key

- Make one EdDSA key pair with Sparkle's `generate_keys`.
- Private key: a repository secret (e.g. `UPDATE_ED_KEY`), plus an offline
  backup. **If it is lost, installed apps may not accept updates any more.**
  Never in the repo.
- Public key: in the two apps, in the repo.
- This is separate from the Developer ID and Windows certificates: those are
  still needed for Gatekeeper and SmartScreen.

### 2. macOS

- Add Sparkle to `xcode/FullControlX.xcodeproj`, with a pinned version.
- `Info.plist`: `SUFeedURL`, `SUPublicEDKey`.
- `AppDelegate.swift`: own an `SPUStandardUpdaterController`; menu item
  `Check for Updates…` calls its `checkForUpdates(_:)`.
- The app has no Dock icon, so an update window may open behind the others:
  use Sparkle's
  [gentle reminders](https://sparkle-project.org/documentation/gentle-reminders/).
- Signing: `build.sh` runs a plain `xcodebuild build`, not archive and export,
  so Sparkle's helpers are not re-signed for us, and notarization would reject
  them. Sign them in `build.sh` from the inside out, with the hardened
  runtime: `Autoupdate`, `Updater.app`, the XPC services, then
  `Sparkle.framework`, then the app. Do not sign with `--deep`. The app is not
  sandboxed: the XPC services are not needed and can be removed.
- **Version**: Sparkle compares `CFBundleVersion`, which is `BUILD_NUMBER`: the
  CI run number on CI, but `1` by default. It must grow with every release. Use
  the version from `build.zig.zon` for it instead, so a local build does
  not look older than every release.
- Quitting for the update goes through `applicationWillTerminate`, which
  stops FullControlX-web: check that it does.

### 3. Windows

- Ship `WinSparkle.dll` (x64) next to `FullControlX.exe`: `build.zig` links and
  installs it, the installer includes it. Fetch the release zip through
  `build.zig.zon`, with its hash, rather than committing the DLL.
- New files `Update.c`/`Update.h` (CLAUDE.md doc rules): set the feed URL, the
  key (`win_sparkle_set_eddsa_public_key`) and the app name and version
  (`win_sparkle_set_app_details`), start after the main window exists, clean up
  on exit.
- Tray menu item `Check for Updates…`.
- The app has no version today: pass the one of `build.zig.zon` from
  `build.zig` to the C code, and add a `VERSIONINFO` resource.
- When the update asks the app to quit, close the main window the normal way,
  so FullControlX-web stops too: Windows cannot replace a running exe.
  WinSparkle's callbacks may come from another thread: post `WM_CLOSE`, do
  not call the window code directly.
- The installer must work as an update: no questions, keep the install folder,
  the password and the start-at-login choice, then start the app again. NSIS
  has `/S` for silent. The install is per user, so no admin prompt.

### 4. CI

In the release job, after the dmg and the setup.exe are signed (signing or
stapling changes the file, so the EdDSA signature comes last):

1. sign each file with the EdDSA key,
2. write the two appcasts (`generate_appcast` on macOS; a small script or
   template for Windows), with the release notes or a link to them,
3. upload them with the other files, and publish the release only when all
   are there: a published release without appcasts breaks the feed URL.

Fail the job when the key is missing or the tag does not match the version.

## To decide

- Check automatically by default? Sparkle asks the user on the second launch.
  Suggested: keep that. The check contacts GitHub: say it in the README.
- Install in the background without asking? Suggested: no. The restart
  disconnects the phones.
- An "Automatically check for updates" checkbox in the settings window
  (`tray-settings.md`)?
- winget: it can update the app too. Both run the same setup.exe, so they
  should agree on the installed version (`DisplayVersion` in the Uninstall key).

## Not confirmed yet

Read these in the docs before starting:

- Sparkle: the current version and its minimum macOS (we support 12); how
  `generate_appcast` / `sign_update` take the key on CI, without a Keychain
  (`generate_appcast -h`); that a Swift package works with `xcodebuild -target`,
  as `build.sh` uses (else `-scheme`, or the framework by hand).
- WinSparkle ([docs](https://winsparkle.org/)): linking the prebuilt DLL with
  Zig's MinGW target; how the appcast passes silent flags to the installer; the
  name of the shutdown callbacks.

## To check

- Update from version N to N+1 on both systems, from a real download: the new
  version runs, the password is the same, the phone reconnects with the same link.
- After the update macOS still grants Accessibility to the app (same signing
  identity), so mouse and keyboard work.
- No FullControlX-web left running from the old version; the port is free.
- A changed file or a wrong signature: refused, the old version keeps working.
- Offline, or the feed gives 404: no error at startup, a clear one from the menu.
- Already on the latest version: the menu item says so.
- macOS: the app started from the dmg or from Downloads (read-only or
  translocated): a clear message, no crash.
