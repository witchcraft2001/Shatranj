#!/usr/bin/env python3
"""Resolve the resident API called from the Sprinter FILE bank."""
import sys
from pathlib import Path

from gen_sprinter_cold_defs import parse_map, render

names = """spectrum_restore_decode spectrum_net_background_drain
gui_log_ply gui_log_row spectrum_render_moves sprinter_stj_stage_copy sprinter_log_restored sprinter_journal_transfer
sprinter_journal_reset spectrum_overlay_exec_cached""".split()
Path(sys.argv[2]).write_text(render(parse_map(Path(sys.argv[1])), names))
