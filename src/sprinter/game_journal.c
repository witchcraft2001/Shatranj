#include <string.h>

#include "sprinter/game_journal.h"
#include "sprinter/stj_save.h"
#include "sprinter/game_snapshot.h"
#include "common/savegame/journal.h"

extern uint16_t spectrum_gui_log_ply_get(void);
extern uint8_t side_to_move;

/* These symbols are Setup-page local. The banked entry points never
 * return a pointer into the window to the caller. */
uint16_t sprinter_journal_count;
uint16_t sprinter_journal_base_ply;
uint8_t sprinter_journal_partial;
sprinter_committed_move_t sprinter_last_committed_move;

#define journal_data ((uint8_t *)SPRINTER_JOURNAL_ADDR)

void sprinter_journal_reset(uint16_t base_ply, uint8_t partial)
{
    sprinter_journal_count = 0u;
    sprinter_journal_base_ply = base_ply;
    sprinter_journal_partial = partial;
    sprinter_last_committed_move.ply = 0u;
}

static void append_record(uint16_t record, uint16_t ply)
{
    uint8_t *out;

    if (sprinter_journal_count == SPRINTER_JOURNAL_CAPACITY) {
        sprinter_journal_reset(ply, 1u);
        return;
    }
    out = journal_data + sprinter_journal_count * 2u;
    out[0] = (uint8_t)record;
    out[1] = (uint8_t)(record >> 8);
    ++sprinter_journal_count;
}

void sprinter_journal_move(const spectrum_board_undo_t *undo,
                          const uint8_t timers[6])
{
    uint8_t from = undo->from & SPECTRUM_BOARD_UNDO_INDEX_MASK;
    uint8_t to = undo->to;
    char moved = spectrum_board_cells()[to] | 0x20;
    char captured = undo->captured;
    uint8_t promotion = NETCHESSZX_JOURNAL_PROMO_NONE;
    uint16_t ply = spectrum_gui_log_ply_get() + 1u;
    uint16_t record;

    if (undo->from & SPECTRUM_BOARD_UNDO_PROMOTION) {
        const char *pieces = "qrbn";

        while (promotion < NETCHESSZX_JOURNAL_PROMO_MAX) {
            if (pieces[promotion++] == moved) {
                break;
            }
        }
    }
    /* Board undo stores the original destination. For en passant this
     * is empty and the captured pawn is on the mover's original rank. */
    if (moved == 'p' && captured == '.' && (from & 7u) != (to & 7u) &&
        undo->ep == (int8_t)to) {
        captured = side_to_move ? 'p' : 'P';
    }
    record = NETCHESSZX_JOURNAL_PACK_MOVE(from, to, promotion);
    append_record(record, ply);
    sprinter_last_committed_move.ply = ply;
    sprinter_last_committed_move.record = record;
    sprinter_last_committed_move.color = side_to_move ^ 1u;
    sprinter_last_committed_move.captured = captured;
    memcpy(sprinter_last_committed_move.turn, timers + 3u, 3u);
}

void sprinter_journal_undo(void)
{
    uint16_t ply = spectrum_gui_log_ply_get();

    sprinter_last_committed_move.ply = 0u;
    if (ply < sprinter_journal_base_ply) {
        sprinter_journal_reset(ply, 1u);
        return;
    }
    append_record(NETCHESSZX_JOURNAL_UNDO_ONE, ply);
}

void sprinter_journal_transfer(uint8_t action, void *chunk, uint16_t offset,
                                uint16_t size)
{
    sprinter_journal_info_t *info = chunk;

    if (action == SPRINTER_JOURNAL_DESCRIBE) {
        info->count = sprinter_journal_count;
        info->partial = sprinter_journal_partial;
    } else if (action == SPRINTER_JOURNAL_IMPORT) {
        memcpy(journal_data + offset, chunk, size);
        sprinter_journal_count = (offset + size) / 2u;
    } else {
        memcpy(chunk, journal_data + offset, size);
    }
}
