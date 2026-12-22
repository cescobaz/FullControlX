# Tools page: power, lock and display off buttons

## Problem

The Tools page (`FullControlX-web/ui/src/pages/Tools.tsx`) cannot turn the PC
off, so after a movie you still have to get up. Add buttons for:

- **Shut down**
- **Restart**
- **Hibernate** (state saved to disk, PC off)
- **Suspend** (sleep; "Stop" in the Italian macOS menu)
- **Lock screen**
- **Display off**

## Key symbol or command?

Some of these exist as key symbols (`linux/fcx_keyboard_map.c`), but a key only
does what the desktop decides:

| Action | Linux symbol | Linux command |
| --- | --- | --- |
| Shut down | `power` | `systemctl poweroff` |
| Restart | none (`KEY_RESTART` is above the key codes we enable) | `systemctl reboot` |
| Hibernate | `suspend` (see below) | `systemctl hibernate` |
| Suspend | `sleep` | `systemctl suspend` |
| Lock screen | `screenlock` | `loginctl lock-session` |
| Display off | `display_off` | none that works on every desktop |

- systemd-logind reads `KEY_SLEEP` as suspend and `KEY_SUSPEND` as hibernate:
  the names mislead. It also only listens to devices udev tags as
  `power-switch`; not checked for our virtual keyboard.
- A desktop can ignore a key or bind it to something else, and the server
  cannot tell: it would still answer ok.

So use commands for shut down, restart, hibernate and suspend. For lock screen
and display off, start with the key symbols.

## Idea

- Add one request per action, for example `system_power_off`, `system_reboot`,
  `system_hibernate`, `system_suspend`, `system_lock`: a new `Cmd` in
  `Request.zig`, handled in `Devices.zig`, implemented in C for each platform
  next to `fcx_system`. Fixed actions only: never run a command text that comes
  from the client.
- List a command in `capabilities.commands` only when it works, so the page
  hides the button (`hasCommand`). On Linux, logind answers this with
  `CanPowerOff`, `CanReboot`, `CanHibernate` and `CanSuspend`.
- Ask for confirmation in the page before shut down, restart and hibernate: a
  wrong tap loses work.
- Send the response before the PC goes down, or the phone shows an error.

## No sudo

It should not be needed on Linux: polkit allows these actions to the user
logged in at the seat. Checked on Arch on 2026-12-22, from a systemd user
service like ours: all four `Can*` calls answer `yes`. When the answer is
`challenge` (a password is needed) or `no`, hide the button. Do not run the
server as root for this.

## To check

- Lock screen: `loginctl lock-session` only sends a signal, and something must
  listen to it. On sway that is `swayidle` with a `lock` event; without it
  nothing happens. The service is also outside the login session, so it must
  find the session first.
- Display off: does `display_off` do anything on sway, GNOME and KDE? On sway
  the command is `swaymsg "output * power off"`. Then make sure that moving the
  mouse from the phone turns the display on again.
- macOS: `pmset displaysleepnow` for display off, `pmset sleepnow` for suspend.
  Shut down and restart need permission to control System Events, or root.
- Windows: `ExitWindowsEx`, `SetSuspendState` and `LockWorkStation`.
- After suspend or hibernate the phone cannot wake the PC: that needs
  Wake-on-LAN, another task.
