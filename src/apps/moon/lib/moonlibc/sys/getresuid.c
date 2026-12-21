#include "../impl.h"

/* the real, effective and saved ids. a kernel without the call (netbsd) answers from getuid and
 * geteuid, the saved id taken as the effective, as an exec leaves it */
int getresuid(unsigned int *r, unsigned int *e, unsigned int *s) {
  long x = sc3(NR_getresuid, (long) r, (long) e, (long) s);
  if (x == -ENOSYS) return *r = getuid(), *e = *s = geteuid(), 0;
  return (int) er(x); }
int getresgid(unsigned int *r, unsigned int *e, unsigned int *s) {
  long x = sc3(NR_getresgid, (long) r, (long) e, (long) s);
  if (x == -ENOSYS) return *r = getgid(), *e = *s = getegid(), 0;
  return (int) er(x); }
