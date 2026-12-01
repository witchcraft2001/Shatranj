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
    EXTERN _sprinter_stj_recovery_history, _sprinter_resume_snapshot
    EXTERN _local_save_game, _local_load_game, _local_erase_game
    EXTERN _sprinter_net_restore_event, _sprinter_capture_save
    jp _sprinter_stj_recovery_history
    jp _local_save_game
    jp _local_load_game
    jp _local_erase_game
    jp _sprinter_net_restore_event
    jp _sprinter_capture_save
    jp _sprinter_resume_snapshot
    EXTERN _spectrum_render_fileui_frame, _spectrum_render_ikkle_at
    jp _spectrum_render_fileui_frame
    jp _spectrum_render_ikkle_at
start:
    halt
    jr start
    INCLUDE "crt/classic/crt_runtime_selection.inc"
    INCLUDE "crt/classic/crt_section.inc"

    INCLUDE "asm/sprinter/zcc/stj_dss.inc"
