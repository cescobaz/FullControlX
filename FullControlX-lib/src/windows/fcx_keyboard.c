/**
 * @file
 * @brief The keyboard on Windows: not implemented yet.
 *
 * fcx_keyboard_create() returns NULL (no device), and the typing functions
 * report failure, so requests get an error response instead of silently doing
 * nothing.
 */

#include "../fcx_keyboard.h"

fcx_keyboard_t *fcx_keyboard_create(const char *keymap_name) {
  (void)keymap_name;
  return 0;
}

void fcx_keyboard_free(fcx_keyboard_t *keyboard) { (void)keyboard; }

int fcx_keyboard_type_text(fcx_keyboard_t *keyboard, const char *text) {
  (void)keyboard;
  (void)text;
  return 1;
}

int fcx_keyboard_type_symbol(fcx_keyboard_t *keyboard, const char *symbol) {
  (void)keyboard;
  (void)symbol;
  return 1;
}

int fcx_keyboard_set_layout(fcx_keyboard_t *keyboard, const char *layout) {
  (void)keyboard;
  (void)layout;
  return 1;
}

const char *fcx_keyboard_layout(fcx_keyboard_t *keyboard) {
  (void)keyboard;
  return 0;
}

int fcx_keyboard_symbols(const char **out, int cap) {
  (void)out;
  (void)cap;
  return 0;
}
