#pragma once
/* C11's threads, over the pthread members; the values are glibc's. no thread_local: mooncc lays
 * a _Thread_local as one plain object, so the word refuses here rather than share it */
#include <time.h>
typedef unsigned long thrd_t;
typedef struct { int __lock, __kind, __count; unsigned long __owner; } mtx_t;
typedef struct { int __seq; } cnd_t;
typedef unsigned int tss_t;
typedef struct { int __once; } once_flag;
typedef int (*thrd_start_t)(void *);
typedef void (*tss_dtor_t)(void *);
enum { thrd_success, thrd_busy, thrd_error, thrd_nomem, thrd_timedout };
enum { mtx_plain, mtx_recursive, mtx_timed };
#define ONCE_FLAG_INIT { 0 }
#define TSS_DTOR_ITERATIONS 4
int thrd_create(thrd_t *, thrd_start_t, void *), thrd_join(thrd_t, int *), thrd_detach(thrd_t),
    thrd_equal(thrd_t, thrd_t), thrd_sleep(struct timespec const *, struct timespec *);
thrd_t thrd_current(void);
void thrd_yield(void);
void thrd_exit(int) __attribute__((noreturn));
int mtx_init(mtx_t *, int), mtx_lock(mtx_t *), mtx_trylock(mtx_t *),
    mtx_timedlock(mtx_t *, struct timespec const *), mtx_unlock(mtx_t *);
void mtx_destroy(mtx_t *);
int cnd_init(cnd_t *), cnd_signal(cnd_t *), cnd_broadcast(cnd_t *), cnd_wait(cnd_t *, mtx_t *),
    cnd_timedwait(cnd_t *, mtx_t *, struct timespec const *);
void cnd_destroy(cnd_t *);
int tss_create(tss_t *, tss_dtor_t), tss_set(tss_t, void *);
void *tss_get(tss_t);
void tss_delete(tss_t);
void call_once(once_flag *, void (*)(void));
