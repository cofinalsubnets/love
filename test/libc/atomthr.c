/* threads contending inside one word: neighbouring bytes and halves lose no update to each other,
 * a flag holds a plain count whole. the final values alone print, no order */
#include <pthread.h>
#include <stdatomic.h>
#include "say.h"

static struct { _Atomic unsigned char a, b; _Atomic unsigned short h; } w;
static _Atomic unsigned char m;
static _Atomic int n;
static atomic_flag held = ATOMIC_FLAG_INIT;
static int plain;

static void *bump(void *arg) {
  int k = (int) (long) arg;
  for (int i = 0; i < 20001; i++) {
    if (k & 1) w.a++; else w.b += 3;
    w.h++; n++; m ^= 1 << k;
    while (atomic_flag_test_and_set(&held));
    plain++;
    atomic_flag_clear(&held); }
  return 0; }

int main(void) {
  pthread_t t[4];
  for (long i = 0; i < 4; i++) pthread_create(&t[i], 0, bump, (void *) i);
  for (int i = 0; i < 4; i++) pthread_join(t[i], 0);
  say_n("byte a", w.a); say_n("byte b", w.b); say_n("half", w.h);
  say_n("bits", m); say_n("word", n); say_n("under the flag", plain);
  return 0; }
