# fcxd exits on any bad request

## Status

**fcxd side: fixed.** **Web side: open.**

## Fixed in fcxd

A bad request no longer stops fcxd:

- `JsonParser.parse` returns `[]?std.json.Value`. A frame that is not valid
  JSON gives `null` and is consumed, so the frames after it still parse. Only
  out-of-memory is an error.
- `Runner.handle` answers a rejected request that has a valid id with
  `{"id":N,"error":"unknown command" | "invalid params" | "invalid request"}`.
  Malformed JSON and requests without a valid id are logged to stderr and
  skipped.
- `main.zig` still exits on an error from `Runner.handle`, but that is now only
  out-of-memory.

Check:

```sh
printf '[1,"system_info"]\0[2,"nope"]\0[3 4]\0[4,"system_info"]\0' | zig-out/bin/FullControlX
```

Requests 1, 2 (`"unknown command"`) and 4 answer; fcxd exits with 0 at the end
of input.

## Still open: web side

If fcxd does exit (out-of-memory, a crash, or killed), `FullControlX.Driver`
only logs `{:exit_status, status}` (`fcx-web/lib/fullcontrol_x/driver.ex`). It
keeps the dead port, so every later `GenServer.call` hangs until it times out.

Fix: on `exit_status`, reply with an error to all pending callers, then restart
fcxd (or crash the GenServer and let the supervisor restart it).
