// gz.c -- DEFLATE, both directions, over one copy of RFC 1951 §3.2.5's tables (gz.l's
// gz-lbase and kin say the same numbers)
#include "love.h"
#include "bytes.h"
#include "inflate.h"
#include "lzfind.h"
#include <stdint.h>
#include <string.h>

// (inflate s n) -> the bytes | () | 1 past INF_MAX; n the inflated size or 0, believed and
// verified, else a counting pass first. gz-puff's twin, held to its bytes by test/host/gzc.l,
// malformed streams too: an over-subscribed code is not refused, first writer wins, and the
// zeroed symbols read 0 past the end as peep does. str0 collects: reread the stream after it

// the output is one heap string, never grown
#define INF_MAX ((uintptr_t) 1 << 30)

static love_inline struct g *host_inflate(struct g *g) {
 word sw = g->sp[0], nw = g->sp[1];
 intptr_t hint;
 int64_t want;
 int guessed;
 if (!strp(sw) || !oddp(nw)) { g->sp[1] = ZeroPoint, g->sp += 1; return g; }
 hint = getcharm(nw);
 guessed = hint > 0 && (uintptr_t) hint <= INF_MAX && (uintptr_t) hint / 1032 <= len(sw) + 1;   // deflate says at most 1032 bytes a byte
 want = guessed ? (int64_t) hint
                : inf_run((const uint8_t*) txt(sw), len(sw), 0, INF_MAX);
 for (;;) {
  if (want < 0) break;
  if (!ok(g = str0(g, (uintptr_t) want))) return g;
  if (!want) { g->sp[2] = g->sp[0], g->sp += 2; return g; }   // the counting pass read it
  { word s2 = g->sp[1];
    int64_t got = inf_run((const uint8_t*) txt(s2), len(s2),
                          (uint8_t*) txt(g->sp[0]), (uintptr_t) want);
    if (got == want) { g->sp[2] = g->sp[0], g->sp += 2; return g; } }
  g->sp += 1;                                    // the wrong-sized string, dropped
  if (!guessed) break;
  guessed = 0;                                   // the hint lied: count, then once more
  want = inf_run((const uint8_t*) txt(g->sp[0]), len(g->sp[0]), 0, INF_MAX); }
 g->sp[1] = want == -2 ? putcharm(1) : ZeroPoint, g->sp += 1;
 return g; }

static lvm(lvm_inflate) {
 LvmCall(g, host_inflate) }

LvDef("inflate", inflate, 2, "gz");

// (inflate-new 0) -> a state. (inflate-feed st s) -> what s inflated to while the stream wants
// more; (out . rest) once it ends in s; () malformed; 1 past INF_MAX in one feed. an empty s ends
// the input: the tail reads against zeros as inf_run's does, an open stream is torn. the machine
// and the output's growth are inf_st_gen.h, proved in test/uuinfvc.l
#include "inf_st_gen.h"
#define IS_MAGIC 0x6c6f76656966u

// 1 the stream ended, 0 it wants more, -1 malformed, -2 past INF_MAX or out of memory
static int inf_feed(struct inf_st *S, const uint8_t *in, uintptr_t n) {
 S->t.lit.tab = S->t.ltab, S->t.dst.tab = S->t.dtab, S->t.cl.tab = S->t.ctab;
 S->t.lit.sym = S->t.lsym, S->t.dst.sym = S->t.dsym, S->t.cl.sym = S->t.csym;
 S->r.t = &S->t;
 int x = inf_stfeed(&S->r, &S->m, in, n);
 return x == 1 ? 1 : x == -2 ? -2 : x == -1 && n ? 0 : -1; }

static struct str *inf_cask(word x) {
 struct str *s = state_str(x);
 return s && s->len == sizeof(struct inf_st) && ((struct inf_st*) s->bytes)->magic == IS_MAGIC ? s : NULL; }

static love_noinline struct g *host_inflate_new(struct g *g) {
 union u *k = new_state(&g, sizeof(struct inf_st), sizeof(struct inf_st));
 if (!k) return g;
 ((struct inf_st*) ((struct state*) k)->str->bytes)->magic = IS_MAGIC;
 return g->sp[0] = word(k), g; }

static love_noinline struct g *host_inflate_feed(struct g *g) {
 struct str *cs = inf_cask(g->sp[0]);
 if (!cs || !strp(g->sp[1])) return g->sp[1] = ZeroPoint, g->sp += 1, g;
 struct inf_st *S = (struct inf_st*) cs->bytes;
 uint8_t *b, tail[8];
 uintptr_t n = len(g->sp[1]), rn = 0;
 int x = inf_feed(S, (const uint8_t*) txt(g->sp[1]), n);
 b = S->r.out;
 if (!b) return g->sp[1] = x == -2 ? putcharm(1) : ZeroPoint, g->sp += 1, g;
 uintptr_t on = S->r.op, ip = S->r.ip;
 S->r.bb &= ((uint64_t) 1 << S->r.bc) - 1;       // what is past bc is ip's byte, read again next
 if (x == 1) {                                   // the rest: whole bytes still buffered, then the feed's tail
  S->r.bb >>= S->r.bc & 7, S->r.bc -= S->r.bc & 7;
  for (; S->r.bc; S->r.bb >>= 8, S->r.bc -= 8) tail[rn++] = (uint8_t) S->r.bb; }
 if (x < 0) { love_realloc(b, 0); return g->sp[1] = x == -2 ? putcharm(1) : ZeroPoint, g->sp += 1, g; }
 uintptr_t tn = x == 1 ? rn + (n - ip) : 0,
           need = str_width(on) + (x == 1 ? str_width(tn) + Width(struct chain) : 0);
 if (!ok(g = have(g, need))) { love_realloc(b, 0); return g; }
 struct str *o = ini_str(bump(g, str_width(on)), on);
 memcpy(o->bytes, b, on);
 love_realloc(b, 0);
 if (x != 1) return g->sp[1] = word(o), g->sp += 1, g;
 struct str *t = ini_str(bump(g, str_width(tn)), tn);
 memcpy(t->bytes, tail, rn), memcpy(t->bytes + rn, txt(g->sp[1]) + ip, n - ip);   // re-read: have may move it
 struct chain *c = ini_chain(bump(g, Width(struct chain)), (intptr_t) o, (intptr_t) t);
 return g->sp[1] = word(c), g->sp += 1, g; }

static LvmWrap(lvm_inflate_new, host_inflate_new)
static LvmWrap(lvm_inflate_feed, host_inflate_feed)
LvDef("inflate-new", inflate_new, 1, "gz");
LvDef("inflate-feed", inflate_feed, 2, "gz");

// (deflate s) -> the raw stream | (): gz-deflate's twin to the byte (test/host/gzdeflate.l's
// gz-deflatel states it, gzc.l holds them equal). scratch is one love_realloc block; count, str0 the
// answer, emit again, as str0 moves the source
#define DF_WSIZE 32768u
#define DF_WMASK 32767u
#define DF_HMASK 32767u
#define DF_CHAIN 32
#define DF_TOKMAX 16384u
#define DF_TOOFAR 4096u

// lsb-first, codes handed in reversed (gz-put); with no out it counts
struct df_sink { uint8_t *out; uintptr_t op, cap; uint64_t acc; unsigned nb; int err; };

static void df_put(struct df_sink *t, uint32_t v, unsigned k) {
 t->acc |= (uint64_t) (v & ((1u << k) - 1)) << t->nb;
 t->nb += k;
 while (t->nb >= 8) {
  if (t->out) { if (t->op >= t->cap) { t->err = 1; return; } t->out[t->op] = (uint8_t) (t->acc & 255); }
  t->op++; t->acc >>= 8; t->nb -= 8; } }

static void df_align(struct df_sink *t) {
 if (!t->nb) return;
 if (t->out) { if (t->op >= t->cap) { t->err = 1; return; } t->out[t->op] = (uint8_t) (t->acc & 255); }
 t->op++; t->acc = 0; t->nb = 0; }

static uint32_t df_rev(uint32_t v, unsigned k) {
 uint32_t a = 0; unsigned i;
 for (i = 0; i < k; i++) { a = (a << 1) | (v & 1); v >>= 1; }
 return a; }

// the length ladder is short and walked from the top (gz-lcode)
static unsigned df_lcode(unsigned v) { for (unsigned i = 28; i >= 1; i--) if (gz_lbase[i] <= v) return i; return 0; }
static unsigned df_dcode(unsigned v) {             // two codes an octave: its top two bits
 unsigned d = v - 1, e = 31 - (unsigned) __builtin_clz(d | 1);
 return d < 4 ? d : 2 * e + (d >> (e - 1) & 1); }

// canonical, shortest first, ties by symbol, stored reversed (gz-hcodes)
static void df_hcodes(const uint8_t *lens, unsigned nsym, unsigned mx, uint32_t *code) {
 uint32_t cnt[16], nxt[16], c = 0;
 unsigned i, l;
 memset(cnt, 0, sizeof cnt);
 for (i = 0; i < nsym; i++) if (lens[i]) cnt[lens[i]]++;
 for (l = 1; l <= mx && l < 16; l++) { nxt[l] = c; c = (c + cnt[l]) << 1; }
 for (i = 0; i < nsym; i++) if (lens[i]) { code[i] = df_rev(nxt[lens[i]], lens[i]); nxt[lens[i]]++; } }

// gz-run: 16 repeats the value before it, 17 and 18 zero runs; an entry is (sym << 7) + extra
static unsigned df_run(const uint8_t *cl, unsigned tot, uint32_t *rl) {
 unsigned i = 0, j = 0;
 while (i < tot) {
  unsigned v = cl[i], r = 1;
  while (i + r < tot && cl[i + r] == v) r++;
  if (v) {
   rl[j++] = ((uint32_t) v << 7); i++; r--;
   while (r >= 3) { unsigned t = r > 6 ? 6 : r; rl[j++] = (16u << 7) + (t - 3); i += t; r -= t; }
   while (r) { rl[j++] = ((uint32_t) v << 7); i++; r--; } }
  else {
   while (r >= 11) { unsigned t = r > 138 ? 138 : r; rl[j++] = (18u << 7) + (t - 11); i += t; r -= t; }
   if (r >= 3) { rl[j++] = (17u << 7) + (r - 3); i += r; r = 0; }
   while (r) { rl[j++] = (0u << 7); i++; r--; } } }
 return j; }

static unsigned df_clx(unsigned sy) {
 return sy == 16 ? 2 : sy == 17 ? 3 : sy == 18 ? 7 : 0; }

// what a block would cost, in bits (gz-cost / gz-ccost)
static uint64_t df_cost(const uint32_t *f, const uint8_t *lens, unsigned nsym) {
 uint64_t a = 0; unsigned i;
 for (i = 0; i < nsym; i++) a += (uint64_t) f[i] * lens[i];
 return a; }
static uint64_t df_ccost(const uint32_t *rl, const uint8_t *lenc, unsigned nr) {
 uint64_t a = 0; unsigned i;
 for (i = 0; i < nr; i++) { unsigned sy = rl[i] >> 7; a += lenc[sy] + df_clx(sy); }
 return a; }

static void df_wtoks(struct df_sink *t, const uint32_t *tok, unsigned k,
                     const uint32_t *codl, const uint8_t *lenl,
                     const uint32_t *codd, const uint8_t *lend) {
 unsigned i;
 for (i = 0; i < k; i++) {
  uint32_t v = tok[i];
  if (v < 256) { df_put(t, codl[v], lenl[v]); continue; }
  uint32_t u = v - 256;
  unsigned lc = u >> 23, dc = (u >> 18) & 31;
  df_put(t, codl[257 + lc], lenl[257 + lc]);
  if (gz_lext[lc]) df_put(t, (u >> 13) & 31, gz_lext[lc]);
  df_put(t, codd[dc], lend[dc]);
  if (gz_dext[dc]) df_put(t, u & 8191, gz_dext[dc]); }
 df_put(t, codl[256], lenl[256]); }                             // 256 ends the block

static void df_wstored(struct df_sink *t, const uint8_t *s, uintptr_t i0, uintptr_t i1, int last) {
 uintptr_t len = i1 - i0, k;
 df_put(t, last ? 1 : 0, 1); df_put(t, 0, 2);
 df_align(t);                                                   // a stored block starts at a byte
 df_put(t, (uint32_t) (len & 255), 8);          df_put(t, (uint32_t) ((len >> 8) & 255), 8);
 df_put(t, (uint32_t) ((len ^ 65535) & 255), 8); df_put(t, (uint32_t) (((len ^ 65535) >> 8) & 255), 8);
 for (k = 0; k < len; k++) df_put(t, s[i0 + k], 8); }

// carved once: the finder's windows outlive every block, the rest is reused
struct df_ar {
 uint32_t *head, *prev, *tok, *fl, *fd,
          *hc, *pa, *rlb, *fc,
          *codl, *codd, *codc, *fixcl, *fixcd;
 uint64_t *keys, *w;
 uint8_t *lenl, *lend, *lenc, *fixll, *fixld, *cl; };
#define DF_ARENA (384u << 10)
static void df_carve(uint8_t *m, struct df_ar *a) {
 uint8_t *p = m;
#define DF_TAKE(f, n, ty) a->f = (ty*) p; p += ((n) * sizeof(ty) + 7u) & ~7u
 DF_TAKE(head, 32768, uint32_t); DF_TAKE(prev, 32768, uint32_t);
 DF_TAKE(tok, DF_TOKMAX, uint32_t); DF_TAKE(fl, 286, uint32_t); DF_TAKE(fd, 30, uint32_t);
 DF_TAKE(hc, 286, uint32_t); DF_TAKE(keys, 286, uint64_t);
 DF_TAKE(w, 572, uint64_t); DF_TAKE(pa, 572, uint32_t);
 DF_TAKE(rlb, 320, uint32_t); DF_TAKE(fc, 19, uint32_t);
 DF_TAKE(codl, 286, uint32_t); DF_TAKE(codd, 30, uint32_t); DF_TAKE(codc, 19, uint32_t);
 DF_TAKE(fixcl, 288, uint32_t); DF_TAKE(fixcd, 30, uint32_t);
 DF_TAKE(lenl, 286, uint8_t); DF_TAKE(lend, 30, uint8_t); DF_TAKE(lenc, 19, uint8_t);
 DF_TAKE(fixll, 288, uint8_t); DF_TAKE(fixld, 30, uint8_t); DF_TAKE(cl, 316, uint8_t); }

// prefix.h's pfx_lens, gz-hpass exactly; a code needs two symbols, so a lone one gains a partner
static unsigned df_hlens(const uint32_t *f, unsigned nsym, unsigned lim, uint8_t *lens, struct df_ar *a) {
 unsigned i, u = 0;
 for (i = 0; i < nsym; i++) a->hc[i] = f[i], u += f[i] != 0;
 if (u < 2) { if (!a->hc[0]) a->hc[0] = 1; if (!a->hc[1]) a->hc[1] = 1; }
 return pfx_lens(a->hc, nsym, lim, lens, a->keys, a->w, a->pa); }

#define DF_HASH(s, i) (((((uint32_t) (s)[i] << 10) ^ ((uint32_t) (s)[(i) + 1] << 5)) ^ (s)[(i) + 2]) & DF_HMASK)
static void df_ins(const uint8_t *s, uintptr_t n, uintptr_t i, uint32_t *head, uint32_t *prev) {
 if (i + 2 < n) {
  uint32_t h = DF_HASH(s, i);
  prev[i & DF_WMASK] = head[h];
  head[h] = (uint32_t) i + 1; } }

// gz-find: down the chain, nearest wins a tie, a full-limit match taken at once
static void df_find(const uint8_t *s, uintptr_t n, uintptr_t i, const uint32_t *head,
                    const uint32_t *prev, unsigned chain, unsigned *rl, unsigned *rd) {
 unsigned lim = (n - i) < 258 ? (unsigned) (n - i) : 258;
 uint32_t k = head[DF_HASH(s, i)];
 unsigned d = chain;
 unsigned bl = 0, bd = 0;
 while (k && d) {
  uintptr_t p = k - 1, dist = i - p;
  unsigned l = 0;
  if (dist > DF_WSIZE) break;
  while (l < lim && s[i + l] == s[p + l]) l++;
  k = prev[p & DF_WMASK]; d--;
  if (l > bl) {
   if (l >= lim) { *rl = l; *rd = (unsigned) dist; return; }
   bl = l; bd = (unsigned) dist; } }
 *rl = bl; *rd = bd; }

static void df_flush(struct df_sink *t, struct df_ar *a, const uint32_t *tok, unsigned k, uint64_t xb,
                     const uint8_t *s, uintptr_t i0, uintptr_t i, int last);
// a block being tokenized: from i0, up to i, k tokens, xb extra bits
struct df_tk { uintptr_t i0, i; unsigned k; uint64_t xb; };
#define DF_AHEAD 261u                           // what a token at i reads and inserts past it
static void df_tk0(struct df_tk *z, uintptr_t i, struct df_ar *a) {
 *z = (struct df_tk) { i, i, 0, 0 };
 memset(a->fl, 0, 286 * sizeof *a->fl);
 memset(a->fd, 0, 30 * sizeof *a->fd); }
// tokens (gz-tok) while the block has room; short of end, only where s[0..n) holds all a token reads
static void df_tok(const uint8_t *s, uintptr_t n, int end, struct df_tk *z, struct df_ar *a) {
 uintptr_t i = z->i;
 unsigned k = z->k;
 uint64_t xb = z->xb;
 while (i < n && k < DF_TOKMAX && (end || i + DF_AHEAD <= n)) {
  unsigned l = 0, d = 0;
  if (i + 3 <= n) df_find(s, n, i, a->head, a->prev, DF_CHAIN, &l, &d);
  if (l == 3 && d > DF_TOOFAR) l = 0;                           // a far three is a loss
  if (l < 3) {
   unsigned c = s[i];
   a->tok[k++] = c; a->fl[c]++;
   df_ins(s, n, i, a->head, a->prev);
   i++; }
  else {
   unsigned lc = df_lcode(l), dc = df_dcode(d), q;
   a->tok[k++] = 256u + ((uint32_t) lc << 23) + ((uint32_t) dc << 18)
               + ((uint32_t) (l - gz_lbase[lc]) << 13) + (d - gz_dbase[dc]);
   a->fl[257 + lc]++; a->fd[dc]++;
   xb += gz_lext[lc] + gz_dext[dc];
   for (q = 0; q < l; q++) df_ins(s, n, i + q, a->head, a->prev);
   i += l; } }
 z->i = i, z->k = k, z->xb = xb; }
// one block: tokenize, then flush
static uintptr_t df_block(const uint8_t *s, uintptr_t n, uintptr_t i, struct df_sink *t, struct df_ar *a) {
 struct df_tk z;
 df_tk0(&z, i, a), df_tok(s, n, 1, &z, a);
 df_flush(t, a, a->tok, z.k, z.xb, s, z.i0, z.i, n <= z.i);
 return z.i; }

// the three spellings of tokens tok[0..k) (counted in fl and fd, xb extra bits) costed, the
// cheapest written (gz-flush). the dynamic code wins its tie with the fixed one
// the three spellings of a block of len bytes, counted in fl and fd (xb extra bits), costed
struct df_plan { unsigned mxl, mxd, mxc, hlit, hdist, hclen, nr; uint64_t dyn, fix, raw; };
static uint64_t df_price(struct df_ar *a, uint64_t xb, uintptr_t len, struct df_plan *p) {
 unsigned j2;
 a->fl[256]++;                                                  // end-of-block, always sent
 p->mxl = df_hlens(a->fl, 286, 15, a->lenl, a), p->mxd = df_hlens(a->fd, 30, 15, a->lend, a);
 for (p->hlit = 286; p->hlit > 257 && !a->lenl[p->hlit - 1]; p->hlit--) ;
 for (p->hdist = 30; p->hdist > 1 && !a->lend[p->hdist - 1]; p->hdist--) ;
 memcpy(a->cl, a->lenl, p->hlit); memcpy(a->cl + p->hlit, a->lend, p->hdist);
 p->nr = df_run(a->cl, p->hlit + p->hdist, a->rlb);
 memset(a->fc, 0, 19 * sizeof *a->fc);
 for (j2 = 0; j2 < p->nr; j2++) a->fc[a->rlb[j2] >> 7]++;
 p->mxc = df_hlens(a->fc, 19, 7, a->lenc, a);
 for (p->hclen = 19; p->hclen > 4 && !a->lenc[gz_clord[p->hclen - 1]]; p->hclen--) ;
 p->dyn = 17 + p->hclen * 3 + df_ccost(a->rlb, a->lenc, p->nr)
        + df_cost(a->fl, a->lenl, 286) + df_cost(a->fd, a->lend, 30) + xb;
 p->fix = 3 + df_cost(a->fl, a->fixll, 286) + df_cost(a->fd, a->fixld, 30) + xb;
 p->raw = len < 65536 ? 42 + (uint64_t) len * 8 : p->dyn + p->fix;   // no stored spelling past len
 uint64_t c = p->dyn <= p->fix ? p->dyn : p->fix;
 return p->raw < c ? p->raw : c; }

// a dynamic block's head, its codes left in a for the tokens
static void df_wdyn(struct df_sink *t, struct df_ar *a, struct df_plan const *p, int last) {
 df_hcodes(a->lenl, 286, p->mxl, a->codl);
 df_hcodes(a->lend, 30, p->mxd, a->codd);
 df_hcodes(a->lenc, 19, p->mxc, a->codc);
 df_put(t, last ? 1 : 0, 1); df_put(t, 2, 2);
 df_put(t, p->hlit - 257, 5); df_put(t, p->hdist - 1, 5); df_put(t, p->hclen - 4, 4);
 for (unsigned j = 0; j < p->hclen; j++) df_put(t, a->lenc[gz_clord[j]], 3);
 for (unsigned j = 0; j < p->nr; j++) {
  uint32_t v = a->rlb[j]; unsigned sy = v >> 7;
  df_put(t, a->codc[sy], a->lenc[sy]);
  if (df_clx(sy)) df_put(t, v & 127, df_clx(sy)); } }

static void df_flush(struct df_sink *t, struct df_ar *a, const uint32_t *tok, unsigned k, uint64_t xb,
                     const uint8_t *s, uintptr_t i0, uintptr_t i, int last) {
 struct df_plan p;
 df_price(a, xb, i - i0, &p);
 if (p.raw < (p.dyn <= p.fix ? p.dyn : p.fix)) df_wstored(t, s, i0, i, last);
 else if (p.fix < p.dyn) {
  df_put(t, last ? 1 : 0, 1); df_put(t, 1, 2);
  df_wtoks(t, tok, k, a->fixcl, a->fixll, a->fixcd, a->fixld); }
 else {
  df_wdyn(t, a, &p, last);
  df_wtoks(t, tok, k, a->codl, a->lenl, a->codd, a->lend); } }

// --- the best lane: an optimal parse, priced off the pass before (zopfli's way) -------------
// a block's matches are found once (lzfind.h): at each position, every length the tree reaches at
// its nearest distance. each pass is the cheapest path through them, costed in 16ths of a bit
#ifndef DF_OBLOCK
#define DF_OBLOCK (1u << 17)                    // input bytes one block parses
#endif
#ifndef DF_OITERS
#define DF_OITERS 2
#endif
#define DF_OINF 0xffffffffu
#ifndef DF_ODEPTH
#define DF_ODEPTH 48                            // the finder's tree walk
#endif
#define DF_OMAXM 64
#ifndef DF_OGRID
#define DF_OGRID 128                            // split points a block weighs, at most
#endif
#define DF_OSTEP 32                             // tokens between two, at least
#ifndef DF_ONICE
#define DF_ONICE 258
#endif
struct df_opt { uint32_t *price, *mo, *tok, *best; uint16_t *ml, *md, *len, *dist; uintptr_t capm;
                struct lzf f; uint32_t cl[286], cd[30], clen[259], ls[DF_OMAXM], ds[DF_OMAXM]; };

static uint32_t df_l2(uint32_t x) {             // 16 log2 x, by squaring: four fraction bits
 unsigned e = 31 - (unsigned) __builtin_clz(x), f = 0;
 uint64_t w = e >= 15 ? x >> (e - 15) : (uint64_t) x << (15 - e);
 for (int j = 0; j < 4; j++) { w = w * w >> 15, f <<= 1; if (w >= 1u << 16) w >>= 1, f |= 1; }
 return e << 4 | f; }

// the costs off counts: entropy, an unseen symbol as one in the total
static void df_ocost(uint32_t *c, const uint32_t *f, unsigned nsym) {
 uint32_t tot = 0;
 for (unsigned j = 0; j < nsym; j++) tot += f[j];
 uint32_t lt = df_l2(tot ? tot : 1);
 for (unsigned j = 0; j < nsym; j++) c[j] = f[j] ? lt - df_l2(f[j]) : lt; }

// the cheapest path through s[i + u .. i + v) under o's costs, as tokens -> how many, counted in
// fl and fd, extra bits in *xb. o's matches are the block's from i
static unsigned df_opath(const uint8_t *s, uintptr_t i, uintptr_t u, uintptr_t v, struct df_opt *o,
                         struct df_ar *a, uint32_t *tok, uint64_t *xb) {
 uintptr_t B = v - u;
 const uint8_t *b = s + i + u;
 const uint32_t *mo = o->mo + u;
 for (unsigned l = 3; l <= 258; l++) {
  unsigned lc = df_lcode(l);
  o->clen[l] = o->cl[257 + lc] + (gz_lext[lc] << 4); }
 o->price[0] = 0;
 for (uintptr_t j = 1; j <= B; j++) o->price[j] = DF_OINF;
 for (uintptr_t j = 0; j < B; j++) {
  uint32_t c = o->price[j];
  if (c + o->cl[b[j]] < o->price[j + 1]) o->price[j + 1] = c + o->cl[b[j]], o->len[j + 1] = 1;
  unsigned lo = 3, top = B - j < 258 ? (unsigned) (B - j) : 258;
  for (uint32_t m = mo[j]; m < mo[j + 1] && lo <= top; m++) {
   unsigned hi = o->ml[m] < top ? o->ml[m] : top, dc = df_dcode(o->md[m]);
   uint32_t cd = c + o->cd[dc] + (gz_dext[dc] << 4);
   for (unsigned l = lo; l <= hi; l = l < DF_ONICE || l == hi ? l + 1 : hi)   // past nice, only its whole
    if (cd + o->clen[l] < o->price[j + l]) o->price[j + l] = cd + o->clen[l], o->len[j + l] = (uint16_t) l, o->dist[j + l] = o->md[m];
   lo = hi + 1; } }
 unsigned k = 0;
 for (uintptr_t j = B; j; j -= o->len[j]) k++;
 unsigned n = k;
 memset(a->fl, 0, 286 * sizeof *a->fl), memset(a->fd, 0, 30 * sizeof *a->fd), *xb = 0;
 for (uintptr_t j = B; j; j -= o->len[j]) {
  unsigned l = o->len[j];
  if (l == 1) { unsigned c = b[j - 1]; tok[--k] = c, a->fl[c]++; continue; }
  unsigned d = o->dist[j], lc = df_lcode(l), dc = df_dcode(d);
  tok[--k] = 256u + ((uint32_t) lc << 23) + ((uint32_t) dc << 18) + ((uint32_t) (l - gz_lbase[lc]) << 13) + (d - gz_dbase[dc]);
  a->fl[257 + lc]++, a->fd[dc]++, *xb += gz_lext[lc] + gz_dext[dc]; }
 return n; }

// passes over [u, v) from o's costs, each priced off the one before: the cheapest in o->best,
// how many in *bk, extra bits in *bxb -> its bits
static uint64_t df_opass(const uint8_t *s, uintptr_t i, uintptr_t u, uintptr_t v, struct df_opt *o,
                         struct df_ar *a, unsigned *bk, uint64_t *bxb) {
 uint64_t bbits = ~(uint64_t) 0, xb;
 for (unsigned it = 0; it < DF_OITERS; it++) {
  unsigned k = df_opath(s, i, u, v, o, a, o->tok, &xb);
  uint32_t fl[286], fd[30];
  struct df_plan p;
  memcpy(fl, a->fl, sizeof fl), memcpy(fd, a->fd, sizeof fd);
  uint64_t bits = df_price(a, xb, v - u, &p);
  if (bits < bbits) bbits = bits, *bk = k, *bxb = xb, memcpy(o->best, o->tok, k * sizeof *o->tok);
  df_ocost(o->cl, fl, 286), df_ocost(o->cd, fd, 30); }
 return bbits; }

// tokens tok[0..k) counted into fl and fd, their extra bits -> how many bytes they cover
static uintptr_t df_ocount(const uint32_t *tok, unsigned k, uint32_t *fl, uint32_t *fd, uint64_t *xb) {
 uintptr_t len = 0;
 for (unsigned j = 0; j < k; j++) {
  uint32_t v = tok[j];
  if (v < 256) { fl[v]++, len++; continue; }
  uint32_t w = v - 256;
  unsigned lc = w >> 23, dc = (w >> 18) & 31;
  fl[257 + lc]++, fd[dc]++, *xb += gz_lext[lc] + gz_dext[dc], len += gz_lbase[lc] + ((w >> 13) & 31); }
 return len; }

// the grid's blocks [ga, gb) priced off its running counts
static uint64_t df_gcost(struct df_ar *a, const uint32_t *cnt, const uint64_t *xbp, const uintptr_t *pos,
                         unsigned ga, unsigned gb) {
 const uint32_t *x = cnt + (uintptr_t) ga * 316, *y = cnt + (uintptr_t) gb * 316;
 struct df_plan p;
 for (unsigned j = 0; j < 286; j++) a->fl[j] = y[j] - x[j];
 for (unsigned j = 0; j < 30; j++) a->fd[j] = y[286 + j] - x[286 + j];
 return df_price(a, xbp[gb] - xbp[ga], pos[gb] - pos[ga], &p); }

static int df_omatch(const uint8_t *s, uintptr_t n, uintptr_t i, uintptr_t B, struct df_opt *o) {
 uintptr_t nm = 0;
 for (uintptr_t j = 0; j < B; j++) {
  if (o->capm - nm < 258) {                      // grown by a copy
   uintptr_t c2 = o->capm * 2 + 4096;
   uint16_t *l2 = love_realloc(NULL, c2 * sizeof *l2), *d2 = l2 ? love_realloc(NULL, c2 * sizeof *d2) : NULL;
   if (!d2) { if (l2) love_realloc(l2, 0); return 0; }
   if (nm) memcpy(l2, o->ml, nm * sizeof *l2), memcpy(d2, o->md, nm * sizeof *d2);
   if (o->ml) love_realloc(o->ml, 0), love_realloc(o->md, 0);
   o->ml = l2, o->md = d2, o->capm = c2; }
  o->mo[j] = (uint32_t) nm;
  uintptr_t left = n - i - j;
  unsigned k = lzf_all(&o->f, i + j, left < 258 ? (unsigned) left : 258, 258, o->ls, o->ds);
  for (unsigned q = 0; q < k; q++)
   if (o->ls[q] >= 3) o->ml[nm] = (uint16_t) o->ls[q], o->md[nm] = (uint16_t) (o->ds[q] + 1), nm++; }
 o->mo[B] = (uint32_t) nm;
 return 1; }

// one block of the best lane from i: its matches, a parse of the whole, split where two codes
// cost less than one, and each part parsed again on its own -> where it ends
static uintptr_t df_oblock(const uint8_t *s, uintptr_t n, uintptr_t i, struct df_sink *t, struct df_ar *a,
                           struct df_opt *o) {
 uintptr_t e = n - i > DF_OBLOCK ? i + DF_OBLOCK : n, B = e - i;
 if (!df_omatch(s, n, i, B, o)) { t->err = 1; return n; }
 // the whole, from the fixed code's lengths
 for (unsigned j = 0; j < 286; j++) o->cl[j] = (uint32_t) a->fixll[j] << 4;
 for (unsigned j = 0; j < 30; j++) o->cd[j] = 5u << 4;
 unsigned bk = 0;
 uint64_t bxb = 0;
 df_opass(s, i, 0, B, o, a, &bk, &bxb);
 // the grid: running counts every g tokens
 unsigned g = bk / DF_OGRID > DF_OSTEP ? bk / DF_OGRID : DF_OSTEP, G = (bk + g - 1) / g;
 uint32_t *cnt = love_realloc(NULL, (uintptr_t) (G + 1) * 316 * sizeof *cnt + (G + 1) * (sizeof(uint64_t) + sizeof(uintptr_t))
                             + 2 * (G + 1) * sizeof(unsigned));
 if (!cnt) { t->err = 1; return n; }
 uint64_t *xbp = (uint64_t*) (cnt + (uintptr_t) (G + 1) * 316);
 uintptr_t *pos = (uintptr_t*) (xbp + G + 1);
 unsigned *st = (unsigned*) (pos + G + 1), sn = 0, ga, gb;
 memset(cnt, 0, 316 * sizeof *cnt), xbp[0] = 0, pos[0] = 0;
 for (unsigned q = 0; q < G; q++) {
  uint32_t *c = cnt + (uintptr_t) (q + 1) * 316;
  unsigned k0 = q * g, k1 = k0 + g < bk ? k0 + g : bk;
  memcpy(c, c - 316, 316 * sizeof *c), xbp[q + 1] = xbp[q];
  pos[q + 1] = pos[q] + df_ocount(o->best + k0, k1 - k0, c, c + 286, xbp + q + 1); }
 // split [ga, gb) at its cheapest point while that pays; the parts in order, left first
 st[sn++] = 0, st[sn++] = G;
 while (sn) {
  gb = st[--sn], ga = st[--sn];
  uint64_t bc = df_gcost(a, cnt, xbp, pos, ga, gb);
  unsigned at = 0, lo = ga + 1, hi = gb - 1;
  while (lo <= hi && gb - ga > 1) {               // nine points across, then between the best's neighbours
   unsigned w = hi - lo, k = w < 9 ? w + 1 : 9, bi = 0, pt[9];
   uint64_t bv = ~(uint64_t) 0;
   for (unsigned q = 0; q < k; q++) {
    pt[q] = k == w + 1 ? lo + q : lo + (unsigned) ((uint64_t) w * q / (k - 1));
    uint64_t two = df_gcost(a, cnt, xbp, pos, ga, pt[q]) + df_gcost(a, cnt, xbp, pos, pt[q], gb);
    if (two < bv) bv = two, bi = q; }
   if (bv < bc) bc = bv, at = pt[bi];
   if (k == w + 1) break;
   lo = bi ? pt[bi - 1] + 1 : lo, hi = bi + 1 < k ? pt[bi + 1] - 1 : hi; }
  if (at) { st[sn++] = at, st[sn++] = gb, st[sn++] = ga, st[sn++] = at; continue; }
  if (!ga && gb == G) {                           // the whole, as parsed
   memset(a->fl, 0, 286 * sizeof *a->fl), memset(a->fd, 0, 30 * sizeof *a->fd), bxb = 0;
   df_ocount(o->best, bk, a->fl, a->fd, &bxb);
   df_flush(t, a, o->best, bk, bxb, s, i, e, e >= n);
   break; }
  // a part: parsed again from its own counts, then written
  const uint32_t *x = cnt + (uintptr_t) ga * 316, *y = cnt + (uintptr_t) gb * 316;
  uint32_t fl[286], fd[30];
  for (unsigned j = 0; j < 286; j++) fl[j] = y[j] - x[j];
  for (unsigned j = 0; j < 30; j++) fd[j] = y[286 + j] - x[286 + j];
  df_ocost(o->cl, fl, 286), df_ocost(o->cd, fd, 30);
  unsigned pk = 0;
  uint64_t pxb = 0;
  df_opass(s, i, pos[ga], pos[gb], o, a, &pk, &pxb);
  memset(a->fl, 0, 286 * sizeof *a->fl), memset(a->fd, 0, 30 * sizeof *a->fd), pxb = 0;
  df_ocount(o->best, pk, a->fl, a->fd, &pxb);
  df_flush(t, a, o->best, pk, pxb, s, i + pos[ga], i + pos[gb], gb == G && e >= n); }
 love_realloc(cnt, 0);
 return e; }

static void df_fixed(struct df_ar *a) {
 unsigned j;
 for (j = 0; j < 288; j++) a->fixll[j] = j < 144 ? 8 : j < 256 ? 9 : j < 280 ? 7 : 8;
 for (j = 0; j < 30; j++) a->fixld[j] = 5;
 df_hcodes(a->fixll, 288, 9, a->fixcl);
 df_hcodes(a->fixld, 30, 5, a->fixcd); }

#define DF_ONB (((DF_OBLOCK + 1) * (3 * sizeof(uint32_t) + 3 * sizeof(uint16_t)) + DF_OBLOCK * sizeof(uint32_t) + 3) & ~(uintptr_t) 3)
#define DF_ONF ((3u << 16) + 2 * DF_WSIZE)
static struct df_opt *df_onew(void) {
 struct df_opt *o = love_realloc(NULL, sizeof *o);
 uint8_t *b = o ? love_realloc(NULL, DF_ONB + DF_ONF * sizeof(uint32_t)) : NULL;
 if (!b) { if (o) love_realloc(o, 0); return NULL; }
 o->price = (uint32_t*) b, o->mo = o->price + DF_OBLOCK + 1, o->tok = o->mo + DF_OBLOCK + 1,
 o->best = o->tok + DF_OBLOCK + 1, o->len = (uint16_t*) (o->best + DF_OBLOCK),
 o->dist = o->len + DF_OBLOCK + 1, o->ml = o->md = NULL, o->capm = 0;
 return o; }
static void df_ofree(struct df_opt *o) { love_realloc(o->ml, 0), love_realloc(o->md, 0), love_realloc(o->price, 0), love_realloc(o, 0); }
// the finder empty over s, its window s[0..i0)
static void df_oseek(struct df_opt *o, const uint8_t *s, uintptr_t n, uintptr_t i0) {
 uint32_t *h = (uint32_t*) ((uint8_t*) o->price + DF_ONB);
 memset(h, 0, (3u << 16) * sizeof *h);
 o->f = (struct lzf) { s, n, h, h + (1u << 16), h + (2u << 16), h + (3u << 16), DF_WMASK, DF_WSIZE, 0,
                       16, DF_ODEPTH, 8, 258, DF_OMAXM };
 lzf_ins(&o->f, i0, 258); }

// s[0..i0) is the preset dictionary: in the window, never sent
static int64_t df_go(const uint8_t *s, uintptr_t i0, uintptr_t n, uint8_t *out, uintptr_t cap, uint8_t *m, int best) {
 struct df_ar a;
 struct df_sink t;
 uintptr_t i = i0;
 df_carve(m, &a);
 memset(a.head, 0, 32768 * sizeof *a.head);
 memset(a.prev, 0, 32768 * sizeof *a.prev);
 df_fixed(&a);
 t.out = out; t.op = 0; t.cap = cap; t.acc = 0; t.nb = 0; t.err = 0;
 if (best) {
  struct df_opt *o = df_onew();
  if (!o) return -1;
  df_oseek(o, s, n, i0);
  do i = df_oblock(s, n, i, &t, &a, o); while (i < n && !t.err);
  df_ofree(o); }
 else {
  for (uintptr_t q = 0; q < i0; q++) df_ins(s, n, q, a.head, a.prev);
  do i = df_block(s, n, i, &t, &a); while (i < n && !t.err); }
 df_align(&t);
 return t.err ? -2 : (int64_t) t.op; }

// ===== deflate as a stream: one state, fed in pieces, the same bits as df_go's =====
// the state holds offsets, as its string may move. the buffer keeps the window, a fast block's
// start while it could still be stored, and what the next token or best block reads past it; it
// slides by whole windows, which keeps prev's and the tree's slots. i0 may wrap below the
// buffer's start, once its block is past being stored
#define DF_MAGIC 0x64667374u
#define DF_SCAP ((uintptr_t) 256 << 10)
#define DF_UP(x) (((x) + 63) & ~(uintptr_t) 63)
#define DF_OB ((((uintptr_t) DF_OBLOCK + 1) * (3 * sizeof(uint32_t) + 3 * sizeof(uint16_t)) + DF_OBLOCK * sizeof(uint32_t) + 3) & ~(uintptr_t) 3)
#define DF_OF ((3u << 16) + 2 * DF_WSIZE)
struct df_st {
 uint32_t magic; int best;
 uintptr_t size, n, oar, oob, obuf;               // all bytes, held, where the arena, the best lane's arrays, the buffer
 struct df_tk tk;                                 // the fast lane's open block; the best lane's next in tk.i
 uint64_t acc; unsigned nb;                       // the sink's bits not yet a byte
 struct df_opt o; };
static uintptr_t df_st_lay(struct df_st *S, int best) {
 uintptr_t at = DF_UP(sizeof *S);
 memset(S, 0, sizeof *S);
 S->best = best;
 S->oar = at, at += DF_UP(DF_ARENA);
 S->oob = at, at += best ? DF_UP(DF_OB + DF_OF * sizeof(uint32_t)) : 0;
 S->obuf = at, at += DF_SCAP + 16;
 return S->size = at; }
// the arena and the best lane's finder over the buffer as it stands
static void df_st_view(struct df_st *S, struct df_ar *a) {
 uint8_t *B = (uint8_t*) S, *b = B + S->oob;
 struct df_opt *o = &S->o;
 df_carve(B + S->oar, a);
 if (!S->best) return;
 uint32_t *h = (uint32_t*) (b + DF_OB);
 uintptr_t ins = o->f.ins;
 o->f = (struct lzf) { B + S->obuf, S->n, h, h + (1u << 16), h + (2u << 16), h + (3u << 16), DF_WMASK, DF_WSIZE, ins,
                       16, DF_ODEPTH, 8, 258, DF_OMAXM };
 o->price = (uint32_t*) b, o->mo = o->price + DF_OBLOCK + 1, o->tok = o->mo + DF_OBLOCK + 1,
 o->best = o->tok + DF_OBLOCK + 1, o->len = (uint16_t*) (o->best + DF_OBLOCK),
 o->dist = o->len + DF_OBLOCK + 1, o->ml = o->md = NULL, o->capm = 0; }
// laid out, its tables zero -> fresh
static void df_st_init(struct df_st *S) {
 struct df_ar a;
 S->magic = DF_MAGIC;
 df_carve((uint8_t*) S + S->oar, &a);
 for (unsigned j = 0; j < 288; j++) a.fixll[j] = j < 144 ? 8 : j < 256 ? 9 : j < 280 ? 7 : 8;
 for (unsigned j = 0; j < 30; j++) a.fixld[j] = 5;
 df_hcodes(a.fixll, 288, 9, a.fixcl);
 df_hcodes(a.fixld, 30, 5, a.fixcd);
 df_tk0(&S->tk, 0, &a); }
static void df_rebase(uint32_t *t, uintptr_t n, uint32_t by) {
 for (uintptr_t i = 0; i < n; i++) t[i] = t[i] > by ? t[i] - by : 0; }
static void df_st_slide(struct df_st *S) {
 uint8_t *B = (uint8_t*) S;
 struct df_tk *z = &S->tk;
 uintptr_t lo = !S->best && z->i - z->i0 < 65536 ? z->i0 : z->i;
 uintptr_t by = (lo > DF_WSIZE ? lo - DF_WSIZE : 0) / DF_WSIZE * DF_WSIZE;
 memmove(B + S->obuf, B + S->obuf + by, S->n - by);
 S->n -= by, z->i -= by, z->i0 -= by;
 if (S->best) {
  df_rebase((uint32_t*) (B + S->oob + DF_OB), DF_OF, (uint32_t) by);
  S->o.f.ins -= by; }
 else {
  struct df_ar a;
  df_carve(B + S->oar, &a);
  df_rebase(a.head, 32768, (uint32_t) by), df_rebase(a.prev, 32768, (uint32_t) by); } }
// the most a feed of n bytes, or an end, may lay: a block is never more than a third over its bytes
static uintptr_t df_st_room(const struct df_st *S, uintptr_t n, int end) {
 const struct df_tk *z = &S->tk;
 uintptr_t open = (S->best ? 0 : z->i - z->i0) + S->n - z->i + n;
 if (!end && (S->best ? S->n - z->i + n < DF_OBLOCK + 258 : z->k + (S->n - z->i + n) < DF_TOKMAX)) return 16;
 return 2 * open + 1024; }
// n bytes of in, and with end the last block -> what is laid in o | -1 torn
static intptr_t df_st_feed(struct df_st *S, const uint8_t *in, uintptr_t n, int end, uint8_t *o, uintptr_t cap) {
 uint8_t *buf = (uint8_t*) S + S->obuf;
 struct df_ar a;
 struct df_tk *z = &S->tk;
 struct df_sink t = { o, 0, cap, S->acc, S->nb, 0 };
 df_st_view(S, &a);
 for (;;) {
  if (S->best)
   while (!t.err && S->n - z->i >= DF_OBLOCK + 258) S->o.f.n = S->n, z->i = df_oblock(buf, S->n, z->i, &t, &a, &S->o);
  else
   for (df_tok(buf, S->n, 0, z, &a); !t.err && z->k == DF_TOKMAX && z->i < S->n; df_tok(buf, S->n, 0, z, &a))
    df_flush(&t, &a, a.tok, z->k, z->xb, buf, z->i0, z->i, 0), df_tk0(z, z->i, &a);
  if (!n || t.err) break;
  if (S->n == DF_SCAP) df_st_slide(S), S->o.f.s = buf;
  uintptr_t k = DF_SCAP - S->n < n ? DF_SCAP - S->n : n;
  memcpy(buf + S->n, in, k), S->n += k, in += k, n -= k; }
 if (end && !t.err) {
  S->o.f.n = S->n;
  if (S->best)
   do z->i = df_oblock(buf, S->n, z->i, &t, &a, &S->o); while (z->i < S->n && !t.err);
  else
   for (int last = 0; !last && !t.err; df_tk0(z, z->i, &a)) {
    df_tok(buf, S->n, 1, z, &a), last = S->n <= z->i;
    df_flush(&t, &a, a.tok, z->k, z->xb, buf, z->i0, z->i, last); }
  df_align(&t), S->magic = 0; }
 if (S->o.ml) love_realloc(S->o.ml, 0), love_realloc(S->o.md, 0), S->o.ml = S->o.md = NULL;
 S->acc = t.acc, S->nb = t.nb;
 if (t.err) return S->magic = 0, -1;
 return (intptr_t) t.op; }

// the image lane, no twin: into the caller's buffer, the optimal parse
intptr_t deflate_raw(struct g *g, unsigned char const *in, uintptr_t n,
                        unsigned char *out, uintptr_t cap) {
 uint8_t *m = love_realloc(NULL, DF_ARENA);
 int64_t got;
 if (!m) return -1;
 got = df_go(in, 0, n, out, cap, m, 1);
 love_realloc(m, 0);
 return (intptr_t) got; }
// against a preset dictionary, inflate_dict's dic
intptr_t deflate_dict(struct g *g, unsigned char const *in, uintptr_t n,
                         unsigned char const *dic, uintptr_t nd, unsigned char *out, uintptr_t cap) {
 uint8_t *m = love_realloc(NULL, DF_ARENA), *s = m ? love_realloc(NULL, nd + n) : NULL;
 int64_t got = -1;
 if (s) memcpy(s, dic, nd), memcpy(s + nd, in, n), got = df_go(s, nd, nd + n, out, cap, m, 1);
 if (s) love_realloc(s, 0);
 if (m) love_realloc(m, 0);
 return (intptr_t) got; }

// nh chunks raw[end[j] .. end[j + 1]) under one code: tab a block of no tokens that states it, and
// each chunk its tokens after the reserved block type, inflate_shared's. parsed twice under the
// code the round before counted, so what is written is what the code was built from
#define DF_HROUNDS 3
intptr_t deflate_hot(struct g *g, unsigned char const *raw, uintptr_t const *end, uintptr_t nh,
                     unsigned char *z, uintptr_t cap, uintptr_t *zend,
                     unsigned char *tab, uintptr_t tcap) {
 uint8_t *m = love_realloc(NULL, DF_ARENA);
 struct df_opt *o = m ? df_onew() : NULL;
 uint32_t *tk = o ? love_realloc(NULL, (end[nh] - end[0]) * sizeof *tk) : NULL, *kn = tk ? love_realloc(NULL, nh * sizeof *kn) : NULL;
 intptr_t got = -1;
 struct df_ar a;
 if (!kn) goto out;
 df_carve(m, &a), df_fixed(&a);
 uint32_t fl[286], fd[30];
 for (unsigned r = 0; r < DF_HROUNDS; r++) {
  uint32_t nl[286] = {0}, nd[30] = {0}, *w = tk;
  for (uintptr_t j = 0; j < nh; j++) {
   uintptr_t B = end[j + 1] - end[j];
   uint8_t const *s = raw + end[j];
   uint64_t xb;
   df_oseek(o, s, B, 0);
   kn[j] = 0;
   for (uintptr_t i = 0, e; i < B; i = e) {           // a long one in the parse's own bites
    e = B - i > DF_OBLOCK ? i + DF_OBLOCK : B;
    if (!df_omatch(s, B, i, e - i, o)) goto out;
    for (unsigned q = 0; q < 286; q++) o->cl[q] = (uint32_t) a.fixll[q] << 4;
    for (unsigned q = 0; q < 30; q++) o->cd[q] = 5u << 4;
    if (r) df_ocost(o->cl, fl, 286), df_ocost(o->cd, fd, 30);
    unsigned k = df_opath(s, i, 0, e - i, o, &a, o->tok, &xb);
    for (unsigned q = 0; q < 286; q++) nl[q] += a.fl[q];
    for (unsigned q = 0; q < 30; q++) nd[q] += a.fd[q];
    memcpy(w, o->tok, k * sizeof *w), w += k, kn[j] += k; } }
  memcpy(fl, nl, sizeof fl), memcpy(fd, nd, sizeof fd); }
 struct df_plan p;
 struct df_sink t = { tab, 0, tcap, 0, 0, 0 };
 memcpy(a.fl, fl, sizeof fl), memcpy(a.fd, fd, sizeof fd), a.fl[256] += (uint32_t) nh - 1;
 df_price(&a, 0, 0, &p);
 df_wdyn(&t, &a, &p, 1);
 df_wtoks(&t, tk, 0, a.codl, a.lenl, a.codd, a.lend);
 df_align(&t);
 if (t.err) goto out;
 got = (intptr_t) t.op;
 t = (struct df_sink) { z, 0, cap, 0, 0, 0 };
 uint32_t *w = tk;
 zend[0] = 0;
 for (uintptr_t j = 0; j < nh; j++) {
  df_put(&t, 7, 3);
  df_wtoks(&t, w, kn[j], a.codl, a.lenl, a.codd, a.lend);
  df_align(&t);
  w += kn[j], zend[j + 1] = t.op; }
 if (t.err) got = -1;
out:
 if (kn) love_realloc(kn, 0);
 if (tk) love_realloc(tk, 0);
 if (o) df_ofree(o);
 if (m) love_realloc(m, 0);
 return got; }

love_noinline static struct g *host_deflate(struct g *g) {
 word sw = g->sp[0];
 uint8_t *m = strp(sw) ? love_realloc(NULL, DF_ARENA) : NULL;
 int64_t want, got;
 if (!m) { g->sp[0] = ZeroPoint; return g; }
 want = df_go((const uint8_t*) txt(sw), 0, len(sw), 0, (uintptr_t) -1, m, 0);
 if (want < 0) { love_realloc(m, 0); g->sp[0] = ZeroPoint; return g; }
 if (!ok(g = str0(g, (uintptr_t) want))) return love_realloc(m, 0), g;   // the source is re-read off the stack: str0 may move it
 got = df_go((const uint8_t*) txt(g->sp[1]), 0, len(g->sp[1]),
             (uint8_t*) txt(g->sp[0]), (uintptr_t) want, m, 0);
 love_realloc(m, 0);
 g->sp[1] = got != want ? ZeroPoint : g->sp[0];
 return g->sp++, g; }

// (deflate-best s) -> the raw stream | (): the image lane once, into a buffer at the stored bound
love_noinline static struct g *host_deflate_best(struct g *g) {
 word sw = g->sp[0];
 if (!strp(sw)) return g->sp[0] = ZeroPoint, g;
 uintptr_t n = len(sw), cap = n + n / 1024 + 64;
 uint8_t *out = love_realloc(NULL, cap);
 intptr_t got = out ? deflate_raw(g, (const uint8_t*) txt(sw), n, out, cap) : -1;
 if (got < 0) { if (out) love_realloc(out, 0); return g->sp[0] = ZeroPoint, g; }
 if (ok(g = str0(g, (uintptr_t) got))) memcpy(txt(g->sp[0]), out, (uintptr_t) got), g->sp[1] = g->sp[0], g->sp++;
 love_realloc(out, 0);
 return g; }

// (deflate-new best) -> a coder, deflate's or with best deflate-best's | (). (deflate-feed st b)
// -> the stream's bytes b lets out, maybe "" | () torn; (deflate-end st) -> the rest, the state spent
static struct str *df_cask(word x) {
 struct str *s = state_str(x);
 struct df_st *S = s && s->len >= sizeof(struct df_st) ? (struct df_st*) s->bytes : NULL;
 return S && S->magic == DF_MAGIC && S->size == s->len ? s : NULL; }

love_noinline static struct g *host_deflate_new(struct g *g) {
 word bw = g->sp[0];
 if (!oddp(bw) || getcharm(bw) < 0 || getcharm(bw) > 1) return g->sp[0] = ZeroPoint, g;
 struct df_st L;
 uintptr_t n = df_st_lay(&L, (int) getcharm(bw));
 union u *k = new_state(&g, n, L.obuf);           // the tables zero, the buffer not
 if (!k) return g;
 struct df_st *S = (struct df_st*) ((struct state*) k)->str->bytes;
 memcpy(S, &L, sizeof L), df_st_init(S);
 return g->sp[0] = word(k), g; }

// st and b, or st alone at the end -> the bytes laid | ()
static struct g *df_lay(struct g *g, int end) {
 uintptr_t ar = !end;                             // args past the state
 struct str *cs = df_cask(g->sp[0]);
 if (!cs || (!end && !strp(g->sp[1]))) return g->sp[ar] = ZeroPoint, g->sp += ar, g;
 struct df_st *S = (struct df_st*) cs->bytes;
 uintptr_t n = end ? 0 : len(g->sp[1]), cap = df_st_room(S, n, end);
 uint8_t *out = love_realloc(NULL, cap);
 intptr_t got = out ? df_st_feed(S, end ? (const uint8_t*) "" : (const uint8_t*) txt(g->sp[1]), n, end, out, cap) : -1;
 if (got >= 0 && ok(g = str0(g, (uintptr_t) got))) {   // pushes: out over the args
  memcpy(txt(g->sp[0]), out, (uintptr_t) got);
  g->sp[ar + 1] = g->sp[0], g->sp += ar + 1; }
 else if (ok(g)) g->sp[ar] = ZeroPoint, g->sp += ar;
 if (out) love_realloc(out, 0);
 return g; }
love_noinline static struct g *host_deflate_feed(struct g *g) { return df_lay(g, 0); }
love_noinline static struct g *host_deflate_end(struct g *g) { return df_lay(g, 1); }

static LvmWrap(lvm_deflate, host_deflate)
static LvmWrap(lvm_deflate_best, host_deflate_best)
static LvmWrap(lvm_deflate_new, host_deflate_new)
static LvmWrap(lvm_deflate_feed, host_deflate_feed)
static LvmWrap(lvm_deflate_end, host_deflate_end)

// arity one runs {impl, ret0}: lvm_cur would hand one operand too many (nifs.l)
LvDef("deflate", deflate, 1, "gz");
LvDef("deflate-best", deflate_best, 1, "gz");
LvDef("deflate-new", deflate_new, 1, "gz");
LvDef("deflate-feed", deflate_feed, 2, "gz");
LvDef("deflate-end", deflate_end, 1, "gz");
