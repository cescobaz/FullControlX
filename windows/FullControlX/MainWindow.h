/**
 * @file
 * @brief The main window of the tray app.
 */

#include <tchar.h>
#include <windows.h>

/**
 * @brief Create the main window and run the message loop until the app quits.
 *
 * @param hInstance The instance of the app.
 * @param nShowCmd How to show the window (SW_*).
 * @return The exit code: 1 when the window cannot be created.
 */
int MainWindowCreate(_In_ HINSTANCE hInstance, _In_ int nShowCmd);