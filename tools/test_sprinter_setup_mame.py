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
local function setting(offset)
 local previous=io:read_u8(0xe2)
 io:write_u8(0xe2,mem:read_u8(0x401c))
 local value=mem:read_u8(ACTIVE+offset)
 io:write_u8(0xe2,previous)
 return value
end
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
print(string.format("BOOT PC=%04x HDR=%02x%02x%02x%02x assets=%d",cpu.state["PC"].value,mem:read_u8(0x4000),mem:read_u8(0x4001),mem:read_u8(0x4002),mem:read_u8(0x4003),mem:read_u8(0x4007)))
assert(mem:read_u8(0x4007)==29,"wrong EXE asset count")
assert(controller()==0,"fresh image must default to Keyboard")
press("Enter"); dismiss_startup_network_setup(NET_SETUP_PAGE)
menu(6)
screen:snapshot("01-setup-keyboard.png")
press("Left"); frames(30)
screen:snapshot("02-setup-isa.png")
press("Esc"); frames(60)
assert(controller()==0,"Cancel applied the draft")
press("Tab"); press("Enter"); frames(60)
press("Right"); press("Down"); press("Down"); press("Down"); press("Enter"); frames(60)
assert(controller()==1,"Apply did not select Sega")
press("Tab"); press("Enter"); frames(60)
press("Right"); press("Right"); frames(30)
press("Down"); press("Right"); press("Down"); press("Right")
screen:snapshot("03-setup-isa-slot2-port2.png")
press("Down"); press("Enter")
for _=1,10 do press("W") end
press("X"); press("Enter")
screen:snapshot("03-name.png")
press("Down"); press("Enter"); frames(250)
assert(controller()==3,"Save did not apply ISA")
assert(profile_name()=="WWWWWWWWWW","Save did not apply the ten-character name")
screen:snapshot("04-saved-board.png")
press("Esc"); press("Y"); frames(1600)
line("b:\\\\shatranj.exe"); frames(3500)
assert(controller()==3,"saved controller did not survive restart")
assert(profile_name()=="WWWWWWWWWW","saved name did not survive restart")
press("Enter"); dismiss_startup_network_setup(NET_SETUP_PAGE)
press("Tab"); for _=1,6 do press("P") end; press("Enter"); frames(80)
screen:snapshot("05-restored-setup.png")
print("SETUP ACCEPTANCE PASS: Cancel, Apply, Save, ISA fields, restart")
machine:exit()
end)
emu.register_frame_done(function()
 if coroutine.status(co)=="suspended" then
  local ok,err=coroutine.resume(co)
  if not ok then print("SETUP ACCEPTANCE FAIL: "..tostring(err)); machine:exit() end
 end
end)
'''
lua = lua.replace('ACTIVE', str(s['_active']))
lua = lua.replace('NET_SETUP_PAGE', str(symbols(build / 'platform_primitives.sym')['ovl_win3_page2']))
(out / 'review.lua').write_text(lua)
print(out)
