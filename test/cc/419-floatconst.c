/* a float constant made an integer folds to the integer the conversion answers at run time:
   toward zero, through a sign, to _Bool as a compare, and a local set once from a constant.
   widths fit a 16-bit int and a binary32 double. no libc */
#define MIN_DBM (-41.25 * (1 << 2))
struct c { unsigned short r, g, b; };
static volatile double vd[] = { -41.25, 27e6, 1e6, 0.5, 0.22, -0.5, 2.75, 0.0 };
static void tint(struct c *o, int k) { unsigned v = 0x3ff; o->r = v; if (k) o->g = v * 0.5; else o->g = 0.22 * v; o->b = v * 0.22f; }
static int dbm(int r) { if (r < 0) return MIN_DBM; return r + (int)(-MIN_DBM); }
static unsigned long clk(unsigned long d) { unsigned long in = 27e6; return in / d; }
static unsigned long mul(unsigned long a, unsigned b, unsigned long c) { return a * b / c; }

int main(void)
{
	struct c o;
	_Bool z = 0.0, h = -0.5;
	int t = 2.75, n = -2.75, m = -0.5;
	long long l = 4294967296.0;
	if (dbm(-1) != (int)(vd[0] * 4) || dbm(3) != 168) return 1;
	if (clk(1000) != (unsigned long)vd[1] / 1000) return 2;
	if (mul(5, 3, 1e6) != 0 || mul(2000000, 3, 1e6) != 6) return 3;
	tint(&o, 1);
	if (o.r != 1023 || o.g != (unsigned short)(1023 * vd[3]) || o.b != 225) return 4;
	tint(&o, 0);
	if (o.g != (unsigned short)(vd[4] * 1023)) return 5;
	if (z || !h || t != 2 || n != -2 || m != 0 || l != 4294967296LL) return 6;
	if (t != (int)vd[6] || n != (int)-vd[6] || m != (int)vd[5]) return 7;
	return 0;
}
