# FullControlX - Web App

`fcx-web` is the Elixir Phoenix LiveView web app that you open on your phone.
It starts the `fcxd` driver and sends it the trackpad, keyboard and tool
commands (see `lib/fullcontrol_x/driver.ex`).

## Run

The easiest way is from the repository root, which also builds `fcxd`:

```sh
zig build run
```

To run the web app on its own, build `fcxd` first (`zig build` in the
repository root), then here:

```sh
mix setup        # deps.get + database setup
mix phx.server   # or: iex -S mix phx.server
```

The server listens on port 4042 on all network interfaces and prints a QR code
with the URL to open on your phone (or visit
[`localhost:4042`](http://localhost:4042)).

## Configuration

* `FCXD_PATH`: path to the `fcxd` executable. Default:
  `../zig-out/bin/FullControlX` (the root build output), set in
  `config/config.exs`.
* For a release (`MIX_ENV=prod`), also set `DATABASE_PATH`, `FILES_PATH`,
  `SECRET_KEY_BASE`, `PHX_HOST`, `PORT` and `PHX_SERVER=true` (see
  `config/runtime.exs`). The macOS wrapper app (`../xcode`) sets these when it
  starts the server.

## Learn more

  * Official website: https://www.phoenixframework.org/
  * Guides: https://hexdocs.pm/phoenix/overview.html
  * Docs: https://hexdocs.pm/phoenix
  * Forum: https://elixirforum.com/c/phoenix-forum
  * Source: https://github.com/phoenixframework/phoenix
