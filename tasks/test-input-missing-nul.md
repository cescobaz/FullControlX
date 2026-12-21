# test.input has no NUL separators

## Problem

The Zig `JsonParser` (`fcxd/src/JsonParser.zig`) expects every request to end
with a NUL byte, as the protocol says (`fcxd/README.md`; `fcx-web` adds the
NUL to each WebSocket message before handing it to fcxd).

`fcxd/test/test.input` has requests with no NUL between them (some on the same
line, some separated by newlines). That was fine for the old json-c tokener, but
not for the new parser, so `fcxd/test.sh` no longer tests what it seems to.

`test.sh` also runs `$dir/zig-out/bin/FullControlX` relative to `fcxd/`, while
the root `zig build` installs to `<repo>/zig-out/bin/`.

## Fix

- Rewrite `test.input` with a `\0` after each request (generate it with
  `printf`, or keep it as a text file and turn newlines into NULs in `test.sh`).
- Drop `ui_apps` / `apps_observe` / `ignore_all` from it while they are
  disabled, or check that they answer `"command not implemented"`.
- Point `test.sh` at the binary the build really produces.
- Better: make it a `zig build test` step that compares replies with expected
  output.
