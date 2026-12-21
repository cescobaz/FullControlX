// C headers the Zig sources use, translated once by build.zig into the "c"
// module (Zig 0.17 removed @cImport). Import it with: const c = @import("c");
#include <locale.h>
#include <unistd.h>

#include "fcx_app.h"
#include "fcx_keyboard.h"
#include "fcx_mouse.h"
#include "fcx_system.h"

#ifdef __linux__
#include "linux/fcx_xkb_table.h"
#include <linux/input-event-codes.h>
#include <xkbcommon/xkbcommon.h>
#endif
