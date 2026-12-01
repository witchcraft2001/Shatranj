#ifndef SHATRANJ_SPRINTER_STJ_SAVE_H
#define SHATRANJ_SPRINTER_STJ_SAVE_H

#include <stdint.h>
#include "common/savegame/journal.h"

#define SPRINTER_STJ_SAVE 0u
#define SPRINTER_STJ_LOAD 1u
#define SPRINTER_STJ_ADOPT 2u
#define SPRINTER_STJ_ERASE 3u

#define SPRINTER_STJ_OK 0u
#define SPRINTER_STJ_NAME 1u
#define SPRINTER_STJ_IO 2u
#define SPRINTER_STJ_DATA 3u
#define SPRINTER_STJ_LIMIT 4u
#define SPRINTER_STJ_COLLISION 5u

#define SPRINTER_JOURNAL_EXPORT 0u
#define SPRINTER_JOURNAL_IMPORT 1u
#define SPRINTER_JOURNAL_DESCRIBE 2u

typedef struct {
    uint16_t count;
    uint8_t partial;
} sprinter_journal_info_t;

uint8_t sprinter_stj_io(uint8_t action, const char *name, char *wire);
void sprinter_journal_transfer(uint8_t action, void *chunk, uint16_t offset,
                                uint16_t size);
void sprinter_log_import(const uint16_t *moves, uint8_t count, uint16_t ply);
uint8_t sprinter_stj_header_read(uint8_t *header, uint16_t *count);
void sprinter_stj_header_write(uint8_t *header, uint16_t count,
                               uint16_t body_crc, uint8_t complete, const char *wire);
uint8_t sprinter_stj_records_scan(const uint8_t *body, uint16_t count,
                                  uint16_t *reached, uint8_t complete);
void sprinter_stj_stage_copy(uint8_t writing, uint16_t offset, void *chunk,
                              uint16_t size);
#define SPRINTER_STJ_HISTORY_BEGIN 1u
#define SPRINTER_STJ_HISTORY_STAGE 2u
uint8_t sprinter_stj_recovery_history(const char *wire, uint16_t count,
                                      uint8_t complete, uint8_t mode);

#endif
