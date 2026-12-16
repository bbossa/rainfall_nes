;*****************************************************************
; NES GAME : Rain Fall
;*****************************************************************

;*****************************************************************
; GAME MECHANIC VALUES
;*****************************************************************
RAIN_COOLDOWN_VALUE = 10
HEART_COOLDOWN_VALUE = 200
BOLT_COOLDOWN_VALUE = 250
BOTTOM_LINE = 216
START_LIVES = 5
START_BOLT = 1
MAX_SPEED_1 = 4

;*****************************************************************
; General considerations
; .segment indicates to compiler to set following instruction to be set into the specific memory area (defined in memory.cfg)
;
;         RAM areas                        ROM areas
; +---------------------------------+    +---------------------------------+ 
; |   Zero-page ($0000 - $00FF)     |    |                                 |
; +---------------------------------+    |        Lower ROM bank 16K       |
; | Stack spaces ($1000 - $01FF)    |    |         ($8000 - $BFFF)         |
; +---------------------------------+    |                                 |
; | OAM sprite data ($0200 - $02FF) +    +---------------------------------+
; +---------------------------------+    |                                 |
; | Remainder of RAM ($0300 -$07FF) |    |        Upper ROM bank 16K       |
; |                                 |    |         ($C000 - $FFFF)         |
; |                                 |    |                                 |
; +---------------------------------+    +---------------------------------+
;*****************************************************************

;*****************************************************************
; Define NES cartridge Header
;*****************************************************************

.segment "HEADER"
INES_MAPPER = 0 ; 0 = NROM
INES_MIRROR = 0 ; 0 = horizontal mirroring, 1 = vertical mirroring
INES_SRAM   = 1 ; 1 = battery backed SRAM at $6000-7FFF

.byte 'N', 'E', 'S', $1A ; ID
.byte $02 ; 16k PRG bank count
.byte $01 ; 8k CHR bank count
.byte INES_MIRROR | (INES_SRAM << 1) | ((INES_MAPPER & $f) << 4)
.byte (INES_MAPPER & %11110000)
.byte $0
.byte $1 	; 0 - NTSC, 1 - PAL
.byte $0, $0, $0, $0, $0, $0 ; padding

;*****************************************************************
; Import both the background and sprite character sets
;*****************************************************************

.segment "TILES"
.incbin "rainfall_jp.chr"

;*****************************************************************
; Define NES interrupt vectors : REQUIRED
;*****************************************************************

.segment "VECTORS"

.word nmi 		; Non-Maskable Interrupt - called when the screen has been drawn and the raster is moving to the top of the screen (also known as a vBlank)
.word reset 	; The starting point (or reset point) of your game
.word irq 		; The interrupt indicating a clock tick has occurred

;*****************************************************************
; 6502 Zero Page Memory (256 bytes)
;*****************************************************************

.segment "ZEROPAGE"

time: .res 1
lasttime: .res 1
level: .res 1
animate: .res 1
enemydata: .res 10
heardata: .res 2
boltdata: .res 1
enemycooldown: .res 1
heartcooldown: .res 1
heartcooldownvalue: .res 1
boltcooldown: .res 1
boltcooldownvalue: .res 1
temp: .res 10
bottom_line: .res 1
score: .res 3
update: .res 1
lives: .res 1
player_dead: .res 1
powerup: .res 1
powerup_cooldown: .res 1
screen_title: .res 1
flag_bolt: .res 1
shake: .res 1
flash: .res 1
raindata: .res 6
raincooldown: .res 1
enemycount: .res 1
displaylevel: .res 1
leveldata: .res 10
speeddata: .res 10
dropspeed: .res 1
pausecooldown: .res 1
pauseflag: .res 1
displaypause: .res 1
successful_inputs: .res 1
cheatactivated: .res 1
flaginput: .res 1
tmpinput: .res 1
flag_collision: .res 1
player_speed: .res 1
player_max_speed: .res 1
player_flag_move: .res 1

.segment "SAVERAM"
highscore: .res 3

;*****************************************************************
; Sprite Object Attirbute Memory Data area
; copied to VRAM in NMI routine
;*****************************************************************

.segment "OAM"
;; Reservation of 256 byte for Sprites
; Each sprites need 4 bytes (64 sprites in total) to be defined
oam: .res 256	; sprite OAM data

;*****************************************************************
; Include NES Function Library
;*****************************************************************

.include "neslib.asm"

;*****************************************************************
; Include Sound Engine and Sound Effects Data
;*****************************************************************

.segment "CODE"

; FamiStudio config.
FAMISTUDIO_CFG_PAL_SUPPORT    = 1
FAMISTUDIO_CFG_EXTERNAL       = 1
FAMISTUDIO_CFG_DPCM_SUPPORT   = 1
FAMISTUDIO_CFG_SFX_SUPPORT    = 1 
FAMISTUDIO_CFG_SFX_STREAMS    = 2
FAMISTUDIO_CFG_EQUALIZER      = 1
FAMISTUDIO_USE_VOLUME_TRACK   = 1
FAMISTUDIO_USE_PITCH_TRACK    = 1
FAMISTUDIO_USE_SLIDE_NOTES    = 1
FAMISTUDIO_USE_VIBRATO        = 1
FAMISTUDIO_USE_ARPEGGIO       = 1
FAMISTUDIO_CFG_SMOOTH_VIBRATO = 1
FAMISTUDIO_USE_RELEASE_NOTES  = 1
FAMISTUDIO_DPCM_OFF           = $e000

; CA65-specifc config.
.define FAMISTUDIO_CA65_ZP_SEGMENT   ZEROPAGE
.define FAMISTUDIO_CA65_RAM_SEGMENT  BSS
.define FAMISTUDIO_CA65_CODE_SEGMENT CODE

.include "famistudio_ca65.s"
; .include "famitone2.s"

.include "rainfall_musics.s"

.segment "ZEROPAGE"

;*****************************************************************
; Remainder of normal RAM area
;*****************************************************************

.segment "BSS"
palette: .res 32 ; current palette buffer

;*****************************************************************
; Main application entry point for starup/reset
;*****************************************************************

.segment "CODE"
.proc reset
	sei					; Disable interrupts
	cld					; Disable decimal mode

	;; Disbale video and sound during initialization to ensure no visual or audible artifact are geenrated during this phase.
	lda #$0				; Load A with value 0
	;*****************************************************************
	; PPU CONTROL
	; 7654 3210
	; VPHB SINN
	; |||| ||++ -> Base nametable address (0 = $2000; 1 = $2400; 2 = $2800; 3 = $2C00)
	; |||| |+-- -> VRAM address increment per CPU read/write of PPUDATA  (0: add 1, going across; 1: add 32, going down)
	; |||| +--- -> Sprite pattern table address for 8x8 sprites (0: $0000; 1: $1000; ignored in 8x16 mode)
	; |||+ ---- ->  Background pattern table address (0: $0000; 1: $1000)
	; ||+- ---- -> Sprite size (0: 8x8 pixels; 1: 8x16 pixels)
	; |+-- ---- -> PPU master/slave select (0: read backdrop from EXT pins; 1: output color on EXT pins) - Bit 6 of PPUCTRL should never be set on stock consoles because it may damage the PPU. 
	; +--- ---- -> Vblank NMI enable (0: off, 1: on)
	;*****************************************************************
	sta PPU_CONTROL		; disable NMI

	;*****************************************************************
	; PPU MASK
	; 7654 3210
	; BGRs bMmG
	; |||| |||+ -> Greyscale (0: normal color, 1: greyscale)
	; |||| ||+- -> 1: Show background in leftmost 8 pixels of screen, 0: Hide
	; |||| |+-- -> 1: Show sprites in leftmost 8 pixels of screen, 0: Hide
	; |||| +--- -> 1: Enable background rendering
	; |||+ ---- -> 1: Enable sprite rendering
	; ||+- ---- -> Emphasize red (green on PAL/Dendy)
	; |+-- ---- -> Emphasize green (red on PAL/Dendy)
	; +--- ---- -> Emphasize blue
	;*****************************************************************
	sta PPU_MASK		; disable rendering

	;*****************************************************************
	; APU DMC
	; 7654 3210
	; IL-- RRRR
	; ||-- ++++ -> Rate index (c.f. lower)
	; |+-- ---- -> Loop flag
	; +--- ---- -> IRQ enabled flag. If clear, the interrupt flag is cleared. 
	;
	; Rate index : 0000 NTSC PAL
	; $0 428 398
	; $1 380 354
	; $2 340 316
	; $3 320 298
	; $4 286 276
	; $5 254 236
	; $6 226 210
	; $7 214 198
	; $8 190 176
	; $9 160 148
	; $A 142 132
	; $B 128 118
	; $C 106, 98
	; $D 84 78
	; $E 72 66
	; $F 54 50
	; The rate determines for how many CPU cycles happen between changes in the output level during automatic delta-encoded sample playback.
	;*****************************************************************
	sta APU_DM_CONTROL	; disable DMC IRQ

	;; Register $4017 in write mode control the frame counter
	;; Set to $40 (64 or b01000000) -> Interupt inhibit flag cleared
	lda #$40			; Load A with value $40 (64)
	sta JOYPAD2			; disable APU frame IRQ
	
	ldx #$FF			; Load X with value $FF (255)
	txs					; Transfer X to stack pointer - Initialise stack

;*****************************************************************
; PPU STATUS flags
; 7654 3210
; |||+ ++++ -> 2C05 PPU identifier
; ||+- ---- -> Sprite overflow flag
; |+-- ---- -> Sprite 0 hit flag
; +--- ---- -> Vblank flag, cleared on read
; The vblank flag is set at the start of vblank (scanline 241, dot 1)
; If the vblank flag is not cleared by reading, it will be cleared automatically on dot 1 of the prerender scanline
;*****************************************************************
	; wait for first vBlank (i.e. the first screen has been drawn)
	bit PPU_STATUS		; Compare bit value : -> N (bit 7) is set to 1 if VBLANK
wait_vblank:
	bit PPU_STATUS		; Compare bit value : -> N (bit 7) is set to 1 if VBLANK
	bpl wait_vblank		; Branch if Positive (Bit 7 equal to 0) -> in case of VBLANK the code continue.

; clear all RAM to 0
	lda #0				; Load A with 0
	ldx #0				; Load X with 0
clear_ram:
	sta $0000,x			; Store value of A (0) into Adress $0000 (0) + X
	sta $0100,x			; Store value of A (0) into Adress $0100 (256) + X
	sta $0200,x			; Store value of A (0) into Adress $0200 (512) + X
	sta $0300,x			; Store value of A (0) into Adress $0300 (768) + X
	sta $0400,x			; Store value of A (0) into Adress $0400 (1024) + X
	sta $0500,x			; Store value of A (0) into Adress $0500 (1024) + X
	sta $0600,x			; Store value of A (0) into Adress $0600 (1280) + X
	sta $0700,x			; Store value of A (0) into Adress $0700 (1792) + X
	inx					; Increment X
	bne clear_ram		; branch on not equal (Bit 6 clear) (loop till X is equal to 0. When INX set X to 0, bit 6 is set and branch stop)

	; PLace all sprites offscreen
	; OAM contains all 64 sprites. Each sprites need 4 bytes. The first byte control the Y position. At 255 sprites is off screen
	; Sprites uses 4 bytes :
	; Byte 0 : Y position (Y of the top left corner of the 8x8 tile).Due to scan line usage, draw at Y+1. Rrange 239-255 is offscreen. 255 is usually used to defined unused sprites
	; Byte 1 : index number of the tiles patterns
	; byte 2 : Sprite attributes. Bits 0-1 defines palette. Bit 5 defines if draw in front of the BG (0) or behind (1). Bit 6 flip horizontally the sprite. Bit 7 flip vertically the sprite
	; Byte 3 : X position  (top left corner of the 8x8 tiles)
	lda #255			; Load A with 255 
	ldx #0				; Load X with 0
clear_oam:
	sta oam,x			; Store A with value $FF at oam adress + X
	inx					; Increment X
	inx					; Increment X
	inx					; Increment X
	inx					; Increment X (+4 each loop)
	bne clear_oam 		; branch on not equal (zero clear) (loop till X is equal to 0)

; wait for second vBlank (refer to first vBlank loop)
wait_vblank2:
	bit PPU_STATUS		; Compare bit value --> here check bit 7 & 6 of PPU STATUS
	bpl wait_vblank2	; Branch if Positive (loop if bit 7 is equal to 0)

	; NES is initialized and ready to begin
	; - enable the NMI for graphical updates and jump to our main program
	lda #%10001000
	sta PPU_CONTROL

	; Jump to main loop
	jmp main
.endproc

;*****************************************************************
; NMI Routine - called every vBlank
;*****************************************************************

.segment "CODE"

gameovertext:
	.byte $28,$F4,$C3,' ',$A7,$F4,$27,$F4,0	; JP: ゲーム オーバー (espace=$20, point=$2F)

leveltext:
	.byte $AF,$B5,$F4,$1F,' ',0		; JP: ステージ (espace=$20)

pausetext:
	.byte $26,$F4,$3B,0		; JP: ポーズ (ポ=$26, ズ=$3B, ー=$F4)

.proc nmi
	; save registers (to prevent corruption)
	pha		; Push A to stack
	txa		; Transfer X to A
	pha		; Push A to stack (X)
	tya		; Transfert Y to A
	pha		; Push A to stack (Y)

	; incrememt our time tick counter
	inc time

	lda nmi_ready
	;; BNE :+ (Branch Not Equal - If the bit 1 (Z) is not set then jump to next unlabbeled section (:+))
	;; If nmi_ready is not equal to 0, skip the following instruction : jmp ppu_update_end, otherwise perform the instruction
	bne :+ ; nmi_ready == 0 not ready to update PPU
		jmp ppu_update_end
	:

	;; Compare A (which contains nmi_ready) to 2. If not, jump to 'cont_render section'
	cmp #2 ; nmi_ready == 2 turns rendering off
	bne cont_render

	;; This part is only run if nmi_ready is equal to 2
	lda #%00000000			; Load 0 in decimal (PPU mask)
	sta PPU_MASK			; Set PPU mask to 0
	ldx #0					; Set X to 0
	stx nmi_ready			; Set nm_ready to 0
	jmp ppu_update_end		; jump to end update section

	;; This section is run only if nmi_ready is not equal to 0 or equal to 2 (usually 1)
cont_render:
	; transfer sprite OAM data using DMA
	ldx #0						; Set 0 to X
	stx PPU_SPRRAM_ADDRESS		; Set PPPU SRAM address to X (0)
	lda #>oam					; TBD
	sta SPRITE_DMA				; Store A to this adress

	; transfer current palette to PPU
	lda #%10001000 				; set horizontal nametable increment (PPU mask TBD)
	sta PPU_CONTROL				; Set PPU Control with previous byte
	lda PPU_STATUS				; Get PPU Status (latch)
	; set PPU address to $3F00
	lda #$3F 					; higher adress value with A
	sta PPU_VRAM_ADDRESS2		; Set higher adress value
	stx PPU_VRAM_ADDRESS2		; Set lower adress value with X (previously set to 0)

	; transfer the 32 bytes to VRAM
	ldx #0 						; Set 0 to X (could be remove)
loop:
	lda palette, x				; Store A with adresse palette + X
	sta PPU_VRAM_IO				; Store into PPU_VRAM_Adress
	inx							; increment X
	cpx #32						; Compare to 32 (is lower than 32, C and Z flag will be set to 0)
	bcc loop					; Branch on Carry Clear - Jump to loop section until Carry Flag (C) is set (when X is equal or hiher than 32)

	lda #%00000001 ; has the score updated?
	bit update
	beq @skipscore
		jsr display_score ; display score
@skipscore:

	lda #%00000010 ; has the high score updated?
	bit update
	beq @skiphighscore
		jsr display_highscore ; display high score
		lda #%11111101 ; reset high score update flag
		and update
		sta update
@skiphighscore:

	lda #%00000100 ; display the players lives
	bit update
	beq @skiplives
		jsr display_lives
		lda #%11111011
		and update
		sta update
@skiplives:
	lda #%00001000 ; does the game over message need to be displayed?
	bit update
	beq @skipgameover
		vram_set_address (NAME_TABLE_0_ADDRESS + 14 * 32 + 12)
		assign_16i text_address, gameovertext
		jsr write_text
		lda #%11110111 ; reset game over message update flag
		and update
		sta update
@skipgameover:
	lda #%00010000 ; display power up
	bit update
	beq @skippowerup
		jsr display_powerup
		lda #%11101111
		and update
		sta update
@skippowerup:

lda #%00100000 ; does the level message need to be displayed?
	bit update
	beq @skipdisplaylevel
		vram_set_address (NAME_TABLE_0_ADDRESS + 14 * 32 + 12)
		assign_16i text_address, leveltext
		jsr write_text
		lda level ; transform each decimal digit of the level
		jsr dec99_to_bytes
		stx temp
		sta temp+1
		lda temp
		clc
		adc #48
		sta PPU_VRAM_IO 
		lda temp+1
		clc
		adc #48
		sta PPU_VRAM_IO 
		lda #%11011111 ; reset level message update flag
		and update
		sta update
@skipdisplaylevel:
	lda #%01000000 ; does the level message need to be removed?
	bit update
	beq @skipremovedisplaylevel
		vram_set_address (NAME_TABLE_0_ADDRESS + 14 * 32 + 12)
		ldx #0
		lda #0
		:
			sta PPU_VRAM_IO 
			inx
			cpx #18
			bne :-

		lda #%10111111 ; reset level message update flag
		and update
		sta update
@skipremovedisplaylevel:
	lda #%10000000 ; pause
	bit update
	beq @skippausedisplay
		lda pauseflag
		beq :+
		vram_set_address (NAME_TABLE_0_ADDRESS + 11*32 + 14)
		assign_16i text_address, pausetext
		jsr write_text
		lda #%01111111 ; reset game over message update flag
		and update
		sta update
		jmp @skippausedisplay
		:
		vram_set_address (NAME_TABLE_0_ADDRESS + 11*32 + 14)
		ldx #0
		lda #0
		:
			sta PPU_VRAM_IO
			inx
			cpx #10
			bne :-
		lda #%01111111 ; reset game over message update flag
		and update
		sta update

@skippausedisplay:

	lda #%11111110 ; reset score update flag
	and update
	sta update

	; write current scroll and control settings
	lda shake ; shake the screen from side to side?
	beq :+
		dec shake
		and #%1
		asl a
		asl a
	:

	; Disable scrolling
	;lda #0
	sta PPU_VRAM_ADDRESS1
	sta PPU_VRAM_ADDRESS1

	lda ppu_ctl0
	sta PPU_CONTROL
	lda ppu_ctl1
	sta PPU_MASK

	; call famistudio play routine
	jsr famistudio_update
	; jsr FamiToneUpdate


	; flag PPU update complete
	ldx #0						; Set X to 0
	stx nmi_ready				; Set nmi_ready to 0

ppu_update_end:

	; restore registers and return
	pla		; Pull A from stack (Y)
	tay		; Transfert A to Y 
	pla		; Pull A from stack (X)
	tax		; Transfert A to X
	pla		; Pull A from stack
	rti		; Return from this subroutine caused by an interrupt
.endproc

;*****************************************************************
; IRQ Clock Interrupt Routine
;*****************************************************************

.segment "CODE"
irq:
	rti		; Return from this subroutine caused by an interrupt

;*****************************************************************
; Main application logic section includes the game loop
;*****************************************************************
 .segment "CODE"
 .proc main
 	; main application - rendering is currently off

	jsr init_value

	; Init music
	lda #0											; PAL : 0 ; NTSC for any other value
	ldx #.lobyte(music_data_rainfall_credit)
	ldy #.hibyte(music_data_rainfall_credit)
	jsr famistudio_init
	; jsr FamiToneInit
 	

	; initialize palette table
 	ldx #0					; Load X with 0
paletteloop:
	lda default_palette, x	; Load A with adress default_palette + X
	sta palette, x			; Store A in adress palette + X
	inx						; Increment X
	cpx #32					; Compare with value 32
	bcc paletteloop			; Branch on Carry Clear - If X is lower than 32, the Carry flag is not set, branch occurs.

resetgame:
	; Reset game
	jsr reset_game
	lda player_dead
	cmp #1
	jmp titleloop

credit:
	jsr credit_loop
	jmp resetgame

titleloop:
	jsr title_loop

mainloop:
	; Load current time (based on number of drame displayed - 60 for NTSC and 50 for PAL)
	lda time

	; ensure the time has actually changed
	cmp lasttime		; CMP withn returne zero flag set if last time equal time, carry flag is set if time is greater or equal to lasttime, zero bit is set if time is lower than lasttime
	beq mainloop		; Branch on Equal - If the zero flag is set, BEQ branches -> till time equal lastime, branch.

	; time has changed update the lasttime value
	sta lasttime		; Copyr current time to lasttime

	lda lives
	bne @notgameover
	lda player_dead
	cmp #1
	bcc @notgameover
	cmp #160 ; we have waited long enough, jump back to the title screen 
	beq credit
	cmp #20
	bne @notgameoversetup
	lda #%00001000 ; signal to display Game Over message
	ora update
	sta update
	; ensure our changes are rendered
 	lda #1
 	sta nmi_ready
@notgameoversetup:
	inc player_dead
	lda #1
 	sta nmi_ready
	jmp mainloop
@notgameover:

	; Check user input
	jsr player_actions

	lda pauseflag
	cmp #0
	bne @skippause

	; Game loop
	jsr game_loop

@skippause:

	; display pause
	lda pauseflag
	cmp #1
	bne @notdisplaypause
	lda displaypause
	cmp #0
	bne :+
		; display pause
		lda #1
		sta displaypause
		lda #%10000000 ; signal to display pause message
		ora update
		sta update
	:
	; Return to main menu if select is pressed
	lda gamepad				; Load A with gamepad input ()
	and #PAD_SELECT   
	bne resetgame

@notdisplaypause:
	lda pauseflag
	bne @skipremovepause
	lda displaypause
	beq :+
		lda #0
		sta displaypause
		lda #%10000000 ; signal to display pause message
		ora update
		sta update
	:
@skipremovepause:


	lda displaylevel
	beq @nodisplaylevelcountdown
		dec displaylevel
		bne @nodisplaylevelcountdown
		lda #%01000000 ; signal to erase level message
		ora update
		sta update
	@nodisplaylevelcountdown:

	; ensure our changes are rendered
 	lda #1
 	sta nmi_ready

	lda flash
	beq @noflash
		dec flash
		lda palette
		cmp #$0f
		bne @noflash
			lda #$30
			sta palette
			sta palette+16
			jmp mainloop
@noflash:
	lda #$f
	sta palette
	sta palette+16

 	jmp mainloop

	; Main loop
	jmp mainloop

 .endproc

;*****************************************************************
; Check for the game controller, move the player
;*****************************************************************
.segment "CODE"
.proc player_actions
	; decrease counter
	lda powerup_cooldown
	cmp #0					; Compare with 0
	beq :+
		dec powerup_cooldown
	:
	lda pausecooldown
	cmp #0
	beq :+
		dec pausecooldown
	:

	lda #0
	sta player_flag_move

	lda flag_bolt
	beq @continue

	cmp #1 ; player flagged as dead, set initial shape
	bne @nextstep
	ldx #0 ; set 1st explosion pattern
	lda #%00000011 ; select 4th palette
	sta oam+2
	sta oam+6
	sta oam+10
	sta oam+14
	sta oam+18
	sta oam+22
	
@nextstep:
	inc flag_bolt
	cmp #40
	bne @continue
	ldx #0 
	lda #%00000000 ; select 1st palette
	sta oam+2
	sta oam+6
	sta oam+10
	sta oam+14
	sta oam+18
	sta oam+22
	lda #0
	sta flag_bolt


@continue:
	; Poll gamepad
	jsr gamepad_poll

	lda gamepad 				; Load A with Pad A buttons status
	and #PAD_L 					; AND with mask PAD_L (does left pressed)
	beq not_gamepad_left		; Branch if Equal - zero flag is set -> means left not pressed
		lda pauseflag
		bne not_gamepad_left
		; game pad has been pressed left
		lda #1
		sta player_flag_move

		lda player_speed
		inc player_speed
		cmp player_max_speed
		bmi :+
			lda player_max_speed
			sta player_speed
		:

		lda oam + 3 			; get current x of cloud (sprite 0 - byte 3)
		; cmp #0 					; Comparison with 0 (mean cloud touch the left border)
		; beq not_gamepad_left	; Branch if equal - Zero flag is set -> comparison is true don't move
		; subtract 4 from the ship position
		sec 					; Set the carry flag to one.
		sbc player_speed					; Subtract with Carry A,Z,C,N = A-M-(1-C)
		; update the six sprites that make up the cloud
		; S1 S2 S3
		; S4 S5 S6
		sta oam + 3 			; sprite 1
		sta oam + 15 			; sprite 4
		clc 					; Set the carry flag to zero.
		adc #8 					; Add 8 (position of S2 / S5)
		sta oam + 7 			; sprite 2
		sta oam + 19 			; sprite 5
		clc 					; Set the carry flag to zero.
		adc #8 					; Add 8 (position of S2 / S5)
		sta oam + 11 			; sprite 3
		sta oam + 23 			; sprite 6
		
not_gamepad_left:
	lda gamepad
	and #PAD_R
	beq not_gamepad_right
		lda pauseflag
		bne not_gamepad_right
		; gamepad has been pressed right
		lda #1
		sta player_flag_move

		lda player_speed
		inc player_speed
		cmp player_max_speed
		bmi :+
			lda player_max_speed
			sta player_speed
		:
		lda oam + 3 			; get current X of cloud
		clc 					; Set the carry flag to zero.
		adc player_speed					; Add with carry
		; update the six sprites that make up the cloud
		sta oam + 3 			; sprite 1
		sta oam + 15 			; sprite 4

		clc 					; Set the carry flag to zero.
		adc #8 					; Add with carry
		sta oam + 7 			; sprite 2
		sta oam + 19 			; sprite 5
		
		clc 					; Set the carry flag to zero.
		adc #8 					; Add with carry
		sta oam + 11 			; sprite 3
		sta oam + 23			; sprite 6


not_gamepad_right:
	lda gamepad
	and #PAD_A
	beq not_gamepad_a
		lda pauseflag
		bne not_gamepad_a
		; gamepad A button has been pressed
		lda powerup_cooldown
		cmp #0					; Compare with 0
		bne not_gamepad_a					
		lda powerup
		cmp #0
		beq not_gamepad_a					
		; Powerup can be used
		lda #50
		sta powerup_cooldown
		; clean all sprites except player
		jsr strike_objects
		lda #1
		sta flag_bolt

		lda #32
		sta flash
		sta shake

		; decrease number of powerup
		dec powerup
		lda #%00010000 ; set flag so the current lives will be displayed
		ora update
		sta update
not_gamepad_a:

	lda gamepad
	and #PAD_START
	beq not_gamepad_start
	; gamepad start button has been pressed
	lda screen_title
	cmp #0
	bne not_gamepad_start
	; start pressed during game
	lda pausecooldown
	cmp #0
	bne not_gamepad_start
	; Start not pressed during last call
	; Start new timer
	lda #16
	sta pausecooldown
	; switch pause flag
	lda pauseflag
	eor #%00000001
	sta pauseflag



not_gamepad_start:
	lda player_flag_move
	bne :+
		lda #0
		sta player_speed
	:
	rts
.endproc

.segment "CODE"
.proc game_loop
	; Spawn and move ennemies
	jsr spawn_enemies
	jsr move_enemies

	; Spawn and move powerup
	jsr spawn_heart
	jsr move_heart
	jsr spawn_bolt
	jsr move_bolt

	; spawn and move rain
	jsr spawn_rain
	jsr move_rain

	rts
.endproc

.segment "CODE"
.proc reset_game
	jsr clear_sprites
	lda #1
	sta screen_title
	lda #0
	sta flag_bolt
	sta pauseflag
	sta displaypause

	; Draw the title screen
	jsr display_title_screen

	; Set game settings (TBD)
	lda #VBLANK_NMI|BG_0000|OBJ_1000		; Should be complex number via combinaison of different mask (or)
	sta ppu_ctl0
	lda #BG_ON|OBJ_ON
	sta ppu_ctl1

	; Wait until the screen has been drawn
	jsr ppu_update

	; Load song 0
	lda #0
	jsr play_music

	rts
.endproc

.segment "CODE"
.proc title_loop
@titleloop:
	; spawn and move rain
	jsr spawn_rain
	jsr move_rain

	; ensure our changes are rendered
 	lda #1
 	sta nmi_ready

	; reset konami fail code
	lda successful_inputs
	bpl :+
		dec successful_inputs
		cmp #$EF
		bne :+
		lda #0
		sta successful_inputs
	:

	; Poll gamepad
	jsr gamepad_poll
	jsr check_konami_code

	; Check if user want to reset highscore
	lda gamepad
	cmp #%00100110
	bne :+
		jsr reset_highscore
	:
	;; Game pad is store as:
	;	7654 3210
	;   Right - Left - Down - Up - Start - Select - B - A
	lda pausecooldown
	cmp #0
	beq :+
		dec pausecooldown
		jmp @titleloop
	:

	lda gamepad				; Load A with gamepad input ()
	and #PAD_START   	; i.e. AND #%00001001
	beq @titleloop			; Branch on Equal - Branch is zero flag is set - If A or Start is not pressed, then result is 0 (any other button can be pressed)

	; set our random seed based on the time counter since the splash screen was displayed
	jsr init_game
	jsr strike_objects

	jsr setup_level			; Setup level

	; Set screen flag title to 0
	lda #$00
	sta screen_title 

	; draw the game screen
	jsr display_game_screen

	; display the player's cloud
	jsr display_player

	lda #64
	sta displaylevel
	lda #%00100001 ; set flag so the current score and level will be displayed
	ora update
	sta update
	
	; Draw sprites
	jsr ppu_update

	rts
.endproc

.segment "CODE"
.proc reset_highscore
	lda #0
	sta highscore
	sta highscore + 1
	sta highscore + 2

	rts
.endproc

.segment "CODE"
.proc credit_loop

	; Remove all sprites
	jsr clear_sprites

	; Reset player death
	lda #0
	sta player_dead

	; stop music
	jsr famistudio_music_stop

	; Load song 0 - Credit
	lda #0
	jsr play_music

	; Display Credit
	jsr display_credit

@creditloop:
	; spawn and move rain
	jsr spawn_rain
	jsr move_rain

	; ensure our changes are rendered
 	lda #1
 	sta nmi_ready

	jsr gamepad_poll
	lda gamepad				; Load A with gamepad input ()
	and #PAD_A|PAD_START
	beq @creditloop	

	lda #16
	sta pausecooldown

	rts
.endproc

.segment "CODE"
konami_code:
	;      U   U   D   D   L   R   L   R   B   A
	.byte $10,$10,$20,$20,$40,$80,$40,$80,$02,$01

.proc check_konami_code
	; Only during title
	lda screen_title
	beq @end

	ldy successful_inputs
	bmi @end

	lda gamepad
	beq @end

	; if flaginput = 0 -> first press of button
	lda flaginput
	bne @end ; flag input not equal to 0 -> skip
	lda #1
	sta flaginput

	lda gamepad
	cmp konami_code, y
	beq @continue
	lda #$FF
	sta successful_inputs
	jmp @end
@continue:
	iny
	sty successful_inputs
	cpy #$0A
	bcc @end
	lda #1
	sta cheatactivated

@end:
	rts
.endproc

.segment "CODE"
.proc init_value
	lda #0

	sta player_flag_move
	sta player_speed

	sta pausecooldown
	sta pauseflag
	sta displaypause

	sta successful_inputs
	sta cheatactivated
	sta flaginput
	sta tmpinput

	lda #MAX_SPEED_1
	sta player_max_speed


	; Init with fixed seed
	lda #$28				; Load A 
	sta SEED0				; Store time value inbto first seed
	lda #$03
	sta SEED0+1				; Store into high byte of seed0
	jsr randomize			; Call randomize routine
	sbc #$03				; Substract with carry
	sta SEED2   			; Store into seed2
	jsr randomize			; Call randomize routine
	sbc #$28				; subtract wih carry
	sta SEED2+1				; Store into high byte of seed2

	; init table
	lda #RAIN_COOLDOWN_VALUE
	sta raincooldown

	lda #HEART_COOLDOWN_VALUE
	sta heartcooldownvalue

	lda #BOLT_COOLDOWN_VALUE
	sta boltcooldownvalue

	; Set botom line Y
	lda #BOTTOM_LINE
	sta bottom_line

	; init level data table
	lda #10
	sta leveldata
	lda #11
	sta leveldata+1
	lda #12
	sta leveldata+2
	lda #15
	sta leveldata+3
	lda #21
	sta leveldata+4
	lda #30
	sta leveldata+5
	lda #48
	sta leveldata+6
	lda #82
	sta leveldata+7
	lda #143
	sta leveldata+8
	lda #$FF
	sta leveldata+9

	; init speed table
	lda #1
	sta speeddata
	sta speeddata+1
	sta speeddata+2
	sta speeddata+3
	lda #2
	sta speeddata+4
	sta speeddata+5
	sta speeddata+6
	sta speeddata+7
	lda #3
	sta speeddata+8
	sta speeddata+9
	rts
.endproc

.segment "CODE"
.proc init_game
	lda time				; Load A with value of time
	sta SEED0				; Store time value inbto first seed
	lda time+1				; Get higher byte
	sta SEED0+1				; Store into high byte of seed0
	jsr randomize			; Call randomize routine
	sbc time+1				; Substract with carry
	sta SEED2   			; Store into seed2
	jsr randomize			; Call randomize routine
	sbc time				; subtract wih carry
	sta SEED2+1				; Store into high byte of seed2

	; set up ready for a new game
	lda #1					; Load A with value 1
	sta level				; Store into level (level 1 for difficulty)

	lda #0 ; reset the player's score
	sta score
	sta score+1
	sta score+2

	lda #START_LIVES ; set the players starting lives
	sta lives
	lda #START_BOLT ; set player starting power up
	sta powerup
	; Cheat code
	lda cheatactivated
	beq :+
		lda #8
		sta lives
		lda #9
		sta powerup
	:
	lda #0 ; reset our player_dead flag
	sta player_dead

	lda #RAIN_COOLDOWN_VALUE
	sta raincooldown

	; set new cooldown for start to prevent pausing at begining
	lda #16
	sta pausecooldown
.endproc

;*********************************************************
; Play a music track
; a = number of the music track to play
;*********************************************************/
.segment "CODE"

.proc play_music
	sta temp+9 ; save music track number
	tya ; save current register values
	pha
	txa
	pha

	lda temp+9 ; get music track to play
	jsr famistudio_music_play
	; jsr FamiToneMusicPlay

	pla ; restore register values
	tax
	pla
	tay
	rts
.endproc


;*****************************************************************
; Get setup for a new level
;*****************************************************************
.segment "CODE"

.proc setup_level 
	; CLear enmy data
	lda #0 				; Load A with 0
	sta enemycount
	ldx #0				; Load X with 0
@loop:
	sta enemydata,x		; Set 0 to enemy list (10 byte, one per enemy)
	inx					; Increment X
	cpx #10				; Compare to 10
	bne @loop			; Branch if Not Equal - If zero flag flag is clear branch -> CPX return zero flag set until X equal 10

	; set initial enemy cool down
	lda #50 			; Load A with 50 (time before to pop a new ennemy) (~1s)
	sta enemycooldown	; Store into cooldown adress

	; Clear powerup data (heart)
	lda #0				; Load A with 0
	ldx #0				; Load X with 0
@loop1:
	sta heardata,x		; Set 0 to heart list (3 byte, one per heart)
	inx					; Increment X
	cpx #2				; Branch if Not Equal - If zero flag flag is clear branch -> CPX return zero flag set until X equal 2
	bne @loop1

	; set initial heart powerup cooldown
	lda heartcooldownvalue
	sta heartcooldown

	; Clear powerup data (bolt)
	lda #0				; Load A with 0
	ldx #0				; Load X with 0
@loop2:
	sta boltdata,x		; Set 0 to heart list (2 byte, one per heart)
	inx					; Increment X
	cpx #1				; Branch if Not Equal - If zero flag flag is clear branch -> CPX return zero flag set until X equal 1
	bne @loop2

	; set initial bolt powerup cooldown
	lda boltcooldownvalue
	sta boltcooldown

; Clear rain
	lda #0				; Load A with 0
	ldx #0				; Load X with 0
@loop3:
	sta raindata,x		; Set 0 to heart list (2 byte, one per heart)
	inx					; Increment X
	cpx #5				; Branch if Not Equal - If zero flag flag is clear branch -> CPX return zero flag set until X equal 1
	bne @loop3

	lda #10
	sta raincooldown

	; set powerup cooldown
	lda #50
	sta powerup_cooldown

	rts					; exit subroutine			
.endproc

;*****************************************************************
; Spawn ennemies
;*****************************************************************
.segment "CODE"

.proc spawn_enemies
	; Check if an ennemy can pop
	ldx enemycooldown 		; Load X with ennemy cooldown value
	dex						; Decrement X
	stx enemycooldown		; Store ennemy cooldown wit new value
	cpx #0					; Compare with 0
	beq :+					; Branch on equal - If zero flag is set branch - CPX return a zero flag when X equal 0 -> skip rts instruction
		rts					; Exit subroutine - not yet
	:

	; Spawn an ennemy based on psuedo RNG
	ldx #1 					; Load X with 1
	stx enemycooldown		; Store it into enemy cooldown -> to rpevent an error for the next call of this subroutine (next call will decrease cooldown by 1)

	lda level 				; Load A with current level
	clc						; Clear Carry flag
	adc #1 					; Add with Carry - increment by 1 the level
	asl						; Arithmetic Shift Left : A = A << 1 - bit 7 of old A is set to C and new byte 0 of A is clear
	asl						; Arithmetic Shift Left : A = A << 1 - bit 7 of old A is set to C and new byte 0 of A is clear
	; +--> Result A is multiply by 4
	sta temp 				; Store A into temp adress - save our value
	jsr rand 				; Call rand routine - get next random value
	tay 					; transfer A into Y
	cpy temp				; Compare Y with temp (i.e. (lvl +1 ) * 4)
	; continue if random value less than our calculated value
	bcc :+ 					; Branch if Carry Clear - CPY set carry flag is Y >= M. If random value is less than our difficulty value an ennemy pop, other xise exit
		rts					; exit
	:

	; An ennemy pop - Reset cooldown value to intial value
	ldx #20 				; Load A with 20 - set new cool down period
	stx enemycooldown		; Store A into cooldown adress
	
	; Check if an ennemy can be displayed (max 10 ennemy on screen)
	ldy #0 					; Load Y with 0 - counter of enemy list

@loop:
	lda enemydata,y			; Load A with ennemy Y
	beq :+					; Branch on equal - If zero flag is set branch - Zero flag means ennmy is available (zero value). :+ means branch to next unlabeled tag
	iny 					; increment counter
	cpy #10					; Compare to 10 - max ennemy list
	bne @loop				; Branch if Not Equal - If zero flag flag is clear branch -> Y equal 10
		; did not find an enemy to use
		rts					; After the loop if no enenmy is available, exit
	:

	; mark the enemy as in use
	lda #1					; Load A with 1
	sta enemydata,y			; Store into ennemy byte

	; calculate first sprite oam position
	; Each enemy use 4 sprites (4 bytes eache). We must defines the first index of sprites in OAM based on enemy index:
	; Ennemy 0: 0
	; Ennemy 1: 16
	; ennemy 2: 32
	; ...
	; position on ennemy n: n * 16
	tya						; Transfert Y to A - Get current ennemy index
	; multiply by 16
	asl 					; Arithmetic Shift Left : A = A << 1 - bit 7 of old A is set to C and new byte 0 of A is clear (x2)
	asl						; Arithmetic Shift Left : A = A << 1 - bit 7 of old A is set to C and new byte 0 of A is clear (x2) (-> x4) 
	asl						; Arithmetic Shift Left : A = A << 1 - bit 7 of old A is set to C and new byte 0 of A is clear (x2) (-> x8)
	asl						; Arithmetic Shift Left : A = A << 1 - bit 7 of old A is set to C and new byte 0 of A is clear (x2) (-> x16)

	; The first 6 sprites are used by the player cloud. Each sprites takes 4 bytes. The position is then shifted by 24 (6 x 4)
	; Ennemy 0 -> position 24 in OAM; Ennemy 1 -> position 36 ...
	clc						; Clear Carry flag
	adc #24 				; Add with Carry - shift OAM position by 24
	tax						; Transfert A to X

	; now setup the enemy sprite
	; set the Y position (byte 0) of all four parts of the player ship
	lda #0					; Load A with 0 (top position Y)
	sta oam,x				; Sprite 1
	sta oam+4,x				; Sprite 2
	lda #8					; Load A with 8 (bottom line of sprites)
	sta oam+8,x				; sprite 3
	sta oam+12,x			; sprite 4
	
	; set the index number (byte 1) of the sprite pattern
	lda #6 					; Set Sprite index (6 in CHR)
	sta oam+1,x				; Sprite 1	
	clc						; Carry clear
	adc #1					; Add with Carry (+1)
	sta oam+5,x				; Sprite 2
	clc						; Carry clear
	adc #1					; Add with Carry (+1)
	sta oam+9,x				; Sprite 3
	clc						; Carry clear
	adc #1					; Add with Carry (+1)
	sta oam+13,x			; Sprite 4
	
	; set the sprite attributes (byte 2)
	lda #%00000001			; Load A with 00000001 mask (palette 1)
	sta oam+2,x				; Sprite 1
	sta oam+6,x				; Sprite 2
	sta oam+10,x			; Sprite 3
	sta oam+14,x			; Sprite 4

	; set the X position (byte 3)  of all four parts of the player ship
	jsr rand				; Call Random routine
	and #%11110000			; AND to get only higher bits
	clc						; Carry clear
	adc #48					; Add with carry (+48)
	sta oam+3,x				; Sprite 1
	sta oam+11,x			; Sprite 3
	clc						; Carry clear
	adc #8					; Add with carry (+8)
	sta oam+7,x				; Sprite 2
	sta oam+15,x			; Sprite 4

	rts						; Exit
.endproc

;*****************************************************************
; Move ennemies downward
;*****************************************************************
.segment "CODE"

.proc move_enemies

	; setup speed
	ldx level
	dex
	lda speeddata,x
	sta dropspeed

	ldy #0				; Load Y with 0
	lda #0				; Load X with 0
@loop:
	lda enemydata,y		; Get ennemy Y in list
	beq @skip			; Branch on Equal - Branch if zero flag is set - if ennemy is not used branch to skip

	; enemy is on screen
	; calculate first sprite oam position
	tya					; Transfert Y to A
	; Compute OAM index (index x 16)
	asl 				; Arithmetic Shift Left : A = A << 1 - bit 7 of old A is set to C and new byte 0 of A is clear (x2)
	asl					; Arithmetic Shift Left : A = A << 1 - bit 7 of old A is set to C and new byte 0 of A is clear (x2)
	asl					; Arithmetic Shift Left : A = A << 1 - bit 7 of old A is set to C and new byte 0 of A is clear (x2)
	asl					; Arithmetic Shift Left : A = A << 1 - bit 7 of old A is set to C and new byte 0 of A is clear (x2)
	clc					; Clear Carry flag
	adc #24 			; Add with Carry (+24) - shift OAM position already used by player cloud
	tax					; Transfert A to X

	; Get current Y position
	lda oam,x 			; Load A with enemy Y
	clc					; Clear Carry flag
	adc dropspeed		; Add with carry (+1)
	cmp bottom_line			; Compare with bottom virtual line position
	bcc @nohitbottom	; Branch on Carry Clear - Till position is lower than virtual bottom line, the carry flag is not set
	; has reached the ground
	lda #255			; Load A with 255 (this specific psoition indicate that sprite is not in use)
	sta oam,x 			; Store new Y position to sprite (hide all sprites)
	sta oam+4,x			; sprite 2
	sta oam+8,x			; sprite 3
	sta oam+12,x		; sprite 4

	; clear the enemies in use flag
	lda #0 				; Load A with 0
	sta enemydata,y		; Set use flag

	; remove one life
	jsr remove_life

	jmp @skip			; skip next part

	@nohitbottom:
	; save the new Y position
	sta oam,x 			; Sprite 1
	sta oam+4,x			; sprite 2
	clc					; Clear Carry flag
	adc #8				; Add 8
	sta oam+8,x			; sprite 3
	sta oam+12,x		; sprite 4

	; Detection with player
	lda #%00000001
	sta flag_collision
	jsr check_player_collision

@skip:
	iny 				; Increment Y goto to next enemy
	cpy #10				; Compare Y with 10
	bne @loop			; Branch Not Equal - Branch if zero flag is not set. Till Y < 10, loop

	rts					; exit
.endproc

.segment "CODE"
.proc check_player_collision
	; Save A, X & Y
	pha
	txa
	pha
	tya
	pha

	; setup for collision detection with player
	lda oam ; get cloud Y position
	clc
	adc #5
	sta cy1
	lda oam+3 ; get cloud x position
	sta cx1
	lda #9 ; cloud is 16 pixel height 
	sta ch1
	lda #24 ; bullet is 24 pixel wide
	sta cw1

	; Check player collision

	lda oam,x ; get enemy y position
	clc
	adc #1
	sta cy2
	lda oam+3,x ; get enemy x position
	clc
	adc #3
	sta cx2
	lda #10 ; set enemy width
	sta cw2
	lda #17 ; set enemy height
	sta ch2
	jsr collision_test
	bcc @skip
	jsr player_hit


@skip:
	; check middle and right sprites on border
	lda cx1
	cmp #247
	bcc @noborder1
		lda #0
		sta cx1
		lda oam + 7
		clc
		adc #16 	; 2 sprites width
		sta cw1
		jsr collision_test
		bcc @end
		jsr player_hit
		jmp @end
@noborder1:

	; Check case right sprites on border
	lda cx1
	cmp #239
	bcc @noborder2
		lda #0
		sta cx1
		lda oam + 11
		clc
		adc #8 	; 1 sprite width
		sta cw1
		jsr collision_test
		bcc @end
		jsr player_hit
		jmp @end
@noborder2:

@end:

	; Retrive last value
	pla
	tay
	pla
	tax
	pla

	rts
.endproc

.segment "CODE"
.proc player_hit
	; Player hit ennemy
	lda #$ff
	sta oam,x ; erase enemy
	sta oam+4,x
	sta oam+8,x
	sta oam+12,x

	lda #%00000001
	bit flag_collision
	beq @notdrop
		lda #0 ; clear enemy's data flag
		sta enemydata,y

		lda level
		jsr add_score

		jsr add_level

@notdrop:
	lda #%00000010
	bit flag_collision
	beq @notheart
		lda #0 ; clear enemy's data flag
		sta heardata,y
		jsr add_life
@notheart:
	lda #%00000100
	bit flag_collision
	beq @notbolt
		lda #0 ; clear enemy's data flag
		sta boltdata,y
		jsr add_powerup
@notbolt:

	; reset collision flag
	lda #0
	sta flag_collision

	rts
.endproc

.segment "CODE"
.proc add_powerup
	lda powerup
	cmp #9
	bpl :+
		inc powerup ; decrease our lives counter
		lda #%00010000 ; set flag so the current lives will be displayed
		ora update
		sta update
	:
.endproc

.segment "CODE"
.proc add_life
	lda lives
	cmp #8
	bpl :+
		inc lives ; decrease our lives counter
		lda #%00000100 ; set flag so the current lives will be displayed
		ora update
		sta update
	:

	rts
.endproc

.segment "CODE"
.proc remove_life
	dec lives ; decrease our lives counter
	lda #%00000100 ; set flag so the current lives will be displayed
	ora update
	sta update
	lda lives
	cmp #0
	bne :+
		lda #1
		sta player_dead
	:

	rts
.endproc

.segment "CODE"
.proc add_level
	inc enemycount
	ldx level
	dex
	lda leveldata,x
	cmp enemycount
	bne @notlevelup
	lda #0
	sta enemycount
	lda #10
	cmp level
	beq @notlevelup
	inc level
	; kill all entities
	jsr strike_objects
	; Display new stage
	lda #64
	sta displaylevel
	sta displaylevel
	lda #%00100001 ; set flag so the current score and level will be displayed
	ora update
	sta update

	; Setup new level
	jsr setup_level

@notlevelup:
	rts
.endproc

;*****************************************************************
; add_score: Add to the players score
; Parameters:
; a = value to add to the score
;*****************************************************************
.segment "CODE"
.proc add_score
	clc
	adc score ; add the value in a to the 1st byte of the score
	sta score
	cmp #100
	bcc @skip

	sec ; 1st byte has exceeded 99, handle overflow
	sbc #100
	sta score
	inc score+1
	lda score+1
	cmp #100
	bcc @skip

	sec ; 2nd byte has exceeded 99, handle overflow
	sbc #100
	sta score+1
	inc score+2
	lda score+2
	cmp #100
	bcc @skip
	sec ; if 3rd byte has exceeded 99, adjust and discard overflow
	sbc #100
	sta score+2
	
@skip:
	lda #%000000001 ; set flag to write score to the screen
	ora update
	sta update

	; If cheat activated, no highscore
	lda cheatactivated
	bne @nothighscore

	lda highscore+2
	cmp score+2
	bcc @highscore
	bne @nothighscore

	lda highscore+1
	cmp score+1
	bcc @highscore
	bne @nothighscore

	lda highscore
	cmp score
	bcs @nothighscore

@highscore:
	lda score
	sta highscore
	lda score+1
	sta highscore+1
	lda score+2
	sta highscore+2

	lda #%00000010 ; set flag to write high score to the screen
	ora update
	sta update

@nothighscore:
	rts
.endproc

;*****************************************************************
; Spawn Heart
;*****************************************************************
.segment "CODE"

.proc spawn_heart
	; Check if an heart can pop
	ldx heartcooldown 		; Load X with heart cooldown value
	dex						; Decrement X
	stx heartcooldown		; Store heart cooldown wit new value
	cpx #0					; Compare with 0
	beq :+					; Branch on equal - If zero flag is set branch - CPX return a zero flag when X equal 0 -> skip rts instruction
		rts					; Exit subroutine - not yet
	:

	; Spawn an heart based on psuedo RNG
	ldx #1 					; Load X with 1
	stx heartcooldown		; Store it into heart cooldown -> to rpevent an error for the next call of this subroutine (next call will decrease cooldown by 1)

	lda #1	 				; Load A with current level
	clc						; Clear Carry flag
	adc #1 					; Add with Carry - increment by 1 the level
	asl						; Arithmetic Shift Left : A = A << 1 - bit 7 of old A is set to C and new byte 0 of A is clear
	asl						; Arithmetic Shift Left : A = A << 1 - bit 7 of old A is set to C and new byte 0 of A is clear
	; +--> Result A is multiply by 4
	sta temp 				; Store A into temp adress - save our value
	jsr rand 				; Call rand routine - get next random value
	tay 					; transfer A into Y
	cpy temp				; Compare Y with temp (i.e. (lvl +1 ) * 4)
	; continue if random value less than our calculated value
	bcc :+ 					; Branch if Carry Clear - CPY set carry flag is Y >= M. If random value is less than our difficulty value an heart pop, other xise exit
		rts					; exit
	:

	; An heart pop - Reset cooldown value to intial value
	ldx heartcooldownvalue	; Load A with 20 - set new cool down period
	stx heartcooldown		; Store A into cooldown adress
	
	; Check if an ennemy can be displayed (max 3 heart on screen)
	ldy #0 					; Load Y with 0 - counter of heart list

@loop:
	lda heardata,y			; Load A with ennemy Y
	beq :+					; Branch on equal - If zero flag is set branch - Zero flag means ennmy is available (zero value). :+ means branch to next unlabeled tag
	iny 					; increment counter
	cpy #2					; Compare to 3 - max ennemy list
	bne @loop				; Branch if Not Equal - If zero flag flag is clear branch -> Y equal 3
		; did not find an heart to use
		rts					; After the loop if no enenmy is available, exit
	:

	; mark the heart as in use
	lda #1					; Load A with 1
	sta heardata,y			; Store into ennemy byte

	; calculate first sprite oam position
	; Each heart use 4 sprites (4 bytes eache). We must defines the first index of sprites in OAM based on heart index:
	; Ennemy 0: 0
	; Ennemy 1: 16
	; ennemy 2: 32
	; ...
	; position on ennemy n: n * 16
	tya						; Transfert Y to A - Get current ennemy index
	; multiply by 16
	asl 					; Arithmetic Shift Left : A = A << 1 - bit 7 of old A is set to C and new byte 0 of A is clear (x2)
	asl						; Arithmetic Shift Left : A = A << 1 - bit 7 of old A is set to C and new byte 0 of A is clear (x2) (-> x4) 
	asl						; Arithmetic Shift Left : A = A << 1 - bit 7 of old A is set to C and new byte 0 of A is clear (x2) (-> x8)
	asl						; Arithmetic Shift Left : A = A << 1 - bit 7 of old A is set to C and new byte 0 of A is clear (x2) (-> x16)

	; The first 6 sprites are used by the player cloud. Each sprites takes 4 bytes. The position is then shifted by 24 ((6+40) x 4)
	; Ennemy 0 -> position 24 in OAM; Ennemy 1 -> position 36 ...
	clc						; Clear Carry flag
	adc #184 				; Add with Carry - shift OAM position by 24
	tax						; Transfert A to X

	; now setup the heart sprite
	; set the Y position (byte 0) of all four parts of the player ship
	lda #0					; Load A with 0 (top position Y)
	sta oam,x				; Sprite 1
	sta oam+4,x				; Sprite 2
	lda #8					; Load A with 8 (bottom line of sprites)
	sta oam+8,x				; sprite 3
	sta oam+12,x			; sprite 4
	
	; set the index number (byte 1) of the sprite pattern
	lda #10 					; Set Sprite index (10 in CHR)
	sta oam+1,x				; Sprite 1	
	clc						; Carry clear
	adc #1					; Add with Carry (+1)
	sta oam+5,x				; Sprite 2
	clc						; Carry clear
	adc #1					; Add with Carry (+1)
	sta oam+9,x				; Sprite 3
	clc						; Carry clear
	adc #1					; Add with Carry (+1)
	sta oam+13,x			; Sprite 4
	
	; set the sprite attributes (byte 2)
	lda #%00000010			; Load A with 00000010 mask
	sta oam+2,x				; Sprite 1
	sta oam+6,x				; Sprite 2
	sta oam+10,x			; Sprite 3
	sta oam+14,x			; Sprite 4

	; set the X position (byte 3)  of all four parts of the player ship
	jsr rand				; Call Random routine
	and #%11110000			; AND to get only higher bits
	clc						; Carry clear
	adc #48					; Add with carry (+48)
	sta oam+3,x				; Sprite 1
	sta oam+11,x			; Sprite 3
	clc						; Carry clear
	adc #8					; Add with carry (+8)
	sta oam+7,x				; Sprite 2
	sta oam+15,x			; Sprite 4

	rts						; Exit
.endproc

;*****************************************************************
; Move heart downward
;*****************************************************************
.segment "CODE"

.proc move_heart

	; setup for collision detection with player
	lda oam ; get cloud Y position
	clc
	adc #5
	sta cy1
	lda oam+3 ; get cloud x position
	sta cx1
	lda #9 ; cloud is 16 pixel height 
	sta ch1
	lda #24 ; bullet is 24 pixel wide
	sta cw1

	ldy #0				; Load Y with 0
	lda #0				; Load X with 0
@loop:
	lda heardata,y		; Get heart Y in list
	beq @skip			; Branch on Equal - Branch if zero flag is set - if ennemy is not used branch to skip

	; heart is on screen
	; calculate first sprite oam position
	tya					; Transfert Y to A
	; Compute OAM index (index x 16)
	asl 				; Arithmetic Shift Left : A = A << 1 - bit 7 of old A is set to C and new byte 0 of A is clear (x2)
	asl					; Arithmetic Shift Left : A = A << 1 - bit 7 of old A is set to C and new byte 0 of A is clear (x2)
	asl					; Arithmetic Shift Left : A = A << 1 - bit 7 of old A is set to C and new byte 0 of A is clear (x2)
	asl					; Arithmetic Shift Left : A = A << 1 - bit 7 of old A is set to C and new byte 0 of A is clear (x2)
	clc					; Clear Carry flag
	adc #184 			; Add with Carry (+24) - shift OAM position already used by player cloud
	tax					; Transfert A to X

	; Get current Y position
	lda oam,x 			; Load A with enemy Y
	clc					; Clear Carry flag
	adc #1 				; Add with carry (+1)
	cmp bottom_line			; Compare with bottom virtual line position
	bcc @nohitbottom	; Branch on Carry Clear - Till position is lower than virtual bottom line, the carry flag is not set
	; has reached the ground
	lda #255			; Load A with 255 (this specific psoition indicate that sprite is not in use)
	sta oam,x 			; Store new Y position to sprite (hide all sprites)
	sta oam+4,x			; sprite 2
	sta oam+8,x			; sprite 3
	sta oam+12,x		; sprite 4

	; clear the heart in use flag
	lda #0 				; Load A with 0
	sta heardata,y		; Set use flag
	jmp @skip			; skip next part

	@nohitbottom:
	; save the new Y position
	sta oam,x 			; Sprite 1
	sta oam+4,x			; sprite 2
	clc					; Clear Carry flag
	adc #8				; Add 8
	sta oam+8,x			; sprite 3
	sta oam+12,x		; sprite 4

	; Detection with player
	lda #%00000010
	sta flag_collision
	jsr check_player_collision

@skip:
	iny 				; Increment Y goto to next heart
	cpy #2			; Compare Y with 10
	bne @loop			; Branch Not Equal - Branch if zero flag is not set. Till Y < 10, loop

	rts					; exit
.endproc

;*****************************************************************
; Spawn Bolt
;*****************************************************************
.segment "CODE"

.proc spawn_bolt
	; Check if an heart can pop
	ldx boltcooldown 		; Load X with heart cooldown value
	dex						; Decrement X
	stx boltcooldown		; Store heart cooldown wit new value
	cpx #0					; Compare with 0
	beq :+					; Branch on equal - If zero flag is set branch - CPX return a zero flag when X equal 0 -> skip rts instruction
		rts					; Exit subroutine - not yet
	:

	; Spawn an heart based on psuedo RNG
	ldx #1 					; Load X with 1
	stx boltcooldown		; Store it into heart cooldown -> to rpevent an error for the next call of this subroutine (next call will decrease cooldown by 1)

	lda #1	 				; Load A with current level
	clc						; Clear Carry flag
	adc #1 					; Add with Carry - increment by 1 the level
	asl						; Arithmetic Shift Left : A = A << 1 - bit 7 of old A is set to C and new byte 0 of A is clear
	asl						; Arithmetic Shift Left : A = A << 1 - bit 7 of old A is set to C and new byte 0 of A is clear
	; +--> Result A is multiply by 4
	sta temp 				; Store A into temp adress - save our value
	jsr rand 				; Call rand routine - get next random value
	tay 					; transfer A into Y
	cpy temp				; Compare Y with temp (i.e. (lvl +1 ) * 4)
	; continue if random value less than our calculated value
	bcc :+ 					; Branch if Carry Clear - CPY set carry flag is Y >= M. If random value is less than our difficulty value an heart pop, other xise exit
		rts					; exit
	:

	; A bolt pop - Reset cooldown value to intial value
	ldx boltcooldownvalue				; Load A with 20 - set new cool down period
	stx boltcooldown		; Store A into cooldown adress
	
	; Check if an ennemy can be displayed (max 3 heart on screen)
	ldy #0 					; Load Y with 0 - counter of heart list

@loop:
	lda boltdata,y			; Load A with ennemy Y
	beq :+					; Branch on equal - If zero flag is set branch - Zero flag means ennmy is available (zero value). :+ means branch to next unlabeled tag
	iny 					; increment counter
	cpy #1					; Compare to 1 - max bolt list
	bne @loop				; Branch if Not Equal - If zero flag flag is clear branch -> Y equal 3
		; did not find an heart to use
		rts					; After the loop if no enenmy is available, exit
	:

	; mark the heart as in use
	lda #1					; Load A with 1
	sta boltdata,y			; Store into ennemy byte

	; calculate first sprite oam position
	; Each heart use 4 sprites (4 bytes eache). We must defines the first index of sprites in OAM based on heart index:
	; Ennemy 0: 0
	; Ennemy 1: 16
	; ennemy 2: 32
	; ...
	; position on ennemy n: n * 16
	tya						; Transfert Y to A - Get current ennemy index
	; multiply by 16
	asl 					; Arithmetic Shift Left : A = A << 1 - bit 7 of old A is set to C and new byte 0 of A is clear (x2)
	asl						; Arithmetic Shift Left : A = A << 1 - bit 7 of old A is set to C and new byte 0 of A is clear (x2) (-> x4) 
	asl						; Arithmetic Shift Left : A = A << 1 - bit 7 of old A is set to C and new byte 0 of A is clear (x2) (-> x8)
	asl						; Arithmetic Shift Left : A = A << 1 - bit 7 of old A is set to C and new byte 0 of A is clear (x2) (-> x16)

	; The first 6 sprites are used by the player cloud. Each sprites takes 4 bytes. The position is then shifted by 24 ((6+40+3) x 4)
	; Ennemy 0 -> position 24 in OAM; Ennemy 1 -> position 36 ...
	clc						; Clear Carry flag
	adc #216 				; Add with Carry - shift OAM position by 24
	tax						; Transfert A to X

	; now setup the heart sprite
	; set the Y position (byte 0) of all four parts of the player ship
	lda #0					; Load A with 0 (top position Y)
	sta oam,x				; Sprite 1
	sta oam+4,x				; Sprite 2
	lda #8					; Load A with 8 (bottom line of sprites)
	sta oam+8,x				; sprite 3
	sta oam+12,x			; sprite 4
	
	; set the index number (byte 1) of the sprite pattern
	lda #14					; Set Sprite index (14 in CHR)
	sta oam+1,x				; Sprite 1	
	clc						; Carry clear
	adc #1					; Add with Carry (+1)
	sta oam+5,x				; Sprite 2
	clc						; Carry clear
	adc #1					; Add with Carry (+1)
	sta oam+9,x				; Sprite 3
	clc						; Carry clear
	adc #1					; Add with Carry (+1)
	sta oam+13,x			; Sprite 4
	
	; set the sprite attributes (byte 2)
	lda #%00000010			; Load A with 00000010 mask
	sta oam+2,x				; Sprite 1
	sta oam+6,x				; Sprite 2
	sta oam+10,x			; Sprite 3
	sta oam+14,x			; Sprite 4

	; set the X position (byte 3)  of all four parts of the player ship
	jsr rand				; Call Random routine
	and #%11110000			; AND to get only higher bits
	clc						; Carry clear
	adc #48					; Add with carry (+48)
	sta oam+3,x				; Sprite 1
	sta oam+11,x			; Sprite 3
	clc						; Carry clear
	adc #8					; Add with carry (+8)
	sta oam+7,x				; Sprite 2
	sta oam+15,x			; Sprite 4

	rts						; Exit
.endproc

;*****************************************************************
; Move bolt downward
;*****************************************************************
.segment "CODE"

.proc move_bolt
	; setup for collision detection with player
	lda oam ; get cloud Y position
	clc
	adc #5
	sta cy1
	lda oam+3 ; get cloud x position
	sta cx1
	lda #9 ; cloud is 16 pixel height 
	sta ch1
	lda #24 ; bullet is 24 pixel wide
	sta cw1

	ldy #0				; Load Y with 0
	lda #0				; Load X with 0
@loop:
	lda boltdata,y		; Get bolt Y in list
	beq @skip			; Branch on Equal - Branch if zero flag is set - if bolt is not used branch to skip

	; bolt is on screen
	; calculate first sprite oam position
	tya					; Transfert Y to A
	; Compute OAM index (index x 16)
	asl 				; Arithmetic Shift Left : A = A << 1 - bit 7 of old A is set to C and new byte 0 of A is clear (x2)
	asl					; Arithmetic Shift Left : A = A << 1 - bit 7 of old A is set to C and new byte 0 of A is clear (x2)
	asl					; Arithmetic Shift Left : A = A << 1 - bit 7 of old A is set to C and new byte 0 of A is clear (x2)
	asl					; Arithmetic Shift Left : A = A << 1 - bit 7 of old A is set to C and new byte 0 of A is clear (x2)
	clc					; Clear Carry flag
	adc #216			; Add with Carry (+24) - shift OAM position already used by player cloud
	tax					; Transfert A to X

	; Get current Y position

	lda oam,x 			; Load A with enemy Y
	clc					; Clear Carry flag
	adc #1 				; Add with carry (+1)
	cmp bottom_line			; Compare with bottom virtual line position
	bcc @nohitbottom	; Branch on Carry Clear - Till position is lower than virtual bottom line, the carry flag is not set
	; has reached the ground
	jsr clear_bolt
	
	jmp @skip			; skip next part

	@nohitbottom:
	; save the new Y position
	sta oam,x 			; Sprite 1
	sta oam+4,x			; sprite 2
	clc					; Clear Carry flag
	adc #8				; Add 8
	sta oam+8,x			; sprite 3
	sta oam+12,x		; sprite 4

	; Detection with player
	lda #%00000100
	sta flag_collision
	jsr check_player_collision

@skip:
	iny 				; Increment Y goto to next enemy
	cpy #1				; Compare Y with 10
	bne @loop			; Branch Not Equal - Branch if zero flag is not set. Till Y < 10, loop

	rts					; exit
.endproc

.segment "CODE"
.proc clear_bolt
	lda #255			; Load A with 255 (this specific position indicate that sprite is not in use)
	sta oam,x 			; Store new Y position to sprite (hide all sprites)
	sta oam+4,x			; sprite 2
	sta oam+8,x			; sprite 3
	sta oam+12,x		; sprite 4

	; clear the bolt in use flag
	lda #0 				; Load A with 0
	sta boltdata,y		; Set use flag

	rts
.endproc

.segment "CODE"
.proc spawn_rain
	; Check if an rain can pop
	ldx raincooldown 		; Load X with rain cooldown value
	dex						; Decrement X
	stx raincooldown		; Store rain cooldown wit new value
	cpx #0					; Compare with 0
	beq :+					; Branch on equal - If zero flag is set branch - CPX return a zero flag when X equal 0 -> skip rts instruction
		rts					; Exit subroutine - not yet
	:

	; Rain always pop after coldown
	lda #10
	sta raincooldown
	
	; Check if a rain can be displayed (max 3 heart on screen)
	ldy #0 					; Load Y with 0 - counter of heart list

@loop:
	lda raindata,y			; Load A with rain Y
	beq :+					; Branch on equal - If zero flag is set branch - Zero flag means ennmy is available (zero value). :+ means branch to next unlabeled tag
	iny 					; increment counter
	cpy #5					; Compare to 1 - max bolt list
	bne @loop				; Branch if Not Equal - If zero flag flag is clear branch -> Y equal 3
		; did not find an heart to use
		rts					; After the loop if no enenmy is available, exit
	:

	; mark the heart as in use
	lda #1					; Load A with 1
	sta raindata,y			; Store into ennemy byte

	; calculate first sprite oam position
	; Each heart use 4 sprites (4 bytes eache). We must defines the first index of sprites in OAM based on heart index:
	; Rain 0: 0
	; Rain 1: 4
	; Rain 2: 8
	; ...
	; position on ennemy n: n * 4
	tya						; Transfert Y to A - Get current ennemy index
	; multiply by 4
	asl 					; Arithmetic Shift Left : A = A << 1 - bit 7 of old A is set to C and new byte 0 of A is clear (x2)
	asl						; Arithmetic Shift Left : A = A << 1 - bit 7 of old A is set to C and new byte 0 of A is clear (x2) (-> x4) 

	; The first 6 sprites are used by the player cloud. Each sprites takes 4 bytes. The position is then shifted by 24 ((6+40+3) x 4)
	; Ennemy 0 -> position 24 in OAM; Ennemy 1 -> position 36 ...
	clc						; Clear Carry flag
	adc #232 				; Add with Carry - shift OAM position by 24
	tax						; Transfert A to X

	; now setup the heart sprite
	; set the Y position (byte 0) of all four parts of the player ship
	lda #0					; Load A with 0 (top position Y)
	sta oam,x				; Sprite 1
	
	; set the index number (byte 1) of the sprite pattern
	lda #18				; Set Sprite index (18 in CHR)
	sta oam+1,x
	; set the sprite attributes (byte 2)
	lda #OBJ_PAL_4|OBJ_BG	; Load A with 00000010 mask
	sta oam+2,x				; Sprite 1

	; set the X position (byte 3)  of all four parts of the player ship
	jsr rand				; Call Random routine
	and #%11110000			; AND to get only higher bits
	clc						; Carry clear
	adc #48					; Add with carry (+48)
	sta oam+3,x

	rts						; Exit
.endproc

.segment "CODE"
.proc move_rain
	; setup for collision detection with player

	ldy #0				; Load Y with 0
	lda #0				; Load X with 0
@loop:
	lda raindata,y		; Get bolt Y in list
	beq @skip			; Branch on Equal - Branch if zero flag is set - if bolt is not used branch to skip

	; bolt is on screen
	; calculate first sprite oam position
	tya					; Transfert Y to A
	; Compute OAM index (index x 16)
	asl 				; Arithmetic Shift Left : A = A << 1 - bit 7 of old A is set to C and new byte 0 of A is clear (x2)
	asl					; Arithmetic Shift Left : A = A << 1 - bit 7 of old A is set to C and new byte 0 of A is clear (x2)
	clc					; Clear Carry flag
	adc #232			; Add with Carry (+24) - shift OAM position already used by player cloud
	tax					; Transfert A to X

	; Get current Y position
	lda oam,x 			; Load A with enemy Y
	clc					; Clear Carry flag
	adc #4				; Add with carry (+1)
	cmp bottom_line			; Compare with bottom virtual line position
	bcc @nohitbottom	; Branch on Carry Clear - Till position is lower than virtual bottom line, the carry flag is not set
	; has reached the ground
	lda #255			; Load A with 255 (this specific position indicate that sprite is not in use)
	sta oam,x 			; Store new Y position to sprite (hide all sprites)

	; clear the bolt in use flag
	lda #0 				; Load A with 0
	sta raindata,y		; Set use flag
	jmp @skip			; skip next part

	@nohitbottom:
	; save the new Y position
	sta oam,x 			; Sprite 1
	; move X
	lda oam+3,x
	sec
	sbc #2
	sta oam+3,x

@skip:
	iny 				; Increment Y goto to next enemy
	cpy #5				; Compare Y with 10
	bne @loop			; Branch Not Equal - Branch if zero flag is not set. Till Y < 10, loop

	rts					; exit
.endproc

.segment "CODE"
.proc strike_objects
	; place all sprites offscreen at Y=255 (except player)
	lda #255
	ldx #24
clear_oam:
	sta oam,x
	inx
	inx
	inx
	inx
	bne clear_oam

	; CLear enmy data
	lda #0 				; Load A with 0
	ldx #0				; Load X with 0
@loop:
	sta enemydata,x		; Set 0 to enemy list (10 byte, one per enemy)
	inx					; Increment X
	cpx #10				; Compare to 10
	bne @loop			; Branch if Not Equal - If zero flag flag is clear branch -> CPX return zero flag set until X equal 10

	; set initial enemy cool down
	lda #50 			; Load A with 50 (time before to pop a new ennemy) (~1s)
	sta enemycooldown	; Store into cooldown adress

	; Clear powerup data (heart)
	lda #0				; Load A with 0
	ldx #0				; Load X with 0
@loop1:
	sta heardata,x		; Set 0 to heart list (3 byte, one per heart)
	inx					; Increment X
	cpx #2				; Branch if Not Equal - If zero flag flag is clear branch -> CPX return zero flag set until X equal 2
	bne @loop1

	; reset initial heart powerup cooldown
	lda heartcooldownvalue
	sta heartcooldown

	; Clear powerup data (bolt)
	lda #0				; Load A with 0
	ldx #0				; Load X with 0
@loop2:
	sta boltdata,x		; Set 0 to heart list (2 byte, one per heart)
	inx					; Increment X
	cpx #1				; Branch if Not Equal - If zero flag flag is clear branch -> CPX return zero flag set until X equal 1
	bne @loop2

	; reset initial bolt powerup cooldown
	lda boltcooldownvalue
	sta boltcooldown

	rts
.endproc

;*****************************************************************
; display_score: Write the score to the screen
;*****************************************************************
.segment "CODE"

.proc display_score
	vram_set_address (NAME_TABLE_0_ADDRESS + 28 * 32 + 7)

	lda score+2 ; transform each decimal digit of the score
	jsr dec99_to_bytes
	stx temp
	sta temp+1

	lda score+1
	jsr dec99_to_bytes
	stx temp+2
	sta temp+3

	lda score
	jsr dec99_to_bytes
	stx temp+4
	sta temp+5

	ldx #0 ; write the six characters to the screen
@loop:
	lda temp,x
	clc
	adc #48
	sta PPU_VRAM_IO
	inx
	cpx #6
	bne @loop
	
	vram_clear_address
	rts
.endproc

;*****************************************************************
; display_highscore: Write the high score to the screen
;*****************************************************************
.segment "CODE"

.proc display_highscore
	vram_set_address (NAME_TABLE_0_ADDRESS + 29 * 32 + 7)

	lda highscore+2 ; transform each decimal digit of the high score
	jsr dec99_to_bytes
	stx temp
	sta temp+1

	lda highscore+1
	jsr dec99_to_bytes
	stx temp+2
	sta temp+3

	lda highscore
	jsr dec99_to_bytes
	stx temp+4
	sta temp+5

	ldx #0 ; write the six characters to the screen
@loop:
	lda temp,x
	clc
	adc #48
	sta PPU_VRAM_IO
	inx
	cpx #6
	bne @loop

	vram_clear_address
	rts
.endproc

;*****************************************************************
; display_player
;*****************************************************************
.segment "CODE"
.proc display_player
	; set the Y position (byte 0) of all six parts of the player cloud
	; A sprite is defined with 4 bytes 0 1 2 3 - Y, Index, Attributes, X 
	lda #196 		; Define Y position (pixel)
	sta oam			; Store into sprite 1 (top left)
	sta oam+4 		; Store into sprite 2 (top middle)
	sta oam+8 		; Store into sprite 3 (top right)
	lda #204		; 196 + 8 (increase position by sprite height)
	sta oam+12		; Store into sprite 4 (bottom left)
	sta oam+16		; Store into sprite 5 (bottom middle)
	sta oam+20		; Store into sprite 6 (bottom right)

	; Set index number (byte 1) of the sprite pattern (which sprite to use in CHR)
	ldx #0			; First index: 0
	stx oam+1		; Store into sprite 1 (top left) (byte 0 + 1)
	inx				; increment X (index 1)
	stx oam+5		; Store into sprite 2 (top middle)
	inx				; increment X (index 2)
	stx oam+9		; Store into sprite 3 (top right)
	inx				; increment X (index 3)
	stx oam+13		; Store into sprite 4 (bottom left)
	inx				; increment X (index 4)
	stx oam+17		; Store into sprite 5 (bottom middle)
	inx				; increment X (index 5)
	stx oam+21		; Store into sprite 6 (bottom right)

	; set the sprite attributes (byte 2)
	lda #%00000000	; Load A with 0 mask
	sta oam+2		; Store into sprite 1 (top left) (byte 0 + 2)
	sta oam+6		; Store into sprite 2 (top middle)
	sta oam+10		; Store into sprite 3 (top right)
	sta oam+14		; Store into sprite 4 (bottom left)
	sta oam+18		; Store into sprite 5 (bottom middle)
	sta oam+22		; Store into sprite 6 (bottom right)

	; set the X position (byte 3)  of all six parts of the player cloud
	; middle is around 120 : 112 <- 120 -> 128
	lda #112		; Load A with left sprite position (120-8)
	sta oam+3		; Store into sprite 1 (top left) (byte 0 + 3)
	sta oam+15		; Store into sprite 4 (bottom left)
	lda #120 		; Load A with middle position (120)
	sta oam+7		; Store into sprite 2 (top middle)
	sta oam+19		; Store into sprite 5 (bottom middle)
	lda #128 		; Load A with right sprite position (120+8)
	sta oam+11		; Store into sprite 3 (top right)
	sta oam+23		; Store into sprite 6 (bottom right)

	rts
.endproc

;*****************************************************************
; Display Credit screen
;*****************************************************************
.segment "CODE"

title_credit:
.byte $AA,$CC,$1F,$B4,$B6,0	; JP: クレジット (ク=$AA, レ=$CC, ジ=$1F, ッ=$B4, ト=$B6)
game_credit:
.byte $1B,$1C,$2B,$2C,0	; JP: 豪雨 (haut) - kanji tiles $1B-$1E/$2B-$2E
credit_1:
.byte $28,$F4,$C3,$3C,$3D,$9B,$CF,':',0	; JP: ゲームデザイン: (ゲ=$28, ム=$C3, デ=$3C, ザ=$3D, イ=$9B, ン=$CF, ー=$F4)
credit_2:
.byte $8E,$ED,$2A,$91,':',0		; JP: おんがく: (お=$8E, ん=$ED, が=$2A, く=$91)

credit_BBO:
.byte "Benjamin BOSSA",0
credit_TPO:
.byte "Thomas PONS",0
credit_3:
.byte $8A,$8B,$2A,$D4,$8C,' ',':',0	; JP: ありがとう: (espace=$20)
credit_SAT:
.byte "Satoru",$2F,"net",0	; '.' = $2F, espace = $20

;**
; Each byte define a meta-tile composed of 4tiles :
; +--+--+
; |10|32|
; +--+--+
; |54|76|
; +--+--+
; Each byte compose the next meta-tiles.
;**
credit_attributes:
.byte %00000101,%00000101,%00000101,%00000101
.byte %00000101,%00000101,%00000101,%00000101

name_attributes_1:
.byte %00000000,%00000000,%00000000,%01000100
.byte %01010101,%01010101,%01010101,%01010101

name_attributes_2:
.byte %00000000,%00000000,%00000000,%01010100,%01010100,%01010100,%01010100,%01010100


.proc display_credit
	jsr ppu_off 												; Wait for the screen to be drawn and then turn off drawing
	jsr clear_nametable 										; Clear the 1st name table

	; Write the Credit text
	vram_set_address (NAME_TABLE_0_ADDRESS + 4 * 32 + 13)		; Set VRAM position (tiles index set at table 0 start index + line shift + row shift) -> Here 4 lines and 7 colones from top left position
	assign_16i text_address, title_credit							; Assign 16 bit adress
	jsr write_text												; Write text at specified position

	vram_set_address (NAME_TABLE_0_ADDRESS + 8 * 32 + 14)
	assign_16i text_address, game_credit
	jsr write_text	
vram_set_address (NAME_TABLE_0_ADDRESS + 9 * 32 + 14)
	assign_16i text_address, title_text_jp_bottom
	jsr write_text	


	vram_set_address (NAME_TABLE_0_ADDRESS + 16 * 32 + 4)
	assign_16i text_address, credit_1
	jsr write_text

	vram_set_address (NAME_TABLE_0_ADDRESS + 16 * 32 + 14)
	assign_16i text_address, credit_BBO
	jsr write_text

	vram_set_address (NAME_TABLE_0_ADDRESS + 19 * 32 + 4)
	assign_16i text_address, credit_2
	jsr write_text

	vram_set_address (NAME_TABLE_0_ADDRESS + 19 * 32 + 14)
	assign_16i text_address, credit_TPO
	jsr write_text

	vram_set_address (NAME_TABLE_0_ADDRESS + 22 * 32 + 4)
	assign_16i text_address, credit_3
	jsr write_text

	vram_set_address (NAME_TABLE_0_ADDRESS + 22 * 32 + 14)
	assign_16i text_address, credit_SAT
	jsr write_text

	; Set the title text to use the 2nd palette entries - 8 adress
	vram_set_address (ATTRIBUTE_TABLE_0_ADDRESS	+ 16)		; Get position of the palette
	assign_16i paddr, credit_attributes

	ldy #0														; Load Y with 0
loop:
	lda (paddr),y												; Load address + Y (palette)
	sta PPU_VRAM_IO												; Store palette
	iny															; Increment Y
	cpy #8														; Compare with 8
	bne loop

	; Set the title text to use the 2nd palette entries - 8 adress
	vram_set_address (ATTRIBUTE_TABLE_0_ADDRESS	+ 32)		; Get position of the palette
	assign_16i paddr, name_attributes_1

	ldy #0														; Load Y with 0
loop2:
	lda (paddr),y												; Load address + Y (palette)
	sta PPU_VRAM_IO												; Store palette
	iny															; Increment Y
	cpy #8														; Compare with 8
	bne loop2

	; Attributs ligne 22 (Satoru.net en bleu comme les autres noms)
	vram_set_address (ATTRIBUTE_TABLE_0_ADDRESS	+ 40)
	assign_16i paddr, name_attributes_2

	ldy #0
loop3:
	lda (paddr),y
	sta PPU_VRAM_IO
	iny
	cpy #8
	bne loop3

	jsr ppu_update ; Wait until the screen has been drawn

	rts

.endproc

;*****************************************************************
; Display Title Screen
;*****************************************************************
.segment "ZEROPAGE"
paddr: .res 2 ; 16-bit address pointer

.segment "CODE"
title_text_jp_top:
.byte $1B,$1C,$2B,$2C,0		; JP title top row: 豪 top-left,top-right | 雨 top-left,top-right
title_text_jp_bottom:
.byte $1D,$1E,$2D,$2E,0		; JP title bottom row: 豪 bottom-left,bottom-right | 雨 bottom-left,bottom-right

press_play_text:
.byte $AF,$B2,$F4,$B6,$3E,$B2,$CF,$80,$8E,$95,$D3,$EC,0	; JP: スタートボタンをおしてね (ス=$AF, タ=$B2, ー=$F4, ト=$B6, ボ=$3E, ン=$CF, を=$80, お=$8E, し=$95, て=$D3, ね=$EC)

title_attributes:
.byte %00000101,%00000101,%00000101,%00000101
.byte %00000101,%00000101,%00000101,%00000101

.proc display_title_screen
	jsr ppu_off 												; Wait for the screen to be drawn and then turn off drawing
	jsr clear_nametable 										; Clear the 1st name table

	; Write the title text (JP: 豪雨 kanji 16x16 = 2 lignes x 4 tiles)
	vram_set_address (NAME_TABLE_0_ADDRESS + 4 * 32 + 14)
	ldx #0
@title_loop1:
	lda title_text_jp_top,x
	beq @title_line2
	sta PPU_VRAM_IO
	inx
	jmp @title_loop1
@title_line2:
	vram_set_address (NAME_TABLE_0_ADDRESS + 5 * 32 + 14)
	ldx #0
@title_loop2:
	lda title_text_jp_bottom,x
	beq @title_done
	sta PPU_VRAM_IO
	inx
	jmp @title_loop2
@title_done:

	; Write our press play text (14-char text centered on 32 cols -> col 9)
	vram_set_address (NAME_TABLE_0_ADDRESS + 20 * 32 + 9)		; Set VRAM position (row 20, col 9)
	assign_16i text_address, press_play_text					; Assign 16 bit adress
	jsr write_text												; Write text at specified position

	; Set the title text to use the 2nd palette entries - 8 adress
	vram_set_address (ATTRIBUTE_TABLE_0_ADDRESS + 8)			; Get position of the palette
	assign_16i paddr, title_attributes							; Assign 16 bit adress

	ldy #0														; Load Y with 0
loop:
	lda (paddr),y												; Load address + Y (palette)
	sta PPU_VRAM_IO												; Store palette
	iny															; Increment Y
	cpy #8														; Compare with 8
	bne loop													; Branch not equal - Zero flag not set - Till Y is not equal to 8 branch is active


	jsr ppu_update ; Wait until the screen has been drawn

	rts
.endproc

;*****************************************************************
; Display player life
;*****************************************************************
.segment "CODE"
.proc display_lives
	vram_set_address (NAME_TABLE_0_ADDRESS + 28 * 32 + 14)
	lda lives
	beq @skip ; no lives to display
	and #%00001111 ; limit to a max of 15
	tax
@loop:
	lda #$17
	sta PPU_VRAM_IO
	dex
	bne @loop
@skip:
	lda #8 ; blank out the remainder of the row
	sec
	sbc lives
	bcc @skip2
	beq @skip2
	tax
	lda #0
@loop2:
	sta PPU_VRAM_IO
	dex
	bne @loop2
@skip2:

	rts
.endproc

;*****************************************************************
; display player power up
;*****************************************************************
.segment "CODE"

.proc display_powerup
	vram_set_address (NAME_TABLE_0_ADDRESS + 28 * 32 + 27)

	lda powerup ; Powerup should be comprise between 0 and 9
	clc
	adc #48
	sta PPU_VRAM_IO
	
	vram_clear_address
	rts
.endproc


;*****************************************************************
; Display Main Game Screen
;*****************************************************************
.segment "RODATA"
game_cloud_1:
	.byte $07,$04,$05,$06,$07,$02,$02,$02,$04,$05,$03,$06,$07,$02,$04,$07
	.byte $02,$02,$04,$05,$06,$09,$06,$07,$02,$04,$07,$02,$02,$02,$04,$05
game_cloud_2:
	.byte $0D,$0E,$0A,$0B,$0C,$0D,$0A,$0F,$0C,$0D,$08,$0A,$0B,$0C,$0D,$0A
	.byte $0F,$0C,$0D,$0A,$0D,$0E,$0A,$0B,$02,$0C,$0F,$0B,$0C,$0D,$0E,$0A
game_cloud_3:
	.byte $12,$13,$14,$10,$11,$12,$13,$10,$15,$12,$15,$12,$13,$14,$10,$11
	.byte $12,$13,$10,$13,$10,$11,$12,$13,$16,$10,$13,$10,$15,$12,$13,$14

game_screen_scoreline:
	.byte $00,$AF,$AC,$A3,$00,$00,$21,"0","0","0","0","0","0",$00,$00,$00	; スコア (ス=$AF,コ=$AC,ア=$A3)
	.byte $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,"0",$22,$18,$00,$00
game_screen_highscore:
	.byte $00,$BC,$A4,$AF,$AC,$A3,$21,"0","0","0","0","0","0",$00,$00,$00,$00	; ハイスコア (ハ=$BC,イ=$A4,ス=$AF,コ=$AC,ア=$A3)
	.byte $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00

;**
; Each byte define a meta-tile composed of 4tiles :
; +--+--+
; |10|32|
; +--+--+
; |54|76|
; +--+--+
; Each byte compose the next meta-tiles.
;**
bg_attributes:
	.byte %01010101,%01010101,%01010101,%01010101
	.byte %01010101,%01010101,%01010101,%01010101

.segment "CODE"
.proc display_game_screen
	jsr ppu_off ; Wait for the screen to be drawn and then turn off drawing

	jsr clear_nametable ; Clear the 1st name table

	; Draw first line with cloud color
	vram_set_address (NAME_TABLE_0_ADDRESS) 	; first line draw
	assign_16i paddr, game_cloud_1
	ldy #$00
loop1:
	lda (paddr),y
	sta PPU_VRAM_IO
	iny
	cpy #32
	bne loop1

	; Draw second line with cloud color
	vram_set_address (NAME_TABLE_0_ADDRESS + 1 * 32) 	; second line draw
	assign_16i paddr, game_cloud_2
	ldy #$00
loop2:
	lda (paddr),y
	sta PPU_VRAM_IO
	iny
	cpy #32
	bne loop2

	; Draw line 3 with cloud color
	vram_set_address (NAME_TABLE_0_ADDRESS + 2 * 32) 	; line 3 draw
	assign_16i paddr, game_cloud_3
	ldy #$00
loop3:
	lda (paddr),y
	sta PPU_VRAM_IO
	iny
	cpy #32
	bne loop3

	; output the score section
	vram_set_address (NAME_TABLE_0_ADDRESS + 28 * 32) 	; line 26 draw
	assign_16i paddr, game_screen_scoreline
	ldy #$00
loop4:
	lda (paddr),y
	sta PPU_VRAM_IO
	iny
	cpy #32
	bne loop4

	; output the high score section
	vram_set_address (NAME_TABLE_0_ADDRESS + 29 * 32) 	; line 26 draw
	assign_16i paddr, game_screen_highscore
	ldy #$00
loop5:
	lda (paddr),y
	sta PPU_VRAM_IO
	iny
	cpy #32
	bne loop5

	; Draw player life
	jsr display_lives

	; Draw High Score
	jsr display_highscore

	; Draw powerup
	jsr display_powerup

	; Set the title text to use the 2nd palette entries - 8 adress
	vram_set_address ATTRIBUTE_TABLE_0_ADDRESS				; Get position of the palette
	assign_16i paddr, bg_attributes								; Assign 16 bit adress

	ldy #0														; Load Y with 0
loopC:
	lda (paddr),y												; Load address + Y (palette)
	sta PPU_VRAM_IO												; Store palette
	iny															; Increment Y
	cpy #8														; Compare with 8
	bne loopC													; Branch not equal - Zero flag not set - Till Y is not equal to 8 branch is active




	jsr ppu_update ; Wait until the screen has been drawn
	rts

.endproc

;*****************************************************************
; Our default palette table 16 entries for tiles and 16 entries for sprites
;*****************************************************************

;; Read Only DATA
.segment "RODATA"
default_palette:
.byte $0F,$15,$26,$37 ; bg0 purple/pink
.byte $0F,$0C,$1C,$2C ; bg1 Blue
.byte $0F,$01,$11,$21 ; bg2 blue
.byte $0F,$00,$10,$30 ; bg3 greyscale
.byte $0F,$2C,$3C,$30 ; sp0 blue / white
.byte $0F,$11,$21,$31 ; sp1 Blue
.byte $0F,$15,$26,$37 ; sp2 purple/pink
.byte $0F,$2D,$27,$10 ; sp3 marine
