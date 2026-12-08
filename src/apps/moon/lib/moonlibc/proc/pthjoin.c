#include "pth.h"

int pthread_join(pthread_t t, void **ret) {
  if (t == PtMain || t == pthread_self()) return EDEADLK;
  struct __pthread *d = (struct __pthread *) t;
  if (d->detached) return EINVAL;
#ifdef LvBsdThreads
  if (__love_osv == 2)                          /* _umtx_op WAIT on the long thr_exit sets */
    while (!d->gone) fb6(454, (long) &d->gone, 2, 0, 0, 0, 0);
  else if (__love_osv == 3)                     /* _lwp_wait: until the lwp is gone */
    while (fb2(312, d->tid, 0) == -EINTR) ;
  else if (__love_osv == 5)                     /* umtx_sleep on extexit's word, a 10 ms look */
    while (!d->gone) fb3(469, (long) &d->gone, 0, 10000);
  else
#endif
  for (int tid; (tid = d->tid) != 0; )
    sc4(NR_futex, (long) &d->tid, 0, tid, 0);   /* FUTEX_WAIT while it still reads tid */
  if (ret) *ret = d->ret;
  munmap(d->map, (long) d->len);
  return 0; }

/* a signal at one thread: linux's tgkill by its clone tid, freebsd's thr_kill, netbsd's
 * _lwp_kill (the first thread is lwp 1) */
int pthread_kill(pthread_t t, int s) {
  if (s < 0 || s > 64) return EINVAL;
  struct __pthread *d = t == PtMain ? 0 : (struct __pthread *) t;
  long r;
#ifdef LvBsdThreads
  if (__love_osv == 2) r = fb2(433, d ? d->ktid : __love_mt.mktid, __love_sigfb(s));
  else if (__love_osv == 3) r = fb2(318, d ? d->tid : 1, __love_sigfb(s));
  else if (__love_osv == 5) r = fb3(497, getpid(), d ? d->tid : __love_mt.mktid, __love_sigfb(s));   /* lwp_kill */
  else
#endif
  {
    int tid = d ? d->tid : getpid();
    if (!tid) return ESRCH;
    r = sc3(NR_tgkill, getpid(), tid, s); }
  return r < 0 ? (int) -r : 0; }

/* a thread's name, 15 bytes and a nul: linux's prctl for the caller, else its comm file;
 * freebsd's thr_set_name and netbsd's _lwp_setname, the record keeping a copy to read */
int pthread_setname_np(pthread_t t, char const *nm) {
  size_t n = strlen(nm);
  if (n > 15) return ERANGE;
  struct __pthread *d = t == PtMain ? 0 : (struct __pthread *) t;
  if (d) memcpy(d->name, nm, n + 1);
  long r = 0;
#ifdef LvBsdThreads
  if (__love_osv == 2) r = fb2(464, d ? d->ktid : __love_mt.mktid, (long) nm);
  else if (__love_osv == 3) r = fb2(323, d ? d->tid : 1, (long) nm);
  else if (__love_osv == 5) r = fb2(542, d ? d->tid : __love_mt.mktid, (long) nm);   /* lwp_setname */
  else
#endif
  if (t == pthread_self()) r = sc2(NR_prctl, 15, (long) nm);   /* PR_SET_NAME */
  else {
    char p[64];
    snprintf(p, sizeof p, "/proc/self/task/%d/comm", d ? d->tid : getpid());
    int fd = open(p, O_WRONLY | O_CLOEXEC);
    if (fd < 0) return errno;
    r = write(fd, nm, n) < 0 ? -errno : 0;
    close(fd); }
  return r < 0 ? (int) -r : 0; }
int pthread_getname_np(pthread_t t, char *b, size_t n) {
  if (n < 16) return ERANGE;
  struct __pthread *d = t == PtMain ? 0 : (struct __pthread *) t;
#ifdef LvBsdThreads
  if (__love_osv == 3) { long r = fb3(324, d ? d->tid : 1, (long) b, (long) n); return r < 0 ? (int) -r : 0; }
  if (__love_osv == 2 || __love_osv == 5) { strcpy(b, d ? d->name : ""); return 0; }
#endif
  if (t == pthread_self()) { long r = sc2(NR_prctl, 16, (long) b); return r < 0 ? (int) -r : 0; }   /* PR_GET_NAME */
  char p[64];
  snprintf(p, sizeof p, "/proc/self/task/%d/comm", d ? d->tid : getpid());
  int fd = open(p, O_RDONLY | O_CLOEXEC);
  if (fd < 0) return errno;
  long k = read(fd, b, n - 1);
  close(fd);
  if (k < 0) return errno;
  while (k > 0 && b[k - 1] == '\n') k--;
  b[k] = 0;
  return 0; }
