# AUR package

`fullcontrolx-web/` is the `fullcontrolx-web` AUR package: the
FullControlX-web server, built from a release tag (`v0.3.0` now) of the
GitHub repo. The AUR takes lowercase package names only, so the package,
its service, its udev rule and its config dir use `fullcontrolx-web`; the
program is `FullControlX-web`. It depends only on official
packages (`libxkbcommon`, `xkeyboard-config`).

## What it installs

- `/usr/bin/FullControlX-web`, with the web UI built in.
- `/usr/lib/udev/rules.d/60-fullcontrolx-web-uinput.rules`. It gives the user
  logged in at the seat access to `/dev/uinput`, the way `steam-devices` does.
- `/usr/lib/systemd/user/fullcontrolx-web.service`, a user service. It reads
  `~/.config/fullcontrolx-web/env` (`FCX_HOST`, `FCX_PORT`, `FCX_PASSWORD`).
- `/usr/share/doc/fullcontrolx-web/env.example`, a starting point for that file.

The `.install` file prints these setup steps after install.

## Before the first publish

1. Set the `# Maintainer:` line in `PKGBUILD`.
2. Push the `v0.3.0` tag, then set the tarball checksum (it is `SKIP`
   until the tag exists): `cd fullcontrolx-web && updpkgsums &&
   makepkg --printsrcinfo > .SRCINFO`.
3. Build and install it. It builds the tag's tarball from GitHub, not your
   working tree:

   ```sh
   cd fullcontrolx-web
   makepkg -si
   ```

4. Optional: build it in a clean chroot to catch missing dependencies
   (`devtools`: `extra-x86_64-build`).

## Publish

You need an AUR account with your SSH key added.

```sh
cd fullcontrolx-web
makepkg --printsrcinfo > .SRCINFO     # after every PKGBUILD change
git clone ssh://aur@aur.archlinux.org/fullcontrolx-web.git /tmp/aur-fullcontrolx-web
cp PKGBUILD .SRCINFO fullcontrolx-web.install fullcontrolx-web.service \
   60-fullcontrolx-web-uinput.rules env.example /tmp/aur-fullcontrolx-web/
cd /tmp/aur-fullcontrolx-web && git add . && git commit -m "fullcontrolx-web 0.3.0" && git push
```

## Updates

- **New release:** bump `.version` in `FullControlX-web/build.zig.zon`,
  commit, tag `vX.Y.Z` on that commit and push the tag. Then in
  `fullcontrolx-web/`:
  set `pkgver=X.Y.Z` and `pkgrel=1`, run `updpkgsums` and
  `makepkg --printsrcinfo > .SRCINFO`, test with `makepkg -si`, and push
  to the AUR repo.
- **Packaging fix only** (same version): bump `pkgrel`, regenerate
  `.SRCINFO`, push.

## License

The repo has the GPL v3 text but no "or later" notice, so the PKGBUILD says
`GPL-3.0-only`. Change it to `GPL-3.0-or-later` if that is what was meant.
