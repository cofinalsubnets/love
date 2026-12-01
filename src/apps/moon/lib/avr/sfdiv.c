#include "sf.h"

static u32 fdiv(u32 a, u32 b) {
  u32 aa = a & ABS, ba = b & ABS, s = (a ^ b) & SGN;
  if (aa > INF || ba > INF) return QNAN;
  if (aa == INF) return ba == INF ? QNAN : s | INF;
  if (ba == INF) return s;
  if (ba == 0) return aa == 0 ? QNAN : s | INF;
  if (aa == 0) return s;
  i32 ea, eb;
  u32 ma = unpack(aa, &ea), mb = unpack(ba, &eb);
  if (ma < mb) { ma <<= 1; ea--; }
  u32 q = 0, r = ma;
  for (int i = 0; i < 27; i++) { q <<= 1; if (r >= mb) { r -= mb; q |= 1; } r <<= 1; }
  return pack(s, ea - eb + 127, q | (r != 0));
}

float SF(divsf3)(float a, float b) { return bf(fdiv(fb(a), fb(b))); }
