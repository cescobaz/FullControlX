/**
 * @file
 * @brief Key names, such as "volumeup", to evdev key codes.
 */

/**
 * @brief Get the table of key names, built on the first call.
 *
 * @return A static array of fcx_keyboard_map_symbols_size() names, indexed by
 *         evdev key code (KEY_*). NULL for the keys without a name.
 */
char **fcx_keyboard_map_symbols();

/**
 * @brief Get the size of the fcx_keyboard_map_symbols() table.
 *
 * @return The number of entries, NULL ones included.
 */
int fcx_keyboard_map_symbols_size();
