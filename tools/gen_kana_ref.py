#!/usr/bin/env python3
"""Genere une planche de reference PNG avec les 31 kana etiquetes (nom + code tile)."""
from PIL import Image, ImageDraw, ImageFont

FONT = "/usr/share/fonts/noto-cjk/NotoSansCJKjp-Regular.ttc"
# fallback
try:
    f_big = ImageFont.truetype(FONT, 48)
    f_small = ImageFont.truetype(FONT, 20)
except Exception:
    import glob
    cands = glob.glob("/usr/share/fonts/noto-cjk/*Regular*.ttc") + glob.glob("/usr/share/fonts/noto-cjk/*.ttc")
    f_big = ImageFont.truetype(cands[0], 48)
    f_small = ImageFont.truetype(cands[0], 20)

KATAKANA = [
    ("ア",0x80),("オ",0x84),("ク",0x87),("コ",0x89),("ス",0x8C),("タ",0x8F),
    ("テ",0x92),("ト",0x93),("マ",0x9E),("ム",0xA0),("レ",0xA9),("ン",0xAC),
    ("ゲ",0xB0),("ジ",0xB3),("ズ",0xB4),("バ",0xBA),("ボ",0xBE),("ポ",0xC3),
    ("ー",0xC4),("ッ",0xC5),("イ",0xF9),("ザ",0xFA),("デ",0xFB),
]
HIRAGANA = [
    ("お",0xCA),("く",0xCD),("し",0xD1),("て",0xD8),("ね",0xDD),
    ("が",0xF3),("ん",0xF2),("を",0xF8),
]

CELL = 96          # taille d'une cellule dans la planche
GLYPH = 64         # glyphe rendu en 64x64 puis downsample 8x8 -> affiche en 64
COLS = 8

def render_glyph(ch):
    """Rend le caractere en 8x8 pixel art (seuil) puis upscale x8."""
    img = Image.new("L", (GLYPH, GLYPH), 255)
    d = ImageDraw.Draw(img)
    d.text((8, 4), ch, font=f_big, fill=0)
    small = img.resize((8, 8), Image.LANCZOS)
    out = small.resize((64, 64), Image.NEAREST)
    return out.convert("RGB")

all_chars = [("KATAKANA", KATAKANA), ("HIRAGANA", HIRAGANA)]
rows_needed = 0
for _, lst in all_chars:
    rows_needed += (len(lst) + COLS - 1) // COLS
total_rows = rows_needed + len(all_chars)  # +1 ligne de titre par section

W = COLS * CELL
H = total_rows * CELL + 40
sheet = Image.new("RGB", (W, H), (30, 30, 30))
d = ImageDraw.Draw(sheet)

y = 10
for section, lst in all_chars:
    d.text((10, y), section, font=f_small, fill=(255, 220, 100))
    y += CELL // 2 + 4
    for i, (ch, tile) in enumerate(lst):
        col = i % COLS
        row = i // COLS
        x = col * CELL
        yy = y + row * CELL
        g = render_glyph(ch)
        sheet.paste(g, (x + 16, yy + 4))
        d.rectangle([x+16, yy+4, x+16+63, yy+4+63], outline=(80,80,80))
        label = f"{ch} ${tile:02X}"
        d.text((x + 4, yy + 72), label, font=f_small, fill=(200, 200, 200))
    y += ((len(lst) + COLS - 1) // COLS) * CELL + 8

out = "/home/benjamin/Projects/rainfall_nes/tools/kana_reference.png"
sheet.save(out)
print("planche generee:", out, sheet.size)
