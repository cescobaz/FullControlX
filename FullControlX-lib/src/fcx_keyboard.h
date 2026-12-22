/**
 * @file
 * @brief Type text and press keys.
 *
 * One implementation per platform: linux/fcx_keyboard.c, mac/fcx_keyboard.c and
 * windows/fcx_keyboard.c. Not thread-safe.
 */

#pragma once

/** @brief A keyboard device. Opaque: each platform has its own struct. */
typedef void fcx_keyboard_t;

/**
 * @brief Create the keyboard device.
 *
 * @param keymap_name Layout to start with, as in fcx_keyboard_set_layout(), or
 *                    NULL for none. Linux only: ignored elsewhere.
 * @return The device, to free with fcx_keyboard_free(), or NULL on failure.
 *         On Linux it is also returned when the layout cannot be loaded, or
 *         while /dev/uinput cannot be opened: typing fails and tries again on
 *         each call.
 */
fcx_keyboard_t *fcx_keyboard_create(const char *keymap_name);

/**
 * @brief Free a keyboard device.
 *
 * @param keyboard The device from fcx_keyboard_create(). Not usable afterwards.
 */
void fcx_keyboard_free(fcx_keyboard_t *keyboard);

/**
 * @brief Type a text, one character at a time.
 *
 * Characters the current layout has no key for are skipped, and the rest is
 * still typed. Windows types any character, whatever the layout. It cannot type
 * into windows of programs that run with higher privileges.
 *
 * @param keyboard The keyboard device.
 * @param text The text, in UTF-8.
 * @return 0 on success, non-zero on failure. Skipped characters make it 1 on
 *         Linux, but not on macOS.
 */
int fcx_keyboard_type_text(fcx_keyboard_t *keyboard, const char *text);

/**
 * @brief Press and release a key given by name, for example "volumeup".
 *
 * @param keyboard The keyboard device.
 * @param symbol One of the names from fcx_keyboard_symbols().
 * @return 0 on success, non-zero on failure or when the name is unknown.
 */
int fcx_keyboard_type_symbol(fcx_keyboard_t *keyboard, const char *symbol);

/**
 * @brief Change the layout used to type text.
 *
 * Linux only: macOS follows the system's input source, and both macOS and
 * Windows return 1.
 *
 * @param keyboard The keyboard device.
 * @param layout "us", "it", "de(nodeadkeys)"... in xkb's layout(variant) form.
 * @return 0 on success, 1 on failure: the old layout then stays.
 */
int fcx_keyboard_set_layout(fcx_keyboard_t *keyboard, const char *layout);

/**
 * @brief Get the layout used to type text.
 *
 * @param keyboard The keyboard device.
 * @return The layout set by fcx_keyboard_create() or fcx_keyboard_set_layout(),
 *         or NULL when none is loaded. Owned by the device. Always NULL on
 *         macOS and Windows (no layouts).
 */
const char *fcx_keyboard_layout(fcx_keyboard_t *keyboard);

/**
 * @brief List the names fcx_keyboard_type_symbol() accepts on this platform.
 *
 * A name can appear twice.
 *
 * @param[out] out Receives up to `cap` names (static strings). Can be NULL when
 *                 `cap` is 0.
 * @param cap The size of `out`.
 * @return How many names there are in all, so a short `out` can be retried with
 *         the right size.
 */
int fcx_keyboard_symbols(const char **out, int cap);
