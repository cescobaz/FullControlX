/**
 * @file
 * @brief Running GUI apps on Windows: stubs that return NULL.
 *
 * FUTURE FEATURE, not built. ui_apps and apps_observe are disabled on every
 * platform for now: this file is excluded from build.zig, and Devices.zig
 * answers both commands with "command not implemented". The code is kept for
 * when the feature returns. See fcx_apps.h.
 */

#include "../fcx_apps.h"


struct json_object *fcx_ui_apps() {
  return NULL;
}

struct json_object *fcx_apps_observe(void (*callback)(struct json_object *apps,
                                                      void *data),
                                     void *data) {
  return NULL;
}
