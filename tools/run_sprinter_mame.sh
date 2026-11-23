#!/usr/bin/env bash
# Interactive MAME session; the canonical smoke image is drive B:.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
image="${1:?usage: run_sprinter_mame.sh IMAGE [MAME options...]}"
shift
case "$image" in /*) ;; *) image="$PWD/$image" ;; esac
release="${MAME_DIR:-${SPRINTER_MAME_RELEASE:-/Users/dmitry/dev/zx/sprinter/mame_images/mame_release_v306_25.05.2025}}"
mame="${MAME:-${SPRINTER_MAME:-/Users/dmitry/dev/zx/sprinter/mame_esp/mame_kiselev_3com_ne1000}}"
system_disk="${DSS_IMAGE:-${SPRINTER_MAME_SYSTEM_DISK:-}}"
if [[ -z "$system_disk" ]]; then
    system_disk="$release/IMG/sp_hdd_sys_0726.chd"
    [[ -f "$system_disk" ]] || system_disk="$release/IMG/sp_hdd_sys.chd"
fi
case "$system_disk" in /*) ;; *) system_disk="$PWD/$system_disk" ;; esac
case "$release" in /*) ;; *) release="$PWD/$release" ;; esac
if ! command -v "$mame" >/dev/null 2>&1; then
    echo "MAME executable not found: $mame (set MAME)" >&2
    exit 1
fi
mame="$(command -v "$mame")"
case "$mame" in /*) ;; *) mame="$PWD/$mame" ;; esac
for input in "$image" "$system_disk"; do
    if [[ ! -f "$input" ]]; then
        echo "Missing MAME input: $input" >&2
        exit 1
    fi
done
if [[ ! -d "$release/roms" ]]; then
    echo "MAME ROM directory not found: $release/roms (set MAME_DIR)" >&2
    exit 1
fi

profile="$root/build/sprinter/mame-run"
mkdir -p "$profile" "$profile/cfg" "$profile/nvram" "$profile/diff" "$profile/snap"
session_disk="$profile/system-session.chd"
# MAME may open a CHD writable even with -diff_directory. Give the
# interactive session its own system disk, as Battleship does.
rm -f "$session_disk"
if ! cp -c "$system_disk" "$session_disk" 2>/dev/null; then
    cp "$system_disk" "$session_disk"
fi

cd "$profile"
exec "$mame" sprinter -bios v3.06 -rompath "$release/roms" \
    -ata1:0 hdd -hard1 "$session_disk" \
    -beta:wd179x:1 35hd -flop2 "$image" -isa1 rtl8019as \
    -cfg_directory "$profile/cfg" -nvram_directory "$profile/nvram" \
    -diff_directory "$profile/diff" -snapshot_directory "$profile/snap" \
    -skip_gameinfo -window -nofilter -video opengl -noui_active -nonatural \
    -autoboot_delay 0 -autoboot_script "$root/tools/sprinter_mame_interactive.lua" \
    "$@"
