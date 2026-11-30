/*
 * MQTT connect lifecycle, NET overlay entries 0/1/2/3 (S8 steps 8c/8d;
 * overlay.h's SPECTRUM_OVL_MQTT_CONNECT_START/ACTIVATE/SPECTRUM_OVL_NET_
 * PREFLIGHT/SPECTRUM_OVL_MQTT_CONNECT_PROBE_SEAT -- the same four entry ids
 * ZX/Next's mqtt_connect_ovl.c implements for the same overlay id
 * (SPECTRUM_OVL_NET_CONNECT=3u), reached the same way (unet_link.c's
 * spectrum_net_mqtt_start/activate_side/probe_seat, src/spectrum/transport/
 * link.h's MQTT half).
 *
 * NOT a byte-for-byte port of mqtt_connect_ovl.c: that file builds its
 * CONNECT packet in hand-written Z80 (asm/overlay/mqtt_connect/entry_mqtt_
 * connect.asm) purely to fit ZX's 2 KiB copy slot, drives an ESP8266
 * AT-command modem through a byte-stream "enter CIPSEND mode" dance, and
 * splits SUBSCRIBE/PUBLISH-during-a-live-session across two overlay ids
 * (NET_CONNECT=3, MQTT_TX=4) purely for WIN1/copy-slot budget. None of
 * those constraints apply here: Sprinter's transport is uNet (net_gate.
 * asm's ng_* funnel), a real packet-oriented socket API, and this overlay's
 * own WIN3 page has room to spare. So this file builds the CONNECT packet
 * in C (spectrum_mqtt_subscribe/spectrum_mqtt_publish already exist for
 * SUBSCRIBE/PUBLISH; CONNECT has no such helper, hence connect_packet_ovl
 * below), and PUBLISH-during-a-live-session lives inline in unet_link.c
 * (WIN1, S8 step 8c) instead of a second overlay -- see that file's own
 * "MQTT half" comment.
 *
 * The wire CONTRACT is unchanged: same CONNECT fixed header, ClientId
 * shape, will topic/payload, subscribe/publish sequence (docs/wire-
 * contract.md) -- verified byte-for-byte against entry_mqtt_connect.asm's
 * own derivation (mqtt_remaining_base=47/mqtt_packet_base=49/
 * mqtt_client_id_fixed=7: remaining_length = 2*room_len + 47, total packet
 * length = 2*room_len + 49) before writing connect_packet_ovl below.
 */
#include <string.h>
#include "spectrum/transport/mqtt_min.h"
#include "spectrum/transport/link.h"
#include "spectrum/config/session.h"
#include "spectrum/platform/text.h"
#include "common/protocol/mqtt_session_protocol.h"

/* net_gate.asm (WIN2, always mapped), bridged by tools/gen_sprinter_
   platform_defs.py -- the same funnel unet_link.c uses. Declared here for
   the same reason that file declares its own externs. */
extern void ng_up(void);
extern void ng_close(void);
extern void ng_c_connect_at(void);
extern unsigned char ng_up_reason;
extern unsigned char ng_v_call_status;
extern unsigned char ng_v_call_cf;
extern char *ng_c_connect_host;
extern char *ng_c_connect_port;

/* net_frame.c's MQTT stream reassembler (WIN2 blob), bridged by tools/
   gen_sprinter_netframe_defs.py -- the same one unet_link.c's own MQTT
   read path (S8 step 8c) uses. This overlay needs it directly: the CONNACK/
   SUBACK wait below runs entirely inside this overlay's own entries, before
   unet_link.c's normal per-frame read_payload() polling has anything to do
   with the session (no game traffic exists yet). */
extern void nc_mqtt_reset(void);
extern void nc_mqtt_pump(void);
extern uint8_t net_send_raw(const uint8_t *packet, uint8_t len);
extern uint16_t net_mqtt_deferred;
extern int16_t nc_mqtt_take(void);
extern unsigned char *nc_mqtt_packet(void);
extern void nc_mqtt_consume(unsigned char total);

extern void frame_wait(void);
extern unsigned char frame_counter;
extern volatile uint16_t frame_ticks;
extern unsigned char rtc_second;

/* src/sprinter/transport/unet_link.c (WIN1), bridged by tools/gen_sprinter_
   overlay_defs.py -- declared here rather than pulled from link.h because
   it is this port's own addition, not part of the shared contract. */
extern void spectrum_net_mqtt_link_reset(void);

#define NC_UNET_NERR_OK 0u
extern unsigned char net_mqtt_fail_step;
extern unsigned char net_mqtt_fail_cf;
extern unsigned char net_mqtt_fail_status;
extern unsigned char net_mqtt_fail_detail;
extern unsigned char net_mqtt_ovl_dropped;

/* net_mqtt_fail_step values -- kept as plain numbers rather than an enum so
 * the wire between this file and net_ui_sprinter.c's step-name table is one
 * byte, and so a step that is somehow out of range still prints as a number
 * instead of vanishing. Keep in step with net_ui_mqtt_step_name(). */
#define MQTT_FAIL_PREFLIGHT 1u
#define MQTT_FAIL_TCP_CONNECT 2u
#define MQTT_FAIL_BUILD_CONNECT 3u
#define MQTT_FAIL_SEND_CONNECT 4u
#define MQTT_FAIL_WAIT_CONNACK 5u
#define MQTT_FAIL_CONNACK_REJECTED 6u
#define MQTT_FAIL_SEND_SUBSCRIBE 7u
#define MQTT_FAIL_WAIT_SUBACK 8u
#define MQTT_FAIL_SUBACK_REJECTED 9u
#define MQTT_FAIL_ACTIVATE 10u

/* Records the step and snapshots the gate's outcome cells, then returns 0
 * so every giving-up site stays a single `return mqtt_ovl_fail(...)`.
 * On the two wait steps the snapshot is the LAST ng_c_recv_poll()'s own
 * status/cf, which is exactly what is wanted there: it distinguishes "the
 * broker sent nothing" (status OK, nothing arrived) from "every poll was
 * refused" (a non-zero status repeated until the timeout ran out). */
static uint8_t mqtt_ovl_fail(uint8_t step)
{
    net_mqtt_fail_step = step;
    net_mqtt_fail_cf = ng_v_call_cf;
    net_mqtt_fail_status = ng_v_call_status;
    return 0u;
}

/* Same, for the giving-up sites that happen once the TCP channel is
 * already open: shut the channel so the screen's ENTER=RETRY is a fresh
 * CONNECT rather than a second CONNECT on a channel uNet still holds open.
 * net_ui_direct_connect() has done exactly this since S7; the MQTT branch
 * did not, so every retry after the first re-entered ng_c_connect_at()
 * against a live channel (2026-08-15). Records the step FIRST -- ng_close()
 * runs through ng_call and would otherwise overwrite the very outcome
 * cells this is trying to preserve. */
static uint8_t mqtt_ovl_abandon(uint8_t step)
{
    (void)mqtt_ovl_fail(step);
    ng_close();
    return 0u;
}

static uint8_t mqtt_ovl_hex_digit(uint8_t nibble)
{
    return (uint8_t)(nibble < 10u ? ('0' + nibble) : ('A' + nibble - 10u));
}

/* Frames to wait for a broker response before giving up -- generous
   (network round trip plus broker processing), matching ZX's own
   WAIT_LONG (2000 ticks) for the same CONNACK/SUBACK waits. */
#define MQTT_OVL_WAIT_LONG 2000u

/* All outgoing QoS1 PUBLISHes and SUBSCRIBEs share the resident ID allocator.
 * CONNECT and SUBSCRIBE use private staging on the NET overlay page. */
extern uint16_t net_mqtt_alloc_id(void);
static uint8_t mqtt_ovl_packet[SPECTRUM_MQTT_PACKET_MAX];

/* NET stays in its own physical page between dispatches. Store complete
 * publications here while waiting for SUBACK. The resident reads them before
 * the live stream, which can already contain part of a later publication. */
#define MQTT_DEFER_CAP 768u
static uint8_t mqtt_deferred[MQTT_DEFER_CAP];
static uint16_t mqtt_defer_end;

static uint8_t mqtt_ovl_defer(uint8_t len)
{
    uint16_t start = mqtt_defer_end - net_mqtt_deferred;
    uint16_t i;
    if (net_mqtt_deferred + len + 1u > MQTT_DEFER_CAP) return 0u;
    if (mqtt_defer_end + len + 1u > MQTT_DEFER_CAP) {
        for (i = 0u; i < net_mqtt_deferred; ++i)
            mqtt_deferred[i] = mqtt_deferred[start + i];
        mqtt_defer_end = net_mqtt_deferred;
    }
    mqtt_deferred[mqtt_defer_end++] = len;
    memcpy(mqtt_deferred + mqtt_defer_end, nc_mqtt_packet(), len);
    mqtt_defer_end += len;
    net_mqtt_deferred += len + 1u;
    return 1u;
}

/* Peek only. The resident commits the record after accepting its PUBACK. */
unsigned char net_mqtt_peek_deferred_ovl(void)
{
    const uint8_t *p = mqtt_deferred + (mqtt_defer_end - net_mqtt_deferred);
    uint8_t len = *p++;
    memcpy(nc_mqtt_packet(), p, len);
    return len;
}

static void mqtt_ovl_topic(char *out, const char *suffix)
{
    char *p;

    p = spectrum_append_text(out, "netchesszx/v1/");
    p = spectrum_append_text(p, netchesszx_mqtt_code);
    p = spectrum_append_text(p, "/");
    (void)spectrum_append_text(p, suffix);
}

static uint8_t mqtt_ovl_send(uint8_t len)
{
    if (!len) return 0u;
    return net_send_raw(mqtt_ovl_packet, len);
}

/* Queue early session publications in arrival order until the requested
 * broker response is received or the connection attempt ends. */
static uint8_t mqtt_ovl_wait_type(uint8_t wanted, uint16_t frames)
{
    const uint16_t start = frame_ticks;
    while ((uint16_t)(frame_ticks - start) < frames) {
        int16_t total;

        nc_mqtt_pump();
        total = nc_mqtt_take();
        if (total < 0) {
            return 0u;
        }
        if (total > 0) {
            uint8_t type = spectrum_mqtt_type(nc_mqtt_packet(), (uint8_t)total);

            if (type == wanted) {
                memcpy(mqtt_ovl_packet, nc_mqtt_packet(), (uint8_t)total);
                nc_mqtt_consume((uint8_t)total);
                return 1u;
            }
            /* Not what we are waiting for. A PUBLISH is session traffic and
               must survive (see mqtt_ovl_defer above); anything else --
               PUBACK, a stale SUBACK, PINGRESP -- carries nothing this
               session needs and is dropped as before. */
            if (type == SPECTRUM_MQTT_PUBLISH && !mqtt_ovl_defer((uint8_t)total)) {
                ++net_mqtt_ovl_dropped;
                return 0u;
            }
            nc_mqtt_consume((uint8_t)total);
        }
        frame_wait();
    }
    return 0u;
}

static uint8_t mqtt_ovl_subscribe_suffix(const char *suffix)
{
    char topic[SPECTRUM_MQTT_TOPIC_MAX + 1u];
    uint8_t len;
    uint16_t id;

    mqtt_ovl_topic(topic, suffix);
    id = net_mqtt_alloc_id();
    len = spectrum_mqtt_subscribe(mqtt_ovl_packet, SPECTRUM_MQTT_PACKET_MAX,
                                  id, topic);
    if (!mqtt_ovl_send(len)) {
        return mqtt_ovl_fail(MQTT_FAIL_SEND_SUBSCRIBE);
    }
    if (!mqtt_ovl_wait_type(SPECTRUM_MQTT_SUBACK, MQTT_OVL_WAIT_LONG)) {
        return mqtt_ovl_fail(MQTT_FAIL_WAIT_SUBACK);
    }
    if (mqtt_ovl_packet[1u] != 3u ||
        mqtt_ovl_packet[2u] != (uint8_t)(id >> 8) ||
        mqtt_ovl_packet[3u] != (uint8_t)id ||
        mqtt_ovl_packet[4u] > 2u) {
        return mqtt_ovl_fail(MQTT_FAIL_SUBACK_REJECTED);
    }
    return 1u;
}

/* Own presence too: its retained snapshot reveals a seat already held by
   another client -- classify_event (event.c, already resident since S8
   step 8c) reads the resulting PUBLISH the normal session-poll path, the
   same way ZX's own mqtt_subscribe_all_ovl comment describes. */
static uint8_t mqtt_ovl_subscribe_all(void)
{
    /* net_mqtt_fail_detail carries WHICH of the four failed, so the notice
       can separate "the channel was already unusable when activate_side
       started" (#1) from "one subscribe's own answer broke the next" (#2-4).
       Set before each attempt, cleared on success. */
    net_mqtt_fail_detail = 1u;
    if (!mqtt_ovl_subscribe_suffix(spectrum_net_mqtt_in_suffix())) {
        return 0u;
    }
    net_mqtt_fail_detail = 2u;
    if (!mqtt_ovl_subscribe_suffix(spectrum_net_mqtt_in_ack_suffix())) {
        return 0u;
    }
    net_mqtt_fail_detail = 3u;
    if (!mqtt_ovl_subscribe_suffix(spectrum_net_mqtt_peer_presence_suffix())) {
        return 0u;
    }
    net_mqtt_fail_detail = 4u;
    if (!mqtt_ovl_subscribe_suffix(spectrum_net_mqtt_presence_suffix())) {
        return 0u;
    }
    net_mqtt_fail_detail = 0u;
    return 1u;
}

static uint8_t mqtt_ovl_activate_side(void)
{
    if (!mqtt_ovl_subscribe_all()) {
        /* mqtt_ovl_subscribe_suffix already recorded the precise step. */
        return 0u;
    }
    if (!spectrum_net_mqtt_publish_presence()) {
        return mqtt_ovl_fail(MQTT_FAIL_ACTIVATE);
    }
    return 1u;
}

/* CONNECT packet, built directly into mqtt_ovl_packet -- see this file's
   own header for the byte-layout derivation this mirrors exactly
   (entry_mqtt_connect.asm's mqtt_remaining_base/mqtt_packet_base/
   mqtt_client_id_fixed constants). Returns the total packet length, or 0
   if the room code is somehow longer than NETCHESSZX_MQTT_CODE_MAX already
   guarantees it cannot be (defensive only). */
static uint8_t mqtt_ovl_connect_packet(void)
{
    uint8_t room_len;
    uint8_t *p;
    char side;
    uint8_t nonce_hi;
    uint8_t nonce_lo;

    room_len = 0u;
    while (netchesszx_mqtt_code[room_len] != '\0') {
        ++room_len;
    }
    if (room_len > NETCHESSZX_MQTT_CODE_MAX) {
        return 0u;
    }

    mqtt_ovl_packet[0] = 0x10u;                       /* CONNECT */
    mqtt_ovl_packet[1] = (uint8_t)(room_len * 2u + 47u); /* remaining length */

    p = mqtt_ovl_packet + 2u;
    *p++ = 0u; *p++ = 4u;                             /* protocol name len */
    *p++ = 'M'; *p++ = 'Q'; *p++ = 'T'; *p++ = 'T';
    *p++ = 4u;                                        /* protocol level */
    *p++ = 0x06u;                                     /* connect flags: clean
                                                          session + will, will
                                                          NOT retained -- see
                                                          entry_mqtt_connect.
                                                          asm's own comment on
                                                          why $06 not $26 */
    *p++ = 0u; *p++ = 20u;                             /* keepalive: 20s */

    *p++ = 0u;                                        /* ClientId len hi */
    *p++ = (uint8_t)(room_len + 7u);                  /* ClientId len lo */
    *p++ = 'Z'; *p++ = 'X';
    {
        uint8_t i;

        for (i = 0u; i < room_len; ++i) {
            *p++ = (uint8_t)netchesszx_mqtt_code[i];
        }
    }
    *p++ = (uint8_t)(netchesszx_session_role * 2u + 'H'); /* HOST='H', JOIN='J' */
    /* 4 hex digits from the frame_counter/rtc_second nonce (im2_s1.asm's
       own comment on frame_counter has the full rationale for this source;
       ZX uses the ROM FRAMES sysvar for the same purpose). */
    nonce_hi = frame_counter;
    nonce_lo = rtc_second;
    *p++ = mqtt_ovl_hex_digit((uint8_t)(nonce_hi >> 4));
    *p++ = mqtt_ovl_hex_digit((uint8_t)(nonce_hi & 0x0fu));
    *p++ = mqtt_ovl_hex_digit((uint8_t)(nonce_lo >> 4));
    *p++ = mqtt_ovl_hex_digit((uint8_t)(nonce_lo & 0x0fu));

    *p++ = 0u;                                        /* will topic len hi */
    *p++ = (uint8_t)(room_len + 21u);                 /* will topic len lo */
    p = (uint8_t *)spectrum_append_text((char *)p, "netchesszx/v1/");
    {
        uint8_t i;

        for (i = 0u; i < room_len; ++i) {
            *p++ = (uint8_t)netchesszx_mqtt_code[i];
        }
    }
    p = (uint8_t *)spectrum_append_text((char *)p, "/pres_");
    side = netchesszx_local_side_char();
    *p++ = (uint8_t)(side | 0x20u);                   /* lowercase, matches
                                                          the retained-topic
                                                          convention every
                                                          subscriber uses */

    *p++ = 0u; *p++ = 3u;                              /* will payload len */
    *p++ = 'F'; *p++ = ' '; *p++ = (uint8_t)side;

    return (uint8_t)(room_len * 2u + 49u);
}

/* app.c's own mqtt_new_session_id, on this port's nonce source instead of
   ZX's FRAMES sysvar (the same frame_counter/rtc_second pair the ClientId
   suffix above uses -- im2_s1.asm's comment on frame_counter has the full
   rationale).

   A HOST's session id MUST be non-zero. Zero reads as "there is no session"
   throughout the shared session core -- netchesszx_session_mqtt_can_accept_
   game_start() refuses to start a game on it, and mqtt.c's side_relation()
   only marks a presence SIDE_CURRENT when the parsed id matches -- so a host
   announcing "H W 0" advertises a room nobody can take a seat in. */
uint16_t net_mqtt_new_session_id(void)
{
    uint16_t id = (uint16_t)(((uint16_t)frame_counter << 8) | rtc_second);

    return id == 0u ? 1u : id;
}

/* SPECTRUM_OVL_MQTT_CONNECT_START = 0u. */
unsigned char net_mqtt_connect_start_ovl(void)
{
    uint8_t len;

    net_mqtt_fail_step = 0u;
    net_mqtt_deferred = 0u;
    mqtt_defer_end = 0u;

    /* The reassembler state THIS overlay is about to poll -- accumulator
     * plus the nc_fatal latch it SHARES with the DIRECT line splitter.
     * unet_link.c's spectrum_net_mqtt_start() (WIN1) resets it before
     * dispatching this overlay, but the NET screen calls this entry
     * directly (same overlay image), so on that path nothing reset it at
     * all: a DIRECT session that ended with a peer FIN leaves nc_fatal
     * latched, and since nc_mqtt_take() started honouring that latch it
     * would abort the CONNACK wait instantly on a link that is in fact
     * fine. Leftover bytes in the accumulator are the same class of bug
     * one step milder -- the resync would chew through them looking for a
     * fixed header. Reset here, not in the caller, so every route into
     * this entry gets it. */
    nc_mqtt_reset();

    ng_up();
    if (ng_up_reason != 0u) {
        return mqtt_ovl_fail(MQTT_FAIL_PREFLIGHT);
    }

    ng_c_connect_host = netchesszx_mqtt_host;
    {
        static char port_text[6];

        (void)spectrum_append_u16(port_text, netchesszx_mqtt_port);
        ng_c_connect_port = port_text;
    }
    ng_c_connect_at();
    if (ng_v_call_cf || ng_v_call_status != NC_UNET_NERR_OK) {
        return mqtt_ovl_fail(MQTT_FAIL_TCP_CONNECT);
    }

    len = mqtt_ovl_connect_packet();
    if (len == 0u) {
        return mqtt_ovl_abandon(MQTT_FAIL_BUILD_CONNECT);
    }
    if (!mqtt_ovl_send(len)) {
        return mqtt_ovl_abandon(MQTT_FAIL_SEND_CONNECT);
    }
    if (!mqtt_ovl_wait_type(SPECTRUM_MQTT_CONNACK, MQTT_OVL_WAIT_LONG)) {
        return mqtt_ovl_abandon(MQTT_FAIL_WAIT_CONNACK);
    }
    if (mqtt_ovl_packet[1u] != 2u || mqtt_ovl_packet[3u] != 0u) {
        return mqtt_ovl_abandon(MQTT_FAIL_CONNACK_REJECTED);
    }

    /* The broker session is live from here on -- clear WIN1's per-link MQTT
       state before the frame loop starts polling it. Not optional and not
       symmetry: unet_link.c's broker-keepalive counters are file statics
       that survive a previous attempt, and spectrum_net_mqtt_start() (which
       also resets them) is NOT on this path -- net_ui_mqtt_connect calls
       this entry directly. See spectrum_net_mqtt_link_reset's own comment
       for what a stale miss counter looks like on screen. */
    spectrum_net_mqtt_link_reset();

    if (!mqtt_ovl_subscribe_suffix("meta")) {
        return mqtt_ovl_abandon(net_mqtt_fail_step);
    }
    if (netchesszx_session_is_host() || netchesszx_host_color_ready) {
        if (!mqtt_ovl_activate_side()) {
            return mqtt_ovl_abandon(net_mqtt_fail_step);
        }
        if (!spectrum_net_mqtt_publish_setup(netchesszx_session_is_host()
                ? SPECTRUM_LINK_MQTT_SETUP_RETAINED : SPECTRUM_LINK_MQTT_SETUP_LIVE))
            return mqtt_ovl_abandon(MQTT_FAIL_ACTIVATE);
    }
    return 1u;
}

/* SPECTRUM_OVL_MQTT_CONNECT_ACTIVATE = 1u. */
unsigned char net_mqtt_activate_side_ovl(void)
{
    if (!mqtt_ovl_activate_side()) {
        return 0u;
    }
    if (!spectrum_net_mqtt_publish_setup(netchesszx_session_is_host()
            ? SPECTRUM_LINK_MQTT_SETUP_RETAINED : SPECTRUM_LINK_MQTT_SETUP_LIVE))
        return mqtt_ovl_fail(MQTT_FAIL_ACTIVATE);
    return 1u;
}

/* SPECTRUM_OVL_NET_PREFLIGHT = 2u. Not wired through link.h's
   spectrum_net_preflight_run() -- that function is not implemented on this
   port at all (S9 MQTT-lag pass, 2026-08-19: app.c, its only caller via the
   spectrum_link_preflight_run alias, is not linked into Sprinter). This
   overlay entry calls ng_up() directly instead, matching net_join_ui_ovl's
   DIRECT flow -- see that file's own comment; kept for API completeness
   against overlay.h's shared entry contract, same category as
   SPECTRUM_OVL_MQTT_TX staying unused here. */
unsigned char net_preflight_ovl(void)
{
    ng_up();
    return (ng_up_reason == 0u)
        ? SPECTRUM_LINK_PREFLIGHT_OK
        : SPECTRUM_LINK_PREFLIGHT_FAILED;
}

/* SPECTRUM_OVL_MQTT_CONNECT_PROBE_SEAT = 3u. Subscribes to our own
   presence topic WITHOUT claiming the seat (no O publish) -- its retained
   snapshot reveals an occupant already on our side, read by the normal
   session-poll path once this returns, same as ZX's own mqtt_probe_seat_
   ovl. */
unsigned char net_mqtt_probe_seat_ovl(void)
{
    return mqtt_ovl_subscribe_suffix(spectrum_net_mqtt_presence_suffix());
}
