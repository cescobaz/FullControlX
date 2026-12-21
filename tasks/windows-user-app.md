# Windows: implement the user app (windows/FullControlX)

## Problem

`windows/FullControlX` builds (`cd windows/FullControlX && zig build`) and
shows a tray icon, but it is still the Visual Studio tutorial skeleton:

- it opens a test window "Windows Desktop Guided Tour Application" that says
  "Hello, Windows desktop!",
- the tray tooltip says "Test application",
- the menu has **FullControl X** (opens the GitHub page) and **Quit**,
- it does not start the web server.

## Goal

Do on Windows what the macOS wrapper app does (`xcode/FullControlX/AppDelegate.swift`):
a tray-only app (no window, no taskbar button) that bundles and runs
`FullControlX-web.exe` (the device code is built in) and gives the user a small menu.

## What to implement

1. **No main window.** Create a message-only or hidden window just to receive
   tray messages; don't show it. Remove the tutorial `WM_PAINT` code.
2. **Tray icon**: tooltip "FullControlX". Menu:
   - "Open FullControlX" -> open `http://localhost:<port>/<password>/` in the browser
     (`ShellExecuteW(..., L"open", url, ...)`, not `system("start ...")`,
     which flashes a console),
   - separator, "Quit".
   Re-add the icon when Explorer restarts (handle `TaskbarCreated`).
3. **Start the web server** on launch, like `runServer` on macOS: run the
   bundled `FullControlX-web.exe` with `CreateProcessW` and `CREATE_NO_WINDOW`, with
   `--host 0.0.0.0 --port <port> --password <password>`. Generate the
   password once per install (letters, digits, `- . _ ~`; hex is fine) and
   store it in `%LOCALAPPDATA%\FullControlX\`.
4. **Stop it on Quit** and on logoff/shutdown (`WM_ENDSESSION`): put the child
   in a Job Object with `JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE`, so `FullControlX-web`
   also dies if the tray app crashes.
5. **Single instance**: a named mutex; a second launch just opens the browser.
6. **Errors**: if the server exits or fails to start, show a tray balloon or
   a message box instead of failing silently.
7. **Packaging** (can be a later task): a folder or installer with the tray
   exe and `FullControlX-web.exe` (`cd FullControlX-web && zig build -Dtarget=x86_64-windows-gnu`
   cross-compiles it), plus an optional "Start with Windows" entry
   (`HKCU\...\Run`).

## Notes

- `FullControlX-web.exe` cross-compiles from Linux, but has not been run on Windows
  yet; the keyboard is not implemented there (see `windows-keyboard.md`).
- Keep strings wide (`UNICODE`/`_UNICODE`, `W` APIs): paths and user names
  can be non-ASCII.
- Test in the VM: build on Linux, `push-to-vm.sh`, run from the Windows
  desktop.
