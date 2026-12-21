# Linux keyboard: type characters that need dead keys

## Problem

`FullControlX-lib/src/linux/fcx_xkb_table.c` only maps characters that sit on a key,
with Shift and/or AltGr. Characters reached through dead keys or Compose are
skipped, and `keyboard_type_text` then answers `"keyboard_type_text failed"`.
For example `é` on `us(intl)`/`de`, `ñ` on `us(intl)`, `ü` on `fr`.

## Idea

- While building the table, also record dead keysyms (`dead_acute`,
  `dead_grave`, `dead_diaeresis`, `dead_tilde`, `dead_circumflex`...) and the
  key that types them.
- For a missing character, decompose it (NFD: `é` = `e` + U+0301), map the
  combining mark to its dead keysym, and type dead key + base letter.
- Uppercase: dead key, then the base letter with Shift.
- Test with `us(intl)`, `de`, `fr` in `linux/xkb_table_test.zig`.

Masks that need Lock, Control or LevelFive (some layouts' level 5-8) are
also skipped today; check whether any common layout needs them.
