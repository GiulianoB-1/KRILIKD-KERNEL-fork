#!/bin/sh
# Rebuilds docs/assets/banner.png from build_banner.py: Chromium render, then a 256-colour
# palette with Floyd-Steinberg dithering (PIL). usage: sh docs/banner/render.sh
set -eu
HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd); T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
cd "$HERE"
python3 build_banner.py card > "$T/b.html"; node render.js "$T/b.html" "$T/b.png" 1672 941
python3 -I - "$T/b.png" "$HERE/../assets/banner.png" <<'PY'
import sys
from PIL import Image
im = Image.open(sys.argv[1]).convert("RGB")
# The mark (684,393, 304x344) and the emoji of the pills are counted again, or the 256 colours picked by
# area turn its gold grey and the bricks brown.
mark = im.crop((684, 393, 988, 737))
emoji = [im.crop((x, y, x + 36, y + 36)) for y in (278, 372, 466, 560, 654, 748) for x in (94, 1180, 1200, 1230, 1310, 1345)]
sheet = Image.new("RGB", (im.width, im.height + 2 * mark.height + 6 * 36))
sheet.paste(im, (0, 0))
for i in range(2 * (im.width // mark.width + 1)):
    sheet.paste(mark, (i // 2 * mark.width, im.height + i % 2 * mark.height))
for i in range(6 * (im.width // 36)):
    sheet.paste(emoji[i % len(emoji)], (i // 6 * 36, im.height + 2 * mark.height + i % 6 * 36))
# Pillow dithers only towards a palette it is given.
palette = sheet.quantize(colors=256, method=Image.Quantize.MEDIANCUT, kmeans=2)
im.quantize(palette=palette, dither=Image.Dither.FLOYDSTEINBERG).save(sys.argv[2], optimize=True)
PY
ls -l "$HERE/../assets/banner.png"
