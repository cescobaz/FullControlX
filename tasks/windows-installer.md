# Windows: installer, signing and publishing

## Problem

There is no way to ship FullControlX on Windows: no installer, no signed
binaries, no download channel. Users would get a bare `.exe` that SmartScreen
flags as "unknown publisher".

## Goal

One Linux CI job builds the tray exe and `FullControlX-web.exe` (both cross-compile
with Zig), wraps them in a signed installer, and publishes it on GitHub
Releases and winget.

## Installer tool: NSIS

| Tool        | Output    | Builds on Linux?            | Note                                   |
|-------------|-----------|-----------------------------|----------------------------------------|
| **NSIS**    | setup.exe | yes (`pacman -S nsis`)      | small, scriptable; fits the Zig build   |
| Inno Setup  | setup.exe | only under Wine             | nicer script, Windows-first            |
| WiX v4/v5   | .msi      | no (`wixl` from msitools is weaker) | MSI for enterprise deploy; heavy |
| MSIX        | .msix     | hard                        | only worth it for the Microsoft Store  |

Use NSIS: `makensis` runs natively on Linux, so no Windows machine in CI.

## What to implement

1. **`windows/installer/FullControlX.nsi`**:
   - per-user install, no admin (`RequestExecutionLevel user`), into
     `%LOCALAPPDATA%\Programs\FullControlX`,
   - files: `FullControlX.exe` (tray) and `FullControlX-web.exe`,
   - Start menu shortcut,
   - optional "Start with Windows" checkbox -> `HKCU\Software\Microsoft\Windows\CurrentVersion\Run`,
   - uninstaller registered under
     `HKCU\Software\Microsoft\Windows\CurrentVersion\Uninstall\FullControlX`
     (shows in Apps & features); it removes the Run key too, and asks before
     deleting `%LOCALAPPDATA%\FullControlX\` (password),
   - close the running tray app before install/uninstall,
   - version from the build, not hard-coded.
2. **Build step**: a script (or `zig build installer` step) that runs
   `zig build` in `windows/FullControlX`, which builds both exes, then
   `makensis`. Output:
   `FullControlX-<version>-setup.exe`.
3. **Code signing**: sign both exes and the setup.exe, otherwise SmartScreen
   warns.
   - Cheapest: Azure Trusted Signing (about $10/month); sign from Linux with
     `jsign`. Check eligibility (it has had org/region limits).
   - OV/EV certificates now require a hardware key (HSM/token), awkward in CI.
   - Add a timestamp (`--tsaurl`) so signatures outlive the certificate.
4. **Publish**:
   - attach the setup.exe to the GitHub Release (like the AUR tarball),
   - submit a manifest to `microsoft/winget-pkgs` so users can
     `winget install FullControlX`; automate updates with `wingetcreate`,
   - optional: Scoop manifest (needs a portable zip).
5. **Optional, later: Microsoft Store.** Individual developer accounts are
   free and the Store signs MSIX packages itself (no certificate cost), at the
   price of MSIX packaging work.

## Decision: per-user install, no UIAccess

Decided on 2026-12-22: install per user. It is simple and safe: no admin
prompt, and the app runs with normal rights.

The price: Windows does not let a normal program send input to a program
running as administrator (UIPI). While such a window is in front (Task Manager,
Registry Editor, a terminal opened with "Run as administrator"), the phone's
mouse and keyboard do nothing there. Everything else works. Who needs it can
quit the tray app and start it with "Run as administrator".

Not chosen: `uiAccess="true"` in the manifest would lift the limit, but it needs
a **signed** exe in a secure location (`Program Files`), so an admin
(per-machine) install.

## Notes

- To close the running tray app, send `WM_CLOSE` to its hidden window (class and
  title `FullControlX`): it stops the server too.
- Test install, upgrade over an older version, and uninstall in the VM
  (`push-to-vm.sh`).
