# Linux: a tray app, shipped on the AUR as `fullcontrolx`

## Problem

On Linux there is only the `fullcontrolx-web` AUR package: the server, a
systemd user service and an env file to edit by hand
(`~/.config/fullcontrolx-web/env`). macOS and Windows have a tray app that
starts the server, opens the page and (with `tray-settings.md`) changes the
settings. Linux users who do not want a terminal have nothing.

## Goal

- A tray app for Linux that works on **Wayland and X11**, like the other two:
  it starts `FullControlX-web` as a child, has the menu `Open FullControlX`,
  `Settings…`, `Quit`, and the settings window of `tray-settings.md`.
- A new AUR package for it. The AUR takes lowercase names only (see
  `aur/README.md`), so the package is **`fullcontrolx`**; the program is
  `FullControlX`.
- `fullcontrolx-web` stays as it is: who wants only the server (a headless box,
  a tiling WM with no tray, a systemd service) installs only that.

## Wayland and X11

### Mouse and keyboard: nothing to do

The server already sends input through `/dev/uinput` (`FullControlX-lib/src/linux/`),
below the display server. It works the same on Wayland, X11 and the console.
The tray app does not touch input.

### The tray icon: StatusNotifierItem

There is no tray protocol in Wayland itself. What works on both is
**StatusNotifierItem (SNI)**: the app publishes its icon and menu on the
session D-Bus (`org.kde.StatusNotifierItem`, menu via `com.canonical.dbusmenu`),
and the panel draws it. It does not care about the display server.

| Desktop | SNI tray | Note |
| --- | --- | --- |
| KDE Plasma (Wayland, X11) | yes | built in |
| GNOME (Wayland, X11) | **no**, needs the AppIndicator extension | Ubuntu ships it on; Arch and Fedora do not (`gnome-shell-extension-appindicator`) |
| Cinnamon, MATE, Budgie, LXQt | yes | |
| XFCE | yes | with the status tray plugin (default panel has it) |
| Sway, Hyprland, other wlroots | yes | with a bar that has a tray (`waybar`) |
| i3 and old X11 WMs | XEmbed only | the old X11 tray; Qt falls back to it, ayatana does not |

### Toolkit: to decide

| Option | Tray | Settings window | AUR deps | Note |
| --- | --- | --- | --- | --- |
| **Qt 6** (`QSystemTrayIcon` + Widgets) | SNI, falls back to XEmbed on X11 | Qt Widgets | `qt6-base` | widest coverage; C++, a first in this repo |
| GTK 3 + `libayatana-appindicator` | SNI only | GTK 3 | `gtk3`, `libayatana-appindicator` | C, fits the repo; GTK 4 dropped tray icons, so stuck on GTK 3 |
| Own SNI over D-Bus (`sd-bus` from libsystemd) | SNI only, we write dbusmenu too | none: settings in the web page or a separate tool | `systemd-libs` (already there) | smallest; the most code; still needs a window for the settings |

Suggested: **Qt 6**. One library gives the icon on every desktop above,
including XEmbed for i3, and the settings window, on Wayland and X11 natively
(`QT_QPA_PLATFORM` picks). Build it with CMake in `linux/FullControlX/`
(Zig's build can drive `moc`, but CMake is the path of least surprise for Qt);
follow the CLAUDE.md comment rules in the C++ too.

### When there is no tray (GNOME without the extension)

The app must not run invisible with no way to quit or find the URL:

- Detect it: `QSystemTrayIcon::isSystemTrayAvailable()` (or: no
  `org.kde.StatusNotifierWatcher` on the session bus).
- Then open the settings window at start, as the main window, with the link,
  a Quit button, and a line that says how to get the icon (the GNOME
  extension). Closing it quits.

### Other Wayland notes

- A Wayland app cannot take the focus by itself: a second launch, or
  `Settings…` while the window is open, may only make the window blink in
  the taskbar. Acceptable.
- No global positions or always-on-top: the window is a normal window.
- One instance only: take a D-Bus name (`io.github.cescobaz.FullControlX`);
  when it is taken, ask the running one to show its window, and exit.

## The app

- Starts `/usr/bin/FullControlX-web --host … --port … --password …` as a child,
  as on macOS and Windows (flags, never `FCX_*`). Kills it on quit, and with
  `prctl(PR_SET_PDEATHSIG, SIGTERM)` in the child, so a crashed tray does not
  leave the server running.
- Shows when the server exits by itself (icon or tooltip), with its last log
  lines, so "port already used" is visible.
- `Open FullControlX`: `xdg-open http://localhost:<port>/<password>/`.
- Settings: the four of `tray-settings.md`.
  - **Storage**: reuse `~/.config/fullcontrolx-web/env` (`FCX_HOST`,
    `FCX_PORT`, `FCX_PASSWORD`), so the service and the tray share one
    configuration and switching between them keeps the password. Read and
    write only these keys, keep the rest of the file (comments) as it is, and
    write it with mode `0600`: it holds the password.
  - **Start at login**: an XDG autostart file,
    `~/.config/autostart/FullControlX.desktop` (a copy of the one in
    `/usr/share/applications`). Works on every desktop above, Wayland and X11;
    tiling WMs that ignore XDG autostart need `dex` or their own config: say it
    in the README.
- **The service and the tray must not both run**: both want the same port.
  At start, if `systemctl --user is-active fullcontrolx-web` says active, tell
  the user and offer to stop and disable the service (the tray then takes
  over). Do it with D-Bus to systemd or by running `systemctl --user`.
- The `/dev/uinput` access is the same as for the service: the udev rule of
  `fullcontrolx-web`. If the server logs that it cannot open `/dev/uinput`,
  show the fix (`sudo udevadm trigger --name-match=uinput`, or log out and in).

## AUR package `fullcontrolx`

New directory `aur/fullcontrolx/`, its own PKGBUILD, built from the same
release tag.

- `depends=('fullcontrolx-web' 'qt6-base' 'xdg-utils' 'hicolor-icon-theme')`:
  the server, its udev rule and its service come from `fullcontrolx-web`, not
  copied. Pin the same version: `fullcontrolx-web=$pkgver`, so a tray never
  starts an older server with flags it does not know.
- `optdepends=('gnome-shell-extension-appindicator: tray icon on GNOME')`.
- Installs:
  - `/usr/bin/FullControlX`
  - `/usr/share/applications/FullControlX.desktop` (in the app menu)
  - `/usr/share/icons/hicolor/scalable/apps/FullControlX.svg` (and a symbolic
    variant for the panel, `FullControlX-symbolic.svg`: see
    `app-icon-from-svg.md`)
- `.install` message: start it from the app menu; on GNOME install the
  extension; do not also enable `fullcontrolx-web.service`.
- `aur/README.md`: document both packages, which one to pick, and the publish
  steps for the second one.

Not chosen: one split PKGBUILD (`pkgbase` with both packages). It would rename
the AUR base of `fullcontrolx-web`, and the tray would rebuild the server for
nothing. Two packages are simpler to publish.

## To decide

- Toolkit: Qt 6 (suggested), GTK 3 + ayatana, or own SNI.
- Where the source goes: `linux/FullControlX/`, next to `windows/` and `xcode/`?
- Build it in CI on Linux (`ci.yml`), at least to catch compile errors.
- Later: a Flatpak? It cannot reach `/dev/uinput` without a host-side udev
  rule, so the AUR first.

## To check

Start, tray menu, settings, restart, quit, autostart after logout, on:

- KDE Plasma, Wayland and X11.
- GNOME Wayland, without the extension (fallback window) and with it.
- Sway + waybar; i3 (XEmbed, Qt only).
- XFCE (X11).
- Service already running: the tray detects it and takes over.
- Kill the tray with `kill -9`: the server must stop too.
