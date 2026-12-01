; The final splash bitmap's page (HDR index 26) is free after boot_finish.
; The lower half is FILE candidate storage. Recovery stages in the upper half.
; Copies use an always-mapped caller buffer and return with WIN3 restored.
    SECTION code_user
    PUBLIC _sprinter_stj_stage_copy
    EXTERN WIN3_PORT

; Classic ABI (write, offset, chunk, size).
_sprinter_stj_stage_copy:
    push ix
    ld ix,0
    add ix,sp
    ld c,(ix+4)
    ld b,(ix+5)
    ld e,(ix+6)
    ld d,(ix+7)
    ld l,(ix+8)
    ld a,(ix+9)
    add a,$c0
    ld h,a
    ld a,(ix+10)
    or a
    jr z,stage_copy
    ex de,hl
stage_copy:
    di
    in a,(WIN3_PORT)
    push af
    ld a,($4022)
    out (WIN3_PORT),a
    ldir
    pop af
    out (WIN3_PORT),a
    ei
    pop ix
    ret
