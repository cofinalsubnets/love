/* C11's threads.h: a mutex keeps a count whole, a condition carries a baton, once runs once, a
 * key is each thread's own and is destroyed at exit, a timed wait times out. sums and names of
 * answers only, so both libcs print the same */
#include <threads.h>
#include <errno.h>
#include "say.h"

static char const *ans(int r) {
  return r == thrd_success ? "success" : r == thrd_busy ? "busy" : r == thrd_nomem ? "nomem"
       : r == thrd_timedout ? "timedout" : r == thrd_error ? "error" : "?"; }

static mtx_t mu, rm, tm;
static long count;
static int bump(void *arg) {
  for (int i = 0; i < 20000; i++) { mtx_lock(&mu); count++; mtx_unlock(&mu); }
  return (int) (long) arg; }

static thread_local int own = 5;
static int owner(void *arg) { for (int i = 0; i < 100; i++) own += (int) (long) arg; return own; }

static cnd_t cv;
static int turn;
static int pass(void *arg) {
  int me = (int) (long) arg;
  for (int i = 0; i < 300; i++) {
    mtx_lock(&mu);
    while (turn % 3 != me) cnd_wait(&cv, &mu);
    turn++;
    cnd_broadcast(&cv);
    mtx_unlock(&mu); }
  thrd_exit(me - 7); }

static once_flag flag = ONCE_FLAG_INIT;
static int onces;
static void init(void) { onces++; }
static int oncer(void *arg) { call_once(&flag, init); return 0; }

static tss_t key;
static long dsum;
static void dtor(void *v) { mtx_lock(&mu); dsum += (long) v; mtx_unlock(&mu); }
static int keep(void *arg) {
  int before = tss_get(key) == 0;
  return tss_set(key, arg) == thrd_success && before && tss_get(key) == arg; }

static int trier(void *m) { int r = mtx_trylock(m); if (r == thrd_success) mtx_unlock(m); return r; }
static struct timespec soon(void) {
  struct timespec t;
  timespec_get(&t, TIME_UTC);
  if ((t.tv_nsec += 20000000) >= 1000000000) t.tv_sec++, t.tv_nsec -= 1000000000;
  return t; }
static int timer(void *m) { struct timespec t = soon(); return mtx_timedlock(m, &t); }

static thrd_t self;
static int same(void *arg) { return thrd_equal(self, thrd_current()) != 0; }

int main(void) {
  thrd_t t[8];
  int r = 0, sum = 0;
  say_s("mtx.init", ans(mtx_init(&mu, mtx_plain)));
  say_s("mtx.init.recursive", ans(mtx_init(&rm, mtx_plain | mtx_recursive)));
  say_s("mtx.init.timed", ans(mtx_init(&tm, mtx_timed)));

  for (int i = 0; i < 8; i++) say_s("create", ans(thrd_create(&t[i], bump, (void *) (long) (i - 3))));
  for (int i = 0; i < 8; i++) { thrd_join(t[i], &r); say_n("join", r); }
  say_n("count", count);

  for (int i = 0; i < 4; i++) thrd_create(&t[i], owner, (void *) (long) i);
  for (int i = 0; i < 4; i++) { thrd_join(t[i], &r); say_n("own", r); }
  say_n("own.main", own);

  say_s("cnd.init", ans(cnd_init(&cv)));
  for (int i = 0; i < 3; i++) thrd_create(&t[i], pass, (void *) (long) i);
  for (int i = 0; i < 3; i++) { say_s("join", ans(thrd_join(t[i], &r))); say_n("exit", r); }
  say_n("turn", turn);
  { struct timespec w = soon();
    mtx_lock(&mu);
    int c;
    while ((c = cnd_timedwait(&cv, &mu, &w)) == thrd_success) ;
    say_s("cnd.timedwait", ans(c));
    mtx_unlock(&mu); }

  for (int i = 0; i < 8; i++) thrd_create(&t[i], oncer, 0);
  for (int i = 0; i < 8; i++) thrd_join(t[i], 0);
  say_n("onces", onces);

  say_s("tss.create", ans(tss_create(&key, dtor)));
  for (int i = 0; i < 4; i++) thrd_create(&t[i], keep, (void *) (long) (i + 1));
  for (int i = 0; i < 4; i++) thrd_join(t[i], &r), sum += r;
  say_n("tss.kept", sum); say_n("tss.dtor", dsum); say_n("tss.main", tss_get(key) == 0);
  tss_delete(key);

  mtx_lock(&mu); mtx_lock(&tm); mtx_lock(&rm);
  say_s("recursive.again", ans(mtx_lock(&rm)));
  thrd_create(&t[0], trier, &mu); thrd_join(t[0], &r); say_s("trylock.held", ans(r));
  thrd_create(&t[0], timer, &tm); thrd_join(t[0], &r); say_s("timedlock.held", ans(r));
  mtx_unlock(&rm);
  thrd_create(&t[0], trier, &rm); thrd_join(t[0], &r); say_s("recursive.held.once", ans(r));
  mtx_unlock(&rm);
  thrd_create(&t[0], trier, &rm); thrd_join(t[0], &r); say_s("recursive.free", ans(r));
  mtx_unlock(&mu); mtx_unlock(&tm);
  thrd_create(&t[0], trier, &mu); thrd_join(t[0], &r); say_s("trylock.free", ans(r));

  self = thrd_current();
  say_n("equal", thrd_equal(self, self) != 0);
  thrd_create(&t[0], same, 0); thrd_join(t[0], &r); say_n("equal.other", r);
  say_s("detach", ans((thrd_create(&t[0], oncer, 0), thrd_detach(t[0]))));
  thrd_yield();
  { struct timespec a, b, d = { 0, 2000000 };
    say_n("get", timespec_get(&a, TIME_UTC) == TIME_UTC); say_n("get.bad", timespec_get(&b, 99));
    say_n("sleep", thrd_sleep(&d, 0));
    timespec_get(&b, TIME_UTC);
    say_n("slept", b.tv_sec > a.tv_sec || b.tv_nsec - a.tv_nsec >= 2000000);
    d.tv_nsec = -1; say_n("sleep.bad", thrd_sleep(&d, 0) < -1); }
  cnd_destroy(&cv); mtx_destroy(&mu); mtx_destroy(&rm); mtx_destroy(&tm);
  return 0; }
