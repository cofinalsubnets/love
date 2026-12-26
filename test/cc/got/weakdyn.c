// weak symbols the loader answers for: the library's own reached, one nowhere null
extern unsigned long strlen(const char *) __attribute__((weak));
extern char **environ __attribute__((weak));
extern int nofn(int) __attribute__((weak));
extern int novar __attribute__((weak));
extern int hid __attribute__((weak, visibility("hidden")));
typedef unsigned long len(const char *);
len *tab[] = {strlen, 0};
int *vtab[] = {&novar, &hid};
int weakdyn(void) {
  len *volatile q = strlen;
  int *volatile v = &novar, *volatile h = &hid;
  char ***volatile e = &environ;
  if (!q || !strlen || q != tab[0]) return 1;
  if (q("abc") != 3 || strlen("abcd") != 4 || tab[0]("ab") != 2) return 2;
  if (v || h || vtab[0] || vtab[1]) return 3;
  if (nofn) return 4 + nofn(1);
  if (!e || !*e || !**e) return 6;
  return 42;
}
