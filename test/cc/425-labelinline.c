/* a function that takes its labels' addresses, inlined twice into one caller and once more
 * through a second: each copy's labels stay its own, by a local table and a static one. the
 * answer is the first form that disagrees */
static inline int step(int i, int x) {
  void *t[] = { &&a, &&b, &&c };
  goto *t[i];
a: return x + 1;
b: return x * 2;
c: return -x; }
static inline int stat(int i) {
  static void *const t[] = { &&p, &&q };
  goto *t[i];
p: return 5;
q: return 7; }
__attribute__((noinline)) static int two(int i, int j, int x) {
  void *mine = i == j ? &&same : &&differ;
  int r = step(i, x) * 100 + step(j, x + 1);
  goto *mine;
same: return r + 1000;
differ: return r; }
__attribute__((noinline)) static int three(int i) { return stat(i) * 10 + stat(1 - i) + step(2, i); }
int main(void) {
  if (two(0, 0, 3) != 1405) return 1;
  if (two(0, 1, 3) != 408) return 2;
  if (two(1, 2, 3) != 596) return 3;
  if (two(2, 2, 3) != 696) return 4;
  if (three(0) != 57 || three(1) != 74) return 5;
  return 0; }
