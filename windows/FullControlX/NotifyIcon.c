/**
 * @file
 * @brief The tray icon and its menu, with Shell_NotifyIcon().
 */

#include "NotifyIcon.h"
#include "FullControlX.h"
#include "resource.h"
#include <commctrl.h>
#include <shellapi.h>
#include <strsafe.h>
#include <windowsx.h>

/** @brief The message the tray icon sends to its window. */
#define NOTIFY_ICON_MSG (WM_APP + 0x100)

/** @brief The id of the tray icon in its window. */
#define NOTIFY_ICON_ID 42

/** @brief The message Explorer broadcasts when it (re)creates the taskbar. */
static UINT _NotifyIconTaskbarCreatedMsg = 0;

void NotifyIconCreate(_In_ HWND hWnd) {
  _NotifyIconTaskbarCreatedMsg = RegisterWindowMessageW(L"TaskbarCreated");

  NOTIFYICONDATAW nid = {0};
  nid.cbSize = sizeof(nid);
  nid.hWnd = hWnd;
  nid.uID = NOTIFY_ICON_ID;
  nid.uFlags = NIF_ICON | NIF_TIP | NIF_MESSAGE | NIF_SHOWTIP;
  nid.uCallbackMessage = NOTIFY_ICON_MSG;
  StringCchCopyW(nid.szTip, ARRAYSIZE(nid.szTip), APP_NAME);
  LoadIconMetric(GetModuleHandleW(NULL), MAKEINTRESOURCEW(IDI_ICON1), LIM_SMALL,
                 &nid.hIcon);

  // When Explorer is not ready this fails, and "TaskbarCreated" comes later.
  Shell_NotifyIconW(NIM_ADD, &nid);
  nid.uVersion = NOTIFYICON_VERSION_4;
  Shell_NotifyIconW(NIM_SETVERSION, &nid);

  // The tray keeps its own copy.
  if (nid.hIcon != NULL) {
    DestroyIcon(nid.hIcon);
  }
}

void NotifyIconRemove(_In_ HWND hWnd) {
  NOTIFYICONDATAW nid = {0};
  nid.cbSize = sizeof(nid);
  nid.hWnd = hWnd;
  nid.uID = NOTIFY_ICON_ID;
  Shell_NotifyIconW(NIM_DELETE, &nid);
}

/**
 * @brief Open the menu and wait for a choice.
 *
 * @param hWnd The window of the tray icon.
 * @param x Where to open it, in screen coordinates.
 * @param y Where to open it, in screen coordinates.
 * @return The choice, or NOTIFY_ICON_HANDLED when the menu was dismissed.
 */
static NotifyIconResult _NotifyIconShowMenu(HWND hWnd, int x, int y) {
  HMENU menu = CreatePopupMenu();
  AppendMenuW(menu, MF_STRING, NOTIFY_ICON_OPEN, L"Open FullControlX");
  AppendMenuW(menu, MF_SEPARATOR, 0, NULL);
  AppendMenuW(menu, MF_STRING, NOTIFY_ICON_QUIT, L"Quit");
  SetMenuDefaultItem(menu, NOTIFY_ICON_OPEN, FALSE);

  // Without these two calls the menu stays open when the user clicks elsewhere
  // (see the remarks of TrackPopupMenu).
  SetForegroundWindow(hWnd);
  int choice = TrackPopupMenu(
      menu, TPM_BOTTOMALIGN | TPM_RIGHTBUTTON | TPM_NONOTIFY | TPM_RETURNCMD, x,
      y, 0, hWnd, NULL);
  PostMessageW(hWnd, WM_NULL, 0, 0);

  DestroyMenu(menu);
  return choice == 0 ? NOTIFY_ICON_HANDLED : (NotifyIconResult)choice;
}

NotifyIconResult NotifyIconHandleMsg(_In_ HWND hWnd, _In_ UINT message,
                                     _In_ WPARAM wParam, _In_ LPARAM lParam) {
  // 0 until the icon exists, and WM_NULL is 0 too.
  if (_NotifyIconTaskbarCreatedMsg != 0 &&
      message == _NotifyIconTaskbarCreatedMsg) {
    NotifyIconCreate(hWnd);
    return NOTIFY_ICON_HANDLED;
  }
  if (message != NOTIFY_ICON_MSG) {
    return NOTIFY_ICON_NOT_HANDLED;
  }
  switch (LOWORD(lParam)) {
  case NIN_SELECT:
  case NIN_KEYSELECT:
  case WM_CONTEXTMENU:
    return _NotifyIconShowMenu(hWnd, GET_X_LPARAM(wParam),
                               GET_Y_LPARAM(wParam));
  default:
    return NOTIFY_ICON_HANDLED;
  }
}
