/**
 * @file
 * @brief Builds and searches the table of a layout, see fcx_xkb_table.h.
 */

#include "fcx_xkb_table.h"
#include <stdlib.h>
#include <string.h>
#include <xkbcommon/xkbcommon-names.h>
#include <xkbcommon/xkbcommon.h>

/** @brief xkb key codes are evdev key codes + 8 (an X11 legacy). */
#define EVDEV_OFFSET 8
/**
 * @brief Only keys below this are used.
 *
 * The uinput keyboard enables key codes 1..255, and above are media keys
 * (KEY_EURO, KEY_NUMERIC_1...) that apps rarely map.
 */
#define MAX_KEYCODE 256
/**
 * @brief How many masks to read for each level of a key.
 *
 * Enough for any real key: a level is rarely reached by more than a few masks.
 */
#define MAX_MASKS 16

/** @brief The characters a layout can type. */
struct fcx_xkb_table {
  struct fcx_xkb_key *keys; /**< Sorted by utf32, one entry per character. */
  uint32_t len;             /**< The number of entries in `keys`. */
};

/** @brief What fcx_xkb_table_new() collects while it goes over the keys. */
struct builder {
  struct xkb_keymap *keymap; /**< The keymap of the layout. */
  xkb_mod_mask_t shift;      /**< Mask of Shift. */
  xkb_mod_mask_t altgr;      /**< Mask of AltGr: LevelThree and/or Mod5. */
  struct fcx_xkb_key *keys;  /**< Keys found so far; a character can repeat. */
  uint32_t len;              /**< The number of entries in `keys`. */
  uint32_t cap;              /**< The number of entries `keys` has room for. */
  int failed;                /**< 1: out of memory, some keys are missing. */
};

/**
 * @brief Get the mask of a modifier.
 *
 * @param keymap The keymap to look in.
 * @param name The xkb name of the modifier.
 * @return The mask, or 0 when the keymap does not have this modifier.
 */
static xkb_mod_mask_t mod_bit(struct xkb_keymap *keymap, const char *name) {
  xkb_mod_index_t i = xkb_keymap_mod_get_index(keymap, name);
  return i == XKB_MOD_INVALID ? 0 : (xkb_mod_mask_t)1 << i;
}

/**
 * @brief Count the modifiers in a mask.
 *
 * @param m The mask.
 * @return The number of bits set.
 */
static int popcount(xkb_mod_mask_t m) {
  int n = 0;
  for (; m; m &= m - 1)
    n++;
  return n;
}

/**
 * @brief Choose the simplest way to reach a level.
 *
 * @param b The builder, for its Shift and AltGr masks.
 * @param masks The masks that reach the level.
 * @param n The number of masks.
 * @return The mask with the fewest modifiers that uses only Shift and AltGr, or
 *         -1 when there is none (needs Control, Lock, NumLock...).
 */
static long best_mask(const struct builder *b, const xkb_mod_mask_t *masks,
                      size_t n) {
  xkb_mod_mask_t allowed = b->shift | b->altgr;
  long best = -1;
  for (size_t i = 0; i < n; i++) {
    if (masks[i] & ~allowed)
      continue;
    if (best < 0 || popcount(masks[i]) < popcount((xkb_mod_mask_t)best))
      best = masks[i];
  }
  return best;
}

/**
 * @brief Append a key to the builder, growing it as needed.
 *
 * @param b The builder. Its `failed` is set when out of memory.
 * @param key The key to append.
 */
static void add(struct builder *b, struct fcx_xkb_key key) {
  if (b->len == b->cap) {
    uint32_t cap = b->cap ? b->cap * 2 : 256;
    struct fcx_xkb_key *keys = realloc(b->keys, cap * sizeof(*keys));
    if (!keys) {
      b->failed = 1;
      return;
    }
    b->keys = keys;
    b->cap = cap;
  }
  b->keys[b->len++] = key;
}

/**
 * @brief Add every character a key can type to the builder.
 *
 * An xkb_keymap_key_iter_t, for xkb_keymap_key_for_each().
 *
 * @param keymap The keymap the key is in.
 * @param xkb_key The xkb key code (evdev + EVDEV_OFFSET).
 * @param data The struct builder.
 */
static void each_key(struct xkb_keymap *keymap, xkb_keycode_t xkb_key,
                     void *data) {
  struct builder *b = data;
  if (xkb_key <= EVDEV_OFFSET || xkb_key - EVDEV_OFFSET >= MAX_KEYCODE)
    return;
  xkb_level_index_t levels = xkb_keymap_num_levels_for_key(keymap, xkb_key, 0);
  for (xkb_level_index_t level = 0; level < levels; level++) {
    const xkb_keysym_t *syms;
    if (xkb_keymap_key_get_syms_by_level(keymap, xkb_key, 0, level, &syms) != 1)
      continue;
    uint32_t utf32 = xkb_keysym_to_utf32(syms[0]);
    if (utf32 == 0)
      continue;
    xkb_mod_mask_t masks[MAX_MASKS];
    size_t n = xkb_keymap_key_get_mods_for_level(keymap, xkb_key, 0, level,
                                                 masks, MAX_MASKS);
    long mask = best_mask(b, masks, n);
    if (mask < 0)
      continue;
    add(b, (struct fcx_xkb_key){
               .utf32 = utf32,
               .keycode = (uint16_t)(xkb_key - EVDEV_OFFSET),
               .shift = (mask & b->shift) != 0,
               .altgr = (mask & b->altgr) != 0,
           });
  }
}

/**
 * @brief Count the modifiers a key needs.
 *
 * @param k The key.
 * @return 0, 1 or 2.
 */
static int cost(const struct fcx_xkb_key *k) { return k->shift + k->altgr; }

/**
 * @brief Order keys for qsort().
 *
 * By character, then fewest modifiers, then lowest key code, so the first entry
 * of each character is the one to keep: "1" from the number row (KEY_1), not
 * from the keypad (KEY_KP1).
 *
 * @param pa The first struct fcx_xkb_key.
 * @param pb The second struct fcx_xkb_key.
 * @return Negative, 0 or positive, as qsort() expects.
 */
static int compare(const void *pa, const void *pb) {
  const struct fcx_xkb_key *a = pa, *b = pb;
  if (a->utf32 != b->utf32)
    return a->utf32 < b->utf32 ? -1 : 1;
  if (cost(a) != cost(b))
    return cost(a) - cost(b);
  return (int)a->keycode - (int)b->keycode;
}

/**
 * @brief Check an xkb layout or variant name.
 *
 * Letters, digits, '_' and '-'. Names become file names inside xkb, so nothing
 * else ('/', '.', ',') gets through.
 *
 * @param s The name. An empty one is valid.
 * @return 1 when valid, 0 otherwise.
 */
static int valid_name(const char *s) {
  for (; *s; s++) {
    char ch = *s;
    if (!((ch >= 'a' && ch <= 'z') || (ch >= 'A' && ch <= 'Z') ||
          (ch >= '0' && ch <= '9') || ch == '_' || ch == '-'))
      return 0;
  }
  return 1;
}

/**
 * @brief Split "de(nodeadkeys)" into "de" and "nodeadkeys".
 *
 * @param spec The text to split.
 * @param[out] layout Receives the layout.
 * @param[out] variant Receives the variant, empty when there is none.
 * @param size The size of `layout` and of `variant`.
 * @return 1 on success, 0 when `spec` is malformed or too long.
 */
static int split_layout(const char *spec, char *layout, char *variant,
                        size_t size) {
  size_t len = strlen(spec);
  if (len == 0 || len >= size)
    return 0;
  const char *open = strchr(spec, '(');
  if (!open) {
    memcpy(layout, spec, len + 1);
    variant[0] = 0;
    return 1;
  }
  size_t layout_len = (size_t)(open - spec);
  size_t variant_len = len - layout_len - 2;
  if (layout_len == 0 || spec[len - 1] != ')' || len < layout_len + 3)
    return 0;
  memcpy(layout, spec, layout_len);
  layout[layout_len] = 0;
  memcpy(variant, open + 1, variant_len);
  variant[variant_len] = 0;
  return 1;
}

struct fcx_xkb_table *fcx_xkb_table_new(struct xkb_context *ctx,
                                        const char *spec) {
  char layout[128], variant[128];
  if (!ctx || !spec || !split_layout(spec, layout, variant, sizeof(layout)))
    return NULL;
  // Also rejects a comma, which would ask for several layouts (groups).
  if (!valid_name(layout) || !valid_name(variant))
    return NULL;
  struct xkb_rule_names names = {
      .rules = "evdev",
      .model = "pc105",
      .layout = layout,
      .variant = variant[0] ? variant : NULL,
  };
  struct xkb_keymap *keymap =
      xkb_keymap_new_from_names(ctx, &names, XKB_KEYMAP_COMPILE_NO_FLAGS);
  if (!keymap)
    return NULL;

  struct builder b = {
      .keymap = keymap,
      .shift = mod_bit(keymap, XKB_MOD_NAME_SHIFT),
      .altgr = mod_bit(keymap, XKB_VMOD_NAME_LEVEL3) |
               mod_bit(keymap, XKB_MOD_NAME_MOD5),
  };
  xkb_keymap_key_for_each(keymap, each_key, &b);
  xkb_keymap_unref(keymap);

  struct fcx_xkb_table *table = malloc(sizeof(*table));
  if (b.failed || b.len == 0 || !table) {
    free(b.keys);
    free(table);
    return NULL;
  }
  qsort(b.keys, b.len, sizeof(*b.keys), compare);
  uint32_t out = 0;
  for (uint32_t i = 0; i < b.len; i++) {
    if (out > 0 && b.keys[out - 1].utf32 == b.keys[i].utf32)
      continue;
    b.keys[out++] = b.keys[i];
  }
  table->keys = b.keys;
  table->len = out;
  return table;
}

/**
 * @brief Compare a character with a table entry, for bsearch().
 *
 * @param pkey The character, a uint32_t.
 * @param pentry The entry, a struct fcx_xkb_key.
 * @return Negative, 0 or positive, as bsearch() expects.
 */
static int compare_utf32(const void *pkey, const void *pentry) {
  uint32_t key = *(const uint32_t *)pkey;
  uint32_t entry = ((const struct fcx_xkb_key *)pentry)->utf32;
  return key < entry ? -1 : key > entry ? 1 : 0;
}

const struct fcx_xkb_key *fcx_xkb_table_find(const struct fcx_xkb_table *table,
                                             uint32_t utf32) {
  if (!table)
    return NULL;
  return bsearch(&utf32, table->keys, table->len, sizeof(*table->keys),
                 compare_utf32);
}

uint32_t fcx_xkb_table_len(const struct fcx_xkb_table *table) {
  return table ? table->len : 0;
}

void fcx_xkb_table_free(struct fcx_xkb_table *table) {
  if (!table)
    return;
  free(table->keys);
  free(table);
}
