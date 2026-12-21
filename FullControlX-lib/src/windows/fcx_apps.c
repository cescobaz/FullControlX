// FUTURE FEATURE — not built.
//
// ui_apps / apps_observe (list the running GUI apps, and push updates when
// they change) are disabled on every platform for now. This file is excluded
// from build.zig and Devices.zig answers both commands with
// "command not implemented". The code is kept for when the feature returns.
//
// It uses json-c, which FullControlX-lib does not depend on. Before enabling
// it: return fcx_ui_app_t values instead of json_object, add them to
// Response.zig, build the JSON in FullControlX-lib-json, and add the file
// back to build.zig.

#include "../fcx_apps.h"


struct json_object *fcx_ui_apps() {
  return NULL;
}

struct json_object *fcx_apps_observe(void (*callback)(struct json_object *apps,
                                                      void *data),
                                     void *data) {
  return NULL;
}
