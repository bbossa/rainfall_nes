# rainfall_nes

**Rainfall** — un jeu d'arcade pour Nintendo Entertainment System (NES), écrit en assembleur 6502 (ca65/cc65).

Tu contrôles un **nuage** qui se déplace horizontalement et doit **attraper les gouttes d'eau** qui tombent :

- **+1 point** par goutte attrapée (le nombre de points peut augmenter avec le niveau de stage)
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

### Font japonaise
- Les 31 caractères utilisés par le jeu sont mappés en `$80-$FB` depuis `font.chr`.
- La liste complète hiragana + katakana (146 tiles, dakuten/handakuten composés) est en `$113-$1A4`.
- Mapping symbole → tile : `tools/kana_full_map.json` (et `.inc` pour ca65).

## Traduction japonaise non officielle

Sources : https://git.satoru.net/8bit-hub/source/tree/permitted/Rainfall/

## Licence

[CC0 1.0 Universal](LICENSE) — domaine public : copier, modifier, distribuer librement, y compris commercialement, sans attribution.
