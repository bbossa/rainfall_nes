#!/usr/bin/env python3
"""Génère les kanji 豪雨 en 16x16 (4 tiles 8x8 chacun) pour le titre RAINFALL version JP."""
from PIL import Image, ImageDraw, ImageFont
import json

FONT_PATH = "/usr/share/fonts/noto-cjk/NotoSansCJK-Light.ttc"
SCALE = 4
SIZE = 16

def render_kanji(ch, font_big):
    big = SIZE * SCALE
    img = Image.new("L", (big, big), 0)
    draw = ImageDraw.Draw(img)
    bbox = draw.textbbox((0, 0), ch, font=font_big)
    w, h = bbox[2]-bbox[0], bbox[3]-bbox[1]
    x = (big - w)//2 - bbox[0]
    y = (big - h)//2 - bbox[1]
    draw.text((x, y), ch, fill=255, font=font_big)
    small = img.resize((SIZE, SIZE), Image.LANCZOS)
    return [[1 if small.getpixel((x,y)) > 90 else 0 for x in range(SIZE)] for y in range(SIZE)]

def pixels_to_tiles(pixels):
    tiles = []
    for ty in range(2):
        for tx in range(2):
            rows = []
            for y in range(8):
                byte = 0
                for x in range(8):
                    if pixels[ty*8+y][tx*8+x]:
                        byte |= (0x80 >> x)
                rows.append(byte)
            tiles.append(bytes(rows) + bytes(rows))
    return tiles

# 豪 = $E0-$E3, 雨 = $E4-$E7 (雨 identique à avant)
KANJI = [("豪", 0xE0), ("雨", 0xE4)]

def main():
    font_big = ImageFont.truetype(FONT_PATH, SIZE * SCALE)
    tiles = {}
    for ch, base_code in KANJI:
        pixels = render_kanji(ch, font_big)
        print(f"{ch} (16x16):")
        for row in pixels:
            print("  " + "".join("##" if p else ".." for p in row))
        for i, t in enumerate(pixels_to_tiles(pixels)):
            tiles[base_code + i] = t
    out = {f"{k:02X}": list(v) for k, v in tiles.items()}
    with open("/home/benjamin/Projects/rainfall_nes/tools/kanji_tiles.json", "w") as f:
        json.dump(out, f)
    print(f"\n{len(tiles)} tiles -> kanji_tiles.json (豪雨)")

if __name__ == "__main__":
    main()
