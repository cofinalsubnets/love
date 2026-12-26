/* the other half: every address the peer answers is the one here, a weak undefined's zero */
int ext = 100, arr[8] = {1, 2, 3, 4, 5}; int extf(int x) { return x + 1000; }
extern int def; int g(int); int *pe(void), *pd(void), *pl(void), *pa(int), *pw(void);
int (*pwf(void))(int); int (*pf(void))(int); int (*pg(void))(int); int rd(void); void wr(int);
int main(void) {
  if (pe() != &ext) return 1; if (pd() != &def) return 2; if (*pl() != 7) return 3;
  if (pa(1) != arr + 4) return 4; if (pw()) return 5; if (pwf()) return 6;
  if (pf()(2) != 1002) return 7; if (pg() != g) return 8;
  if (rd() != 100 + 5 + 7 + 1001 + 9 - 3 + 3) return 9;
  wr(20); if (ext != 20 || def != 21 || *pl() != 22 || arr[1] != 25) return 10;
  return rd() == 20 + 21 + 22 + 1001 + 23 + 24 + 3 ? 42 : 11; }
