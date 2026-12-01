#ifndef SHATRANJ_SPRINTER_STJ_DSS_H
#define SHATRANJ_SPRINTER_STJ_DSS_H
#include <stdint.h>

#ifdef NETCHESSZX_HOST_TEST
typedef uintptr_t sprinter_dss_address_t;
#else
typedef uint16_t sprinter_dss_address_t;
#endif

/* Target byte layout is consumed by the fastcall gate in stj_crt0.asm. */
typedef struct {
    uint8_t function, argument;
    sprinter_dss_address_t address, amount;
    uint16_t result;
} stj_dss_request_t;

uint8_t sprinter_stj_dss(stj_dss_request_t *request) __z88dk_fastcall;

#endif
