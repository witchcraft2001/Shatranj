#!/usr/bin/env python3
"""Check the Setup JP ABI and all baked resident addresses against this build."""
from pathlib import Path
import re
from gen_sprinter_cold_thunks import SETUP_PAGE_ENTRIES, parse_map
root = Path(__file__).resolve().parent.parent
build = root / 'build/sprinter'
symbols = parse_map(build / 'setup_image.map')
resident = parse_map(build / 'resident_c.map')
page = (build / 'setup_page.bin').read_bytes()
assert len(page) == 16384
for name, address in SETUP_PAGE_ENTRIES.items():
    offset = address - 0xc000
    assert page[offset] == 0xc3, (name, 'JP missing')
    assert int.from_bytes(page[offset+1:offset+3], 'little') == symbols[name], (name, 'wrong target')
for name, value in re.findall(r'^defc _(\w+) = \$([0-9A-F]+)', (build / 'generated/setup_defs.asm').read_text(), re.M):
    assert int(value,16) == resident[name], (name, 'stale resident bridge')
    assert 0x4000 <= resident[name] < 0xc000, (name, 'not always mapped')
print('[OK] Setup page JP ABI and resident bridge')
