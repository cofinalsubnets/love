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

// (iota n): 0..n-1, the array twin of `jot`
lvm(lvm_iota) {
 word nx = Sp[0];
 if (packp(nx) && tray(nx)->rank && tray(nx)->type <= love_R) love_musttail return Ap(lvm_where, g);
 if (!charmp(nx) || getcharm(nx) < 0) love_musttail return Answer(ZeroPoint);
 uintptr_t n = (uintptr_t) getcharm(nx),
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
