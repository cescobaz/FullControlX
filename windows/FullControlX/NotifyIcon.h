/**
 * @file
 * @brief The icon in the notification area (tray) and its menu.
 */

#pragma once

#include <windows.h>

/** @brief What NotifyIconHandleMsg() did with a message. */
typedef enum {
  NOTIFY_ICON_NOT_HANDLED, /**< The message is not for the tray icon. */
  NOTIFY_ICON_HANDLED,     /**< Handled, nothing else to do. */
  NOTIFY_ICON_OPEN,        /**< The user chose to open the web app. */
  NOTIFY_ICON_QUIT,        /**< The user chose to quit. */
} NotifyIconResult;

/**
 * @brief Add the tray icon.
 *
 * @param hWnd The window that receives the messages of the icon.
 */
void NotifyIconCreate(_In_ HWND hWnd);

/**
 * @brief Remove the tray icon.
 *
 * @param hWnd The window given to NotifyIconCreate().
 */
void NotifyIconRemove(_In_ HWND hWnd);

/**
 * @brief Handle a message of the tray icon: a click opens its menu.
 *
 * It also adds the icon again when Explorer restarts.
 *
 * @param hWnd The window given to NotifyIconCreate().
 * @param message The message.
 * @param wParam Depends on the message.
 * @param lParam Depends on the message.
 * @return What was done, or what the user chose in the menu.
 */
NotifyIconResult NotifyIconHandleMsg(_In_ HWND hWnd, _In_ UINT message,
                                     _In_ WPARAM wParam, _In_ LPARAM lParam);
