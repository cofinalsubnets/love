// src/inle/kmain.c -- the kernel's boot: memory, the framebuffer and console's start, the texts
// it runs, and kmain itself. the rest of the kernel is kcons.c, kfd.c, kfs.c and kwords.c
#include "kmain.h"
#include "asmops.h"                    // the privileged instructions, both spellings

uint64_t kticks;
// physical P is at khhdm + P; set before archinit, so arch code can use it for MMIO
uintptr_t khhdm;

#include "ffalloc.h"
struct mem *kmem;

// free RAM in words, summed by meminit: it bounds the collector
uintptr_t kram_words;

// the kernel-only nifs (defs[] below), bracketed by the linker
extern struct def const __start_knifs[], __stop_knifs[];
// the metal image's far edge, patched in by transpose.l; unpatched, the heap eats the image
uintptr_t const k_image_top = 1;
// where the pie's base landed and its data copy, for an arch's proc.c; unpatched, none
uintptr_t const k_pie_base = 0, k_pie_data = 0;

#include "quay.h"
#include <stdarg.h>
// the machine as the door found it (pvh, uefi, a64's dtb), filled before kmain reads it
struct k_boot kboot;
// image=none among the boot line's leading k=v words: no image to wake or serve, the egg lane
bool k_no_image;
static bool k_bootword(char const *w) {
  for (char const *s = kboot.cmdline;;) {
    while (*s == ' ') s++;
    char const *e = s;
    bool kv = false;
    while (*e && *e != ' ') kv |= *e++ == '=';
    if (!kv) return false;
    uintptr_t n = (uintptr_t) (e - s);
    if (n == strlen(w) && !memcmp(s, w, n)) return true;
    s = e; } }

void *kmallocw(uintptr_t n) { return ff_alloc(&kmem, n); }

// n words aligned to a bytes, freed by kfree
void *kmallocwa(uintptr_t n, uintptr_t a) { return ff_alloc_aligned(&kmem, n, a); }

void kfree(void *p) { ff_free(&kmem, p); }

uintptr_t k_upfree;

void k_ram(uintptr_t *all, uintptr_t *spare) {
  uintptr_t f = k_upfree * (4096 / sizeof(uintptr_t));
  for (struct mem const *m = kmem; m; m = m->next) f += m->len;
  *all = kram_words, *spare = f; }

void k_ram_span(uintptr_t *lo, uintptr_t *hi) {
  *lo = UINTPTR_MAX, *hi = 0;
  for (uint32_t i = 0; i < kboot.ram_n; i++) {
    uintptr_t b = kboot.ram[i].base, e = b + kboot.ram[i].len;
    *lo = b < *lo ? b : *lo, *hi = e > *hi ? e : *hi; } }

// small objects ride malloc; kmallocw keeps the pages and regions
void *k_grab(uintptr_t n) { return malloc(n); }
void k_drop(void *p) { free(p); }


// in address order and merged, whatever order the map gave
static bool meminit(void) {
  if (!kboot.ram_n) return false;
  for (uint32_t i = 0; i < kboot.ram_n; i++) {
    struct mem *m = (struct mem*) (kboot.hhdm + kboot.ram[i].base);
    m->len = kboot.ram[i].len / sizeof(uintptr_t);
    kram_words += m->len;
    ff_free(&kmem, ff_body(m)); }
  return true; }

// the door's scale where it knows the screen better, else the largest leaving 80x24
static uint8_t fbscale(void) {
  uint8_t s = 1;
  while (s < 8 && kfb.width / (kface.w * (s + 1u)) >= 80
               && kfb.height / (kface.h * (s + 1u)) >= 24) s++;
  return s; }

static bool fbinit(void) {
  if (!kboot.has_fb) return false;
  kfb._      = (void*) ((uintptr_t) kboot.fb.base + (k_xw ? khhdm : 0));   // the lower half is a process's
  kfb.width  = kboot.fb.w;
  kfb.height = kboot.fb.h;
  kfb.pitch  = kboot.fb.pitch_px;
  kfb.scale  = kboot.fb.scale ? kboot.fb.scale : fbscale();
  // with no reservation the paper cannot be resized
  kfb.cap_px = kboot.fb.cap_px ? kboot.fb.cap_px : (uint32_t) kfb.width * kfb.height;
  return true; }

static bool cbinit(void) {
  const uintptr_t rows = kfb.height / (kface.h * kfb.scale),
                  cols = kfb.width / (kface.w * kfb.scale);
  // kmallocw, not love_realloc: cbinit runs before ini, so no g exists yet
  uint32_t sn = k_sn(rows, cols), hl = k_hl(cols), tw = 1;
  if (!(kcb = kmallocw(b2w(cb_size(rows, cols, sn) + cb_hsize(hl, cols) + cb_tsize(rows, cols)))))
    sn = hl = tw = 0, kcb = kmallocw(b2w(cb_size(rows, cols, 0)));   // no room: the grid alone
  if (!kcb) return false;
  cb_open(kcb, rows, cols, sn);
  cb_hist(kcb, hl), cb_twin(kcb, tw);
  kcb->flag |= cb_lnm;  // the kernel console's discipline: a bare \n is a newline
  cb_attr(kcb, cb_ink(cb_idx, 15), cb_ink(cb_idx, 0));   // white on black: xterm-256's 15 and 0, what a terminal is
  cb_fill(kcb, 0);
  return true; }

// the kore cat is read off the ramfs at boot: only the order is baked
static char const src_korelist[] =
#include "korelist.h"
;
// kstart.l: the posix words the kernel answers, and its boot
static char const src_kstart[] =
#include "kstart.h"
;
// the crew's order, its members read off /love at the first ask; paths, as a module's name
// does not say its file and sb spans three, loaded in order
static char const src_crewlist[] =
#include "crewlist.h"
;

// the pc's keyboard controller, where the seat has one (x64)
__attribute__((weak)) void k_kbd_init(void) { }
// COM1 for a firmware's guest, where the seat has one (x64)
__attribute__((weak)) void serial_guest(void) { }

void kmain(void) {
#if defined(__x86_64__)
 // before any other C: a struct copy may be movups, a silent triple fault while SSE is masked
 k_sse_enable();
#endif
 // -1, we are the kernel: written before any libc member asks, or its lazy probe issues a real
 // syscall into our own #UD handler. the seat arms with it (sys.c)
 __love_osv = -1;
 k_seat_init();
 khhdm = kboot.hhdm;
 // the hhdm is NX throughout (mkboot.l), so code runs through the image window k_xw
 if (khhdm) love_code_shift = k_xw - khhdm;
 // a guest of the firmware keeps its interrupts, tables and devices: theirs, not ours
 bool guest = kboot.efi_st != 0;
 if (!guest) archinit();
 k_cpu_fast();
 // the door's date, else the RTC, reachable once archinit has mapped it
 if (!kboot.date) kboot.date = k_rtc();
 if (!guest) serial_init(), k_kbd_init(); else serial_guest();
 // only meminit is required: without fbinit or cbinit the kernel runs on serial alone
 if (meminit()) {
  if (fbinit()) cbinit();        // the framebuffer console
 // kmallocw memory, so pa = va - khhdm holds for everything the device reads
  if (!guest) k_blk_init(kmallocwa(b2w(320), 16)), k_nvme_init(kmallocwa(b2w(24576), 4096));
  else k_efi_disk_init();
 // hda: rings, buffer list and position buffer in one 128-aligned block; the sample ring apart
  if (!guest) k_hda_init(kmallocwa(b2w(3840), 128));
 // baked_pick reads the transpose's re-based image as the hosted start does; NULL bakes the egg
  // the heap's budget, said before a core wakes so its pools are sized inside it. it counts every
  // pool but not a resize, which holds the old pair beside the new: a third of RAM leaves room for
  // that. a seat under 32 MB gives three quarters, and the wake keeps its pools to it
  love_budget_boot = kram_words < ((uintptr_t) 32 << 20) / sizeof(word) ? kram_words - kram_words / 4 : kram_words / 3;
  struct g *g = NULL;
  uintptr_t blen = 0;
  void const *bimg = NULL;
  k_no_image = k_bootword("image=none");
  if (k_no_image) blen = 0;
  else if (kboot.image_len) bimg = kboot.image, blen = kboot.image_len;
  else if (!baked_pick(&bimg, &blen)) blen = 0;
  if (blen) g = love_image_load(bimg, blen, 0);
  bool woke = g != NULL;
  char const *s = woke ? "; inle -- image awake\n" : "; inle -- baking the egg\n";
  for (; *s; s++) serial_putc(*s);
  if (!woke) g = ini();
  // a woken book has them, mopped as the hosted bake left it
  if (!woke) g = defn(g, __start_love_nifs,
                         (uintptr_t)(__stop_love_nifs - __start_love_nifs));
  // then the kernel's own, on both lanes
  g = defn(g, __start_knifs,
              (uintptr_t)(__stop_knifs - __start_knifs));
  // the kore roster; the cat itself is read off the ramfs below
  g = strof(g, src_korelist);
  struct def kd[] = {{"korelist", {.x = pop1(g)}}};
  g = defn(g, kd, countof(kd));
  g = strof(g, src_crewlist);
  struct def cd[] = {{"crewlist", {.x = pop1(g)}}};
  g = defn(g, cd, countof(cd));
  // the boot cmdline, raw; the boot text splits it into argv
  g = strof(g, kboot.cmdline);
  struct def bd[] = {{"bootline", {.x = pop1(g)}}, {"kwoke", {.x = putcharm(woke)}}};
  g = defn(g, bd, countof(bd));
  // the egg lane; kstart.l below runs on both
  struct g *r = g;
  if (!woke) r = pop(apply(evals(push(g, 2, word(&egg_run), word(&egg)))), 1);
  // a fresh writable layer, so the shell's defglobs never land in the base
  r = love_open(r);
  // kstart.l: the posix words, the cat, the crew, and the boot line's program or the shell
  r = evals_(strof(r, src_kstart));
  // a terminal scare's face on serial before reset
  if (code_of(r) == status_scare) scare_face(r);
  fin(r); }
 k_reset(); }
