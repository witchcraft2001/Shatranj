/* Infrequent resident utilities, relocated to the Setup page for WIN1 space.
 * Strings passed through a rendering thunk must be staged in WIN2. */
#include <string.h>
#include "spectrum/ui/gui.h"
#include "spectrum/overlay/overlay_context.h"
#include "sprinter/setup_sprinter.h"
extern const char *spectrum_platform_last_dss_error_text(void);
static const char *saveload_result_code_text(unsigned char code) {
    if (code == SPECTRUM_OVL_SAVELOAD_ERR_NAME) {
        return "NAME";
    }
    if (code == SPECTRUM_OVL_SAVELOAD_ERR_OPEN) {
        return "OPEN";
    }
    if (code == SPECTRUM_OVL_SAVELOAD_ERR_IO) {
        return "IO";
    }
    if (code == SPECTRUM_OVL_SAVELOAD_ERR_DATA) {
        return "DATA";
    }
    return "?";
}

void saveload_notify_failed(const char *prefix, unsigned char code) {
    char *msg = (char *)NETCHESSZX_LOWRAM_OVERLAY_SCRATCH_ADDR;
    char *q = msg;
    const char *p;
    const char *reason = saveload_result_code_text(code);

    for (p = prefix; *p; ++p) {
        *q++ = *p;
    }
    *q++ = ':';
    for (p = reason; *p; ++p) {
        *q++ = *p;
    }
    /* S6 round 5: NAME/OPEN/IO come from an esx_* call that could have hit
       dfio_dss's RST -- append the raw DSS error number too
       (dss_errors.z80's own numbering, e.g. 24 = write protected, 10 = no
       free space) so a code alone doesn't force yet another guessing
       round. NAME/DATA never reach dfio_dss (local checks only), so the
       number would be stale there -- skip it. Formatting itself lives in
       dss_fileio.asm (spectrum_platform_last_dss_error_text's own
       comment) -- this is a plain char copy, no arithmetic here. */
    if (code == SPECTRUM_OVL_SAVELOAD_ERR_OPEN ||
        code == SPECTRUM_OVL_SAVELOAD_ERR_IO) {
        *q++ = ':';
        for (p = spectrum_platform_last_dss_error_text(); *p; ++p) {
            *q++ = *p;
        }
    }
    *q = '\0';
    spectrum_gui_notify(msg, 1u);
}


extern unsigned char net_active;
extern void frame_wait(void), exit_stand(void), input_stop(void);
extern void handle_menu_action(unsigned char);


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
    if (net_active) {
        handle_menu_action(SPECTRUM_GUI_KEY_MENU_DISCC);
    }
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
        confirm_action = 0u;
        if (action == SPRINTER_CONFIRM_EXIT) {
            exit_now();
        } else {
            handle_menu_action(SPECTRUM_GUI_KEY_MENU_DISCC);
        }
    } else if (key == 'n' || key == 'N') {
        confirm_action = 0u;
        text[0] = '\0';
        spectrum_gui_notify(text, 0u);
    } else {
        const char *prompt = action == SPRINTER_CONFIRM_EXIT
            ? "Exit to DSS? Y/N" : "Disconnect? Y/N";
        /* Network events can replace the notice while a prompt is active. */
        if (strcmp(notice, prompt) != 0) {
            strcpy(text, prompt);
            spectrum_gui_notify(text, 1u);
        }
    }
}
