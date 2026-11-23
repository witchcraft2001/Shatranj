#!/usr/bin/env python3
"""Pack the approved 320x256 indexed splash without resampling its pixels.

The progress track is reset to empty; firmware paints actual completed work.
All 17 RGB888 fade levels are prepared here, keeping the early loader fast.
"""
from pathlib import Path
import argparse
from PIL import Image


def pack(path):
    with Image.open(path) as image:
        if image.size != (320, 256) or image.mode != 'P':
            raise ValueError('loading artwork must be a 320x256 indexed PNG')
        palette = bytes((image.getpalette() + [0] * 768)[:768])
        if palette[253*3:254*3] != bytes(3):
            raise ValueError('palette entry 253 must be black (empty track)')
        pixels = bytearray(image.tobytes())
    for y in range(249, 252):
        pixels[y*320+17:y*320+303] = bytes([253])*286
    # Three aligned 256-byte component planes per level, for the hardware
    # horizontal-read / vertical-write palette upload used by Worms.
    planes = palette[0::3] + palette[1::3] + palette[2::3]
    levels = b''.join(bytes(c*level//16 for c in planes) for level in range(17))
    return bytes(pixels), levels


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--input', type=Path, default=Path('assets/sprinter/loading320.png'))
    ap.add_argument('--out-dir', type=Path, default=Path('build/sprinter'))
    args = ap.parse_args()
    pixels, levels = pack(args.input)
    args.out_dir.mkdir(parents=True, exist_ok=True)
    (args.out_dir/'loading_palettes.bin').write_bytes(levels)
    for i in range(5):
        (args.out_dir/f'loading_page{i}.bin').write_bytes(pixels[i*16384:(i+1)*16384])
    print('[OK] loading screen: 81920 indexed pixels, 256 RGB888 colors, 17 fade levels')


if __name__ == '__main__':
    main()
