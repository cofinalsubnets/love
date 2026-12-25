/* mooncc's own thread-locals: file bytes, zeros, a wide alignment, a struct, an array, a block
 * static, statics of one name in two functions, an extern of the next file's, each thread fresh */
#include <pthread.h>

struct pt { char c; long l; short s[3]; };
_Thread_local int a = 7;
static __thread long z;
__thread struct pt p = { 1, 2, { 3, 4, 5 } };
static _Thread_local char wide[40] __attribute__((aligned(64)));
_Thread_local double d = 1.5;
_Thread_local int arr[4] = { 1, 2, 3, 4 };
_Thread_local const int k = 9;
extern _Thread_local int far, farz;
int *far_addr(void);
int plain = 100;

static int next(void) { static _Thread_local int n = 40; return ++n; }
static int other(void) { static __thread int n; n += 3; return n; }
static int *where(int i) { return &arr[i]; }

/* 0 when a fresh thread's copies all read as laid, else which one did not */
static int fresh(void) {
  extern _Thread_local int far;
  if (a != 7 || z != 0) return 1;
  if (p.c != 1 || p.l != 2 || p.s[2] != 5) return 2;
  if ((unsigned long) wide % 64) return 3;
  for (int i = 0; i < 40; i++) if (wide[i]) return 4;
  if (d != 1.5 || k != 9) return 5;
  if (arr[0] + arr[3] != 5) return 6;
  if (far != 11 || farz != 0) return 7;
  if (far_addr() != &far) return 8;
  a += 1, z -= 5, p.s[1] = 77, p.l *= 3, wide[39] = 1, d *= 2, *where(2) = 50, far++, farz--;
  struct pt q = p, *r = &p;
  r->c = 9;
  if (q.s[1] != 77 || q.l != 6 || q.c != 1 || p.c != 9) return 9;
  if (next() != 41 || next() != 42 || other() != 3 || other() != 6) return 10;
  int s = 0;
  for (int *e = arr; e < arr + 4; e++) s += *e;
  if (s != 57 || a != 8 || z != -5 || d != 3.0 || far != 12 || farz != -1) return 11;
  if (sizeof wide != 40 || sizeof p != sizeof(struct pt) || _Alignof(struct pt) != sizeof(long)) return 12;
  __atomic_fetch_add(&plain, 1, __ATOMIC_SEQ_CST);
  return 0; }

static void *run(void *v) { *(int **) v = &a; return (void *) (long) fresh(); }

int main(void) {
  int *at[4];
  pthread_t t[4];
  void *r;
  int m = fresh();
  if (m) return m;
#ifdef TlsAlone                      /* a kernel moonlibc starts no thread on */
  return a == 8 && plain == 101 ? 0 : 22;
#endif
  for (int i = 0; i < 4; i++) if (pthread_create(&t[i], 0, run, &at[i])) return 20;
  for (int i = 0; i < 4; i++) { pthread_join(t[i], &r); if (r) return 30 + (int) (long) r; }
  for (int i = 0; i < 4; i++) if (at[i] == &a) return 21;
  return a == 8 && plain == 105 ? 0 : 22; }
