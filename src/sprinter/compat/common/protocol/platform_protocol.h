#ifndef NETCHESSZX_PLATFORM_PROTOCOL_H
#define NETCHESSZX_PLATFORM_PROTOCOL_H

#include <stdint.h>

#define NETCHESS_PROTO_NAME_PREFIX "MNAME "
#define NETCHESS_PROTO_NAME_PREFIX_LEN 6u
#define NETCHESS_PLAYER_NAME_MAX 10u
#define NETCHESS_PLAYER_NAME_SIZE (NETCHESS_PLAYER_NAME_MAX + 1u)
#define NETCHESS_PLAYER_NAME_CHAR_OK(c) \
    (((c) >= 'A' && (c) <= 'Z') || ((c) >= '0' && (c) <= '9') || \
     (c) == '-' || (c) == '_')

uint8_t netchess_player_name_valid(const char *name);
const char *netchess_proto_name_tail(const char *payload);
uint8_t netchess_proto_parse_mach(const char *payload);
const char *netchess_proto_mach_code(uint8_t platform);

#endif
