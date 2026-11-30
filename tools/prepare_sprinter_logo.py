#!/usr/bin/env python3
"""Convert the Flappybird Sprinter wordmark for the black mode #82 banner.

This manual importer reads the first band of ink in the source. The gap
under the descending p separates the wordmark from the small caption.
The entire wordmark undergoes one aspect-corrected resize. Colours are
quantized after filtering, while the two pixels in a keyed byte retain
their independent ink coverage.
"""

from __future__ import annotations

import argparse
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))
import gen_sprinter_palette as gsp  # noqa: E402

DEFAULT_SOURCE = ROOT / "assets/sprinter/source/sprinter_logo_source.png"
DEFAULT_OUT = ROOT / "build/sprinter/logo_sprinter_candidate.png"
DEFAULT_PALETTE = ROOT / "assets/sprinter/palette.json"
DEFAULT_PREVIEW_OUT = ROOT / "build/sprinter/preview/logo_sprinter_preview.png"

TARGET_H = 16
# Mode #82 stores two horizontal pixels per displayed square pixel.
PIXEL_ASPECT_W = 0.5
# Drop faint filter fringes so narrow counters and inter-letter gaps stay open.
MIN_INK = 85


def fail(message: str) -> None:
    raise SystemExit(f"Error: {message}")


def crop_wordmark(source: Image.Image) -> Image.Image:
    rgba = source.convert("RGBA")
    black = Image.new("RGB", rgba.size)
    black.paste(rgba, mask=rgba.getchannel("A"))
    bbox = black.getbbox()
    if bbox is None:
        fail("source logo has no visible ink")
    rows = black.getprojection()[1]
    top = bbox[1]
    bottom = next((y for y in range(top, bbox[3]) if not rows[y]), bbox[3])
    band = black.crop((0, top, black.width, bottom))
    return band.crop(band.getbbox())


def compute_target_width(src_w: int, src_h: int, target_h: int,
                          pixel_aspect_w: float = PIXEL_ASPECT_W) -> int:
    visual_aspect = src_w / src_h
    stored_w = visual_aspect * target_h / pixel_aspect_w
    stored_w = int(round(stored_w / 2.0)) * 2  # even width (4bpp: 2px/byte)
    return max(2, stored_w)


def prepare_logo(source: Image.Image, palette: dict, target_h: int = TARGET_H,
                 target_w: int | None = None) -> Image.Image:
    wordmark = crop_wordmark(source)
    if target_h < 1:
        fail("--height must be positive")
    if target_w is None:
        target_w = compute_target_width(wordmark.width, wordmark.height, target_h)
    if target_w < 2 or target_w % 2:
        fail("--width must be positive and even")

    colours = {e["index"]: gsp._parse_rgb(e["rgb"], e["name"]) for e in palette["base"]}
    # Piece registers 5–7 can supply extra edge tones only when all sets
    # display the same neutral RGB there. Themes change registers 2 and 3.
    greys = [colours[13], colours[1]]
    for index in (5, 6, 7):
        rgb = colours[index]
        if max(rgb) - min(rgb) <= 8 and all(
            gsp._parse_rgb(record["entries"][str(index)], "piece shade") == rgb
            for record in palette.get("piece_sets", [])
        ):
            greys.append(rgb)

    raster = wordmark.resize((target_w, target_h), Image.Resampling.LANCZOS)
    result = Image.new("RGBA", raster.size)
    for y in range(target_h):
        for x in range(0, target_w, 2):
            pair = []
            for dx in (0, 1):
                r, g, b = raster.getpixel((x + dx, y))
                if b - r >= MIN_INK and g > r:
                    # A softer blue at partial coverage retains the tapered tip.
                    colour = colours[14] if b - r >= 2 * MIN_INK else colours[10]
                elif r >= MIN_INK:
                    level = r * colours[1][0] / 255
                    colour = min(greys, key=lambda shade: abs(shade[0] - level))
                else:
                    colour = colours[0]
                pair.append(colour)
            if any(colour != colours[0] for colour in pair):
                for dx, colour in enumerate(pair):
                    result.putpixel((x + dx, y), (*colour, 255))
    return result


def aspect_corrected(image: Image.Image, scale: int = 6) -> Image.Image:
    w, h = image.size
    stage = image.resize((w * scale, h * scale), Image.Resampling.NEAREST)
    return stage.resize((w * scale, h * scale * 2), Image.Resampling.NEAREST)


def build_preview(logo: Image.Image, out_path: Path) -> None:
    big = aspect_corrected(logo)
    canvas = Image.new("RGB", big.size)
    canvas.paste(big, (0, 0), big)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(out_path)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__,
                                      formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--source", type=Path, default=DEFAULT_SOURCE)
    parser.add_argument("--out", type=Path, default=DEFAULT_OUT)
    parser.add_argument("--palette", type=Path, default=DEFAULT_PALETTE)
    parser.add_argument("--height", type=int, default=TARGET_H)
    parser.add_argument("--width", type=int, default=None,
                        help="override the derived stored width (must be even)")
    parser.add_argument("--preview-out", type=Path, default=DEFAULT_PREVIEW_OUT)
    args = parser.parse_args()

    if not args.source.is_file():
        fail(f"missing source logo: {args.source}")

    palette = gsp.load_palette_file(args.palette)
    errors = gsp.validate_palette(palette)
    if errors:
        fail(f"{args.palette} is invalid: " + "; ".join(errors))

    source = Image.open(args.source).convert("RGBA")
    logo = prepare_logo(source, palette, args.height, args.width)

    args.out.parent.mkdir(parents=True, exist_ok=True)
    logo.save(args.out)
    print(f"[OK] {args.out}: {logo.width}x{logo.height}")

    build_preview(logo, args.preview_out)
    print(f"[OK] {args.preview_out}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
