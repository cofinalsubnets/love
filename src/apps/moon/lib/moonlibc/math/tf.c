/* src/apps/moon/lib/moonlibc/math/tf.c -- binary128 in software: the helpers clang calls for a
 * long double where it is binary128 (a64, rv64, rv32, wasm), by compiler-rt's names and
 * signatures. round to nearest, ties to even; no flags. a helper takes and answers TF and reads
 * the bits through a union, so no code here uses an operation that lowers back into this file.
 * test/gate/softfp128.sh builds it with TF=__float128 (gcc, x64) and TFSTRUCT (any compiler) */
#include <stdint.h>

#if defined(TFSTRUCT)
struct tfw { uint64_t lo, hi; };
#define TF struct tfw
#elif !defined(TF) && __LDBL_MANT_DIG__ == 113
#define TF long double
#endif

#ifdef TF
#ifndef TFN
#define TFN(n) n
#endif

typedef struct { uint64_t hi, lo; } u2;

#define FRAC 0x0000ffffffffffffull     /* the high word's 48 stored significand bits */
#define IMP  0x0001000000000000ull     /* the hidden bit above them */
#define EMAX 0x7fff
#define BIAS 16383

union tfu { TF f; struct {
#if __BYTE_ORDER__ == __ORDER_BIG_ENDIAN__
  uint64_t hi, lo;
#else
  uint64_t lo, hi;
#endif
} w; };
static u2 unf(TF f) { union tfu u; u.f = f; u2 r = { u.w.hi, u.w.lo }; return r; }
static TF mkf(u2 a) { union tfu u; u.w.hi = a.hi; u.w.lo = a.lo; return u.f; }
static u2 w2(uint64_t hi, uint64_t lo) { u2 r = { hi, lo }; return r; }

/* ---- 128-bit words ---- */
static u2 add2(u2 a, u2 b) { u2 r; r.lo = a.lo + b.lo; r.hi = a.hi + b.hi + (r.lo < a.lo); return r; }
static u2 sub2(u2 a, u2 b) { u2 r; r.lo = a.lo - b.lo; r.hi = a.hi - b.hi - (a.lo < b.lo); return r; }
static int lt2(u2 a, u2 b) { return a.hi < b.hi || (a.hi == b.hi && a.lo < b.lo); }
static int nz2(u2 a) { return (a.hi | a.lo) != 0; }
static u2 shl2(u2 a, int n) {
  if (n <= 0) return a;
  if (n >= 128) return w2(0, 0);
  if (n >= 64) return w2(a.lo << (n - 64), 0);
  return w2((a.hi << n) | (a.lo >> (64 - n)), a.lo << n); }
static u2 shr2(u2 a, int n) {
  if (n <= 0) return a;
  if (n >= 128) return w2(0, 0);
  if (n >= 64) return w2(0, a.hi >> (n - 64));
  return w2(a.hi >> n, (a.lo >> n) | (a.hi << (64 - n))); }
/* right, the bits shifted out kept as one sticky bit */
static u2 shrj(u2 a, int n) {
  if (n <= 0) return a;
  if (n >= 128) return w2(0, nz2(a));
  u2 r = shr2(a, n);
  r.lo |= nz2(sub2(a, shl2(r, n)));
  return r; }
static int clz64(uint64_t x) {
  int n = 0;
  if (!x) return 64;
  if (!(x >> 32)) { n += 32; x <<= 32; }
  if (!(x >> 48)) { n += 16; x <<= 16; }
  if (!(x >> 56)) { n += 8; x <<= 8; }
  if (!(x >> 60)) { n += 4; x <<= 4; }
  if (!(x >> 62)) { n += 2; x <<= 2; }
  if (!(x >> 63)) n += 1;
  return n; }
static int clz2(u2 a) { return a.hi ? clz64(a.hi) : 64 + clz64(a.lo); }
static u2 neg2(u2 a) { return sub2(w2(0, 0), a); }

/* ---- the format ---- */
#define SGN(a) ((a).hi >> 63)
#define EXP(a) ((int) (((a).hi >> 48) & EMAX))
static u2 mant(u2 a) { return w2(a.hi & FRAC, a.lo); }
static int isnan2(u2 a) { return EXP(a) == EMAX && nz2(mant(a)); }
static u2 qnan(void) { return w2(0x7fff800000000000ull, 0); }
static u2 quiet(u2 a) { a.hi |= 0x0000800000000000ull; return a; }
static u2 inf(uint64_t s) { return w2((s << 63) | 0x7fff000000000000ull, 0); }
static u2 zero(uint64_t s) { return w2(s << 63, 0); }

/* a finite nonzero's significand, its leading bit at 112, and its exponent (below 1 when subnormal) */
static u2 unpk(u2 a, int *e) {
  u2 m = mant(a);
  *e = EXP(a);
  if (*e) { m.hi |= IMP; return m; }
  int s = clz2(m) - 15;
  *e = 1 - s;
  return shl2(m, s); }

/* sign, exponent and a significand whose leading bit sits at 115 over 3 rounding bits -> the value */
static u2 rpack(uint64_t s, int e, u2 m) {
  if (e >= EMAX) return inf(s);
  if (e <= 0) { m = shrj(m, 1 - e); e = 0; }
  unsigned g = (unsigned) (m.lo & 7);
  m = shr2(m, 3);
  if (g > 4 || (g == 4 && (m.lo & 1))) m = add2(m, w2(0, 1));
  if (m.hi >> 49) { m = shr2(m, 1); e++; }
  if (!e && (m.hi & IMP)) e = 1;
  if (e >= EMAX) return inf(s);
  return w2((s << 63) | ((uint64_t) e << 48) | (m.hi & FRAC), m.lo); }

/* ---- add, multiply, divide ---- */
static u2 qadd(u2 a, u2 b) {
  uint64_t sa = SGN(a), sb = SGN(b);
  if (EXP(a) == EMAX || EXP(b) == EMAX) {
    if (isnan2(a)) return quiet(a);
    if (isnan2(b)) return quiet(b);
    if (EXP(a) == EMAX) return EXP(b) == EMAX && sa != sb ? qnan() : a;
    return b; }
  if (!nz2(mant(a)) && !EXP(a)) return !nz2(mant(b)) && !EXP(b) ? zero(sa & sb) : b;
  if (!nz2(mant(b)) && !EXP(b)) return a;
  int ea, eb;
  u2 ma = unpk(a, &ea), mb = unpk(b, &eb);
  if (ea < eb || (ea == eb && lt2(ma, mb))) {
    u2 t = ma; ma = mb; mb = t;
    int te = ea; ea = eb; eb = te;
    uint64_t ts = sa; sa = sb; sb = ts; }
  ma = shl2(ma, 3);
  mb = shrj(shl2(mb, 3), ea - eb);
  if (sa == sb) {
    ma = add2(ma, mb);
    if (ma.hi >> 52) { ma = shrj(ma, 1); ea++; } }
  else {
    ma = sub2(ma, mb);
    if (!nz2(ma)) return zero(0);
    int s = clz2(ma) - 12;
    ma = shl2(ma, s);
    ea -= s; }
  return rpack(sa, ea, ma); }

/* the 256-bit product of two 128-bit words, by 32-bit limbs: p[0] the low word */
static void mul4(u2 a, u2 b, uint64_t p[4]) {
  uint32_t x[4] = { (uint32_t) a.lo, (uint32_t) (a.lo >> 32), (uint32_t) a.hi, (uint32_t) (a.hi >> 32) };
  uint32_t y[4] = { (uint32_t) b.lo, (uint32_t) (b.lo >> 32), (uint32_t) b.hi, (uint32_t) (b.hi >> 32) };
  uint32_t r[8] = { 0 };
  for (int i = 0; i < 4; i++) {
    uint64_t c = 0;
    for (int j = 0; j < 4; j++) {
      uint64_t t = (uint64_t) x[i] * y[j] + r[i + j] + c;
      r[i + j] = (uint32_t) t;
      c = t >> 32; }
    r[i + 4] = (uint32_t) c; }
  for (int i = 0; i < 4; i++) p[i] = (uint64_t) r[2 * i] | ((uint64_t) r[2 * i + 1] << 32); }

static u2 qmul(u2 a, u2 b) {
  uint64_t s = SGN(a) ^ SGN(b);
  int za = !EXP(a) && !nz2(mant(a)), zb = !EXP(b) && !nz2(mant(b));
  if (EXP(a) == EMAX || EXP(b) == EMAX) {
    if (isnan2(a)) return quiet(a);
    if (isnan2(b)) return quiet(b);
    return za || zb ? qnan() : inf(s); }
  if (za || zb) return zero(s);
  int ea, eb;
  u2 ma = unpk(a, &ea), mb = unpk(b, &eb);
  uint64_t p[4];
  mul4(ma, mb, p);
  /* the product's leading bit is 224 or 225: bits 109 and up land it at 115 or 116 */
  u2 m = w2((p[3] << 19) | (p[2] >> 45), (p[2] << 19) | (p[1] >> 45));
  m.lo |= (p[1] & ((1ull << 45) - 1)) != 0 || p[0] != 0;
  int e = ea + eb - BIAS;
  if (m.hi >> 52) { m = shrj(m, 1); e++; }
  return rpack(s, e, m); }

static u2 qdiv(u2 a, u2 b) {
  uint64_t s = SGN(a) ^ SGN(b);
  int za = !EXP(a) && !nz2(mant(a)), zb = !EXP(b) && !nz2(mant(b));
  if (isnan2(a)) return quiet(a);
  if (isnan2(b)) return quiet(b);
  if (EXP(a) == EMAX) return EXP(b) == EMAX ? qnan() : inf(s);
  if (EXP(b) == EMAX) return zero(s);
  if (zb) return za ? qnan() : inf(s);
  if (za) return zero(s);
  int ea, eb;
  u2 ma = unpk(a, &ea), mb = unpk(b, &eb);
  int e = ea - eb + BIAS;
  if (lt2(ma, mb)) { ma = shl2(ma, 1); e--; }
  u2 q = w2(0, 0), r = ma;
  for (int i = 0; i < 116; i++) {   /* mb <= r < 2 mb at the first: the quotient's lead lands at 115 */
    q = shl2(q, 1);
    if (!lt2(r, mb)) { r = sub2(r, mb); q.lo |= 1; }
    r = shl2(r, 1); }
  q.lo |= nz2(r);
  return rpack(s, e, q); }

/* -1, 0, 1, or 2 unordered */
static int qcmp(u2 a, u2 b) {
  if (isnan2(a) || isnan2(b)) return 2;
  u2 ma = w2(a.hi & ~(1ull << 63), a.lo), mb = w2(b.hi & ~(1ull << 63), b.lo);
  if (!nz2(ma) && !nz2(mb)) return 0;
  if (SGN(a) != SGN(b)) return SGN(a) ? -1 : 1;
  if (a.hi == b.hi && a.lo == b.lo) return 0;
  return lt2(ma, mb) ^ SGN(a) ? -1 : 1; }

TF TFN(__addtf3)(TF a, TF b) { return mkf(qadd(unf(a), unf(b))); }
TF TFN(__subtf3)(TF a, TF b) { u2 y = unf(b); y.hi ^= 1ull << 63; return mkf(qadd(unf(a), y)); }
TF TFN(__multf3)(TF a, TF b) { return mkf(qmul(unf(a), unf(b))); }
TF TFN(__divtf3)(TF a, TF b) { return mkf(qdiv(unf(a), unf(b))); }
TF TFN(__negtf2)(TF a) { u2 x = unf(a); x.hi ^= 1ull << 63; return mkf(x); }

/* compiler-rt's answers: unordered is 1 to eq, ne, lt and le, -1 to gt and ge */
static int cmp1(TF a, TF b) { int c = qcmp(unf(a), unf(b)); return c == 2 ? 1 : c; }
static int cmpm(TF a, TF b) { int c = qcmp(unf(a), unf(b)); return c == 2 ? -1 : c; }
int TFN(__eqtf2)(TF a, TF b) { return cmp1(a, b); }
int TFN(__netf2)(TF a, TF b) { return cmp1(a, b); }
int TFN(__lttf2)(TF a, TF b) { return cmp1(a, b); }
int TFN(__letf2)(TF a, TF b) { return cmp1(a, b); }
int TFN(__cmptf2)(TF a, TF b) { return cmp1(a, b); }
int TFN(__gttf2)(TF a, TF b) { return cmpm(a, b); }
int TFN(__getf2)(TF a, TF b) { return cmpm(a, b); }
int TFN(__unordtf2)(TF a, TF b) { return qcmp(unf(a), unf(b)) == 2; }

/* ---- the narrower floats: f fraction bits, an exponent field of n bits ---- */
static u2 widen(uint64_t u, int f, int n) {
  uint64_t s = u >> (f + n), fr = u & ((1ull << f) - 1);
  int e = (int) ((u >> f) & ((1u << n) - 1)), emax = (1 << n) - 1, bias = emax >> 1;
  if (e == emax) {
    if (!fr) return inf(s);
    u2 m = shl2(w2(0, fr), 112 - f);   /* quiet, the payload kept */
    return w2((s << 63) | 0x7fff800000000000ull | m.hi, m.lo); }
  if (!e) {
    if (!fr) return zero(s);
    int z = clz64(fr) - (63 - f);   /* shift the lead up to the hidden bit */
    fr <<= z;
    e = 1 - z;
    fr &= (1ull << f) - 1; }
  u2 m = shl2(w2(0, fr), 112 - f);
  return w2((s << 63) | ((uint64_t) (e - bias + BIAS) << 48) | m.hi, m.lo); }

static uint64_t narrow(u2 a, int f, int n) {
  uint64_t s = SGN(a);
  int emax = (1 << n) - 1, bias = emax >> 1;
  if (EXP(a) == EMAX) {
    if (!nz2(mant(a))) return (s << (f + n)) | ((uint64_t) emax << f);
    return (s << (f + n)) | ((uint64_t) emax << f) | (1ull << (f - 1)) | shr2(mant(a), 112 - f).lo; }
  if (!EXP(a) && !nz2(mant(a))) return s << (f + n);
  u2 m = mant(a);
  int e = EXP(a);
  if (e) m.hi |= IMP; else e = 1;
  e = e - BIAS + bias;
  uint64_t g = shrj(m, 112 - f - 3).lo;  /* the lead at f + 3 over 3 rounding bits */
  if (e >= emax) return (s << (f + n)) | ((uint64_t) emax << f);
  if (e <= 0) {
    int k = 1 - e;
    g = k >= 64 ? g != 0 : (g >> k) | ((g & ((1ull << k) - 1)) != 0);
    e = 0; }
  unsigned r = (unsigned) (g & 7);
  g >>= 3;
  if (r > 4 || (r == 4 && (g & 1))) g++;
  if (g >> (f + 1)) { g >>= 1; e++; }
  if (!e && (g >> f)) e = 1;
  if (e >= emax) return (s << (f + n)) | ((uint64_t) emax << f);
  return (s << (f + n)) | ((uint64_t) e << f) | (g & ((1ull << f) - 1)); }

TF TFN(__extenddftf2)(double d) { union { double d; uint64_t u; } b; b.d = d; return mkf(widen(b.u, 52, 11)); }
TF TFN(__extendsftf2)(float x) { union { float f; uint32_t u; } b; b.f = x; return mkf(widen(b.u, 23, 8)); }
double TFN(__trunctfdf2)(TF a) { union { double d; uint64_t u; } b; b.u = narrow(unf(a), 52, 11); return b.d; }
float TFN(__trunctfsf2)(TF a) { union { float f; uint32_t u; } b; b.u = (uint32_t) narrow(unf(a), 23, 8); return b.f; }

/* ---- integers ---- */
/* toward zero, as a two's complement word of the given width; past it (NaN too), saturated by sign */
static u2 fixq(u2 a, int bits, int sgn) {
  uint64_t s = SGN(a);
  int e = EXP(a) - BIAS;
  u2 mx = sgn ? (s ? shl2(w2(0, 1), bits - 1) : sub2(shl2(w2(0, 1), bits - 1), w2(0, 1)))
              : (bits == 128 ? w2(~0ull, ~0ull) : sub2(shl2(w2(0, 1), bits), w2(0, 1)));
  if (e < 0) return w2(0, 0);
  if (!sgn && s) return w2(0, 0);
  if (e >= bits - sgn) return s ? neg2(mx) : mx;
  u2 m = mant(a);
  m.hi |= IMP;
  m = e >= 112 ? shl2(m, e - 112) : shr2(m, 112 - e);
  return s ? neg2(m) : m; }

/* a magnitude and a sign -> the value, rounded past 113 bits */
static u2 fltq(u2 m, uint64_t s) {
  if (!nz2(m)) return zero(0);
  int p = 127 - clz2(m);
  m = p <= 115 ? shl2(m, 115 - p) : shrj(m, p - 115);
  return rpack(s, BIAS + p, m); }

int32_t TFN(__fixtfsi)(TF a) { return (int32_t) fixq(unf(a), 32, 1).lo; }
int64_t TFN(__fixtfdi)(TF a) { return (int64_t) fixq(unf(a), 64, 1).lo; }
uint32_t TFN(__fixunstfsi)(TF a) { return (uint32_t) fixq(unf(a), 32, 0).lo; }
uint64_t TFN(__fixunstfdi)(TF a) { return fixq(unf(a), 64, 0).lo; }
TF TFN(__floatsitf)(int32_t i) { return mkf(fltq(w2(0, i < 0 ? 0 - (uint64_t) (int64_t) i : (uint64_t) i), i < 0)); }
TF TFN(__floatditf)(int64_t i) { return mkf(fltq(w2(0, i < 0 ? 0 - (uint64_t) i : (uint64_t) i), i < 0)); }
TF TFN(__floatunsitf)(uint32_t i) { return mkf(fltq(w2(0, i), 0)); }
TF TFN(__floatunditf)(uint64_t i) { return mkf(fltq(w2(0, i), 0)); }
#ifdef __SIZEOF_INT128__
__int128 TFN(__fixtfti)(TF a) { u2 r = fixq(unf(a), 128, 1); return (__int128) (((unsigned __int128) r.hi << 64) | r.lo); }
unsigned __int128 TFN(__fixunstfti)(TF a) { u2 r = fixq(unf(a), 128, 0); return ((unsigned __int128) r.hi << 64) | r.lo; }
TF TFN(__floattitf)(__int128 i) {
  unsigned __int128 u = (unsigned __int128) i;
  int s = i < 0;
  if (s) u = 0 - u;
  return mkf(fltq(w2((uint64_t) (u >> 64), (uint64_t) u), s)); }
TF TFN(__floatuntitf)(unsigned __int128 u) { return mkf(fltq(w2((uint64_t) (u >> 64), (uint64_t) u), 0)); }
#endif
#endif
