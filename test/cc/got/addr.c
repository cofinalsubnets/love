/* another compiler's half, -fPIC: each global's address through its got slot, its own globals' too */
extern int ext, arr[]; int def = 5; static int loc = 7; long long big = 9; signed char ch = -3;
extern int weakno __attribute__((weak));
extern int wfn(int) __attribute__((weak));
extern int extf(int); int g(int x) { return x + def; }
int *pe(void) { return &ext; } int *pd(void) { return &def; } int *pl(void) { return &loc; }
int *pa(int i) { return &arr[3] + i; } int *pw(void) { return &weakno; }
int (*pwf(void))(int) { return wfn; }
int (*pf(void))(int) { return extf; } int (*pg(void))(int) { return g; }
int rd(void) { return ext + def + loc + extf(1) + (int)big + ch + arr[2]; }
void wr(int v) { ext = v; def = v + 1; loc = v + 2; big = v + 3; ch = v + 4; arr[1] = v + 5; }
