/* what the thread members share: the record, and the futex words the locks sleep on */
#include "../impl.h"
#include <pthread.h>

/* a thread's record, at the top of its own stack and its thread pointer: self first, as %fs:0
 * reads it, a program's tls template copied just under it. a64's template lies above the
 * thread pointer, so there tp is a control block under the record, its first word the record.
 * linux clears tid and wakes its futex when the thread is gone, which is all a join waits
 * for; freebsd's thr_exit sets gone instead, and netbsd's _lwp_wait waits on tid */
struct __pthread { void *self; void *(*fn)(void *); void *arg; void *ret; void *map; unsigned long len; volatile int tid;
                   volatile long gone; int err, herr; volatile int detached, done; long ktid;
                   struct __pthread *rnext; char name[16]; void *tsd[128]; };
#define PtMain ((pthread_t) 1)  /* the first thread: no record, and no record sits at 1 */

#if defined(LvOsTranslate) && !defined(__ILP32__)
# define LvBsdThreads 1
#endif

/* the futex pair and the time left to an abstime, pthsync.c's */
int __fx_wait(int *w, int v, struct timespec const *rel);
void __fx_wake(int *w, int n);
int __pt_left(struct timespec const *abs, struct timespec *rel);

static inline void __pt_take(int *w) {
  if (__love_tas(w, 1) == 0) return;
  while (__love_tas(w, 2) != 0) __fx_wait(w, 2, 0); }
static inline void __pt_give(int *w) { if (__love_xchg(w, 0, __ATOMIC_RELEASE) == 2) __fx_wake(w, 1); }
