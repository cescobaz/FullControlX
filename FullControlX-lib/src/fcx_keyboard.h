#pragma once

typedef void fcx_keyboard_t;

fcx_keyboard_t *fcx_keyboard_create(const char *keymap_name);
void fcx_keyboard_free(fcx_keyboard_t *keyboard);

int fcx_keyboard_type_text(fcx_keyboard_t *keyboard, const char *text);

int fcx_keyboard_type_symbol(fcx_keyboard_t *keyboard, const char *symbol);

// Changes the layout used to type text: "us", "it", "de(nodeadkeys)"... in
// xkb's layout(variant) form. 0 on success; on failure the old layout stays.
// Linux only: macOS follows the system's input source, and both macOS and
// Windows return 1.
int fcx_keyboard_set_layout(fcx_keyboard_t *keyboard, const char *layout);

// The layout set by fcx_keyboard_create or fcx_keyboard_set_layout, or NULL
// when none is loaded. Always NULL on macOS and Windows (no layouts).
const char *fcx_keyboard_layout(fcx_keyboard_t *keyboard);

// The names fcx_keyboard_type_symbol accepts on this platform. Writes up to
// `cap` of them to `out` (static strings) and returns how many there are in
// all, so a short `out` can be retried with the right size. A name can
// appear twice. Windows returns 0.
int fcx_keyboard_symbols(const char **out, int cap);
