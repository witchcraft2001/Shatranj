/* Sprinter FILE store. The candidate and replay data live in the FILE bank.
 * All buffers passed to DSS or a different bank reside on the WIN2 stack. */
#include <string.h>

#include "sprinter/stj_save.h"
#include "sprinter/stj_dss.h"
#include "sprinter/game_snapshot.h"
#include "sprinter/game_journal.h"

#define DSS_CURRENT_DRIVE 0x02u
#define DSS_CREATE_NEW 0x0bu
#define DSS_DELETE 0x0eu
#define DSS_RENAME 0x10u
#define DSS_OPEN 0x11u
#define DSS_CLOSE 0x12u
#define DSS_READ 0x13u
#define DSS_WRITE 0x14u
#define DSS_CHDIR 0x1du
#define DSS_CURRENT_DIR 0x1eu
#define DSS_NOT_FOUND 3u
#define DSS_EXISTS 7u
#define STJ_MISSING 6u
#define BLOCK_SIZE 128u
#define PATH_SIZE 84u

extern const char *spectrum_platform_save_dir(void);
extern uint16_t spectrum_net_runtime_fat_date(void);
extern uint16_t spectrum_net_runtime_fat_time(void);
extern void spectrum_net_background_drain(void);
extern uint8_t sprinter_stj_replay(uint16_t count,
                                   const spectrum_board_snapshot_t *snapshot,
                                   uint16_t *window, uint8_t *visible, uint16_t base);

static uint16_t staged_count;
static uint16_t staged_base;
static uint16_t staged_ply;
static uint16_t staged_crc;
static uint8_t staged_complete;
static uint16_t staged_window[14];
static uint8_t staged_visible;

static uint8_t dss_call(stj_dss_request_t *request, uint8_t fn,
                        uint8_t argument, const void *address, sprinter_dss_address_t amount)
{
    request->function = fn;
    request->argument = argument;
    request->address = (sprinter_dss_address_t)address;
    request->amount = amount;
    return sprinter_stj_dss(request);
}

static uint8_t path_call(uint8_t fn, const char *path, const char *new_name)
{
    stj_dss_request_t request;

    return dss_call(&request, fn, 0u, path, (sprinter_dss_address_t)new_name);
}

static char stamp_char(uint8_t value)
{
    return "0123456789ABCDEFGHIJKLMNOPQRSTUV"[value & 31u];
}

static uint8_t build_path(char *path, const char *name)
{
    const char *dir = spectrum_platform_save_dir();
    char *base;
    uint8_t i;

    if (name == 0 || name[0] < '0' || name[0] > '1' ||
        name[1] < '0' || name[1] > '9' ||
        (name[0] == '0' && name[1] == '0') ||
        (name[0] == '1' && name[1] != '0')) return 0u;
    strcpy(path, dir);
    base = path + strlen(path);
    if (name[2] == '\0') {
        uint16_t date = spectrum_net_runtime_fat_date();
        uint16_t time = spectrum_net_runtime_fat_time();
        uint8_t year = (uint8_t)(date >> 9);
        uint8_t minute = (uint8_t)((time >> 5) & 63u);
        base[0] = name[0];
        base[1] = name[1];
        base[2] = stamp_char(year < 40u ? 0u : year - 40u);
        base[3] = stamp_char((uint8_t)((date >> 5) & 15u));
        base[4] = stamp_char((uint8_t)date);
        base[5] = stamp_char((uint8_t)(time >> 11));
        base[6] = (char)('0' + minute / 10u);
        base[7] = (char)('0' + minute % 10u);
    } else {
        for (i = 0u; i < 8u; ++i) {
            char c = name[i];
            if (!((c >= '0' && c <= '9') || (c >= 'A' && c <= 'V'))) return 0u;
            base[i] = c;
        }
        if (name[8] != '\0') return 0u;
    }
    strcpy(base + 8u, ".STJ");
    return 1u;
}

static uint8_t read_payload(uint8_t handle, char *wire)
{
    stj_dss_request_t request;
    uint8_t header[NETCHESSZX_STJ_HEADER_SIZE];
    uint8_t chunk[BLOCK_SIZE];
    const char *snapshot_wire = (const char *)(header + 16u);
    uint16_t size, offset = 0u;
    uint16_t crc = NETCHESSZX_STJ_CRC_INIT;
    uint16_t reached = 0u;
    spectrum_board_snapshot_t snapshot;
    netchesszx_save_meta_t meta;

    staged_count = 0u;
    staged_base = 0u;
    staged_crc = NETCHESSZX_STJ_CRC_INIT;
    staged_complete = 0u;
    staged_visible = 0u;
    if (dss_call(&request, DSS_READ, handle, header, sizeof(header))) return SPRINTER_STJ_IO;
    if (request.result != sizeof(header) ||
        !sprinter_stj_header_read(header, &staged_count)) return SPRINTER_STJ_DATA;
    if (staged_count > SPRINTER_JOURNAL_CAPACITY) return SPRINTER_STJ_LIMIT;
    staged_complete = header[5];
    size = staged_count * 2u;
    while (offset < size) {
        uint16_t length = size - offset;
        if (length > BLOCK_SIZE) length = BLOCK_SIZE;
        spectrum_net_background_drain();
        if (dss_call(&request, DSS_READ, handle, chunk, length)) return SPRINTER_STJ_IO;
        if (request.result != length) return SPRINTER_STJ_DATA;
        crc = netchesszx_crc16_ccitt(crc, chunk, length);
        if (!sprinter_stj_records_scan(chunk, length / 2u, &reached,
                                        staged_complete)) return SPRINTER_STJ_DATA;
        sprinter_stj_stage_copy(1u, offset, chunk, length);
        offset += length;
    }
    if (header[10] != (uint8_t)crc || header[11] != (uint8_t)(crc >> 8)) return SPRINTER_STJ_DATA;
    staged_crc = crc;
    if (dss_call(&request, DSS_READ, handle, chunk, 1u)) return SPRINTER_STJ_IO;
    if (request.result != 0u || !spectrum_restore_decode(snapshot_wire, &snapshot, &meta) ||
        (staged_complete && reached != meta.ply)) {
        return SPRINTER_STJ_DATA;
    }
    if (staged_complete && !sprinter_stj_replay(staged_count, &snapshot,
                                               staged_window, &staged_visible, 0u)) {
        return SPRINTER_STJ_DATA;
    }
    staged_ply = meta.ply;
    if (wire != 0) memcpy(wire, snapshot_wire, NETCHESSZX_SAVE_WIRE_B64_SIZE);
    return SPRINTER_STJ_OK;
}

static uint8_t read_slot(const char *path, char *wire)
{
    stj_dss_request_t request;
    uint8_t error = dss_call(&request, DSS_OPEN, 1u, path, 0u);
    uint8_t handle, result;

    if (error == DSS_NOT_FOUND) return STJ_MISSING;
    if (error) return SPRINTER_STJ_IO;
    handle = request.argument;
    result = read_payload(handle, wire);
    if (dss_call(&request, DSS_CLOSE, handle, 0, 0u)) return SPRINTER_STJ_IO;
    return result;
}

/* Resolve imported saves sharing a numeric slot only if its first choice
 * fails validation. The directory scan finishes before opening a file. */
extern sprinter_dss_address_t esx_buf;
extern uint16_t esx_result;
extern void esx_opendir(const char *dir) __z88dk_fastcall;
extern void esx_readdir(void);
extern uint8_t esx_fclose(void);

static uint8_t previous_stem(char *stem)
{
    char entry[24], best[9];
    best[0] = '\0';
    esx_opendir(spectrum_platform_save_dir());
    for (;;) {
        char *name = entry + 1u;
        uint8_t i;

        esx_buf = (sprinter_dss_address_t)entry;
        esx_readdir();
        if (!esx_result) break;
        spectrum_net_background_drain();
        if (entry[0] & 0x10u) continue;
        if (name[0] != stem[0] || name[1] != stem[1]) continue;
        for (i = 2u; i < 8u; ++i) {
            char c = name[i];
            if (!((c >= '0' && c <= '9') || (c >= 'A' && c <= 'V'))) break;
        }
        if (i != 8u || name[8] != '.' ||
            (strcmp(name + 9u, "STJ") != 0 && strcmp(name + 9u, "SJB") != 0)) continue;
        name[8] = '\0';
        if (strcmp(name, stem) < 0 && strcmp(name, best) > 0) strcpy(best, name);
    }
    esx_fclose();
    if (!best[0]) return 0u;
    strcpy(stem, best);
    return 1u;
}

static uint8_t load_slot(char *primary, char *backup, char *wire)
{
    size_t length = strlen(primary);
    char stem[9];
    uint8_t result, backup_result;

    memcpy(stem, primary + length - 12u, 8u);
    stem[8] = '\0';
    for (;;) {
        result = read_slot(primary, wire);
        if (result != SPRINTER_STJ_DATA && result != STJ_MISSING) return result;
        backup_result = read_slot(backup, wire);
        if (backup_result == SPRINTER_STJ_OK || backup_result == SPRINTER_STJ_IO ||
            backup_result == SPRINTER_STJ_LIMIT) return backup_result;
        if (!previous_stem(stem)) {
            if (result == SPRINTER_STJ_DATA || backup_result == SPRINTER_STJ_DATA) return SPRINTER_STJ_DATA;
            return SPRINTER_STJ_IO;
        }
        memcpy(primary + length - 12u, stem, 8u);
        memcpy(backup + length - 12u, stem, 8u);
    }
}

static uint8_t remove_path(const char *path)
{
    uint8_t error = path_call(DSS_DELETE, path, 0);

    return (uint8_t)(error == 0u || error == DSS_NOT_FOUND);
}

static uint8_t rename_path(const char *old_path, const char *new_path)
{
    stj_dss_request_t request;
    char cwd[258];
    uint8_t result;

    if (dss_call(&request, DSS_CURRENT_DRIVE, 0u, 0, 0u)) return 0u;
    cwd[0] = (char)('A' + request.argument);
    cwd[1] = ':';
    if (dss_call(&request, DSS_CURRENT_DIR, 0u, cwd + 2u, 0u)) return 0u;
    result = path_call(DSS_CHDIR, spectrum_platform_save_dir(), 0);
    if (result == 0u) {
        result = path_call(DSS_RENAME, old_path + strlen(old_path) - 12u,
                           new_path + strlen(new_path) - 12u);
    }
    if (path_call(DSS_CHDIR, cwd, 0)) return 0u;
    return result == 0u;
}

static uint8_t write_slot(char *path, const char *wire, uint16_t *count,
                          uint16_t *body_crc)
{
    sprinter_journal_info_t info;
    stj_dss_request_t request;
    uint8_t header[NETCHESSZX_STJ_HEADER_SIZE];
    uint8_t chunk[BLOCK_SIZE];
    uint16_t offset, size;
    uint16_t crc = NETCHESSZX_STJ_CRC_INIT;
    uint8_t handle;
    uint8_t error;

    sprinter_journal_transfer(SPRINTER_JOURNAL_DESCRIBE, &info, 0u, 0u);
    size = info.count * 2u;
    for (offset = 0u; offset < size; offset += BLOCK_SIZE) {
        uint16_t length = size - offset;
        if (length > BLOCK_SIZE) length = BLOCK_SIZE;
        sprinter_journal_transfer(SPRINTER_JOURNAL_EXPORT, chunk, offset, length);
        sprinter_stj_stage_copy(1u, offset, chunk, length);
        crc = netchesszx_crc16_ccitt(crc, chunk, length);
    }
    sprinter_stj_header_write(header, info.count, crc, (uint8_t)!info.partial, wire);
    {
        char *suffix = path + strlen(path) - 1u;
        uint8_t attempt = 0u;

        do {
            error = dss_call(&request, DSS_CREATE_NEW, 0u, path, 0u);
            if (error != DSS_EXISTS) break;
            if (attempt == 10u) return SPRINTER_STJ_COLLISION;
            *suffix = (char)('0' + attempt++);
        } while (1);
    }
    if (error) return SPRINTER_STJ_IO;
    handle = request.argument;
    error = dss_call(&request, DSS_WRITE, handle, header, sizeof(header));
    for (offset = 0u; !error && offset < size; offset += BLOCK_SIZE) {
        uint16_t length = size - offset;
        if (length > BLOCK_SIZE) length = BLOCK_SIZE;
        sprinter_stj_stage_copy(0u, offset, chunk, length);
        spectrum_net_background_drain();
        error = dss_call(&request, DSS_WRITE, handle, chunk, length);
    }
    if (dss_call(&request, DSS_CLOSE, handle, 0, 0u) || error) {
        (void)remove_path(path);
        return SPRINTER_STJ_IO;
    }
    *count = info.count;
    *body_crc = crc;
    return SPRINTER_STJ_OK;
}

static uint8_t replace_slot(char *primary, char *backup, char *pending, const char *wire)
{
    uint8_t original = read_slot(primary, 0);
    uint8_t previous, result;
    char readback[60];
    uint16_t count, crc;

    if (original == SPRINTER_STJ_IO) return original;
    previous = read_slot(backup, 0);
    if (previous == SPRINTER_STJ_IO) return previous;
    if (original == SPRINTER_STJ_LIMIT || previous == SPRINTER_STJ_LIMIT) return SPRINTER_STJ_LIMIT;
    if (previous == SPRINTER_STJ_DATA) return SPRINTER_STJ_COLLISION;
    result = write_slot(pending, wire, &count, &crc);
    if (result) return result;
    result = read_slot(pending, readback);
    if (result || staged_count != count || staged_crc != crc ||
        memcmp(readback, wire, sizeof(readback)) != 0) {
        (void)remove_path(pending);
        return SPRINTER_STJ_IO;
    }
    if (original == SPRINTER_STJ_OK) {
        if (!remove_path(backup) || !rename_path(primary, backup) || read_slot(backup, 0)) {
            (void)remove_path(pending);
            return SPRINTER_STJ_IO;
        }
    } else if (original != STJ_MISSING && !remove_path(primary)) {
        (void)remove_path(pending);
        return SPRINTER_STJ_IO;
    }
    /* If rename reported an ambiguous result, recheck the published name. */
    (void)rename_path(pending, primary);
    if (read_slot(primary, readback) || staged_count != count || staged_crc != crc ||
        memcmp(readback, wire, sizeof(readback)) != 0) {
        (void)remove_path(pending);
        return SPRINTER_STJ_IO;
    }
    return SPRINTER_STJ_OK;
}

uint8_t sprinter_stj_recovery_history(const char *wire, uint16_t count,
                                      uint8_t complete, uint8_t mode)
{
    static spectrum_board_snapshot_t snapshot;
    static netchesszx_save_meta_t meta;
    static uint16_t window[14];
    static uint8_t visible;
    uint8_t begin = mode & SPRINTER_STJ_HISTORY_BEGIN;
    uint8_t status;
#ifndef NETCHESSZX_HOST_TEST
    extern uint8_t sprinter_stj_replay_step(uint16_t, const spectrum_board_snapshot_t *,
                                            uint16_t *, uint8_t *, uint16_t, uint8_t);
#endif

    if (begin) {
        visible = 0u;
        spectrum_board_snapshot_t decoded;
        netchesszx_save_meta_t decoded_meta;
        if (!spectrum_restore_decode(wire, &decoded, &decoded_meta)) return 0u;
        memcpy(&snapshot, &decoded, sizeof(snapshot));
        memcpy(&meta, &decoded_meta, sizeof(meta));
    }
    if (complete) {
#ifdef NETCHESSZX_HOST_TEST
        status = sprinter_stj_replay(count, &snapshot, window, &visible, SPRINTER_JOURNAL_BYTES);
#else
        status = sprinter_stj_replay_step(count, &snapshot, window, &visible,
                                          SPRINTER_JOURNAL_BYTES, begin);
#endif
        if (status != 1u) return status;
    }
    if (mode & SPRINTER_STJ_HISTORY_STAGE) {
        staged_base = SPRINTER_JOURNAL_BYTES;
        staged_count = count;
        staged_complete = complete;
        staged_ply = meta.ply;
        staged_visible = visible;
        memcpy(staged_window, window, visible * 2u);
        sprinter_stj_pending = 1u;
    }
    return 1u;
}

static void adopt_journal(void)
{
    uint8_t chunk[BLOCK_SIZE];
    uint16_t offset, size = staged_count * 2u;

    sprinter_journal_reset(staged_complete ? 0u : staged_ply, (uint8_t)!staged_complete);
    for (offset = 0u; offset < size; offset += BLOCK_SIZE) {
        uint16_t length = size - offset;
        if (length > BLOCK_SIZE) length = BLOCK_SIZE;
        sprinter_stj_stage_copy(0u, staged_base + offset, chunk, length);
        sprinter_journal_transfer(SPRINTER_JOURNAL_IMPORT, chunk, offset, length);
    }
    if (staged_complete) {
        uint16_t window[14];
        memcpy(window, staged_window, staged_visible * 2u);
        sprinter_log_import(window, staged_visible, staged_ply);
    } else {
        sprinter_log_restored(staged_ply);
    }
}

uint8_t sprinter_stj_io(uint8_t action, const char *name, char *wire)
{
    char primary[PATH_SIZE], backup[PATH_SIZE], pending[PATH_SIZE];
    uint16_t extension;

    if (action == SPRINTER_STJ_ADOPT) {
        adopt_journal();
        return SPRINTER_STJ_OK;
    }
    if (!build_path(primary, name)) return SPRINTER_STJ_NAME;
    extension = strlen(primary) - 3u;
    strcpy(backup, primary);
    strcpy(backup + extension, "SJB");
    if (action == SPRINTER_STJ_LOAD) return load_slot(primary, backup, wire);
    strcpy(pending, primary);
    strcpy(pending + extension, "SJN");
    if (action == SPRINTER_STJ_SAVE) return replace_slot(primary, backup, pending, wire);
    if (remove_path(backup) && remove_path(primary)) return SPRINTER_STJ_OK;
    return SPRINTER_STJ_IO;
}
