// src/love/pool.c -- the runtime's one thread pool: fork-join over C kernels.
//   par_run(n, fn, ctx)     fn(ctx, i) for each chunk i of 0..n-1, the caller taking chunks
//                           too; back once all are done
//   par_width(n)            the width a run of n chunks takes now, for a kernel whose chunks
//                           cost more split than whole: at 1 it runs whole instead
//   (par-width n)           the same from love, for the laws, and (par-cpus m) the rounding
//                           (module guts)
// workers run C only: no love code, no heap, no allocation. the caller sits in its nif until
// the join, so the collector cannot run and nothing moves under them. a chunk is a fixed
// piece of the work, never n / width, so the answer is the same at any width.
// the width: min(LOVE_THREADS, physical cores, chunks, cpus spare), the spare as sys/load.c
// reads it, in whole cpus. read at most every 50 ms; it drops at once and grows only when two
// reads in a row allow it, so a loaded box runs serial. LOVE_THREADS is
// read each call: 1 is off, N a cap, N! exactly N whatever the load (the laws, and the
// measure's forced widths).
// serial where there are no threads (inle, wasm, love0, a 32-bit BSD, a board), inside a
// worker, and in a fork's child until the pool is made again there.
#include "love.h"
#if PoolThreads
#include <pthread.h>
#include <signal.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#endif

// the most workers; ns between two reads of the load; the margin a spare's whole cpus are rounded
// with (thousandths: 1.98 spare is two, not one)
enum { PoolMax = 16, PoolTick = 50000000, PoolMargin = 250 };

struct pool {
 int pid, ncpu, ncore;           // the process it was made in, cpus online, physical cores
 struct load ld;
 int width, ask0, busy;          // the width the load allows, the last read's ask; a job is out
 uint64_t at;                    // when the load was last read, 0 never
#if PoolThreads
 int nw;                         // workers up
 pthread_mutex_t mu;
 pthread_cond_t go, done;
 unsigned gen;                   // the job's number: a worker waits for it to move
 int part, left;                 // workers taking part in the job, and still in it
 void (*fn)(void *, intptr_t);
 void *ctx;
 intptr_t n, next;               // the chunks, and the next one unclaimed
 pthread_t th[PoolMax];
 struct pool_w { struct pool *p; int i; } w[PoolMax];
#endif
};

static void pool_serial(intptr_t n, void (*fn)(void *, intptr_t), void *ctx) {
 for (intptr_t i = 0; i < n; i++) fn(ctx, i); }

// the whole cpus a spare of m thousandths allows: rounded down past a margin, so a box that left
// two cores idle all but a hair reads as two
static int pool_cpus(uint64_t m) { return (int) ((m + PoolMargin) / 1000); }

#if PoolThreads
static void pool_chunks(struct pool *p) {
 for (intptr_t i; (i = __atomic_fetch_add(&p->next, 1, __ATOMIC_RELAXED)) < p->n; ) p->fn(p->ctx, i); }
static void *pool_work(void *a) {
 struct pool_w *w = a;
 struct pool *p = w->p;
 unsigned seen = 0;
 for (;;) {
  pthread_mutex_lock(&p->mu);
  while (p->gen == seen) pthread_cond_wait(&p->go, &p->mu);
  seen = p->gen;
  int in = w->i < p->part;
  pthread_mutex_unlock(&p->mu);
  if (!in) continue;
  pool_chunks(p);
  pthread_mutex_lock(&p->mu);
  if (!--p->left) pthread_cond_signal(&p->done);
  pthread_mutex_unlock(&p->mu); }
 return a; }

// the pool's state as made: in a fork's child too, where no worker came along
static void pool_fresh(struct pool *p) {
 p->pid = getpid(), p->nw = 0, p->busy = 0, p->gen = 0;
 pthread_mutex_init(&p->mu, 0), pthread_cond_init(&p->go, 0), pthread_cond_init(&p->done, 0); }
#endif

#if PoolThreads
// the process's one pool, made at the first ask; NULL off linux
static struct pool the_pool;
static struct pool *pool_of(void) {
 struct pool *p = &the_pool;
 if (__love_osv < 1 || __love_osv > 5) return NULL;   // threads are clone's, thr_new's, _lwp_create's and lwp_create's
 if (!p->ncpu) {
  long c = sysconf(_SC_NPROCESSORS_ONLN);
  p->ncpu = c < 1 ? 1 : (int) c;
  p->ncore = load_cores(p->ncpu);
  load_open(&p->ld);
  p->width = 1;
  pool_fresh(p); }
 else if (p->pid != getpid()) pool_fresh(p);  // a fork's child: the workers stayed behind
 return p; }
#endif

intptr_t par_width(intptr_t n) {
#if PoolThreads
 struct pool *p = n > 1 ? pool_of() : NULL;
 if (!p || p->busy || p->ncpu < 2) return 1;
 uint64_t t = load_ns();
 int tick = !p->at || t - p->at >= PoolTick;
 char const *e = getenv("LOVE_THREADS");
 if (!e) e = "";
 char *x = 0;
 long cap = *e ? strtol(e, &x, 10) : PoolMax;
 if (cap < 2) return 1;
 if (x && *x == '!') return cap < n ? (cap < PoolMax + 1 ? cap : PoolMax + 1) : n;
 if (tick) {
  int ask = pool_cpus(load_spare(&p->ld, p->ncpu, t, p->at));
  if (ask < 1) ask = 1;
  // drop at once; grow on two reads in a row, to the lesser; the first read stands alone
  p->width = !p->at || ask < p->width ? ask : p->ask0 > p->width ? (ask < p->ask0 ? ask : p->ask0) : p->width;
  p->ask0 = ask, p->at = t; }
 intptr_t w = p->width;
 if (w > cap) w = cap;
 if (w > p->ncore) w = p->ncore;
 if (w > PoolMax + 1) w = PoolMax + 1;
 if (w > n) w = n;
 return w < 1 ? 1 : w;
#else
 (void) n;
 return 1;
#endif
}

void par_run(intptr_t n, void (*fn)(void *, intptr_t), void *ctx) {
#if PoolThreads
 intptr_t w = par_width(n);
 struct pool *p = w > 1 ? &the_pool : NULL;
 if (p && p->nw < w - 1) {                     // workers made as a width first wants them
  sigset_t all, was;                           // ..each with every signal blocked: they are the caller's
  memset(&all, 0xff, sizeof all);
  sigprocmask(SIG_BLOCK, &all, &was);
  while (p->nw < w - 1 && p->nw < PoolMax) {
   p->w[p->nw].p = p, p->w[p->nw].i = p->nw;
   if (pthread_create(p->th + p->nw, 0, pool_work, p->w + p->nw)) break;
   p->nw++; }
  sigprocmask(SIG_SETMASK, &was, 0);
  if (w > p->nw + 1) w = p->nw + 1; }
 if (w < 2) { pool_serial(n, fn, ctx); return; }
 pthread_mutex_lock(&p->mu);
 p->fn = fn, p->ctx = ctx, p->n = n, p->next = 0, p->part = (int) w - 1, p->left = (int) w - 1, p->busy = 1;
 p->gen++;
 pthread_cond_broadcast(&p->go);
 pthread_mutex_unlock(&p->mu);
 pool_chunks(p);
 pthread_mutex_lock(&p->mu);
 while (p->left) pthread_cond_wait(&p->done, &p->mu);
 p->busy = 0;
 pthread_mutex_unlock(&p->mu);
#else
 pool_serial(n, fn, ctx);
#endif
}

static lvm(lvm_par_width) {
 word const nw = Sp[0], r = putcharm(oddp(nw) ? par_width(getcharm(nw)) : 1);
 love_musttail return Answer(r); }
LvDef("par-width", par_width, 1, "guts");
// (par-cpus m) the whole cpus a spare of m thousandths allows, the rounding the width takes: the laws'
static lvm(lvm_par_cpus) {
 word const mw = Sp[0], r = putcharm(oddp(mw) && getcharm(mw) >= 0 ? pool_cpus((uint64_t) getcharm(mw)) : 0);
 love_musttail return Answer(r); }
LvDef("par-cpus", par_cpus, 1, "guts");
