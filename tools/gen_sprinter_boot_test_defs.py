#!/usr/bin/env python3
"""Expose the shipped startup page's state to the flat Z80 test harness."""
from pathlib import Path
import argparse
from gen_sprinter_platform_defs import parse_sym

ap = argparse.ArgumentParser(description=__doc__)
ap.add_argument('--sym', type=Path, required=True)
ap.add_argument('--out', type=Path, required=True)
args = ap.parse_args()
symbols = parse_sym(args.sym)
names = ('boot_map_vram', 'boot_unmap', 'boot_total', 'boot_completed', 'boot_width')
args.out.write_text('; Generated from the shipped startup page.\n' +
                    ''.join(f'{n} EQU #{symbols[n]:04X}\n' for n in names))
