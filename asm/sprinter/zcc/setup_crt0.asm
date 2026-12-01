; Setup/input library page, loaded at HDR asset index 20.
; Fixed JP entries are shared with gen_sprinter_cold_thunks.py.
    MODULE  sprinter_setup_crt0

    defc    crt0 = 1
    INCLUDE "zcc_opt.def"

IF !DEFINED_CRT_ORG_CODE
    defc CRT_ORG_CODE = $C000
ENDIF

    ; SP is already STACK_TOP (WIN1 resident owns it) by the time anything
    ; in this page could conceivably run; crt_init_sp.inc must not touch it.
    defc TAR__register_sp = -1
    defc TAR__clib_exit_stack_size = 32
    INCLUDE "crt/classic/crt_rules.inc"

    org     CRT_ORG_CODE

    EXTERN _setup_init, _setup_open, _setup_key, _input_poll, _input_stop, _local_erase_game
    jp _setup_init
    jp _setup_open
    jp _setup_key
    jp _input_poll
    jp _input_stop
    jp _local_erase_game
    EXTERN _confirm_key, _setup_startup
    jp _setup_startup
    jp _confirm_key
    EXTERN _local_save_game, _local_load_game, _sprinter_net_restore_event
    EXTERN _sprinter_journal_reset, _sprinter_journal_undo, _sprinter_journal_move
    jp _local_save_game
    jp _local_load_game
    jp _sprinter_net_restore_event
    jp _sprinter_journal_reset
    jp _sprinter_journal_undo
    jp _sprinter_journal_move
    EXTERN _sprinter_journal_transfer
    jp _sprinter_journal_transfer
    EXTERN _sprinter_capture_save
    jp _sprinter_capture_save
    EXTERN _sprinter_log_import
    jp _sprinter_log_import
    EXTERN _sprinter_recovery_changed, _sprinter_recovery_detach
    EXTERN _sprinter_recovery_end, _sprinter_recovery_retry
    jp _sprinter_recovery_changed
    jp _sprinter_recovery_detach
    jp _sprinter_recovery_end
    jp _sprinter_recovery_retry
    EXTERN _spectrum_info_show_game, _net_status_refresh
    EXTERN _sprinter_identity_reset, _sprinter_identity_receive, _sprinter_identity_tick
    jp _spectrum_info_show_game
    jp _net_status_refresh
    jp _sprinter_identity_reset
    jp _sprinter_identity_receive
    jp _sprinter_identity_tick

start:
    call    crt0_init       ; defensive trap; entry table is the real API
halt_forever:
    halt
    jr      halt_forever

    INCLUDE "crt/classic/crt_runtime_selection.inc"
    INCLUDE "crt/classic/crt_section.inc"
