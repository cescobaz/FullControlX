/**
 * @file
 * @brief Opens the HID system connection, see fcx_io_hid.h.
 */

#include "fcx_io_hid.h"
#include <IOKit/hidsystem/IOHIDShared.h>

/** @brief The shared connection, 0 until it is opened. */
static io_connect_t _fcx_io_hid_connect = 0;

io_connect_t fcx_io_hid_connect() {
  mach_port_t masterPort, service, iter;
  kern_return_t kr;

  if (!_fcx_io_hid_connect) {
    kr = IOMasterPort(bootstrap_port, &masterPort);

    kr = IOServiceGetMatchingServices(
        masterPort, IOServiceMatching(kIOHIDSystemClass), &iter);

    service = IOIteratorNext(iter);

    kr = IOServiceOpen(service, mach_task_self(), kIOHIDParamConnectType,
                       &_fcx_io_hid_connect);

    IOObjectRelease(service);
    IOObjectRelease(iter);
  }

  return _fcx_io_hid_connect;
}
