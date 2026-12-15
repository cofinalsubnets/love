/* a designator into a member an earlier whole initializer set changes that part only (C11 6.7.9p19):
 * arrays, ranges, structs two and three deep, a union, an anonymous member, a string, a part a plain
 * item stands between, globals and locals; a whole value after a part still replaces it. a plain
 * item after a chain goes on inside what it reached, and a designator ends an elided run
 * (6.7.9p17). bits name the failing check, 0 passes */
struct p { int x, y; };
struct r { struct p a, b; };
struct s { struct r r; int k; };
struct t { struct p a; int z, q; };
union u { int i; struct p s; };
struct w { union u u; int k; };
struct an { int h; struct { int m, n; }; };

static const unsigned short pmu[3][2][2] = {
	[0 ... 2] = { [0 ... 1] = { [0 ... 1] = 0xffff } },
	[0][0][0] = 4, [0][0][1] = 3,
	[2][1][1] = 5, [2][1][0] = 37,
};
static int g1[2][2] = { [0] = { 1, 2 }, [0][1] = 5 };
static int g3[3][2] = { [0 ... 2] = { 9, 9 }, [1][0] = 4 };
static struct s g4 = { .r = { { 1, 2 }, { 3, 4 } }, .r.a.y = 9, .k = 5 };
static struct t g5 = { .a = { 1, 2 }, .z = 3, .q = 4, .a.y = 7 };
static struct t g6 = { .a.y = 7, .a = { 1 } };
static struct p g7[3] = { [0 ... 2] = { 6, 6 }, [2].y = 1 };
static struct w g8 = { .u = { .s = { 1, 2 } }, .u.s.y = 5, .k = 6 };
static struct an g9 = { .h = 1, .m = 2, .n = 3, .n = 4 };
static struct s g10 = { .r = { .a = { 1, 2 } }, .r.b.x = 8, .r.a = { .y = 3 } };
static int g11[4][2] = { [2] = { 1, 2 }, 7, 8, [2][1] = 5 };
static union u g12 = { .i = 3, .s.y = 5 };
static char g13[2][4] = { [0] = "ab", [0][1] = 'x' };
static int g14[3][2] = { [1][0] = 3, 4 };
static struct t g15 = { .a.x = 1, 2, 3 };
static struct t g16 = { 1, 2, .q = 7 };

int main(void)
{
	int l1[2][2] = { [0] = { 1, 2 }, [0][1] = 5 };
	struct s l4 = { .r = { { 1, 2 }, { 3, 4 } }, .r.a.y = 9, .k = 5 };
	struct t l5 = { .a = { 1, 2 }, .z = 3, .q = 4, .a.y = 7 };
	struct p l7[3] = { [0 ... 2] = { 6, 6 }, [2].y = 1 };
	struct t l15 = { .a.x = 1, 2, 3 };
	struct t l16 = { 1, 2, .q = 7 };
	int bad = 0;
	bad |= (pmu[0][0][0] != 4 || pmu[0][0][1] != 3 || pmu[0][1][1] != 0xffff || pmu[1][1][0] != 0xffff ||
	        pmu[2][1][0] != 37 || pmu[2][1][1] != 5 || pmu[2][0][0] != 0xffff) << 0;
	bad |= (g1[0][0] != 1 || g1[0][1] != 5 || g1[1][0] != 0) << 1;
	bad |= (g3[0][1] != 9 || g3[1][0] != 4 || g3[1][1] != 9 || g3[2][0] != 9) << 2;
	bad |= (g4.r.a.x != 1 || g4.r.a.y != 9 || g4.r.b.x != 3 || g4.r.b.y != 4 || g4.k != 5) << 3;
	bad |= (g5.a.x != 1 || g5.a.y != 7 || g5.z != 3 || g5.q != 4) << 4;
	bad |= (g6.a.x != 1 || g6.a.y != 0) << 5;
	bad |= (g7[1].x != 6 || g7[2].x != 6 || g7[2].y != 1) << 6;
	bad |= (g8.u.s.x != 1 || g8.u.s.y != 5 || g8.k != 6) << 7;
	bad |= (g9.h != 1 || g9.m != 2 || g9.n != 4) << 8;
	bad |= (g10.r.a.x != 0 || g10.r.a.y != 3 || g10.r.b.x != 8) << 9;
	bad |= (l1[0][0] != 1 || l1[0][1] != 5 || l1[1][1] != 0) << 10;
	bad |= (l4.r.a.x != 1 || l4.r.a.y != 9 || l4.r.b.x != 3 || l4.r.b.y != 4 || l4.k != 5) << 11;
	bad |= (l5.a.x != 1 || l5.a.y != 7 || l5.z != 3 || l5.q != 4) << 12;
	bad |= (l7[0].y != 6 || l7[2].x != 6 || l7[2].y != 1) << 13;
	bad |= (g11[2][0] != 1 || g11[2][1] != 5 || g11[3][0] != 7 || g11[3][1] != 8) << 14;
	bad |= (g12.s.x != 0 || g12.s.y != 5) << 15;
	bad |= (g13[0][0] != 'a' || g13[0][1] != 'x' || g13[0][2] != 0 || g13[1][0] != 0) << 16;
	bad |= (g14[1][0] != 3 || g14[1][1] != 4 || g14[2][0] != 0) << 17;
	bad |= (g15.a.x != 1 || g15.a.y != 2 || g15.z != 3 || g15.q != 0 ||
	        l15.a.x != 1 || l15.a.y != 2 || l15.z != 3 || l15.q != 0) << 18;
	bad |= (g16.a.x != 1 || g16.a.y != 2 || g16.z != 0 || g16.q != 7 ||
	        l16.a.x != 1 || l16.a.y != 2 || l16.z != 0 || l16.q != 7) << 19;
	return bad ? 1 + bad % 254 : 0;
}
