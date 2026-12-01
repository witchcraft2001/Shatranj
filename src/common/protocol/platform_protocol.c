#include "common/protocol/platform_protocol.h"
#include <string.h>

static const char *const mach_codes[] = {"", "ZX", "NXT", "MAC", "LNX", "PC", "SPCX"};

uint8_t netchess_player_name_valid(const char *name)
{
    uint8_t n = 0;

    while (*name) {
        if (n == NETCHESS_PLAYER_NAME_MAX || !NETCHESS_PLAYER_NAME_CHAR_OK(*name)) return 0;
        ++name;
        ++n;
    }
    return n != 0;
}

const char *netchess_proto_name_tail(const char *payload)
{
    if (strncmp(payload, NETCHESS_PROTO_NAME_PREFIX, NETCHESS_PROTO_NAME_PREFIX_LEN)) return 0;
    payload += NETCHESS_PROTO_NAME_PREFIX_LEN;
    return netchess_player_name_valid(payload) ? payload : 0;
}

uint8_t netchess_proto_parse_mach(const char *payload)
{
    uint8_t i;

    if (strncmp(payload, "MACH ", 5u)) return 0;
    for (i = 1; i < sizeof(mach_codes) / sizeof(mach_codes[0]); ++i) {
        if (!strcmp(payload + 5, mach_codes[i])) return i;
    }
    return 0;
}

const char *netchess_proto_mach_code(uint8_t platform)
{
    return mach_codes[platform];
}
