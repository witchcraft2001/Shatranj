#!/usr/bin/env python3
"""Bridge the always-mapped boot dependencies into the startup page."""
from pathlib import Path
import argparse
from gen_sprinter_platform_defs import parse_sym

ap = argparse.ArgumentParser(description=__doc__)
ap.add_argument('--sym', type=Path, required=True)
ap.add_argument('--out', type=Path, required=True)
args = ap.parse_args()
symbols = parse_sym(args.sym)
symbols['write_palette_bank0'] = symbols['write_palette_entry.bank0_store']
names = ('bench_init', 'video_init', 'fade_in', 'svmod_safe', 'write_palette_bank0', 'flip_mark_dirty_all')
args.out.write_text('; Generated from the actual resident symbol table.\n' +
                    ''.join(f'{n} EQU #{symbols[n]:04X}\n' for n in names))
