/* a brace initializer's zeroing keeps each store the fill does not cover: a member left out
 * between two run-time members is zero, on a word of any width */
struct def { const char *n; unsigned long v; const char *m; };
struct g { unsigned long a, b; unsigned long *sp; unsigned long stk[8]; };
static inline unsigned long pop1(struct g *g) { return *g->sp++; }
__attribute__((noinline)) static struct g *psh(struct g *g, unsigned long x) { *--g->sp = x; return g; }
static int bad;
__attribute__((noinline)) static struct g *seen(struct g *g, const struct def *d, unsigned long n, int k) {
  while (n--) if (d[n].m || !d[n].n || !d[n].v) bad |= k << n;
  return g; }
__attribute__((noinline)) static int dirty(void) {
  volatile unsigned long z[64];
  for (int i = 0; i < 64; i++) z[i] = 0xdeadbee0ul + i;
  return (int) z[7]; }
__attribute__((noinline)) static int f(struct g *g, unsigned long x, int w) {
  g = psh(g, x);
  struct def one[] = {{"a", pop1(g)}};
  g = seen(g, one, sizeof one / sizeof *one, 1);
  g = psh(g, x + 1);
  struct def two[] = {{"b", pop1(g)}, {"c", (unsigned long) w * 2 + 1}};
  g = seen(g, two, sizeof two / sizeof *two, 2);
  g = psh(g, x + 2);
  struct def three[] = {{"d", pop1(g)}, {"e", 7}, {"f", pop1(psh(g, x))}};
  g = seen(g, three, sizeof three / sizeof *three, 8);
  return bad; }
int main(void) { struct g g; g.sp = g.stk + 8; dirty(); return f(&g, 5, 1); }
