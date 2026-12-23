/* the fd limit as a program asks it: sysconf and getdtablesize answer the soft
 * RLIMIT_NOFILE, a lowered one too, and dup2 holds to it */
#include <errno.h>
#include <unistd.h>
#include <sys/resource.h>
#include "say.h"

int main(void) {
  struct rlimit l;
  if (getrlimit(RLIMIT_NOFILE, &l)) return 1;
  say_n("open max is the soft limit", sysconf(_SC_OPEN_MAX) == (long) l.rlim_cur);
  say_n("dtable size agrees", getdtablesize() == (int) l.rlim_cur);
  l.rlim_cur = 100;
  say_n("lowered", setrlimit(RLIMIT_NOFILE, &l) == 0);
  say_n("open max follows", sysconf(_SC_OPEN_MAX) == 100);
  say_n("dtable size follows", getdtablesize() == 100);
  say_n("the last fd taken", dup2(0, 99) == 99);
  errno = 0;
  say_n("none past it", dup2(0, 100) == -1 && errno == EBADF);
  return 0; }
