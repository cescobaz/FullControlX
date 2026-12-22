/**
 * @file
 * @brief The icon in the notification area (tray) and its menu.
 */

#include <tchar.h>
#include <windows.h>

/**
 * @brief Add the tray icon.
 *
 * @param hInstance The instance the icon image is loaded from.
 * @param hWnd The window that receives the messages of the icon.
 */
void NotifyIconCreate(_In_ HINSTANCE hInstance, _In_ HWND hWnd);

/**
 * @brief Remove the tray icon.
 *
 * @param hWnd The window given to NotifyIconCreate().
 */
void NotifyIconRemove(_In_ HWND hWnd);

/**
 * @brief Handle a message of the tray icon: a click opens its menu.
 *
 * @param hWnd The window given to NotifyIconCreate().
 * @param message The message.
 * @param wParam Depends on the message.
 * @param lParam Depends on the message.
 * @return TRUE when the message was for the tray icon, FALSE otherwise.
 */
boolean NotifyIconHandleMsg(_In_ HWND   hWnd,
    _In_ UINT   message,
    _In_ WPARAM wParam,
    _In_ LPARAM lParam);