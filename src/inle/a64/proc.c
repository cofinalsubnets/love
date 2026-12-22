// proc.c -- an a64 process: the lower half under TTBR0, EL0, its svc through the vectors
// (mkvec.l) to k_proc_call; the kernel's half is TTBR1's, never touched. it runs a turn at a
// time from sys.c's pump, ending at a call that must wait, the timer, or the end. what every
// arch shares is uproc.h
#include "../../apps/moon/lib/moonlibc/impl.h"
#include <stdint.h>
#include <stdbool.h>
#include <elf.h>
#include <sys/utsname.h>
#include "asmops.h"
#include "../k.h"

extern void k_kswap(uint64_t *save, uint64_t load), a_uret(void);
extern uintptr_t const k_pie_base, k_pie_data;   // kmain.c, patched in by the transpose

#define k_utop 0x7ffffffff000ull           // the stack's top, the lower half's last page
#define k_umbase 0x100000000000ull         // where mmap lays the first mapping
#define k_ulvl0 39                         // the root's shift: four levels
#define k_uelf EM_AARCH64
#define k_ushared (1ull << 55)             // a descriptor's software bit: the kernel's page, lent
#define k_ucow (1ull << 56)                // ..and the next, a page a fork shares, written once
                                           // it is the writer's own
#define k_upa 0x0000fffffffff000ull        // a descriptor's frame
// a page's descriptor: valid page, AF, inner shareable, MAIR's write-back slot, EL1 never runs it
#define k_upage_bits (3ull | 1ull << 10 | 3ull << 8 | 1ull << 2 | 1ull << 53)
#define k_uel0 (1ull << 6)                 // AP[1]: EL0 reaches it
#define k_uro (1ull << 7)                  // AP[2]: read-only
#define k_uxn (1ull << 54)                 // EL0 never runs it

// a descriptor's bits: a table valid; a page EL0's, read-only and never run till made otherwise
#define k_epa(e) ((e) & k_upa)
#define k_ewith(e, pa) (((e) & ~k_upa) | (pa))
#define k_etab(pa) ((pa) | 3)
#define k_enew(pa) ((pa) | k_upage_bits | k_uel0 | k_uro | k_uxn)
#define k_elent(pa, x) ((pa) | k_upage_bits | k_uel0 | k_uro | k_ushared | ((x) ? 0 : k_uxn))
#define k_euser(e) ((e) & 1 && (e) & k_uel0)
#define k_ewr(e) (!((e) & k_uro))
#define k_eset_w(e) ((e) & ~k_uro)
#define k_eclr_w(e) ((e) | k_uro)
#define k_eset_x(e) ((e) & ~k_uxn)
#define k_ex(e) (!((e) & k_uxn))

// a process's frame as its exception laid it, mkvec.l's a-text, lowest first
struct k_aframe { uint64_t x[31], sp, pc, pstate, tp, pad; uint8_t q[512]; uint64_t fpsr, fpcr; };
#define k_sswap 176                        // k_kswap's save under it: lr at 88, daif at 160

// one process's machine: the two kernel stacks a turn trades between, then what the kernel
// keeps -- its blocks, freed at the end; its pages are upage.h's.
// why: how its last turn ended; f: the frame of the call it is in
struct k_uctx {
  uint64_t ttbr0, msp, psp, mnext;
  long pid;
  int why, slice;
  uint8_t *kst;
  uint64_t *root;
  void **blk;
  int nblk, cblk;
  struct k_aframe const *f;
  struct k_usigs *sg; };

static uint64_t k_pa(void const *p) { return (uint64_t) (uintptr_t) p - khhdm; }
static uint64_t *k_va(uint64_t pa) { return (uint64_t*) (uintptr_t) (pa + khhdm); }
static struct k_uctx *k_ucur(void) { return (struct k_uctx*) (uintptr_t) k_rd_tpidr_el1(); }

// the descriptors changed: every stale translation goes. inle runs on one core, so this
// core's tlbi is every translation's
static void k_utlb(void) { k_tlbi_all(); }

// n bytes written as data now to run: cleaned to the point of unification, line by line
static void k_usync(void const *p, uint64_t n) {
  uint64_t ln = 4ull << (k_rd_ctr_el0() >> 16 & 15);
  for (uintptr_t a = (uintptr_t) p & ~(ln - 1); a < (uintptr_t) p + n; a += ln) k_dc_cvau(a);
  k_ic_iallu(); }

// a page's descriptor for prot: valid always, the process's unless PROT_NONE, writable and
// executable as asked; a page the kernel lends keeps its mark, and is never written
static uint64_t k_uprot(uint64_t e, long prot) {
  e = (e & (k_upa | k_ushared)) | k_upage_bits | k_uro | k_uxn;
  if (prot & (PROT_READ | PROT_WRITE | PROT_EXEC)) e |= k_uel0;
  if (prot & PROT_WRITE) e &= ~k_uro;
  if (prot & PROT_EXEC) e &= ~k_uxn;
  return e; }

#include "../uproc.h"

// a root of its own; a firmware's guest keeps its TTBR0, and runs none
static long k_uroot(struct k_uctx *c) {
  if (kboot.efi_st) return -ENOSYS;
  if (!(c->root = k_ublk(c, 4096))) return -ENOMEM;
  c->ttbr0 = k_pa(c->root);
  return 0; }

// the first turn's stacks: the frame a_uret erets from at the top, k_kswap's save under it
// returning there, its interrupts masked as the kernel's are across a swap
static void k_ulay(struct k_uctx *c, struct k_aframe const *f) {
  uint8_t *top = c->kst + k_kstack;
  memcpy(top - sizeof *f, f, sizeof *f);
  uint64_t *s = (uint64_t*) (top - sizeof *f - k_sswap);
  memset(s, 0, k_sswap);
  s[11] = (uint64_t) (uintptr_t) a_uret, s[20] = 0x3c0;
  c->psp = (uint64_t) (uintptr_t) s; }

static void k_ugo(struct k_uctx *c, uint64_t pc, uint64_t sp) {
  struct k_aframe f;
  memset(&f, 0, sizeof f);
  f.pc = pc, f.sp = sp;
  k_ulay(c, &f); }

// a fork's child: its parent's registers, x0 the call's answer here
static void k_ukid(struct k_uctx *c, struct k_uctx const *p) {
  struct k_aframe f = *p->f;
  f.x[0] = 0;
  k_ulay(c, &f); }

// a call from the running process (a_usync, interrupts masked) -> its answer
// a handler's frame, linux's: the siginfo, the ucontext (the mask, then the sigcontext with its
// fpsimd record in the reserved space), and a frame record for a backtrace
struct k_usctx { uint64_t fault, x[31], sp, pc, pstate, pad; uint8_t res[4096]; };
struct k_uucx { uint64_t flags, link; struct k_ustk stk; uint64_t mask; uint8_t unused[120]; uint64_t pad;
                struct k_usctx mc; };
struct k_usframe { struct k_usinfo si; struct k_uucx uc; uint64_t fp, lr; };
struct k_ufpsimd { uint32_t magic, size, fpsr, fpcr; uint8_t v[512]; };
#define k_unzcv 0xf0000000ull                 // the flags a handler's return may set

static uint64_t k_usp(struct k_uctx const *c) { return c->f ? c->f->sp : 0; }

// a signal to its handler: its frame laid under the stack, f pointed at the handler -> false
// where there is none or no room, and it ends
static bool k_usigto(struct k_uctx *c, struct k_aframe *f, struct k_usinfo const *si) {
  struct k_usigto t;
  int const sig = si->signo;
  uint64_t const addr = si->addr;
  if (!k_usigpick(c, sig, f->sp, &t)) return false;
  uint64_t at = (t.sp - sizeof(struct k_usframe)) & ~15ull;
  if (!k_uokw(c, at, sizeof(struct k_usframe), true)) return k_usigback(c, t.was), false;
  struct k_usframe *u = (struct k_usframe*) (uintptr_t) at;
  memset(u, 0, sizeof *u);
  u->si = *si;
  u->uc.stk = t.stk, u->uc.mask = t.was;
  struct k_usctx *m = &u->uc.mc;
  m->fault = addr, m->sp = f->sp, m->pc = f->pc, m->pstate = f->pstate;
  memcpy(m->x, f->x, sizeof m->x);
  struct k_ufpsimd *v = (struct k_ufpsimd*) m->res;
  v->magic = 0x46508001, v->size = sizeof *v, v->fpsr = (uint32_t) f->fpsr, v->fpcr = (uint32_t) f->fpcr;
  memcpy(v->v, f->q, sizeof v->v);
  u->fp = f->x[29], u->lr = f->x[30];
  f->x[0] = (uint64_t) sig, f->x[1] = (uint64_t) (uintptr_t) &u->si, f->x[2] = (uint64_t) (uintptr_t) &u->uc;
  f->x[29] = (uint64_t) (uintptr_t) &u->fp, f->x[30] = t.rs ? t.rs : k_utramp_va;
  f->sp = at, f->pc = t.h;
  return true; }

// rt_sigreturn: the frame at the stack laid back into the call's own -> x0 as it was, since the
// return writes the answer there; a frame out of c's memory ends it
static long k_usigret(struct k_uctx *c) {
  struct k_aframe *f = (struct k_aframe*) c->f;
  struct k_usframe const *u = (struct k_usframe const*) (uintptr_t) f->sp;
  struct k_ufpsimd const *v = (struct k_ufpsimd const*) u->uc.mc.res;
  if ((f->sp & 15) || !k_uok(c, f->sp, sizeof *u) || v->magic != 0x46508001) {
    k_proc_call(c->pid, NR_kill, c->pid, SIGSEGV, 0, 0, 0, 0);
    k_uend(c); }
  struct k_usctx const *m = &u->uc.mc;
  memcpy(f->x, m->x, sizeof f->x);
  f->sp = m->sp, f->pc = m->pc, f->pstate = (f->pstate & ~k_unzcv) | (m->pstate & k_unzcv);
  memcpy(f->q, v->v, sizeof f->q);
  f->fpsr = v->fpsr, f->fpcr = v->fpcr;
  k_usigback(c, u->uc.mask);
  return (long) f->x[0]; }

// the next due signal's handler laid over f, as k_usignext picks it -> its signal, 0 none; no
// room for the frame ends the process, as linux's forced SIGSEGV would
static int k_usiglay(struct k_uctx *c, struct k_aframe *f) {
  struct k_usinfo si;
  int s = k_usignext(c, &si);
  if (s && !k_usigto(c, f, &si)) {
    k_proc_call(c->pid, NR_kill, c->pid, SIGSEGV, 0, 0, 0, 0);
    k_uend(c); }
  return s; }

// a call's answer r laid in its frame, R as the call found it -- or, for a call a signal broke
// off (K_RESTART), the call again past the handler under SA_RESTART, else -EINTR -- with a due
// signal's handler laid over it -> what the return writes there
static long k_usigsys(struct k_uctx *c, struct k_aframe *f, long r, uint64_t x0) {
  if (!k_usigdue(c)) return r == K_RESTART ? -EINTR : r;
  struct k_usinfo si;
  int s = k_usignext(c, &si);
  if (r == K_RESTART && c->sg->fl[s] & k_sa_restart) f->pc -= 4, f->x[0] = x0;
  else f->x[0] = (uint64_t) (r == K_RESTART ? -EINTR : r);
  if (!k_usigto(c, f, &si)) {
    k_proc_call(c->pid, NR_kill, c->pid, SIGSEGV, 0, 0, 0, 0);
    k_uend(c); }
  return (long) f->x[0]; }

long k_syscall(struct k_aframe *f) {
  struct k_uctx *c = k_ucur();
  uint64_t const x0 = f->x[0];
  c->f = f;
  return k_usigsys(c, f, k_ucall(c, (long) f->x[8], f->x), x0); }

// a tick in the running process (a_uirq, its frame f): its turn spent, the machine goes back;
// a signal due when it comes back runs its handler
void k_proc_tick(struct k_aframe *f) {
  struct k_uctx *c = k_ucur();
  if (c && --c->slice <= 0) k_uyield(c, 2);
  if (c && k_usigdue(c)) k_usiglay(c, f); }

// an ID register's value, by its CRm and op2, as EL1 reads it; one this kernel does not read is 0
static uint64_t k_uidreg(uint32_t k) {
  uint64_t v = 0;
  switch (k) {
   case 0x20: asm volatile ("mrs %0, id_aa64pfr0_el1" : "=r"(v)); break;
   case 0x21: asm volatile ("mrs %0, id_aa64pfr1_el1" : "=r"(v)); break;
   case 0x28: asm volatile ("mrs %0, id_aa64dfr0_el1" : "=r"(v)); break;
   case 0x30: asm volatile ("mrs %0, id_aa64isar0_el1" : "=r"(v)); break;
   case 0x31: asm volatile ("mrs %0, id_aa64isar1_el1" : "=r"(v)); break;
   case 0x38: asm volatile ("mrs %0, id_aa64mmfr0_el1" : "=r"(v)); break;
   case 0x39: asm volatile ("mrs %0, id_aa64mmfr1_el1" : "=r"(v)); break; }
  return v; }

// a fault in the running process (a_ufault, from EL0): an mrs of an ID register answers as
// linux's does, the process going on past it; a page left to its first touch (a translation
// fault) is filled, a write to one a fork shares (a permission fault, WnR) makes it the
// writer's; any other ends it as linux's signal would
void k_proc_fault(uint64_t esr, struct k_aframe *f) {
  struct k_uctx *c = k_ucur();
  uint64_t ec = esr >> 26;
  if ((ec == 0x24 || ec == 0x20) && ((esr & 0x3c) == 0x04 || (esr & 0x3c) == 0x0c)
      && !k_utouch(c, k_rd_far_el1(), ec == 0x24 && esr >> 6 & 1)) return;
  uint32_t ins = (ec == 0 || ec == 0x18) && k_uok(c, f->pc, 4) ? *(uint32_t const*) (uintptr_t) f->pc : 0;
  if ((ins & 0xfff00000) == 0xd5300000 && (ins >> 12 & 0xff) == 0x80   // mrs, op0 3, op1 0, CRn 0
      && (ins >> 8 & 15) >= 4 && (ins >> 8 & 15) <= 7) {
    if ((ins & 31) != 31) f->x[ins & 31] = k_uidreg(ins >> 5 & 0x7f);
    f->pc += 4;
    return; }
  long sig = ec == 0 || ec == 0x0e ? SIGILL : ec == 0x2c ? SIGFPE
           : ec == 0x3c ? SIGTRAP : ec == 0x22 || ec == 0x26 ? SIGBUS : SIGSEGV;
  bool mem = ec == 0x24 || ec == 0x20;
  uint64_t addr = mem ? k_rd_far_el1() : f->pc;
  int code = sig == SIGSEGV ? (mem && (esr & 0x3c) == 0x0c ? 2 : 1) : sig == SIGBUS ? 1 : sig == SIGILL ? 2 : sig == SIGTRAP ? 1 : 0;
  struct k_usinfo si = { (int32_t) sig, 0, code, 0, addr, {0} };
  if (k_usigto(c, f, &si)) return;
  k_proc_call(c->pid, NR_kill, c->pid, sig, 0, 0, 0, 0);
  k_uend(c); }

// one turn of the machine m (sys.c's pump) -> how it ended: 0 the process is done, 1 a call
// waits, 2 its time ran out
long k_proc_run(void *m) {
  struct k_uctx *c = m;
  uint64_t t0 = k_rd_ttbr0_el1();
  k_wr_tpidr_el1((uint64_t) (uintptr_t) c);
  c->slice = k_slice;
  k_wr_ttbr0_el1(c->ttbr0);
  k_kswap(&c->msp, c->psp);
  k_wr_ttbr0_el1(t0);
  k_wr_tpidr_el1(0);
  return c->why; }
