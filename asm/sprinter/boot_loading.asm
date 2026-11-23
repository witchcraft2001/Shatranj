; Early 320x256x8bpp splash, retained during hidden game preparation.
; Runs in WIN3; RAM/VRAM copies use WIN1 and always restore it before EI.
; Palette registers: RGB888 at row=index, 43E0 (screen 0), 43E4 (screen 1).
; No HALT/CTC dependency before the game's IM2 installation.
        DEVICE NOSLOT64K
        INCLUDE "dss.inc"
        INCLUDE "hdr.inc"
        INCLUDE "fixed_layout.inc"
        INCLUDE "boot_defs.inc"
        INCLUDE "accel.inc"
        ORG #C000
        jp boot_start
        jp boot_step
        jp boot_game_begin
        jp boot_finish
        jp boot_black
        jp boot_clock_stop

boot_start:
        ld a,b
        add a,4                     ; real initialization milestones
        ld (boot_total),a
        xor a
        ld (boot_completed),a
        ld de,boot_image_pages
        ld bc,5
        ldir
        call boot_black
        call boot_blit
        call boot_clock_start
        xor a
        ld (boot_level),a
.fade:  call boot_vsync
        call boot_vsync             ; two frames/step: 32 frames = 0.64 s
        ld hl,boot_level
        inc (hl)
        call boot_palette
        ld a,(boot_level)
        cp 16
        jr c,.fade
        or a
        ret

; Before any game painter/palette write. Only bank 1 belongs to the game.
; Suppress the single bank-0 component store while the splash owns it.
boot_game_begin:
        ; Configure only the hidden buffer as 640x256, using the exact BIOS
        ; descriptor/flags from DSS SetVMod. The displayed buffer stays 8bpp.
        ld ix,HDR_BOOT_VIDEO
        ld e,0
        ld c,#B0
        call HDR_BOOT_BIOS
        call boot_clear_game
        xor a                       ; NOP, restored to LD (DE),A at handoff
        ld (write_palette_bank0),a
        call bench_init
        jp boot_step

; One completed 16 KiB read or one completed initialization milestone.
boot_step:
        ld a,(boot_completed)
        ld hl,boot_total
        cp (hl)
        ret nc
        inc a
        ld (boot_completed),a
        ld b,a
        ld hl,0
        ld de,286
.multiply:
        add hl,de
        djnz .multiply
        ld a,(boot_total)
        ld e,a
        ld d,0
        ld bc,0
.divide:
        or a
        sbc hl,de
        jr c,.divided
        inc bc
        jr .divide
.divided:
        ld (boot_width),bc
        ld hl,boot_bar
        ld de,286
.bar:
        ld a,b
        or c
        ld a,253
        jr z,.empty
        ld a,255
        dec bc
.empty: ld (hl),a
        inc hl
        dec de
        ld a,d
        or e
        jr nz,.bar
        ld a,249
        ld (boot_row),a
.row:
        call boot_map_vram
        ld a,(boot_row)
        out (PORT_Y),a
        ld hl,boot_bar
        ld de,#4011
        ld bc,286
        ldir
        call boot_unmap
        ld hl,boot_row
        inc (hl)
        ld a,(hl)
        cp 252
        jr c,.row
        ret

boot_finish:
        call boot_step              ; ready: settings, GUI and probes complete
        call boot_vsync             ; present the completed real progress
.fade:
        call boot_vsync
        call boot_vsync             ; same duration as the reveal
        ld hl,boot_level
        dec (hl)
        call boot_palette
        ld a,(boot_level)
        or a
        jr nz,.fade
        call boot_clock_stop
        ld a,#12                    ; restore LD (DE),A in ordinary palettes
        ld (write_palette_bank0),a
        xor a
        ld (HDR_BOOT_ACTIVE),a
        call HDR_BOOT_MODE          ; both video buffers become 640x256
        call video_init             ; fade_level is still zero: both black
        ; The front buffer still contains the old splash, including rows
        ; outside every UI rectangle. Force a WHOLE-frame first sync; the
        ; normal merged dirty rectangles stop at the input glyph's bottom.
        call flip_mark_dirty_all
        jp fade_in                  ; flush/swap/sync, then reveal the game

boot_black:
        xor a
        ld (boot_level),a
        ; fall through: black bank 0 and keep bank 1 black during boot
boot_palette:
        ld a,(boot_level)
        ld h,0
        ld l,a
        ld d,h
        ld e,l
        add hl,hl
        add hl,de                  ; level*3
        ld h,l
        ld l,0                     ; level*768
        ld de,boot_palettes
        add hl,de
        ; Read each 256-byte plane into the accelerator, then write it
        ; vertically through all palette entries. Match Nupogodi's proven
        ; split read/write sequence; no per-entry window switches or LDIRs.
        di
        call boot_map_vram
        ld de,#43E0
        ld c,3
.plane:
        xor a
        out (PORT_Y),a
        ACC_SET_SIZE
        ld a,0                      ; 256 bytes
        ACC_COPY_H
        ld a,(hl)
        ACC_OFF
        ACC_COPY_V
        ld (de),a
        ACC_OFF
        inc h
        inc e
        dec c
        jr nz,.plane
        ; Only the initial blackout clears bank 1. It remains black while
        ; the splash is visible; the game owns its first 16 entries later.
        ld a,(boot_level)
        or a
        jr nz,.done
        ld hl,boot_palettes          ; level-zero source for all components
        ld de,#43E4
        ld c,3
.black_plane:
        xor a
        out (PORT_Y),a
        ACC_SET_SIZE
        ld a,0
        ACC_COPY_H
        ld a,(hl)                   ; level-zero planes contain only zeroes
        ACC_OFF
        ACC_COPY_V
        ld (de),a
        ACC_OFF
        inc e
        dec c
        jr nz,.black_plane
.done:
        acc_park_y
        jp boot_unmap

; FE.5 is beam status only in CBL mode (Worms src/video_boot.asm).
; Feed unsigned silence and enable beam status without CBL interrupts.
boot_clock_start:
        ld bc,#004E
        ; The external control port is not readable under the DSS mapping:
        ; IN returns FF, not a saved mode. Never write that back (it enables
        ; CBL IRQs, which the game's frame-only ISR would count as frames).
        xor a
        out (c),a
        inc c
        ld a,#80
        ld d,0                      ; keep B=0: CBL decodes all 16 port bits
.silence:
        out (c),a
        dec d
        jr nz,.silence
        dec c
        ld a,#89
        out (c),a
        ld a,1
        ld (boot_clock_owned),a
        ret
boot_clock_stop:
        ld a,(boot_clock_owned)
        or a
        ret z
        xor a
        ld (boot_clock_owned),a
        ld bc,#004E
        out (c),a                   ; known OFF state, no FIFO interrupts
        inc c
        ld a,#80
        out (c),a                   ; unsigned silence at the Covox DAC
        ret

; Poll a fresh video edge, with bounded waits even if video stops.
boot_vsync:
        ld bc,#00FE
        ld de,0
.low:   in a,(c)
        bit 5,a
        jr z,.high_start
        dec de
        ld a,d
        or e
        jr nz,.low
        ret
.high_start:
        ld de,0
.high:  in a,(c)
        bit 5,a
        ret nz
        dec de
        ld a,d
        or e
        jr nz,.high
        ret

boot_map_vram:
        di
        in a,(WIN1_PORT)
        ld (boot_saved_win1),a
        ld a,#50
        out (WIN1_PORT),a
        ret
boot_unmap:
        ld a,#C0
        out (PORT_Y),a
        ld a,(boot_saved_win1)
        out (WIN1_PORT),a
        ei
        ret

; A 64-byte staging block avoids mapping WIN0 or executing out of VRAM.
; 16384 is divisible by 64: no source chunk can straddle a RAM page.
boot_blit:
        xor a
        ld (boot_row),a
        ld (boot_image_index),a
        ld hl,#4000
        ld (boot_source),hl
        ld hl,0
        ld (boot_column),hl
.chunk:
        di
        in a,(WIN1_PORT)
        ld (boot_saved_win1),a
        ld a,(boot_image_index)
        ld e,a
        ld d,0
        ld hl,boot_image_pages
        add hl,de
        ld a,(hl)
        out (WIN1_PORT),a
        ld hl,(boot_source)
        ld de,boot_bar
        ld bc,64
        ldir
        ld a,h
        cp #80
        jr nz,.same_page
        ld hl,boot_image_index
        inc (hl)
        ld hl,#4000
.same_page:
        ld (boot_source),hl
        call boot_unmap
        call boot_map_vram
        ld a,(boot_row)
        out (PORT_Y),a
        ld hl,#4000
        ld de,(boot_column)
        add hl,de
        ex de,hl
        ld hl,boot_bar
        ld bc,64
        ldir
        call boot_unmap
        ld hl,(boot_column)
        ld de,64
        add hl,de
        ld (boot_column),hl
        ld de,320
        or a
        sbc hl,de
        jr nz,.chunk
        ld (boot_column),hl
        ld hl,boot_row
        inc (hl)
        jr nz,.chunk
        ret

; First use of the hidden screen crosses 8bpp/4bpp mode setup. Clear its
; raw 320-byte rows explicitly, independently of the accelerator's mode.
boot_clear_game:
        ld hl,boot_bar
        ld de,boot_bar+1
        ld bc,319
        ld (hl),0
        ldir
        xor a
        ld (boot_row),a
.row:
        call boot_map_vram
        ld a,(boot_row)
        out (PORT_Y),a
        ld hl,boot_bar
        ld de,#4140
        ld bc,320
        ldir
        call boot_unmap
        ld hl,boot_row
        inc (hl)
        jr nz,.row
        ret

boot_total: DB 0
boot_completed: DB 0
boot_width: DW 0
boot_level: DB 0
boot_row: DB 0
boot_column: DW 0
boot_source: DW 0
boot_image_index: DB 0
boot_saved_win1: DB 0
boot_clock_owned: DB 0
boot_image_pages: DS 5,0
boot_bar: DS 320,0
        ALIGN 256
boot_palettes:
        INCBIN "../../build/sprinter/loading_palettes.bin"
boot_end:
        ASSERT $ <= #10000
        DS #10000-$,0
