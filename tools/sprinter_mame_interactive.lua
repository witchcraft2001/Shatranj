-- Keep Sprinter's native PS/2 keyboard enabled for an interactive session.
-- The mounted application floppy is B:; run B:\SHATRANJ.EXE from DSS.
for _, keyboard in pairs(manager.machine.natkeyboard.keyboards) do
    if keyboard.tag:match("^:kbd:") then
        keyboard.enabled = true
    end
end
