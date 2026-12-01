/* Sprinter-native move-list backend (S5-finish, plan D12, GUI_LOG(2) scope).
 *
 * ZX/Next feed the move-list panel through a ported overlay (GUI_LOG, id 2,
 * asm/overlay/gui_log/entry_gui_log.asm's word-wrap/ply-parsing Z80 helpers,
 * src/spectrum/overlay/gui_log_ovl.c/overlay.c). Those helpers are ZX-only
 * hand-written asm this port cannot link, and hot-seat has no network ply
 * text to parse in the first place -- every move is generated locally, by
 * src/sprinter/main.c's own board_select_or_move, strictly in order. This
 * file is the much smaller Sprinter-native replacement for exactly the one
 * entry point main.c actually needs (spectrum_gui_add_move), writing into
 * the SAME move_lines low-RAM layout (src/spectrum/ui/layout.h's
 * NETCHESSZX_MOVE_* constants) gui.h's own declared contract already
 * assumes, and painting through the same render_core.asm entry points
 * (spectrum_render_move_at/spectrum_render_moves) gui.c's own (unused, ZX-
 * side) callers would use. spectrum_gui_remove_last_move IS implemented
 * (S8 step 5, takeback) -- see its own comment below.
 *
 * spectrum_gui_add_chat/spectrum_gui_reset_chat (S9 chat pass): unlike the
 * move list, the chat panel's own storage and word-wrap live on the
 * INPUT_EDIT overlay itself (src/sprinter/chat_sprinter.c, SPECTRUM_OVL_
 * INPUT_EDIT=9u, WIN3 page 2) -- these two are thin dispatchers, the same
 * ctx-write-then-exec shape ZX's overlay.c uses for its own spectrum_gui_
 * add_chat, just targeting chat_sprinter.h's Sprinter-only ADD_CHAT/
 * RESET_CHAT entry ids instead of GUI_LOG's. spectrum_gui_reset_chat is
 * called directly from the WIN3 cold page (session_sprinter.c's net_drop)
 * -- resident C calling another resident C function needs no dispatch of
 * its own, only the eventual ovl_exec_cached call inside it crosses a
 * window.
 *
 * spectrum_gui_log_ply_get/_set (S6, port.md section 5/S6): save/load needs
 * the true half-move count for netchesszx_save_meta_t.ply, and gui_log_ply
 * already IS that count (incremented once per spectrum_gui_add_move call,
 * i.e. once per applied move) -- a second, main.c-local counter would just
 * be the same number kept twice, with the two free to drift. The setter
 * exists for load: it does not touch gui_log_row or repaint anything (the
 * caller resets the move log separately, src/sprinter/main.c's own local_
 * load_game), it only seeds the counter so the NEXT move played after a
 * load numbers itself correctly. */

#include "spectrum/ui/render.h"
#include "spectrum/ui/layout.h"
#include "spectrum/ui/gui.h"
#include "spectrum/lowram_map.h"
#include "spectrum/overlay/overlay.h"
#include "spectrum/overlay/overlay_context.h"
#include "sprinter/chat_sprinter.h"

#include <string.h>

#define move_lines ((char *)NETCHESSZX_LOWRAM_MOVE_LOG_ADDR)
#define MOVE_CLOCK_SIZE 6u      /* "HH:MM " */
#define MOVE_TEXT_MAX 7u        /* same field width ZX's own gui_log_ovl.c
                                    copies a move into (gui_log_copy_move) */

/* asm/sprinter/zcc/overlay_loader_sprinter.asm's dispatcher, resolved
 * within this same resident C image -- board.c already calls this exact
 * function for RULES/BOARD, no bridging needed between two files linked
 * into the same resident_c.bin. */
extern uint8_t spectrum_overlay_exec_cached(uint8_t ovl_id, uint8_t entry_id);

static uint16_t gui_log_ply;
static uint8_t gui_log_row;

static char *move_row_at(uint8_t row)
{
    return move_lines + (uint16_t)row * NETCHESSZX_MOVE_SLOT_SIZE;
}

/* No arguments. Clears the move log and repaints the (now empty) panel --
   the menu RESET action's own move-list step (src/sprinter/main.c). */
void spectrum_gui_reset_move_log(void)
{
    memset(move_lines, 0, (uint16_t)NETCHESSZX_MOVE_ROWS * NETCHESSZX_MOVE_SLOT_SIZE);
    gui_log_ply = 0u;
    gui_log_row = 0u;
    spectrum_render_moves(move_lines);
}

void sprinter_log_restored(uint16_t ply)
{
    const char *label = "       RESTORED";

    memcpy(move_lines, label, strlen(label) + 1u);
    gui_log_row = 1u;
    gui_log_ply = ply;
    spectrum_render_moves(move_lines);
}

void spectrum_gui_add_move(const char *ply, const char *move)
{
    const char *clock = (const char *)NETCHESSZX_LOWRAM_CLOCK_SAVE_ADDR;
    uint8_t is_black;
    char *row_base;
    char *out;
    uint8_t i;

    /* Sprinter hot-seat has no ply-string transport (no network in S5) --
       every ply is generated locally, strictly in order, so ZX's string-
       parsed ply (gui_log_parse_ply, asm/overlay/gui_log) is unneeded; a
       plain counter already knows white/black from its own parity. */
    (void)ply;
    ++gui_log_ply;
    is_black = (gui_log_ply & 1u) == 0u;

    /* A restored position may start with Black and an empty log. */
    if (!is_black || gui_log_row == 0u) {
        if (gui_log_row >= NETCHESSZX_MOVE_ROWS) {
            memmove(move_lines, move_lines + NETCHESSZX_MOVE_SLOT_SIZE,
                    (uint16_t)(NETCHESSZX_MOVE_ROWS - 1u) * NETCHESSZX_MOVE_SLOT_SIZE);
            memset(move_row_at((uint8_t)(NETCHESSZX_MOVE_ROWS - 1u)), 0,
                   NETCHESSZX_MOVE_SLOT_SIZE);
            --gui_log_row;
            spectrum_render_moves(move_lines);
        }
        ++gui_log_row;
    }
    row_base = move_row_at((uint8_t)(gui_log_row - 1u));
    out = row_base + (is_black ? NETCHESSZX_MOVE_BLACK_OFFSET : 0u);

    if (clock[0] == '\0') clock = "--:-- ";
    memcpy(out, clock, MOVE_CLOCK_SIZE);
    out += MOVE_CLOCK_SIZE;
    for (i = 0u; move[i] != '\0' && i < MOVE_TEXT_MAX; ++i) {
        out[i] = move[i];
    }
    out[i] = '\0';

    spectrum_render_move_at(row_base);
}

/* S8 step 5 (takeback): remove the move at half-move number `ply`, which
   is always the most recent one -- takeback only ever unwinds one.
   Not perfectly reversible across a scroll event: the panel is a
   fixed-size ring, and a takeback of the move that triggered add_move's
   memmove cannot bring back the row that scrolled out. Accepted as a
   display-only edge case -- the real game state (spectrum_board_undo_
   restore, board.c) is always restored by the caller regardless.

   `ply` DECIDES, and the counter is set from it absolutely -- both
   deliberately, both regressions:

   This used to ignore `ply` and read gui_log_ply's own parity instead,
   "matching add_move exactly in reverse". It did not, because the caller
   (main.c's apply_takeback_snapshot) had ALREADY rolled the counter back
   with spectrum_gui_log_ply_set before calling in -- so the parity read
   here was the one AFTER the move being removed, selecting the wrong
   half, and the closing `--gui_log_ply` then rolled the same ply back a
   SECOND time. Taking back a black ply 10 wiped the whole row (both the
   white move and the black one) and left the counter at 8.

   That is not a display bug. On this port gui_log_ply IS the half-move
   count -- session_sprinter.c numbers the next MOVE off
   spectrum_gui_log_ply_get() + 1 -- so the next move went out one ply
   short, and by docs/session-core-contract.md a peer that receives a ply
   it has already passed must re-ACK it WITHOUT applying it (the
   idempotent-retransmit rule, src/common/session/direct_session.c's
   `ply <= state->current_ply` branch: without it a lost ACK would
   deadlock the retry ladder). So the Sprinter applied a move on that ACK
   that the peer never made, and the two sides sat waiting for each
   other's turn forever (human tester, MAME + Qt host, 2026-08-20).

   ZX/Next's own implementation (gui_log_ovl.c's remove branch) already
   decides on the passed ply and assigns `last_ply_seen = ply - 1u`
   absolutely; this now does the same, so add/remove stay symmetric
   owners of the counter and no caller has to roll it back itself
   (architecture decision #0006 -- one contract, not a per-target one).
   The assignment happens BEFORE the display work and outside its
   guard: ZX can early-return without touching last_ply_seen because
   there app.c keeps the real game_ply separately, whereas here the one
   counter is both, and the game state must survive anything the
   fixed-size panel cannot draw. */
void spectrum_gui_remove_last_move(uint16_t ply)
{
    if (ply == 0u) {
        return;
    }
    gui_log_ply = (uint16_t)(ply - 1u);

    if (gui_log_row == 0u) {
        return;
    }
    if ((ply & 1u) == 0u) {
        /* a black half-move: its row stays, just clear that half */
        char *row_base = move_row_at((uint8_t)(gui_log_row - 1u));

        row_base[NETCHESSZX_MOVE_BLACK_OFFSET] = '\0';
        if (row_base[0] == '\0') --gui_log_row;
        spectrum_render_move_at(row_base);
    } else {
        /* a white half-move: the row it claimed goes away */
        --gui_log_row;
        memset(move_row_at(gui_log_row), 0, NETCHESSZX_MOVE_SLOT_SIZE);
        spectrum_render_moves(move_lines);
    }
}

uint16_t spectrum_gui_log_ply_get(void)
{
    return gui_log_ply;
}

void spectrum_gui_log_ply_set(uint16_t ply)
{
    gui_log_ply = ply;
}

/* S9 chat pass. who/text land in the shared overlay context and INPUT_EDIT
 * (SPECTRUM_OVL_INPUT_EDIT=9u)'s own ADD_CHAT entry (chat_sprinter.c) does
 * the actual word-wrap/storage/repaint -- see that file's own header for
 * why the chat log lives there rather than here alongside the move list.
 * `text` must point at WIN1-resident memory (a C stack local or a
 * resident static, never a WIN3-page pointer): the callee dereferences it
 * only after this dispatch has already mapped WIN3 to page 2. */
void spectrum_gui_add_chat(char who, const char *text)
{
    uint16_t text_addr = (uint16_t)text;

    spectrum_overlay_context[SPECTRUM_OVL_CTX_GUI_CHAT_WHO] = (uint8_t)who;
    spectrum_overlay_context[SPECTRUM_OVL_CTX_GUI_CHAT_TEXT_LO] =
        (uint8_t)text_addr;
    spectrum_overlay_context[SPECTRUM_OVL_CTX_GUI_CHAT_TEXT_HI] =
        (uint8_t)(text_addr >> 8);
    (void)spectrum_overlay_exec_cached(SPECTRUM_OVL_INPUT_EDIT,
                                       SPECTRUM_OVL_INPUT_EDIT_ADD_CHAT);
}

/* Clears the chat panel and repaints it empty -- the net_drop (link torn
 * down) counterpart of spectrum_gui_reset_move_log above, called directly
 * from the WIN3 cold page (session_sprinter.c), same as that function. */
void spectrum_gui_reset_chat(void)
{
    (void)spectrum_overlay_exec_cached(SPECTRUM_OVL_INPUT_EDIT,
                                       SPECTRUM_OVL_INPUT_EDIT_RESET_CHAT);
}
