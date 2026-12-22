/**
 * @file
 * @brief The password file, and random passwords from BCryptGenRandom().
 */

#include "Password.h"
#include <bcrypt.h>
#include <shlobj.h>
#include <string.h>
#include <strsafe.h>

/** @brief Random bytes in a new password: 128 bits. */
#define PASSWORD_RANDOM_LEN 16

/** @brief What a password can have, as in FullControlX-web's Password.zig. */
#define PASSWORD_CHARS                                                         \
  "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~"

/**
 * @brief Get the path of the password file, and create its folder.
 *
 * @param[out] path Receives the path.
 * @param size The size of `path`, in characters.
 * @return TRUE on success.
 */
static BOOL _PasswordPath(WCHAR *path, size_t size) {
  WCHAR appData[MAX_PATH];
  if (SHGetFolderPathW(NULL, CSIDL_LOCAL_APPDATA, NULL, SHGFP_TYPE_CURRENT,
                       appData) != S_OK) {
    return FALSE;
  }
  if (FAILED(StringCchPrintfW(path, size, L"%s\\FullControlX", appData))) {
    return FALSE;
  }
  if (!CreateDirectoryW(path, NULL) && GetLastError() != ERROR_ALREADY_EXISTS) {
    return FALSE;
  }
  return SUCCEEDED(StringCchCatW(path, size, L"\\password.txt"));
}

/**
 * @brief Write a new random password, in hexadecimal.
 *
 * @param file The file, empty and open for writing.
 * @param[out] text Receives the password, PASSWORD_SIZE characters at most.
 * @return TRUE on success.
 */
static BOOL _PasswordCreate(HANDLE file, char *text) {
  UCHAR bytes[PASSWORD_RANDOM_LEN];
  if (BCryptGenRandom(NULL, bytes, sizeof(bytes),
                      BCRYPT_USE_SYSTEM_PREFERRED_RNG) != 0) {
    return FALSE;
  }
  for (int i = 0; i < PASSWORD_RANDOM_LEN; i++) {
    StringCchPrintfA(text + i * 2, 3, "%02x", bytes[i]);
  }
  DWORD len = PASSWORD_RANDOM_LEN * 2;
  DWORD written = 0;
  return WriteFile(file, text, len, &written, NULL) && written == len;
}

BOOL PasswordLoadOrCreate(WCHAR *password) {
  WCHAR path[MAX_PATH + 32];
  if (!_PasswordPath(path, ARRAYSIZE(path))) {
    return FALSE;
  }
  HANDLE file = CreateFileW(path, GENERIC_READ | GENERIC_WRITE, FILE_SHARE_READ,
                            NULL, OPEN_ALWAYS, FILE_ATTRIBUTE_NORMAL, NULL);
  if (file == INVALID_HANDLE_VALUE) {
    return FALSE;
  }
  // Room for a line end after the longest password: editors like to add one.
  char text[PASSWORD_SIZE + 2] = {0};
  DWORD len = 0;
  BOOL ok = ReadFile(file, text, sizeof(text) - 1, &len, NULL);
  if (ok && len == 0) {
    ok = _PasswordCreate(file, text);
  }
  CloseHandle(file);
  if (!ok) {
    return FALSE;
  }

  text[strcspn(text, "\r\n")] = 0;
  size_t valid = strspn(text, PASSWORD_CHARS);
  if (valid == 0 || valid >= PASSWORD_SIZE || text[valid] != 0) {
    return FALSE;
  }
  // Only ASCII here, so each char is one WCHAR.
  for (size_t i = 0; i <= valid; i++) {
    password[i] = (WCHAR)text[i];
  }
  return TRUE;
}
