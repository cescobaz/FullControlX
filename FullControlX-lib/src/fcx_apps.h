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

#include <json-c/json.h>
#include <stdbool.h>
#include <stdint.h>

typedef struct {
  uint32_t pid;
  bool focus;
  char *localized_name;
} fcx_ui_app_t;

struct json_object *fcx_ui_apps();

struct json_object *fcx_apps_observe(void (*callback)(struct json_object *apps,
                                                      void *data),
                                     void *data);
