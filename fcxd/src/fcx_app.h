#include "fcx_keyboard.h"
#include "fcx_mouse.h"
#include <stddef.h>
#include <stdint.h>

// App state shared by the entry points (main.zig on Linux, mac/main.m on
// macOS): IO fds, the read buffer and the input devices. Request parsing and
// handling live in the Zig Runner, not here.
typedef struct {
  int input;
  int output;
  char *buffer;
  size_t buffer_size;
  fcx_keyboard_t *keyboard;
  fcx_mouse_t *mouse;
} fcx_app_t;

fcx_app_t *fcx_app_init(int argc, char *argv[]);
void fcx_app_free(fcx_app_t *app);
