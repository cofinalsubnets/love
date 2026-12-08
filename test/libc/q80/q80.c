/* test/libc/q80/q80.c -- long double where it is x87's: strtold, printf and scanf's L, ldexpl,
 * frexpl, nexttoward(f) and the class macros, printed as text and bits. libc.sh holds mooncc's
 * x64 answers to the host glibc's and its i386 ones to gcc -m32's */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include <float.h>

static unsigned long long rs = 0x9e3779b97f4a7c15ULL;
static unsigned long long rnd(void) { rs ^= rs << 13; rs ^= rs >> 7; rs ^= rs << 17; return rs; }
/* sign and exponent, and the 64-bit significand, its integer bit explicit */
static long double mk(unsigned se, unsigned long long m) {
  long double v; memset(&v, 0, sizeof v); memcpy(&v, &m, 8); unsigned short s = (unsigned short) se; memcpy((char *) &v + 8, &s, 2); return v; }
#define QTMIN mk(0, 1)                    /* the least subnormal */
static void bits(char const *tag, long double v) {
  unsigned long long m; unsigned short s; memcpy(&m, &v, 8); memcpy(&s, (char *) &v + 8, 2);
  printf("%s %04x%016llx\n", tag, s, m); }

static char const *strs[] = {
  "0", "-0", "1", "0.1", "-2.5", "3.14159265358979323846264338327950288419716939937510",
  "1e4932", "1.18973149535723176502e4932", "1.18973149535723176503e4932",
  "1.2e4932", "1e5000", "3.36210314311209350626e-4932",
  "3.64519953188247460253e-4951", "1.8e-4951", "1.9e-4951", "1e-5000",
  "1.0000000000000000000542", "1.000000000000000000054210108624275221700372640043497085571289062500000000001",
  "0x1.fffffffffffffffep+16383", "0x1p-16445", "0x1.8p1", "0x.8", "0x", "0xg",
  "  +42.5e-1xyz", "inf", "-Infinity", "nan", "1e", "1e+", ".5", "5.", ".", "-", "123456789012345678901234567890123456789012345678901234567890",
  "9007199254740993", "4.9406564584124654e-324", "2.2250738585072014e-308", "1.7976931348623157e308",
  "0.000000000000000000000000000000000000000000000000000000000000000000000000000000000001234",
  "6.72420628622418701252e-4932", };

static char const *fmts[] = { "%La", "%.3La", "%.0La", "%LA", "%Le", "%.21Le", "%.25Lg", "%Lf",
  "%.50Lf", "%Lg", "%#.0Lf", "%+-14.3Le", "%010.2Lf", "%.0Le", "%#Lg", "%.1Lg", "%.1La", "%.17La" };

int main(void) {
  printf("mant %d dig %d max_exp %d min_exp %d\n", LDBL_MANT_DIG, LDBL_DIG, LDBL_MAX_EXP, LDBL_MIN_EXP);
  for (unsigned i = 0; i < sizeof strs / sizeof *strs; i++) {
    char *e; long double v = strtold(strs[i], &e);
    printf("strtold \"%s\" end %d ", strs[i], (int) (e - strs[i])); bits("", v); }

  long double vals[] = { 0.0L, -0.0L, 1.0L, -1.5L, 0.1L, 1.0L / 3, 2.5L, 3.5L, 0.5L, 1e30L, 123456.789L,
    LDBL_MAX, LDBL_MIN, QTMIN, LDBL_EPSILON, 9.999999L, 0.00012345L, 1e-30L,
    mk(0x7fff, 1ULL << 63), mk(0xffff, 1ULL << 63), mk(0x7fff, 3ULL << 62),
    mk(0, 0x7fffffffffffffffULL), mk(0x3fff, 0x8000000000000001ULL),
    mk(0x3fff, 0x8800000000000001ULL), mk(0x3fff, 0xf800000000000000ULL), mk(0x3fff, 0xfffffffffffffff8ULL) };
  for (unsigned i = 0; i < sizeof vals / sizeof *vals; i++)
    for (unsigned j = 0; j < sizeof fmts / sizeof *fmts; j++) {
      printf("[%s] ", fmts[j]); printf(fmts[j], vals[i]); printf("\n"); }
  printf("%.0Lf\n", LDBL_MAX);
  printf("%.16500Lf\n", QTMIN);
  printf("%.11600Le\n", -QTMIN);
  printf("%2$Lf %1$d %3$.3Le\n", 7, 2.25L, 1e100L);

  /* random bits, the integer bit as the exponent says: the shortest-sure 21 digits, read back */
  for (int i = 0; i < 1500; i++) {
    unsigned se = (unsigned) (rnd() & 0xffff); unsigned long long m = rnd();
    if ((se & 0x7fff) == 0x7fff) se ^= 1 << 14;
    m = (se & 0x7fff) ? m | 1ULL << 63 : m & ~(1ULL << 63);
    long double v = mk(se, m);
    char b[128]; snprintf(b, sizeof b, "%.21Le", v);
    long double w = strtold(b, 0);
    printf("%s %s ", b, memcmp(&v, &w, 10) ? "DIFF" : "same"); bits("", w);
    if (i % 50 == 0) { printf("%.30Lg %La\n", v, v); } }
  /* random decimals, mostly between the doubles */
  for (int i = 0; i < 1500; i++) {
    char b[96]; int n = 1 + (int) (rnd() % 30), k = 0;
    if (rnd() & 1) b[k++] = '-';
    for (int j = 0; j < n; j++) { b[k++] = (char) ('0' + rnd() % 10); if (j == 0) b[k++] = '.'; }
    k += sprintf(b + k, "e%d", (int) (rnd() % 9900) - 4950);
    b[k] = 0;
    printf("%s ", b); bits("", strtold(b, 0)); }
  /* ties: past 2^64 the gap is 2, so an even integer plus one is a midpoint; under it the gap
     is 1 and n.5 is one. each rounds to even, and a nonzero digit past it rounds up */
  for (int i = 0; i < 40; i++) {
    unsigned long long m = rnd() | 1ULL << 63;
    long double a = mk(0x403f, m);
    char t[80]; int k = snprintf(t, sizeof t, "%.0Lf", a);
    t[k - 1]++;
    printf("tie2 %s ", t); bits("", strtold(t, 0));
    long double c = mk(0x403e, m);
    k = snprintf(t, sizeof t, "%.0Lf.5", c);
    printf("tie1 %s ", t); bits("", strtold(t, 0));
    strcpy(t + k, "000000000000000000000000000000000000001");
    printf("tie1+ %s ", t); bits("", strtold(t, 0)); }

  /* scanf */
  { long double a, b, c, d; double x;
    int n = sscanf("1.0000000000000000001 -2e-4940 0x1.8p+3 inf 0.1", "%Lf %Le %La %Lg %lf", &a, &b, &c, &d, &x);
    printf("sscanf %d ", n); bits("a", a); bits("b", b); bits("c", c); bits("d", d); printf("x %.17g\n", x); }

  /* the exponent, the neighbours, the classes */
  long double ex[] = { 1.0L, -0.75L, LDBL_MAX, LDBL_MIN, QTMIN, 3 * QTMIN, 1e-4940L, 0.0L, -0.0L,
                       mk(0x7fff, 1ULL << 63), mk(0x7fff, 3ULL << 62) };
  int sh[] = { 0, 1, -1, 100, -16000, 16383, -16445, 40000, -40000, 64, -64 };
  for (unsigned i = 0; i < sizeof ex / sizeof *ex; i++) {
    int e; long double f = frexpl(ex[i], &e);
    printf("frexpl %d e %d ", i, e); bits("", f);
    for (unsigned j = 0; j < sizeof sh / sizeof *sh; j++) { printf("ldexpl %d %d ", i, sh[j]); bits("", ldexpl(ex[i], sh[j])); }
    printf("class %d %d %d %d %d %d %d\n", fpclassify(ex[i]), isinf(ex[i]), isnan(ex[i]), isfinite(ex[i]),
           isnormal(ex[i]), signbit(ex[i]) != 0, fpclassify((double) ex[i])); }
  double ds[] = { 1.0, -1.0, 0.0, 1e308, 4.9e-324, 1.0 / 0.0 };
  long double ts[] = { 1.0L + LDBL_EPSILON, 1.0L - LDBL_EPSILON, 2.0L, -2.0L, 0.0L, -0.0L, LDBL_MAX, -LDBL_MAX, 1.0L };
  for (unsigned i = 0; i < sizeof ds / sizeof *ds; i++)
    for (unsigned j = 0; j < sizeof ts / sizeof *ts; j++)
      printf("nexttoward %a %a %a\n", ds[i], nexttoward(ds[i], ts[j]), (double) nexttowardf((float) ds[i], ts[j]));
  return 0; }
