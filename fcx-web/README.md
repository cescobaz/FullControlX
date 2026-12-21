# fcx-web

The FullControlX web server, in Zig: the page you open on your phone, and
the HTTP + WebSocket server behind it. It embeds fcxd as a Zig library (the
`fcxd` module from `../fcxd`), so there is no fcxd child process.

It replaces the old Elixir Phoenix app that had the same name.

From the repository root, `zig build run` also builds and runs it.

```sh
zig build                    # -> zig-out/bin/fcx-web, web UI embedded
zig build -Dui=false         # no web UI: no Node.js/pnpm needed
zig build run -- -p 4043     # --host 0.0.0.0 to accept other devices
                             # or set $FCX_HOST / $FCX_PORT (flags win)
zig build test               # Zig tests + UI type check + UI tests
```

## Web UI

`ui/` is the phone remote, a port of the old Elixir app's pages: trackpad, keyboard,
tools and info (with the QR code). It is Preact + TypeScript + Tailwind,
built by Vite into a single self-contained `index.html` that `zig build`
embeds in the binary and serves at `/<password>/`. Requires Node.js and
pnpm at build time only.

The trackpad gestures (tap, double tap, two-finger right click, scroll,
drag) run in the browser (`ui/src/trackpad.ts`, a port of the old Elixir app's
`TrackpadDriver`); only the resulting mouse commands go over the WebSocket.

UI development with hot reload, against a running server:

```sh
zig build run -- -P dev      # terminal 1
cd ui && pnpm dev            # terminal 2, open http://localhost:5173/dev/
```

## Password

Every route starts with a password: `/<password>/info`, `/<password>/ws`.
It comes from `--password PW`, else `$FCX_PASSWORD`, else a random 128-bit
one generated at start. The full URLs are printed at start. Allowed
characters: letters, digits and `- . _ ~` (no URL encoding needed). A wrong
password gets the same 404 as any unknown path. The check compares SHA-256
digests in constant time.

## Endpoints

- `GET /<password>/`: the web UI (`/<password>` redirects here).
- `GET /<password>/info`: the `system_info` response, the same JSON fcxd writes for
  `[0,"system_info"]`:
  `{"id":0,"error":null,"payload":{"os_version":...,"hostname":...}}`
- `GET /<password>/ws` (WebSocket): mirrors fcxd's stdin/stdout protocol. Send requests
  as text messages, `[id,"cmd",...params]`. One message can hold several
  requests separated by NUL; the trailing NUL is optional. Every response
  comes back as its own text message, without the NUL.

## Keyboard layout

Text is typed with an xkb layout that must match the computer's (see
`../fcxd/README.md`). The server starts with `us`; the Keyboard page has a
layout field that sends `keyboard_set_layout`. The phone saves the layout
and sends it again each time it connects, since the server does not keep it
across restarts. There is one fcxd for all connections, so the layout is the
same for every client.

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
