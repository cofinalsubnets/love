# the heap-image snapshot

love boots from a **serialized heap image** rather than by evaluating the corpus. A plain `love`
wakes the image baked into its own `.image` section (found via `selfpath`) and starts a
glaze-baked runtime in **~4–12 ms** instead of the ~230 ms an egg eval costs — the native JIT is
always on, no flags. `LOVE_NO_IMAGE` opts out; the gates whose subject is the fresh egg set it
themselves, and the bench controls the glaze with it. A bad, stale or cross-arch
image makes `image_load` answer NULL and the binary boots the ordinary way: never wrong, only
slower.

Three payoffs, in order:

1. **cold start** for the whole runtime — every script run, every repl, every bench wall-clock.
2. **the glaze bake is free.** Adding `src/love/boot/glaze.l` to the boot corpus costs
   ~+810 ms when eval'd at startup. Inside a snapshot it is precompiled: always-on transparent
   JIT at zero startup cost, which is what makes the bake worth having at all.
3. **no GC-footprint tax.** The image lives in an out-of-pool immortal region, so the moving
   collector never copies the egg/glaze closures.

## the format

The heap is a two-space copying arena; every object's first word is its `ap` (a live external
reference: a C `lvm_*` pointer or another heap pointer); fixnums are odd-tagged, heap pointers
even. The blob is everything reachable from the root, **self-describing** — there are no
relocation tables. Every pointer-bearing word is RANGE-encoded in place:

- **heap pointer** → a byte offset into the blob;
- **an `lvm_` ap** → `hb + 2·idx`;
- **an immortal** → `hb + 2·NLVM + 2·ii`;
- **a native's code** → `CodeBase + 2·offset`, its place in the code segment;
- **a binary pointer** → absolute, ≥ TBOUND.

Even-vs-odd separates pointer from fixnum, so the load re-derives relocation by re-walking.
Thread sizing at load scans the encoded terminator (`off·8+2`, unique since object starts are
8-aligned), not `ttag`.

File = header + dictionary + **token stream** + the **code segment**: the live natives' blobs
packed in walk order, mapped executable at wake as a chunk of the code arena before the decode
walk names them. A blob holds no address of the binary — the kind sentinels and the callout
drives it needs are read off `g->reach` — so the bytes are the same under any base. The encoded words are wildly repetitive — half an
image is 25 distinct words, and the commonest single one is `lvm_chain`'s index at 23%, the `ap`
every pair wears — so each rides as one byte naming one of the 226 commonest, or as an escape
naming its own width. The heap is mostly a tree, and the major collection lays it in
first-reference order (the hot-first sort is stable), so the first word naming an object rides as
its step from the last first reference: one chain on is a token of its own, two in three. A heap
offset named again rides as its distance from its own word, in words. Each chunk lays its step
base, its token bytes, one a word, then its literal bytes, so the two deflate apart. The first chunks,
what every run wakes, share one deflate code laid once beside the table, so a wake builds its
tables once; the last deflates alone, and the rest are zstd frames (`StreamZLevel`) against a 110 KB
dictionary picked from them (`StreamDict`, zstd's with tables), which the first cold chunk touched
inflates. The code segment's chunks are zstd frames (`CodeZLevel`) against a dictionary of their own
(`CodeDict`). 3.8x off the file; the wake expands into the pool and then decodes there in
place. The dictionary is chosen by COUNT and not by lane: a fixed token budget per lane is the
obvious thing and it is also worse (3.63x), because the split would be tuned to whichever image
was measured, and the counts follow a kernel's image or an artifact's wherever those go.

**NULL is an immortal.** A live bio port carries undressed `rbuf`/`wbuf` zero words; a raw
zero is even and below the index bound, so it needs its own slot in `image_immortals`.

## the stamp is what the indices MEAN

Every word of an image is an index into the waking binary's tables, so the header says what
those tables are, and nothing about where they lie: `arch` (a compile-time tag); `fp`, a hash
of the lanes' widths, every nif's name and module in seat order, and the `struct g` offsets a
native reads (`image.c`'s `image_fp`); and `src`, the crc and length of the carried source's `c`
section, every `.c .h .S .s` of the tree (`archive/srctree.c`'s `image_carried_c`, read off the container's header). Any
build of one tree wakes another's image -- the stress runtime wakes the normal bake's, which is
what `test_gcstress` does -- and an edited or foreign binary refuses it, saying which
(`image_why`, `love wake`'s message). A link that carries no source (`noblob.c`) reads 0.

Two bakes of one tree are then one byte string, header included: no address and no ASLR base
rides it. `test_bakerep` holds that, and that each of two such builds wakes the other's image.

## the digests

The header's `sum` covers the head: the header with `sum` zeroed, the dictionary, each segment's
head and chunk table, the stream's shared code and dictionary, and a segment stored whole. Each coded chunk, stream or code, carries
its own digest in its table row, checked before it inflates. A damaged head refuses the wake:
`love wake FILE` exits 2 and says "damaged" (`image_why` 4), and a damaged `.image` section
boots the egg. A damaged chunk refuses an eager wake. Under a lazy wake it ends the
process at the chunk's first touch, with a message (exit 70) and no fault. A code chunk scares
instead, because its first touch is a call. The roots, the cold decode lanes and a data
object's length words are bounded too, but the hot lanes (a heap offset, an `lvm_` index) are
not: past the digest, a word is trusted as the bake wrote it. `test/host/imgcheck.l` damages
each kind and truncates at its edges.

## the section carries an ARRAY

`.image` holds one image; its first word is the codec's own magic, and every verb wakes it
whole. (The layered directory — per-verb entries, derived records, `bake -L` — was built,
measured, and retired 2026-08-24: the shell's fork lane made the per-stage wake it existed
to shave disappear, and one plain image is simpler everywhere.)

## the section is GROWN, not reserved

`.image` is laid LAST — alone in the highest `PT_LOAD`, above `.bss`
(`-Wl,--section-start=.image=0x2000000`, the Makefile) — so the bake APPENDS the blob at the
first page past every other allocated byte and rewrites the one phdr and one shdr that name it,
relaying the non-allocated tail (symtab/strtab/shstrtab) after it. No vaddr moves, so the
binary the image was baked by is the binary it lies in. This is why there is no fixed reserve to bump whenever
the image outgrows it, and no shipped zeros.

It has to stay a real allocated section rather than loose bytes at EOF: `strip` (which
`install -s` runs) keeps the section and drops a bare trailer.

The rule `src/love/image.c`'s elf writer checks is only that **`.image` ENDS the segment carrying it**, which
covers both shapes with the same arithmetic: a section alone in the highest `PT_LOAD` (ld/lld)
and one riding the tail of the single segment holo lays. It reads that off the binary's own
section headers rather than a build flag, so neither lane is told which it is, and a link that
lays `.image` anywhere else is refused loudly with the flag it wants.

For the mooncc lane the bytes are a real section too: `.image` is a fourth stream through
cgdata → objelf → the `image` lane in link.l, beside `love_nifs` — the other named section whose
whole point is WHERE it lands.

## l/host split

The core owns the stdio-free buffer codec `image_save` / `love_image_load` (love.h); file I/O
lives in `src/love/image.c`. The codec sits OUTSIDE the one `#if __STDC_HOSTED__` region, so it
compiles into the freestanding kernel.

## `bake` and `wake`

**A binary is in one of two states — baked or raw — and `bake` is the verb that emits either
from the other.** `love bake` boots fully and lays the image into the binary's own `.image`
section; `love bake -n` lays the section's sentinel stub back, which is the raw state. Both
work in place (`-i`, the default) or into a copy (`-o OUT`), and the pair round-trips to the
byte: stripping a bake gives back the link it was baked from, and baking a strip gives back
the bake. `test_bakerep` holds that.

A bake egg-boots whatever it is given, so the crew is never aboard when the snapshot is taken.
`-l CAT` names the roster; with nothing named, the binary's own carried source is it (the
`distlist` roster, the bake section of `srctree`), so **a raw love alone in an empty directory
bakes itself into the whole artifact.** That is what a cross-laid seed egg is for: a lay for
another ISA cannot be baked here, so it ships raw and one `love bake` on the target finishes it.

Each file of a cat sits behind a mark, `(cite 'verbs 'mark PATH)`, and the verbs module lays
the verbs and modules each file added at that path. `love bake --list` reads it back by unit (an app,
`src/apps/NAME.l` or `src/apps/NAME/`, past kore's table), with the units each one's files
borrowed from as the bake read them. `love bake --without U,.. [--with U,..] [-o OUT]` is the roster's bake: a left-out unit
is a `lazy` form in the cat, its verbs pinned as stubs that read its files off `/love` at their
first call, and a kept unit's needs stay kept. The Makefile's `carryfiles` are carried but not
baked: each is a `(cite 'verbs 'carry PATH)` row after the crew. At the close a forked child
reads them off `/love` and sends back what the read recorded -- the verbs each file enlists,
the modules it registers and the units it borrows from or cites -- and each is laid like a
left-out unit, its verbs stubs; the image keeps none of their code. A verb miss on such a unit's name raises it, and so does a
`borrow` or `cite` of one of its modules: so `love helm` runs from the source, kore's `markdown -t dvi` raises
caja, and `--with helm` bakes it in. A carried unit costs the artifact its source and a few
stubs, nothing more.
`love bake --pick` chooses the same flags on a checklist, each unit with its source and an
estimate of its baked bytes; turning one on takes what it needs along, and off, what needs it. A
bake starts from the egg, so its image is a function of the code and the roster alone, and the
roster rides the image: `love seed` on a configured binary rebuilds the default, bakes it again
with and without the units its image took against the default, and then holds it to the
fixpoint. `test_roster` holds all three.

`love bake PATH` writes a plain image file instead of touching a binary. `love wake PATH
prog.l args..` boots from a named image.

The build lays both states as two files — `out/love.raw` from the link, `out/love` from
`out/love.raw bake -o out/love -l out/.dist-cat.l`. They were one file and a `.love.baked` stamp
until `bake -o` existed: an in-place bake leaves make no second file to name.

**`love-image` says which one woke.** The wake strips the path from `argv`, so a session that
must key on the identity of the compiler it is running (mooncc's runtime cache) can ask no other
way; the value is the path, or `"<baked>"` for the binary's own section. It is pinned **only
when a session actually woke one** — absence is the answer for an egg boot, asked out of band
with `(member? 'love-image (names ()))`.

**Read it as `(ev 'love-image)`, never bare.** A baked consumer folds its bare globals at its
own compile, and the bakes all egg-boot, so a straight read wires that session's answer — a `0` —
into the image forever. The nom has to reach the lookup as *data*. `cmdline` and `argv` answer the
same law from the other side: a bake pins neither, so their bare reads cannot fold either.

The glaze bake is the corpus eval, not a split assert-free lib: `bake` evals the glaze
(emit.l+auto.l) before dumping, and the asserts' transient natives die in `gen_major`. emit.l's
self-test fixtures are local (they would otherwise leak as globals); what survives, `memo`'s
natives included, rides the image as code.

## the live bake

`(bake "x.image")` snapshots the RUNNING session to an image file, mid-eval — no quiescent point
required — and answers 1 | (); the session rides on. The woken book carries every global pinned
before the bake, so an app loaded warm (`love -l app -e '(bake "app.image")'`) never pays its
load again: the mooncc image takes `mooncc -c love.c` from ~3.7 s to ~2.4 s, the whole per-run
load tax.

Three seams make mid-eval dumping honest where the boot bake could assume purity:

- **The stack is ballast, not state.** The running continuation's objects get traced (they're
  live) and ride into the blob; the load side resets `sp` and re-establishes `ip` regardless, so
  they are wake-unreachable garbage swept at the woken session's first major. `image_save_`
  (the unguarded worker) does the dump; `image_save` keeps the empty-stack guard for the boot
  path, where a non-quiescent dump is a bug.
- **Live finalizer nodes forge into dead chains.** An open port's close (or a nat's unmap) is a
  raw three-word `fz` in the heap — no object header, so the blind walks (save's encode and
  load's decode) cannot stride it. The save walk recognizes the `g->fz` chain and overwrites each
  node's BLOB copy with a `(() . ())` chain of the same width; `fz` lives outside the serialized
  `v0..end` root window, so the woken session starts with no finalizables. The dump-time fds
  meant nothing in the new process anyway.
- **Natives ride.** A live native closure's cell names its code by the code rung, and the
  blob is bytes in the segment; the woken session runs it without a compile.

Smoke: test/host/bake.l (`test_hostnif`) round-trips a pinned marker through `bake` + `wake`
in a child process.

## the dump hash-conses

A chain's fields are immutable by convention, not by structure: `poke` writes whatever cell it is
handed, and c0 patches a cons in five places (`gen_wb_two`). Each of those patches a spine c0
consed during the compile running it — young, held by nobody — so no chain the bake can reach is
ever written, and two structurally equal ones are one value wearing two addresses. An image that
is mostly source AST holds a great many.
`img_hashcons` runs between the compaction and the encode — walk, merge, compact again — and the
crew image loses **35.0%** of its words (3,689,068 → 2,398,817), the wire **36.0%** (8,428 → 5,390
KB), the binary **24.2%** (12,517,064 → 9,483,528 B). The stream keeps the whole raw saving rather
than having been quietly paying for the redundancy already.

Resident size does not move by itself: the major pool is sized off the image with headroom, so a
smaller live set lands in the same pair. Wake first got SLOWER, 43.1 → 54.0 ms, and the decode is
not why — it roughly halves with the words. The woken session ran one major collection during boot
that the larger image did not, because `img_wake` seeded the nursery at `nw >> 1` while the pool
carried `nw >> 2` of slack, making `please`'s `major_free < g->len` true by construction. A
boot's allocation is a fixed cost and does not shrink with the live set, so the smaller nursery no
longer swallowed it. The slack now clears the seeded nursery (`nw + (nw >> 1)`, and a floor for
the small end), and the wake clears the remembered set it invalidates — a forced first major had
been supplying that clear as a side effect. Together the wake is 30.7 ms, peak RSS 37 MB, and the
boot's one collection is a minor rather than a major over 2.4M words.

`=` is structural already and the printer spells binders `d0 d1 …` either way, so `id?` is the one
witness: `(id? '(1 2) '(1 2))` written at two sites answers 1 after a bake where it answered 0.
emit.l's quote pool indexes by `id?` (`amemq`/`aposq`) on the ground that the interpreter's quote
answers the source node itself — still true, and the merge is over before the glaze compiles that
source, so pool and interpreter agree on the one surviving node.

Three things carry it:

- **Bottom-up, so the hash decides nothing.** Both children are canonical before their parent is
  looked up, so a candidate compares by POINTER on both fields and no collision can merge
  unequals. The walk rides an explicit stack — a long list is a deep chain, and the recursion that
  shape asks for is the one a dump cannot afford. A child still in progress is a cycle,
  unreachable for a chain, and leaves its ring unmerged rather than guessed at.
- **A string is opt-in.** The non-code thread aps are a closed roster (`image_extra_aps`), and of
  them only a cask's payload and a port's buffers are memcpy'd through in place; every other slot
  in the heap replaces a POINTER and never a byte. Those two pin their strings, and the stack pins
  what it is still filling. a byte-writable holder added to that roster has to be added there.
- **Roots are not rewritten.** A duplicate the stack still names simply survives — a few words, and
  a mid-eval bake's continuation keeps its values identical.

Threads merge too, one step after the chains. Many closures compile to cell-identical bodies —
the tiny accessors, and every source the chain merge just unified — and a thread's one
address-bearing word is its terminator, derived rather than content, so the compare skips it on
both sides and a duplicate maps word-for-word onto the first copy (a value points anywhere into a
span; the same offset lands in the one kept). Mutable carriers (tablet halves, casks, ports,
coins), partials, and a parked continuation (a yield word in the body) stay their own, and roots
are again left alone. The crew image drops 5,392 threads (26,000 words), the stream 73 KB, the
binary 10,543,584 → 10,474,512 B; two baked closures that compiled alike now answer `id?` 1, the
same bargain the chains already struck.

The pass is a pure function of the heap, which `test_bakerep` and `love seed`'s fixpoint both
hold it to.

## open

1. **A kernel-loadable image.** The codec is buffer-based and stdio-free, so it compiles into the
   freestanding kernel, and the kernel runs the generational collector bounded by `g->budget`,
   which the codec needs (it relocates into the major pool). What is left is that a host-dumped
   image will not load in the kernel: the stamp rejects a different binary (a different nif
   slice, a different `struct g`). Options: dump from the KERNEL binary
   (unexec — boot in qemu, serialize, emit the bytes over serial, `objcopy` into the kernel,
   RELINK with image.o placed LAST so .text/.rodata addresses do not shift — the kernel is
   non-PIE, so absolute pointers stay valid only if nothing moves); or a layout-stable shared TU.
   Resolves cold start on the MCU too.

2. **The image as a suspended computation.** The wake re-establishes `ip` from the top, so the
   running continuation rides in as wake-unreachable garbage and the program is named at wake
   instead. A `bake` taking a continuation would make that the k = top-level case and give the
   other one: warm up, capture, dump, resume where it left off on the next boot. Most of the
   machinery is here — `call-cc` (`lvm_callk`) snapshots the caller's stack into a heap THREAD, so
   a continuation is an ordinary serializable value; the root table walks `v0..end` generically,
   so a resume root is a new field and no codec change; and a parked `ip` already crosses as an
   index. The cost is the fd question from the other side: the save forges the `fz` chain dead
   because dump-time fds mean nothing in a NEW process, which a resumed one is not. That turns
   what a baked continuation may close over into a contract rather than an invariant — k = top
   being the case that holds nothing.

Relates: (the collector and the immortal region) (the bake's
codegen).
