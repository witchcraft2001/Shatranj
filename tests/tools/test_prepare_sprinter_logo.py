#!/usr/bin/env python3
"""Check the logo import helpers and the finished in-game wordmark."""

from __future__ import annotations

import sys
import unittest
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent.parent.parent / "tools"))

import prepare_sprinter_logo as psl
from rasterize_sprinter_pieces import topology

TEXT = (232, 232, 232)
ACCENT = (0, 190, 254)


class BannerArtworkTests(unittest.TestCase):
    def test_letters_remain_separate_on_the_black_banner(self) -> None:
        with Image.open(psl.ROOT / "assets/sprinter/logo_sprinter.png") as png:
            logo = png.convert("RGBA")
        banner = Image.new("RGB", logo.size)
        banner.paste(logo, mask=logo.getchannel("A"))
        logo.putalpha(banner.convert("L").point(lambda value: 255 if value else 0))
        # Eight letters and one blue stroke. Only p and e enclose a counter.
        self.assertEqual(topology(logo), (9, 2))


class ComputeTargetWidthTests(unittest.TestCase):
    def test_square_source_at_pixel_aspect_half_yields_double_width(self) -> None:
        # A square source (aspect 1:1) needs stored_w = 2*stored_h to look
        # square again once mode #82's ~2:1 pixel geometry stretches it
        # back out -- exactly the relationship the 32x16 piece tile relies
        # on (32 == 2*16).
        w = psl.compute_target_width(100, 100, 16, pixel_aspect_w=0.5)
        self.assertEqual(w, 32)

    def test_wide_source_yields_proportionally_wider_result(self) -> None:
        w_narrow = psl.compute_target_width(100, 100, 16)
        w_wide = psl.compute_target_width(535, 100, 16)  # ~5.35:1, like the real logo
        self.assertGreater(w_wide, w_narrow * 4)

    def test_result_is_always_even(self) -> None:
        for src_w in range(90, 110):
            w = psl.compute_target_width(src_w, 37, 16)
            self.assertEqual(w % 2, 0, f"src_w={src_w} produced odd width {w}")

    def test_result_is_at_least_two(self) -> None:
        self.assertGreaterEqual(psl.compute_target_width(1, 1000, 16), 2)


class PrepareLogoTests(unittest.TestCase):
    def setUp(self) -> None:
        self.palette = psl.gsp.load_palette_file(psl.DEFAULT_PALETTE)

    def test_source_crop_excludes_the_caption_and_keeps_the_entire_wordmark(self):
        with Image.open(psl.DEFAULT_SOURCE) as source:
            self.assertEqual(source.size, (320, 200))
            crop = psl.crop_wordmark(source)
            expected = source.convert("RGB").crop((61, 77, 259, 114))
            self.assertEqual(crop.size, (198, 37))
            self.assertEqual(crop.tobytes(), expected.tobytes())
            logo = psl.prepare_logo(source, self.palette)
        self.assertEqual(logo.size, (172, 16))
        self.assertEqual(logo.tobytes(), psl.prepare_logo(expected, self.palette).tobytes())

    def test_preserves_narrow_gaps_within_keyed_bytes(self):
        src = Image.new("RGBA", (8, 1))
        src.putdata([(255, 255, 255, 255), (255, 255, 255, 0),
                     (0, 0, 0, 255), (0, 190, 254, 255),
                     (0, 0, 0, 255), (255, 255, 255, 0),
                     (255, 255, 255, 20), (255, 255, 255, 255)])
        logo = psl.prepare_logo(src, self.palette, target_h=1, target_w=8)
        black = (0, 0, 0, 255)
        key = (0, 0, 0, 0)
        self.assertEqual([logo.getpixel((x, 0)) for x in range(8)],
                         [(*TEXT, 255), black, black, (*ACCENT, 255),
                          key, key, black, (*TEXT, 255)])

    def test_retains_separate_grey_and_blue_edge_tones(self):
        src = Image.new("RGB", (4, 1))
        src.putdata([(255, 255, 255), (110, 110, 110), (0, 95, 127), (0, 190, 254)])
        logo = psl.prepare_logo(src, self.palette, target_h=1, target_w=4)
        self.assertEqual([logo.getpixel((x, 0))[:3] for x in range(4)],
                         [TEXT, (112, 112, 112), (74, 144, 217), ACCENT])

    def test_piece_set_specific_shades_do_not_recolour_banner_edges(self):
        self.palette["piece_sets"][1]["entries"]["7"] = "#554433"
        src = Image.new("RGB", (2, 1), (210, 210, 210))
        logo = psl.prepare_logo(src, self.palette, target_h=1, target_w=2)
        self.assertEqual(logo.getpixel((0, 0)), (*TEXT, 255))

    def test_blank_and_transparent_sources_are_rejected(self):
        for colour in ((0, 0, 0, 255), (255, 255, 255, 0)):
            with self.subTest(colour=colour), self.assertRaises(SystemExit):
                psl.prepare_logo(Image.new("RGBA", (50, 20), colour), self.palette)

    def test_invalid_dimensions_are_rejected(self):
        src = Image.new("RGB", (50, 20), "white")
        for width, height in ((33, 16), (0, 16), (2, 0)):
            with self.subTest(width=width, height=height), self.assertRaises(SystemExit):
                psl.prepare_logo(src, self.palette, target_w=width, target_h=height)


if __name__ == "__main__":
    unittest.main()
