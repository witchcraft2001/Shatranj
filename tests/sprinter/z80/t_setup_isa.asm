; Exercise the shipping ISA helper's slot/port selection and strict type
; validation. ticks has no MMU: fixtures stand in for the mapped ISA window.
    device noslot64k
    org 0
    jp start
    include "harness.inc"
    include "setup_test_defs.inc"
start:
    ld sp,#7000
    call t_begin
    xor a
    ld (choice),a
combination:
    ld hl,#4050
    ld (#C250),hl
    ld hl,#8001
    ld (#C252),hl
    ld a,(choice)
    ld h,a
    ld l,3
    call setup_pad_isa_read
    ld de,#0150
    ld a,(choice)
    and 2
    jr z,check
    ld de,#0201
check:
    or a
    sbc hl,de
    ld a,1
    call t_expect_z
    ld hl,choice
    inc (hl)
    ld a,(hl)
    cp 4
    jr c,combination
    ; 40h is the ONLY valid three-button type. FFh is a floating bus.
    ld a,#41
    call rejected
    ld a,#FF
    call rejected
    ld a,#90
    call rejected
    xor a
    call rejected
    ld a,#8F
    ld (#C251),a
    ld hl,#0003
    call setup_pad_isa_read
    ld a,h
    cp 2
    ld a,3
    call t_expect_z
    call t_end
    halt
rejected:
    ld (#C251),a
    ld hl,#0003
    call setup_pad_isa_read
    ld a,h
    or l
    ld a,2
    call t_expect_z
    ret
choice: db 0
    ds #4000-$,0
    incbin "resident.bin"
