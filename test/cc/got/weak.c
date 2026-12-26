/* a weak symbol's presence, asked each way a compiler asks it: none is defined nowhere, have in weakmain.c */
extern int none[] __attribute__((weak)); extern int have[] __attribute__((weak));
extern int nonef(int) __attribute__((weak)); extern int havef(int) __attribute__((weak));
int *volatile dn = none, *volatile dh = have;
int weak(void) {
  int *volatile p = none, *volatile q = have, *volatile r = none + 3;
  int (*volatile f)(int) = nonef, (*volatile g)(int) = havef;
  if (p) return 1; if (!q) return 2; if ((long)r != 12) return 3;
  if (f) return 4; if (!g || g(4) != 5) return 5;
  if (dn) return 6; if (!dh || *dh != 7) return 7;
  if (none) return 8; if (!have) return 9;
  if (nonef) return 10; if (!havef) return 11;
  return (nonef ? nonef(1) : 40) + (havef ? havef(1) : 0); }
