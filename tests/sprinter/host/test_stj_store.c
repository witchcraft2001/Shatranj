#include <assert.h>
#include <stdio.h>
#include <string.h>

#include "sprinter/game_journal.h"
#include "sprinter/game_snapshot.h"
#include "sprinter/recovery.h"
#include "sprinter/stj_save.h"
#include "sprinter/stj_dss.h"

#define MAX_SAVE (NETCHESSZX_STJ_HEADER_SIZE + SPRINTER_JOURNAL_BYTES)

typedef struct {
    char name[13];
    size_t size;
    uint8_t data[MAX_SAVE];
} file_t;

static file_t files[12];
static uint8_t stage[2u * SPRINTER_JOURNAL_BYTES];
static uint8_t journal[SPRINTER_JOURNAL_BYTES];
static sprinter_journal_info_t journal_info = {1u, 0u};
static size_t offset;
static unsigned operation, fail_at;
static uint8_t short_write;
uint8_t sprinter_stj_pending;
uint8_t sprinter_recovery_events, sprinter_recovery_working;
uint8_t sprinter_recovery_ack_wait, sprinter_recovery_seat;
uint16_t sprinter_recovery_epoch;
static uint16_t recovery_ply, journal_written;
static size_t journal_read;
extern void sprinter_recovery_test_reboot(void);

static file_t *find(const char *name)
{
    size_t i;
    for (i = 0; i < sizeof(files) / sizeof(files[0]); ++i) {
        if (!strcmp(files[i].name, name)) return files + i;
    }
    return NULL;
}

uint8_t sprinter_stj_dss(stj_dss_request_t *req)
{
    const char *name = (const char *)req->address;
    file_t *file = files + req->argument;
    size_t amount = req->amount;

    if (++operation == fail_at) return 24u;
    switch (req->function) {
    case 0x02:
        req->argument = 1u;
        return 0u;
    case 0x1d:
        return 0u;
    case 0x1e:
        strcpy((char *)req->address, "\\");
        return 0u;
    case 0x0b:
        if (find(name)) return 7u;
        file = find("");
        assert(file);
        strcpy(file->name, name);
        file->size = 0u;
        req->argument = (uint8_t)(file - files);
        break;
    case 0x0e:
        file = find(name);
        if (!file) return 3u;
        file->name[0] = '\0';
        break;
    case 0x10:
        file = find(name);
        if (!file) return 3u;
        if (find((const char *)req->amount)) return 7u;
        strcpy(file->name, (const char *)req->amount);
        break;
    case 0x11:
        file = find(name);
        if (!file) return 3u;
        req->argument = (uint8_t)(file - files);
        break;
    case 0x12:
        return 0u;
    case 0x13:
        if (amount > file->size - offset) amount = file->size - offset;
        memcpy((void *)req->address, file->data + offset, amount);
        if (strstr(file->name, ".JRN")) journal_read += amount;
        req->result = (uint16_t)amount;
        offset += amount;
        return 0u;
    case 0x14:
        if (short_write && amount) --amount;
        assert(offset + amount <= MAX_SAVE);
        memcpy(file->data + offset, name, amount);
        offset += amount;
        file->size = offset;
        if (strstr(file->name, ".JRN")) journal_written += amount;
        return 0u;
    default:
        assert(0);
    }
    offset = 0u;
    return 0u;
}

sprinter_dss_address_t esx_buf;
uint16_t esx_result;
static unsigned directory_index;
void esx_opendir(const char *dir) { (void)dir; directory_index = 0u; }
uint8_t esx_fclose(void) { return 0u; }

void esx_readdir(void)
{
    char *entry = (char *)esx_buf;
    while (directory_index < sizeof(files) / sizeof(files[0])) {
        const char *name = files[directory_index++].name;
        if (name[0]) {
            entry[0] = 0;
            strcpy(entry + 1u, name);
            esx_result = 1u;
            return;
        }
    }
    esx_result = 0u;
}

const char *spectrum_platform_save_dir(void) { return ""; }
uint16_t spectrum_net_runtime_fat_date(void) { return 0u; }
uint16_t spectrum_net_runtime_fat_time(void) { return 0u; }
void spectrum_net_background_drain(void) {}

uint8_t spectrum_restore_decode(const char *wire, spectrum_board_snapshot_t *position,
                                netchesszx_save_meta_t *meta)
{
    (void)position;
    memset(meta, 0, sizeof(*meta));
    if (wire[0] == 'R') {
        meta->ply = (uint8_t)wire[1] | ((uint16_t)(uint8_t)wire[2] << 8);
        meta->flags = (uint8_t)wire[3];
        meta->host_color = (uint8_t)wire[4];
        return 1u;
    }
    meta->ply = 1u;
    return (uint8_t)(wire[0] == 'A' || wire[0] == 'B');
}

void sprinter_journal_transfer(uint8_t action, void *chunk, uint16_t at, uint16_t size)
{
    if (action == SPRINTER_JOURNAL_DESCRIBE) *(sprinter_journal_info_t *)chunk = journal_info;
    else if (action == SPRINTER_JOURNAL_EXPORT) memcpy(chunk, journal + at, size);
    else {
        memcpy(journal + at, chunk, size);
        journal_info.count = (at + size) / 2u;
    }
}

void sprinter_journal_reset(uint16_t ply, uint8_t partial)
{
    (void)ply;
    journal_info.count = 0u;
    journal_info.partial = partial;
}

void sprinter_stj_stage_copy(uint8_t writing, uint16_t at, void *chunk, uint16_t size)
{
    assert(at + size <= sizeof(stage));
    if (writing) memcpy(stage + at, chunk, size);
    else memcpy(chunk, stage + at, size);
}

uint8_t sprinter_stj_replay(uint16_t count, const spectrum_board_snapshot_t *snapshot,
                            uint16_t *window, uint8_t *visible, uint16_t base)
{
    (void)snapshot;
    (void)window;
    *visible = 0u;
    /* The recovery fixture starts with e2e4. A different first move in
     * its journal cannot reproduce the saved position. */
    return base ? count != 0u && stage[base] == 52u : count == 1u;
}

void sprinter_log_import(const uint16_t *moves, uint8_t count, uint16_t ply)
{
    (void)moves;
    (void)count;
    assert(ply == 1u);
}

void sprinter_log_restored(uint16_t ply)
{
    assert(ply == 1u);
}

uint8_t sprinter_capture_save(char *wire)
{
    memset(wire, 0, NETCHESSZX_SAVE_WIRE_B64_SIZE);
    wire[0] = 'R';
    wire[1] = (char)recovery_ply;
    wire[2] = (char)(recovery_ply >> 8);
    wire[3] = NETCHESSZX_SAVE_FLAG_ACTIVE;
    wire[4] = sprinter_recovery_seat & SPRINTER_RECOVERY_NETWORK ? 1 : 0;
    return 1u;
}

void sprinter_recovery_retry(void)
{
    sprinter_recovery_events |= SPRINTER_RECOVERY_DIRTY;
}

static void reboot_recovery(void)
{
    sprinter_recovery_test_reboot();
    sprinter_recovery_events = sprinter_recovery_working = sprinter_stj_pending = 0u;
    sprinter_recovery_epoch = 0u;
}

static void set_recovery_ply(uint16_t ply)
{
    journal_info.count = recovery_ply = ply;
    sprinter_recovery_events |= SPRINTER_RECOVERY_DIRTY;
}

static unsigned checkpoint_until(unsigned limit)
{
    unsigned ticks;

    for (ticks = 0u; ticks < limit &&
         (sprinter_recovery_events || sprinter_recovery_working); ++ticks) {
        unsigned previous = operation;
        uint8_t result = sprinter_recovery_io(SPRINTER_RECOVERY_STEP, 0);
        assert(operation - previous <= 1u);
        if (result) break;
    }
    return ticks;
}

static void rewrite_sequence(const char *name, uint16_t sequence)
{
    uint8_t *bytes = find(name)->data;
    uint16_t crc;

    bytes[6] = (uint8_t)sequence;
    bytes[7] = (uint8_t)(sequence >> 8);
    crc = netchesszx_crc16_ccitt(0xffffu, bytes, 76u);
    bytes[76] = (uint8_t)crc;
    bytes[77] = (uint8_t)(crc >> 8);
}

static void test_recovery(void)
{
    static file_t checkpoint[12], both[12];
    sprinter_recovery_info_t info;
    unsigned stop, steps, calls, retirement_calls;

    memset(files, 0, sizeof(files));
    reboot_recovery();
    journal_info.partial = 0u;
    sprinter_recovery_seat = SPRINTER_RECOVERY_NETWORK | SPRINTER_RECOVERY_HOST |
                             SPRINTER_RECOVERY_BLACK;
    set_recovery_ply(1u);
    checkpoint_until(250u);
    assert(!sprinter_recovery_working && !sprinter_recovery_events);
    assert(sprinter_recovery_io(SPRINTER_RECOVERY_PROBE, &info) == SPRINTER_RECOVERY_OK);
    assert(info.count == 1u && info.flags == sprinter_recovery_seat);
    memcpy(checkpoint, files, sizeof(files));

    reboot_recovery();
    operation = 0u;
    set_recovery_ply(2u);
    steps = checkpoint_until(250u);
    calls = operation;
    assert(!sprinter_recovery_working && !sprinter_recovery_events);
    memcpy(both, files, sizeof(files));
    /* A newer generation can have valid checksums but fail replay. If
     * the player resumes the older one, it must survive the next write. */
    {
        file_t *bad = find("SHATRCV1.JRN");
        uint8_t *header = find("SHATRCV1.RCV")->data;
        uint16_t crc;
        bad->data[0] ^= 1u;
        crc = netchesszx_crc16_ccitt(0xffffu, bad->data, bad->size);
        header[12] = (uint8_t)crc;
        header[13] = (uint8_t)(crc >> 8);
        rewrite_sequence("SHATRCV1.RCV", 2u);
        reboot_recovery();
        assert(sprinter_recovery_io(SPRINTER_RECOVERY_STAGE, &info) == SPRINTER_RECOVERY_OK);
        assert(info.count == 1u);
        sprinter_stj_pending = 0u;
        ++sprinter_recovery_epoch;
        set_recovery_ply(3u);
        /* Retry the first failed write without discarding the good source. */
        fail_at = operation + 1u;
        for (stop = 0u; stop < 100u && find("SHATRCV0.JRN") && find("SHATRCV1.JRN"); ++stop) {
            checkpoint_until(1u);
        }
        assert(operation > fail_at);
        fail_at = 0u;
        assert(stop < 100u);
        reboot_recovery();
        assert(sprinter_recovery_io(SPRINTER_RECOVERY_PROBE, &info) == SPRINTER_RECOVERY_OK);
        assert(info.count == 1u);
    }
    for (stop = 0u; stop <= steps; ++stop) {
        memcpy(files, checkpoint, sizeof(files));
        reboot_recovery();
        set_recovery_ply(2u);
        checkpoint_until(stop);
        reboot_recovery();
        assert(sprinter_recovery_io(SPRINTER_RECOVERY_PROBE, &info) == SPRINTER_RECOVERY_OK);
        assert(info.count == 1u || info.count == 2u);
    }
    for (stop = 1u; stop <= calls; ++stop) {
        memcpy(files, checkpoint, sizeof(files));
        reboot_recovery();
        operation = 0u;
        fail_at = stop;
        set_recovery_ply(2u);
        checkpoint_until(250u);
        fail_at = 0u;
        reboot_recovery();
        assert(sprinter_recovery_io(SPRINTER_RECOVERY_PROBE, &info) == SPRINTER_RECOVERY_OK);
        assert(info.count == 1u || info.count == 2u);
    }
    memcpy(files, checkpoint, sizeof(files));
    reboot_recovery();
    short_write = 1u;
    set_recovery_ply(2u);
    checkpoint_until(250u);
    short_write = 0u;
    reboot_recovery();
    assert(sprinter_recovery_io(SPRINTER_RECOVERY_PROBE, &info) == SPRINTER_RECOVERY_OK);
    assert(info.count == 1u);

    memcpy(files, both, sizeof(files));
    reboot_recovery();
    rewrite_sequence("SHATRCV0.RCV", 0xffffu);
    rewrite_sequence("SHATRCV1.RCV", 0u);
    assert(sprinter_recovery_io(SPRINTER_RECOVERY_PROBE, &info) == SPRINTER_RECOVERY_OK);
    assert(info.count == 2u && info.sequence == 0u);
    rewrite_sequence("SHATRCV0.RCV", 0u);
    assert(sprinter_recovery_io(SPRINTER_RECOVERY_PROBE, &info) == SPRINTER_RECOVERY_OK);
    assert(info.count == 1u);
    rewrite_sequence("SHATRCV1.RCV", 0x8000u);
    assert(sprinter_recovery_io(SPRINTER_RECOVERY_PROBE, &info) == SPRINTER_RECOVERY_OK);
    assert(info.count == 1u);
    rewrite_sequence("SHATRCV1.RCV", 1u);
    find("SHATRCV1.JRN")->data[0] ^= 1u;
    assert(sprinter_recovery_io(SPRINTER_RECOVERY_PROBE, &info) == SPRINTER_RECOVERY_OK);
    assert(info.count == 1u);
    find("SHATRCV1.JRN")->data[0] ^= 1u;
    assert(sprinter_recovery_io(SPRINTER_RECOVERY_STAGE, &info) == SPRINTER_RECOVERY_OK);
    assert(info.count == 2u && sprinter_stj_pending);
    assert(!memcmp(stage + SPRINTER_JOURNAL_BYTES, journal, 4u));
    assert(sprinter_recovery_io(SPRINTER_RECOVERY_PROBE, &info) == SPRINTER_RECOVERY_BUSY);
    sprinter_stj_pending = 0u;

    /* Three publications in a single game exercise the append path. */
    memset(files, 0, sizeof(files));
    reboot_recovery();
    set_recovery_ply(1u);
    checkpoint_until(250u);
    set_recovery_ply(2u);
    checkpoint_until(250u);
    journal_written = 0u;
    set_recovery_ply(3u);
    checkpoint_until(250u);
    assert(journal_written == 4u && find("SHATRCV0.JRN")->size == 6u);
    assert(sprinter_recovery_io(SPRINTER_RECOVERY_PROBE, &info) == SPRINTER_RECOVERY_OK);
    assert(info.count == 3u);

    memcpy(checkpoint, files, sizeof(files));
    reboot_recovery();
    sprinter_recovery_events = SPRINTER_RECOVERY_RETIRE;
    operation = 0u;
    steps = checkpoint_until(250u);
    retirement_calls = operation;
    assert(sprinter_recovery_io(SPRINTER_RECOVERY_PROBE, &info) == SPRINTER_RECOVERY_RETIRED);
    for (stop = 0u; stop <= steps; ++stop) {
        uint8_t result;
        memcpy(files, checkpoint, sizeof(files));
        reboot_recovery();
        sprinter_recovery_events = SPRINTER_RECOVERY_RETIRE;
        checkpoint_until(stop);
        reboot_recovery();
        result = sprinter_recovery_io(SPRINTER_RECOVERY_PROBE, &info);
        assert(result == SPRINTER_RECOVERY_RETIRED ||
               (result == SPRINTER_RECOVERY_OK && info.count == 3u));
    }
    for (stop = 1u; stop <= retirement_calls; ++stop) {
        uint8_t result;
        memcpy(files, checkpoint, sizeof(files));
        reboot_recovery();
        operation = 0u;
        fail_at = stop;
        sprinter_recovery_events = SPRINTER_RECOVERY_RETIRE;
        checkpoint_until(250u);
        fail_at = 0u;
        reboot_recovery();
        result = sprinter_recovery_io(SPRINTER_RECOVERY_PROBE, &info);
        assert(result == SPRINTER_RECOVERY_RETIRED ||
               (result == SPRINTER_RECOVERY_OK && info.count == 3u));
    }

    memset(files, 0, sizeof(files));
    reboot_recovery();
    journal_info.count = SPRINTER_JOURNAL_CAPACITY;
    journal_info.partial = 1u;
    recovery_ply = SPRINTER_JOURNAL_CAPACITY + 4u;
    sprinter_recovery_events = SPRINTER_RECOVERY_DIRTY;
    steps = checkpoint_until(250u);
    assert(steps >= 128u && !sprinter_recovery_events && !sprinter_recovery_working);
    assert(sprinter_recovery_io(SPRINTER_RECOVERY_STAGE_TICK, &info) == SPRINTER_RECOVERY_MORE);
    assert(sprinter_recovery_io(SPRINTER_RECOVERY_STAGE_TICK, &info) == SPRINTER_RECOVERY_MORE);
    assert(sprinter_recovery_io(SPRINTER_RECOVERY_STEP, 0) == SPRINTER_RECOVERY_BUSY);
    assert(sprinter_recovery_io(SPRINTER_RECOVERY_CANCEL, 0) == SPRINTER_RECOVERY_OK);
    checkpoint_until(5u);
    assert(!sprinter_stj_pending && !sprinter_recovery_working);
    {
        uint8_t result = SPRINTER_RECOVERY_MORE;
        journal_read = 0u;
        for (steps = 0u; steps < 180u && result == SPRINTER_RECOVERY_MORE; ++steps) {
            unsigned before = operation;
            result = sprinter_recovery_io(SPRINTER_RECOVERY_STAGE_TICK, &info);
            assert(operation - before <= 1u);
        }
        assert(result == SPRINTER_RECOVERY_OK && journal_read == sizeof(journal));
    }
    assert(info.count == SPRINTER_JOURNAL_CAPACITY && (info.flags & SPRINTER_RECOVERY_PARTIAL));
    assert(!memcmp(stage + SPRINTER_JOURNAL_BYTES, journal, sizeof(journal)));
    printf("[OK] Recovery checkpoints, append, wraparound, staging, capacity and %u I/O faults\n",
           calls + retirement_calls);
}

int main(void)
{
    const char name[] = "01000000";
    char a[60], b[60], out[60];
    file_t initial[12];
    unsigned stop, calls;
    uint16_t count, ply = 0u;

    assert(netchesszx_crc16_ccitt(0xffffu, (const uint8_t *)"123456789", 9u) == 0x29b1u);
    memset(a, 'A', sizeof(a));
    memset(b, 'B', sizeof(b));
    journal[0] = 52u;
    journal[1] = 9u; /* e2e4 */
    assert(sprinter_stj_io(SPRINTER_STJ_SAVE, "01", a) == 0);
    assert(sprinter_stj_header_read(find("01000000.STJ")->data, &count) && count == 1u);
    /* Header verification zeroes its checksum field. Restore the fixture. */
    sprinter_stj_header_write(find("01000000.STJ")->data, 1u,
        netchesszx_crc16_ccitt(0xffffu, journal, 2u), 1u, a);
    assert(sprinter_stj_records_scan(journal, 1u, &ply, 1u) && ply == 1u);
    memcpy(initial, files, sizeof(files));
    operation = 0u;
    assert(sprinter_stj_io(SPRINTER_STJ_SAVE, name, b) == 0);
    calls = operation;
    assert(find("01000000.SJB"));
    assert(sprinter_stj_io(SPRINTER_STJ_LOAD, name, out) == 0 && out[0] == 'B');

    for (stop = 1u; stop <= calls; ++stop) {
        memcpy(files, initial, sizeof(files));
        operation = 0u;
        fail_at = stop;
        (void)sprinter_stj_io(SPRINTER_STJ_SAVE, name, b);
        fail_at = 0u;
        assert(sprinter_stj_io(SPRINTER_STJ_LOAD, name, out) == 0);
        assert(out[0] == 'A' || out[0] == 'B');
    }
    memcpy(files, initial, sizeof(files));
    short_write = 1u;
    assert(sprinter_stj_io(SPRINTER_STJ_SAVE, name, b) != 0);
    short_write = 0u;
    assert(sprinter_stj_io(SPRINTER_STJ_LOAD, name, out) == 0 && out[0] == 'A');
    assert(sprinter_stj_io(SPRINTER_STJ_ERASE, name, out) == 0);
    assert(!find("01000000.STJ") && !find("01000000.SJB"));
    memcpy(files, initial, sizeof(files));
    {
        file_t *damaged = find("");
        strcpy(damaged->name, "016C1800.STJ");
        memcpy(damaged->data, "STJ1", 4u);
        damaged->size = 4u;
    }
    assert(sprinter_stj_io(SPRINTER_STJ_LOAD, "016C1800", out) == 0u && out[0] == 'A');
    {
        file_t *large = find("");
        strcpy(large->name, "02000000.STJ");
        sprinter_stj_header_write(large->data, SPRINTER_JOURNAL_CAPACITY + 1u,
                                  0xffffu, 0u, a);
        large->size = NETCHESSZX_STJ_HEADER_SIZE;
        assert(sprinter_stj_io(SPRINTER_STJ_LOAD, "02000000", out) == SPRINTER_STJ_LIMIT);
        large->data[14] ^= 1u;
        assert(sprinter_stj_io(SPRINTER_STJ_LOAD, "02000000", out) == SPRINTER_STJ_DATA);
    }
    {
        size_t i;
        for (i = 2u; i < sizeof(journal); ++i) journal[i] = journal[i % 2u];
        journal_info.count = SPRINTER_JOURNAL_CAPACITY;
        journal_info.partial = 1u;
        assert(sprinter_stj_io(SPRINTER_STJ_SAVE, "03", b) == 0u);
        assert(find("03000000.STJ")->size == MAX_SAVE);
        assert(sprinter_stj_io(SPRINTER_STJ_LOAD, "03000000", out) == 0u);
        assert(sprinter_stj_io(SPRINTER_STJ_ADOPT, 0, 0) == 0u);
        assert(out[0] == 'B' && journal_info.count == SPRINTER_JOURNAL_CAPACITY);
    }
    {
        file_t *bare = find("");
        strcpy(bare->name, "04000000.STJ");
        memcpy(bare->data, a, sizeof(a));
        bare->size = sizeof(a);
        memset(out, 'X', sizeof(out));
        assert(sprinter_stj_io(SPRINTER_STJ_LOAD, "04000000", out) == SPRINTER_STJ_DATA);
        strcpy(bare->name, "04000000.SJB");
        assert(sprinter_stj_io(SPRINTER_STJ_LOAD, "04000000", out) == SPRINTER_STJ_DATA);
        assert(out[0] == 'X' && out[59] == 'X');
    }
    printf("[OK] STJ1 format and slot replacement at %u injected fault points\n", calls);
    test_recovery();
    return 0;
}
