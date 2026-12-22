/* gcc's small builtins laid as C: typed overflow and carries, clrsb, the bit counts over any
   width, the type class, the classification and comparison macros, roundings, infinities */
static volatile int im = 2147483647, k = 3;
static volatile double dz = 0.0, one = 1.0, big = 1e308, half = 2.5;
static volatile float fone = 1.0f;
static int calls;
static double once(double x) { calls++; return x; }
union U { int a; char b; };
struct S { int a; };

int main(void)
{
  int r = 0, i;
  unsigned u, co;
  long l;
  long long ll;
  double inf = big * 10, nan = inf - inf;
  char ar[4];
  struct S st;
  union U un;
  r += __builtin_sadd_overflow(im, 1, &i) && i == -2147483647 - 1;
  r += !__builtin_umull_overflow(3ul, 5ul, (unsigned long *) &l) && l == 15;
  r += __builtin_addc(4294967295u, 1u, 1u, &co) == 1u && co == 1;
  r += __builtin_subc(0u, 1u, 0u, &co) == 4294967295u && co == 1;
  r += __builtin_clrsb(0) == 31 && __builtin_clrsb(-1) == 31 && __builtin_clrsb(1) == 30 && __builtin_clrsbll(-2ll) == 62;
  r += __builtin_clzg((unsigned char) 1) == 7 && __builtin_ctzg((unsigned short) 8) == 3
       && __builtin_clzg(0u, 32) == 32 && __builtin_popcountg((unsigned char) 255) == 8
       && __builtin_parityg(7u) == 1 && __builtin_ffsg((signed char) -128) == 8
       && __builtin_clrsbg((signed char) -1) == 7 && __builtin_clzimax(1ll) == 63;
  r += __builtin_classify_type(k) == 1 && __builtin_classify_type(half) == 8 && __builtin_classify_type(ar) == 5
       && __builtin_classify_type(st) == 12 && __builtin_classify_type(un) == 13 && __builtin_classify_type(&st) == 5;
  r += __builtin_fpclassify(10, 11, 12, 13, 14, one) == 12 && __builtin_fpclassify(10, 11, 12, 13, 14, dz) == 14
       && __builtin_fpclassify(10, 11, 12, 13, 14, nan) == 10 && __builtin_fpclassify(10, 11, 12, 13, 14, fone) == 12;
  r += __builtin_isfinite(one) && !__builtin_isfinite(inf) && __builtin_isnormal(fone) && !__builtin_isnormal(dz)
       && __builtin_isinf_sign(-inf) == -1 && __builtin_isinf_sign(inf) == 1 && __builtin_isinf_sign(one) == 0;
  r += __builtin_isless(one, half) && !__builtin_isgreater(nan, one) && __builtin_isunordered(one, nan)
       && __builtin_islessgreater(once(one), once(half)) && calls == 2 && !__builtin_islessgreater(one, one);
  /* constant operands: gcc folds them, the battery's reference links no libm */
  r += __builtin_iceil(2.5) == 3 && __builtin_ifloor(2.5) == 2 && __builtin_lfloorf(-0.5f) == -1
       && __builtin_iround(2.5) == 3 && __builtin_llceil(2.5) == 3;
  r += __builtin_huge_val() == inf && __builtin_inff() == (float) inf && __builtin_powi(half, 2) == 6.25;
  r += __builtin_expect_with_probability(k, 3, 0.9) == 3 && __builtin_speculation_safe_value(k) == 3;
  if (r != 13) __builtin_abort();
  return r;                              /* 13 */
}
