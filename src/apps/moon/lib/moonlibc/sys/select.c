#include "../impl.h"

/* pselect6, as arm64 and riscv have no select. linux's 6th arg is a {set, size} pair,
 * a BSD's a bare sigset pointer */
int select(int n, fd_set *r, fd_set *w, fd_set *e, struct timeval *tv) {
  struct timespec ts, *tp = 0;
  long sm[2];
  if (tv) { ts.tv_sec = tv->tv_sec; ts.tv_nsec = tv->tv_usec * 1000; tp = &ts; }
  sm[0] = 0; sm[1] = 8;
  if (__love_osv >= 2)
    return (int) er(sc6(NR_pselect6, n, (long) r, (long) w, (long) e, (long) tp, 0));
  return (int) er(sc6(NR_pselect6, n, (long) r, (long) w, (long) e, (long) tp, (long) sm)); }

/* ..and with a mask held for the wait: linux's {set, size} pair, a BSD's own set. the span is
 * copied, as the kernel may write it back */
int pselect(int n, fd_set *r, fd_set *w, fd_set *e, struct timespec const *ts, sigset_t const *m) {
  struct timespec t, *tp = 0;
  if (ts) t = *ts, tp = &t;
  if (__love_osv >= 2) {
    unsigned long bs[2] = {0, 0};
    if (m) bs[0] = __love_maskfb((unsigned long) m->__v[0]);
    return (int) er(sc6(NR_pselect6, n, (long) r, (long) w, (long) e, (long) tp, m ? (long) bs : 0)); }
  unsigned long ks[LvSigsz / sizeof(long)] = {0};
  long sm[2];
  if (m) __love_ksig(ks, m);
  sm[0] = (long) ks; sm[1] = LvSigsz;
  return (int) er(sc6(NR_pselect6, n, (long) r, (long) w, (long) e, (long) tp, m ? (long) sm : 0)); }
