; HUD painters in the FILE bank. Text inputs use the caller's stack or
; fixed low RAM, so they remain valid while WIN3 is mapped here.
    MODULE render_hud
    SECTION code_user
    EXTERN gfx_fill_rect, text_print, back_base
    EXTERN rtc_sample, rtc_valid, rtc_hour, rtc_minute
    EXTERN STATUS_Y, MOVE_Y, MENU_Y, PANEL_X, PANEL_MOVES_Y, PANEL_CHAT_Y
    EXTERN LOWRAM_MOVE_LOG_ADDR, LOWRAM_CHAT_LOG_ADDR

; --- status-bar clock -------------------------------------------------------
;
; A=value (0-99, only 0-59 ever occurs for rtc_minute/rtc_second and 0-23
; for rtc_hour), DE=dest (2 bytes, writes ASCII tens digit then ones
; digit -- no NUL, caller owns the byte after). Clobbers AF, BC, DE.
format2decimal:
    ld b,0
@tens_loop:
    cp 10
    jr c,@tens_done
    sub 10
    inc b
    jr @tens_loop
@tens_done:
    ld c,a
    ld a,b
    add a,'0'
    ld (de),a
    inc de
    ld a,c
    add a,'0'
    ld (de),a
    ret

; Same box-colour reasoning as COORD_COLOR above: bg=0 blends into real
; black once clear_bg_signal (video.asm) runs, so this routine's call site
; in main.c must likewise come BEFORE clear_bg_signal, not after.
STATUS_COLOR EQU $01
; STATUS_CLOCK_W=28 and the 8px right margin are S4's own proven metric
; (scene_s4.asm, commit 2bf4680, MAME-confirmed 2026-08-10) for a 5-glyph
; AFNT string in this band -- "--:--" measured at 3,3,2,3,3 packed byte-
; columns x 2px = 28px; digits use the same glyph-width class, so "HH:MM"
; fits the same box. Recovered from that commit rather than re-guessed
; (S4's file is deleted, plan D4, but still in git history).
STATUS_CLOCK_W EQU 28
STATUS_CLOCK_X EQU 640-8-STATUS_CLOCK_W
STATUS_CLOCK_Y EQU STATUS_Y+2 ; vertically centre an 8px glyph in the
                               ; 12px-tall STATUS band (render_layout.json)

; No arguments. Samples the RTC (rtc_sample, video.asm) and paints
; "HH:MM" at a fixed position on the right of the STATUS band into both
; VRAM buffers, or "--:--" if no RTC is present/valid -- same boot-time-
; paint precedent as render_board_full/render_coord_labels (a live
; per-frame clock needs the frame loop to call something, which nothing
; does yet -- this is one snapshot taken at boot, like everything else
; main() paints). Must run under EI (rtc_sample RSTs into DSS, see its own
; file banner) and before clear_bg_signal, same load-bearing order as
; render_coord_labels. Clobbers everything.
    PUBLIC render_status_clock
render_status_clock:
    PUBLIC _render_status_clock
    defc _render_status_clock = render_status_clock
    call rtc_sample
    ld a,(rtc_valid)
    or a
    jr nz,@have_time

    ld hl,@label_buf
    ld (hl),'-'
    inc hl
    ld (hl),'-'
    inc hl
    ld (hl),':'
    inc hl
    ld (hl),'-'
    inc hl
    ld (hl),'-'
    inc hl
    ld (hl),0
    jr @paint_setup

@have_time:
    ld a,(rtc_hour)
    ld de,@label_buf
    call format2decimal
    ld a,':'
    ld (@label_buf+2),a
    ld a,(rtc_minute)
    ld de,@label_buf+3
    call format2decimal
    xor a
    ld (@label_buf+5),a

@paint_setup:
    ld hl,(back_base)
    jp @paint
@paint:
    ld (@dest_base),hl
    ld de,@label_buf
    ld ix,STATUS_CLOCK_X
    ld c,STATUS_CLOCK_Y
    ld a,STATUS_COLOR
    ld hl,(@dest_base)
    jp text_print
@dest_base: dw 0
@label_buf: defb 0,0,0,0,0,0

; --- status-bar connection text -------------------------------------------
;
; Left side of the STATUS band, paired with render_status_clock's RTC
; readout on the right (same Y). "NO SESSION" is a literal, honest
; placeholder, not invented status text: substep 4 (plan D5) is what
; wires a real hot-seat pseudo-transport and gives this a real state to
; report -- nothing before that point has any session/connection to
; describe.
STATUS_TEXT_COLOR EQU $01
STATUS_TEXT_X EQU 8
status_text_msg:
    defb "NO SESSION",0

; Erase width of the LIVE status text (_spectrum_render_status/_error,
; this file's own status-bar section further down): generous, clear of
; STATUS_CLOCK_X. Defined up here rather than next to its users so HINT_X
; below can be derived from it without a forward EQU reference -- the two
; must agree or a live status repaint would erase part of the hint.
STATUS_TEXT_W_BYTES EQU 106

; S9 (exit-to-DSS + chat discoverability): a static keybinding hint,
; painted once here (boot-time, two-pass, same precedent as status_text_
; msg above -- nothing ever repaints this cell again). Positioned past the
; right edge of STATUS_TEXT_W_BYTES's erase zone (8 + 106*2 = 220px) plus
; an 8px gap, even as text_print's IX requires, so a live spectrum_gui_
; set_status()/_error() repaint never touches it, and well clear of
; STATUS_CLOCK_X
; (604px, hint end 228+160=388) with an AFNT640 proportional font averaging
; under 6px/glyph for 30 characters. The STATUS band is full-width
; (render_layout.json) -- the info panel (PANEL_X=408) only spans the MAIN
; band, so a hint that runs past x=408 overlaps nothing. Dim/muted colour
; (fg=13) so it reads as chrome, not a status message.
;
; The erase zone is only half the story: text_print paints the background
; colour behind every glyph it stages, so what a live status repaint
; actually blacks out is max(erase zone, printed string). gui.c used to
; space-pad the status text to a fixed 53 characters, which ran 14px PAST
; the erase zone and ate this hint's first two glyphs (human tester
; screenshot, S9 MAME run 2026-08-16) -- fixed at the source (gui.c's
; build_status_line no longer pads on Sprinter, where the renderer
; pre-erases anyway), with this 8px gap as the belt-and-braces half.
HINT_COLOR EQU $0D             ; bg=0, fg=13 (hud_muted)
HINT_GAP EQU 8                 ; px between the erase zone and the hint
HINT_X EQU STATUS_TEXT_X+STATUS_TEXT_W_BYTES*2+HINT_GAP
hint_msg:
    defb "TAB menu  ENTER chat  ESC exit",0

; No arguments. Paints the connection-status placeholder and the static
; keybinding hint into the back buffer. Clobbers everything.
    PUBLIC render_status_text
render_status_text:
    PUBLIC _render_status_text
    defc _render_status_text = render_status_text
    ld hl,(back_base)
    jp @paint
@paint:
    ld (@dest_base),hl
    ld de,status_text_msg
    ld ix,STATUS_TEXT_X
    ld c,STATUS_CLOCK_Y
    ld a,STATUS_TEXT_COLOR
    ld hl,(@dest_base)
    call text_print
    ld de,hint_msg
    ld ix,HINT_X
    ld c,STATUS_CLOCK_Y
    ld a,HINT_COLOR
    ld hl,(@dest_base)
    jp text_print
@dest_base: dw 0

; --- clocks and timers (S5-finish step 1, gui.c-driven) ---------------------
;
; gui.c owns the wall clock / GAME timer / TURN timer state and formatting
; (put_hhmm/put_move_timer/build_game_timer_line, src/spectrum/ui/gui.c);
; these routines only paint what gui.c already decided to draw. The one-
; shot render_status_clock above (boot-time RTC snapshot) predates this
; integration and is superseded once main.c's frame loop starts calling
; spectrum_gui_tick()/spectrum_gui_set_clock() (S5-finish step 1 wiring) --
; left in place rather than deleted since nothing calls it yet in this
; pass, and removing a still-referenced boot routine is a needless risk
; for a size-measurement-only step.
CLOCK_ERROR_COLOR EQU $0B      ; bg=0,fg=11(hud_error) -- palette.json

; HL=text (__z88dk_fastcall, ASCIIZ, resident RAM -- gui.c's own stack
; buffer, never WIN0/WIN3, same contract text640.asm's own file banner
; documents). Paints the wall-clock string at the same fixed position
; render_status_clock's boot snapshot already used.
;
; F1 (2026-08-12, S5-finish plan D11): single-pass (back_base only), same
; discipline as game_timer_paint -- gui.c's own render_clock_only already
; gates this to "text actually changed" (its own strcmp against last_
; clock_line), reached at most once per spectrum_gui_tick() ~1Hz cadence,
; so no flip-storm risk. Clobbers everything.
    PUBLIC _spectrum_render_clock
_spectrum_render_clock:
    ex de,hl
    ld ix,STATUS_CLOCK_X
    ld c,STATUS_CLOCK_Y
    ld a,STATUS_COLOR
    ld hl,(back_base)
    jp text_print

GAME_TIMER_X EQU PANEL_X
GAME_TIMER_Y EQU MOVE_Y+2
GAME_TIMER_X_BYTE EQU PANEL_X/2
GAME_TIMER_TEXT_LEN EQU 23         ; NETCHESSZX_GAME_TIMER_TEXT_SIZE, layout.h
GAME_TIMER_LINE_W_BYTES EQU 92     ; erase width covering the whole line
                                    ; (written out, not GAME_TIMER_TEXT_LEN*4
                                    ; -- z80asm EQU multiplication unproven in
                                    ; this codebase, every existing EQU
                                    ; expression here only ever divides, e.g.
                                    ; LOGO_STRIDE)
GAME_TIMER_CACHE_SIZE EQU 24       ; GAME_TIMER_TEXT_LEN+1 (NUL), mirrors
                                    ; gui.c's own game_timer_line[24]

; text640.asm's text_print is PROPORTIONAL: .prescan sums each character's
; own font.bin packed-column width, not a fixed cell -- so a per-character
; delta redraw cannot reposition just the changed glyph at a fixed
; index*N pixel offset the way an earlier draft of this routine did (index*4
; bytes erase / index*8px text_print IX, as if the font were monospace).
; That only agreed with the real proportional layout at index 0; by the time
; TURN's seconds digits (index 20-21) came up, the drift was large enough to
; land in blank space clear of "TURN:00m00s" instead of on top of it --
; confirmed a real bug by a human MAME screenshot 2026-08-11 (docs/sprinter-
; testnotes/S5.md P14), not a cosmetic nit.
;
; Fixed by caching gui.c's own game_timer_line locally (game_timer_cache
; below, seeded by _spectrum_render_game_timer_clear every force-redraw,
; which per gui.c's own render_game_timer_only always precedes any delta
; call) and having BOTH routines paint through the same full-line text_print
; call -- text_print itself is then the only thing that ever computes glyph
; position, so the delta path can no longer disagree with the clear path
; about where a character lands. The per-character-pixel-write optimisation
; this trades away was never load-bearing: render_game_timer_only (gui.c)
; only reaches here once every 50 frames (~1Hz, spectrum_gui_tick), and
; docs/sprinter-render-budget.md's own measurement puts a full 38-char
; proportional line at 3.68ms -- this line is 23 chars, comfortably inside a
; once-a-second budget.
game_timer_cache:
    defs GAME_TIMER_CACHE_SIZE,' '

; HL=text (source line, up to GAME_TIMER_CACHE_SIZE bytes). Copies text into
; game_timer_cache, falls through to game_timer_paint. Clobbers everything.
game_timer_seed_and_paint:
    ld de,game_timer_cache
    ld bc,GAME_TIMER_CACHE_SIZE
    ldir

; No arguments. Paints game_timer_cache's current content at the fixed
; timer-line position.
;
; S5-finish plan D11 (buffer flip), F1: migrated to single-pass (back_base
; only) 2026-08-12, same reasoning as render_square/draw_frame_at (F0's
; own file-banner comment) -- this was the last remaining two-pass writer
; still painting directly into whichever buffer is live, so its own
; erase-then-redraw (gfx_fill_rect blanks the line, text_print then
; redraws it) was visible mid-repaint on screen exactly like P14's
; original tearing symptom this whole flip mechanism exists to fix.
; Reported by the human tester as "таймер мерцает" once the cursor/
; selection chain (F0) was confirmed fixed -- not a new regression, this
; call site was simply always out of F0's scope. gui.c's own render_
; game_timer_only already gates this to ~once a second (its own internal
; cadence), so no flip-storm risk migrating it (see [[sprinter-flip-
; storm-gotcha]]-equivalent check every F1 migration needs). Clobbers
; everything.
game_timer_paint:
    ld hl,(back_base)
    ld (@dest_base),hl
    ld b,GAME_TIMER_X_BYTE
    ld c,GAME_TIMER_Y
    ld d,GAME_TIMER_LINE_W_BYTES
    ld e,8
    xor a
    call gfx_fill_rect
    ld de,game_timer_cache
    ld ix,GAME_TIMER_X
    ld c,GAME_TIMER_Y
    ld a,STATUS_COLOR
    ld hl,(@dest_base)
    jp text_print
@dest_base: dw 0

; HL=text (__z88dk_fastcall, ASCIIZ, up to GAME_TIMER_TEXT_LEN chars).
; Erases the whole timer-line cell and redraws it -- used when gui.c's
; timer_force_redraw flag is set (timer just started, or after a menu
; toggle). Also the sole place game_timer_cache is seeded from gui.c's real
; content, so this must run before any _spectrum_render_game_timer_char call
; -- true today (spectrum_gui_game_timer_start/_stop and the force-redraw
; branch of render_game_timer_only always call this first). Clobbers
; everything.
    PUBLIC _spectrum_render_game_timer_clear
_spectrum_render_game_timer_clear:
    jp game_timer_seed_and_paint

; HL=spec (__z88dk_fastcall): spec[0]=index(0-22), spec[1]=char,
; spec[2]=is_space(0/1). Updates game_timer_cache[index] and repaints the
; WHOLE line through game_timer_paint -- see that routine's own comment for
; why a true per-character delta paint doesn't work against a proportional
; font. Clobbers everything.
    PUBLIC _spectrum_render_game_timer_char
_spectrum_render_game_timer_char:
    ld a,(hl)
    ld (@index),a
    inc hl
    ld a,(hl)
    ld (@char),a
    inc hl
    ld a,(hl)
    or a
    jr z,@have_char
    ld a,' '
    ld (@char),a
@have_char:
    ld a,(@index)
    ld hl,game_timer_cache
    ld e,a
    ld d,0
    add hl,de
    ld a,(@char)
    ld (hl),a
    jp game_timer_paint
@index: defb 0
@char: defb 0

; Sprinter's MENU band (y=16-28) and MOVE band (y=28-40) are two separate
; rows, unlike ZX where the menu bar and the GAME/TURN timer strip share
; one row (screen.asm's own menu_visible branch exists purely for that
; overlap) -- so there is no "timer pixels double as menu pixels" case
; here, and this is a plain alias.
    PUBLIC _spectrum_render_menu_timer_char
_spectrum_render_menu_timer_char:
    jp _spectrum_render_game_timer_char

; ZX draws the turn indicator on its own row (screen.asm's
; NETCHESSZX_TOP_TURN_ROW), separate from the GAME/TURN timer strip.
; Sprinter has no equivalent free row inside the MOVE band (already the
; timer line above) or the panel (which starts at the column headers) --
; the right-hand end of the MENU band (y=16-28) is otherwise blank once
; the static tab row's text ends, well short of PANEL_X=408, so that is
; where this lands. Not a ported ZX position; a Sprinter-specific choice,
; documented rather than silently invented.
TURN_LABEL_X EQU PANEL_X
TURN_LABEL_Y EQU MENU_Y+2
TURN_LABEL_W_BYTES EQU 48         ; room for "Opponent turn"

; L=mode (__z88dk_fastcall, single byte). 0=WHITE,1=BLACK,2=WHITE+check,
; 3=BLACK+check,4=CLEAR,5=Your turn,6=Opponent turn.
; Erases the label cell, then draws the matching fixed string
; (blank for CLEAR/unrecognised).
;
; F1 (2026-08-12, S5-finish plan D11): single-pass (back_base only) --
; event-driven (spectrum_gui_set_turn_label, called on move/game start/
; stop, never per-frame), so no flip-storm risk. Clobbers everything.
    PUBLIC _spectrum_render_turn_label
_spectrum_render_turn_label:
    ld a,l
    ld (@mode),a

    ld hl,(back_base)
    ld (@dest_base),hl
    ld b,TURN_LABEL_X/2
    ld c,TURN_LABEL_Y
    ld d,TURN_LABEL_W_BYTES
    ld e,8
    xor a
    call gfx_fill_rect

    ld a,(@mode)
    cp 7
    ret nc
    add a,a
    ld e,a
    ld d,0
    ld hl,@messages
    add hl,de
    ld e,(hl)
    inc hl
    ld d,(hl)
    ld a,d
    or e
    ret z                       ; CLEAR -- erase only
    ld ix,TURN_LABEL_X
    ld c,TURN_LABEL_Y
    ld a,STATUS_COLOR
    ld hl,(@dest_base)
    jp text_print
@dest_base: dw 0
@mode: defb 0
@messages:
    defw @white_msg,@black_msg,@white_chk_msg,@black_chk_msg,0,@your_msg,@opponent_msg
@white_msg: defb "WHITE",0
@black_msg: defb "BLACK",0
@white_chk_msg: defb "WHITE!",0
@black_chk_msg: defb "BLACK!",0
@your_msg: defb "Your turn",0
@opponent_msg: defb "Opponent turn",0

; --- status bar (S5-finish step 1) ------------------------------------------
;
; gui.c-driven replacement for render_status_text's own literal placeholder
; above: main.c's frame-loop wiring (Step 1) is what actually switches the
; STATUS band over to spectrum_gui_set_status("HOT SEAT") instead of the
; boot-time "NO SESSION" text -- both routines paint the exact same cell
; (STATUS_TEXT_X, STATUS_CLOCK_Y), so only one is actually visible once
; wired, same reasoning as the clock pair above. STATUS_TEXT_W_BYTES (the
; erase width both routines below use) is defined up in the status-text
; section next to STATUS_TEXT_X, because the S9 keybinding hint's own X is
; derived from it there.

; HL=text (__z88dk_fastcall, ASCIIZ). Erases and redraws the STATUS band's
; left-hand text.
;
; F1 (2026-08-12, S5-finish plan D11): single-pass (back_base only) --
; event-driven (spectrum_gui_set_status, not per-frame), no flip-storm
; risk. Clobbers everything.
    PUBLIC _spectrum_render_status
_spectrum_render_status:
    ld (@text),hl
    ld hl,(back_base)
    ld (@dest_base),hl
    ld b,STATUS_TEXT_X/2
    ld c,STATUS_CLOCK_Y
    ld d,STATUS_TEXT_W_BYTES
    ld e,8
    xor a
    call gfx_fill_rect
    ld de,(@text)
    ld ix,STATUS_TEXT_X
    ld c,STATUS_CLOCK_Y
    ld a,STATUS_COLOR
    ld hl,(@dest_base)
    jp text_print
@dest_base: dw 0
@text: dw 0

; Same as spectrum_render_status but in the error colour. Same F1
; single-pass migration, same reasoning (spectrum_gui_set_status_error,
; event-driven).
    PUBLIC _spectrum_render_status_error
_spectrum_render_status_error:
    ld (@text),hl
    ld hl,(back_base)
    ld (@dest_base),hl
    ld b,STATUS_TEXT_X/2
    ld c,STATUS_CLOCK_Y
    ld d,STATUS_TEXT_W_BYTES
    ld e,8
    xor a
    call gfx_fill_rect
    ld de,(@text)
    ld ix,STATUS_TEXT_X
    ld c,STATUS_CLOCK_Y
    ld a,CLOCK_ERROR_COLOR
    ld hl,(@dest_base)
    jp text_print
@dest_base: dw 0
@text: dw 0

; L=connected (__z88dk_fastcall, single byte: 0=off,1=mqtt/connecting,
; 2=on -- src/spectrum/ui/gui.c's own spectrum_gui_set_connected values).
; ZX draws this as a coloured attribute LED; there is no attribute plane
; here to repurpose the same way, and nothing in this port's own S5-finish
; wiring calls spectrum_gui_set_connected yet (Step 1 drives the STATUS
; text directly via spectrum_gui_set_status instead) -- an honest no-op
; stub rather than a half-designed indicator with no caller to validate it
; against. Revisit with a real design once S7's session wiring gives this
; a live caller.
    PUBLIC _spectrum_render_connection
_spectrum_render_connection:
    ret

; --- move list (Step 2 scope, GUI_LOG(2)) -----------------------------------
;
; ZX/Next's move list is fed by a ported overlay (GUI_LOG, id 2,
; asm/overlay/gui_log/entry_gui_log.asm's word-wrap/ply-parsing Z80
; helpers, src/spectrum/overlay/gui_log_ovl.c). Those helpers are ZX-only
; asm this port cannot link, and hot-seat has no network ply text to parse
; in the first place -- every move is generated locally, already in order.
; src/sprinter/gui_log_sprinter.c is the Sprinter-native replacement: its
; own ply counter and its own scrolling, writing into the SAME move_lines
; low-RAM layout (src/spectrum/ui/layout.h's NETCHESSZX_MOVE_* constants)
; gui.h's own spectrum_gui_add_move contract already assumes, so a later
; pass (real notation, remote moves) can extend that file without
; touching this one. MOVE_ROWS/MOVE_SLOT_SIZE/MOVE_BLACK_OFFSET below
; mirror layout.h's own values, hardcoded here rather than bridged -- same
; reasoning as this file's own VRAM_ALIAS_KEY (a fixed manifest constant,
; not shared address state).
;
; The chat panel (S9 chat pass) is real now: src/sprinter/chat_sprinter.c
; (INPUT_EDIT overlay, WIN3 page 2) owns the storage and word-wrap, into
; the SAME LOWRAM_CHAT_LOG_ADDR low-RAM layout (src/spectrum/ui/layout.h's
; NETCHESSZX_CHAT_* constants) render_chat_row below reads -- the same
; split as the move list just above, just with the producer on a WIN3
; overlay page instead of WIN1 C, since chat needs the line editor too
; (chat_sprinter.c's own header explains why both live together there).
MOVE_ROWS EQU 7                    ; layout.h NETCHESSZX_MOVE_ROWS
MOVE_SLOT_SIZE EQU 32               ; layout.h NETCHESSZX_MOVE_SLOT_SIZE
MOVE_BLACK_OFFSET EQU 18            ; layout.h NETCHESSZX_MOVE_BLACK_OFFSET
MOVE_ROW_H EQU 12                   ; same 12px rhythm as every other row band
MOVE_WHITE_X EQU PANEL_X+8          ; matches PANEL_HEADER_WHITE_X below
MOVE_BLACK_X EQU PANEL_X+104
MOVE_ERASE_X_BYTE EQU PANEL_X/2
MOVE_ERASE_W_BYTES EQU 116          ; PANEL_W(232)/2 -- the whole row width,
                                     ; one erase covers both columns
MOVE_ROW_Y_TABLE:
    defb 0,12,24,36,48,60,72        ; row*MOVE_ROW_H

; A=row(0-6). Erases and repaints one move-list row from LOWRAM_MOVE_LOG_
; ADDR+row*MOVE_SLOT_SIZE (white text at +0, black at +MOVE_BLACK_OFFSET,
; both always repainted together -- gui_log_sprinter.c never writes one
; half without the other already being correct). Single-pass (back_base):
; reachable live (a menu RESET as well as every add-move call), not
; boot-only, same discipline as every other F1-migrated routine. Clobbers
; everything.
render_move_row:
    ld (@row),a
    ld l,a
    ld h,0
    add hl,hl
    add hl,hl
    add hl,hl
    add hl,hl
    add hl,hl                       ; HL = row*32
    ld de,LOWRAM_MOVE_LOG_ADDR
    add hl,de
    ld (@line),hl

    ld a,(@row)
    ld hl,MOVE_ROW_Y_TABLE
    ld e,a
    ld d,0
    add hl,de
    ld a,(hl)
    add a,PANEL_MOVES_Y
    ld (@y),a

    ld hl,(back_base)
    ld (@dest_base),hl
    ld b,MOVE_ERASE_X_BYTE
    ld a,(@y)
    ld c,a
    ld d,MOVE_ERASE_W_BYTES
    ld e,MOVE_ROW_H
    xor a
    ld hl,(@dest_base)
    call gfx_fill_rect

    ld de,(@line)
    ld ix,MOVE_WHITE_X
    ld a,(@y)
    ld c,a
    ld a,STATUS_COLOR
    ld hl,(@dest_base)
    call text_print

    ld hl,(@line)
    ld de,MOVE_BLACK_OFFSET
    add hl,de
    ex de,hl
    ld ix,MOVE_BLACK_X
    ld a,(@y)
    ld c,a
    ld a,STATUS_COLOR
    ld hl,(@dest_base)
    jp text_print
@row: defb 0
@line: dw 0
@y: defb 0
@dest_base: dw 0

; HL=moves (__z88dk_fastcall) -- ALWAYS ignored: this file's move rows
; live at the fixed LOWRAM_MOVE_LOG_ADDR gui_log_sprinter.c and this file
; already agree on, so the passed pointer never names anything render_
; move_row does not already read itself. Full repaint of every row.
    PUBLIC _spectrum_render_moves
_spectrum_render_moves:
    xor a
@loop:
    push af
    call render_move_row
    pop af
    inc a
    cp MOVE_ROWS
    jr c,@loop
    ret

; HL=line (__z88dk_fastcall): a row-BASE pointer into LOWRAM_MOVE_LOG_ADDR
; (gui_log_sprinter.c always passes move_lines+row*MOVE_SLOT_SIZE, never
; the black-column-shifted pointer). Repaints just that one row.
    PUBLIC _spectrum_render_move_at
_spectrum_render_move_at:
    ld de,LOWRAM_MOVE_LOG_ADDR
    or a
    sbc hl,de
    ld a,l                          ; offset fits one byte (log is 224B)
    srl a
    srl a
    srl a
    srl a
    srl a                            ; /32 = row
    jp render_move_row

    PUBLIC _spectrum_render_moves_scroll
_spectrum_render_moves_scroll:
    ret

; --- chat log (S9 chat pass) -------------------------------------------
;
; CHAT_ROWS/_SLOT_SIZE mirror layout.h's NETCHESSZX_CHAT_ROWS/_SLOT_SIZE,
; same hardcoding reasoning as MOVE_ROWS/_SLOT_SIZE above. Row layout
; (chat_sprinter.c's own chat_add_line, ported from ZX's gui_log_ovl.c):
; byte 0 is the side marker ('W'/'B'/0-for-continuation-line, bit 7 a
; "control event" flag this row masks off exactly like ZX's own renderer
; does -- and 0x7f), bytes 1.. are the text ("HH:MM text" on a row's own
; first line, plain continuation text otherwise -- both start at the same
; +1 offset so this routine never needs to know which shape it is).
CHAT_ROWS EQU 9                     ; layout.h NETCHESSZX_CHAT_ROWS
CHAT_SLOT_SIZE EQU 28                ; layout.h NETCHESSZX_CHAT_SLOT_SIZE
CHAT_ROW_H EQU 8                     ; 9*8 = 72px, the whole CHAT band
CHAT_TEXT_X EQU PANEL_X+8            ; matches PANEL_HEADER_WHITE_X below
CHAT_ERASE_X_BYTE EQU PANEL_X/2
CHAT_ERASE_W_BYTES EQU 116           ; PANEL_W(232)/2 -- the whole row width
CHAT_MARKER_W_BYTES EQU 2            ; 4px side-colour marker at the left edge
CHAT_COLOR_WHITE EQU 1               ; palette 1 (text)
CHAT_COLOR_BLACK EQU 13              ; palette 13 (hud_muted)

CHAT_ROW_Y_TABLE:
    defb 0,8,16,24,32,40,48,56,64   ; row*CHAT_ROW_H

; A=row(0-8). Erases and repaints one chat-log row from LOWRAM_CHAT_LOG_
; ADDR+row*CHAT_SLOT_SIZE. Single-pass (back_base): reachable live (every
; incoming/outgoing chat line, plus a RESET_CHAT full clear), not
; boot-only. Clobbers everything.
render_chat_row:
    ld (@row),a
    ld l,a
    ld h,0
    ld d,h
    ld e,l                          ; DE = row
    add hl,hl
    add hl,hl                       ; HL = row*4
    ex de,hl                        ; DE = row*4, HL = row
    add hl,hl
    add hl,hl
    add hl,hl
    add hl,hl
    add hl,hl                       ; HL = row*32
    or a
    sbc hl,de                       ; HL = row*32 - row*4 = row*28
    ld de,LOWRAM_CHAT_LOG_ADDR
    add hl,de
    ld (@line),hl

    ld a,(@row)
    ld hl,CHAT_ROW_Y_TABLE
    ld e,a
    ld d,0
    add hl,de
    ld a,(hl)
    add a,PANEL_CHAT_Y
    ld (@y),a

    ld hl,(back_base)
    ld (@dest_base),hl
    ld b,CHAT_ERASE_X_BYTE
    ld a,(@y)
    ld c,a
    ld d,CHAT_ERASE_W_BYTES
    ld e,CHAT_ROW_H
    xor a
    ld hl,(@dest_base)
    call gfx_fill_rect

    ld hl,(@line)
    ld a,(hl)
    and $7F                         ; NETCHESSZX_CHAT_EVENT_SIDE_FLAG mask
    ld (@who),a
    jr z,@marker_done                ; 0 = continuation line, no marker

    ld b,CHAT_ERASE_X_BYTE
    ld a,(@y)
    ld c,a
    ld d,CHAT_MARKER_W_BYTES
    ld e,CHAT_ROW_H
    ld a,(@who)
    cp 'W'
    jr nz,@marker_black
    ld a,CHAT_COLOR_WHITE
    jr @marker_draw
@marker_black:
    ld a,CHAT_COLOR_BLACK
@marker_draw:
    ld hl,(@dest_base)
    call gfx_fill_rect
@marker_done:

    ld hl,(@line)
    inc hl
    ex de,hl
    ld ix,CHAT_TEXT_X
    ld a,(@y)
    ld c,a
    ld a,STATUS_COLOR
    ld hl,(@dest_base)
    jp text_print
@row: defb 0
@line: dw 0
@y: defb 0
@who: defb 0
@dest_base: dw 0

; HL=chat (__z88dk_fastcall) -- ALWAYS ignored, same reasoning as
; _spectrum_render_moves above. Full repaint of every row.
    PUBLIC _spectrum_render_chat
_spectrum_render_chat:
    xor a
@loop:
    push af
    call render_chat_row
    pop af
    inc a
    cp CHAT_ROWS
    jr c,@loop
    ret

; HL=line (__z88dk_fastcall): a row-BASE pointer into LOWRAM_CHAT_LOG_ADDR
; (chat_sprinter.c always passes chat_lines+row*CHAT_SLOT_SIZE). Repaints
; just that one row. CHAT_SLOT_SIZE (28) is not a power of two, unlike
; MOVE_SLOT_SIZE (32) above -- a subtraction loop finds the row instead of
; a shift (at most 9 iterations, the log is 252 bytes).
    PUBLIC _spectrum_render_chat_at
_spectrum_render_chat_at:
    ld de,LOWRAM_CHAT_LOG_ADDR
    or a
    sbc hl,de
    ld a,l                          ; offset fits one byte (log is 252B)
    ld b,0
@div_loop:
    cp CHAT_SLOT_SIZE
    jr c,@div_done
    sub CHAT_SLOT_SIZE
    inc b
    jr @div_loop
@div_done:
    ld a,b
    jp render_chat_row

    PUBLIC _spectrum_render_chat_scroll
_spectrum_render_chat_scroll:
    jp _spectrum_render_chat
