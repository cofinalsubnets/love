// src/inle/kcons.c -- the console: the font and grid, the keyboard and pointer, the paper's
// repaint and rescale, and the terminal words
#include "kmain.h"
#include "quay.h"
#include "bput.h"
#include <errno.h>      // the E numbers only: no errno variable down here
struct cb *kcb;
// the picture store: three screenfuls, 8 MB at least, a dense screen's capped
uint32_t k_sn(uintptr_t rows, uintptr_t cols) {
  uint32_t const n = rows * cols <= 16384u ? (uint32_t) (rows * cols) : 16384u, sn = 3u * n * 512u;
  return (uint32_t) cb_shead + (sn > 8u << 20 ? sn : 8u << 20); }
// five hundred lines of history, fewer past 1 MB
uint32_t k_hl(uintptr_t cols) {
  uint32_t const most = (uint32_t) ((1u << 20) / cb_hsize(1, cols));
  return most < 500u ? most : 500u; }
uint8_t *kqf;   // the loaded font (/proc/vt/font), vetted, or 0


struct k_fbs kfb;

struct k_kbs kkb;
// k_uart feeds the same queue; an interrupt cannot wait, so a drop is counted, saturating
void kq(uint8_t b) {
  uint8_t n = (kkb.qt + 1) & 63;
  if (n != kkb.qh) kkb.q[kkb.qt] = b, kkb.qt = n;
  else if (kkb.lost != (uint16_t) -1) kkb.lost++; }
int kqpop(void) {                   // dequeue one byte, -1 if empty
  if (kkb.qh == kkb.qt) return -1;
  int b = kkb.q[kkb.qh];
  return kkb.qh = (kkb.qh + 1) & 63, b; }

// kfb.scale says how large, paint.c the palette
struct font const kface = { (uint8_t const*) cleat_8x16, 8, 16 };

void k_seat_init(void);                // sys.c: environ and the std streams

// the panic-time console: no l state, so it runs from a fault handler
void kputc(int c) { if (kcb) cb_putc(kcb, (char) c); serial_putc(c); }
void kputs(char const *s) { bput_s(kputc, s); }
void kputn(uintptr_t n, int base) { bput_n(kputc, n, (unsigned) base); }
#define kb_code_lshift 0x2a
#define kb_code_rshift 0x36
#define kb_code_extend 0xe0
#define kb_code_delete 0x53
#define kb_code_ctl 0x1d
#define kb_code_alt 0x38
#define kb_flag_rshift 1
#define kb_flag_lshift 2
#define kb_flag_rctl   4
#define kb_flag_lctl   8
#define kb_flag_ralt   16
#define kb_flag_lalt   32
#define kb_flag_extend 128
#define kb_flag_alt (kb_flag_lalt|kb_flag_ralt)
#define kb_flag_ctl (kb_flag_lctl|kb_flag_rctl)
#define kb_flag_shift (kb_flag_lshift|kb_flag_rshift)

// a seat with no keyboard interrupt (wasm) is asked whenever a task wants a key, told the room
__attribute__((weak)) void k_kb_sync(int room) { (void) room; }
void k_kb_poll(void) { k_kb_sync(63 - ((kkb.qt - kkb.qh) & 63)); }

// a seat's paste in pieces: the bracket around the whole when the program asked, the view
// brought home; k_paste_end once it runs dry
void k_paste_in(uint8_t const *s, long n) {
  if (!kkb.pasting) {
    kkb.pasting = 1, kkb.pprev = 0, kkb.pbr = kcb && kcb->flag & cb_paste, kkb.snap = 1;
    if (kkb.pbr) for (char const *p = cb_popen; *p; p++) kq((uint8_t) *p); }
  for (long i = 0; i < n; i++) {
    int const b = cb_paste1(kkb.pprev, s[i]);
    kkb.pprev = s[i];
    if (b >= 0) kq((uint8_t) b); } }
void k_paste_end(void) {
  if (!kkb.pasting) return;
  if (kkb.pbr) for (char const *p = cb_pshut; *p; p++) kq((uint8_t) *p);
  kkb.pasting = 0; }

// to a seat's clipboard; metal has none
__attribute__((weak)) void k_copy_out(uint8_t const *s, uintptr_t n) { (void) s, (void) n; }
// a seat that can hide and lock its pointer is told when a window grabs it
__attribute__((weak)) void k_hold_out(bool on) { (void) on; }

// a grabbed pointer's own place, kept on the paper: a motion (how 3, x y signed) steps it,
// as does a move by the real pointer's step from its last place, which a motion forgets;
// a press or a release is where it is
uint16_t k_aimed(uint32_t v, int32_t d, uint32_t n) {
  int32_t const a = (int32_t) v + d;
  return (uint16_t) (a < 0 ? 0 : a >= (int32_t) n ? (int32_t) n - 1 : a); }
static void k_aim(uint32_t *how, uint32_t *y, uint32_t *x) {
  int32_t dx = 0, dy = 0;
  if (*how == 3) dx = (int16_t) *x, dy = (int16_t) *y, kkb.lon = 0, *how = 2;
  else if (*how == 2) {
    if (kkb.lon) dx = (int32_t) *x - kkb.lx, dy = (int32_t) *y - kkb.ly;
    kkb.lx = (uint16_t) *x, kkb.ly = (uint16_t) *y, kkb.lon = 1; }
  kkb.vx = k_aimed(kkb.vx, dx, kfb.width), kkb.vy = k_aimed(kkb.vy, dy, kfb.height);
  *x = kkb.vx, *y = kkb.vy; }

// how 0 press, 1 release, 2 move, 3 a motion; b the button (0 1 2, 64 65 the wheel, 3 none) | 4
// shift 8 meta 16 ctrl. a window holding the paper takes it whole, a move over the last one
// unread; else the console cell under it,
// a move once a cell: the mouse report if asked (cb_mouse), else (or with shift) the left
// button selects (a second, third quick press the word, the line), the wheel scrolls
void k_pointer(uint32_t how, uint32_t b, uint32_t y, uint32_t x) {
  if (kkb.hold) {
    if (kkb.grab) k_aim(&how, &y, &x);
    if (how > 2) return;
    uint16_t *const l = kkb.pq[(kkb.pqt - 1) & 15];
    if (how == 2 && kkb.pqh != kkb.pqt && l[0] == 2 && l[1] == b) { l[2] = (uint16_t) x, l[3] = (uint16_t) y; return; }
    uint8_t const n = (kkb.pqt + 1) & 15;
    uint16_t *const p = kkb.pq[kkb.pqt];
    if (n != kkb.pqh) p[0] = (uint16_t) how, p[1] = (uint16_t) b, p[2] = (uint16_t) x, p[3] = (uint16_t) y, kkb.pqt = n;
    return; }
  if (!kcb || !kfb.scale || how > 2) return;
  uint32_t const row = y / (kface.h * kfb.scale), col = x / (kface.w * kfb.scale), at = row << 16 | col;
  if (how == 2 && at == kkb.at) return;
  kkb.at = at;
  if (row >= kcb->rows || col >= kcb->cols) return;
  uint32_t const btn = b & ~28u;
  if (!(b & 4) && kcb->flag & cb_mice) {
    uint8_t o[cb_mousen];
    for (uint32_t i = 0, n = cb_mouse(kcb, o, b, row, col, how); i < n; i++) kq(o[i]);
    return; }
  if (btn == 64 || btn == 65) {
    if (how) return;
    if (kcb->flag & cb_alt) for (int k = 0; k < 3; k++) kq(27), kq('['), kq(btn == 64 ? 'A' : 'B');
    else {
      intptr_t const v = (intptr_t) kcb->view + (btn == 64 ? 3 : -3);
      cb_peer(kcb, v < 0 ? 0u : (uint32_t) v), fbdraw(); }
    return; }
  if (btn) return;
  intptr_t const gi = ((intptr_t) row - (intptr_t) kcb->view) * kcb->cols + col;
  if (how == 0) {
    kkb.clicks = kticks - kkb.tp < 40 && gi == kkb.anchor && kkb.clicks < 3 ? kkb.clicks + 1 : 1;
    kkb.tp = kticks, kkb.anchor = gi;
    cb_select(kcb, gi, gi, kkb.clicks > 1 ? kkb.clicks - 1u : 3u); }
  else if (how == 2) cb_select(kcb, kkb.anchor, gi, kkb.clicks - 1u);
  else if (kcb->sel0 < kcb->sel1) {
    uintptr_t const n = cb_copied(kcb, 0, kcb->sel0, kcb->sel1);
    uint8_t *t = k_grab(n + 1);
    if (t) cb_copied(kcb, t, kcb->sel0, kcb->sel1), k_copy_out(t, n), k_drop(t); }
  fbdraw(); }

// slot 0: the keyboard; 0 when empty, never the end
intptr_t kb_readn(int fd, unsigned char *dst, uintptr_t n) {
  k_kb_poll();
  uintptr_t k = 0;
  for (int b; k < n && (b = kqpop()) >= 0; ) dst[k++] = (unsigned char) b;
  return (intptr_t) k; }

bool kb_ready(int fd) { return k_kb_poll(), kkb.qh != kkb.qt; }

// the cluster pool doubled when full; kputc, which may run from a fault, never grows it
static void k_cb_grow(void) {
  uint32_t const most = cb_clumax - cb_nclu, add = kcb->cx ? kcb->cx : cb_nclu,
                 cx = add < most - kcb->cx ? kcb->cx + add : most;
  uintptr_t const n = cb_laid(kcb);
  struct cb *c = kmallocw(b2w(n + cb_xsize(cx - kcb->cx)));
  if (!c) return;
  memcpy(c, kcb, n);
  cb_xclu(c, cx);
  struct cb *const old = kcb;
  kcb = c, kfree(old); }   // published whole before the old goes

// slot 1: the console, mirrored to COM1
void serial_putc1(int fd, int c) {
  if (kcb) cb_putc(kcb, c);
  if (kcb && kcb->cfull && kcb->cx < cb_clumax - cb_nclu) k_cb_grow();
  serial_putc(c); }

// kq's drops, said before the frame goes up
void serial_flush(int fd) {
  if (kkb.lost) {
    char d[6];
    int i = 0;
    unsigned v = kkb.lost;
    kkb.lost = 0;
    for (char const *s = "\n; input lost: "; *s; s++) serial_putc1(1, *s);
    do d[i++] = (char) ('0' + v % 10); while ((v /= 10));
    while (i) serial_putc1(1, d[--i]);
    for (char const *s = " bytes\n"; *s; s++) serial_putc1(1, *s); }
  if (!kkb.hold) fbdraw(); }

static const uint8_t
  kb2ascii[] = {
     0,  27, '1',  '2', '3', '4', '5', '6',
   '7', '8', '9',  '0', '-', '=',   8,   9,
   'q', 'w', 'e',  'r', 't', 'y', 'u', 'i',
   'o', 'p', '[',  ']',  10,   0, 'a', 's',
   'd', 'f', 'g',  'h', 'j', 'k', 'l', ';',
  '\'', '`',   0, '\\', 'z', 'x', 'c', 'v',
   'b', 'n', 'm',  ',', '.', '/',   0, '*',
     0, ' ' },
  shift_kb2ascii[] = {
     0,  27, '!',  '@', '#', '$', '%', '^',
   '&', '*', '(',  ')', '_', '+',   8,   9,
   'Q', 'W', 'E',  'R', 'T', 'Y', 'U', 'I',
   'O', 'P', '{',  '}',  10,   0, 'A', 'S',
   'D', 'F', 'G',  'H', 'J', 'K', 'L', ':',
   '"', '~',   0,  '|', 'Z', 'X', 'C', 'V',
   'B', 'N', 'M',  '<', '>', '?',   0, '*',
     0, ' ' };

_Static_assert(countof(kb2ascii) == countof(shift_kb2ascii), "one scancode table, two faces");

#define kb_code_left 75
#define kb_code_right 77
#define kb_code_up 72
#define kb_code_down 80
#define kb_code_home 71
#define kb_code_end 79
#define kb_code_pgup 73
#define kb_code_pgdn 81
// a code is the PS/2 byte, an 0xe0 prefix folded into 0x100 on the next (bit 7 the break)
void k_scan_arm(int on) { kkb.raw = on ? 1 : 0, kkb.rh = kkb.rt = 0; }
// a seat handed its codes asks before leaving a lane full that nothing would empty
bool k_scan_armed(void) { return kkb.raw != 0; }
// a seat whose codes are polled (wasm) fills the tap here
__attribute__((weak)) void k_scan_sync(void) { }
int k_scan_pop(void) {
  if (kkb.rh == kkb.rt) k_scan_sync();
  if (kkb.rh == kkb.rt) return -1;
  int b = kkb.r[kkb.rh];
  kkb.rh = (kkb.rh + 1) & 63;
  if (b != kb_code_extend) return b;
  if (kkb.rh == kkb.rt) return -1;         // the pair is not whole yet
  b = kkb.r[kkb.rh], kkb.rh = (kkb.rh + 1) & 63;
  return b | 0x100; }
static void kraw(uint8_t b) {
  uint8_t n = (kkb.rt + 1) & 63;
  if (n != kkb.rh) kkb.r[kkb.rt] = b, kkb.rt = n; }
// a code whose text arrives on its own lane (wasm's scan ring)
void k_scan_put(uint8_t b) { if (kkb.raw) kraw(b); }
// the paper drawn: a page showing it wants to hear (wasm)
__attribute__((weak)) void k_fb_touch(void) { }

// interrupt context: arrows, Home, End, PgUp, PgDn, Delete as ANSI escapes, Ctrl+Home/End as
// `ESC [ 1 ; 5 H/F`, Ctrl+letter its control byte; Shift+PgUp/PgDn scroll half a screen
void kb_int(const uint8_t code) {
  if (kkb.raw) kraw(code);
  if (code == kb_code_extend) { kkb.g |= kb_flag_extend; return; }
  bool ext = kkb.g & kb_flag_extend, up = code & 128;
  uint8_t sc = code & 127;
  kkb.g &= ~kb_flag_extend;
  if (ext) switch (sc) {
    case kb_code_ctl: kkb.g = up ? kkb.g & ~kb_flag_rctl : kkb.g | kb_flag_rctl; return;
    case kb_code_alt: kkb.g = up ? kkb.g & ~kb_flag_ralt : kkb.g | kb_flag_ralt; return;
    case kb_code_delete:
      if (up) return;
      if (kkb.g & kb_flag_ctl && kkb.g & kb_flag_alt) k_reset();
      kq(27), kq('['), kq('3'), kq('~'); return;       // Delete -> CSI 3 ~
    case kb_code_left:  if (!up) kq(27), kq('['), kq('D'); return;
    case kb_code_right: if (!up) kq(27), kq('['), kq('C'); return;
    case kb_code_up:    if (!up) kq(27), kq('['), kq('A'); return;
    case kb_code_down:  if (!up) kq(27), kq('['), kq('B'); return;
    case kb_code_home:
      if (up) return;
      if (kkb.g & kb_flag_ctl) kq(27), kq('['), kq('1'), kq(';'), kq('5'), kq('H');
      else kq(27), kq('['), kq('H');
      return;
    case kb_code_end:
      if (up) return;
      if (kkb.g & kb_flag_ctl) kq(27), kq('['), kq('1'), kq(';'), kq('5'), kq('F');
      else kq(27), kq('['), kq('F');
      return;
    case kb_code_pgup: case kb_code_pgdn:
      if (up) return;
      if (kkb.g & kb_flag_shift) { kkb.peer += sc == kb_code_pgup ? 1 : -1; return; }
      kq(27), kq('['), kq(sc == kb_code_pgup ? '5' : '6'), kq('~');
      return;
    default: return; }
  switch (sc) {
    case kb_code_lshift: kkb.g = up ? kkb.g & ~kb_flag_lshift : kkb.g | kb_flag_lshift; return;
    case kb_code_rshift: kkb.g = up ? kkb.g & ~kb_flag_rshift : kkb.g | kb_flag_rshift; return;
    case kb_code_ctl:    kkb.g = up ? kkb.g & ~kb_flag_lctl : kkb.g | kb_flag_lctl; return;
    case kb_code_alt:    kkb.g = up ? kkb.g & ~kb_flag_lalt : kkb.g | kb_flag_lalt; return;
    default:
      if (up || sc >= countof(kb2ascii)) return;
      uint8_t a = (kkb.g & kb_flag_shift ? shift_kb2ascii : kb2ascii)[sc];
      if (a && kkb.g & kb_flag_ctl && (a | 32) >= 'a' && (a | 32) <= 'z') a &= 31;
      if (a) kq(a), kkb.snap = 1;
      return; } }


// quay marks no row for the cursor, so the renderer owns it
static uint32_t fbcur = ~0u, fbview;   // the cursor last painted, and the view it was under
static bool fbblink;

// repaint the rows quay marked in cb->dmg, reading and clearing them
void fbdraw(void) {
  if (!kcb) return;                    // serial-only: no framebuffer console
  uint16_t const rows = kcb->rows, cols = kcb->cols;
  int32_t const ask = kkb.peer, back = kkb.snap ? 0 : (int32_t) kcb->view + ask * (rows / 2 ? rows / 2 : 1);
  if (ask || kkb.snap) kkb.peer = 0, kkb.snap = 0, cb_peer(kcb, back < 0 ? 0u : (uint32_t) back);
  bool const blink = (kticks & 64) != 0;
  uint32_t const cur = kcb->flag & cb_show ? kcb->wpos : ~0u;
  // a hidden cursor's row is ~0u, matching nothing
  uint32_t const was = fbcur == ~0u ? ~0u : fbcur / cols + fbview,
                 now = cur == ~0u ? ~0u : cur / cols + kcb->view;
  bool const moved = cur != fbcur || blink != fbblink;
  // the blink phase read once a frame: kticks moves under the timer ISR
  struct cb_paper const paper = { kfb._, kfb.pitch, kfb.width, kfb.height, kfb.scale };
  bool painted = false;
  for (uint16_t i = 0; i < rows; i++) {
    uint32_t const r = i > 255 ? 255 : i;   // quay's fold: bit 255 stands for 255-and-past
    if (kcb->dmg[r >> 5] >> (r & 31) & 1 || (moved && (i == was || i == now)))
      cb_paint(&paper, kcb, &kface, kqf, i, 0, 0, blink ? cur : ~0u), painted = true; }
  for (int k = 0; k < 8; k++) kcb->dmg[k] = 0;
  fbcur = cur, fbblink = blink, fbview = kcb->view;
  // a seat showing this paper hears here, not at the write: the serial bytes leave before the
  // glyphs land. only when something was drawn
  if (painted) k_fb_touch(); }

// the pixels moved under the grid: every row dirty, the strip past the last row cleared
void fbwash(void) {
  fbcur = ~0u;                         // the cached cursor indexed the grid as it was
  for (int k = 0; k < 8; k++) kcb->dmg[k] = ~(uint32_t) 0;
  for (uintptr_t y = 0; y < kfb.height; y++)
    for (uintptr_t x = 0; x < kfb.width; x++) kfb._[y * kfb.pitch + x] = 0;
  if (!kkb.hold) fbdraw(); }

// the console re-made for kfb, text and pictures across by cb_regrid. kcb is published only
// once whole and the old freed after (fbdraw may run from a fault); a refusal keeps the old
static bool k_cb_remake(void) {
  uintptr_t const rows = kfb.height / (kface.h * kfb.scale),
                  cols = kfb.width / (kface.w * kfb.scale);
  if (!rows || !cols) return false;
  struct cb *const old = kcb;
  uint16_t const orows = old->rows, ocols = old->cols;
  if (rows == orows && cols == ocols) return fbwash(), true;  // same grid, new pixels
  uint32_t sn = k_sn(rows, cols), hl = k_hl(cols), tw = 1;
  uintptr_t const xs = cb_xsize(old->cx);   // the grown cluster slots come along
  struct cb *c = kmallocw(b2w(cb_size(rows, cols, sn) + cb_hsize(hl, cols) + cb_tsize(rows, cols) + xs));
  if (!c) sn = hl = tw = 0, c = kmallocw(b2w(cb_size(rows, cols, 0) + xs));   // no room: the grid alone
  if (!c) return false;
  cb_regrid(c, old, (uint16_t) rows, (uint16_t) cols, sn, hl, tw);
  kcb = c;
  kfree(old);
  fbwash();
  return true; }

bool k_vt_rescale(unsigned v) {
  if (!kcb || !kfb._ || v < 1 || v > 8 || v == kfb.scale) return false;
  uint8_t const was = kfb.scale;
  kfb.scale = (uint8_t) v;
  if (k_cb_remake()) return true;
  return kfb.scale = was, false; }

// a canvas the reader resized: it must land inside fbinit's reservation, the rest is the heap's
bool k_fb_reseat(unsigned w, unsigned h, unsigned pitch, unsigned scale) {
  if (!kcb || !kfb._ || !w || !h) return false;
  if ((uintptr_t) pitch * h > kfb.cap_px) return false;
  // every field here is 16 bits wide: the bound is the type's
  if (w > 0xffffu || h > 0xffffu || pitch > 0xffffu || w > pitch) return false;
  if (scale > 8) return false;
  uint16_t const ow = kfb.width, oh = kfb.height, op = kfb.pitch;
  uint8_t const os = kfb.scale;
  kfb.width = (uint16_t) w, kfb.height = (uint16_t) h, kfb.pitch = (uint16_t) pitch;
  if (scale) kfb.scale = (uint8_t) scale;
  if (k_cb_remake()) return true;
  kfb.width = ow, kfb.height = oh, kfb.pitch = op, kfb.scale = os;
  return false; }

// the console's glyph scale, 0 with no framebuffer
uintptr_t k_fb_scale(void) { return kfb._ ? kfb.scale : 0; }

// (tty fd) -> (rows . cols), off the pixels and the glyph scale | ENOTTY's nom serial-only.
// 0 1 2 route as every io op's, so a task wearing a pipe is asked about the pipe; only a
// charm past 2 is a raw row
intptr_t k_ttyfd(struct g *g, word x) {
  if (charmp(x) && getcharm(x) >= 0 && getcharm(x) <= 2)
    x = word(getcharm(x) == 0 ? &love_stdin : getcharm(x) == 1 ? &love_stdout : &love_stderr);
  if (*task_io(g) != zero) x = io_route(g, x);
  return charmp(x) ? getcharm(x) : port_fd(x); }

love_noinline struct g *k_tty(struct g *g) {
  intptr_t fd = k_ttyfd(g, g->sp[0]);
  if (fd < 0) return g->sp[0] = badarg(g), g;
  struct k_source const *s = k_source((int) fd);
  struct k_pty const *t = k_pty_row(fd);
  uintptr_t rows = t ? t->rows : kcb ? kcb->rows : 0, cols = t ? t->cols : kcb ? kcb->cols : 0;
  if (!rows || !s || !(t || s->putc == serial_putc1 || s->readn == kb_readn))
   return g->sp[0] = love_err(g, ENOTTY), g;
  if (!ok(g = have(g, Width(struct chain)))) return g;
  struct chain *w = ini_chain((struct chain*) bump(g, Width(struct chain)),
                                 putcharm(rows), putcharm(cols));
  return g->sp[0] = word(w), g; }

// (settty fd rows cols) -- a pty's size, from either side (TIOCSWINSZ)
love_klvm(lvm_settty) {
  intptr_t r = charmp(Sp[1]) ? getcharm(Sp[1]) : 0, c = charmp(Sp[2]) ? getcharm(Sp[2]) : 0;
  struct k_pty *t = k_pty_row(k_ttyfd(g, Sp[0]));
  bool ok = t && 0 < r && r <= UINT16_MAX && 0 < c && c <= UINT16_MAX;
  if (ok) t->rows = (uint16_t) r, t->cols = (uint16_t) c;
  Sp[2] = ok ? ZeroPoint : love_err(g, ENOTTY);
  love_musttail return Nextp(1, 2); }

// the console answers the terminal doors and keeps nothing: its keys are its own
static bool k_console_in(intptr_t fd) {
  struct k_source const *s = fd < 0 ? NULL : k_source((int) fd);
  return s && s->readn == kb_readn; }

// (ttyfg pg) -- the group that owns the terminal on fd 0 from here, the one its ^C ends: a
// task id, or 0 or less for the shell itself, which takes no signal
love_klvm(lvm_ttyfg) {
  intptr_t fd = k_ttyfd(g, putcharm(0)), pg = charmp(Sp[0]) ? getcharm(Sp[0]) : 0;
  struct k_pty *t = k_pty_row(fd);
  if (t) t->fg = pg > 0 ? pg : 0;
  Sp[0] = t || k_console_in(fd) ? ZeroPoint : love_err(g, ENOTTY);
  love_musttail return Next(1); }

// (ttypg fd) -- the terminal's foreground group, () when the shell holds it; the signal
// row answers too, so its reader can ask after the master is gone
love_klvm(lvm_ttypg) {
  intptr_t fd = k_ttyfd(g, Sp[0]);
  struct k_source const *s = fd < 0 ? NULL : k_source((int) fd);
  struct k_pty *t = s && s->readn == pty_greadn ? s->state : k_pty_row(fd);
  Sp[0] = !t ? love_err(g, ENOTTY) : t->fg ? putcharm(t->fg) : ZeroPoint;
  love_musttail return Next(1); }

// (raw on) -- the terminal on fd 0 raw (1) or cooked (0); () when there is one to set
love_klvm(lvm_raw) {
  intptr_t fd = k_ttyfd(g, putcharm(0));
  struct k_pty *t = k_pty_row(fd);
  unsigned const cooked = pt_icanon | pt_echo | pt_isig | pt_icrnl;
  if (t) t->flags = charmp(Sp[0]) && getcharm(Sp[0]) ? t->flags & ~cooked : t->flags | cooked;
  Sp[0] = t || k_console_in(fd) ? ZeroPoint : love_err(g, ENOTTY);
  love_musttail return Next(1); }

// sys.c's ioctl: 0 | -ENOTTY. set 1 or 0 makes input raw or cooked first; the console keeps
// no discipline, only the answer
static bool k_con_raw;
int k_fd_term(int fd, int set, int *raw, uintptr_t *rows, uintptr_t *cols) {
  struct k_source const *s = k_source(fd);
  struct k_pty *t = k_pty_row(fd);
  if (!s || !(t || s->putc == serial_putc1 || s->readn == kb_readn)) return -ENOTTY;
  unsigned const cooked = pt_icanon | pt_echo | pt_isig | pt_icrnl;
  if (set >= 0 && t) t->flags = set ? t->flags & ~cooked : t->flags | cooked;
  else if (set >= 0) k_con_raw = set;
  *raw = t ? !(t->flags & pt_icanon) : k_con_raw;
  *rows = t ? t->rows : kcb ? kcb->rows : 24;
  *cols = t ? t->cols : kcb ? kcb->cols : 80;
  return 0; }

// ..and its processes' session and group, one row a terminal
static struct k_tjob k_con_job;
struct k_tjob *k_fd_tjob(int fd) {
  struct k_source const *s = k_source(fd);
  struct k_pty *t = k_pty_row(fd);
  return t ? &t->job : s && (s->putc == serial_putc1 || s->readn == kb_readn) ? &k_con_job : NULL; }

