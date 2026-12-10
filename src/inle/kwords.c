// src/inle/kwords.c -- the kernel's own love words (knifs): the disk, fetch, kexec, the virt
// doors, processes, the paper and keys, gpio, exit; and their table
#include "kmain.h"
#include "quay.h"
#include "asmops.h"                    // the privileged instructions, both spellings
#include <errno.h>      // the E numbers only: no errno variable down here
// (getpid _): the main task reads 0
love_klvm(lvm_getpid) {
  Sp[0] = putcharm(k_cur_pid(g));
  love_musttail return Next(1); }

// the disks, fat.l's block door: virtio's over blk.c first, then nvme's (x64/nvme.c), then the
// firmware's whole media (a guest of the firmware). DMA rides a love string's own bytes: nothing allocates between post
// and completion, so the collector cannot move them. d is a disk's number, () the first
// (disk d)           -> its sector count, 0 when there is no disk d.
// (disk-read d l n)  -> a string of n*512 bytes off sector l | ().
// (disk-write d l s) -> the sectors written | () (s must be whole sectors).
void k_blk_init(void *dma);
uint64_t k_blk_sectors(void);
int k_blk_rw(uint64_t lba, uint32_t n, void *buf, int wr);
__attribute__((weak)) void k_nvme_init(void *dma) { (void) dma; }
__attribute__((weak)) uint64_t k_nvme_sectors(void) { return 0; }
__attribute__((weak)) int k_nvme_rw(uint64_t lba, uint32_t n, void *buf, int wr) {
  return (void) lba, (void) n, (void) buf, (void) wr, -1; }
__attribute__((weak)) void k_efi_disk_init(void) {}
__attribute__((weak)) uint64_t k_efi_disk_sectors(uint32_t d) { return (void) d, 0; }
__attribute__((weak)) int k_efi_disk_rw(uint32_t d, uint64_t lba, uint32_t n, void *buf, int wr) {
  return (void) d, (void) lba, (void) n, (void) buf, (void) wr, -1; }

// a disk's number off a word: () the first, a non-number past every disk
static uint32_t k_disk_no(word w) {
  if (w == ZeroPoint) return 0;
  intptr_t d = (w & 1) ? getcharm(w) : -1;
  return d >= 0 && d < 1 << 16 ? (uint32_t) d : UINT32_MAX; }
static uint64_t k_disk_sectors(uint32_t d) {
  if (k_blk_sectors()) { if (!d) return k_blk_sectors(); d--; }
  if (k_nvme_sectors()) { if (!d) return k_nvme_sectors(); d--; }
  return k_efi_disk_sectors(d); }
static int k_disk_rw(uint32_t d, uint64_t lba, uint32_t n, void *buf, int wr) {
  if (k_blk_sectors()) { if (!d) return k_blk_rw(lba, n, buf, wr); d--; }
  if (k_nvme_sectors()) { if (!d) return k_nvme_rw(lba, n, buf, wr); d--; }
  return k_efi_disk_rw(d, lba, n, buf, wr); }

static lvm(lvm_disk) {
  Sp[0] = putcharm((intptr_t) k_disk_sectors(k_disk_no(Sp[0])));
  love_musttail return Next(1); }

static lvm(lvm_disk_read) {
  word lw = Sp[1], nw = Sp[2];
  uint32_t d = k_disk_no(Sp[0]);
  intptr_t lba = (lw & 1) ? getcharm(lw) : -1,
           n   = (nw & 1) ? getcharm(nw) : -1;
  if (lba < 0 || n <= 0 || n > 1 << 24) love_musttail return Answerp(2, ZeroPoint);
  uintptr_t const req = str_width((uintptr_t) n * 512);
  Have(req);
  struct str *o = ini_str(str(Hp), (uintptr_t) n * 512);
  Hp += req;
  word const r = k_disk_rw(d, (uint64_t) lba, (uint32_t) n, txt(o), 0) < 0 ? ZeroPoint : word(o);
  love_musttail return Answerp(2, r); }

love_noinline static word k_disk_write(word dw, word lw, word sw) {
 intptr_t lba = (lw & 1) ? getcharm(lw) : -1;
 if (lba < 0 || !strp(sw)) return ZeroPoint;
 struct str *s = (struct str*) sw;
 if (!s->len || s->len % 512) return ZeroPoint;
 if (k_disk_rw(k_disk_no(dw), (uint64_t) lba, (uint32_t) (s->len / 512), s->bytes, 1) < 0)
  return ZeroPoint;
 return putcharm((intptr_t) (s->len / 512)); }

static lvm(lvm_disk_write) {
  Sp[2] = k_disk_write(Sp[0], Sp[1], Sp[2]);
  love_musttail return Nextp(1, 2); }

// (fetch url path): url laid as the ramfs file at path where a seat has a network (wasm),
// 0 | -errno
__attribute__((weak)) long k_fetch(char const *url, uintptr_t un, char const *path, uintptr_t pn) {
  return (void) url, (void) un, (void) path, (void) pn, -ENOSYS; }
love_noinline static word k_lvm_fetch(word uw, word pw) {
  if (!strp(uw) || !strp(pw)) return ZeroPoint;
  struct str *u = (struct str*) uw, *p = (struct str*) pw;
  return putcharm((intptr_t) k_fetch(u->bytes, u->len, p->bytes, p->len)); }
static lvm(lvm_fetch) {
  Sp[1] = k_lvm_fetch(Sp[0], Sp[1]);
  love_musttail return Nextp(1, 1); }

// (kexec path cmd): boot the ramfs module at path with cmd, in place of this one (wasm only);
// answers -errno on refusal
__attribute__((weak)) long k_kexec(char const *p, uintptr_t pn, char const *cmd, uintptr_t cn) {
  return (void) p, (void) pn, (void) cmd, (void) cn, -ENOSYS; }
love_noinline static word k_lvm_kexec(word pw, word cw) {
  if (!strp(pw) || !strp(cw)) return ZeroPoint;
  struct str *p = (struct str*) pw, *c = (struct str*) cw;
  return putcharm((intptr_t) k_kexec(p->bytes, p->len, c->bytes, c->len)); }
static lvm(lvm_kexec) {
  Sp[1] = k_lvm_kexec(Sp[0], Sp[1]);
  love_musttail return Nextp(1, 1); }
// (kexec-initrd path cmd rd): the same, with the bytes rd as the kernel's initrd (a guest of
// the firmware: linux's stub reads them off its initrd device path)
__attribute__((weak)) long k_kexec_initrd(char const *p, uintptr_t pn, char const *cmd, uintptr_t cn,
                                          void const *rd, uintptr_t rn) {
  return (void) p, (void) pn, (void) cmd, (void) cn, (void) rd, (void) rn, -ENOSYS; }
love_noinline static word k_lvm_kexec_initrd(word pw, word cw, word rw) {
  if (!strp(pw) || !strp(cw) || !strp(rw)) return ZeroPoint;
  struct str *p = (struct str*) pw, *c = (struct str*) cw, *r = (struct str*) rw;
  return putcharm((intptr_t) k_kexec_initrd(p->bytes, p->len, c->bytes, c->len, r->bytes, r->len)); }
static lvm(lvm_kexec_initrd) {
  Sp[2] = k_lvm_kexec_initrd(Sp[0], Sp[1], Sp[2]);
  love_musttail return Nextp(1, 2); }

// (kexec-image img cmd rd): the image's own bytes started, rd () for no initrd (a guest of the
// firmware). img may be [bytes guid path]: the bytes read off the GPT partition whose unique
// GUID is guid's 16 bytes, at path there, which the image is told it came from
__attribute__((weak)) long k_kexec_image(void const *img, uintptr_t in, uint8_t const *g, char const *fp,
                                         uintptr_t fpn, char const *cmd, uintptr_t cn,
                                         void const *rd, uintptr_t rn) {
  return (void) img, (void) in, (void) g, (void) fp, (void) fpn, (void) cmd, (void) cn, (void) rd,
         (void) rn, -ENOSYS; }
love_noinline static word k_lvm_kexec_image(word iw, word cw, word rw) {
  word gw = ZeroPoint, fw = ZeroPoint;
  if (chainp(iw)) {
    if (!chainp(B(iw)) || !chainp(BB(iw))) return ZeroPoint;
    gw = AB(iw), fw = A(BB(iw)), iw = A(iw);
    if (!strp(gw) || len(gw) != 16 || !strp(fw)) return ZeroPoint; }
  if (!strp(iw) || !strp(cw) || (rw != ZeroPoint && !strp(rw))) return ZeroPoint;
  struct str *i = (struct str*) iw, *c = (struct str*) cw, *r = rw == ZeroPoint ? 0 : (struct str*) rw;
  return putcharm((intptr_t) k_kexec_image(i->bytes, i->len,
                                           gw == ZeroPoint ? 0 : (uint8_t const*) txt(gw),
                                           fw == ZeroPoint ? 0 : txt(fw), fw == ZeroPoint ? 0 : len(fw),
                                           c->bytes, c->len, r ? r->bytes : 0, r ? r->len : 0)); }
static lvm(lvm_kexec_image) {
  Sp[2] = k_lvm_kexec_image(Sp[0], Sp[1], Sp[2]);
  love_musttail return Nextp(1, 2); }

// (efi-read path): a file off the volume the firmware booted us from, by its own reader (a
// guest of the firmware) -> the bytes | ()
__attribute__((weak)) long k_efi_open(char const *p, uintptr_t pn, void **fh) {
  return (void) p, (void) pn, (void) fh, -ENOSYS; }
__attribute__((weak)) long k_efi_read(void *fh, void *buf, uintptr_t n) {
  return (void) fh, (void) buf, (void) n, -ENOSYS; }
love_noinline static struct g *k_efi_readp(struct g *g) {
  word pw = g->sp[0];
  void *fh = 0;
  long n = strp(pw) ? k_efi_open(((struct str*) pw)->bytes, ((struct str*) pw)->len, &fh) : -EINVAL;
  if (n < 0) return g->sp[0] = ZeroPoint, g;
  if (!ok(g = str0(g, (uintptr_t) n))) return k_efi_read(fh, 0, 0), g;   // OOM: closed, the wrapper raises
  if (k_efi_read(fh, txt(g->sp[0]), (uintptr_t) n) < 0) g->sp[0] = ZeroPoint;
  return g->sp[1] = g->sp[0], g->sp += 1, g; }
static lvm(lvm_efi_read) {
 LvmCall(g, k_efi_readp) }

// the clock the firmware left, raised where the arch can (x64/arch.c), and (cpu-clock ()) as it runs:
// (mhz found asked nominal), the three ratios of 100 MHz, asked 0 where untouched | ()
__attribute__((weak)) void k_cpu_fast(void) { }
__attribute__((weak)) long k_cpu_state(uint32_t out[4]) { return (void) out, -1; }
love_noinline static struct g *k_cpup(struct g *g) {
  uint32_t v[4];
  if (k_cpu_state(v) < 0) return g->sp[0] = ZeroPoint, g;
  if (!ok(g = have(g, 4 * Width(struct chain)))) return g;
  word l = ZeroPoint;
  for (int i = 3; i >= 0; i--)
    l = word(ini_chain((struct chain*) bump(g, Width(struct chain)), putcharm((intptr_t) v[i]), l));
  return g->sp[0] = l, g; }
static lvm(lvm_cpu) {
 LvmCall(g, k_cpup) }

// the svm spike (x64/svm.c): (svm ()) the capability, (svm-run ()) one guest -> (exitcode rax rip) | ()
#if defined(__x86_64__)

static lvm(lvm_svm) {
  Sp[0] = k_svm_ok() ? putcharm(1) : ZeroPoint;
  love_musttail return Next(1); }

love_noinline static struct g *k_svm_run(struct g *g) {
  uint64_t code = 0, rax = 0, rip = 0;
  if (!k_svm_ok()) return g->sp[0] = ZeroPoint, g;
  // the pages ride a string's bytes, as blk.c's: nothing allocates before the vmrun
  if (!ok(g = str0(g, k_svm_need()))) return g;      // OOM: the wrapper raises
  if (k_svm_spike(txt(g->sp[0]), &code, &rax, &rip) < 0)
    return g->sp[1] = ZeroPoint, g->sp += 1, g;
  if (!ok(g = have(g, 3 * Width(struct chain)))) return g;
  struct chain *c = ini_chain((struct chain*) bump(g, Width(struct chain)),
                                 putcharm((intptr_t) rip), ZeroPoint);
  c = ini_chain((struct chain*) bump(g, Width(struct chain)),
                putcharm((intptr_t) rax), word(c));
  c = ini_chain((struct chain*) bump(g, Width(struct chain)),
                putcharm((intptr_t) code), word(c));
  return g->sp[1] = word(c), g->sp += 1, g; }

static lvm(lvm_svm_run) {
  LvmCall(g, k_svm_run) }

// x64/vmx.c's twin: a fourth number, the VM-instruction error, all a refused entry can say

static lvm(lvm_vmx) {
  Sp[0] = k_vmx_ok() ? putcharm(1) : ZeroPoint;
  love_musttail return Next(1); }

love_noinline static struct g *k_vmx_run(struct g *g) {
  uint64_t reason = 0, rax = 0, rip = 0, err = 0;
  if (!k_vmx_ok()) return g->sp[0] = ZeroPoint, g;
  if (!ok(g = str0(g, k_vmx_need()))) return g;       // OOM: the wrapper raises
  if (k_vmx_spike(txt(g->sp[0]), &reason, &rax, &rip, &err) < 0)
    return g->sp[1] = ZeroPoint, g->sp += 1, g;
  if (!ok(g = have(g, 4 * Width(struct chain)))) return g;
  struct chain *c = ini_chain((struct chain*) bump(g, Width(struct chain)),
                                 putcharm((intptr_t) err), ZeroPoint);
  c = ini_chain(bump(g, Width(struct chain)), putcharm(rip), word(c));
  c = ini_chain(bump(g, Width(struct chain)), putcharm(rax), word(c));
  c = ini_chain(bump(g, Width(struct chain)), putcharm(reason), word(c));
  return g->sp[1] = word(c), g->sp += 1, g; }
static lvm(lvm_vmx_run) {
  LvmCall(g, k_vmx_run) }
#endif

// (reset 1) asks the firmware for its trial boot first, where it keeps one (the pi)
__attribute__((weak)) void k_tryboot(void) {}
static lvm(kreset) {
  if (charmp(Sp[0]) && getcharm(Sp[0]) == 1) k_tryboot();
  return k_reset(), g; }

// (kproc argv env): a process of its own (sys.c), argv and env NUL-separated, this task's
// stdio -> (pid . a pipe's read end that ends with it) | the refusal
long k_proc_new(char const *av, uintptr_t an, char const *ev, uintptr_t en, int const fds[3], int *wr);
long k_proc_reap(long pid);
love_noinline static struct g *k_kproc(struct g *g) {
  word aw = g->sp[0], ew = g->sp[1];
  if (!strp(aw) || !strp(ew)) return g->sp[0] = badarg(g), g;
  int fds[3], wr = -1;
  for (int i = 0; i < 3; i++) fds[i] = (int) k_ttyfd(g, putcharm(i));
  struct str *a = (struct str*) aw, *e = (struct str*) ew;
  long pid = k_proc_new(a->bytes, a->len, e->bytes, e->len, fds, &wr);
  if (pid < 0) return g->sp[0] = love_err(g, (int) -pid), g;
  if (!ok(g = have(g, Width(struct chain)))) return g;
  struct chain *w = ini_chain((struct chain*) bump(g, Width(struct chain)), putcharm(pid), putcharm(wr));
  return g->sp[0] = word(w), g; }
static lvm(lvm_kproc) {
  LvmCallp(g, 1, k_kproc) }

// (kreap pid) -- an ended process's status, its slot freed; () while it runs
static lvm(lvm_kreap) {
  long r = charmp(Sp[0]) ? k_proc_reap(getcharm(Sp[0])) : -EINVAL;
  Sp[0] = r == -EAGAIN ? ZeroPoint : r < 0 ? love_err(g, (int) -r) : putcharm(r);
  love_musttail return Next(1); }

// (kstill pid sig) -- a process ended by a signal (sys.c's kill): 0, or the refusal
long k_proc_kill(long pid, long sig);
love_noinline static struct g *k_kstill(struct g *g) {
  word p = g->sp[0], s = g->sp[1];
  if (!charmp(p) || !charmp(s)) return g->sp[0] = badarg(g), g;
  long r = k_proc_kill(getcharm(p), getcharm(s));
  return g->sp[0] = r < 0 ? love_err(g, (int) -r) : ZeroPoint, g; }
static lvm(lvm_kstill) {
  LvmCallp(g, 1, k_kstill) }

// (kpump _): a turn for each process the kernel runs (sys.c's k_proc_pump): 0 none, 1 all
// waiting on a call, 2 one wants another turn
long k_proc_pump(void);
static lvm(lvm_kpump) {
  Sp[0] = putcharm(k_proc_pump());
  love_musttail return Next(1); }

// (openpty _) -- a fresh pty as its rows: (master slave signal)
love_noinline static struct g *k_openpty(struct g *g) {
  int fds[3];
  int e = k_fd_pty(fds);
  if (e) return g->sp[0] = love_err(g, -e), g;
  if (!ok(g = have(g, 3 * Width(struct chain)))) {
    for (int i = 0; i < 3; i++) love_fd_close(fds[i]);
    return g; }
  word l = ZeroPoint;
  for (int i = 2; i >= 0; i--)
    l = word(ini_chain((struct chain*) bump(g, Width(struct chain)), putcharm(fds[i]), l));
  return g->sp[0] = l, g; }

static lvm(lvm_kopenpty) {
  LvmCall(g, k_openpty) }

// the paper for a window of its own: held away from the console, which repaints when it comes
// back; the keys as set-1 codes off the tap beside their text
static struct g *k_charms(struct g *g, intptr_t const *v, int n) {
  if (!ok(g = have(g, n * Width(struct chain)))) return g;
  word l = ZeroPoint;
  for (int i = n - 1; i >= 0; i--)
    l = word(ini_chain((struct chain*) bump(g, Width(struct chain)), putcharm(v[i]), l));
  return g->sp[0] = l, g; }
// (kpaper 1) holds it and arms the taps -> (w h), () with no paper; (kpaper 0) gives it back
love_noinline static struct g *k_paper(struct g *g) {
  if (!(charmp(g->sp[0]) && getcharm(g->sp[0]))) {
    if (kkb.grab) kkb.grab = 0, k_hold_out(false);
    if (kkb.hold) kkb.hold = 0, k_scan_arm(0), fbwash();
    return g->sp[0] = ZeroPoint, g; }
  if (!kfb._ || !kcb) return g->sp[0] = ZeroPoint, g;
  kkb.hold = 1, kkb.pqh = kkb.pqt = 0, k_scan_arm(1);
  kkb.sw = kfb.width, kkb.sh = kfb.height;
  intptr_t const v[2] = { kfb.width, kfb.height };
  return k_charms(g, v, 2); }
// (kgrab 1) grabs the held paper's pointer, at its middle; (kgrab 0) lets it go; (kgrab (x y))
// puts it there -> 1, 0 when the paper is not held
love_klvm(lvm_kgrab) {
  word const a = Sp[0];
  if (!kkb.hold) love_musttail return Answer(putcharm(0));
  if (chainp(a) && charmp(A(a)) && chainp(B(a)) && charmp(A(B(a))))
    kkb.vx = k_aimed(0, (int32_t) getcharm(A(a)), kfb.width), kkb.vy = k_aimed(0, (int32_t) getcharm(A(B(a))), kfb.height);
  else {
    bool const on = charmp(a) && getcharm(a);
    if (on && !kkb.grab) kkb.vx = kfb.width / 2, kkb.vy = kfb.height / 2, kkb.lon = 0;
    if (on != kkb.grab) kkb.grab = on, k_hold_out(on); }
  love_musttail return Answer(putcharm(1)); }
// (kshow cask y0 y1): rows y0..y1 of a screen-sized paper (32-bit pixels, as paint.c lays them)
// -> the rows shown; 0 when the paper is not held or no longer fits
love_klvm(lvm_kshow) {
  uintptr_t n = 0;
  uint8_t const *s = cask_bytes(Sp[0], &n);
  uintptr_t const w = kfb.width, h = kfb.height;
  intptr_t y0 = charmp(Sp[1]) ? getcharm(Sp[1]) : 0, y1 = charmp(Sp[2]) ? getcharm(Sp[2]) : 0;
  if (y0 < 0) y0 = 0;
  if (y1 > (intptr_t) h) y1 = (intptr_t) h;
  if (!kkb.hold || !s || n != w * h * 4 || y1 <= y0) love_musttail return Answerp(2, putcharm(0));
  for (intptr_t y = y0; y < y1; y++) {
    volatile uint32_t *d = kfb._ + (uintptr_t) y * kfb.pitch;
    uint32_t const *r = (uint32_t const*) s + (uintptr_t) y * w;
    for (uintptr_t x = 0; x < w; x++) d[x] = r[x]; }
  k_fb_touch();
  love_musttail return Answerp(2, putcharm(y1 - y0)); }
// (kscan _) -- the held paper's next event: a key's set-1 code (bit 7 the break, 0x100 the
// extended keys), (how b x y) for the pointer, (w h) when the paper changed size; () for none
love_noinline static struct g *k_scanev(struct g *g) {
  if (!kkb.hold) return g->sp[0] = ZeroPoint, g;
  k_kb_poll();
  if (kfb.width != kkb.sw || kfb.height != kkb.sh) {
    kkb.sw = kfb.width, kkb.sh = kfb.height;
    intptr_t const v[2] = { kkb.sw, kkb.sh };
    return k_charms(g, v, 2); }
  if (kkb.pqh != kkb.pqt) {
    uint16_t const *p = kkb.pq[kkb.pqh];
    intptr_t const v[4] = { p[0], p[1], p[2], p[3] };
    kkb.pqh = (kkb.pqh + 1) & 15;
    return k_charms(g, v, 4); }
  int const c = k_scan_pop();
  return g->sp[0] = c < 0 ? ZeroPoint : putcharm(c), g; }
love_klvm(lvm_kpaper) {
  LvmCall(g, k_paper) }
love_klvm(lvm_kscan) {
  LvmCall(g, k_scanev) }

love_klvm(lvm_tty) {
  LvmCall(g, k_tty) }

static lvm(draw) {
 if (!kkb.hold) fbdraw();
 k_wait();
 love_musttail return Next(1); }


static lvm(key) {
 int b = kqpop();
 Sp[0] = putcharm(b < 0 ? 0 : b);
 love_musttail return Next(1); }

// (ktext _): the console's next typed byte, 0 for none, as screen.c's answers a tty's
love_klvm(lvm_ktext) {
 love_musttail return Ap(key, g); }

// (color fg bg): xterm-256 indices, the attribute and every cell on screen; two in, one out
static lvm(color) {
 uint8_t fg = getcharm(Sp[0]), bg = getcharm(Sp[1]);
 if (kcb) cb_recolor(kcb, cb_ink(cb_idx, fg), cb_ink(cb_idx, bg));
 Sp[1] = ZeroPoint;
 love_musttail return Nextp(1, 1); }

// a board's pins through k_gpio (op 0 claim, 1 direction, 2 level, 3 read), its answer
// or below zero where the board has no such pin; main.c's four words over it
__attribute__((weak)) long k_gpio(int op, unsigned pin, int v) { (void) op, (void) pin, (void) v; return -1; }
static word kgpio_op(int op, word pin, int v) {
  long r = charmp(pin) ? k_gpio(op, (unsigned) getcharm(pin), v) : -1;
  return r < 0 ? ZeroPoint : putcharm(r); }
// (gpio_init pin) the pin, (gpio_get pin) 1 high or 0 low; () for a pin the board lacks
static lvm(kgpio_init) { Sp[0] = kgpio_op(0, Sp[0], 0); love_musttail return Next(1); }
static lvm(kgpio_get) { Sp[0] = kgpio_op(3, Sp[0], 0); love_musttail return Next(1); }
// (gpio_dir pin out) out non-zero an output, (gpio_put pin val) val non-zero high; each its 0 or 1
static lvm(kgpio_dir) { Sp[1] = kgpio_op(1, Sp[0], charmp(Sp[1]) && getcharm(Sp[1]) != 0); love_musttail return Nextp(1, 1); }
static lvm(kgpio_put) { Sp[1] = kgpio_op(2, Sp[0], charmp(Sp[1]) && getcharm(Sp[1]) != 0); love_musttail return Nextp(1, 1); }

// (fault n): a CPU exception for arch.c's ap, n x64's vector numbers; what follows runs only on a miss
static lvm(lvm_fault) {
  k_fault_trigger(getcharm(Sp[0]));
  love_musttail return Next(1); }

// (quit code): a task with a pid quits as _exit (task.c), the code what `wait` answers; else
// the machine resets (test/kernel/kore0.l)
love_klvm(lvm_exit) {
  if (k_cur_pid(g)) love_musttail return Ap(lvm_task_quit, g);
  k_reset();
  love_musttail return Next(1); }

static union u
  nif_reset[] = {{kreset}},
  nif_draw[] = {{draw}, {lvm_ret0}},
  nif_key[] = {{key}, {lvm_ret0}},
  nif_color[] = {{lvm_cur}, {.x = putcharm(2)}, {color}, {lvm_ret0}},
  nif_gpio_init[] = {{kgpio_init}, {lvm_ret0}},
  nif_gpio_get[] = {{kgpio_get}, {lvm_ret0}},
  nif_gpio_dir[] = {{lvm_cur}, {.x = putcharm(2)}, {kgpio_dir}, {lvm_ret0}},
  nif_gpio_put[] = {{lvm_cur}, {.x = putcharm(2)}, {kgpio_put}, {lvm_ret0}},
  nif_disk[] = {{lvm_disk}, {lvm_ret0}},
  nif_disk_read[] = {{lvm_cur}, {.x = putcharm(3)}, {lvm_disk_read}, {lvm_ret0}},
  nif_disk_write[] = {{lvm_cur}, {.x = putcharm(3)}, {lvm_disk_write}, {lvm_ret0}},
  nif_fetch[] = {{lvm_cur}, {.x = putcharm(2)}, {lvm_fetch}, {lvm_ret0}},
  nif_kexec[] = {{lvm_cur}, {.x = putcharm(2)}, {lvm_kexec}, {lvm_ret0}},
  nif_kexec_initrd[] = {{lvm_cur}, {.x = putcharm(3)}, {lvm_kexec_initrd}, {lvm_ret0}},
  nif_kexec_image[] = {{lvm_cur}, {.x = putcharm(3)}, {lvm_kexec_image}, {lvm_ret0}},
  nif_efi_read[] = {{lvm_efi_read}, {lvm_ret0}},
  nif_cpu[] = {{lvm_cpu}, {lvm_ret0}},
#if defined(__x86_64__)
  nif_svm[] = {{lvm_svm}, {lvm_ret0}},
  nif_svm_run[] = {{lvm_svm_run}, {lvm_ret0}},
  nif_vmx[] = {{lvm_vmx}, {lvm_ret0}},
  nif_vmx_run[] = {{lvm_vmx_run}, {lvm_ret0}},
#endif
  nif_fault[] = {{lvm_fault}, {lvm_ret0}},
  nif_kopenpty[] = {{lvm_kopenpty}, {lvm_ret0}},
  nif_kproc[] = {{lvm_cur}, {.x = putcharm(2)}, {lvm_kproc}, {lvm_ret0}},
  nif_kreap[] = {{lvm_kreap}, {lvm_ret0}},
  nif_kstill[] = {{lvm_cur}, {.x = putcharm(2)}, {lvm_kstill}, {lvm_ret0}},
  nif_kpump[] = {{lvm_kpump}, {lvm_ret0}};

// knifs, apart from love_nifs: the hosted book must not carry reset, fault, the disk or the
// virt doors. no image holds them: each boot defines them by name. none is bound in the hosted
// book, whose baked callers would hold that binding; a word both sides answer is a door (love.h)
static struct def const __attribute__((section("knifs"), used)) defs[] = {
  {"reset", {.k = nif_reset}},
  {"draw", {.k = nif_draw}},
  {"key", {.k = nif_key}},
  {"fault", {.k = nif_fault}},
  // posix.c's and main.c's nifs land in love_nifs, quit and getpid this file's. the raw disk has no host twin: absence and refusal answer (), presence the sector count
  {"disk", {.k = nif_disk}},
  {"disk-read", {.k = nif_disk_read}},
  {"disk-write", {.k = nif_disk_write}},
  // x64 only: ask (elem 'svm (names ())) first, else the read is missing, not absence
#if defined(__x86_64__)
  {"svm", {.k = nif_svm}},
  {"svm-run", {.k = nif_svm_run}},
  {"vmx", {.k = nif_vmx}},
  {"vmx-run", {.k = nif_vmx_run}},
#endif
  {"color", {.k = nif_color}},
  {"openpty", {.k = nif_kopenpty}},
  {"fetch", {.k = nif_fetch}},
  {"kexec", {.k = nif_kexec}},
  // where a seat can run them (sys.c)
  {"kproc", {.k = nif_kproc}},
  {"kreap", {.k = nif_kreap}},
  {"kstill", {.k = nif_kstill}},
  {"kpump", {.k = nif_kpump}},
  // a guest of the firmware's (x64/arch.c)
  {"kexec-initrd", {.k = nif_kexec_initrd}},
  {"kexec-image", {.k = nif_kexec_image}},
  {"efi-read", {.k = nif_efi_read}},
  {"cpu-clock", {.k = nif_cpu}},
  // a board's pins (k_gpio), () where it has none
  {"gpio_init", {.k = nif_gpio_init}},
  {"gpio_dir", {.k = nif_gpio_dir}},
  {"gpio_put", {.k = nif_gpio_put}},
  {"gpio_get", {.k = nif_gpio_get}} };

