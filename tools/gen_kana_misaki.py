#!/usr/bin/env python3
"""Extrait les kana 8x8 de la Misaki font (JIS X 0208) et patch rainfall_jp.chr."""
from PIL import Image
import json

PNG = "/tmp/8x8DotJPFont/misaki_png_2015-04-10/misaki_gothic.png"
CHR = "/home/benjamin/Projects/rainfall_nes/src/rainfall_jp.chr"

NEEDED = {
    "ア":0x80,"オ":0x84,"ク":0x87,"コ":0x89,"ス":0x8C,"タ":0x8F,"テ":0x92,"ト":0x93,
    "マ":0x9E,"ム":0xA0,"レ":0xA9,"ン":0xAC,"ゲ":0xB0,"ジ":0xB3,"ズ":0xB4,
    "バ":0xBA,"ボ":0xBE,"ポ":0xC3,"ー":0xC4,"ッ":0xC5,
    "お":0xCA,"く":0xCD,"し":0xD1,"て":0xD8,"ね":0xDD,"が":0xF3,"ん":0xF2,"を":0xF8,
    "イ":0xF9,"ザ":0xFA,"デ":0xFB,
}

KATAKANA_SEQ = "ァアィイゥウェエォオカガキギクグケゲコゴサザシジスズセゼソゾタダチヂッツヅテデトドナニヌネノハバパヒビピフブプヘベペホボポマミムメモャヤュユョヨラリルレロヮワヰヱヲンヴヵヶ"
HIRAGANA_SEQ = "ぁあぃいぅうぇえぉおかがきぎくぐけげこごさざしじすずせぜそぞただちぢっつづてでとどなにぬねのはばぱひびぴふぶぷへべぺほぼぽまみむめもゃやゅゆょよらりるれろゎわゐゑをん"

def jis_code(ch):
    if ch in KATAKANA_SEQ:
        return 0x2521 + KATAKANA_SEQ.index(ch)
    if ch in HIRAGANA_SEQ:
        return 0x2421 + HIRAGANA_SEQ.index(ch)
    raise ValueError(ch)

def extract(img, code):
    ku = (code >> 8) - 0x20
    ten = (code & 0xFF) - 0x20
    x, y = (ten-1)*8, (ku-1)*8
    rows = []
    for py in range(8):
        b = 0
        for px in range(8):
            if img.getpixel((x+px, y+py)) < 128:
                b |= (0x80 >> px)
        rows.append(b)
    return rows

def main():
    img = Image.open(PNG).convert("L")
    tiles = {}
    for ch, code in NEEDED.items():
        rows = extract(img, jis_code(ch))
        tiles[code] = bytes(rows) + bytes(rows)
        print(f"{ch} ${code:02X}:")
        for r in rows:
            print("  " + "".join("##" if r&(0x80>>x) else ".." for x in range(8)))
    data = bytearray(open(CHR, "rb").read())
    for code, tile in tiles.items():
        data[code*16:code*16+16] = tile
    open(CHR, "wb").write(data)
    out = {f"{k:02X}": list(v) for k,v in tiles.items()}
    with open("/home/benjamin/Projects/rainfall_nes/tools/kana_misaki.json","w") as f:
        json.dump(out, f)
    print(f"\nCHR JP patché avec {len(tiles)} glyphes Misaki authentiques")

if __name__ == "__main__":
    main()
