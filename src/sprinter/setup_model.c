#include "sprinter/setup_model.h"
#include <string.h>
static const char *devices[] = {"keyboard", "sega_kempston", "sega_lpt", "isa_sprinterjoy"};
uint8_t settings_parse(char *text, sprinter_settings *out) {
    sprinter_settings result;
    uint8_t seen = 0, bit, value;
    char *line, *end, *equal;
    memset(&result, 0, sizeof(result));
    while (*text) {
        line = text;
        while (*text && *text != '\n') ++text;
        end = text;
        if (*text) *text++ = 0;
        if (end > line && end[-1] == '\r') end[-1] = 0;
        if (!*line) continue;
        equal = strchr(line, '=');
        if (!equal) return 0;
        *equal++ = 0;
        bit = 0;
        if (!strcmp(line, "version")) {
            bit = 1; if (strcmp(equal, "1")) return 0;
        } else if (!strcmp(line, "controller")) {
            bit = 2;
            for (value = 0; value < 4; ++value) if (!strcmp(equal, devices[value])) break;
            if (value == 4) return 0;
            result.controller = value;
        } else if (!strcmp(line, "isa_slot") || !strcmp(line, "isa_port")) {
            if ((equal[0] != '1' && equal[0] != '2') || equal[1]) return 0;
            value = equal[0] - '1';
            if (line[4] == 's') { bit = 4; result.slot = value; }
            else { bit = 8; result.port = value; }
        } else if (!strcmp(line, "name")) {
            if (seen & 16u) memset(result.name, 0, sizeof(result.name));
            else if (netchess_player_name_valid(equal)) strcpy(result.name, equal);
            seen |= 16u;
        }
        if (seen & bit) return 0;
        seen |= bit;
    }
    if ((seen & 15u) != 15u) return 0;
    *out = result;
    return 1;
}
void settings_format(char *text, const sprinter_settings *settings) {
    strcpy(text, "version=1\ncontroller=");
    strcat(text, devices[settings->controller]);
    strcat(text, "\nisa_slot=1\nisa_port=1\n");
    text[strlen(text)-13] += settings->slot;
    text[strlen(text)-2] += settings->port;
    strcat(text, "name=");
    strcat(text, settings->name);
    strcat(text, "\n");
}
