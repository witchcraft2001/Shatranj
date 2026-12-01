# Run the Next build with ESP networking

From the repository root:

```sh
make zxnext
```

This builds the normal self-contained `release/Next/SHATRANJ.nex` through
`make nex`, starts MAME's `tbblue` machine (Spectrum Next, default 2 MiB RAM)
with an ESP8266 on the internal UART, and loads that file. The separate
`build/zxnext/` profile lets it run alongside the Sprinter `make run` session.

The first launch downloads two small ROM inputs using `curl`. Later launches
reuse and validate them under `build/zxnext/roms/`:

- `tbblue/boot-30100.bin`: extracted from the boot ROM array in the
  [official Next FPGA source](https://gitlab.com/SpectrumNext/ZX_Spectrum_Next_FPGA/-/blob/b047011d82bf3086f2b7db76451c6254506f5fe8/cores/zxnext/src/rom/bootrom.vhd).
- `spectrum48.rom`: the standard 48K ROM distributed with
  [ZEsarUX](https://github.com/chernandezba/zesarux/blob/main/src/48.rom).

Both inputs have pinned checksums. They are runtime dependencies, not committed
release artifacts. The startup script populates the Next's 48K ROM slot and
runs its real RESET to initialise BASIC system variables and IM1 handling.
After five emulated seconds, it installs a no-disk response for esxDOS calls
and loads the NEX through MAME's snapshot device. The no-disk response lets
Shatranj use its default configuration when the standalone session has no
NextZXOS or SD card. The profile uses the real 48K ROM interrupt handler.

## Build and select the emulator

`make zxnext` looks for `build/zxnext/mame_zxnext`, then for `mame_zxnext` on
PATH. To build it on macOS with the MAME build dependencies installed, use
the [Holub MAME fork](https://github.com/holub/mame). Revision
`d4b2611a080aed427d71703fd95e3e03f3f2659a` includes the Next snapshot loader
and the ESP8266 AT device.

```sh
git clone https://github.com/holub/mame.git build/zxnext/mame-source
git -C build/zxnext/mame-source checkout d4b2611a080aed427d71703fd95e3e03f3f2659a
make -j8 zxnext-mame
```

Use `ZXNEXT_MAME_SOURCE` to build from another checkout. The build includes
the Next driver and installs `build/zxnext/mame_zxnext`. The Sprinter `MAME`
variable and the system installation are independent of this target.

The launcher checks for both `.nex` loading and the `esp8266_at` slot option.
A build that provides only `null_modem` and `pty` on `rs232_esp` cannot
emulate the modem. Override the executable or its launch options as needed:

```sh
make zxnext ZXNEXT_MAME=/path/to/mame_zxnext
make zxnext ZXNEXT_ROMPATH=/path/to/prepared/roms
make zxnext ZXNEXT_EXTRA='-verbose'
```

`ZXNEXT_ROMPATH` contains `tbblue/boot-30100.bin` and `spectrum48.rom` in the
layout above. Missing inputs are prepared on first use. Additional MAME options
can be passed through `ZXNEXT_EXTRA`; for a bounded smoke run:

```sh
SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy \
  make zxnext ZXNEXT_EXTRA='-seconds_to_run 45 -video none -sound none'
```

## Test network play

The launch option `-rs232_esp esp8266_at,bios=at13` selects the ESP-AT 1.3
firmware profile. The emulator routes the module's TCP connections through
host sockets. The startup check should reach `UART OK`, `ESP OK`, `WIFI OK`
and `IP OK` before the game shows its connection menu. In the standalone
profile, Shatranj can display `CLOCK WAIT` until the clock check times out.
It then opens Connection Setup.

- **Direct TCP**. Host on Next and enter `127.0.0.1` and the game's Direct
  port in a desktop guest on the same computer. For a guest on another
  machine, set **AT+CIPSERVER interface** to **All interfaces** in MAME's
  **Machine Configuration** and use the computer's LAN address. The device
  defaults to listening on `127.0.0.1`.
- **MQTT**. Use the same reachable broker, port and room on both clients.

## Compare with Sprinter

`build/zxnext/launch.json` records the exact NEX path, SHA-256, MAME command and
ROM identities. MAME settings, NVRAM and snapshots stay in the same profile;
screenshots are under `build/zxnext/snap/`. F12 takes a MAME screenshot; use
Scroll Lock to toggle MAME UI keyboard mode when necessary.

Next controls follow the original build: Q/A/O/P or cursor keys move the
cursor, Space selects, Enter opens chat, and Caps Shift + 1 opens the menu.
Compare the same board position and orientation, all piece sets and themes,
selection/hints, move animation, About/return, and the connection/chat UI with
the Sprinter session. Equivalent game/session behavior is the comparison
criterion; the two platforms have different display geometry and controls.

NextZXOS file operations require a full Next system/SD setup with an esxDOS
filesystem.
