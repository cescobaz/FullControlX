/**
 * @file
 * @brief The mouse on Windows, with SendInput().
 *
 * Windows needs no device setup: SendInput() injects into the current desktop.
 */

#include "../fcx_mouse.h"
#include <string.h>
#include <windows.h>

/**
 * @brief What every fcx_mouse_t points at.
 *
 * The handle only exists to satisfy the shared API. It is not NULL, so
 * Devices.zig can tell that creation succeeded.
 */
static int _fcx_mouse_placeholder;

/**
 * @brief Wheel amount per scroll event.
 *
 * WHEEL_DELTA (120) is one full notch (about 3 lines); trackpad gestures send
 * many small events, so a quarter notch keeps scrolling smooth.
 */
#define FCX_WHEEL_STEP (WHEEL_DELTA / 4)

fcx_mouse_t *fcx_mouse_create() { return &_fcx_mouse_placeholder; }

void fcx_mouse_free(fcx_mouse_t *mouse) { (void)mouse; }

/**
 * @brief Send mouse inputs to the current desktop.
 *
 * @param inputs The inputs to send.
 * @param count The number of inputs.
 * @return 0 when all were inserted, 1 otherwise. (SendInput() returns how many
 *         it inserted, so anything short of `count` is a failure.)
 */
static int _fcx_mouse_send_inputs(INPUT *inputs, UINT count) {
  return SendInput(count, inputs, sizeof(INPUT)) == count ? 0 : 1;
}

/**
 * @brief Send one mouse input that has only flags, such as a button press.
 *
 * @param flags The MOUSEEVENTF_* flags.
 * @return 0 on success, 1 on failure.
 */
static int _fcx_mouse_send_flags(DWORD flags) {
  INPUT input;
  memset(&input, 0, sizeof(input));
  input.type = INPUT_MOUSE;
  input.mi.dwFlags = flags;
  return _fcx_mouse_send_inputs(&input, 1);
}

/**
 * @brief Send a press and a release together.
 *
 * @param down The MOUSEEVENTF_* flag of the press.
 * @param up The MOUSEEVENTF_* flag of the release.
 * @return 0 on success, 1 on failure.
 */
static int _fcx_mouse_send_click(DWORD down, DWORD up) {
  INPUT inputs[2];
  memset(inputs, 0, sizeof(inputs));
  inputs[0].type = INPUT_MOUSE;
  inputs[0].mi.dwFlags = down;
  inputs[1].type = INPUT_MOUSE;
  inputs[1].mi.dwFlags = up;
  return _fcx_mouse_send_inputs(inputs, 2);
}

fcx_mouse_location_t fcx_mouse_location(fcx_mouse_t *mouse) {
  (void)mouse;
  fcx_mouse_location_t location = {0, 0};
  POINT p;
  if (GetCursorPos(&p)) {
    location.x = p.x;
    location.y = p.y;
  }
  return location;
}

int fcx_mouse_move(fcx_mouse_t *mouse, int x, int y) {
  (void)mouse;
  INPUT input;
  memset(&input, 0, sizeof(input));
  input.type = INPUT_MOUSE;
  input.mi.dx = x;
  input.mi.dy = y;
  input.mi.dwFlags = MOUSEEVENTF_MOVE;
  input.mi.dwExtraInfo = GetMessageExtraInfo();
  return _fcx_mouse_send_inputs(&input, 1);
}

int fcx_mouse_left_down(fcx_mouse_t *mouse) {
  (void)mouse;
  return _fcx_mouse_send_flags(MOUSEEVENTF_LEFTDOWN);
}

int fcx_mouse_left_up(fcx_mouse_t *mouse) {
  (void)mouse;
  return _fcx_mouse_send_flags(MOUSEEVENTF_LEFTUP);
}

int fcx_mouse_left_click(fcx_mouse_t *mouse) {
  (void)mouse;
  return _fcx_mouse_send_click(MOUSEEVENTF_LEFTDOWN, MOUSEEVENTF_LEFTUP);
}

int fcx_mouse_right_down(fcx_mouse_t *mouse) {
  (void)mouse;
  return _fcx_mouse_send_flags(MOUSEEVENTF_RIGHTDOWN);
}

int fcx_mouse_right_up(fcx_mouse_t *mouse) {
  (void)mouse;
  return _fcx_mouse_send_flags(MOUSEEVENTF_RIGHTUP);
}

int fcx_mouse_right_click(fcx_mouse_t *mouse) {
  (void)mouse;
  return _fcx_mouse_send_click(MOUSEEVENTF_RIGHTDOWN, MOUSEEVENTF_RIGHTUP);
}

int fcx_mouse_double_click(fcx_mouse_t *mouse) {
  if (fcx_mouse_left_click(mouse) != 0) {
    return 1;
  }
  return fcx_mouse_left_click(mouse);
}

int fcx_mouse_scroll_wheel(fcx_mouse_t *mouse, int x, int y) {
  (void)mouse;
  if (x == 0 && y == 0) {
    return 0;
  }
  INPUT input;
  memset(&input, 0, sizeof(input));
  input.type = INPUT_MOUSE;
  if (abs(x) > abs(y)) {
    input.mi.dwFlags = MOUSEEVENTF_HWHEEL;
    input.mi.mouseData = (DWORD)(x > 0 ? FCX_WHEEL_STEP : -FCX_WHEEL_STEP);
  } else {
    input.mi.dwFlags = MOUSEEVENTF_WHEEL;
    input.mi.mouseData = (DWORD)(y > 0 ? -FCX_WHEEL_STEP : FCX_WHEEL_STEP);
  }
  input.mi.dwExtraInfo = GetMessageExtraInfo();
  return _fcx_mouse_send_inputs(&input, 1);
}

int fcx_mouse_drag(fcx_mouse_t *mouse, int x, int y) {
  return fcx_mouse_move(mouse, x, y);
}
