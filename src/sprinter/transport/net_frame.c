#include "sprinter/transport/net_frame.h"
#include "spectrum/transport/mqtt_min.h"

uint8_t nc_smoke(uint8_t x)
{
    return (uint8_t)(x + 1u);
}

#if defined(NETCHESSZX_SPRINTER) && !defined(SPRINTER_HOST_TEST)
#include "fixed_layout.h"
/* Shared by the mutually exclusive Direct and MQTT transmitters. */
uint8_t net_mqtt_tx_packet[4u + SPECTRUM_MQTT_PACKET_MAX];
char net_payload_scratch[NC_LINE_MAX];
#define NC_MQTT_STREAM ((uint8_t *)SHATRANJ_SPRINTER_LOWRAM_MQTT_STREAM_ADDR)
#define NC_MQTT_PACKET ((uint8_t *)SHATRANJ_SPRINTER_LOWRAM_MQTT_PACKET_ADDR)
#else
static uint8_t nc_mqtt_stream_storage[NC_MQTT_STREAM_MAX];
static uint8_t nc_mqtt_packet_storage[SPECTRUM_MQTT_PACKET_MAX];
#define NC_MQTT_STREAM nc_mqtt_stream_storage
#define NC_MQTT_PACKET nc_mqtt_packet_storage
#endif

static uint8_t nc_stream_len;

/* Direct and MQTT use the same receive storage on separate connections.
 * Direct stores complete NUL-terminated lines followed by at most one
 * unfinished line. A full buffer applies backpressure to the next RECV. */
static uint8_t nc_lines;
static uint8_t nc_partial_len;
static uint8_t nc_oversize;
uint8_t nc_fatal;

static void nc_discard_prefix(uint8_t count)
{
    uint8_t i;
    nc_stream_len -= count;
    for (i = 0u; i < nc_stream_len; ++i) {
        NC_MQTT_STREAM[i] = NC_MQTT_STREAM[i + count];
    }
}

void nc_init(void)
{
    nc_lines = 0u;
    nc_partial_len = 0u;
    nc_oversize = 0u;
    nc_stream_len = 0u;
    nc_fatal = 0u;
}

void nc_feed(const uint8_t *data, uint8_t len)
{
    uint8_t c;
    if (len > NC_MQTT_STREAM_MAX - nc_stream_len) {
        nc_mark_lost();
        return;
    }
    while (len--) {
        c = *data++;
        if (c == '\n') {
            nc_oversize = 0u;
            if (!nc_partial_len) continue;
            c = 0u;
            nc_partial_len = 0u;
            ++nc_lines;
        } else {
            if (nc_oversize || c == '\r') continue;
            if (!c || nc_partial_len == NC_LINE_MAX - 1u) {
                nc_stream_len -= nc_partial_len;
                nc_partial_len = 0u;
                nc_oversize = 1u;
                continue;
            }
            ++nc_partial_len;
        }
        NC_MQTT_STREAM[nc_stream_len++] = c;
    }
}

int16_t nc_line_pop(char *out, uint8_t out_cap)
{
    uint8_t used = 0u;
    uint8_t copied = 0u;
    if (!nc_lines) return nc_fatal ? NC_LINK_DOWN : NC_NO_LINE;
    while (NC_MQTT_STREAM[used]) {
        if (out_cap && copied < out_cap - 1u) out[copied++] = NC_MQTT_STREAM[used];
        ++used;
    }
    if (out_cap) out[copied] = '\0';
    nc_discard_prefix((uint8_t)(used + 1u));
    --nc_lines;
    return copied;
}

void nc_mark_closed(void)
{
    nc_fatal = 1u;
}

void nc_mark_lost(void)
{
    nc_fatal = 1u;
}

uint8_t nc_queue_count(void)
{
    return nc_lines;
}

static uint16_t net_mqtt_next_id = 1u;

uint16_t net_mqtt_alloc_id(void)
{
    uint16_t id = net_mqtt_next_id++;

    if (net_mqtt_next_id == 0u) {
        net_mqtt_next_id = 1u;
    }
    return id;
}

void nc_mqtt_reset(void)
{
    net_mqtt_next_id = 1u;
    nc_stream_len = 0u;
    nc_fatal = 0u;
}

void nc_mqtt_feed(const uint8_t *data, uint8_t len)
{
    if (len > NC_MQTT_STREAM_MAX - nc_stream_len) {
        nc_mark_lost();
        return;
    }
    while (len--) {
        NC_MQTT_STREAM[nc_stream_len++] = *data++;
    }
}

int16_t nc_mqtt_take(void)
{
    uint8_t discard = 0u;
    uint8_t remaining;
    uint8_t header_len;
    uint8_t total;
    uint8_t b;
    uint8_t i;

    /* Resync: discard bytes from the front that cannot start a real MQTT
     * fixed header, one at a time, until one does or fewer than 2 bytes
     * are left (mqtt_take_stream_packet()'s own header-byte allowlist --
     * CONNACK/PUBLISH (any QoS bits)/PUBACK/SUBACK/PINGRESP). Keep the last
     * byte when nothing survives: it may be the first byte of the next,
     * still-arriving packet. */
    while ((uint8_t)(nc_stream_len - discard) >= 2u) {
        b = NC_MQTT_STREAM[discard];
        if ((b & 0xf0u) == 0x30u || b == 0x20u || b == 0x40u ||
            b == 0x90u || b == 0xd0u) {
            break;
        }
        ++discard;
    }
    if (discard) nc_discard_prefix(discard);
    if (nc_stream_len < 2u) {
        return nc_fatal ? (int16_t)NC_LINK_DOWN : 0;
    }

    /* *(P + k), NOT P[k]. sccz80 miscompiles a CONSTANT index on a
     * cast-literal pointer macro: it folds the address and then assigns the
     * folded LOW BYTE as the value instead of loading through it, so this
     * line read the remaining-length as 7 -- the low byte of 0xB707 -- and
     * the reassembler waited for a packet length no CONNACK ever has
     * (2026-08-15 MAME finding; tests/sprinter/z80/t_net_frame_blob.asm
     * runs the compiled blob so this cannot come back silently). A variable
     * index compiles correctly, which is why only these two lines were hit.
     * The form below is also correct for the host build's plain arrays. */
    b = *(NC_MQTT_STREAM + 1u);
    remaining = (uint8_t)(b & 0x7fu);
    header_len = 2u;
    if ((b & 0x80u) != 0u) {
        if (nc_stream_len < 3u) {
            return nc_fatal ? (int16_t)NC_LINK_DOWN : 0;
        }
        b = *(NC_MQTT_STREAM + 2u);   /* see the [1u] note above */
        if ((b & 0x80u) != 0u || b > 1u) {
            /* The packet exceeds the codec limit. The caller must close the
             * stream because the remaining payload can span later reads. */
            nc_stream_len = 0u;
            return -1;
        }
        remaining = (uint8_t)(remaining + (uint8_t)(b << 7));
        header_len = 3u;
    }
    if (remaining > (uint8_t)(SPECTRUM_MQTT_PACKET_MAX - header_len)) {
        nc_stream_len = 0u;
        return -1;
    }
    total = (uint8_t)(header_len + remaining);
    if (nc_stream_len < total) {
        return nc_fatal ? (int16_t)NC_LINK_DOWN : 0;
    }

    for (i = 0u; i < total; ++i) {
        NC_MQTT_PACKET[i] = NC_MQTT_STREAM[i];
    }
    return (int16_t)total;
}

uint8_t *nc_mqtt_packet(void)
{
    return NC_MQTT_PACKET;
}

void nc_mqtt_consume(uint8_t total)
{
    nc_discard_prefix(total);
}

#ifdef NETCHESSZX_SPRINTER

/* Bridged from net_gate.asm via tools/gen_sprinter_platform_defs.py.
 * Declared here rather than through a target header so this file's only
 * real #include stays <stdint.h> (plus mqtt_min.h above) across both
 * build configurations -- the linker resolves these against the
 * generated platform_defs.asm, same as any other WIN1 C consumer of the
 * ng_ call surface. */
extern void ng_c_recv_poll(void);
extern uint8_t ng_buf_rx[];
extern uint8_t ng_v_call_status;
extern uint16_t ng_v_call_len;
extern uint16_t ng_v_call_flags;
extern uint8_t ng_v_call_cf;
extern uint16_t ng_c_recv_max;

/* RECV is non-blocking. Both framers read at most the free space and
 * leave the rest with uNet until the application consumes a message. */
#define NC_UNET_RXF_MORE 2u
#define NC_UNET_RXF_LOST 4u
#define NC_UNET_NERR_CLOSED 7u

typedef void (*nc_sink_fn)(const uint8_t *data, uint8_t len);

static void nc_pump_sink(nc_sink_fn sink)
{
    uint8_t polls;

    for (polls = 0u; polls < 2u; ++polls) {
        if (nc_fatal || nc_stream_len == NC_MQTT_STREAM_MAX) return;
        ng_c_recv_max = NC_MQTT_STREAM_MAX - nc_stream_len;
        ng_c_recv_poll();

        if (ng_v_call_cf || (ng_v_call_status != 0u && ng_v_call_status != NC_UNET_NERR_CLOSED) ||
            (ng_v_call_flags & NC_UNET_RXF_LOST) || ng_v_call_len > ng_c_recv_max) {
            nc_mark_lost();
            return;
        }
        if (ng_v_call_len) sink(ng_buf_rx, (uint8_t)ng_v_call_len);
        if (ng_v_call_status == NC_UNET_NERR_CLOSED) {
            nc_mark_closed();
            return;
        }
        if (!(ng_v_call_flags & NC_UNET_RXF_MORE)) {
            return;
        }
    }
}

void nc_pump(void)
{
    nc_pump_sink(nc_feed);
}

void nc_mqtt_pump(void)
{
    nc_pump_sink(nc_mqtt_feed);
}

#endif /* NETCHESSZX_SPRINTER */
