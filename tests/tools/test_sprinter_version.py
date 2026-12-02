#!/usr/bin/env python3
"""Unit tests for the generated Sprinter version caption."""

from __future__ import annotations

import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(ROOT / "tools"))

import gen_sprinter_version as gsv

VERSION_FILE = ROOT / "src/sprinter/VERSION"


class GenSprinterVersionTests(unittest.TestCase):
    def test_reads_the_repo_version_file(self) -> None:
        version = gsv.read_version(VERSION_FILE)
        self.assertTrue(version)
        self.assertEqual(version, VERSION_FILE.read_text(encoding="utf-8").strip())

    def test_rendered_inc_has_the_guard_and_label(self) -> None:
        inc = gsv.render_inc("9.9")
        self.assertIn("IFNDEF SPRINTER_VERSION_INC", inc)
        self.assertIn("DEFINE SPRINTER_VERSION_INC", inc)
        self.assertIn("ENDIF", inc)
        self.assertIn('sprinter_banner_msg: DB "SHATRANJ v.9.9",0', inc)

    def test_about_caption_exports_the_version(self) -> None:
        inc = gsv.render_inc(gsv.read_version(VERSION_FILE), "z80asm")
        self.assertIn("PUBLIC sprinter_banner_msg", inc)
        self.assertIn('defm "SHATRANJ v.' + gsv.read_version(VERSION_FILE) + '"\n        defb 0', inc)

    def test_deterministic(self) -> None:
        self.assertEqual(gsv.render_inc("1.1"), gsv.render_inc("1.1"))

    def test_ascii_encodable(self) -> None:
        gsv.render_inc(gsv.read_version(VERSION_FILE)).encode("ascii")

    def test_rejects_a_version_that_would_break_out_of_the_db_literal(self) -> None:
        import tempfile

        with tempfile.TemporaryDirectory() as tmp:
            bad = Path(tmp) / "VERSION"
            bad.write_text('1.1"; DB 0\n', encoding="utf-8")
            with self.assertRaises(SystemExit):
                gsv.read_version(bad)

    def test_rejects_an_empty_version_file(self) -> None:
        import tempfile

        with tempfile.TemporaryDirectory() as tmp:
            empty = Path(tmp) / "VERSION"
            empty.write_text("\n", encoding="utf-8")
            with self.assertRaises(SystemExit):
                gsv.read_version(empty)


if __name__ == "__main__":
    unittest.main()
