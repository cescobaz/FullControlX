/**
 * @file
 * @brief The web server, FullControlX-web.exe, run as a child process.
 */

#pragma once

#include <windows.h>

/**
 * @brief Set the password of the URL. Call it before the other functions.
 *
 * @param password The password, from PasswordLoadOrCreate().
 */
void ServerSetPassword(const WCHAR *password);

/**
 * @brief Start FullControlX-web.exe, from the folder of this program.
 *
 * It listens on every interface, so phones on the local network can reach it.
 * Windows stops it when this process ends, even after a crash.
 *
 * @param hWnd The window to tell when the server exits by itself.
 * @param exitedMsg The message posted to `hWnd` then.
 * @return TRUE when the process started. It can still exit soon after, for
 *         example when the port is taken.
 */
BOOL ServerStart(HWND hWnd, UINT exitedMsg);

/** @brief Stop the server. `exitedMsg` is not posted any more afterwards. */
void ServerStop(void);

/** @brief Open the web app in the default browser. */
void ServerOpenBrowser(void);
