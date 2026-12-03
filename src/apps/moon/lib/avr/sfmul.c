#include "sf.h"

static u32 fmul(u32 a, u32 b) {
  u32 aa = a & ABS, ba = b & ABS, s = (a ^ b) & SGN;
  if (aa > INF || ba > INF) return QNAN;
  if (aa == INF) return ba == 0 ? QNAN : s | INF;
  if (ba == INF) return aa == 0 ? QNAN : s | INF;
  if (aa == 0 || ba == 0) return s;
  i32 ea, eb;
  u32 ma = unpack(aa, &ea), mb = unpack(ba, &eb);
  u32 a1 = ma >> 12, a0 = ma & 0xfff, b1 = mb >> 12, b0 = mb & 0xfff;
  u32 mid = a1 * b0 + a0 * b1, t = a0 * b0 + ((mid & 0xfff) << 12);
  u32 lo = t & 0xffffffUL, hi = a1 * b1 + (mid >> 12) + (t >> 24);   /* hi * 2^24 + lo */
  i32 e = ea + eb - 127;
  u32 m;
  if (hi >= 0x800000UL) { m = hi << 3 | lo >> 21 | ((lo & 0x1fffffUL) != 0); e++; }
  else m = hi << 4 | lo >> 20 | ((lo & 0xfffffUL) != 0);
  return pack(s, e, m);
}

float SF(mulsf3)(float a, float b) { return bf(fmul(fb(a), fb(b))); }
