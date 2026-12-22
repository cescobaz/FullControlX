# GitHub Release on tag

Not yet: we are not ready to publish a release. This note records how to do
it when we are.

## Problem

A `v*` tag runs CI (`.github/workflows/ci.yml`), and the Mac job signs and
notarizes the dmg. But every build only ends up as a run **artifact**:

- it is hidden in the Actions run page, not on the repo's page;
- only people logged in to GitHub can download it;
- it is deleted after 90 days.

So nobody can download FullControlX from the repo.

## Idea

Add a `release` job to `ci.yml` that runs only on tags:

```yaml
release:
  needs: [lib, web, mac-app]
  if: startsWith(github.ref, 'refs/tags/v')
  runs-on: ubuntu-latest
  permissions:
    contents: write
  steps:
    - uses: actions/download-artifact@v7
      with:
        path: dist
    # Give each file a name with the version and platform, then:
    - run: gh release create "$GITHUB_REF_NAME" dist/... --generate-notes
      env:
        GH_TOKEN: ${{ github.token }}
        GH_REPO: ${{ github.repository }}
```

Files to attach:

- `FullControlX-<version>.dmg` (signed and notarized),
- `FullControlX-web` for Linux x86_64 and macOS arm64,
- `FullControlX-web.exe` for Windows x86_64.

The web artifacts all have the same file name: rename them with the version
and platform (`FullControlX-web-0.4.0-linux-x86_64`), or put each in a
`.tar.gz` / `.zip` so it keeps its executable bit.

## Before the first release

- Add the signing and notary secrets (list at the top of `ci.yml`), and make
  the release job fail if the dmg is not notarized: an ad hoc dmg must not
  be published.
- Check that the version in `build.zig.zon` matches the tag (CI can fail the
  release if it does not).
- The macOS web binary is arm64 only; build it universal with `lipo`, like
  the Xcode build phase does, or do not publish it on its own.
- Test the dmg on a clean Mac first (see `macos-build-untested.md`).
- The AUR package already downloads the tag's source tarball, which GitHub
  makes for every tag: no change there.
- The Windows installer will be attached to the same release
  (`windows-installer.md`, step 4).
