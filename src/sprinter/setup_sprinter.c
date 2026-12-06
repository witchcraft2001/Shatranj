/* Sprinter Setup page. UI calls and polling have separate state: polling
 * never touches the shared overlay context or the renderer's staging area. */
#include "sprinter/setup_sprinter.h"
#include "sprinter/identity.h"
#include "sprinter/setup_model.h"
#include "sprinter/ui_sprinter.h"
#include "spectrum/lowram_map.h"
#include "spectrum/ui/gui.h"
#include <string.h>
#ifndef SPRINTER_HOST_TEST
#include "spectrum/config/session.h"
#include "sprinter/direct_host.h"
#endif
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
enum { CONTROLLER, NAME, SAVE, APPLY, CANCEL, FIELD_COUNT };
#define CHOICE_COUNT 7u
static uint8_t choice, available;
static uint8_t focus, last_frame, held, repeat, armed, startup, editing;
static char previous_name[NETCHESS_PLAYER_NAME_SIZE];
static char path[84];
static const char *const labels[] = {
    "Keyboard", "Sega / Kempston port", "Sega / LPT",
    "SprinterJoy 1", "SprinterJoy 2", "SprinterJoy 1", "SprinterJoy 2"
};

static uint16_t pad_address(uint8_t option)
{
    if (option < INPUT_ISA) return option;
    option -= INPUT_ISA;
    return INPUT_ISA | ((uint16_t)option << 8);
}

static uint8_t controller_choice(void)
{
    if (active.controller != INPUT_ISA) return active.controller;
    return INPUT_ISA + active.slot + (active.port << 1);
}

static uint8_t detect_type(uint8_t option)
{
    uint8_t type = pad_read(pad_address(option)) >> 8;

    /* A constant five-bit Kempston reading cannot prove a pad is present. */
    return type < 3u ? type : 0u;
}

static void scan_controllers(void)
{
    uint8_t option, types[CHOICE_COUNT];
#ifndef SPRINTER_HOST_TEST
    extern void frame_wait(void);
#endif

    for (option = 1u; option < CHOICE_COUNT; ++option) types[option] = detect_type(option);
#ifndef SPRINTER_HOST_TEST
    frame_wait();
#endif
    available = 1u;
    for (option = 1u; option < CHOICE_COUNT; ++option) {
        if (types[option] && types[option] == detect_type(option)) available |= 1u << option;
    }
    if (!(available & (1u << controller_choice()))) active.controller = INPUT_KEYBOARD;
}

static void row(uint8_t n, const char *text, uint8_t selected) {
    stage[0] = n+5; stage[1] = 1; stage[2] = selected ? SPRINTER_UI_ATTR_FOCUS : 6;
    strcpy(stage+3, text);
    spectrum_render_ikkle_at(stage);
}
static void paint(void) {
    spectrum_render_fileui_frame();
    row(0, startup ? "SELECT CONTROLLER" : "SETUP", 0);
    row(2, "Controller", 0);
    strcpy(stage+64, available == 1u ? "" : "< ");
    strcat(stage+64, labels[choice]);
    if (choice >= INPUT_ISA) {
        strcat(stage+64, choice & 1u ? " (ISA 1)" : " (ISA 2)");
    }
    if (available != 1u) strcat(stage+64, " >");
    row(3, stage+64, focus == 0);
    if (!startup) {
        strcpy(stage+64, "Name  <");
        strcat(stage+64, draft.name);
        strcat(stage+64, editing ? "|>" : ">");
        row(8, stage+64, focus == NAME);
    }
    row(9, "Save", focus == SAVE); row(10, "Apply", focus == APPLY); row(11, "Cancel", focus == CANCEL);
    row(13, editing ? "Type name   Enter: accept   Esc: cancel" :
        "Arrows: change   Enter: select   Esc: cancel", 0);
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
    memset(&active, 0, sizeof(active));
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
    memset(&active, 0, sizeof(active));
    strcpy(stage, "Invalid settings: Keyboard");
    spectrum_gui_notify(stage, 1);
}
void setup_open(void)
{
    scan_controllers();
    input_stop();
    draft = active;
    choice = controller_choice();
    focus = CONTROLLER;
    editing = 0;
    paint();
}

/* The name is copied while the Setup page is mapped. Its caller supplies
 * a buffer in always-mapped RAM or in this page. */
void sprinter_copy_player_name(char *name)
{
    strcpy(name, active.name);
}

static void edit_name(uint8_t key)
{
    uint8_t length = (uint8_t)strlen(draft.name);

    if (key == 0x8au || key == 0x90u) {
        strcpy(draft.name, previous_name);
        editing = 0u;
    } else if (key == 13u || key == 32u) {
        editing = 0u;
    } else if (key == 8u) {
        if (length) draft.name[length - 1u] = '\0';
    } else {
        if (key >= 'a' && key <= 'z') key -= 'a' - 'A';
        if (length == NETCHESS_PLAYER_NAME_MAX || !NETCHESS_PLAYER_NAME_CHAR_OK(key)) return;
        draft.name[length++] = key;
        draft.name[length] = '\0';
    }
    paint();
}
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
    if (editing) { edit_name(key); return 0; }
    if (key == 0x8a || key == 0x90) return 1;
    if (key == 0x81 || key == 0x82) {
        do { focus = key == 0x81 ? (focus ? focus-1 : CANCEL) : (focus+1)%FIELD_COUNT; }
        while (startup && focus == NAME);
    } else if (key == '<' || key == '>' || key == 0x83 || key == 0x84) {
        if (focus == CONTROLLER) {
            uint8_t step = 1u;
            if (key == '<' || key == 0x83) step = CHOICE_COUNT - 1u;
            do { choice = (choice + step) % CHOICE_COUNT; }
            while (!(available & (1u << choice)));
        }
    } else if (key == 13 || key == 32) {
        if (focus == CANCEL) return 1;
        if (focus == SAVE || focus == APPLY || (startup && focus == CONTROLLER)) {
            scan_controllers();
            if (!(available & (1u << choice))) {
                choice = controller_choice();
                focus = CONTROLLER;
                paint();
                row(14, "Controller disconnected", 0);
                return 0;
            }
            draft.controller = choice < INPUT_ISA ? choice : INPUT_ISA;
            if (choice >= INPUT_ISA) {
                draft.slot = (choice - INPUT_ISA) & 1u;
                draft.port = (choice - INPUT_ISA) >> 1;
            }
            if (startup && focus == CONTROLLER) { apply(); return 1; }
        }
        if (focus == NAME) {
            strcpy(previous_name, draft.name);
            editing = 1u;
        }
        if (focus == SAVE) {
            settings_format(stage, &draft); count = strlen(stage);
            esx_fcreate(path);
            if (!esx_handle) { row(14, "Save failed: open", 0); return 0; }
            esx_buf = (io_address)stage; esx_count = count; esx_fwrite();
            failed = esx_result != count;
            if (esx_fclose()) failed = 1;
            if (failed) { row(14, "Save failed: write/close", 0); return 0; }
        }
        if (focus == SAVE || focus == APPLY) { apply(); return 1; }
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
    raw = pad_read(pad_address(controller_choice()));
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

#ifndef SPRINTER_HOST_TEST
extern uint8_t net_active;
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
#endif
