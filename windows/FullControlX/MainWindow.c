/**
 * @file
 * @brief The hidden window and its message loop.
 */

#include "MainWindow.h"
#include "FullControlX.h"
#include "NotifyIcon.h"
#include "Server.h"

/** @brief The exit code of the app, returned by MainWindowRun(). */
static int _MainWindowExitCode = 0;

/**
 * @brief Handle the messages of the window, tray icon included.
 *
 * @param hWnd The window.
 * @param message The message (WM_*).
 * @param wParam Depends on the message.
 * @param lParam Depends on the message.
 * @return The result of the message, 0 when handled here.
 */
static LRESULT CALLBACK _MainWindowProc(_In_ HWND hWnd, _In_ UINT message,
                                        _In_ WPARAM wParam,
                                        _In_ LPARAM lParam) {
  switch (message) {
  case WM_CREATE:
    NotifyIconCreate(hWnd);
    return 0;
  case WM_DESTROY:
    NotifyIconRemove(hWnd);
    PostQuitMessage(_MainWindowExitCode);
    return 0;
  case MAIN_WINDOW_SERVER_EXITED_MSG:
    _MainWindowExitCode = 1;
    DestroyWindow(hWnd);
    return 0;
  default:
    break;
  }
  switch (NotifyIconHandleMsg(hWnd, message, wParam, lParam)) {
  case NOTIFY_ICON_NOT_HANDLED:
    return DefWindowProcW(hWnd, message, wParam, lParam);
  case NOTIFY_ICON_OPEN:
    ServerOpenBrowser();
    break;
  case NOTIFY_ICON_QUIT:
    DestroyWindow(hWnd);
    break;
  case NOTIFY_ICON_HANDLED:
    break;
  }
  return 0;
}

HWND MainWindowCreate(_In_ HINSTANCE hInstance) {
  WNDCLASSEXW wcex = {0};
  wcex.cbSize = sizeof(wcex);
  wcex.lpfnWndProc = _MainWindowProc;
  wcex.hInstance = hInstance;
  wcex.lpszClassName = APP_NAME;
  if (!RegisterClassExW(&wcex)) {
    return NULL;
  }
  // Never shown. Not a message-only window (HWND_MESSAGE): those do not get
  // broadcasts, and the tray icon needs "TaskbarCreated".
  return CreateWindowExW(0, APP_NAME, APP_NAME, WS_OVERLAPPED, 0, 0, 0, 0, NULL,
                         NULL, hInstance, NULL);
}

int MainWindowRun(void) {
  MSG msg;
  while (GetMessageW(&msg, NULL, 0, 0) > 0) {
    TranslateMessage(&msg);
    DispatchMessageW(&msg);
  }
  return (int)msg.wParam;
}
