;*****************************************************************
; rainfall_exp — scrolling BG horizontal, méthode NESDoug
; vertical mirroring: nouvelles colonnes écrites dans la nametable
; opposée (off-screen) -> pas de flicker.
; Branche exp/parallax.
;*****************************************************************

PPU_CTRL   = $2000
PPU_MASK   = $2001
PPU_STATUS = $2002
PPU_SCROLL = $2005
PPU_ADDR   = $2006
PPU_DATA   = $2007
OAM_DMA    = $4014

.segment "HEADER"
	.byte 'N','E','S',$1A
	.byte $02, $01, $00, $00, $00, $00, $01, $00, $00, $00, $00, $00

.segment "ZEROPAGE"
frame:   .res 1
nmidone: .res 1
sx1:     .res 1     ; scroll bande haut
sxcnt:   .res 1     ; compteur pour 1 px / 3 frames
sx2:     .res 1     ; scroll bande milieu (1 px/2f)
sx3:     .res 1     ; scroll bande bas (1 px/4f)
ntnum:   .res 1
nthigh:  .res 1
cnt3:    .res 1
bandrow: .res 1
bandptr: .res 2
bandoff: .res 1
addrlo:  .res 1

.segment "OAM"
oam: .res 256

.segment "CODE"

palettes:
	.byte $0F,$0C,$1C,$2C
	.byte $0F,$01,$11,$21
	.byte $0F,$15,$26,$37
	.byte $0F,$09,$19,$29
	.byte $0F,$06,$16,$30
	.byte $0F,$14,$24,$30
	.byte $0F,$1C,$15,$30
	.byte $0F,$18,$28,$30

band1: .byte $07,$04,$05,$06,$07,$02,$02,$02,$04,$05,$03,$06,$07,$02,$04,$07
       .byte $02,$02,$04,$05,$06,$09,$06,$07,$02,$04,$07,$02,$02,$02,$04,$05
band2: .byte $0D,$0E,$0A,$0B,$0C,$0D,$0A,$0F,$0C,$0D,$08,$0A,$0B,$0C,$0D,$0A
       .byte $0F,$0C,$0D,$0A,$0D,$0E,$0A,$0B,$02,$0C,$0F,$0B,$0C,$0D,$0E,$0A
band3: .byte $12,$13,$14,$10,$11,$12,$13,$10,$15,$12,$15,$12,$13,$14,$10,$11
       .byte $12,$13,$10,$13,$10,$11,$12,$13,$16,$10,$13,$10,$15,$12,$13,$14

reset:
	sei
	cld
	ldx #$FF
	txs
	lda #0
	sta PPU_CTRL
	sta PPU_MASK
	sta nmidone
	bit PPU_STATUS
@w1: bit PPU_STATUS
	bpl @w1
@w2: bit PPU_STATUS
	bpl @w2

	; palettes
	lda #>$3F00
	sta PPU_ADDR
	lda #<$3F00
	sta PPU_ADDR
	ldx #0
@pal: lda palettes,x
	sta PPU_DATA
	inx
	cpx #32
	bne @pal

	; clear nametables $2000 et $2400
	ldy #2
@clrnt:
	lda #$20
	sta nthigh
	lda ntnum
	beq @ch
	lda #$24
	sta nthigh
@ch:
	lda nthigh
	sta PPU_ADDR
	lda #0
	sta PPU_ADDR
	ldx #0
@clr2: lda #0
	sta PPU_DATA
	dex
	bne @clr2
	lda ntnum
	eor #1
	sta ntnum
	dey
	bne @clrnt

	; attribute tables des 2 nametables: lignes 0-1 pal0, 2-3 pal1, 4-5 pal2
	jsr write_attr
	lda #1
	sta ntnum
	jsr write_attr
	lda #0
	sta ntnum

	; remplir les 6 lignes du haut des 2 nametables
	jsr fill_nt
	lda #1
	sta ntnum
	jsr fill_nt
	lda #0
	sta ntnum

	lda #0
	sta sx1
	sta sx2
	sta sx3
	sta frame
	lda #2
	sta sxcnt

	; sprite 0 = hit split, caché derrière le BG, ligne 7 (split à ligne 8), X=0
	lda #7
	sta oam
	lda #2
	sta oam+1
	lda #%00100000    ; derrière le BG -> invisible
	sta oam+2
	lda #0
	sta oam+3
	; autres sprites offscreen (Y=255)
	ldx #4
@oam: lda #255
	sta oam,x
	inx
	cpx #0
	bne @oam

	lda #%10000000
	sta PPU_CTRL
	lda #%00011110
	sta PPU_MASK

mainloop:
	lda nmidone
@wv: cmp nmidone
	beq @wv
	jmp mainloop

; attribute table: lignes 0-1 pal0 (clair), 2-3 pal1, 4-5 pal2 -> visualise les bandes
write_attr:
	lda ntnum
	beq @a0
	lda #$27
	bne @ah
@a0: lda #$23
@ah: sta PPU_ADDR
	lda #$C0
	sta PPU_ADDR
	ldx #0
@aw:
	cpx #8
	bcs @a1
	lda #%00000000
	jmp @ad
@a1: cpx #16
	bcs @a2
	lda #%01010101
	jmp @ad
@a2: lda #%10101010
@ad: sta PPU_DATA
	inx
	cpx #64
	bne @aw
	rts

; remplit lignes 0-5 de la nametable ntnum ($2000 ou $2400)
fill_nt:
	lda ntnum
	beq @f0
	lda #$24
	bne @fh
@f0: lda #$20
@fh: sta nthigh
	lda nthigh
	sta PPU_ADDR
	lda #0
	sta PPU_ADDR
	; 3 lignes (0,1,2): band1, band2, band3 — comme le jeu original
	ldx #0
@l: cpx #32
	bcs @b2
	lda band1,x
	jmp @w
@b2: cpx #64
	bcs @b3
	lda band2-32,x
	jmp @w
@b3: lda band3-64,x
@w: sta PPU_DATA
	inx
	cpx #96
	bne @l
	rts

; macro: réécrit une bande avec rotation d'index
; usage: DRAW_BAND row, band_label, offset_var
.macro DRAW_BAND row, band, off
	lda #row
	sta bandrow
	lda #<band
	sta bandptr
	lda #>band
	sta bandptr+1
	lda off
	sta bandoff
	jsr tick_band
.endmacro

; tick_band: écrit UNE tuile (la colonne entrante à droite, col 31)
; à $2000 + bandrow*32 + 31, avec rotation d'index.
; Le déplacement visuel est fait par PPUSCROLL X (hardware).
; entrée: bandrow (0,1,2), bandptr (16-bit), bandoff
tick_band:
	lda bandrow
	asl
	asl
	asl
	asl
	asl            ; bandrow * 32
	clc
	adc #31
	sta addrlo
	lda #$20
	sta PPU_ADDR
	lda addrlo
	sta PPU_ADDR
	ldy bandoff
	lda (bandptr),y
	sta PPU_DATA
	rts

nmi:
	pha
	txa
	pha
	tya
	pha

	inc frame
	inc nmidone

	; scroll X hardware pur: +1 px toutes les 3 frames (20 px/s)
	dec sxcnt
	bpl @noscroll
	lda #2
	sta sxcnt
	inc sx1
@noscroll:
	bit PPU_STATUS
	lda sx1
	sta PPU_SCROLL
	lda #0
	sta PPU_SCROLL
	lda #%10000000
	sta PPU_CTRL

	; sprite 0 remis en place pour le prochain hit
	lda #7
	sta oam

	lda #0
	sta $2003
	lda #>oam
	sta OAM_DMA

	pla
	tay
	pla
	txa
	pla
	rti

irq:
	rti

.segment "VECTORS"
	.addr nmi, reset, irq

.segment "TILES"
	.incbin "rainfall.chr"
