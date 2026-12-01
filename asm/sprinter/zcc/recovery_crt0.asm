; Checkpoint storage and resume driver, HDR asset 28.
    MODULE sprinter_recovery_crt0
    defc crt0 = 1
    INCLUDE "zcc_opt.def"
    defc TAR__register_sp = -1
    defc TAR__clib_exit_stack_size = 32
    INCLUDE "crt/classic/crt_rules.inc"
    org $C000
    EXTERN _sprinter_recovery_io, _sprinter_resume_tick
    jp _sprinter_recovery_io
    jp _sprinter_resume_tick
start:
    halt
    jr start
    INCLUDE "crt/classic/crt_runtime_selection.inc"
    INCLUDE "crt/classic/crt_section.inc"
    INCLUDE "asm/sprinter/zcc/stj_dss.inc"
