#!/usr/bin/env python3
"""3 katakana manquants pour ゲームデザイン : イ($F9) ザ($FA) デ($FB)."""
import json

EXTRA = [
    ("イ", 0xF9, [0x10,0x10,0x30,0x50,0x90,0x10,0x10,0x00]),
    ("ザ", 0xFA, [0x48,0x10,0x12,0x14,0x28,0x10,0x20,0x00]),
    ("デ", 0xFB, [0x48,0x48,0x00,0x20,0x20,0x20,0xE0,0x00]),
]

def main():
    tiles = {}
    for ch, code, rows in EXTRA:
        tile = bytes(rows) + bytes(rows)
        tiles[code] = tile
        print(f"{ch} ${code:02X}:")
        for r in rows:
            print("  " + "".join("##" if r & (0x80>>x) else ".." for x in range(8)))
    out = {f"{k:02X}": list(v) for k, v in tiles.items()}
    with open("/home/benjamin/Projects/rainfall_nes/tools/extra_kana.json", "w") as f:
        json.dump(out, f)
    print("-> extra_kana.json")

if __name__ == "__main__":
    main()
