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
    EXTERN _video_clear_both_buffers
    jp _video_clear_both_buffers
    EXTERN _render_banner
    jp _render_banner
    EXTERN _render_coord_labels
    jp _render_coord_labels
    EXTERN _render_status_clock
    jp _render_status_clock
    EXTERN _render_status_text
    jp _render_status_text
    EXTERN _spectrum_render_clock
    jp _spectrum_render_clock
    EXTERN _spectrum_render_game_timer_clear
    jp _spectrum_render_game_timer_clear
    EXTERN _spectrum_render_game_timer_char
    jp _spectrum_render_game_timer_char
    EXTERN _spectrum_render_menu_timer_char
    jp _spectrum_render_menu_timer_char
    EXTERN _spectrum_render_turn_label
    jp _spectrum_render_turn_label
    EXTERN _spectrum_render_status
    jp _spectrum_render_status
    EXTERN _spectrum_render_status_error
    jp _spectrum_render_status_error
    EXTERN _spectrum_render_connection
    jp _spectrum_render_connection
    EXTERN _spectrum_render_moves
    jp _spectrum_render_moves
    EXTERN _spectrum_render_move_at
    jp _spectrum_render_move_at
    EXTERN _spectrum_render_moves_scroll
    jp _spectrum_render_moves_scroll
    EXTERN _spectrum_render_chat
    jp _spectrum_render_chat
    EXTERN _spectrum_render_chat_at
    jp _spectrum_render_chat_at
    EXTERN _spectrum_render_chat_scroll
    jp _spectrum_render_chat_scroll
start:
    halt
    jr start
    INCLUDE "crt/classic/crt_runtime_selection.inc"
    INCLUDE "crt/classic/crt_section.inc"

    INCLUDE "asm/sprinter/zcc/stj_dss.inc"
