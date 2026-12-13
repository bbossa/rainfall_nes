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
scrollx: .res 1
ntnum:   .res 1
col:     .res 1
k:       .res 1
nthigh:  .res 1     ; high byte de l'adresse nametable cible ($20 ou $24)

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

band: .byte $07,$04,$05,$06,$07,$02,$02,$02,$04,$05,$03,$06,$07,$02,$04,$07
      .byte $02,$02,$04,$05,$06,$09,$06,$07,$02,$04,$07,$02,$02,$02,$04,$05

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

	; remplir lignes 0-2 des 2 nametables avec band
	jsr fill_nt
	lda #1
	sta ntnum
	jsr fill_nt
	lda #0
	sta ntnum

	lda #0
	sta scrollx
	sta col
	sta k
	sta frame

	; tous les sprites offscreen (Y=255)
	ldx #0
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

; remplit lignes 0-2 de la nametable ntnum ($2000 ou $2400) avec band
fill_nt:
	lda ntnum
	beq @f0
	lda #$24
	bne @fh
@f0: lda #$20
@fh: sta nthigh
	; ligne 0
	lda nthigh
	sta PPU_ADDR
	lda #0
	sta PPU_ADDR
	ldx #0
@l0: lda band,x
	sta PPU_DATA
	inx
	cpx #32
	bne @l0
	; ligne 1
	lda nthigh
	sta PPU_ADDR
	lda #32
	sta PPU_ADDR
	ldx #0
@l1: lda band,x
	sta PPU_DATA
	inx
	cpx #32
	bne @l1
	; ligne 2
	lda nthigh
	sta PPU_ADDR
	lda #64
	sta PPU_ADDR
	ldx #0
@l2: lda band,x
	sta PPU_DATA
	inx
	cpx #32
	bne @l2
	rts

; écrit une colonne (3 tuiles) dans la nametable CIBLE (opposée à ntnum)
write_col:
	bit PPU_STATUS
	lda ntnum
	beq @wc1
	lda #$24
	bne @wc
@wc1: lda #$20
@wc: sta nthigh
	; ligne 0: nthigh:col
	lda nthigh
	sta PPU_ADDR
	lda col
	sta PPU_ADDR
	ldy k
	lda band,y
	sta PPU_DATA
	; ligne 1: nthigh:(col+32)
	lda nthigh
	sta PPU_ADDR
	lda col
	clc
	adc #32
	sta PPU_ADDR
	ldy k
	lda band,y
	sta PPU_DATA
	; ligne 2: nthigh:(col+64)
	lda nthigh
	sta PPU_ADDR
	lda col
	clc
	adc #64
	sta PPU_ADDR
	ldy k
	lda band,y
	sta PPU_DATA
	inc k
	lda k
	and #31
	sta k
	inc col
	lda col
	cmp #32
	bne @cok
	lda #0
	sta col
@cok:
	rts

nmi:
	pha
	txa
	pha
	tya
	pha

	inc frame
	inc nmidone

	inc scrollx

	bit PPU_STATUS
	lda scrollx
	sta PPU_SCROLL   ; X
	lda #0
	sta PPU_SCROLL   ; Y
	lda #%10000000
	sta PPU_CTRL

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
