/* ms_abi (x64): definitions reached directly and through ms pointers of each spelling, the
 * fifth and sixth words on the stack above the shadow; floats by slot, small aggregates by value,
 * the rest by reference, past six words, a variadic's list. long double and a by-reference
 * va_arg are judged by clang alone, in test/cc/abi's ms group. bits name the failing check, 55 passes */
#if defined(__x86_64__)
#define MS __attribute__((ms_abi))
typedef long (MS *ms6)(long, long, long, long, long, long);
typedef unsigned long fn2(void *, int);
struct tab { ms6 f; fn2 MS *g; long (MS *h)(int); };
long MS six(long a, long b, long c, long d, long e, long f)
{ return a + 2 * b + 3 * c + 4 * d + 5 * e + 6 * f; }
static unsigned long MS two(void *p, int k) { return (unsigned long)p + k; }
static long MS one(int x) { return x < 2 ? 1 : x * one(x - 1); }
static long sysv(long a, long b) { return a - b; }
struct s3 { char a[3]; }; struct p2 { float x, y; }; struct big { long a, b, c; };
static double MS mix(int a, double b, float c, long d, double e) { return a + b * 2 + c * 3 + d * 4 + e * 5; }
static struct big MS grow(struct big g, struct s3 s, struct p2 p, int k)
{ g.a += s.a[2]; g.b += (long)p.y; g.c += k; return g; }
static struct p2 MS swap(struct p2 p) { struct p2 q = { p.y, p.x }; return q; }
static __int128 MS wide(__int128 x, long y) { return x * 2 + y; }
static long MS nine(long a, long b, long c, long d, long e, long f, long g, long h, long i)
{ return a + 2 * b + 3 * c + 4 * d + 5 * e + 6 * f + 7 * g + 8 * h + 9 * i; }
static double MS sum(int n, ...)
{
	__builtin_ms_va_list ap;
	__builtin_ms_va_start(ap, n);
	double t = 0;
	for (int i = 0; i < n; i++) t += i & 1 ? (double)__builtin_va_arg(ap, long) : __builtin_va_arg(ap, double);
	struct p2 g = __builtin_va_arg(ap, struct p2);
	__builtin_ms_va_end(ap);
	return t + g.y;
}
int main(void)
{
	volatile long k = 7;
	struct tab t = { six, two, one };
	struct tab *volatile pt = &t;
	int bad = 0;
	bad |= (six(1, 2, 3, 4, 5, 6) != 91) << 0;
	bad |= (pt->f(k, 1, 1, 1, 1, 1) != 27) << 1;
	bad |= (pt->g((void *)16, 3) != 19) << 2;
	bad |= (pt->h(5) != 120 || one(4) != 24) << 3;
	bad |= (sysv(k, 2) != 5) << 4;
	bad |= (t.f != six) << 5;
	bad |= (mix(1, 2.5, 1.5f, 3, 0.5) != 1 + 5 + 4.5 + 12 + 2.5) << 6;
	struct big g = grow((struct big){ 1, 2, 3 }, (struct s3){ { 4, 5, 6 } }, (struct p2){ 1.5f, 7.0f }, k);
	bad |= (g.a != 7 || g.b != 9 || g.c != 10) << 7;
	struct p2 q = swap((struct p2){ 1.0f, 2.0f });
	bad |= (q.x != 2.0f || q.y != 1.0f) << 8;
	bad |= (wide(((__int128)1 << 80) + 3, 4) != ((__int128)2 << 80) + 10) << 9;
	bad |= (nine(1, 1, 1, 1, 1, 1, 1, 1, k) != 36 + 9 * 7) << 10;
	struct p2 h = { 0, 100 };
	bad |= (sum(4, 1.5, 2L, 3.25, 4L, h) != 110.75) << 11;
	return bad ? bad : 55;
}
#else
int main(void) { return 55; }
#endif
