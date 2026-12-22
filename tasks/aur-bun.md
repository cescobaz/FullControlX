# AUR package: build the web UI with bun

The web UI builds with bun since after v0.3.0, but `aur/fullcontrolx-web`
still uses Node.js and pnpm: it builds the v0.3.0 tarball, which only has
`pnpm-lock.yaml`. Change it together with the next `pkgver`, not before:

- `makedepends`: replace `nodejs` and `pnpm` with `bun`.
- `prepare()`: `bun install --frozen-lockfile`.
- `_env()`: keep bun's cache in `$srcdir` with
  `export BUN_INSTALL_CACHE_DIR="$srcdir/bun-cache"`, instead of the pnpm store.
- Regenerate `.SRCINFO`.
