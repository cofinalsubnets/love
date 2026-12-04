/* a binary128 long double bit for bit: literals, constants folded at compile time against the same
 * operations at run time, conversions at their edges, NaN's compares, signed zero. where long
 * double is not binary128 nothing runs. each miss adds 1: the exit code is the miss count. */

#include <float.h>

typedef unsigned long long u64;
static int bad;

#if LDBL_MANT_DIG == 113
union q { long double f; u64 w[2]; };
static void bits(long double x, u64 hi, u64 lo)
{
	union q u;
	u.f = x;
	bad += u.w[1] != hi || u.w[0] != lo;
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
#if LDBL_MANT_DIG == 113
	volatile long double one = 1, three = 3, zero = 0;
	long double nan = zero / zero, x;
	u64 m = ~0ull;

	bits(third, 0x3ffd555555555555ull, 0x5555555555555555ull);
	bits(divq(one, three), 0x3ffd555555555555ull, 0x5555555555555555ull);
	bits(tenth, 0x3ffb999999999999ull, 0x999999999999999aull);
	bits(id(0.1L), 0x3ffb999999999999ull, 0x999999999999999aull);
	bits(eps, 0x3f8f000000000000ull, 0);
	bits(negz, 0x8000000000000000ull, 0);
	bits(-id(0), 0x8000000000000000ull, 0);
	bits(big, 0x403effffffffffffull, 0xfffe000000000000ull);
	bits((long double)m, 0x403effffffffffffull, 0xfffe000000000000ull);
	bits(vals[2], 0x73e6a3750647fcabull, 0x18c21ab905450cc3ull);
	bits(LDBL_MAX, 0x7ffeffffffffffffull, 0xffffffffffffffffull);
	bits(LDBL_MIN, 0x0001000000000000ull, 0);
	bits(one / zero, 0x7fff000000000000ull, 0);
	bits((long double)0.1, 0x3ffb999999999999ull, 0xa000000000000000ull);
	bad += (double)tenth != 0.1;
	bad += (float)third != 1.0f / 3;
	bad += (u64)big != m;
	bad += (long long)-vals[1] != 2;
	bad += (unsigned)(three * 1e9L) != 3000000000u;
#ifdef __SIZEOF_INT128__
	bad += (__int128)(vals[2] / vals[2] * 1e30L) != (__int128)1000000000000000ll * 1000000000000000ll;
#endif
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
