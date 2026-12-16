/* a spliced body's cells come back at its end: sibling splices share them, a splice inside another
 * keeps apart from the outer one's live cells, and a value read after the body is kept */
__attribute__((noinline)) static void fill(volatile char *p, int n, int k) { for (int i = 0; i < n; i++) p[i] = (char)(k + i); }
__attribute__((noinline)) static int sum(volatile char *p, int n) { int s = 0; for (int i = 0; i < n; i++) s += p[i]; return s; }

static int acc;
static void one(int k) { volatile char a[40]; fill(a, 40, k); acc += sum(a, 40); }
static void two(int k) { volatile char b[24]; fill(b, 24, k); one(k + 1); acc += sum(b, 24); }
static int val(int k) { volatile char c[32]; fill(c, 32, k); return c[3] + sum(c, 32); }

struct big { int a[10]; };
static struct big mk(int k) { struct big b; for (int i = 0; i < 10; i++) b.a[i] = k * i; return b; }

static int tail(int k) { volatile char d[16]; fill(d, 16, k); return sum(d, 16) - d[0]; }

static int stmts(int k) { acc = 0; one(k); two(k); one(k + 2); return acc; }
static int vals(int k) { int s = val(k); int t = val(k + 1); return s * 3 + t; }
static int aggs(int k) { struct big p = mk(k), q = mk(k + 1); return p.a[9] + q.a[4]; }
static int rets(int k) { return tail(k); }

int main(void) {
  return (stmts(1) != 2880) + 2 * (vals(2) != 2293) + 4 * (aggs(3) != 43) + 8 * (rets(4) != 180);
}
