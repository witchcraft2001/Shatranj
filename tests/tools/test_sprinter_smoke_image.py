#!/usr/bin/env python3
"""Packaging must fail promptly and preserve the previous test medium."""
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[2]/'tools'))
import make_sprinter_smoke_image as image


class SmokeImageTests(unittest.TestCase):
    def test_every_readback_uses_a_fresh_destination(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            sources = [root/name for name in ('SHATRANJ.EXE', 'UNETESP.DLL', 'UNETRTL.DLL', 'UNET509B.DLL')]
            for i, source in enumerate(sources):
                source.write_bytes(bytes([i+1])*(512//(i+1)))
            members = {}
            destinations = []

            def mtool(*args):
                if args[0] == 'mformat':
                    Path(args[args.index('-i')+1]).write_bytes(b'verified image')
                elif args[0] == 'mdir':
                    return '\n'.join('::/'+name for name in members)
                elif args[-1].startswith('::'):
                    members[args[-1][2:]] = Path(args[-2]).read_bytes()
                else:
                    destination = Path(args[-1])
                    # Model the failing mcopy overwrite branch from the report.
                    if destination.exists():
                        raise subprocess.TimeoutExpired(args, 30)
                    self.assertNotIn('-o', args)
                    destination.write_bytes(members[args[-2][2:]])
                    destinations.append(destination)
                return ''

            output = root/'game.img'
            argv = ['packer', '--exe', str(sources[0]), '--output', str(output)]
            for source in sources[1:]:
                argv += ['--dll', str(source)]
            with patch.object(sys, 'argv', argv), patch.object(image, 'run_mtool', side_effect=mtool):
                self.assertEqual(image.main(), 0)
            self.assertEqual(len(set(destinations)), 4)
            self.assertEqual(output.read_bytes(), b'verified image')

    def test_mtools_has_no_terminal_input_and_reports_timeout(self):
        with patch.object(image.subprocess, 'run', side_effect=subprocess.TimeoutExpired('mcopy', 30)) as run:
            with self.assertRaisesRegex(SystemExit, 'mcopy.*timed out after 30s'):
                image.run_mtool('mcopy', '-o', 'source', 'destination')
        self.assertEqual(run.call_args.kwargs['stdin'], subprocess.DEVNULL)
        self.assertEqual(run.call_args.kwargs['timeout'], 30)

    def test_failed_rebuild_preserves_previous_image_and_cleans_staging(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            exe, dll, output = root/'SHATRANJ.EXE', root/'UNETESP.DLL', root/'game.img'
            exe.write_bytes(b'executable')
            dll.write_bytes(b'library')
            output.write_bytes(b'previous verified medium')
            argv = ['packer', '--exe', str(exe), '--dll', str(dll), '--output', str(output)]
            with patch.object(sys, 'argv', argv), patch.object(image, 'run_mtool', side_effect=SystemExit('mformat failed')):
                with self.assertRaises(SystemExit):
                    image.main()
            self.assertEqual(output.read_bytes(), b'previous verified medium')
            self.assertEqual(sorted(p.name for p in root.iterdir()), ['SHATRANJ.EXE', 'UNETESP.DLL', 'game.img'])


if __name__ == '__main__':
    unittest.main()
