#!/bin/sh
# Make the PNGs of the macOS app icon from app-icon.svg, and of the status bar
# icon from the hand alone, with rsvg-convert. The PNGs are committed: the
# build does not run this.
set -eu

here=$(cd "$(dirname "$0")" && pwd)
assets="$here/FullControlX/Assets.xcassets"
set="$assets/AppIcon.appiconset"
hand="$here/../assets/FullControlX-icon-hand-only.svg"

# The names that Contents.json lists, for each point size at 1x and 2x.
for s in 16 32 128 256 512; do
  rsvg-convert -w "$s" -h "$s" "$here/app-icon.svg" \
    -o "$set/FullControlX_${s}x$s.png"
  rsvg-convert -w $((s * 2)) -h $((s * 2)) "$here/app-icon.svg" \
    -o "$set/FullControlX_${s}x$s@2x@2x.png"
done

# The status bar icon: a template image, the hand in black on transparent,
# 14 points tall. macOS draws only its alpha, in the color of the menu bar.
status="$assets/StatusBarIcon.imageset"
black=$(mktemp)
trap 'rm -f "$black"' EXIT
sed 's/fill="#D7AB3A"/fill="#000000"/' "$hand" > "$black"
rsvg-convert -f png -h 14 "$black" -o "$status/StatusBarIcon.png"
rsvg-convert -f png -h 28 "$black" -o "$status/StatusBarIcon@2x.png"
