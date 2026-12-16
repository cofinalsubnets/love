/* a 32-bit argument the callee reads 32 bits of goes unextended; one a wider parameter takes is
   still widened, signed or unsigned, named or variadic */
#include <stdarg.h>

#define NI __attribute__((noinline))

NI long wl(long x) { return x >> 1; }
NI unsigned long wu(unsigned long x) { return x >> 1; }
NI long long wq(long long x) { return x / 3; }
NI int ix(const int *p, int i) { return p[i + 2]; }
NI int nn(int a, unsigned b, int c) { return a / 2 + (int)(b % 7) - c; }
NI long vs(int n, ...)
{
	va_list ap;
	long s = 0;
	va_start(ap, n);
	for (int i = 0; i < n; i++)
		s = s * 3 + (i & 1 ? va_arg(ap, long) : va_arg(ap, int));
	va_end(ap);
	return s;
}

static int tab[5] = {11, 13, 17, 19, 23};
static int (*fp)(int, unsigned, int) = nn;

NI unsigned long go(int a, int b, unsigned u, unsigned v)
{
	unsigned long h = 0;
	h = h * 31 + wl(a - b);
	h = h * 31 + wl((int)(u * v));
	h = h * 31 + nn(b + 1, v, a);
	h = h * 31 + (long)wu(u * v);
	h = h * 31 + wu(u - v);
	h = h * 31 + wq(a * b);
	h = h * 31 + ix(tab, (a - b) % 3);
	h = h * 31 + ix(tab, (b - a) % 3);
	h = h * 31 + nn(a - b, u - v, a * b);
	h = h * 31 + fp(b - a, v - u, a + b);
	h = h * 31 + vs(4, a - b, (long)(a - b), b - a, (long)(int)(u - v));
	return h;
}

int main(void)
{
	unsigned long h = go(3, 5, 7u, 9u) ^ go(-4, 2, 0xfffffff0u, 3u) ^ go(40000, -30001, 0x80000000u, 2u);
	return (int)(h % 251);
}
