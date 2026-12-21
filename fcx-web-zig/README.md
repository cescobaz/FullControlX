# fcx-web-zig

HTTP + WebSocket server for FullControlX, in Zig. It embeds fcxd as a Zig
library (the `fcxd` module from `../fcxd`), so there is no fcxd child process.

```sh
zig build                    # -> zig-out/bin/fcx-web-zig
zig build run -- -p 4043     # --host 0.0.0.0 to accept other devices
zig build test
```

## Password

Every route starts with a password: `/<password>/info`, `/<password>/ws`.
It comes from `--password PW`, else `$FCX_PASSWORD`, else a random 128-bit
one generated at start. The full URLs are printed at start. Allowed
characters: letters, digits and `- . _ ~` (no URL encoding needed). A wrong
password gets the same 404 as any unknown path. The check compares SHA-256
digests in constant time.

## Endpoints

- `GET /<password>/info`: the `system_info` response, the same JSON fcxd writes for
  `[0,"system_info"]`:
  `{"id":0,"error":null,"payload":{"os_version":...,"hostname":...}}`
- `GET /<password>/ws` (WebSocket): mirrors fcxd's stdin/stdout protocol. Send requests
  as text messages, `[id,"cmd",...params]`. One message can hold several
  requests separated by NUL; the trailing NUL is optional. Every response
  comes back as its own text message, without the NUL.

## Concurrency

There is one fcxd instance (devices + Runner) for the whole server
(`src/App.zig`). Each connection runs in its own task, and every command
takes a FIFO ticket lock (`src/FifoMutex.zig`) built on the Io futex:
uncontended it costs two atomics and no syscall, and under contention
callers are served strictly in arrival order. Only the command runs under
the lock; responses are sent after it is released, so a slow client does
not block the others.

The password travels in clear over plain HTTP: anyone who can see the
traffic on the network can read it. The default host is 127.0.0.1;
use `--host 0.0.0.0` only on a network you trust.
