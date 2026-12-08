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
// keeps -- its blocks, freed at the end, and its mappings (ushare.h), freed when they go.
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
  int nblk, cblk, nmm, cmm;
  struct k_umm *mm;
  struct k_sysf const *f; };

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

// a call from the running process (k_syscall_entry, IF masked) -> its answer
long k_syscall(struct k_sysf *f) {
  struct k_uctx *c = (struct k_uctx*) (uintptr_t) k_cpu[2];
  uint64_t const x[6] = { f->di, f->si, f->dx, f->r10, f->r8, f->r9 };
  c->f = f;
  return k_ucall(c, (long) f->nr, x); }

// a tick in the running process (timer_isr): its turn spent, the machine goes back
void k_proc_tick(void) {
  struct k_uctx *c = (struct k_uctx*) (uintptr_t) k_cpu[2];
  if (c && --c->slice <= 0) k_uyield(c, 2); }

// a fault in the running process (k_exception, from ring 3): a write to a present page a fork
// shares (#PF, P W U) makes it the writer's; any other ends it as linux's signal would
void k_proc_fault(uint64_t vector, uint64_t error) {
  struct k_uctx *c = (struct k_uctx*) (uintptr_t) k_cpu[2];
  if (vector == 14 && (error & 7) == 7 && !k_ubreak(c, k_rd_cr2())) return;
  long sig = vector == 6 ? SIGILL : vector == 0 || vector == 16 || vector == 19 ? SIGFPE
           : vector == 3 ? SIGTRAP : SIGSEGV;
  k_proc_call(c->pid, NR_kill, 0, sig, 0, 0, 0, 0);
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
