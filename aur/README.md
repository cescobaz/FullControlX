# AUR package

`fcx-web/` is the `fcx-web` AUR package: the web server, built
from a release tag (`v0.2.0` now) of the GitHub repo. Before 0.2.0 it was
called `fcx-web-zig`; the package conflicts with and replaces that name. It depends only on
official packages (`libxkbcommon`, `xkeyboard-config`).

## What it installs

- `/usr/bin/fcx-web`, with the web UI built in.
- `/usr/lib/udev/rules.d/60-fcx-web-uinput.rules`. It gives the user
  logged in at the seat access to `/dev/uinput`, the way `steam-devices` does.
- `/usr/lib/systemd/user/fcx-web.service`, a user service. It reads
  `~/.config/fcx-web/env` (`FCX_HOST`, `FCX_PORT`, `FCX_PASSWORD`).
- `/usr/share/doc/fcx-web/env.example`, a starting point for that file.

The `.install` file prints these setup steps after install.

## Before the first publish

1. Set the `# Maintainer:` line in `PKGBUILD`.
2. Tag `v0.2.0` and push the tag, then run `updpkgsums` in `fcx-web/`: the
   tarball's checksum is `SKIP` until the tag exists. Regenerate `.SRCINFO`.
3. Build and install it. It builds the tag's tarball from GitHub, not your
   working tree:

   ```sh
   cd fcx-web
   makepkg -si
   ```

4. Optional: build it in a clean chroot to catch missing dependencies
   (`devtools`: `extra-x86_64-build`).

## Publish

You need an AUR account with your SSH key added.

```sh
cd fcx-web
makepkg --printsrcinfo > .SRCINFO     # after every PKGBUILD change
git clone ssh://aur@aur.archlinux.org/fcx-web.git /tmp/aur-fcx-web
cp PKGBUILD .SRCINFO fcx-web.install fcx-web.service \
   60-fcx-web-uinput.rules env.example /tmp/aur-fcx-web/
cd /tmp/aur-fcx-web && git add . && git commit -m "fcx-web 0.2.0" && git push
```

## Updates

- **New release:** bump `.version` in `fcx-web/build.zig.zon`, commit,
  tag `vX.Y.Z` on that commit and push the tag. Then in `fcx-web/`:
  set `pkgver=X.Y.Z` and `pkgrel=1`, run `updpkgsums` and
  `makepkg --printsrcinfo > .SRCINFO`, test with `makepkg -si`, and push
  to the AUR repo.
- **Packaging fix only** (same version): bump `pkgrel`, regenerate
  `.SRCINFO`, push.

## License

The repo has the GPL v3 text but no "or later" notice, so the PKGBUILD says
`GPL-3.0-only`. Change it to `GPL-3.0-or-later` if that is what was meant.
