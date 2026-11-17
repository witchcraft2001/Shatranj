; Run the shipped Sega decoder and input reducer, with raw hardware samples
; supplied as fixtures. Port timing and ISA mapping need MAME/hardware.
    device noslot64k
    org 0
    jp start
    include "harness.inc"
    include "setup_test_defs.inc"
start:
    ld sp,#7000
    call t_begin
    ld hl,three
    call decode_fixture
    ld de,#0150
    or a
    sbc hl,de
    ld a,1
    call t_expect_z
    ld hl,six
    call decode_fixture
    ld de,#0200
    or a
    sbc hl,de
    ld a,2
    call t_expect_z
    ld hl,floating
    call decode_fixture
    ld a,h
    or l
    ld a,3
    call t_expect_z
    ld hl,digital
    call decode_fixture
    ld de,#0311
    or a
    sbc hl,de
    ld a,4
    call t_expect_z
    ; Inject validated raw samples at the physical driver boundary.
    ld a,#C3
    ld (setup_pad_read),a
    ld hl,raw
    ld (setup_pad_read+1),hl
    xor a
    ld (setup_active),a
    ld (setup_last_frame),a
    ld (setup_armed),a
    ld (setup_held),a
    ld (setup_frame_counter),a
    call tick
    ld a,(polls)
    or a
    ld a,5
    call t_expect_z  ; Keyboard performs no device access
    ld a,1
    ld (setup_active),a
    ld hl,#0140
    ld (sample),hl
    call tick
    ld a,l
    or a
    ld a,6
    call t_expect_z  ; a button held during reconfiguration is suppressed
    ld hl,#0100
    ld (sample),hl
    call tick
    ld hl,#0140
    ld (sample),hl
    call tick
    ld a,l
    cp 32
    ld a,7
    call t_expect_z
    call tick
    ld a,l
    or a
    ld a,8
    call t_expect_z
    call t_end
    halt
raw:
    ld a,(polls)
    inc a
    ld (polls),a
    ld hl,(sample)
    ret
tick:
    ld hl,setup_frame_counter
    inc (hl)
    jp setup_input_poll
decode_fixture:
    ld de,setupphases
    ld bc,9
    ldir
    jp setupdecode
sample: dw 0
polls: db 0
three: db 0,#13,#10,#13,#10,3,0,3,0
six: db 0,3,0,3,0,15,0,0,0
floating: db #3F,#3F,#3F,#3F,#3F,#3F,#3F,#3F,#3F
digital: db #11,#11,#11,#11,#11,#11,#11,#11,#11
    ds #C000-$,0
    incbin "setup_page.bin"
