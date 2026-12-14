# rainfall_nes

**Rainfall** — un jeu d'arcade pour Nintendo Entertainment System (NES), écrit en assembleur 6502 (ca65/cc65).

Tu contrôles un **nuage** qui se déplace horizontalement et doit **attraper les gouttes d'eau** qui tombent :

- **+n point** par goutte attrapée (le nombre de points augmente avec le niveau de stage, n= niveau du stage)
- goutte manquée = **-1 vie**
- **cœur** (bonus) : +1 vie (jusqu'à un maximum), aucune pénalité si manqué
- **éclair** (bonus) : stocké, puis activé avec **A** — fait disparaître tous les sprites sauf le nuage (utile pour se sortir d'une situation difficile)

Le nuage traverse les bords de l'écran (wrap-around gauche ↔ droite).

## Jouer

### En ligne (émulateur navigateur)
https://8bit-hub.satoru.net/run/rainfall

### ROM
Compiler la ROM soi-même (voir ci-dessous) puis la lancer dans n'importe quel émulateur NES :
- `bin/rainfall.nes` — version anglaise (EU)
- `bin/rainfall_jp.nes` — version japonaise (traduction non officielle, fonte 8×8 hiragana/katakana)

## Contrôles

| Bouton | Action |
|--------|--------|
| ← / → | déplacer le nuage (gauche / droite, wrap-around aux bords) |
| Start | démarrer / pause |
| A | activer le bonus éclair |

## Compiler

Prérequis : `cc65` (ca65 + ld65) disponible dans `../Tools/cc65-linux/bin/`.

```sh
make          # build la version EN (bin/rainfall.nes)
make jp       # build la version JP (bin/rainfall_jp.nes)
make run      # lance la version EN dans un émulateur (si configuré)
make run-jp   # lance la version JP
make clean
```

## Structure du projet

```
src/rainfall.asm        ; code principal (version EN)
src/rainfall_jp.asm     ; version JP (textes en kana/kanji)
src/rainfall.chr        ; tiles graphiques EN
src/rainfall_jp.chr     ; tiles graphiques JP (ASCII + kana $80-$FB, font complète $113-$1A4)
src/rainfall.cfg        ; linker config (mapper, PRG/CHR layout)
src/rainfall_musics.s   ; musiques (FamiStudio)
bin/                    ; ROMs générées + symboles (dbg, map, labels)
tools/                  ; scripts Python (génération/patch du CHR JP, previews)
```

### Font japonaise (banque 0 du CHR, `src/rainfall_jp.chr`)
- Police 8×8 directement en banque background : **hiragana à partir de $80**, **katakana à partir de $BB**, **ー = $5F**.
- Kanji du logo 豪雨 (16×16) dans les trous : **豪 = $1B-$1E**, **雨 = $2B-$2E**.
- Dakuten/handakuten (ゲ, バ, ジ…) et ッ/ポ absents en 8×8 : les textes utilisent les kana de base (ex: ゲーム→ケーム, ステージ→ステーシ) et les replis validés (を→espace, ん hiragana recréé en $7B).
- Ancres de la table : ス=$C7, タ=$CA, ト=$CE, ン=$C9, し=$94, て=$EB, ね=$F0, お=$8D, か=$8E, オ=$A6, く=$90, ホ=$D8, ム=$DB, レ=$E4, ク=$A9, ケ=$AA, ハ=$D4, イ=$A3, サ=$AC, シ=$AD, テ=$CD, コ=$AB, ア=$A2.

## Traduction japonaise non officielle

Sources : https://git.satoru.net/8bit-hub/source/tree/permitted/Rainfall/

## Licence

[CC0 1.0 Universal](LICENSE) — domaine public : copier, modifier, distribuer librement, y compris commercialement, sans attribution.
