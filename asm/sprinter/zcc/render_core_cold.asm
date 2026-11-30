; Cold rendering primitives, split out of render_core.asm (S7 step 4
; byte-budget ladder): the boot-only paints (video_clear_both_buffers,
; render_banner), the FLIP-only one (render_coord_labels) and the whole
; FILEUI screen (spectrum_render_fileui_frame/_ikkle_at, S6 plan
; step 4).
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
    EXTERN tile_x_hi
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
; Title text left, the real Sprinter logo (hardware-keyed tile) right-
; aligned. Moved from render_core.asm verbatim (S7 step 4) -- see that
; file's git history for the original S4/scene_s4.asm provenance note.
BANNER_COLOR EQU $01
BANNER_TITLE_X EQU 8
BANNER_TITLE_Y EQU 4
banner_title_msg:
    defb "SHATRANJ",0

LOGO_SLOT EQU 44
LOGO_WIDTH_PX EQU 172
LOGO_HEIGHT_PX EQU 16
LOGO_STRIDE EQU LOGO_WIDTH_PX/2
LOGO_MARGIN_PX EQU 8
LOGO_X_BYTE EQU (640-LOGO_WIDTH_PX-LOGO_MARGIN_PX)/2

; No arguments. Paints the banner title and the right-aligned Sprinter
; logo into the back buffer, synchronized on presentation. Skips the logo draw
; (title still paints) if bench_asset_page reads #FF -- no asset page
; published. Clobbers everything.
    PUBLIC render_banner
render_banner:
    PUBLIC _render_banner
    defc _render_banner = render_banner
    ld hl,(back_base)
    jp @paint
@paint:
    ld (@dest_base),hl
    ld de,banner_title_msg
    ld ix,BANNER_TITLE_X
    ld c,BANNER_TITLE_Y
    ld a,BANNER_COLOR
    ld hl,(@dest_base)
    call text_print

    ld a,(bench_asset_page)
    cp $FF
    ret z                       ; no asset page published -- skip silently

    ld (tile_src_page),a
    ld a,LOGO_SLOT
    ld (tile_src_slot),a
    ld a,LOGO_STRIDE
    ld (tile_width),a
    ld (tile_stride),a
    ld a,LOGO_HEIGHT_PX
    ld (tile_rows),a
    ld a,VRAM_ALIAS_KEY
    ld (tile_alias),a
    ld hl,(@dest_base)
    ld (tile_dest_base),hl
    ld a,LOGO_X_BYTE
    ld (tile_x_byte),a
    ld a,LOGO_X_BYTE/256
    ld (tile_x_hi),a
    xor a
    ld (tile_y),a
    jp gfx_draw_tile
@dest_base: dw 0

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

; --- FILEUI (S6 plan step 4) -------------------------------------------------
;
; The panel is exactly the board's own rectangle (BOARD_X/Y/COLS/ROWS/
; CELL_W/CELL_H, already bridged from render_layout.json's "board" object --
; no new named rect needed) -- "over the board area" literally. fileui_
; ovl.c's own row/col units (FILEUI_ROW_HEADER=5 .. FILEUI_ROW_FOOTER=20,
; FILEUI_COL_ITEM=4 etc., src/spectrum/overlay/fileui_ovl.c) map onto it via
; a 12px row pitch (same rhythm as MOVE_ROW_H/MENU_H elsewhere in
; render_core.asm), origin at FILEUI_CONTENT_Y_BASE (BOARD_Y+2, not BOARD_Y
; itself -- round 2's own fix inset row content 2px off the frame's
; left/right border columns but missed that row 5/header's own band sits
; exactly on the top border's own 2px band too, silently erasing it on
; every RENDER; row 20/footer already cleared the bottom border by 3px so
; that one was never broken -- MAME round 3). Column units are 8px
; character cells, same as text_print everywhere else.
;
; FILEUI, Setup and Network Setup share this panel and row renderer.
; The selected item's background fills the panel interior, using the
; same colour and inverted text as the menu tabs.
FILEUI_X EQU BOARD_X
FILEUI_ROW_BASE EQU 5              ; fileui_ovl.c's FILEUI_ROW_HEADER, the
                                     ; smallest row this overlay ever passes
FILEUI_ROW_PITCH EQU 12
FILEUI_ROW_FOOTER EQU 20            ; fileui_ovl.c's own FILEUI_ROW_FOOTER
FILEUI_HEADER_X_PAD EQU 16          ; horizontal inset from the panel edges
FILEUI_HEADER_TEXT_X EQU FILEUI_X+FILEUI_HEADER_X_PAD
FILEUI_HEADER_Y_PAD EQU 3           ; gap below the top border
FILEUI_FOOTER_Y_PAD EQU 2           ; leave room for the last item's highlight
FILEUI_FRAME_W_BYTES EQU (BOARD_COLS*BOARD_CELL_W)/2
FILEUI_FRAME_H EQU BOARD_ROWS*BOARD_CELL_H

FILEUI_COLOR_FOCUS EQU $10         ; bg=1, fg=0 -- same as the menu tabs
FILEUI_COLOR_NORMAL EQU $01        ; bg=0, fg=1 -- header/saved-game rows
FILEUI_MUTED_INK EQU 13             ; hud_muted, used for dim text and the rule
FILEUI_ATTR_FOCUS EQU $15          ; SPRINTER_UI_ATTR_FOCUS in ui_sprinter.h
FILEUI_ATTR_SECTION EQU $16        ; SPRINTER_UI_ATTR_SECTION in ui_sprinter.h
FILEUI_ATTR_SAVED EQU $05          ; FILEUI_ATTR_SAVED in fileui_ovl.c

FILEUI_BORDER_COLOR EQU 1
FILEUI_TOP_B EQU FILEUI_X/2
FILEUI_BOTTOM_Y EQU BOARD_Y+FILEUI_FRAME_H-2
FILEUI_RIGHT_B EQU FILEUI_X/2+FILEUI_FRAME_W_BYTES-1
; Every row's own content clear (spectrum_render_ikkle_at) used to span the
; frame's own left/right 1-byte border columns (FILEUI_TOP_B..FILEUI_
; RIGHT_B) -- since it repaints on every RENDER/list-only refresh at each
; row's own Y band, it wiped the border pixels at every row and left only
; the ~4px inter-row gaps looking solid, i.e. a dashed/"torn" frame (tester
; report, S6 P19 round 1). Content clear is inset by one byte (2px) on each
; side so it never touches the border bytes.
FILEUI_CONTENT_B EQU FILEUI_TOP_B+1
FILEUI_CONTENT_W_BYTES EQU FILEUI_FRAME_W_BYTES-2
; The row fill includes one pixel of padding above and below the glyphs.
FILEUI_ROW_FILL_H EQU 10
FILEUI_CONTENT_Y_BASE EQU BOARD_Y+2
FILEUI_HEADER_RULE_Y EQU FILEUI_CONTENT_Y_BASE+FILEUI_HEADER_Y_PAD+8+3
FILEUI_SECTION_RULE_OFFSET EQU 9   ; between the row fill and the next item

; void spectrum_render_fileui_frame(void). Paints the panel background,
; 2px border and header rule. FILEUI skips it on list-only refresh.
; Uses back_base only. Clobbers everything.
    PUBLIC _spectrum_render_fileui_frame
_spectrum_render_fileui_frame:
    ld hl,(back_base)
    ld (@dest_base),hl

    xor a
    ld b,FILEUI_TOP_B
    ld c,BOARD_Y
    ld d,FILEUI_FRAME_W_BYTES
    ld e,FILEUI_FRAME_H
    ld hl,(@dest_base)
    call gfx_fill_rect

    ld a,FILEUI_BORDER_COLOR
    ld b,FILEUI_TOP_B
    ld c,BOARD_Y
    ld d,FILEUI_FRAME_W_BYTES
    ld e,2
    ld hl,(@dest_base)
    call gfx_fill_rect

    ld a,FILEUI_BORDER_COLOR
    ld b,FILEUI_TOP_B
    ld c,FILEUI_BOTTOM_Y
    ld d,FILEUI_FRAME_W_BYTES
    ld e,2
    ld hl,(@dest_base)
    call gfx_fill_rect

    ld a,FILEUI_BORDER_COLOR
    ld b,FILEUI_TOP_B
    ld c,BOARD_Y
    ld d,1
    ld e,FILEUI_FRAME_H
    ld hl,(@dest_base)
    call gfx_fill_rect

    ld a,FILEUI_BORDER_COLOR
    ld b,FILEUI_RIGHT_B
    ld c,BOARD_Y
    ld d,1
    ld e,FILEUI_FRAME_H
    ld hl,(@dest_base)
    call gfx_fill_rect

    ld c,FILEUI_HEADER_RULE_Y
    ld hl,(@dest_base)

; C = rule Y, HL = buffer base. Used by the frame and section headings.
@rule:
    defc fileui_draw_rule = @rule
    ld a,FILEUI_MUTED_INK
    ld b,FILEUI_HEADER_TEXT_X/2
    ld d,FILEUI_FRAME_W_BYTES-FILEUI_HEADER_X_PAD
    ld e,1
    jp gfx_fill_rect
@dest_base: dw 0

; void spectrum_render_ikkle_at(const char *spec) __z88dk_fastcall (HL).
; spec[0]=row, spec[1]=col (8px char cells), spec[2]=attr (fileui_ovl.c's
; FILEUI_ATTR_*), spec[3..]=ASCIIZ text -- fileui_ovl.c's own fileui_text()
; builds exactly this layout on the stack.
;
; The first row uses the shared header position and ink. Other rows use
; the supplied column and attribute. Fills the row including glyph padding.
; Uses back_base only. Clobbers everything.
    PUBLIC _spectrum_render_ikkle_at
_spectrum_render_ikkle_at:
    ld a,(hl)
    ld (@row),a
    inc hl
    ld a,(hl)
    ld (@col),a
    inc hl
    ld a,(hl)
    ld (@attr),a
    inc hl
    ld (@text),hl

    ld hl,(back_base)
    ld (@dest_base),hl

    ld a,(@row)
    sub FILEUI_ROW_BASE
    ld l,a
    ld h,0
    add hl,hl
    add hl,hl
    ld b,h
    ld c,l
    add hl,hl
    add hl,bc
    ld de,FILEUI_CONTENT_Y_BASE
    add hl,de

; Keep the header/footer clear of the panel border and adjacent rows.
    ld a,(@row)
    cp FILEUI_ROW_BASE
    jr nz,@y_check_footer
    ld a,l
    add a,FILEUI_HEADER_Y_PAD
    jr @y_store
@y_check_footer:
    cp FILEUI_ROW_FOOTER
    jr nz,@y_normal
    ld a,l
    sub FILEUI_FOOTER_Y_PAD
    jr @y_store
@y_normal:
    ld a,l
@y_store:
    ld (@y),a

    ld a,(@row)
    cp FILEUI_ROW_BASE
    jr z,@header
    ld a,(@col)
    add a,a
    add a,a
    add a,a
    add a,FILEUI_X
    ld (@x),a

    ld a,(@attr)
    cp FILEUI_ATTR_SECTION
    jr nz,@item
    ld a,(@y)
    add a,FILEUI_SECTION_RULE_OFFSET
    ld c,a
    ld hl,(@dest_base)
    call fileui_draw_rule
    jr @normal
@item:
    cp FILEUI_ATTR_FOCUS
    ld a,FILEUI_COLOR_FOCUS
    jr z,@color_done
    ld a,(@attr)
    cp FILEUI_ATTR_SAVED
    jr z,@normal
    ld a,FILEUI_MUTED_INK
    jr @color_done
@header:
    ld a,FILEUI_HEADER_TEXT_X
    ld (@x),a
@normal:
    ld a,FILEUI_COLOR_NORMAL
@color_done:
    ld (@color),a

    ld b,FILEUI_CONTENT_B
    ld a,(@y)
    dec a
    ld c,a
    ld d,FILEUI_CONTENT_W_BYTES
    ld e,FILEUI_ROW_FILL_H
    ld a,(@color)
    rrca
    rrca
    rrca
    rrca
    and $0F
    ld hl,(@dest_base)
    call gfx_fill_rect

    ld de,(@text)
    ld a,(@x)
    ld ixl,a
    ld ixh,0
    ld a,(@y)
    ld c,a
    ld a,(@color)
    ld hl,(@dest_base)
    jp text_print
@dest_base: dw 0
@text: dw 0
@row: defb 0
@col: defb 0
@attr: defb 0
@x: defb 0
@y: defb 0
@color: defb 0
