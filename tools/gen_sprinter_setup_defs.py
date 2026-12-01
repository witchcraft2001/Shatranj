#!/usr/bin/env python3
"""Bridge the Setup page only to its always-mapped resident entry points."""
import sys
from gen_sprinter_cold_defs import parse_map, render
names = """spectrum_render_fileui_frame spectrum_render_ikkle_at spectrum_gui_notify
spectrum_gui_set_status pad_isa_read net_active handle_menu_action confirm_action""".split()
from gen_sprinter_platform_defs import PLATFORM_SYMBOLS
names = [n for n in names if n not in PLATFORM_SYMBOLS]
from pathlib import Path
Path(sys.argv[2]).write_text(render(parse_map(Path(sys.argv[1])), names))
