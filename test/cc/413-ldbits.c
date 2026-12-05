/* a binary128, x87 or avr's binary64 long double bit for bit: literals, constants folded at compile
 * time against the same operations at run time, conversions at their edges, NaN's compares, signed
 * zero. where long double is a double nothing runs. each miss adds 1: the exit code is the miss count. */

#include <float.h>

typedef unsigned long long u64;
static int bad;

#if LDBL_MANT_DIG == 113 || LDBL_MANT_DIG == 64 || LDBL_MANT_DIG == 53 && DBL_MANT_DIG == 24
union q { long double f; u64 w[LDBL_MANT_DIG == 53 ? 1 : 2]; };
/* x87's: the sign and exponent's 16 bits above the significand, the rest padding. avr's one
 * word is lo, hi 0 */
static void bits(long double x, u64 hi, u64 lo)
{
	union q u;
	u.f = x;
	bad += (LDBL_MANT_DIG == 53 ? 0 : LDBL_MANT_DIG == 64 ? u.w[1] & 0xffff : u.w[1]) != hi || u.w[0] != lo;
}
static long double third = 1.0L / 3;
static long double tenth = 0.1L;
static long double eps = LDBL_EPSILON;
static long double negz = -0.0L;
static long double big = 18446744073709551615.0L;
static long double vals[3] = { 1, -2.5L, 1e4000L };
static long double id(long double x) { return x; }
static long double divq(long double a, long double b) { return a / b; }
static long double sum(int n, ...)
{
	__builtin_va_list ap;
	long double s = 0;
	__builtin_va_start(ap, n);
	while (n--)
		s += __builtin_va_arg(ap, long double);
	__builtin_va_end(ap);
	return s;
}
#endif

int main(void)
{
#if LDBL_MANT_DIG == 113 || LDBL_MANT_DIG == 64 || LDBL_MANT_DIG == 53 && DBL_MANT_DIG == 24
	volatile long double one = 1, three = 3, zero = 0;
	long double nan = zero / zero, x;
	u64 m = ~0ull;

#if LDBL_MANT_DIG == 64
	bits(third, 0x3ffd, 0xaaaaaaaaaaaaaaabull);
	bits(divq(one, three), 0x3ffd, 0xaaaaaaaaaaaaaaabull);
	bits(one - three, 0xc000, 0x8000000000000000ull);   /* the operands' order, at run time */
	bits(three * three - one, 0x4002, 0x8000000000000000ull);
	bits(tenth, 0x3ffb, 0xcccccccccccccccdull);
	bits(id(0.1L), 0x3ffb, 0xcccccccccccccccdull);
	bits(eps, 0x3fc0, 0x8000000000000000ull);
	bits(negz, 0x8000, 0);
	bits(-id(0), 0x8000, 0);
	bits(big, 0x403e, 0xffffffffffffffffull);
	bits((long double)m, 0x403e, 0xffffffffffffffffull);
	bits((long double)~0ull, 0x403e, 0xffffffffffffffffull);
	bits(vals[2], 0x73e6, 0xd1ba8323fe558c61ull);
	bits(LDBL_MAX, 0x7ffe, 0xffffffffffffffffull);
	bits(LDBL_MIN, 0x0001, 0x8000000000000000ull);
	bits(one / zero, 0x7fff, 0x8000000000000000ull);
	bits((long double)0.1, 0x3ffb, 0xccccccccccccd000ull);
#ifdef __SIZEOF_INT128__
	bits((long double)((__int128)1 << 100 | 3), 0x4063, 0x8000000000000000ull);
	bad += (__int128)(long double)((__int128)1 << 100 | 3) != (__int128)1 << 100;
	bad += (__int128)-1e20L != -(__int128)100000000000000000000.0L;
	bad += (unsigned __int128)(three * 0x1p120L) != (unsigned __int128)3 << 120;
	bits((long double)((unsigned __int128)~0ull << 60), 0x407a, 0xffffffffffffffffull);
#endif
#elif LDBL_MANT_DIG == 53
	/* avr's: a double is a float's, so (long double)0.1 widens 0.1f */
	bits(third, 0, 0x3fd5555555555555ull);
	bits(divq(one, three), 0, 0x3fd5555555555555ull);
	bits(one - three, 0, 0xc000000000000000ull);
	bits(three * three - one, 0, 0x4020000000000000ull);
	bits(tenth, 0, 0x3fb999999999999aull);
	bits(id(0.1L), 0, 0x3fb999999999999aull);
	bits(eps, 0, 0x3cb0000000000000ull);
	bits(negz, 0, 0x8000000000000000ull);
	bits(-id(0), 0, 0x8000000000000000ull);
	bits(big, 0, 0x43f0000000000000ull);
	bits((long double)m, 0, 0x43f0000000000000ull);
	bits((long double)(m >> 11), 0, 0x433fffffffffffffull);
	bits(LDBL_MAX, 0, 0x7fefffffffffffffull);
	bits(LDBL_MIN, 0, 0x0010000000000000ull);
	bits(one / zero, 0, 0x7ff0000000000000ull);
	bits((long double)0.1, 0, 0x3fb99999a0000000ull);
	bits((long double)-7L, 0, 0xc01c000000000000ull);
	bad += (long)(three * 1e5L) != 300000L || (unsigned long)(three * 1e9L) != 3000000000ul;
	bad += (u64)(m >> 11) != (u64)(long double)(m >> 11);
#else
	bits(third, 0x3ffd555555555555ull, 0x5555555555555555ull);
	bits(divq(one, three), 0x3ffd555555555555ull, 0x5555555555555555ull);
	bits(tenth, 0x3ffb999999999999ull, 0x999999999999999aull);
	bits(id(0.1L), 0x3ffb999999999999ull, 0x999999999999999aull);
	bits(eps, 0x3f8f000000000000ull, 0);
	bits(negz, 0x8000000000000000ull, 0);
	bits(-id(0), 0x8000000000000000ull, 0);
	bits(big, 0x403effffffffffffull, 0xfffe000000000000ull);
	bits((long double)m, 0x403effffffffffffull, 0xfffe000000000000ull);
	bits((long double)~0ull, 0x403effffffffffffull, 0xfffe000000000000ull);
	bits(vals[2], 0x73e6a3750647fcabull, 0x18c21ab905450cc3ull);
	bits(LDBL_MAX, 0x7ffeffffffffffffull, 0xffffffffffffffffull);
	bits(LDBL_MIN, 0x0001000000000000ull, 0);
	bits(one / zero, 0x7fff000000000000ull, 0);
	bits((long double)0.1, 0x3ffb999999999999ull, 0xa000000000000000ull);
#ifdef __SIZEOF_INT128__
	bad += (__int128)(vals[2] / vals[2] * 1e30L) != (__int128)1000000000000000ll * 1000000000000000ll;
#endif
#endif
	bad += (double)tenth != 0.1;
	bad += (float)third != 1.0f / 3;
	bad += LDBL_MANT_DIG != 53 && (u64)big != m;   /* binary64 rounds it to 2^64 */
	bad += (long long)-vals[1] != 2;
	bad += (__UINT32_TYPE__)(three * 1e9L) != 3000000000u;
	bad += !(nan != nan) + (nan == nan) + (nan < one) + (nan >= one);
	bad += !(negz == 0) + !(one > negz) + !!negz + !one;
	bad += !(sum(3, 0.5L, 1.0L, third) == 1.5L + third);
	x = 1;
	x += 0.5L;
	x *= 4;
	x--;
	bad += x != 5;
	bad += 1.0L + LDBL_EPSILON == 1.0L || 1.0L + LDBL_EPSILON / 2 != 1.0L;
#endif
	return bad;
}
