; Always-mapped boot gateway in the otherwise unused runtime HDR tail.
; Copied by PRELOAD after publishing the asset table. Never stored in BSS.
; The mode gateway survives DSS remapping WIN1/WIN3 during SetVMod.
        DEVICE NOSLOT64K
        INCLUDE "dss.inc"
        INCLUDE "hdr.inc"
        INCLUDE "boot_defs.inc"
        ORG HDR_BOOT_BEGIN
        jp .begin
        jp .step
        jp .finish
.begin: ld hl,#C006
        jr .dispatch
.step: ld hl,#C003
        jr .dispatch
.finish: ld hl,#C009
.dispatch:
        di
        in a,(WIN3_PORT)
        push af
        ld a,(#4000+HDR_ASSET_PAGE0_OFFSET+BOOT_ASSET_INDEX)
        out (WIN3_PORT),a
        ei
        call .jump
        di
        pop af
        out (WIN3_PORT),a
        ei
        ret
.jump: jp (hl)
        ASSERT $ <= HDR_BOOT_VIDEO
        DS HDR_BOOT_VIDEO-$,0
        ; Estex-DSS SetVMod.asm TAB_640x256_1, one hidden descriptor only.
        DB 40,32,0,0,#40,0,40,0
        DS HDR_BOOT_BIOS-$,0
        di
        in a,(WIN3_PORT)
        push af
        rst RST_BIOS
        di
        pop af
        out (WIN3_PORT),a
        ei
        ret
        ASSERT $ <= HDR_BOOT_MODE
        DS HDR_BOOT_MODE-$,0
; svmod_safe also restores WIN1 before returning to this gateway.
        di
        in a,(WIN3_PORT)
        push af
        ld a,DSS_VMOD_G640
        ld b,0
        call svmod_safe
        di
        pop af
        out (WIN3_PORT),a
        ei
        ret
        ASSERT $ <= HDR_BOOT_ACTIVE
