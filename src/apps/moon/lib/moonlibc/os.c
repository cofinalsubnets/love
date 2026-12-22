/* os.c -- one binary on linux, freebsd, netbsd and dragonfly: the call door, its numbers and
 * errnos. wasm takes identity stubs */
#include "impl.h"
#include <sys/utsname.h>

/* the kernel under us: 0 unprobed, 1 linux, 2 freebsd, 3 netbsd, 5 dragonfly, -1 inle's own, -2 a
   process on inle, which speaks linux's calls; 4 reserved */
long __love_osv;

/* crt0's guess or the probe; a linux that names itself Inle is inle under a process */
long __love_osfind(long guess) {
  long v = guess ? guess : __love_osdetect();
#ifndef LvOsNone
  struct utsname u;
  if (v == 1 && !__love_sys(NR_uname, (long) &u, 0, 0, 0, 0, 0) && !memcmp(u.sysname, "Inle", 5)) v = -2;
#endif
  return v; }

long __love_call(long n, long a, long b, long c, long d, long e, long f) {
#ifdef LvOsNone
  return -ENOSYS;                                     /* no kernel to ask */
#endif
  long v = __love_osv;
  if (!v) v = __love_osv = __love_osfind(0);
  if (v == -1) return __love_inle(n, a, b, c, d, e, f);   /* inle translates nothing, before the BSD read */
#ifdef __i386__
  if (v >= 2 && __love_tbsdn(n)) {
    long r = __love_tbsd(n, a, b, c, d, e, f);
    return __love_parked(r) ? -__love_errfb(-r - 4096) : r; }
#endif
  if (v >= 2) {
#ifdef LvDfly
    if (v == 5) {                                     /* AT_FDCWD and the AT_ bits, in a copy: no arg's address is taken */
      long w[5] = {a, b, c, d, e};
      if (__love_bsdat(n, w)) a = w[0], b = w[1], c = w[2], d = w[3], e = w[4]; }
#endif
    n = __love_nrfb(n);
    if (n < 0) return -ENOSYS;                        /* canonically */
  }
#ifdef __ARM_EABI__
  if (v == 1 && __love_t32k && __love_t64(n)) return __love_t32(n, a, b, c, d, e, f);
#endif
  long r = __love_sys(n, a, b, c, d, e, f);
#ifdef __ARM_EABI__
  if (r == -ENOSYS && v == 1 && __love_t64(n)) __love_t32k = 1, r = __love_t32(n, a, b, c, d, e, f);
#endif
#ifdef LvOsTranslate                                     /* a parked BSD answer */
  if (__love_parked(r)) r = -__love_errfb(-r - 4096);
#endif
  if (r == -14 && __love_efault()) {                     /* EFAULT, and the address woke: again */
    r = __love_sys(n, a, b, c, d, e, f);
#ifdef LvOsTranslate
    if (__love_parked(r)) r = -__love_errfb(-r - 4096);
#endif
  }
  return r; }
long __love_fb(long n, long a, long b, long c, long d, long e, long f) {
#ifdef LvOsNone
  return -ENOSYS;
#endif
  long r = __love_sys(n, a, b, c, d, e, f);
#ifdef LvOsTranslate
  return __love_parked(r) ? -__love_errfb(-r - 4096) : r; }
#else
  return r; }
#endif

/* inle's door, for a link without the kernel: ENOSYS. natively through __love_inle__slot, a
   word of data the kernel image points at its own body (transpose.l), never written at run time */
#if defined(__mooncc__) && !defined(__wasm__)
long __love_inle__host(long n, long a, long b, long c, long d, long e, long f);
long (*volatile __love_inle__slot)(long, long, long, long, long, long, long) = __love_inle__host;
__attribute__((weak, noinline))
long __love_inle(long n, long a, long b, long c, long d, long e, long f) {
  return __love_inle__slot(n, a, b, c, d, e, f); }
long __love_inle__host(long n, long a, long b, long c, long d, long e, long f) {
#else
__attribute__((weak))
long __love_inle(long n, long a, long b, long c, long d, long e, long f) {
#endif
  return -ENOSYS; }

/* a refused address the program can make good: 1 retries the call */
__attribute__((weak))
int __love_efault(void) { return 0; }

#ifdef __ARM_EABI__
/* arm's *_time64 calls need linux 5.1: before it the 32-bit twin answers, records
 * narrowed and widened. a time past 2038 is EOVERFLOW */
int __love_t32k;

struct __ts32 { long s, ns; };
static int nar(long p, struct __ts32 *o, int n) {
  struct timespec const *t = (struct timespec const *) p;
  for (int i = 0; i < n; i++) {
    if (t[i].tv_sec != (long) t[i].tv_sec) return -75;
    o[i].s = (long) t[i].tv_sec, o[i].ns = t[i].tv_nsec; }
  return 0; }
static void wid(struct __ts32 const *o, long p) {
  struct timespec *t = (struct timespec *) p;
  t->tv_sec = o->s, t->tv_nsec = o->ns; }

long __love_t32(long n, long a, long b, long c, long d, long e, long f) {
  struct __ts32 o[2];
  long r;
  if (n == NR_clock_gettime) {
    r = __love_sys(NR_clock_gettime_32, a, (long) o, 0, 0, 0, 0);
    if (!r) wid(o, b);
    return r; }
  if (n == NR_clock_nanosleep) {
    if ((r = nar(c, o, 1))) return r;
    r = __love_sys(NR_clock_nanosleep_32, a, b, (long) o, d ? (long) (o + 1) : 0, 0, 0);
    if (r == -4 && d) wid(o + 1, d);                     /* EINTR: the time left */
    return r; }
  if (n == NR_ppoll || n == NR_pselect6) {
    long t = n == NR_ppoll ? c : e;
    if (t && (r = nar(t, o, 1))) return r;
    r = n == NR_ppoll ? __love_sys(NR_ppoll_32, a, b, t ? (long) o : 0, d, e, 0)
                      : __love_sys(NR_pselect6_32, a, b, c, d, t ? (long) o : 0, f);
    if (t && r >= 0) wid(o, t);
    return r; }
  if (n == NR_utimensat) {
    if (c && (r = nar(c, o, 2))) return r;
    return __love_sys(NR_utimensat_32, a, b, c ? (long) o : 0, d, 0, 0); }
  if (n == NR_futex) {
    if (d && ((b & 127) == 0 || (b & 127) == 9)) {     /* FUTEX_WAIT, _WAIT_BITSET: d is a time */
      if ((r = nar(d, o, 1))) return r;
      d = (long) o; }
    return __love_sys(NR_futex_32, a, b, c, d, e, f); }
  return -ENOSYS; }

/* an android app's seccomp filter traps a call it does not list, new ones among them:
 * as on a kernel without it, the caller reads ENOSYS. 8 is r0 in arm's ucontext */
static void refused(int sig, void *si, long *uc) { uc[8] = -ENOSYS; }
void __love_refusals(void) {
  struct __ksigaction ka = { (void *) refused, 4 };      /* SA_SIGINFO */
  __love_sys(NR_rt_sigaction, 31, (long) &ka, 0, 8, 0, 0); }
#endif

#ifdef __i386__
/* a timespec in a BSD's own shape: freebsd's 32-bit time_t cannot say past 2038, EOVERFLOW */
union __bts { __fbts f; __nbts n; };
static long bnar(long p, union __bts *o, int k) {
  struct timespec const *t = (struct timespec const *) p;
  for (int i = 0; i < k; i++) {
    if (__love_osv == 3) o[i].n.tv_sec = t[i].tv_sec, o[i].n.tv_nsec = (long) t[i].tv_nsec;
    else if (t[i].tv_sec != (int) t[i].tv_sec) return -75;
    else o[i].f.tv_sec = (int) t[i].tv_sec, o[i].f.tv_nsec = (long) t[i].tv_nsec; }
  return 0; }
static void bwid(union __bts const *o, long p) {
  *(struct timespec *) p = __love_osv == 3 ? __love_nbts(o->n) : __love_fbts(o->f); }

long __love_tbsd(long n, long a, long b, long c, long d, long e, long f) {
  union __bts o[2];
  long nr = __love_nrfb(n), r;
  if (nr < 0) return -ENOSYS;
  if (n == NR_clock_gettime) {
    r = __love_sys(nr, a, (long) o, 0, 0, 0, 0);
    if (!r) bwid(o, b);
    return r; }
  if (n == NR_nanosleep) {
    if ((r = bnar(a, o, 1))) return r;
    r = __love_sys(nr, (long) o, b ? (long) (o + 1) : 0, 0, 0, 0, 0);
    if (b && __love_parked(r)) bwid(o + 1, b);           /* EINTR: the time left */
    return r; }
  if (n == NR_ppoll || n == NR_pselect6) {
    long t = n == NR_ppoll ? c : e;
    if (t && (r = bnar(t, o, 1))) return r;
    return n == NR_ppoll ? __love_sys(nr, a, b, t ? (long) o : 0, d, e, f)
                         : __love_sys(nr, a, b, c, d, t ? (long) o : 0, f); }
  if (c && (r = bnar(c, o, 2))) return r;                /* utimensat: two */
  return __love_sys(nr, a, b, c ? (long) o : 0, d, e, f); }
#endif

long __love_osdetect(void) {
#ifdef LvOsNone
  return 1;                       /* no kernel; the door answers ENOSYS before it asks */
#elif !defined(LvOsTranslate)
  /* no tables on this arch: the kernel is whichever -os named, a unix with no other name linux */
# if defined(__FreeBSD__)
#  error "moonlibc: -os freebsd wants the translation tables, and this arch has no machine tail for them"
# elif defined(__NetBSD__)
#  error "moonlibc: -os netbsd wants the translation tables, and this arch has no machine tail for them"
# elif defined(__DragonFly__)
#  error "moonlibc: -os named a kernel os.c cannot speak for on this arch"
# else
  return 1;
# endif
#else
  /* 20 is getpid on the BSDs and a refusal on linux; kern.ostype parts the BSDs
   * (__sysctl 202, {CTL_KERN, KERN_OSTYPE}). a64 and rv64 ask through impl.h's leaves,
   * where asking freebsd blind is SIGILL: crt0's entry parts it out first */
# if defined(__ARM_EABI__)
  /* crt0 parted netbsd out by the entry; close(-1) is -EBADF on linux, +EBADF on freebsd */
  return __love_sys(6, -1, 0, 0, 0, 0, 0) > 0 ? 2 : 1;
# elif defined(__i386__)
  /* crt0 asks only when ebx said a BSD: both take stack args, so the door is set first */
  __love_osv = 2;
  { int mib[2] = {1, 1};
    char b[16] = {0};
    unsigned long len = sizeof b;
    __love_sys(202, (long) mib, 2, (long) b, (long) &len, 0, 0);
    return b[0] == 'N' ? 3 : 2; }
# elif defined(__aarch64__) || defined(__riscv)
  long r = __love_nbp20(-1);
  if (r <= 0) return 1;
  { int mib[2] = {1, 1};
    char b[16] = {0};
    unsigned long len = sizeof b;
    __love_nbp202((long) mib, 2, (long) b, (long) &len, 0, 0);
    return b[0] == 'N' ? 3 : 2; }
# else
  long r = __love_sys(20, -1, 0, 0, 0, 0, 0);
  if (r <= 0) return 1;
  { int mib[2] = {1, 1};
    char b[16] = {0};
    unsigned long len = sizeof b;
    __love_sys(202, (long) mib, 2, (long) b, (long) &len, 0, 0);
    return b[0] == 'N' ? 3 : b[0] == 'D' ? 5 : 2; }
# endif
#endif
}

#ifndef LvOsTranslate
long __love_nrfb(long n) { return n; }      /* no second kernel on this arch */
long __love_errfb(long e) { return e; }
#else
/* canonical -> {freebsd, netbsd, dragonfly}; -1 refuses (ENOSYS), an absent call is
 * linux's own. netbsd's and dragonfly's padded classics keep their numbers while the members
 * slide the args */
static short const os_nr[][4] = {
  {NR_read,          NR_fb_read,          3,    3},
  {NR_write,         NR_fb_write,         4,    4},
  {NR_close,         NR_fb_close,         6,    6},
  {NR_fstat,         NR_fb_fstat,       440,  476},   /* the member fills the OS twin */
  {NR_lseek,         NR_fb_lseek,       199,  199},   /* nb: (fd PAD off whence) */
  {NR_mmap,          NR_fb_mmap,        197,  197},   /* nb: 7 args, pos on the stack */
  {NR_mprotect,      NR_fb_mprotect,     74,   74},
  {NR_munmap,        NR_fb_munmap,       73,   73},
  {NR_rt_sigaction,  NR_fb_rt_sigaction, -1,  342},   /* the member builds the OS shape */
  {NR_rt_sigprocmask, NR_fb_rt_sigprocmask, 293,  340},/* 16-byte set, how+1 */
  {NR_ioctl,         NR_fb_ioctl,        54,   54},   /* the member translates requests */
  {NR_pread64,       NR_fb_pread64,     173,  173},   /* nb: (fd buf n PAD off) */
  {NR_pwrite64,      NR_fb_pwrite64,    174,  174},
  {NR_mincore,       NR_fb_mincore,      78,   78},
  {NR_madvise,       NR_fb_madvise,      75,   75},
  {NR_msync,         NR_fb_msync,       277,   65},   /* nb: __msync13; the member maps the flags */
  {NR_copy_file_range, NR_fb_copy_file_range, -1,   -1},   /* netbsd has none */
  {NR_nanosleep,     NR_fb_nanosleep,   430,  240},
  {NR_getpid,        NR_fb_getpid,       20,   20},
  {NR_getppid,       NR_fb_getppid,      39,   39},
  {NR_socket,        NR_fb_socket,      394,   97},
  {NR_socketpair,    NR_fb_socketpair,  135,  135},
  {NR_connect,       NR_fb_connect,      98,   98},
  {NR_accept,        NR_fb_accept,       30,   30},
  {NR_sendto,        NR_fb_sendto,      133,  133},
  {NR_recvfrom,      NR_fb_recvfrom,     29,   29},
  {NR_sendmsg,       NR_fb_sendmsg,      28,   28},
  {NR_recvmsg,       NR_fb_recvmsg,      27,   27},
  {NR_shutdown,      NR_fb_shutdown,    134,  134},
  {NR_bind,          NR_fb_bind,        104,  104},
  {NR_listen,        NR_fb_listen,      106,  106},
  {NR_getsockname,   NR_fb_getsockname,  32,   32},
  {NR_getpeername,   NR_fb_getpeername,  31,   31},
  {NR_setsockopt,    NR_fb_setsockopt,  105,  105},
  {NR_getsockopt,    NR_fb_getsockopt,  118,  118},
  {NR_execve,        NR_fb_execve,       59,   59},
  {NR_execveat,      NR_fb_fexecve,     465,  552},   /* the member builds fexecve(fd av ev) */
  {NR_exit,          NR_fb_exit,          1,    1},   /* exit and exit_group are one act here */
  {NR_wait4,         NR_fb_wait4,       449,    7},
  /* getrusage: netbsd goes to its __getrusage50 in sys/getrusage.c. statfs: no row, the shapes disagree */
  {NR_getrusage,     NR_fb_getrusage,    -1,  117},
  {NR_getrlimit,     NR_fb_getrlimit,   194,  194},
  {NR_setrlimit,     NR_fb_setrlimit,   195,  195},
  {NR_setpriority,   NR_fb_setpriority,  96,   96},
  {NR_kill,          NR_fb_kill,         37,   37},
  {NR_setitimer,     NR_fb_setitimer,   425,   83},   /* nb: __setitimer50 */
  {NR_getitimer,     NR_fb_getitimer,   426,   86},
  {NR_fcntl,         NR_fb_fcntl,        92,   92},
  {NR_fsync,         NR_fb_fsync,        95,   95},
  {NR_fdatasync,     NR_fb_fdatasync,   241,  554},
  {NR_ftruncate,     NR_fb_ftruncate,   201,  201},   /* nb: (fd PAD len) */
  {NR_getcwd,        NR_fb_getcwd,      296,  326},   /* __getcwd answers 0 */
  {NR_chdir,         NR_fb_chdir,        12,   12},
  {NR_fchdir,        NR_fb_fchdir,       13,   13},
  {NR_fchmod,        NR_fb_fchmod,      124,  124},
  {NR_fchown,        NR_fb_fchown,      123,  123},
  {NR_umask,         NR_fb_umask,        60,   60},
  {NR_getuid,        NR_fb_getuid,       24,   24},
  {NR_getgid,        NR_fb_getgid,       47,   47},
  {NR_setuid,        NR_fb_setuid,       23,   23},
  {NR_setgid,        NR_fb_setgid,      181,  181},
  {NR_geteuid,       NR_fb_geteuid,      25,   25},
  {NR_getegid,       NR_fb_getegid,      43,   43},
  {NR_setpgid,       NR_fb_setpgid,      82,   82},
  {NR_setsid,        NR_fb_setsid,      147,  147},
  {NR_setgroups,     NR_fb_setgroups,    80,   80},
  {NR_setresuid,     NR_fb_setresuid,    -1,  311},   /* netbsd has none */
  {NR_setresgid,     NR_fb_setresgid,    -1,  312},
  {NR_getgroups,     NR_fb_getgroups,    79,   79},
  {NR_getresuid,     NR_fb_getresuid,    -1,  360},   /* netbsd's member answers from getuid */
  {NR_getresgid,     NR_fb_getresgid,    -1,  361},
  {NR_getpgid,       NR_fb_getpgid,     207,  207},
  {NR_sigaltstack,   NR_fb_sigaltstack, 281,   53},   /* the member builds the OS shape */
  {NR_chroot,        NR_fb_chroot,       61,   61},
  {NR_getdents64,    NR_fb_getdirentries, 390,  480}, /* the member repacks the record; dragonfly's getdents */
  {NR_clock_gettime, NR_fb_clock_gettime, 427,  232}, /* the member translates the id */
  {NR_exit_group,    NR_fb_exit,          1,    1},
  {NR_openat,        NR_fb_openat,      468,  504},
  {NR_mkdirat,       NR_fb_mkdirat,     461,  524},
  {NR_mknodat,       NR_fb_mknodat,     460,  526},
  {NR_fchownat,      NR_fb_fchownat,    464,  507},
  {NR_newfstatat,    NR_fb_newfstatat,  466,  505},   /* the member fills the OS twin */
  {NR_unlinkat,      NR_fb_unlinkat,    471,  508},
  {NR_renameat,      NR_fb_renameat,    458,  523},
#ifdef __riscv
  {NR_renameat2,     NR_fb_renameat,    458,  523},   /* riscv's rename: flags 0, one argument the BSDs ignore */
#endif
  {NR_linkat,        NR_fb_linkat,      457,  531},
  {NR_symlinkat,     NR_fb_symlinkat,   470,  528},
  {NR_readlinkat,    NR_fb_readlinkat,  469,  527},
  {NR_fchmodat,      NR_fb_fchmodat,    463,  506},
  {NR_faccessat,     NR_fb_faccessat,   462,  509},
  {NR_pselect6,      NR_fb_pselect6,    436,  499},   /* the member hands a bare sigset* 6th */
  {NR_ppoll,         NR_fb_ppoll,       437,  543},   /* __pollts50: same first four args */
  {NR_utimensat,     NR_fb_utimensat,   467,  539},
  {NR_pipe2,         NR_fb_pipe2,       453,  538},
  {NR_futex,         -1,                166,   -1},   /* netbsd's __futex speaks linux's; freebsd's is _umtx_op's, the member's */
  {NR_sched_yield,   331,               350,  331},
  {NR_flock,         131,               131,  131},
  {NR_getsid,        310,               286,  310},
  {NR_getpgid,       207,               207,  207},
};

/* a plain scan: the keys ascend on x64 but not on the asm-generic arches */
long __love_nrfb(long n) {
  int col = __love_osv == 5 ? 3 : __love_osv == 3 ? 2 : 1;
  for (unsigned i = 0; i < sizeof os_nr / sizeof *os_nr; i++)
    if (os_nr[i][0] == n) return os_nr[i][col];
  return -1; }

#ifdef LvDfly
/* freebsd's AT_ bits as dragonfly's: EACCESS 4, NOFOLLOW 1, FOLLOW 8, REMOVEDIR 2 */
static long dfat(long f) {
  return (f & 0x100 ? 4 : 0) | (f & 0x200 ? 1 : 0) | (f & 0x400 ? 8 : 0) | (f & 0x800 ? 2 : 0); }

/* an *at call's args, made dragonfly's: AT_FDCWD is 0xfffafdcd, and the AT_ bits
 * (freebsd's 0x100..0x800) are dfat's. w holds a..e */
int __love_bsdat(long n, long *w) {
  int fd = 0, fd2 = -1, fl = -1;
  if (n == NR_openat || n == NR_mkdirat || n == NR_readlinkat || n == NR_mknodat) ;
  else if (n == NR_fchownat) fl = 4;
  else if (n == NR_newfstatat || n == NR_fchmodat || n == NR_faccessat || n == NR_utimensat) fl = 3;
  else if (n == NR_unlinkat) fl = 2;
  else if (n == NR_renameat) fd2 = 2;
  else if (n == NR_linkat) fd2 = 2, fl = 4;
  else if (n == NR_symlinkat) fd = 1;
  else return 0;
  long cwd = (long) (int) 0xfffafdcd;
  if (w[fd] == -100) w[fd] = cwd;
  if (fd2 >= 0 && w[fd2] == -100) w[fd2] = cwd;
  if (fl >= 0) w[fl] = dfat(w[fl]);
  return 1; }
#endif

/* freebsd errno -> canonical. one with no canonical twin maps to 41, a blank in linux's numbering */
static unsigned char const os_err[] = {
  0,   1,   2,   3,   4,   5,   6,   7,   8,   9,     /* 0..9 as linux */
  10,  35,  12,  13,  14,  15,  16,  17,  18,  19,    /* 11 EDEADLK */
  20,  21,  22,  23,  24,  25,  26,  27,  28,  29,
  30,  31,  32,  33,  34,  11,  115, 114, 88,  89,    /* 35 EAGAIN, 36 EINPROGRESS,
                                                       * 37 EALREADY, 38 ENOTSOCK,
                                                       * 39 EDESTADDRREQ */
  90,  91,  92,  93,  94,  95,  96,  97,  98,  99,    /* the socket band, shifted */
  100, 101, 102, 103, 104, 105, 106, 107, 108, 109,
  110, 111, 40,  36,  112, 113, 39,  67,  87,  122,   /* 62 ELOOP, 63 ENAMETOOLONG,
                                                       * 66 ENOTEMPTY, 68 EUSERS,
                                                       * 69 EDQUOT */
  116, 66,  41,  41,  41,  41,  41,  37,  38,  41,    /* 70 ESTALE, 71 EREMOTE,
                                                       * 77 ENOLCK, 78 ENOSYS */
  41,  41,  43,  42,  75,  125, 84,  41,  41,  74,    /* 82 EIDRM, 83 ENOMSG,
                                                       * 84 EOVERFLOW, 85 ECANCELED,
                                                       * 86 EILSEQ, 89 EBADMSG */
  72,  67,  71,  41,  41,  131, 130, 41,              /* 90 EMULTIHOP, 91 ENOLINK,
                                                       * 92 EPROTO, 95 ENOTRECOVERABLE,
                                                       * 96 EOWNERDEAD */
};

/* netbsd's errnos part from freebsd's only at 85..98 */
static unsigned char const os_err_nb[] = {
  84, 95, 125, 74, 61, 63, 60, 62, 41, 72, 67, 71, 130, 131 };
/* ..and dragonfly's from 93: ENOMEDIUM, ENOTRECOVERABLE, EOWNERDEAD, then its EASYNC */
static unsigned char const os_err_df[] = { 123, 131, 130, 41, 41, 41, 41 };
long __love_errfb(long e) {
  if (__love_osv == 3 && e >= 85 && e <= 98) return os_err_nb[e - 85];
  if (__love_osv == 5 && e >= 93 && e <= 99) return os_err_df[e - 93];
  return (e > 0 && e < (long) (sizeof os_err)) ? os_err[e] : e; }
#endif

#ifdef __ARM_EABI__
/* fresh code to the i-cache: linux's cacheflush, the BSDs' sysarch(ARM_SYNC_ICACHE) */
void __love_codesync(char *a, char *b) {
  long span[2] = { (long) a, b - a };
  if (__love_osv == 1) __love_sys(0xf0002, (long) a, (long) b, 0, 0, 0, 0);
  else if (__love_osv == 2 || __love_osv == 3) __love_fb(165, 0, (long) span, 0, 0, 0, 0); }
#endif

#ifdef __riscv
/* fence.i reaches this hart alone; linux's call reaches them all */
void __love_codesync(char *a, char *b) {
  __love_fencei();
  if (__love_osv == 1) __love_sys(259, (long) a, (long) b, 0, 0, 0, 0); }
#endif
