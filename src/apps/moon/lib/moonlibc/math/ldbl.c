/* src/apps/moon/lib/moonlibc/math/ldbl.c -- long double's own words: the class, the sign, the
 * exponent, the neighbours and strtold's rounding. where long double is binary128 (a64, rv64,
 * wasm) or x87's (x64, i386) they read the bits, QP of significand; where it is double they are
 * double's */
#include "../impl.h"
#include <math.h>
#include <limits.h>
#include <stdint.h>

#if __LDBL_MANT_DIG__ == 113 || __LDBL_MANT_DIG__ == 64
#define QP __LDBL_MANT_DIG__
typedef struct { uint64_t hi, lo; } q2;
/* the format: x as its sign, biased exponent and significand (the leading bit in place where
 * the exponent is nonzero), and back; qnz the bits that make an all-ones exponent a nan */
#if QP == 113
union qu { long double f; struct { uint64_t lo, hi; } w; };
#define QFRAC 0x0000ffffffffffffull
static q2 qsplit(long double x, int *neg, int *be) {
  union qu u; u.f = x;
  *neg = (int) (u.w.hi >> 63); *be = (int) (u.w.hi >> 48 & 0x7fff);
  q2 m = { (u.w.hi & QFRAC) | (*be ? QFRAC + 1 : 0), u.w.lo }; return m; }
static long double qmake(int neg, int be, q2 m) {
  union qu u; u.w.hi = (uint64_t) neg << 63 | (uint64_t) be << 48 | (m.hi & QFRAC); u.w.lo = m.lo; return u.f; }
static int qnz(q2 m) { return (m.hi & QFRAC) || m.lo; }
#else
union qu { long double f; struct { uint64_t m; uint16_t se; } w; };
static q2 qsplit(long double x, int *neg, int *be) {
  union qu u; u.f = x;
  *neg = u.w.se >> 15; *be = u.w.se & 0x7fff;
  q2 m = { 0, u.w.m }; return m; }
static long double qmake(int neg, int be, q2 m) {
  union qu u; u.w.m = m.lo; u.w.se = (uint16_t) (neg << 15 | be); return u.f; }
static int qnz(q2 m) { return (m.lo << 1) != 0; }
#endif
static long double qzero(int neg) { q2 z = { 0, 0 }; return qmake(neg, 0, z); }
static long double qinf(int neg) { q2 i = { 0, QP == 64 ? 1ull << 63 : 0 }; return qmake(neg, 0x7fff, i); }
static q2 qshl(q2 a, int n) {
  if (!n) return a;
  if (n >= 128) { q2 z = { 0, 0 }; return z; }
  if (n >= 64) { q2 r = { a.lo << (n - 64), 0 }; return r; }
  q2 r = { a.hi << n | a.lo >> (64 - n), a.lo << n }; return r; }
static q2 qshr(q2 a, int n) {
  if (!n) return a;
  if (n >= 128) { q2 z = { 0, 0 }; return z; }
  if (n >= 64) { q2 r = { 0, a.hi >> (n - 64) }; return r; }
  q2 r = { a.hi >> n, a.lo >> n | a.hi << (64 - n) }; return r; }
static int qtop(q2 a) {                          /* the highest set bit's index, -1 for zero */
  int b = 127;
  if (!a.hi && !a.lo) return -1;
  while (!(qshr(a, b).lo & 1)) b--;
  return b; }
/* m (a significand of at most 128 bits) times 2^e, rounded once to nearest, ties to even, past
 * the top an infinity and below the least subnormal a zero; m's lost low part is sticky's too */
static long double qpack(int neg, q2 m, int e, int sticky) {
  int top = qtop(m);
  if (top < 0) return qzero(neg);
  int E = top + e;                               /* the leading bit's place */
  if (E > 16383) return qinf(neg);
  int drop = top - (QP - 1), sub = E < -16382;
  if (sub) drop += -16382 - E;
  q2 sig;
  if (drop > 0) {
    if (drop > QP + 5) drop = QP + 5;            /* m sits under half the least bit */
    sig = qshr(m, drop);
    q2 lost = { drop > 64 ? m.hi & ((1ull << (drop - 64)) - 1) : 0,
                drop >= 64 ? m.lo : m.lo & ((1ull << drop) - 1) };
    q2 one = { 0, 1 }, half = qshl(one, drop - 1);
    int c = lost.hi != half.hi ? (lost.hi > half.hi ? 1 : -1) : lost.lo != half.lo ? (lost.lo > half.lo ? 1 : -1) : 0;
    if (c > 0 || (c == 0 && (sticky || (sig.lo & 1)))) { sig.lo++; if (!sig.lo) sig.hi++; } }
  else sig = qshl(m, -drop);
  /* a subnormal's carry into the leading bit is the least normal */
  if (sub) return qmake(neg, qtop(sig) == QP - 1, sig);
  if (qtop(sig) >= QP) { sig = qshr(sig, 1); E++; }
  if (E > 16383) return qinf(neg);
  return qmake(neg, E + 16383, sig); }
/* a finite nonzero x as m * 2^e, m's top bit at QP - 1 */
static q2 qunpk(long double x, int *neg, int *e) {
  int be; q2 m = qsplit(x, neg, &be);
  int t = qtop(m);
  *e = (be ? be - 16383 : -16382) - (QP - 1) - (QP - 1 - t);
  return qshl(m, QP - 1 - t); }

int __fpclassifyl(long double x) {
  int neg, be; q2 m = qsplit(x, &neg, &be);
  return be == 0x7fff ? (qnz(m) ? FP_NAN : FP_INFINITE) : be == 0 ? (m.hi || m.lo ? FP_SUBNORMAL : FP_ZERO) : FP_NORMAL; }
int __signbitl(long double x) { int neg, be; qsplit(x, &neg, &be); return neg; }
long double ldexpl(long double x, int n) {
  int c = __fpclassifyl(x);
  if (c == FP_NAN || c == FP_INFINITE || c == FP_ZERO) return x;
  if (n > 40000) n = 40000;
  if (n < -40000) n = -40000;
  int neg, e; q2 m = qunpk(x, &neg, &e);
  return qpack(neg, m, e + n, 0); }
long double frexpl(long double x, int *ep) {
  int c = __fpclassifyl(x);
  *ep = 0;
  if (c == FP_NAN || c == FP_INFINITE || c == FP_ZERO) return x;
  int neg, e; q2 m = qunpk(x, &neg, &e);
  *ep = e + QP;
  return qmake(neg, 16382, m); }
double nexttoward(double x, long double y) {
  long double lx = x;
  if (x != x) return x;
  if (y != y) return (double) y;
  if (lx == y) return (double) y;
  return nextafter(x, lx < y ? INFINITY : -INFINITY); }
float nexttowardf(float x, long double y) {
  long double lx = x;
  if (x != x) return x;
  if (y != y) return (float) y;
  if (lx == y) return (float) y;
  return nextafterf(x, lx < y ? INFINITY : -INFINITY); }

/* ---- strtold: the digits as a big integer, a quotient of QP + 2 to QP + 4 bits, rounded once ---- */
#define QKeep 11600                              /* digits kept: a binary128 or x87 midpoint has fewer */
#define QCap 1900                                /* 32-bit limbs: 10^16600 and its shifts fit */
double lm_strtod(char const *, char **);
struct qbig { uint32_t *w; int n; };
static void qbmul(struct qbig *a, uint32_t m, uint32_t add) {
  uint64_t c = add;
  for (int i = 0; i < a->n; i++) { c += (uint64_t) a->w[i] * m; a->w[i] = (uint32_t) c; c >>= 32; }
  if (c) a->w[a->n++] = (uint32_t) c; }
static void qbpow10(struct qbig *a, int k) {
  static uint32_t const p[10] = { 1, 10, 100, 1000, 10000, 100000, 1000000, 10000000, 100000000, 1000000000 };
  for (; k >= 9; k -= 9) qbmul(a, p[9], 0);
  if (k) qbmul(a, p[k], 0); }
static int qbbits(struct qbig const *a) {
  if (!a->n) return 0;
  int b = 32; uint32_t t = a->w[a->n - 1];
  while (!(t >> 31)) t <<= 1, b--;
  return (a->n - 1) * 32 + b; }
static void qbshl(struct qbig *a, int s) {
  if (!a->n || !s) return;
  int q = s / 32, r = s % 32;
  a->w[a->n + q] = 0;
  for (int i = a->n - 1; i >= 0; i--) {
    a->w[i + q + 1] |= r ? a->w[i] >> (32 - r) : 0;
    a->w[i + q] = a->w[i] << r; }
  for (int i = 0; i < q; i++) a->w[i] = 0;
  a->n += q + 1;
  while (a->n && !a->w[a->n - 1]) a->n--; }
static void qbshr1(struct qbig *a) {
  for (int i = 0; i < a->n; i++) a->w[i] = a->w[i] >> 1 | (i + 1 < a->n ? a->w[i + 1] << 31 : 0);
  while (a->n && !a->w[a->n - 1]) a->n--; }
static int qbcmp(struct qbig const *a, struct qbig const *b) {
  if (a->n != b->n) return a->n < b->n ? -1 : 1;
  for (int i = a->n - 1; i >= 0; i--) if (a->w[i] != b->w[i]) return a->w[i] < b->w[i] ? -1 : 1;
  return 0; }
static void qbsub(struct qbig *a, struct qbig const *b) {   /* a >= b */
  int64_t c = 0;
  for (int i = 0; i < a->n; i++) {
    c += (int64_t) a->w[i] - (i < b->n ? b->w[i] : 0);
    a->w[i] = (uint32_t) c; c = c < 0 ? -1 : 0; }
  while (a->n && !a->w[a->n - 1]) a->n--; }
/* a / b * 2^e2, rounded once; sticky marks a nonzero tail a already lost */
static long double qquot(int neg, struct qbig *a, struct qbig *b, int e2, int sticky) {
  if (!a->n) return qzero(neg);
  int s = QP + 3 - qbbits(a) + qbbits(b);
  if (s > 0) qbshl(a, s); else qbshl(b, -s);
  qbshl(b, QP + 3);
  q2 q = { 0, 0 };
  for (int i = QP + 3; i >= 0; i--) {
    if (qbcmp(a, b) >= 0) { qbsub(a, b); if (i >= 64) q.hi |= 1ull << (i - 64); else q.lo |= 1ull << i; }
    qbshr1(b); }
  return qpack(neg, q, e2 - s, sticky || a->n); }
long double lm_strtold(char const *s, char **end) {
  char const *p = s;
  int neg = 0;
  if (*p == '-') neg = 1, p++;
  else if (*p == '+') p++;
  uint32_t *mem = malloc(2 * QCap * sizeof *mem);
  if (!mem) return lm_strtod(s, end);
  struct qbig a = { mem, 0 }, b = { mem + QCap, 1 };
  b.w[0] = 1;
  long double r;
  if (p[0] == '0' && (p[1] == 'x' || p[1] == 'X')) {
    char const *q = p + 2;
    int he = 0, st = 0, any = 0, pt = 0, nd = 0;
    for (;; q++) {
      int d;
      if (*q == '.' && !pt) { pt = 1; continue; }
      if (*q >= '0' && *q <= '9') d = *q - '0';
      else if ((*q | 32) >= 'a' && (*q | 32) <= 'f') d = (*q | 32) - 'a' + 10;
      else break;
      any = 1;
      if (pt) he -= 4;
      if (!d && !a.n) continue;
      if (nd < 40) qbmul(&a, 16, (uint32_t) d), nd++;
      else st |= d != 0, he += 4; }
    if (!any) { free(mem); if (end) *end = (char *) p + 1; return qzero(neg); }   /* a bare 0x reads as "0" */
    if (*q == 'p' || *q == 'P') {
      char const *t = q + 1;
      int es = 1, pv = 0;
      if (*t == '-') es = -1, t++;
      else if (*t == '+') t++;
      if (*t >= '0' && *t <= '9') {
        while (*t >= '0' && *t <= '9') { if (pv < 100000) pv = pv * 10 + (*t - '0'); t++; }
        he += es * pv; q = t; } }
    if (end) *end = (char *) q;
    r = qquot(neg, &a, &b, he, st); }
  else {
    int any = 0, pt = 0, fr = 0, nin = 0, extra = 0, st = 0;
    uint32_t chunk = 0; int nc = 0;
    for (;; p++) {
      if (*p == '.' && !pt) { pt = 1; continue; }
      if (*p < '0' || *p > '9') break;
      any = 1;
      if (pt) fr++;
      if (*p == '0' && !nin) continue;
      if (nin < QKeep) {
        chunk = chunk * 10 + (uint32_t) (*p - '0'), nin++;
        if (++nc == 9) { qbmul(&a, 1000000000, chunk); chunk = 0; nc = 0; } }
      else extra++, st |= *p != '0'; }
    if (nc) { static uint32_t const p10[9] = { 1, 10, 100, 1000, 10000, 100000, 1000000, 10000000, 100000000 };
              if (!a.n) a.w[a.n++] = 0;
              qbmul(&a, p10[nc], chunk); }
    while (a.n && !a.w[a.n - 1]) a.n--;
    if (!any) { free(mem); if (end) *end = (char *) s; return 0; }
    if (end) *end = (char *) p;
    int e10 = 0;
    if (*p == 'e' || *p == 'E') {
      char const *q = p + 1;
      int es = 1;
      if (*q == '-') es = -1, q++;
      else if (*q == '+') q++;
      if (*q >= '0' && *q <= '9') {
        while (*q >= '0' && *q <= '9') { if (e10 < 100000) e10 = e10 * 10 + (*q - '0'); q++; }
        e10 *= es;
        if (end) *end = (char *) q; } }
    int kk = e10 - fr + extra, mag = nin + kk;  /* the value is a x 10^kk, in [10^(mag-1), 10^mag) */
    if (!nin) r = qzero(neg);
    else if (mag > 4933) r = qinf(neg);
    else if (mag < -4965) r = qzero(neg);
    else {
      if (kk >= 0) qbpow10(&a, kk); else qbpow10(&b, -kk);
      r = qquot(neg, &a, &b, 0, st); } }
  free(mem);
  return r; }
#else
int __fpclassifyl(long double x) { return __fpclassify((double) x); }
int __signbitl(long double x) { return __signbit((double) x); }
long double ldexpl(long double x, int n) { return ldexp(x, n); }
long double frexpl(long double x, int *e) { return frexp(x, e); }
double nexttoward(double x, long double y) { return nextafter(x, (double) y); }
float nexttowardf(float x, long double y) { return nextafterf(x, (float) y); }
#endif
