/* small structs of word members passed, returned, copied and stepped: a call's answer into a local
 * and returned, a local as an argument, one built member by member, designated braces, a six-byte
 * one, a float member, one copied whole, and one that must stay in memory (a member's address
 * taken), one passed on the stack, and a frame past reach. main answers 0 */
typedef __UINT32_TYPE__ u32;
typedef unsigned short u16;
typedef struct { u32 lo, hi; } w64;
typedef struct { u16 a, b, c; } t48;
typedef struct { float f; u16 n, m; } fm;

static w64 mk(u32 lo, u32 hi) { w64 r; r.lo = lo; r.hi = hi; return r; }
static w64 add(w64 a, w64 b) { w64 r; r.lo = a.lo + b.lo; r.hi = a.hi + b.hi + (r.lo < a.lo); return r; }
static w64 shl1(w64 a) { a.hi = a.hi << 1 | a.lo >> 31; a.lo <<= 1; return a; }
static w64 mul(w64 a, w64 b) {
	w64 p = mk(0, 0);
	while (b.lo | b.hi) {
		if (b.lo & 1) p = add(p, a);
		a = shl1(a);
		b.lo = b.lo >> 1 | b.hi << 31; b.hi >>= 1;
	}
	return p;
}
static t48 rot(t48 x) { t48 y; y.a = x.b; y.b = x.c; y.c = x.a; return y; }
static fm scale(fm x) { fm y = x; y.f = y.f * 2.0f; y.n++; return y; }
static void bump(u32 *p) { *p += 7; }
static w64 viaaddr(w64 a) { bump(&a.hi); return a; }
static u32 lo(w64 a) { return a.lo; }
static w64 twice(w64 a) { return add(a, a); }
static w64 hi1(void) { w64 z = { .hi = 1 }; return z; }
/* past avr's eighteen bytes of argument registers c rides the stack */
static w64 third(w64 a, u32 b, w64 c) { c.lo += a.lo + b; c.hi ^= a.hi; return c; }
/* a frame past avr's sixty-four reachable bytes */
static u32 big(u32 x) {
	volatile u16 buf[40]; u32 a = x * 3, b = x ^ 5, c = x + 7, d = x >> 1;
	for (int i = 0; i < 40; i++) buf[i] = (u16) (i * x);
	u32 s = 0;
	for (int i = 0; i < 40; i++) s += buf[i];
	return s + a * b + c * d;
}

int main(void) {
	volatile u32 v = 0x89abcdefu;
	w64 a = mk(v, 1), b = mk(3, 0);
	w64 c = mul(a, b);
	if (c.lo != 0x9d0369cdu || c.hi != 4) return 1;
	c = add(c, mk(0x62fc9633u, 0));
	if (c.lo != 0 || c.hi != 5) return 2;
	if (lo(shl1(mk(0x80000001u, 0))) != 2) return 3;
	t48 t = { 1, 2, 3 };
	t = rot(rot(t));
	if (t.a != 3 || t.b != 1 || t.c != 2) return 4;
	fm m = { 1.5f, 9, 4 };
	fm k = scale(m);
	if (k.f != 3.0f || k.n != 10 || k.m != 4 || m.n != 9) return 5;
	w64 d = viaaddr(mk(1, 2));
	if (d.lo != 1 || d.hi != 9) return 6;
	w64 e = d; e.lo = 5;
	if (d.lo != 1 || e.hi != 9) return 7;
	w64 f = twice(mk(0x80000000u, 3));
	if (f.lo != 0 || f.hi != 7 || hi1().lo != 0 || hi1().hi != 1) return 8;
	w64 g = third(mk(1, 6), 2, mk(10, 3));
	if (g.lo != 13 || g.hi != 5 || big(0x12345) != 0x87ea9914u) return 9;
	return 0;
}
