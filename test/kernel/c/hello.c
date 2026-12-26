/* test/kernel/c/hello.c -- a C program as an inle process (test/kernel/cprog.l, uproc.l): its
 * words, its cwd and its environment are its own, its status goes back. on x64 the kernel's
 * memory is not its own: `peek` reads the kernel's image and faults, `poke` hands it to write,
 * which refuses. `spin F` computes without a call until F turns up, so only the timer gets
 * the machine back; `cat` pours stdin to stdout, which waits on whoever writes the pipe, and
 * `rcat` says so first, and says each SIGCONT;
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
 * from a signalfd;
 * `jc` stops a child and lets it go, wait4 and a signalfd telling each; a group in the background
 * that reads its terminal stops, as one that sets its front does, and with the signal ignored the
 * read fails and the set goes on; `jt`, on a pty of its own, hears ^C, a new size and the master's
 * close as signals; `jk` takes the console and hears its ^C ^\ ^Z, typed through /proc/vt/kbdin,
 * what was typed before them gone; `orph` stops a grandchild in a group of its own, and its
 * parent's end, orphaning the group, hangs it up and lets it go; `pong N` trades a byte with
 * a child N times over two pipes and says how long it took; `clk` reads each clock: the
 * monotonic ones count from boot and go on across a sleep, a cpu-time one is refused; `wait`
 * sleeps and selects: each wait as long as asked, select's bits as a pipe stands, a bad fd or
 * span refused, and a signal ending a sleep early, its rest told; `unix` asks what a shell
 * asks: root's ids and no group, a umask kept, the limits, a real timer's SIGALRM, a script
 * run by its `#!` reader and a file with none refused, /dev/fd's names as links to what each
 * fd holds, access as root's, inodes and the read and write times as linux keeps them, a pty
 * from /dev/ptmx and its slave under /dev/pts, love's
 * verbs in /usr/bin, and a passwd naming root; `fds` holds an fd as high as the limit says, 1023, and none past it:
 * F_DUPFD from a floor, close-on-exec and nonblocking up there, select across them, and an
 * exec (`fdx`) keeping 255 and closing 1023; `daemon F` ends at once, its child writing F a
 * little later; `fifo` opens a named pipe as posix does: each end waiting for the other,
 * nonblocking at once or refused, a signal breaking the wait, both ends at once, its pipe
 * outliving its name; `spawn` posix_spawns itself (`kid`): a new session opening a pty's slave
 * takes it as its terminal and leads it, one opening it O_NOCTTY does not, and a new group stays
 * in the parent's session, and the leader's own child spawned in a group of its own with
 * TCSETPGROUP, SETSIGDEF and SETSIGMASK stands in front, SIGTTIN back to default and no mask;
 * `init`, run as pid 1, is its own child's grandchild's parent once that child ends, waits it,
 * and outlives a child's KILL, TERM and STOP sent to it */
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
#include <termios.h>
#include <time.h>
#include <sys/select.h>
#include <sys/resource.h>
#include <sys/time.h>
#include <sys/times.h>
#include <sys/stat.h>
#include <sys/socket.h>
#include <dirent.h>
#include <spawn.h>

#if defined(__riscv)
#define K_PEEK 0xffffffe000200000ull           // inside rv64's image window, the kernel's alone
#else
#define K_PEEK 0xffffff8000200000ull
#endif

static char *volatile sig_page, *sig_alt;
static volatile int sig_hits, sig_onalt;
static volatile int hits;
static void on_usr(int s) { (void) s, hits++; }
// ms on the monotonic clock
static long ms_now(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec * 1000L + t.tv_nsec / 1000000; }
static volatile int jt;
static void on_jt(int s) {
  if (s == SIGHUP) _exit(70);
  jt |= s == SIGINT ? 1 : s == SIGWINCH ? 2 : 0; }
static void on_rc(int s) { (void) s, write(1, "go!\n", 4); }
static volatile int jk;
static void on_jk(int s) { jk |= s == SIGINT ? 1 : s == SIGQUIT ? 2 : s == SIGTSTP ? 4 : 0; }
static volatile int og;
static void on_og(int s) { og |= s == SIGHUP ? 1 : s == SIGCONT ? 2 : 0; }
#ifndef WCONTINUED
#define WCONTINUED 8
#define WIFCONTINUED(s) ((s) == 0xffff)
#endif

static void on_segv(int s, siginfo_t *si, void *uc) {
  char here;
  sig_onalt = &here >= sig_alt && &here < sig_alt + 65536;
  if (s != SIGSEGV || si->si_addr != (void*) (sig_page + 100) || mprotect(sig_page, 4096, PROT_READ | PROT_WRITE)) _exit(11);
  sig_hits++, (void) uc; }

// a child of `sigs`, forked or spawned (`sigk`): k says how it takes a signal, its ready on gw,
// its read on ir. a spawned one spawns `sigx` where a forked one execs it: either keeps the
// ignored and the mask
static int sigkid(int k, int gw, int ir, int spawned) {
  char x;
  struct sigaction a;
  memset(&a, 0, sizeof a), a.sa_handler = on_usr;
  if (k == 0 || k == 1) {                  // a read broken off
    a.sa_flags = k == 0 ? SA_RESTART : 0;
    sigaction(SIGUSR1, &a, NULL), write(gw, "r", 1);
    long n = read(ir, &x, 1);
    return k == 0 ? (n == 1 && hits == 1 ? 10 : 3) : (n < 0 && errno == EINTR && hits == 1 ? 20 : 4); }
  if (k == 2) {                            // blocked, then let through
    sigset_t u;
    sigemptyset(&u), sigaddset(&u, SIGUSR2), sigaction(SIGUSR2, &a, NULL);
    sigprocmask(SIG_BLOCK, &u, NULL), write(gw, "r", 1);
    long n = read(ir, &x, 1);
    int was = hits;
    sigprocmask(SIG_UNBLOCK, &u, NULL);
    return n == 1 && !was && hits == 1 ? 30 : 5; }
  if (k == 3) {                            // past an exec
    sigset_t w;
    sigemptyset(&w), sigaddset(&w, SIGWINCH);
    signal(SIGUSR1, SIG_IGN), sigaction(SIGUSR2, &a, NULL), sigprocmask(SIG_BLOCK, &w, NULL);
    write(gw, "r", 1);
    char *av[] = { "hello", "sigx", NULL };
    if (!spawned) return execv("/tmp/c/hello", av), 6;
    extern char **environ;
    pid_t c;
    int st;
    return posix_spawn(&c, "/tmp/c/hello", NULL, NULL, av, environ) || waitpid(c, &st, 0) != c
           || !WIFEXITED(st) ? 6 : WEXITSTATUS(st); }
  sigaction(SIGUSR1, &a, NULL), write(gw, "r", 1);   // no call till it lands
  while (!hits) {}
  return 50; }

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
  if (argc == 2 && !strcmp(argv[1], "rcat")) {
    struct sigaction a;
    memset(&a, 0, sizeof a), a.sa_handler = on_rc, a.sa_flags = SA_RESTART;
    sigaction(SIGCONT, &a, NULL), write(1, "rdy!\n", 5);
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
  if (argc == 3 && !strcmp(argv[1], "sigk")) return sigkid(argv[2][0] - '0', 3, 0, 1);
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
      if (!c) return sigkid(k, go[1], in[0], 0);
      if (c < 0 && errno == ENOSYS) {          // no fork: the child spawned, its pipes as 3 and 0
        if (k == 4) continue;                   // it spins with no call, so none can end in a handler
        extern char **environ;
        posix_spawn_file_actions_t fa;
        posix_spawn_file_actions_init(&fa);
        posix_spawn_file_actions_adddup2(&fa, go[1], 3), posix_spawn_file_actions_adddup2(&fa, in[0], 0);
        char ks[2] = { (char) ('0' + k), 0 }, *av[] = { argv[0], "sigk", ks, NULL };
        if (posix_spawn(&c, argv[0], &fa, NULL, av, environ)) c = -1;
        posix_spawn_file_actions_destroy(&fa); }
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
      signal(SIGTTOU, SIG_IGN);                  // as a shell does, to set the front from behind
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
  if (argc == 2 && !strcmp(argv[1], "jc")) {
    int go[2], st = 0;
    char x;
    sigset_t ch;
    sigemptyset(&ch), sigaddset(&ch, SIGCHLD);
    if (pipe(go) || sigprocmask(SIG_BLOCK, &ch, NULL)) return 1;
    int sfd = signalfd(-1, &ch, 0);
    pid_t c = fork();
    if (!c) {                                    // a spinner, its SIGCONT handler counting
      struct sigaction a;
      memset(&a, 0, sizeof a), a.sa_handler = on_usr, sigaction(SIGCONT, &a, NULL);
      write(go[1], "r", 1);
      while (!hits) {}
      return read(go[0], &x, 1), 60; }           // past the parent's look at it
    if (sfd < 0 || c < 0 || read(go[0], &x, 1) != 1) return 2;
    struct signalfd_siginfo si;
    kill(c, SIGTSTP);
    int stop = waitpid(c, &st, WUNTRACED) == c && WIFSTOPPED(st) && WSTOPSIG(st) == SIGTSTP;
    int told = read(sfd, &si, sizeof si) == sizeof si && si.ssi_code == CLD_STOPPED
               && si.ssi_status == SIGTSTP && si.ssi_pid == (uint32_t) c;
    int once = waitpid(c, &st, WUNTRACED | WNOHANG) == 0;
    kill(c, SIGCONT);
    int cont = waitpid(c, &st, WCONTINUED) == c && WIFCONTINUED(st);
    write(go[1], "g", 1);
    int ran = waitpid(c, &st, 0) == c && WIFEXITED(st) && WEXITSTATUS(st) == 60;
    pid_t s = fork();
    if (!s) {                                    // a session of its own on fd 0's terminal
      int r = 0;
      if (setsid() != getpid() || ioctl(0, TIOCSCTTY, 1)) return 1;
      pid_t b = fork();
      if (!b) return setpgid(0, 0), read(0, &x, 1), 1;   // a background read
      setpgid(b, b);
      r |= (waitpid(b, &st, WUNTRACED) == b && WIFSTOPPED(st) && WSTOPSIG(st) == SIGTTIN) << 0;
      kill(b, SIGKILL);
      r |= (waitpid(b, &st, 0) == b && WIFSIGNALED(st) && WTERMSIG(st) == SIGKILL) << 1;
      pid_t o = fork();
      if (!o) return setpgid(0, 0), tcsetpgrp(0, getpgrp()) ? 1 : (read(go[0], &x, 1), 0);   // a background set
      setpgid(o, o);
      r |= (waitpid(o, &st, WUNTRACED) == o && WIFSTOPPED(st) && WSTOPSIG(st) == SIGTTOU) << 2;
      tcsetpgrp(0, o), kill(o, SIGCONT);       // in front, its set goes through
      r |= (waitpid(o, &st, WCONTINUED) == o && WIFCONTINUED(st)) << 3;
      write(go[1], "g", 1);
      r |= (waitpid(o, &st, 0) == o && WIFEXITED(st) && !WEXITSTATUS(st)) << 4;
      signal(SIGTTIN, SIG_IGN), signal(SIGTTOU, SIG_IGN);
      r |= (read(0, &x, 1) < 0 && errno == EIO) << 5;
      r |= !tcsetpgrp(0, getpgrp()) << 6;
      return r == 127 ? 9 : 10 + r; }
    if (s < 0 || waitpid(s, &st, 0) != s) return 3;
    printf("jc: stop %d told %d once %d cont %d ran %d bg %d\n", stop, told, once, cont, ran,
           WIFEXITED(st) ? WEXITSTATUS(st) : 100 + WTERMSIG(st));
    return 0; }
  if (argc == 2 && !strcmp(argv[1], "jt")) {
    struct sigaction a;
    memset(&a, 0, sizeof a), a.sa_handler = on_jt;
    sigaction(SIGINT, &a, NULL), sigaction(SIGWINCH, &a, NULL), sigaction(SIGHUP, &a, NULL);
    setsid();                                    // the kernel's own start leads one already
    if (getsid(0) != getpid() || ioctl(0, TIOCSCTTY, 0) || tcgetpgrp(0) != getpid()) return 1;
    char y, t[64];
    write(1, "r", 1);
    while (jt != 3) read(0, &y, 1);              // each signal breaks the read off
    struct winsize ws;
    ioctl(0, TIOCGWINSZ, &ws);
    int f = open("/tmp/jt.out", O_WRONLY | O_CREAT | O_TRUNC, 0644),
        n = snprintf(t, sizeof t, "jt: int 1 winch 1 size %d %d\n", ws.ws_row, ws.ws_col);
    if (f < 0 || write(f, t, (size_t) n) != n) return 2;
    close(f), write(1, "d", 1);
    for (;;) read(0, &y, 1);                     // till the hangup ends it
  }
  if (argc == 2 && !strcmp(argv[1], "jk")) {
    struct sigaction a;
    struct termios tc;
    char y = 0;
    memset(&a, 0, sizeof a), a.sa_handler = on_jk;
    sigaction(SIGINT, &a, NULL), sigaction(SIGQUIT, &a, NULL), sigaction(SIGTSTP, &a, NULL);
    if (ioctl(0, TIOCSCTTY, 1) || tcgetpgrp(0) != getpgrp() || tcgetattr(0, &tc)) return 1;
    tc.c_lflag |= ICANON | ISIG;
    if (tcsetattr(0, TCSANOW, &tc)) return 2;
    int f = open("/proc/vt/kbdin", O_WRONLY);
    if (f < 0 || write(f, "x\003\034\032", 4) != 4) return 3;
    close(f);
    while (jk != 7) {}                           // the timer gives the pump its turn
    if ((f = open("/proc/vt/kbdin", O_WRONLY)) < 0 || write(f, "y", 1) != 1) return 4;
    close(f);
    int got = read(0, &y, 1);
    printf("jk: int %d quit %d tstp %d next %c\n", jk & 1, jk >> 1 & 1, jk >> 2 & 1, got == 1 ? y : '?');
    return 0; }
  if (argc == 2 && !strcmp(argv[1], "orph")) {
    int r[2], st = 0;
    char m[64];
    if (pipe(r)) return 1;
    pid_t a = fork();
    if (!a) {                                    // the link: its group is not the grandchild's
      int go[2];
      char x;
      if (pipe(go)) _exit(1);
      pid_t b = fork();
      if (!b) {
        struct sigaction s;
        memset(&s, 0, sizeof s), s.sa_handler = on_og;
        sigaction(SIGHUP, &s, NULL), sigaction(SIGCONT, &s, NULL);
        setpgid(0, 0), write(go[1], "s", 1), raise(SIGSTOP);
        int n = snprintf(m, sizeof m, "orph: hup %d cont %d\n", og & 1, og >> 1 & 1);
        _exit(write(r[1], m, (size_t) n) == n ? 0 : 1); }
      if (b < 0 || read(go[0], &x, 1) != 1 || waitpid(b, &st, WUNTRACED) != b) _exit(2);
      _exit(WIFSTOPPED(st) ? 0 : 3); }
    close(r[1]);
    if (a < 0 || waitpid(a, &st, 0) != a || !WIFEXITED(st) || WEXITSTATUS(st)) return 2;
    struct pollfd q = { r[0], POLLIN, 0 };
    if (poll(&q, 1, 20000) != 1) return 3;     // no hangup came
    ssize_t n = read(r[0], m, sizeof m);
    return n > 0 && write(1, m, (size_t) n) == n ? 0 : 4; }
  if (argc == 3 && !strcmp(argv[1], "pong")) {
    int ab[2], ba[2], n = atoi(argv[2]), st = 0;
    char x = 'p';
    struct timespec t0, t1;
    if (pipe(ab) || pipe(ba)) return 1;
    pid_t c = fork();
    if (!c) {
      for (int i = 0; i < n; i++) if (read(ab[0], &x, 1) != 1 || write(ba[1], &x, 1) != 1) _exit(2);
      _exit(0); }
    if (clock_gettime(CLOCK_MONOTONIC, &t0)) return 5;
    for (int i = 0; i < n; i++) if (write(ab[1], &x, 1) != 1 || read(ba[0], &x, 1) != 1) return 3;
    if (clock_gettime(CLOCK_MONOTONIC, &t1)) return 5;
    if (c < 0 || waitpid(c, &st, 0) != c || !WIFEXITED(st) || WEXITSTATUS(st)) return 4;
    printf("pong: %d in %ld ms\n", n, (long) ((t1.tv_sec - t0.tv_sec) * 1000 + (t1.tv_nsec - t0.tv_nsec) / 1000000));
    return 0; }
  if (argc == 2 && !strcmp(argv[1], "wait")) {
    int bad = 0, p[2];
    long t;
    struct timespec ts = { 0, 50000000 }, rem;
    t = ms_now(); nanosleep(&ts, NULL); t = ms_now() - t;
    if (t < 40 || t > 2000) bad |= 1 << 0;
    ts.tv_nsec = 30000000;
    t = ms_now(); if (clock_nanosleep(CLOCK_MONOTONIC, 0, &ts, NULL)) bad |= 1 << 1;
    if (ms_now() - t < 20) bad |= 1 << 1;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    long at = ts.tv_sec * 1000L + ts.tv_nsec / 1000000 + 40;
    ts.tv_nsec += 40000000; if (ts.tv_nsec >= 1000000000) ts.tv_sec++, ts.tv_nsec -= 1000000000;
    if (clock_nanosleep(CLOCK_MONOTONIC, TIMER_ABSTIME, &ts, NULL) || ms_now() < at - 10) bad |= 1 << 2;
    ts = (struct timespec) { 0, 1000000 };
    if (clock_nanosleep(99, 0, &ts, NULL) != EINVAL) bad |= 1 << 3;          // no such clock
    ts.tv_nsec = 1000000000; errno = 0;
    if (nanosleep(&ts, NULL) != -1 || errno != EINVAL) bad |= 1 << 4;
    struct timeval tv = { 0, 50000 };
    t = ms_now();
    if (select(0, NULL, NULL, NULL, &tv) != 0 || ms_now() - t < 40) bad |= 1 << 5;
    fd_set r, w;
    if (pipe(p)) return 1;
    FD_ZERO(&r); FD_SET(p[0], &r); tv = (struct timeval) { 0, 0 };
    if (select(p[0] + 1, &r, NULL, NULL, &tv) != 0 || FD_ISSET(p[0], &r)) bad |= 1 << 6;
    if (write(p[1], "x", 1) != 1) return 1;
    FD_ZERO(&r); FD_SET(p[0], &r); FD_ZERO(&w); FD_SET(p[1], &w);
    if (select(p[1] + 1, &r, &w, NULL, NULL) != 2 || !FD_ISSET(p[0], &r) || !FD_ISSET(p[1], &w)) bad |= 1 << 7;
    char ch;
    if (read(p[0], &ch, 1) != 1) return 1;
    FD_ZERO(&r); FD_SET(60, &r); errno = 0;                                   // no such fd
    if (select(61, &r, NULL, NULL, NULL) != -1 || errno != EBADF) bad |= 1 << 8;
    struct sigaction sa = { 0 };
    sa.sa_handler = on_usr;                                                  // no SA_RESTART
    sigaction(SIGUSR1, &sa, NULL);
    pid_t c = fork();
    if (c < 0) return 1;
    if (!c) { poll(NULL, 0, 60); kill(getppid(), SIGUSR1); poll(NULL, 0, 60); if (write(p[1], "y", 1) != 1) _exit(1); _exit(0); }
    ts = (struct timespec) { 3, 0 }; errno = 0; t = ms_now();
    if (nanosleep(&ts, &rem) != -1 || errno != EINTR || rem.tv_sec < 1 || ms_now() - t > 2000) bad |= 1 << 9;
    FD_ZERO(&r); FD_SET(p[0], &r);                                            // woken by the child's write
    if (select(p[0] + 1, &r, NULL, NULL, NULL) != 1 || !FD_ISSET(p[0], &r)) bad |= 1 << 10;
    int st;
    if (waitpid(c, &st, 0) != c || !WIFEXITED(st) || WEXITSTATUS(st)) bad |= 1 << 10;
#ifdef __x86_64__
    t = ms_now();                                                             // x64's own numbers
    if (syscall(7, NULL, 0, 30) != 0 || ms_now() - t < 20) bad |= 1 << 11;
    tv = (struct timeval) { 0, 30000 };
    if (syscall(23, 0, NULL, NULL, NULL, &tv) != 0 || tv.tv_sec || tv.tv_usec) bad |= 1 << 12;
#endif
    return printf("wait: %s %d\n", bad ? "bad" : "ok", bad), 0; }
  if (argc == 2 && !strcmp(argv[1], "fifo")) {
    int bad = 0, r, w, st;
    char b[8];
    char const *f = "/tmp/c/ff";
    struct stat ss;
    pid_t c;
    unlink(f);
    if (mkfifo(f, 0640) || stat(f, &ss) || !S_ISFIFO(ss.st_mode) || (ss.st_mode & 0777) != 0640) bad |= 1 << 0;
    if (mkfifo(f, 0640) != -1 || errno != EEXIST) bad |= 1 << 1;
    if (chmod(f, 0600) || stat(f, &ss) || !S_ISFIFO(ss.st_mode)) bad |= 1 << 2;
    errno = 0;
    if (open(f, O_WRONLY | O_NONBLOCK) != -1 || errno != ENXIO) bad |= 1 << 3;   // no reader
    r = open(f, O_RDONLY | O_NONBLOCK);           // no writer: at once, and the end
    if (r < 0 || read(r, b, 1) != 0) bad |= 1 << 4;
    close(r);
    // a writer waits for its reader: the child's open parks until the parent's
    if (!(c = fork())) { w = open(f, O_WRONLY); _exit(w < 0 || write(w, "hi", 2) != 2); }
    poll(NULL, 0, 100);
    r = open(f, O_RDONLY);
    if (r < 0 || read(r, b, 8) != 2 || memcmp(b, "hi", 2) || read(r, b, 8) != 0) bad |= 1 << 5;
    close(r);
    if (waitpid(c, &st, 0) != c || !WIFEXITED(st) || WEXITSTATUS(st)) bad |= 1 << 6;
    // a reader waits for its writer, which comes later
    if (!(c = fork())) { poll(NULL, 0, 100); w = open(f, O_WRONLY); _exit(w < 0 || write(w, "yo", 2) != 2); }
    r = open(f, O_RDONLY);
    if (r < 0 || read(r, b, 8) != 2 || memcmp(b, "yo", 2)) bad |= 1 << 7;
    close(r);
    if (waitpid(c, &st, 0) != c || !WIFEXITED(st) || WEXITSTATUS(st)) bad |= 1 << 8;
    // a signal breaks a waiting open off, and leaves no reader behind
    struct sigaction sa = { 0 };
    sa.sa_handler = on_usr;
    sigaction(SIGALRM, &sa, NULL);
    struct itimerval it = { { 0, 0 }, { 0, 50000 } };
    setitimer(ITIMER_REAL, &it, NULL);
    errno = 0;
    if (open(f, O_RDONLY) != -1 || errno != EINTR) bad |= 1 << 9;
    errno = 0;
    if (open(f, O_WRONLY | O_NONBLOCK) != -1 || errno != ENXIO) bad |= 1 << 10;
    // both ends at once, never waiting; the pipe outlives its name
    r = open(f, O_RDWR);
    if (r < 0 || unlink(f) || stat(f, &ss) != -1) bad |= 1 << 11;
    if (write(r, "x", 1) != 1 || read(r, b, 8) != 1 || b[0] != 'x') bad |= 1 << 12;
    w = dup(r);                                   // a dup holds both sides too
    close(r);
    if (write(w, "z", 1) != 1 || read(w, b, 8) != 1 || b[0] != 'z') bad |= 1 << 13;
    close(w);
    return printf("fifo: %s %d\n", bad ? "bad" : "ok", bad), 0; }
  if (argc == 3 && !strcmp(argv[1], "kid")) {    // s: leads a session on its pty; n: no terminal; g: a group;
    char const *tn = ttyname(0);                  // f: s's child, spawned in front with its signals reset
    if (argv[2][0] == 's') {
      int b = (getsid(0) != getpid()) | (getpgrp() != getpid()) << 1 | (tcgetpgrp(0) != getpid()) << 2
              | (!tn || strncmp(tn, "/dev/pts/", 9)) << 3, st;
      extern char **environ;
      sigset_t d, u, none;
      sigemptyset(&d), sigaddset(&d, SIGTTIN), sigemptyset(&u), sigaddset(&u, SIGUSR1), sigemptyset(&none);
      signal(SIGTTIN, SIG_IGN), sigprocmask(SIG_BLOCK, &u, NULL);
      posix_spawnattr_t at;
      posix_spawnattr_init(&at);
      posix_spawnattr_setflags(&at, POSIX_SPAWN_SETPGROUP | POSIX_SPAWN_TCSETPGROUP | POSIX_SPAWN_SETSIGDEF | POSIX_SPAWN_SETSIGMASK);
      posix_spawnattr_setpgroup(&at, 0), posix_spawnattr_tcsetpgrp_np(&at, 0);
      posix_spawnattr_setsigdefault(&at, &d), posix_spawnattr_setsigmask(&at, &none);
      char *av[] = { argv[0], "kid", "f", NULL };
      pid_t c;
      if (posix_spawn(&c, argv[0], NULL, &at, av, environ) || waitpid(c, &st, 0) != c || !WIFEXITED(st)) b |= 16;
      else if (WEXITSTATUS(st)) b |= 16 | (WEXITSTATUS(st) & 7) << 5;
      return b; }
    if (argv[2][0] == 'f') {
      struct sigaction o;
      sigset_t m;
      sigaction(SIGTTIN, NULL, &o), sigprocmask(SIG_BLOCK, NULL, &m);
      return (getpgrp() != getpid()) | (tcgetpgrp(0) != getpgrp()) << 1 | (o.sa_handler != SIG_DFL) << 2
             | (sigismember(&m, SIGUSR1) == 1) << 3; }
    if (argv[2][0] == 'n') return (getsid(0) != getpid()) | (tcgetpgrp(0) != -1) << 1;
    return (getpgrp() != getpid()) | (getsid(0) == getpid()) << 1; }
  if (argc == 2 && !strcmp(argv[1], "spawn")) {
    extern char **environ;
    int bad = 0, m = posix_openpt(O_RDWR | O_NOCTTY), st;
    char const *pn = m >= 0 && !unlockpt(m) ? ptsname(m) : NULL;
    char const *ks[3] = { "s", "n", "g" };
    if (!pn) bad |= 1;
    for (int i = 0; pn && i < 3; i++) {
      posix_spawn_file_actions_t fa;
      posix_spawnattr_t at;
      posix_spawn_file_actions_init(&fa), posix_spawnattr_init(&at);
      posix_spawnattr_setflags(&at, i < 2 ? POSIX_SPAWN_SETSID : POSIX_SPAWN_SETPGROUP);
      posix_spawnattr_setpgroup(&at, 0);
      if (i < 2) posix_spawn_file_actions_addopen(&fa, 0, pn, i ? O_RDWR | O_NOCTTY : O_RDWR, 0);
      char *av[] = { argv[0], "kid", (char*) ks[i], NULL };
      pid_t c;
      if (posix_spawn(&c, argv[0], &fa, &at, av, environ)) bad |= 2 << (4 * i);
      else if (waitpid(c, &st, 0) != c || !WIFEXITED(st) || WEXITSTATUS(st)) bad |= (WEXITSTATUS(st) | 1) << (4 * i + 1);
      posix_spawn_file_actions_destroy(&fa), posix_spawnattr_destroy(&at); }
    return printf("spawn: %s %d\n", bad ? "bad" : "ok", bad), 0; }
  if (argc == 2 && !strcmp(argv[1], "fdx"))       // after the exec: 255 kept, 1023 closed on it
    return fcntl(255, F_GETFD) == 0 && fcntl(1023, F_GETFD) == -1 && errno == EBADF ? 41 : 3;
  if (argc == 2 && !strcmp(argv[1], "fds")) {
    int bad = 0, p[2];
    struct rlimit l;
    if (getrlimit(RLIMIT_NOFILE, &l) || l.rlim_cur != 1024 || sysconf(_SC_OPEN_MAX) != 1024
        || getdtablesize() != 1024) bad |= 1 << 0;
    if (dup2(1, 255) != 255 || dup2(1, 1023) != 1023) bad |= 1 << 1;
    errno = 0;
    if (dup2(1, 1024) != -1 || errno != EBADF) bad |= 1 << 2;
    if (fcntl(1, F_DUPFD, 900) != 900 || fcntl(1, F_DUPFD, 900) != 901) bad |= 1 << 3;
    errno = 0;
    if (fcntl(1, F_DUPFD, 1023) != -1 || errno != EMFILE) bad |= 1 << 3;  // 1023 is taken, and the last
    close(900), close(901);
    if (fcntl(1023, F_SETFD, FD_CLOEXEC) || fcntl(1023, F_GETFD) != FD_CLOEXEC || fcntl(255, F_GETFD) != 0) bad |= 1 << 4;
    if (pipe(p) || dup2(p[0], 700) != 700 || dup2(p[1], 701) != 701) return 1;
    close(p[0]), close(p[1]);
    char b[4];
    errno = 0;
    if (fcntl(700, F_SETFL, O_NONBLOCK) || !(fcntl(700, F_GETFL) & O_NONBLOCK) || read(700, b, 1) != -1 || errno != EAGAIN) bad |= 1 << 5;
    if (fcntl(701, F_GETFL) & O_NONBLOCK) bad |= 1 << 5;
    fd_set r;
    struct timeval tv = { 0, 0 };
    FD_ZERO(&r); FD_SET(700, &r);
    if (write(701, "q", 1) != 1 || select(701, &r, NULL, NULL, &tv) != 1 || !FD_ISSET(700, &r)) bad |= 1 << 6;
    pid_t c = fork();
    if (!c) { char *v[] = { "/tmp/c/hello", "fdx", NULL }; execv(v[0], v); _exit(9); }
    int st;
    if (c < 0 || waitpid(c, &st, 0) != c || !WIFEXITED(st) || WEXITSTATUS(st) != 41) bad |= 1 << 7;
    close(255), close(1023), close(700), close(701);
    return printf("fds: %s %d\n", bad ? "bad" : "ok", bad), 0; }
  if (argc == 2 && !strcmp(argv[1], "unix")) {
    int bad = 0, p[2];
    unsigned r, e, sv;
    struct rlimit l;
    if (getuid() || geteuid() || getgid() || getegid()) bad |= 1 << 0;
    if (getresuid(&r, &e, &sv) || r || e || sv) bad |= 1 << 1;
    if (getgroups(0, NULL) != 0) bad |= 1 << 2;
    if (umask(077) != 022 || umask(022) != 077) bad |= 1 << 3;
    if (getrlimit(RLIMIT_NOFILE, &l) || l.rlim_cur != 1024 || getrlimit(RLIMIT_STACK, &l) || l.rlim_cur != 1 << 20
        || getrlimit(RLIMIT_CPU, &l) || l.rlim_cur != RLIM_INFINITY) bad |= 1 << 4;
    struct sigaction sa = { 0 };
    sa.sa_handler = on_usr;
    sigaction(SIGALRM, &sa, NULL);
    struct itimerval it = { { 0, 0 }, { 0, 50000 } }, ot;
    long t = ms_now();
    hits = 0;
    if (setitimer(ITIMER_REAL, &it, NULL) || getitimer(ITIMER_REAL, &ot) || !ot.it_value.tv_usec) bad |= 1 << 6;
    while (!hits && ms_now() - t < 2000) poll(NULL, 0, 10);
    if (hits != 1 || ms_now() - t < 40) bad |= 1 << 5;
    if (getitimer(ITIMER_REAL, &ot) || ot.it_value.tv_sec || ot.it_value.tv_usec) bad |= 1 << 6;
    errno = 0;
    struct sockaddr sk;
    socklen_t skn = sizeof sk;
    if (getpeername(0, &sk, &skn) != -1 || errno != ENOTSOCK) bad |= 1 << 7;
    int f = open("/tmp/c/s1", O_WRONLY | O_CREAT | O_TRUNC, 0755);   // a script whose reader is this program
    if (f < 0 || write(f, "#! /tmp/c/hello  shebang \necho no\n", 34) != 34) bad |= 1 << 8;
    close(f);
    f = open("/tmp/c/s2", O_WRONLY | O_CREAT | O_TRUNC, 0755);
    if (f < 0 || write(f, "echo plain\n", 11) != 11) bad |= 1 << 9;
    close(f);
    if (pipe(p)) return 1;
    pid_t c = fork();
    if (!c) {
      dup2(p[1], 1), close(p[0]), close(p[1]);
      char *v[] = { "s1", "x", NULL };
      execv("/tmp/c/s1", v);
      _exit(9); }
    close(p[1]);
    char b[256];
    int n = 0, k, st;
    while (n < 255 && (k = (int) read(p[0], b + n, (size_t) (255 - n))) > 0) n += k;
    b[n] = 0, close(p[0]);
    if (waitpid(c, &st, 0) != c || strncmp(b, "hello from C: shebang /tmp/c/s1 x in", 36)) bad |= 1 << 8;
    char *v2[] = { "s2", NULL };
    errno = 0;
    if (execv("/tmp/c/s2", v2) != -1 || errno != ENOEXEC) bad |= 1 << 9;
    errno = 0;
    if (execv("/tmp/c/none", v2) != -1 || errno != ENOENT) bad |= 1 << 10;
    if (pipe(p)) return 1;
    snprintf(b, sizeof b, "/dev/fd/%d", p[1]);
    f = open(b, O_WRONLY);
    if (f < 0 || write(f, "z", 1) != 1 || read(p[0], b, 1) != 1 || b[0] != 'z') bad |= 1 << 11;
    // its name is a link to the pipe: stat follows it, lstat and readlink see it, access passes
    struct stat ss;
    char nm[32], ln[64];
    snprintf(nm, sizeof nm, "/dev/fd/%d", p[1]);
    if (stat(nm, &ss) || !S_ISFIFO(ss.st_mode) || lstat(nm, &ss) || !S_ISLNK(ss.st_mode)) bad |= 1 << 17;
    k = (int) readlink(nm, ln, sizeof ln - 1);
    if (k < 7 || memcmp(ln, "pipe:[", 6) || ln[k - 1] != ']' || access(nm, W_OK)) bad |= 1 << 17;
    close(f), close(p[0]), close(p[1]);
    errno = 0;
    if (stat(nm, &ss) != -1 || errno != ENOENT || stat("/dev/stdin", &ss)) bad |= 1 << 17;
    errno = 0;
    if (access("/usr/bin/sh", X_OK) || access("/etc/passwd", X_OK) != -1 || errno != EACCES) bad |= 1 << 18;
    errno = 0;
    if (access("/etc/passwd", R_OK | W_OK) || access("/tmp/c/none", F_OK) != -1 || errno != ENOENT) bad |= 1 << 18;
    errno = 0;
    if (open("/dev/fd/60", O_RDONLY) != -1 || errno != ENOENT) bad |= 1 << 11;
    k = (int) readlink("/usr/bin/sh", b, sizeof b - 1);
    if (k != 14 || memcmp(b, "/proc/self/exe", 14)) bad |= 1 << 12;
    if (stat("/usr/bin/sh", &ss) || !S_ISREG(ss.st_mode) || !(ss.st_mode & 0111)) bad |= 1 << 12;
    f = open("/etc/passwd", O_RDONLY);
    if (f < 0 || read(f, b, 5) != 5 || memcmp(b, "root:", 5)) bad |= 1 << 13;
    snprintf(nm, sizeof nm, "/dev/fd/%d", f);
    k = (int) readlink(nm, ln, sizeof ln);
    if (k != 11 || memcmp(ln, "/etc/passwd", 11)) bad |= 1 << 17;
    errno = 0;
    if (write(f, "x", 1) != -1 || errno != EBADF) bad |= 1 << 16;   // read-only, as linux says
    close(f);
    // inodes: each file its own, kept by a rename, the same by stat, fstat and a listing; a
    // pipe's ends one, on a device of their own
    struct stat s1, s2, s3;
    int i1 = open("/tmp/c/i1", O_CREAT | O_WRONLY, 0644), i2 = open("/tmp/c/i2", O_CREAT | O_WRONLY, 0644);
    if (i1 < 0 || i2 < 0 || stat("/tmp/c/i1", &s1) || stat("/tmp/c/i2", &s2) || fstat(i1, &s3)) bad |= 1 << 19;
    if (!s1.st_ino || s1.st_ino == s2.st_ino || s1.st_dev != s2.st_dev || s3.st_ino != s1.st_ino) bad |= 1 << 19;
    close(i1), close(i2);
    if (rename("/tmp/c/i2", "/tmp/c/i3") || stat("/tmp/c/i3", &s3) || s3.st_ino != s2.st_ino) bad |= 1 << 19;
    DIR *dd = opendir("/tmp/c");
    struct dirent *de;
    int seen = 0;
    while (dd && (de = readdir(dd))) seen |= !strcmp(de->d_name, "i1") && de->d_ino == s1.st_ino;
    if (!dd || closedir(dd) || !seen) bad |= 1 << 19;
    if (pipe(p) || fstat(p[0], &s2) || fstat(p[1], &s3) || s2.st_ino != s3.st_ino || s2.st_dev == s1.st_dev) bad |= 1 << 19;
    close(p[0]), close(p[1]);
    // times: a write after the last read is newer than it (test -N), a read catches up, and
    // utimensat sets either alone
    struct timespec nap = { 0, 20000000 }, tt[2] = { { 1000, 0 }, { 0, UTIME_OMIT } };
    nanosleep(&nap, NULL);
    i1 = open("/tmp/c/i1", O_WRONLY | O_TRUNC);
    if (i1 < 0 || write(i1, "abc", 3) != 3 || close(i1) || stat("/tmp/c/i1", &s1)) bad |= 1 << 20;
    if (!(s1.st_mtim.tv_sec > s1.st_atim.tv_sec || (s1.st_mtim.tv_sec == s1.st_atim.tv_sec && s1.st_mtim.tv_nsec > s1.st_atim.tv_nsec))) bad |= 1 << 20;
    i1 = open("/tmp/c/i1", O_RDONLY);
    if (i1 < 0 || read(i1, b, 3) != 3 || close(i1) || stat("/tmp/c/i1", &s2)) bad |= 1 << 20;
    if (s2.st_atim.tv_sec < s2.st_mtim.tv_sec || (s2.st_atim.tv_sec == s2.st_mtim.tv_sec && s2.st_atim.tv_nsec < s2.st_mtim.tv_nsec)) bad |= 1 << 20;
    if (utimensat(AT_FDCWD, "/tmp/c/i1", tt, 0) || stat("/tmp/c/i1", &s3) || s3.st_atim.tv_sec != 1000 || s3.st_mtim.tv_sec != s2.st_mtim.tv_sec) bad |= 1 << 20;
    // ptys: /dev/ptmx's master, its slave locked till unlockpt and then /dev/pts/N; the line
    // discipline between them, the slave's name and inode, a size set on the master, and a
    // new session taking the slave as its terminal; the name gone with the master
    int pm = posix_openpt(O_RDWR | O_NOCTTY), ps = -1;
    char const *sn = pm < 0 ? NULL : ptsname(pm);
    char pnm[64];
    if (pm < 0 || !sn || strncmp(sn, "/dev/pts/", 9) || grantpt(pm)) bad |= 1 << 21;
    else {
      strcpy(pnm, sn);
      if (open(pnm, O_RDWR | O_NOCTTY) >= 0 || errno != EIO) bad |= 1 << 21;
      if (unlockpt(pm) || (ps = open(pnm, O_RDWR | O_NOCTTY)) < 0) bad |= 1 << 21;
      if (ps >= 0) {
        char nb[64];
        struct winsize w = { 30, 100, 0, 0 }, w2;
        if (!isatty(ps) || !isatty(pm) || ttyname_r(ps, nb, sizeof nb) || strcmp(nb, pnm)) bad |= 1 << 21;
        if (stat(pnm, &s1) || fstat(ps, &s2) || s1.st_ino != s2.st_ino || !S_ISCHR(s1.st_mode)) bad |= 1 << 21;
        if (write(pm, "hi\n", 3) != 3 || read(ps, b, sizeof b) != 3 || memcmp(b, "hi\n", 3)) bad |= 1 << 21;
        if (read(pm, b, 4) != 4 || memcmp(b, "hi\r\n", 4)) bad |= 1 << 21;          // the echo
        if (write(ps, "x\n", 2) != 2 || read(pm, b, 3) != 3 || memcmp(b, "x\r\n", 3)) bad |= 1 << 21;
        if (ioctl(pm, TIOCSWINSZ, &w) || ioctl(ps, TIOCGWINSZ, &w2) || w2.ws_row != 30 || w2.ws_col != 100) bad |= 1 << 21;
        pid_t k = fork();
        if (!k) {
          int t = setsid() < 0 ? -1 : open(pnm, O_RDWR);
          _exit(t < 0 || tcgetpgrp(t) != getpid() || open("/dev/tty", O_RDWR) < 0); }
        int st;
        if (k < 0 || waitpid(k, &st, 0) != k || !WIFEXITED(st) || WEXITSTATUS(st)) bad |= 1 << 21;
        close(ps); }
      close(pm);
      if (!stat(pnm, &s1) || errno != ENOENT) bad |= 1 << 21; }
    umask(077);
    if (mkdir("/tmp/c/um", 0777) || stat("/tmp/c/um", &ss) || (ss.st_mode & 0777) != 0700) bad |= 1 << 14;
    umask(022);
    struct tms tm;
    struct rusage ru;
    if (times(&tm) == (clock_t) -1 || getrusage(RUSAGE_SELF, &ru)) bad |= 1 << 15;
    return printf("unix: %s %d\n", bad ? "bad" : "ok", bad), 0; }
  if (argc == 2 && !strcmp(argv[1], "init")) {    // as pid 1, the kernel's kinit
    int bad = 0, st = 0, kid[2];
    char x = 0;
    if (getpid() != 1 || getppid() != 0) bad |= 1;
    if (pipe(kid)) return 9;
    pid_t a = fork();
    if (!a) {                                    // the link ends at once; its child outlives it
      pid_t b = fork();
      if (!b) {
        poll(NULL, 0, 150);
        char pp = (char) ('0' + getppid());
        _exit(write(kid[1], &pp, 1) == 1 ? 7 : 1); }
      _exit(b < 0 ? 1 : 0); }
    close(kid[1]);
    if (a < 0 || waitpid(a, &st, 0) != a || !WIFEXITED(st) || WEXITSTATUS(st)) bad |= 2;
    pid_t o = wait(&st);                         // the grandchild, now init's own
    if (o <= 0 || o == a || !WIFEXITED(st) || WEXITSTATUS(st) != 7) bad |= 4;
    if (read(kid[0], &x, 1) != 1 || x != '1') bad |= 8;
    pid_t c = fork();
    if (!c) _exit(kill(1, SIGKILL) || kill(1, SIGTERM) || kill(1, SIGSTOP) ? 1 : 0);
    if (c < 0 || waitpid(c, &st, 0) != c || !WIFEXITED(st) || WEXITSTATUS(st)) bad |= 16;
    poll(NULL, 0, 50);                           // still here, the signals dropped
    errno = 0;
#if defined(__x86_64__)
    long const nr_reboot = 169;
#else
    long const nr_reboot = 142;                  // aarch64's and riscv64's
#endif
    if (syscall(nr_reboot, 1L, 2L, 3L, 0L) != -1 || errno != EINVAL) bad |= 32;   // no magic, no reboot
    return printf("init: %s %d\n", bad ? "bad" : "ok", bad), bad ? 3 : 0; }
  if (argc == 3 && !strcmp(argv[1], "daemon")) {
    signal(SIGHUP, SIG_IGN);                    // its parent's end, a leader's, may hang it up first
    pid_t c = fork();
    if (c < 0) return 1;
    if (c) return 0;
    char t[256];
    snprintf(t, sizeof t, "%s.t", argv[2]);
    if (setsid() < 0) _exit(3);
    poll(NULL, 0, 300);                         // well after its parent has gone
    FILE *f = fopen(t, "w");
    if (!f || fputs("daemon: done\n", f) < 0 || fclose(f) || rename(t, argv[2])) _exit(2);
    _exit(0); }
  if (argc == 2 && !strcmp(argv[1], "clk")) {
    struct timespec t[8];
    int bad = 0;
    for (int k = 0; k < 8; k++) if (k != 2 && k != 3 && clock_gettime(k, &t[k])) bad |= 1 << k;
    errno = 0;
    if (clock_gettime(2, &t[2]) != -1 || errno != EINVAL) bad |= 1 << 2;   // the process's cpu time
    long long m0 = t[1].tv_sec * 1000LL + t[1].tv_nsec / 1000000;
    if (t[1].tv_sec >= t[0].tv_sec / 2) bad |= 1 << 8;                      // from boot, not the epoch
    if (t[7].tv_sec - t[1].tv_sec > 1 || t[1].tv_sec - t[7].tv_sec > 1) bad |= 1 << 9;
    poll(NULL, 0, 50);
    if (clock_gettime(1, &t[1])) bad |= 1 << 10;
    if (t[1].tv_sec * 1000LL + t[1].tv_nsec / 1000000 - m0 < 40) bad |= 1 << 11;
    return printf("clk: %s %d\n", bad ? "bad" : "ok", bad), 0; }
  char const *h = getenv("HELLO");
  printf("hello from C:");
  for (int i = 1; i < argc; i++) printf(" %s", argv[i]);
  printf(" in %s, HELLO=%s\n", getcwd(d, sizeof d) ? d : "?", h ? h : "unset");
  return argc > 1 ? atoi(argv[argc - 1]) & 255 : 0; }
