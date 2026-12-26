/* so.c's program: three threads, each a line; the two threads' first, then main's */
#include <pthread.h>
#include <stdio.h>
struct s { char c; long v[4]; double d; };
_Thread_local int theirs = 3;
_Thread_local long theirarr[4] = {10, 20, 30, 40};
extern _Thread_local int shown;
extern _Thread_local struct s st;
int *addr(void), *addrs(void); long at(int); int bump(int), args(int); double mixed(double, int);
int pick(int), max(void), aligned(void), once(void), swap(int); unsigned long far(void); char low(void);
static void run(int k, char *b) {
  int n = 0;
  n += sprintf(b + n, "%d ", bump(k));
  n += sprintf(b + n, "%d ", bump(k + 1));
  n += sprintf(b + n, "%d %ld %ld ", args(k), at(1), at(3));
  n += sprintf(b + n, "%g %d %d %d ", mixed(1.5, k), pick(0), pick(1), max());
  n += sprintf(b + n, "%d %d %d %d ", aligned(), once(), *addr(), *addrs() == shown && addrs() == &shown);
  n += sprintf(b + n, "%d ", swap(2));
  n += sprintf(b + n, "%d %ld %lu %d %g", theirs, theirarr[2], far(), low(), st.d + st.v[2]);
}
static void *th(void *p) { char *b = p; run(b[0], b); return addr(); }
int main(void) {
  static char b[3][400];
  pthread_t t[2]; void *r[2];
  b[0][0] = 5; b[1][0] = 9; 
  for (int i = 0; i < 2; i++) pthread_create(&t[i], 0, th, b[i]);
  run(2, b[2]);
  for (int i = 0; i < 2; i++) pthread_join(t[i], &r[i]);
  for (int i = 0; i < 3; i++) puts(b[i]);
  return r[0] == (void *)addr();
}
