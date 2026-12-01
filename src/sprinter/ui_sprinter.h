#ifndef SHATRANJ_SPRINTER_UI_SPRINTER_H
#define SHATRANJ_SPRINTER_UI_SPRINTER_H

/* Attributes consumed by the Sprinter panel row renderer. */
#define SPRINTER_UI_ATTR_FOCUS 0x15u
#define SPRINTER_UI_ATTR_SECTION 0x16u
#define SPRINTER_UI_ATTR_STATS_VALUE 0x17u
#define SPRINTER_UI_ATTR_STATS_PIECE 0x18u
#define SPRINTER_CARET_HALF_PERIOD 25u

/* Additional FILEUI entry in the Sprinter overlay's own table. */
#define SPRINTER_FILEUI_FOCUS 2u

/* The left status buffer holds "WHITE MQTT ROOM <code>" or "BLACK ...".
 * While the peer is unknown the renderer skips the six-byte side prefix. */
#ifdef SPRINTER_HOST_TEST
extern char sprinter_room_status[];
#else
#define sprinter_room_status ((char *)NETCHESSZX_LOWRAM_STATUS_ADDR)
#endif
#define SPRINTER_SIDE_WIDTH 5u

/* Extra turn-label modes consumed by the Sprinter HUD renderer. */
#define SPRINTER_TURN_YOURS 5u
#define SPRINTER_TURN_OPPONENT 6u

#endif
