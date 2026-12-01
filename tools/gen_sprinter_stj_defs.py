#!/usr/bin/env python3
"""Resolve resident entry points called by the two save service banks."""
import sys
from pathlib import Path

from gen_sprinter_cold_defs import parse_map, render
from gen_sprinter_platform_defs import PLATFORM_SYMBOLS

file_names = """spectrum_restore_decode spectrum_net_background_drain
sprinter_log_import sprinter_stj_stage_copy sprinter_log_restored sprinter_journal_transfer
sprinter_journal_reset spectrum_overlay_exec_cached sprinter_stj_pending
spectrum_gui_notify net_active game_over restore_rx_mask control_retry_count
pending_retry_timer saveload_b64_pending spectrum_board_snapshot_save
spectrum_board_snapshot_restore spectrum_board_check_state spectrum_gui_reset_move_log
spectrum_gui_log_ply_get net_op_busy net_send_busy net_drop net_set_turn_label_from_side
netchesszx_host_color netchesszx_session_role spectrum_net_send_text spectrum_restore_build_b64
spectrum_gui_is_board_flipped spectrum_gui_set_board_view spectrum_gui_reset_chat
spectrum_gui_notify_success spectrum_gui_set_turn_label sprinter_timer_snapshot
sprinter_timer_restore sprinter_recovery_changed sprinter_recovery_ack_wait
selection_clear saveload_full_redraw restore_chunk_have restore_prompt_pending
restore_net_clear net_send_failed takeback_clear arm_retry restore_send_chunks
net_status_refresh netchesszx_local_color netchesszx_session_peer_ready_state""".split()

recovery_names = """spectrum_restore_decode sprinter_stj_stage_copy sprinter_stj_pending
sprinter_stj_recovery_history sprinter_journal_transfer sprinter_capture_save
sprinter_recovery_epoch sprinter_recovery_events sprinter_recovery_seat
sprinter_recovery_working sprinter_recovery_ack_wait sprinter_recovery_retry
net_active confirm_action sprinter_resume_state sprinter_resume_snapshot
netchesszx_session_peer_ready_state netchesszx_session_role netchesszx_host_color
netchesszx_local_color restore_rx_mask spectrum_gui_notify spectrum_gui_game_timer_start
handle_menu_action gui_tick_last_frame
spectrum_gui_fileui_visible spectrum_net_send_text restore_net_clear net_drop""".split()

names = recovery_names if sys.argv[1] == "recovery" else file_names
Path(sys.argv[3]).write_text(render(parse_map(Path(sys.argv[2])),
                                   [name for name in names if name not in PLATFORM_SYMBOLS]))
