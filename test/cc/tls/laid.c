/* mooncc's thread-locals under reads.c, in the first thread and a second */
#include <pthread.h>
_Thread_local int laid = 11;
_Thread_local long pad[3];
_Thread_local int laidz;
int their_get(void), *their_at(void);
void their_set(int);
static void *run(void *v) {
  if (their_get() != 1100 || their_at() != &laidz) return (void *) 1;
  their_set(5);
  return (void *) (long) (laid != 5 || laidz != 6 || their_get() != 506); }
int main(void) {
  pthread_t t;
  void *r;
  if (run(0)) return 1;
  if (pthread_create(&t, 0, run, 0)) return 2;
  pthread_join(t, &r);
  return r ? 3 : laid != 5 ? 4 : 0; }
