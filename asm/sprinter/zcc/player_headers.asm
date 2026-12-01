    MODULE sprinter_player_headers
    EXTERN gfx_fill_rect, text_print, back_base
    EXTERN PANEL_X, PANEL_HEADER_Y, PANEL_DIVIDER_Y
    PUBLIC _sprinter_render_player_headers

HEADER_TEXT_Y EQU PANEL_HEADER_Y+2
HEADER_WHITE_X EQU PANEL_X+8
HEADER_BLACK_X EQU PANEL_X+104
HEADER_PLATFORM_X EQU PANEL_X+188
HEADER_WIDTH EQU 108             ; packed bytes

; HL points to the white label, black label and optional platform text.
_sprinter_render_player_headers:
    push hl
    ld b,PANEL_X/2
    ld c,HEADER_TEXT_Y
    ld d,116                    ; full panel width, including the platform cell
    ld e,8
    xor a
    ld hl,(back_base)
    call gfx_fill_rect

    ld b,PANEL_X/2
    ld a,1
    call @marker
    ld b,(HEADER_BLACK_X-8)/2
    ld a,13
    call @marker

    pop hl
    ld e,(hl)
    inc hl
    ld d,(hl)
    inc hl
    push hl
    ld ix,HEADER_WHITE_X
    call @label_text
    pop hl
    ld e,(hl)
    inc hl
    ld d,(hl)
    inc hl
    push hl
    ld ix,HEADER_BLACK_X
    call @label_text
    pop hl
    ld e,(hl)
    inc hl
    ld d,(hl)
    ld ix,HEADER_PLATFORM_X
    ld a,13
    call @text

    ld c,PANEL_HEADER_Y+11
    call @rule
    ld c,PANEL_DIVIDER_Y+3
@rule:
    ld b,PANEL_X/2
    ld d,HEADER_WIDTH
    ld e,1
    ld a,13
    ld hl,(back_base)
    jp gfx_fill_rect
@marker:
    ld c,HEADER_TEXT_Y
    ld d,2
    ld e,8
    ld hl,(back_base)
    jp gfx_fill_rect
@label_text:
    ld a,1
@text:
    ld c,HEADER_TEXT_Y
    ld hl,(back_base)
    jp text_print
