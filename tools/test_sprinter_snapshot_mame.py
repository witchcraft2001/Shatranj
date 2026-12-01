#!/usr/bin/env python3
"""Prepare the Stage 1 test against the packaged Sprinter EXE."""
import ast
import base64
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
source = (root / "tools/test_sprinter_piece_mame.py").read_text()
lua = ast.literal_eval("'''" + source.split("    lua = '''", 1)[1].split("'''", 1)[0] + "'''")
lua = lua.replace("pieces40_review", "snapshot_review")
addresses = {
    "PLY": resident["_gui_log_ply"],
    "USED": resident["_spectrum_fileui_used_mask"],
    "BOARD": platform["LOWRAM_CHESS_BOARD_ADDR"],
    "COLD_PAGE": platform["cold_win3_page"],
    "TIMERS": cold["_elapsed_timers"],
    "VIEW": cold["_spectrum_gui_board_flipped"],
    "COUNT": setup["_sprinter_journal_count"],
    "BASE": setup["_sprinter_journal_base_ply"],
    "PARTIAL": setup["_sprinter_journal_partial"],
    "CANARY": platform["CANARY_ADDR"],
    "NOTICE": platform["LOWRAM_NOTICE_TEXT_ADDR"],
    "FRAME_WAIT": platform["frame_wait"],
    "PROBE": platform["OVL_SLOT_ADDR"],
    "NET_EVENT": resident["_sprinter_net_restore_event"],
    "SEND": resident["_spectrum_net_send_text"],
    "RESTORE_WIRE": resident["_saveload_b64_pending"],
    "RESTORE_STATE": resident["_restore_rx_mask"],
    "PROMPT": resident["_restore_prompt_pending"],
    "HOST_COLOR": resident["_netchesszx_host_color"],
    "ROLE": resident["_netchesszx_session_role"],
    "TRANSPORT": resident["_netchesszx_transport"],
}
lua += "\n" + "\n".join(f"local {name}={value}" for name, value in addresses.items()) + "\n"
event_source = (root / "src/spectrum/session/event.h").read_text().split("} netchesszx_session_event_t", 1)[0]
events = [line.strip().split(" ")[0].rstrip(",") for line in event_source.splitlines()
          if line.startswith("    NETCHESSZX_SESSION_EVENT_")]
for event in ("RQ", "RY", "RN", "RS", "RA"):
    lua += f"local {event}={events.index('NETCHESSZX_SESSION_EVENT_RESTORE_' + event)}\n"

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
local function board(row,col) return string.char(mem:read_u8(BOARD+row*8+col)) end
local function read_text(address, n)
 local text={}
 for i=0,n-1 do text[#text+1]=string.char(mem:read_u8(address+i)) end
 return table.concat(text)
end
local focus=0
local function activate(index)
 press("Tab")
 while focus~=index do press("P"); focus=(focus+1)%8 end
 press("Enter"); frames(100)
end

-- Dismiss the controller/confirm screen from a clean smoke disk.
press("Enter"); frames(25); press("Esc"); frames(100)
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
assert(mem:read_u16(USED)==0,"smoke disk must start with free slots")
press("Enter"); frames(150)
assert(mem:read_u16(USED)~=0,"FILE SAVE did not create a slot")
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
assert(journal(COUNT,true)==0 and journal(BASE,true)==1 and journal(PARTIAL)==1,
       "FILE LOAD did not begin a partial journal at the saved ply")
local restored_game,restored_turn=clock(0),clock(3)
assert(restored_game>=min_game and restored_game<=max_game+1,
       "restored GAME outside save time window: "..restored_game)
assert(restored_turn>=min_turn and restored_turn<=max_turn+1,
       "restored TURN outside save time window: "..restored_turn)
frames(51)
assert(clock(0)==restored_game+1 and clock(3)==restored_turn+1,
       "restored elapsed clocks did not resume")
screen:snapshot("02-loaded.png")

-- Flip inverts cursor motion. e4 to e7, then e7 to e5.
press("Down"); press("Down"); press("Down"); press("Space")
press("Up"); press("Up"); press("Space"); frames(85)
assert(board(3,4)=="p" and mem:read_u16(PLY)==2,"next move after LOAD failed")
assert(journal(COUNT,true)==1 and journal(0xe000,true)==12+28*64,
       "history after LOAD did not start with e7e5")
assert(mem:read_u16(CANARY)==canary,"stack canary changed")
print(string.format("SNAPSHOT ACCEPTANCE PASS: GAME=%d TURN=%d, ply 1 -> 2",restored_game,restored_turn))
-- Drive the packaged RESTORE handler at the session/transport boundary.
-- The transport stub records the first two bytes of each outgoing frame.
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
local send_stub=PROBE+0x140
put(send_stub,{0x21,2,0,0x39,0x5e,0x23,0x56,0xeb,0x11,txl,txh,0x01,2,0,
               0xed,0xb0,0x21,1,0,0xc9})
local send_lo,send_hi=word(send_stub)
put(SEND,{0xc3,send_lo,send_hi})
local function event(kind,payload)
 local code={0xf5,0xc5,0xd5,0xe5,0xdd,0xe5,0xfd,0xe5}
 local function emit(...)
  for _,v in ipairs({...}) do code[#code+1]=v end
 end
 for i=0,2 do
  local lo,hi=word(FRAME_WAIT+i)
  emit(0x3e,mem:read_u8(FRAME_WAIT+i),0x32,lo,hi)
 end
 local rxlo,rxhi=word(rx)
 local fnlo,fnhi=word(NET_EVENT)
 local waitlo,waithi=word(FRAME_WAIT)
 emit(0x21,kind,0,0xe5,0x21,rxlo,rxhi,0xe5,0xcd,fnlo,fnhi,0xe1,0xe1)
 emit(0x3e,0x5a,0x32,txl+2,txh)
 emit(0xfd,0xe1,0xdd,0xe1,0xe1,0xd1,0xc1,0xf1,0xc3,waitlo,waithi)
 write_text(rx,payload)
 write_text(tx,"--")
 put(PROBE,code)
 local plo,phi=word(PROBE)
 put(FRAME_WAIT,{0xc3,plo,phi})
 for _=1,180 do
  if mem:read_u8(tx+2)==0x5a then break end
  frames(1)
 end
 assert(mem:read_u8(tx+2)==0x5a,"RESTORE event did not return")
 return read_text(tx,2)
end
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
 event(RN,"RN")
 assert(mem:read_u8(PROMPT)==0,"RN left a prompt open")

 -- Model accepted consent, then deliver both chunks.
 mem:write_u8(RESTORE_STATE,4)
 mem:write_u8(VIEW,0)
 local c0="RS00 "..fixture:sub(1,30)
 local c1="RS01 "..fixture:sub(31)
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
