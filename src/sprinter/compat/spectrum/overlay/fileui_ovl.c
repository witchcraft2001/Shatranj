#ifdef NETCHESSZX_SPRINTER
#include <string.h>
#endif
/*
 * fileui_ovl.c -- FILE browser overlay: single-column saved-game list
 * inside the board frame, 10 slots with name plus FAT date/time taken
 * straight from the esxDOS directory entry (no extra file I/O). Rows come
 * from a /SYS/CONFIG scan (*.STJ, size>0); remaining slots are free and
 * saving there auto-names NNYMDHMM, where YMDHMM encodes date/time.
 *
 * Cursor navigation is handled by the resident spectrum/fileui module so
 * moving around never reloads this overlay; the overlay only renders the
 * list (RENDER, ctx KEY byte = 1 for list-only refresh without the frame
 * wipe) and resolves the selected/generated file name (PICK).
 */

#include "spectrum/overlay/overlay_api.h"
#include "spectrum/overlay/overlay_context.h"
/* Resident render helpers (declared locally: overlays do not include
   spectrum/ui headers; the capabilities policy governs these imports). */
void spectrum_render_ikkle_at(const char *spec) __z88dk_fastcall;
void spectrum_render_fileui_frame(void);
void spectrum_render_fileui_select(uint16_t slot_on) __z88dk_fastcall;

extern uint8_t spectrum_fileui_count;
extern uint16_t spectrum_fileui_used_mask;
extern uint8_t esx_handle;
extern uint16_t esx_buf;
extern uint16_t esx_count;
extern uint16_t esx_result;
void esx_fopen(const char *path) __z88dk_fastcall;
uint8_t esx_fclose(void);
void esx_opendir(const char *path) __z88dk_fastcall;
void esx_readdir(void);

#define FILEUI_SLOTS 10u
#define FILEUI_NAME_MAX 8u
#define FILEUI_LINE_WIDTH 24u

#define FILEUI_ROW_HEADER 5u
#define FILEUI_ROW_LEGEND 7u
#define FILEUI_ROW_FIRST 9u
#define FILEUI_ROW_FOOTER 20u

#define FILEUI_COL_ITEM 4u
#define FILEUI_COL_HEADER 12u
#define FILEUI_COL_FOOTER 6u

#define FILEUI_ATTR_HEADER 0x38u
#define FILEUI_ATTR_LEGEND 0x06u
#define FILEUI_ATTR_SAVED 0x05u
#define FILEUI_ATTR_FREE 0x07u
#define FILEUI_ATTR_FOOTER 0x06u

/* esxDOS F_READDIR short entry: attr byte, ASCIIZ 8.3 name, 2 bytes time,
   2 bytes date, 4 bytes size. */
#define FILEUI_DIRENT_MAX 24u
#define FILEUI_ATTR_DIR 0x10u

#ifdef NETCHESSZX_SPRINTER
#include "sprinter/ui_sprinter.h"

/* Keep the row text in the mapped overlay for focus changes. Navigation
   repaints two cached rows without rescanning the directory. */
static char fileui_lines[FILEUI_SLOTS][FILEUI_LINE_WIDTH + 1u];
static char slot_names[FILEUI_SLOTS][FILEUI_NAME_MAX + 1u];
static unsigned char slot_stamps[FILEUI_SLOTS][4];
static uint8_t slot_backup[FILEUI_SLOTS];

/* Sprinter has no fixed config directory: saves live next to the EXE
   (spectrum_platform_save_dir(), same S6 decision as saveload_ovl.c's own
   ifdef). fileui_dir is referenced by value at every call site below, so a
   macro expanding to the resolved pointer is a drop-in replacement. */
extern const char *spectrum_platform_save_dir(void);
#define fileui_dir spectrum_platform_save_dir()
#else
static char fileui_dir[] = "/SYS/CONFIG";
#endif
static unsigned char fileui_name_stamp[4];

/* FAT stamp (time lo/hi, date lo/hi) of the entry accepted last by
   fileui_entry_stj; points into the caller's dirent buffer. */
static const unsigned char *fileui_stamp;

static char *fileui_ctx_name(uint8_t *ctx)
{
    return (char *)((uint16_t)ctx[SPECTRUM_OVL_CTX_FILEUI_NAME_LO] |
                    ((uint16_t)ctx[SPECTRUM_OVL_CTX_FILEUI_NAME_HI] << 8));
}

static uint8_t fileui_b32_value(char c)
{
    if (c >= '0' && c <= '9') {
        return (uint8_t)(c - '0');
    }
    if (c >= 'A' && c <= 'V') {
        return (uint8_t)(c - ('A' - 10));
    }
    return 0xffu;
}


static uint8_t fileui_decode_name_stamp(const char *name)
{
    uint8_t year = fileui_b32_value(name[2]);
    uint8_t month = fileui_b32_value(name[3]);
    uint8_t day = fileui_b32_value(name[4]);
    uint8_t hour = fileui_b32_value(name[5]);
    uint8_t minute;

    if (name[6] < '0' || name[6] > '9' ||
        name[7] < '0' || name[7] > '9') {
        return 0u;
    }
    minute = (uint8_t)(((uint8_t)(name[6] - '0') * 10u) +
                       (uint8_t)(name[7] - '0'));
    if (year > 31u || month == 0u || month > 12u ||
        day == 0u || day > 31u || hour >= 24u || minute >= 60u) {
        return 0u;
    }
    fileui_name_stamp[0] = (uint8_t)(minute << 5);
    fileui_name_stamp[1] = (uint8_t)((hour << 3) | (minute >> 3));
    fileui_name_stamp[2] = (uint8_t)(((month & 7u) << 5) | day);
    fileui_name_stamp[3] = (uint8_t)(((year + 40u) << 1) | (month >> 3));
    fileui_stamp = fileui_name_stamp;
    return 1u;
}



/* Accepts a plain *.STJ file entry with size > 0; copies the name without
   the extension into out (out[FILEUI_NAME_MAX + 1]) and latches the FAT
   stamp pointer. */
static uint8_t fileui_entry_stj(const unsigned char *ent, char *out)
{
    const unsigned char *p = ent + 1u;
    const unsigned char *end = ent + FILEUI_DIRENT_MAX;
    const unsigned char *dot = 0;
    uint8_t n = 0u;
    uint8_t slot;

    if (ent[0] & FILEUI_ATTR_DIR) {
        return 0u;
    }
    while (p < end && *p) {
        if (*p == '.') {
            dot = p;
        }
        ++p;
    }
#ifdef NETCHESSZX_SPRINTER
    if (p >= end || !dot || (uint8_t)(p - dot) != 4u || dot[1] != 'S' ||
        !((dot[2] == 'T' && dot[3] == 'J') ||
          (dot[2] == 'J' && dot[3] == 'B'))) {
        return 0u;
    }
#else
    if (p >= end || !dot || (uint8_t)(p - dot) != 4u ||
        dot[1] != 'S' || dot[2] != 'T' || dot[3] != 'J') {
        return 0u;
    }
#endif
    /* size dword follows name NUL + 2 bytes time + 2 bytes date */
    if ((uint8_t)(end - p) <= 8u) {
        return 0u;
    }
    if (!(p[5] | p[6] | p[7] | p[8])) {
        return 0u;
    }
    fileui_stamp = p + 1u;
    p = ent + 1u;
    while (p < dot && n < FILEUI_NAME_MAX) {
        out[n++] = (char)*p++;
    }
    out[n] = '\0';
    out[FILEUI_NAME_MAX] = '\0';
    if (n != FILEUI_NAME_MAX || out[0] < '0' || out[0] > '9' ||
        out[1] < '0' || out[1] > '9') {
        return 0u;
    }
    slot = (uint8_t)(((uint8_t)(out[0] - '0') * 10u) +
                     (uint8_t)(out[1] - '0'));
    if (slot == 0u || slot > FILEUI_SLOTS) {
        return 0u;
    }
#ifdef NETCHESSZX_SPRINTER
    /* The FILE store accepts only base-32 stems. A valid FAT timestamp
       on an unrelated 8.3 file must not let it shadow a playable slot. */
    for (n = 2u; n < FILEUI_NAME_MAX; ++n) {
        if (fileui_b32_value(out[n]) == 0xffu) return 0u;
    }
    if (((fileui_stamp[2] & 31u) != 0u) && (fileui_stamp[3] != 0u)) return 1u;
    if (fileui_decode_name_stamp(out)) return 1u;
    /* An unset RTC still produces an addressable save. */
    return out[2] == '0' && out[3] == '0' && out[4] == '0' &&
           out[5] == '0' && out[6] == '0' && out[7] == '0';
#else
    return fileui_decode_name_stamp(out);
#endif
}

#ifndef NETCHESSZX_SPRINTER
/* Copies the name of the index-th saved game into out. Returns 1 if found. */
static uint8_t fileui_nth_name(uint8_t index, char *out)
{
    unsigned char ent[FILEUI_DIRENT_MAX];
    uint8_t found = 0u;

    esx_opendir(fileui_dir);
    if (!esx_handle) {
        return 0u;
    }
    for (;;) {
        esx_buf = (uint16_t)ent;
        esx_readdir();
        spectrum_net_background_drain();
        if (!esx_result) {
            break;
        }
        if (fileui_entry_stj(ent, out)) {
            if (found == index) {
                esx_fclose();
                return 1u;
            }
            ++found;
        }
    }
    esx_fclose();
    return 0u;
}


static uint8_t fileui_gen_slot(char *out) __z88dk_fastcall
{
    uint16_t used = spectrum_fileui_used_mask;
    uint16_t bit = 1u;
    uint8_t n;

    for (n = 1u; n <= FILEUI_SLOTS; ++n) {
        if (!(used & bit)) {
            out[0] = '0';
            out[1] = (char)('0' + n);
            if (n == 10u) {
                out[0] = '1';
                out[1] = '0';
            }
            out[2] = '\0';
            return 1u;
        }
        bit <<= 1;
    }
    return 0u;
}
#endif
static void fileui_text(uint8_t row, uint8_t col, uint8_t attr,
                        const char *text)
{
    char spec[32]; /* 3-byte header + widest line (24 chars) + NUL */
    char *q = spec + 3;

    spec[0] = (char)row;
    spec[1] = (char)col;
    spec[2] = (char)attr;
    while (*text) {
        *q++ = *text++;
    }
    *q = '\0';
    spectrum_render_ikkle_at(spec);
}

static char *fileui_two(char *q, uint8_t v)
{
    char t = '0';

    while (v >= 10u) {
        v -= 10u;
        ++t;
    }
    *q++ = t;
    *q++ = (char)('0' + v);
    return q;
}

/* "NAME     DD-MM-YY HH:MM" from the dirent name and FAT stamp. */
static void fileui_row(uint8_t slot, const char *name)
{
#ifdef NETCHESSZX_SPRINTER
    char *line = fileui_lines[slot];
#else
    char line[FILEUI_LINE_WIDTH + 1u];
#endif
    char *q = line;
    const unsigned char *s = fileui_stamp;
    uint8_t v;

    if (name) {
        *q++ = 'G';
        *q++ = 'A';
        *q++ = 'M';
        *q++ = 'E';
        if (name[0] != '0') {
            *q++ = name[0];
        }
        *q++ = name[1];
        while (q < line + FILEUI_NAME_MAX + 1u) {
            *q++ = ' ';
        }
        q = fileui_two(q, (uint8_t)(s[2] & 31u));
        *q++ = '-';
        v = (uint8_t)(((s[3] & 1u) << 3) | (s[2] >> 5));
        q = fileui_two(q, v);
        *q++ = '-';
        v = (uint8_t)(80u + (s[3] >> 1));
        while (v >= 100u) {
            v = (uint8_t)(v - 100u);
        }
        q = fileui_two(q, v);
        *q++ = ' ';
        q = fileui_two(q, (uint8_t)(s[1] >> 3));
        *q++ = ':';
        v = (uint8_t)(((s[1] & 7u) << 3) | (s[0] >> 5));
        q = fileui_two(q, v);
    } else {
        *q++ = '-';
        *q++ = 'F';
        *q++ = 'R';
        *q++ = 'E';
        *q++ = 'E';
        *q++ = '-';
    }
    /* Pad so a shrinking line self-clears its old tail. */
    while (q < line + FILEUI_LINE_WIDTH) {
        *q++ = ' ';
    }
    *q = '\0';
    fileui_text((uint8_t)(FILEUI_ROW_FIRST + slot), FILEUI_COL_ITEM,
                name ? FILEUI_ATTR_SAVED : FILEUI_ATTR_FREE, line);
}

#ifdef NETCHESSZX_SPRINTER
static void fileui_paint_focus(uint8_t slot, uint8_t attr)
{
    fileui_text((uint8_t)(FILEUI_ROW_FIRST + slot), FILEUI_COL_ITEM, attr,
                fileui_lines[slot]);
}

uint8_t fileui_focus_ovl(uint8_t *ctx) __z88dk_fastcall
{
    uint8_t prev = ctx[SPECTRUM_OVL_CTX_FILEUI_KEY];
    uint8_t attr = slot_names[prev][0] ? FILEUI_ATTR_SAVED : FILEUI_ATTR_FREE;

    fileui_paint_focus(prev, attr);
    fileui_paint_focus(ctx[SPECTRUM_OVL_CTX_FILEUI_SEL], SPRINTER_UI_ATTR_FOCUS);
    ctx[SPECTRUM_OVL_CTX_FILEUI_ACTION] = SPECTRUM_OVL_FILEUI_ACT_NONE;
    return 1u;
}
#endif

static void fileui_footer(void)
{
#ifdef NETCHESSZX_SPRINTER
    static const char footer[] = "ENT LOAD/SAVE <DEL >SAVE";
#else
    static const char footer[] = "ENTER-LOAD/SAVE  E-ERASE";
#endif

    fileui_text(FILEUI_ROW_FOOTER, FILEUI_COL_FOOTER, FILEUI_ATTR_FOOTER,
                footer);
}

uint8_t fileui_render_ovl(uint8_t *ctx) __z88dk_fastcall
{
#ifdef NETCHESSZX_SPRINTER
    static const char header[] = "SAVED GAMES";
    /* ZX/Next print this legend and each data row (fileui_row's own
       "NAME     DD-MM-YY HH:MM") through a fixed-width font, where equal
       character counts land in the same pixel column -- this port's own
       font (afnt640) is proportional, so "NAME     DATE     " and
       "GAME1    13-08-26 " advance by different amounts of pixels despite
       being the same length in characters, leaving the legend's "TIME"
       about 10px left of where the data rows' actual time text starts
       (tester report, S6 MAME round 7). Measured directly from font.bin's
       own packed-column-width table: 3 extra spaces here close the gap to within
       a couple of px, same order of error the NAME/DATE columns already
       have and nobody has flagged. Sprinter-only: ZX/Next's own fixed-
       width font needs the original spacing. */
    static const char legend[] = "NAME     DATE        TIME";
#else
    static const char header[] = " SAVED GAMES";
    static const char legend[] = "NAME     DATE     TIME";
#endif
    unsigned char ent[FILEUI_DIRENT_MAX];
    char name[FILEUI_NAME_MAX + 1u];
    uint8_t sel = ctx[SPECTRUM_OVL_CTX_FILEUI_SEL];
    uint8_t list_only = ctx[SPECTRUM_OVL_CTX_FILEUI_KEY];
    /* List-only refresh: free rows past the previous count are already
       correct on screen, so only repaint up to it. */
#ifndef NETCHESSZX_SPRINTER
    uint8_t limit = list_only ? spectrum_fileui_count : FILEUI_SLOTS;
#endif
    uint8_t count = 0u;
    uint8_t slot;
    uint16_t used = 0u;

    /* RENDER must leave a deterministic ACTION for the resident caller. */
    ctx[SPECTRUM_OVL_CTX_FILEUI_ACTION] = SPECTRUM_OVL_FILEUI_ACT_NONE;
    if (!list_only) {
        spectrum_render_fileui_frame();
        fileui_text(FILEUI_ROW_HEADER, FILEUI_COL_HEADER, FILEUI_ATTR_HEADER,
                    header);
        fileui_text(FILEUI_ROW_LEGEND, FILEUI_COL_ITEM, FILEUI_ATTR_LEGEND,
                    legend);
        fileui_footer();
    }
#ifdef NETCHESSZX_SPRINTER
    for (slot = 0u; slot < FILEUI_SLOTS; ++slot) slot_names[slot][0] = 0;
    esx_opendir(fileui_dir);
    if (esx_handle) {
        for (;;) {
            uint8_t backup;

            esx_buf = (uint16_t)ent;
            esx_readdir();
            spectrum_net_background_drain();
            if (!esx_result) break;
            if (!fileui_entry_stj(ent, name)) continue;
            slot = (uint8_t)(((uint8_t)(name[0] - '0') * 10u) +
                             (uint8_t)(name[1] - '1'));
            backup = (uint8_t)(ent[12] == 'B');
            if (slot_names[slot][0]) {
                int order = strcmp(slot_names[slot], name);
                if (order > 0 || (order == 0 && backup && !slot_backup[slot])) continue;
            } else {
                used |= (uint16_t)(1u << slot);
                ++count;
            }
            strcpy(slot_names[slot], name);
            memcpy(slot_stamps[slot], fileui_stamp, 4u);
            slot_backup[slot] = backup;
        }
        esx_fclose();
    }
    for (slot = 0u; slot < FILEUI_SLOTS; ++slot) {
        fileui_stamp = slot_stamps[slot];
        fileui_row(slot, slot_names[slot][0] ? slot_names[slot] : 0);
    }
#else
    esx_opendir(fileui_dir);
    if (esx_handle) {
        while (count < FILEUI_SLOTS) {
            esx_buf = (uint16_t)ent;
            esx_readdir();
            spectrum_net_background_drain();
            if (!esx_result) {
                break;
            }
            if (fileui_entry_stj(ent, name)) {
                slot = (uint8_t)(((uint8_t)(name[0] - '0') * 10u) +
                                 (uint8_t)(name[1] - '0'));
                used |= (uint16_t)(1u << (slot - 1u));
                fileui_row(count, name);
                ++count;
            }
        }
        esx_fclose();
    }
    for (slot = count; slot < limit; ++slot) {
        fileui_row(slot, 0);
    }
#endif
    spectrum_fileui_count = count;
    spectrum_fileui_used_mask = used;
#ifdef NETCHESSZX_SPRINTER
    fileui_paint_focus(sel, SPRINTER_UI_ATTR_FOCUS);
#else
    spectrum_render_fileui_select((uint16_t)(1u << 8) | sel);
#endif
    return 1u;
}

/* Resolves the file name for the current selection into the resident
   buffer: ACTION = 1 existing file name, 2 generated free-slot name,
   0 not found. */
uint8_t fileui_pick_ovl(uint8_t *ctx) __z88dk_fastcall
{
    uint8_t sel = ctx[SPECTRUM_OVL_CTX_FILEUI_SEL];
#ifndef NETCHESSZX_SPRINTER
    uint8_t count = spectrum_fileui_count;
#endif
    char *dst = fileui_ctx_name(ctx);


    ctx[SPECTRUM_OVL_CTX_FILEUI_ACTION] = 0u;
#ifdef NETCHESSZX_SPRINTER
    if (sel >= FILEUI_SLOTS) return 1u;
    if (slot_names[sel][0]) {
        strcpy(dst, slot_names[sel]);
        ctx[SPECTRUM_OVL_CTX_FILEUI_ACTION] = 1u;
    } else {
        dst[0] = sel == 9u ? '1' : '0';
        dst[1] = sel == 9u ? '0' : (char)('1' + sel);
        dst[2] = '\0';
        ctx[SPECTRUM_OVL_CTX_FILEUI_ACTION] = 2u;
    }
#else
    if (sel < count) {
        if (fileui_nth_name(sel, dst)) {
            ctx[SPECTRUM_OVL_CTX_FILEUI_ACTION] = 1u;
        }
    } else if (fileui_gen_slot(dst)) {
        ctx[SPECTRUM_OVL_CTX_FILEUI_ACTION] = 2u;
    }
#endif
    return 1u;
}
