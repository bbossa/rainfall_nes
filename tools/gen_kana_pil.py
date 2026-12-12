#!/usr/bin/env python3
"""Régénère tous les kana 8x8 via PIL (rendu 64x64 -> downsample 8x8), mêmes codes tile."""
from PIL import Image, ImageDraw, ImageFont
import json

FONT_PATH = "/usr/share/fonts/noto-cjk/NotoSansCJK-Light.ttc"
SCALE = 8
SIZE = 8

# (caractère, code tile) — codes identiques à la version manuelle
CHARS = [
    ("ア",0x80),("オ",0x84),("ク",0x87),("コ",0x89),("ス",0x8C),
    ("タ",0x8F),("テ",0x92),("ト",0x93),("マ",0x9E),("ム",0xA0),
    ("レ",0xA9),("ン",0xAC),("ゲ",0xB0),("ジ",0xB3),("ズ",0xB4),
    ("バ",0xBA),("ボ",0xBE),("ポ",0xC3),("ー",0xC4),("ッ",0xC5),
    ("お",0xCA),("く",0xCD),("し",0xD1),("て",0xD8),("ね",0xDD),
    ("が",0xF3),("ん",0xF2),("を",0xF8),
    ("イ",0xF9),("ザ",0xFA),("デ",0xFB),
]

def render(ch, font_big, thresh):
    big = SIZE * SCALE
    img = Image.new("L", (big, big), 0)
    d = ImageDraw.Draw(img)
    bbox = d.textbbox((0,0), ch, font=font_big)
    w,h = bbox[2]-bbox[0], bbox[3]-bbox[1]
    d.text(((big-w)//2 - bbox[0], (big-h)//2 - bbox[1]), ch, fill=255, font=font_big)
    small = img.resize((SIZE, SIZE), Image.LANCZOS)
    rows = []
    for y in range(SIZE):
        b = 0
        for x in range(SIZE):
            if small.getpixel((x,y)) > thresh:
                b |= (0x80 >> x)
        rows.append(b)
    return rows

def main():
    font_big = ImageFont.truetype(FONT_PATH, SIZE*SCALE)
    tiles = {}
    for ch, code in CHARS:
        # essaie plusieurs seuils, garde le plus lisible (max de pixels allumés entre 8 et 40)
        best, bestscore = None, -9999
        for th in (60, 80, 100, 120, 140):
            rows = render(ch, font_big, th)
            n = sum(bin(r).count("1") for r in rows)
            score = -abs(n-20)  # vise ~20 pixels allumés
            if score > bestscore:
                bestscore, best = score, rows
        tiles[code] = bytes(best) + bytes(best)
        print(f"{ch} ${code:02X} ({sum(bin(r).count('1') for r in best)}px):")
        for r in best:
            print("  " + "".join("##" if r&(0x80>>x) else ".." for x in range(8)))
    out = {f"{k:02X}": list(v) for k,v in tiles.items()}
    with open("/home/benjamin/Projects/rainfall_nes/tools/kana_pil.json","w") as f:
        json.dump(out, f)
    print(f"\n{len(tiles)} kana -> kana_pil.json")

if __name__ == "__main__":
    main()
