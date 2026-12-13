#!/usr/bin/env python3
"""Découpe la preview du CHR en lignes de 16 tiles pour lecture kana par kana."""
from PIL import Image
import sys

src = sys.argv[1] if len(sys.argv) > 1 else "/home/benjamin/Projects/rainfall_nes/tools/font_chr_preview.png"
outdir = "/home/benjamin/Projects/rainfall_nes/tools/chr_lines"
import os
os.makedirs(outdir, exist_ok=True)

img = Image.open(src)
W, H = img.size
tile = 8 * 8  # SCALE=8
cols = 16
rows = H // tile
for r in range(rows):
    line = img.crop((0, r * tile, W, (r + 1) * tile))
    line = line.resize((W * 2, tile * 2), Image.NEAREST)
    line.save(f"{outdir}/line_{r:02d}_tiles_${r*16:02X}-${r*16+15:02X}.png")
print(f"{rows} lignes extraites dans {outdir}/")
