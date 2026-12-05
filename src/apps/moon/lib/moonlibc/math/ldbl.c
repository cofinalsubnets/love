/* src/apps/moon/lib/moonlibc/math/ldbl.c -- long double's own words: the class, the sign, the
 * exponent, the neighbours and strtold's rounding. where long double is binary128 (a64, rv64,
 * wasm) they read the bits; where it is double they are double's */
#include "../impl.h"
#include <math.h>
#include <limits.h>
#include <stdint.h>

#if __LDBL_MANT_DIG__ == 113
typedef struct { uint64_t hi, lo; } q2;
union qu { long double f; struct { uint64_t lo, hi; } w; };
#define QFRAC 0x0000ffffffffffffull
#define QIMP 0x0001000000000000ull
static q2 qb(long double x) { union qu u; u.f = x; q2 r = { u.w.hi, u.w.lo }; return r; }
static long double qf(uint64_t hi, uint64_t lo) { union qu u; u.w.hi = hi; u.w.lo = lo; return u.f; }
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
  uint64_t s = (uint64_t) neg << 63;
  int top = qtop(m);
  if (top < 0) return qf(s, 0);
  int E = top + e;                               /* the leading bit's place */
  if (E > 16383) return qf(s | 0x7fff000000000000ull, 0);
  int drop = top - 112, sub = E < -16382;
  if (sub) drop += -16382 - E;
  q2 sig;
  if (drop > 0) {
    if (drop > 118) drop = 118;                  /* m sits under half the least bit */
    sig = qshr(m, drop);
    q2 lost = { drop > 64 ? m.hi & ((1ull << (drop - 64)) - 1) : 0,
                drop >= 64 ? m.lo : m.lo & ((1ull << drop) - 1) };
    q2 one = { 0, 1 }, half = qshl(one, drop - 1);
    int c = lost.hi != half.hi ? (lost.hi > half.hi ? 1 : -1) : lost.lo != half.lo ? (lost.lo > half.lo ? 1 : -1) : 0;
    if (c > 0 || (c == 0 && (sticky || (sig.lo & 1)))) { sig.lo++; if (!sig.lo) sig.hi++; } }
  else sig = qshl(m, -drop);
  /* a subnormal's carry into the hidden bit encodes the least normal on its own */
  if (sub) return qf(s | sig.hi, sig.lo);
  if (sig.hi >> 49) { sig = qshr(sig, 1); E++; }
  if (E > 16383) return qf(s | 0x7fff000000000000ull, 0);
  return qf(s | (uint64_t) (E + 16383) << 48 | (sig.hi & QFRAC), sig.lo); }
/* a finite nonzero x as m * 2^e, m's top bit at 112 */
static q2 qunpk(q2 u, int *e) {
  int ex = (int) (u.hi >> 48 & 0x7fff);
  q2 m = { u.hi & QFRAC, u.lo };
  if (ex) { m.hi |= QIMP; *e = ex - 16383 - 112; return m; }
  int t = qtop(m);
  *e = -16382 - 112 - (112 - t);
  return qshl(m, 112 - t); }

int __fpclassifyl(long double x) {
  q2 u = qb(x); int e = (int) (u.hi >> 48 & 0x7fff); int m = (u.hi & QFRAC) || u.lo;
  return e == 0x7fff ? (m ? FP_NAN : FP_INFINITE) : e == 0 ? (m ? FP_SUBNORMAL : FP_ZERO) : FP_NORMAL; }
int __signbitl(long double x) { return (int) (qb(x).hi >> 63); }
long double ldexpl(long double x, int n) {
  q2 u = qb(x);
  int c = __fpclassifyl(x);
  if (c == FP_NAN || c == FP_INFINITE || c == FP_ZERO) return x;
  if (n > 40000) n = 40000;
  if (n < -40000) n = -40000;
  int e; q2 m = qunpk(u, &e);
  return qpack((int) (u.hi >> 63), m, e + n, 0); }
long double frexpl(long double x, int *ep) {
  q2 u = qb(x);
  int c = __fpclassifyl(x);
  *ep = 0;
  if (c == FP_NAN || c == FP_INFINITE || c == FP_ZERO) return x;
  int e; q2 m = qunpk(u, &e);
  *ep = e + 113;
  return qf((u.hi & 0x8000000000000000ull) | (uint64_t) 16382 << 48 | (m.hi & QFRAC), m.lo); }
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

/* ---- strtold: the digits as a big integer, a quotient of 115 to 117 bits, rounded once ---- */
#define QKeep 11600                              /* digits kept: a binary128 midpoint has fewer */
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
  if (!a->n) return qf((uint64_t) neg << 63, 0);
  int s = 116 - qbbits(a) + qbbits(b);
  if (s > 0) qbshl(a, s); else qbshl(b, -s);
  qbshl(b, 116);
  q2 q = { 0, 0 };
  for (int i = 116; i >= 0; i--) {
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
    if (!any) { free(mem); if (end) *end = (char *) p + 1; return qf((uint64_t) neg << 63, 0); }   /* a bare 0x reads as "0" */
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
    if (!nin) r = qf((uint64_t) neg << 63, 0);
    else if (mag > 4933) r = qf((uint64_t) neg << 63 | 0x7fff000000000000ull, 0);
    else if (mag < -4965) r = qf((uint64_t) neg << 63, 0);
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
