#!/usr/bin/env python3
"""Injecte les tiles kana dans rainfall.chr aux positions $80+."""
import json, shutil

CHR = "/home/benjamin/Projects/rainfall_nes/src/rainfall.chr"
shutil.copy(CHR, CHR + ".bak")

with open("/home/benjamin/Projects/rainfall_nes/tools/jp_tiles.json") as f:
    tiles = json.load(f)

data = bytearray(open(CHR, "rb").read())
assert len(data) == 0x2000

for code_hex, tile_bytes in tiles.items():
    code = int(code_hex, 16)
    offset = code * 16  # chaque tile = 16 octets
    assert offset + 16 <= 0x1000, f"Tile ${code:02X} hors banque background"
    data[offset:offset+16] = bytes(tile_bytes)

open(CHR, "wb").write(data)
print(f"CHR patché : {len(tiles)} tiles kana injectés dans $80-$FF")
