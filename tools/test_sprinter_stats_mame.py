#!/usr/bin/env python3
"""Play a complete hot-seat game in the packaged Sprinter build."""
import ast
from pathlib import Path

from test_sprinter_piece_mame import symbols

root = Path(__file__).resolve().parent.parent
build = root / "build/sprinter"
out = build / "stats-mame"
for name in ("snap", "cfg", "diff", "nvram"):
    (out / name).mkdir(parents=True, exist_ok=True)

resident = symbols(build / "resident_c.map")
platform = symbols(build / "platform_primitives.sym")
cold = symbols(build / "cold_page_image.map")
recovery = symbols(build / "recovery_image.map")
setup = symbols(build / "setup_image.map")
bootstrap = (root / "tools/test_sprinter_piece_mame.py").read_text().split("    lua = '''", 1)[1]
lua = ast.literal_eval("'''" + bootstrap.split("'''", 1)[0] + "'''").replace("pieces40_review", "stats_review")
addresses = {
    "PLY": resident["_gui_log_ply"],
    "GAME_OVER": resident["_game_over"],
    "MODAL": resident["_about_screen"],
    "RESUME": resident["_sprinter_resume_state"],
    "NET_SETUP": platform["ovl_win3_page2"],
    "BOARD": platform["LOWRAM_CHESS_BOARD_ADDR"],
    "CANARY": platform["CANARY_ADDR"],
    "CURSOR_ROW": cold["cursor_row"],
    "CURSOR_COL": cold["cursor_col"],
    "STATS": recovery["_stats"],
    "MOVE": setup["_sprinter_last_committed_move"],
    "CHECKPOINT": resident["_sprinter_recovery_events"],
    "CHECKPOINT_WORK": resident["_sprinter_recovery_working"],
}
lua += "\n" + "\n".join(f"local {key}={address}" for key, address in addresses.items()) + "\n"
lua += r'''
local io=cpu.spaces["io"]
local function read_bank(asset, address, size)
 local old=io:read_u8(0xe2)
 io:write_u8(0xe2,mem:read_u8(asset))
 local data={}
 for i=0,size-1 do data[i]=mem:read_u8(address+i) end
 io:write_u8(0xe2,old)
 return data
end
local function wait_checkpoint()
 for _=1,1200 do
  if mem:read_u8(CHECKPOINT)==0 and mem:read_u8(CHECKPOINT_WORK)==0 then return end
  frames(1)
 end
 error("checkpoint did not settle")
end
local function square(name)
 local x=name:byte(1)-string.byte("a")
 local y=8-tonumber(name:sub(2,2))
 local row,col=mem:read_u8(CURSOR_ROW),mem:read_u8(CURSOR_COL)
 for _=1,math.abs(y-row) do press(y<row and "Up" or "Down") end
 for _=1,math.abs(x-col) do press(x<col and "Left" or "Right") end
 assert(mem:read_u8(CURSOR_ROW)==y and mem:read_u8(CURSOR_COL)==x,"cursor "..name)
 press("Space")
end
local function read_stats() return read_bank(0x4024, STATS, 33) end
local function word(bytes, offset) return bytes[offset]+256*bytes[offset+1] end
press("Enter")
dismiss_startup_network_setup(NET_SETUP,RESUME)
local canary=mem:read_u16(CANARY)
local completed={{},{}}
for i,coords in ipairs({"e2e4","e7e5","f1c4","b8c6","d1h5","g8f6","h5f7"}) do
 wait_checkpoint()
 frames(50+23*i)
 square(coords:sub(1,2))
 square(coords:sub(3,4))
 for _=1,200 do
  if mem:read_u16(PLY)==i then break end
  frames(1)
 end
 assert(mem:read_u16(PLY)==i,"not committed: "..coords)
 local event=read_bank(0x401c, MOVE, 9)
 local side=1+((i-1)%2)
 assert(word(event,0)==i and event[4]==side-1,"unexpected commit sample")
 table.insert(completed[side],3600*event[6]+60*event[7]+event[8])
 frames(60)
end
assert(mem:read_u8(GAME_OVER)==3,"checkmate did not finish the game")
local stats=read_stats()
for side,times in ipairs(completed) do
 local sum=0
 for _,time in ipairs(times) do sum=sum+time end
 local offset=(side-1)*8
 assert(sum>0 and word(stats,offset)==sum,"completed turn total")
 assert(word(stats,offset+2)==math.max(table.unpack(times)),"longest turn")
 assert(word(stats,offset+5)==math.min(table.unpack(times)),"fastest turn")
end
assert(stats[28]==1 and stats[18]&1==0,"expected one white pawn capture and a complete sample")
assert(mem:read_u8(BOARD+13)==string.byte("Q"),"missing mate on f7")
press("S"); frames(100)
assert(mem:read_u8(MODAL)==3,"S did not open statistics")
screen:snapshot("shatranj-sprinter-stats.png")
press("Esc"); frames(120)
assert(mem:read_u8(MODAL)==0 and mem:read_u16(PLY)==7 and mem:read_u8(BOARD+13)==string.byte("Q"),
       "closing statistics did not restore the final board")
assert(mem:read_u16(CANARY)==canary,"stack canary changed")
press("Y"); frames(90)
assert(mem:read_u8(GAME_OVER)==0 and mem:read_u16(PLY)==0,"new game did not start")
for index,byte in pairs(read_stats()) do
 assert(byte==0,"new game retained statistics at byte "..index)
end
print("STATS ACCEPTANCE PASS")
machine:exit()
end)
emu.register_frame_done(function()
 if coroutine.status(co)=="suspended" then
  local ok,err=coroutine.resume(co)
  if not ok then print("STATS ACCEPTANCE FAIL: "..tostring(err)); machine:exit() end
 end
end)
'''
(out / "review.lua").write_text(lua)
