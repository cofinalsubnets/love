// src/inle/sys.c -- inle's syscall door: moonlibc's __love_call lands here when __love_osv is -1
// (set at kmain). the numbers are linux's per arch (impl.h's NR_*); an unmapped one is -ENOSYS
#include "../apps/moon/lib/moonlibc/impl.h"
#include <stdint.h>
#include <sys/utsname.h>
#include <sys/vfs.h>
#include <sys/signalfd.h>
#include <sys/resource.h>
#include <sys/times.h>
#include "kface.h"

// what a hosted __love_start would arm: the environment and
// stdout/stderr write-through on fds 1 and 2. kmain calls this after the osv
// HOME for the shell's prompt and the nest; quay keeps 24-bit colour
static char *k_env0[] = { "HOME=/home", "COLORTERM=truecolor", 0 };
void k_seat_init(void) {
  environ = k_env0;
  stdout->fd = 1; stdout->wr = 1;
  stderr->fd = 2; stderr->wr = 1; }

// a kernel-side fd is an absolute row: a task's `write(1, ..)` reaches row 1, not what its parent
// handed it; redirection lives in the task's ports. the faces are kmain.c's (kface.h)

// a dirfd is honored as AT_FDCWD only: the ramfs has one cwd
static long at_ok(long dfd, char const *p) {
  if (!p) return -EFAULT;
  return (dfd == AT_FDCWD || p[0] == '/') ? 0 : -ENOTSUP; }

static long k_openat(long dfd, char const *p, long fl, long mode) {   // mode is not ours:
  long r = at_ok(dfd, p);                                            // the ramfs mints 0644
  if (r) return r;
  long acc = fl & 3;
  if (fl & O_DIRECTORY) {                       // opendir's lane, read-only by nature
    if (acc != O_RDONLY) return -EINVAL;
    return k_fs_opendir(p, strlen(p)); }
  // O_RDWR as O_WRONLY: a written file's handle reads as well
  char m = acc == O_RDONLY ? 'r'
         : acc != O_WRONLY && acc != O_RDWR ? 0
         : (fl & O_APPEND) ? 'a'
         : (fl & O_TRUNC) ? 'w'
         : (fl & O_CREAT) ? 'c' : 'o';
  if (!m) return -EINVAL;
  if (acc == O_RDWR) m = (char) (m - 32);      // a capital: a fifo opens both its ends
  r = k_fs_open(p, strlen(p), m);
  // a directory opened read-only: the face keeps 'r' misses cheap, so it is found here,
  // -EISDIR for an explicit entry, a stat for a synthesized one
  if (r == -EISDIR && m == 'r') return k_fs_opendir(p, strlen(p));
  if (r == -ENOENT && m == 'r') {
    struct k_st t;
    if (!k_fs_stat(p, strlen(p), &t, true) && (t.mode & 040000))
      return k_fs_opendir(p, strlen(p)); }
  return r; }

// ino/nlink/uid/dev are invented here; the ramfs knows none of them
static void stat_fab(struct stat *st, struct k_st const *t) {
  *st = (struct stat) {0};
  st->st_mode = (unsigned) t->mode;
  st->st_nlink = 1;
  st->st_size = (long) t->size;
  st->st_blksize = 4096;
  st->st_blocks = (long) ((t->size + 511) / 512);
  st->st_mtim.tv_sec = (long) (t->ms / 1000);
  st->st_mtim.tv_nsec = (long) (t->ms % 1000) * 1000000;
  st->st_ctim = st->st_mtim;
  st->st_atim.tv_sec = (long) (t->ams / 1000);
  st->st_atim.tv_nsec = (long) (t->ams % 1000) * 1000000;
  st->st_ino = t->ino, st->st_dev = t->dev; }

#ifdef __ILP32__
// a 32-bit libc asks statx (fstat.c's floor), and reads linux's record
static void statx_fab(struct __lx_statx *sx, struct k_st const *t) {
  *sx = (struct __lx_statx) {0};
  sx->stx_mask = STATX_BASIC_STATS, sx->stx_blksize = 4096, sx->stx_nlink = 1;
  sx->stx_mode = (unsigned short) t->mode;
  sx->stx_size = t->size, sx->stx_blocks = (t->size + 511) / 512;
  sx->stx_mtime.tv_sec = (long long) (t->ms / 1000);
  sx->stx_mtime.tv_nsec = (unsigned) (t->ms % 1000) * 1000000;
  sx->stx_ctime = sx->stx_mtime;
  sx->stx_atime.tv_sec = (long long) (t->ams / 1000);
  sx->stx_atime.tv_nsec = (unsigned) (t->ams % 1000) * 1000000;
  sx->stx_ino = t->ino, sx->stx_dev_minor = (unsigned) t->dev; }
#endif

static long k_statat(long dfd, char const *p, struct stat *st, long fl) {
 long r = at_ok(dfd, p);
 if (r || !st) return r ? r : -EFAULT;
 struct k_st t;
 // AT_SYMLINK_NOFOLLOW tells lstat from stat
 if ((r = k_fs_stat(p, strlen(p), &t, !(fl & AT_SYMLINK_NOFOLLOW)))) return r;
 stat_fab(st, &t);
 return 0; }

// the ramfs's room is the heap's: its pages, all and spare, as ramfs's magic reports them
static long k_statfs(char const *p, struct statfs *f) {
 if (!p || !f) return -EFAULT;
 long r = k_fs_statfs(p, strlen(p));
 if (r) return r;
 uintptr_t all, spare;
 k_ram(&all, &spare);
 *f = (struct statfs) {0};
 f->f_type = 0x858458f6, f->f_bsize = f->f_frsize = 4096, f->f_namelen = 255;
 f->f_blocks = all * sizeof(uintptr_t) / 4096;
 f->f_bfree = f->f_bavail = spare * sizeof(uintptr_t) / 4096;
 return 0; }

static long k_utimeat(long dfd, char const *p, struct timespec const *ts, long fl) {
 long r = at_ok(dfd, p);
 if (r) return r;
 uintptr_t t[2];
 for (int k = 0; k < 2; k++)                      // atime, mtime: now, kept, or as asked
  t[k] = !ts || ts[k].tv_nsec == UTIME_NOW ? k_clock_ms() : ts[k].tv_nsec == UTIME_OMIT ? k_omit
       : (uintptr_t) ts[k].tv_sec * 1000 + (uintptr_t) ts[k].tv_nsec / 1000000;
 return t[0] == k_omit && t[1] == k_omit ? 0 : k_fs_utime(p, strlen(p), t[0], t[1]); }


// the card and the paper, each held by one caller at a time: a process by its pid, the kernel,
// pid 0, as -1. the paper is the console's, the kernel's, while no one holds it
static long k_horn_pid, k_paper_pid;
static long k_seat_call(long pid, long n, long a, long b, long c, long d) {
 long *own = n <= NR_horn_close ? &k_horn_pid : &k_paper_pid, held = *own ? *own : -1;
 pid = pid ? pid : -1;
 if (held != pid && !(*own == 0 && (n == NR_horn_open || n == NR_paper))) return -EBUSY;
 switch (n) {
  case NR_horn_open:  { int r = k_horn_open((int) a); if (!r) *own = pid; return r; }
  case NR_horn_write: return k_horn_write((unsigned char const*) a, (uintptr_t) b);
  case NR_horn_lag:   return (long) k_horn_lag();
  case NR_horn_close: return k_horn_close(), *own = 0, 0;
  case NR_paper: {
   long r = k_paper((int) a, (intptr_t*) b);
   return *own = r > 0 ? pid : 0, r; }
  case NR_scan:  return k_scan((intptr_t*) a);
  case NR_show:  return k_show((uint8_t const*) a, (uintptr_t) b, c, d);
  case NR_grab:  return k_grip((int) a, b, c);
  default:       return k_text(); } }
// a process gone gives back what it held
static void k_seat_end(long pid) {
 if (k_horn_pid == pid) k_horn_close(), k_horn_pid = 0;
 if (k_paper_pid == pid) k_paper(0, NULL), k_paper_pid = 0; }

// the argument-refusal arms have no caller in the tree: defensive, not covered
struct k_proc;
static long k_term_ioctl(struct k_proc *p, int kf, unsigned long q, void *arg);
long __love_inle(long n, long a, long b, long c, long d, long e, long f) {
 long r;
 switch (n) {
  case NR_write: return k_fd_writek((int) a, (void const*) b, c);
  case NR_read:  return k_fd_readk((int) a, (void *) b, c);
  case NR_close: return k_fd_close((int) a);
  case NR_lseek: return k_fd_lseek((int) a, b, (int) c);
  case NR_ftruncate: return k_fd_truncate((int) a, b);
  case NR_openat:     return k_openat(a, (char const*) b, c, d);
  case NR_newfstatat: return k_statat(a, (char const*) b, (struct stat *) c, d);
#ifdef __ILP32__
  case NR_statfs64: return b != sizeof(struct statfs) ? -EINVAL : k_statfs((char const*) a, (struct statfs *) c);
#else
  case NR_statfs: return k_statfs((char const*) a, (struct statfs *) b);
#endif
#ifdef __ILP32__
  case NR_statx: {
   struct k_st t;
   char const *p = (char const*) b;
   if (!e || !p) return -EFAULT;
   // an empty path with AT_EMPTY_PATH is fstat's ask
   if ((c & AT_EMPTY_PATH) && !*p) r = k_fd_stat((int) a, &t);
   else if (!(r = at_ok(a, p))) r = k_fs_stat(p, strlen(p), &t, !(c & AT_SYMLINK_NOFOLLOW));
   if (r) return r;
   statx_fab((struct __lx_statx*) e, &t);
   return 0; }
#endif
  case NR_faccessat: {                        // (dfd, path, mode): a link followed, as linux's 3-word call
   struct k_st t;
   if ((r = at_ok(a, (char const*) b))) return r;
   if ((r = k_fs_stat((char const*) b, strlen((char const*) b), &t, true))) return r;
   return k_access(&t, c); }
  case NR_utimensat:  return k_utimeat(a, (char const*) b, (struct timespec const*) c, d);
  case NR_mkdirat:
   if ((r = at_ok(a, (char const*) b))) return r;
   return k_fs_mkdir((char const*) b, strlen((char const*) b), (uintptr_t) c & 07777);
  case NR_unlinkat:
   if ((r = at_ok(a, (char const*) b))) return r;
   return (c & AT_REMOVEDIR)
    ? k_fs_rmdir((char const*) b, strlen((char const*) b))
    : k_fs_unlink((char const*) b, strlen((char const*) b));
  case NR_symlinkat:                          // (target, dfd, linkpath)
   if (!a) return -EFAULT;
   if ((r = at_ok(b, (char const*) c))) return r;
   return k_fs_symlink((char const*) a, strlen((char const*) a),
                       (char const*) c, strlen((char const*) c));
  case NR_readlinkat:                         // (dfd, path, buf, size) -> the byte count
   if ((r = at_ok(a, (char const*) b))) return r;
   if (!c) return -EFAULT;
   return k_fs_readlink((char const*) b, strlen((char const*) b), (char*) c, (uintptr_t) d);
  case NR_renameat:
   if ((r = at_ok(a, (char const*) b)) || (r = at_ok(c, (char const*) d))) return r;
   return k_fs_rename((char const*) b, strlen((char const*) b),
                      (char const*) d, strlen((char const*) d));
  // riscv's only rename; any flag asks for semantics this fs lacks, so it is refused
  case NR_renameat2:
   if (e) return -EINVAL;
   if ((r = at_ok(a, (char const*) b)) || (r = at_ok(c, (char const*) d))) return r;
   return k_fs_rename((char const*) b, strlen((char const*) b),
                      (char const*) d, strlen((char const*) d));
  case NR_chdir:
   if (!a) return -EFAULT;
   return k_fs_chdir((char const*) a, strlen((char const*) a));
  case NR_fchdir: return k_fd_chdir((int) a);
  case NR_getcwd:
   if (!a) return -EFAULT;
   if ((r = k_fs_getcwd((char*) a, (uintptr_t) b))) return r;
   return (long) strlen((char*) a) + 1;     // getcwd(2)'s answer: the length, NUL counted
  case NR_fchmodat:
   if ((r = at_ok(a, (char const*) b))) return r;
   return k_fs_chmod((char const*) b, strlen((char const*) b), (uintptr_t) c);
  case NR_pipe2:
   if (!a) return -EFAULT;
   if (b) return -EINVAL;                    // no close-on-exec where nothing execs
   return k_fd_pipe((int*) a);
  case NR_dup3:
   if (c) return -EINVAL;
   return k_fd_dup3((int) a, (int) b);
  case NR_fcntl:
   switch (b) {
    case F_DUPFD: case F_DUPFD_CLOEXEC: return k_fd_dup((int) a, (int) c);   // nothing execs
    case F_GETFD: case F_SETFD: case F_GETFL: {   // flag words this seat does not keep, but
     struct k_st t;                               // the kernel's own reads never block
     return k_fd_stat((int) a, &t) ? -EBADF : b == F_GETFL ? O_NONBLOCK : 0; }
    default: return -EINVAL; }
  case NR_fstat: {
   if (!b) return -EFAULT;
   struct k_st t;
   if ((r = k_fd_stat((int) a, &t))) return r;
   stat_fab((struct stat*) b, &t);
   return 0; }
  case NR_getdents64:
   if (!b) return -EFAULT;
   return k_fd_dents((int) a, (void *) b, c);
  // malloc's arenas over kmallocwa: anonymous, kernel-placed, munmap frees the whole block.
  // zeroed, as MAP_ANONYMOUS promises and calloc trusts
  case NR_mmap: {
   if (a || (int) e != -1 || b <= 0) return -38;         // ENOSYS: not our shape
   void *p = kmallocwa(((uintptr_t) b + 4095) / 4096 * (4096 / sizeof(uintptr_t)), 4096);
   if (!p) return -12;                                   // ENOMEM
   memset(p, 0, (size_t) b);
   return (long) p; }
  case NR_munmap:
   if (!a || (a & 4095)) return -22;                     // EINVAL
   kfree((void *) a);
   return 0;
  // the hhdm is NX in 2 MiB entries shared with the exec window: every heap page is already
  // R/W, and an exec ask is refused rather than faked
  case NR_mprotect: return (c & 4) ? -EACCES : 0;
  // the one clock: love_clock (posix.c) reads it here
  case NR_clock_gettime: {
   // linux's ids: realtime (0) and its coarse (5) from the epoch; monotonic (1), raw (4),
   // coarse (6) and boottime (7) from boot. a cpu-time clock is refused: nothing counts it
   bool wall = a == 0 || a == 5;
   if (!wall && a != 1 && a != 4 && a != 6 && a != 7) return -EINVAL;
   if (!b) return -EFAULT;
   struct timespec *ts = (struct timespec *) b;
   uintptr_t ms = wall ? k_clock_ms() : k_boot_ms();
   ts->tv_sec = (long) (ms / 1000);
   ts->tv_nsec = (long) (ms % 1000) * 1000000;
   return 0; }
  // fd.c's waits: no timeout is forever, a zero one only asks. the mask is not ours
  case NR_ppoll: {
   struct timespec const *ts = (struct timespec const*) c;
   uintptr_t ms = ts ? (uintptr_t) ts->tv_sec * 1000 + (uintptr_t) ts->tv_nsec / 1000000 : 0;
   return k_poll((struct wait_fd*) a, b, ms, ts && !ms); }
  // the card and the paper, for horn.c and screen.c
  case NR_horn_open: case NR_horn_write: case NR_horn_lag: case NR_horn_close:
  case NR_paper: case NR_scan: case NR_show: case NR_grab: case NR_text:
   return k_seat_call(0, n, a, b, c, d);
  // the kernel is pid 0, as linux's idle is, its tasks threads. it leads its group
  case NR_getpid: return 0;
  case NR_getpgid: return a;
  // its end is the machine's
  case NR_exit: case NR_exit_group: k_reset(); return 0;
  // the ram is the kernel's heap, in words
  case NR_sysinfo: {
   struct k_sysinfo *s = (struct k_sysinfo *) a;
   if (!s) return -EFAULT;
   uintptr_t all, spare;
   k_ram(&all, &spare);
   memset(s, 0, sizeof *s);
   s->uptime = (long) (k_clock_ms() / 1000);
   s->totalram = all, s->freeram = spare, s->mem_unit = sizeof(uintptr_t);
   return 0; }
  case NR_ioctl: return k_term_ioctl(NULL, (int) a, (unsigned long) b, (void *) c);
  case NR_uname: {
   struct utsname *u = (struct utsname *) a;
   if (!u) return -EFAULT;
   memset(u, 0, sizeof *u);
   strcpy(u->sysname, "Inle");
   strcpy(u->nodename, "inle");
#if defined(__x86_64__)
   strcpy(u->machine, "x86_64");
#elif defined(__aarch64__)
   strcpy(u->machine, "aarch64");
#elif defined(__riscv)
   strcpy(u->machine, "riscv64");
#elif defined(__wasm__)
   strcpy(u->machine, "wasm32");
#endif
   return 0; }
  // a task takes no signal: a handler is accepted and never runs, and a read answers the default
  case NR_rt_sigaction:
   if (c) memset((void *) c, 0, sizeof(struct __ksigaction));
   return 0;
  default:       return -38; } }                       // ENOSYS

// processes: a wasm instance, or on x64 an address space (x64/proc.c), calling k_proc_call.
// the kernel keeps its pid, parent, group, session, cwd and fds; status as wait4 lays it, the
// signal in the low byte

struct k_proc { int pid, ppid, pgid, sid, ctty, live, status, exitw, stop, note, mask, pend, kern;
                uint32_t pgen; uint64_t alrm, ival;
                uint64_t cx[k_proc_fds / 64], nb[k_proc_fds / 64];
                uintptr_t cwd_n;
                char cwd[256];
                int fd[k_proc_fds];                 // the process's fd -> the kernel's, -1 none
                struct k_ksig *sg;
                void *m; };                         // ctty: its controlling terminal's kernel fd,
                                                    // -1 none; stop: the signal holding it, 0
                                                    // none; note: wait4's news, 1 stopped, 2
                                                    // continued; cx: close-on-exec, nb:
                                                    // nonblocking bits; mask: its umask; alrm: when
                                                    // its real timer fires (boot ms, 0 none), ival
                                                    // what it then rearms by; m: the seat's machine;
                                                    // pend: a fifo end its open waits to hand it,
                                                    // -1 none, pgen the other side's opens then;
                                                    // kern: the kernel started it and reaps it;
                                                    // sg: its signals when it has no machine
static struct k_proc *k_procs;
static int k_procs_n, k_pid_next = 2;               // 0 is the kernel, 1 is init's alone

// a process with no machine of its own (a wasm instance) keeps its signals here, as uproc.h
// keeps an ELF's: each action as rt_sigaction lays it, the blocked set, and the pending set with
// each one's sender, code and status. a handler runs as a call ends (k_proc_wsig, cpu.mjs)
#define K_NSIG 64
#define K_SA_NOCLDSTOP 1ull
#define K_SA_RESTART 0x10000000ull
#define K_SA_NODEFER 0x40000000ull
#define K_SA_RESETHAND 0x80000000ull
#define K_UNBLOCKABLE (1ull << (SIGKILL - 1) | 1ull << (SIGSTOP - 1))
struct k_ksig { uint64_t h[K_NSIG + 1], fl[K_NSIG + 1], mk[K_NSIG + 1], blocked, pend;
                int32_t from[K_NSIG + 1], code[K_NSIG + 1], st[K_NSIG + 1]; };
static struct k_ksig *k_ksg(struct k_proc *p) {
  if (!p->sg && (p->sg = kmallocw((sizeof *p->sg + sizeof(uintptr_t) - 1) / sizeof(uintptr_t))))
    memset(p->sg, 0, sizeof *p->sg);
  return p->sg; }

// a call that must wait: the seat holds it and asks again, the process none the wiser
#define K_RESTART -512

// the seat's doors: start pid's program on NUL-ended words, love's or code's -> -errno to refuse
__attribute__((weak)) long k_proc_start(long pid, char const *av, uintptr_t an,
                                        char const *ev, uintptr_t en,
                                        char const *code, uintptr_t cn) {
  return (void) pid, (void) av, (void) an, (void) ev, (void) en, (void) code, (void) cn, -ENOSYS; }
__attribute__((weak)) void k_proc_stop(long pid) { (void) pid; }
__attribute__((weak)) long k_proc_run(void *m) { return (void) m, 0; }
__attribute__((weak)) void k_proc_drop(void *m) { (void) m; }
__attribute__((weak)) long k_proc_clone(void *m, long pid) { return (void) m, (void) pid, -ENOSYS; }
__attribute__((weak)) bool k_proc_forks(void) { return false; }
__attribute__((weak)) int k_proc_sig(void *m, int sig, int from, int code, int st) {
  return (void) m, (void) sig, (void) from, (void) code, (void) st, 0; }
__attribute__((weak)) int k_proc_sigtake(void *m, uint64_t mask, int *from, int *code, int *st) {
  return (void) m, (void) mask, (void) from, (void) code, (void) st, 0; }
__attribute__((weak)) uint64_t k_proc_sigpend(void *m) { return (void) m, 0; }
__attribute__((weak)) bool k_proc_sigquiet(void *m, int sig) { return (void) m, (void) sig, false; }

// q's signals, its machine's or the kernel's: 0 the default is ours to do, 2 dropped, 1 kept
static int k_psig(struct k_proc *q, int sig, int from, int code, int st) {
  if (q->m) return k_proc_sig(q->m, sig, from, code, st);
  struct k_ksig *g = q->sg;
  if (!g || sig < 1 || sig > K_NSIG) return 0;
  if (sig == SIGCHLD && code >= 5 && g->fl[sig] & K_SA_NOCLDSTOP) return 2;
  bool blk = g->blocked >> (sig - 1) & 1;
  if (!blk && g->h[sig] <= 1) return g->h[sig] ? 2 : 0;
  g->pend |= 1ull << (sig - 1), g->from[sig] = from, g->code[sig] = code, g->st[sig] = st;
  return 1; }
static int k_psigtake(struct k_proc *q, uint64_t mask, int *from, int *code, int *st) {
  if (q->m) return k_proc_sigtake(q->m, mask, from, code, st);
  uint64_t w = q->sg ? q->sg->pend & mask : 0;
  if (!w) return 0;
  int s = 1;
  while (!(w & 1)) w >>= 1, s++;
  q->sg->pend &= ~(1ull << (s - 1));
  *from = q->sg->from[s], *code = q->sg->code[s], *st = q->sg->st[s];
  return s; }
static uint64_t k_psigpend(struct k_proc *q) { return q->m ? k_proc_sigpend(q->m) : q->sg ? q->sg->pend : 0; }
static bool k_psigquiet(struct k_proc *q, int sig) {
  if (q->m) return k_proc_sigquiet(q->m, sig);
  return q->sg && sig >= 1 && sig <= K_NSIG && (q->sg->h[sig] == 1 || q->sg->blocked >> (sig - 1) & 1); }

static struct k_proc *k_proc_of(long pid) {
  for (int i = 0; i < k_procs_n; i++) if (k_procs[i].pid == pid) return &k_procs[i];
  return NULL; }
// init, pid 1, running: what an orphan's parent becomes
static bool k_init_up(void) { struct k_proc const *i = k_proc_of(1); return i && i->live; }

// where the seat keeps pid's machine
void **k_proc_seat(long pid) {
  struct k_proc *p = k_proc_of(pid);
  return p ? &p->m : NULL; }

unsigned char const *k_proc_fixed(long pid, long fd, uintptr_t *n) {
  struct k_proc *p = k_proc_of(pid);
  long kf = p && p->live ? k_pfd(p, fd) : -1;
  return kf < 0 ? NULL : k_fd_fixed((int) kf, n); }

// a record reaped while its machine is held stays taken until the pump lets it go
static struct k_proc *k_proc_slot(void) {
  for (int i = 0; i < k_procs_n; i++) if (!k_procs[i].pid && !k_procs[i].m) return &k_procs[i];
  int m = k_procs_n ? 2 * k_procs_n : 8;
  struct k_proc *t = k_grab((uintptr_t) m * sizeof *t);
  if (!t) return NULL;
  for (int i = 0; i < m; i++) t[i] = i < k_procs_n ? k_procs[i] : (struct k_proc) {0};
  k_drop(k_procs);
  struct k_proc *p = &t[k_procs_n];
  k_procs = t, k_procs_n = m;
  return p; }

static void k_pbit(uint64_t *m, long fd, bool on) { m[fd / 64] = on ? m[fd / 64] | 1ull << fd % 64 : m[fd / 64] & ~(1ull << fd % 64); }
static bool k_pis(uint64_t const *m, long fd) { return m[fd / 64] >> fd % 64 & 1; }
static void k_pcx(struct k_proc *p, long fd, bool on) { k_pbit(p->cx, fd, on); }

// kf at the lowest free fd from `at`; with none, kf closed and -EMFILE
static long k_pfd_put(struct k_proc *p, long kf, long at, bool cx) {
  if (kf < 0) return kf;
  for (long i = at < 0 ? 0 : at; i < k_proc_fds; i++)
    if (p->fd[i] < 0) return p->fd[i] = (int) kf, k_pcx(p, i, cx), k_pbit(p->nb, i, 0), i;
  k_fd_close((int) kf);
  return -EMFILE; }

static long k_pfd(struct k_proc const *p, long fd) {
  return fd >= 0 && fd < k_proc_fds ? p->fd[fd] : -1; }

// p's parent hears of it: CLD_EXITED 1, CLD_KILLED 2, CLD_STOPPED 5, CLD_CONTINUED 6
static void k_proc_chld(struct k_proc const *p, int code, int st) {
  struct k_proc *pp = p->ppid > 0 ? k_proc_of(p->ppid) : NULL;
  if (pp && pp->live) k_psig(pp, SIGCHLD, p->pid, code, st); }

// group pg of session sid, orphaned (no member's parent in another of its groups) with a member
// stopped, is hung up and let go, as posix's exit does to a group it orphans
static void k_pg_orphan(int pg, int sid) {
  bool stopped = false;
  for (int i = 0; i < k_procs_n; i++) {
    struct k_proc const *q = &k_procs[i], *pp;
    if (!q->pid || !q->live || q->pgid != pg) continue;
    if ((pp = q->ppid > 0 ? k_proc_of(q->ppid) : NULL) && pp->live && pp->pgid != pg && pp->sid == sid) return;
    stopped |= q->stop != 0; }
  if (stopped) k_proc_signal(-pg, SIGHUP), k_proc_signal(-pg, SIGCONT); }

// the exit pipe's close wakes the task standing in for the process. its children go to init,
// the ended ones told to it; with no init, an orphan is reaped by none.
// a leader's end frees its terminal and hangs up the group in front; a group whose link the end
// was, its own or a child's, may be orphaned by it
static void k_proc_end(struct k_proc *p, int status) {
  k_bell();                                                  // a parent's wait4
  struct k_tjob *j = p->ctty >= 0 ? k_fd_tjob(p->ctty) : NULL;
  long hup = 0;
  if (j && p->sid == p->pid && j->sid == p->sid) hup = k_fd_pfg(p->ctty, -1), j->sid = 0, k_fd_pfg(p->ctty, 0);
  if (p->ctty >= 0) k_fd_close(p->ctty), p->ctty = -1;
  if (p->pend >= 0) k_fd_close(p->pend), p->pend = -1;
  for (int i = 0; i < k_proc_fds; i++) if (p->fd[i] >= 0) k_fd_close(p->fd[i]), p->fd[i] = -1;
  p->live = 0, p->status = status, memset(p->cx, 0, sizeof p->cx), memset(p->nb, 0, sizeof p->nb);
  if (p->sg) kfree(p->sg), p->sg = NULL;
  k_seat_end(p->pid);
  if (hup > 0) k_proc_signal(-hup, SIGHUP), k_proc_signal(-hup, SIGCONT);
  k_proc_chld(p, status & 127 ? 2 : 1, status & 127 ? status & 127 : status >> 8);
  if (p->exitw >= 0) k_fd_close(p->exitw), p->exitw = -1;
  struct k_proc const *pp = p->ppid > 0 ? k_proc_of(p->ppid) : NULL;
  if (pp && pp->live && pp->pgid != p->pgid && pp->sid == p->sid) k_pg_orphan(p->pgid, p->sid);
  bool init = k_init_up();
  for (int i = 0; i < k_procs_n; i++) {
    struct k_proc *q = &k_procs[i];
    if (!q->pid || q == p || q->ppid != p->pid) continue;
    q->ppid = init ? 1 : 0;
    if (!q->live) {
      if (!init) q->pid = 0;
      else k_proc_chld(q, q->status & 127 ? 2 : 1, q->status & 127 ? q->status & 127 : q->status >> 8);
      continue; }
    if (q->pgid != p->pgid && q->sid == p->sid) k_pg_orphan(q->pgid, q->sid); }
  if (!p->ppid && !p->kern) p->pid = 0; }

// the pending signals of mask go unanswered
static void k_proc_unpend(struct k_proc *q, uint64_t mask) {
  int f, c, s;
  while (k_psigtake(q, mask, &f, &c, &s)) {} }

// a stop holds q from its next turn till a SIGCONT lets it go, its parent told of each; a stop
// drops a pending SIGCONT, and a SIGCONT the pending stops
static void k_proc_halt(struct k_proc *q, int sig) {
  k_bell();
  k_proc_unpend(q, 1ull << (SIGCONT - 1));
  if (q->live && !q->stop) q->stop = sig, q->note = 1, k_proc_chld(q, 5, sig); }
static void k_proc_cont(struct k_proc *q) {
  k_bell();
  k_proc_unpend(q, 0xfull << (SIGSTOP - 1));
  if (q->live && q->stop) q->stop = 0, q->note = 2, k_proc_chld(q, 6, SIGCONT); }

// sig to q from pid `from`: a SIGCONT lets q go first; then its machine keeps it (a handler's,
// or blocked) or drops it (ignored), or the default is done here: a stop holds q, the rest end
// it but for the signals whose default leaves it be
// init takes from others only what it has a handler or a block for, as linux's does: no
// default reaches it, and no KILL or STOP; its own signals are anyone's
static void k_proc_send(struct k_proc *q, int sig, int from) {
  k_bell();                                                  // a wait it breaks off, a signalfd's read
  if (q->pid == 1 && from != 1) {
    if (sig != SIGKILL && sig != SIGSTOP) k_psig(q, sig, from, 0, 0);
    return; }
  if (sig == SIGCONT) k_proc_cont(q);
  if (sig != SIGKILL && sig != SIGSTOP && k_psig(q, sig, from, 0, 0)) return;
  if (k_sig_stop(sig)) k_proc_halt(q, sig);
  else if (sig == SIGKILL || !k_sig_dflign(sig)) k_proc_stop(q->pid), k_proc_end(q, sig); }

void k_proc_signal(long who, int sig) {
  for (int i = 0; i < k_procs_n; i++) {
    struct k_proc *q = &k_procs[i];
    if (q->pid && q->live && (who > 0 ? q->pid == who : q->pgid == -who)) k_proc_send(q, sig, 0); } }

bool k_proc_held(long pid) {
  struct k_proc const *q = k_proc_of(pid);
  return q && q->live && q->stop; }

// a background group's touch of its own terminal: sig to the group, the call waiting till it is
// in front -> 0 in front or not its terminal; a read the signal can't stop -EIO, a write goes on
static long k_proc_bg(struct k_proc *p, long kf, int sig) {
  if (p->ctty < 0 || kf < 0 || k_fd_tjob((int) kf) != k_fd_tjob(p->ctty)) return 0;
  long f = k_fd_pfg((int) kf, -1);
  if (f <= 0 || f == p->pgid) return 0;
  if (k_psigquiet(p, sig)) return sig == SIGTTIN ? -EIO : 0;
  return k_proc_signal(-p->pgid, sig), K_RESTART; }

// a signalfd's read: a record for each pending signal of the mask, as many as fit -> bytes;
// none pending waits, or -EAGAIN when nb
static long k_proc_sigread(struct k_proc *p, uint64_t mask, struct signalfd_siginfo *d, long n, bool nb) {
  if (n < (long) sizeof *d) return -EINVAL;
  long k = 0;
  for (int s, from, code, st; k + (long) sizeof *d <= n
       && (s = k_psigtake(p, mask, &from, &code, &st)); k += (long) sizeof *d, d++) {
    memset(d, 0, sizeof *d);
    d->ssi_signo = (uint32_t) s, d->ssi_code = code, d->ssi_pid = (uint32_t) from, d->ssi_status = st; }
  return k ? k : nb ? -EAGAIN : K_RESTART; }

// is there a live process in group g of session s?
static bool k_pgrp_in(int g, int s) {
  for (int i = 0; i < k_procs_n; i++)
    if (k_procs[i].pid && k_procs[i].live && k_procs[i].pgid == g && k_procs[i].sid == s) return true;
  return false; }

// kf, a terminal no live session holds, becomes leader p's controlling one, its group in front;
// force takes it from a session that holds it. -> 0, or -EPERM/-ENOTTY
static long k_proc_ctty(struct k_proc *p, long kf, bool force) {
  struct k_tjob *j = kf >= 0 ? k_fd_tjob((int) kf) : NULL;
  if (!j) return -ENOTTY;
  if (p->sid != p->pid || p->ctty >= 0) return p->ctty >= 0 && k_fd_tjob(p->ctty) == j ? 0 : -EPERM;
  bool held = false;
  for (int i = 0; j->sid && i < k_procs_n; i++)
    held |= k_procs[i].pid == j->sid && k_procs[i].live && &k_procs[i] != p;
  if (held && !force) return -EPERM;
  long d = k_fd_dup((int) kf, 3);
  if (d < 0) return d;
  p->ctty = (int) d, j->sid = p->sid, k_fd_pfg(d, p->pgid);
  return 0; }

// is kf p's controlling terminal? -> its row, else NULL
static struct k_tjob *k_proc_tty(struct k_proc const *p, long kf) {
  struct k_tjob *j = kf >= 0 ? k_fd_tjob((int) kf) : NULL;
  return j && p->ctty >= 0 && k_fd_tjob(p->ctty) == j && j->sid == p->sid ? j : NULL; }

// setpgid(pid, pg): p itself or a child in its session, never a session leader, into a new
// group of its own or one of its session's. a child's group is the parent's to set after a
// spawn too: here the child has not run yet, so there is no race to close from its side
static long k_proc_setpgid(struct k_proc *p, long pid, long pg) {
  struct k_proc *q = !pid || pid == p->pid ? p : k_proc_of(pid);
  if (pid < 0 || pg < 0) return -EINVAL;
  if (!q || !q->live || (q != p && q->ppid != p->pid)) return -ESRCH;
  if (q->sid != p->sid || q->sid == q->pid) return -EPERM;
  int g = pg ? (int) pg : q->pid;
  if (g != q->pid && !k_pgrp_in(g, q->sid)) return -EPERM;
  q->pgid = g;
  return 0; }

// setsid: p leads a new session and group of its own, with no terminal; a group leader may not
static long k_proc_setsid(struct k_proc *p) {
  for (int i = 0; i < k_procs_n; i++)
    if (k_procs[i].pid && k_procs[i].live && k_procs[i].pgid == p->pid) return -EPERM;
  if (p->ctty >= 0) k_fd_close(p->ctty), p->ctty = -1;
  return p->sid = p->pgid = p->pid; }

// path's bytes under p's cwd when they are a program here (wasm, or ELF on metal), else NULL
#if defined(__wasm__)
static unsigned char const magic[4] = { 0, 'a', 's', 'm' };     // the code a process runs
#else
static unsigned char const magic[4] = { 0x7f, 'E', 'L', 'F' };
#endif
static char *k_proc_code(struct k_proc *p, char const *path, uintptr_t pn, uintptr_t *n) {
  unsigned char h[4];
  struct k_st st;
  char *b = NULL;
  k_fs_cwd_swap(p->cwd, &p->cwd_n);
  int fd = k_fs_stat(path, pn, &st, true) || (st.mode & 040000) || st.size < 8 ? -1 : k_fs_open(path, pn, 'r');
  if (fd >= 0 && k_fd_read(fd, h, 4) == 4 && !memcmp(h, magic, 4)
      && (b = kmallocw((st.size + sizeof(uintptr_t) - 1) / sizeof(uintptr_t)))) {
    memcpy(b, h, 4);
    uintptr_t at = 4;
    for (long r = 1; at < st.size && r > 0; at += r > 0 ? (uintptr_t) r : 0)
      r = k_fd_read(fd, b + at, (long) (st.size - at));
    if (at < st.size) kfree(b), b = NULL;
    *n = at; }
  if (fd >= 0) k_fd_close(fd);
  k_fs_cwd_swap(p->cwd, &p->cwd_n);
  return b; }

// love itself, as a process reads its own link and starts it again: its words follow argv0
static char const k_self[] = "/proc/self/exe";

// a path to a program runs as itself; anything else, a bare word above all, is love's,
// woken from /proc/image (kfs.c's), else bare. the prime's own verbs, bake and wake, are always bare.
// a link to love itself is the verb its name says, as a hosted love reads its argv[0]
static char const *k_selfln(struct k_proc *p, char const *f) {
  char to[sizeof k_self];
  char const *sl = NULL;
  for (char const *q = f; *q; q++) if (*q == '/') sl = q;
  if (!sl || !sl[1]) return NULL;
  k_fs_cwd_swap(p->cwd, &p->cwd_n);
  intptr_t tn = k_fs_readlink(f, strlen(f), to, sizeof to);
  k_fs_cwd_swap(p->cwd, &p->cwd_n);
  return tn == (intptr_t) sizeof k_self - 1 && !memcmp(to, k_self, sizeof k_self - 1) ? sl + 1 : NULL; }
static long k_proc_go(struct k_proc *p, char const *f, char const *av, uintptr_t an,
                      char const *ev, uintptr_t en) {
  char const *vb = k_selfln(p, f);
  if (vb) f = vb;
  bool self = !strcmp(f, k_self);
  uintptr_t cn = 0, fn = self ? 0 : strlen(f);
  char *code = !self && memchr(f, '/', fn) ? k_proc_code(p, f, fn, &cn) : NULL;
  if (code) {
    long r = k_proc_start(p->pid, av, an, ev, en, code, cn);
    kfree(code);
    return r; }
  static char const wake[] = "love\0wake\0/proc/image";
  struct k_st st;
  bool bare = !strcmp(f, "bake") || !strcmp(f, "wake"),
       img = !bare && !k_fs_stat(wake + 10, sizeof wake - 11, &st, true);
  uintptr_t a0 = an ? strlen(av) + 1 : 0,
            pn = img ? sizeof wake : 5,
            fw = self ? 0 : fn + 1, n = pn + fw + an - a0;
  char *b = k_grab(n);
  if (!b) return -ENOMEM;
  memcpy(b, wake, pn), memcpy(b + pn, f, fw), memcpy(b + pn + fw, av + a0, an - a0);
  long r = k_proc_start(p->pid, b, n, ev, en, NULL, 0);
  k_drop(b);
  return r; }

// a turn for each process -> 0 none, 1 all waiting, 2 one wants another turn. a turn may
// spawn, and the table move under it
long k_proc_pump(void) {
  long r = 0;
  k_bell_hear(), k_con_sigs();
  for (int i = 0; i < k_procs_n; i++) {
    void *m = k_procs[i].m;
    if (!m) continue;
    uint64_t now = k_boot_ms();
    if (k_procs[i].alrm && k_procs[i].live && now >= k_procs[i].alrm)
      k_procs[i].alrm = k_procs[i].ival ? now + k_procs[i].ival : 0, k_proc_send(&k_procs[i], SIGALRM, 0);
    long t = k_procs[i].live && !k_procs[i].stop ? k_proc_run(m) : 0;   // a stopped one waits
    if (k_procs[i].m != m) k_proc_drop(m), t = 2;   // an exec laid a new machine in its place
    else if (!k_procs[i].live) k_proc_drop(m), k_procs[i].m = NULL;
    else r = r > t ? r : t ? t : 1; }
  return r; }

// -> its pid, *wr the read end of the pipe that ends when it does; -errno to refuse
// init asks for pid 1, refused while one holds it; any other takes the next
long k_proc_new(char const *av, uintptr_t an, char const *ev, uintptr_t en,
                int const fds[3], int *wr, bool init) {
  if (init && k_proc_of(1)) return -EBUSY;
  struct k_proc *p = k_proc_slot();
  if (!p) return -ENOMEM;
  int const pid = init ? 1 : k_pid_next;
  *p = (struct k_proc) { .pid = pid, .ppid = 0, .pgid = pid, .sid = pid, .kern = 1,
                         .ctty = -1, .live = 1, .exitw = -1, .mask = 022, .pend = -1 };
  for (int i = 0; i < k_proc_fds; i++) p->fd[i] = -1;
  char b[258];
  if (k_fs_getcwd(b, sizeof b)) b[0] = '/', b[1] = 0;
  p->cwd_n = strlen(b + 1), memcpy(p->cwd, b + 1, p->cwd_n);
  int w[2] = { -1, -1 };
  long r = k_fd_pipe(w);
  if (!r) p->exitw = w[1];
  for (int i = 0; !r && i < 3; i++) {
    long kf = k_fd_dup(fds[i], 3);
    if (kf < 0) r = kf;
    else p->fd[i] = (int) kf; }
  if (!r) k_proc_ctty(p, p->fd[0], false);
  if (!r) r = an ? k_proc_go(p, av, av, an, ev, en) : -EINVAL;
  if (r) {
    k_proc_end(p, 0);
    if (w[0] >= 0) k_fd_close(w[0]);
    p->pid = 0;
    return r; }
  *wr = w[0];
  return init ? 1 : k_pid_next++; }

// ..ended by a signal from the kernel, as its own kill would: the task standing in for it is
// the one a shell stills
long k_proc_kill(long pid, long sig) { return k_proc_call(pid, NR_kill, pid, sig, 0, 0, 0, 0); }

// -> the status as a shell reads it, the slot freed; -EAGAIN while it runs
long k_proc_reap(long pid) {
  struct k_proc *p = k_proc_of(pid);
  if (!p) return -ECHILD;
  if (p->live) return -EAGAIN;
  p->pid = 0;
  return p->status & 0x7f ? 128 + (p->status & 0x7f) : p->status >> 8 & 255; }

// posix_spawn's actions, (op fd src) triples, 1 a dup2 and 2 a close; 3 a new session and 4
// the group src (0 its own), as its attributes; 5 fd's pty slave its terminal, as an open in
// the child takes one; 6 signal fd back to its default, 7 its group in front of fd's terminal,
// 8 the mask (fd its low word, src its high), which a child with a machine starts with anyway;
// then close-on-exec
static long k_proc_acts(struct k_proc *q, int const *op, long n) {
  for (long i = 0; i < n; i++, op += 3) {
    int fd = op[1], src = op[2];
    if (op[0] == 3) { long r = k_proc_setsid(q); if (r < 0) return r; continue; }
    if (op[0] == 6) {
      if (fd < 1 || fd > K_NSIG) return -EINVAL;
      if (q->sg) q->sg->h[fd] = 0, q->sg->fl[fd] = 0, q->sg->mk[fd] = 0;
      continue; }
    if (op[0] == 7) {
      long kf = k_pfd(q, fd);
      if (!k_proc_tty(q, kf)) return -ENOTTY;
      k_fd_pfg((int) kf, q->pgid);
      continue; }
    if (op[0] == 8) {
      if (q->sg) q->sg->blocked = ((uint64_t) (uint32_t) fd | (uint64_t) (uint32_t) src << 32) & ~K_UNBLOCKABLE;
      continue; }
    if (op[0] == 4) {
      int g = src ? src : q->pid;
      bool there = g == q->pid;
      for (int j = 0; !there && j < k_procs_n; j++)
        there = k_procs[j].pid && k_procs[j].live && k_procs[j].pgid == g && k_procs[j].sid == q->sid;
      if (!there || q->sid == q->pid) return -EPERM;
      q->pgid = g;
      continue; }
    if (op[0] == 5) {
      if (fd >= 0 && fd < k_proc_fds && q->fd[fd] >= 0 && k_pty_side(q->fd[fd], NULL) == 2
          && q->sid == q->pid && q->ctty < 0)
        (void) k_proc_ctty(q, q->fd[fd], false);
      continue; }
    if (fd < 0 || fd >= k_proc_fds) return -EBADF;
    if (op[0] == 2) { if (q->fd[fd] >= 0) k_fd_close(q->fd[fd]), q->fd[fd] = -1, k_pcx(q, fd, 0); continue; }
    if (op[0] != 1 || src < 0 || src >= k_proc_fds || q->fd[src] < 0) return -EBADF;
    if (src != fd) {
      long kf = k_fd_dup(q->fd[src], 3);
      if (kf < 0) return kf;
      if (q->fd[fd] >= 0) k_fd_close(q->fd[fd]);
      q->fd[fd] = (int) kf;
      k_pbit(q->nb, fd, k_pis(q->nb, src)); }
    k_pcx(q, fd, 0); }
  for (int i = 0; i < k_proc_fds; i++)
    if (k_pis(q->cx, i) && q->fd[i] >= 0) k_fd_close(q->fd[i]), q->fd[i] = -1;
  memset(q->cx, 0, sizeof q->cx);
  return 0; }

// a new record for pid's child, its cwd and fds pid's -> 0 with it in *qp, or -errno
static long k_proc_kin(long pid, struct k_proc **qp) {
  struct k_proc *q = *qp = k_proc_slot(), *p = k_proc_of(pid);   // the slot may move the table
  if (!q) return -ENOMEM;
  *q = (struct k_proc) { .pid = k_pid_next, .ppid = p->pid, .pgid = p->pgid, .sid = p->sid,
                         .ctty = p->ctty < 0 ? -1 : (int) k_fd_dup(p->ctty, 3), .live = 1, .exitw = -1,
                         .mask = p->mask, .pend = -1, .cwd_n = p->cwd_n };
  memcpy(q->cx, p->cx, sizeof q->cx), memcpy(q->nb, p->nb, sizeof q->nb);
  if (q->ctty < -1) q->ctty = -1;
  if (p->sg && k_ksg(q)) {                         // a new program: the ignored stay so, the mask too
    for (int s = 1; s <= K_NSIG; s++) q->sg->h[s] = p->sg->h[s] == 1;
    q->sg->blocked = p->sg->blocked; }
  memcpy(q->cwd, p->cwd, p->cwd_n);
  long r = 0;
  for (int i = 0; i < k_proc_fds; i++) {
    long kf = p->fd[i] < 0 || r ? -1 : k_fd_dup(p->fd[i], 3);
    if (kf < -1) r = kf;
    q->fd[i] = kf < 0 ? -1 : (int) kf; }
  return r; }

// ..and it gone again, r the answer
static long k_proc_unkin(struct k_proc *q, long r) {
  if (q) q->ppid = 0, q->kern = 1, k_proc_end(q, 0), q->pid = 0;
  return r; }

// w: the file, then argv -> the child's pid. a #! script runs by its reader, as exec runs one;
// a file that is neither code nor a script is love's, woken on it
static long k_proc_spawn(long pid, char const *w, long wn, char const *ev, long en,
                         int const *op, long on) {
  if (!w || wn < 1 || w[wn - 1] || (en && (!ev || ev[en - 1]))) return -EINVAL;
  long fn = (long) strlen(w) + 1;
  struct k_proc *q;
  long r = k_proc_kin(pid, &q);
  if (!r) r = k_proc_acts(q, op, on / 12);
  char const *path = w;
  char *v = (char*) w + fn;                          // argv, a script's reader's once it has one
  uintptr_t vn = (uintptr_t) (wn - fn);
  long s = r ? 0 : k_proc_script(q, &path, &v, &vn);
  if (s && s != -ENOEXEC) r = s;
  if (!r) r = s ? k_proc_go(q, w, w + fn, (uintptr_t) (wn - fn), ev, (uintptr_t) en)
                : k_proc_go(q, path, v, vn, ev, (uintptr_t) en);
  if (v != w + fn) k_drop(v);
  return r ? k_proc_unkin(q, r) : k_pid_next++; }

// execve: p becomes path's program on av and ev, its close-on-exec fds shut. the seat lays
// the new machine in the old one's place; a refusal leaves the old one running
// what an exec of path runs: code, love's own word or link, or a script's reader, `#!` naming
// it and at most one word for it, the script's path and the rest of argv after them, as linux
// reads one, four deep. any other file is no program (ENOEXEC): its caller may read it itself.
// *w and *wn are argv, a fresh one in its place once a reader is found, *path its first word
static long k_proc_script(struct k_proc *p, char const **path, char **w, uintptr_t *wn) {
  for (int hop = 0;; hop++) {
    char const *f = *path;
    uintptr_t fn = strlen(f);
    if (!strcmp(f, k_self) || !memchr(f, '/', fn) || k_selfln(p, f)) return 0;
    char h[128];
    struct k_st st;
    k_fs_cwd_swap(p->cwd, &p->cwd_n);
    long r = k_fs_stat(f, fn, &st, true);
    long fd = r ? r : st.mode & 040000 ? -EACCES : k_fs_open(f, fn, 'r');
    long hn = fd < 0 ? fd : k_fd_read((int) fd, h, sizeof h - 1);
    if (fd >= 0) k_fd_close((int) fd);
    k_fs_cwd_swap(p->cwd, &p->cwd_n);
    if (hn < 0) return hn;
    if (hn >= 4 && !memcmp(h, magic, 4)) return 0;
    if (hn < 2 || h[0] != '#' || h[1] != '!' || hop == 4) return -ENOEXEC;
    h[hn] = 0;
    char *e = memchr(h, '\n', (size_t) hn), *i = h + 2;
    if (e) *e = 0;
    while (*i == ' ' || *i == '\t') i++;
    char *ie = i;
    while (*ie && *ie != ' ' && *ie != '\t') ie++;
    char *g = *ie ? ie + 1 : ie;
    *ie = 0;
    while (*g == ' ' || *g == '\t') g++;
    for (char *t = g + strlen(g); t > g && (t[-1] == ' ' || t[-1] == '\t' || t[-1] == '\r');) *--t = 0;
    if (!*i) return -ENOEXEC;
    uintptr_t in = strlen(i) + 1, gn = *g ? strlen(g) + 1 : 0, a0 = strlen(*w) + 1,
              n = in + gn + fn + 1 + *wn - a0;
    char *v = k_grab(n);
    if (!v) return -ENOMEM;
    memcpy(v, i, in), memcpy(v + in, g, gn), memcpy(v + in + gn, f, fn + 1);
    memcpy(v + in + gn + fn + 1, *w + a0, *wn - a0);
    if (hop) k_drop(*w);                             // after f, which may lie in it, is copied
    *w = v, *wn = n, *path = v; } }                  // the reader, argv's first word

static long k_proc_exec(struct k_proc *p, char const *path, char *const *av, char *const *ev) {
  uintptr_t an = 0, en = 0, o = 0;
  for (char *const *a = av; *a; a++) an += strlen(*a) + 1;
  for (char *const *e = ev; e && *e; e++) en += strlen(*e) + 1;
  if (!an) return -EINVAL;
  char *b = k_grab(an + en);
  if (!b) return -ENOMEM;
  for (char *const *a = av; *a; a++) o += strlen(strcpy(b + o, *a)) + 1;
  for (char *const *e = ev; e && *e; e++) o += strlen(strcpy(b + o, *e)) + 1;
  char *w = b;                                       // argv, a script's reader's once it has one
  uintptr_t wn = an;
  long r = k_proc_script(p, &path, &w, &wn);
  if (!r) r = k_proc_go(p, path, w, wn, b + an, en);
  if (w != b) k_drop(w);
  k_drop(b);
  if (r) return r;
  for (int i = 0; i < k_proc_fds; i++)
    if (k_pis(p->cx, i) && p->fd[i] >= 0) k_fd_close(p->fd[i]), p->fd[i] = -1;
  memset(p->cx, 0, sizeof p->cx);
  for (int s = 1; p->sg && s <= K_NSIG; s++)          // a handler caught is the default again
    if (p->sg->h[s] > 1) p->sg->h[s] = 0, p->sg->fl[s] = 0, p->sg->mk[s] = 0;
  return 0; }

// fork: the child the seat's copy of pid's machine (k_proc_clone), standing in the same call
static long k_proc_fork(long pid) {
  struct k_proc *q;
  long r = k_proc_kin(pid, &q);
  if (!r) r = k_proc_clone(k_proc_of(pid)->m, q->pid);
  return r ? k_proc_unkin(q, r) : k_pid_next++; }

// the console and a pty keep raw or cooked and their size, and a foreground group: p's
// session's, or with no p the kernel's own task group, pid 0 standing for the shell. a console
// without pixels is 0x0, as a serial line is
static long k_term_ioctl(struct k_proc *p, int kf, unsigned long q, void *arg) {
  int raw;
  uintptr_t rows, cols;
  if (!p && (q == 21519 || q == 21520)) {            // TIOCGPGRP, TIOCSPGRP
   if (!arg) return -EFAULT;
   int const pid = 0, v = *(int*) arg;
   long f = k_fd_fg(kf, q == 21519 ? -1 : v == pid || v <= 0 ? 0 : v);
   if (f < 0) return f;
   if (q == 21519) *(int*) arg = f ? (int) f : (int) pid;
   return 0; }
  if (q == 0x80045430 || q == 0x40045431) {          // TIOCGPTN, TIOCSPTLCK: a /dev/ptmx master's
   int n;
   if (k_pty_side(kf, &n) != 1 || n < 0) return -ENOTTY;
   if (!arg) return -EFAULT;
   return q == 0x80045430 ? (*(int*) arg = n, 0) : k_pty_lock(kf, *(int const*) arg != 0); }
  long r = k_fd_term(kf, -1, &raw, &rows, &cols);
  if (r) return r;
  if (p && (q == 21520 || (21506 <= q && q <= 21508)) && (r = k_proc_bg(p, kf, SIGTTOU))) return r;
  struct k_tjob *j = p ? k_proc_tty(p, kf) : NULL;
  switch (p ? q : 0) {
   case 21518: return k_proc_ctty(p, kf, (uintptr_t) arg == 1);   // TIOCSCTTY
   case 21538:                                       // TIOCNOTTY
    if (!j) return -ENOTTY;
    if (p->sid == p->pid) j->sid = 0, k_fd_pfg(kf, 0);
    return k_fd_close(p->ctty), p->ctty = -1, 0;
   case 21519: {                                     // TIOCGPGRP: a task group in front, a
    if (!j) return -ENOTTY;                          // group no process has, as linux answers
    long f = k_fd_pfg(kf, -1);                       // a background asker
    return *(int*) arg = f > 0 ? (int) f : 0x7fffffff, 0; }
   case 21520: {                                     // TIOCSPGRP: a group of the caller's session
    if (!j) return -ENOTTY;
    int g = *(int const*) arg;
    if (g <= 0) return -EINVAL;
    if (!k_pgrp_in(g, p->sid)) return -EPERM;
    return k_fd_pfg(kf, g), 0; }
   case 21545:                                       // TIOCGSID
    if (!j) return -ENOTTY;
    return *(int*) arg = j->sid, 0; }
  if (!arg) return -EFAULT;
  switch (q) {
   case 21505: {                                     // TCGETS
    struct termios *t = arg;
    *t = (struct termios) { .c_iflag = raw ? 0 : ICRNL, .c_oflag = OPOST, .c_cflag = 0277,
                            .c_lflag = raw ? 0 : ISIG | ICANON | ECHO | IEXTEN };
    t->c_cc[0] = 3, t->c_cc[2] = 127, t->c_cc[4] = 4, t->c_cc[VMIN] = 1;   // VINTR VERASE VEOF
    return 0; }
   case 21506: case 21507: case 21508:               // TCSETS, TCSETSW, TCSETSF
    return k_fd_term(kf, !(((struct termios*) arg)->c_lflag & ICANON), &raw, &rows, &cols);
   case TIOCGWINSZ:
    *(struct winsize*) arg = (struct winsize) { (unsigned short) rows, (unsigned short) cols, 0, 0 };
    return 0;
   case TIOCSWINSZ: {
    struct winsize const *w = arg;
    return k_fd_resize(kf, w->ws_row, w->ws_col); }
   default: return -EINVAL; } }

// a real timer's ms from a timeval, a part of one rounding up; and back
static uint64_t k_tv_ms(struct timeval const *t) {
  return (uint64_t) t->tv_sec * 1000 + (uint64_t) (t->tv_usec + 999) / 1000; }
static void k_ms_tv(struct timeval *t, uint64_t ms) { t->tv_sec = (long) (ms / 1000), t->tv_usec = (long) (ms % 1000) * 1000; }
static void k_itimer(struct k_proc *p, struct itimerval *o) {
  uint64_t now = k_boot_ms();
  k_ms_tv(&o->it_value, p->alrm ? p->alrm > now ? p->alrm - now : 1 : 0);
  k_ms_tv(&o->it_interval, p->ival); }

// /dev/fd/N, /proc/self/fd/N and /dev/stdin, stdout, stderr -> N, else -1
static long k_pfd_name(char const *s) {
  static char const *const pre[] = { "/dev/fd/", "/proc/self/fd/" },
                    *const std[] = { "/dev/stdin", "/dev/stdout", "/dev/stderr" };
  for (int k = 0; k < 3; k++) if (!strcmp(s, std[k])) return k;
  for (int k = 0; k < 2; k++) {
    size_t pn = strlen(pre[k]);
    if (strncmp(s, pre[k], pn) || !s[pn]) continue;
    long v = 0;
    for (char const *q = s + pn; *q; q++) {
      if (*q < '0' || *q > '9' || v >= k_proc_fds) return -1;
      v = v * 10 + (*q - '0'); }
    return v; }
  return -1; }

// access(2) as root asks it: a file found may be read and written, run if any x bit says so
static long k_access(struct k_st const *t, long m) {
  return m & ~7L ? -EINVAL : m & X_OK && !(t->mode & 0111) ? -EACCES : 0; }

// a limit as inle holds it: the fd table's size, the stack's, and no bound on the rest
static void k_rlim(long r, struct rlimit *l) {
  l->rlim_cur = l->rlim_max = r == RLIMIT_NOFILE ? k_proc_fds : r == RLIMIT_STACK ? k_ustack : RLIM_INFINITY; }

// a process's call, its pointers already in kernel memory. ppoll's third word is whether it may
// wait, not a timeout: the seat keeps the clock and asks with 0 past the deadline
// signals left pending by a mask now lifted: a default or an ignore is done at once, a handler's
// waits for k_proc_wsig
static void k_ksig_due(struct k_proc *p) {
  struct k_ksig *g = p->sg;
  for (int s = 1; g && p->live && s <= K_NSIG; s++)
    if (g->pend >> (s - 1) & 1 && !(g->blocked >> (s - 1) & 1) && g->h[s] <= 1)
      g->pend &= ~(1ull << (s - 1)), k_proc_send(p, s, g->from[s]); }

// rt_sigaction(s, a, o, size) and rt_sigprocmask(how, set, old, size) for a process with no
// machine: the 8-byte set alone
static long k_ksig_act(struct k_proc *p, long s, void const *a, void *o, long sz) {
  if (sz != 8 || s < 1 || s > K_NSIG || (a && (s == SIGKILL || s == SIGSTOP))) return -EINVAL;
  struct k_ksig *g = k_ksg(p);
  if (!g) return -ENOMEM;
  uint64_t was[4] = { g->h[s], g->fl[s], 0, g->mk[s] };
  if (a) {
    uint64_t v[4];
    memcpy(v, a, sizeof v);
    g->h[s] = v[0], g->fl[s] = v[1], g->mk[s] = v[3] & ~K_UNBLOCKABLE;
    if (g->h[s] == 1) g->pend &= ~(1ull << (s - 1)); }
  if (o) memcpy(o, was, sizeof was);
  return 0; }
static long k_ksig_mask(struct k_proc *p, long how, uint64_t const *s, uint64_t *o, long sz) {
  if (sz != 8 || (s && (how < 0 || how > 2))) return -EINVAL;
  struct k_ksig *g = k_ksg(p);
  if (!g) return -ENOMEM;
  uint64_t was = g->blocked;
  if (s) g->blocked = (how == 0 ? was | *s : how == 1 ? was & ~*s : *s) & ~K_UNBLOCKABLE;
  if (o) *o = was;
  k_ksig_due(p);
  return 0; }

// a handler due in pid as a call ends -> its signal, o[0] the handler, o[1] the mask to put back
// at its end, o[2] its flags; 0 none. the handler's own mask is laid now
long k_proc_wsig(long pid, uint64_t *o) {
  struct k_proc *p = k_proc_of(pid);
  struct k_ksig *g = p && p->live ? p->sg : NULL;
  uint64_t w = g ? g->pend & ~g->blocked : 0;
  for (int s = 1; w; s++, w >>= 1) {
    if (!(w & 1) || g->h[s] <= 1) continue;
    g->pend &= ~(1ull << (s - 1));
    o[0] = g->h[s], o[1] = g->blocked, o[2] = g->fl[s];
    g->blocked = (g->blocked | g->mk[s] | (g->fl[s] & K_SA_NODEFER ? 0 : 1ull << (s - 1))) & ~K_UNBLOCKABLE;
    if (g->fl[s] & K_SA_RESETHAND) g->h[s] = 0, g->fl[s] = 0;
    return s; }
  return 0; }

long k_proc_call(long pid, long n, long a, long b, long c, long d, long e, long f) {
  struct k_proc *p = k_proc_of(pid);
  if (!p || !p->live) return -ESRCH;
  long kf = k_pfd(p, a), r;
  switch (n) {
   case NR_exit: case NR_exit_group: k_proc_end(p, (int) (a & 255) << 8); return 0;
   case NR_getpid: return p->pid;
   case NR_rt_sigaction: return p->m ? -ENOSYS : k_ksig_act(p, a, (void const*) b, (void*) c, d);
   case NR_rt_sigprocmask: return p->m ? -ENOSYS : k_ksig_mask(p, a, (uint64_t const*) b, (uint64_t*) c, d);
#if defined(__wasm__)
   case 15:                                          // rt_sigreturn by x64's number, as a wasm
    if (p->m || !p->sg) return -ENOSYS;              // process's calls go: a the mask put back
    p->sg->blocked = (uint64_t) a & ~K_UNBLOCKABLE;
    return k_ksig_due(p), 0;
#endif
   case NR_getppid: return p->ppid;                  // the kernel's 0: init's, and an orphan's with no init
   case NR_horn_open: case NR_horn_write: case NR_horn_lag: case NR_horn_close:
   case NR_paper: case NR_scan: case NR_show: case NR_grab: case NR_text:
    return k_seat_call(p->pid, n, a, b, c, d);
   case NR_inle_spawn:
    return k_proc_spawn(pid, (char const*) a, b, (char const*) c, d, (int const*) e, f);
   case NR_execve: return k_proc_exec(p, (char const*) a, (char *const*) b, (char *const*) c);
#ifdef NR_clone
   case NR_clone: return a == 17 && !b && !c && !d && !e ? k_proc_fork(pid) : -ENOSYS;   // SIGCHLD alone
#endif
   case NR_wait4: {                                  // a child, any, or one of a group (0 the caller's);
    bool kids = false;                               // WNOHANG asks without waiting
    for (int i = 0; i < k_procs_n; i++) {
     struct k_proc *q = &k_procs[i];
     if (!q->pid || q == p || q->ppid != p->pid || (a > 0 && q->pid != a)) continue;
     if (a == 0 ? q->pgid != p->pgid : a < -1 && q->pgid != -a) continue;
     if (q->live) {                                 // WUNTRACED a stop, WCONTINUED a SIGCONT,
      int w = q->note == 1 && c & 2 ? q->stop << 8 | 0x7f : q->note == 2 && c & 8 ? 0xffff : 0;
      kids = true;                                  // each told once
      if (!w) continue;
      if (b) *(int*) b = w;
      return q->note = 0, q->pid; }
     if (b) *(int*) b = q->status;
     r = q->pid, q->pid = 0;
     return r; }
    return !kids ? -ECHILD : c & 1 ? 0 : K_RESTART; }
   case NR_kill: {                                   // a pid, a group (0 the caller's), or -1 all but it
    if (b < 0 || b > 64) return -EINVAL;
    int g = a > 0 ? 0 : !a ? p->pgid : a == -1 ? -1 : (int) -a, hit = 0;
    for (int i = 0; i < k_procs_n; i++) {           // the caller last, since its end ends the call
     struct k_proc *q = &k_procs[i];
     if (!q->pid || !q->live || (a > 0 ? q->pid != a : g > 0 ? q->pgid != g : q == p || q->pid == 1)) continue;
     hit++;
     if (q != p && b) k_proc_send(q, (int) b, p->pid); }
    if (b && (a > 0 ? a == p->pid : g > 0 && p->pgid == g)) k_proc_send(p, (int) b, p->pid);
    return hit ? 0 : -ESRCH; }
#ifdef NR_reboot
   case NR_reboot:                                   // linux's magic, then a restart; no power-off here
    if (a != (long) 0xfee1dead || (b != 672274793 && b != 85072278 && b != 369367448 && b != 537993216))
     return -EINVAL;
    if ((unsigned long) c == 0x01234567u || (unsigned long) c == 0xa1b2c3d4u) return k_reset(), 0;
    return (unsigned long) c == 0x89abcdefu || !c ? 0 : -ENOSYS;   // ctrl-alt-del on or off: kept
#endif
   case NR_mmap: case NR_munmap: case NR_mprotect: return -ENOSYS;   // its memory is its own
   case NR_read: {
    if (kf < 0) return -EBADF;
    if ((r = k_proc_bg(p, kf, SIGTTIN))) return r;
    uint64_t const *sm = k_fd_sigmask((int) kf);
    if (sm) return k_proc_sigread(p, *sm, (struct signalfd_siginfo*) b, c, k_pis(p->nb, a));
    if (k_fd_blocks((int) kf)) return k_pis(p->nb, a) ? -EAGAIN : K_RESTART;
    return k_fd_read((int) kf, (void*) b, c); }
   case NR_signalfd4: {                              // a new one at -1, else a's set changed
    if (c != 8 || d & ~(O_CLOEXEC | O_NONBLOCK)) return -EINVAL;
    uint64_t m = *(uint64_t const*) b & ~(1ull << (SIGKILL - 1) | 1ull << (SIGSTOP - 1));
    uint64_t *sm = kf < 0 ? NULL : k_fd_sigmask((int) kf);
    if (a != -1) return sm ? (*sm = m, a) : kf < 0 ? -EBADF : -EINVAL;
    if ((r = k_pfd_put(p, k_fd_sigfd(m), 0, d & O_CLOEXEC)) >= 0) k_pbit(p->nb, r, d & O_NONBLOCK);
    return r; }
   case NR_write:
    if (kf < 0) return -EBADF;
    r = k_fd_write((int) kf, (void const*) b, c);
    return !r && c > 0 ? (k_pis(p->nb, a) ? -EAGAIN : K_RESTART) : r;
   case NR_close:
    if (kf < 0) return -EBADF;
    p->fd[a] = -1, k_pcx(p, a, 0), k_pbit(p->nb, a, 0);
    return k_fd_close((int) kf);
   case NR_lseek: case NR_ftruncate: case NR_fstat: case NR_getdents64:
    return kf < 0 ? -EBADF : __love_inle(n, kf, b, c, d, e, f);
   case NR_fchdir:                                   // under the process's own cwd, as a path's call
    if (kf < 0) return -EBADF;
    k_fs_cwd_swap(p->cwd, &p->cwd_n);
    r = __love_inle(n, kf, b, c, d, e, f);
    k_fs_cwd_swap(p->cwd, &p->cwd_n);
    return r;
   case NR_fcntl:
    if (kf < 0) return -EBADF;
    if (b == F_DUPFD || b == F_DUPFD_CLOEXEC) return k_pfd_put(p, k_fd_dup((int) kf, 3), c, b != F_DUPFD);
    if (b == F_GETFD) return k_pis(p->cx, a);
    if (b == F_SETFL) return k_pbit(p->nb, a, c & O_NONBLOCK), 0;
    if (b == F_GETFL) {
     r = __love_inle(n, kf, b, c, d, e, f);
     return r < 0 ? r : (r & ~O_NONBLOCK) | (k_pis(p->nb, a) ? O_NONBLOCK : 0); }
    if (b == F_SETFD) return k_pcx(p, a, c & FD_CLOEXEC), 0;
    return __love_inle(n, kf, b, c, d, e, f);
   case NR_dup3:
    if (kf < 0 || b < 0 || b >= k_proc_fds) return -EBADF;
    if (a == b || c & ~O_CLOEXEC) return -EINVAL;
    if ((r = k_fd_dup((int) kf, 3)) < 0) return r;
    if (p->fd[b] >= 0) k_fd_close(p->fd[b]);
    return p->fd[b] = (int) r, k_pcx(p, b, c), k_pbit(p->nb, b, k_pis(p->nb, a)), b;
   case NR_pipe2: {
    if (!a) return -EFAULT;
    if (b & ~(O_CLOEXEC | O_NONBLOCK)) return -EINVAL;
    int k[2];
    if ((r = k_fd_pipe(k))) return r;
    long r0 = k_pfd_put(p, k[0], 0, b & O_CLOEXEC), r1 = r0 < 0 ? (k_fd_close(k[1]), r0) : k_pfd_put(p, k[1], 0, b & O_CLOEXEC);
    if (r1 < 0) { if (r0 >= 0) p->fd[r0] = -1, k_fd_close(k[0]); return r1; }
    k_pbit(p->nb, r0, b & O_NONBLOCK), k_pbit(p->nb, r1, b & O_NONBLOCK);
    ((int*) a)[0] = (int) r0, ((int*) a)[1] = (int) r1;
    return 0; }
   case NR_ioctl: return kf < 0 ? -EBADF : k_term_ioctl(p, (int) kf, (unsigned long) b, (void*) c);
   // who it is: inle has no users, so every process holds root's ids and no other group
   case NR_getuid: case NR_geteuid: case NR_getgid: case NR_getegid: case NR_getgroups: return 0;
   case NR_getresuid: case NR_getresgid: return *(unsigned*) a = *(unsigned*) b = *(unsigned*) c = 0, 0;
   case NR_setuid: case NR_setgid: return a ? -EPERM : 0;
   case NR_umask: r = p->mask; p->mask = (int) (a & 0777); return r;
   case NR_mkdirat: c &= ~(long) p->mask; goto path;
   case NR_linkat: return -EPERM;                    // the ramfs has no hard link
   case NR_mknodat:                                  // a fifo, under its cwd and umask; no device
    if ((c & S_IFMT) != S_IFIFO) return -EPERM;
    if ((r = at_ok(a, (char const*) b))) return r;
    k_fs_cwd_swap(p->cwd, &p->cwd_n);
    r = k_fs_mkfifo((char const*) b, strlen((char const*) b), (uintptr_t) (c & 07777 & ~p->mask));
    k_fs_cwd_swap(p->cwd, &p->cwd_n);
    return r;
   case NR_fchownat: {                               // an owner is not kept: there is only root
    struct k_st st;
    k_fs_cwd_swap(p->cwd, &p->cwd_n);
    r = k_fs_stat((char const*) b, strlen((char const*) b), &st, !(e & AT_SYMLINK_NOFOLLOW));
    k_fs_cwd_swap(p->cwd, &p->cwd_n);
    return r; }
   // its limits are the machine's, and asking for less is taken, not kept
   case NR_getrlimit: return k_rlim(a, (struct rlimit*) b), 0;
   case NR_setrlimit: return 0;
   case NR_prlimit64:
    if (a && a != p->pid) return -ESRCH;
    if (d) k_rlim(b, (struct rlimit*) d);
    return 0;
   // ITIMER_REAL alone, its SIGALRM sent by the pump on its rounds
   case NR_getitimer: return a ? -EINVAL : (k_itimer(p, (struct itimerval*) b), 0);
   case NR_setitimer: {
    struct itimerval const *v = (struct itimerval const*) b;
    if (a) return -EINVAL;
    if (v->it_value.tv_usec < 0 || v->it_value.tv_usec >= 1000000 || v->it_interval.tv_usec < 0
        || v->it_interval.tv_usec >= 1000000 || v->it_value.tv_sec < 0 || v->it_interval.tv_sec < 0) return -EINVAL;
    if (c) k_itimer(p, (struct itimerval*) c);
    uint64_t ms = k_tv_ms(&v->it_value);
    p->alrm = ms ? k_boot_ms() + ms : 0, p->ival = ms ? k_tv_ms(&v->it_interval) : 0;
    if (ms) k_bell();                                // the pump learns of it at once
    return 0; }
   case NR_times:                                    // no time is counted against it: the clock alone
    if (a) memset((void*) a, 0, sizeof(struct tms));
    return (long) (k_boot_ms() / 10);
   case NR_getrusage: return memset((void*) b, 0, sizeof(struct rusage)), 0;
   case NR_getpeername: return kf < 0 ? -EBADF : -ENOTSOCK;   // no fd is a socket
   case NR_setpgid: return k_proc_setpgid(p, a, b);
   case NR_getpgid: case NR_getsid: {
    struct k_proc *q = !a ? p : k_proc_of(a);
    if (!q || !q->live) return -ESRCH;
    return n == NR_getpgid ? q->pgid : q->sid; }
   case NR_setsid: return k_proc_setsid(p);
   case NR_readlinkat:                               // love's own link names love, where it can exec
    if (!k_proc_forks() || strcmp((char const*) b, k_self)) goto path;
    r = (long) (sizeof k_self - 1 < (uintptr_t) d ? sizeof k_self - 1 : (uintptr_t) d);
    return memcpy((void*) c, k_self, (size_t) r), r;
   case NR_ppoll: {
    struct pollfd *q = (struct pollfd*) a;
    long k = 0;
    for (long i = 0; i < b; i++) {
     long qf = k_pfd(p, q[i].fd);
     short ev = q[i].events, rv = 0;
     if (q[i].fd < 0) { q[i].revents = 0; continue; }
     uint64_t const *sm = qf < 0 ? NULL : k_fd_sigmask((int) qf);
     if (qf < 0) rv = POLLNVAL;
     else if (sm) rv = ev & POLLIN && k_psigpend(p) & *sm ? POLLIN : 0;
     else {
      if ((ev & POLLIN) && k_row_ready((int) qf, POLLIN)) rv |= POLLIN;   // love's wait_in is poll's own 1
      if (ev & POLLOUT) rv |= POLLOUT; }
     q[i].revents = rv;
     k += !!rv; }
    return !k && c ? K_RESTART : k; }
   default: path:                                    // a path's call, under its own cwd
    if (n == NR_openat && !strcmp((char const*) b, "/dev/tty")) {   // its own controlling terminal
     if (!k_proc_tty(p, p->ctty)) return -ENXIO;
     if ((r = k_pfd_put(p, k_fd_dup(p->ctty, 3), 0, c & O_CLOEXEC)) >= 0) k_pbit(p->nb, r, c & O_NONBLOCK);
     return r; }
    if (n == NR_openat && k_pfd_name((char const*) b) >= 0) {   // one of its own fds, opened again
     long g = k_pfd(p, k_pfd_name((char const*) b));
     if (g < 0) return -ENOENT;
     if ((r = k_pfd_put(p, k_fd_dup((int) g, 3), 0, c & O_CLOEXEC)) >= 0) k_pbit(p->nb, r, c & O_NONBLOCK);
     return r; }
    long pf = n == NR_newfstatat || n == NR_faccessat || n == NR_readlinkat ? k_pfd_name((char const*) b) : -1;
    if (pf >= 0) {                                 // one of its fds by name: a link to what it holds
     long g = k_pfd(p, pf);
     struct k_st t = { 64, 0, 0120700 };
     if (g < 0) return -ENOENT;
     if (n == NR_readlinkat) return k_fd_name((int) g, (char*) c, (uintptr_t) d);
     if ((n == NR_faccessat || !(d & AT_SYMLINK_NOFOLLOW)) && (r = k_fd_stat((int) g, &t))) return r;
     return n == NR_faccessat ? k_access(&t, c) : (stat_fab((struct stat*) c, &t), 0); }
    if (n == NR_openat && p->pend >= 0) {          // this open, asked again: has its peer come?
     if (!k_fd_fifo_met(p->pend, p->pgen)) return K_RESTART;
     r = p->pend, p->pend = -1; }
    else {
     k_fs_cwd_swap(p->cwd, &p->cwd_n);
     r = __love_inle(n, a, b, c, d, e, f);
     k_fs_cwd_swap(p->cwd, &p->cwd_n);
     uint32_t g;
     int side = n == NR_openat && r >= 0 ? k_fd_fifo((int) r, &g) : 0;
     // one end of a fifo waits for the other, as posix's open does; a nonblocking reader
     // goes at once, a nonblocking writer with no reader is refused
     if ((side == 1 || side == 2) && !k_fd_fifo_met((int) r, g)) {
      if (side == 2 && c & O_NONBLOCK) return k_fd_close((int) r), -ENXIO;
      if (!(c & O_NONBLOCK)) return p->pend = (int) r, p->pgen = g, K_RESTART; } }
    // a session leader with no terminal takes a pty's slave it opens, as linux's open does
    if (n == NR_openat && r >= 0 && !(c & O_NOCTTY) && k_pty_side((int) r, NULL) == 2 && p->sid == p->pid && p->ctty < 0)
     (void) k_proc_ctty(p, r, false);
    if (n == NR_openat && r >= 0 && (r = k_pfd_put(p, r, 0, c & O_CLOEXEC)) >= 0)
     k_pbit(p->nb, r, c & O_NONBLOCK);
    return r; } }

// a signal broke off pid's call: a fifo end its open was waiting to hand it goes
void k_proc_fifo_drop(long pid) {
  struct k_proc *p = k_proc_of(pid);
  if (p && p->pend >= 0) k_fd_close(p->pend), p->pend = -1; }
