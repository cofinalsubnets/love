/* va_arg of what rides the sse file or both files: float and mixed structs, _Complex, __int128,
 * after the gp file, the sse file or both are spent; va_copy midway, a va_list passed on, a
 * discarded va_arg, the list read through an expression once. each check adds 1 to the exit code. */

#include <stdarg.h>

/* a complex is laid as an array of its two parts */
#define RE(t, z) (((t *)&(z))[0])
#define IM(t, z) (((t *)&(z))[1])

struct f3 { float a, b, c; };
struct d2 { double a, b; };
struct di { double a; int b; };
struct ld { long a; double b; };
struct ffi { float a, b; int c; };
struct cfs { float _Complex z; float b; };
union ufd { double a; float b; };

/* every kind, the files as full as the named arguments leave them */
static int kinds(int n, ...)
{
	va_list ap;
	struct f3 a; struct d2 b; struct di c; struct ld d; struct ffi e; struct cfs f; union ufd u;
	float _Complex z; double _Complex w; __int128 q;
	int r = 0;

	va_start(ap, n);
	a = va_arg(ap, struct f3);
	b = va_arg(ap, struct d2);
	c = va_arg(ap, struct di);
	d = va_arg(ap, struct ld);
	e = va_arg(ap, struct ffi);
	f = va_arg(ap, struct cfs);
	u = va_arg(ap, union ufd);
	z = va_arg(ap, float _Complex);
	w = va_arg(ap, double _Complex);
	q = va_arg(ap, __int128);
	r += a.a == 1.5f && a.b == 2.5f && a.c == 3.5f;
	r += b.a == 4.25 && b.b == -5.5;
	r += c.a == 6.75 && c.b == 7;
	r += d.a == 8 && d.b == 9.125;
	r += e.a == 10.5f && e.b == 11.5f && e.c == 12;
	r += RE(float, f.z) == 13.0f && IM(float, f.z) == 14.0f && f.b == 15.0f;
	r += u.a == 16.5;
	r += RE(float, z) == 17.0f && IM(float, z) == -18.0f;
	r += RE(double, w) == 19.5 && IM(double, w) == 20.5;
	r += q == ((__int128)21 << 70 | 22);
	r += va_arg(ap, int) == n;
	va_end(ap);
	return r;
}

/* six gp named: every int piece and the __int128 go to the overflow area */
static int gpfull(int a1, long a2, long a3, long a4, long a5, int n, ...)
{
	va_list ap;
	struct di c; struct ld d; struct d2 b; __int128 q;
	int r = 0;

	va_start(ap, n);
	c = va_arg(ap, struct di);
	b = va_arg(ap, struct d2);
	d = va_arg(ap, struct ld);
	q = va_arg(ap, __int128);
	r += c.a == 1.25 && c.b == 2;
	r += b.a == 3.5 && b.b == 4.5;
	r += d.a == 5 && d.b == 6.5;
	r += q == -((__int128)7 << 80);
	r += va_arg(ap, double) == 8.5;
	r += a1 + a2 + a3 + a4 + a5 == 15 && n == 9;
	va_end(ap);
	return r;
}

/* seven sse named: the two-sse struct goes whole to the overflow area, a one-sse one still fits,
 * and a mixed one past the full sse file leaves the gp offset where it was */
static int ssefull(double x1, double x2, double x3, double x4, double x5, double x6, double x7, int n, ...)
{
	va_list ap;
	struct d2 b; struct di c; struct ffi e;
	int r = 0;

	va_start(ap, n);
	b = va_arg(ap, struct d2);
	c = va_arg(ap, struct di);
	e = va_arg(ap, struct ffi);
	r += b.a == 1.5 && b.b == 2.5;
	r += c.a == 3.5 && c.b == 4;
	r += e.a == 5.5f && e.b == 6.5f && e.c == 7;
	r += va_arg(ap, int) == 77;		/* a register still: e moved no offset */
	r += va_arg(ap, double) == 8.5;
	r += x1 + x2 + x3 + x4 + x5 + x6 + x7 == 28.0 && n == 3;
	va_end(ap);
	return r;
}

/* an odd overflow word ahead of a 16-aligned __int128 */
static int odd(int a1, int a2, int a3, int a4, int a5, int n, ...)
{
	va_list ap;
	__int128 q;
	int r = 0;

	va_start(ap, n);
	r += va_arg(ap, long) == 1;
	q = va_arg(ap, __int128);
	r += q == ((__int128)2 << 64 | 3);
	r += va_arg(ap, int) == 4;
	r += a1 + a2 + a3 + a4 + a5 + n == 6;
	va_end(ap);
	return r;
}

static int takes(va_list ap)
{
	struct di c = va_arg(ap, struct di);
	return c.a == 9.5 && c.b == 10;
}

/* va_copy midway, a discarded va_arg, a va_list handed on, the list from an expression once */
static int misc(int n, ...)
{
	va_list ap, cp, aps[2], *pp = aps;
	struct ld d;
	int r = 0, k = 0;

	va_start(ap, n);
	d = va_arg(ap, struct ld);
	va_copy(cp, ap);
	(void)va_arg(ap, struct d2);
	r += takes(ap);
	r += va_arg(cp, struct d2).b == 8.5;
	r += takes(cp);
	va_end(cp);
	va_end(ap);
	r += d.a == 6 && d.b == 7.5;
	va_start(aps[0], n);
	(void)va_arg(pp[k++], struct ld);
	r += k == 1;
	r += va_arg(aps[0], struct d2).a == 7.5;
	va_end(aps[0]);
	return r;
}

int main(void)
{
	struct f3 a = { 1.5f, 2.5f, 3.5f };
	struct d2 b = { 4.25, -5.5 }, b2 = { 3.5, 4.5 }, b3 = { 1.5, 2.5 }, b4 = { 7.5, 8.5 };
	struct di c = { 6.75, 7 }, c2 = { 1.25, 2 }, c3 = { 3.5, 4 }, c4 = { 9.5, 10 };
	struct ld d = { 8, 9.125 }, d2 = { 5, 6.5 }, d3 = { 6, 7.5 };
	struct ffi e = { 10.5f, 11.5f, 12 }, e2 = { 5.5f, 6.5f, 7 };
	struct cfs f = { 13.0f + 14.0fi, 15.0f };
	union ufd u = { 16.5 };
	float _Complex z = 17.0f - 18.0fi;
	double _Complex w = 19.5 + 20.5i;
	int r = 0;

	r += kinds(23, a, b, c, d, e, f, u, z, w, (__int128)21 << 70 | 22, 23);
	r += gpfull(1, 2, 3, 4, 5, 9, c2, b2, d2, -((__int128)7 << 80), 8.5);
	r += ssefull(1, 2, 3, 4, 5, 6, 7, 3, b3, c3, e2, 77, 8.5);
	r += odd(1, 1, 1, 1, 1, 1, 1L, (__int128)2 << 64 | 3, 4);
	r += misc(1, d3, b4, c4);
	return r;
}
