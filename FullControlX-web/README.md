# FullControlX-web

The FullControlX web server, in Zig: the page you open on your
phone, and the HTTP + WebSocket server behind it. It uses two Zig
libraries: `../FullControlX-lib` drives the mouse and keyboard, and
`../FullControlX-lib-json` reads the JSON requests and writes the JSON
responses. `src/App.zig` joins them.

From the repository root, `zig build run` also builds and runs it.

```sh
zig build                    # -> zig-out/bin/FullControlX-web, web UI embedded
zig build -Dui=false         # no web UI: no bun needed
zig build run -- -p 4043     # --host 0.0.0.0 to accept other devices
                             # or set $FCX_HOST / $FCX_PORT (flags win)
zig build test               # Zig tests + UI type check + UI tests
```

## Web UI

`ui/` is the phone remote: trackpad, keyboard, tools and info (with the QR
code). It is Preact + TypeScript + Tailwind, built by Vite into a single
self-contained `index.html` that `zig build` embeds in the binary and serves
at `/<password>/`. Requires [bun](https://bun.sh/) at build time only; Node.js is not needed
(`ui/bunfig.toml` makes Vite, Vitest and tsc run on bun).

The trackpad gestures (tap, double tap, two-finger right click, scroll,
drag) run in the browser (`ui/src/trackpad.ts`); only the resulting mouse
commands go over the WebSocket.

UI development with hot reload, against a running server:

```sh
zig build run -- -P dev      # terminal 1
cd ui && bun run dev         # terminal 2, open http://localhost:5173/dev/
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
- `GET /<password>/info`: the JSON response to `[0,"system_info"]`:
  `{"id":0,"error":null,"payload":{"os_version":...,"hostname":...}}`
- `GET /<password>/ws` (WebSocket): send one request per text message,
  `[id,"cmd",...params]` (the format is in
  `../FullControlX-lib-json/README.md`). Its response comes back as one
  text message. A message that is not JSON, or has no valid id, gets an
  error with a null id: `{"id":null,"error":"invalid JSON","payload":null}`
  (or `"invalid request"`).

## Keyboard layout

Text is typed with an xkb layout that must match the computer's (see
`../FullControlX-lib/README.md`). The server starts with `us`; the Keyboard page has a
layout field that sends `keyboard_set_layout`. The phone saves the layout
and sends it again each time it connects, since the server does not keep it
across restarts. There is one set of devices for all connections, so the
layout is the same for every client.

## Concurrency

There is one App (the devices) for the whole server
(`src/App.zig`). Each connection runs in its own task, and every command
takes a FIFO ticket lock (`src/FifoMutex.zig`) built on the Io futex:
uncontended it costs two atomics and no syscall, and under contention
callers are served strictly in arrival order. Only the device call runs
under the lock; JSON parsing and writing happen outside it, and responses
are sent after it is released, so a slow client does
not block the others.

The password travels in clear over plain HTTP: anyone who can see the
traffic on the network can read it. The default host is 127.0.0.1;
use `--host 0.0.0.0` only on a network you trust.
