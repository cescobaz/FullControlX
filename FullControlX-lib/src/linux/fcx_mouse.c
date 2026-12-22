/**
 * @file
 * @brief The mouse on Linux: a virtual device made with uinput.
 */

#include "../fcx_mouse.h"
#include "../logger.h"
#include <bits/time.h>
#include <errno.h>
#include <fcntl.h>
#include <linux/input-event-codes.h>
#include <linux/uinput.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/param.h>
#include <time.h>
#include <unistd.h>

/** @brief The mouse device on Linux, behind fcx_mouse_t. */
struct fcx_mouse {
  struct uinput_setup usetup;    /**< Name and ids of the uinput device. */
  int fd;                        /**< -1 until /dev/uinput could be opened. */
  int open_errno;                /**< Last open error, to log each one once. */
  struct timespec last_wheel_ts; /**< When the last wheel step was sent, in
                                      CPU time of the process. */
};

/**
 * @brief Create the uinput device unless it already exists.
 *
 * Called again by every command: at boot the service can start before the user
 * logs in at the seat, which is when access to /dev/uinput is given.
 *
 * @param mouse The mouse device.
 * @return 0 when the device is ready, 1 on failure (each error logged once).
 */
static int _fcx_mouse_open(struct fcx_mouse *mouse) {
  if (mouse->fd >= 0)
    return 0;
  int fd = open("/dev/uinput", O_WRONLY | O_NONBLOCK | O_CLOEXEC);
  if (fd < 0)
    goto error;

  /* enable mouse button left and relative events */
  ioctl(fd, UI_SET_EVBIT, EV_KEY);
  ioctl(fd, UI_SET_KEYBIT, BTN_LEFT);
  ioctl(fd, UI_SET_KEYBIT, BTN_RIGHT);

  ioctl(fd, UI_SET_EVBIT, EV_REL);
  ioctl(fd, UI_SET_RELBIT, REL_X);
  ioctl(fd, UI_SET_RELBIT, REL_Y);
  ioctl(fd, UI_SET_RELBIT, REL_HWHEEL);
  ioctl(fd, UI_SET_RELBIT, REL_WHEEL);

  if (ioctl(fd, UI_DEV_SETUP, &mouse->usetup) < 0 ||
      ioctl(fd, UI_DEV_CREATE) < 0)
    goto error;

  if (mouse->open_errno)
    FCX_LOG_INFO("fcx_mouse: /dev/uinput is now available");
  mouse->open_errno = 0;
  mouse->fd = fd;
  return 0;

error:;
  int err = errno;
  if (fd >= 0)
    close(fd);
  if (err != mouse->open_errno)
    FCX_LOG_ERR("fcx_mouse: cannot use /dev/uinput: %s; retry on next use",
                strerror(err));
  mouse->open_errno = err;
  return 1;
}

fcx_mouse_t *fcx_mouse_create() {
  struct fcx_mouse *mouse = calloc(1, sizeof(struct fcx_mouse));
  if (!mouse)
    return NULL;
  mouse->fd = -1;
  mouse->usetup.id.bustype = BUS_USB;
  mouse->usetup.id.vendor = 0x1234;  /* sample vendor */
  mouse->usetup.id.product = 0x5678; /* sample product */
  strcpy(mouse->usetup.name, "FullControlX Mouse");
  _fcx_mouse_open(mouse);
  return mouse;
}

void fcx_mouse_free(fcx_mouse_t *mouse) {
  struct fcx_mouse *m = mouse;
  if (m->fd >= 0) {
    ioctl(m->fd, UI_DEV_DESTROY);
    close(m->fd);
  }
  free(m);
}

/**
 * @brief Write one input event to the uinput device.
 *
 * @param fd The uinput device.
 * @param type The event type (EV_*).
 * @param code The event code (BTN_*, REL_*, SYN_*).
 * @param val The event value.
 * @return The number of bytes written, or -1 on error.
 */
static int _fcx_mouse_emit(int fd, int type, int code, int val) {
  struct input_event ie;
  ie.type = type;
  ie.code = code;
  ie.value = val;
  ie.time.tv_sec = 0;
  ie.time.tv_usec = 0;
  return write(fd, &ie, sizeof(ie));
}

fcx_mouse_location_t fcx_mouse_location(fcx_mouse_t *mouse) {
  fcx_mouse_location_t location = {0, 0};
  return location;
}

int fcx_mouse_move(fcx_mouse_t *m, int x, int y) {
  struct fcx_mouse *mouse = m;
  if (_fcx_mouse_open(mouse) != 0)
    return 1;
  _fcx_mouse_emit(mouse->fd, EV_REL, REL_X, x);
  _fcx_mouse_emit(mouse->fd, EV_REL, REL_Y, y);
  _fcx_mouse_emit(mouse->fd, EV_SYN, SYN_REPORT, 0);
  return 0;
}

int fcx_mouse_left_down(fcx_mouse_t *m) {
  struct fcx_mouse *mouse = m;
  if (_fcx_mouse_open(mouse) != 0)
    return 1;
  _fcx_mouse_emit(mouse->fd, EV_KEY, BTN_LEFT, 1);
  _fcx_mouse_emit(mouse->fd, EV_SYN, SYN_REPORT, 0);
  return 0;
}
int fcx_mouse_left_up(fcx_mouse_t *m) {
  struct fcx_mouse *mouse = m;
  if (_fcx_mouse_open(mouse) != 0)
    return 1;
  _fcx_mouse_emit(mouse->fd, EV_KEY, BTN_LEFT, 0);
  _fcx_mouse_emit(mouse->fd, EV_SYN, SYN_REPORT, 0);
  return 0;
}
int fcx_mouse_left_click(fcx_mouse_t *mouse) {
  if (fcx_mouse_left_down(mouse) != 0)
    return 1;
  return fcx_mouse_left_up(mouse);
}

int fcx_mouse_right_down(fcx_mouse_t *m) {
  struct fcx_mouse *mouse = m;
  if (_fcx_mouse_open(mouse) != 0)
    return 1;
  _fcx_mouse_emit(mouse->fd, EV_KEY, BTN_RIGHT, 1);
  _fcx_mouse_emit(mouse->fd, EV_SYN, SYN_REPORT, 0);
  return 0;
}
int fcx_mouse_right_up(fcx_mouse_t *m) {
  struct fcx_mouse *mouse = m;
  if (_fcx_mouse_open(mouse) != 0)
    return 1;
  _fcx_mouse_emit(mouse->fd, EV_KEY, BTN_RIGHT, 0);
  _fcx_mouse_emit(mouse->fd, EV_SYN, SYN_REPORT, 0);
  return 0;
}
int fcx_mouse_right_click(fcx_mouse_t *mouse) {
  if (fcx_mouse_right_down(mouse) != 0)
    return 1;
  return fcx_mouse_right_up(mouse);
}

int fcx_mouse_double_click(fcx_mouse_t *mouse) {
  if (fcx_mouse_left_click(mouse) != 0)
    return 1;
  return fcx_mouse_left_click(mouse);
}

int fcx_mouse_scroll_wheel(fcx_mouse_t *m, int x, int y) {
  if (x == 0 && y == 0) {
    return 0;
  }
  struct fcx_mouse *mouse = m;
  if (_fcx_mouse_open(mouse) != 0)
    return 1;
  struct timespec ts;
  clock_gettime(CLOCK_PROCESS_CPUTIME_ID, &ts);
  long ndiff = ts.tv_nsec - mouse->last_wheel_ts.tv_nsec;
  int amax = MAX(abs(x), abs(y));
  int limit = MAX(1, MIN(4, amax * 10 / 20));
  FCX_LOG_DEBUG("ndiff %ld amx %d limit %d", ndiff, amax, 400000 / limit);
  if (ndiff < (400000 / limit)) {
    // wait next event
    return 0;
  }
  mouse->last_wheel_ts = ts;
  int event_code;
  int event_val;
  if (abs(x) > abs(y)) {
    event_code = REL_HWHEEL;
    if (x > 0) {
      event_val = -1;
    } else {
      event_val = 1;
    }
  } else {
    event_code = REL_WHEEL;
    if (y > 0) {
      event_val = 1;
    } else {
      event_val = -1;
    }
  }
  _fcx_mouse_emit(mouse->fd, EV_REL, event_code, event_val);
  _fcx_mouse_emit(mouse->fd, EV_SYN, SYN_REPORT, 0);
  return 0;
}

int fcx_mouse_drag(fcx_mouse_t *mouse, int x, int y) {
  return fcx_mouse_move(mouse, x, y);
}
