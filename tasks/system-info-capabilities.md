# system_info: add a `capabilities` field

## Problem

The web client cannot tell what the server it talks to can do. Today:

- Windows has no keyboard yet: typing answers `"keyboard_type_text failed"`.
- `ui_apps` / `apps_observe` are disabled everywhere (future feature):
  they answer `"command not implemented"`.
- Some key symbols exist only on some platforms (brightness has no Windows
  virtual key; Linux depends on the loaded keymap).

So the UI shows buttons and pages that fail when used, and the only way to
find out is to send a request and get an error.

## Goal

`system_info` also reports what this build supports, so the web client can hide
or disable what is not available, before the user tries it.

## Proposed shape

Add to the `system_info` payload (`Response.SystemInfo` in
`FullControlX-lib/src/Response.zig`; its JSON in
`FullControlX-lib-json/src/response.zig`):

```json
{
  "os_version": "...", "username": "...", "full_user_name": "...",
  "home_directory": "...", "hostname": "...",
  "capabilities": {
    "commands": ["mouse_move", "mouse_drag", "mouse_scroll_wheel",
                 "mouse_left_down", "mouse_left_up", "mouse_left_click",
                 "mouse_right_click", "mouse_double_click",
                 "keyboard_type_text", "keyboard_type_symbol", "system_info"],
    "keyboard_symbols": ["left", "right", "up", "down", "volumeup", "..."]
  }
}
```

- `commands`: every request name this build answers for real, i.e. not with
  `"command not implemented"` and not with a stub that always fails.
- `keyboard_symbols`: the names `keyboard_type_symbol` accepts on this
  platform (empty, or the key left out, when there is no keyboard).
- An object rather than a flat list, so more can be added later (e.g. mouse
  details, a `protocol_version`) without breaking clients.
- Clients must treat a missing `capabilities` as "unknown, assume
  everything", so an older server still works with a newer web app.

## Where the data comes from

- **Per platform, in C**: add a function next to each device API, e.g.
  `int fcx_keyboard_available(void)` and a way to list symbols
  (`fcx_keyboard_symbols(...)`; Linux and macOS already have symbol tables:
  `fcx_keyboard_map_symbols()` and `FullControlX-lib/src/mac/fcx_keyboard_symbols_map.c`).
  Alternatively ask the created device: `fcx_keyboard_create` returning NULL
  already means "no keyboard" on Windows.
- **In Zig**: `Devices.systemInfo` builds the `commands` list from
  `Request.Cmd`, leaving out the ones the handler answers with
  `"command not implemented"` (`ui_apps`, `apps_observe`, `ignore_all`) and
  the keyboard commands when there is no keyboard. Keep this next to the
  `switch` in `Devices.handle`, so adding a command updates both.
- Mouse: always available on all three platforms today, but report it the
  same way, so a future platform without it is handled.

## Web side (FullControlX-web)

- The UI already fetches `system_info` from `/<password>/info`
  (`fetchInfo` in `FullControlX-web/ui/src/fcx.ts`). Fetch it once at load and share
  `capabilities` with every page, rather than only on the Info page.
- Hide or disable: the Keyboard page when `keyboard_type_text` is missing,
  Tools buttons whose symbol is not in `keyboard_symbols`.
- Show `capabilities` on the Info page, which helps debugging.

## Tests

- `Response.zig`: JSON shape test with `capabilities`.
- `RequestHandler`: a test that every `Request.Cmd` either appears in
  `commands` or is explicitly listed as not implemented (so the two can't
  drift apart).
- Run on Linux, macOS and Windows and compare the lists.
