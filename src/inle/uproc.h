// uproc.h -- a process, the same on each arch whose proc.c includes it: its blocks and page
// tables, its memory checked for the kernel, its calls, its ELF and stack, its fork. the
// includer gives struct k_uctx (mnext msp psp pid why slice kst root blk nblk cblk f),
// k_utop k_umbase k_ulvl0 k_uelf k_ushared k_ucow, k_pa k_va k_usync k_utlb k_uprot, an entry's
// bits (k_epa k_ewith k_etab k_enew k_elent k_euser k_ewr k_eset_w k_eclr_w k_eset_x k_ex); and
// after it k_uroot k_ugo k_ukid, how a root is made and a first turn laid
#pragma once
#include <stdint.h>
#include <stdbool.h>
#include <sys/resource.h>
#include <sys/times.h>

#define K_RESTART -512                     // sys.c's: the call must wait, and is asked again
#define k_kstack (64u << 10)               // a process's kernel stack, under its calls and interrupts
#define k_upie 0x10000000ull               // where a position-independent program goes
#define k_slice 2                          // a turn, in timer ticks

// the includer's, after this: a root made, a first turn laid at pc on stack sp, a fork's child's;
// the stack pointer of the call c is in, and its rt_sigreturn (k_usig below) -> the call's answer
static long k_uroot(struct k_uctx *c);
static void k_ugo(struct k_uctx *c, uint64_t pc, uint64_t sp);
static void k_ukid(struct k_uctx *c, struct k_uctx const *p);
static uint64_t k_usp(struct k_uctx const *c);
static long k_usigret(struct k_uctx *c);

// the calls linux numbers without a name in impl.h
#ifdef __x86_64__
#define k_nr_readv 19
#define k_nr_writev 20
#define k_nr_sigaction 13
#define k_nr_sigreturn 15
#define k_nr_sigmask 14
#define k_nr_sigaltstack 131
#define k_nr_dup 32
#define k_nr_dup2 33
#define k_nr_poll 7
#define k_nr_select 23
#else
#define k_nr_readv 65
#define k_nr_writev 66
#define k_nr_sigaction 134
#define k_nr_sigreturn 139
#define k_nr_sigmask 135
#define k_nr_sigaltstack 132
#define k_nr_dup 23
#endif

// n bytes, page-aligned and zeroed -> them, *raw what frees them; NULL when the heap refuses
static void *k_uraw(uint64_t n, void **raw) {
  if (!(*raw = kmallocwa((uintptr_t) ((n + 7) / 8), 4096))) return NULL;
  memset(*raw, 0, (size_t) n);
  return *raw; }

// ..kept on c's list, freed at the end
static void *k_ublk(struct k_uctx *c, uint64_t n) {
  if (c->nblk == c->cblk) {
    int m = c->cblk ? 2 * c->cblk : 16;
    void **t = k_grab((uintptr_t) m * sizeof *t);
    if (!t) return NULL;
    for (int i = 0; i < c->nblk; i++) t[i] = c->blk[i];
    k_drop(c->blk);
    c->blk = t, c->cblk = m; }
  void *raw, *p = k_uraw(n, &raw);
  if (p) c->blk[c->nblk++] = raw;
  return p; }

// the page's entry for va, its tables laid on the way down -> it; NULL out of room
static uint64_t *k_upte(struct k_uctx *c, uint64_t va) {
  uint64_t *t = c->root;
  for (int sh = k_ulvl0; sh > 12; sh -= 9) {
    uint64_t *e = &t[va >> sh & 511];
    if (!(*e & 1)) {
      uint64_t *n = k_ublk(c, 4096);
      if (!n) return NULL;
      *e = k_etab(k_pa(n)); }
    t = k_va(k_epa(*e)); }
  return &t[va >> 12 & 511]; }

// the page's entry for va, if its tables are there -> it; NULL where they are not
static uint64_t *k_uwalk(struct k_uctx const *c, uint64_t va) {
  uint64_t *t = c->root;
  for (int sh = k_ulvl0; sh > 12; sh -= 9) {
    uint64_t e = t[va >> sh & 511];
    if (!(e & 1)) return NULL;
    t = k_va(k_epa(e)); }
  return &t[va >> 12 & 511]; }

#include "upage.h"

// lo..hi mapped, a page not there yet left to its first touch; write and execute laid over
// whatever a page already has -> 0, or -ENOMEM
static long k_umap(struct k_uctx *c, uint64_t lo, uint64_t hi, bool w, bool x) {
  lo &= ~4095ull, hi = (hi + 4095) & ~4095ull;
  for (uint64_t va = lo; va < hi; va += 4096) {
    uint64_t *e = k_upte(c, va);
    if (!e) return -ENOMEM;
    uint64_t f = *e & 1 || k_islazy(*e) ? *e : k_elazy(k_enew(0));
    if (w) f = k_eset_w(f);
    if (x) f = k_eset_x(f);
    *e = f; }
  return 0; }

// where the kernel reaches va of c's, a page left to its first touch filled; NULL out of room
static uint8_t *k_ukva(struct k_uctx *c, uint64_t va) {
  uint64_t *e = k_upte(c, va);
  if (!e || (k_islazy(*e) && k_ufill(e)) || !(*e & 1)) return NULL;
  return (uint8_t*) k_va(k_epa(*e)) + (va & 4095); }

static bool k_ucopy(struct k_uctx *c, uint64_t va, void const *s, uint64_t n) {
  for (uint64_t k; n; va += k, s = (uint8_t const*) s + k, n -= k) {
    uint8_t *p = k_ukva(c, va);
    if (!p) return false;
    k = 4096 - (va & 4095), k = k < n ? k : n;
    memcpy(p, s, (size_t) k); }
  return true; }

// c's shared page at va made its own to write -> 0; -EFAULT where it is no such page, or
// -ENOMEM. one no other entry holds is written in place, the rest copied apart; one c may
// write already faulted on a translation from before, which goes. inle runs on one cpu, so
// this cpu's flush is every translation's
static long k_ubreak(struct k_uctx *c, uint64_t va) {
  uint64_t *e = va < k_utop ? k_uwalk(c, va) : NULL;
  if (e && k_euser(*e) && k_ewr(*e)) return k_utlb(), 0;
  if (!e || !(*e & 1) || !(*e & k_ucow) || *e & k_ushared) return -EFAULT;
  if (k_fheld(*e) > 1) {
    uint8_t *p = k_fget(false);
    if (!p) return -ENOMEM;
    memcpy(p, k_va(k_epa(*e)), 4096);
    if (k_ex(*e)) k_usync(p, 4096);
    k_fput(k_epa(*e));
    *e = k_ewith(*e, k_pa(p)); }
  *e = k_eset_w(*e & ~k_ucow);
  k_utlb();
  return 0; }

// a fault at va of c's, w a write: a page left to its first touch filled, a shared one written
// made the writer's -> 0; -EFAULT where it is neither, or -ENOMEM
static long k_utouch(struct k_uctx *c, uint64_t va, bool w) {
  uint64_t *e = va < k_utop ? k_uwalk(c, va) : NULL;
  if (e && k_islazy(*e)) return k_euser(*e | 1) ? k_ufill(e) : -EFAULT;
  return w ? k_ubreak(c, va) : -EFAULT; }

// is va's page c's, for the kernel to read -- and to write, with w? one left to its first
// touch is filled, since the kernel reaches it through c's entries
static bool k_upage(struct k_uctx *c, uint64_t va, bool w) {
  if (va >= k_utop) return false;
  uint64_t *e = k_uwalk(c, va);
  if (e && k_islazy(*e) && k_euser(*e | 1) && k_ufill(e)) return false;
  return e && k_euser(*e) && (!w || k_ewr(*e) || *e & k_ucow); }

// does p..p+n lie in c's memory, and may the kernel write it with w? a page to write is made
// c's own first, since the kernel writes through c's entries
static bool k_uokw(struct k_uctx *c, uint64_t p, uint64_t n, bool w) {
  if (p + n < p) return false;
  if (!n) return true;
  for (uint64_t va = p & ~4095ull; va < p + n; va += 4096)
    if (!k_upage(c, va, w) || (w && *k_uwalk(c, va) & k_ucow && k_ubreak(c, va))) return false;
  return true; }
static bool k_uok(struct k_uctx *c, uint64_t p, uint64_t n) { return k_uokw(c, p, n, false); }

// a string of c's, its NUL inside its memory
static bool k_ustr(struct k_uctx *c, uint64_t p) {
  for (uint64_t va = p; k_upage(c, va, false); va = (va | 4095) + 1)
    if (memchr((void*) (uintptr_t) va, 0, (size_t) (4096 - (va & 4095)))) return true;
  return false; }

// a NULL-ended vector of c's strings, each in its memory
static bool k_uvec(struct k_uctx *c, uint64_t p) {
  for (;; p += 8) {
    if (!k_uok(c, p, 8)) return false;
    uint64_t s = *(uint64_t const*) (uintptr_t) p;
    if (!s) return true;
    if (!k_ustr(c, s)) return false; } }

// a call's pointers checked against the process's memory -> 0, or -EFAULT; an unknown call
// is -ENOSYS, so nothing unchecked reaches k_proc_call
static long k_uargs(struct k_uctx *c, long n, uint64_t a, uint64_t b, uint64_t d,
                    uint64_t e, uint64_t f, uint64_t g) {
  bool ok;
  switch (n) {
   case NR_read: case NR_pread64: case NR_getdents64: ok = k_uokw(c, b, d, true); break;
   case NR_write: case NR_pwrite64: ok = k_uok(c, b, d); break;
   case k_nr_readv: case k_nr_writev:
    ok = k_uok(c, b, d * sizeof(struct iovec));
    for (uint64_t i = 0; ok && i < d; i++) {
      struct iovec const *v = (struct iovec const*) (uintptr_t) b + i;
      ok = k_uokw(c, (uint64_t) (uintptr_t) v->iov_base, v->iov_len, n == k_nr_readv); }
    break;
   case NR_getcwd: ok = k_uokw(c, a, b, true); break;
   case NR_fstat: ok = k_uokw(c, b, sizeof(struct stat), true); break;
   case NR_newfstatat: ok = k_ustr(c, b) && k_uokw(c, d, sizeof(struct stat), true); break;
   case NR_openat: case NR_unlinkat: case NR_mkdirat: case NR_fchmodat: case NR_faccessat:
    ok = k_ustr(c, b); break;
   case NR_readlinkat: ok = k_ustr(c, b) && k_uokw(c, d, e, true); break;
   case NR_renameat: case NR_renameat2: ok = k_ustr(c, b) && k_ustr(c, e); break;
   case NR_chdir: ok = k_ustr(c, a); break;
   case NR_execve: ok = k_ustr(c, a) && k_uvec(c, b) && (!d || k_uvec(c, d)); break;
   case NR_fchdir: ok = true; break;
   case NR_ioctl:                                          // sys.c's: TCGETS, TCSETS*, TIOC[GS]PGRP
    ok = b == 21505 ? k_uokw(c, d, sizeof(struct termios), true)
       : 21506 <= b && b <= 21508 ? k_uok(c, d, sizeof(struct termios))
       : b == TIOCGWINSZ ? k_uokw(c, d, sizeof(struct winsize), true)
       : b == TIOCSWINSZ ? k_uok(c, d, sizeof(struct winsize))
       : b == 21519 ? k_uokw(c, d, sizeof(int), true)
       : b == 21520 ? k_uok(c, d, sizeof(int))
       : b == 21545 ? k_uokw(c, d, sizeof(int), true)          // TIOCGSID
       : b == 0x80045430 ? k_uokw(c, d, sizeof(int), true)     // TIOCGPTN
       : b == 0x40045431 ? k_uok(c, d, sizeof(int))            // TIOCSPTLCK
       : true;                                             // the rest answer EINVAL untouched
    break;
   case NR_pipe2: ok = k_uokw(c, a, 2 * sizeof(int), true); break;
   case NR_signalfd4: ok = k_uok(c, b, 8); break;
   case NR_wait4: ok = !b || k_uokw(c, b, sizeof(int), true); break;
   case NR_ppoll:
    ok = k_uokw(c, a, b * sizeof(struct pollfd), true) && (!d || k_uok(c, d, sizeof(struct timespec)));   // none waits on
    break;
   case NR_clock_gettime: ok = k_uokw(c, b, sizeof(struct timespec), true); break;
   case NR_uname: ok = k_uokw(c, a, sizeof(struct utsname), true); break;
   case NR_sysinfo: ok = k_uokw(c, a, sizeof(struct k_sysinfo), true); break;
   case NR_inle_spawn: ok = k_uok(c, a, b) && k_uok(c, d, e) && k_uok(c, f, g); break;
   case NR_horn_write: case NR_show: ok = k_uok(c, a, b); break;   // horn.c's samples, screen.c's paper
   case NR_paper: ok = !a || k_uokw(c, b, 2 * sizeof(intptr_t), true); break;
   case NR_scan: ok = k_uokw(c, a, 4 * sizeof(intptr_t), true); break;
   case NR_horn_open: case NR_horn_lag: case NR_horn_close: case NR_grab: case NR_text: ok = true; break;
   case NR_fcntl: ok = b == F_DUPFD || b == F_DUPFD_CLOEXEC || b == F_GETFD || b == F_SETFD
                       || b == F_GETFL || b == F_SETFL; break;
   case NR_getresuid: case NR_getresgid: ok = k_uokw(c, a, 4, true) && k_uokw(c, b, 4, true) && k_uokw(c, d, 4, true); break;
   case NR_getrlimit: ok = k_uokw(c, b, sizeof(struct rlimit), true); break;
   case NR_setrlimit: ok = k_uok(c, b, sizeof(struct rlimit)); break;
   case NR_prlimit64: ok = (!d || k_uok(c, d, sizeof(struct rlimit))) && (!e || k_uokw(c, e, sizeof(struct rlimit), true)); break;
   case NR_times: ok = !a || k_uokw(c, a, sizeof(struct tms), true); break;
   case NR_getitimer: ok = k_uokw(c, b, sizeof(struct itimerval), true); break;
   case NR_setitimer: ok = k_uok(c, b, sizeof(struct itimerval)) && (!d || k_uokw(c, d, sizeof(struct itimerval), true)); break;
   case NR_getrusage: ok = k_uokw(c, b, sizeof(struct rusage), true); break;
   case NR_utimensat: ok = (!b || k_ustr(c, b)) && (!d || k_uok(c, d, 2 * sizeof(struct timespec))); break;
   case NR_symlinkat: ok = k_ustr(c, a) && k_ustr(c, d); break;
   case NR_fchownat: ok = k_ustr(c, b); break;
   case NR_linkat: case NR_mknodat:
   case NR_getuid: case NR_geteuid: case NR_getgid: case NR_getegid: case NR_getgroups:
   case NR_setuid: case NR_setgid: case NR_umask: case NR_getpeername:
   case NR_exit: case NR_exit_group: case NR_getpid: case NR_getppid: case NR_getpgid: case NR_kill: case NR_close:
   case NR_clone: case NR_lseek: case NR_ftruncate: case NR_dup3: case k_nr_dup:
   case NR_setpgid: case NR_setsid: case NR_getsid:
#ifdef NR_reboot
   case NR_reboot:                                         // restart2's text is not read
#endif
#ifdef k_nr_dup2
   case k_nr_dup2:
#endif
    ok = true; break;
   default: return -ENOSYS; }
  return ok ? 0 : -EFAULT; }

// where kernel address p lies in ram: the image window's, else the direct map's
static uint64_t k_kpa(void const *p) {
  uintptr_t v = (uintptr_t) p;
  return k_xw && v >= k_xw ? v - k_xw : k_pa(p); }

// c's mapping of b bytes at lo for prot d: anonymous pages left to their first touch; a file's
// whole pages of bytes that never change lent read-only where they lie on a page, the rest
// copies of fd's bytes from g on, its offset kept -> 0, or -errno, the pages laid left for a munmap
static long k_umlay(struct k_uctx *c, uint64_t lo, uint64_t b, long d, bool anon, long fd, long g) {
  uint64_t const hi = lo + ((b + 4095) & ~4095ull);
  long at = anon ? 0 : k_proc_call(c->pid, NR_lseek, fd, 0, SEEK_CUR, 0, 0, 0), r = at;
  uintptr_t fn = 0;
  unsigned char const *fx = anon || at < 0 || d & PROT_WRITE ? NULL : k_proc_fixed(c->pid, fd, &fn);
  for (uint64_t va = lo; r >= 0 && va < hi; va += 4096) {
    uint64_t *e = k_upte(c, va), o0 = va - lo, fo = (uint64_t) g + o0;
    if (e && fx && fo + 4096 <= fn && !((uintptr_t) (fx + fo) & 4095)) {
      *e = k_uprot(k_elent(k_kpa(fx + fo), 0), d);
      continue; }
    uint8_t *k = NULL;
    if (!e || (!anon && !(k = k_fget(true)))) { r = -ENOMEM; break; }
    if (anon) { *e = k_elazy(k_uprot(0, d)); continue; }
    *e = k_uprot(k_enew(k_pa(k)), d);
    uint64_t n = o0 >= b ? 0 : b - o0 < 4096 ? b - o0 : 4096;
    r = k_proc_call(c->pid, NR_lseek, fd, (long) fo, SEEK_SET, 0, 0, 0);
    for (uint64_t o = 0; r >= 0 && o < n; o += (uint64_t) r)
      if ((r = k_proc_call(c->pid, NR_read, fd, (long) (uintptr_t) (k + o), (long) (n - o), 0, 0, 0)) <= 0) break;
    if (d & PROT_EXEC) k_usync(k, 4096); }
  if (!anon && at >= 0) k_proc_call(c->pid, NR_lseek, fd, at, SEEK_SET, 0, 0, 0);
  return r < 0 ? r : 0; }

// the calls on the process's own memory -> their answer. a mapping is laid fresh past the
// last (k_umlay)
static long k_umem(struct k_uctx *c, long n, uint64_t a, uint64_t b, long d, long e, long f, long g) {
  uint64_t lo = a & ~4095ull, hi = (a + b + 4095) & ~4095ull;
  if (n == NR_madvise) return 0;
  if (n == NR_mmap) {
    if (e & MAP_FIXED || !b) return -EINVAL;
    lo = c->mnext, hi = lo + ((b + 4095) & ~4095ull);
    if (hi > k_utop - k_ustack - 4096) return -ENOMEM;
    long r = k_umlay(c, lo, b, d, e & MAP_ANONYMOUS, f, g);
    if (r < 0) return k_umem(c, NR_munmap, lo, hi - lo, 0, 0, 0, 0), r;
    k_utlb();                                      // the walker sees the entries as set
    c->mnext = hi + 4096;
    return (long) lo; }
  if (a & 4095 || hi <= lo || hi > k_utop) return -EINVAL;
  for (uint64_t va = lo; n == NR_mprotect && va < hi; va += 4096) {
    uint64_t *p = k_uwalk(c, va);
    if (!p || !(*p & 1 || k_islazy(*p))) return -ENOMEM;
    if (*p & k_ushared && d & PROT_WRITE) return -EACCES; }
  for (uint64_t va = lo; va < hi; va += 4096) {
    uint64_t *p = k_uwalk(c, va);
    if (!p || !(*p & 1 || k_islazy(*p))) continue;
    if (n == NR_munmap) { k_ulet(*p), *p = 0; continue; }
    if (k_islazy(*p)) { *p = k_elazy(k_uprot(*p, d)); continue; }
    if (d & PROT_EXEC && !(*p & k_ushared)) k_usync(k_va(k_epa(*p)), 4096);
    bool two = !(*p & k_ushared) && k_fheld(*p) > 1;
    *p = k_uprot(*p, d);                           // a page still shared is written once its own
    if (two && k_ewr(*p)) *p = k_eclr_w(*p) | k_ucow; }
  k_utlb();                                        // the stale translations go
  return 0; }

// the turn ends: back to the pump, why saying how (k_proc_run); a process that waits comes
// back here when its next turn starts
static void k_uyield(struct k_uctx *c, int why) {
  c->why = why;
  k_kswap(&c->psp, c->msp); }

static void k_uend(struct k_uctx *c) __attribute__((noreturn));
static void k_uend(struct k_uctx *c) { for (;;) k_uyield(c, 0); }

// a process's signals, linux's: each one's action as rt_sigaction lays it, the blocked set, the
// alternate stack, and the pending set with each one's sender, code and status. a handler runs
// where the process comes back from the kernel: a call's return, a tick's, a handler's own
// return (the includer's k_usigto lays the frame)
#define k_nsig 64
struct k_usigs { uint64_t h[k_nsig + 1], fl[k_nsig + 1], rs[k_nsig + 1], mk[k_nsig + 1], blocked, ss, ssn,
                 pend; int32_t from[k_nsig + 1], code[k_nsig + 1], st[k_nsig + 1]; };
#define k_sa_nodefer 0x40000000ull
#define k_sa_resethand 0x80000000ull
#define k_sa_onstack 0x08000000ull
#define k_sa_restorer 0x04000000ull
#define k_sa_restart 0x10000000ull
#define k_unblockable (1ull << (SIGKILL - 1) | 1ull << (SIGSTOP - 1))
struct k_usinfo { int32_t signo, err, code, pad; uint64_t addr; uint8_t rest[104]; };   // siginfo
struct k_ustk { uint64_t sp; int32_t flags, pad; uint64_t size; };                      // stack_t

// the return a handler's frame names when its action gives none: rt_sigreturn, lent to every
// process read-only below its stack's guard page
#define k_utramp_va (k_utop - k_ustack - 8192)
#if defined(__x86_64__)
static uint8_t const k_utramp[4096] __attribute__((aligned(4096))) = { 0xb8, 15, 0, 0, 0, 0x0f, 0x05 };
#elif defined(__aarch64__)
static uint32_t const k_utramp[1024] __attribute__((aligned(4096))) = { 0xd2801168, 0xd4000001 };
#else
static uint32_t const k_utramp[1024] __attribute__((aligned(4096))) = { 0x08b00893, 0x00000073 };
#endif

static struct k_usigs *k_usg(struct k_uctx *c) {
  if (!c->sg) c->sg = k_ublk(c, sizeof *c->sg);
  return c->sg; }

// rt_sigaction(s, a, o, size): the 8-byte set alone
static long k_usigact(struct k_uctx *c, uint64_t s, uint64_t a, uint64_t o, uint64_t sz) {
  if (sz != 8 || s < 1 || s > k_nsig || (a && (s == SIGKILL || s == SIGSTOP))) return -EINVAL;
  if ((a && !k_uok(c, a, 32)) || (o && !k_uokw(c, o, 32, true))) return -EFAULT;
  struct k_usigs *g = k_usg(c);
  if (!g) return -ENOMEM;
  uint64_t was[4] = { g->h[s], g->fl[s], g->rs[s], g->mk[s] };
  if (a) {
    uint64_t const *v = (uint64_t const*) (uintptr_t) a;
    g->h[s] = v[0], g->fl[s] = v[1], g->rs[s] = v[2], g->mk[s] = v[3] & ~k_unblockable; }
  if (o) memcpy((void*) (uintptr_t) o, was, sizeof was);
  return 0; }

// rt_sigprocmask(how, set, old, size)
static long k_usigmask(struct k_uctx *c, uint64_t how, uint64_t s, uint64_t o, uint64_t sz) {
  if (sz != 8 || (s && how > 2)) return -EINVAL;
  if ((s && !k_uok(c, s, 8)) || (o && !k_uokw(c, o, 8, true))) return -EFAULT;
  struct k_usigs *g = k_usg(c);
  if (!g) return -ENOMEM;
  uint64_t was = g->blocked;
  if (s) {
    uint64_t v = *(uint64_t const*) (uintptr_t) s;
    g->blocked = (how == 0 ? was | v : how == 1 ? was & ~v : v) & ~k_unblockable; }
  if (o) *(uint64_t*) (uintptr_t) o = was;
  return 0; }

// is sp on c's alternate stack?
static bool k_usigon(struct k_usigs const *g, uint64_t sp) { return g->ssn && sp > g->ss && sp <= g->ss + g->ssn; }
static struct k_ustk k_usigstk_at(struct k_usigs const *g, uint64_t sp) {
  struct k_ustk t = { g->ss, g->ssn ? (k_usigon(g, sp) ? 1 : 0) : 2, 0, g->ssn };   // SS_ONSTACK, SS_DISABLE
  return t; }

// sigaltstack(ss, old)
static long k_usigstk(struct k_uctx *c, uint64_t s, uint64_t o) {
  if ((s && !k_uok(c, s, sizeof(struct k_ustk))) || (o && !k_uokw(c, o, sizeof(struct k_ustk), true))) return -EFAULT;
  struct k_usigs *g = k_usg(c);
  if (!g) return -ENOMEM;
  struct k_ustk was = k_usigstk_at(g, k_usp(c));
  if (s) {
    struct k_ustk const *v = (struct k_ustk const*) (uintptr_t) s;
    if (was.flags & 1) return -EPERM;
    if (v->flags & ~2) return -EINVAL;
    if (v->flags & 2) g->ss = g->ssn = 0;
    else if (v->size < 2048) return -ENOMEM;
    else g->ss = v->sp, g->ssn = v->size; }
  if (o) memcpy((void*) (uintptr_t) o, &was, sizeof was);
  return 0; }

// a fault's handler: its action and the stack top its frame goes under (the alternate stack's
// when asked and not on it already) -> 0 none, as for no handler, or the signal blocked; else
// sig is blocked as the action asks while it runs, *was the mask its return restores
struct k_usigto { uint64_t h, rs, fl, was, sp; struct k_ustk stk; };
static bool k_usigpick(struct k_uctx *c, int sig, uint64_t sp, struct k_usigto *t) {
  struct k_usigs *g = c->sg;
  if (!g || g->h[sig] <= 1 || g->blocked >> (sig - 1) & 1) return false;
  t->h = g->h[sig], t->rs = g->fl[sig] & k_sa_restorer ? g->rs[sig] : 0, t->fl = g->fl[sig];
  t->was = g->blocked, t->stk = k_usigstk_at(g, sp);
  t->sp = t->fl & k_sa_onstack && g->ssn && !k_usigon(g, sp) ? g->ss + g->ssn : sp;
  g->blocked = (g->blocked | g->mk[sig] | (t->fl & k_sa_nodefer ? 0 : 1ull << (sig - 1))) & ~k_unblockable;
  if (t->fl & k_sa_resethand) g->h[sig] = 0;
  return true; }

// ..and the mask a handler's return puts back
static void k_usigback(struct k_uctx *c, uint64_t mask) { if (c->sg) c->sg->blocked = mask & ~k_unblockable; }

// the signals due: pending and not blocked, those whose action now ignores them dropped
static uint64_t k_usigdue(struct k_uctx *c) {
  struct k_usigs *g = c->sg;
  if (!g || !(g->pend & ~g->blocked)) return 0;
  for (int s = 1; s <= k_nsig; s++) {
    uint64_t b = 1ull << (s - 1);
    if (g->pend & b & ~g->blocked && (g->h[s] == 1 || (!g->h[s] && k_sig_dflign(s)))) g->pend &= ~b; }
  return g->pend & ~g->blocked; }

// the lowest due, taken, its siginfo in si -> it, for its handler; one whose action is the
// default ends the process here as its kill would, or a stop holds it till a SIGCONT and the
// next is taken after; 0 none
static int k_usignext(struct k_uctx *c, struct k_usinfo *si) {
  uint64_t w = k_usigdue(c);
  if (!w) return 0;
  struct k_usigs *g = c->sg;
  int s = 1;
  while (!(w & 1)) w >>= 1, s++;
  g->pend &= ~(1ull << (s - 1));
  memset(si, 0, sizeof *si);
  si->signo = s, si->code = g->code[s], si->addr = (uint32_t) g->from[s];   // si_pid, si_uid 0
  memcpy(si->rest, &g->st[s], 4);                                           // si_status
  if (!g->h[s]) {
    k_proc_call(c->pid, NR_kill, c->pid, s, 0, 0, 0, 0);
    if (!k_sig_stop(s)) k_uend(c);
    if (k_proc_held(c->pid)) k_uyield(c, 1);
    return k_usignext(c, si); }
  return s; }

// sys.c's doors: sig offered to m's process, kept while blocked or for a handler; the lowest
// pending of a mask taken, as a signalfd reads it; the pending set
int k_proc_sig(void *m, int sig, int from, int code, int st) {
  struct k_usigs *g = k_usg(m);
  if (!g || sig < 1 || sig > k_nsig) return 0;
  if (sig == SIGCHLD && code >= 5 && g->fl[sig] & SA_NOCLDSTOP) return 2;   // a stop's news unasked
  bool blk = g->blocked >> (sig - 1) & 1;
  if (!blk && g->h[sig] <= 1) return g->h[sig] ? 2 : 0;
  g->pend |= 1ull << (sig - 1), g->from[sig] = from, g->code[sig] = code, g->st[sig] = st;
  return 1; }

int k_proc_sigtake(void *m, uint64_t mask, int *from, int *code, int *st) {
  struct k_usigs *g = ((struct k_uctx*) m)->sg;
  uint64_t w = g ? g->pend & mask : 0;
  if (!w) return 0;
  int s = 1;
  while (!(w & 1)) w >>= 1, s++;
  g->pend &= ~(1ull << (s - 1));
  *from = g->from[s], *code = g->code[s], *st = g->st[s];
  return s; }

// ..whether sig is blocked or ignored, as a background read or write asks
bool k_proc_sigquiet(void *m, int sig) {
  struct k_usigs *g = k_usg(m);
  return g && sig >= 1 && sig <= k_nsig && (g->h[sig] == 1 || g->blocked >> (sig - 1) & 1); }

uint64_t k_proc_sigpend(void *m) {
  struct k_usigs const *g = ((struct k_uctx*) m)->sg;
  return g ? g->pend : 0; }

// call n from the running process, its six words x -> its answer. a call that must wait ends
// the turn and is asked again at the next, unless a signal comes due: then K_RESTART, the
// includer's k_usigsys laying it again past the handler (SA_RESTART) or answering -EINTR; a
// ppoll is always -EINTR. a process its call ended is done

// ppoll over q's m entries till ms `until`, ~0 forever: its count, -EINTR once a signal is due
static long k_upoll(struct k_uctx *c, uint64_t q, long m, uint64_t until) {
  long r;
  while ((r = k_proc_call(c->pid, NR_ppoll, (long) q, m, k_clock_ms() < until, 0, 0, 0)) == K_RESTART) {
    k_uyield(c, 1);
    if (k_usigdue(c)) return -EINTR; }
  return r; }

// a span of s seconds and u units of 1/d second -> ms, rounded up; -1 when it is no span
static int64_t k_uspan(int64_t s, int64_t u, int64_t d) {
  return s < 0 || u < 0 || u >= d ? -1 : s * 1000 + (u * 1000 + d - 1) / d; }

// the waits linux spells besides ppoll, each a ppoll here. a sleep polls nothing, its rest told
// on a signal; select's and pselect6's sets go in as entries and come back as bits. a signal
// ends each with -EINTR, as linux's never restart. pselect6's mask is not ours, as ppoll's
static long k_uwait(struct k_uctx *c, long n, uint64_t const *x) {
  uint64_t now = k_clock_ms(), until = ~0ull;
  if (n == NR_nanosleep || n == NR_clock_nanosleep) {
    bool cn = n == NR_clock_nanosleep, abs = cn && x[1] & 1;               // TIMER_ABSTIME
    uint64_t tp = cn ? x[2] : x[0], rp = abs ? 0 : cn ? x[3] : x[1];
    if (cn && x[0] != 0 && x[0] != 1 && x[0] != 7) return -EINVAL;   // realtime, monotonic, boottime
    if (!k_uok(c, tp, sizeof(struct timespec)) || (rp && !k_uokw(c, rp, sizeof(struct timespec), true))) return -EFAULT;
    struct timespec const *t = (struct timespec const*) (uintptr_t) tp;
    int64_t ms = k_uspan(t->tv_sec, t->tv_nsec, 1000000000);
    if (ms < 0) return -EINVAL;
    uint64_t at = abs ? (x[0] == 0 ? now : k_boot_ms()) : 0;               // an absolute time's own clock
    until = abs ? now + ((uint64_t) ms > at ? (uint64_t) ms - at : 0) : now + (uint64_t) ms;
    long r = k_upoll(c, 0, 0, until);
    if (r == -EINTR && rp) {
      uint64_t t1 = k_clock_ms(), left = until > t1 ? until - t1 : 0;
      *(struct timespec*) (uintptr_t) rp = (struct timespec) { (long) (left / 1000), (long) (left % 1000) * 1000000 }; }
    return r < 0 ? r : 0; }
#ifdef k_nr_poll
  if (n == k_nr_poll) {
    if (x[1] > 1024) return -EINVAL;
    if (!k_uokw(c, x[0], x[1] * sizeof(struct pollfd), true)) return -EFAULT;
    return k_upoll(c, x[0], (long) x[1], (int) x[2] < 0 ? ~0ull : now + (uint64_t) (int) x[2]); }
#endif
  long nf = (long) x[0];
  uint64_t set[3] = { x[1], x[2], x[3] }, tp = x[4], words = ((uint64_t) nf + 63) / 64;
  bool tv = n != NR_pselect6;                                               // select's timeval, rewritten
  if (nf < 0 || nf > 1024) return -EINVAL;
  for (int i = 0; i < 3; i++) if (set[i] && !k_uokw(c, set[i], words * 8, true)) return -EFAULT;
  if (tp && !k_uokw(c, tp, 16, tv)) return -EFAULT;
  if (tp) {
    int64_t const *t = (int64_t const*) (uintptr_t) tp, ms = k_uspan(t[0], t[1], tv ? 1000000 : 1000000000);
    if (ms < 0) return -EINVAL;
    until = now + (uint64_t) ms; }
  short const ask[3] = { POLLIN, POLLOUT, POLLPRI };
  long m = 0, k = 0;
  for (long fd = 0; fd < nf; fd++)                                          // the entries, counted, then laid
    for (int i = 0; i < 3; i++)
      if (set[i] && ((uint64_t const*) (uintptr_t) set[i])[fd / 64] >> (fd % 64) & 1) { m++; break; }
  struct pollfd *q = m ? k_grab((uintptr_t) m * sizeof *q) : NULL;
  if (m && !q) return -ENOMEM;
  m = 0;
  for (long fd = 0; fd < nf; fd++) {
    short ev = 0;
    for (int i = 0; i < 3; i++)
      if (set[i] && ((uint64_t const*) (uintptr_t) set[i])[fd / 64] >> (fd % 64) & 1) ev |= ask[i];
    if (ev) q[m++] = (struct pollfd) { (int) fd, ev, 0 }; }
  long r = k_upoll(c, (uint64_t) (uintptr_t) q, m, until);
  for (long i = 0; r >= 0 && i < m; i++) if (q[i].revents & POLLNVAL) r = -EBADF;
  if (r < 0) return k_drop(q), r;
  for (int i = 0; i < 3; i++) if (set[i]) memset((void*) (uintptr_t) set[i], 0, words * 8);
  for (long i = 0; i < m; i++) {
    short const got[3] = { POLLIN | POLLHUP | POLLERR, POLLOUT | POLLERR, POLLPRI };
    for (int j = 0; j < 3; j++)
      if (q[i].events & ask[j] && q[i].revents & got[j])
        ((uint64_t*) (uintptr_t) set[j])[q[i].fd / 64] |= 1ull << (q[i].fd % 64), k++; }
  k_drop(q);
  if (tp && tv) {
    uint64_t t1 = k_clock_ms(), left = until == ~0ull || until <= t1 ? 0 : until - t1;
    ((int64_t*) (uintptr_t) tp)[0] = (int64_t) (left / 1000), ((int64_t*) (uintptr_t) tp)[1] = (int64_t) (left % 1000) * 1000; }
  return k; }

static long k_ucall(struct k_uctx *c, long n, uint64_t const *x) {
  if (n == k_nr_sigaction) return k_usigact(c, x[0], x[1], x[2], x[3]);
  if (n == k_nr_sigmask) return k_usigmask(c, x[0], x[1], x[2], x[3]);
  if (n == k_nr_sigaltstack) return k_usigstk(c, x[0], x[1]);
  if (n == k_nr_sigreturn) return k_usigret(c);
  if (n == NR_mmap || n == NR_munmap || n == NR_mprotect || n == NR_madvise)
    return k_umem(c, n, x[0], x[1], (long) x[2], (long) x[3], (long) x[4], (long) x[5]);
  bool wait = n == NR_nanosleep || n == NR_clock_nanosleep || n == NR_pselect6;
#ifdef k_nr_select
  wait = wait || n == k_nr_select || n == k_nr_poll;
#endif
  long r = wait ? k_uwait(c, n, x) : k_uargs(c, n, x[0], x[1], x[2], x[3], x[4], x[5]);
  uint64_t x2 = x[2];
  if (n == k_nr_dup) n = NR_dup3, x2 = 0;                  // dup lands anywhere
#ifdef k_nr_dup2
  if (n == k_nr_dup2) n = NR_dup3, x2 = 0;
#endif
  // ppoll's timeout is kept here: sys.c's third word says only whether it may wait yet
  uint64_t until = ~0ull;
  if (!r && n == NR_ppoll && x[2]) {
    struct timespec const *t = (struct timespec const*) (uintptr_t) x[2];
    until = k_clock_ms() + (uint64_t) t->tv_sec * 1000 + (uint64_t) (t->tv_nsec + 999999) / 1000000; }
  if (!r && !wait) while ((r = k_proc_call(c->pid, n, (long) x[0], (long) x[1],
                                  n == NR_ppoll ? k_clock_ms() < until : (long) x2,
                                  (long) x[3], (long) x[4], (long) x[5])) == K_RESTART) {
    k_uyield(c, 1);
    if (k_usigdue(c)) {
      if (n == NR_ppoll) r = -EINTR;
      k_proc_fifo_drop(c->pid);
      break; } }
  if (k_proc_held(c->pid)) k_uyield(c, 1);                 // stopped by its own call
  if (k_proc_call(c->pid, NR_getpid, 0, 0, 0, 0, 0, 0) < 0 || (n == NR_execve && !r)) k_uend(c);
  return r; }

// the initial stack, linux's: argc, argv, NULL, envp, NULL, auxv, then the strings -> the
// stack pointer, 16-aligned at argc; 0 out of room
static uint64_t k_ustack_lay(struct k_uctx *c, char const *av, uintptr_t an,
                             char const *ev, uintptr_t en, uint64_t phdr, uint64_t phn) {
  uint64_t s = k_utop - an - en, ac = 0, ec = 0;
  if (!k_ucopy(c, s, av, an) || !k_ucopy(c, s + an, ev, en)) return 0;
  for (uintptr_t i = 0; i < an; i++) ac += !av[i];
  for (uintptr_t i = 0; i < en; i++) ec += !ev[i];
  uint64_t aux[] = { 3, phdr, 4, sizeof(Elf64_Phdr), 5, phn, 6, 4096, 0, 0 },   // AT_PHDR,
                                                     // AT_PHENT, AT_PHNUM, AT_PAGESZ, AT_NULL
           nw = 1 + ac + 1 + ec + 1 + sizeof aux / 8,
           sp = (s - nw * 8) & ~15ull, w = sp;
  bool ok = k_ucopy(c, w, &ac, 8);
  w += 8;
  for (uint64_t i = 0, o = s; i < ac; i++, w += 8) {
    ok = ok && k_ucopy(c, w, &o, 8);
    while (av[o - s]) o++;
    o++; }
  w += 8;
  for (uint64_t i = 0, o = s + an; i < ec; i++, w += 8) {
    ok = ok && k_ucopy(c, w, &o, 8);
    while (ev[o - s - an]) o++;
    o++; }
  w += 8;
  return ok && k_ucopy(c, w, aux, sizeof aux) ? sp : 0; }

// the program's ELF laid in c's memory -> 0, the entry in *pc; -ENOEXEC for one this
// machine cannot run. every bound is checked so that no sum wraps
static long k_uload(struct k_uctx *c, uint8_t const *e, uintptr_t n, uint64_t *pc,
                    uint64_t *phdr, uint64_t *phn) {
  Elf64_Ehdr const *h = (Elf64_Ehdr const*) e;
  if (n < sizeof *h || memcmp(e, ELFMAG, SELFMAG) || e[EI_CLASS] != ELFCLASS64
      || e[EI_DATA] != ELFDATA2LSB || h->e_machine != k_uelf
      || (h->e_type != ET_EXEC && h->e_type != ET_DYN)
      || h->e_phentsize != sizeof(Elf64_Phdr) || h->e_phoff > n
      || h->e_phnum > (n - h->e_phoff) / sizeof(Elf64_Phdr)) return -ENOEXEC;
  uint64_t base = h->e_type == ET_DYN ? k_upie : 0;
  Elf64_Phdr const *ph = (Elf64_Phdr const*) (e + h->e_phoff);
  *phdr = 0, *phn = h->e_phnum;
  for (int i = 0; i < h->e_phnum; i++) {
    Elf64_Phdr const *p = &ph[i];
    if (p->p_type != PT_LOAD) continue;
    uint64_t lo = base + p->p_vaddr, hi = lo + p->p_memsz;
    if (p->p_filesz > p->p_memsz || p->p_offset > n || p->p_filesz > n - p->p_offset
        || hi < lo || hi > k_utop - k_ustack - 4096) return -ENOEXEC;
    long r = k_umap(c, lo, hi, p->p_flags & PF_W, p->p_flags & PF_X);
    if (r) return r;
    if (!k_ucopy(c, lo, e + p->p_offset, p->p_filesz)) return -ENOMEM;
    for (uint64_t va = lo & ~4095ull; p->p_flags & PF_X && va < hi; va += 4096) {
      uint64_t const *f = k_uwalk(c, va);              // a page left to its touch is synced then
      if (f && *f & 1) k_usync(k_va(k_epa(*f)), 4096); }
    if (p->p_offset <= h->e_phoff && h->e_phoff < p->p_offset + p->p_filesz)
      *phdr = lo + (h->e_phoff - p->p_offset); }
  *pc = base + h->e_entry;
  return k_uok(c, *pc, 1) ? 0 : -ENOEXEC; }

// love itself from the kernel's image: its loads shared read-only, but the first writable one,
// fresh from the transpose's copy, whose door slots name the hosted bodies -> 0, the entry in
// *pc; -ENOSYS with no copy
static long k_uload_love(struct k_uctx *c, uint64_t *pc, uint64_t *phdr, uint64_t *phn) {
  if (!k_pie_base || !k_pie_data) return -ENOSYS;
  Elf64_Ehdr const *h = (Elf64_Ehdr const*) k_pie_base;
  Elf64_Phdr const *ph = (Elf64_Phdr const*) (k_pie_base + h->e_phoff);
  bool data = false;
  *phdr = k_upie + h->e_phoff, *phn = h->e_phnum;
  for (int i = 0; i < h->e_phnum; i++) {
    Elf64_Phdr const *p = &ph[i];
    if (p->p_type != PT_LOAD) continue;
    uint64_t lo = k_upie + p->p_vaddr, hi = lo + p->p_memsz;
    if (p->p_flags & PF_W && !data) {
      long r = k_umap(c, lo, hi, true, false);
      if (r) return r;
      if (!k_ucopy(c, lo, (void const*) k_pie_data, p->p_filesz)) return -ENOMEM;
      data = true;
      continue; }
    for (uint64_t va = lo & ~4095ull; va < hi; va += 4096) {
      uint64_t *e = k_upte(c, va);
      if (!e) return -ENOMEM;
      uint64_t from = k_pie_base + (va - k_upie);
      if (!(*e & 1)) *e = k_elent(from - k_xw, p->p_flags & PF_X); } }
  *pc = k_upie + h->e_entry;
  return 0; }

// the pages go first: their walk reads the tables, which are blocks
static void k_ufree(struct k_uctx *c) {
  if (c->root) k_uletall(c->root, k_ulvl0);
  for (int i = 0; i < c->nblk; i++) kfree(c->blk[i]);
  k_drop(c->blk);
  k_drop(c); }

// sys.c's door: pid's ELF in code laid on av and ev, its first turn to come -> 0 or -errno;
// no code is love's own image
long k_proc_start(long pid, char const *av, uintptr_t an, char const *ev, uintptr_t en,
                  char const *code, uintptr_t cn) {
  void **seat = k_proc_seat(pid);
  if (!seat) return -ENOSYS;
  struct k_uctx *c = k_grab(sizeof *c);
  if (!c) return -ENOMEM;
  memset(c, 0, sizeof *c);
  c->pid = pid, c->mnext = k_umbase;
  uint64_t pc, phdr, phn;
  long r = k_uroot(c);
  if (!r) r = code ? k_uload(c, (uint8_t const*) code, cn, &pc, &phdr, &phn)
                   : k_uload_love(c, &pc, &phdr, &phn);
  if (!r) r = k_umap(c, k_utop - k_ustack, k_utop, true, false);
  uint64_t *te = r ? NULL : k_upte(c, k_utramp_va);
  if (!r && !te) r = -ENOMEM;
  if (te) *te = k_elent(k_kpa(k_utramp), 1);
  if (!r && !(c->kst = k_ublk(c, k_kstack))) r = -ENOMEM;
  uint64_t sp = r ? 0 : k_ustack_lay(c, av, an, ev, en, phdr, phn);
  if (!r && !sp) r = -ENOMEM;
  struct k_usigs const *o = *seat ? ((struct k_uctx*) *seat)->sg : NULL;   // an exec's old machine
  if (!r && o && !k_usg(c)) r = -ENOMEM;
  if (r) return k_ufree(c), r;
  for (int s = 1; o && s <= k_nsig; s++) c->sg->h[s] = o->h[s] == 1;   // an ignored one stays so
  if (o) c->sg->blocked = o->blocked, c->sg->pend = o->pend;
  for (int s = 1; o && s <= k_nsig; s++) c->sg->from[s] = o->from[s], c->sg->code[s] = o->code[s], c->sg->st[s] = o->st[s];
  k_ugo(c, pc, sp);
  *seat = c;
  return 0; }

// ..and once it is done, or killed between turns
void k_proc_drop(void *m) { k_ufree(m); }

// the entries under p's table t, at level sh from va, laid in c: a lent page as it is, one left
// to its first touch likewise, the rest shared (p's and c's both written once their own), a
// page held past its count copied -> 0, or -ENOMEM. the root's upper half is the kernel's
static long k_ukin(struct k_uctx *c, uint64_t *t, int sh, uint64_t va) {
  for (int i = 0; i < (sh == k_ulvl0 ? 256 : 512); i++) {
    uint64_t e = t[i], at = va | (uint64_t) i << sh;
    if (sh > 12) {
      long r = e & 1 ? k_ukin(c, k_va(k_epa(e)), sh - 9, at) : 0;
      if (r) return r;
      continue; }
    if (!(e & 1) && !k_islazy(e)) continue;
    uint64_t *d = k_upte(c, at);
    if (!d) return -ENOMEM;
    if (!(e & 1) || e & k_ushared) { *d = e; continue; }
    if (k_fheld(e) < 65535) {
      if (k_ewr(e)) t[i] = e = k_eclr_w(e) | k_ucow;
      k_fn[k_fof(k_epa(e))]++;
      *d = e;
      continue; }
    uint8_t *to = k_fget(false);
    if (!to) return -ENOMEM;
    memcpy(to, k_va(k_epa(e)), 4096);
    if (k_ex(e)) k_usync(to, 4096);
    uint64_t f = k_ewith(e, k_pa(to));
    *d = e & k_ucow ? k_eset_w(f & ~k_ucow) : f; }
  return 0; }

// sys.c's door: a process here forks and execs
bool k_proc_forks(void) { return true; }

// sys.c's door: pid a copy of m's process, standing in m's call -- its pages shared till
// written, its registers as the call found them (k_ukid) -> 0, or -errno
long k_proc_clone(void *m, long pid) {
  struct k_uctx *p = m;
  void **seat = k_proc_seat(pid);
  if (!seat || !p->f) return -ENOSYS;
  struct k_uctx *c = k_grab(sizeof *c);
  if (!c) return -ENOMEM;
  memset(c, 0, sizeof *c);
  c->pid = pid, c->mnext = p->mnext;
  long r = k_uroot(c);
  if (!r) r = k_ukin(c, p->root, k_ulvl0, 0);
  if (!r && !(c->kst = k_ublk(c, k_kstack))) r = -ENOMEM;
  k_utlb();                                        // p's pages shared now, so p's entries changed
  if (!r && p->sg && !(c->sg = k_ublk(c, sizeof *c->sg))) r = -ENOMEM;   // the child's actions its parent's
  if (r) return k_ufree(c), r;
  if (p->sg) *c->sg = *p->sg, c->sg->pend = 0;
  k_ukid(c, p);
  *seat = c;
  return 0; }
