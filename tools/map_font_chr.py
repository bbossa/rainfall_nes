#!/usr/bin/env python3
"""Mappe les kana de font.chr (gojuon, base $41 hira / $6F kata) vers rainfall_jp.chr.
Compose les dakuten/handakuten par OR avec les tiles $9D (゛) / $9E (゜)."""

SRC = "/home/benjamin/Downloads/font.chr"
DST = "/home/benjamin/Projects/rainfall_nes/src/rainfall_jp.chr"

# hiragana gojuon de base a partir de $41, katakana a partir de $6F
HIRA = "あいうえおかきくけこさしすせそたちつてとなにぬねのはひふへほまみむめもやゆよらりるれろわをん"
KATA = "アイウエオカキクケコサシスセソタチツテトナニヌネノハヒフヘホマミムメモヤユヨラリルレロワヲン"
HIRA_AT = {ch: 0x41 + i for i, ch in enumerate(HIRA)}
KATA_AT = {ch: 0x6F + i for i, ch in enumerate(KATA)}
DAKUTEN = 0x9D
HANDAKUTEN = 0x9E

# kana du projet: (symbole, tile cible dans rainfall_jp.chr, base, modificateur)
# modificateur None = copie directe, '゛' ou '゜' = composition
NEEDED = [
    ("ア", 0x80, "ア", None), ("オ", 0x84, "オ", None), ("ク", 0x87, "ク", None),
    ("コ", 0x89, "コ", None), ("ス", 0x8C, "ス", None), ("タ", 0x8F, "タ", None),
    ("テ", 0x92, "テ", None), ("ト", 0x93, "ト", None), ("マ", 0x9E, "マ", None),
    ("ム", 0xA0, "ム", None), ("レ", 0xA9, "レ", None), ("ン", 0xAC, "ン", None),
    ("ゲ", 0xB0, "ケ", "゛"), ("ジ", 0xB3, "シ", "゛"), ("ズ", 0xB4, "ス", "゛"),
    ("バ", 0xBA, "ハ", "゛"), ("ボ", 0xBE, "ホ", "゛"), ("ポ", 0xC3, "ホ", "゜"),
    ("ー", 0xC4, None, None),   # garde le tile actuel
    ("ッ", 0xC5, None, None),   # garde le tile actuel
    ("お", 0xCA, "お", None), ("く", 0xCD, "く", None), ("し", 0xD1, "し", None),
    ("て", 0xD8, "て", None), ("ね", 0xDD, "ね", None), ("が", 0xF3, "か", "゛"),
    ("ん", 0xF2, "ん", None), ("を", 0xF8, "を", None),
    ("イ", 0xF9, "イ", None), ("ザ", 0xFA, "サ", "゛"), ("デ", 0xFB, "テ", "゛"),
]

src = open(SRC, "rb").read()
dst = bytearray(open(DST, "rb").read())

def get_tile(data, t):
    return data[t*16 : t*16+16]

def or_tiles(a, b):
    return bytes(x | y for x, y in zip(a, b))

report = []
for ch, target, base, mod in NEEDED:
    if base is None:
        report.append(f"{ch} ${target:02X} : conserve tile actuel")
        continue
    src_tile = HIRA_AT.get(base) or KATA_AT.get(base)
    tile = get_tile(src, src_tile)
    if mod == "゛":
        tile = or_tiles(tile, get_tile(src, DAKUTEN))
    elif mod == "゜":
        tile = or_tiles(tile, get_tile(src, HANDAKUTEN))
    dst[target*16 : target*16+16] = tile
    extra = f" +{mod}" if mod else ""
    report.append(f"{ch} ${target:02X} <- font.chr ${src_tile:02X} ({base}{extra})")

open(DST, "wb").write(dst)
print("\n".join(report))
print(f"\n{DST} mis a jour ({sum(1 for r in report if '<-' in r)} tiles copies/composes)")
