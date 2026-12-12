#!/usr/bin/env python3
"""Injecte les kana extra (イザデ) dans rainfall_jp.chr."""
import json

CHR = "/home/benjamin/Projects/rainfall_nes/src/rainfall_jp.chr"
with open("/home/benjamin/Projects/rainfall_nes/tools/extra_kana.json") as f:
    tiles = json.load(f)

data = bytearray(open(CHR, "rb").read())
for code_hex, tile_bytes in tiles.items():
    code = int(code_hex, 16)
    data[code*16:code*16+16] = bytes(tile_bytes)
open(CHR, "wb").write(data)
print(f"CHR JP patché : {len(tiles)} kana extra (イザデ)")
