# Run the Next build for port comparison

From the repository root:

```sh
make zxnext
```

This builds the normal self-contained `release/Next/SHATRANJ.nex` through
`make nex`, starts MAME's `tbblue` machine (Spectrum Next, default 2 MiB RAM),
and loads that exact file. It uses a separate `build/zxnext/` profile, so it
can run alongside the Sprinter `make run` session. Game code and NEX bytes are
not patched by the launcher.

The first launch downloads two small ROM inputs using `curl`. Later launches
reuse and validate them under `build/zxnext/roms/`:

- `tbblue/boot-30100.bin`: extracted from the boot ROM array in the
  [official Next FPGA source](https://gitlab.com/SpectrumNext/ZX_Spectrum_Next_FPGA/-/blob/b047011d82bf3086f2b7db76451c6254506f5fe8/cores/zxnext/src/rom/bootrom.vhd).
- `spectrum48.rom`: the standard 48K ROM distributed with
  [ZEsarUX](https://github.com/chernandezba/zesarux/blob/main/src/48.rom).

Both inputs have pinned checksums. They are runtime dependencies, not committed
release artifacts. The startup script populates the Next's 48K ROM slot and
runs its real RESET to initialise BASIC system variables and IM1 handling.
After five emulated seconds, it loads the NEX through MAME's snapshot device,
clears the previous HALT state and disables interrupts until the program enables
them. The standalone profile leaves DivMMC automapping disabled because no
DivMMC ROM or SD system is mounted.

## Emulator selection

This machine's default is the existing Next-capable executable
`/Users/dmitry/dev/zx/sprinter/mame/mame`; other hosts fall back to `mame` on
PATH. Override it explicitly when needed:

```sh
make zxnext ZXNEXT_MAME=/path/to/next-capable/mame
make zxnext ZXNEXT_ROMPATH=/path/to/prepared/roms
make zxnext ZXNEXT_EXTRA='-debug -debugger qt'
```

The selected MAME must list `.nex` for `tbblue -listmedia`. The locally installed
Homebrew MAME 0.287 does not support NEX snapshots; the launcher rejects it
with a diagnostic instead of opening an unloaded machine. The Next executable
is configured independently of the Sprinter `MAME` variable.

`ZXNEXT_ROMPATH` contains `tbblue/boot-30100.bin` and `spectrum48.rom` in the
layout above. Missing inputs are prepared on first use. Additional MAME options
can be passed through `ZXNEXT_EXTRA`; for a bounded smoke run:

```sh
make zxnext ZXNEXT_EXTRA='-seconds_to_run 30 -video none -sound none -nothrottle'
```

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

The original Next client starts with its ESP connection preflight. This profile
has no virtual ESP attached: UART initialisation works, then the application
waits for an ESP response. Connected-game comparisons require an ESP serial
backend/peer, configured through MAME's `rs232_esp` device. This launcher does
not fabricate modem responses or change the game's connection state. NextZXOS
file operations additionally require a full Next system/SD setup; the standalone
NEX profile does not supply NextZXOS or an esxDOS filesystem.

## Validation

The Next release rebuilt successfully. A bounded MAME run with the unmodified
NEX reached `UART OK / ESP WAIT` with a valid stack, IY and IM1 state. Firmware
and NEX hashes are validated/recorded at launch. This proves the launch path;
full network, file-I/O and real-hardware equivalence remain separate checks.
