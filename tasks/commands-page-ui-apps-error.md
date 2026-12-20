# Commands page breaks now that ui_apps is disabled

## Problem

`ui_apps` and `apps_observe` are disabled in fcxd (future feature, see the
comment on top of `fcxd/src/fcx_apps.h`). fcxd now answers them with
`"command not implemented"`.

`FullControlXWeb.CommandsLive.mount/3`
(`fcx-web/lib/fullcontrol_x_web/commands_live.ex:6`) does:

```elixir
apps = FullControlX.apps_ui() || []
```

`apps_ui/0` returns `{:error, "command not implemented"}` (or `{:ok, apps}`
on success, see `reply_value/1` in `driver.ex`). Neither is `nil`, so `|| []`
never applies, and `for app <- @apps` in `render/1` gets a tuple. Expect a
`Protocol.UndefinedError` (Enumerable not implemented for Tuple) when the page
mounts. The `{:ok, apps}` case looks broken the same way, so this may predate
the change.

Not yet seen in a browser. Found by reading the code.

## Fix

- Match the result: `{:ok, apps} when is_list(apps) -> apps`, anything else
  -> `[]`.
- Or skip the `apps_ui()` call while the apps feature is disabled, and hide
  the apps strip.
