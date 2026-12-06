/* Infrequent resident utilities, linked into the recovery page.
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
extern void net_control_key(unsigned char);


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

static void paint_prompt(const char *prompt)
{
    char *text = (char *)NETCHESSZX_LOWRAM_OVERLAY_SCRATCH_ADDR;
    const char *notice = (const char *)NETCHESSZX_LOWRAM_INPUT_HISTORY_END;

    /* Refresh only when focus changes or a network event replaced the notice. */
    if (strcmp(notice, prompt) != 0) {
        strcpy(text, prompt);
        spectrum_gui_notify(text, 1u);
    }
}

static uint8_t confirm_choice(uint8_t key, uint8_t *choice, uint8_t draw)
{
    if (key == 0x83u || key == 0x81u) *choice = SPRINTER_DRAW_YES;
    if (key == 0x84u || key == 0x82u) *choice = SPRINTER_DRAW_NO;
    if (key == 0x8au) return 'n';
    if (key == 13u || key == 32u) return *choice == SPRINTER_DRAW_YES ? 'y' : 'n';
    if (key == 'y' || key == 'Y' || key == 'n' || key == 'N') return key;
    if (draw) {
        paint_prompt(*choice == SPRINTER_DRAW_YES ?
                     "Draw offer? [Yes] No (Y/N)" : "Draw offer? Yes [No] (Y/N)");
    } else {
        paint_prompt(*choice == SPRINTER_DRAW_YES ?
                     "Exit to DSS? [Yes] No (Y/N)" : "Exit to DSS? Yes [No] (Y/N)");
    }
    return 0u;
}

void confirm_key(uint8_t key) __z88dk_fastcall
{
    static uint8_t exit_choice;
    char *text = (char *)NETCHESSZX_LOWRAM_OVERLAY_SCRATCH_ADDR;
    uint8_t action = confirm_action;

    if (!action) {
        if (sprinter_draw_prompt) {
            key = confirm_choice(key, &sprinter_draw_prompt, 1u);
            if (key) net_control_key(key);
        }
        return;
    }
    if (action == SPRINTER_CONFIRM_EXIT) {
        key = confirm_choice(key, &exit_choice, 0u);
        if (!key) return;
        exit_choice = SPRINTER_DRAW_NO;
    } else if (key == 32u) {
        key = 'y';
    }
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
               key == 0x8au) {
        confirm_action = 0u;
        if (action == SPRINTER_CONFIRM_RESUME) sprinter_resume_state = SPRINTER_RESUME_DECLINED;
        if (action == SPRINTER_CONFIRM_RESUME_WAIT) sprinter_resume_state = SPRINTER_RESUME_CANCEL_REQUEST;
        text[0] = '\0';
        spectrum_gui_notify(text, 0u);
    } else {
        const char *prompt;

        if (action == SPRINTER_CONFIRM_DISCONNECT) prompt = "Disconnect? Y/N";
        else if (action == SPRINTER_CONFIRM_RESUME) prompt = "Resume last game? Y/N";
        else if (action == SPRINTER_CONFIRM_RESUME_WAIT) prompt = "Waiting for peer. N cancels";
        else if (action == SPRINTER_CONFIRM_ERASE) prompt = "Erase save? Y/N";
        else prompt = "Overwrite save? Y/N";
        paint_prompt(prompt);
    }
}
