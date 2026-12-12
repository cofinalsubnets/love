/* bitfields in a 64-bit unit: two words on a 32-bit target, one on a 64-bit one, four on avr */
#include <stdint.h>
struct q { uint64_t x:20, y:30, z:14; };
struct s { int64_t a:3, b:40, c:21; };
struct t { uint64_t u:1, v:63; };
struct w { int64_t lo:33, hi:31; };
struct __attribute__((packed)) p { uint8_t c; uint64_t m:9, n:29; uint8_t d; int64_t k:27; };

int main(void) {
	struct q q = {0};
	struct s s = {0};
	struct t t = {0};
	struct w w = {0};
	struct p p = {0};
	q.x = 1000000, q.y = 999999999, q.z = 12345;
	q.y -= 9;
	s.a = -3, s.b = -549755813000LL, s.c = 1048575;
	s.b += 1000;
	t.u = 1, t.v = 0x7123456789abcdefULL;
	w.lo = -4294967295LL, w.hi = -1073741823;
	p.c = 7, p.m = 300, p.n = 0x1abcdef1, p.d = 9;
	p.n ^= 1, p.k = -50000001;
	p.k += 1;
	return (q.x != 1000000 || q.y != 999999990 || q.z != 12345) + 2 * (s.a != -3 || s.b != -549755812000LL || s.c != 1048575)
		+ 4 * (t.u != 1 || t.v != 0x7123456789abcdefULL) + 8 * (w.lo != -4294967295LL || w.hi != -1073741823)
		+ 16 * (p.c != 7 || p.m != 300 || p.n != 0x1abcdef0 || p.d != 9 || p.k != -50000000 || sizeof p != 11);
}
