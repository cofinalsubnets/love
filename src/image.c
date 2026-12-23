// image.c -- the heap image (doc/misc/snapshot.md): the compacted live heap with every
// pointer-bearing word encoded in place. the codec is stdio-free and every build links it;
// the file io past it is hosted only
#define _GNU_SOURCE
#include "love.h"
// a lazy wake decodes a chunk at first touch: needs moonlibc's door retrying a refused address (__love_efault)
#if defined(__moonlibc__) && __STDC_HOSTED__ && !defined(__wasm__)
#define ImageLazy 1
#include <signal.h>
#include <stdlib.h>
#include <fcntl.h>
#include <unistd.h>
#include <sys/mman.h>
#else
#define ImageLazy 0
#endif
struct img_ctx;
struct chain; struct hc; struct image_hdr; struct img_dec; struct img_dic; struct img_ord;
static love_noinline intptr_t img_decode_cold(intptr_t v, struct img_dec *d);
static int
 img_lt_pair(struct img_ord const *o, uintptr_t i, uintptr_t j),
 img_lt_word(struct img_ord const *o, uintptr_t i, uintptr_t j),
 img_nom_before(word a, word b),
 img_tok(word const *key, uint16_t const *tk, word v),
 img_walk(word *base, uintptr_t lo, uintptr_t hi, char *code, uintptr_t cn, int lazy);
static intptr_t
 image_ap_index(intptr_t ap),
 image_ap_resolve(intptr_t idx),
 image_fn_index(intptr_t v),
 image_fn_resolve(intptr_t j),
 image_fn_slot(word const *cell),
 image_imm_index(word v),
 img_decode(intptr_t v, struct img_dec *d),
 img_encode(struct img_ctx *x, intptr_t v);
static struct g
 *img_canon_symbols(struct g *g),
 *img_canon_serials(struct g *g),
 *img_wake(void const *buf, uintptr_t len, int kept);
static uintptr_t
 hc_hchain(struct chain *c),
 hc_hstr(struct str *s),
 hc_off(struct hc *h, word x),
 hc_stride(struct g *g, unsigned char const *m, word const *base, union u *p, int *fzp),
 image_datasize(union u *d, void const *s),
 image_nhost(void),
 image_objsize(struct g *g, union u *p),
 img_dict(word *sorted, uintptr_t nw, word *dict, uintptr_t *cnt),
 img_hash(word v),
 img_remap(struct img_ctx const *x, uintptr_t bo),
 img_stream(unsigned char *out, word const *blob, uintptr_t nw, uintptr_t i0, struct img_dic const *d,
            uintptr_t *last);
static unsigned img_width(uintptr_t v);
static unsigned char const *img_expand(word *out, uintptr_t nw, uintptr_t i0, unsigned char const *p,
                                       unsigned char const *end, word const *dict);
static unsigned char hc_flag(struct hc *h, word x), *hc_fzmap(struct g *g, word const *base, word const *hp);
static void
 *img_wire(struct g *g, struct image_hdr *H, word const *blob, uintptr_t nw, char const *cseg,
           uintptr_t const *cb, uintptr_t ncb, uintptr_t *outlen),
 image_root_enc(struct img_ctx *x, word v, uint64_t *tag, uint64_t *val),
 img_hashcons(struct g *g),
 img_ord_sift(struct img_ord const *o, uintptr_t i, uintptr_t n),
 img_ord_swap(struct img_ord const *o, uintptr_t i, uintptr_t j),
 img_sort(struct img_ord const *o, uintptr_t n);
static word
 *img_build(struct g *g, struct image_hdr *Ho, struct image_bad *bad, struct image_opt const *opt,
            uintptr_t *outnw, char **cseg, uintptr_t *ncode, uintptr_t **cbo, uintptr_t *ncbo),
 hc_can(struct hc *h, word x),
 hc_intern(struct hc *h, union u *p, uintptr_t hv),
 image_root_dec(uint64_t tag, uint64_t val, word *base, uintptr_t nw, int *bad);
// lvm_* that appear as an object's ap but are not in love_def1[]
static lvm_t *const image_extra_aps[] = {
 lvm_chain, lvm_tray, lvm_sym, lvm_nom, lvm_str, lvm_big, lvm_gembox, lvm_twinbox,  // data sentinels
 lvm_tab, lvm_cask, lvm_vat, lvm_coin, lvm_port_io,                                   // ..and thread aps
 lvm_cur, lvm_help, lvm_ret0, lvm_ap, lvm_ret,                                         // dispatchers
 // embedded directly by compiled threads; odd on thumb, so else they pass as fixnums
 lvm_callk, lvm_kcall, lvm_jump, lvm_scare, lvm_unc,
 lvm_fputbn, lvm_yield_sw, lvm_yield_nif, lvm_task_exit,
 _lvm_yieldk,     // a task parked mid-yield carries it
 lvm_deferfwd,    // a deferred native whose compile declined
 lvm_firstcall,   // ..and one not called yet
 lvm_countfwd };  // a counting one
// a data object's words, as the gc sizes it. d carries the kind, s the length words: two
// homes only in a fused load, the ap decoded into the pool while the payload is still in the blob
static uintptr_t image_datasize(union u *d, void const *s) {
 switch (love_typ(d)) {
  case DChain: return Width(struct chain);
  case DMint:  return Width(struct mint);
  case DNom:   return Width(struct nom);
  case DGem:   return Width(struct gem);
  case DTwin:  return Width(struct twin);
  case DString:return str_width(((struct str const*) s)->len);
  case DBig:   return b2w(big_bytes((struct big*)(word) s));
  case DTray:  return b2w(love_tray_bytes((struct tray*)(word) s));
  case DTab:   return Width(struct tablet); }
 return 0; }
static uintptr_t image_objsize(struct g *g, union u *p) {
 if (in_data(p->ap)) return image_datasize(p, p);
 word *term = (word*) ttag(g, p);
 return (uintptr_t)(term - (word*) p) + 1; }
// the host nif slice: the link-order love_nifs bracket, indexed by position -- so its order
// and count are image contract, checked by name in image_fp
static love_inline uintptr_t image_nhost(void) { return (uintptr_t)(__stop_love_nifs - __start_love_nifs); }
static love_inline struct def const *image_host_def(uintptr_t k) { return __start_love_nifs + k; }
static love_inline intptr_t image_host_x(uintptr_t k) { return image_host_def(k)->v.x; }

// the op index: (address, kind:index) pairs, open-addressed, laid in the tables' own order so
// a probe's first hit is theirs. filled once by love_once (ops_fill), read-only after
enum { OpExtra, OpDef, OpFn, OpHost };
#define OpKindShift (sizeof(word) * 8 - 2)
#define OpMask(k) (1u << (k))
static word *op_rows;
static uintptr_t op_bits;              // the table holds 1 << op_bits rows
static uint64_t op_fp;                 // image_fp, laid with the table
static love_inline uintptr_t op_home(intptr_t a) {
 return (uintptr_t) a * (uintptr_t) 0x9e3779b97f4a7c15u >> (sizeof(uintptr_t) * 8 - op_bits); }
// the first row at a whose kind the mask admits, -1 for none
static intptr_t op_seek(intptr_t a, unsigned mask) {
 uintptr_t m = ((uintptr_t) 1 << op_bits) - 1;
 for (uintptr_t r = op_home(a); op_rows[2 * r]; r = (r + 1) & m)
  if (op_rows[2 * r] == (word) a && mask >> ((uintptr_t) op_rows[2 * r + 1] >> OpKindShift) & 1)
   return (intptr_t) r;
 return -1; }
static love_inline uintptr_t op_kind(intptr_t r) { return (uintptr_t) op_rows[2 * r + 1] >> OpKindShift; }
static love_inline uintptr_t op_idx(intptr_t r) { return (uintptr_t) op_rows[2 * r + 1] & (((uintptr_t) 1 << OpKindShift) - 1); }

// lvm_* index <-> address: image_extra_aps, then love_def1, then the host slice
static intptr_t image_ap_index(intptr_t ap) {
 intptr_t r = op_seek(ap, OpMask(OpExtra) | OpMask(OpDef) | OpMask(OpHost));
 if (r < 0) return -1;
 uintptr_t k = op_kind(r), i = op_idx(r), e = countof(image_extra_aps);
 return (intptr_t) (k == OpExtra ? i : k == OpDef ? e + i : e + def1_n + i); }

static love_inline intptr_t image_ap_resolve(intptr_t idx) {
 uintptr_t e = countof(image_extra_aps), d = def1_n;
 if (idx < (intptr_t) e) return (intptr_t) image_extra_aps[idx];
 if (idx < (intptr_t)(e + d)) return love_def1[idx - e].v.x;
 uintptr_t k = (uintptr_t) idx - e - d;                    // a short roster reads 0
 return k < image_nhost() ? image_host_x(k) : 0; }

// the bare-fn lane: a nif fn a thread embeds, named as its cell's code slot (cell[2] under lvm_cur)
static intptr_t image_fn_slot(word const *cell) {
 return (intptr_t) (cell[0] == (word) lvm_cur ? cell[2] : cell[0]); }
static intptr_t image_fn_index(intptr_t v) {
 intptr_t r = op_seek(v, OpMask(OpFn));
 return r < 0 ? -1 : (intptr_t) op_idx(r); }
static intptr_t image_fn_resolve(intptr_t j) {
 uintptr_t d = def1_n;
 if (j < (intptr_t) d) return nif_cell(love_def1[j].v.k)
  ? image_fn_slot((word const*) love_def1[j].v.k) : 0;
 uintptr_t k = (uintptr_t) j - d;                          // a short roster reads 0
 return k < image_nhost() ? image_fn_slot((word const*) image_host_x(k)) : 0; }
// the out-of-pool immortals; NULL is met in a mid-eval dump's undressed rbuf/wbuf. every port
// vtable belongs here: a port's head carries its vt
static const word image_immortals[] = { ZeroPoint, EmptyString, (word) &love_stdin, (word) &love_stdout, (word) &love_stderr, 0, map_gap,
 (word) &love_fd_port_vt, (word) &to_vt, (word) &closed_vt, (word) &ci_vt, (word) &state_vt,
 (word) yield_c };   // g->ip's parked value
static intptr_t image_imm_index(word v) {
 for (uintptr_t i = 0; i < countof(image_immortals); i++) if (image_immortals[i] == v) return (intptr_t) i;
 return -1; }
// the buffer codec: save compacts and serializes {header, dictionary, token stream}; load
// validates, expands, decodes in place. a mismatched buffer -> NULL, a normal boot
/* bump on any wire format change, renumbering image_immortals included */
#define ImageMagic 0x32314f4e5349411aULL
#if defined(__x86_64__)
#define ImageArch 1
#elif defined(__aarch64__)
#define ImageArch 2
#elif defined(__riscv)
#define ImageArch 3
#else
#define ImageArch 0
#endif
// three guards refuse a foreign image: arch, fp (what the indices mean) and src (the carried C).
// code segment: [raw length, chunks, dict length, its deflated length], per chunk a CodeRow,
// the dictionary deflated, then the chunks as zstd frames against it -- or with no chunks the raw blobs.
// the dictionary is zstd's with tables: the preset, and the tables its chunks want
#define CodeSegHead (4 * sizeof(uint64_t))
#define CodeRow (3 * sizeof(uint64_t))                         // raw offset, coded offset, digest
#define CodeZChunk ((uintptr_t) 64 << 10)
#define CodeDict ((uintptr_t) 256 << 10)                       // the largest; a segment under 4x a size takes the next
#define CodeDictSpan 1536u                                    // the picker's spans, and the bytes of a shape
#define CodeDictShape 8u
#define CodeDictTabs ((uintptr_t) 1 << 10)                     // the tables' bound, past the content
// the dictionary's size for a code segment of n bytes: the largest that a quarter of it holds,
// 32K below that, where the picker declines
static uintptr_t code_dict_for(uintptr_t n) {
 uintptr_t k = n / 4 >> 10;
 return (k >= 256 ? 256 : k >= 112 ? 112 : k >= 64 ? 64 : 32) << 10; }
#ifndef CodeZLevel
#define CodeZLevel 15
#endif
// token stream: [raw length, chunks, shared code's length, dict length, its deflated length], per
// chunk a StreamRow, the shared code, the dictionary deflated, then the coded bytes or the raw stream.
// a chunk starts at an object boundary, so each one decodes and walks on its own. the hot chunks,
// what every run wakes, share one deflate code, and the last deflates alone; the rest are zstd
// frames against the dictionary, zstd's with tables as the code segment's
#define StreamSegHead (5 * sizeof(uint64_t))
#ifndef StreamDict
#define StreamDict ((uintptr_t) 110 << 10)
#endif
#define StreamDictTabs CodeDictTabs
#define StreamDictSpan 64u
#define StreamDictShape 5u
#ifndef StreamZLevel
#define StreamZLevel 19
#endif
#ifndef ImageHotChunks
#define ImageHotChunks 76
#endif
#define StreamRow (4 * sizeof(uint64_t))                       // first word, raw offset, deflated offset, digest
#define StreamZWords ((uintptr_t) 8 << 10)                     // ~16 KB raw: 2K deflated a third worse
#ifndef ImageZStream
#define ImageZStream 1
#endif
// roots: symbols, tasks, then every word of v0..end; enc and dec both bound by this
#define LvImgRoots (2 + (__builtin_offsetof(struct g, end) - __builtin_offsetof(struct g, v0)) / sizeof(word))
struct image_hdr {
 uint64_t magic, wordsize, nwords, arch, fp, nroot, src, nstream, next_serial, ncode, sum;
 uint64_t root_tag[LvImgRoots], root_val[LvImgRoots]; };   // a new v0 field rides with no codec change
// what this binary's indices mean (fnv-1a): the lanes' widths, every nif's name and module
// in order, and the struct g offsets natives read. LvGcStress moves none of them
static uint64_t fp_byte(uint64_t h, uint64_t b) { return (h ^ b) * 0x100000001b3u; }
static uint64_t fp_word(uint64_t h, uint64_t v) {
 for (int i = 0; i < 8; i++) h = fp_byte(h, v >> 8 * i & 0xff);
 return h; }
static uint64_t fp_name(uint64_t h, char const *s) {
 for (; s && *s; s++) h = fp_byte(h, (unsigned char) *s);
 return fp_byte(h, 0x100); }                       // a separator: "ab" "c" is not "a" "bc"
static uint64_t image_fp(void) {
 uint64_t h = 0xcbf29ce484222325u;
 uintptr_t nh = image_nhost();
 uint64_t const w[] = { countof(image_extra_aps), countof(image_immortals), def1_n, nh, LvImgRoots,
                        sizeof(struct g), __builtin_offsetof(struct g, reach) };
 for (uintptr_t i = 0; i < countof(w); i++) h = fp_word(h, w[i]);
 for (uintptr_t j = 0; j < def1_n; j++) h = fp_name(fp_name(h, love_def1[j].n), love_def1[j].m);
 for (uintptr_t k = 0; k < nh; k++) h = fp_name(fp_name(h, image_host_def(k)->n), image_host_def(k)->m);
 return h; }
// the carried C's digest (archive/srctree.c); 0 where no source container is linked
__attribute__((weak)) uint64_t image_carried_c(void) { return 0; }
static int img_damaged(void const *buf, uintptr_t len);
// why this binary refuses a header: 0 none, 1 format/arch/word, 2 another's tables, 3 other C,
// 4 a bad head digest
int image_why(void const *buf, uintptr_t len) {
 struct image_hdr H;
 if (len < sizeof H) return 1;
 memcpy(&H, buf, sizeof H);
 if (H.magic != ImageMagic || H.wordsize != sizeof(word) || H.arch != ImageArch) return 1;
 if (!love_once() || H.fp != op_fp) return 2;
 return H.src != image_carried_c() ? 3 : img_damaged(buf, len) ? 4 : 0; }
// `sum` covers the head (header with sum 0, dictionary, segment heads and tables, whole
// segments); each deflated chunk's row has its own. a bijective mix: one changed word always shows
uint64_t image_sum(void const *p, uintptr_t n, uint64_t h) {
 unsigned char const *b = p;
 uint64_t w;
 for (h ^= n * 0x9e3779b97f4a7c15ull; n >= 8; n -= 8, b += 8)
  memcpy(&w, b, 8), h = (h ^ w) * 0xff51afd7ed558ccdull, h ^= h >> 32;
 for (; n; n--) h = (h ^ *b++) * 0xff51afd7ed558ccdull, h ^= h >> 32;
 return h; }

// an image is wholly symbolic: a raw binary address refuses the dump, bad[] keeping the first
// few. base/hp are the compacted live half
struct img_ctx {
 struct g *g;
 word *base, *hp;
 uintptr_t nlvm, cb;              // the lvm lane's width and the code lane's floor
 uintptr_t cur_off, cur_ap;       // the object being encoded: offset + its hot
 int fail;                        // sticky
 uintptr_t bad[3 * 2]; int nbad;  // (offset, value, ap) of the first refusals
 // the code segment: live natives' blobs in walk order, [len, 0, code..] rounded to 16
 char *cseg; uintptr_t cn, ccap;
 struct img_code { uintptr_t a, off, h, n; } *ct; uintptr_t ctn, ctcap;
 // a hot-first layout: heap offsets (ob, nobj and nw after), blob offsets (nob), lay order
 // (ord). ob NULL: as they lie
 uintptr_t *ob, *nob, *ord, nobj; };
static intptr_t img_refuse(struct img_ctx *x, intptr_t v) {
 if (x->nbad < (int) (countof(x->bad) / 3))
  x->bad[3 * x->nbad] = x->cur_off, x->bad[3 * x->nbad + 1] = (uintptr_t) v,
  x->bad[3 * x->nbad + 2] = x->cur_ap, x->nbad++;
 return x->fail = 1, v; }

static void img_bad_out(struct img_ctx const *x, struct image_bad *bad) {
 if (!bad) return;
 for (int i = 0; i < 3 * x->nbad; i++) bad->q[i] = x->bad[i];
 bad->n = x->nbad; }

// a native's code address -> its offset in the segment, packed on first sight; -1 no room
static uintptr_t img_chash(char const *p, uintptr_t n) {          // fnv-1a
 uintptr_t h = (uintptr_t) 1469598103934665603u;
 for (uintptr_t i = 0; i < n; i++) h = (h ^ (unsigned char) p[i]) * (uintptr_t) 1099511628211u;
 return h; }
static intptr_t img_code_off(struct img_ctx *x, uintptr_t a) {
 for (uintptr_t i = 0; i < x->ctn; i++) if (x->ct[i].a == a) return (intptr_t) x->ct[i].off;
 if (code_seat(x->g, (char const*) a)) return -1;                 // a woken blob's bytes, unseated yet
 uintptr_t hd = 2 * sizeof(uintptr_t), n = code_len((char*) a), span = (hd + n + 1 + 15) & ~(uintptr_t) 15;
 // an identical blob packs once; the alias still gets a row, which the scan above reads
 uintptr_t hv = img_chash((char const*) a, n);
 intptr_t hit = -1;
 for (uintptr_t i = 0; i < x->ctn; i++)
  if (x->ct[i].h == hv && x->ct[i].n == n && !memcmp(x->cseg + x->ct[i].off, (char const*) a, n)) {
   hit = (intptr_t) x->ct[i].off; break; }
 if (hit < 0 && x->cn + span > x->ccap) {
  uintptr_t cap = x->ccap ? 2 * x->ccap : 1u << 16;
  while (cap < x->cn + span) cap *= 2;
  char *b = love_realloc(NULL, cap);
  if (!b) return -1;
  if (x->cseg) memcpy(b, x->cseg, x->cn), love_realloc(x->cseg, 0);
  x->cseg = b, x->ccap = cap; }
 if (x->ctn == x->ctcap) {
  uintptr_t cap = x->ctcap ? 2 * x->ctcap : 256;
  struct img_code *t = love_realloc(NULL, cap * sizeof *t);
  if (!t) return -1;
  if (x->ct) memcpy(t, x->ct, x->ctn * sizeof *t), love_realloc(x->ct, 0);
  x->ct = t, x->ctcap = cap; }
 uintptr_t off;
 if (hit >= 0) off = (uintptr_t) hit;
 else {
  off = x->cn + hd;
  memcpy(x->cseg + x->cn, (char*) a - hd, hd + n + 1);
  memset(x->cseg + x->cn + sizeof(uintptr_t), 0, sizeof(uintptr_t));   // the span is the arena's, not the image's
  memset(x->cseg + x->cn + hd + n + 1, 0, span - hd - n - 1);
  x->cn += span; }
 x->ct[x->ctn].a = a, x->ct[x->ctn].off = off, x->ct[x->ctn].h = hv, x->ct[x->ctn].n = n, x->ctn++;
 return (intptr_t) off; }

// a root -> (tag, payload): 0 raw, 1 word offset into the blob, 2 lvm index, 3 immortal index
static void image_root_enc(struct img_ctx *x, word v, uint64_t *tag, uint64_t *val) {
 intptr_t li = image_ap_index((intptr_t) v), ii;
 if (li >= 0) *tag = 2, *val = (uint64_t) li;  // ap table first: thumb aps are odd (see img_encode)
 else if (oddp(v)) *tag = 0, *val = (uint64_t) v;
 else if (ptr(v) >= x->base && ptr(v) < x->hp) *tag = 1, *val = (uint64_t) (img_remap(x, (uintptr_t) (ptr(v) - x->base) * sizeof(word)) / sizeof(word));
 else if ((ii = image_imm_index(v)) >= 0) *tag = 3, *val = (uint64_t) ii;
 else *tag = 0, *val = (uint64_t) v; }            // unexpected: kept absolute

// the blob's lanes (no reloc tables; the load re-walks):
//   heap pointer  -> its byte offset       [0, IdxBase)
//   lvm_* ap      -> IdxBase + 2*index     [IdxBase, IdxBase+2*NLVM)
//   immortal      -> IdxBase + 2*NLVM+2*ii
//   nif cell      -> its cell index and word offset (a baked partial's curry link)
//   native code   -> CodeBase + 2*offset       a blob's place in the segment
// no lane for a raw address: it refuses. the lanes start at a constant floor, not the blob's
// length, so one live set is one byte string under any budget. fixnums are odd, lanes even
// widths follow this link's nif count, so a codec walk reads them once, from its img_ctx or img_dec
#define ImageNImm ((uintptr_t) countof(image_immortals))
#define ImageCellW 16u   /* max nif-cell span (words) an interior link can sit in */
static love_inline uintptr_t image_nlvm(void) { return countof(image_extra_aps) + def1_n + image_nhost(); }
// the bare-fn lane: one slot per nif cell, love_def1's then the host slice's
static love_inline uintptr_t image_nfn(void) { return def1_n + image_nhost(); }
// an out-of-pool word's index, -1 for none: a hash keys a binary address by it, so a table
// orders alike in every build of one source
intptr_t image_seat(word v) {
 intptr_t i = image_ap_index((intptr_t) v);
 if (i >= 0) return i;
 if ((i = image_imm_index(v)) >= 0) return (intptr_t) image_nlvm() + i;
 return (i = image_fn_index((intptr_t) v)) >= 0 ? (intptr_t) (image_nlvm() + ImageNImm) + i : -1; }
// the lane floor, above any heap this codec encodes (a bigger dump refuses)
#if UINTPTR_MAX > 0xffffffffu
#define ImageIdxBase ((uintptr_t) 1 << 40)
#else
#define ImageIdxBase ((uintptr_t) 1 << 27)
#endif
// a word naming a native's code encodes as its segment offset, doubled so parity holds
static love_inline uintptr_t image_code_base(uintptr_t nlvm, uintptr_t nfn) {
 return ImageIdxBase + 2 * (nlvm + ImageNImm) + 2 * nlvm * ImageCellW + 2 * nfn; }
#define ImageCodeMax ((uintptr_t) 1 << 28)   /* bytes of code an image can carry */
// a root back: one naming past the pool or a table, or an empty slot, sets *bad
static word image_root_dec(uint64_t tag, uint64_t val, word *base, uintptr_t nw, int *bad) {
 if (tag == 0) return (word) val;
 if (tag == 1 && val < nw) return word(base + val);
 if (tag == 3 && val < ImageNImm) return image_immortals[val];
 word r = tag == 2 && val < image_nlvm() ? (word) image_ap_resolve((intptr_t) val) : 0;
 if (!r) *bad = 1;
 return r; }

// the instruction table for love's pick/place, so no code address lands in a love value.
// shares the image's numbering, but only for what an op cell can hold: a def1 row carrying a
// nif's run is that nif's value; its body fn rides the bare-fn lane behind the lvm lane
intptr_t op_index(intptr_t ap) {
#if !defined(__arm__)
 // a shortcut, not the answer: on thumb every fn address is odd, so charms are asked too
 if (oddp(ap)) return -1;
#endif
 // the host slice is nif cells too, so it is not asked
 intptr_t r = op_seek(ap, OpMask(OpExtra) | OpMask(OpFn)
                          | (nif_cell((union u const*) ap) ? 0 : OpMask(OpDef)));
 if (r < 0) return -1;
 uintptr_t k = op_kind(r), i = op_idx(r);
 return (intptr_t) (k == OpExtra ? i : k == OpDef ? countof(image_extra_aps) + i : image_nlvm() + i); }
// the nif cell whose run a body fn is, 0 for none: a thread names a nif by that fn
intptr_t fn_nif(intptr_t f) {
 intptr_t r = op_seek(f, OpMask(OpFn));
 if (r < 0) return 0;
 uintptr_t j = op_idx(r), d = def1_n;
 return j < d ? love_def1[j].v.x : image_host_x(j - d); }
// a def1 row's index by its value, -1 for none: the printer names a nif by its row
intptr_t def_index(intptr_t x) {
 intptr_t r = op_seek(x, OpMask(OpDef));
 return r < 0 ? -1 : (intptr_t) op_idx(r); }
intptr_t op_resolve(intptr_t i) {
 if (i < 0) return 0;
 uintptr_t nlvm = image_nlvm();
 if ((uintptr_t) i < nlvm) return image_ap_resolve(i);
 i -= (intptr_t) nlvm;
 return (uintptr_t) i < image_nfn() ? image_fn_resolve(i) : 0; }
// a heap byte offset -> its place in the blob; the identity where the layout is the heap's own
static uintptr_t img_remap(struct img_ctx const *x, uintptr_t bo) {
 if (!x->ob) return bo;
 uintptr_t w = bo / sizeof(word), lo = 0, hi = x->nobj;
 while (hi - lo > 1) { uintptr_t m = (lo + hi) / 2; if (x->ob[m] <= w) lo = m; else hi = m; }
 return x->nob[lo] * sizeof(word) + (bo - x->ob[lo] * sizeof(word)); }

// a profile's anchor: a string, whose bytes are the same on every arch, so a range kept as
// (anchor, offset, length) finds its words in any arch's heap. 32 bits: a key two strings share
// only misplaces a range. 0 for none, the heap's base
static uint64_t img_akey(unsigned char const *fzm, word const *base, union u *p) {
 if ((fzm && fzm[ptr(p) - base]) || !in_data(p->ap) || love_typ(p) != DString) return 0;   // love_typ means a kind only on a data cell
 struct str const *s = str(p);
 uint64_t r = 1469598103934665603u ^ (uint64_t) s->len * 1099511628211u;
 for (uintptr_t i = 0; i < s->len; i++) r = (r ^ (unsigned char) s->bytes[i]) * 1099511628211u;
 return ((r ^ r >> 32) & 0xffffffffu) | 1; }

// the anchors of a layout bake's heap, "offset key" a line, the key hex, for the profile to carry its ranges by
static void img_anchors_out(struct g *g, unsigned char const *fzm, word const *base, word const *hp) {
#if !ImageLazy
 (void) g, (void) fzm, (void) base, (void) hp; }
#else
 char const *f = getenv("LOVE_ANCHOR_OUT");
 int fd = f && *f ? open(f, O_WRONLY | O_CREAT | O_TRUNC, 0644) : -1;
 if (fd < 0) return;
 char b[48];
 for (union u *p = cell(base); ptr(p) < hp; ) {
  int fz;
  uint64_t v[2] = { (uint64_t) (ptr(p) - base), img_akey(fzm, base, p) };
  p = cell(ptr(p) + hc_stride(g, fzm, base, p, &fz));
  if (!v[1]) continue;
  int n = 0;
  for (int h = 0; h < 2; h++) {
   char d[24]; int m = 0; unsigned r = h ? 16 : 10;
   do d[m++] = "0123456789abcdef"[v[h] % r], v[h] /= r; while (v[h]);
   while (m) b[n++] = d[--m];
   b[n++] = h ? '\n' : ' '; }
  if (write(fd, b, (size_t) n) < 0) break; }
 close(fd); }
#endif

// the profile's (anchor, offset, length) rows -> word ranges in this heap, 2 a row; an anchor
// this heap lacks drops its row, an empty one stays to end its class. NULL when there is no room
static uint64_t *img_resolve(struct img_ctx *x, unsigned char const *fzm, uintptr_t const *ob, uintptr_t n,
                             uint64_t const *hot, uintptr_t nhot, uintptr_t *nr) {
 uintptr_t m = 1;
 while (m < 4 * n) m *= 2;
 uint64_t *tk = love_realloc(NULL, m * sizeof *tk), *r = tk ? love_realloc(NULL, 2 * (nhot + 1) * sizeof *r) : NULL;
 uintptr_t *to = r ? love_realloc(NULL, m * sizeof *to) : NULL;
 if (!to) { if (r) love_realloc(r, 0); if (tk) love_realloc(tk, 0); return NULL; }
 memset(tk, 0, m * sizeof *tk);
 for (uintptr_t k = 0; k < n; k++) {                // the first of a key wins
  uint64_t key = img_akey(fzm, x->base, cell(x->base + ob[k]));
  if (!key) continue;
  uintptr_t i = (uintptr_t) (key ^ key >> 29) & (m - 1);
  while (tk[i] && tk[i] != key) i = (i + 1) & (m - 1);
  if (!tk[i]) tk[i] = key, to[i] = ob[k]; }
 *nr = 0;
 for (uintptr_t j = 0; j < nhot; j++) {
  uint64_t key = hot[3 * j], d = hot[3 * j + 1], len = hot[3 * j + 2], at = 0;
  if (len && key) {
   uintptr_t i = (uintptr_t) (key ^ key >> 29) & (m - 1);
   while (tk[i] && tk[i] != key) i = (i + 1) & (m - 1);
   if (!tk[i]) continue;
   at = to[i]; }
  r[2 * *nr] = at + d, r[2 * *nr + 1] = len ? at + d + len : 0, ++*nr; }
 love_realloc(tk, 0), love_realloc(to, 0);
 return r; }

// the hot-first layout: the profile's ranges come in classes, an empty range ending one. an
// object goes by the first class whose ranges it starts in, then by how many of them, ties as
// they lie, the untouched last. 0 when there is no room, and the heap's own stands
enum { ImgClasses = 4, ImgKeys = (ImgClasses + 1) * 256 };
static uintptr_t img_key(unsigned char const *wt, unsigned char const *cl, uintptr_t k) {
 return (uintptr_t) ((cl[k] ? cl[k] - 1 : ImgClasses) * 256 + 255 - wt[k]); }
static int img_perm(struct img_ctx *x, unsigned char const *fzm, uintptr_t nw,
                    uint64_t const *prof, uintptr_t nprof) {
 uintptr_t n = 0, nhot = 0;
 for (union u *p = cell(x->base); ptr(p) < x->hp; n++) { int fz; p = cell(ptr(p) + hc_stride(x->g, fzm, x->base, p, &fz)); }
 uintptr_t *ob = love_realloc(NULL, (3 * n + 1 + ImgKeys + 1) * sizeof(uintptr_t));
 unsigned char *wt = ob ? love_realloc(NULL, 2 * n) : NULL;
 if (!wt) { if (ob) love_realloc(ob, 0); return 0; }
 unsigned char *cl = wt + n;                         // each object's weight, then its class from 1
 uintptr_t *nob = ob + n + 1, *ord = nob + n, *cnt = ord + n, i = 0, at = 0;
 for (union u *p = cell(x->base); ptr(p) < x->hp; i++) {
  int fz; ob[i] = (uintptr_t) (ptr(p) - x->base); p = cell(ptr(p) + hc_stride(x->g, fzm, x->base, p, &fz)); }
 ob[n] = nw;
 uint64_t *hot = img_resolve(x, fzm, ob, n, prof, nprof, &nhot);
 if (!hot) { love_realloc(wt, 0), love_realloc(ob, 0); return 0; }
 memset(wt, 0, 2 * n);
 unsigned char c = 1;
 for (uintptr_t r = 0; r < nhot; r++) {
  uintptr_t a = (uintptr_t) hot[2 * r], b = (uintptr_t) hot[2 * r + 1], lo = 0, hi = n;
  if (a >= b) { if (c < ImgClasses) c++; continue; }
  while (lo < hi) { uintptr_t m = (lo + hi) / 2; if (ob[m] < a) lo = m + 1; else hi = m; }
  for (uintptr_t k = lo; k < n && ob[k] < b; k++) {
   if (!cl[k]) cl[k] = c;
   if (cl[k] == c && wt[k] < 255) wt[k]++; } }
 memset(cnt, 0, (ImgKeys + 1) * sizeof *cnt);         // a counting sort, by class, the heaviest first
 for (uintptr_t k = 0; k < n; k++) cnt[img_key(wt, cl, k) + 1]++;
 for (int k = 1; k <= ImgKeys; k++) cnt[k] += cnt[k - 1];
 for (uintptr_t k = 0; k < n; k++) ord[cnt[img_key(wt, cl, k)]++] = k;
 for (uintptr_t j = 0; j < n; j++) { uintptr_t k = ord[j]; nob[k] = at, at += ob[k + 1] - ob[k]; }
 love_realloc(wt, 0), love_realloc(hot, 0);
 x->ob = ob, x->nob = nob, x->ord = ord, x->nobj = n;
 return 1; }

static intptr_t img_encode(struct img_ctx *x, intptr_t v) {
 uintptr_t const hb = ImageIdxBase;
 // the ap table before parity: thumb fn addresses are odd. ~300 fixnums in 2^31 collide
 intptr_t idx = image_ap_index(v);
 if (idx >= 0) return (intptr_t)(hb + 2 * (uintptr_t) idx);
 if (oddp(v)) {
  intptr_t fj = image_fn_index(v);                                               // a bare nif fn, on thumb
  if (fj >= 0) return (intptr_t)(hb + 2 * (x->nlvm + ImageNImm)
                                    + 2 * x->nlvm * ImageCellW
                                    + 2 * (uintptr_t) fj);
  return v; }
 if (v >= (intptr_t) x->base && v < (intptr_t) x->hp) return (intptr_t) img_remap(x, (uintptr_t) (v - (intptr_t) x->base));
 if (x->g && code_in(x->g, (uintptr_t) v)) {
  intptr_t off = img_code_off(x, (uintptr_t) v);
  if (off < 0 || (uintptr_t) off >= ImageCodeMax) return img_refuse(x, v);
  return (intptr_t)(x->cb + 2 * (uintptr_t) off); }
 intptr_t ii = image_imm_index((word) v);
 if (ii >= 0) return (intptr_t)(hb + 2 * x->nlvm + 2 * (uintptr_t) ii);
 // the bare-fn lane again, for even-pointer arches
 intptr_t fj = image_fn_index(v);
 if (fj >= 0) return (intptr_t)(hb + 2 * (x->nlvm + ImageNImm)
                                   + 2 * x->nlvm * ImageCellW
                                   + 2 * (uintptr_t) fj);
 // an interior pointer into a love_def1 nif cell (a baked partial's curry link): the owner
 // is the greatest base <= v
 intptr_t bj = -1;
 uintptr_t boff = 0;
 for (uintptr_t j = 0; j < def1_n; j++) {
  uintptr_t x = (uintptr_t) love_def1[j].v.x, d = (uintptr_t) v - x;
  if ((uintptr_t) v > x && d < ImageCellW * sizeof(word) && !(d % sizeof(word))
      && (bj < 0 || x > (uintptr_t) love_def1[bj].v.x)) bj = (intptr_t) j, boff = d / sizeof(word); }
 if (bj >= 0) return (intptr_t)(hb + 2 * (x->nlvm + ImageNImm)
                                   + 2 * (((uintptr_t)(countof(image_extra_aps) + (uintptr_t) bj)) * ImageCellW + boff));
 return img_refuse(x, v); }                     // a raw binary address
// the decode ladder: odd, heap offset, lvm index and immortal are nearly all decodes, so the
// cold tail stays out of line. b1 caches the lvm lane's top, nlvm and cb the rest, as the
// widths are link-time and unfolded. one argument, not four, for the inline sites. lazy: a
// native wakes as lvm_lazy, seated at first call. bad: a cold lane named nothing this binary has
struct img_dec { word *base; char *code; uintptr_t b1, cn, nlvm, cb; int lazy, bad; };
static love_noinline intptr_t img_decode_cold(intptr_t v, struct img_dec *d) {
 uintptr_t const hb = ImageIdxBase;
 uintptr_t uv = (uintptr_t) v, r;
 uintptr_t const nl = d->nlvm;
 if (uv < hb + 2 * (nl + ImageNImm) + 2 * nl * ImageCellW) {                     // nif-cell interior
  uintptr_t k = (uv - hb - 2 * (nl + ImageNImm)) / 2;
  if (!(r = (uintptr_t) image_ap_resolve((intptr_t)(k / ImageCellW)))) d->bad = 1;
  return (intptr_t) (r + (k % ImageCellW) * sizeof(word)); }
 if (uv < d->cb) {                                                               // bare-fn lane: the cell's code slot
  if (!(r = (uintptr_t) image_fn_resolve((intptr_t)((uv - hb - 2 * (nl + ImageNImm)
                                                     - 2 * nl * ImageCellW) / 2)))) d->bad = 1;
  return (intptr_t) r; }
 if ((uv - d->cb) / 2 >= d->cn) return d->bad = 1, 0;                            // native code
 return (intptr_t)(d->code + (uv - d->cb) / 2); }

static love_inline intptr_t img_decode(intptr_t v, struct img_dec *d) {
 if (oddp(v)) return v;
 uintptr_t uv = (uintptr_t) v;
 if (uv < ImageIdxBase) return (intptr_t)((char*) d->base + uv);
 if (uv < d->b1) return image_ap_resolve((intptr_t)((uv - ImageIdxBase) / 2));
 if (uv < d->b1 + 2 * ImageNImm) return (intptr_t) image_immortals[(uv - d->b1) / 2];
 return img_decode_cold(v, d); }
// the token stream: a word is one byte if among the commonest by count, two if in a wide
// seat, else an escape naming its width. the dictionary is always full (a short image repeats
// its head), sparing the wake a bound test. the heap is laid in first-reference order, so a
// first reference rides as its step from the last one, most often one chain on. a heap offset
// may ride as its distance from its own word, an 8-aligned word shifted, where narrower. a run
// of words lays its step base, its token bytes, one a word, then their literal bytes
#define ImageNDict 226u   /* 0..225 a one-byte dictionary word */
#define ImageNNext ImageNDict                         /* 226 a first reference one chain past the last */
#define ImageNWideAt (ImageNNext + 1u)
#define ImageNWide 4u     /* 227..230 escape to the wide seats: this byte and an index */
#define ImageNDict2 (ImageNWide * 256u)              /* the seats those escapes reach */
#define ImageNAll (ImageNDict + ImageNDict2)          /* the whole dictionary, as it ships */
#define ImageNStep (ImageNWideAt + ImageNWide)        /* 231..235 a first reference's 1..5-byte zigzag step, in words */
#define ImageNRel (ImageNStep + 5u)                   /* 236..240 a 1..5-byte zigzag distance, in words */
#define ImageNShift (ImageNRel + 5u)                  /* 241..247 an 8-aligned 1..7-byte literal */
#define ImageNPlain (ImageNShift + 7u)                /* 248..255 a plain 1..8-byte one */
#define ImageDHash 4096u  /* the encoder's value -> token map (open-addressed, 0xffff = free) */
// allocated, never on the frame: arm32's 12-bit load displacement (src/inle/mps2)
struct img_dic { word dict[ImageNAll], key[ImageDHash]; uint16_t tk[ImageDHash];
                 uintptr_t cnt[ImageNAll]; unsigned char *first; };   // a bit a word: a first reference

static uintptr_t img_hash(word v) {
 uintptr_t h = (uintptr_t) v;
 return h ^= h >> 17, h *= 0x9e3779b1u, h ^= h >> 13; }

// one heapsort for the dictionary words and the intern pairs: no recursion, no scratch
struct img_ord {
 int (*lt)(struct img_ord const*, uintptr_t, uintptr_t);
 word *a;
 uintptr_t stride; };

static void img_ord_swap(struct img_ord const *o, uintptr_t i, uintptr_t j) {
 for (uintptr_t k = 0; k < o->stride; k++) {
  word t = o->a[o->stride * i + k];
  o->a[o->stride * i + k] = o->a[o->stride * j + k], o->a[o->stride * j + k] = t; } }

static void img_ord_sift(struct img_ord const *o, uintptr_t i, uintptr_t n) {
 for (uintptr_t c; (c = 2 * i + 1) < n; i = c) {
  if (c + 1 < n && o->lt(o, c, c + 1)) c++;
  if (!o->lt(o, i, c)) break;
  img_ord_swap(o, i, c); } }

static void img_sort(struct img_ord const *o, uintptr_t n) {
 for (uintptr_t i = n / 2; i-- > 0; ) img_ord_sift(o, i, n);
 for (uintptr_t k = n; k > 1; ) { img_ord_swap(o, 0, --k); img_ord_sift(o, 0, k); } }
static int img_lt_word(struct img_ord const *o, uintptr_t i, uintptr_t j) {
 return o->a[i] < o->a[j]; }
static void op_put(intptr_t a, uintptr_t kind, uintptr_t i) {
 uintptr_t m = ((uintptr_t) 1 << op_bits) - 1, r = op_home(a);
 if (!a) return;                                 // an empty row reads as 0
 while (op_rows[2 * r]) r = (r + 1) & m;
 op_rows[2 * r] = (word) a, op_rows[2 * r + 1] = (word) (kind << OpKindShift | i); }
// the op index, laid once by love_once: 0 when there is no room
int ops_fill(void) {
 uintptr_t e = countof(image_extra_aps), d = def1_n, nh = image_nhost(), n = e + 2 * d + 2 * nh;
 for (op_bits = 4; ((uintptr_t) 1 << op_bits) < 2 * n; op_bits++);      // at most half full
 if (!(op_rows = love_realloc(NULL, ((uintptr_t) 2 << op_bits) * sizeof(word)))) return 0;
 memset(op_rows, 0, ((uintptr_t) 2 << op_bits) * sizeof(word));
 for (uintptr_t i = 0; i < e; i++) op_put((intptr_t) image_extra_aps[i], OpExtra, i);
 for (uintptr_t j = 0; j < d; j++) op_put(love_def1[j].v.x, OpDef, j);
 for (uintptr_t j = 0; j < d; j++)
  if (nif_cell(love_def1[j].v.k))              // an instruction row carries .ap, no cell to read
   op_put(image_fn_slot((word const*) love_def1[j].v.k), OpFn, j);
 for (uintptr_t k = 0; k < nh; k++) op_put(image_fn_slot((word const*) image_host_x(k)), OpFn, d + k);
 for (uintptr_t k = 0; k < nh; k++) op_put(image_host_x(k), OpHost, k);
 op_fp = image_fp();
 return 1; }
// the blob's commonest words, most frequent first. exact, with a total tie-break: two bakes
// of one tree must choose the same words (test_bakerep)
static uintptr_t img_dict(word *sorted, uintptr_t nw, word *dict, uintptr_t *cnt) {
 uintptr_t nd = 0;
 struct img_ord o = { img_lt_word, sorted, 1 };
 img_sort(&o, nw);
 for (uintptr_t i = 0; i < nw; ) {
  uintptr_t j = i;
  while (j < nw && sorted[j] == sorted[i]) j++;
  uintptr_t n = j - i;
  if (nd < ImageNAll || n > cnt[nd - 1]) {                                // beats the weakest seat
   uintptr_t k = nd < ImageNAll ? nd++ : ImageNAll - 1;
   for (; k && cnt[k - 1] < n; k--) dict[k] = dict[k - 1], cnt[k] = cnt[k - 1];
   dict[k] = sorted[i], cnt[k] = n; }
  i = j; }
 return nd; }

static int img_tok(word const *key, uint16_t const *tk, word v) {
 for (uintptr_t h = img_hash(v) & (ImageDHash - 1); tk[h] != 0xffff; h = (h + 1) & (ImageDHash - 1))
  if (key[h] == v) return tk[h];
 return -1; }

static unsigned img_width(uintptr_t v) {
 unsigned w = 0;
 do w++, v >>= 8; while (v);                               // unsigned: a negative word shifts forever
 return w; }
static love_inline uintptr_t img_zig(intptr_t v) { return v < 0 ? ((uintptr_t) -(v + 1) << 1) | 1 : (uintptr_t) v << 1; }
static love_inline intptr_t img_unzig(uintptr_t z) { return z & 1 ? (intptr_t) ~(z >> 1) : (intptr_t) (z >> 1); }
// the words that first name a word-aligned heap offset, in blob order; 0 short of memory
static unsigned char *img_firsts(word const *blob, uintptr_t nw) {
 uintptr_t nb = (nw + 7) / 8;
 unsigned char *f = love_realloc(NULL, 2 * nb), *seen = f + nb;
 if (!f) return NULL;
 memset(f, 0, 2 * nb);
 for (uintptr_t i = 0; i < nw; i++) {
  uintptr_t x = (uintptr_t) blob[i], k = x / sizeof(word);
  if (x % sizeof(word) || k >= nw || seen[k / 8] >> (k % 8) & 1) continue;
  seen[k / 8] |= (unsigned char) (1u << (k % 8)), f[i / 8] |= (unsigned char) (1u << (i % 8)); }
 return f; }
// the token stream of blob[0..nw), word i0 onward of the image, from the step base *last;
// out == NULL sizes it
static uintptr_t img_stream(unsigned char *out, word const *blob, uintptr_t nw, uintptr_t i0,
                            struct img_dic const *d, uintptr_t *last) {
 uintptr_t n = 8 + nw;                                     // the base, the tokens, the literals
 if (out) for (unsigned k = 0; k < 8; k++) out[k] = (unsigned char) ((uint64_t) *last >> (8 * k));
 for (uintptr_t i = 0; i < nw; i++) {
  uintptr_t ai = i0 + i;
  if (d->first[ai / 8] >> (ai % 8) & 1) {
   intptr_t st = (intptr_t) ((uintptr_t) blob[i] - *last) / (intptr_t) sizeof(word);
   *last = (uintptr_t) blob[i];
   if (st == (intptr_t) Width(struct chain)) { if (out) out[8 + i] = ImageNNext; continue; }
   uintptr_t z = img_zig(st); unsigned wd = img_width(z);
   if (out) { out[8 + i] = (unsigned char) (ImageNStep + wd - 1);
    for (unsigned k = 0; k < wd; k++) out[n + k] = (unsigned char) (z >> (8 * k)); }
   n += wd; continue; }
  int t = img_tok(d->key, d->tk, blob[i]);
  if (t >= 0) {
    if ((uintptr_t) t < ImageNDict) { if (out) out[8 + i] = (unsigned char) t; }
    else { unsigned j = (unsigned) t - ImageNDict;
      if (out) out[8 + i] = (unsigned char)(ImageNWideAt + (j >> 8)), out[n] = (unsigned char)(j & 255);
      n++; }
    continue; }
  uintptr_t uv = (uintptr_t) blob[i];
  unsigned wd = img_width(uv), base = ImageNPlain;
  if (!(uv & 7) && img_width(uv >> 3) < wd) uv >>= 3, wd = img_width(uv), base = ImageNShift;
  uintptr_t dv = (uintptr_t) blob[i] - (i0 + i) * sizeof(word);
  if (evenp(blob[i]) && (uintptr_t) blob[i] < ImageIdxBase && !(dv % sizeof(word))) {
   uintptr_t z = img_zig((intptr_t) dv / (intptr_t) sizeof(word));
   if (img_width(z) <= wd && img_width(z) <= 5) uv = z, wd = img_width(z), base = ImageNRel; }
  if (out) { out[8 + i] = (unsigned char)(base + wd - 1);
   for (unsigned k = 0; k < wd; k++) out[n + k] = (unsigned char)(uv >> (8 * k)); }
  n += wd; }
 return n; }
// ..and back, word i0 onward: where the literals stopped, NULL if short
static unsigned char const *img_expand(word *out, uintptr_t nw, uintptr_t i0, unsigned char const *p,
                                       unsigned char const *end, word const *dict) {
 if ((uintptr_t)(end - p) < 8 || (uintptr_t)(end - p) - 8 < nw) return NULL;
 uint64_t b = 0;
 for (unsigned k = 0; k < 8; k++) b |= (uint64_t) p[k] << (8 * k);
 uintptr_t last = (uintptr_t) b;
 p += 8;
 unsigned char const *q = p + nw;
 for (uintptr_t i = 0; i < nw; i++) {
  unsigned t = p[i];
  if (t < ImageNDict) { out[i] = dict[t]; continue; }
  if (t == ImageNNext) { out[i] = (word) (last += Width(struct chain) * sizeof(word)); continue; }
  // a two- or three-byte distance is 3 escapes in 4
  if (t - (ImageNRel + 1) < 2) {
   unsigned wd = t - ImageNRel + 1;
   if ((uintptr_t)(end - q) < wd) return NULL;
   uintptr_t v = (uintptr_t) q[0] | (uintptr_t) q[1] << 8 | (wd > 2 ? (uintptr_t) q[2] << 16 : 0);
   q += wd, out[i] = (word)((i0 + i + (uintptr_t) img_unzig(v)) * sizeof(word));
   continue; }
  if (t < ImageNStep) {                                 // a wide seat
   if (q >= end) return NULL;
   out[i] = dict[ImageNDict + (((uintptr_t) t - ImageNWideAt) << 8) + *q++];
   continue; }
  unsigned k = t - ImageNStep;                          // 0..4 step, 5..9 distance, 10..16 8-aligned, 17..24 plain
  unsigned wd = (k < 10 ? k % 5 : k < 17 ? k - 10 : k - 17) + 1;
  if ((uintptr_t)(end - q) < wd) return NULL;
  uintptr_t v = 0;
  for (unsigned j = 0; j < wd; j++) v |= (uintptr_t) q[j] << (8 * j);
  q += wd;
  if (k < 5) v = last += (uintptr_t) img_unzig(v) * sizeof(word);
  else if (k < 10) v = (i0 + i + (uintptr_t) img_unzig(v)) * sizeof(word);
  out[i] = (word)(k < 10 || k >= 17 ? v : v << 3); }
 return q; }

// the intern map's slot order is its insertion history, which the gc budget moves: re-insert
// in spelling order, in place, so one key set is one layout
static int img_nom_before(word a, word b) {
 struct str *x = (struct str*) a, *y = (struct str*) b;
 uintptr_t n = x->len < y->len ? x->len : y->len;
 int c = memcmp(x->bytes, y->bytes, n);
 return c < 0 || (c == 0 && x->len < y->len); }

static int img_lt_pair(struct img_ord const *o, uintptr_t i, uintptr_t j) {
 return img_nom_before(o->a[2 * i], o->a[2 * j]); }

static struct g *img_canon_symbols(struct g *g) {
 word m = g->symbols;
 if (!m) return g;
 uintptr_t cap = map_cap(m), mask = cap - 1, n = 0;
 word *s = map_slots(m),
      *pairs = love_realloc(NULL, 2 * cap * sizeof(word));
 if (!pairs) return g->scare = 2 * cap, encode(g, status_scare);
 for (uintptr_t j = 0; j < cap; j++)
  if (s[2 * j] != map_gap) pairs[2 * n] = s[2 * j], pairs[2 * n + 1] = s[2 * j + 1], n++;
 { struct img_ord o = { img_lt_pair, pairs, 2 };
   img_sort(&o, n); }
 for (uintptr_t j = 0; j < cap; j++) s[2 * j] = map_gap, s[2 * j + 1] = zero;
 for (uintptr_t k = 0; k < n; k++) {
  uintptr_t i = hash(g, pairs[2 * k]) & mask;
  while (s[2 * i] != map_gap) i = (i + 1) & mask;
  s[2 * i] = pairs[2 * k], s[2 * i + 1] = pairs[2 * k + 1]; }
 love_realloc(pairs, 0);
 return g; }

// live serials keep session order, packed 1..k, in the live heap; only the nameless (mints,
// tablets, pids) carry one. 0 stays ()'s, and a pid charm copied into user data keeps its old number
static love_inline bool img_serial_at(union u *p, uint64_t *v) {
 if (!in_data(p->ap)) return false;
 return love_typ(p) == DMint ? (*v = mint_serial((word) p), true)
      : love_typ(p) == DTab && (*v = map_serial((word) p), true); }
// a serial's rank: its place among the sorted live ones, from 1
static uint64_t img_rank(uint64_t const *u, uintptr_t k, uint64_t v) {
 uintptr_t lo = 0, hi = k;
 while (lo < hi) { uintptr_t m = (lo + hi) / 2; if (u[m] < v) lo = m + 1; else hi = m; }
 return (uint64_t) lo + 1; }
static void img_sift64(uint64_t *a, uintptr_t i, uintptr_t n) {
 for (uintptr_t c; (c = 2 * i + 1) < n; i = c) {
  if (c + 1 < n && a[c] < a[c + 1]) c++;
  if (a[i] >= a[c]) break;
  uint64_t t = a[i]; a[i] = a[c], a[c] = t; } }
static void img_sort64(uint64_t *a, uintptr_t n) {
 for (uintptr_t i = n / 2; i-- > 0; ) img_sift64(a, i, n);
 for (uintptr_t k = n; k > 1; ) { uint64_t t = a[0]; a[0] = a[--k], a[k] = t; img_sift64(a, 0, k); } }
// a tablet's pairs again, in their old slot order, under the hashes their keys have now
static void img_rehash(struct g *g, word m, word *pairs) {
 uintptr_t cap = map_cap(m), mask = cap - 1, n = 0;
 word *s = map_slots(m);
 for (uintptr_t j = 0; j < cap; j++)
  if (s[2 * j] != map_gap) pairs[2 * n] = s[2 * j], pairs[2 * n + 1] = s[2 * j + 1], n++;
 for (uintptr_t j = 0; j < cap; j++) s[2 * j] = map_gap, s[2 * j + 1] = zero;
 for (uintptr_t k = 0; k < n; k++) {
  uintptr_t i = hash(g, pairs[2 * k]) & mask;
  while (s[2 * i] != map_gap) i = (i + 1) & mask;
  s[2 * i] = pairs[2 * k], s[2 * i + 1] = pairs[2 * k + 1]; } }
static struct g *img_canon_serials(struct g *g) {
 word *base = g->major_base, *hp = g->major_hp;
 unsigned char *fzm = hc_fzmap(g, base, hp);
 uintptr_t n = 0, cap = 0;
 uint64_t v;
 int fz;
 #define each_obj(p) for (union u *p = cell(base); ptr(p) < hp; p = cell(ptr(p) + hc_stride(g, fzm, base, p, &fz))) if (!fzm[ptr(p) - base])
 if (!fzm) return g->scare = (uintptr_t) (hp - base), encode(g, status_scare);
 each_obj(p) {
  if (img_serial_at(p, &v) && v) n++;
  if (tabp((word) p) && map_cap((word) p) > cap) cap = map_cap((word) p); }
 for (union u *t = g->tasks, *st = t; t; t = t->m == st ? NULL : t->m) n++;
 for (union u *t = g->parked, *st = t; t; t = t->m == st ? NULL : t->m) n++;
 for (union u *t = g->ended, *st = t; t; t = t->m == st ? NULL : t->m) n++;
 uint64_t *u = love_realloc(NULL, (n + 1) * sizeof(uint64_t));
 word *pairs = love_realloc(NULL, (2 * cap + 1) * sizeof(word));
 if (!u || !pairs) { love_realloc(u, 0), love_realloc(pairs, 0), love_realloc(fzm, 0); return g->scare = n + 2 * cap, encode(g, status_scare); }
 uintptr_t k = 0;
 each_obj(p) if (img_serial_at(p, &v) && v) u[k++] = v;
 for (union u *t = g->tasks, *st = t; t; t = t->m == st ? NULL : t->m) if (getcharm(t[2].x)) u[k++] = (uint64_t) getcharm(t[2].x);
 for (union u *t = g->parked, *st = t; t; t = t->m == st ? NULL : t->m) if (getcharm(t[2].x)) u[k++] = (uint64_t) getcharm(t[2].x);
 for (union u *t = g->ended, *st = t; t; t = t->m == st ? NULL : t->m) if (getcharm(t[2].x)) u[k++] = (uint64_t) getcharm(t[2].x);
 img_sort64(u, k);
 uintptr_t nu = 0;
 for (uintptr_t i = 0; i < k; i++) if (!nu || u[nu - 1] != u[i]) u[nu++] = u[i];
 each_obj(p) if (img_serial_at(p, &v) && v) {
  if (love_typ(p) == DMint) ini_missing(sym(p), img_rank(u, nu, v));
  else serial_set(tablet(p)->serial, img_rank(u, nu, v)); }
 for (union u *t = g->tasks, *st = t; t; t = t->m == st ? NULL : t->m)
  if (ptr(t) >= base && ptr(t) < hp && getcharm(t[2].x)) t[2].x = putcharm((uintptr_t) img_rank(u, nu, (uint64_t) getcharm(t[2].x)));
 for (union u *t = g->parked, *st = t; t; t = t->m == st ? NULL : t->m)
  if (ptr(t) >= base && ptr(t) < hp && getcharm(t[2].x)) t[2].x = putcharm((uintptr_t) img_rank(u, nu, (uint64_t) getcharm(t[2].x)));
 for (union u *t = g->ended, *st = t; t; t = t->m == st ? NULL : t->m)
  if (ptr(t) >= base && ptr(t) < hp && getcharm(t[2].x)) t[2].x = putcharm((uintptr_t) img_rank(u, nu, (uint64_t) getcharm(t[2].x)));
 g->next_serial = nu;
 each_obj(p) if (tabp((word) p)) img_rehash(g, (word) p, pairs);
 #undef each_obj
 love_realloc(u, 0), love_realloc(pairs, 0), love_realloc(fzm, 0);
 return g; }

// the bake-time hash-cons: equal chains and strings merge. chains are immutable by convention
// only (poke could write one); `==` is the one witness. bottom-up, so a candidate compares by
// pointer and no collision merges unequals; roots are not rewritten. a string merges only where
// nothing writes its bytes: cask payloads and port buffers pin
enum { HcHead = 1, HcChain = 2, HcStr = 4, HcPin = 8, HcDone = 16, HcProg = 32 };
struct hc { word *base, *hp; unsigned char *fl; word *cn, *tab, *stk; uintptr_t mask; };

static love_inline uintptr_t hc_off(struct hc *h, word x) {
 return (uintptr_t) ((word*) x - h->base); }

// the flags at x, or 0 where x does not name an object head in the walked heap
static love_inline unsigned char hc_flag(struct hc *h, word x) {
 return !(x & (word) (sizeof(word) - 1)) && (word*) x >= h->base && (word*) x < h->hp
      ? h->fl[hc_off(h, x)] : 0; }

static love_inline word hc_can(struct hc *h, word x) {
 return hc_flag(h, x) & HcDone ? h->cn[hc_off(h, x)] : x; }

static uintptr_t hc_hstr(struct str *s) {
 uintptr_t r = 1469598103934665603u ^ s->len * 1099511628211u;
 for (uintptr_t i = 0; i < s->len; i++) r = (r ^ (unsigned char) s->bytes[i]) * 1099511628211u;
 return r; }

static uintptr_t hc_hchain(struct chain *c) {
 return (uintptr_t) c->a * 0x9E3779B97F4A7C15u ^ (uintptr_t) c->b * 0xC2B2AE3D27D4EB4Fu; }

// the class representative for p: the first object of its shape the walk reached
static word hc_intern(struct hc *h, union u *p, uintptr_t hv) {
 for (uintptr_t i = hv & h->mask; ; i = (i + 1) & h->mask) {
  word q = h->tab[i];
  if (!q) return h->tab[i] = (word) p;
  union u *r = (union u*) q;
  if (love_typ(r) != love_typ(p)) continue;
  if (love_typ(p) == DString) {
   if (len(r) == len(p) && !memcmp(txt(r), txt(p), len(p))) return q; }
  else if (two(r)->a == two(p)->a && two(r)->b == two(p)->b) return q; } }

// by word offset, what a walk knows only by address: a live finalizer node 1 (headerless),
// a tablet's backing 2 (its word 0 any key). NULL without scratch, and hc_stride asks the
// list (quadratic, but right)
static unsigned char *hc_fzmap(struct g *g, word const *base, word const *hp) {
 uintptr_t nw = (uintptr_t) (hp - base);
 unsigned char *m = love_realloc(NULL, nw);
 if (!m) return NULL;
 memset(m, 0, nw);
 for (struct fz *z = g->fz; z; z = z->next)
  if ((word const*) z >= base && (word const*) z < hp) m[(word const*) z - base] = 1;
 for (union u *p = cell(base); ptr(p) < hp; ) {
  uintptr_t o = (uintptr_t) (ptr(p) - base);
  if (m[o] != 1 && tabp((word) p) && ptr(map_back((word) p)) >= base && ptr(map_back((word) p)) < hp)
   m[ptr(map_back((word) p)) - base] = 2;
  p = cell(ptr(p) + (m[o] == 1 ? Width(struct fz) : image_objsize(g, p))); }
 return m; }

// the object stride, forging a live finalizer node's width (three raw words, no header)
static uintptr_t hc_stride(struct g *g, unsigned char const *m, word const *base,
                           union u *p, int *fzp) {
 int z;
 if (m) z = m[(word const*) p - base] == 1;
 else { struct fz *f = g->fz; while (f && (union u*) f != p) f = f->next; z = !!f; }
 return (*fzp = z) ? Width(struct fz) : image_objsize(g, p); }

static void img_hashcons(struct g *g) {
 word *base = g->major_base, *hp = g->major_hp;
 uintptr_t nw = (uintptr_t) (hp - base), nobj = 0, cap = 16;
 unsigned char *fzm = hc_fzmap(g, base, hp);
 int fz;
 for (union u *p = cell(base); ptr(p) < hp; nobj++)
  p =  cell(ptr(p) + hc_stride(g, fzm, base, p, &fz));
 while (cap < 2 * nobj) cap <<= 1;
 struct hc H = { base, hp, 0, 0, 0, 0, cap - 1 }, *h = &H;
 h->fl = love_realloc(NULL, nw);
 h->cn = love_realloc(NULL, nw * sizeof(word));
 h->tab = love_realloc(NULL, cap * sizeof(word));
 h->stk = love_realloc(NULL, (nobj + 1) * sizeof(word));
 if (h->fl && h->cn && h->tab) {                       // no scratch, no dedup: never half of one
  memset(h->fl, 0, nw);
  memset(h->tab, 0, cap * sizeof(word));
  // 1. the heads, by kind; a finalizer node never merges
  for (union u *p = cell(base); ptr(p) < hp;) {
   uintptr_t sz = hc_stride(g, fzm, base, p, &fz), off = (uintptr_t) (ptr(p) - base);
   h->fl[off] = HcHead | (fz || !in_data(p->ap) ? 0
                        : love_typ(p) == DChain ? HcChain : love_typ(p) == DString ? HcStr : 0);
   h->cn[off] = (word) p;
   p = cell(ptr(p) + sz); }
  // 2. pin every string a byte-writable holder names: of image_extra_aps, only cask and
  // port_io write bytes in place. a new byte-writable holder belongs here too
  for (union u *p = cell(base); ptr(p) < hp;) {
   uintptr_t sz = hc_stride(g, fzm, base, p, &fz);
   if (!fz && (p->ap == lvm_cask || p->ap == lvm_port_io))
    for (uintptr_t i = 0; i + 1 < sz; i++) {
     word v = ptr(p)[i];
     if (hc_flag(h, v) & HcStr) h->fl[hc_off(h, v)] |= HcPin; }
   p = cell(ptr(p) + sz); }
  for (word *s = g->sp; s < topof(g); s++)
   if (hc_flag(h, *s) & HcStr) h->fl[hc_off(h, *s)] |= HcPin;
  for (word i = 0; i < g->end - &g->v0; i++) {
   word v = (&g->v0)[i];
   if (hc_flag(h, v) & HcStr) h->fl[hc_off(h, v)] |= HcPin; }
  for (struct love_r *r = g->root; r; r = r->n)
   if (hc_flag(h, *r->x) & HcStr) h->fl[hc_off(h, *r->x)] |= HcPin;
  // 3. strings have no children, so one pass settles them
  for (union u *p = cell(base); ptr(p) < hp;) {
   uintptr_t sz = hc_stride(g, fzm, base, p, &fz), off = (uintptr_t) (ptr(p) - base);
   if ((h->fl[off] & (HcStr | HcPin)) == HcStr)
    h->cn[off] = hc_intern(h, p, hc_hstr(str(p))), h->fl[off] |= HcDone;
   p = cell(ptr(p) + sz); }
  // 4. chains, children first, on an explicit stack (a long list is a deep chain). a child
  // still in progress is a cycle, and its ring stays unmerged
  if (h->stk) for (union u *p0 = cell(base); ptr(p0) < hp; ) {
   uintptr_t sz = hc_stride(g, fzm, base, p0, &fz), off0 = (uintptr_t) (ptr(p0) - base);
   union u *p1 = cell(ptr(p0) + sz);
   if (h->fl[off0] & HcChain && !(h->fl[off0] & (HcDone | HcProg))) {
    uintptr_t sp = 0;
    h->fl[off0] |= HcProg, h->stk[sp++] = (word) p0;
    while (sp) {
     word y = h->stk[sp - 1];
     struct chain *c = two(y);
     unsigned char fa = hc_flag(h, c->a), fb = hc_flag(h, c->b);
     if (fa & HcChain && !(fa & (HcDone | HcProg)))
      { h->fl[hc_off(h, c->a)] |= HcProg, h->stk[sp++] = c->a; continue; }
     if (fb & HcChain && !(fb & (HcDone | HcProg)))
      { h->fl[hc_off(h, c->b)] |= HcProg, h->stk[sp++] = c->b; continue; }
     sp--;
     uintptr_t oy = hc_off(h, y);
     if ((fa & HcChain && !(fa & HcDone)) || (fb & HcChain && !(fb & HcDone)))
      { h->fl[oy] |= HcDone; continue; }                       // on a cycle: its own class
     c->a = hc_can(h, c->a), c->b = hc_can(h, c->b);
     h->cn[oy] = hc_intern(h, cell(y), hc_hchain(c)), h->fl[oy] |= HcDone; } }
   p0 = p1; }
  // 5. the references chain fields did not carry: thread words, tray elements, a nom's
  // spelling. roots are left alone
  for (union u *p = cell(base); ptr(p) < hp;) {
   uintptr_t sz = hc_stride(g, fzm, base, p, &fz);
   if (!fz) {
    if (!in_data(p->ap))
     for (uintptr_t i = 0; i + 1 < sz; i++) ptr(p)[i] = hc_can(h, ptr(p)[i]);
    else switch (love_typ(p)) {
     case DNom: nom(p)->name = (uintptr_t) hc_can(h, word(nom(p)->name)); break;
     case DTray: if (tray(p)->type == love_O) {
      word *e = ptr(tray_data(tray(p)));
      for (uintptr_t i = 0, ne = tray_nelem(tray(p)); i < ne; i++) e[i] = hc_can(h, e[i]); }
      break;
     default: break; } }
   p = cell(ptr(p) + sz); }
  // 6. cell-identical threads, terminators skipped: a duplicate maps word-for-word onto the
  // first, so an interior pointer lands at the same offset. the scratch is re-seeded: a kept
  // head's cn is its width. mutable carriers, partials and parked continuations stay apart
  memset(h->fl, 0, nw);
  memset(h->tab, 0, cap * sizeof(word));
  for (union u *p = cell(base); ptr(p) < hp; ) {
   uintptr_t sz = hc_stride(g, fzm, base, p, &fz), off = (uintptr_t) (ptr(p) - base);
   if (!fz && sz > 1 && !in_data(p->ap) && fzm && fzm[off] != 2
       && p->ap != lvm_cask && p->ap != lvm_vat
       && p->ap != lvm_coin && p->ap != lvm_port_io && p->ap != lvm_cur) {
    int parked = 0;
    uintptr_t hv = 1469598103934665603u;
    for (uintptr_t i = 0; i + 1 < sz; i++) {
     word w = ptr(p)[i];
     if (w == word(lvm_yield_sw) || w == word(lvm_yield_nif)
      || w == word(lvm_task_exit) || w == word(_lvm_yieldk)) parked = 1;
     hv = (hv ^ w) * 1099511628211u; }
    if (!parked) {
     h->cn[off] = (word) sz;
     for (uintptr_t i = hv & h->mask; ; i = (i + 1) & h->mask) {
      word q = h->tab[i];
      if (!q) { h->tab[i] = (word) p; break; }
      if ((uintptr_t) h->cn[hc_off(h, q)] == sz && !memcmp((void*) q, p, (sz - 1) * sizeof(word))) {
       for (uintptr_t k = 0; k < sz; k++)
        h->fl[off + k] = HcDone, h->cn[off + k] = q + (word) (k * sizeof(word));
       break; } } } }
   p = cell(ptr(p) + sz); }
  // ..and re-point step 5's references plus the chain fields; a terminator stays
  for (union u *p = cell(base); ptr(p) < hp; ) {
   uintptr_t sz = hc_stride(g, fzm, base, p, &fz);
   if (!fz) {
    if (!in_data(p->ap))
     for (uintptr_t i = 0; i + 1 < sz; i++) ptr(p)[i] = hc_can(h, ptr(p)[i]);
    else switch (love_typ(p)) {
     case DChain: two(p)->a = hc_can(h, two(p)->a), two(p)->b = hc_can(h, two(p)->b); break;
     case DTray: if (tray(p)->type == love_O) {
      word *e = ptr(tray_data(tray(p)));
      for (uintptr_t i = 0, ne = tray_nelem(tray(p)); i < ne; i++) e[i] = hc_can(h, e[i]); }
      break;
     default: break; } }
   p = cell(ptr(p) + sz); } }
 love_realloc(h->fl, 0), love_realloc(h->cn, 0), love_realloc(h->tab, 0), love_realloc(h->stk, 0);
 love_realloc(fzm, 0); }

// compact g and encode its live half into an alloc'd blob of words, filling *Ho; NULL on
// failure. img_wire tokenizes it. a mid-eval dump's continuation rides as unreachable ballast
#define Why(n) ((void) (bad ? bad->why = (n) : 0))   // the step a refusal stopped at
static word *img_build(struct g *g, struct image_hdr *Ho, struct image_bad *bad, struct image_opt const *opt,
                       uintptr_t *outnw, char **cseg, uintptr_t *ncode, uintptr_t **cbo, uintptr_t *ncbo) {
 core_of(g)->io = NULL;                               // a non-deterministic fd
 Why(2);
 if (!ok(gen_major(g, 0, NULL))) return NULL;
 img_hashcons(g);
 if (!ok(gen_major(g, 0, NULL))) return NULL;                  // ..and compact the duplicates away
 if (!ok(g = img_canon_serials(g))) return NULL;
 if (!ok(g = img_canon_symbols(g))) return NULL;
 Why(8);
 word *base = g->major_base, *hp = g->major_hp;
 uintptr_t nw = (uintptr_t)(hp - base), bytes = nw * sizeof(word);
 if (bytes >= ImageIdxBase) return NULL;          // else an offset decodes as an index
 Why(3);
 *cseg = NULL, *ncode = 0;
 word *blob = love_realloc(NULL, bytes);
 if (!blob) return NULL;
 memcpy(blob, base, bytes);
 // chunk starts: the first object on or past each multiple of kw words
 uintptr_t kw = opt && opt->chunk ? opt->chunk : StreamZWords,
           ncb = 0, nextk = 0, *cb = love_realloc(NULL, (nw / kw + 2) * sizeof(uintptr_t));
 if (!cb) { love_realloc(blob, 0); return NULL; }
 // every field spelled, not left to the compiler to zero
 uintptr_t const nlvm = image_nlvm(), nfn = image_nfn();
 struct img_ctx X = { g, base, hp, nlvm, image_code_base(nlvm, nfn), 0, 0, 0, {0}, 0, 0, 0, 0, 0, 0, 0,
                      NULL, NULL, NULL, 0 }, *x = &X;
 unsigned char *fzm = hc_fzmap(g, base, hp);
 if (opt && opt->nhot) img_perm(x, fzm, nw, opt->hot, opt->nhot);
 else if (opt && opt->chunk) img_anchors_out(g, fzm, base, hp);
 uintptr_t j = 0;                                  // the object's index, for a hot-first seat
 for (union u *p = cell(base); ptr(p) < hp; j++) {
  uintptr_t off = (uintptr_t)(ptr(p) - base), no = x->ob ? x->nob[j] : off;
  int fz;
  if (!x->ob && off >= nextk) cb[ncb++] = off, nextk = (off / kw + 1) * kw;
  // a headerless finalizer node becomes a dead chain of its width; a woken session has no
  // finalizables, as the fz head is outside the root window
  uintptr_t sz = hc_stride(g, fzm, base, p, &fz);
  if (x->ob) memcpy(blob + no, ptr(p), sz * sizeof(word));   // flat payloads ride
  off = no;                                        // the blob's index from here on
  if (fz) {
   blob[off] = img_encode(x, (intptr_t) lvm_chain);
   blob[off + 1] = blob[off + 2] = img_encode(x, (intptr_t) ZeroPoint);
   p = cell(ptr(p) + sz);
   continue; }
  x->cur_off = off, x->cur_ap = ((word*) p)[0];
  blob[off] = img_encode(x, ((word*) p)[0]);                                    // a native cell's ap is its code
  if (in_data(p->ap)) switch (love_typ(p)) {
   case DChain: blob[off + 1] = img_encode(x, A(p));
                blob[off + 2] = img_encode(x, B(p)); break;
   case DNom:   blob[off + 1] = img_encode(x, (intptr_t) nom(p)->name); break;   // dig rides raw
   case DTab:   blob[off + 1] = img_encode(x, (intptr_t) tablet(p)->back); break;   // serial, len and cap raw
   case DTray:   if (tray(p)->type == love_O) {
                 word *e = ptr(tray_data(tray(p)));
                 uintptr_t ne = tray_nelem(tray(p)), eo = (uintptr_t)(e - ptr(p));
                 for (uintptr_t i = 0; i < ne; i++) blob[off + eo + i] = img_encode(x, e[i]); }
                break;
   // the tail padding is uninitialized heap, ASLR-varying
   case DString: { uintptr_t n = str(p)->len, w = b2w(n + 1);
                   if (w) memset((char*)(blob + off + str_type_width) + n, 0,
                                 w * sizeof(word) - n);
                   break; }
   default: break; }
  else { for (uintptr_t i = 1; i < sz; i++)
          blob[off + i] = img_encode(x, ptr(p)[i] == (word) lvm_lazy ? ptr(p)[0] : ptr(p)[i]);   // a woken entry is its header
         if (p->ap == lvm_countfwd) {                // a counting cell wakes at 0: the bake's own calls are not the workload's
          uintptr_t c = (ptr(p)[1] == (word) lvm_cur ? 3 : 1) + 4;
          if (c < sz) blob[off + c] = img_encode(x, putcharm(0)); } }
  p = cell(ptr(p) + sz); }
 if (x->ob)                                        // chunk starts in the laid order
  for (uintptr_t q = 0; q < x->nobj; q++) { uintptr_t no = x->nob[x->ord[q]]; if (no >= nextk) cb[ncb++] = no, nextk = (no / kw + 1) * kw; }
 love_realloc(fzm, 0);
 if (x->ct) love_realloc(x->ct, 0);
 *cseg = x->cseg, *ncode = x->cn;
 Why(4);
 if (x->fail) { img_bad_out(x, bad); love_realloc(cb, 0); if (x->ob) love_realloc(x->ob, 0); love_realloc(blob, 0); return NULL; }
 // no address rides the header; `sum` is laid over the wire (img_wire). the counter drops
 // to the live count
 struct image_hdr H = { ImageMagic, sizeof(word), nw, ImageArch, op_fp, 0, image_carried_c(), 0, g->next_serial, x->cn, 0, {0}, {0} };
 // roots: symbols, tasks, then all of v0..end, as the gc walks it
 uintptr_t nv = LvImgRoots - 2, nr = LvImgRoots;
 Why(5);
 image_root_enc(x, g->symbols,      &H.root_tag[0], &H.root_val[0]);
 image_root_enc(x, (word) g->tasks, &H.root_tag[1], &H.root_val[1]);
 for (uintptr_t i = 0; i < nv; i++) image_root_enc(x, ((word*) &g->v0)[i], &H.root_tag[2 + i], &H.root_val[2 + i]);
 Why(6);
 if (x->fail) { img_bad_out(x, bad); love_realloc(cb, 0); if (x->ob) love_realloc(x->ob, 0); love_realloc(blob, 0); return NULL; }   // a root refused
 H.nroot = nr;
 if (x->ob) love_realloc(x->ob, 0);
 return Why(0), *Ho = H, *outnw = nw, *cbo = cb, *ncbo = ncb, blob; }

// the chunks' preset dictionary: greedily, the spans whose shapes (sh bytes, 1..8) the most
// chunks share, each shape spent once in, the best nearest the chunk. answers its length
#define CdBits 20
static uint32_t cd_hash(char const *p, unsigned sh) {
 uint64_t v; memcpy(&v, p, 8); return (uint32_t) (((v << (64 - 8 * sh)) * 0x9e3779b97f4a7c15ull) >> (64 - CdBits)); }
static uint64_t cd_score(char const *p, uintptr_t span, unsigned sh, uint32_t const *cnt, uint32_t *stamp, uint32_t st) {
 uint64_t a = 0;
 for (uintptr_t j = 0; j + 8 <= span; j++) { uint32_t h = cd_hash(p + j, sh); if (stamp[h] != st) stamp[h] = st, a += cnt[h]; }
 return a; }
static void cd_sift(uint64_t *hp, uintptr_t n, uintptr_t i) {
 for (;;) { uintptr_t l = 2 * i + 1, r = l + 1, m = i;
  if (l < n && hp[l] > hp[m]) m = l;
  if (r < n && hp[r] > hp[m]) m = r;
  if (m == i) return;
  uint64_t t = hp[i]; hp[i] = hp[m], hp[m] = t, i = m; } }
static uintptr_t img_dict_of(char const *c, uintptr_t n, unsigned char *dic, uintptr_t cap, uintptr_t chunk,
                             uintptr_t span, unsigned sh) {
 uintptr_t ns = n >= 4 * cap ? (n - span) / (span / 2) + 1 : 0, nh = 0, got = 0;
 if (ns >> 24) ns = (uintptr_t) 1 << 24;                        // a span's index rides under its score
 uint32_t *cnt = ns ? love_realloc(NULL, 2 * sizeof(uint32_t) << CdBits) : NULL, *stamp = cnt + (1u << CdBits), st = 0;
 uint64_t *hp = cnt ? love_realloc(NULL, ns * sizeof *hp) : NULL;
 if (!hp) { if (cnt) love_realloc(cnt, 0); return 0; }
 memset(cnt, 0, 2 * sizeof(uint32_t) << CdBits);
 for (uintptr_t a = 0; a + 8 <= n; a += chunk) {
  uintptr_t e = a + chunk < n - 7 ? a + chunk : n - 7;
  st++;
  for (uintptr_t i = a; i < e; i++) { uint32_t h = cd_hash(c + i, sh); if (stamp[h] != st) stamp[h] = st, cnt[h]++; } }
 for (uintptr_t k = 0; k < ns; k++) hp[nh++] = cd_score(c + k * (span / 2), span, sh, cnt, stamp, ++st) << 24 | k;
 for (uintptr_t i = nh / 2; i--; ) cd_sift(hp, nh, i);
 while (nh && got + span <= cap) {
  uintptr_t k = hp[0] & ((1u << 24) - 1);
  uint64_t sc = cd_score(c + k * (span / 2), span, sh, cnt, stamp, ++st), kid = nh > 1 ? hp[1] : 0;
  if (nh > 2 && hp[2] > kid) kid = hp[2];
  hp[0] = sc << 24 | k;                                        // rescored: still best, or back in the heap
  if (hp[0] < kid) { cd_sift(hp, nh, 0); continue; }
  hp[0] = hp[--nh], cd_sift(hp, nh, 0);
  if (!sc) break;
  char const *p = c + k * (span / 2);
  got += span, memcpy(dic + cap - got, p, span);
  for (uintptr_t j = 0; j + 8 <= span; j++) cnt[cd_hash(p + j, sh)] = 0; }
 love_realloc(hp, 0), love_realloc(cnt, 0);
 return memmove(dic, dic + cap - got, got), got; }

// the stream segment, alloc'd, length in *outn: chunks deflated apart, or raw (nch 0) if not smaller
static unsigned char *img_zstream(struct g *g, word const *blob, uintptr_t nw, struct img_dic const *d,
                                  uintptr_t const *cb, uintptr_t ncb, uintptr_t *outn) {
 uintptr_t last = 0, rn = img_stream(NULL, blob, nw, 0, d, &last) + 8 * ncb, ra = 0, ncap = ncb, nch = 0, zn = 0;
 unsigned char *raw = love_realloc(NULL, rn + 1), *z = ImageZStream ? love_realloc(NULL, rn + 1) : NULL, *seg = NULL;
 uint64_t *tab = z ? love_realloc(NULL, 4 * ncap * sizeof(uint64_t)) : NULL;
 uintptr_t nh = ncb > 2 * ImageHotChunks ? ImageHotChunks : 0, tn = 0;
 uintptr_t rend[ImageHotChunks + 1], zend[ImageHotChunks + 1];
 unsigned char code[1024], *dic = tab ? love_realloc(NULL, StreamDict + 2 * (StreamDict + StreamDictTabs) + 64) : NULL;
 uintptr_t dn = 0, dnz = 0, r0 = 0;
 if (!raw) goto out;
 if (tab) {                                              // each chunk laid apart: its tokens, then its literals
  intptr_t hg = -1;
  for (uintptr_t i = 0, a = 0; a < nw; i++) {
   uintptr_t b = i + 1 < ncb ? cb[i + 1] : nw,
             rb = ra + img_stream(raw + ra, blob + a, b - a, a, d, &last);
   if (i < nh) {                                         // the hot ones wait for all of them
    rend[i] = ra, rend[i + 1] = rb;
    tab[4 * nch] = a, tab[4 * nch + 1] = ra, nch++;
    if (i + 1 == nh) {
     hg = deflate_hot(g, raw, rend, nh, z, rn, zend, code, sizeof code);
     if (hg <= 0) { nch = 0; break; }
     tn = (uintptr_t) hg, zn = zend[nh];
     for (uintptr_t k = 0; k < nh; k++)
      tab[4 * k + 2] = zend[k], tab[4 * k + 3] = image_sum(z + zend[k], zend[k + 1] - zend[k], 0); }
    a = b, ra = rb;
    continue; }
   if (nch == ncap) { nch = 0; break; }
   if (i == nh) r0 = ra;
   tab[4 * nch] = a, tab[4 * nch + 1] = ra, nch++;
   a = b, ra = rb; }
  uintptr_t nm = nch > nh + 1 ? nch - 1 - nh : 0, pn = 0;   // the middle ones: zstd against the dictionary
  uintptr_t *cut = nm && dic ? love_realloc(NULL, (2 * nm + 1) * sizeof *cut) : NULL, *ze = cut ? cut + nm + 1 : NULL;
  unsigned char *zd = dic ? dic + StreamDict : NULL, *dz = zd ? zd + StreamDict + StreamDictTabs : NULL, *mz = NULL;
  if (cut) {
   for (uintptr_t k = 0; k <= nm; k++) cut[k] = (uintptr_t) tab[4 * (nh + k) + 1];
   if ((pn = img_dict_of((char const*) raw + r0, cut[nm] - r0, dic, StreamDict, StreamZWords * 2, StreamDictSpan, StreamDictShape))
       && (mz = love_realloc(NULL, cut[nm] - cut[0])))
    dn = zstde_dict(dic, pn, raw, cut, nm, StreamZLevel, zd, StreamDict + StreamDictTabs, mz, cut[nm] - cut[0], ze);
   intptr_t dg = dn ? deflate_raw(g, zd, dn, dz, StreamDict + StreamDictTabs + 64) : 0;
   if (dg > 0) dnz = (uintptr_t) dg; else dn = 0; }
  for (uintptr_t i = nh; i < nch; i++) {                 // the hot ones and the last stay out of it
   uintptr_t ri = (uintptr_t) tab[4 * i + 1], rb = i + 1 < nch ? (uintptr_t) tab[4 * i + 5] : ra;
   intptr_t got = 0;
   if (dn && i + 1 < nch) {
    uintptr_t k = i - nh, w0 = k ? ze[k - 1] : 0, w = ze[k] - w0;
    if (w <= rn - zn) memcpy(z + zn, mz + w0, w), got = (intptr_t) w; }
   else got = deflate_dict(g, raw + ri, rb - ri, dic, 0, z + zn, rn - zn);
   if (got <= 0) { nch = 0; break; }
   tab[4 * i + 2] = zn, tab[4 * i + 3] = image_sum(z + zn, (uintptr_t) got, 0);
   zn += (uintptr_t) got; }
  if (mz) love_realloc(mz, 0);
  if (cut) love_realloc(cut, 0); }
 if (nch && StreamRow * nch + tn + dnz + zn >= ra) nch = 0;
 if (!nch) tn = dn = dnz = 0;
 last = 0, rn = nch ? ra : img_stream(raw, blob, nw, 0, d, &last);
 uintptr_t body = nch ? StreamRow * nch + tn + dnz + zn : rn;
 if ((seg = love_realloc(NULL, StreamSegHead + body))) {
  ((uint64_t*) seg)[0] = rn, ((uint64_t*) seg)[1] = nch, ((uint64_t*) seg)[2] = tn, ((uint64_t*) seg)[3] = dn, ((uint64_t*) seg)[4] = dnz;
  if (nch) {
   unsigned char *q = seg + StreamSegHead + StreamRow * nch;
   memcpy(seg + StreamSegHead, tab, StreamRow * nch), memcpy(q, code, tn);
   if (dnz) memcpy(q + tn, dic + 2 * StreamDict + StreamDictTabs, dnz);
   memcpy(q + tn + dnz, z, zn); }
  else memcpy(seg + StreamSegHead, raw, rn);
  *outn = StreamSegHead + body; }
out:
 if (dic) love_realloc(dic, 0);
 if (tab) love_realloc(tab, 0);
 if (z) love_realloc(z, 0);
 if (raw) love_realloc(raw, 0);
 return seg; }

// the head's digest over the wire at b (hd ends the dictionary). a count past its segment
// reads as stored whole; the wake refuses that table anyway
static uint64_t img_head_sum(unsigned char const *b, uintptr_t hd, uintptr_t ns, uintptr_t nc) {
 struct image_hdr H;
 uint64_t q[5] = {0}, h;
 memcpy(&H, b, sizeof H), H.sum = 0;
 h = image_sum(b + sizeof H, hd - sizeof H, image_sum(&H, sizeof H, 0));
 unsigned char const *s = b + hd, *c = s + ns;
 uintptr_t sn = ns, cn = nc;
 if (ns >= StreamSegHead) memcpy(q, s, StreamSegHead);
 if (q[1] && q[1] <= (ns - StreamSegHead) / StreamRow && q[2] + q[4] >= q[2] && q[2] + q[4] <= ns - StreamSegHead - StreamRow * q[1])
  sn = StreamSegHead + StreamRow * (uintptr_t) q[1] + (uintptr_t) q[2] + (uintptr_t) q[4];
 q[1] = 0;
 if (nc >= CodeSegHead) memcpy(q, c, CodeSegHead);
 if (q[1] && q[1] <= (nc - CodeSegHead) / CodeRow && q[3] <= nc - CodeSegHead - CodeRow * q[1])
  cn = CodeSegHead + CodeRow * (uintptr_t) q[1] + (uintptr_t) q[3];
 return image_sum(c, cn, image_sum(s, sn, h)); }

// a head the digest refuses; a buffer too short to hold one is torn, refused elsewhere
static int img_damaged(void const *buf, uintptr_t len) {
 struct image_hdr H;
 memcpy(&H, buf, sizeof H);
 uintptr_t db = ImageNAll * sizeof(word), ns = H.nstream;
 if (len < sizeof H + db || ns > len - sizeof H - db || H.ncode > len - sizeof H - db - ns) return 0;
 return img_head_sum(buf, sizeof H + db, ns, H.ncode) != H.sum; }

static void *img_wire(struct g *g, struct image_hdr *H, word const *blob, uintptr_t nw, char const *cseg,
                      uintptr_t const *cb, uintptr_t ncb, uintptr_t *outlen) {
 uintptr_t bytes = nw * sizeof(word);
 struct img_dic *d = love_realloc(NULL, sizeof *d);
 if (!d) return NULL;
 word *sorted = love_realloc(NULL, bytes);
 if (!sorted) { love_realloc(d, 0); return NULL; }
 if (!(d->first = img_firsts(blob, nw))) { love_realloc(sorted, 0), love_realloc(d, 0); return NULL; }
 uintptr_t ns = 0, nk = 0;                       // the dictionary counts what no step carries
 for (uintptr_t i = 0; i < nw; i++) if (!(d->first[i / 8] >> (i % 8) & 1)) sorted[nk++] = blob[i];
 uintptr_t nd = img_dict(sorted, nk, d->dict, d->cnt);
 love_realloc(sorted, 0);
 memset(d->tk, 0xff, sizeof d->tk);
 for (uintptr_t i = 0; i < nd; i++) {
  uintptr_t h = img_hash(d->dict[i]) & (ImageDHash - 1);
  while (d->tk[h] != 0xffff) h = (h + 1) & (ImageDHash - 1);
  d->key[h] = d->dict[i], d->tk[h] = (uint16_t) i; }
 for (uintptr_t i = nd; i < ImageNAll; i++) d->dict[i] = nd ? d->dict[0] : 0;    // the spare seats
 uintptr_t db = ImageNAll * sizeof(word);
 unsigned char *sseg = img_zstream(g, blob, nw, d, cb, ncb, &ns);
 love_realloc(d->first, 0), d->first = NULL;
 if (!sseg) { love_realloc(d, 0); return NULL; }
 H->nstream = ns;
 // code ships as whole-blob chunks of about CodeZChunk coded apart against one dictionary, so
 // a wake decodes only what runs; one that would not shrink is raw, nch 0
 uintptr_t craw = H->ncode, cstore = 0, nch = 0, dn = 0, dnz = 0;
 uintptr_t cd = code_dict_for(craw);
 unsigned char *cz = NULL, *dic = craw ? love_realloc(NULL, cd + 2 * (cd + CodeDictTabs) + 64) : NULL, *zd = NULL, *dz = NULL;
 if (craw) {
  uintptr_t hd = 2 * sizeof(uintptr_t), zn = 0, ncap = craw / CodeZChunk + 2, pn = 0;
  uintptr_t *cut = dic ? love_realloc(NULL, (ncap + 1) * sizeof *cut) : NULL;
  if (cut) {
   cut[0] = 0;
   for (uintptr_t a = 0, b; a < craw && nch < ncap; a = b, nch++) {
    for (b = a; b < craw && b - a < CodeZChunk; )
     b += (hd + ((uintptr_t const*)(cseg + b))[0] + 1 + 15) & ~(uintptr_t) 15;
    if (b > craw) { nch = 0; break; }
    cut[nch + 1] = b; }
   if (cut[nch] != craw) nch = 0; }
  uintptr_t *ze = nch ? love_realloc(NULL, nch * sizeof *ze) : NULL;
  if (ze && (cz = love_realloc(NULL, craw)) && (pn = img_dict_of(cseg, craw, dic, cd, CodeZChunk, CodeDictSpan, CodeDictShape))) {
   zd = dic + cd, dz = zd + cd + CodeDictTabs;
   dn = zstde_dict(dic, pn, (unsigned char const*) cseg, cut, nch, CodeZLevel, zd, cd + CodeDictTabs, cz, craw, ze);
   intptr_t dg = dn ? deflate_raw(g, zd, dn, dz, cd + CodeDictTabs + 64) : 0;
   if (dg <= 0) dn = 0; else dnz = (uintptr_t) dg; }
  if (!dn) nch = 0;
  uint64_t *tab = nch ? love_realloc(NULL, 3 * nch * sizeof(uint64_t)) : NULL;
  if (tab)
   for (uintptr_t k = 0; k < nch; k++)
    tab[3 * k] = cut[k], tab[3 * k + 1] = zn, tab[3 * k + 2] = image_sum(cz + zn, ze[k] - zn, 0), zn = ze[k];
  else nch = 0;
  uintptr_t tn = CodeRow * nch;
  unsigned char *t = nch && tn + dnz + zn < craw ? love_realloc(NULL, tn + dnz + zn) : NULL;   // the table, the dictionary, the chunks
  if (t) memcpy(t, tab, tn), memcpy(t + tn, dz, dnz), memcpy(t + tn + dnz, cz, zn);
  else nch = 0, dn = dnz = 0;
  if (ze) love_realloc(ze, 0);
  if (cz) love_realloc(cz, 0);
  if (tab) love_realloc(tab, 0);
  if (cut) love_realloc(cut, 0);
  if (dic) love_realloc(dic, 0);
  cz = t;
  cstore = CodeSegHead + (nch ? CodeRow * nch + dnz + zn : craw);
  H->ncode = cstore; }
 uintptr_t total = sizeof *H + db + ns + cstore;
 char *buf = love_realloc(NULL, total);
 if (!buf) { if (cz) love_realloc(cz, 0); love_realloc(sseg, 0); love_realloc(d, 0); return NULL; }
 memcpy(buf, H, sizeof *H);
 memcpy(buf + sizeof *H, d->dict, db);
 memcpy(buf + sizeof *H + db, sseg, ns);
 love_realloc(sseg, 0);
 if (craw) {
  char *p = buf + sizeof *H + db + ns;
  ((uint64_t*) p)[0] = craw, ((uint64_t*) p)[1] = nch, ((uint64_t*) p)[2] = dn, ((uint64_t*) p)[3] = dnz;
  memcpy(p + CodeSegHead, cz ? (char const*) cz : cseg, cstore - CodeSegHead); }
 if (cz) love_realloc(cz, 0);
 love_realloc(d, 0);
 ((struct image_hdr*) buf)->sum = img_head_sum((unsigned char const*) buf, sizeof *H + db, ns, H->ncode);
 return *outlen = total, buf; }

void *image_save(struct g *g, uintptr_t *outlen, struct image_bad *bad) {
 return image_save2(g, outlen, bad, NULL); }

void *image_save2(struct g *g, uintptr_t *outlen, struct image_bad *bad, struct image_opt const *opt) {
 struct image_hdr H;
 uintptr_t nw = 0;
 char *cseg = NULL; uintptr_t ncode = 0;
 uintptr_t *cb = NULL, ncb = 0;
 word in = g->hook[hook_inport];         // stdin's port is this process's, no image's: a root
 g->hook[hook_inport] = zero;            // ..through img_build's collections, and not a hook
 word *blob;
 avec(g, in, blob = img_build(g, &H, bad, opt, &nw, &cseg, &ncode, &cb, &ncb));
 g->hook[hook_inport] = in;
 if (!blob) { if (cseg) love_realloc(cseg, 0); return NULL; }
 void *buf = img_wire(g, &H, blob, nw, cseg, cb, ncb, outlen);
 if (cseg) love_realloc(cseg, 0);
 love_realloc(cb, 0);
 return love_realloc(blob, 0), buf; }

// the decode walk over words lo..hi of the pool img_expand filled, in place, so a payload is
// already seated when its head names it; the last object must end at hi. 0 refuses. its own
// function: in img_wake's frame every value here spills
static int img_walk(word *base, uintptr_t lo, uintptr_t hi, char *code, uintptr_t cn, int lazy) {
 uintptr_t const nlvm = image_nlvm(), nfn = image_nfn();
 struct img_dec D = { base, code, ImageIdxBase + 2 * nlvm, cn, nlvm, image_code_base(nlvm, nfn), lazy, 0 }, *d = &D;
 // the chain lane: two words in three are a chain's, so its encoded head is tested first
 intptr_t ci = image_ap_index((intptr_t) lvm_chain);
 if (ci < 0) return 0;
 word const ctok = (word)(ImageIdxBase + 2 * (uintptr_t) ci), chain_ap = (word) lvm_chain;
 uintptr_t off = lo;
 for (; off < hi; ) {
  uintptr_t sz;
  word *o = base + off;
  union u *p = (union u*) o;
  if (o[0] == ctok) {
   if (hi - off < Width(struct chain)) return 0;                                  // a chain cut by the walk's end
   o[0] = chain_ap;
   o[1] = (word) img_decode((intptr_t) o[1], d);
   o[2] = (word) img_decode((intptr_t) o[2], d);
   off += Width(struct chain); continue; }
  word w0 = o[0];
  o[0] = (word) img_decode((intptr_t) w0, d);                                     // the ap first: kinding needs it real
  if (in_data(p->ap)) { sz = image_datasize(p, o);
   if (sz - 1 >= hi - off) return 0;                                              // no length, or more than is left
   switch (love_typ(p)) {
    case DNom:   o[1] = (word) img_decode((intptr_t) o[1], d); break;             // dig rides raw
    case DTab:   o[1] = (word) img_decode((intptr_t) o[1], d); break;             // the backing; the rest raw
    case DTray:  if (tray(p)->type == love_O) { word *e = (word*) tray_data(tray(p)); uintptr_t ne = tray_nelem(tray(p));
                  for (uintptr_t i = 0; i < ne; i++) e[i] = img_decode(e[i], d); }
                 break;
    default:     break; }
  } else {                                                                        // the encoded terminator: its head's byte offset | tag
   word term = (word)(off * sizeof(word) + thread_tag); uintptr_t k = 1;
   uintptr_t kmax = hi - off;                                                     // a mis-decoded word0 must refuse, not march off the pool
   if (d->lazy && evenp(w0) && (uintptr_t) w0 >= d->cb)                   // a native: its header's twin is its entry
    for (;; k++) {
     if (k >= kmax) return 0;
     if (o[k] == term) break;
     o[k] = o[k] == w0 ? (word) lvm_lazy : (word) img_decode((intptr_t) o[k], d); }
   else for (;; k++) {
    if (k >= kmax) return 0;                                                      // on metal the pool's edge is a mute dead bus
    if (o[k] == term) break;
    o[k] = (word) img_decode((intptr_t) o[k], d); }
   o[k] = (word) p + thread_tag;
   sz = k + 1; }
  off += sz; }
 return off == hi && !d->bad; }

// a chunked stream: per chunk [first word, raw offset, coded offset] and a sentinel row,
// the digests, which are live. a lazy wake decodes a chunk when a page of it is first touched;
// zt is the dictionary's tables, built with dic
struct img_lazy {
 word *base; char *code; word const *dict; unsigned char const *z, *dz;
 uint64_t *t, *sum; unsigned char *run, *st, *want, *dic;
 void *tabs, *zt;
 uintptr_t nw, nch, left, ps, pg0, pg1, cn, nd, ndz; int clazy; };

// the segment's table, checked to tile the image, into a fresh img_lazy. NULL refuses
static struct img_lazy *img_lazy_new(word *base, uintptr_t nw, unsigned char const *p, uintptr_t ns,
                                     word const *dict, char *code, uintptr_t cn, int clazy) {
 uint64_t rn, nch, tn, nd, ndz, t[8];
 if (ns < StreamSegHead) return NULL;
 memcpy(&rn, p, 8), memcpy(&nch, p + 8, 8), memcpy(&tn, p + 16, 8), memcpy(&nd, p + 24, 8), memcpy(&ndz, p + 32, 8);
 p += StreamSegHead, ns -= StreamSegHead;
 if (!nch || nch > ns / StreamRow || tn + ndz < tn || tn + ndz > ns - StreamRow * nch || nd > StreamDict + StreamDictTabs || !nd != !ndz) return NULL;
 uintptr_t zn = ns - StreamRow * (uintptr_t) nch - (uintptr_t) tn - (uintptr_t) ndz, most = 0;
 uintptr_t tb = 24 * ((uintptr_t) nch + 1);
 uintptr_t ts = tn ? (inflate_tabs_size() + 7) & ~(uintptr_t) 7 : 0, zs = nd ? (zstd_dict_size() + 7) & ~(uintptr_t) 7 : 0;
 uintptr_t fix = sizeof(struct img_lazy) + ts + zs + tb + 9 * (uintptr_t) nch + (uintptr_t) nd;
 for (uint64_t k = 0; k < nch; k++) {
  memcpy(t, p + StreamRow * k, StreamRow);
  if (k + 1 < nch) memcpy(t + 4, p + StreamRow * (k + 1), StreamRow);
  else t[4] = nw, t[5] = rn, t[6] = zn;
  if ((k == 0 && (t[0] || t[1] || t[2])) || t[0] >= t[4] || t[1] >= t[5] || t[2] >= t[6]
      || t[4] > nw || t[5] > rn || t[6] > zn
      || t[5] - t[1] > (uint64_t) (UINTPTR_MAX - fix)) return NULL;                // a run the block's size would wrap on
  if (t[5] - t[1] > most) most = (uintptr_t) (t[5] - t[1]); }
 struct img_lazy *L = love_realloc(NULL, fix + most);
 if (!L) return NULL;
 L->tabs = ts ? (void*) (L + 1) : NULL, L->zt = zs ? (char*) (L + 1) + ts : NULL;
 if (ts && !inflate_tabs_load(p + StreamRow * nch, (uintptr_t) tn, L->tabs)) { love_realloc(L, 0); return NULL; }
 L->base = base, L->code = code, L->cn = cn, L->dict = dict, L->dz = p + StreamRow * nch + tn, L->ndz = (uintptr_t) ndz, L->nd = (uintptr_t) nd, L->z = L->dz + ndz, L->clazy = clazy;
 L->t = (uint64_t*) ((char*) (L + 1) + ts + zs), L->sum = L->t + 3 * (nch + 1);
 L->st = (unsigned char*) (L->sum + nch), L->run = L->st + nch, L->dic = L->run + most;
 for (uint64_t k = 0; k < nch; k++)
  memcpy(L->t + 3 * k, p + StreamRow * k, 24), memcpy(L->sum + k, p + StreamRow * k + 24, 8);
 L->t[3 * nch] = nw, L->t[3 * nch + 1] = rn, L->t[3 * nch + 2] = zn;
 memset(L->st, 0, (uintptr_t) nch);
 L->nw = nw, L->nch = (uintptr_t) nch, L->left = (uintptr_t) nch, L->ps = 0, L->pg0 = L->pg1 = 0;
 L->want = NULL;
 return L; }

// chunk k into its words: digest checked, decoded, expanded, walked. 0 refuses
static int img_chunk(struct img_lazy *L, uintptr_t k) {
 uint64_t const *t = L->t + 3 * k;
 uintptr_t rl = (uintptr_t) (t[4] - t[1]), zl = (uintptr_t) (t[5] - t[2]);
 int shared = L->tabs && inflate_shared_is(L->z + t[2], zl);
 int bare = k + 1 == L->nch;                             // every wake reads the last chunk: no dictionary
 int zs = !shared && !bare && L->nd;                    // a middle one: zstd against the dictionary
 if (zs && L->ndz) {                                     // the first of them builds dic and its tables
  if (inflate_raw(L->dz, L->ndz, L->dic, L->nd) != (intptr_t) L->nd || !zstd_dict_load(L->zt, L->dic, L->nd)) return 0;
  L->ndz = 0; }
 if (image_sum(L->z + t[2], zl, 0) != L->sum[k]
     || (shared ? inflate_shared(L->z + t[2], zl, L->run, rl, L->tabs)
         : zs ? zstd_dict_into(L->zt, L->z + t[2], zl, L->run, rl)
              : inflate_dict(L->z + t[2], zl, L->run, rl, L->dic, 0)) != (intptr_t) rl
     || img_expand(L->base + t[0], (uintptr_t) (t[3] - t[0]), (uintptr_t) t[0], L->run, L->run + rl, L->dict) != L->run + rl
     || !img_walk(L->base, (uintptr_t) t[0], (uintptr_t) t[3], L->code, L->cn, L->clazy)) return 0;
 return L->st[k] = 1, L->left--, 1; }

#if ImageLazy
int mprotect(void*, size_t, int);
unsigned long getauxval(unsigned long);
static uintptr_t img_chunk_of(struct img_lazy const *L, uintptr_t w) {
 uintptr_t lo = 0, hi = L->nch;
 while (hi - lo > 1) { uintptr_t m = (lo + hi) / 2; if (L->t[3 * m] <= w) lo = m; else hi = m; }
 return lo; }

// a mutable static: a fault handler is handed no g
static struct img_lazy *img_lazy_on;

static int img_page_live(struct img_lazy const *L, uintptr_t a) {
 uintptr_t b = (uintptr_t) L->base, w0 = a > b ? (a - b) / sizeof(word) : 0,
           w1 = (a + L->ps - 1 - b) / sizeof(word);
 if (w1 >= L->nw) w1 = L->nw - 1;
 for (uintptr_t k = img_chunk_of(L, w0), e = img_chunk_of(L, w1); k <= e; k++) if (!L->st[k]) return 0;
 return 1; }

// chunk k made live; a page it shares with a chunk still asleep shuts again. 0 refuses
static int img_lazy_open(struct img_lazy *L, uintptr_t k) {
 uintptr_t s = (uintptr_t) (L->base + L->t[3 * k]), e = (uintptr_t) (L->base + L->t[3 * k + 3]),
           pa = s & ~(L->ps - 1), pb = (e + L->ps - 1) & ~(L->ps - 1);
 if (pa < L->pg0) pa = L->pg0;
 if (pb > L->pg1) pb = L->pg1;
 if (pa < pb && mprotect((void*) pa, pb - pa, 3)) return 0;       // rw
 if (!img_chunk(L, k)) return 0;
 if (L->want) L->want[k] = 1;
 if (pa < pb && pa < s && !img_page_live(L, pa)) mprotect((void*) pa, L->ps, 0);
 if (pa < pb && pb > e && pb - L->ps >= pa && !img_page_live(L, pb - L->ps)) mprotect((void*) (pb - L->ps), L->ps, 0);
 return 1; }

// a touch of a sleeping page wakes its chunks: 0 none (not the image's touch), -1 a refusal
static int img_lazy_seat(struct img_lazy *L, uintptr_t a) {
 uintptr_t pg = a & ~(L->ps - 1), b = (uintptr_t) L->base, n = 0,
           w0 = pg > b ? (pg - b) / sizeof(word) : 0, w1 = (pg + L->ps - 1 - b) / sizeof(word);
 if (w1 >= L->nw) w1 = L->nw - 1;
 for (uintptr_t k = img_chunk_of(L, w0), e = img_chunk_of(L, w1); k <= e; k++)
  if (!L->st[k]) { if (!img_lazy_open(L, k)) return -1; n++; }
 return n > 0; }

// a chunk refusing at first touch has no fallback, the session running on the image: exit
static void img_fault(int sig, siginfo_t *si, void *uc) {
 struct img_lazy *L = img_lazy_on;
 uintptr_t a = (uintptr_t) si->si_addr;
 (void) uc;
 int r = L && a >= L->pg0 && a < L->pg1 ? img_lazy_seat(L, a) : 0;
 if (r > 0) return;
 if (r < 0) image_damaged();
 love_fault_note(sig, si); }                      // not the image's

// a chunk of the image, stream or code, that will not wake ends the run: nothing hears a scare there
void image_damaged(void) {
 static char const m[] = "love: the image is damaged: a chunk of it will not wake\n";
 if (write(2, m, sizeof m - 1) < 0) {}
 _exit(70); }

// before a warm fork: wake what any process of this image woke; want is shared across forks,
// so one child's wakes are the next one's start
void image_warm(void) {
 struct img_lazy *L = img_lazy_on;
 if (!L || !L->want || !L->left) return;
 for (uintptr_t k = 0; k < L->nch; k++) if (L->want[k] && !L->st[k] && !img_lazy_open(L, k)) return; }

// a syscall refused for a sleeping address: wake everything, so it can retry
int __love_efault(void) {
 struct img_lazy *L = img_lazy_on;
 if (!L || !L->left) return 0;
 for (uintptr_t k = 0; k < L->nch; k++) if (!L->st[k] && !img_lazy_open(L, k)) return 0;
 return 1; }

// the hot-first bake's profile: with LOVE_TOUCH_OUT, the woken chunks' word ranges, "a b" a
// line, appended once at drop or exit
static void img_touch_out(struct img_lazy *L) {
 char const *f = getenv("LOVE_TOUCH_OUT");
 int fd = f && *f ? open(f, O_WRONLY | O_CREAT | O_APPEND, 0644) : -1;
 if (fd < 0) return;
 char b[48];
 for (uintptr_t k = 0; k < L->nch; k++) {
  if (!L->st[k]) continue;
  uint64_t v[2] = { L->t[3 * k], L->t[3 * k + 3] };
  int n = 0;
  for (int h = 0; h < 2; h++) {                       // two numbers, no stdio in this file
   char d[24]; int m = 0;
   do d[m++] = (char) ('0' + v[h] % 10), v[h] /= 10; while (v[h]);
   while (m) b[n++] = d[--m];
   b[n++] = h ? '\n' : ' '; }
  if (write(fd, b, (size_t) n) < 0) break; }
 close(fd); }
static void img_touch_atexit(void) { if (img_lazy_on) img_touch_out(img_lazy_on); }

static void img_lazy_disarm(struct img_lazy *L) {
 if (L->pg0 < L->pg1) mprotect((void*) L->pg0, L->pg1 - L->pg0, 3);
 if (L->want) munmap(L->want, L->nch), L->want = NULL;
 img_lazy_on = NULL; }

// the lazy image's pool is given up (a major's copy done, a session's end): open it all
void image_drop(word const *pool) {
 struct img_lazy *L = img_lazy_on;
 if (!L || L->base != pool) return;
 img_touch_out(L);
 img_lazy_disarm(L), love_realloc(L, 0); }

// arm: whole pages shut, the ragged edges decoded now. 0 declines, and the caller decodes eagerly.
// LOVE_EAGER_WAKE declines always, for a debugger that stops on each first touch's fault
static int img_lazy_arm(struct img_lazy *L) {
 if (img_lazy_on) return 0;
 char const *ew = getenv("LOVE_EAGER_WAKE");
 if (ew && *ew && *ew != '0') return 0;
 uintptr_t ps = (uintptr_t) getauxval(6);         // AT_PAGESZ
 if (!ps) ps = 4096;
 uintptr_t b = (uintptr_t) L->base, e = (uintptr_t) (L->base + L->nw);
 L->ps = ps, L->pg0 = (b + ps - 1) & ~(ps - 1), L->pg1 = e & ~(ps - 1);
 if (L->pg1 <= L->pg0) return 0;
 struct sigaction sa;
 memset(&sa, 0, sizeof sa);
 sa.sa_sigaction = img_fault, sa.sa_flags = SA_SIGINFO | SA_ONSTACK;   // a fault inside the handler is a bug: it dies
 sigemptyset(&sa.sa_mask);
 if (sigaction(SIGSEGV, &sa, NULL) || sigaction(SIGBUS, &sa, NULL)) return 0;
 if (mprotect((void*) L->pg0, L->pg1 - L->pg0, 0)) return 0;
 void *w = mmap(NULL, L->nch, PROT_READ | PROT_WRITE, MAP_SHARED | MAP_ANONYMOUS, -1, 0);
 L->want = w == MAP_FAILED ? NULL : w;                     // none: a fork's child wakes alone
 img_lazy_on = L;
 if ((b < L->pg0 && img_lazy_seat(L, b) < 1) || (L->pg1 < e && img_lazy_seat(L, L->pg1) < 1))
  return img_lazy_disarm(L), 0;
 if (getenv("LOVE_TOUCH_OUT")) atexit(img_touch_atexit);
 return 1; }
#else
void image_damaged(void) { __builtin_trap(); }
void image_drop(word const *pool) { (void) pool; }
void image_warm(void) {}
static int img_lazy_arm(struct img_lazy *L) { (void) L; return 0; }
#endif

// the nursery a woken image is seeded with: half its live set, within appel's room under a budget
static uintptr_t img_seed(struct g *g, uintptr_t nw) {
 uintptr_t want = nw >> 1, room = g->budget > 2 * nw ? (g->budget - 2 * nw) / 4 : 0;
 if (g->budget && want > room) want = room;
 return want < (uintptr_t) g->len ? (uintptr_t) g->len : want; }

static struct g *img_wake(void const *buf, uintptr_t len, int kept) {
 struct image_hdr H;
 if (len < sizeof H) return NULL;
 memcpy(&H, buf, sizeof H);
 if (image_why(buf, len)) return NULL;                            // another arch, binary or tree
 uintptr_t nw = H.nwords, db = ImageNAll * sizeof(word), ns = H.nstream;
 // lengths are the header's, never the buffer's: a baked image sits in a reserved section,
 // and a file may carry a shebang
 if (len < sizeof H + db || ns > len - sizeof H - db || H.ncode > len - sizeof H - db - ns)
  return NULL;
 struct g *g = ini();
 if (!ok(g)) {                    // a refused ini answers a tagged core, never NULL
  struct g *c = core_of(g);
  if (c) love_realloc(c, 0);
  return NULL; }
 if (nw > g->major_len) {
  love_realloc(g->major_base, 0), g->major_base = 0;
  // the slack must clear the nursery seeded at nw >> 1 below, or please's promotion test
  // latches the first collection to a major over the whole image
  g->major_len = nw + (nw >> 1) + (1u << 19);
  // under a budget the pool keeps to its share beside the nursery seeded below, the image at least
  if (g->budget) {
   uintptr_t sh = (g->budget - img_seed(g, nw)) / 2, lo = nw + 2 * (uintptr_t) g->len + 64;
   if (g->major_len > sh) g->major_len = sh > lo ? sh : lo; }
  if (!(g->major_base = love_realloc(NULL, g->major_len * sizeof(word)))) goto no; }
 word *base = g->major_base;
 g->major_hp = base + nw;
 // the natives' code: seated a chunk at a time as they first run when buf stays, else now
 char *code = NULL;
 uintptr_t cn = 0;
 int lazy = 0;
 if (H.ncode) {
  unsigned char const *p = (unsigned char const*) buf + sizeof H + db + ns;
  uint64_t craw, nch, nd, ndz;
  if (H.ncode < CodeSegHead) goto no;
  memcpy(&craw, p, 8), memcpy(&nch, p + 8, 8), memcpy(&nd, p + 16, 8), memcpy(&ndz, p + 24, 8);
  if (!nch) code = craw == H.ncode - CodeSegHead ? code_adopt(g, (char const*) p + CodeSegHead, craw) : NULL;
  else if (nch <= (H.ncode - CodeSegHead) / CodeRow && ndz <= H.ncode - CodeSegHead - CodeRow * nch && nd <= CodeDict + CodeDictTabs)
   code = code_lazy(g, craw, p + CodeSegHead + CodeRow * nch + ndz, H.ncode - CodeSegHead - CodeRow * nch - ndz,
                    p + CodeSegHead, nch, p + CodeSegHead + CodeRow * nch, ndz, nd, kept), lazy = kept;
  if (!code) goto no;
  cn = (uintptr_t) craw; }
 // expand the stream into the pool and decode in place; a chunked one a chunk at a time,
 // now or at first touch when buf stays (kept 2). every stream is consumed exactly
 if (H.nroot != LvImgRoots) goto no;
 { unsigned char const *sp = (unsigned char const*) buf + sizeof H + db;
   word const *dict = (word const*)((char const*) buf + sizeof H);
   uint64_t rn, sch;
   if (ns < StreamSegHead) goto no;
   memcpy(&rn, sp, 8), memcpy(&sch, sp + 8, 8);
   if (!sch) {
    if (rn != ns - StreamSegHead
        || img_expand(base, nw, 0, sp + StreamSegHead, sp + ns, dict) != sp + ns
        || !img_walk(base, 0, nw, code, cn, lazy)) goto no; }
   else {
    struct img_lazy *L = img_lazy_new(base, nw, sp, ns, dict, code, cn, lazy);
    if (!L) goto no;
    if (!(kept == 2 && img_lazy_arm(L))) {
     int ok = 1;
     for (uintptr_t k = 0; ok && k < L->nch; k++) if (!L->st[k]) ok = img_chunk(L, k);
     love_realloc(L, 0);
     if (!ok) goto no; } } }
 uintptr_t nv = LvImgRoots - 2;
 if (H.nroot != LvImgRoots) goto no;
 int bad = 0;
 g->symbols = image_root_dec(H.root_tag[0], H.root_val[0], base, nw, &bad);
 g->tasks   = (union u*) image_root_dec(H.root_tag[1], H.root_val[1], base, nw, &bad);
 g->parked  = NULL;                       // not in the image: an fd means nothing in a new process
 g->ended   = NULL;                       // nor the ended: no wait in the new process names them
 for (uintptr_t i = 0; i < nv; i++) ((word*) &g->v0)[i] = image_root_dec(H.root_tag[2 + i], H.root_val[2 + i], base, nw, &bad);
 if (bad || H.root_tag[1] != 1) goto no;                                // the wake writes into the task ring below
 g->next_serial = H.next_serial;
 g->tasks[7].x = ZeroPoint;   // a worn port's fd means nothing here: a woken task wears the console
 g->major_live0 = nw;
 g->rem_n = 0, g->rem_miss = 0;           // it names ini's pool, freed above
 // seed the nursery from the live set, rather than ramping from the floor a collection at a time
 ask_set(g);
 uintptr_t want = img_seed(g, nw);
 g->hp = g->end;                          // ini's young: garbage, every root came from the image
 if (want > (uintptr_t) g->len) { struct g *h = gen_grow(g, want); if (ok(h)) g = h; }
 return g;
 // a refused wake frees its whole runtime; the code chunk is sealed text and stays
no:
 return fin(g), NULL; }

struct g *love_image_load(void const *buf, uintptr_t len, int kept) {
 return love_once() ? img_wake(buf, len, kept) : NULL; }

// --- the file io: stdio stops here, so the boards go without. bake and dump answer 0 or <0;
// load answers NULL and the caller boots the egg
#if __STDC_HOSTED__
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <fcntl.h>
#include <sys/stat.h>
#include <sys/mman.h>
#include <link.h>

// the scratch beside a bake's target, per process: make -jN bakes one name concurrently
static char *bake_scratch(struct g *g, char const *path) {
  long pid = (long) getpid();
  int n = snprintf(NULL, 0, "%s.bake.%ld", path, pid);
  char *t = n < 0 ? NULL : love_realloc(NULL, (size_t) n + 1);
  if (t) snprintf(t, (size_t) n + 1, "%s.bake.%ld", path, pid);
  return t; }

static uint64_t image_num(unsigned char const *s, uintptr_t a, uintptr_t b, unsigned base) {
  uint64_t v = 0;
  for (; a < b; a++) v = base * v + (uint64_t) (s[a] <= '9' ? s[a] - '0' : (s[a] | 32) - 'a' + 10);
  return v; }

// hot.prof's text -> its rows, (anchor, offset, length) each. a line is "anchor offset length",
// the anchor hex, or "offset length" under the anchor of the line before. *n rows, NULL for none
uint64_t *image_prof(unsigned char const *s, uintptr_t sn, uintptr_t *n) {
  uint64_t *r = NULL, key = 0;
  uintptr_t cap = 0, i = 0;
  *n = 0;
  while (i < sn) {
    uintptr_t t[3][2];
    int k = 0;
    for (;;) {
      while (i < sn && s[i] == ' ') i++;
      if (i >= sn || s[i] == '\n') break;
      uintptr_t a = i;
      while (i < sn && s[i] != ' ' && s[i] != '\n') i++;
      if (k < 3) t[k][0] = a, t[k][1] = i;
      k++; }
    i++;
    if (k != 2 && k != 3) continue;
    if (*n + 1 > cap) {
      uint64_t *u = love_realloc(NULL, 3 * (cap = cap ? 2 * cap : 1024) * sizeof *u);
      if (!u) break;
      if (r) memcpy(u, r, 3 * *n * sizeof *u), love_realloc(r, 0);
      r = u; }
    if (k == 3) key = image_num(s, t[0][0], t[0][1], 16);
    r[3 * *n] = key;
    r[3 * *n + 1] = image_num(s, t[k - 2][0], t[k - 2][1], 10);
    r[3 * *n + 2] = image_num(s, t[k - 1][0], t[k - 1][1], 10);
    ++*n; }
  return r; }

// the one bake to a file. the path is sp[0], a root, read after the dump moves it; noinline
// keeps these buffers out of lvm_bake's frame, which would defeat its tail-jump (make vmret)
love_noinline static int image_put(struct g *g, struct image_opt const *o) {
  uintptr_t len = 0;
  void *buf = image_save2(g, &len, NULL, o);
  if (!buf) return -2;
  char const *path = txt(str(g->sp[0]));          // a love string ends in a NUL
  // beside the target, never on it: a reader mid-write would wake a short image
  char *tmp = bake_scratch(g, path);
  int rc = -4;
  if (tmp) {
    FILE *f = fopen(tmp, "wb");
    rc = !f ? -4 : (fwrite(buf, 1, len, f) == len) ? 0 : -4;
    if (f && fclose(f)) rc = -4;
    if (!rc && rename(tmp, path)) rc = -4;        // atomic: a whole file or none
    if (rc) remove(tmp);
    love_realloc(tmp, 0); }
  return love_realloc(buf, 0), rc; }

// `bake PATH`: the path goes on the stack for image_put; the rc rides g->b
struct g *image_dump(struct g *g, char const *path, struct image_opt const *o) {
  g = strof(g, path);
  if (!ok(g)) return core_of(g)->b = -2, g;
  int rc = image_put(g, o);
  g->sp++;
  return g->b = rc, g; }

// the binary's own heap image (doc/misc/snapshot.md). {1}, not {0}, so it lands in PROGBITS,
// never .bss; the bake grows the section, and this stub only gives it an address
#define ReserveWords 2u
__attribute__((section(".love.image"))) uint64_t baked_image[ReserveWords] = {1};
uintptr_t baked_image_len = ReserveWords * 8u;
// a bake's picked runtime table (archive/srctree.c), laid at the first 8-aligned byte past the image. 0:
// none laid, the linked one stands. in .data, not .bss: the bake patches its file bytes
__attribute__((section(".data"))) uintptr_t baked_rt_len = 0;
unsigned char const *baked_rt(uintptr_t *n) {
  return (*n = baked_rt_len) ? (unsigned char const *) baked_image + ((baked_image_len + 7) & ~(uintptr_t) 7) : NULL; }
// a read past the stub's two words is out of the declaration's bounds, in the section's
#if defined(__GNUC__) && !defined(__clang__) && !defined(__mooncc__)
#pragma GCC diagnostic ignored "-Warray-bounds"
#endif
// an unbaked binary's stub is too short to be an image, and the caller boots the egg
int baked_pick(void const **blob, uintptr_t *blen) {
  return *blob = (void const *) baked_image, *blen = baked_image_len,
         baked_image_len > 0; }

#define BakeScratch (64u << 10)                  // the copy window
// n bytes src@soff -> dst@doff through the window
int bake_move(int src, int dst, uint64_t soff, uint64_t doff, uint64_t n, char *win) {
  for (uint64_t z = 0; z < n; ) {
    size_t w = n - z < BakeScratch ? (size_t)(n - z) : BakeScratch;
    if (pread(src, win, w, (off_t)(soff + z)) != (ssize_t) w) return -6;
    if (pwrite(dst, win, w, (off_t)(doff + z)) != (ssize_t) w) return -6;
    z += w; }
  return 0; }

// out NULL bakes in place, a path writes a copy; bare lays the stub back, an imageless binary
int image_bake(struct g *g, char const *out, int bare, struct image_opt const *o) {
  uint64_t stub[ReserveWords] = {1};
  uintptr_t len = sizeof stub;
  void *buf = bare ? NULL : image_save2(g, &len, NULL, o);
  if (!bare && !buf) return -2;
  // the kernel's PATH_MAX
  char exe[4096];
  if (!host_selfpath(exe, sizeof exe)) return love_realloc(buf, 0), -6;
  char const *to = out ? out : exe;
  char *tmp = bake_scratch(g, to), *win = love_realloc(NULL, BakeScratch);
  struct stat st;
  int rc = -6, src = tmp ? open(exe, O_RDONLY) : -1, dst;
  if (win && src >= 0 && !fstat(src, &st) && (dst = open(tmp, O_RDWR | O_CREAT | O_TRUNC, 0700)) >= 0) {
    // the runtime table: the one picked, else this binary's own laid one carried on
    uintptr_t rn = 0;
    void const *rt = o && o->rtset ? (rn = o->nrt, o->rt) : baked_rt(&rn);
    rc = image_lay(src, dst, bare ? (void const *) stub : buf, len, rt, rn, win);
    if (rc > 0) {
      fprintf(stderr, "love: .image is not laid last -- nowhere to grow the image\n");
      rc = -3; }
    if (!rc && (fchmod(dst, st.st_mode & 07777) || fsync(dst))) rc = -6;
    if (close(dst)) rc = -6;
    if (!rc && rename(tmp, to)) rc = -6;          // a new inode: ETXTBSY-proof
    if (rc) unlink(tmp); }
  if (src >= 0) close(src);
  love_realloc(tmp, 0), love_realloc(win, 0);
  return love_realloc(buf, 0), rc; }

// (bake path): `love wake path ..` boots with every global this one pinned. 1 | ()
// FIXME extend LvmCall macro to handle this.
static lvm(lvm_bake) {
 Pack(g);
 word r = cstrp(g->sp[0]) && !image_put(g, NULL) ? putcharm(1) : zero;
 Unpack(g);
 Sp[0] = r;
 love_musttail return Next(1); }

LvDef("bake", bake, 1, "image");

// why: image_why's answer for a file that does not wake (0 when it is torn past the header)
struct g *image_load(char const *path, int *why) {
  int fd = open(path, O_RDONLY);
  if (fd < 0) return NULL;
  struct stat st;
  struct g *g = NULL;
  if (!fstat(fd, &st) && st.st_size > 0) {        // mapped: no file buffer
    size_t n = (size_t) st.st_size;
    void *buf = mmap(NULL, n, PROT_READ, MAP_PRIVATE, fd, 0);
    if (buf != MAP_FAILED) {
      // older images wear a shebang, padded to a word
      size_t off = 0;
      if (n > 2 && ((char*) buf)[0] == '#' && ((char*) buf)[1] == '!') {
        char *nl = memchr(buf, '\n', n);
        if (nl) off = (size_t)(nl - (char*) buf) + 1; }
      // kept: a woken session keeps the map, so its code and heap chunks wake as first touched
      if (off < n) g = love_image_load((char*) buf + off, (uintptr_t)(n - off), 2);
      if (!g) *why = off < n ? image_why((char*) buf + off, (uintptr_t)(n - off)) : 1, munmap(buf, n); } }
  close(fd);
  return g; }


// the elf writer -- image_lay, the ELF writer
struct bake_at { uintptr_t addr, off; int found; };
static int bake_phdr(struct dl_phdr_info *in, size_t sz, void *d) {
  struct bake_at *b = d;
  for (int i = 0; i < in->dlpi_phnum; i++) {
    const ElfW(Phdr) *p = &in->dlpi_phdr[i];
    uintptr_t lo = in->dlpi_addr + p->p_vaddr;
    if (p->p_type == PT_LOAD && b->addr >= lo && b->addr < lo + p->p_filesz)
      b->off = p->p_offset + (b->addr - lo), b->found = 1; }
  return 1; }                                     // stop after the first object: the main program

// lay the image into .image, which must end the last segment: append where it sits, rewrite
// its one phdr and shdr, fsync, rename. the runtime table, rtlen bytes (0 none), follows it at
// the next 8-aligned byte. 0 done, >0 not laid for growth, <0 a failure
int image_lay(int src, int dst, void const *buf, uintptr_t len, void const *rt, uintptr_t rtlen, char *win) {
  ElfW(Ehdr) eh;
  ElfW(Shdr) *sh = NULL;
  ElfW(Phdr) *ph = NULL;
  char *str = NULL;
  size_t nsh, nph, si = 0, pi;
  uint64_t head, off, cur, al, pad;
  int rc = 1;
  if (pread(src, &eh, sizeof eh, 0) != (ssize_t) sizeof eh) return -6;
  if (memcmp(eh.e_ident, ELFMAG, SELFMAG) || eh.e_ident[EI_CLASS] != (sizeof(void *) == 8 ? ELFCLASS64 : ELFCLASS32)
      || eh.e_shentsize != sizeof *sh || eh.e_phentsize != sizeof *ph
      || eh.e_shnum < 2 || !eh.e_phnum || eh.e_shstrndx >= eh.e_shnum) return 1;
  // baked_image_len patched by the file offset the running phdrs give; a copy shares the head
  struct bake_at bl = { (uintptr_t) &baked_image_len, 0, 0 },
                 br = { (uintptr_t) &baked_rt_len, 0, 0 },
                 bi = { (uintptr_t) baked_image, 0, 0 };        // ..and the blob goes where that symbol reads
  dl_iterate_phdr(bake_phdr, &bl);
  dl_iterate_phdr(bake_phdr, &br);
  dl_iterate_phdr(bake_phdr, &bi);
  if (!(bl.found && br.found && bi.found)) return -5;
  uint64_t lenoff = bl.off, rtoff = br.off, imgoff = bi.off, ilen = (len + 7) & ~(uint64_t) 7, all = rtlen ? ilen + rtlen : len;
  static char const pad0[8];
  nsh = eh.e_shnum, nph = eh.e_phnum;
  sh = love_realloc(NULL, nsh * sizeof *sh), ph = love_realloc(NULL, nph * sizeof *ph);
  if (!sh || !ph) { rc = -6; goto out; }
  if (pread(src, sh, nsh * sizeof *sh, (off_t) eh.e_shoff) != (ssize_t)(nsh * sizeof *sh)
      || pread(src, ph, nph * sizeof *ph, (off_t) eh.e_phoff) != (ssize_t)(nph * sizeof *ph))
    { rc = -6; goto out; }
  if (!(str = love_realloc(NULL, sh[eh.e_shstrndx].sh_size + 1))) { rc = -6; goto out; }
  if (pread(src, str, sh[eh.e_shstrndx].sh_size, (off_t) sh[eh.e_shstrndx].sh_offset)
      != (ssize_t) sh[eh.e_shstrndx].sh_size) { rc = -6; goto out; }
  str[sh[eh.e_shstrndx].sh_size] = 0;
  for (size_t i = 1; i < nsh; i++)
    if (sh[i].sh_name < sh[eh.e_shstrndx].sh_size && !strcmp(str + sh[i].sh_name, ".love.image")) { si = i; break; }
  if (!si) goto out;                              // no .image section at all
  // where the section sits, so offset/vaddr congruence is inherited: nothing allocated above it
  off = sh[si].sh_offset;
  for (size_t i = 1; i < nsh; i++) {
    if (i == si || sh[i].sh_type == SHT_NOBITS || !(sh[i].sh_flags & SHF_ALLOC)) continue;
    if (sh[i].sh_addr > sh[si].sh_addr || sh[i].sh_offset > off) goto out; }
  for (pi = 0; pi < nph; pi++)
    if (ph[pi].p_type == PT_LOAD && ph[pi].p_vaddr <= sh[si].sh_addr
        && sh[si].sh_addr + sh[si].sh_size == ph[pi].p_vaddr + ph[pi].p_memsz) break;
  if (pi == nph) goto out;                        // .image does not end a segment: not the tail
  for (size_t i = 0; i < nph; i++)                // ..and no other segment lives above it
    if (i != pi && ph[i].p_type == PT_LOAD && ph[i].p_vaddr > ph[pi].p_vaddr) goto out;
  // the blob goes at baked_image, not the section's start: pad is alignment a link may lay
  // before the symbol, and the two records below carry it
  if (imgoff < off || imgoff - off >= sh[si].sh_size) goto out;   // the symbol is not in the section
  pad = imgoff - off;
  head = imgoff;                                  // everything below the blob stays put, byte for byte
  al = sh[si].sh_addr - ph[pi].p_vaddr;           // the image's own start within its segment
  if ((rc = bake_move(src, dst, 0, 0, head, win))) goto out;
  if (pwrite(dst, buf, len, (off_t) imgoff) != (ssize_t) len
      || (rtlen && (pwrite(dst, pad0, ilen - len, (off_t)(imgoff + len)) != (ssize_t)(ilen - len)
                    || pwrite(dst, rt, rtlen, (off_t)(imgoff + ilen)) != (ssize_t) rtlen))) { rc = -6; goto out; }
  cur = imgoff + all;
  for (size_t i = 1; i < nsh; i++) {              // the non-allocated tail, relaid past the blob
    uint64_t a;
    if (i == si || sh[i].sh_type == SHT_NOBITS || (sh[i].sh_flags & SHF_ALLOC)) continue;
    if (sh[i].sh_offset < head) continue;         // it rode along inside the head
    a = sh[i].sh_addralign ? sh[i].sh_addralign : 1;
    cur = (cur + a - 1) / a * a;
    if ((rc = bake_move(src, dst, sh[i].sh_offset, cur, sh[i].sh_size, win))) goto out;
    sh[i].sh_offset = cur;
    cur += sh[i].sh_size; }
  sh[si].sh_size = pad + all;                     // the two records that now describe the image
  ph[pi].p_filesz = ph[pi].p_memsz = al + pad + all;   // .image ends the segment, so its growth is the segment's
  eh.e_shoff = cur = (cur + 7) & ~(uint64_t) 7;
  if (pwrite(dst, sh, nsh * sizeof *sh, (off_t) cur) != (ssize_t)(nsh * sizeof *sh)
      || pwrite(dst, ph, nph * sizeof *ph, (off_t) eh.e_phoff) != (ssize_t)(nph * sizeof *ph)
      || pwrite(dst, &eh, sizeof eh, 0) != (ssize_t) sizeof eh
      || pwrite(dst, &len, sizeof len, (off_t) lenoff) != (ssize_t) sizeof len     // baked_image_len: what main.c hands the codec
      || pwrite(dst, &rtlen, sizeof rtlen, (off_t) rtoff) != (ssize_t) sizeof rtlen) rc = -6;
 out:
  love_realloc(sh, 0), love_realloc(ph, 0), love_realloc(str, 0);
  return rc; }
#endif
