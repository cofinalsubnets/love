#pragma once
#define RB_AUTOBOOT    0x01234567
#define RB_HALT_SYSTEM 0xcdef0123
#define RB_POWER_OFF   0x4321fedc
#define RB_ENABLE_CAD  0x89abcdef
#define RB_DISABLE_CAD 0
int reboot(int);
int reboot2(char const *);   // linux's restart2, not posix
int finit_module(int, char const *, int);   // linux's, a module by its file
