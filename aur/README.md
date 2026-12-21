# AUR package

`fcx-web-zig/` is the `fcx-web-zig` AUR package: the web server, built
from a release tag (`v0.1.0` now) of the GitHub repo. It depends only on
official packages (`libxkbcommon`, `xkeyboard-config`).

## What it installs

- `/usr/bin/fcx-web-zig`, with the web UI built in.
- `/usr/lib/udev/rules.d/60-fcx-web-zig-uinput.rules`. It gives the user
  logged in at the seat access to `/dev/uinput`, the way `steam-devices` does.
- `/usr/lib/systemd/user/fcx-web-zig.service`, a user service. It reads
  `~/.config/fcx-web-zig/env` (`FCX_HOST`, `FCX_PORT`, `FCX_PASSWORD`).
- `/usr/share/doc/fcx-web-zig/env.example`, a starting point for that file.

The `.install` file prints these setup steps after install.

## Before the first publish

1. Set the `# Maintainer:` line in `PKGBUILD`.
2. Build and install it. It builds the tag's tarball from GitHub, not your
   working tree:

   ```sh
   cd fcx-web-zig
   makepkg -si
   ```

3. Optional: build it in a clean chroot to catch missing dependencies
   (`devtools`: `extra-x86_64-build`).

## Publish

You need an AUR account with your SSH key added.

```sh
cd fcx-web-zig
makepkg --printsrcinfo > .SRCINFO     # after every PKGBUILD change
git clone ssh://aur@aur.archlinux.org/fcx-web-zig.git /tmp/aur-fcx-web-zig
cp PKGBUILD .SRCINFO fcx-web-zig.install fcx-web-zig.service \
   60-fcx-web-zig-uinput.rules env.example /tmp/aur-fcx-web-zig/
cd /tmp/aur-fcx-web-zig && git add . && git commit -m "fcx-web-zig 0.1.0" && git push
```

## Updates

- **New release:** bump `.version` in `fcx-web-zig/build.zig.zon`, commit,
  tag `vX.Y.Z` on that commit and push the tag. Then in `fcx-web-zig/`:
  set `pkgver=X.Y.Z` and `pkgrel=1`, run `updpkgsums` and
  `makepkg --printsrcinfo > .SRCINFO`, test with `makepkg -si`, and push
  to the AUR repo.
- **Packaging fix only** (same version): bump `pkgrel`, regenerate
  `.SRCINFO`, push.

## License

The repo has the GPL v3 text but no "or later" notice, so the PKGBUILD says
`GPL-3.0-only`. Change it to `GPL-3.0-or-later` if that is what was meant.
