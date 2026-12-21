#pragma once

// Character -> key table for one xkb layout: which evdev key, with Shift
// and/or AltGr, types a given Unicode character. Built from libxkbcommon and
// xkeyboard-config, the same layouts X11 and Wayland use. No device needed,
// so it can be tested on its own.

#include <stdint.h>

struct xkb_context;
struct fcx_xkb_table;

struct fcx_xkb_key {
  uint32_t utf32;   // the character
  uint16_t keycode; // evdev key code (KEY_*), as sent through uinput
  uint8_t shift;    // 1: hold Shift
  uint8_t altgr;    // 1: hold AltGr (right Alt)
};

// `layout` is xkb's "layout" or "layout(variant)", for example "it" or
// "de(nodeadkeys)". NULL when the layout does not exist or does not compile.
struct fcx_xkb_table *fcx_xkb_table_new(struct xkb_context *ctx,
                                        const char *layout);

// The key for `utf32`, or NULL when this layout cannot type it.
const struct fcx_xkb_key *fcx_xkb_table_find(const struct fcx_xkb_table *table,
                                             uint32_t utf32);

// The number of characters in the table.
uint32_t fcx_xkb_table_len(const struct fcx_xkb_table *table);

void fcx_xkb_table_free(struct fcx_xkb_table *table);
