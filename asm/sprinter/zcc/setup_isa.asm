; Always-mapped WIN1 helper: WIN3 contains ISA I/O during these reads.
; Foreground only, never called inside a network/DSS transaction. Matches
; the DSS mapping restored by UNETRTL/UNET509B, without asserting RESET.
SECTION code_user
PUBLIC _pad_isa_read
_pad_isa_read:
    ld a,h
    and 1
    add a,a
    add a,$D4
    ld d,a
    ld a,h
    and 2
    ld e,a
    ld b,3
retry:
    push bc
    di
    in a,($E2)
    push af
    ld bc,$1FFD
    ld a,$11
    out (c),a
    ld a,d
    out ($E2),a
    ld bc,$9FBD
    xor a
    out (c),a
    ld hl,$C251
    ld c,e
    ld b,0
    add hl,bc
    ld b,(hl)
    dec hl
    ld c,(hl)
    inc hl
    ld a,(hl)
    cp b
    jr nz,bad
    or a
    jr z,bad
    cp $40
    jr z,valid
    and $F0
    cp $80
    jr nz,bad
valid:
    ld h,1
    bit 7,b
    jr z,low
    inc h
low:
    ld l,c
    jr restore
bad:
    ld hl,0
restore:
    ld bc,$1FFD
    ld a,1
    out (c),a
    pop af
    out ($E2),a
    ei
    pop bc
    ld a,h
    or a
    ret nz
    djnz retry
    ret
