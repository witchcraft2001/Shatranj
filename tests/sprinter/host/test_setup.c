#include <assert.h>
#include <stdio.h>
#include <string.h>
#define SPRINTER_HOST_TEST 1
#define __z88dk_fastcall
#include "sprinter/setup_sprinter.c"
#include "sprinter/identity.c"
#include "spectrum/transport/mqtt_min.h"
uint8_t esx_handle, frame_counter;
uint16_t esx_count, esx_result;
uintptr_t esx_buf;
static char disk[160];
static int exists, create_error, write_error, close_error, polls, stops, notices;
static uint16_t sample, device;
static uint8_t hardware[CHOICE_COUNT];
uint8_t netchesszx_local_color, netchesszx_transport, netchesszx_session_peer_ready_state, net_send_busy;
static uint8_t link_flags, modal, sends, redraws, sent_ok;
static char sent[24], headers[3][NETCHESS_PLAYER_NAME_SIZE];
uint8_t spectrum_net_payload_flags(void) { return link_flags; }
uint8_t spectrum_gui_fileui_visible(void) { return modal; }
uint8_t sprinter_send_advisory(const char *text) {
    ++sends;
    strcpy(sent, text);
    return sent_ok;
}
void sprinter_render_player_headers(const char *const *labels) {
    unsigned i;
    ++redraws;
    for (i = 0; i < 3; ++i) strcpy(headers[i], labels[i]);
}
void esx_fopen(const char *p) { assert(strstr(p,"SHATRANJ.CFG")); esx_handle=exists; }
void esx_fcreate(const char *p) { (void)p; esx_handle=!create_error; }
void esx_fread(void) { esx_result=strlen(disk); memcpy((void *)esx_buf,disk,esx_result); }
void esx_fwrite(void) { esx_result=write_error?0:esx_count; if(!write_error) { memcpy(disk,(void *)esx_buf,esx_count); disk[esx_count]=0; exists=1; } }
uint8_t esx_fclose(void) { return close_error; }
const char *spectrum_platform_save_dir(void) { return "C:\\CHESS\\"; }
void spectrum_render_fileui_frame(void) {}
void spectrum_render_ikkle_at(const char *s) { assert(strlen(s+3)<57); }
void spectrum_gui_notify(const char *s,uint8_t e) { (void)s; (void)e; ++notices; }
uint16_t pad_read(uint16_t d) {
    uint8_t option = (uint8_t)d + (d >> 8);
    ++polls;
    device = d;
    return sample | ((uint16_t)hardware[option] << 8);
}
void pad_stop(void) { ++stops; }
static uint8_t tick(uint16_t s) {
    uint8_t key;
    sample=s; ++frame_counter;
    key=input_poll();
    sample=0;
    return key;
}

static void test_mqtt_identity_packets(void)
{
    uint8_t packet[80], flags;
    char payload[24];
    uint16_t packet_id;
    uint8_t length = spectrum_mqtt_publish(packet, sizeof(packet), 1,
                      "netchesszx/v1/TEST/b2w", "MNAME AZ", 0);

    assert(length && spectrum_mqtt_parse_publish(packet, length, payload, sizeof(payload),
           &packet_id, &flags) == 8);
    assert(!strcmp(payload, "MNAME AZ") &&
           flags == (SPECTRUM_LINK_PAYLOAD_GAME_ROUTE | SPECTRUM_LINK_PAYLOAD_FROM_BLACK));
    packet[length - 2] = 0;
    assert(spectrum_mqtt_parse_publish(packet, length, payload, sizeof(payload),
           &packet_id, &flags) < 0);
}

static void test_identity(void)
{
    static const char *const invalid[] = {
        "MNAME ", "MNAME a", "MNAME A9876543210", "MNAME  A", "MNAME A ", "MNAME A.B", "MACH NXT "
    };
    unsigned i;

    strcpy(active.name, "WWWWWWWWWW");
    sprinter_identity_reset();
    sprinter_identity_receive("MNAME EARLY");
    sprinter_identity_tick();
    assert(!sends && !redraws);
    netchesszx_session_peer_ready_state = 1u;
    netchesszx_local_color = 1u;
    net_send_busy = 1u;
    sprinter_identity_tick();
    assert(sends == 1 && !strcmp(sent, "MNAME WWWWWWWWWW"));
    sent_ok = 1u;
    sprinter_identity_tick();
    sprinter_identity_tick();
    assert(sends == 2 && !strcmp(headers[0],"White") && !strcmp(headers[1],active.name));
    sprinter_identity_receive("MACH NXT");
    sprinter_identity_receive("MNAME A");
    assert(redraws == 3 && !strcmp(headers[0], "A") && !strcmp(headers[2], "NXT"));
    sprinter_identity_receive("MNAME A");
    sprinter_identity_receive("MACH NXT");
    for (i = 0; i < sizeof(invalid) / sizeof(invalid[0]); ++i) sprinter_identity_receive(invalid[i]);
    assert(redraws == 3 && !strcmp(headers[0], "A"));
    netchesszx_session_peer_ready_state = 0;
    sprinter_identity_reset();
    assert(redraws == 4 && !strcmp(headers[0],"White") && !strcmp(headers[1],"Black") && !*headers[2]);

    netchesszx_session_peer_ready_state = 1u;
    netchesszx_transport = NETCHESSZX_TRANSPORT_MQTT;
    netchesszx_local_color = 0u;
    active.name[0] = 0;
    sprinter_identity_tick();
    assert(sends == 2 && redraws == 4);
    link_flags = SPECTRUM_LINK_PAYLOAD_GAME_ROUTE | SPECTRUM_LINK_PAYLOAD_FROM_BLACK |
                 SPECTRUM_LINK_PAYLOAD_RETAINED;
    sprinter_identity_receive("MNAME RETAINED");
    link_flags = 0;
    sprinter_identity_receive("MNAME NO_ROUTE");
    link_flags = SPECTRUM_LINK_PAYLOAD_GAME_ROUTE;
    sprinter_identity_receive("MNAME WRONG_SIDE");
    assert(redraws == 4);
    link_flags |= SPECTRUM_LINK_PAYLOAD_FROM_BLACK;
    modal = 1u;
    sprinter_identity_receive("MNAME ZX-81_2026");
    sprinter_identity_receive("MACH MAC");
    assert(redraws == 4);
    modal = 0u;
    spectrum_info_show_game();
    assert(redraws == 5 && !strcmp(headers[0],"White") &&
           !strcmp(headers[1],"ZX-81_2026") && !strcmp(headers[2],"MAC"));
    netchesszx_session_peer_ready_state = 0;
    sprinter_identity_reset();
    assert(!strcmp(headers[1],"Black"));
    puts("[OK] Direct and MQTT identity: grammar, READY, routing, redraw, retry and peer lifetime");
}

int main(void) {
    int c,s,p;
    char text[160];
    sprinter_settings expected = {0}, actual;
    strcpy(expected.name, "MW-1_23456");
    for(c=0;c<4;++c) for(s=0;s<2;++s) for(p=0;p<2;++p) {
        expected.controller=c; expected.slot=s; expected.port=p;
        settings_format(text,&expected);
        assert(settings_parse(text,&actual));
        assert(!memcmp(&actual,&expected,sizeof(actual)));
    }
    strcpy(text,"version=2\ncontroller=keyboard\nisa_slot=1\nisa_port=1\n"); assert(!settings_parse(text,&actual));
    strcpy(text,"version=1\nversion=1\ncontroller=keyboard\nisa_slot=1\nisa_port=1\n"); assert(!settings_parse(text,&actual));
    strcpy(text,"version=1\r\ncontroller=sega_lpt\r\nisa_slot=1\r\nisa_port=2\r\n");
    assert(settings_parse(text,&actual) && actual.controller==INPUT_LPT && actual.port==1 && !*actual.name);
    strcpy(text,"version=1\ncontroller=sega_lpt\nisa_slot=1\nisa_port=2\nname=broken name\n");
    assert(settings_parse(text,&actual) && actual.controller==INPUT_LPT && !*actual.name);
    setup_init(); assert(active.controller==0); tick(0xffff); assert(!polls);
    setup_open(); setup_key('>'); assert(choice==0 && available==1);
    hardware[1]=1; hardware[6]=2;
    setup_open(); setup_key('>'); assert(choice==1 && active.controller==0);
    assert(setup_key(0x8a)); setup_open(); assert(draft.controller==0);
    setup_key('>'); setup_key(0x82); assert(focus==NAME);
    setup_key(0x82); setup_key(0x82); assert(focus==APPLY); assert(setup_key(13));
    assert(active.controller==1 && !exists);
    setup_init(); assert(active.controller==0);
    setup_open(); setup_key('<'); assert(choice==6);
    setup_key(0x82); setup_key(0x82); setup_key(0x82);
    assert(focus==APPLY);
    hardware[6]=0;
    assert(!setup_key(13) && choice==0 && active.controller==0);
    hardware[6]=2;
    setup_open(); setup_key('<'); assert(choice==6);
    setup_key(0x82);
    assert(focus==NAME && !setup_key(13));
    assert(!setup_key('z') && !setup_key(0x8a) && !*draft.name);
    assert(!setup_key(13) && !setup_key('z') && !setup_key('x') && !setup_key(8));
    assert(!setup_key('8') && !setup_key('-') && !setup_key('_') && !setup_key(13));
    assert(!strcmp(draft.name, "Z8-_"));
    setup_key(0x82); assert(focus==SAVE);
    create_error=1; assert(!setup_key(13)); assert(active.controller==0);
    create_error=0; write_error=1; assert(!setup_key(13)); assert(active.controller==0);
    write_error=0; close_error=1; assert(!setup_key(13)); assert(active.controller==0);
    close_error=0; assert(setup_key(13)); assert(active.controller==3);
    setup_init(); assert(active.controller==3 && active.slot==1 && active.port==1 && !strcmp(active.name,"Z8-_"));
    assert(tick(0x0140)==0); assert(tick(0x0100)==0); /* release gate */
    assert(tick(0x0140)==32); assert(input_poll()==0); assert(device==0x0303);
    assert(tick(0x0140)==0); assert(tick(0x0100)==0);
    assert(tick(0x0110)==32); tick(0x0100);
    assert(tick(0x0120)==0x94); tick(0x0100);
    assert(tick(0x0180)==0x90); tick(0x0100);
    assert(tick(0x0101)==0x84);
    for(c=0;c<14;++c) assert(tick(0x0101)==0);
    assert(tick(0x0101)==0x84);
    hardware[6]=0;
    assert(tick(0)==0); assert(tick(0x0140)==0); tick(0x0100); assert(tick(0x0140)==32);
    setup_open(); assert(active.controller==0 && choice==0 && !strcmp(draft.name,"Z8-_"));
    strcpy(disk,"version=1\ncontroller=broken\nisa_slot=1\nisa_port=1\n"); setup_init(); assert(active.controller==0 && notices);
    test_identity();
    test_mqtt_identity_packets();
    puts("[OK] Setup persistence, modal actions, failures, selected polling and button edges");
}
