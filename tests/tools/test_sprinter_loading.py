#!/usr/bin/env python3
"""Verify exact splash pixels, RGB888 fades and the packaged startup pages."""
from pathlib import Path
import sys
import tempfile
import unittest
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT/'tools'))
from build_sprinter_loading import pack


class LoadingTests(unittest.TestCase):
    def test_approved_pixels_only_track_changes(self):
        source = ROOT/'assets/sprinter/loading320.png'
        pixels, levels = pack(source)
        with Image.open(source) as image:
            original = image.tobytes()
            palette = bytes(image.getpalette())
        self.assertEqual(len(pixels), 320*256)
        for y in range(256):
            a, b = y*320, (y+1)*320
            if 249 <= y <= 251:
                self.assertEqual(pixels[a:a+17], original[a:a+17])
                self.assertEqual(pixels[a+17:a+303], bytes([253])*286)
                self.assertEqual(pixels[a+303:b], original[a+303:b])
            else:
                self.assertEqual(pixels[a:b], original[a:b])
        self.assertEqual(levels[:768], bytes(768))
        planes = palette[0::3]+palette[1::3]+palette[2::3]
        self.assertEqual(levels[-768:], planes)
        for level in range(17):
            self.assertEqual(levels[level*768:(level+1)*768],
                             bytes(c*level//16 for c in planes))

    def test_reject_rgb_or_wrong_size(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory)/'bad.png'
            for mode, size in [('RGB', (320, 256)), ('P', (319, 256))]:
                Image.new(mode, size).save(path)
                with self.assertRaises(ValueError):
                    pack(path)

    def test_startup_pages_keep_existing_hdr_indices(self):
        exe_path = ROOT/'release/Sprinter/SHATRANJ.EXE'
        if not exe_path.exists():
            self.skipTest('EXE not built')
        exe = exe_path.read_bytes()
        offset = 512 + int.from_bytes(exe[8:10], 'little')
        manifest = exe[offset:offset+32]
        self.assertEqual(manifest[:5], b'STM1\x02')
        self.assertEqual((manifest[5], manifest[10]), (31, 29))
        payload = offset+32
        names = ['setup_page.bin', 'boot_loading.bin'] + [f'loading_page{i}.bin' for i in range(5)] + ['stj_page.bin', 'recovery_page.bin']
        for index, name in enumerate(names, 20):
            data = (ROOT/'build/sprinter'/name).read_bytes()
            start = payload+(2+index)*16384
            self.assertEqual(len(data), 16384)
            self.assertEqual(exe[start:start+16384], data, name)


if __name__ == '__main__':
    unittest.main()
