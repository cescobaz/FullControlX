/**
 * @file
 * @brief The password in the URL of the web app, kept in a file.
 */

#pragma once

#include <windows.h>

/** @brief The size of a password buffer: 128 characters and the final 0. */
#define PASSWORD_SIZE 129

/**
 * @brief Read the password of this user, or create it the first time.
 *
 * It is in %LOCALAPPDATA%\\FullControlX\\password.txt. An empty file counts as
 * missing.
 *
 * @param[out] password Receives the password, PASSWORD_SIZE characters at most.
 * @return TRUE on success. FALSE when the file cannot be read or written, or
 *         holds characters FullControlX-web does not accept.
 */
BOOL PasswordLoadOrCreate(WCHAR *password);
