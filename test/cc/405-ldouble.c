/* long double is its own type: _Generic and types_compatible_p tell it from double, an L literal
 * is one, and it ranks above double. where it is double-sized (arm, mips, xtensa, avr) it lays as
 * a double does, in a struct too; elsewhere those checks pass as given. values are exact in
 * binary64. each check adds 1: the exit code is the pass count. */

#include <float.h>
#include <stdarg.h>
#include <stddef.h>

struct ld { char c; long double d; int i; };
struct db { char c; double d; int i; };

static long double ldsum(int n, ...)
{
	va_list ap;
	long double s = 0;
	va_start(ap, n);
	while (n--)
		s += va_arg(ap, long double);
	va_end(ap);
	return s;
}

static long double mul(long double a, long double b) { return a * b; }

int main(void)
{
	long double a = 1.5L, b = 2.25L;
	struct ld s = { 1, 2.5L, 3 };
	long double v[3] = { 0.5L, 1, 2 };
	__typeof__(1.0L) t = 4;
	int dsz = LDBL_MANT_DIG != DBL_MANT_DIG;   /* long double is not double-sized here */
	int r = 0;

	r += _Generic((long double)1, long double: 1, double: 0, default: 0);
	r += _Generic(1.0L, long double: 1, default: 0);
	r += _Generic(1.0, long double: 0, default: 1);
	r += !__builtin_types_compatible_p(long double, double);
	r += __builtin_types_compatible_p(long double, __typeof__(t));
	r += _Generic(a + 1.0, long double: 1, default: 0);   /* ranks above double */
	r += _Generic(a + 1, long double: 1, default: 0);
	r += mul(a, b) == 3.375L;
	r += (long double)3 / 2 == 1.5L;
	r += (int)(a * 4) == 6;
	r += a + 0.5 == 2.0L && a < b;
	r += ldsum(3, 1.5L, 2.5L, 4.0L) == 8.0L;
	r += s.c == 1 && s.d == 2.5L && s.i == 3;
	r += v[0] + v[1] + v[2] == 3.5L && sizeof v == 3 * sizeof(long double);
	r += sizeof(long double) >= sizeof(double);
	r += dsz || sizeof(long double) == sizeof(double);
	r += dsz || _Alignof(long double) == _Alignof(double);
	r += dsz || (offsetof(struct ld, d) == offsetof(struct db, d) && sizeof(struct ld) == sizeof(struct db));
	return r;
}
