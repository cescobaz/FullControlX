# Tools page: buttons for Space, Esc and Delete

## Problem

The Tools page (`FullControlX-web/ui/src/pages/Tools.tsx`) has media,
brightness, volume and arrow buttons, but not the plain keys people reach for
most when watching something on the computer:

- **Space**: pause/resume in most media players (VLC, mpv, YouTube, Netflix).
- **Esc**: leave full screen, close a menu or dialog.
- **Delete** (Italian keyboards: "Canc"): delete the selected file or item.

Today they can only be sent from the Keyboard page, which opens the phone
keyboard.

## Idea

Add a row to `rows` in `Tools.tsx` with these keys, sent through
`keyboard_type_symbol` like the other buttons. The row hides the buttons
the server does not list in `capabilities.keyboard.symbols` (`hasSymbol`).

Symbol names differ between platforms, so a button needs to try more than
one name:

| Key | Linux (`linux/fcx_keyboard_map.c`) | macOS (`mac/fcx_keyboard_symbols_map.c`) |
| --- | --- | --- |
| Space | `space` | `space` |
| Esc | `esc` | `escape` |
| Delete (forward) | `delete` | `forwarddelete` (`delete` is Backspace there) |

Options:
- give `Button` a list of names and send the first one `hasSymbol` accepts
  (as `backspaceSymbol` does in `pages/Keyboard.tsx`), or
- make the server accept the same names on every platform (aliases such as
  `escape` → `esc`), which also helps other clients.

Also:
- Pick icons in `Icon.tsx` (Remix Icon has `space`, `delete-back-2`,
  `close`/`logout-box`), or show short text labels (Space, Esc, Del) if no
  icon reads clearly.
- Space is the most used key here: think about a wider button.
- Windows uses the macOS names (`space`, `escape`, `forwarddelete`; `delete` is
  Backspace), see `windows/fcx_keyboard.c`.
