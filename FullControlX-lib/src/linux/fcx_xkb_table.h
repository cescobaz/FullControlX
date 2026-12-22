/**
 * @file
 * @brief Character to key table for one xkb layout.
 *
 * Which evdev key, with Shift and/or AltGr, types a given Unicode character.
 * Built from libxkbcommon and xkeyboard-config, the same layouts X11 and
 * Wayland use. No device needed, so it can be tested on its own.
 */

#pragma once

#include <stdint.h>

struct xkb_context;
struct fcx_xkb_table;

/** @brief A character and the key that types it. */
struct fcx_xkb_key {
  uint32_t utf32;   /**< The character. */
  uint16_t keycode; /**< evdev key code (KEY_*), as sent through uinput. */
  uint8_t shift;    /**< 1: hold Shift. */
  uint8_t altgr;    /**< 1: hold AltGr (right Alt). */
};

/**
 * @brief Build the table of a layout.
 *
 * @param ctx The xkb context to load the layout with.
 * @param layout xkb's "layout" or "layout(variant)", for example "it" or
 *               "de(nodeadkeys)".
 * @return The table, to free with fcx_xkb_table_free(), or NULL when the layout
 *         does not exist or does not compile.
 */
struct fcx_xkb_table *fcx_xkb_table_new(struct xkb_context *ctx,
                                        const char *layout);

/**
 * @brief Find the key that types a character.
 *
 * @param table The table, or NULL for an empty one.
 * @param utf32 The character.
 * @return The key, owned by the table, or NULL when this layout cannot type it.
 */
const struct fcx_xkb_key *fcx_xkb_table_find(const struct fcx_xkb_table *table,
                                             uint32_t utf32);

/**
 * @brief Get the number of characters in a table.
 *
 * @param table The table, or NULL for an empty one.
 * @return The number of characters.
 */
uint32_t fcx_xkb_table_len(const struct fcx_xkb_table *table);

/**
 * @brief Free a table.
 *
 * @param table The table. NULL does nothing.
 */
void fcx_xkb_table_free(struct fcx_xkb_table *table);
