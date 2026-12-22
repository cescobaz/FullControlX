/**
 * @file
 * @brief Move the pointer, click and scroll.
 *
 * One implementation per platform: linux/fcx_mouse.c, mac/fcx_mouse.c and
 * windows/fcx_mouse.c. Not thread-safe.
 */

#pragma once

/** @brief A mouse device. Opaque: each platform has its own struct. */
typedef void fcx_mouse_t;

/** @brief A position on the screen, in pixels. */
typedef struct {
  int x; /**< Distance from the left edge. */
  int y; /**< Distance from the top edge. */
} fcx_mouse_location_t;

/**
 * @brief Create the mouse device.
 *
 * @return The device, to free with fcx_mouse_free(), or NULL on failure. On
 *         Linux it is also returned while /dev/uinput cannot be opened: the
 *         commands fail and try again on each call.
 */
fcx_mouse_t *fcx_mouse_create();

/**
 * @brief Free a mouse device.
 *
 * @param mouse The device from fcx_mouse_create(). Not usable afterwards.
 */
void fcx_mouse_free(fcx_mouse_t *mouse);

/**
 * @brief Get the position of the mouse pointer.
 *
 * @param mouse The mouse device.
 * @return The position in pixels. Always (0, 0) on Linux, which cannot tell.
 */
fcx_mouse_location_t fcx_mouse_location(fcx_mouse_t *mouse);

/**
 * @brief Move the pointer relative to where it is.
 *
 * @param mouse The mouse device.
 * @param x Horizontal distance, positive to the right.
 * @param y Vertical distance, positive downwards.
 * @return 0 on success, non-zero on failure.
 */
int fcx_mouse_move(fcx_mouse_t *mouse, int x, int y);

/**
 * @brief Press the left button and hold it.
 *
 * @param mouse The mouse device.
 * @return 0 on success, non-zero on failure.
 */
int fcx_mouse_left_down(fcx_mouse_t *mouse);

/**
 * @brief Release the left button.
 *
 * @param mouse The mouse device.
 * @return 0 on success, non-zero on failure.
 */
int fcx_mouse_left_up(fcx_mouse_t *mouse);

/**
 * @brief Press and release the left button.
 *
 * @param mouse The mouse device.
 * @return 0 on success, non-zero on failure.
 */
int fcx_mouse_left_click(fcx_mouse_t *mouse);

/**
 * @brief Press the right button and hold it.
 *
 * @param mouse The mouse device.
 * @return 0 on success, non-zero on failure.
 */
int fcx_mouse_right_down(fcx_mouse_t *mouse);

/**
 * @brief Release the right button.
 *
 * @param mouse The mouse device.
 * @return 0 on success, non-zero on failure.
 */
int fcx_mouse_right_up(fcx_mouse_t *mouse);

/**
 * @brief Press and release the right button.
 *
 * @param mouse The mouse device.
 * @return 0 on success, non-zero on failure.
 */
int fcx_mouse_right_click(fcx_mouse_t *mouse);

/**
 * @brief Click the left button twice.
 *
 * @param mouse The mouse device.
 * @return 0 on success, non-zero on failure.
 */
int fcx_mouse_double_click(fcx_mouse_t *mouse);

/**
 * @brief Scroll by one wheel step.
 *
 * Only the axis with the larger distance scrolls, always by one step: the
 * distances do not set how far. Does nothing when both distances are 0. On
 * Linux, events that come too close together are dropped and return 0.
 *
 * @param mouse The mouse device.
 * @param x Horizontal distance. Positive scrolls right on macOS and Windows,
 *          left on Linux.
 * @param y Vertical distance. Positive scrolls down on macOS and Windows, up
 *          on Linux.
 * @return 0 on success, non-zero on failure.
 */
int fcx_mouse_scroll_wheel(fcx_mouse_t *mouse, int x, int y);

/**
 * @brief Move the pointer during a drag.
 *
 * Does not press the button: call fcx_mouse_left_down() before and
 * fcx_mouse_left_up() after.
 *
 * @param mouse The mouse device.
 * @param x Horizontal distance, positive to the right.
 * @param y Vertical distance, positive downwards.
 * @return 0 on success, non-zero on failure.
 */
int fcx_mouse_drag(fcx_mouse_t *mouse, int x, int y);
