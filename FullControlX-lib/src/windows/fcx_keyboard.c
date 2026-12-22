/**
 * @file
 * @brief The keyboard on Windows, with SendInput().
 *
 * Text is sent as Unicode characters, not as keys, so it does not depend on
 * the Windows keyboard layout.
 */

#include "../fcx_keyboard.h"
#include "../logger.h"
#include <stdlib.h>
#include <string.h>
#include <windows.h>

/**
 * @brief What every fcx_keyboard_t points at.
 *
 * The handle only exists to satisfy the shared API. It is not NULL, so
 * Devices.zig can tell that creation succeeded.
 */
static int _fcx_keyboard_placeholder;

/** @brief A key name and the key it presses. */
struct fcx_keyboard_symbol {
  const char *name; /**< The name fcx_keyboard_type_symbol() accepts. */
  WORD vk;          /**< Virtual key code (VK_*). */
  DWORD flags;      /**< KEYEVENTF_EXTENDEDKEY, or 0. */
};

/**
 * @brief The key names.
 *
 * The same names as macOS, where "delete" is Backspace, plus "backspace" as on
 * Linux. There is no brightness: Windows has no virtual key for it.
 */
static const struct fcx_keyboard_symbol _fcx_keyboard_symbols_table[] = {
    {"left", VK_LEFT, KEYEVENTF_EXTENDEDKEY},
    {"right", VK_RIGHT, KEYEVENTF_EXTENDEDKEY},
    {"up", VK_UP, KEYEVENTF_EXTENDEDKEY},
    {"down", VK_DOWN, KEYEVENTF_EXTENDEDKEY},
    {"home", VK_HOME, KEYEVENTF_EXTENDEDKEY},
    {"end", VK_END, KEYEVENTF_EXTENDEDKEY},
    {"pageup", VK_PRIOR, KEYEVENTF_EXTENDEDKEY},
    {"pagedown", VK_NEXT, KEYEVENTF_EXTENDEDKEY},
    {"forwarddelete", VK_DELETE, KEYEVENTF_EXTENDEDKEY},
    {"backspace", VK_BACK, 0},
    {"delete", VK_BACK, 0},
    {"return", VK_RETURN, 0},
    {"tab", VK_TAB, 0},
    {"space", VK_SPACE, 0},
    {"escape", VK_ESCAPE, 0},
    {"back", VK_MEDIA_PREV_TRACK, KEYEVENTF_EXTENDEDKEY},
    {"forward", VK_MEDIA_NEXT_TRACK, KEYEVENTF_EXTENDEDKEY},
    {"playpause", VK_MEDIA_PLAY_PAUSE, KEYEVENTF_EXTENDEDKEY},
    {"mute", VK_VOLUME_MUTE, KEYEVENTF_EXTENDEDKEY},
    {"volumeup", VK_VOLUME_UP, KEYEVENTF_EXTENDEDKEY},
    {"volumedown", VK_VOLUME_DOWN, KEYEVENTF_EXTENDEDKEY},
};

/** @brief The number of key names. */
#define FCX_SYMBOLS_COUNT                                                      \
  ((int)(sizeof(_fcx_keyboard_symbols_table) /                                 \
         sizeof(_fcx_keyboard_symbols_table[0])))

fcx_keyboard_t *fcx_keyboard_create(const char *keymap_name) {
  (void)keymap_name;
  return &_fcx_keyboard_placeholder;
}

void fcx_keyboard_free(fcx_keyboard_t *keyboard) { (void)keyboard; }

/**
 * @brief Send a press and a release together.
 *
 * @param vk The virtual key code (VK_*), 0 with KEYEVENTF_UNICODE.
 * @param scan The UTF-16 unit with KEYEVENTF_UNICODE, else 0.
 * @param flags The KEYEVENTF_* flags of both events.
 * @return 0 when both were inserted, 1 otherwise.
 */
static int _fcx_keyboard_send_key(WORD vk, WORD scan, DWORD flags) {
  INPUT inputs[2];
  memset(inputs, 0, sizeof(inputs));
  inputs[0].type = INPUT_KEYBOARD;
  inputs[0].ki.wVk = vk;
  inputs[0].ki.wScan = scan;
  inputs[0].ki.dwFlags = flags;
  inputs[1] = inputs[0];
  inputs[1].ki.dwFlags |= KEYEVENTF_KEYUP;
  return SendInput(2, inputs, sizeof(INPUT)) == 2 ? 0 : 1;
}

/**
 * @brief Type one UTF-16 unit.
 *
 * @param unit The unit. A surrogate pair takes two calls.
 * @return 0 on success, 1 on failure.
 */
static int _fcx_keyboard_type_unit(WCHAR unit) {
  switch (unit) {
  // Apps handle these two as keys, not as characters.
  case L'\n':
    return _fcx_keyboard_send_key(VK_RETURN, 0, 0);
  case L'\t':
    return _fcx_keyboard_send_key(VK_TAB, 0, 0);
  // "\r\n" is one Return, sent for the '\n'.
  case L'\r':
    return 0;
  default:
    return _fcx_keyboard_send_key(0, unit, KEYEVENTF_UNICODE);
  }
}

int fcx_keyboard_type_text(fcx_keyboard_t *keyboard, const char *text) {
  (void)keyboard;
  // Both lengths include the final 0.
  int len =
      MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, text, -1, NULL, 0);
  if (len == 0) {
    FCX_LOG_ERR("Text is not valid UTF-8");
    return 1;
  }
  WCHAR *units = malloc((size_t)len * sizeof(WCHAR));
  if (units == NULL) {
    return 1;
  }
  MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, text, -1, units, len);
  int rc = 0;
  for (int i = 0; i < len - 1 && rc == 0; i++) {
    rc = _fcx_keyboard_type_unit(units[i]);
  }
  free(units);
  return rc;
}

int fcx_keyboard_type_symbol(fcx_keyboard_t *keyboard, const char *symbol) {
  (void)keyboard;
  for (int i = 0; i < FCX_SYMBOLS_COUNT; i++) {
    const struct fcx_keyboard_symbol *s = &_fcx_keyboard_symbols_table[i];
    if (strcmp(symbol, s->name) == 0) {
      return _fcx_keyboard_send_key(s->vk, 0, s->flags);
    }
  }
  FCX_LOG_WARN("symbol not found: %s", symbol);
  return 1;
}

int fcx_keyboard_set_layout(fcx_keyboard_t *keyboard, const char *layout) {
  (void)keyboard;
  (void)layout;
  return 1;
}

const char *fcx_keyboard_layout(fcx_keyboard_t *keyboard) {
  (void)keyboard;
  return NULL;
}

int fcx_keyboard_symbols(const char **out, int cap) {
  for (int i = 0; i < FCX_SYMBOLS_COUNT && i < cap; i++) {
    out[i] = _fcx_keyboard_symbols_table[i].name;
  }
  return FCX_SYMBOLS_COUNT;
}
