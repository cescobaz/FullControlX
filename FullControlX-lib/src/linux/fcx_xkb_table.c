#include "fcx_xkb_table.h"
#include <stdlib.h>
#include <string.h>
#include <xkbcommon/xkbcommon-names.h>
#include <xkbcommon/xkbcommon.h>

// xkb key codes are evdev key codes + 8 (an X11 legacy).
#define EVDEV_OFFSET 8
// Only keys below this: the uinput keyboard enables key codes 1..255, and
// above are media keys (KEY_EURO, KEY_NUMERIC_1...) that apps rarely map.
#define MAX_KEYCODE 256
// Enough for any real key: a level is rarely reached by more than a few masks.
#define MAX_MASKS 16

struct fcx_xkb_table {
  struct fcx_xkb_key *keys; // sorted by utf32, one entry per character
  uint32_t len;
};

struct builder {
  struct xkb_keymap *keymap;
  xkb_mod_mask_t shift;   // mask of Shift
  xkb_mod_mask_t altgr;   // mask of AltGr: LevelThree and/or Mod5
  struct fcx_xkb_key *keys;
  uint32_t len, cap;
  int failed;
};

static xkb_mod_mask_t mod_bit(struct xkb_keymap *keymap, const char *name) {
  xkb_mod_index_t i = xkb_keymap_mod_get_index(keymap, name);
  return i == XKB_MOD_INVALID ? 0 : (xkb_mod_mask_t)1 << i;
}

static int popcount(xkb_mod_mask_t m) {
  int n = 0;
  for (; m; m &= m - 1)
    n++;
  return n;
}

// Of the masks that reach a level, the one with the fewest modifiers that
// uses only Shift and AltGr. -1: none (needs Control, Lock, NumLock...).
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

static int cost(const struct fcx_xkb_key *k) { return k->shift + k->altgr; }

// By character, then fewest modifiers, then lowest key code, so the first
// entry of each character is the one to keep: "1" from the number row
// (KEY_1), not from the keypad (KEY_KP1).
static int compare(const void *pa, const void *pb) {
  const struct fcx_xkb_key *a = pa, *b = pb;
  if (a->utf32 != b->utf32)
    return a->utf32 < b->utf32 ? -1 : 1;
  if (cost(a) != cost(b))
    return cost(a) - cost(b);
  return (int)a->keycode - (int)b->keycode;
}

// xkb layout and variant names: letters, digits, '_' and '-'. They become
// file names inside xkb, so nothing else ('/', '.', ',') gets through.
static int valid_name(const char *s) {
  for (; *s; s++) {
    char ch = *s;
    if (!((ch >= 'a' && ch <= 'z') || (ch >= 'A' && ch <= 'Z') ||
          (ch >= '0' && ch <= '9') || ch == '_' || ch == '-'))
      return 0;
  }
  return 1;
}

// Splits "de(nodeadkeys)" into "de" and "nodeadkeys". 0 when malformed.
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
