#!/usr/bin/env python3
"""Prepare the crash and retirement acceptance test for the canonical IMG."""
import ast
from pathlib import Path
import subprocess

from test_sprinter_piece_mame import symbols

root = Path(__file__).resolve().parent.parent
build = root / "build/sprinter"
output = build / "recovery-mame"
for name in ("snap", "cfg", "nvram", "diff"):
    (output / name).mkdir(parents=True, exist_ok=True)

resident = symbols(build / "resident_c.map")
platform = symbols(build / "platform_primitives.sym")
bank = symbols(build / "recovery_image.map")
cold = symbols(build / "cold_page_image.map")
setup = symbols(build / "setup_image.map")
subprocess.run(["mcopy", "-i", build / "SHATRANJ-SMOKE.IMG", "-", "::SHATRANJ.CFG"],
               input=b"version=1\ncontroller=keyboard\nisa_slot=1\nisa_port=1\nname=WWWWWWWWWW\n",
               check=True)
source = (root / "tools/test_sprinter_piece_mame.py").read_text()
lua = ast.literal_eval("'''" + source.split("    lua = '''", 1)[1].split("'''", 1)[0] + "'''")
lua = lua.replace("pieces40_review", "recovery_review")
addresses = {
    "PLY": resident["_gui_log_ply"],
    "BOARD": platform["LOWRAM_CHESS_BOARD_ADDR"],
    "CANARY": platform["CANARY_ADDR"],
    "NOTICE": platform["LOWRAM_NOTICE_TEXT_ADDR"],
    "DSS_ERROR": platform["dfio_last_error"],
    "WAIT": platform["frame_wait"],
    "PROBE": platform["OVL_SLOT_ADDR"],
    "RECOVERY": resident["_sprinter_recovery_io"],
    "WORKING": resident["_sprinter_recovery_working"],
    "RESUME": resident["_sprinter_resume_state"],
    "READY": resident["_netchesszx_session_peer_ready_state"],
    "START_PENDING": platform["LOWRAM_DIRECT_HOST_ADDR"] + 10,
    "RESTORE_PROMPT": resident["_restore_prompt_pending"],
    "JOURNAL_COUNT": symbols(build / "setup_image.map")["_sprinter_journal_count"],
    "JOURNAL_PARTIAL": symbols(build / "setup_image.map")["_sprinter_journal_partial"],
    "EVENTS": resident["_sprinter_recovery_events"],
    "PENDING": resident["_sprinter_stj_pending"],
    "PHASE": bank["_phase"],
    "NET_EVENT": cold["_net_handle_event"],
    "COLD_PAGE": platform["cold_win3_page"],
    "NET_SETUP_PAGE": platform["ovl_win3_page2"],
    "NET_ACTIVE": resident["_net_active"],
    "NET_POLL": resident["_net_poll_once"],
    "NET_RETRY": resident["_net_retry_tick"],
    "NET_CONTROL": resident["_net_control_key"],
    "NET_DROP": resident["_net_drop"],
    "PEER_KNOWN": platform["LOWRAM_DIRECT_HOST_ADDR"] + 2,
    "SEND": resident["_spectrum_net_send_text"],
    "SEND_BUSY": resident["_net_send_busy"],
    "ACK_WAIT": resident["_sprinter_recovery_ack_wait"],
    "TRANSPORT": resident["_netchesszx_transport"],
    "ROLE": resident["_netchesszx_session_role"],
    "LOCAL_COLOR": resident["_netchesszx_local_color"],
    "HOST_COLOR": resident["_netchesszx_host_color"],
    "IDENTITY_TICK": resident["_sprinter_identity_tick"],
    "PEER_NAME": setup["_peer_name"],
    "PEER_PLATFORM": setup["_peer_platform"],
    "LOCAL_NAME_LINE": setup["_name_line"],
    "MQTT_FLAGS": resident["_net_mqtt_flags"],
    "ROOM_STATUS": platform["LOWRAM_STATUS_ADDR"],
}
event_source = (root / "src/sprinter/compat/spectrum/session/event.h").read_text().split("} netchesszx_session_event_t", 1)[0]
events = [line.strip().split(" ")[0].rstrip(",") for line in event_source.splitlines()
          if line.startswith("    NETCHESSZX_SESSION_EVENT_")]
addresses["MOVE"] = events.index("NETCHESSZX_SESSION_EVENT_MOVE")
addresses["TAKEBACK"] = events.index("NETCHESSZX_SESSION_EVENT_TAKEBACK")
addresses["RESET"] = events.index("NETCHESSZX_SESSION_EVENT_RESET")
for name in ("RQ", "RY", "RS", "RA"):
    addresses[name] = events.index("NETCHESSZX_SESSION_EVENT_RESTORE_" + name)
lua += "\n" + "\n".join(f"local {name}={value}" for name, value in addresses.items()) + "\n"
lua += r'''
local io=cpu.spaces["io"]
local function bank_byte(page,address)
 local previous=io:read_u8(0xe2)
 io:write_u8(0xe2,page)
 local value=mem:read_u8(address)
 io:write_u8(0xe2,previous)
 return value
end
local function bytes(address,n)
 local value={}
 for i=0,n-1 do value[#value+1]=string.char(mem:read_u8(address+i)) end
 return table.concat(value)
end
local function board(row,col) return string.char(mem:read_u8(BOARD+row*8+col)) end
local function journal_count()
 local page=mem:read_u8(0x401c)
 return bank_byte(page,JOURNAL_COUNT)+256*bank_byte(page,JOURNAL_COUNT+1)
end
local function identity_name(address)
 local page=mem:read_u8(0x401c)
 local name=""
 for offset=0,16 do
  local value=bank_byte(page,address+offset)
  if value==0 then return name end
  name=name..string.char(value)
 end
 error("unterminated player name")
end
local function idle()
 return mem:read_u8(WORKING)==0 and mem:read_u8(EVENTS)==0
end
local function until_true(limit,predicate,description)
 for _=1,limit do
  if predicate() then return end
  frames(1)
 end
 error(description.." notice="..bytes(NOTICE,26).." DSS="..mem:read_u8(DSS_ERROR)
       .." phase="..bank_byte(mem:read_u8(0x4024),PHASE))
end
local function wait_checkpoint()
 until_true(1000,idle,"checkpoint did not finish")
end
local function relaunch()
 machine:soft_reset(); frames(2200)
 line("b:\\shatranj.exe"); frames(3500)
 assert(mem:read_u16(PLY)==0 and board(6,4)=="P","boot changed the starting game")
end
local function local_resume_offer()
 press("Enter")
 until_true(1500,function()
  assert(not network_setup_open(NET_SETUP_PAGE),"Network Setup opened before the local offer")
  return bytes(NOTICE,21)=="Resume last game? Y/N"
 end,"local resume offer")
 frames(2)
 screen:snapshot("01-startup-resume.png")
end
local function play_e2e4()
 press("Down"); press("Down"); press("Space")
 press("Up"); press("Up"); press("Space")
 until_true(180,function() return board(4,4)=="P" and mem:read_u16(PLY)==1 end,"e2e4 did not land")
end

-- Call the resident bank thunk with the same stack ABI as the application.
-- The output lives in the always-mapped WIN2 overlay slot during this probe.
local function word(value) return value%256,value//256 end
local payload,done,result=PROBE+0x200,PROBE+0x280,PROBE+0x281
local function invoke(target,args,bank_page)
 local code={0xf5,0xc5,0xd5,0xe5,0xdd,0xe5,0xfd,0xe5}
 local function emit(...)
  for _,v in ipairs({...}) do code[#code+1]=v end
 end
 for i=0,2 do
  local lo,hi=word(WAIT+i)
  emit(0x3e,mem:read_u8(WAIT+i),0x32,lo,hi)
 end
 if bank_page then emit(0xdb,0xe2,0xf5,0x3e,bank_page,0xd3,0xe2) end
 for _,arg in ipairs(args) do
  local lo,hi=word(arg)
  emit(0x21,lo,hi,0xe5)
 end
 local lo,hi=word(target)
 emit(0xcd,lo,hi)
 for _=1,#args do emit(0xc1) end
 if bank_page then emit(0xf1,0xd3,0xe2) end
 emit(0x7d)
 lo,hi=word(result)
 emit(0x32,lo,hi)
 lo,hi=word(done)
 emit(0x3e,0x5a,0x32,lo,hi)
 lo,hi=word(WAIT)
 emit(0xfd,0xe1,0xdd,0xe1,0xe1,0xd1,0xc1,0xf1,0xc3,lo,hi)
 for i,v in ipairs(code) do mem:write_u8(PROBE+i-1,v) end
 mem:write_u8(done,0)
 mem:write_u8(WAIT,0xc3); mem:write_u16(WAIT+1,PROBE)
 until_true(1000,function() return mem:read_u8(done)==0x5a end,"recovery probe did not return")
end
local function probe(action)
 invoke(RECOVERY,{action,payload})
 return mem:read_u8(result),mem:read_u16(payload+4),bytes(payload+7,60)
end

press("Enter")
dismiss_startup_network_setup(NET_SETUP_PAGE)
local canary=mem:read_u16(CANARY)
until_true(1000,function() return mem:read_u8(RESUME)==0 end,"fresh startup recovery scan")
assert(probe(1)==1,"clean disk unexpectedly has a recovery file")
frames(100)
play_e2e4()
local start=machine.time:as_double()
-- A visible ply can precede the post-move rules check and checkpoint handoff.
until_true(180,function() return not idle() end,"first checkpoint was never scheduled")
wait_checkpoint()
local elapsed=machine.time:as_double()-start
local result,count,wire=probe(1)
assert(result==0 and count==1,"first checkpoint was not readable")
print(string.format("RECOVERY first verified checkpoint after commit %.3f s",elapsed))

-- Interrupt the next publication after its journal is written, while the
-- preceding verified checkpoint is still independently readable.
press("Up"); press("Up"); press("Up"); press("Space")
press("Down"); press("Down"); press("Space")
until_true(180,function() return board(3,4)=="p" and mem:read_u16(PLY)==2 end,"e7e5 did not land")
until_true(1000,function()
 return bank_byte(mem:read_u8(0x4024),PHASE)==10 -- VERIFY_OPEN
end,"second checkpoint did not reach journal verification")
relaunch()
local_resume_offer()
local after,records,snapshot=probe(1)
assert(after==0 and records==1 and snapshot==wire,"restart did not find the verified checkpoint")
assert(mem:read_u16(PLY)==0 and board(6,4)=="P","initial offer changed the live game")
press("N")
dismiss_startup_network_setup(NET_SETUP_PAGE)
assert(mem:read_u16(PLY)==0 and board(6,4)=="P","decline did not leave a fresh board")
assert(probe(1)==0,"decline erased the checkpoint")
relaunch()
local_resume_offer()
press("Y")
until_true(1500,function()
 assert(not network_setup_open(NET_SETUP_PAGE),"acceptance opened Network Setup instead of resuming")
 return mem:read_u16(PLY)==1 and mem:read_u8(RESUME)==0
end,"local resume")
assert(board(4,4)=="P" and journal_count()==1,"local resume did not adopt the complete position")
assert(mem:read_u16(CANARY)==canary,"recovery overwrote the stack canary")
wait_checkpoint()
press("Up"); press("Up"); press("Up"); press("Space")
press("Down"); press("Down"); press("Space")
until_true(180,function() return mem:read_u16(PLY)==2 end,"first local move after resume")
assert(board(3,4)=="p" and journal_count()==2,"local resume did not continue the saved history")
wait_checkpoint()
print("LOCAL RESUME ACCEPTANCE PASS: offer before Network Setup, decline opens Setup, accept resumes directly")
-- An explicit reset retires the resumed instance.
menu(2); wait_checkpoint()
assert(mem:read_u16(PLY)==0 and probe(1)==3,"explicit RESET did not retire the checkpoint")
assert(mem:read_u16(CANARY)==canary,"retirement overwrote the stack canary")

-- Drive the packaged session at its transport handoff. The fake sender
-- records the worker state before returning success or BUSY.
local send_stub, sent, work_at_send, result_at_send=PROBE+0x140,PROBE+0x290,PROBE+0x291,PROBE+0x292
local sent_lo,sent_hi=word(sent)
local work_lo,work_hi=word(WORKING)
local mark_lo,mark_hi=word(work_at_send)
local rc_lo,rc_hi=word(result_at_send)
local stub={0x21,2,0,0x39,0x5e,0x23,0x56,0x1a,0x32,sent_lo,sent_hi,
            0x3a,work_lo,work_hi,0x32,mark_lo,mark_hi,0x3a,rc_lo,rc_hi,0x6f,0x26,0,0xc9}
for i,value in ipairs(stub) do mem:write_u8(send_stub+i-1,value) end
mem:write_u8(SEND,0xc3); mem:write_u16(SEND+1,send_stub)
mem:write_u8(NET_POLL,0xc9); mem:write_u8(NET_RETRY,0xc9)
local function write_text(address,text)
 for i=1,#text do mem:write_u8(address+i-1,text:byte(i)) end
 mem:write_u8(address+#text,0)
end
local function message(text) write_text(payload,text) end
local function incoming_move(ply,move,success)
 message(string.format("MOVE %d %s",ply,move))
 mem:write_u8(sent,0); mem:write_u8(result_at_send,success)
 mem:write_u8(SEND_BUSY,1-success)
 invoke(NET_EVENT,{MOVE,payload,0},mem:read_u8(COLD_PAGE))
 assert(mem:read_u8(sent)==string.byte("A") and mem:read_u8(work_at_send)==0,
        "MOVE did not hand off ACK before new checkpoint work")
end
mem:write_u8(NET_ACTIVE,1); mem:write_u8(PEER_KNOWN,1)
mem:write_u8(TRANSPORT,0); mem:write_u8(ROLE,1)
mem:write_u8(LOCAL_COLOR,1); mem:write_u8(HOST_COLOR,0)
incoming_move(1,"e2e4",0)
assert(mem:read_u16(PLY)==1 and mem:read_u8(ACK_WAIT)==1,"BUSY ACK fixture failed")
frames(30)
assert(idle() and probe(1)==3,"unacknowledged remote move reached disk")
incoming_move(1,"e2e4",1)
wait_checkpoint()
local ok,plies=probe(1)
assert(ok==0 and plies==1 and mem:read_u8(ACK_WAIT)==0,"Direct duplicate ACK did not publish the move")
incoming_move(1,"e2e4",1)
frames(25)
assert(idle(),"duplicate MOVE queued another checkpoint")

mem:write_u8(TRANSPORT,1); mem:write_u8(ROLE,0)
mem:write_u8(LOCAL_COLOR,0); mem:write_u8(HOST_COLOR,0)
incoming_move(2,"e7e5",1)
start=machine.time:as_double()
wait_checkpoint()
elapsed=machine.time:as_double()-start
ok,plies=probe(1)
assert(ok==0 and plies==2,"MQTT MOVE did not publish committed ply")
print(string.format("RECOVERY MQTT test transport checkpoint after commit %.3f s",elapsed))
message("TAKEBACK 2")
invoke(NET_EVENT,{TAKEBACK,payload,0},mem:read_u8(COLD_PAGE))
invoke(NET_CONTROL,{string.byte("y")})
assert(mem:read_u16(PLY)==1 and board(1,4)=="p","accepted takeback did not unwind the move")
wait_checkpoint()
local latest,records_after_undo=probe(1)
assert(latest==0 and records_after_undo==3,"accepted takeback is missing from the checkpoint")

incoming_move(2,"e7e6",1)
start=machine.time:as_double()
until_true(1000,function()
 return bank_byte(mem:read_u8(0x4024),PHASE)==4 -- APPEND_COMPARE
end,"new move did not open the inactive journal for append")
wait_checkpoint()
elapsed=machine.time:as_double()-start
local appended,record_count,appended_wire=probe(1)
assert(appended==0 and record_count==4 and board(2,4)=="p","DSS append did not preserve the journal")
print(string.format("RECOVERY verified append after commit %.3f s",elapsed))
message("Link down")
invoke(NET_DROP,{payload})
local after_loss,records_after_loss,wire_after_loss=probe(1)
assert(after_loss==0 and records_after_loss==4 and wire_after_loss==appended_wire,
       "silent link loss retired the checkpoint")
assert(mem:read_u16(CANARY)==canary,"network checkpoint overwrote the stack canary")
-- A fresh host link can decline the offer, then use the same durable
-- checkpoint on a subsequent verified link before any GAME START.
local function ready_host()
 local start=machine.time:as_double()
 mem:write_u8(NET_ACTIVE,1); mem:write_u8(PEER_KNOWN,0)
 mem:write_u8(READY,1); mem:write_u8(START_PENDING,2)
 mem:write_u8(ROLE,0); mem:write_u8(LOCAL_COLOR,0)
 until_true(1800,function() return mem:read_u8(RESUME)==3 end,"ready host resume offer")
 print(string.format("RESUME ready-to-offer %.3f s",machine.time:as_double()-start))
 assert(mem:read_u8(START_PENDING)==2 and mem:read_u8(PEER_KNOWN)==0,
        "GAME START ran before the host decision")
end
local function event(kind,text)
 message(text)
 invoke(NET_EVENT,{kind,payload,0},mem:read_u8(COLD_PAGE))
end

ready_host()
message("Link down")
invoke(NET_DROP,{payload})
until_true(180,function() return mem:read_u8(RESUME)==0 end,"lost peer left a recovery prompt")
assert(mem:read_u8(START_PENDING)==0 and probe(1)==0,
       "lost peer retained the deferred start or erased the checkpoint")
ready_host()
press("N")
until_true(180,function() return mem:read_u8(START_PENDING)==3 end,"decline did not queue normal START")
assert(probe(1)==0,"decline erased the checkpoint")
ready_host()
press("Y")
until_true(1800,function() return mem:read_u8(RESUME)==5 end,"resume request did not stage")
press("N")
until_true(180,function() return mem:read_u8(START_PENDING)==3 end,"pre-RY cancel did not queue START")
assert(probe(1)==0,"pre-RY cancel erased the checkpoint")
mem:write_u8(TRANSPORT,0)
ready_host()
event(0,"MACH NXT")
event(0,"MNAME MMMMMMMMMM")
invoke(IDENTITY_TICK,{})
assert(identity_name(PEER_NAME)=="MMMMMMMMMM" and identity_name(LOCAL_NAME_LINE)=="MNAME WWWWWWWWWW"
       and bank_byte(mem:read_u8(0x401c),PEER_PLATFORM)==2 and mem:read_u8(sent)==string.byte("M"),
       "Direct identity was not exchanged before RESTORE")
frames(2); screen:snapshot("02-direct-identity-before-restore.png")
mem:write_u16(PLY,0)
mem:write_u8(sent,0)
start=machine.time:as_double()
press("Y")
until_true(1800,function() return mem:read_u8(RESUME)==5 end,"host did not request RESTORE")
print(string.format("RESUME host-confirm-to-RQ %.3f s",machine.time:as_double()-start))
assert(mem:read_u8(sent)==string.byte("R") and mem:read_u16(PLY)==0,
       "host applied a position before RA")
event(RY,"RY")
assert(mem:read_u8(PEER_KNOWN)==0,"host was playable before RA")
event(RA,"RA")
until_true(180,function() return mem:read_u8(RESUME)==0 end,"host resume did not finish")
assert(mem:read_u8(PEER_KNOWN)==1 and mem:read_u8(START_PENDING)==0 and
       mem:read_u16(PLY)==2 and journal_count()==4,"host failed to adopt the staged history")
assert(identity_name(PEER_NAME)=="MMMMMMMMMM","Direct RESTORE discarded peer identity")
wait_checkpoint()
event(RA,"RA")
assert(idle(),"a duplicate RA queued another checkpoint")

message("Link down")
invoke(NET_DROP,{payload})
assert(identity_name(PEER_NAME)=="" and bank_byte(mem:read_u8(0x401c),PEER_PLATFORM)==0,
       "disconnect leaked identity to the next peer")
mem:write_u8(NET_ACTIVE,1); mem:write_u8(PEER_KNOWN,0)
mem:write_u8(READY,1); mem:write_u8(START_PENDING,0)
mem:write_u8(TRANSPORT,1)
mem:write_u8(ROLE,1); mem:write_u8(LOCAL_COLOR,1)
mem:write_u16(PLY,0)
write_text(ROOM_STATUS,"BLACK MQTT ROOM TEST01")
mem:write_u8(MQTT_FLAGS,3)
event(0,"MNAME RETAINED")
mem:write_u8(MQTT_FLAGS,6)
event(0,"MNAME WRONG_SIDE")
mem:write_u8(MQTT_FLAGS,0)
event(0,"MNAME META")
assert(identity_name(PEER_NAME)=="","an ineligible publication named the MQTT peer")
mem:write_u8(MQTT_FLAGS,2)
event(0,"MNAME ZX-81_2026")
event(0,"MACH MAC")
invoke(IDENTITY_TICK,{})
assert(identity_name(PEER_NAME)=="ZX-81_2026" and mem:read_u8(sent)==string.byte("M"),
       "MQTT identity was not exchanged before RESTORE")
event(RQ,"RQ")
assert(mem:read_u8(RESTORE_PROMPT)==1,"READY guest ignored the host's recovery offer")
press("Y")
assert(mem:read_u8(sent)==string.byte("R"),"guest declined to send RY")
event(RS,"RS01 "..appended_wire:sub(31,60))
assert(mem:read_u16(PLY)==0,"guest applied an incomplete snapshot")
event(RS,"RS00 "..appended_wire:sub(1,30))
assert(mem:read_u16(PLY)==2 and mem:read_u8(PEER_KNOWN)==1 and
       bank_byte(mem:read_u8(0x401c),JOURNAL_PARTIAL)==1 and journal_count()==0,
       "guest did not enter the restored game with partial history")
assert(identity_name(PEER_NAME)=="ZX-81_2026","MQTT RESTORE discarded peer identity")
frames(2); screen:snapshot("03-mqtt-identity-after-restore.png")
event(RS,"RS00 "..appended_wire:sub(1,30))
assert(mem:read_u16(PLY)==2 and journal_count()==0,"duplicate chunk applied twice")
wait_checkpoint()
incoming_move(3,"g1f3",1)
assert(mem:read_u16(PLY)==3 and board(5,5)=="N" and journal_count()==1,
       "guest did not continue from the recovered ply")
event(RESET,"RESET")
assert(mem:read_u16(PLY)==3 and identity_name(PEER_NAME)=="ZX-81_2026",
       "same-peer RESET changed the board before consent")
invoke(NET_CONTROL,{string.byte("y")})
assert(mem:read_u16(PLY)==0 and identity_name(PEER_NAME)=="ZX-81_2026",
       "same-peer RESET discarded the name or failed to start the next game")
print("IDENTITY ACCEPTANCE PASS: Direct and MQTT readiness, routing, reconnect, RESTORE and RESET")
print("NETWORK RESUME ACCEPTANCE PASS: host decline and cancel, Direct host and MQTT guest before START")
print("RECOVERY ACK ACCEPTANCE PASS: Direct busy/retry and duplicate, MQTT MOVE/takeback and silent loss")
print("RECOVERY ACCEPTANCE PASS: actual disk, interrupted generation, reboot, staging and retirement")
machine:exit()
end)
emu.register_frame_done(function()
 if coroutine.status(co)=="suspended" then
  local ok,err=coroutine.resume(co)
  if not ok then print("RECOVERY ACCEPTANCE FAIL: "..tostring(err)); machine:exit() end
 end
end)
'''
(output / "review.lua").write_text(lua)
