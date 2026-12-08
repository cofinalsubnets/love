/* avr's long long helpers, the bodies avr-hw's members call under libgcc's names: a long long as
 * two longs, low first, which avr-gcc passes and answers in the same registers; a shift's count in
 * r16. each L_ block is its own member, so a link pulls only what it calls */
/* each keeps every register but its answer, as the helpers promise their callers */
#define KEEP __attribute__((preserve_all))
typedef struct { unsigned long lo, hi; } u64;

KEEP u64 __c_muldi3(u64 a, u64 b);
KEEP u64 __c_udmdi(u64 a, u64 b, u64 *r);

#if defined L_divdi3 || defined L_moddi3
static u64 neg(u64 a) { u64 r; r.lo = -a.lo; r.hi = -a.hi - (a.lo != 0); return r; }
static int sgn(u64 a) { return (long) a.hi < 0; }
#endif

#ifdef L_ashldi3
KEEP u64 __c_ashldi3(u64 a, unsigned char n) {
  n &= 63;
  if (n >= 32) { a.hi = a.lo << (n - 32); a.lo = 0; }
  else if (n) { a.hi = a.hi << n | a.lo >> (32 - n); a.lo <<= n; }
  return a;
}
#endif

#ifdef L_lshrdi3
KEEP u64 __c_lshrdi3(u64 a, unsigned char n) {
  n &= 63;
  if (n >= 32) { a.lo = a.hi >> (n - 32); a.hi = 0; }
  else if (n) { a.lo = a.lo >> n | a.hi << (32 - n); a.hi >>= n; }
  return a;
}
#endif

#ifdef L_ashrdi3
KEEP u64 __c_ashrdi3(u64 a, unsigned char n) {
  n &= 63;
  if (n >= 32) { a.lo = (unsigned long) ((long) a.hi >> (n - 32)); a.hi = (unsigned long) ((long) a.hi >> 31); }
  else if (n) { a.lo = a.lo >> n | a.hi << (32 - n); a.hi = (unsigned long) ((long) a.hi >> n); }
  return a;
}
#endif

#ifdef L_muldi3
KEEP u64 __c_muldi3(u64 a, u64 b) {
  u64 p = { 0, 0 };
  while (b.lo | b.hi) {
    if (b.lo & 1) { unsigned long l = p.lo + a.lo; p.hi += a.hi + (l < p.lo); p.lo = l; }
    a.hi = a.hi << 1 | a.lo >> 31; a.lo <<= 1;
    b.lo = b.lo >> 1 | b.hi << 31; b.hi >>= 1;
  }
  return p;
}
#endif

#ifdef L_umulsidi3
KEEP u64 __c_umulsidi3(unsigned long a, unsigned long b) { u64 x = { a, 0 }, y = { b, 0 }; return __c_muldi3(x, y); }
#endif

#ifdef L_mulsidi3
KEEP u64 __c_mulsidi3(long a, long b) {
  u64 x = { a, a < 0 ? 0xffffffffUL : 0 }, y = { b, b < 0 ? 0xffffffffUL : 0 };
  return __c_muldi3(x, y);
}
#endif

#ifdef L_udmdi
/* the quotient a bit at a time from the top, the remainder in *r: the divides' shared body */
KEEP u64 __c_udmdi(u64 a, u64 b, u64 *r) {
  u64 q = { 0, 0 }, m = { 0, 0 };
  for (int i = 63; i >= 0; i--) {
    m.hi = m.hi << 1 | m.lo >> 31; m.lo = m.lo << 1 | ((i >= 32 ? a.hi >> (i - 32) : a.lo >> i) & 1);
    q.hi = q.hi << 1 | q.lo >> 31; q.lo <<= 1;
    if (m.hi != b.hi ? m.hi > b.hi : m.lo >= b.lo) { m.hi -= b.hi + (m.lo < b.lo); m.lo -= b.lo; q.lo |= 1; }
  }
  *r = m;
  return q;
}
#endif

#ifdef L_udivdi3
KEEP u64 __c_udivdi3(u64 a, u64 b) { u64 r; return __c_udmdi(a, b, &r); }
#endif

#ifdef L_umoddi3
KEEP u64 __c_umoddi3(u64 a, u64 b) { u64 r; __c_udmdi(a, b, &r); return r; }
#endif

#ifdef L_divdi3
KEEP u64 __c_divdi3(u64 a, u64 b) {
  u64 r, q = __c_udmdi(sgn(a) ? neg(a) : a, sgn(b) ? neg(b) : b, &r);
  return sgn(a) != sgn(b) ? neg(q) : q;
}
#endif

#ifdef L_moddi3
KEEP u64 __c_moddi3(u64 a, u64 b) {
  u64 r;
  __c_udmdi(sgn(a) ? neg(a) : a, sgn(b) ? neg(b) : b, &r);
  return sgn(a) ? neg(r) : r;
}
#endif
