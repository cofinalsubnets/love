#include "pth.h"
#include <semaphore.h>

int pthread_rwlockattr_init(pthread_rwlockattr_t *a) { a->__unused = 0; return 0; }
int pthread_rwlockattr_destroy(pthread_rwlockattr_t *a) { return 0; }
int pthread_rwlock_init(pthread_rwlock_t *l, pthread_rwlockattr_t const *a) {
  l->__lock = l->__seq = l->__readers = l->__writer = 0; return 0; }
int pthread_rwlock_destroy(pthread_rwlock_t *l) { return l->__readers || l->__writer ? EBUSY : 0; }
static int __pt_rw(pthread_rwlock_t *l, int wr, int try) {
  for (;;) {
    __pt_take(&l->__lock);
    if (!l->__writer && (!wr || !l->__readers)) {
      if (wr) l->__writer = 1; else l->__readers++;
      __pt_give(&l->__lock);
      return 0; }
    int s = l->__seq;
    __pt_give(&l->__lock);
    if (try) return EBUSY;
    __fx_wait(&l->__seq, s, 0); } }
int pthread_rwlock_rdlock(pthread_rwlock_t *l) { return __pt_rw(l, 0, 0); }
int pthread_rwlock_wrlock(pthread_rwlock_t *l) { return __pt_rw(l, 1, 0); }
int pthread_rwlock_tryrdlock(pthread_rwlock_t *l) { return __pt_rw(l, 0, 1); }
int pthread_rwlock_trywrlock(pthread_rwlock_t *l) { return __pt_rw(l, 1, 1); }
int pthread_rwlock_unlock(pthread_rwlock_t *l) {
  __pt_take(&l->__lock);
  if (l->__writer) l->__writer = 0; else if (l->__readers) l->__readers--;
  l->__seq++;
  __pt_give(&l->__lock);
  __fx_wake(&l->__seq, 0x7fffffff);
  return 0; }

/* once: 0 not yet, 1 running, 2 done; a claim that lands on a 2 puts it back. done is a
 * release, read with an acquire */
int pthread_once(pthread_once_t *o, void (*fn)(void)) {
  while (__atomic_load_n(o, __ATOMIC_ACQUIRE) != 2) {
    int was = __love_tas(o, 1);
    if (was == 0) { fn(); __love_xchg(o, 2, __ATOMIC_RELEASE); __fx_wake(o, 0x7fffffff); return 0; }
    if (was == 2) { __love_xchg(o, 2, __ATOMIC_RELEASE); __fx_wake(o, 0x7fffffff); return 0; }
    __fx_wait(o, 1, 0); }
  return 0; }

void **__pt_tsd(void);
int pthread_key_create(pthread_key_t *k, void (*dtor)(void *)) {
  __pt_take(&__love_mt.klock);
  int i = 0;
  while (i < PTHREAD_KEYS_MAX && __love_mt.key[i]) i++;
  if (i < PTHREAD_KEYS_MAX) { __love_mt.key[i] = 1; __love_mt.dtor[i] = dtor; }
  __pt_give(&__love_mt.klock);
  if (i == PTHREAD_KEYS_MAX) return EAGAIN;
  __pt_tsd()[i] = 0;
  *k = (pthread_key_t) i; return 0; }
int pthread_key_delete(pthread_key_t k) {
  if (k >= PTHREAD_KEYS_MAX || !__love_mt.key[k]) return EINVAL;
  __love_mt.key[k] = 0; __love_mt.dtor[k] = 0; return 0; }
void *pthread_getspecific(pthread_key_t k) { return k < PTHREAD_KEYS_MAX ? __pt_tsd()[k] : 0; }
int pthread_setspecific(pthread_key_t k, void const *v) {
  if (k >= PTHREAD_KEYS_MAX || !__love_mt.key[k]) return EINVAL;
  __pt_tsd()[k] = (void *) v; return 0; }

/* semaphores: __v the count, __w the sleepers. a post raises __v then reads __w, a waiter
 * raises __w then sleeps only while __v is 0: seq_cst both, so one sees the other's store */
int sem_init(sem_t *s, int shared, unsigned v) {
  if (shared) { errno = ENOSYS; return -1; }          /* the futex ops are private */
  if (v > INT_MAX) { errno = EINVAL; return -1; }
  s->__v = (int) v; s->__w = 0; return 0; }
int sem_destroy(sem_t *s) { return 0; }
int sem_post(sem_t *s) {
  __love_fadd(&s->__v, 1, __ATOMIC_SEQ_CST);
  if (__atomic_load_n(&s->__w, __ATOMIC_SEQ_CST)) __fx_wake(&s->__v, 1);
  return 0; }
static int __sem_take(sem_t *s) {
  int v = __atomic_load_n(&s->__v, __ATOMIC_ACQUIRE);
  while (v > 0)
    if (__love_cas(&s->__v, &v, v - 1, __ATOMIC_ACQUIRE)) return 1;
  return 0; }
int sem_trywait(sem_t *s) { if (__sem_take(s)) return 0; errno = EAGAIN; return -1; }
static int __sem_wait(sem_t *s, struct timespec const *abs) {
  for (;;) {
    if (__sem_take(s)) return 0;
    struct timespec rel;
    if (abs && !__pt_left(abs, &rel)) { errno = ETIMEDOUT; return -1; }
    __love_fadd(&s->__w, 1, __ATOMIC_SEQ_CST);
    int r = __fx_wait(&s->__v, 0, abs ? &rel : 0);
    __love_fadd(&s->__w, -1, __ATOMIC_SEQ_CST);
    if (r == -EINTR) { errno = EINTR; return -1; } } }
int sem_wait(sem_t *s) { return __sem_wait(s, 0); }
int sem_timedwait(sem_t *s, struct timespec const *abs) {
  if (abs->tv_nsec < 0 || abs->tv_nsec >= 1000000000L) { errno = EINVAL; return -1; }
  return __sem_wait(s, abs); }
int sem_getvalue(sem_t *s, int *v) { *v = __atomic_load_n(&s->__v, __ATOMIC_ACQUIRE); return 0; }

/* a barrier: the n-th arrival opens a new generation and answers SERIAL; the rest wait on
 * the generation word until it moves */
int pthread_barrier_init(pthread_barrier_t *b, pthread_barrierattr_t const *a, unsigned n) {
  if (!n) return EINVAL;
  b->__lock = 0, b->__seq = 0, b->__n = n, b->__in = 0;
  return 0; }
int pthread_barrier_destroy(pthread_barrier_t *b) { return 0; }
int pthread_barrier_wait(pthread_barrier_t *b) {
  __pt_take(&b->__lock);
  int seq = b->__seq;
  if (++b->__in == b->__n) {
    b->__in = 0;
    __love_fadd(&b->__seq, 1, __ATOMIC_RELEASE);
    __pt_give(&b->__lock);
    __fx_wake(&b->__seq, 0x7fffffff);
    return PTHREAD_BARRIER_SERIAL_THREAD; }
  __pt_give(&b->__lock);
  while (__atomic_load_n(&b->__seq, __ATOMIC_ACQUIRE) == seq) __fx_wait(&b->__seq, seq, 0);
  return 0; }

/* spinlocks: an exchange to take, a load to spin on, a release store to give */
int pthread_spin_init(pthread_spinlock_t *s, int sh) { *s = 0; return 0; }
int pthread_spin_destroy(pthread_spinlock_t *s) { return 0; }
int pthread_spin_lock(pthread_spinlock_t *s) {
  while (__love_xchg(s, 1, __ATOMIC_ACQUIRE))
    while (__atomic_load_n(s, __ATOMIC_RELAXED)) ;
  return 0; }
int pthread_spin_trylock(pthread_spinlock_t *s) { return __love_xchg(s, 1, __ATOMIC_ACQUIRE) ? EBUSY : 0; }
int pthread_spin_unlock(pthread_spinlock_t *s) { __atomic_store_n(s, 0, __ATOMIC_RELEASE); return 0; }
