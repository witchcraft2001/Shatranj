; Selected-controller sampling, adapted from Headball/egg_shot's nine
; SEL phases and strict SprinterJoy type validation. DRAM uses port $1F.
SECTION code_user
PUBLIC _pad_read, _pad_stop
EXTERN _pad_isa_read
_pad_read:
    ld a,l
    cp 3
    jp z,isa_read
    ld (connection),a
    di
    cp 2
    call z,lpt_start
    ld hl,phases
    ld e,9
    ld d,$E0
phase:
    ld a,(connection)
    cp 2
    jr z,lpt_phase
    ld a,5
    out ($1B),a
    ld a,d
    out ($1B),a
    ld b,8
settle:
    djnz settle
    ld a,$E0
    in a,($1F)
    jr sampled
lpt_phase:
    ld a,d
    and $80
    or $40
    out ($1E),a
    ld b,8
lpt_settle:
    djnz lpt_settle
    xor a
    in a,($1C)
    cpl
sampled:
    and $3F
    ld (hl),a
    inc hl
    ld a,d
    xor $80
    ld d,a
    dec e
    jr nz,phase
    call _pad_stop
    ei
decode:
    ld hl,0
    ld a,(phases+1)
    ld d,a
    and 3
    cp 3
    jp nz,invalid
    ld a,(phases+2)
    ld e,a
    and 3
    cp 3
    jp z,invalid
    ld a,d
    xor e
    and 12
    jp nz,invalid
    ld h,1
    ld a,(phases+5)
    and 15
    cp 15
    jr nz,three
    ld a,(phases+7)
    and 5
    jr nz,three
    inc h
    jr keys
three:
    ld a,(phases+3)
    cp d
    jr nz,invalid
    ld a,(phases+4)
    cp e
    jr nz,invalid
keys:
    ld a,d
    and $30
    rlca
    rlca
    or e
    ld l,a
    ret
invalid:
    ; Digital Kempston does not react to SEL: require all nine phases to
    ; agree, reject floating $3F and contradictory direction pairs.
    ld hl,phases
    ld a,(hl)
    bit 5,a
    jr nz,absent
    ld c,a
    and 3
    cp 3
    jr z,absent
    ld a,c
    and 12
    cp 12
    jr z,absent
    ld b,9
constant:
    ld a,(hl)
    cp c
    jr nz,absent
    inc hl
    djnz constant
    ld l,c
    ld h,3
    ret
absent:
    ld hl,0
    ret
; SJTEST reports U,D,L,R. Convert just the directions into R,L,D,U.
isa_read:
    call _pad_isa_read
    ld a,l
    and $F0
    bit 0,l
    jr z,isa_down
    or $08
isa_down:
    bit 1,l
    jr z,isa_left
    or $04
isa_left:
    bit 2,l
    jr z,isa_right
    or $02
isa_right:
    bit 3,l
    jr z,isa_done
    or $01
isa_done:
    ld l,a
    ret
lpt_start:
    ld a,$CF
    out ($1D),a
    ld a,$3F
    out ($1D),a
    ld a,5
    out ($19),a
    ld a,$E2
    out ($19),a
    ret
; Restore BIOS/DSS printer and keyboard defaults after EACH LPT sample.
; No ownership of the printer pins remains during DSS or DLL calls.
_pad_stop:
    ld a,(connection)
    cp 2
    ret nz
    ld a,$C0
    out ($1E),a
    ld a,$0F
    out ($1D),a
    out ($1D),a
    ld a,5
    out ($19),a
    ld a,$62
    out ($19),a
    xor a
    ld (connection),a
    ret
SECTION bss_user
connection: defs 1
phases: defs 9
