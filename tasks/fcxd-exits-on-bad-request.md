# fcxd exits on any bad request

## Problem

One malformed or unknown request makes fcxd quit. The web app then talks to a
dead process.

- `Runner.handle` (`fcxd/src/Runner.zig:44-47`) uses `try` on parsing,
  `Request.fromJson` and the handler. Any error (`UnknownCommand`,
  `InvalidParams`, `InvalidRequest`, malformed JSON) leaves `handle` early.
  Requests later in the same chunk are dropped too.
- Linux: `fcxd/src/main.zig:35-37` catches that error and calls
  `std.process.exit(1)`.
- macOS: `fcx_runner_handle` returns -1 (`fcxd/src/RunnerC.zig:46`) and
  `fcxd/src/mac/main.m` stops the run loop and exits.
- Web: `FullControlX.Driver` only logs `{:exit_status, status}`
  (`fcx-web/lib/fullcontrol_x/driver.ex`). It keeps the dead port, so every
  later `GenServer.call` hangs until it times out.

## Reproduce

```sh
printf '[1,"system_info"]\0[4,"nope"]\0[5,"system_info"]\0' | zig-out/bin/FullControlX
```

Request 1 answers. fcxd logs `runner handle error: error.UnknownCommand` and
exits with 1. Request 5 never answers.

## Fix

- In `Runner.handle`, catch errors per request. Reply with
  `Response.failure(id, "...")` when the id is known, log and skip otherwise,
  then go on with the next request.
- Exit only on real I/O errors, or on malformed JSON that leaves the parser in
  a broken state.
- In the Driver, restart fcxd (or crash the GenServer and let the supervisor
  restart it) on `exit_status`, and reply with an error to all pending callers.
