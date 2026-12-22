/**
 * @file
 * @brief The HID system connection the mouse and keyboard events go through.
 */

#include <IOKit/IOKitLib.h>

/**
 * @brief Get the connection to the HID system, opened on the first call.
 *
 * Code by George Warner:
 * http://lists.apple.com/archives/usb/2002/Sep/msg00112.html
 * https://web.archive.org/web/20090410024409/http://lists.apple.com/archives/usb/2002/Sep/msg00112.html
 *
 * @return The connection, shared by all callers: do not close it.
 */
io_connect_t fcx_io_hid_connect();
