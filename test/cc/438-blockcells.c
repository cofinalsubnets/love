/* a block's memory comes back at its end: sibling blocks share cells, each live object keeps its
 * own while it lives, and an outer one stays apart from every block inside its scope */
__attribute__((noinline)) static void fill(volatile char *p, int n, int k) { for (int i = 0; i < n; i++) p[i] = (char)(k + i); }
__attribute__((noinline)) static int sum(volatile char *p, int n) { int s = 0; for (int i = 0; i < n; i++) s += p[i]; return s; }

static int sib(int x) {
  int t = 0;
  volatile char keep[24];
  fill(keep, 24, 1);
  if (x) { volatile char a[40]; fill(a, 40, 2); t += sum(a, 40); }
  else { volatile char b[40]; fill(b, 40, 3); t += sum(b, 40); }
  { volatile char c[32]; fill(c, 32, 4); { volatile char d[16]; fill(d, 16, 5); t += sum(c, 32) + sum(d, 16); } t += sum(c, 32); }
  return t + sum(keep, 24);
}

/* one block per trip: the next trip's object reuses the cells, a deeper block beside it does not */
static int loop(int n) {
  int t = 0;
  for (int k = 0; k < n; k++) {
    volatile char a[20];
    fill(a, 20, k);
    { volatile char b[20]; fill(b, 20, k + 1); t += sum(b, 20) - sum(a, 20); }
    t += sum(a, 20);
  }
  return t;
}

/* a statement expression keeps its own cells; a block inside it hands its back */
static int sx(int x) {
  int v = ({ volatile char a[12]; fill(a, 12, x); { volatile char b[12]; fill(b, 12, 9); a[0] += b[0]; } sum(a, 12); });
  return v;
}

struct big { int a[10]; };
__attribute__((noinline)) static struct big mk(int k) { struct big b; for (int i = 0; i < 10; i++) b.a[i] = k * i; return b; }
static int agg(int k) {
  int t = 0;
  { struct big p = mk(k); t += p.a[9]; }
  { struct big q = mk(k + 1), r = mk(k + 2); t += q.a[3] + r.a[4]; }
  return t;
}

int main(void) {
  return (sib(1) != 2608) + 2 * (sib(0) != 2648) + 4 * (loop(5) != 1250) + 8 * (sx(2) != 99)
       + 16 * (agg(1) != 27);
}
