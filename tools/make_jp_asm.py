#!/usr/bin/env python3
"""Applique toutes les traductions JP dans rainfall_jp.asm."""
import sys

SRC = "/home/benjamin/Projects/rainfall_nes/src/rainfall_jp.asm"
with open(SRC, "r") as f:
    content = f.read()

replacements = [
    ('.byte " G A M E  O V E R",0', '.byte $B0,$C4,$A0,$84,$BA,0\t; JP: ゲームオーバー'),
    ('.byte " S T A G E ",0', '.byte $8C,$92,$C4,$B3,0\t\t; JP: ステージ'),
    ('.byte " P A U S E",0', '.byte $C3,$C4,$B4,0\t\t; JP: ポーズ'),
    ('.byte "C R E D I T",0', '.byte $87,$A9,$B3,$C5,$93,0\t; JP: クレジット'),
    ('.byte "NES Game:",0', ".byte 'N','E','S',' ',$B0,$C4,$A0,':',0\t; JP: NES ゲーム:"),
    ('.byte "Musics  :",0', '.byte $CA,$AC,$F3,$CD,0\t\t; JP: おんがく'),
    ('.byte "PRESS START TO BEGIN",0', '.byte $8C,$8F,$C4,$93,$BE,$8F,$AC,$F8,$CA,$D1,$D8,$DD,0\t; JP: スタートボタンをおしてね'),
    ('.byte $00,"S","C","O","R","E",$21,', '.byte $00,$8C,$89,$80,$21,'),
    ('.byte $00,"M","A","X",$00,$00,$21,', '.byte $00,$9E,$C5,$87,$8C,$00,$00,$21,'),
    ('vram_set_address (NAME_TABLE_0_ADDRESS + 14 * 32 + 7)', 'vram_set_address (NAME_TABLE_0_ADDRESS + 14 * 32 + 13)'),
    ('vram_set_address (NAME_TABLE_0_ADDRESS + 14 * 32 + 9)', 'vram_set_address (NAME_TABLE_0_ADDRESS + 14 * 32 + 14)'),
    ('vram_set_address (NAME_TABLE_0_ADDRESS + 11*32 + 10)', 'vram_set_address (NAME_TABLE_0_ADDRESS + 11*32 + 14)'),
    ('vram_set_address (NAME_TABLE_0_ADDRESS + 4 * 32 + 10)', 'vram_set_address (NAME_TABLE_0_ADDRESS + 4 * 32 + 13)'),
    ('vram_set_address (NAME_TABLE_0_ADDRESS + 20 * 32 + 6)', 'vram_set_address (NAME_TABLE_0_ADDRESS + 20 * 32 + 10)'),
]

for old, new in replacements:
    assert old in content, f"NON TROUVÉ: {old[:50]}"
    content = content.replace(old, new)

# Bloc titre 16x16
old_title = '\t; Write the title text\n\tvram_set_address (NAME_TABLE_0_ADDRESS + 4 * 32 + 7)\t\t; Set VRAM position (tiles index set at table 0 start index + line shift + row shift) -> Here 4 lines and 7 colones from top left position\n\tassign_16i text_address, title_text\t\t\t\t\t\t\t; Assign 16 bit adress\n\tjsr write_text\t\t\t\t\t\t\t\t\t\t\t\t; Write text at specified position'
new_title = '\t; Write the title text (JP: 降雨 kanji 16x16 = 2 lignes x 4 tiles)\n\tvram_set_address (NAME_TABLE_0_ADDRESS + 4 * 32 + 14)\n\tldx #0\n@title_loop1:\n\tlda title_text_jp_top,x\n\tbeq @title_line2\n\tsta PPU_VRAM_IO\n\tinx\n\tjmp @title_loop1\n@title_line2:\n\tvram_set_address (NAME_TABLE_0_ADDRESS + 5 * 32 + 14)\n\tldx #0\n@title_loop2:\n\tlda title_text_jp_bottom,x\n\tbeq @title_done\n\tsta PPU_VRAM_IO\n\tinx\n\tjmp @title_loop2\n@title_done:'
assert old_title in content, "bloc titre non trouvé"
content = content.replace(old_title, new_title)

old_def = 'title_text:\n.byte "R A I N  F A L L",0'
new_def = 'title_text_jp_top:\n.byte $E0,$E1,$E4,$E5,0\t\t; 降 haut | 雨 haut\ntitle_text_jp_bottom:\n.byte $E2,$E3,$E6,$E7,0\t\t; 降 bas | 雨 bas'
assert old_def in content, "def title_text non trouvée"
content = content.replace(old_def, new_def)

old_credit = 'game_credit:\n.byte "R A I N F A L L",0'
new_credit = 'game_credit:\n.byte $E0,$E1,$E4,$E5,0\t; JP: 降雨 (haut)'
assert old_credit in content
content = content.replace(old_credit, new_credit)

old_pos = 'vram_set_address (NAME_TABLE_0_ADDRESS + 8 * 32 + 8)\n\tassign_16i text_address, game_credit\n\tjsr write_text\t'
new_pos = 'vram_set_address (NAME_TABLE_0_ADDRESS + 8 * 32 + 14)\n\tassign_16i text_address, game_credit\n\tjsr write_text\t\nvram_set_address (NAME_TABLE_0_ADDRESS + 9 * 32 + 14)\n\tassign_16i text_address, title_text_jp_bottom\n\tjsr write_text\t'
assert old_pos in content
content = content.replace(old_pos, new_pos)

with open(SRC, "w") as f:
    f.write(content)
print("OK: rainfall_jp.asm traduit (kana + kanji 降雨)")
