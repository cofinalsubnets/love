// proc.c -- an x64 process: the lower half, ring 3, its syscall through LSTAR (mkvec.l) to
// k_proc_call; the kernel's half shared, supervisor-only. it runs a turn at a time from sys.c's
// pump, ending at a call that must wait, the timer, or the end. what every arch shares is uproc.h
#include "../../apps/moon/lib/moonlibc/impl.h"
#include <stdint.h>
#include <stdbool.h>
#include <elf.h>
#include <sys/utsname.h>
#include "asmops.h"
#include "../kface.h"

extern void k_kswap(uint64_t *save, uint64_t load), k_ufirst(void), k_uforked(void);
extern uintptr_t const k_pie_base, k_pie_data;   // kmain.c, patched in by the transpose
extern uintptr_t const k_pie_door[18];
extern uint64_t k_cpu[4];                  // mkvec.l: [0] the kernel stack, [2] the running process
extern uint8_t k_tss[104];                 // ..and the TSS, rsp0 at 4

#define k_utop 0x7ffffffff000ull           // the stack's top, the lower half's last page
#define k_umbase 0x100000000000ull         // where mmap lays the first mapping
#define k_ulvl0 39                         // the root's shift: four levels
#define k_uelf EM_X86_64
#define k_xw 0xffffff8000000000ull         // k.h's image window: physical P runs at k_xw + P
#define k_ushared (1ull << 9)              // a page-table entry's own bit: the kernel's page, lent
#define k_ucow (1ull << 10)                // ..and the next, a page a fork shares, written once
                                           // it is the writer's own
#define k_upa 0x000ffffffffff000ull        // an entry's frame
#define k_unx (1ull << 63)                 // never run

// an entry's bits: a table present, writable, the process's; a page present and the process's,
// read-only and never run till made otherwise
#define k_epa(e) ((e) & k_upa)
#define k_ewith(e, pa) (((e) & ~k_upa) | (pa))
#define k_etab(pa) ((pa) | 7)
#define k_enew(pa) ((pa) | 5 | k_unx)
#define k_elent(pa, x) ((pa) | 5 | k_ushared | ((x) ? 0 : k_unx))
#define k_euser(e) (((e) & 5) == 5)
#define k_ewr(e) ((e) & 2)
#define k_eset_w(e) ((e) | 2)
#define k_eclr_w(e) ((e) & ~2ull)
#define k_eset_x(e) ((e) & ~k_unx)
#define k_ex(e) (!((e) & k_unx))

// the syscall frame k_syscall_entry lays, lowest first; its float file the 512 bytes under it
struct k_sysf { uint64_t nr, di, si, dx, r10, r8, r9, cx, r11, sp, r15, r14, r13, r12, rbp, rbx; };

// one process's machine: its pc and stack where k_ufirst reads them, a fork's child's frame
// where k_uforked does, the two kernel stacks a turn trades between, then what the kernel
// keeps -- its blocks, freed at the end; its pages are upage.h's.
// why: how its last turn ended; f: the frame of the call it is in
struct k_uctx {
  uint64_t cr3, pc, sp;
  struct k_sysf fr;
  uint64_t msp, psp, mnext;
  long pid;
  int why, slice;
  uint8_t *kst;
  uint64_t *root;
  void **blk;
  int nblk, cblk;
  struct k_sysf const *f;
  struct k_usigs *sg; };

// k_exception's frame (arch.c's struct k_frame), the iret's at its end
struct k_xframe {
  uint64_t r15, r14, r13, r12, r11, r10, r9, r8, rdi, rsi, rdx, rcx, rbx, rax, rbp,
           vector, error, rip, cs, rflags, rsp, ss; };
extern void k_uiret(struct k_xframe const *f, uint8_t const *fx) __attribute__((noreturn));   // mkvec.l

static uint64_t k_pa(void const *p) { return (uint64_t) (uintptr_t) p - khhdm; }
static uint64_t *k_va(uint64_t pa) { return (uint64_t*) (uintptr_t) (pa + khhdm); }

// the page tables changed under the running process: its stale translations go
static void k_utlb(void) { k_wr_cr3(k_rd_cr3()); }

// the kernel's writes into user pages lay no data a cpu runs: x64's caches are coherent
static void k_usync(void const *p, uint64_t n) { (void) p, (void) n; }

// a page's entry for prot: present always, the process's unless PROT_NONE, writable and
// executable as asked; a page the kernel lends keeps its mark, and is never written
static uint64_t k_uprot(uint64_t e, long prot) {
  e = (e & (k_upa | k_ushared)) | 1 | k_unx;
  if (prot & (PROT_READ | PROT_WRITE | PROT_EXEC)) e |= 4;
  if (prot & PROT_WRITE) e |= 2;
  if (prot & PROT_EXEC) e &= ~k_unx;
  return e; }

#include "../uproc.h"

// a root of its own: the kernel's half, the entries the running root holds there
static long k_uroot(struct k_uctx *c) {
  if (!(c->root = k_ublk(c, 4096))) return -ENOMEM;
  uint64_t const *k = k_va(k_rd_cr3() & k_upa);
  for (int i = 256; i < 512; i++) c->root[i] = k[i];
  c->cr3 = k_pa(c->root);
  return 0; }

// the first turn's stack, as k_kswap leaves one: a float file, six registers with c in r12's,
// flags with IF clear, the return to go
static uint64_t *k_ulay(struct k_uctx *c, void (*go)(void)) {
  uint64_t *s = (uint64_t*) (c->kst + k_kstack) - 72;
  memset(s, 0, 576);
  s[67] = (uint64_t) (uintptr_t) c, s[70] = 2, s[71] = (uint64_t) (uintptr_t) go;
  c->psp = (uint64_t) (uintptr_t) s;
  return s; }

// ..to k_ufirst at pc on stack sp, x87 and sse at their reset control words
static void k_ugo(struct k_uctx *c, uint64_t pc, uint64_t sp) {
  uint64_t *s = k_ulay(c, k_ufirst);
  ((uint16_t*) s)[0] = 0x37f, ((uint32_t*) s)[6] = 0x1f80;
  c->pc = pc, c->sp = sp; }

// ..to k_uforked, a fork's child in its parent's call, the float file the parent's
static void k_ukid(struct k_uctx *c, struct k_uctx const *p) {
  c->fr = *p->f;
  memcpy(k_ulay(c, k_uforked), (uint8_t const*) p->f - 512, 512); }

// a handler's frame, linux's: the return, the ucontext (its sigcontext, the mask), the siginfo;
// the float file above it
struct k_usctx { uint64_t r8, r9, r10, r11, r12, r13, r14, r15, rdi, rsi, rbp, rbx, rdx, rax, rcx, rsp,
                 rip, flags, segs, err, trapno, oldmask, cr2, fp, res[8]; };
struct k_uucx { uint64_t flags, link; struct k_ustk stk; struct k_usctx mc; uint64_t mask; };
struct k_usframe { uint64_t ret; struct k_uucx uc; struct k_usinfo si; };
#define k_uflags_user 0x50dd5ull               // CF PF AF ZF SF TF DF OF RF AC: a handler's to set

static uint64_t k_usp(struct k_uctx const *c) { return c->f ? c->f->sp : 0; }

// a signal to its handler: its frame laid under the stack (past the red zone), the iret's
// frame f pointed at the handler, fx the float file it saves -> false where there is none or
// no room, and it ends
static bool k_usigto(struct k_uctx *c, struct k_xframe *f, uint8_t const *fx, struct k_usinfo const *si) {
  struct k_usigto t;
  int const sig = si->signo;
  if (!k_usigpick(c, sig, f->rsp, &t)) return false;
  uint64_t fp = (t.sp - 128 - 512) & ~63ull, at = ((fp - sizeof(struct k_usframe)) & ~15ull) - 8;
  if (!k_uokw(c, at, t.sp - 128 - at, true)) return k_usigback(c, t.was), false;
  memcpy((void*) (uintptr_t) fp, fx, 512);
  struct k_usframe *u = (struct k_usframe*) (uintptr_t) at;
  memset(u, 0, sizeof *u);
  u->ret = t.rs ? t.rs : k_utramp_va;
  u->uc.stk = t.stk, u->uc.mask = t.was;
  struct k_usctx *m = &u->uc.mc;
  m->r8 = f->r8, m->r9 = f->r9, m->r10 = f->r10, m->r11 = f->r11, m->r12 = f->r12, m->r13 = f->r13;
  m->r14 = f->r14, m->r15 = f->r15, m->rdi = f->rdi, m->rsi = f->rsi, m->rbp = f->rbp, m->rbx = f->rbx;
  m->rdx = f->rdx, m->rax = f->rax, m->rcx = f->rcx, m->rsp = f->rsp, m->rip = f->rip, m->flags = f->rflags;
  m->segs = (uint64_t) 0x1b << 48 | 0x23;                                      // cs, gs, fs, ss
  m->err = f->error, m->trapno = f->vector, m->cr2 = f->vector == 14 ? si->addr : 0, m->fp = fp;
  u->si = *si;
  f->rdi = (uint64_t) sig, f->rsi = (uint64_t) (uintptr_t) &u->si, f->rdx = (uint64_t) (uintptr_t) &u->uc;
  f->rax = 0, f->rip = t.h, f->rsp = at, f->rflags &= ~0x40500ull;               // TF DF AC
  return true; }

// the next due signal's handler laid over f, as k_usignext picks it -> its signal, 0 none; no
// room for the frame ends the process, as linux's forced SIGSEGV would
static int k_usiglay(struct k_uctx *c, struct k_xframe *f, uint8_t const *fx) {
  struct k_usinfo si;
  int s = k_usignext(c, &si);
  if (s && !k_usigto(c, f, fx, &si)) {
    k_proc_call(c->pid, NR_kill, c->pid, SIGSEGV, 0, 0, 0, 0);
    k_uend(c); }
  return s; }

// rt_sigreturn: the frame the handler's return left above the stack laid back, by iret since
// sysret would lose rcx and r11 -- a signal due since laid over it first; a frame out of c's
// memory ends it
static long k_usigret(struct k_uctx *c) {
  struct k_usframe const *u = (struct k_usframe const*) (uintptr_t) (c->f->sp - 8);
  struct k_usctx const *m = &u->uc.mc;
  if (!k_uok(c, (uint64_t) (uintptr_t) u, sizeof *u) || !k_uok(c, m->fp, 512)) {
    k_proc_call(c->pid, NR_kill, c->pid, SIGSEGV, 0, 0, 0, 0);
    k_uend(c); }
  static uint8_t fx[512] __attribute__((aligned(16)));    // one cpu, IF masked: one at a time
  uint32_t mm = *(uint32_t const*) ((uint8_t const*) c->f - 512 + 28);   // MXCSR_MASK, as saved
  memcpy(fx, (void const*) (uintptr_t) m->fp, 512);
  *(uint32_t*) (fx + 24) &= mm ? mm : 0xffbf;
  struct k_xframe r = {
    m->r15, m->r14, m->r13, m->r12, m->r11, m->r10, m->r9, m->r8, m->rdi, m->rsi, m->rdx, m->rcx,
    m->rbx, m->rax, m->rbp, 0, 0, m->rip, 0x23, (m->flags & k_uflags_user) | 0x202, m->rsp, 0x1b };
  k_usigback(c, u->uc.mask);
  k_usiglay(c, &r, fx);
  k_uiret(&r, fx); }

// a call's return with a signal due: the sysret's frame made an iret's, rax the answer -- or,
// for a call a signal broke off (K_RESTART), the call again past the handler under SA_RESTART,
// else -EINTR -- and the handler's frame laid over it
static long k_usigsys(struct k_uctx *c, struct k_sysf *f, long r) {
  if (!k_usigdue(c)) return r == K_RESTART ? -EINTR : r;
  uint8_t const *fx = (uint8_t const*) f - 512;
  struct k_xframe x = {
    f->r15, f->r14, f->r13, f->r12, f->r11, f->r10, f->r9, f->r8, f->di, f->si, f->dx, f->cx,
    f->rbx, (uint64_t) r, f->rbp, 0, 0, f->cx, 0x23, (f->r11 & k_uflags_user) | 0x202, f->sp, 0x1b };
  struct k_usinfo si;
  int s = k_usignext(c, &si);
  if (r == K_RESTART && c->sg->fl[s] & k_sa_restart) x.rip -= 2, x.rax = f->nr;   // syscall is 2 bytes
  else if (r == K_RESTART) x.rax = (uint64_t) -EINTR;
  if (!k_usigto(c, &x, fx, &si)) {
    k_proc_call(c->pid, NR_kill, c->pid, SIGSEGV, 0, 0, 0, 0);
    k_uend(c); }
  k_uiret(&x, fx); }

// a call from the running process (k_syscall_entry, IF masked) -> its answer
long k_syscall(struct k_sysf *f) {
  struct k_uctx *c = (struct k_uctx*) (uintptr_t) k_cpu[2];
  uint64_t const x[6] = { f->di, f->si, f->dx, f->r10, f->r8, f->r9 };
  c->f = f;
  return k_usigsys(c, f, k_ucall(c, (long) f->nr, x)); }

// a tick in the running process (timer_isr, its frame k_exception's): its turn spent, the
// machine goes back; a signal due when it comes back runs its handler
void k_proc_tick(struct k_xframe *f) {
  struct k_uctx *c = (struct k_uctx*) (uintptr_t) k_cpu[2];
  if (c && --c->slice <= 0) k_uyield(c, 2);
  if (c && k_usigdue(c)) k_usiglay(c, f, (uint8_t const*) f - 512); }

// a fault in the running process (k_exception, from ring 3): a page left to its first touch
// is filled, a write to one a fork shares (#PF, W) makes it the writer's; any other ends it
// as linux's signal would
void k_proc_fault(struct k_xframe *f) {
  struct k_uctx *c = (struct k_uctx*) (uintptr_t) k_cpu[2];
  uint64_t const vector = f->vector, error = f->error, cr2 = vector == 14 ? k_rd_cr2() : f->rip;
  if (vector == 14 && error & 4 && !k_utouch(c, cr2, error & 2)) return;
  long sig = vector == 6 ? SIGILL : vector == 0 || vector == 16 || vector == 19 ? SIGFPE
           : vector == 3 ? SIGTRAP : SIGSEGV;
  int code = vector == 14 ? (error & 1 ? 2 : 1) : sig == SIGILL ? 2 : sig == SIGTRAP ? 1 : 0;   // SEGV_ACCERR/MAPERR, ILL_ILLOPN, TRAP_BRKPT
  struct k_usinfo si = { (int32_t) sig, 0, code, 0, cr2, {0} };
  if (k_usigto(c, f, (uint8_t const*) f - 512, &si)) return;
  k_proc_call(c->pid, NR_kill, c->pid, sig, 0, 0, 0, 0);
  k_uend(c); }

// one turn of the machine m (sys.c's pump) -> how it ended: 0 the process is done, 1 a call
// waits, 2 its time ran out
long k_proc_run(void *m) {
  struct k_uctx *c = m;
  uint64_t ks = (uint64_t) (uintptr_t) (c->kst + k_kstack), kcr3 = k_rd_cr3();
  k_cpu[0] = ks, k_cpu[2] = (uint64_t) (uintptr_t) c;
  memcpy(k_tss + 4, &ks, 8);
  c->slice = k_slice;
  k_wr_cr3(c->cr3);
  k_kswap(&c->msp, c->psp);
  k_wr_cr3(kcr3);
  k_cpu[2] = 0;
  return c->why; }
