# Files: browse, download and upload

## Problem

The phone can drive the computer but cannot move a file to or from it: a photo
to the PC, or a document to the phone, needs another app. Add:

- **List** the files of any directory, starting from the user's home.
- **Download** a file from the computer.
- **Upload** files into the directory shown.

## Idea: library

New commands in `FullControlX-lib/src/Request.zig`. Zig's standard library
covers files on every platform, so this can be a Zig module (`src/Files.zig`)
with no C code.

| Command | Params | Answer |
| --- | --- | --- |
| `fs_list` | path; empty means home | the absolute path, its parent (null at the root), and the entries: name, kind (file, directory, other), size, modified time |
| `fs_download` | path | the open file, its name and size |
| `fs_upload` | directory, name, source of the bytes | the path written |

- `fs_list` is plain data, so it also gets a JSON form in
  `FullControlX-lib-json`, like the other commands.
- The other two carry file bytes, which do not belong in JSON: they are for
  callers in Zig only, and the JSON decoder rejects them. The bytes must be
  streamed, never loaded whole in memory.
- Home is what `fcx_system_info` already returns in `home_directory`.
- Errors must say what went wrong (not found, permission denied, already
  exists, disk full), not only "failed".
- List the commands in `capabilities.commands`, so the page can hide what an
  older server does not have. This has to work without a mouse or keyboard.

**Not under the device lock.** `App.run` runs one command at a time: a big
transfer, or a slow network disk, would freeze the trackpad for everybody. File
commands do not touch the devices, so they must run outside `App.mutex`.

## Idea: web server

Probably plain HTTP endpoints, not the WebSocket: the browser then handles the
download by itself, the bytes are streamed, and the trackpad messages do not
wait behind a file. Under the password like the other routes (`main.zig`):

| Endpoint | Does |
| --- | --- |
| `GET /<password>/files?path=...` | `fs_list`, as JSON; no path means home |
| `GET /<password>/files/download?path=...` | the file's bytes |
| `PUT /<password>/files/upload?dir=...&name=...` | writes the request body to a new file |

- Paths are in the query, percent-encoded: decode them. Today the server drops
  the query.
- One file per `PUT`, with the raw bytes as the body: no multipart parser. The
  page sends one request per selected file.
- Download headers: `Content-Length`, `Content-Disposition: attachment` with
  the name encoded (it can hold quotes, new lines, non ASCII letters),
  `application/octet-stream`, `X-Content-Type-Options: nosniff` and
  `Cache-Control: no-store`. An HTML file opened in the page's origin could
  drive the computer.
- Use real statuses: 400, 403, 404, 409 (already exists), 507 (disk full).
- Add the routes to the proxy in `ui/vite.config.ts`, and to both READMEs.

## Idea: page

A new Files page: the current path, a row to go up, directories first, tap a
directory to open it, tap a file to download it, and an upload button
(`<input type="file" multiple>`) with progress. `fetch` does not report upload
progress everywhere: `XMLHttpRequest` does.

## Safety

- Any directory means any file the server's user can read, SSH keys included.
  Who has the password can already type commands, but this is silent and
  faster, and over plain HTTP the files travel in clear. Say it in the README.
- An upload never overwrites: if the name exists, answer 409.
- The upload name must be one plain name: refuse separators, `..`, empty names,
  and on Windows also `:` and reserved names such as `CON`.
- Write to a temporary file in the same directory and give it the final name at
  the end, without replacing. Delete it if the connection drops.
- Download regular files only: opening a named pipe would block forever.

## To decide

- On by default, or only with a flag (`--files`)?
- Show hidden files? Suggested: hidden, with a switch in the page.

Not in the first version: delete, rename, new directory, download of a whole
directory, resuming a transfer (`Range`).

## To check

- A file bigger than the RAM, both ways, while using the trackpad from another
  phone.
- Names with spaces, accents, `#`, `%` and quotes; on Linux, names that are not
  valid UTF-8, which JSON cannot carry.
- An entry that cannot be read (broken link, no permission) must not make the
  whole list fail.
- Download and upload from Safari on iPhone, also when the page was added to
  the home screen.
- macOS asks permission for Desktop, Documents and Downloads: see what happens
  when the prompt is on the computer and the user is on the sofa.
- Windows: drives (`C:\`, `D:\`) have no common parent, so going up from `C:\`
  needs a list of drives.
