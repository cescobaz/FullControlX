# Windows: implement the user app (windows/FullControlX)

## Problem

`windows/FullControlX` builds (`cd windows/FullControlX && zig build`) and
shows a tray icon, but it is still the Visual Studio tutorial skeleton:

- it opens a test window "Windows Desktop Guided Tour Application" that says
  "Hello, Windows desktop!",
- the tray tooltip says "Test application",
- the menu has **FullControl X** (opens the GitHub page) and **Quit**,
- it does not start fcxd or the web server.

## Goal

Do on Windows what the macOS wrapper app does (`xcode/FullControlX/AppDelegate.swift`):
a tray-only app (no window, no taskbar button) that bundles and runs
`fcx-web` + `fcxd` and gives the user a small menu.

## What to implement

1. **No main window.** Create a message-only or hidden window just to receive
   tray messages; don't show it. Remove the tutorial `WM_PAINT` code.
2. **Tray icon**: tooltip "FullControlX". Menu:
   - "Open FullControlX" -> open `http://localhost:<port>/` in the browser
     (`ShellExecuteW(..., L"open", url, ...)`, not `system("start ...")`,
     which flashes a console),
   - separator, "Quit".
   Re-add the icon when Explorer restarts (handle `TaskbarCreated`).
3. **Start the web server** on launch, like `runElixir` on macOS: run the
   `fcx-web` release (`bin/fullcontrol_x.bat start`, or the release's `erl`
   directly) with `CreateProcessW` and `CREATE_NO_WINDOW`, and environment:
   - `FCXD_PATH`: path to the bundled fcxd `FullControlX.exe`,
   - `DATABASE_PATH`: `%LOCALAPPDATA%\FullControlX\sqlite.db`,
   - `FILES_PATH`: `%LOCALAPPDATA%\FullControlX\files` (create it),
   - `SECRET_KEY_BASE`: generate once per install and store it next to the
     database. **Do not hard-code it** (the macOS app does: fix that too),
   - `PORT`, `PHX_HOST`, `PHX_SERVER=true`.
4. **Stop it on Quit** and on logoff/shutdown (`WM_ENDSESSION`): put the child
   in a Job Object with `JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE`, so the BEAM and
   fcxd also die if the tray app crashes.
5. **Single instance**: a named mutex; a second launch just opens the browser.
6. **Errors**: if the server exits or fails to start, show a tray balloon or
   a message box instead of failing silently.
7. **Packaging** (can be a later task): a folder or installer with the tray
   exe, fcxd, and the `fcx-web` release built for Windows (`mix release` must
   run on Windows, or with a Windows ERTS), plus an optional "Start with
   Windows" entry (`HKCU\...\Run`).

## Notes

- The fcx-web release needs Elixir/Erlang built for Windows; that is the
  biggest open question. Check whether a release built in the VM with
  `MIX_ENV=prod mix release` works when copied to a clean machine.
- Keep strings wide (`UNICODE`/`_UNICODE`, `W` APIs): paths and user names
  can be non-ASCII.
- Test in the VM: build on Linux, `push-to-vm.sh`, run from the Windows
  desktop.
