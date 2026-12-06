#include "df.h"

static u64 ddiv(u64 a, u64 b) {
  u64 aa = a & DABS, ba = b & DABS, s = (a ^ b) & DSGN;
  if (aa > DINF || ba > DINF) return DQNAN;
  if (aa == DINF) return ba == DINF ? DQNAN : s | DINF;
  if (ba == DINF) return s;
  if (ba == 0) return aa == 0 ? DQNAN : s | DINF;
  if (aa == 0) return s;
  i32 ea, eb;
  u64 ma = dunpack(aa, &ea), mb = dunpack(ba, &eb);
  if (ma < mb) { ma <<= 1; ea--; }
  u64 q = 0, r = ma;
  for (int i = 0; i < 56; i++) { q <<= 1; if (r >= mb) { r -= mb; q |= 1; } r <<= 1; }
  return dpack(s, ea - eb + 1023, q | (r != 0));
}

DFT DF(divdf3)(DFT a, DFT b) { return bd(ddiv(db(a), db(b))); }
