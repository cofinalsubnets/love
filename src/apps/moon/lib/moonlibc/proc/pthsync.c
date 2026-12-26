#include "pth.h"

/* a mutex word is 0 free, 1 held, 2 held maybe with waiters; only exchange moves it, so an
 * unlock that takes back a 2 wakes one. the unlock releases, or on arm64 and riscv the
 * holder's writes land after the next holder reads */
#define FxWait 128
#define FxWake 129
/* netbsd's __futex speaks linux's (os.c's row); freebsd's word is _umtx_op's private
 * WAIT_UINT and WAKE, its timeout the size of a timespec and then the timespec */
int __fx_wait(int *w, int v, struct timespec const *rel) {
  if (__love_osv == 2) return (int) fb6(454, (long) w, 15, v, rel ? (long) sizeof *rel : 0, (long) rel, 0);
  if (__love_osv == 5) {                        /* dragonfly's umtx_sleep: microseconds, 0 forever */
    long us = rel ? rel->tv_sec * 1000000L + rel->tv_nsec / 1000 + 1 : 0;
    long r = fb3(469, (long) w, v, us > 1000000000L ? 1000000000L : us);
    return (int) (r == -EAGAIN ? -ETIMEDOUT : r == -EBUSY ? -EAGAIN : r); }
  return (int) sc4(NR_futex, (long) w, FxWait, v, (long) rel); }
void __fx_wake(int *w, int n) {
  if (__love_osv == 2) fb6(454, (long) w, 16, n, 0, 0, 0);
  else if (__love_osv == 5) fb2(470, (long) w, n);   /* umtx_wakeup */
  else sc4(NR_futex, (long) w, FxWake, n, 0); }

/* abstime (CLOCK_REALTIME) as the time left, or 0 when it has passed */
int __pt_left(struct timespec const *abs, struct timespec *rel) {
  struct timespec now;
  clock_gettime(CLOCK_REALTIME, &now);
  rel->tv_sec = abs->tv_sec - now.tv_sec;
  rel->tv_nsec = abs->tv_nsec - now.tv_nsec;
  if (rel->tv_nsec < 0) { rel->tv_nsec += 1000000000L; rel->tv_sec--; }
  return rel->tv_sec >= 0; }

static int __pt_taketill(int *w, struct timespec const *abs) {
  if (__love_tas(w, 1) == 0) return 0;
  struct timespec rel;
  while (__love_tas(w, 2) != 0) {
    if (!__pt_left(abs, &rel)) return ETIMEDOUT;
    __fx_wait(w, 2, &rel); }
  return 0; }

int pthread_mutexattr_init(pthread_mutexattr_t *a) { a->__kind = PTHREAD_MUTEX_DEFAULT; return 0; }
int pthread_mutexattr_destroy(pthread_mutexattr_t *a) { return 0; }
int pthread_mutexattr_settype(pthread_mutexattr_t *a, int k) {
  if (k < PTHREAD_MUTEX_NORMAL || k > PTHREAD_MUTEX_ERRORCHECK) return EINVAL;
  a->__kind = k; return 0; }
int pthread_mutexattr_gettype(pthread_mutexattr_t const *a, int *k) { *k = a->__kind; return 0; }

int pthread_mutex_init(pthread_mutex_t *m, pthread_mutexattr_t const *a) {
  m->__lock = 0; m->__count = 0; m->__owner = 0; m->__kind = a ? a->__kind : PTHREAD_MUTEX_DEFAULT;
  return 0; }
int pthread_mutex_destroy(pthread_mutex_t *m) { return m->__lock ? EBUSY : 0; }

static int __pt_mine(pthread_mutex_t *m) {
  if (m->__kind == PTHREAD_MUTEX_NORMAL || m->__owner != pthread_self()) return -1;
  if (m->__kind == PTHREAD_MUTEX_ERRORCHECK) return EDEADLK;
  m->__count++; return 0; }
static int __pt_got(pthread_mutex_t *m) {
  if (m->__kind != PTHREAD_MUTEX_NORMAL) { m->__owner = pthread_self(); m->__count = 1; }
  return 0; }
int pthread_mutex_lock(pthread_mutex_t *m) {
  int r = __pt_mine(m);
  if (r >= 0) return r;
  __pt_take(&m->__lock);
  return __pt_got(m); }
int pthread_mutex_timedlock(pthread_mutex_t *m, struct timespec const *abs) {
  int r = __pt_mine(m);
  if (r >= 0) return r;
  if ((r = __pt_taketill(&m->__lock, abs))) return r;
  return __pt_got(m); }
int pthread_mutex_trylock(pthread_mutex_t *m) {
  int r = __pt_mine(m);
  if (r >= 0) return r == EDEADLK ? EBUSY : r;
  if (m->__lock || __love_tas(&m->__lock, 2) != 0) return EBUSY;
  return __pt_got(m); }
int pthread_mutex_unlock(pthread_mutex_t *m) {
  if (m->__kind != PTHREAD_MUTEX_NORMAL) {
    if (m->__owner != pthread_self() || !m->__count) return EPERM;
    if (--m->__count) return 0;
    m->__owner = 0; }
  __pt_give(&m->__lock);
  return 0; }

/* a condition is a sequence word that a signal moves; waking early is allowed. a signal may
 * come without the mutex, so the add is atomic: a torn one could lay an old value back */
int pthread_condattr_init(pthread_condattr_t *a) { a->__unused = 0; return 0; }
int pthread_condattr_destroy(pthread_condattr_t *a) { return 0; }
int pthread_cond_init(pthread_cond_t *c, pthread_condattr_t const *a) { c->__seq = 0; return 0; }
int pthread_cond_destroy(pthread_cond_t *c) { return 0; }
static int __pt_cwait(pthread_cond_t *c, pthread_mutex_t *m, struct timespec const *abs) {
  int s = c->__seq, kind = m->__kind, n = m->__count, r = 0;
  if (kind != PTHREAD_MUTEX_NORMAL && m->__owner != pthread_self()) return EPERM;
  m->__count = 0; m->__owner = 0;
  __pt_give(&m->__lock);
  struct timespec rel;
  if (!abs) __fx_wait(&c->__seq, s, 0);
  else if (!__pt_left(abs, &rel) || __fx_wait(&c->__seq, s, &rel) == -ETIMEDOUT) r = ETIMEDOUT;
  while (__love_tas(&m->__lock, 2) != 0) __fx_wait(&m->__lock, 2, 0);   /* others may wait on it now */
  if (kind != PTHREAD_MUTEX_NORMAL) { m->__owner = pthread_self(); m->__count = n; }
  return r; }
int pthread_cond_wait(pthread_cond_t *c, pthread_mutex_t *m) { return __pt_cwait(c, m, 0); }
int pthread_cond_timedwait(pthread_cond_t *c, pthread_mutex_t *m, struct timespec const *abs) { return __pt_cwait(c, m, abs); }
int pthread_cond_signal(pthread_cond_t *c) { __love_fadd(&c->__seq, 1, __ATOMIC_SEQ_CST); __fx_wake(&c->__seq, 1); return 0; }
int pthread_cond_broadcast(pthread_cond_t *c) { __love_fadd(&c->__seq, 1, __ATOMIC_SEQ_CST); __fx_wake(&c->__seq, 0x7fffffff); return 0; }
