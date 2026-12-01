// bz2.c -- bzip2, both directions: blocks lie on bit boundaries, so bz2.l holds none
//   (bz2e s level)   bytes -> a .bz2 stream, level 1..9 the block in 100k | ()
//   (bz2e-new level) a coder of one stream; (bz2e-feed st b) its bytes so far, (bz2e-end st) the rest
//   (bz2d s)         every .bz2 stream in s -> their bytes | 1 format, 2 corrupt, 3 end, 4 check,
//                    5 past BZ_OUTMAX
//   (bz2-new 0)      a state for reading a block at a time
//   (bz2-step st b eof)  the next piece of a block (or a stream's head or end) off b at st's bit ->
//                    (bytes . k), k whole bytes of b now behind it | -1 more of b wanted |
//                    0 every stream read | bz2d's codes. eof: b is all there is
#include "love.h"
#include "bytes.h"
#include <stdint.h>
#include <string.h>

#define BZ_RUNA 0
#define BZ_RUNB 1
#define BZ_GSIZE 50
#define BZ_MAXLEN 17                             // the coder's; a decoder takes up to 20

static void bz_crcs(uint32_t *t) {               // CRC-32/BZIP2: cksum's msb-first register
 for (uint32_t i = 0; i < 256; i++) t[i] = crc_msb(0, (uint8_t) i); }

// a growing byte sink, msb-first bits, and the decoder: laid and proved by bz.l
#include "bz_gen.h"

static void bw_put(struct bz_w *w, uint32_t v, unsigned k) {   // k <= 32
 w->acc = w->acc << k | (v & (uint32_t) ((1ull << k) - 1)), w->k += k;
 while (w->k >= 8) w->k -= 8, bw_byte(w, (uint8_t) (w->acc >> w->k)); }

static void bw_flush(struct bz_w *w) { if (w->k) bw_put(w, 0, 8 - w->k); }

struct bz_e {
 uint8_t *blk;                                  // the block after runs of four
 uint32_t *sa, *rk, *tmp, *cnt;                 // the rotation sort
 uint16_t *mtf;                                 // the symbols, EOB included
 uint8_t sel[BZ_MAXSEL], selm[BZ_MAXSEL];
 uint8_t len[6][258]; uint32_t code[6][258];
 uint32_t crct[256]; };

// prefix doubling, one stable counting sort a round; equal rotations land in any order
static void bz_sort(struct bz_e *e, uintptr_t n) {
 uint32_t *sa = e->sa, *rk = e->rk, *tmp = e->tmp, *cnt = e->cnt;
 const uint8_t *b = e->blk;
 uint32_t nc = 256;
 memset(cnt, 0, 256 * sizeof *cnt);
 for (uintptr_t i = 0; i < n; i++) cnt[b[i]]++;
 for (uint32_t c = 0, s = 0; c < 256; c++) { uint32_t t = cnt[c]; cnt[c] = s; s += t; }
 for (uintptr_t i = 0; i < n; i++) sa[cnt[b[i]]++] = (uint32_t) i;
 for (uintptr_t i = 0; i < n; i++) rk[i] = b[i];
 for (uintptr_t k = 1; k < n; k <<= 1) {
  // sa is in order of rk; shifted back by k it is in order of the second key
  for (uintptr_t j = 0; j < n; j++) tmp[j] = (uint32_t) (sa[j] >= k ? sa[j] - k : sa[j] + n - k);
  memset(cnt, 0, nc * sizeof *cnt);
  for (uintptr_t j = 0; j < n; j++) cnt[rk[tmp[j]]]++;
  for (uint32_t c = 0, s = 0; c < nc; c++) s += cnt[c], cnt[c] = s;
  for (uintptr_t j = n; j-- > 0; ) sa[--cnt[rk[tmp[j]]]] = tmp[j];
  uint32_t r = 0, *nr = tmp;
  nr[sa[0]] = 0;
  for (uintptr_t j = 1; j < n; j++) {
   uintptr_t a = sa[j - 1], c = sa[j], a2 = a + k, c2 = c + k;
   if (a2 >= n) a2 -= n;
   if (c2 >= n) c2 -= n;
   if (rk[a] != rk[c] || rk[a2] != rk[c2]) r++;
   nr[c] = r; }
  e->tmp = rk, e->rk = nr, rk = nr, tmp = e->tmp;
  nc = r + 1;
  if (nc == n) break; } }

// none over lim: a zero count is taken as one (every symbol wants a code), halved until it fits
static void bz_lens(uint8_t *len, const uint32_t *f0, unsigned n, unsigned lim) {
 uint32_t f[258], w[516]; int par[516], act[516];
 for (unsigned i = 0; i < n; i++) f[i] = f0[i] ? f0[i] : 1;
 for (;;) {
  unsigned m = n, na = n;
  for (unsigned i = 0; i < n; i++) w[i] = f[i], par[i] = -1, act[i] = (int) i;
  while (na > 1) {                              // the two lightest, joined
   unsigned a = 0, b = 1;
   if (w[act[b]] < w[act[a]]) a = 1, b = 0;
   for (unsigned i = 2; i < na; i++) {
    if (w[act[i]] < w[act[a]]) b = a, a = i;
    else if (w[act[i]] < w[act[b]]) b = i; }
   w[m] = w[act[a]] + w[act[b]], par[m] = -1;
   par[act[a]] = par[act[b]] = (int) m;
   unsigned hi = a > b ? a : b, lo = a > b ? b : a;
   act[hi] = act[--na];
   act[lo] = (int) m++; }
  unsigned mx = 0;
  for (unsigned i = 0; i < n; i++) {
   unsigned d = 0;
   for (int p = par[i]; p >= 0; p = par[p]) d++;
   len[i] = (uint8_t) (d ? d : 1);
   if (len[i] > mx) mx = len[i]; }
  if (mx <= lim) return;
  for (unsigned i = 0; i < n; i++) f[i] = 1 + f[i] / 2; } }

static void bz_codes(uint32_t *code, const uint8_t *len, unsigned n) {
 uint32_t v = 0;
 for (unsigned l = 1; l <= 20; l++) {
  for (unsigned i = 0; i < n; i++) if (len[i] == l) code[i] = v++;
  v <<= 1; } }

// one block: b[0..n) after runs of four, crc over its raw bytes
static void bz_block(struct bz_e *e, struct bz_w *w, uintptr_t n, uint32_t crc) {
 const uint8_t *b = e->blk;
 bz_sort(e, n);
 uint8_t inuse[256] = {0}, unseq[256];
 unsigned nuse = 0;
 for (uintptr_t i = 0; i < n; i++) inuse[b[i]] = 1;
 for (unsigned c = 0; c < 256; c++) if (inuse[c]) unseq[c] = (uint8_t) nuse++;
 unsigned alpha = nuse + 2;
 // the mtf, zero runs as RUNA/RUNB in bijective base two
 uint8_t yy[256];
 uint32_t freq[258] = {0}, orig = 0;
 uintptr_t nm = 0, z = 0;
 uint16_t *mv = e->mtf;
 for (unsigned i = 0; i < nuse; i++) yy[i] = (uint8_t) i;
 for (uintptr_t j = 0; j <= n; j++) {
  int last = j == n;
  uint8_t c = 0;
  if (!last) {
   uintptr_t s = e->sa[j];
   if (!s) orig = (uint32_t) j;
   c = unseq[b[s ? s - 1 : n - 1]]; }
  if (!last && yy[0] == c) { z++; continue; }
  if (z) {
   for (z--;; z = (z - 2) / 2) {
    uint16_t r = z & 1 ? BZ_RUNB : BZ_RUNA;
    mv[nm++] = r, freq[r]++;
    if (z < 2) break; }
   z = 0; }
  if (last) break;
  unsigned p = 1;
  uint8_t t = yy[1];
  yy[1] = yy[0];
  while (t != c) { uint8_t u = t; t = yy[++p]; yy[p] = u; }
  yy[0] = c;
  mv[nm++] = (uint16_t) (p + 1), freq[p + 1]++; }
 mv[nm++] = (uint16_t) (alpha - 1), freq[alpha - 1]++;
 // the tables: seeded by cutting the alphabet into equal-frequency bands, then refined
 unsigned ng = nm < 200 ? 2 : nm < 600 ? 3 : nm < 1200 ? 4 : nm < 2400 ? 5 : 6;
 {
  uintptr_t rem = nm; unsigned gs = 0;
  for (unsigned np = ng; np > 0; np--) {
   uintptr_t want = rem / np, got = 0; int ge = (int) gs - 1;
   while (got < want && ge < (int) alpha - 1) got += freq[++ge];
   if (ge > (int) gs && np != ng && np != 1 && (ng - np) % 2 == 1) got -= freq[ge--];
   for (unsigned v = 0; v < alpha; v++) e->len[np - 1][v] = (int) v >= (int) gs && (int) v <= ge ? 0 : 15;
   gs = (unsigned) (ge + 1), rem -= got; } }
 unsigned nsel = 0;
 for (int it = 0; it < 4; it++) {
  uint32_t rf[6][258];
  memset(rf, 0, sizeof rf);
  nsel = 0;
  for (uintptr_t gs = 0; gs < nm; gs += BZ_GSIZE) {
   uintptr_t ge = gs + BZ_GSIZE < nm ? gs + BZ_GSIZE : nm;
   uint32_t cost[6] = {0};
   for (uintptr_t i = gs; i < ge; i++)
    for (unsigned t = 0; t < ng; t++) cost[t] += e->len[t][mv[i]];
   unsigned bt = 0;
   for (unsigned t = 1; t < ng; t++) if (cost[t] < cost[bt]) bt = t;
   e->sel[nsel++] = (uint8_t) bt;
   for (uintptr_t i = gs; i < ge; i++) rf[bt][mv[i]]++; }
  for (unsigned t = 0; t < ng; t++) bz_lens(e->len[t], rf[t], alpha, BZ_MAXLEN); }
 for (unsigned t = 0; t < ng; t++) bz_codes(e->code[t], e->len[t], alpha);
 {
  uint8_t pos[6];
  for (unsigned t = 0; t < ng; t++) pos[t] = (uint8_t) t;
  for (unsigned i = 0; i < nsel; i++) {
   uint8_t s = e->sel[i], j = 0, t = pos[0];
   while (t != s) { uint8_t u = t; t = pos[++j]; pos[j] = u; }
   pos[0] = t, e->selm[i] = j; } }
 bw_put(w, 0x314159, 24), bw_put(w, 0x265359, 24);
 bw_put(w, crc, 32), bw_put(w, 0, 1), bw_put(w, orig, 24);
 unsigned u16 = 0;
 for (unsigned i = 0; i < 16; i++)
  for (unsigned j = 0; j < 16; j++) if (inuse[i * 16 + j]) { u16 |= 1u << (15 - i); break; }
 bw_put(w, u16, 16);
 for (unsigned i = 0; i < 16; i++) if (u16 >> (15 - i) & 1) {
  unsigned m = 0;
  for (unsigned j = 0; j < 16; j++) m = m << 1 | inuse[i * 16 + j];
  bw_put(w, m, 16); }
 bw_put(w, ng, 3), bw_put(w, nsel, 15);
 for (unsigned i = 0; i < nsel; i++) bw_put(w, ((1u << e->selm[i]) - 1) << 1, e->selm[i] + 1u);
 for (unsigned t = 0; t < ng; t++) {
  unsigned c = e->len[t][0];
  bw_put(w, c, 5);
  for (unsigned v = 0; v < alpha; v++) {
   for (; c < e->len[t][v]; c++) bw_put(w, 2, 2);
   for (; c > e->len[t][v]; c--) bw_put(w, 3, 2);
   bw_put(w, 0, 1); } }
 for (uintptr_t i = 0, g = 0; i < nm; i++) {
  if (i && i % BZ_GSIZE == 0) g++;
  unsigned t = e->sel[g];
  bw_put(w, e->code[t][mv[i]], e->len[t][mv[i]]); } }

static void bz_efree(struct bz_e *e) {
 void *p[] = {e->blk, e->sa, e->rk, e->tmp, e->cnt, e->mtf};
 for (unsigned i = 0; i < sizeof p / sizeof *p; i++) if (p[i]) love_realloc(p[i], 0);
 love_realloc(e, 0); }

// the coder's scratch for a level, its block blk when given (the caller's, never freed) | NULL
static struct bz_e *bz_eopen(unsigned level, uint8_t *blk) {
 uintptr_t bn = level * 100000u - 19 + 8;
 struct bz_e *e = love_realloc(NULL, sizeof *e);
 if (!e) return NULL;
 memset(e, 0, sizeof *e);
 e->blk = blk ? blk : love_realloc(NULL, bn);
 e->sa = love_realloc(NULL, bn * 4), e->rk = love_realloc(NULL, bn * 4);
 e->tmp = love_realloc(NULL, bn * 4), e->cnt = love_realloc(NULL, (bn > 256 ? bn : 256) * 4);
 e->mtf = love_realloc(NULL, (bn + 2) * 2);
 if (e->blk && e->sa && e->rk && e->tmp && e->cnt && e->mtf) return bz_crcs(e->crct), e;
 if (blk) e->blk = NULL;
 return bz_efree(e), NULL; }

// runs of four and more from s[*pi] into blk[*pk..], four and a count, while the block has room and,
// short of end, the longest run is all in s[0..n) -> 1 the block is full
static int bz_runs(const uint32_t *crct, uint8_t *blk, uintptr_t lim, const uint8_t *s, uintptr_t n, int end,
                   uintptr_t *pi, uintptr_t *pk, uint32_t *pcrc) {
 uintptr_t i = *pi, k = *pk;
 uint32_t crc = *pcrc;
 int full = 0;
 while (i < n && (end || n - i >= 255)) {
  uintptr_t r = 1;
  while (i + r < n && r < 255 && s[i + r] == s[i]) r++;
  uintptr_t sz = r < 4 ? r : 5;
  if (k + sz > lim) { full = 1; break; }
  for (uintptr_t j = 0; j < r; j++) crc = crc << 8 ^ crct[(crc >> 24 ^ s[i]) & 255];
  for (uintptr_t j = 0; j < (r < 4 ? r : 4); j++) blk[k++] = s[i];
  if (r >= 4) blk[k++] = (uint8_t) (r - 4);
  i += r; }
 *pi = i, *pk = k, *pcrc = crc;
 return full; }

// s[0..n) -> a whole .bz2 stream in *w; 0 ok, -1 out of memory
static int bz_enc(const uint8_t *s, uintptr_t n, unsigned level, struct bz_w *w) {
 uintptr_t lim = level * 100000u - 19;
 struct bz_e *e = bz_eopen(level, NULL);
 if (!e) return -1;
 bw_put(w, 0x425a68, 24), bw_put(w, 48 + level, 8);
 uint32_t all = 0;
 for (uintptr_t i = 0; i < n; ) {
  uintptr_t k = 0;
  uint32_t crc = 0xffffffffu;
  bz_runs(e->crct, e->blk, lim, s, n, 1, &i, &k, &crc);
  crc = ~crc;
  all = (all << 1 | all >> 31) ^ crc;
  bz_block(e, w, k, crc); }
 bw_put(w, 0x177245, 24), bw_put(w, 0x385090, 24), bw_put(w, all, 32);
 bw_flush(w);
 bz_efree(e);
 return w->bad ? -1 : 0; }

// the coder as a stream: bz_enc's blocks, a run that might go on carried to the next feed. the
// state holds the block and the bits not yet a byte; the sort's scratch lives for one block
#define BZ_EMAGIC 0x627a3265u
struct bz_es { uint32_t magic, level, said, crc, all, crct[256]; uintptr_t size, k, nc; uint64_t acc; unsigned bits;
               uint8_t carry[256]; };
#define BZ_EHEAD ((sizeof(struct bz_es) + 7) & ~(uintptr_t) 7)
static uintptr_t bz_es_size(unsigned level) { return BZ_EHEAD + level * 100000u - 19 + 8; }
static void bz_es_init(struct bz_es *S, unsigned level) {
 memset(S, 0, sizeof *S);
 S->magic = BZ_EMAGIC, S->level = level, S->crc = 0xffffffffu, S->size = bz_es_size(level);
 bz_crcs(S->crct); }
static int bz_es_close(struct bz_es *S, struct bz_w *w) {
 struct bz_e *e = bz_eopen(S->level, (uint8_t*) S + BZ_EHEAD);
 if (!e) return -1;
 uint32_t crc = ~S->crc;
 S->all = (S->all << 1 | S->all >> 31) ^ crc;
 bz_block(e, w, S->k, crc);
 e->blk = NULL, bz_efree(e);
 S->k = 0, S->crc = 0xffffffffu;
 return 0; }
// n bytes of in, and with end the last block and the stream's crc -> 0, the bytes in *w | -1
static int bz_es_feed(struct bz_es *S, const uint8_t *in, uintptr_t n, int end, struct bz_w *w) {
 uintptr_t m = S->nc + n, i = 0, lim = S->level * 100000u - 19;
 uint8_t *s = love_realloc(NULL, m ? m : 1), *blk = (uint8_t*) S + BZ_EHEAD;
 if (!s) return -1;
 memcpy(s, S->carry, S->nc), memcpy(s + S->nc, in, n);
 w->acc = S->acc, w->k = S->bits;
 if (!S->said) bw_put(w, 0x425a68, 24), bw_put(w, 48 + S->level, 8), S->said = 1;
 int rc = 0;
 while (!rc && bz_runs(S->crct, blk, lim, s, m, end, &i, &S->k, &S->crc)) rc = bz_es_close(S, w);
 if (!rc && end) {
  if (S->k) rc = bz_es_close(S, w);
  bw_put(w, 0x177245, 24), bw_put(w, 0x385090, 24), bw_put(w, S->all, 32);
  bw_flush(w), S->magic = 0; }
 rc = rc || w->bad;
 if (!rc) S->nc = m - i, memcpy(S->carry, s + i, S->nc);
 S->acc = w->acc, S->bits = w->k;
 love_realloc(s, 0);
 if (rc) S->magic = 0;
 return rc ? -1 : 0; }

static uintptr_t br_used(struct bz_r *r) { return r->i * 8 - r->k; }  // bits consumed

// every stream in s[0..n) -> 0 | an error; -1 out of memory
static int bz_dec(const uint8_t *s, uintptr_t n, struct bz_w *w) {
 struct bz_d *d = love_realloc(NULL, sizeof *d);
 if (!d) return -1;
 bz_crcs(d->crct);
 struct bz_r r = { s, 0, n, 0, 0 };
 int rc = 0;
 for (unsigned nstream = 0;; nstream++) {
  uintptr_t at = br_used(&r) / 8;
  if (at + 4 > n || s[at] != 'B' || s[at + 1] != 'Z' || s[at + 2] != 'h' || s[at + 3] < '1' || s[at + 3] > '9') {
   rc = nstream ? 0 : at + 4 > n && !memcmp(s + at, "BZh", n - at < 3 ? n - at : 3) ? 3 : 1;
   break; }                                      // after the first, what follows is trailing garbage
  unsigned level = s[at + 3] - '0';
  r.i = at + 4, r.k = 0, r.acc = 0;
  uint32_t all = 0;
  for (;;) {
   uint32_t m1 = br_get(&r, 24), m2 = br_get(&r, 24);
   if (br_past(&r)) { rc = 3; break; }
   if (m1 == 0x314159 && m2 == 0x265359) {
    if ((rc = bz_dblock(d, &r, level)) || (rc = bz_dwalk(d, w, UINTPTR_MAX))) break;
    all = (all << 1 | all >> 31) ^ d->bc; }
   else if (m1 == 0x177245 && m2 == 0x385090) {
    uint32_t c = br_get(&r, 32);
    if (br_past(&r)) rc = 3;
    else if (c != all) rc = 4;
    r.k -= r.k % 8;                              // the stream ends on a byte
    break; }
   else { rc = 2; break; } }
  if (rc) break; }
 if (rc == 2 && br_past(&r)) rc = 3;      // nonsense read off the end is a short stream
 love_realloc(d, 0);
 return w->bad ? -1 : rc; }

// bz_dec's walk cut at its blocks, and a block's bytes at BZ_ROOM; a block running past what the
// caller holds waits for a longer try. the state's bz_d follows it, a walk's place kept there
#define BZ_MAGIC 0x627a3273u
#define BZ_ROOM (1u << 20)
struct bz_st { uint64_t magic, bit; uint32_t mode, level, all, nstream; };
enum { BZ_MORE = 10, BZ_DONE = 11 };
static int bz_walk(struct bz_st *S, struct bz_d *d, struct bz_w *w) {
 int rc = bz_dwalk(d, w, BZ_ROOM);
 if (rc == 1) return 0;
 if (rc) return rc < 0 ? (w->big ? 5 : -1) : rc;
 S->all = (S->all << 1 | S->all >> 31) ^ d->bc, S->mode = 1;
 return 0; }
static int bz_step(struct bz_st *S, struct bz_d *d, const uint8_t *s, uintptr_t n, int eof, struct bz_w *w) {
 if (S->mode == 2) return bz_walk(S, d, w);
 uintptr_t at = S->bit / 8;
 if (at > n) return 2;
 if (!S->mode) {                                 // a stream's head, on a byte
  if (n - at < 4 && !eof) return BZ_MORE;
  if (n - at < 4 || s[at] != 'B' || s[at + 1] != 'Z' || s[at + 2] != 'h' || s[at + 3] < '1' || s[at + 3] > '9')
   return S->nstream ? BZ_DONE : n - at < 4 && !memcmp(s + at, "BZh", n - at < 3 ? n - at : 3) ? 3 : 1;
  S->level = s[at + 3] - '0', S->all = 0, S->mode = 1, S->bit = (at + 4) * 8;
  return 0; }
 struct bz_r r = { s, at, n, 0, 0 };
 if (S->bit % 8) br_get(&r, S->bit % 8);
 uint32_t m1 = br_get(&r, 24), m2 = br_get(&r, 24);
 int rc;
 if (br_past(&r)) return eof ? 3 : BZ_MORE;
 if (m1 == 0x314159 && m2 == 0x265359) {
  rc = bz_dblock(d, &r, S->level);
  if (rc && br_past(&r)) return eof ? 3 : BZ_MORE;
  if (rc) return rc;
  S->bit = br_used(&r), S->mode = 2;
  return bz_walk(S, d, w); }
 if (m1 == 0x177245 && m2 == 0x385090) {
  uint32_t c = br_get(&r, 32);
  if (br_past(&r)) return eof ? 3 : BZ_MORE;
  if (c != S->all) return 4;
  r.k -= r.k % 8;                                // the stream ends on a byte
  S->bit = br_used(&r), S->mode = 0, S->nstream++;
  return 0; }
 return 2; }

#ifndef BZ_STANDALONE
// the nifs: str0 may collect, so a string is re-read off the stack after it
love_noinline static struct g *host_bz2e(struct g *g) {
 word sw = g->sp[0], lw = g->sp[1];
 if (!strp(sw) || !oddp(lw) || getcharm(lw) < 1 || getcharm(lw) > 9) {
  g->sp[1] = ZeroPoint, g->sp += 1; return g; }
 struct bz_w w = {0};
 int rc = bz_enc((const uint8_t*) txt(sw), len(sw), (unsigned) getcharm(lw), &w);
 if (!rc && ok(g = str0(g, w.on))) {           // pushes: out over the two
  memcpy(txt(g->sp[0]), w.p, w.on);
  g->sp[2] = g->sp[0], g->sp += 2; }
 else if (ok(g)) g->sp[1] = ZeroPoint, g->sp += 1;
 if (w.p) love_realloc(w.p, 0);
 return g; }

// for a C caller with no g (srctree.c): exactly cap bytes into out -> cap, else -1
intptr_t bz2_into(unsigned char const *s, uintptr_t n, unsigned char *out, uintptr_t cap) {
 struct bz_w w = { .p = out, .oc = cap, .fix = 1 };
 return bz_dec(s, n, &w) || w.on != cap ? -1 : (intptr_t) cap; }

love_noinline static struct g *host_bz2d(struct g *g) {
 word sw = g->sp[0];
 if (!strp(sw)) { g->sp[0] = ZeroPoint; return g; }
 struct bz_w w = {0};
 int rc = bz_dec((const uint8_t*) txt(sw), len(sw), &w);
 if (w.big) g->sp[0] = putcharm(5);
 else if (rc > 0) g->sp[0] = putcharm(rc);
 else if (rc < 0) g->sp[0] = ZeroPoint;
 else if (ok(g = str0(g, w.on))) {
  if (w.on) memcpy(txt(g->sp[0]), w.p, w.on);
  g->sp[1] = g->sp[0], g->sp++; }
 if (w.p) love_realloc(w.p, 0);
 return g; }

#define BZ_STSIZE (sizeof(struct bz_st) + sizeof(struct bz_d))
static struct str *bz_cask(word x) {
 struct str *s = state_str(x);
 return s && s->len == BZ_STSIZE && ((struct bz_st*) s->bytes)->magic == BZ_MAGIC ? s : NULL; }
love_noinline static struct g *host_bz2_new(struct g *g) {
 union u *k = new_state(&g, BZ_STSIZE, BZ_STSIZE);
 if (!k) return g;
 uint8_t *b = (uint8_t*) ((struct state*) k)->str->bytes;
 ((struct bz_st*) b)->magic = BZ_MAGIC;
 bz_crcs(((struct bz_d*) (b + sizeof(struct bz_st)))->crct);
 return g->sp[0] = word(k), g; }
love_noinline static struct g *host_bz2_step(struct g *g) {
 struct str *cs = bz_cask(g->sp[0]);
 if (!cs || !strp(g->sp[1])) return g->sp[2] = ZeroPoint, g->sp += 2, g;
 struct bz_st *S = (struct bz_st*) cs->bytes;
 struct bz_d *d = (struct bz_d*) (cs->bytes + sizeof *S);
 struct bz_w w = {0};
 int rc = bz_step(S, d, (const uint8_t*) txt(g->sp[1]), len(g->sp[1]), oddp(g->sp[2]) && getcharm(g->sp[2]), &w);
 if (rc) {
  if (w.p) love_realloc(w.p, 0);
  return g->sp[2] = rc == BZ_MORE ? putcharm(-1) : rc == BZ_DONE ? putcharm(0) : rc < 0 ? ZeroPoint : putcharm(rc),
         g->sp += 2, g; }
 uintptr_t k = S->bit / 8;                       // the bytes behind it, for the caller to drop
 S->bit -= 8 * k;
 if (!ok(g = have(g, str_width(w.on) + Width(struct chain)))) { if (w.p) love_realloc(w.p, 0); return g; }
 struct str *o = ini_str(bump(g, str_width(w.on)), w.on);
 if (w.on) memcpy(o->bytes, w.p, w.on);
 if (w.p) love_realloc(w.p, 0);
 struct chain *c = ini_chain(bump(g, Width(struct chain)), (intptr_t) o, putcharm((intptr_t) k));
 return g->sp[2] = word(c), g->sp += 2, g; }

// (bz2e-new level) -> a coder | (). (bz2e-feed st b) -> the stream's bytes b lets out, maybe ""
// | () torn; (bz2e-end st) -> the rest, the state spent
static struct str *bz_ecask(word x) {
 struct str *s = state_str(x);
 struct bz_es *S = s && s->len >= sizeof(struct bz_es) ? (struct bz_es*) s->bytes : NULL;
 return S && S->magic == BZ_EMAGIC && S->size == s->len ? s : NULL; }
love_noinline static struct g *host_bz2e_new(struct g *g) {
 word lw = g->sp[0];
 if (!oddp(lw) || getcharm(lw) < 1 || getcharm(lw) > 9) return g->sp[0] = ZeroPoint, g;
 unsigned level = (unsigned) getcharm(lw);
 union u *k = new_state(&g, bz_es_size(level), 0);
 if (!k) return g;
 bz_es_init((struct bz_es*) ((struct state*) k)->str->bytes, level);
 return g->sp[0] = word(k), g; }
static struct g *bz_lay(struct g *g, int end) {
 uintptr_t ar = !end;                             // args past the state
 struct str *cs = bz_ecask(g->sp[0]);
 if (!cs || (!end && !strp(g->sp[1]))) return g->sp[ar] = ZeroPoint, g->sp += ar, g;
 struct bz_w w = {0};
 int rc = bz_es_feed((struct bz_es*) cs->bytes, end ? (const uint8_t*) "" : (const uint8_t*) txt(g->sp[1]),
                     end ? 0 : len(g->sp[1]), end, &w);
 if (!rc && ok(g = str0(g, w.on))) {             // pushes: out over the args
  if (w.on) memcpy(txt(g->sp[0]), w.p, w.on);
  g->sp[ar + 1] = g->sp[0], g->sp += ar + 1; }
 else if (ok(g)) g->sp[ar] = ZeroPoint, g->sp += ar;
 if (w.p) love_realloc(w.p, 0);
 return g; }
love_noinline static struct g *host_bz2e_feed(struct g *g) { return bz_lay(g, 0); }
love_noinline static struct g *host_bz2e_end(struct g *g) { return bz_lay(g, 1); }

static LvmWrap(lvm_bz2e, host_bz2e)
static LvmWrap(lvm_bz2e_new, host_bz2e_new)
static LvmWrap(lvm_bz2e_feed, host_bz2e_feed)
static LvmWrap(lvm_bz2e_end, host_bz2e_end)
static LvmWrap(lvm_bz2d, host_bz2d)
static LvmWrap(lvm_bz2_new, host_bz2_new)
static LvmWrap(lvm_bz2_step, host_bz2_step)

LvDef("bz2e", bz2e, 2, "bz2");
LvDef("bz2e-new", bz2e_new, 1, "bz2");
LvDef("bz2e-feed", bz2e_feed, 2, "bz2");
LvDef("bz2e-end", bz2e_end, 1, "bz2");
LvDef("bz2d", bz2d, 1, "bz2");
LvDef("bz2-new", bz2_new, 1, "bz2");
LvDef("bz2-step", bz2_step, 3, "bz2");
#endif
