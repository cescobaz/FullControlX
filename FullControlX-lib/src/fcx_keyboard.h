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
