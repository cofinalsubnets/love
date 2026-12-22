// proc.c -- an rv64 process: the lower half of its own sv39 root, the kernel's upper half
// copied in beside it, U-mode, its ecall through the trap entry (mkvec.l) to k_proc_call. it
// runs a turn at a time from sys.c's pump, ending at a call that must wait, the timer, or the
// end. what every arch shares is uproc.h
#include "../../apps/moon/lib/moonlibc/impl.h"
#include <stdint.h>
#include <stdbool.h>
#include <elf.h>
#include <sys/utsname.h>
#include "asmops.h"
#include "../k.h"

extern void k_kswap(uint64_t *save, uint64_t load), r_uret(void);
extern void k_trap(uint64_t cause, uint64_t epc, uint64_t tval);
extern uintptr_t const k_pie_base, k_pie_data;   // kmain.c, patched in by the transpose

#define k_utop 0x3ffffff000ull             // the stack's top, sv39's lower half's last page
#define k_umbase 0x1000000000ull           // where mmap lays the first mapping
#define k_ulvl0 30                         // the root's shift: sv39's three levels
#define k_uelf EM_RISCV
// a page's entry: valid, readable, the process's, accessed and dirty; RSW's low bit marks the
// kernel's page, lent, its high bit a page a fork shares, written once it is the writer's own
#define k_upage_bits (1ull | 1ull << 1 | 1ull << 4 | 1ull << 6 | 1ull << 7)
#define k_uw (1ull << 2)
#define k_ux (1ull << 3)
#define k_uuser (1ull << 4)
#define k_ushared (1ull << 8)
#define k_ucow (1ull << 9)
#define k_pte_pa(e) (((e) >> 10 & ((1ull << 44) - 1)) << 12)
#define k_pa_pte(p) ((p) >> 12 << 10)
// sstatus as a process enters U: SPIE, FS dirty, SUM (the kernel reads the process's pages)
#define k_ustatus (1ull << 5 | 3ull << 13 | 1ull << 18)

// an entry's bits: a table valid with no R/W/X; a page the process's, read-only and never run
// till made otherwise
#define k_epa(e) k_pte_pa(e)
#define k_ewith(e, pa) (((e) & 1023) | k_pa_pte(pa))
#define k_etab(pa) (k_pa_pte(pa) | 1)
#define k_enew(pa) (k_pa_pte(pa) | k_upage_bits)
#define k_elent(pa, x) (k_pa_pte(pa) | k_upage_bits | k_ushared | ((x) ? k_ux : 0))
#define k_euser(e) ((e) & 1 && (e) & k_uuser)
#define k_ewr(e) ((e) & k_uw)
#define k_eset_w(e) ((e) | k_uw)
#define k_eclr_w(e) ((e) & ~k_uw)
#define k_eset_x(e) ((e) | k_ux)
#define k_ex(e) ((e) & k_ux)

// a process's frame as the trap entry laid it (mkvec.l's r-text): x0..x31 by number, x0's
// slot unused, f0..f31, then fcsr, sepc and sstatus; the machine's pointer sits past it
struct k_rframe { uint64_t x[32], f[32], fcsr, pc, status, pad; };
#define k_sswap 112                        // k_kswap's save under it: ra at 0, sstatus at 104

// one process's machine: the two kernel stacks a turn trades between, then what the kernel
// keeps -- its blocks, freed at the end; its pages are upage.h's.
// why: how its last turn ended; f: the frame of the call it is in
struct k_uctx {
  uint64_t satp, msp, psp, mnext;
  long pid;
  int why, slice;
  uint8_t *kst;
  uint64_t *root;
  void **blk;
  int nblk, cblk;
  struct k_rframe const *f;
  struct k_usigs *sg; };

static uint64_t k_pa(void const *p) { return (uint64_t) (uintptr_t) p - khhdm; }
static uint64_t *k_va(uint64_t pa) { return (uint64_t*) (uintptr_t) (pa + khhdm); }
// the machine whose frame f is: its pointer rides the word past the frame, at the stack's top
static struct k_uctx *k_uof(struct k_rframe const *f) { return *(struct k_uctx *const*) (f + 1); }

// the entries changed: every stale translation goes. inle runs on one hart, so this hart's
// fence is every translation's
static void k_utlb(void) { k_sfence(); }

// n bytes written as data now to run
static void k_usync(void const *p, uint64_t n) { (void) p, (void) n; k_fence_i(); }

// a page's entry for prot: valid and readable always (a leaf needs one of R, W, X), the
// process's unless PROT_NONE, writable and executable as asked; a page the kernel lends keeps
// its mark, and is never written
static uint64_t k_uprot(uint64_t e, long prot) {
  e = (e & ~1023ull) | (e & k_ushared) | (k_upage_bits & ~k_uuser);
  if (prot & (PROT_READ | PROT_WRITE | PROT_EXEC)) e |= k_uuser;
  if (prot & PROT_WRITE) e |= k_uw;
  if (prot & PROT_EXEC) e |= k_ux;
  return e; }

#include "../uproc.h"

// a root of its own: the kernel's upper half, the entries the running root holds there
static long k_uroot(struct k_uctx *c) {
  if (!(c->root = k_ublk(c, 4096))) return -ENOMEM;
  uint64_t const *k = k_va(k_rd_satp() << 12 & ((1ull << 56) - 1));
  for (int i = 256; i < 512; i++) c->root[i] = k[i];
  c->satp = 8ull << 60 | k_pa(c->root) >> 12;
  return 0; }

// the first turn's stacks: the machine's pointer at the top, the frame r_uret srets from
// under it, k_kswap's save under that returning there, interrupts masked as across a swap
static void k_ulay(struct k_uctx *c, struct k_rframe const *f) {
  uint8_t *top = c->kst + k_kstack;
  *(struct k_uctx**) (top - 16) = c;
  memcpy(top - 16 - sizeof *f, f, sizeof *f);
  uint64_t *s = (uint64_t*) (top - 16 - sizeof *f - k_sswap);
  memset(s, 0, k_sswap);
  s[0] = (uint64_t) (uintptr_t) r_uret;
  c->psp = (uint64_t) (uintptr_t) s; }

static void k_ugo(struct k_uctx *c, uint64_t pc, uint64_t sp) {
  struct k_rframe f;
  memset(&f, 0, sizeof f);
  f.status = k_ustatus, f.pc = pc, f.x[2] = sp;
  k_ulay(c, &f); }

// a fork's child: its parent's registers, a0 the call's answer here
static void k_ukid(struct k_uctx *c, struct k_uctx const *p) {
  struct k_rframe f = *p->f;
  f.x[10] = 0;
  k_ulay(c, &f); }

// a handler's frame, linux's: the siginfo, then the ucontext -- the mask, the sigcontext (pc and
// x1..x31, the d registers and fcsr in the q-sized float state)
struct k_usctx { uint64_t r[32]; uint64_t fd[32]; uint32_t fcsr, res[3]; uint8_t q[256]; };
struct k_uucx { uint64_t flags, link; struct k_ustk stk; uint64_t mask; uint8_t unused[120]; uint64_t pad;
                struct k_usctx mc; };
struct k_usframe { struct k_usinfo si; struct k_uucx uc; };

static uint64_t k_usp(struct k_uctx const *c) { return c->f ? c->f->x[2] : 0; }

// a signal to its handler: its frame laid under the stack, f pointed at the handler -> false
// where there is none or no room, and it ends
static bool k_usigto(struct k_uctx *c, struct k_rframe *f, struct k_usinfo const *si) {
  struct k_usigto t;
  int const sig = si->signo;
  if (!k_usigpick(c, sig, f->x[2], &t)) return false;
  uint64_t at = (t.sp - sizeof(struct k_usframe)) & ~15ull;
  if (!k_uokw(c, at, sizeof(struct k_usframe), true)) return k_usigback(c, t.was), false;
  struct k_usframe *u = (struct k_usframe*) (uintptr_t) at;
  memset(u, 0, sizeof *u);
  u->si = *si;
  u->uc.stk = t.stk, u->uc.mask = t.was;
  struct k_usctx *m = &u->uc.mc;
  memcpy(m->r, f->x, sizeof m->r), m->r[0] = f->pc;
  memcpy(m->fd, f->f, sizeof m->fd), m->fcsr = (uint32_t) f->fcsr;
  f->x[10] = (uint64_t) sig, f->x[11] = (uint64_t) (uintptr_t) &u->si, f->x[12] = (uint64_t) (uintptr_t) &u->uc;
  f->x[1] = t.rs ? t.rs : k_utramp_va, f->x[2] = at, f->pc = t.h;
  return true; }

// rt_sigreturn: the frame at the stack laid back into the call's own -> a0 as it was, since the
// return writes the answer there; a frame out of c's memory ends it
static long k_usigret(struct k_uctx *c) {
  struct k_rframe *f = (struct k_rframe*) c->f;
  struct k_usframe const *u = (struct k_usframe const*) (uintptr_t) f->x[2];
  if ((f->x[2] & 15) || !k_uok(c, f->x[2], sizeof *u)) {
    k_proc_call(c->pid, NR_kill, c->pid, SIGSEGV, 0, 0, 0, 0);
    k_uend(c); }
  struct k_usctx const *m = &u->uc.mc;
  memcpy(f->x + 1, m->r + 1, sizeof f->x - 8), f->pc = m->r[0];
  memcpy(f->f, m->fd, sizeof f->f), f->fcsr = m->fcsr;
  k_usigback(c, u->uc.mask);
  return (long) f->x[10]; }

// the next due signal's handler laid over f, as k_usignext picks it -> its signal, 0 none; no
// room for the frame ends the process, as linux's forced SIGSEGV would
static int k_usiglay(struct k_uctx *c, struct k_rframe *f) {
  struct k_usinfo si;
  int s = k_usignext(c, &si);
  if (s && !k_usigto(c, f, &si)) {
    k_proc_call(c->pid, NR_kill, c->pid, SIGSEGV, 0, 0, 0, 0);
    k_uend(c); }
  return s; }

// a call's answer r laid in its frame, R as the call found it -- or, for a call a signal broke
// off (K_RESTART), the call again past the handler under SA_RESTART, else -EINTR -- with a due
// signal's handler laid over it -> what the return writes there
static long k_usigsys(struct k_uctx *c, struct k_rframe *f, long r, uint64_t a0) {
  if (!k_usigdue(c)) return r == K_RESTART ? -EINTR : r;
  struct k_usinfo si;
  int s = k_usignext(c, &si);
  if (r == K_RESTART && c->sg->fl[s] & k_sa_restart) f->pc -= 4, f->x[10] = a0;
  else f->x[10] = (uint64_t) (r == K_RESTART ? -EINTR : r);
  if (!k_usigto(c, f, &si)) {
    k_proc_call(c->pid, NR_kill, c->pid, SIGSEGV, 0, 0, 0, 0);
    k_uend(c); }
  return (long) f->x[10]; }

// a fault in the running process: to its handler, else it ends as linux's signal would
static void k_ufault(struct k_uctx *c, uint64_t cause, struct k_rframe *f) {
  long sig = cause == 2 ? SIGILL : cause == 3 ? SIGTRAP
           : cause == 0 || cause == 4 || cause == 6 ? SIGBUS : SIGSEGV;
  bool mem = cause == 12 || cause == 13 || cause == 15;
  uint64_t addr = mem || cause == 4 || cause == 6 ? k_rd_stval() : f->pc;
  uint64_t const *e = mem && addr < k_utop ? k_uwalk(c, addr) : NULL;
  int code = sig == SIGSEGV ? (e && *e & 1 ? 2 : 1)                          // SEGV_ACCERR, MAPERR
           : sig == SIGBUS ? 1 : sig == SIGILL ? 2 : sig == SIGTRAP ? 1 : 0;
  struct k_usinfo si = { (int32_t) sig, 0, code, 0, addr, {0} };
  if (k_usigto(c, f, &si)) return;
  k_proc_call(c->pid, NR_kill, c->pid, sig, 0, 0, 0, 0);
  k_uend(c); }

// the trap entry's from U, its frame on the process's kernel stack, interrupts masked: an
// interrupt is the kernel's, and a timer's spends the turn; an ecall is a call (a0..a5, a7),
// its answer in a0, past it on return; a page left to its first touch is filled, a store to
// one a fork shares makes it the writer's; anything else a fault
void k_utrap(uint64_t cause, struct k_rframe *f) {
  struct k_uctx *c = k_uof(f);
  if (cause >> 63) {
    k_trap(cause, f->pc, 0);
    if ((cause & 0xff) == 5 && --c->slice <= 0) k_uyield(c, 2);
    if (k_usigdue(c)) k_usiglay(c, f);
    return; }
  if (cause == 8) {
    uint64_t const a0 = f->x[10];
    f->pc += 4;
    c->f = f;
    f->x[10] = (uint64_t) k_usigsys(c, f, k_ucall(c, (long) f->x[17], f->x + 10), a0);
    return; }
  if ((cause == 12 || cause == 13 || cause == 15) && !k_utouch(c, k_rd_stval(), cause == 15)) return;
  k_ufault(c, cause, f); }

// one turn of the machine m (sys.c's pump) -> how it ended: 0 the process is done, 1 a call
// waits, 2 its time ran out. U reads the counters, as on linux
long k_proc_run(void *m) {
  struct k_uctx *c = m;
  uint64_t s0 = k_rd_satp();
  c->slice = k_slice;
  k_wr_scounteren(7);
  k_wr_satp(c->satp);
  k_kswap(&c->msp, c->psp);
  k_wr_satp(s0);
  return c->why; }
