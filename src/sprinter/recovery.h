#ifndef SHATRANJ_SPRINTER_RECOVERY_H
#define SHATRANJ_SPRINTER_RECOVERY_H

#include "sprinter/game_snapshot.h"

#define SPRINTER_RECOVERY_DIRTY 1u
#define SPRINTER_RECOVERY_RETIRE 2u
#define SPRINTER_RECOVERY_ACK_MOVE 1u
#define SPRINTER_RECOVERY_ACK_UNDO 2u
#define SPRINTER_RECOVERY_ACK_RESTORE 3u

#define SPRINTER_RECOVERY_STEP 0u
#define SPRINTER_RECOVERY_PROBE 1u
#define SPRINTER_RECOVERY_STAGE 2u
#define SPRINTER_RECOVERY_PROBE_TICK 3u
#define SPRINTER_RECOVERY_STAGE_TICK 4u
#define SPRINTER_RECOVERY_CANCEL 5u
#define SPRINTER_RECOVERY_MORE 255u

#define SPRINTER_RECOVERY_OK 0u
#define SPRINTER_RECOVERY_ABSENT 1u
#define SPRINTER_RECOVERY_INVALID 2u
#define SPRINTER_RECOVERY_RETIRED 3u
#define SPRINTER_RECOVERY_IO 4u
#define SPRINTER_RECOVERY_BUSY 5u

#define SPRINTER_RECOVERY_PARTIAL 0x02u
#define SPRINTER_RECOVERY_NETWORK 0x04u
#define SPRINTER_RECOVERY_HOST 0x08u
#define SPRINTER_RECOVERY_BLACK 0x10u

typedef struct {
    uint16_t sequence, instance, count;
    uint8_t flags;
    char snapshot[NETCHESSZX_SAVE_WIRE_B64_SIZE];
} sprinter_recovery_info_t;

/* Resident requests. Only the frame worker or explicit DSS exit does I/O. */
extern uint8_t sprinter_recovery_events, sprinter_recovery_working;
extern uint8_t sprinter_recovery_ack_wait, sprinter_recovery_seat;
extern uint16_t sprinter_recovery_epoch;
void sprinter_recovery_changed(void);
void sprinter_recovery_retry(void);
void sprinter_recovery_end(void);
void sprinter_recovery_detach(void);

#define SPRINTER_RESUME_LOCAL 1u
#define SPRINTER_RESUME_NET 2u
#define SPRINTER_RESUME_OFFER 3u
#define SPRINTER_RESUME_STAGE 4u
#define SPRINTER_RESUME_EXCHANGE 5u
#define SPRINTER_RESUME_DECLINED 6u
#define SPRINTER_RESUME_CANCEL_REQUEST 7u
extern uint8_t sprinter_resume_state;
void sprinter_resume_tick(void);
uint8_t sprinter_resume_snapshot(const char *wire);

/* Fixed entry points into Setup (capture) and FILE (store). */
uint8_t sprinter_capture_save(char *wire);
uint8_t sprinter_recovery_io(uint8_t action, sprinter_recovery_info_t *info);

#endif
