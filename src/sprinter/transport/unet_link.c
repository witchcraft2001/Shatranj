/*
 * link.h contract over uNet (S7, port.md section 3.7; MQTT half added S8
 * step 8c). Mechanics (libman/net_gate.asm/the DLL call convention) are
 * already proven by the S3 echo stand; this file is only the contract
 * adapter. DIRECT HOST uses the NET overlay's CAP_LISTEN-gated listener;
 * JOIN uses CONNECT. NETHOST/NETPORT seed editable fields in that screen.
 * Framing is initialized before either open operation so data received
 * during accept survives the transition back to the application loop.
 *
 * Every call into net_gate.asm crosses into WIN2-resident code/state that
 * survives a blocking libman l_call with WIN1 mapped to the DLL (R5); this
 * file never talks to the DLL or libman directly, only through net_gate's
 * ng_ / ng_c_ funnel (bridged by tools/gen_sprinter_platform_defs.py) and
 * net_frame.c's nc_ line-framing core (bridged by tools/gen_sprinter_
 * netframe_defs.py).
 */
#include "spectrum/transport/link.h"
#include "sprinter/transport/net_frame.h"
#include "sprinter/direct_host.h"
#include "common/protocol/game_protocol.h"
#include "spectrum/overlay/overlay.h"
#include "spectrum/transport/mqtt_min.h"
#include "spectrum/config/session.h"
#include "spectrum/platform/text.h"

/* Bridged from net_gate.asm. Declared here (not through a target header)
 * for the same reason net_frame.c's nc_pump() declares its own externs:
 * the linker resolves these against the generated platform_defs.asm. */
extern void ng_close(void);
extern void ng_shutdown(void);
extern void ng_lasterr_fetch(void);
extern void ng_c_connect_at(void);
extern void ng_c_send(void);
extern uint8_t ng_v_last_cf;
extern char *ng_c_send_ptr;
extern uint8_t ng_c_send_len;
extern uint8_t ng_v_call_status;
extern uint16_t ng_v_call_len;
extern uint8_t ng_v_call_cf;
extern char *ng_c_connect_host;
extern char *ng_c_connect_port;

/* mqtt_session_wire.c (S8 step 8c, same WIN1 image now -- SPRINTER_RESIDENT_
 * C_SRC). Declared here rather than via spectrum/transport/net.h, which is
 * ZX/Next's own transport header (pulls in ESP-AT declarations that mean
 * nothing on Sprinter) -- same "short, portable-shaped #include list"
 * reasoning as the net_gate.asm externs above. */
extern const char *spectrum_net_mqtt_out_suffix(void);
extern const char *spectrum_net_mqtt_out_ack_suffix(void);
extern const char *spectrum_net_mqtt_presence_suffix(void);
extern const char *spectrum_net_mqtt_presence_payload(void);
extern void spectrum_net_mqtt_setup_payload(char *out) NETCHESSZX_FASTCALL;

extern void frame_wait(void);

/* Defined later in this file; forward-declared so net_send_raw (below) can
 * call it without relying on an implicit declaration -- sccz80 does not
 * reliably diagnose those, and this file has already paid once for a
 * silent calling-convention mismatch (see spectrum_gui_set_board_view's own
 * history, render_shim.asm). */
void spectrum_net_background_drain(void);

/* uNet status codes used by the blocking SEND path. */
#define NC_UNET_NERR_OK 0u
#define NC_UNET_NERR_BUSY 13u
#define NC_LINK_DOWN_RC (-2)
#define NC_SEND_BUSY_RETRY_MAX 50u

static uint8_t net_link_activity;
extern char net_payload_scratch[SPECTRUM_LINK_PAYLOAD_MAX];
/* Direct and MQTT share WIN2 TX storage. Keep RX separate so that sending
 * an ACK while dispatching a message cannot overwrite that message. */
extern uint8_t net_mqtt_tx_packet[];
#define net_tx_line ((char *)net_mqtt_tx_packet)
static uint8_t net_peer_valid;

/* Reserve four prefix bytes for a pending QoS1 PUBACK. */
#define NET_MQTT_TX_BODY (net_mqtt_tx_packet + 4u)
static uint8_t net_mqtt_flags;
/* CONNECT advertises 20 seconds. Check for a reply every 500 video
 * frames (10s at 50 Hz), even while the broker keeps publishing. */
#define NET_MQTT_PROBE_FRAMES 500u
extern volatile uint16_t frame_ticks;
static uint16_t net_mqtt_probe_at;
static uint16_t net_last_tx;
static uint8_t net_mqtt_misses;
/* Packet id of a PUBACK not yet on the wire, 0 = none pending. Set by
 * net_mqtt_puback(), cleared by net_mqtt_send_body() once it actually goes
 * out (see that function's own banner for why PUBACK is deferred at all). */
static uint16_t net_mqtt_puback_pending;

/* Which layer decided the MQTT link was down. NOT diagnostics for their own
 * sake: netchesszx_session_poll() collapses four different failures into one
 * NETCHESSZX_SESSION_POLL_DISCONNECTED return, and it is shared with
 * ZX/Next so it cannot be taught to say more. Without this byte, "Link down"
 * on screen is compatible with the socket having closed, the broker having
 * stopped answering PINGREQ, uNet having refused a send, and the PEER having
 * gone quiet -- four different bugs in four different places. Read by
 * session_sprinter.c's net_poll_once and spelled out on the notice line. */
uint8_t net_mqtt_down_reason;

/* Set by either busy-retry ladder below when it exhausts its whole budget on
 * NERR_BUSY: the packet never went out, but nothing about the link is broken
 * -- uNet's own answer for BUSY is "nothing was sent, try again". link.h's
 * send contract has no third value for that (ZX's UART cannot be busy, so
 * "did not send" there really does mean the link is gone), so it travels
 * beside the return value instead. Cleared at the top of every ladder, so a
 * reader sees the outcome of the send it just made and not an older one.
 * Read by session_sprinter.c's net_send_failed, which re-arms the retransmit
 * timer on this instead of dropping the session -- pressing D for a draw
 * offer and getting "Link down" a couple of seconds later, with the peer
 * showing the offer dialog the whole time, is exactly this case (second MAME
 * round, 2026-08-16). */
uint8_t net_send_busy;
static uint8_t advisory_tx;

/* Which step of the NET overlay's MQTT sequence gave up, and what uNet made
 * of it. Written by net_mqtt_ui_sprinter.c's mqtt_ovl_fail (see that file
 * for what each step number means and why the ng_v_* snapshot matters), read
 * by the NET screen AND, since the frame loop began dispatching
 * activate_side/probe_seat, by session_sprinter.c. They live here rather
 * than in the overlay's own BSS for exactly that second reader: the overlay
 * page is not mapped once its entry returns, so its BSS is unreadable to
 * every caller outside it. WIN1 is the only storage both can see. */
uint8_t net_mqtt_fail_step;
uint8_t net_mqtt_fail_cf;
uint8_t net_mqtt_fail_status;
/* Which subscribe within a multi-topic step, 1-based (0 = not a subscribe).
   The step alone cannot separate "the channel was already unusable when
   activate_side started" from "the first subscribe's own answer broke the
   next one" -- and those are different bugs. */
uint8_t net_mqtt_fail_detail;

#define NET_MQTT_DOWN_NONE 0u
#define NET_MQTT_DOWN_STREAM 1u     /* nc_mqtt_take latched: peer closed / RX lost */
#define NET_MQTT_DOWN_KEEPALIVE 2u  /* broker missed SPECTRUM_MQTT_KEEPALIVE_MISSES_MAX */
#define NET_MQTT_DOWN_PINGREQ 3u    /* uNet refused the PINGREQ send itself */
#define NET_MQTT_DOWN_PUBLISH 4u    /* a PUBLISH could not be sent at all */

/* Inbound PUBLISHes accepted since the link came up, and how many of those
 * were on the game pair (w2b/b2w). Saturating, so a long game does not wrap
 * them back to a number that reads like silence.
 *
 * These two answer the one question the ping ladder cannot: when the session
 * layer reports the peer lost, is the PEER quiet, or are WE deaf on the game
 * topics? Both look identical from poll.c -- nothing arrived -- but they are
 * different bugs. A rising total with a game count stuck at zero means meta
 * and presence are flowing while the w2b/b2w subscriptions are not; a total
 * stuck at zero means nothing is reaching us at all; both rising means the
 * peer really did go quiet. */
uint8_t net_mqtt_rx_count;
uint8_t net_mqtt_rx_game_count;

/* A subscribe attempt fails explicitly if the deferred FIFO fills. */
uint8_t net_mqtt_ovl_dropped;
uint16_t net_mqtt_deferred;

/* Every per-link piece of MQTT state this file owns, cleared for a fresh
 * broker session.
 *
 * The keepalive counters are the reason this exists. They are file statics,
 * so they carry across connect attempts inside one run of the program: an
 * attempt that ended with misses already at the limit makes the NEXT
 * attempt's very first idle poll report SPECTRUM_MQTT_KEEPALIVE_LOST, which
 * surfaces as "connected, then Link down immediately" on a link that has
 * done nothing wrong. spectrum_net_mqtt_start() below could not cover this
 * on its own: the NET screen (net_ui_sprinter.c's net_ui_mqtt_connect)
 * dispatches net_mqtt_connect_start_ovl directly, so that path never runs
 * spectrum_net_mqtt_start at all -- which is why the overlay calls this
 * itself, right after the CONNACK is accepted. */
void spectrum_net_mqtt_link_reset(void)
{
    net_mqtt_misses = 0u;
    net_mqtt_probe_at = net_last_tx = frame_ticks;
    net_mqtt_down_reason = NET_MQTT_DOWN_NONE;
    net_mqtt_fail_detail = 0u;
    net_mqtt_rx_count = 0u;
    net_mqtt_rx_game_count = 0u;
    net_mqtt_ovl_dropped = 0u;
    net_mqtt_flags = 0u;
    net_mqtt_puback_pending = 0u;
}

/* "netchesszx/v1/<room>/<suffix>" -- byte-identical shape to ZX's own
 * mqtt_tx_ovl.c::mqtt_tx_topic, built from the portable spectrum_append_
 * text (src/spectrum/platform/text.c, same WIN1 image now). */
static void net_mqtt_topic(char *out, const char *suffix)
{
    char *p;

    p = spectrum_append_text(out, "netchesszx/v1/");
    p = spectrum_append_text(p, netchesszx_mqtt_code);
    p = spectrum_append_text(p, "/");
    (void)spectrum_append_text(p, suffix);
}

/* BUSY rejects a SEND before transmission. A transport error can follow
 * transmission even when the driver reports zero acknowledged bytes.
 * Only the TCP driver can safely retransmit that segment. */
uint8_t net_send_raw(const uint8_t *packet, uint8_t len)
{
    uint8_t retry;

    net_send_busy = 0u;
    for (retry = 0u; retry < NC_SEND_BUSY_RETRY_MAX; ++retry) {
        spectrum_net_background_drain();
        if (nc_fatal) {
            net_mqtt_down_reason = NET_MQTT_DOWN_STREAM;
            return 0u;
        }
        ng_c_send_ptr = (char *)packet;
        ng_c_send_len = len;
        ng_c_send();
        if (ng_v_call_cf) break;
        if (ng_v_call_status == NC_UNET_NERR_OK) {
            if (ng_v_call_len == len) {
                net_last_tx = frame_ticks;
                if (!net_mqtt_misses) net_mqtt_probe_at = net_last_tx;
                return 1u;
            }
            break;
        }
        if (ng_v_call_status != NC_UNET_NERR_BUSY) {
            break;
        }
        if (advisory_tx) {
            net_send_busy = 1u;
            return 0u;
        }
        frame_wait();
    }
    if (retry == NC_SEND_BUSY_RETRY_MAX) {
        net_send_busy = 1u;
    } else {
        nc_mark_lost();
        net_mqtt_down_reason = NET_MQTT_DOWN_PUBLISH;
    }
    return 0u;
}

/* Piggyback a pending PUBACK on the next outgoing packet, including PINGREQ.
 * This avoids waiting for a separate TCP ACK on a blocking four-byte SEND.
 * A second QoS1 publication flushes the older acknowledgement first. */
static uint8_t net_mqtt_send_body(uint8_t len)
{
    uint8_t ok;

    if (net_mqtt_puback_pending != 0u) {
        net_mqtt_tx_packet[0] = 0x40u;
        net_mqtt_tx_packet[1] = 0x02u;
        net_mqtt_tx_packet[2] = (uint8_t)(net_mqtt_puback_pending >> 8);
        net_mqtt_tx_packet[3] = (uint8_t)net_mqtt_puback_pending;
        ok = net_send_raw(net_mqtt_tx_packet, (uint8_t)(len + 4u));
        if (ok) {
            net_mqtt_puback_pending = 0u;
        }
        return ok;
    }
    if (len == 0u) {
        return 1u;
    }
    return net_send_raw(NET_MQTT_TX_BODY, len);
}

static uint8_t net_mqtt_publish_suffix(const char *suffix,
                                       const char *payload,
                                       uint8_t retain)
{
    char topic[SPECTRUM_MQTT_TOPIC_MAX + 1u];
    uint8_t len;

    net_mqtt_topic(topic, suffix);
    len = spectrum_mqtt_publish(NET_MQTT_TX_BODY, SPECTRUM_MQTT_PACKET_MAX,
                                net_mqtt_alloc_id(), topic, payload, retain);
    if (len == 0u) {
        return 0u;
    }
    return net_mqtt_send_body(len);
}

/* QoS0 needs no reply. Keep a QoS1 ID until the send succeeds. */
static uint8_t net_mqtt_puback(uint16_t packet_id)
{
    if (packet_id == 0u) {
        return 1u;
    }
    if (net_mqtt_puback_pending != 0u) {
        /* Collision: an older PUBACK is still waiting to piggyback (two
         * PUBLISHes arrived before this client sent anything of its own).
         * Flush it on its own now rather than silently dropping it -- it
         * still has to reach the broker -- and let this one take the slot. */
        if (!net_mqtt_send_body(0u)) return 0u;
    }
    net_mqtt_puback_pending = packet_id;
    return 1u;
}

static int16_t net_mqtt_keepalive_tick(int16_t result)
{
    uint16_t now = frame_ticks;
    if ((uint16_t)(now - net_mqtt_probe_at) < NET_MQTT_PROBE_FRAMES) return result;
    if (net_mqtt_misses >= SPECTRUM_MQTT_KEEPALIVE_MISSES_MAX) {
        net_mqtt_down_reason = NET_MQTT_DOWN_KEEPALIVE;
        return NC_LINK_DOWN_RC;
    }
    net_mqtt_probe_at = now;
    NET_MQTT_TX_BODY[0] = SPECTRUM_MQTT_PINGREQ_HEADER;
    NET_MQTT_TX_BODY[1] = 0u;
    if (net_mqtt_send_body(2u)) {
        ++net_mqtt_misses;
    } else if (!net_send_busy || (uint16_t)(now - net_last_tx) >= 3u * NET_MQTT_PROBE_FRAMES) {
        net_mqtt_down_reason = NET_MQTT_DOWN_PINGREQ;
        return NC_LINK_DOWN_RC;
    }
    return result;
}

/* Drain deferred publications before the live stream. Wait one frame on
 * an empty read, matching the Direct poll cadence. */
static int16_t net_mqtt_read_payload(char *payload, uint8_t payload_cap)
{
    int16_t total;
    int16_t got;
    uint16_t packet_id;
    uint8_t flags;

    net_mqtt_flags = 0u;
    if (net_mqtt_deferred) {
        total = spectrum_overlay_exec_cached(SPECTRUM_OVL_MQTT_CONNECT, SPRINTER_NET_PEEK_DEFERRED);
        if (!total) return NC_LINK_DOWN_RC;
    } else {
        nc_mqtt_pump();
        total = nc_mqtt_take();
        if (total == 0) {
            frame_wait();
            nc_mqtt_pump();
            total = nc_mqtt_take();
        }
    }
    if (total < 0) {
        net_mqtt_down_reason = NET_MQTT_DOWN_STREAM;
        return NC_LINK_DOWN_RC;
    }
    if (total == 0) {
        return net_mqtt_keepalive_tick(SPECTRUM_LINK_READ_TIMEOUT);
    }
    net_link_activity = 1u;

    if (spectrum_mqtt_type(nc_mqtt_packet(), (uint8_t)total) !=
        SPECTRUM_MQTT_PUBLISH) {
        if (total == 2 && *nc_mqtt_packet() == 0xd0u) net_mqtt_misses = 0u;
        nc_mqtt_consume((uint8_t)total);
        return net_mqtt_keepalive_tick(SPECTRUM_LINK_READ_TIMEOUT);
    }

    got = spectrum_mqtt_parse_publish(nc_mqtt_packet(), (uint8_t)total,
                                      payload, payload_cap,
                                      &packet_id, &flags);
    if (!net_mqtt_puback(packet_id)) {
        if (net_send_busy) return net_mqtt_keepalive_tick(SPECTRUM_LINK_READ_TIMEOUT);
        return NC_LINK_DOWN_RC;
    }
    if (net_mqtt_deferred) net_mqtt_deferred -= (uint16_t)total + 1u;
    else nc_mqtt_consume((uint8_t)total);
    if (got < 0) {
        return net_mqtt_keepalive_tick(SPECTRUM_LINK_READ_TIMEOUT);
    }
    net_mqtt_flags = flags;
    if (net_mqtt_rx_count != 255u) {
        ++net_mqtt_rx_count;
    }
    if ((flags & SPECTRUM_LINK_PAYLOAD_GAME_ROUTE) &&
        net_mqtt_rx_game_count != 255u) {
        ++net_mqtt_rx_game_count;
    }
    return net_mqtt_keepalive_tick(0);
}


/* Outbound routing, byte-for-byte the same four-way split ZX/Next make in
 * mqtt_tx_ovl.c's mqtt_tx_send_text_ovl -- and the reason this port's first
 * live MQTT game never started.
 *
 * Everything used to go to the game topic (w2b/b2w). On DIRECT that is
 * correct by construction, since there is only one channel; on MQTT the
 * room has four, and which one a message goes to IS the protocol
 * (docs/wire-contract.md's topic table). Two consequences, both seen in
 * MAME on 2026-08-15:
 *
 *   - "ACK GAME START" belongs on `meta`, where the host waits for it. Sent
 *     to the game topic it is simply never seen: the host sat on "waiting
 *     opponent ACK" forever with a healthy link and a guest that had already
 *     answered.
 *   - every other "ACK ..." belongs on the ack topic, which is what the peer
 *     subscribes to for replies. Sent to the game topic, ACK MOVE / ACK PING
 *     vanish the same way -- which is also why the session's own PING ladder
 *     eventually reported the peer lost ("Link down: peer ping") on a link
 *     that was carrying our packets perfectly well.
 *
 * NACK deliberately does NOT match the "ACK " test (the prefix compare is
 * anchored at the start) and goes to the game topic -- same as ZX. */
static uint8_t net_mqtt_send_text(const char *text) NETCHESSZX_FASTCALL
{
    if (netchess_after_prefix(text, "ACK GAME START")) {
        return net_mqtt_publish_suffix("meta", text, 0u);
    }
    if (netchess_after_prefix(text, "ACK ")) {
        return net_mqtt_publish_suffix(spectrum_net_mqtt_out_ack_suffix(),
                                       text, 0u);
    }
    if (netchess_after_prefix(text, netchesszx_text_game_start)) {
        return net_mqtt_publish_suffix("meta", text, 0u);
    }
    return net_mqtt_publish_suffix(spectrum_net_mqtt_out_suffix(), text, 0u);
}

void spectrum_net_start_uart(void)
{
    /* Nothing to pre-warm: uNet's "UART" lives entirely inside the DLL,
     * brought up by net_preflight_ovl()'s ng_up() (net_mqtt_ui_sprinter.c).
     * This hook's real job is resetting local framing/activity state before
     * a fresh attempt. */
    nc_init();
    net_link_activity = 0u;
    net_peer_valid = 0u;
    /* ...and the MQTT read's own per-read flag word, so that DIRECT cannot
     * inherit retained/route bits a previous MQTT session left behind.
     * That is a WIN1 budget valve (2026-08-20, RTC-clock fix), and the
     * cheaper half of the same guarantee: this is DIRECT's single entry
     * point (session_sprinter.c calls it once per join, before
     * net_active), so clearing here lets spectrum_net_payload_flags below
     * drop its per-call transport test entirely. */
    net_mqtt_flags = 0u;
}

/* link.h also declares spectrum_net_listen/spectrum_net_wait_pc_connect/
 * spectrum_net_preflight_run/spectrum_net_connect_host/spectrum_net_last_ip/
 * spectrum_net_sync_time. None of them are implemented here (S9 MQTT-lag
 * pass, 2026-08-19, a ~60-byte WIN1 budget valve for that fix): every one of
 * their spectrum_link_* aliases is called only from app.c, which is not
 * linked into the Sprinter build -- this port's own main.c/session_
 * sprinter.c/net_ui_sprinter.c/net_mqtt_ui_sprinter.c call ng_up()/
 * ng_c_connect_at()/net_preflight_ovl() directly instead (net_gate.asm
 * stays the funnel; t_net_core exercises it there). HOST's LISTEN/STATUS/
 * UNLISTEN wrappers live in NET, where WIN1 DLL mapping cannot displace them. */

void spectrum_net_direct_peer_mark_valid(void)
{
    net_peer_valid = 1u;
}

int16_t spectrum_net_read_payload(char *payload, uint8_t payload_cap)
{
    int16_t rc;

    if (netchesszx_transport_is_mqtt()) {
        return net_mqtt_read_payload(payload, payload_cap);
    }

    /* Empty queue: one non-blocking poll, then ONE frame wait if it still
     * found nothing, then a second poll -- ZX's own WAIT_POLL=2 pacing
     * (net.c's mqtt_fill_stream; direct_ovl.c's direct_read_payload_ovl
     * follows the same constant) minus the one frame main.c's own poll loop
     * already waits between calls, so the total per idle iteration matches
     * ZX's two. This used to wait twice in here (three total per idle
     * iteration), making the DIRECT frame loop tick 1.5x slower than spec
     * -- brought down to match net_mqtt_read_payload's own one-wait pacing
     * above (S9 MQTT-lag fix, 2026-08-19). A queue that
     * already has data skips this entirely, same as ZX's own
     * `direct_rx_count == 0u` guard. */
    if (nc_queue_count() == 0u) {
        nc_pump();
        if (nc_queue_count() == 0u) {
            frame_wait();
            nc_pump();
        }
    }

    rc = nc_line_pop(payload, payload_cap);
    if (rc >= 0) {
        net_link_activity = 1u;
    }
    return rc;
}

uint8_t spectrum_net_send_text(const char *text) NETCHESSZX_FASTCALL
{
    uint8_t len;

    if (netchesszx_transport_is_mqtt()) {
        return net_mqtt_send_text(text);
    }

    /* SPECTRUM_LINK_PAYLOAD_MAX-1 (47), not -2 (46): net_tx_line is
       SPECTRUM_LINK_PAYLOAD_MAX (48) bytes, and the loop below always
       appends one '\n' after the copied text, so up to 47 copied chars +
       1 '\n' = 48 fits exactly. The -2 bound silently dropped a maximal
       CHAT message's last character on DIRECT (only) -- "CHAT " + the
       42-char NETCHESSZX_CHAT_MESSAGE_TEXT_MAX is 47 chars, one past the
       old 46-char ceiling (S9 chat pass, 2026-08-16). Nothing else this
       port sends is longer than 46 (the RESTORE chunk header+payload is
       35), so this was unreachable before CHAT existed. */
    len = 0u;
    while (text[len] != '\0' && len < (SPECTRUM_LINK_PAYLOAD_MAX - 1u)) {
        net_tx_line[len] = text[len];
        ++len;
    }
    net_tx_line[len] = '\n';
    ++len;

    /* net_send_raw() drains before every attempt (spectrum_net_background_
     * drain(), transport-dispatched) -- this used to run its own separate
     * ladder plus an extra drain up front; both were unified into
     * net_send_raw during the S9 MQTT-lag fix (2026-08-19), the same fix
     * that removed net_mqtt_send_raw's identical twin. */
    return net_send_raw((const uint8_t *)net_tx_line, len);
}

/* A busy driver defers this cosmetic frame to a later game tick. */
uint8_t sprinter_send_advisory(const char *text)
{
    uint8_t sent;

    advisory_tx = 1u;
    sent = spectrum_net_send_text(text);
    advisory_tx = 0u;
    return sent;
}

uint8_t spectrum_net_send_ping(void)
{
    return spectrum_net_send_text(NETCHESS_PROTO_PING);
}

char *spectrum_net_payload_scratch(void)
{
    return net_payload_scratch;
}

uint8_t spectrum_net_link_activity(void)
{
    uint8_t activity = net_link_activity;

    net_link_activity = 0u;
    return activity;
}

uint8_t spectrum_net_payload_flags(void)
{
    /* DIRECT never sets retained/route flags -- those are MQTT-only
     * concepts. net_mqtt_flags is set by net_mqtt_read_payload() above,
     * the same "last read's flags" contract net_link_activity uses for
     * activity (link.h: payload_flags() describes the payload the most
     * recent read_payload() call produced), cleared at the top of every
     * MQTT read, by spectrum_net_mqtt_link_reset, and -- so that DIRECT
     * reads a real zero here without this function having to ask which
     * transport is live -- by spectrum_net_start_uart above. */
    return net_mqtt_flags;
}

void spectrum_net_background_drain(void)
{
    if (netchesszx_transport_is_mqtt()) {
        nc_mqtt_pump();
        return;
    }
    nc_pump();
}

/* link.h also declares spectrum_net_last_ip/spectrum_net_sync_time -- not
 * implemented here, same S9 MQTT-lag-pass budget valve and same reasoning
 * as spectrum_net_listen and friends above (their spectrum_link_* aliases
 * are only called from app.c, not linked into this port). Sprinter already
 * has a hardware RTC (BIOS_CMOS_TEST, sampled by trampoline.asm into
 * rtc_present -- platform_primitives.asm's RTC_PRESENT banner) rather than
 * ZX's ESP-AT NTP path, so sync_time would have had nothing to do anyway. */

/* S8 step 8a/8b: thin WIN1 wrapper dispatching the NET overlay's own
 * DIRECT-join/config screen (src/sprinter/net_ui_sprinter.c, moved off the
 * WIN3 cold page onto its own WIN3 page -- that file's own header has the
 * full rationale). Same shape as restore.c/saveload.c/fileui.c's own thin
 * wrappers around spectrum_overlay_exec_cached: the whole body is the
 * dispatch, no local state of its own. Replaces the cold-page-native
 * spectrum_net_join_ui() session_sprinter.c used to call same-page before
 * this move -- gen_sprinter_cold_defs.py's COLD_RESIDENT_SYMBOLS bridges
 * that caller to this WIN1 symbol now. */
uint8_t spectrum_net_join_ui(void)
{
    return spectrum_overlay_exec_cached(SPECTRUM_OVL_NET_CONNECT,
                                        SPECTRUM_OVL_NET_CONNECT_SCREEN);
}

/* --- link.h's MQTT half (S8 step 8c) ------------------------------------
 * start/activate_side/probe_seat dispatch the NET overlay's own MQTT
 * connect-lifecycle entries (src/sprinter/net_mqtt_ui_sprinter.c, entries
 * 0/1/3 -- see entry_net_sprinter.asm); publish_presence/publish_setup
 * build and send their packet inline above (net_mqtt_publish_suffix).
 * publish_offline (link.h's sixth MQTT entry) is NOT here -- src/spectrum/
 * transport/mqtt_session_wire.c already implements it portably, calling
 * back into publish_presence/publish_setup below, the same way it does on
 * ZX/Next. */
uint8_t spectrum_net_mqtt_start(void)
{
    nc_mqtt_reset();
    spectrum_net_mqtt_link_reset();
    return spectrum_overlay_exec_cached(SPECTRUM_OVL_MQTT_CONNECT,
                                        SPECTRUM_OVL_MQTT_CONNECT_START);
}

uint8_t spectrum_net_mqtt_activate_side(void)
{
    return spectrum_overlay_exec_cached(SPECTRUM_OVL_MQTT_CONNECT,
                                        SPECTRUM_OVL_MQTT_CONNECT_ACTIVATE);
}

uint8_t spectrum_net_mqtt_probe_seat(void)
{
    return spectrum_overlay_exec_cached(SPECTRUM_OVL_MQTT_CONNECT,
                                        SPECTRUM_OVL_MQTT_CONNECT_PROBE_SEAT);
}

uint8_t spectrum_net_mqtt_publish_presence(void)
{
    return net_mqtt_publish_suffix(spectrum_net_mqtt_presence_suffix(),
                                   spectrum_net_mqtt_presence_payload(), 1u);
}

uint8_t spectrum_net_mqtt_publish_setup(uint8_t mode) NETCHESSZX_FASTCALL
{
    char setup[32];

    if (mode == SPECTRUM_LINK_MQTT_SETUP_CLEAR) {
        return net_mqtt_publish_suffix("meta", "", 1u);
    }
    spectrum_net_mqtt_setup_payload(setup);
    return net_mqtt_publish_suffix(
        "meta", setup,
        (uint8_t)(mode == SPECTRUM_LINK_MQTT_SETUP_RETAINED));
}
