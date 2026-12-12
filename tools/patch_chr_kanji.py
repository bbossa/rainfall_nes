#!/usr/bin/env python3
"""Injecte les tiles kanji 降雨 dans rainfall.chr en $E0-$E7."""
import json

CHR = "/home/benjamin/Projects/rainfall_nes/src/rainfall.chr"
with open("/home/benjamin/Projects/rainfall_nes/tools/kanji_tiles.json") as f:
    tiles = json.load(f)

data = bytearray(open(CHR, "rb").read())
for code_hex, tile_bytes in tiles.items():
    code = int(code_hex, 16)
    offset = code * 16
    data[offset:offset+16] = bytes(tile_bytes)

open(CHR, "wb").write(data)
print(f"CHR patché : {len(tiles)} tiles kanji en $E0-$E7")
