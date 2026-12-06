/* avr's binary64 soft float held to a host's double hardware: every op over special, near-one,
 * tiny and random operands; a nan matches any nan. 0 is agreement */
#include <stdio.h>
#include <stdint.h>
#include <string.h>
#define DF(n) df_##n
#define DFT double
#include "../../src/apps/moon/lib/avr/sfpack.c"
#include "../../src/apps/moon/lib/avr/dfpack.c"
#include "../../src/apps/moon/lib/avr/dfadd.c"
#include "../../src/apps/moon/lib/avr/dfmul.c"
#include "../../src/apps/moon/lib/avr/dfdiv.c"
#include "../../src/apps/moon/lib/avr/dfcmp.c"
#include "../../src/apps/moon/lib/avr/dfcvt.c"
static uint64_t st = 88172645463325252ULL;
static uint64_t rnd(void) { st ^= st << 13; st ^= st >> 7; st ^= st << 17; return st; }
static uint64_t pick(void) {
  static const uint64_t sp[] = {0, 1ULL << 63, 0x7ff0000000000000, 0xfff0000000000000, 0x7ff8000000000000, 1,
    0x8000000000000001, 0xfffffffffffff, 0x10000000000000, 0x7fefffffffffffff, 0x3ff0000000000000,
    0xbff0000000000000, 0x8000000000000, 0x4330000000000000, 0x43e0000000000000, 0xc3e0000000000000};
  switch (rnd() & 7) {
    case 0: return sp[rnd() % 16];
    case 1: return (rnd() & 0x800fffffffffffff) | (uint64_t)(1013 + rnd() % 20) << 52;   /* near one */
    case 2: return rnd() & 0x801fffffffffffff;                                           /* tiny */
    case 3: return (rnd() & (1ULL << 63)) | (uint64_t)(rnd() % 2047) << 52 | (rnd() & 1 ? 0 : 0xfffffffffffff);
    case 4: return (rnd() & 0x800fffffffffffff) | (uint64_t)(rnd() % 2047) << 52 | (rnd() & 0xfffffff);   /* short significands */
    default: return rnd();
  }
}
static int same(double a, double b) { uint64_t x, y; memcpy(&x, &a, 8); memcpy(&y, &b, 8); return x == y || (a != a && b != b); }
static int samef(float a, float b) { uint32_t x, y; memcpy(&x, &a, 4); memcpy(&y, &b, 4); return x == y || (a != a && b != b); }
int main(void) {
  long bad = 0, n = 2000000;
  for (long i = 0; i < n; i++) {
    uint64_t ua = pick(), ub = pick(); double a, b; memcpy(&a, &ua, 8); memcpy(&b, &ub, 8);
    volatile double va = a, vb = b;
    if (!same(df_adddf3(a, b), va + vb)) { if (bad++ < 5) printf("add %016llx %016llx\n", (unsigned long long)ua, (unsigned long long)ub); }
    if (!same(df_subdf3(a, b), va - vb)) { if (bad++ < 5) printf("sub %016llx %016llx\n", (unsigned long long)ua, (unsigned long long)ub); }
    if (!same(df_muldf3(a, b), va * vb)) { if (bad++ < 5) printf("mul %016llx %016llx\n", (unsigned long long)ua, (unsigned long long)ub); }
    if (!same(df_divdf3(a, b), va / vb)) { if (bad++ < 5) printf("div %016llx %016llx\n", (unsigned long long)ua, (unsigned long long)ub); }
    if (df_gtdf2(a, b) != (va > vb) || df_gedf2(a, b) != (va >= vb) || df_ltdf2(a, b) != (va < vb) || df_ledf2(a, b) != (va <= vb)
        || df_eqdf2(a, b) != (va == vb) || df_nedf2(a, b) != (va != vb) || df_unorddf2(a, b) != (va != va || vb != vb))
      { if (bad++ < 5) printf("cmp %016llx %016llx\n", (unsigned long long)ua, (unsigned long long)ub); }
    int32_t si = (int32_t)rnd() >> (rnd() % 32); uint32_t ui = (uint32_t)rnd() >> (rnd() % 32);
    int64_t sl = (int64_t)rnd() >> (rnd() % 64); uint64_t ul = rnd() >> (rnd() % 64);
    if (!same(df_floatsidf(si), (double)si) || !same(df_floatunsidf(ui), (double)ui) || !same(df_floatdidf(sl), (double)sl)
        || !same(df_floatundidf(ul), (double)ul)) { if (bad++ < 5) printf("cvt %d %u %lld %llu\n", si, ui, (long long)sl, (unsigned long long)ul); }
    if (a == a && a > -2147483649.0 && a < 2147483648.0 && df_fixdfsi(a) != (int32_t)a) { if (bad++ < 5) printf("fix %016llx\n", (unsigned long long)ua); }
    if (a == a && a > -1.0 && a < 4294967296.0 && df_fixunsdfsi(a) != (uint32_t)a) { if (bad++ < 5) printf("fixu %016llx\n", (unsigned long long)ua); }
    if (a == a && a > -9223372036854775808.0 - 1 && a < 9223372036854775808.0 && a >= -9223372036854775808.0 && df_fixdfdi(a) != (int64_t)a) { if (bad++ < 5) printf("fixdi %016llx\n", (unsigned long long)ua); }
    if (a == a && a > -1.0 && a < 18446744073709551616.0 && df_fixunsdfdi(a) != (uint64_t)a) { if (bad++ < 5) printf("fixudi %016llx\n", (unsigned long long)ua); }
    uint32_t uf = (uint32_t)ua; float f; memcpy(&f, &uf, 4); volatile float vf = f;
    if (!same(df_extendsfdf2(f), (double)vf)) { if (bad++ < 5) printf("ext %08x\n", uf); }
    if (!samef(df_truncdfsf2(a), (float)va)) { if (bad++ < 5) printf("trunc %016llx\n", (unsigned long long)ua); }
  }
  printf("bad %ld of %ld\n", bad, n);
  return bad != 0;
}
