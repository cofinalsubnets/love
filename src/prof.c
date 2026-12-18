// prof.c -- make prof=1's sampler, LOVE_PROF=FILE: SIGPROF ticks named by the love function they
// land in. a tco=0 love's ops keep g->ip live; its ev lays each thread [name | entry ..], so a tick
// walks from g->ip to the thread's tag and reads the name off its head. at exit FILE gets `count
// name` rows, most first. nothing here reaches a build without LvProf
#include "love.h"
#if LvProf
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/time.h>

int prof_on;                                   // the process samples: g's moves seat prof_g
_Thread_local struct g *prof_g;                // the g this thread runs, for the handler
// a tick names its function then and there: a major moves threads and names alike, so an address
// kept to the exit would find another. the counts are by name text, in a table laid once: a
// name's self ticks and the ticks it was on the stack for, and a pair `callee < caller` its self
enum { ProfH = 1 << 15, ProfW = 120, ProfD = 256, ProfScan = 1 << 15, ProfC = 256, ProfBudget = 1 << 18 };
struct prof_row { uint64_t h; uintptr_t self, incl; char nm[ProfW]; };
static struct prof_row *prof_t;
static uintptr_t prof_n, prof_none, prof_full, prof_cut;

// a tick walks to tags within a budget of words, and past it is cut, its outer frames uncounted.
// a deep stack repeats its return points, so a tick keeps the names it walked to, by address
struct prof_memo { word k[ProfC], v[ProfC]; uintptr_t left; };

// a thread's name: the word at its head, where an object's first word is its op, never a pool
// pointer, unless ev laid a name there
static word prof_head(struct g *g, struct tag *t) {
 word nm = tag_head(t)->x;
 return evenp(nm) && nm && in_live_pool(g, ptr(nm)) && cell(nm)->ap == lvm_chain ? nm : 0; }

// a word's name, where it lands in a named thread
static word prof_at(struct g *g, struct prof_memo *m, uintptr_t x) {
 if (!x || x & (sizeof(word) - 1) || !in_live_pool(g, (word*) x)) return 0;
 struct tag *t = ttag_lim(g, (union u*) x, &m->left);
 return t ? prof_head(g, t) : 0; }

// (lamname f): f's name, through a curry, a partial or a native's twin to its thread; 0 for none
static word lam_name(struct g *g, union u *k) {
 for (int i = 0; i < 8 && k && in_live_pool(g, ptr(k)); i++) {
  union u *e = k->ap == lvm_cur ? k + 2 : k;
  word f = e->ap == lvm_unc ? e[2].x : e->ap == lvm_uncn ? e[2 + getcharm(e[1].x)].x
         : code_in(g, (uintptr_t) e->ap) || e->ap == lvm_lazy || e->ap == lvm_deferfwd
           || e->ap == lvm_firstcall || e->ap == lvm_countfwd ? e[1].x : 0;
  if (!f) {
   uintptr_t n = UINTPTR_MAX;
   struct tag *t = ttag_lim(g, k, &n);
   return t ? prof_head(g, t) : 0; }
  k = evenp(f) && in_live_pool(g, ptr(f)) && !datp(f) ? cell(f) : NULL; }
 return 0; }
static lvm(lvm_lamname) {
 word x = Sp[0], n = evenp(x) && !datp(x) ? lam_name(g, cell(x)) : 0;
 love_musttail return Answer(n ? n : putcharm(0)); }
LvDef("lamname", lamname, 1, NULL);

// a name's parts, outermost first, joined by dots, into b
static size_t prof_put(char *b, word nm) {
 word part[24];
 int n = 0;
 size_t w = 0;
 for (word x = nm; n < 24 && evenp(x) && x && cell(x)->ap == lvm_chain; x = B(x)) part[n++] = A(x);
 for (int i = n - 1; i >= 0 && w + 24 < ProfW; i--) {
  word p = part[i];
  if (oddp(p)) {
   char d[24]; int k = 0;
   intptr_t v = getcharm(p);
   uintptr_t u = v < 0 ? (uintptr_t) -v : (uintptr_t) v;
   do d[k++] = (char) ('0' + u % 10), u /= 10; while (u);
   if (v < 0) b[w++] = '-';
   while (k) b[w++] = d[--k]; }
  else if (nomp(p)) {
   struct str const *s = (struct str const*) ((struct nom*) cell(p))->name;
   for (uintptr_t j = 0; j < s->len && w + 2 < ProfW; j++) b[w++] = s->bytes[j]; }
  else b[w++] = '?';
  if (i) b[w++] = '.'; }
 return b[w] = 0, w; }

static struct prof_row *prof_row(char const *b, size_t w) {
 uint64_t h = 1469598103934665603u;
 for (size_t i = 0; i < w; i++) h = (h ^ (unsigned char) b[i]) * 1099511628211u;
 h |= 1;
 for (uintptr_t i = h & (ProfH - 1), k = 0; k < ProfH; i = (i + 1) & (ProfH - 1), k++) {
  struct prof_row *r = prof_t + i;
  if (r->h == h && !strcmp(r->nm, b)) return r;
  if (!r->h) return r->h = h, memcpy(r->nm, b, w + 1), r; }
 return prof_full++, NULL; }

// a return point on the stack follows its call: ap's, or apn's and its width. the test comes
// before any walk to a tag, which may cross a pool when the word is data
static word prof_ret(struct g *g, struct prof_memo *m, word x) {
 if (oddp(x) || !x || !in_live_pool(g, ptr(x) - 2) || !in_live_pool(g, ptr(x))) return 0;
 union u *r = cell(x);
 if (r[-1].ap != lvm_ap && r[-2].ap != lvm_apn) return 0;
 uintptr_t i = (x >> 3) % ProfC;
 if (m->k[i] == x) return m->v[i];
 word nm = prof_at(g, m, x);
 return m->left ? (m->k[i] = x, m->v[i] = nm) : 0; }

static void prof_sig(int sig) {
 (void) sig;
 struct g *g = prof_g;
 if (!g || !prof_t) return;
 prof_n++;
 struct prof_memo m;
 memset(&m, 0, sizeof m);
 m.left = ProfBudget;
 word nm = prof_at(g, &m, (uintptr_t) g->ip);
 if (!nm) { prof_none++, prof_cut += !m.left; return; }
 char b[ProfW], c[ProfW];
 size_t w = prof_put(b, nm);
 struct prof_row *r = prof_row(b, w), *seen[ProfD];
 if (!r) return;
 r->self++, r->incl++;
 int d = 1, paired = 0;
 seen[0] = r;
 word *sp = g->sp, *top = ptr(g) + g->len;
 if (top - sp > ProfScan) top = sp + ProfScan;
 for (; sp < top && d < ProfD; sp++) {
  word f = prof_ret(g, &m, *sp);
  if (!m.left) { prof_cut++; break; }
  if (!f) continue;
  size_t v = prof_put(c, f);
  if (!paired && f != nm) {                       // the leaf's nearest caller
   paired = 1;
   char t[ProfW];
   size_t tw = 0;
   for (size_t i = 0; i < w && tw < ProfW - 4; i++) t[tw++] = b[i];
   t[tw++] = ' ', t[tw++] = '<', t[tw++] = ' ';
   for (size_t i = 0; i < v && tw < ProfW - 1; i++) t[tw++] = c[i];
   t[tw] = 0;
   struct prof_row *p = prof_row(t, tw);
   if (p) p->self++; }
  struct prof_row *q = prof_row(c, v);
  if (!q) continue;
  int k = 0;
  while (k < d && seen[k] != q) k++;
  if (k == d) seen[d++] = q, q->incl++; } }

// a tick reads threads anywhere in the image, and a lazy wake's first touch faults: a fault inside
// the handler is no place to decode a chunk, so a sampled run wakes its image whole
void prof_wake(void) {
 char const *e = getenv("LOVE_PROF");
 if (e && *e) setenv("LOVE_EAGER_WAKE", "1", 1); }

void prof_start(struct g *g) {
 char const *e = getenv("LOVE_PROF");
 if (!e || !*e || prof_t || !(prof_t = love_realloc(NULL, ProfH * sizeof *prof_t))) return;
 memset(prof_t, 0, ProfH * sizeof *prof_t);
 prof_on = 1, prof_g = g;
 struct sigaction a;
 memset(&a, 0, sizeof a);
 a.sa_handler = prof_sig, a.sa_flags = SA_RESTART;
 sigaction(SIGPROF, &a, NULL);
 struct itimerval t = { { 0, 1000 }, { 0, 1000 } };
 setitimer(ITIMER_PROF, &t, NULL); }

static int prof_by;                             // the report's sort key: 0 self, 1 incl
static uintptr_t prof_key(struct prof_row const *r) { return prof_by ? r->incl : r->self; }
static int prof_cmp(void const *a, void const *b) {
 uintptr_t x = prof_key(a), y = prof_key(b);
 return x < y ? 1 : x > y ? -1 : strcmp(((struct prof_row const*) a)->nm, ((struct prof_row const*) b)->nm); }

static void prof_rows(FILE *f, struct prof_row *t, char const *head, int by, int pairs) {
 prof_by = by;
 qsort(t, ProfH, sizeof *t, prof_cmp);
 fprintf(f, "%s\n", head);
 for (uintptr_t i = 0; i < ProfH && prof_key(t + i); i++)
  if (!strstr(t[i].nm, " < ") == !pairs) fprintf(f, "%lu %s\n", (unsigned long) prof_key(t + i), t[i].nm); }

void prof_report(struct g *g) {
 (void) g;
 char const *e = getenv("LOVE_PROF");
 if (!prof_t || !e) return;
 struct itimerval z;
 memset(&z, 0, sizeof z);
 setitimer(ITIMER_PROF, &z, NULL);
 prof_on = 0;
 struct prof_row *t = prof_t;
 prof_t = NULL;
 FILE *f = fopen(e, "w");
 if (f) {
  fprintf(f, "; %lu samples, %lu unnamed, %lu cut%s\n", (unsigned long) prof_n, (unsigned long) prof_none, (unsigned long) prof_cut, prof_full ? ", the table full" : "");
  prof_rows(f, t, "; self", 0, 0);
  prof_rows(f, t, "; on the stack", 1, 0);
  prof_rows(f, t, "; self by caller", 0, 1);
  fclose(f); }
 love_realloc(t, 0); }
#endif
