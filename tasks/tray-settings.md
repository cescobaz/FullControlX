# Tray apps: a settings window

## Problem

The two tray apps, macOS (`xcode/FullControlX/AppDelegate.swift`) and Windows
(`windows/FullControlX/`), start FullControlX-web with fixed values, and the
user cannot change any of them without editing files:

| Setting | macOS today | Windows today |
| --- | --- | --- |
| Start at login | no | no (planned only as an installer checkbox, see `windows-installer.md`) |
| Port | `4043`, in `port` | `4043`, in `SERVER_PORT` (`Server.c`) |
| Host | `0.0.0.0`, in `listenHost` | `0.0.0.0`, in the command line (`Server.c`) |
| Password | random, in the user defaults (`fcxWebPassword`) | random, in `%LOCALAPPDATA%\FullControlX\password.txt` |

Add a **Settings** window, opened from the tray menu, where the user controls:

1. **Start at login**: on or off.
2. **Port**: the port the server listens on.
3. **Host**: the address the server listens on.
4. **Password**: the URL password.

## Behavior

- Tray menu: `Open FullControlX`, `Settings…`, separator, `Quit`. On macOS the
  item now called "FullControlX settings" opens the web page: rename it to
  "Open FullControlX", like on Windows.
- One window only: a second `Settings…` brings the open one to the front.
- Save checks every field first and shows what is wrong next to the field;
  nothing is saved while one field is wrong.
- When port, host or password change, save, then restart the server (stop it,
  start it with the new flags). If it does not start (the port is taken, the
  address is not on this computer), say so in the window and keep the window
  open; do not quit the app.
- Start at login applies at once, without a server restart.
- The values go to the server as flags (`--host`, `--port`, `--password`), as
  today: never as `FCX_*` variables.

### Fields

- **Start at login**: a checkbox. It shows the real state of the system, not
  only what the app saved: the user can turn it off from the system settings.
- **Port**: a number, 1 to 65535. Below 1024 may need admin rights on some
  systems: allow it, the restart reports the failure.
- **Host**: a choice rather than free text:
  - *All networks* (`0.0.0.0`): the default, phones on the LAN can connect.
  - *This computer only* (`127.0.0.1`).
  - *Custom*: a text field for one address (IPv4 or IPv6) of this computer.
    Validate the syntax; the restart tells if it is not on this computer.
- **Password**: a text field, a **Generate** button (16 random bytes in hex,
  as today) and a **Copy link** button (the URL with the password).
  - Only the characters FullControlX-web accepts: letters, digits and
    `- . _ ~` (see `FullControlX-web/src/Password.zig`, `PASSWORD_CHARS` in
    `Password.c`), and the same maximum length.
  - Warn under 12 characters: the password is the only thing between the LAN
    and the keyboard.
  - Changing it disconnects every phone: they need the new link. Say it next to
    the field.
- Show the resulting link under the fields, e.g.
  `http://192.168.1.10:4043/<password>/`, with the computer's LAN address when
  the host is *All networks*. Nice to have: a QR code of it.

## Storage

Keep one place per platform; the password stays where it is today, so an
upgrade keeps it.

- **macOS**: the user defaults, next to `fcxWebPassword`: `fcxWebPort`,
  `fcxWebHost`. Defaults when missing: `4043`, `0.0.0.0`.
- **Windows**: `%LOCALAPPDATA%\FullControlX\`. Either one `settings.ini`
  (`GetPrivateProfileStringW`/`WritePrivateProfileStringW`) next to
  `password.txt`, or the registry under `HKCU\Software\FullControlX`. The
  installer's uninstaller already asks before deleting that folder, so a file
  there is simpler.
- A value that cannot be read, or is not valid, falls back to its default; the
  app still starts.

## Start at login

- **macOS**: `SMAppService.mainApp.register()` / `unregister()`
  (ServiceManagement, macOS 13+). Read `SMAppService.mainApp.status` to show the
  checkbox; `.requiresApproval` means the user must allow it in System Settings
  > General > Login Items: say so and offer
  `SMAppService.openSystemSettingsLoginItems()`. Check the deployment target in
  `project.pbxproj`; below 13 it needs the old `SMLoginItemSetEnabled` helper.
- **Windows**: the value `FullControlX` under
  `HKCU\Software\Microsoft\Windows\CurrentVersion\Run`, set to the quoted path of
  the tray exe. The same key the installer checkbox writes
  (`windows-installer.md`), so both agree and the uninstaller removes it.
  Also check `HKCU\...\Explorer\StartupApproved\Run`: when the user disables
  the app in Task Manager > Startup, Windows writes there and the Run value
  stays. Show it as off in that case.

## Implementation notes

- **Windows**: a dialog from a resource (`Resorces.rc`, edit it with the
  resource editor so `resource.h` is regenerated, not by hand), run with
  `CreateDialogW` from `MainWindow.c` so the message loop keeps running. New
  files `Settings.c`/`Settings.h` for loading, validating and saving; keep
  `Password.c` for the password file. `Server.c` takes host and port instead of
  `SERVER_PORT`, and needs a restart path (`ServerStop` then `ServerStart`,
  ignoring the exit message of the old process). Follow the CLAUDE.md doc
  rules.
- **macOS**: an `NSWindow` (SwiftUI in an `NSHostingController` is fine) owned by
  `AppDelegate`. The app is an agent (no Dock icon): call
  `NSApp.activate(ignoringOtherApps: true)` so the window comes to the front.
  `runServer()` reads the settings each time; restarting clears the old
  `terminationHandler` first, as `applicationWillTerminate` does.
- The browser link (`open` on macOS, `ServerOpenBrowser` on Windows) uses the
  current port and password, not the constants.

## To decide

- Show the password in clear, or hidden with a button to show it? Suggested:
  in clear; it is in the link anyway.
- Start at login on by default on first launch? Suggested: off, and on Windows
  left to the installer checkbox.
- Linux has no tray app: settings stay flags and `FCX_*` variables there.

## To check

- Port already used by another program: clear error, app keeps running, the
  window keeps the values.
- Change port with a phone connected: the phone loses the connection, the new
  link works.
- Start at login: log out and in; turn it off from System Settings / Task
  Manager and reopen the window.
- Windows: Explorer restarted while the window is open; high DPI; keyboard only
  (Tab order, Enter saves, Esc closes).
- macOS: the window shows above other apps when opened from the menu bar.
