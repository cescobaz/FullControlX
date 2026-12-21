# FullControlX-lib-json

FullControlX-lib's `Request` and `Response` to and from JSON. It is a Zig
library (the `FullControlX-lib-json` module) with no I/O: it works on bytes
and `std.json` values. `../FullControlX-web` uses it for its WebSocket and
`/info`.

* `request.decode`: one JSON text to a `Request`. A request that has a
  usable id but is rejected (unknown command, bad params) gives the failure
  `Response` that answers it instead. Text that is not JSON, or has no
  usable id, gives `.invalid` with the reason.
* `request.fromJson`, `request.idOf`, `request.errorMessage`: the same steps
  on a `std.json.Value`, for callers that parse the JSON themselves.
* `response.stringifyAlloc`: a `Response` to JSON. `response.Json` wraps a
  `Response` for your own `std.json.Stringify`.
* `response.stringifyInvalidAlloc`: the reply to an `.invalid` request, an
  error with a null id.

```zig
const fcx_json = @import("FullControlX-lib-json");

const json = switch (try fcx_json.request.decode(arena, bytes)) {
    .request => |request| try fcx_json.response.stringifyAlloc(arena, try devices.handle(arena, request)),
    .failure => |failure| try fcx_json.response.stringifyAlloc(arena, failure),
    .invalid => |reason| try fcx_json.response.stringifyInvalidAlloc(arena, reason),
};
// ... send json
```

One JSON text holds one request or one response. Splitting a stream into
messages is the transport's job (a WebSocket message, an HTTP body...).

## Wire format

### Request

A JSON array:

```
[ <id>, "command", <arg_1>, <arg_2>, ... ]
```

* `<id>` is a non-negative integer (32-bit). The response carries the same id.
* `"command"` and its arguments are FullControlX-lib's commands and params
  (see `../FullControlX-lib/README.md`), in the params struct's field order.
  The number and types of the arguments are checked.

Rejected requests:

| Problem | `fromJson` error | Message |
|---|---|---|
| not an array, fewer than 2 items, bad id, command not a string | `InvalidRequest` | `"invalid request"` |
| unknown command | `UnknownCommand` | `"unknown command"` |
| wrong number or type of arguments | `InvalidParams` | `"invalid params"` |

A rejected request gets an error response with its id. When no id can be
read, the response's `id` is `null` (as in JSON-RPC):

| Problem | `decode` result | Message |
|---|---|---|
| not JSON | `.invalid = .invalid_json` | `"invalid JSON"` |
| JSON, but no array with a valid id first | `.invalid = .invalid_request` | `"invalid request"` |

### Response

A JSON object:

```
{"id": <id>, "error": null, "payload": null}
```

* `id` is the request's id, or `null` when the request had none that could
  be read (see below).
* `error` is `null` on success, or the message.
* `payload` is `null`, or the command's data, for example `system_info`:
  `{"os_version": ..., "username": ..., "full_user_name": ...,
  "home_directory": ..., "hostname": ...}`.

## Build

Depends on `../FullControlX-lib` (for the `Request` and `Response` types).

```sh
zig build test
```

A package that uses both this and FullControlX-lib must pass both the same
options (`.optimize`, and `.target` only if it passes one). Then Zig builds
one FullControlX-lib, and the `Request` type is the same in both.
