/* the long long multiplies __builtin_mul_overflow calls on avr: *r the product modulo 2^64,
   answering whether it did not fit */
typedef unsigned long long u64; typedef long long i64; typedef unsigned long u32;

int __umulovdi(u64 a, u64 b, u64 *r) {
  u32 ah = a >> 32, bh = b >> 32;
  u64 x, lo;
  *r = a * b;
  if (ah && bh) return 1;
  x = (u64) (ah | bh) * (u32) (ah ? b : a);   /* the one cross term, below 2^64 */
  lo = (u64) (u32) a * (u32) b;
  return x >> 32 || (x << 32) + lo < lo;
}

/* u: whether it fits an unsigned long long rather than a long long */
int __mulovdi(i64 a, i64 b, i64 *r, int u) {
  u64 p, m = (u64) 1 << 63;
  int neg = (a < 0) != (b < 0), o = __umulovdi(a < 0 ? -(u64) a : a, b < 0 ? -(u64) b : b, &p);
  *r = neg ? -p : p;
  return o || (u ? neg && p : p > (neg ? m : m - 1));
}
