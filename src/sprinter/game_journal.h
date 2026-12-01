#ifndef NETCHESSZX_SPRINTER_GAME_JOURNAL_H
#define NETCHESSZX_SPRINTER_GAME_JOURNAL_H

#include "spectrum/board/board.h"

/* WIN3 Setup page layout. The packer rejects any linked image growing
 * past this boundary. Journal bytes live in the writable page padding. */
#define SPRINTER_JOURNAL_ADDR 0xe000u
#define SPRINTER_JOURNAL_BYTES 0x2000u
#define SPRINTER_JOURNAL_CAPACITY (SPRINTER_JOURNAL_BYTES / 2u)

typedef struct {
    uint16_t ply;
    uint16_t record;
    uint8_t color;
    char captured;
    uint8_t turn[3];
} sprinter_committed_move_t;

#endif
