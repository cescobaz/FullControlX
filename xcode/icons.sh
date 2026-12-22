#!/bin/sh
# Make the PNGs of the macOS app icon from app-icon.svg, with rsvg-convert.
# The PNGs are committed: the build does not run this.
set -eu

here=$(cd "$(dirname "$0")" && pwd)
set="$here/FullControlX/Assets.xcassets/AppIcon.appiconset"

# The names that Contents.json lists, for each point size at 1x and 2x.
for s in 16 32 128 256 512; do
  rsvg-convert -w "$s" -h "$s" "$here/app-icon.svg" \
    -o "$set/FullControlX_${s}x$s.png"
  rsvg-convert -w $((s * 2)) -h $((s * 2)) "$here/app-icon.svg" \
    -o "$set/FullControlX_${s}x$s@2x@2x.png"
done
