#include <assert.h>
#include <stdio.h>
#include <string.h>
#define SPRINTER_HOST_TEST 1
#define __z88dk_fastcall
#include "sprinter/setup_sprinter.c"
uint8_t esx_handle, frame_counter;
uint16_t esx_count, esx_result;
uintptr_t esx_buf;
static char disk[160];
static int exists, create_error, write_error, close_error, polls, stops, notices;
static uint16_t sample, device;
void esx_fopen(const char *p) { assert(strstr(p,"SHATRANJ.CFG")); esx_handle=exists; }
void esx_fcreate(const char *p) { (void)p; esx_handle=!create_error; }
void esx_fread(void) { esx_result=strlen(disk); memcpy((void *)esx_buf,disk,esx_result); }
void esx_fwrite(void) { esx_result=write_error?0:esx_count; if(!write_error) { memcpy(disk,(void *)esx_buf,esx_count); disk[esx_count]=0; exists=1; } }
uint8_t esx_fclose(void) { return close_error; }
const char *spectrum_platform_save_dir(void) { return "C:\\CHESS\\"; }
void spectrum_render_fileui_frame(void) {}
void spectrum_render_ikkle_at(const char *s) { assert(strlen(s+3)<57); }
void spectrum_gui_notify(const char *s,uint8_t e) { (void)s; (void)e; ++notices; }
uint16_t pad_read(uint16_t d) { ++polls; device=d; return sample; }
void pad_stop(void) { ++stops; }
static uint8_t tick(uint16_t s) { sample=s; ++frame_counter; return input_poll(); }
int main(void) {
    int c,s,p;
    char text[160];
    sprinter_settings expected,actual;
    for(c=0;c<4;++c) for(s=0;s<2;++s) for(p=0;p<2;++p) {
        expected.controller=c; expected.slot=s; expected.port=p;
        settings_format(text,&expected);
        assert(settings_parse(text,&actual));
        assert(!memcmp(&actual,&expected,sizeof(actual)));
    }
    strcpy(text,"version=2\ncontroller=keyboard\nisa_slot=1\nisa_port=1\n"); assert(!settings_parse(text,&actual));
    strcpy(text,"version=1\nversion=1\ncontroller=keyboard\nisa_slot=1\nisa_port=1\n"); assert(!settings_parse(text,&actual));
    setup_init(); assert(active.controller==0); tick(0xffff); assert(!polls);
    setup_open(); setup_key('>'); assert(draft.controller==1 && active.controller==0);
    assert(setup_key(0x8a)); setup_open(); assert(draft.controller==0);
    setup_key('>'); setup_key(0x82); assert(focus==3);
    setup_key(0x82); assert(focus==4); assert(setup_key(13));
    assert(active.controller==1 && !exists);
    setup_init(); assert(active.controller==0);
    setup_open(); setup_key('<'); assert(draft.controller==3);
    setup_key(0x82); assert(focus==1); setup_key('>');
    setup_key(0x82); setup_key('>'); setup_key(0x82);
    create_error=1; assert(!setup_key(13)); assert(active.controller==0);
    create_error=0; write_error=1; assert(!setup_key(13)); assert(active.controller==0);
    write_error=0; close_error=1; assert(!setup_key(13)); assert(active.controller==0);
    close_error=0; assert(setup_key(13)); assert(active.controller==3);
    setup_init(); assert(active.controller==3 && active.slot==1 && active.port==1);
    assert(tick(0x0140)==0); assert(tick(0x0100)==0); /* release gate */
    assert(tick(0x0140)==32); assert(input_poll()==0); assert(device==0x0303);
    assert(tick(0x0140)==0); assert(tick(0x0100)==0);
    assert(tick(0x0110)==32); tick(0x0100);
    assert(tick(0x0120)==0x94); tick(0x0100);
    assert(tick(0x0180)==0x90); tick(0x0100);
    assert(tick(0x0101)==0x84);
    for(c=0;c<14;++c) assert(tick(0x0101)==0);
    assert(tick(0x0101)==0x84);
    assert(tick(0)==0); assert(tick(0x0140)==0); tick(0x0100); assert(tick(0x0140)==32);
    strcpy(disk,"version=1\ncontroller=broken\nisa_slot=1\nisa_port=1\n"); setup_init(); assert(active.controller==0 && notices);
    puts("[OK] Setup persistence, modal actions, failures, selected polling and button edges");
}
