/* a long double answered as a double or a float: x87's st(0) narrowed on the way out */
struct n { int k; long double v; };
static double d1(struct n *p) { return p->v; }
static double d2(long double x) { return x * 2; }
static float f1(const long double *p) { return *p; }

int main(void) {
	struct n a = { 1, 2.5L };
	long double h = 0.125L;
	return (d1(&a) != 2.5) + 2 * (d2(h) != 0.25) + 4 * (f1(&h) != 0.125f);
}
