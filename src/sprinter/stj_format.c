#include <string.h>
#include "sprinter/stj_save.h"

static uint16_t read_word(const uint8_t *bytes)
{
    return (uint16_t)bytes[0] | ((uint16_t)bytes[1] << 8);
}

static void write_word(uint8_t *bytes, uint16_t value)
{
    bytes[0] = (uint8_t)value;
    bytes[1] = (uint8_t)(value >> 8);
}

uint8_t sprinter_stj_header_read(uint8_t *header, uint16_t *count)
{
    uint16_t crc = read_word(header + 14u);

    if (memcmp(header, "STJ1", 4u) != 0 || header[4] != 1u ||
        (header[5] & ~NETCHESSZX_STJ_FLAG_COMPLETE) != 0 ||
        read_word(header + 6u) != NETCHESSZX_STJ_HEADER_SIZE ||
        read_word(header + 12u) != 0u) {
        return 0u;
    }
    write_word(header + 14u, 0u);
    if (crc != netchesszx_crc16_ccitt(NETCHESSZX_STJ_CRC_INIT, header,
                                     NETCHESSZX_STJ_HEADER_SIZE)) {
        return 0u;
    }
    *count = read_word(header + 8u);
    return *count < 0x8000u;
}

void sprinter_stj_header_write(uint8_t *header, uint16_t count,
                               uint16_t body_crc, uint8_t complete, const char *wire)
{
    memcpy(header, "STJ1", 4u);
    header[4] = 1u;
    header[5] = complete;
    write_word(header + 6u, NETCHESSZX_STJ_HEADER_SIZE);
    write_word(header + 8u, count);
    write_word(header + 10u, body_crc);
    write_word(header + 12u, 0u);
    write_word(header + 14u, 0u);
    memcpy(header + 16u, wire, 60u);
    write_word(header + 14u, netchesszx_crc16_ccitt(NETCHESSZX_STJ_CRC_INIT,
                                  header, NETCHESSZX_STJ_HEADER_SIZE));
}

uint8_t sprinter_stj_records_scan(const uint8_t *body, uint16_t count,
                                   uint16_t *reached, uint8_t complete)
{
    while (count-- != 0u) {
        uint16_t record = read_word(body);
        body += 2;
        if (NETCHESSZX_JOURNAL_IS_CONTROL(record)) {
            if (record != NETCHESSZX_JOURNAL_UNDO_ONE) return 0u;
            if (complete && *reached == 0u) return 0u;
            if (*reached != 0u) --*reached;
        } else {
            if (NETCHESSZX_JOURNAL_PROMO(record) > NETCHESSZX_JOURNAL_PROMO_MAX ||
                NETCHESSZX_JOURNAL_FROM(record) == NETCHESSZX_JOURNAL_TO(record)) {
                return 0u;
            }
            ++*reached;
        }
    }
    return 1u;
}
