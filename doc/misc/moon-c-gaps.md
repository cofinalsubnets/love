# moon-c-gaps — the C that mooncc refuses, and the C it gets wrong

A **living ledger** of mooncc's conformance gaps: what C it refuses, what it mishandles, and
where the root cause sits. Rows get deleted as they land — this is a status surface, not a
history.

Everything below was probed against `love mooncc` (the crew layer). The recipes are included — reproduce
rather than trust, and re-verify any `parse.l`/`gen.l` anchor before editing.

Probe recipe:

```sh
printf 'int m(void){ return 0; }\n' >> q.c
out/love mooncc \
  -c -t x64 -o /dev/null q.c
```

---

## is it a conforming implementation?

Not yet. mooncc answers `__STDC_VERSION__ 201112L`, and that claim is the thing to make true or
stop making.

C11 §4 asks two things of a *freestanding* implementation: accept every strictly conforming
program, and give a **diagnostic** for every violation of a syntax rule or constraint. All nine
freestanding headers ship. Atomics, threads, complex and VLAs may be absent when the matching
`__STDC_NO_*` macro says so (the predefine section below). **Hosted** conformance is a question
about the C library, not the compiler.

What stands between here and freestanding C11:

- **the diagnostic obligation** — the "accepted in silence" section below.
- **`_Atomic` on the targets with no byte exchange** (t16, mips, xtensa, avr), where
  `__STDC_NO_ATOMICS__` says so. Elsewhere it is carried out, the scalars
  and the structs of up to a word. One of 3, 5, 6 or 7 bytes is laid at the next power of two, clang's
  layout; gcc keeps its size.

---

## refused — a loud error

| construct | probe and message |
|---|---|
| `_Atomic` on a complex type, a vector, a `_BitInt` or past a word | `_Atomic on a complex type is not carried out`, `x64: no 16-byte _Atomic object`. An atomic struct as a parameter or a return refuses: clang passes it in memory, gcc as the plain struct. A member of an atomic struct refuses too (clang's error, gcc's warning). A read-modify-write the target has none of refuses by its builtin's name (`mips: no __atomic_fetch_add of a 1-byte object`) |
| a thread-local laid for a program, in a shared object | `mooncc -c x.c`, then `-shared x.o`: `the thread-local 'v' is reached as a program's own: compile it with -fpic`. A `-dynamic-linker` program reaches its own through the loader too, which is right and slower than need be |
| another compiler's initial-exec thread-local on arm, linked static | `link-reloc 107` (R_ARM_TLS_IE32): its got word has no place there |
| gcc's `-fPIC` a64 objects that take a global's address | `link-reloc 311` (R_AARCH64_ADR_GOT_PAGE): our link lays no got for it |
| a weak symbol's address in an a64 `-pie` program | mooncc keeps it as a word in `.text`, which the startup cannot write: where something defines the symbol the program faults before `main` |
| a weak symbol only the loader could find, on a64 | null in a `-dynamic-linker` program and a `-shared` object, where x64, rv64 and arm ask the loader. Silent, and for the same word in `.text` |
| arm C in a `-shared` link without `-fpic` | its addresses are words in `.text` the loader would have to write, which a loader may refuse. Silent: compile it with `-fpic` |
| `visibility("hidden")` in the object | read as a hint: the symbol is laid with default visibility, so a `-shared` object exports it. Silent. An asm's `.hidden` is carried |
| a weak attribute in a declaration of several names | `extern int a(int) __attribute__((weak)), b(int);` leaves both strong, and `extern int a[] __attribute__((weak)), b[];` makes both weak. Silent: one name to a declaration |
| `-S` for mips | `mooncc -t mips -S x.c` writes an empty file and exits 0 |
| `-S` read back past x64 and a64 | `int g; int f(void) { return g; }` through `-S` and `-c` on i386, rv64, rv32 or hosted t32: `no (gas-directive ".reloc") in file-scope asm`; the relocations print as numbers there |
| a VLA with an initializer | `int a[n] = {0};` — `parse error near ;`. C's own rule, not a gap |
| `_Pragma("pack(..)")` | stays in the stream and refuses at parse; `#pragma pack` is read (below) |
| `#include_next` | `invalid preprocessing directive #include_next` — refused rather than ignored, since ignoring it drops a header in silence |
| a UCN past `10FFFF` | `"\U00110000"` — a lex error, where gcc only warns |
| `__builtin_ffsll` on t32 | `t32: no __builtin_ffsll` |
| `<complex.h>`'s long double functions | `cabsl`..`catanhl` are declared only where long double is double: the t32 family, t16, mips and xtensa. `_Complex long double` itself, its arithmetic and `CMPLXL` are there everywhere but avr, held to clang by test_abi* and 455 |
| `<math.h>`'s long double functions | `sinl` and the rest are not declared, past `ldexpl`/`frexpl`. `<tgmath.h>` has no long double arm, so a long double argument refuses: `_Generic: no association takes long double` |
| `_Float16` on avr | `_Float16 on avr`. Everywhere else it is binary16, its arithmetic a float's rounded once where it is stored, cast, passed or returned, as clang's, held to clang by test_abi* and 456; on mips, xtensa and wasm, where clang has none, it rides as a float does |
| `__bf16` on avr | `__bf16 on avr`. Everywhere else it is bfloat16, a single's top half, its arithmetic a float's as `_Float16`'s is, held to clang by test_abi* and 457; on a64 a struct of them is an HFA, as AAPCS64 and clang have it, where gcc passes it in the integer registers; on t16, mips, xtensa and wasm, where clang has none, it rides as a `_Float16` does |
| complex arithmetic in a static initializer, past finite parts | `+ - * /` fold as the run time computes them, bit for bit. Over a part not finite, by a zero divisor, to an overflow, or in x87's or binary128's long double: `cannot lay the initializer of 'z'`. A plain `CMPLX(INFINITY, NAN)` lays |
| a gnu vector by value on i386, i386m16, mips, t16, t32, t32sp and t32a | `TGT: no (vector TGT)`, at a call or a definition taking or answering one, a struct holding one too. there it still computes in memory. x64, a64, rv64 and rv32 lay clang's convention, held by test_abi* and 459: x64's one-double vector and its 32- and 64-byte ones answer in xmm registers, a64's are HVA bases and its short integer vectors answer widened in v0. xtensa, avr and wasm lay one as a struct, their conventions ours |
| `va_arg` of a 16-byte vector on x64 | `x64: no va_arg of this type`: the save area keeps an xmm's low half alone |
| `++`/`--` on a vector, gcc's `__builtin_shuffle` | `++ or -- on a vector`, as clang refuses it; `x64: no __builtin_shuffle`, gcc's runtime-mask shuffle; clang's `__builtin_shufflevector` (constant indices) and `__builtin_convertvector` are |
| `_BitInt(N)` past 128 bits, and past 64 on i386, i386m16, rv32, mips and t16 | `_BitInt of bit sizes greater than 128 not supported on TGT` (64 where mooncc has no `__int128`). up to 64 it lays in the narrowest standard integer that holds it, past it in an `__int128` at clang's alignment (a64's 16, the rest 8), brought back to its width after an operation, a conversion and, where clang's caller leaves the bits above (a64, mips, 33 to 64 bits on i386 and arm), a parameter's entry and a call's answer; on x64 and arm one crosses a call as a struct of two words, as clang passes it. C23's conversions by width, no promotion; `wb`/`uwb` literals, `BITINT_MAXWIDTH` 128. held to clang by test_abi* and 466, 467. clang lays up to 8388608 on x64, i386 and riscv, 128 elsewhere |
| a `_BitInt` past 64 bits in an x64 ms_abi function or a call of one | `x64: no (expr msbitint)` |
| a floating conversion of a `_BitInt` past 64 bits on arm | `t32a: no (cast double i128)`, as of an `__int128` there |
| `_BitInt` on avr and xtensa | `_BitInt is not supported on TGT`, as clang |
| a block `extern` naming a block static by its asm label | `static int n __asm__("cn");` in one function, `extern int s __asm__("cn");` in another: `undefined reference to 'cn'` at the link, where gcc resolves it in the unit. A label renames only the symbol, so the extern stays a reference of its own, and the static's symbol is local. A file-scope object reached this way links |
| a struct aligned past 8 by value on xtensa and avr | `__attribute__((aligned(16)))` or wider as an argument or by `va_arg`: `no function of this signature`. Their ABIs are ours to set. Every other target takes any alignment, held to gcc and clang by test_abi* and 446/447 |

### the directives

`#pragma`, `#ident`, `#sccs`, `#assert`, `#unassert`, a bare `#` and gcc `-E`'s `# 42 "f.c"`
marker pass and do nothing, except:

- **`#pragma pack`** — `()`, `(N)`, `(push[, N])`, `(pop)`, N one of 1 2 4 8 16 — caps member
  alignment for the structs laid while it stands; another operand refuses (`#pragma pack(3) is
  not one mooncc reads`).
- **`#pragma once`** reads a header once per TU by its resolved path.
- **`#pragma push_macro("X")` / `pop_macro("X")`** save and restore a definition, gcc's way.
- **`#warning`** says its text and continues.

Every other directive refuses (`invalid preprocessing directive #cmakedefine`), so an
unconfigured template header cannot compile clean.

---

## the predefine surface

`moon.l`'s `stddefs` lays gcc's `<stdint>`/`<limits>`/`<float.h>` family per target, each value
gcc's own spelling there (test/cc/123-predef.c). `__GNUC__` is 8.1.0 beside `__mooncc__` on every
target. Per target:

| target | `__CHAR_UNSIGNED__` | `__SIZEOF_INT128__` | `__LDBL_MANT_DIG__` | `__STDC_NO_COMPLEX__` |
|---|:-:|:-:|:-:|:-:|
| x64 | — | ✓ | 64 | — |
| a64 | ✓ | ✓ | 113 | — |
| rv64 | ✓ | ✓ | 113 | — |
| t32 | ✓ | — | 53 | — |
| t32sp | ✓ | — | 53 | — |
| t16 | ✓ | — | 53 | — |
| i386 | — | — | 64 | — |
| wasm | — | ✓ | 113 | — |
| avr | — | — | 53 | ✓ |

`__CHAR_UNSIGNED__` tracks the char mooncc lays (`(char)200 < 0` is 0 on a64 and rv64, 1 on x64);
`-funsigned-char`/`-fsigned-char` override it. `__STDC_NO_THREADS__` is
defined where the target starts no thread (there a `_Thread_local` is one plain object),
`__STDC_UTF_16__`/`__STDC_UTF_32__` everywhere, `__STDC_NO_ATOMICS__` where a byte has no
atomic read-modify-write. `__STDC_NO_COMPLEX__` is avr's alone,
where `_Complex` refuses, and `__STDC_NO_VLA__` is nowhere: test/gate/moon.sh holds each to what
compiles.

Absent: the `__FLT16/32/64/128*` families, decimal floats, and
`__OPTIMIZE__` at any `-O`.

---

## the `_Static_assert` quirks

- `cfold` folds floats exactly in their own IEEE formats (lex.l's `fwop`: binary32, binary64,
  x87, binary128; avr's double a binary32), a narrow literal's bytes, `strlen` of a literal and a
  decided `&&`/`||` side. A literal or a conversion past range is an infinity, as gcc reads it; an
  operation's overflow or a division by zero is no constant. An assertion over an object, a call,
  an assignment, a comma or an unfolded read refuses ("not constant"). Against gcc it differs in
  folding a literal's bytes (clang does too) and in refusing `&arr[1] != 0` (an array and a
  pointer look alike to the parse).
- the ternary folds the **selected arm only**, so `int a[1 ? 4 : x]` is accepted where gcc calls
  it variably modified. Folding both arms would be unsound here: the divide guard answers "not
  constant", so `_Static_assert(1 ? 0 : 1/0, ..)` would be let by. It refuses today, as it should.

---

## accepted, and WRONG — the rows that cost a right answer

Everything here compiles clean and hands back a value gcc does not.

- **a `_Bool` parameter past the 6th** binds to the caller's stack slot with no arrival
  conversion: a raw 3 reads back 3. gcc's callee does the same, trusting the ABI, so this only
  bites a caller that breaks it. A `_Bool` named before `...` converts.

gcc's own readings, where clang answers as moon does: a bit-field wider than int computes in its
own width (`unsigned long long b:40`, so `x.b << 32` wraps at 40 bits); gcc's builtin `llabs`
stands over a program's own definition of it.

---

## accepted in SILENCE — the constraints that get no diagnostic

None known. A function redeclared keeps a compatible prototype, as gcc has it ("conflicting
types for 'f'"). A musttail is held to clang's rule: a call into the caller's prototype, neither side variadic.

Accepted where gcc refuses, and harmless: a mixed-prefix concatenation `u"a" U"b"` takes the
first prefix; a `_Generic` row with a top-level qualifier (`int * const:`) is kept and never
selected. An asm label on an automatic is ignored, as gcc and clang ignore it, where they warn: mooncc has no warnings.

---

## a slow compile

None known. A range designator, a local aggregate's initializer and a struct copy are each
linear in their size; a zeroing or a copy past 16 words is a loop, four chunks a turn. A tower
of casts, integer or float, constant or not, folds and lowers each level once.

---

## target asymmetries

Seven columns: **x64, a64, rv64, t32, t32sp, t16, t32a** — t32a is t32's code hosted on linux
(`-t t32 -os linux`, armv7-a and up). Everything here is a loud refusal, never silent.

| lane | x64 | a64 | rv64 | t32 | t32sp | t16 | t32a |
|---|:-:|:-:|:-:|:-:|:-:|:-:|:-:|
| `__int128` | ✓ | ✓ | ✓ | rt.c | rt.c | — | rt.c |
| `_Complex` arithmetic | ✓ | ✓ | ✓ | ✓ | rt.c | rt.c | ✓ |
| variable-length array | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| by-value composite arg, ≤16B, registers free | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| by-value composite arg, MEMORY class | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| composite passed at a variadic call site | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| composite NAMED in a variadic parameter list | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| va_arg of a composite, ≤16B all-int | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| composite return, 16B all-int | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| composite return, MEMORY class | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| `__builtin_bswap64` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| `__sync` spin-lock pair | ✓ | ✓ | ✓ | ✓ | ✓ | — | ✓ |
| signed 64-bit `/` and `%` | ✓ | ✓ | ✓ | rt.c | rt.c | rt.c | rt.c |
| 64-bit `*` and shifts | ✓ | ✓ | ✓ | ✓ | ✓ | rt.c | ✓ |
| `double`/`float` arithmetic | ✓ | ✓ | ✓ | ✓ | rt.c | rt.c | ✓ |

**The table is generated: `src/tools/moon-parity.sh table` prints it, `check` fails when this doc
and the compiler drift, and `why` prints each refusal's cause.** Regenerate it rather than
editing a cell. A ✓ means the lane compiles (`-c`, symbols read), not that it is right; only
x64, a64 and rv64 have running gates behind them.

`rt.c` means the object calls into `src/apps/moon/lib/rt.c`, the tree's compiler runtime: a
link-time dependency, invisible to a compile. t16 (v6-M) has no UMULL, no long shifts and no
FPU, so its 64-bit `*`/shifts/divide and all float arithmetic call `__aeabi_*`. t32sp has an
SP-only FPU (the Playdate's STM32F746), so `float` rides the hardware and `double` softens.
`__int128` on t32's family calls `__moon_m128`/`__moon_dv128`/`__moon_rm128` for its product
and divide; t16 refuses the type (`no function of this signature`), as gcc does.

Refusals beside the table:

- **the `__sync` pair on t16**: `no __sync_lock_test_and_set of a 4-byte object` — v6-M has no
  LDREX/STREX.
- **a 1- or 2-byte atomic read-modify-write on mips, and every one on t16**: `no
  __atomic_test_and_set of a 1-byte object`. ll/sc are word-wide; riscv, whose lr/sc are too, lays
  a loop on the aligned word.
- **`--emit-relocs` on plain t32** (its `la` is a MOVW/MOVT pair no loader can slide) and on a
  64-bit seat (which carries its own table under `-pie`): the driver refuses before the link.
  t16 and t32sp take it.
- **`__builtin_frame_address` above level 0** refuses on rv64 and wasm (unverified here).
- **a packed member at an odd address on t16** faults: v6-M has no unaligned `ldrh`/`ldr`
  (unverified here; it needs the hardware).

**Parse-side and gen-side type twins drift silently.** `tsz`/`talign` (parse) and `(wsize g)`
(gen) are kept in step by hand. The promotion/conversion law is one spelling, `pprom`/`puac`
(parse.l); a new parse-side type computation should go through that door, not grow a ladder.

---

## asm goto

`asm [volatile] goto ("..." : outs : ins : clobbers : labels)` runs on x64, a64 and rv64,
outputs included (test/cc/173-asmgoto.c). Refused: **a callee-saved clobber beside a label**
(`an asm goto with a callee-saved clobber`) — its pop would sit a frame off the fall-through.

---

## GNU C 8.1 — the claim, and what it owes

mooncc predefines `__GNUC__ 8`, `__GNUC_MINOR__ 1`, `__GNUC_PATCHLEVEL__ 0` beside `__mooncc__`:
kbuild refuses gcc before 8.1, and a source asking which compiler asks `__mooncc__` first. The
claim is a promise, so each GNU C 8.1 extension is carried or refuses by name, never skipped where
the skip changes the code (test/cc/229-labelvalue.c, 230-gnuc.c, the refusals in
test/gate/moon.sh).

Attributes, by `gnuattrs` in cpp.l:

- **refused by name** (`__attribute__((X)) is not carried out`): ifunc weakref naked
  interrupt pcs scalar_storage_order target_clones symver.
- **`mode(TI)`** refuses on the 32-bit targets, as gcc cannot lay it there; a mode gcc has and
  mooncc does not lay (TF, vector modes), and a mode on a pointer, array, function or
  several-declarator declaration, refuse by name.
- **`ms_abi`** is carried on x64 and let by elsewhere, as gcc does.
- **`__has_attribute`** answers 1 for what is carried or skipped exactly (constructor, ms_abi,
  pure, stdcall, ...) and 0 for the refused and the unknown.

gcc's library builtins (builtins.def, gcc 14) are carried: a `__builtin_X` that gcc may expand
calls X, declared as gcc has it where nothing else declares it, so one whose function moonlibc
lacks (`sinl`, the `__*_chk` family, `j0`) stops at the link. The classifying ones lay no call:
`isinf` inline, `isnan`, `signbit`, `finite` and their typed forms through `__fpclassify` and
`__signbit`. The decimal-float rows (`fabsd32`..) refuse with the types.

gcc's generic `__atomic_load`, `_store`, `_exchange` and `_compare_exchange` take their values by
address: each is its `_n` form over the object read as the unsigned of its size, so a float, a
pointer or a small struct goes through as gcc's does where the size is 1, 2, 4 or 8 and the
alignment covers it.

gcc's own small builtins lay as C: the typed overflow and carry ones (`saddl_overflow`, `addc`),
`clrsb`, the `imax` and type-generic bit counts (`clzg`, `popcountg`..), `classify_type` (an enum
expression answers an int's 1, as gcc's; gcc's type-name form, 3 for an enum, is not read), `fpclassify`, `isfinite`, `isnormal`, `isinf_sign`, the C99
comparisons, the infinities, the rounding conversions (`iceil`, `lfloor`..), `powi` (through
`pow`, which rounds once where gcc's repeated product may not), `cexpi`,
`expect_with_probability`, `speculation_safe_value`, `bswap128` and `FUNCTION`. Refused by
name: `nans` and `issignaling` (no signalling NaN), `FILE` and `LINE`, `clear_padding`,
`setjmp`/`longjmp`, `apply`, `return`, `stack_address`, and the unwinder's (`eh_return`,
`dwarf_cfa`, `unwind_init`..).

gcc's spellings: `__complex__` and `__complex` for `_Complex`, an integer's imaginary suffix (`2i`,
a complex double as a float's is), the obsolete `name: v` designator, and complex `==` and `!=`
part by part. A complex `+` or `-` of two literals folds to one, and a complex declarator's real
or other-complex initializer converts, so `static __complex__ double z = 1 + 2i` lays.

Owed, each refusing loudly today:

| construct | message |
|---|---|
| a generic `__atomic_load`, `_store`, `_exchange`, `_compare_exchange` of an object not 1, 2, 4 or 8 bytes aligned to its size (gcc calls libatomic) | `__atomic_load is not carried out (its _n form is)` |
| nested functions | `parse error near {` |

---

## linux

6.19.14's x64 and a64 defconfig build with mooncc, holo and love ld (`test_hearts`,
`test_hearts_x64`, both heavy). hearts' kcc reaches clang only under `HEARTS_KCC_CLANG`, so a
unit mooncc refuses stops the build by name. A `.S` is preprocessed a block at a time and goes
straight to gas-top.

Still open, each probed:

- **an asm immediate input that is not a constant**: `asm("# %0" :: "i"(x))` over a param refuses
  (`an asm immediate input that is not a constant`); one made constant by an always_inline
  call compiles.
- **AVX-512 in asm text**: masks (`%zmm3{%k1}`), broadcast (`{1to16}`) and `%zmm16` and up refuse
  as `x64: no (asm as-badreg)`.
- **`-fstack-protector` on rv64 and t32**: `rv64: no -fstack-protector` — the canary has no cell
  there.
- **`-mbranch-protection=standard`** (and `+leaf`, `+b-key`, `+pc`) refuse by name; `none`, `bti`,
  `pac-ret` and `pac-ret+bti` are laid.
- **a64 flags**: `-mlittle-endian` (`does not honour it`), `-Wa,-march=..` (usage), and
  `-mcmodel=small` (`a64: no -mcmodel=small`; tiny is taken).
- **`-mcmodel=large` on x64** refuses by name: x64's code is rip-relative within 2GB, small
  and kernel.
- **`__builtin_constant_p` after inlining misses a string's element**: `seq_puts(m, "x")`'s
  `__builtin_constant_p(*s)` arm calls `__seq_puts` where gcc -O2 takes `seq_putc`.
- **`__OPTIMIZE__` is undefined at `-O2`**, so a header's optimised lane (and its
  compile-time asserts) is not taken.
- **`memcmp` and `strlen` are not expanded**: at `-O2`, `memcmp(a, b, 4)` and `strlen("hello")`
  stay calls where gcc and clang fold or expand them; `memset(p, 0, 16)` is inlined.

Unverified, from earlier census runs and not re-probed:

- realmode's `-m16` `lcallw $0xc000,$3`, refused by name as gcc's own x64 as refuses it.
- holo keeps a `jmp` long where clang shortens one ahead of a `.fill` padding to `.`, and lays
  `%al` immediates in the long form.
- the driver refusing `-o` past a second input.
- the thumb census units: a `.S` extable macro's `\insn`, `linux/skbuff.h`, an undeclared `branch`.

---

## external corpora

**c-testsuite is wired**: `test_cts`, `test_cts_a64`, `test_cts_rv64` and `test_cts_wasm` over
`test/gate/cts.sh` (doc/misc/moon.md), 220 programs held to the output they ship. Its roster is
refusals only, each with a cause; `roster_wrong` stays in the gate, empty, so a wrong answer
stays loud. The current counts are not re-verified here: re-read the roster when the corpus is
in hand, since a rostered line goes stale in silence.

**gcc.c-torture/execute** (gcc-14.2.0, 1656 files at its top level) is being wired. Its first
x64 census: 1064 pass, 454 refuse where gcc builds (about 330 of them gcc's library builtins,
`__builtin_abort` and its kin, not yet forwarded to their libc names; 33 vector types; 23 nested
functions), 14 answered wrong. Of the 14, the moon defects are fixed; the rest are gcc's own
readings above and undefined behaviour (an uninitialized read, a program's own `llabs`); the
one an enum's identity answered wrong is closed, the census not re-run here.

A second x64 census, the builtins carried: 1424 pass, 99 refuse where gcc builds (33 vector
types, a census before they landed; 23 nested functions; 6 a variably modified struct member; 5
`__builtin_longjmp`; 5 `scalar_storage_order`; 4 a program's own `bool`, `true` or `false`, which
moon's gnu dialect predefines), 9 answered wrong: two moon defects since fixed (`__builtin_expect`'s
hint's effects, an overflow builtin into a 128-bit result), the rest among the first census's.

The rest are recommendations:
- **csmith** — random programs for differential testing against gcc/clang. Not installed.
- the commercial suites (Plum Hall, Perennial ACVS, SuperTest) are not obtainable.

Nearer real-world targets: busybox, sqlite, lua, zlib, musl.
