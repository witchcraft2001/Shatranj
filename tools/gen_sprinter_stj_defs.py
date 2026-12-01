#!/usr/bin/env python3
"""Resolve the resident API called from the Sprinter FILE bank."""
import sys
from pathlib import Path

from gen_sprinter_cold_defs import parse_map, render

names = """spectrum_restore_decode spectrum_net_background_drain
sprinter_log_import sprinter_stj_stage_copy sprinter_log_restored sprinter_journal_transfer
sprinter_journal_reset spectrum_overlay_exec_cached sprinter_stj_pending
sprinter_capture_save sprinter_recovery_epoch sprinter_recovery_events sprinter_recovery_seat
sprinter_recovery_working sprinter_recovery_ack_wait sprinter_recovery_retry""".split()
Path(sys.argv[2]).write_text(render(parse_map(Path(sys.argv[1])), names))
