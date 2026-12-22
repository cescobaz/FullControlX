#!/bin/sh
# Make the icons of the Windows app from the vectors, with rsvg-convert,
# ImageMagick (magick) and python3. The .ico files are committed: the build
# does not run this.
#   app.ico   FullControlX.exe, from app-icon.svg
#   tray.ico  the tray, from the yellow hand alone
set -eu

here=$(cd "$(dirname "$0")" && pwd)
hand="$here/../../assets/FullControlX-icon-hand-only.svg"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# 16 to 40: small icons at 100% to 250% scaling. 48 and 256: Explorer.
sizes="16 20 24 32 40 48 64 256"

app=""
tray=""
for s in $sizes; do
  rsvg-convert -w "$s" -h "$s" "$here/app-icon.svg" -o "$tmp/app-$s.png"
  app="$app $tmp/app-$s.png"
  # The hand is wider than tall: center it in a square.
  rsvg-convert -w "$s" "$hand" -o "$tmp/hand-$s.png"
  magick "$tmp/hand-$s.png" -background none -gravity center \
    -extent "${s}x$s" "PNG32:$tmp/tray-$s.png"
  tray="$tray $tmp/tray-$s.png"
done

# An .ico of PNG images (Windows Vista and later). ImageMagick would store
# them as bitmaps: 270 KB for the 256 pixel one alone.
pack() {
  python3 -I -c '
import struct, sys
out, pngs = sys.argv[1], sys.argv[2:]
data = [open(p, "rb").read() for p in pngs]
head = struct.pack("<HHH", 0, 1, len(data))
offset = len(head) + 16 * len(data)
for d in data:
    w, h = struct.unpack(">II", d[16:24])
    head += struct.pack("<BBBBHHII", w % 256, h % 256, 0, 0, 1, 32, len(d), offset)
    offset += len(d)
open(out, "wb").write(head + b"".join(data))
' "$@"
}

# shellcheck disable=SC2086 # the lists are space-separated paths
pack "$here/app.ico" $app
# shellcheck disable=SC2086
pack "$here/tray.ico" $tray
