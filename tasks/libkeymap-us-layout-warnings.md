# libkeymap errors when loading the "us" layout (Linux)

## Problem

On start, `fcx_keyboard_create("us")` (`fcxd/src/fcx_app.c`, loaded by
`fcx_load_keymap` in `fcxd/src/linux/fcx_keyboard.c`) prints to stderr:

```
unknown keysym 'Backtab'
syntax error, unexpected ERROR, expecting NUMBER or LITERAL or PLUS or UNUMBER
```

fcxd keeps running, but part of the keymap may not have loaded. Keys from the
failed part may type wrong or not at all.

Seen on Arch Linux with kbd's `libkeymap.so.1`.

## Fix

- Find which map file is parsed (`/usr/share/kbd/keymaps/i386/qwerty/us.map.gz`
  and its includes) and which line fails.
- Check whether `Backtab` is still a valid keysym for this kbd version, or
  whether fcxd should load the map differently.
- Test typing symbols and special keys after the fix.
