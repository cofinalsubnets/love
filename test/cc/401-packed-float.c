/* packed floats and doubles at every offset: in frame locals far from the base, in arrays, through
 * pointers; and a double a packed struct keeps at word alignment. arm's vldr and vstr fault short
 * of a word, so ccbat holds arm and thumb2 to none of them off sp but in ldq */
struct __attribute__((packed)) S { char c[2]; double x; char e; };
struct __attribute__((packed)) V { float x; double d; char c; };
struct __attribute__((packed)) W { char c; float f; short s; double d; };
struct A { char c; double d __attribute__((packed)); float f __attribute__((packed)); };
struct __attribute__((packed, aligned(4))) Q { int i; double d; };
__attribute__((noinline)) void use(void *p) { (void)p; }
__attribute__((noinline)) float lf(struct V *p, int i) { return p[i].x; }
__attribute__((noinline)) double ld(struct V *p, int i) { return p[i].d; }
__attribute__((noinline)) void sf(struct V *p, int i, float v) { p[i].x = v; }
__attribute__((noinline)) void sd(struct V *p, int i, double v) { p[i].d = v; }
__attribute__((noinline)) double ldq(struct Q *p) { return p->d; }
__attribute__((noinline)) int far(void) { char pad[353]; struct S s; use(pad); use(&s); s.x = 2.25; if (s.x != 2.25) return 1; s.x = 3; s.x += 4; s.x++; return s.x == 8 ? 0 : 2; }
int main(void)
{
	static struct V v[5]; struct W w; struct A a; int bad = 0;
	for (int i = 0; i < 5; i++) { sf(v, i, i + 0.5f); sd(v, i, i * 2.25); }
	for (int i = 0; i < 5; i++) { if (lf(v, i) != i + 0.5f) bad |= 1; if (ld(v, i) != i * 2.25) bad |= 2; }
	use(&w); w.f = 1.5f; w.d = -3.75; w.s = 9; if (w.f * 2 != 3 || w.d != -3.75) bad |= 4;
	use(&a); a.d = 6.5; a.f = 0.25f; a.d += a.f; if (a.d != 6.75) bad |= 8;
	{ struct Q q; use(&q); q.d = 1.25; if (ldq(&q) != 1.25) bad |= 16; }
	bad |= far() << 5;
	return bad;
}
