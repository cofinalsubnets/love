/* past a chip's room: -DFLASH a load past its flash, -DRAM a .bss past its RAM; the link refuses */
#ifdef FLASH
char fill[33000] = {1};
#else
char fill[3000];
#endif
int main(void) { return fill[0]; }
