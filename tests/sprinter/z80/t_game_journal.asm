; Run the shipped journal, using committed board cells and a seeded ply.
    device noslot64k
    org 0
    jp start
    include "net_test_harness.inc"
    include "fixed_layout.inc"
    include "setup_test_defs.inc"

journal equ #e000
expected_ep equ 28 | (19 << 6)
expected_promo equ 8 | (0 << 6) | (4 << 12)

start:
    ld sp,#3f00
    call t_begin
    ld a,#2a                  ; LD HL,(nn) / RET returns the fixture ply
    ld (setup_spectrum_gui_log_ply_get),a
    ld hl,ply
    ld (setup_spectrum_gui_log_ply_get+1),hl
    ld a,#c9
    ld (setup_spectrum_gui_log_ply_get+3),a
    ; This flat harness drives the Setup journal without bank switching.
    ld (setup_sprinter_stats_event),a

    ld hl,0
    ld de,0
    call reset

    ld a,'P'
    ld (LOWRAM_CHESS_BOARD_ADDR+19),a
    ld a,1
    ld (setup_side_to_move),a
    ld hl,ep
    call record
    ld hl,(setup_sprinter_last_committed_move)
    dec hl
    ld a,h
    or l
    ld a,1
    call t_expect_z
    ld hl,(journal)
    ld de,expected_ep
    or a
    sbc hl,de
    ld a,2
    call t_expect_z
    ld a,(setup_sprinter_last_committed_move+5)
    cp 'p'
    ld a,3
    call t_expect_z
    ld a,(setup_sprinter_last_committed_move+8)
    cp 7
    ld a,4
    call t_expect_z

    ld a,'n'
    ld (LOWRAM_CHESS_BOARD_ADDR),a
    xor a
    ld (setup_side_to_move),a
    ld hl,1
    ld (ply),hl
    ld hl,promote
    call record
    ld hl,(journal+2)
    ld de,expected_promo
    or a
    sbc hl,de
    ld a,5
    call t_expect_z

    call setup_sprinter_journal_undo
    ld hl,(journal+4)
    ld de,#8000
    or a
    sbc hl,de
    ld a,6
    call t_expect_z
    ld hl,(setup_sprinter_journal_count)
    ld de,3
    or a
    sbc hl,de
    ld a,7
    call t_expect_z

    ld a,'K'
    ld (LOWRAM_CHESS_BOARD_ADDR+62),a
    ld hl,castle
    call record
    ld hl,(journal+6)
    ld de,60 | (62 << 6)
    or a
    sbc hl,de
    ld a,12
    call t_expect_z
    ld a,(setup_sprinter_last_committed_move+5)
    cp '.'
    ld a,13
    call t_expect_z

    ; A full journal resets its partial base and keeps the game's ply.
    ld hl,4096
    ld (setup_sprinter_journal_count),hl
    ld hl,123
    ld (ply),hl
    ld hl,promote
    call record
    ld hl,(setup_sprinter_journal_count)
    ld a,h
    or l
    ld a,8
    call t_expect_z
    ld a,(setup_sprinter_journal_partial)
    cp 1
    ld a,9
    call t_expect_z
    ld hl,(setup_sprinter_journal_base_ply)
    ld de,124
    or a
    sbc hl,de
    ld a,10
    call t_expect_z

    ; A takeback over an unavailable base moves the base without an undo record.
    call setup_sprinter_journal_undo
    ld hl,(setup_sprinter_journal_base_ply)
    ld de,123
    or a
    sbc hl,de
    ld a,11
    call t_expect_z
    call t_end
    ld hl,TEST_RESULT
    ld de,journal
    ld bc,4
    ldir
    halt

reset:
    push hl
    push de
    call setup_sprinter_journal_reset
    pop de
    pop hl
    ret

record:
    push hl
    ld hl,clocks
    push hl
    call setup_sprinter_journal_move
    pop de
    pop hl
    ret

ply: dw 0
ep: db 28,19,'.',15,19
promote: db 8 | #80,0,'R',15,#ff
castle: db 60,62,'.',15,#ff
clocks: db 4,0,0,0,1,7

    ds #4000-$,0
    incbin "resident.bin"
    assert $ == #c000
    incbin "setup_page.bin"
