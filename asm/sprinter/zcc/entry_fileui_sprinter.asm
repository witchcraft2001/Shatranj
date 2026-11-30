; FILEUI entries for rendering, picking and repainting cached focus rows.

SECTION code_user

EXTERN _fileui_render_ovl
EXTERN _fileui_pick_ovl
EXTERN _fileui_focus_ovl

    DEFB 3
    DW _fileui_render_ovl_entry    ; SPECTRUM_OVL_FILEUI_RENDER = 0
    DW _fileui_pick_ovl_entry      ; SPECTRUM_OVL_FILEUI_PICK = 1
    DW _fileui_focus_ovl           ; SPRINTER_FILEUI_FOCUS = 2

DEFC _fileui_render_ovl_entry = _fileui_render_ovl
DEFC _fileui_pick_ovl_entry = _fileui_pick_ovl
