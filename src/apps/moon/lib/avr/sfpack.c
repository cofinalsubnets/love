#include "sf.h"

/* m: implicit bit at 26 when normal, three guard bits under; the value m * 2^(e - 153) */
u32 __sfpack(u32 s, i32 e, u32 m) {
  if (e < 1) {
    i32 sh = 1 - e;
    m = sh < 32 ? (m >> sh | ((m << (32 - sh)) != 0)) : (m != 0);
    e = 1;
  }
  u32 r = m & 7;
  m >>= 3;
  if (r > 4 || (r == 4 && (m & 1))) m++;
  if (m >= 0x1000000UL) { m >>= 1; e++; }
  if (m < 0x800000UL) e = 0;
  if (e >= 255) return s | INF;
  return s | (u32)e << 23 | (m & 0x7fffffUL);
}

/* a finite nonzero magnitude's significand with its implicit bit at 23, and its exponent */
u32 __sfunpack(u32 a, i32 *e) {
  i32 x = (i32)(a >> 23 & 255);
  u32 m = a & 0x7fffffUL;
  if (x) m |= 0x800000UL;
  else { x = 1; while (!(m & 0x800000UL)) { m <<= 1; x--; } }
  *e = x;
  return m;
}
