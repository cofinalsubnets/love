// ev.c -- ev, vm, the lisp help; the cross-TU seam is love.h
#include "love.h"
#if __STDC_HOSTED__
#include <sys/resource.h>   // getrlimit: c0_room
#endif
#if tco
#define status_yield status_ok
#else
#define status_yield status_eof
#endif
#define argn(nom, i) lvm(nom) { Have1(); Sp[-1] = Sp[i]; Sp -= 1; Ip += 1; love_musttail return Continue(); }
#define quon(nom, v) lvm(nom) { Have1(); Sp -= 1; Sp[0] = putcharm(v); Ip += 1; love_musttail return Continue(); }
#define Ana(n, ...) struct g *n(struct g *g, struct env **c, intptr_t x, ##__VA_ARGS__)
#define Cata(n, ...) struct g *n(struct g *g, struct env **c, ##__VA_ARGS__)
#define incl(e, n) ((e)->len += ((n)<<1))
#define Kp (g->ip)
#define cata1(n, ...) static Cata(n) { return __VA_ARGS__, pull(g, c); }
#define forget() (core_of(g)->root=(mm0),g)
struct env;
typedef Ana(ana);
typedef Cata(cata);
static Ana(ana_2, word a, word b);
static ana ana_c, ana_l, ana_q, ana_v, c0_cond_exit, c0_cond_r;
static Cata(c1_ar, lvm_t *i, word ar);
static cata c1, c1_apn, c1_cond_exit, c1_cond_pop_exit, c1_cur, c1_i,
            c1_ix, c1_recv, c1_ret, c1_var, c1_yield;
static love_noinline Ana(analyze);
static bool
 lambp(struct g *g, word x),
 lexbound(struct g *g, struct env *d, word x);
static lvm_t
 ap_next, help_ret_more, help_ret_scare, lvm_add_coin, lvm_coin_op, lvm_mul_coin,
 lvm_numap, lvm_numtap, lvm_resume, lvm_resumen, lvm_fair, lvm_fairk, lvm_resumek, lvm_setcup;
static struct g
 *love_raise(struct g *c, union u const *K),
 *ana_ap(struct g *g, struct env **c, intptr_t x),
 *ana_ap_r2l(struct g *g, struct env **c, word x),
 *ana_d(struct g *g, struct env **b, word exp),
 *c0_i(struct g *g, struct env **c, lvm_t *i),
 *c0_ix(struct g *g, struct env **c, lvm_t *i, word x),
 *c0_lambda(struct g *g, struct env **c, intptr_t imps, intptr_t exp),
 *enscope(struct g *g, struct env *par, word args, word imps),
 *eset(struct g *g, struct env **c, int k, word v),
 *lbox(struct g *g),
 *ldels(struct g *g, word lam, word l),
 *lset(struct g *g, word y, int k, word v),
 *rev(struct g *g, word l),
 *sset(struct g *g, word s, int k, word v);
static word
 assq(struct g *g, word l, word k),
 eget(struct env *e, int k),
 lget(struct g *g, word y, int k),
 memq(struct g *g, word l, word k),
 sget(struct g *g, word s, int k);
// ev
static love_noinline struct g *c0(struct g *g, lvm_t *y);

// a function's compile state. lets: every name a let binds, (name . box) once its lambda is
// built, else (name . 0), all in scope before any row compiles
enum { EStack, EArgs, EImps, ELets, EBranch, EExit, ESites, EN };
struct env {
 struct env *par; // enclosing scope
 word len,        // thread length: a fixnum, so no store to it needs a barrier
  v[EN]; };       // the mutable scope, as ev.l's (c 'stk) (c 'imp)

static Cata(pull) { return ok(g) ? ((cata*) pop1(g))(g, c) : g; }

static love_inline struct g *c0_ix(struct g *g, struct env **c, lvm_t *i, word x) {
 return incl(*c, 2), push(g, 3, c1_ix, i, x); }

static love_inline struct g *c0_i(struct g *g, struct env **c, lvm_t *i) {
 return incl(*c, 1), push(g, 2, c1_i, i); }

static love_inline word eget(struct env *e, int k) { return e->v[k]; }
static struct g *eset(struct g *g, struct env **c, int k, word v) {
 if (ok(g)) (*c)->v[k] = v, gen_wb_cell(g, (*c)->v + k, v);
 return g; }
// a let's lambda entry is (name . box): the box holds the thread and imports, and backpatch
// and the capture fixpoint write through it, so it is a tablet, never a patched cons (ev.l's mkc)
enum { LThread, LImps };
// a backpatch site: the entry whose thread fills the hole, and the hole -- an interior pointer,
// since c1's clip re-points the terminator; gcp keeps its offset across a move
enum { SEntry, SCell };
static love_inline word sget(struct g *g, word s, int k) {
 return mapget(g, zero, putcharm(k), s); }
static struct g *sset(struct g *g, word s, int k, word v) {
 g = push(g, 3, putcharm(k), v, s);
 if (ok(g = mapput(g))) g->sp++;
 return g; }
static love_inline word lget(struct g *g, word y, int k) {
 return mapget(g, zero, putcharm(k), B(y)); }
static struct g *lset(struct g *g, word y, int k, word v) {   // y rooted: a growing put
 g = push(g, 3, putcharm(k), v, B(y));                       //   allocates
 if (ok(g = mapput(g))) g->sp++;
 return g; }
// sp0 c0_lambda's (thread . imports) -> a box of it, in its place
static struct g *lbox(struct g *g) {
 g = map_new(g);                                       // sp0 map, sp1 pair
 if (!ok(g)) return g;
 g = push(g, 3, putcharm(LThread), A(g->sp[1]), g->sp[0]);
 if (ok(g = mapput(g))) g->sp++;                 // back to sp0 map, sp1 pair
 if (!ok(g)) return g;
 g = push(g, 3, putcharm(LImps), B(g->sp[1]), g->sp[0]);
 if (ok(g = mapput(g))) g->sp++;
 if (!ok(g)) return g;
 return g->sp[1] = g->sp[0], g->sp++, g; }
static struct g *enscope(struct g *g, struct env *par, word args, word imps) {
 uintptr_t const n = Width(struct env) + Width(struct tag);
 g = push(g, 3, par, args, imps);
 if (!ok(g) || !ok(g = have(g, n))) return g;
 struct env *c = bump(g, n);
 c->par = (struct env*) g->sp[0], c->len = zero;
 for (int k = 0; k < EN; k++) c->v[k] = zero;
 c->v[EArgs] = g->sp[1], c->v[EImps] = g->sp[2];
 g->sp += 2, g->sp[0] = (word) tagthread((union u*) c, Width(struct env));
 return g; }

static word memq(struct g *g, word l, word k) {
 for (; chainp(l); l = B(l)) if (eql(g, k, A(l))) return l;
 return 0; }

static word assq(struct g *g, word l, word k) {
 for (; chainp(l); l = B(l)) if (eql(g, k, AA(l))) return A(l);
 return 0; }

static struct g *append(struct g *g) {
 uintptr_t i = 0;
 for (word l; ok(g) && chainp(g->sp[0]); i++)
  l = B(g->sp[0]),
  g->sp[0] = A(g->sp[0]),
  g = push(g, 1, l);
 if (!ok(g)) return g;
 if (i == 0) return g->sp++, g;
 for (g->sp[0] = g->sp[i + 1]; i--; g = gxr(g));
 if (ok(g)) g->sp[1] = g->sp[0], g->sp++;
 return g; }

// the C stack a compile may take below its outermost frame: 3/4 of the host's rlimit, else love_cstack
static uintptr_t c0_room(void) {
 uintptr_t room = love_cstack;
#if __STDC_HOSTED__
 struct rlimit r;
 if (__love_osv != -1 && !getrlimit(RLIMIT_STACK, &r))
  room = r.rlim_cur == RLIM_INFINITY ? 64u << 20 : r.rlim_cur / 4 * 3 > room ? (uintptr_t) (r.rlim_cur / 4 * 3) : room;
#endif
 return room; }

// noinline so callers can tail call
static love_noinline struct g *c0(struct g *g, lvm_t *y) {
 // the opfix prepass; a chain headed by a top is a constructed application, never source,
 // and skipping it ends the recursion through eval
 { word x0 = g->sp[0];
   if (chainp(x0) && (!evenp(A(x0)) || datp(A(x0)))) {
    word of = g->hook[hook_opfix];                      // sealed; zero mid-prel, where all is prefix
    if (evenp(of)) {
     g = eval(gxr(gxl(gxl(pushq(gxl(push(g, 4, x0, zero, zero, of)))))));
     if (!ok(g)) return g;
     g->sp[1] = g->sp[0], g->sp += 1; } } }
 if (!ok(g = enscope(g, (struct env*) zero, zero, zero))) return g;
 struct env *c = (void*) ptr(pop1(g));
 word x = g->sp[0];
 g->sp[0] = (word) c1_yield;
 mm(g, &c); mm(g, &x);
 char here;                                      // g's stack floor, measured from its first compile
 if (!g->c0_floor) g->c0_floor = (uintptr_t) &here > c0_room() ? (uintptr_t) &here - c0_room() : 1;
 if (ok(g = analyze(g, &c, x)))
   g = c1(c0_ix(g, &c, y, word(g->ip)), &c);
 um(g), um(g);
 return g; }

static Cata(c1) {
 uintptr_t l = getcharm((*c)->len);
 g = have(g, l + Width(struct tag));
 if (ok(g)) {
  union u *k = bump(g, l + Width(struct tag));
  memset(k, -1, l * sizeof(word));
  Kp = tagthread(k, l) + l;
  if (ok(g = pull(g, c))) clip(g, Kp); }   // pull emits l words (may GC); Kp is the entry
 return g; }

static Cata(c1_yield) { return g; }

static Cata(c1_cond_pop_exit) { return
 g = eset(g, c, EExit, B(eget(*c, EExit))),
 pull(g, c); }

static Cata(c1_apn) {
 word arity = pop1(g);
 if (arity == putcharm(1)) {
  if (Kp[0].ap == lvm_ret) Kp[0].ap = lvm_tap;
  else Kp -= 1, Kp[0].ap = lvm_ap; }
 else {
  if (Kp[0].ap == lvm_ret) Kp -= 1, Kp[0].ap = lvm_tapn, Kp[1].x = arity;
  else Kp -= 2, Kp[0].ap = lvm_apn, Kp[1].x = arity; }
 return pull(g, c); }

static Cata(c1_i) {
 lvm_t *i = (void*) pop1(g);
 Kp -= 1;
 Kp[0].ap = i;
 return pull(g, c); }

static Cata(c1_ix) {
 lvm_t *i = (void*) pop1(g);
 word x = pop1(g);
 Kp -= 2;
 Kp[0].ap = i;
 Kp[1].x = x;
 gen_wb_cell(g, Kp + 1, x);
 return pull(g, c); }

// a recursive ref: `quote <thread>` if the closure is final, else `quote zero` and the cell
// stashed in the site for ana_d to backpatch
static Cata(c1_recv) {
 word y = pop1(g), site = pop1(g);
 Kp -= 2;
 Kp[0].ap = lvm_quote;
 if (zerop(site)) return
   Kp[1].x = lget(g, y, LThread), gen_wb_cell(g, Kp + 1, Kp[1].x), pull(g, c);
 { struct love_r *mm0 = g->root;                         // sset allocates
   mm(g, &site);
   Kp[1].x = zero;
   g = sset(g, site, SCell, (word) &Kp[1]);
   core_of(g)->root = mm0; }
 return pull(g, c); }

static Cata(c1_ar, lvm_t *i, word ar) { return
 Kp -= 2,
 Kp[0].ap = i,
 Kp[1].x = putcharm(ar),
 pull(g, c); }

static Cata(c1_cur) {
 struct env *e = (void*) pop1(g);
 uintptr_t ar = llen(eget(e, EArgs)) + llen(eget(e, EImps));
 return ar == 1 ? pull(g, c) : c1_ar(g, c, lvm_cur, ar); }

static Cata(c1_ret) {
 struct env *e = (struct env*) pop1(g);
 uintptr_t ar = llen(eget(e, EArgs)) + llen(eget(e, EImps));
 return c1_ar(g, c, lvm_ret, ar); }

cata1(c1_cond_push_branch, g = gxl(push(g, 2, Kp, eget(*c, EBranch))), g = eset(g, c, EBranch, ok(g) ? pop1(g) : zero))
cata1(c1_cond_push_exit, g = gxl(push(g, 2, Kp, eget(*c, EExit))), g = eset(g, c, EExit, ok(g) ? pop1(g) : zero))
cata1(c1_cond_pop_branch, Kp -= 2, Kp[0].ap = lvm_cond, Kp[1].x = A(eget(*c, EBranch)),   // Kp[1] = a same-thread address: no cross-gen edge
      g = eset(g, c, EBranch, B(eget(*c, EBranch))))

static Cata(c1_cond_exit) {
 union u *a = cell(A(eget(*c, EExit)));
 if (a->ap == lvm_ret || a->ap == lvm_tap)
  Kp = memcpy(Kp - 2, a, 2 * sizeof(*Kp));
 else if (a->ap == lvm_tapn)
  Kp = memcpy(Kp - 3, a, 3 * sizeof(*Kp));
 else
  Kp -= 2, Kp[0].ap = lvm_jump, Kp[1].x = (word) a;
 return pull(g, c); }

lvm(_lvm_yieldk) { return
 Ip = Ip[1].m,
 Pack(g),
 encode(g, status_yield); }

// the thread at g->ip, to its yield
static struct g *run(struct g *g) {
#if tco
 if (ok(g)) {
#ifdef LvGcCheck
  g->flags |= GfUnpacked;                             // the registers hold hp and sp
#endif
  g = g->ip->ap(g, g->ip, g->hp, g->sp); }
 return g;
#else
 while (ok(g)) g = g->ip->ap(g);
 if (code_of(g) == status_eof) g = core_of(g);
 return g;
#endif
}

// no fault handler, by design: a hardware fault is a crash whose core names the site
struct g *eval(struct g *g) {
 if (!ok(g)) return g;                        // c0 reads g->sp[0] before any guard of its own
 return run(c0(g, _lvm_yieldk)); }

// f on top, x under it: (f x) in their place, by a thread c0's shape, the call then the yield
struct g *apply(struct g *g) {
 if (!ok(g = have(g, 3 + Width(struct tag)))) return g;
 union u *k = tagthread(bump(g, 3 + Width(struct tag)), 3);
 k[0].ap = lvm_ap, k[1].ap = _lvm_yieldk, k[2].m = g->ip;
 word f = g->sp[0];
 g->sp[0] = g->sp[1], g->sp[1] = f, g->ip = k;          // lvm_ap's order: x on top, f under it
 return run(g); }

// EStack: a let's name for its slot, zero for one slot, a charm n > 0 for n operand slots in
// a row, so a walk costs the names, not the nesting
static uintptr_t es_n(word e) { return charmp(e) && getcharm(e) > 0 ? (uintptr_t) getcharm(e) : 1; }
static uintptr_t es_len(word s) { uintptr_t n = 0; for (; chainp(s); s = B(s)) n += es_n(A(s)); return n; }
static word es_idx(struct g *g, word x, word s) {     // the slots above x's
 word i = 0;
 for (; chainp(s); i += (word) es_n(A(s)), s = B(s)) if (eql(g, x, A(s))) return i;
 return -1; }
static struct g *es_push(struct g *g, struct env **c) {   // one operand slot more
 word s = eget(*c, EStack);
 bool run = chainp(s) && charmp(A(s)) && getcharm(A(s)) > 0;
 g = gxl(push(g, 2, putcharm(run ? getcharm(A(s)) + 1 : 1), run ? B(s) : s));
 return ok(g) ? eset(g, c, EStack, pop1(g)) : g; }
static struct g *es_pop(struct g *g, struct env **c, uintptr_t k) {   // k slots fewer
 word s = eget(*c, EStack);
 for (; k && chainp(s); s = B(s)) {
  uintptr_t n = es_n(A(s));
  if (n > k) {
   g = gxl(push(g, 2, putcharm(n - k), B(s)));
   return ok(g) ? eset(g, c, EStack, pop1(g)) : g; }
  k -= n; }
 return eset(g, c, EStack, s); }

// x onto *c's imports, so c1_var's offset holds; x re-read from there, since the push can GC
static struct g *ana_imp(struct g *g, struct env **c, word *x) {
 g = gxl(push(g, 2, *x, eget(*c, EImps)));
 g = eset(g, c, EImps, ok(g) ? pop1(g) : zero);
 *x = ok(g) ? A(eget(*c, EImps)) : zero;
 return g; }

static Ana(ana_v) {
 word y;
 if (!ok(g)) return g;
 for (struct env *d = *c;; d = d->par) {
  if (zerop(d)) {
   if ((y = stacklook(g, 0, x))) return ana_q(g, c, y);
   // an undefined global, lvm_index's at run time
   return c0_ix(g, c, lvm_index, x); }
  // a name a let binds: its lambda once built, else a slot here or an import from beneath
  if ((y = assq(g, eget(d, ELets), x)) && zerop(B(y))) {
   if (d != *c) {
    incl(*c, 2);
    g = ana_imp(g, c, &x);
    return push(g, 3, c1_var, x, eget(*c, EStack)); }
   if (!memq(g, eget(d, EStack), x)) __builtin_trap();   // a read before its row: boxfix leaves none
   return c0_ix(g, c, lvm_arg, putcharm(es_idx(g, x, eget(d, EStack)))); }
  if (y) {
   // not built yet: a backpatch site on d, the lets-owning scope
   word site = zero;
   if (zerop(lget(g, y, LThread))) {
    mm(g, &d), mm(g, &y);
    g = map_new(g);                                    // the site, at sp0
    if (ok(g)) g = sset(g, g->sp[0], SEntry, y);    // re-read sp0: a grow moves it
    if (ok(g)) g = sset(g, g->sp[0], SCell, zero);
    if (ok(g)) {
     g = gxl(push(g, 2, g->sp[0], eget(d, ESites)));
     if (ok(g)) g = eset(g, &d, ESites, pop1(g)), site = pop1(g); }
    um(g), um(g); }
   incl(*c, 2);
   if (ok(g = push(g, 3, c1_recv, y, site)))
    g = ana_ap(g, c, lget(g, g->sp[1], LImps));
   return g; }
  // a let binding in this scope: a direct stack slot
  if (d == *c && memq(g, eget(d, EStack), x)) return
    c0_ix(g, c, lvm_arg, putcharm(es_idx(g, x, eget(d, EStack))));
  // a let binding, closure var or arg; from an enclosing scope, imported so c1_var's offset holds
  if (memq(g, eget(d, EStack), x) || memq(g, eget(d, EImps), x) || memq(g, eget(d, EArgs), x)) {
   incl(*c, 2);
   if (d != *c) g = ana_imp(g, c, &x);
   return push(g, 3, c1_var, x, eget(*c, EStack)); } } }

static Cata(c1_var) {
 word v = pop1(g), i = (word) es_len(pop1(g)), j = -1; // stack inset
 for (word l = eget(*c, EImps); !zerop(l); l = B(l), i++)
  if (eql(g, v, A(l))) goto out;
 for (word l = eget(*c, EArgs); !zerop(l); l = B(l), i++)
  if (eql(g, v, A(l))) j = i;                  // a repeated param: its last
 i = j;
out:
 return Kp -= 2,
        Kp[0].ap = lvm_arg,
        Kp[1].x = putcharm(i),
        pull(g, c); }

// a compile past its room of C stack scares before the stack runs out
static love_noinline bool c0_deep(struct g *g) {
 char here;
 return (uintptr_t) &here < g->c0_floor; }
static love_noinline struct g *c0_scare(struct g *g) {
 return g->scare = ScareDeep, encode(g, status_scare); }

static love_noinline Ana(analyze) {
 if (!ok(g)) return g;
 if (c0_deep(g)) return c0_scare(g);
 if (nomp(x) && x != ZeroPoint) return ana_v(g, c, x);
 if (!chainp(x)) return ana_q(g, c, x); // non-chains are self quoting
 word a = A(x), b = B(x);
 if (chainp(b)) {                            // a special form; with no operand it is (f) == f
  if (a == g->nom[RnQuote]) return ana_l(g, c, b);
  if (a == g->nom[RnDef]) return ana_d(g, c, b);
  if (a == g->nom[RnCond]) return ana_c(g, c, b); }
 return ana_2(g, c, x, a, b); }

// nom p -> m over x, quoted data kept -> the result on sp0
static struct g *subst1(struct g *g, word x, word p, word m) {
 if (!ok(g)) return g;
 if (c0_deep(g)) return c0_scare(g);
 if (x == p) return push(g, 1, m);
 if (!chainp(x)) return push(g, 1, x);
 if (A(x) == g->nom[RnQuote] && chainp(B(x)) && !chainp(BB(x))) return push(g, 1, x);   // (\ q): a quote is data
 struct love_r *mm0 = g->root;
 mm(g, &x); mm(g, &p); mm(g, &m);
 g = subst1(g, A(x), p, m);
 g = subst1(g, B(x), p, m);
 core_of(g)->root = mm0;
 return gxr(g); }

static struct g *c0_lambda(struct g *g, struct env **c, intptr_t imps, intptr_t exp) {
 union u *k, *ip;
 struct env *d = NULL;
 // imps rooted too: the rename loop allocates
 mm(g, &d); mm(g, &exp); mm(g, &imps);

 // a param shadowing an enclosing binder renames to a fresh mint over the whole operand list:
 // ana_d applies captures by name, and a shadow would hand a site its own value (ev.l's cplam)
 for (bool again = true; again && ok(g);) {
  again = false;
  for (word e = exp; chainp(e) && chainp(B(e)); e = B(e)) {
   word p = A(e), hit = 0; struct str *nm;
   if (!nomp(p) || ((nm = nom_str(g, p)) && len(nm) == 1 && *txt(nm) == '_')) continue;
   for (struct env *d2 = *c; !hit && !zerop(d2); d2 = d2->par)
    hit = memq(g, eget(d2, EArgs), p) || assq(g, eget(d2, ELets), p)
       || memq(g, eget(d2, EStack), p);
   if (!hit) continue;
   mm(g, &p);
   g = have(g, Width(struct mint));
   if (ok(g)) {
    struct mint *y = (struct mint*) bump(g, Width(struct mint));
    ini_missing(y, ++g->next_serial);
    g = subst1(g, exp, p, word(y)); }
   um(g);
   if (ok(g)) exp = pop1(g), again = true;
   break; } }

 g = enscope(g, *c, exp, imps);

 if (ok(g)) {
  d = (struct env*) pop1(g);
  exp = eget(d, EArgs);
  int n = 0;
  for (; chainp(B(exp)); exp = B(exp), n++) g = push(g, 1, A(exp));
  for (g = push0(g); n--; g = gxr(g));
  exp = A(exp); }

 if (ok(g)) {
  g = eset(g, &d, EArgs, g->sp[0]);
  g->sp[0] = (word) c1_yield;
  incl(d, 4);
  g = push(g, 2, c1_cur, d);
  g = analyze(g, &d, exp);
  if (ok(g = push(g, 2, c1_ret, d)))
    ip = g->ip,
    avec(g, ip, g = c1(g, &d)); }

 if (ok(g)) k = g->ip, g->ip = ip, g = gxl(push(g, 2, k, eget(d, EImps)));

 return um(g), um(g), um(g), g; }

static Ana(c0_cond_exit) { return
 incl(*c, 3),
 push(analyze(g, c, x), 1, c1_cond_exit); }

static Ana(c0_cond_r) { return
 !chainp(x) ? c0_cond_exit(g, c, ZeroPoint) :   // the implicit else: ()
 !chainp(B(x)) ? c0_cond_exit(g, c, A(x)) :
 (avec(g, x,
  incl(*c, 2),
  g = analyze(g, c, A(x)),
  g = push(g, 1, c1_cond_pop_branch),
  g = c0_cond_exit(g, c, AB(x)),
  g = push(g, 1, c1_cond_push_branch),
  g = c0_cond_r(g, c, BB(x))), g); }

static struct g *ana_ap(struct g *g, struct env **c, intptr_t x) {
 if (!ok(g)) return g;
 // the quoted cell is read as a nif's code, so it must be a static nif, never heap: on wasm a
 // function pointer is a small index, and `[1].ap == lvm_ret0` would hold of '(3 ..)
 bool imfp =
  g->sp[0] == (word) c1_ix &&
  g->sp[1] == (word) lvm_quote &&
  evenp(g->sp[2]) && !in_data(cell(g->sp[2])->ap) && !in_heap(g, g->sp[2]);
 intptr_t
  ca = llen(x),
  va =
   imfp && cell(g->sp[2])->ap == lvm_cur ?
    getcharm(cell(g->sp[2])[1].x) :
    1;
 bool b1p = ca == 1 && imfp && cell(g->sp[2])[1].ap == lvm_ret0,
      anp = va == ca && ca > 1,
      bnp = anp && cell(g->sp[2])[3].ap == lvm_ret0;

 if (b1p) {
  lvm_t *i = cell(g->sp[2])->ap;
  g->sp += 3;
  g = c0_i(analyze(g, c, A(x)), c, i);
  return g; }

 if (bnp) { // a curried instruction
  lvm_t *i = cell(g->sp[2])[2].ap;
  g->sp += 3;
  g = c0_i(ana_ap_r2l(g, c, x), c, i);
  if (ok(g)) g = es_pop(g, c, (uintptr_t) ca);
  return g; }

 g = push(g, 1, x);
 if (ok(g = es_push(g, c))) {
  x = pop1(g), mm(g, &x);
  if (anp) { // r2l 1 n-ary ap
   g = ana_ap_r2l(g, c, x),
   incl(*c, 2),
   g = push(g, 2, c1_apn, putcharm(ca));
   if (ok(g)) g = es_pop(g, c, (uintptr_t) ca); }
  else while (chainp(x)) // l2r n 1-ary ap
   g = analyze(g, c, A(x)),
   incl(*c, 2),
   g = push(g, 2, c1_apn, putcharm(1)),
   x = B(x);
  um(g), g = es_pop(g, c, 1); }

 return g; }

static struct g *ana_ap_r2l(struct g *g, struct env **c, word x) {
 if (ok(g) && c0_deep(g)) return c0_scare(g);
 if (chainp(x)) {
  word y = A(x);
  avec(g, y, g = ana_ap_r2l(g, c, B(x)));
  g = analyze(g, c, y);
  if (ok(g)) g = es_push(g, c); }
 return g; }

static love_inline bool lambp(struct g *g, word x) {
 return chainp(x) && chainp(B(x)) && chainp(B(B(x))) && A(x) == core_of(g)->nom[RnQuote]; }

// onto a fresh spine, the source never written
static struct g *rev(struct g *g, word l) {          // -> the reversed copy, pushed
 struct love_r *mm0 = core_of(g)->root;
 mm(g, &l);
 g = push(g, 1, zero);
 for (; ok(g) && chainp(l); l = B(l)) g = gxl(push(g, 1, A(l)));
 return forget(); }

// a lexically bound nom shadows a macro (ev.l's wx/cprop twin)
static bool lexbound(struct g *g, struct env *d, word x) {
 for (; !zerop(d); d = d->par)
  if (memq(g, eget(d, EArgs), x) || memq(g, eget(d, EStack), x) ||
      assq(g, eget(d, ELets), x)) return true;
 return false; }

static love_inline Ana(ana_2, word a, word b) {
 if (nomp(a) && (x = stacklook_macro(core_of(g), a)) && !lexbound(g, *c, a)) {  // the scope walk only on a macro hit
  mm(g, &x);
  g = push(g, 1, b);                             // the operands, held over the expansion
  um(g);
  if (ok(g)) b = g->sp[0];                       // the push can collect: b from where it put it
  g = eval(gxr(gxl(gxl(pushq(gxl(push(g, 4, b, zero, zero, x)))))));
  // the expansion takes the opfix prepass, with c0's guard; the operands came in factored,
  // so the pass keeps them whole: (of '(e . operands))
  word e = ok(g) ? g->sp[0] : ZeroPoint, of = core_of(g)->hook[hook_opfixp];   // a scared expansion is no chain
  if (chainp(e) && (!evenp(A(e)) || datp(A(e))) && evenp(of)) {
   g = eval(gxr(gxl(gxl(pushq(gxl(gxl(push(g, 5, e, g->sp[1], zero, zero, of))))))));
   if (ok(g)) g->sp[2] = g->sp[0], g->sp += 2; }
  else if (ok(g)) g->sp[1] = g->sp[0], g->sp += 1;
  return analyze(g, c, ok(g) ? pop1(g) : 0); }
 if (!chainp(b)) return analyze(g, c, a);  // (f) == f, below the macro lane
 return avec(g, b, g = analyze(g, c, a)),
        ana_ap(g, c, b); }

static love_inline Ana(ana_q) { return c0_ix(g, c, lvm_quote, x); }
static love_inline Ana(ana_l) {
 if (!chainp(B(x))) return ana_q(g, c, A(x)); // one operand, no params: quote
 return g = c0_lambda(g, c, zero, x),
        analyze(g, c, ok(g) ? pop1(g) : 0); }
static love_inline Ana(ana_c) {
 return !chainp(B(x)) ? analyze(g, c, A(x)) :
    (g = push(g, 2, x, c1_cond_pop_exit),
     g = c0_cond_r(g, c, ok(g) ? pop1(g) : zero),
     push(g, 1, c1_cond_push_exit)); }
// the let form: sequential and recursive binding
static love_inline struct g *ana_d(struct g *g, struct env **b, word exp) {
 if (!chainp(B(exp))) return analyze(g, b, A(exp));
 struct love_r *mm0 = core_of(g)->root;
 mm(g, &exp);
 // a local body-less let (under a lambda, a let body counted) answers its last row: that name
 // is its body, so it scopes whole
 if (!zerop(eget(*b, EArgs)) && llen(exp) % 2 == 0) {
  word p = exp, k;
  while (chainp(BB(p))) p = BB(p);
  for (k = A(p); chainp(k) && !nomp(k); k = A(k));  // (f x..) define-sugar to the name
  g = gxl(push(g, 2, k, zero));
  g = append(push(g, 1, exp));
  if (!ok(g)) return forget();
  exp = pop1(g); }
 // the letrec*-value rewrite is prel.l's boxfix once it exists, shared with ev.l's feel
 if (ok(g = intern(strof(g, "boxfix")))) {
  word bf = stacklook(g, 0, pop1(g));
  if (bf && evenp(bf)) {
   // (bf 'exp 'out d), out every name an enclosing binder holds, d under a lambda
   g = push(g, 2, zero, bf);
   struct env *e = *b; word l = zero;
   mm(g, &e), mm(g, &l);
   for (; ok(g) && !zerop(e); e = e->par)
    for (int i = 0; i < 3; i++)
     for (l = eget(e, i ? i == 1 ? EStack : ELets : EArgs); ok(g) && chainp(l); l = B(l)) {
      word k = i == 2 && chainp(A(l)) ? A(A(l)) : A(l);   // a let entry is (name . lambda)
      if (nomp(k)) g = gxl(push(g, 1, k)); }
   um(g), um(g);
   g = gxr(push(g, 1, zero)), g = gxl(pushq(g));
   g = gxr(gxl(push(g, 2, putcharm(!zerop(eget(*b, EArgs))), zero)));
   g = gxl(gxl(pushq(gxl(push(g, 2, exp, zero)))));
   g = eval(gxr(g));
   if (ok(g)) exp = pop1(g); } }
 g = enscope(g, *b, eget(*b, EArgs), eget(*b, EImps));
 if (!ok(g)) return forget();
 struct env *q = (struct env*) pop1(g), **c = &q;
 word nom = zero, def = zero, ndef = zero, lam = zero,
      v = zero, d = zero, e = zero, lets = zero;
 mm(g, &nom), mm(g, &def), mm(g, &ndef), mm(g, &lam);
 mm(g, &d); mm(g, &e); mm(g, &v); mm(g, &q); mm(g, &lets);

 // every name in scope before any row compiles: a lambda reads a sibling as an import, never
 // an outer binding of its spelling
 for (d = exp; chainp(d) && chainp(B(d)); d = BB(d)) {
  for (e = A(d); chainp(e) && !nomp(e); e = A(e)); // (f x..) define-sugar to the name
  g = gxl(gxl(push(g, 3, e, zero, lets)));
  if (!ok(g)) return forget();
  lets = pop1(g); }
 g = eset(g, &q, ELets, lets);

 // vars and defs
 while (chainp(exp) && chainp(B(exp))) {
  for (d = A(exp), e = AB(exp); chainp(d) && !nomp(d); e = pop1(g), d = A(d)) {  // a named sym is a chain: stop at it
   g = gxl(push(g, 2, e, zero));
   g = append(gxl(pushq(push(g, 1, B(d)))));
   if (!ok(g)) return forget(); }
  g = gxl(push(g, 2, d, nom));
  g = gxl(push(g, 2, e, def));
  if (!ok(g)) return forget();
  def = pop1(g), nom = pop1(g);
  if (lambp(g, e)) {
   g = push(g, 2, d, lam);
   g = gxl(gxr(lbox(c0_lambda(g, c, zero, B(e)))));
   if (!ok(g)) return forget();
   lam = pop1(g); }
  exp = BB(exp); }

 intptr_t l = llen(nom);
 bool oddp = chainp(exp),
      globp = !oddp && zerop(eget(*b, EArgs)); // top level: global bindings
 if (!oddp) { // no body: the last definition's name
  g = gxl(push(g, 2, A(nom), zero));
  if (!ok(g)) return forget();
  exp = pop1(g); }

 // the capture fixpoint: if e needs d then e needs d's variables
 word j, vars, var;
 do for (j = 0, d = lam; chainp(d); d = B(d))
  for (e = lam; chainp(e); e = B(e)) if (d != e)
   if (memq(g, lget(g, A(e), LImps), AA(d)))
    for (v = lget(g, A(d), LImps); chainp(v); v = B(v))
     if (!memq(g, vars = lget(g, A(e), LImps), var = A(v)))
      j++,
      g = gxl(push(g, 2, var, vars)),
      g = lset(g, A(e), LImps, ok(g) ? pop1(g) : zero);
 while (j);

 // the defined functions leave the import lists: bound lazily when the function runs
 for (e = lam; ok(g) && chainp(e); e = B(e)) {
  g = ldels(g, lam, lget(g, A(e), LImps));
  if (ok(g)) g = lset(g, A(e), LImps, pop1(g)); }

 g = append(push(g, 2, lam, lets));
 g = eset(g, c, ELets, ok(g) ? pop1(g) : zero);
 g = append(gxl(pushq(push(g, 2, nom, exp))));

 if (!ok(g)) return forget();
 exp = pop1(g);

 // the provisional closures cleared, so a ref mid-rebuild takes a backpatch site rather than
 // the stale closure; the imports kept
 for (d = lam; ok(g) && chainp(d); d = B(d)) g = lset(g, A(d), LThread, zero);

 // ndef: def with each closure for its source, consed over the reversed def into literal order.
 // lam runs in that order too, matched by place
 word dl = lam;
 mm(g, &dl);
 for (e = nom, v = def; ok(g) && chainp(e); e = B(e), v = B(v)) {
  word nv;
  if (lambp(g, A(v))) {
   d = A(dl);
   dl = B(dl);
   size_t nb = llen(lget(g, d, LImps)); // frozen: sites already applied it
   g = c0_lambda(g, c, lget(g, d, LImps), BA(v));
   if (!ok(g)) return forget();
   g = lset(g, d, LThread, A(g->sp[0]));        // the pair stays on the stack: either
   if (ok(g)) g = lset(g, d, LImps, B(g->sp[0]));   // put can move it
   if (!ok(g)) return forget();
   if (llen(lget(g, d, LImps)) != nb) __builtin_trap(); // growth: those sites under-apply (ev.l's 'imports-grew)
   nv = g->sp[0], g->sp++; }
  else nv = A(v);
  g = gxl(push(g, 2, nv, ndef));
  if (ok(g)) ndef = pop1(g); }
 if (!ok(g)) return forget();

 // closures final: backpatch each recursive ref
 for (d = eget(*c, ESites); chainp(d); d = B(d)) {
  union u *hole = cell(sget(g, A(d), SCell));
  hole->x = lget(g, sget(g, A(d), SEntry), LThread), gen_wb_cell(g, hole, hole->x); }
 g = eset(g, c, ESites, zero);

 g = rev(g, nom);   // literal order
 if (!ok(g)) return forget();
 nom = pop1(g);
 g = analyze(g, b, exp);
 // the values run in the enclosing scope, which sees a local let's names: a read takes its
 // slot. a global let's value reads a later name as the global
 v = eget(*b, ELets);
 if (!globp) g = append(push(g, 2, lets, v)), g = eset(g, b, ELets, ok(g) ? pop1(g) : zero);
 g = gxl(push(g, 2, zero, e = eget(*b, EStack)));
 g = eset(g, b, EStack, ok(g) ? pop1(g) : zero);
 for (def = ndef; chainp(nom); nom = B(nom), def = B(def))
  g = analyze(g, b, A(def)),
  g = globp && !mintp(A(nom)) ? c0_ix(g, b, lvm_defglob, A(nom)) : g,   // a `_` row (opfix's fresh nom) never reaches the book
  g = gxl(push(g, 2, A(nom), eget(*b, EStack))),
  g = eset(g, b, EStack, ok(g) ? pop1(g) : zero);
 return
  g = eset(g, b, EStack, e),
  g = eset(g, b, ELets, v),
  incl(*b, 2),
  g = push(g, 2, c1_apn, putcharm(l)),
  forget(); }

// the bound functions dropped from an import list, onto a fresh spine, tail first
static struct g *ldels(struct g *g, word lam, word l) {
 if (!ok(g)) return g;
 if (!chainp(l)) return push(g, 1, zero);
 struct love_r *mm0 = g->root;
 mm(g, &lam), mm(g, &l);
 g = ldels(g, lam, B(l));
 if (ok(g) && !assq(g, lam, A(l))) g = gxl(push(g, 1, A(l)));
 return forget(); }

lvm(lvm_defglob) {
 Have(3);
 Sp -= 3;
 word k = Ip[1].x, v = Sp[3];
 Sp[0] = k, Sp[1] = v, Sp[2] = A(g->stack), Pack(g);          // into the head layer
 if (!ok(g = mapput(g))) love_musttail return Ap(_lvm_raise, g);
 Unpack(g), Sp += 1, Ip += 2;
 love_musttail return Continue(); }

lvm(lvm_eval) { Ip++; LvmResume(g, c0, lvm_jump) }

// vm
// the hooks (love.h): lisp the C lanes reach by slot, from (seal-hook n f); an unsealed one traps
word hot_hook(word h) { if (!evenp(h)) __builtin_trap(); return h; }

// numap_drive [ap, ap_next, ret0] runs a hook over [n, hook, x, ret]: a fixnum applied, or
// + and * of functions. each ap_next applies the partial to one more curried argument
static lvm(ap_next) {
 word t = Sp[0]; Sp[0] = Sp[1], Sp[1] = t;
 love_musttail return Ap(lvm_ap, g); }
union u const numap_drive[] = { {lvm_ap}, {.ap = ap_next}, {.ap = lvm_ret0} };
// ..and over four arguments, for hook_obin: [k hook as bs sh ret]
union u const obin_drive[] = { {lvm_ap}, {.ap = ap_next}, {.ap = ap_next}, {.ap = ap_next}, {.ap = lvm_ret0} };

// the glaze's call-out: a native blob lays [arg, clos, RET] and tail-jumps here, so a deep
// callee grows the VM stack, never the C stack
union u const callout_drive[] = { {lvm_ap}, {.ap = lvm_ret0} };
// a probe; a native reaches the drive through g->reach
lvm(lvm_calloutdrive) { love_musttail return Answer(putcharm((intptr_t) callout_drive)); }
// the walkable resume [arg, clos, charm(bb - entry), entry]: an odd offset the walk skips and
// the blob's out-of-pool base, never a stack-interior pointer gcp would be fed
union u const callout_resume[] = { {lvm_ap}, {.ap = lvm_resume} };
lvm(lvm_calloutresume) { love_musttail return Answer(putcharm((intptr_t) callout_resume)); }
// a native's countdown spent with a peer waiting, off the same resume frame [x, charm(bb - entry), entry];
// x is a fixnum, the room to have before the resume
// ..and at word 2 the fair that resumes in place: the record stays in the blob's frame and Sp
// is where it was, so a native with no room left can still ask for x words
// ..and from word 4 a pair of rows for n = 1..8, six words each, a native's call by the
// interpreter's own apply and its miss path: [apo n resumen] over [a1..an f charm(bb - entry) entry]
// and [tapo n 0] over [a1..an f ret], its tail once the native has dropped its frame; one argument
// rides [ap resumen] and [tap 0]
#define callout_n(n) {.ap = lvm_apo}, {.x = putcharm(n)}, {.ap = lvm_resumen}, {.ap = lvm_tapo}, {.x = putcharm(n)}, {.x = putcharm(0)}
// ..and a last word a native holds its return cell's against, to return into a native itself:
// resumen, and in the twin LOVE_G2_COLLECT=1 picks 0, every return the interpreter's
#define callout_rows {lvm_fair}, {.ap = lvm_resume}, {.ap = lvm_fairk}, {.ap = lvm_resumek}, \
 {.ap = lvm_ap}, {.ap = lvm_resumen}, {.x = putcharm(0)}, {.ap = lvm_tap}, {.x = putcharm(0)}, {.x = putcharm(0)}, \
 callout_n(2), callout_n(3), callout_n(4), callout_n(5), callout_n(6), callout_n(7), callout_n(8)
union u const callout_fair[] = { callout_rows, {.ap = lvm_resumen} }, callout_fairc[] = { callout_rows, {.x = 0} };
static lvm(lvm_fair) {
 Have(getcharm(Sp[0]));                                 // x: the words a resume needs, 0 but for a park
 Ip += 1;                                               // a yield resumes at lvm_resume, back into the blob
 if (!(g->flags & GfAsk)) love_musttail return Continue();
 g->next_wait_fd = -1, g->next_wake_at = 0;
 love_musttail return Ap(lvm_yield_sw, g); }
// the cons-tail loop's hole, moved out of the nursery by a collection: [hole, v, resume..], its cup takes v barriered
union u const callout_setcup[] = { {lvm_setcup}, {.ap = lvm_resume} };
static lvm(lvm_setcup) {
 Pack(g);                    // young reads g->hp, which the live Hp may be ahead of
 gen_wb(g, Sp[0], Sp[1]);
 B(Sp[0]) = Sp[1];
 Sp += 1, Ip += 1;
 love_musttail return Continue(); }
// (sortby le l): a merge sort handing each compare back to the VM. values ride two object
// trays, the cursors the stack as charms (the comparator may collect); stable when le answers 1 on ties
enum { sb_va = 1, sb_vb, sb_w, sb_lo, sb_x, sb_y, sb_o, sb_hi, sb_n, sb_pend, sb_le, sb_k };   // off Sp; Sp[0] = the answer, sb_k the caller's next op
// sb_pend: () before the first compare, 1 with an answer waiting, sb_done once merged -- a
// collection at the spine's reservation re-enters the step, which must not re-run a pass
#define sb_done putcharm(2)
static lvm_t sortby_step;
static union u const sortby_drive[] = { {lvm_ap}, {.ap = ap_next}, {.ap = sortby_step} };
static union u const sortby_text[] = { {.ap = sortby_step} };
static struct g *sortby_setup(struct g *g) {
 uintptr_t n = (uintptr_t) love_count(g, g->sp[1]), words = b2w(tray_bytes(love_O, 1, n));
 if (!ok(g = have(g, 2 * words + sb_k + 1))) return g;
 word le = g->sp[0], l = g->sp[1];                                  // re-read past the reservation
 struct tray *a = (struct tray*) g->hp; g->hp += words; ini_tray(a, love_O, 1); a->shape[0] = n;
 struct tray *b = (struct tray*) g->hp; g->hp += words; ini_tray(b, love_O, 1); b->shape[0] = n;
 uintptr_t i = 0;
 for (word p = l; chainp(p); p = B(p)) tray_put_obj(a, i++, A(p));
 for (i = 0; i < n; i++) tray_put_obj(b, i, zero);
 word k = word(g->ip + 1);                                            // a nif runs inline: the caller's next op
 g->sp -= sb_k - 1;                                                   // [le l ..] -> [ans state.. le k ..]
 word *s = g->sp;
 s[0] = zero, s[sb_va] = word(a), s[sb_vb] = word(b);
 s[sb_w] = putcharm(1), s[sb_lo] = putcharm(0), s[sb_x] = putcharm(0), s[sb_y] = putcharm(min(1, n));
 s[sb_o] = putcharm(0), s[sb_hi] = putcharm(min(2, n)), s[sb_n] = putcharm(n), s[sb_pend] = zero, s[sb_le] = le, s[sb_k] = k;
 g->ip = (union u*) sortby_text;
 return g; }
static lvm(sortby_step) {
 uintptr_t n = getcharm(Sp[sb_n]), w = getcharm(Sp[sb_w]), lo = getcharm(Sp[sb_lo]),
           x = getcharm(Sp[sb_x]), y = getcharm(Sp[sb_y]), o = getcharm(Sp[sb_o]), hi = getcharm(Sp[sb_hi]),
           m = min(lo + w, n);
 if (Sp[sb_pend] == sb_done) goto spine;
 if (Sp[sb_pend] != zero) {                                          // (le a[x] a[y]): the left when true
  if (__builtin_expect(!leafp(Sp[0]), 0)) love_musttail return Ap(lvm_measure, g);   // a compound answer: measured, then the step again
  bool left = !leaf_nilp(Sp[0]);
  word v = tray_get_obj(tray(Sp[sb_va]), left ? x++ : y++);
  tray_put_obj(tray(Sp[sb_vb]), o++, v);
  gen_wb(g, Sp[sb_vb], v); }                                         // b may have aged under the comparator
 for (;;) {
  if (x < m && y < hi) {                                             // the next compare
   word xv = tray_get_obj(tray(Sp[sb_va]), x), yv = tray_get_obj(tray(Sp[sb_va]), y);
   Sp[sb_w] = putcharm(w), Sp[sb_lo] = putcharm(lo), Sp[sb_hi] = putcharm(hi);
   Sp[sb_x] = putcharm(x), Sp[sb_y] = putcharm(y), Sp[sb_o] = putcharm(o), Sp[sb_pend] = putcharm(1);
   word le = Sp[sb_le];
   union u *k = oddp(le) ? 0 : cell(le);
   if (k && k[0].ap == lvm_cur && k[1].x == putcharm(2)) {         // arity two: [x y ret] straight into its body
    Sp -= 2, Sp[0] = xv, Sp[1] = yv, Sp[2] = word(sortby_drive + 2);
    Ip = k + 2;
    love_musttail return Continue(); }
   Sp -= 2, Sp[0] = xv, Sp[1] = le, Sp[2] = yv;                    // anything else curries through the drive
   Ip = (union u*) sortby_drive;
   love_musttail return Continue(); }
  while (x < m) { word v = tray_get_obj(tray(Sp[sb_va]), x++); tray_put_obj(tray(Sp[sb_vb]), o++, v); gen_wb(g, Sp[sb_vb], v); }
  while (y < hi) { word v = tray_get_obj(tray(Sp[sb_va]), y++); tray_put_obj(tray(Sp[sb_vb]), o++, v); gen_wb(g, Sp[sb_vb], v); }
  lo += 2 * w;
  if (lo >= n) {                                                     // a pass done: the runs swap trays and double
   word t = Sp[sb_va]; Sp[sb_va] = Sp[sb_vb], Sp[sb_vb] = t;
   w *= 2, lo = 0;
   if (w >= n) break; }
  x = o = lo, m = min(lo + w, n), y = m, hi = min(lo + 2 * w, n); }
 Sp[sb_pend] = sb_done;
spine:
 Have(n * Width(struct chain));                                    // the spine, from the sorted tray (re-read post-GC)
 struct tray *a = tray(Sp[sb_va]);
 struct chain *spine = (struct chain*) Hp;
 Hp += n * Width(struct chain);
 for (uintptr_t i = 0; i < n; i++) ini_chain(spine + i, tray_get_obj(a, i), word(spine + i + 1));
 spine[n - 1].b = ZeroPoint;
 Ip = (union u*) Sp[sb_k];
 Sp += sb_k;                                                          // [ans state.. le k ..] -> [spine ..]
 Sp[0] = word(spine);
 love_musttail return Continue(); }
lvm(lvm_sortby) {
 word l = Sp[1];
 if (nomp(l) || !chainp(l) || !chainp(B(l))) love_musttail return Push(l);   // under two elements: the list itself
 LvmResume(g, sortby_setup) }

// a raise calls (help a b) through numap_drive; help_ret_more hands the result to the raise site's
// [resume a b], so (scare a b) and `missing` resume; any other is observed, then escapes to C
static lvm(help_ret_more) {   // [result resume a b ..] -> resume sees result
 Ip = cell(Sp[1]);
 Sp[3] = Sp[0];
 Sp += 3;
 love_musttail return Continue(); }
static lvm(help_ret_scare) {  // result ignored: scares are not (yet) resumable
 return Pack(g), encode(g, status_scare); }
static union u const help_more_k[] = { {help_ret_more} };
static union u const help_scare_k[] = { {help_ret_scare} };

// a scare's two words, for its help and the exit face
void scare_args(struct g *c, word *a, word *b) {
 intptr_t const s = c->scare;
 if (s == ScareRuntime) { *a = c->sp[1], *b = c->sp[2]; return; }
 word n = c->nom[s >= 0 ? NomOom : NomOom - 1 - s];
 *a = n ? n : zero;                       // boot, before the table
 *b = s >= 0 ? putcharm(s) : s == ScareDeep ? putcharm(c0_room()) : zero; }

// with nothing heard, or still too tight after a collect, the scare goes back to C. callers
// Pack first and enter numap_drive through Raise, whose jump keeps a caught scare off the C stack; help_more_k's raise has [resume a b] on the stack, any other names its case
love_noinline static struct g *love_raise(struct g *c, union u const *K) {
 word h = *task_help(c), a, b;
 if (h != ZeroPoint && avail(c) < 4) {
  struct g *p = please(c, 4);
  if (!ok(p)) return encode(core_of(p), status_scare);
  c = p;                                        // moved: re-derive
  h = *task_help(c); }
 if (h != ZeroPoint && avail(c) >= 4) {
  if (K == help_more_k) a = c->sp[1], b = c->sp[2];
  else scare_args(c, &a, &b);
  word *sp = c->sp -= 4;          // [a h b K | raise site data ..]
  sp[0] = a, sp[1] = h;
  sp[2] = b;
  sp[3] = word(K);
  c->ip = (union u*) numap_drive;
  return c;                       // ok-g: the raise site dispatches numap_drive, in tail
 }
 if (K == help_more_k) c->scare = ScareRuntime;   // only now: a handled scare leaves the reason be
 return encode(c, status_scare);
}
// a failed op's scare, its reason in g->scare; terminal
static lvm(_lvm_unheard) { return g; }   // the scare back to C, so an op's raise stays a jump
#define Raise(K) { if (!ok(g = love_raise(g, K))) love_musttail return Ap(_lvm_unheard, g); \
  Unpack(g); love_musttail return Continue(); }
lvm(_lvm_raise) { g = core_of(g); Raise(help_scare_k) }
// a wait nothing could wake: terminal
lvm(lvm_deadlock) { Pack(g), g->scare = ScareDeadlock; Raise(help_scare_k) }
// (scare a b): the help's result is its value; with nothing heard, terminal
lvm(lvm_scare) {
 Have1();                          // the resume push only: love_raise buys its own frame
 *--Sp = word(Ip + 1);             // [resume a b ..]: help_more_k's layout
 Pack(g); Raise(help_more_k) }
// a name bound to zero is distinct from no entry
static union u const no_entry[1];
// the live book by name, never self-patching. a miss raises (help 'missing nom), terminal
// with nothing heard: a repl's help answers it, a file's stops
lvm(lvm_index) {
 Have1();                          // may GC: no live local yet
 word v = stacklook(g, word(no_entry), Ip[1].x);
 if (v != word(no_entry)) {
  *--Sp = v;
  Ip += 2;
  love_musttail return Continue(); }
 Have(3);                          // a collect here re-dispatches the op
 Sp -= 3;
 Sp[0] = word(Ip + 2), Sp[1] = g->nom[NomMissing], Sp[2] = Ip[1].x;   // help_more_k's layout
 Pack(g); Raise(help_more_k) }
// the fused aps leave Ip on an operand, where a plain Have() would re-dispatch: gc and re-Ap
#define NumapHave(self) if (Sp < Hp + 2) { \
 Pack(g); g = please(g, 2); if (!ok(g)) love_musttail return Ap(_lvm_raise, g); \
 Unpack(g); love_musttail return Ap(self, g); }
// a head of 1 answers its operand and 0 answers 1, by value, ahead of num-ap
#define NumapId(n, x) ((n) == putcharm(1) ? (x) : putcharm(1))
#define NumapK(n) ((n) == putcharm(1) || (n) == zero)
static lvm(lvm_numap) {
 if (NumapK(Sp[1])) {
  Sp[1] = NumapId(Sp[1], Sp[0]), Sp += 1, Ip += 1;
  love_musttail return Continue(); }
 NumapHave(lvm_numap);
 word h = hot_hook(g->hook[hook_numap]);
 word n = Sp[1], x = Sp[0], *dst = Sp - 2, ret = word(Ip + 1);
 dst[0] = n, dst[1] = h, dst[2] = x, dst[3] = ret;
 Sp = dst; Ip = (union u*) numap_drive; love_musttail return Continue(); }
static lvm(lvm_numtap) {
 if (NumapK(Sp[1])) {
  word *r = &Sp[getcharm(Ip[1].x) + 2], k = *r;
  *r = NumapId(Sp[1], Sp[0]), Sp = r, Ip = cell(k);
  love_musttail return Continue(); }
 NumapHave(lvm_numtap);
 word h = hot_hook(g->hook[hook_numap]);
 word fs = getcharm(Ip[1].x), n = Sp[1], x = Sp[0], *dst = &Sp[fs + 2] - 3, ret = Sp[fs + 2];
 dst[0] = n, dst[1] = h, dst[2] = x, dst[3] = ret;
 Sp = dst; Ip = (union u*) numap_drive; love_musttail return Continue(); }

// (seal-hook n f): hook n, behind the lambda gate; -1 the task's help and -2 its stdio skip it.
// any other n traps
lvm(lvm_seal) {
 intptr_t n = getcharm(Sp[0]);
 if (n >= 0 && n < hook_n) {
  if (!evenp(Sp[1])) __builtin_trap();
  g->hook[n] = Sp[1]; }
 else {
  Pack(g);                        // the barrier reads g->hp
  if (n == -1) *task_help(g) = Sp[1], gen_wb_cell(g, task_help(g), Sp[1]);
  else if (n == -2) *task_io(g) = chainp(Sp[1]) ? Sp[1] : ZeroPoint, gen_wb_cell(g, task_io(g), *task_io(g));   // anything but a chain hands the console back
  else __builtin_trap(); }
 Sp += 1, Sp[0] = zero, Ip += 1;
 love_musttail return Continue(); }

// + and * over a lambda: the combinator partial through numap_drive. Ip is at the re-runnable
// opcode, so a plain Have is safe
lvm(lvm_addh) {
 if (coinp(Sp[0]) || coinp(Sp[1])) love_musttail return Ap(lvm_add_coin, g);
 Have(2);
 word h = hot_hook(g->hook[hook_arrange]);
 word fa = Sp[0], ga = Sp[1], *dst = Sp - 2, ret = word(Ip + 1);
 dst[0] = fa, dst[1] = h, dst[2] = ga, dst[3] = ret;
 Sp = dst; Ip = (union u*) numap_drive; love_musttail return Continue(); }
lvm(lvm_mulh) {
 if (coinp(Sp[0]) || coinp(Sp[1])) love_musttail return Ap(lvm_mul_coin, g);
 Have(2);
 word h = hot_hook(g->hook[hook_compose]);
 word fa = Sp[0], ga = Sp[1], *dst = Sp - 2, ret = word(Ip + 1);
 dst[0] = fa, dst[1] = h, dst[2] = ga, dst[3] = ret;
 Sp = dst; Ip = (union u*) numap_drive; love_musttail return Continue(); }

// coin +/*/-//: the kind's method over the raw operands; two kinds, or no method, answer ().
// against a tray it is the object lane's, the method per cell. Ap keeps Ip on the opcode, so
// word(Ip + 1) is the return
static lvm(lvm_coin_op) {
 intptr_t slot = g->b;                              // the kind slot, off the scratch
 word a = Sp[0], b = Sp[1];
 if (coinp(a) && coinp(b) && coin_kind(a) != coin_kind(b))
  love_musttail return Push(ZeroPoint);
 word f = kind_get(g, coinp(a) ? coin_kind(a) : coin_kind(b), slot);
 if (f == ZeroPoint) love_musttail return Push(ZeroPoint);
 if (trayp(a) || trayp(b)) {
  g->b = (word) (slot == KnAdd ? vop_add : slot == KnMul ? vop_mul : slot == KnSub ? vop_sub : vop_quot);
  love_musttail return Ap(lvm_obin, g); }
 Have(2);
 a = Sp[0], b = Sp[1];                              // re-read post-GC
 f = kind_get(g, coinp(a) ? coin_kind(a) : coin_kind(b), slot);
 word *dst = Sp - 2, ret = word(Ip + 1);
 dst[0] = a, dst[1] = f, dst[2] = b, dst[3] = ret;
 Sp = dst; Ip = (union u*) numap_drive; love_musttail return Continue(); }
static lvm(lvm_add_coin) { g->b = (word) (KnAdd); love_musttail return Ap(lvm_coin_op, g); }
static lvm(lvm_mul_coin) { g->b = (word) (KnMul); love_musttail return Ap(lvm_coin_op, g); }
// lvm_sub and lvm_quot intercept coins themselves
lvm(lvm_sub_coin) { g->b = (word) (KnSub); love_musttail return Ap(lvm_coin_op, g); }
lvm(lvm_quot_coin) { g->b = (word) (KnDiv); love_musttail return Ap(lvm_coin_op, g); }

// a coin applied: ((f self) arg) by the kind's ap, else () -- self is Ip, the applied object
lvm(lvm_coin) {
 if (kind_get(g, coin_kind(word(Ip)), KnApply) == ZeroPoint) {
  Ip = cell(*++Sp); *Sp = ZeroPoint; love_musttail return Continue(); }
 Have(2);
 word self = word(Ip), f = kind_get(g, coin_kind(self), KnApply);
 word arg = Sp[0], ret = Sp[1], *dst = Sp - 2;
 dst[0] = self, dst[1] = f, dst[2] = arg, dst[3] = ret;
 Sp = dst; Ip = (union u*) numap_drive; love_musttail return Continue(); }

// (strike kind payload) -> a fresh coin of the kind over the payload.
lvm(lvm_coinmk) {
 Have(Width(struct coin) + Width(struct tag));
 union u *k = (union u*) Hp;
 Hp += Width(struct coin) + Width(struct tag);
 ((struct coin*) k)->ap = lvm_coin;
 ((struct coin*) k)->kind = Sp[0];
 ((struct coin*) k)->payload = Sp[1];
 tagthread(k, Width(struct coin));
 love_musttail return Push(word(k)); }
// (melt x) -> a coin's payload, else x
lvm(lvm_melt) {
 Sp[0] = coinp(Sp[0]) ? coin_melt(Sp[0]) : Sp[0];
 love_musttail return Next(1); }
// (kind x) -> the kind's nom, refined in the hot row: a coin's own name or coin,
// else lambda, cask, vat, port
lvm(lvm_kind) {
 word x = Sp[0], n = ZeroPoint;
 if (coinp(x)) { n = kind_get(g, coin_kind(x), KnName); if (n == ZeroPoint) n = g->nom[KnCoin]; }
 else if (caskp(x)) n = g->nom[KnCask];
 else if (vatp(x)) n = g->nom[KnVat];
 else if (iop(x)) n = g->nom[KnPort];
 else if (kind(x) == KHot) n = g->nom[KnLambda];
 if (n == ZeroPoint) n = g->nom[kind(x)];
 Sp[0] = n;
 love_musttail return Next(1); }
op11(lvm_coinp, coinp(Sp[0]) ? putcharm(1) : zero)   // a struck coin, not the rest of the hot row

lvm(lvm_ap) {
 union u *k;
 if (oddp(Sp[1])) love_musttail return Ap(lvm_numap, g);
 k = cell(Sp[1]), Sp[1] = word(Ip + 1), Ip = k;
 YieldCheck();
 love_musttail return Continue(); }

// tail call
lvm(lvm_tap) {
 if (oddp(Sp[1])) love_musttail return Ap(lvm_numtap, g);
 intptr_t x = Sp[0], j = Sp[1];
 Sp += getcharm(Ip[1].x) + 1;
 Ip = cell(j), Sp[0] = x;
 YieldCheck();
 love_musttail return Continue(); }

// the callee must be a cur of exactly n: the compiler's width is a guess about a name, so a
// miss scares rather than entering a non-function past its prologue
static love_inline bool apn_ok(word f, size_t n) {
 return evenp(f) && cell(f)[0].ap == lvm_cur && cell(f)[1].x == putcharm(n); }

lvm(lvm_apn) {
 size_t n = getcharm(Ip[1].x);
 union u *r = Ip + 2;
 if (!apn_ok(Sp[n], n)) { Pack(g), g->scare = ScareApply; Raise(help_scare_k) }
 Ip = cell(Sp[n]) + 2;
 Sp[n] = word(r);
 YieldCheck();
 love_musttail return Continue(); }

// tail call
lvm(lvm_tapn) {
 size_t n = getcharm(Ip[1].x),
        r = getcharm(Ip[2].x);
 if (!apn_ok(Sp[n], n)) { Pack(g), g->scare = ScareApply; Raise(help_scare_k) }
 Ip = cell(Sp[n]) + 2;
 word *o = Sp;
 for (Sp += r + 1; n--; Sp[n] = o[n]);
 YieldCheck();
 love_musttail return Continue(); }

// an n-ary call of unproven width: the apn frame is laid anyway, a cur of exactly n enters it,
// anything else misses to apo_miss, which answers what the l2r chain would have
lvm(lvm_apo_miss);
lvm(lvm_apo) {
 size_t n = getcharm(Ip[1].x);
 if (__builtin_expect(!apn_ok(Sp[n], n), 0)) love_musttail return Ap(lvm_apo_miss, g);
 union u *r = Ip + 2;
 Ip = cell(Sp[n]) + 2;
 Sp[n] = word(r);
 YieldCheck();
 love_musttail return Continue(); }

lvm(lvm_tapo) {
 size_t n = getcharm(Ip[1].x),
        r = getcharm(Ip[2].x);
 if (__builtin_expect(!apn_ok(Sp[n], n), 0)) love_musttail return Ap(lvm_apo_miss, g);
 Ip = cell(Sp[n]) + 2;
 word *o = Sp;
 for (Sp += r + 1; n--; Sp[n] = o[n]);
 YieldCheck();
 love_musttail return Continue(); }

// [uncn n x1..xn k] pushes x1 on top and enters k: the frame n unc cells lay one at a time
lvm(lvm_uncn) {
 size_t n = getcharm(Ip[1].x);
 Have(n);
 Sp -= n;
 for (size_t i = 0; i < n; i++) Sp[i] = Ip[2 + i].x;
 Ip = Ip[2 + n].m;
 love_musttail return Continue(); }

// the partial of a cur f of m over the frame [a1..an f], m > n: [cur m-n]? [uncn n a1..an f+2],
// laid at k; the caller has room and moves Hp past it
#define PartWords(n, m) (((m) - (n) > 1 ? 2 : 0) + (n) + 3 + Width(struct tag))
static love_inline word part_lay(union u *k, word *sp, size_t n, size_t m) {
 size_t c = m - n > 1 ? 2 : 0;
 union u *j = k + c;
 if (c) k[0].ap = lvm_cur, k[1].x = putcharm(m - n);
 j[0].ap = lvm_uncn, j[1].x = putcharm(n);
 for (size_t i = 0; i < n; i++) j[2 + i].x = sp[i];
 j[2 + n].m = cell(sp[n]) + 2;
 return word(tagthread(k, c + n + 3)); }

// a closure's entry applied to its imports: the entry is a cur of imports + params, so always
// short, and the answer is its partial
lvm(lvm_part) {
 size_t n = getcharm(Ip[1].x), m = getcharm(cell(Sp[n])[1].x), req = PartWords(n, m);
 Have(req);
 word p = part_lay(cell(Hp), Sp, n, m);
 Hp += req;
 Sp += n, Sp[0] = p, Ip += 2;
 love_musttail return Continue(); }

lvm(lvm_tpart) {
 size_t n = getcharm(Ip[1].x), m = getcharm(cell(Sp[n])[1].x), drop = getcharm(Ip[2].x), req = PartWords(n, m);
 Have(req);
 word p = part_lay(cell(Hp), Sp, n, m);
 Hp += req;
 Sp += n + drop + 1, Ip = cell(Sp[0]), Sp[0] = p;   // ret over the frame
 love_musttail return Continue(); }
#undef PartWords

// an apo whose callee is not a cur of n, frame [a1..an f]: a cur of more is its partial; else a
// thread over the values runs the l2r chain and jumps back past the apo, or tail calls for a tapo
lvm(lvm_apo_miss) {
 bool tail = Ip[0].ap == lvm_tapo;
 size_t n = getcharm(Ip[1].x), drop = tail ? getcharm(Ip[2].x) : 0;
 word f = Sp[n];
 if (evenp(f) && cell(f)[0].ap == lvm_cur && (size_t) getcharm(cell(f)[1].x) > n)   // a cur of more: its partial
  love_musttail return Ap((tail ? lvm_tpart : lvm_part), g);
 if (n == 1 && NumapK(f)) {                          // a head of 1 or 0, as lvm_numap answers it
  word r = NumapId(f, Sp[0]);
  if (tail) Sp += 2 + drop, Ip = cell(Sp[0]), Sp[0] = r;
  else Sp[1] = r, Sp += 1, Ip += 2;
  love_musttail return Continue(); }
 size_t S = 2 * n + 4;
 Have(S + Width(struct tag));
 union u *k = cell(Hp), *j = k;
 Hp += S + Width(struct tag);
 j[0].ap = lvm_quote, j[1].x = Sp[n], j += 2;
 for (size_t i = 0; i + 1 < n; i++) j[0].ap = lvm_quoteap, j[1].x = Sp[i], j += 2;
 if (tail) j[0].ap = lvm_quote, j[1].x = Sp[n - 1], j[2].ap = lvm_tap, j[3].x = putcharm(0);
 else j[0].ap = lvm_quoteap, j[1].x = Sp[n - 1], j[2].ap = lvm_jump, j[3].m = Ip + 2;
 Ip = tagthread(k, S);
 Sp += n + 1 + drop;
 love_musttail return Continue(); }

// lvm_resume for the rows: a native is re-entered with callout_room words free, so its next record
// needs no check of its own; LOVE_G2_COLLECT collects on every such return. the collection sits
// out of line, so the return itself keeps no register
static lvm(lvm_resumen_gc) {
 LvmPack(g, please, callout_room); Unpack(g);
 lvm_t *t = (lvm_t*) (Sp[2] + ((word) Sp[1] >> 1));
 Sp[2] = Sp[0]; Sp += 2; love_musttail return Ap(t, g); }
static lvm(lvm_resumen) {
 if (__builtin_expect((uintptr_t) ((char*) Sp - (char*) Hp) < love_g2_room, 0)) love_musttail return Ap(lvm_resumen_gc, g);
 lvm_t *t = (lvm_t*) (Sp[2] + ((word) Sp[1] >> 1));
 Sp[2] = Sp[0]; Sp += 2; love_musttail return Ap(t, g); }
static lvm(lvm_resumek) {
 lvm_t *t = (lvm_t*) (Sp[2] + ((word) Sp[1] >> 1));
 love_musttail return Ap(t, g); }
static lvm(lvm_fairk) {
 Have(getcharm(Sp[0]));
 Ip += 1;
 if (!(g->flags & GfAsk)) love_musttail return Continue();
 g->next_wait_fd = -1, g->next_wake_at = 0;
 love_musttail return Ap(lvm_yield_sw, g); }
lvm(lvm_ret) {
 word n = getcharm(Ip[1].x) + 1;
 Ip = cell(Sp[n]); Sp[n] = Sp[0]; Sp += n; love_musttail return Continue(); }

lvm(lvm_ret0) {
 Ip = cell(Sp[1]); Sp[1] = Sp[0]; Sp += 1; love_musttail return Continue(); }
// [result, charm(bb - entry), entry]: the result to Sp[0], then the blob's resume label.
// Ip is dead across a call-out, the blobs keep theirs in a Sp slot
static lvm(lvm_resume) {
 lvm_t *t = (lvm_t*) (Sp[2] + ((word) Sp[1] >> 1));
 Sp[2] = Sp[0]; Sp += 2; love_musttail return Ap(t, g); }

// kcall : x = Sp[0], k = Ip[1] -> Ip = k, Sp[0] = x
lvm(lvm_kcall) {
 word x = Sp[0];
 union u *stack = Ip + 2, *end = (union u*) ttag(g, stack);
 uintptr_t height = end - stack;
 Have(height);
 *(Sp = memmove(topof(g) - height, stack, height * sizeof(word))) = x;
 Ip = Ip[1].m;
 love_musttail return Continue(); }

// callk : i = Sp[0], k = Ip + 1 -> Ip = i, Sp[0] = k
lvm(lvm_callk) {
 word f_val = Sp[0];                         // the call_cc arg
 if (oddp(f_val)) love_musttail return Next(1);
 word height = topof(g) - Sp;
 uintptr_t n = 2 + height;                   // lvm_kcall, ip + 1, the stack
 Have(n + Width(struct tag) + 1);
 union u *k = (union u*) Hp;
 Hp += n + Width(struct tag);
 k[0].ap = lvm_kcall;
 k[1].m  = Ip + 1;
 memcpy(k + 2, Sp, height * sizeof(word));
 Sp -= 1;
 Sp[0] = word(tagthread(k, n));
 Sp[1] = f_val;
 love_musttail return Ap(lvm_ap, g); }

lvm(lvm_jump) { Ip = Ip[1].m, g->fresh = 0; love_musttail return Continue(); }   // a join is not the way own_fresh walked
// the only compiled truthiness branch (`?`, `&&`, `||`): a compound is measured
lvm(lvm_cond) {
 word x = Sp[0];
 if (charmp(x)) { Ip = getcharm(x) <= 0 ? Ip[1].m : Ip + 2; Sp += 1; love_musttail return Continue(); }
 if (!leafp(x)) love_musttail return Ap(lvm_measure, g);
 Ip = leaf_nilp(*Sp++) ? Ip[1].m : Ip + 2; love_musttail return Continue(); }
lvm(lvm_unc) {
 Have1();
 *--Sp = Ip[1].x;
 Ip = Ip[2].m;
 love_musttail return Continue(); }

lvm(lvm_cur) {
 size_t const S = 3 + Width(struct tag);
 Have(S + 2);
 union u *k = (union u*) Hp, *j = k;
 Hp += S;
 size_t n = getcharm(Ip[1].x);
 if (n > 2) Hp += 2,
            j += 2,
            k[0].ap = lvm_cur,
            k[1].x = putcharm(n - 1);
 j[0].ap = lvm_unc;
 j[1].x = *Sp++;
 j[2].m = Ip + 2;
 Ip = cell(*Sp);
 Sp[0] = (word) tagthread(k, j + 3 - k);
 love_musttail return Continue(); }

lvm(lvm_quote) {
 Have1();
 Sp -= 1;
 Sp[0] = Ip[1].x;
 Ip += 2;
 love_musttail return Continue(); }

// a port applied answers 1, as 0 does
lvm(lvm_port_io) {
 Ip = cell(*++Sp);
 *Sp = putcharm(1);
 love_musttail return Continue(); }

lvm(lvm_arg) {
 Have1();
 Sp[-1] = Sp[getcharm(Ip[1].x)];
 Sp -= 1;
 Ip += 2;
 love_musttail return Continue(); }

// fused (arg <idx> ; ap); resume Ip+2
lvm(lvm_argap) {
 if (__builtin_expect(oddp(Sp[0]), 0)) {              // a fixnum operator: num-ap
  Have1();
  Sp[-1] = Sp[getcharm(Ip[1].x)], Sp -= 1, Ip += 1;   // so numap's Ip+1 resumes at Ip+2
  love_musttail return Ap(lvm_numap, g); }
 Have1();
 Sp[-1] = Sp[getcharm(Ip[1].x)];
 Sp -= 1;
 union u *k = cell(Sp[1]); Sp[1] = word(Ip + 2), Ip = k;
 YieldCheck();
 love_musttail return Continue(); }

// fused (quote <v> ; ap); resume Ip+2
lvm(lvm_quoteap) {
 if (__builtin_expect(oddp(Sp[0]), 0)) {
  Have1();
  Sp[-1] = Ip[1].x, Sp -= 1, Ip += 1;
  love_musttail return Ap(lvm_numap, g); }
 Have1();
 Sp -= 1;
 Sp[0] = Ip[1].x;
 union u *k = cell(Sp[1]); Sp[1] = word(Ip + 2), Ip = k;
 YieldCheck();
 love_musttail return Continue(); }

// fused (arg <idx> ; tap <fs>)
lvm(lvm_argtap) {
 if (__builtin_expect(oddp(Sp[0]), 0)) {
  Have1();
  Sp[-1] = Sp[getcharm(Ip[1].x)], Sp -= 1, Ip += 1;   // fs now at Ip[1]
  love_musttail return Ap(lvm_numtap, g); }
 Have1();
 Sp[-1] = Sp[getcharm(Ip[1].x)];
 Sp -= 1;
 intptr_t x = Sp[0], j = Sp[1];
 Sp += getcharm(Ip[2].x) + 1;
 Ip = cell(j), Sp[0] = x;
 YieldCheck();
 love_musttail return Continue(); }

// 1-word arg and quote ops for the hottest operands
argn(lvm_arg0, 0) argn(lvm_arg1, 1) argn(lvm_arg2, 2) argn(lvm_arg3, 3)
quon(lvm_quo0, 0) quon(lvm_quo1, 1) quon(lvm_quo2, 2) quon(lvm_quo3, 3)
quon(lvm_quom1, -1) quon(lvm_quom2, -2)

// run fusion: one op per run of loads, named in source order (a arg, q quote, p a final apply);
// each index is relative to its own load's Sp, as pushing left to right gives
#define PushA(k) (Sp[-1] = Sp[getcharm(Ip[k].x)], Sp -= 1)
#define PushQ(k) (Sp[-1] = Ip[k].x, Sp -= 1)
#define frun2(nom, p1, p2) lvm(nom) { Have(2); p1(1); p2(2); Ip += 3; love_musttail return Continue(); }
// the operator is what the first load pushed, so the fixnum test sits between; Ip += 2 lands
// numap's Ip+1 past the op
#define frun2p(nom, p1, p2) lvm(nom) { \
 Have(2); p1(1); \
 if (__builtin_expect(oddp(Sp[0]), 0)) { p2(2); Ip += 2; love_musttail return Ap(lvm_numap, g); } \
 p2(2); \
 union u *k = cell(Sp[1]); Sp[1] = word(Ip + 3), Ip = k; \
 YieldCheck(); \
 love_musttail return Continue(); }
frun2(lvm_aa, PushA, PushA) frun2(lvm_aq, PushA, PushQ)
frun2(lvm_qa, PushQ, PushA) frun2(lvm_qq, PushQ, PushQ)
frun2p(lvm_aap, PushA, PushA) frun2p(lvm_aqp, PushA, PushQ)
frun2p(lvm_qap, PushQ, PushA) frun2p(lvm_qqp, PushQ, PushQ)
// load + consumer fusion: arg with the accessor, predicate or branch that eats it, the
// corpus's commonest consumers. the parameter is not `x`, which would hit Ip[1].x
#define fld(nom, val) lvm(nom) { Have1(); word v = Sp[getcharm(Ip[1].x)]; Sp[-1] = (val); Sp -= 1; Ip += 2; love_musttail return Continue(); }
fld(lvm_argcap, chainp(v) ? A(v) : v)
fld(lvm_argcup, chainp(v) ? B(v) : ZeroPoint)
fld(lvm_argtwo, (chainp(v) && !nomp(v)) ? putcharm(1) : zero)
// arg + cond: [Ip]=argcond [Ip+1]=idx [Ip+2]=else [Ip+3]=then. a compound is measured
// as [x measure land op], landing at [ans op ..]
static lvm(lvm_argcond_land) {
 Ip = cell(Sp[1]);
 Ip = leaf_nilp(Sp[0]) ? Ip[2].m : Ip + 3;
 Sp += 2; love_musttail return Continue(); }
static union u const argcond_land[] = { {.ap = lvm_argcond_land} };
lvm(lvm_argcond) {
 word x = Sp[getcharm(Ip[1].x)];
 if (__builtin_expect(!charmp(x) && !leafp(x), 0)) {
  Have(4);
  word *dst = Sp - 4;
  dst[0] = Sp[getcharm(Ip[1].x)], dst[1] = hot_hook(g->hook[hook_net]), dst[2] = word(argcond_land), dst[3] = word(Ip);
  Sp = dst; Ip = (union u*) callout_drive; love_musttail return Continue(); }
 Ip = leaf_nilp(x) ? Ip[2].m : Ip + 3; love_musttail return Continue(); }
// load + predicate + cond, `(? (two? b) ..)`: [Ip]=op [Ip+1]=idx [Ip+2]=else
#define fldc(nom, test) lvm(nom) { word v = Sp[getcharm(Ip[1].x)]; \
 Ip = (test) ? Ip + 3 : Ip[2].m; love_musttail return Continue(); }
fldc(lvm_argtwocond, chainp(v) && !nomp(v))            // two? answers a charm: no leaf_nilp needed

// --- threads read back: threads read back: the symbolic run of one ev wrote (thrun), which lamform prints
// and threadir hands the glaze; the reading of a function = and the hash share, a partial's base
// and args and a native's twin; and the cell doors, which read and patch a thread by index
// a partial is a thread headed by a chain of unc cells (or [lvm_cur n] and the chain). an unc
// cell holds one arg at [1] and a link at [2]; an uncn cell [uncn n x1..xn link] n of them in
// application order. outer cells hold the newest; the base is the last link - 2
static love_inline bool fn_uncp(union u *u) { return u[0].ap == lvm_unc || u[0].ap == lvm_uncn; }
static love_inline int fn_uncw(union u *u) { return u[0].ap == lvm_unc ? 1 : (int) getcharm(u[1].x); }
static love_inline union u *fn_link(union u *u) { return u[0].ap == lvm_unc ? u[2].m : u[2 + getcharm(u[1].x)].m; }
bool fn_partialp(union u *k) {
 return fn_uncp(k) || (k[0].ap == lvm_cur && fn_uncp(k + 2)); }
static love_inline union u *fn_unc0(union u *k) {
 return k[0].ap == lvm_cur ? k + 2 : k; }       // first unc cell
union u *fn_base(union u *k, int *nargs) { // base value + captured-arg count
 union u *u = fn_unc0(k), *link;
 int n = 0;
 for (;;) { link = fn_link(u); n += fn_uncw(u); if (!fn_uncp(link)) break; u = link; }
 return *nargs = n, link - 2; }
word fn_arg(union u *k, int i, int nargs) { // i-th arg in application order
 union u *u = fn_unc0(k);
 int at = nargs - fn_uncw(u);                   // the first index this cell holds
 while (i < at) u = fn_link(u), at -= fn_uncw(u);
 return u[0].ap == lvm_unc ? u[1].x : u[2 + i - at].x; }
// what = and the hash read a function as: a native unwraps to its bytecode twin, which may be
// native again. a native's code word is the arena's, repeated one word ahead (tablet.c's
// nifx). x may be a return address mid-thread, so it is read at the value, never walked
word fn_meaning(struct g *c, word x) {
 while (evenp(x) && in_heap(c, x)) {
  union u *k = cell(x), *cd = k[0].ap == lvm_cur ? k + 2 : k;
  lvm_t *e = cd[0].ap == lvm_lazy ? k[-1].ap : cd[0].ap;      // a woken entry, its chunk unseated
  if ((e != lvm_deferfwd && e != lvm_firstcall && e != lvm_countfwd && !code_in(c, (uintptr_t) e)) || k[-1].ap != e) break;   // or a deferred one, declined or not called yet
  x = cd[1].x; }
 return x; }
// threads that are carriers, not code: known by identity, never by their words
bool fn_carrier(union u *k) {
 return k[0].ap == lvm_cask || k[0].ap == lvm_vat || k[0].ap == lvm_coin || k[0].ap == lvm_port_io; }

// (thrun p s ops cfg) -> (node . pairs), each pair (slot . node), every slot a fresh mint; 0 for
// a thread ev does not write. s the frame's slots, top first; ops 0 or the op names allowed;
// cfg [names k a o c g cap cup two?], names a tablet nif -> name. all of it bumps g->hp up to lim
struct thr {
 struct g *g;
 word ops, names, *cfg, *lim, pairs, node;            // node a return's
 word *s; intptr_t d;                                 // the slot list, its cells laid as garbage
 int full;                                            // past lim: the run is void
 int deep;                                            // conds open: a C frame each, so capped
 union u *thene, *at; };                              // at: the join a stretch ended at
enum { ThrK = 1, ThrA, ThrO, ThrC, ThrG, ThrCap, ThrCup, ThrTwo };   // cfg's rows past names

static word *thr_take(struct thr *t, uintptr_t w) {
 struct g *g = t->g;
 if (t->full || g->hp + w > t->lim) return t->full = 1, (word*) 0;
 return g->hp += w, g->hp - w; }
static love_noinline word thr_cons(struct thr *t, word a, word b) {
 word *c = thr_take(t, Width(struct chain));
 return c ? word(ini_chain((struct chain*) c, a, b)) : ZeroPoint; }
static void thr_slot(struct thr *t, word y) {
 word *c = thr_take(t, 2);
 if (c) c[0] = y, c[1] = word(t->s), t->s = c; }
static love_noinline word thr_l3(struct thr *t, word a, word b, word c) {
 return thr_cons(t, a, thr_cons(t, b, thr_cons(t, c, ZeroPoint))); }
static love_noinline word thr_at(struct thr *t, intptr_t k) {        // (S k), () past the end
 for (word *n = t->s; n; n = (word*) n[1], k--) if (!k) return n[0];
 return ZeroPoint; }
static love_noinline void thr_drop(struct thr *t, intptr_t k) {
 for (; k > 0 && t->d > 0; k--, t->d--) if (t->s) t->s = (word*) t->s[1]; }
static word thr_tk(struct thr *t, word *n, intptr_t d, intptr_t k) { // the top k slots, top first
 word h = ZeroPoint, l = ZeroPoint;
 for (; k > 0 && d > 0; k--, d--, n = n ? (word*) n[1] : 0) {
  word c = thr_cons(t, n ? n[0] : ZeroPoint, ZeroPoint);
  if (t->full) return ZeroPoint;
  if (l == ZeroPoint) h = c; else B(l) = c;
  l = c; }
 return h; }
static love_noinline void thr_push(struct thr *t, word node) {
 word *m = thr_take(t, Width(struct mint)), y = m ? word(ini_missing((struct mint*) m, ++t->g->next_serial)) : ZeroPoint;
 thr_slot(t, y), t->d++;
 t->pairs = thr_cons(t, thr_cons(t, y, node), t->pairs); }
// the apply of the slot n down to the n above it, and ap1 of the one under the top to the top
static love_noinline word thr_apn(struct thr *t, intptr_t n) {
 return thr_cons(t, t->cfg[ThrA], thr_cons(t, thr_at(t, n), thr_cons(t, thr_tk(t, t->s, t->d, n), ZeroPoint))); }
static love_noinline int thr_want(struct thr *t, word nm) {
 if (!chainp(t->ops)) return 1;
 for (word l = t->ops; chainp(l); l = B(l)) if (A(l) == nm) return 1;
 return 0; }
// e lies past p, short of j, within the thread
static int thr_over(struct thr *t, union u *p, union u *j, union u *e) {
 for (union u *q = p, *end = cell(ttag(t->g, p)); q < end; q++) {
  if (q == e) return 1;
  if (q == j) return 0; }
 return 0; }
// a run of loads: 'a an arg operand, 'q a quote operand, '0'..'3' an immediate arg, and
// immediate quotes 'z' 'o' 't' 'h' 'm' 'n' (0 1 2 3 -1 -2); a trailing '+' carries the apply
static struct { lvm_t *op; char s[4]; } const thr_ldt[] = {
 {lvm_arg, "a"}, {lvm_quote, "q"}, {lvm_argap, "a+"}, {lvm_quoteap, "q+"},
 {lvm_aa, "aa"}, {lvm_aq, "aq"}, {lvm_qa, "qa"}, {lvm_qq, "qq"},
 {lvm_aap, "aa+"}, {lvm_aqp, "aq+"}, {lvm_qap, "qa+"}, {lvm_qqp, "qq+"},
 {lvm_arg0, "0"}, {lvm_arg1, "1"}, {lvm_arg2, "2"}, {lvm_arg3, "3"},
 {lvm_quo0, "z"}, {lvm_quo1, "o"}, {lvm_quo2, "t"}, {lvm_quo3, "h"}, {lvm_quom1, "m"}, {lvm_quom2, "n"} };
static int thr_run(struct thr *t, union u *p, union u *st);

// the cells a load spans, 0 for any other op: one that applies is no load
static love_inline int own_load(lvm_t *op) {
 if (op == lvm_arg0 || op == lvm_arg1 || op == lvm_arg2 || op == lvm_arg3 || op == lvm_quo0 || op == lvm_quo1
  || op == lvm_quo2 || op == lvm_quo3 || op == lvm_quom1 || op == lvm_quom2) return 1;
 if (op == lvm_arg || op == lvm_quote) return 2;
 if (op == lvm_aa || op == lvm_aq || op == lvm_qa || op == lvm_qq) return 3;
 return 0; }

// x is g->fresh, made at fresh_at, and only loads lie between that cell and ip: so nothing has
// held it, and the lane at ip may write over it. a few cells at most
bool own_fresh(struct g *g, word x, union u *ip) {
 union u *p = g->fresh_at;
 if (x != g->fresh || !p || (uintptr_t) p >= (uintptr_t) ip) return false;
 p += 1;
 for (int k = 0; k < 4 && (uintptr_t) p < (uintptr_t) ip; k++) {
  int w = own_load(p->ap);
  if (!w) return false;
  p += w; }
 return p == ip; }
#define ThrDeep 2048                                  // conds nested past this read as 0
// the then arm first, which finds the join; the else arm runs to it.
// 0 fails, 1 returns t->node, 2 joins at t->at with t->s
static int thr_branch1(struct thr *t, word test, union u *a, union u *e, union u *st);
static love_noinline int thr_branch(struct thr *t, word test, union u *a, union u *e, union u *st) {
 if (t->deep >= ThrDeep) return 0;
 t->deep++;
 int k = thr_branch1(t, test, a, e, st);
 return t->deep--, k; }
static int thr_branch1(struct thr *t, word test, union u *a, union u *e, union u *st) {
 word *s0 = t->s; intptr_t d0 = t->d;
 union u *th = t->thene;
 t->thene = e;
 int k = thr_run(t, a, st);
 t->thene = th;
 if (k == 2) {
  union u *j = t->at;
  word top = thr_at(t, 0);
  t->s = s0, t->d = d0, t->thene = 0;
  k = thr_run(t, e, j);
  t->thene = th;
  if (k != 2) return 0;
  word c = thr_cons(t, t->cfg[ThrC], thr_cons(t, word(j), thr_l3(t, test, top, thr_at(t, 0))));
  t->s = s0, t->d = d0;
  thr_push(t, c);
  return thr_run(t, j, st); }
 if (k != 1) return 0;
 word n1 = t->node;
 t->s = s0, t->d = d0;
 if (thr_run(t, e, st) != 1) return 0;
 t->node = thr_cons(t, t->cfg[ThrC], thr_cons(t, putcharm(0), thr_l3(t, test, n1, t->node)));
 return 1; }
static int thr_run(struct thr *t, union u *p, union u *st) {
 struct g *g = t->g;
 for (;;) {
  if (t->full) return 0;
  if (p == st) return t->at = p, 2;
  if (!in_live_pool(g, ptr(p))) return 0;
  lvm_t *op = p->ap;
  char const *ld = 0;
  for (uintptr_t i = 0; i < countof(thr_ldt) && !ld; i++) if (thr_ldt[i].op == op) ld = thr_ldt[i].s;
  if (ld) {
   intptr_t i = 1;
   for (; *ld && *ld != '+'; ld++) {
    char c = *ld;
    intptr_t q = c == 'z' ? 0 : c == 'o' ? 1 : c == 't' ? 2 : c == 'h' ? 3 : c == 'm' ? -1 : -2;
    thr_push(t, c == 'a' ? thr_at(t, getcharm(p[i++].x))
              : c >= '0' && c <= '3' ? thr_at(t, c - '0')
              : thr_cons(t, t->cfg[ThrK], thr_cons(t, c == 'q' ? cellval(g, p[i++].x) : putcharm(q), ZeroPoint))); }
   if (*ld == '+') { word n = thr_apn(t, 1); thr_drop(t, 2), thr_push(t, n); }
   p += i;
   continue; }
  if (op == lvm_ret) return t->node = thr_at(t, 0), 1;
  if (op == lvm_argtap) thr_push(t, thr_at(t, getcharm(p[1].x)));
  if (op == lvm_tap || op == lvm_argtap) return t->node = thr_apn(t, 1), 1;
  if (op == lvm_tapn || op == lvm_tapo || op == lvm_tpart) return t->node = thr_apn(t, getcharm(p[1].x)), 1;
  if (op == lvm_ap || op == lvm_apn || op == lvm_apo || op == lvm_part) {
   intptr_t n = op == lvm_ap ? 1 : getcharm(p[1].x);
   word a = thr_apn(t, n);
   thr_drop(t, n + 1), thr_push(t, a), p += op == lvm_ap ? 1 : 2;
   continue; }
  // over the else arm: the then arm's join; any other jumps a folded cond's dead arm
  if (op == lvm_jump) {
   union u *j = p[1].m, *e = t->thene;
   if (j == st || (e && thr_over(t, p, j, e))) return t->at = j, 2;
   p = j;
   continue; }
  if (op == lvm_cond) { word x = thr_at(t, 0); thr_drop(t, 1); return thr_branch(t, x, p + 2, p[1].m, st); }
  if (op == lvm_argcond) return thr_branch(t, thr_at(t, getcharm(p[1].x)), p + 3, p[2].m, st);
  word f = op == lvm_argcap ? t->cfg[ThrCap] : op == lvm_argcup ? t->cfg[ThrCup]
         : op == lvm_argtwo || op == lvm_argtwocond ? t->cfg[ThrTwo] : 0;
  if (f) {
   if (!thr_want(t, f)) return 0;
   word n = thr_l3(t, t->cfg[ThrO], f, thr_cons(t, thr_at(t, getcharm(p[1].x)), ZeroPoint));
   if (op == lvm_argtwocond) return thr_branch(t, n, p + 3, p[2].m, st);
   thr_push(t, n), p += 2;
   continue; }
  if (op == lvm_index) {
   if (chainp(t->ops)) return 0;
   thr_push(t, thr_cons(t, t->cfg[ThrG], thr_cons(t, cellval(g, p[1].x), ZeroPoint))), p += 2;
   continue; }
  // a nif's body op: the cell's shape says its arity, and names says its name
  word const *k = (word const*) fn_nif((intptr_t) op);
  intptr_t n = !k ? 0 : k[1] == (word) lvm_ret0 && k[0] == (word) op ? 1
             : k[0] == (word) lvm_cur && k[3] == (word) lvm_ret0 && k[2] == (word) op ? getcharm(k[1]) : 0;
  word nm = n ? mapget(g, ZeroPoint, word(k), t->names) : ZeroPoint;
  if (nm == ZeroPoint || !thr_want(t, nm)) return 0;
  word o = thr_l3(t, t->cfg[ThrO], nm, thr_tk(t, t->s, t->d, n));
  thr_drop(t, n), thr_push(t, o), p += 1; } }
// p s ops cfg at sp[0..3], the answer in sp[3]. a run out of room gives back the heap and the
// serials, and runs again in twice the room, which may collect
static struct g *thrun(struct g *g) {
 for (uintptr_t want = 0;; want = 2 * want + 64) {
  if (want && !ok(g = have(g, want))) return g;
  word *sp = g->sp, *hp0 = g->hp, cfgv[1 + ThrTwo];
  uint64_t sn = g->next_serial;
  intptr_t nc = 0;
  for (word l = sp[3]; chainp(l) && nc <= ThrTwo; l = B(l)) cfgv[nc++] = A(l);
  int r = 0;
  word ans = 0;
  struct thr t = { g, sp[2], nc > ThrTwo ? cfgv[0] : 0, cfgv, g->sp, ZeroPoint, ZeroPoint, 0, 0, 0, 0, 0, 0 };
  if (evenp(sp[0]) && nc > ThrTwo && tabp(cfgv[0])) {
   word *prev = 0;                                    // the frame's slots, in list order: the head the top
   for (word l = sp[1], *c; chainp(l) && (c = thr_take(&t, 2)); l = B(l), t.d++) {
    c[0] = A(l), c[1] = 0;
    if (prev) prev[1] = word(c); else t.s = c;
    prev = c; }
   r = thr_run(&t, cell(sp[0]), 0) == 1;
   if (r) ans = thr_cons(&t, t.node, t.pairs); }
  if (!t.full) {                                       // the operands stay as they were until the run fits
   if (r) sp[3] = ans;
   else g->hp = hp0, g->next_serial = sn, sp[3] = putcharm(0);
   return g->sp += 3, g; }
  want = (uintptr_t) (g->hp - hp0);
  g->hp = hp0, g->next_serial = sn; } }
LvmWrap(lvm_thrun, thrun)

// the cell doors: peek/poke move values, pick/place instructions, so no code address reaches
// love (pick answers an op index). a wrong cell is safe and meaningless; only bounds are checked:
// a write lands in a live pool, never in () or a static nif
// a terminator: 2 mod 4 into a live pool, which no pointer, charm or instruction is (thumb's
// are odd, wasm's 8 apart)
static love_inline bool termp(struct g *g, word x) {
 return (x & 3) == thread_tag && in_live_pool(g, (word const*) (x & ~(word) 3)); }

// (trim k): a heap thread's -1 slack ahead of its entry k goes. a static nif, data, or a thread
// with a live word ahead (a native's header) stays as it is
lvm(lvm_trim) {
 word x = Sp[0];
 if (evenp(x) && in_live_pool(g, ptr(x)) && !datp(x)) {
  union u *k = cell(x), *h = tag_head(ttag(g, k));
  while (h < k && h->x == (word) -1) h++;
  if (h == k) clip(g, k); }
 Ip++;
 love_musttail return Continue(); }

// (seek i v): the cell i away, or () past the object. up crosses out at a terminator; down,
// where the object below may not be a thread, is held to v's own head
lvm(lvm_seek) {
 intptr_t i = getcharm(Sp[0]);
 word v = Sp[1], r = ZeroPoint;
 if (evenp(v)) {
  union u *b = cell(v), *e = b + i;
  if (!in_live_pool(g, ptr(b))) r = word(e);       // a static nif: no terminator to ask
  else if (in_live_pool(g, ptr(e))) {
   union u *p = i < 0 ? e : b + 1, *q = i < 0 ? b : e + 1;
   while (p < q && !termp(g, p->x)) p++;
   if (p == q && (i >= 0 || e >= tag_head(ttag(g, b)))) r = word(e); } }
 Sp[1] = r, Sp++, Ip++;
 love_musttail return Continue(); }

// (stem v): the head of v's object, which a lambda's value hides behind a leading source
// cell. (span v): the cells from v to the terminator. both () off the heap
lvm(lvm_stem) {
 Sp[0] = evenp(Sp[0]) && in_heap(g, Sp[0]) ? word(tag_head(ttag(g, cell(Sp[0])))) : ZeroPoint;
 Ip++;
 love_musttail return Continue(); }

lvm(lvm_span) {
 Sp[0] = evenp(Sp[0]) && in_heap(g, Sp[0])
  ? putcharm(cell(ttag(g, cell(Sp[0]))) - cell(Sp[0])) : ZeroPoint;
 Ip++;
 love_musttail return Continue(); }

lvm(lvm_peek) {
 word w = evenp(Sp[1]) ? (cell(Sp[1]) + getcharm(Sp[0]))->x : ZeroPoint;
 Sp[1] = cellval(g, w), Sp++, Ip++;
 love_musttail return Continue(); }

// (pick i v): the instruction at cell i as its op index, () where a value sits
lvm(lvm_pick) {
 word w = evenp(Sp[1]) ? (cell(Sp[1]) + getcharm(Sp[0]))->x : ZeroPoint;
 intptr_t j = op_index((intptr_t) w);
 Sp[1] = j < 0 ? ZeroPoint : putcharm(j), Sp++, Ip++;
 love_musttail return Continue(); }

lvm(lvm_poke) {
 if (!evenp(Sp[2])) { *(Sp += 2) = ZeroPoint; love_musttail return Next(1); }
 union u *c = cell(Sp[2]) + getcharm(Sp[0]);
 Pack(g);                    // young reads g->hp, which the live Hp may be ahead of
 if (!in_live_pool(g, ptr(c)) || termp(g, c->x)) { *(Sp += 2) = ZeroPoint; love_musttail return Next(1); }  // never over the wall
 gen_wb_cell(g, c, Sp[1]);   // the cell is in a tagged span, never a chain's field
 c->x = Sp[1]; *(Sp += 2) = word(c); love_musttail return Next(1); }

// (place i c v): instruction c into cell i, barriered as poke is
lvm(lvm_place) {
 intptr_t a = charmp(Sp[1]) ? op_resolve(getcharm(Sp[1])) : 0;   // an index is a charm, always
 if (!evenp(Sp[2]) || !a) { *(Sp += 2) = ZeroPoint; love_musttail return Next(1); }
 union u *c = cell(Sp[2]) + getcharm(Sp[0]);
 Pack(g);
 if (!in_live_pool(g, ptr(c)) || termp(g, c->x)) { *(Sp += 2) = ZeroPoint; love_musttail return Next(1); }
 gen_wb_cell(g, c, (word) a);
 c->x = (word) a; *(Sp += 2) = word(c); love_musttail return Next(1); }

lvm(lvm_spin) {
 size_t n = getcharm(Sp[0]);
 Have(n + Width(struct tag));
 union u *k = (union u*) Hp;
 Hp += n + Width(struct tag);
 Sp[0] = word(memset(tagthread(k, n), -1, n * sizeof(word)));
 love_musttail return Next(1); }
