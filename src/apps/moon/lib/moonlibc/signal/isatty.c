#include "../impl.h"

/* freebsd's termios is 44 bytes; 0 means a tty answered */
int isatty(int fd) {
  if (__love_osv >= 2) {
    char t[44];
    return fb3(NR_fb_ioctl, fd, 0x402c7413L, (long) t) == 0; }   /* TIOCGETA */
  struct termios t;
  return sc3(NR_ioctl, fd, (long) LvTCGETS, (long) &t) == 0; }
