---
title: LOVE
section: 1
source: love @VERSION@
manual: love manual
---

# NAME

love - a curried lisp over a tiny generic core

# SYNOPSIS

**love** \[**-l** *lib*\] \[**-e** *expr*\] \[**-v**\] \[**-h**\] \[**--**\] \[*file* \[*arg* ...\]\]

# DESCRIPTION

**love** is a small lisp in which every value is a total function of one argument and application is left-to-right currying: (*f* *x* *y*) is ((*f* *x*) *y*) and (*f*) is *f*. Numbers are Church numerals, a list of numbers is a tower of exponents, and data self-applies (it indexes). The core is fully generic: every operation dispatches on a value's kind, and the kinds form a lattice ordered by a single total order over all values.

There are three special forms — **:** (letrec\*/sequence), **?** (cond), and **\\** (lambda, or quote with a single operand) — and everything else is a function call. Truth is the net measure: a value is false when it nets to nothing and true when it nets positive.

With a *file* argument (or **-e**), **love** runs it as the program and exits; any further arguments are the program's, in **argv**. With no program it starts an interactive read-eval-print loop when standard input is a terminal, and otherwise reads and evaluates standard input to end of file.

A first word that names a verb runs that verb instead, with the words after it: `love verbs` lists them. A verb is the binary's own, baked or carried as source and read at its first call, or a pack's. A pack is a folder in the nest's `pack/`, keyed by the folder's name: `love NAME`, or a `borrow` or `cite` of module NAME, when nothing else answers it, reads the folder's `.l` files in name order. A pack with no verb of its name is a library. The binary's verbs always win over a pack's, and `love pack` lists the packs, marking one whose name the table answers first.

# OPTIONS

The short flags cluster: **-qe** *expr* is **-q** **-e** *expr*. A letter that takes an argument ends the chain and takes the rest of its own word, or the next word when there is no rest — so **-m8m** and **-m** *8m* are the same. A word carrying a letter that is not an option does not cluster at all, and reaches the *file* lane whole.

**-l** *lib*, **--load** *lib*
:   Preload *lib* (read-eval it to end of file) before the program. May be repeated.
**-e** *expr*, **--eval** *expr*
:   Read-eval the forms in *expr*, as the program, and print the answer through **show**.
**-q**, **--quiet**
:   With **-e**, do not print the answer. The status is unchanged.
**-m** *size*, **--memory** *size*
:   Cap the heap at *size*, suffixed **k**, **m** or **g**. **0m**, the default, is unlimited. The last **-m** wins.
**-v**, **--version**
:   Print the version. Not terminal: the walk carries on, so `love -v -e 1` prints both.
**-h**, **--help**
:   Print a usage summary. Not terminal either, and neither excludes the other.
**--**
:   End option processing: the next argument is the program, the rest are its arguments.
*file*
:   A program to load. The first *file* is the program; further arguments are passed to it in **argv**. A file that cannot be opened is a fatal error.

# EXAMPLES

Evaluate a file:

> ```
> love prog.l
> ```

Load a library, then run a script:

> ```
> love -l lib.l prog.l
> ```

Evaluate an expression:

> ```
> love -e '(. (+ 1 2))'
> ```

Evaluate from standard input:

> ```
> echo '(+ 1 2)' | love
> ```

Start the interactive shell:

> ```
> love
> ```

# ENVIRONMENT

**LOVE_NEST**
:   The nest, where love keeps its settings (`etc/`), its install (`bin/`), its run state (`run/`) and its packs (`pack/`). When unset, `$XDG_DATA_HOME/love`, else `$HOME/.love`, and `/.love` with no `HOME`. Set and empty, there is no nest: love reads no settings, packs or pins, keeps no cache, puts its run state where an empty **LOVE_RUN** would, and a command that exists to keep something (`love nest`, `love opens` *word*, an apk's signing key) refuses. Each love sets it to the nest it resolved, for its children.

**XDG_DATA_HOME**
:   The nest's parent, as `$XDG_DATA_HOME/love`, when **LOVE_NEST** is unset.

**LOVE_RUN**
:   Where love keeps the state of what is running: bee's hive and lane log, the locks, the pier's and the player's sockets, the shell's history, each under its own name. When unset, `run/` in the nest. Set and empty, not the nest: `/run/user/UID/love` where `/run/user/UID` exists, else `$TMPDIR/love-UID`, else `/tmp/love-UID`, made for its owner alone and refused when it is a link, another's, or open to others. It is shared on purpose: a build never writes the nest's `bin/`, `etc/`, `pack/` or `cache/`, but its lanes use the one run directory, where the locks are (**bee**(1)).

**LOVE_CACHE**
:   Where love keeps what it can make again: the compiled C runtime (`moon/`), lore's scenes (`lore/`), the GPU helper (`glhelp/`). When unset, `cache/` in the nest, made on first use. Set and empty, or with **LOVE_NEST** set and empty, nothing is cached. A cache that cannot be written is gone without, never an error. A love does not set it for its children: each resolves its own. A build sets it to its own `out/cache`.

**LOVE_PROF**
:   In a profiling love (`make prof=1`, whose `love-prof` is 1), the file a sampled run writes at exit: ticks of 1 ms of CPU time named by the love function they land in, as `count name` rows, by self time, by time on the stack, and by caller. A name is the binding's, then its enclosing functions'; an anonymous one is numbered. Any other love ignores it.

# FILES

`pack/NAME/`, in the nest
:   A pack: its `.l` files, read as one unit when it is first needed.

# EXIT STATUS

**love** exits **0** on success and non-zero on a fatal error, such as a file that cannot be opened or an explicit (*exit* *n*).

# SEE ALSO

The project README and the executable specification in *test/spec.l*, which asserts every claim of the language on every build target.
