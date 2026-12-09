#!/usr/bin/env python3
"""Prepare an actual EXE boot capture on the canonical smoke floppy."""
from pathlib import Path
import ast
import subprocess
from test_sprinter_piece_mame import symbols


root = Path(__file__).resolve().parent.parent
build = root/'build/sprinter'
out = build/'loading-mame'
for name in ('snap', 'cfg', 'nvram', 'diff'):
    (out/name).mkdir(parents=True, exist_ok=True)
loader = symbols(build/'preload_loader.sym')
boot = symbols(build/'boot_loading.sym')
exe = (root/'release/Sprinter/SHATRANJ.EXE').read_bytes()
subprocess.run(
    ['mcopy', '-o', '-i', str(build/'SHATRANJ-SMOKE.IMG'), '-', '::CUTLOAD.EXE'],
    input=exe[:-256], check=True,
)
# Force the same error GetMem returns when DSS has too few free pages.
# The test ends before payload I/O, so the fixture needs only the manifest.
manifest_end = 512 + int.from_bytes(exe[8:10], 'little') + 32
no_memory = bytearray(exe[:manifest_end])
getmem = 512 + loader['l_getmem_call'] - loader['LOADER_START']
failure = loader['l_fail_code'].to_bytes(2, 'little')
assert no_memory[getmem:getmem+3] == bytes((0x0e, 0x3d, 0xd7))
no_memory[getmem:getmem+6] = bytes((0x3e, 0x1e, 0x37, 0xc3)) + failure
subprocess.run(
    ['mcopy', '-o', '-i', str(build/'SHATRANJ-SMOKE.IMG'), '-', '::NOMEM.EXE'],
    input=no_memory, check=True,
)
source = (root/'tools/test_sprinter_piece_mame.py').read_text()
prefix = source.split("    lua = '''", 1)[1].split("'''", 1)[0]
prefix = ast.literal_eval("'''"+prefix+"'''")
prefix = prefix.replace('pieces40_review', 'loading_review')
prefix = prefix[:prefix.index(' line("b:')]
lua = prefix + '''
 local io=cpu.spaces["io"]
 local page=nil
 local maximum=0
 local previous=0
 local changes=0
 local captured={}
 local entered_game=false
 local fade_in_start=nil
 local fade_out_start=nil
 local fade_in_frames=nil
 local fade_out_frames=nil
 line("b:\\\\shatranj.exe")
 for frame=1,3500 do
  if not page and mem:read_u8(L_PAGE_COUNT)==31 and mem:read_u8(L_MAIN_PAGES)==23 then
   local candidate=mem:read_u8(L_PHYSICAL+23)
   if candidate~=255 then
    page=candidate
    screen:snapshot("01-text-banner.png")
    print("LOADING page="..page)
   end
  end
  -- Never change a window while the emulated CPU may be inside a hardware
  -- accelerator transaction. Observe the boot page only when already mapped.
  if page and io:read_u8(0xe2)==page then
   local total=mem:read_u8(B_TOTAL)
   local done=mem:read_u8(B_COMPLETED)
   local level=mem:read_u8(B_LEVEL)
   local width=mem:read_u16(B_WIDTH)
   if total==27 then
    if done==0 and level==1 and not fade_in_start then fade_in_start=frame end
    if done==0 and level==16 and fade_in_start and not fade_in_frames then
     fade_in_frames=frame-fade_in_start
     print("SPLASH FADE IN frames="..fade_in_frames)
     assert(fade_in_frames>=25 and fade_in_frames<=50,"splash reveal must take 0.5-1.0 seconds")
    end
    if done==27 and level==15 and not fade_out_start then fade_out_start=frame end
    if done==27 and level==0 and fade_out_start and not fade_out_frames then
     fade_out_frames=frame-fade_out_start
     print("SPLASH FADE OUT frames="..fade_out_frames)
     assert(fade_out_frames>=25 and fade_out_frames<=50,"splash fade-out must take 0.5-1.0 seconds")
    end
    assert(done>=previous and done<=27,"progress regressed or overflowed")
    if done~=previous then
     print(string.format("LOADING frame=%d completed=%d/%d width=%d level=%d",frame,done,total,width,level))
     previous=done; maximum=math.max(maximum,done); changes=changes+1
    end
    if level==16 and not captured[done] and (done==0 or done==8 or done==16 or done>=23) then
     captured[done]=true
     screen:snapshot(string.format("02-progress-%02d.png",done))
    end
    if done==0 and (level==4 or level==8 or level==12) and not captured[100+level] then
     captured[100+level]=true
     screen:snapshot(string.format("01-fade-in-%02d.png",level))
    end
    if done==27 and level<16 and level>0 and not captured[200+level] then
     captured[200+level]=true
     screen:snapshot(string.format("03-fade-out-%02d.png",level))
    end
    if maximum==27 and mem:read_u8(0x4007)==29 and mem:read_u8(0x40ef)==0 then
     entered_game=true
     local game_levels={}
     for _=1,100 do
      local brightness=mem:read_u8(GAME_FADE)
      if (brightness==4 or brightness==8 or brightness==12 or brightness==16) and not game_levels[brightness] then
       game_levels[brightness]=true
       screen:snapshot(string.format("04-game-fade-in-%02d.png",brightness))
      end
      frames(1)
     end
     assert(mem:read_u8(GAME_FADE)==16,"game fade did not reach full brightness")
     screen:snapshot("04-controller-setup.png")
     press("Enter"); dismiss_startup_network_setup(NET_SETUP_PAGE)
     screen:snapshot("04-game-ready.png")
     local function turn_seconds()
      local chars={}
      for i=0,22 do chars[#chars+1]=string.char(mem:read_u8(TIMER_LINE+i)) end
      local line=table.concat(chars)
      local m,sec=line:match("TURN:(%d+)m(%d+)s")
      assert(m and sec,"unreadable turn timer: "..line)
      return tonumber(m)*60+tonumber(sec)
     end
     local start_seconds=turn_seconds()
     local last_tick=mem:read_u8(FRAME_COUNTER)
     local ticks=0
     print(string.format("CLOCK before control-read=%02x ticks=%d seconds=%d",io:read_u8(0x004e),last_tick,start_seconds))
     for _=1,500 do
      frames(1)
      local tick=mem:read_u8(FRAME_COUNTER)
      ticks=ticks+(tick-last_tick)%256
      last_tick=tick
     end
     local seconds=turn_seconds()-start_seconds
     if seconds<0 then seconds=seconds+3600 end
     print(string.format("CLOCK 500 video frames: irq_ticks=%d turn_seconds=%d",ticks,seconds))
     assert(ticks>=490 and ticks<=510,"frame counter does not run at 50 Hz")
     assert(seconds>=9 and seconds<=11,"game seconds do not match elapsed time")

     -- The first complete sync must erase every byte of the former splash,
     -- including rows 254/255 outside all interface dirty rectangles.
     local saved=io:read_u8(0xe2)
     io:write_u8(0xe2,0x50)
     for y=254,255 do
      io:write_u8(0x89,y)
      for x=0,639 do assert(mem:read_u8(0xc000+x)==0,"stale splash below input line") end
     end
     io:write_u8(0x89,0xc0)
     io:write_u8(0xe2,saved)
     assert(mem:read_u8(PALETTE_STORE)==0x12,"palette write not restored")
     local previous_row=mem:read_u8(CURSOR_ROW)
     press("Down"); press("Down"); frames(60)
     assert(mem:read_u8(CURSOR_ROW)==previous_row+2,"board did not accept keyboard input")
     screen:snapshot("05-game-input.png")
     menu(7); frames(100)
     screen:snapshot("06-about.png")
     press("Enter"); frames(180)
     screen:snapshot("07-about-return.png")
     press("Esc"); press("Y"); frames(500)
     screen:snapshot("08-dss-return.png")
     break
    end
   end
  end
  frames(1)
 end
 assert(entered_game,"game did not finish boot")
 assert(fade_in_frames and fade_out_frames,"missing measured splash fades")
 assert(changes>=10,"no observable real loading progression")
 assert(captured[0],"fully revealed empty splash missing")
 print("LOADING ACCEPTANCE PASS: real progress, both fades, input, About and exit")

 -- A truncated last splash page must report an exact-read failure and
 -- keep its console visible until a new keystroke.
 line("b:\\\\cutload.exe")
 for _=1,3500 do
  if mem:read_u8(L_ERROR)==0xfe and mem:read_u16(L_STAGE)==L_MSG_BOOT then break end
  frames(1)
 end
 assert(mem:read_u8(L_ERROR)==0xfe and mem:read_u16(L_STAGE)==L_MSG_BOOT,
        "truncated EXE did not report a short splash read")
 frames(300)
 assert(mem:read_u8(L_ERROR)==0xfe and mem:read_u16(L_STAGE)==L_MSG_BOOT,
        "loader returned before the diagnostic was acknowledged")
 screen:snapshot("09-boot-short-read.png")
 press("Enter"); frames(800)
 line("b:\\\\nomem.exe")
 for _=1,1200 do
  if mem:read_u8(L_ERROR)==0x1e and mem:read_u8(L_CODE_DIGITS)==0x31 then break end
  frames(1)
 end
 assert(mem:read_u16(L_STAGE)==L_MSG_MEMORY and mem:read_u16(L_CODE_DIGITS)==0x4531,
        "RAM allocation diagnostic lost DSS error #1E")
 frames(300)
 screen:snapshot("10-boot-memory-error.png")
 press("Enter"); frames(800)
 line("b:\\\\shatranj.exe")
 for _=1,3500 do
  if mem:read_u8(0x4000)==0x53 and mem:read_u8(0x4001)==0x48 then break end
  frames(1)
 end
 assert(mem:read_u8(0x4000)==0x53 and mem:read_u8(0x4001)==0x48,
        "could not start the valid EXE after acknowledging the failure")
 print("LOADING DIAGNOSTICS PASS: short read, DSS #1E, wait for key and successful retry")
 machine:exit()
end)
emu.register_frame_done(function()
 if coroutine.status(co)=="suspended" then
  local ok,err=coroutine.resume(co)
  if not ok then print("LOADING ACCEPTANCE FAIL: "..tostring(err)); machine:exit() end
 end
end)
'''
replacements = {
    'NET_SETUP_PAGE': symbols(build/'platform_primitives.sym')['ovl_win3_page2'],
    'L_PAGE_COUNT': loader['l_page_count'], 'L_MAIN_PAGES': loader['l_main_pages'],
    'L_ERROR': loader['l_error'], 'L_STAGE': loader['l_stage'],
    'L_MSG_BOOT': loader['l_msg_boot_assets'],
    'L_MSG_MEMORY': loader['l_msg_memory'], 'L_CODE_DIGITS': loader['l_code_digits'],
    'L_PHYSICAL': loader['l_physical_pages'], 'B_TOTAL': boot['boot_total'],
    'B_COMPLETED': boot['boot_completed'], 'B_LEVEL': boot['boot_level'],
    'B_WIDTH': boot['boot_width'],
    'PALETTE_STORE': symbols(build/'platform_primitives.sym')['write_palette_entry.bank0_store'],
    'TIMER_LINE': symbols(build/'platform_primitives.sym')['LOWRAM_GAME_TIMER_SAVE_ADDR'],
    'FRAME_COUNTER': symbols(build/'platform_primitives.sym')['frame_counter'],
    'GAME_FADE': symbols(build/'platform_primitives.sym')['fade_level'],
    'CURSOR_ROW': symbols(build/'platform_primitives.sym')['LOWRAM_RENDER_SHARED_ADDR']+1,
}
for name, value in replacements.items():
    lua = lua.replace(name, str(value))
(out/'review.lua').write_text(lua)
print(out)
