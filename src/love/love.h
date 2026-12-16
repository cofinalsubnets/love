#pragma once
#include <stdint.h>
#include <stddef.h>
#include <stdbool.h>
#include <stdarg.h>
#include <stdlib.h>

struct g; union u;

// the public face: what a nif, a frontend or a seat needs. the internals follow

// --- the word and its tags ---
#define love_inline inline __attribute__((always_inline))
#define love_noinline __attribute__((noinline))
// a hosted body inle's kernel defines too. natively the name is a weak stub calling through
// n##__slot, which points here and which a kernel image points at its own body: a word of
// data, never written at run time. elsewhere the weak body itself. a link with the kernel's
// body drops the stub either way. love_doorv for void, love_doorlvm for an instruction
#if defined(__mooncc__) && !defined(__wasm__)
#define love_door(T, n, ps, as) T n##__host ps; \
 T (*volatile n##__slot) ps = n##__host; \
 __attribute__((weak, noinline)) T n ps { return n##__slot as; } \
 T n##__host ps
#define love_doorv(n, ps, as) void n##__host ps; \
 void (*volatile n##__slot) ps = n##__host; \
 __attribute__((weak, noinline)) void n ps { n##__slot as; } \
 void n##__host ps
#define love_doorlvm(n) lvm(n##__host); \
 lvm_t *volatile n##__slot = n##__host; \
 __attribute__((weak)) lvm(n) { love_musttail return Ap(n##__slot, g); } \
 lvm(n##__host)
#else
#define love_door(T, n, ps, as) __attribute__((weak, noinline)) T n ps
#define love_doorv(n, ps, as) __attribute__((weak, noinline)) void n ps
#define love_doorlvm(n) __attribute__((weak)) lvm(n)
#endif
// no identical-code folding: the data sentinels' bodies match, and their address is the type tag
#if defined(__GNUC__) && !defined(__clang__) && !defined(__mooncc__)
#define noicf __attribute__((noipa))
#else
#define noicf
#endif
typedef intptr_t word;
#define Width(_) b2w(sizeof(_))
static love_inline size_t b2w(size_t b) {
 size_t q = b / sizeof(word), r = b % sizeof(word);
 return q + (r ? 1 : 0); }
#define countof(_) (sizeof(_)/sizeof(*_))
#define putcharm(_) ((word)(((uintptr_t)(word)(_)<<1)|1))
#define getcharm(_) ((word)(_)>>1)
#define zero putcharm(0)
#define word(_) ((word)(_))   // the cast with its parens; the inner `word` is the typedef
#define oddp(_) ((uintptr_t)(_)&1)
#define evenp(_) !oddp(_)
#define cell(_) ((union u*)(_))
#define charmp oddp
#ifndef EOF
#define EOF (-1)
#endif

// --- build knobs ---
// each #ifndef is a default, the guard a -D door
#ifndef tco
#define tco 1
#endif
// tco=1 without musttail keeps a frame per dispatch and overflows: broken, not slow. tco=0 trampolines
#if defined(__mooncc__) || defined(__clang__) || (defined(__GNUC__) && __GNUC__ >= 15)
#define have_musttail 1
#else
#define have_musttail 0
#endif
#if tco && !have_musttail
#error "no musttail: build -Dtco=0"
#endif
// port read-buffer bytes
#ifndef iobuf
#define iobuf 4096
#endif
// this link bakes the crew from the source it carries; love0 lays that blob, wasm has no self on disk
#if !defined(Love0) && !defined(__wasm__)
# define LvBakeSrc 1
#endif
// initial pool sizes in words; both grow on demand
#ifndef love_minor0
# define love_minor0 (1u << 14)   // ~128 KB
#endif
#ifndef love_major0
# define love_major0 (1u << 16)      // ~512 KB
#endif
#ifndef gc_qn
# define gc_qn 2   // q = gc_qn / gc_qd: the nursery's ceiling, q of the live set (gcsize.l's nurse)
#endif
#ifndef gc_qd
# define gc_qd 1
#endif
#ifndef gc_fn
# define gc_fn 2   // f = gc_fn / gc_fd: a major leaves room for f of its survivors (gcsize.l's more)
#endif
#ifndef gc_fd
# define gc_fd 1
#endif
// the nursery grows while copied/allocated tops 1/ratio (please)
#ifndef gc_ratio
# define gc_ratio 24   // the knee: past it RAM doubles for a flat curve
#endif
// total budget in words (minor + 2*major), 0 unbounded; a device sets its RAM
#ifndef love_budget
# define love_budget 0
#endif
extern uintptr_t love_budget_boot;
// the room a native has when a call returns into it: its largest record, 8 arguments, and slack
#define callout_room 16
extern uintptr_t love_g2_room;              // its bytes; LOVE_G2_COLLECT raises it past any room, a collection on every return into a native
// the C stack bytes c0 may take where the seat says no more: inle's boot stack is a MiB over
// the page tables; a host takes three quarters of its rlimit
#ifndef love_cstack
# define love_cstack (768u << 10)
#endif

// --- status ---
// status rides the 2 pointer tag bits: bit 0 scare, bit 1 more input wanted; eof = both
enum status { status_ok = 0, status_scare = 1, status_more = 2, status_eof = 3 };
#define core_of(p) ((struct g*)((intptr_t)(p)&~(sizeof(intptr_t)-1)))
#define code_of(g) ((enum status)((intptr_t)(g)&(sizeof(intptr_t)-1)))
#define ok(g) (code_of(g) == status_ok)
static love_inline struct g *encode(struct g *g, enum status s) { return
  (struct g*) ((uintptr_t) g | s); }
// the largest ask in words: past it refused, never wrapped. Have adds it to Hp, and a
// kernel heap sits in the top half, so 2^40 (2^26 on 32-bit) keeps far from a wrap
#define words_max ((uintptr_t) -1 >> (sizeof(uintptr_t) > 4 ? 24 : 6))
// a * b, saturating at half the word -- still past words_max, so still a refusal
static love_inline uintptr_t mulsat(uintptr_t a, uintptr_t b) {
 uintptr_t const h = (uintptr_t) 1 << (4 * sizeof(uintptr_t)), top = (uintptr_t) -1 >> 1;
 return (a < h && b < h) || !a || b <= top / a ? a * b : top; }

// --- the vm calling convention ---
#if tco
#define _lvm(n) struct g *n(struct g *restrict g, union u *Ip, word *Hp, word *restrict Sp)
#define Ap(fn, g) fn(g, Ip, Hp, Sp)
#define Continue() Ap(Ip->ap, g)
// bare calls, as musttail's operand may not be a comma. the store is unsequenced against the
// other arguments, so v must not touch Hp or Ip; n and k evaluate twice: literals
#define Next(n) Ip[n].ap(g, Ip + (n), Hp, Sp)
#define Nextp(n, k) Ip[n].ap(g, Ip + (n), Hp, Sp + (k))
#define Answer(v) Ip[1].ap(g, Ip + 1, Hp, (Sp[0] = (v), Sp))
#define Answerp(k, v) Ip[1].ap(g, Ip + 1, Hp, (Sp[k] = (v), Sp + (k)))
#define Push(v) Ip[1].ap(g, Ip + 1, Hp, (*++Sp = (v), Sp))
#ifdef LvGcCheck
// marks whether g->hp/sp are true, so scratch taken unpacked traps (gap)
#define Pack(g) (g->ip = Ip, g->hp = Hp, g->sp = Sp, g->flags &= ~(uint64_t) GfUnpacked)
#define Unpack(g) (Ip = g->ip, Hp = g->hp, Sp = g->sp, g->flags |= GfUnpacked)
#else
#define Pack(g) (g->ip = Ip, g->hp = Hp, g->sp = Sp)
#define Unpack(g) (Ip = g->ip, Hp = g->hp, Sp = g->sp)
#endif
// every vm tail is `love_musttail return ..`, held to the jump (make vmret checks). musttail
// wants matching prototypes, so an op's extra argument rides g->b
#define love_musttail __attribute__((musttail))
#if defined(__GNUC__) && !defined(__clang__) && !defined(__mooncc__)
// no frame address outlives its call in an lvm_ anyway
#pragma GCC diagnostic ignored "-Wmaybe-musttail-local-addr"
#endif
#else
#define _lvm(n) struct g *n(struct g *restrict g)
#define Ap(fn, g) fn(g)
#define Continue() g
#define Next(n) (Ip += (n), g)
#define Nextp(n, k) (Sp += (k), Ip += (n), g)
#define Answer(v) (Sp[0] = (v), Ip += 1, g)
#define Answerp(k, v) (Sp[k] = (v), Sp += (k), Ip += 1, g)
#define Push(v) (*++Sp = (v), Ip += 1, g)
#define love_musttail
#define Hp g->hp
#define Sp g->sp
#define Ip g->ip
#define Pack(g) ((void)0)
#define Unpack(g) ((void)0)
#endif
#define lvm(n) love_noinline noicf _lvm(n)
typedef _lvm(lvm_t);
// the kernel's body under a door's name. a wasm process is an instance of the kernel's own
// module, so there the name calls through the table, whose slot proc.mjs aims at the hosted
// body's __user alias
#if defined(__wasm__)
#define love_kdoor(T, n, ps, as) T n##__kern ps; \
 static T (*const volatile n##__kp) ps = n##__kern; \
 T n ps { return n##__kp as; } \
 T n##__kern ps
#define love_kdoorv(n, ps, as) void n##__kern ps; \
 static void (*const volatile n##__kp) ps = n##__kern; \
 void n ps { n##__kp as; } \
 void n##__kern ps
#define love_klvm(n) lvm(n##__kern); \
 static lvm_t *const volatile n##__kp = n##__kern; \
 lvm(n) { love_musttail return Ap(n##__kp, g); } \
 lvm(n##__kern)
#define love_door_user(n) extern __typeof__(n) n##__user __attribute__((alias(#n)));
#else
#define love_kdoor(T, n, ps, as) T n ps
#define love_kdoorv(n, ps, as) void n ps
#define love_klvm(n) lvm(n)
#define love_door_user(n)
#endif
union u {
 lvm_t *ap;
 word x;
 union u *m;
 union u const *k; };   // threaded code is const: .rodata, or flash
// a C helper that may collect, raises on not-ok: LvmCall steps one, LvmCallp lifts the
// answer over k operands, LvmResume re-enters at g->ip
#define LvmPack(g, f, ...) \
 Pack(g); if (!ok(g = f(g, ##__VA_ARGS__))) love_musttail return Ap(_lvm_raise, g)
#define LvmCall(g, f, ...) { LvmPack(g, f, ##__VA_ARGS__); Unpack(g); love_musttail return Next(1); }
#define LvmCallp(g, k, f, ...) { LvmPack(g, f, ##__VA_ARGS__); Unpack(g); Sp[k] = Sp[0]; love_musttail return Nextp(1, k); }
#define LvmResume(g, f, ...) { LvmPack(g, f, ##__VA_ARGS__); Unpack(g); love_musttail return Continue(); }
#define LvmWrap(n, f) lvm(n) LvmCall(g, f)
// lvm_X over a word-answering host_X of the top 1, 2 or 3 words: its answer replaces them
#define LvmWord1(x) static lvm(lvm_##x) { Sp[0] = host_##x(g, Sp[0]); love_musttail return Next(1); }
#define LvmWord2(x) static lvm(lvm_##x) { Sp[1] = host_##x(g, Sp[0], Sp[1]); love_musttail return Nextp(1, 1); }
#define LvmWord3(x) static lvm(lvm_##x) { Sp[2] = host_##x(g, Sp[0], Sp[1], Sp[2]); love_musttail return Nextp(1, 2); }
// a variable ask is held to the room Sp - Hp, which no n can wrap; a small constant keeps
// the one-instruction Hp + n, which wraps only within 32 KB of the address space's top
#define room(Hp, Sp) (((uintptr_t) (Sp) - (uintptr_t) (Hp)) / sizeof(word))
#define have_gc(n) { g->b = (n); love_musttail return Ap(lvm_gc, g); }
#define Have(n) do { \
  if (__builtin_constant_p(n) && (n) <= 4096) { if (Sp < Hp + (n)) have_gc(n) } \
  else if (room(Hp, Sp) < (uintptr_t) (n)) have_gc(n) } while (0)
#define Have1() Have(1)
#define pop1(g) (*(g)->sp++)
#define op(nom, n, x) lvm(nom) { intptr_t _ = (x); *(Sp += n-1) = _; Ip++; love_musttail return Continue(); }
#define op1(nom, i, x) lvm(nom) { Sp[0] = (x); Ip += i; love_musttail return Continue(); }
#define op11(nom, x) op1(nom, 1, x)
// calls the installed help; the _lvm prefix makes vmret skip it, as it returns to C with none
lvm_t _lvm_raise;
lvm(lvm_gc);                                    // takes its word count in g->b

// --- heap objects ---
struct str {
 lvm_t *ap;
 uintptr_t len;        // bytes[len] is always a NUL
 char bytes[]; };
// a cask: mutable bytes behind a 2-word wrapper, known by its ap
struct cask { lvm_t *ap; struct str *str; };
// a vat: a numeric tray written in place, behind a 2-word wrapper, known by its ap
struct vat { lvm_t *ap; struct tray *tray; };
// a mint: a nameless point, its hot and serial
struct mint {
 lvm_t *ap;
 uintptr_t serial[8 / sizeof(uintptr_t)]; };   // the order key, 64 bits on every word; () is 0, every fresh mint ++next_serial
// a nom: an interned named point; dig caches the spelling hash, so bucket order is not intern history
struct nom {
 lvm_t *ap;
 uintptr_t name, dig; };
struct chain { lvm_t *ap; intptr_t a, b; };
// an immutable typed n-dim array; rank 0 a scalar; payload at shape+rank
struct tray {
 lvm_t *ap;
 uintptr_t type, rank, shape[]; };
#define A(o) two(o)->a
#define B(o) two(o)->b
#define len(_) (((struct str*)(_))->len)
#define txt(_) (((struct str*)(_))->bytes)
#define AB(o) A(B(o))
#define AA(o) A(A(o))
#define BA(o) B(A(o))
#define BB(o) B(B(o))
#define ptr(_) ((word*)(_))
#define str(_) ((struct str*)(_))
#define two(_) ((struct chain*)(_))
#define chain_req Width(struct chain)
#define mint_req Width(struct mint)
#define nom_req Width(struct nom)
#define cask(_) ((struct cask*)(_))
#define vat(_) ((struct vat*)(_))
#define tray(_) ((struct tray*)(_))
#define sym(_) ((struct mint*)(_))
#define nom(_) ((struct nom*)(_))
#define big(_) ((struct big*)(_))
// the unique empty string, out of pool; its own type so the trailing NUL has storage
extern const struct str0 { lvm_t *ap; uintptr_t len; char bytes[8]; } str_empty;
#define EmptyString ((word) &str_empty)
// (): the one serial-0 mint, a const shared by every core so it bakes; serial 0 is never drawn
extern const struct mint mint_zero;
#define ZeroPoint ((word) &mint_zero)
// a serial's words, one on 64 bits and two on 32: a mint's and a tablet's
static love_inline uint64_t serial_get(uintptr_t const *s) {
#if UINTPTR_MAX > 0xffffffffu
 return s[0];
#else
 return s[0] | (uint64_t) s[1] << 32;
#endif
}
static love_inline void serial_set(uintptr_t *s, uint64_t v) {
 s[0] = (uintptr_t) v;
#if UINTPTR_MAX <= 0xffffffffu
 s[1] = (uintptr_t) (v >> 32);
#endif
}
static love_inline uint64_t mint_serial(word x) { return serial_get(sym(x)->serial); }

// --- the core ---
struct port_vt;
#include "kinds.h"
// g->nom, interned at boot: enum q's rows, a kind table's keys and the built-in coins' names, the
// reader's and compiler's names, and the scares' tags
enum { KnName = KN, KnAdd, KnMul, KnApply, KnSub, KnStar, KnDiv,
       KnLt, KnEq, KnInt, KnCeil, KnLambda, KnCask, KnVat, KnPort, KnCoin, KnTally,
       RnQuote, RnList, RnHash, RnTuple, RnTablet, RnIota, RnMono, RnTorn, RnAt, RnComma, RnWeave,
       RnDef, RnCond, NomOom, NomDeep, NomDeadlock, NomCode, NomApply, NomMissing, NomN };
#define nom_names kind_names, "name", "+", "*", "ap", "-", "star", "/", "<", "=", "int", \
 "ceil", "lambda", "cask", "vat", "port", "coin", "tally", "\\", "list", "hash", "tuple", "tablet", "iota", "mono", \
 "torn", "@", ",", "weave", ":", "?", "oom", "deep", "deadlock", "code", "apply", "missing"
// a scare past 0 and up is an oom, the ask its value; a runtime one's two words are on the stack
enum { ScareRuntime = -1, ScareDeep = -2, ScareDeadlock = -3, ScareCode = -4, ScareApply = -5 };   // past runtime, in nom's order
// lisp functions C calls, by (seal-hook n f)'s n; the task's own sit in its node: -1 help, -2 stdio
enum hook {
 hook_numap,     // numeric application (church exponentiation)
 hook_arrange,   // church addition (prel's `arrange`)
 hook_compose,   // composition (church multiplication)
 hook_opfix,     // the operator factor pass
 hook_show,      // show a value as a string
 hook_net,       // the measure of a compound value (prel's `measure`), what C's truth asks
 hook_flow,      // a port as a charlist (post.l's `flow`), the reader's port door
 hook_cats,      // cats over a list no fast lane takes (prel's foldr of +)
 hook_obin,      // an object tray's cells no C lane takes: a tray, a coin, a twin (prel's)
 hook_opfixp,    // the factor pass over a macro's (expansion . operands), the operands kept whole
 hook_opc,       // the reader's operator bytes: a 256-byte text, nonzero where the operator table's names spell
 hook_inport,    // not lisp: the buffered stdin port, once taken; rides no image
 hook_n };

struct g {
 union u *ip;
 word *hp, *sp;
 union u *tasks,  // running tasks; the head is the running one, [6]/[7] its help and stdio
         *parked; // paused tasks
 uint16_t yield_ctr,   // cycles since the last yield
          sweep_ctr;   // fairness yields since the last parked sweep
 int next_wait_fd,     // -1 none
     next_wait_events; // wait_in, or wait_out (connect's handshake); negated, the fd or the clock wakes it (heed)
 uint32_t yield_skip; // fairness yields passed over since the last switch
 // the one scratch word: a port refill, a write's count, a Have's ask. set it as the last
 // act before the return that hands it back
 word b;
 uint64_t next_serial;  // mints, tablets and pids draw it
 uintptr_t next_wake_at, // the next snapshot's wake_at; 0 always runnable
           clock_at;     // the last sweep tick's clock
 word symbols;          // the weak intern map
 uintptr_t len;         // main pool words: the core at its base, [end,hp) young
 struct love_r { word *x; struct love_r *n; } *root;
 struct fz { // finalizers
  union u *p;
  void (*fn)(struct g*, void *);
  struct fz *next; } *fz;
 // the native code arena (love.c), RX between installs; cfree, blobs whose closures died
 struct code *code;
 struct cfree *cfree;
 uint64_t flags; // Gf bits, right before reach, where a native reads them
 // binary addresses a native reads off g, as a blob holding one could not ride an image
 word reach[16];
 intptr_t fair;   // right past reach, where the glaze reads it: native code's countdown, a step
                  // or a call takes one, at 0 it refills
 uintptr_t ticks; // the refills and the vm's fairness yields: work in 64-step units
 uintptr_t n_gc, max_len, max_heap, // collections, peak pool len, peak live heap
           n_seen, n_evac;          // Σ occupancy entering, survivors copied
 // the rem set: old cells that took a young pointer; a rem_miss forces the next collection major
 word *rem;
 uint32_t rem_n, rem_hi, rem_miss;   // bounded by LvRemCap
 intptr_t scare;                          // why the last scare: an oom's ask, or a Scare case
 uintptr_t c0_floor;                      // the lowest C stack address a compile may reach, set by its first
 // the last tray lvm_vbin made, the cell that asked and the slot it was pushed to, no root: a
 // vbin further on may write its answer over it while it is still there and only loads have run
 // (own_fresh). a collection or a jump clears it
 word fresh, *fresh_sp;
 union u *fresh_at;
 // the main pool is all nursery, young [end, hp); old lives in the major block
 word *major_base, *major_hp;
 // the survivors: young that outlived one minor, [sv_base, sv_hp) in a block sv_len long,
 // tenured at their second; sv2 the spare block the next minor copies into
 word *sv_base, *sv_hp, *sv2_base;
 uintptr_t
   major_len,
   sv_len, sv2_len, sv_want, sv_idle, // the blocks' lengths, the room the last minors wanted, minors since it was
   n_minor,                       // majors = n_gc - n_minor
   minor_hi, major_hi,            // peak words one minor / major copied (gauge[14]/[15])
   major_live0,                   // live after the last major: the budget's live set
   win_alloc, win_copied,         // the resize window: overhead = copied/alloc
   n_resize,                      // gauge[13]
   budget,                     // words (minor + 2*major), 0 unbounded
   minor0, major0, ratio;         // nursery floor, major step, setpoint: `tune` moves them, a bake drops them
 union {
  intptr_t v0;
  struct {
   word
     stack,  // the books checked out, ours on top; the macro table is stack[zero]'s
     hook[hook_n],
     lib,        // name -> book (borrow, cite, leave)
     errs,        // errno -> its nom
     kreg,        // name -> (serial . table), post.l's `coin`
     nom[NomN];
   union {
    word x;
    struct io {
     lvm_t *ap;
     struct port_vt const *vt;   // the port's kind
     word ungetc_buf;               // putcharm(EOF) empty
     // prel's tap/jug poke this layout by index: a word added renumbers there
    } *io; }; }; };
 intptr_t end[]; };
// the glaze reads these off g by place: fair right past reach, the run ring and the parked at words 3 and 4
_Static_assert(offsetof(struct g, fair) == offsetof(struct g, reach) + 16 * sizeof(word), "fair rides past reach");
_Static_assert(offsetof(struct g, flags) + 8 == offsetof(struct g, reach), "flags ride before reach");
_Static_assert(offsetof(struct g, tasks) == 3 * sizeof(word) && offsetof(struct g, parked) == 4 * sizeof(word), "the native's peer test");
_Static_assert(offsetof(struct g, next_serial) == (sizeof(word) == 8 ? 64 : 40), "the counters and waits pack: yield_skip fills a hole");

// --- nif registration ---
// .k a nif's threaded code, .ap an lvm_, .x a word; every one immortal (defn). m the module,
// NULL for the global book
struct def { char const *n; union u v; char const *m; };

// LvNif("name", fn, "mod") lays a row in love_nifs, which boot drains through defn; a nif
// rides the image as an index off the bracket. not weak: ld leaves a weak undefined at 0, so
// a link with no LvNif defines the pair itself. the alignment is the array's stride; a literal for mooncc
#if UINTPTR_MAX > 0xffffffffu
#define LvDefAlign 8
#else
#define LvDefAlign 4
#endif
extern struct def const __start_love_nifs[], __stop_love_nifs[];
// nothing references a row: retain keeps --gc-sections from dropping the section
#if defined(__GNUC__) && !defined(__mooncc__) && __GNUC__ >= 11
#define LvNifKeep , retain
#else
#define LvNifKeep
#endif
#define LvNif(nm, fn, mod) \
  static struct def const \
    __attribute__((section("love_nifs"), used, aligned(LvDefAlign) LvNifKeep)) \
    _ainif_##fn = { (nm), { .k = (fn) }, (mod) }
// LvDef("name", x, n, mod): lvm_x as an n-ary nif, currying through lvm_cur
#define LvTab1(f) {{f}, {lvm_ret0}}
#define LvTabN(f, n) {{lvm_cur}, {.x = putcharm(n)}, {f}, {lvm_ret0}}
#define LvTab2(f) LvTabN(f, 2)
#define LvTab3(f) LvTabN(f, 3)
#define LvTab4(f) LvTabN(f, 4)
#define LvTab5(f) LvTabN(f, 5)
#define LvTab6(f) LvTabN(f, 6)
#define LvTab7(f) LvTabN(f, 7)
#define LvTab8(f) LvTabN(f, 8)
#define LvDef(nm, x, n, mod) static union u const nif_##x[] = LvTab##n(lvm_##x); LvNif(nm, nif_##x, mod)

// --- ports ---
// what a device owes; NULL is no method (no readn reads end, no writen discards). none blocks.
//   writen: up to n bytes, count in g->b: >0 landed, 0 no room now, -1 gone. it may
//     allocate, so land nothing after an allocating step
//   readn: up to n waiting bytes: >0, 0 nothing yet, -1 end, owed to every later ask too
//     (test/front/io.l law 3). never allocates
//   athand: of the next n bytes, how many are here; NULL asks the device
struct port_vt {
 struct g*(*flush)(struct g*);
 struct g *(*writen)(struct g*, unsigned char const*, uintptr_t);
 intptr_t (*readn)(struct g*, unsigned char*, uintptr_t);
 uintptr_t (*athand)(struct g*, uintptr_t); };
lvm_t lvm_ret0, lvm_cur, lvm_port_io, lvm_help, lvm_cask, lvm_vat,
// a nif parks: set next_wake_at or next_wait_fd, leave Ip, tail to lvm_yield_sw; it re-runs
      lvm_yield_sw,
// a nif ends the task: stack down to the retval, Ip at a {lvm_task_exit} cell, tail to it
      lvm_task_exit,
// a quit where a task is a process: its worn fds close, then lvm_task_exit
      lvm_task_quit;

// every OS fd port's vtable, the frontend's: its address says an fd is behind (io_fd)
extern struct port_vt const love_fd_port_vt;
// a closed port's: every door a no-op. swapping it in is the close, there is no other mark
extern struct port_vt const closed_vt;
// the horn: PCM out as a port in the fd port's shape, so the write run buffers and parks
// (horn.c). the writen is weak, so a link without horn.c stands
extern struct port_vt const love_horn_vt;
struct g *love_horn_writen(struct g*, unsigned char const*, uintptr_t);
intptr_t love_horn_readn(struct g*, unsigned char*, uintptr_t);
void love_horn_shut(struct io*);               // `close` on one: shut the device under it
// the duct (io.c): a buffered port a love pump feeds and drains; close and seal shut its halves
extern struct port_vt const love_duct_vt;
bool io_duct(struct io const*), duct_ready(struct io const*);
void duct_shut(struct io*, int how);
lvm_t lvm_duct_seal;
// its C face, 16-bit stereo: open -> 0 | -1; write -> bytes, 0 full, -1 gone; lag -> frames
// queued. inle/hda.c the body, horn.c the weak refusals
int k_horn_open(int rate);
intptr_t k_horn_write(unsigned char const*, uintptr_t);
uintptr_t k_horn_lag(void);
void k_horn_close(void);
// the mic, 16-bit: open -> 0 | -1; read -> whole frames' bytes, 0 dry, -1 gone; lag -> unread frames
int k_horn_in_open(int rate, int chans);
intptr_t k_horn_read(unsigned char*, uintptr_t);
uintptr_t k_horn_in_lag(void);
void k_horn_in_close(void);

// weak no-op, the host's close(2); io_alloc's finalizer calls it
void love_fd_close(int fd);

// the fd port; nothing casts to it without io_fd, -1 for a tap, a jug or a closed port
struct fio { struct io io; word fd; };
intptr_t io_fd(struct io const*);
// the buffered port: rbuf/wbuf a str or 0, [rpos,rlen) the read run, wlen the write prefix.
// static ports stay bare
struct bio { struct fio f; word rbuf, rpos, rlen, wbuf, wlen; };
// 0 or no-op on a bare port: pending, the read buffer's bytes; drain pops up to n
uintptr_t
 io_pending(struct g*, struct io*),
 io_read_drain(struct g*, struct io*, unsigned char*, uintptr_t),
// moves the run's position, answering how far: n > 0 gives back, n < 0 takes
 io_unread(struct g*, struct io*, intptr_t),
 io_wpending(struct g*, struct io*);  // what the device would not take
struct g
 *io_wflush(struct g*, struct io*),
// close and seal wflush, then park on a nonzero wpending: never shut an fd on a residue
 *io_alloc(struct g *g, int fd);
// raw bytes at an fd, for the finalizer draining a dying port; weak no-op, the host's write(2)
void love_fd_drain(int fd, void const*, uintptr_t);

// the raw-fd lanes (fd.c), for a charm operand: unbuffered, >0 landed, 0 busy, -1 gone
intptr_t love_fd_readn(struct g*, int fd, unsigned char *dst, uintptr_t);
intptr_t love_fd_writen(int fd, unsigned char const *src, uintptr_t);
uintptr_t love_fd_say(int fd, unsigned char const *src, uintptr_t);
intptr_t port_fd(word);                         // the fd under a love port, or -1
uintptr_t love_fd_write_all(int, unsigned char const*, uintptr_t);   // land every byte, waiting
extern struct port_vt const to_vt, closed_vt, ci_vt, state_vt;
// poll(2)'s struct pollfd, so the host polls the block directly (main.c static-asserts it)
struct wait_fd { int fd; short events, revents; };

// poll(2)'s bits (main.c asserts). never OR them: a socket is nearly always writable, a reader spins
#define wait_in  1
#define wait_out 4

void wait_fds(struct wait_fd *fds, int n, uintptr_t ticks),
    ready_fds(struct wait_fd *fds, int n);                  // non-blocking
bool ready(int fd, int events);

// --- the seat's doors ---
// posix.c..
struct g *love_argv_marshal(struct g*, char***);   // argv -> char** in the heap gap
// the file a marshalled argv execs: the path a (path . name) head laid past the NULL, else argv[0]
static love_inline char const *argv_file(char **cav) {
 char **p = cav;
 while (*p) p++;
 return p[1] ? p[1] : cav[0]; }
void host_spawn_guard(struct g*, int);            // exec-bound forks drop the pools
int raw_mode(intptr_t on);                      // the (raw on) latch; main.c's repl too
size_t host_selfpath(char*, size_t);
// ..image.c..
struct image_opt;
int bake_move(int src, int dst, uint64_t soff, uint64_t doff, uint64_t n, char *win);
// ..image.c's elf writer: 0 laid, >0 not laid for growth, <0 failed
int image_lay(int src, int dst, void const *buf, uintptr_t len, void const *rt, uintptr_t rtlen, char *win);
unsigned char const *baked_rt(uintptr_t *n);   // a bake's picked runtime table, or NULL
int image_bake(struct g*, char const *out, int bare, struct image_opt const*), baked_pick(void const **blob, uintptr_t *blen);
struct g *image_load(char const*, int*), *image_dump(struct g*, char const*, struct image_opt const*);
extern uint64_t baked_image[];
extern uintptr_t baked_image_len, baked_rt_len;
// ..gz.c and the other codecs..
intptr_t inflate_raw(unsigned char const*, uintptr_t, unsigned char*, uintptr_t),
         inflate_dict(unsigned char const*, uintptr_t, unsigned char*, uintptr_t, unsigned char const*, uintptr_t),
         deflate_raw(struct g*, unsigned char const*, uintptr_t, unsigned char*, uintptr_t),
         deflate_dict(struct g*, unsigned char const*, uintptr_t, unsigned char const*, uintptr_t, unsigned char*, uintptr_t),
         deflate_hot(struct g*, unsigned char const*, uintptr_t const*, uintptr_t, unsigned char*, uintptr_t, uintptr_t*, unsigned char*, uintptr_t),
         inflate_shared(unsigned char const*, uintptr_t, unsigned char*, uintptr_t, void*);
uintptr_t inflate_tabs_size(void);
int inflate_tabs_load(unsigned char const*, uintptr_t, void*), inflate_shared_is(unsigned char const*, uintptr_t);
uintptr_t zstde_dict(unsigned char const*, uintptr_t, unsigned char const*, uintptr_t const*, uintptr_t, int, unsigned char*, uintptr_t,
                     unsigned char*, uintptr_t, uintptr_t*),
          zstde_cap(uintptr_t), zstd_dict_size(void);
int zstd_dict_load(void*, unsigned char const*, uintptr_t);
intptr_t zstd_dict_into(void const*, unsigned char const*, uintptr_t, unsigned char*, uintptr_t);
unsigned char *zstd_whole(unsigned char const*, uintptr_t, unsigned char const*, uintptr_t, uintptr_t*);
intptr_t bz2_into(unsigned char const*, uintptr_t, unsigned char*, uintptr_t),
         lzma2_into(unsigned char const*, uintptr_t, unsigned char*, uintptr_t);
uint32_t crc32(unsigned char const*, uintptr_t);
void sha256_of(unsigned char const*, uintptr_t, unsigned char*);
// the thread pool (pool.c): fn(ctx, i) for chunks 0..n-1, C kernels only
void scare_args(struct g*, word*, word*);
void par_run(intptr_t, void (*)(void*, intptr_t), void*);
intptr_t par_width(intptr_t);
// ..threads where moonlibc has them; the load it sizes by (sys/load.c): fds held open, and
// the counters at the last read
#if defined(__mooncc__) && !defined(__wasm__) && __STDC_HOSTED__
#define PoolThreads 1
#else
#define PoolThreads 0
#endif
struct load { int fd, fp; uint64_t idle0, tot0, psi0, self0; };
void load_open(struct load*);
uint64_t load_ns(void), load_spare(struct load*, int, uint64_t, uint64_t);
int load_cores(int);
// the carried source (archive/srctree.h); noblob.c's zero without one
extern unsigned char const srctree[];
extern uintptr_t const srctree_len;
// /love on the host (sys/lvfs.c): the one tree (NULL none), a path's place in it (-1 not the
// tree's, -2 absent, -3 a directory, else its entry) and canonical name, stat, listing, a read port
struct tree *tree_carried(void);
intptr_t lovefs_at(char const *p, char *c, uintptr_t *cn);
struct vfs_st;
int lovefs_stat_at(char const *c, uintptr_t cn, struct vfs_st *st);
int lovefs_child(char const *c, uintptr_t cn, int *cur, char const **name, uintptr_t *len, bool *dir);
struct g *lovefs_port(struct g *g, uintptr_t i);
extern unsigned char const rootfs[];          // src/inle/rootfs/ as a plain tar
extern uintptr_t const rootfs_len;

uint64_t love_clock(void);   // epoch ms, the scale of (clock t) and every mtime
int64_t nclock(void); // ns; the null seat degrades to ms
// the kernel underneath (moonlibc's os.c): 0 unprobed, 1 linux, 2 freebsd, 3 netbsd, <0 inle
extern long __love_osv;
void love_sleep(uintptr_t ticks); // at most ticks (0 forever), no input wakeup; default no-op

// the one door to the heap, every pool and scratch block: realloc, and 0 n frees on any libc
static love_inline void *love_realloc(void *p, size_t n) { return n ? realloc(p, n) : (free(p), NULL); }

// --- the runtime's entry ---
// egg applies boot/egg.l to the corpus: the compiler by c0, then the corpus through itself as `ev`
struct g
 *ini(void),
 *evals(struct g*, const char*),      // ..keeping the last form's value at sp[0]
 *evals_(struct g*, const char*),
 *egg(struct g*, char const*, char const*, char const*),  // (egg, corpus, post)
 *defn(struct g*, struct def const*, uintptr_t),                // immortal values only
 *defv(struct g*, char const*),                // a live heap value at sp[0], left there
 *love_open(struct g*),      // a fresh writable layer: every session opens with it
 *shelve(struct g*),   // drop the link below the head
 // the baked source main.c and kmain.c warm from (main.c): the egg's texts, then the glaze
 *cats_egg(struct g*),
 *cats_glaze(struct g*);
// the glaze exists here and this vm can call it: it emits the tail-threaded lvm ABI, which a
// trampoline build lacks
#if (defined(__x86_64__) || defined(__aarch64__) || defined(__riscv) || (defined(__arm__) && defined(__unix__))) && tco
#define LvGlazed 1
#endif
enum status fin(struct g*);
// the stdio-free image codec. a kept absolute must aim inside the binary's own load segments,
// which one ASLR delta shifts; anything else is refused. a refusal names its first offenders
// (word offset, value, ap) and why: 2 compaction scared, 3 oom, 4 an unencodable word, 5 root
// table small, 6 an unencodable root, 8 past the lane floor, 10 no room for ranks, 11 rank walk out
struct image_bad { uintptr_t q[3 * 2]; int n, why; };
// the running stack rides as ballast; load resets sp/ip
void *image_save(struct g*, uintptr_t *outlen, struct image_bad*);
// chunk: a stream chunk's words (0 default); hot: nhot ranges [a, b) a profile touched, laid
// first, more ranges ahead of fewer
// rtset: lay rt (nrt bytes, 0 none) as the runtime table, not the binary's own carried on
struct image_opt { uintptr_t chunk; uint64_t const *hot; uintptr_t nhot; void const *rt; uintptr_t nrt; int rtset; };
void *image_save2(struct g*, uintptr_t *outlen, struct image_bad*, struct image_opt const*);
uint64_t *image_prof(unsigned char const *s, uintptr_t sn, uintptr_t *n);
struct g
 *love_image_load(void const *buf, uintptr_t len, int kept);   // kept: buf outlives the session; 2: and the image may wake lazily
int image_why(void const *buf, uintptr_t len);   // a header refused: 0 no, 1 another format, 2 another binary's, 3 other C, 4 damaged
uint64_t image_carried_c(void);                  // the carried C's crc and length, 0 for none
// a lazy image's pool given up: its pages open, its state gone
void image_drop(word const *pool);
// before a warm fork: wake what any process of this image would
void image_warm(void);
void code_warm(struct g *g);

// ";; a b\n" to the err port from the stashed data; the bare scare ";; oom (ask nursery major)\n"
void scare_face(struct g*);

extern struct fio love_stdin, love_stdout, love_stderr;
extern word love_inflag;  // fd 0's flags as found (a charm), 0 left alone

// --- allocation and roots ---
#define avail(g) ((uintptr_t)(g->sp-g->hp))
#define avec(g, y, ...) (mm(g,&(y)),(__VA_ARGS__),um(g))
#define mm(g,r) ((core_of(g)->root=&((struct love_r){(word*)(r),core_of(g)->root})))
#define um(g) (core_of(g)->root=core_of(g)->root->n)
struct g
 *please(struct g*, uintptr_t),
 *force(struct g*, bool),
 *love_fd_retry(struct g*, int*, int (*)(struct g*, void*), void*),
 *push(struct g*, uintptr_t, ...),
 *strof(struct g*, const char*),
 *gxl(struct g*),
 *gxr(struct g*),
 *intern(struct g*),
 *str0(struct g*, uintptr_t),
 *grbufg(struct g *g, uintptr_t len);
// an errno's nom, 'eunknown for a blank, 'badarg at -1; interned at boot, so no error allocates
word love_err(struct g*, int);
#define badarg(g) love_err(g, -1)
uintptr_t hash(struct g*, word), love_tray_bytes(struct tray*);
// "this call may collect": under LvGcStress every one does, so a raw local across it goes stale
static love_inline struct g *have(struct g *g, uintptr_t n) {
#ifdef LvGcStress
 return !ok(g) ? g : please(g, n);
#else
 return !ok(g) || avail(g) >= n ? g : please(g, n);
#endif
}
// a walk's worklist, off the heap so no collection moves it: WalkStack words on the C stack,
// then love_realloc's, doubling. a grow refused answers NULL, its ask in g->b, raised as an oom
#define WalkStack 256
struct wbuf { word *lo, *hi, *st; };
static love_inline word *wb_open(struct wbuf *b, word *st, uintptr_t n) { return b->hi = st + n, b->lo = b->st = st; }
static love_inline void wb_close(struct wbuf *b) { if (b->lo != b->st) love_realloc(b->lo, 0); }
word *wb_grow(struct g *g, struct wbuf *b, word *w, uintptr_t k);
#define WalkOom() { core_of(g)->scare = (intptr_t) g->b; Pack(g); love_musttail return Ap(_lvm_raise, encode(g, status_scare)); }
static love_inline void *bump(struct g *g, uintptr_t n) {   // the nursery's; gc.c bumps the major
 if (avail(g) < n) __builtin_trap();
 void *x = g->hp; g->hp += n; return x; }

// the internals: object layouts, predicates, accessors, the seam between translation units
#include <sys/mman.h>
#include <unistd.h>
int memcmp(void const*, void const*, size_t);
void *malloc(size_t), free(void*),
 *memcpy(void*restrict, void const*restrict, size_t),
 *memmove(void*restrict, void const*restrict, size_t),
 *memset(void*, int, size_t),
 *(memchr)(void const*, int, size_t);   // parenthesized: c23 glibc spells memchr as a macro
size_t strlen(char const*);

// --- the machine ---
#if UINTPTR_MAX == UINT64_MAX
#define Bits 64
typedef double flo_t;
#elif UINTPTR_MAX == UINT32_MAX
#define Bits 32
typedef float flo_t;
#endif
// bignum limbs: native width where a double-width product exists, else 32-bit; dlimb doubles
#if UINTPTR_MAX == UINT64_MAX && defined(__SIZEOF_INT128__)
typedef uint64_t love_limb;
typedef unsigned __int128 dlimb;
typedef __int128 sdlimb;
#define limb_bits 64
#else
typedef uint32_t love_limb;
typedef uint64_t dlimb;
typedef int64_t sdlimb;
#define limb_bits 32
#endif
#define wlimbs (Bits / limb_bits)   // limbs to a word
#define Bytes (Bits>>3)
_Static_assert(Bytes == sizeof(uintptr_t), "word size sanity check");

_Static_assert(sizeof(union u) == sizeof(intptr_t), "cell size equals word size");
_Static_assert(-1 >> 1 == -1, "sign extended shift");
#if UINTPTR_MAX > 0xffffffffu
#define mix ((uintptr_t) 0x9e3779b97f4a7c15) // round(2^64 / phi)
#else
#define mix ((uintptr_t) 0x9e3779b9) // round(2^32 / phi)
#endif
#define min(p,q) ((p)<(q)?(p):(q))
#define max(p,q) ((p)>(q)?(p):(q))
static love_inline uintptr_t rot(uintptr_t x) {
  int const s = sizeof(uintptr_t) * 4; // half the word
  return (x << s) | (x >> s); }

// --- kinds ---
// enum q, the dispatch lattice: each dyadic lane one contiguous range, max the promotion join
// (cmp_rank remaps for compare order). enum d: what a heap object's hot says it is, so a switch
// needs no default. both rosters are laid by mx.l: edit that, not kinds.h
// any value -> its enum q, a tray refined by element tier
enum q kind(word);
extern union u const numap_drive[], obin_drive[];          // [ap; swap; ret0], runs (num-ap n x)
lvm_t lvm_ap, lvm_chain, lvm_tray, lvm_sym, lvm_nom, lvm_str, lvm_big, lvm_gembox, lvm_twinbox, lvm_tab; // the data sentinels (+ ap)
// the sentinels tile one section at data_stride in enum d order from lvm_sym: the slot is the kind
#if data_section
#if data_stride == 16
#define data_shift 4
#elif data_stride == 128
#define data_shift 7
#else
#error "data_stride: give data_shift its log2"
#endif
// a slot exactly: the offset rotated by the grain is the kind, any other word lands high
static love_inline bool in_data(void *a) {
 uintptr_t o = (uintptr_t) ((char*) a - (char*) lvm_sym);
 return (o >> data_shift | o << (8 * sizeof o - data_shift)) < data_n; }
static love_inline enum d love_typ(union u *o) {
 return (enum d) ((uintptr_t) ((char*) o->ap - (char*) lvm_sym) / data_stride); }
#else
// no section: ask by name, in measured frequency order, not enum d's
static love_inline bool in_data(void *a) {
 lvm_t *p = (lvm_t*) a;
 return p == lvm_chain || p == lvm_nom || p == lvm_str || p == lvm_sym || p == lvm_big
     || p == lvm_tray || p == lvm_gembox || p == lvm_twinbox || p == lvm_tab; }
static love_inline enum d love_typ(union u *o) {
 lvm_t *p = o->ap;
 return p == lvm_chain  ? DChain
      : p == lvm_nom    ? DNom
      : p == lvm_str    ? DString
      : p == lvm_sym    ? DMint
      : p == lvm_big    ? DBig
      : p == lvm_tray   ? DTray
      : p == lvm_gembox ? DGem
      : p == lvm_tab    ? DTab
      :                   DTwin; }
#endif
#define typ(_) love_typ(cell(_))
#define datp(_) in_data(cell(_)->ap)
// the charm zero, structurally: not nil?
#define zerop(_) (word(_)==zero)
static love_inline bool chainp(word _) { return evenp(_) && cell(_)->ap == lvm_chain; }
static love_inline bool strp(word _) { return evenp(_) && cell(_)->ap == lvm_str; }
// a string the kernel reads whole: no NUL inside
static love_inline bool cstrp(word _) { return strp(_) && strlen(txt(_)) == len(_); }
static love_inline bool mintp(word _) { return evenp(_) && cell(_)->ap == lvm_sym; }
static love_inline bool namep(word _) { return evenp(_) && cell(_)->ap == lvm_nom; }
static love_inline bool packp(word _) { return evenp(_) && cell(_)->ap == lvm_tray; }
static love_inline bool nomp(word x) { return evenp(x) && (cell(x)->ap == lvm_sym || cell(x)->ap == lvm_nom); }
// not a data kind: the GC walks a cask as a length-2 thread, forwarding its str free
static love_inline bool caskp(word _) { return evenp(_) && cell(_)->ap == lvm_cask; }
// ..and a vat likewise, its tray forwarded free; numeric, so a write in place needs no barrier
static love_inline bool vatp(word _) { return evenp(_) && cell(_)->ap == lvm_vat; }

// --- the instruction roster ---
lvm_t lvm_kcall,
 lvm_seal, lvm_heard, lvm_worn, lvm_myself,
 lvm_nilp, lvm_intern,
 lvm_saturate, lvm_ceil, lvm_peep, lvm_cask,
 lvm_coin, lvm_coinmk, lvm_melt, lvm_coinp, lvm_kind, lvm_sub_coin, lvm_quot_coin,
 lvm_charmp, lvm_tabp, lvm_band, lvm_bor, lvm_gem, lvm_gemp,
 lvm_sin, lvm_cos, lvm_tan, lvm_atan, lvm_asin, lvm_acos, lvm_atan2, lvm_exp, lvm_sqrt, lvm_log, lvm_pow,
 lvm_twin, lvm_twinp, lvm_re, lvm_im, lvm_conj, lvm_abs, lvm_norm, lvm_carg,
 lvm_bxor, lvm_bsr, lvm_bsl,
 lvm_string, lvm_lt,     lvm_le,   lvm_eq,     lvm_same, lvm_gt,  lvm_ge, lvm_elem, lvm_eleq,
 lvm_sort,  lvm_sortby, lvm_tally, lvm_longp,
 lvm_pin, lvm_pull, lvm_tablet,   lvm_keys,  lvm_dig,
 lvm_unc, lvm_poke, lvm_peek, lvm_pick, lvm_place, lvm_stem, lvm_span,
 lvm_seek,  lvm_trim,   lvm_spin,   lvm_thrun, lvm_add,
 lvm_mul,    lvm_quot,   lvm_fquot, lvm_rem,  lvm_arg,
 lvm_bmul_start,             // the resumable bignum multiply (big.c)
 lvm_quote, lvm_index,  lvm_eval,   lvm_cond, lvm_jump,   lvm_defglob,
 lvm_ap,    lvm_tap,    lvm_apn,    lvm_tapn, lvm_ret,
 lvm_apo,   lvm_tapo,   lvm_uncn, lvm_part, lvm_tpart, lvm_apo_miss,
 lvm_argap, lvm_quoteap, lvm_argtap,
 lvm_arg0, lvm_arg1, lvm_arg2, lvm_arg3,
 lvm_quo0, lvm_quo1, lvm_quo2, lvm_quo3, lvm_quom1, lvm_quom2,
 // a run of loads in one op, named for its shape
 lvm_aa, lvm_aq, lvm_qa, lvm_qq,
 lvm_aap, lvm_aqp, lvm_qap, lvm_qqp,
 // arg fused with the op that eats it
 lvm_argcap, lvm_argcup, lvm_argtwo, lvm_argcond,
 lvm_argtwocond,                                  // load + predicate + cond
 lvm_callk, lvm_scare, lvm_yield_sw, lvm_yield_nif, lvm_task_exit, lvm_twirl, lvm_wait,
 lvm_sleep, lvm_donep, lvm_scoop, lvm_hush, lvm_deadlock,
 lvm_await, lvm_heed,
 lvm_fgetc, lvm_fungetc, lvm_chug, lvm_unchug, lvm_inhand, lvm_fputc, lvm_fputs, lvm_fflush,
 lvm_fputbn, lvm_sound, lvm_sounds,
 lvm_trayctor, lvm_iota, lvm_rank, lvm_alen, lvm_shape, lvm_atype,
 lvm_bitlen,
 lvm_asum, lvm_aprod, lvm_max, lvm_min, lvm_aall, lvm_aany, lvm_max2, lvm_min2, lvm_floor, lvm_inner, lvm_outer,
 lvm_litp, lvm_hotp, lvm_vatnew,
 lvm_nif,         // emitted bytes -> a native
 lvm_nifx,        // ..with an extras word at Ip+32, GC-walked, so value[1] stays the plain twin
 lvm_calloutdrive, lvm_calloutresume,   // the drive addresses as fixnums (probes)
 lvm_reach_offset,       // g->reach's byte offset, what the emitter loads from
 lvm_end_offset,         // g->end's byte offset: the nursery's floor
 lvm_natp,        // (nat? f): code in the arena
 lvm_arena,       // (arena 0): the code arena's [mapped bumped free spans]
 lvm_lazy,        // a woken native's entry, until its chunk of the image's code is seated
 lvm_deferfwd,    // a deferred native's code slot until its compile patches it (tablet.c)
 lvm_firstcall,   // ..and a first-call one's, until that call (LOVE_LAZY_GLAZE)
 lvm_countfwd;    // ..and a profiling bake's counting one (tablet.c)
// these carry lvm()'s attributes, so they cannot join the plain list above
love_noinline noicf lvm_t
 lvm_0, lvm_add_seq, lvm_add_string, lvm_addh, lvm_arg0,
 lvm_atype, lvm_bin_a, lvm_bin_b, lvm_bin_unit, lvm_coinp,
 lvm_dig, lvm_gemp, lvm_heard, lvm_hotp,
 lvm_mulh, lvm_myself, lvm_nilp, lvm_quo0, lvm_quom1,
 lvm_quotn, lvm_rank, lvm_tabp, lvm_twinp, lvm_worn,
 lvm_vbin, lvm_bdiv_start, lvm_vmap1, lvm_vmap1z, lvm_vmap2, lvm_twin_bin, lvm_cbin, lvm_obin,
 // the data sentinels: byte-identical bodies kept apart by address (noicf)
 data_num_apply, data_sym_apply, data_string_apply, data_pair_apply, data_tray_apply, data_tab_apply,
 lvm_sym, lvm_nom, lvm_gembox, lvm_twinbox,
 lvm_big, lvm_tray, lvm_str, lvm_chain,
 lvm_addn, lvm_fquotn, lvm_muln,
 lvm_remn, _lvm_yieldk;
lvm_t lvm_wheel, lvm_turn, lvm_turnf;

// --- strings, noms and mints ---
#define str_type_width (Width(struct str))
// header, bytes, and the NUL
#define str_width(n) (str_type_width + b2w((n) + 1))
static love_inline struct mint *ini_missing(struct mint *y, uint64_t serial) {
 y->ap = lvm_sym, serial_set(y->serial, serial);
 return y; }
static love_inline struct nom *ini_nom(struct nom *y, uintptr_t name, uintptr_t dig) {
 return y->ap = lvm_nom, y->name = name, y->dig = dig, y; }
static love_inline struct str *ini_str(struct str *s, uintptr_t len) {
 s->ap = lvm_str, s->len = len;
 ((word*) s->bytes)[b2w(len + 1) - 1] = 0;   // tail word first: pad and NUL stay zero under the fill
 return s; }
static love_inline struct chain *ini_chain(struct chain *w, intptr_t a, intptr_t b) {
 return w->ap = lvm_chain, w->a = a, w->b = b, w; }
word intern_checked(struct g*, struct str*);
uintptr_t intern_reserve(struct g*);
struct str *nom_str(struct g *g, word x);   // a nom's name, else 0
static love_inline struct str *bytes_of(word x) { return caskp(x) ? cask(x)->str : str(x); }
// a cask's str, or NULL for anything else
static love_inline struct str *cask_str(word x) { return caskp(x) ? cask(x)->str : NULL; }
// a cask's bytes, word-aligned as every str's are, and their count; NULL for anything else. a C
// state in them keeps a 64-bit integer as words and a double as a wdouble: on 32-bit the bytes may
// lie at 4 mod 8, and a collection may move them there
uint8_t *cask_bytes(word x, uintptr_t *n);
// a state: a port with no door, holding a nif's bytes. only the nifs that made it read or write them
struct state { struct io io; struct str *str; };
static love_inline struct str *state_str(word x) {
 return evenp(x) && cell(x)->ap == lvm_port_io && ((struct io*) x)->vt == &state_vt ? ((struct state*) x)->str : NULL; }
static love_inline uint8_t *state_bytes(word x, uintptr_t *n) {
 struct str *s = state_str(x);
 return s ? (*n = s->len, (uint8_t*) s->bytes) : NULL; }
// a double a word's alignment holds, where a state's bytes are read as doubles
typedef double wdouble __attribute__((aligned(sizeof(uintptr_t))));

// --- numbers ---
#define isnum(x) (charmp(x) || gemp(x) || bigp(x))
#define intp(x) (charmp(x) || bigp(x))
// no floats; a magnitude past the word truncates to its low word, as a tray cell takes
#define toint(x) (charmp(x) ? (intptr_t) getcharm(x) : wbig_get(x))
#define toflo(x) (charmp(x) ? (flo_t) getcharm(x) : gemp(x) ? gem_get(x) : big_to_flo(x))
#define twin_req Width(struct twin)
#define mincharm (INTPTR_MIN >> 1)
#define maxcharm (INTPTR_MAX >> 1)
// a result into r, a fixnum when it fits; under Have(box_req), no &local, so the tail call stays
#define emit_int(r, R) do { intptr_t _r = (R); \
 if (_r >= mincharm && _r <= maxcharm) r = putcharm(_r); \
 else r = mk_wbig(&Hp, _r); } while (0)
#define emit_gem(r, R) do { r = mk_gem(&Hp, (R)); } while (0)
// love's `sun`: raw limbs, moved by memcpy as a thread walk would misread them. slen the
// signed limb count, little-endian, top limb nonzero; never 0, as zero demotes
struct big { lvm_t *ap; intptr_t slen; love_limb limb[]; };
static love_inline bool bigp(word _) { return evenp(_) && cell(_)->ap == lvm_big; }
static love_inline struct big *ini_big(struct big *b, intptr_t slen) {
 return b->ap = lvm_big, b->slen = slen, b; }
uintptr_t big_bytes(struct big*);
static love_inline int big_nlimbs(word x) { intptr_t s = big(x)->slen; return (int) (s < 0 ? -s : s); }
// a magnitude into the smaller tier, bumping *hp when it boxes
word big_canon(word **hp, love_limb const *limb, int n, bool neg);
flo_t big_to_flo(word);
int big_cmp(word, word);
intptr_t love_mint_cmp(struct g*, word, word); // () < bare mints < names
bool numband(struct g*, word);            // orders as a number (cmp_rank 2)
intptr_t love_cmp3(struct g*, word, word);     // the order sort and < share
int eq_value(struct g*, word, word);           // the whole of `=`: 1, 0, or -1 a grow refused
void love_fault_note(int, void*);              // a fault no handler owns (main.c)
struct g
 *big_binop(struct g*, int vop),  // vop_add..vop_rem; each pops one operand
 *big_bitop(struct g*, int vop),  // two's complement
 *big_shift(struct g*, int vop),  // promoting and flooring
 *big_quot_true(struct g*),       // `/`: exact when b | a, else a float
 *big_read_dec(struct g*),        // sp[0] token -> canonical value
 *big_read_hex(struct g*),
 *big_read_oct(struct g*);
static love_inline bool gemp(word _) { return evenp(_) && cell(_)->ap == lvm_gembox; }
static love_inline bool twinp(word _) { return evenp(_) && cell(_)->ap == lvm_twinbox; }
// the lean scalar boxes, GC leaves copied like bignums
struct gem { lvm_t *ap; union { word w; flo_t d; }; };
#define gem_req Width(struct gem)
#define gem(_) ((struct gem*)(_))
#define wbig_req b2w(sizeof(struct big) + wlimbs * sizeof(love_limb))   // a word-sized magnitude
#define box_req (gem_req > wbig_req ? gem_req : wbig_req)
struct twin { lvm_t *ap; union { word re; flo_t dre; }; union { word im; flo_t dim; }; };
#define twin(_) ((struct twin*)(_))
// payloads through the union, never a stack temporary, whose address costs a caller its sibcalls
_Static_assert(sizeof(flo_t) == sizeof(uintptr_t), "float box assumes flo_t is pointer-width");
static love_inline flo_t gem_get(word x) { return ((struct gem*) x)->d; }
int int_flo_cmp(word, flo_t);
// the same for a machine int, as a typed tray holds one: past the word a float settles by sign
static love_inline int zf_cmp(intptr_t i, flo_t f) {
 if (f != f) return 2;
 flo_t const lim = (flo_t) (1ull << (Bits == 64 ? 53 : 24)), top = (flo_t) ((uintptr_t) 1 << (Bits - 1));
 if (f > -lim && f < lim) { flo_t const x = (flo_t) i; return x < f ? -1 : x > f; }
 if (f >= top) return -1;
 if (f < -top) return 1;
 intptr_t const k = (intptr_t) f;                         // whole, and in the word
 return i < k ? -1 : i > k; }
// two numbers, a float among them, exactly: -1 0 1, 2 unordered
static love_inline int numf_cmp(word a, word b) {
 if (gemp(a) && gemp(b)) { flo_t x = gem_get(a), y = gem_get(b); return x < y ? -1 : x > y ? 1 : x == y ? 0 : 2; }
 int const c = gemp(a) ? int_flo_cmp(b, gem_get(a)) : int_flo_cmp(a, gem_get(b));
 return c == 2 || !gemp(a) ? c : -c; }
// the one float box-write, under Have(gem_req): NaN collapses to () so the order stays total;
// glaze's lanes emit the same collapse
bool own_fresh(struct g*, word, union u*);
// an operand of kind p the lane at Ip may write its answer over, else 0
#define own_of(p, a, b) (g->fresh && (a) == g->fresh && Sp == g->fresh_sp && p(a) && own_fresh(g, a, Ip) ? (a) \
                        : g->fresh && (b) == g->fresh && Sp + 1 == g->fresh_sp && p(b) && own_fresh(g, b, Ip) ? (b) : 0)
// the lane's answer r, where Push will put it
#define fresh_set(r) (g->fresh = (r), g->fresh_at = Ip, g->fresh_sp = Sp + 1)
static love_inline word mk_gem(word **hpp, flo_t v) {
 if (v != v) return ZeroPoint;
 struct gem *f = (struct gem*) *hpp;
 *hpp += gem_req;
 f->ap = lvm_gembox;
 f->d = v;
 return word(f); }
static love_inline flo_t twin_re(word x) { return ((struct twin*) x)->dre; }
static love_inline flo_t twin_im(word x) { return ((struct twin*) x)->dim; }
static love_inline void twin_set(struct twin *v, flo_t re, flo_t im) {
 v->dre = re, v->dim = im; }
static love_inline word mk_twin(word **hpp, flo_t re, flo_t im) {
 if (re != re || im != im) return ZeroPoint;   // a NaN part collapses, as mk_gem's
 struct twin *v = (struct twin*) *hpp;
 *hpp += twin_req;
 v->ap = lvm_twinbox;
 twin_set(v, re, im);
 return word(v); }
// the low word of a boxed integer, two's complement: mod 2^w past a word, as a tray cell takes
static love_inline intptr_t wbig_get(word x) {
 struct big *b = (struct big*) x;
 intptr_t sl = b->slen;
 int n = (int) (sl < 0 ? -sl : sl);
 uintptr_t u = 0;
 for (int i = 0; i < n && i < wlimbs; i++) u |= (uintptr_t) b->limb[i] << (limb_bits * i);
 return (intptr_t) (sl < 0 ? (uintptr_t) 0 - u : u); }
// a word's magnitude m as a bignum, under Have(wbig_req); never 0, as callers demote
static love_inline word mk_mbig(word **hpp, uintptr_t m, bool neg) {
 struct big *b = (struct big*) *hpp;
 int n = wlimbs;
 for (int i = 0; i < wlimbs; i++) b->limb[i] = (love_limb) (m >> (limb_bits * i));
 while (n > 1 && b->limb[n-1] == 0) n--;
 ini_big(b, neg ? -n : n);
 *hpp += b2w(sizeof(struct big) + (size_t) n * sizeof(love_limb));
 return word(b); }
// a word past the charm range as a bignum, under Have(wbig_req)
static love_inline word mk_wbig(word **hpp, intptr_t v) {
 return mk_mbig(hpp, v < 0 ? (uintptr_t) 0 - (uintptr_t) v : (uintptr_t) v, v < 0); }   // |INTPTR_MIN| survives unsigned
// an unsigned word as a number: a fixnum when it fits, else a bignum under Have(wbig_req)
static love_inline word mk_uword(word **hpp, uintptr_t m) {
 return m <= (uintptr_t) maxcharm ? putcharm((intptr_t) m) : mk_mbig(hpp, m, false); }
// a 64-bit integer as a number, a fixnum when it fits, under Have(i64_req); toi64 the way back,
// a bignum's low 64 bits
#define i64_req b2w(sizeof(struct big) + 8)
static love_inline word mk_i64(word **hpp, int64_t v) {
 uint64_t m = v < 0 ? (uint64_t) 0 - (uint64_t) v : (uint64_t) v;
 love_limb l[64 / limb_bits];
 for (int i = 0; i < 64 / limb_bits; i++) l[i] = (love_limb) (m >> (limb_bits * i));
 return big_canon(hpp, l, 64 / limb_bits, v < 0); }
static love_inline int64_t toi64(word x) {
 if (charmp(x)) return getcharm(x);
 struct big *b = (struct big*) x;
 intptr_t sl = b->slen;
 int n = (int) (sl < 0 ? -sl : sl);
 uint64_t u = 0;
 for (int i = 0; i < n && i < 64 / limb_bits; i++) u |= (uint64_t) b->limb[i] << (limb_bits * i);
 return (int64_t) (sl < 0 ? (uint64_t) 0 - u : u); }
// the scheduler's clock: love_clock modulo tick_span, so a deadline is a nonnegative charm and a
// held task's negation stays apart. deadlines order by signed difference, sound within half the
// span: beyond reach on a 64-bit word, about 6 days on a 32-bit one, the longest single wait
#define tick_span ((uintptr_t) 1 << (Bits - 2))
#define tick_max (tick_span / 2 - 1)
static love_inline uintptr_t tick_of(uint64_t ms) { uintptr_t t = (uintptr_t) (ms & (tick_span - 1)); return t ? t : 1; }   // 0 is none
static love_inline uintptr_t love_tick(void) { return tick_of(love_clock()); }
static love_inline uintptr_t tick_add(uintptr_t t, uintptr_t ms) { return tick_of((uint64_t) t + (ms < tick_max ? ms : tick_max)); }
static love_inline intptr_t tick_cmp(uintptr_t a, uintptr_t b) {   // a - b
 uintptr_t d = (a - b) & (tick_span - 1);
 return d > tick_max ? (intptr_t) d - (intptr_t) tick_span : (intptr_t) d; }
// love admits no irreflexive value: = reads two NaNs as one
static love_inline bool same_flo(flo_t a, flo_t b) { return a == b || (a != a && b != b); }
// truncation toward zero and float remainder, no libm
static love_inline flo_t love_trunc(flo_t x) {
 if (x != x) return x;
 flo_t m = x < 0 ? -x : x;
#if Bits == 32
 return m < (flo_t) 8388608.0 ? (flo_t) (int32_t) x : x;     // from 2^23 a float is whole
#else
 if (m > (flo_t) 9.22e18) return x;
 return (flo_t) (int64_t) x;
#endif
}
static love_inline flo_t love_floor(flo_t x) { flo_t t = love_trunc(x); return t > x ? t - 1 : t; }
// the math floor is ours on every frontend (moonlibc's math/lm.c); love_* is the word's width
double lm_sin(double), lm_cos(double), lm_atan2(double, double), lm_asin(double), lm_acos(double),
       lm_sqrt(double), lm_exp(double), lm_log(double), lm_pow(double, double);
float lm_sinf(float), lm_cosf(float), lm_atan2f(float, float), lm_asinf(float), lm_acosf(float),
      lm_sqrtf(float), lm_expf(float), lm_logf(float), lm_powf(float, float);
#if Bits == 64
#define love_sin   lm_sin
#define love_cos   lm_cos
#define love_atan2 lm_atan2
#define love_asin  lm_asin
#define love_acos  lm_acos
#define love_sqrt  lm_sqrt
#define love_exp   lm_exp
#define love_log   lm_log
#define love_pow   lm_pow
#else
#define love_sin   lm_sinf
#define love_cos   lm_cosf
#define love_atan2 lm_atan2f
#define love_asin  lm_asinf
#define love_acos  lm_acosf
#define love_sqrt  lm_sqrtf
#define love_exp   lm_expf
#define love_log   lm_logf
#define love_pow   lm_powf
#endif
// a float to int64: on a 32-bit word that goes through double, so a word's take the short way
static love_noinline __attribute__((unused)) int64_t flo_i64(flo_t x) {
#if Bits == 32
 if (x >= -(flo_t) 2147483648.0 && x < (flo_t) 2147483648.0) return (int32_t) x;
#endif
 return (int64_t) x; }
flo_t love_fmod(flo_t a, flo_t b);
// the math lvms' function argument, in g->b
typedef flo_t (*flo1)(flo_t);
typedef flo_t (*flo2)(flo_t, flo_t);

// --- trays ---
// a word per element. C is the rank-0 complex pair; Z < R < C, so >= love_R is the float test.
// O slots hold live words, traced per element, dispatched through lvm_obin
enum tray_type { love_Z, love_R, love_C, love_O, };
// lvm_vbin's ops: >= vop_lt make a 0/1 mask (vop_eq table-shared only: tray_eq answers =)
enum vop { vop_add, vop_sub, vop_mul, vop_quot, vop_rem, vop_fquot,
           vop_band, vop_bor, vop_bxor, vop_bsl, vop_bsr, vop_max, vop_min,
           vop_lt, vop_le, vop_gt, vop_ge, vop_eq, };
static love_inline bool trayp(word _) { return packp(_) && tray(_)->rank >= 1; }
// a tray, or a vat's: what a reader that takes either reads; NULL for anything else
static love_inline struct tray *tray_of(word x) { return vatp(x) ? vat(x)->tray : trayp(x) ? tray(x) : NULL; }
static love_inline bool galaxyp(word _) { return trayp(_) && tray(_)->type != love_O; }
static love_inline bool objtrayp(word _) { return trayp(_) && tray(_)->type == love_O; }
// FIXME a max rank is not on purpose
#define maxrank 8   // bounds the broadcast loop's stack arrays
extern size_t const
 vt_[],                 // element bytes by tray_type
 love_T[];                   // the same, for lvm_gauge before its definition
// the row-major payload, past the shape words
static love_inline void *tray_data(struct tray *v) { return (void*) (v->shape + v->rank); }
static love_inline uintptr_t tray_nelem(struct tray *v) {
 uintptr_t n = 1;
 for (uintptr_t i = 0; i < v->rank; i++) n = mulsat(n, v->shape[i]);
 return n; }
static love_inline struct tray *ini_tray(struct tray *v, enum tray_type t, uintptr_t rank) {
 return v->ap = lvm_tray, v->type = t, v->rank = rank, v; }
// a count no heap holds answers past words_max, which the allocator refuses
static love_inline uintptr_t tray_bytes(enum tray_type t, uintptr_t R, uintptr_t n) {
 if (n >= words_max) return (words_max + 1) * sizeof(word);
 return sizeof(struct tray) + R * sizeof(word) + n * love_T[t]; }
// a float into an int tray's word, saturating, a NaN to 0, as floor and int's scalars leave the float kind
static love_inline intptr_t flo_word(flo_t v) {
 return v >= (flo_t) INTPTR_MAX ? INTPTR_MAX : v <= (flo_t) INTPTR_MIN ? INTPTR_MIN
      : v != v ? 0 : (intptr_t) v; }
static love_inline flo_t tray_get_flo(struct tray *v, uintptr_t i) {
 void *p = tray_data(v);
 return v->type == love_R ? ((flo_t*) p)[i] : (flo_t) ((intptr_t*) p)[i]; }
static love_inline intptr_t tray_get_int(struct tray *v, uintptr_t i) {
 void *p = tray_data(v);
 return v->type == love_R ? flo_word(((flo_t*) p)[i]) : ((intptr_t*) p)[i]; }
static love_inline void tray_put_int(struct tray *v, uintptr_t i, intptr_t x) {
 void *p = tray_data(v);
 if (v->type == love_R) ((flo_t*) p)[i] = (flo_t) x; else ((intptr_t*) p)[i] = x; }
static love_inline void tray_put_flo(struct tray *v, uintptr_t i, flo_t x) {
 void *p = tray_data(v);
 if (v->type == love_R) ((flo_t*) p)[i] = x; else ((intptr_t*) p)[i] = flo_word(x); }
static love_inline word tray_get_obj(struct tray *v, uintptr_t i) {
 return ((word*) tray_data(v))[i]; }
static love_inline void tray_put_obj(struct tray *v, uintptr_t i, word x) {
 ((word*) tray_data(v))[i] = x; }
// x at element i in v's tier; false for a non-number into a numeric tray. v is fresh: no barrier
static love_inline bool tray_put(struct tray *v, uintptr_t i, word x) {
 if (v->type == love_O) return tray_put_obj(v, i, x), true;
 if (v->type == love_C) {
  flo_t *fp = tray_data(v);
  if (twinp(x)) fp[2*i] = twin_re(x), fp[2*i+1] = twin_im(x);
  else if (isnum(x)) fp[2*i] = toflo(x), fp[2*i+1] = 0;
  else return false;
  return true; }
 if (!isnum(x)) return false;
 if (v->type >= love_R) tray_put_flo(v, i, toflo(x));
 else tray_put_int(v, i, gemp(x) ? flo_word(gem_get(x)) : toint(x));
 return true; }
uintptr_t bshape(word a, word b, uintptr_t *R);
void bshape_put(uintptr_t *shape, uintptr_t R, word a, word b),
     bstride(struct tray *v, uintptr_t R, intptr_t *c);
flo_t vop_flo(int op, flo_t a, flo_t b);
// the broadcast odometer, rightmost axis fastest, carrying each operand's offset by its stride
// (0 on a size-1 axis); in the fill's frame, so an lvm wrapper stays a leaf
struct bcast { uintptr_t R; uintptr_t const *shape; intptr_t oa, ob, ca[maxrank], cb[maxrank], idx[maxrank]; };
void bc_open(struct bcast *w, struct tray *va, struct tray *vb,
                              uintptr_t R, uintptr_t const *shape);
void bc_step(struct bcast *w);

// --- maps ---
// a map: a data object [lvm_tab, backing, serial, len, cap], its serial, len and cap raw, over an
// open-addressed backing [k,v.., tag] that growth swaps, so aliases see later inserts. the
// backing is a plain thread only its tablet names, its word 0 any key; empty slots map_gap.
// mutable, so the serial is its order, never its contents
static love_inline bool tabp(word _) { return evenp(_) && cell(_)->ap == lvm_tab; }
extern const word map_gap_cell;
#define map_gap ((word) &map_gap_cell)
#define map_min_cap 4
struct tablet { lvm_t *ap; word back; uintptr_t serial[8 / sizeof(uintptr_t)], len, cap; };
#define tablet(_) ((struct tablet*)(_))
#define tab_req Width(struct tablet)
static love_inline uintptr_t map_back_words(uintptr_t cap) { return 2 * cap + 1; }   // tag included
static love_inline word map_back(word m) { return tablet(m)->back; }
static love_inline uint64_t map_serial(word m) { return serial_get(tablet(m)->serial); }
static love_inline word *map_slots(word m) { return ptr(map_back(m)); }
static love_inline uintptr_t map_len(word m) { return tablet(m)->len; }
static love_inline uintptr_t map_cap(word m) { return tablet(m)->cap; }
static love_inline void map_len_set(word m, uintptr_t n) { tablet(m)->len = n; }
word
 mapget(struct g*, word, word, word),
 stacklook(struct g*, word, word),
 stacklook_macro(struct g*, word);
struct g *mapput(struct g*), *map_new(struct g*);
union u *map_fill_back(union u*, uintptr_t);

// --- coins ---
// a typed hot [lvm_coin, kind, payload], a plain thread on the KHot row (lvm_addh/mulh). the
// kind a tablet keyed by g->nom, a named one in g->kreg
struct coin { lvm_t *ap; word kind; word payload; };
static love_inline bool coinp(word _) { return evenp(_) && cell(_)->ap == lvm_coin; }
static love_inline word coin_kind(word x) { return ((struct coin*) x)->kind; }
static love_inline word coin_melt(word x) { return ((struct coin*) x)->payload; }
// the kind table's keys: closures run in the VM. absent, net is the payload's, < and = the
// coin band then the payload (a map key or sort reads the payload regardless), int and ceil
// the measure's. star truthy: a numeral powers through its *. KnLambda on: `kind`'s answers
// a kind table's slot, () if absent or not a tablet
word kind_get(struct g *g, word kind, intptr_t i);

// --- truth and equality ---
// x is false iff its net's real part is not positive. the net is complex and additive, so a
// sum cannot short-circuit: a later negative cancels
flo_t net_re(word), net_im(word);             // x must be leafp
intptr_t love_count(struct g *, word);           // tally's C body
_lvm(lvm_measure);                              // Sp[0] measured by love, the op re-run
_lvm(lvm_coin_rung);                            // the coin through its kind's slot g->b, the op re-run
word nif_word(char const *);                 // by roster name, 0 for none
// a leaf C nets itself; a chain, an object tray or a coin love nets
static love_inline bool leafp(word x) {
  if (charmp(x)) return true;
  if (coinp(x)) return false;
  if (!datp(x)) return true;
  return typ(x) != DChain && (typ(x) != DTray || tray(x)->type != love_O); }
// a compound goes through lvm_measure first
static love_inline bool leaf_nilp(word x) {
  if (charmp(x)) return getcharm(x) <= 0;
  if (mintp(x)) return true;
  return net_re(x) <= 0; }
love_noinline bool eqv(struct g*, word, word); // non-identical values
// identity is the whole equality of charms and noms, so eql settles them inline
static love_inline bool eql(struct g *g, word a, word b) {
 return a == b ? true : (a & b & 1) || (nomp(a) && nomp(b)) ? false : eqv(g, a, b); }

// --- the collector ---
// the rem set's capacity in words, and its index: a uint16 slot per hash after the words
#define LvRemCap (1u << 14)
#define LvRemIxBits 16
#define LvRemIx (1u << LvRemIxBits)
// a thread ends with a tag word, its head pointer | 2; an external pointer may carry the bits,
// never into the pool
#define thread_tag 2
static love_inline bool tagp(word x, word const *lo, word const *hi) {
 word const *p = (word const*) (x & ~(word) 3);
 return (x & 3) == thread_tag && p >= lo && p < hi; }
// the pools a heap pointer may live in between collections
static love_inline bool in_live_pool(struct g *g, word const *p) {
 if (p >= ptr(g) && p < ptr(g) + g->len) return true;
 if (p >= g->sv_base && p < g->sv_base + g->sv_len) return true;
 return p >= g->major_base && p < g->major_base + g->major_len; }
static love_inline union u *tagthread(union u *h, uintptr_t len) {
  return h[len].x = word(h) | thread_tag, h; }
// a tablet's header at h over backing b of cap slots, len of them full
static love_inline word ini_tablet(union u *h, word b, uint64_t serial, uintptr_t len, uintptr_t cap) {
 struct tablet *t = tablet(h);
 t->ap = lvm_tab, t->back = b, serial_set(t->serial, serial), t->len = len, t->cap = cap;
 return word(h); }
#define topof(g) ((word*)g+g->len)
struct tag { union u *head; union u end[]; };
struct tag *ttag(struct g*, union u*);
// the sampler (prof.c, make prof=1 into out/profile): a tco=0 love, whose ops keep g->ip live, on
// hosted x64 or a64, whose thread pointer moonlibc lays. its ev lays each thread [name | entry ..]
#ifndef LvProf
#define LvProf 0
#endif
#if LvProf
#if tco || !(defined(__x86_64__) || defined(__aarch64__)) || defined(__wasm__) || defined(Love0) || defined(__APPLE__)
#error "LvProf: a tco=0 love on hosted x64 or a64"
#endif
extern int prof_on;
extern _Thread_local struct g *prof_g;
#define prof_seat(g) (prof_on ? (void) (prof_g = (g)) : (void) 0)
void prof_wake(void), prof_start(struct g*), prof_report(struct g*);
struct tag *ttag_lim(struct g*, union u*, uintptr_t*);
#else
#define prof_seat(g) ((void) 0)
#define prof_wake() ((void) 0)
#define prof_start(g) ((void) 0)
#define prof_report(g) ((void) 0)
#endif
static love_inline union u *tag_head(struct tag *t) {
 return cell(word(t->head) & ~(word) 3); }
// the terminator pointed back at k: the thread heads there, the cells before it dropped
static love_inline union u *clip(struct g *g, union u *k) {
 return tagthread(k, cell(ttag(g, k)) - k); }
// a state over a fresh n-byte string, its first `clear` bytes zeroed, for a host lane to lay a C
// state into; NULL when the room was refused (*gp is then not ok)
union u *new_state(struct g **gp, uintptr_t n, uintptr_t clear);

// --- stack and op helpers ---
static love_inline struct g *pushq(struct g*g) { return push(g, 1, core_of(g)->nom[RnQuote]); }
static love_inline struct g *push0(struct g*g) { return push(g, 1, zero); }
static love_inline size_t llen(word l) {
 size_t n = 0;
 while (chainp(l)) n++, l = B(l);
 return n; }
// a failed g keeps its stack: a scare's words are what the exit face reads
static love_inline struct g*pop(struct g*g, uintptr_t n) {
 if (ok(g)) g->sp += n;
 return g; }
#define avm_unit(a, b) \
 if (mintp(a) || mintp(b)) love_musttail return Push(ZeroPoint)
#define cmp_lt(nom, vop) lvm(nom) { \
 word a = Sp[0], b = Sp[1]; \
 if (__builtin_expect(charmp(a) && charmp(b), 1)) { \
  intptr_t r = vcmp_int(vop, a, b); \
  if (Ip[1].ap == lvm_cond) { Sp += 2; Ip = r ? Ip + 3 : Ip[2].m; love_musttail return Continue(); } \
  love_musttail return Push(r ? putcharm(1) : zero); } \
 g->b = (word) (vop); love_musttail return Ap(lvm_cmp_ord, g); }

// --- tasks ---
// the running task heads the run ring, a node [next, ip, pid, wake at, wait fd, events, help,
// stdio, stack..]; help and stdio are hooks 5 and 6
static love_inline word *task_help(struct g *g) { return &g->tasks[6].x; }
static love_inline word *task_io(struct g *g) { return &g->tasks[7].x; }
#define yield_interval 64
// a fairness switch copies the stack out and in, so a task waits a sixteenth of its stack's words,
// in work, between them: the copy stays a constant per step however deep the task
#define yield_stack 16
// fairness yields between parked sweeps: a sweep is a syscall, a yield is not
#define sweep_interval 16
// clears a stale park intention first, as lvm_fgetc leaves the fd on a read; g->parked too,
// as a server with every client blocked leaves a self-ring
// g->flags, a bit a mask. a safepoint's preemption ask is to be one more here
enum { GfPeer = 1 << 0,       // another task on the run ring, or one parked
       GfUnpacked = 1 << 1 }; // LvGcCheck: the registers ahead of hp and sp (Pack, Unpack)
#define peers(g) ((g)->tasks->m != (g)->tasks || (g)->parked)
// after any change of the run ring or the parked
static love_inline void peer_set(struct g *g) {
 g->flags = peers(g) ? g->flags | GfPeer : g->flags & ~(uint64_t) GfPeer; }
#ifdef LvGcCheck
#define GfPeerCheck(g) (!(g->flags & GfPeer) != !peers(g) ? __builtin_trap() : (void) 0)
#else
#define GfPeerCheck(g) ((void) 0)
#endif
#define YieldCheck() \
  if (__builtin_expect((GfPeerCheck(g), g->flags & GfPeer) && ++g->yield_ctr >= yield_interval, 0)) \
    { g->next_wait_fd = -1; g->next_wake_at = 0; love_musttail return Ap(lvm_yield_sw, g); }

// the seam between translation units: anything not named here is static to its file
// def1 for the image codec; a count, as an extern array has no complete type
extern struct def const *const love_def1;
extern uintptr_t const def1_n;
extern union u const callout_drive[], callout_resume[], callout_fair[], callout_setcup[];
extern union u const yield_c[];
struct bio *bio_of(struct g *g, struct io *i);
char *code_install(struct g *g, char const *src, size_t n), *code_adopt(struct g *g, char const *src, size_t n),
     *code_lazy(struct g *g, size_t n, unsigned char const *z, size_t nz, unsigned char const *tab, uintptr_t nch,
                unsigned char const *dz, size_t ndz, size_t nd, int kept);
int code_seat(struct g *g, char const *a);
uint64_t image_sum(void const *p, uintptr_t n, uint64_t h);
char *code_window(char *p);
void code_free(struct g *g, char *code), code_fin(struct g *g);
uintptr_t code_stat(struct g *g, int i);
int code_in(struct g *g, uintptr_t v);
// the instruction table (image.c): word <-> index, negative not one, address 0 no such index
intptr_t op_index(intptr_t ap), op_resolve(intptr_t i), def_index(intptr_t x), fn_nif(intptr_t f);
intptr_t image_seat(word v);   // an out-of-pool word's image index, -1 none

// a cell as a value, or () for the machine's own words: a terminator, an instruction, a glazed
// body. a pool pointer is asked first, keeping the table scan off the common peek
static love_inline word cellval(struct g *g, word w) {
 if ((w & 3) == thread_tag) return ZeroPoint;
 if (evenp(w) && in_live_pool(g, ptr(w))) return w;
 return op_index((intptr_t) w) >= 0 || w == (word) lvm_lazy || (evenp(w) && code_in(g, (uintptr_t) w))
  ? ZeroPoint : w; }
int nif_cell(union u const *k);
// love_once lays the tables before the first g, 0 when it could not
int love_once(void), ops_fill(void);
size_t code_len(char *code);
// g->reach's slots: the emitter's `reach` law names them the same
enum { ReachChain, ReachStr, ReachMap, ReachNom, ReachMint, ReachGem, ReachCask, ReachDrive, ReachResume, ReachCur, ReachUnc, ReachGap, ReachFair, ReachSetcup, ReachPark, ReachTally };
union u *fn_base(union u *k, int *nargs);
struct g
 *eval(struct g *g),
 *ioputc(struct g*g, int c),
 *ioputs(struct g*g, char const *s),
 *gen_grow(struct g *g, uintptr_t len1),
 *gen_major(struct g *g, uintptr_t req0, bool *tight),
 *ored(struct g *g, int kind), *zflush(struct g*g);
uintptr_t
 hash_at(struct g *g, intptr_t x),
 map_probe(struct g *g, word m, word k, bool *found);
struct str *seq_cat(struct g *g, void *w, word a, word b);
intptr_t
 fn_arg(union u *k, int i, int nargs),
 fn_meaning(struct g *c, word x),
 vcmp_flo(int op, flo_t a, flo_t b),
 vcmp_int(int op, intptr_t a, intptr_t b),
 io_route(struct g *g, word x),
 hot_hook(word h);
// a three-way compare's answer (2 unordered) under a comparison op, and with its sides swapped
static love_inline intptr_t vcmp_c(int op, int c) { return c != 2 && vcmp_int(op, c, 0); }
static love_inline int cmp_flip(int c) { return c == 2 ? 2 : -c; }
void
 gen_wb(struct g *g, word src, word p),
 gen_wb_cell(struct g *g, void *cl, word v);
int hash_leaf(struct g *g, word x, uintptr_t *out, word *src);
bool
 bio_rpending(struct bio *b),
 wait_buffered(struct g *g, lvm_t *ap, word x, int fd),
 fn_partialp(union u *k),
 fn_carrier(union u *k),
 in_heap(struct g *c, word x),
 iop(word x);

// words off unaligned byte runs, either order, and the msb-first crc-32 step. the caller owns
// the bound: each reads its full width
static love_inline uint32_t ld16be(uint8_t const *p) { return (uint32_t) p[0] << 8 | p[1]; }
static love_inline uint32_t ld32be(uint8_t const *p) {
 return (uint32_t) p[0] << 24 | (uint32_t) p[1] << 16 | (uint32_t) p[2] << 8 | p[3]; }
static love_inline uint64_t ld64be(uint8_t const *p) { return (uint64_t) ld32be(p) << 32 | ld32be(p + 4); }
static love_inline void st32be(uint8_t *p, uint32_t v) {
 p[0] = (uint8_t) (v >> 24), p[1] = (uint8_t) (v >> 16), p[2] = (uint8_t) (v >> 8), p[3] = (uint8_t) v; }
static love_inline uint32_t ld16le(uint8_t const *p) { return p[0] | (uint32_t) p[1] << 8; }
static love_inline uint32_t ld24le(uint8_t const *p) { return ld16le(p) | (uint32_t) p[2] << 16; }
static love_inline uint32_t ld32le(uint8_t const *p) { return ld24le(p) | (uint32_t) p[3] << 24; }
static love_inline uint64_t ld64le(uint8_t const *p) { return (uint64_t) ld32le(p + 4) << 32 | ld32le(p); }
static love_inline void st64be(uint8_t *p, uint64_t v) { st32be(p, (uint32_t) (v >> 32)), st32be(p + 4, (uint32_t) v); }
static love_inline void st16le(uint8_t *p, uint32_t v) { p[0] = (uint8_t) v, p[1] = (uint8_t) (v >> 8); }
static love_inline void st32le(uint8_t *p, uint32_t v) { st16le(p, v & 0xffff), st16le(p + 2, v >> 16); }
static love_inline void st64le(uint8_t *p, uint64_t v) { st32le(p, (uint32_t) v), st32le(p + 4, (uint32_t) (v >> 32)); }

// one unaligned load where the machine takes it: mooncc lays a byte gather as eight loads. runs
// may overlap part way (a match under 16 back), which gcc assumes two struct accesses never do
#if defined(__x86_64__) || defined(__aarch64__)
#define wideld 1
#if defined(__mooncc__)
struct u64u { uint64_t v; } __attribute__((packed, aligned(1)));
#define ld64(p) (((struct u64u const*)(p))->v)
#define st64(p, x) (((struct u64u*)(p))->v = (x))
#else
static love_inline uint64_t ld64(void const *p) { uint64_t v; __builtin_memcpy(&v, p, 8); return v; }
static love_inline void st64(void *p, uint64_t x) { __builtin_memcpy(p, &x, 8); }
#endif
#else
#define wideld 0
#endif

// a byte into the msb-first register, polynomial 0x04c11db7 (not reflected)
static love_inline uint32_t crc_msb(uint32_t c, uint8_t b) {
 c ^= (uint32_t) b << 24;
 for (int k = 0; k < 8; k++) c = (c & 0x80000000u) ? (c << 1) ^ 0x04c11db7u : c << 1;
 return c; }

// sha-256 over runs fed in turn, for C that needs the digest itself (hash.c keeps the rounds)
struct sha256s { uint32_t h[8]; uint64_t n; unsigned r; uint8_t b[64]; };
void sha256s_init(struct sha256s *s);
void sha256s_feed(struct sha256s *s, void const *p, uintptr_t n);
void sha256s_done(struct sha256s *s, uint8_t out[32]);
