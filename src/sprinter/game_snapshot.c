/* FILE and RESTORE domain operations, linked into the WIN3 Setup page.
 * Staging crosses three mapped pages. Only WIN1/WIN2 pointers are passed
 * to overlays or cold-page routines. */
#include <string.h>

#include "sprinter/game_snapshot.h"
#include "spectrum/config/session.h"
#include "spectrum/overlay/overlay_context.h"
#include "spectrum/saveload/saveload.h"
#include "spectrum/session/event.h"
#include "spectrum/transport/link.h"
#include "spectrum/ui/gui.h"

extern uint8_t net_op_busy(void);
extern uint8_t net_send_busy;
extern uint16_t spectrum_gui_log_ply_get(void);
extern void spectrum_gui_reset_move_log(void);
extern void spectrum_gui_reset_chat(void);
extern void net_drop(const char *reason);
extern void selection_clear(void);
extern void saveload_full_redraw(void);
extern void saveload_notify_failed(const char *prefix, uint8_t code);
extern void net_set_turn_label_from_side(void);

extern void restore_net_clear(void);
extern void net_send_failed(void);
extern void takeback_clear(void);
extern void arm_retry(void);
extern uint8_t restore_send_chunks(void);

static void file_notice(const char *message, uint8_t error)
{
    char text[29];

    strcpy(text, message);
    if (error) {
        spectrum_gui_notify(text, 1u);
    } else {
        spectrum_gui_notify_success(text);
    }
}

static void file_io_error(const char *message)
{
    char text[12];

    strcpy(text, message);
    saveload_notify_failed(text,
        spectrum_overlay_context[SPECTRUM_OVL_CTX_SAVELOAD_RESULT]);
}

void local_save_game(const char *name)
{
    spectrum_board_snapshot_t snapshot;
    netchesszx_save_meta_t meta;
    char wire[NETCHESSZX_SAVE_WIRE_B64_SIZE];

    if (net_active && net_op_busy()) {
        file_notice("Finish the pending action", 1u);
        return;
    }
    spectrum_board_snapshot_save(&snapshot);
    meta.ply = spectrum_gui_log_ply_get();
    meta.flags = sprinter_timer_snapshot(meta.timers)
        ? NETCHESSZX_SAVE_FLAG_ACTIVE : 0u;
    if (game_over) {
        meta.flags = game_over;
    }
    if (spectrum_board_check_state() == SPECTRUM_BOARD_CHECK) {
        meta.flags |= NETCHESSZX_SAVE_FLAG_CHECK;
    }
    meta.host_color = net_active ? netchesszx_host_color : NETCHESSZX_SAVE_HOST_WHITE;
    meta.view_flags = spectrum_gui_is_board_flipped();
    if (!spectrum_restore_build_b64(&snapshot, &meta, wire)) {
        file_notice("Save failed:ENCODE", 1u);
    } else if (!spectrum_saveload_write(name, wire)) {
        file_io_error("Save failed");
    } else {
        file_notice("Saved", 0u);
    }
}

static void apply_snapshot(const spectrum_board_snapshot_t *snapshot,
                           const netchesszx_save_meta_t *meta, uint8_t receiving)
{
    uint8_t running;

    spectrum_board_snapshot_restore(snapshot);
    game_over = 0u;
    if (meta->flags & NETCHESSZX_SAVE_FLAG_GAME_OVER) {
        game_over = meta->flags & (NETCHESSZX_SAVE_FLAG_ACTIVE | NETCHESSZX_SAVE_FLAG_GAME_OVER);
    }
    running = (uint8_t)(!game_over && (meta->flags & NETCHESSZX_SAVE_FLAG_ACTIVE));
    sprinter_timer_restore(meta->timers, running);
    sprinter_journal_reset(meta->ply, 1u);
    if (!receiving) {
        spectrum_gui_set_board_view(meta->view_flags);
    }
    selection_clear();
    spectrum_gui_reset_move_log();
    sprinter_log_restored(meta->ply);
    spectrum_gui_reset_chat();
    saveload_full_redraw();
    if (running && !net_active && (meta->flags & NETCHESSZX_SAVE_FLAG_CHECK)) {
        spectrum_gui_set_turn_label(snapshot->side + SPECTRUM_GUI_TURN_WHITE_CHECK);
    } else if (running) {
        net_set_turn_label_from_side();
    } else {
        spectrum_gui_set_turn_label(SPECTRUM_GUI_TURN_CLEAR);
    }
}

static uint8_t apply_network_snapshot(uint8_t receiving)
{
    spectrum_board_snapshot_t snapshot;
    netchesszx_save_meta_t meta;

    if (!spectrum_restore_decode(saveload_b64_pending, &snapshot, &meta) ||
        meta.host_color != netchesszx_host_color) {
        return 0u;
    }
    apply_snapshot(&snapshot, &meta, receiving);
    return 1u;
}

void local_load_game(const char *name)
{
    spectrum_board_snapshot_t snapshot;
    netchesszx_save_meta_t meta;
    char wire[NETCHESSZX_SAVE_WIRE_B64_SIZE];
    char request[] = NETCHESS_PROTO_RESTORE_RQ;

    if (net_active && net_op_busy()) {
        file_notice("Finish the pending action", 1u);
        return;
    }
    if (!spectrum_saveload_read(name, wire)) {
        file_io_error("Load failed");
        return;
    }
    if (!spectrum_restore_decode(wire, &snapshot, &meta)) {
        file_notice("Load failed:DATA", 1u);
        return;
    }
    if (!net_active) {
        apply_snapshot(&snapshot, &meta, 0u);
        file_notice("Loaded", 0u);
        return;
    }
    if (!netchesszx_session_is_host()) {
        file_notice("Only the host can load", 1u);
        return;
    }
    if (meta.host_color != netchesszx_host_color) {
        file_notice("Load failed:HOST COLOR", 1u);
        return;
    }
    if (!spectrum_link_send_text(request)) {
        if (net_send_busy) {
            file_notice("Link busy - try again", 1u);
        } else {
            char reason[] = "Link down";

            net_drop(reason);
        }
        return;
    }
    memcpy(saveload_b64_pending, wire, sizeof(wire));
    restore_rx_mask = RESTORE_TX_PENDING;
    control_retry_count = 0u;
    pending_retry_timer = SPRINTER_RETRY_TICKS;
    file_notice("Sending saved game", 0u);
}


void sprinter_net_restore_event(uint8_t event, const char *payload)
{
    if (event == NETCHESSZX_SESSION_EVENT_RESTORE_RQ) {
        /* S8 step 6: the peer wants to push a loaded game to us. app.c's
           own duplicate/busy guard chain, reduced (no game_over/
           confirm_action -- this section's own header explains why). */
        if (netchesszx_session_is_host()) {
            (void)spectrum_link_send_text(NETCHESS_PROTO_RESTORE_RN);
            return;
        }
        if (restore_rx_mask & RESTORE_RX_APPLIED) {
            restore_net_clear();
        }
        if (restore_prompt_pending) {
            return;
        }
        if (restore_rx_mask & RESTORE_RX_RECEIVE) {
            if (!spectrum_link_send_text(NETCHESS_PROTO_RESTORE_RY)) {
                net_send_failed();
            }
            return;
        }
        if (net_op_busy()) {
            (void)spectrum_link_send_text(NETCHESS_PROTO_RESTORE_RN);
            return;
        }
        restore_prompt_pending = 1u;
        file_notice("Load from opponent? Y/N", 1u);
    } else if (event == NETCHESSZX_SESSION_EVENT_RESTORE_RY) {
        /* Our own pending RQ was accepted -- start sending chunks. A
           stray RY with nothing of ours pending is ignored. */
        if ((restore_rx_mask & RESTORE_TX_PENDING) != 0u) {
            restore_rx_mask = RESTORE_TX_AWAIT_ACK;
            arm_retry();
            if (!restore_send_chunks()) {
                net_send_failed();
            }
        }
    } else if (event == NETCHESSZX_SESSION_EVENT_RESTORE_RN) {
        /* Peer rejected our RQ, NACKed a chunk, or cancelled its own
           pending RQ to us -- either way, nothing of this exchange
           survives it. A stray RN with nothing pending is a no-op. */
        if ((restore_rx_mask & RESTORE_IN_FLIGHT) != 0u || restore_prompt_pending) {
            restore_net_clear();
            file_notice("Load cancelled", 1u);
        }
    } else if (event == NETCHESSZX_SESSION_EVENT_RESTORE_RS) {
        /* The session classifier validates the wire length and grammar. */
        unsigned char chunk;

        if (memcmp(payload, "RS0", 3) != 0 ||
            (payload[3] != '0' && payload[3] != '1') || payload[4] != ' ') {
            return;
        }
        chunk = (unsigned char)(payload[3] - '0');

        if ((restore_rx_mask & RESTORE_RX_APPLIED) != 0u) {
            /* Already applied this exchange: an exact resend re-ACKs RA
               without decoding again; a conflicting one NACKs
               (docs/session-core-contract.md's accepted-restore
               duplicate latch -- the same idea as ACK_MOVE's stale-ACK
               and TAKEBACK's last_accepted_takeback_ply guards). */
            if (memcmp(payload + 5, saveload_b64_pending +
                           (chunk == 0u ? 0u : 30u), 30) == 0) {
                if (!spectrum_link_send_text(NETCHESS_PROTO_RESTORE_RA)) {
                    net_send_failed();
                }
            } else {
                (void)spectrum_link_send_text(NETCHESS_PROTO_RESTORE_RN);
            }
            return;
        }
        if ((restore_rx_mask & RESTORE_RX_RECEIVE) == 0u) {
            /* "RS00/RS01 are accepted only after the receiver has handed
               off RY" (docs/session-core-contract.md) -- a chunk arriving
               before our own RY (or after we declined) is simply
               ignored. */
            return;
        }
        memcpy(saveload_b64_pending + (chunk == 0u ? 0u : 30u), payload + 5,
               30);
        restore_chunk_have = (unsigned char)(restore_chunk_have |
                                             (1u << chunk));
        if (restore_chunk_have != 3u) {
            return;                 /* still waiting for the other half */
        }

        if (!apply_network_snapshot(1u)) {
            (void)spectrum_link_send_text(NETCHESS_PROTO_RESTORE_RN);
            restore_net_clear();
            return;
        }
        takeback_clear();
        file_notice("Loaded from opponent", 0u);
        restore_rx_mask = RESTORE_RX_APPLIED;
        restore_chunk_have = 0u;
        if (!spectrum_link_send_text(NETCHESS_PROTO_RESTORE_RA)) {
            net_send_failed();
        }
    } else if (event == NETCHESSZX_SESSION_EVENT_RESTORE_RA) {
        /* Peer confirms it applied the game we pushed. A stray RA with
           nothing of ours pending is ignored. */
        if ((restore_rx_mask & RESTORE_TX_AWAIT_ACK) != 0u) {
            restore_rx_mask = 0u;
            if (apply_network_snapshot(0u)) {
                takeback_clear();
                file_notice("Loaded", 0u);
            }
        }
    }
}
