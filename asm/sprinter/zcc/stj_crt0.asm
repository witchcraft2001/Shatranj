; FILE codec and isolated candidate bank. The resident thunk enters at $C000.
    MODULE sprinter_stj_crt0
    defc crt0 = 1
    INCLUDE "zcc_opt.def"
    defc TAR__register_sp = -1
    defc TAR__clib_exit_stack_size = 32
    INCLUDE "crt/classic/crt_rules.inc"
    org $C000
    EXTERN _sprinter_stj_io
    jp _sprinter_stj_io
    EXTERN _sprinter_recovery_io
    jp _sprinter_recovery_io
start:
    halt
    jr start
    INCLUDE "crt/classic/crt_runtime_selection.inc"
    INCLUDE "crt/classic/crt_section.inc"

    SECTION code_user
    PUBLIC _sprinter_stj_dss
    EXTERN dfio_dss
; Fastcall HL = request (fn, argument, HL input, DE input, DE output).
; Return 0 on success or the DSS error code on carry.
_sprinter_stj_dss:
    push ix
    push hl
    pop ix
    ld c,(ix+0)
    ld a,(ix+1)
    ld l,(ix+2)
    ld h,(ix+3)
    ld e,(ix+4)
    ld d,(ix+5)
    call dfio_dss
    ld (ix+6),e
    ld (ix+7),d
    ld l,a
    jr c,stj_dss_error
    ld (ix+1),a
    ld l,0
stj_dss_error:
    ld h,0
    pop ix
    ei
    ret
