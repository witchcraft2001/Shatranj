/* Sprinter Setup page. UI calls and polling have separate state: polling
 * never touches the shared overlay context or the renderer's staging area. */
#include "sprinter/setup_sprinter.h"
#include "sprinter/setup_model.h"
#include "sprinter/ui_sprinter.h"
#include "spectrum/lowram_map.h"
#include "spectrum/ui/gui.h"
#include <string.h>
extern uint8_t esx_handle;
extern uint16_t esx_count, esx_result;
#ifdef SPRINTER_HOST_TEST
typedef uintptr_t io_address;
extern uintptr_t esx_buf;
#else
typedef uint16_t io_address;
extern uint16_t esx_buf;
#endif
extern void esx_fopen(const char *) __z88dk_fastcall;
extern void esx_fcreate(const char *) __z88dk_fastcall;
extern void esx_fread(void), esx_fwrite(void);
extern uint8_t esx_fclose(void);
extern const char *spectrum_platform_save_dir(void);
extern void spectrum_render_fileui_frame(void);
extern void spectrum_render_ikkle_at(const char *) __z88dk_fastcall;
extern uint16_t pad_read(uint16_t) __z88dk_fastcall;
extern void pad_stop(void);
extern uint8_t frame_counter;
#ifdef SPRINTER_HOST_TEST
static char stage[160];
#else
#define stage ((char *)NETCHESSZX_LOWRAM_OVERLAY_SCRATCH_ADDR)
#endif
static sprinter_settings active, draft;
static uint8_t focus, last_frame, held, repeat, armed, startup;
static char path[84];
static const char *labels[] = {"Keyboard", "Sega / Kempston port", "Sega / LPT", "ISA SprinterJoy"};
static void row(uint8_t n, const char *text, uint8_t selected) {
    stage[0] = n+5; stage[1] = 1; stage[2] = selected ? SPRINTER_UI_ATTR_FOCUS : 6;
    strcpy(stage+3, text);
    spectrum_render_ikkle_at(stage);
}
static void paint(void) {
    spectrum_render_fileui_frame();
    row(0, startup ? "SELECT CONTROLLER" : "SETUP", 0);
    row(2, "Controller", 0);
    strcpy(stage+64, "< "); strcat(stage+64, labels[draft.controller]); strcat(stage+64, " >");
    row(3, stage+64, focus == 0);
    if (draft.controller == INPUT_ISA) {
        row(5, draft.slot ? "ISA slot          < 2 >" : "ISA slot          < 1 >", focus == 1);
        row(6, draft.port ? "Controller port   < 2 >" : "Controller port   < 1 >", focus == 2);
    }
    row(9, "Save", focus == 3); row(10, "Apply", focus == 4); row(11, "Cancel", focus == 5);
    row(13, "Arrows: change   Enter: select   Esc: cancel", 0);
}
void input_stop(void) { pad_stop(); held = repeat = 0; armed = 0; }
static void apply(void) {
    input_stop(); active = draft;
    /* Do not treat the button that closed Setup as a fresh board action. */
    last_frame = frame_counter;
}
void setup_init(void) {
    uint16_t count;
    uint8_t failed;
    active.controller = active.slot = active.port = 0;
    held = repeat = armed = focus = 0;
    last_frame = frame_counter;
    strcpy(path, spectrum_platform_save_dir()); strcat(path, "SHATRANJ.CFG");
    esx_fopen(path);
    if (!esx_handle) return;
    esx_buf = (io_address)stage; esx_count = 128;
    esx_fread(); count = esx_result; failed = esx_fclose();
    if (!failed && count < 128) {
        stage[count] = 0;
        if (strlen(stage) == count && settings_parse(stage, &active)) return;
    }
    active.controller = active.slot = active.port = 0;
    strcpy(stage, "Invalid settings: Keyboard");
    spectrum_gui_notify(stage, 1);
}
void setup_open(void) { draft = active; focus = 0; paint(); }
#ifndef SPRINTER_HOST_TEST
extern void frame_wait(void);
extern void key_poll(void);
extern uint8_t key_code;

void setup_startup(void)
{
    uint8_t key;

    startup = 1u;
    key_code = 0u;
    setup_open();
    for (;;) {
        frame_wait();
        key_poll();
        key = key_code;
        key_code = 0u;
        if (!key) key = input_poll();
        if (key == SPRINTER_PAD_CANCEL) key = 0x8au;
        if (key && setup_key(key)) break;
    }
    startup = 0u;
}
#endif

uint8_t setup_key(uint8_t key) __z88dk_fastcall {
    uint8_t failed;
    uint16_t count;
    if (key == 0x8a || key == 0x90) return 1;
    if (key == 0x81 || key == 0x82) {
        do { focus = key == 0x81 ? (focus ? focus-1 : 5) : (focus+1)%6; }
        while (draft.controller != INPUT_ISA && (focus == 1 || focus == 2));
    } else if (key == '<' || key == '>' || key == 0x83 || key == 0x84) {
        if (!focus) draft.controller = (draft.controller + ((key == '<' || key == 0x83) ? 3 : 1))%4;
        else if (focus == 1) draft.slot ^= 1;
        else if (focus == 2) draft.port ^= 1;
    } else if (key == 13 || key == 32) {
        if (focus == 5) return 1;
        if (startup && focus < 3u) { apply(); return 1; }
        if (focus == 3) {
            settings_format(stage, &draft); count = strlen(stage);
            esx_fcreate(path);
            if (!esx_handle) { row(14, "Save failed: open", 0); return 0; }
            esx_buf = (io_address)stage; esx_count = count; esx_fwrite();
            failed = esx_result != count;
            if (esx_fclose()) failed = 1;
            if (failed) { row(14, "Save failed: write/close", 0); return 0; }
        }
        if (focus == 3 || focus == 4) { apply(); return 1; }
    }
    paint(); return 0;
}
/* Raw low byte R,L,D,U,B,C,A,Start; high byte is a validated type. */
uint8_t input_poll(void) {
    uint16_t raw;
    uint8_t now, elapsed, pressed, buttons, directions;
    if (!active.controller) return 0;
    now = frame_counter; elapsed = now-last_frame;
    if (!elapsed) return 0;
    last_frame = now;
    raw = pad_read(active.controller | ((uint16_t)(active.slot | (active.port<<1))<<8));
    buttons = (uint8_t)raw;
    if (!(raw >> 8)) { held = repeat = armed = 0; return 0; }
    if (!armed) { if (!buttons) armed = 1; held = buttons; return 0; }
    pressed = buttons & ~held;
    directions = buttons & 15;
    if (directions != (held & 15)) repeat = 15;
    else if (directions) {
        if (elapsed >= repeat) { pressed |= directions; repeat = 5; }
        else repeat -= elapsed;
    }
    held = buttons;
    if (pressed & 0x20) return 0x94;
    if (pressed & 0x80) return 0x90;
    if (pressed & 0x50) return 32;
    if ((pressed & 12) == 8) return 0x81;
    if ((pressed & 12) == 4) return 0x82;
    if ((pressed & 3) == 2) return 0x83;
    if ((pressed & 3) == 1) return 0x84;
    return 0;
}
