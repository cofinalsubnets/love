/* src/apps/moon/lib/moonlibc/math/hf.c -- binary16 and bfloat16 to and from the wider formats,
 * by the names clang and gcc call: __extendhfsf2 and the trunc*fhf2 family, arm's __gnu_ and
 * __aeabi_ pairs, which take and answer bits in the core registers, and the trunc*fbf2 family.
 * round to nearest, ties to even; a nan keeps its payload's top bits, quieted. no code here does
 * a 16-bit float's arithmetic, which would lower back into this file */
#if !defined(__AVR__)

typedef unsigned long long u64;

/* a 16-bit format of p significand bits and exponent bias b from its sign s (0 or 0x8000),
 * unbiased exponent e and a significand m whose leading one is bit 63, sticky set when bits
 * below m are lost: binary16 is p 11 b 15, bfloat16 p 8 b 127 */
static unsigned short fround(unsigned s, int e, u64 m, int sticky, int p, int b)
{
	unsigned inf = (unsigned)(2 * b + 1) << (p - 1);
	int emin = 1 - b;
	if (e > b)
		return s | inf;
	int k = e >= emin ? p : e - emin + p;      /* the significand bits kept */
	if (k < 0)
		return s;
	int sh = 64 - k;
	u64 q = sh == 64 ? 0 : m >> sh;
	int half = (int)(m >> (sh - 1) & 1);
	int low = sticky || (m & ((1ull << (sh - 1)) - 1)) != 0;
	q += half && (low || (q & 1));
	if (e < emin)                              /* subnormal: a carry to the hidden bit is the least normal */
		return s | (unsigned)q;
	if (q == 1ull << p)
		q >>= 1, e++;
	if (e > b)
		return s | inf;
	return s | (unsigned)(e + b) << (p - 1) | (unsigned)(q - (1ull << (p - 1)));
}
static unsigned short hround(unsigned s, int e, u64 m, int sticky) { return fround(s, e, m, sticky, 11, 15); }
static unsigned short bround(unsigned s, int e, u64 m, int sticky) { return fround(s, e, m, sticky, 8, 127); }

static unsigned hfrom32(unsigned u)
{
	unsigned s = u >> 16 & 0x8000, e = u >> 23 & 0xff, f = u & 0x7fffff;
	if (e == 255)
		return s | 0x7c00 | (f ? 0x200 | f >> 13 : 0);
	if (e == 0)                                /* zero, or a subnormal far under binary16's least */
		return s;
	return hround(s, (int)e - 127, 1ull << 63 | (u64)f << 40, 0);
}

static unsigned hfrom64(u64 u)
{
	unsigned s = (unsigned)(u >> 48) & 0x8000, e = (unsigned)(u >> 52) & 0x7ff;
	u64 f = u & 0xfffffffffffffull;
	if (e == 2047)
		return s | 0x7c00 | (f ? 0x200 | (unsigned)(f >> 42) : 0);
	if (e == 0)
		return s;
	return hround(s, (int)e - 1023, 1ull << 63 | f << 11, 0);
}

static unsigned hto32(unsigned h)
{
	unsigned s = (h & 0x8000) << 16, e = h >> 10 & 31, f = h & 0x3ff;
	if (e == 31)
		return s | 0x7f800000 | (f ? 0x400000 | f << 13 : 0);
	if (e == 0) {
		if (f == 0)
			return s;
		e = 1;                                 /* a subnormal normalized: f * 2^-24 */
		while (!(f & 0x400))
			f <<= 1, e--;
		f &= 0x3ff;
	}
	return s | (e + 112) << 23 | f << 13;
}

union hu { _Float16 h; unsigned short u; };
union fu { float f; unsigned u; };
union du { double d; u64 u; };

float __extendhfsf2(_Float16 h) { union hu a; a.h = h; union fu r; r.u = hto32(a.u); return r.f; }
double __extendhfdf2(_Float16 h) { return __extendhfsf2(h); }
_Float16 __truncsfhf2(float f) { union fu a; a.f = f; union hu r; r.u = (unsigned short)hfrom32(a.u); return r.h; }
_Float16 __truncdfhf2(double d)
{
	union hu r;
#if __DBL_MANT_DIG__ == 24
	union fu a; a.f = d; r.u = (unsigned short)hfrom32(a.u);
#else
	union du a; a.d = d; r.u = (unsigned short)hfrom64(a.u);
#endif
	return r.h;
}

#if __LDBL_MANT_DIG__ == 64
union xu { long double f; struct { u64 m; unsigned short se; } w; };
_Float16 __truncxfhf2(long double x)
{
	union xu a; a.f = x;
	unsigned s = a.w.se & 0x8000, e = a.w.se & 0x7fff;
	union hu r;
	if (e == 0x7fff) {
		u64 f = a.w.m << 1;
		r.u = (unsigned short)(s | 0x7c00 | (f ? 0x200 | (unsigned)(f >> 55) : 0));
	} else
		r.u = (unsigned short)(e == 0 || !(a.w.m >> 63) ? s : hround(s, (int)e - 16383, a.w.m, 0));
	return r.h;
}
long double __extendhfxf2(_Float16 h) { return __extendhfsf2(h); }
#elif __LDBL_MANT_DIG__ == 113
union tu { long double f; struct { u64 lo, hi; } w; };
_Float16 __trunctfhf2(long double x)
{
	union tu a; a.f = x;
	unsigned s = (unsigned)(a.w.hi >> 48) & 0x8000, e = (unsigned)(a.w.hi >> 48) & 0x7fff;
	u64 f = a.w.hi & 0xffffffffffffull;
	union hu r;
	if (e == 0x7fff)
		r.u = (unsigned short)(s | 0x7c00 | (f | a.w.lo ? 0x200 | (unsigned)(f >> 39) : 0));
	else
		r.u = (unsigned short)(e == 0 ? s : hround(s, (int)e - 16383, 1ull << 63 | f << 15 | a.w.lo >> 49,
		                                           (a.w.lo & ((1ull << 49) - 1)) != 0));
	return r.h;
}
long double __extendhftf2(_Float16 h) { return __extendhfsf2(h); }
#endif

/* bfloat16: a single's top half, so a single's subnormals reach it */
static unsigned bfrom32(unsigned u)
{
	unsigned s = u >> 16 & 0x8000, e = u >> 23 & 0xff, f = u & 0x7fffff;
	if (e == 255)
		return s | 0x7f80 | (f ? 0x40 | f >> 16 : 0);
	if (e == 0) {
		if (f == 0)
			return s;
		u64 m = (u64)f << 40;
		int x = -126;
		while (!(m >> 63))
			m <<= 1, x--;
		return bround(s, x, m, 0);
	}
	return bround(s, (int)e - 127, 1ull << 63 | (u64)f << 40, 0);
}

static unsigned bfrom64(u64 u)
{
	unsigned s = (unsigned)(u >> 48) & 0x8000, e = (unsigned)(u >> 52) & 0x7ff;
	u64 f = u & 0xfffffffffffffull;
	if (e == 2047)
		return s | 0x7f80 | (f ? 0x40 | (unsigned)(f >> 45) : 0);
	if (e == 0)
		return s;
	return bround(s, (int)e - 1023, 1ull << 63 | f << 11, 0);
}

union bu { __bf16 b; unsigned short u; };

float __extendbfsf2(__bf16 b) { union bu a; a.b = b; union fu r; r.u = (unsigned)a.u << 16; return r.f; }
__bf16 __truncsfbf2(float f) { union fu a; a.f = f; union bu r; r.u = (unsigned short)bfrom32(a.u); return r.b; }
__bf16 __truncdfbf2(double d)
{
	union bu r;
#if __DBL_MANT_DIG__ == 24
	union fu a; a.f = d; r.u = (unsigned short)bfrom32(a.u);
#else
	union du a; a.d = d; r.u = (unsigned short)bfrom64(a.u);
#endif
	return r.b;
}
#if __LDBL_MANT_DIG__ == 64
__bf16 __truncxfbf2(long double x)
{
	union xu a; a.f = x;
	unsigned s = a.w.se & 0x8000, e = a.w.se & 0x7fff;
	union bu r;
	if (e == 0x7fff) {
		u64 f = a.w.m << 1;
		r.u = (unsigned short)(s | 0x7f80 | (f ? 0x40 | (unsigned)(f >> 58) : 0));
	} else
		r.u = (unsigned short)(e == 0 || !(a.w.m >> 63) ? s : bround(s, (int)e - 16383, a.w.m, 0));
	return r.b;
}
#elif __LDBL_MANT_DIG__ == 113
__bf16 __trunctfbf2(long double x)
{
	union tu a; a.f = x;
	unsigned s = (unsigned)(a.w.hi >> 48) & 0x8000, e = (unsigned)(a.w.hi >> 48) & 0x7fff;
	u64 f = a.w.hi & 0xffffffffffffull;
	union bu r;
	if (e == 0x7fff)
		r.u = (unsigned short)(s | 0x7f80 | (f | a.w.lo ? 0x40 | (unsigned)(f >> 42) : 0));
	else
		r.u = (unsigned short)(e == 0 ? s : bround(s, (int)e - 16383, 1ull << 63 | f << 15 | a.w.lo >> 49,
		                                           (a.w.lo & ((1ull << 49) - 1)) != 0));
	return r.b;
}
#endif

#if defined(__arm__)
/* the base AAPCS's: bits in r0 (a double's in r0:r1) on a hard-float target too */
unsigned __gnu_h2f_ieee(unsigned short h) { return hto32(h); }
unsigned short __gnu_f2h_ieee(unsigned f) { return (unsigned short)hfrom32(f); }
unsigned short __gnu_d2h_ieee(u64 d) { return (unsigned short)hfrom64(d); }
unsigned __aeabi_h2f(unsigned short h) { return hto32(h); }
unsigned short __aeabi_f2h(unsigned f) { return (unsigned short)hfrom32(f); }
unsigned short __aeabi_d2h(u64 d) { return (unsigned short)hfrom64(d); }
#endif
#endif
