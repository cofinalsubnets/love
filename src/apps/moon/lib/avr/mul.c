/* avr's widening multiplies, the bodies avrmul.o calls under gcc's names: a short by a
 * short, or by a long, answered in r25:r22. a short by a short is laid by hand: moon lays
 * (long) a * b as the call to these */
/* each keeps every register but its answer, as the helpers promise their callers */
#define KEEP __attribute__((preserve_all))
static unsigned long umul(unsigned a, unsigned b) {
  unsigned long p = 0, x = a;
  while (b) { if (b & 1) p += x; x <<= 1; b >>= 1; }
  return p;
}
/* a negative operand reads 2^16 high as unsigned: take the other operand back off at bit 16 */
KEEP unsigned long __c_umulhisi3(unsigned a, unsigned b) { return umul(a, b); }
KEEP long __c_mulhisi3(int a, int b) {
  return umul(a, b) - (a < 0 ? (unsigned long) (unsigned) b << 16 : 0) - (b < 0 ? (unsigned long) (unsigned) a << 16 : 0);
}
KEEP long __c_usmulhisi3(unsigned a, int b) { return umul(a, b) - (b < 0 ? (unsigned long) a << 16 : 0); }
KEEP unsigned long __c_muluhisi3(unsigned a, unsigned long b) { return a * b; }
KEEP long __c_mulshisi3(int a, long b) { return a * b; }
