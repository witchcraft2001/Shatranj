#!/usr/bin/env python3
"""Launch the freshly built Next NEX in an isolated MAME tbblue session."""
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parent.parent
PROFILE = ROOT / 'build/zxnext'
LOCAL_EMULATOR = PROFILE / 'mame_zxnext'
# The AT 1.3 profile supports both outbound connections and TCP listening.
ESP_OPTIONS = ['-rs232_esp', 'esp8266_at,bios=at13']
# Official FPGA boot ROM, extracted without modification from its VHDL array.
# This is the v30100 BIOS supported by the Next-capable local MAME build.
BOOT_NAME = 'boot-30100.bin'
BOOT_SHA1 = '8b3c2a301f486904d1c74929b94845a7731bf230'
SPECTRUM_SHA1 = '5ea7c2b824672e914525d1d5c419d71b84a426a2'
SPECTRUM_SOURCE = 'https://raw.githubusercontent.com/chernandezba/zesarux/main/src/48.rom'
BOOT_SOURCE = (
    'https://gitlab.com/SpectrumNext/ZX_Spectrum_Next_FPGA/-/raw/'
    'b047011d82bf3086f2b7db76451c6254506f5fe8/'
    'cores/zxnext/src/rom/bootrom.vhd'
)


def boot_bytes(source):
    array = source.split('constant ROM : ROM_ARRAY := (', 1)[1].split(');', 1)[0]
    data = bytes(int(value, 16) for value in re.findall(r'x"([0-9a-fA-F]{2})"', array))
    if len(data) != 8192 or hashlib.sha1(data).hexdigest() != BOOT_SHA1:
        raise ValueError('Official Next boot ROM does not match the pinned MAME BIOS')
    return data


def ensure_boot(rompath):
    target = rompath / 'tbblue' / BOOT_NAME
    if target.is_file():
        if hashlib.sha1(target.read_bytes()).hexdigest() != BOOT_SHA1:
            raise ValueError(f'Unexpected BIOS checksum: {target}')
        return
    print(f'Preparing {BOOT_NAME} from the official FPGA source (first run only)', flush=True)
    source = subprocess.check_output([
        'curl', '-fsSL', '--connect-timeout', '15', '--max-time', '60', BOOT_SOURCE,
    ], text=True)
    data = boot_bytes(source)
    target.parent.mkdir(parents=True, exist_ok=True)
    temporary = target.with_suffix('.tmp')
    temporary.write_bytes(data)
    temporary.replace(target)


def ensure_spectrum(rompath):
    target = rompath / 'spectrum48.rom'
    if not target.is_file():
        print('Preparing standard 48K interrupt ROM (first run only)', flush=True)
        data = subprocess.check_output([
            'curl', '-fsSL', '--connect-timeout', '15', '--max-time', '60', SPECTRUM_SOURCE,
        ])
        if len(data) != 16384 or hashlib.sha1(data).hexdigest() != SPECTRUM_SHA1:
            raise ValueError('Spectrum ROM checksum mismatch')
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(data)
    if hashlib.sha1(target.read_bytes()).hexdigest() != SPECTRUM_SHA1:
        raise ValueError(f'Unexpected 48K ROM checksum: {target}')
    return target


def main():
    if len(sys.argv) < 2:
        raise ValueError('Usage: run_zxnext.py GAME.nex [MAME options...]')
    nex = Path(sys.argv[1]).resolve()
    if not nex.is_file() or nex.read_bytes()[:4] != b'Next':
        raise ValueError(f'Not a Next NEX image: {nex}')
    default_emulator = str(LOCAL_EMULATOR) if LOCAL_EMULATOR.is_file() else 'mame_zxnext'
    emulator = shutil.which(os.environ.get('ZXNEXT_MAME', default_emulator))
    if emulator is None:
        raise ValueError('mame_zxnext not found; see docs/zxnext-emulator.md or set ZXNEXT_MAME')
    emulator = str(Path(emulator).resolve())
    media = subprocess.run([emulator, 'tbblue', *ESP_OPTIONS, '-listmedia'],
                           capture_output=True, text=True)
    if media.returncode:
        raise ValueError(f'MAME could not attach the ESP8266 to ZX Next: {media.stderr.strip()}\n'
                         'Use an ESP-enabled mame_zxnext build (see docs/zxnext-emulator.md).')
    if '.nex' not in media.stdout:
        raise ValueError('This MAME cannot load NEX snapshots; set ZXNEXT_MAME to a Next-capable build')
    rompath = Path(os.environ.get('ZXNEXT_ROMPATH', PROFILE / 'roms')).resolve()
    ensure_boot(rompath)
    spectrum = ensure_spectrum(rompath)
    for directory in ('cfg', 'nvram', 'diff', 'snap'):
        (PROFILE / directory).mkdir(parents=True, exist_ok=True)
    command = [
        emulator, 'tbblue', *ESP_OPTIONS, '-bios', 'v30100', '-rompath', str(rompath),
        '-autoboot_delay', '0', '-autoboot_script', str(ROOT / 'tools/zxnext_boot.lua'),
        '-cfg_directory', str(PROFILE / 'cfg'),
        '-nvram_directory', str(PROFILE / 'nvram'),
        '-diff_directory', str(PROFILE / 'diff'),
        '-snapshot_directory', str(PROFILE / 'snap'),
        '-skip_gameinfo', '-window', '-nofilter', '-noui_active', '-nonatural',
        *sys.argv[2:],
    ]
    digest = hashlib.sha256(nex.read_bytes()).hexdigest()
    (PROFILE / 'launch.json').write_text(json.dumps({
        'nex': str(nex), 'nex_sha256': digest, 'command': command,
        'boot_sha1': BOOT_SHA1, 'boot_source': BOOT_SOURCE,
        'spectrum_sha1': SPECTRUM_SHA1, 'spectrum_source': SPECTRUM_SOURCE,
    }, indent=2) + '\n')
    print(f'ZX Next: {nex}\nNEX sha256: {digest}\nSession: {PROFILE}', flush=True)
    os.environ['ZXNEXT_NEX'] = str(nex)
    os.environ['ZXNEXT_SPECTRUM_ROM'] = str(spectrum)
    os.chdir(PROFILE)
    os.execv(emulator, command)


if __name__ == '__main__':
    try:
        main()
    except (ValueError, OSError, subprocess.SubprocessError) as error:
        sys.exit(f'ZX Next launch failed: {error}')
