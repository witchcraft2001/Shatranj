#ifndef SHATRANJ_SETUP_SPRINTER_H
#define SHATRANJ_SETUP_SPRINTER_H
#include <stdint.h>
#define SPRINTER_PAD_CANCEL 0x94u
#define SPRINTER_CONFIRM_EXIT 1u
#define SPRINTER_CONFIRM_DISCONNECT 2u
#define SPRINTER_CONFIRM_OVERWRITE 3u
#define SPRINTER_CONFIRM_ERASE 4u
#define SPRINTER_CONFIRM_RESUME 5u
#define SPRINTER_CONFIRM_RESUME_WAIT 6u
extern uint8_t confirm_action;
/* Incoming draw and its focused answer: zero when no offer is pending. */
#define SPRINTER_DRAW_NO 1u
#define SPRINTER_DRAW_YES 2u
extern uint8_t sprinter_draw_prompt;
void confirm_key(uint8_t key) __z88dk_fastcall;
void setup_init(void);
void setup_startup(void);
void setup_open(void);
uint8_t setup_key(uint8_t key) __z88dk_fastcall;
uint8_t input_poll(void);
void input_stop(void);
#endif
