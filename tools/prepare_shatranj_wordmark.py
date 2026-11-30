#!/usr/bin/env python3
"""Prepare a candidate for the white 4bpp Shatranj banner wordmark."""

from __future__ import annotations

import argparse
from pathlib import Path

from PIL import Image, ImageDraw

from build_sprinter_ui_assets import ROOT, TITLE_LOGO_H, TITLE_LOGO_W
from gen_sprinter_palette import load_palette_file
from prepare_sprinter_logo import build_preview

DEFAULT_SOURCE = ROOT / "assets/sprinter/source/shatranj_wordmark_master.png"
DEFAULT_PALETTE = ROOT / "assets/sprinter/palette.json"
DEFAULT_OUT = ROOT / "build/sprinter/shatranj_wordmark_candidate.png"
DEFAULT_PREVIEW = ROOT / "build/sprinter/preview/shatranj_wordmark_preview.png"

BACKGROUND, WHITE, EDGE = 0, 1, 13


def rasterize_letters_and_knight(source: Image.Image) -> Image.Image:
    mask = source.convert("RGBA").getchannel("A")
    # The ornament is detached from the letters. Reserve its lower band for
    # pixel-aligned strokes while keeping the knight base and the descending j.
    mask.paste(0, (mask.width * 238 // 1279, mask.height * 350 // 434,
                   mask.width * 1129 // 1279, mask.height))
    size = (TITLE_LOGO_W, TITLE_LOGO_H)
    sharp = mask.resize(size, Image.Resampling.LANCZOS).load()
    coverage = mask.resize(size, Image.Resampling.BOX).load()
    raster = Image.new("L", size)
    pixels = raster.load()
    for y in range(raster.height):
        for x in range(raster.width):
            if sharp[x, y] >= 143:
                pixels[x, y] = WHITE
            elif sharp[x, y] >= 72 and coverage[x, y] >= 32:
                # The area filter rejects halos without softening the core.
                pixels[x, y] = EDGE
    return raster


def draw_ornament(raster: Image.Image) -> None:
    pixels = raster.load()
    center = raster.width // 2
    baseline = raster.height - 2
    for direction in (-1, 1):
        for distance in range(10, 33):
            # Keep each rule on one scanline. The gray outer ends echo the
            # original taper and leave clear gaps beside the small diamonds.
            pixels[center + direction * distance, baseline] = WHITE if distance <= 17 else EDGE
        side = center + direction * 6
        for x in range(side - 1, side + 2):
            pixels[x, baseline] = WHITE
        for y in (baseline - 1, baseline + 1):
            pixels[side, y] = EDGE
            pixels[center + direction, y] = EDGE
    for x in range(center - 3, center + 4):
        pixels[x, baseline] = WHITE
    pixels[center, baseline - 1] = WHITE
    pixels[center, baseline + 1] = WHITE


def hint_knight_details(raster: Image.Image) -> None:
    # The eye and the gaps between the plinth's ledges are narrower than
    # one scanline in the master. Snap them to rows at the output scale.
    draw = ImageDraw.Draw(raster)
    draw.point((14, 3), fill=EDGE)
    draw.point((15, 3), fill=BACKGROUND)
    draw.line((4, 12, 15, 12), fill=EDGE)
    draw.line((3, 14, 16, 14), fill=EDGE)
    draw.line((1, 15, 17, 15), fill=WHITE)


def prepare_wordmark(source: Image.Image, palette: dict) -> Image.Image:
    raster = rasterize_letters_and_knight(source)
    hint_knight_details(raster)
    draw_ornament(raster)
    colours = {entry["index"]: tuple(bytes.fromhex(entry["rgb"].lstrip("#")))
               for entry in palette["base"]}
    result = Image.new("RGBA", raster.size)
    ink = raster.load()
    pixels = result.load()
    for y in range(raster.height):
        for x in range(0, raster.width, 2):
            left, right = ink[x, y], ink[x + 1, y]
            # Mode #82 skips a whole byte. A mixed pair uses black for the
            # empty half, so each edge retains its horizontal precision.
            if left or right:
                pixels[x, y] = (*colours[left], 255)
                pixels[x + 1, y] = (*colours[right], 255)
    return result


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, default=DEFAULT_SOURCE)
    parser.add_argument("--palette", type=Path, default=DEFAULT_PALETTE)
    parser.add_argument("--out", type=Path, default=DEFAULT_OUT)
    parser.add_argument("--preview-out", type=Path, default=DEFAULT_PREVIEW)
    args = parser.parse_args()

    with Image.open(args.source) as source:
        wordmark = prepare_wordmark(source, load_palette_file(args.palette))
    args.out.parent.mkdir(parents=True, exist_ok=True)
    wordmark.save(args.out, optimize=True)
    build_preview(wordmark, args.preview_out)


if __name__ == "__main__":
    main()
