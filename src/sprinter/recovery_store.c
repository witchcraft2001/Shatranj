/* Two independent DSS checkpoint pairs. The manifest is published last.
 * All buffers supplied to DSS and bank bridges live on the WIN2 stack. */
#include <string.h>
#include "sprinter/recovery.h"
#include "sprinter/game_journal.h"
#include "sprinter/stj_save.h"
#include "sprinter/stj_dss.h"

#define DSS_CREATE_NEW 0x0bu
#define DSS_DELETE 0x0eu
#define DSS_OPEN 0x11u
#define DSS_CLOSE 0x12u
#define DSS_READ 0x13u
#define DSS_WRITE 0x14u
#define DSS_MISSING 3u

#define RETIRED 1u
#define FLAGS_MASK 31u
#define FLAGS 5u
#define SEQUENCE 6u
#define INSTANCE 8u
#define COUNT 10u
#define JOURNAL_CRC 12u
#define WIRE 16u
#define HEADER_CRC 76u
#define HEADER_SIZE 78u
#define BLOCK_SIZE 128u
#define RECOVERY_STAGE_BASE SPRINTER_JOURNAL_BYTES
#define NONE 2u
#define MORE 255u

extern const char *spectrum_platform_save_dir(void);

typedef struct {
    uint8_t bytes[HEADER_SIZE];
} manifest_t;

static manifest_t slots[2], candidate;
static uint8_t valid, selected, initialized;
static uint8_t phase, scan_phase, scanner, target, open_handle, opened;
static uint8_t scan_result;
static uint16_t offset, crc, reached, epoch, instance;
static uint16_t instance_epoch;
static uint8_t instance_known;

enum {
    IDLE, SCAN, CAPTURE, APPEND_OPEN, APPEND_COMPARE, REBUILD_CLOSE,
    JOURNAL_DELETE, JOURNAL_CREATE, JOURNAL_WRITE, JOURNAL_CLOSE,
    VERIFY_OPEN, VERIFY_CHUNK, VERIFY_CLOSE, MANIFEST_DELETE, MANIFEST_CREATE,
    MANIFEST_WRITE, MANIFEST_CLOSE, PUBLISH, CLEANUP, INVALIDATE_OLD, CONFIRM_OLD
};

enum { READ_HEADER_OPEN, READ_HEADER, READ_HEADER_CLOSE, READ_JOURNAL_OPEN,
       READ_JOURNAL_CHUNK, READ_JOURNAL_CLOSE };

static uint16_t get_word(const uint8_t *p)
{
    return (uint16_t)p[0] | ((uint16_t)p[1] << 8);
}

static void put_word(uint8_t *p, uint16_t word)
{
    p[0] = (uint8_t)word;
    p[1] = (uint8_t)(word >> 8);
}

static uint8_t newer(uint16_t a, uint16_t b)
{
    uint16_t difference = a - b;
    return difference != 0u && difference < 0x8000u;
}

static uint8_t selected_slot(void)
{
    if (valid == 0u) return NONE;
    if (valid == 2u ||
        (valid == 3u && newer(get_word(slots[1].bytes + SEQUENCE),
                             get_word(slots[0].bytes + SEQUENCE)))) return 1u;
    return 0u;
}

static uint8_t file_call(uint8_t fn, uint8_t mode, uint8_t slot, uint8_t journal)
{
    char path[84];
    char *name;
    uint8_t error;
    stj_dss_request_t req;

    strcpy(path, spectrum_platform_save_dir());
    name = path + strlen(path);
    strcpy(name, journal ? "SHATRCV0.JRN" : "SHATRCV0.RCV");
    name[7] = (char)('0' + slot);
    req.function = fn;
    req.argument = mode;
    req.address = (sprinter_dss_address_t)path;
    req.amount = 0u;
    error = sprinter_stj_dss(&req);
    if (!error && fn != DSS_DELETE) {
        open_handle = req.argument;
        opened = 1u;
    }
    return error;
}

static uint8_t handle_call(uint8_t fn, void *buffer, uint16_t size, uint16_t *read)
{
    stj_dss_request_t req;
    uint8_t error;

    req.function = fn;
    req.argument = open_handle;
    req.address = (sprinter_dss_address_t)buffer;
    req.amount = size;
    error = sprinter_stj_dss(&req);
    if (!error && read != 0) *read = req.result;
    if (!error && fn == DSS_CLOSE) opened = 0u;
    return error;
}

static uint8_t removed(uint8_t slot, uint8_t journal)
{
    uint8_t error = file_call(DSS_DELETE, 0u, slot, journal);
    return error == 0u || error == DSS_MISSING;
}

static uint8_t playable(const manifest_t *record, netchesszx_save_meta_t *meta)
{
    spectrum_board_snapshot_t position;
    char wire[NETCHESSZX_SAVE_WIRE_B64_SIZE];

    memcpy(wire, record->bytes + WIRE, sizeof(wire));
    return spectrum_restore_decode(wire, &position, meta) &&
           meta->ply != 0u && (meta->flags & NETCHESSZX_SAVE_FLAG_ACTIVE) &&
           !(meta->flags & NETCHESSZX_SAVE_FLAG_GAME_OVER);
}

static uint8_t manifest_status(const manifest_t *record)
{
    const uint8_t *b = record->bytes;
    netchesszx_save_meta_t meta;
    uint8_t flags = b[FLAGS];
    uint8_t i;

    if (memcmp(b, "RCV1", 4u) || b[4] != 1u || (flags & ~FLAGS_MASK) ||
        b[14] || b[15] || get_word(b + COUNT) > SPRINTER_JOURNAL_CAPACITY ||
        get_word(b + HEADER_CRC) != netchesszx_crc16_ccitt(NETCHESSZX_STJ_CRC_INIT, b, HEADER_CRC)) {
        return SPRINTER_RECOVERY_INVALID;
    }
    if (flags == RETIRED) {
        if (get_word(b + COUNT) || get_word(b + JOURNAL_CRC) != NETCHESSZX_STJ_CRC_INIT) {
            return SPRINTER_RECOVERY_INVALID;
        }
        for (i = WIRE; i < HEADER_CRC; ++i) {
            if (b[i]) return SPRINTER_RECOVERY_INVALID;
        }
        return SPRINTER_RECOVERY_RETIRED;
    }
    if ((flags & RETIRED) || !playable(record, &meta)) return SPRINTER_RECOVERY_INVALID;
    if (!(flags & SPRINTER_RECOVERY_NETWORK)) {
        if ((flags & (SPRINTER_RECOVERY_HOST | SPRINTER_RECOVERY_BLACK)) || meta.host_color) {
            return SPRINTER_RECOVERY_INVALID;
        }
    } else if ((uint8_t)((flags & SPRINTER_RECOVERY_BLACK) != 0u) !=
               (meta.host_color ^ (uint8_t)((flags & SPRINTER_RECOVERY_HOST) == 0u))) {
        return SPRINTER_RECOVERY_INVALID;
    }
    return SPRINTER_RECOVERY_OK;
}

static uint16_t chunk_length(uint16_t size)
{
    uint16_t length = size - offset;
    return length > BLOCK_SIZE ? BLOCK_SIZE : length;
}

/* Request one extra byte in the final block to distinguish exact EOF
 * from a torn or unexpected tail without a second small floppy read. */
static uint8_t read_journal(const manifest_t *record, uint8_t keep)
{
    uint8_t chunk[BLOCK_SIZE];
    uint16_t got, size = get_word(record->bytes + COUNT) * 2u;
    uint16_t length = chunk_length(size);
    uint8_t final = length < BLOCK_SIZE;

    if (handle_call(DSS_READ, chunk, length + final, &got)) return SPRINTER_RECOVERY_IO;
    if (got != length || !sprinter_stj_records_scan(chunk, length / 2u, &reached,
            (uint8_t)!(record->bytes[FLAGS] & SPRINTER_RECOVERY_PARTIAL))) {
        return SPRINTER_RECOVERY_INVALID;
    }
    crc = netchesszx_crc16_ccitt(crc, chunk, length);
    if (keep && length) sprinter_stj_stage_copy(1u, RECOVERY_STAGE_BASE + offset, chunk, length);
    offset += length;
    if (final) {
        netchesszx_save_meta_t meta;
        if (crc != get_word(record->bytes + JOURNAL_CRC)) return SPRINTER_RECOVERY_INVALID;
        if (!(record->bytes[FLAGS] & SPRINTER_RECOVERY_PARTIAL) &&
            (!playable(record, &meta) || meta.ply != reached)) return SPRINTER_RECOVERY_INVALID;
        return SPRINTER_RECOVERY_OK;
    }
    return MORE;
}

static void start_body(void)
{
    offset = reached = 0u;
    crc = NETCHESSZX_STJ_CRC_INIT;
}

/* Shared incremental slot reader. The writer scans at startup and after
 * uncertain I/O. Explicit probe/stage may also retain the journal bytes. */
static uint8_t scan_step(uint8_t slot, manifest_t *record, uint8_t keep, uint8_t header_only)
{
    uint8_t error, buffer[HEADER_SIZE + 1u];
    uint16_t got;

    switch (scan_phase) {
    case READ_HEADER_OPEN:
        error = file_call(DSS_OPEN, 1u, slot, 0u);
        if (error) return error == DSS_MISSING ? SPRINTER_RECOVERY_ABSENT : SPRINTER_RECOVERY_IO;
        scan_phase = READ_HEADER;
        break;
    case READ_HEADER:
        scan_result = SPRINTER_RECOVERY_IO;
        if (!handle_call(DSS_READ, buffer, sizeof(buffer), &got)) {
            scan_result = SPRINTER_RECOVERY_INVALID;
            if (got == HEADER_SIZE) {
                memcpy(record->bytes, buffer, HEADER_SIZE);
                scan_result = manifest_status(record);
            }
        }
        scan_phase = READ_HEADER_CLOSE;
        break;
    case READ_HEADER_CLOSE:
        scan_phase = READ_HEADER_OPEN;
        if (handle_call(DSS_CLOSE, 0, 0u, 0)) return SPRINTER_RECOVERY_IO;
        if (scan_result || header_only) return scan_result;
        scan_phase = READ_JOURNAL_OPEN;
        break;
    case READ_JOURNAL_OPEN:
        error = file_call(DSS_OPEN, 1u, slot, 1u);
        if (error) {
            scan_phase = READ_HEADER_OPEN;
            return error == DSS_MISSING ? SPRINTER_RECOVERY_INVALID : SPRINTER_RECOVERY_IO;
        }
        start_body();
        scan_phase = READ_JOURNAL_CHUNK;
        break;
    case READ_JOURNAL_CHUNK:
        scan_result = read_journal(record, keep);
        if (scan_result != MORE) scan_phase = READ_JOURNAL_CLOSE;
        break;
    default:
        scan_phase = READ_HEADER_OPEN;
        if (handle_call(DSS_CLOSE, 0, 0u, 0)) return SPRINTER_RECOVERY_IO;
        return scan_result;
    }
    return MORE;
}

enum { QUERY_IDLE, QUERY_SCAN, QUERY_PICK, QUERY_READ, QUERY_REPLAY };
static uint8_t query, query_slot, query_bad, query_begin;

static uint8_t query_done(uint8_t result)
{
    query = QUERY_IDLE;
    scan_phase = READ_HEADER_OPEN;
    if (opened) {
        phase = CLEANUP;
        sprinter_recovery_working = 1u;
    }
    return result;
}

static uint8_t query_step(uint8_t stage, sprinter_recovery_info_t *info)
{
    uint8_t result, mode;
    char wire[NETCHESSZX_SAVE_WIRE_B64_SIZE];

    switch (query) {
    case QUERY_IDLE:
        if (phase != IDLE || opened || sprinter_stj_pending) return SPRINTER_RECOVERY_BUSY;
        valid = initialized = query_bad = query_slot = 0u;
        query = QUERY_SCAN;
        break;
    case QUERY_SCAN:
        /* Rank the manifests first. QUERY_READ validates and stages the
         * chosen journal in one pass, falling back on a damaged generation. */
        result = scan_step(query_slot, &slots[query_slot], 0u, 1u);
        if (result == MORE) break;
        if (result == SPRINTER_RECOVERY_IO) return query_done(result);
        if (result == SPRINTER_RECOVERY_INVALID) query_bad = 1u;
        if (result == SPRINTER_RECOVERY_OK || result == SPRINTER_RECOVERY_RETIRED) {
            valid |= 1u << query_slot;
        }
        if (++query_slot == 2u) query = QUERY_PICK;
        break;
    case QUERY_PICK:
        query_slot = selected_slot();
        if (query_slot == NONE) {
            return query_done(query_bad ? SPRINTER_RECOVERY_INVALID : SPRINTER_RECOVERY_ABSENT);
        }
        query = QUERY_READ;
        break;
    case QUERY_READ:
        result = scan_step(query_slot, &candidate, 1u, 0u);
        if (result == MORE) break;
        if (result == SPRINTER_RECOVERY_RETIRED || result == SPRINTER_RECOVERY_IO) {
            return query_done(result);
        }
        /* The manifest may have changed since selecting the generation. */
        if (result == SPRINTER_RECOVERY_OK &&
            !memcmp(candidate.bytes, slots[query_slot].bytes, HEADER_SIZE)) {
            query_begin = SPRINTER_STJ_HISTORY_BEGIN;
            query = QUERY_REPLAY;
            break;
        }
        goto reject;
    default:
        memcpy(wire, candidate.bytes + WIRE, sizeof(wire));
        mode = query_begin | (stage ? SPRINTER_STJ_HISTORY_STAGE : 0u);
        query_begin = 0u;
        result = sprinter_stj_recovery_history(wire, get_word(candidate.bytes + COUNT),
                    (uint8_t)!(candidate.bytes[FLAGS] & SPRINTER_RECOVERY_PARTIAL), mode);
        if (result == 2u) break;
        if (!result) goto reject;
        /* Protect the generation that actually replayed, even if a newer
         * manifest was readable but its journal failed validation. */
        selected = query_slot;
        initialized = 1u;
        info->sequence = get_word(candidate.bytes + SEQUENCE);
        info->instance = get_word(candidate.bytes + INSTANCE);
        info->count = get_word(candidate.bytes + COUNT);
        info->flags = candidate.bytes[FLAGS];
        memcpy(info->snapshot, wire, sizeof(wire));
        return query_done(SPRINTER_RECOVERY_OK);
    }
    return MORE;

reject:
    query_bad = 1u;
    valid &= (uint8_t)~(1u << query_slot);
    query = QUERY_PICK;
    return MORE;
}

static uint8_t fail_step(void)
{
    /* Restore a consumed request if its journal source is still current. */
    if (phase >= CAPTURE) {
        if (candidate.bytes[FLAGS] == RETIRED) sprinter_recovery_events |= SPRINTER_RECOVERY_RETIRE;
        else if (epoch == sprinter_recovery_epoch && !sprinter_recovery_ack_wait) {
            sprinter_recovery_retry();
        }
    }
    /* A failed write only makes its destination uncertain. Keep the
     * verified source across retries, including an earlier replay fallback. */
    if (initialized && selected != target) valid &= (uint8_t)~(1u << target);
    scan_phase = READ_HEADER_OPEN;
    phase = opened ? CLEANUP : IDLE;
    sprinter_recovery_working = opened;
    return SPRINTER_RECOVERY_IO;
}

static void finish(void)
{
    phase = IDLE;
    sprinter_recovery_working = 0u;
}

static void start_candidate(void)
{
    uint16_t seq = selected == NONE ? 1u : get_word(slots[selected].bytes + SEQUENCE) + 1u;

    target = selected == 0u ? 1u : 0u;
    memcpy(candidate.bytes, "RCV1", 4u);
    memset(candidate.bytes + 4u, 0, HEADER_SIZE - 4u);
    candidate.bytes[4] = 1u;
    put_word(candidate.bytes + SEQUENCE, seq);
    if (!instance_known || instance_epoch != sprinter_recovery_epoch) {
        instance_known = 1u;
        instance_epoch = sprinter_recovery_epoch;
        instance = seq;
    }
    put_word(candidate.bytes + INSTANCE, instance);
    epoch = sprinter_recovery_epoch;
}

static uint8_t capture(void)
{
    sprinter_journal_info_t journal;
    netchesszx_save_meta_t meta;
    char wire[NETCHESSZX_SAVE_WIRE_B64_SIZE];

    if (!sprinter_recovery_events) {
        finish();
        return SPRINTER_RECOVERY_OK;
    }
    start_candidate();
    if (!(sprinter_recovery_events & SPRINTER_RECOVERY_RETIRE)) {
        if (!sprinter_capture_save(wire)) return fail_step();
        memcpy(candidate.bytes + WIRE, wire, sizeof(wire));
        if (playable(&candidate, &meta)) {
            sprinter_journal_transfer(SPRINTER_JOURNAL_DESCRIBE, &journal, 0u, 0u);
            candidate.bytes[FLAGS] = sprinter_recovery_seat |
                                    (journal.partial ? SPRINTER_RECOVERY_PARTIAL : 0u);
            put_word(candidate.bytes + COUNT, journal.count);
            sprinter_recovery_events &= (uint8_t)~SPRINTER_RECOVERY_DIRTY;
            start_body();
            phase = JOURNAL_DELETE;
            if ((valid & (1u << target)) &&
                slots[target].bytes[FLAGS] == candidate.bytes[FLAGS] &&
                get_word(slots[target].bytes + INSTANCE) == instance &&
                get_word(slots[target].bytes + COUNT) <= journal.count) phase = APPEND_OPEN;
            return SPRINTER_RECOVERY_OK;
        }
        /* At ply zero and terminal positions, supersede an older live save. */
        sprinter_recovery_events &= (uint8_t)~SPRINTER_RECOVERY_DIRTY;
    }
    sprinter_recovery_events &= (uint8_t)~SPRINTER_RECOVERY_RETIRE;
    candidate.bytes[FLAGS] = RETIRED;
    memset(candidate.bytes + WIRE, 0, NETCHESSZX_SAVE_WIRE_B64_SIZE);
    put_word(candidate.bytes + JOURNAL_CRC, NETCHESSZX_STJ_CRC_INIT);
    phase = MANIFEST_DELETE;
    return SPRINTER_RECOVERY_OK;
}

static uint8_t step(void)
{
    uint8_t buffer[BLOCK_SIZE], expected[BLOCK_SIZE];
    uint16_t got, length;
    uint16_t size = get_word(candidate.bytes + COUNT) * 2u;
    uint8_t result, final;

    /* A journal replacement or retirement cancels only an unpublished
     * live candidate. Once publish starts, finish verification first. */
    if (phase >= APPEND_OPEN && phase < MANIFEST_CREATE &&
        candidate.bytes[FLAGS] != RETIRED &&
        (epoch != sprinter_recovery_epoch || (sprinter_recovery_events & SPRINTER_RECOVERY_RETIRE))) {
        valid &= (uint8_t)~(1u << target);
        phase = opened ? CLEANUP : IDLE;
        sprinter_recovery_working = opened;
        return SPRINTER_RECOVERY_OK;
    }
    switch (phase) {
    case IDLE:
        if (sprinter_recovery_events == 0u) break;
        sprinter_recovery_working = 1u;
        scanner = 0u;
        if (!initialized) valid = 0u;
        phase = initialized ? CAPTURE : SCAN;
        break;
    case SCAN:
        result = scan_step(scanner, &slots[scanner], 0u, 0u);
        if (result == MORE) break;
        if (result == SPRINTER_RECOVERY_IO) return fail_step();
        if (result == SPRINTER_RECOVERY_OK || result == SPRINTER_RECOVERY_RETIRED) valid |= 1u << scanner;
        if (++scanner == 2u) {
            selected = selected_slot();
            initialized = 1u;
            phase = CAPTURE;
        }
        break;
    case CAPTURE:
        return capture();
    case APPEND_OPEN:
        result = file_call(DSS_OPEN, 0u, target, 1u);
        if (result && result != DSS_MISSING) return fail_step();
        phase = result ? JOURNAL_DELETE : APPEND_COMPARE;
        break;
    case APPEND_COMPARE:
        length = chunk_length(get_word(slots[target].bytes + COUNT) * 2u);
        final = length < BLOCK_SIZE;
        if (handle_call(DSS_READ, buffer, length + final, &got)) return fail_step();
        if (length) sprinter_journal_transfer(SPRINTER_JOURNAL_EXPORT, expected, offset, length);
        if (got != length || memcmp(expected, buffer, length)) {
            phase = REBUILD_CLOSE;
            break;
        }
        crc = netchesszx_crc16_ccitt(crc, buffer, length);
        offset += length;
        if (final) phase = JOURNAL_WRITE;
        break;
    case REBUILD_CLOSE:
        if (handle_call(DSS_CLOSE, 0, 0u, 0)) return fail_step();
        start_body();
        phase = JOURNAL_DELETE;
        break;
    case JOURNAL_DELETE:
        if (!removed(target, 1u)) return fail_step();
        phase = JOURNAL_CREATE;
        break;
    case JOURNAL_CREATE:
        if (file_call(DSS_CREATE_NEW, 0u, target, 1u)) return fail_step();
        phase = JOURNAL_WRITE;
        break;
    case JOURNAL_WRITE:
        length = chunk_length(size);
        if (!length) {
            phase = JOURNAL_CLOSE;
            break;
        }
        sprinter_journal_transfer(SPRINTER_JOURNAL_EXPORT, buffer, offset, length);
        if (handle_call(DSS_WRITE, buffer, length, 0)) return fail_step();
        crc = netchesszx_crc16_ccitt(crc, buffer, length);
        offset += length;
        break;
    case JOURNAL_CLOSE:
        if (handle_call(DSS_CLOSE, 0, 0u, 0)) return fail_step();
        put_word(candidate.bytes + JOURNAL_CRC, crc);
        phase = VERIFY_OPEN;
        break;
    case VERIFY_OPEN:
        if (file_call(DSS_OPEN, 1u, target, 1u)) return fail_step();
        start_body();
        phase = VERIFY_CHUNK;
        break;
    case VERIFY_CHUNK:
        result = read_journal(&candidate, 0u);
        if (result == SPRINTER_RECOVERY_OK) phase = VERIFY_CLOSE;
        else if (result != MORE) return fail_step();
        break;
    case VERIFY_CLOSE:
        if (handle_call(DSS_CLOSE, 0, 0u, 0)) return fail_step();
        phase = MANIFEST_DELETE;
        break;
    case MANIFEST_DELETE:
        if (!removed(target, 0u)) return fail_step();
        put_word(candidate.bytes + HEADER_CRC,
                 netchesszx_crc16_ccitt(NETCHESSZX_STJ_CRC_INIT, candidate.bytes, HEADER_CRC));
        phase = MANIFEST_CREATE;
        break;
    case MANIFEST_CREATE:
        if (file_call(DSS_CREATE_NEW, 0u, target, 0u)) return fail_step();
        phase = MANIFEST_WRITE;
        break;
    case MANIFEST_WRITE:
        memcpy(buffer, candidate.bytes, HEADER_SIZE);
        if (handle_call(DSS_WRITE, buffer, HEADER_SIZE, 0)) return fail_step();
        phase = MANIFEST_CLOSE;
        break;
    case MANIFEST_CLOSE:
        if (handle_call(DSS_CLOSE, 0, 0u, 0)) return fail_step();
        phase = PUBLISH;
        break;
    case PUBLISH:
        result = scan_step(target, &slots[target], 0u, 1u);
        if (result == MORE) break;
        if ((result != SPRINTER_RECOVERY_OK && result != SPRINTER_RECOVERY_RETIRED) ||
            memcmp(candidate.bytes, slots[target].bytes, HEADER_SIZE)) return fail_step();
        valid |= 1u << target;
        selected = target;
        if (result == SPRINTER_RECOVERY_RETIRED) phase = INVALIDATE_OLD;
        else finish();
        break;
    case INVALIDATE_OLD:
        if (!removed(target ^ 1u, 0u)) return fail_step();
        phase = CONFIRM_OLD;
        break;
    case CONFIRM_OLD:
        if (file_call(DSS_OPEN, 1u, target ^ 1u, 0u) != DSS_MISSING) return fail_step();
        valid = 1u << target;
        instance_known = 0u;
        finish();
        break;
    default:
        if (opened && handle_call(DSS_CLOSE, 0, 0u, 0)) return SPRINTER_RECOVERY_IO;
        finish();
        break;
    }
    return SPRINTER_RECOVERY_OK;
}

uint8_t sprinter_recovery_io(uint8_t action, sprinter_recovery_info_t *info)
{
    uint8_t result;

    if (action == SPRINTER_RECOVERY_STEP) {
        return query == QUERY_IDLE ? step() : SPRINTER_RECOVERY_BUSY;
    }
    if (action == SPRINTER_RECOVERY_CANCEL) {
        if (query != QUERY_IDLE) query_done(SPRINTER_RECOVERY_ABSENT);
        return SPRINTER_RECOVERY_OK;
    }
    if (info == 0 || action > SPRINTER_RECOVERY_STAGE_TICK) return SPRINTER_RECOVERY_INVALID;
    do {
        result = query_step(action & 1u ? 0u : 1u, info);
    } while (result == MORE && action <= SPRINTER_RECOVERY_STAGE);
    return result;
}

#ifdef NETCHESSZX_HOST_TEST
void sprinter_recovery_test_reboot(void)
{
    valid = initialized = phase = scan_phase = opened = instance_known = query = 0u;
}
#endif
