-- The standalone NEX loader needs the normal post-firmware MMU state.
-- Initialize the real 48K ROM and its system variables before asking MAME
-- to load the unmodified NEX. No NextZXOS SD card is needed for this profile.
local machine = manager.machine
local cpu = machine.devices[":maincpu"]
local memory = cpu.spaces["program"]
local ports = cpu.spaces["io"]
local function nextreg(register, value)
    ports:write_u8(0x243b, register)
    ports:write_u8(0x253b, value)
end
do
    -- Populate the normal 48K ROM slot as Next firmware does. Shatranj
    -- uses the genuine ROM IM1 handler, not a synthetic interrupt stub.
    nextreg(0x0a, 0) -- no DivMMC ROM/SD is mounted in the standalone profile
    ports:write_u8(0xe3, 0)
    nextreg(0x03, 0xb7) -- enter configuration mode before populating ROM
    nextreg(0x03, 0xb0) -- boot ROM off, keep configuration mode for ROM writes
    nextreg(0x04, 3)
    local file = assert(io.open(assert(os.getenv("ZXNEXT_SPECTRUM_ROM")), "rb"))
    local rom = file:read("*a")
    file:close()
    assert(#rom == 16384, "Invalid 48K ROM size")
    for offset = 0, #rom - 1 do memory:write_u8(offset, rom:byte(offset + 1)) end
    nextreg(0x03, 0xb3) -- +3 machine, 50 Hz timing, boot/config mode off
    ports:write_u8(0x1ffd, 4)
    ports:write_u8(0x7ffd, 16) -- select the 48K ROM (slot 3)
    for slot, page in ipairs({255, 255, 10, 11, 4, 5, 0, 1}) do
        nextreg(0x4f + slot, page)
    end
    assert(memory:read_u8(0x38) == rom:byte(0x39), "48K interrupt ROM not mapped")
    -- Run the real BASIC reset first so CHANS, ERR_SP and the other ROM
    -- system variables are valid, just as before a normal .NEXLOAD.
    cpu.state["PC"].value = 0
    cpu.state["SP"].value = 0xffff
    cpu.state["IY"].value = 0x5c3a
    cpu.state["I"].value = 0
    cpu.state["IM"].value = 1
    cpu.state["IFF1"].value = 0
    cpu.state["IFF2"].value = 0
end
local loaded = false
emu.register_frame_done(function()
    if loaded or machine.time:as_double() < 5 then return end
    loaded = true
    print("Loading Shatranj NEX after ROM initialization")
    local image = machine.images[":snapshot"] or machine.images["snapshot"]
    assert(image, "This MAME has no Next snapshot device")
    local err = image:load(assert(os.getenv("ZXNEXT_NEX"), "ZXNEXT_NEX missing"))
    assert(not err, tostring(err))
    cpu.state["HALT"].value = 0
    cpu.state["IFF1"].value = 0
    cpu.state["IFF2"].value = 0
end)
