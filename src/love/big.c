// big.c -- bignums: limbs, their add, multiply (karatsuba, yieldable past a chunk) and
// division (knuth D), the tower's conversions and compares, and reading a radix
#include "love.h"
#define limb_clz(x) (__builtin_clzll((unsigned long long) (x)) - (8 * (int) sizeof(unsigned long long) - limb_bits))  // of a nonzero limb
// floor(limb_bits * log10 2), 30103 = round(1e5 log10 2)
#define limb_dec_chunk  (limb_bits * 30103 / 100000)
// the most digits that still fit a limb
#define limb_hex_chunk  ((limb_bits - 1) / 4)
#define limb_oct_chunk  ((limb_bits - 1) / 3)
#define limb_base ((dlimb) 1 << limb_bits)
static love_limb
 div2by1(love_limb hi, love_limb lo, love_limb d, love_limb *rem),
 rdigit(char c);
static love_noinline int
 mag_add(love_limb *r, love_limb const *a, int na, love_limb const *b, int nb),
 mag_cmp(love_limb const *a, int na, love_limb const *b, int nb),
 mag_mul_add_small(love_limb *a, int n, love_limb mul, love_limb add),
 mag_sub(love_limb *r, love_limb const *a, int na, love_limb const *b, int nb);
static love_noinline void
 mag_divmod(love_limb *q, love_limb *r, love_limb const *u, int m, love_limb const *v, int n,
            love_limb *un, love_limb *vn);
static int
 big_mul_mag(love_limb *r, love_limb const *a, int na, love_limb const *b, int nb, love_limb *t),
 load_int_mag(word x, love_limb scratch[wlimbs], love_limb const **out, bool *neg),
 mag_copy(love_limb *dst, love_limb const *src, int n);
static lvm_t lvm_bdiv, lvm_bmul, lvm_kmul;
static struct g
 *bdiv_setup(struct g *g, int which),
 *bmul_setup(struct g *g),
 *kmul_setup(struct g *g),
 *big_read_radix(struct g *g, love_limb radix, int chunk, uintptr_t pfx);
static union u *as_big(word **hp, word x);
static void
 big_addsub(love_limb *r, int *rn, bool *rneg, love_limb const *a, int na, bool nega,
            love_limb const *b, int nb, bool negb, bool subtract),
 mag_mul_kara(love_limb *r, love_limb const *a, love_limb const *b, int n, love_limb *t);
// big: fixnum -> sun box -> bignum. multi-limb work is noinline helpers over raw limbs that
// never allocate, so the VM keeps its tail calls; never __multi3/__udivti3, which -nostdlib lacks


uintptr_t big_bytes(struct big *b) {
 intptr_t n = b->slen < 0 ? -b->slen : b->slen;
 return sizeof(struct big) + (uintptr_t) n * sizeof(love_limb); }

// magnitudes: little-endian limbs, normalized in, big_canon'd out

static int mag_copy(love_limb *dst, love_limb const *src, int n) {
 for (int i = 0; i < n; i++) dst[i] = src[i];
 return n; }

// 128/64 with hi < d, so the quotient fits a limb
static love_inline love_limb div2by1(love_limb hi, love_limb lo, love_limb d, love_limb *rem) {
#if defined(__x86_64__) && limb_bits == 64 && defined(__GNUC__) && !defined(__mooncc__)
 // mooncc emits the C face below as divq itself
 __asm__("divq %2" : "+a"(lo), "+d"(hi) : "r"(d));
 return *rem = hi, lo;
#else
 dlimb num = ((dlimb) hi << limb_bits) | lo;
 return *rem = (love_limb) (num % d), (love_limb) (num / d);
#endif
}
// the loops laid and proved by mag.l: mag_add_ge, mag_sub, mag_mul_add_small, mag_mul_rows
// (rows [i0, end) of the schoolbook r = a b), mag_add_off (r += s B^off), mag_dnorm and
// mag_ddenorm (knuth D's shift by s, as products), mag_shl and mag_shr (big_shift's, the same
// way), mag_top and mag_ord (a against b: 0, 1, 2), mag_qhat (the quotient limb or one over,
// knuth's theorem b), mag_ge, and mag_divstep, one quotient limb of knuth's D over un's window at j
#include "mag_gen.h"

static love_noinline int mag_cmp(love_limb const *a, int na, love_limb const *b, int nb) {
 return mag_ord(a, na, b, nb) - 1; }

// r = a + b, r distinct, capacity max(na,nb)+1 -> the limb count
static love_noinline int mag_add(love_limb *r, love_limb const *a, int na, love_limb const *b, int nb) {
 return na < nb ? mag_add_ge(r, b, nb, a, na) : mag_add_ge(r, a, na, b, nb); }

// r distinct, capacity na+nb
static love_inline void mag_mul(love_limb *r, love_limb const *a, int na, love_limb const *b, int nb) {
 mag_mul_rows(r, a, 0, na, b, nb); }

// knuth's algorithm D (Hacker's Delight divmnu): mag_dnorm, a mag_divstep per quotient limb,
// then mag_ddenorm, shared with lvm_bdiv. s is limb_clz of v's top limb, so v's top bit is set
// u (m limbs) / v (n limbs, m >= n) -> q (m-n+1 limbs), r (n limbs); un/vn are scratch
static love_noinline void mag_divmod(love_limb *q, love_limb *r,
  love_limb const *u, int m, love_limb const *v, int n, love_limb *un, love_limb *vn) {
 if (n == 1) {
  love_limb rem = 0;
  for (int j = m - 1; j >= 0; j--) { love_limb rr; q[j] = div2by1(rem, u[j], v[0], &rr); rem = rr; }
  r[0] = rem; return; }
 int s = limb_clz(v[n-1]);
 mag_dnorm(un, vn, u, m, v, n, s);
 for (int j = m - n; j >= 0; j--) q[j] = mag_divstep(un + j, vn, n);
 mag_ddenorm(r, un, n, s); }

// an integer x as a magnitude -> the limb count, 0 for zero. a fixnum or box fills scratch
// (wlimbs: the limbs of one word); a bignum's *out points into the heap, stable until a GC
static int load_int_mag(word x, love_limb scratch[wlimbs], love_limb const **out, bool *neg) {
 if (bigp(x)) { struct big *b = big(x); intptr_t s = b->slen;
  *neg = s < 0, *out = b->limb; return (int) (s < 0 ? -s : s); }
 intptr_t v = toint(x);
 *neg = v < 0;
 uintptr_t u = *neg ? (uintptr_t) 0 - (uintptr_t) v : (uintptr_t) v;
 int k = 0;
 for (int i = 0; i < wlimbs; i++) { scratch[i] = (love_limb) (u >> (limb_bits * i)); if (scratch[i]) k = i + 1; }
 *out = scratch;
 return k; }

flo_t big_to_flo(word x) {
 struct big *b = big(x);
 intptr_t sl = b->slen;
 bool neg = sl < 0;
 int n = (int) (neg ? -sl : sl);
 double r = 0;
 for (int i = n - 1; i >= 0; i--) r = r * (double) limb_base + (double) b->limb[i];
 return (flo_t) (neg ? -r : r); }

int big_cmp(word a, word b) {
 love_limb sa[wlimbs], sb[wlimbs]; love_limb const *la, *lb; bool na, nb;
 int nla = load_int_mag(a, sa, &la, &na), nlb = load_int_mag(b, sb, &lb, &nb);
 bool aneg = na && nla > 0, bneg = nb && nlb > 0;
 if (aneg != bneg) return aneg ? -1 : 1;
 int c = mag_cmp(la, nla, lb, nlb);
 return aneg ? -c : c; }

// an exact integer against a float, exactly: -1 0 1, 2 for a nan. under 2^mantissa the
// conversion keeps the order; from there up the float is an integer, laid out as limbs
int int_flo_cmp(word a, flo_t f) {
 if (f != f) return 2;
 flo_t const lim = (flo_t) (1ull << (Bits == 64 ? 53 : 24));
 if (f > -lim && f < lim) {                               // a bignum is past lim either way
  if (bigp(a)) return big(a)->slen < 0 ? -1 : 1;
  flo_t const x = (flo_t) toint(a);
  return x < f ? -1 : x > f; }
 love_limb sa[wlimbs], lf[1024 / limb_bits + 2] = {0}; love_limb const *la; bool na;
 int const nla = load_int_mag(a, sa, &la, &na);
 bool const aneg = na && nla > 0, fneg = f < 0;
 if (aneg != fneg) return aneg ? -1 : 1;
 if (f - f != 0) return fneg ? 1 : -1;                     // an infinity
 uint64_t m; int e;
#if Bits == 64
 uint64_t u; memcpy(&u, &f, sizeof u);
 e = (int) (u >> 52 & 0x7ff) - 1075, m = (u & ((1ull << 52) - 1)) | 1ull << 52;
#else
 uint32_t u; memcpy(&u, &f, sizeof u);
 e = (int) (u >> 23 & 0xff) - 150, m = (u & ((1u << 23) - 1)) | 1u << 23;
#endif
 int const q = e / limb_bits, r = e % limb_bits;             // e >= 0: |f| >= lim
 uint64_t const lo = m << r, hi = r ? m >> (64 - r) : 0;
 for (int i = 0; i < 128 / limb_bits; i++)
  lf[q + i] = (love_limb) (i * limb_bits < 64 ? lo >> (i * limb_bits) : hi >> (i * limb_bits - 64));
 int nf = q + 128 / limb_bits;
 while (nf > 0 && !lf[nf - 1]) nf--;
 int const c = mag_cmp(la, nla, lf, nf);
 return aneg ? -c : c; }

// the smallest tier: the one sink that keeps the tiers disjoint, so eqv and keys hold
word big_canon(word **hp, love_limb const *limb, int n, bool neg) {
 while (n > 0 && limb[n-1] == 0) n--;
 if (n == 0) return zero;
 if (n <= wlimbs) {
  uintptr_t u = 0;
  for (int i = 0; i < n; i++) u |= (uintptr_t) limb[i] << (limb_bits * i);
  uintptr_t const fixmag = (uintptr_t) 1 << (Bits - 2);   // |mincharm| = 2^(W-2)
  if (!neg) { if (u <= fixmag - 1) return putcharm((intptr_t) u); }
  else if (u <= fixmag) return putcharm((intptr_t) ((uintptr_t) 0 - u)); }   // incl mincharm
 struct big *b = ini_big(big(*hp), neg ? -n : n);
 for (int i = 0; i < n; i++) b->limb[i] = limb[i];
 *hp += b2w(sizeof(struct big) + (size_t) n * sizeof(love_limb));
 return word(b); }

// sign-magnitude r = a +/- b
static void big_addsub(love_limb *r, int *rn, bool *rneg,
  love_limb const *a, int na, bool nega, love_limb const *b, int nb, bool negb, bool subtract) {
 bool sb = subtract ? !negb : negb;
 if (nega == sb) { *rn = mag_add(r, a, na, b, nb); *rneg = nega; }
 else { int c = mag_cmp(a, na, b, nb);
  if (c == 0) { *rn = 0; *rneg = false; }
  else if (c > 0) { *rn = mag_sub(r, a, na, b, nb); *rneg = nega; }
  else { *rn = mag_sub(r, b, nb, a, na); *rneg = sb; } } }

// karatsuba for equal lengths; t is scratch, 4n + 8 log n limbs: each level's sums and
// middle product, then the next level's
#define kara_cutoff 40   // limbs per operand, the measured crossover
static void mag_mul_kara(love_limb *r, love_limb const *a, love_limb const *b, int n, love_limb *t) {
 if (n < kara_cutoff) { mag_mul(r, a, n, b, n); return; }
 int m = n / 2, h = n - m;
 mag_mul_kara(r,       a,     b,     m, t);           // z0 -> r[0..2m)
 mag_mul_kara(r + 2*m, a + m, b + m, h, t);           // z2 -> r[2m..2n)
 int z0n = 2*m;
 while (z0n > 0 && r[z0n-1] == 0) z0n--;
 int z2n = 2*h;
 while (z2n > 0 && r[2*m + z2n-1] == 0) z2n--;
 love_limb *sa = t, *sb = sa + (h+1), *z1 = sb + (h+1);
 int nsa = mag_add(sa, a, m, a + m, h), nsb = mag_add(sb, b, m, b + m, h);
 for (int i = nsa; i <= h; i++) sa[i] = 0;
 for (int i = nsb; i <= h; i++) sb[i] = 0;
 mag_mul_kara(z1, sa, sb, h + 1, t + 4 * (h+1));     // z1 = (a0+a1)(b0+b1), zero-padded to h+1
 int nz1 = 2 * (h+1);
 while (nz1 > 0 && z1[nz1-1] == 0) nz1--;
 nz1 = mag_sub(z1, z1, nz1, r,       z0n);
 while (nz1 > 0 && z1[nz1-1] == 0) nz1--;   // z1 -= z0
 nz1 = mag_sub(z1, z1, nz1, r + 2*m, z2n);
 while (nz1 > 0 && z1[nz1-1] == 0) nz1--;   // z1 -= z2
 mag_add_off(r, 2*n, z1, nz1, m); }                  // r += z1 * B^m

static int big_mul_mag(love_limb *r, love_limb const *a, int na, love_limb const *b, int nb, love_limb *t) {
 if (na == nb) mag_mul_kara(r, a, b, na, t);
 else mag_mul(r, a, na, b, nb);
 int n = na + nb;
 while (n > 0 && r[n-1] == 0) n--;
 return n; }

// + - * / % packed, a zero divisor screened by the caller: the result at sp[1], one popped,
// ip advanced, so the caller is Pack; binop; Unpack; Continue
struct g *big_binop(struct g *g, int vop) {
 word a = g->sp[0], b = g->sp[1];
 int na = bigp(a) ? big_nlimbs(a) : 2, nb = bigp(b) ? big_nlimbs(b) : 2,
     bound = na + nb + 2,                        // the result's bound
     work = 4 * (na + nb) + 16;                  // divmod scratch's
 uintptr_t res_area = Width(struct big) + b2w((size_t) bound * sizeof(love_limb)),
           ws_words = b2w((size_t) (bound + work) * sizeof(love_limb));
 if (!ok(g = have(g, res_area + ws_words))) return g;
 a = g->sp[0], b = g->sp[1];                     // re-fetch (have may have GC'd)
 love_limb sa[wlimbs], sb[wlimbs]; love_limb const *la, *lb; bool nega, negb;
 int nla = load_int_mag(a, sa, &la, &nega), nlb = load_int_mag(b, sb, &lb, &negb);
 love_limb *rmag = (love_limb*) (g->hp + res_area), *scr = rmag + bound;
 int rn = 0;
 bool rneg = false;
 switch (vop) {
  case vop_add: big_addsub(rmag, &rn, &rneg, la, nla, nega, lb, nlb, negb, false); break;
  case vop_sub: big_addsub(rmag, &rn, &rneg, la, nla, nega, lb, nlb, negb, true); break;
  case vop_mul: rn = big_mul_mag(rmag, la, nla, lb, nlb, scr); rneg = nega != negb; break;
  default: {                                     // quot and rem, truncated
   int c = mag_cmp(la, nla, lb, nlb);
   if (c < 0) {                                  // |a| < |b|: q = 0, r = a
    if (vop == vop_rem) rn = mag_copy(rmag, la, nla), rneg = nega; }
   else {
    love_limb *q = scr, *rem = q + (nla - nlb + 1), *un = rem + nlb, *vn = un + (nla + 1);
    mag_divmod(q, rem, la, nla, lb, nlb, un, vn);
    if (vop != vop_rem) {
     int qn = nla - nlb + 1; while (qn > 0 && q[qn-1] == 0) qn--;
     rn = mag_copy(rmag, q, qn), rneg = nega != negb; }
    else {
     int rr = nlb; while (rr > 0 && rem[rr-1] == 0) rr--;
     rn = mag_copy(rmag, rem, rr), rneg = nega; } } } }
 return *++g->sp = big_canon(&g->hp, rmag, rn, rneg), ++g->ip, g; }

// bitwise over the tower, as infinite two's complement: w = max + 1 limb of sign headroom
static void twos_neg(love_limb *r, int w) {
 love_limb carry = 1;
 for (int i = 0; i < w; i++) { love_limb v = (love_limb) (~r[i] + carry); carry = carry && !v; r[i] = v; } }
static void mag_twos(love_limb *r, love_limb const *m, int n, bool neg, int w) {
 for (int i = 0; i < w; i++) r[i] = i < n ? m[i] : 0;
 if (neg) twos_neg(r, w); }
struct g *big_bitop(struct g *g, int vop) {
 word a = g->sp[0], b = g->sp[1];
 int na = bigp(a) ? big_nlimbs(a) : wlimbs, nb = bigp(b) ? big_nlimbs(b) : wlimbs,
     w = (na > nb ? na : nb) + 1;
 uintptr_t res_area = Width(struct big) + b2w((size_t) w * sizeof(love_limb)),
           ws_words = b2w((size_t) (2 * w) * sizeof(love_limb));
 if (!ok(g = have(g, res_area + ws_words))) return g;
 a = g->sp[0], b = g->sp[1];                     // re-fetch (have may have GC'd)
 love_limb sa[wlimbs], sb[wlimbs]; love_limb const *la, *lb; bool nega, negb;
 int nla = load_int_mag(a, sa, &la, &nega), nlb = load_int_mag(b, sb, &lb, &negb);
 love_limb *ra = (love_limb*) (g->hp + res_area), *rb = ra + w;
 mag_twos(ra, la, nla, nega, w);
 mag_twos(rb, lb, nlb, negb, w);
 for (int i = 0; i < w; i++)
  ra[i] = vop == vop_band ? (love_limb) (ra[i] & rb[i])
        : vop == vop_bor  ? (love_limb) (ra[i] | rb[i])
        :                   (love_limb) (ra[i] ^ rb[i]);
 bool rneg = vop == vop_band ? (nega && negb) : vop == vop_bor ? (nega || negb) : (nega != negb);
 if (rneg) twos_neg(ra, w);
 int rn = w; while (rn > 0 && ra[rn-1] == 0) rn--;
 return *++g->sp = big_canon(&g->hp, ra, rn, rneg), ++g->ip, g; }

// << and >> over the tower: left promotes, right floors (-5 >> 1 = -3, where // gives -2), a
// negative count turns round, and one past the width answers 0 or -1
struct g *big_shift(struct g *g, int vop) {
 word a = g->sp[0], b = g->sp[1];
 love_limb sb[wlimbs]; love_limb const *lb; bool negk;
 int nlb = load_int_mag(b, sb, &lb, &negk);
 // the count, saturated past an int
 uintptr_t kk = 0; bool khuge = nlb > (int) (sizeof(uintptr_t) / sizeof(love_limb));
 for (int i = 0; i < nlb && !khuge; i++) {
  if ((uintptr_t) (limb_bits * i) >= 8 * sizeof(uintptr_t)) { khuge = lb[i] != 0; break; }
  kk |= (uintptr_t) lb[i] << (limb_bits * i); }
 if (kk > (uintptr_t) INT32_MAX) khuge = true;
 bool left = (vop == vop_bsl) != negk;
 int k = khuge ? 0 : (int) kk;
 int na = bigp(a) ? big_nlimbs(a) : wlimbs;
 int ls = khuge ? 0 : k / limb_bits, bs = khuge ? 0 : k % limb_bits;
 int w = left ? na + ls + 2 : na + 2;
 if (left && khuge) return g->scare = words_max, encode(g, status_scare);   // 2^huge: no heap holds it
 uintptr_t res_area = Width(struct big) + b2w((size_t) w * sizeof(love_limb)),
           ws_words = b2w((size_t) w * sizeof(love_limb));
 if (!ok(g = have(g, res_area + ws_words))) return g;
 a = g->sp[0];                                    // re-fetch past the have
 love_limb sa[wlimbs]; love_limb const *la; bool neg;
 int nla = load_int_mag(a, sa, &la, &neg);
 love_limb *r = (love_limb*) (g->hp + res_area);
 int rn = 0;
 if (left) mag_shl(r, la, nla, ls, bs), rn = ls + nla + 1;
 else if (khuge || ls >= nla) rn = 0, r[0] = 0;   // shifted past the top: 0, or -1 once floored
 else rn = nla - ls, mag_shr(r, la + ls, rn, bs);
 if (!left && neg) {                              // floor: a lost bit rounds away from zero
  bool lost = khuge || ls >= nla;
  for (int i = 0; i < ls && !lost && i < nla; i++) lost = la[i] != 0;
  if (!lost && bs) lost = (la[ls] & (love_limb) ((((love_limb) 1) << bs) - 1)) != 0;
  if (lost) rn = mag_mul_add_small(r, rn, 1, 1); }
 while (rn > 0 && r[rn-1] == 0) rn--;
 return *++g->sp = big_canon(&g->hp, r, rn, neg && rn > 0), ++g->ip, g; }


// |a| / |b| as a float off each one's top four limbs, the rest kept as an exponent, so
// operands past the float range answer their ratio, not inf / inf
static flo_t mag_quot_flo(love_limb const *la, int nla, love_limb const *lb, int nlb, bool neg) {
 int ta = nla < 4 ? nla : 4, tb = nlb < 4 ? nlb : 4;
 double ma = 0, mb = 0, r, up = (double) ((uint64_t) 1 << 62);
 for (int i = nla - 1; i >= nla - ta; i--) ma = ma * (double) limb_base + (double) la[i];
 for (int i = nlb - 1; i >= nlb - tb; i--) mb = mb * (double) limb_base + (double) lb[i];
 intptr_t e = ((intptr_t) (nla - ta) - (nlb - tb)) * limb_bits, k = e < 0 ? -e : e;
 for (r = ma / mb; k && r != 0 && r - r == 0; k -= k < 62 ? k : 62) {
  double s = k < 62 ? (double) ((uint64_t) 1 << k) : up;
  r = e < 0 ? r / s : r * s; }
 return (flo_t) (neg ? -r : r); }

// `/` over bignums: exact when b divides a, else a float; a zero divisor screened by the caller
struct g *big_quot_true(struct g *g) {
 word a = g->sp[0], b = g->sp[1];
 int na = bigp(a) ? big_nlimbs(a) : 2, nb = bigp(b) ? big_nlimbs(b) : 2,
     bound = na + nb + 2, work = 4 * (na + nb) + 16;
 uintptr_t res_area = Width(struct big) + b2w((size_t) bound * sizeof(love_limb)),
           ws_words = b2w((size_t) (bound + work) * sizeof(love_limb));
 if (!ok(g = have(g, res_area + ws_words + box_req))) return g;
 a = g->sp[0], b = g->sp[1];                     // re-fetch (have may have GC'd)
 love_limb sa[wlimbs], sb[wlimbs];
 love_limb const *la, *lb;
 bool nega, negb;
 int nla = load_int_mag(a, sa, &la, &nega), nlb = load_int_mag(b, sb, &lb, &negb);
 love_limb *rmag = (love_limb*) (g->hp + res_area), *scr = rmag + bound;
 bool rneg = false, exact;
 int rn = 0, c = mag_cmp(la, nla, lb, nlb);
 if (c < 0) exact = (nla == 0);                  // |a| < |b|: q = 0
 else {
  love_limb *q = scr,
          *rem = q + (nla - nlb + 1),
          *un = rem + nlb,
          *vn = un + (nla + 1);
  mag_divmod(q, rem, la, nla, lb, nlb, un, vn);
  int rr = nlb;
  while (rr > 0 && rem[rr-1] == 0) rr--;
  exact = (rr == 0);
  int qn = nla - nlb + 1;
  while (qn > 0 && q[qn-1] == 0) qn--;
  rn = mag_copy(rmag, q, qn), rneg = nega != negb; }
 if (exact) g->sp[1] = big_canon(&g->hp, rmag, rn, rneg);
 else g->sp[1] = mk_gem(&g->hp, mag_quot_flo(la, nla, lb, nlb, nega != negb));  // no GC since the re-fetch
 g->sp++;
 g->ip = (union u*) g->ip + 1;
 return g; }

// a yieldable schoolbook: a self-looping op folding bmul_chunk limb-mults per dispatch into a
// cask, state [i, r, ret_ip, a, b]; the operands heap bignums, no &scratch (the sibcall law)
#define bmul_chunk (1 << 14)
static union u const bmul_loop[1] = { { .ap = lvm_bmul } };

static union u *as_big(word **hp, word x) {
 if (bigp(x)) return cell(x);
 intptr_t v = toint(x);
 bool neg = v < 0;
 uintptr_t u = neg ? (uintptr_t) 0 - (uintptr_t) v : (uintptr_t) v;
 love_limb tmp[wlimbs];
 int n = 0;
 for (int i = 0; i < wlimbs; i++) {
   tmp[i] = (love_limb) (u >> (limb_bits * i));
   if (tmp[i]) n = i + 1; }
 struct big *b = ini_big(big(*hp), neg ? -n : n);
 memcpy(b->limb, tmp, (size_t) n * sizeof(love_limb));
 *hp += b2w(sizeof(struct big) + (size_t) n * sizeof(love_limb));
 return cell((word) b); }

// one have, so no half-built state is ever seen
static struct g *bmul_setup(struct g *g) {
 word a = g->sp[0], b = g->sp[1];
 int na = bigp(a) ? big_nlimbs(a) : 2, nb = bigp(b) ? big_nlimbs(b) : 2;
 uintptr_t rbytes = (uintptr_t) (na + nb) * sizeof(love_limb),
           sreq = str_width(rbytes),
           breq = Width(struct cask) + Width(struct tag),
           bigmax = Width(struct big) + b2w((size_t) wlimbs * sizeof(love_limb));
 if (!ok(g = have(g, 2 * bigmax + sreq + breq + 3))) return g;
 a = g->sp[0], b = g->sp[1];
 union u *abig = as_big(&g->hp, a), *bbig = as_big(&g->hp, b), *ret = g->ip + 1;
 struct str *s = ini_str(str(g->hp), rbytes);
 g->hp += sreq;
 memset(txt(s), 0, rbytes);
 union u *k = (union u*) g->hp;
 g->hp += breq;
 cask(k)->ap = lvm_cask;
 cask(k)->str = s;
 tagthread(k, Width(struct cask));
 g->sp -= 3;                                       // [i, r, ret_ip, abig, bbig]
 g->sp[0] = putcharm(0), g->sp[1] = word(k), g->sp[2] = word(ret);
 g->sp[3] = word(abig), g->sp[4] = word(bbig);
 g->ip = (union u*) bmul_loop;
 return g; }

// a yieldable karatsuba in one cask [hdr | job stack | A(n) | B(n) | R(2n) | scratch], read by
// offset each dispatch. a job splits (three children, LIFO) or combines; the shorter is zero-padded.
// a lopsided pair is cut instead: n the shorter's width, the longer np pieces of it, each
// piece's product laid in T and added into R by a driver job (state 2 + the next piece)
#define kmul_chunk (1 << 14)   // leaf limb-mults per dispatch
#define KmulHdr 8             // [0]=n [1]=top [2]=sign [3]=r_off [4]=R's limbs [5]=np [6]=t_off
#define KmulJw  6             // job record limbs: ar, br, n, rr, sr, state
static union u const kmul_loop[1] = { { .ap = lvm_kmul } };

static struct g *kmul_setup(struct g *g) {
 word a = g->sp[0], b = g->sp[1];
 // both bignums, n >= kara_cutoff: the longer's limbs, or a lopsided pair's shorter's
 int lo = min(big_nlimbs(a), big_nlimbs(b)), hi = max(big_nlimbs(a), big_nlimbs(b)),
     np = 2 * lo < hi ? (hi + lo - 1) / lo : 0, n = np ? lo : hi, d = 0;
 for (int t = n; t >= kara_cutoff; t = (t + 1) / 2) d++;   // karatsuba depth
 uintptr_t njob = (uintptr_t) 8 * d + 32,                 // ~3d live
           scrn = (uintptr_t) 6 * n + 16 * (uintptr_t) d + 256,
           asz = np ? (uintptr_t) np * n : (uintptr_t) n,
           rsz = np ? asz + n : 2 * (uintptr_t) n,
           jobs_off = KmulHdr,
           a_off = jobs_off + njob * KmulJw,
           b_off = a_off + asz,
           r_off = b_off + n,
           t_off = r_off + rsz,
           scr_off = t_off + (np ? 2 * (uintptr_t) n : 0),
           wslimbs = scr_off + scrn,
           sreq = str_width(wslimbs * sizeof(love_limb)),
           breq = Width(struct cask) + Width(struct tag);
 if (!ok(g = have(g, sreq + breq + 3))) return g;
 a = g->sp[0], b = g->sp[1];
 love_limb sa[wlimbs], sb[wlimbs]; love_limb const *la, *lb; bool nega, negb;
 int na = load_int_mag(a, sa, &la, &nega), nb = load_int_mag(b, sb, &lb, &negb);
 if (na < nb) { love_limb const *x = la; la = lb, lb = x; int y = na; na = nb, nb = y; }   // the longer in A
 struct str *ws_s = ini_str(str(g->hp), wslimbs * sizeof(love_limb));
 g->hp += sreq;
 love_limb *ws = (love_limb*) txt(ws_s);
 memset(ws, 0, wslimbs * sizeof(love_limb));
 memcpy(ws + a_off, la, (size_t) na * sizeof(love_limb));
 memcpy(ws + b_off, lb, (size_t) nb * sizeof(love_limb));
 ws[0] = (love_limb) n, ws[1] = 1, ws[2] = (love_limb) (nega != negb), ws[3] = r_off;
 ws[4] = rsz, ws[5] = (love_limb) np, ws[6] = t_off;
 love_limb *j0 = ws + jobs_off;                             // the root job: A x B -> R, or the driver
 j0[0] = a_off, j0[1] = b_off, j0[2] = (love_limb) n, j0[3] = np ? t_off : r_off, j0[4] = scr_off, j0[5] = np ? 2 : 0;
 union u *k = (union u*) g->hp; g->hp += breq;
 cask(k)->ap = lvm_cask;
 cask(k)->str = ws_s;
 tagthread(k, Width(struct cask));
 union u *ret = g->ip + 1;
 g->sp[0] = word(k), g->sp[1] = word(ret);                // [ws, ret_ip] over [a, b]
 g->ip = (union u*) kmul_loop;
 return g; }

// FIXME: types that need fewer casts
static lvm(lvm_kmul) {
 love_limb *ws = (love_limb*) txt(cask(Sp[0])->str);
 int top = (int) ws[1];
 love_limb *jobs = ws + KmulHdr;
 long budget = kmul_chunk;
 while (top > 0 && budget > 0) {
  ws[1] = (love_limb) top;
  YieldCheck(); // per job: once per dispatch yields too rarely
  love_limb *J = jobs + (uintptr_t) (top - 1) * KmulJw;
  uintptr_t ar = J[0], br = J[1], rr = J[3], sr = J[4];
  int jn = (int) J[2], st = (int) J[5];
  if (st >= 2) {                                          // driver: add the last piece's T, lay the next
   int k = st - 2;
   if (k > 0) mag_add_off(ws + ws[3], (int) ws[4], ws + rr, 2 * jn, (k - 1) * jn);
   if (k < (int) ws[5]) {
    J[5] = (love_limb) (st + 1);
    love_limb *P = jobs + (uintptr_t) top * KmulJw;      // piece k x B -> T
    P[0] = ar + (uintptr_t) k * (uintptr_t) jn, P[1] = br, P[2] = (love_limb) jn, P[3] = rr, P[4] = sr, P[5] = 0;
    top++; }
   else top--;
   budget -= 2 * jn; continue; }
  if (jn < kara_cutoff) {                                 // a leaf: schoolbook
   mag_mul(ws + rr, ws + ar, jn, ws + br, jn);
   budget -= (long) jn * jn; top--; continue; }
  int m = jn / 2, h = jn - m;
  if (st == 0) {                                          // split
   uintptr_t saO = sr, sbO = sr + (uintptr_t) (h + 1),
             z1O = sr + 2 * (uintptr_t) (h + 1), csr = sr + 4 * (uintptr_t) (h + 1);
   int ns = mag_add(ws + saO, ws + ar, m, ws + ar + m, h);            // sa = a_lo + a_hi
   memset(ws + saO + ns, 0, (size_t) (h + 1 - ns) * sizeof(love_limb));   // exactly h+1
   int nt = mag_add(ws + sbO, ws + br, m, ws + br + m, h);
   memset(ws + sbO + nt, 0, (size_t) (h + 1 - nt) * sizeof(love_limb));
   memset(ws + z1O, 0, (size_t) 2 * (h + 1) * sizeof(love_limb));
   J[5] = 1;                                                          // combines when it returns
   love_limb *z1J = jobs + (uintptr_t) top       * KmulJw;            // z1 = sa*sb
   z1J[0] = saO, z1J[1] = sbO, z1J[2] = (love_limb) (h + 1), z1J[3] = z1O, z1J[4] = csr, z1J[5] = 0;
   love_limb *z2J = jobs + (uintptr_t) (top + 1) * KmulJw;            // z2 = a_hi*b_hi -> r[2m..]
   z2J[0] = ar + m, z2J[1] = br + m, z2J[2] = (love_limb) h, z2J[3] = rr + 2 * (uintptr_t) m, z2J[4] = csr, z2J[5] = 0;
   love_limb *z0J = jobs + (uintptr_t) (top + 2) * KmulJw;            // z0 = a_lo*b_lo -> r[0..]
   z0J[0] = ar, z0J[1] = br, z0J[2] = (love_limb) m, z0J[3] = rr, z0J[4] = csr, z0J[5] = 0;
   top += 3; budget -= jn;                                            // pops z0, z2, z1, then this
  } else {                                                // combine
   uintptr_t z1O = sr + 2 * (uintptr_t) (h + 1);
   int z0n = 2 * m;
   while (z0n > 0 && ws[rr + (uintptr_t) z0n - 1] == 0) z0n--;
   int z2n = 2 * h;
   while (z2n > 0 && ws[rr + 2 * (uintptr_t) m + (uintptr_t) z2n - 1] == 0) z2n--;
   int nz1 = 2 * (h + 1);
   while (nz1 > 0 && ws[z1O + (uintptr_t) nz1 - 1] == 0) nz1--;
   nz1 = mag_sub(ws + z1O, ws + z1O, nz1, ws + rr, z0n);                       // z1 -= z0
   while (nz1 > 0 && ws[z1O + (uintptr_t) nz1 - 1] == 0) nz1--;
   nz1 = mag_sub(ws + z1O, ws + z1O, nz1, ws + rr + 2 * (uintptr_t) m, z2n);   // z1 -= z2
   while (nz1 > 0 && ws[z1O + (uintptr_t) nz1 - 1] == 0) nz1--;
   mag_add_off(ws + rr, 2 * jn, ws + z1O, nz1, m);                             // r += z1 * B^m
   budget -= jn; top--; } }
 ws[1] = (love_limb) top;                                   // before any yield
 if (top > 0) { YieldCheck(); love_musttail return Continue(); }
 bool neg = ws[2];
 uintptr_t r_off = ws[3], rn = ws[4];   // done: the product at ws[r_off..r_off+rn)
 Have(Width(struct big) + b2w(((size_t) rn + 1) * sizeof(love_limb)));
 ws = (love_limb*) txt(cask(Sp[0])->str);                    // re-fetch past the Have
 r_off = ws[3], rn = ws[4];
 word ret = Sp[1], res;
 Pack(g);
 res = big_canon(&g->hp, ws + r_off, (int) rn, neg);
 Unpack(g);
 Sp += 1; Sp[0] = res; Ip = cell(ret); love_musttail return Continue(); }

lvm(lvm_bmul_start) {
 // one chunk's product never yields: one-shot. na <= chunk/nb keeps na*nb off int overflow
 word a = Sp[0], b = Sp[1];
 int na = bigp(a) ? big_nlimbs(a) : 2, nb = bigp(b) ? big_nlimbs(b) : 2;
 if (na <= bmul_chunk / nb) LvmResume(g, big_binop, vop_mul)
 if (bigp(a) && bigp(b) && (2 * min(na, nb) >= max(na, nb) || min(na, nb) >= kara_cutoff)) {
  LvmResume(g, kmul_setup) }  // karatsuba, a lopsided pair in pieces of the shorter's width
 LvmResume(g, bmul_setup) }   // short, under the cutoff: chunked schoolbook

static lvm(lvm_bmul) {
 int i = (int) getcharm(Sp[0]);
 struct big *A = big(Sp[3]), *B = big(Sp[4]);
 intptr_t sla = A->slen, slb = B->slen;
 int na = sla < 0 ? -sla : sla, nb = slb < 0 ? -slb : slb;
 if (!na || !nb) {
  word ret = Sp[2]; Sp += 4; Sp[0] = zero; Ip = cell(ret); love_musttail return Continue(); }
 love_limb *la = A->limb, *lb = B->limb, *rl = (love_limb*) txt(cask(Sp[1])->str);
 int end = min(i + max(1, bmul_chunk / nb), na);
 mag_mul_rows(rl, la, i, end, lb, nb);
 i = end;
 Sp[0] = putcharm(i);                               // before any yield or GC
 if (i < na) {
   YieldCheck();
   love_musttail return Continue(); }
 bool neg = (sla < 0) != (slb < 0); word ret;
 Have(Width(struct big) + b2w((size_t) (na + nb) * sizeof(love_limb)));
 ret = Sp[2];
 love_limb *rmag = (love_limb*) txt(cask(Sp[1])->str);  // re-fetch past the Have
 Pack(g);                                          // g->hp, never &Hp: an escaping local blocks the sibcall
 word res = big_canon(&g->hp, rmag, na + nb, neg);
 Unpack(g);
 Sp += 4;
 Sp[0] = res;
 Ip = cell(ret);
 love_musttail return Continue(); }

// a yieldable long division: normalized once into a cask [hdr | vn | un | q], the D loop in
// chunks, j on the stack; the base re-read from Sp[1] at every entry. which: 0 //, 1 %
#define bdiv_chunk (1 << 14)
#define BdivHdr 6           // m, n, shift, which, nega, negb
static union u const bdiv_loop[1] = { { .ap = lvm_bdiv } };

static struct g *bdiv_setup(struct g *g, int which) {
 word a = g->sp[0], b = g->sp[1];
 int mub = bigp(a) ? big_nlimbs(a) : wlimbs, nub = bigp(b) ? big_nlimbs(b) : wlimbs;
 uintptr_t wslimbs = BdivHdr + (uintptr_t) nub + (mub + 1) + (mub - nub + 1),
           sreq = str_width(wslimbs * sizeof(love_limb)),
           breq = Width(struct cask) + Width(struct tag);
 if (!ok(g = have(g, sreq + breq + 3))) return g;
 a = g->sp[0], b = g->sp[1];                          // re-fetch (have may have GC'd)
 love_limb sa[wlimbs], sb[wlimbs]; love_limb const *la, *lb; bool nega, negb;
 int m = load_int_mag(a, sa, &la, &nega), n = load_int_mag(b, sb, &lb, &negb);
 struct str *ws_s = ini_str(str(g->hp), wslimbs * sizeof(love_limb));
 g->hp += sreq;
 love_limb *ws = (love_limb*) txt(ws_s),
         *vn = ws + BdivHdr, *un = vn + n, *q = un + (m + 1);
 int s = limb_clz(lb[n-1]);
 mag_dnorm(un, vn, la, m, lb, n, s);
 for (int i = 0; i < m - n + 1; i++) q[i] = 0;
 ws[0] = (love_limb) m, ws[1] = (love_limb) n, ws[2] = (love_limb) s, ws[3] = (love_limb) which;
 ws[4] = (love_limb) nega, ws[5] = (love_limb) negb;
 union u *k = (union u*) g->hp; g->hp += breq;
 cask(k)->ap = lvm_cask;
 cask(k)->str = ws_s;
 tagthread(k, Width(struct cask));
 union u *ret = g->ip + 1;
 g->sp -= 1;                                          // [j, ws, ret_ip] over [a, b]
 g->sp[0] = putcharm(m - n), g->sp[1] = word(k), g->sp[2] = word(ret);
 g->ip = (union u*) bdiv_loop;
 return g; }

lvm(lvm_bdiv_start) {
 int vop = (int) g->b;
 word a = Sp[0], b = Sp[1];
 int m = bigp(a) ? big_nlimbs(a) : wlimbs, n = bigp(b) ? big_nlimbs(b) : wlimbs;
 // one-shot: |a| < |b|, a single-limb divisor, or a short quotient
 if (m < n || n < 2 || m - n < (int) (bdiv_chunk / (uintptr_t) n)) LvmResume(g, big_binop, vop)
 LvmResume(g, bdiv_setup, vop == vop_rem) }

static lvm(lvm_bdiv) {
 love_limb *ws = (love_limb*) txt(cask(Sp[1])->str);
 int m = (int) ws[0], n = (int) ws[1], s = (int) ws[2], which = (int) ws[3];
 bool nega = ws[4], negb = ws[5];
 love_limb *vn = ws + BdivHdr, *un = vn + n, *q = un + (m + 1);
 int j = (int) getcharm(Sp[0]),
     steps = max(1, (int) (bdiv_chunk / (uintptr_t) n));
 for (int c = 0; c < steps && j >= 0; c++, j--) q[j] = mag_divstep(un + j, vn, n);
 if (j >= 0) { Sp[0] = putcharm(j); YieldCheck(); love_musttail return Continue(); }
 // done. the remainder denormalizes into the dead vn, not in place, so a GC retry of this tail
 // is idempotent; j = -1 first, so the retry skips the loop
 Sp[0] = putcharm(-1);
 int outn = which ? n : (m - n + 1);
 Have(Width(struct big) + b2w((size_t) (outn + 1) * sizeof(love_limb)));
 ws = (love_limb*) txt(cask(Sp[1])->str);                 // re-fetch past the Have
 vn = ws + BdivHdr, un = vn + n, q = un + (m + 1);
 bool rneg = which ? nega : (nega != negb);
 word ret = Sp[2], res;
 Pack(g);
 if (which) mag_ddenorm(vn, un, n, s), res = big_canon(&g->hp, vn, n, rneg);
 else res = big_canon(&g->hp, q, m - n + 1, rneg);
 Unpack(g);
 Sp += 2;
 Sp[0] = res;
 Ip = cell(ret);
 love_musttail return Continue(); }

// a digit in any radix, hex either case
static love_inline love_limb rdigit(char c) {
 return (love_limb) (c <= '9' ? c - '0' : (c | 32) - 'a' + 10); }

// slots of w limbs in x (np, a power of two) joined in pairs, hi r^(chunk w) + lo, until one
// holds the value, each level's power the square of the last. pw, pn, t, kt are scratch
static void mag_join_dec(love_limb *x, int np, love_limb *pw, love_limb *pn, love_limb *t, love_limb *kt,
                         love_limb p0) {
 pw[0] = p0;
 for (int w = 1; w < np; w *= 2) {
  for (int j = 0; j < np; j += 2 * w) {
   love_limb *lo = x + j, *hi = lo + w;
   int nh = w;
   while (nh > 0 && !hi[nh - 1]) nh--;
   if (!nh) continue;                                 // a zero top half: lo is the pair
   mag_mul_kara(t, hi, pw, w, kt);
   mag_add_off(t, 2 * w, lo, w, 0);
   memcpy(lo, t, (size_t) 2 * w * sizeof(love_limb)); }
  if (2 * w < np) { mag_mul_kara(pn, pw, pw, w, kt); love_limb *z = pw; pw = pn, pn = z; } } }

// sp0 a [+-]?<pfx><digits> token -> its value: a power of two radix packs its digits' bits;
// ten lays chunk digits a limb and joins them by halves, or for a short token mul-adds a limb
static struct g *big_read_radix(struct g *g, love_limb radix, int chunk, uintptr_t pfx) {
 struct str *tok = str(g->sp[0]);
 uintptr_t n = tok->len;
 char const *s = tok->bytes;
 bool neg = n && s[0] == '-';
 uintptr_t i = ((n && (s[0] == '-' || s[0] == '+')) ? 1 : 0) + pfx, ndig = n - i;
 int cap = (int) (ndig / (uintptr_t) chunk) + 3;
 bool halves = radix == 10 && cap > 2 * kara_cutoff;
 int np = 1;
 while (halves && np < cap) np *= 2;
 // halves: the slots, a product, two powers and karatsuba's scratch
 uintptr_t work = halves ? (uintptr_t) 9 * np + 1024 : (uintptr_t) cap,
           res_area = Width(struct big) + b2w((size_t) (halves ? np : cap) * sizeof(love_limb));
 if (!ok(g = have(g, res_area + b2w((size_t) work * sizeof(love_limb))))) return g;
 tok = str(g->sp[0]), s = tok->bytes;            // re-fetch post-GC
 love_limb *mag = (love_limb*) (g->hp + res_area);
 int m = 0;
 if (radix == 16 || radix == 8) {                 // from the last digit up, lg bits each
  int lg = radix == 16 ? 4 : 3, nb = 0; love_limb acc = 0;
  for (uintptr_t k = n; k > i; k--) {
   love_limb d = rdigit(s[k - 1]);
   acc |= d << nb, nb += lg;
   if (nb >= limb_bits) mag[m++] = acc, nb -= limb_bits, acc = nb ? d >> (lg - nb) : 0; }
  if (nb) mag[m++] = acc; }
 else if (halves) {                               // slot j: the chunk ending j chunks from the last digit
  love_limb p0 = 1;
  for (int k = 0; k < chunk; k++) p0 *= radix;
  memset(mag, 0, (size_t) np * sizeof(love_limb));
  for (uintptr_t e = n, j = 0; e > i; j++) {
   uintptr_t b = e - i > (uintptr_t) chunk ? e - (uintptr_t) chunk : i;
   love_limb acc = 0;
   for (uintptr_t k = b; k < e; k++) acc = acc * radix + rdigit(s[k]);
   mag[j] = acc, e = b; }
  love_limb *pw = mag + np, *pn = pw + np, *t = pn + np, *kt = t + 2 * np;
  mag_join_dec(mag, np, pw, pn, t, kt, p0);
  m = np; }
 else while (i < n) {
  love_limb acc = 0, pw = 1; int k = 0;
  for (; i < n && k < chunk; i++, k++) acc = acc * radix + rdigit(s[i]), pw *= radix;
  m = mag_mul_add_small(mag, m, pw, acc); }
 g->sp[0] = big_canon(&g->hp, mag, m, neg);
 return g; }
struct g *big_read_dec(struct g *g) { return big_read_radix(g, 10, limb_dec_chunk, 0); }
struct g *big_read_hex(struct g *g) { return big_read_radix(g, 16, limb_hex_chunk, 2); }
struct g *big_read_oct(struct g *g) { return big_read_radix(g,  8, limb_oct_chunk, 1); }
