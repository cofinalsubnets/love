#include "df.h"

static u64 dadd(u64 a, u64 b) {
  u64 aa = a & DABS, ba = b & DABS;
  if (aa > DINF || ba > DINF) return DQNAN;
  if (aa == DINF) return (ba == DINF && ((a ^ b) & DSGN)) ? DQNAN : a;
  if (ba == DINF) return b;
  if (aa == 0) return ba == 0 ? (a & b) : b;
  if (ba == 0) return a;
  if (aa < ba) { u64 t = a; a = b; b = t; t = aa; aa = ba; ba = t; }
  i32 ea, eb;
  u64 ma = dunpack(aa, &ea) << 3, mb = dunpack(ba, &eb) << 3;
  i32 d = ea - eb;
  if (d) mb = d < 64 ? (mb >> d | ((mb << (64 - d)) != 0)) : 1;
  u64 s = a & DSGN;
  if ((a ^ b) & DSGN) {
    ma -= mb;
    if (ma == 0) return 0;
    while (ma < DHID << 3) { ma <<= 1; ea--; }
  } else {
    ma += mb;
    if (ma >= DHID << 4) { ma = ma >> 1 | (ma & 1); ea++; }
  }
  return dpack(s, ea, ma);
}

DFT DF(adddf3)(DFT a, DFT b) { return bd(dadd(db(a), db(b))); }
DFT DF(subdf3)(DFT a, DFT b) { return bd(dadd(db(a), db(b) ^ DSGN)); }
