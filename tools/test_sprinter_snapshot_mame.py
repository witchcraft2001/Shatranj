#!/usr/bin/env python3
"""Prepare the Stage 1 test against the packaged Sprinter EXE."""
import ast
import base64
import binascii
import struct
import subprocess
from pathlib import Path

from test_sprinter_piece_mame import symbols

root = Path(__file__).resolve().parent.parent
build = root / "build/sprinter"
output = build / "snapshot-mame"
for name in ("snap", "cfg", "nvram", "diff"):
    (output / name).mkdir(parents=True, exist_ok=True)

resident = symbols(build / "resident_c.map")
platform = symbols(build / "platform_primitives.sym")
cold = symbols(build / "cold_page_image.map")
setup = symbols(build / "setup_image.map")
recovery = symbols(build / "recovery_image.map")
source = (root / "tools/test_sprinter_piece_mame.py").read_text()
lua = ast.literal_eval("'''" + source.split("    lua = '''", 1)[1].split("'''", 1)[0] + "'''")
lua = lua.replace("pieces40_review", "snapshot_review")
addresses = {
    "PLY": resident["_gui_log_ply"],
    "USED": resident["_spectrum_fileui_used_mask"],
    "BOARD": platform["LOWRAM_CHESS_BOARD_ADDR"],
    "MOVES": platform["LOWRAM_MOVE_LOG_ADDR"],
    "COLD_PAGE": platform["cold_win3_page"],
    "NET_SETUP_PAGE": platform["ovl_win3_page2"],
    "TIMERS": cold["_elapsed_timers"],
    "VIEW": cold["_spectrum_gui_board_flipped"],
    "COUNT": setup["_sprinter_journal_count"],
    "STATS": recovery["_stats"],
    "BASE": setup["_sprinter_journal_base_ply"],
    "PARTIAL": setup["_sprinter_journal_partial"],
    "CANARY": platform["CANARY_ADDR"],
    "NOTICE": platform["LOWRAM_NOTICE_TEXT_ADDR"],
    "DSS_ERROR": platform["dfio_last_error"],
    "FRAME_WAIT": platform["frame_wait"],
    "PROBE": platform["OVL_SLOT_ADDR"],
    "NET_EVENT": resident["_sprinter_net_restore_event"],
    "GAME_EVENT": cold["_net_handle_event"],
    "NET_CONTROL_KEY": resident["_net_control_key"],
    "NET_PEER_KNOWN": platform["LOWRAM_DIRECT_HOST_ADDR"] + 2,
    "NET_ACTIVE": resident["_net_active"],
    "LOCAL_COLOR": resident["_netchesszx_local_color"],
    "NET_POLL": resident["_net_poll_once"],
    "NET_RETRY": resident["_net_retry_tick"],
    "RETRY_IMPL": cold["_net_retry_tick"],
    "DECISION_FRAME": resident["_sprinter_decision_frame"],
    "RETRY_TIMER": resident["_pending_retry_timer"],
    "RETRY_COUNT": resident["_control_retry_count"],
    "FRAME_TICKS": platform["frame_ticks"],
    "SEND_BUSY": resident["_net_send_busy"],
    "NET_STATUS": resident["_net_status_refresh"],
    "NET_SESSION_BEGIN": resident["_net_session_begin"],
    "TURN_LABEL_MODE": symbols(build / "stj_image.map")["_spectrum_render_turn_label@mode"],
    "MODAL": resident["_about_screen"],
    "STATS_RESULT": recovery["_result"],
    "GAME_OVER": resident["_game_over"],
    "PENDING_PLY": resident["_pending_local_ply"],
    "PENDING_MOVE": resident["_pending_local_move"],
    "TAKEBACK_PLY": cold["_takeback_pending_ply"],
    "CONTROL_STATE": cold["_control_pending"],
    "DRAW_PROMPT": resident["_sprinter_draw_prompt"],
    "STJ_IO": resident["_sprinter_stj_io"],
    "STJ_PENDING": resident["_sprinter_stj_pending"],
    "SEND": resident["_spectrum_net_send_text"],
    "RESTORE_WIRE": resident["_saveload_b64_pending"],
    "RESTORE_STATE": resident["_restore_rx_mask"],
    "PROMPT": resident["_restore_prompt_pending"],
    "HOST_COLOR": resident["_netchesszx_host_color"],
    "ROLE": resident["_netchesszx_session_role"],
    "TRANSPORT": resident["_netchesszx_transport"],
    "RECOVERY_WORK": resident["_sprinter_recovery_working"],
    "RECOVERY_EVENTS": resident["_sprinter_recovery_events"],
    "RESUME": resident["_sprinter_resume_state"],
}
lua += "\n" + "\n".join(f"local {name}={value}" for name, value in addresses.items()) + "\n"
event_source = (root / "src/sprinter/compat/spectrum/session/event.h").read_text().split("} netchesszx_session_event_t", 1)[0]
events = [line.strip().split(" ")[0].rstrip(",") for line in event_source.splitlines()
          if line.startswith("    NETCHESSZX_SESSION_EVENT_")]
for event in ("RQ", "RY", "RN", "RS", "RA"):
    lua += f"local {event}={events.index('NETCHESSZX_SESSION_EVENT_RESTORE_' + event)}\n"
for event in ("RESET", "CANCEL_RESET", "ACK_MOVE", "MOVE", "RESIGN",
              "CANCEL_TAKEBACK", "DRAW", "CANCEL_DRAW", "ACK_DRAW", "NACK_DRAW"):
    lua += f"local {event}={events.index('NETCHESSZX_SESSION_EVENT_' + event)}\n"

# Save v1 fixture for e2e4, flipped view and GAME/TURN 43/7 seconds.
pieces = ".PNBRQK?pnbrqk"
cells = ("rnbqkbnr" "pppppppp" "........" "........"
         "....P..." "........" "PPPP.PPP" "RNBQKBNR")
packed_board = [(pieces.index(cells[i]) << 4) | pieces.index(cells[i + 1])
                for i in range(0, 64, 2)]

def position_fixture(host_color, flags=1, timers=(0, 0, 43, 0, 0, 7)):
    wire = bytearray(packed_board + [0x7d | (host_color << 1), 44, 1, 0, flags,
                                    *timers, 1])
    crc = 0
    for byte in wire:
        crc ^= byte
        for _ in range(8):
            crc = ((crc << 1) ^ (7 if crc & 0x80 else 0)) & 0xff
    return base64.urlsafe_b64encode(wire + bytes([crc])).decode()

assert position_fixture(0).endswith("BwGx")
lua += f"local WHITE_SNAPSHOT='{position_fixture(0)}'\n"
lua += f"local BLACK_SNAPSHOT='{position_fixture(1)}'\n"
lua += f"local FINISHED_SNAPSHOT='{position_fixture(0, flags=3)}'\n"

def with_crc(wire):
    crc = 0
    for byte in wire:
        crc ^= byte
        for _ in range(8):
            crc = ((crc << 1) ^ (7 if crc & 0x80 else 0)) & 0xff
    return base64.urlsafe_b64encode(wire + bytes([crc]))


# Long complete journal with a cancelled move and an unambiguous final
# position. Seed the sole smoke medium before booting it.
start_cells = ("rnbqkbnr" "pppppppp" "........" "........"
               "........" "........" "PPPPPPPP" "RNBQKBNR")
packed_start = [(pieces.index(start_cells[i]) << 4) | pieces.index(start_cells[i + 1])
                for i in range(0, 64, 2)]
knights = [62 | (45 << 6), 6 | (21 << 6), 45 | (62 << 6), 21 | (6 << 6)]
records = knights[:1] + [0x8000] + knights * 5
body = struct.pack("<" + "H" * len(records), *records)
start_wire = with_crc(bytes(packed_start + [0x3c, 255, 20, 0, 1, 0, 1, 3, 0, 0, 4, 1]))
header = bytearray(b"STJ1" + struct.pack("<BBHHHHH", 1, 1, 76, len(records),
                                       binascii.crc_hqx(body, 0xffff), 0, 0) + start_wire)
struct.pack_into("<H", header, 14, binascii.crc_hqx(header, 0xffff))
for name, data in (("026C1800.STJ", header + body),
                   ("02ZZZZZZ.STJ", b"unrelated file with a valid FAT timestamp"),
                   ("036C1800.STJ", position_fixture(0, timers=(0,)*6).encode()),
                   ("046C1800.SJB", header + body)):
    fixture = output / name
    fixture.write_bytes(data)
    subprocess.run(["mcopy", "-o", "-i", str(build / "SHATRANJ-SMOKE.IMG"),
                    str(fixture), "::" + name], check=True)

lua += r'''
local io=cpu.spaces["io"]
local function bank_read(page,address,word)
 local previous=io:read_u8(0xe2)
 io:write_u8(0xe2,page)
 local value=word and mem:read_u16(address) or mem:read_u8(address)
 io:write_u8(0xe2,previous)
 return value
end
local function clock(offset)
 local page=mem:read_u8(COLD_PAGE)
 local function field(n) return bank_read(page,TIMERS+offset+n) end
 return field(0)*3600 + field(1)*60 + field(2)
end
local function journal(address,word)
 return bank_read(mem:read_u8(0x401c),address,word)
end
local function assert_partial_stats(ply)
 local page=mem:read_u8(0x4024)
 assert(bank_read(page,STATS+16,true)==ply and bank_read(page,STATS+18)==1,
        "statistics did not begin a partial sample at the restored ply")
 assert(bank_read(page,STATS,true)==0 and bank_read(page,STATS+8,true)==0,
        "restored statistics contain old timing samples")
end
local function board(row,col) return string.char(mem:read_u8(BOARD+row*8+col)) end
local function read_text(address, n)
 local text={}
 for i=0,n-1 do text[#text+1]=string.char(mem:read_u8(address+i)) end
 return table.concat(text)
end
local focus=0
local function wait_checkpoint()
 for _=1,1200 do
  if mem:read_u8(RECOVERY_WORK)==0 and mem:read_u8(RECOVERY_EVENTS)==0 then return end
  frames(1)
 end
 error("checkpoint never finished: "..read_text(NOTICE,24))
end
local function activate(index)
 -- These three-frame input pulses represent actions after the preceding
 -- chess operation and its asynchronous disk work have completed.
 wait_checkpoint()
 press("Tab")
 while focus~=index do press("P"); focus=(focus+1)%8 end
 press("Enter"); frames(100)
end

-- Dismiss the controller/confirm screen from a clean smoke disk.
press("Enter"); dismiss_startup_network_setup(NET_SETUP_PAGE,RESUME)
local canary=mem:read_u16(CANARY)
assert(mem:read_u16(PLY)==0,"initial ply")
press("Down"); press("Down"); press("Space")
press("Up"); press("Up"); press("Space"); frames(160)
assert(board(4,4)=="P" and board(6,4)==".", "e2e4 was not applied")
assert(mem:read_u16(PLY)==1 and journal(COUNT,true)==1,"e2e4 journal")
assert(journal(0xe000,true)==52+36*64,"e2e4 encoding")

activate(3)
assert(mem:read_u8(VIEW)==1, "FLIP did not take effect")
activate(0)
local min_game,min_turn=clock(0),clock(3)
assert(min_game>0 and min_turn>0,"save fixture needs nonzero clocks")
assert(mem:read_u16(USED)==14,"fixture slots 2–4 must be visible")
press("Enter")
for _=1,850 do
 if mem:read_u16(USED)==15 then break end
 frames(1)
end
assert(mem:read_u16(USED)==15,
       "FILE SAVE: "..read_text(NOTICE,24).." DSS="..mem:read_u8(DSS_ERROR))
local max_game,max_turn=clock(0),clock(3)
screen:snapshot("01-saved.png")

press("Esc"); frames(80)
activate(2)
assert(board(6,4)=="P" and mem:read_u16(PLY)==0,"RESET did not reset position")
assert(journal(COUNT,true)==0 and journal(PARTIAL)==0,"RESET did not clear journal")
activate(3)
assert(mem:read_u8(VIEW)==0,"second FLIP did not take effect")
activate(0)
press("Enter")
for _=1,450 do
 if read_text(NOTICE,6)=="Loaded" then break end
 frames(1)
end
frames(5)
assert(read_text(NOTICE,6)=="Loaded","FILE LOAD result: "..read_text(NOTICE,20))
screen:snapshot("02-load-result.png")
assert(board(4,4)=="P" and board(6,4)==".","FILE LOAD did not restore position")
assert(mem:read_u16(PLY)==1 and mem:read_u8(VIEW)==1,"FILE LOAD lost ply or orientation")
assert(journal(COUNT,true)==1 and journal(BASE,true)==0 and journal(PARTIAL)==0,
       "FILE LOAD did not restore a complete journal")
assert_partial_stats(1)
local restored_game,restored_turn=clock(0),clock(3)
assert(restored_game>=min_game and restored_game<=max_game+1,
       "restored GAME outside save time window: "..restored_game)
assert(restored_turn>=min_turn and restored_turn<=max_turn+1,
       "restored TURN outside save time window: "..restored_turn)
wait_checkpoint()
local running_game,running_turn=clock(0),clock(3)
frames(51)
assert(clock(0)==running_game+1 and clock(3)==running_turn+1,
       "restored elapsed clocks did not resume")
screen:snapshot("02-loaded.png")

-- Flip inverts cursor motion. e4 to e7, then e7 to e5.
press("Down"); press("Down"); press("Down"); press("Space")
press("Up"); press("Up"); press("Space"); frames(85)
assert(board(3,4)=="p" and mem:read_u16(PLY)==2,"next move after LOAD failed")
assert(journal(COUNT,true)==2 and journal(0xe002,true)==12+28*64,
       "e7e5 did not continue the journal")
assert(mem:read_u16(CANARY)==canary,"stack canary changed")
print(string.format("SNAPSHOT ACCEPTANCE PASS: GAME=%d TURN=%d, ply 1 -> 2",restored_game,restored_turn))
activate(0)
press("Right")
assert(read_text(NOTICE,9)=="Overwrite","overwrite prompt: "..read_text(NOTICE,20))
press("N"); frames(30)
press("Right"); press("Y")
for _=1,1700 do
 if read_text(NOTICE,5)=="Saved" then break end
 frames(1)
end
assert(read_text(NOTICE,5)=="Saved","overwrite failed: "..read_text(NOTICE,24))
frames(170)
press("Esc"); frames(80)
press("Esc"); press("Y"); frames(1600)
line("b:\\shatranj.exe"); frames(3500)
press("Enter"); dismiss_startup_network_setup(NET_SETUP_PAGE,RESUME)
focus=0
activate(0)
press("Enter")
for _=1,850 do
 if read_text(NOTICE,6)=="Loaded" then break end
 frames(1)
end
frames(10)
assert(mem:read_u16(PLY)==2 and journal(COUNT,true)==2 and board(3,4)=="p",
       "overwrite did not persist across DSS exit")
assert(read_text(MOVES,10)=="--:-- e2e4","replay did not retain first move")

activate(0)
press("Down"); press("Enter")
for _=1,850 do
 if read_text(NOTICE,6)=="Loaded" and mem:read_u16(PLY)==20 then break end
 frames(1)
end
assert(mem:read_u16(PLY)==20 and journal(COUNT,true)==22,"long fixture did not load")
assert(read_text(MOVES,10)=="--:-- f3g1","long replay discarded wrong rows")
activate(0)
local game_before_reject=clock(0)
press("Down"); press("Down"); press("Enter")
for _=1,850 do
 if read_text(NOTICE,17)=="Invalid save data" then break end
 frames(1)
end
assert(read_text(NOTICE,17)=="Invalid save data","old save was not rejected")
assert(mem:read_u16(PLY)==20 and journal(COUNT,true)==22 and journal(PARTIAL)==0
       and board(6,4)=="P" and clock(0)>=game_before_reject,
       "rejecting an old save changed the active game")
activate(0)
press("Down"); press("Down"); press("Down"); press("Enter")
for _=1,850 do
 if read_text(NOTICE,6)=="Loaded" and mem:read_u16(PLY)==20 then break end
 frames(1)
end
assert(mem:read_u16(PLY)==20 and journal(COUNT,true)==22,"backup-only slot failed to load")
activate(0)
press("Down"); press("Down"); press("Left")
assert(read_text(NOTICE,5)=="Erase","erase confirm")
press("N"); frames(20)
assert(mem:read_u16(USED)==15,"cancelled erase changed slot list")
press("Left"); press("Y")
for _=1,850 do
 if mem:read_u16(USED)==11 then break end
 frames(1)
end
assert(mem:read_u16(USED)==11,"confirmed erase did not clear the selected slot")
press("Esc"); frames(80)
mem:write_u16(PLY,2) -- the transport cases start from a different ply
print("FILE ACCEPTANCE PASS: overwrite, restart, long replay, STJ1-only loads and erase confirmation")

-- Drive the packaged RESTORE handler at the session/transport boundary.
-- The transport stub records a payload prefix, including full control replies.
local rx,tx=PROBE+0x180,PROBE+0x220
local function write_text(address,text)
 for i=1,#text do mem:write_u8(address+i-1,text:byte(i)) end
 mem:write_u8(address+#text,0)
end
local function put(address,bytes)
 for i,byte in ipairs(bytes) do mem:write_u8(address+i-1,byte) end
end
local function word(value) return value%256,value//256 end
local txl,txh=word(tx)
local donelo,donehi=word(tx+32)
local send_stub=PROBE+0x140
local send_ok={0x21,2,0,0x39,0x5e,0x23,0x56,0xeb,0x11,txl,txh,0x01,22,0,
               0xed,0xb0,0x21,1,0,0xc9}
put(send_stub,send_ok)
local send_lo,send_hi=word(send_stub)
put(SEND,{0xc3,send_lo,send_hi})
local function invoke(target,args,payload,bank,elapsed,wrap)
 local code={0xf5,0xc5,0xd5,0xe5,0xdd,0xe5,0xfd,0xe5}
 local function emit(...)
  for _,v in ipairs({...}) do code[#code+1]=v end
 end
 for i=0,2 do
  local lo,hi=word(FRAME_WAIT+i)
  emit(0x3e,mem:read_u8(FRAME_WAIT+i),0x32,lo,hi)
 end
 if bank then emit(0xdb,0xe2,0xf5,0x3e,bank,0xd3,0xe2) end
 local fl,fh=word(FRAME_TICKS)
 if wrap then emit(0x2a,fl,fh,0xe5,0x21,0x10,0,0x22,fl,fh) end
 local fnlo,fnhi=word(target)
 local waitlo,waithi=word(FRAME_WAIT)
 for _,arg in ipairs(args) do
  local lo,hi=word(arg)
  emit(0x21,lo,hi,0xe5)
 end
 if elapsed then
  -- Update the decision origin against the current clock in the target
  -- CPU, immediately before calling the retry tick.
  local dl,dh=word(DECISION_FRAME)
  local el,eh=word(elapsed)
  emit(0x2a,fl,fh,0x11,el,eh,0xb7,0xed,0x52,0x22,dl,dh)
 end
 emit(0xcd,fnlo,fnhi)
 for _=1,#args do emit(0xe1) end
 if wrap then emit(0xe1,0x22,fl,fh) end
 if bank then emit(0xf1,0xd3,0xe2) end
 emit(0x3e,0x5a,0x32,donelo,donehi)
 emit(0xfd,0xe1,0xdd,0xe1,0xe1,0xd1,0xc1,0xf1,0xc3,waitlo,waithi)
 write_text(rx,payload)
 write_text(tx,"--")
 mem:write_u8(tx+32,0)
 put(PROBE,code)
 local plo,phi=word(PROBE)
 put(FRAME_WAIT,{0xc3,plo,phi})
 for _=1,950 do
  if mem:read_u8(tx+32)==0x5a then break end
  frames(1)
 end
 assert(mem:read_u8(tx+32)==0x5a,"Session call did not return")
 return read_text(tx,2)
end
local function sent_text()
 return read_text(tx,22):match("^[^%z]*")
end
local function event(kind,payload)
 return invoke(NET_EVENT,{kind,rx},payload)
end
local function decision_tick(elapsed,wrap)
 return invoke(RETRY_IMPL,{},"",mem:read_u8(COLD_PAGE),elapsed,wrap)
end

-- Stage a real STJ payload before a host waits for RA. Refusal keeps the
-- active history and a later confirmed load adopts the staged records.
invoke(STJ_IO,{1,rx,RESTORE_WIRE},"026C1800")
mem:write_u8(STJ_PENDING,1)
mem:write_u8(RESTORE_STATE,2)
event(RN,"RN")
event(RA,"RA")
assert(mem:read_u16(PLY)==2 and mem:read_u8(STJ_PENDING)==0,"refusal adopted disk journal")
invoke(STJ_IO,{1,rx,RESTORE_WIRE},"026C1800")
mem:write_u8(STJ_PENDING,1)
mem:write_u8(RESTORE_STATE,2)
event(RA,"RA")
assert(mem:read_u16(PLY)==20 and journal(COUNT,true)==22 and journal(PARTIAL)==0,
       "host RA did not adopt the disk journal")
assert_partial_stats(20)
for transport=0,1 do
 local fixture=transport==0 and WHITE_SNAPSHOT or BLACK_SNAPSHOT
 mem:write_u8(TRANSPORT,transport)
 mem:write_u8(ROLE,0)
 assert(event(RQ,"RQ")=="RN" and mem:read_u8(PROMPT)==0,"host accepted guest RQ")
 mem:write_u8(ROLE,1)
 mem:write_u8(HOST_COLOR,transport)
 mem:write_u8(RESTORE_STATE,0)
 assert(event(RQ,"RQ")=="--" and mem:read_u8(PROMPT)==1,"RQ prompt")
 assert(event(RQ,"RQ")=="--","duplicate RQ granted consent")
 assert(decision_tick(2999,true)=="--" and mem:read_u8(PROMPT)==1,"RQ expired early across frame wrap")
 assert(decision_tick(3000,true)=="RN" and mem:read_u8(PROMPT)==0,"RQ did not expire across frame wrap")
 assert(event(RQ,"RQ")=="--" and mem:read_u8(PROMPT)==1,"next offer did not prompt")
 event(RN,"RN")
 assert(mem:read_u8(PROMPT)==0,"RN left a prompt open")

 -- Model accepted consent, then deliver both chunks.
 mem:write_u8(RESTORE_STATE,4)
 mem:write_u8(RETRY_TIMER,120)
 mem:write_u8(RETRY_COUNT,0)
 assert(decision_tick(3000)=="--" and mem:read_u8(RESTORE_STATE)==4,
        "a decision timeout interrupted an approved transfer")
 mem:write_u8(VIEW,0)
 local c0="RS00 "..fixture:sub(1,30)
 local c1="RS01 "..fixture:sub(31)
 -- Losing the RN handoff must not leave an expired or conflicting
 -- transfer open to late chunks. Retry RN once the transport is ready.
 for _,abort in ipairs({"timeout","conflict"}) do
  local before=mem:read_u16(PLY)
  mem:write_u8(RESTORE_STATE,4)
  mem:write_u8(RETRY_TIMER,0)
  mem:write_u8(RETRY_COUNT,5)
  event(RS,c0)
  local lo,hi=word(SEND_BUSY)
  put(send_stub,{0x3e,1,0x32,lo,hi,0x21,0,0,0xc9})
  if abort=="timeout" then decision_tick(0)
  else event(RS,c0:sub(1,5).."A"..c0:sub(7)) end
  put(send_stub,send_ok)
  mem:write_u8(SEND_BUSY,0)
  assert(mem:read_u8(PROMPT)==2 and mem:read_u8(RESTORE_STATE)==0,abort.." lost queued RN")
  assert(event(RS,c1)=="--" and mem:read_u16(PLY)==before,abort.." applied late chunk")
  assert(decision_tick(0)=="RN" and mem:read_u8(PROMPT)==0,abort.." failed to retry RN")
 end
 mem:write_u8(RESTORE_STATE,4)
 assert(event(RS,c0)=="--","first chunk applied restore")
 assert(read_text(RESTORE_WIRE,30)==fixture:sub(1,30),
        "first chunk did not stage: "..read_text(RESTORE_WIRE,30):gsub("%z","~"))
 local reply=event(RS,c1)
 assert(reply=="RA","valid restore did not ACK ("..transport..": "..reply..") "
        ..read_text(RESTORE_WIRE,60):gsub("%z","~").." / "..fixture
        .." host="..mem:read_u8(HOST_COLOR))
 assert(mem:read_u16(PLY)==1 and board(4,4)=="P" and board(3,4)==".",
        "receiver applied the wrong position")
 assert(mem:read_u8(VIEW)==0,"receiver's orientation changed")
 assert(journal(BASE,true)==1 and journal(PARTIAL)==1,"receiver journal base")
 assert_partial_stats(1)
 mem:write_u16(PLY,2)
 assert(event(RS,c0)=="RA" and mem:read_u16(PLY)==2,"exact duplicate reapplied")
 assert(event(RS,c0:sub(1,5).."A"..c0:sub(7))=="RN","conflict was not rejected")
 assert(event(RS,c1)=="RA" and mem:read_u16(PLY)==2,"conflict erased ACK cache")

 -- Model the sender awaiting RA. It must install the same saved position.
 mem:write_u8(ROLE,0)
 mem:write_u8(RESTORE_STATE,2)
 for i=1,#fixture do mem:write_u8(RESTORE_WIRE+i-1,fixture:byte(i)) end
 assert(event(RA,"RA")=="--" and mem:read_u16(PLY)==1,"sender did not apply on RA")
 assert(mem:read_u8(VIEW)==1,"sender did not restore saved orientation")
 assert_partial_stats(1)
 mem:write_u16(PLY,2)
 event(RA,"RA")
 assert(mem:read_u16(PLY)==2,"duplicate RA applied again")
end
-- Reject a snapshot from an inconsistent seat and preserve the live game.
mem:write_u8(TRANSPORT,0)
mem:write_u8(HOST_COLOR,0)
mem:write_u8(RESTORE_STATE,4)
event(RS,"RS00 "..BLACK_SNAPSHOT:sub(1,30))
assert(event(RS,"RS01 "..BLACK_SNAPSHOT:sub(31))=="RN" and mem:read_u16(PLY)==2,
       "wrong host color altered the live game")

-- A completed game round-trips elapsed numbers without advancing them.
mem:write_u8(RESTORE_STATE,2)
for i=1,#FINISHED_SNAPSHOT do mem:write_u8(RESTORE_WIRE+i-1,FINISHED_SNAPSHOT:byte(i)) end
event(RA,"RA")
frames(65)
assert(mem:read_u16(PLY)==1 and clock(0)==43 and clock(3)==7,"finished clocks did not stay stopped")
assert(mem:read_u16(CANARY)==canary,"stack canary changed during RESTORE")
print("RESTORE ACCEPTANCE PASS: Direct and MQTT roles, consent, chunks, duplicate and sender commit")

-- Old peers can send an unsolicited rematch after ending the game.
local cold_bank=mem:read_u8(COLD_PAGE)
local function restart_event(kind,message)
 return invoke(GAME_EVENT,{kind,rx,0},message,cold_bank)
end
mem:write_u8(TRANSPORT,1)
mem:write_u8(NET_PEER_KNOWN,1)
assert(restart_event(RESET,"RESET")=="--","legacy restart was ACKed without consent")
assert(mem:read_u16(PLY)==1 and mem:read_u8(GAME_OVER)==3,"legacy restart erased final position")
assert_partial_stats(1)
assert(restart_event(RESET,"RESET")=="--","duplicate restart bypassed consent")
restart_event(CANCEL_RESET,"CANCEL RESET")
assert(sent_text()=="NACK RESET","restart withdrawal reply")
assert(bank_read(cold_bank,CONTROL_STATE)==0 and mem:read_u16(PLY)==1,"restart cancellation")
assert(restart_event(RESET,"RESET")=="--","restart re-offer bypassed consent")
assert(decision_tick(2999)=="--" and bank_read(cold_bank,CONTROL_STATE)~=0,
       "restart prompt expired a frame early")
decision_tick(3000)
assert(sent_text()=="NACK RESET" and bank_read(cold_bank,CONTROL_STATE)==0 and
       mem:read_u8(GAME_OVER)==3 and mem:read_u16(PLY)==1,"restart expiry discarded result")
assert(restart_event(RESET,"RESET")=="--","retry restart after timeout")
invoke(NET_CONTROL_KEY,{string.byte("y")},"")
assert(mem:read_u16(PLY)==0 and mem:read_u8(GAME_OVER)==0,"consented restart did not start")
restart_event(CANCEL_RESET,"CANCEL RESET")
assert(sent_text()=="ACK RESET","accepted RESET was not replayed on crossed cancel")
print("FINISHED SESSION PASS: replayed RESET, cancel, expiry and explicit consent")
-- Seed TURN for this synthetic session so ACK accounting has a known sample.
local old_page=io:read_u8(0xe2)
io:write_u8(0xe2,cold_bank)
mem:write_u8(TIMERS+5,17)
io:write_u8(0xe2,old_page)
mem:write_u16(PENDING_PLY,1)
write_text(PENDING_MOVE,"e2e4")
restart_event(ACK_MOVE,"ACK 1")
local stats_page=mem:read_u8(0x4024)
local completed=bank_read(stats_page,STATS,true)
assert(mem:read_u16(PLY)==1 and board(4,4)=="P" and completed>=17,
       string.format("local ACK statistics: ply=%d board=%s time=%d pending=%d peer=%d notice=%s",
           mem:read_u16(PLY),board(4,4),completed,mem:read_u16(PENDING_PLY),
           mem:read_u8(NET_PEER_KNOWN),read_text(NOTICE,26)))
restart_event(ACK_MOVE,"ACK 1")
assert(mem:read_u16(PLY)==1 and bank_read(stats_page,STATS,true)==completed,"duplicate ACK counted")
mem:write_u8(NET_POLL,0xc9)
mem:write_u8(NET_RETRY,0xc9)
mem:write_u8(NET_ACTIVE,1)
local bl,bh=word(SEND_BUSY)
put(send_stub,{0x3e,1,0x32,bl,bh,0x21,0,0,0xc9})
invoke(NET_CONTROL_KEY,{string.byte("t")},"")
assert(mem:read_u8(RETRY_COUNT)==255 and bank_read(cold_bank,TAKEBACK_PLY,true)==1,
       "busy first handoff lost the request or armed its deadline")
mem:write_u8(RETRY_TIMER,0)
mem:write_u8(SEND_BUSY,0)
put(send_stub,send_ok)
decision_tick(4000)
assert(sent_text()=="TAKEBACK 1" and mem:read_u8(RETRY_COUNT)==0,
       "first successful handoff did not arm a new decision")
assert(decision_tick(2999)=="--" and bank_read(cold_bank,TAKEBACK_PLY,true)==1,
       "takeback expired early")
decision_tick(3000)
assert(sent_text()=="CANCEL TAKEBACK 1" and
       bank_read(cold_bank,TAKEBACK_PLY,true)==0 and mem:read_u16(PLY)==1,
       "takeback not released after cancellation send")
restart_event(ACK_MOVE,"ACK 1")
restart_event(ACK_MOVE,"ACK 1")
assert(mem:read_u16(PLY)==0 and board(6,4)=="P" and bank_read(stats_page,STATS,true)==0,
       "crossed takeback ACK did not roll back exactly once")

assert(restart_event(DRAW,"DRAW")=="--","early draw reply")
local function draw_notice()
 return read_text(NOTICE,28):match("^[^%z]*")
end
frames(300)
assert(draw_notice()=="Draw offer? Yes [No] (Y/N)","draw prompt disappeared before the decision deadline")
press("Left")
assert(draw_notice()=="Draw offer? [Yes] No (Y/N)","Left did not select Yes")
assert(restart_event(DRAW,"DRAW")=="--" and mem:read_u8(DRAW_PROMPT)==2,
       "duplicate offer reset the selected answer")
screen:snapshot("shatranj-sprinter-draw-confirmation.png")
restart_event(CANCEL_DRAW,"CANCEL DRAW")
assert(sent_text()=="NACK DRAW" and mem:read_u8(DRAW_PROMPT)==0,"received draw cancellation was not confirmed")
assert(restart_event(DRAW,"DRAW")=="--" and bank_read(cold_bank,CONTROL_STATE)~=0,
       "a fresh draw offer was rejected after an explicit withdrawal")
assert(mem:read_u8(DRAW_PROMPT)==1,"new draw offer reused old focus")
decision_tick(3000)
assert(sent_text()=="NACK DRAW" and mem:read_u8(DRAW_PROMPT)==0,"expired draw prompt not rejected")
frames(300)
assert(draw_notice()=="Draw offer expired","draw expiry notice disappeared")
restart_event(DRAW,"DRAW")
assert(sent_text()=="NACK DRAW","duplicate draw reopened an expired prompt")
restart_event(CANCEL_TAKEBACK,"CANCEL TAKEBACK 1")
assert(sent_text()=="NACK 1","unmatched takeback cancellation reply")
assert(mem:read_u16(CANARY)==canary,"session decisions changed stack canary")
print("DECISION ACCEPTANCE PASS: deadlines, retry handoff, reply replay and crossed takeback ACK")

-- Play both sides through the session handler with a controlled peer.
mem:write_u8(LOCAL_COLOR,0)
invoke(NET_STATUS,{},"")
local function set_turn(ply)
 local page=io:read_u8(0xe2)
 io:write_u8(0xe2,cold_bank)
 mem:write_u8(TIMERS+5,25-3*ply)
 io:write_u8(0xe2,page)
end
local function local_move(ply,coords)
 set_turn(ply)
 mem:write_u16(PENDING_PLY,ply)
 write_text(PENDING_MOVE,coords)
 restart_event(ACK_MOVE,"ACK "..ply)
 assert(mem:read_u16(PLY)==ply,"local move in statistics example")
end
local function remote_move(ply,coords)
 set_turn(ply)
 assert(restart_event(MOVE,"MOVE "..ply.." "..coords)=="AC","remote ACK in statistics example")
 assert(mem:read_u16(PLY)==ply,"remote move in statistics example")
end
local_move(1,"e2e4")
remote_move(2,"d7d5")
local_move(3,"e4d5")
remote_move(4,"d8d5")
local_move(5,"b1c3")
remote_move(6,"d5d2")
local_move(7,"c1d2")
assert(bank_read(stats_page,STATS+28)==0x21 and bank_read(stats_page,STATS+32)==1,
       "statistics example needs a queen and pawns")
assert(restart_event(RESIGN,"RESIGN")=="AC" and mem:read_u8(GAME_OVER)==3,
       "resignation did not finish the example game")
assert(bank_read(stats_page,STATS_RESULT)==2,"remote resignation must be a local win")
press("S"); frames(130)
assert(mem:read_u8(MODAL)==3,"S after remote resignation")
screen:snapshot("shatranj-sprinter-stats-network.png")
press("Esc"); frames(130)
assert(mem:read_u8(MODAL)==0 and mem:read_u16(PLY)==7 and board(6,3)=="B",
       "closing network statistics did not recover the final board")
print("CAPTURE DISPLAY PASS: queen and pawns, local win and final board")

restart_event(RESET,"RESET")
press("Y"); frames(40)
assert(mem:read_u8(PLY)==0 and mem:read_u8(GAME_OVER)==0,"could not start draw reply fixture")
restart_event(DRAW,"DRAW")
press("Enter")
assert(sent_text()=="NACK DRAW" and mem:read_u8(DRAW_PROMPT)==0 and mem:read_u8(GAME_OVER)==0,
       "Enter on No did not decline the offer")
local_move(1,"e2e4")
restart_event(DRAW,"DRAW")
press("Left"); press("Space")
assert(sent_text()=="ACK DRAW" and mem:read_u8(DRAW_PROMPT)==0 and mem:read_u8(GAME_OVER)==3,
       "Space on Yes did not agree to the draw")
print("DRAW CONFIRMATION PASS: persistent prompt, focus and both replies")

-- The actual renderer must receive opposite labels for the two peers.
-- Board reset leaves the neighbouring castle-rights byte nonzero.
local function turn_label(expected,context)
 local actual=bank_read(mem:read_u8(0x4023),TURN_LABEL_MODE)
 assert(actual==expected, context..": expected mode "..expected..", got "..actual)
end
mem:write_u8(TRANSPORT,0)
mem:write_u8(HOST_COLOR,0)
for seat=0,1 do
 mem:write_u8(ROLE,seat)
 mem:write_u8(LOCAL_COLOR,seat)
 invoke(NET_SESSION_BEGIN,{},"")
 turn_label(seat==0 and 5 or 6,"Direct start, seat "..seat)
 frames(8)
 screen:snapshot(string.format("direct-seat-%d-start.png",seat))
 if seat==0 then local_move(1,"e2e4")
 else remote_move(1,"e2e4") end
 turn_label(seat==0 and 6 or 5,"Direct after e2e4, seat "..seat)
 frames(8)
 screen:snapshot(string.format("direct-seat-%d-after-e2e4.png",seat))
 if seat==0 then remote_move(2,"e7e5")
 else local_move(2,"e7e5") end
 turn_label(seat==0 and 5 or 6,"Direct after e7e5, seat "..seat)
 if seat==0 then
  for i=1,#WHITE_SNAPSHOT do mem:write_u8(RESTORE_WIRE+i-1,WHITE_SNAPSHOT:byte(i)) end
  mem:write_u8(RESTORE_STATE,2)
  event(RA,"RA")
 else
  mem:write_u8(RESTORE_STATE,4)
  event(RS,"RS00 "..WHITE_SNAPSHOT:sub(1,30))
  assert(event(RS,"RS01 "..WHITE_SNAPSHOT:sub(31))=="RA","Direct restore was not confirmed")
 end
 assert(mem:read_u16(PLY)==1,"Direct restore did not return to the saved ply")
 turn_label(seat==0 and 6 or 5,"Direct after restoring e2e4, seat "..seat)
end
print("DIRECT TURN LABEL PASS: both seats at start, after both moves and after restore")
machine:exit()
end)
emu.register_frame_done(function()
 if coroutine.status(co)=="suspended" then
  local ok,err=coroutine.resume(co)
  if not ok then print("SNAPSHOT ACCEPTANCE FAIL: "..tostring(err)); machine:exit() end
 end
end)
'''
(output / "review.lua").write_text(lua)
