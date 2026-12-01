/* Infrequent resident utilities, relocated to the Setup page for WIN1 space.
 * Strings passed through a rendering thunk must be staged in WIN2. */
#include <string.h>
#include "spectrum/ui/gui.h"
#include "spectrum/config/session.h"
#include "spectrum/overlay/overlay_context.h"
#include "sprinter/setup_sprinter.h"
#include "sprinter/direct_host.h"
#include "sprinter/ui_sprinter.h"
#include "sprinter/game_snapshot.h"
#include "sprinter/recovery.h"
#include "spectrum/fileui/fileui.h"

extern unsigned char net_active;
extern void frame_wait(void), exit_stand(void), input_stop(void);
extern void handle_menu_action(unsigned char);


/* Rebuild the status band and turn label from the current association. */
extern void net_set_turn_label_from_side(void), net_status_idle(void);
void net_status_refresh(void) {
    char direct_status[8];

    if (!net_active) {
        net_status_idle();
    } else if (net_peer_known) {
        spectrum_gui_set_connected(2u);
        if (netchesszx_transport_is_mqtt()) {
            spectrum_gui_set_status(sprinter_room_status);
        } else {
            strcpy(direct_status, netchesszx_local_side_name());
            spectrum_gui_set_status(direct_status);
        }
    } else if (netchesszx_transport_is_mqtt()) {
        spectrum_gui_set_connected(1u);
        spectrum_gui_set_status(sprinter_room_status + SPRINTER_SIDE_WIDTH + 1u);
    } else {
        spectrum_gui_set_connected(2u);
        strcpy(direct_status, "WAITING");
        spectrum_gui_set_status(direct_status);
    }
    net_set_turn_label_from_side();
}

static void recovery_flush(char *text)
{
    uint8_t steps = 180u;

    while (sprinter_recovery_events || sprinter_recovery_working) {
        if (!steps-- || sprinter_recovery_io(SPRINTER_RECOVERY_STEP, 0) != SPRINTER_RECOVERY_OK) {
            strcpy(text, "Recovery retirement failed");
            spectrum_gui_notify(text, 1u);
            frame_wait();
            frame_wait();
            return;
        }
    }
}


static void exit_now(void) {
    /* Acknowledge the Y on screen BEFORE the teardown, and give it two
       frames to get there. Every painter in this port writes the BACK
       buffer and frame_wait is what flips it, so one frame_wait makes the
       message visible and the second leaves both buffers holding it.
       Without this the tester presses Y and watches an unchanged board
       with the prompt still up for as long as the teardown takes -- a live
       session's BYE/offline presence goes through the busy-retry ladder,
       ng_shutdown unloads the DLL, and DSS itself reloads its shell from
       disk after DSS_EXIT (S9 MAME run 2026-08-16). The status band gets it too: it is
       the widest, most obvious text cell on screen, and nothing repaints
       it again before the video mode is restored. */
    char *text = (char *)NETCHESSZX_LOWRAM_OVERLAY_SCRATCH_ADDR;
    strcpy(text, "EXITING");
    spectrum_gui_set_status(text);
    strcpy(text, "Exiting to DSS...");
    spectrum_gui_notify(text, 0u);
    frame_wait();
    frame_wait();
    sprinter_recovery_end();
    if (net_active) {
        handle_menu_action(SPECTRUM_GUI_KEY_MENU_DISCC);
    }
    recovery_flush(text);
    input_stop();
    exit_stand();          /* does not return */
}

void confirm_key(uint8_t key) __z88dk_fastcall
{
    char *text = (char *)NETCHESSZX_LOWRAM_OVERLAY_SCRATCH_ADDR;
    const char *notice = (const char *)NETCHESSZX_LOWRAM_INPUT_HISTORY_END;
    uint8_t action = confirm_action;

    if (action == SPRINTER_CONFIRM_DISCONNECT && !net_active) {
        confirm_action = 0u;
        return;
    }
    if (key == 'y' || key == 'Y') {
        if (action == SPRINTER_CONFIRM_RESUME_WAIT) return;
        confirm_action = 0u;
        if (action == SPRINTER_CONFIRM_RESUME) {
            sprinter_resume_state = SPRINTER_RESUME_STAGE;
        } else if (action == SPRINTER_CONFIRM_EXIT) {
            exit_now();
        } else if (action == SPRINTER_CONFIRM_DISCONNECT) {
            handle_menu_action(SPECTRUM_GUI_KEY_MENU_DISCC);
        } else {
            if (action == SPRINTER_CONFIRM_ERASE) {
                local_erase_game(spectrum_fileui_selected_name());
            } else {
                local_save_game(spectrum_fileui_selected_name());
            }
            spectrum_fileui_rerender();
        }
    } else if (key == 'n' || key == 'N' ||
               (key == 0x8au && action >= SPRINTER_CONFIRM_OVERWRITE)) {
        confirm_action = 0u;
        if (action == SPRINTER_CONFIRM_RESUME) sprinter_resume_state = SPRINTER_RESUME_DECLINED;
        if (action == SPRINTER_CONFIRM_RESUME_WAIT) sprinter_resume_state = SPRINTER_RESUME_CANCEL_REQUEST;
        text[0] = '\0';
        spectrum_gui_notify(text, 0u);
    } else {
        const char *prompt;

        if (action == SPRINTER_CONFIRM_EXIT) prompt = "Exit to DSS? Y/N";
        else if (action == SPRINTER_CONFIRM_DISCONNECT) prompt = "Disconnect? Y/N";
        else if (action == SPRINTER_CONFIRM_RESUME) prompt = "Resume last game? Y/N";
        else if (action == SPRINTER_CONFIRM_RESUME_WAIT) prompt = "Waiting for peer. N cancels";
        else if (action == SPRINTER_CONFIRM_ERASE) prompt = "Erase save? Y/N";
        else prompt = "Overwrite save? Y/N";
        /* Network events can replace the notice while a prompt is active. */
        if (strcmp(notice, prompt) != 0) {
            strcpy(text, prompt);
            spectrum_gui_notify(text, 1u);
        }
    }
}

static uint8_t recovery_played;

void sprinter_recovery_changed(void)
{
    sprinter_recovery_ack_wait = 0u;
    sprinter_recovery_seat = 0u;
    if (net_active) {
        sprinter_recovery_seat = SPRINTER_RECOVERY_NETWORK |
            (netchesszx_session_is_host() ? SPRINTER_RECOVERY_HOST : 0u) |
            (netchesszx_local_is_white() ? 0u : SPRINTER_RECOVERY_BLACK);
    }
    recovery_played = 1u;
    sprinter_recovery_events |= SPRINTER_RECOVERY_DIRTY;
}

void sprinter_recovery_retry(void)
{
    if (recovery_played) sprinter_recovery_events |= SPRINTER_RECOVERY_DIRTY;
}

void sprinter_recovery_detach(void)
{
    recovery_played = 0u;
    sprinter_recovery_ack_wait = 0u;
    sprinter_recovery_events &= SPRINTER_RECOVERY_RETIRE;
}

void sprinter_recovery_end(void)
{
    if (recovery_played) sprinter_recovery_events = SPRINTER_RECOVERY_RETIRE;
    sprinter_recovery_detach();
}
