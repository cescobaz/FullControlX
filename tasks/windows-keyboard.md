# Windows: implement the keyboard

## Problem

`FullControlX-lib/src/windows/fcx_keyboard.c` is a stub: `fcx_keyboard_create` returns
NULL and both typing functions return 1, so on Windows every
`keyboard_type_text` and `keyboard_type_symbol` request answers
`"keyboard_type_text failed"` / `"keyboard_type_symbol failed"`.

## What to implement

Same API as Linux and macOS (`FullControlX-lib/src/fcx_keyboard.h`), 0 on success:

- `fcx_keyboard_type_text(keyboard, text)`: `text` is UTF-8 from the web
  Keyboard page (`keyboard_live.ex`). Convert to UTF-16
  (`MultiByteToWideChar`) and send each code unit with `SendInput` +
  `KEYEVENTF_UNICODE` (key down, then key up). This types any character,
  whatever the Windows keyboard layout, so no keymap is needed (unlike
  Linux). Surrogate pairs (emoji) are two code units: send both.
  Map `\n` to `VK_RETURN` and `\t` to `VK_TAB`, since apps handle those as keys,
  not characters.
- `fcx_keyboard_type_symbol(keyboard, symbol)`: named keys from the Tools page
  (`tools_live.ex`). The web UI sends:
  `left`, `right`, `up`, `down`, `back`, `forward`, `playpause`, `mute`,
  `volumeup`, `volumedown`, `brightnessup`, `brightnessdown`.
  Map to virtual keys: `VK_LEFT/RIGHT/UP/DOWN`, `VK_BROWSER_BACK/FORWARD`
  (or `VK_MEDIA_PREV_TRACK/NEXT_TRACK`, check what macOS does),
  `VK_MEDIA_PLAY_PAUSE`, `VK_VOLUME_MUTE/UP/DOWN`. Arrows need
  `KEYEVENTF_EXTENDEDKEY`. Unknown symbol -> return 1.
- **Brightness**: Windows has no virtual key for it. Options: WMI
  (`WmiMonitorBrightnessMethods`, laptops and some monitors only), or return 1
  for now.
- Also accept the other names macOS knows (`return`, `tab`, `space`,
  `delete`, `escape`, `home`, `end`, `pageup`, `pagedown`, `forwarddelete`,
  see `FullControlX-lib/src/mac/fcx_keyboard_symbols_map.c`), so the same web UI works
  everywhere.
- `fcx_keyboard_create`: return a non-NULL placeholder like
  `windows/fcx_mouse.c` does (no setup needed); `keymap_name` is ignored.
- Return 0 only when `SendInput` inserted every input (it returns a count).

## Limits

- `SendInput` cannot type into windows of higher-privilege processes (UIPI),
  for example an admin PowerShell, unless FullControlX-web itself runs elevated.
- It only reaches the interactive desktop: testing over SSH does nothing;
  test from a desktop session (run `FullControlX-web.exe` there and use the web UI).

## Test

Build with `cd FullControlX-web && zig build -Dtarget=x86_64-windows-gnu`, push with
`~/xhome/qemu/windows11-passthrough/push-to-vm.sh`, then in the VM type text
with accents and emoji into Notepad and try each symbol.
