/**
 * @file
 * @brief System details on Windows.
 */

#include "../fcx_system.h"
#include <stdio.h>
#include <windows.h>

/**
 * @brief The type of RtlGetVersion(), looked up at runtime from ntdll.
 *
 * It reports the real Windows version; GetVersionEx() lies to apps without a
 * compatibility manifest.
 */
typedef LONG(WINAPI *rtl_get_version_fn)(OSVERSIONINFOW *);

/**
 * @brief Write the Windows version, for example "Windows 10.0.19045".
 *
 * @param[out] buf Receives the text; only "Windows" when unknown.
 * @param size The size of `buf`.
 */
static void _fcx_system_fill_os_version(char *buf, size_t size) {
  OSVERSIONINFOW v;
  memset(&v, 0, sizeof(v));
  v.dwOSVersionInfoSize = sizeof(v);
  HMODULE ntdll = GetModuleHandleW(L"ntdll.dll");
  rtl_get_version_fn rtl_get_version =
      ntdll ? (rtl_get_version_fn)(void *)GetProcAddress(ntdll, "RtlGetVersion")
            : NULL;
  if (rtl_get_version != NULL && rtl_get_version(&v) == 0) {
    snprintf(buf, size, "Windows %lu.%lu.%lu", v.dwMajorVersion,
             v.dwMinorVersion, v.dwBuildNumber);
  } else {
    snprintf(buf, size, "Windows");
  }
}

void fcx_system_info(fcx_system_info_t *info) {
  _fcx_system_fill_os_version(info->os_version, sizeof(info->os_version));

  DWORD size = sizeof(info->hostname);
  if (!GetComputerNameA(info->hostname, &size)) {
    info->hostname[0] = '\0';
  }

  size = sizeof(info->username);
  if (!GetUserNameA(info->username, &size)) {
    info->username[0] = '\0';
  }
  // No portable "full name" for local accounts; use the account name.
  snprintf(info->full_user_name, sizeof(info->full_user_name), "%s",
           info->username);

  DWORD n = GetEnvironmentVariableA("USERPROFILE", info->home_directory,
                                    sizeof(info->home_directory));
  if (n == 0 || n >= sizeof(info->home_directory)) {
    info->home_directory[0] = '\0';
  }
}
