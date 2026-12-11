/* globals read and written in place: bytes signed and not, words, struct fields past the
   first, a static counter, a volatile, and a global whose address escapes */
#include <stdint.h>

uint8_t c8 = 200;
int8_t s8 = -5;
uint16_t w16 = 40000;
int16_t i16 = -300;
uint32_t l32 = 70000;
struct { uint8_t a; uint16_t b; int8_t c; } st = {1, 513, -7};
uint8_t arr[5] = {9, 8, 7, 6, 5};
static uint8_t ticks;
static volatile uint8_t vport;
static uint16_t h;

static void mix(uint16_t x) { h = (uint16_t) ((h ^ x) * 31u + (x >> 9)); }

__attribute__((noinline)) static void tick(void) { ticks++; }
__attribute__((noinline)) static int rds(void) { return s8; }
__attribute__((noinline)) static unsigned rdc(void) { return c8; }
__attribute__((noinline)) static int rdsc(void) { return st.c; }
__attribute__((noinline)) static uint16_t rdb(void) { return st.b; }
__attribute__((noinline)) static void wrf(uint8_t a, uint16_t b, int8_t c) { st.a = a; st.b = b; st.c = c; }
__attribute__((noinline)) static void bump(void) { w16 += 7; i16 -= 3; }
__attribute__((noinline)) static uint8_t mid(void) { return arr[3]; }
__attribute__((noinline)) static void put3(uint8_t v) { arr[3] = v; arr[4] = v + 1; }
__attribute__((noinline)) static uint8_t *esc(void) { return &arr[1]; }

int main(void) {
  for (int i = 0; i < 9; i++) {
    tick(); bump();
    mix(rds()); mix(rdc()); mix(rdsc()); mix(rdb()); mix(mid());
    mix(w16); mix((uint16_t) i16); mix(ticks);
    wrf((uint8_t) (i * 37), (uint16_t) (i * 1000 + 3), (int8_t) (i * 30 - 100));
    put3((uint8_t) (i * 50));
    c8 = (uint8_t) (c8 + 13); s8 = (int8_t) (s8 - 17);
    vport = (uint8_t) i; mix(vport);
    *esc() += 1;
    l32 += st.b;
  }
  mix(arr[0]); mix(arr[1]); mix(arr[2]); mix(arr[4]); mix(st.a);
  mix((uint16_t) l32); mix((uint16_t) (l32 >> 16));
  return (h ^ h >> 8) & 255;
}
