#ifndef NETCHESSZX_SPRINTER_GAME_SNAPSHOT_H
#define NETCHESSZX_SPRINTER_GAME_SNAPSHOT_H

#include "spectrum/restore/restore.h"

#define SPRINTER_RETRY_TICKS 120u
#define SPRINTER_DECISION_FRAMES 3000u
#define SPRINTER_REQUEST_UNSENT 255u

extern volatile uint16_t frame_ticks;
extern uint16_t sprinter_decision_frame;
#define RESTORE_TX_PENDING 0x01u
#define RESTORE_TX_AWAIT_ACK 0x02u
#define RESTORE_RX_RECEIVE 0x04u
#define RESTORE_RX_APPLIED 0x08u
/* RN is queued while the transport is busy. Keep ownership of the exchange
   and reject a crossed RY until RN has been handed off. */
#define RESTORE_TX_WITHDRAW 0x10u
#define RESTORE_PROMPT_DECLINING 2u
#define RESTORE_IN_FLIGHT (RESTORE_TX_PENDING | RESTORE_TX_AWAIT_ACK | RESTORE_RX_RECEIVE)
#define SPRINTER_RESTORE_BUSY() ((restore_rx_mask & RESTORE_IN_FLIGHT) || restore_prompt_pending)

extern uint8_t net_active, game_over, restore_rx_mask, sprinter_stj_pending;
extern uint8_t restore_chunk_have, restore_prompt_pending;
extern uint8_t pending_retry_timer, control_retry_count;
extern char saveload_b64_pending[NETCHESSZX_SAVE_WIRE_B64_SIZE];

void local_save_game(const char *name);
void local_load_game(const char *name);
void local_erase_game(const char *name);
void sprinter_net_restore_event(uint8_t event, const char *payload);
uint8_t sprinter_timer_snapshot(uint8_t timers[6]);
void sprinter_timer_restore(const uint8_t timers[6], uint8_t running);
void sprinter_journal_reset(uint16_t base_ply, uint8_t partial);
void sprinter_journal_undo(void);
void sprinter_journal_move(const spectrum_board_undo_t *undo,
                          const uint8_t timers[6]);
void sprinter_log_restored(uint16_t ply);

#endif
