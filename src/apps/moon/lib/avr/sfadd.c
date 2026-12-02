#include "sf.h"

static u32 fadd(u32 a, u32 b) {
  u32 aa = a & ABS, ba = b & ABS;
  if (aa > INF || ba > INF) return QNAN;
  if (aa == INF) return (ba == INF && ((a ^ b) & SGN)) ? QNAN : a;
  if (ba == INF) return b;
  if (aa == 0) return ba == 0 ? (a & b) : b;
  if (ba == 0) return a;
  if (aa < ba) { u32 t = a; a = b; b = t; t = aa; aa = ba; ba = t; }
  i32 ea, eb;
  u32 ma = unpack(aa, &ea) << 3, mb = unpack(ba, &eb) << 3;
  i32 d = ea - eb;
  if (d) mb = d < 32 ? (mb >> d | ((mb << (32 - d)) != 0)) : 1;
  u32 s = a & SGN;
  if ((a ^ b) & SGN) {
    ma -= mb;
    if (ma == 0) return 0;
    while (ma < 0x4000000UL) { ma <<= 1; ea--; }
  } else {
    ma += mb;
    if (ma >= 0x8000000UL) { ma = ma >> 1 | (ma & 1); ea++; }
  }
  return pack(s, ea, ma);
}

float SF(addsf3)(float a, float b) { return bf(fadd(fb(a), fb(b))); }
float SF(subsf3)(float a, float b) { return bf(fadd(fb(a), fb(b) ^ SGN)); }
