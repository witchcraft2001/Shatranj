#!/usr/bin/env python3
"""Prepare a keyboard-driven Setup/restart acceptance run on the smoke IMG."""
from pathlib import Path
import ast
from test_sprinter_piece_mame import symbols
root = Path(__file__).resolve().parent.parent
build = root / 'build/sprinter'
out = build / 'setup-mame'
for name in ('snap', 'cfg', 'nvram', 'diff'):
    (out / name).mkdir(parents=True, exist_ok=True)
s = symbols(build / 'setup_image.map')
# Reuse keyboard injection only; all interactions below enter through DSS.
source = (root / 'tools/test_sprinter_piece_mame.py').read_text()
prefix = source.split("    lua = '''", 1)[1].split("'''", 1)[0]
prefix = ast.literal_eval("'''" + prefix + "'''")
prefix = prefix.replace('pieces40_review', 'setup_review')
# This prefix opens the actual shipped EXE, then waits for controller setup.
lua = prefix + r'''
local io=cpu.spaces["io"]
local function bank_byte(address,page)
 local previous=io:read_u8(0xe2)
 io:write_u8(0xe2,mem:read_u8(page))
 local value=mem:read_u8(address)
 io:write_u8(0xe2,previous)
 return value
end
local function setup_byte(address) return bank_byte(address,0x401c) end
local function cursor(address) return bank_byte(address,COLD_PAGE) end
local function notice()
 local text={}
 for offset=0,27 do
  local ch=mem:read_u8(NOTICE+offset)
  if ch==0 then break end
  text[#text+1]=string.char(ch)
 end
 return table.concat(text)
end
local function setting(offset) return setup_byte(ACTIVE+offset) end
local function controller() return setting(0) end
local function profile_name()
 local text=""
 for offset=3,13 do
  local ch=setting(offset)
  if ch==0 then return text end
  text=text..string.char(ch)
 end
 error("unterminated profile name")
end
local baseline=setup_byte(AVAILABLE)
assert(controller()==0 and baseline & 0x79==1,"unexpected ISA controller at startup "..baseline)
press("Enter"); dismiss_startup_network_setup(NET_SETUP_PAGE)
screen:snapshot("01-setup-keyboard.png")

-- Stub only the resident ISA register reader. Setup still runs the
-- packaged option scan and the real SJTEST direction conversion.
local isa_sample={0x7c,0xfe,3,0x28,4,0x21,0,0,0xc9,0x21,0,1,0xc9}
for offset,byte in ipairs(isa_sample) do mem:write_u8(ISA_READ+offset-1,byte) end
menu(6)
assert(setup_byte(AVAILABLE)==(baseline | 0x40),"only the detected ISA port should be added")
press("Left")
frames(30)
screen:snapshot("02-setup-isa.png")
assert(setup_byte(CHOICE)==6,"did not skip absent ports, choice "..setup_byte(CHOICE))
press("Down"); press("Enter")
for _=1,10 do press("W") end
press("X"); press("Enter")
press("Down"); press("Enter"); frames(250)
assert(controller()==3 and setting(1)==1 and setting(2)==1,"Save did not select detected port")
assert(profile_name()=="WWWWWWWWWW","Save did not persist the profile name")

local function pad_press(bit)
 mem:write_u8(ISA_READ+10,bit)
 frames(4)
 mem:write_u8(ISA_READ+10,0)
 frames(6)
end
local function direction(bit,row,column)
 local y,x=cursor(CURSOR_ROW),cursor(CURSOR_COL)
 pad_press(bit)
 assert(cursor(CURSOR_ROW)==y+row and cursor(CURSOR_COL)==x+column,
        "wrong SprinterJoy direction "..bit)
end
-- Move into the middle before testing the raw SJTEST directions.
for _=1,7 do
 local y,x=cursor(CURSOR_ROW),cursor(CURSOR_COL)
 if y~=3 then press(y<3 and "Down" or "Up") end
 if x~=3 then press(x<3 and "Right" or "Left") end
end
direction(1,-1,0)
direction(2,1,0)
direction(4,0,-1)
direction(8,0,1)

press("Esc"); frames(300)
assert(notice()=="Exit to DSS? Yes [No] (Y/N)","exit prompt did not persist with No selected")
local y,x=cursor(CURSOR_ROW),cursor(CURSOR_COL)
pad_press(4)
assert(notice()=="Exit to DSS? [Yes] No (Y/N)","joystick Left did not select Yes")
assert(cursor(CURSOR_ROW)==y and cursor(CURSOR_COL)==x,"confirmation moved board cursor")
pad_press(8); pad_press(64)
assert(mem:read_u8(CONFIRM)==0 and controller()==3,"joystick No did not return to the game")
press("Esc")
assert(notice()=="Exit to DSS? Yes [No] (Y/N)","exit prompt reused old focus")
pad_press(4)
screen:snapshot("04-exit-confirmation.png")
pad_press(16); frames(1600)
line("b:\\shatranj.exe"); frames(3500)
assert(controller()==0 and setup_byte(AVAILABLE)==baseline,"missing saved controller did not fall back")
assert(profile_name()=="WWWWWWWWWW","fallback lost the profile name")
screen:snapshot("03-restart-keyboard.png")
print("SETUP ACCEPTANCE PASS: detection, ISA port 2, directions, save and fallback")
print("EXIT CONFIRMATION PASS: persistent prompt, joystick selection, cancel and DSS exit")
machine:exit()
end)
emu.register_frame_done(function()
 if coroutine.status(co)=="suspended" then
  local ok,err=coroutine.resume(co)
  if not ok then print("SETUP ACCEPTANCE FAIL: "..tostring(err)); machine:exit() end
 end
end)
'''
for name in ("active", "choice", "available"):
    lua = lua.replace(name.upper(), str(s["_" + name]))
resident = symbols(build / 'resident_c.map')
lua = lua.replace('ISA_READ', str(resident['_pad_isa_read']))
cold = symbols(build / 'cold_page_image.map')
platform = symbols(build / 'platform_primitives.sym')
lua = lua.replace('COLD_PAGE', str(platform['cold_win3_page']))
for name in ("row", "col"):
    lua = lua.replace("CURSOR_" + name.upper(), str(cold["cursor_" + name]))
lua = lua.replace('CONFIRM', str(resident['_confirm_action']), 1)
lua = lua.replace('NOTICE', str(platform['LOWRAM_NOTICE_TEXT_ADDR']))
lua = lua.replace('NET_SETUP_PAGE', str(symbols(build / 'platform_primitives.sym')['ovl_win3_page2']))
(out / 'review.lua').write_text(lua)
print(out)
