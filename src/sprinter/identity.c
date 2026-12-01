#include <string.h>
#include "common/protocol/platform_protocol.h"
#include "spectrum/config/session.h"
#include "spectrum/session/event.h"
#include "spectrum/transport/link.h"
#include "spectrum/ui/gui.h"
#include "spectrum/ui/info_panel.h"
#include "sprinter/identity.h"

extern unsigned char net_send_busy;
extern uint8_t sprinter_send_advisory(const char *text);
extern void sprinter_render_player_headers(const char *const *labels) __z88dk_fastcall;

static char name_line[NETCHESS_PROTO_NAME_PREFIX_LEN + NETCHESS_PLAYER_NAME_SIZE];
static char peer_name[NETCHESS_PLAYER_NAME_SIZE];
static uint8_t peer_platform, announced, attempts;

void spectrum_info_show_game(void)
{
    const char *labels[3];
    const char *local = name_line + NETCHESS_PROTO_NAME_PREFIX_LEN;

    labels[0] = "White";
    labels[1] = "Black";
    if (*local) labels[netchesszx_local_color] = local;
    if (*peer_name) labels[netchesszx_local_color ^ 1u] = peer_name;
    labels[2] = netchess_proto_mach_code(peer_platform);
    sprinter_render_player_headers(labels);
}

static void repaint_headers(void)
{
    if (!spectrum_gui_fileui_visible()) spectrum_info_show_game();
}

void sprinter_identity_reset(void)
{
    uint8_t repaint = name_line[NETCHESS_PROTO_NAME_PREFIX_LEN] || *peer_name || peer_platform;

    name_line[NETCHESS_PROTO_NAME_PREFIX_LEN] = '\0';
    *peer_name = '\0';
    peer_platform = announced = attempts = 0u;
    if (repaint) repaint_headers();
}

void sprinter_identity_receive(const char *payload)
{
    const char *name;
    uint8_t platform;

    if (!netchesszx_session_peer_ready_state) return;
    if (netchesszx_transport_is_mqtt()) {
        uint8_t inbound = SPECTRUM_LINK_PAYLOAD_GAME_ROUTE;

        if (netchesszx_local_is_white()) inbound |= SPECTRUM_LINK_PAYLOAD_FROM_BLACK;
        if (spectrum_link_payload_flags() != inbound) return;
    }

    name = netchess_proto_name_tail(payload);
    if (name) {
        if (strcmp(peer_name, name)) {
            strcpy(peer_name, name);
            repaint_headers();
        }
    } else {
        platform = netchess_proto_parse_mach(payload);
        if (platform && platform != peer_platform) {
            peer_platform = platform;
            repaint_headers();
        }
    }
}

void sprinter_identity_tick(void)
{
    if (!netchesszx_session_peer_ready_state) return;
    if (!announced) {
        announced = 1u;
        memcpy(name_line, NETCHESS_PROTO_NAME_PREFIX, NETCHESS_PROTO_NAME_PREFIX_LEN);
        sprinter_copy_player_name(name_line + NETCHESS_PROTO_NAME_PREFIX_LEN);
        if (name_line[NETCHESS_PROTO_NAME_PREFIX_LEN]) {
            attempts = 2u;
            repaint_headers();
        }
    }
    if (attempts) {
        --attempts;
        if (sprinter_send_advisory(name_line) || !net_send_busy) attempts = 0u;
    }
}
