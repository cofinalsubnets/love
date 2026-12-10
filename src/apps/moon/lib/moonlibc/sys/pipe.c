#include "../impl.h"

int pipe(int *fds) {
#ifdef LvDfly
  if (__love_osv == 5) return pipe2(fds, 0);
#endif
  return (int) er(sc2(NR_pipe2, (long) fds, 0)); }
