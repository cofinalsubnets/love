/* avr's long long to and from float, the bodies avr-hw's members call under libgcc's names. a
 * long long is two longs, low first; a float rides r25:r22. each L_ block is its own member */
/* each keeps every register but its answer, as the helpers promise their callers */
#define KEEP __attribute__((preserve_all))
#include "sf.h"

typedef struct { u32 lo, hi; } u64;

KEEP u32 __c_dfromu(u64 x, u32 s);
KEEP u64 __c_dtou(u32 a);

#if defined L_floatdisf || defined L_fixsfdi
static u64 neg(u64 a) { u64 r; r.lo = -a.lo; r.hi = -a.hi - (a.lo != 0); return r; }
#endif

#ifdef L_dfromu
KEEP u32 __c_dfromu(u64 x, u32 s) {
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
#endif

#ifdef L_dtou
/* truncation toward zero; past the range the low words of the infinite answer */
KEEP u64 __c_dtou(u32 a) {
  u64 r = { 0, 0 };
  i32 e = (i32)(a >> 23 & 255) - 150;
  u32 m = (a & 0x7fffffUL) | 0x800000UL;
  if (e + 150 < 127 || e >= 64) return r;
  if (e < 0) r.lo = m >> -e;
  else if (e < 32) { r.lo = m << e; r.hi = e > 8 ? m >> (32 - e) : 0; }
  else r.hi = m << (e - 32);
  return r;
}
#endif

#ifdef L_floatdisf
KEEP float __c_floatdisf(u64 x) { return (i32) x.hi < 0 ? bf(__c_dfromu(neg(x), SGN)) : bf(__c_dfromu(x, 0)); }
#endif
#ifdef L_floatundisf
KEEP float __c_floatundisf(u64 x) { return bf(__c_dfromu(x, 0)); }
#endif
#ifdef L_fixsfdi
KEEP u64 __c_fixsfdi(float a) { u32 u = fb(a); u64 m = __c_dtou(u & ABS); return (u & SGN) ? neg(m) : m; }
#endif
#ifdef L_fixunssfdi
KEEP u64 __c_fixunssfdi(float a) { u32 u = fb(a); u64 z = { 0, 0 }; return (u & SGN) ? z : __c_dtou(u); }
#endif
