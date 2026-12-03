/* avr's long long to and from float, the bodies avrdi.o calls under libgcc's names. a long
 * long is two longs, low first; a float rides r25:r22 */
#include "sf.h"

typedef struct { u32 lo, hi; } u64;

static u32 fromu(u64 x, u32 s) {
  if (!(x.lo | x.hi)) return 0;
  if (!x.hi) { i32 p = 31; while (!(x.lo >> p & 1)) p--;
               return pack(s, p + 127, p > 26 ? (x.lo >> (p - 26) | ((x.lo << (58 - p)) != 0)) : x.lo << (26 - p)); }
  i32 p = 31;
  while (!(x.hi >> p & 1)) p--;
  /* the top 27 bits from bit p + 32 down, the rest sticky */
  u32 m = p >= 26 ? (x.hi >> (p - 26) | (p > 26 && (x.hi << (58 - p)) != 0) | (x.lo != 0))
                  : (x.hi << (26 - p) | x.lo >> (p + 6) | ((x.lo << (26 - p)) != 0));
  return pack(s, p + 159, m);
}

/* truncation toward zero; past the range the low words of the infinite answer */
static u64 tou(u32 a) {
  u64 r = { 0, 0 };
  i32 e = (i32)(a >> 23 & 255) - 150;
  u32 m = (a & 0x7fffffUL) | 0x800000UL;
  if (e + 150 < 127 || e >= 64) return r;
  if (e < 0) r.lo = m >> -e;
  else if (e < 32) { r.lo = m << e; r.hi = e > 8 ? m >> (32 - e) : 0; }
  else r.hi = m << (e - 32);
  return r;
}

static u64 neg(u64 a) { u64 r; r.lo = -a.lo; r.hi = -a.hi - (a.lo != 0); return r; }

float __c_floatdisf(u64 x) { return (i32) x.hi < 0 ? bf(fromu(neg(x), SGN)) : bf(fromu(x, 0)); }
float __c_floatundisf(u64 x) { return bf(fromu(x, 0)); }
u64 __c_fixsfdi(float a) { u32 u = fb(a); u64 m = tou(u & ABS); return (u & SGN) ? neg(m) : m; }
u64 __c_fixunssfdi(float a) { u32 u = fb(a); u64 z = { 0, 0 }; return (u & SGN) ? z : tou(u); }
