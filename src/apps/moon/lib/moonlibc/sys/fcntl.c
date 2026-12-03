#include "../impl.h"

int fcntl(int fd, int cmd, ...) {
  va_list ap; va_start(ap, cmd);
  long arg = va_arg(ap, long);
  va_end(ap);
  if (__love_osv >= 2) {
    /* DUPFD..SETFL share numbers, the status flags translate; the lock trio is fb 11-13,
     * nb 7-9, on a {start len pid type whence} record that freebsd extends by sysid */
    int nb = __love_osv >= 3;             /* macos and dragonfly take netbsd's numbers and record */
    if (cmd == F_SETFL) arg = __love_ofb(arg);
    else if (cmd == F_DUPFD_CLOEXEC) cmd = __love_osv == 4 ? 67 : __love_osv == 3 ? 12 : 17;
    else if (cmd == F_GETLK || cmd == F_SETLK || cmd == F_SETLKW) {
      struct flock *l = (struct flock *) arg;
      struct { long start, len; int pid; short type, whence; int sysid; } kf;
      kf.start = l->l_start; kf.len = l->l_len; kf.pid = l->l_pid;
      kf.type = (short) (l->l_type == F_RDLCK ? 1 : l->l_type == F_WRLCK ? 3 : 2);
      kf.whence = l->l_whence; kf.sysid = 0;
      long r = er(sc3(NR_fcntl, fd, cmd + (nb ? 2 : 6), (long) &kf));
      if (r >= 0 && cmd == F_GETLK) {
        l->l_start = kf.start; l->l_len = kf.len; l->l_pid = kf.pid;
        l->l_whence = kf.whence;
        l->l_type = (short) (kf.type == 1 ? F_RDLCK : kf.type == 3 ? F_WRLCK : F_UNLCK); }
      return (int) r; }
    long r = er(sc3(NR_fcntl, fd, cmd, arg));
    if (r >= 0 && cmd == F_GETFL) r = __love_ocan(r);
    return (int) r; }
#if defined(__ILP32__) && !defined(__mips__)     /* mips's are the 64-bit ones already */
  if (cmd == F_GETLK || cmd == F_SETLK || cmd == F_SETLKW) cmd += 7;   /* F_GETLK64 12, F_SETLK64 13, F_SETLKW64 14 */
#endif
  return (int) er(sc3(NR_fcntl, fd, cmd, arg)); }
