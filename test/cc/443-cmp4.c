/* compares of 32-bit values on 64-bit targets: the low words alone where both sides are an int's
   or an unsigned's, the whole word where either is wider */
#include <limits.h>
#define N __attribute__((noinline))
N int sadd(int a, int b, int c) { int t = (int) ((unsigned) a + (unsigned) b); return t < c; }
N int ssub(int a, int b) { int t = (int) ((unsigned) a - (unsigned) b); return t > b ? 5 : 6; }
N int umul(unsigned a, unsigned b) { unsigned t = a * b; return t < a ? 7 : (int) (t & 255); }
N int uhi(unsigned a, unsigned b) { unsigned t = a + b; long long l = t; return l < 0x80000000LL; }
N int ucon(unsigned a) { unsigned t = a + 1; return t > 5; }
N int wide(int a, long long b) { int t = (int) ((unsigned) a + 1u); return t < b; }
N int lsum(int a, int b, int c) { long long t = (long long) a + b; return t > c; }
N int narrow(long long l) { int t = (int) l; return t < 0; }
N int bytes(signed char x, short y) { return x < y; }
N int ubytes(unsigned char x, unsigned short y) { return x - 1 < y; }
N int hi(long long l, unsigned k) { unsigned t = (unsigned) ((unsigned long long) l >> 32); return t < k; }
N int zneg(unsigned a) { int t = (int) (a & 7u); return t > -1; }
N int sbig(int a) { int t = (int) ((unsigned) a + 1u); return t < 3000000000LL; }
N int ands(int a, int b, int c) { int t = a & b; return t < c; }
N int xors(int a, int b, int c) { int t = a ^ b; return t >= c; }
N int eqm(int a) { int t = (int) ((unsigned) a + 2u); return t == -1; }
N int mix(int a, unsigned b) { return (unsigned) a < b; }
N int sel(int a, int b, int x, int y) { int t = (int) ((unsigned) a * 3u); return t < b ? x : y; }
N int loop(int s, int n) { int c = 0; for (int i = 0; i < n; i++) { int t = (int) ((unsigned) s + (unsigned) i); if (t < 0) c++; } return c; }
int main(void) {
	long long r[] = {
		sadd(INT_MAX, 1, 0), sadd(INT_MIN, -1, 0), sadd(3, 4, 8), sadd(-5, 2, -2),
		ssub(INT_MIN, 1), ssub(0, INT_MIN), ssub(10, 3),
		umul(0x10000u, 0x10000u), umul(0xffffffffu, 2u), umul(3u, 5u),
		uhi(0x7fffffffu, 1u), uhi(0xffffffffu, 1u), uhi(5u, 6u), ucon(0xffffffffu), ucon(9u),
		wide(INT_MAX, (long long) INT_MAX + 5), wide(-3, -1), wide(INT_MAX, 0),
		lsum(INT_MAX, INT_MAX, 0), lsum(INT_MIN, INT_MIN, 0),
		narrow(0x80000000LL), narrow(0x17fffffffLL), narrow(-1LL),
		bytes(-128, -129), bytes(127, 128), bytes(-1, 0), ubytes(0, 0), ubytes(255, 254),
		hi(0x7fffffff00000000LL, 0x80000000u), hi(-1LL, 0x80000000u),
		zneg(0xffffffffu), sbig(INT_MAX), sbig(-7),
		ands(-1, INT_MIN, 0), xors(INT_MIN, -1, 0), xors(1, 2, 3),
		eqm(-3), eqm(INT_MAX), mix(-1, 5u), mix(4, 5u),
		sel(0x2aaaaaab, 0, 1, 2), sel(1, 4, 1, 2), loop(INT_MAX - 3, 8), loop(-4, 8) };
	static const signed char want[] = { 1, 0, 1, 1, 5, 6, 5, 7, 7, 15, 0, 1, 1, 0, 1, 1, 1, 1, 1, 0,
		1, 0, 1, 0, 1, 1, 1, 0, 1, 0, 1, 1, 1, 1, 1, 1, 1, 0, 0, 1, 1, 1, 4, 4 };
	for (unsigned i = 0; i < sizeof want; i++)
		if (r[i] != want[i]) return 1 + i;
	return 0;
}
