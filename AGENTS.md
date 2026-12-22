# AGENTS.md

Instructions for any coding agent in this tree.

```love
; love is a self reproducing software artifact that combines
; several tools in a single binary.
;
; - love: a programming language
; - moon: a C compiler and toolchain
; - kore: a userland and coreutils
; - inle: a bare metal somewhat-unix-like love runtime
;
; the love language is a curried lisp dialect with syntactic
; sugar for infix and prefix notation and pattern matching.
; it uses many fewer parens than traditional lisp and resembles a mix
; of scheme, haskell, and apl.
;
; mooncc builds statically linked executables that run on linux, freebsd,
; netbsd and dragonfly, using a built in custom libc, for x64, a64 and rv64,
; with t16, t32, i386 and wasm as further targets.
;
; kore includes sh, make, vi, as, nc, gzip/gunzip, and lots of other
; utilities.
;
; inle runs on x64, a64 and rv64, as wasm, and on several boards, and includes
; a virtual console and filesystem.
;
; the love artifact includes all these components in a single binary together
; with a compressed copy of its own source code, which it can use to identically
; reproduce itself, either by bootstrapping through another C compiler, or
; entirely with moon and kore.

; guidelines for working in this tree:
; - keep comments short, calm lowercase, inline when possible, no paragraphs
; - comments should not log history, cite fixed bugs, or refer outside the present code
; - C code may not keep state that belongs to one love thread (a struct g) in a mutable global or
;   static; truly per-process state, C runtime internals, and tables built once and never modified
;   may be statics. a table built lazily publishes its ready flag with a release, read with an acquire
; - C code may call malloc/free where it must, since moonlibc is ours; the love heap is preferred
;   wherever it serves
; - makefiles must be compatible with our make (cook)
; - shell scripts must be compatible with our shell (lush)
; - `make test` is the fast gate to check if something works
; - `make test_slow` is the slow gate, before committing
; - `make test_extra` is the really slow gate, before merging (qemu boots, cross-arch, boards)
; - use libra `out/love src/apps/libra/libra.l <file>` to check paren balance
; - don't trust comments without reading the code they're talking about
; - just because something was done on purpose doesn't mean it was for a good reason

; love artifact and build information:
; - love and inle are not separate builds. moon builds both with the same flags, and a
;   kernel is transposed from the love binary that makes it: that binary's own bytes, plus
;   the kernel objects it compiles from the source it carries, so they share one copy of
;   almost everything. a given instance of the love artifact is linked for hosted or
;   freestanding use, but the translation is bidirectional and mechanical, and either
;   image can generate the other.
; - mooncc compiles the artifact. the ambient cc is used to build love0, the bootstrap build of
;   love, which runs moon, which builds the finished product. 
; - moon's libc is moonlibc (src/apps/moon/lib/moonlibc), statically linked. not glibc, not musl.
;   if you are about to reach for a libc function, check that we have it
; - __STDC_HOSTED__ is 1 nearly everywhere -- mooncc predefines it. the seven src/inle/
;   board lanes pass -D __STDC_HOSTED__=0 and are the only freestanding compiles; the
;   kernel and wasm are both hosted
; - which artifacts compile a file is a question for the build, not for a comment or a
;   symbol name: `find out -name '<file>.o'`. objects under out/ go stale, so check an
;   mtime before reading one as evidence

; our motto:
; ce qui est tout à fait supérieur reproduit ce qui est tout à fait inférieur, mais transposé


;;; love language examples

1 = 0 5                      ; 0 is const-1, 1 is the identity
8 = 3 2                      ; n x = x ** n
262144 = 2 3 4               ; the tower 4 ** (3 ** 2)
3.0 = (1 / 2) 9              ; (1 / 2) x = sqrt x
i = 0.5 -1                   ; complex numbers
i = (0 ~ 1)                  ; a ~ b = (twin a b), the complex builder
[1 2 3] = sort [3 1 2]       ; [x y z] = (list x y z)
{'a 1 'b 2}                  ; {k v ..} = (hash k v ..), a tablet
"a \"q\"" = """a "q""""      ; three or more quotes: a raw text, no escapes. one ending
                             ; its line closes on a line of its own, whose indent comes off
"7 of 3" = "\(c) of \(#l)"   ; \( a hole: a form to its closer; a string or a list laid as text, the rest shown
[2 3 4] = map (+ 1) [1 2 3]
12 = +[3 4 5]                ; +x = (net x)
3 = #[3 1 2]                 ; #x = (tally x)
60 = *[[3 2] [2 [5]]]        ; *x = (prod x)
1 < 2 <= 3                   ; comparison chaining

; triangular number sequence
[1 3 6 10 15] = map (net * jot * (+ 2)) ^5 ; ^n = (jot n)

; infix notation
(tally "hello" = 3 + 2 ? 'ok 'whoa) = (? (= (tally "hello") (+ 3 2)) 'ok 'whoa)

; an infix lambda (params \ body) applied on the spot, its answer matched by @
(([a b c] \ [(a * b + c) (b * c + a) (c * a + b)]) [3 2 5] @
 [1 3 7] 'this-does-not-match
 ("this" || "alternation") 'does-not-match-either
 [11 13 17] "this matches exactly"
 (l && two? l) 'this-guard-matches
 (11 . 13 . 17 . _) 'this-prefix-matches)

; bindings. : is let and define; :- puts the body first
3 = (: a 1 b 2 (a + b))
6 = (: (f x) (x * 2) (f 3))
3 = (:- (a + b) a 1 b 2)
9 = (1 + 2 @ x (x * x))           ; a lone binding
3 = (0, 1, 3)                     ; sequencing, the last answers

; string patterns. a hole or a literal in a + chain cuts a string, each at its first match
'("id" "7") = ("id:7" @ "\(t):\(n)" [t n] 'no)
"7" = ("id:7" @ "id:\(n)" n 'no)
'("a" "b-c") = ("a-b-c" @ (a + "-" + b) [a b] 'no)
'no = ("v123" @ ("v" + (n && #n < 3)) n 'no)    ; a guard on a piece

; glued prefixes
[1 [2 3] 2 [3]] = [<[1 2 3] >[1 2 3] <>[1 2 3] >>[1 2 3]]
[0 1 2] = [!1 ?5 $1.5]            ; not, truth, ceil of the real part of the net

; trays and ratios
6 = +@(1 2 3)
"@(2 4 6)" = show (@(1 2 3) * 2)
"@(7 5)" = show (@(5 6 7) @(2 0)) ; a tray of indices gathers
"(1 /// 3)" = show (1 /// 3)

; a scare caught: (trap f x n) answers (f x), or (n a b) on (scare a b)
'(x 1) = (trap (_ \ scare 'x 1) 0 (a \ b \ [a b]))

; language advisories
; - (x) = x: singleton lists are no-ops
; - glued and spaced are different operators: <a is (cap a), (< a) is a partial of <;
;   $x and ($ x) likewise part company for everything but a plain number
; - (+ 2 3 4) = ((+ 2 3) 4) = (5 4) = 1024: no varargs, binary ops are binary
; - u + M u = (+ u (M u)): application binds tighter than infix -- and applying a
;   number is the tower (3 2 = 8), so write (u + M) u
; - (p x ? x + 1 0) is (p x ? x + (1 0)), one arm and no else, with no error: parenthesize an
;   infix arm, (p x ? (x + 1) 0)
; - (1 +) = (+ 1): no sections
; - (map < l) is (< map l): an infix operator by value is parenthesised, (<). the
;   accessor is cap -- and love orders across kinds, so the misread answers 0 in silence
; - 3 / 2 = 1.5 && 3 // 2 = 1: / returns a float, use // for int
; - (-17 % 8) = -1: % and // truncate toward zero; hand-roll floor-mod
; - (: a b  b 5 ..) is ";; missing b": every row and the body see every row, and a read before
;   its row has run takes the outer binding, missing when there is none; a name bound once to a
;   lambda holds it from the start, so a value row may call a function defined below it. a name
;   bound twice in one `:` is one cell each row updates, so (: (g x) (g x + 10) ..) wraps
;   nothing: it recurs forever. a module file bakes the same way -- `name value` runs at bake,
;   `(name args)` defers
; - argument and operand order is unspecified, and interpreted and native code may differ even
;   in one run: [(rnd g) (rnd g)] is either order. read a port, cursor or rand draw into
;   ordered : rows first
; - a mid-letrec check must bind: `_ (test ..)`. bare `(test ..)` is define-sugar,
;   so a false one never runs and passes in silence. `test` is the harness macro
;   (test/00-init.l: records and carries on); `assert` is post.l's, and it scares

; the working vocabulary (verified in-tree)
; - (show x) prints-to-string; puts/putc write; putx prints a form
; - sort orders numbers, symbols, strings, and lists; rev, tally (#), elem, map
; - tablets: {} makes, (pin t k v) mutates AND answers t (so foldl builds one),
;   (peep t k d) reads with default, t k = peep t k () ; (keys t) is UNSORTED -- sort before
;   walking or answers drift
; - strings, lists and trays index by application: "abc" 0 = 97, [1 2 3] 1 = 2, @(5 6 7) 1 = 6,
;   a tray of indices gathering; a tray's power is **
; - charm? is number predicate; (show 'sym) spells a symbol
; - no module is ambient: a file borrows what it names, (borrow 'm) or (borrow '(a b ..)) in
;   order. the door, tty and line editor words (udoor uopt ttytake sgr edln ..) are cli's;
;   read/reads parse (a first form, every form) and load runs a port's forms; all base, beside show
; - cap/cup are total: <() = >() = (); (= a b) across types answers 0, never dies
; - equal lambdas may be ==: love is free to merge equivalent code. a unique name is a mint
; - trays (@(..), iota): every numeric word is elementwise with broadcast, = and != too;
;   a whole question is a reduction -- all id or any id of a mask, net/prod/amax/amin of a tray --
;   and max/min are the binary pair. abs is elementwise, norm a tray's L2 norm; floor and int take a float
;   tray to an int tray; peep by a tray of indices gathers, a miss the default

; booleans
; the exact boolean values are {0,1}. however any value can be
; considered boolean if it occurs as a ? predicate. a value is
; true in this situation iff the real part of its net is positive,
; where net is a built in function that reduces any value to a
; complex number. there are lots of ways to state this in love
; here are some equations for all x:
(x \ ?x = bit x = re (net x) > 0)
; where the basic operation net is a complex sum defined for all love types.
(? 1 2 3)  ; 2 ; this predicate succeeds
(? 0 2 3)  ; 3 ; this predicate fails
(-1 ? 2 3) ; 3 ; infix ? is idiomatic ternary syntax
; compound data are summed over their parts and the truth value is the sign.
(? '(1 -0.5) 'yea 'nae) ; yea
(? '(1 -1.5) 'yea 'nae) ; nae
```

## the lanes a change owes

`make test` is the fast gate, and every change runs it. Beyond it, a change owes the lanes of the files it touches, not of what it meant to change. A branch that gates only its own lanes is how a union goes red.

<!-- lanes: laid by `love bee --lanes-doc` from src/apps/lanemap.l; edit there -->
- `src/apps/kore/*` -> `test_kore` `test_hostnif`
- `test/kore/*` -> `test_kore`, whose recipe names its scripts by a loop's variable
- `src/apps/lush.l`, `src/apps/cook.l`, `src/apps/bee.l`, `src/apps/lanemap.l`, `src/apps/hosts.l` -> `test_hostnif`
- `test/host/*`, `test/gate/lanes.sh` -> `test_hostnif`; a path a lane's recipe in `test/test.mk` names owes that lane, a source as well as a test (`test/gate/gcshard.sh` -> `test_gcstress` `test_gcstress_bake`, `src/apps/vi/core.l` -> `test_vi`)
- `test/gate/lanes.sh` -> `test_lanesremote`
- `src/image.c`, `Makefile`, `common.mk`, `src/tools/hotbake.sh` -> `test_ccwarn` `test_hdiff` `test_inle`
- `src/image.c` -> `test_boards`, whose links bake their own images through it
- `src/prof.c`, `test/gate/prof.sh`, and the `love-prof` arms in `src/boot/ev.l` -> `test_prof`
- `test/boards/*`, `src/inle/port.mk` -> `test_boards`
- `src/apps/caja/*`, `test/caja/*`, `test/gate/caja.sh` -> `test_caja`
- `src/apps/tfm.l`, `test/gate/tfm.sh`, `test/gate/tfm.l` -> `test_tfm` `test_caja`, which caja borrows for its fonts
- `src/apps/moon/lib/moonlibc/math/tf.c`, `test/gate/softfp128.*` -> `test_softfp128`
- `src/apps/pic/*`, `test/gate/fzgen.l` -> `test_gpic` `test_grap` `test_chem`
- `src/apps/lore/glhelp.c`, `src/apps/lore/gpu.l`, `test/host/gpu.l`, `src/inle/wasm/gl.mjs`, `src/inle/wasm/proc.mjs`, `test/gate/webgl.*` -> `test_webgl`, lore's gpu in headless chromium's webgl 2 aboard inle
- the rest of the core, a `.c` of love's own tree (`src/` less `apps/`, `tools/` and `inle/`), inle's API `src/inle/{fd,lvfs,screen,posix,load}.c`, and `src/boot/*.l` -> `test_core`
- the C core, a `.c` or `.h` of love's own tree, inle's API `src/inle/{fd,lvfs,screen,posix,load}.c` `src/inle/{fdrow,lvfs}.h`, `src/apps/moon/lib/moonlibc/*` -> `test_gcstress`, in the queue's union; a `Makefile` or `common.mk` change owes it only by judgment, when it changes how the C core compiles (name it in the row); a `.l`, doc, app or test diff never owes it
- what the bake runs, `src/{gc,image,ev,io,love,map,tablet}.c` and the glaze -> `test_gcstress_bake`, which runs test_gcstress's shards as well: owing both runs it alone
- `src/boot/glaze.l` -> `test_inle`, whose kernels run the glaze too
- the corpus, a `.l` directly in `test/` -> `test_raw` `test_raw_a64` `test_raw_rv64` `test_love_rv64` `test_love_t32` `test_love_a64` `test_inle` `test_kernel_rpi3`, whose recipes read it as common.mk's `$t`, the kernels' through `test/kernel/all.l`
- `test/kernel/*` -> `test_inle` `test_kernel_rpi3`
- a crewfiles member, or anything else baked -> `test_fixpoint` `test_bakerep`, and `make hotprof` to write `src/tools/hot.prof` and `src/tools/hot.calls` again, and `make rostermap` for `src/tools/roster.map` when a file's verbs, modules or borrows change (bakerep fails while either is stale)
- `src/boot/*.l`, `src/holo/holo.l`, `src/holo/x64.l`, `src/holo/a64.l`, `src/holo/rv64.l`, `src/holo/t32.l` -> `test_fixpoint` `test_bakerep`
- `src/boot/glaze.l` -> `test_glaze`
- `src/boot/glaze.l`, `src/boot/ev.l`, `src/glaze2/*`, `test/glaze2/*`, `test/gate/glaze2.sh` -> `test_glaze2` `test_glaze2_bake`, glaze2's laws on four targets and the egg baked under LOVE_GLAZE=2
- `src/boot/*.l` -> `test_mps2_wake`, whose bare baker runs the boot files with no getenv
- `src/apps/moon/*` -> `test_moon` `test_clay` `test_cca64` `test_cci386` `test_cci386m16` `test_cct32a` `test_ccrv64` `test_ccrv32` `test_ccxtensa` `test_ccmips` `test_ccavr` `test_ccwasm` `test_cct16` `test_cct32` `test_ccport` `test_fixpoint` `test_moonfuzz` `test_libc`
- `src/holo/*` -> `test_holo` `test_as` `test_holofuzz`
- what lays the x64, a64 and rv64 kernels' code, `src/apps/moon/{lex,ctab,cpp,parse,cgram,floor,val,gen,lo,nm,ra,moon}.l` `c.lex` `c.y` `lib/*` `include/*`, `src/holo/{x64,a64,rv64,holo,gas,dialect,decode,text,obj,elf,link,lds,pe}.l` -> `test_inle`
- moon's codegen, `src/apps/moon/{floor,val,gen,lo,nm,ra}.l` -> `test_hostnif`, which runs love's own C as mooncc lays it
- what `-g` lays, `src/apps/moon/{gen,lo,nm,ra,moon}.l`, `src/holo/{obj,link}.l`, `test/gate/dwarf.sh`, `test/gate/dwarfcode.sh`, `test/law/ehwalk.l` -> `test_dwarf` `test_dwarfcode`
- what moon emits through, `src/holo/{x64,holo,gas,dialect,text,obj,elf,link,lds}.l` -> `test_moon` `test_clay` `test_cca64` `test_cci386` `test_cci386m16` `test_cct32a` `test_ccrv64` `test_ccrv32` `test_ccxtensa` `test_ccmips` `test_ccavr` `test_ccwasm` `test_cct16` `test_cct32` `test_ccport` `test_fixpoint` `test_moonfuzz` `test_libc`
- calls between compilers on x64, i386, a64, rv64, t32, t16, rv32, mips and xtensa, `src/apps/moon/*`, `src/holo/{x64,holo,gas,dialect,text,obj,elf,link,lds}.l`, `test/cc/abi/*`, `test/gate/abi.sh` -> `test_abi` `test_abi_i386` `test_abi_a64` `test_abi_rv64` `test_abi_t32` `test_abi_t16` `test_abi_t32sp` `test_abi_rv32` `test_abi_mips` `test_abi_xtensa`
- `src/holo/a64.l` -> `test_moon` `test_cca64` `test_abi_a64`
- `test/gate/a64run.sh` -> `test_abi_a64`
- `src/holo/rv64.l` -> `test_moon` `test_ccrv64` `test_ccrv32` `test_abi_rv64` `test_abi_rv32`
- `src/holo/i386.l` -> `test_moon` `test_cci386` `test_cci386m16` `test_abi_i386`
- `src/holo/t16.l` -> `test_moon` `test_cct16` `test_abi_t16`
- `src/holo/t32.l` -> `test_moon` `test_cct32` `test_cct32a` `test_abi_t32` `test_abi_t16` `test_abi_t32sp`
- `src/holo/wasm.l`, `src/holo/wasmfn.l` -> `test_moon` `test_ccwasm`
- `src/holo/xtensa.l`, `test/holo/xtrun.l`, `test/holo/xtlink.l`, `test/holo/xtdata.c` -> `test_xtensa` `test_ccxtensa`
- `src/holo/avr.l`, `src/holo/decode.l`, `test/holo/avrrun.l`, `test/holo/avrlaw.l`, `test/holo/avrcodec.l`, `test/holo/avrqemu.l`, `test/holo/avrobj.l`, `test/gate/avr.sh`, `src/apps/moon/lib/avr/*`, `test/avr/*` -> `test_avr` `test_ccavr`
- `test/gate/avruno.sh` -> `test_ccavr`
- `src/holo/mips.l`, `src/holo/decode.l`, `test/holo/mipsrun.l`, `test/holo/mipscodec.l`, `test/holo/mipslink.l`, `test/holo/mipsrel.c`, `test/holo/mipsrela.s`, `test/holo/mipsrelg.s`, `test/holo/mipsrelb.c`, `test/holo/mipsrelm.c`, `test/holo/mipstp.c`, `test/gate/mips.sh` -> `test_mips` `test_ccmips` `test_abi_mips`
- `src/apps/sb/*` -> `test_sb`
- `src/apps/roster.l` -> `test_roster`
- `src/apps/uu.l`, `test/proof/uu/*`, `src/boot/prel.l`, `src/tools/spec2uu.l`, `test/spec.l` -> `test_uuproof`
- `src/apps/hearts/*`, `test/gate/hearts-objtool.sh` -> `test_hearts` `test_hearts_boot` `test_hearts_objtool` `test_hearts_x64`
- `src/inle/a64/*`, `src/inle/mkboot.l`, `src/tools/kflat.l` -> `test_kernel_rpi3`
- `src/inle/x64/vmx.c`, `test/kernel/vmx.l` -> `test_kernel_vmx`, which boots on a `vt-x` host
- the kernel's own code, `src/inle/k*` `src/inle/{sys,blk,hda,efi}.c` `src/inle/{uproc,upage}.h` `src/inle/tasks.l`, `src/inle/{x64,a64,rv64,wasm}/*` -> `test_inle` `test_kernel_rpi3`
- a process's calls into inle, `src/inle/{sys.c,uproc.h,upage.h,kface.h}`, `src/inle/{x64,a64,rv64}/proc.c`, `test/kernel/c/*` and the uproc roster -> `test_kernel_uproc` `test_kernel_uproc_a64` `test_kernel_uproc_rv64`
- `src/audio/horn.c`, `src/inle/mps2/*`, `src/inle/playdate/*`, `src/inle/teensy41/*`, `src/inle/virt/*`, `src/inle/arm/*` -> `test_boards`, whose mps2 and playdate links carry horn.c's seat path
- `test_teensy41_board` `test_ch32v203_board` `test_mips_router` `test_avr328p_board` run by name only, when a gate's list names one: each writes a board's flash or wants a person by it, and no path owes them
<!-- /lanes -->

`test_slow` runs last, on the exact tree that lands. The `test_cc%` lanes are pattern rules in `test/test.mk`, so grepping for `^test_cc...:` misses them.

## the machine is shared

Several sessions gate on one box. Two makes in one `out/` race, and a box short of memory reaps gates. A heavy lane waits its turn through `src/apps/locks.l` (`locks-run`; bee's `lock_*` tools):

- heavy: `test_slow` `test_extra` `test_inle` `test_kernel_%` `test_gcstress` `test_gcstress_bake` `test_gcstress_full` `test_boards` `test_hearts` `test_hearts_boot` `test_hearts_x64` `moon-flex` `moon-bison`, and a `make out/love` from a clean `out/`
- one make at a time in an `out/`: an exclusive lock named by its path
- a lane that runs on another box takes that box's slot, not a heavy one. the boxes are bee's host registry, the nest's `etc/bee/hosts` (`love bee --hosts`; doc/bee.md, HOSTS): each host's reach, caps, slots and facts, each slot an exclusive lock `host-NAME-N`. the a64 kernel lane boots under kvm on a `kvm-a64` host; the a64 lanes' binaries (`test_cca64` `test_cts_a64` `test_raw_a64` `test_softfp`'s a64 leg, the BSD lanes' local half, `test_love_a64`) are built here, run one batch per ssh by `love bee --on a64-exec`, and compared here; `test_kernel_vmx` boots on a `vt-x` host, in `test_extra` only; the BSD lanes find their boxes by `freebsd-x64` and its kin. with no host the kernel lane runs tcg here, and is heavy, and the binaries run under qemu-aarch64

A worktree goes under `.claude/worktrees/NAME`, never beside the tree, and is removed (`git worktree remove`) once its row lands.

## the merge queue

Take part in a merge queue only through bee's tools, from Claude Code through the tree's `.mcp.json`, which loads `love bee --mcp` (`mcp__bee__queue_row`, `queue_lead`, `queue_land`, `queue_landed`, `inbox`). Never edit a queue by hand. The protocol is written once in `doc/bee.md`, THE MERGE QUEUE, and each queue's header states it.

A branch joins the queue once it builds and passes `make test` and the laws it adds; the union it folds into runs every lane its branches owe, light and heavy, once at its head (`queue_gate`), and a red lane splits out the branches whose files owe it, the rest rerunning only the red lanes. When the queue is long (two or more rows waiting or gating, or more heavy-lock waiters than slots), fold, don't line up: one owner's branches join as one union that gates once.

Planned work follows its dependencies, not its place in a list. A session with a row waiting or gating starts the next thing that needs nothing from it, rather than waiting on its own queued lanes. Gating and landing still go in queue order.

Start a Claude Code session in this tree as `claude --dangerously-load-development-channels server:bee` (a resume too), so bee's mail wakes it when idle; `doc/bee.md` says how. Without the flag, mail waits for the session's next bee tool call. To bring a session back after a restart or a crash, `love bee --resume NAME` (the names: `love bee --resume`) relaunches it under its own name, ringing.

After a landing that changes bee, every live session restarts at its next convenient point: between tasks, never mid-gate, in the same directory. bee says so itself, in the release note and when its binary is replaced.
