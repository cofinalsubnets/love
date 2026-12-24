// tablet.c -- tablets (open-addressed maps), peep/pin over every collection and a cask's raw
// slots; how values relate: equality, the value hash, order and sort; the native-install seam
#include "love.h"
#include <string.h>
#if __STDC_HOSTED__
#include <stdio.h>
#include <stdlib.h>
#endif
// a tray key -> a row-major offset, -1 for wrong rank or out of bounds. by value: an &local
// costs the tail jump
static love_inline intptr_t tray_off(struct tray *v, word k) {
 if (v->rank == 1 && charmp(k)) {
  intptr_t ix = getcharm(k);
  return ix >= 0 && ix < (intptr_t) v->shape[0] ? ix : -1; }
 if (!chainp(k)) return -1;
 uintptr_t a = 0, o = 0;
 for (word l = k;; l = B(l)) {
  if (!chainp(l)) return a == v->rank ? (intptr_t) o : -1;
  word ki = A(l);
  if (a >= v->rank || !charmp(ki)) return -1;
  intptr_t ix = getcharm(ki);
  if (ix < 0 || ix >= (intptr_t) v->shape[a]) return -1;
  o = o * v->shape[a] + (uintptr_t) ix, a++; } }
#define map_hint_max (1u << 24)        // where (tablet n)'s hint saturates
static love_noinline struct g *map_grow(struct g *g);
static love_noinline word mapdel(struct g *g, word m, word k, word dflt);
// k's slot, or the first empty one on its chain: load < 3/4 keeps an empty slot to stop at.
// a compare refused room reads unequal, its ask in g->b for a caller that cleared it first
uintptr_t map_probe(struct g *g, word m, word k, bool *found) {
 uintptr_t mask = map_cap(m) - 1, i = hash(g, k) & mask;
 word *s = map_slots(m);
 for (;; i = (i + 1) & mask) {
  word sk = s[2 * i];
  if (sk == map_gap) return *found = false, i;
  if (eql(g, k, sk)) return *found = true, i; } }

word mapget(struct g *g, word dflt, word k, word m) {
 bool found; uintptr_t i = map_probe(g, m, k, &found);
 return found ? map_slots(m)[2 * i + 1] : dflt; }

// the layered global read, books head-first; a sentinel miss, as a stored () must shadow.
// ev.l's gv is the twin: keep them in step
word stacklook(struct g *g, word dflt, word k) {
 static union u const miss[1];
 for (word c = g->stack; chainp(c); c = B(c)) {
  word v = mapget(g, word(miss), k, A(c));
  if (v != word(miss)) return v; }
 return dflt; }

// each layer's macro table rides its [zero] slot; a miss answers 0
word stacklook_macro(struct g *g, word k) {
 static union u const miss[1];
 for (word c = g->stack; chainp(c); c = B(c)) {
  word mt = mapget(g, word(miss), zero, A(c));
  if (mt == word(miss)) continue;
  word v = mapget(g, word(miss), k, mt);
  if (v != word(miss)) return v; }
 return 0; }

// an empty backing of cap slots (a power of two) at b, reserved by the caller
union u *map_fill_back(union u *b, uintptr_t cap) {
 for (uintptr_t i = 0; i < cap; i++) b[2 * i].x = map_gap, b[2 * i + 1].x = zero;
 return tagthread(b, 2 * cap); }

// double the backing of the map at sp[2]; the header never moves, so aliases hold
static love_noinline struct g *map_grow(struct g *g) {
 uintptr_t ncap = 2 * map_cap(g->sp[2]);
 if (!ok(g = have(g, map_back_words(ncap)))) return g;
 word m = g->sp[2];                                 // after GC
 union u *nb = map_fill_back((union u*) g->hp, ncap);
 g->hp += map_back_words(ncap);
 word *os = map_slots(m), *ns = ptr(nb);
 uintptr_t ocap = map_cap(m), nlen = 0, nmask = ncap - 1;
 for (uintptr_t j = 0; j < ocap; j++) {
  word k = os[2 * j];
  if (k == map_gap) continue;
  uintptr_t i = hash(g, k) & nmask;
  while (ns[2 * i] != map_gap) i = (i + 1) & nmask;
  ns[2 * i] = k, ns[2 * i + 1] = os[2 * j + 1], nlen++; }
 tablet(m)->back = (word) nb, tablet(m)->len = nlen, tablet(m)->cap = ncap;
 gen_wb(g, m, (word) nb);
 return g; }

// (put k v map) in place; a new key past the load grows (may GC). leaves the map at sp[2]
love_noinline struct g *mapput(struct g *g) {
 if (!ok(g)) return g;
 bool found;
 g->b = 0;
 uintptr_t i = map_probe(g, g->sp[2], g->sp[0], &found);
 if (!g->b && !found && (map_len(g->sp[2]) + 1) * 4 >= map_cap(g->sp[2]) * 3 && ok(g = map_grow(g)))
  i = map_probe(g, g->sp[2], g->sp[0], &found);
 if (!ok(g)) return g;
 if (g->b) return core_of(g)->scare = (intptr_t) g->b, encode(g, status_scare);
 if (found) {
  gen_wb(g, map_back(g->sp[2]), g->sp[1]);
  return map_slots(g->sp[2])[2 * i + 1] = g->sp[1], g->sp += 2, g; }
 word *s = map_slots(g->sp[2]);
 s[2 * i] = g->sp[0], s[2 * i + 1] = g->sp[1];
 gen_wb(g, map_back(g->sp[2]), g->sp[0]);
 gen_wb(g, map_back(g->sp[2]), g->sp[1]);
 map_len_set(g->sp[2], map_len(g->sp[2]) + 1);
 return g->sp += 2, g; }

// delete k by backward shift, no tombstones; dflt when absent. no allocation
static love_noinline word mapdel(struct g *g, word m, word k, word dflt) {
 bool found;
 uintptr_t i = map_probe(g, m, k, &found);
 if (!found) return dflt;
 word *s = map_slots(m);
 uintptr_t mask = map_cap(m) - 1;
 for (uintptr_t j = i;;) {
  j = (j + 1) & mask;
  if (s[2 * j] == map_gap) break;
  uintptr_t h = hash(g, s[2 * j]) & mask;            // its ideal slot
  bool gap = i <= j ? (h <= i || h > j) : (h <= i && h > j);   // h not in (i, j]
  if (gap) {
   s[2 * i] = s[2 * j], s[2 * i + 1] = s[2 * j + 1];
   gen_wb(g, map_back(m), s[2 * i]), gen_wb(g, map_back(m), s[2 * i + 1]);
   i = j; } }
 s[2 * i] = map_gap, s[2 * i + 1] = zero;
 map_len_set(m, map_len(m) - 1);
 return m; }

// a fresh empty map onto sp[0], lvm_tablet's shape
struct g *map_new(struct g *g) {
 uintptr_t cap = map_min_cap, nb = map_back_words(cap);
 if (!ok(g = have(g, nb + tab_req))) return g;
 union u *b = map_fill_back(cell(g->hp), cap);
 word h = ini_tablet(cell(g->hp + nb), (word) b, ++g->next_serial, 0, cap);
 g->hp += nb + tab_req;
 return push(g, 1, h); }

// (tablet n): a fresh map presized so n keys never rehash
lvm(lvm_tablet) {
 intptr_t raw = charmp(Sp[0]) ? getcharm(Sp[0]) : 0;
 uintptr_t hint = raw <= 0 ? 0 : (uintptr_t) raw > map_hint_max ? map_hint_max : (uintptr_t) raw,
           cap = map_min_cap;
 while (cap * 3 <= hint * 4) cap *= 2;
 uintptr_t nb = map_back_words(cap);
 Have(nb + tab_req);
 union u *b = map_fill_back(cell(Hp), cap);
 Sp[0] = ini_tablet(cell(Hp + nb), (word) b, ++g->next_serial, 0, cap);
 Hp += nb + tab_req; love_musttail return Next(1); }

// (m k): lookup, () if absent
lvm(data_tab_apply) {
 g->b = 0;
 word v = mapget(g, ZeroPoint, Sp[0], (word) Ip);   // a miss is (), not 0
 if (g->b) WalkOom()
 Ip = cell(*++Sp), *Sp = v;
 love_musttail return Continue(); }

op11(lvm_tabp, tabp(Sp[0]) ? putcharm(1) : zero)

// FIXME this predicate is confusing, let's try and remove it
// (lit? x): kind >= KTablet -- tablets, closures, nifs, casks, ports; never a coin
lvm(lvm_litp) {
 word x = Sp[0];
 bool lit = !coinp(x) && kind(x) >= KTablet;
 Sp[0] = lit ? putcharm(1) : zero;
 love_musttail return Next(1); }
// (hot? x): a cask, a vat or a port
op11(lvm_hotp, (caskp(Sp[0]) || vatp(Sp[0]) || iop(Sp[0])) ? putcharm(1) : zero)

lvm(lvm_dig) {
 Sp[0] = putcharm(hash(g, Sp[0]));
 love_musttail return Next(1); }

// (peep tray idx d), idx an int tray: the gather, idx's shape in the tray's kind, a miss d. a
// complex or object tray, a float index or a non-number d answer d whole
static love_noinline void gather_fill(struct tray *r, struct tray *v, struct tray *ki, flo_t zf, intptr_t zi) {
 uintptr_t n = tray_nelem(r), m = tray_nelem(v);
 intptr_t *k = tray_data(ki);                          // ki is love_Z
 if (r->type == love_R) { flo_t *d = tray_data(r), *s = tray_data(v);
  for (uintptr_t i = 0; i < n; i++) { intptr_t j = k[i]; d[i] = j >= 0 && (uintptr_t) j < m ? s[j] : zf; } }
 else { intptr_t *d = tray_data(r), *s = tray_data(v);
  for (uintptr_t i = 0; i < n; i++) { intptr_t j = k[i]; d[i] = j >= 0 && (uintptr_t) j < m ? s[j] : zi; } } }
static lvm(lvm_gather) {
 word z = Sp[2];
 struct tray *v = tray(Sp[0]), *ki = tray(Sp[1]);
 if (v->type > love_R || ki->type >= love_R || !(charmp(z) || gemp(z))) love_musttail return Answerp(2, z);
 flo_t zf = charmp(z) ? (flo_t) getcharm(z) : gem_get(z);
 intptr_t zi = charmp(z) ? getcharm(z) : (intptr_t) zf;
 int type = v->type == love_R ? love_R : love_Z;
 uintptr_t rank = ki->rank, n = tray_nelem(ki), bytes = tray_bytes(type, rank, n);
 Have(b2w(bytes));
 v = tray(Sp[0]), ki = tray(Sp[1]);
 struct tray *r = (struct tray*) Hp;
 Hp += b2w(bytes);
 ini_tray(r, type, rank);
 for (uintptr_t i = 0; i < rank; i++) r->shape[i] = ki->shape[i];
 gather_fill(r, v, ki, zf, zi);
 love_musttail return Answerp(2, word(r)); }
// (t k): a tray applied indexes, as (peep t k ()): an index, or [i j ..] by axis, its element;
// an int tray of indices gathers, () if any misses; else ()
lvm(data_tray_apply) {
 word k = Sp[0], z = ZeroPoint;
 struct tray *v = tray(word(Ip));
 if (trayp(k)) {
  struct tray *ki = tray(k);
  uintptr_t n = tray_nelem(ki), m = tray_nelem(v);
  bool in = v->type <= love_R && ki->type < love_R;
  intptr_t *ix = in ? tray_data(ki) : 0;
  for (uintptr_t i = 0; in && i < n; i++) in = ix[i] >= 0 && (uintptr_t) ix[i] < m;
  if (in) {
   int type = v->type == love_R ? love_R : love_Z;
   uintptr_t rank = ki->rank, bytes = tray_bytes(type, rank, n);
   Have(b2w(bytes));
   v = tray(word(Ip)), ki = tray(Sp[0]);
   struct tray *r = (struct tray*) Hp;
   Hp += b2w(bytes);
   ini_tray(r, type, rank);
   for (uintptr_t i = 0; i < rank; i++) r->shape[i] = ki->shape[i];
   gather_fill(r, v, ki, 0.0, 0);
   z = word(r); } }
 else {
  intptr_t o = tray_off(v, k); uintptr_t off = (uintptr_t) o;
  if (o >= 0 && v->type == love_O) z = tray_get_obj(v, off);
  else if (o >= 0 && v->type == love_C) {
   Have(twin_req); v = tray(word(Ip));
   flo_t *fp = tray_data(v);
   z = mk_twin(&Hp, fp[2*off], fp[2*off+1]); }
  else if (o >= 0) { word _res; Have(box_req); v = tray(word(Ip));
   if (v->type >= love_R) emit_gem(_res, tray_get_flo(v, off));
   else emit_int(_res, tray_get_int(v, off));
   z = _res; } }
 Ip = cell(*++Sp), *Sp = z;
 love_musttail return Continue(); }
// (pin tray idx vals): the scatter into a fresh copy, a later index winning, out of range
// skipped. vals a number or a numeric tray idx's length, else the tray unchanged
static bool scatter_ok(struct tray *v, struct tray *ki, word z) {
 bool zt = trayp(z);
 return v->type <= love_R && ki->type < love_R
     && (zt ? tray(z)->type <= love_R && tray_nelem(tray(z)) == tray_nelem(ki) : (charmp(z) || gemp(z))); }
// ..its writes into r, fresh or a vat's
static void scatter_fill(struct tray *r, struct tray *ki, word z) {
 bool zt = trayp(z);
 uintptr_t n = tray_nelem(ki), m = tray_nelem(r);
 intptr_t *k = tray_data(ki);
 struct tray *zv = zt ? tray(z) : 0;
 flo_t zf = zt ? 0 : charmp(z) ? (flo_t) getcharm(z) : gem_get(z);
 intptr_t zi = zt ? 0 : charmp(z) ? getcharm(z) : (intptr_t) zf;
 bool zr = zt && zv->type == love_R;
 if (r->type == love_R) { flo_t *d = tray_data(r);
  for (uintptr_t i = 0; i < n; i++) { intptr_t j = k[i]; if (j >= 0 && (uintptr_t) j < m)
   d[j] = !zt ? zf : zr ? ((flo_t*) tray_data(zv))[i] : (flo_t) ((intptr_t*) tray_data(zv))[i]; } }
 else { intptr_t *d = tray_data(r);
  for (uintptr_t i = 0; i < n; i++) { intptr_t j = k[i]; if (j >= 0 && (uintptr_t) j < m)
   d[j] = !zt ? zi : zr ? (intptr_t) ((flo_t*) tray_data(zv))[i] : ((intptr_t*) tray_data(zv))[i]; } } }
static lvm(lvm_scatter) {
 if (!scatter_ok(tray(Sp[0]), tray(Sp[1]), Sp[2])) love_musttail return Answerp(2, Sp[0]);
 uintptr_t req = b2w(love_tray_bytes(tray(Sp[0])));
 Have(req);
 struct tray *r = (struct tray*) Hp; Hp += req;
 memcpy(r, tray(Sp[0]), love_tray_bytes(tray(Sp[0])));
 scatter_fill(r, tray(Sp[1]), Sp[2]);
 love_musttail return Answerp(2, word(r)); }
// (vat t): a numeric tray's copy, that pin writes in place; a vat's tray copied too; else ()
lvm(lvm_vatnew) {
 struct tray *t = tray_of(Sp[0]);
 if (!t || t->type == love_O) { Sp[0] = ZeroPoint; love_musttail return Next(1); }
 uintptr_t tb = love_tray_bytes(t), treq = b2w(tb), breq = Width(struct vat) + Width(struct tag);
 Have(treq + breq);
 t = tray_of(Sp[0]);                            // post-Have
 struct tray *c = (struct tray*) Hp; Hp += treq;
 memcpy(c, t, tb);
 union u *k = (union u*) Hp; Hp += breq;
 vat(k)->ap = lvm_vat, vat(k)->tray = c;
 tagthread(k, Width(struct vat));
 Sp[0] = word(k);
 love_musttail return Next(1); }

lvm(lvm_peep) {                                // (peep coll key default)
 if (vatp(Sp[0])) Sp[0] = word(vat(Sp[0])->tray);   // a vat reads as its tray
 word x = Sp[0], k = Sp[1], z = Sp[2], n;
 if (caskp(x)) {
  struct str *s = cask(x)->str;
  if (charmp(k) && (n = getcharm(k)) >= 0 && n < (word) len(s))
   z = putcharm((unsigned char) txt(s)[n]); }
 else if (tabp(x)) {
  g->b = 0, z = mapget(g, z, k, x);
  if (g->b) WalkOom() }
 else if (evenp(x) && datp(x)) switch (typ(x)) {
  default: break;
  case DGem:                                    // a scalar: a zero key derefs to itself
  case DBig:
  case DTwin:
   if (zerop(k)) z = x;
   break;
  case DTray: {
   struct tray *v = tray(x);
   if (trayp(k)) love_musttail return Ap(lvm_gather, g);
   intptr_t o = tray_off(v, k); uintptr_t off = (uintptr_t) o; bool ok = o >= 0;
   if (ok && v->type == love_O) z = tray_get_obj(v, off);
   else if (ok && v->type == love_C) {
    Have(twin_req); v = tray(Sp[0]);
    flo_t *fp = tray_data(v);
    z = mk_twin(&Hp, fp[2*off], fp[2*off+1]); }
   else if (ok) { word _res; Have(box_req); v = tray(Sp[0]);
    if (v->type >= love_R) emit_gem(_res, tray_get_flo(v, off));
    else emit_int(_res, tray_get_int(v, off));
    z = _res; }
   break; }
  case DString:
   // txt is signed: the cast keeps a high byte from sign-extending
   if (charmp(k) && (n = getcharm(k)) >= 0 && n < (word) len(x))
    z = putcharm((unsigned char) txt(x)[n]);
   break;
  case DChain:
   if (charmp(k) && (n = getcharm(k)) >= 0) {
    while (n-- && chainp(x = B(x)));
    if (chainp(x)) z = A(x); } }
 love_musttail return Answerp(2, z); }

// (pin coll key val): a map, cask or vat in place; text, a chain or a tray answer a fresh one.
// out of range or wrong kind answers coll unchanged
lvm(lvm_pin) {
 word x = Sp[0], n;
 if (tabp(x)) {
  Sp[0] = Sp[1], Sp[1] = Sp[2], Sp[2] = x;       // mapput's (key val coll)
  LvmCall(g, mapput) }
 if (caskp(x)) {
  if (charmp(Sp[1]) && charmp(Sp[2]) && (n = getcharm(Sp[1])) >= 0 && n < (word) len(cask(x)->str))
   txt(cask(x)->str)[n] = (char) getcharm(Sp[2]);
  love_musttail return Answerp(2, x); }
 if (vatp(x)) {                                  // an index or an int tray of them, as a tray's pin
  struct tray *v = vat(x)->tray;
  if (trayp(Sp[1])) { if (scatter_ok(v, tray(Sp[1]), Sp[2])) scatter_fill(v, tray(Sp[1]), Sp[2]); }
  else if ((n = tray_off(v, Sp[1])) >= 0) tray_put(v, (uintptr_t) n, Sp[2]);
  love_musttail return Answerp(2, x); }
 if (evenp(x) && datp(x)) switch (typ(x)) {
  default: break;
  case DString: {
   if (!charmp(Sp[1]) || !charmp(Sp[2])) break;
   if ((n = getcharm(Sp[1])) < 0 || n >= (word) len(x)) break;
   uintptr_t sz = len(x), req = str_width(sz);
   Have(req);
   struct str *s = ini_str(str(Hp), sz); Hp += req;
   memcpy(s->bytes, txt(Sp[0]), sz);             // re-read: the Have may move it
   s->bytes[n] = (char) getcharm(Sp[2]);
   love_musttail return Answerp(2, word(s)); }
  case DChain: {                                 // the prefix copied, the tail shared
   if (!charmp(Sp[1]) || (n = getcharm(Sp[1])) < 0 || n >= (word) llen(x)) break;
   Have((uintptr_t) (n + 1) * Width(struct chain));
   struct chain *w = (struct chain*) Hp, *base = w;
   Hp += (uintptr_t) (n + 1) * Width(struct chain);
   word l = Sp[0];
   for (word i = 0; i < n; i++, w++, l = B(l)) ini_chain(w, A(l), word(w + 1));
   ini_chain(w, Sp[2], B(l));                    // the pinned cell, then the old tail
   love_musttail return Answerp(2, word(base)); }
  case DTray: {
   if (trayp(Sp[1])) love_musttail return Ap(lvm_scatter, g);
   intptr_t o = tray_off(tray(x), Sp[1]);
   if (o < 0) break;
   uintptr_t req = b2w(love_tray_bytes(tray(x)));
   Have(req);
   struct tray *v = (struct tray*) Hp; Hp += req;
   memcpy(v, tray(Sp[0]), love_tray_bytes(tray(Sp[0])));
   if (!tray_put(v, (uintptr_t) o, Sp[2])) { Hp -= req; break; }   // a non-number into a numeric tray
   love_musttail return Answerp(2, word(v)); } }
 love_musttail return Answerp(2, x); }

// (pull coll key default): remove key from a map, answering its value or default
lvm(lvm_pull) {
 word coll = Sp[0], v = Sp[2];
 if (tabp(coll)) {
  g->b = 0, v = mapget(g, Sp[2], Sp[1], coll);
  if (!g->b) mapdel(g, coll, Sp[1], Sp[2]);
  if (g->b) WalkOom() }
 love_musttail return Answerp(2, v); }

lvm(lvm_keys) {
 intptr_t list = ZeroPoint;
 if (tabp(Sp[0])) {
  uintptr_t cap = map_cap(Sp[0]), n = map_len(Sp[0]);
  Have(n * Width(struct chain));
  struct chain *chains = (struct chain*) Hp;
  Hp += n * Width(struct chain);
  word *s = map_slots(Sp[0]);                    // after Have
  for (uintptr_t i = cap; i;)
   if (s[2 * --i] != map_gap)
    ini_chain(chains, s[2 * i], list), list = (intptr_t) chains, chains++; }
 Sp[0] = list;
 love_musttail return Next(1); }

// an out-of-pool word hashes by its image seat, so native keys order alike in every build;
// without one, by its offset from an anchor on its own side of .rodata
static const char hash_base[1] = {0};
static intptr_t oop_key(word x) {
 intptr_t s = image_seat(x);
 return s >= 0 ? s : (uintptr_t) x < (uintptr_t) hash_base ? (intptr_t) x - (intptr_t) hash_base
                                                         : (intptr_t) x - (intptr_t) __start_love_nifs; }
// hash_at (below) is this walk continued on a live worklist; a leaf settles here, no scratch
uintptr_t hash(struct g *g, intptr_t x) {
 if (charmp(x)) return rot(x*mix);
 uintptr_t t; word src;
 if (!chainp(x) && hash_leaf(g, x, &t, &src) != 3) return t;
 return hash_at(g, x); }

// a function hashes as fn_eq (below) reads it, GC-stable: its thread's words, a self-pointer
// by offset, a partial its base and captures, a carrier its length, out of pool oop_key.
// d levels of heap words fold their leaf hash, deeper a 2; only a prefix is read
static uintptr_t fn_hash_d(struct g *g, word x, int d);
static uintptr_t fn_word(struct g *g, word v, int d) {
 uintptr_t t; word src;
 if (!d || (datp(v) && typ(v) == DChain)) return 2;
 if (!datp(v)) return fn_hash_d(g, v, d - 1);
 return hash_leaf(g, v, &t, &src), t; }

static uintptr_t fn_hash(struct g *g, word x) { return fn_hash_d(g, x, 1); }
static uintptr_t fn_hash_d(struct g *g, word x, int d) {
 x = fn_meaning(g, x);
 if (!in_heap(g, x)) return rot(oop_key(x) * mix);
 union u *k = cell(x);
 struct tag *tg = ttag(g, k);
 uintptr_t h = mix;
 if (fn_carrier(k)) {
  for (union u *y = k; y < (union u*) tg; y++) h ^= h * mix;
  return h; }
 if (fn_partialp(k)) {
  int n;
  union u *b = fn_base(k, &n);
  h = (fn_hash_d(g, (word) b, d) ^ (uintptr_t) n) * mix;
  for (int i = 0; i < n; i++) { word v = fn_arg(k, i, n); h = (h ^ (uintptr_t) (charmp(v) ? v : 2)) * mix; }
  return h; }
 word hd = (word) tag_head(tg), e = (word) tg;
 union u *z = (union u*) tg;
 h = (h ^ (uintptr_t) (z - k)) * mix;
 if (z - k > (d ? 32 : 8)) z = k + (d ? 32 : 8);
 for (union u *y = k; y < z; y++) {
  word v = y->x;
  if (!(v & 1) && !(v >= hd && v <= e)) { word m = fn_meaning(g, v); if (m >= hd && m <= e) v = m; }
  uintptr_t t = (v & 1) ? (uintptr_t) v
              : v >= hd && v <= e ? (uintptr_t) (v - x)
              : in_heap(g, v) ? fn_word(g, v, d) : (uintptr_t) oop_key(v);
  h = (h ^ t) * mix; }
 return h; }

// a box's bytes past its first word: that word is the kind's op, an address the load moves
// and every box of the kind shares, so the hash is the payload's alone
static uintptr_t box_hash(word x, uintptr_t len) {
 uintptr_t h = mix;
 for (uint8_t const *bs = (uint8_t const*) x + sizeof(word), *e = (uint8_t const*) x + len; bs < e; h ^= *bs++, h *= mix);
 return h; }
int hash_leaf(struct g *g, word x, uintptr_t *out, word *src) {
 if (charmp(x)) return *out = rot(x*mix), 0;
 if (!datp(x)) return *out = fn_hash(g, x), 0;
 switch (typ(x)) {
   case DChain: break;                            // hash_at spines a chain: a bug here
   case DMint: { uint64_t s = mint_serial(x); return *out = rot((uintptr_t) (sizeof(uintptr_t) < 8 ? s ^ s >> 32 : s) * mix), 0; }
   case DTab: { uint64_t s = map_serial(x); return *out = (uintptr_t) (sizeof(uintptr_t) < 8 ? s ^ s >> 32 : s), 0; }
   case DNom: return *out = nom(x)->dig, 0;        // the spelling's: a serial keys order to intern history
   case DTray: {
    // an object tray's header only: answer 3 and hash_at folds the cells, as = reads through
    bool obj = objtrayp(x);
    *out = box_hash(x, obj ? (uintptr_t) ((uint8_t*) tray_data(tray(x)) - (uint8_t*) x) : love_tray_bytes(tray(x)));
    return obj ? (*src = x, 3) : 0; }
   case DBig: return *out = box_hash(x, big_bytes(big(x))), 0;
   // a zero hashes as +0.0, since = holds -0.0 and 0.0 equal
   case DGem: { struct gem c = *gem(x);
    c.d = c.d == 0 ? 0 : c.d;
    return *out = box_hash((word) &c, gem_req * sizeof(word)), 0; }
   case DTwin: { struct twin c = *twin(x);
    c.dre = c.dre == 0 ? 0 : c.dre, c.dim = c.dim == 0 ? 0 : c.dim;
    return *out = box_hash((word) &c, twin_req * sizeof(word)), 0; }
   case DString: {
    uintptr_t n = len(x), h = mix;
    char const *bs = txt(x);
    while (n--) h ^= (uint8_t) *bs++, h *= mix;
    return *out = h, 0; } }
 __builtin_trap(); }

// the native finalizer: the header duplicates the code address (dead = out of pool, live = a
// forward). not hosted is a bare board alone
#if __STDC_HOSTED__
static void nat_free(struct g *g, void *p) { code_free(g, (char*) ((union u*) p)[0].ap); }
#endif

// FIXME doesn't belong in this file
// (nif code interp arity): emitted bytes -> a native closure, [hdr code|cur (ar) interp lvm_ret n
// (extras)]: lvm_ret at one offset either way, so the body is layout-blind. a decline answers
// the interp twin. nifx adds extras at Ip+32. code in the arena, or a heap string on a board
lvm(lvm_nifx) {                               // Sp[0]=code Sp[1]=interp Sp[2]=arity [Sp[3]=extras]
 int xtra = Ip->ap == lvm_nifx, nsp = xtra ? 3 : 2;   // nif tail-jumps here with Ip at its own word
 word codebuf = Sp[0];
 intptr_t ar = oddp(Sp[2]) ? getcharm(Sp[2]) : 0;
 if (!(strp(codebuf) || caskp(codebuf)) || ar < 1) love_musttail return Answerp(nsp, Sp[1]);
 uintptr_t n = len(bytes_of(codebuf));
 if (n == 0) love_musttail return Answerp(nsp, Sp[1]);
#ifdef __wasm__                                // no executable pages
 love_musttail return Answerp(nsp, Sp[1]);
#endif
 char *code;
#if __STDC_HOSTED__
 Have(10 + Width(struct fz));              // 10 covers every cell (5..8 words) + tag + fz
 code = code_install(g, txt(bytes_of(Sp[0])), n);   // reloaded: Have may move it
 if (!code) love_musttail return Answerp(nsp, Sp[1]);
#else
 Have(str_width(n) + 10);                     // RAM is executable
 struct str *s = ini_str(str(Hp), n); Hp += str_width(n);
 memcpy(txt(s), txt(bytes_of(Sp[0])), n);
 __builtin___clear_cache(txt(s), txt(s) + n);
 code = txt(s);
#endif
 union u *k = (union u*) Hp;
 uintptr_t w;
 if (ar == 1) {
  k[0].ap = (lvm_t*) code;                    // header: the finalizer's dead test
  k[1].ap = (lvm_t*) code;
  k[2].x  = Sp[1];                            // interp
  k[3].ap = lvm_ret;
  k[4].x  = putcharm(0);
  w = 5;
 } else {
  k[0].ap = (lvm_t*) code;                    // header
  k[1].ap = lvm_cur;
  k[2].x  = putcharm(ar);
  k[3].ap = (lvm_t*) code;                    // lvm_cur resumes at Ip+2
  k[4].x  = Sp[1];                            // interp
  k[5].ap = lvm_ret;
  k[6].x  = putcharm(ar - 1);
  w = 7; }
 if (xtra) k[w++].x = Sp[3];                  // extras at Ip+32 from the body entry
 Hp += w + 1;
 tagthread(k, w);
#if __STDC_HOSTED__
 struct fz *z = (struct fz*) Hp; Hp += Width(struct fz);
 z->p = k, z->fn = nat_free, z->next = g->fz, g->fz = z;
#endif
 love_musttail return Answerp(nsp, word(k + 1)); }
lvm(lvm_nif) { love_musttail return Ap(lvm_nifx, g); }   // the same build, no extras word

// a deferred native: nifx's shape, built before its compile sees every sibling; until patched
// (or for good on a decline) its code forwards to interp. the native rides last, keeping its code alive
//   ar 1: [hdr code interp lvm_ret 0 E N]    ar>1: [hdr cur ar code interp lvm_ret ar-1 E N]
lvm(lvm_deferfwd) {                           // entered at the code slot, as a native is
 union u *e = cell(Ip[1].x);
 Ip = Ip[-2].ap == lvm_cur && oddp(Ip[-1].x) ? e + 2 : e;
 love_musttail return Continue(); }
// (defercell interp arity): interp a function of that arity, else ()
static lvm(lvm_defercell) {
 word f = Sp[0];
 intptr_t ar = oddp(Sp[1]) ? getcharm(Sp[1]) : 0;
 if (ar < 1 || oddp(f) || datp(f)                                         // deferfwd enters f past its curry
     || (ar > 1 && (cell(f)->ap != lvm_cur || cell(f)[1].x != putcharm(ar))))
  love_musttail return Answerp(1, ZeroPoint);
 Have(10);
 union u *k = (union u*) Hp;
 uintptr_t w = 0;
 k[w++].ap = lvm_deferfwd;
 if (ar > 1) k[w++].ap = lvm_cur, k[w++].x = putcharm(ar);
 k[w++].ap = lvm_deferfwd, k[w++].x = Sp[0], k[w++].ap = lvm_ret, k[w++].x = putcharm(ar - 1);
 k[w++].x = putcharm(0), k[w++].x = putcharm(0);
 Hp += w + 1;
 tagthread(k, w);
 love_musttail return Answerp(1, word(k + 1)); }
LvDef("defercell", defercell, 2, "guts");
// (deferpatch cell native): a native of nif's shape and the cell's arity patches it, anything
// else leaves it forwarding. the cell, or () for one not deferred or already patched
static lvm(lvm_deferpatch) {
 word x = Sp[0], n = Sp[1];
 union u *v = evenp(x) && !datp(x) ? cell(x) : NULL,
         *c = v && v->ap == lvm_cur && oddp(v[1].x) ? v + 2 : v;
 if (!c || c->ap != lvm_deferfwd || v[-1].ap != lvm_deferfwd)
  love_musttail return Answerp(1, ZeroPoint);
 if (evenp(n) && n != c[1].x && !datp(n)) {
  union u *m = cell(n), *mc = m->ap == lvm_cur && oddp(m[1].x) ? m + 2 : m;
  if (mc[2].ap == lvm_ret && m[-1].ap == mc->ap && (mc == m ? v == c : v != c && m[1].x == v[1].x)) {
   c->ap = v[-1].ap = mc->ap;
   if ((mc[4].x & 3) != thread_tag) c[4].x = mc[4].x, gen_wb_cell(g, &c[4], mc[4].x);
   c[5].x = n, gen_wb_cell(g, &c[5], n); } }
 love_musttail return Answerp(1, Sp[0]); }
LvDef("deferpatch", deferpatch, 2, "guts");
// a first-call native: a deferred cell whose code slot is lvm_firstcall and whose N holds the
// thunk that compiles it. its first call makes it forward first, so a call while the compile
// runs is the twin's, then hands the cell to the thunk (callout_drive), whose deferpatch lays
// the native in; the landing enters the cell again as it was entered
static lvm(lvm_firstcall_land) {                    // [ans ip]
 Ip = cell(Sp[1]); Sp += 2; love_musttail return Continue(); }
static union u const firstcall_land[] = {{.ap = lvm_firstcall_land}};
lvm(lvm_firstcall) {
 intptr_t n = getcharm(Ip[4].x);
 if (n > 0) {                                       // calls left before the compile: the twin's
  Ip[4].x = putcharm(n - 1);
  union u *e = cell(Ip[1].x);
  Ip = Ip[-2].ap == lvm_cur && oddp(Ip[-1].x) ? e + 2 : e;
  love_musttail return Continue(); }
 Have(4);
 union u *v = Ip[-2].ap == lvm_cur && oddp(Ip[-1].x) ? Ip - 2 : Ip;
 word t = Ip[5].x, *dst = Sp - 4;
 Ip->ap = v[-1].ap = lvm_deferfwd, Ip[5].x = putcharm(0);
 dst[0] = word(v), dst[1] = t, dst[2] = word(firstcall_land), dst[3] = word(Ip);
 Sp = dst; Ip = (union u*) callout_drive; love_musttail return Continue(); }
// (hotcell interp arity thunk n): defercell's cell, compiled by (thunk cell) at its call past n;
// the calls before it are the twin's
static lvm(lvm_hotcell) {
 word f = Sp[0];
 intptr_t ar = oddp(Sp[1]) ? getcharm(Sp[1]) : 0, n = oddp(Sp[3]) ? getcharm(Sp[3]) : 0;
 if (ar < 1 || oddp(f) || datp(f) || n < 0
     || (ar > 1 && (cell(f)->ap != lvm_cur || cell(f)[1].x != putcharm(ar))))
  love_musttail return Answerp(3, ZeroPoint);
 Have(10);
 union u *k = (union u*) Hp;
 uintptr_t w = 0;
 k[w++].ap = lvm_firstcall;
 if (ar > 1) k[w++].ap = lvm_cur, k[w++].x = putcharm(ar);
 k[w++].ap = lvm_firstcall, k[w++].x = Sp[0], k[w++].ap = lvm_ret, k[w++].x = putcharm(ar - 1);
 k[w++].x = putcharm(n), k[w++].x = Sp[2];
 Hp += w + 1;
 tagthread(k, w);
 love_musttail return Answerp(3, word(k + 1)); }
LvDef("hotcell", hotcell, 4, "guts");
// a profiling bake's counting cell: deferfwd's, its E the call count, laid 0 in the image; at each
// power of two N, the closure's name key and the count append to LOVE_BAKE_COUNT (src/tools/hotbake.sh)
lvm(lvm_countfwd) {
 intptr_t n = getcharm(Ip[4].x) + 1;
 Ip[4].x = putcharm(n);
#if __STDC_HOSTED__
 if (!(n & (n - 1))) {
  char const *f = getenv("LOVE_BAKE_COUNT");
  FILE *o = f && *f ? fopen(f, "a") : NULL;
  word k = Ip[5].x;                                // the closure's name key, a text
  if (o && strp(k)) fprintf(o, "%.*s %ld\n", (int) len(k), txt(k), (long) n);
  if (o) fclose(o); }
#endif
 union u *e = cell(Ip[1].x);
 Ip = Ip[-2].ap == lvm_cur && oddp(Ip[-1].x) ? e + 2 : e;
 love_musttail return Continue(); }
// (countcell interp arity key): a counting cell forwarding to interp
static lvm(lvm_countcell) {
 word f = Sp[0];
 intptr_t ar = oddp(Sp[1]) ? getcharm(Sp[1]) : 0;
 if (ar < 1 || oddp(f) || datp(f)
     || (ar > 1 && (cell(f)->ap != lvm_cur || cell(f)[1].x != putcharm(ar))))
  love_musttail return Answerp(2, ZeroPoint);
 Have(10);
 union u *k = (union u*) Hp;
 uintptr_t w = 0;
 k[w++].ap = lvm_countfwd;
 if (ar > 1) k[w++].ap = lvm_cur, k[w++].x = putcharm(ar);
 k[w++].ap = lvm_countfwd, k[w++].x = Sp[0], k[w++].ap = lvm_ret, k[w++].x = putcharm(ar - 1);
 k[w++].x = putcharm(0), k[w++].x = Sp[2];
 Hp += w + 1;
 tagthread(k, w);
 love_musttail return Answerp(2, word(k + 1)); }
LvDef("countcell", countcell, 3, "guts");

// --- equality and the value hash
// eq. two functions are equal when their threads are: a pointer back into its own thread by
// its offset, other heap words pushed for the worklist. 1 so far, 0 unequal, -1 a grow
// refused; a yield word (a parked continuation) is unequal
static int fn_eq(struct g *g, struct g *c, word a, word b, struct wbuf *wb, word **wp) {
 union u *ka = cell(a), *kb = cell(b);
 struct tag *ta = ttag(c, ka), *tb = ttag(c, kb);
 word ha = (word) tag_head(ta), hb = (word) tag_head(tb), ea = (word) ta, eb = (word) tb;
 uintptr_t n = (uintptr_t) ((union u*) ta - ka);
 if ((uintptr_t) ((union u*) tb - kb) != n) return 0;
 word *w = *wp;
 for (uintptr_t i = 0; i < n; i++) {
  word x = ka[i].x, y = kb[i].x;
  if (x == y) {
   if (x == word(lvm_yield_sw) || x == word(lvm_yield_nif) || x == word(lvm_task_exit)
    || x == word(_lvm_yieldk)) return 0;
   continue; }
  if ((x | y) & 1) return 0;
  bool sa = x >= ha && x <= ea, sb = y >= hb && y <= eb;
  // a native whose twin is this thread points back into it too
  if (!sa) { word m = fn_meaning(c, x); if (m >= ha && m <= ea) x = m, sa = 1; }
  if (!sb) { word m = fn_meaning(c, y); if (m >= hb && m <= eb) y = m, sb = 1; }
  if (sa || sb) {
   if (!sa || !sb || x - a != y - b) return 0;
   continue; }
  if (!in_heap(c, x) || !in_heap(c, y)) return 0;        // an op, a nif, an immortal
  if (wb->hi - w < 2 && !(w = wb_grow(g, wb, w, 2))) return -1;
  *w++ = x, *w++ = y; }
 return *wp = w, 1; }

// the value hash: chains spine with their cars on the worklist, leaves go to hash_leaf, and
// an object tray's cells fold like cars. past WalkStack pending, the rest go unread: equal
// values read alike, so it never needs more room
uintptr_t hash_at(struct g *g, intptr_t x0) {
 word base[WalkStack], *end = base + WalkStack, *sw = base, x = x0, src = 0;
 uintptr_t h = mix, t = 0;
 bool fold = chainp(x);
 for (;;) {
  while (chainp(x)) {
   h = (h ^ mix) * mix;
   if (sw < end) *sw++ = A(x);
   x = B(x); }
  if (hash_leaf(g, x, &t, &src) == 3) {                   // an object tray: the header already in t
   struct tray *v = tray(src);
   uintptr_t n = tray_nelem(v);
   for (uintptr_t i = n; i-- && sw < end;) *sw++ = tray_get_obj(v, i);
   fold = true; }
  if (!fold) return t;
  h = (h ^ t) * mix;
  if (sw == base) return h;
  x = *--sw; } }

// one step of the walk: settled, or which descent it takes
enum eqstep { eq_no, eq_yes, eq_chain, eq_coin, eq_fn, eq_tray };
static enum eqstep eqv_leaf(struct g *g, word a, word b) {
 if (a == b) return eq_yes;
 if (coinp(a) || coinp(b))
  return coinp(a) && coinp(b) && coin_kind(a) == coin_kind(b) ? eq_coin : eq_no;
 if (evenp(a) && evenp(b) && !datp(a) && !datp(b)) return eq_fn;
 // a number never equals a closure: bridging 0/1 to church lambdas breaks congruence
 if (((a | b) & 1) || !datp(a) || !datp(b) || typ(a) != typ(b)) return eq_no;
 switch (typ(a)) {
  default: return eq_no;
  case DChain: return eq_chain;
  case DTray: {
   // an object tray's cells decide, never a memcmp of its pointers
   if (objtrayp(a) || objtrayp(b)) {
    struct tray *va = tray(a), *vb = tray(b);
    if (!objtrayp(a) || !objtrayp(b) || va->rank != vb->rank) return eq_no;
    for (uintptr_t k = 0; k < va->rank; k++) if (va->shape[k] != vb->shape[k]) return eq_no;
    return eq_tray; }
   size_t la = love_tray_bytes(tray(a)), lb = love_tray_bytes(tray(b));
   return la == lb && !memcmp(tray(a), tray(b), la) ? eq_yes : eq_no; }
  case DGem: return gem_get(a) == gem_get(b) ? eq_yes : eq_no;
  case DTwin: return twin_re(a) == twin_re(b) && twin_im(a) == twin_im(b) ? eq_yes : eq_no;
  case DBig: { struct big *x = big(a), *y = big(b);
   size_t nb = (size_t) (x->slen < 0 ? -x->slen : x->slen) * sizeof(love_limb);
   return x->slen == y->slen && !memcmp(x->limb, y->limb, nb) ? eq_yes : eq_no; }
  case DString:
   return len(a) == len(b) && !memcmp(txt(a), txt(b), len(a)) ? eq_yes : eq_no; } }

// the function pairs taken as equal, so a pair met again holds rather than walks forever, and
// the worklist; a grow refused answers -1. the walk never recurs: this is its only C frame
static int eqv_at(struct g *g, word a, word b) {
 word st[WalkStack], ss[WalkStack / 4];
 struct wbuf wb, sb;
 word *w = wb_open(&wb, st, WalkStack), *s = wb_open(&sb, ss, WalkStack / 4);
 int r = 0;
 struct g *c = core_of(g);
#define eqv_room(k) if ((uintptr_t) (wb.hi - w) < (k) && !(w = wb_grow(g, &wb, w, (k)))) { r = -1; goto out; }
 for (;;) {
  switch (eqv_leaf(g, a, b)) {
   case eq_no: goto out;
   case eq_yes: break;
   case eq_coin: a = coin_melt(a), b = coin_melt(b); continue;
   case eq_chain:
    eqv_room(2);
    *w++ = B(a), *w++ = B(b), a = A(a), b = A(b);
    continue;
   case eq_tray: {                         // shape settled above
    struct tray *va = tray(a), *vb = tray(b);
    uintptr_t n = tray_nelem(va);
    eqv_room(2 * n);
    for (uintptr_t i = 0; i < n; i++) *w++ = tray_get_obj(va, i), *w++ = tray_get_obj(vb, i);
    break; }
   // a partial is its base and captures pairwise, another function its thread; a carrier
   // (tablet, cask, vat, port) is itself alone
   case eq_fn: {
    a = fn_meaning(c, a), b = fn_meaning(c, b);
    if (a == b) break;
    if (!in_heap(c, a) || !in_heap(c, b)) goto out;
    union u *ka = cell(a), *kb = cell(b);
    if (fn_carrier(ka) || fn_carrier(kb)) goto out;
    bool pa = fn_partialp(ka), pb = fn_partialp(kb);
    if (pa || pb) {
     int na, nb;
     if (!pa || !pb) goto out;
     union u *ba = fn_base(ka, &na), *bb = fn_base(kb, &nb);
     if (na != nb) goto out;
     eqv_room((uintptr_t) 2 * (na + 1));
     for (int i = 0; i < na; i++) *w++ = fn_arg(ka, i, na), *w++ = fn_arg(kb, i, nb);
     a = (word) ba, b = (word) bb; continue; }
    for (word *q = sb.lo; q < s; q += 2)
     if (q[0] == a && q[1] == b) goto held;
    if (sb.hi - s < 2 && !(s = wb_grow(g, &sb, s, 2))) { r = -1; goto out; }
    *s++ = a, *s++ = b;
    { int f = fn_eq(g, c, a, b, &wb, &w); if (f <= 0) { r = f; goto out; } }
   held:
    break; } }
  if (w == wb.lo) { r = 1; goto out; }                       // drained
  b = *--w, a = *--w; }
#undef eqv_room
 out:
 wb_close(&wb), wb_close(&sb);
 return r; }

// for a map probe and a comparator, mid-reservation: nothing may allocate on the heap. a grow
// refused answers 0, its ask in g->b
love_noinline bool eqv(struct g *g, word a, word b) {
 enum eqstep s = eqv_leaf(g, a, b);
 if (s == eq_yes || s == eq_no) return s == eq_yes;
 return eqv_at(g, a, b) > 0; }

// whole-tray equality, a boolean: same shape, cells equal across numeric tiers; an object
// tray never equals a numeric one
static love_noinline int tray_eq(struct g *g, word a, word b) {
 if (!trayp(a) || !trayp(b)) return 0;
 struct tray *va = tray(a), *vb = tray(b);
 if (va->rank != vb->rank) return 0;
 for (uintptr_t k = 0; k < va->rank; k++)
  if (va->shape[k] != vb->shape[k]) return 0;       // same shape, not merely conformant
 uintptr_t n = tray_nelem(va);
 bool oa = va->type == love_O, ob = vb->type == love_O;
 if (oa || ob) {
  if (oa != ob) return 0;
  for (uintptr_t i = 0; i < n; i++) {
   int r = eqv_at(g, tray_get_obj(va, i), tray_get_obj(vb, i));
   if (r <= 0) return r; }
  return 1; }
 if (va->type == love_C || vb->type == love_C) {        // (re,im) per cell; a real reads as (r,0)
  flo_t const *pa = tray_data(va), *pb = tray_data(vb);
  for (uintptr_t i = 0; i < n; i++) {
   flo_t are = va->type == love_C ? pa[2*i] : tray_get_flo(va, i),
            aim = va->type == love_C ? pa[2*i+1] : 0,
            bre = vb->type == love_C ? pb[2*i] : tray_get_flo(vb, i),
            bim = vb->type == love_C ? pb[2*i+1] : 0;
   if (!same_flo(are, bre) || !same_flo(aim, bim)) return 0; }
  return 1; }
 if (va->type == love_Z && vb->type == love_Z) {        // exact: no double round-trip
  for (uintptr_t i = 0; i < n; i++)
   if (tray_get_int(va, i) != tray_get_int(vb, i)) return 0;
  return 1; }
 if (va->type == love_Z || vb->type == love_Z) {        // an int against a float: exact
  struct tray *z = va->type == love_Z ? va : vb, *f = z == va ? vb : va;
  for (uintptr_t i = 0; i < n; i++)
   if (zf_cmp(tray_get_int(z, i), tray_get_flo(f, i))) return 0;
  return 1; }
 for (uintptr_t i = 0; i < n; i++)
  if (!same_flo(tray_get_flo(va, i), tray_get_flo(vb, i))) return 0;
 return 1; }

// the whole of `=`, shared by lvm_eq and lvm_elem: numbers promote across the tower, then
// eql -- looser than eqv, where keys 3 and 3.0 stay apart. eql alone is not `=`: it answers 0
// for (= (/// 1 1) 1). -1 a grow refused
static int eql_at(struct g *g, word a, word b) {
 return a == b ? 1 : (a & b & 1) || (nomp(a) && nomp(b)) ? 0 : eqv_at(g, a, b); }
int eq_value(struct g *g, word a, word b) {
 if ((charmp(a) && charmp(b)) || nomp(a) || nomp(b)) return a == b;
 if (trayp(a) || trayp(b)) return tray_eq(g, a, b);
 if (twinp(a) || twinp(b))
  return (twinp(a) || isnum(a)) && (twinp(b) || isnum(b))
      && (twinp(a) ? twin_re(a) : toflo(a)) == (twinp(b) ? twin_re(b) : toflo(b))
      && (twinp(a) ? twin_im(a) : 0) == (twinp(b) ? twin_im(b) : 0);
 if (coinp(a) || coinp(b))
  return numband(g, a) && numband(g, b) ? love_cmp3(g, a, b) == 0 : eql_at(g, a, b);
 if (gemp(a) || gemp(b)) return isnum(a) && isnum(b) && numf_cmp(a, b) == 0;
 return eql_at(g, a, b); }

lvm(lvm_eq) {
 word a = Sp[0], b = Sp[1];
 // identity settles two charms or a point, fusing a following `?`
 if (__builtin_expect((charmp(a) && charmp(b)) || nomp(a) || nomp(b), 1)) {
  bool r = a == b;
  if (Ip[1].ap == lvm_cond) { Sp += 2; Ip = r ? Ip + 3 : Ip[2].m; love_musttail return Continue(); }
  love_musttail return Answerp(1, r ? putcharm(1) : zero); }
 // a tray: elementwise, a mask
 if (trayp(a) || trayp(b)) { g->b = (word) vop_eq; love_musttail return Ap(lvm_vbin, g); }
 // a coin whose kind spells '=: its method, either side; distinct kinds are unequal
 if (coinp(a) || coinp(b)) {
  word f = coinp(a) && coinp(b) && coin_kind(a) != coin_kind(b) ? ZeroPoint
         : kind_get(g, coin_kind(coinp(a) ? a : b), KnEq);
  if (f != ZeroPoint) {
   Have(2);
   a = Sp[0], b = Sp[1], f = kind_get(g, coin_kind(coinp(a) ? a : b), KnEq);
   word *dst = Sp - 2;
   dst[0] = a, dst[1] = f, dst[2] = b, dst[3] = word(Ip + 1);
   Sp = dst; Ip = (union u*) numap_drive; love_musttail return Continue(); } }
 int r = eq_value(g, a, b);
 if (r < 0) WalkOom()
 Sp[1] = r ? putcharm(1) : zero;
 love_musttail return Nextp(1, 1); }

// (== a b): word identity
lvm(lvm_same) {
 Sp[1] = Sp[0] == Sp[1] ? putcharm(1) : zero;
 love_musttail return Nextp(1, 1); }

// (elem x l): x `=` some element of a chain, or byte of a text -- a charm, never a 1-byte text.
// the walk never collects, so l is safe across a compare. a nom is settled once, by identity
lvm(lvm_elem) { word x = Sp[0], l = Sp[1];
 if (!chainp(l) && strp(l)) {
  if (!oddp(x)) love_musttail return Push(zero);
  word c = getcharm(x);
  if (c >= 0 && c < 256) {
   struct str *s = str(l);
   for (uintptr_t i = 0; i < s->len; i++)
    if ((unsigned char) txt(s)[i] == (unsigned char) c) love_musttail return Push(putcharm(1)); }
  love_musttail return Push(zero); }
 if (nomp(x)) {
  for (; chainp(l) && !nomp(l); l = B(l))
   if (A(l) == x) love_musttail return Push(putcharm(1));
  love_musttail return Push(zero); }
 for (; chainp(l) && !nomp(l); l = B(l)) {
  int r = eq_value(g, x, A(l));
  if (r < 0) WalkOom()
  if (r) love_musttail return Push(putcharm(1)); }
 love_musttail return Push(zero); }

// (eleq x l): elem under `==`
lvm(lvm_eleq) { word x = Sp[0], l = Sp[1];
 for (; chainp(l) && !nomp(l); l = B(l))
  if (A(l) == x) love_musttail return Push(putcharm(1));
 love_musttail return Push(zero); }

// --- order: rank, cmp3, sort, tally, the comparisons
struct love_zn { flo_t re, im; };                     // the net: a complex value
static love_inline struct love_zn zn(flo_t re, flo_t im) {
  struct love_zn z = {re, im}; return z; }
// () < mint < string < number < object tray < chain < tablet < hot; numbers by value, tablets by
// serial, lambdas by repr hash -- a preorder: colliding lambdas compare equal but are not =
static love_inline int cmp_rank(struct g *g, word x) {
 if (nomp(x)) return 0;                            // before chain: a named sym is a chain
 enum q k = kind(x);
 if (k == KString) return 1;
 if (isnum(x) || twinp(x)) return 2;
 if (k == KTrayZ || k == KTrayR || k == KTrayC) return 2;  // a galaxy orders by its net
 if (k == KTrayO) return 3;
 if (k == KChain) return 4;
 if (k == KTablet) return 5;
 return 6; }                                       // KHot
static love_inline intptr_t bytes_cmp(const char *pa, uintptr_t la, const char *pb, uintptr_t lb) {
 uintptr_t n = la < lb ? la : lb;
 int c = n ? memcmp(pa, pb, n) : 0;
 return c ? (c < 0 ? -1 : 1) : la < lb ? -1 : la > lb ? 1 : 0; }
// bare mints by serial < noms by spelling (interned: no tie). () is serial 0, so least, no guard
static love_inline intptr_t mint_cmp(struct g *g, word a, word b) {
 if (a == b) return 0;
 bool na = namep(a), nb = namep(b);
 if (na != nb) return na ? 1 : -1;
 if (na) { struct str *sa = str(nom(a)->name), *sb = str(nom(b)->name);
  return bytes_cmp(txt(sa), len(sa), txt(sb), len(sb)); }
 uint64_t ca = mint_serial(a), cb = mint_serial(b);
 return ca < cb ? -1 : ca > cb ? 1 : 0; }
intptr_t love_mint_cmp(struct g *g, word a, word b) { return mint_cmp(g, a, b); }  // the point order, for +'s join
// two galaxies of equal net, so cmp3 stays antisymmetric: rank, dims, then cells (re, im)
static love_inline struct love_zn tray_cell_zn(struct tray *v, uintptr_t i) {
 if (v->type == love_C) { flo_t *d = tray_data(v); return zn(d[2*i], d[2*i+1]); }
 return zn(tray_get_flo(v, i), 0); }
static intptr_t galaxy_tie(struct tray *va, struct tray *vb) {
 if (va->rank != vb->rank) return va->rank < vb->rank ? -1 : 1;
 for (uintptr_t i = 0; i < va->rank; i++)
  if (va->shape[i] != vb->shape[i]) return va->shape[i] < vb->shape[i] ? -1 : 1;
 uintptr_t n = tray_nelem(va);
 for (uintptr_t i = 0; i < n; i++) {
  struct love_zn ea = tray_cell_zn(va, i), eb = tray_cell_zn(vb, i);
  if (ea.re != eb.re) return ea.re < eb.re ? -1 : 1;
  if (ea.im != eb.im) return ea.im < eb.im ? -1 : 1; }
 return 0; }
// two kinds compare by registration
static word kind_serial(struct g *g, word x) {
 word e = mapget(g, zero, kind_get(g, coin_kind(x), KnName), core_of(g)->kreg);
 return chainp(e) ? A(e) : zero; }
// the order sort and < share, a coin by payload (its kind's '< is for cmp_ord and sortby). cdrs
// wait on a worklist; a grow refused, cmp_torn with its ask in g->b, for each caller's op to
// raise
#define cmp_torn INTPTR_MIN
enum { CmpSettled, CmpChain, CmpCoin };                    // what a step leaves the walk
static intptr_t cmp3leaf(struct g *g, word *pa, word *pb, int *go) {
 word a = *pa, b = *pb;
 *go = CmpSettled;
 int ra = cmp_rank(g, a), rb = cmp_rank(g, b);
 if (ra != rb) return ra < rb ? -1 : 1;
 // same band, by the actual kind; symbols first, or the chain lane grabs a named sym
 if (nomp(a)) return mint_cmp(g, a, b);
 if (ra == 2) {
  if (galaxyp(a) || galaxyp(b)) {                          // by net (re, im), then star < galaxy, then shape
   bool ga = galaxyp(a), gb = galaxyp(b);
   flo_t na = net_re(a), nb = net_re(b);
   if (na != nb) return na < nb ? -1 : 1;
   flo_t ia = net_im(a), ib = net_im(b);
   if (ia != ib) return ia < ib ? -1 : 1;
   if (ga != gb) return ga ? 1 : -1;
   return galaxy_tie(tray(a), tray(b)); }
  if (twinp(a) || twinp(b)) {
   flo_t ar = twinp(a) ? twin_re(a) : toflo(a), br = twinp(b) ? twin_re(b) : toflo(b);
   if (ar != br) return ar < br ? -1 : 1;
   flo_t ai = twinp(a) ? twin_im(a) : 0, bi = twinp(b) ? twin_im(b) : 0;
   return ai < bi ? -1 : ai > bi ? 1 : 0; }
  if (gemp(a) || gemp(b)) { int c = numf_cmp(a, b); return c == 2 ? 0 : c; }
  return big_cmp(a, b); }
 if (strp(a)) return bytes_cmp(txt(a), len(a), txt(b), len(b));
 if (chainp(a)) return *go = CmpChain, 0;
 if (coinp(a) && coinp(b)) {
  if (coin_kind(a) == coin_kind(b)) return *pa = coin_melt(a), *pb = coin_melt(b), *go = CmpCoin, 0;   // by payload
  word sa = kind_serial(g, a), sb = kind_serial(g, b);
  if (charmp(sa) && charmp(sb) && sa != sb) return getcharm(sa) < getcharm(sb) ? -1 : 1; }
 if (tabp(a) && tabp(b)) { uint64_t sa = map_serial(a), sb = map_serial(b);    // mutable: its identity
  return sa < sb ? -1 : sa > sb ? 1 : 0; }                                        // orders it, never its contents
 uintptr_t ha = hash(g, a), hb = hash(g, b);
 return ha < hb ? -1 : ha > hb ? 1 : 0; }

static intptr_t cmp3w(struct g *g, word a, word b) {
 word st[WalkStack];
 struct wbuf wb;
 word *w = wb_open(&wb, st, WalkStack);
 intptr_t c;
 for (int go;;) {
  c = cmp3leaf(g, &a, &b, &go);
  if (go == CmpCoin) continue;
  if (go == CmpChain) {                                    // the cars first
   if (wb.hi - w < 2 && !(w = wb_grow(g, &wb, w, 2))) { c = cmp_torn; break; }
   *w++ = B(a), *w++ = B(b), a = A(a), b = A(b);
   continue; }
  if (c || w == wb.lo) break;
  b = *--w, a = *--w; }
 wb_close(&wb);
 return c; }

// for the equality lane
bool numband(struct g *g, word x) { return cmp_rank(g, x) == 2; }
static love_inline intptr_t cmp3(struct g *g, word a, word b) { return cmp3w(g, a, b); }
intptr_t love_cmp3(struct g *g, word a, word b) { return cmp3(g, a, b); }

// (tally x): how many, never how much -- charms, links, cells, keys, a symbol's spelling. a
// starred coin is a number and answers 0; another coin counts its payload
intptr_t love_count(struct g *g, word l) {
 for (; coinp(l); l = coin_melt(l))
  if (kind_get(g, coin_kind(l), KnStar) == putcharm(1)) return 0;
 if (strp(l)) return (intptr_t) len(l);
 if (caskp(l)) return (intptr_t) len(cask(l)->str);
 if (vatp(l)) return (intptr_t) tray_nelem(vat(l)->tray);
 if (tabp(l)) return (intptr_t) map_len(l);
 if (trayp(l)) return (intptr_t) tray_nelem(tray(l));
 if (nomp(l)) { struct str *nm = nom_str(g, l); return nm ? (intptr_t) len(nm) : 0; }
 intptr_t n = 0;
 while (chainp(l)) n++, l = B(l);
 return n; }

// a coin whose kind has a tally method answers that, called out
lvm(lvm_tally) {
 word f = coinp(Sp[0]) ? kind_get(g, coin_kind(Sp[0]), KnTally) : ZeroPoint;
 if (f != ZeroPoint) {
  Have(2);
  word *dst = Sp - 2;
  dst[0] = Sp[0], dst[1] = kind_get(g, coin_kind(Sp[0]), KnTally), dst[2] = word(Ip + 1);
  Sp = dst; Ip = (union u*) callout_drive;
  love_musttail return Continue(); }
 Sp[0] = putcharm(love_count(g, Sp[0]));
 love_musttail return Next(1); }

// (long? n l): l at least n links deep, the arity question post.l's patterns ask once
lvm(lvm_longp) { word l = Sp[1];
 if (!charmp(Sp[0])) love_musttail return Push(zero);
 for (intptr_t k = getcharm(Sp[0]); k > 0; k--) {
  if (!chainp(l) || nomp(l)) love_musttail return Push(zero);
  l = B(l); }
 love_musttail return Push(putcharm(1)); }

// (sort l): a stable ascending merge, one reservation up front; cmp3 never allocates
lvm(lvm_sort) {
 word l = Sp[0];
 if (!chainp(l) || !chainp(B(l))) love_musttail return Next(1);
 uintptr_t n = 0;
 for (word p = l; chainp(p); p = B(p)) {
  if (coinp(A(p))) { *--Sp = nif_word("<="); love_musttail return Ap(lvm_sortby, g); }   // a coin: its kind's order; <= keeps ties left
  n++; }
 uintptr_t req = n * Width(struct chain) + 2 * n + 256;   // the spine, 2n scratch, a radix table
 Have(req);
 l = Sp[0];
 struct chain *spine = (struct chain*) Hp;
 Hp += n * Width(struct chain);                   // the spine only
 word *a = (word*) Hp, *b = a + n;               // scratch in the uncommitted gap
 uintptr_t i = 0;
 for (word p = l; chainp(p); p = B(p)) a[i++] = A(p);
 for (i = 0; i < n; i++) if (!charmp(a[i])) break;
 bool allfix = i == n;                               // a tagged charm orders as a signed word
 if (allfix && n >= 64) {                            // LSD radix, a byte a pass over the key span
  intptr_t lo = (intptr_t) a[0], hi = lo;
  for (i = 1; i < n; i++) { intptr_t v = (intptr_t) a[i]; if (v < lo) lo = v; if (v > hi) hi = v; }
  uintptr_t span = ((uintptr_t) hi - (uintptr_t) lo) >> 1;   // the tag bit never differs
  int bits = span ? 64 - __builtin_clzll((unsigned long long) span) : 0;
  uintptr_t *cnt = (uintptr_t*) (b + n);              // past the scratch, still in the gap
  for (int sh = 0; sh < bits; sh += 8) {
   for (uintptr_t k = 0; k < 256; k++) cnt[k] = 0;
   for (i = 0; i < n; i++) cnt[((a[i] - (uintptr_t) lo) >> (sh + 1)) & 255]++;
   for (uintptr_t k = 0, s = 0; k < 256; k++) { uintptr_t c = cnt[k]; cnt[k] = s; s += c; }
   for (i = 0; i < n; i++) b[cnt[((a[i] - (uintptr_t) lo) >> (sh + 1)) & 255]++] = a[i];
   word *t = a; a = b; b = t; } }
 else for (uintptr_t w = 1; w < n; w *= 2) {       // bottom-up stable merge
  for (uintptr_t lo = 0; lo < n; lo += 2 * w) {
   uintptr_t m = min(lo + w, n), hi = min(lo + 2 * w, n), x = lo, y = m, o = lo;
   if (allfix) while (x < m && y < hi) b[o++] = (intptr_t) a[y] < (intptr_t) a[x] ? a[y++] : a[x++];
   else        while (x < m && y < hi) {
    intptr_t c = cmp3(g, a[y], a[x]);
    if (c == cmp_torn) { Hp = (word*) spine; WalkOom() }   // the spine unlaid first
    b[o++] = c < 0 ? a[y++] : a[x++]; }
   while (x < m) b[o++] = a[x++];
   while (y < hi) b[o++] = a[y++]; }
  word *t = a; a = b; b = t; }
 for (i = 0; i < n; i++) ini_chain(spine + i, a[i], word(spine + i + 1));
 spine[n - 1].b = ZeroPoint;
 love_musttail return Answer(word(spine)); }

// a coin by its kind's '<, either side: ((f x) y) under numap_drive, [x f y land code ret] over
// the operands. code 0 as is, 1 negated (<= and >=), 2 the extreme (a if true, else b)
static lvm(lvm_coin_cmp_land) {
 if (__builtin_expect(!leafp(Sp[0]), 0)) love_musttail return Ap(lvm_measure, g);
 bool t = !leaf_nilp(Sp[0]); intptr_t code = getcharm(Sp[1]);
 Ip = cell(Sp[2]);
 Sp += 3;                                                    // [ans code ret a b] -> [a b]
 word r = code == 2 ? (t ? Sp[0] : Sp[1]) : putcharm(code ? !t : t);
 Sp += 1; Sp[0] = r;
 love_musttail return Continue(); }
static union u const coin_cmp_land[] = { {.ap = lvm_coin_cmp_land} };
// the coin's '<, or 0: two kinds have no order, and a kind without '< orders by payload (cmp3)
static love_inline word coin_lt(struct g *g, word a, word b) {
 if (coinp(a) && coinp(b) && coin_kind(a) != coin_kind(b)) return 0;
 word f = kind_get(g, coin_kind(coinp(a) ? a : b), KnLt);
 return f != ZeroPoint ? f : 0; }
static lvm(lvm_coin_cmp) {                                   // g->b = code << 1 | swap
 intptr_t k = g->b; bool swap = k & 1; intptr_t code = k >> 1;
 Have(6);
 word a = Sp[0], b = Sp[1], f = coin_lt(g, a, b), *dst = Sp - 6;
 dst[0] = swap ? b : a, dst[1] = f, dst[2] = swap ? a : b;
 dst[3] = word(coin_cmp_land), dst[4] = putcharm(code), dst[5] = word(Ip + 1);
 Sp = dst; Ip = (union u*) numap_drive;
 love_musttail return Continue(); }

// the four comparisons: a tray -> an elementwise mask; floats keep IEEE, (<= nan nan) is 0
static lvm(lvm_cmp_ord) {
 int op = (int) g->b;
 word a = Sp[0], b = Sp[1]; intptr_t r;
 if (trayp(a) || trayp(b)) { g->b = (word) (op); love_musttail return Ap(lvm_vbin, g); }
 if ((coinp(a) || coinp(b)) && coin_lt(g, a, b)) {
  g->b = (word) (op == vop_lt ? 0 : op == vop_gt ? 1 : op == vop_le ? 3 : 2);                // le: !(b<a), ge: !(a<b)
  love_musttail return Ap(lvm_coin_cmp, g); }
 int ra = cmp_rank(g, a), rb = cmp_rank(g, b);
 if (ra != rb) r = vcmp_int(op, ra, rb);
 else if (nomp(a) && nomp(b)) r = vcmp_int(op, mint_cmp(g, a, b), 0);   // two symbols: no walk
 else if (!(isnum(a) || twinp(a))) {
  intptr_t c = cmp3(g, a, b);
  if (c == cmp_torn) WalkOom()
  r = vcmp_int(op, c, 0); }
 else if (twinp(a) || twinp(b)) {
  flo_t ar = twinp(a) ? twin_re(a) : toflo(a), br = twinp(b) ? twin_re(b) : toflo(b);
  r = ar != br ? vcmp_flo(op, ar, br)
              : vcmp_flo(op, twinp(a) ? twin_im(a) : 0, twinp(b) ? twin_im(b) : 0); }
 else if (gemp(a) || gemp(b)) { int c = numf_cmp(a, b); r = c != 2 && vcmp_int(op, c, 0); }
 else if (bigp(a) || bigp(b)) r = vcmp_int(op, big_cmp(a, b), 0);
 else r = vcmp_int(op, toint(a), toint(b));
 love_musttail return Push(r ? putcharm(1) : zero); }
// each carries its own vop down every lane, never one reaching another by swapping operands:
// Have restarts the op, so a swap of Sp swaps again after a collection. lvm_cond next fuses
cmp_lt(lvm_lt, vop_lt) cmp_lt(lvm_le, vop_le)
cmp_lt(lvm_gt, vop_gt) cmp_lt(lvm_ge, vop_ge)
#undef cmp_lt

// (max a b) (min a b) by `<`'s order, the operand itself; a tray -> elementwise (amax is aextreme)
static lvm(lvm_extreme2) {
 int ismax = (int) g->b;
 word a = Sp[0], b = Sp[1];
 if (trayp(a) || trayp(b)) { g->b = (word) (ismax ? vop_max : vop_min); love_musttail return Ap(lvm_vbin, g); }
 if ((coinp(a) || coinp(b)) && coin_lt(g, a, b)) { g->b = (word) (4 | ismax); love_musttail return Ap(lvm_coin_cmp, g); }   // max asks b < a, min a < b
 intptr_t c = cmp3(g, a, b);
 if (c == cmp_torn) WalkOom()
 love_musttail return Push((ismax ? c >= 0 : c <= 0) ? a : b); }
lvm(lvm_max2) { g->b = (word) 1; love_musttail return Ap(lvm_extreme2, g); }
lvm(lvm_min2) { g->b = (word) 0; love_musttail return Ap(lvm_extreme2, g); }

// --- raw slots on a cask, in the `guts` module, never the book
//   (peepw c i)        -> the word at 8-byte slot i, low 4 bytes | () misuse
//   (pinw c i v)       -> lay v zero-extended into 8-byte slot i -> c | () misuse
//   (peepv c o w s n)  -> n elements of w bytes, stride s from byte o, as a Z tray; n a list
//                         of dims lays them in that shape
//   (pinv c o w s v)   -> the elements of tray v laid that way -> c | () misuse
//   (pinf c o s v)     -> the elements of tray v as 4-byte floats, stride s from byte o -> c | () misuse
//   (pind c o v)       -> a real tray v's elements laid packed from byte o, as they are -> c | () misuse
//   (peepd c o n)      -> n such elements from byte o, as a real tray, the bits as laid; n as
//                         peepv's
// peepv and peepd read a string's bytes as well as a cask's. a stride past the width
// interleaves (harp/play.l's channels). little-endian, unsigned; a float element truncates
// toward zero, as `int` does. flat.l binds getw/putw to the word pair
static lvm(lvm_peepw) {
 word c = Sp[0], out = ZeroPoint;
 if (caskp(c) && charmp(Sp[1])) {
  intptr_t i = getcharm(Sp[1]);
  struct str *s = cask(c)->str;
  if (i >= 0 && (uintptr_t) i < s->len / 8) {
   uint64_t w;
   memcpy(&w, s->bytes + 8 * i, 8);
   out = putcharm((intptr_t) (w & 0xffffffffu)); } }
 Sp[1] = out;
 love_musttail return Nextp(1, 1); }

static lvm(lvm_pinw) {
 word c = Sp[0], out = ZeroPoint;
 if (caskp(c) && charmp(Sp[1]) && charmp(Sp[2])) {
  intptr_t i = getcharm(Sp[1]);
  uint64_t v = (uint64_t) getcharm(Sp[2]) & 0xffffffffu;
  struct str *s = cask(c)->str;
  if (i >= 0 && (uintptr_t) i < s->len / 8) {
   memcpy(s->bytes + 8 * i, &v, 8);
   out = c; } }
 Sp[2] = out;
 love_musttail return Nextp(1, 2); }

// does a run of n at (o, w, s) lie inside len bytes? a division, never n * s, which can wrap
static bool slot_fit(uintptr_t len, intptr_t o, intptr_t w, intptr_t s, uintptr_t n) {
 if (o < 0 || w < 1 || w > 8 || s < w) return false;
 if ((uintptr_t) o > len) return false;
 if (!n) return true;
 uintptr_t room = len - (uintptr_t) o;
 if (room < (uintptr_t) w) return false;
 return n - 1 <= (room - (uintptr_t) w) / (uintptr_t) s; }

// object and complex trays never go down a byte at a time; a vat goes as its tray
static bool numtray(word x) {
 struct tray *t = tray_of(x);
 return t && (t->type == love_Z || t->type == love_R); }

static lvm(lvm_pinv) {
 word c = Sp[0], out = ZeroPoint;
 if (caskp(c) && charmp(Sp[1]) && charmp(Sp[2])
     && charmp(Sp[3]) && numtray(Sp[4])) {
  intptr_t o = getcharm(Sp[1]), w = getcharm(Sp[2]), s = getcharm(Sp[3]);
  struct tray *v = tray_of(Sp[4]);
  uintptr_t n = tray_nelem(v);
  struct str *st = cask(c)->str;
  if (slot_fit(st->len, o, w, s, n)) {
   unsigned char *p = (unsigned char*) st->bytes + o;
   for (uintptr_t i = 0; i < n; i++, p += s) {
    uint64_t x = (uint64_t) tray_get_int(v, i);
    for (intptr_t b = 0; b < w; b++) p[b] = (unsigned char) (x >> (8 * b)); }
   out = c; } }
 Sp[4] = out;
 love_musttail return Nextp(1, 4); }

static lvm(lvm_pinf) {
 word c = Sp[0], out = ZeroPoint;
 if (caskp(c) && charmp(Sp[1]) && charmp(Sp[2]) && numtray(Sp[3])) {
  intptr_t o = getcharm(Sp[1]), s = getcharm(Sp[2]);
  struct tray *v = tray_of(Sp[3]);
  uintptr_t n = tray_nelem(v);
  struct str *st = cask(c)->str;
  if (slot_fit(st->len, o, 4, s, n)) {
   unsigned char *p = (unsigned char*) st->bytes + o;
   for (uintptr_t i = 0; i < n; i++, p += s) {
    float x = (float) tray_get_flo(v, i);
    memcpy(p, &x, 4); }
   out = c; } }
 Sp[3] = out;
 love_musttail return Nextp(1, 3); }

static lvm(lvm_pind) {
 word c = Sp[0], out = ZeroPoint;
 if (caskp(c) && charmp(Sp[1]) && trayp(Sp[2]) && tray(Sp[2])->type == love_R) {
  intptr_t o = getcharm(Sp[1]);
  struct tray *v = tray(Sp[2]);
  uintptr_t n = tray_nelem(v);
  struct str *st = cask(c)->str;
  if (slot_fit(st->len, o, sizeof(flo_t), sizeof(flo_t), n)) {
   memcpy(st->bytes + o, tray_data(v), sizeof(flo_t) * n);
   out = c; } }
 Sp[2] = out;
 love_musttail return Nextp(1, 2); }

// a peep's count n, a rank 1 tray, or a list of dims, a tray of that shape: its rank and
// elements, false where it is neither
static bool peep_shape(word sh, uintptr_t *rank, uintptr_t *n) {
 if (charmp(sh)) return getcharm(sh) < 0 ? false : (*rank = 1, *n = (uintptr_t) getcharm(sh), true);
 uintptr_t r = 0, m = 1;
 for (; chainp(sh); sh = B(sh), r++) {
  if (r == maxrank || !charmp(A(sh)) || getcharm(A(sh)) < 0) return false;
  m = mulsat(m, (uintptr_t) getcharm(A(sh))); }
 return r ? (*rank = r, *n = m, true) : false; }
static void peep_dims(struct tray *v, word sh) {
 if (charmp(sh)) v->shape[0] = (uintptr_t) getcharm(sh);
 else for (uintptr_t i = 0; chainp(sh); sh = B(sh)) v->shape[i++] = (uintptr_t) getcharm(A(sh)); }

static lvm(lvm_peepd) {
 uintptr_t rank, n;
 if (!(caskp(Sp[0]) || strp(Sp[0])) || !charmp(Sp[1]) || !peep_shape(Sp[2], &rank, &n)
     || !slot_fit(bytes_of(Sp[0])->len, getcharm(Sp[1]), sizeof(flo_t), sizeof(flo_t), n)) {
  Sp[2] = ZeroPoint; love_musttail return Nextp(1, 2); }
 uintptr_t bytes = tray_bytes(love_R, rank, n);
 Have(b2w(bytes));
 struct tray *v = ini_tray((struct tray*) Hp, love_R, rank);   // ..the bytes and dims read after Have, which may move them
 Hp += b2w(bytes);
 peep_dims(v, Sp[2]);
 memcpy(tray_data(v), bytes_of(Sp[0])->bytes + getcharm(Sp[1]), sizeof(flo_t) * (size_t) n);
 Sp[2] = word(v);
 love_musttail return Nextp(1, 2); }

_Static_assert(__BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__, "peepv loads an element as the cask lays it");

static lvm(lvm_peepv) {
 word c = Sp[0];
 uintptr_t rank, un;
 if (!(caskp(c) || strp(c)) || !charmp(Sp[1]) || !charmp(Sp[2])
     || !charmp(Sp[3]) || !peep_shape(Sp[4], &rank, &un)
     || !slot_fit(bytes_of(c)->len, getcharm(Sp[1]), getcharm(Sp[2]), getcharm(Sp[3]), un)) {
  Sp[4] = ZeroPoint; love_musttail return Nextp(1, 4); }
 intptr_t n = (intptr_t) un;
 uintptr_t bytes = tray_bytes(love_Z, rank, un);
 Have(b2w(bytes));
 // a collection's restart re-reads the same operands; the cask moved, so pointers come after
 c = Sp[0];
 intptr_t o = getcharm(Sp[1]), w = getcharm(Sp[2]), s = getcharm(Sp[3]);
 struct tray *v = ini_tray((struct tray*) Hp, love_Z, rank);
 Hp += b2w(bytes);
 peep_dims(v, Sp[4]);
 unsigned char const *p = (unsigned char const*) bytes_of(c)->bytes + o;
 intptr_t *d = (intptr_t*) tray_data(v);
 // ..a width at a time, each element one load (memcpy: o and s leave it unaligned); a packed
 // run already the tray's own intptr_t elements needs no widening, so one copy
 if (w == (intptr_t) sizeof(intptr_t) && s == w) memcpy(d, p, sizeof(intptr_t) * (size_t) n);
 else if (w == 1) for (intptr_t i = 0; i < n; i++, p += s) d[i] = *p;
 else if (w == 2) for (intptr_t i = 0; i < n; i++, p += s) { uint16_t x; memcpy(&x, p, 2); d[i] = x; }
 else if (w == 4) for (intptr_t i = 0; i < n; i++, p += s) { uint32_t x; memcpy(&x, p, 4); d[i] = (intptr_t) x; }
 else if (w == 8) for (intptr_t i = 0; i < n; i++, p += s) { uint64_t x; memcpy(&x, p, 8); d[i] = (intptr_t) x; }
 else for (intptr_t i = 0; i < n; i++, p += s) {
  uint64_t x = 0;
  for (intptr_t b = 0; b < w; b++) x |= (uint64_t) p[b] << (8 * b);
  d[i] = (intptr_t) x; }
 Sp[4] = word(v);
 love_musttail return Nextp(1, 4); }

LvDef("peepw", peepw, 2, "guts");
LvDef("pinw", pinw, 3, "guts");
LvDef("peepv", peepv, 5, "guts");
LvDef("pinv", pinv, 5, "guts");
LvDef("pinf", pinf, 4, "guts");
LvDef("pind", pind, 3, "guts");
LvDef("peepd", peepd, 3, "guts");
