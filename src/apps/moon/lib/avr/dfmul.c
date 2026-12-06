#include "df.h"

static u64 dmul(u64 a, u64 b) {
  u64 aa = a & DABS, ba = b & DABS, s = (a ^ b) & DSGN;
  if (aa > DINF || ba > DINF) return DQNAN;
  if (aa == DINF) return ba == 0 ? DQNAN : s | DINF;
  if (ba == DINF) return aa == 0 ? DQNAN : s | DINF;
  if (aa == 0 || ba == 0) return s;
  i32 ea, eb;
  u64 ma = dunpack(aa, &ea), mb = dunpack(ba, &eb);
  u64 a1 = ma >> 32, a0 = ma & 0xffffffffUL, b1 = mb >> 32, b0 = mb & 0xffffffffUL;
  u64 lo = a0 * b0, mid = a0 * b1 + a1 * b0, hi = a1 * b1 + (mid >> 32), t = lo + (mid << 32);
  if (t < lo) hi++;
  lo = t;                                               /* the product hi * 2^64 + lo, under 2^106 */
  i32 e = ea + eb - 1023, sh = 49;
  if (hi >> 41) { sh = 50; e++; }
  u64 m = hi << (64 - sh) | lo >> sh | ((lo << (64 - sh)) != 0);
  return dpack(s, e, m);
}

DFT DF(muldf3)(DFT a, DFT b) { return bd(dmul(db(a), db(b))); }
