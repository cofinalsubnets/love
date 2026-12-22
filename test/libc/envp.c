/* main's third argument, the environment as unix's crt0s pass it: the same vector environ
 * starts as, whether or not a call before main touched the registers it rides in */
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include "say.h"

extern char **environ;

/* a constructor runs last before main, and leaves what it likes in the third argument's register */
static char pad[64];
__attribute__((constructor)) static void scrawl(void) { memset(pad, 7, 33); }

int main(int c, char **v, char **e) {
  say_n("argc", c);
  say_n("constructor ran", pad[32] == 7);
  say_n("envp is environ", e == environ);
  say_n("envp after argv", e == v + c + 1);
  long n = 0, kv = 1;
  for (; e[n]; n++) kv = kv && strchr(e[n], '=');
  say_n("every entry a pair", kv);
  say_n("getenv agrees", !getenv("PATH") || (n > 0 && getenv("PATH") > e[0] - 1));
  return 0; }
