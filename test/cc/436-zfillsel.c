/* a brace init over a zeroed struct whose fields are chosen by a test: a field a select
   writes keeps its value, not the zeroing's 0, whether the other side is 0 or not */
#include <stdint.h>

struct opt { long a; void *p; long c; };
struct box { int mode; struct opt o; };
struct wide { long a, b, c, d, e, f; };
struct cfg { int w, h, lvl, pad, z; };

static volatile int vm[4] = {0, 2, 3, -2};
static volatile long vl[3] = {7, -9, 0};
static const int tab[16] = {3, 1, 4, 1, 5, 9, 2, 6, 5, 3, 5, 8, 9, 7, 9, 3};
static uint32_t h = 2166136261u;

static void mix(long long x) { h = (h ^ (uint32_t) x ^ (uint32_t) (x >> 32)) * 16777619u; }

__attribute__((noinline)) static void set(struct box *b) { b->o = (struct opt) { b->mode == 2 ? 512 : 0, 0, 0 }; }
__attribute__((noinline)) static void setr(struct box *b) { b->o = (struct opt) { 0, 0, b->mode == 2 ? 0 : 77 }; }
__attribute__((noinline)) static struct wide two(int m, long x) {
  struct wide w = { m > 0 ? x : 0, 0, m < 0 ? 0 : x, 0, m ? 5 : 0, 0 };
  return w;
}
__attribute__((noinline)) static struct wide copy(int m, long x) {
  long z = 0, y = m == 3 ? x : z;
  struct wide w = { 0, y, 0, z, 0, m ? y : z };
  return w;
}

/* a ternary laid as branches writes its register in both arms */
__attribute__((noinline)) static struct cfg conf(int l) {
  struct cfg c = { 20, 15, l < 16 ? tab[l] : 0, l < 4 ? 0 : 64, 0 };
  return c;
}

int main(void) {
  for (int i = 0; i < 4; i++) {
    struct box b = { vm[i], { 1, &b, 3 } };
    set(&b); mix(b.o.a); mix(b.o.p != 0); mix(b.o.c);
    setr(&b); mix(b.o.a); mix(b.o.c);
    for (int j = 0; j < 3; j++) {
      struct wide w = two(vm[i], vl[j]), v = copy(vm[i], vl[j]);
      mix(w.a); mix(w.b); mix(w.c); mix(w.d); mix(w.e); mix(w.f);
      mix(v.a); mix(v.b); mix(v.c); mix(v.d); mix(v.e); mix(v.f);
    }
  }
  for (int l = 0; l < 20; l += 3) {
    struct cfg c = conf(l);
    mix(c.w); mix(c.h); mix(c.lvl); mix(c.pad); mix(c.z);
  }
  return (h ^ h >> 8 ^ h >> 16) & 255;
}
