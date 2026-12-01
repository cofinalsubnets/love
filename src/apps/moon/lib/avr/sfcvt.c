#include "sf.h"

static u32 fromu(u32 x, u32 s) {
  if (x == 0) return 0;
  i32 p = 31;
  while (!(x >> p & 1)) p--;
  u32 m = p > 26 ? (x >> (p - 26) | ((x << (58 - p)) != 0)) : x << (26 - p);
  return pack(s, p + 127, m);
}

/* truncation toward zero; past the range the low word of the infinite answer */
static u32 tou(u32 a) {
  i32 e = (i32)(a >> 23 & 255);
  if (e < 127) return 0;
  u32 m = (a & 0x7fffffUL) | 0x800000UL;
  i32 sh = e - 150;
  return sh >= 0 ? (sh < 32 ? m << sh : 0) : m >> -sh;
}

float SF(floatsisf)(i32 x) { return bf(x < 0 ? fromu(-(u32)x, SGN) : fromu((u32)x, 0)); }
float SF(floatunsisf)(u32 x) { return bf(fromu(x, 0)); }
i32 SF(fixsfsi)(float a) { u32 u = fb(a), m = tou(u & ABS); return (u & SGN) ? -(i32)m : (i32)m; }
u32 SF(fixunssfsi)(float a) { u32 u = fb(a); return (u & SGN) ? 0 : tou(u); }
