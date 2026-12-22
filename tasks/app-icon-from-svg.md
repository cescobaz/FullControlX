# Build the app icon from the vector

## Where the icon comes from

`assets/FullControlX-icon.xcf` (GIMP) is the project of the icon: a
1024x1024 `#1B1B1B` square, full bleed, with the hand in `#D7AB3A`. It holds
the outline of the hand as a path, "Imported Path", in the coordinates of its
canvas. The macOS icon is this image scaled to 824 pixels, at (100, 100), in
a box with round corners and a shadow.

## Done

- `assets/FullControlX-icon-hand-only.svg`: the hand alone, from that path,
  on a transparent background. For the web UI and the Windows tray icon.
- Web UI: the info page shows the hand beside the name of the app, and the
  hand is the favicon. Vite inlines the SVG from `assets/` into the page.
- macOS: `xcode/icons.sh` makes the PNGs of
  `xcode/FullControlX/Assets.xcassets/AppIcon.appiconset/` from
  `xcode/app-icon.svg`, the icon in Apple's template. It also makes the
  status bar icon, `StatusBarIcon.imageset`: the hand in black, 14 points
  tall, a template image that macOS tints for the menu bar.
- Windows: `windows/FullControlX/icons.sh` makes, from the vectors,
  - `app.ico` (from `app-icon.svg`: the square with round corners, no margin
    nor shadow), the icon of `FullControlX.exe`;
  - `tray.ico`, the hand alone, the icon in the tray.

  Both have 16, 20, 24, 32, 40, 48, 64 and 256 pixel images, stored as PNG.

## Left

- On Windows, check the tray icon and the icon of the exe at 100% and 200%
  scaling, on a dark and a light taskbar: the yellow hand has less contrast on
  a light one.
