/* avr's soft float held to a host's binary32 hardware: every op over special, near-one, tiny and
 * random operands; a nan matches any nan. 0 is agreement */
#include <stdio.h>
#include <stdint.h>
#include <string.h>
#define SF(n) sf_##n
#include "../../src/apps/moon/lib/avr/sfpack.c"
#include "../../src/apps/moon/lib/avr/sfadd.c"
#include "../../src/apps/moon/lib/avr/sfmul.c"
#include "../../src/apps/moon/lib/avr/sfdiv.c"
#include "../../src/apps/moon/lib/avr/sfcmp.c"
#include "../../src/apps/moon/lib/avr/sfcvt.c"
static uint64_t st = 88172645463325252ULL;
static uint32_t rnd(void) { st ^= st << 13; st ^= st >> 7; st ^= st << 17; return (uint32_t)st; }
static uint32_t pick(void) {
  static const uint32_t sp[] = {0, 0x80000000, 0x7f800000, 0xff800000, 0x7fc00000, 1, 0x80000001, 0x7fffff, 0x800000, 0x7f7fffff, 0x3f800000, 0xbf800000, 0x00400000, 0x4b000000, 0x4f000000, 0xcf000000};
  uint32_t r = rnd();
  switch (r & 7) {
    case 0: return sp[rnd() % 16];
    case 1: return (rnd() & 0x807fffff) | ((uint32_t)(117 + rnd() % 20) << 23);   /* near one */
    case 2: return (rnd() & 0x80ffffff);                                         /* tiny */
    case 3: return (rnd() & 0x80000000) | ((uint32_t)(rnd() % 255) << 23) | (rnd() & 1 ? 0 : 0x7fffff);
    default: return rnd();
  }
}
static int same(float a, float b) { uint32_t x, y; memcpy(&x, &a, 4); memcpy(&y, &b, 4); return x == y || (a != a && b != b); }
static int sgn(int v) { return v < 0 ? -1 : v > 0; }
int main(void) {
  long bad = 0, n = 2000000;
  for (long i = 0; i < n; i++) {
    uint32_t ua = pick(), ub = pick(); float a, b; memcpy(&a, &ua, 4); memcpy(&b, &ub, 4);
    volatile float va = a, vb = b;
    if (!same(sf_addsf3(a, b), va + vb)) { if (bad++ < 5) printf("add %08x %08x\n", ua, ub); }
    if (!same(sf_subsf3(a, b), va - vb)) { if (bad++ < 5) printf("sub %08x %08x\n", ua, ub); }
    if (!same(sf_mulsf3(a, b), va * vb)) { if (bad++ < 5) printf("mul %08x %08x\n", ua, ub); }
    if (!same(sf_divsf3(a, b), va / vb)) { if (bad++ < 5) printf("div %08x %08x\n", ua, ub); }
    if ((sf_gtsf2(a, b) > 0) != (va > vb) || (sf_gesf2(a, b) >= 0) != (va >= vb) || (sf_ltsf2(a, b) < 0) != (va < vb)
        || (sf_lesf2(a, b) <= 0) != (va <= vb) || (sf_eqsf2(a, b) == 0) != (va == vb) || (sf_nesf2(a, b) != 0) != (va != vb)
        || (sf_unordsf2(a, b) != 0) != (va != va || vb != vb)) { if (bad++ < 5) printf("cmp %08x %08x\n", ua, ub); }
    int32_t si = (int32_t)rnd() >> (rnd() % 32); uint32_t ui = rnd() >> (rnd() % 32);
    if (!same(sf_floatsisf(si), (float)si) || !same(sf_floatunsisf(ui), (float)ui)) { if (bad++ < 5) printf("cvt %d %u\n", si, ui); }
    if (a == a && a > -2147483648.0f && a < 2147483648.0f && sf_fixsfsi(a) != (int32_t)a) { if (bad++ < 5) printf("fix %08x\n", ua); }
    if (a == a && a >= 0 && a < 4294967296.0f && sf_fixunssfsi(a) != (uint32_t)a) { if (bad++ < 5) printf("fixu %08x\n", ua); }
  }
  printf("bad %ld of %ld\n", bad, n);
  return bad != 0;
}
