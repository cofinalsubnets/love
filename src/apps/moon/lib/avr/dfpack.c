#include "df.h"

/* m: implicit bit at 55 when normal, three guard bits under; the value m * 2^(e - 1078) */
u64 __dfpack(u64 s, i32 e, u64 m) {
  if (e < 1) {
    i32 sh = 1 - e;
    m = sh < 64 ? (m >> sh | ((m << (64 - sh)) != 0)) : (m != 0);
    e = 1;
  }
  unsigned r = (unsigned)m & 7;
  m >>= 3;
  if (r > 4 || (r == 4 && (m & 1))) m++;
  if (m >= DHID << 1) { m >>= 1; e++; }
  if (m < DHID) e = 0;
  if (e >= 2047) return s | DINF;
  return s | (u64)e << 52 | (m & (DHID - 1));
}

/* a finite nonzero magnitude's significand with its implicit bit at 52, and its exponent */
u64 __dfunpack(u64 a, i32 *e) {
  i32 x = (i32)(a >> 52 & 2047);
  u64 m = a & (DHID - 1);
  if (x) m |= DHID;
  else { x = 1; while (!(m & DHID)) { m <<= 1; x--; } }
  *e = x;
  return m;
}
