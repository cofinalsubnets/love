#include "pth.h"
#include <sched.h>
#include <threads.h>

/* threads.h over the pthread members: each type is its pthread twin under its own name */
_Static_assert(sizeof(mtx_t) == sizeof(pthread_mutex_t), "mtx_t is pthread_mutex_t");
_Static_assert(sizeof(cnd_t) == sizeof(pthread_cond_t), "cnd_t is pthread_cond_t");
_Static_assert(sizeof(once_flag) == sizeof(pthread_once_t), "once_flag is pthread_once_t");
#define Mu(m) ((pthread_mutex_t *) (m))
#define Cv(c) ((pthread_cond_t *) (c))

static int __th_ans(int r) {
  return r == 0 ? thrd_success : r == EBUSY ? thrd_busy : r == ENOMEM ? thrd_nomem
       : r == ETIMEDOUT ? thrd_timedout : thrd_error; }

/* the start answers an int, so the thread runs it through a shim of the pthread shape */
struct __thrd { thrd_start_t fn; void *arg; };
static void *__th_start(void *v) {
  struct __thrd s = *(struct __thrd *) v;
  free(v);
  return (void *) (long) s.fn(s.arg); }
int thrd_create(thrd_t *t, thrd_start_t fn, void *arg) {
  struct __thrd *s = malloc(sizeof *s);
  if (!s) return thrd_nomem;
  s->fn = fn, s->arg = arg;
  int r = pthread_create(t, 0, __th_start, s);
  if (r) free(s);
  return __th_ans(r); }
int thrd_join(thrd_t t, int *ret) {
  void *v;
  int r = pthread_join(t, &v);
  if (!r && ret) *ret = (int) (long) v;
  return __th_ans(r); }
int thrd_detach(thrd_t t) { return __th_ans(pthread_detach(t)); }
int thrd_equal(thrd_t a, thrd_t b) { return a == b; }
thrd_t thrd_current(void) { return pthread_self(); }
void thrd_yield(void) { sched_yield(); }
void thrd_exit(int r) { pthread_exit((void *) (long) r); }
/* -1 a signal cut it short, -2 any other failure */
int thrd_sleep(struct timespec const *d, struct timespec *left) {
  return nanosleep(d, left) == 0 ? 0 : errno == EINTR ? -1 : -2; }

int mtx_init(mtx_t *m, int type) {
  if (type & ~(mtx_recursive | mtx_timed)) return thrd_error;
  pthread_mutexattr_t a = { type & mtx_recursive ? PTHREAD_MUTEX_RECURSIVE : PTHREAD_MUTEX_NORMAL };
  return __th_ans(pthread_mutex_init(Mu(m), &a)); }
void mtx_destroy(mtx_t *m) { pthread_mutex_destroy(Mu(m)); }
int mtx_lock(mtx_t *m) { return __th_ans(pthread_mutex_lock(Mu(m))); }
int mtx_trylock(mtx_t *m) { return __th_ans(pthread_mutex_trylock(Mu(m))); }
int mtx_timedlock(mtx_t *m, struct timespec const *abs) { return __th_ans(pthread_mutex_timedlock(Mu(m), abs)); }
int mtx_unlock(mtx_t *m) { return __th_ans(pthread_mutex_unlock(Mu(m))); }

int cnd_init(cnd_t *c) { return __th_ans(pthread_cond_init(Cv(c), 0)); }
void cnd_destroy(cnd_t *c) { pthread_cond_destroy(Cv(c)); }
int cnd_signal(cnd_t *c) { return __th_ans(pthread_cond_signal(Cv(c))); }
int cnd_broadcast(cnd_t *c) { return __th_ans(pthread_cond_broadcast(Cv(c))); }
int cnd_wait(cnd_t *c, mtx_t *m) { return __th_ans(pthread_cond_wait(Cv(c), Mu(m))); }
int cnd_timedwait(cnd_t *c, mtx_t *m, struct timespec const *abs) {
  return __th_ans(pthread_cond_timedwait(Cv(c), Mu(m), abs)); }

int tss_create(tss_t *k, tss_dtor_t d) { return __th_ans(pthread_key_create(k, d)); }
void tss_delete(tss_t k) { pthread_key_delete(k); }
void *tss_get(tss_t k) { return pthread_getspecific(k); }
int tss_set(tss_t k, void *v) { return __th_ans(pthread_setspecific(k, v)); }
void call_once(once_flag *o, void (*fn)(void)) { pthread_once(&o->__once, fn); }
