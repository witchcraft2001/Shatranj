CC ?= gcc
CFLAGS ?= -std=c99 -Wall -Wextra -Werror -pedantic -Isrc
BUILD_DIR := build
RELEASE_DIR := release
# Relative path from inside $(BUILD_DIR) back to the repo root; recipes
# cd into $(BUILD_DIR), which may be nested (e.g. build/nex).
empty :=
space := $(empty) $(empty)
BUILD_DIR_UP := $(subst $(space),,$(patsubst %,../,$(subst /, ,$(BUILD_DIR))))
ZCC ?= zcc
Z80ASM ?= z80asm
SJASMPLUS ?= sjasmplus
ZCC_ID = $(strip $(shell $(ZCC) 2>&1 | head -n 1))
Z80ASM_ID = $(strip $(shell $(Z80ASM) 2>&1 | head -n 1))
APPMAKE ?= z88dk-appmake
# Spectranext TAP loading screen: the installer's picture, as SpecTalkZX does.
SPXN_LOADING_SCREEN := assets/spectrum/installer.scr
POWERSHELL ?= pwsh
PYTHON ?= python3
CMAKE ?= cmake
CTEST ?= ctest
MACDEPLOYQT ?= macdeployqt
CODESIGN ?= codesign
DITTO ?= ditto
QTPATHS ?= qtpaths6
ZX_EXTRA_CFLAGS ?=
# SDCC allocation budget for Spectrum C: higher packs tighter code but
# compiles slower. `make release-check` builds with 200000.
MAX_ALLOCS_PER_NODE ?= 50000
CLIENT_BUILD ?= auto
CLIENT_CMAKE_BUILD_DIR ?= $(BUILD_DIR)/qt-client
CLIENT_CMAKE_CONFIG ?= Release
CLIENT_CMAKE_ARGS ?=
CLIENT_MSVC_QT_DIR ?= C:\Qt\6.11.0\msvc2022_64
CLIENT_MSVC_GENERATOR ?= Visual Studio 17 2022
CLIENT_MSVC_ARCH ?= x64
CLIENT_MSVC_CONFIG ?= Release
CLIENT_MSVC_CLEAN_TIMEOUT ?= 30
CLIENT_MAC_APPLICATIONS_DIR ?= /Applications
HOST_UNAME := $(shell uname -s 2>/dev/null || echo unknown)
CLIENT_HOST_IS_WINDOWS := $(if $(filter Windows_NT,$(OS)),1,$(if $(COMSPEC),1,$(if $(ComSpec),1,$(if $(filter MINGW% MSYS% CYGWIN%,$(HOST_UNAME)),1,))))
HOST_GC_CFLAGS := -ffunction-sections -fdata-sections
HOST_GC_LDFLAGS := -Wl,--gc-sections
HOST_INCLUDED_C_CFLAGS :=
# MinGW resolves PE/COFF references before --gc-sections; internalize product
# .c files included by host tests so only the exercised functions survive.
ifneq ($(CLIENT_HOST_IS_WINDOWS),)
HOST_INCLUDED_C_CFLAGS := -O1 -fwhole-program
endif
ifeq ($(HOST_UNAME),Darwin)
HOST_GC_LDFLAGS := -Wl,-dead_strip
endif

PORT ?= 5000
MQTT_HOST ?= broker.hivemq.com
MQTT_PORT ?= 1883
MQTT_CODE ?= NC0000
TIME_HOST ?= time.google.com
ZX_NAME := SHATRANJ
APP_VERSION := $(strip $(shell cat VERSION))
ZX_ORG := 28672
LOWMEM_LAYOUT ?= classic
ASSET_ASM := assets/spectrum/ui_runtime_assets.asm
ASM_DATA_TOOL := tools/asm_data.py
NEXT_UI_ASSET_ASM := assets/next/ui_runtime_assets.asm
ABOUT_BOARD := assets/spectrum/about_board.bin
ABOUT_BOARD_SRC := assets/spectrum/about_classic.scr
GAME_PROTOCOL_MACH_SRC := src/common/protocol/game_protocol_mach.c
SPECTRUM_INTERACTION_SRC := src/spectrum/ui/board_interaction.c src/spectrum/ui/cell_cursor.c src/spectrum/ui/chess_navigation.c
SPECTRUM_SRC := src/spectrum/app/app.c \
                src/spectrum/app/net_runtime.c \
                src/spectrum/app/time.c \
                src/spectrum/config/session.c src/spectrum/session/identity.c src/spectrum/session/state.c \
                src/common/chess/move_coords.c \
                src/common/protocol/game_protocol.c \
                src/common/protocol/game_protocol_extra.c \
                src/common/protocol/direct_session_protocol.c \
                src/common/protocol/mqtt_session_protocol.c \
                src/spectrum/session/direct.c \
                src/spectrum/session/event.c \
                src/spectrum/session/mqtt.c \
                src/spectrum/session/outgoing.c \
                src/spectrum/session/ping.c \
                src/spectrum/session/poll.c \
                src/spectrum/platform/platform.c \
                src/spectrum/transport/esp_at.c \
                src/spectrum/transport/keepalive_protocol.c \
                src/spectrum/transport/net.c \
                src/spectrum/transport/mqtt_publish.c \
                src/spectrum/session/mqtt_wire.c \
                src/spectrum/transport/mqtt_min.c \
                src/spectrum/board/board.c \
                src/spectrum/saveload/saveload.c \
                src/spectrum/fileui/fileui.c \
                src/spectrum/restore/restore.c \
                src/spectrum/ui/gui.c \
                $(SPECTRUM_INTERACTION_SRC) src/spectrum/ui/setup.c \
                src/spectrum/overlay/overlay.c
PIECE_ASM := assets/spectrum/chess_pieces_16x16.asm
PIECE_PNGS := $(wildcard assets/spectrum/piece_sets/*/*.png)
SPECTRUM_HEADERS := $(shell find src/common src/spectrum \( -name '*.h' -o -name '*.inc' \) -print)
SESSION_APP_DEPS := $(wildcard src/spectrum/session/*.h src/spectrum/session/*.inc src/spectrum/app/*.h src/spectrum/app/*.inc) $(SPECTRUM_INTERACTION_SRC) src/spectrum/ui/setup.c src/spectrum/ui/interaction.h src/spectrum/ui/cell_cursor.h src/spectrum/ui/space_navigation.h src/common/space/space.h src/spectrum/ui/setup.h tests/spectrum/editor_fixture.h tests/spectrum/setup_fixture.h

RULES_TEST := $(BUILD_DIR)/netchesszx_rules_test.exe
RULES_TEST_SRC := src/common/chess/position.c src/common/chess/legal.c \
                  src/common/chess/rules_compact.c tests/rules/test_fen.c
ACTION_TEST := $(BUILD_DIR)/netchesszx_action_test.exe
ACTION_TEST_SRC := src/common/chess/legal.c src/common/chess/rules_compact.c \
                   src/common/chess/move_coords.c src/spectrum/board/board.c \
                   src/common/protocol/game_protocol.c \
                   src/common/protocol/game_protocol_format.c tests/rules/test_actions.c
MOVE_COORDS_TEST := $(BUILD_DIR)/netchesszx_move_coords_test.exe
MOVE_COORDS_TEST_SRC := src/common/chess/move_coords.c tests/common/test_move_coords.c
GAME_STATS_TEST := $(BUILD_DIR)/netchesszx_game_stats_test.exe
GAME_STATS_TEST_SRC := src/common/chess/game_stats.c tests/common/test_game_stats.c
SAVEGAME_WIRE_TEST := $(BUILD_DIR)/netchesszx_savegame_wire_test.exe
SAVEGAME_WIRE_TEST_SRC := src/common/savegame/savegame_wire.c \
                          src/spectrum/overlay/restore_ovl.c \
                          tests/common/test_savegame_wire.c
RECOVERY_CAPTURE_TEST := $(BUILD_DIR)/netchesszx_recovery_capture_test.exe
JOURNAL_TEST := $(BUILD_DIR)/netchesszx_journal_test.exe
JOURNAL_TEST_SRC := src/common/savegame/journal.c tests/common/test_journal.c
BOARD_TEST := $(BUILD_DIR)/netchesszx_spectrum_board_test.exe
BOARD_APPLY_IMPL := src/spectrum/board/board_apply_impl.h
BOARD_TEST_SRC := src/common/chess/move_coords.c \
                  src/spectrum/board/board.c src/spectrum/board/san.c \
                  src/common/chess/rules_compact.c \
                  src/common/chess/legal.c tests/spectrum/test_board.c
RULES_COMPACT_PERFT_TEST := $(BUILD_DIR)/netchesszx_rules_compact_perft_test.exe
RULES_COMPACT_PERFT_TEST_SRC := src/common/chess/move_coords.c \
                                src/spectrum/board/board.c \
                                src/common/chess/rules_compact.c \
                                tests/spectrum/test_rules_compact_perft.c
MQTT_TEST := $(BUILD_DIR)/netchesszx_mqtt_test.exe
MQTT_TEST_SRC := src/common/mqtt/mqtt.c src/spectrum/transport/mqtt_min.c \
                 tests/net/test_mqtt.c
MQTT_STREAM_TEST := $(BUILD_DIR)/netchesszx_mqtt_stream_test.exe
MQTT_STREAM_TEST_SRC := tests/spectrum/test_mqtt_stream.c
GAME_PROTOCOL_TEST := $(BUILD_DIR)/netchesszx_game_protocol_test.exe
GAME_PROTOCOL_TEST_SRC := src/common/protocol/game_protocol.c \
                           src/common/protocol/game_protocol_extra.c \
                           src/common/protocol/mqtt_session_protocol.c \
                           $(GAME_PROTOCOL_MACH_SRC) \
                           src/common/protocol/game_protocol_format.c \
                           tests/net/test_game_protocol.c
ESP_AT_TEST := $(BUILD_DIR)/netchesszx_esp_at_test.exe
ESP_AT_NEXT_TEST := $(BUILD_DIR)/netchesszx_esp_at_next_test.exe
ESP_AT_TEST_SRC := src/spectrum/transport/esp_at.c src/common/protocol/game_protocol.c tests/net/test_esp_at.c
UART_PLATFORM_NEXT_TEST := $(BUILD_DIR)/netchesszx_uart_platform_next_test.exe
MQTT_STREAM_NEXT_TEST := $(BUILD_DIR)/netchesszx_mqtt_stream_next_test.exe
UART_PLATFORM_TEST := $(BUILD_DIR)/netchesszx_uart_platform_test.exe
UART_PLATFORM_TEST_SRC := src/spectrum/platform/platform.c tests/spectrum/test_uart_platform.c
DIRECT_IPD_TEST := $(BUILD_DIR)/netchesszx_direct_ipd_test.exe
DIRECT_IPD_TEST_SRC := tests/spectrum/test_direct_ipd.c \
                       tests/spectrum/text_asm_host.c
MQTT_SESSION_PROTOCOL_TEST := $(BUILD_DIR)/netchesszx_mqtt_session_protocol_test.exe
MQTT_SESSION_PROTOCOL_TEST_SRC := src/common/protocol/mqtt_session_protocol.c \
                                  src/common/protocol/mqtt_session_protocol_format.c \
                                  tests/net/test_mqtt_session_protocol.c
DIRECT_SESSION_PROTOCOL_TEST := $(BUILD_DIR)/netchesszx_direct_session_protocol_test.exe
DIRECT_SESSION_PROTOCOL_TEST_SRC := src/common/protocol/direct_session_protocol.c \
                                    src/common/protocol/game_protocol.c \
                                    tests/net/test_direct_session_protocol.c
SESSION_CORE_TEST := $(BUILD_DIR)/netchesszx_session_core_test.exe
SESSION_CORE_TEST_SRC := src/common/session/session.c \
                         src/common/session/mqtt_session.c \
                         src/common/protocol/game_protocol.c \
                         src/common/protocol/game_protocol_extra.c \
                         src/common/protocol/game_protocol_format.c \
                         src/common/protocol/mqtt_session_protocol.c \
                         src/common/protocol/mqtt_session_protocol_format.c \
                         tests/session/test_session_core.c
SESSION_DIRECT_CORE_TEST := $(BUILD_DIR)/netchesszx_session_direct_core_test.exe
SESSION_DIRECT_CORE_TEST_SRC := src/common/session/session.c \
                                src/common/session/direct_session.c \
                                src/common/session/mqtt_session.c \
                                src/common/protocol/mqtt_session_protocol.c \
                                src/common/protocol/mqtt_session_protocol_format.c \
                                src/common/protocol/direct_session_protocol.c \
                                src/common/protocol/game_protocol.c \
                                src/common/protocol/game_protocol_extra.c \
                                src/common/protocol/game_protocol_format.c \
                                tests/session/test_direct_session_core.c
SESSION_MQTT_PARITY_TEST := $(BUILD_DIR)/netchesszx_mqtt_session_parity_test.exe
SESSION_MQTT_PARITY_60_TEST := $(BUILD_DIR)/netchesszx_mqtt_session_parity_60_test.exe
SESSION_MQTT_PARITY_NEXT_TEST := $(BUILD_DIR)/netchesszx_mqtt_session_parity_next_test.exe
SESSION_MQTT_PARITY_NEXT_60_TEST := $(BUILD_DIR)/netchesszx_mqtt_session_parity_next_60_test.exe
SESSION_MQTT_PARITY_TEST_SRC := src/common/session/session.c \
                                   src/common/session/mqtt_session.c \
                                   tests/session/test_mqtt_session_parity.c \
                                  tests/session/mqtt_session_transcripts.c \
                                  tests/spectrum/text_asm_host.c \
                                  src/common/chess/move_coords.c \
                                  src/common/chess/legal.c \
                                  src/common/protocol/direct_session_protocol.c \
                                  src/common/protocol/game_protocol.c \
                                  src/common/protocol/game_protocol_extra.c \
                                  $(GAME_PROTOCOL_MACH_SRC) \
                                  src/common/protocol/game_protocol_format.c \
                                  src/common/protocol/mqtt_session_protocol.c \
                                  src/common/protocol/mqtt_session_protocol_format.c \
                                  src/spectrum/app/time.c \
                                  src/spectrum/config/session.c src/spectrum/session/identity.c src/spectrum/session/state.c \
                                  src/spectrum/session/direct.c \
                                  src/spectrum/session/event.c \
                                  src/spectrum/overlay/control_ovl.c \
                                  src/spectrum/session/mqtt.c \
                                  src/spectrum/session/outgoing.c \
                                  src/spectrum/session/ping.c \
                                  src/spectrum/session/poll.c \
                                  src/spectrum/transport/keepalive_protocol.c \
                                  src/spectrum/transport/mqtt_publish.c \
                                  src/spectrum/session/mqtt_wire.c \
                                  src/spectrum/overlay/restore_ovl.c \
                                  src/spectrum/board/board.c \
                                  src/spectrum/board/san.c \
                                  src/common/chess/rules_compact.c
SESSION_DIRECT_PARITY_TEST := $(BUILD_DIR)/netchesszx_direct_session_parity_test.exe
SESSION_DIRECT_PARITY_NEXT_TEST := $(BUILD_DIR)/netchesszx_direct_session_parity_next_test.exe
SESSION_DIRECT_PARITY_NEXT_60_TEST := $(BUILD_DIR)/netchesszx_direct_session_parity_next_60_test.exe
SESSION_DIRECT_PARITY_SPECTRANEXT_TEST := $(BUILD_DIR)/netchesszx_direct_session_parity_spectranext_test.exe
SESSION_DIRECT_PARITY_SPECTRANEXT_60_TEST := $(BUILD_DIR)/netchesszx_direct_session_parity_spectranext_60_test.exe
SESSION_DIRECT_PARITY_TEST_SRC := tests/session/test_direct_session_parity.c \
                                  tests/session/direct_reference_runner.c \
                                  tests/spectrum/text_asm_host.c \
                                  src/common/session/session.c \
                                  src/common/session/direct_session.c \
                                  src/common/session/mqtt_session.c \
                                  src/common/chess/move_coords.c \
                                  src/common/chess/legal.c \
                                  src/common/protocol/direct_session_protocol.c \
                                  src/common/protocol/mqtt_session_protocol_format.c \
                                  src/common/protocol/game_protocol.c \
                                  src/common/protocol/game_protocol_extra.c \
                                  $(GAME_PROTOCOL_MACH_SRC) \
                                  src/common/protocol/game_protocol_format.c \
                                  src/common/protocol/mqtt_session_protocol.c \
                                  src/spectrum/app/time.c \
                                  src/spectrum/config/session.c src/spectrum/session/identity.c src/spectrum/session/state.c \
                                  src/spectrum/session/direct.c \
                                  src/spectrum/session/event.c \
                                  src/spectrum/overlay/control_ovl.c \
                                  src/spectrum/session/mqtt.c \
                                  src/spectrum/session/outgoing.c \
                                  src/spectrum/session/ping.c \
                                  src/spectrum/session/poll.c \
                                  src/spectrum/transport/keepalive_protocol.c \
                                  src/spectrum/overlay/restore_ovl.c \
                                  src/spectrum/board/board.c \
                                  src/spectrum/board/san.c \
                                  src/common/chess/rules_compact.c
KEEPALIVE_PROTOCOL_TEST := $(BUILD_DIR)/netchesszx_keepalive_protocol_test.exe
KEEPALIVE_PROTOCOL_TEST_SRC := src/spectrum/transport/keepalive_protocol.c \
                               src/common/protocol/game_protocol.c \
                               tests/net/test_keepalive_protocol.c
SESSION_CONFIG_TEST := $(BUILD_DIR)/netchesszx_session_config_test.exe
SESSION_CONFIG_TEST_SRC := src/spectrum/config/session.c src/spectrum/session/identity.c src/spectrum/session/state.c \
                           src/common/protocol/game_protocol.c \
                           tests/spectrum/test_session_config.c
APP_CONFIG_FORMAT_TEST := $(BUILD_DIR)/netchesszx_app_config_format_test.exe
APP_CONFIG_FORMAT_TEST_SRC := tests/spectrum/test_app_config_format.c
CONFIG_OVERLAY_TEST := $(BUILD_DIR)/netchesszx_config_overlay_test.exe
CONFIG_OVERLAY_TEST_SRC := tests/spectrum/test_config_overlay.c \
                           src/spectrum/config/session.c src/spectrum/session/identity.c src/spectrum/session/state.c \
                           src/common/protocol/game_protocol.c
SPECTRANEXT_CONFIG_TEST := $(BUILD_DIR)/netchesszx_spectranext_config_test.exe
SPECTRANEXT_CONFIG_TEST_SRC := src/spectrum/config/session.c src/spectrum/session/identity.c src/spectrum/session/state.c \
                               src/common/protocol/game_protocol.c \
                               tests/spectrum/test_config_xfs.c
SPECTRANEXT_STORAGE_TEST := $(BUILD_DIR)/netchesszx_spectranext_storage_test.exe
SPECTRANEXT_STORAGE_TEST_SRC := tests/spectrum/test_saveload_xfs.c
SAVELOAD_ESXDOS_TEST := $(BUILD_DIR)/netchesszx_saveload_esxdos_test.exe
SAVELOAD_ESXDOS_TEST_SRC := tests/spectrum/test_saveload_esxdos.c
SESSION_PING_TEST := $(BUILD_DIR)/netchesszx_session_ping_test.exe
SESSION_PING_TEST_SRC := src/spectrum/session/ping.c tests/spectrum/test_session_ping.c
SESSION_PING_NEXT_TEST := $(BUILD_DIR)/netchesszx_session_ping_next_test.exe
SESSION_PING_SPECTRANEXT_TEST := $(BUILD_DIR)/netchesszx_session_ping_spectranext_test.exe
SESSION_POLL_TEST := $(BUILD_DIR)/netchesszx_session_poll_test.exe
MQTT_CONNECT_ACTIONS_TEST := $(BUILD_DIR)/netchesszx_mqtt_connect_actions_test.exe
SESSION_POLL_60_TEST := $(BUILD_DIR)/netchesszx_session_poll_60_test.exe
SESSION_POLL_SPECTRANEXT_TEST := $(BUILD_DIR)/netchesszx_session_poll_spectranext_test.exe
SESSION_POLL_SPECTRANEXT_60_TEST := $(BUILD_DIR)/netchesszx_session_poll_spectranext_60_test.exe
SESSION_POLL_TEST_SRC := src/spectrum/config/session.c src/spectrum/session/identity.c src/spectrum/session/state.c \
                          src/common/protocol/direct_session_protocol.c \
                          src/common/protocol/game_protocol.c \
                          src/common/protocol/game_protocol_extra.c \
                          $(GAME_PROTOCOL_MACH_SRC) \
                          src/common/protocol/mqtt_session_protocol.c \
                         src/spectrum/transport/keepalive_protocol.c \
                         src/spectrum/session/mqtt.c src/spectrum/session/event.c \
                         src/spectrum/overlay/control_ovl.c \
                         src/spectrum/session/ping.c src/spectrum/session/poll.c \
                         tests/spectrum/test_session_poll.c
SESSION_DIRECT_TEST := $(BUILD_DIR)/netchesszx_session_direct_test.exe
SESSION_DIRECT_TEST_SRC := src/spectrum/config/session.c src/spectrum/session/identity.c src/spectrum/session/state.c \
                            src/common/protocol/direct_session_protocol.c \
                            src/common/protocol/game_protocol.c \
                            src/spectrum/session/direct.c \
                            tests/spectrum/test_session_direct.c
SESSION_EVENT_TEST := $(BUILD_DIR)/netchesszx_session_event_test.exe
SESSION_EVENT_TEST_SRC := src/spectrum/config/session.c src/spectrum/session/identity.c src/spectrum/session/state.c \
                           src/common/protocol/direct_session_protocol.c \
                           src/common/protocol/game_protocol.c \
                           src/common/protocol/game_protocol_extra.c \
                           $(GAME_PROTOCOL_MACH_SRC) \
                           src/common/protocol/mqtt_session_protocol.c \
                          src/spectrum/transport/keepalive_protocol.c \
                          src/spectrum/session/mqtt.c src/spectrum/session/event.c \
                          src/spectrum/overlay/control_ovl.c \
                          tests/spectrum/test_session_event.c
SESSION_MQTT_TEST := $(BUILD_DIR)/netchesszx_session_mqtt_test.exe
SESSION_MQTT_TEST_SRC := src/spectrum/config/session.c src/spectrum/session/identity.c src/spectrum/session/state.c \
                         src/common/protocol/game_protocol.c \
                         src/common/protocol/mqtt_session_protocol.c \
                         src/spectrum/session/mqtt.c \
                         tests/spectrum/test_session_mqtt.c
SESSION_SPECTRUM_PAIR_TEST := $(BUILD_DIR)/netchesszx_session_spectrum_pair_test.exe
SESSION_SPECTRUM_PAIR_TEST_SRC := src/spectrum/config/session.c src/spectrum/session/identity.c src/spectrum/session/state.c \
                                  src/common/protocol/direct_session_protocol.c \
                                  src/common/protocol/game_protocol.c \
                                  src/common/protocol/mqtt_session_protocol.c \
                                  src/common/protocol/mqtt_session_protocol_format.c \
                                  src/spectrum/session/direct.c \
                                  src/spectrum/session/mqtt.c \
                                  tests/spectrum/test_session_spectrum_pair.c
SESSION_OUTGOING_TEST := $(BUILD_DIR)/netchesszx_session_outgoing_test.exe
SESSION_OUTGOING_TEST_SRC := src/common/protocol/game_protocol.c \
                             src/spectrum/config/session.c src/spectrum/session/identity.c src/spectrum/session/state.c \
                             src/spectrum/session/outgoing.c \
                             tests/spectrum/text_asm_host.c \
                             tests/spectrum/test_session_outgoing.c
STATUS_OVERLAY_TEST := $(BUILD_DIR)/netchesszx_status_overlay_test.exe
STATUS_OVERLAY_TEST_SRC := tests/spectrum/test_status_overlay.c
STATUS_OVERLAY_SPECTRANEXT_TEST := $(BUILD_DIR)/netchesszx_status_overlay_spectranext_test.exe
GUI_LOG_TEST := $(BUILD_DIR)/netchesszx_gui_log_test.exe
GUI_LOG_TEST_SRC := tests/spectrum/test_gui_log.c
TIME_TEST := $(BUILD_DIR)/netchesszx_time_test.exe
TIME_60_TEST := $(BUILD_DIR)/netchesszx_time_60_test.exe
TIME_TEST_SRC := src/spectrum/app/time.c tests/spectrum/test_time.c
TIME_RUNTIME_TEST := $(BUILD_DIR)/netchesszx_time_runtime_test.exe
TIME_RUNTIME_60_TEST := $(BUILD_DIR)/netchesszx_time_runtime_60_test.exe
SESSION_TRANSITIONS_TEST := $(BUILD_DIR)/netchesszx_session_transitions_test.exe
SESSION_TRANSITIONS_TEST_SRC := tests/spectrum/test_session_transitions.c tests/spectrum/text_asm_host.c src/spectrum/session/state.c src/common/protocol/game_protocol.c src/common/protocol/game_protocol_extra.c
GUI_TIMER_TEST := $(BUILD_DIR)/netchesszx_gui_timer_test.exe
GUI_TIMER_60_TEST := $(BUILD_DIR)/netchesszx_gui_timer_60_test.exe
GUI_TIMER_TEST_SRC := tests/spectrum/test_gui_timer.c
FILEUI_POLICY_TEST := $(BUILD_DIR)/netchesszx_fileui_policy_test.exe
FILEUI_POLICY_TEST_SRC := tests/spectrum/test_fileui_policy.c
SPECTRANEXT_LINK_TEST := $(BUILD_DIR)/netchesszx_spectranext_link_test.exe
SPECTRANEXT_LINK_TEST_SRC := tests/spectrum/test_spectranext_link.c
ZX_TAP := $(RELEASE_DIR)/$(ZX_NAME).tap
ZX_OVL := $(RELEASE_DIR)/$(ZX_NAME).OVL
ZX_DAT := $(RELEASE_DIR)/$(ZX_NAME).DAT
BUILD_DAT := $(BUILD_DIR)/$(ZX_NAME).DAT
OVL_DEFS := $(BUILD_DIR)/overlay_defs.asm
OVL_ATLAS_TABLE := $(BUILD_DIR)/overlay_atlas_table.asm
ATLAS_SEED_FILE := tools/overlay_atlas_seeds.json
ATLAS_SEED_PROFILE ?= classic
OVERLAY_BLOCK_SIZE ?= 2048
OVERLAY_SIZE_LIMIT ?= $(OVERLAY_BLOCK_SIZE)
ATLAS_EXTRA ?= JOURNAL RECOVERY
ATLAS_BINDING_PATHS := Makefile VERSION src/common src/spectrum asm \
                       tools/gen_overlay_atlas.py tools/netchesszx_bool_copt \
                       tools/netchesszx_overlay_copt
ATLAS_BINDING_DEPS = Makefile VERSION $(SPECTRUM_SRC) $(SPECTRUM_HEADERS) \
                      $(OVERLAY_SRC) $(SHRINK_ASM) $(EDIT_FIELD_ASM) \
                      $(SAN_ASM) $(SCREEN_ASM) $(EDITOR_STATE_ASM) $(RESIDENT_EXTRA_ASM) \
                      $(RESIDENT_INCLUDE_DEPS) $(SCREEN_INCLUDE_DEPS) \
                      $(OVERLAY_LOADER_ASM) \
                      tools/gen_overlay_atlas.py tools/netchesszx_bool_copt \
                      tools/netchesszx_overlay_copt
BUILD_CONFIG_STAMP := $(BUILD_DIR)/spectrum_config.json
ABI_MANIFEST := $(BUILD_DIR)/abi_manifest.json
ABI_BASELINE := docs/abi_manifest.baseline.json
NEXT_ABI_MANIFEST = $(NEXT_NEX_BUILD_DIR)/abi_manifest.json
NEXT_ABI_BASELINE := docs/abi_manifest.next.baseline.json
ABI_HEADERS := src/spectrum/overlay/overlay_api.h \
               src/spectrum/overlay/overlay_context.h \
               src/spectrum/overlay/overlay.h \
               src/spectrum/ui/info_panel.h \
               src/spectrum/render_status.h \
               src/spectrum/lowram_map.h \
               src/common/session/session.h
SIZE_REPORT := $(BUILD_DIR)/size_report.json
SIZE_BASELINE := docs/size_report.baseline.json
LITERAL_REPORT := $(BUILD_DIR)/literal_report.json
ZX_BUILD_LOG := $(BUILD_DIR)/$(ZX_NAME).build.log

ZX_TARGET_CFLAGS ?=
UART_BACKEND ?= divmmc
NET_BACKEND ?= esp_at
FS_BACKEND ?= esxdos
SPXN_DIR ?=
ifeq ($(filter esp_at spectranext,$(NET_BACKEND)),)
$(error unsupported NET_BACKEND=$(NET_BACKEND))
endif
ifeq ($(filter esxdos xfs,$(FS_BACKEND)),)
$(error unsupported FS_BACKEND=$(FS_BACKEND))
endif
ifeq ($(filter divmmc next none,$(UART_BACKEND)),)
$(error unsupported UART_BACKEND=$(UART_BACKEND))
endif
ifeq ($(FS_BACKEND),xfs)
ifneq ($(NET_BACKEND),spectranext)
$(error FS_BACKEND=xfs requires NET_BACKEND=spectranext)
endif
endif
NEXT_VISUAL_ASSETS := assets/next/ui_theme.asm assets/next/theme_constants.asm \
                      assets/next/coord_palette.asm assets/next/hint_inks.asm \
                      assets/next/piece_set_menu.asm $(NEXT_UI_ASSET_ASM)
ifeq ($(NET_BACKEND),spectranext)
DAT_PLATFORM_FLAG := --spectranext
else ifeq ($(UART_BACKEND),next)
DAT_PLATFORM_FLAG := --next
ASSET_ASM := $(NEXT_UI_ASSET_ASM)
DAT_PLATFORM_DEPS := assets/next/ui_theme.asm
ATLAS_BINDING_PATHS += $(NEXT_VISUAL_ASSETS)
ATLAS_BINDING_DEPS += $(NEXT_VISUAL_ASSETS)
RESIDENT_INCLUDE_DEPS += $(NEXT_VISUAL_ASSETS)
else
DAT_PLATFORM_FLAG :=
endif
UI_FAMILY := $(if $(filter next,$(UART_BACKEND)),next,zx)
UI_LAYOUT_HEADER := src/spectrum/ui/layout_$(UI_FAMILY).h
UI_LAYOUT_ASM := $(BUILD_DIR)/ui_layout.inc
UI_LAYOUT_INPUTS := $(UI_LAYOUT_HEADER) src/spectrum/ui/log_contract.h tools/gen_ui_layout.py
UI_PRESENTATION_HEADERS := $(wildcard src/spectrum/ui/layout*.h src/spectrum/ui/presentation*.h) src/spectrum/ui/log_contract.h
SESSION_APP_DEPS += $(UI_PRESENTATION_HEADERS)
ifneq ($(UART_BACKEND),next)
SPECTRUM_HEADERS := $(filter-out src/spectrum/ui/layout_next.h src/spectrum/ui/presentation_next.h,$(SPECTRUM_HEADERS))
ATLAS_BINDING_EXCLUDES := --binding-exclude asm/next --binding-exclude src/spectrum/ui/layout_next.h --binding-exclude src/spectrum/ui/presentation_next.h
endif
ifeq ($(UART_BACKEND),none)
UART_ASM :=
else
UART_ASM := asm/uart/$(UART_BACKEND)_uart.asm
endif
SCREEN_ASM ?= $(if $(filter next,$(UART_BACKEND)),asm/next/screen.asm,asm/spectrum/screen.asm)
SCREEN_INCLUDE_DEPS := $(wildcard asm/ula/*.inc) asm/app/screen_dispatch.inc \
                       asm/overlay/menu_config/setup_headers.inc \
                       $(wildcard $(dir $(SCREEN_ASM))board_*.inc) \
                       $(wildcard $(dir $(SCREEN_ASM))piece_*.inc)
OVERLAY_LOADER_ASM ?= asm/esxdos/overlay_loader.asm
EDITOR_STATE_ASM := asm/spectrum/editor_state.asm
FRAME_CLOCK_ASM := asm/spectrum/frame_clock.asm
RESIDENT_EXTRA_ASM ?=
CLASSIC_BOOT_ASM :=
CLASSIC_BOOT_REFS_ASM :=
CLASSIC_BOOT :=
CLASSIC_BOOT_FLAG :=
ifeq ($(NET_BACKEND):$(FS_BACKEND):$(UART_BACKEND),esp_at:esxdos:divmmc)
CLASSIC_BOOT := 1
CLASSIC_BOOT_ASM := asm/spectrum/classic_boot.asm
CLASSIC_BOOT_REFS_ASM := asm/spectrum/classic_boot_refs.asm
CLASSIC_BOOT_FLAG := -DNETCHESSZX_CLASSIC_BOOT
ifeq ($(filter $(CLASSIC_BOOT_REFS_ASM),$(RESIDENT_EXTRA_ASM)),)
override RESIDENT_EXTRA_ASM += $(CLASSIC_BOOT_REFS_ASM)
endif
endif
RESIDENT_INCLUDE_DEPS += asm/spectrum/setup_state.inc asm/spectrum/timer_roll.asm asm/spectrum/taboption.asm asm/spectrum/timer_roll_layout.inc
JOURNAL_ASM := asm/spectrum/journal.asm
# Packaging (JOURNAL overlay in the atlas), resident hook (journal.asm +
# app.c calls + the append entry inside SAVELOAD) and codec placement (STJ1
# inside SAVELOAD entries 0/1) are separate capabilities. Classic derives the
# hook from the atlas extra; Next enables both explicitly and packages no
# JOURNAL overlay. ATLAS_JOURNAL only means the overlay really exists.
JOURNAL_HOOK ?= $(if $(filter JOURNAL,$(ATLAS_EXTRA)),1,0)
STJ_SAVELOAD ?= 0
JOURNAL_FLAG := $(if $(filter JOURNAL,$(ATLAS_EXTRA)),-DATLAS_JOURNAL)
RECOVERY_FLAG := $(if $(filter RECOVERY,$(ATLAS_EXTRA)),-DNETCHESSZX_RECOVERY)
JOURNAL_HOOK_FLAG := $(if $(filter 1,$(JOURNAL_HOOK)),-DNETCHESSZX_JOURNAL_HOOK)
STJ_SAVELOAD_FLAG := $(if $(filter 1,$(STJ_SAVELOAD)),-DSTJ_SAVELOAD)
ifneq ($(filter 1,$(JOURNAL_HOOK)),)
ifeq ($(findstring $(JOURNAL_ASM),$(RESIDENT_EXTRA_ASM)),)
override RESIDENT_EXTRA_ASM += $(JOURNAL_ASM)
endif
else
override RESIDENT_EXTRA_ASM := $(filter-out $(JOURNAL_ASM),$(RESIDENT_EXTRA_ASM))
endif
RESIDENT_INCLUDE_DEPS ?=
UX_ASM_INCLUDES := asm/app/board_hints_contract.inc asm/app/board_hints_show.inc \
                   asm/app/board_hints_clear.inc asm/spectrum/board_hints_view.inc \
                   $(wildcard asm/platform/input_*.inc)
UX_RULES_INCLUDES := asm/app/board_hints_contract.inc asm/app/rules_hints_coordinator.inc \
                     asm/app/rules_hints_state.inc asm/spectrum/rules_hints_view.inc
RESIDENT_INCLUDE_DEPS += $(UX_ASM_INCLUDES)
SHRINK_ASM := asm/spectrum/shrink_kernels.asm
EDIT_FIELD_ASM := asm/spectrum/edit_field.asm
EDIT_BUF_OVL := asm/overlay/edit/edit_buf.asm
SAN_ASM := asm/spectrum/san.asm
ESX_COMMON_ASM := asm/esxdos/esx_fileio_spectalk.asm
ESX_FILEUI_ASM := asm/esxdos/esx_fileui.asm
ESX_SAVELOAD_ASM := asm/esxdos/esx_saveload.asm
ESX_FILEUI_OBJ := asm/esxdos/esx_fileui.o
ESX_SAVELOAD_OBJ := asm/esxdos/esx_saveload.o
SPXN_DIR_ABS :=
SPXN_RESIDENT_C :=
SPXN_RESIDENT_ASM :=
SPXN_RESIDENT_OBJS :=
SPXN_RESIDENT_LINK_OBJS :=
SPXN_CLOCK_C :=
SPXN_CLOCK_HEADERS :=
SPXN_TIME_OVERLAY_SRC :=
SPXN_ATOMIC_SRC :=
SPXN_ATOMIC_OBJ :=
SPXN_RESOLVE_C :=
SPXN_MATCH_C :=
SPXN_XFS_SOURCE :=
SPXN_XFS_OVERLAY_ASM :=

ifeq ($(NET_BACKEND),spectranext)
ifeq ($(strip $(SPXN_DIR)),)
$(error NET_BACKEND=spectranext requires SPXN_DIR=/path/to/SpectraNext/driver)
endif
ifneq ($(FS_BACKEND),xfs)
$(error NET_BACKEND=spectranext requires FS_BACKEND=xfs)
endif
ifneq ($(UART_BACKEND),none)
$(error NET_BACKEND=spectranext requires UART_BACKEND=none)
endif
SPXN_DIR_ABS := $(abspath $(SPXN_DIR))
SPECTRUM_SRC := $(filter-out src/spectrum/transport/esp_at.c,$(SPECTRUM_SRC))
SPXN_RESIDENT_C := $(SPXN_DIR_ABS)/spxn.c \
                   $(SPXN_DIR_ABS)/spxn_stream.c
SPXN_RESIDENT_ASM := $(SPXN_DIR_ABS)/spxn_rom.asm \
                     asm/esxdos/xfs_loader_spectranext.asm
SPXN_RESIDENT_OBJS := $(BUILD_DIR)/spxn.o \
                      $(BUILD_DIR)/spxn_stream.o \
                      $(BUILD_DIR)/spxn_rom.o \
                      $(BUILD_DIR)/xfs_loader_spectranext.o
SPXN_RESIDENT_LINK_OBJS := $(notdir $(SPXN_RESIDENT_OBJS))
SPXN_CLOCK_C := $(SPXN_DIR_ABS)/spxudp.c $(SPXN_DIR_ABS)/spxtime.c
SPXN_CLOCK_HEADERS := $(SPXN_DIR_ABS)/spxudp.h \
                      $(SPXN_DIR_ABS)/spxtime.h \
                      $(SPXN_DIR_ABS)/spxn_rom.h \
                      $(SPXN_DIR_ABS)/spxn.h
# The atomic replace unit is a standalone driver file: linking it with
# spxn_rom.asm pulls neither spxf.c nor its handle state, so it fits inside
# the CONFIG and SAVELOAD overlay slots and costs the resident nothing.
SPXN_ATOMIC_SRC := $(SPXN_DIR_ABS)/spxf_replace.asm
SPXN_ATOMIC_OBJ := $(BUILD_DIR)/spxf_replace_ovl.o
SPXN_RESOLVE_C := $(SPXN_DIR_ABS)/spxresolve.c
# The MATCH host's lobby (mailbox + operation 21) links into DIRECT only.
SPXN_MATCH_C := $(SPXN_DIR_ABS)/spxmatch.c $(SPXN_DIR_ABS)/spxinfo.c
SPXN_MATCH_HEADERS := $(SPXN_DIR_ABS)/spxmatch.h $(SPXN_DIR_ABS)/spxinfo.h
SPXN_XFS_SOURCE := $(SPXN_DIR_ABS)/adapters/xfs_compat.asm
SPXN_XFS_OVERLAY_ASM := $(BUILD_DIR)/xfs_compat.asm
SPXN_TIME_OVERLAY_SRC := asm/overlay/time/entry_time.asm \
                         src/spectrum/overlay/time_ovl.c \
                         $(SPXN_CLOCK_C) \
                         $(SPXN_CLOCK_HEADERS)
ATLAS_BINDING_PATHS += $(SPXN_RESIDENT_C) $(SPXN_RESIDENT_ASM) \
                       $(SPXN_RESOLVE_C) $(SPXN_MATCH_C) $(SPXN_MATCH_HEADERS) $(SPXN_XFS_SOURCE) \
                       $(SPXN_CLOCK_C) $(SPXN_CLOCK_HEADERS)
ATLAS_BINDING_DEPS += $(SPXN_RESIDENT_C) $(SPXN_RESIDENT_ASM) \
                      $(SPXN_RESOLVE_C) $(SPXN_MATCH_C) $(SPXN_MATCH_HEADERS) $(SPXN_XFS_SOURCE)
ESX_COMMON_ASM :=
ESX_FILEUI_ASM :=
ESX_SAVELOAD_ASM :=
ESX_FILEUI_OBJ :=
ESX_SAVELOAD_OBJ :=
ZX_TARGET_CFLAGS += -DNETCHESSZX_SPECTRANEXT -DNETCHESSZX_FS_XFS \
                    -DNETCHESSZX_TZ=0 \
                    -pragma-define:REGISTER_SP=0 -I$(SPXN_DIR_ABS)
endif

NEXT_OVERLAY_LOADER_ASM := asm/next/overlay_loader_next.asm
NEXT_GRAPHICS_BANK_ASM := asm/next/extension_bank_next.asm
NEXT_GRAPHICS_BANK_LAYOUT := asm/next/extension_bank_layout.asm
NEXT_EXTENSION_INCLUDES := asm/next/screen_extension_stubs_top.asm \
                           asm/overlay/menu_config/setup_headers.inc \
                           asm/next/screen_extension_stubs_tail.asm $(NEXT_VISUAL_ASSETS) \
                           $(wildcard asm/next/board_*.inc) asm/next/screen.asm \
                           src/spectrum/ui/layout_next.h
NEXT_RESIDENT_ASM := asm/next/graphics_bank_next.asm
NEXT_NEX_BUILD_DIR := $(BUILD_DIR)/nex
NEXT_NEX_STAGE_DIR := $(NEXT_NEX_BUILD_DIR)/stage
NEXT_NEX_RELEASE_DIR := release/Next
NEXT_SIZE_REPORT := $(NEXT_NEX_BUILD_DIR)/size_report.json
NEXT_GRAPHICS_BANK_DEFS := $(NEXT_NEX_BUILD_DIR)/next_graphics_defs.asm
NEXT_GRAPHICS_BANK_OBJ := $(NEXT_NEX_BUILD_DIR)/asm/next/extension_bank_next.o
NEXT_GRAPHICS_BANK_BIN := $(NEXT_NEX_BUILD_DIR)/SHATRANJ_EXTENSION.BIN
NEXT_GRAPHICS_BANK_ORG := 0x2000
NEXT_GRAPHICS_BANK_OFFSET := 0
NEXT_GRAPHICS_BANK_LIMIT := 5376
NEXT_EXTENSION_FREE_MIN := 512
NEXT_MIN_SP_GAP := 3072
NEXT_ZX_ORG := 28672
ZX0 ?= z88dk-zx0
NEXT_ZX0 ?= $(ZX0)
NEXT_BUNDLE_BANK_BASE := 8
NEXT_RAW_BANK_BASE := 16
NEXT_MAX_BUNDLE_BANKS := 4
NEXT_OVERLAY_OFFSET := 98304
NEXT_BUNDLE_DAT_OFFSET := 8192
NEXT_SPRITE_BIN := assets/next/lichess_piece_sprites.bin
NEXT_SPRITE_PALETTE_ASM := assets/next/lichess_sprite_palette.asm
NEXT_SPRITE_PAL_BIN := assets/next/lichess_sprite_palette.bin
NEXT_SPRITE_META := assets/next/lichess_piece_sprites.json
NEXT_SPRITE_SOURCE_ASSETS := $(wildcard assets/pc-client/piece_sets/*/*.svg) \
                             $(wildcard assets/pc-client/boards/*.png) \
                             $(wildcard assets/pc-client/boards/*.jpg) \
                             $(wildcard assets/pc-client/boards/*.jpeg)
NEXT_SPRITE_OFFSET := 16384
NEXT_SPRITE_PAL_OFFSET := 32768
NEXT_ABOUT_NXI_SRC := assets/next/about_screen.nxi
NEXT_ABOUT_NXI := $(NEXT_NEX_BUILD_DIR)/about_screen_baked.nxi
NEXT_ABOUT_PAL_OFFSET := 33792
NEXT_ABOUT_PIXELS_OFFSET := 49152
ZX_NEX := $(NEXT_NEX_RELEASE_DIR)/$(ZX_NAME).nex
# Keep the Wi-Fi-enabled Next emulator independent of the Sprinter executable.
ZXNEXT_MAME_LOCAL := $(abspath $(BUILD_DIR)/zxnext/mame_zxnext)
ZXNEXT_MAME ?= $(if $(wildcard $(ZXNEXT_MAME_LOCAL)),$(ZXNEXT_MAME_LOCAL),mame_zxnext)
ZXNEXT_MAME_SOURCE ?= $(abspath $(BUILD_DIR)/zxnext/mame-source)
ZXNEXT_ROMPATH ?= $(abspath $(BUILD_DIR)/zxnext/roms)
ZXNEXT_EXTRA ?=


ZX_CLIB := sdcc_iy
ZX_ASMFLAGS := -DNETCHESSZX_SDCC_IY $(JOURNAL_FLAG) $(RECOVERY_FLAG) $(JOURNAL_HOOK_FLAG) $(STJ_SAVELOAD_FLAG) $(CLASSIC_BOOT_FLAG)
ifeq ($(NET_BACKEND),spectranext)
# No overlay calls the adapter's esx_freplace (saves use spxf_replace_atomic),
# so every overlay copy of xfs_compat.asm leaves it out.
ZX_ASMFLAGS += -DNETCHESSZX_SPECTRANEXT -DNETCHESSZX_FS_XFS \
               -DSPXN_ROM_HELD -DSPXN_ROM_HELD_EXTERNAL -DSPXN_XFS_NO_REPLACE \
               -DSPXN_XFS_STATE_BASE=0x5B50 \
               -DSPXN_XFS_DIR_SCRATCH=0x662B \
               -DSPXN_XFS_SCRATCH_PRESERVE_SIZE=0
endif
# The .nex banking build (Next loader) also flags standalone-assembled ASM
# overlays so they select the MMU-specific variants.
ifeq ($(OVERLAY_LOADER_ASM),$(NEXT_OVERLAY_LOADER_ASM))
ZX_ASMFLAGS += -DNETCHESSZX_NEXT -DNETCHESSZX_NEXT_BANKING
else ifeq ($(NET_BACKEND)/$(UART_BACKEND),esp_at/divmmc)
# Classic starts the stack at the top of RAM and keeps the DIRECT receive
# slots above the IM2 vector (asm/esxdos/overlay_loader.asm).
ZX_ASMFLAGS += -DNETCHESSZX_HIGH_SCRATCH
ZX_TARGET_CFLAGS += -DNETCHESSZX_HIGH_SCRATCH -pragma-define:REGISTER_SP=0
endif
ZX_SDCC_CFLAGS := -compiler=sdcc -Cs--no-reg-params --opt-code-size --fomit-frame-pointer \
                  -Cs--max-allocs-per-node$(MAX_ALLOCS_PER_NODE) \
                  -DNETCHESSZX_SDCC_IY $(JOURNAL_FLAG) $(RECOVERY_FLAG) $(JOURNAL_HOOK_FLAG) $(STJ_SAVELOAD_FLAG) $(CLASSIC_BOOT_FLAG) \
                  $(addprefix -Ca,$(ZX_ASMFLAGS))
ZX_LDFLAGS := -Wl,--gc-sections
ZX_Z80ASM := $(Z80ASM) $(ZX_ASMFLAGS)

ZX_CFLAGS := -vn -startup=31 -clib=$(ZX_CLIB) -SO3 -m \
             -custom-copt-rules=$(BUILD_DIR_UP)tools/netchesszx_bool_copt \
             $(ZX_SDCC_CFLAGS) \
             -Ca-I$(patsubst %/,%,$(BUILD_DIR_UP)) \
             -I$(BUILD_DIR_UP)src \
             -pragma-define:CLIB_MALLOC_HEAP_SIZE=0 \
             -pragma-define:CLIB_STDIO_HEAP_SIZE=0 \
             -pragma-define:CRT_ENABLE_STDIO=0 \
             -pragma-define:CRT_ENABLE_EIDI=0 \
             -pragma-define:CRT_STACK_SIZE=512 \
              -DNETCHESSZX_FIXED_LOW_RAM \
             -zorg=$(ZX_ORG) \
             -DNETCHESSZX_PORT=$(PORT) \
             -DNETCHESSZX_MQTT_HOST_TOKEN=$(MQTT_HOST) \
             -DNETCHESSZX_MQTT_PORT=$(MQTT_PORT) \
             -DNETCHESSZX_MQTT_CODE_TOKEN=$(MQTT_CODE) \
              $(ZX_LDFLAGS) \
              $(ZX_EXTRA_CFLAGS) \
              $(ZX_TARGET_CFLAGS)
ZX_OVL_CFLAGS := -vn -clib=$(ZX_CLIB) -SO3 -m \
                  -custom-copt-rules=$(BUILD_DIR_UP)tools/netchesszx_overlay_copt \
                  $(ZX_SDCC_CFLAGS) \
                  -I$(BUILD_DIR_UP)src \
                -DNETCHESSZX_FIXED_LOW_RAM \
                  $(ZX_EXTRA_CFLAGS) \
                  $(ZX_TARGET_CFLAGS)
MQTT_CONNECT_OVL_CFLAGS := -DNETCHESSZX_MQTT_PORT=$(MQTT_PORT)
CONFIG_OVL_CFLAGS := -DNETCHESSZX_MQTT_CODE_TOKEN=$(MQTT_CODE)
SPXN_CLOCK_OVL_CFLAGS := --opt-code-size \
                         -DNETCHESSZX_TIME_HOST_TOKEN=$(TIME_HOST)
SPXN_RESIDENT_CFLAGS := $(filter-out -m,$(ZX_OVL_CFLAGS))

OVERLAY_SRC := asm/overlay/rules/entry_rules.asm \
               asm/overlay/rules/rules_stub.asm \
               $(UX_RULES_INCLUDES) \
               asm/overlay/board/entry_board.asm \
               asm/overlay/board/helpers.asm \
               src/spectrum/overlay/board_apply_ovl.c \
               $(BOARD_APPLY_IMPL) \
               asm/overlay/gui_log/entry_gui_log.asm \
               src/spectrum/overlay/gui_log_ovl.c \
               asm/overlay/input_edit/entry_input_edit.asm \
               asm/overlay/input_edit/setup_edit_line.asm \
               src/spectrum/overlay/input_edit_ovl.c \
               $(EDIT_BUF_OVL) \
               asm/overlay/mqtt_connect/entry_mqtt_connect.asm \
               src/spectrum/overlay/mqtt_connect_ovl.c \
               src/spectrum/session/mqtt_connect_actions_ovl.c \
               asm/overlay/mqtt_tx/entry_mqtt_tx.asm \
               src/spectrum/overlay/mqtt_tx_ovl.c \
               src/spectrum/session/mqtt_tx_actions_ovl.c \
               $(SPXN_TIME_OVERLAY_SRC) \
               $(SPXN_ATOMIC_SRC) \
               $(SPXN_RESOLVE_C) \
               $(SPXN_MATCH_C) \
               $(SPXN_MATCH_HEADERS) \
               $(SPXN_XFS_OVERLAY_ASM) \
               asm/overlay/direct/entry_direct.asm \
               $(if $(filter spectranext,$(NET_BACKEND)),asm/overlay/direct/entry_direct_spectranext.asm asm/overlay/direct/match_picker.asm src/spectrum/overlay/match_picker.inc) \
               src/spectrum/overlay/direct_ovl.c \
               asm/overlay/menu_config/entry_menu_config.asm \
               asm/overlay/menu_logic/entry_menu_logic.asm \
               src/spectrum/overlay/status_ovl.c \
               asm/overlay/fileui/entry_fileui.asm \
               src/spectrum/overlay/fileui_ovl.c \
               asm/overlay/setup/entry_setup.asm \
               asm/overlay/saveload/entry_saveload.asm \
               src/spectrum/overlay/saveload_ovl.c \
               asm/overlay/restore/entry_restore.asm \
               src/spectrum/overlay/restore_ovl.c \
               asm/overlay/about/entry_about.asm \
               asm/overlay/control/entry_control.asm \
               src/spectrum/overlay/control_ovl.c \
               asm/overlay/config/entry_config.asm \
               src/spectrum/overlay/config_ovl.c \
               asm/overlay/time_config/entry_time_config.asm \
               asm/overlay/recovery/entry_recovery.asm \
               asm/overlay/recovery/rcv_store.asm \
               asm/overlay/recovery/rcv_resume.asm \
               asm/overlay/recovery/rcv_layout.inc \
               asm/overlay/saveload/journal_append.asm \
               asm/overlay/journal/stj_codec.asm \
               asm/overlay/journal/stj_saveload.asm \
               asm/esxdos/esx_fsync.asm \
               src/spectrum/overlay/recovery_ovl.c \
               $(GAME_PROTOCOL_MACH_SRC) \
               $(ESX_COMMON_ASM) \
               $(ESX_FILEUI_ASM) \
               $(ESX_SAVELOAD_ASM) \
               src/spectrum/overlay/overlay_api.h

NEXT_NEX_CONFIG_STAMP := $(NEXT_NEX_BUILD_DIR)/nex_config.json
# Every overlay ASM source/include: build_overlays.py links some files that no
# entry INCLUDEs (e.g. saveload/game_stats.asm), and INCLUDEd pages such as
# about/game_stats_render.asm are invisible to an explicit list. A missing one
# left the NEX stale while Classic (which tracks INCLUDEs itself) rebuilt.
NEXT_OVERLAY_ASM_DEPS := $(wildcard asm/overlay/*/*.asm asm/overlay/*/*.inc)
NEXT_NEX_INPUTS := Makefile $(SPECTRUM_SRC) $(SPECTRUM_HEADERS) $(OVERLAY_SRC) $(NEXT_OVERLAY_ASM_DEPS) \
                   $(SCREEN_INCLUDE_DEPS) $(UI_LAYOUT_INPUTS) \
                   $(SHRINK_ASM) $(EDIT_FIELD_ASM) $(SAN_ASM) \
                   $(RESIDENT_INCLUDE_DEPS) \
                   asm/spectrum/screen.asm asm/spectrum/text.asm \
                   $(NEXT_OVERLAY_LOADER_ASM) $(NEXT_RESIDENT_ASM) \
                   asm/uart/next_uart.asm \
                   tools/netchesszx_bool_copt tools/netchesszx_overlay_copt \
                   tools/check_sdcc_iy_contract.py \
                   tools/check_tap_image.py tools/gen_overlay_defs.py \
                   tools/gen_overlay_atlas.py tools/gen_assets.py \
                   tools/build_overlays.py \
                   $(ATLAS_SEED_FILE) $(ASSET_ASM) $(PIECE_ASM) \
                   $(ABOUT_BOARD) VERSION

.NOTPARALLEL:

.PHONY: all check full-check module-guards layering-check layering-report overlay-cap-check overlay-cap-report overlay-entry-abi-check transport-contract-check mqtt-client-id-check pc-direct-policy-check pc-policy-guard spectrum-direct-policy-check session-boundaries-check test spectranext-config-test spectranext-storage-test spectranext-network-test spectranext-conformance-test spectranext-clock-test spectranext-port-build spectranext-direct spectranext-pages status-overlay-test gui-log-test time-test gui-timer-test fileui-policy-test session-core-test session-mqtt-parity-test session-direct-core-test session-direct-parity-test spectrum-rules-asm-test rules-deep rules-oracle session-spectrum-pair-test tap tap-direct-overlay tap-divmmc tap-spectranext spectranext-size-report next-size-report next nex nex-size-report overlay-size sdcc-iy-contract-check abi-manifest abi-next-manifest abi-baseline abi-next-baseline abi-check abi-next-check size-report size-baseline size-check literal-report client client-msvc client-cmake clean clean-spectrum clean-client FORCE

all: NEXT_STATIC_TESTS_DONE := 1
all: check test tap nex client

$(BUILD_DIR):
	mkdir -p $(BUILD_DIR)

ifneq ($(SPXN_DIR_ABS),)
$(BUILD_DIR)/spxn.o: $(SPXN_DIR_ABS)/spxn.c $(SPXN_DIR_ABS)/spxn.h $(SPXN_DIR_ABS)/spxn_internal.h $(SPXN_DIR_ABS)/spxn_rom.h Makefile | $(BUILD_DIR)
	cd $(BUILD_DIR) && $(ZCC) +z80 $(SPXN_RESIDENT_CFLAGS) -c $(SPXN_DIR_ABS)/spxn.c -o spxn.o

$(BUILD_DIR)/spxn_stream.o: $(SPXN_DIR_ABS)/spxn_stream.c $(SPXN_DIR_ABS)/spxn_stream.h $(SPXN_DIR_ABS)/spxn.h Makefile | $(BUILD_DIR)
	cd $(BUILD_DIR) && $(ZCC) +z80 $(SPXN_RESIDENT_CFLAGS) -c $(SPXN_DIR_ABS)/spxn_stream.c -o spxn_stream.o

$(BUILD_DIR)/spxn_rom.o: $(SPXN_DIR_ABS)/spxn_rom.asm Makefile | $(BUILD_DIR)
	cp -f $(SPXN_DIR_ABS)/spxn_rom.asm $(BUILD_DIR)/spxn_rom.asm
	cd $(BUILD_DIR) && $(ZX_Z80ASM) spxn_rom.asm

$(BUILD_DIR)/xfs_loader_spectranext.o: asm/esxdos/xfs_loader_spectranext.asm Makefile | $(BUILD_DIR)
	cp -f asm/esxdos/xfs_loader_spectranext.asm $(BUILD_DIR)/xfs_loader_spectranext.asm
	cd $(BUILD_DIR) && $(ZX_Z80ASM) xfs_loader_spectranext.asm

$(BUILD_DIR)/xfs_compat.asm: $(SPXN_DIR_ABS)/adapters/xfs_compat.asm Makefile | $(BUILD_DIR)
	cp -f $(SPXN_DIR_ABS)/adapters/xfs_compat.asm $(BUILD_DIR)/xfs_compat.asm
endif

$(RULES_TEST): $(RULES_TEST_SRC) src/common/chess/position.h src/common/chess/legal.h src/common/chess/rules_compact.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) $(RULES_TEST_SRC) -o $@

$(RULES_TEST) $(BOARD_TEST) $(RULES_COMPACT_PERFT_TEST): src/common/chess/action.h
$(ACTION_TEST): $(ACTION_TEST_SRC) $(BOARD_APPLY_IMPL) src/common/chess/action.h src/common/chess/legal.h src/spectrum/board/board.h src/common/protocol/game_protocol.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) -DNETCHESSZX_HOST_TEST $(ACTION_TEST_SRC) -o $@

.PHONY: action-test
action-test: $(ACTION_TEST)
	./$(ACTION_TEST)

test: action-test

$(MOVE_COORDS_TEST): $(MOVE_COORDS_TEST_SRC) src/common/chess/move_coords.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) $(MOVE_COORDS_TEST_SRC) -o $@

$(GAME_STATS_TEST): $(GAME_STATS_TEST_SRC) src/common/chess/game_stats.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) $(GAME_STATS_TEST_SRC) -o $@

.PHONY: game-stats-test
game-stats-test: $(GAME_STATS_TEST)
	./$(GAME_STATS_TEST)

test: game-stats-test

$(SAVEGAME_WIRE_TEST): $(SAVEGAME_WIRE_TEST_SRC) src/common/savegame/savegame_wire.h src/common/savegame/savegame_format.h src/spectrum/restore/restore.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) -DNETCHESSZX_HOST_TEST -D__z88dk_fastcall= \
		$(SAVEGAME_WIRE_TEST_SRC) -o $@

$(RECOVERY_CAPTURE_TEST): tests/spectrum/test_recovery_capture.c src/spectrum/overlay/recovery_ovl.c src/spectrum/overlay/restore_ovl.c | $(BUILD_DIR)
	$(CC) $(CFLAGS) -Wno-pointer-to-int-cast -Wno-int-to-pointer-cast \
		tests/spectrum/test_recovery_capture.c -o $@

$(JOURNAL_TEST): $(JOURNAL_TEST_SRC) src/common/savegame/journal.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) $(JOURNAL_TEST_SRC) -o $@

$(BOARD_TEST): $(BOARD_TEST_SRC) $(BOARD_APPLY_IMPL) src/spectrum/board/board.h src/spectrum/board/san.h src/common/chess/rules_compact.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) -DNETCHESSZX_HOST_TEST $(BOARD_TEST_SRC) -o $@

$(RULES_COMPACT_PERFT_TEST): $(RULES_COMPACT_PERFT_TEST_SRC) $(BOARD_APPLY_IMPL) src/spectrum/board/board.h src/common/chess/rules_compact.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) -DNETCHESSZX_HOST_TEST $(RULES_COMPACT_PERFT_TEST_SRC) -o $@

$(MQTT_TEST): $(MQTT_TEST_SRC) src/common/mqtt/mqtt.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) $(MQTT_TEST_SRC) -o $@

$(MQTT_STREAM_TEST): $(MQTT_STREAM_TEST_SRC) src/spectrum/transport/net.c src/spectrum/overlay/mqtt_connect_ovl.c | $(BUILD_DIR)
	$(CC) $(CFLAGS) -Wno-pointer-to-int-cast -DNETCHESSZX_HOST_TEST -D__z88dk_fastcall= \
		$(HOST_INCLUDED_C_CFLAGS) $(HOST_GC_CFLAGS) $(MQTT_STREAM_TEST_SRC) $(HOST_GC_LDFLAGS) -o $@


$(MQTT_STREAM_NEXT_TEST): $(MQTT_STREAM_TEST_SRC) src/spectrum/transport/net.c src/spectrum/overlay/mqtt_connect_ovl.c | $(BUILD_DIR)
	$(CC) $(CFLAGS) -Wno-pointer-to-int-cast -DNETCHESSZX_HOST_TEST -DNETCHESSZX_NEXT -D__z88dk_fastcall= \
		$(HOST_INCLUDED_C_CFLAGS) $(HOST_GC_CFLAGS) $(MQTT_STREAM_TEST_SRC) $(HOST_GC_LDFLAGS) -o $@

$(UART_PLATFORM_NEXT_TEST): $(UART_PLATFORM_TEST_SRC) src/spectrum/platform/uart.h src/spectrum/lowram_map.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) -DNETCHESSZX_HOST_TEST -DNETCHESSZX_NEXT $(UART_PLATFORM_TEST_SRC) -o $@

$(GAME_PROTOCOL_TEST) $(ESP_AT_TEST) $(ESP_AT_NEXT_TEST): src/common/text.h

$(GAME_PROTOCOL_TEST): $(GAME_PROTOCOL_TEST_SRC) src/common/protocol/game_protocol.h src/common/protocol/platform_protocol.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) $(GAME_PROTOCOL_TEST_SRC) -o $@

$(ESP_AT_TEST): $(ESP_AT_TEST_SRC) src/spectrum/transport/esp_at.h src/spectrum/platform/net_runtime.h src/spectrum/platform/uart.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) -DNETCHESSZX_HOST_TEST $(ESP_AT_TEST_SRC) -o $@

$(ESP_AT_NEXT_TEST): $(ESP_AT_TEST_SRC) src/spectrum/transport/esp_at.h src/spectrum/platform/net_runtime.h src/spectrum/platform/uart.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) -Wno-unused-function -DNETCHESSZX_HOST_TEST -DNETCHESSZX_NEXT $(ESP_AT_TEST_SRC) -o $@

$(UART_PLATFORM_TEST): $(UART_PLATFORM_TEST_SRC) src/spectrum/platform/uart.h src/spectrum/lowram_map.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) -DNETCHESSZX_HOST_TEST $(UART_PLATFORM_TEST_SRC) -o $@

$(DIRECT_IPD_TEST): $(DIRECT_IPD_TEST_SRC) src/spectrum/overlay/direct_ovl.c src/spectrum/overlay/overlay_api.h src/spectrum/transport/net.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) -DNETCHESSZX_HOST_TEST -D__z88dk_fastcall= $(DIRECT_IPD_TEST_SRC) -o $@

$(MQTT_SESSION_PROTOCOL_TEST): $(MQTT_SESSION_PROTOCOL_TEST_SRC) src/common/protocol/mqtt_session_protocol.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) $(MQTT_SESSION_PROTOCOL_TEST_SRC) -o $@

$(DIRECT_SESSION_PROTOCOL_TEST): $(DIRECT_SESSION_PROTOCOL_TEST_SRC) src/common/protocol/direct_session_protocol.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) $(DIRECT_SESSION_PROTOCOL_TEST_SRC) -o $@

$(SESSION_CORE_TEST): $(SESSION_CORE_TEST_SRC) src/common/session/session.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) $(SESSION_CORE_TEST_SRC) -o $@

session-core-test: $(SESSION_CORE_TEST)
	./$(SESSION_CORE_TEST)

$(SESSION_MQTT_PARITY_60_TEST) $(SESSION_MQTT_PARITY_NEXT_60_TEST): CFLAGS += -DNETCHESSZX_SESSION_FRAME_HZ=60
$(SESSION_MQTT_PARITY_NEXT_TEST) $(SESSION_MQTT_PARITY_NEXT_60_TEST): CFLAGS += -DNETCHESSZX_NEXT -DNETCHESSZX_NEXT_BANKING

$(SESSION_MQTT_PARITY_TEST) $(SESSION_MQTT_PARITY_60_TEST) $(SESSION_MQTT_PARITY_NEXT_TEST) $(SESSION_MQTT_PARITY_NEXT_60_TEST): $(SESSION_MQTT_PARITY_TEST_SRC) $(BOARD_APPLY_IMPL) tests/session/mqtt_session_transcripts.h src/spectrum/app/app.c $(SESSION_APP_DEPS) src/spectrum/app/time.h src/spectrum/session/timing.h src/spectrum/overlay/mqtt_connect_ovl.c src/spectrum/overlay/mqtt_tx_ovl.c src/spectrum/session/mqtt_connect_actions_ovl.c src/spectrum/session/mqtt_tx_actions_ovl.c | $(BUILD_DIR)
	$(CC) $(CFLAGS) -DNETCHESSZX_HOST_TEST -DNETCHESSZX_HOST_SESSION_TEST \
		-D__z88dk_fastcall= -include tests/session/host_overlay_context.h $(HOST_GC_CFLAGS) \
		$(SESSION_MQTT_PARITY_TEST_SRC) $(SPECTRUM_INTERACTION_SRC) src/spectrum/ui/setup.c $(HOST_GC_LDFLAGS) -o $@

session-mqtt-parity-test: $(SESSION_MQTT_PARITY_TEST) $(SESSION_MQTT_PARITY_60_TEST) $(SESSION_MQTT_PARITY_NEXT_TEST) $(SESSION_MQTT_PARITY_NEXT_60_TEST)
	./$(SESSION_MQTT_PARITY_TEST)
	./$(SESSION_MQTT_PARITY_60_TEST)
	./$(SESSION_MQTT_PARITY_NEXT_TEST)
	./$(SESSION_MQTT_PARITY_NEXT_60_TEST)

$(SESSION_DIRECT_CORE_TEST): $(SESSION_DIRECT_CORE_TEST_SRC) src/common/session/session.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) $(SESSION_DIRECT_CORE_TEST_SRC) -o $@

session-direct-core-test: $(SESSION_DIRECT_CORE_TEST)
	./$(SESSION_DIRECT_CORE_TEST)

$(SESSION_DIRECT_PARITY_TEST): $(SESSION_DIRECT_PARITY_TEST_SRC) $(BOARD_APPLY_IMPL) tests/session/direct_parity.h src/spectrum/app/app.c $(SESSION_APP_DEPS) src/spectrum/app/time.h src/spectrum/overlay/direct_ovl.c src/spectrum/session/timing.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) -DNETCHESSZX_HOST_TEST -DNETCHESSZX_HOST_SESSION_TEST -DNETCHESSZX_RECOVERY \
		-D__z88dk_fastcall= $(HOST_GC_CFLAGS) \
		$(SESSION_DIRECT_PARITY_TEST_SRC) $(SPECTRUM_INTERACTION_SRC) src/spectrum/ui/setup.c $(HOST_GC_LDFLAGS) -o $@

$(SESSION_DIRECT_PARITY_NEXT_TEST): $(SESSION_DIRECT_PARITY_TEST_SRC) $(BOARD_APPLY_IMPL) tests/session/direct_parity.h src/spectrum/app/app.c $(SESSION_APP_DEPS) src/spectrum/app/time.h src/spectrum/overlay/direct_ovl.c src/spectrum/session/timing.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) -DNETCHESSZX_HOST_TEST -DNETCHESSZX_HOST_SESSION_TEST \
		-DNETCHESSZX_NEXT -DNETCHESSZX_NEXT_BANKING -DNETCHESSZX_RECOVERY \
		-D__z88dk_fastcall= $(HOST_GC_CFLAGS) \
		$(SESSION_DIRECT_PARITY_TEST_SRC) $(SPECTRUM_INTERACTION_SRC) src/spectrum/ui/setup.c $(HOST_GC_LDFLAGS) -o $@

$(SESSION_DIRECT_PARITY_NEXT_60_TEST): $(SESSION_DIRECT_PARITY_TEST_SRC) $(BOARD_APPLY_IMPL) tests/session/direct_parity.h src/spectrum/app/app.c $(SESSION_APP_DEPS) src/spectrum/app/time.h src/spectrum/overlay/direct_ovl.c src/spectrum/session/timing.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) -DNETCHESSZX_HOST_TEST -DNETCHESSZX_HOST_SESSION_TEST \
		-DNETCHESSZX_NEXT -DNETCHESSZX_NEXT_BANKING -DNETCHESSZX_RECOVERY \
		-DNETCHESSZX_SESSION_FRAME_HZ=60 \
		-D__z88dk_fastcall= $(HOST_GC_CFLAGS) \
		$(SESSION_DIRECT_PARITY_TEST_SRC) $(SPECTRUM_INTERACTION_SRC) src/spectrum/ui/setup.c $(HOST_GC_LDFLAGS) -o $@

$(SESSION_DIRECT_PARITY_SPECTRANEXT_TEST): $(SESSION_DIRECT_PARITY_TEST_SRC) $(BOARD_APPLY_IMPL) tests/session/direct_parity.h tests/spectrum/spectranext_api_fixture.h src/spectrum/app/app.c $(SESSION_APP_DEPS) src/spectrum/app/time.h src/spectrum/overlay/direct_ovl.c src/spectrum/session/timing.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) -DNETCHESSZX_HOST_TEST -DNETCHESSZX_HOST_SESSION_TEST \
		-DNETCHESSZX_SPECTRANEXT -DNETCHESSZX_RECOVERY \
		-D__z88dk_fastcall= $(HOST_GC_CFLAGS) \
		$(SESSION_DIRECT_PARITY_TEST_SRC) $(SPECTRUM_INTERACTION_SRC) src/spectrum/ui/setup.c $(HOST_GC_LDFLAGS) -o $@

$(SESSION_DIRECT_PARITY_SPECTRANEXT_60_TEST): $(SESSION_DIRECT_PARITY_TEST_SRC) $(BOARD_APPLY_IMPL) tests/session/direct_parity.h tests/spectrum/spectranext_api_fixture.h src/spectrum/app/app.c $(SESSION_APP_DEPS) src/spectrum/app/time.h src/spectrum/overlay/direct_ovl.c src/spectrum/session/timing.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) -DNETCHESSZX_HOST_TEST -DNETCHESSZX_HOST_SESSION_TEST \
		-DNETCHESSZX_SPECTRANEXT -DNETCHESSZX_RECOVERY -DNETCHESSZX_SESSION_FRAME_HZ=60 \
		-D__z88dk_fastcall= $(HOST_GC_CFLAGS) \
		$(SESSION_DIRECT_PARITY_TEST_SRC) $(SPECTRUM_INTERACTION_SRC) src/spectrum/ui/setup.c $(HOST_GC_LDFLAGS) -o $@

session-direct-parity-test: $(SESSION_DIRECT_PARITY_TEST)
	./$(SESSION_DIRECT_PARITY_TEST)

$(KEEPALIVE_PROTOCOL_TEST): $(KEEPALIVE_PROTOCOL_TEST_SRC) src/spectrum/transport/keepalive_protocol.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) $(KEEPALIVE_PROTOCOL_TEST_SRC) -o $@

$(SESSION_CONFIG_TEST): $(SESSION_CONFIG_TEST_SRC) src/spectrum/config/session.h src/spectrum/session/identity.h src/spectrum/session/state.h src/spectrum/transport/net.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) $(SESSION_CONFIG_TEST_SRC) -o $@

$(APP_CONFIG_FORMAT_TEST): $(APP_CONFIG_FORMAT_TEST_SRC) src/spectrum/config/app_config_format.h src/spectrum/config/session.h src/spectrum/session/identity.h src/spectrum/session/state.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) $(APP_CONFIG_FORMAT_TEST_SRC) -o $@

$(CONFIG_OVERLAY_TEST): $(CONFIG_OVERLAY_TEST_SRC) src/spectrum/overlay/config_ovl.c src/spectrum/config/app_config_format.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) $(CONFIG_OVERLAY_TEST_SRC) -o $@

$(SPECTRANEXT_CONFIG_TEST): $(SPECTRANEXT_CONFIG_TEST_SRC) src/spectrum/overlay/config_ovl.c src/spectrum/config/app_config_format.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) -Wno-int-to-pointer-cast -Wno-pointer-to-int-cast \
		$(SPECTRANEXT_CONFIG_TEST_SRC) -o $@

spectranext-config-test: $(SPECTRANEXT_CONFIG_TEST)
	./$(SPECTRANEXT_CONFIG_TEST)

$(SPECTRANEXT_STORAGE_TEST): $(SPECTRANEXT_STORAGE_TEST_SRC) src/spectrum/overlay/saveload_ovl.c src/common/savegame/savegame_format.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) -Wno-int-to-pointer-cast -Wno-pointer-to-int-cast \
		$(SPECTRANEXT_STORAGE_TEST_SRC) -o $@

spectranext-storage-test: $(SPECTRANEXT_STORAGE_TEST) tests/tools/test_spectrum_asm_vectors.py
	./$(SPECTRANEXT_STORAGE_TEST)
	"$(PYTHON)" -c "import runpy; runpy.run_path('tests/tools/test_spectrum_asm_vectors.py')['run_spectranext_storage_source_guard']()"

$(SAVELOAD_ESXDOS_TEST): $(SAVELOAD_ESXDOS_TEST_SRC) src/spectrum/overlay/saveload_ovl.c src/common/savegame/savegame_format.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) -Wno-int-to-pointer-cast -Wno-pointer-to-int-cast \
		$(SAVELOAD_ESXDOS_TEST_SRC) -o $@

$(SESSION_PING_TEST): $(SESSION_PING_TEST_SRC) src/spectrum/session/ping.h src/spectrum/session/timing.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) $(SESSION_PING_TEST_SRC) -o $@

$(SESSION_PING_NEXT_TEST): $(SESSION_PING_TEST_SRC) src/spectrum/session/ping.h src/spectrum/session/timing.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) -DNETCHESSZX_NEXT $(SESSION_PING_TEST_SRC) -o $@

$(SESSION_PING_SPECTRANEXT_TEST): $(SESSION_PING_TEST_SRC) src/spectrum/session/ping.h src/spectrum/session/timing.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) -DNETCHESSZX_SPECTRANEXT $(SESSION_PING_TEST_SRC) -o $@

$(MQTT_CONNECT_ACTIONS_TEST): tests/spectrum/test_mqtt_connect_actions.c src/spectrum/session/mqtt_connect_actions_ovl.c src/spectrum/session/mqtt_wire.c src/spectrum/session/identity.c tests/spectrum/text_asm_host.c | $(BUILD_DIR)
	$(CC) $(CFLAGS) -DNETCHESSZX_HOST_SESSION_TEST -D__z88dk_fastcall= $(HOST_INCLUDED_C_CFLAGS) $(HOST_GC_CFLAGS) tests/spectrum/test_mqtt_connect_actions.c $(HOST_GC_LDFLAGS) -o $@

test: $(MQTT_CONNECT_ACTIONS_TEST)

$(SESSION_POLL_TEST): $(SESSION_POLL_TEST_SRC) src/spectrum/config/session.h src/spectrum/session/identity.h src/spectrum/session/state.h src/spectrum/session/poll.h src/spectrum/session/ping.h src/spectrum/session/timing.h src/spectrum/session/event.h src/spectrum/transport/link.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) $(SESSION_POLL_TEST_SRC) -o $@

$(SESSION_POLL_60_TEST): $(SESSION_POLL_TEST_SRC) src/spectrum/config/session.h src/spectrum/session/identity.h src/spectrum/session/state.h src/spectrum/session/poll.h src/spectrum/session/ping.h src/spectrum/session/timing.h src/spectrum/session/event.h src/spectrum/transport/link.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) -DNETCHESSZX_SESSION_FRAME_HZ=60 $(SESSION_POLL_TEST_SRC) -o $@

$(SESSION_POLL_SPECTRANEXT_TEST): $(SESSION_POLL_TEST_SRC) src/spectrum/config/session.h src/spectrum/session/identity.h src/spectrum/session/state.h src/spectrum/session/poll.h src/spectrum/session/ping.h src/spectrum/session/timing.h src/spectrum/session/event.h src/spectrum/transport/link.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) -DNETCHESSZX_SPECTRANEXT $(SESSION_POLL_TEST_SRC) -o $@

$(SESSION_POLL_SPECTRANEXT_60_TEST): $(SESSION_POLL_TEST_SRC) src/spectrum/config/session.h src/spectrum/session/identity.h src/spectrum/session/state.h src/spectrum/session/poll.h src/spectrum/session/ping.h src/spectrum/session/timing.h src/spectrum/session/event.h src/spectrum/transport/link.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) -DNETCHESSZX_SPECTRANEXT \
		-DNETCHESSZX_SESSION_FRAME_HZ=60 $(SESSION_POLL_TEST_SRC) -o $@

$(SESSION_DIRECT_TEST): $(SESSION_DIRECT_TEST_SRC) src/spectrum/config/session.h src/spectrum/session/identity.h src/spectrum/session/state.h src/spectrum/session/direct.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) $(SESSION_DIRECT_TEST_SRC) -o $@

$(SESSION_EVENT_TEST): $(SESSION_EVENT_TEST_SRC) src/spectrum/config/session.h src/spectrum/session/identity.h src/spectrum/session/state.h src/spectrum/session/event.h src/spectrum/session/mqtt.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) $(SESSION_EVENT_TEST_SRC) -o $@

$(SESSION_MQTT_TEST): $(SESSION_MQTT_TEST_SRC) src/spectrum/config/session.h src/spectrum/session/identity.h src/spectrum/session/state.h src/spectrum/session/mqtt.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) $(SESSION_MQTT_TEST_SRC) -o $@

$(SESSION_SPECTRUM_PAIR_TEST): $(SESSION_SPECTRUM_PAIR_TEST_SRC) src/spectrum/config/session.h src/spectrum/session/identity.h src/spectrum/session/state.h src/spectrum/session/direct.h src/spectrum/session/mqtt.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) $(SESSION_SPECTRUM_PAIR_TEST_SRC) -o $@

$(SESSION_OUTGOING_TEST): $(SESSION_OUTGOING_TEST_SRC) src/spectrum/config/session.h src/spectrum/session/identity.h src/spectrum/session/state.h src/spectrum/session/outgoing.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) $(SESSION_OUTGOING_TEST_SRC) -o $@

$(STATUS_OVERLAY_TEST): $(STATUS_OVERLAY_TEST_SRC) src/spectrum/overlay/status_ovl.c src/spectrum/overlay/overlay_context.h src/spectrum/render_status.h src/spectrum/session/event.h src/spectrum/config/session.h src/spectrum/session/identity.h src/spectrum/session/state.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) -DNETCHESSZX_HOST_TEST -D__z88dk_fastcall= \
		$(STATUS_OVERLAY_TEST_SRC) -o $@

$(STATUS_OVERLAY_SPECTRANEXT_TEST): $(STATUS_OVERLAY_TEST_SRC) src/spectrum/overlay/status_ovl.c src/spectrum/overlay/overlay_context.h src/spectrum/render_status.h src/spectrum/session/event.h src/spectrum/config/session.h src/spectrum/session/identity.h src/spectrum/session/state.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) -DNETCHESSZX_HOST_TEST -DNETCHESSZX_SPECTRANEXT -D__z88dk_fastcall= 		$(STATUS_OVERLAY_TEST_SRC) -o $@

status-overlay-test: $(STATUS_OVERLAY_TEST)
	./$(STATUS_OVERLAY_TEST)

$(GUI_LOG_TEST): $(GUI_LOG_TEST_SRC) src/spectrum/overlay/gui_log_ovl.c src/spectrum/overlay/overlay_context.h $(UI_PRESENTATION_HEADERS) | $(BUILD_DIR)
	$(CC) $(CFLAGS) -DNETCHESSZX_HOST_TEST -D__z88dk_fastcall= \
		-D__z88dk_callee= -Wno-int-to-pointer-cast \
		$(GUI_LOG_TEST_SRC) -o $@

gui-log-test: $(GUI_LOG_TEST)
	./$(GUI_LOG_TEST)

$(TIME_60_TEST) $(GUI_TIMER_60_TEST) $(TIME_RUNTIME_60_TEST): CFLAGS += -DNETCHESSZX_SESSION_FRAME_HZ=60

$(TIME_RUNTIME_TEST) $(TIME_RUNTIME_60_TEST): tests/spectrum/test_time_runtime.c src/spectrum/app/time.c src/spectrum/app/net_runtime.c src/spectrum/app/time.h src/spectrum/app/time_view.h src/spectrum/platform/net_runtime.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) -DNETCHESSZX_HOST_TEST tests/spectrum/test_time_runtime.c src/spectrum/app/time.c src/spectrum/app/net_runtime.c -o $@

$(TIME_TEST) $(TIME_60_TEST) $(GUI_TIMER_TEST) $(GUI_TIMER_60_TEST): src/spectrum/app/time_view.h src/spectrum/platform/net_runtime.h src/spectrum/ui/gui.h

$(TIME_TEST) $(TIME_60_TEST): $(TIME_TEST_SRC) src/spectrum/app/time.h src/spectrum/session/timing.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) $(TIME_TEST_SRC) -o $@

$(SESSION_TRANSITIONS_TEST): $(SESSION_TRANSITIONS_TEST_SRC) $(SESSION_APP_DEPS) | $(BUILD_DIR)
	$(CC) $(CFLAGS) -O1 -DNETCHESSZX_HOST_TEST \
		-D__z88dk_fastcall= $(SESSION_TRANSITIONS_TEST_SRC) -o $@

.PHONY: session-transitions-test
session-transitions-test: $(SESSION_TRANSITIONS_TEST)
	./$(SESSION_TRANSITIONS_TEST)

time-test: $(TIME_TEST) $(TIME_60_TEST) $(TIME_RUNTIME_TEST) $(TIME_RUNTIME_60_TEST)
	./$(TIME_TEST)
	./$(TIME_60_TEST)
	./$(TIME_RUNTIME_TEST)
	./$(TIME_RUNTIME_60_TEST)

$(GUI_TIMER_TEST) $(GUI_TIMER_60_TEST): $(GUI_TIMER_TEST_SRC) src/spectrum/app/time.c src/spectrum/app/time.h src/spectrum/session/timing.h src/spectrum/ui/gui.c src/spectrum/ui/chess_move_view.inc src/spectrum/app/net_runtime.c src/spectrum/overlay/mqtt_connect_ovl.c $(UI_PRESENTATION_HEADERS) | $(BUILD_DIR)
	$(CC) $(CFLAGS) -DNETCHESSZX_HOST_TEST -D__z88dk_fastcall= \
		-D__z88dk_callee= -Wno-int-to-pointer-cast \
		$(HOST_INCLUDED_C_CFLAGS) $(HOST_GC_CFLAGS) $(GUI_TIMER_TEST_SRC) \
		$(HOST_GC_LDFLAGS) -o $@

SPACE_RECT_SRC := src/common/space/rect.c
SPACE_HEADERS := $(wildcard src/common/space/*.h)

$(BUILD_DIR)/netchesszx_space_rect_test.exe: tests/common/test_space_rect.c $(SPACE_RECT_SRC) $(SPACE_HEADERS) | $(BUILD_DIR)
	$(CC) $(CFLAGS) $< $(SPACE_RECT_SRC) -o $@

$(BUILD_DIR)/netchesszx_cell_cursor_test.exe: tests/spectrum/test_cell_cursor.c src/spectrum/ui/cell_cursor.c src/spectrum/ui/cell_cursor.h src/spectrum/ui/space_navigation.h $(SPACE_HEADERS) | $(BUILD_DIR)
	$(CC) $(CFLAGS) $< src/spectrum/ui/cell_cursor.c -o $@

.PHONY: space-test
space-test: $(BUILD_DIR)/netchesszx_space_rect_test.exe $(BUILD_DIR)/netchesszx_cell_cursor_test.exe
	./$(BUILD_DIR)/netchesszx_space_rect_test.exe
	./$(BUILD_DIR)/netchesszx_cell_cursor_test.exe

test: space-test

$(BUILD_DIR)/netchesszx_ux_interaction_test.exe: tests/spectrum/test_ux_interaction.c $(SPECTRUM_INTERACTION_SRC) src/spectrum/ui/interaction.h src/spectrum/ui/cell_cursor.h src/spectrum/ui/space_navigation.h src/spectrum/app/ux_ports.h $(SPACE_RECT_SRC) $(SPACE_HEADERS) | $(BUILD_DIR)
	$(CC) $(CFLAGS) -DNETCHESSZX_HOST_TEST $< $(SPECTRUM_INTERACTION_SRC) $(SPACE_RECT_SRC) -o $@

$(BUILD_DIR)/netchesszx_ux_editor_test.exe: tests/spectrum/test_ux_editor.c src/spectrum/overlay/input_edit_ovl.c tests/spectrum/editor_fixture.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) -D__z88dk_fastcall= -Wno-int-to-pointer-cast $(HOST_INCLUDED_C_CFLAGS) $(HOST_GC_CFLAGS) $< $(HOST_GC_LDFLAGS) -o $@

ux-interaction-test: $(BUILD_DIR)/netchesszx_ux_interaction_test.exe $(BUILD_DIR)/netchesszx_ux_editor_test.exe
	./$(BUILD_DIR)/netchesszx_ux_interaction_test.exe
	./$(BUILD_DIR)/netchesszx_ux_editor_test.exe

test: ux-interaction-test

$(BUILD_DIR)/netchesszx_ux_setup_test.exe: tests/spectrum/test_ux_setup.c tests/spectrum/setup_fixture.h src/spectrum/ui/setup.c $(SPECTRUM_HEADERS) | $(BUILD_DIR)
	$(CC) $(CFLAGS) -DNETCHESSZX_HOST_TEST -DNETCHESSZX_HOST_SESSION_TEST -D__z88dk_fastcall= -include tests/session/host_overlay_context.h $< src/spectrum/ui/setup.c -o $@

ux-setup-test: $(BUILD_DIR)/netchesszx_ux_setup_test.exe
	./$(BUILD_DIR)/netchesszx_ux_setup_test.exe

test: ux-setup-test

gui-timer-test: $(GUI_TIMER_TEST) $(GUI_TIMER_60_TEST)
	./$(GUI_TIMER_TEST)
	./$(GUI_TIMER_60_TEST)

$(FILEUI_POLICY_TEST): $(FILEUI_POLICY_TEST_SRC) src/spectrum/overlay/fileui_ovl.c src/spectrum/ui/layout.h $(UI_LAYOUT_INPUTS) | $(BUILD_DIR)
	$(CC) $(CFLAGS) -D__z88dk_fastcall= -Wno-int-to-pointer-cast \
		-Wno-pointer-to-int-cast \
		$(HOST_INCLUDED_C_CFLAGS) $(HOST_GC_CFLAGS) $(FILEUI_POLICY_TEST_SRC) \
		$(HOST_GC_LDFLAGS) -o $@

fileui-policy-test: $(FILEUI_POLICY_TEST)
	./$(FILEUI_POLICY_TEST)

$(SPECTRANEXT_LINK_TEST): $(SPECTRANEXT_LINK_TEST_SRC) tests/spectrum/spectranext_api_fixture.h src/spectrum/transport/net.c src/spectrum/overlay/direct_ovl.c src/spectrum/overlay/match_picker.inc src/spectrum/overlay/mqtt_connect_ovl.c src/spectrum/overlay/mqtt_tx_ovl.c src/spectrum/overlay/time_ovl.c | $(BUILD_DIR)
	$(CC) $(CFLAGS) -Wno-int-to-pointer-cast -Wno-pointer-to-int-cast \
		$(HOST_INCLUDED_C_CFLAGS) $(HOST_GC_CFLAGS) $(SPECTRANEXT_LINK_TEST_SRC) \
		$(HOST_GC_LDFLAGS) -o $@

spectranext-network-test: $(SPECTRANEXT_LINK_TEST) $(STATUS_OVERLAY_SPECTRANEXT_TEST) tests/tools/test_spectranext_build.py
	./$(SPECTRANEXT_LINK_TEST)
	./$(STATUS_OVERLAY_SPECTRANEXT_TEST)
	"$(PYTHON)" tests/tools/test_spectranext_build.py
	"$(PYTHON)" tests/tools/test_match_picker_render.py
	"$(PYTHON)" tests/tools/test_direct_close_wait.py

spectranext-conformance-test: spectranext-network-test moves-header-test $(SESSION_PING_SPECTRANEXT_TEST) $(SESSION_POLL_SPECTRANEXT_TEST) $(SESSION_POLL_SPECTRANEXT_60_TEST) $(SESSION_DIRECT_PARITY_SPECTRANEXT_TEST) $(SESSION_DIRECT_PARITY_SPECTRANEXT_60_TEST) tests/tools/test_spcx_direct_conformance.py
	./$(SESSION_PING_SPECTRANEXT_TEST)
	./$(SESSION_POLL_SPECTRANEXT_TEST)
	./$(SESSION_POLL_SPECTRANEXT_60_TEST)
	./$(SESSION_DIRECT_PARITY_SPECTRANEXT_TEST)
	./$(SESSION_DIRECT_PARITY_SPECTRANEXT_60_TEST)
	"$(PYTHON)" -m unittest tests.tools.test_spcx_direct_conformance

.PHONY: moves-header-test
moves-header-test: tests/spectrum/test_moves_header_z80.py tests/spectrum/test_panel_addresses_z80.py
	"$(PYTHON)" tests/spectrum/test_moves_header_z80.py
	"$(PYTHON)" tests/spectrum/test_panel_addresses_z80.py

test: moves-header-test

spectranext-clock-test: $(SPECTRANEXT_LINK_TEST)
	./$(SPECTRANEXT_LINK_TEST)

ux-boundaries-check:
	"$(PYTHON)" tools/check_ux_boundaries.py
	"$(PYTHON)" tests/tools/test_ux_boundaries.py
	"$(PYTHON)" tools/check_ux_asm_boundaries.py
	"$(PYTHON)" tests/tools/test_ux_asm_boundaries.py

module-guards: layering-check overlay-cap-check overlay-entry-abi-check transport-contract-check mqtt-client-id-check pc-direct-policy-check spectrum-direct-policy-check session-boundaries-check ux-boundaries-check

layering-check: tools/check_layering.py docs/overlay_state_allowlist.json
	"$(PYTHON)" tools/check_layering.py --root . --overlay-state-allowlist docs/overlay_state_allowlist.json

layering-report: tools/check_layering.py docs/overlay_state_allowlist.json
	"$(PYTHON)" tools/check_layering.py --root . --overlay-state-allowlist docs/overlay_state_allowlist.json --report

overlay-cap-check: tools/check_overlay_caps.py docs/overlay_capabilities.json tools/gen_overlay_defs.py tests/tools/test_overlay_caps.py
	"$(PYTHON)" tools/check_overlay_caps.py --root . --policy docs/overlay_capabilities.json
	"$(PYTHON)" tests/tools/test_overlay_caps.py

overlay-cap-report: tools/check_overlay_caps.py docs/overlay_capabilities.json tools/gen_overlay_defs.py
	"$(PYTHON)" tools/check_overlay_caps.py --root . --policy docs/overlay_capabilities.json --report

overlay-entry-abi-check: tools/check_overlay_entry_abi.py
	"$(PYTHON)" tools/check_overlay_entry_abi.py --root .

transport-contract-check: tools/check_transport_contract.py src/spectrum/transport/link.h src/spectrum/transport/net.c
	"$(PYTHON)" tools/check_transport_contract.py --root .

mqtt-client-id-check: tools/check_mqtt_client_id.py src/pc/client/main_window.cpp src/spectrum/config/session.h src/spectrum/session/identity.h src/spectrum/session/state.h asm/overlay/mqtt_connect/entry_mqtt_connect.asm
	"$(PYTHON)" tools/check_mqtt_client_id.py --root .

pc-direct-policy-check: tools/check_pc_direct_policy.py
	"$(PYTHON)" tools/check_pc_direct_policy.py --root .

pc-policy-guard: pc-direct-policy-check

spectrum-direct-policy-check: tools/check_spectrum_direct_policy.py
	"$(PYTHON)" tools/check_spectrum_direct_policy.py --root .

session-boundaries-check: tools/check_session_boundaries.py tests/session/mqtt_session_transcripts.h tests/session/mqtt_session_transcripts.c tests/session/test_mqtt_session_parity.c tests/session/direct_parity.h tests/session/test_direct_session_parity.c src/spectrum/session/mqtt_wire.c src/spectrum/session/mqtt_connect_actions_ovl.c src/spectrum/session/mqtt_tx_actions_ovl.c src/common/session/session.c src/common/session/session.h src/pc/client/desktop_session_adapter.cpp
	"$(PYTHON)" tools/check_session_boundaries.py --self-test
	"$(PYTHON)" tools/check_session_boundaries.py --root .

check: module-guards | $(BUILD_DIR) $(RELEASE_DIR)
	@fail=0; \
	for t in $(ZCC) $(Z80ASM) z88dk-appmake grep sed head wc dd "$(PYTHON)"; do \
		command -v "$$t" >/dev/null 2>&1 || { echo "[ERR] Missing tool: $$t"; fail=1; }; \
	done; \
	for f in $(SPECTRUM_SRC) $(SPXN_RESIDENT_C) $(SPXN_RESIDENT_ASM) $(SPXN_CLOCK_C) $(SPXN_CLOCK_HEADERS) $(UART_ASM) $(SHRINK_ASM) $(FRAME_CLOCK_ASM) $(EDIT_FIELD_ASM) $(SAN_ASM) $(SCREEN_ASM) $(EDITOR_STATE_ASM) $(RESIDENT_EXTRA_ASM) asm/spectrum/text.asm $(OVERLAY_LOADER_ASM) $(PIECE_ASM) tools/gen_overlay_defs.py; do \
		test -f "$$f" || { echo "[ERR] Missing source: $$f"; fail=1; }; \
	done; \
	exit $$fail

.PHONY: overlay-header-check
overlay-header-check:
	$(CC) $(CFLAGS) -DNETCHESSZX_HOST_TEST \
		-D__z88dk_fastcall= -D__z88dk_callee= -Wno-pointer-to-int-cast \
		-Wno-int-to-pointer-cast -fsyntax-only src/spectrum/overlay/direct_ovl.c \
		src/spectrum/overlay/mqtt_connect_ovl.c src/spectrum/overlay/mqtt_tx_ovl.c
	$(CC) $(CFLAGS) -DNETCHESSZX_HOST_TEST -DNETCHESSZX_NEXT -DNETCHESSZX_NEXT_BANKING \
		-D__z88dk_fastcall= -D__z88dk_callee= -Wno-pointer-to-int-cast \
		-Wno-int-to-pointer-cast -fsyntax-only src/spectrum/overlay/direct_ovl.c \
		src/spectrum/overlay/mqtt_connect_ovl.c src/spectrum/overlay/mqtt_tx_ovl.c
	$(CC) $(CFLAGS) -DNETCHESSZX_HOST_TEST -DNETCHESSZX_SPECTRANEXT \
		-D__z88dk_fastcall= -D__z88dk_callee= -Wno-pointer-to-int-cast \
		-fsyntax-only src/spectrum/overlay/overlay.c src/spectrum/saveload/saveload.c
	$(CC) $(CFLAGS) -DNETCHESSZX_HOST_TEST -DNETCHESSZX_SPECTRANEXT \
		-D__z88dk_fastcall= -D__z88dk_callee= -Wno-pointer-to-int-cast \
		-Wno-int-to-pointer-cast -include tests/spectrum/spectranext_api_fixture.h \
		-fsyntax-only src/spectrum/overlay/direct_ovl.c src/spectrum/overlay/mqtt_connect_ovl.c \
		src/spectrum/overlay/mqtt_tx_ovl.c src/spectrum/overlay/time_ovl.c

test: overlay-header-check tests/tools/test_check_layering.py tests/tools/test_classic_boot.py tests/tools/test_frame_clock_im2.py tests/tools/test_frame_time_catchup.py tests/tools/test_session_deadline_z80.py tests/tools/test_editor_append_hot.py tests/tools/test_direct_queue_pop.py tests/tools/test_recovery.py tests/tools/test_recovery_spectranext.py tests/tools/xfs_model.py $(TIME_60_TEST) $(GUI_TIMER_60_TEST) $(SESSION_TRANSITIONS_TEST) $(SESSION_MQTT_PARITY_NEXT_TEST) $(SESSION_MQTT_PARITY_NEXT_60_TEST) $(TIME_RUNTIME_TEST) $(TIME_RUNTIME_60_TEST)
test: $(UART_PLATFORM_NEXT_TEST) $(MQTT_STREAM_NEXT_TEST) $(RULES_TEST) $(MOVE_COORDS_TEST) $(SAVEGAME_WIRE_TEST) $(RECOVERY_CAPTURE_TEST) $(JOURNAL_TEST) $(SAVELOAD_ESXDOS_TEST) $(BOARD_TEST) $(RULES_COMPACT_PERFT_TEST) $(MQTT_TEST) $(MQTT_STREAM_TEST) $(GAME_PROTOCOL_TEST) $(MQTT_SESSION_PROTOCOL_TEST) $(DIRECT_SESSION_PROTOCOL_TEST) $(SESSION_CORE_TEST) $(SESSION_MQTT_PARITY_TEST) $(SESSION_MQTT_PARITY_60_TEST) $(SESSION_DIRECT_CORE_TEST) $(SESSION_DIRECT_PARITY_TEST) $(SESSION_DIRECT_PARITY_NEXT_TEST) $(SESSION_DIRECT_PARITY_NEXT_60_TEST) $(SESSION_SPECTRUM_PAIR_TEST) $(KEEPALIVE_PROTOCOL_TEST) $(ESP_AT_TEST) $(ESP_AT_NEXT_TEST) $(UART_PLATFORM_TEST) $(DIRECT_IPD_TEST) $(SESSION_CONFIG_TEST) $(APP_CONFIG_FORMAT_TEST) $(CONFIG_OVERLAY_TEST) $(SESSION_PING_TEST) $(SESSION_PING_NEXT_TEST) $(SESSION_POLL_TEST) $(SESSION_POLL_60_TEST) $(SESSION_DIRECT_TEST) $(SESSION_EVENT_TEST) $(SESSION_MQTT_TEST) $(SESSION_OUTGOING_TEST) $(STATUS_OVERLAY_TEST) $(GUI_LOG_TEST) $(TIME_TEST) $(GUI_TIMER_TEST) $(FILEUI_POLICY_TEST) tests/tools/test_gen_assets_about.py tests/tools/test_next_flip_sprite_slots.py tests/tools/test_next_graphics_bank.py tests/tools/test_next_overlay_pages.py tests/tools/test_next_board_theme_rgb333.py tests/tools/test_tap_image.py tests/tools/test_build_overlays.py tests/tools/test_spectrum_asm_vectors.py tests/tools/test_journal_hook.py tests/tools/test_journal_link.py tests/tools/test_stj_read.py tests/tools/test_setup_flow.py tests/tools/test_setup_port.py tests/spectrum/rules_asm_vector.asm asm/overlay/rules/rules_stub.asm tests/spectrum/proto_copy_token_vector.asm tests/spectrum/frame_arg_push_vector.asm tests/spectrum/timer_tick_vector.asm tests/spectrum/mqtt_connect_vector.asm tests/spectrum/setup_visible_vector.asm tests/spectrum/edit_field_vector.asm tests/spectrum/edit_buf_vector.asm tests/spectrum/gui_log_notify_vector.asm tests/spectrum/gui_log_chat_vector.asm tests/spectrum/san_vector.asm tests/spectrum/streq_vector.asm
	"$(PYTHON)" -m unittest discover -s tests/tools -p "test_gen_assets_about.py"
	"$(PYTHON)" -m unittest tests.tools.test_direct_burst_probe
	"$(PYTHON)" tests/tools/test_check_layering.py
	"$(PYTHON)" tests/tools/test_tap_image.py
	"$(PYTHON)" tests/tools/test_classic_boot.py
	"$(PYTHON)" tests/tools/test_graphics_layout.py
	"$(PYTHON)" tests/tools/test_build_overlays.py
	"$(PYTHON)" tests/tools/test_next_flip_sprite_slots.py
	"$(PYTHON)" tests/tools/test_next_graphics_bank.py
	"$(PYTHON)" tests/tools/test_next_overlay_pages.py
	"$(PYTHON)" tests/tools/test_next_board_theme_rgb333.py
	"$(PYTHON)" tests/tools/test_spectrum_asm_vectors.py
	"$(PYTHON)" tests/tools/test_game_stats_z80.py
	"$(PYTHON)" tests/tools/test_game_stats_erase.py
	"$(PYTHON)" tests/tools/test_game_stats_render.py
	"$(PYTHON)" tests/tools/test_journal_hook.py
	"$(PYTHON)" tests/tools/test_journal_link.py
	"$(PYTHON)" tests/tools/test_recovery.py
	"$(PYTHON)" tests/tools/test_recovery_spectranext.py
	"$(PYTHON)" tests/tools/test_stj_read.py
	"$(PYTHON)" tests/tools/test_timer_roll_start.py
	"$(PYTHON)" tests/tools/test_frame_clock_im2.py
	"$(PYTHON)" tests/tools/test_frame_time_catchup.py
	"$(PYTHON)" tests/tools/test_session_deadline_z80.py
	"$(PYTHON)" tests/tools/test_editor_append_hot.py
	"$(PYTHON)" tests/tools/test_direct_queue_pop.py
	"$(PYTHON)" tests/tools/test_classic_overlay_dispatch.py
	"$(PYTHON)" tests/tools/test_spectranext_paging.py
	"$(PYTHON)" -c "import runpy; [f() for p in ('tests/tools/test_setup_flow.py','tests/tools/test_setup_port.py') for n,f in sorted(runpy.run_path(p).items()) if n.startswith('test_')]"
	./$(RULES_TEST)
	./$(MOVE_COORDS_TEST)
	./$(SAVEGAME_WIRE_TEST)
	./$(RECOVERY_CAPTURE_TEST)
	./$(JOURNAL_TEST)
	./$(SAVELOAD_ESXDOS_TEST)
	./$(BOARD_TEST)
	./$(RULES_COMPACT_PERFT_TEST)
	./$(MQTT_TEST)
	./$(MQTT_STREAM_TEST)
	./$(ESP_AT_TEST)
	./$(ESP_AT_NEXT_TEST)
	./$(UART_PLATFORM_TEST)
	./$(UART_PLATFORM_NEXT_TEST)
	./$(MQTT_STREAM_NEXT_TEST)
	./$(DIRECT_IPD_TEST)
	./$(GAME_PROTOCOL_TEST)
	./$(MQTT_SESSION_PROTOCOL_TEST)
	./$(DIRECT_SESSION_PROTOCOL_TEST)
	./$(SESSION_CORE_TEST)
	./$(SESSION_MQTT_PARITY_TEST)
	./$(SESSION_MQTT_PARITY_60_TEST)
	./$(SESSION_MQTT_PARITY_NEXT_TEST)
	./$(SESSION_MQTT_PARITY_NEXT_60_TEST)
	./$(SESSION_DIRECT_CORE_TEST)
	./$(SESSION_DIRECT_PARITY_TEST)
	./$(SESSION_DIRECT_PARITY_NEXT_TEST)
	./$(SESSION_DIRECT_PARITY_NEXT_60_TEST)
	./$(SESSION_SPECTRUM_PAIR_TEST)
	./$(KEEPALIVE_PROTOCOL_TEST)
	./$(SESSION_CONFIG_TEST)
	./$(APP_CONFIG_FORMAT_TEST)
	./$(CONFIG_OVERLAY_TEST)
	./$(SESSION_PING_TEST)
	./$(SESSION_PING_NEXT_TEST)
	./$(SESSION_POLL_TEST)
	./$(MQTT_CONNECT_ACTIONS_TEST)
	./$(SESSION_POLL_60_TEST)
	./$(SESSION_DIRECT_TEST)
	./$(SESSION_EVENT_TEST)
	./$(SESSION_MQTT_TEST)
	./$(SESSION_OUTGOING_TEST)
	./$(STATUS_OVERLAY_TEST)
	./$(GUI_LOG_TEST)
	./$(TIME_TEST)
	./$(SESSION_TRANSITIONS_TEST)
	./$(GUI_TIMER_TEST)
	./$(TIME_60_TEST)
	./$(GUI_TIMER_60_TEST)
	./$(TIME_RUNTIME_TEST)
	./$(TIME_RUNTIME_60_TEST)
	./$(FILEUI_POLICY_TEST)

rules-oracle: $(RULES_COMPACT_PERFT_TEST)
	"$(PYTHON)" tests/spectrum/rules_compact_pychess_oracle.py $(RULES_ORACLE_ARGS)

spectrum-rules-asm-test: $(RULES_COMPACT_PERFT_TEST) tests/tools/test_spectrum_asm_vectors.py tests/spectrum/rules_asm_vector.asm asm/overlay/rules/rules_stub.asm
	"$(PYTHON)" -c "import runpy; runpy.run_path('tests/tools/test_spectrum_asm_vectors.py')['run_rules_asm_vector']()"

rules-deep: $(RULES_COMPACT_PERFT_TEST)
	NETCHESSZX_DEEP_PERFT=1 ./$(RULES_COMPACT_PERFT_TEST)

session-spectrum-pair-test: $(SESSION_SPECTRUM_PAIR_TEST)
	./$(SESSION_SPECTRUM_PAIR_TEST)

tap: $(ZX_TAP)
tap: $(ZX_OVL)
tap: $(ZX_DAT)
tap: move-listings

# zcc drops .c.asm listings next to the sources; sweep them into
# $(BUILD_DIR)/listings so src/ stays clean (shrink sessions read them there).
move-listings: $(ZX_TAP) $(ZX_OVL)
	@mkdir -p $(BUILD_DIR)/listings
	@find src -name '*.c.asm' -exec sh -c 'mkdir -p "$(BUILD_DIR)/listings/$$(dirname "$$1")" && mv -f "$$1" "$(BUILD_DIR)/listings/$$1"' _ {} \;

.PHONY: move-listings

tap-divmmc:
	$(MAKE) NET_BACKEND=esp_at FS_BACKEND=esxdos UART_BACKEND=divmmc tap

tap-spectranext:
	$(MAKE) NET_BACKEND=spectranext FS_BACKEND=xfs UART_BACKEND=none \
		ZX_EXTRA_CFLAGS='$(ZX_EXTRA_CFLAGS)' \
		ATLAS_SEED_PROFILE=spectranext ATLAS_EXTRA='TIME RECOVERY' \
		JOURNAL_HOOK=1 STJ_SAVELOAD=1 \
		OVERLAY_BLOCK_SIZE=4096 OVERLAY_SIZE_LIMIT=4096 \
		BUILD_DIR=$(BUILD_DIR)/spectranext RELEASE_DIR=$(RELEASE_DIR)/Spectranext \
		LOWMEM_LAYOUT=spectranext tap
	"$(PYTHON)" tests/tools/test_board_action_z80.py $(BUILD_DIR)/spectranext --spectranext

spectranext-size-report: tap-spectranext tools/gen_size_report.py
	"$(PYTHON)" tools/gen_size_report.py --map $(BUILD_DIR)/spectranext/$(ZX_NAME).map --code-bin $(BUILD_DIR)/spectranext/$(ZX_NAME)_CODE.bin --tap $(RELEASE_DIR)/Spectranext/$(ZX_NAME).tap --ovl $(RELEASE_DIR)/Spectranext/$(ZX_NAME).OVL --dat $(RELEASE_DIR)/Spectranext/$(ZX_NAME).DAT --overlay-sizes $(BUILD_DIR)/spectranext/overlay_sizes.json --output $(BUILD_DIR)/spectranext/size_report.json

spectranext-port-build: spectranext-network-test spectranext-config-test spectranext-storage-test spectranext-clock-test spectranext-size-report
	@set -eu; \
		out="$(BUILD_DIR)/spectranext-resource"; \
		stage="$$out.stage"; \
		previous="$$out.previous"; \
		rm -rf "$$stage"; \
		"$(PYTHON)" $(abspath $(SPXN_DIR)/../tools/dev.py) installer \
			packaging/spectranext/installer.json "$$stage" \
			--preview build/installer-preview.png; \
		rm -rf "$$previous"; \
		had_previous=0; \
		if [ -d "$$out" ]; then mv "$$out" "$$previous"; had_previous=1; fi; \
		if mv "$$stage" "$$out"; then \
			rm -rf "$$previous"; \
		else \
			if [ "$$had_previous" = 1 ]; then mv "$$previous" "$$out"; fi; \
			exit 1; \
		fi

# Direct HTTP(S) launch folder (build/spectranext-direct); builds the Spectranext TAP, publishes nothing.
spectranext-direct: tap-spectranext
	@"$(PYTHON)" tools/build_spectranext_direct.py "$(SPXN_DIR)"
	@"$(PYTHON)" tests/tools/test_spectranext_direct.py

# GitHub Pages site (build/spectranext-pages): direct launch at the root with
# the landing page, installer under install/. Publishes nothing.
spectranext-pages: spectranext-port-build spectranext-direct
	@"$(PYTHON)" tools/build_spectranext_pages.py
	@"$(PYTHON)" tests/tools/test_spectranext_pages.py

next-size-report: tools/gen_size_report.py
	$(MAKE) NET_BACKEND=esp_at FS_BACKEND=esxdos UART_BACKEND=next ZX_TARGET_CFLAGS='-DNETCHESSZX_NEXT' ATLAS_SEED_PROFILE=next-tap ATLAS_EXTRA=RECOVERY BUILD_DIR=$(BUILD_DIR)/next RELEASE_DIR=$(BUILD_DIR)/next/stage tap
	"$(PYTHON)" tools/gen_size_report.py --map $(BUILD_DIR)/next/$(ZX_NAME).map --code-bin $(BUILD_DIR)/next/$(ZX_NAME)_CODE.bin --tap $(BUILD_DIR)/next/stage/$(ZX_NAME).tap --ovl $(BUILD_DIR)/next/stage/$(ZX_NAME).OVL --dat $(BUILD_DIR)/next/stage/$(ZX_NAME).DAT --overlay-sizes $(BUILD_DIR)/next/overlay_sizes.json --output $(BUILD_DIR)/next/size_report.json

nex: $(ZX_NEX)

.PHONY: zxnext zxnext-mame
zxnext: nex tools/run_zxnext.py tools/zxnext_boot.lua
	ZXNEXT_MAME="$(ZXNEXT_MAME)" ZXNEXT_ROMPATH="$(ZXNEXT_ROMPATH)" \
		$(PYTHON) tools/run_zxnext.py "$(ZX_NEX)" $(ZXNEXT_EXTRA)

zxnext-mame:
	@test -f "$(ZXNEXT_MAME_SOURCE)/makefile" || { echo 'Set ZXNEXT_MAME_SOURCE to the Holub MAME source tree (see docs/zxnext-emulator.md).'; exit 1; }
	$(MAKE) -C "$(ZXNEXT_MAME_SOURCE)" REGENIE=1 EMULATOR=1 TOOLS=0 \
		SOURCES=sinclair/next/specnext.cpp SUBTARGET=mame_zxnext NOWERROR=1 USE_QTDEBUG=0
	@mkdir -p "$(dir $(ZXNEXT_MAME_LOCAL))"
	install -m 755 "$(ZXNEXT_MAME_SOURCE)/mame_zxnext" "$(ZXNEXT_MAME_LOCAL)"


$(NEXT_SPRITE_BIN) $(NEXT_SPRITE_PALETTE_ASM) $(NEXT_SPRITE_PAL_BIN) $(NEXT_SPRITE_META): tools/build_next_piece_sprites.py assets/lichess/selected_next_sets.json assets/lichess/selected_next_boards.json $(NEXT_SPRITE_SOURCE_ASSETS)
	"$(PYTHON)" tools/build_next_piece_sprites.py

$(NEXT_NEX_CONFIG_STAMP): FORCE tools/write_build_config.py Makefile
	@"$(PYTHON)" tools/write_build_config.py --out $@ \
		--value "PORT=$(PORT)" \
		--value "MQTT_HOST=$(MQTT_HOST)" \
		--value "MQTT_PORT=$(MQTT_PORT)" \
		--value "MQTT_CODE=$(MQTT_CODE)" \
		--value "ZX_EXTRA_CFLAGS=$(ZX_EXTRA_CFLAGS)" \
		--value "ZCC=$(ZCC)" \
		--value "ZCC_ID=$(ZCC_ID)" \
		--value "Z80ASM=$(Z80ASM)" \
		--value "Z80ASM_ID=$(Z80ASM_ID)" \
		--value "NEXT_ZX0=$(NEXT_ZX0)" \
		--value "NEXT_ZX_ORG=$(NEXT_ZX_ORG)" \
		--value "NEXT_EXTENSION_FREE_MIN=$(NEXT_EXTENSION_FREE_MIN)" \
		--value "NEXT_MIN_SP_GAP=$(NEXT_MIN_SP_GAP)"

$(ZX_NEX): $(NEXT_NEX_CONFIG_STAMP) $(NEXT_NEX_INPUTS) tools/gen_next_nex.py tools/gen_next_graphics_defs.py tools/next_bundle_codec.py tests/tools/test_next_bundle_codec.py tests/tools/test_next_graphics_bank.py tests/tools/test_next_overlay_pages.py tests/tools/test_next_paging.py tests/tools/test_next_board_theme_rgb333.py tools/make_about_nxi.py $(ASM_DATA_TOOL) $(NEXT_GRAPHICS_BANK_ASM) $(NEXT_GRAPHICS_BANK_LAYOUT) $(NEXT_EXTENSION_INCLUDES) $(NEXT_SPRITE_BIN) $(NEXT_SPRITE_PAL_BIN) $(NEXT_ABOUT_NXI_SRC)
	$(MAKE) NET_BACKEND=esp_at FS_BACKEND=esxdos UART_BACKEND=next OVERLAY_LOADER_ASM=$(NEXT_OVERLAY_LOADER_ASM) RESIDENT_EXTRA_ASM=$(NEXT_RESIDENT_ASM) RESIDENT_INCLUDE_DEPS='$(RESIDENT_INCLUDE_DEPS) $(NEXT_GRAPHICS_BANK_LAYOUT) $(NEXT_EXTENSION_INCLUDES)' SCREEN_ASM=asm/next/screen.asm ZX_ORG=$(NEXT_ZX_ORG) OVERLAY_BLOCK_SIZE=8192 OVERLAY_SIZE_LIMIT=4096 ZX_TARGET_CFLAGS='-DNETCHESSZX_NEXT -DNETCHESSZX_NEXT_BANKING -Ca-DNETCHESSZX_NEXT -Ca-DNETCHESSZX_NEXT_BANKING -Ca-DNETCHESSZX_NEXT_RESIDENT' ATLAS_SEED_PROFILE=next ATLAS_EXTRA=RECOVERY JOURNAL_HOOK=1 STJ_SAVELOAD=1 BUILD_DIR=$(NEXT_NEX_BUILD_DIR) RELEASE_DIR=$(NEXT_NEX_STAGE_DIR) LOWMEM_LAYOUT=next tap
	"$(PYTHON)" tools/make_about_nxi.py $(NEXT_ABOUT_NXI_SRC) $(NEXT_UI_ASSET_ASM) $(NEXT_ABOUT_NXI)
	"$(PYTHON)" tests/tools/test_next_bundle_codec.py --zx0 "$(NEXT_ZX0)"
	@if [ "$(NEXT_STATIC_TESTS_DONE)" != "1" ]; then \
		"$(PYTHON)" tests/tools/test_next_graphics_bank.py && \
		"$(PYTHON)" tests/tools/test_next_overlay_pages.py && \
		"$(PYTHON)" tests/tools/test_next_board_theme_rgb333.py; \
	fi
	"$(PYTHON)" tools/gen_next_graphics_defs.py $(NEXT_NEX_BUILD_DIR)/$(ZX_NAME).map > $(NEXT_GRAPHICS_BANK_DEFS)
	rm -f $(NEXT_GRAPHICS_BANK_DEFS:.asm=.o) $(NEXT_GRAPHICS_BANK_OBJ)
	$(ZX_Z80ASM) -DNETCHESSZX_NEXT -DNETCHESSZX_NEXT_EXTENSION -I=$(NEXT_NEX_BUILD_DIR) -O=$(NEXT_NEX_BUILD_DIR) $(NEXT_GRAPHICS_BANK_ASM)
	$(ZX_Z80ASM) -b -r$(NEXT_GRAPHICS_BANK_ORG) -o=$(NEXT_GRAPHICS_BANK_BIN) $(NEXT_GRAPHICS_BANK_OBJ)
	@graphics_size=$$(wc -c < $(NEXT_GRAPHICS_BANK_BIN)); \
	graphics_max=$$(( $(NEXT_GRAPHICS_BANK_LIMIT) - $(NEXT_EXTENSION_FREE_MIN) )); \
	if [ "$$graphics_size" -gt "$$graphics_max" ]; then \
		printf "[ERR] Next extension bank too large: $$graphics_size bytes (max $$graphics_max; $(NEXT_EXTENSION_FREE_MIN) free required)\n"; \
		exit 1; \
	fi; \
	graphics_free=$$(( $(NEXT_GRAPHICS_BANK_LIMIT) - graphics_size )); \
	printf "[OK] Next extension bank: $$graphics_size/$(NEXT_GRAPHICS_BANK_LIMIT) bytes ($$graphics_free free)\n"
	"$(PYTHON)" tools/gen_next_nex.py --map $(NEXT_NEX_BUILD_DIR)/$(ZX_NAME).map --code-bin $(NEXT_NEX_BUILD_DIR)/$(ZX_NAME)_CODE.bin --ovl $(NEXT_NEX_STAGE_DIR)/$(ZX_NAME).OVL --overlay-offset $(NEXT_OVERLAY_OFFSET) --dat $(NEXT_NEX_STAGE_DIR)/$(ZX_NAME).DAT --out $(ZX_NEX) --org $(NEXT_ZX_ORG) --bundle-bank-base $(NEXT_BUNDLE_BANK_BASE) --raw-bank-base $(NEXT_RAW_BANK_BASE) --max-bundle-banks $(NEXT_MAX_BUNDLE_BANKS) --zx0 "$(NEXT_ZX0)" --dat-offset $(NEXT_BUNDLE_DAT_OFFSET) --sprite-patterns $(NEXT_SPRITE_BIN) --sprite-offset $(NEXT_SPRITE_OFFSET) --sprite-pal $(NEXT_SPRITE_PAL_BIN) --sprite-pal-offset $(NEXT_SPRITE_PAL_OFFSET) --about-nxi $(NEXT_ABOUT_NXI) --about-pal-offset $(NEXT_ABOUT_PAL_OFFSET) --about-pixels-offset $(NEXT_ABOUT_PIXELS_OFFSET) --graphics-bank $(NEXT_GRAPHICS_BANK_BIN) --graphics-bank-offset $(NEXT_GRAPHICS_BANK_OFFSET) --graphics-bank-org $(NEXT_GRAPHICS_BANK_ORG)

nex-size-report: nex tools/gen_size_report.py
	"$(PYTHON)" tools/gen_size_report.py --map $(NEXT_NEX_BUILD_DIR)/$(ZX_NAME).map --code-bin $(NEXT_NEX_BUILD_DIR)/$(ZX_NAME)_CODE.bin --tap $(NEXT_NEX_STAGE_DIR)/$(ZX_NAME).tap --ovl $(NEXT_NEX_STAGE_DIR)/$(ZX_NAME).OVL --dat $(NEXT_NEX_STAGE_DIR)/$(ZX_NAME).DAT --overlay-sizes $(NEXT_NEX_BUILD_DIR)/overlay_sizes.json --output $(NEXT_SIZE_REPORT) --org $(NEXT_ZX_ORG) --min-sp-gap $(NEXT_MIN_SP_GAP)

next: nex

tap-direct-overlay:
	$(MAKE) tap

sdcc-iy-contract-check: tools/check_sdcc_iy_contract.py | $(BUILD_DIR)
	"$(PYTHON)" tools/check_sdcc_iy_contract.py --zcc "$(ZCC)" --build-dir "$(BUILD_DIR)"

abi-next-manifest: nex tools/gen_abi_manifest.py tools/gen_overlay_defs.py $(ABI_HEADERS)
	"$(PYTHON)" tools/gen_abi_manifest.py $(NEXT_NEX_BUILD_DIR)/$(ZX_NAME).map --target next --output $(NEXT_ABI_MANIFEST)

abi-manifest: abi-next-manifest tap tools/gen_abi_manifest.py tools/gen_overlay_defs.py $(ABI_HEADERS) | $(BUILD_DIR)
	"$(PYTHON)" tools/gen_abi_manifest.py $(BUILD_DIR)/$(ZX_NAME).map --target classic --output $(ABI_MANIFEST)

abi-next-baseline: nex tools/gen_abi_manifest.py tools/gen_overlay_defs.py $(ABI_HEADERS)
	"$(PYTHON)" tools/gen_abi_manifest.py $(NEXT_NEX_BUILD_DIR)/$(ZX_NAME).map --target next --output $(NEXT_ABI_MANIFEST) --write-baseline $(NEXT_ABI_BASELINE)

abi-baseline: abi-next-baseline tap tools/gen_abi_manifest.py tools/gen_overlay_defs.py $(ABI_HEADERS) | $(BUILD_DIR)
	"$(PYTHON)" tools/gen_abi_manifest.py $(BUILD_DIR)/$(ZX_NAME).map --target classic --output $(ABI_MANIFEST) --write-baseline $(ABI_BASELINE)

abi-next-check: nex tools/gen_abi_manifest.py tools/gen_overlay_defs.py $(ABI_HEADERS)
	"$(PYTHON)" tools/gen_abi_manifest.py $(NEXT_NEX_BUILD_DIR)/$(ZX_NAME).map --target next --output $(NEXT_ABI_MANIFEST) --baseline $(NEXT_ABI_BASELINE) --fail-on-missing-baseline $(ABI_CHECK_FLAGS)

abi-check: abi-next-check tap tools/gen_abi_manifest.py tools/gen_overlay_defs.py $(ABI_HEADERS) | $(BUILD_DIR)
	"$(PYTHON)" tools/gen_abi_manifest.py $(BUILD_DIR)/$(ZX_NAME).map --target classic --output $(ABI_MANIFEST) --baseline $(ABI_BASELINE) --fail-on-missing-baseline $(ABI_CHECK_FLAGS)

size-report: tap tools/gen_size_report.py | $(BUILD_DIR)
	"$(PYTHON)" tools/gen_size_report.py --map $(BUILD_DIR)/$(ZX_NAME).map --code-bin $(BUILD_DIR)/$(ZX_NAME)_CODE.bin --tap $(ZX_TAP) --ovl $(ZX_OVL) --dat $(ZX_DAT) --overlay-sizes $(BUILD_DIR)/overlay_sizes.json --output $(SIZE_REPORT)

size-baseline: tap tools/gen_size_report.py | $(BUILD_DIR)
	"$(PYTHON)" tools/gen_size_report.py --map $(BUILD_DIR)/$(ZX_NAME).map --code-bin $(BUILD_DIR)/$(ZX_NAME)_CODE.bin --tap $(ZX_TAP) --ovl $(ZX_OVL) --dat $(ZX_DAT) --overlay-sizes $(BUILD_DIR)/overlay_sizes.json --output $(SIZE_REPORT) --write-baseline $(SIZE_BASELINE)

size-check: tap tools/gen_size_report.py | $(BUILD_DIR)
	"$(PYTHON)" tools/gen_size_report.py --map $(BUILD_DIR)/$(ZX_NAME).map --code-bin $(BUILD_DIR)/$(ZX_NAME)_CODE.bin --tap $(ZX_TAP) --ovl $(ZX_OVL) --dat $(ZX_DAT) --overlay-sizes $(BUILD_DIR)/overlay_sizes.json --output $(SIZE_REPORT) --baseline $(SIZE_BASELINE) --fail-on-missing-baseline $(SIZE_CHECK_FLAGS)

# One overlay against an existing Classic/Next/SpectraNext map. Does not
# relink TAP or pack the atlas. OVERLAY is the atlas name (SETUP, GUI_LOG, ...).
# Refresh the config stamp first; the builder refuses a stamp newer than the map.
OVERLAY ?=
overlay-size: $(BUILD_CONFIG_STAMP) $(UI_LAYOUT_ASM)
	"$(PYTHON)" tools/build_overlays.py --only "$(OVERLAY)" --size-check --baseline "$(SIZE_BASELINE)" $(SIZE_CHECK_FLAGS)

# Not named `release`: that is the $(RELEASE_DIR) output directory rule.
# The size baseline is measured at the default allocation budget, so growth
# against it is only reported here; caps, SP floors and ABI still fail.
release-check:
	@$(MAKE) MAX_ALLOCS_PER_NODE=200000 SIZE_CHECK_FLAGS= full-check

.PHONY: release-check

full-check: NEXT_STATIC_TESTS_DONE := 1
full-check: SIZE_CHECK_FLAGS := --fail-on-growth
full-check: module-guards test abi-check size-check nex-size-report
	"$(PYTHON)" tests/tools/test_board_action_z80.py $(BUILD_DIR)
	"$(PYTHON)" tests/tools/test_board_action_z80.py $(NEXT_NEX_BUILD_DIR) --next
	"$(PYTHON)" tests/tools/test_editor_append_hot.py --linked-only \
		--linked-build $(BUILD_DIR) --linked-build $(NEXT_NEX_BUILD_DIR)
	"$(PYTHON)" tests/tools/test_live_im1_iy.py $(BUILD_DIR) $(NEXT_NEX_BUILD_DIR)

literal-report: tools/gen_literal_report.py | $(BUILD_DIR)
	"$(PYTHON)" tools/gen_literal_report.py --root . --output $(LITERAL_REPORT)

client:
ifeq ($(CLIENT_BUILD),auto)
ifneq ($(CLIENT_HOST_IS_WINDOWS),)
	@$(MAKE) client-msvc
else
	@$(MAKE) client-cmake
endif
else
	@$(MAKE) client-$(CLIENT_BUILD)
endif

# Shared desktop dev loop. Windows preserves its external MSVC build tree;
# macOS/Linux use the common CMake tree under build/qt-client.
client-test:
ifneq ($(CLIENT_HOST_IS_WINDOWS),)
	@command -v "$(POWERSHELL)" >/dev/null 2>&1 || { echo "[ERR] Missing PowerShell 7: set POWERSHELL=pwsh or use CLIENT_BUILD=cmake"; exit 1; }
	$(POWERSHELL) -NoLogo -NoProfile -ExecutionPolicy Bypass -File client/build-dev.ps1
else
	@command -v "$(CMAKE)" >/dev/null 2>&1 || { echo "[ERR] Missing cmake: set CMAKE=/path/to/cmake"; exit 1; }
	@command -v "$(CTEST)" >/dev/null 2>&1 || { echo "[ERR] Missing ctest: set CTEST=/path/to/ctest"; exit 1; }
	$(CMAKE) -S client -B "$(CLIENT_CMAKE_BUILD_DIR)" -DCMAKE_BUILD_TYPE="$(CLIENT_CMAKE_CONFIG)" -DBUILD_TESTING=ON $(CLIENT_CMAKE_ARGS)
	$(CMAKE) --build "$(CLIENT_CMAKE_BUILD_DIR)" --config "$(CLIENT_CMAKE_CONFIG)" --parallel
	$(CTEST) --test-dir "$(CLIENT_CMAKE_BUILD_DIR)" -C "$(CLIENT_CMAKE_CONFIG)" --output-on-failure
endif

client-msvc:
	@command -v "$(POWERSHELL)" >/dev/null 2>&1 || { echo "[ERR] Missing PowerShell 7: set POWERSHELL=pwsh or use CLIENT_BUILD=cmake"; exit 1; }
	$(POWERSHELL) -NoLogo -NoProfile -ExecutionPolicy Bypass -File client/build-msvc.ps1 -QtDir "$(CLIENT_MSVC_QT_DIR)" -Config "$(CLIENT_MSVC_CONFIG)" -Generator "$(CLIENT_MSVC_GENERATOR)" -Architecture "$(CLIENT_MSVC_ARCH)" -CleanTimeoutSeconds $(CLIENT_MSVC_CLEAN_TIMEOUT)

client-cmake:
	@command -v "$(CMAKE)" >/dev/null 2>&1 || { echo "[ERR] Missing cmake: set CMAKE=/path/to/cmake"; exit 1; }
	$(CMAKE) -S client -B "$(CLIENT_CMAKE_BUILD_DIR)" -DCMAKE_BUILD_TYPE="$(CLIENT_CMAKE_CONFIG)" $(CLIENT_CMAKE_ARGS)
ifeq ($(HOST_UNAME),Darwin)
	$(CMAKE) -E rm -rf "$(CLIENT_CMAKE_BUILD_DIR)/shatranj-client.app"
endif
	$(CMAKE) --build "$(CLIENT_CMAKE_BUILD_DIR)" --config "$(CLIENT_CMAKE_CONFIG)" --parallel
ifeq ($(HOST_UNAME),Darwin)
	@command -v "$(MACDEPLOYQT)" >/dev/null 2>&1 || { echo "[ERR] Missing macdeployqt: set MACDEPLOYQT=/path/to/macdeployqt"; exit 1; }
	@command -v "$(CODESIGN)" >/dev/null 2>&1 || { echo "[ERR] Missing codesign: set CODESIGN=/path/to/codesign"; exit 1; }
	@command -v "$(DITTO)" >/dev/null 2>&1 || { echo "[ERR] Missing ditto: set DITTO=/path/to/ditto"; exit 1; }
	@command -v "$(QTPATHS)" >/dev/null 2>&1 || { echo "[ERR] Missing qtpaths: set QTPATHS=/path/to/qtpaths"; exit 1; }
	$(MACDEPLOYQT) "$(CLIENT_CMAKE_BUILD_DIR)/shatranj-client.app" -always-overwrite -no-codesign -no-plugins
	$(CMAKE) -E make_directory \
		"$(CLIENT_CMAKE_BUILD_DIR)/shatranj-client.app/Contents/PlugIns/platforms" \
		"$(CLIENT_CMAKE_BUILD_DIR)/shatranj-client.app/Contents/PlugIns/styles" \
		"$(CLIENT_CMAKE_BUILD_DIR)/shatranj-client.app/Contents/PlugIns/imageformats" \
		"$(CLIENT_CMAKE_BUILD_DIR)/shatranj-client.app/Contents/PlugIns/tls"
	$(CMAKE) -E copy_if_different "$$($(QTPATHS) --plugin-dir)/platforms/libqcocoa.dylib" "$(CLIENT_CMAKE_BUILD_DIR)/shatranj-client.app/Contents/PlugIns/platforms/libqcocoa.dylib"
	$(CMAKE) -E copy_if_different "$$($(QTPATHS) --plugin-dir)/styles/libqmacstyle.dylib" "$(CLIENT_CMAKE_BUILD_DIR)/shatranj-client.app/Contents/PlugIns/styles/libqmacstyle.dylib"
	$(CMAKE) -E copy_if_different "$$($(QTPATHS) --plugin-dir)/imageformats/libqjpeg.dylib" "$(CLIENT_CMAKE_BUILD_DIR)/shatranj-client.app/Contents/PlugIns/imageformats/libqjpeg.dylib"
	# HTTPS (Stockfish download) needs a Qt TLS backend; SecureTransport is native.
	$(CMAKE) -E copy_if_different "$$($(QTPATHS) --plugin-dir)/tls/libqsecuretransportbackend.dylib" "$(CLIENT_CMAKE_BUILD_DIR)/shatranj-client.app/Contents/PlugIns/tls/libqsecuretransportbackend.dylib"
	$(MACDEPLOYQT) "$(CLIENT_CMAKE_BUILD_DIR)/shatranj-client.app" -always-overwrite -no-codesign -no-plugins \
		-executable="$(CLIENT_CMAKE_BUILD_DIR)/shatranj-client.app/Contents/PlugIns/platforms/libqcocoa.dylib" \
		-executable="$(CLIENT_CMAKE_BUILD_DIR)/shatranj-client.app/Contents/PlugIns/styles/libqmacstyle.dylib" \
		-executable="$(CLIENT_CMAKE_BUILD_DIR)/shatranj-client.app/Contents/PlugIns/imageformats/libqjpeg.dylib" \
		-executable="$(CLIENT_CMAKE_BUILD_DIR)/shatranj-client.app/Contents/PlugIns/tls/libqsecuretransportbackend.dylib"
	$(CODESIGN) --force --deep --sign - "$(CLIENT_CMAKE_BUILD_DIR)/shatranj-client.app"
	$(CODESIGN) --verify --deep --strict "$(CLIENT_CMAKE_BUILD_DIR)/shatranj-client.app"
	$(CMAKE) -E make_directory "$(CLIENT_MAC_APPLICATIONS_DIR)"
	$(CMAKE) -E rm -rf "$(CLIENT_MAC_APPLICATIONS_DIR)/Shatranj.app"
	$(DITTO) "$(CLIENT_CMAKE_BUILD_DIR)/shatranj-client.app" "$(CLIENT_MAC_APPLICATIONS_DIR)/Shatranj.app"
endif


$(RELEASE_DIR):
	mkdir -p $(RELEASE_DIR)

$(PIECE_ASM): tools/build_piece_sets.py $(ASM_DATA_TOOL) $(PIECE_PNGS)
	"$(PYTHON)" tools/build_piece_sets.py

$(ABOUT_BOARD): tools/make_about_board.py $(ASM_DATA_TOOL) $(ABOUT_BOARD_SRC) assets/spectrum/ui_runtime_assets.asm
	"$(PYTHON)" tools/make_about_board.py $(ABOUT_BOARD_SRC) assets/spectrum/ui_runtime_assets.asm $(ABOUT_BOARD)

$(UI_LAYOUT_ASM): $(UI_LAYOUT_INPUTS) | $(BUILD_DIR)
	"$(PYTHON)" tools/gen_ui_layout.py $(UI_LAYOUT_HEADER) $@

$(BUILD_DAT): $(BUILD_CONFIG_STAMP) tools/gen_assets.py tools/next_bundle_codec.py $(ASM_DATA_TOOL) $(ASSET_ASM) $(PIECE_ASM) $(ABOUT_BOARD) $(SCREEN_ASM) $(OVERLAY_LOADER_ASM) $(DAT_PLATFORM_DEPS) VERSION | $(BUILD_DIR)
	"$(PYTHON)" tools/gen_assets.py $(ASSET_ASM) $(PIECE_ASM) $(SCREEN_ASM) $(OVERLAY_LOADER_ASM) $(ABOUT_BOARD) $(BUILD_DAT) --version $(APP_VERSION) --zx0 "$(ZX0)" $(DAT_PLATFORM_FLAG)

$(ZX_DAT): $(BUILD_DAT) | $(RELEASE_DIR)
	cp -f $(BUILD_DAT) $(ZX_DAT)

$(BUILD_CONFIG_STAMP): FORCE tools/write_build_config.py Makefile | $(BUILD_DIR)
	@"$(PYTHON)" tools/write_build_config.py --out $@ \
		--value "PORT=$(PORT)" \
		--value "MQTT_HOST=$(MQTT_HOST)" \
		--value "MQTT_PORT=$(MQTT_PORT)" \
		--value "MQTT_CODE=$(MQTT_CODE)" \
		--value "TIME_HOST=$(TIME_HOST)" \
		--value "UART_BACKEND=$(UART_BACKEND)" \
		--value "NET_BACKEND=$(NET_BACKEND)" \
		--value "FS_BACKEND=$(FS_BACKEND)" \
		--value "SPXN_DIR=$(SPXN_DIR_ABS)" \
		--value "SCREEN_ASM=$(SCREEN_ASM)" \
		--value "OVERLAY_LOADER_ASM=$(OVERLAY_LOADER_ASM)" \
		--value "OVERLAY_BLOCK_SIZE=$(OVERLAY_BLOCK_SIZE)" \
		--value "OVERLAY_SIZE_LIMIT=$(OVERLAY_SIZE_LIMIT)" \
		--value "RESIDENT_EXTRA_ASM=$(RESIDENT_EXTRA_ASM)" \
		--value "ZCC=$(ZCC)" \
		--value "ZCC_ID=$(ZCC_ID)" \
		--value "Z80ASM=$(Z80ASM)" \
		--value "Z80ASM_ID=$(Z80ASM_ID)" \
		--value "ZX0=$(ZX0)" \
		--value "ZX_CFLAGS=$(ZX_CFLAGS)" \
		--value "ZX_OVL_CFLAGS=$(ZX_OVL_CFLAGS)" \
		--value "MQTT_CONNECT_OVL_CFLAGS=$(MQTT_CONNECT_OVL_CFLAGS)" \
		--value "CONFIG_OVL_CFLAGS=$(CONFIG_OVL_CFLAGS)" \
		--value "SPXN_CLOCK_OVL_CFLAGS=$(SPXN_CLOCK_OVL_CFLAGS)" \
		--value "ATLAS_EXTRA=$(ATLAS_EXTRA)" \
		--value "JOURNAL_HOOK=$(JOURNAL_HOOK)" \
		--value "STJ_SAVELOAD=$(STJ_SAVELOAD)"

ATLAS_EXTRA_ARGS = $(addprefix --extra ,$(ATLAS_EXTRA))
ATLAS_BINDING_ARGS = $(foreach path,$(ATLAS_BINDING_PATHS),--binding-path "$(path)") \
	$(ATLAS_BINDING_EXCLUDES) \
	--binding-value "PORT=$(PORT)" \
	--binding-value "MQTT_HOST=$(MQTT_HOST)" \
	--binding-value "MQTT_PORT=$(MQTT_PORT)" \
	--binding-value "MQTT_CODE=$(MQTT_CODE)" \
	--binding-value "TIME_HOST=$(TIME_HOST)" \
	--binding-value "UART_BACKEND=$(UART_BACKEND)" \
	--binding-value "NET_BACKEND=$(NET_BACKEND)" \
	--binding-value "FS_BACKEND=$(FS_BACKEND)" \
	--binding-value "OVERLAY_BLOCK_SIZE=$(OVERLAY_BLOCK_SIZE)" \
	--binding-value "OVERLAY_SIZE_LIMIT=$(OVERLAY_SIZE_LIMIT)" \
	--binding-value "ZX_TARGET_CFLAGS=$(ZX_TARGET_CFLAGS)"

$(OVL_ATLAS_TABLE): tools/gen_overlay_atlas.py $(ATLAS_SEED_FILE) $(ATLAS_BINDING_DEPS) | $(BUILD_DIR)
	"$(PYTHON)" tools/gen_overlay_atlas.py --build-dir $(BUILD_DIR) --name $(ZX_NAME) --out $(BUILD_DIR)/$(ZX_NAME).OVL.bootstrap --asm-out $(OVL_ATLAS_TABLE) --bootstrap-asm --seed-json $(ATLAS_SEED_FILE) --seed-profile $(ATLAS_SEED_PROFILE) --block-size $(OVERLAY_BLOCK_SIZE) --size-limit $(OVERLAY_SIZE_LIMIT) $(addprefix --extra ,$(ATLAS_EXTRA)) $(ATLAS_BINDING_ARGS)

$(ZX_TAP): $(BUILD_CONFIG_STAMP) $(SPECTRUM_SRC) $(SPECTRUM_HEADERS) $(SPXN_RESIDENT_OBJS) $(UART_ASM) $(SHRINK_ASM) $(FRAME_CLOCK_ASM) $(CLASSIC_BOOT_ASM) $(EDIT_FIELD_ASM) $(SAN_ASM) $(SCREEN_ASM) $(SCREEN_INCLUDE_DEPS) $(UI_LAYOUT_ASM) $(EDITOR_STATE_ASM) $(RESIDENT_EXTRA_ASM) $(RESIDENT_INCLUDE_DEPS) asm/spectrum/text.asm $(OVERLAY_LOADER_ASM) tools/netchesszx_bool_copt tools/check_sdcc_iy_contract.py tools/check_tap_image.py tools/package_classic_boot.py tools/package_spectranext_tap.py $(SPXN_LOADING_SCREEN) $(BUILD_DAT) $(OVL_ATLAS_TABLE) | $(BUILD_DIR) $(RELEASE_DIR)
	rm -f $(BUILD_DIR)/$(ZX_NAME) $(BUILD_DIR)/$(ZX_NAME).tap $(BUILD_DIR)/$(ZX_NAME)_CODE.bin $(BUILD_DIR)/$(ZX_NAME).map
	rm -f $(BUILD_DIR)/NCHESSZX $(BUILD_DIR)/NCHESSZX.tap $(BUILD_DIR)/NCHESSZX_CODE.bin $(BUILD_DIR)/NCHESSZX.map
	rm -f $(RELEASE_DIR)/NCHESSZX.tap $(RELEASE_DIR)/NCHESSZX.OVL $(RELEASE_DIR)/NCHESSZX.DAT
	@{ cd $(BUILD_DIR) && $(ZCC) +zx $(ZX_CFLAGS) $(addprefix $(BUILD_DIR_UP),$(SPECTRUM_SRC)) $(SPXN_RESIDENT_LINK_OBJS) $(addprefix $(BUILD_DIR_UP),$(UART_ASM)) $(BUILD_DIR_UP)$(SHRINK_ASM) $(BUILD_DIR_UP)$(FRAME_CLOCK_ASM) $(BUILD_DIR_UP)$(EDIT_FIELD_ASM) $(BUILD_DIR_UP)$(SAN_ASM) $(BUILD_DIR_UP)$(SCREEN_ASM) $(BUILD_DIR_UP)$(EDITOR_STATE_ASM) $(addprefix $(BUILD_DIR_UP),$(RESIDENT_EXTRA_ASM)) $(BUILD_DIR_UP)asm/spectrum/text.asm $(BUILD_DIR_UP)$(OVERLAY_LOADER_ASM) -o $(ZX_NAME) -create-app; printf "%s\n" $$? > $(ZX_NAME).build.status; } 2>&1 | tee $(ZX_BUILD_LOG); \
	build_rc=$$(cat $(BUILD_DIR)/$(ZX_NAME).build.status 2>/dev/null || echo 1); \
	rm -f $(BUILD_DIR)/$(ZX_NAME).build.status; \
	if [ "$$build_rc" -ne 0 ]; then exit $$build_rc; fi
	@if [ "$(CLASSIC_BOOT)" = "1" ]; then \
		"$(PYTHON)" tools/package_classic_boot.py --map $(BUILD_DIR)/$(ZX_NAME).map --source $(CLASSIC_BOOT_ASM) --build-dir $(BUILD_DIR) --assembler "$(Z80ASM)" --tap $(BUILD_DIR)/$(ZX_NAME).tap; \
	fi
	@if [ "$(NET_BACKEND)" = "spectranext" ]; then \
		backend="$(BUILD_DIR)/$(ZX_NAME)_spxn_overlay_backend.bin"; \
		combined="$(BUILD_DIR)/$(ZX_NAME)_SPXN_CODE.bin"; \
		backend_size=$$(wc -c < "$$backend"); \
		pad=$$(( $(ZX_ORG) - 0x6e00 - backend_size )); \
		if [ "$$pad" -lt 0 ]; then echo "[ERR] Spectranext overlay backend exceeds 0x6e00..0x6fff"; exit 1; fi; \
		cp -f "$$backend" "$$combined"; \
		dd if=/dev/zero bs=1 count="$$pad" >> "$$combined" 2>/dev/null; \
		cat "$(BUILD_DIR)/$(ZX_NAME)_CODE.bin" >> "$$combined"; \
		rm -f "$(BUILD_DIR)/$(ZX_NAME).tap"; \
		"$(PYTHON)" tools/package_spectranext_tap.py --code "$$combined" --org 28160 --clearaddr 28159 --usraddr $(ZX_ORG) --screen $(SPXN_LOADING_SCREEN) -o "$(BUILD_DIR)/$(ZX_NAME).tap"; \
	fi
	@$(MAKE) sdcc-iy-contract-check
	"$(PYTHON)" tools/check_lowmem_layout.py --map $(BUILD_DIR)/$(ZX_NAME).map --target $(LOWMEM_LAYOUT)
	cp -f $(BUILD_DIR)/$(ZX_NAME).tap $(ZX_TAP)
	@if [ "$(NET_BACKEND)" = "spectranext" ]; then \
		"$(PYTHON)" tools/check_tap_image.py --map $(BUILD_DIR)/$(ZX_NAME).map --code-bin $(BUILD_DIR)/$(ZX_NAME)_CODE.bin --tap $(ZX_TAP) --org $(ZX_ORG) --load-org 0x6e00 --low-code-bin $(BUILD_DIR)/$(ZX_NAME)_spxn_overlay_backend.bin; \
	else \
		"$(PYTHON)" tools/check_tap_image.py --map $(BUILD_DIR)/$(ZX_NAME).map --code-bin $(BUILD_DIR)/$(ZX_NAME)_CODE.bin --tap $(ZX_TAP) --org $(ZX_ORG) $(if $(filter 1,$(CLASSIC_BOOT)),--boot-bin $(BUILD_DIR)/$(ZX_NAME)_CLASSIC_BOOT.bin --boot-org 0x6800 --clearaddr 0x67ff --usraddr $(ZX_ORG)); \
	fi

# -o preserves the converged atlas in the final pass but hides its timestamp.
ifeq ($(ATLAS_FINAL),1)
$(ZX_TAP): FORCE
endif

# Overlay recipes stay in tools/build_overlays.py so the Make command line
# stays under the Windows 8191-character cap. Export what the builder reads.
export SPXN_ATOMIC_OBJ SPXN_ATOMIC_SRC SPXN_RESOLVE_C SPXN_MATCH_C SPXN_XFS_OVERLAY_ASM
export ATLAS_EXTRA_ARGS ATLAS_BINDING_ARGS ATLAS_EXTRA ATLAS_FINAL BUILD_DIR BUILD_DIR_UP CONFIG_OVL_CFLAGS EDIT_BUF_OVL ESX_COMMON_ASM ESX_FILEUI_ASM ESX_FILEUI_OBJ ESX_SAVELOAD_ASM ESX_SAVELOAD_OBJ GAME_PROTOCOL_MACH_SRC JOURNAL_HOOK MAKE MQTT_CONNECT_OVL_CFLAGS OVERLAY_BLOCK_SIZE OVERLAY_SIZE_LIMIT OVL_ATLAS_TABLE OVL_DEFS PYTHON RESIDENT_EXTRA_ASM SPXN_CLOCK_C SPXN_CLOCK_HEADERS SPXN_CLOCK_OVL_CFLAGS SPXN_DIR_ABS STJ_SAVELOAD ZCC ZX_NAME ZX_OVL ZX_OVL_CFLAGS ZX_Z80ASM

$(ZX_OVL): $(ZX_TAP) $(BUILD_CONFIG_STAMP) $(SPECTRUM_HEADERS) $(OVERLAY_SRC) tools/build_overlays.py tools/gen_overlay_defs.py tools/gen_overlay_atlas.py | $(BUILD_DIR) $(RELEASE_DIR)
	"$(PYTHON)" tools/build_overlays.py

FORCE:

clean: clean-spectrum clean-client clean-sprinter

clean-spectrum:
ifneq ($(CLIENT_HOST_IS_WINDOWS),)
	$(POWERSHELL) -NoProfile -ExecutionPolicy Bypass -File tools/clean-generated.ps1 -SpectrumOnly
else
	rm -rf $(BUILD_DIR) dist
	rm -rf build-next build-nex release/next release/nex release/Next $(BUILD_DIR)/next $(BUILD_DIR)/nex
	find src -name '*.c.asm' -delete
	rm -f $(RELEASE_DIR)/$(ZX_NAME).tap $(RELEASE_DIR)/$(ZX_NAME).OVL $(RELEASE_DIR)/$(ZX_NAME).DAT
	rm -f $(RELEASE_DIR)/NCHESSZX.tap $(RELEASE_DIR)/NCHESSZX.OVL $(RELEASE_DIR)/NCHESSZX.DAT
	rm -f $(RELEASE_DIR)/$(ZX_NAME)_MQTT_W.tap $(RELEASE_DIR)/$(ZX_NAME)_MQTT_W.OVL $(RELEASE_DIR)/$(ZX_NAME)_MQTT_W.DAT
	rm -f $(RELEASE_DIR)/$(ZX_NAME)_MQTT_B.tap $(RELEASE_DIR)/$(ZX_NAME)_MQTT_B.OVL $(RELEASE_DIR)/$(ZX_NAME)_MQTT_B.DAT
	rm -f $(RELEASE_DIR)/MQTTW $(RELEASE_DIR)/MQTTB $(RELEASE_DIR)/MQTTWKEY $(RELEASE_DIR)/MQTTBKEY $(RELEASE_DIR)/ZXCHNET.tap
	rm -f asm/overlay/rules/entry_rules.o asm/overlay/rules/rules_stub.o asm/overlay/board/entry_board.o asm/overlay/board/helpers.o asm/overlay/gui_log/entry_gui_log.o asm/overlay/input_edit/entry_input_edit.o asm/overlay/input_edit/setup_edit_line.o asm/overlay/edit/edit_buf.o asm/overlay/mqtt_connect/entry_mqtt_connect.o asm/overlay/mqtt_tx/entry_mqtt_tx.o asm/overlay/direct/entry_direct.o asm/overlay/menu_config/entry_menu_config.o asm/overlay/menu_logic/entry_menu_logic.o asm/overlay/fileui/entry_fileui.o asm/overlay/setup/entry_setup.o asm/overlay/saveload/entry_saveload.o asm/overlay/restore/entry_restore.o asm/overlay/about/entry_about.o asm/esxdos/esx_fileio_spectalk.o asm/esxdos/esx_fileui.o asm/esxdos/esx_saveload.o $(BUILD_DIR)/asm/overlay/rules/rules_stub.o $(BUILD_DIR)/board_apply_ovl.o $(BUILD_DIR)/gui_log_ovl.o $(BUILD_DIR)/input_edit_ovl.o $(BUILD_DIR)/mqtt_connect_ovl.o $(BUILD_DIR)/mqtt_tx_ovl.o $(BUILD_DIR)/direct_ovl.o $(BUILD_DIR)/status_ovl.o $(BUILD_DIR)/fileui_ovl.o $(BUILD_DIR)/saveload_ovl.o $(BUILD_DIR)/restore_ovl.o $(BUILD_DIR)/overlay_defs.o $(BUILD_DIR)/overlay_defs.o~ $(BUILD_DIR)/$(ZX_NAME)_RULES.OVL $(BUILD_DIR)/$(ZX_NAME)_BOARD.OVL $(BUILD_DIR)/$(ZX_NAME)_GUI_LOG.OVL $(BUILD_DIR)/$(ZX_NAME)_INPUT_EDIT.OVL $(BUILD_DIR)/$(ZX_NAME)_MQTT_CONNECT.OVL $(BUILD_DIR)/$(ZX_NAME)_MQTT_TX.OVL $(BUILD_DIR)/$(ZX_NAME)_DIRECT.OVL $(BUILD_DIR)/$(ZX_NAME)_MENU_CONFIG.OVL $(BUILD_DIR)/$(ZX_NAME)_MENU_LOGIC.OVL $(BUILD_DIR)/$(ZX_NAME)_FILEUI.OVL $(BUILD_DIR)/$(ZX_NAME)_SETUP.OVL $(BUILD_DIR)/$(ZX_NAME)_SAVELOAD.OVL $(BUILD_DIR)/$(ZX_NAME)_RESTORE.OVL $(BUILD_DIR)/$(ZX_NAME)_ABOUT.OVL $(BUILD_DIR)/$(ZX_NAME).OVL.tmp $(BUILD_DIR)/overlay_atlas_table.changed $(BUILD_DIR)/$(ZX_NAME).OVL.bootstrap 2>/dev/null || true
	rm -f asm/overlay/control/entry_control.o asm/overlay/config/entry_config.o asm/overlay/time_config/entry_time_config.o asm/overlay/time/entry_time.o asm/overlay/edit/edit_buf.o $(BUILD_DIR)/control_ovl.o $(BUILD_DIR)/config_ovl.o $(BUILD_DIR)/game_protocol_mach_ovl.o $(BUILD_DIR)/time_ovl.o $(BUILD_DIR)/spxudp_ovl.o $(BUILD_DIR)/spxtime_ovl.o $(BUILD_DIR)/$(ZX_NAME)_CONTROL.OVL $(BUILD_DIR)/$(ZX_NAME)_CONFIG.OVL $(BUILD_DIR)/$(ZX_NAME)_TIME_CONFIG.OVL $(BUILD_DIR)/$(ZX_NAME)_TIME.OVL
	rmdir $(RELEASE_DIR) 2>/dev/null || true
endif

clean-client:
ifneq ($(CLIENT_HOST_IS_WINDOWS),)
	$(POWERSHELL) -NoProfile -ExecutionPolicy Bypass -File tools/clean-generated.ps1 -ClientOnly
else
	rm -rf client/build client/build_manual client/build_verify client/dist
	rm -rf $(RELEASE_DIR)/shatranj-client $(RELEASE_DIR)/shatranj $(RELEASE_DIR)/netchesszx-client
	rm -f main.obj
	rmdir $(RELEASE_DIR) 2>/dev/null || true
endif

SPRINTER_COMPAT_DIR := src/sprinter/compat
SPRINTER_DIRECT_REFERENCE_SRC := $(SPRINTER_COMPAT_DIR)/common/session/session.c $(SPRINTER_COMPAT_DIR)/common/session/direct_session.c $(SPRINTER_COMPAT_DIR)/common/session/mqtt_session.c $(SPRINTER_COMPAT_DIR)/common/protocol/mqtt_session_protocol.c src/common/protocol/mqtt_session_protocol_format.c $(SPRINTER_COMPAT_DIR)/common/protocol/direct_session_protocol.c $(SPRINTER_COMPAT_DIR)/common/protocol/game_protocol.c $(SPRINTER_COMPAT_DIR)/common/protocol/game_protocol_extra.c $(SPRINTER_COMPAT_DIR)/common/protocol/game_protocol_format.c

# ---------------------------------------------------------------------------
# Sprinter (Estex DSS) target -- additive port scaffolding, see port.md.
# Uses only new paths (asm/sprinter, build/sprinter, release/Sprinter) and
# never touches the rules or artifacts of the other platforms.

.PHONY: exe sprinter-check sprinter-deps-check sprinter-tools-test sprinter-smoke-image \
        sprinter-hw-zip sprinter-artist-assets-zip sprinter-assets-check \
        sprinter-layout-check sprinter-z80-test sprinter-resident-test \
        sprinter-host-test \
        sprinter-gates sprinter-section-gate sprinter-crt0-check sprinter-platform-defs-check \
        sprinter-netframe-defs-check sprinter-sccz80-codegen-check \
        sprinter-cold-page-check \
        sprinter-overlay-defs-check sprinter-overlay-control-check \
        sprinter-overlay-rules-check sprinter-overlay-board-check \
        sprinter-overlay-restore-check \
        sprinter-overlay-fileui-check sprinter-overlay-net-check \
        sprinter-overlay-input-edit-check \
        sprinter-size-report \
        sprinter-about clean-sprinter

SPRINTER_BUILD_DIR := $(BUILD_DIR)/sprinter
SPRINTER_RELEASE_DIR := $(RELEASE_DIR)/Sprinter
SPRINTER_EXE := $(SPRINTER_RELEASE_DIR)/SHATRANJ.EXE
SPRINTER_SMOKE_IMG := $(SPRINTER_BUILD_DIR)/SHATRANJ-SMOKE.IMG
SPRINTER_HW_ZIP := $(SPRINTER_BUILD_DIR)/SHATRANJ-HW.zip
# Interactive MAME launch, matching the neighboring Sprinter games. Keep
# the existing acceptance-run overrides usable as well as their short names.
MAME_DIR ?= $(if $(SPRINTER_MAME_RELEASE),$(SPRINTER_MAME_RELEASE),/Users/dmitry/dev/zx/sprinter/mame_images/mame_release_v306_25.05.2025)
MAME ?= $(if $(SPRINTER_MAME),$(SPRINTER_MAME),/Users/dmitry/dev/zx/sprinter/mame_esp/mame_kiselev_3com_ne1000)
DSS_IMAGE ?= $(if $(SPRINTER_MAME_SYSTEM_DISK),$(SPRINTER_MAME_SYSTEM_DISK),$(firstword $(wildcard $(MAME_DIR)/IMG/sp_hdd_sys_0726.chd) $(MAME_DIR)/IMG/sp_hdd_sys.chd))
MAME_EXTRA ?=
SPRINTER_ASM_DIR := asm/sprinter
SPRINTER_LOADER_BIN := $(SPRINTER_BUILD_DIR)/preload_loader.bin
# Three independently-assembled blobs, spliced by tools/make_sprinter_resident.py
# into one flat 32 KiB image (plan D1, port.md section 3.10/S5). See that
# tool's docstring for why they can't just be linked together directly.
SPRINTER_TRAMPOLINE_BIN := $(SPRINTER_BUILD_DIR)/trampoline.bin
SPRINTER_PLATFORM_PRIMITIVES_BIN := $(SPRINTER_BUILD_DIR)/platform_primitives.bin
SPRINTER_PLATFORM_PRIMITIVES_SYM := $(SPRINTER_BUILD_DIR)/platform_primitives.sym
SPRINTER_RESIDENT_C_BIN := $(SPRINTER_BUILD_DIR)/resident_c.bin
SPRINTER_RESIDENT_BIN := $(SPRINTER_BUILD_DIR)/resident.bin
SPRINTER_DLLS := $(addprefix extern/unet_libs_asm/extern/core/dll/,UNETESP.DLL UNETRTL.DLL UNET509B.DLL)

# Fourth splice blob (S7, port.md section 3.7): net_frame.c's own
# independent zcc build, placed at fixed_layout.json's NET_FRAME_C anchor.
# See tools/make_sprinter_resident.py's docstring for how this differs from
# the pre-S7 three-blob shape above.
SPRINTER_NET_CORE_CRT0 := $(SPRINTER_ASM_DIR)/zcc/net_core_crt0.asm
# S8 step 4/5 relief (WIN1 ran out of room twice: 57 bytes free after the
# DRAW/RESET CONTROL FSM, then a 699-byte overrun after takeback):
# game_protocol.c, keepalive_protocol.c and direct_session_protocol.c are
# all portable, mostly leaf parsers/formatters with no globals of their
# own. Moving them here costs nothing at runtime despite being a "window"
# move -- unlike the WIN3 cold page (which needs a save/restore/OUT
# trampoline per call), WIN2 is ALWAYS mapped, so a WIN1 caller reaching a
# WIN2 function via tools/gen_sprinter_netframe_defs.py's defc bridge is a
# plain CALL to a fixed address, identical in cost to calling resident
# code. game_protocol.c is NOT duplicated here and in
# SPRINTER_RESIDENT_C_SRC (unlike keepalive/direct_session_protocol's
# first move in step 4) -- it is large enough (~1.2 KiB) and has few
# enough distinct WIN1 call sites (src/sprinter/main.c,
# $(SPRINTER_COMPAT_DIR)/common/protocol/game_protocol_extra.c) that bridging its dozen-odd
# entry points/string constants once outright was simpler than a second
# shim.
# S8 step 6 relief (WIN1 overran the 16000-byte budget by 1448 bytes after
# RESTORE chunking) moved src/sprinter/transport/unet_link.c here, since it
# only called ng_*/nc_*/game_protocol.c, nothing WIN1-only. S8 step 8a moved
# it BACK to SPRINTER_RESIDENT_C_SRC below: mqtt_min.c (1697 bytes, see that
# paragraph below) fits only in WIN1's much larger budget, and this blob
# builds BEFORE resident_c.bin, so blob code cannot call a WIN1 function by
# its (not yet known) fixed address -- unet_link.c calling into mqtt_min.c
# for the MQTT half of link.h forces the caller to live wherever the callee
# does. Moving unet_link.c costs nothing at the call sites that reach it:
# tools/gen_sprinter_cold_defs.py's COLD_RESIDENT_SYMBOLS and tools/
# gen_sprinter_overlay_defs.py's OVERLAY_RESIDENT_SYMBOLS bridge the same 15
# spectrum_net_* names into WIN1 now instead of tools/gen_sprinter_
# netframe_defs.py's NETFRAME_RESIDENT_SYMBOLS bridging them into this blob;
# the reverse direction (unet_link.c calling this blob's nc_mqtt_* reassembler)
# is what NETFRAME_RESIDENT_SYMBOLS bridges instead now. restore.c stays
# resident because it calls spectrum_overlay_exec_cached
# (overlay_loader_sprinter.asm), which is linked INTO resident_c.bin and
# has no fixed address this build (built BEFORE resident_c.bin) could
# reference; moving it would need that dispatcher on a fixed address
# too, a bigger change than this step's budget crisis called for.
# session/{ping,direct,outgoing}.c were ALSO tried here (their only WIN1-
# only dependency was unet_link.c's spectrum_link_* surface, now moved),
# but direct.c/outgoing.c pulled in platform/text.c and the whole of
# config/session.c behind them, and the combined total overran this
# blob's own ~4 KiB ceiling (the WIN2 gap between platform_primitives.asm
# and the fixed OVL_SLOT_ADDR is hard-bounded regardless of how far
# NET_FRAME_C.addr is pushed back) -- reverted; those three stay resident.
# mqtt_session_protocol.c (177 bytes when only netchess_mqtt_session_
# parse_u16_token was live, under -DNETCHESSZX_DIRECT_ONLY -- S8 step 8c
# drops that flag for this build, so its parse_host/join/side functions
# compile in too now, growing this file's contribution by roughly the
# ~250 bytes accounted for in that step's own budget note). Bridged the
# same way; tools/gen_sprinter_overlay_defs.py needs NO change despite
# CONTROL overlay also calling netchess_mqtt_session_parse_u16_token --
# that tool reads resident_c.map, and the defc netframe_defs.asm places
# there (PUBLIC _netchess_mqtt_session_parse_u16_token pointing into this
# WIN2 blob) already resolves transitively for it, exactly as it already
# does for netchess_after_prefix/NETCHESS_PROTO_* since step 5's move.
# mqtt_min.c (the MQTT packet codec ZX/Next already link unmodified,
# src/spectrum/transport/net.c's own consumer) is NOT here: measured cost
# under this build's compiler (z88dk +pps/sccz80, not ZX's SDCC/IY -- the
# two are not comparable) is 1697 bytes whole-file-linked, against this
# blob's ~4.5 KiB ceiling with only ~700 bytes free after the nc_mqtt_*
# reassembler below already used its share -- it would not fit here even
# alone. S8 step 8a links it into SPRINTER_RESIDENT_C_SRC below instead,
# alongside unet_link.c (see that move's own comment above): WIN1's budget
# is the only one of the three pools large enough, and unet_link.c's new
# MQTT half of link.h is the first real caller (net_frame.c's nc_mqtt_* was
# always only a reassembler, never a codec). tests/sprinter/host/
# test_net_frame.c already links mqtt_min.c on the host build below (zero
# byte cost there) for a real round-trip proof of the reassembler feeding
# this exact codec, unaffected by which target build links it.
SPRINTER_NET_FRAME_C_SRC := src/sprinter/transport/net_frame.c \
                           $(SPRINTER_COMPAT_DIR)/common/protocol/game_protocol.c \
                           $(SPRINTER_COMPAT_DIR)/common/protocol/mqtt_session_protocol.c \
                           $(SPRINTER_COMPAT_DIR)/spectrum/transport/keepalive_protocol.c \
                           $(SPRINTER_COMPAT_DIR)/common/protocol/direct_session_protocol.c
SPRINTER_NET_FRAME_C_BIN := $(SPRINTER_BUILD_DIR)/net_frame_c.bin
SPRINTER_NET_FRAME_C_MAP := $(SPRINTER_BUILD_DIR)/net_frame_c.map

# WIN3 cold-code page: everything that is NOT in the hot render cycle,
# linked at #C000 with its own crt0 and shipped as a whole asset page
# rather than as part of the WIN1 resident C image. Not a splice blob like
# net_frame_c above: it is mapped into WIN3 on demand by the stubs
# gen_sprinter_cold_thunks.py generates, so it never occupies resident
# address space at all. See render_core.asm's own header for why WIN3 is
# safe for rendering code, and cold_page_crt0.asm's for the entry table.
#
# S7 step 4 seeded it with the painters (render_core*.asm). S7 step 5 made
# the boundary bidirectional and moved whole C modules in: gui.c (4846
# bytes of clocks/timers/notices/menu/panel state, one thunk per frame) and
# the network join UI. The budget rule is heat, not size -- per-frame pixel
# work stays out (render_shim.asm), everything reached a handful of times
# per second or per user action belongs here.
SPRINTER_COLD_PAGE_CRT0 := $(SPRINTER_ASM_DIR)/zcc/cold_page_crt0.asm
# S8 relief pass: src/sprinter/session_sprinter.c is the DIRECT-session/
# board-interaction/menu-action driver that used to be main.c's own body
# (board_select_or_move through handle_menu_action) -- moved here verbatim
# once WIN1 ran out of room for step 8's MQTT work, matching gui.c's own
# earlier move onto this same page. See that file's own header for the
# full rationale and tools/gen_sprinter_cold_defs.py's COLD_RESIDENT_
# SYMBOLS / tools/gen_sprinter_cold_thunks.py's COLD_THUNK_SYMBOLS for the
# two halves of the bridge it needed.
SPRINTER_COLD_PAGE_SRC := $(SPRINTER_ASM_DIR)/zcc/render_core.asm \
                          $(SPRINTER_COMPAT_DIR)/spectrum/ui/gui.c \
                          src/sprinter/session_sprinter.c
# src/sprinter/net_ui_sprinter.c moved OFF this page in S8 step 8b, onto its
# own WIN3 page as the NET overlay (SPRINTER_OVL_NET_BIN below) -- the cold
# page had only 43 bytes free (measured 2026-08-14 recon) once step 8a's
# unet_link.c/mqtt_min.c moves were accounted for, nowhere near this file's
# 1431 bytes. See that overlay's own Makefile rule and net_ui_sprinter.c's
# own header for the full rationale.
SPRINTER_COLD_PAGE_ORG := 0xC000
SPRINTER_COLD_IMAGE_BIN := $(SPRINTER_BUILD_DIR)/cold_page_image.bin
SPRINTER_COLD_IMAGE_MAP := $(SPRINTER_BUILD_DIR)/cold_page_image.map
SPRINTER_COLD_WIN3_PAGE := $(SPRINTER_BUILD_DIR)/cold_win3_page.bin

SPRINTER_LAYOUT_JSON := src/sprinter/fixed_layout.json
# WIN3 overlay page 1/2 slot layout (tools/make_sprinter_overlay_page.py's
# own LAYOUT/LAYOUT2): every WIN3-mapped overlay's link rule reads its ORG
# from this tool via `--print-org NAME` at recipe-execution time, which
# Make cannot see as a dependency on its own -- a layout change (a budget
# resized, a slot added/removed) would silently leave every overlay AFTER
# the change linked at its old, now-wrong address until something else
# forced a rebuild. Listing the tool itself as a prerequisite on every such
# rule closes that gap.
SPRINTER_OVERLAY_PAGE_TOOL := tools/make_sprinter_overlay_page.py
SPRINTER_GENERATED_DIR := $(SPRINTER_BUILD_DIR)/generated
SPRINTER_PLATFORM_DEFS_ASM := $(SPRINTER_GENERATED_DIR)/platform_defs.asm
SPRINTER_LAYOUT_INC := $(SPRINTER_GENERATED_DIR)/fixed_layout.inc
SPRINTER_LAYOUT_H := $(SPRINTER_GENERATED_DIR)/fixed_layout.h
SJASMPLUS_INCLUDES := -I $(SPRINTER_ASM_DIR) -I $(SPRINTER_GENERATED_DIR) \
                       -I extern/libman/libman \
                       -I extern/unet_libs_asm/include \
                       -I extern/unet_libs_asm/extern/core/bindings/asm

SPRINTER_RENDER_LAYOUT_JSON := src/sprinter/render_layout.json
SPRINTER_RENDER_LAYOUT_INC := $(SPRINTER_GENERATED_DIR)/render_layout.inc
SPRINTER_RENDER_LAYOUT_H := $(SPRINTER_GENERATED_DIR)/render_layout.h
SPRINTER_ASSETS_PAGE := $(SPRINTER_BUILD_DIR)/assets_page.bin

# Forward-declared here (path only, not the build rule -- that comes later,
# after resident_c.bin/overlay_defs_sprinter.asm) so the assets-page rule
# below can list it as a prerequisite: make expands prerequisite lists at
# parse time, so a := reference used before its own definition would
# silently resolve empty (the same class of bug SPRINTER_GENERATED_DIR hit
# earlier in this file).
SPRINTER_OVL_CONTROL_BIN := $(SPRINTER_BUILD_DIR)/overlay_control_sprinter.bin
SPRINTER_OVL_RULES_BIN := $(SPRINTER_BUILD_DIR)/overlay_rules_sprinter.bin
SPRINTER_OVL_BOARD_BIN := $(SPRINTER_BUILD_DIR)/overlay_board_sprinter.bin
SPRINTER_OVL_RESTORE_BIN := $(SPRINTER_BUILD_DIR)/overlay_restore_sprinter.bin
SPRINTER_OVL_FILEUI_BIN := $(SPRINTER_BUILD_DIR)/overlay_fileui_sprinter.bin
SPRINTER_OVL_NET_BIN := $(SPRINTER_BUILD_DIR)/overlay_net_sprinter.bin
SPRINTER_OVL_INPUT_EDIT_BIN := $(SPRINTER_BUILD_DIR)/overlay_input_edit_sprinter.bin
SPRINTER_OVL_ABOUT_BIN := $(SPRINTER_BUILD_DIR)/overlay_about_sprinter.bin

# About screen artwork (S9 About pass): the committed, already-palettised
# PNG plus everything tools/build_sprinter_about.py derives from it. The
# four image pages become asset pages 7-10; the palette is emitted twice,
# once as raw bytes (unused by the build, kept for inspection) and once as a
# z80asm source include the ABOUT overlay assembles in.
SPRINTER_ABOUT_PNG := assets/sprinter/about640.png
SPRINTER_ABOUT_PAL := $(SPRINTER_BUILD_DIR)/about_pal.bin
SPRINTER_ABOUT_PAL_INC := $(SPRINTER_GENERATED_DIR)/about_palette.inc
SPRINTER_ABOUT_MANIFEST := $(SPRINTER_BUILD_DIR)/about_manifest.json
SPRINTER_ABOUT_PAGE_PREFIX := $(SPRINTER_BUILD_DIR)/about_page
SPRINTER_ABOUT_PAGE0 := $(SPRINTER_ABOUT_PAGE_PREFIX)0.bin
SPRINTER_ABOUT_PAGE1 := $(SPRINTER_ABOUT_PAGE_PREFIX)1.bin
SPRINTER_ABOUT_PAGE2 := $(SPRINTER_ABOUT_PAGE_PREFIX)2.bin
SPRINTER_ABOUT_PAGE3 := $(SPRINTER_ABOUT_PAGE_PREFIX)3.bin
SPRINTER_ABOUT_DEPS := tools/build_sprinter_about.py $(SPRINTER_ABOUT_PNG)
SPRINTER_ABOUT_BUILD = $(PYTHON) tools/build_sprinter_about.py \
		--input $(SPRINTER_ABOUT_PNG) --palette-out $(SPRINTER_ABOUT_PAL) \
		--palette-inc-out $(SPRINTER_ABOUT_PAL_INC) \
		--pages-out-prefix $(SPRINTER_ABOUT_PAGE_PREFIX) \
		--manifest-out $(SPRINTER_ABOUT_MANIFEST)

SPRINTER_PALETTE_JSON := assets/sprinter/palette.json
SPRINTER_PALETTE_INC := $(SPRINTER_GENERATED_DIR)/palette_base.inc
SPRINTER_THEME_BIN := $(SPRINTER_BUILD_DIR)/theme_table.bin

SPRINTER_SELECTED_SETS_JSON := assets/lichess/selected_next_sets.json
SPRINTER_PIECES_ROOT := assets/sprinter/pieces
SPRINTER_PIECE_PAGE1 := $(SPRINTER_BUILD_DIR)/piece_page1.bin
SPRINTER_PIECE_PAGE2 := $(SPRINTER_BUILD_DIR)/piece_page2.bin
SPRINTER_PIECE_PAGE3 := $(SPRINTER_BUILD_DIR)/piece_page3.bin
SPRINTER_PIECE_PAGE4 := $(SPRINTER_BUILD_DIR)/piece_page4.bin
SPRINTER_PIECE_TILES_MANIFEST := $(SPRINTER_BUILD_DIR)/piece_tiles_manifest.json
SPRINTER_PIECE_PNGS := $(wildcard $(SPRINTER_PIECES_ROOT)/*/*.png)
# $(wildcard) is expanded once, at parse time: DELETING a piece PNG would
# simply drop it from the list, leaving the packed pages stale instead of
# failing loudly. The containing directories are prerequisites too, and a
# directory's mtime moves whenever a file in it is added or removed -- so a
# deletion still forces the packer to re-run (and then reject the missing
# input by name).
SPRINTER_PIECE_DIRS := $(SPRINTER_PIECES_ROOT) $(sort $(dir $(SPRINTER_PIECE_PNGS)))

SPRINTER_LOGO_PNG := assets/sprinter/logo_sprinter.png
SPRINTER_LOGO_SOURCE_PNG := assets/sprinter/source/sprinter_logo_source.png
SPRINTER_TITLE_LOGO_PNG := assets/sprinter/shatranj_wordmark.png
SPRINTER_TITLE_LOGO_SOURCE_PNG := assets/sprinter/source/shatranj_wordmark_master.png
SPRINTER_MARKER_DOT_PNG := assets/sprinter/markers/dot.png
SPRINTER_MARKER_RING_PNG := assets/sprinter/markers/ring.png
SPRINTER_FRAME_CURSOR_PNG := assets/sprinter/markers/cursor.png
SPRINTER_FRAME_SELECT_PNG := assets/sprinter/markers/select.png
SPRINTER_UI_ASSETS_BIN := $(SPRINTER_BUILD_DIR)/ui_assets.bin
SPRINTER_UI_ASSETS_MANIFEST := $(SPRINTER_BUILD_DIR)/ui_assets_manifest.json

# Handoff package for the artist. Keep it under build/sprinter like every
# other Sprinter artefact; it contains the exact committed PNG inputs the
# build consumes, their palette, and the Russian editing brief.
SPRINTER_ARTIST_ASSETS_DOC := docs/sprinter-artist-assets.md
SPRINTER_ARTIST_ASSETS_ZIP := $(SPRINTER_BUILD_DIR)/SHATRANJ-SPRINTER-ASSETS-FOR-ARTIST.zip
SPRINTER_MARKERS_ROOT := assets/sprinter/markers
# The 1254x1254 master About artwork (also used by the Qt client's About
# dialog) is not itself a Sprinter build input -- tools/prepare_sprinter_
# about.py quantizes it by hand into about640.png, which IS the build
# input. It ships alongside about640.png anyway so an artist repainting
# the 512x256 quantized version has the un-quantized original for
# reference/detail work, same rationale as shipping the logo source PNG.
SPRINTER_ABOUT_SOURCE_PNG := assets/pc-client/about/about-shatranj.png
SPRINTER_ARTIST_ASSETS_INPUTS := $(SPRINTER_ARTIST_ASSETS_DOC) \
                                $(SPRINTER_PALETTE_JSON) $(SPRINTER_PIECE_PNGS) \
                                $(SPRINTER_PIECE_DIRS) $(SPRINTER_LOGO_PNG) \
                                $(SPRINTER_TITLE_LOGO_PNG) $(SPRINTER_TITLE_LOGO_SOURCE_PNG) \
                                $(SPRINTER_LOGO_SOURCE_PNG) $(SPRINTER_ABOUT_PNG) \
                                $(SPRINTER_ABOUT_SOURCE_PNG) \
                                $(SPRINTER_MARKER_DOT_PNG) $(SPRINTER_MARKER_RING_PNG) \
                                $(SPRINTER_FRAME_CURSOR_PNG) $(SPRINTER_FRAME_SELECT_PNG)

SPRINTER_VERSION_FILE := src/sprinter/VERSION
SPRINTER_VERSION_INC := $(SPRINTER_GENERATED_DIR)/sprinter_version.inc

sprinter-deps-check: tools/check_sprinter_deps.py
	$(PYTHON) tools/check_sprinter_deps.py

sprinter-tools-test: $(SPRINTER_EXE) tests/tools/test_sprinter_exe.py tools/make_sprinter_exe.py \
                     tests/tools/test_sprinter_assets_page.py tools/make_sprinter_assets_page.py \
                     tests/tools/test_sprinter_overlay_page.py tools/make_sprinter_overlay_page.py \
                     tests/tools/test_sprinter_cold_page.py tools/make_sprinter_cold_page.py \
                     tools/gen_sprinter_cold_thunks.py tools/gen_sprinter_cold_defs.py \
                     tests/tools/test_rasterize_sprinter_pieces.py tools/rasterize_sprinter_pieces.py \
                     tests/tools/test_sprinter_piece_tiles.py tools/build_sprinter_piece_tiles.py \
                     tests/tools/test_prepare_sprinter_logo.py tools/prepare_sprinter_logo.py \
                     tests/tools/test_make_sprinter_markers.py tools/make_sprinter_markers.py \
                     tests/tools/test_sprinter_ui_assets.py tools/build_sprinter_ui_assets.py \
                     tests/tools/test_sprinter_about.py tools/build_sprinter_about.py \
                     tests/tools/test_sprinter_version.py tools/gen_sprinter_version.py \
                     tests/tools/test_sprinter_loading.py tools/build_sprinter_loading.py \
                     tools/sprinter_echo_server.py
	$(PYTHON) tests/tools/test_sprinter_exe.py
	$(PYTHON) tests/tools/test_sprinter_assets_page.py
	$(PYTHON) tests/tools/test_sprinter_overlay_page.py
	$(PYTHON) tests/tools/test_sprinter_host_overlay.py
	$(PYTHON) tests/tools/test_sprinter_cold_page.py
	$(PYTHON) tests/tools/test_rasterize_sprinter_pieces.py
	$(PYTHON) tests/tools/test_sprinter_piece_tiles.py
	$(PYTHON) tests/tools/test_prepare_sprinter_logo.py
	$(PYTHON) tests/tools/test_make_sprinter_markers.py
	$(PYTHON) tests/tools/test_sprinter_ui_assets.py
	$(PYTHON) tests/tools/test_sprinter_about.py
	$(PYTHON) tests/tools/test_sprinter_version.py
	$(PYTHON) tests/tools/test_sprinter_loading.py
	$(PYTHON) tests/tools/test_sprinter_smoke_image.py
	$(PYTHON) tools/sprinter_echo_server.py --self-test

sprinter-layout-check: tools/gen_sprinter_layout.py tests/tools/test_sprinter_layout.py $(SPRINTER_LAYOUT_JSON) \
                       tools/gen_sprinter_render_layout.py tests/tools/test_sprinter_render_layout.py \
                       $(SPRINTER_RENDER_LAYOUT_JSON) \
                       tools/gen_sprinter_palette.py tests/tools/test_sprinter_palette.py \
                       $(SPRINTER_PALETTE_JSON)
	$(PYTHON) tools/gen_sprinter_layout.py --self-test
	$(PYTHON) tests/tools/test_sprinter_layout.py
	$(PYTHON) tools/gen_sprinter_render_layout.py --self-test
	$(PYTHON) tests/tools/test_sprinter_render_layout.py
	$(PYTHON) tools/gen_sprinter_palette.py --self-test
	$(PYTHON) tests/tools/test_sprinter_palette.py
	@printf "[OK] sprinter-layout-check: fixed layout + render layout + palette valid\n"

sprinter-gates: tools/check_sprinter_accel.py tools/check_sprinter_win0.py
	$(PYTHON) tools/check_sprinter_accel.py --self-test
	$(PYTHON) tools/check_sprinter_accel.py --root .
	$(PYTHON) tools/check_sprinter_win0.py --self-test
	$(PYTHON) tools/check_sprinter_win0.py --root .
	@printf "[OK] sprinter-gates: R1/R3 static policy checks green\n"

sprinter-platform-defs-check: tools/gen_sprinter_platform_defs.py
	$(PYTHON) tools/gen_sprinter_platform_defs.py --self-test

sprinter-section-gate: tools/check_sprinter_net_sections.py $(SPRINTER_PLATFORM_PRIMITIVES_SYM)
	$(PYTHON) tools/check_sprinter_net_sections.py --self-test
	$(PYTHON) tools/check_sprinter_net_sections.py --sym $(SPRINTER_PLATFORM_PRIMITIVES_SYM)
	@printf "[OK] sprinter-section-gate: WIN1/WIN2 net-mechanics split holds\n"

# --- z88dk bridge (plan D1, port.md section 3.10/S5) ------------------------
# asm/sprinter/zcc/resident_crt0.asm replaces z88dk's stock pps_crt0.asm
# (which bakes a DSS EXE header + PSP/argv handling into the image -- wrong
# shape for a page streamed in by preload_loader.asm and JP'd into directly
# by platform_core's trampoline). crt0_probe_main.c/crt0_probe_defs.asm are
# a permanent regression fixture (dummy_overlay.asm's role, not real
# production code): proves the crt0 produces a headerless image with _main
# reachable and an externally-resolved fixed-address symbol linked, the
# same shape tools/gen_sprinter_platform_defs.py will produce for real
# platform_core primitives. CRT_ORG_CODE here is an arbitrary placeholder
# (the real C-image base is fixed once substep 1's size checkpoint lands);
# this target is not part of the resident image and never linked into it.
SPRINTER_ZCC_DIR := $(SPRINTER_ASM_DIR)/zcc
SPRINTER_CRT0_ASM := $(SPRINTER_ZCC_DIR)/resident_crt0.asm
SPRINTER_CRT0_PROBE_BIN := $(SPRINTER_BUILD_DIR)/crt0_probe.bin
SPRINTER_CRT0_PROBE_MAP := $(SPRINTER_BUILD_DIR)/crt0_probe.map
SPRINTER_CRT0_PROBE_ORG := 0x4200

$(SPRINTER_CRT0_PROBE_BIN): $(SPRINTER_CRT0_ASM) $(SPRINTER_ZCC_DIR)/crt0_probe_main.c \
                            $(SPRINTER_ZCC_DIR)/crt0_probe_defs.asm | $(SPRINTER_BUILD_DIR)
	$(ZCC) +pps -clib=default -SO3 -pragma-define:CRT_ORG_CODE=$(SPRINTER_CRT0_PROBE_ORG) \
		-crt0=$(patsubst %.asm,%,$(SPRINTER_CRT0_ASM)) -m \
		-o $(SPRINTER_CRT0_PROBE_BIN) \
		$(SPRINTER_ZCC_DIR)/crt0_probe_main.c $(SPRINTER_ZCC_DIR)/crt0_probe_defs.asm

# Mirror rule, not a grouped "&:" target -- see the fixed_layout.h comment
# above (macOS ships GNU make 3.81, no grouped-target support).
$(SPRINTER_CRT0_PROBE_MAP): $(SPRINTER_CRT0_ASM) $(SPRINTER_ZCC_DIR)/crt0_probe_main.c \
                            $(SPRINTER_ZCC_DIR)/crt0_probe_defs.asm | $(SPRINTER_BUILD_DIR)
	$(ZCC) +pps -clib=default -SO3 -pragma-define:CRT_ORG_CODE=$(SPRINTER_CRT0_PROBE_ORG) \
		-crt0=$(patsubst %.asm,%,$(SPRINTER_CRT0_ASM)) -m \
		-o $(SPRINTER_CRT0_PROBE_BIN) \
		$(SPRINTER_ZCC_DIR)/crt0_probe_main.c $(SPRINTER_ZCC_DIR)/crt0_probe_defs.asm

sprinter-crt0-check: tests/tools/test_sprinter_crt0.py $(SPRINTER_CRT0_PROBE_BIN) $(SPRINTER_CRT0_PROBE_MAP)
	$(PYTHON) tests/tools/test_sprinter_crt0.py
	@printf "[OK] sprinter-crt0-check: headerless resident_crt0.asm entry verified\n"

$(SPRINTER_BUILD_DIR):
	mkdir -p $(SPRINTER_BUILD_DIR)

$(SPRINTER_GENERATED_DIR):
	mkdir -p $(SPRINTER_GENERATED_DIR)

$(SPRINTER_LAYOUT_INC): tools/gen_sprinter_layout.py $(SPRINTER_LAYOUT_JSON) | $(SPRINTER_GENERATED_DIR)
	$(PYTHON) tools/gen_sprinter_layout.py --layout $(SPRINTER_LAYOUT_JSON) \
		--inc-out $(SPRINTER_LAYOUT_INC) --h-out $(SPRINTER_LAYOUT_H)

# Mirror rule, not a grouped "&:" target: the recipe writes both files, but
# grouped targets need GNU make 4.3+ and macOS ships 3.81. Safe without
# parallel-build races because of the global .NOTPARALLEL.
$(SPRINTER_LAYOUT_H): tools/gen_sprinter_layout.py $(SPRINTER_LAYOUT_JSON) | $(SPRINTER_GENERATED_DIR)
	$(PYTHON) tools/gen_sprinter_layout.py --layout $(SPRINTER_LAYOUT_JSON) \
		--inc-out $(SPRINTER_LAYOUT_INC) --h-out $(SPRINTER_LAYOUT_H)

$(SPRINTER_RENDER_LAYOUT_INC): tools/gen_sprinter_render_layout.py $(SPRINTER_RENDER_LAYOUT_JSON) | $(SPRINTER_GENERATED_DIR)
	$(PYTHON) tools/gen_sprinter_render_layout.py --layout $(SPRINTER_RENDER_LAYOUT_JSON) \
		--inc-out $(SPRINTER_RENDER_LAYOUT_INC) --h-out $(SPRINTER_RENDER_LAYOUT_H)

# Mirror rule, not a grouped "&:" target -- see the fixed_layout.h comment above.
$(SPRINTER_RENDER_LAYOUT_H): tools/gen_sprinter_render_layout.py $(SPRINTER_RENDER_LAYOUT_JSON) | $(SPRINTER_GENERATED_DIR)
	$(PYTHON) tools/gen_sprinter_render_layout.py --layout $(SPRINTER_RENDER_LAYOUT_JSON) \
		--inc-out $(SPRINTER_RENDER_LAYOUT_INC) --h-out $(SPRINTER_RENDER_LAYOUT_H)

$(SPRINTER_PALETTE_INC) $(SPRINTER_GENERATED_DIR)/theme_squares.inc $(SPRINTER_GENERATED_DIR)/piece_set_palettes.inc: tools/gen_sprinter_palette.py $(SPRINTER_PALETTE_JSON) | $(SPRINTER_GENERATED_DIR)
	$(PYTHON) tools/gen_sprinter_palette.py --palette $(SPRINTER_PALETTE_JSON) \
		--inc-out $(SPRINTER_PALETTE_INC) --theme-bin-out $(SPRINTER_THEME_BIN) \
		--themes-inc-out $(SPRINTER_GENERATED_DIR)/theme_squares.inc \
		--piece-sets-inc-out $(SPRINTER_GENERATED_DIR)/piece_set_palettes.inc

# Mirror rule, not a grouped "&:" target -- see the fixed_layout.h comment above.
$(SPRINTER_THEME_BIN): tools/gen_sprinter_palette.py $(SPRINTER_PALETTE_JSON) | $(SPRINTER_GENERATED_DIR)
	$(PYTHON) tools/gen_sprinter_palette.py --palette $(SPRINTER_PALETTE_JSON) \
		--inc-out $(SPRINTER_PALETTE_INC) --theme-bin-out $(SPRINTER_THEME_BIN) \
		--themes-inc-out $(SPRINTER_GENERATED_DIR)/theme_squares.inc \
		--piece-sets-inc-out $(SPRINTER_GENERATED_DIR)/piece_set_palettes.inc

# Keep the Sprinter release number independent of the root VERSION.
$(SPRINTER_VERSION_INC): tools/gen_sprinter_version.py $(SPRINTER_VERSION_FILE) | $(SPRINTER_GENERATED_DIR)
	$(PYTHON) tools/gen_sprinter_version.py --version-file $(SPRINTER_VERSION_FILE) \
		--inc-out $(SPRINTER_VERSION_INC)

# Same string, z88dk-z80asm dialect, for the ABOUT overlay's caption (the
# overlays under asm/sprinter/zcc are not assembled by sjasmplus).
SPRINTER_VERSION_INC_Z80ASM := $(SPRINTER_GENERATED_DIR)/sprinter_version_z80asm.asm

$(SPRINTER_VERSION_INC_Z80ASM): tools/gen_sprinter_version.py $(SPRINTER_VERSION_FILE) | $(SPRINTER_GENERATED_DIR)
	$(PYTHON) tools/gen_sprinter_version.py --version-file $(SPRINTER_VERSION_FILE) \
		--mode z80asm --inc-out $(SPRINTER_VERSION_INC_Z80ASM)

$(SPRINTER_LOADER_BIN): $(SPRINTER_ASM_DIR)/preload_loader.asm $(SPRINTER_ASM_DIR)/dss.inc \
                        $(SPRINTER_ASM_DIR)/manifest.inc $(SPRINTER_ASM_DIR)/hdr.inc \
                        $(SPRINTER_LAYOUT_INC) $(SPRINTER_BUILD_DIR)/boot_gate.bin | $(SPRINTER_BUILD_DIR)
	$(SJASMPLUS) --nologo --fullpath $(SJASMPLUS_INCLUDES) \
		--raw=$(SPRINTER_LOADER_BIN) --sym=$(SPRINTER_BUILD_DIR)/preload_loader.sym $(SPRINTER_ASM_DIR)/preload_loader.asm

SPRINTER_UI_ASSETS_DEPS := tools/build_sprinter_ui_assets.py $(SPRINTER_PALETTE_JSON) \
                           $(SPRINTER_LOGO_PNG) $(SPRINTER_TITLE_LOGO_PNG) \
                           $(SPRINTER_MARKER_DOT_PNG) $(SPRINTER_MARKER_RING_PNG) \
                           $(SPRINTER_FRAME_CURSOR_PNG) $(SPRINTER_FRAME_SELECT_PNG)

$(SPRINTER_UI_ASSETS_BIN): $(SPRINTER_UI_ASSETS_DEPS) | $(SPRINTER_BUILD_DIR)
	$(PYTHON) tools/build_sprinter_ui_assets.py \
		--title-logo $(SPRINTER_TITLE_LOGO_PNG) \
		--logo $(SPRINTER_LOGO_PNG) --marker-dot $(SPRINTER_MARKER_DOT_PNG) \
		--marker-ring $(SPRINTER_MARKER_RING_PNG) \
		--frame-cursor $(SPRINTER_FRAME_CURSOR_PNG) \
		--frame-select $(SPRINTER_FRAME_SELECT_PNG) --palette $(SPRINTER_PALETTE_JSON) \
		--output $(SPRINTER_UI_ASSETS_BIN) --manifest-out $(SPRINTER_UI_ASSETS_MANIFEST)

# Mirror rule, not a grouped "&:" target -- see the fixed_layout.h comment above.
$(SPRINTER_UI_ASSETS_MANIFEST): $(SPRINTER_UI_ASSETS_DEPS) | $(SPRINTER_BUILD_DIR)
	$(PYTHON) tools/build_sprinter_ui_assets.py \
		--title-logo $(SPRINTER_TITLE_LOGO_PNG) \
		--logo $(SPRINTER_LOGO_PNG) --marker-dot $(SPRINTER_MARKER_DOT_PNG) \
		--marker-ring $(SPRINTER_MARKER_RING_PNG) \
		--frame-cursor $(SPRINTER_FRAME_CURSOR_PNG) \
		--frame-select $(SPRINTER_FRAME_SELECT_PNG) --palette $(SPRINTER_PALETTE_JSON) \
		--output $(SPRINTER_UI_ASSETS_BIN) --manifest-out $(SPRINTER_UI_ASSETS_MANIFEST)

$(SPRINTER_ASSETS_PAGE): tools/make_sprinter_assets_page.py extern/sprinter-libs/afnt640/font.bin \
                         $(SPRINTER_OVL_CONTROL_BIN) $(SPRINTER_UI_ASSETS_BIN) \
                         | $(SPRINTER_BUILD_DIR)
	$(PYTHON) tools/make_sprinter_assets_page.py \
		--font-bin extern/sprinter-libs/afnt640/font.bin \
		--overlay-bin $(SPRINTER_OVL_CONTROL_BIN) \
		--ui-bin $(SPRINTER_UI_ASSETS_BIN) \
		--output $(SPRINTER_ASSETS_PAGE)

SPRINTER_PIECE_TILES_DEPS := tools/build_sprinter_piece_tiles.py src/sprinter/render_layout.json tools/gen_sprinter_render_layout.py $(SPRINTER_PALETTE_JSON) \
                             $(SPRINTER_SELECTED_SETS_JSON) $(SPRINTER_PIECE_PNGS) \
                             $(SPRINTER_PIECE_DIRS)

$(SPRINTER_PIECE_PAGE1): $(SPRINTER_PIECE_TILES_DEPS) | $(SPRINTER_BUILD_DIR)
	$(PYTHON) tools/build_sprinter_piece_tiles.py \
		--pieces-root $(SPRINTER_PIECES_ROOT) --sets-json $(SPRINTER_SELECTED_SETS_JSON) \
		--palette $(SPRINTER_PALETTE_JSON) \
		--page1-out $(SPRINTER_PIECE_PAGE1) --page2-out $(SPRINTER_PIECE_PAGE2) \
		--page3-out $(SPRINTER_PIECE_PAGE3) --page4-out $(SPRINTER_PIECE_PAGE4) \
		--locations-inc-out $(SPRINTER_GENERATED_DIR)/piece_locations.inc \
		--manifest-out $(SPRINTER_PIECE_TILES_MANIFEST) --preview-dir $(SPRINTER_BUILD_DIR)/preview

# Mirror rules, not a grouped "&:" target -- see the fixed_layout.h comment
# above (macOS ships GNU make 3.81, no grouped-target support).
$(SPRINTER_PIECE_PAGE2) $(SPRINTER_PIECE_PAGE3) $(SPRINTER_PIECE_PAGE4): $(SPRINTER_PIECE_TILES_DEPS) | $(SPRINTER_BUILD_DIR)
	$(PYTHON) tools/build_sprinter_piece_tiles.py \
		--pieces-root $(SPRINTER_PIECES_ROOT) --sets-json $(SPRINTER_SELECTED_SETS_JSON) \
		--palette $(SPRINTER_PALETTE_JSON) \
		--page1-out $(SPRINTER_PIECE_PAGE1) --page2-out $(SPRINTER_PIECE_PAGE2) \
		--page3-out $(SPRINTER_PIECE_PAGE3) --page4-out $(SPRINTER_PIECE_PAGE4) \
		--locations-inc-out $(SPRINTER_GENERATED_DIR)/piece_locations.inc \
		--manifest-out $(SPRINTER_PIECE_TILES_MANIFEST) --preview-dir $(SPRINTER_BUILD_DIR)/preview

$(SPRINTER_PIECE_TILES_MANIFEST) $(SPRINTER_GENERATED_DIR)/piece_locations.inc: $(SPRINTER_PIECE_TILES_DEPS) | $(SPRINTER_BUILD_DIR)
	$(PYTHON) tools/build_sprinter_piece_tiles.py \
		--pieces-root $(SPRINTER_PIECES_ROOT) --sets-json $(SPRINTER_SELECTED_SETS_JSON) \
		--palette $(SPRINTER_PALETTE_JSON) \
		--page1-out $(SPRINTER_PIECE_PAGE1) --page2-out $(SPRINTER_PIECE_PAGE2) \
		--page3-out $(SPRINTER_PIECE_PAGE3) --page4-out $(SPRINTER_PIECE_PAGE4) \
		--locations-inc-out $(SPRINTER_GENERATED_DIR)/piece_locations.inc \
		--manifest-out $(SPRINTER_PIECE_TILES_MANIFEST) --preview-dir $(SPRINTER_BUILD_DIR)/preview

# About artwork. Mirror rules again, one per output, for the same GNU make
# 3.81 reason the piece-tile rules above spell out (no grouped targets).
$(SPRINTER_ABOUT_PAGE0): $(SPRINTER_ABOUT_DEPS) | $(SPRINTER_BUILD_DIR) $(SPRINTER_GENERATED_DIR)
	$(SPRINTER_ABOUT_BUILD)

$(SPRINTER_ABOUT_PAGE1): $(SPRINTER_ABOUT_DEPS) | $(SPRINTER_BUILD_DIR) $(SPRINTER_GENERATED_DIR)
	$(SPRINTER_ABOUT_BUILD)

$(SPRINTER_ABOUT_PAGE2): $(SPRINTER_ABOUT_DEPS) | $(SPRINTER_BUILD_DIR) $(SPRINTER_GENERATED_DIR)
	$(SPRINTER_ABOUT_BUILD)

$(SPRINTER_ABOUT_PAGE3): $(SPRINTER_ABOUT_DEPS) | $(SPRINTER_BUILD_DIR) $(SPRINTER_GENERATED_DIR)
	$(SPRINTER_ABOUT_BUILD)

$(SPRINTER_ABOUT_PAL): $(SPRINTER_ABOUT_DEPS) | $(SPRINTER_BUILD_DIR) $(SPRINTER_GENERATED_DIR)
	$(SPRINTER_ABOUT_BUILD)

$(SPRINTER_ABOUT_PAL_INC): $(SPRINTER_ABOUT_DEPS) | $(SPRINTER_BUILD_DIR) $(SPRINTER_GENERATED_DIR)
	$(SPRINTER_ABOUT_BUILD)

# --- z88dk bridge: trampoline + platform primitives + C image + splice ----
# (plan D1, port.md section 3.10/S5). Three independent builds, agreeing
# only on src/sprinter/fixed_layout.json's fixed anchors; tools/
# make_sprinter_resident.py is where that agreement is actually checked.

SPRINTER_TRAMPOLINE_DEPS := $(SPRINTER_ASM_DIR)/trampoline.asm $(SPRINTER_ASM_DIR)/dss.inc \
                            $(SPRINTER_ASM_DIR)/hdr.inc $(SPRINTER_LAYOUT_INC)

$(SPRINTER_TRAMPOLINE_BIN): $(SPRINTER_TRAMPOLINE_DEPS) | $(SPRINTER_BUILD_DIR)
	$(SJASMPLUS) --nologo --fullpath $(SJASMPLUS_INCLUDES) \
		--raw=$(SPRINTER_TRAMPOLINE_BIN) $(SPRINTER_ASM_DIR)/trampoline.asm

SPRINTER_PLATFORM_PRIMITIVES_DEPS := $(SPRINTER_ASM_DIR)/platform_primitives.asm \
                          $(SPRINTER_ASM_DIR)/im2_s1.asm $(SPRINTER_ASM_DIR)/video.asm \
                          $(SPRINTER_ASM_DIR)/buffers.asm \
                          $(SPRINTER_ASM_DIR)/win0.inc $(SPRINTER_ASM_DIR)/accel.inc \
                          $(SPRINTER_ASM_DIR)/dss.inc \
                          $(SPRINTER_ASM_DIR)/gfx_core.asm $(SPRINTER_ASM_DIR)/text640.asm \
                          $(SPRINTER_ASM_DIR)/net_gate.asm $(SPRINTER_ASM_DIR)/net_gate_tail.asm \
                          $(SPRINTER_ASM_DIR)/console_exit.asm \
                          $(SPRINTER_ASM_DIR)/dss_fileio.asm \
                          extern/unet_libs_asm/include/unetld.asm \
                          extern/unet_libs_asm/extern/core/bindings/asm/unet.inc \
                          $(SPRINTER_ASM_DIR)/hdr.inc $(SPRINTER_LAYOUT_INC) \
                          $(SPRINTER_PALETTE_INC) $(SPRINTER_RENDER_LAYOUT_INC)

$(SPRINTER_PLATFORM_PRIMITIVES_BIN): $(SPRINTER_PLATFORM_PRIMITIVES_DEPS) | $(SPRINTER_BUILD_DIR)
	$(SJASMPLUS) --nologo --fullpath $(SJASMPLUS_INCLUDES) \
		--raw=$(SPRINTER_PLATFORM_PRIMITIVES_BIN) --sym=$(SPRINTER_PLATFORM_PRIMITIVES_SYM) \
		$(SPRINTER_ASM_DIR)/platform_primitives.asm

# Mirror rule, not a grouped "&:" target -- see the fixed_layout.h comment
# above (macOS ships GNU make 3.81, no grouped-target support).
$(SPRINTER_PLATFORM_PRIMITIVES_SYM): $(SPRINTER_PLATFORM_PRIMITIVES_DEPS) | $(SPRINTER_BUILD_DIR)
	$(SJASMPLUS) --nologo --fullpath $(SJASMPLUS_INCLUDES) \
		--raw=$(SPRINTER_PLATFORM_PRIMITIVES_BIN) --sym=$(SPRINTER_PLATFORM_PRIMITIVES_SYM) \
		$(SPRINTER_ASM_DIR)/platform_primitives.asm

$(SPRINTER_PLATFORM_DEFS_ASM): tools/gen_sprinter_platform_defs.py $(SPRINTER_PLATFORM_PRIMITIVES_SYM) \
                               | $(SPRINTER_GENERATED_DIR)
	$(PYTHON) tools/gen_sprinter_platform_defs.py --sym $(SPRINTER_PLATFORM_PRIMITIVES_SYM) \
		--out $(SPRINTER_PLATFORM_DEFS_ASM)

# Define header prerequisites before any of the independent Sprinter C links.
SPRINTER_C_HEADERS := $(wildcard src/*.h src/*/*.h src/*/*/*.h) \
                      $(wildcard $(SPRINTER_COMPAT_DIR)/*/*.h $(SPRINTER_COMPAT_DIR)/*/*/*.h)

# net_frame.c (S7, port.md section 3.7): the fourth splice blob, built
# independently of the resident C image with its own crt0 (net_core_crt0.
# asm) at a fixed ORG (fixed_layout.json's NET_FRAME_C_ADDR) -- same
# three-independent-builds-agreeing-only-on-fixed_layout.json shape as
# trampoline/platform_primitives/resident_c above. Also builds unmodified
# under gcc for tests/sprinter/host/test_net_frame.c (S7 step 2); this
# rule is the zcc/target side only.
#
# Step 3's nc_pump() (compiled in only under -DNETCHESSZX_SPRINTER) calls
# net_gate.asm's ng_c_recv_poll/ng_buf_rx/ng_v_call_* -- real WIN2
# addresses this independent link session has no other way to see, so
# SPRINTER_PLATFORM_DEFS_ASM is linked in here too (defc's only, zero
# bytes contributed), the same generated bridge resident_c.bin already
# uses for the same call surface.
SPRINTER_NET_FRAME_C_DEPS := $(SPRINTER_NET_FRAME_C_SRC) $(SPRINTER_C_HEADERS) \
                             $(SPRINTER_NET_CORE_CRT0) \
                             $(SPRINTER_PLATFORM_DEFS_ASM) $(SPRINTER_LAYOUT_INC)

ifeq ($(wildcard $(SPRINTER_NET_FRAME_C_MAP)),)
.PHONY: sprinter-missing-net-map
$(SPRINTER_NET_FRAME_C_BIN): sprinter-missing-net-map
endif

$(SPRINTER_NET_FRAME_C_BIN): $(SPRINTER_NET_FRAME_C_DEPS) | $(SPRINTER_BUILD_DIR)
	$(ZCC) +pps -clib=default -SO3 -I$(SPRINTER_COMPAT_DIR) -Isrc -I$(SPRINTER_ASM_DIR)/zcc -I$(SPRINTER_GENERATED_DIR) \
		-DNETCHESSZX_SPRINTER -DNETCHESSZX_FIXED_LOW_RAM \
		-pragma-define:CRT_ORG_CODE=$$($(PYTHON) tools/gen_sprinter_layout.py \
			--layout $(SPRINTER_LAYOUT_JSON) --print-symbol NET_FRAME_C_ADDR) \
		-crt0=$(patsubst %.asm,%,$(SPRINTER_NET_CORE_CRT0)) -m \
		-o $(SPRINTER_NET_FRAME_C_BIN) \
		$(SPRINTER_NET_FRAME_C_SRC) $(SPRINTER_PLATFORM_DEFS_ASM)

# Mirror rule, not a grouped "&:" target -- see the fixed_layout.h comment
# above (macOS ships GNU make 3.81, no grouped-target support).
$(SPRINTER_NET_FRAME_C_MAP): $(SPRINTER_NET_FRAME_C_BIN)

SPRINTER_NETFRAME_DEFS_ASM := $(SPRINTER_GENERATED_DIR)/netframe_defs.asm

# The map is a side effect of linking the blob. GNU Make 3.81 can cache its
# old timestamp before that link runs, so depend directly on the binary too.
$(SPRINTER_NETFRAME_DEFS_ASM): tools/gen_sprinter_netframe_defs.py $(SPRINTER_NET_FRAME_C_BIN) $(SPRINTER_NET_FRAME_C_MAP) \
                               | $(SPRINTER_GENERATED_DIR)
	$(PYTHON) tools/gen_sprinter_netframe_defs.py --map $(SPRINTER_NET_FRAME_C_MAP) \
		--out $(SPRINTER_NETFRAME_DEFS_ASM)

sprinter-netframe-defs-check: tools/gen_sprinter_netframe_defs.py
	$(PYTHON) tools/gen_sprinter_netframe_defs.py --self-test

# sccz80 emits wrong code for a conditional expression whose condition
# contains && or || -- the result is computed into HL and then tested in the
# carry flag, so the false branch always wins. Silent at every other gate;
# it cost three MAME rounds in S8 step 8 before it was found (a successful
# MQTT CONNECT reported as a failed send). This recompiles every Sprinter C
# source with the real build's flags and rejects the emitted shape.
# ZX/Next are SDCC and unaffected -- this gate is Sprinter-only by design.
.PHONY: sprinter-sccz80-codegen-check
sprinter-sccz80-codegen-check: tools/check_sccz80_codegen.py $(SPRINTER_LAYOUT_H) $(SPRINTER_PLATFORM_DEFS_ASM)
	$(PYTHON) tools/check_sccz80_codegen.py --self-test
	ZCC=$(ZCC) $(PYTHON) tools/check_sccz80_codegen.py

# WIN3 cold-code page. Same "independent zcc build at a fixed ORG, padded
# to a whole 16 KiB asset page" shape as before, but since S7 step 5 the
# dependency arrow points the OTHER way: this page is built AFTER
# resident_c.bin, not before it.
#
# What made that possible: the WIN1 thunks no longer read this build's
# .map. They call $C000+3*i into the generated entry table below, which the
# crt0 pins to the top of the image, so both halves come from one ordered
# allowlist in tools/gen_sprinter_cold_thunks.py and neither build has to
# see the other's output. That freed the order, and the freed order is what
# lets cold-page code CALL BACK into the resident through
# tools/gen_sprinter_cold_defs.py's defc bridge -- without which the page
# could only ever hold leaf code (gui.c calls text.c, the session config
# and the frame/key shims, all resident).
SPRINTER_COLD_THUNKS_ASM := $(SPRINTER_GENERATED_DIR)/cold_thunks.asm
SPRINTER_COLD_ENTRY_TABLE := $(SPRINTER_GENERATED_DIR)/cold_entry_table.inc
SPRINTER_COLD_DEFS_ASM := $(SPRINTER_GENERATED_DIR)/cold_defs.asm

# Both halves of the boundary, from the same allowlist and neither from a
# .map -- that is the whole point (see above).
$(SPRINTER_COLD_THUNKS_ASM): tools/gen_sprinter_cold_thunks.py \
                             | $(SPRINTER_GENERATED_DIR)
	$(PYTHON) tools/gen_sprinter_cold_thunks.py --mode thunks \
		--out $(SPRINTER_COLD_THUNKS_ASM)

$(SPRINTER_COLD_ENTRY_TABLE): tools/gen_sprinter_cold_thunks.py \
                              | $(SPRINTER_GENERATED_DIR)
	$(PYTHON) tools/gen_sprinter_cold_thunks.py --mode entry-table \
		--out $(SPRINTER_COLD_ENTRY_TABLE)

# Depends on the resident .bin, NOT the .map. The .map is written as a side
# effect of the resident link and its own rule carries no recipe, and with
# that shape GNU make 3.81 decided this target was up to date while the map
# under it had moved -- so the cold page kept calling WIN1 addresses from a
# previous layout. That is not a theoretical race: on 2026-08-15 it shipped
# a build in which 42 of these 78 bridge symbols pointed at the wrong
# resident address, including spectrum_net_join_ui, which is exactly why
# the network screen "worked before and then stopped". The .bin has a real
# recipe and a real timestamp; sprinter-cold-defs-check below is the belt
# to this braces.
$(SPRINTER_COLD_DEFS_ASM): tools/gen_sprinter_cold_defs.py $(SPRINTER_RESIDENT_C_BIN) \
                           | $(SPRINTER_GENERATED_DIR)
	$(PYTHON) tools/gen_sprinter_cold_defs.py --map $(SPRINTER_RESIDENT_C_MAP) \
		--out $(SPRINTER_COLD_DEFS_ASM)

# The verify step is part of this recipe, not a separate target: it reads
# the .map this very link just produced and fails the build if the entry
# table did not land where the already-linked WIN1 stubs call.
$(SPRINTER_COLD_IMAGE_BIN): $(SPRINTER_COLD_PAGE_SRC) $(SPRINTER_C_HEADERS) \
                            $(SPRINTER_COLD_PAGE_CRT0) \
                            $(SPRINTER_COLD_ENTRY_TABLE) $(SPRINTER_COLD_DEFS_ASM) \
                            $(SPRINTER_PLATFORM_DEFS_ASM) $(SPRINTER_NETFRAME_DEFS_ASM) \
                            $(SPRINTER_LAYOUT_INC) \
                            | $(SPRINTER_BUILD_DIR)
	$(ZCC) +pps -clib=default -SO3 -I$(SPRINTER_COMPAT_DIR) -Isrc -I$(SPRINTER_ASM_DIR)/zcc -I$(SPRINTER_GENERATED_DIR) \
		-Ca-I$(SPRINTER_GENERATED_DIR) \
		-DNETCHESSZX_SPRINTER -DNETCHESSZX_FIXED_LOW_RAM \
		-pragma-define:CRT_ORG_CODE=$(SPRINTER_COLD_PAGE_ORG) \
		-crt0=$(patsubst %.asm,%,$(SPRINTER_COLD_PAGE_CRT0)) -m \
		-o $(SPRINTER_COLD_IMAGE_BIN) \
		$(SPRINTER_COLD_PAGE_SRC) $(SPRINTER_PLATFORM_DEFS_ASM) \
		$(SPRINTER_NETFRAME_DEFS_ASM) $(SPRINTER_COLD_DEFS_ASM)
	$(PYTHON) tools/gen_sprinter_cold_thunks.py --mode verify \
		--map $(SPRINTER_COLD_IMAGE_MAP)

# Mirror rule, not a grouped "&:" target -- see the fixed_layout.h comment
# above (macOS ships GNU make 3.81, no grouped-target support).
$(SPRINTER_COLD_IMAGE_MAP): $(SPRINTER_COLD_IMAGE_BIN)

$(SPRINTER_COLD_WIN3_PAGE): tools/make_sprinter_cold_page.py $(SPRINTER_COLD_IMAGE_BIN) \
                            | $(SPRINTER_BUILD_DIR)
	$(PYTHON) tools/make_sprinter_cold_page.py --image $(SPRINTER_COLD_IMAGE_BIN) \
		--output $(SPRINTER_COLD_WIN3_PAGE)

# The last line is not a self-test: it checks the ARTEFACTS. The cold page
# calls WIN1 by absolute address, so a bridge generated from a stale
# resident_c.map makes the page jump into the middle of whatever moved --
# a silent wrong jump, never a link error. That shipped on 2026-08-15 with
# 42 of 78 symbols wrong (see gen_sprinter_cold_defs.py's verify()).
sprinter-cold-page-check: tools/gen_sprinter_cold_thunks.py tools/gen_sprinter_cold_defs.py \
                          tools/make_sprinter_cold_page.py $(SPRINTER_COLD_IMAGE_BIN)
	$(PYTHON) tools/gen_sprinter_cold_thunks.py --self-test
	$(PYTHON) tools/gen_sprinter_cold_defs.py --self-test
	$(PYTHON) tools/make_sprinter_cold_page.py --self-test
	$(PYTHON) tools/gen_sprinter_cold_defs.py --verify $(SPRINTER_COLD_DEFS_ASM) \
		--map $(SPRINTER_RESIDENT_C_MAP)

# game_protocol.c/mqtt_session_protocol.c (plan D7): portable common/
# protocol source, no platform #ifdef of its own. Linked into the resident
# once here rather than duplicated per-overlay -- control_ovl.c (CONTROL,
# SPECTRUM_OVL_CONTROL=14u) calls netchess_after_prefix/
# netchess_mqtt_session_parse_u16_token and references the NETCHESS_PROTO_*
# string constants; every future overlay that touches the wire protocol
# needs the same functions. SPRINTER_OVERLAY_DEFS_ASM (below) is what lets
# overlay C sources EXTERN this resident copy instead of re-linking it.
SPRINTER_RESIDENT_C_SRC := src/sprinter/main.c asm/sprinter/zcc/setup_isa.asm asm/sprinter/zcc/stj_stage.asm \
                           src/sprinter/gui_log_sprinter.c \
                           $(SPRINTER_COMPAT_DIR)/common/protocol/game_protocol_extra.c \
                           $(SPRINTER_COMPAT_DIR)/spectrum/board/board.c \
                           $(SPRINTER_COMPAT_DIR)/common/chess/move_coords.c \
                           $(SPRINTER_COMPAT_DIR)/spectrum/restore/restore.c \
                           $(SPRINTER_COMPAT_DIR)/spectrum/fileui/fileui.c \
                           $(SPRINTER_COMPAT_DIR)/spectrum/config/session.c \
                           src/sprinter/session_classify_sprinter.c \
                           $(SPRINTER_COMPAT_DIR)/spectrum/session/event.c \
                           $(SPRINTER_COMPAT_DIR)/spectrum/session/ping.c \
                           $(SPRINTER_COMPAT_DIR)/spectrum/session/direct.c \
                           $(SPRINTER_COMPAT_DIR)/spectrum/session/outgoing.c \
                           $(SPRINTER_COMPAT_DIR)/spectrum/session/poll.c \
                           $(SPRINTER_COMPAT_DIR)/spectrum/platform/text.c \
                           $(SPRINTER_COMPAT_DIR)/spectrum/transport/mqtt_min.c \
                           src/sprinter/transport/unet_link.c \
                           $(SPRINTER_COMPAT_DIR)/spectrum/session/mqtt.c \
                           $(SPRINTER_COMPAT_DIR)/spectrum/transport/mqtt_session_wire.c
# game_protocol.c/keepalive_protocol.c/direct_session_protocol.c moved to
# SPRINTER_NET_FRAME_C_SRC above (S8 steps 4/5 relief) -- every resident
# caller (main.c, game_protocol_extra.c, session/{event,poll,ping,direct,
# outgoing}.c) reaches their entry points through the usual netframe_defs.asm
# bridge, not a direct C link. unet_link.c/mqtt_min.c came back here in S8
# step 8a (see SPRINTER_NET_FRAME_C_SRC's own comment) -- unet_link.c reaches
# the WIN2 blob's nc_* through the same bridge in the other direction now.
# session/{ping,direct,outgoing}.c/platform/text.c/config/session.c stay
# resident -- see SPRINTER_NET_FRAME_C_SRC's own comment on why moving
# them too overran that blob's ~4 KiB ceiling.
SPRINTER_RESIDENT_CRT0 := $(SPRINTER_ASM_DIR)/zcc/resident_crt0.asm
SPRINTER_OVERLAY_LOADER_ASM := $(SPRINTER_ASM_DIR)/zcc/overlay_loader_sprinter.asm
SPRINTER_OVERLAY_ATLAS_TABLE_ASM := $(SPRINTER_ASM_DIR)/zcc/overlay_atlas_table_sprinter.asm
# render_core.asm itself is NOT here any more (S7 step 4): it lives in the
# WIN3 cold page above. What the resident links instead is the three
# per-frame bridges too small to be worth a thunk (render_shim.asm) and the
# generated stubs for everything else (cold_thunks.asm).
SPRINTER_RENDER_SHIM_ASM := $(SPRINTER_ASM_DIR)/zcc/render_shim.asm
SPRINTER_RESIDENT_C_MAP := $(SPRINTER_BUILD_DIR)/resident_c.map
SPRINTER_MQTT_BROKER_CONFIG := $(SPRINTER_BUILD_DIR)/mqtt-broker.config

$(SPRINTER_MQTT_BROKER_CONFIG): FORCE | $(SPRINTER_BUILD_DIR)
	@printf '%s\n' '$(MQTT_HOST)' '$(MQTT_PORT)' > "$@.tmp"
	@if cmp -s "$@.tmp" "$@"; then rm -f "$@.tmp"; else mv "$@.tmp" "$@"; fi

# C_IMAGE_ENTRY_ADDR read from the JSON at recipe time (not hand-duplicated)
# so trampoline.asm's JP target and zcc's CRT_ORG_CODE can never drift apart.
$(SPRINTER_RESIDENT_C_BIN): $(SPRINTER_RESIDENT_C_SRC) $(SPRINTER_C_HEADERS) \
                            $(SPRINTER_RESIDENT_CRT0) \
                            $(SPRINTER_OVERLAY_LOADER_ASM) $(SPRINTER_OVERLAY_ATLAS_TABLE_ASM) \
                            $(SPRINTER_RENDER_SHIM_ASM) $(SPRINTER_COLD_THUNKS_ASM) \
                            $(SPRINTER_PLATFORM_DEFS_ASM) $(SPRINTER_NETFRAME_DEFS_ASM) \
                            $(SPRINTER_LAYOUT_JSON) $(SPRINTER_MQTT_BROKER_CONFIG) | $(SPRINTER_BUILD_DIR)
	$(ZCC) +pps -clib=default -SO3 -I$(SPRINTER_COMPAT_DIR) -Isrc -I$(SPRINTER_ASM_DIR)/zcc -I$(SPRINTER_GENERATED_DIR) \
		-DNETCHESSZX_SPRINTER -DNETCHESSZX_FIXED_LOW_RAM \
		-DNETCHESSZX_MQTT_HOST_TOKEN=$(MQTT_HOST) -DNETCHESSZX_MQTT_PORT=$(MQTT_PORT) \
		-pragma-define:CRT_ORG_CODE=$$($(PYTHON) tools/gen_sprinter_layout.py \
			--layout $(SPRINTER_LAYOUT_JSON) --print-symbol C_IMAGE_ENTRY_ADDR) \
		-crt0=$(patsubst %.asm,%,$(SPRINTER_RESIDENT_CRT0)) -m \
		-o $(SPRINTER_RESIDENT_C_BIN) \
		$(SPRINTER_RESIDENT_C_SRC) $(SPRINTER_OVERLAY_LOADER_ASM) \
		$(SPRINTER_RENDER_SHIM_ASM) $(SPRINTER_COLD_THUNKS_ASM) \
		$(SPRINTER_PLATFORM_DEFS_ASM) $(SPRINTER_NETFRAME_DEFS_ASM)

# Mirror rule, not a grouped "&:" target -- see the fixed_layout.h comment
# above (macOS ships GNU make 3.81, no grouped-target support).
$(SPRINTER_RESIDENT_C_MAP): $(SPRINTER_RESIDENT_C_BIN)

SPRINTER_OVERLAY_DEFS_ASM := $(SPRINTER_GENERATED_DIR)/overlay_defs_sprinter.asm

# Same .bin-not-.map dependency, for the same reason (see cold_defs above).
$(SPRINTER_OVERLAY_DEFS_ASM): tools/gen_sprinter_overlay_defs.py $(SPRINTER_RESIDENT_C_BIN) \
                              | $(SPRINTER_GENERATED_DIR)
	$(PYTHON) tools/gen_sprinter_overlay_defs.py --map $(SPRINTER_RESIDENT_C_MAP) \
		--out $(SPRINTER_OVERLAY_DEFS_ASM)

sprinter-overlay-defs-check: tools/gen_sprinter_overlay_defs.py
	$(PYTHON) tools/gen_sprinter_overlay_defs.py --self-test

# CONTROL (SPECTRUM_OVL_CONTROL=14u, plan D7): first real overlay ported to
# Sprinter, same $(SPRINTER_COMPAT_DIR)/spectrum/overlay/control_ovl.c ZX links, proving the
# zcc+z80asm overlay pipeline end to end (D3's lowram_map.h
# NETCHESSZX_SPRINTER branch gets its first real consumer here). Embedded
# in the assets page at the same slot (36-43) the S3-successor proof
# payload (overlay_probe_sprinter.asm, retired) used to hold, and wired
# into overlay_atlas_table_sprinter.asm's real (now dense, 15-entry) atlas
# at id 14. Ids 0-13 stay unported placeholders -- those overlays need
# render_core (RULES/BOARD/GUI_LOG/STATUS/INPUT_EDIT, substep 3) or are out
# of S5's scope entirely (S6/S7/S8/S9); the current assets page has room
# for exactly one 2 KiB overlay slot, so a real subset atlas beyond this
# one entry needs its own page(s) first, the same way piece_page1/
# piece_page2 already give bench/piece tiles a second and third WIN0 page
# -- that allocation is a separate decision, deferred (port.md).
SPRINTER_OVL_CONTROL_ENTRY_ASM := $(SPRINTER_ASM_DIR)/zcc/entry_control_sprinter.asm
SPRINTER_OVL_CFLAGS := -clib=default -SO3 -I$(SPRINTER_COMPAT_DIR) -Isrc -I$(SPRINTER_GENERATED_DIR) \
                       -DNETCHESSZX_SPRINTER -DNETCHESSZX_FIXED_LOW_RAM

# zcc's own link driver pulls the z88dk clib archive (l_gint/l_eq/... runtime
# helpers -clib=default's codegen calls for generic comparisons, and which
# actually live in the crt0 archive, not the platform clib) in
# automatically; a raw z80asm -r link like this one and ZX's overlay link
# (asm/overlay/*/entry_*.asm) bypasses that driver, so both archives have to
# be named explicitly. Derived from the zcc binary's own location, not
# $ZCCCFG (may be unset in CI), matching how it actually resolves per `zcc -v`.
SPRINTER_Z88DK_ROOT := $(patsubst %/bin/,%,$(dir $(shell command -v $(ZCC))))
SPRINTER_OVL_LIBDIRS := -L$(SPRINTER_Z88DK_ROOT)/lib/clibs

$(SPRINTER_OVL_CONTROL_BIN): $(SPRINTER_OVL_CONTROL_ENTRY_ASM) $(SPRINTER_COMPAT_DIR)/spectrum/overlay/control_ovl.c \
                             $(SPRINTER_C_HEADERS) \
                             $(SPRINTER_OVERLAY_DEFS_ASM) $(SPRINTER_LAYOUT_H) \
                             $(SPRINTER_LAYOUT_JSON) | $(SPRINTER_BUILD_DIR)
	$(ZCC) +pps $(SPRINTER_OVL_CFLAGS) -c $(SPRINTER_COMPAT_DIR)/spectrum/overlay/control_ovl.c \
		-o $(SPRINTER_BUILD_DIR)/control_ovl.o
	$(Z80ASM) $(SPRINTER_OVL_CONTROL_ENTRY_ASM)
	$(Z80ASM) $(SPRINTER_OVERLAY_DEFS_ASM)
	$(Z80ASM) -b -r$$($(PYTHON) tools/gen_sprinter_layout.py --layout $(SPRINTER_LAYOUT_JSON) \
			--print-symbol OVL_SLOT_ADDR) \
		-o=$(SPRINTER_OVL_CONTROL_BIN) $(SPRINTER_OVL_LIBDIRS) -lpps_clib -lz80_crt0 \
		$(SPRINTER_ASM_DIR)/zcc/entry_control_sprinter.o $(SPRINTER_BUILD_DIR)/control_ovl.o \
		$(SPRINTER_GENERATED_DIR)/overlay_defs_sprinter.o
	rm -f $(SPRINTER_ASM_DIR)/zcc/entry_control_sprinter.o $(SPRINTER_GENERATED_DIR)/overlay_defs_sprinter.o

sprinter-overlay-control-check: $(SPRINTER_OVL_CONTROL_BIN) tests/tools/test_sprinter_overlay_control.py
	$(PYTHON) tests/tools/test_sprinter_overlay_control.py

# RULES (SPECTRUM_OVL_RULES=0u, plan D7, S5 substep 3b): entries 0/1 only
# (play/check) -- rules_stub_sprinter.asm's own header explains why hints
# (2/3) are not ported yet. Pure Z80, no C and no resident-symbol
# dependency (unlike BOARD below), so this link needs platform_defs.asm
# (for LOWRAM_OVERLAY_SCRATCH_ADDR) but neither overlay_defs_sprinter.asm
# nor the clib/crt0 archives CONTROL/BOARD need for their C code. Linked at
# WIN3 slot 0 (#C000) and mapped, not copied -- plan D7-bis, see
# tools/make_sprinter_overlay_page.py and the atlas table's own header.
SPRINTER_OVL_RULES_ENTRY_ASM := $(SPRINTER_ASM_DIR)/zcc/entry_rules_sprinter.asm
SPRINTER_OVL_RULES_STUB_ASM := $(SPRINTER_ASM_DIR)/zcc/rules_stub_sprinter.asm

$(SPRINTER_OVL_RULES_BIN): $(SPRINTER_OVL_RULES_ENTRY_ASM) $(SPRINTER_OVL_RULES_STUB_ASM) \
                           $(SPRINTER_PLATFORM_DEFS_ASM) $(SPRINTER_LAYOUT_H) \
                           $(SPRINTER_LAYOUT_JSON) $(SPRINTER_OVERLAY_PAGE_TOOL) | $(SPRINTER_BUILD_DIR)
	$(Z80ASM) $(SPRINTER_OVL_RULES_ENTRY_ASM)
	$(Z80ASM) $(SPRINTER_OVL_RULES_STUB_ASM)
	$(Z80ASM) $(SPRINTER_PLATFORM_DEFS_ASM)
	$(Z80ASM) -b -r$$($(PYTHON) tools/make_sprinter_overlay_page.py --print-org RULES) \
		-o=$(SPRINTER_OVL_RULES_BIN) \
		$(SPRINTER_ASM_DIR)/zcc/entry_rules_sprinter.o $(SPRINTER_ASM_DIR)/zcc/rules_stub_sprinter.o \
		$(SPRINTER_GENERATED_DIR)/platform_defs.o
	rm -f $(SPRINTER_ASM_DIR)/zcc/entry_rules_sprinter.o $(SPRINTER_ASM_DIR)/zcc/rules_stub_sprinter.o \
		$(SPRINTER_GENERATED_DIR)/platform_defs.o

sprinter-overlay-rules-check: $(SPRINTER_OVL_RULES_BIN)

# BOARD (SPECTRUM_OVL_BOARD=1u, plan D7, S5 substep 3b): all four entries.
# $(SPRINTER_COMPAT_DIR)/spectrum/overlay/board_apply_ovl.c is untouched, shared byte-for-byte
# with ZX/Next; board_helpers_sprinter.c replaces asm/overlay/board/
# helpers.asm (SDCC/IY-only stack ABI, incompatible with Sprinter's classic
# z88dk C -- see that file's own header). Needs overlay_defs_sprinter.asm
# for _side_to_move/_castle_rights/_ep_square (board.c resident globals,
# now linked into the resident -- SPRINTER_RESIDENT_C_SRC above),
# platform_defs.asm for LOWRAM_CHESS_BOARD_ADDR (entry_board_sprinter.asm's
# hand-ported snapshot-save routine), and the clib/crt0 archives (its C
# code needs the runtime helpers CONTROL's own comment on
# SPRINTER_OVL_LIBDIRS explains).
SPRINTER_OVL_BOARD_ENTRY_ASM := $(SPRINTER_ASM_DIR)/zcc/entry_board_sprinter.asm
SPRINTER_OVL_BOARD_HELPERS_C := $(SPRINTER_ASM_DIR)/zcc/board_helpers_sprinter.c

$(SPRINTER_OVL_BOARD_BIN): $(SPRINTER_OVL_BOARD_ENTRY_ASM) $(SPRINTER_COMPAT_DIR)/spectrum/overlay/board_apply_ovl.c \
                           $(SPRINTER_C_HEADERS) \
                           $(SPRINTER_OVL_BOARD_HELPERS_C) $(SPRINTER_OVERLAY_DEFS_ASM) \
                           $(SPRINTER_PLATFORM_DEFS_ASM) \
                           $(SPRINTER_LAYOUT_H) $(SPRINTER_LAYOUT_JSON) $(SPRINTER_OVERLAY_PAGE_TOOL) \
                           | $(SPRINTER_BUILD_DIR)
	$(ZCC) +pps $(SPRINTER_OVL_CFLAGS) -c $(SPRINTER_COMPAT_DIR)/spectrum/overlay/board_apply_ovl.c \
		-o $(SPRINTER_BUILD_DIR)/board_apply_ovl.o
	$(ZCC) +pps $(SPRINTER_OVL_CFLAGS) -c $(SPRINTER_OVL_BOARD_HELPERS_C) \
		-o $(SPRINTER_BUILD_DIR)/board_helpers_sprinter.o
	$(Z80ASM) $(SPRINTER_OVL_BOARD_ENTRY_ASM)
	$(Z80ASM) $(SPRINTER_OVERLAY_DEFS_ASM)
	$(Z80ASM) $(SPRINTER_PLATFORM_DEFS_ASM)
	$(Z80ASM) -b -r$$($(PYTHON) tools/make_sprinter_overlay_page.py --print-org BOARD) \
		-o=$(SPRINTER_OVL_BOARD_BIN) $(SPRINTER_OVL_LIBDIRS) -lpps_clib -lz80_crt0 \
		$(SPRINTER_ASM_DIR)/zcc/entry_board_sprinter.o $(SPRINTER_BUILD_DIR)/board_apply_ovl.o \
		$(SPRINTER_BUILD_DIR)/board_helpers_sprinter.o \
		$(SPRINTER_GENERATED_DIR)/overlay_defs_sprinter.o \
		$(SPRINTER_GENERATED_DIR)/platform_defs.o
	rm -f $(SPRINTER_ASM_DIR)/zcc/entry_board_sprinter.o $(SPRINTER_GENERATED_DIR)/overlay_defs_sprinter.o \
		$(SPRINTER_GENERATED_DIR)/platform_defs.o

sprinter-overlay-board-check: $(SPRINTER_OVL_BOARD_BIN)

# RESTORE (SPECTRUM_OVL_RESTORE=11u, S6 plan step 3): both entries.
# $(SPRINTER_COMPAT_DIR)/spectrum/overlay/restore_ovl.c is the same source ZX links, byte-for-
# byte unchanged (a pure b64+CRC codec, no I/O, no platform ifdef, no
# resident-symbol or platform_core dependency at all) -- overlay_defs_
# sprinter.asm/platform_defs.asm are linked anyway for consistency with
# every other overlay bin (defc constants cost zero bytes, S5's own
# precedent for CONTROL).
SPRINTER_OVL_RESTORE_ENTRY_ASM := $(SPRINTER_ASM_DIR)/zcc/entry_restore_sprinter.asm

$(SPRINTER_OVL_RESTORE_BIN): $(SPRINTER_OVL_RESTORE_ENTRY_ASM) $(SPRINTER_COMPAT_DIR)/spectrum/overlay/restore_ovl.c \
                             $(SPRINTER_C_HEADERS) \
                             $(SPRINTER_OVERLAY_DEFS_ASM) $(SPRINTER_PLATFORM_DEFS_ASM) \
                             $(SPRINTER_LAYOUT_H) $(SPRINTER_LAYOUT_JSON) $(SPRINTER_OVERLAY_PAGE_TOOL) \
                             | $(SPRINTER_BUILD_DIR)
	$(ZCC) +pps $(SPRINTER_OVL_CFLAGS) -c $(SPRINTER_COMPAT_DIR)/spectrum/overlay/restore_ovl.c \
		-o $(SPRINTER_BUILD_DIR)/restore_ovl.o
	$(Z80ASM) $(SPRINTER_OVL_RESTORE_ENTRY_ASM)
	$(Z80ASM) $(SPRINTER_OVERLAY_DEFS_ASM)
	$(Z80ASM) $(SPRINTER_PLATFORM_DEFS_ASM)
	$(Z80ASM) -b -r$$($(PYTHON) tools/make_sprinter_overlay_page.py --print-org RESTORE) \
		-o=$(SPRINTER_OVL_RESTORE_BIN) $(SPRINTER_OVL_LIBDIRS) -lpps_clib -lz80_crt0 \
		$(SPRINTER_ASM_DIR)/zcc/entry_restore_sprinter.o $(SPRINTER_BUILD_DIR)/restore_ovl.o \
		$(SPRINTER_GENERATED_DIR)/overlay_defs_sprinter.o \
		$(SPRINTER_GENERATED_DIR)/platform_defs.o
	rm -f $(SPRINTER_ASM_DIR)/zcc/entry_restore_sprinter.o $(SPRINTER_GENERATED_DIR)/overlay_defs_sprinter.o \
		$(SPRINTER_GENERATED_DIR)/platform_defs.o

sprinter-overlay-restore-check: $(SPRINTER_OVL_RESTORE_BIN)

# FILEUI (SPECTRUM_OVL_FILEUI=13u, S6 plan step 4): both entries.
# $(SPRINTER_COMPAT_DIR)/spectrum/overlay/fileui_ovl.c is the same source ZX links (one
# ifdef'd line, its own fileui_dir -> spectrum_platform_save_dir()
# branch); needs platform_defs.asm for the esx_* bridge (directory scan)
# and the clib/crt0 archives (CONTROL's own comment on SPRINTER_OVL_LIBDIRS
# explains why).
SPRINTER_OVL_FILEUI_ENTRY_ASM := $(SPRINTER_ASM_DIR)/zcc/entry_fileui_sprinter.asm

$(SPRINTER_OVL_FILEUI_BIN): $(SPRINTER_OVL_FILEUI_ENTRY_ASM) $(SPRINTER_COMPAT_DIR)/spectrum/overlay/fileui_ovl.c \
                            $(SPRINTER_C_HEADERS) \
                            $(SPRINTER_OVERLAY_DEFS_ASM) $(SPRINTER_PLATFORM_DEFS_ASM) \
                            $(SPRINTER_LAYOUT_H) $(SPRINTER_LAYOUT_JSON) $(SPRINTER_OVERLAY_PAGE_TOOL) \
                            | $(SPRINTER_BUILD_DIR)
	$(ZCC) +pps $(SPRINTER_OVL_CFLAGS) -c $(SPRINTER_COMPAT_DIR)/spectrum/overlay/fileui_ovl.c \
		-o $(SPRINTER_BUILD_DIR)/fileui_ovl.o
	$(Z80ASM) $(SPRINTER_OVL_FILEUI_ENTRY_ASM)
	$(Z80ASM) $(SPRINTER_OVERLAY_DEFS_ASM)
	$(Z80ASM) $(SPRINTER_PLATFORM_DEFS_ASM)
	$(Z80ASM) -b -r$$($(PYTHON) tools/make_sprinter_overlay_page.py --print-org FILEUI) \
		-o=$(SPRINTER_OVL_FILEUI_BIN) $(SPRINTER_OVL_LIBDIRS) -lpps_clib -lz80_crt0 \
		$(SPRINTER_ASM_DIR)/zcc/entry_fileui_sprinter.o $(SPRINTER_BUILD_DIR)/fileui_ovl.o \
		$(SPRINTER_GENERATED_DIR)/overlay_defs_sprinter.o \
		$(SPRINTER_GENERATED_DIR)/platform_defs.o
	rm -f $(SPRINTER_ASM_DIR)/zcc/entry_fileui_sprinter.o $(SPRINTER_GENERATED_DIR)/overlay_defs_sprinter.o \
		$(SPRINTER_GENERATED_DIR)/platform_defs.o

sprinter-overlay-fileui-check: $(SPRINTER_OVL_FILEUI_BIN)

# NET (SPECTRUM_OVL_NET_CONNECT=3u, S8 steps 8b/8d): five entries -- the
# MQTT connect lifecycle (src/sprinter/net_mqtt_ui_sprinter.c) plus the
# DIRECT-join/config screen moved here from the WIN3 cold page
# (src/sprinter/net_ui_sprinter.c). Lives on WIN3 overlay PAGE 2 (--page 2
# below), not page 1 -- see tools/make_sprinter_overlay_page.py's own
# header for why. Needs overlay_defs_sprinter.asm (net_ui_sprinter.c
# reaches spectrum_render_fileui_frame/spectrum_render_ikkle_at through it,
# the same bridge FILEUI uses; net_mqtt_ui_sprinter.c's CONNACK/SUBACK wait
# reaches the WIN2 blob's nc_mqtt_* reassembler through this SAME file --
# resident_c.bin already links netframe_defs.asm directly, so its PUBLIC
# nc_mqtt_* defc's appear in resident_c.map too, exactly like spectrum_net_
# background_drain's own entry above; linking netframe_defs.asm into THIS
# overlay as well, instead, would duplicate-define every game_protocol.c
# string constant both files bridge) and platform_defs.asm (ng_*/
# frame_wait/key_poll, net_gate.asm/im2_s1.asm), plus the clib/crt0
# archives (CONTROL's own comment on SPRINTER_OVL_LIBDIRS explains why).
SPRINTER_OVL_NET_ENTRY_ASM := $(SPRINTER_ASM_DIR)/zcc/entry_net_sprinter.asm

$(SPRINTER_OVL_NET_BIN): Makefile $(SPRINTER_OVL_NET_ENTRY_ASM) asm/sprinter/zcc/direct_host.asm src/sprinter/net_ui_sprinter.c \
                         src/sprinter/net_mqtt_ui_sprinter.c \
                         src/sprinter/net_ui_fields.c $(SPRINTER_C_HEADERS) \
                         $(SPRINTER_OVERLAY_DEFS_ASM) $(SPRINTER_PLATFORM_DEFS_ASM) \
                         $(SPRINTER_LAYOUT_H) $(SPRINTER_LAYOUT_JSON) $(SPRINTER_OVERLAY_PAGE_TOOL) \
                         | $(SPRINTER_BUILD_DIR)
	$(ZCC) +pps $(SPRINTER_OVL_CFLAGS) -DNETCHESSZX_PORT=$(PORT) -c src/sprinter/net_ui_sprinter.c \
		-o $(SPRINTER_BUILD_DIR)/net_ui_sprinter.o
	$(ZCC) +pps $(SPRINTER_OVL_CFLAGS) -c src/sprinter/net_mqtt_ui_sprinter.c \
		-o $(SPRINTER_BUILD_DIR)/net_mqtt_ui_sprinter.o
	$(ZCC) +pps $(SPRINTER_OVL_CFLAGS) -c src/sprinter/net_ui_fields.c \
		-o $(SPRINTER_BUILD_DIR)/net_ui_fields.o
	$(Z80ASM) asm/sprinter/zcc/direct_host.asm
	$(Z80ASM) $(SPRINTER_OVL_NET_ENTRY_ASM)
	$(Z80ASM) $(SPRINTER_OVERLAY_DEFS_ASM)
	$(Z80ASM) $(SPRINTER_PLATFORM_DEFS_ASM)
	$(Z80ASM) -b -m -r$$($(PYTHON) tools/make_sprinter_overlay_page.py --print-org NET) \
		-o=$(SPRINTER_OVL_NET_BIN) $(SPRINTER_OVL_LIBDIRS) -lpps_clib -lz80_crt0 \
		$(SPRINTER_ASM_DIR)/zcc/entry_net_sprinter.o $(SPRINTER_ASM_DIR)/zcc/direct_host.o $(SPRINTER_BUILD_DIR)/net_ui_sprinter.o \
		$(SPRINTER_BUILD_DIR)/net_mqtt_ui_sprinter.o $(SPRINTER_BUILD_DIR)/net_ui_fields.o \
		$(SPRINTER_GENERATED_DIR)/overlay_defs_sprinter.o \
		$(SPRINTER_GENERATED_DIR)/platform_defs.o
	rm -f $(SPRINTER_ASM_DIR)/zcc/entry_net_sprinter.o $(SPRINTER_GENERATED_DIR)/overlay_defs_sprinter.o \
		$(SPRINTER_GENERATED_DIR)/platform_defs.o

sprinter-overlay-net-check: $(SPRINTER_OVL_NET_BIN)
	$(PYTHON) tools/check_sprinter_host_overlay.py --map $(SPRINTER_BUILD_DIR)/overlay_net_sprinter.map --bin $(SPRINTER_OVL_NET_BIN)

# INPUT_EDIT (SPECTRUM_OVL_INPUT_EDIT=9u, S9 chat pass): the line editor and
# the chat log both live here (src/sprinter/chat_sprinter.c's own header
# explains why one overlay owns both). Lives on WIN3 overlay PAGE 2 (--page
# 2 below), in what used to be RESERVE2's own slot -- tools/make_sprinter_
# overlay_page.py's own header. Needs overlay_defs_sprinter.asm (chat_
# sprinter.c reaches spectrum_render_input/_chat/_chat_at, spectrum_net_
# payload_scratch/_send_text and net_chat_blocked through it, the same
# bridge NET's own net_ui_sprinter.c uses above) and platform_defs.asm
# for the video-frame counter.
SPRINTER_OVL_INPUT_EDIT_ENTRY_ASM := $(SPRINTER_ASM_DIR)/zcc/entry_input_edit_sprinter.asm

$(SPRINTER_OVL_INPUT_EDIT_BIN): $(SPRINTER_OVL_INPUT_EDIT_ENTRY_ASM) src/sprinter/chat_sprinter.c \
                         $(SPRINTER_C_HEADERS) \
                         $(SPRINTER_OVERLAY_DEFS_ASM) $(SPRINTER_PLATFORM_DEFS_ASM) \
                         $(SPRINTER_LAYOUT_H) $(SPRINTER_LAYOUT_JSON) $(SPRINTER_OVERLAY_PAGE_TOOL) \
                         | $(SPRINTER_BUILD_DIR)
	$(ZCC) +pps $(SPRINTER_OVL_CFLAGS) -c src/sprinter/chat_sprinter.c \
		-o $(SPRINTER_BUILD_DIR)/chat_sprinter.o
	$(Z80ASM) $(SPRINTER_OVL_INPUT_EDIT_ENTRY_ASM)
	$(Z80ASM) $(SPRINTER_OVERLAY_DEFS_ASM)
	$(Z80ASM) $(SPRINTER_PLATFORM_DEFS_ASM)
	$(Z80ASM) -b -r$$($(PYTHON) tools/make_sprinter_overlay_page.py --print-org INPUT_EDIT) \
		-o=$(SPRINTER_OVL_INPUT_EDIT_BIN) $(SPRINTER_OVL_LIBDIRS) -lpps_clib -lz80_crt0 \
		$(SPRINTER_ASM_DIR)/zcc/entry_input_edit_sprinter.o $(SPRINTER_BUILD_DIR)/chat_sprinter.o \
		$(SPRINTER_GENERATED_DIR)/overlay_defs_sprinter.o $(SPRINTER_GENERATED_DIR)/platform_defs.o
	rm -f $(SPRINTER_ASM_DIR)/zcc/entry_input_edit_sprinter.o $(SPRINTER_GENERATED_DIR)/overlay_defs_sprinter.o \
		$(SPRINTER_GENERATED_DIR)/platform_defs.o

sprinter-overlay-input-edit-check: $(SPRINTER_OVL_INPUT_EDIT_BIN)

# ABOUT (SPECTRUM_OVL_ABOUT=12u, S9 About pass): the full-screen artwork
# painter. Also page 2, in the first half of what was left of RESERVE2.
# Pure asm (see about_sprinter.asm's own header for why), so unlike the
# overlays above there is no zcc step -- but it does need two GENERATED
# sources: the artwork's palette as z80asm defb's, and the version string
# in the same dialect. Needs platform_defs.asm (it reaches gfx_draw_tile,
# text_print, palette_apply_from and the tile_* block through it) but not
# overlay_defs_sprinter.asm -- it calls no resident C at all.
SPRINTER_OVL_ABOUT_ENTRY_ASM := $(SPRINTER_ASM_DIR)/zcc/entry_about_sprinter.asm
SPRINTER_OVL_ABOUT_BODY_ASM := $(SPRINTER_ASM_DIR)/zcc/about_sprinter.asm

$(SPRINTER_OVL_ABOUT_BIN): $(SPRINTER_OVL_ABOUT_ENTRY_ASM) $(SPRINTER_OVL_ABOUT_BODY_ASM) \
                         $(SPRINTER_PLATFORM_DEFS_ASM) $(SPRINTER_ABOUT_PAL_INC) \
                         $(SPRINTER_VERSION_INC_Z80ASM) \
                         $(SPRINTER_LAYOUT_H) $(SPRINTER_LAYOUT_JSON) $(SPRINTER_OVERLAY_PAGE_TOOL) \
                         | $(SPRINTER_BUILD_DIR)
	$(Z80ASM) $(SPRINTER_OVL_ABOUT_ENTRY_ASM)
	$(Z80ASM) $(SPRINTER_OVL_ABOUT_BODY_ASM)
	$(Z80ASM) $(SPRINTER_PLATFORM_DEFS_ASM)
	$(Z80ASM) $(SPRINTER_ABOUT_PAL_INC)
	$(Z80ASM) $(SPRINTER_VERSION_INC_Z80ASM)
	$(Z80ASM) -b -r$$($(PYTHON) tools/make_sprinter_overlay_page.py --print-org ABOUT) \
		-o=$(SPRINTER_OVL_ABOUT_BIN) \
		$(SPRINTER_ASM_DIR)/zcc/entry_about_sprinter.o $(SPRINTER_ASM_DIR)/zcc/about_sprinter.o \
		$(SPRINTER_GENERATED_DIR)/platform_defs.o \
		$(SPRINTER_GENERATED_DIR)/about_palette.o \
		$(SPRINTER_GENERATED_DIR)/sprinter_version_z80asm.o
	rm -f $(SPRINTER_ASM_DIR)/zcc/entry_about_sprinter.o $(SPRINTER_ASM_DIR)/zcc/about_sprinter.o \
		$(SPRINTER_GENERATED_DIR)/platform_defs.o $(SPRINTER_GENERATED_DIR)/about_palette.o \
		$(SPRINTER_GENERATED_DIR)/sprinter_version_z80asm.o

sprinter-overlay-about-check: $(SPRINTER_OVL_ABOUT_BIN)

# WIN3 overlay page 1 (tools/make_sprinter_overlay_page.py, plan D7-bis, S6
# plan step 2): RULES/BOARD/RESTORE/FILEUI's own bytes, each linked
# at its own ORG inside #C000-#FFFF and packed per that tool's declarative
# LAYOUT table (variable-size slots, not a uniform 4 KiB one -- see that
# file's own header). Published to HDR as the fourth asset page and read by
# asm/sprinter/buffers.asm's bench_init into ovl_win3_page; the loader maps
# it into WIN3 with a single OUT instead of copying it.
SPRINTER_OVL_WIN3_PAGE := $(SPRINTER_BUILD_DIR)/ovl_win3_page.bin

$(SPRINTER_OVL_WIN3_PAGE): tools/make_sprinter_overlay_page.py $(SPRINTER_OVL_RULES_BIN) \
                       $(SPRINTER_OVL_BOARD_BIN) \
                       $(SPRINTER_OVL_RESTORE_BIN) $(SPRINTER_OVL_FILEUI_BIN) $(SPRINTER_BUILD_DIR)/overlay_menu.bin | $(SPRINTER_BUILD_DIR)
	$(PYTHON) tools/make_sprinter_overlay_page.py \
		--rules-bin $(SPRINTER_OVL_RULES_BIN) --board-bin $(SPRINTER_OVL_BOARD_BIN) \
		--restore-bin $(SPRINTER_OVL_RESTORE_BIN) \
		--fileui-bin $(SPRINTER_OVL_FILEUI_BIN) --menu_config-bin $(SPRINTER_BUILD_DIR)/overlay_menu.bin \
		--output $(SPRINTER_OVL_WIN3_PAGE)

# WIN3 overlay page 2 (S8 step 8b, S9 chat pass): NET + INPUT_EDIT, plus a
# hard reserve -- see tools/make_sprinter_overlay_page.py's LAYOUT2 for why
# this page exists at all instead of squeezing NET/INPUT_EDIT into page 1's
# own slack. Published to HDR as the SIXTH asset page (appended last -- see
# buffers.asm's own bench_init comment for why this order matters) and read
# into ovl_win3_page2; overlay_atlas_table_sprinter.asm's ovl_atlas_page_
# table is what makes ids 3/9 alone read this cell instead of ovl_win3_page.
SPRINTER_OVL_WIN3_PAGE2 := $(SPRINTER_BUILD_DIR)/ovl_win3_page2.bin

$(SPRINTER_OVL_WIN3_PAGE2): tools/make_sprinter_overlay_page.py $(SPRINTER_OVL_NET_BIN) \
                       $(SPRINTER_OVL_INPUT_EDIT_BIN) $(SPRINTER_OVL_ABOUT_BIN) | $(SPRINTER_BUILD_DIR)
	$(PYTHON) tools/make_sprinter_overlay_page.py --page 2 \
		--net-bin $(SPRINTER_OVL_NET_BIN) \
		--input_edit-bin $(SPRINTER_OVL_INPUT_EDIT_BIN) \
		--about-bin $(SPRINTER_OVL_ABOUT_BIN) \
		--output $(SPRINTER_OVL_WIN3_PAGE2)

$(SPRINTER_RESIDENT_BIN): $(SPRINTER_TRAMPOLINE_BIN) $(SPRINTER_RESIDENT_C_BIN) \
                          $(SPRINTER_PLATFORM_PRIMITIVES_BIN) $(SPRINTER_NET_FRAME_C_BIN) \
                          tools/make_sprinter_resident.py \
                          $(SPRINTER_LAYOUT_JSON) | $(SPRINTER_BUILD_DIR)
	$(PYTHON) tools/make_sprinter_resident.py --layout $(SPRINTER_LAYOUT_JSON) \
		--trampoline $(SPRINTER_TRAMPOLINE_BIN) --resident-c $(SPRINTER_RESIDENT_C_BIN) \
		--platform-primitives $(SPRINTER_PLATFORM_PRIMITIVES_BIN) \
		--net-frame-c $(SPRINTER_NET_FRAME_C_BIN) --output $(SPRINTER_RESIDENT_BIN)

# Additional rendering allocation: four cell pages, one code page, two
# precoloured glyph pages and one four-entry text cache (exactly 128 KiB).
SPRINTER_RENDER_PAGES := $(addprefix $(SPRINTER_BUILD_DIR)/,cell_page0.bin cell_page1.bin cell_page2.bin cell_page3.bin render_aux.bin glyph_page0.bin glyph_page1.bin text_cache_page.bin)
SPRINTER_RENDER_ASSETS := $(filter-out $(SPRINTER_BUILD_DIR)/render_aux.bin,$(SPRINTER_RENDER_PAGES))
SPRINTER_RENDER_ASSET_DEPS := tools/build_sprinter_render_assets.py tools/gen_sprinter_palette.py $(SPRINTER_PIECE_TILES_DEPS) extern/sprinter-libs/afnt640/font.bin

SPRINTER_RENDER_MANIFEST := $(SPRINTER_BUILD_DIR)/render_assets_manifest.json
.PHONY: sprinter-render-assets-force
# One writer for the whole output group, including under GNU make 3.81 -j.
# The cheap ensure pass repairs missing outputs without touching valid files.
$(SPRINTER_RENDER_MANIFEST): $(SPRINTER_RENDER_ASSET_DEPS) sprinter-render-assets-force | $(SPRINTER_GENERATED_DIR)
	$(PYTHON) tools/build_sprinter_render_assets.py --out-dir $(SPRINTER_BUILD_DIR) --ensure --inputs $(SPRINTER_RENDER_ASSET_DEPS)

$(SPRINTER_RENDER_ASSETS) $(SPRINTER_GENERATED_DIR)/board_bands.inc $(SPRINTER_GENERATED_DIR)/cell_locations.inc $(SPRINTER_GENERATED_DIR)/glyph_locations.inc $(SPRINTER_GENERATED_DIR)/glyph_layout.inc $(SPRINTER_GENERATED_DIR)/glyph_biases.inc: $(SPRINTER_RENDER_MANIFEST)
	@test -f $@

$(SPRINTER_COLD_IMAGE_BIN): $(SPRINTER_GENERATED_DIR)/board_bands.inc

$(SPRINTER_GENERATED_DIR)/render_aux_defs.inc: tools/gen_sprinter_render_aux_defs.py tools/gen_sprinter_cold_defs.py tools/gen_sprinter_cold_thunks.py $(SPRINTER_PLATFORM_PRIMITIVES_SYM) $(SPRINTER_RESIDENT_C_BIN)
	$(PYTHON) tools/gen_sprinter_render_aux_defs.py --sym $(SPRINTER_PLATFORM_PRIMITIVES_SYM) --out $@

$(SPRINTER_BUILD_DIR)/render_aux.bin: $(SPRINTER_ASM_DIR)/render_aux.asm $(SPRINTER_GENERATED_DIR)/render_aux_defs.inc $(SPRINTER_GENERATED_DIR)/cell_locations.inc $(SPRINTER_GENERATED_DIR)/glyph_locations.inc $(SPRINTER_GENERATED_DIR)/glyph_biases.inc
	$(SJASMPLUS) --nologo $(SJASMPLUS_INCLUDES) --raw=$@ --sym=$(SPRINTER_BUILD_DIR)/render_aux.sym $(SPRINTER_ASM_DIR)/render_aux.asm

# The startup page and pixels are appended, preserving asset indices 0..20.
SPRINTER_LOADING_PAGES := $(addprefix $(SPRINTER_BUILD_DIR)/loading_page,0.bin 1.bin 2.bin 3.bin 4.bin)
SPRINTER_LOADING_PALETTES := $(SPRINTER_BUILD_DIR)/loading_palettes.bin

$(SPRINTER_LOADING_PALETTES): tools/build_sprinter_loading.py assets/sprinter/loading320.png | $(SPRINTER_BUILD_DIR)
	$(PYTHON) tools/build_sprinter_loading.py

$(SPRINTER_LOADING_PAGES): $(SPRINTER_LOADING_PALETTES)
	@test -f $@ || $(PYTHON) tools/build_sprinter_loading.py

$(SPRINTER_GENERATED_DIR)/boot_defs.inc: tools/gen_sprinter_boot_defs.py $(SPRINTER_PLATFORM_PRIMITIVES_SYM)
	$(PYTHON) tools/gen_sprinter_boot_defs.py --sym $(SPRINTER_PLATFORM_PRIMITIVES_SYM) --out $@

$(SPRINTER_BUILD_DIR)/boot_gate.bin: $(SPRINTER_ASM_DIR)/boot_gate.asm $(SPRINTER_ASM_DIR)/hdr.inc $(SPRINTER_ASM_DIR)/dss.inc $(SPRINTER_GENERATED_DIR)/boot_defs.inc
	$(SJASMPLUS) --nologo $(SJASMPLUS_INCLUDES) --raw=$@ $(SPRINTER_ASM_DIR)/boot_gate.asm

$(SPRINTER_BUILD_DIR)/boot_loading.bin: $(SPRINTER_ASM_DIR)/boot_loading.asm $(SPRINTER_ASM_DIR)/hdr.inc $(SPRINTER_ASM_DIR)/dss.inc $(SPRINTER_LAYOUT_INC) $(SPRINTER_GENERATED_DIR)/boot_defs.inc $(SPRINTER_LOADING_PALETTES)
	$(SJASMPLUS) --nologo $(SJASMPLUS_INCLUDES) --raw=$@ --sym=$(SPRINTER_BUILD_DIR)/boot_loading.sym $(SPRINTER_ASM_DIR)/boot_loading.asm

$(SPRINTER_EXE): $(SPRINTER_BUILD_DIR)/recovery_page.bin $(SPRINTER_BUILD_DIR)/stj_page.bin $(SPRINTER_LOADING_PAGES) $(SPRINTER_BUILD_DIR)/boot_loading.bin $(SPRINTER_BUILD_DIR)/setup_page.bin $(SPRINTER_RENDER_PAGES) $(SPRINTER_LOADER_BIN) $(SPRINTER_RESIDENT_BIN) $(SPRINTER_ASSETS_PAGE) \
                 $(SPRINTER_PIECE_PAGE1) $(SPRINTER_PIECE_PAGE2) $(SPRINTER_OVL_WIN3_PAGE) \
                 $(SPRINTER_COLD_WIN3_PAGE) $(SPRINTER_OVL_WIN3_PAGE2) \
                 $(SPRINTER_ABOUT_PAGE0) $(SPRINTER_ABOUT_PAGE1) \
                 $(SPRINTER_ABOUT_PAGE2) $(SPRINTER_ABOUT_PAGE3) \
                 $(SPRINTER_PIECE_PAGE3) $(SPRINTER_PIECE_PAGE4) \
                 tools/make_sprinter_exe.py $(SPRINTER_LAYOUT_JSON) $(SPRINTER_VERSION_FILE) $(SPRINTER_DLLS)
	mkdir -p $(SPRINTER_RELEASE_DIR)
	$(PYTHON) tools/make_sprinter_exe.py --loader $(SPRINTER_LOADER_BIN) \
		--resident $(SPRINTER_RESIDENT_BIN) --assets $(SPRINTER_ASSETS_PAGE) \
		--assets $(SPRINTER_PIECE_PAGE1) --assets $(SPRINTER_PIECE_PAGE2) \
		--assets $(SPRINTER_OVL_WIN3_PAGE) --assets $(SPRINTER_COLD_WIN3_PAGE) \
		--assets $(SPRINTER_OVL_WIN3_PAGE2) \
		--assets $(SPRINTER_ABOUT_PAGE0) --assets $(SPRINTER_ABOUT_PAGE1) \
		--assets $(SPRINTER_ABOUT_PAGE2) --assets $(SPRINTER_ABOUT_PAGE3) \
		--assets $(SPRINTER_PIECE_PAGE3) --assets $(SPRINTER_PIECE_PAGE4) \
		$(foreach page,$(SPRINTER_RENDER_PAGES),--assets $(page)) --assets $(SPRINTER_BUILD_DIR)/setup_page.bin \
		--assets $(SPRINTER_BUILD_DIR)/boot_loading.bin $(foreach page,$(SPRINTER_LOADING_PAGES),--assets $(page)) \
		--assets $(SPRINTER_BUILD_DIR)/stj_page.bin \
		--assets $(SPRINTER_BUILD_DIR)/recovery_page.bin \
		--layout $(SPRINTER_LAYOUT_JSON) \
		--version-file $(SPRINTER_VERSION_FILE) --output $(SPRINTER_EXE)
	cp $(SPRINTER_DLLS) $(SPRINTER_RELEASE_DIR)/

exe: sprinter-deps-check sprinter-layout-check $(SPRINTER_EXE)

sprinter-resident-test: tests/tools/test_sprinter_resident.py $(SPRINTER_RESIDENT_BIN) \
                        tests/tools/test_sprinter_overlay_dispatch.py $(SPRINTER_RESIDENT_C_BIN)
	$(PYTHON) tests/tools/test_sprinter_resident.py
	$(PYTHON) tests/tools/test_sprinter_overlay_dispatch.py

# Depends on the compiled blob: tests/sprinter/z80/t_net_frame_blob.asm
# INCBINs build/sprinter/net_frame_c.bin and calls into it at the addresses
# its own .map reports, so the MQTT reassembler under test is byte-identical
# to the one in SHATRANJ.EXE (see that test's banner for why a gcc-built host
# test was not enough).
# $(SPRINTER_RESIDENT_BIN) is a dependency for t_net_mqtt_read.asm, which
# INCBINs the spliced resident image and drives its MQTT read path through
# the bytes that ship (that test's own banner has the why).

# EVERY artefact the tests INCBIN must be a prerequisite here, not just the
# two this rule started with. The tests take their symbol ADDRESSES from
# freshly generated .map/.sym readouts but their BYTES from these files, so
# a stale .bin means the test calls a correct address into wrong bytes --
# which is not a subtle failure mode, it is an unexplainable one. Found
# 2026-08-18: cold_page_image.bin had been recompiled by an earlier target
# while cold_win3_page.bin (packed from it, and INCBINed by three tests)
# had not, and t_hint_blit failed five assertions with no source change
# anywhere near it. `grep -h incbin tests/sprinter/z80/*.asm` is the list
# this must stay in step with.
sprinter-z80-test: tools/run_sprinter_z80_tests.sh $(SPRINTER_LAYOUT_INC) \
                   $(SPRINTER_RENDER_LAYOUT_INC) $(SPRINTER_PALETTE_INC) \
                   $(SPRINTER_NET_FRAME_C_BIN) $(SPRINTER_RESIDENT_BIN) \
                   $(SPRINTER_COLD_WIN3_PAGE) $(SPRINTER_BUILD_DIR)/render_aux.bin $(SPRINTER_OVL_ABOUT_BIN) $(SPRINTER_OVL_NET_BIN) $(SPRINTER_BUILD_DIR)/overlay_menu.bin $(SPRINTER_BUILD_DIR)/overlay_menu.map
	tools/run_sprinter_z80_tests.sh

# net_frame.c (S7 step 2) builds and behaves identically under gcc: no
# target-only header, so this is a real behavioural proof of the line-
# framing core, not just a compile check (mirrors GAME_PROTOCOL_TEST's
# shape for src/common/protocol/*.c). mqtt_min.c (S8 step 7) joins it HERE
# ONLY -- not the Sprinter target build above, see that source list's own
# comment on why -- so the host round trip (net_frame.c's nc_mqtt_*
# reassembler handing complete packets to spectrum_mqtt_type()/
# spectrum_mqtt_parse_publish()) still gets proven against the real codec,
# at zero byte cost, ahead of step 8 actually linking it on-target.
SPRINTER_NET_FRAME_HOST_TEST := $(SPRINTER_BUILD_DIR)/netchesszx_sprinter_net_frame_test.exe
SPRINTER_NET_FRAME_HOST_TEST_SRC := src/sprinter/transport/net_frame.c \
                                    $(SPRINTER_COMPAT_DIR)/spectrum/transport/mqtt_min.c \
                                    tests/sprinter/host/test_net_frame.c

$(SPRINTER_NET_FRAME_HOST_TEST): $(SPRINTER_NET_FRAME_HOST_TEST_SRC) \
                                  src/sprinter/transport/net_frame.h \
                                  $(SPRINTER_COMPAT_DIR)/spectrum/transport/mqtt_min.h | $(SPRINTER_BUILD_DIR)
	$(CC) -I$(SPRINTER_COMPAT_DIR) $(CFLAGS) $(SPRINTER_NET_FRAME_HOST_TEST_SRC) -o $@

# net_ui_fields.c (S9 NETWORK SETUP pass): the NET overlay's field-editing
# and validation helpers, extracted specifically so they can be proven here
# instead of only ever running for the first time inside MAME -- same
# rationale as SPRINTER_NET_FRAME_HOST_TEST above.
SPRINTER_NET_UI_FIELDS_HOST_TEST := $(SPRINTER_BUILD_DIR)/netchesszx_sprinter_net_ui_fields_test.exe
SPRINTER_NET_UI_FIELDS_HOST_TEST_SRC := src/sprinter/net_ui_fields.c \
                                        tests/sprinter/host/test_net_ui_fields.c

$(SPRINTER_NET_UI_FIELDS_HOST_TEST): $(SPRINTER_NET_UI_FIELDS_HOST_TEST_SRC) \
                                      src/sprinter/net_ui_fields.h | $(SPRINTER_BUILD_DIR)
	$(CC) -I$(SPRINTER_COMPAT_DIR) $(CFLAGS) $(SPRINTER_NET_UI_FIELDS_HOST_TEST_SRC) -o $@

# chat_sprinter.h's KEY_* return codes and the predicate main.c's frame loop
# routes keystrokes by. Header-only (plain integer constants plus one macro,
# no TU of its own to link) -- see that test's own banner for the shipped
# regression it exists to stop recurring.
SPRINTER_CHAT_KEY_HOST_TEST := $(SPRINTER_BUILD_DIR)/netchesszx_sprinter_chat_key_test.exe
SPRINTER_CHAT_KEY_HOST_TEST_SRC := tests/sprinter/host/test_chat_key_contract.c

$(SPRINTER_CHAT_KEY_HOST_TEST): $(SPRINTER_CHAT_KEY_HOST_TEST_SRC) \
                                 src/sprinter/chat_sprinter.h | $(SPRINTER_BUILD_DIR)
	$(CC) -I$(SPRINTER_COMPAT_DIR) $(CFLAGS) $(SPRINTER_CHAT_KEY_HOST_TEST_SRC) -o $@

SPRINTER_DIRECT_HOST_TEST := $(SPRINTER_BUILD_DIR)/direct_host_test
SPRINTER_DIRECT_HOST_TEST_SRC := tests/sprinter/host/test_direct_host.c \
    src/sprinter/net_ui_fields.c src/sprinter/transport/net_frame.c \
    $(SPRINTER_COMPAT_DIR)/spectrum/config/session.c $(SPRINTER_COMPAT_DIR)/spectrum/session/direct.c $(SPRINTER_COMPAT_DIR)/spectrum/session/ping.c \
    $(SPRINTER_COMPAT_DIR)/spectrum/platform/text.c $(SPRINTER_COMPAT_DIR)/common/protocol/direct_session_protocol.c \
    $(SPRINTER_COMPAT_DIR)/common/protocol/game_protocol.c $(SPRINTER_COMPAT_DIR)/tests/session/direct_reference_runner.c \
    $(SPRINTER_DIRECT_REFERENCE_SRC)
$(SPRINTER_DIRECT_HOST_TEST): $(SPRINTER_DIRECT_HOST_TEST_SRC) $(SPRINTER_COMPAT_DIR)/tests/session/direct_parity.h src/sprinter/net_ui_sprinter.c src/sprinter/direct_host.h $(SPRINTER_LAYOUT_H)
	$(CC) -I$(SPRINTER_COMPAT_DIR) $(CFLAGS) -Wno-pointer-to-int-cast -D__z88dk_fastcall= \
	    -DNETCHESSZX_SPRINTER -DSPRINTER_HOST_TEST -I$(SPRINTER_GENERATED_DIR) \
	    $(sort $(SPRINTER_DIRECT_HOST_TEST_SRC)) -o $@

sprinter-host-test: $(SPRINTER_DIRECT_HOST_TEST) $(SPRINTER_NET_FRAME_HOST_TEST) $(SPRINTER_NET_UI_FIELDS_HOST_TEST) \
                    $(SPRINTER_CHAT_KEY_HOST_TEST)
	./$(SPRINTER_DIRECT_HOST_TEST)
	./$(SPRINTER_NET_FRAME_HOST_TEST)
	./$(SPRINTER_NET_UI_FIELDS_HOST_TEST)
	./$(SPRINTER_CHAT_KEY_HOST_TEST)
	$(PYTHON) tools/test_sprinter_menu.py

SPRINTER_SIZE_REPORT_JSON := $(SPRINTER_BUILD_DIR)/size_report.json
SPRINTER_SIZE_REPORT_MD := $(SPRINTER_BUILD_DIR)/size_report.md

sprinter-size-report: exe tools/gen_sprinter_size_report.py $(SPRINTER_RESIDENT_C_BIN) \
                       $(SPRINTER_RESIDENT_BIN) $(SPRINTER_PLATFORM_PRIMITIVES_BIN) \
                       $(SPRINTER_OVL_CONTROL_BIN) $(SPRINTER_OVL_RULES_BIN) \
                       $(SPRINTER_OVL_BOARD_BIN) $(SPRINTER_OVL_INPUT_EDIT_BIN) \
                       $(SPRINTER_OVL_WIN3_PAGE)
	$(PYTHON) tools/gen_sprinter_size_report.py --self-test
	$(PYTHON) tools/gen_sprinter_size_report.py \
		--resident-c-map $(SPRINTER_RESIDENT_C_MAP) \
		--resident-c-bin $(SPRINTER_RESIDENT_C_BIN) \
		--resident-bin $(SPRINTER_RESIDENT_BIN) \
		--platform-primitives-bin $(SPRINTER_PLATFORM_PRIMITIVES_BIN) \
		--ovl-control-bin $(SPRINTER_OVL_CONTROL_BIN) \
		--ovl-rules-bin $(SPRINTER_OVL_RULES_BIN) \
		--ovl-board-bin $(SPRINTER_OVL_BOARD_BIN) \
		--ovl-input-edit-bin $(SPRINTER_OVL_INPUT_EDIT_BIN) \
		--ovl-net-bin $(SPRINTER_OVL_NET_BIN) \
		--ovl-about-bin $(SPRINTER_OVL_ABOUT_BIN) \
		--ovl-win3-page $(SPRINTER_OVL_WIN3_PAGE) \
		--c-image-base $$($(PYTHON) tools/gen_sprinter_layout.py --layout $(SPRINTER_LAYOUT_JSON) --print-symbol C_IMAGE_ENTRY_ADDR) \
		--win1-end $$($(PYTHON) tools/gen_sprinter_layout.py --layout $(SPRINTER_LAYOUT_JSON) --print-symbol WIN1_END) \
		--ovl-slot-size $$($(PYTHON) tools/gen_sprinter_layout.py --layout $(SPRINTER_LAYOUT_JSON) --print-symbol OVL_SLOT_SIZE) \
		--json $(SPRINTER_SIZE_REPORT_JSON) --markdown $(SPRINTER_SIZE_REPORT_MD)

sprinter-smoke-image: exe tools/make_sprinter_smoke_image.py
	$(PYTHON) tools/make_sprinter_smoke_image.py --exe $(SPRINTER_EXE) \
		$(foreach dll,$(SPRINTER_DLLS),--dll $(dll)) \
		--output $(SPRINTER_SMOKE_IMG)

.PHONY: run
run: sprinter-smoke-image tools/run_sprinter_mame.sh tools/sprinter_mame_interactive.lua
	MAME="$(MAME)" MAME_DIR="$(MAME_DIR)" DSS_IMAGE="$(DSS_IMAGE)" \
		bash tools/run_sprinter_mame.sh "$(SPRINTER_SMOKE_IMG)" $(MAME_EXTRA)

sprinter-hw-zip: exe tools/make_sprinter_hw_zip.py readme.txt readmeru.txt
	$(PYTHON) tools/make_sprinter_hw_zip.py --exe $(SPRINTER_EXE) \
		$(foreach dll,$(SPRINTER_DLLS),--dll $(dll)) \
		--output $(SPRINTER_HW_ZIP)

# The piece pages are a prerequisite for their side effect: the same rule
# writes build/sprinter/preview/ -- the aspect-corrected mosaics that are
# the only way to judge 40x20 art without loading it on real hardware, so
# they travel with the PNGs rather than being described in the brief.
sprinter-artist-assets-zip: $(SPRINTER_ARTIST_ASSETS_INPUTS) $(SPRINTER_PIECE_PAGE1) \
                            | $(SPRINTER_BUILD_DIR)
	rm -f $(SPRINTER_ARTIST_ASSETS_ZIP)
	zip -q -r $(SPRINTER_ARTIST_ASSETS_ZIP) $(SPRINTER_ARTIST_ASSETS_DOC) \
		$(SPRINTER_PALETTE_JSON) $(SPRINTER_PIECES_ROOT) $(SPRINTER_MARKERS_ROOT) \
		$(SPRINTER_LOGO_PNG) $(SPRINTER_TITLE_LOGO_PNG) $(SPRINTER_TITLE_LOGO_SOURCE_PNG) \
		$(SPRINTER_LOGO_SOURCE_PNG) $(SPRINTER_ABOUT_PNG) $(SPRINTER_ABOUT_SOURCE_PNG) \
		$(SPRINTER_BUILD_DIR)/preview

# Validate the committed artwork by re-running every packer that reads it
# (pieces, keyed UI assets, About) plus the palette's own invariants. This
# is what an artist's returned PNGs are checked with -- a full `make exe`
# would say the same thing, ten times slower.
sprinter-assets-check: $(SPRINTER_PIECE_PAGE1) $(SPRINTER_PIECE_PAGE2) \
                       $(SPRINTER_UI_ASSETS_BIN) $(SPRINTER_ABOUT_PAL) \
                       tools/gen_sprinter_palette.py $(SPRINTER_PALETTE_JSON)
	$(PYTHON) tools/gen_sprinter_palette.py --palette $(SPRINTER_PALETTE_JSON) --check
	@printf "[OK] sprinter-assets-check: pieces, UI assets, About, palette\n"

sprinter-check: sprinter-deps-check sprinter-tools-test sprinter-layout-check \
                sprinter-gates sprinter-section-gate sprinter-crt0-check \
                sprinter-platform-defs-check sprinter-netframe-defs-check \
                sprinter-sccz80-codegen-check \
                sprinter-cold-page-check \
                sprinter-overlay-defs-check \
                sprinter-overlay-control-check sprinter-overlay-rules-check \
                sprinter-overlay-board-check \
                sprinter-overlay-restore-check sprinter-overlay-fileui-check \
                sprinter-overlay-net-check sprinter-overlay-input-edit-check \
                sprinter-overlay-about-check \
                sprinter-z80-test sprinter-resident-test sprinter-host-test \
                sprinter-size-report sprinter-smoke-image sprinter-hw-zip
	$(PYTHON) tools/make_sprinter_smoke_image.py --exe $(SPRINTER_EXE) \
		$(foreach dll,$(SPRINTER_DLLS),--dll $(dll)) \
		--output $(SPRINTER_SMOKE_IMG).rebuild > /dev/null
	cmp $(SPRINTER_SMOKE_IMG) $(SPRINTER_SMOKE_IMG).rebuild
	@rm -f $(SPRINTER_SMOKE_IMG).rebuild
	$(PYTHON) tools/make_sprinter_hw_zip.py --exe $(SPRINTER_EXE) \
		$(foreach dll,$(SPRINTER_DLLS),--dll $(dll)) \
		--output $(SPRINTER_HW_ZIP).rebuild > /dev/null
	cmp $(SPRINTER_HW_ZIP) $(SPRINTER_HW_ZIP).rebuild
	@rm -f $(SPRINTER_HW_ZIP).rebuild
	@printf "[OK] sprinter-check: deps, EXE format, image and ZIP (verified, deterministic)\n"

clean-sprinter:
ifneq ($(CLIENT_HOST_IS_WINDOWS),)
	$(POWERSHELL) -NoProfile -Command "Remove-Item -Recurse -Force -ErrorAction Ignore '$(SPRINTER_BUILD_DIR)', '$(SPRINTER_RELEASE_DIR)'"
else
	rm -rf $(SPRINTER_BUILD_DIR) $(SPRINTER_RELEASE_DIR)
endif

.PHONY: sprinter-direct-peer
# Optional live TCP peer for Sprinter MAME acceptance; no desktop target changes.
sprinter-direct-peer:
	$(CMAKE) -S client -B "$(CLIENT_CMAKE_BUILD_DIR)" -DCMAKE_BUILD_TYPE="$(CLIENT_CMAKE_CONFIG)" $(CLIENT_CMAKE_ARGS)
	$(CMAKE) --build "$(CLIENT_CMAKE_BUILD_DIR)" --target shatranj-common --config "$(CLIENT_CMAKE_CONFIG)"
	$(MAKE) $(SPRINTER_BUILD_DIR)/qt_direct_peer
$(SPRINTER_BUILD_DIR)/qt_direct_peer: tests/sprinter/host/qt_direct_peer.cpp src/pc/client/desktop_session_adapter.cpp $(CLIENT_CMAKE_BUILD_DIR)/libshatranj-common.a | $(SPRINTER_BUILD_DIR)
	$(CXX) -std=c++17 -Isrc $$(pkg-config --cflags Qt6Core Qt6Network) \
	    tests/sprinter/host/qt_direct_peer.cpp src/pc/client/desktop_session_adapter.cpp \
	    $(CLIENT_CMAKE_BUILD_DIR)/libshatranj-common.a \
	    $$(pkg-config --libs Qt6Core Qt6Network) -o $@

# S14: menu painter and palette selection in the MENU_CONFIG WIN3 slot.
$(SPRINTER_BUILD_DIR)/overlay_menu.bin $(SPRINTER_BUILD_DIR)/overlay_menu.map: asm/sprinter/zcc/menu_sprinter.asm $(SPRINTER_PLATFORM_DEFS_ASM) $(SPRINTER_PALETTE_INC) $(SPRINTER_PIECE_TILES_MANIFEST) $(SPRINTER_GENERATED_DIR)/piece_locations.inc $(SPRINTER_GENERATED_DIR)/piece_set_palettes.inc $(SPRINTER_GENERATED_DIR)/theme_squares.inc tools/make_sprinter_overlay_page.py
	$(Z80ASM) -I$(SPRINTER_GENERATED_DIR) asm/sprinter/zcc/menu_sprinter.asm
	$(Z80ASM) $(SPRINTER_PLATFORM_DEFS_ASM)
	$(Z80ASM) -b -m -r$$($(PYTHON) tools/make_sprinter_overlay_page.py --print-org MENU_CONFIG) -o=$(SPRINTER_BUILD_DIR)/overlay_menu.bin asm/sprinter/zcc/menu_sprinter.o $(SPRINTER_GENERATED_DIR)/platform_defs.o

# Diagnostic replay of a captured 32x16 baseline on the ONE supported
# MAME medium. Always restore `make sprinter-smoke-image` after this run.
.PHONY: sprinter-piece-baseline-image
sprinter-piece-baseline-image:
	$(PYTHON) tools/make_sprinter_smoke_image.py \
		--exe $(SPRINTER_BUILD_DIR)/pieces40-baseline/SHATRANJ.EXE \
		$(foreach dll,$(SPRINTER_DLLS),--dll $(dll)) \
		--output $(SPRINTER_SMOKE_IMG)

.PHONY: sprinter-render-mame
sprinter-render-mame: sprinter-smoke-image
	$(PYTHON) tools/profile_sprinter_render.py prepare
	bash tools/run_sprinter_render_mame.sh
	$(MAKE) -W $(SPRINTER_EXE) sprinter-smoke-image sprinter-hw-zip
	$(PYTHON) tools/profile_sprinter_render.py report

$(SPRINTER_PLATFORM_PRIMITIVES_BIN) $(SPRINTER_PLATFORM_PRIMITIVES_SYM): $(SPRINTER_GENERATED_DIR)/glyph_layout.inc

sprinter-tools-test: sprinter-render-assets-test
.PHONY: sprinter-render-assets-test
sprinter-render-assets-test:
	$(PYTHON) tests/tools/test_sprinter_render_assets.py

.PHONY: sprinter-render-baseline-mame
sprinter-render-baseline-mame: exe
	$(PYTHON) tools/run_sprinter_render_baseline.py

.PHONY: sprinter-render-archive
sprinter-render-archive: sprinter-smoke-image
	$(PYTHON) tools/archive_sprinter_render.py

.PHONY: sprinter-render-package-check
sprinter-render-package-check: exe tools/check_sprinter_render_package.py
	$(PYTHON) tools/check_sprinter_render_package.py
sprinter-check: sprinter-render-package-check

# Appended Setup/input page: existing twenty HDR asset indices stay fixed.
SPRINTER_SETUP_IMAGE := $(SPRINTER_BUILD_DIR)/setup_image.bin
SPRINTER_SETUP_PAGE := $(SPRINTER_BUILD_DIR)/setup_page.bin
SPRINTER_SETUP_DEFS := $(SPRINTER_GENERATED_DIR)/setup_defs.asm
$(SPRINTER_SETUP_DEFS): tools/gen_sprinter_setup_defs.py tools/gen_sprinter_cold_defs.py tools/gen_sprinter_platform_defs.py $(SPRINTER_RESIDENT_C_BIN)
	$(PYTHON) tools/gen_sprinter_setup_defs.py $(SPRINTER_RESIDENT_C_MAP) $@
SPRINTER_SETUP_SRC := src/sprinter/setup_sprinter.c src/sprinter/setup_model.c \
                      src/sprinter/game_journal.c asm/sprinter/zcc/setup_input.asm \
                      $(SPRINTER_COMPAT_DIR)/common/protocol/platform_protocol.c src/sprinter/identity.c \
                      asm/sprinter/zcc/player_headers.asm
$(SPRINTER_SETUP_IMAGE): $(SPRINTER_C_HEADERS) $(SPRINTER_SETUP_SRC) asm/sprinter/zcc/setup_crt0.asm $(SPRINTER_SETUP_DEFS) $(SPRINTER_PLATFORM_DEFS_ASM)
	$(ZCC) +pps -clib=default -SO3 -I$(SPRINTER_COMPAT_DIR) -Isrc -I$(SPRINTER_GENERATED_DIR) -Ca-I$(SPRINTER_GENERATED_DIR) \
		-DNETCHESSZX_SPRINTER -DNETCHESSZX_FIXED_LOW_RAM -pragma-define:CRT_ORG_CODE=0xC000 \
		-crt0=asm/sprinter/zcc/setup_crt0 -m -o $@ $(SPRINTER_SETUP_SRC) \
		$(SPRINTER_SETUP_DEFS) $(SPRINTER_PLATFORM_DEFS_ASM)
$(SPRINTER_SETUP_PAGE): $(SPRINTER_SETUP_IMAGE) tools/make_sprinter_cold_page.py src/sprinter/game_journal.h
	$(PYTHON) tools/make_sprinter_cold_page.py --image $< --output $@ \
		--layout-header src/sprinter/game_journal.h

SPRINTER_STJ_SRC := src/sprinter/stj_save.c src/sprinter/stj_format.c src/sprinter/stj_replay.c \
                    asm/sprinter/zcc/render_panel.asm asm/sprinter/zcc/render_hud.asm \
                    asm/sprinter/zcc/render_core_cold.asm \
                    src/sprinter/game_snapshot.c \
                    src/common/savegame/journal.c \
                    $(SPRINTER_COMPAT_DIR)/spectrum/overlay/board_apply_ovl.c asm/sprinter/zcc/board_helpers_sprinter.c
$(SPRINTER_BUILD_DIR)/stj_defs.asm: tools/gen_sprinter_stj_defs.py tools/gen_sprinter_cold_defs.py $(SPRINTER_RESIDENT_C_BIN)
	$(PYTHON) tools/gen_sprinter_stj_defs.py file $(SPRINTER_RESIDENT_C_MAP) $@
$(SPRINTER_BUILD_DIR)/stj_image.bin: $(SPRINTER_STJ_SRC) $(SPRINTER_C_HEADERS) asm/sprinter/zcc/stj_crt0.asm asm/sprinter/zcc/stj_dss.inc $(SPRINTER_BUILD_DIR)/stj_defs.asm $(SPRINTER_PLATFORM_DEFS_ASM)
	$(ZCC) +pps -clib=default -SO3 -I$(SPRINTER_COMPAT_DIR) -Isrc -I$(SPRINTER_GENERATED_DIR) -Ca-I$(SPRINTER_GENERATED_DIR) \
		-DNETCHESSZX_SPRINTER -DNETCHESSZX_FIXED_LOW_RAM -DSPRINTER_STJ_REPLAY \
		-crt0=asm/sprinter/zcc/stj_crt0 -m -o $@ $(SPRINTER_STJ_SRC) \
		$(SPRINTER_BUILD_DIR)/stj_defs.asm $(SPRINTER_PLATFORM_DEFS_ASM)
$(SPRINTER_BUILD_DIR)/stj_page.bin: $(SPRINTER_BUILD_DIR)/stj_image.bin tools/make_sprinter_cold_page.py
	$(PYTHON) tools/make_sprinter_cold_page.py --image $< --output $@

SPRINTER_RECOVERY_SRC := src/sprinter/recovery_store.c src/sprinter/resume_sprinter.c src/sprinter/setup_moved.c \
                         src/common/savegame/journal.c src/sprinter/stj_format.c \
                         src/sprinter/game_stats_sprinter.c src/common/chess/game_stats.c
$(SPRINTER_BUILD_DIR)/recovery_defs.asm: tools/gen_sprinter_stj_defs.py tools/gen_sprinter_cold_defs.py $(SPRINTER_RESIDENT_C_BIN)
	$(PYTHON) tools/gen_sprinter_stj_defs.py recovery $(SPRINTER_RESIDENT_C_MAP) $@
$(SPRINTER_BUILD_DIR)/recovery_image.bin: $(SPRINTER_RECOVERY_SRC) $(SPRINTER_C_HEADERS) asm/sprinter/zcc/recovery_crt0.asm asm/sprinter/zcc/stj_dss.inc $(SPRINTER_BUILD_DIR)/recovery_defs.asm $(SPRINTER_PLATFORM_DEFS_ASM)
	$(ZCC) +pps -clib=default -SO3 -I$(SPRINTER_COMPAT_DIR) -Isrc -I$(SPRINTER_GENERATED_DIR) -Ca-I$(SPRINTER_GENERATED_DIR) \
		-DNETCHESSZX_SPRINTER -DNETCHESSZX_FIXED_LOW_RAM \
		-crt0=asm/sprinter/zcc/recovery_crt0 -m -o $@ $(SPRINTER_RECOVERY_SRC) \
		$(SPRINTER_BUILD_DIR)/recovery_defs.asm $(SPRINTER_PLATFORM_DEFS_ASM)
$(SPRINTER_BUILD_DIR)/recovery_page.bin: $(SPRINTER_BUILD_DIR)/recovery_image.bin tools/make_sprinter_cold_page.py
	$(PYTHON) tools/make_sprinter_cold_page.py --image $< --output $@

SPRINTER_SETUP_HOST_SRC := tests/sprinter/host/test_setup.c src/sprinter/setup_model.c \
                          $(SPRINTER_COMPAT_DIR)/common/protocol/platform_protocol.c $(SPRINTER_COMPAT_DIR)/spectrum/transport/mqtt_min.c
$(SPRINTER_BUILD_DIR)/test_setup: $(SPRINTER_SETUP_HOST_SRC) src/sprinter/setup_sprinter.c src/sprinter/setup_model.h src/sprinter/setup_sprinter.h src/sprinter/ui_sprinter.h src/sprinter/identity.c src/sprinter/identity.h $(SPRINTER_COMPAT_DIR)/common/protocol/platform_protocol.h $(SPRINTER_COMPAT_DIR)/spectrum/transport/mqtt_min.h | $(SPRINTER_BUILD_DIR)
	$(CC) -I$(SPRINTER_COMPAT_DIR) $(CFLAGS) -DNETCHESSZX_SPRINTER -D__z88dk_fastcall= -I$(SPRINTER_GENERATED_DIR) $(SPRINTER_SETUP_HOST_SRC) -o $@
sprinter-setup-test: $(SPRINTER_BUILD_DIR)/test_setup
	$(SPRINTER_BUILD_DIR)/test_setup
sprinter-host-test: sprinter-setup-test
sprinter-z80-test: $(SPRINTER_BUILD_DIR)/setup_page.bin

.PHONY: sprinter-setup-test sprinter-setup-mame
sprinter-setup-mame: sprinter-smoke-image
	$(PYTHON) tools/test_sprinter_setup_mame.py
	bash tools/run_sprinter_render_mame.sh setup-mame
	@rg -q 'SETUP ACCEPTANCE PASS' $(SPRINTER_BUILD_DIR)/setup-mame/run.log
	@rg -q 'EXIT CONFIRMATION PASS' $(SPRINTER_BUILD_DIR)/setup-mame/run.log

.PHONY: sprinter-snapshot-mame
sprinter-snapshot-mame: sprinter-smoke-image
	$(PYTHON) tools/test_sprinter_snapshot_mame.py
	bash tools/run_sprinter_render_mame.sh snapshot-mame
	rg -q 'SNAPSHOT ACCEPTANCE PASS' $(SPRINTER_BUILD_DIR)/snapshot-mame/run.log
	rg -q 'RESTORE ACCEPTANCE PASS' $(SPRINTER_BUILD_DIR)/snapshot-mame/run.log
	rg -q 'FILE ACCEPTANCE PASS' $(SPRINTER_BUILD_DIR)/snapshot-mame/run.log
	rg -q 'DECISION ACCEPTANCE PASS' $(SPRINTER_BUILD_DIR)/snapshot-mame/run.log
	rg -q 'CAPTURE DISPLAY PASS' $(SPRINTER_BUILD_DIR)/snapshot-mame/run.log
	rg -q 'DRAW CONFIRMATION PASS' $(SPRINTER_BUILD_DIR)/snapshot-mame/run.log
	rg -q 'DIRECT TURN LABEL PASS' $(SPRINTER_BUILD_DIR)/snapshot-mame/run.log

.PHONY: sprinter-recovery-mame
sprinter-recovery-mame: sprinter-smoke-image
	$(PYTHON) tools/test_sprinter_recovery_mame.py
	bash tools/run_sprinter_render_mame.sh recovery-mame
	rg -q 'RECOVERY ACCEPTANCE PASS' $(SPRINTER_BUILD_DIR)/recovery-mame/run.log
	rg -q 'IDENTITY ACCEPTANCE PASS' $(SPRINTER_BUILD_DIR)/recovery-mame/run.log

.PHONY: sprinter-setup-page-check
sprinter-setup-page-check: $(SPRINTER_BUILD_DIR)/setup_page.bin tools/check_sprinter_setup_page.py
	$(PYTHON) tools/check_sprinter_setup_page.py
sprinter-check: sprinter-setup-page-check


.PHONY: sprinter-loading-mame
$(SPRINTER_BUILD_DIR)/preload_loader.sym: $(SPRINTER_LOADER_BIN)
	@test -f $@ || $(SJASMPLUS) --nologo --fullpath $(SJASMPLUS_INCLUDES) --raw=$(SPRINTER_LOADER_BIN) --sym=$@ $(SPRINTER_ASM_DIR)/preload_loader.asm

sprinter-loading-mame: sprinter-smoke-image $(SPRINTER_BUILD_DIR)/preload_loader.sym tools/test_sprinter_loading_mame.py
	$(PYTHON) tools/test_sprinter_loading_mame.py
	SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy bash tools/run_sprinter_render_mame.sh loading-mame
	@grep -q 'LOADING ACCEPTANCE PASS' $(SPRINTER_BUILD_DIR)/loading-mame/run.log
	@grep -q 'LOADING DIAGNOSTICS PASS' $(SPRINTER_BUILD_DIR)/loading-mame/run.log

sprinter-z80-test: $(SPRINTER_BUILD_DIR)/boot_loading.bin

SPRINTER_STJ_HOST_SRC := tests/sprinter/host/test_stj_store.c src/sprinter/stj_save.c \
                         src/sprinter/stj_format.c src/sprinter/recovery_store.c \
                         src/common/savegame/journal.c
$(SPRINTER_BUILD_DIR)/test_stj_store: $(SPRINTER_STJ_HOST_SRC) $(SPRINTER_C_HEADERS) | $(SPRINTER_BUILD_DIR)
	$(CC) -I$(SPRINTER_COMPAT_DIR) $(CFLAGS) -DNETCHESSZX_HOST_TEST -D__z88dk_fastcall= $(SPRINTER_STJ_HOST_SRC) -o $@
.PHONY: sprinter-stj-host-test
sprinter-stj-host-test: $(SPRINTER_BUILD_DIR)/test_stj_store
	$(SPRINTER_BUILD_DIR)/test_stj_store
sprinter-host-test: sprinter-stj-host-test
