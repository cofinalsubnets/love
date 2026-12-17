// src/love/main0.c -- love0's boot, the ambient-cc bootstrap: a build tool with args, the
// corpus self-test without. common.mk keeps it out of host_c; the Makefile names it into love0_o
#include "love.h"
#include <stdlib.h>
#include <string.h>

// noblob.c links beside this; no moonlibc, so __love_osv is love.c's weak 0

#include "provers0.h"                                   // src0_kanren, src0_uu: the corpus's provers, laid by sed
#include "egg0.h"                                    // egg, deflated by the host's gzip
static LvText(runner, "(load tests)");               // post.l's load runs the corpus text, form by form
static LvText(cli_run, "((cite 'cli 'cli-line) cmdline 0)");

// love0 has no tree to lift the corpus from but out/lib/corpus.list: its files, joined as `tests`
static LvText(corpus0,
    "(borrow '(uu kanren posix))"
    "(: (c0read p) (: q (open p \"r\")"
    "               (? q (: s (slurp q) _ (close q) s)"
    "                  (: _ (say err (\"love0: corpus: cannot open \" + p)) _ (put err 10) (quit 1))))"
    "   (c0split s) (: n (tally s)"
    "                  (go i j acc) (? (n <= i) (rev (? (< j i) (. (snip s j i) acc) acc))"
    "                                 (: c (peep s i 0)"
    "                                    (? (|| (= c 32) (= c 10))"
    "                                       (go (+ i 1) (+ i 1) (? (< j i) (. (snip s j i) acc) acc))"
    "                                       (go (+ i 1) j acc))))"
    "                  (go 0 0 ()))"
    "   fs (c0split (c0read \"out/lib/corpus.list\"))"
    "   _ (? (two? fs) 0 (: _ (say err \"love0: corpus: out/lib/corpus.list names nothing\")"
    "                       _ (put err 10) (quit 1)))"
    "   tests (foldl (\\ a f (a + c0read f)) \"\" fs))");

// pass 1 runs the egg's prel and post on c0 alone, egg.l's lambda swapped for this one, then the
// corpus. post's last form, the mop, stays off: it moves boxfix, which c0 compiles through. pass 2
// runs the egg, the carried units afresh, as the egg lays post from empty books, and the corpus
// again on the self-hosted ev
static LvText(egg_c0,
 "(\\ e (: f (cap (sound (lib () 'gz 'inflate e 0)))"
 "  (ev (. '(\\ prel eval post (: (sit e z x) (? (two? x) (sit e (e (cap x)) (cup x)) z)"
 "                               (most x) (? (two? (cup x)) (. (cap x) (most (cup x))) ())"
 "                               _ (sit ev () prel) (sit ev () (most post))))"
 "         (cup f)))))");
static struct str const *const pass1[] = { &src0_kanren, &src0_uu, &corpus0, &runner, NULL };
static struct str const *const pass2[] = { &src0_kanren, &src0_uu, &runner, NULL };

// with args, the build tool hatches the egg first, so it runs on the self-hosted ev as every
// other love does; without, the corpus via c0, then again via the self-hosted ev. the bake
// words are unused: main() has one call for both builds
struct g *boot(struct g *g, bool argp, char const *bake, char const *bake_load,
                char const *bake_out, struct image_opt const *bake_opt) {
  (void) bake, (void) bake_load, (void) bake_out, (void) bake_opt;
  if (argp) {
    g = pop(apply(evals(push(g, 2, word(&egg_run), word(&egg)))), 1);
    return evals(push(g, 1, word(&cli_run))); }
  g = pop(apply(evals(push(g, 2, word(&egg_c0), word(&egg)))), 1);
  for (struct str const *const *t = pass1; *t; t++) g = evals_(push(g, 1, word(*t)));
  g = pop(apply(evals(push(g, 2, word(&egg_run), word(&egg)))), 1);   // bootstrap: install the self-hosted ev
  for (struct str const *const *t = pass2; *t; t++) g = evals_(push(g, 1, word(*t)));
  return g; }
