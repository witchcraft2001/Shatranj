#ifndef SHATRANJ_SPRINTER_GAME_STATS_H
#define SHATRANJ_SPRINTER_GAME_STATS_H

#include <stdint.h>

enum {
    SPRINTER_STATS_NEW,
    SPRINTER_STATS_RESTORE,
    SPRINTER_STATS_MOVE,
    SPRINTER_STATS_UNDO,
    SPRINTER_STATS_SHOW,
    SPRINTER_STATS_DRAW,
    SPRINTER_STATS_WON,
    SPRINTER_STATS_LOST
};

void sprinter_stats_event(uint8_t event, uint16_t ply,
                          const uint8_t *turn, char captured);

#endif
