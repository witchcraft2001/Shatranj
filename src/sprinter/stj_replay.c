#include <string.h>
#include "sprinter/stj_save.h"
#include "sprinter/game_journal.h"
#include "spectrum/ui/layout.h"
#include "spectrum/lowram_map.h"
#include "spectrum/overlay/overlay.h"

extern void sprinter_stj_replay_reset(void);
extern uint8_t sprinter_stj_replay_move(uint8_t from, uint8_t to, char promotion);
extern uint8_t sprinter_stj_replay_matches(const spectrum_board_snapshot_t *snapshot);

uint8_t sprinter_stj_replay_legal(const int8_t *board, uint8_t side,
                                  uint8_t from, uint8_t to, uint8_t castle,
                                  int8_t ep)
{
    int8_t private_board[64];
    uint16_t address = (uint16_t)private_board;

    memcpy(private_board, board, sizeof(private_board));
    spectrum_overlay_context[0] = (uint8_t)address;
    spectrum_overlay_context[1] = (uint8_t)(address >> 8);
    spectrum_overlay_context[2] = side;
    spectrum_overlay_context[3] = from;
    spectrum_overlay_context[4] = to;
    spectrum_overlay_context[5] = castle;
    spectrum_overlay_context[6] = (uint8_t)ep;
    return spectrum_overlay_exec_cached(SPECTRUM_OVL_RULES, SPECTRUM_OVL_RULES_PLAY);
}

#define VISIBLE_PLIES (NETCHESSZX_MOVE_ROWS * 2u)
static uint8_t discarded[SPRINTER_JOURNAL_CAPACITY / 8u];
extern void spectrum_net_background_drain(void);

static uint16_t record_at(uint16_t *cache, uint16_t *cached, uint16_t index, uint16_t base)
{
    uint16_t offset = index & ~31u;

    if (*cached != offset) {
        sprinter_stj_stage_copy(0u, base + offset * 2u, cache, 64u);
        *cached = offset;
    }
    return cache[index & 31u];
}

/* The manual FILE path runs this iterator to completion. Recovery can
 * yield between reverse blocks and between groups of rule checks. */
uint8_t sprinter_stj_replay_step(uint16_t count,
                               const spectrum_board_snapshot_t *snapshot,
                               uint16_t *window, uint8_t *visible,
                               uint16_t base, uint8_t begin)
{
    static uint16_t index, undos;
    static uint8_t forward;
    uint16_t record, cache[32];
    uint16_t cached = 0xffffu;
    uint8_t budget;

    if (begin) {
        index = count;
        undos = 0u;
        forward = 0u;
        memset(discarded, 0, (count + 7u) / 8u);
        *visible = 0u;
    }
    if (!forward) {
        for (budget = 32u; budget && index; --budget) {
            --index;
            record = record_at(cache, &cached, index, base);
            if (record == NETCHESSZX_JOURNAL_UNDO_ONE) {
                ++undos;
            } else if (undos != 0u) {
                --undos;
            } else {
                if (*visible < VISIBLE_PLIES) {
                    window[*visible] = record;
                    ++*visible;
                }
                continue;
            }
            discarded[index >> 3] |= (uint8_t)(1u << (index & 7u));
        }
        if (!index) {
            sprinter_stj_replay_reset();
            forward = 1u;
        }
        return 2u;
    }
    for (budget = 4u; budget && index < count; --budget, ++index) {
        if (discarded[index >> 3] & (1u << (index & 7u))) continue;
        record = record_at(cache, &cached, index, base);
        if (!sprinter_stj_replay_move(NETCHESSZX_JOURNAL_FROM(record),
                                      NETCHESSZX_JOURNAL_TO(record),
                                      "\0qrbn"[NETCHESSZX_JOURNAL_PROMO(record)])) return 0u;
    }
    return index < count ? 2u : sprinter_stj_replay_matches(snapshot);
}

uint8_t sprinter_stj_replay(uint16_t count,
                          const spectrum_board_snapshot_t *snapshot,
                          uint16_t *window, uint8_t *visible, uint16_t base)
{
    uint8_t result = sprinter_stj_replay_step(count, snapshot, window, visible, base, 1u);

    while (result == 2u) {
        spectrum_net_background_drain();
        result = sprinter_stj_replay_step(count, snapshot, window, visible, base, 0u);
    }
    return result;
}
