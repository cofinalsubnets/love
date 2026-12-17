// nif.c -- quay's love-facing door: a struct cb in a state, which love holds and only these
// nifs read or write. registered for the host and inle's kernels alike; the engine, painter
// and fonts ride in by unity include, so each link has them once
//
//   (screen rows cols)   -> scr  a fresh screen (cb_open); () for silly geometry
//   (scribe scr x)       -> scr  feed a byte charm, or every byte of a string/cask
//                         | n    replies pending: only the first n went in -- reply, then
//                                scribe the rest
//   (regrid scr rows cols) -> scr2  a fresh rows x cols screen laid from scr (cb_regrid)
//   (glass scr i k)      -> w    word k of cell i (quay.h's struct cb_cell): 0 the glyph,
//                                1 the fg, 2 the bg, 3 to 11 a cluster's rest, 0 past its
//                                last. a negative i reads history: -cols the newest line
//   (gaze scr k)         -> n    0 cursor, 1 rows, 2 cols, 3 flag, 4 top, 5 bot, 6 7 a
//                                cell's pixel w h, 8 the view's lookback, 9 history held,
//                                10 11 the selection's first cell and one past its last,
//                                12 the bytes osc 52 bodies hold from the heap, every screen's
//                                13 the phone's keyboard asked away (?7727)
//   (peer scr n)         -> n    view n lines back (0 live), clamped; answers the view
//   (mouse scr b row col how) -> s  the report the program asked for (cb_mouse): how 0
//                                press, 1 release, 2 move; "" when not asked
//   (select scr a b u)   -> scr  select cells a..b by cell (u 0), word (1) or line (2);
//                                another u clears
//   (copied scr a b)     -> s    cells [a, b) as text (cb_copied)
//   (pasted scr s)       -> s    s as a paste into this screen (cb_pasted), bracketed
//                                when asked (?2004)
//   (picture scr slot k) -> n|s  a live picture's width (k 0), height (1), gen (2), pixels
//                                as base64 rgba (3) or raw (4), tile span w (5) h (6),
//                                base64 rgb (7) when every pixel is set
//   (reply scr)          -> (b ..) drain the reply queue (DSR/DA) as byte charms
//   (clipped scr)        -> s    the last whole osc 52 body (Pc;Pd) as it came, once; () for none
//   (wet scr k)          -> n    dirty-row bits, read-and-cleared
//   (tilepx scr i x y)   -> n    pixel (x,y) of cell i's tile: 0xff over its rgb, 0 unset
//   (dye scr buf w row cur font) -> scr   row painted into cask buf, 32bpp w pixels wide,
//                                by paint.c; font () for the built-in 8x16; cur -1 for none
//   (limned scr k n f fg bg) -> (s took f fg bg)   cells k..k+n-1 as an outer terminal's
//                                escapes (mitty/limn.l's row), the pen threaded in and out,
//                                stopping at a picture's tile; a tail of 4+ plain blanks is ECH
//   (fontrow f cp r)     -> n    row r of cp's glyph in font f (as font.l lays it), the
//                                leftmost pixel bit 15; () for no font or no cp. font ()
//                                the built-in 8x16, a cp off its page its block
//   misuse answers () throughout
#include "love.h"
#include "quay.c"
#include "png.c"
#include "paint.c"
#include "cga_8x8.c"
#include "cleat_8x16.c"

// a screen is a state: a magic word, then a struct cb. only these nifs make or write one, so
// its fields hold what quay.c keeps them to
enum { scr_head = 8 };
#define scr_m0 0x79617571u   // "quay"
#define scr_m1 0x6e726373u   // "scrn"
static struct cb *scr_ok(word x) {
 struct str *s = state_str(x);
 uint32_t const *m = s && s->len >= scr_head + sizeof(struct cb) ? (uint32_t const*) s->bytes : 0;
 return m && m[0] == scr_m0 && m[1] == scr_m1 ? (struct cb*) (s->bytes + scr_head) : 0; }

// the store a rows x cols screen gets, or ~0u for a geometry refused; capped well under
// the u32 cell indices
static uint32_t scr_sn(word rw, word kw) {
 intptr_t const r = (rw & 1) ? getcharm(rw) : 0, k = (kw & 1) ? getcharm(kw) : 0;
 if (r < 1 || k < 1 || r > 65535 || k > 65535 || (uintptr_t) r * (uintptr_t) k > (uintptr_t) 1 << 22) return ~0u;
 return r * k <= 131072 ? cb_sdefault(r, k) : 0; }   // no store past 64 MB of one

// the history a screen cols wide gets: a thousand lines, fewer past 4 MB of them
static uint32_t scr_hl(uint16_t cols) {
 uint32_t const most = (uint32_t) ((4u << 20) / cb_hsize(1, cols));
 return most < 1000u ? most : 1000u; }

// an osc 52 body's buffer let go
static void scr_unclip(struct cb *c) {
 if (c && c->clip) cb_unclip(c); }

// a dead screen lets its body go; its bytes still read here, as the finalizers run first
static void scr_fin(struct g *g, void *k) {
 struct str *s = ((struct state*) k)->str;
 if (s->len >= scr_head + sizeof(struct cb)) scr_unclip((struct cb*) (s->bytes + scr_head)); }

// a fresh screen's state of n bytes, its magic laid, at sp[i]; NULL when have failed
static struct cb *scr_new(struct g **gp, uintptr_t n, uintptr_t i) {
 union u *k = new_state(gp, n, n);
 if (!k) return NULL;
 struct str *s = ((struct state*) k)->str;
 ((uint32_t*) s->bytes)[0] = scr_m0, ((uint32_t*) s->bytes)[1] = scr_m1;
 (*gp)->sp[i] = word(k);
 return (struct cb*) (s->bytes + scr_head); }

// (screen rows cols)
love_noinline static struct g *host_screen(struct g *g) {
 uint32_t const sn = scr_sn(g->sp[0], g->sp[1]);
 if (sn == ~0u) return g->sp[0] = ZeroPoint, g;
 uint16_t const r = (uint16_t) getcharm(g->sp[0]), k = (uint16_t) getcharm(g->sp[1]);
 uint32_t const hl = scr_hl(k);
 struct cb *c = scr_new(&g, scr_head + cb_size(r, k, sn) + cb_hsize(hl, k) + cb_tsize(r, k), 0);
 if (c) cb_open(c, r, k, sn), cb_hist(c, hl), cb_twin(c, 1);
 return g; }
static lvm(lvm_screen) { LvmCallp(g, 1, host_screen) }

// (regrid scr rows cols): a new screen, its grid laid from scr's
love_noinline static struct g *host_regrid(struct g *g) {
 struct cb *c = scr_ok(g->sp[0]);
 uint32_t const sn = scr_sn(g->sp[1], g->sp[2]);
 if (!c || sn == ~0u) return g->sp[0] = ZeroPoint, g;
 uint16_t const r = (uint16_t) getcharm(g->sp[1]), k = (uint16_t) getcharm(g->sp[2]);
 uint32_t const hl = scr_hl(k);
 struct cb *n = scr_new(&g, scr_head + cb_size(r, k, sn) + cb_hsize(hl, k) + cb_tsize(r, k) + cb_xsize(c->cx), 1);
 if (!n) return g;
 c = scr_ok(g->sp[0]);
 scr_unclip(c);                           // a body in flight is refused: no finalizer watches the new one
 cb_regrid(n, c, r, k, sn, hl, 1), n->cfz = 0;
 return g->sp[0] = g->sp[1], g; }
static lvm(lvm_regrid) { LvmCallp(g, 2, host_regrid) }

// grow the cluster pool of the screen at sp[0], doubling, into new bytes when its own are
// short. g packed; a pool at cb_clumax stays
love_noinline static struct g *scr_grow(struct g *g) {
 struct cb *c = scr_ok(g->sp[0]);
 uint32_t const most = cb_clumax - cb_nclu, add = c->cx ? c->cx : cb_nclu,
                cx = add < most - c->cx ? c->cx + add : most;
 uintptr_t const n = scr_head + cb_laid(c) + cb_xsize(cx - c->cx), len = state_str(g->sp[0])->len;
 if (n > len) {
  if (!ok(g = have(g, str_width(n)))) return g;
  struct state *k = (struct state*) g->sp[0];
  struct str *s = ini_str(str(g->hp), n);
  g->hp += str_width(n);
  memcpy(s->bytes, k->str->bytes, len);
  k->str = s;
  gen_wb(g, g->sp[0], word(s)); }
 cb_xclu(scr_ok(g->sp[0]), cx);
 return g; }

// the feed, g packed with [scr x] at sp. answers at sp[1] as scribe does
love_noinline static struct g *scr_pour(struct g *g) {
 struct cb *c = scr_ok(g->sp[0]);
 word x = g->sp[1];
 struct str *s = !c || (x & 1) ? 0 : strp(x) ? str(x) : ((union u*) x)->ap == lvm_cask ? cask(x)->str : 0;
 uintptr_t const n = (x & 1) ? 1 : s ? s->len : 0;
 if (!c || (!(x & 1) && !s)) return g->sp[1] = ZeroPoint, g;
 uintptr_t i = 0;
 for (; i < n && !cb_full(c); i++) {
  cb_putc(c, (char) ((x & 1) ? getcharm(x) & 0xff : s->bytes[i]));
  if (c->cfull && c->cx < cb_clumax - cb_nclu) {
   if (!ok(g = scr_grow(g))) return g;
   c = scr_ok(g->sp[0]), x = g->sp[1];
   if (!(x & 1)) s = strp(x) ? str(x) : cask(x)->str; } }
 if (c->clip && !c->cfz) {                       // the first body: a finalizer for the screen
  if (!ok(g = have(g, Width(struct fz)))) return g;
  c = scr_ok(g->sp[0]), c->cfz = 1;
  struct fz *z = bump(g, Width(struct fz));
  z->p = cell(g->sp[0]), z->fn = scr_fin, z->next = g->fz, g->fz = z; }
 g->sp[1] = i == n ? g->sp[0] : putcharm(i);
 return g; }

// (scribe scr x): the hot path, one call per pty read
static lvm(lvm_scribe) {
 Pack(g);
 g = scr_pour(g);
 if (!ok(g)) love_musttail return Ap(_lvm_raise, g);
 Unpack(g);
 Sp += 1; Ip += 1; love_musttail return Continue(); }

// glass, wet and tilepx answer 32-bit words, past a 32-bit word's charms: each reserves its bignum
static lvm(lvm_glass) {
 Have(wbig_req);
 struct cb *c = scr_ok(Sp[0]);
 word out = ZeroPoint;
 if (c && (Sp[1] & 1) && (Sp[2] & 1)) {
  intptr_t const k = getcharm(Sp[2]);
  struct cb_cell const *e = cb_at(c, getcharm(Sp[1]));
  if (e && k >= 0 && k < cb_clun + 2) {
   uint32_t const *v = cb_clu(c, e->g);
   out = mk_uword(&Hp, k == 0 ? (v ? (e->g & 0xffe00000u) | cb_cp(v[0]) : e->g) : k == 1 ? e->fg & ~cb_soft : k == 2 ? e->bg
                  : v ? cb_cp(v[k - 2]) : 0u); } }
 Sp[2] = out;
 Sp += 2; Ip += 1; love_musttail return Continue(); }

// (gaze scr k): no allocation, so a render loop polls for free
static lvm(lvm_gaze) {
 struct cb *c = scr_ok(Sp[0]);
 word out = ZeroPoint;
 if (c && (Sp[1] & 1)) switch (getcharm(Sp[1])) {
  case 0: out = putcharm(c->wpos); break;
  case 1: out = putcharm(c->rows); break;
  case 2: out = putcharm(c->cols); break;
  case 3: out = putcharm(c->flag); break;
  case 4: out = putcharm(c->top);  break;
  case 5: out = putcharm(c->bot);  break;
  case 6: out = putcharm(c->cw);   break;
  case 7: out = putcharm(c->ch);   break;
  case 8: out = putcharm(c->view); break;
  case 9: out = putcharm(c->hn);   break;
  case 10: out = putcharm(c->sel0); break;
  case 11: out = putcharm(c->sel1); break;
  case 12: out = putcharm(c->clip ? cb_clipn : 0); break;
  case 13: out = putcharm(c->nokeys); break;
  default: break; }
 Sp[1] = out;
 Sp += 1; Ip += 1; love_musttail return Continue(); }

static lvm(lvm_peer) {
 struct cb *c = scr_ok(Sp[0]);
 word out = ZeroPoint;
 if (c && (Sp[1] & 1)) {
  intptr_t const n = getcharm(Sp[1]);
  cb_peer(c, n < 0 ? 0u : n > (intptr_t) c->hn ? c->hn : (uint32_t) n);
  out = putcharm(c->view); }
 Sp[1] = out;
 Sp += 1; Ip += 1; love_musttail return Continue(); }

// (wet scr k): rows 32k..32k+31; bit 255 stands for row 255 and past
static lvm(lvm_damage) {
 Have(wbig_req);
 struct cb *c = scr_ok(Sp[0]);
 word out = ZeroPoint;
 if (c && (Sp[1] & 1)) {
  intptr_t k = getcharm(Sp[1]);
  if (k >= 0 && k < 8) {
   out = mk_uword(&Hp, c->dmg[k]);
   c->dmg[k] = 0; } }
 Sp[1] = out;
 Sp += 1; Ip += 1; love_musttail return Continue(); }

static lvm(lvm_tilepx) {
 Have(wbig_req);
 struct cb *c = scr_ok(Sp[0]);
 word out = ZeroPoint;
 if (c && (Sp[1] & 1) && (Sp[2] & 1) && (Sp[3] & 1)) {
  struct cb_cell const *e = cb_at(c, getcharm(Sp[1]));
  intptr_t const x = getcharm(Sp[2]), y = getcharm(Sp[3]);
  if (e && x >= 0 && y >= 0 && x < c->cw && y < c->ch) {
   uint32_t const eg = e->g;
   struct cb_img const *im = eg & cb_pic ? cb_img(c, cb_tslot(eg)) : 0;
   if (im) {
    uint32_t const X = cb_ttx(eg) * c->cw + (uint32_t) x, Y = cb_tty(eg) * c->ch + (uint32_t) y;
    out = mk_uword(&Hp, cb_ipick(c, im, X, Y)); } } }
 Sp[3] = out;
 Sp += 3; Ip += 1; love_musttail return Continue(); }

// the bytes of a string or cask, or 0
static struct str *nif_bytes(word x) {
 if (x & 1) return 0;
 if (strp(x)) return str(x);
 if (((union u*) x)->ap == lvm_cask) return ((struct cask*) x)->str;
 return 0; }

// (dye ..): the kernel framebuffer's draw, clipped to buf; a font failing its vetting is
// none. no allocation, so every pointer holds
static lvm(lvm_dye) {
 struct cb *c = scr_ok(Sp[0]);
 struct str *b = cask_str(Sp[1]);
 word out = ZeroPoint;
 if (c && b && (Sp[2] & 1) && (Sp[3] & 1) && intp(Sp[4])) {
  intptr_t const w = getcharm(Sp[2]), row = getcharm(Sp[3]);
  uint32_t const cur = charmp(Sp[4]) && getcharm(Sp[4]) < 0 ? ~0u : (uint32_t) toint(Sp[4]);   // a 32-bit word's colour may be a bignum
  if (w > 0 && row >= 0 && row < c->rows) {
   struct str *f = nif_bytes(Sp[5]);
   uint8_t const *qf = f && cb_font_ok((uint8_t const*) f->bytes, f->len) ? (uint8_t const*) f->bytes : 0;
   struct cb_paper const p = { (uint32_t*) b->bytes, (uintptr_t) w, (uintptr_t) w, b->len / 4u / (uintptr_t) w, 1 };
   struct font const ft = { (uint8_t const*) cleat_8x16, 8, 16 };
   cb_paint(&p, c, &ft, qf, (uint16_t) row, 0, 0, cur);
   out = Sp[0]; } }
 Sp[5] = out;
 Sp += 5; Ip += 1; love_musttail return Continue(); }

static lvm(lvm_fontrow) {
 word f = Sp[0], out = ZeroPoint;
 struct str *s = 0;
 if (f == ZeroPoint && (Sp[1] & 1) && (Sp[2] & 1)) {
  intptr_t cp = getcharm(Sp[1]), r = getcharm(Sp[2]);
  int k = cp < 0 ? -1 : cp < 0x80 ? (int) cp : cb_437x((uint32_t) cp);
  if (cp >= 0 && r >= 0 && r < 16) out = putcharm((uintptr_t) cleat_8x16[k < 0 ? 0xfe : k][r] << 8);
  Sp[2] = out;
  Sp += 2; Ip += 1; love_musttail return Continue(); }
 if (!(f & 1) && strp(f)) s = str(f);
 else if (caskp(f)) s = cask(f)->str;
 if (s && (Sp[1] & 1) && (Sp[2] & 1) && cb_font_ok((uint8_t const*) s->bytes, s->len)) {
  intptr_t cp = getcharm(Sp[1]), r = getcharm(Sp[2]);
  uint8_t const *g = cp >= 0 && r >= 0 && r < 16
                     ? cb_font_rows((uint8_t const*) s->bytes, (uint32_t) cp) : 0;
  if (g) out = putcharm((uintptr_t) g[2 * r] | (uintptr_t) g[2 * r + 1] << 8); }
 Sp[2] = out;
 Sp += 2; Ip += 1; love_musttail return Continue(); }

// (reply scr)'s body, g packed: the queue drains to a stack buffer before have moves the screen
love_noinline static struct g *host_reply(struct g *g) {
 struct cb *c = scr_ok(g->sp[0]);
 uint8_t buf[cb_outn];
 int n = c ? cb_reply(c, buf) : 0;
 if (!n) { g->sp[0] = ZeroPoint; return g; }
 if (!ok(g = have(g, (uintptr_t) n * Width(struct chain)))) return g;
 word tail = ZeroPoint;
 for (int i = n; i-- > 0;) {
  struct chain *w = ini_chain((struct chain*) bump(g, Width(struct chain)),
                                   putcharm(buf[i]), tail);
  tail = word(w); }
 g->sp[0] = tail;
 return g; }

// the app forwards these to the pty master
static lvm(lvm_reply) {
 Pack(g);
 g = host_reply(g);
 if (!ok(g)) love_musttail return Ap(_lvm_raise, g);
 Unpack(g);
 Ip += 1; love_musttail return Continue(); }

// (mouse ..): the bytes are laid before Have, which may move the screen
static lvm(lvm_mouse) {
 struct cb *c = scr_ok(Sp[0]);
 uint8_t buf[cb_mousen];
 uint32_t n = 0;
 if (c && (Sp[1] & Sp[2] & Sp[3] & Sp[4] & 1) && getcharm(Sp[1]) >= 0 && getcharm(Sp[2]) >= 0
     && getcharm(Sp[3]) >= 0 && getcharm(Sp[4]) >= 0)
  n = cb_mouse(c, buf, (uint32_t) getcharm(Sp[1]), (uint32_t) getcharm(Sp[2]),
               (uint32_t) getcharm(Sp[3]), (uint32_t) getcharm(Sp[4]));
 if (!n) Sp[4] = word(EmptyString);
 else {
  Have(str_width(n));
  struct str *s = ini_str(str(Hp), n); Hp += str_width(n);
  memcpy(txt(s), buf, n);
  Sp[4] = word(s); }
 Sp += 4; Ip += 1; love_musttail return Continue(); }

// ..whether any of n pixels is unset
static int cb_unset(uint32_t const *px, uintptr_t n) {
 for (uintptr_t i = 0; i < n; i++) if (!(px[i] >> 24)) return 1;
 return 0; }

// (picture ..): pixels laid straight from the store, counted first for Have
static lvm(lvm_picture) {
 struct cb *c = scr_ok(Sp[0]);
 struct cb_img const *im = c && (Sp[1] & Sp[2] & 1) && getcharm(Sp[1]) > 0 && getcharm(Sp[1]) < cb_nimg
                           ? cb_img(c, (uint32_t) getcharm(Sp[1])) : 0;
 intptr_t const k = (Sp[2] & 1) ? getcharm(Sp[2]) : -1;
 word out = ZeroPoint;
 if (im && k >= 0 && k < 3) out = putcharm(k == 0 ? im->w : k == 1 ? im->h : im->gen);
 else if (im && (k == 5 || k == 6)) out = putcharm(k == 5 ? cb_iw(im) : cb_ih(im));
 else if (im && (k == 3 || k == 7) && (uint64_t) im->off + (uint64_t) im->w * im->h <= (c->sn - cb_shead) / 4u
          && !(k == 7 && cb_unset(cb_ipx(c) + im->off, (uintptr_t) im->w * im->h))) {
  static char const abc[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
  uint32_t const bp = k == 3 ? 4u : 3u;
  uintptr_t const nb = (uintptr_t) im->w * im->h * bp, n = (nb + 2) / 3 * 4;
  Have(str_width(n));
  struct str *s = ini_str(str(Hp), n); Hp += str_width(n);
  uint32_t const *px = cb_ipx(c) + im->off;
  uint8_t *o = (uint8_t*) txt(s);
  uint32_t acc = 0, got = 0;
  for (uintptr_t i = 0; i < nb; i++) {
   uint32_t const v = px[i / bp], j = i % bp;
   acc = acc << 8 | (j == 0 ? v >> 16 & 255u : j == 1 ? v >> 8 & 255u : j == 2 ? v & 255u : v >> 24 ? 255u : 0u);
   if (++got == 3) {
    *o++ = (uint8_t) abc[acc >> 18 & 63], *o++ = (uint8_t) abc[acc >> 12 & 63];
    *o++ = (uint8_t) abc[acc >> 6 & 63], *o++ = (uint8_t) abc[acc & 63], acc = got = 0; } }
  if (got) {
   acc <<= 8 * (3 - got);
   *o++ = (uint8_t) abc[acc >> 18 & 63], *o++ = (uint8_t) abc[acc >> 12 & 63];
   *o++ = got == 2 ? (uint8_t) abc[acc >> 6 & 63] : '=', *o++ = '='; }
  out = word(s); }
 else if (im && k == 4 && (uint64_t) im->off + (uint64_t) im->w * im->h <= (c->sn - cb_shead) / 4u) {
  uintptr_t const n = (uintptr_t) im->w * im->h;
  Have(str_width(n * 4));
  struct str *s = ini_str(str(Hp), n * 4); Hp += str_width(n * 4);
  uint32_t const *px = cb_ipx(c) + im->off;
  uint8_t *o = (uint8_t*) txt(s);
  for (uintptr_t i = 0; i < n; i++, o += 4)
   o[0] = (uint8_t) (px[i] >> 16), o[1] = (uint8_t) (px[i] >> 8), o[2] = (uint8_t) px[i], o[3] = px[i] >> 24 ? 255u : 0u;
  out = word(s); }
 Sp[2] = out;
 Sp += 2; Ip += 1; love_musttail return Continue(); }

static lvm(lvm_select) {
 struct cb *c = scr_ok(Sp[0]);
 word out = ZeroPoint;
 if (c && (Sp[1] & Sp[2] & Sp[3] & 1)) {
  intptr_t const u = getcharm(Sp[3]);
  cb_select(c, getcharm(Sp[1]), getcharm(Sp[2]), u < 0 ? 3u : (uint32_t) u);
  out = Sp[0]; }
 Sp[3] = out;
 Sp += 3; Ip += 1; love_musttail return Continue(); }

// (copied scr a b): counted first, as pasted is
static lvm(lvm_copied) {
 struct cb *c = scr_ok(Sp[0]);
 if (!c || !(Sp[1] & Sp[2] & 1)) { Sp[2] = ZeroPoint; Sp += 2; Ip += 1; love_musttail return Continue(); }
 intptr_t const a = getcharm(Sp[1]), b = getcharm(Sp[2]);
 uintptr_t const n = cb_copied(c, 0, a, b);
 Have(str_width(n));
 struct str *s = ini_str(str(Hp), n); Hp += str_width(n);
 cb_copied(c, (uint8_t*) txt(s), a, b);
 Sp[2] = word(s);
 Sp += 2; Ip += 1; love_musttail return Continue(); }

// (clipped scr): read once, after Have, whose restart only asks again
static lvm(lvm_clipped) {
 struct cb *c = scr_ok(Sp[0]);
 if (!c || c->cst != 3) { Sp[0] = ZeroPoint; Ip += 1; love_musttail return Continue(); }
 uintptr_t const n = c->cn;
 Have(str_width(n));
 c = scr_ok(Sp[0]);
 struct str *s = ini_str(str(Hp), n); Hp += str_width(n);
 memcpy(txt(s), c->clip, n), scr_unclip(c);
 Sp[0] = word(s);
 Ip += 1; love_musttail return Continue(); }

// (pasted scr s): counted first, so Have's restart repeats nothing but the count
static lvm(lvm_pasted) {
 struct cb *c = scr_ok(Sp[0]);
 if (!c || !strp(Sp[1])) { Sp[1] = ZeroPoint; Sp += 1; Ip += 1; love_musttail return Continue(); }
 struct str *in = str(Sp[1]);
 uintptr_t const n = cb_pasted(c, 0, (uint8_t const*) txt(in), len(in));
 Have(str_width(n));
 struct str *s = ini_str(str(Hp), n); Hp += str_width(n);
 cb_pasted(c, (uint8_t*) txt(s), (uint8_t const*) txt(in), len(in));
 Sp[1] = word(s);
 Sp += 1; Ip += 1; love_musttail return Continue(); }

// limn's row in C: pn[0] the face (-1 none said yet), 1 the fg, 2 the bg; stops at a
// picture's tile, which limn.l paints its own way. o 0 only counts
static uintptr_t limn_s(uint8_t *o, uintptr_t at, char const *s) {
 for (; *s; s++, at++) if (o) o[at] = (uint8_t) *s;
 return at; }
static uintptr_t limn_n(uint8_t *o, uintptr_t at, uint32_t v) {
 char b[10]; int i = 0;
 do b[i++] = (char) ('0' + v % 10), v /= 10; while (v);
 while (i--) { if (o) o[at] = (uint8_t) b[i]; at++; }
 return at; }
static uintptr_t limn_u8(uint8_t *o, uintptr_t at, uint32_t cp) {
 uint8_t b[4]; int n;
 if (!cp) cp = ' ';
 if (cp < 0x80) b[0] = (uint8_t) cp, n = 1;
 else if (cp < 0x800) b[0] = (uint8_t) (0xc0 | cp >> 6), b[1] = (uint8_t) (0x80 | (cp & 63)), n = 2;
 else if (cp < 0x10000) b[0] = (uint8_t) (0xe0 | cp >> 12), b[1] = (uint8_t) (0x80 | (cp >> 6 & 63)),
                        b[2] = (uint8_t) (0x80 | (cp & 63)), n = 3;
 else b[0] = (uint8_t) (0xf0 | cp >> 18), b[1] = (uint8_t) (0x80 | (cp >> 12 & 63)),
      b[2] = (uint8_t) (0x80 | (cp >> 6 & 63)), b[3] = (uint8_t) (0x80 | (cp & 63)), n = 4;
 for (int i = 0; i < n; i++, at++) if (o) o[at] = b[i];
 return at; }
// an rgb that is exactly an entry of xterm's cube (16-231) or grey ramp (232-255): its index,
// else -1. 0-15 are left alone, as terminal themes move them
static int limn_x256(uint32_t v) {
 uint32_t const x[3] = { v >> 16 & 255, v >> 8 & 255, v & 255 };
 if (x[0] == x[1] && x[1] == x[2] && x[0] >= 8 && x[0] <= 238 && (x[0] - 8) % 10 == 0) return 232 + (int) ((x[0] - 8) / 10);
 int n = 0;
 for (int i = 0; i < 3; i++) {
  if (x[i] && (x[i] < 95 || (x[i] - 95) % 40)) return -1;
  n = n * 6 + (x[i] ? (int) (x[i] - 95) / 40 + 1 : 0); }
 return 16 + n; }
// a colour word's SGR, base 38 for the fg and 48 for the bg; an rgb on xterm's palette by its
// index, which says the same colour shorter
static uintptr_t limn_ink(uint8_t *o, uintptr_t at, uint32_t base, uint32_t k) {
 uint32_t const v = k & 0xffffffu;
 int const x = (k >> 24 & 3) == cb_rgb ? limn_x256(v) : -1;
 if (x >= 0) return limn_n(o, limn_s(o, limn_n(o, at, base), ";5;"), (uint32_t) x);
 switch (k >> 24 & 3) {
  case cb_idx: return limn_n(o, limn_s(o, limn_n(o, at, base), ";5;"), v);
  case cb_rgb: at = limn_s(o, limn_n(o, at, base), ";2;");
   at = limn_s(o, limn_n(o, at, v >> 16), ";");
   return limn_n(o, limn_s(o, limn_n(o, at, v >> 8 & 255), ";"), v & 255);
  default: return limn_n(o, at, base + 1); } }
// a pen said from pn's: whole from zero, or (delta) as faces off and on and the inks that changed.
// bold and dim go off together (22), so one of them kept is said again
static uintptr_t limn_pen(uint8_t *o, uintptr_t at, intptr_t const pn[3], intptr_t fa, intptr_t fg, intptr_t bg, int delta) {
 static uint8_t const bit[8] = { cb_bold, cb_dim, cb_ital, cb_under, cb_blink, cb_rev, cb_hide, cb_strike };
 static char const *const on[8] = { ";1", ";2", ";3", ";4", ";5", ";7", ";8", ";9" };
 static char const *const off[8] = { ";22", ";22", ";23", ";24", ";25", ";27", ";28", ";29" };
 if (!delta) {
  at = limn_s(o, at, "\033[0");
  for (int b = 0; b < 8; b++) if (fa & bit[b]) at = limn_s(o, at, on[b]);
  at = limn_ink(o, limn_s(o, at, ";"), 38, (uint32_t) fg);
  return limn_s(o, limn_ink(o, limn_s(o, at, ";"), 48, (uint32_t) bg), "m"); }
 char const *sep = "\033[";
 intptr_t cur = pn[0];
 for (int b = 1; b < 8; b++)
  if (cur & ~fa & bit[b] || (b == 1 && cur & ~fa & cb_bold)) {
   at = limn_s(o, limn_s(o, at, sep), off[b] + 1), sep = ";";
   cur &= b == 1 ? ~(intptr_t) (cb_bold | cb_dim) : ~(intptr_t) bit[b]; }
 for (int b = 0; b < 8; b++) if (fa & bit[b] && !(cur & bit[b])) at = limn_s(o, limn_s(o, at, sep), on[b] + 1), sep = ";";
 if (pn[1] != fg) at = limn_ink(o, limn_s(o, at, sep), 38, (uint32_t) fg), sep = ";";
 if (pn[2] != bg) at = limn_ink(o, limn_s(o, at, sep), 48, (uint32_t) bg);
 return limn_s(o, at, "m"); }
static uintptr_t limn_cells(struct cb const *c, uint8_t *o, intptr_t k, intptr_t n, intptr_t pn[3], intptr_t *took) {
 uintptr_t at = 0;
 intptr_t i = 0, ts = n;
 // a tail of plain blanks on one ground, four or more, is erased (ECH) where it starts
 for (; ts > 0; ts--) {
  struct cb_cell const *e = cb_at(c, k + ts - 1), *z = cb_at(c, k + n - 1);
  if (!e || cb_clu(c, e->g) || e->bg != z->bg) break;
  uint32_t g = e->g;
  if (c->sel0 <= k + ts - 1 && k + ts - 1 < c->sel1) g ^= (uint32_t) cb_rev << 24;
  if ((cb_cp(g) && cb_cp(g) != ' ') || g & 0x00e00000u || (g >> 24) & (cb_rev | cb_under | cb_strike)) break; }
 if (n - ts < 4) ts = n;
 for (; i < n; i++) {
  struct cb_cell const *e = cb_at(c, k + i);
  if (!e) continue;
  uint32_t const *v = cb_clu(c, e->g);
  uint32_t g = v ? (e->g & 0xffe00000u) | cb_cp(v[0]) : e->g;
  if (c->sel0 <= k + i && k + i < c->sel1) g ^= (uint32_t) cb_rev << 24;
  if (cb_wide(g) == cb_tail) continue;
  if (g & cb_pic) break;
  intptr_t const fa = g >> 24, fg = e->fg & ~cb_soft & 0x3ffffffu, bg = e->bg;
  if (pn[0] != fa || pn[1] != fg || pn[2] != bg) {   // a pen known: the shorter of a delta and a respec
   int const d = pn[0] >= 0 && limn_pen(0, 0, pn, fa, fg, bg, 1) < limn_pen(0, 0, pn, fa, fg, bg, 0);
   at = limn_pen(o, at, pn, fa, fg, bg, d);
   pn[0] = fa, pn[1] = fg, pn[2] = bg; }
  if (i == ts) { at = limn_s(o, limn_n(o, limn_s(o, at, "\033["), (uint32_t) (n - ts)), "X"); i = n; break; }
  int const vs = cb_wide(g) == cb_lead && v && cb_cp(v[1]);
  if (vs) at = limn_s(o, at, "\033[2X\0337");
  at = limn_u8(o, at, cb_cp(g));
  for (int m = 1; v && m < cb_clun && cb_cp(v[m]); m++) at = limn_u8(o, at, cb_cp(v[m]));
  if (vs) at = limn_s(o, at, "\0338\033[2C"); }
 *took = i;
 return at; }

// (limned ..): counted, then laid after have, which may move the screen
love_noinline static struct g *host_limned(struct g *g) {
 word *a = g->sp;
 struct cb *c = scr_ok(a[0]);
 if (!c || !(a[1] & a[2] & a[3] & a[4] & a[5] & 1)) { a[0] = ZeroPoint; return g; }
 intptr_t const k = getcharm(a[1]), n = getcharm(a[2]);
 intptr_t pn[3] = { getcharm(a[3]), getcharm(a[4]), getcharm(a[5]) }, took = 0;
 uintptr_t const len = limn_cells(c, 0, k, n, pn, &took);
 if (!ok(g = have(g, str_width(len) + 5 * chain_req))) return g;
 a = g->sp, c = scr_ok(a[0]);
 pn[0] = getcharm(a[3]), pn[1] = getcharm(a[4]), pn[2] = getcharm(a[5]);
 struct str *s = ini_str(bump(g, str_width(len)), len);
 limn_cells(c, (uint8_t*) txt(s), k, n, pn, &took);
 intptr_t const tail[4] = { took, pn[0], pn[1], pn[2] };
 word l = ZeroPoint;
 for (int i = 4; i-- > 0;) l = word(ini_chain((struct chain*) bump(g, chain_req), putcharm(tail[i]), l));
 a[0] = word(ini_chain((struct chain*) bump(g, chain_req), word(s), l));
 return g; }
static lvm(lvm_limned) { LvmCallp(g, 5, host_limned) }

// --- the sheet: a pane's glass as the outer terminal holds it, at row0 col0 there: each cell's
// key as limnd said it (~0 unknown), and the cursor and pen the terminal was left in (-1
// unknown). wide: the pane spans the terminal, so EL reaches its edge and a scroll moves only
// its rows; at col0 0, CR and CR LF reach its first column
struct sheet { uint32_t rows, cols, row0, col0, wide; int32_t cr, cc, pn[3]; uint32_t k[][4]; };
#define sht_m1 0x74656873u   // "shet"
static struct sheet *sheet_ok(word x) {
 struct str *s = state_str(x);
 uint32_t const *m = s && s->len >= scr_head + sizeof(struct sheet) ? (uint32_t const*) s->bytes : 0;
 return m && m[0] == scr_m0 && m[1] == sht_m1 ? (struct sheet*) (s->bytes + scr_head) : 0; }

// grid cell i's key: the glyph word as seen (a selection reverses it), fg, bg, and what the
// word does not say: a cluster's marks hashed, a picture's gen. 0 for no cell
static int limn_blank(uint32_t const kk[4]);
// a face a blank shows: reverse, underline, strike
#define limn_shows ((uint32_t) (cb_rev | cb_under | cb_strike))
// a blank's fg: none shows, so any pen will do
#define limn_any (~0u)
static int limn_key(struct cb const *c, intptr_t i, uint32_t kk[4]) {
 struct cb_cell const *e = cb_at(c, i);
 if (!e) return 0;
 uint32_t const *v = cb_clu(c, e->g);
 uint32_t g = e->g, x = 0;
 if (c->sel0 <= i && i < c->sel1) g ^= (uint32_t) cb_rev << 24;
 if (v) for (int m = 0; m < cb_clun; m++) x = (x ^ v[m]) * 16777619u;
 else if (g & cb_pic) { struct cb_img const *im = cb_img(c, cb_tslot(g)); x = im ? im->gen : 0; }
 kk[0] = g, kk[1] = e->fg & ~cb_soft & 0x3ffffffu, kk[2] = e->bg, kk[3] = x;
 if (limn_blank(kk)) kk[0] = ' ', kk[1] = limn_any;   // one key for every blank on a ground
 return 1; }
// a blank an erase says as well: no glyph, one column, no face that shows on a blank
static int limn_blank(uint32_t const kk[4]) {
 uint32_t const g = kk[0];
 return (!cb_cp(g) || cb_cp(g) == ' ') && !(g & 0x00e00000u) && !((g >> 24) & limn_shows); }
static int limn_lead(uint32_t const *s) { return s[0] != ~0u && cb_wide(s[0]) == cb_lead; }
static void limn_lose(struct sheet *h, uint32_t row, uint32_t t) {
 if (t < h->cols) for (int j = 0; j < 4; j++) h->k[row * h->cols + t][j] = ~0u; }

// the pen taken to a key's, the shorter of a delta and a respec when one is known. a blank
// keeps the fg and faces held, but those that show on it
static uintptr_t limn_to(uint8_t *o, uintptr_t at, intptr_t pn[3], uint32_t const kk[4]) {
 int const any = kk[1] == limn_any, held = pn[0] >= 0;
 intptr_t const fa = any ? (held ? pn[0] & ~(intptr_t) limn_shows : 0) : kk[0] >> 24,
                fg = any ? (held ? pn[1] : 0) : kk[1], bg = kk[2];
 if (pn[0] == fa && pn[1] == fg && pn[2] == bg) return at;
 int const d = pn[0] >= 0 && limn_pen(0, 0, pn, fa, fg, bg, 1) < limn_pen(0, 0, pn, fa, fg, bg, 0);
 at = limn_pen(o, at, pn, fa, fg, bg, d);
 pn[0] = fa, pn[1] = fg, pn[2] = bg;
 return at; }
// a glyph word said: a cluster whole, a wide lead with more to it erased first and stepped past
static uintptr_t limn_glyph(struct cb const *c, uint8_t *o, uintptr_t at, uint32_t g0) {
 uint32_t const *v = cb_clu(c, g0);
 uint32_t const g = v ? (g0 & 0xffe00000u) | cb_cp(v[0]) : g0;
 int const vs = cb_wide(g) == cb_lead && v && cb_cp(v[1]);
 if (vs) at = limn_s(o, at, "\033[2X\0337");
 at = limn_u8(o, at, cb_cp(g));
 for (int m = 1; v && m < cb_clun && cb_cp(v[m]); m++) at = limn_u8(o, at, cb_cp(v[m]));
 if (vs) at = limn_s(o, at, "\0338\033[2C");
 return at; }

// the cursor taken to sheet column t of row: kept, a short run of plain cells in the pen held
// said again, CUF, CR, CR LF, else CUP. base is the grid cell at the row's column 0, and every
// cell between the cursor and t shows its key, so the run needs no sheet
static uintptr_t limn_move(struct cb const *c, struct sheet const *h, uint8_t *o, uintptr_t at, int32_t *cr,
                           int32_t *cc, intptr_t const pn[3], uint32_t row, uint32_t t, intptr_t base) {
 if (*cr == (int32_t) row && *cc == (int32_t) t) return at;
 if (*cr == (int32_t) row && *cc >= 0 && (uint32_t) *cc < t && t - (uint32_t) *cc <= 3) {
  uint32_t kk[4], j = (uint32_t) *cc;
  for (; j < t; j++)
   if (!limn_key(c, base + j, kk) || cb_cp(kk[0]) >= 0x80 || kk[0] & 0x00e00000u || kk[3] || kk[2] != pn[2]
       || (kk[1] == limn_any ? pn[0] < 0 || pn[0] & limn_shows : (intptr_t) (kk[0] >> 24) != pn[0] || kk[1] != pn[1])) break;
  if (j == t) {
   for (j = (uint32_t) *cc; j < t; j++) limn_key(c, base + j, kk), at = limn_u8(o, at, cb_cp(kk[0]));
   *cc = (int32_t) t;
   return at; } }
 if (*cr == (int32_t) row && *cc >= 0 && (uint32_t) *cc < t && (uint32_t) *cc < h->cols) {
  at = limn_s(o, at, "\033[");
  if (t - (uint32_t) *cc > 1) at = limn_n(o, at, t - (uint32_t) *cc);
  at = limn_s(o, at, "C"); }
 else if (!h->col0 && t == 0 && *cr == (int32_t) row) at = limn_s(o, at, "\r");
 else if (!h->col0 && t == 0 && *cr >= 0 && (uint32_t) *cr + 1 == row) at = limn_s(o, at, "\r\n");
 else {
  at = limn_n(o, limn_s(o, at, "\033["), h->row0 + row + 1);
  if (h->col0 + t) at = limn_n(o, limn_s(o, at, ";"), h->col0 + t + 1);
  at = limn_s(o, at, "H"); }
 *cr = (int32_t) row, *cc = (int32_t) t;
 return at; }

// grid cells k..k+n-1 into sheet row from column q, said only where they differ from it. a
// tile that differs is bare ground under kitty (pk 1), a run of them one pen and spaces; pk 0
// stops there, the cursor on it, for limn.l to paint; pk 2 steps over tiles. o 0 only counts,
// and changes nothing: so no choice reads a sheet cell this pass has written, and a wide char
// a write breaks is carried as force
static uintptr_t limn_diff(struct cb const *c, struct sheet *h, uint8_t *o, intptr_t k, intptr_t n,
                           uint32_t row, uint32_t q, intptr_t pk, intptr_t *took) {
 uintptr_t at = 0;
 int32_t cr = h->cr, cc = h->cc;
 intptr_t pn[3] = { h->pn[0], h->pn[1], h->pn[2] }, force = -1, i = 0;
 intptr_t const base = k - (intptr_t) q,
                m = row < h->rows && q < h->cols ? (n < (intptr_t) (h->cols - q) ? n : (intptr_t) (h->cols - q)) : 0;
 *took = n;
 for (; i < m; i++) {
  uint32_t const t = q + (uint32_t) i, *s = h->k[row * h->cols + t];
  uint32_t kk[4];
  if (!limn_key(c, k + i, kk) || cb_wide(kk[0]) == cb_tail || (kk[0] & cb_pic && pk == 2)) continue;
  if ((intptr_t) t != force && !memcmp(kk, s, sizeof kk)) continue;
  at = limn_move(c, h, o, at, &cr, &cc, pn, row, t, base);
  if (kk[0] & cb_pic && pk == 1) {          // kitty's picture lies under: the cell is its bare ground
   uint32_t const bk[4] = { ' ', limn_any, kk[2], 0 };
   int const brk = limn_lead(s);
   at = limn_s(o, limn_to(o, at, pn, bk), " ");
   if (o) {
    if (t > 0 && cb_wide(s[0]) == cb_tail && s[0] != ~0u) limn_lose(h, row, t - 1);
    if (brk) limn_lose(h, row, t + 1);
    memcpy(h->k[row * h->cols + t], kk, sizeof kk); }
   force = brk ? (intptr_t) t + 1 : -1;
   cc = (int32_t) t + 1;
   continue; }
  if (kk[0] & cb_pic) {                     // limn.l paints the tile, in a pen of its own
   force = limn_lead(s) ? (intptr_t) t + 1 : force;
   if (o) {
    if (limn_lead(s)) limn_lose(h, row, t + 1);
    memcpy(h->k[row * h->cols + t], kk, sizeof kk); }
   cc = (int32_t) t + 1, pn[0] = pn[1] = pn[2] = -1, *took = i;
   break; }
  if (limn_blank(kk)) {                     // a run of changed blanks on one ground: erased
   intptr_t e = i + 1;
   uint32_t ek[4];
   while (e < m && limn_key(c, k + e, ek) && limn_blank(ek) && ek[2] == kk[2]
          && ((intptr_t) (q + e) == force || memcmp(ek, h->k[row * h->cols + q + e], sizeof ek))) e++;
   intptr_t x = e;                            // ..and on through blanks already there, to the edge
   while (x < m && limn_key(c, k + x, ek) && limn_blank(ek) && ek[2] == kk[2]) x++;
   int const edge = h->wide && q + (uint32_t) x == h->cols;
   if (edge) e = x;
   if ((edge && e - i >= 3) || e - i >= 5) {
    uint32_t const *z = h->k[row * h->cols + q + e - 1];
    int const brk = !edge && limn_lead(z);
    at = limn_to(o, at, pn, kk);
    at = edge ? limn_s(o, at, "\033[K") : limn_s(o, limn_n(o, limn_s(o, at, "\033["), (uint32_t) (e - i)), "X");
    if (o) {
     if (t > 0 && cb_wide(s[0]) == cb_tail && s[0] != ~0u) limn_lose(h, row, t - 1);
     if (brk) limn_lose(h, row, q + (uint32_t) e);
     for (intptr_t j = i; j < e; j++) limn_key(c, k + j, ek), memcpy(h->k[row * h->cols + q + j], ek, sizeof ek); }
    force = brk ? (intptr_t) q + e : -1;
    i = e - 1;
    continue; } }
  int const wide = cb_wide(kk[0]) == cb_lead && t + 1 < h->cols;
  uint32_t const *nx = wide ? h->k[row * h->cols + t + 1] : s;
  int const brk = limn_lead(nx);             // a lead under the cell this one ends in: its tail goes
  at = limn_glyph(c, o, limn_to(o, at, pn, kk), kk[0]);
  if (o) {
   if (t > 0 && cb_wide(s[0]) == cb_tail && s[0] != ~0u) limn_lose(h, row, t - 1);
   if (brk) limn_lose(h, row, t + (wide ? 2 : 1));
   memcpy(h->k[row * h->cols + t], kk, sizeof kk);
   if (wide) {
    uint32_t tk[4];
    if (limn_key(c, k + i + 1, tk)) memcpy(h->k[row * h->cols + t + 1], tk, sizeof tk);
    else limn_lose(h, row, t + 1); } }
  force = brk ? (intptr_t) t + (wide ? 2 : 1) : -1;
  cc = (int32_t) (t + (cb_wide(kk[0]) == cb_lead ? 2 : 1));
  if ((uint32_t) cc > h->cols) cc = (int32_t) h->cols; }
 if (o) h->cr = cr, h->cc = cc, h->pn[0] = (int32_t) pn[0], h->pn[1] = (int32_t) pn[1], h->pn[2] = (int32_t) pn[2];
 return at; }

// (sheet rows cols row0 col0 wide) -> sh: every cell, the cursor and the pen unknown
love_noinline static struct g *host_sheet(struct g *g) {
 word *a = g->sp;
 if (!(a[0] & a[1] & a[2] & a[3] & a[4] & 1)) return a[0] = ZeroPoint, g;
 intptr_t const r = getcharm(a[0]), k = getcharm(a[1]), r0 = getcharm(a[2]), k0 = getcharm(a[3]);
 if (r < 1 || k < 1 || r > 65535 || k > 65535 || r * k > (intptr_t) 1 << 22 || r0 < 0 || k0 < 0 || r0 > 65535 || k0 > 65535)
  return a[0] = ZeroPoint, g;
 uint32_t const wide = getcharm(a[4]) > 0 && k0 == 0;
 uintptr_t const n = scr_head + sizeof(struct sheet) + (uintptr_t) r * (uintptr_t) k * 16u;
 union u *o = new_state(&g, n, 0);
 if (!o) return g;
 struct str *s = ((struct state*) o)->str;
 ((uint32_t*) s->bytes)[0] = scr_m0, ((uint32_t*) s->bytes)[1] = sht_m1;
 struct sheet *h = (struct sheet*) (s->bytes + scr_head);
 h->rows = (uint32_t) r, h->cols = (uint32_t) k, h->row0 = (uint32_t) r0, h->col0 = (uint32_t) k0, h->wide = wide;
 h->cr = h->cc = -1, h->pn[0] = h->pn[1] = h->pn[2] = -1;
 memset(h->k, 0xff, (uintptr_t) r * (uintptr_t) k * 16u);
 return g->sp[0] = word(o), g; }
static lvm(lvm_sheet) { LvmCallp(g, 4, host_sheet) }

// (blur sh k) -> sh: what else was said to the terminal moved its cursor (k 1), its pen (2), or both (3)
static lvm(lvm_blur) {
 struct sheet *h = sheet_ok(Sp[0]);
 intptr_t const k = (Sp[1] & 1) ? getcharm(Sp[1]) : 0;
 if (h && k & 1) h->cr = h->cc = -1;
 if (h && k & 2) h->pn[0] = h->pn[1] = h->pn[2] = -1;
 Sp[1] = h ? Sp[0] : ZeroPoint;
 Sp += 1; Ip += 1; love_musttail return Continue(); }

// (limnd scr sh k n row q pk) -> (s took): cells k..k+n-1 into sheet row from column q (limn_diff)
love_noinline static struct g *host_limnd(struct g *g) {
 word *a = g->sp;
 struct cb *c = scr_ok(a[0]);
 struct sheet *h = sheet_ok(a[1]);
 if (!c || !h || !(a[2] & a[3] & a[4] & a[5] & a[6] & 1) || getcharm(a[3]) < 0 || getcharm(a[4]) < 0
     || getcharm(a[5]) < 0 || getcharm(a[4]) > 65535 || getcharm(a[5]) > 65535) return a[0] = ZeroPoint, g;
 intptr_t const k = getcharm(a[2]), n = getcharm(a[3]), pk = getcharm(a[6]);
 uint32_t const row = (uint32_t) getcharm(a[4]), q = (uint32_t) getcharm(a[5]);
 intptr_t took = 0;
 uintptr_t const len = limn_diff(c, h, 0, k, n, row, q, pk, &took);
 if (!ok(g = have(g, str_width(len) + 2 * chain_req))) return g;
 a = g->sp, c = scr_ok(a[0]), h = sheet_ok(a[1]);
 struct str *s = ini_str(bump(g, str_width(len)), len);
 limn_diff(c, h, (uint8_t*) txt(s), k, n, row, q, pk, &took);
 word const l = word(ini_chain((struct chain*) bump(g, chain_req), putcharm(took), ZeroPoint));
 a[0] = word(ini_chain((struct chain*) bump(g, chain_req), word(s), l));
 return g; }
static lvm(lvm_limnd) { LvmCallp(g, 6, host_limnd) }

// grid row gi (the view's, history below 0) shows as sheet row si does
static int limn_rowq(struct cb const *c, struct sheet const *h, intptr_t gi, uint32_t si) {
 uint32_t kk[4];
 for (uint32_t t = 0; t < h->cols; t++)
  if (!limn_key(c, gi * (intptr_t) h->cols + t, kk) || memcmp(kk, h->k[si * h->cols + t], sizeof kk)) return 0;
 return 1; }
static uint32_t limn_hits(struct cb const *c, struct sheet const *h, intptr_t v, intptr_t d) {
 uint32_t n = 0;
 for (intptr_t i = 0; i < (intptr_t) h->rows; i++)
  if (0 <= i + d && i + d < (intptr_t) h->rows && limn_rowq(c, h, i - v, (uint32_t) (i + d))) n++;
 return n; }
// the shift that keeps the most rows, tried only where row 0 or the sheet's row 0 went, and
// only past the rows kept still and two more; 0 for none. a wide sheet over a grid as wide.
// the margin is the rows that move, from the first kept to the last, so a row past them stays
static intptr_t limn_roll(struct cb const *c, struct sheet const *h, intptr_t v, uint32_t *top, uint32_t *bot) {
 if (!h->wide || c->cols != h->cols) return 0;
 uint32_t const r = h->rows, h0 = limn_hits(c, h, v, 0);
 if (r - h0 < 3) return 0;
 intptr_t best = 0;
 uint32_t bh = h0 + 2;
 for (intptr_t k = 1; k < (intptr_t) r; k++)
  for (int sg = 1; sg >= -1; sg -= 2) {
   intptr_t const d = sg * k;
   if (!(d > 0 ? limn_rowq(c, h, -v, (uint32_t) d) : limn_rowq(c, h, -d - v, 0))) continue;
   uint32_t const n = limn_hits(c, h, v, d);
   if (n > bh) best = d, bh = n; }
 if (!best) return 0;
 intptr_t lo = -1, hi = -1;
 for (intptr_t i = 0; i < (intptr_t) r; i++)
  if (0 <= i + best && i + best < (intptr_t) r && limn_rowq(c, h, i - v, (uint32_t) (i + best))) hi = i, lo = lo < 0 ? i : lo;
 *top = (uint32_t) (best > 0 ? lo : lo + best), *bot = (uint32_t) (best > 0 ? hi + best : hi);
 return best; }
// the scroll by d in sheet rows top..bot (DECSTBM, then IND or RI); with o, the sheet rows moved too
static uintptr_t limn_rollsay(struct sheet *h, uint8_t *o, intptr_t d, uint32_t top, uint32_t bot) {
 uint32_t const w = h->cols, m = (uint32_t) (d > 0 ? d : -d), n = bot - top + 1;
 uintptr_t at = limn_n(o, limn_s(o, 0, "\033["), h->row0 + top + 1);
 at = limn_s(o, limn_n(o, limn_s(o, at, ";"), h->row0 + bot + 1), "r");
 at = limn_s(o, limn_n(o, limn_s(o, at, "\033["), h->row0 + (d > 0 ? bot : top) + 1), "H");
 for (uint32_t j = m; j > 0; j--) at = limn_s(o, at, d > 0 ? "\033D" : "\033M");
 at = limn_s(o, at, "\033[r");
 if (o) {
  uintptr_t const row = (uintptr_t) w * 16u;
  if (d > 0) memmove(h->k[top * w], h->k[(top + m) * w], (n - m) * row), memset(h->k[(bot + 1 - m) * w], 0xff, m * row);
  else memmove(h->k[(top + m) * w], h->k[top * w], (n - m) * row), memset(h->k[top * w], 0xff, m * row);
  h->cr = h->cc = -1; }
 return at; }

// (rolled scr sh v) -> s: the scroll that brings the sheet nearest the grid's view, v lines
// back, said and done to the sheet; "" for none
love_noinline static struct g *host_rolled(struct g *g) {
 word *a = g->sp;
 struct cb *c = scr_ok(a[0]);
 struct sheet *h = sheet_ok(a[1]);
 if (!c || !h || !(a[2] & 1)) return a[0] = ZeroPoint, g;
 uint32_t top = 0, bot = 0;
 intptr_t const d = limn_roll(c, h, getcharm(a[2]), &top, &bot);
 if (!d) return a[0] = word(EmptyString), g;
 uintptr_t const len = limn_rollsay(h, 0, d, top, bot);
 if (!ok(g = have(g, str_width(len)))) return g;
 a = g->sp, h = sheet_ok(a[1]);
 struct str *s = ini_str(bump(g, str_width(len)), len);
 limn_rollsay(h, (uint8_t*) txt(s), d, top, bot);
 a[0] = word(s);
 return g; }
static lvm(lvm_rolled) { LvmCallp(g, 2, host_rolled) }

static union u const
  nif_screen[] = {{lvm_cur}, {.x = putcharm(2)}, {lvm_screen}, {lvm_ret0}},
  nif_scribe[] = {{lvm_cur}, {.x = putcharm(2)}, {lvm_scribe}, {lvm_ret0}},
  nif_glass[]  = {{lvm_cur}, {.x = putcharm(3)}, {lvm_glass},  {lvm_ret0}},
  nif_gaze[]   = {{lvm_cur}, {.x = putcharm(2)}, {lvm_gaze},   {lvm_ret0}},
  nif_reply[]  = {{lvm_reply}, {lvm_ret0}},
  nif_clipped[] = {{lvm_clipped}, {lvm_ret0}},
  nif_damage[] = {{lvm_cur}, {.x = putcharm(2)}, {lvm_damage}, {lvm_ret0}},
  nif_fontrow[] = {{lvm_cur}, {.x = putcharm(3)}, {lvm_fontrow}, {lvm_ret0}},
  nif_tilepx[]  = {{lvm_cur}, {.x = putcharm(4)}, {lvm_tilepx},  {lvm_ret0}},
  nif_dye[]     = {{lvm_cur}, {.x = putcharm(6)}, {lvm_dye},     {lvm_ret0}},
  nif_regrid[]  = {{lvm_cur}, {.x = putcharm(3)}, {lvm_regrid},  {lvm_ret0}},
  nif_peer[]    = {{lvm_cur}, {.x = putcharm(2)}, {lvm_peer},    {lvm_ret0}},
  nif_mouse[]   = {{lvm_cur}, {.x = putcharm(5)}, {lvm_mouse},   {lvm_ret0}},
  nif_pasted[]  = {{lvm_cur}, {.x = putcharm(2)}, {lvm_pasted},  {lvm_ret0}},
  nif_select[]  = {{lvm_cur}, {.x = putcharm(4)}, {lvm_select},  {lvm_ret0}},
  nif_copied[]  = {{lvm_cur}, {.x = putcharm(3)}, {lvm_copied},  {lvm_ret0}},
  nif_picture[] = {{lvm_cur}, {.x = putcharm(3)}, {lvm_picture}, {lvm_ret0}},
  nif_limned[]  = {{lvm_cur}, {.x = putcharm(6)}, {lvm_limned},  {lvm_ret0}},
  nif_sheet[]   = {{lvm_cur}, {.x = putcharm(5)}, {lvm_sheet},   {lvm_ret0}},
  nif_blur[]    = {{lvm_cur}, {.x = putcharm(2)}, {lvm_blur},    {lvm_ret0}},
  nif_limnd[]   = {{lvm_cur}, {.x = putcharm(7)}, {lvm_limnd},   {lvm_ret0}},
  nif_rolled[]  = {{lvm_cur}, {.x = putcharm(3)}, {lvm_rolled},  {lvm_ret0}};

LvNif("screen", nif_screen, "quay");
LvNif("scribe", nif_scribe, "quay");
LvNif("glass", nif_glass, "quay");
LvNif("gaze", nif_gaze, "quay");
LvNif("reply", nif_reply, "quay");
LvNif("clipped", nif_clipped, "quay");
LvNif("wet", nif_damage, "quay");
LvNif("fontrow", nif_fontrow, "quay");
LvNif("tilepx", nif_tilepx, "quay");
LvNif("dye", nif_dye, "quay");
LvNif("regrid", nif_regrid, "quay");
LvNif("peer", nif_peer, "quay");
LvNif("mouse", nif_mouse, "quay");
LvNif("pasted", nif_pasted, "quay");
LvNif("select", nif_select, "quay");
LvNif("copied", nif_copied, "quay");
LvNif("picture", nif_picture, "quay");
LvNif("limned", nif_limned, "quay");
LvNif("sheet", nif_sheet, "quay");
LvNif("blur", nif_blur, "quay");
LvNif("limnd", nif_limnd, "quay");
LvNif("rolled", nif_rolled, "quay");
