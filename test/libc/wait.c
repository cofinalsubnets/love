#define _GNU_SOURCE
/* a shell's job calls: a child stopped and continued, each told by waitpid; the real, effective
 * and saved ids; pselect's mask, a blocked signal taken only inside the wait and blocked again
 * after; the posix version a configure asks; and the old bcopy and bzero */
#include <sys/select.h>
static sigset_t from_select;                  /* sys/select.h alone gives sigset_t */
#include <signal.h>
#include <string.h>
#include <strings.h>
#include <errno.h>
#include <unistd.h>
#include <sys/wait.h>
#include "say.h"

static volatile int got;
static void on_usr(int s) { (void) s, got++; }

int main(void) {
  (void) from_select;
  say_n("_POSIX_VERSION", _POSIX_VERSION);
  unsigned r, e, s;
  say_n("getresuid", getresuid(&r, &e, &s));
  say_n("getresuid ids", r == getuid() && e == geteuid() && s == geteuid());
  say_n("getresgid", getresgid(&r, &e, &s));
  say_n("getresgid ids", r == getgid() && e == getegid() && s == getegid());

  pid_t c = fork();
  if (c < 0) return 1;
  if (!c) { for (;;) pause(); }
  int st = 0;
  kill(c, SIGSTOP);
  say_n("stopped", waitpid(c, &st, WUNTRACED) == c && WIFSTOPPED(st) && WSTOPSIG(st) == SIGSTOP);
  say_n("stopped not continued", WIFCONTINUED(st));
  kill(c, SIGCONT);
  say_n("continued", waitpid(c, &st, WCONTINUED) == c && WIFCONTINUED(st));
  say_n("continued not stopped", WIFSTOPPED(st) || WIFEXITED(st) || WIFSIGNALED(st));
  kill(c, SIGTERM);
  say_n("ended", waitpid(c, &st, 0) == c && WIFSIGNALED(st) && WTERMSIG(st) == SIGTERM);
  say_n("ended not continued", WIFCONTINUED(st));

  struct sigaction sa;
  memset(&sa, 0, sizeof sa);
  sa.sa_handler = on_usr;
  sigaction(SIGUSR1, &sa, NULL);
  sigset_t blk, none, now;
  sigemptyset(&blk), sigaddset(&blk, SIGUSR1), sigemptyset(&none);
  sigprocmask(SIG_BLOCK, &blk, NULL);
  raise(SIGUSR1);
  say_n("held while blocked", got);
  struct timespec ts = { 2, 0 };
  errno = 0;
  int k = pselect(0, NULL, NULL, NULL, &ts, &none);
  say_n("pselect let it in", k == -1 && errno == EINTR && got == 1);
  sigprocmask(SIG_BLOCK, NULL, &now);
  say_n("blocked again", sigismember(&now, SIGUSR1));
  int p[2];
  if (pipe(p)) return 1;
  fd_set rs, ws;
  FD_ZERO(&rs); FD_ZERO(&ws); FD_SET(p[0], &rs); FD_SET(p[1], &ws);
  ts.tv_sec = 0;
  say_n("pselect ready", pselect(p[1] + 1, &rs, &ws, NULL, &ts, NULL));
  say_n("pselect bits", !FD_ISSET(p[0], &rs) && FD_ISSET(p[1], &ws));
  say_n("pselect span kept", ts.tv_sec == 0 && ts.tv_nsec == 0);

  char b[16] = "abcdefghij";
  bcopy(b, b + 2, 5);
  say_s("bcopy overlap", b);
  bzero(b + 3, 4);
  say_n("bzero", b[2] == 'a' && !b[3] && !b[6] && b[7] == 'h');
  return 0; }
