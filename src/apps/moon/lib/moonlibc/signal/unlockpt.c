#include "../impl.h"

int unlockpt(int fd) {
  if (__love_osv >= 2) { return 0; }               /* the BSDs unlock at open */
  int z = 0; return ioctl(fd, LvTIOCSPTLCK, &z); }
