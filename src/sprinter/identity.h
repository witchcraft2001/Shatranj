#ifndef SHATRANJ_SPRINTER_IDENTITY_H
#define SHATRANJ_SPRINTER_IDENTITY_H

void sprinter_copy_player_name(char *name);
void sprinter_identity_reset(void);
void sprinter_identity_receive(const char *payload);
void sprinter_identity_tick(void);

#endif
