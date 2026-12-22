/**
 * @file
 * @brief Read details about the system and the user.
 *
 * One implementation per platform: linux/fcx_system.c, mac/fcx_system.m and
 * windows/fcx_system.c.
 */

#ifndef FCX_SYSTEM_H
#define FCX_SYSTEM_H

/** @brief The size of each string in fcx_system_info_t, final NUL included. */
#define FCX_SYSTEM_STR_MAX 256

/**
 * @brief System details, as NUL-terminated strings.
 *
 * Empty when not known, cut when longer than FCX_SYSTEM_STR_MAX - 1 bytes.
 */
typedef struct {
  char os_version[FCX_SYSTEM_STR_MAX];     /**< Name and version of the OS. */
  char username[FCX_SYSTEM_STR_MAX];       /**< Account name. */
  char full_user_name[FCX_SYSTEM_STR_MAX]; /**< Name of the person. On Windows
                                                the account name. */
  char home_directory[FCX_SYSTEM_STR_MAX]; /**< Path of the home directory. */
  char hostname[FCX_SYSTEM_STR_MAX];       /**< Name of the computer. */
} fcx_system_info_t;

/**
 * @brief Read the system details.
 *
 * @param[out] info Filled with the details; allocated by the caller, for
 *                  example on the stack. Fields that do not apply on the
 *                  current platform are set to an empty string.
 */
void fcx_system_info(fcx_system_info_t *info);

#endif // FCX_SYSTEM_H
