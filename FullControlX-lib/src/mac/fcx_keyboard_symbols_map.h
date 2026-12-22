/**
 * @file
 * @brief Key names, such as "volumeup", to macOS key codes.
 *
 * Two tables: ordinary keys, and system keys (volume, brightness, media...).
 */

/**
 * @brief Get the table of key names, built on the first call.
 *
 * @return A static array of fcx_keyboard_map_symbols_size() names, indexed by
 *         virtual key code (kVK_*). NULL for the keys without a name.
 */
char **fcx_keyboard_map_symbols();

/**
 * @brief Get the size of the fcx_keyboard_map_symbols() table.
 *
 * @return The number of entries, NULL ones included.
 */
int fcx_keyboard_map_symbols_size();

/**
 * @brief Get the table of system key names (volume, brightness, media...),
 * built on the first call.
 *
 * @return A static array of fcx_keyboard_map_system_aux_symbols_size() names,
 *         indexed by NX_KEYTYPE_*. NULL for the keys without a name.
 */
char **fcx_keyboard_map_system_aux_symbols();

/**
 * @brief Get the size of the fcx_keyboard_map_system_aux_symbols() table.
 *
 * @return The number of entries, NULL ones included.
 */
int fcx_keyboard_map_system_aux_symbols_size();
