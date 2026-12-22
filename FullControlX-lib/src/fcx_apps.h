/**
 * @file
 * @brief List the running GUI apps, and get a call when they change.
 *
 * FUTURE FEATURE, not built. ui_apps and apps_observe are disabled on every
 * platform for now: this file is excluded from build.zig, and Devices.zig
 * answers both commands with "command not implemented". The code is kept for
 * when the feature returns.
 *
 * It uses json-c, which FullControlX-lib does not depend on. Before enabling
 * it: return fcx_ui_app_t values instead of json_object, add them to
 * Response.zig, build the JSON in FullControlX-lib-json, and add the file back
 * to build.zig.
 */

#include <json-c/json.h>
#include <stdbool.h>
#include <stdint.h>

/** @brief A running GUI app. */
typedef struct {
  uint32_t pid;         /**< Process id. */
  bool focus;           /**< Whether it is the active app. */
  char *localized_name; /**< Name shown to the user, in their language. */
} fcx_ui_app_t;

/**
 * @brief List the running GUI apps.
 *
 * @return A JSON array with the pid, focus and localized_name of each app,
 *         owned by the caller. NULL on Linux and Windows (not implemented).
 */
struct json_object *fcx_ui_apps();

/**
 * @brief Get a call each time an app starts, quits or gets the focus.
 *
 * @param callback Called with the new list, as from fcx_ui_apps(), and `data`.
 * @param data Passed to `callback` as is.
 * @return The subscription, owned by the caller: freeing it stops the calls.
 *         NULL on Linux and Windows (not implemented).
 */
struct json_object *fcx_apps_observe(void (*callback)(struct json_object *apps,
                                                      void *data),
                                     void *data);
