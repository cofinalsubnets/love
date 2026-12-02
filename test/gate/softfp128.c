/* test/gate/softfp128.c -- moonlibc's tf.c, the binary128 helpers, over edge and seeded random
 * operands. with REF (TF a native binary128: gcc's __float128, or long double where it is one)
 * each answer is held bit-equal to the native operation's; without, tf.c builds on TFSTRUCT and
 * only prints. both print a digest per helper, so any compiler's build compares to the REF one.
 * NaNs compare as NaN, not by payload; a float to an integer only within its range */
#include <stdio.h>
#include <stdint.h>
#include <stdlib.h>
#ifndef REF
#define TFSTRUCT 1
#endif
#define TFN(n) moon##n
#include "src/apps/moon/lib/moonlibc/math/tf.c"

static uint64_t rs = 0x9e3779b97f4a7c15ull;
static uint64_t rnd(void) { rs ^= rs << 13; rs ^= rs >> 7; rs ^= rs << 17; return rs; }
/* two draws in order: an argument list is unsequenced, and compilers part on it */
static u2 rnd2(void) { uint64_t h = rnd(); return w2(h, rnd()); }

#define NOPS 32
static const char *opn[NOPS];
static uint64_t dig[NOPS], cnt[NOPS], bad;
static void fold(int op, const char *nm, uint64_t v) {
  opn[op] = nm;
  cnt[op]++;
  for (int i = 0; i < 8; i++) { dig[op] ^= (v >> (8 * i)) & 0xff; dig[op] *= 0x100000001b3ull; } }
static void fold2(int op, const char *nm, u2 v) { fold(op, nm, v.hi); fold(op, nm, v.lo); cnt[op]--; }
static void miss(const char *nm, u2 a, u2 b, uint64_t ohi, uint64_t olo, uint64_t rhi, uint64_t rlo) {
  if (bad++ < 12)
    printf("MISMATCH %s %016llx%016llx %016llx%016llx ours %016llx%016llx native %016llx%016llx\n", nm,
           (unsigned long long) a.hi, (unsigned long long) a.lo, (unsigned long long) b.hi, (unsigned long long) b.lo,
           (unsigned long long) ohi, (unsigned long long) olo, (unsigned long long) rhi, (unsigned long long) rlo); }
static int qn(u2 a) { return isnan2(a); }
static int same2(u2 o, u2 r) { return (o.hi == r.hi && o.lo == r.lo) || (qn(o) && qn(r)); }

/* an operand: an edge, or random bits shaped to reach the hard cases */
static const uint64_t edge[][2] = {
  { 0, 0 }, { 1ull << 63, 0 }, { 0, 1 }, { 1ull << 63, 1 }, { FRAC, ~0ull }, { 0x8000ffffffffffffull, ~0ull },
  { IMP, 0 }, { 0x3fff000000000000ull, 0 }, { 0xbfff000000000000ull, 0 }, { 0x3fff800000000000ull, 0 },
  { 0x7ffeffffffffffffull, ~0ull }, { 0xfffeffffffffffffull, ~0ull }, { 0x7fff000000000000ull, 0 },
  { 0xffff000000000000ull, 0 }, { 0x7fff800000000000ull, 0 }, { 0x7fff000000000000ull, 1 },
  { 0x3fff000000000000ull, 1 }, { 0x3ffeffffffffffffull, ~0ull }, { 0x4000000000000000ull, 0 },
  { 0x3ffd555555555555ull, 0x5555555555555555ull }, { 0x401e000000000000ull, 0 }, { 0x403e000000000000ull, 0 },
  { 0x407e000000000000ull, 0 }, { 0xc01e000000000000ull, 0 }, { 0xc03e000000000000ull, 0 }, { 0xc07e000000000000ull, 0 },
  { 0x401dffffffffffffull, ~0ull }, { 0x403dffffffffffffull, ~0ull }, { 0x3c00000000000000ull, 0 },
  { 0x3f6a000000000000ull, 0 }, { 0x43fe000000000000ull, 0 }, { 0x3c01000000000000ull, 0 } };
#define NEDGE (int) (sizeof edge / sizeof edge[0])
static u2 opnd(int k, u2 near) {
  u2 x = rnd2();
  switch (k % 7) {
  case 0: return x;
  case 1: x.hi = (x.hi & ~(0x7fffull << 48)) | ((uint64_t) (BIAS - 40 + rnd() % 80) << 48); return x;
  case 2: x.hi = (x.hi & ~(0x7fffull << 48)) | ((uint64_t) ((EXP(near) + rnd() % 5) & EMAX) << 48); return x;
  case 3: x.hi = (x.hi & ~(0x7fffull << 48)) | ((uint64_t) (rnd() % 120) << 48); return x;
  case 4: x.hi = (x.hi & ~(0x7fffull << 48)) | ((uint64_t) (EMAX - 1 - rnd() % 120) << 48); return x;
  case 5: { int n = (int) (rnd() % 113); u2 m = shr2(w2(~0ull, ~0ull), n);
    x.hi = (x.hi & (0xffffull << 48)) | (m.hi & FRAC); x.lo = m.lo; return x; }
  default: { int j = (int) (rnd() % NEDGE); u2 e = w2(edge[j][0], edge[j][1]);
    return (rnd() & 1) ? add2(e, w2(0, rnd() % 3)) : sub2(e, w2(0, rnd() % 3)); } } }

/* exactly halfway between two neighbours of a format with f fraction bits, near exponent e,
 * where a subnormal result's shorter fraction is halfway too; half of them one stray bit past it */
static u2 tie(int f, int e) {
  u2 x = rnd2();
  int k = 112 - f, t = 1 + (int) (rnd() % 60) - 30;   /* t below 0: the result is that much subnormal */
  if (t < 0) k -= t;
  if (k > 112) k = 112;
  x = shl2(shr2(x, k), k);
  x = add2(x, shl2(w2(0, 1), k - 1));
  if (rnd() & 1) x = add2(x, shl2(w2(0, 1), (int) (rnd() % (k - 1))));   /* just past the tie: the sticky bit decides */
  x.hi = (x.hi & ((1ull << 63) | FRAC)) | ((uint64_t) (e + (t < 0 ? t : (int) (rnd() % 4))) << 48);
  return x; }

#ifdef REF
static TF nat(u2 a) { return mkf(a); }
static u2 bt(TF f) { return unf(f); }
#ifdef REFQ
#define K(x) x##Q   /* gcc's __float128 literal */
#else
#define K(x) x##L
#endif
#endif

static void pair(u2 a, u2 b) {
  TF fa = mkf(a), fb = mkf(b);
  int oi = 0;
  u2 o;
  o = unf(moon__addtf3(fa, fb)); fold2(oi, "addtf3", o);
#ifdef REF
  if (!same2(o, bt(nat(a) + nat(b)))) miss("addtf3", a, b, o.hi, o.lo, bt(nat(a) + nat(b)).hi, bt(nat(a) + nat(b)).lo);
#endif
  oi++;
  o = unf(moon__subtf3(fa, fb)); fold2(oi, "subtf3", o);
#ifdef REF
  if (!same2(o, bt(nat(a) - nat(b)))) miss("subtf3", a, b, o.hi, o.lo, bt(nat(a) - nat(b)).hi, bt(nat(a) - nat(b)).lo);
#endif
  oi++;
  o = unf(moon__multf3(fa, fb)); fold2(oi, "multf3", o);
#ifdef REF
  if (!same2(o, bt(nat(a) * nat(b)))) miss("multf3", a, b, o.hi, o.lo, bt(nat(a) * nat(b)).hi, bt(nat(a) * nat(b)).lo);
#endif
  oi++;
  o = unf(moon__divtf3(fa, fb)); fold2(oi, "divtf3", o);
#ifdef REF
  if (!same2(o, bt(nat(a) / nat(b)))) miss("divtf3", a, b, o.hi, o.lo, bt(nat(a) / nat(b)).hi, bt(nat(a) / nat(b)).lo);
#endif
  oi++;
  {
#ifdef REF
    TF CA = nat(a), CB = nat(b);
#endif
    int o2;
    o2 = moon__eqtf2(fa, fb); fold(oi, "eqtf2", o2 == 0);
#ifdef REF
    if ((o2 == 0) != (CA == CB)) miss("eqtf2", a, b, 0, (uint64_t) o2, 0, CA == CB);
#endif
    oi++;
    o2 = moon__netf2(fa, fb); fold(oi, "netf2", o2 != 0);
#ifdef REF
    if ((o2 != 0) != (CA != CB)) miss("netf2", a, b, 0, (uint64_t) o2, 0, CA != CB);
#endif
    oi++;
    o2 = moon__lttf2(fa, fb); fold(oi, "lttf2", o2 < 0);
#ifdef REF
    if ((o2 < 0) != (CA < CB)) miss("lttf2", a, b, 0, (uint64_t) o2, 0, CA < CB);
#endif
    oi++;
    o2 = moon__letf2(fa, fb); fold(oi, "letf2", o2 <= 0);
#ifdef REF
    if ((o2 <= 0) != (CA <= CB)) miss("letf2", a, b, 0, (uint64_t) o2, 0, CA <= CB);
#endif
    oi++;
    o2 = moon__gttf2(fa, fb); fold(oi, "gttf2", o2 > 0);
#ifdef REF
    if ((o2 > 0) != (CA > CB)) miss("gttf2", a, b, 0, (uint64_t) o2, 0, CA > CB);
#endif
    oi++;
    o2 = moon__getf2(fa, fb); fold(oi, "getf2", o2 >= 0);
#ifdef REF
    if ((o2 >= 0) != (CA >= CB)) miss("getf2", a, b, 0, (uint64_t) o2, 0, CA >= CB);
#endif
    oi++;
    o2 = moon__unordtf2(fa, fb); fold(oi, "unordtf2", o2 != 0);
#ifdef REF
    if ((o2 != 0) != (CA != CA || CB != CB)) miss("unordtf2", a, b, 0, (uint64_t) o2, 0, CA != CA || CB != CB);
#endif
    oi++;
  } }

/* one operand: to the narrower floats and the integers */
static void one(u2 a) {
  TF fa = mkf(a);
  int oi = 12;
  union { double d; uint64_t u; } od;
  union { float f; uint32_t u; } of;
  od.d = moon__trunctfdf2(fa); fold(oi, "trunctfdf2", od.u);
#ifdef REF
  { union { double d; uint64_t u; } rd; rd.d = (double) nat(a);
    if (od.u != rd.u && !(od.d != od.d && rd.d != rd.d)) miss("trunctfdf2", a, a, 0, od.u, 0, rd.u); }
#endif
  oi++;
  of.f = moon__trunctfsf2(fa); fold(oi, "trunctfsf2", of.u);
#ifdef REF
  { union { float f; uint32_t u; } rf; rf.f = (float) nat(a);
    if (of.u != rf.u && !(of.f != of.f && rf.f != rf.f)) miss("trunctfsf2", a, a, 0, of.u, 0, rf.u); }
#endif
  oi++;
  /* integers within range; the bounds are exact in binary128 */
  int32_t si = moon__fixtfsi(fa); fold(oi, "fixtfsi", (uint64_t) (int64_t) si);
#ifdef REF
  if (nat(a) > K(-2147483649.0) && nat(a) < K(2147483648.0) && si != (int32_t) nat(a)) miss("fixtfsi", a, a, 0, (uint64_t) si, 0, (uint64_t) (int32_t) nat(a));
#endif
  oi++;
  int64_t di = moon__fixtfdi(fa); fold(oi, "fixtfdi", (uint64_t) di);
#ifdef REF
  if (nat(a) > K(-9223372036854775809.0) && nat(a) < K(9223372036854775808.0) && di != (int64_t) nat(a)) miss("fixtfdi", a, a, 0, (uint64_t) di, 0, (uint64_t) (int64_t) nat(a));
#endif
  oi++;
  uint32_t us = moon__fixunstfsi(fa); fold(oi, "fixunstfsi", us);
#ifdef REF
  if (nat(a) > -1 && nat(a) < K(4294967296.0) && us != (uint32_t) nat(a)) miss("fixunstfsi", a, a, 0, us, 0, (uint32_t) nat(a));
#endif
  oi++;
  uint64_t ud = moon__fixunstfdi(fa); fold(oi, "fixunstfdi", ud);
#ifdef REF
  if (nat(a) > -1 && nat(a) < K(18446744073709551616.0) && ud != (uint64_t) nat(a)) miss("fixunstfdi", a, a, 0, ud, 0, (uint64_t) nat(a));
#endif
  oi++;
#ifdef __SIZEOF_INT128__
  __int128 ti = moon__fixtfti(fa); fold(oi, "fixtfti", (uint64_t) ti); fold(oi, "fixtfti", (uint64_t) (ti >> 64)); cnt[oi]--;
#ifdef REF
  if (nat(a) >= K(-170141183460469231731687303715884105728.0) && nat(a) < K(170141183460469231731687303715884105728.0) && ti != (__int128) nat(a))
    miss("fixtfti", a, a, (uint64_t) (ti >> 64), (uint64_t) ti, 0, 0);
#endif
  oi++;
  unsigned __int128 tu = moon__fixunstfti(fa); fold(oi, "fixunstfti", (uint64_t) tu); fold(oi, "fixunstfti", (uint64_t) (tu >> 64)); cnt[oi]--;
#ifdef REF
  if (nat(a) > -1 && nat(a) < K(340282366920938463463374607431768211456.0) && tu != (unsigned __int128) nat(a))
    miss("fixunstfti", a, a, (uint64_t) (tu >> 64), (uint64_t) tu, 0, 0);
#endif
  oi++;
#else
  oi += 2;
#endif
  u2 n = unf(moon__negtf2(fa)); fold2(oi, "negtf2", n);
#ifdef REF
  if (!same2(n, bt(-nat(a))) && !qn(a)) miss("negtf2", a, a, n.hi, n.lo, bt(-nat(a)).hi, bt(-nat(a)).lo);
#endif
}

/* from the narrower floats and the integers */
static void from(uint64_t v) {
  int oi = 21;
  union { double d; uint64_t u; } d; d.u = v;
  union { float f; uint32_t u; } f; f.u = (uint32_t) (v >> 32);
  u2 o;
  o = unf(moon__extenddftf2(d.d)); fold2(oi, "extenddftf2", o);
#ifdef REF
  if (!same2(o, bt((TF) d.d))) miss("extenddftf2", w2(0, v), w2(0, 0), o.hi, o.lo, bt((TF) d.d).hi, bt((TF) d.d).lo);
#endif
  oi++;
  o = unf(moon__extendsftf2(f.f)); fold2(oi, "extendsftf2", o);
#ifdef REF
  if (!same2(o, bt((TF) f.f))) miss("extendsftf2", w2(0, f.u), w2(0, 0), o.hi, o.lo, bt((TF) f.f).hi, bt((TF) f.f).lo);
#endif
  oi++;
  int k = (int) (rnd() % 64);   /* integers of every width */
  uint64_t x = k == 63 ? v : v >> k;
#define FROM(nm, ty) o = unf(moon##nm((ty) x)); fold2(oi, #nm, o); \
  REFFROM(nm, ty) oi++;
#ifdef REF
#define REFFROM(nm, ty) if (!same2(o, bt((TF) (ty) x))) miss(#nm, w2(0, x), w2(0, 0), o.hi, o.lo, bt((TF) (ty) x).hi, bt((TF) (ty) x).lo);
#else
#define REFFROM(nm, ty)
#endif
  FROM(__floatsitf, int32_t)
  FROM(__floatditf, int64_t)
  FROM(__floatunsitf, uint32_t)
  FROM(__floatunditf, uint64_t)
  u2 r = rnd2();   /* drawn on every target, so one without __int128 keeps the stream */
  int sh = (int) (rnd() % 128);
#ifdef __SIZEOF_INT128__
  { unsigned __int128 w = ((unsigned __int128) r.hi << 64 | r.lo) >> sh;
    __int128 sw = (__int128) w;
    o = unf(moon__floattitf(sw)); fold2(oi, "floattitf", o);
#ifdef REF
    if (!same2(o, bt((TF) sw))) miss("floattitf", w2((uint64_t) (w >> 64), (uint64_t) w), w2(0, 0), o.hi, o.lo, bt((TF) sw).hi, bt((TF) sw).lo);
#endif
    oi++;
    o = unf(moon__floatuntitf(w)); fold2(oi, "floatuntitf", o);
#ifdef REF
    if (!same2(o, bt((TF) w))) miss("floatuntitf", w2((uint64_t) (w >> 64), (uint64_t) w), w2(0, 0), o.hi, o.lo, bt((TF) w).hi, bt((TF) w).lo);
#endif
    oi++; }
#endif
}

int main(int argc, char **argv) {
  long n = argc > 1 ? atol(argv[1]) : 40000;   /* the wasm loader passes no arguments */
  for (int i = 0; i < NEDGE; i++)
    for (int j = 0; j < NEDGE; j++) pair(w2(edge[i][0], edge[i][1]), w2(edge[j][0], edge[j][1]));
  for (int i = 0; i < NEDGE; i++) one(w2(edge[i][0], edge[i][1]));
  for (long i = 0; i < n; i++) {
    u2 a = opnd((int) (rnd() % 7), w2(0x3fff000000000000ull, 0));
    u2 b = opnd((int) (rnd() % 7), a);
    pair(a, b);
    one(a);
    one(tie(52, BIAS - 1022));
    one(tie(23, BIAS - 126));
    one(tie(52, BIAS + (int) (rnd() % 64)));
    uint64_t v = rnd();
    if (!(i & 7)) v = (v & 0x800fffffffffffffull) | ((rnd() % 3 ? rnd() % 4 : 2046 + rnd() % 2) << 52);
    from(v); }
  for (int i = 0; i < NOPS; i++)
    if (opn[i]) printf("%s %llu %016llx\n", opn[i], (unsigned long long) cnt[i], (unsigned long long) dig[i]);
  printf("softfp128: %llu mismatches\n", (unsigned long long) bad);
  return bad != 0; }
