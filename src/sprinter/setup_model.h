#ifndef SHATRANJ_SETUP_MODEL_H
#define SHATRANJ_SETUP_MODEL_H
#include <stdint.h>
#include "common/protocol/platform_protocol.h"
typedef struct {
    uint8_t controller, slot, port;
    char name[NETCHESS_PLAYER_NAME_SIZE];
} sprinter_settings;
/* Stored identifiers are stable, independently of menu labels. */
#define INPUT_KEYBOARD 0u
#define INPUT_SEGA 1u
#define INPUT_LPT 2u
#define INPUT_ISA 3u
uint8_t settings_parse(char *text, sprinter_settings *out);
void settings_format(char *text, const sprinter_settings *settings);
#endif
