#!/usr/bin/env python3
"""Extrait un glyphe du tableau Astyanax (screenshot) et l'affiche en 8x8 ASCII."""
from PIL import Image
import sys

IMG = "/home/benjamin/Pictures/Screenshots/2026-12-13_12-34-28.png"

# coordonnées approx (x, y, w, h) de la cellule du glyphe dans le screenshot
x, y, w, h = map(int, sys.argv[1:5])

img = Image.open(IMG).convert("L")
cell = img.crop((x, y, x + w, y + h))
# seuillage : texte = sombre
bw = cell.point(lambda p: 0 if p < 128 else 255)
small = bw.resize((8, 8), Image.LANCZOS)
# re-seuil pour 8x8 net
px = small.load()
print("")
for j in range(8):
    line = ""
    for i in range(8):
        v = px[i, j]
        line += "##" if v < 160 else ".."
    print("  " + line)
