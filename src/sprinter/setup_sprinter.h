#ifndef SHATRANJ_SETUP_SPRINTER_H
#define SHATRANJ_SETUP_SPRINTER_H
#include <stdint.h>
#define SPRINTER_PAD_CANCEL 0x94u
void setup_init(void);
void setup_startup(void);
void setup_open(void);
uint8_t setup_key(uint8_t key) __z88dk_fastcall;
uint8_t input_poll(void);
void input_stop(void);
#endif
