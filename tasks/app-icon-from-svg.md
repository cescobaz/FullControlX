# Build the app icon from the vector

## Problem

The app icon exists only as PNG: the biggest is `assets/app-icon.png`
(1024x1024, a copy of the one in `xcode/`). The project file that made it was
not found. The Windows app still uses `windows/FullControlX/ico101.ico`, which
has only 16 and 32 pixel images, and the web page has no icon.

## Where the vector is

The clean outline of the hand is `FullControlHandPath.svg`, in the old
FullControl project, outside this repository.

It is one closed path, view box 675.7 x 579.1, with a thin black stroke and no
fill. In the same folder, for reference:

- `FullControlHand.xcf`: GIMP, 1024x1024, flat grey hand on a dark square. The
  closest to the current icon.
- `FullControlHand.ai`: the hand in Illustrator.
- `FullControl 2 ICON_iOS7_1024.psd`: the old iOS icon.

## Idea

1. Create `assets/app-icon.svg` with the hand path: fill, no stroke. Match the
   current icon, measured on `assets/app-icon.png`:

   | Part | Value |
   | --- | --- |
   | Canvas | 1024 x 1024, transparent |
   | Dark box | 824 x 824 at (100, 100), `#1B1B1B`, round corners, soft shadow below |
   | Hand | about 710 x 608 at (156, 207), so the path scaled by 1.05, `#D7AB3A` |

2. Export the other files from it with a small script, so that they can be
   made again (`rsvg-convert` for the PNGs, `magick` for the `.ico`):
   - `assets/app-icon.png`, 1024x1024;
   - the Windows `.ico`, with 16, 24, 32, 48, 64 and 256 pixel images, in place
     of `ico101.ico` (named in `windows/FullControlX/Resorces.rc`);
   - the PNGs in `xcode/FullControlX/Assets.xcassets/AppIcon.appiconset/`;
   - an icon for the web page.
3. Commit the exported files, so that a build does not need these tools.

## To check

- Put the new 1024 PNG over the current one: hand and box must line up.
- At 16 and 32 pixels the hand must still be readable. The margin and the
  shadow are macOS style: on Windows and in the browser, a version without them
  may look better.
- The tray icon and the window icon on Windows, at 100% and 200% scaling.
