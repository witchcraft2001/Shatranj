#ifndef SHATRANJ_SPRINTER_TRANSPORT_NET_FRAME_H
#define SHATRANJ_SPRINTER_TRANSPORT_NET_FRAME_H

#include <stdint.h>

/* Direct and MQTT share one WIN2 receive arena. Reset the selected framer
 * on each connection, including transitions between the two transports. */
#define NC_LINE_MAX 48u
#define NC_MQTT_STREAM_MAX 223u
#define NC_LINK_DOWN (-2)
#define NC_NO_LINE (-3)

uint8_t nc_smoke(uint8_t x);
extern uint8_t nc_fatal;
void nc_mark_closed(void);
void nc_mark_lost(void);

void nc_init(void);
/* Complete lines and a partial tail share the available bytes. Empty lines,
 * oversized lines and lines containing NUL are discarded through newline. */
void nc_feed(const uint8_t *data, uint8_t len);
uint8_t nc_queue_count(void);
/* Return the copied length, NC_NO_LINE, or NC_LINK_DOWN after queued lines drain. */
int16_t nc_line_pop(char *out, uint8_t out_cap);

void nc_mqtt_reset(void);
uint16_t net_mqtt_alloc_id(void);
void nc_mqtt_feed(const uint8_t *data, uint8_t len);
/* Peek the next complete packet. Return its length, zero for an incomplete
 * packet, -1 for an unsupported length, or NC_LINK_DOWN after the stream drains. */
int16_t nc_mqtt_take(void);
/* Resident scratch for the live framer and the NET overlay's deferred PUBLISHes. */
uint8_t *nc_mqtt_packet(void);
void nc_mqtt_consume(uint8_t total);

#ifdef NETCHESSZX_SPRINTER
/* At most two non-blocking reads. A full arena leaves later bytes with the DLL. */
void nc_pump(void);
void nc_mqtt_pump(void);
#endif

#endif
