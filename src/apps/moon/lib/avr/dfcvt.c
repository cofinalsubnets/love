#include "df.h"

u32 __sfpack(u32 s, i32 e, u32 m);

static u64 dfromu(u64 x, u64 s) {
  if (x == 0) return 0;
  i32 p = 63;
  while (!(x >> p & 1)) p--;
  u64 m = p > 55 ? (x >> (p - 55) | ((x << (119 - p)) != 0)) : x << (55 - p);
  return dpack(s, p + 1023, m);
}

/* truncation toward zero; past the range the low word of the infinite answer */
static u64 dtou(u64 a) {
  i32 e = (i32)(a >> 52 & 2047);
  if (e < 1023) return 0;
  u64 m = (a & (DHID - 1)) | DHID;
  i32 sh = e - 1075;
  return sh >= 0 ? (sh < 64 ? m << sh : 0) : m >> -sh;
}

static u32 fbits(float f) { union { float f; u32 u; } x; x.f = f; return x.u; }
static float bitsf(u32 u) { union { float f; u32 u; } x; x.u = u; return x.f; }

DFT DF(floatsidf)(i32 x) { return bd(x < 0 ? dfromu(-(u32)x, DSGN) : dfromu((u32)x, 0)); }
DFT DF(floatunsidf)(u32 x) { return bd(dfromu(x, 0)); }
DFT DF(floatdidf)(i64 x) { return bd(x < 0 ? dfromu(-(u64)x, DSGN) : dfromu((u64)x, 0)); }
DFT DF(floatundidf)(u64 x) { return bd(dfromu(x, 0)); }
i32 DF(fixdfsi)(DFT a) { u64 u = db(a); u32 m = (u32)dtou(u & DABS); return (u & DSGN) ? -(i32)m : (i32)m; }
u32 DF(fixunsdfsi)(DFT a) { u64 u = db(a); return (u & DSGN) ? 0 : (u32)dtou(u); }
i64 DF(fixdfdi)(DFT a) { u64 u = db(a), m = dtou(u & DABS); return (u & DSGN) ? -(i64)m : (i64)m; }
u64 DF(fixunsdfdi)(DFT a) { u64 u = db(a); return (u & DSGN) ? 0 : dtou(u); }

/* a single widens exactly; a nan stays one, quiet */
DFT DF(extendsfdf2)(float f) {
  u32 u = fbits(f), m = u & 0x7fffffUL;
  i32 e = (i32)(u >> 23 & 255);
  u64 s = (u64)(u >> 31) << 63;
  if (e == 255) return bd(s | (m ? DQNAN : DINF));
  if (e == 0) {
    if (m == 0) return bd(s);
    e = 1;
    while (!(m & 0x800000UL)) { m <<= 1; e--; }
  }
  return bd(s | (u64)(e + 896) << 52 | (u64)(m & 0x7fffffUL) << 29);
}

/* rounded once, by the single's packer: implicit bit at 26, three guard bits */
float DF(truncdfsf2)(DFT a) {
  u64 u = db(a), aa = u & DABS;
  u32 s = (u32)(u >> 32) & 0x80000000UL;
  if (aa > DINF) return bitsf(s | 0x7fc00000UL);
  if (aa == DINF) return bitsf(s | 0x7f800000UL);
  if (aa == 0) return bitsf(s);
  i32 e;
  u64 m = dunpack(aa, &e);
  return bitsf(__sfpack(s, e - 896, (u32)(m >> 26) | ((m & 0x3ffffffUL) != 0)));
}
