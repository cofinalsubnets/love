/* src/apps/moon/lib/moonlibc/math/xf.c -- x87's long double to and from __int128, by libgcc's
 * names, which gcc's objects call too. the rest of x87's arithmetic is the hardware's, laid inline */
#if __LDBL_MANT_DIG__ == 64 && defined(__SIZEOF_INT128__)
typedef unsigned __int128 u128;
union xu { long double f; struct { unsigned long long m; unsigned short se; } w; };

/* |x| toward zero; past 2^128 undefined, as C's conversion is */
static u128 xmag(long double x)
{
	union xu u;
	u.f = x;
	int e = (u.w.se & 0x7fff) - 16383 - 63;
	u128 m = u.w.m;
	return e >= 0 ? (e > 64 ? 0 : m << e) : (e <= -64 ? 0 : m >> -e);
}
__int128 __fixxfti(long double x) { u128 m = xmag(x); return x < 0 ? -(__int128)m : (__int128)m; }
u128 __fixunsxfti(long double x) { return x < 0 ? 0 : xmag(x); }
/* the high word times 2^64 is exact, so the sum rounds once */
long double __floatuntixf(u128 v) { return (long double)(unsigned long long)(v >> 64) * 0x1p64L + (long double)(unsigned long long)v; }
long double __floattixf(__int128 v)
{
	long double r = __floatuntixf(v < 0 ? -(u128)v : (u128)v);
	return v < 0 ? -r : r;
}
#endif
