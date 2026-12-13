#!/usr/bin/env python3
"""Installe la liste complete hiragana+katakana dans rainfall_jp.chr, plage \$113-\$1FF.
Genere aussi tools/kana_full_map.inc (constantes ca65) et tools/kana_full_map.json."""
import json

SRC = "/home/benjamin/Downloads/font.chr"
DST = "/home/benjamin/Projects/rainfall_nes/src/rainfall_jp.chr"
BASE = 0x113

HIRA_BASE = "あいうえおかきくけこさしすせそたちつてとなにぬねのはひふへほまみむめもやゆよらりるれろわをん"
HIRA_DAKU = "がぎぐげござじずぜぞだぢづでどばびぶべぼぱぴぷぺぽ"   # 25
KATA_BASE = "アイウエオカキクケコサシスセソタチツテトナニヌネノハヒフヘホマミムメモヤユヨラリルレロワヲン"
KATA_DAKU = "ガギグゲゴザジズゼゾダヂヅデドバビブベボパピプペポヴ"   # 26

HIRA_AT = {ch: 0x41 + i for i, ch in enumerate(HIRA_BASE)}
KATA_AT = {ch: 0x6F + i for i, ch in enumerate(KATA_BASE)}
DAKU = 0x9D   # ゛
HANDA = 0x9E  # ゜

# correspondance base -> composee pour dakuten
DAKU_MAP = {"か":"が","き":"ぎ","く":"ぐ","け":"げ","こ":"ご",
            "さ":"ざ","し":"じ","す":"ず","せ":"ぜ","そ":"ぞ",
            "た":"だ","ち":"ぢ","つ":"づ","て":"で","と":"ど",
            "は":"ば","ひ":"び","ふ":"ぶ","へ":"べ","ほ":"ぼ"}
HANDA_MAP = {"は":"ぱ","ひ":"ぴ","ふ":"ぷ","へ":"ぺ","ほ":"ぽ"}
KATA_DAKU_MAP = {"カ":"ガ","キ":"ギ","ク":"グ","ケ":"ゲ","コ":"ゴ",
                 "サ":"ザ","シ":"ジ","ス":"ズ","セ":"ゼ","ソ":"ゾ",
                 "タ":"ダ","チ":"ヂ","ツ":"ヅ","テ":"デ","ト":"ド",
                 "ハ":"バ","ヒ":"ビ","フ":"ブ","ヘ":"ベ","ホ":"ボ"}
KATA_HANDA_MAP = {"ハ":"パ","ヒ":"ピ","フ":"プ","ヘ":"ペ","ホ":"ポ"}

src = open(SRC, "rb").read()
dst = bytearray(open(DST, "rb").read())

def get(t):
    return src[t*16 : t*16+16]

def put(t, tile):
    dst[t*16 : t*16+16] = tile

def or_t(a, b):
    return bytes(x | y for x, y in zip(a, b))

mapping = {}   # symbole -> tile cible
t = BASE

# 1) hiragana de base
for ch in HIRA_BASE:
    put(t, get(HIRA_AT[ch])); mapping[ch] = t; t += 1
# 2) hiragana dakuten/handakuten composes
for base_ch, comp in DAKU_MAP.items():
    put(t, or_t(get(HIRA_AT[base_ch]), get(DAKU))); mapping[comp] = t; t += 1
for base_ch, comp in HANDA_MAP.items():
    put(t, or_t(get(HIRA_AT[base_ch]), get(HANDA))); mapping[comp] = t; t += 1
# 3) katakana de base
for ch in KATA_BASE:
    put(t, get(KATA_AT[ch])); mapping[ch] = t; t += 1
# 4) katakana dakuten/handakuten + ヴ
for base_ch, comp in KATA_DAKU_MAP.items():
    put(t, or_t(get(KATA_AT[base_ch]), get(DAKU))); mapping[comp] = t; t += 1
for base_ch, comp in KATA_HANDA_MAP.items():
    put(t, or_t(get(KATA_AT[base_ch]), get(HANDA))); mapping[comp] = t; t += 1
put(t, or_t(get(KATA_AT["ウ"]), get(DAKU))); mapping["ヴ"] = t; t += 1  # ヴ = ウ+゛
# 5) modificateurs seuls + tiret long dessiné (barre horizontale)
put(t, get(DAKU));  mapping["゛"] = t; t += 1
put(t, get(HANDA)); mapping["゜"] = t; t += 1
barre = bytes([0,0,0,0x7E,0x7E,0,0,0]) * 2
put(t, barre); mapping["ー"] = t; t += 1

assert t - 1 <= 0x1FF, f"depasse la plage: dernier tile ${t-1:03X}"
open(DST, "wb").write(dst)

# exports
with open("/home/benjamin/Projects/rainfall_nes/tools/kana_full_map.json", "w") as f:
    json.dump({ch: f"${v:02X}" for ch, v in sorted(mapping.items())}, f, ensure_ascii=False, indent=1)
with open("/home/benjamin/Projects/rainfall_nes/tools/kana_full_map.inc", "w") as f:
    f.write("; Font kana complete, generee par map_full_kana.py — ne pas editer a la main\n")
    for ch, v in sorted(mapping.items()):
        name = f"TILE_{ord(ch):04X}"
        f.write(f"{name} = ${v:02X}\n")

print(f"{len(mapping)} kana installes dans \${BASE:03X}-\${t-1:03X} ({t-BASE} tiles)")
print("plage libre restante: $%03X-$1FF" % t)
