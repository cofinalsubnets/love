/* the gcc-shaped predefines (<stdint>/<limits>/<float.h> names); __LDBL_* answer double's,
 * binary128's, x87's or avr's binary64, as long double is laid; __LINE__ counts the TU from 1. each check adds 1: the exit
 * code is the pass count. */

#include <float.h>

extern int printf(const char *, ...);

union endian { int i; char c[4]; };

int main(void)
{
	__SIZE_TYPE__ s = (__SIZE_TYPE__)-1;
	__WCHAR_TYPE__ w = (__WCHAR_TYPE__)-1;
	__INT64_TYPE__ b = -1;
	union endian u;
	double e = __DBL_EPSILON__;
	int r = 0;

	u.i = 1;
	r += sizeof(__SIZE_TYPE__) == sizeof(void *);
	r += sizeof(__PTRDIFF_TYPE__) == sizeof(void *);
	r += sizeof(__INT8_TYPE__) == 1 && sizeof(__INT16_TYPE__) == 2;
	r += sizeof(__INT32_TYPE__) == 4 && sizeof(__INT64_TYPE__) == 8;
	r += sizeof(__INTMAX_TYPE__) == 8 && sizeof(__INTPTR_TYPE__) == sizeof(void *);
	r += s > 0;                       /* size_t is unsigned */
	r += b < 0 && b == -1;
	r += (__WCHAR_MAX__ > 0x7fffffff) == (w > 0);   /* the wchar fork agrees with itself (clang carries no __WCHAR_MIN__) */
	r += __CHAR_BIT__ == 8;
	r += __SCHAR_MAX__ == 127 && __SHRT_MAX__ == 32767;
	r += __UINT32_MAX__ == 4294967295U;
	r += __INT64_MAX__ == __INTMAX_MAX__;
	r += __UINT64_C(0xffffffff) * 4 == 0x3fffffffcUL;   /* the C macro widens */
	r += __INT64_C(1) << 40 == 1099511627776LL;
	r += (u.c[0] == 1) == (__BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__);
	r += 1.0 + e > 1.0 && 1.0 + e / 4 == 1.0;   /* DBL_EPSILON is the real ulp */
	r += __FLT_MANT_DIG__ == 24 && __DBL_MANT_DIG__ == 53;
#ifdef __mooncc__
#if defined __x86_64__ || defined __i386__
	r += __LDBL_MANT_DIG__ == (sizeof(long double) == sizeof(double) ? __DBL_MANT_DIG__ : 64);
#else
	r += __LDBL_MANT_DIG__ == (sizeof(long double) == sizeof(double) ? __DBL_MANT_DIG__ : sizeof(long double) == 8 ? 53 : 113);
#endif
#else
	r += 1;                           /* gcc's long double is its own */
#endif
	r += __FLT_RADIX__ == 2 && __DBL_DIG__ == 15;
	/* <float.h> tells the same story as the predefines, its LDBL_MAX finite */
	r += LDBL_MANT_DIG == __LDBL_MANT_DIG__ && DBL_MANT_DIG == __DBL_MANT_DIG__
	     && FLT_MANT_DIG == __FLT_MANT_DIG__;
	r += LDBL_MAX / 2 < LDBL_MAX && DBL_MAX / 2 < DBL_MAX;   /* both FINITE */
#ifdef __LP64__
	r += sizeof(long) == 8 && sizeof(void *) == 8;
#else
	r += sizeof(long) == 4;
#endif
	r += __LINE__ == 52;              /* TRUE lines: no -D skew (this IS line 52) */
	return r;
}
