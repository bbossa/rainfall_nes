#!/usr/bin/env python3
"""Injecte kana + kanji dans rainfall_jp.chr."""
import json

CHR = "/home/benjamin/Projects/rainfall_nes/src/rainfall_jp.chr"
data = bytearray(open(CHR, "rb").read())

for jf in ["jp_tiles.json", "kanji_tiles.json"]:
    with open(f"/home/benjamin/Projects/rainfall_nes/tools/{jf}") as f:
        tiles = json.load(f)
    for code_hex, tile_bytes in tiles.items():
        code = int(code_hex, 16)
        data[code*16:code*16+16] = bytes(tile_bytes)

open(CHR, "wb").write(data)
print(f"rainfall_jp.chr patché (kana + kanji 降雨)")
