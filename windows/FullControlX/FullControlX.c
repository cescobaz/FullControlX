/**
 * @file
 * @brief Entry point of the Windows tray app.
 *
 * It has no visible window: it starts FullControlX-web.exe, shows an icon in
 * the notification area, and stops the server when the user quits.
 *
 * LoadIconMetric() needs comctl32 v6; the manifest that selects it is embedded
 * by Resorces.rc (FullControlX.manifest), and build.zig links comctl32. (MSVC
 * used \#pragma comment for both, which Zig ignores.)
 */

#include "FullControlX.h"
#include "MainWindow.h"
#include "Password.h"
#include "Server.h"
#include <windows.h>

/**
 * @brief Show an error to the user and wait for OK.
 *
 * @param text The message.
 * @return Always 1, the exit code of the app after an error.
 */
static int _AppFail(const WCHAR *text) {
  // On top: Windows may not let this app take the foreground.
  MessageBoxW(NULL, text, APP_NAME, MB_OK | MB_ICONERROR | MB_TOPMOST);
  return 1;
}

/**
 * @brief Entry point: starts the server and runs until the user quits.
 *
 * When the app already runs, it only opens the web app in the browser.
 *
 * @param hInstance The instance of the app.
 * @param hPrevInstance Unused, always NULL.
 * @param lpCmdLine Unused.
 * @param nShowCmd Unused: there is no window to show.
 * @return The exit code, 0 on success.
 */
int WINAPI WinMain(_In_ HINSTANCE hInstance, _In_opt_ HINSTANCE hPrevInstance,
                   _In_ LPSTR lpCmdLine, _In_ int nShowCmd) {
  (void)hPrevInstance;
  (void)lpCmdLine;
  (void)nShowCmd;

  // Never closed: Windows frees the mutex when the process ends.
  CreateMutexW(NULL, FALSE, L"Local\\FullControlX");
  BOOL alreadyRunning = GetLastError() == ERROR_ALREADY_EXISTS;

  WCHAR password[PASSWORD_SIZE];
  if (!PasswordLoadOrCreate(password)) {
    return _AppFail(L"Cannot read or create the password file:\n"
                    L"%LOCALAPPDATA%\\FullControlX\\password.txt\n\n"
                    L"The password can have only letters, digits and - . _ ~ "
                    L"(128 at most). Delete the file to get a new one.");
  }
  ServerSetPassword(password);

  if (alreadyRunning) {
    ServerOpenBrowser();
    return 0;
  }

  HWND hWnd = MainWindowCreate(hInstance);
  if (hWnd == NULL) {
    return _AppFail(L"Cannot create the window of the tray icon.");
  }
  if (!ServerStart(hWnd, MAIN_WINDOW_SERVER_EXITED_MSG)) {
    // Before DestroyWindow(): that posts WM_QUIT, which closes message boxes.
    int failed =
        _AppFail(L"Cannot start FullControlX-web.exe.\n\n"
                 L"It must be in the same folder as FullControlX.exe.");
    DestroyWindow(hWnd);
    return failed;
  }

  int exitCode = MainWindowRun();
  ServerStop();

  // At logoff Windows stops the server too: that is not an error.
  if (exitCode != 0 && GetSystemMetrics(SM_SHUTTINGDOWN) == 0) {
    return _AppFail(L"The FullControlX server stopped.\n\n"
                    L"Another program may be using its port, 4043.");
  }
  return exitCode;
}
