/* va_arg past the last argument register: a value that would straddle the registers and the
 * stack rides the stack whole (xtensa's a7, riscv's a7); a double keeps an even word; a va_list
 * handed on by value, and a copy, read on from where they stand. each check that misses sets a bit */
#include <stdarg.h>

struct w3 { int a, b, c; };
struct w2 { int a, b; };

static int words(int n, ...)
{
	va_list ap;
	int s = 0;
	va_start(ap, n);
	for (int i = 0; i < n; i++) { struct w3 x = va_arg(ap, struct w3); s = s * 3 + x.a + x.c; }
	s = s * 3 + va_arg(ap, int);
	va_end(ap);
	return s;
}

static double mixed(int n, ...)
{
	va_list ap;
	double s = 0;
	va_start(ap, n);
	for (int i = 0; i < n; i++) {
		int k = va_arg(ap, int);
		double d = va_arg(ap, double);
		struct w2 p = va_arg(ap, struct w2);
		s = s * 2 + k + d + p.a - p.b;
	}
	va_end(ap);
	return s;
}

static int rest(va_list ap) { struct w3 x = va_arg(ap, struct w3); return x.a + x.b + x.c + va_arg(ap, int); }

static int handed(int n, ...)
{
	va_list ap, cp;
	int r, s = 0;
	va_start(ap, n);
	for (int i = 0; i < n; i++) s += va_arg(ap, int);
	va_copy(cp, ap);
	r = rest(ap) * 100 + rest(cp);
	va_end(cp);
	va_end(ap);
	return r + s;
}

int main(void)
{
	struct w3 x = { 1, 2, 3 }, y = { 4, 5, 6 };
	struct w2 p = { 9, 4 };
	int bad = 0;
	if (words(1, x, 7) != 4 * 3 + 7) bad |= 1;
	if (words(2, x, y, 7) != (4 * 3 + 10) * 3 + 7) bad |= 2;
	if (words(3, x, y, x, 7) != ((4 * 3 + 10) * 3 + 4) * 3 + 7) bad |= 4;
	if (mixed(1, 1, 2.5, p) != 8.5) bad |= 8;
	if (mixed(3, 1, 2.5, p, 2, 0.25, p, 3, -1.0, p) != ((8.5 * 2 + 7.25) * 2 + 7)) bad |= 16;
	if (handed(1, 2, x, 8) != 1414 + 2) bad |= 32;
	if (handed(4, 2, 3, 4, 5, y, 8) != 2323 + 14) bad |= 64;
	return bad;
}
