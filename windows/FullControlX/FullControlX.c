/**
 * @file
 * @brief Entry point of the Windows tray app.
 *
 * LoadIconMetric() needs comctl32 v6; the manifest that selects it is embedded
 * by Resorces.rc (FullControlX.manifest), and build.zig links comctl32. (MSVC
 * used \#pragma comment for both, which Zig ignores.)
 */

#include "FullControlX.h"
#include "MainWindow.h"
#include <windows.h>

/**
 * @brief Entry point: opens the main window and runs until the app quits.
 *
 * @param hInstance The instance of the app.
 * @param hPrevInstance Unused, always NULL.
 * @param lpCmdLine Unused.
 * @param nShowCmd How to show the window (SW_*).
 * @return The exit code.
 */
int WINAPI WinMain(_In_ HINSTANCE hInstance, _In_opt_ HINSTANCE hPrevInstance,
                   _In_ LPSTR lpCmdLine, _In_ int nShowCmd) {
  (void)hPrevInstance;
  (void)lpCmdLine;
  return MainWindowCreate(hInstance, nShowCmd);
}
