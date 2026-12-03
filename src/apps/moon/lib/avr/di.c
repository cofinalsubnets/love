/* avr's long long helpers, the bodies avrdi.o calls under libgcc's names: a long long as two
 * longs, low first, which avr-gcc passes and answers in the same registers. a shift's count in r16 */
typedef struct { unsigned long lo, hi; } u64;

static u64 shl(u64 a, unsigned char n) {
  n &= 63;
  if (n >= 32) { a.hi = a.lo << (n - 32); a.lo = 0; }
  else if (n) { a.hi = a.hi << n | a.lo >> (32 - n); a.lo <<= n; }
  return a;
}

static u64 shr(u64 a, unsigned char n, int sg) {
  unsigned long s = sg && (long) a.hi < 0 ? 0xffffffffUL : 0;
  n &= 63;
  if (n >= 32) { a.lo = sg ? (unsigned long) ((long) a.hi >> (n - 32)) : a.hi >> (n - 32); a.hi = s; }
  else if (n) { a.lo = a.lo >> n | a.hi << (32 - n); a.hi = sg ? (unsigned long) ((long) a.hi >> n) : a.hi >> n; }
  return a;
}

static u64 add(u64 a, u64 b) { u64 r; r.lo = a.lo + b.lo; r.hi = a.hi + b.hi + (r.lo < a.lo); return r; }
static u64 sub(u64 a, u64 b) { u64 r; r.lo = a.lo - b.lo; r.hi = a.hi - b.hi - (a.lo < b.lo); return r; }
static u64 neg(u64 a) { u64 z = { 0, 0 }; return sub(z, a); }
static int ge(u64 a, u64 b) { return a.hi != b.hi ? a.hi > b.hi : a.lo >= b.lo; }
static int sgn(u64 a) { return (long) a.hi < 0; }

u64 __c_ashldi3(u64 a, unsigned char n) { return shl(a, n); }
u64 __c_lshrdi3(u64 a, unsigned char n) { return shr(a, n, 0); }
u64 __c_ashrdi3(u64 a, unsigned char n) { return shr(a, n, 1); }

u64 __c_muldi3(u64 a, u64 b) {
  u64 p = { 0, 0 };
  while (b.lo | b.hi) {
    if (b.lo & 1) p = add(p, a);
    a = shl(a, 1); b = shr(b, 1, 0);
  }
  return p;
}

static u64 udm(u64 a, u64 b, u64 *r) {
  u64 q = { 0, 0 }, m = { 0, 0 };
  for (int i = 63; i >= 0; i--) {
    m = shl(m, 1); m.lo |= shr(a, i, 0).lo & 1;
    q = shl(q, 1);
    if (ge(m, b)) { m = sub(m, b); q.lo |= 1; }
  }
  *r = m;
  return q;
}

u64 __c_udivdi3(u64 a, u64 b) { u64 r; return udm(a, b, &r); }
u64 __c_umoddi3(u64 a, u64 b) { u64 r; udm(a, b, &r); return r; }

u64 __c_divdi3(u64 a, u64 b) {
  u64 r, q = udm(sgn(a) ? neg(a) : a, sgn(b) ? neg(b) : b, &r);
  return sgn(a) != sgn(b) ? neg(q) : q;
}

u64 __c_moddi3(u64 a, u64 b) {
  u64 r;
  udm(sgn(a) ? neg(a) : a, sgn(b) ? neg(b) : b, &r);
  return sgn(a) ? neg(r) : r;
}

u64 __c_umulsidi3(unsigned long a, unsigned long b) { u64 x = { a, 0 }, y = { b, 0 }; return __c_muldi3(x, y); }
u64 __c_mulsidi3(long a, long b) {
  u64 x = { a, a < 0 ? 0xffffffffUL : 0 }, y = { b, b < 0 ? 0xffffffffUL : 0 };
  return __c_muldi3(x, y);
}
