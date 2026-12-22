/**
 * @file
 * @brief The keyboard on Linux: a virtual device made with uinput.
 */

#include "../fcx_keyboard.h"
#include "../logger.h"
#include "fcx_keyboard_map.h"
#include "fcx_xkb_table.h"
#include <errno.h>
#include <fcntl.h>
#include <linux/input-event-codes.h>
#include <linux/uinput.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <unistd.h>
#include <xkbcommon/xkbcommon.h>

/**
 * @brief The keyboard device on Linux, behind fcx_keyboard_t.
 *
 * Characters are typed by looking them up in an xkb layout (libxkbcommon +
 * xkeyboard-config): the layout must match the one the desktop or console
 * uses, since the uinput device sends key codes, not characters.
 */
struct fcx_keyboard {
  struct xkb_context *xkb;     /**< Loads the layouts. NULL on failure. */
  struct fcx_xkb_table *table; /**< NULL when no layout could be loaded. */
  char layout[64];             /**< Name of `table`'s layout, "" when NULL. */
  struct uinput_setup usetup;  /**< Name and ids of the uinput device. */
  int fd;                      /**< -1 until /dev/uinput could be opened. */
  int open_errno;              /**< Last open error, to log each one once. */
};

int fcx_keyboard_set_layout(fcx_keyboard_t *keyboard, const char *layout) {
  struct fcx_keyboard *kb = keyboard;
  if (!kb || !layout)
    return 1;
  struct fcx_xkb_table *table = fcx_xkb_table_new(kb->xkb, layout);
  if (!table) {
    FCX_LOG_ERR("fcx_keyboard_set_layout: cannot load layout %s", layout);
    return 1;
  }
  fcx_xkb_table_free(kb->table);
  kb->table = table;
  snprintf(kb->layout, sizeof(kb->layout), "%s", layout);
  FCX_LOG_INFO("fcx_keyboard layout %s (%u characters)", layout,
               fcx_xkb_table_len(table));
  return 0;
}

const char *fcx_keyboard_layout(fcx_keyboard_t *keyboard) {
  struct fcx_keyboard *kb = keyboard;
  return kb && kb->table ? kb->layout : NULL;
}

/**
 * @brief Create the uinput device unless it already exists.
 *
 * Retried on every use, see _fcx_mouse_open().
 *
 * @param keyboard The keyboard device.
 * @return 0 when the device is ready, 1 on failure (each error logged once).
 */
static int _fcx_keyboard_open(struct fcx_keyboard *keyboard) {
  if (keyboard->fd >= 0)
    return 0;
  int fd = open("/dev/uinput", O_WRONLY | O_NONBLOCK | O_CLOEXEC);
  if (fd < 0)
    goto error;

  ioctl(fd, UI_SET_EVBIT, EV_KEY);
  for (int i = 1; i <= 256; i++) {
    ioctl(fd, UI_SET_KEYBIT, i);
  }

  if (ioctl(fd, UI_DEV_SETUP, &keyboard->usetup) < 0 ||
      ioctl(fd, UI_DEV_CREATE) < 0)
    goto error;

  if (keyboard->open_errno)
    FCX_LOG_INFO("fcx_keyboard: /dev/uinput is now available");
  keyboard->open_errno = 0;
  keyboard->fd = fd;
  return 0;

error:;
  int err = errno;
  if (fd >= 0)
    close(fd);
  if (err != keyboard->open_errno)
    FCX_LOG_ERR("fcx_keyboard: cannot use /dev/uinput: %s; retry on next use",
                strerror(err));
  keyboard->open_errno = err;
  return 1;
}

fcx_keyboard_t *fcx_keyboard_create(const char *keymap_name) {
  struct fcx_keyboard *keyboard = calloc(1, sizeof(struct fcx_keyboard));
  if (!keyboard)
    return NULL;
  keyboard->xkb = xkb_context_new(XKB_CONTEXT_NO_FLAGS);
  if (!keyboard->xkb) {
    FCX_LOG_ERR("fcx_keyboard_create: xkb_context_new failed");
  } else if (keymap_name) {
    fcx_keyboard_set_layout(keyboard, keymap_name);
  }
  keyboard->fd = -1;
  keyboard->usetup.id.bustype = BUS_USB;
  keyboard->usetup.id.vendor = 0x1234;  /* sample vendor */
  keyboard->usetup.id.product = 0x8765; /* sample product */
  strcpy(keyboard->usetup.name, "FullControlX Keyboard");
  _fcx_keyboard_open(keyboard);
  return keyboard;
}

void fcx_keyboard_free(fcx_keyboard_t *keyboard) {
  struct fcx_keyboard *kb = keyboard;
  if (kb->fd >= 0) {
    ioctl(kb->fd, UI_DEV_DESTROY);
    close(kb->fd);
  }
  fcx_xkb_table_free(kb->table);
  if (kb->xkb)
    xkb_context_unref(kb->xkb);
  free(kb);
}

/**
 * @brief Write one input event to the uinput device.
 *
 * @param fd The uinput device.
 * @param type The event type (EV_*).
 * @param code The event code (KEY_*, SYN_*).
 * @param val The event value.
 * @return The number of bytes written, or -1 on error.
 */
static int _fcx_keyboard_emit(int fd, int type, int code, int val) {
  struct input_event ie;
  ie.type = type;
  ie.code = code;
  ie.value = val;
  ie.time.tv_sec = 0;
  ie.time.tv_usec = 0;
  return write(fd, &ie, sizeof(ie));
}

/**
 * @brief Press a key and hold it.
 *
 * @param keyboard The keyboard device.
 * @param keycode The evdev key code (KEY_*).
 * @return 0 on success, 1 when there is no uinput device.
 */
static int fcx_keyboard_type_keycode_down(fcx_keyboard_t *keyboard,
                                          int keycode) {
  struct fcx_keyboard *kb = keyboard;
  if (_fcx_keyboard_open(kb) != 0)
    return 1;
  _fcx_keyboard_emit(kb->fd, EV_KEY, keycode, 1);
  _fcx_keyboard_emit(kb->fd, EV_SYN, SYN_REPORT, 0);
  return 0;
}

/**
 * @brief Release a key.
 *
 * @param keyboard The keyboard device.
 * @param keycode The evdev key code (KEY_*).
 * @return 0 on success, 1 when there is no uinput device.
 */
static int fcx_keyboard_type_keycode_up(fcx_keyboard_t *keyboard, int keycode) {
  struct fcx_keyboard *kb = keyboard;
  if (_fcx_keyboard_open(kb) != 0)
    return 1;
  _fcx_keyboard_emit(kb->fd, EV_KEY, keycode, 0);
  _fcx_keyboard_emit(kb->fd, EV_SYN, SYN_REPORT, 0);
  return 0;
}

/**
 * @brief Press and release a key.
 *
 * @param keyboard The keyboard device.
 * @param keycode The evdev key code (KEY_*).
 * @return 0 on success, 1 when there is no uinput device.
 */
static int fcx_keyboard_type_keycode(fcx_keyboard_t *keyboard, int keycode) {
  if (fcx_keyboard_type_keycode_down(keyboard, keycode) != 0)
    return 1;
  return fcx_keyboard_type_keycode_up(keyboard, keycode);
}

/**
 * @brief Decode one UTF-8 code point.
 *
 * @param s The text to read from, NUL-terminated.
 * @param[out] cp Receives the code point. Unchanged on failure.
 * @return The length of the sequence in bytes, or 0 when it is invalid.
 */
static int utf8_decode(const unsigned char *s, uint32_t *cp) {
  if (s[0] < 0x80) {
    *cp = s[0];
    return 1;
  }
  int len;
  uint32_t c, min;
  if ((s[0] & 0xE0) == 0xC0) {
    len = 2, c = s[0] & 0x1F, min = 0x80;
  } else if ((s[0] & 0xF0) == 0xE0) {
    len = 3, c = s[0] & 0x0F, min = 0x800;
  } else if ((s[0] & 0xF8) == 0xF0) {
    len = 4, c = s[0] & 0x07, min = 0x10000;
  } else {
    return 0;
  }
  for (int i = 1; i < len; i++) {
    if ((s[i] & 0xC0) != 0x80)
      return 0;
    c = (c << 6) | (s[i] & 0x3F);
  }
  if (c < min || c > 0x10FFFF || (c >= 0xD800 && c <= 0xDFFF))
    return 0;
  *cp = c;
  return len;
}

/**
 * @brief Type one character, holding Shift and AltGr when it needs them.
 *
 * @param keyboard The keyboard device.
 * @param key The key of the character, from the layout table.
 */
static void _fcx_keyboard_type_key(fcx_keyboard_t *keyboard,
                                   const struct fcx_xkb_key *key) {
  if (key->shift)
    fcx_keyboard_type_keycode_down(keyboard, KEY_LEFTSHIFT);
  if (key->altgr)
    fcx_keyboard_type_keycode_down(keyboard, KEY_RIGHTALT);
  fcx_keyboard_type_keycode(keyboard, key->keycode);
  if (key->altgr)
    fcx_keyboard_type_keycode_up(keyboard, KEY_RIGHTALT);
  if (key->shift)
    fcx_keyboard_type_keycode_up(keyboard, KEY_LEFTSHIFT);
}

int fcx_keyboard_type_text(fcx_keyboard_t *keyboard, const char *text) {
  struct fcx_keyboard *kb = keyboard;
  if (!kb || !text)
    return 1;
  if (_fcx_keyboard_open(kb) != 0)
    return 1;
  const unsigned char *s = (const unsigned char *)text;
  int skipped = 0;
  while (*s) {
    uint32_t cp;
    int len = utf8_decode(s, &cp);
    if (len == 0) {
      FCX_LOG_ERR("fcx_keyboard_type_text: invalid UTF-8, skip a byte");
      skipped = 1;
      s++;
      continue;
    }
    s += len;
    // Enter and Tab are keys, not characters, in every layout.
    if (cp == '\n' || cp == '\r') {
      fcx_keyboard_type_keycode(keyboard, KEY_ENTER);
      continue;
    }
    if (cp == '\t') {
      fcx_keyboard_type_keycode(keyboard, KEY_TAB);
      continue;
    }
    const struct fcx_xkb_key *key = fcx_xkb_table_find(kb->table, cp);
    if (!key) {
      FCX_LOG_ERR("fcx_keyboard_type_text: U+%04X not on the layout, skip",
                  (unsigned)cp);
      skipped = 1;
      continue;
    }
    _fcx_keyboard_type_key(keyboard, key);
  }
  return skipped;
}

int fcx_keyboard_type_symbol(fcx_keyboard_t *keyboard, const char *symbol) {
  char **symbols = fcx_keyboard_map_symbols();
  int size = fcx_keyboard_map_symbols_size();
  for (int i = 0; i < size; i++) {
    char *s = symbols[i];
    if (s != 0 && strcmp(symbol, s) == 0) {
      return fcx_keyboard_type_keycode(keyboard, i);
    }
  }
  return 1;
}

int fcx_keyboard_symbols(const char **out, int cap) {
  char **symbols = fcx_keyboard_map_symbols();
  int size = fcx_keyboard_map_symbols_size();
  int n = 0;
  for (int i = 0; i < size; i++) {
    if (symbols[i] == 0)
      continue;
    if (n < cap)
      out[n] = symbols[i];
    n++;
  }
  return n;
}
