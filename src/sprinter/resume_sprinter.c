/* The frame loop calls this after peer polling. DSS scan and replay each
 * yield through recovery_io. Only a confirmed candidate can change play. */
#include <string.h>

#include "sprinter/recovery.h"
#include "sprinter/direct_host.h"
#include "sprinter/setup_sprinter.h"
#include "common/protocol/game_protocol.h"
#include "spectrum/config/session.h"
#include "spectrum/session/event.h"
#include "spectrum/transport/link.h"
#include "spectrum/ui/gui.h"

static uint8_t network_offer;
static uint16_t offered_sequence, offered_instance;
static char offered_snapshot[NETCHESSZX_SAVE_WIRE_B64_SIZE];
extern uint8_t gui_tick_last_frame, frame_counter;
extern void handle_menu_action(uint8_t action);
extern void restore_net_clear(void);
extern uint8_t net_send_busy;
extern void net_drop(const char *reason);

static uint8_t deferred_host(void)
{
    return net_active && netchesszx_session_peer_ready_state &&
           direct_host.start_pending == SPRINTER_START_DEFERRED;
}

static void resume_notice(const char *message)
{
    char text[29];
    strcpy(text, message);
    spectrum_gui_notify(text, 0u);
}

static void end_offer(uint8_t fresh)
{
    sprinter_recovery_io(SPRINTER_RECOVERY_CANCEL, 0);
    sprinter_resume_state = 0u;
    sprinter_stj_pending = 0u;
    if (confirm_action == SPRINTER_CONFIRM_RESUME ||
        confirm_action == SPRINTER_CONFIRM_RESUME_WAIT) confirm_action = 0u;
    if (!fresh) return;
    if (network_offer) {
        direct_host.start_pending = SPRINTER_START_QUEUED;
        direct_host.hello_retries = 0u;
        net_hello_wait = 0u;
    } else {
        /* Reach startup Network Setup only when no local game was resumed. */
        handle_menu_action(SPECTRUM_GUI_KEY_MENU_DISCC);
        gui_tick_last_frame = frame_counter;
        if (!net_active) spectrum_gui_game_timer_start();
    }
}

static uint8_t eligible(const sprinter_recovery_info_t *info)
{
    if (!network_offer) return !(info->flags & SPRINTER_RECOVERY_NETWORK);
    return (info->flags & (SPRINTER_RECOVERY_NETWORK | SPRINTER_RECOVERY_HOST)) ==
           (SPRINTER_RECOVERY_NETWORK | SPRINTER_RECOVERY_HOST) &&
           (uint8_t)((info->flags & SPRINTER_RECOVERY_BLACK) != 0u) ==
           netchesszx_local_color && netchesszx_local_color == netchesszx_host_color;
}

void sprinter_resume_tick(void)
{
    sprinter_recovery_info_t info;
    uint8_t result;

    if (!sprinter_resume_state) {
        if (!deferred_host()) return;
        sprinter_resume_state = SPRINTER_RESUME_NET;
    }
    if (sprinter_resume_state <= SPRINTER_RESUME_NET) {
        network_offer = sprinter_resume_state == SPRINTER_RESUME_NET;
    }
    if (network_offer && !deferred_host()) {
        end_offer(0u);
        return;
    }
    if (sprinter_resume_state == SPRINTER_RESUME_DECLINED) {
        end_offer(1u);
        if (network_offer) resume_notice("Starting new game");
        return;
    }
    if (sprinter_resume_state == SPRINTER_RESUME_CANCEL_REQUEST) {
        if (restore_rx_mask & RESTORE_TX_PENDING) {
            char request[] = NETCHESS_PROTO_RESTORE_RN;
            uint8_t sent = control_retry_count == SPRINTER_REQUEST_UNSENT ||
                           spectrum_link_send_text(request);

            if (!sent && net_send_busy) {
                restore_rx_mask |= RESTORE_TX_WITHDRAW;
                return;
            }
            restore_net_clear();
            end_offer(sent);
            if (!sent) {
                char reason[] = "Recovery link lost";
                net_drop(reason);
            }
            return;
        }
        sprinter_resume_state = SPRINTER_RESUME_EXCHANGE;
    }
    if (sprinter_resume_state == SPRINTER_RESUME_EXCHANGE) {
        if (!(restore_rx_mask & RESTORE_IN_FLIGHT)) {
            end_offer(1u);
        } else if (!(restore_rx_mask & RESTORE_TX_PENDING) &&
                   confirm_action == SPRINTER_CONFIRM_RESUME_WAIT) {
            confirm_action = 0u;
        }
        return;
    }
    if (sprinter_resume_state == SPRINTER_RESUME_OFFER || confirm_action ||
        spectrum_gui_fileui_visible()) return;
    if (sprinter_recovery_working) {
        if (sprinter_recovery_io(SPRINTER_RECOVERY_STEP, 0) != SPRINTER_RECOVERY_OK) {
            end_offer(1u);
            resume_notice("Recovery media error");
        }
        return;
    }
    result = sprinter_recovery_io(sprinter_resume_state == SPRINTER_RESUME_STAGE
                ? SPRINTER_RECOVERY_STAGE_TICK : SPRINTER_RECOVERY_PROBE_TICK, &info);
    if (result == SPRINTER_RECOVERY_MORE || result == SPRINTER_RECOVERY_BUSY) return;
    if (result != SPRINTER_RECOVERY_OK || !eligible(&info)) {
        end_offer(1u);
        if (result == SPRINTER_RECOVERY_IO) resume_notice("Recovery media error");
        if (result == SPRINTER_RECOVERY_INVALID) resume_notice("Invalid checkpoint");
        if (result == SPRINTER_RECOVERY_OK && network_offer) resume_notice("Recovery seat mismatch");
        return;
    }
    if (sprinter_resume_state != SPRINTER_RESUME_STAGE ||
        offered_sequence != info.sequence || offered_instance != info.instance ||
        memcmp(offered_snapshot, info.snapshot, sizeof(offered_snapshot))) {
        offered_sequence = info.sequence;
        offered_instance = info.instance;
        memcpy(offered_snapshot, info.snapshot, sizeof(offered_snapshot));
        sprinter_stj_pending = 0u;
        sprinter_resume_state = SPRINTER_RESUME_OFFER;
        confirm_action = SPRINTER_CONFIRM_RESUME;
    } else if (sprinter_resume_snapshot(info.snapshot)) {
        sprinter_resume_state = network_offer ? SPRINTER_RESUME_EXCHANGE : 0u;
        if (network_offer) confirm_action = SPRINTER_CONFIRM_RESUME_WAIT;
    } else if (!network_offer || deferred_host()) {
        end_offer(1u);
    }
}
