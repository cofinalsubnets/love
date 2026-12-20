/* test/kernel/c/hello.c -- a C program as an inle process (test/kernel/cprog.l, uproc.l): its
 * words, its cwd and its environment are its own, its status goes back. on x64 the kernel's
 * memory is not its own: `peek` reads the kernel's image and faults, `poke` hands it to write,
 * which refuses. `spin F` computes without a call until F turns up, so only the timer gets
 * the machine back; `cat` pours stdin to stdout, which waits on whoever writes the pipe;
 * `fork` makes a child whose memory is a copy, a static and a heap block written there alone;
 * `cow` shares a mapping's pages with the child till one side writes: a page the child has
 * copied the parent writes in place, a page still shared it copies (the kernel's free pages
 * say which), the kernel's own writes land on one side, and a fork of the fork sees its own;
 * `sig` takes its own fault: a handler on the alternate stack opens a PROT_NONE page and the
 * store runs again, a float live across it kept, the mask back after; the kernel refuses
 * write from the page while it is shut;
 * `pg` leads its own session and group, puts two children in a group a kill and a wait take
 * whole, and a child's new session takes fd 0's terminal and hands its front to a group;
 * `sigs` sends each child a signal: a read it breaks off goes on under SA_RESTART and fails
 * with EINTR without, one sent while blocked runs when unblocked, an ignored one stays so past
 * an exec (`sigx`), a child that makes no call takes it at a tick; the parent learns of an end
 * from a signalfd */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <fcntl.h>
#include <unistd.h>
#include <sys/wait.h>
#include <sys/mman.h>
#include <sys/ioctl.h>
#include <signal.h>
#include <errno.h>
#include <poll.h>
#include <sys/signalfd.h>

#if defined(__riscv)
#define K_PEEK 0xffffffe000200000ull           // inside rv64's image window, the kernel's alone
#else
#define K_PEEK 0xffffff8000200000ull
#endif

static char *volatile sig_page, *sig_alt;
static volatile int sig_hits, sig_onalt;
static volatile int hits;
static void on_usr(int s) { (void) s, hits++; }

static void on_segv(int s, siginfo_t *si, void *uc) {
  char here;
  sig_onalt = &here >= sig_alt && &here < sig_alt + 65536;
  if (s != SIGSEGV || si->si_addr != (void*) (sig_page + 100) || mprotect(sig_page, 4096, PROT_READ | PROT_WRITE)) _exit(11);
  sig_hits++, (void) uc; }

int main(int argc, char **argv) {
  char d[256];
  if (argc == 2 && !strcmp(argv[1], "peek")) return *(volatile char*) (uintptr_t) K_PEEK;
  if (argc == 2 && !strcmp(argv[1], "poke")) return write(1, (void*) (uintptr_t) K_PEEK, 1) < 0 ? 3 : 4;
  if (argc == 3 && !strcmp(argv[1], "spin"))
    for (volatile unsigned long i = 0;; i++)
      if (!(i & 0xffffff) && open(argv[2], O_RDONLY) >= 0) return 5;
  if (argc == 2 && !strcmp(argv[1], "cat")) {
    for (long n; (n = read(0, d, sizeof d)) > 0;)
      if (write(1, d, (size_t) n) != n) return 1;
    return 0; }
  if (argc == 2 && !strcmp(argv[1], "fork")) {
    static int mark = 1;
    char *hp = malloc(64);
    int p[2], st = 0;
    if (!hp || pipe(p)) return 1;
    strcpy(hp, "P");
    pid_t k = fork();
    if (k < 0) return 2;
    if (!k) {
      mark = 2, hp[0] = 'C', close(p[0]);
      return write(p[1], "kid", 3) == 3 && mark == 2 && getppid() != getpid() ? 9 : 1; }
    close(p[1]);
    long n = read(p[0], d, sizeof d);
    if (waitpid(k, &st, 0) != k) return 3;
    printf("forked: %.*s %d mark %d heap %s\n", n > 0 ? (int) n : 0, d, WEXITSTATUS(st), mark, hp);
    return 0; }
  if (argc == 2 && !strcmp(argv[1], "cow")) {
    size_t const n = 1 << 20;                    // past malloc's 128 KB: a mapping of its own
    char *b = malloc(n), x;
    int up[2], dn[2], st = 0;
    if (!b || pipe(up) || pipe(dn)) return 1;
    memset(b, 'P', n);
    pid_t k = fork();
    if (k < 0) return 2;
    if (!k) {
      b[0] = 'C';
      if (write(up[1], "c", 1) != 1 || read(dn[0], b + 16384, 1) != 1) return 1;
      pid_t g = fork();
      if (g < 0) return 2;
      if (!g) { b[4096] = 'G'; return b[0] == 'C' && b[4096] == 'G' && b[16384] == 'd' && b[8192] == 'P' ? 7 : 1; }
      if (waitpid(g, &st, 0) != g || WEXITSTATUS(st) != 7) return 4;
      if (write(up[1], "kid", 3) != 3) return 1;
      return b[0] == 'C' && b[4096] == 'P' && b[8192] == 'P' && b[12288] == 'P' && b[16384] == 'd' ? 9 : 1; }
    if (read(up[0], &x, 1) != 1) return 3;
    long f0 = sysconf(_SC_AVPHYS_PAGES);
    b[0] = 'Q';
    long f1 = sysconf(_SC_AVPHYS_PAGES);
    b[8192] = 'R';
    for (int i = 0; i < 32; i++) b[20480 + 4096 * i] = 'S';   // shared still: each a copy
    long f2 = sysconf(_SC_AVPHYS_PAGES);
    if (write(dn[1], "d", 1) != 1 || read(up[0], b + 12288, 3) != 3) return 3;
    if (waitpid(k, &st, 0) != k) return 3;
    printf("cow: %d inplace %d copied %d mine %d\n", WEXITSTATUS(st), f0 - f1 < 2, f1 - f2 >= 16,
           b[0] == 'Q' && b[4096] == 'P' && b[8192] == 'R' && !memcmp(b + 12288, "kid", 3) && b[16384] == 'P');
    return 0; }
  if (argc == 2 && !strcmp(argv[1], "sig")) {
    stack_t ss;
    struct sigaction a;
    memset(&ss, 0, sizeof ss), memset(&a, 0, sizeof a);
    ss.ss_sp = sig_alt = malloc(65536), ss.ss_size = 65536;
    a.sa_sigaction = on_segv, a.sa_flags = SA_SIGINFO | SA_ONSTACK;
    if (!sig_alt || sigaltstack(&ss, NULL) || sigaction(SIGSEGV, &a, NULL)) return 1;
    void *m = mmap(NULL, 4096, PROT_NONE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
    if (m == MAP_FAILED) return 2;
    sig_page = m;
    int efault = write(1, m, 1) < 0 && errno == EFAULT;
    volatile double x = 1.5;
    double y = x * 3;
    sig_page[100] = 'Z';                         // faults: the handler opens it, and it runs again
    double z = y + x;
    sigset_t now;
    if (sigprocmask(SIG_BLOCK, NULL, &now)) return 3;
    printf("sig: hits %d alt %d efault %d z %d kept %d unblocked %d\n", sig_hits, sig_onalt, efault,
           (int) z, sig_page[100] == 'Z', !sigismember(&now, SIGSEGV));
    return 0; }
  if (argc == 2 && !strcmp(argv[1], "sigx")) {   // after the exec: what it kept
    struct sigaction o1, o2;
    sigset_t m;
    if (sigaction(SIGUSR1, NULL, &o1) || sigaction(SIGUSR2, NULL, &o2) || sigprocmask(SIG_BLOCK, NULL, &m)) return 1;
    kill(getpid(), SIGUSR1);                     // ignored, so it lives
    return o1.sa_handler == SIG_IGN && o2.sa_handler == SIG_DFL && sigismember(&m, SIGWINCH) ? 40 : 2; }
  if (argc == 2 && !strcmp(argv[1], "sigs")) {
    int go[2], in[2], st = 0, rs[5] = {0};
    char x;
    sigset_t ch;
    sigemptyset(&ch), sigaddset(&ch, SIGCHLD);
    if (pipe(go) || pipe(in) || sigprocmask(SIG_BLOCK, &ch, NULL)) return 1;
    int sfd = signalfd(-1, &ch, 0), chld = 0;
    if (sfd < 0) return 2;
    for (int k = 0; k < 5; k++) {
      pid_t c = fork();
      if (!c) {
        struct sigaction a;
        memset(&a, 0, sizeof a), a.sa_handler = on_usr;
        if (k == 0 || k == 1) {                  // a read broken off
          a.sa_flags = k == 0 ? SA_RESTART : 0;
          sigaction(SIGUSR1, &a, NULL), write(go[1], "r", 1);
          long n = read(in[0], &x, 1);
          return k == 0 ? (n == 1 && hits == 1 ? 10 : 3) : (n < 0 && errno == EINTR && hits == 1 ? 20 : 4); }
        if (k == 2) {                            // blocked, then let through
          sigset_t u;
          sigemptyset(&u), sigaddset(&u, SIGUSR2), sigaction(SIGUSR2, &a, NULL);
          sigprocmask(SIG_BLOCK, &u, NULL), write(go[1], "r", 1);
          long n = read(in[0], &x, 1);
          int was = hits;
          sigprocmask(SIG_UNBLOCK, &u, NULL);
          return n == 1 && !was && hits == 1 ? 30 : 5; }
        if (k == 3) {                            // past an exec
          sigset_t w;
          sigemptyset(&w), sigaddset(&w, SIGWINCH);
          signal(SIGUSR1, SIG_IGN), sigaction(SIGUSR2, &a, NULL), sigprocmask(SIG_BLOCK, &w, NULL);
          write(go[1], "r", 1);
          char *av[] = { "hello", "sigx", NULL };
          execv("/tmp/c/hello", av);
          return 6; }
        sigaction(SIGUSR1, &a, NULL), write(go[1], "r", 1);   // no call till it lands
        while (!hits) {}
        return 50; }
      if (c < 0 || read(go[0], &x, 1) != 1) return 7;
      if (k != 3) kill(c, k == 2 ? SIGUSR2 : SIGUSR1);
      if (k == 0 || k == 2) write(in[1], "x", 1);
      struct pollfd q = { sfd, POLLIN, 0 };
      struct signalfd_siginfo si;
      if (k == 0 && poll(&q, 1, -1) == 1 && read(sfd, &si, sizeof si) == sizeof si)   // the first end
        chld = si.ssi_signo == SIGCHLD && si.ssi_pid == (uint32_t) c && si.ssi_code == CLD_EXITED && si.ssi_status == 10;
      if (waitpid(c, &st, 0) != c) return 8;
      rs[k] = WIFEXITED(st) ? WEXITSTATUS(st) : 100 + WTERMSIG(st); }
    printf("sigs: restart %d eintr %d late %d exec %d tick %d chld %d\n", rs[0], rs[1], rs[2], rs[3], rs[4], chld);
    return 0; }
  if (argc == 2 && !strcmp(argv[1], "pg")) {
    int up[2], st = 0, me = getpid();
    char x;
    if (pipe(up)) return 1;
    int lead = getsid(0) == me && getpgid(0) == me, nosid = setsid() < 0 && errno == EPERM;
    pid_t k1 = fork();
    if (!k1) return read(up[0], &x, 1), 1;       // waits, till its group is ended
    pid_t k2 = fork();
    if (!k2) return read(up[0], &x, 1), 1;
    int grp = !setpgid(k1, k1) && !setpgid(k2, k1) && getpgid(k2) == k1 && getpgid(0) == me;
    int other = setpgid(k2, 99999) < 0 && errno == EPERM;
    int sent = !kill(-k1, SIGTERM), reaped = 1;
    for (int i = 0; i < 2; i++) {
      pid_t w = waitpid(-k1, &st, 0);
      reaped &= (w == k1 || w == k2) && WIFSIGNALED(st) && WTERMSIG(st) == SIGTERM; }
    int gone = waitpid(-k1, &st, WNOHANG) < 0 && errno == ECHILD;
    pid_t s = fork();
    if (!s) {
      if (setsid() != getpid() || getsid(0) != getpid() || open("/dev/tty", O_RDWR) >= 0) return 1;
      if (ioctl(0, TIOCSCTTY, 1) || tcgetpgrp(0) != getpid()) return 2;
      pid_t g = fork();
      if (!g) return read(up[0], &x, 1), 1;
      if (setpgid(g, g) || tcsetpgrp(0, g) || tcgetpgrp(0) != g) return 3;
      if (tcsetpgrp(0, 99999) == 0 || errno != EPERM || tcsetpgrp(0, getpgrp())) return 4;
      int t = open("/dev/tty", O_RDWR);
      if (t < 0 || !isatty(t) || kill(g, SIGTERM) || waitpid(g, &st, 0) != g) return 5;
      return 9; }
    if (waitpid(s, &st, 0) != s) return 2;
    printf("pg: lead %d nosid %d grp %d other %d sent %d reaped %d gone %d session %d\n",
           lead, nosid, grp, other, sent, reaped, gone, WEXITSTATUS(st));
    return 0; }
  char const *h = getenv("HELLO");
  printf("hello from C:");
  for (int i = 1; i < argc; i++) printf(" %s", argv[i]);
  printf(" in %s, HELLO=%s\n", getcwd(d, sizeof d) ? d : "?", h ? h : "unset");
  return argc > 1 ? atoi(argv[argc - 1]) & 255 : 0; }
