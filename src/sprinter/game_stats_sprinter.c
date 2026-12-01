#include <string.h>

#include "common/chess/game_stats.h"
#include "common/ui_messages.h"
#include "spectrum/board/board.h"
#include "spectrum/ui/gui.h"
#include "spectrum/config/session.h"
#include "spectrum/platform/text.h"
#include "sprinter/game_snapshot.h"
#include "sprinter/game_stats_sprinter.h"
#include "sprinter/recovery.h"
#include "sprinter/ui_sprinter.h"

extern uint8_t about_screen, side_to_move;
extern void frame_wait(void);
extern uint16_t spectrum_gui_log_ply_get(void);
extern void spectrum_render_fileui_frame(void);
extern void spectrum_render_ikkle_at(const char *spec) __z88dk_fastcall;

static game_stats_t stats;
static uint8_t result;
static uint8_t recovery_played;

enum {
    RESULT_SAVED, RESULT_DRAW, RESULT_WON, RESULT_LOST, RESULT_MATE,
    RESULT_STALEMATE, RESULT_MATE_WON, RESULT_MATE_LOST
};

/* Row 6 contains the shared panel header rule. */
enum {
    STATS_ROW_TITLE = 5u,
    STATS_ROW_RESULT = 7u,
    STATS_ROW_SIDES,
    STATS_ROW_MOVES,
    STATS_ROW_TOTAL,
    STATS_ROW_SHARE,
    STATS_ROW_AVERAGE,
    STATS_ROW_FASTEST,
    STATS_ROW_SLOWEST,
    STATS_ROW_CAPTURED,
    STATS_ROW_FIRST_PIECE,
    STATS_ROW_SUMMARY = 19u,
    STATS_ROW_FOOTER
};

static void finish(uint8_t outcome)
{
    char notice[29];
    uint8_t timers[6];

    if (game_over) return;
    result = outcome;
    if (outcome == RESULT_MATE && net_active) {
        result = netchesszx_local_color == side_to_move ? RESULT_MATE_LOST : RESULT_MATE_WON;
    }
    game_over = NETCHESSZX_SAVE_FLAG_ACTIVE | NETCHESSZX_SAVE_FLAG_GAME_OVER;
    sprinter_recovery_end();
    sprinter_timer_snapshot(timers);
    sprinter_timer_restore(timers, 0u);
    spectrum_gui_set_turn_label(SPECTRUM_GUI_TURN_CLEAR);
    strcpy(notice, outcome == RESULT_MATE ? "Checkmate - S: Stats" :
        outcome == RESULT_STALEMATE ? "Stalemate - S: Stats" :
        outcome == RESULT_DRAW ? "Draw agreed - S: Stats" :
        outcome == RESULT_WON ? "Opponent resigned - S: Stats" : "Resigned - S: Stats");
    spectrum_gui_notify_persistent(notice);
}

void sprinter_recovery_changed(void)
{
    uint8_t check;

    sprinter_recovery_ack_wait = 0u;
    if (game_over) {
        sprinter_recovery_end();
        return;
    }
    check = spectrum_board_check_state();
    if (check >= SPECTRUM_BOARD_CHECK_MATE) {
        sprinter_recovery_events = SPRINTER_RECOVERY_RETIRE;
        finish(check == SPECTRUM_BOARD_CHECK_MATE ? RESULT_MATE : RESULT_STALEMATE);
        return;
    }
    sprinter_recovery_seat = 0u;
    if (net_active) {
        sprinter_recovery_seat = SPRINTER_RECOVERY_NETWORK |
            (netchesszx_session_is_host() ? SPRINTER_RECOVERY_HOST : 0u) |
            (netchesszx_local_is_white() ? 0u : SPRINTER_RECOVERY_BLACK);
    }
    recovery_played = 1u;
    sprinter_recovery_events |= SPRINTER_RECOVERY_DIRTY;
}

void sprinter_recovery_retry(void)
{
    if (recovery_played) sprinter_recovery_events |= SPRINTER_RECOVERY_DIRTY;
}

void sprinter_recovery_detach(void)
{
    recovery_played = 0u;
    sprinter_recovery_ack_wait = 0u;
    sprinter_recovery_events &= SPRINTER_RECOVERY_RETIRE;
}

void sprinter_recovery_end(void)
{
    if (recovery_played) sprinter_recovery_events = SPRINTER_RECOVERY_RETIRE;
    sprinter_recovery_detach();
}

static void cell(uint8_t row, uint8_t column, uint8_t attr, const char *text)
{
    char spec[49];

    spec[0] = row;
    spec[1] = column;
    spec[2] = attr;
    strcpy(spec + 3, text);
    spectrum_render_ikkle_at(spec);
}

static void label(uint8_t row, const char *text)
{
    cell(row, 2u, 5u, text);
}

static uint8_t value_column(uint8_t side)
{
    return side ? 33u : 19u;
}

static void value(uint8_t row, uint8_t side, const char *text)
{
    cell(row, value_column(side), SPRINTER_UI_ATTR_STATS_VALUE, text);
}

static void captured_pieces(uint8_t side)
{
    uint8_t type;
    uint8_t row = STATS_ROW_FIRST_PIECE;
    uint8_t column = value_column(side);
    uint8_t limit = column + 10u;
    uint8_t icon[4];

    icon[2] = SPRINTER_UI_ATTR_STATS_PIECE;
    for (type = 5u; type != 0u; --type) {
        uint8_t count = game_stats_captured(&stats, side, type);

        icon[3] = (uint8_t)(5u - type + side * 5u);
        while (count != 0u && row < STATS_ROW_SUMMARY) {
            icon[0] = row;
            icon[1] = column;
            spectrum_render_ikkle_at((const char *)icon);
            --count;
            column += 2u;
            if (column == limit) {
                column -= 10u;
                ++row;
            }
        }
    }
}

static char *two_digits(char *out, uint8_t value)
{
    *out++ = (char)('0' + value / 10u);
    *out++ = (char)('0' + value % 10u);
    *out = 0;
    return out;
}

static char *duration(char *out, uint16_t seconds)
{
    out = two_digits(out, seconds / 3600u);
    *out++ = ':';
    out = two_digits(out, (seconds / 60u) % 60u);
    *out++ = ':';
    return two_digits(out, seconds % 60u);
}

static void extreme(uint8_t row, uint8_t side, uint16_t seconds, uint8_t move)
{
    char text[18];
    char *end;

    if (!move) {
        value(row, side, "-");
        return;
    }
    end = duration(text, seconds);
    *end++ = ' ';
    *end++ = '#';
    end = spectrum_append_u16(end, move);
    if (move == GAME_STATS_AT_SATURATED) *end++ = '+';
    *end = 0;
    value(row, side, text);
}

static void side_values(uint8_t side, uint16_t ply, uint8_t share)
{
    char text[22];
    char *end;
    uint16_t moves = game_stats_moves(&stats, ply, side);
    uint16_t total = game_stats_total(&stats, side);
    uint8_t capped = stats.bytes[GAME_STATS_FLAGS] & (GAME_STATS_TOTAL_LIMIT_WHITE << side);

    value(STATS_ROW_SIDES, side, side ? "BLACK" : "WHITE");
    spectrum_append_u16(text, moves);
    value(STATS_ROW_MOVES, side, text);
    end = duration(text, total);
    if (capped) { *end++ = '+'; *end = 0; }
    value(STATS_ROW_TOTAL, side, text);
    if (share == 255u) strcpy(text, "-");
    else {
        end = spectrum_append_u16(text, side ? 100u - share : share);
        *end++ = '%';
        *end = 0;
    }
    value(STATS_ROW_SHARE, side, text);
    if (moves && !capped) duration(text, total / moves);
    else strcpy(text, "-");
    value(STATS_ROW_AVERAGE, side, text);
    extreme(STATS_ROW_FASTEST, side, game_stats_fastest(&stats, side),
            game_stats_fastest_at(&stats, side));
    extreme(STATS_ROW_SLOWEST, side, game_stats_longest(&stats, side),
            game_stats_at(&stats, side));
    spectrum_append_u16(text, game_stats_material(&stats, side));
    value(STATS_ROW_CAPTURED, side, text);
    captured_pieces(side);
}

static void paint(void)
{
    char balance[24];
    char *end;
    uint16_t ply = spectrum_gui_log_ply_get();
    uint8_t share = game_stats_white_share(&stats);
    int16_t material = game_stats_balance(&stats);
    static const char *const results[] = {
        "Finished game",
        NETCHESSZX_UI_EVENT_DRAW_AGREED,
        NETCHESSZX_UI_EVENT_RESIGNATION_WON,
        NETCHESSZX_UI_EVENT_RESIGNATION_LOST,
        "Checkmate",
        NETCHESSZX_UI_EVENT_STALEMATE,
        NETCHESSZX_UI_EVENT_CHECKMATE_WON,
        NETCHESSZX_UI_EVENT_CHECKMATE_LOST
    };

    spectrum_render_fileui_frame();
    label(STATS_ROW_TITLE, "GAME STATS");
    cell(STATS_ROW_RESULT, 2u, SPRINTER_UI_ATTR_FOCUS, result == RESULT_MATE ?
        (side_to_move ? "Checkmate - White wins" : "Checkmate - Black wins") : results[result]);
    cell(STATS_ROW_SIDES, 2u, SPRINTER_UI_ATTR_SECTION, "COMPLETED TURNS");
    label(STATS_ROW_MOVES, "Moves");
    label(STATS_ROW_TOTAL, "Total time");
    label(STATS_ROW_SHARE, "Time share");
    label(STATS_ROW_AVERAGE, "Average time");
    label(STATS_ROW_FASTEST, "Fastest move");
    label(STATS_ROW_SLOWEST, "Slowest move");
    cell(STATS_ROW_CAPTURED, 2u, SPRINTER_UI_ATTR_SECTION, "CAPTURED");
    if (material) {
        strcpy(balance, material > 0 ? "White +" : "Black +");
        end = balance + strlen(balance);
        spectrum_append_u16(end, material > 0 ? material : -material);
        label(STATS_ROW_SUMMARY, balance);
    }
    if (stats.bytes[GAME_STATS_FLAGS] & GAME_STATS_PARTIAL)
        value(STATS_ROW_SUMMARY, 0u, "Partial sample");
    label(STATS_ROW_FOOTER, "Any key: back");
    side_values(0u, ply, share);
    side_values(1u, ply, share);
}

void sprinter_stats_event(uint8_t event, uint16_t ply,
                          const uint8_t *turn, char captured)
{
    switch (event) {
    case SPRINTER_STATS_MOVE:
        game_stats_record(&stats, ply,
            (uint32_t)turn[0] * 3600u + (uint16_t)turn[1] * 60u + turn[2],
            game_stats_capture_type(captured));
        break;
    case SPRINTER_STATS_UNDO:
        game_stats_takeback(&stats, ply, game_stats_capture_type(captured));
        break;
    case SPRINTER_STATS_NEW:
    case SPRINTER_STATS_RESTORE:
        game_stats_reset(&stats, ply, event == SPRINTER_STATS_RESTORE);
        result = RESULT_SAVED;
        break;
    case SPRINTER_STATS_DRAW: finish(RESULT_DRAW); break;
    case SPRINTER_STATS_WON: finish(RESULT_WON); break;
    case SPRINTER_STATS_LOST:
        /* The local resignation freezes play immediately, then waits for ACK. */
        game_over = 0u;
        finish(RESULT_LOST);
        break;
    case SPRINTER_STATS_SHOW:
        spectrum_gui_clear_cursor_coords();
        spectrum_gui_show_fileui();
        about_screen = 3u;
        paint();
        /* Each video buffer must hold the modal before frame flips resume. */
        frame_wait();
        paint();
        break;
    }
}
