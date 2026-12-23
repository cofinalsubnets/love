// num.c -- the numeric tower over every shape: the generic ops, the elementwise and
// broadcasting lanes, reductions, math and the complex lane; bignums are big.c
#include "love.h"
#define limb_clz(x) (__builtin_clzll((unsigned long long) (x)) - (8 * (int) sizeof(unsigned long long) - limb_bits))  // of a nonzero limb
// bitwise ops only on machine-word cells (spec.l's width law), else the zero point
#define vop_bitp(op) ((op) >= vop_band && (op) <= vop_bsr)
static love_inline flo_t net_flo(flo_t v) { return v != v ? 0 : v; }
static love_noinline bool vquot_needs_float(int op, word a, word b);
static love_noinline void
 vbin_fill(struct tray *r, word a, word b, int op, bool fdom),
 vmap1_fill(struct tray *r, struct tray *a, flo_t (*fn)(flo_t)),
 vmap2_fill(struct tray *r, word a, word b, flo_t (*fn)(flo_t, flo_t));
static intptr_t
 vcmp_sign(int op, int s),
 vop_int(int op, intptr_t a, intptr_t b);
static lvm_t lvm_aextreme;
static uintptr_t bdim(uintptr_t da, uintptr_t db);

// --- the generic ops: the + and * lanes, bitwise, math, rng, obin and the complex lane
static love_inline flo_t love_tan(flo_t x) { return love_sin(x) / love_cos(x); }
static love_inline flo_t love_atan(flo_t x) { return love_atan2(x, (flo_t) 1); }
#define avm_div(op, c_op) lvm(lvm_##op) { \
 word a = Sp[0], b = Sp[1]; \
 if (charmp(a) && charmp(b)) { \
  intptr_t av = getcharm(a), bv = getcharm(b); \
  if (bv != 0 && !(av == INTPTR_MIN && bv == -1)) { \
   intptr_t t = av c_op bv; \
   if (t >= mincharm && t <= maxcharm) \
    love_musttail return Push(putcharm(t)); } } \
 avm_unit(a, b); \
 love_musttail return Ap(lvm_##op##n, g); }
#define bit_slow(n, c_op, vop) lvm(lvm_##n##_slow) {          \
 word a = Sp[0], b = Sp[1], _res;                                     \
 if (!intp(a) || !intp(b)) love_musttail return Push(ZeroPoint);        \
 if (bigp(a) || bigp(b)) { Pack(g); g = big_bitop(g, vop);         \
  if (!ok(g)) love_musttail return Ap(_lvm_raise, g);                \
  Unpack(g); love_musttail return Continue(); }                                      \
 Have(box_req);                                                       \
 emit_int(_res, toint(a) c_op toint(b));                                    \
 love_musttail return Push(_res); }
#define mvm1(n) lvm(lvm_##n) { g->b = (word) (uintptr_t) (love_##n); love_musttail return Ap(lvm_math1, g); }
#define m1(_) _(sin) _(cos) _(tan) _(atan) _(asin) _(acos)   // the real-only unaries
// rng state: a rank-1 tray of four 8-byte limbs, moved by memcpy (tray_put_int truncates on 32-bit)
#define rng_state_len 4
#define rng_payload_bytes (rng_state_len * 8)
#define rng_tray_bytes (sizeof(struct tray) + sizeof(uintptr_t) + rng_payload_bytes)
#define rng_tray_req (b2w(rng_tray_bytes))
// whichever element kind is 8 bytes wide, so love_tray_bytes sees the full payload
#define rng_vt (Bytes == 4 ? love_C : love_Z)
static love_inline flo_t twin_mod(word x) {   // |z|
 flo_t re = twin_re(x), im = twin_im(x);
 return love_sqrt(re * re + im * im); }
static lvm_t lvm_band_slow, lvm_bor_slow, lvm_bxor_slow, lvm_mul_cart, lvm_mul_rep;

// `*` repeat lane: sequence * n is n copies joined; an inexact count or one under 0 answers (),
// which composes since those classes are closed under *
static lvm(lvm_mul_rep) {
 word a = Sp[0], b = Sp[1];
 bool aseq = strp(a) || chainp(a);
 word seq = aseq ? a : b, cnt = aseq ? b : a;
 if ((!strp(seq) && !chainp(seq)) || (!charmp(cnt) && !bigp(cnt)))
  love_musttail return Push(ZeroPoint);
 uintptr_t n;
 if (charmp(cnt)) {
   intptr_t v = getcharm(cnt);
   if (v < 0) love_musttail return Push(ZeroPoint);
   n = (uintptr_t) v; }
 else n = (uintptr_t) maxcharm;                      // a big: refused below
 // refused here, as Hp + n in Have() can wrap and read as room
 if (n > words_max) love_musttail return Push(ZeroPoint);
 if (chainp(seq)) {
  if (!n) love_musttail return Push(ZeroPoint);
  uintptr_t m = llen(seq), total = mulsat(m, n);
  if (total > words_max / Width(struct chain)) love_musttail return Push(ZeroPoint);
  Have(total * Width(struct chain));
  seq = chainp(Sp[0]) ? Sp[0] : Sp[1];                // re-read post-GC
  struct chain *base = two(Hp), *w = base;
  Hp += total * Width(struct chain);
  for (uintptr_t i = 0; i < n; i++)
   for (word l = seq; chainp(l); l = B(l), w++) ini_chain(w, A(l), word(w + 1));
  (w - 1)->b = ZeroPoint;
  love_musttail return Push(word(base)); }
 struct str *src = str(seq);
 uintptr_t sl = src->len, total = mulsat(sl, n);
 if (!total) love_musttail return Push(EmptyString);
 if (total > words_max) love_musttail return Push(ZeroPoint);   // no heap holds it
 uintptr_t req = str_width(total);
 Have(req);
 src = str(strp(Sp[0]) ? Sp[0] : Sp[1]);             // re-read post-GC
 struct str *z = ini_str(str(Hp), total);
 Hp += req;
 for (uintptr_t i = 0; i < n; i++) memcpy(txt(z) + i * sl, txt(src), sl);
 *++Sp = word(z);
 Ip++; love_musttail return Continue(); }

// `*` cartesian lane: chain * chain, the outer loop over the left so right-distributivity holds
static lvm(lvm_mul_cart) {
 word a = Sp[0], b = Sp[1];
 if (!chainp(a) || !chainp(b)) love_musttail return Push(ZeroPoint);
 uintptr_t m = llen(a), n = llen(b), pairs = mulsat(m, n);
 if (!pairs) love_musttail return Push(ZeroPoint);
 if (pairs > words_max / (3 * Width(struct chain))) love_musttail return Push(ZeroPoint);
 Have(3 * pairs * Width(struct chain));
 a = Sp[0], b = Sp[1];                                               // re-read post-GC
 struct chain *spine = (struct chain*) Hp, *pc = spine + pairs;
 Hp += 3 * pairs * Width(struct chain);
 uintptr_t idx = 0;
 for (word la = a; chainp(la); la = B(la)) {
  word av = A(la);
  for (word lb = b; chainp(lb); lb = B(lb), idx++) {
   struct chain *p0 = pc + 2 * idx, *p1 = p0 + 1;
   ini_chain(p1, A(lb), ZeroPoint);                                  // (bj)
   ini_chain(p0, av, word(p1));                                      // (ai bj)
   ini_chain(spine + idx, word(p0), idx + 1 < pairs ? word(spine + idx + 1) : ZeroPoint); } }
 love_musttail return Push(word(spine)); }

// the + and * dispatch matrices, generated from mx.l with the uu model uumx.l: edit mx.l, not mx.h
#include "mx.h"

// any value -> the kind it dispatches as; a tray dispatches by element tier
enum q kind(word x) {
 if (charmp(x)) return KCharm;
 if (!datp(x)) return KHot;
 enum d r = typ(x);
 if (r == DTray) return (enum q) (KTrayZ + tray(x)->type);
 return kind_of_d[r]; }

lvm(lvm_add) {
 word a = Sp[0], b = Sp[1]; intptr_t t;
 if (charmp(a) && charmp(b)
     && !__builtin_add_overflow((intptr_t) getcharm(a), (intptr_t) getcharm(b), &t)
     && t >= mincharm && t <= maxcharm)
  love_musttail return Push(putcharm(t));
 // a point is the identity, two join to the greater: mirrors lvm_bin_unit exactly
 if (nomp(a)) love_musttail return Push(nomp(b) && love_mint_cmp(g, a, b) > 0 ? a : b);
 if (nomp(b)) love_musttail return Push(a);
 love_musttail return Ap(add_mx[kind(a)][kind(b)], g); }

lvm(lvm_mul) {
 word a = Sp[0], b = Sp[1];
 if (charmp(a) && charmp(b)) { intptr_t t;
  if (!__builtin_mul_overflow((intptr_t) getcharm(a), (intptr_t) getcharm(b), &t)
      && t >= mincharm && t <= maxcharm)
   love_musttail return Push(putcharm(t)); }
 // a point annihilates, as the matrix's lvm_0 does
 if (nomp(a) || nomp(b)) love_musttail return Push(ZeroPoint);
 love_musttail return Ap(mul_mx[kind(a)][kind(b)], g); }

avm_div(fquot, /)
avm_div(rem, %)
// `/` stays exact only when b divides a; the INT_MIN/-1 guard precedes the UB `%`
lvm(lvm_quot) {
 word a = Sp[0], b = Sp[1];
 if (charmp(a) && charmp(b)) {
  intptr_t av = getcharm(a), bv = getcharm(b);
  if (bv != 0 && !(av == INTPTR_MIN && bv == -1) && av % bv == 0) {
   intptr_t t = av / bv;
   if (t >= mincharm && t <= maxcharm) love_musttail return Push(putcharm(t)); } }
 avm_unit(a, b);
 if (coinp(a) || coinp(b)) love_musttail return Ap(lvm_quot_coin, g);   // the die's div method, slot 8
 love_musttail return Ap(lvm_quotn, g); }

// bitwise and/or/xor: two odds stay odd under & and |, ^ clears the tag. integers only
bit_slow(band, &, vop_band) bit_slow(bor, |, vop_bor) bit_slow(bxor, ^, vop_bxor)

lvm(lvm_band) { word a = Sp[0], b = Sp[1];
 if (charmp(a) && charmp(b)) love_musttail return Push((a & b) | 1);
 avm_unit(a, b);
 if (trayp(a) || trayp(b)) { g->b = (word) (vop_band); love_musttail return Ap(lvm_vbin, g); }
 love_musttail return Ap(lvm_band_slow, g); }

lvm(lvm_bor) { word a = Sp[0], b = Sp[1];
 if (charmp(a) && charmp(b)) love_musttail return Push((a | b) | 1);
 avm_unit(a, b);
 if (trayp(a) || trayp(b)) { g->b = (word) (vop_bor); love_musttail return Ap(lvm_vbin, g); }
 love_musttail return Ap(lvm_bor_slow, g); }

lvm(lvm_bxor) { word a = Sp[0], b = Sp[1];
 if (charmp(a) && charmp(b)) love_musttail return Push((a ^ b) | 1);
 avm_unit(a, b);
 if (trayp(a) || trayp(b)) { g->b = (word) (vop_bxor); love_musttail return Ap(lvm_vbin, g); }
 love_musttail return Ap(lvm_bxor_slow, g); }

// >> : a floor shift; a big, a negative count or one past the width takes the slow lane
lvm(lvm_bsr) {
 word a = Sp[0], b = Sp[1];
 if (charmp(a) && charmp(b)) {
  intptr_t k = getcharm(b);
  if (k >= 0 && k < Bits)
   love_musttail return Push(putcharm(getcharm(a) >> k)); }
 avm_unit(a, b);
 if (trayp(a) || trayp(b)) {
  g->b = (word) (vop_bsr);
  love_musttail return Ap(lvm_vbin, g); }
 if (!intp(a) || !intp(b))
  love_musttail return Push(ZeroPoint);
 LvmResume(g, big_shift, vop_bsr) }

// << : x * 2^k, promoting; the word lane only where shifting back gives x again
lvm(lvm_bsl) { word a = Sp[0], b = Sp[1], _res;
 avm_unit(a, b);
 if (trayp(a) || trayp(b)) { g->b = (word) (vop_bsl); love_musttail return Ap(lvm_vbin, g); }
 if (!intp(a) || !intp(b)) love_musttail return Push(ZeroPoint);
 if (charmp(a) && charmp(b)) { intptr_t x = getcharm(a), k = getcharm(b);
  if (k >= 0 && k < Bits) { intptr_t r = (intptr_t) ((uintptr_t) x << k);
   if ((r >> k) == x) { Have(box_req); emit_int(_res, r); love_musttail return Push(_res); } } }
 LvmResume(g, big_shift, vop_bsl) }

op(lvm_charmp, 1, oddp(Sp[0]) ? putcharm(1) : zero)
// (nil? x): ($ x <= 0), asked as ? and aall do (leaf_nilp)
lvm(lvm_nilp) {
 if (__builtin_expect(!leafp(Sp[0]), 0)) love_musttail return Ap(lvm_measure, g);
 Sp[0] = leaf_nilp(Sp[0]) ? putcharm(1) : zero; Ip += 1; love_musttail return Continue(); }

static lvm(lvm_math1) {
 flo1 fn = (flo1) (uintptr_t) g->b;
 word a = Sp[0];
 if (trayp(a)) {                               // a twin tray is undefined
  if (tray(a)->type == love_C) love_musttail return Answer(ZeroPoint);
  g->b = (word) (uintptr_t) (fn); love_musttail return Ap(lvm_vmap1, g); }
 if (!isnum(a)) love_musttail return Answer(ZeroPoint);
 flo_t ad = toflo(a), rd = fn(ad);
 Have(gem_req);
 Sp[0] = mk_gem(&Hp, rd); love_musttail return Next(1); }

static lvm(lvm_math2) {
 flo2 fn = (flo2) (uintptr_t) g->b;
 word a = Sp[0], b = Sp[1];
 if (trayp(a) || trayp(b)) {
  if ((trayp(a) && tray(a)->type == love_C) || (trayp(b) && tray(b)->type == love_C))
   love_musttail return Push(ZeroPoint);
  g->b = (word) (uintptr_t) (fn); love_musttail return Ap(lvm_vmap2, g); }
 if (!isnum(a) || !isnum(b)) love_musttail return Push(ZeroPoint);
 flo_t ad = toflo(a), bd = toflo(b), rd = fn(ad, bd);
 Have(gem_req);
 *++Sp = mk_gem(&Hp, rd); love_musttail return Next(1); }


m1(mvm1)
lvm(lvm_atan2) { g->b = (word) (uintptr_t) (love_atan2); love_musttail return Ap(lvm_math2, g); }

// (log x): a negative real or a complex widens to the principal value; a tray stays float
lvm(lvm_log) {
 word a = Sp[0];
 flo_t m, th;
 if (twinp(a)) m = love_log(twin_mod(a)), th = love_atan2(twin_im(a), twin_re(a));
 else if (isnum(a) && toflo(a) < 0) { flo_t ad = toflo(a);
  m = love_log(-ad), th = love_atan2(0, ad); }
 else { g->b = (word) (uintptr_t) (love_log); love_musttail return Ap(lvm_math1, g); }
 Have(twin_req);
 Sp[0] = mk_twin(&Hp, m, th); love_musttail return Next(1); }

op11(lvm_gemp, gemp(Sp[0]) ? putcharm(1) : zero)

// rng: xoshiro256++ seeded by SplitMix64, not a CSPRNG. C holds no state: turn/turnf copy
// the state and answer (value . new-state)

static uint64_t rotl64(uint64_t x, int k) {
 return (x << k) | (x >> (64 - k)); }

// the scratch lives in these noinline helpers: a &s in an ap defeats the sibcall
static love_noinline uint64_t rng_step(void *payload) {
 uint64_t s[4];
 memcpy(s, payload, sizeof s);
 uint64_t const result = rotl64(s[0] + s[3], 23) + s[0], t = s[1] << 17;
 s[2] ^= s[0]; s[3] ^= s[1]; s[1] ^= s[2]; s[0] ^= s[3];
 s[2] ^= t; s[3] = rotl64(s[3], 45);
 memcpy(payload, s, sizeof s);
 return result; }

// SplitMix64; the all-zero state is xoshiro's fixed point
static love_noinline void rng_seed_into(void *payload, uint64_t seed) {
 uint64_t s[4], x = seed;
 for (int i = 0; i < rng_state_len; i++) {
  uint64_t z = (x += (uint64_t) 0x9e3779b97f4a7c15);
  z = (z ^ (z >> 30)) * (uint64_t) 0xbf58476d1ce4e5b9;
  z = (z ^ (z >> 27)) * (uint64_t) 0x94d049bb133111eb;
  s[i] = z ^ (z >> 31); }
 if (!(s[0] | s[1] | s[2] | s[3])) s[0] = 1;
 memcpy(payload, s, sizeof s); }

static flo_t u64_to_unit(uint64_t u) {
#if Bits >= 64
 return (flo_t) (u >> 11) * (flo_t) 0x1.0p-53;
#else
 return (flo_t) (uint32_t) (u >> 40) * (flo_t) 0x1.0p-24f;
#endif
}

// no &local, so an inlining caller keeps its tail call
static void rng_seed(struct tray *v, uint64_t seed) {
 ini_tray(v, rng_vt, 1);
 v->shape[0] = rng_state_len;
 rng_seed_into(tray_data(v), seed); }

static bool rng_state_p(word x) {
 return packp(x) && tray(x)->rank == 1 && tray(x)->type == rng_vt
        && tray(x)->shape[0] == rng_state_len; }

// caller holds Have(rng_tray_req)
static struct tray *rng_copy(word **hp, struct tray *src) {
 struct tray *v = (struct tray*) *hp;
 *hp += rng_tray_req;
 ini_tray(v, rng_vt, 1);
 v->shape[0] = rng_state_len;
 memcpy(tray_data(v), tray_data(src), rng_payload_bytes);
 return v; }

// out of line, so limb[] never forces a frame in lvm_turn (make vmret)
static love_noinline word rng_canon(struct g *g, uint64_t r) {
 love_limb limb[64 / limb_bits]; int nl = 0;
 for (int i = 0; (size_t) i * limb_bits < 64; i++) limb[i] = (love_limb) (r >> (i * limb_bits)), nl = i + 1;
 return big_canon(&g->hp, limb, nl, false); }

// (wheel n): a fresh state seeded from n, a non-fixnum from 0
lvm(lvm_wheel) {
 word n = Sp[0];
 uint64_t seed = charmp(n) ? (uint64_t) (intptr_t) getcharm(n) : 0;
 Have(rng_tray_req);
 struct tray *v = (struct tray*) Hp; Hp += rng_tray_req;
 rng_seed(v, seed);
 love_musttail return Answer(word(v)); }

// (turn st): (value . st'), value a fixed 62 bits so a seed answers alike on every target
#define rng_draw_mask (((uint64_t) 1 << 62) - 1)              // 62 bits = 64-bit maxcharm
#define rng_draw_req  (Width(struct big) + b2w((64 / limb_bits) * sizeof(love_limb)))
lvm(lvm_turn) {
 word st = Sp[0];
 if (!rng_state_p(st)) love_musttail return Answer(ZeroPoint);
 Have(rng_tray_req + rng_draw_req + Width(struct chain));
 st = Sp[0];
 struct tray *v = rng_copy(&Hp, tray(st));
 uint64_t r = rng_step(tray_data(v)) & rng_draw_mask;
 Pack(g);
 word val = rng_canon(g, r);
 Unpack(g);
 struct chain *p = (struct chain*) Hp; Hp += Width(struct chain);
 ini_chain(p, val, word(v));
 love_musttail return Answer(word(p)); }

// (turnf st): (float in [0,1) . st')
lvm(lvm_turnf) {
 word st = Sp[0], _res;
 if (!rng_state_p(st)) love_musttail return Answer(ZeroPoint);
 Have(rng_tray_req + box_req + Width(struct chain));
 st = Sp[0];
 struct tray *v = rng_copy(&Hp, tray(st));
 uint64_t r = rng_step(tray_data(v));
 flo_t u = u64_to_unit(r);
 emit_gem(_res, u);
 struct chain *p = (struct chain*) Hp; Hp += Width(struct chain);
 ini_chain(p, _res, word(v));
 love_musttail return Answer(word(p)); }

// obin, the object-tray elementwise lane: every cell through the promoting scalar ops, so it
// is exact where the typed lanes wrap. it allocates, so it runs packed and re-fetches

// one element op, allocating via *fp; zero for a non-numeric or complex operand
static word obin_elem(struct g **fp, int op, word a, word b) {
 if (op == vop_eq) {
  int r = eq_value(*fp, a, b);
  if (r < 0) return core_of(*fp)->scare = (intptr_t) (*fp)->b, *fp = encode(*fp, status_scare), zero;
  return r > 0 ? putcharm(1) : zero; }
 if (op >= vop_lt) {
  if (!isnum(a) || !isnum(b)) return zero;       // a twin is unordered
  int const c = gemp(a) || gemp(b) ? numf_cmp(a, b) : 0;
  intptr_t t = (gemp(a) || gemp(b)) ? c != 2 && vcmp_int(op, c, 0)
             : (bigp(a) || bigp(b)) ? vcmp_int(op, big_cmp(a, b), 0)
                                    : vcmp_int(op, toint(a), toint(b));
  return t ? putcharm(1) : zero; }
 if (!isnum(a) || !isnum(b)) return zero;
 struct g *g = *fp;
 if (gemp(a) || gemp(b) || (op == vop_fquot && b == putcharm(0))) {   // a float, or `// 0` as the scalar answers
  flo_t r = vop_flo(op, toflo(a), toflo(b));  // read before the have, which moves a float box
  if (!ok(g = have(g, gem_req))) return *fp = g, zero;
  *fp = g;
  return mk_gem(&g->hp, r); }
 if (!bigp(a) && !bigp(b)) {
  intptr_t av = toint(a), bv = toint(b), t; bool of;
  switch (op) {
   case vop_fquot:                                        // `/` is the hook's (lvm_obin)
                  of = (av == INTPTR_MIN && bv == -1); t = of ? 0 : av / bv; break;
   case vop_rem:  if (bv == 0) return a;                     // a % 0 = a
                  of = (av == INTPTR_MIN && bv == -1); t = of ? 0 : av % bv; break;
   case vop_sub:  of = __builtin_sub_overflow(av, bv, &t); break;
   case vop_mul:  of = __builtin_mul_overflow(av, bv, &t); break;
   case vop_max:  of = false; t = av > bv ? av : bv; break;
   case vop_min:  of = false; t = av < bv ? av : bv; break;
   default:       of = __builtin_add_overflow(av, bv, &t); break; }   // vop_add
  if (!of) {
   if (t >= mincharm && t <= maxcharm) return putcharm(t);
   if (!ok(g = have(g, wbig_req))) return *fp = g, zero;
   *fp = g;
   return mk_wbig(&g->hp, t); } }
 if (op == vop_rem && b == putcharm(0)) return a;   // a big divides by no limbs
 if (op == vop_max || op == vop_min) {
  intptr_t c = big_cmp(a, b);
  return (op == vop_max ? c >= 0 : c <= 0) ? a : b; }
 // big_binop pops one and advances ip: restore ip, pop the result
 if (!ok(g = push(g, 2, a, b))) return *fp = g, zero;
 union u *ip0 = g->ip;
 avec(g, ip0, g = big_binop(g, op));
 if (!ok(g)) return *fp = g, zero;
 g->ip = ip0;
 word r = g->sp[0]; g->sp++;
 return *fp = g, r; }

// widen the numeric tray at g->sp[slot] to a love_O copy, re-fetching after every box
static struct g *tray_to_obj(struct g *g, int slot) {
 struct tray *src = tray(g->sp[slot]);
 uintptr_t R = src->rank, n = tray_nelem(src);
 uintptr_t bytes = tray_bytes(love_O, R, n);
 if (!ok(g = have(g, b2w(bytes)))) return g;
 src = tray(g->sp[slot]);
 struct tray *dst = (struct tray*) g->hp; g->hp += b2w(bytes);
 ini_tray(dst, love_O, R);
 for (uintptr_t i = 0; i < R; i++) dst->shape[i] = src->shape[i];
 for (uintptr_t i = 0; i < n; i++) tray_put_obj(dst, i, zero);   // the gc may see it
 if (!ok(g = push(g, 1, word(dst)))) return g;             // sp[0]=dst, src now at slot+1
 for (uintptr_t i = 0; i < n; i++) {
  struct tray *s = tray(g->sp[slot + 1]);
  word v;
  if (s->type >= love_R) {
   flo_t e = tray_get_flo(s, i);
   if (!ok(g = have(g, gem_req))) return g;
   v = mk_gem(&g->hp, e); }
  else {
   intptr_t e = tray_get_int(s, i);
   if (e >= mincharm && e <= maxcharm) v = putcharm(e);
   else { if (!ok(g = have(g, wbig_req))) return g;
    v = mk_wbig(&g->hp, e); } }
  tray_put_obj(tray(g->sp[0]), i, v);
  gen_wb(g, g->sp[0], v); }                                    // see obin_run
 word d = g->sp[0]; g->sp++; g->sp[slot] = d;
 return g; }

// lvm_obin's packed body: at least one operand a love_O tray
static struct g *obin_run(struct g *g, int op) {
 word a = g->sp[0], b = g->sp[1];
 bool atray = trayp(a), btray = trayp(b);
 if (atray && tray(a)->type != love_O) { if (!ok(g = tray_to_obj(g, 0))) return g; }
 if (btray && tray(g->sp[1])->type != love_O) { if (!ok(g = tray_to_obj(g, 1))) return g; }   // b may have moved
 a = g->sp[0], b = g->sp[1], atray = trayp(a), btray = trayp(b);
 uintptr_t R, n = bshape(a, b, &R), shp[maxrank];
 if (n == (uintptr_t) -1) {                                    // non-conforming: as the numeric trays
  g->sp[1] = op == vop_eq ? zero : ZeroPoint, g->sp++, g->ip = (union u*) g->ip + 1; return g; }
 bshape_put(shp, R, a, b);
 uintptr_t bytes = tray_bytes(love_O, R, n);
 if (!ok(g = have(g, b2w(bytes)))) return g;
 struct tray *r = (struct tray*) g->hp; g->hp += b2w(bytes);
 ini_tray(r, love_O, R);
 for (uintptr_t k = 0; k < R; k++) r->shape[k] = shp[k];
 for (uintptr_t p = 0; p < n; p++) tray_put_obj(r, p, zero);     // before any gc
 if (!ok(g = push(g, 1, word(r)))) return g;               // sp: [0]=r [1]=a [2]=b
 struct bcast w; bc_open(&w, atray ? tray(g->sp[1]) : 0, btray ? tray(g->sp[2]) : 0, R, shp);
 for (uintptr_t p = 0; p < n; p++, bc_step(&w)) {
  intptr_t oa = w.oa, ob = w.ob;
  word ae = atray ? tray_get_obj(tray(g->sp[1]), oa) : g->sp[1],   // scalar operand re-read each step
       be = btray ? tray_get_obj(tray(g->sp[2]), ob) : g->sp[2],
       res = obin_elem(&g, op, ae, be);
  if (!ok(g)) return g;
  tray_put_obj(tray(g->sp[0]), p, res);
  gen_wb(g, g->sp[0], res); }                                  // a minor mid-loop may tenure r
 g->sp[2] = g->sp[0], g->sp += 2, g->ip += 1;
 return g; }

// the C lane takes plain numbers; anything else, and `/`, goes whole to hook_obin
static bool obj_plain(word x) {
 if (!trayp(x)) return isnum(x);                     // a coin or a twin against the tray
 if (tray(x)->type != love_O) return true;
 struct tray *v = tray(x);
 for (uintptr_t i = 0, n = tray_nelem(v); i < n; i++) if (!isnum(tray_get_obj(v, i))) return false;
 return true; }

// hook_obin's frame [k hook as bs sh ret]: the cells as C broadcasts them in two lists, the
// shape in a third. the caller checked they conform
static struct g *obin_frame(struct g *g, int op) {
 if (!ok(g = push(g, 4, zero, zero, zero, zero))) return g;   // operands now at sp[4], sp[5]
 if (trayp(g->sp[4]) && tray(g->sp[4])->type != love_O && !ok(g = tray_to_obj(g, 4))) return g;
 if (trayp(g->sp[5]) && tray(g->sp[5])->type != love_O && !ok(g = tray_to_obj(g, 5))) return g;
 uintptr_t R, n = bshape(g->sp[4], g->sp[5], &R), shp[maxrank];
 if (!ok(g = have(g, (2 * n + R) * chain_req))) return g;
 word a = g->sp[4], b = g->sp[5];
 bool atray = trayp(a), btray = trayp(b);
 bshape_put(shp, R, a, b);
 struct chain *as = (struct chain*) g->hp, *bs = as + n, *sh = bs + n;
 g->hp += (2 * n + R) * chain_req;
 struct bcast w; bc_open(&w, atray ? tray(a) : 0, btray ? tray(b) : 0, R, shp);
 for (uintptr_t p = 0; p < n; p++, bc_step(&w)) {
  ini_chain(as + p, atray ? tray_get_obj(tray(a), w.oa) : a, p + 1 < n ? word(as + p + 1) : ZeroPoint);
  ini_chain(bs + p, btray ? tray_get_obj(tray(b), w.ob) : b, p + 1 < n ? word(bs + p + 1) : ZeroPoint); }
 for (uintptr_t k = 0; k < R; k++) ini_chain(sh + k, putcharm(shp[k]), k + 1 < R ? word(sh + k + 1) : ZeroPoint);
 g->sp[0] = putcharm(op), g->sp[1] = hot_hook(g->hook[hook_obin]);
 g->sp[2] = n ? word(as) : ZeroPoint, g->sp[3] = n ? word(bs) : ZeroPoint;
 g->sp[4] = R ? word(sh) : ZeroPoint, g->sp[5] = word(g->ip + 1);
 return g; }

lvm(lvm_obin) {
 int op = (int) g->b;
 if (op == vop_eq || (op != vop_quot && obj_plain(Sp[0]) && obj_plain(Sp[1]))) LvmResume(g, obin_run, op)
 uintptr_t R;
 if (bshape(Sp[0], Sp[1], &R) == (uintptr_t) -1) { Sp[1] = ZeroPoint; love_musttail return Nextp(1, 1); }   // as obin_run
 LvmPack(g, obin_frame, op);
 Unpack(g);
 Ip = (union u*) obin_drive;
 love_musttail return Continue(); }

// love_O reduction (kind: 0 sum, 1 prod, 2 max, 3 min) of g->sp[0]
struct g *ored(struct g *g, int kind) {
 struct tray *v = tray(g->sp[0]);
 uintptr_t n = 1; for (uintptr_t i = 0; i < v->rank; i++) n *= v->shape[i];
 if (kind >= 2) {                                              // no alloc
  if (!n) { g->sp[0] = zero, g->ip = (union u*) g->ip + 1; return g; }
  word acc = tray_get_obj(tray(g->sp[0]), 0);
  int cop = kind == 2 ? vop_gt : vop_lt;
  for (uintptr_t i = 1; i < n; i++) {
   word e = tray_get_obj(tray(g->sp[0]), i);
   if (obin_elem(&g, cop, e, acc) == putcharm(1)) acc = e; }
  g->sp[0] = acc, g->ip = (union u*) g->ip + 1; return g; }
 word init = kind == 0 ? putcharm(0) : putcharm(1);
 int aop = kind == 0 ? vop_add : vop_mul;
 if (!ok(g = push(g, 1, init))) return g;                 // sp[0]=acc, sp[1]=array
 for (uintptr_t i = 0; i < n; i++) {
  struct tray *t = tray(g->sp[1]); word e;
  if (t->type == love_O) e = tray_get_obj(t, i);
  else {                                                     // an int tray's product past the word
   intptr_t z = ((intptr_t*) tray_data(t))[i];
   if (z >= mincharm && z <= maxcharm) e = putcharm(z);
   else { if (!ok(g = have(g, wbig_req))) return g; e = mk_wbig(&g->hp, z); } }
  word acc = obin_elem(&g, aop, g->sp[0], e);
  if (!ok(g)) return g;
  g->sp[0] = acc; }
 word result = g->sp[0]; g->sp++, g->sp[0] = result;
 g->ip = (union u*) g->ip + 1;
 return g; }

// caller guarantees twinp or isnum
static void twin_parts(word x, flo_t *re, flo_t *im) {
 if (twinp(x)) *re = twin_re(x), *im = twin_im(x);
 else *re = toflo(x), *im = 0; }

// the one set of complex formulas, for twin_fill and cbin_fill
static void twin_op(int vop, flo_t ar, flo_t ai, flo_t br, flo_t bi,
                             flo_t *re, flo_t *im) {
 switch (vop) {
  case vop_sub: *re = ar - br; *im = ai - bi; break;
  case vop_mul: *re = ar * br - ai * bi; *im = ar * bi + ai * br; break;
  case vop_quot: { flo_t d = br * br + bi * bi;
   *re = (ar * br + ai * bi) / d; *im = (ai * br - ar * bi) / d; break; }
  case vop_max: case vop_min: {                       // the (re, im) order the comparisons keep
   int c = ar < br ? -1 : ar > br ? 1 : ai < bi ? -1 : ai > bi ? 1 : 0;
   bool pa = vop == vop_max ? c >= 0 : c <= 0;
   *re = pa ? ar : br; *im = pa ? ai : bi; break; }
  default: *re = ar + br; *im = ai + bi; } }          // vop_add

// v filled, or () for a NaN part, as mk_twin
static love_inline word twin_done(struct twin *v, flo_t re, flo_t im) {
 twin_set(v, re, im);
 return re != re || im != im ? ZeroPoint : word(v); }

// the &-taking lives here, for the wrapper's tail call
static love_noinline word twin_fill(struct twin *v, word a, word b, int vop) {
 flo_t ar, ai, br, bi, re, im;
 twin_parts(a, &ar, &ai); twin_parts(b, &br, &bi);
 twin_op(vop, ar, ai, br, bi, &re, &im);
 return twin_done(v, re, im); }

// the complex lane: a real promotes to (r, 0); % is undefined
lvm(lvm_twin_bin) {
 int vop = (int) g->b;
 word a = Sp[0], b = Sp[1];
 if (!(twinp(a) || isnum(a)) || !(twinp(b) || isnum(b)) || vop > vop_quot)
  love_musttail return Push(ZeroPoint);
 Have(twin_req);
 struct twin *v = (struct twin*) Hp; v->ap = lvm_twinbox; Hp += twin_req;
 love_musttail return Push(twin_fill(v, a, b, vop)); }

// lvm_vbin's complex twin (love_C), a real element promoting to (v, 0)
static void cbin_part(bool istray, struct tray *v, flo_t sre, flo_t sim,
                               uintptr_t o, flo_t *re, flo_t *im) {
 if (!istray) { *re = sre; *im = sim; return; }
 if (v->type == love_C) { flo_t *fp = tray_data(v); *re = fp[2*o]; *im = fp[2*o+1]; }
 else { *re = tray_get_flo(v, o); *im = 0; } }

static love_noinline void cbin_fill(struct tray *r, word a, word b, int op, bool cmp) {
 uintptr_t R = r->rank, n = tray_nelem(r);
 bool atray = trayp(a), btray = trayp(b);
 struct tray *va = atray ? tray(a) : 0, *vb = btray ? tray(b) : 0;
 struct bcast w; bc_open(&w, va, vb, R, r->shape);
 flo_t sar = 0, sai = 0, sbr = 0, sbi = 0;
 if (!atray) { if (twinp(a)) sar = twin_re(a), sai = twin_im(a); else sar = toflo(a); }
 if (!btray) { if (twinp(b)) sbr = twin_re(b), sbi = twin_im(b); else sbr = toflo(b); }
 flo_t *rf = cmp ? 0 : tray_data(r);
 for (uintptr_t p = 0; p < n; p++, bc_step(&w)) {
  intptr_t oa = w.oa, ob = w.ob;
  flo_t ar, ai, br, bi, re, im;
  cbin_part(atray, va, sar, sai, oa, &ar, &ai);
  cbin_part(btray, vb, sbr, sbi, ob, &br, &bi);
  if (cmp) {                                   // (re,im) lexicographic, as cmp3's complex arm
   int t;
   if (op == vop_eq) t = same_flo(ar, br) && same_flo(ai, bi);
   else {
    int c = ar < br ? -1 : ar > br ? 1 : ai < bi ? -1 : ai > bi ? 1 : 0;
    t = op == vop_lt ? c < 0 : op == vop_le ? c <= 0
      : op == vop_gt ? c > 0 : c >= 0; }        // vop_ge
   tray_put_int(r, p, t ? 1 : 0); }
  else {
   twin_op(op, ar, ai, br, bi, &re, &im);
   rf[2*p] = re; rf[2*p+1] = im; } } }

lvm(lvm_cbin) {
 int op = (int) g->b;
 word a = Sp[0], b = Sp[1];
 bool atray = trayp(a), btray = trayp(b);
 // % and // are undefined on complex; the orderings hold
 if (!(atray || twinp(a) || isnum(a)) || !(btray || twinp(b) || isnum(b))
     || op == vop_rem || op == vop_fquot)
  love_musttail return Push(op == vop_eq ? zero : ZeroPoint);   // `=` is boolean
 bool cmp = op >= vop_lt;
 uintptr_t R, n = bshape(a, b, &R);
 if (n == (uintptr_t) -1) love_musttail return Push(op == vop_eq ? zero : ZeroPoint);
 enum tray_type rt = cmp ? love_Z : love_C;              // a compare answers a mask
 uintptr_t bytes = tray_bytes(rt, R, n);
 Have(b2w(bytes));
 a = Sp[0], b = Sp[1];                                 // re-read post-Have
 struct tray *r = ini_tray((struct tray*) Hp, rt, R); Hp += b2w(bytes);
 bshape_put(r->shape, R, a, b);
 cbin_fill(r, a, b, op, cmp);
 love_musttail return Push(word(r)); }

// w ** z via the principal branch: exp(z * Log w); w == 0 falls out as the IEEE limit
static love_noinline word twin_pow_fill(struct twin *v, word wbase, word zexp) {
 flo_t wr, wi, zr, zi;
 twin_parts(wbase, &wr, &wi); twin_parts(zexp, &zr, &zi);
 flo_t lr = (flo_t) 0.5 * love_log(wr * wr + wi * wi),    // ln|w|
          li = love_atan2(wi, wr),                             // arg w
          pr = zr * lr - zi * li, pi = zr * li + zi * lr,   // z * Log w
          e = love_exp(pr);
 return twin_done(v, e * love_cos(pi), e * love_sin(pi)); }

// sin/cos of pi*x, reduced before multiplying so ((/ 1 2) -1) = i bit-exact
static flo_t love_sinpi(flo_t x) {
 intptr_t n = (intptr_t) x; flo_t r = x - (flo_t) n;
 if (r < 0) r += 1, n--;                              // x = n + r, r in (0,1)
 flo_t s = r == (flo_t) 0.5 ? 1
   : love_sin((flo_t) 3.141592653589793 * (r < (flo_t) 0.5 ? r : 1 - r));
 return n & 1 ? -s : s; }
static flo_t love_cospi(flo_t x) {
 intptr_t n = (intptr_t) x; flo_t r = x - (flo_t) n;
 if (r < 0) r += 1, n--;
 flo_t c = r == (flo_t) 0.5 ? 0
   : r < (flo_t) 0.5 ? love_cos((flo_t) 3.141592653589793 * r)
   : -love_cos((flo_t) 3.141592653589793 * (1 - r));
 return n & 1 ? -c : c; }
// finite non-integer? at or past 2^mantissa everything is an integer
static bool flo_fracp(flo_t x) {
 flo_t lim = (flo_t) (1ull << (Bits == 64 ? 53 : 24));
 return x > -lim && x < lim && (flo_t) (intptr_t) x != x; }

// (power b e): a complex operand, or a finite negative base to a non-integer power, widens
// to the principal root instead of nan; the rest stays IEEE
lvm(lvm_pow) {
 word a = Sp[0], b = Sp[1];
 if (twinp(a) || twinp(b)) {
  if (!(twinp(a) || isnum(a)) || !(twinp(b) || isnum(b)))
   love_musttail return Push(ZeroPoint);
  Have(twin_req);
  struct twin *v = (struct twin*) Hp;
  Hp += twin_req;
  v->ap = lvm_twinbox;
  love_musttail return Push(twin_pow_fill(v, a, b)); }
 if (isnum(a) && isnum(b)) {
  flo_t ad = toflo(a), bd = toflo(b);
  if (ad < 0 && ad - ad == 0 && flo_fracp(bd)) {
   flo_t m = love_pow(-ad, bd), re = m * love_cospi(bd), im = m * love_sinpi(bd);
   Have(twin_req);
   *++Sp = mk_twin(&Hp, re, im); love_musttail return Next(1); } }
 g->b = (word) (uintptr_t) (love_pow); love_musttail return Ap(lvm_math2, g); }

// (sqrt x): a complex or a negative real widens to the principal root, as (** x 1/2)
lvm(lvm_sqrt) {
 word a = Sp[0];
 if (twinp(a)) {
  Have(twin_req + gem_req);
  word half = mk_gem(&Hp, (flo_t) 0.5);
  struct twin *v = (struct twin*) Hp;
  Hp += twin_req;
  v->ap = lvm_twinbox;
  love_musttail return Answer(twin_pow_fill(v, a, half)); }
 if (isnum(a) && toflo(a) < 0) {
  flo_t m = love_sqrt(-toflo(a));
  Have(twin_req);
  love_musttail return Answer(mk_twin(&Hp, 0, m)); }
 g->b = (word) (uintptr_t) (love_sqrt); love_musttail return Ap(lvm_math1, g); }

// (exp x): a complex operand as (** e x)
lvm(lvm_exp) {
 word a = Sp[0];
 if (twinp(a)) {
  Have(twin_req + gem_req);
  word e = mk_gem(&Hp, (flo_t) 2.718281828459045);
  struct twin *v = (struct twin*) Hp;
  Hp += twin_req;
  v->ap = lvm_twinbox;
  love_musttail return Answer(twin_pow_fill(v, e, a)); }
 g->b = (word) (uintptr_t) (love_exp); love_musttail return Ap(lvm_math1, g); }

static love_noinline void twin_build_fill(struct tray *r, word a, word b) {
 uintptr_t R = r->rank, n = tray_nelem(r);
 bool atray = trayp(a), btray = trayp(b);
 struct tray *va = atray ? tray(a) : 0, *vb = btray ? tray(b) : 0;
 struct bcast w; bc_open(&w, va, vb, R, r->shape);
 flo_t sa = atray ? 0 : toflo(a), sb = btray ? 0 : toflo(b),
          *rf = tray_data(r);
 for (uintptr_t p = 0; p < n; p++, bc_step(&w)) {
  intptr_t oa = w.oa, ob = w.ob;
  rf[2*p]   = atray ? tray_get_flo(va, oa) : sa;
  rf[2*p+1] = btray ? tray_get_flo(vb, ob) : sb; } }

// (twin re im): real tray operands build a love_C tray; a complex or object tray answers ()
lvm(lvm_twin) {
 word a = Sp[0], b = Sp[1];
 bool atray = trayp(a), btray = trayp(b);
 if (atray || btray) {
  if ((atray && tray(a)->type >= love_C) || (btray && tray(b)->type >= love_C)
      || (!atray && !isnum(a)) || (!btray && !isnum(b)))
   love_musttail return Push(ZeroPoint);
  uintptr_t R, n = bshape(a, b, &R);
  if (n == (uintptr_t) -1) love_musttail return Push(ZeroPoint);
  uintptr_t bytes = tray_bytes(love_C, R, n);
  Have(b2w(bytes));
  a = Sp[0], b = Sp[1];
  struct tray *r = ini_tray((struct tray*) Hp, love_C, R);
  Hp += b2w(bytes);
  bshape_put(r->shape, R, a, b);
  twin_build_fill(r, a, b);
  love_musttail return Push(word(r)); }
 if (!isnum(a) || !isnum(b)) love_musttail return Push(ZeroPoint);
 flo_t re = toflo(a), im = toflo(b);             // before the alloc
 Have(twin_req);
 *++Sp = mk_twin(&Hp, re, im); love_musttail return Next(1); }

op11(lvm_twinp, twinp(Sp[0]) ? putcharm(1) : zero)

// component off (0 re, 1 im) of each cell; off < 0 is im of a real tray, all zeros
static love_noinline void cpart_fill(struct tray *r, struct tray *v, int off) {
 uintptr_t n = tray_nelem(r);
 if (off < 0) {
  intptr_t *zp = tray_data(r);
  for (uintptr_t p = 0; p < n; p++) zp[p] = 0;
  return; }
 flo_t *rf = tray_data(r), *fp = tray_data(v);
 for (uintptr_t p = 0; p < n; p++) rf[p] = fp[2*p + off]; }

static lvm(lvm_cpart) {
 int off = (int) g->b;
 struct tray *v = tray(Sp[0]);
 enum tray_type rt = off < 0 ? love_Z : love_R;
 uintptr_t R = v->rank, n = tray_nelem(v),
           bytes = tray_bytes(rt, R, n);
 Have(b2w(bytes));
 v = tray(Sp[0]);
 struct tray *r = ini_tray((struct tray*) Hp, rt, R); Hp += b2w(bytes);
 for (uintptr_t i = 0; i < R; i++) r->shape[i] = v->shape[i];
 cpart_fill(r, v, off);
 love_musttail return Answer(word(r)); }

// (re z) / (im z), elementwise over a tray; an object tray or non-number answers ()
lvm(lvm_re) {
 word a = Sp[0], _res;
 if (twinp(a)) {
  flo_t re = twin_re(a);
  Have(box_req);
  emit_gem(_res, re);
  love_musttail return Answer(_res); }
 if (trayp(a)) {
  enum tray_type t = tray(a)->type;
  if (t == love_O) love_musttail return Answer(ZeroPoint);
  if (t != love_C) love_musttail return Next(1);
  g->b = (word) (0); love_musttail return Ap(lvm_cpart, g); }
 if (isnum(a)) love_musttail return Next(1);
 love_musttail return Answer(ZeroPoint); }

lvm(lvm_im) {
 word a = Sp[0], _res;
 if (twinp(a)) {
  flo_t im = twin_im(a);
  Have(box_req);
  emit_gem(_res, im);
  love_musttail return Answer(_res); }
 if (trayp(a)) {
  enum tray_type t = tray(a)->type;
  if (t == love_O) love_musttail return Answer(ZeroPoint);
  g->b = (word) (t == love_C ? 1 : -1); love_musttail return Ap(lvm_cpart, g); }
 if (isnum(a)) love_musttail return Answer(putcharm(0));
 love_musttail return Answer(ZeroPoint); }

static lvm(lvm_cconj) {
 struct tray *v = tray(Sp[0]);
 uintptr_t R = v->rank, n = tray_nelem(v),
           bytes = tray_bytes(love_C, R, n);
 Have(b2w(bytes));
 v = tray(Sp[0]);
 struct tray *r = ini_tray((struct tray*) Hp, love_C, R); Hp += b2w(bytes);
 for (uintptr_t i = 0; i < R; i++) r->shape[i] = v->shape[i];
 flo_t *rf = tray_data(r), *fp = tray_data(v);
 for (uintptr_t p = 0; p < n; p++) rf[2*p] = fp[2*p], rf[2*p + 1] = -fp[2*p + 1];
 love_musttail return Answer(word(r)); }

// (conj z): lifts, a real scalar to ~(r 0) (the monadic `~`); a real tray is its own conjugate
lvm(lvm_conj) {
 word a = Sp[0];
 if (twinp(a)) {
  flo_t re = twin_re(a), im = twin_im(a);
  Have(twin_req);
  Sp[0] = mk_twin(&Hp, re, -im);
  love_musttail return Next(1); }
 if (trayp(a)) {
  enum tray_type t = tray(a)->type;
  if (t == love_O) love_musttail return Answer(ZeroPoint);
  if (t != love_C) love_musttail return Next(1);
  love_musttail return Ap(lvm_cconj, g); }
 if (isnum(a)) {
  flo_t re = toflo(a);
  Have(twin_req);
  Sp[0] = mk_twin(&Hp, re, 0);
  love_musttail return Next(1); }
 love_musttail return Answer(ZeroPoint); }

// (abs z): magnitude in its own tier
lvm(lvm_abs) {
 word a = Sp[0], _res;
 if (charmp(a)) {
  intptr_t n = getcharm(a);
  Have(box_req);
  emit_int(_res, n < 0 ? (intptr_t) (0 - (uintptr_t) n) : n);
  love_musttail return Answer(_res); }
 if (twinp(a)) {
  flo_t m = twin_mod(a);
  Have(box_req);
  emit_gem(_res, m);
  love_musttail return Answer(_res); }
 if (gemp(a)) {
  flo_t v = gem_get(a); if (v < 0) v = -v;
  Have(box_req);
  emit_gem(_res, v);
  love_musttail return Answer(_res); }
 if (bigp(a)) {
  struct big *x = big(a);
  if (x->slen > 0) love_musttail return Next(1);
  uintptr_t bytes = big_bytes(x); Have(b2w(bytes));
  x = big(Sp[0]);
  struct big *y = big(Hp);
  Hp += b2w(bytes);
  memcpy(y, x, bytes); y->slen = -x->slen;
  love_musttail return Answer(word(y)); }
 if (trayp(a)) {                                       // elementwise: a complex tray its moduli
  enum tray_type t = tray(a)->type;
  if (t == love_O) love_musttail return Answer(ZeroPoint);
  enum tray_type rt = t == love_C ? love_R : t;
  struct tray *v = tray(a);
  uintptr_t R = v->rank, n = tray_nelem(v), bytes = tray_bytes(rt, R, n);
  Have(b2w(bytes));
  v = tray(Sp[0]);
  struct tray *r = ini_tray((struct tray*) Hp, rt, R); Hp += b2w(bytes);
  for (uintptr_t i = 0; i < R; i++) r->shape[i] = v->shape[i];
  if (t == love_C) { flo_t *rf = tray_data(r), *fp = tray_data(v);
   for (uintptr_t p = 0; p < n; p++) rf[p] = love_sqrt(fp[2*p] * fp[2*p] + fp[2*p+1] * fp[2*p+1]); }
  else if (t == love_R) { flo_t *rf = tray_data(r), *fp = tray_data(v);
   for (uintptr_t p = 0; p < n; p++) rf[p] = fp[p] < 0 ? -fp[p] : fp[p]; }
  else { intptr_t *ri = tray_data(r), *ip = tray_data(v);
   for (uintptr_t p = 0; p < n; p++) ri[p] = ip[p] < 0 ? (intptr_t) (0 - (uintptr_t) ip[p]) : ip[p]; }
  love_musttail return Answer(word(r)); }
 if (tabp(a)) {                                       // a tablet: its key count
  Have(box_req);
  emit_int(_res, (intptr_t) map_len(a));
  love_musttail return Answer(_res); }
 love_musttail return Answer(ZeroPoint); }

// (norm z): a tray's L2 norm, anything else its abs
lvm(lvm_norm) {
 word a = Sp[0], _res;
 if (!trayp(a) || tray(a)->type == love_O) love_musttail return Ap(lvm_abs, g);
 struct tray *v = tray(a); uintptr_t i, n = tray_nelem(v);
 flo_t s = 0;
 if (v->type == love_C) { flo_t *fp = tray_data(v); for (i = 0; i < 2*n; i++) s += fp[i] * fp[i]; }
 else for (i = 0; i < n; i++) { flo_t e = tray_get_flo(v, i); s += e * e; }
 Have(box_req);
 emit_gem(_res, love_sqrt(s));
 love_musttail return Answer(_res); }

static love_noinline void carg_fill(struct tray *r, struct tray *v) {
 uintptr_t n = tray_nelem(v);
 flo_t *rf = tray_data(r);
 if (v->type == love_C) { flo_t *fp = tray_data(v);
  for (uintptr_t p = 0; p < n; p++) rf[p] = love_atan2(fp[2*p+1], fp[2*p]); }
 else for (uintptr_t p = 0; p < n; p++) rf[p] = love_atan2(0, tray_get_flo(v, p)); }

// (arg z): atan2(im, re), elementwise over a tray
lvm(lvm_carg) {
 word a = Sp[0], _res;
 if (twinp(a)) {
  flo_t r = love_atan2(twin_im(a), twin_re(a));
  Have(box_req);
  emit_gem(_res, r);
  love_musttail return Answer(_res); }
 if (trayp(a)) {
  struct tray *v = tray(a);
  if (v->type == love_O) love_musttail return Answer(ZeroPoint);
  uintptr_t R = v->rank, n = tray_nelem(v);
  uintptr_t bytes = tray_bytes(love_R, R, n);
  Have(b2w(bytes));
  v = tray(Sp[0]);
  struct tray *r = ini_tray((struct tray*) Hp, love_R, R); Hp += b2w(bytes);
  for (uintptr_t i = 0; i < R; i++) r->shape[i] = v->shape[i];
  carg_fill(r, v);
  love_musttail return Answer(word(r)); }
 if (isnum(a)) {
  flo_t r = love_atan2(0, toflo(a));
  Have(box_req);
  emit_gem(_res, r);
  love_musttail return Answer(_res); }
 love_musttail return Answer(ZeroPoint); }

void bc_open(struct bcast *w, struct tray *va, struct tray *vb,
                              uintptr_t R, uintptr_t const *shape) {
 w->R = R, w->shape = shape, w->oa = w->ob = 0;
 for (uintptr_t j = 0; j < R; j++) w->idx[j] = 0;
 bstride(va, R, w->ca), bstride(vb, R, w->cb); }
void bc_step(struct bcast *w) {
 for (intptr_t j = (intptr_t) w->R - 1; j >= 0; j--) {
  if (++w->idx[j] < (intptr_t) w->shape[j]) { w->oa += w->ca[j], w->ob += w->cb[j]; return; }
  w->idx[j] = 0, w->oa -= ((intptr_t) w->shape[j] - 1) * w->ca[j], w->ob -= ((intptr_t) w->shape[j] - 1) * w->cb[j]; } }

// --- the tray lanes: building, reductions, net, the broadcasting binops
// the widest tier among a list's numbers, the rest skipped: a big past the word or a coin is O
static intptr_t tray_tier(word l) {
 intptr_t ty = love_Z;
 for (; chainp(l) && ty < love_O; l = B(l)) {
  word x = A(l);
  intptr_t k = twinp(x) ? love_C : gemp(x) ? love_R : coinp(x) ? love_O : love_Z;
  if (bigp(x)) {                               // past the word, the low word's sign disagrees
   intptr_t sl = ((struct big*) x)->slen;
   if (sl > wlimbs || sl < -wlimbs || (wbig_get(x) < 0) != (sl < 0)) k = love_O; }
  if (k > ty) ty = k; }
 return ty; }

// (tray witness shape vals), mopped behind prel's *-tray: the witness names the tier by example,
// 0 Z, 0.0 R, ~(0 0) C, 1 the widest of vals, else O; vals fill row-major. a negative dim or
// over-rank -> zero
lvm(lvm_trayctor) {
 word t = Sp[0], shp = Sp[1];                  // vals = Sp[2]
 intptr_t ty = t == putcharm(1) ? tray_tier(Sp[2])
             : twinp(t) ? love_C : gemp(t) ? love_R
             : intp(t) ? love_Z : love_O;
 uintptr_t rank = 0, nelem = 1;
 for (word l = shp; chainp(l); l = B(l)) {
  word d = A(l);
  if (!charmp(d) || getcharm(d) < 0) love_musttail return Answerp(2, zero);
  rank++, nelem = mulsat(nelem, (uintptr_t) getcharm(d)); }   // saturated, for tray_bytes to refuse
 if (rank > maxrank) love_musttail return Answerp(2, zero);
 uintptr_t bytes = tray_bytes(ty, rank, nelem);
 // rank 0's scalar is reserved here too: no collection may follow the tray's store into Sp[2]
 Have(b2w(bytes) + (rank ? 0 : ty == love_C ? twin_req : box_req));
 struct tray *v = (struct tray*) Hp;
 Hp += b2w(bytes);
 ini_tray(v, ty, rank);
 uintptr_t i = 0;                              // the lists may have moved
 for (word l = Sp[1]; chainp(l); l = B(l)) v->shape[i++] = (uintptr_t) getcharm(A(l));
 if (ty == love_O) for (i = 0; i < nelem; i++) tray_put_obj(v, i, ZeroPoint);  // O's floor is ()
 else memset(tray_data(v), 0, nelem * love_T[ty]);
 i = 0;                                        // no alloc below
 for (word l = Sp[2]; chainp(l) && i < nelem; l = B(l), i++) tray_put(v, i, A(l));
 // only rank 0 demotes to its scalar, in the room reserved above: @(5) stays a one-cell array
 if (rank == 0) {
  if (ty == love_O) love_musttail return Answerp(2, tray_get_obj(v, 0));
  if (ty == love_C) { flo_t *fp = tray_data(v);
   Sp[2] = mk_twin(&Hp, fp[0], fp[1]); love_musttail return Nextp(1, 2); }
  word _res;
  if (ty >= love_R) emit_gem(_res, tray_get_flo(v, 0));
  else emit_int(_res, tray_get_int(v, 0));
  love_musttail return Answerp(2, _res); }
 love_musttail return Answerp(2, word(v)); }

// (iota mask): the flat indices of a real tray's nonzeros as a z-array, apl's iota underbar
static lvm(lvm_where) {
 struct tray *m = tray(Sp[0]);
 uintptr_t n = tray_nelem(m), k = 0;
 for (uintptr_t i = 0; i < n; i++) k += m->type == love_R ? tray_get_flo(m, i) != 0 : tray_get_int(m, i) != 0;
 uintptr_t bytes = tray_bytes(love_Z, 1, k);
 Have(b2w(bytes));
 m = tray(Sp[0]);                                   // re-read post-Have
 struct tray *v = (struct tray*) Hp;
 Hp += b2w(bytes);
 ini_tray(v, love_Z, 1);
 v->shape[0] = k;
 intptr_t *p = tray_data(v);
 for (uintptr_t i = 0, j = 0; i < n; i++)
  if (m->type == love_R ? tray_get_flo(m, i) != 0 : tray_get_int(m, i) != 0) p[j++] = (intptr_t) i;
 love_musttail return Answer(word(v)); }

static intptr_t saturate(word);
// (iota n): 0..n-1, the array twin of `jot`; a size, so a leaf n saturates as jot's does
lvm(lvm_iota) {
 word nx = Sp[0];
 if (packp(nx) && tray(nx)->rank && tray(nx)->type <= love_R) love_musttail return Ap(lvm_where, g);
 if (!leafp(nx)) love_musttail return Answer(ZeroPoint);
 uintptr_t n = (uintptr_t) saturate(nx),
           bytes = tray_bytes(love_Z, 1, n);
 Have(b2w(bytes));
 struct tray *v = (struct tray*) Hp;
 Hp += b2w(bytes);
 ini_tray(v, love_Z, 1);
 v->shape[0] = n;
 intptr_t *p = tray_data(v);                        // love_Z: raw words
 for (uintptr_t i = 0; i < n; i++) p[i] = (intptr_t) i;
 love_musttail return Answer(word(v)); }

// rank and element type; () for a non-tray, 0 for a scalar box
op11(lvm_rank, packp(Sp[0]) ? putcharm(tray(Sp[0])->rank) : ZeroPoint)
op11(lvm_atype, packp(Sp[0]) ? putcharm(tray(Sp[0])->type) : ZeroPoint)

// the element count, 1 for a scalar box
lvm(lvm_alen) {
 word x = Sp[0];
 if (!packp(x)) love_musttail return Answer(ZeroPoint);
 love_musttail return Answer(putcharm(tray_nelem(tray(x)))); }

// n with 2^(n-1) <= |x| < 2^n, 0 for 0
lvm(lvm_bitlen) {
 word x = Sp[0];
 if (charmp(x)) {
  intptr_t v = getcharm(x);
  uintptr_t m = v < 0 ? (uintptr_t) 0 - (uintptr_t) v : (uintptr_t) v;
  love_musttail return Answer(putcharm(m ? 64 - __builtin_clzll((unsigned long long) m) : 0)); }
 if (!bigp(x)) love_musttail return Answer(ZeroPoint);
 int n = big_nlimbs(x);                                  // canonical: the top limb nonzero
 love_musttail return Answer(putcharm((intptr_t) (n - 1) * limb_bits + limb_bits - limb_clz(big(x)->limb[n-1]))); }

// the dimensions as a list
lvm(lvm_shape) {
 word x = Sp[0];
 if (!packp(x)) love_musttail return Answer(ZeroPoint);
 uintptr_t r = tray(x)->rank;
 Have(r * Width(struct chain));
 struct tray *v = tray(Sp[0]);                 // re-read post-Have
 struct chain *p = (struct chain*) Hp;
 Hp += r * Width(struct chain);
 word list = ZeroPoint;
 for (uintptr_t i = r; i--; )
  ini_chain(p, putcharm(v->shape[i]), list), list = word(p), p++;
 love_musttail return Answer(list); }


// love_O reductions fold through the promoting scalar op, so they are exact
struct g *ored(struct g *g, int kind);   // kind: 0 sum, 1 prod, 2 max, 3 min

// a float tray's net, in order as a list's: an undefined element is a () that nets 0, and an
// undefined running sum is a () the next element adds to
static flo_t net_rsum(flo_t const *d, uintptr_t n) {
 flo_t s = 0;
 for (uintptr_t i = 0; i < n; i++) s = net_flo(s + net_flo(d[i]));
 return s; }
// a complex tray's the same way, by whole twins, as a NaN part makes a twin ()
struct cnet { flo_t re, im; };
static struct cnet net_csum(flo_t const *d, uintptr_t n) {
 struct cnet s = { 0, 0 };
 for (uintptr_t i = 0; i < n; i++) {
  flo_t a = d[2*i], b = d[2*i+1];
  if (a != a || b != b) continue;
  s.re += a, s.im += b;
  if (s.re != s.re || s.im != s.im) s.re = s.im = 0; }
 return s; }
// an int tray's product in a word, or of when it leaves one
struct zprod { intptr_t v; bool of; };
static love_noinline struct zprod zprod(intptr_t const *p, uintptr_t n) {
 struct zprod z = { 1, false };
 for (uintptr_t i = 0; i < n && !z.of; i++) z.of = __builtin_mul_overflow(z.v, p[i], &z.v);
 return z; }
// an int tray's exact sum, two words of two's complement, a bignum past one
#define dsum_req b2w(sizeof(struct big) + 2 * sizeof(word))
static love_noinline word dsum_num(word **hp, uintptr_t lo, intptr_t hi) {
 bool neg = hi < 0;
 uintptr_t h = (uintptr_t) hi;
 if (neg) h = ~h + (lo == 0), lo = (uintptr_t) 0 - lo;
 love_limb l[2 * wlimbs];
 for (int i = 0; i < wlimbs; i++)
  l[i] = (love_limb) (lo >> (limb_bits * i)), l[wlimbs + i] = (love_limb) (h >> (limb_bits * i));
 return big_canon(hp, l, 2 * wlimbs, neg); }

// reductions: identity on a scalar, so (aall (< a b)) is rank-agnostic
lvm(lvm_asum) {
 word x = Sp[0];
 if (!packp(x)) love_musttail return Next(1);
 if (tray(x)->type == love_O) LvmResume(g, ored, 0)
 if (tray(x)->type == love_C) {
  struct tray *v = tray(x); uintptr_t n = tray_nelem(v);  // K=4 accumulators, as aprod
  flo_t *fp = tray_data(v);                   // all read before the Have
  flo_t a0=0,b0=0, a1=0,b1=0, a2=0,b2=0, a3=0,b3=0; uintptr_t j = 0;
  for (; j + 4 <= n; j += 4)
   a0 += fp[2*j],   b0 += fp[2*j+1], a1 += fp[2*j+2], b1 += fp[2*j+3],
   a2 += fp[2*j+4], b2 += fp[2*j+5], a3 += fp[2*j+6], b3 += fp[2*j+7];
  for (; j < n; j++) a0 += fp[2*j], b0 += fp[2*j+1];
  flo_t sr = (a0+a1)+(a2+a3), si = (b0+b1)+(b2+b3);
  if (sr != sr || si != si) {                   // a net is a star: the walk in order only when undefined
   struct cnet c = net_csum(fp, n); sr = c.re, si = c.im; }
  Have(twin_req);
  Sp[0] = mk_twin(&Hp, sr, si); love_musttail return Next(1); }
 struct tray *v = tray(x);
 uintptr_t n = tray_nelem(v);
 bool fdom = v->type >= love_R; word _res;
 Have(dsum_req);
 v = tray(Sp[0]);
 if (fdom) {
  flo_t *d = tray_data(v), a0=0,a1=0,a2=0,a3=0; uintptr_t i = 0;
  for (; i + 4 <= n; i += 4) a0 += d[i], a1 += d[i+1], a2 += d[i+2], a3 += d[i+3];
  for (; i < n; i++) a0 += d[i];
  flo_t s = (a0+a1)+(a2+a3);
  emit_gem(_res, s == s ? s : net_rsum(d, n)); }
 else {                                         // exact: the high word counts the carries
  intptr_t *p = tray_data(v), hi = 0; uintptr_t lo = 0;
  for (uintptr_t i = 0; i < n; i++) {
   uintptr_t t = lo + (uintptr_t) p[i];
   hi += (intptr_t) (t < lo) - (p[i] < 0), lo = t; }
  if (hi == ((intptr_t) lo < 0 ? -1 : 0)) emit_int(_res, (intptr_t) lo);
  else _res = dsum_num(&Hp, lo, hi); }
 love_musttail return Answer(_res); }

lvm(lvm_aprod) {
 word x = Sp[0];
 if (!packp(x)) love_musttail return Next(1);
 if (tray(x)->type == love_O) LvmResume(g, ored, 1)
 if (tray(x)->type == love_C) {
  // K=4 accumulators break the latency chain; the regrouping moves only last-bit rounding
  struct tray *v = tray(x);
  uintptr_t n = tray_nelem(v);
  flo_t *fp = tray_data(v),
           r0=1,i0=0, r1=1,i1=0, r2=1,i2=0, r3=1,i3=0, t; uintptr_t j = 0;
  for (; j + 4 <= n; j += 4)
   t = r0*fp[2*j]  -i0*fp[2*j+1], i0 = r0*fp[2*j+1]+i0*fp[2*j],   r0 = t,
   t = r1*fp[2*j+2]-i1*fp[2*j+3], i1 = r1*fp[2*j+3]+i1*fp[2*j+2], r1 = t,
   t = r2*fp[2*j+4]-i2*fp[2*j+5], i2 = r2*fp[2*j+5]+i2*fp[2*j+4], r2 = t,
   t = r3*fp[2*j+6]-i3*fp[2*j+7], i3 = r3*fp[2*j+7]+i3*fp[2*j+6], r3 = t;
  for (; j < n; j++) t = r0*fp[2*j]-i0*fp[2*j+1], i0 = r0*fp[2*j+1]+i0*fp[2*j], r0 = t;
  flo_t ra = r0*r1-i0*i1, ia = r0*i1+i0*r1, rb = r2*r3-i2*i3, ib = r2*i3+i2*r3,
           pr = ra*rb-ia*ib, pi = ra*ib+ia*rb;
  Have(twin_req);
  Sp[0] = mk_twin(&Hp, pr, pi);
  love_musttail return Next(1); }
 struct tray *v = tray(x);
 uintptr_t n = tray_nelem(v);
 bool fdom = v->type >= love_R; word _res;
 Have(box_req); v = tray(Sp[0]);
 if (fdom) {
  flo_t a0=1,a1=1,a2=1,a3=1; uintptr_t i = 0;
  for (; i + 4 <= n; i += 4) a0*=tray_get_flo(v,i), a1*=tray_get_flo(v,i+1), a2*=tray_get_flo(v,i+2), a3*=tray_get_flo(v,i+3);
  for (; i < n; i++) a0 *= tray_get_flo(v, i);
  emit_gem(_res, (a0*a1)*(a2*a3)); }
 else {                                         // exact: past the word, ored's bignums
  struct zprod z = zprod(tray_data(v), n);
  if (z.of) LvmResume(g, ored, 1)
  emit_int(_res, z.v); }
 love_musttail return Answer(_res); }

// kind 2 max, 3 min, as ored; empty -> ()
static lvm(lvm_aextreme) {
 int kind = (int) g->b;
 word x = Sp[0];
 if (!packp(x)) love_musttail return Next(1);
 if (tray(x)->type == love_O) LvmResume(g, ored, kind)
 if (tray(x)->type == love_C) love_musttail return Answer(ZeroPoint);   // complex: unordered
 struct tray *v = tray(x);
 uintptr_t n = tray_nelem(v);
 if (!n) love_musttail return Answer(ZeroPoint);
 bool fdom = v->type >= love_R, ismax = kind == 2; word _res;
 Have(box_req); v = tray(Sp[0]);
 // K=4 running extremes, exact; the kind and direction asked once, a loop each
 #define AEXT(T, P, B, M) do { T m0 = P[0], m1 = m0, m2 = m0, m3 = m0, e; uintptr_t i = 1; \
  for (; i + 4 <= n; i += 4) { \
   e = P[i];   if (e B m0) m0 = e;  e = P[i+1]; if (e B m1) m1 = e; \
   e = P[i+2]; if (e B m2) m2 = e;  e = P[i+3]; if (e B m3) m3 = e; } \
  for (; i < n; i++) { e = P[i]; if (e B m0) m0 = e; } \
  if (m1 B m0) m0 = m1; \
  if (m2 B m0) m0 = m2; \
  if (m3 B m0) m0 = m3; \
  M = m0; } while (0)
 if (fdom) { flo_t *p = tray_data(v), m;              // an undefined element is skipped, as fmax
  uintptr_t k = 0;
  while (k < n && p[k] != p[k]) k++;                   // past p[0], a NaN never wins a comparison
  if (k == n) love_musttail return Answer(ZeroPoint);
  p += k, n -= k;
  if (ismax) AEXT(flo_t, p, >, m); else AEXT(flo_t, p, <, m);
  emit_gem(_res, m); }
 else { intptr_t *p = tray_data(v), m;
  if (ismax) AEXT(intptr_t, p, >, m); else AEXT(intptr_t, p, <, m);
  emit_int(_res, m); }
 #undef AEXT
 love_musttail return Answer(_res); }
lvm(lvm_max) { g->b = (word) 2; love_musttail return Ap(lvm_aextreme, g); }   // amax
lvm(lvm_min) { g->b = (word) 3; love_musttail return Ap(lvm_aextreme, g); }   // amin

// aall's (g->b = 2i) and aany's (2i + 1) object lane from element i: a compound element is
// measured as [e measure land op 2i+any] over the tray, and the landing scans on
static lvm(lvm_ascan);
static lvm(lvm_ascan_land) {
 intptr_t k = getcharm(Sp[2]); bool any = k & 1;
 Ip = cell(Sp[1]);
 bool t = !leaf_nilp(Sp[0]);
 Sp += 3;                                                        // [ans op k tray] -> [tray]
 if (t == any) love_musttail return Answer(putcharm(any));
 g->b = (word) (k + 2); love_musttail return Ap(lvm_ascan, g); }
static union u const ascan_land[] = { {.ap = lvm_ascan_land} };
static lvm(lvm_ascan) {
 intptr_t k = g->b; bool any = k & 1;
 for (uintptr_t i = (uintptr_t) (k >> 1); i < tray_nelem(tray(Sp[0])); i++) {
  word e = tray_get_obj(tray(Sp[0]), i);
  if (!leafp(e)) {
   Have(5);                                                      // a collection re-runs the op from 0
   word *dst = Sp - 5;
   dst[0] = e, dst[1] = hot_hook(g->hook[hook_net]), dst[2] = word(ascan_land), dst[3] = word(Ip),
   dst[4] = putcharm((intptr_t) (i << 1) | any);
   Sp = dst; Ip = (union u*) callout_drive; love_musttail return Continue(); }
  if (!leaf_nilp(e) == any) love_musttail return Answer(putcharm(any)); }
 love_musttail return Answer(putcharm(!any)); }

// every element true by `?`'s law, a positive real part; empty is true
lvm(lvm_aall) {
 word x = Sp[0];
 if (!packp(x)) love_musttail return Next(1);
 struct tray *v = tray(x);
 uintptr_t n = tray_nelem(v);
 if (v->type == love_O) { g->b = 0; love_musttail return Ap(lvm_ascan, g); }
 if (v->type == love_C) {
  flo_t *fp = tray_data(v);
  for (uintptr_t i = 0; i < n; i++)
   if (!(fp[2*i] > 0)) love_musttail return Answer(zero);
  love_musttail return Answer(putcharm(1)); }
 bool fdom = v->type >= love_R;
 for (uintptr_t i = 0; i < n; i++)
  if (fdom ? !(tray_get_flo(v, i) > 0) : tray_get_int(v, i) <= 0)
   love_musttail return Answer(zero);
 love_musttail return Answer(putcharm(1)); }

// some element true; empty is false
lvm(lvm_aany) {
 word x = Sp[0];
 if (!packp(x)) love_musttail return Next(1);
 struct tray *v = tray(x);
 uintptr_t n = tray_nelem(v);
 if (v->type == love_O) { g->b = 1; love_musttail return Ap(lvm_ascan, g); }
 if (v->type == love_C) {
  flo_t *fp = tray_data(v);
  for (uintptr_t i = 0; i < n; i++)
   if (fp[2*i] > 0) love_musttail return Answer(putcharm(1));
  love_musttail return Answer(zero); }
 bool fdom = v->type >= love_R;
 for (uintptr_t i = 0; i < n; i++)
  if (fdom ? tray_get_flo(v, i) > 0 : tray_get_int(v, i) > 0)
   love_musttail return Answer(putcharm(1));
 love_musttail return Answer(zero); }

// (floor x): a charm saturating at the charm bounds; a float tray floors to an int tray
lvm(lvm_floor) {
 word a = Sp[0];
 if (trayp(a)) {
  if (tray(a)->type < love_R) love_musttail return Next(1);
  if (tray(a)->type != love_R) love_musttail return Answer(ZeroPoint);
  g->b = (word) (uintptr_t) (love_floor); love_musttail return Ap(lvm_vmap1z, g); }
 if (isnum(a) && !charmp(a) && !bigp(a)) {
  flo_t v = love_floor(toflo(a));
  Sp[0] = putcharm(v >= (flo_t) maxcharm ? maxcharm
                 : v <= (flo_t) mincharm ? mincharm
                 : v != v ? 0 : (intptr_t) v); }
 love_musttail return Next(1); }

// (outer a b): r[I,J] = a[I] * b[J]; complex, object or over-rank -> ()
lvm(lvm_outer) {
 word a = Sp[0], b = Sp[1];
 if (!(trayp(a) && trayp(b))) love_musttail return Push(ZeroPoint);
 struct tray *va = tray(a), *vb = tray(b);
 if (va->type > love_R || vb->type > love_R) love_musttail return Push(ZeroPoint);
 uintptr_t M = tray_nelem(va), N = tray_nelem(vb), n = mulsat(M, N), rank = va->rank + vb->rank;
 if (rank > maxrank) love_musttail return Push(ZeroPoint);
 bool fdom = va->type == love_R || vb->type == love_R;
 enum tray_type rt = fdom ? love_R : love_Z;
 uintptr_t bytes = tray_bytes(rt, rank, n);
 Have(b2w(bytes));
 va = tray(Sp[0]), vb = tray(Sp[1]);
 struct tray *r = (struct tray*) Hp; Hp += b2w(bytes);
 ini_tray(r, rt, rank);
 memcpy(r->shape, va->shape, va->rank * sizeof *r->shape);
 memcpy(r->shape + va->rank, vb->shape, vb->rank * sizeof *r->shape);
 if (fdom) { flo_t *rp = tray_data(r);
  for (uintptr_t i = 0; i < M; i++) { flo_t av = tray_get_flo(va, i);
   for (uintptr_t j = 0; j < N; j++) rp[i*N+j] = av * tray_get_flo(vb, j); } }
 else { intptr_t *rp = tray_data(r);
  for (uintptr_t i = 0; i < M; i++) { intptr_t av = tray_get_int(va, i);
   for (uintptr_t j = 0; j < N; j++) rp[i*N+j] = (intptr_t)((uintptr_t)av * (uintptr_t)tray_get_int(vb, j)); } }
 love_musttail return Push(word(r)); }   // arity 2

// (inner a b): +.×, a's last axis against b's first; ikj, so the inner j loop vectorizes
lvm(lvm_inner) {
 word a = Sp[0], b = Sp[1];
 if (!(trayp(a) && trayp(b))) love_musttail return Push(ZeroPoint);
 struct tray *va = tray(a), *vb = tray(b);
 if (va->type > love_R || vb->type > love_R || va->rank < 1 || vb->rank < 1)
  love_musttail return Push(ZeroPoint);
 uintptr_t K = va->shape[va->rank - 1];
 if (K != vb->shape[0]) love_musttail return Push(ZeroPoint);
 uintptr_t M = 1, N = 1;
 for (uintptr_t i = 0; i + 1 < va->rank; i++) M = mulsat(M, va->shape[i]);
 for (uintptr_t i = 1; i < vb->rank; i++) N = mulsat(N, vb->shape[i]);
 uintptr_t rank = (va->rank - 1) + (vb->rank - 1), n = mulsat(M, N);
 if (rank > maxrank || n > words_max) love_musttail return Push(ZeroPoint);
 bool fdom = va->type == love_R || vb->type == love_R, ar = va->type == love_R, br = vb->type == love_R;
 if (n == 1) {                                  // a 1-cell contraction is a scalar
  word _res;
  if (fdom) {
   flo_t *Ad = tray_data(va), *Bd = tray_data(vb);
   intptr_t *Ai = tray_data(va), *Bi = tray_data(vb); flo_t acc = 0;
   for (uintptr_t l = 0; l < K; l++) acc += (ar ? Ad[l] : (flo_t) Ai[l]) * (br ? Bd[l] : (flo_t) Bi[l]);
   Have(box_req); emit_gem(_res, acc); }
  else {
   intptr_t *A = tray_data(va), *B = tray_data(vb);
   uintptr_t acc = 0;
   for (uintptr_t l = 0; l < K; l++) acc += (uintptr_t) A[l] * (uintptr_t) B[l];
   Have(box_req);
   emit_int(_res, (intptr_t) acc); }
  love_musttail return Push(_res); }
 enum tray_type rt = fdom ? love_R : love_Z;
 uintptr_t bytes = tray_bytes(rt, rank, n);
 Have(b2w(bytes));
 va = tray(Sp[0]), vb = tray(Sp[1]);
 struct tray *r = (struct tray*) Hp; Hp += b2w(bytes);
 ini_tray(r, rt, rank);
 { uintptr_t s = 0;
   for (uintptr_t i = 0; i + 1 < va->rank; i++) r->shape[s++] = va->shape[i];
   for (uintptr_t i = 1; i < vb->rank; i++) r->shape[s++] = vb->shape[i]; }
 if (fdom) { flo_t *C = tray_data(r);
  flo_t *Ad = tray_data(va), *Bd = tray_data(vb);
  intptr_t *Ai = tray_data(va), *Bi = tray_data(vb);
  memset(C, 0, n * love_T[rt]);
  for (uintptr_t i = 0; i < M; i++)
   for (uintptr_t l = 0; l < K; l++) { flo_t av = ar ? Ad[i*K+l] : (flo_t) Ai[i*K+l];
    for (uintptr_t j = 0; j < N; j++) C[i*N+j] += av * (br ? Bd[l*N+j] : (flo_t) Bi[l*N+j]); } }
 else { intptr_t *C = tray_data(r), *A = tray_data(va), *B = tray_data(vb);
  memset(C, 0, n * love_T[rt]);
  for (uintptr_t i = 0; i < M; i++)
   for (uintptr_t l = 0; l < K; l++) { intptr_t av = A[i*K+l];
    for (uintptr_t j = 0; j < N; j++) C[i*N+j] = (intptr_t)((uintptr_t)C[i*N+j] + (uintptr_t)av * (uintptr_t)B[l*N+j]); } }
 love_musttail return Push(word(r)); }   // arity 2

// monadic math -> a float tray; the fill takes no &local, so the wrapper keeps its tail call
static love_noinline void vmap1_fill(struct tray *r, struct tray *a, flo_t (*fn)(flo_t)) {
 uintptr_t n = tray_nelem(r);
 flo_t *d = tray_data(r);
 if (a->type == love_R) { flo_t *s = tray_data(a); for (uintptr_t i = 0; i < n; i++) d[i] = fn(s[i]); }
 else for (uintptr_t i = 0; i < n; i++) d[i] = fn(tray_get_flo(a, i)); }

lvm(lvm_vmap1) {
 flo1 fn = (flo1) (uintptr_t) g->b;
 struct tray *a = tray(Sp[0]);
 uintptr_t rank = a->rank, n = tray_nelem(a),
           bytes = tray_bytes(love_R, rank, n);
 Have(b2w(bytes));
 a = tray(Sp[0]);                               // re-read post-Have
 struct tray *r = (struct tray*) Hp;
 Hp += b2w(bytes);
 ini_tray(r, love_R, rank);
 for (uintptr_t i = 0; i < rank; i++) r->shape[i] = a->shape[i];
 vmap1_fill(r, a, fn);
 love_musttail return Answer(word(r)); }

static love_noinline void vmap1z_fill(struct tray *r, struct tray *a, flo_t (*fn)(flo_t)) {
 uintptr_t n = tray_nelem(r);
 intptr_t *p = tray_data(r);
 if (a->type == love_R) { flo_t *s = tray_data(a); for (uintptr_t i = 0; i < n; i++) p[i] = flo_word(fn(s[i])); }
 else for (uintptr_t i = 0; i < n; i++) p[i] = flo_word(fn(tray_get_flo(a, i))); }

lvm(lvm_vmap1z) {
 flo1 fn = (flo1) (uintptr_t) g->b;
 struct tray *a = tray(Sp[0]);
 uintptr_t rank = a->rank, n = tray_nelem(a),
           bytes = tray_bytes(love_Z, rank, n);
 Have(b2w(bytes));
 a = tray(Sp[0]);                               // re-read post-Have
 struct tray *r = (struct tray*) Hp;
 Hp += b2w(bytes);
 ini_tray(r, love_Z, rank);
 for (uintptr_t i = 0; i < rank; i++) r->shape[i] = a->shape[i];
 vmap1z_fill(r, a, fn);
 love_musttail return Answer(word(r)); }

// dyadic, broadcasting. integer /0 and INT_MIN/-1 answer 0: one element can't change the domain
flo_t vop_flo(int op, flo_t a, flo_t b) {
 switch (op) {
  case vop_sub: return a - b; case vop_mul: return a * b;
  case vop_quot: return a / b; case vop_fquot: return love_trunc(a / b);
  case vop_rem: return b == 0 ? a : love_fmod(a, b);
  case vop_max: return a > b ? a : b; case vop_min: return a < b ? a : b;
  default: return a + b; } }                   // vop_add
// a machine word: past the width it empties, never wraps; a negative count shifts the other way
static love_inline intptr_t vshift(bool lf, intptr_t a, intptr_t b) {
 intptr_t k = b < 0 ? (lf = !lf, b == INTPTR_MIN ? INTPTR_MAX : -b) : b;
 return k >= Bits ? (lf ? 0 : a < 0 ? -1 : 0)
                  : lf ? (intptr_t)((uintptr_t) a << k) : a >> k; }
static intptr_t vop_int(int op, intptr_t a, intptr_t b) {
 switch (op) {
  case vop_sub: return (intptr_t)((uintptr_t) a - (uintptr_t) b);
  case vop_mul: return (intptr_t)((uintptr_t) a * (uintptr_t) b);
  case vop_quot: case vop_fquot: return (b == 0 || (a == INTPTR_MIN && b == -1)) ? 0 : a / b;
  case vop_rem:  return b == 0 ? a : (a == INTPTR_MIN && b == -1) ? 0 : a % b;
  case vop_max:  return a > b ? a : b;
  case vop_min:  return a < b ? a : b;
  case vop_band: return a & b;
  case vop_bor:  return a | b;
  case vop_bxor: return a ^ b;
  case vop_bsl: case vop_bsr: return vshift(op == vop_bsl, a, b);
  default: return (intptr_t)((uintptr_t) a + (uintptr_t) b); } } // vop_add
intptr_t vcmp_flo(int op, flo_t a, flo_t b) {
 switch (op) {
  case vop_lt: return a < b; case vop_le: return a <= b;   // the ordered four keep IEEE
  case vop_gt: return a > b; case vop_ge: return a >= b;
  default: return same_flo(a, b); } }        // vop_eq: a NaN equals itself
intptr_t vcmp_int(int op, intptr_t a, intptr_t b) {
 switch (op) {
  case vop_lt: return a < b; case vop_le: return a <= b;
  case vop_gt: return a > b; case vop_ge: return a >= b;
  default: return a == b; } }                   // vop_eq

// the net, complex-valued: a numeric tray sums unclamped, so phases cancel. C nets the leaves
// alone; a chain, object tray or coin is prel's `measure` (hook 8), whose walk rides the VM stack
// bytes summed as charms: a string's net, a cask's, a nom's
static flo_t bytes_net(char const *p, uintptr_t n) {
  flo_t t = 0;
  for (char const *q = p + n; p < q; t += (uint8_t) *p++);
  return t; }
// the real part of a leaf's net, what every observer reads; x leafp
flo_t net_re(word x) {
  if (charmp(x)) return (flo_t) getcharm(x);
  if (vatp(x)) x = word(vat(x)->tray);
  if (caskp(x)) return bytes_net((char const*) cask(x)->str->bytes, cask(x)->str->len);
  if (tabp(x) || !datp(x)) return 1;                                // a table, fn or port: truthy,
  switch (typ(x)) {                                                 // never its contents
    case DString: return bytes_net(txt(x), len(x));
    case DBig: return big_to_flo(x);
    case DGem: return gem_get(x);
    case DTwin: return twin_re(x);
    case DMint: return 0;
    case DNom: return bytes_net(txt(nom(x)->name), len(nom(x)->name));
    case DTray: {
      struct tray *v = tray(x);
      uintptr_t i, n = tray_nelem(v);
      flo_t s = 0;
      if (v->type == love_C) return net_csum(tray_data(v), n).re;
      if (v->type == love_R) return net_rsum(tray_data(v), n);
      intptr_t *d = tray_data(v); for (i = 0; i < n; i++) s += (flo_t) d[i];   // love_Z: never a NaN
      return s; }
    default: return 1; } }
flo_t net_im(word x) {
  if (twinp(x)) return twin_im(x);
  if (vatp(x)) x = word(vat(x)->tray);
  if (!trayp(x) || tray(x)->type != love_C) return 0;
  return net_csum(tray_data(tray(x)), tray_nelem(tray(x))).im; }

// a compound to prel's measure, then this same op again on the number; before the seal the
// hook traps, as the boot asks no compound's truth
lvm(lvm_measure) {
  Have(2);
  word *dst = Sp - 2;
  dst[0] = Sp[0], dst[1] = hot_hook(g->hook[hook_net]), dst[2] = word(Ip);
  Sp = dst; Ip = (union u*) callout_drive;
  love_musttail return Continue(); }
// a coin by its kind's slot g->b ('int or 'ceil), then the op again; without the slot, measured
lvm(lvm_coin_rung) {
  word f = kind_get(g, coin_kind(Sp[0]), (intptr_t) g->b);
  if (f == ZeroPoint) love_musttail return Ap(lvm_measure, g);
  Have(2);
  word *dst = Sp - 2;
  dst[0] = Sp[0], dst[1] = kind_get(g, coin_kind(Sp[0]), (intptr_t) g->b), dst[2] = word(Ip);
  Sp = dst; Ip = (union u*) callout_drive;
  love_musttail return Continue(); }
// ($ x): max(0, ceil (re (net x))), clamped to a charm
static intptr_t saturate(word x) {
  // exactness, not speed: the net is a double, rounding a charm past 2^53 (spec.l)
  if (charmp(x)) { intptr_t n = getcharm(x); return n <= 0 ? 0 : n; }
  flo_t re = net_re(x);
  if (re <= 0) return 0;
  if (re >= (flo_t) maxcharm) return maxcharm;
  intptr_t i = (intptr_t) re;
  return i + (re > (flo_t) i ? 1 : 0); }

lvm(lvm_saturate) {
 if (coinp(Sp[0])) { g->b = (word) KnCeil; love_musttail return Ap(lvm_coin_rung, g); }
 if (__builtin_expect(!leafp(Sp[0]), 0)) love_musttail return Ap(lvm_measure, g);
 Sp[0] = putcharm(saturate(Sp[0])); Ip += 1; love_musttail return Continue(); }

// (ceil x): ceil (re (net x)), clamped to a charm; $ is this floored at 0
static intptr_t ceilnet(word x) {
  if (charmp(x)) return getcharm(x);
  flo_t re = net_re(x);
  if (re >= (flo_t) maxcharm) return maxcharm;
  if (re <= (flo_t) mincharm) return mincharm;
  intptr_t i = (intptr_t) re;
  return i + (re > (flo_t) i ? 1 : 0); }

lvm(lvm_ceil) {
 if (coinp(Sp[0])) { g->b = (word) KnCeil; love_musttail return Ap(lvm_coin_rung, g); }
 if (__builtin_expect(!leafp(Sp[0]), 0)) love_musttail return Ap(lvm_measure, g);
 Sp[0] = putcharm(ceilnet(Sp[0])); Ip += 1; love_musttail return Continue(); }

// a bignum is out of machine-int range, so it orders against an int element by sign alone
static intptr_t vcmp_sign(int op, int s) {
 switch (op) {
  case vop_lt: return s < 0; case vop_le: return s <= 0;
  case vop_gt: return s > 0; case vop_ge: return s >= 0;
  default: return s == 0; } }                   // vop_eq

// a size-1 axis takes the other size, 0 included: a max would fill an empty axis
static love_inline uintptr_t bdim(uintptr_t da, uintptr_t db) {
 return da == 1 ? db : db == 1 ? da : da; }

// the broadcast walk runs twice, gate before the Have and fill after, as the operands move.
// -> the element count and the rank in *R, or -1 for non-conformance
uintptr_t bshape(word a, word b, uintptr_t *R) {
 bool atray = trayp(a), btray = trayp(b);
 uintptr_t ra = atray ? tray(a)->rank : 0, rb = btray ? tray(b)->rank : 0, n = 1;
 *R = ra > rb ? ra : rb;
 for (uintptr_t k = 0; k < *R; k++) {
  uintptr_t da = (atray && k < ra) ? tray(a)->shape[ra - 1 - k] : 1,
            db = (btray && k < rb) ? tray(b)->shape[rb - 1 - k] : 1;
  if (da != db && da != 1 && db != 1) return (uintptr_t) -1;
  n = mulsat(n, bdim(da, db)); }
 return n; }

// the broadcast shape, conformance gated by bshape
void bshape_put(uintptr_t *shape, uintptr_t R, word a, word b) {
 bool atray = trayp(a), btray = trayp(b);
 uintptr_t ra = atray ? tray(a)->rank : 0, rb = btray ? tray(b)->rank : 0;
 for (uintptr_t k = 0; k < R; k++) {
  uintptr_t da = (atray && k < ra) ? tray(a)->shape[ra - 1 - k] : 1,
            db = (btray && k < rb) ? tray(b)->shape[rb - 1 - k] : 1;
  shape[R - 1 - k] = bdim(da, db); } }

// c[j]: axis j's flat-offset stride, 0 where absent or broadcast; v == 0 is a scalar
void bstride(struct tray *v, uintptr_t R, intptr_t *c) {
 for (uintptr_t j = 0; j < R; j++) c[j] = 0;
 if (!v) return;
 intptr_t s = 1;
 for (intptr_t o = (intptr_t) v->rank - 1; o >= 0; o--) {
  intptr_t j = o + (intptr_t) R - (intptr_t) v->rank;
  c[j] = v->shape[o] == 1 ? 0 : s, s *= (intptr_t) v->shape[o]; } }

// r = a op b, broadcasting. the &-taken stack arrays live here, so the wrapper keeps its tail
// call; no allocation, so the operands stay put
static love_noinline void vbin_fill(struct tray *r, word a, word b, int op, bool fdom) {
 uintptr_t R = r->rank, n = tray_nelem(r);
 bool atray = trayp(a), btray = trayp(b);
 struct tray *va = atray ? tray(a) : 0, *vb = btray ? tray(b) : 0;
 // no broadcast and one type: raw pointers, the op hoisted, a body that vectorizes;
 // bit-identical to the general loop
 bool cmpf = op >= vop_lt,
      aok = !atray || tray_nelem(va) == n, bok = !btray || tray_nelem(vb) == n,
      nobig = !((!atray && bigp(a)) || (!btray && bigp(b)));
 // unswitched, a loop per operand shape
 #define VBL(T, A, B, SA, SB, BODY) do { \
  if (atray && btray) for (uintptr_t p = 0; p < n; p++) { T av = A[p], bv = B[p]; BODY; } \
  else if (atray) for (uintptr_t p = 0; p < n; p++) { T av = A[p], bv = SB; BODY; } \
  else if (btray) for (uintptr_t p = 0; p < n; p++) { T av = SA, bv = B[p]; BODY; } \
  else for (uintptr_t p = 0; p < n; p++) { T av = SA, bv = SB; BODY; } } while (0)
 if (aok && bok && nobig) {
  if (fdom && (!atray || va->type == love_R) && (!btray || vb->type == love_R)) {
   flo_t sa = atray ? 0 : toflo(a), sb = btray ? 0 : toflo(b);
   flo_t *ap = atray ? (flo_t*) tray_data(va) : 0, *bp = btray ? (flo_t*) tray_data(vb) : 0;
   if (cmpf) { intptr_t *rp = (intptr_t*) tray_data(r);
    #define VBF(E) VBL(flo_t, ap, bp, sa, sb, rp[p] = (E) ? 1 : 0)
    switch (op) { case vop_lt: VBF(av<bv); return; case vop_le: VBF(av<=bv); return;
      case vop_gt: VBF(av>bv); return; case vop_ge: VBF(av>=bv); return;
      case vop_eq: VBF(same_flo(av,bv)); return; }   // a NaN is (), = holds over it
    #undef VBF
   } else { flo_t *rp = (flo_t*) tray_data(r);
    #define VBF(E) VBL(flo_t, ap, bp, sa, sb, rp[p] = (E))
    switch (op) { case vop_add: VBF(av+bv); return; case vop_sub: VBF(av-bv); return;
      case vop_mul: VBF(av*bv); return; case vop_quot: VBF(av/bv); return;
      case vop_fquot: VBF(love_trunc(av/bv)); return; case vop_rem: VBF(bv==0?av:love_fmod(av,bv)); return;
      case vop_max: VBF(av>bv?av:bv); return; case vop_min: VBF(av<bv?av:bv); return; }
    #undef VBF
   }
  } else if (fdom && (!atray || va->type <= love_R) && (!btray || vb->type <= love_R)) {
   // an int tray on a side, a mask most often: widened in the loop
   bool az = atray && va->type == love_Z, bz = btray && vb->type == love_Z;
   flo_t sa = atray ? 0 : toflo(a), sb = btray ? 0 : toflo(b);
   flo_t *af = atray && !az ? (flo_t*) tray_data(va) : 0, *bf = btray && !bz ? (flo_t*) tray_data(vb) : 0;
   intptr_t *ai = az ? (intptr_t*) tray_data(va) : 0, *bi = bz ? (intptr_t*) tray_data(vb) : 0;
   #define VBX(AV, BV, BODY) for (uintptr_t p = 0; p < n; p++) { flo_t av = (AV), bv = (BV); BODY; }
   #define VBM(BODY) do { \
    if (az && bz) VBX((flo_t) ai[p], (flo_t) bi[p], BODY) \
    else if (az && bf) VBX((flo_t) ai[p], bf[p], BODY) \
    else if (az) VBX((flo_t) ai[p], sb, BODY) \
    else if (af) VBX(af[p], (flo_t) bi[p], BODY) \
    else VBX(sa, (flo_t) bi[p], BODY) } while (0)
   if (cmpf) {                     // an int against a float exactly, never through the float
    intptr_t *rp = (intptr_t*) tray_data(r);
    bool const xi = az || (!atray && !gemp(a)), yi = bz || (!btray && !gemp(b));
    intptr_t const sia = !atray && xi ? toint(a) : 0, sib = !btray && yi ? toint(b) : 0;
    for (uintptr_t p = 0; p < n; p++) {
     intptr_t const x = ai ? ai[p] : sia, y = bi ? bi[p] : sib;
     flo_t const xf = af ? af[p] : sa, yf = bf ? bf[p] : sb;
     rp[p] = (xi && yi ? vcmp_int(op, x, y) : xi ? vcmp_c(op, zf_cmp(x, yf))
            : yi ? vcmp_c(op, cmp_flip(zf_cmp(y, xf))) : vcmp_flo(op, xf, yf)) ? 1 : 0; }
    return;
   } else { flo_t *rp = (flo_t*) tray_data(r);
    #define VBF(E) VBM(rp[p] = (E))
    switch (op) { case vop_add: VBF(av+bv); return; case vop_sub: VBF(av-bv); return;
      case vop_mul: VBF(av*bv); return; case vop_quot: VBF(av/bv); return;
      case vop_fquot: VBF(love_trunc(av/bv)); return; case vop_rem: VBF(bv==0?av:love_fmod(av,bv)); return;
      case vop_max: VBF(av>bv?av:bv); return; case vop_min: VBF(av<bv?av:bv); return; }
    #undef VBF
   }
   #undef VBM
   #undef VBX
  } else if (!fdom && (!atray || va->type == love_Z) && (!btray || vb->type == love_Z)) {
   intptr_t sia = atray ? 0 : toint(a),
            sib = btray ? 0 : toint(b),
            *ap = atray ? (intptr_t*) tray_data(va) : 0, *bp = btray ? (intptr_t*) tray_data(vb) : 0,
            *rp = (intptr_t*) tray_data(r);   // love_Z, arithmetic or mask
   if (cmpf) {
    #define VBF(E) VBL(intptr_t, ap, bp, sia, sib, rp[p] = (E) ? 1 : 0)
    switch (op) { case vop_lt: VBF(av<bv); return; case vop_le: VBF(av<=bv); return;
      case vop_gt: VBF(av>bv); return; case vop_ge: VBF(av>=bv); return; case vop_eq: VBF(av==bv); return; }
    #undef VBF
   } else {
    #define VBF(E) VBL(intptr_t, ap, bp, sia, sib, rp[p] = (E))
    switch (op) {
      case vop_add: VBF((intptr_t)((uintptr_t)av+(uintptr_t)bv)); return;
      case vop_sub: VBF((intptr_t)((uintptr_t)av-(uintptr_t)bv)); return;
      case vop_mul: VBF((intptr_t)((uintptr_t)av*(uintptr_t)bv)); return;
      case vop_quot: case vop_fquot: VBF((bv==0||(av==INTPTR_MIN&&bv==-1))?0:av/bv); return;
      case vop_rem: VBF(bv==0?av:(av==INTPTR_MIN&&bv==-1)?0:av%bv); return;
      case vop_max: VBF(av>bv?av:bv); return; case vop_min: VBF(av<bv?av:bv); return;
      case vop_band: VBF(av&bv); return; case vop_bor: VBF(av|bv); return; case vop_bxor: VBF(av^bv); return;
      case vop_bsl: VBF(vshift(1, av, bv)); return; case vop_bsr: VBF(vshift(0, av, bv)); return; } } } }
    #undef VBF
 #undef VBL
 struct bcast w; bc_open(&w, va, vb, R, r->shape);
 bool cmp = op >= vop_lt;
 // a bignum scalar demotes by low bits for arithmetic, but compares exactly by its sign
 flo_t sa = atray ? 0 : toflo(a), sb = btray ? 0 : toflo(b);
 intptr_t ia = atray ? 0 : toint(a), ib = btray ? 0 : toint(b);
 bool abig = !atray && bigp(a), bbig = !btray && bigp(b);   // at most one
 int asign = abig ? (big(a)->slen < 0 ? -1 : 1) : 0,
     bsign = bbig ? (big(b)->slen < 0 ? -1 : 1) : 0;
 // a side exact (an int element or scalar, or a bignum) against a float side compares exactly
 bool const xi = atray ? va->type == love_Z : !gemp(a), yi = btray ? vb->type == love_Z : !gemp(b);
 for (uintptr_t p = 0; p < n; p++, bc_step(&w)) {
  intptr_t oa = w.oa, ob = w.ob;
  if (fdom) {
   flo_t av = atray ? tray_get_flo(va, oa) : sa, bv = btray ? tray_get_flo(vb, ob) : sb;
   if (cmp && xi != yi) {
    int const c = xi ? (abig ? int_flo_cmp(a, bv) : zf_cmp(atray ? tray_get_int(va, oa) : ia, bv))
                     : (bbig ? int_flo_cmp(b, av) : zf_cmp(btray ? tray_get_int(vb, ob) : ib, av));
    tray_put_int(r, p, vcmp_c(op, xi ? c : cmp_flip(c)) ? 1 : 0); }
   else if (cmp) tray_put_int(r, p, vcmp_flo(op, av, bv) ? 1 : 0);
   else tray_put_flo(r, p, vop_flo(op, av, bv)); }
  else {
   intptr_t av = atray ? tray_get_int(va, oa) : ia, bv = btray ? tray_get_int(vb, ob) : ib;
   if (cmp) {                                    // a - b ~ asign, or -bsign
    intptr_t t = (abig || bbig) ? vcmp_sign(op, abig ? asign : -bsign) : vcmp_int(op, av, bv);
    tray_put_int(r, p, t ? 1 : 0); }
   else tray_put_int(r, p, vop_int(op, av, bv)); } } }

// `/` over ints goes float when some element divides inexactly, `//` when some divisor is 0,
// as the scalars do; only after conformance
static love_noinline bool vquot_needs_float(int op, word a, word b) {
 bool atray = trayp(a), btray = trayp(b);
 if (op == vop_fquot && !btray) return b == putcharm(0);
 if ((!atray && bigp(a)) || (!btray && bigp(b))) return true;
 struct tray *va = atray ? tray(a) : 0, *vb = btray ? tray(b) : 0;
 uintptr_t R, n = bshape(a, b, &R), shp[maxrank];
 bshape_put(shp, R, a, b);
 struct bcast w; bc_open(&w, va, vb, R, shp);
 intptr_t ia = atray ? 0 : toint(a), ib = btray ? 0 : toint(b);
 for (uintptr_t p = 0; p < n; p++, bc_step(&w)) {
  intptr_t oa = w.oa, ob = w.ob;
  intptr_t av = atray ? tray_get_int(va, oa) : ia, bv = btray ? tray_get_int(vb, ob) : ib;
  if (bv == 0 || (op == vop_quot && (bv == -1 ? av == INTPTR_MIN : av % bv != 0))) return true; }
 return false; }

lvm(lvm_vbin) {
 int op = (int) g->b;
 word a = Sp[0], b = Sp[1];
 word own = own_of(trayp, a, b);                             // an answer only loads have passed
 g->fresh = 0;
 bool atray = trayp(a), btray = trayp(b);
 // complex first, as a complex scalar isn't isnum; with love_O, the love_O lane wins
 if (((atray && tray(a)->type == love_C) || (btray && tray(b)->type == love_C) || twinp(a) || twinp(b))
     && !(atray && tray(a)->type == love_O) && !(btray && tray(b)->type == love_O)) {
  if (vop_bitp(op)) love_musttail return Push(ZeroPoint);   // no bits on a complex
  g->b = (word) (op); love_musttail return Ap(lvm_cbin, g); }
 if (((atray && coinp(b)) || (btray && coinp(a))) && !vop_bitp(op)) {   // a coin: the object lane, per cell
  g->b = (word) (op); love_musttail return Ap(lvm_obin, g); }
 if (!(atray || isnum(a)) || !(btray || isnum(b)))
  love_musttail return Push(op == vop_eq ? zero : ZeroPoint);   // `=` is boolean: 0, not ()
 if ((atray && tray(a)->type == love_O) || (btray && tray(b)->type == love_O)) {
  // boxed cells are not the word lane: the bits refused whole, not per element
  if (vop_bitp(op)) love_musttail return Push(ZeroPoint);
  g->b = (word) (op); love_musttail return Ap(lvm_obin, g); }
 // the max element type; a scalar int never widens an int tray, a scalar float goes float
 int ta = atray ? (int) tray(a)->type : gemp(a) ? (int) love_R : (int) love_Z,
     tb = btray ? (int) tray(b)->type : gemp(b) ? (int) love_R : (int) love_Z,
     ct = ta > tb ? ta : tb;
 bool fdom = ct >= love_R, cmp = op >= vop_lt;
 if (vop_bitp(op) && fdom) love_musttail return Push(ZeroPoint);   // no bits on a gem
 uintptr_t R, n = bshape(a, b, &R);
 if (n == (uintptr_t) -1) love_musttail return Push(op == vop_eq ? zero : ZeroPoint);
 if ((op == vop_quot || op == vop_fquot) && !fdom && vquot_needs_float(op, a, b)) fdom = true, ct = love_R;
 enum tray_type rt = cmp ? love_Z : (enum tray_type) ct;   // a compare: a Z mask
 uintptr_t bytes = tray_bytes(rt, R, n);
 struct tray *r = own && tray(own)->type == rt && tray(own)->rank == R && tray_nelem(tray(own)) == n ? tray(own) : 0;
 if (!r) {                                                   // the whole shape and type, else a new one
  Have(b2w(bytes));
  a = Sp[0], b = Sp[1];                                      // re-read post-Have
  r = ini_tray((struct tray*) Hp, rt, R); Hp += b2w(bytes);
  bshape_put(r->shape, R, a, b); }
 vbin_fill(r, a, b, op, fdom);                               // each cell read before it is written
 fresh_set(word(r));
 love_musttail return Push(word(r)); }

// pow, atan2 and the like, broadcasting: lvm_vbin's float twin
static love_noinline void vmap2_fill(struct tray *r, word a, word b, flo_t (*fn)(flo_t, flo_t)) {
 uintptr_t R = r->rank, n = tray_nelem(r);
 bool atray = trayp(a), btray = trayp(b);
 struct tray *va = atray ? tray(a) : 0, *vb = btray ? tray(b) : 0;
 struct bcast w; bc_open(&w, va, vb, R, r->shape);
 flo_t sa = atray ? 0 : toflo(a), sb = btray ? 0 : toflo(b);
 for (uintptr_t p = 0; p < n; p++, bc_step(&w)) {
  intptr_t oa = w.oa, ob = w.ob;
  flo_t av = atray ? tray_get_flo(va, oa) : sa, bv = btray ? tray_get_flo(vb, ob) : sb;
  tray_put_flo(r, p, fn(av, bv)); } }

lvm(lvm_vmap2) {
 flo2 fn = (flo2) (uintptr_t) g->b;
 word a = Sp[0], b = Sp[1];
 bool atray = trayp(a), btray = trayp(b);
 if (!(atray || isnum(a)) || !(btray || isnum(b)))
  love_musttail return Push(ZeroPoint);
 uintptr_t R, n = bshape(a, b, &R);
 if (n == (uintptr_t) -1) love_musttail return Push(ZeroPoint);
 uintptr_t bytes = tray_bytes(love_R, R, n);
 Have(b2w(bytes));
 a = Sp[0], b = Sp[1];                                       // re-read post-Have
 struct tray *r = ini_tray((struct tray*) Hp, love_R, R); Hp += b2w(bytes);
 bshape_put(r->shape, R, a, b);
 vmap2_fill(r, a, b, fn);
 love_musttail return Push(word(r)); }

flo_t love_fmod(flo_t a, flo_t b) {
 return a - love_trunc(a / b) * b; }
