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
lua = prefix + '''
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
assert(controller()==0 and setup_byte(AVAILABLE)==1,"empty machine should offer only Keyboard")
press("Right")
assert(setup_byte(CHOICE)==0,"absent controller appeared at startup")
press("Enter"); dismiss_startup_network_setup(NET_SETUP_PAGE)
menu(6)
screen:snapshot("01-setup-keyboard.png")
press("Esc")

-- Model a three-button pad on port 2 of ISA slot 2. The other slot has
-- a floating bus; port 1 of the card publishes the disconnected type.
local bus
for tag,device in pairs(machine.devices) do
 if tag:match(":isa82$") then bus=device.spaces.io8 end
end
assert(bus,"second ISA bus missing")
local registers={ [0x250]=0, [0x251]=0, [0x252]=0, [0x253]=0x40 }
local taps={}
for address=0x250,0x253 do
 taps[#taps+1]=bus:install_read_tap(address,address,"setup-sj-"..address,
  function(offset) return registers[offset] end)
end
menu(6)
assert(setup_byte(AVAILABLE)==0x41,"only Keyboard and detected ISA port expected")
press("Right")
assert(setup_byte(CHOICE)==6,"did not skip absent ports")
screen:snapshot("02-setup-isa.png")
press("Down"); press("Enter")
for _=1,10 do press("W") end
press("X"); press("Enter")
press("Down"); press("Enter"); frames(250)
assert(controller()==3 and setting(1)==1 and setting(2)==1,"Save did not select detected port")
assert(profile_name()=="WWWWWWWWWW","Save did not persist the profile name")

local function direction(bit,row,column)
 local y,x=cursor(CURSOR_ROW),cursor(CURSOR_COL)
 registers[0x252]=bit
 frames(4)
 registers[0x252]=0
 frames(6)
 assert(cursor(CURSOR_ROW)==y+row and cursor(CURSOR_COL)==x+column,
        "wrong SprinterJoy direction "..bit)
end
-- Move into the middle before testing the raw SJTEST directions.
for _=1,3 do press("Up"); press("Right") end
direction(1,-1,0)
direction(2,1,0)
direction(4,0,-1)
direction(8,0,1)

press("Esc"); press("Y"); frames(1600)
registers[0x253]=0
line("b:\\shatranj.exe"); frames(3500)
assert(controller()==0 and setup_byte(AVAILABLE)==1,"missing saved controller did not fall back")
assert(profile_name()=="WWWWWWWWWW","fallback lost the profile name")
screen:snapshot("03-restart-keyboard.png")
print("SETUP ACCEPTANCE PASS: detection, ISA port 2, directions, save and fallback")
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
cold = symbols(build / 'cold_page_image.map')
platform = symbols(build / 'platform_primitives.sym')
lua = lua.replace('COLD_PAGE', str(platform['cold_win3_page']))
for name in ("row", "col"):
    lua = lua.replace("CURSOR_" + name.upper(), str(cold["cursor_" + name]))
lua = lua.replace('NET_SETUP_PAGE', str(symbols(build / 'platform_primitives.sym')['ovl_win3_page2']))
(out / 'review.lua').write_text(lua)
print(out)
