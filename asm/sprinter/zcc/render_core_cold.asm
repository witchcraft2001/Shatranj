; Cold rendering primitives, split out of render_core.asm (S7 step 4
; byte-budget ladder): the boot-only paints (video_clear_both_buffers,
; render_banner) and the FLIP-only draw (render_coord_labels).
;
; z88dk-z80asm module, linked into the WIN3 cold page (asm/sprinter/zcc/
; cold_page_crt0.asm) together with render_core.asm itself -- the file
; split is kept only because these routines are a genuinely separate
; concern, not because they live anywhere different any more. Read
; render_core.asm's header for the placement rationale and the window
; safety argument; everything there applies verbatim to this file, and
; callers reach the entry points through generated
; eight-byte WIN1 stubs (tools/gen_sprinter_cold_thunks.py).
;
; Local labels use z88dk-z80asm's own "@name" convention, same as
; render_core.asm (see that file's own header on why, not sjasmplus's
; ".name").

    MODULE render_core_cold

    EXTERN gfx_fill_rect
    EXTERN gfx_draw_tile
    EXTERN gfx_clear_buffer
    EXTERN text_print
    EXTERN back_base
    EXTERN tile_dest_base
    EXTERN tile_x_byte
    EXTERN tile_y
    EXTERN tile_src_page
    EXTERN tile_src_slot
    EXTERN tile_stride
    EXTERN tile_width
    EXTERN tile_rows
    EXTERN tile_alias
    EXTERN bench_asset_page
    EXTERN BOARD_X
    EXTERN BOARD_Y
    EXTERN BOARD_COLS
    EXTERN BOARD_ROWS
    EXTERN BOARD_CELL_W
    EXTERN BOARD_CELL_H
    EXTERN MOVE_Y
    EXTERN LOWRAM_RENDER_SHARED_ADDR

; dss.inc's own values (port.md section 3.3), same constants render_core.
; asm itself hardcodes (its own header explains why: fixed hardware
; constants, not shared address state).
VRAM_BUF0 EQU $C000
VRAM_BUF1 EQU $C140
VRAM_ALIAS_KEY EQU $58

; gui.c's spectrum_gui_board_flipped, fixed-address on Sprinter (gui.c's
; own comment on this same build-order gap) -- referencing the bridged
; address directly under the original C symbol name so the code below
; (moved verbatim from render_core.asm) needs no further edits.
_spectrum_gui_board_flipped EQU LOWRAM_RENDER_SHARED_ADDR

; Duplicated from render_core.asm (S7 step 4): render_coord_labels is the
; only WIN1 caller, but render_square/render_board_full there also need
; these same tables, so they stay defined there too -- two small constant
; tables (24 bytes total) is cheaper and simpler than a third cross-build
; bridge for read-only data that never changes at runtime.
BOARD_X_BYTE EQU BOARD_X/2
MUL_CELL_TABLE:
    defb 0,24,48,72,96,120,144,168
PIXEL_COL_X_TABLE:
    defw 0,48,96,144,192,240,288,336

    SECTION code_user

; No arguments. Clear both buffers under black during full-screen rebuilds.
; Boot has its own raw back-buffer clear, keeping the 8bpp splash intact.
    PUBLIC video_clear_both_buffers
video_clear_both_buffers:
    PUBLIC _video_clear_both_buffers
    defc _video_clear_both_buffers = video_clear_both_buffers
    xor a
    ld hl,VRAM_BUF0
    call gfx_clear_buffer
    xor a
    ld hl,VRAM_BUF1
    jp gfx_clear_buffer

; --- banner --------------------------------------------------------------
;
; Both wordmarks are keyed tiles packed by build_sprinter_ui_assets.py.
TITLE_LOGO_SLOT EQU 58
TITLE_LOGO_WIDTH_PX EQU 112
TITLE_LOGO_X_BYTE EQU 8/2
LOGO_SLOT EQU 44
LOGO_WIDTH_PX EQU 172
BANNER_LOGO_HEIGHT_PX EQU 16
LOGO_MARGIN_PX EQU 8
LOGO_X_BYTE EQU (640-LOGO_WIDTH_PX-LOGO_MARGIN_PX)/2

; No arguments. Paints the Shatranj wordmark at the left and the Sprinter
; logo at the right of the back buffer. Clobbers everything.
    PUBLIC render_banner
render_banner:
    PUBLIC _render_banner
    defc _render_banner = render_banner
    ld a,(bench_asset_page)
    cp $FF
    ret z                       ; no asset page published
    ld (tile_src_page),a
    ld a,BANNER_LOGO_HEIGHT_PX
    ld (tile_rows),a
    ld a,VRAM_ALIAS_KEY
    ld (tile_alias),a
    ld hl,(back_base)
    ld (tile_dest_base),hl
    xor a
    ld (tile_y),a

    ld a,TITLE_LOGO_SLOT
    ld b,TITLE_LOGO_WIDTH_PX/2
    ld hl,TITLE_LOGO_X_BYTE
    call @draw_logo
    ld a,LOGO_SLOT
    ld b,LOGO_WIDTH_PX/2
    ld hl,LOGO_X_BYTE
@draw_logo:
    ld (tile_src_slot),a
    ld a,b
    ld (tile_width),a
    ld (tile_stride),a
    ld (tile_x_byte),hl          ; low and high bytes are adjacent
    jp gfx_draw_tile

; --- coordinate labels -----------------------------------------------------
;
; Moved from render_core.asm verbatim (S7 step 4) -- see that file's git
; history for the full original design note (text_print's opaque-box
; behaviour, the palette-index-0 boot-flash history, the FLIP-repaint
; requirement). Only live caller left in main.c is the FLIP action
; (menu_flip_board) plus the one boot-time paint -- never per-frame.
COORD_COLOR EQU $01
FILE_LABEL_Y EQU MOVE_Y+2
FILE_LABEL_X_OFFSET EQU 20
RANK_LABEL_X EQU 4
RANK_LABEL_Y_OFFSET EQU 8
FILE_LABEL_CLEAR_W_BYTES EQU 192

    PUBLIC render_coord_labels
render_coord_labels:
    PUBLIC _render_coord_labels
    defc _render_coord_labels = render_coord_labels
    ld a,(_spectrum_gui_board_flipped)
    or a
    ld a,0
    jr z,@flip_stored
    ld a,1
@flip_stored:
    ld (@flip),a

    ld hl,(back_base)
    ld (@dest_base),hl

    xor a
    ld b,BOARD_X_BYTE
    ld c,FILE_LABEL_Y
    ld d,FILE_LABEL_CLEAR_W_BYTES
    ld e,8
    ld hl,(@dest_base)
    call gfx_fill_rect

    xor a
    ld (@i),a
@file_loop:
    ld a,(@i)
    add a,a                    ; word index
    ld hl,PIXEL_COL_X_TABLE
    ld e,a
    ld d,0
    add hl,de
    ld a,(hl)
    inc hl
    ld h,(hl)
    ld l,a                      ; HL = PIXEL_COL_X_TABLE[i]
    ld de,BOARD_X
    add hl,de
    ld de,FILE_LABEL_X_OFFSET
    add hl,de
    push hl
    pop ix                       ; IX = x

    ld a,(@flip)
    or a
    jr nz,@file_flipped
    ld a,(@i)
    add a,'a'
    jr @file_char_done
@file_flipped:
    ld a,'h'
    ld hl,@i
    sub (hl)
@file_char_done:
    ld (@label_buf),a
    xor a
    ld (@label_buf+1),a

    ld de,@label_buf
    ld c,FILE_LABEL_Y
    ld a,COORD_COLOR
    ld hl,(@dest_base)
    call text_print

    ld hl,@i
    inc (hl)
    ld a,(hl)
    cp BOARD_COLS
    jp c,@file_loop

    xor a
    ld (@i),a
@rank_loop:
    ld a,(@i)
    ld hl,MUL_CELL_TABLE
    ld e,a
    ld d,0
    add hl,de
    ld a,(hl)
    add a,BOARD_Y
    add a,RANK_LABEL_Y_OFFSET
    ld c,a

    ld a,(@flip)
    or a
    jr nz,@rank_flipped
    ld a,'8'
    ld hl,@i
    sub (hl)
    jr @rank_char_done
@rank_flipped:
    ld a,'1'
    ld hl,@i
    add a,(hl)
@rank_char_done:
    ld (@label_buf),a
    xor a
    ld (@label_buf+1),a

    ld de,@label_buf
    ld ix,RANK_LABEL_X
    ld a,COORD_COLOR
    ld hl,(@dest_base)
    call text_print

    ld hl,@i
    inc (hl)
    ld a,(hl)
    cp BOARD_ROWS
    jp c,@rank_loop
    ret
@dest_base: dw 0
@flip: defb 0
@i: defb 0
@label_buf: defb 0,0
