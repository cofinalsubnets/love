/* avr's integer helpers, the bodies: answers by struct return in r25:r18. the names libgcc's
 * callers call are avrhw.o's, each a jmp to its body here */
/* each keeps every register but its answer, as the helpers promise their callers */
#define KEEP __attribute__((preserve_all))
struct qr16 { int q, r; };
struct qr16u { unsigned q, r; };
struct qr32 { long q, r; };
struct qr32u { unsigned long q, r; };

static unsigned long udm(unsigned long a, unsigned long b, unsigned long *r) {
  unsigned long q = 0, m = 0;
  for (int i = 31; i >= 0; i--) { m = m << 1 | (a >> i & 1); if (m >= b) { m -= b; q |= 1UL << i; } }
  *r = m;
  return q;
}

KEEP struct qr16u __c_udivmodhi4(unsigned a, unsigned b) {
  unsigned long r; struct qr16u x;
  x.q = udm(a, b, &r); x.r = r;
  return x;
}

KEEP struct qr16 __c_divmodhi4(int a, int b) {
  unsigned long r; unsigned ua = a < 0 ? -(unsigned) a : a, ub = b < 0 ? -(unsigned) b : b;
  unsigned q = udm(ua, ub, &r); struct qr16 x;
  x.q = (a < 0) != (b < 0) ? -(int) q : (int) q; x.r = a < 0 ? -(int) r : (int) r;
  return x;
}

KEEP struct qr32u __c_udivmodsi4(unsigned long a, unsigned long b) {
  struct qr32u x;
  x.q = udm(a, b, &x.r);
  return x;
}

KEEP struct qr32 __c_divmodsi4(long a, long b) {
  unsigned long r, ua = a < 0 ? -(unsigned long) a : a, ub = b < 0 ? -(unsigned long) b : b;
  unsigned long q = udm(ua, ub, &r); struct qr32 x;
  x.q = (a < 0) != (b < 0) ? -(long) q : (long) q; x.r = a < 0 ? -(long) r : (long) r;
  return x;
}

KEEP unsigned long __c_mulsi3(unsigned long a, unsigned long b) {
  unsigned long p = 0;
  while (b) { if (b & 1) p += a; a <<= 1; b >>= 1; }
  return p;
}
