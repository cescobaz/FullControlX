/**
 * @file
 * @brief The hidden window of the tray app: it only receives messages.
 */

#pragma once

#include <windows.h>

/** @brief The message to post to the window when the server exits. */
#define MAIN_WINDOW_SERVER_EXITED_MSG (WM_APP + 1)

/**
 * @brief Create the hidden window and its tray icon.
 *
 * @param hInstance The instance of the app.
 * @return The window, or NULL on failure.
 */
HWND MainWindowCreate(_In_ HINSTANCE hInstance);

/**
 * @brief Run the message loop until the app quits.
 *
 * @return The exit code: 0 when the user quits, 1 when the server exited.
 */
int MainWindowRun(void);
