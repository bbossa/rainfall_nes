#!/usr/bin/env python3
"""Convertit un CHR NES brut (2bpp planar) en PNG preview, 16 tiles/ligne."""
from PIL import Image
import sys

src = sys.argv[1] if len(sys.argv) > 1 else "/home/benjamin/Downloads/font.chr"
dst = sys.argv[2] if len(sys.argv) > 2 else "/home/benjamin/Projects/rainfall_nes/tools/font_chr_preview.png"

data = open(src, "rb").read()
ntiles = len(data) // 16
PALETTE = [(0,0,0,255), (85,85,85,255), (170,170,170,255), (255,255,255,255)]  # NES grayscale

COLS = 16
ROWS = (ntiles + COLS - 1) // COLS
SCALE = 8
img = Image.new("RGB", (COLS*8*SCALE, ROWS*8*SCALE), (0,0,0))
px = img.load()

for t in range(ntiles):
    base = t * 16
    tx = (t % COLS) * 8 * SCALE
    ty = (t // COLS) * 8 * SCALE
    for y in range(8):
        lo = data[base + y]
        hi = data[base + 8 + y]
        for x in range(8):
            bit = 0x80 >> x
            v = (1 if lo & bit else 0) | (2 if hi & bit else 0)
            r,g,b,_ = PALETTE[v]
            for sy in range(SCALE):
                for sx in range(SCALE):
                    px[tx + x*SCALE + sx, ty + y*SCALE + sy] = (r,g,b)

img.save(dst)
print(f"{ntiles} tiles -> {dst} ({img.size})")
