/* __FILE__ names the file being read (C11 6.10.8.1): a header while it is open, the source
 * again after it, a macro's expansion where it is used, and #line's file operand (6.10.4p4);
 * __BASE_FILE__ stays the source's. bits name the failing check, 0 passes */
#include <string.h>
#include "453-file.h"
static int ends(const char *s, const char *t)
{
  size_t a = strlen(s), b = strlen(t);
  return a >= b && !strcmp(s + a - b, t) && (a == b || s[a - b - 1] == '/');
}
int main(void)
{
  int r = 0;
  r |= !ends(hfile(), "453-file.h") << 0;
  r |= !ends(hbase(), "453-file.c") << 1;
  r |= !!strcmp(hren(), "453-renamed.h") << 2;
  r |= (hline() != 31) << 3;
  r |= !ends(__FILE__, "453-file.c") << 4;
  r |= !ends(FILE_AT_USE, "453-file.c") << 5;
#line 200 "453-gen.y"
  r |= !!strcmp(__FILE__, "453-gen.y") << 6;
  r |= (__LINE__ != 201) << 7;
  r |= !ends(__BASE_FILE__, "453-file.c") << 8;
  return r;
}
