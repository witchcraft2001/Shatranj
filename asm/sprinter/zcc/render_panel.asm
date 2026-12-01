; Shared FILE, Setup, NET and statistics panel renderer, in the FILE bank.
    MODULE render_panel
    EXTERN gfx_fill_rect, text_print, back_base
    EXTERN BOARD_X, BOARD_Y, BOARD_COLS, BOARD_ROWS, BOARD_CELL_W, BOARD_CELL_H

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
; A statistics piece uses one bitmap index in spec[3] instead.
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
    ld l,a
    ld h,0
    add hl,hl
    add hl,hl
    add hl,hl
    ld de,FILEUI_X
    add hl,de
    ld (@x),hl

    ld a,(@attr)
    cp $18                     ; statistics piece miniature
    jr nz,@value
    jp @miniature
@value:
    cp $17                     ; statistics value, over an already painted row
    jr nz,@section
    ld a,FILEUI_COLOR_NORMAL
    ld (@color),a
    jr @print
@section:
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
    ld hl,FILEUI_HEADER_TEXT_X
    ld (@x),hl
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

@print:
    ld de,(@text)
    ld ix,(@x)
    ld a,(@y)
    ld c,a
    ld a,(@color)
    ld hl,(@dest_base)
    jp text_print

; Draw each source bit as two horizontal pixels in Sprinter's 640px mode.
@miniature:
    ld hl,(@text)
    ld a,(hl)
    add a,a
    add a,a
    add a,a
    ld e,a
    ld d,0
    ld hl,@piece_rows
    add hl,de
    ld (@mini_rows),hl
    ld hl,(@x)
    srl h
    rr l
    ld a,l
    ld (@mini_x),a
    ld a,(@y)
    ld c,a
    ld b,8
@mini_scan:
    push bc
    ld hl,(@mini_rows)
    ld e,(hl)
    inc hl
    ld (@mini_rows),hl
    ld a,(@mini_x)
    ld d,a
    ld b,8
@mini_pixel:
    sla e
    jr nc,@mini_next
    push bc
    push de
    ld b,d
    ld d,1
    ld e,d
    ld a,FILEUI_COLOR_NORMAL
    ld hl,(@dest_base)
    call gfx_fill_rect
    pop de
    pop bc
@mini_next:
    inc d
    djnz @mini_pixel
    pop bc
    inc c
    djnz @mini_scan
    ret

; Default Spectrum silhouettes from assets/spectrum/chess_pieces_16x16.asm.
; As in gs_miniature, reduce each 2x2 block to one bit with thresholds 1
; for black outlines and 2 for white fills. Order: Q R B N P per color.
@piece_rows:
    defb $18,$18,$ff,$e7,$7e,$7e,$42,$7e ; black queen
    defb $7e,$7e,$7e,$24,$24,$24,$7e,$7e
    defb $18,$18,$3c,$2c,$24,$3c,$3c,$3c
    defb $28,$64,$fc,$f2,$16,$24,$24,$7e
    defb $00,$18,$18,$18,$3c,$3c,$3c,$00
    defb $18,$99,$ff,$ff,$ff,$7e,$bd,$7e ; white queen
    defb $7e,$7e,$5a,$3c,$3c,$3c,$7e,$7e
    defb $18,$18,$3c,$7e,$3a,$3c,$3c,$7e
    defb $18,$7c,$fe,$fe,$5e,$3e,$7e,$7e
    defb $00,$18,$18,$3c,$3c,$5a,$7e,$3c
@mini_x: defb 0
@mini_rows: defw 0
@dest_base: dw 0
@text: dw 0
@row: defb 0
@col: defb 0
@attr: defb 0
@x: defw 0
@y: defb 0
@color: defb 0
