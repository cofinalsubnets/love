#!/bin/sh
# test/gate/moon.sh -- mooncc's gate: the laws (test/law/moon.l) anywhere, and on x86-64
# an end-to-end battery with gcc as a second opinion, not an oracle of truth.
# not set -e: the checks capture $? for their own messages.
# usage: moon.sh OUTDIR LOVE LOVE0
. test/gate/skip.sh
. test/gate/cclib.sh
set -u

ho=$1
m=$2
love0=$3

name=test_moon
# the bootstrap compiler: love0 waking mooncc0.image
moon0() { "$love0" wake out/mooncc0.image mooncc "$@"; }

# -- the laws
echo "CC src/apps/moon/{lex,cpp,parse,cgram,gen,val,ra,nm,lo}.l test/law/{moonlo,moon}.l"
out=$ho/.test_moon.out
{ echo "(borrow 'holo)"
  cat test/00-init.l src/apps/kore/text.l src/apps/kore/u.l   # the kore floors register module 'kore
  echo "(borrow 'kore)"                    # ..ambient: holo/text.l and law.l read `lines` bare
  cat src/apps/moon/floor.l src/apps/moon/ctab.l src/apps/moon/lex.l src/apps/moon/cpp.l src/apps/moon/parse.l \
      src/apps/moon/cgram.l src/holo/text.l src/holo/dialect.l src/holo/gas.l src/apps/moon/val.l src/apps/moon/gen.l \
      src/apps/moon/ra.l src/apps/moon/nm.l src/apps/moon/lo.l
  echo "(borrow 'moon)"                    # the cat re-laid module 'moon; law.l reads it bare
  cat test/law/moonlo.l test/law/moon.l
} | "$m" > "$out" 2>&1
r=$?
cat "$out"
[ $r -eq 0 ] && grep -q "test/law/moon:" "$out" || fail "cc laws (exit $r)"

# -- the template parser, under love0
# text.l reaches its combinators through a bare `post` each lane binds; a wrong binding
# fails every template in silence, and the laws never walk love0's lane
echo "CC src/holo/text.l (love0 lane)"
"$love0" -l src/holo/text.l -e '(? (two? ((cite (name "holo") (name "asm-text")) "li r0, 60")) (quit 0) (quit 1))' </dev/null \
  || fail "asm-text under love0 -- is bare \`post\` the module accessor there?"

# -- the pipeline's stage types
# gen.l typed against stage.l's sig table: one composition order, a clash names its seam
"$m" src/apps/moon/stage.l || fail "moon-stage (the ;; moon-stage line names the seam)"

arch=$(uname -m)
if [ "$arch" != x64 ] && [ "$arch" != x86_64 ]; then
  gate_skip "mooncc: cc (laws only -- x64 e2e skipped on $arch) ok"
fi

cc_g=$(command -v gcc || command -v cc)

# -- the battery
printf 'int main() { return 42; }\n' > "$ho/.cc1.c"
# the guard and the fail -fstack-protector-all's runs link (moonlibc lays neither)
printf 'unsigned long __stack_chk_guard = 0x5a5aa5a5deadbeefUL;\nvoid __stack_chk_fail(void) { __builtin_trap(); }\n' > "$ho/.sspg.c"
moonrun -c -o "$ho/.sspg.o" "$ho/.sspg.c" > /dev/null 2>&1 || fail "mooncc: the stack guard object"
for f in test/cc/*.c; do
  moonrun "$f" "$ho/.ccb" > /dev/null 2>&1 || fail "mooncc compile $f"
  "$ho/.ccb"; a=$?
  $cc_g -O0 -o "$ho/.ccbg" "$f" && "$ho/.ccbg"; b=$?
  [ $a -eq $b ] || fail "mooncc battery $f (ours $a gcc $b)"
  moonrun -Os -o "$ho/.ccb" "$f" > /dev/null 2>&1 || fail "mooncc -Os compile $f"
  "$ho/.ccb"; c=$?
  [ $a -eq $c ] || fail "mooncc battery $f -Os (ours $c, plain $a)"
  # ..and again with the hardening flags, which change no answer
  moonrun -fcf-protection=full -ftrivial-auto-var-init=zero -fstack-protector-all -o "$ho/.ccb" "$f" "$ho/.sspg.o" > /dev/null 2>&1 ||
    fail "mooncc -fcf-protection -ftrivial-auto-var-init -fstack-protector-all compile $f"
  "$ho/.ccb"; c=$?
  [ $a -eq $c ] || fail "mooncc battery $f hardened (ours $c, unhardened $a)"
done

# -g lays line tables: each statement's line at its code, a body with a prologue its `{` at the
# entry, an arm laid out of line its statement's, an inlined copy its function's `{`; -g0 lays
# none, and the code is the same either way
printf 'int sq(int x) {\n  int y = x * x;\n  return y + 1;\n}\nlong q(int a) { if (a)\n    return sq(a);\n  return a; }\n' > "$ho/.dwl.c"
moonrun -g -c "$ho/.dwl.c" -o "$ho/.dwl.o" || fail "mooncc -g"
[ "$(readelf -W --debug-dump=decodedline "$ho/.dwl.o" | awk '$1 ~ /\.dwl\.c$/ {print $2}' | tr '\n' ' ')" = "2 3 5 5 7 1 - " ] ||
  fail "-g's line rows are not each statement's, at its code"
moonrun -g0 -c "$ho/.dwl.c" -o "$ho/.dwl0.o" || fail "mooncc -g0"
readelf -SW "$ho/.dwl0.o" | grep -q debug_ && fail "-g0 laid debug sections"
[ "$(readelf -x .text "$ho/.dwl.o")" = "$(readelf -x .text "$ho/.dwl0.o")" ] || fail "-g changed the code"

# stdlib.h lays alloca, as glibc's default features do (kbuild's genksyms leans on it)
printf '#include <stdlib.h>\n#include <string.h>\nint main(void){ char *p = alloca(64); memset(p, 5, 64); return p[63] - 5; }\n' > "$ho/.sal.c"
moonrun "$ho/.sal.c" "$ho/.sal" && "$ho/.sal" || fail "mooncc: stdlib.h alone gives no alloca"

# kernel objects: -mno-sse keeps a variadic's prologue off the xmm file, a data symbol
# carries its size, a file-scope static is a local one, a block static keeps its section
printf '#include <stdarg.h>\nint f(int n, ...){ va_list a; va_start(a, n); int r = va_arg(a, int); va_end(a); return r + n; }\n' > "$ho/.vns.c"
moonrun -mno-sse -c "$ho/.vns.c" -o "$ho/.vns.o" || fail "mooncc -mno-sse refused a variadic function"
# a name spelled like a float register is no float code
printf 'int f815x(int a){ return a + 1; }\nint g(int a){ return f815x(a); }\n' > "$ho/.fnm.c"
moonrun -mno-sse -c "$ho/.fnm.c" -o "$ho/.fnm.o" || fail "mooncc -mno-sse took a function named f815x for float code"
# a float constant made an integer is no float code: a cast, an initializer, an argument, a
# local set once from a constant (test/cc/419-floatconst.c checks the values)
printf 'unsigned long mul(unsigned long, unsigned, unsigned);\nint a(int r){ if (r < 0) return -41.25 * 4; return r + (int)(41.25 * 4); }\nunsigned b(unsigned d){ unsigned c = 27e6; return c / d; }\nunsigned long m(unsigned long x){ return mul(x, 3, 1e6); }\nstruct c { unsigned short r, g; };\nvoid h(struct c *o, int k){ unsigned v = 0x3ff; o->r = v; if (k) o->g = v * 0.5; else o->g = 0.22 * v; }\n' > "$ho/.fck.c"
moonrun -O2 -mno-sse -mno-sse2 -mno-80387 -c "$ho/.fck.c" -o "$ho/.fck.o" || fail "mooncc -mno-sse took a folded float constant for float code"
# -msse after -mno-sse asks the sse file back, as the kernel's float units do; x87 off leaves x64's float
printf 'double d(double a){ return a * 2; }\n' > "$ho/.fms.c"
moonrun -mno-sse -mno-sse2 -mno-80387 -msse -msse2 -c "$ho/.fms.c" -o "$ho/.fms.o" || fail "mooncc refused float under -mno-sse .. -msse -msse2"
moonrun -mno-80387 -c "$ho/.fms.c" -o "$ho/.fms.o" || fail "mooncc refused x64 float under -mno-80387 alone"
moonrun -mno-sse -c "$ho/.fms.c" -o "$ho/.fms.o" 2>/dev/null && fail "mooncc took float code under -mno-sse"
moonrun -mno-sse2 -msse -c "$ho/.fms.c" -o "$ho/.fms.o" 2>/dev/null && fail "mooncc took double code under -msse with -mno-sse2"
printf 'struct t { int a, b, c; };\nstatic const struct t tab[] = {{1,2,3},{4,5,6},{7,8,9}};\nextern __typeof__(tab) tab_alias __attribute__((alias("tab")));\nint big[7] = {1};\nvoid push(void){ static int q __attribute__((section(".init.data"))) = 3; q++; }\n' > "$ho/.dsz.c"
moonrun -c "$ho/.dsz.c" -o "$ho/.dsz.o" || fail "mooncc: a sized data object"
[ "$(readelf -sW "$ho/.dsz.o" | awk '$8 == "tab_alias" {print $3}')" = 36 ] || fail "a data alias's symbol does not carry its table's 36 bytes"
[ "$(readelf -sW "$ho/.dsz.o" | awk '$8 == "big" {print $3}')" = 28 ] || fail "int big[7]'s symbol does not carry its 28 bytes"
[ "$(readelf -sW "$ho/.dsz.o" | awk '$8 == "tab" {print $3, $4, $5}')" = "36 OBJECT LOCAL" ] || fail "a file-scope static is not a local object symbol of its 36 bytes (modpost reads a table's name)"
readelf -SW "$ho/.dsz.o" | grep -q '\.init\.data' || fail "a block static lost its section"
# a static alias lays no bytes of its own (MODULE_DEVICE_TABLE's), and an initializer of zeros
# rides .bss as gcc and clang lay it; a const one stays in .rodata
printf 'struct od { char n[32]; long d; };\nstatic const struct od tbl[] = {{"a", 1}, {""}};\nstatic __typeof__(tbl) mdt __attribute__((used, alias("tbl")));\nstatic int z0 = 0;\nlong za[4] = {0};\nint nz = 3;\nstatic const int cz = 0;\nint *f(int i){ static int loc = 0; return i ? &loc : i > 1 ? (int *)&cz : (int *)tbl + z0; }\n' > "$ho/.zbs.c"
moonrun -c "$ho/.zbs.c" -o "$ho/.zbs.o" || fail "mooncc: a static alias and zero initializers"
[ "$(readelf -SW "$ho/.zbs.o" | sed -E 's/.*\] +//' | awk '$1 == ".bss" {print $5}')" = 000030 ] || fail "a static alias laid bytes of its own, or a zero initializer left .bss"
[ "$(readelf -sW "$ho/.zbs.o" | awk '$8 == "mdt" {print $3}')" = 80 ] || fail "a static alias's symbol does not carry its table's 80 bytes"
[ "$(readelf -sW "$ho/.zbs.o" | awk '$8 == "nz" || $8 == "za" {print $8, $7}' | sort | tr '\n' ' ')" = "nz 3 za 4 " ] || fail "int nz = 3 left .data, or long za[4] = {0} is not in .bss"
# an empty object takes a byte: lockdep's keys, one per site, never share an address
printf 'struct e {};\nvoid reg(struct e *);\nstatic struct e fk;\nvoid f(void){ static struct e k; reg(&k); reg(&fk); }\n' > "$ho/.emp.c"
moonrun -c "$ho/.emp.c" -o "$ho/.emp.o" || fail "mooncc: empty objects"
[ "$(readelf -sW "$ho/.emp.o" | awk '$8 == "fk" {print $3}')" = 1 ] || fail "an empty static took no byte"
[ "$(readelf -SW "$ho/.emp.o" | sed -E 's/.*\] +//' | awk '$1 == ".bss" {print $5}')" = 000010 ] || fail "two empty statics share an address"
# an attribute's word counts only inside __attribute__((..)): a parameter named used keeps an
# unused gnu_inline static off the object, one named weak keeps its function strong
printf 'static inline __attribute__((gnu_inline)) void set_a(int *s, int used){ *s = used; }\nvoid w(int weak){ (void)weak; }\n' > "$ho/.hdw.c"
moonrun -c "$ho/.hdw.c" -o "$ho/.hdw.o" || fail "mooncc: parameters named for attributes"
[ "$(readelf -sW "$ho/.hdw.o" | awk '$8 == "set_a" || $8 == "w" {print $8, $5}' | sort | tr '\n' ' ')" = "w GLOBAL " ] || fail "a parameter named used laid an unused static, or one named weak made its function weak"
# a function's symbol carries its code's bytes, its next one's pad excluded (objtool walks a
# function by them); gas's .size f, .-f the same, and the end label stays out of the symtab
printf 'static int s(int a){ return a * 3 + 1; }\nint f(int a){ return s(a) + s(a + 1); }\n__attribute__((aligned(64))) int g(void){ return 2; }\n' > "$ho/.fsz.c"
moonrun -fno-inline -c "$ho/.fsz.c" -o "$ho/.fsz.o" || fail "mooncc: sized functions"
[ "$(readelf -sW "$ho/.fsz.o" | awk '$4 == "FUNC" && $3 > 0' | wc -l)" = 3 ] || fail "a function's symbol does not carry its code's size"
set -- $(readelf -sW "$ho/.fsz.o" | awk '$8 == "f" || $8 == "g" {print $2, $3}' | sort)
[ $((0x$1 + $2)) -lt $((0x$3)) ] || fail "a function's size runs into the next one's pad"
printf '.text\n.globl h\n.type h, @function\nh:\n nop\n ret\n.size h, .-h\n.p2align 4\nk:\n ret\n.size k, . - k\n.globl m\nm:\n pause\n ret\n.type m STT_FUNC ; .set .L__sym_size_m, .-m ; .size m, .L__sym_size_m\n' > "$ho/.fsz.S"
moonrun -c "$ho/.fsz.S" -o "$ho/.fszs.o" || fail "mooncc: an asm .size"
[ "$(readelf -sW "$ho/.fszs.o" | awk '$8 == "h" || $8 == "k" || $8 == "m" {print $8, $3, $4}' | sort | tr '\n' ' ')" = "h 2 FUNC k 1 NOTYPE m 3 FUNC " ] || fail "gas's .size f, .-f (or the kernel's SYM_END) does not size f, or .type is not its type"
# an alias is its function's type and size
printf 'int f(int a){ return a + 1; }\nextern int fa(int) __attribute__((alias("f")));\n' > "$ho/.fal.c"
moonrun -c "$ho/.fal.c" -o "$ho/.fal.o" || fail "mooncc: a function alias"
[ "$(readelf -sW "$ho/.fal.o" | awk '$8 == "f" || $8 == "fa" {print $3, $4}' | sort -u | wc -l)" = 1 ] || fail "an alias does not carry its function's type and size"
readelf -sW "$ho/.fszs.o" | grep -q ' end$' && fail "a function's end label reached the symtab"
# an asm's relocs and symbols as gas lays them: a branch to a global keeps its reloc (plt32), an
# address-of is pc32, a named fill is that byte, a same-section reach resolves, a data label
# is notype size 0 unless .type names it, a .globl constant is absolute
printf '.text\n.globl g\ng:\n ret\n.globl f\nf:\n call g\n jmp g\n jne g\n lea g(%%rip), %%rax\n ret\n.section .text.pad,"ax"\n ret\n.balign 8, 0x90\n.section .rodata\n.Lt:\n .long 1\nt2:\n .long .Lt - .\n.type tobj, @object\ntobj:\n .long 7\n.size tobj, .-tobj\n.globl dlab\ndlab:\n .long 9\n.globl zabs\nzabs = 0x1234\n' > "$ho/.grl.S"
moonrun -c "$ho/.grl.S" -o "$ho/.grl.o" || fail "mooncc: an asm's relocs"
[ "$(readelf -rW "$ho/.grl.o" | awk '/R_X86/ {print $3, $5}' | tr '\n' ' ')" = "R_X86_64_PLT32 g R_X86_64_PLT32 g R_X86_64_PLT32 g R_X86_64_PC32 g " ] || fail "a branch to a global is not plt32 through its reloc, or an address-of is not pc32"
readelf -x .text.pad "$ho/.grl.o" | grep -q 'c3909090 90909090' || fail ".balign 8, 0x90 is not filled with its byte"
readelf -SW "$ho/.grl.o" | grep -q 'rela.rodata' && fail "a reach inside .rodata kept a reloc"
printf '.text\nf:\n jz 1f\n jmp 2f\n1:\n .fill 130, 1, 0x90\n2:\n ret\n661:\n jz .Lt\n662:\n .skip -(((664f-663f)-(662b-661b)) > 0) * ((664f-663f)-(662b-661b)), 0x90\n.section .r,"ax"\n663:\n jmp .Lt\n nop\n664:\n.text\n.Lt:\n ret\n' > "$ho/.jx.S"
moonrun -c "$ho/.jx.S" -o "$ho/.jx.o" || fail "mooncc: an asm's short jumps"
readelf -x .text "$ho/.jx.o" | grep -q '7405e982 00000090' || fail "a jump in reach is not short, or one out of reach not long"
readelf -x .text "$ho/.jx.o" | grep -q '90c37404 90909090' || fail "an alternative's pad does not hold its replacement's long jump"
[ "$(readelf -rW "$ho/.jx.o" | awk '/R_X86/ {print $3, $5}')" = "R_X86_64_PLT32 .text" ] || fail "a branch to a local in another section is not plt32"
printf '.data\na: .long 1\n.size a, 4\n.type b, @object\nb: .long 2\n.Lbe:\n.size b, .Lbe-b\n.globl c\nc: .quad 0\n.size c, 2*4\n.text\n.globl f\n.type f, @function\nf: ret\n1: nop\n.size f, 1b-f\n' > "$ho/.sz.S"
moonrun -c "$ho/.sz.S" -o "$ho/.sz.o" || fail "mooncc: an asm's sizes"
[ "$(readelf -sW "$ho/.sz.o" | awk '$8 ~ /^[abcf]$/ {print $8, $3}' | sort | tr '\n' ' ')" = "a 4 b 4 c 8 f 1 " ] || fail "a .size by a constant or a later label is not the symbol's size"
printf '.set K, 5\n.set .LK, 9\n.text\n.globl f\nf: call ext\n movl $K, %%eax\n' > "$ho/.set.S"
moonrun -c "$ho/.set.S" -o "$ho/.set.o" || fail "mooncc: an asm's local constants"
[ "$(readelf -sW "$ho/.set.o" | awk '$8 == "K" || $8 == ".LK" {print $8, $2, $5, $7}')" = "K 0000000000000005 LOCAL ABS" ] || fail "a local .set constant is not a local absolute symbol, or a .L one is"
[ "$(readelf -rW "$ho/.set.o" | awk '/R_X86/ {print $5}')" = "ext" ] || fail "a local absolute symbol moved a global's index"
printf '.text\nf: nop\n nop\n ret\n.set fb, f+1\n.globl fd\n.set fd, f+2\n.data\nd: .long 1, 2\n.set d2, d+2\n' > "$ho/.als.S"
moonrun -c "$ho/.als.S" -o "$ho/.als.o" || fail "mooncc: an asm's aliases with an offset"
[ "$(readelf -sW "$ho/.als.o" | awk '$8 == "fb" || $8 == "fd" || $8 == "d2" {print $8, $2, $5}' | sort | tr '\n' ' ')" = "d2 0000000000000002 LOCAL fb 0000000000000001 LOCAL fd 0000000000000002 GLOBAL " ] || fail "a .set over a label and an offset is not a symbol there"
printf '.text\nf: call ext\n.set tc, f+3\n.data\n.long 1\n.globl inq\nd: .quad f\n.quad ext\n.set inq, d+12\n.set in1, d+1\n.set neg, d-8\n.set past, d+99\n.long inq\n.quad in1\n.byte 1\n.balign 8\n.set pad, d+29\n' > "$ho/.alf.S"
moonrun -c "$ho/.alf.S" -o "$ho/.alf.o" || fail "mooncc: an asm's aliases inside a field"
[ "$(readelf -sW "$ho/.alf.o" | awk '$8 ~ /^(tc|inq|in1|neg|past|pad)$/ {print $8, $2}' | sort | tr '\n' ' ')" = "in1 0000000000000005 inq 0000000000000010 neg fffffffffffffffc pad 0000000000000021 past 0000000000000067 tc 0000000000000003 " ] || fail "an alias inside a relocated field, a pad or past its section is not where it points"
[ "$(readelf -rW "$ho/.alf.o" | awk '/^0+14 / {print $5, $NF} /^0+18 / {print $5, $NF}' | tr '\n' ' ')" = "inq 0 .data 5 " ] || fail "a word over an alias does not name the global one, or a local one's place"
printf '.section .rodata.cst16.x,"aM",@progbits,16\n.Lp: .quad 1,1\nq: .quad 2,2\n.text\nlea .Lp(%%rip), %%rax\nlea q(%%rip), %%rcx\nmovabs $q, %%rdx\n' > "$ho/.mrg.S"
moonrun -c "$ho/.mrg.S" -o "$ho/.mrg.o" || fail "mooncc: an asm's reach into a merging section"
[ "$(readelf -rW "$ho/.mrg.o" | awk '/R_X86/ {print $5, $6 $7}' | tr '\n' ' ')" = ".Lp -4 q -4 .rodata.cst16.x +10 " ] || fail "a reach with a constant into a merging section does not name its label"
printf '.text\ns: nop\n. = s + 4\nnop\n. = 8\nnop\n. = . + 2\nnop\n' > "$ho/.dot.S"
moonrun -c "$ho/.dot.S" -o "$ho/.dot.o" || fail "mooncc: an asm's . = expr"
readelf -x .text "$ho/.dot.o" | grep -q '90000000 90000000 90000090' || fail ". = expr does not move the location"
[ -z "$(readelf -sW "$ho/.dot.o" | awk '$8 == "."')" ] || fail ". = expr lays a symbol"
printf '.code16\nimull $0x01010101, %%eax\nimul $3, %%bx\n' > "$ho/.imr.S"
moonrun -c "$ho/.imr.S" -o "$ho/.imr.o" || fail "mooncc: an asm's imul by a constant alone"
readelf -x .text "$ho/.imr.o" | grep -q '6669c001 0101016b db03' || fail "imul \$k, %%r is not imul \$k, %%r, %%r"
printf '.section .data.a,"a"\n.long 1\n.section .text.a,"a"\n.long 1\n.section .data.n,""\n.long 1\n.section .foo,"a"\n.long 1\n' > "$ho/.flg.S"
moonrun -c "$ho/.flg.S" -o "$ho/.flg.o" || fail "mooncc: an asm's section flags"
[ "$(readelf -SW "$ho/.flg.o" | sed -E 's/^ *\[ *[0-9]+\] +//' | awk '$1 ~ /^(\.data\.a|\.text\.a|\.data\.n|\.foo)$/ {print $1, $7}' | tr '\n' ' ')" = ".data.a WA .text.a AX .data.n WA .foo A " ] || fail "a section's flags by its name do not stand beside those it is given"
printf '.text\n.type s, @function\ns: nop\nnop\n.size s, .-s\n.set al, s\n.set al2, s+1\n.data\n.type o, @object\no: .quad 0\n.size o, 8\n.set oa, o\n.set ob, o+2\n.type oc, @function\n.size oc, 3\n.set oc, o\n' > "$ho/.asz.S"
moonrun -c "$ho/.asz.S" -o "$ho/.asz.o" || fail "mooncc: an asm's sized aliases"
[ "$(readelf -sW "$ho/.asz.o" | awk '$8 ~ /^(al|al2|oa|ob|oc)$/ {print $8, $2 + 0, $3, $4}' | sort | tr '\n' ' ')" = "al 0 2 FUNC al2 1 2 FUNC oa 0 8 OBJECT ob 2 8 OBJECT oc 0 3 FUNC " ] || fail "an alias does not take its target's size and type"
# holo's own layout against clang's: jumps relax in every mode, past a .fill chain that settles first; an
# immediate over a label difference starts at its byte form; 66 before a lock; moffs outside 64
printf '.text\n.code16\njne 1f\n1: jmp 2f\n2: inc %%cx\n.code32\njne 3f\n3: jmp 4f\n4: inc %%ecx\ndec %%ecx\nmov %%eax, 0x1234\nmov 0x1234, %%al\n.code64\na: nop\nb: addq $b-a, %%rbx\naddq $c-a, %%rbx\npushq $b-a\nlock btsw $1, (%%rax)\nxchgq %%r15, %%r14\nmovq $0xffffffff80000000, %%rax\naddq $0xffffffffffffffff, %%rax\nmovq %%rax, %%ds\nd: jmp e\n.fill d + 16 - ., 1, 0xcc\n.fill d + 32 - ., 1, 0xcc\n.fill d + 48 - ., 1, 0xcc\n.fill d + 64 - ., 1, 0xcc\n.fill d + 80 - ., 1, 0xcc\n.fill d + 96 - ., 1, 0xcc\n.fill d + 112 - ., 1, 0xcc\ne: nop\n.fill 300, 1, 0x90\nc:\n' > "$ho/.rlx.S"
moonrun -c "$ho/.rlx.S" -o "$ho/.rlx.o" || fail "mooncc: an asm's relaxed forms"
[ "$(readelf -x .text "$ho/.rlx.o" | awk '/^  0x/ {for(i=2;i<=5;i++) s=s $i} END{print substr(s,1,120)}')" = "7500eb00417500eb004149a334120000a034120000904883c3014881c3c20100006a0166f00fba28014d87f748c7c0000000804883c0ff488ed8eb6e" ] || fail "an asm's relaxed forms are not clang's bytes"
# a field that is no 64-bit branch is pc32; an asm source has .text at 4 and only the sections it names;
# an unreferenced .globl stays, visibility reaches an undefined name
printf '.globl un\n.hidden hu1\n.protected hu2\n.text\ns: leaq 0(%%rip), %%rax\n1: subq $x-1b, %%rax\ncall g\n.code32\ncall g\njmp g\n.code64\ncall hu1\ncall hu2\n.data\nx: .long 0\n' > "$ho/.pcr.S"
moonrun -c "$ho/.pcr.S" -o "$ho/.pcr.o" || fail "mooncc: an asm's pc32 fields"
[ "$(readelf -rW "$ho/.pcr.o" | awk '$3 ~ /^R_/ {print $3}' | tr '\n' ' ')" = "R_X86_64_PC32 R_X86_64_PLT32 R_X86_64_PC32 R_X86_64_PC32 R_X86_64_PLT32 R_X86_64_PLT32 " ] || fail "pc32 and plt32 are not clang's"
[ "$(readelf -SW "$ho/.pcr.o" | awk '{sub(/^ *\[ *[0-9]+\] */,"")} $1 == ".text" {print $1, $NF} $1 == ".rodata" || $1 == ".bss" {print $1}' | tr '\n' ' ')" = ".text 4 " ] || fail "an asm source's default sections are not clang's"
[ "$(readelf -sW "$ho/.pcr.o" | awk '$8 ~ /^(un|hu1|hu2)$/ {print $8, $6, $7}' | sort | tr '\n' ' ')" = "hu1 HIDDEN UND hu2 PROTECTED UND un DEFAULT UND " ] || fail "an undefined name's visibility or .globl is lost"
# a word over two labels on a64: relocs from clang
printf '.text\nf: nop\n.long ext - f\n.long x - f\n1: .long ext - 1b\n2: .long ext + 4 - 2b\n.data\nx: .long 0\n' > "$ho/.a6p.S"
moonrun -t a64 -c "$ho/.a6p.S" -o "$ho/.a6p.o" || fail "mooncc -t a64: a word over two labels"
[ "$(readelf -rW "$ho/.a6p.o" | awk '$3 ~ /^R_/ {print $3, $5, $7}' | tr '\n' ' ')" = "R_AARCH64_PREL32 ext 4 R_AARCH64_PREL32 .data 8 R_AARCH64_PREL32 ext 0 R_AARCH64_PREL32 ext 4 " ] || fail "a word over two labels on a64 is no PREL32"
# elf32: a pc-relative reach into data binds a symbol, never symbol 0
printf '.text\n.code64\njmpq *x(%%rip)\n.code32\n.bss\nx: .long 0\n' > "$ho/.i3r.S"
moonrun -t i386 -c "$ho/.i3r.S" -o "$ho/.i3r.o" || fail "mooncc: an i386 asm's reach into data"
[ "$(readelf -rW "$ho/.i3r.o" | awk '$3 == "R_386_PC32" {print $5}')" = ".bss" ] || fail "an i386 pc-relative reach into data lost its symbol"
# i386, as clang: a local binds its section and the offset in the field, a global itself though laid here; an untyped label is notype, a named local and an absolute stay in the table; syscall is syscall
printf '.globl g1, g2\n.type g2,@function\n.set ABSV, 7\n.text\nlo: nop\ng1: nop\ng2: call g1\njmp g1\nmovl $lo,%%eax\nmovl $.Lh,%%eax\nsyscall\n.size g2,.-g2\n.section .aa,"ax"\n.Lh: nop\ncall lo\n.data\nd1: .long lo\n.long .Lh\n.long 1f-.\n1: .long ABSV\n' > "$ho/.e32.S"
moonrun -t i386 -c "$ho/.e32.S" -o "$ho/.e32.o" || fail "mooncc: an i386 asm's symbols"
[ "$(readelf -x .text "$ho/.e32.o" | awk '/^  0x/ {for(i=2;i<=5;i++) s=s $i} END{print s}' | sed 's/[^0-9a-f].*//')" = "9090e8fcffffffe9fcffffffb800000000b8000000000f05" ] || fail "an i386 asm's text is not clang's bytes"
[ "$(readelf -x .data "$ho/.e32.o" | awk '/^  0x/ {for(i=2;i<=5;i++) s=s $i} END{print s}' | sed 's/[^0-9a-f].*//')" = "00000000000000000400000007000000" ] || fail "an i386 asm's data is not clang's bytes"
[ "$(readelf -rW "$ho/.e32.o" | awk '$3 ~ /^R_/ {print $1, $3, $5}' | tr '\n' ';')" = "00000003 R_386_PC32 g1;00000008 R_386_PC32 g1;0000000d R_386_32 .text;00000012 R_386_32 .aa;00000002 R_386_PC32 .text;00000000 R_386_32 .text;00000004 R_386_32 .aa;" ] || fail "an i386 asm's relocs are not clang's"
[ "$(readelf -sW "$ho/.e32.o" | awk '$8 != "" && $4 != "SECTION" && NR > 3 {print $8, $4, $5, $3, $2}' | sort | tr '\n' ';')" = "ABSV NOTYPE LOCAL 0 00000007;d1 NOTYPE LOCAL 0 00000000;g1 NOTYPE GLOBAL 0 00000001;g2 FUNC GLOBAL 22 00000002;lo NOTYPE LOCAL 0 00000000;" ] || fail "an i386 asm's symbols are not clang's"
# a .size measured from another start: the distance, in either writer
printf '.text\n.globl s1, s2\n.type s1,@function\n.LS1:\ns1:\nnop\nnop\n.size s1,.-.LS1\n.LS2:\nnop\ns2:\nnop\n.LE2:\nnop\n.size s2,.LE2-.LS2\n' > "$ho/.szl.S"
for t in x64 i386; do
  moonrun -t $t -c "$ho/.szl.S" -o "$ho/.szl.o" || fail "mooncc: a .size from another start"
  [ "$(readelf -sW "$ho/.szl.o" | awk '$8 ~ /^s[12]$/ {print $8, $3}' | sort | tr '\n' ' ')" = "s1 2 s2 2 " ] || fail "a .size from another start is not clang's ($t)"
done
# a word over two labels on arm's two lanes is pc-relative, relocs from clang; other widths refuse, as clang
printf '.text\nf: nop\n.long ext - f\n.long z - f\n.data\nx: .long 0\n.long 0\nz: .long 0\n' > "$ho/.a3p.S"
for t in t32 t32a; do
  moonrun -t $t -c "$ho/.a3p.S" -o "$ho/.a3p.o" || fail "mooncc -t $t: a word over two labels"
  [ "$(readelf -rW "$ho/.a3p.o" | awk '$3 ~ /^R_/ {print $3}' | tr '\n' ' ')" = "R_ARM_REL32 R_ARM_REL32 " ] || fail "a word over two labels on $t is no R_ARM_REL32"
  for d in short byte quad; do
    printf '.text\nf: nop\n.%s ext - f\n' $d > "$ho/.a3w.S"
    ! moonrun -t $t -c "$ho/.a3w.S" -o "$ho/.a3w.o" 2>/dev/null || fail "$t: a .$d over two labels was laid"
  done
done
printf '.text\nf: nop\n.quad ext - f\n' > "$ho/.q8.S"
! moonrun -t i386 -c "$ho/.q8.S" -o "$ho/.q8.o" 2>/dev/null || fail "an i386 .quad over two labels was laid"
# a string op spelled with operands, in each mode: bytes from clang; a sign-extend keeps its name
printf '.text\n.code32\nrep movsl %%ds:(%%esi),%%es:(%%edi)\nmovsb %%ds:(%%esi),%%es:(%%edi)\nmovsw %%ds:(%%esi),%%es:(%%edi)\nstosl %%eax,%%es:(%%edi)\nstosb %%al,%%es:(%%edi)\nlodsl %%ds:(%%esi),%%eax\nscasb %%es:(%%edi),%%al\ncmpsb %%es:(%%edi),%%ds:(%%esi)\nrep movsl (%%esi),(%%edi)\nmovsl %%fs:(%%esi),%%es:(%%edi)\nmovsl %%fs:(%%si),%%es:(%%di)\nmovsl %%es:(%%esi),%%es:(%%edi)\ninsb (%%dx),%%es:(%%edi)\noutsl %%ds:(%%esi),(%%dx)\n.code16\nrep movsl %%ds:(%%si),%%es:(%%di)\nmovsb %%ds:(%%si),%%es:(%%di)\nmovsl %%ds:(%%esi),%%es:(%%edi)\nstosl %%eax,%%es:(%%di)\n.code64\nrep movsq %%ds:(%%rsi),%%es:(%%rdi)\nmovsl %%ds:(%%rsi),%%es:(%%rdi)\nmovsl %%ds:(%%esi),%%es:(%%edi)\nstosq %%rax,%%es:(%%rdi)\nlodsb %%ds:(%%rsi),%%al\nmovsl %%fs:(%%esi),%%es:(%%edi)\nmovsq %%gs:(%%rsi),%%es:(%%rdi)\n' > "$ho/.str.S"
moonrun -c "$ho/.str.S" -o "$ho/.str.o" || fail "mooncc: a string op's operands"
[ "$(readelf -x .text "$ho/.str.o" | awk '/^  0x/ {for(i=2;i<=5;i++) s=s $i} END{print s}' | sed 's/[^0-9a-f].*//')" = "f3a5a466a5abaaadaea6f3a564a56764a526a56c6ff366a5a46766a566abf348a5a567a548abac6764a56548a5" ] || fail "a string op's operands are not clang's bytes"
printf '.text\nmovsl (%%rax),(%%rbx)\n' > "$ho/.stb.S"
! moonrun -c "$ho/.stb.S" -o "$ho/.stb.o" 2>/dev/null || fail "a string op off si and di was laid"
printf '.text\nmovsbl (%%rax),%%ecx\nmovsb (%%rax),%%ecx\nmovsl (%%rax),%%rcx\n' > "$ho/.stx.S"
moonrun -c "$ho/.stx.S" -o "$ho/.stx.o" || fail "mooncc: a sign-extend beside the string ops"
# a based displacement outside 64 binds 32S in an x64 object, an absolute one 32; a real i386 keeps 386_32
printf '.text\n.code32\nmovl x(%%ebx),%%eax\nmovl %%eax,x(%%ebx)\nleal x(%%ebx),%%eax\ncmpl $1,x(%%ebx)\nmovl x(,%%ebx,4),%%eax\nmovl x,%%ecx\nmovl %%ecx,x\nmovl $x,%%eax\n.code16\nmovl x(%%ebx),%%eax\n.code64\nmovl x(%%rbx),%%eax\n' > "$ho/.dsp.S"
moonrun -c "$ho/.dsp.S" -o "$ho/.dsp.o" || fail "mooncc: a displacement's reloc"
[ "$(readelf -rW "$ho/.dsp.o" | awk '$3 ~ /^R_/ {print $3}' | tr '\n' ' ')" = "R_X86_64_32S R_X86_64_32S R_X86_64_32S R_X86_64_32S R_X86_64_32S R_X86_64_32 R_X86_64_32 R_X86_64_32 R_X86_64_32S R_X86_64_32S " ] || fail "a displacement's reloc is not clang's"
printf '.text\nmovl x(%%ebx),%%eax\nmovl x,%%ecx\n' > "$ho/.d32.S"
moonrun -t i386 -c "$ho/.d32.S" -o "$ho/.d32.o" || fail "mooncc: an i386 displacement"
[ "$(readelf -rW "$ho/.d32.o" | awk '$3 ~ /^R_/ {print $3}' | tr '\n' ' ')" = "R_386_32 R_386_32 " ] || fail "an i386 displacement is not 386_32"
# a bare symbol stored to in 64-bit code is the absolute address: clang's SIB form and 32S
printf '.text\nmovl %%eax, x\nmovl %%ecx, x\nmovq %%rax, x\nmovq %%rcx, x\nmovb %%al, x\nmovw %%ax, x\nmovl %%eax, x+4\nmovl $1, x\n' > "$ho/.mab.S"
moonrun -c "$ho/.mab.S" -o "$ho/.mab.o" || fail "mooncc: a store to a bare symbol"
[ "$(readelf -x .text "$ho/.mab.o" | awk '/^  0x/ {for(i=2;i<=5;i++) s=s $i} END{print s}' | sed 's/[^0-9a-f].*//')" = "89042500000000890c2500000000488904250000000048890c250000000088042500000000668904250000000089042500000000c704250000000001000000" ] || fail "a store to a bare symbol is not clang's bytes"
# an inline the file-scope asm names is laid for no asm: the name stays undefined for the link, a used one stays laid
printf 'static inline int si(void) { return 1; }\nextern inline __attribute__((gnu_inline)) int gi(void) { return 2; }\ninline int pi(void) { return 3; }\nstatic inline __attribute__((gnu_inline)) int sg(void) { return 4; }\nstatic inline __attribute__((used)) int su(void) { return 5; }\nextern inline int ei(void) { return 6; }\nasm(".pushsection .x,\\"a\\"\\n.long si\\n.long gi\\n.long pi\\n.long sg\\n.long su\\n.long ei\\n.popsection\\n");\n' > "$ho/.ain.c"
moonrun -c "$ho/.ain.c" -o "$ho/.ain.o" || fail "mooncc: an inline an asm names"
[ "$(readelf -sW "$ho/.ain.o" | awk '$8 ~ /^(si|gi|pi|sg|su|ei)$/ {print $8, $5, ($7 == "UND" ? "UND" : "laid")}' | sort | tr '\n' ' ')" = "ei GLOBAL laid gi GLOBAL UND pi GLOBAL UND sg GLOBAL UND si GLOBAL UND su LOCAL laid " ] || fail "an inline an asm names is not clang's binding"
printf ' andl $0xffff0000, %%eax\n andl $4, %%eax\n andb $1, %%al\n testl $0x200, %%eax\n' > "$ho/.acc.S"
moonrun -c "$ho/.acc.S" -o "$ho/.acc.o" || fail "mooncc: an asm's accumulator forms"
readelf -x .text "$ho/.acc.o" | grep -q '250000ff ff83e004 2401a900 020000' || fail "an immediate into the accumulator does not take its short form"
# an inline asm's section keeps its merge flag and entsize; the pads lie one section per
# function section, link-ordered to it
printf 'void f(void){ asm volatile("1: nop\\n.pushsection .altinstructions,\\"aM\\",@progbits,14\\n .long 1b - .\\n .long 0\\n .short 1\\n .byte 2,3,4,5\\n.popsection"); }\n' > "$ho/.psa.c"
moonrun -c "$ho/.psa.c" -o "$ho/.psa.o" || fail "mooncc: a pushsection with flags"
[ "$(readelf -SW "$ho/.psa.o" | sed -E 's/^ *\[ *[0-9]+\] +//' | awk '$1 == ".altinstructions" {print $6, $7}')" = "0e AM" ] || fail "an asm's \"aM\",@progbits,14 lost its merge flag or entsize"
printf 'void g(void){}\n__attribute__((section(".init.text"))) void h(void){}\n' > "$ho/.pfl.c"
moonrun -fpatchable-function-entry=4,2 -c "$ho/.pfl.c" -o "$ho/.pfl.o" || fail "mooncc: patchable entries in two sections"
[ "$(readelf -SW "$ho/.pfl.o" | sed -E 's/^ *\[ *([0-9]+)\] +/\1 /' | awk '{n[$1] = $2} $2 == "__patchable_function_entries" {p[++k] = $9 " " $8} END {for (i = 1; i <= k; i++) {split(p[i], a, " "); print a[2], n[a[1]]}}' | sort | tr '\n' ' ')" = "WAL .init.text WAL .text " ] || fail "the pads are not one section per function section, link-ordered to it"
[ "$(readelf -sW "$ho/.grl.o" | awk '$8 == "t2" || $8 == "tobj" || $8 == "dlab" || $8 == "zabs" {print $8, $2, $3, $4, $5, ($7 == "ABS" ? "ABS" : "-")}' | sort | tr '\n' ' ')" = "dlab 000000000000000c 0 NOTYPE GLOBAL - t2 0000000000000004 0 NOTYPE LOCAL - tobj 0000000000000008 4 OBJECT LOCAL - zabs 0000000000001234 0 NOTYPE GLOBAL ABS " ] || fail "an asm data label's type or size is not gas's, or a .globl constant is not absolute"
# a global in a named section is its object's bytes, no word's pad: the kernel's percpu hot
# data must fit one cache line
printf '_Bool b __attribute__((section(".data..h1")));\nint n __attribute__((section(".data..h2"))) = 3;\nchar c[3] __attribute__((section(".data..h3")));\n' > "$ho/.nps.c"
moonrun -c "$ho/.nps.c" -o "$ho/.nps.o" || fail "mooncc: globals in named sections"
[ "$(readelf -SW "$ho/.nps.o" | sed -E 's/.*\] +//' | awk '$1 ~ /^\.data\.\.h/ {print $1, $5}' | sort | tr '\n' ' ')" = ".data..h1 000001 .data..h2 000004 .data..h3 000003 " ] || fail "a named section's global carries a word's pad"
# a .rela only where a section has relocations: objtool's loop walks an empty one's first entry
[ "$(readelf -SW "$ho/.fsz.o" | sed -E 's/.*\] +//' | awk '$1 ~ /^\.rela/ && $5 == "000000"' | wc -l)" = 0 ] || fail "an object carries an empty .rela section"
# a displacement is a constant expression (opt.c's 18*8(%rsp)), %gs: may stand apart from its
# operand, and a symbol displacement sign-extends: the kernel lives at the top of the space
printf '.text\nf:\n cmpq %%gs: 8(%%rsi), %%rdx\n movq 18*8(%%rsp), %%rdx\n movq (2+3)*8(%%rsp), %%rdx\n movq sym+8(%%rax), %%rdx\n ret\n' > "$ho/.dsp.S"
moonrun -c "$ho/.dsp.S" -o "$ho/.dsp.o" || fail "mooncc: expression displacements"
[ "$(readelf -rW "$ho/.dsp.o" | awk '/R_X86/ {print $3, $5}' | tr '\n' ' ')" = "R_X86_64_32S sym " ] || fail "a constant displacement became a symbol, or a symbol one is not R_X86_64_32S"
[ "$(objdump -d "$ho/.dsp.o" | grep -c '%gs:0x8(%rsi)\|0x90(%rsp)\|0x28(%rsp)')" = 3 ] || fail "a displacement expression encodes the wrong value"
# what clang leaves out, a call to a function that only returns 0 below the inliner's depth and a
# static table nothing names (and the static functions only it names), is not laid; a `used`,
# sectioned or reached static is
printf 'void ext(int);\nstatic inline _Bool no(int b){ return 0; }\nstatic inline void c1(int b){ if (no(b)) ext(b); }\nvoid c2(int b){ c1(b); }\nstatic inline void c3(int b){ if (b) return; c2(b); }\nstatic inline void c4(int b){ c3(b + 1); }\nvoid c5(int b){ c4(b); }\nstruct ops { long (*f)(void *); };\nvoid *priv(void *);\nstatic long direct(void *d){ return (long)priv(d); }\nstatic const struct ops my_ops = { .f = direct };\nstatic inline void *alloc(void *p, const struct ops *o){ return 0; }\nvoid *mk(void *p){ return alloc(p, &my_ops); }\nstatic int ku __attribute__((used)) = 3;\nstatic int ks __attribute__((section(".mysec"))) = 4;\nstatic int dropme = 5;\nstatic int vp = 6;\nstatic int *const tab[] = { &vp };\nint use(int i){ return *tab[i]; }\nstatic int bo = 7;\nint *blk(int i){ static int *const bs[] = { &bo }; return bs[i]; }\n' > "$ho/.ded.c"
moonrun -c "$ho/.ded.c" -o "$ho/.ded.o" || fail "mooncc: dead calls and statics"
[ "$(readelf -sW "$ho/.ded.o" | awk '$8 ~ /^(ext|priv|direct|my_ops|dropme|ku|ks|vp|tab|bo)$/ {print $8}' | sort | tr '\n' ' ')" = "bo ks ku tab vp " ] || fail "a dead call or an unreferenced static was laid, or a used one was not"
# an "m" operand at a global's address is sym+k(%rip), no register: the kernel's alternatives
# patch paravirt's `call *%[op]` only as the six-byte ff 15
printf 'struct ops { void (*a)(void); void (*b)(void); } pv;\nvoid f(void){ asm volatile("call *%%[op]" :: [op] "m" (pv.b)); }\n' > "$ho/.pv.c"
moonrun -c "$ho/.pv.c" -o "$ho/.pv.o" || fail "mooncc: an m operand at a global"
[ "$(objdump -d "$ho/.pv.o" | grep -c 'ff 15 00 00 00 00')" = 1 ] || fail "an m operand at a global is not rip-relative"
# an int already within 32 signed bits takes no movsxd (a short plus a byte, then halved); a
# long narrowed to int still does
printf 'int f(short a, unsigned char b){ int x = a + b; int y = x >> 1; return y * 3; }\n' > "$ho/.sxw.c"
moonrun -c "$ho/.sxw.c" -o "$ho/.sxw.o" || fail "mooncc: a narrow int's arithmetic"
[ "$(objdump -d "$ho/.sxw.o" | grep -c movslq)" = 0 ] || fail "an int within 32 bits was sign-extended again"
printf 'int g(long a){ return (int)a; }\n' > "$ho/.sxn.c"
moonrun -c "$ho/.sxn.c" -o "$ho/.sxn.o" || fail "mooncc: a long narrowed to int"
[ "$(objdump -d "$ho/.sxn.o" | grep -c movslq)" = 1 ] || fail "a long narrowed to int lost its sign extension"
# a loop head is 16-aligned: every backward jump's target, here past a 3-byte fn and a loop's own prologue
printf 'int z(void){ return 0; }\nlong f(long *p, long n){ long s = 0; for (long i = 0; i < n; i++) s += p[i]; return s; }\nvoid g(long *p, long n){ for (long i = 0; i < n; i++) for (long j = 0; j < i; j++) p[j] += i; }\n' > "$ho/.lal.c"
moonrun -c "$ho/.lal.c" -o "$ho/.lal.o" || fail "mooncc: the loop-head law's loops"
lal=$(objdump -d --no-show-raw-insn "$ho/.lal.o" | awk '$2 ~ /^j/ && $3 ~ /^[0-9a-f]+$/ { a = strtonum("0x" substr($1, 1, length($1) - 1)); t = strtonum("0x" $3)
        if (t < a) { n++; if (t % 16) bad++ } } END { print n + 0, bad + 0 }')
[ "$lal" = "3 0" ] || fail "a loop head is not 16-aligned (backward jumps, misaligned: $lal)"
# a file-scope asm's own label is a local symbol, as gas lays it (modpost reads the kernel's
# __export_symbol_ labels); its numbered labels are not
printf 'int x;\nasm(".section \\".export_symbol\\",\\"a\\"\\n__export_symbol_x:\\n.asciz \\"\\"\\n.balign 8\\n.quad x\\n1: .quad 1b\\n.previous");\n' > "$ho/.esy.c"
moonrun -c "$ho/.esy.c" -o "$ho/.esy.o" || fail "mooncc: a file-scope asm with an export label"
[ "$(readelf -sW "$ho/.esy.o" | awk '$8 == "__export_symbol_x" {print $5}')" = LOCAL ] || fail "a file-scope asm's label is no local symbol"
[ "$(readelf -sW "$ho/.esy.o" | awk '$8 ~ /^l1\./' | wc -l)" = 0 ] || fail "a file-scope asm's numbered label reached the symtab"
[ "$(readelf -rW "$ho/.esy.o" | sed -n '/rela.export_symbol/,/^$/p' | awk 'NR == 3 {print $5}')" = x ] || fail "a relocation to a global binds a section symbol, not the global"
# a64: an absent weak's address is a literal word (abs64), never a page reach a pie link refuses
printf 'extern __attribute__((weak)) const int t[];\nconst int *g(void) { return t; }\n' > "$ho/.wkla.c"
moonrun -t a64 -c "$ho/.wkla.c" -o "$ho/.wkla.o" || fail "mooncc -t a64: an absent weak's address"
[ "$(readelf -rW "$ho/.wkla.o" | awk '$5 == "t" {print $3}' | sort -u)" = R_AARCH64_ABS64 ] || fail "an absent weak's address reaches by page on a64"
# alloca lays its block on the stack: no symbol names it on any ISA (the kernel links no alloca).
# one where an operand is parked on the stack refuses by name
printf '#include <alloca.h>\nint g(char *);\nint f(int n) { char *p = alloca(n); int r = g(alloca(n)); return r + g(p); }\n' > "$ho/.alc.c"
for t in x64 a64 rv64 t32a i386; do
  moonrun -t $t -c "$ho/.alc.c" -o "$ho/.alc.o" || fail "mooncc -t $t: alloca"
  readelf -sW "$ho/.alc.o" | awk '$8 ~ /alloca/' | grep -q . && fail "alloca reached the symtab on $t"
done
printf 'int g(void *);\nint f(int c, int n) { return g(c ? __builtin_alloca(n) : 0); }\n' > "$ho/.alr.c"
moonrun -c "$ho/.alr.c" -o "$ho/.alr.o" 2> "$ho/.alr.log" && fail "an alloca under a parked operand compiled"
grep -q ': no alloca where an operand is parked' "$ho/.alr.log" || fail "an alloca under a parked operand refused without naming it"
# a C error lo meets says so in C's words: a case value twice, on avr where 1 << 16 is 0
printf 'enum { A = 1 << 4, B = 1 << 16 };\nint f(int c) { switch (c) { case 0: return 1; case B: return 2; case A: return 3; } return 0; }\n' > "$ho/.dcv.c"
moonrun -t avr -c "$ho/.dcv.c" -o "$ho/.dcv.o" 2> "$ho/.dcv.log" && fail "a duplicate case value compiled on avr"
grep -q ': duplicate case value 0 (in f)' "$ho/.dcv.log" || fail "a duplicate case value refused without naming it"
# a block-scope asm label that is not a string refuses by name, never renames in silence
printf 'int f(void) { static int n __asm__(n2); return n; }\n' > "$ho/.lab.c"
moonrun -c "$ho/.lab.c" -o "$ho/.lab.o" 2> "$ho/.lab.log" && fail "a block-scope asm label of no string compiled"
grep -q 'an asm label is a string' "$ho/.lab.log" || fail "a block-scope asm label of no string refused without naming it"
# ..and a static's string label is its local data symbol, as gcc lays it
printf 'int f(void) { static int n __asm__("n2") = 1; return n++; }\n' > "$ho/.lab.c"
moonrun -c "$ho/.lab.c" -o "$ho/.lab.o" || fail "a block static's asm label did not compile"
nm "$ho/.lab.o" | grep -q ' d n2$' || fail "a block static's asm label is not its local symbol"
# a bare __attribute with no `(` after it, at the end of input, refuses as a parse error, never loops
printf 'int x;\n__attribute' > "$ho/.bat.c"
timeout 60 $m cc -c "$ho/.bat.c" -o "$ho/.bat.o" > "$ho/.bat.log" 2>&1
rb=$?
[ $rb -eq 124 ] && fail "a bare __attribute at the end of input hung the parser"
[ $rb -ne 0 ] && grep -q 'parse error' "$ho/.bat.log" || fail "a bare __attribute at the end of input was not refused as a parse error (exit $rb)"
# a 64k range designator is one parse walk, not one per index: about a second, not minutes
printf 'int arr[70000] = { [0 ... 65535] = 7 };\nint main(void) { return arr[65535] + arr[65536]; }\n' > "$ho/.rng.c"
timeout 60 env LOVE_NO_IMAGE= "$m" mooncc -rt "$rtd" -o "$ho/.rng" "$ho/.rng.c" > "$ho/.rng.log" 2>&1
rr=$?
[ $rr -eq 124 ] && fail "a [0 ... 65535] range designator took past a minute to compile"
[ $rr -eq 0 ] || { cat "$ho/.rng.log" >&2; fail "a [0 ... 65535] range designator did not compile (exit $rr)"; }
"$ho/.rng"; [ $? -eq 7 ] || fail "a [0 ... 65535] range designator laid the wrong values"
# a local's 8k-item initializer finds its zero registers by one index, not a walk per store
printf 'static int __attribute__((noinline)) sum(int *b) { int s = 0; for (int i = 0; i < 9000; i++) s += b[i]; return s; }\nint main(void) { int b[9000] = { [0 ... 8191] = 1, [8192] = 0, [8193] = 5 }; return sum(b) - 8190; }\n' > "$ho/.lin.c"
timeout 60 env LOVE_NO_IMAGE= "$m" mooncc -rt "$rtd" -o "$ho/.lin" "$ho/.lin.c" > "$ho/.lin.log" 2>&1
rl=$?
[ $rl -eq 124 ] && fail "a local's [0 ... 8191] initializer took past a minute to compile"
[ $rl -eq 0 ] || { cat "$ho/.lin.log" >&2; fail "a local's [0 ... 8191] initializer did not compile (exit $rl)"; }
"$ho/.lin"; [ $? -eq 7 ] || fail "a local's [0 ... 8191] initializer laid the wrong values"
# a tower of casts folds and lowers each level once: 24 deep at once, not 4x a level
timeout 60 env LOVE_NO_IMAGE= "$m" mooncc -rt "$rtd" -o "$ho/.ctw" test/cc/474-casttower.c > "$ho/.ctw.log" 2>&1
rc=$?
[ $rc -eq 124 ] && fail "test/cc/474-casttower.c's towers of casts took past a minute to compile"
[ $rc -eq 0 ] || { cat "$ho/.ctw.log" >&2; fail "test/cc/474-casttower.c did not compile (exit $rc)"; }
"$ho/.ctw"; [ $? -eq 6 ] || fail "test/cc/474-casttower.c's towers answered otherwise"
# a 280,000-byte struct copy is a loop, not a load and a store a word
printf 'struct big { int v[70000]; };\nstruct big z;\nstatic int __attribute__((noinline)) get(struct big *b, int i) { return b->v[i]; }\nint main(void) { z.v[69999] = 3; z.v[0] = 4; struct big b = z; return get(&b, 69999) + get(&b, 0); }\n' > "$ho/.bcp.c"
moonrun -o "$ho/.bcp" "$ho/.bcp.c" || fail "a 280,000-byte struct copy did not compile"
"$ho/.bcp"; [ $? -eq 7 ] || fail "a 280,000-byte struct copy copied the wrong values"
[ $(wc -c < "$ho/.bcp") -lt 65536 ] || fail "a 280,000-byte struct copy laid straight-line ($(wc -c < "$ho/.bcp") bytes)"
# a gnu vector refuses what clang does, by name, and a target with no vector convention refuses one
# by value; there it still computes in memory
vrf() { printf 'typedef int vi __attribute__((vector_size(16)));\ntypedef float vf __attribute__((vector_size(16)));\nvi a; vf b;\n%s\n' "$2" > "$ho/.vrf.c"
  moonrun ${3:+-t $3} -c "$ho/.vrf.c" -o "$ho/.vrf.o" 2> "$ho/.vrf.log" && fail "a vector's $2 compiled"
  grep -q "$1" "$ho/.vrf.log" || fail "a vector's $2 refused without '$1'"; }
vrf '! on a vector' 'int f(void) { return !a; }'
vrf '++ or -- on a vector' 'void f(void) { a++; }'
vrf '~ on a float vector' 'void f(void) { b = ~b; }'
vrf 'a bitwise or % operation on a float vector' 'void f(void) { b = b % 2; }'
vrf 'an operation on vectors of two types' 'void f(void) { b = b + a; }'
vrf 'a vector operation with a non-arithmetic operand' 'void f(void) { a = a + &a; }'
vrf 'a cast between a vector and a type of another size' 'int f(void) { return (int)a; }'
vrf 'is not a power-of-two multiple' 'typedef int v3 __attribute__((vector_size(12)));'
vrf 'wants a vector and a vector type of as many elements' 'void f(int i) { a = __builtin_convertvector(i, vi); }'
vrf 'constant indices into its vectors' 'void f(void) { a = __builtin_shufflevector(a, a, 0, 8, 1, 2); }'
vrf 'wants two vectors of one type' 'void f(void) { a = __builtin_shufflevector(a, b, 0, 1, 2, 3); }'
for t in i386 mips t32a; do
  vrf "$t: no (vector $t)" 'vi g(vi x) { return x + 1; }' $t
  printf 'typedef int vi __attribute__((vector_size(16)));\nvi a, c;\nvoid f(void) { c = a * 3 + c; }\n' > "$ho/.vrm.c"
  moonrun -t $t -c "$ho/.vrm.c" -o "$ho/.vrm.o" || fail "mooncc -t $t: a vector computed in memory"
done
# a _BitInt refuses what clang does, by its words, and past the widest this compiler lays
brf() { printf '%s\n' "$2" > "$ho/.brf.c"
  moonrun ${3:+-t $3} -c "$ho/.brf.c" -o "$ho/.brf.o" 2> "$ho/.brf.log" && fail "a _BitInt's $2 compiled"
  grep -q "$1" "$ho/.brf.log" || fail "a _BitInt's $2 refused without '$1'"; }
brf 'signed _BitInt must have a bit size of at least 2' '_BitInt(1) a;'
brf 'unsigned _BitInt must have a bit size of at least 1' 'unsigned _BitInt(0) a;'
brf '_BitInt with another type specifier' 'long _BitInt(8) a;'
brf 'wants a constant width' 'int n; _BitInt(n) a;'
brf 'greater than 128 not supported on x64' '_BitInt(129) a;'
brf 'greater than 64 not supported on i386' '_BitInt(65) a;' i386
brf '_BitInt is not supported on avr' '_BitInt(8) a;' avr
brf '_BitInt is not supported on xtensa' '_BitInt(8) a;' xtensa
brf 'no (expr msbitint)' '_BitInt(100) __attribute__((ms_abi)) f(_BitInt(100) x) { return x; }'
brf 'no (expr msbitint)' '_BitInt(100) __attribute__((ms_abi)) f(_BitInt(100) x); _BitInt(100) g(void) { return f(3); }'
# -ftrivial-auto-var-init=zero clears an alloca block, as clang does
printf '#include <string.h>\nstatic void __attribute__((noinline)) dirty(void) { volatile char b[1024]; memset((char *) b, 255, sizeof b); }\nstatic int __attribute__((noinline)) sum(int n) { unsigned char *p = __builtin_alloca(n); int s = 0; for (int i = 0; i < n; i++) s += p[i]; return s; }\nint main(void) { dirty(); return sum(512) != 0; }\n' > "$ho/.alz.c"
moonrun -ftrivial-auto-var-init=zero -o "$ho/.alz" "$ho/.alz.c" || fail "mooncc -ftrivial-auto-var-init=zero: alloca"
"$ho/.alz" || fail "-ftrivial-auto-var-init=zero left an alloca block uncleared"
# an inline asm's 32- and 8-bit register ops keep their width: flags off bit 31, no upper half shifted in
cat > "$ho/.a32.c" <<'A32'
typedef unsigned long u64;
static int cf(unsigned a) { unsigned char c; asm("addl $1,%1; setc %0" : "=r"(c), "+r"(a)); return c; }
static int zf(unsigned a) { unsigned char c; asm("incl %1; setz %0" : "=r"(c), "+r"(a)); return c; }
static int cmph(u64 x) { unsigned char c; unsigned a; asm("movq %2,%q1; cmpl $3,%1; setb %0" : "=r"(c), "=&r"(a) : "r"(x)); return c; }
static int testh(u64 x) { unsigned char c; unsigned a; asm("movq %2,%q1; test %1,%1; setz %0" : "=r"(c), "=&r"(a) : "r"(x)); return c; }
static unsigned shr(u64 x) { unsigned r; asm("movq %1,%q0; shrl $4,%0" : "=r"(r) : "r"(x)); return r; }
static unsigned sar(u64 x) { unsigned r; asm("movq %1,%q0; sarl $4,%0" : "=r"(r) : "r"(x)); return r; }
static int bcf(unsigned char a) { unsigned char c; asm("addb $1,%1; setc %0" : "=q"(c), "+q"(a)); return c; }
int main(void) { return !cf(~0u) | !zf(~0u) << 1 | !cmph(0x100000001ul) << 2 | !testh(1ul << 32) << 3
  | (shr(1ul << 32) != 0) << 4 | (sar(0x80000000ul) != 0xf8000000u) << 5 | !bcf(255) << 6; }
A32
moonrun -o "$ho/.a32" "$ho/.a32.c" || fail "mooncc: an inline asm's narrow register ops"
"$ho/.a32" || fail "an inline asm's narrow register op ran at 64 bits (case mask $?)"
# an asm's subsection is its function's section's tail (arm64's ALTERNATIVE in an __init fn), laid
# where the same code without the subsection lands; its numbered labels stay out of the symtab
printf '__attribute__((section(".init.text"))) int f(int x)\n{ asm volatile("661: nop\\n662:\\n.subsection 1\\n663: nop\\n664:\\n.previous" ::: "memory"); return x + 1; }\nint g(int x) { return x * 2; }\n' > "$ho/.asb.c"
sed 's/\\n\.subsection 1//; s/\\n\.previous//' "$ho/.asb.c" > "$ho/.asp.c"
secsz() { readelf -SW "$1" | sed -E 's/.*\] +//' | awk '$1 == ".text" || $1 == ".init.text" {print $1, $5}' | tr '\n' ' '; }
for t in x64 a64 rv64; do
  moonrun -t $t -c "$ho/.asb.c" -o "$ho/.asb.o" && moonrun -t $t -c "$ho/.asp.c" -o "$ho/.asp.o" || fail "mooncc -t $t: an asm subsection"
  [ "$(secsz "$ho/.asb.o")" = "$(secsz "$ho/.asp.o")" ] || fail "an asm subsection left its function's section on $t: $(secsz "$ho/.asb.o")"
  nm "$ho/.asb.o" | grep -q 'l66[34]' && fail "an asm's numbered labels reached the symtab on $t"
done
# a `static` alias is a local symbol (MODULE_DEVICE_TABLE's), an object sized as its target or a
# func; where clang is, each alias's size, type and binding are clang's
printf 'struct t { int a, b, c; };\nstatic const struct t tab[] = {{1,2,3},{4,5,6},{7,8,9}};\nstatic __typeof__(tab) tab_mod __attribute__((used, alias("tab")));\nint glob[3] = {1};\nstatic __typeof__(glob) glob_mod __attribute__((used, alias("glob")));\nint f(int x) { return x + tab[x].b; }\nstatic int f_mod(int) __attribute__((used, alias("f")));\n' > "$ho/.sal.c"
moonrun -c "$ho/.sal.c" -o "$ho/.sal.o" || fail "mooncc: a static alias"
sal() { readelf -sW "$1" | awk '$8 == "tab_mod" || $8 == "glob_mod" {print $8, $3, $4, $5} $8 == "f_mod" {print $8, $4, $5}' | sort; }
[ "$(sal "$ho/.sal.o" | tr '\n' ' ')" = "f_mod FUNC LOCAL glob_mod 12 OBJECT LOCAL tab_mod 36 OBJECT LOCAL " ] \
  || fail "a static alias is not a local symbol sized as its target: $(sal "$ho/.sal.o" | tr '\n' ' ')"
if command -v clang > /dev/null 2>&1 && clang -c -o "$ho/.sal-c.o" "$ho/.sal.c" 2> /dev/null; then
  [ "$(sal "$ho/.sal.o")" = "$(sal "$ho/.sal-c.o")" ] || fail "a static alias's symbol is not clang's: $(sal "$ho/.sal-c.o" | tr '\n' ' ')"
fi
# a const that holds an address rides .rodata under -fno-pie, as clang lays it (modpost reads a
# .data table reaching .init as a mismatch), and .data without; a -pie link refuses the first by
# name, since its startup cannot write the base into .rodata
printf 'struct ops { int (*f)(int); const char *n; };\nstatic int one(int x) { return x + 1; }\nstatic const struct ops tab[] = { { one, "one" } };\nint main(void) { const struct ops *volatile p = tab; return p->f(54) == 55 && p->n[0] == 111 ? 55 : 1; }\n' > "$ho/.ror.c"
datsz() { readelf -SW "$1" | sed -E 's/.*\] +//' | awk '$1 == ".data" {print $5}'; }
for t in x64 a64 rv64; do
  moonrun -t $t -fno-PIE -c "$ho/.ror.c" -o "$ho/.ror.o" && [ "$(datsz "$ho/.ror.o")" = 000000 ] || fail "a -fno-PIE const holding an address left .rodata on $t"
  moonrun -t $t -c "$ho/.ror.c" -o "$ho/.ror.o" && [ "$(datsz "$ho/.ror.o")" = 000010 ] || fail "a const holding an address left .data on $t"
  moonrun -t $t -fno-PIE -pie -o "$ho/.ror" "$ho/.ror.c" 2> "$ho/.ror.log" && fail "a -pie link laid an address into .rodata on $t"
  grep -q link-rodata-pie "$ho/.ror.log" || fail "a -pie link over a .rodata address refused without naming it on $t"
done
moonrun -fno-PIE -o "$ho/.ror" "$ho/.ror.c" || fail "mooncc -fno-PIE: a const holding an address"
"$ho/.ror"; [ $? = 55 ] || fail "a -fno-PIE const holding an address reads wrong"
echo "mooncc: -mno-sse variadics, sized data symbols, a block static's section and static aliases ok"
# what only dead code calls must not be named at all: an unread stub, a test absorbing
# its unknown part, __builtin_expect, a flag cleared by `&= 0`, a constant switch, a fixed param
cat > "$ho/.dead.c" <<'DEAD'
struct inode { unsigned i_flags; }; struct as { struct inode *host; };
typedef struct { unsigned long pmd; } pmd_t;
extern void dax_del(void); extern void huge(void); extern void zdev(void); extern void ia32(void);
extern void conv(void); extern void reclaim(void); extern void invalid(void); extern int fault(void);
extern int sites[], sites_end[];
void __attribute__((noinline)) apply(int *s, int *e) { }
static int __attribute__((noinline)) rs(int *b, _Bool i32, int n) { if (!i32) return b[0]; conv(); return n; }
enum st { S_DONE, S_LOCK };
static inline __attribute__((always_inline)) void next(int *s, enum st t) { switch (t) { case S_DONE: invalid(); return; case S_LOCK: *s = 1; return; } }
static inline int dax_mapping(struct as *m) { return m->host && (m->host->i_flags & 0); }
static inline int pmd_is_huge(pmd_t p) { return 0; }
static inline int zone_device(const struct as *f) { return 0; }
int f(struct as *m, pmd_t *p, char *a, char *b) {
  int r = 0;
  _Bool ia = (a != b);
  ia &= (0 || 0);
  if (ia) ia32();
  if (dax_mapping(m)) { dax_del(); goto out; }
  if (pmd_is_huge(*p)) huge();
  if (__builtin_expect(!!(zone_device(m)), 0)) { zdev(); return 1; }
  r = 2;
out:
  return r;
}
int g(int *b, int *c, int n) {
  _Bool ia = (b != c), can = 0;
  ia &= 0;
  apply(sites, sites_end);
retry:
  if (fault()) goto retry;
  if (ia) ia32();
  do { if (n & 1) can = 0; } while (--n > 0);
  if (can) reclaim();
  next(b, S_LOCK);
  return rs(b, ia, 1) + rs(c, ia, 2);
}
DEAD
moonrun -c "$ho/.dead.c" -o "$ho/.dead.o" || fail "mooncc: the dead-call program"
! grep -qa 'dax_del\|huge\|zdev\|ia32\|conv\|reclaim\|invalid\|sites' "$ho/.dead.o" || fail "a call only dead code makes is still named in the object"
echo "mooncc: dead stubs, absorbed tests and a cleared flag name nothing ok"
# scoped_seqlock_read: its step splices (a typecheck() in it does nothing), and the loop's test
# `s.state != ss_done` holds at the step's switch, so its ss_done arm names no canary. a twin that
# writes the member first keeps the call
cat > "$ho/.sqlk.c" <<'SQLK'
enum ss_state { ss_done = 0, ss_lock, ss_lock_irqsave, ss_lockless };
struct ss_tmp { enum ss_state state; unsigned long data; int *lock; };
extern void __scoped_seqlock_bug(void); extern void kept(void);
extern unsigned long rbegin(void); extern int rretry(unsigned long); extern unsigned long lk(int *);
extern void ulk(int *); extern void work(long *); extern int pick(void);
#define typecheck(t, x) ({ t __d; __typeof__(x) __d2; (void) (&__d == &__d2); 1; })
static inline __attribute__((always_inline)) void cln(struct ss_tmp *s) { if (s->lock) ulk(s->lock); }
static inline __attribute__((always_inline)) void nxt(struct ss_tmp *s, int *l, enum ss_state t) {
  switch (s->state) {
  case ss_done: __scoped_seqlock_bug(); return;
  case ss_lock: case ss_lock_irqsave: s->state = ss_done; return;
  case ss_lockless: if (!rretry(s->data)) { s->state = ss_done; return; } break;
  }
  switch (t) {
  case ss_done: return;
  case ss_lock: case ss_lock_irqsave: s->lock = l; typecheck(unsigned long, s->data); s->data = lk(l); s->state = t; return;
  case ss_lockless: s->data = rbegin(); return;
  }
}
void f(int *l, long *out) {
  for (struct ss_tmp s __attribute__((cleanup(cln))) = { .state = ss_lockless, .data = rbegin() };
       s.state != ss_done; nxt(&s, l, ss_lock_irqsave))
    work(out);
}
int g(int *l) {
  struct ss_tmp s = { .state = ss_lock };
  if (s.state != ss_done) {
    s.state = pick();
    switch (s.state) { case ss_done: kept(); return 1; default: return 2; }
  }
  return 0;
}
SQLK
moonrun -c "$ho/.sqlk.c" -o "$ho/.sqlk.o" || fail "mooncc: the scoped seqlock program"
! grep -qa '__scoped_seqlock_bug' "$ho/.sqlk.o" || fail "a switch arm the loop's test excludes still names its call"
grep -qa 'kept' "$ho/.sqlk.o" || fail "a switch arm reached after the member's write lost its call"
echo "mooncc: a test's not-equal fact prunes the step's switch, a write ends it ok"
# pushq $sym: a sign-extended dword relocates as R_X86_64_32S
cat > "$ho/.p32s.c" <<'P32S'
void f(void) { unsigned long t; asm volatile("pushq $1f\n\tpopq %0\n1:" : "=r"(t)); }
P32S
moonrun -c "$ho/.p32s.c" -o "$ho/.p32s.o" || fail "mooncc: pushq \$1f"
readelf -rW "$ho/.p32s.o" | grep -q R_X86_64_32S || fail "pushq \$sym does not relocate as R_X86_64_32S"

# __int128 across compilers: SysV register pairs and rdx:rax answers, each side calling the other
$cc_g -O2 -ffreestanding -fno-stack-protector -fno-pie -c -o "$ho/.peer128.o" test/cc/abi128/peer.c \
  || fail "abi128: gcc could not build peer.c"
moonrun -o "$ho/.abi128" test/cc/abi128/host.c "$ho/.peer128.o" > "$ho/.abi128.log" 2>&1 \
  || { cat "$ho/.abi128.log" >&2; fail "abi128: mooncc could not build or link host.c"; }
"$ho/.abi128" > "$ho/.abi128.out" || { cat "$ho/.abi128.out" >&2; fail "abi128: mooncc and gcc disagree on SysV's __int128"; }

# gcc's thread-locals linked by mooncc: a pt_tls template (file bytes, zeros, 32-aligned), its
# local-exec reads and an initial-exec one relaxed, each thread a fresh copy; at -O0 and -O2
$cc_g -fno-pie -c -o "$ho/.tlsd.o" test/cc/tls/defs.c || fail "tls: gcc could not build defs.c"
for o in 0 2; do
  $cc_g -O$o -fno-pie -c -o "$ho/.tlsp$o.o" test/cc/tls/peer.c || fail "tls: gcc -O$o could not build peer.c"
  moonrun -no-pie -Wl,-z,noexecstack -o "$ho/.tls$o" test/cc/tls/host.c "$ho/.tlsp$o.o" "$ho/.tlsd.o" > "$ho/.tls.log" 2>&1 \
    || { cat "$ho/.tls.log" >&2; fail "tls: mooncc could not link gcc -O$o's thread-locals"; }
  "$ho/.tls$o" || fail "tls: gcc -O$o's thread-locals read wrong under mooncc's link and moonlibc (exit $?)"
done
readelf -lW "$ho/.tls2" | grep -q ' TLS ' || fail "tls: the link laid no PT_TLS"
readelf -lW "$ho/.tls2" | grep -q 'GNU_STACK .* RW  ' || fail "the link laid no PT_GNU_STACK rw"
# ..and with no libc call to pull the startup in, the template does
moonrun -o "$ho/.tlsb" test/cc/tls/bare.c "$ho/.tlsp2.o" "$ho/.tlsd.o" > "$ho/.tls.log" 2>&1 \
  || { cat "$ho/.tls.log" >&2; fail "tls: mooncc could not link bare.c"; }
"$ho/.tlsb" || fail "tls: a program calling no libc read its thread-locals wrong (exit $?)"
# ..mooncc's own, under either link, each compiler reading the other's
for o in 0 2; do
  moonrun -O$o -g -o "$ho/.tlso" test/cc/tls/own.c test/cc/tls/far.c > "$ho/.tls.log" 2>&1 \
    || { cat "$ho/.tls.log" >&2; fail "tls: mooncc -O$o could not build own.c"; }
  "$ho/.tlso" || fail "tls: mooncc -O$o's thread-locals read wrong (exit $?)"
  for f in own far; do
    moonrun -O$o -c -o "$ho/.tls$f.o" test/cc/tls/$f.c > "$ho/.tls.log" 2>&1 || { cat "$ho/.tls.log" >&2; fail "tls: mooncc -O$o -c $f.c"; }
    $cc_g -O$o -fno-pie -fno-stack-protector -c -o "$ho/.tlsg$f.o" test/cc/tls/$f.c || fail "tls: gcc -O$o could not build $f.c"
  done
  for f in own far; do
    moonrun -O$o -S -o "$ho/.tls$f.s" test/cc/tls/$f.c > "$ho/.tls.log" 2>&1 || { cat "$ho/.tls.log" >&2; fail "tls: mooncc -O$o -S $f.c"; }
  done
  $cc_g -no-pie -o "$ho/.tlsx" "$ho/.tlsown.s" "$ho/.tlsfar.s" -lpthread || fail "tls: gcc could not take mooncc's -S at -O$o"
  "$ho/.tlsx" || fail "tls: mooncc's -S reads wrong at -O$o (exit $?)"
  for p in "own gfar" "gown far"; do
    set -- $p
    $cc_g -no-pie -o "$ho/.tlsx" "$ho/.tls$1.o" "$ho/.tls$2.o" -lpthread || fail "tls: gcc could not link $p at -O$o"
    "$ho/.tlsx" || fail "tls: $p under gcc's link at -O$o (exit $?)"
    moonrun -no-pie -o "$ho/.tlsx" "$ho/.tls$1.o" "$ho/.tls$2.o" > "$ho/.tls.log" 2>&1 || { cat "$ho/.tls.log" >&2; fail "tls: mooncc could not link $p at -O$o"; }
    "$ho/.tlsx" || fail "tls: $p under mooncc's link at -O$o (exit $?)"
  done
done
# ..a plain read of a thread-local is refused at the link
printf 'extern int tl_ext;\nint main(void) { return tl_ext; }\n' > "$ho/.tlsplain.c"
moonrun -o "$ho/.tlsplain" "$ho/.tlsplain.c" "$ho/.tlsd.o" > "$ho/.tls.log" 2>&1 \
  && fail "tls: a plain read of gcc's thread-local linked"
grep -q link-tls-plain "$ho/.tls.log" || { cat "$ho/.tls.log" >&2; fail "tls: a plain read of a thread-local was not refused by name"; }
# ..and where it means nothing, by name
tlsno() {
  printf '%s\n' "$3" > "$ho/.tlsno.c"
  moonrun -t $1 -c -o "$ho/.tlsno.o" "$ho/.tlsno.c" > "$ho/.tls.log" 2>&1 && fail "tls: -t $1 took: $3"
  grep -q -- "$2" "$ho/.tls.log" || { cat "$ho/.tls.log" >&2; fail "tls: -t $1 did not name its refusal of: $3"; }; }
tlsno x64 "is 'static' or 'extern'" 'void f(void) { _Thread_local int x; }'
tlsno x64 "both thread-local and not" 'int x; extern _Thread_local int x;'
tlsno x64 "both thread-local and not" '_Thread_local int x; extern int x;'
tlsno x64 "on a function" '_Thread_local int f(void);'
tlsno x64 "on a typedef" 'typedef _Thread_local int T;'
tlsno x64 "on a typedef" 'void f(void) { typedef _Thread_local int T; }'
tlsno x64 "on a member" 'struct s { int a; _Thread_local int x; };'
tlsno x64 "on a parameter" 'int f(int a, __thread int x);'
tlsno x64 "initializer of 'p'" '_Thread_local int x; int *p = &x;'

# gcc's got loads linked by mooncc (-fPIC -fno-plt): a load from the slot relaxed to a lea, a call and
# a tail jump through it to direct ones, as ld does; at -O0 and -O2, and again from gcc's -S, whose
# -masm=intel twin assembles to the same object
for o in 0 2; do
  $cc_g -O$o -fPIC -fno-plt -c -o "$ho/.gotp$o.o" test/cc/got/peer.c || fail "got: gcc -O$o could not build peer.c"
  $cc_g -O$o -fPIC -fno-plt -S -o "$ho/.gotp$o.s" test/cc/got/peer.c || fail "got: gcc -O$o -S could not build peer.c"
  $cc_g -O$o -fPIC -fno-plt -S -masm=intel -o "$ho/.gotpi$o.s" test/cc/got/peer.c || fail "got: gcc -O$o -S -masm=intel could not build peer.c"
  moonrun -c -o "$ho/.gotps$o.o" "$ho/.gotp$o.s" > "$ho/.got.log" 2>&1 \
    || { cat "$ho/.got.log" >&2; fail "got: mooncc could not assemble gcc -O$o's got loads"; }
  moonrun -c -o "$ho/.gotpi$o.o" "$ho/.gotpi$o.s" > "$ho/.got.log" 2>&1 \
    || { cat "$ho/.got.log" >&2; fail "got: mooncc could not assemble gcc -O$o's intel got loads"; }
  cmp -s "$ho/.gotps$o.o" "$ho/.gotpi$o.o" || fail "got: gcc -O$o's intel -S assembled to another object than its at&t -S"
  for p in gotp gotps; do
    moonrun -o "$ho/.got$o" test/cc/got/host.c "$ho/.$p$o.o" > "$ho/.got.log" 2>&1 \
      || { cat "$ho/.got.log" >&2; fail "got: mooncc could not link $p -O$o's got loads"; }
    "$ho/.got$o" || fail "got: $p -O$o's got loads reach the wrong place under mooncc's link (exit $?)"
  done
done

# ms_abi across compilers: gcc's definitions and calls against mooncc's trampolines and shuffles
$cc_g -O2 -ffreestanding -fno-stack-protector -fno-pie -c -o "$ho/.peerms.o" test/cc/msabi/peer.c \
  || fail "msabi: gcc could not build peer.c"
moonrun -o "$ho/.msabi" test/cc/msabi/host.c "$ho/.peerms.o" > "$ho/.msabi.log" 2>&1 \
  || { cat "$ho/.msabi.log" >&2; fail "msabi: mooncc could not build or link host.c"; }
"$ho/.msabi"; b=$?
[ $b -eq 0 ] || fail "msabi: mooncc and gcc disagree on ms_abi (bits $b)"
# calls through function types against gcc's callees, and clang's where it is
for pc in "$cc_g" clang; do
  command -v ${pc%% *} > /dev/null 2>&1 || continue
  $pc -std=gnu17 -O2 -w -ffreestanding -fno-stack-protector -fno-pie -c -o "$ho/.fnptr.o" test/cc/fnptr/peer.c || fail "fnptr: $pc could not build peer.c"
  for o in "" -O2 -Os; do
    moonrun $o -o "$ho/.fnptr" test/cc/fnptr/host.c "$ho/.fnptr.o" > "$ho/.fnptr.log" 2>&1 || { cat "$ho/.fnptr.log" >&2; fail "fnptr: mooncc $o"; }
    "$ho/.fnptr"; b=$?
    [ $b -eq 42 ] || fail "fnptr: $o against $pc's object (check $b)"
  done
done
echo "fnptr: ours call the host's through every function type, -O0 -O2 -Os"

# the float fuzz at -Os too: its exit folds every result's bits
$cc_g -O0 -o "$ho/.f32g" test/cc/278-f32-fuzz.c && { "$ho/.f32g"; b=$?; } || fail "gcc on the float fuzz"
moonrun -Os -o "$ho/.f32" test/cc/278-f32-fuzz.c > /dev/null 2>&1 || fail "mooncc -Os the float fuzz"
"$ho/.f32"; a=$?
[ $a -eq $b ] || fail "float arithmetic -Os: ours $a gcc $b"

# -Os asks for less: a frame with exits and a helper called three times, t32, against plain
cat > "$ho/.osz.c" <<'EOF'
int g(int);
static int h(int a, int b) { int s = 0; for (int i = 0; i < a; i++) { if (i & 1) s += b * i; else s ^= a - i; } return s; }
int f(int a, int b, int c, int d) {
 int x = g(a); if (x) return x + b;
 int y = g(b + x); if (y > c) return y + x + d;
 int z = g(c + y); if (z < d) return z + y + x;
 return h(x, y) + h(y, z) + h(z, x) + z; }
EOF
moonrun -t t32 -c -o "$ho/.osz2.o" "$ho/.osz.c" > /dev/null 2>&1 || fail "mooncc -t t32 the size probe"
moonrun -t t32 -Os -c -o "$ho/.oszs.o" "$ho/.osz.c" > /dev/null 2>&1 || fail "mooncc -t t32 -Os the size probe"
a=$(wc -c < "$ho/.oszs.o"); b=$(wc -c < "$ho/.osz2.o")
[ "$a" -lt "$b" ] || fail "t32 -Os no smaller: $a bytes against $b"

# -Os: a static called once goes into its caller at any size the gate allows; one whose address
# is taken too stays laid and called
cat > "$ho/.once.c" <<'EOF'
int g(int);
static int one(int a, int b) { int s = 0; for (int i = 0; i < a; i++) { if (i & 1) s += g(b * i); else s ^= g(a - i); } return s; }
static int adr(int a, int b) { int s = 0; for (int i = 0; i < a; i++) { if (i & 1) s += g(b * i); else s ^= g(a - i); } return s; }
int (*keep)(int, int) = adr;
int f(int a, int b) { return one(a, b) + adr(b, a); }
EOF
moonrun -Os -c -o "$ho/.once.o" "$ho/.once.c" > /dev/null 2>&1 || fail "mooncc -Os the once probe"
nm "$ho/.once.o" | grep -q ' one$' && fail "-Os: a static called once kept its own copy"
nm "$ho/.once.o" | grep -q ' adr$' || fail "-Os: a static whose address is taken went"
# -O2 too, but not one called in a loop, nor one that calls setjmp; on a short-reach target
# (i386) not one past its oncebud either
cat > "$ho/.once2.c" <<'EOF'
int g(int);
static int one(int a, int b) { int s = 0; for (int i = 0; i < a; i++) { if (i & 1) s += g(b * i); else s ^= g(a - i); } return s; }
static int lup(int a, int b) { int s = 0; for (int i = 0; i < a; i++) { if (i & 1) s += g(b * i); else s ^= g(a - i); } return s; }
static int big(int a, int b) { long long t[5] = {0}; for (int i = 0; i < a; i++) { if (i & 1) t[i % 5] += g(b * i); else t[i % 5] ^= g(a - i); } return (int) (t[0] + t[4]); }
int setjmp(void *);
static int sj(int a, int b) { char j[8]; int s = setjmp(j); for (int i = 0; i < a; i++) { if (i & 1) s += g(b * i); else s ^= g(a - i); } return s; }
int f(int a, int b) { int s = one(a, b) + big(b, a); for (int k = 0; k < b; k++) s += lup(k, a); return s; }
int h(int a, int b) { return sj(a, b); }
EOF
moonrun -O2 -c -o "$ho/.once2.o" "$ho/.once2.c" > /dev/null 2>&1 || fail "mooncc -O2 the once probe"
nm "$ho/.once2.o" | grep -q ' one$' && fail "-O2: a static called once kept its own copy"
nm "$ho/.once2.o" | grep -q ' lup$' || fail "-O2: a static called once in a loop went in whole"
nm "$ho/.once2.o" | grep -q ' big$' && fail "-O2: a static called once with an array kept its own copy"
moonrun -t i386 -O2 -c -o "$ho/.once2i.o" "$ho/.once2.c" > /dev/null 2>&1 || fail "mooncc -t i386 -O2 the once probe"
nm "$ho/.once2i.o" | grep -q ' big$' || fail "-O2 i386: a static past oncebud went in whole"
nm "$ho/.once2.o" | grep -q ' sj$' || fail "-O2: a static that calls setjmp went in whole"
# ..nor into a caller with a musttail return, whose jump a spliced body's cells could block
cat > "$ho/.once3.c" <<'EOF'
struct g;
typedef struct g *(*vm)(struct g *);
struct g { vm k; unsigned char *p; int n; };
static void ks(unsigned char *o, int n) {
	unsigned st[16] = {1, 2, 3}; unsigned char b[64];
	for (int i = 0; i < n; i += 64) {
		for (int j = 0; j < 64; j++) st[j & 15] = st[j & 15] * 33 + j, b[j] = (unsigned char) st[j & 15];
		for (int j = 0; j < 64 && i + j < n; j++) o[i + j] ^= b[j]; } }
struct g *f(struct g *g) { ks(g->p, g->n); __attribute__((musttail)) return g->k(g); }
EOF
moonrun -O2 -c -o "$ho/.once3.o" "$ho/.once3.c" > /dev/null 2>&1 || fail "-O2: a static called once from a musttail caller broke its jump"
nm "$ho/.once3.o" | grep -q ' ks$' || fail "-O2: a static called once went into a musttail caller"

# a frame array read by index keeps t32's register-list frame, its slots off sp: no lone
# str.w lr,[sp,#-4]! opens it
printf 'int h(int *p, int n);\nint k(int *a, int n) { int t[100]; for (int i = 0; i < 100; i++) t[i] = a[i] + n; int s = 0; for (int i = 0; i < n; i++) s += h(t, i) * a[i]; return s + t[n %% 100]; }\n' > "$ho/.t2x.c"
moonrun -t t32 -c -o "$ho/.t2x.o" "$ho/.t2x.c" > /dev/null 2>&1 || fail "mooncc -t t32 a frame array by index"
[ "$(readelf -x .text "$ho/.t2x.o" | awk '/^  0x/ {print $2; exit}')" != "4df804ed" ] || fail "t32: a frame array by index keeps the old frame"

# a bl past its reach refuses the link, naming the callee: flash at 0x10000000 calling a function
# kept in ram at 0x20000000, as a board's xlink lays them, on both thumb cores
printf 'int far(void);\nint f(void) { return far() + 1; }\n' > "$ho/.farbl.c"
printf '__attribute__((section(".data"))) int far(void) { return 7; }\n' > "$ho/.farbr.c"
for t in t16 t32; do
  moonrun -t $t -c -o "$ho/.farbl.o" "$ho/.farbl.c" > /dev/null 2>&1 && moonrun -t $t -c -o "$ho/.farbr.o" "$ho/.farbr.c" > /dev/null 2>&1 \
    || fail "mooncc -t $t the far call"
  r=$(echo "(borrow 'holo) (: ps [\"$ho/.farbl.o\" \"$ho/.farbr.o\"] (puts (show (trap (_ \\ ldbare32 '$t [['at 0x10000000 'text 'rodata] ['at 0x20000000 'data 'bss]] (map (p \\ [p <>(uread p)]) ps) () () () @ _ 'linked) 0 (a \\ b \\ [a b])))))" | "$m" 2>&1)
  case "$r" in *link-range*far*) ;; *) fail "$t: a bl past its reach linked: $r" ;; esac
done

# a helper spliced at many sites costs its sites: four plain ones stay calls, four in a loop splice
cat > "$ho/.isite.c" <<'EOF'
int t[9];
static int h(int a, int b) { int s = t[a] + b, r = t[b] * a; t[a] = s ^ r; t[b] = s + r; return s - r + t[(a + b) & 7]; }
#ifdef L
int f(int n) { int s = 0; for (int i = 0; i < n; i++) s += h(i, 1) + h(i, 2) + h(i, 3) + h(i, 4); return s; }
#else
int f(int n) { return h(n, 1) + h(n, 2) + h(n, 3) + h(n, 4); }
#endif
EOF
for d in P L; do
  moonrun -D $d -c -o "$ho/.isite.o" "$ho/.isite.c" > /dev/null 2>&1 || fail "mooncc the site probe $d"
  moonrun -D $d -fno-inline -c -o "$ho/.isiten.o" "$ho/.isite.c" > /dev/null 2>&1 || fail "mooncc -fno-inline the site probe $d"
  a=$(wc -c < "$ho/.isite.o"); b=$(wc -c < "$ho/.isiten.o")
  case $d in
    P) [ "$a" -eq "$b" ] || fail "four plain sites spliced: $a bytes against $b out of line" ;;
    L) [ "$(objdump -d "$ho/.isite.o" | grep -c call)" = 0 ] || fail "four sites in a loop stayed calls" ;;
  esac
done

# a switch on a param too big to splice whole, called from an unrolled loop: each constant call
# splices its own case, and none stays a call
cat > "$ho/.kinl.c" <<'EOF'
#include <stdio.h>
static int side(int const *v, int k) {
 switch (k) {
  case 0: return v[2] + v[3];
  case 1: return 64 * v[3] - v[0];
  case 2: return 64 * v[3] + v[0];
  case 3: return 64 * v[3] - v[1];
  default: return 64 * v[3] + v[1]; } }
int in(int const *v) { int a = 1; for (int k = 0; k < 5; k++) a &= side(v, k) >= 0; return a; }
#ifndef ONLY
int main(void) { int const v[4][4] = { { 1, 2, 3, 4 }, { -300, 0, 1, 4 }, { 0, 300, 1, 4 }, { 0, 0, -9, 4 } };
 printf("%d %d %d %d\n", in(v[0]), in(v[1]), in(v[2]), in(v[3])); return 0; }
#endif
EOF
moonrun -D ONLY -c -o "$ho/.kinl.o" "$ho/.kinl.c" > /dev/null 2>&1 || fail "mooncc the unrolled switch probe"
[ "$(objdump -d "$ho/.kinl.o" | grep -c call)" = 0 ] || fail "an unrolled call on a constant stayed a call"
moonrun -o "$ho/.kinl" "$ho/.kinl.c" || fail "mooncc: the unrolled switch probe linked"
[ "$("$ho/.kinl")" = "1 0 0 0" ] || fail "an unrolled switch's constant splices answer wrong"
# under -Os a small counted loop stays a loop, unless its copies are what lets sra seat an array
printf 'int s8(int const *v) { int s = 0; for (int k = 0; k < 8; k++) s += v[k] * k; return s; }\n' > "$ho/.osu.c"
printf 'double h3(double const *v) { double a[3]; for (int k = 0; k < 3; k++) a[k] = v[k]; return a[0] * a[1] - a[2]; }\n' > "$ho/.osa.c"
for o in -O2 -Os; do for p in osu osa; do
  moonrun $o -c -o "$ho/.$p.o" "$ho/.$p.c" > /dev/null 2>&1 || fail "mooncc $o the $p unroll probe"
  n=$(objdump -d "$ho/.$p.o" | grep -c '	j[a-z]* ')
  case $o$p in
    -Ososu) [ "$n" -gt 0 ] || fail "-Os unrolled a plain counted loop" ;;
    *) [ "$n" = 0 ] || fail "mooncc $o left the $p probe's loop rolled" ;;
  esac
done; done
# ..and a param the body writes keeps its arg, never its constant
cat > "$ho/.kinlw.c" <<'EOF'
#include <stdio.h>
struct u64u { unsigned long long v; } __attribute__((packed, may_alias));
static unsigned long long rd(unsigned char const *p, unsigned k) { if (k == 8) return ((struct u64u const *)(p))->v;
 unsigned long long w = 0; while (k--) w = w << 8 | p[k]; return w; }
int main(void) { unsigned char d[12] = { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12 }; unsigned long long s = 0;
 for (int j = 0; j < 3; j++) s += rd(d + 4 * j, 4); printf("%llx\n", s); return 0; }
EOF
moonrun -o "$ho/.kinlw" "$ho/.kinlw.c" || fail "mooncc: a written param under a constant call"
[ "$("$ho/.kinlw")" = 1815120f ] || fail "a written param's constant splice answers wrong"

# a local struct braced or member-named, an array member unnamed, splits into its members:
# the brace's values land, the rest read zero
cat > "$ho/.srsb.c" <<'EOF'
#include <stdio.h>
struct va { float x, y, z, w, a[3]; };
struct ip { int p, q, r; long s; };
static int n;
static int bump(int k) { return n += k; }
static float sd(struct va const *v, int k) { switch (k) { case 0: return v->z + v->w; case 1: return v->w - v->x; default: return v->w + v->y; } }
static int f1(float x, float w) { struct va const v = { .x = x, .w = w }; int in = 0; for (int k = 0; k < 3; k++) in = in * 2 + (sd(&v, k) >= 0); return in; }
static long f2(int a) { struct ip u = { a, bump(3) }; u.r += 2; return u.p * 100 + u.q * 10 + u.r + u.s; }
static long f3(int a) { struct ip u = { .q = a, 5, .p = bump(1) }; return u.p * 1000 + u.q * 100 + u.r * 10 + u.s; }
static long f4(int a) { struct ip u = { .s = a }; for (int i = 0; i < 3; i++) u.s += u.p + i; return u.s; }
static float f5(float x) { struct va v = { x, 2, 3, 4 }; v.a[1] = 9; return v.x + v.a[1] + v.a[0]; }
int main(void) {
 printf("%d %d %d\n", f1(1, 2), f1(-5, 2), f1(3, -1));
 long a2 = f2(7); long a3 = f3(4); long a4 = f4(6); float a5 = f5(1.5f);
 printf("%ld %ld %ld %g n=%d\n", a2, a3, a4, a5, n);
 return 0; }
EOF
moonrun -o "$ho/.srsb" "$ho/.srsb.c" || fail "mooncc the braced struct probe"
[ "$("$ho/.srsb" | tr '\n' '|')" = "7 7 0|732 4450 9 10.5 n=4|" ] || fail "a braced local struct split into members answers wrong"
# ..but a brace that reads its own struct, as of_property_for_each_u32's does, keeps it whole
cat > "$ho/.srsi.c" <<'EOF'
#include <stdio.h>
static int const tb[4] = { 3, 5, 7, 0 };
static int const *nx(int const *b, int const *at, int *k) { at = at ? at + 1 : b; if (!*at) return 0; *k = *at; return at; }
int main(void) { int s = 0, key;
 for (struct { int const *prop; int const *item; } _it = { tb, nx(_it.prop, 0, &key) }; _it.item; _it.item = nx(_it.prop, _it.item, &key)) s += key;
 printf("%d\n", s); return 0; }
EOF
moonrun -o "$ho/.srsi" "$ho/.srsi.c" || fail "mooncc a brace that reads its own struct"
[ "$("$ho/.srsi")" = 15 ] || fail "a brace that reads its own struct answers wrong"

# a BUG_ON folded false loses its brk and label, so its __bug_table row must go too,
# or the object names a label it never lays
bug='asm volatile (".pushsection __bug_table,\"aw\"; .align 2; 14470: .long 14471f - .; .popsection; 14471: brk 0x800");'
printf 'int f(void){ const int len = 0; if (0 < len) { %s } return 1; }\n' "$bug" > "$ho/.bugd.c"
printf 'int f(int n){ if (n) { %s } return 1; }\n' "$bug" > "$ho/.bugl.c"
moonrun -t a64 -c "$ho/.bugd.c" -o "$ho/.bugd.o" || fail "mooncc -t a64 a dead BUG asm"
moonrun -t a64 -c "$ho/.bugl.c" -o "$ho/.bugl.o" || fail "mooncc -t a64 a live BUG asm"
! grep -q 'l14471' "$ho/.bugd.o" || fail "a dead BUG asm's __bug_table row names its removed label"
grep -q '__bug_table' "$ho/.bugl.o" || fail "a live BUG asm lost its __bug_table row"

# an inline helper whose local's address goes only to an overflow builtin is spliced and
# leaves no body; one passing that address to a call stays a call
printf 'extern void *big(unsigned long);\nstatic inline void *karr(unsigned long n, unsigned long s) { unsigned long b; if (__builtin_mul_overflow(n, s, &b)) return 0; return big(b); }\nvoid *f(void) { return karr(4, 8); }\n' > "$ho/.ovf.c"
printf 'extern void sink(long *);\nstatic inline long kesc(long x) { long b = x; sink(&b); return b; }\nlong g(void) { return kesc(3); }\n' > "$ho/.esc.c"
moonrun -c "$ho/.ovf.c" -o "$ho/.ovf.o" || fail "mooncc an overflow builtin's &local"
moonrun -c "$ho/.esc.c" -o "$ho/.esc.o" || fail "mooncc an escaping &local"
! grep -q 'karr' "$ho/.ovf.o" || fail "an inline helper whose &local goes only to __builtin_mul_overflow was not spliced"
grep -q 'kesc' "$ho/.esc.o" || fail "an inline helper handing its &local to a call was spliced"

# the size gate weighs structure: long names and __builtin_expect(!!(..)) do not bar a splice
printf 'extern void *slow_path_allocator(unsigned long, unsigned);\nstatic inline _Bool must_check_overflow_of_the_product(_Bool o) { return __builtin_expect(!!(o), 0); }\nstatic inline void *kmalloc_array_noprof_like_helper(unsigned long number_of_elements, unsigned long size_of_each, unsigned allocation_flags) { unsigned long total_bytes_requested; if (__builtin_expect(!!(must_check_overflow_of_the_product(__builtin_mul_overflow(number_of_elements, size_of_each, &total_bytes_requested))), 0)) return ((void *)0); return slow_path_allocator(total_bytes_requested, allocation_flags); }\nvoid *f(void) { return kmalloc_array_noprof_like_helper(4, 8, 1); }\n' > "$ho/.wgt.c"
moonrun -c "$ho/.wgt.c" -o "$ho/.wgt.o" || fail "mooncc a long-named inline helper"
! grep -q 'kmalloc_array_noprof_like_helper' "$ho/.wgt.o" || fail "a small inline helper with long names was not spliced"
# a constant size through the overflow builtin reaches __builtin_constant_p spliced: only the constant path is laid
printf 'typedef unsigned long size_t;\nextern void *slow(size_t); extern void *fast(size_t);\nstatic inline __attribute__((always_inline)) void *km(size_t size) { if (__builtin_constant_p(size) && size) return fast(size); return slow(size); }\nstatic inline void *ka(size_t n, size_t s) { size_t b; if (__builtin_mul_overflow(n, s, &b)) return 0; return km(b); }\nlong *gp;\nvoid *f(void) { return ka(3, sizeof(*gp)); }\n' > "$ho/.kca.c"
moonrun -c "$ho/.kca.c" -o "$ho/.kca.o" || fail "mooncc kcalloc's constant size"
grep -q 'fast' "$ho/.kca.o" && ! grep -q 'slow' "$ho/.kca.o" || fail "a constant size through an overflow builtin did not reach __builtin_constant_p"
# FIELD_PREP's shape: a constant mask four always_inline calls deep folds its check away, no copy laid
cat > "$ho/.bfm.c" <<'CEOF'
typedef unsigned long long u64;
extern void __bad_mask(void);
static inline __attribute__((always_inline)) u64 fmul(u64 f) { if ((f | (f - 1)) & ((f | (f - 1)) + 1)) __bad_mask(); return f & -f; }
static inline __attribute__((always_inline)) u64 fmask(u64 f) { return f / fmul(f); }
static inline __attribute__((always_inline)) u64 enc(u64 v, u64 f) { return (v & fmask(f)) * fmul(f); }
static inline __attribute__((always_inline)) u64 repl(u64 o, u64 v, u64 f) { return (o & ~f) | enc(v, f); }
u64 rd(u64 p, u64 n) { return repl(p, n, 0xf800); }
CEOF
moonrun -c "$ho/.bfm.c" -o "$ho/.bfm.o" || fail "mooncc FIELD_PREP's shape"
! grep -q '__bad_mask' "$ho/.bfm.o" || fail "a constant mask four always_inline calls deep kept its __bad_mask"
# btf_parse_base's shape: a static whose constant test returns early is judged as it splices, the
# goto tail past the return cut, and the section bounds it never reads go with it
cat > "$ho/.btf.c" <<'CEOF'
extern char __start_BTF[], __stop_BTF[];
extern void *kz(unsigned long);
extern int hdr(void *);
static void *base(const char *name, void *data, unsigned size)
{
  void *b = 0;
  int err;
  if (!0)
    return (void *)-2L;
  b = kz(size);
  if (!b) { err = -12; goto out; }
  err = hdr(data);
  if (err) goto out;
  return b;
out:
  return (void *)(long)err;
}
void *vml(void) { return base("vmlinux", __start_BTF, __stop_BTF - __start_BTF); }
void *oth(void *d, unsigned n) { return base(".BTF.base", d, n); }
CEOF
moonrun -c "$ho/.btf.c" -o "$ho/.btf.o" || fail "mooncc btf_parse_base's shape"
! grep -q '_BTF' "$ho/.btf.o" || fail "a call whose callee returns early on a constant kept the section bounds it never reads"

# a jump label: its "i" operand is constant only once spliced, and its asm goto target,
# named only by __jump_table, stays laid. held to gcc -O2 (-O0 refuses the "i")
cat > "$ho/.jl.c" <<'CEOF'
struct static_key { int enabled; };
struct static_key key_a;
struct jent { int code, target; long key; };
extern struct jent __start___jump_table[], __stop___jump_table[];
static inline __attribute__((__always_inline__)) int sb(struct static_key *const key, const _Bool branch)
{
  char *k = &((char *)key)[branch];
  asm goto("1: nop\n\t.pushsection __jump_table, \"aw\"\n\t.align 8\n\t"
           ".long 1b - ., %l[yes] - .\n\t.quad %c0 - .\n\t.popsection\n\t"
           : : "i"(k) : : yes);
  return 0;
yes:
  return 1;
}
int main(void)
{
  struct jent *e = __start___jump_table;
  if (sb(&key_a, 1)) return 9;                      /* the nop falls through */
  if (__stop___jump_table - e != 1) return 1;
  if ((char *)&e->key + e->key != (char *)&key_a + 1) return 2;
  return 0;
}
CEOF
moonrun "$ho/.jl.c" -o "$ho/.jl" || fail "mooncc a spliced jump label"
"$ho/.jl" || fail "a spliced jump label's table or target is wrong (exit $?)"
$cc_g -O2 -o "$ho/.jlg" "$ho/.jl.c" && { "$ho/.jlg" || fail "gcc -O2 disagrees on the jump-label law (exit $?)"; }

# -- setjmp: a volatile local changed after it keeps its value
# a fn calling setjmp keeps nothing in callee-saved registers (C11 7.13.2.1); exit counts the checks held
cat > "$ho/.sj.c" <<'CEOF'
#include <setjmp.h>

static jmp_buf jb;
static jmp_buf jb2;

static void bounce(int v) { longjmp(jb, v); }
static void bounce2(int v) { longjmp(jb2, v); }

static int here(void) {
  volatile int hops = 0;
  if (setjmp(jb) == 0) { hops++; longjmp(jb, 1); }
  return hops == 1;
}

static int callee(void) {
  volatile int n = 10;
  volatile unsigned long acc = 0;
  int r = setjmp(jb);
  acc += (unsigned long)r;
  if (r < 3) { n++; bounce(r + 1); }
  return n == 13 && acc == 6;
}

static int other(void) {
  volatile int hops = 0;
  volatile long big = 1;
  if (setjmp(jb2) == 0) { hops = 7; big <<= 20; bounce2(2); }
  return hops == 7 && big == 1L << 20;
}

/* many live names around the call: more than the registers that survive it */
static int crowd(int k) {
  volatile int a = k, b = k + 1, c = k + 2, d = k + 3, e = k + 4, f = k + 5, g = k + 6;
  if (setjmp(jb) == 0) { a += 10; b += 10; c += 10; d += 10; e += 10; f += 10; g += 10; bounce(1); }
  return a + b + c + d + e + f + g == 7 * k + 21 + 70;
}

/* a store just ahead of the longjmp, read only after the second return */
static int __attribute__((noinline)) direct(void) {
  volatile int x = 1;
  if (setjmp(jb)) return x;
  x = 2;
  longjmp(jb, 1);
}

int main(void) {
  return here() + callee() + other() + crowd(5) + (direct() == 2);
}
CEOF
moonrun "$ho/.sj.c" -o "$ho/.sj" || fail "mooncc the setjmp law"
"$ho/.sj"; st=$?
[ $st -eq 5 ] || fail "a volatile local across setjmp lost its value ($st of 5 held)"
$cc_g -O2 -o "$ho/.sjg" "$ho/.sj.c" && { "$ho/.sjg"; [ $? -eq 5 ] || fail "gcc -O2 disagrees on the setjmp law"; }

# -- -std=: the dialect rail (struct labels)
# gcc cannot read a struct label, so the oracle is the label-free twin: same size and offsets
cat > "$ho/.lbl.c" <<'EOF'
#include <stdio.h>
#include <stddef.h>
struct S { int a; hdr: long b; int c; tail: };
union  U { top: int x; long y; };
int main(void) {
  struct S s;
  if ((void*)s.hdr != (void*)&s.b) return 1;     /* the label IS the address -- no & to write */
  if (offsetof(struct S,tail) != (int)sizeof(struct S)) return 2;  /* trailing: one past the OBJECT */
  printf("%d %d %d %d %d\n", (int)sizeof(struct S), (int)offsetof(struct S,a),
         (int)offsetof(struct S,b), (int)offsetof(struct S,c), (int)sizeof(union U));
  return 0; }
EOF
cat > "$ho/.lblg.c" <<'EOF'
#include <stdio.h>
#include <stddef.h>
struct S { int a; long b; int c; };
union  U { int x; long y; };
int main(void) {
  printf("%d %d %d %d %d\n", (int)sizeof(struct S), (int)offsetof(struct S,a),
         (int)offsetof(struct S,b), (int)offsetof(struct S,c), (int)sizeof(union U));
  return 0; }
EOF
# no flag: moon is the default dialect
moonrun -o "$ho/.lbl" "$ho/.lbl.c" > /dev/null 2>&1 || fail "struct labels did not compile by default"
a=$("$ho/.lbl"); ra=$?
$cc_g -O0 -o "$ho/.lblg" "$ho/.lblg.c" > /dev/null 2>&1 && b=$("$ho/.lblg")
[ $ra -eq 0 ] || fail "struct labels: the labelled program refused itself (exit $ra)"
[ "$a" = "$b" ] || fail "struct labels changed the layout (ours [$a] gcc [$b])"
moonrun -std=moon -c -o /dev/null "$ho/.lbl.c" > /dev/null 2>&1 || fail "-std=moon refused its own extension"
# c is the fence: strict C takes no extension, and an unknown -std= refuses
moonrun -std=c -c -o /dev/null "$ho/.lbl.c" > /dev/null 2>&1 && fail "a struct label was accepted under -std=c"
moonrun -std=c11 -c -o /dev/null "$ho/.lbl.c" > /dev/null 2>&1 && fail "a struct label was accepted under -std=c11"
moonrun -std=nosuchlang -c -o /dev/null "$ho/.cc1.c" > /dev/null 2>&1 && fail "an unknown -std= was tolerated"
moonrun -std=holyc -c -o /dev/null "$ho/.cc1.c" > /dev/null 2>&1 && fail "-std=holyc was accepted -- it names a dialect we do not read"
moonrun -std=c -c -o /dev/null "$ho/.cc1.c" > /dev/null 2>&1 || fail "-std=c refused a plain C file"
# no function returns a function or an array (C11 6.7.6.3p1); a function pointer, a pointer to a
# typedef'd function type and an array of function pointers still declare
printf 'int inc(int x){ return x + 1; }\nint (pick(int w))(int) { return inc; }\n' > "$ho/.frf.c"
printf 'int (f2(void))[3];\n' > "$ho/.fra.c"
printf 'typedef int F(int);\nF *g(void);\nint (*h(void))(int);\nint (*a[3])(void);\n' > "$ho/.frp.c"
moonrun -c -o /dev/null "$ho/.frf.c" > /dev/null 2>&1 && fail "a function returning a function was accepted"
moonrun -c -o /dev/null "$ho/.fra.c" > /dev/null 2>&1 && fail "a function returning an array was accepted"
moonrun -c -o /dev/null "$ho/.frp.c" > /dev/null 2>&1 || fail "function pointers in a declarator were refused"
moonrun -std=gnu11 -c -o /dev/null "$ho/.cc1.c" > /dev/null 2>&1 || fail "-std=gnu11 refused a plain C file"
echo "mooncc: -std= is a rail (moon is the default and lays gcc's own layout; c fences the extensions out; an unknown one refuses)"

# -- bool, and the GNU C a __GNUC__ 8 claim owes
# bool/true/false are bare in C23 alone; before it they are plain names a source defines itself
printf 'enum { false = 0, true = 1 };\ntypedef _Bool bool;\nint f(bool b) { return b ? true : false; }\n' > "$ho/.bool.c"
moonrun -c -o /dev/null "$ho/.bool.c" > /dev/null 2>&1 || fail "the moon dialect kept bool/true/false predefined"
moonrun -std=gnu11 -c -o /dev/null "$ho/.bool.c" > /dev/null 2>&1 || fail "-std=gnu11 kept true/false predefined"
moonrun -std=c11 -c -o /dev/null "$ho/.bool.c" > /dev/null 2>&1 || fail "-std=c11 kept true/false predefined"
printf 'bool f(void) { return true; }\n' > "$ho/.bool.c"
moonrun -std=c23 -c -o /dev/null "$ho/.bool.c" > /dev/null 2>&1 || fail "-std=c23 lost bare bool"
printf '#include <stdbool.h>\nbool f(void) { return true; }\n' > "$ho/.bool.c"
moonrun -std=c11 -c -o /dev/null "$ho/.bool.c" > /dev/null 2>&1 || fail "<stdbool.h> did not lay bool under -std=c11"
# an attribute whose skip changes the code refuses by name
for a in 'vector_size(16)' 'mode(DI)' naked 'ifunc("r")'; do
  printf 'int f(void) __attribute__((%s));\n' "$a" > "$ho/.attr.c"
  moonrun -c -o /dev/null "$ho/.attr.c" 2>&1 | grep -q "is not carried out" || fail "__attribute__(($a)) was skipped"
done
# #pragma pack refuses an operand it does not read
printf '#pragma pack(3)\nstruct s { char c; int i; };\n' > "$ho/.attr.c"
moonrun -c -o /dev/null "$ho/.attr.c" 2>&1 | grep -q "is not one mooncc reads" || fail "#pragma pack(3) was taken"
printf 'typedef union { char *p; short s; } u __attribute__((transparent_union));\n' > "$ho/.attr.c"
moonrun -c -o /dev/null "$ho/.attr.c" 2>&1 | grep -q "a transparent union wants" || fail "a mixed transparent union was taken"
# atomics refuse by name: a generic form, a width past the exclusives, armv6-m's read-modify-write
printf 'struct t { char c[3]; };\nvoid f(struct t *p, struct t *r) { __atomic_load(p, r, 5); }\n' > "$ho/.attr.c"
moonrun -c -o /dev/null "$ho/.attr.c" 2>&1 | grep -q "__atomic_load is not carried out" || fail "a generic __atomic_load of 3 bytes was taken"
printf 'int f(char *p) { return __atomic_fetch_add(p, 1, 5); }\n' > "$ho/.attr.c"
moonrun -t mips -c -o /dev/null "$ho/.attr.c" 2>&1 | grep -q "mips: no __atomic_fetch_add of a 1-byte object" || fail "a byte atomic add was laid on mips"
printf 'int f(int *p) { return __sync_fetch_and_add(p, 1); }\n' > "$ho/.attr.c"
moonrun -t t16 -c -o /dev/null "$ho/.attr.c" 2>&1 | grep -q "t16: no __sync_fetch_and_add of a 4-byte object" || fail "an atomic add was laid on t16"
# a later declarator's parameters are read as the first's: an unknown type or a bare name list refuses
printf 'int a(int), b(int, sigset_t const *);\n' > "$ho/.attr.c"
moonrun -c -o /dev/null "$ho/.attr.c" 2>&1 | grep -q "unknown type name 'sigset_t'" || fail "a later declarator took an unknown type"
printf 'struct s { int a, m(foo_t); };\n' > "$ho/.attr.c"
moonrun -c -o /dev/null "$ho/.attr.c" 2>&1 | grep -q "parameter names without types in a declaration of 'm'" || fail "a member took a bare name list"
printf 'int a, b(1 2);\n' > "$ho/.attr.c"
moonrun -c -o /dev/null "$ho/.attr.c" > /dev/null 2>&1 && fail "a later declarator took a parameter list it cannot read"
# the first declarator alike; a K&R definition still reads its name list
printf 'int b(sigset_t const *);\n' > "$ho/.attr.c"
moonrun -c -o /dev/null "$ho/.attr.c" 2>&1 | grep -q "unknown type name 'sigset_t'" || fail "a first declarator's unknown type was a bare parse error"
printf 'int b(foo), c;\n' > "$ho/.attr.c"
moonrun -c -o /dev/null "$ho/.attr.c" 2>&1 | grep -q "parameter names without types in a declaration of 'b'" || fail "a first declarator took a bare name list"
printf 'int f(a, b) int a; char *b; { return a + *b; }\nint g(a) { return a; }\n' > "$ho/.attr.c"
moonrun -c -o /dev/null "$ho/.attr.c" > /dev/null 2>&1 || fail "a K&R definition was refused"
# an _Atomic it cannot access whole refuses by name
for row in 'x64|struct p { char c[9]; }; _Atomic struct p x;|x64: no 16-byte _Atomic object' \
           'x64|struct p { long a, b; }; _Atomic struct p x;|x64: no 16-byte _Atomic object' \
           't32|struct p { char c[5]; }; _Atomic struct p x;|t32: no 8-byte _Atomic object' \
           'x64|struct p { int a; }; int f(_Atomic struct p x);|an _Atomic struct or union as a parameter or a return is not carried out' \
           'x64|struct p { int a; }; _Atomic struct p f(void);|an _Atomic struct or union as a parameter or a return is not carried out' \
           'x64|struct p { int a; }; _Atomic struct p (*f)(void);|an _Atomic struct or union as a parameter or a return is not carried out' \
           'x64|struct p; _Atomic struct p *x;|_Atomic on an incomplete struct or union' \
           'x64|_Atomic float _Complex x;|_Atomic on a complex type is not carried out' \
           'x64|struct p { int a; }; _Atomic struct p x; void f(void) { x.a = 1; }|a member of an _Atomic struct or union is not reached alone' \
           'x64|struct p { int a; }; int f(_Atomic struct p *x) { return x->a; }|a member of an _Atomic struct or union is not reached alone' \
           'x64|_Atomic(int[3]) x;|_Atomic on an array' 'x64|_Atomic __int128 x;|x64: no 16-byte _Atomic object' \
           't32|_Atomic long long x;|t32: no 8-byte _Atomic object'; do
  why=${row##*|}; src=${row#*|}; printf '%s\n' "${src%|*}" > "$ho/.attr.c"
  moonrun -t "${row%%|*}" -c -o /dev/null "$ho/.attr.c" 2>&1 | grep -qF "$why" || fail "not refused with '$why'"
done
# a name no type holds, opening a declaration anywhere, is named
for src in 'foo_t x;' 'static const foo_t *x;' 'foo_t f(void) { return 0; }' 'struct s { int a; foo_t x; };' \
           'int f(void) { foo_t x = 1; return x; }' 'int f(void) { int a; static foo_t x; return 0; }' \
           'int f(void) { for (foo_t i = 0; ; ) ; }'; do
  printf '%s\n' "$src" > "$ho/.attr.c"
  moonrun -c -o /dev/null "$ho/.attr.c" 2>&1 | grep -q "unknown type name 'foo_t'" || fail "an unknown type went unnamed: $src"
done
# ..and two names that open none are not
for src in 'enum e { foo_t b };' 'int f(int a) { return foo_t a; }' 'int a[] = { foo_t b };'; do
  printf '%s\n' "$src" > "$ho/.attr.c"
  moonrun -c -o /dev/null "$ho/.attr.c" 2>&1 | grep -q "parse error near" || fail "two names were read as a declaration: $src"
done
# gcc's nested functions refuse by name; a block's prototype does not
printf 'int f(void) { int g(int a) { return a; } return g(1); }\n' > "$ho/.attr.c"
moonrun -c -o /dev/null "$ho/.attr.c" 2>&1 | grep -q "nested function 'g' is not supported" || fail "a nested function was not named"
printf 'int f(void) { int g(int a), h(void); return g(1) + h(); }\n' > "$ho/.attr.c"
moonrun -c -o /dev/null "$ho/.attr.c" > /dev/null 2>&1 || fail "a block's prototype was refused"
# a mode it cannot lay, or cannot place, refuses
printf 'typedef float tf __attribute__((mode(TF)));\n' > "$ho/.attr.c"
moonrun -c -o /dev/null "$ho/.attr.c" 2>&1 | grep -q "mode(TF))) is not carried out" || fail "mode(TF) was taken"
printf 'typedef int *pi __attribute__((mode(SI)));\n' > "$ho/.attr.c"
moonrun -c -o /dev/null "$ho/.attr.c" 2>&1 | grep -q "on a pointer, array or function declarator" || fail "a mode on a pointer was taken"
printf 'int a __attribute__((mode(DI))), b;\n' > "$ho/.attr.c"
moonrun -c -o /dev/null "$ho/.attr.c" 2>&1 | grep -q "on a declaration of several declarators" || fail "a mode on one of two declarators was taken"
# a part laid over a member an expression set has nothing to fold into: it refuses (449-desigover
# holds the parts that lay)
printf 'struct p { int x, y; }; struct r { struct p a, b; };\nint f(struct p q) { struct r v = { .a = q, .a.y = 9 }; return v.a.x; }\n' > "$ho/.attr.c"
moonrun -c -o /dev/null "$ho/.attr.c" > /dev/null 2>&1 && fail "a part over a member an expression set was laid"
# a scalar takes one brace (452-bracescalar holds those); a second is refused, as gcc does
printf 'int a[2] = { {{4}}, 5 };\n' > "$ho/.attr.c"
moonrun -c -o /dev/null "$ho/.attr.c" > /dev/null 2>&1 && fail "a scalar in two braces was laid"
printf 'enum e { A = 300 } __attribute__((mode(byte)));\n' > "$ho/.attr.c"
moonrun -c -o /dev/null "$ho/.attr.c" 2>&1 | grep -q "does not fit the enum" || fail "an enum too wide for its mode was taken"
# -E spaces as gcc does: where the source did, or where two tokens would paste
cat > "$ho/.esp.c" <<'EOF'
#define P +
#define X Wno
#define CAT(a, b) a ## b
#define NEG(x) -x
-Wno-cast-qual
-X-cast-qual
a+ +b P+ P P x->y a-- -1 1.e+5 0x1p-3 L"wide" 'c'
CAT(-, -) NEG(-1) NEG(x)
f(a,b) [i] {x;} a/ /b  a/ *b
EOF
cat > "$ho/.esp.want" <<'EOF'
-Wno-cast-qual
-Wno-cast-qual
a+ +b + + + + x->y a-- -1 1.e+5 0x1p-3 L"wide" 'c'
-- - -1 -x
f(a,b) [i] {x;} a/ /b a/ *b
EOF
moonrun -E "$ho/.esp.c" | grep -v '^#' | grep -v '^$' | cmp -s - "$ho/.esp.want" || fail "-E spaced tokens gcc keeps joined"
# a pp-number runs through its dots, and a comment a directive drops is one space (a linker script's)
printf '#define TP *(a)/* c */\t\\\n }\nLINUX_2.6.39 { TP\nb = 1..2; c = 1.5.2.x; d = 2.6 .39;\n' > "$ho/.ppn.S"
printf 'LINUX_2.6.39 { *(a) }\nb = 1..2; c = 1.5.2.x; d = 2.6 .39;\n' > "$ho/.ppn.want"
moonrun -E -P -C "$ho/.ppn.S" | grep -v '^$' | cmp -s - "$ho/.ppn.want" || fail "-E split a pp-number at a dot, or lost a dropped comment's space"
mkdir -p "$ho/.once"
printf '#pragma once\nstruct once { int a; };\n' > "$ho/.once/h.h"
printf '#include "h.h"\n#include "h.h"\nint main(void) { return sizeof (struct once); }\n' > "$ho/.once/m.c"
[ "$(moonrun -E "$ho/.once/m.c" | grep -c 'struct once {')" = 1 ] || fail "#pragma once read the header twice"
mkdir -p "$ho/.once/b"
printf '#include "h.h"\n#include "b/../h.h"\n#include "./h.h"\nint main(void) { return sizeof (struct once); }\n' > "$ho/.once/m2.c"
[ "$(moonrun -E "$ho/.once/m2.c" | grep -c 'struct once {')" = 1 ] || fail "#pragma once read a header twice by two spellings"
# one header by an absolute source dir and a relative -I: the key is the file, from /
oa=$(cd "$ho/.once" && pwd); orel=${oa#$PWD/}
printf '#include "h.h"\n#include <h.h>\nint main(void) { return sizeof (struct once); }\n' > "$ho/.once/m3.c"
[ "$(moonrun -I "$orel" -E "$oa/m3.c" | grep -c 'struct once {')" = 1 ] || fail "#pragma once read a header twice, absolute and relative"
# -E on a .S defines __ASSEMBLER__, as -c on it does
printf '#ifdef __ASSEMBLER__\nmovl $1, %%eax\n#endif\n' > "$ho/.asm.S"
moonrun -E "$ho/.asm.S" | grep -q 'movl' || fail "-E on a .S left __ASSEMBLER__ undefined"
# -include reads its header first, after every -D, a relative one found from the cwd
printf '#define INCV (INCD + 1)\n' > "$ho/.inc.h"
printf 'int main(void) { return INCV; }\n' > "$ho/.inc.c"
moonrun -E -DINCD=6 -include "$ho/.inc.h" "$ho/.inc.c" | grep -q 'return (6 + 1);' || fail "-include did not read its header first, after -D"
moonrun -c -DINCD=6 -include "$ho/.inc.h" -o "$ho/.inc.o" "$ho/.inc.c" || fail "-c refused an -include"
printf '#ifdef INCV\nmovl $1, %%eax\n#endif\n' > "$ho/.inc.S"
moonrun -c -include "$ho/.inc.h" -o "$ho/.inc.o" "$ho/.inc.S" && objdump -d "$ho/.inc.o" | grep -q 'mov  *\$0x1,%eax' || fail "-include did not reach a .S"
# __BASE_FILE__ names the source, from a header too
printf 'const char *hb = __BASE_FILE__;\n' > "$ho/.bf.h"
printf '#include ".bf.h"\nconst char *b = __BASE_FILE__;\n' > "$ho/.bf.c"
[ "$(moonrun -E "$ho/.bf.c" | grep -c "= \"$ho/.bf.c\";")" -eq 2 ] || fail "__BASE_FILE__ did not name the source"
moonrun -c -o "$ho/.used.o" test/cc/230-gnuc.c > /dev/null 2>&1 || fail "230-gnuc did not compile"
nm "$ho/.used.o" | grep -q " t kept$" || fail "a used static function was swept"
nm "$ho/.used.o" | grep -q " T thrice$" || fail "gnu_inline's plain inline laid no external definition"
echo "mooncc: GNU C 8 -- bool by dialect, refused attributes named, -E's spacing, the atomics' refusals, mode's refusals, #pragma pack's refusals, #pragma once, used, gnu_inline"

# -- the flags that change the code
# -fshort-wchar: wchar_t and L"" are 16-bit, held to gcc's
cat > "$ho/.sw.c" <<'EOF'
#include <stddef.h>
int main(void) {
  const unsigned short *w = (const unsigned short *) L"h\U0001F600";
  return (int) sizeof (wchar_t) * 10 + (int) (sizeof L"ab" / sizeof (wchar_t)) + (w[1] == 0xd83d && w[2] == 0xde00 && w[3] == 0) * 100; }
EOF
moonrun -fshort-wchar -o "$ho/.sw" "$ho/.sw.c" > /dev/null 2>&1 || fail "-fshort-wchar compile"
"$ho/.sw"; a=$?
$cc_g -O0 -fshort-wchar -o "$ho/.swg" "$ho/.sw.c" > /dev/null 2>&1 && "$ho/.swg"; b=$?
[ $a -eq 123 ] && [ $a -eq $b ] || fail "-fshort-wchar (ours $a gcc $b, want 123)"
# the prefix maps strip the build path from __FILE__ and __BASE_FILE__, a header's __FILE__ too
mkdir -p "$ho/.mpm/sub"
printf 'static const char *hf(void) { return __FILE__; }\n' > "$ho/.mpm/sub/h.h"
printf '#include "h.h"\nconst char *fl(void) { return __FILE__; }\nconst char *bf(void) { return __BASE_FILE__; }\nconst char *hl(void) { return hf(); }\n' > "$ho/.mpm/sub/f.c"
dir=$(cd "$ho/.mpm" && pwd)
for fl in -fmacro-prefix-map -ffile-prefix-map; do
  moonrun -c $fl="$dir/=" -o "$ho/.mpm/f.o" "$dir/sub/f.c" > /dev/null 2>&1 || fail "$fl compile"
  strings "$ho/.mpm/f.o" | grep -qx "sub/f.c" || fail "$fl: __FILE__ is not sub/f.c"
  strings "$ho/.mpm/f.o" | grep -qx "sub/h.h" || fail "$fl: a header's __FILE__ is not sub/h.h"
  strings "$ho/.mpm/f.o" | grep -q "$dir" && fail "$fl: the build path reached the object"
done
# -ffixed-x18: never allocated on a64, refused elsewhere
moonrun -t a64 -ffixed-x18 -c -o "$ho/.x18.o" test/cc/111-int128.c > /dev/null 2>&1 || fail "-ffixed-x18 refused on a64"
if command -v llvm-objdump > /dev/null; then
  llvm-objdump -d --no-show-raw-insn "$ho/.x18.o" | grep -E '^ *[0-9a-f]+:' | grep -qwE '[xw]18' \
    && fail "-ffixed-x18: x18 allocated"
else
  gate_partly "  (-ffixed-x18: the allocation check skipped, no llvm-objdump)"
fi
moonrun -ffixed-x18 -c -o /dev/null "$ho/.cc1.c" > /dev/null 2>&1 && fail "-ffixed-x18 taken on x64"
# -mgeneral-regs-only (a64's -mno-sse): a variadic prologue saves no q register, which a kernel traps on
printf '#include <stdarg.h>\nint vs(int n, ...) { va_list a; int s = 0; va_start(a, n); while (n--) s += va_arg(a, int); va_end(a); return s; }\n' > "$ho/.gro.c"
moonrun -t a64 -mgeneral-regs-only -c -o "$ho/.gro.o" "$ho/.gro.c" || fail "-mgeneral-regs-only refused on a64"
if command -v llvm-objdump > /dev/null; then
  llvm-objdump -d --no-show-raw-insn "$ho/.gro.o" | sed -n 's/^ *[0-9a-f]*://p' | grep -qwE '[bhsdqv][0-9]+' \
    && fail "-mgeneral-regs-only: a variadic prologue touched a float register"
else
  gate_partly "  (-mgeneral-regs-only: the register check skipped, no llvm-objdump)"
fi
moonrun -t a64 -ffixed-x20 -c -o /dev/null "$ho/.cc1.c" > /dev/null 2>&1 && fail "-ffixed-x20 was ignored"
echo "mooncc: -fshort-wchar, -fmacro-prefix-map and -ffixed-x18 do what they say, held to gcc"

# -funsigned-char / -fsigned-char: plain char's sign in code, in #if and in the predefines
cat > "$ho/.uch.c" <<'EOF'
#include <limits.h>
#if '\xc8' > 0
#define PP 1
#else
#define PP 0
#endif
#ifdef __CHAR_UNSIGNED__
#define PU 1
#else
#define PU 0
#endif
int main(void) {
  char c = (char) 200, m = -1;
  return (c == 200) + 2 * (CHAR_MIN == 0) + 4 * PU + 8 * (m > 0) + 16 * ('\xc8' == 200) + 32 * PP; }
EOF
for fl in -funsigned-char -fsigned-char; do
  moonrun $fl -o "$ho/.uch" "$ho/.uch.c" > /dev/null 2>&1 || fail "$fl compile"
  "$ho/.uch"; a=$?
  $cc_g -O0 $fl -o "$ho/.uchg" "$ho/.uch.c" > /dev/null 2>&1 && "$ho/.uchg"; b=$?
  [ $a -eq $b ] || fail "$fl: ours $a gcc $b"
done
[ $a -eq 0 ] || fail "-fsigned-char on x64 answered $a, want 0"
cat > "$ho/.sch.c" <<'EOF'
_Static_assert((char) -1 < 0, "signed");
_Static_assert('\xc8' < 0, "a one-char constant");
EOF
moonrun -t a64 -fsigned-char -c -o /dev/null "$ho/.sch.c" > /dev/null 2>&1 || fail "-fsigned-char on a64: char stays unsigned"

# -fno-jump-tables, -fno-builtin, -fno-optimize-sibling-calls, -falign-functions: each changes the object
cat > "$ho/.fl.c" <<'EOF'
int g(int);
int sw(int x) { switch (x) { case 0: return g(3); case 1: return g(9); case 2: return g(1); case 3: return g(7);
  case 4: return g(5); case 5: return g(4); case 6: return g(8); case 7: return g(2); } return 0; }
void *memset(void *, int, unsigned long);
void clr(char *p) { memset(p, 0, 16); }
int tail(int x) { return g(x + 1); }
int al(int x) { return x * 3; }
EOF
fdis() { moonrun -O2 "$@" -c -o "$ho/.fl.o" "$ho/.fl.c" > /dev/null 2>&1 || fail "$* compile"
         objdump -d --no-show-raw-insn "$ho/.fl.o"; }
fdis | grep -q 'jmp *\*' || fail "the switch laid no jump table to begin with"
fdis -fno-jump-tables | grep -q 'jmp *\*' && fail "-fno-jump-tables laid a jump table"
fnm() { fdis "$@" > /dev/null; nm "$ho/.fl.o" | grep -c ' U memset$'; }
[ "$(fnm)" = 0 ] || fail "memset was a call to begin with"
[ "$(fnm -fno-builtin)" = 1 ] || fail "-fno-builtin spliced memset"
[ "$(fnm -fno-builtin-memset)" = 1 ] || fail "-fno-builtin-memset spliced memset"
fdis | grep -A12 '<tail>:' | grep -q 'call' && fail "tail laid a call to begin with"
fdis -fno-optimize-sibling-calls | grep -A12 '<tail>:' | grep -q 'call' || fail "-fno-optimize-sibling-calls jumped to g"
# ..and a musttail under it is refused by name, on the riscv-framed targets too, never an empty fn
printf 'int g(int);\nint mt(int x) { __attribute__((musttail)) return g(x); }\n' > "$ho/.mt.c"
for t in x64 rv64 mips avr; do
  moonrun -t $t -fno-optimize-sibling-calls -c -o /dev/null "$ho/.mt.c" > "$ho/.mt.log" 2>&1 && fail "-fno-optimize-sibling-calls let a musttail through on $t"
  grep -q 'a musttail call, and -fno-optimize-sibling-calls' "$ho/.mt.log" || { cat "$ho/.mt.log"; fail "a musttail under -fno-optimize-sibling-calls on $t refused otherwise than by name"; }
done
moonrun -falign-functions=64 -c -o "$ho/.fl.o" "$ho/.fl.c" > /dev/null 2>&1 || fail "-falign-functions compile"
for a in $(nm "$ho/.fl.o" | awk '$2 == "T" { print $1 }'); do
  [ $((0x$a % 64)) -eq 0 ] || fail "-falign-functions=64 left a fn at 0x$a"
done
# -mno-red-zone is taken as it stands: no store below sp anywhere in a leaf with locals
printf 'int lf(int a, int b) { int t[4] = { a, b, a + b, a - b }; return t[a & 3] * t[b & 3]; }\n' > "$ho/.rz.c"
moonrun -O2 -mno-red-zone -c -o "$ho/.rz.o" "$ho/.rz.c" > /dev/null 2>&1 || fail "-mno-red-zone compile"
objdump -d "$ho/.rz.o" | grep -q -- '-0x[0-9a-f]*(%rsp)' && fail "-mno-red-zone: a store below sp"
# under -Werror a -D that gives a predefine another body is an error, unless a -U ahead means it
moonrun -Werror -D__SIZEOF_INT128__=0 -c -o /dev/null "$ho/.fl.c" > "$ho/.fl.err" 2>&1; r=$?
[ $r -eq 1 ] && grep -q '__SIZEOF_INT128__ redefined' "$ho/.fl.err" || fail "-Werror -D of a predefine: exit $r, not refused by name"
moonrun -D__SIZEOF_INT128__=0 -c -o /dev/null "$ho/.fl.c" > /dev/null 2>&1 || fail "a -D of a predefine refused without -Werror"
moonrun -Werror -U__SIZEOF_INT128__ -D__SIZEOF_INT128__=0 -c -o /dev/null "$ho/.fl.c" > /dev/null 2>&1 || fail "a -D of a predefine refused after its -U"
moonrun -Werror -D__SIZEOF_INT128__=16 -c -o /dev/null "$ho/.fl.c" > /dev/null 2>&1 || fail "a -D of a predefine's own body refused"
# what mooncc does not honour refuses by name, exit 2
for fl in -mcmodel=large -fno-such-flag -mno-such-flag; do
  moonrun $fl -c -o /dev/null "$ho/.fl.c" > "$ho/.fl.err" 2>&1; r=$?
  [ $r -eq 2 ] && grep -q -- "$fl" "$ho/.fl.err" || fail "$fl: exit $r, not refused by name"
done
moonrun -fno-strict-aliasing -fno-common -fno-pie -fno-asynchronous-unwind-tables -ffunction-sections -mtune=generic \
  -c -o /dev/null "$ho/.fl.c" > /dev/null 2>&1 || fail "a flag taken as it stands was refused"
echo "mooncc: -f[un]signed-char held to gcc, the -f flags that change the object do, the rest refuse by name"

# -S: the object -c lays, said as assembly. assembled again, by holo and by gas where there is
# one, it is -c's object: every section's bytes, the relocations, the symbols
dssig() { # an object's sections, relocations and symbols as text; an assembler's own marks left out
  readelf -SW "$1" | sed -n 's/^ *\[ *[0-9]*\] \(\.[^ ]* *\(PROGBITS\|NOBITS\|NOTE\|INIT_ARRAY\|FINI_ARRAY\) \)/\1/p' |
    awk '$1 != ".note.gnu.property" && $5 !~ /^0+$/ { print "sec", $1, $2, $5, (NF == 10 ? $7 : "-"), $NF }' | sort > "$1.sec"
  cat "$1.sec"
  while read -r _ s _; do readelf -x "$s" "$1" 2> /dev/null | grep '^  0x'; done < "$1.sec"
  readelf -rW "$1" | awk '/^Relocation section/ { sec = $3 } /^[0-9a-f]+ +[0-9a-f]+ +R_/ { print "rel", sec, $1, $3, $5, $6, $7 }' | sort > "$1.rel"
  cat "$1.rel"
  # a mapping symbol is gas's own; an undefined name no relocation asks for, or one the object
  # also defines (an asm label's second entry), has no line to come from
  readelf -sW "$1" | awk 'FNR == NR { used[$5] = 1; next }
    FNR > 3 && $8 != "" && $8 !~ /^[$][dx]/ && $4 != "SECTION" && $4 != "FILE" {
      if ($7 == "UND") und[$8] = $4 " " $5; else { def[$8] = 1; print "sym", $8, $4, $5, $3, "DEF" } }
    END { for (n in und) if (used[n] && !def[n]) print "sym", n, und[n], 0, "UND" }' "$1.rel" - | sort
}
dsrt() { # dsrt TGT GAS FILE..
  dt=$1; dg=$2; shift 2
  for f; do
    b="$ho/.ds.$(basename "$f" .c)"
    moonrun -t "$dt" -c -o "$b.o" "$f" > /dev/null 2>&1 || continue
    moonrun -t "$dt" -S -o "$b.s" "$f" > /dev/null 2>&1 || fail "mooncc -t $dt -S $f"
    dssig "$b.o" > "$b.want"
    case $f in
      */138-ucn.c) ;;      # holo's gas front reads no utf-8 name in an expression
      *) moonrun -t "$dt" -c -o "$b.h.o" "$b.s" > /dev/null 2>&1 || fail "holo does not read mooncc -t $dt -S $f"
         dssig "$b.h.o" | cmp -s - "$b.want" || fail "mooncc -t $dt -S $f, assembled by holo, is not -c's object";;
    esac
    if [ -n "$dg" ]; then
      "$dg" -o "$b.g.o" "$b.s" 2> /dev/null || fail "gas does not read mooncc -t $dt -S $f"
      dssig "$b.g.o" | cmp -s - "$b.want" || fail "mooncc -t $dt -S $f, assembled by gas, is not -c's object"
    fi
    rm -f "$b".*
  done
}
# kbuild's offsets: a template of data directives stands as its text, which sed reads; one that
# names a symbol, or holds an instruction, stays bytes under its relocation
cat > "$ho/.dso.c" <<'DSEOF'
struct t { long a, b; char c[40]; long d; };
extern int ext(void); int g = 7; static int s;
#define DEFINE(sym, val) asm volatile("\n.ascii \"->" #sym " %0 " #val "\"" : : "i" (val))
int main(void) {
  DEFINE(NR_THINGS, 24);
  DEFINE(T_D, __builtin_offsetof(struct t, d));
  DEFINE(T_MASK, ~(sizeof(struct t) - 1));
  asm volatile(".quad ext");
  asm volatile("nop");
  return ext() + g + s;
}
DSEOF
for dt in x64 a64; do
  moonrun -t $dt -S -o "$ho/.dso.s" "$ho/.dso.c" || fail "mooncc -t $dt -S"
  [ "$(grep -c '^\.ascii "->' "$ho/.dso.s")" = 3 ] && grep -q '^\.ascii "->T_D [$]*56 ' "$ho/.dso.s" ||
    fail "-t $dt -S: an offsets template is not its text"
  grep -q '^\.ascii "->T_MASK [$]*-64 ' "$ho/.dso.s" || fail "-t $dt -S: an immediate past 2^63 is not spelled signed"
  grep -q 'nop\|\.quad' "$ho/.dso.s" && fail "-t $dt -S: a template that is not all data, or names a symbol, stood as text"
done
(cd "$ho" && moonrun -S .dso.c && [ -s .dso.s ]) || fail "-S with no -o did not lay FILE.s"
# an "i" operand some runtime test cannot move is a constant: the bits its ?: arms differ in are
# masked away (arm64's PIE_E0 under lpa2); one a runtime value reaches still refuses
cat > "$ho/.kb.c" <<'DSEOF'
extern int rt(void); extern _Bool ng;
/* a pte: two runtime terms under bits no index reads, and the four an index is made of */
#define PTE(x) ((ng ? (1UL << 11) : 0) | (rt() ? 0UL : (3UL << 8)) | (1UL << 10) | (x))
#define IDX(p) ((((p) & (1UL << 54)) >> (54 - 3)) | (((p) & (1UL << 53)) >> (53 - 2)) | (((p) & (1UL << 51)) >> (51 - 1)) | (((p) & (1UL << 6)) >> 6))
#define B(i) ((((i) & 8UL) << 51) | (((i) & 4UL) << 51) | (((i) & 2UL) << 50) | (((i) & 1UL) << 6))
#define T(perm, i) (((perm) & 0xfUL) << (IDX(PTE(B(i))) * 4))
int main(void) {
  asm volatile("\n.ascii \"->K %0\"" : : "i" (T(0x8UL, 5) | T(0xcUL, 7) | T(0x8UL, 13) | T(0xcUL, 15) | T(0xaUL, 8) | T(0xeUL, 10) | T(0x8UL, 12) | T(0xcUL, 14)));
#ifdef BAD
  asm volatile("\n.ascii \"->B %0\"" : : "i" (PTE(0) >> 8));
#endif
  return 0;
}
DSEOF
# arm64's PIE_E1 under lpa2, the value clang lays: 0xcc880e0ac0800000, spelled signed
moonrun -S -o "$ho/.kb.s" "$ho/.kb.c" && grep -q '^\.ascii "->K [$]-3708698853797527552"' "$ho/.kb.s" || fail "an asm immediate its runtime terms are masked out of is not folded to clang's value"
moonrun -DBAD -S -o "$ho/.kb.s" "$ho/.kb.c" > "$ho/.kb.err" 2>&1; grep -q 'not a constant' "$ho/.kb.err" || fail "an asm immediate a runtime bit reaches was not refused"
dsrt x64 "$(command -v as)" "$ho/.dso.c" test/cc/*.c
dsrt a64 "$(command -v aarch64-linux-gnu-as)" "$ho/.dso.c" test/cc/*.c
echo "mooncc: -S assembles to -c's object by holo and by gas, an offsets template its text"

# -ftrivial-auto-var-init=zero: every automatic without an initializer reads zero, over a dirty stack
cat > "$ho/.avz.c" <<'EOF'
struct s { int a[3]; char c; long l; };
__attribute__((noinline)) static void dirty(void) { volatile char b[256]; for (int i = 0; i < 256; i++) b[i] = (char) 0xa5; }
__attribute__((noinline)) static int probe(void) {
  int x; long y; char z[40]; struct s w; double d; int *p;
  int n = x + (int) y + d + (p != 0) + w.c + (int) w.l;
  for (int i = 0; i < 40; i++) n += z[i];
  for (int i = 0; i < 3; i++) n += w.a[i];
  return n; }
int main(void) { dirty(); return probe(); }
EOF
moonrun -ftrivial-auto-var-init=zero -o "$ho/.avz" "$ho/.avz.c" > /dev/null 2>&1 || fail "-ftrivial-auto-var-init=zero compile"
"$ho/.avz" || fail "-ftrivial-auto-var-init=zero left a local unzeroed ($?)"
# ..a VLA's block too, every time its declaration runs
cat > "$ho/.avzv.c" <<'EOF'
__attribute__((noinline)) static void dirty(void) { volatile char b[512]; for (int i = 0; i < 512; i++) b[i] = (char) 0xa5; }
__attribute__((noinline)) static int vla(int n) { char v[n]; int s = 0; for (int i = 0; i < n; i++) s += v[i]; return s; }
int main(void) { int s = 0; for (int k = 1; k < 90; k += 7) { dirty(); s += vla(k); } return s != 0; }
EOF
moonrun -ftrivial-auto-var-init=zero -o "$ho/.avzv" "$ho/.avzv.c" > /dev/null 2>&1 || fail "-ftrivial-auto-var-init=zero compile (a VLA)"
"$ho/.avzv" || fail "-ftrivial-auto-var-init=zero left a VLA unzeroed"
# -fcf-protection=branch: endbr where an indirect branch lands -- an entry another unit or a
# pointer reaches, a table's case, a label whose address is taken, a returns-twice call's return
cat > "$ho/.ibt.c" <<'EOF'
#include <setjmp.h>
int g(int);
static int hid(int x) { return g(x) + 1; }
static int taken(int x) { return x * 2; }
int (*fp)(int) = taken;
int ext(int x) { return hid(x) + hid(x + 1); }
int sw(int x) { switch (x) { case 0: return g(3); case 1: return g(9); case 2: return g(1); case 3: return g(7);
  case 4: return g(5); case 5: return g(4); case 6: return g(8); case 7: return g(2); } return 0; }
int cg(int i) { static void *t[] = { &&a, &&b }; goto *t[i & 1]; a: return 1; b: return 2; }
jmp_buf jb;
int sj(void) { if (setjmp(jb)) return 1; return g(0); }
EOF
moonrun -fno-inline -fcf-protection=branch -c -o "$ho/.ibt.o" "$ho/.ibt.c" > /dev/null 2>&1 || fail "-fcf-protection=branch compile"
objdump -d --no-show-raw-insn "$ho/.ibt.o" > "$ho/.ibt.d"
ibt() { awk -v f="<$1>:" '$2 == f { on = 1; next } /^[0-9a-f]+ </ { on = 0 } on && /endbr64/ { n++ } END { print n + 0 }' "$ho/.ibt.d"; }
[ "$(ibt hid)" = 0 ] || fail "-fcf-protection: a static fn no pointer reaches landed an endbr"
for f in taken ext; do [ "$(ibt $f)" = 1 ] || fail "-fcf-protection: $f has no endbr at its entry"; done
[ "$(ibt sw)" -ge 9 ] || fail "-fcf-protection: a jump table's cases land without endbr ($(ibt sw))"
[ "$(ibt cg)" = 3 ] || fail "-fcf-protection: a computed goto's labels land without endbr ($(ibt cg))"
[ "$(ibt sj)" = 2 ] || fail "-fcf-protection: setjmp's return lands without endbr"
readelf -n "$ho/.ibt.o" | grep -q 'x86 feature: IBT$' || fail "-fcf-protection=branch: no IBT mark"
moonrun -fcf-protection=full -c -o "$ho/.ibt.o" "$ho/.ibt.c" > /dev/null 2>&1 || fail "-fcf-protection=full compile"
readelf -n "$ho/.ibt.o" | grep -q 'x86 feature: IBT, SHSTK' || fail "-fcf-protection=full: no IBT, SHSTK mark"
moonrun -t i386 -fcf-protection=branch -c -o "$ho/.ibt.o" "$ho/.ibt.c" > /dev/null 2>&1 || fail "-fcf-protection=branch on i386"
objdump -d "$ho/.ibt.o" | grep -q endbr32 || fail "-fcf-protection on i386 laid no endbr32"
# arm under -fpic: an address is movw/movt against PREL from the pc an add reads, never absolute,
# a hidden name's too; one the module may not bind loads through the got;
# the arm asks lay on arm alone, and a soft float abi refuses float code as -msoft-float does
# and tells the linker base aapcs (a vfp one makes ld.lld mark the link hard-float)
printf 'extern int d __attribute__((visibility("hidden")));\nstatic int f(int x) { return x + 1; }\nint (*g(void))(int) { return f; }\nint *h(void) { return &d; }\nextern int e;\nint *k(void) { return &e; }\n' > "$ho/.apic.c"
moonrun -t t32 -os linux -fPIC -mthumb -mabi=aapcs-linux -mfloat-abi=soft -c -o "$ho/.apic.o" "$ho/.apic.c" > /dev/null 2>&1 || fail "-t t32 -os linux -fPIC -mthumb -mabi=aapcs-linux -mfloat-abi=soft compile"
[ "$(readelf -rW "$ho/.apic.o" | grep -c 'R_ARM_THM_MOV[WT]_PREL')" = 4 ] || fail "-t t32 -os linux -fPIC: an address is not a movw/movt PREL pair"
[ "$(readelf -rW "$ho/.apic.o" | grep -c 'R_ARM_GOT_PREL .* e$')" = 1 ] || fail "-t t32 -os linux -fPIC: an extern's address is not a got load"
readelf -rW "$ho/.apic.o" | grep -q 'R_ARM_THM_MOV[WT]_ABS' && fail "-t t32 -os linux -fPIC laid an absolute movw/movt"
readelf -A "$ho/.apic.o" | grep -q 'Tag_ABI_VFP_args: VFP registers' && fail "-mfloat-abi=soft still says Tag_ABI_VFP_args: VFP registers"
printf 'double m(double a) { return a * 2; }\n' > "$ho/.asf.c"
moonrun -t t32 -os linux -mfloat-abi=soft -c -o "$ho/.asf.o" "$ho/.asf.c" > /dev/null 2>&1 && fail "-mfloat-abi=soft took float code"
moonrun -mthumb -c -o "$ho/.asf.o" "$ho/.apic.c" > /dev/null 2>&1 && fail "-mthumb laid on x64"
moonrun -t t32 -mabi=aapcs-linux -c -o "$ho/.asf.o" "$ho/.apic.c" > /dev/null 2>&1 && fail "-mabi=aapcs-linux laid on m-profile"
echo "mooncc: -t t32 -os linux -fpic lays pc-relative movw/movt, and the arm asks keep to arm ok"
# i386 under -fpic: every address is call/pop/lea pc-relative, a word read through it, a switch
# compares; the text holds no absolute word, and the program answers as without
cat > "$ho/.ipic.c" <<'EOF'
static int s = 5; int hd __attribute__((visibility("hidden"))) = 7; static double k = 2.5; static int a[4];
static int f(int x) { return x + s; }
int sw(int x) { switch (x) { case 0: return 3; case 1: return 9; case 2: return 4; case 3: return 1; case 4: return 8; case 5: return 6; } return 0; }
int main(void) { int (*p)(int) = f; s += hd; a[hd & 3] = s; double d = k * 3.0 + 0.25; return p(1) + sw(4) + (int)d + (hd == 7) + a[3] - 12; }
EOF
for o in -O0 -O2; do
  moonrun -t i386 $o -fpic -c -o "$ho/.ipic.o" "$ho/.ipic.c" || fail "-t i386 $o -fpic compile"
  readelf -rW "$ho/.ipic.o" | sed -n "/'.rel.text'/,/^$/p" | grep -q 'R_386_32 ' && fail "-t i386 $o -fpic laid an absolute address in the text"
  if [ "$(uname -m)" = x86_64 ]; then
    moonrun -t i386 $o -fpic -o "$ho/.ipic" "$ho/.ipic.c" || fail "-t i386 $o -fpic link"
    "$ho/.ipic"; r=$?
    [ $r = 29 ] || fail "-t i386 $o -fpic: the program answers $r, not 29"
  fi
done
moonrun -t i386 -fpic -c -o /dev/null test/cc/187-regnames.c || fail "-t i386 -fpic: a symbol named as a register"
echo "mooncc: -t i386 -fpic lays every address pc-relative ok"
# i386's "A": a 64-bit operand rides edx:eax, in and out
cat > "$ho/.iA.c" <<'EOF'
static unsigned long long rd(void) { unsigned long long r; asm volatile("rdtsc" : "=A"(r)); return r; }
static unsigned long long two(void) { unsigned long long r; asm("movl $1, %%eax\n\tmovl $2, %%edx" : "=A"(r)); return r; }
static unsigned long long swap(unsigned long long y) { unsigned long long r; asm("xchgl %%eax, %%edx" : "=A"(r) : "A"(y)); return r; }
/* pvclock's scale: an input in a half of the pair */
static unsigned long long sc(unsigned long long d, unsigned int m) {
  unsigned long long p; unsigned int t1, t2;
  asm("mul %5; mov %4,%%eax; mov %%edx,%4; mul %5; xor %5,%5; add %4,%%eax; adc %5,%%edx"
      : "=A"(p), "=r"(t1), "=r"(t2) : "a"((unsigned int)d), "1"((unsigned int)(d >> 32)), "2"(m));
  return p; }
int main(void) { unsigned long long a = rd(), b = rd(), d = 0x123456789abcdef0ull; unsigned int m = 0x87654321u;
  unsigned long long want = (((d & 0xffffffffull) * m) >> 32) + (d >> 32) * m;
  return (b > a) + 2 * (two() == 0x200000001ull) + 4 * (swap(0x1122334455667788ull) == 0x5566778811223344ull)
       + 16 * (sc(d, m) == want); }
EOF
for o in -O0 -O2; do
  moonrun -t i386 $o -c -o /dev/null "$ho/.iA.c" || fail "-t i386 $o: an asm operand constrained A"
  if [ "$(uname -m)" = x86_64 ]; then
    moonrun -t i386 $o -o "$ho/.iA" "$ho/.iA.c" || fail "-t i386 $o: the A link"
    "$ho/.iA"; r=$?
    [ $r = 23 ] || fail "-t i386 $o: an A operand answers $r, not 23"
  fi
done
[ "$(printf '__CET__\n' | moonrun -fcf-protection -E - | tail -1 | tr -d ' ')" = 3 ] || fail "-fcf-protection: __CET__ is not 3"
moonrun -t a64 -fcf-protection=branch -c -o /dev/null "$ho/.ibt.c" > /dev/null 2>&1 && fail "-fcf-protection taken on a64"
echo "mooncc: -ftrivial-auto-var-init=zero zeroes every automatic, -fcf-protection lands every indirect branch on endbr"

# -fwrapv and -fno-strict-overflow: an int's + - * << and - wrap at 32 bits in every lane (an
# immediate, a register pair, the shuttle, a shift, a fold, a loop's counter), held to gcc's
cat > "$ho/.wv.c" <<'EOF'
#include <stdio.h>
#include <limits.h>
#define N __attribute__((noinline))
N long add1(int x) { return (long) (x + 1); }
N long addv(int x, int y) { return (long) (x + y); }
N long subv(int x, int y) { return (long) (x - y); }
N long mulv(int x, int y) { return (long) (x * y); }
N int  half(int x) { return (x * 2) / 2; }
N int  gt(int x) { return x + 1 > x; }
N long mul3(int x) { return (long) (x * 3); }
N long mul8(int x) { return (long) (x * 8); }
N long mul10(int x) { return (long) (x * 10); }
N long shl1(int x) { return (long) (x << 1); }
N long neg(int x) { return (long) -x; }
N long preinc(int x) { long l = ++x; return l; }
N long pluseq(int x) { return (long) (x += 1); }
N long sum(int *a, int n) { int s = 0; for (int i = 0; i < n; i++) s += a[i]; return (long) s; }
N long idx(int x) { static char b[16]; char *p = b + 8; return (long) ((p + (x + 1)) - b); }
N long tern(int x, int c) { return (long) (c ? x + 1 : x - 1); }
N long kfold(void) { int m = INT_MAX; return (long) (m + 1); }
N unsigned long sh(int x) { return (unsigned long) (x + x) >> 1; }
int main(void) {
  int a[3] = { INT_MAX, 1, 1 };
  long r[] = { add1(INT_MAX), addv(INT_MAX, 1), subv(INT_MIN, 1), mulv(65536, 65536), half(INT_MAX), gt(INT_MAX),
               mul3(INT_MAX), mul8(INT_MAX), mul10(INT_MAX), shl1(INT_MAX), neg(INT_MIN), preinc(INT_MAX), pluseq(INT_MAX),
               sum(a, 3), tern(INT_MAX, 1), tern(INT_MIN, 0), kfold(), (long) sh(INT_MAX) };
  unsigned h = 0;
  for (unsigned i = 0; i < sizeof r / sizeof *r; i++) { printf("%u %ld\n", i, r[i]); h = h * 31 + (unsigned) r[i] + (unsigned) (r[i] >> 32); }
  return h & 255; }
EOF
cat > "$ho/.wvl.c" <<'EOF'
#define N __attribute__((noinline))
N int iv(int s) { int c = 0; for (int i = s; i > 0 && c < 10; i++) c++; return c; }
N int iv2(int s) { int c = 0; for (int i = s; i > 0; i += 1000000000) c++; return c; }
N long ar(int s) { int a[4] = { 0 }; long t = 0; for (int i = s; i >= s - 3 && i < s + 9; i--) t += (long) i; return t; }
int main(void) { return iv(2147483645) * 10 + iv2(1) + (ar(-2147483647) == 2 ? 100 : 0); }
EOF
$cc_g -O2 -fwrapv -o "$ho/.wvg" "$ho/.wv.c" > /dev/null 2>&1 && "$ho/.wvg" > "$ho/.wvg.txt"
for fl in -fwrapv -fno-strict-overflow; do
  moonrun $fl -o "$ho/.wv" "$ho/.wv.c" > /dev/null 2>&1 || fail "$fl compile"
  "$ho/.wv" | cmp -s - "$ho/.wvg.txt" || fail "$fl: an int's arithmetic answers other than gcc -fwrapv's"
done
moonrun -fwrapv -o "$ho/.wvl" "$ho/.wvl.c" > /dev/null 2>&1 || fail "-fwrapv compile (a loop)"
"$ho/.wvl"; a=$?
$cc_g -O2 -fwrapv -o "$ho/.wvlg" "$ho/.wvl.c" > /dev/null 2>&1 && "$ho/.wvlg"; b=$?
[ $a -eq 33 ] && [ $a -eq $b ] || fail "-fwrapv: a counter past INT_MAX (ours $a gcc $b, want 33)"
echo "mooncc: -fwrapv wraps an int's arithmetic at 32 bits in every lane, held to gcc"

# a for's int counter stepping one toward a bound no wider than an int it was just held under
# needs no re-narrow; a counter the bound does not hold (<= past a literal, a long bound, a body
# that writes it or holds a label) still wraps, held to gcc -fwrapv
cat > "$ho/.ivn.c" <<'EOF'
#include <stdio.h>
#include <limits.h>
#define N __attribute__((noinline))
N long up(int s) { int i; for (i = s; i < INT_MAX; i++) ; return (long) i; }
N long down(int s) { int i; for (i = s; i > INT_MIN; i--) ; return (long) i; }
N long byte(int s, unsigned char k) { int i; for (i = s; i < k; ++i) ; return (long) i; }
N long le(int s) { int i, c = 0; for (i = s; i <= INT_MAX; i++) if (++c > 4) break; return (long) i; }
N long wr(int s) { int i, c = 0; for (i = s; i < INT_MAX; i++) { if (++c > 4) break; if (i == INT_MAX - 1) i = INT_MAX; } return (long) i; }
N long wide(int s, long n) { int i, c = 0; for (i = s; i < n; i++) if (++c > 4) break; return (long) i; }
N long ptr(int s) { int i, c = 0, *p = &i; for (i = s; i < INT_MAX; i++) { if (++c > 4) break; *p = INT_MAX; } return (long) i; }
N long lbl(int s, int j) { int i = s, c = 0; if (j) goto in; for (i = s; i < INT_MAX; i++) { in: if (++c > 4) break; } return (long) i; }
N long lit(int s) { int i, c = 0; for (i = s; i <= 2147483646; i++) ; return (long) i; }
N long litd(int s) { int i; for (i = s; i >= -2147483647; i--) ; return (long) i; }
N long mir(int s) { int i, c = 0; for (i = s; 2147483647 >= i; i++) if (++c > 4) break; return (long) i; }
int main(void) {
  long r[] = { up(INT_MAX - 3), down(INT_MIN + 3), byte(-2, 200), le(INT_MAX - 1), wr(INT_MAX - 2),
               wide(INT_MAX - 1, (long) INT_MAX + 3), ptr(INT_MAX - 1), lbl(INT_MAX, 1), lit(INT_MAX - 3), litd(INT_MIN + 3), mir(INT_MAX - 1) };
  for (unsigned i = 0; i < sizeof r / sizeof *r; i++) printf("%u %ld\n", i, r[i]);
  return 0; }
EOF
cat > "$ho/.ivk.c" <<'EOF'
float a[480];
void f(float x) { for (int i = 0; i < 480; i++) a[i] = x; }
void g(float x) { for (int i = 479; i >= 0; --i) a[i] = x; }
EOF
$cc_g -O2 -fwrapv -o "$ho/.ivng" "$ho/.ivn.c" > /dev/null 2>&1 && "$ho/.ivng" > "$ho/.ivng.txt"
for fl in -fwrapv ""; do
  moonrun -O2 $fl -o "$ho/.ivn" "$ho/.ivn.c" > /dev/null 2>&1 || fail "counter compile $fl"
  "$ho/.ivn" | cmp -s - "$ho/.ivng.txt" || fail "a counter the bound does not hold answers other than gcc -fwrapv's $fl"
done
moonrun -O2 -c -o "$ho/.ivk.o" "$ho/.ivk.c" > /dev/null 2>&1 || fail "counter compile (the held loops)"
[ "$(objdump -d -M intel "$ho/.ivk.o" | grep -c movsxd)" = 0 ] || fail "a counter its bound holds still re-narrows"
echo "mooncc: a for's counter re-narrows only where its bound lets it leave an int"
# a compare of two ints, or two unsigneds, reads the low words alone and owes no re-narrow; one
# side wider than 32 bits keeps the whole word (test/cc/443-cmp4.c holds the answers)
cat > "$ho/.c4k.c" <<'EOF'
int f(int a, int b, int c) { int t = a + b; return t < c; }
unsigned u(unsigned a, unsigned b) { unsigned t = a * b; return t < a ? 7 : 9; }
int w(int a, long b) { int t = a + 1; return t < b; }
int l(int a, int b, int c) { long t = (long) a + b; return t > c; }
EOF
moonrun -O2 -c -o "$ho/.c4k.o" "$ho/.c4k.c" > /dev/null 2>&1 || fail "cmp4 compile"
objdump -d -M intel --no-show-raw-insn "$ho/.c4k.o" > "$ho/.c4k.txt"
c4fn() { sed -n "/<$1>:/,/ret/p" "$ho/.c4k.txt"; }
[ "$(c4fn f | grep -c movsxd)$(c4fn u | grep -c movsxd)" = 00 ] || fail "a compare of two ints still re-narrows"
c4fn f | grep -q 'cmp  *e' || fail "an int compare is not a cmp of words"
c4fn w | grep -q 'cmp  *r' || fail "an int against a long is compared in words"
c4fn l | grep -q 'cmp  *r' || fail "a long sum against an int is compared in words"
echo "mooncc: a compare of two ints reads the low words alone, a wider side the whole"
# a branch on a compare kept in a variable branches on the compare's flags: no set, no second
# test where the branch was its one reader, the set alone where the answer is read again
# (test/cc/444-setbr.c holds the answers)
cat > "$ho/.sbk.c" <<'EOF'
int d(int a, int b) { int t = a <= b; if (t) return 3; return 9; }
int k(int a, int b, int *q) { int t = a == b; if (!t) *q = 5; return t; }
EOF
moonrun -O2 -c -o "$ho/.sbk.o" "$ho/.sbk.c" > /dev/null 2>&1 || fail "setbr compile"
objdump -d -M intel --no-show-raw-insn "$ho/.sbk.o" > "$ho/.sbk.txt"
sbfn() { sed -n "/<$1>:/,/ret/p" "$ho/.sbk.txt"; }
[ "$(sbfn d | grep -c 'set\|test')" = 0 ] || fail "a branch on a kept compare sets and tests it again"
[ "$(sbfn k | grep -c 'test')" = 0 ] || fail "a branch on a kept, re-read compare tests it again"
echo "mooncc: a branch on a compare kept in a variable reads the compare's flags"

# an int a callee takes as int goes unextended; one a long parameter takes is still widened
# (test/cc/445-sxarg.c holds the answers)
cat > "$ho/.sxa.c" <<'EOF'
int f(int); long fl(long);
int x(int a, int b) { return f(a + b); }
long y(int a, int b) { return fl(a - b); }
EOF
moonrun -O2 -c -o "$ho/.sxa.o" "$ho/.sxa.c" > /dev/null 2>&1 || fail "sxarg compile"
objdump -d -M intel --no-show-raw-insn "$ho/.sxa.o" > "$ho/.sxa.txt"
sxfn() { sed -n "/<$1>:/,/^$/p" "$ho/.sxa.txt"; }
[ "$(sxfn x | grep -c 'movsxd')" = 0 ] || fail "an int argument to an int parameter is sign-extended"
[ "$(sxfn y | grep -c 'movsxd')" != 0 ] || fail "an int argument to a long parameter goes unwidened"
echo "mooncc: an int argument the callee reads as int goes unextended"

# a function, a call target or a global named like a callee-saved register (r11 is r12 inside
# mooncc, r13 r14) is a symbol, not that register: a body keeping nothing over its call saves none
cat > "$ho/.csn.c" <<'EOF'
long g(long); extern long r13;
long r11(long x) { return g(x) + r13; }
EOF
moonrun -O2 -c -o "$ho/.csn.o" "$ho/.csn.c" > /dev/null 2>&1 || fail "cs names compile"
objdump -d -M intel --no-show-raw-insn "$ho/.csn.o" | sed -n '/<r11>:/,/^$/p' | tail -n +2 | grep -qE 'r1[2-5]' && fail "a symbol named like a callee-saved register was saved"
echo "mooncc: a symbol named like a register saves no register"

# a file-scope long double from int, float, double and long double constants, and a double and a
# float from long double ones: each image byte for byte clang's (x87 on x64 and i386, binary128
# on a64 and rv64), trailing padding aside
printf 'double f = 31.1L; float h = 0.1L;\nlong double a = 31.1, b = 2.5f, c = -7, d = 0.1L, e = 1.0 / 3;\n' > "$ho/.ldi.c"
ldi() { objdump -s -j .data "$1" | sed -n '5,$p' | cut -c7-41 | tr -d ' \n' | sed -E 's/(00)*$//'; }
if command -v clang > /dev/null 2>&1; then
  for t in x64:x86_64 i386:i386 a64:aarch64 rv64:riscv64; do
    moonrun -t ${t%%:*} -c -o "$ho/.ldi.o" "$ho/.ldi.c" || fail "long double globals compile on ${t%%:*}"
    clang --target=${t#*:}-linux-gnu -c -o "$ho/.ldi-c.o" "$ho/.ldi.c" 2> /dev/null || continue
    [ "$(ldi "$ho/.ldi.o")" = "$(ldi "$ho/.ldi-c.o")" ] || fail "long double globals on ${t%%:*} are not clang's: $(ldi "$ho/.ldi.o")"
  done
  echo "mooncc: long double constants at file scope are laid as clang lays them"
fi

# -fpatchable-function-entry=N,M: N nops, M ahead of the entry, a word to each pad's start in
# __patchable_function_entries; the attribute overrides per fn, (0,0) being the kernel's notrace
cat > "$ho/.pfe.c" <<'EOF'
int g(int);
int f(int x) { return g(x) + 1; }
__attribute__((patchable_function_entry(0, 0))) int nt(int x) { return g(x) * 2; }
__attribute__((patchable_function_entry(3, 1))) int own(int x) { return g(x) - 3; }
EOF
pfe() { awk -v f="<$1>:" '$2 == f { on = 1; next } /^[0-9a-f]+ </ { on = 0 } on { print $2 }' "$ho/.pfe.d" | head -"$2" | tr '\n' ' '; }
moonrun -fpatchable-function-entry=4,2 -c -o "$ho/.pfe.o" "$ho/.pfe.c" > /dev/null 2>&1 || fail "-fpatchable-function-entry compile"
objdump -d --no-show-raw-insn "$ho/.pfe.o" > "$ho/.pfe.d"
[ "$(pfe f 2)" = "nop nop " ] || fail "-fpatchable-function-entry=4,2: f does not open on 2 nops ($(pfe f 2))"
[ "$(pfe nt 1)" != "nop " ] || fail "patchable_function_entry(0,0) still padded nt"
[ "$(pfe own 2)" = "nop nop " ] || fail "patchable_function_entry(3,1): own does not open on 2 nops"
# a word per padded fn, each at its fn's entry less its pre-nops: f at -2, own at -1
readelf -rW "$ho/.pfe.o" | awk '/__patchable_function_entries/ { on = 1; next } /^Relocation section/ { on = 0 } on && /R_X86_64_64/ { print $NF }' > "$ho/.pfe.r"
[ "$(wc -l < "$ho/.pfe.r")" = 2 ] || fail "-fpatchable-function-entry: $(wc -l < "$ho/.pfe.r") entries, want 2 (nt has none)"
for fn in f:2 own:1; do
  a=$(nm "$ho/.pfe.o" | awk -v n="${fn%:*}" '$3 == n { print $1 }')
  grep -qx "$(printf %x $((0x$a - ${fn#*:})))" "$ho/.pfe.r" || fail "-fpatchable-function-entry: no entry at ${fn%:*}'s pad"
done
moonrun -t a64 -mbranch-protection=bti -fpatchable-function-entry=2 -c -o "$ho/.pfe.o" "$ho/.pfe.c" > /dev/null 2>&1 || fail "-fpatchable-function-entry on a64"
if command -v llvm-objdump > /dev/null; then
  llvm-objdump -d --no-show-raw-insn "$ho/.pfe.o" > "$ho/.pfe.d"
  [ "$(pfe f 3)" = "bti nop nop " ] || fail "-fpatchable-function-entry=2 on a64: f opens on $(pfe f 3), not bti nop nop"
fi
moonrun -t rv64 -fpatchable-function-entry=2 -c -o /dev/null "$ho/.pfe.c" > /dev/null 2>&1 || fail "-fpatchable-function-entry on rv64"
moonrun -t t32 -fpatchable-function-entry=2 -c -o /dev/null "$ho/.pfe.c" > /dev/null 2>&1 && fail "-fpatchable-function-entry taken on t32"
moonrun -fpatchable-function-entry=1,2 -c -o /dev/null "$ho/.pfe.c" > /dev/null 2>&1 && fail "-fpatchable-function-entry=1,2 taken"
echo "mooncc: -fpatchable-function-entry lays each fn's nop pad and its word, the attribute per fn"

# -fstack-protector-strong: a canary under the frame link, set from the guard at entry and
# checked on every way out; an overflow reaches __stack_chk_fail, a fair run answers as without
cat > "$ho/.ssp.c" <<'EOF'
#include <string.h>
#include <unistd.h>
unsigned long __stack_chk_guard = 0x5a5aa5a5deadbeefUL;
void __stack_chk_fail(void) { _exit(42); }
__attribute__((noinline)) int sum(const char *s) { char b[16]; strcpy(b, s); int t = 0; for (int i = 0; b[i]; i++) t += b[i]; return t; }
__attribute__((noinline)) int vla(int n) { int a[n]; for (int i = 0; i < n; i++) a[i] = i; int t = 0; for (int i = 0; i < n; i++) t += a[i]; return t; }
__attribute__((noinline)) void adr(int *p) { *p += 1; }
__attribute__((noinline)) int tk(int x) { adr(&x); return x; }
int main(int argc, char **argv) { return (sum(argc > 1 ? argv[1] : "hello") + vla(10) + tk(4)) & 127; }
EOF
moonrun -fstack-protector-strong -o "$ho/.ssp" "$ho/.ssp.c" > /dev/null 2>&1 || fail "-fstack-protector-strong compile"
"$ho/.ssp"; a=$?
$cc_g -O2 -fno-stack-protector -o "$ho/.sspgc" "$ho/.ssp.c" > /dev/null 2>&1 && "$ho/.sspgc"; b=$?
[ $a -eq $b ] || fail "-fstack-protector-strong: a fair run answers $a, gcc $b"
"$ho/.ssp" AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA; a=$?
[ $a -eq 42 ] || fail "-fstack-protector-strong: an overflow exits $a, not through __stack_chk_fail"
# which fns: -strong takes an array (or an aggregate holding one), a VLA, an address taken; -all every fn;
# the attributes per fn
cat > "$ho/.sspw.c" <<'EOF'
int g(int *);
int plain(int x) { return x * 3; }
int arr(int x) { int a[2] = { x, x }; return g(a); }
int adr(int x) { return g(&x); }
__attribute__((no_stack_protector)) int nsp(int x) { int a[2] = { x, x }; return g(a); }
__attribute__((stack_protect)) int sp(int x) { return x + 1; }
struct pl { int a; long b; };
struct pa { int a; struct { char c[4]; } in; };
struct pl mk(int);
struct pa mka(int);
int spl(int x) { struct pl s = mk(x); return s.a; }
int spa(int x) { struct pa s = mka(x); return s.in.c[x & 3]; }
int spi(int x) { int *p = &x; return g(p); }
int spt(int x) { long a, b; return (&a == &b) + x; }
EOF
sspw() {        # FLAGS.. -> the fns that read the guard
  moonrun "$@" -c -o "$ho/.sspw.o" "$ho/.sspw.c" > /dev/null 2>&1 || { echo compile; return; }
  objdump -dr "$ho/.sspw.o" | awk '/^[0-9a-f]+ </ { f = $2 } /__stack_chk_guard/ { print f }' | sort -u | tr -d '<>:' | tr '\n' ' '
}
[ "$(sspw -fstack-protector-strong)" = "adr arr sp spa spi " ] || fail "-fstack-protector-strong guards $(sspw -fstack-protector-strong), not adr arr sp spa spi"
[ "$(sspw -fstack-protector-all)" = "adr arr plain sp spa spi spl spt " ] || fail "-fstack-protector-all guards $(sspw -fstack-protector-all)"
[ "$(sspw -fstack-protector-explicit)" = "sp " ] || fail "-fstack-protector-explicit guards $(sspw -fstack-protector-explicit)"
[ "$(sspw)" = "" ] || fail "no -fstack-protector, and $(sspw) read the guard"
# the guard's modes: x86 off a segment (the kernel's gs and a symbol), a64 off a system register
moonrun -fstack-protector-all -mstack-protector-guard-reg=gs -mstack-protector-guard-symbol=__ref_stack_chk_guard \
  -c -o "$ho/.sspw.o" "$ho/.sspw.c" > /dev/null 2>&1 || fail "-mstack-protector-guard-reg=gs compile"
objdump -dr "$ho/.sspw.o" | grep -q '%gs:' && objdump -dr "$ho/.sspw.o" | grep -q '__ref_stack_chk_guard' ||
  fail "-mstack-protector-guard-reg=gs -symbol=: no %gs: load of the symbol"
moonrun -fstack-protector-all -mstack-protector-guard=tls -c -o "$ho/.sspw.o" "$ho/.sspw.c" > /dev/null 2>&1 || fail "-mstack-protector-guard=tls compile"
objdump -d "$ho/.sspw.o" | grep -q '%fs:' && objdump -d "$ho/.sspw.o" | grep -q '\$0x28,' || fail "-mstack-protector-guard=tls: not off %fs:0x28"
moonrun -t i386 -fstack-protector-all -mstack-protector-guard-reg=fs -mstack-protector-guard-symbol=__stack_chk_guard \
  -c -o /dev/null "$ho/.sspw.c" > /dev/null 2>&1 || fail "-fstack-protector on i386"
moonrun -t a64 -fstack-protector-all -mstack-protector-guard=sysreg -mstack-protector-guard-reg=sp_el0 \
  -mstack-protector-guard-offset=1024 -c -o "$ho/.sspw.o" "$ho/.sspw.c" > /dev/null 2>&1 || fail "-mstack-protector-guard=sysreg on a64"
if command -v llvm-objdump > /dev/null; then
  llvm-objdump -d "$ho/.sspw.o" | grep -qi 'mrs.*sp_el0' && llvm-objdump -d "$ho/.sspw.o" | grep -q '#0x400\]' ||
    fail "-mstack-protector-guard=sysreg: no sp_el0 load at 1024"
fi
for fl in "-t rv64" "-mstack-protector-guard-reg=es" "-t a64 -mstack-protector-guard=tls" "-t a64 -mstack-protector-guard=sysreg -mstack-protector-guard-reg=sp_el0 -mstack-protector-guard-offset=4"; do
  moonrun $fl -fstack-protector-strong -c -o /dev/null "$ho/.sspw.c" > /dev/null 2>&1; r=$?
  [ $r -eq 2 ] || fail "-fstack-protector-strong $fl: exit $r, not refused"
done
echo "mooncc: -fstack-protector guards the fns its level names, an overflow reaches __stack_chk_fail, the guard's modes"

# the x86-64 kernel's -m set: -mcmodel=kernel and -mno-fp-ret-in-387 ask nothing of x64's code
# (rip-relative, abs64 words, long double in xmm0); -mskip-rax-setup leaves al unset at a
# varargs call; -mstack-alignment=8 realigns a 16-aligned local; the thunk asks send every
# indirect branch through __x86_indirect_thunk_REG and every return through __x86_return_thunk;
# -mretpoline lays the thunk at each site instead, i386 too
cat > "$ho/.r3.c" <<'EOF'
int pf(const char *, ...);
int h(int);
extern int (*fp)(int);
__attribute__((noinline)) void va(long x) { pf("", x); }
__attribute__((noinline)) int sum16(int n) { int a[4] __attribute__((aligned(16))) = { n, n + 1, n + 2, n + 3 }; int *p = a; return ((unsigned long)p & 15) ? -1 : p[0] + p[1] + p[2] + p[3]; }
__attribute__((noinline)) int cl(int x) { return fp(x) + 1; }
__attribute__((noinline)) int tl(int x) { return fp(x); }
__attribute__((noinline)) int pr(int (*q)(int), int x) { return q(x) * 2; }
__attribute__((noinline)) int sw(int x) { switch (x) { case 0: return h(3); case 1: return 7; case 2: return h(9); case 3: return 11; case 4: return 2; case 5: return h(1); case 6: return 5; } return 0; }
EOF
moonrun -c -o "$ho/.r3a.o" "$ho/.r3.c" > /dev/null 2>&1 || fail "r3: plain compile"
moonrun -mcmodel=kernel -mno-fp-ret-in-387 -mno-red-zone -mcmodel=small -mindirect-branch=keep -mfunction-return=keep \
  -c -o "$ho/.r3b.o" "$ho/.r3.c" > /dev/null 2>&1 || fail "r3: -mcmodel=kernel -mno-fp-ret-in-387 compile"
cmp -s "$ho/.r3a.o" "$ho/.r3b.o" || fail "r3: -mcmodel=kernel -mno-fp-ret-in-387 changed x64's code"
r3fn() {        # OBJ FN -> FN's disassembly, one insn a line
  objdump -dr --no-show-raw-insn "$1" | awk -v f="<$2>:" '$2 == f { on = 1; next } /^[0-9a-f]+ </ { on = 0 } on'
}
r3fn "$ho/.r3a.o" va | grep -q '%eax' || fail "r3: a varargs call sets no al"
moonrun -mskip-rax-setup -c -o "$ho/.r3b.o" "$ho/.r3.c" > /dev/null 2>&1 || fail "r3: -mskip-rax-setup compile"
r3fn "$ho/.r3b.o" va | grep -q '%eax' && fail "-mskip-rax-setup: va still sets al"
moonrun -mstack-alignment=8 -c -o "$ho/.r3b.o" "$ho/.r3.c" > /dev/null 2>&1 || fail "r3: -mstack-alignment=8 compile"
r3fn "$ho/.r3a.o" sum16 | grep -q 'and .*0xfffffffffffffff0' && fail "r3: a 16-aligned local realigned on a 16-aligned stack"
r3fn "$ho/.r3b.o" sum16 | grep -q 'and .*0xfffffffffffffff0' || fail "-mstack-alignment=8: sum16's aligned local is not realigned"
cmp -s "$ho/.r3a.o" "$ho/.r3b.o" && fail "-mstack-alignment=8 changed nothing"
printf 'int f(int n) { __int128 a[n]; a[0] = n; return (int)a[0]; }\n' > "$ho/.r3v.c"
moonrun -mstack-alignment=8 -c -o /dev/null "$ho/.r3v.c" > /dev/null 2>&1 && fail "-mstack-alignment=8 took a VLA of 16-aligned elements"
th="-mindirect-branch=thunk-extern -mfunction-return=thunk-extern -mindirect-branch-register -mindirect-branch-cs-prefix"
moonrun $th -c -o "$ho/.r3b.o" "$ho/.r3.c" > /dev/null 2>&1 || fail "r3: the thunk asks compile"
objdump -d --no-show-raw-insn "$ho/.r3b.o" > "$ho/.r3b.d"
grep -Eq '(call|jmp) +\*|[[:space:]]ret$' "$ho/.r3b.d" && fail "r3: an indirect branch or a ret outside the thunks: $(grep -E '(call|jmp) +\*|[[:space:]]ret$' "$ho/.r3b.d" | head -1)"
objdump -r "$ho/.r3b.o" | grep -q '__x86_indirect_thunk_' || fail "r3: no __x86_indirect_thunk_ call"
objdump -r "$ho/.r3b.o" | grep -q '__x86_return_thunk' || fail "r3: no __x86_return_thunk jump"
# ..and a run: thunks that branch plainly answer as the unthunked build
cat > "$ho/.r3m.c" <<'EOF'
int pf(const char *s, ...) { return s[0]; }
int h(int x) { return x * 5; }
int (*fp)(int) = h;
void va(long);
int sum16(int), cl(int), tl(int), pr(int (*)(int), int), sw(int);
__asm__(".globl __x86_return_thunk\n__x86_return_thunk: ret\n"
        ".irp r,rax,rcx,rdx,rbx,rbp,rsi,rdi,r8,r9,r10,r11,r12,r13,r14,r15\n"
        ".globl __x86_indirect_thunk_\\r\n__x86_indirect_thunk_\\r: jmp *%\\r\n.endr\n");
int main(void) { int t = 0; va(3); for (int i = 0; i < 8; i++) t += sw(i); return (t + sum16(4) + cl(2) + tl(3) + pr(h, 1)) & 127; }
EOF
$cc_g -O2 -o "$ho/.r3g" "$ho/.r3m.c" "$ho/.r3.c" > /dev/null 2>&1 && "$ho/.r3g"; b=$?
moonrun $th -mstack-alignment=8 -mskip-rax-setup -o "$ho/.r3" "$ho/.r3m.c" "$ho/.r3.c" > /dev/null 2>&1 || fail "r3: the thunked link"
"$ho/.r3"; a=$?
[ $a -eq $b ] || fail "r3: the thunked run answers $a, gcc $b"
# -mretpoline (the vdso's ask) lays each thunk at its site, on x64 and i386: no plain indirect branch
for t in x64 i386; do
  for fl in -mretpoline -mindirect-branch=thunk-inline; do
    moonrun -t $t $fl -c -o "$ho/.r3i.o" "$ho/.r3.c" > /dev/null 2>&1 || fail "r3: -t $t $fl compile"
    objdump -d --no-show-raw-insn "$ho/.r3i.o" > "$ho/.r3i.d"
    grep -Eq '(call|jmp) +\*' "$ho/.r3i.d" && fail "r3: -t $t $fl: a plain indirect branch: $(grep -E '(call|jmp) +\*' "$ho/.r3i.d" | head -1)"
    grep -q 'lfence' "$ho/.r3i.d" || fail "r3: -t $t $fl: no retpoline laid"
    objdump -r "$ho/.r3i.o" | grep -q '__x86_indirect_thunk_' && fail "r3: -t $t $fl names the kernel's thunk"
  done
done
moonrun -mretpoline -o "$ho/.r3" "$ho/.r3m.c" "$ho/.r3.c" > /dev/null 2>&1 || fail "r3: the retpoline link"
"$ho/.r3"; a=$?
[ $a -eq $b ] || fail "r3: the retpoline run answers $a, gcc $b"
for fl in "-mcmodel=large" "-mcmodel=medium" "-mstack-alignment=4" "-mindirect-branch=thunk" "-mfunction-return=thunk-inline" \
          "-t a64 -mskip-rax-setup" "-t i386 -mno-fp-ret-in-387" "-t i386 -mindirect-branch=thunk-extern" "-t a64 -mretpoline"; do
  moonrun $fl -c -o /dev/null "$ho/.r3.c" > /dev/null 2>&1; r=$?
  [ $r -eq 2 ] || fail "r3: $fl: exit $r, not refused"
done
echo "mooncc: the x86-64 kernel's -m set: the code model, al, the 8-aligned stack, the retpoline and return thunks, the vdso's inline retpoline"

# -- C11 conditional features (6.10.8.3), per target
# ours alone (gcc has atomics): a claimed absence sends portable code down a fallback
# cok/cno TGT SRC MSG: mooncc -t TGT builds (cok) or refuses (cno) the printf format SRC
cok() { printf "$2" > "$ho/.feat.c"; moonrun -c -t "$1" -o /dev/null "$ho/.feat.c" > /dev/null 2>&1 || fail "$3"; }
cno() { printf "$2" > "$ho/.feat.c"; moonrun -c -t "$1" -o /dev/null "$ho/.feat.c" > /dev/null 2>&1 && fail "$3"; }
# cwhy TGT SRC WHY: a refusal that says WHY
cwhy() { printf "$2" > "$ho/.feat.c"; moonrun -c -t "$1" -o /dev/null "$ho/.feat.c" 2>&1 | grep -qF -- "$3" || fail "refused otherwise than '$3'"; }
c11feat() {                        # TGT MACRO want(1 present | 0 absent)
  if [ "$3" = 1 ]; then b="#ifndef $2"; else b="#ifdef $2"; fi
  cok "$1" "$b\n#error no\n#endif\nint m(void){return 0;}\n" "C11 feature macro $2 on $1 (want present=$3)"
}
featby() {                         # TGT MACRO SRC: the absence is claimed exactly where SRC refuses
  printf "$3" > "$ho/.feat.c"
  if moonrun -c -t "$1" -o /dev/null "$ho/.feat.c" > /dev/null 2>&1; then c11feat "$1" "$2" 0; else c11feat "$1" "$2" 1; fi
}
cx='double _Complex m(double _Complex a, double _Complex b){ return a * b + a / b; }\n'
atm='#include <stdatomic.h>\n_Atomic char c; atomic_short s; _Atomic(long) l;\nlong m(void){ c++; s *= 2; atomic_fetch_add(&l, 1); return l += c + s; }\n'
vla='int m(int n){ int a[n]; a[n - 1] = 1; int (*p)[n] = &a; return (*p)[n - 1] + sizeof a; }\n'
# __CHAR16_TYPE__ and __CHAR32_TYPE__ as gcc and clang lay them: the least unsigned types
chty='_Static_assert(_Generic((__CHAR16_TYPE__) 0, __UINT_LEAST16_TYPE__: 1, default: 0) && _Generic((__CHAR32_TYPE__) 0, __UINT_LEAST32_TYPE__: 1, default: 0), "char types");\n'
for t in x64 i386 i386m16 a64 rv64 rv32 t32 t32sp t16 t32a mips xtensa wasm avr; do
  for mac in __STDC_UTF_16__ __STDC_UTF_32__; do
    c11feat "$t" "$mac" 1
  done
  case $t in x64|a64|i386|rv64|rv32|t32a|mips) c11feat "$t" __STDC_NO_THREADS__ 0 ;; *) c11feat "$t" __STDC_NO_THREADS__ 1 ;; esac
  featby "$t" __STDC_NO_COMPLEX__ "$cx"
  featby "$t" __STDC_NO_VLA__ "$vla"
  featby "$t" __STDC_NO_ATOMICS__ "$atm"
  cok "$t" "$chty" "$t: __CHAR16_TYPE__ or __CHAR32_TYPE__ is not its least unsigned type"
done
cok x64 '#include <uchar.h>\n_Static_assert(_Generic((char16_t) 0, __CHAR16_TYPE__: 1, default: 0) && _Generic((char32_t) 0, __CHAR32_TYPE__: 1, default: 0), "uchar");\n' "uchar.h's char16_t and char32_t are not the predefines"
cok x64 "$cx" "x64 refused _Complex"; cok x64 "$vla" "x64 refused a VLA"
cno avr "$cx" "avr took _Complex: lift its __STDC_NO_COMPLEX__"
# tgmath.h has no long double arm until long double's math is in: such an argument refuses
cok x64 '#include <tgmath.h>\ndouble m(float f, int n){ return sin(f) + pow(f, n); }\n' "tgmath.h over a float and an int"
cwhy x64 '#include <tgmath.h>\nlong double m(long double x){ return sin(x); }\n' "_Generic: no association takes long double, and there is no default"
cwhy x64 'int m(void){ return _Generic((const char *) 0, char *: 1); }\n' "_Generic: no association takes const char *"
# CMPLX is a constant expression through __builtin_complex; CMPLXL is there where long double is double
cok x64 '#include <complex.h>\n#include <math.h>\nstatic double _Complex z = CMPLX(INFINITY, NAN);\nstatic float _Complex f = CMPLXF(1, 2);\n' "CMPLX in a static initializer"
cok t32 '#include <complex.h>\nstatic long double _Complex z = CMPLXL(1, 2);\n' "CMPLXL where long double is double"
cwhy x64 '_Complex double m(void){ return __builtin_complex(1.0, 2.0f); }\n' "__builtin_complex wants two operands of one real floating type"
cwhy x64 '_Complex long double m(void){ return __builtin_complex(1.0L, 2.0); }\n' "__builtin_complex wants two operands of one real floating type"
# complex arithmetic in a static initializer folds as the run time computes it, bit for bit:
# float steps in singles, cdiv.c's division with its scaling. a part not finite, a zero divisor,
# or x87's long double refuse
cat > "$ho/.cxs.c" <<'EOF'
#include <string.h>
#define K(n, e) static double _Complex s##n = e; static double _Complex r##n(volatile double _Complex *v) { (void) v; return e; }
#define KF(n, e) static float _Complex s##n = e; static float _Complex r##n(volatile double _Complex *v) { (void) v; return e; }
K(0, (0.1 + 0.2i) * (0.3 + 0.7i))
K(1, (1.0 + 2.0i) / (3.0 + 7.0i))
K(2, (7.0 + 3.0i) / (2.0 + 0.1i))
K(3, (1e300 + 1e300i) / (1e308 + 1e307i))
K(4, (1e-310 + 3e-310i) / (3e-310 + 1e-300i))
K(5, (0.1 + 0.3i) / 0.7)
K(6, -(0.1 + 0.2i) * 3.3)
KF(7, __builtin_complex(1.1f, 2.3f) * __builtin_complex(0.7f, 1.9f))
KF(8, __builtin_complex(1.1f, 2.3f) / __builtin_complex(0.7f, 1.9f))
KF(9, __builtin_complex(1.1f, 2.3f) / 0.7f)
KF(10, __builtin_complex(1.1f, 2.3f) + 0.7)
K(11, (1e-320 + 1e-320i) / (1e-321 + 2e-321i))
int main(void)
{
  volatile double _Complex v = 0;
  int r = 0;
#define C(n) { __typeof__(s##n) x = r##n(&v); r |= (memcmp(&x, &s##n, sizeof x) != 0) << n; }
  C(0) C(1) C(2) C(3) C(4) C(5) C(6) C(7) C(8) C(9) C(10) C(11)
  return r;
}
EOF
moonrun -o "$ho/.cxs" "$ho/.cxs.c" > /dev/null 2>&1 && "$ho/.cxs" || fail "a static complex folded otherwise than the run time computes it"
cwhy x64 'double _Complex z = __builtin_complex(__builtin_inf(), 1.0) * 2.0i;\n' "cannot lay the initializer of 'z'"
cwhy x64 'double _Complex z = (1.0 + 2.0i) / (0.0 * 1.0i);\n' "cannot lay the initializer of 'z'"
cwhy x64 'double _Complex z = (1.0 + 2.0i) / 0.0;\n' "cannot lay the initializer of 'z'"
cwhy x64 'long double _Complex z = (1.0L + 2.0Li) * 2.0;\n' "cannot lay the initializer of 'z'"
cwhy x64 'struct s { int a; };\nint m(struct s x){ return __real__ x; }\n' "__real__ of a type with no parts"
# a musttail is clang's: a call into the caller's prototype, nothing variadic, on every framing
mtd='typedef struct g *vt(struct g *restrict, long *restrict);\nvt h;\n'
for t in x64 a64 rv64 t32; do
  cok $t 'int g(int);\nint f(int a) { __attribute__((musttail)) return g(a + 1); }\nsigned char h(signed char);\nsigned char k(signed char c) { __attribute__((musttail)) return h(c); }\n' "a musttail into the caller's prototype on $t"
  cok $t "$mtd"'struct g *f(struct g *restrict g, long *restrict s) { __attribute__((musttail)) return h(g, s); }\n' "a musttail into a typedef-declared callee on $t"
  cwhy $t 'long g(long);\nint f(int a) { __attribute__((musttail)) return g(a); }\n' "a musttail into a prototype unlike its caller's"
  cwhy $t 'int g(int, int, int, int);\nint f(int a, int b, int c, int d, int e) { __attribute__((musttail)) return g(a, b, c, d); }\n' "a musttail into a prototype unlike its caller's"
  cwhy $t 'int g(const int *);\nint f(int *p) { __attribute__((musttail)) return g(p); }\n' "a musttail into a prototype unlike its caller's"
  cwhy $t 'int g(int);\nint f(int a) { __attribute__((musttail)) return g(a) + 1; }\n' "a musttail whose return value is not a call"
  cwhy $t 'int g(int, ...);\nint f(int a) { __attribute__((musttail)) return g(a); }\n' "a musttail and a variadic function"
done
# a function redeclared keeps a compatible prototype: qualifiers at the top, an array for a
# pointer, `f()` and a typedef pass; another type, count or `...` refuses
ct="conflicting types for 'f'"
cok x64 'int f(int);\nint f(const int x) { return x; }\nint f();\ntypedef int ft(int);\nft f;\nint g(int a[]);\nint g(int *a);\nint h(int (), int);\nint h(int (*p)(), int i) { return p(i); }\n' "a function redeclared with a compatible prototype"
cok x64 'int f(c) char c; { return c; }\nstruct s;\nint g(struct s *);\nstruct s { int a; };\nint g(struct s *p) { return p->a; }\n' "a K&R definition, a struct completed between prototypes"
cwhy x64 'struct s { int a; };\nstatic long f(long pid, int k);\nlong g(void) { return f(1, 2); }\nstatic long f(struct s *p, int k) { return p ? p->a + k : k; }\n' "$ct"
cwhy x64 'int f(int);\nlong f(int);\n' "$ct"
cwhy x64 'int f(int, int);\nint f(int);\n' "$ct"
cwhy x64 'int f(const char *);\nint f(char *);\n' "$ct"
cwhy x64 'int f(int, ...);\nint f(int);\n' "$ct"
cwhy x64 'void g(void) { int f(int); }\nlong f(long x) { return x; }\n' "$ct"
# an enum is its own type: compatible with the integer type it lays as, never with another enum
cok x64 'enum a { A0 };\nint f(enum a);\nint f(unsigned);\nenum a x;\nextern unsigned x;\n' "an enum redeclared as the integer type it lays as"
cwhy x64 'enum a { A0 };\nenum b { B0 };\nint f(enum a);\nint f(enum b);\n' "$ct"
cwhy x64 'enum a { A0 };\nenum b { B0 };\nint f(enum a *);\nint f(enum b *);\n' "$ct"
# a function's aligned(N) lands it on N, its object's .text asking N, and __alignof__ answers N
printf '#include <stdio.h>\nvoid g(void) {}\nvoid fa(void) __attribute__((aligned(256)));\nvoid fa(void) {}\nint main(void) { return (long) fa %% 256 != 0 || __alignof__(fa) != 256; }\n' > "$ho/.fa256.c"
moonrun -o "$ho/.fa256" "$ho/.fa256.c" > /dev/null 2>&1 && "$ho/.fa256" || fail "an aligned(256) function is not on 256, or __alignof__ says otherwise"
# an in-out asm operand's lvalue is worked out once: its call runs once
printf 'int n, d[2] = {5, 6};\nint *at(void) { return &d[n++]; }\nint main(void) { __asm__ ("" : "+r"(*at())); return n != 1 || d[0] != 5; }\n' > "$ho/.asmx.c"
moonrun -o "$ho/.asmx" "$ho/.asmx.c" > /dev/null 2>&1 && "$ho/.asmx" || fail "an in-out asm operand's lvalue was evaluated twice"
# gcc's variably modified struct member refuses by name, as clang does, never a wrong sizeof
cwhy x64 'int f(int n) { struct { int c[n + 2]; } s; return sizeof s; }\n' "a variably modified member 'c' in a struct"
# a TU of only a _Static_assert compiles; a failing one refuses
cok x64 '_Static_assert(1, "ok");' "a TU of one _Static_assert"
cok x64 '_Static_assert(-1, "ok");' "a _Static_assert of a negative (nonzero is true)"
cok x64 'static const char m[] = "GPL"; _Static_assert(sizeof(m) - 1 == __builtin_strlen("GPL"), "modinfo");
_Static_assert(__builtin_strlen("a\\0b" "c") == 1, "nul"); _Static_assert(__builtin_strlen("") - 1 > 0, "size_t");
int a[__builtin_strlen("ab")]; _Static_assert(sizeof a == 2 * sizeof(int), "a size");' "strlen of a literal folds, a size_t"
cno x64 '_Static_assert(__builtin_strlen("ab") == 3, "short");' "a FALSE strlen _Static_assert passed"
# floats fold in their own type, each result rounded there; avr's double is a binary32
sa() { printf 'extern int x; int f(void); int g;\n_Static_assert(%s, "c");\n' "$1"; }
cok x64 "$(sa '1.5 > 1 && 0.1f + 0.2f == 0.3f && 1.1f != 1.1 && (float)16777217 == 16777216 && (double)1 / 3 * 3 == 1')" "a float _Static_assert, folded in its types"
cok x64 "$(sa '!0.0 && 0.5 && (0.0 ? 0 : 1) && (int)-2.7 == -2 && -0.0 == 0.0')" "a float as a condition"
cno x64 "$(sa '0.1 + 0.2 == 0.3')" "a FALSE double _Static_assert passed"
cok avr "$(sa '0.1 + 0.2 == 0.3 && 1.5 > 1')" "avr: a double _Static_assert, folded as binary32"
cno avr "$(sa '1.5 < 1')" "avr: a FALSE double _Static_assert passed"
# a long double folds in its own format: x87's, binary128's, a double's on arm
cok x64 "$(sa '1.0L + 1e-17L > 1.0L && (long double)1 / 3 != 1.0 / 3 && (int)2.9L == 2')" "x64: an x87 long double _Static_assert"
cok a64 "$(sa '1.0L + 1e-30L > 1.0L && 1e4000L > 1e300L')" "a64: a binary128 long double _Static_assert"
cok t32 "$(sa '1.0L + 1e-17L == 1.0L && 1e4000L > 1e300L')" "t32: a long double that is a double"
cno x64 "$(sa '1.0L + 1e-17L == 1.0L')" "x64: a FALSE x87 _Static_assert passed"
# a literal or a conversion past range is an infinity; an operation's overflow is no constant
cok x64 "$(sa '1e999 > 0 && (float)1e300 > 1e38f && (float)-1e300 < 0 && (double)(float)1e300 > 1e300')" "infinities in a _Static_assert"
cno x64 "$(sa '(float)-1e300 > 0')" "a FALSE infinite _Static_assert passed"
for e in '1e30f * 1e10f > 0' '1.0 / 0.0 > 0' '1e300 * 1e300 > 0'; do
  cwhy x64 "$(sa "$e")" "expression in static assertion is not constant"
done
# a decided side answers alone; an object's address is constant
cok x64 "$(sa '!(0 && x) && (1 || x) && &g != 0')" "a short-circuit and an address in a _Static_assert"
# a narrow literal's byte folds, as plain char
cok x64 "$(sa '"ab"[1] == 98 && 1["ab"] == 98 && *"ab" == 97 && *("ab" + 1) == 98 && "ab"[2] == 0 && "\\xff"[0] < 0')" "a literal's bytes in a _Static_assert"
cok t32 "$(sa '"\\xff"[0] > 0')" "t32: a literal's byte as an unsigned plain char"
cno x64 "$(sa '"ab"[0] == 98')" "a FALSE literal-byte _Static_assert passed"
# a non-constant operand refuses, by name
for e in 'x' 'f()' '(1, 1)' '(g = 1)' '*(int *)0' '"ab"[3] == 0' 'x > 0.5'; do
  cwhy x64 "$(sa "$e")" "expression in static assertion is not constant"
done
cno x64 '_Static_assert(0, "boom");' "a FAILING lone _Static_assert passed"

# C11 6.9p3: one definition per object; a tentative one (no initializer) may repeat
cno x64 'static const int a = 1;\nstatic const int a = 2;\n' "a file-scope object defined twice was accepted"
cno x64 'int b = 1;\nextern int b;\nint b = 2;\n' "a file-scope object defined twice past an extern was accepted"
cok x64 'int c;\nint c = 2;\nint c;\nextern int c;\nstatic int e;\nstatic int e = 3;\nint m(void){return c + e;}\n' "tentative definitions beside one with an initializer"
# __extension__ leads a declaration, a member or an operand, as gcc and clang take it, and is no qualifier
cok x64 '__extension__ __extension__ static int x;\n__extension__ typedef long long ll;\nstruct s { __extension__ union { int a; long b; }; };\nint m(void){ __extension__ int z = 1; return __extension__ (z + x); }\n' "__extension__ leading a declaration, a member and an operand"
for src in 'int __extension__ x;' 'static __extension__ int x;' 'extern __extension__ int x;' 'int * __extension__ p;' 'struct s { int __extension__ y; };' 'void f(int __extension__ a);'; do
  cno x64 "$src\n" "__extension__ inside a declaration's specifiers was accepted: $src"
done
# a type name names nothing (6.7.7)
cno x64 'int m(void){ return sizeof(int x); }\n' "a named declarator in a type name was accepted"
cno x64 'int m(void){ return (int y)3; }\n' "a named declarator in a cast was accepted"
cok x64 'int m(void){ return sizeof(int (*)(int x)) + sizeof(struct { int k; }); }\n' "a type name over a named parameter or a member"

# C11 6.5.16.1: an int reaches a pointer only as a null pointer constant
cno x64 'struct s;\nstatic struct s *f(int x){ if (x) return 1; return 0; }\nint m(void){return f(0) != 0;}\n' "an int returned where a pointer is owed was accepted"
cok x64 'struct s;\nstatic struct s *f(int x){ if (x) return (struct s*)1; return 0; }\nint m(void){return 0;}\n' "a CAST to the pointer type must still pass"

# a file-scope bound that does not fold refuses by name, never laid as a pointer's worth
printf 'int n = 3;\nstatic int x[n];\nstruct S { int a[4]; };\nint i;\nchar y[__builtin_offsetof(struct S, a[i])];\n' > "$ho/.feat.c"
moonrun -c -t x64 -o /dev/null "$ho/.feat.c" 2>&1 | grep -q "variably modified 'x' at file scope" \
  || fail "a variably modified object at file scope was not refused by name"
cno x64 'struct S { int a[4]; };\nint i;\nchar y[__builtin_offsetof(struct S, a[i])];\n' "a runtime offsetof as a file-scope bound was accepted"

# cleanup refuses what it cannot carry: a dropped call is a lock never released
clref() {
  printf "$1" > "$ho/.feat.c"
  moonrun -c -t x64 -o /dev/null "$ho/.feat.c" 2>&1 | grep -q "$2" || fail "cleanup: $3"
}
clref 'static void d(int *p){ (void)p; }\nint m(int x){ if (x) goto in; { int k __attribute__((cleanup(d))) = 1; in: return k; } }\n' \
  "a jump into the scope of a cleanup variable" "a goto into the scope was not refused"
clref 'static void d(int *p){ (void)p; }\nint m(int x){ switch (x) { int k __attribute__((cleanup(d))) = 1; case 1: return k; } return 0; }\n' \
  "a jump into the scope of a cleanup variable" "a case into the scope was not refused"
clref 'static void d(int *p){ (void)p; }\nint m(int x){ void *t = &&out; { int k __attribute__((cleanup(d))) = 1; if (x) goto *t; return k; } out: return 0; }\n' \
  "a jump into the scope of a cleanup variable" "a computed goto out of the scope was not refused"
clref 'static void d(int *p){ (void)p; }\nint m(void){ int __attribute__((cleanup(d))) a = 1, b = 2; return a + b; }\n' \
  "a cleanup wants one automatic variable" "the specifiers of two declarators were not refused"
clref 'static void d(int *p){ (void)p; }\nint m(void){ static int k __attribute__((cleanup(d))) = 1; return k; }\n' \
  "a cleanup wants one automatic variable" "a static was not refused"
clref 'static void d(int *p){ (void)p; }\nint g __attribute__((cleanup(d)));\nint m(void){ return g; }\n' \
  "cleanup)) is not carried out" "file scope was skipped"

# file-scope asm refuses by name what it cannot lay: an unread directive, cross-section
# label arithmetic, a `- .` word on arm32, any on wasm
taref() {
  printf "$1" > "$ho/.feat.c"
  moonrun -c -t "$2" -o /dev/null "$ho/.feat.c" 2>&1 | grep -q "$3" || fail "file-scope asm: $4"
}
taref 'asm(".stabs 1");\n' x64 "gas-directive" "an unread directive was not refused"
taref 'asm(".data\\na: .long a - b\\n.text\\nb:");\n' x64 "gas-data" "a label difference across sections was not refused"
taref 'int f(void){return 0;}\nasm(".data\\n.long f - .");\n' t32 "gas-data-pcrel" "a pc-relative word on arm32 was not refused"
taref 'asm(".data\\n.byte 1");\n' wasm "wasm: no file-scope asm" "wasm took a file-scope asm"
# an "i" operand must be constant: not a local, nor a global a local shadows
taref 'int f(int b){asm("# %%0" : : "i"(b)); return 0;}\n' x64 "not a constant" "a local as an \"i\" operand was not refused"
taref 'int g;\nint f(void){int g = 1; g++; asm("# %%c0" : : "i"(&g)); return g;}\n' x64 "not a constant" "a shadowed global as an \"i\" operand was not refused"
taref 'asm(".data\\n2: .quad 0\\n.org 2b + 4");\n' x64 "gas-org" "an .org behind its section was not refused"
# a reached .error refuses by name
taref 'asm(".set .Lx, 2\\n.if (.Lx != 1)\\n.error \\"bad\\"\\n.endif");\n' x64 "gas-error" "a reached .error was not refused"
# a flag output has an x64 lane only
taref 'int f(long x){int z; asm("cmp %%1, #0" : "=@cceq"(z) : "r"(x)); return z;}\n' a64 "a64: no asm flag output" "an a64 flag output was not refused by name"
# a %gs: store to an absolute address has no register to reach it through
taref 'void f(long x){asm volatile("movq %%0, %%%%gs:40" : : "r"(x));}\n' x64 "gas-x64-seg" "a gs store to an absolute address was not refused"
# opcodes 64-bit mode dropped refuse by name
taref 'void f(void){asm volatile("lcallw $0xc000,$3");}\n' x64 "\"lcallw\", which 64-bit mode has no encoding for" "a direct far call was not refused by name"
taref 'void f(void){asm volatile("pusha");}\n' x64 "\"pusha\", which 64-bit mode" "pusha was not refused by name"

# a .s is its own file-scope asm; a .S is preprocessed first (include, macros, #if,
# numeric labels)
if [ "$(uname -m)" = x86_64 ]; then
cat > "$ho/.as1.s" <<'EOF'
	.text
	.globl	ans
ans:	movl	$40, %eax
	addl	two(%rip), %eax
	ret
	.data
two:	.long	2
EOF
cat > "$ho/.as2.h" <<'EOF'
#define TWO 2
#define GLOBAL(n) .globl n ; n:
EOF
cat > "$ho/.as2.S" <<'EOF'
#include ".as2.h"
	.text
GLOBAL(sum)		// 1..n doubled, n in %rdi
	xorl	%eax, %eax
1:	testq	%rdi, %rdi	# a gas comment
	je	2f
	addq	%rdi, %rax
	decq	%rdi
	jmp	1b
2:
#if TWO > 1
	imulq	$TWO, %rax, %rax
#endif
	ret
EOF
printf 'int ans(void); long sum(long);\nint main(void){ return ans() == 42 && sum(5) == 30 ? 0 : 1; }\n' > "$ho/.asm.c"
moonrun -o "$ho/.asm" "$ho/.asm.c" "$ho/.as1.s" "$ho/.as2.S" > /dev/null 2>&1 || fail "a .s and a .S did not build"
"$ho/.asm" || fail "a .s and a .S built, and answered wrong"
fi

# a .S's header is assembly too: lines keep their breaks, `\name` is a macro argument,
# `wx\n` is one word; on arm a `#` past code is an immediate, not a comment
cat > "$ho/.as3.h" <<'EOF'
	.irp	num,0,1,2
	.equ	.L__gpr_num_x\num, \num
	.endr
	.macro	ext, insn, fixup, uaccess_is_write
	.pushsection __ex_table, "a"; .long ((\insn) - .); .long ((\fixup) - .); .short (\uaccess_is_write); .popsection
	.endm
	.irp	n,0,1,2
wx\n	.req	w\n
	.endr
	.macro	lsz, reg, tmp
	ubfm	\tmp, \tmp, #16, #19
	mov	\reg, #4
	add	\reg, \reg, #3
	.endm
EOF
cat > "$ho/.as3.S" <<'EOF'
#include ".as3.h"
	.text
g:	lsz	x0, x1
	lsl	x0, x0, #2
	.globl	f
f:	mov	wx1, wx2
1:	ret
	ext	f, 1b, .L__gpr_num_x2
EOF
moonrun -c -t a64 -o "$ho/.as3.o" "$ho/.as3.S" > /dev/null 2>&1 || fail "a .S whose header holds gas macros did not assemble"
readelf -SW "$ho/.as3.o" 2>/dev/null | grep -q __ex_table || fail "a .S's header macro laid no __ex_table"
readelf -x .text "$ho/.as3.o" 2>/dev/null | grep -q "214c50d3 800080d2 000c0091 00f47ed3" \
  || fail "a .S's arm immediates were not laid as written"
# tbz's 14-bit field: a label past it refuses; an outside target is a TSTBR14
printf '1:\n\t.rept 8193\n\tnop\n\t.endr\n\ttbz x0, #1, 1b\n' > "$ho/.tbz.s"
moonrun -c -t a64 -o "$ho/.tbz.o" "$ho/.tbz.s" > /dev/null 2>&1 && fail "a tbz past its 14-bit field was laid"
printf '\t.globl f\nf:\ttbz x0, #3, ext\n\tret\n' > "$ho/.tbz.s"
moonrun -c -t a64 -o "$ho/.tbz.o" "$ho/.tbz.s" > /dev/null 2>&1 || fail "a tbz to an outside label did not assemble"
readelf -rW "$ho/.tbz.o" 2>/dev/null | grep -q "R_AARCH64_TSTBR14.*ext" || fail "a tbz to an outside label laid no TSTBR14"
# a branch in a section without x resolves in place, no relocation
printf '\t.pushsection .idmap.text, "a"\n1:\tnop\n\tcbnz w1, 1b\n\tb.ne 1b\n\ttbz w1, #1, 1b\n\tb 1b\n\t.popsection\n' > "$ho/.dbr.s"
moonrun -c -t a64 -o "$ho/.dbr.o" "$ho/.dbr.s" > /dev/null 2>&1 || fail "branches in a data section did not assemble"
readelf -rW "$ho/.dbr.o" 2>/dev/null | grep -q R_AARCH64 && fail "a branch inside a data section laid a relocation"
readelf -x .idmap.text "$ho/.dbr.o" 2>/dev/null | grep -q "1f2003d5 e1ffff35 c1ffff54 a1ff0f36" \
  || fail "branches inside a data section were not resolved in place"
# .incbin, whole or skip/count, found through -I; a `//` in a string is no comment
mkdir -p "$ho/.incd" && printf 'ABCDEFGHIJ' > "$ho/.incd/.inc.bin"
printf '\t.section .rodata\n\t.incbin ".inc.bin"\n\t.incbin ".inc.bin", 2, 3\n\t.ascii "a//b"\n' > "$ho/.inc.S"
moonrun -c -t a64 -I "$ho/.incd" -o "$ho/.inc.o" "$ho/.inc.S" > /dev/null 2>&1 || fail "an .incbin did not assemble"
readelf -x .rodata "$ho/.inc.o" 2>/dev/null | grep -q "41424344 45464748 494a4344 45612f2f" \
  || fail "an .incbin's bytes were not laid as llvm-mc lays them"
moonrun -c -t a64 -o "$ho/.inc.o" "$ho/.inc.S" > /dev/null 2>&1 && fail "an .incbin of a file nowhere on the path was laid"
# ..and in a C file's file-scope asm (kernel/configs.c)
printf 'asm(".pushsection .rodata, \\"a\\"\\n.globl blob\\nblob:\\n.incbin \\".inc.bin\\", 2, 4\\n.globl blob_end\\nblob_end:\\n.popsection\\n");\nextern const char blob[], blob_end[];\nint main(void){ return (int)(blob_end - blob) * 10 + blob[3] - 70; }\n' > "$ho/.incc.c"
moonrun -I "$ho/.incd" -o "$ho/.incc" "$ho/.incc.c" > /dev/null 2>&1 || fail "a C file's asm .incbin did not compile"
"$ho/.incc"; a=$?
[ $a -eq 40 ] || fail "a C file's asm .incbin laid other bytes (got $a want 40)"
# a .S spells v0.16b back as one word: a macro argument keeps its arrangement (ghash-ce-core)
printf '\t.macro vadd, rq, ad\n\tadd \\rq\\().16b, \\ad, v1.16b\n\t.endm\n\tvadd v10, v0.16b\n' > "$ho/.asp.S"
moonrun -c -t a64 -o "$ho/.asp.o" "$ho/.asp.S" > /dev/null 2>&1 || fail "a .S macro argument v0.16b did not assemble"
readelf -x .text "$ho/.asp.o" 2>/dev/null | grep -q "0a84214e" || fail "a .S macro argument v0.16b was not laid as llvm-mc lays it"

# an asm .weak through an alias chain: a strong definition wins the link, alone the weak one is taken
printf '__asm__(".text\\n.weak pick\\n.weak __pick\\n.set pick, __pick\\n.globl __pick\\n.set __pick, opick\\nopick: mov $1, %%eax\\n ret\\n");\nint pick(void);\nint main(void){ return pick(); }\n' > "$ho/.wka.c"
printf 'int pick(void){ return 2; }\n' > "$ho/.wkb.c"
moonrun -c -o "$ho/.wka.o" "$ho/.wka.c" > /dev/null 2>&1 && moonrun -c -o "$ho/.wkb.o" "$ho/.wkb.c" > /dev/null 2>&1 \
  || fail "an asm .weak alias chain did not compile"
moonrun -o "$ho/.wk" "$ho/.wka.o" "$ho/.wkb.o" > /dev/null 2>&1 || fail "a strong definition beside an asm .weak did not link"
"$ho/.wk"; a=$?
[ $a -eq 2 ] || fail "an asm .weak beat a strong definition (got $a want 2)"
moonrun -o "$ho/.wk" "$ho/.wka.o" > /dev/null 2>&1 || fail "an asm .weak alone did not link"
"$ho/.wk"; a=$?
[ $a -eq 1 ] || fail "an asm .weak alone was not taken (got $a want 1)"

# an asm name on an automatic names no symbol: it compiles, the name ignored, as gcc and clang have it
cok x64 'int m(void){ int x __asm__("y") = 1; return x; }\n' "an asm name on an automatic refused"
cno x64 'int m(void){ register long sp asm("rsp"); asm("" : "+r"(sp)); return (int)sp; }\n' "a register variable pinned to the stack pointer was accepted"
# a file-scope `register T sp asm("rsp")` reads the stack pointer and lays no storage;
# a write refuses, and so does any other register
printf 'register unsigned long sp asm("rsp");\nint main(void){ int l; unsigned long s = sp; return (unsigned long)&l > s - 8192; }\n' > "$ho/.greg.c"
moonrun "$ho/.greg.c" "$ho/.greg" > /dev/null 2>&1 || fail "a global register variable refused"
"$ho/.greg"; a=$?
[ $a -eq 1 ] || fail "a global register variable did not read the stack pointer (got $a want 1)"
nm "$ho/.greg" 2>/dev/null | grep -q " [BbDd] sp$" && fail "a global register variable laid storage"
printf 'register unsigned long sp asm("rsp");\nvoid m(void){ sp = 0; }\n' > "$ho/.greg2.c"
moonrun -c -o /dev/null "$ho/.greg2.c" 2>&1 | grep -q "write to a global register variable" \
  || fail "a write to a global register variable was taken"
printf 'register unsigned long v asm("rcx");\nunsigned long m(void){ return v; }\n' > "$ho/.greg3.c"
moonrun -c -o /dev/null "$ho/.greg3.c" 2>&1 | grep -q "stack pointer only" \
  || fail "a global register variable on an allocatable register was taken"

cok x64 'int m(void){ register long v asm("rcx") = 5; asm("" : "+r"(v)); return (int)v; }\n' "a register variable pinned by asm() to a nameable register refused"
# C11 6.8.1p3: a label is unique to its function; __label__ makes two
cno x64 'int m(void){ { L: ; } { L: ; } return 0; }\n' "a duplicate label was accepted"
cok x64 'int m(void){ { __label__ L; L: ; } { __label__ L; L: ; } return 0; }\n' "two blocks' __label__ L refused"
# C11 6.9p3: one definition per function; gnu89's extern inline may precede the real one
cno x64 'static int f(void){ return 1; }\nstatic int f(void){ return 2; }\nint m(void){ return f(); }\n' "a static function defined twice was accepted"
cno x64 'int f(void){ return 1; }\nint f(void){ return 2; }\n' "a function defined twice was accepted"
cok x64 'extern inline __attribute__((gnu_inline)) int f(void){ return 1; }\nint f(void){ return 2; }\n' "a gnu extern inline followed by its definition refused"

# a UCN takes exactly 4 or 8 hex digits, and names no basic-set character, surrogate or
# code point past the last (C11 6.4.3p2). \134 is the backslash in octal
for bad in '\134u00E' '\134U0001F60' '\134u' '\134uZZZZ' \
           '\134u0041' '\134u0000' '\134u009F' '\134uD800' '\134uDFFF' '\134U00110000'; do
  cno x64 "char *s = \"$bad\";\nint m(void){return 0;}\n" "a malformed universal character name was accepted: $bad"
done
# ..and in an identifier
for bad in '\134u0041' '\134u00E' '\134uD800'; do
  cno x64 "int $bad;\nint m(void){return 0;}\n" "a malformed universal character name was accepted in an identifier: $bad"
done
for ok in '\134u0024' '\134u0040' '\134u0060' '\134u00A0' '\134U0010FFFF'; do
  cok x64 "char *s = \"$ok\";\nint m(void){return 0;}\n" "a legal universal character name was refused: $ok"
done

# the freestanding headers C11 4p6 owes
cok x64 '#include <iso646.h>\n#include <stdalign.h>\nint m(void){return (1 and 2) + alignof(int);}\n' "iso646.h + stdalign.h"
echo "mooncc: C11 conditional features claim an absence only where it refuses, on all fourteen targets"

# -- -fno-inline: real, and neutral
# the flag must bar every splice, always_inline included, and keep the answer
moonrun            test/cc/112-alwaysinline.c "$ho/.ni-on"  > /dev/null 2>&1 || fail "-fno-inline: splice-on compile"
moonrun -fno-inline test/cc/112-alwaysinline.c "$ho/.ni-off" > /dev/null 2>&1 || fail "-fno-inline: splice-off compile"
"$ho/.ni-on";  a=$?
"$ho/.ni-off"; b=$?
[ $a -eq $b ] || fail "-fno-inline changed the answer (on $a, off $b)"
moonrun -c            test/cc/112-alwaysinline.c "$ho/.ni-on.o"  > /dev/null 2>&1 || fail "-fno-inline: -c splice-on"
moonrun -c -fno-inline test/cc/112-alwaysinline.c "$ho/.ni-off.o" > /dev/null 2>&1 || fail "-fno-inline: -c splice-off"
non=$(nm "$ho/.ni-on.o"  | grep -c ' [tT] ')
nof=$(nm "$ho/.ni-off.o" | grep -c ' [tT] ')
[ "$nof" -gt "$non" ] || fail "-fno-inline barred no splice ($non text syms either way)"
echo "mooncc: -fno-inline bars every splice ($non functions emitted, $nof with it) and answers the same"

# -- the failure exits
moonrun "$ho/.cc-none.c" "$ho/.ccx" > /dev/null 2>&1; r=$?
[ $r -eq 1 ] || fail "mooncc missing input exit (rc $r)"
printf 'int main() { return 42 }\n' > "$ho/.cc3.c"
moonrun "$ho/.cc3.c" "$ho/.ccx" > /dev/null 2>&1; r=$?
[ $r -eq 1 ] || fail "mooncc parse-error exit (rc $r)"
# a refusal names its cause: an undeclared identifier in a static initializer
cat > "$ho/.cc4.c" <<'EOF'
void *r[] = { (void *) nosuchthing, 0 };
int main(void) { return 0; }
EOF
moonrun "$ho/.cc4.c" "$ho/.ccx" > "$ho/.cc4.out" 2>&1; r=$?
[ $r -eq 1 ] || fail "mooncc undeclared-in-initializer exit (rc $r)"
grep -q "undeclared 'nosuchthing'" "$ho/.cc4.out" \
  || fail "mooncc undeclared-in-initializer must name it: $(head -1 "$ho/.cc4.out")"
# a member the struct lacks, or of an incomplete struct, is named too
printf 'struct s { int y; };\nint f(struct s *p) { return p->x; }\nint main(void) { return 0; }\n' > "$ho/.cc6.c"
moonrun "$ho/.cc6.c" "$ho/.ccx" > "$ho/.cc6.out" 2>&1
grep -q "no member 'x' in 's'" "$ho/.cc6.out" || fail "mooncc missing member must name it: $(head -1 "$ho/.cc6.out")"
printf 'struct t;\nint f(struct t *p) { return p->x; }\nint main(void) { return 0; }\n' > "$ho/.cc7.c"
moonrun "$ho/.cc7.c" "$ho/.ccx" > "$ho/.cc7.out" 2>&1
grep -q "incomplete type 't'" "$ho/.cc7.out" || fail "mooncc incomplete member must name it: $(head -1 "$ho/.cc7.out")"
# a member named twice, directly or through an anonymous member, is refused
printf 'struct s { int a; int a; };\nint main(void) { return 0; }\n' > "$ho/.cc7d.c"
moonrun "$ho/.cc7d.c" "$ho/.ccx" > "$ho/.cc7d.out" 2>&1
grep -q "duplicate member 'a'" "$ho/.cc7d.out" || fail "mooncc duplicate member must refuse: $(head -1 "$ho/.cc7d.out")"
printf 'struct s { int a; struct { int b, a; }; };\nint main(void) { return 0; }\n' > "$ho/.cc7e.c"
moonrun "$ho/.cc7e.c" "$ho/.ccx" > "$ho/.cc7e.out" 2>&1
grep -q "duplicate member 'a'" "$ho/.cc7e.out" || fail "mooncc duplicate anonymous member must refuse: $(head -1 "$ho/.cc7e.out")"
# sizeof an incomplete struct is no size
printf 'struct u;\nint main(void) { return sizeof (struct u); }\n' > "$ho/.cc8.c"
moonrun "$ho/.cc8.c" "$ho/.ccx" > "$ho/.cc8.out" 2>&1
grep -q "sizeof an incomplete type" "$ho/.cc8.out" || fail "mooncc sizeof incomplete must refuse: $(head -1 "$ho/.cc8.out")"
# nor its alignment, by type or by expression
printf 'struct u;\nint main(void) { return _Alignof (struct u); }\n' > "$ho/.cc8a.c"
moonrun "$ho/.cc8a.c" "$ho/.ccx" > "$ho/.cc8a.out" 2>&1
grep -q "alignof an incomplete type" "$ho/.cc8a.out" || fail "mooncc _Alignof incomplete must refuse: $(head -1 "$ho/.cc8a.out")"
printf 'struct u;\nint f(struct u *p) { return __alignof__ (*p); }\nint main(void) { return 0; }\n' > "$ho/.cc8b.c"
moonrun "$ho/.cc8b.c" "$ho/.ccx" > "$ho/.cc8b.out" 2>&1
grep -q "alignof an incomplete type" "$ho/.cc8b.out" || fail "mooncc __alignof__ incomplete must refuse: $(head -1 "$ho/.cc8b.out")"
# C11 6.7p4: an object redeclared at file scope keeps its type
printf 'extern long foo;\nextern int foo;\nint main(void) { return 0; }\n' > "$ho/.cc9.c"
moonrun "$ho/.cc9.c" "$ho/.ccx" > "$ho/.cc9.out" 2>&1
grep -q "conflicting types for 'foo'" "$ho/.cc9.out" || fail "mooncc redeclared type must refuse: $(head -1 "$ho/.cc9.out")"
printf 'extern int a[];\nint a[4];\nint x;\nint x = 3;\nint main(void) { return x - 3; }\n' > "$ho/.cc10.c"
moonrun "$ho/.cc10.c" "$ho/.cc10" > /dev/null 2>&1 && "$ho/.cc10" || fail "mooncc compatible redeclarations"
# C11 6.7p3: a typedef named again at file scope names the same type, however spelled
printf 'typedef int w;\ntypedef unsigned int w;\nint main(void) { return 0; }\n' > "$ho/.cc11.c"
moonrun "$ho/.cc11.c" "$ho/.ccx" > "$ho/.cc11.out" 2>&1
grep -q "conflicting types for typedef 'w'" "$ho/.cc11.out" || fail "mooncc retyped typedef must refuse: $(head -1 "$ho/.cc11.out")"
printf 'typedef unsigned long z;\ntypedef unsigned long z;\ntypedef long int y;\ntypedef long y;\nint main(void) { z a = 0; y b = 0; return (int) (a + b); }\n' > "$ho/.cc12.c"
moonrun "$ho/.cc12.c" "$ho/.cc12" > /dev/null 2>&1 && "$ho/.cc12" || fail "mooncc a typedef named again as itself"
# stddef.h and stdlib.h lay one wchar_t: unsigned on AAPCS, int on SysV
printf '#include <stddef.h>\n#include <stdlib.h>\nwchar_t c;\n' > "$ho/.wch.c"
for t in x64 a64 t32 rv64; do
  moonrun -t $t -c "$ho/.wch.c" -o "$ho/.wch.o" > "$ho/.wch.out" 2>&1 || fail "mooncc -t $t: stddef.h and stdlib.h disagree on wchar_t: $(head -1 "$ho/.wch.out")"
done
# C11 6.7.4p7: plain inline lays no external symbol; extern inline lays it
printf 'inline int twice(int x) { return 2 * x; }\n' > "$ho/.inl.h"
printf '#include "%s"\nint a(int x) { return twice(x); }\n' "$ho/.inl.h" > "$ho/.inla.c"
printf '#include "%s"\nint b(int x) { return twice(x); }\n' "$ho/.inl.h" > "$ho/.inlb.c"
printf '#include "%s"\nextern inline int twice(int);\nint a(int), b(int);\nint main(void) { int (*p)(int) = twice; return a(1) + b(2) + p(3) != 12; }\n' "$ho/.inl.h" > "$ho/.inlm.c"
moonrun -o "$ho/.inlx" "$ho/.inla.c" "$ho/.inlb.c" "$ho/.inlm.c" > "$ho/.inl.out" 2>&1 && "$ho/.inlx" \
  || fail "mooncc c99 inline across TUs: $(head -1 "$ho/.inl.out")"
# a function's address is a constant
cat > "$ho/.cc5.c" <<'EOF'
int puts(char const*);
void *const r[] = { (void *) puts, 0 };
int main(void) { return r[0] == 0; }
EOF
moonrun "$ho/.cc5.c" "$ho/.cc5" > /dev/null 2>&1 || fail "mooncc fn address in a static initializer"
"$ho/.cc5"; r=$?
[ $r -eq 0 ] || fail "mooncc fn address in a static initializer ran wrong (rc $r)"

# -- -c objects, linked by the system ld
cat > "$ho/.olib.c" <<'EOF'
int vals[3] = {10,20,12};
char *tag = "x";
int pick(int i){return vals[i];}
EOF
cat > "$ho/.omain.c" <<'EOF'
extern int vals[];
int pick(int i);
int ext_add(int a,int b);
int main(){return pick(0)+vals[2]+ext_add(15,5);}
EOF
printf 'int ext_add(int a,int b){return a+b;}\n' > "$ho/.oext.c"
moonrun -c "$ho/.olib.c"  "$ho/.olib.o"  > /dev/null 2>&1 || fail "mooncc -c lib"
moonrun -c "$ho/.omain.c" "$ho/.omain.o" > /dev/null 2>&1 || fail "mooncc -c main"
$cc_g -O0 -c -o "$ho/.oext.o" "$ho/.oext.c"
$cc_g -no-pie -o "$ho/.oexe" "$ho/.omain.o" "$ho/.olib.o" "$ho/.oext.o" > /dev/null 2>&1 \
  || fail "ld cc objects"
"$ho/.oexe"; a=$?
$cc_g -O0 -o "$ho/.oexeg" "$ho/.omain.c" "$ho/.olib.c" "$ho/.oext.c" && "$ho/.oexeg"; b=$?
[ $a -eq 42 ] && [ $a -eq $b ] || fail "mooncc -c link+run (ours $a gcc $b)"

# -- -I / -D / -o
cat > "$ho/.flg.c" <<'EOF'
#include <ans.h>
int main() { return ANS + BONUS; }
EOF
mkdir -p "$ho/.flginc" && printf '#define ANS 30\n' > "$ho/.flginc/ans.h"
moonrun -I "$ho/.flginc" -D BONUS=12 -o "$ho/.flg" "$ho/.flg.c" > /dev/null 2>&1 \
  || fail "mooncc -I/-D/-o"
"$ho/.flg"; a=$?
[ $a -eq 42 ] || fail "mooncc -I/-D/-o run (got $a want 42)"
# -isystem is searched after every -I, -idirafter after our own headers (where a host's kernel
# uapi sits); -Wp,-MT names the dependency rule's target, as tools/build's fixdep asks
mkdir -p "$ho/.isys" "$ho/.iaft" && printf '#define ANS 1\n' > "$ho/.isys/ans.h"
printf '#error the idirafter stdint.h won\n' > "$ho/.iaft/stdint.h"
printf '#define BONUS 12\n' > "$ho/.iaft/bonus.h"
printf '#include <ans.h>\n#include <stdint.h>\n#include <bonus.h>\nint main() { return ANS + BONUS; }\n' > "$ho/.isy.c"
moonrun -isystem "$ho/.isys" -I "$ho/.flginc" -idirafter "$ho/.iaft" -Wp,-MD,"$ho/.isy.d" -Wp,-MT,isy.o \
  -c -o "$ho/.isy.o" "$ho/.isy.c" > /dev/null 2>&1 || fail "mooncc -isystem/-idirafter/-Wp,-MT"
moonrun -o "$ho/.isy" "$ho/.isy.o" > /dev/null 2>&1 || fail "mooncc: the -isystem object's link"
"$ho/.isy"; a=$?
[ $a -eq 42 ] || fail "mooncc -isystem/-idirafter order (got $a want 42)"
head -1 "$ho/.isy.d" | grep -q '^isy\.o:' || fail "mooncc -Wp,-MT did not name the rule's target"
# posix_fallocate grows a file to the length asked, never shrinks it
cat > "$ho/.falloc.c" <<'EOF'
#include <fcntl.h>
#include <stdlib.h>
#include <unistd.h>
#include <sys/stat.h>
int main(void) {
	char path[] = "/tmp/mooncc-falloc-XXXXXX";
	int fd = mkstemp(path);
	struct stat st;
	if (fd < 0) return 1;
	unlink(path);
	if (posix_fallocate(fd, 0, 4096) || fstat(fd, &st) || st.st_size != 4096) return 2;
	if (posix_fallocate(fd, 0, 16) || fstat(fd, &st) || st.st_size != 4096) return 3;
	return 42; }
EOF
moonrun -o "$ho/.falloc" "$ho/.falloc.c" > /dev/null 2>&1 || fail "mooncc: posix_fallocate's program"
"$ho/.falloc"; a=$?
[ $a -eq 42 ] || fail "posix_fallocate (got $a want 42)"

# -- inline asm
printf 'int main() { long v; asm("mov $40, %%0" : "=r"(v)); return v + 2; }\n' > "$ho/.casm1.c"
moonrun "$ho/.casm1.c" "$ho/.casm1" > /dev/null 2>&1 || fail "mooncc asm compile"
"$ho/.casm1"; a=$?
[ $a -eq 42 ] || fail "mooncc asm output operand (got $a want 42)"

printf 'int main() { asm volatile("syscall" : : "a"(60), "D"(42)); return 0; }\n' > "$ho/.casm2.c"
moonrun "$ho/.casm2.c" "$ho/.casm2" > /dev/null 2>&1 || fail "mooncc asm syscall compile"
"$ho/.casm2"; a=$?
[ $a -eq 42 ] || fail "mooncc asm pinned-reg syscall (got $a want 42)"

printf 'int main() { long x = 30; asm("add %%1, %%0" : "+r"(x) : "r"(12L)); return x; }\n' > "$ho/.casm3.c"
moonrun "$ho/.casm3.c" "$ho/.casm3" > /dev/null 2>&1 || fail "mooncc asm in-out compile"
"$ho/.casm3"; a=$?
[ $a -eq 42 ] || fail "mooncc asm in-out (got $a want 42)"

# the GNU forms: a tied input, a register variable, a 32-bit operand, a callee-saved clobber
printf 'int main() { unsigned a = 40, b; asm("addl $2, %%0" : "=r"(b) : "0"(a)); return b; }\n' > "$ho/.casm4.c"
moonrun "$ho/.casm4.c" "$ho/.casm4" > /dev/null 2>&1 || fail "mooncc asm tied-operand compile"
"$ho/.casm4"; a=$?
[ $a -eq 42 ] || fail "mooncc asm tied operand (got $a want 42)"
printf 'long f(long x) { register long v asm("rdx") = x; asm("addq $2, %%%%rdx\\n addq $1, %%%%r12" : "+r"(v) :: "r12"); return v; }\nint main() { return f(40); }\n' > "$ho/.casm5.c"
moonrun "$ho/.casm5.c" "$ho/.casm5" > /dev/null 2>&1 || fail "mooncc asm register-variable compile"
"$ho/.casm5"; a=$?
[ $a -eq 42 ] || fail "mooncc asm register variable + saved clobber (got $a want 42)"

# named operands number off outputs then inputs, so a template may mix them; `asm inline` is a hint
printf 'int main() { int r; asm ("movl %%[i], %%[o]" : [o] "=r" (r) : [i] "r" (42)); return r; }\n' > "$ho/.casmn1.c"
moonrun "$ho/.casmn1.c" "$ho/.casmn1" > /dev/null 2>&1 || fail "mooncc named asm operand compile"
"$ho/.casmn1"; a=$?
[ $a -eq 42 ] || fail "mooncc named asm operand (got $a want 42)"
printf 'int main() { int r; asm inline ("movl %%1, %%0\\n\\taddl %%[b], %%0" : "=&r" (r) : "r" (40), [b] "r" (2)); return r; }\n' > "$ho/.casmn2.c"
moonrun "$ho/.casmn2.c" "$ho/.casmn2" > /dev/null 2>&1 || fail "mooncc named+numbered asm operand compile"
"$ho/.casmn2"; a=$?
[ $a -eq 42 ] || fail "mooncc named beside numbered asm operand (got $a want 42)"
printf 'int main() { int l, h; asm ("movl %%[x], %%[l]\\n\\tmovl %%[x], %%[h]\\n\\taddl $2, %%[h]" : [l] "=&r" (l), [h] "=&r" (h) : [x] "r" (40)); return l + h - 40; }\n' > "$ho/.casmn3.c"
moonrun "$ho/.casmn3.c" "$ho/.casmn3" > /dev/null 2>&1 || fail "mooncc two named outputs compile"
"$ho/.casmn3"; a=$?
[ $a -eq 42 ] || fail "mooncc two named asm outputs (got $a want 42)"

# holo's neutral text, under the attribute that names it
printf 'int main() { long v; __attribute__((holo)) asm("li %%0, 40" : "=r"(v)); return v + 2; }\n' > "$ho/.casm6.c"
moonrun "$ho/.casm6.c" "$ho/.casm6" > /dev/null 2>&1 || fail "mooncc holo asm compile"
"$ho/.casm6"; a=$?
[ $a -eq 42 ] || fail "mooncc holo asm output operand (got $a want 42)"

moonrun -t a64 -o "$ho/.casm1a" "$ho/.casm6.c" > /dev/null 2>&1 || fail "mooncc asm a64 compile"
printf 'int main() { long v; asm("mov %%0, #40" : "=r"(v)); return v + 2; }\n' > "$ho/.casm7.c"
moonrun -t a64 -o "$ho/.casm7a" "$ho/.casm7.c" > /dev/null 2>&1 || fail "mooncc asm a64 GNU compile"
printf 'int main() { long v; asm("li %%0, 40" : "=r"(v)); return v + 2; }\n' > "$ho/.casm8.c"
moonrun -t rv64 -o "$ho/.casm8r" "$ho/.casm8.c" > /dev/null 2>&1 || fail "mooncc asm rv64 GNU compile"

# the same template through mooncc0, whose template parser is bound per lane
moon0 -o "$ho/.casm0" "$ho/.casm1.c" > /dev/null 2>&1 || fail "mooncc0 asm compile"
"$ho/.casm0"; a=$?
[ $a -eq 42 ] || fail "mooncc0 inline asm (got $a want 42)"

# -- multi-input -c
cat > "$ho/.mi1.c" <<'EOF'
int f();
int main() { return f() + 2; }
EOF
printf 'int f() { return 40; }\n' > "$ho/.mi2.c"
# -c with several inputs writes each .o beside its source, so it runs in $ho
mabs="$PWD/$ho"
( cd "$ho" && LOVE_NO_IMAGE= "$mabs/love" mooncc -c .mi1.c .mi2.c ) > /dev/null 2>&1 \
  || fail "mooncc multi-input -c"
$cc_g -no-pie -o "$ho/.mi" "$ho/.mi1.o" "$ho/.mi2.o" > /dev/null 2>&1 \
  || fail "ld multi-input objects"
"$ho/.mi"; a=$?
[ $a -eq 42 ] || fail "mooncc multi-input run (got $a want 42)"

# -- SysV varargs, called across toolchains
cat > "$ho/.valib.c" <<'EOF'
#include <stdarg.h>
int isum(int n,...){va_list ap;va_start(ap,n);long s=0;for(int i=0;i<n;i++)s+=va_arg(ap,int);va_end(ap);return s;}
EOF
cat > "$ho/.vamain.c" <<'EOF'
int isum(int n,...);
int main(){return isum(4,10,11,12,9);}
EOF
moonrun -c "$ho/.valib.c" "$ho/.valib.o" > /dev/null 2>&1 || fail "mooncc -c variadic"
$cc_g -O0 -c -o "$ho/.vamain.o" "$ho/.vamain.c"
$cc_g -no-pie -o "$ho/.vaexe" "$ho/.vamain.o" "$ho/.valib.o" > /dev/null 2>&1 \
  || fail "ld cc-variadic + gmoon-main"
"$ho/.vaexe"; a=$?
[ $a -eq 42 ] || fail "cc-variadic <- gcc-caller (SysV va ABI, got $a want 42)"

# -- a float crosses a call as binary32, either way
cat > "$ho/.flib.c" <<'EOF'
float fhalf(float f) { return f / 2; }
double ftwice(float f, double d) { return f * 2 + d; }
float ften(float a, float b, float c, float d, float e, float f, float g, float h, float i, float j) { return a + b + c + d + e + f + g + h + i + 10 * j; }
EOF
cat > "$ho/.fmain.c" <<'EOF'
float fhalf(float); double ftwice(float, double);
float ften(float, float, float, float, float, float, float, float, float, float);
int main() { return (fhalf(3.0f) == 1.5f) + 2 * (ftwice(1.5f, 0.25) == 3.25) + 4 * (ften(1, 1, 1, 1, 1, 1, 1, 1, 1, 3.5f) == 44.0f) + 35; }
EOF
$cc_g -O1 -c -o "$ho/.flibg.o" "$ho/.flib.c"
moonrun -c "$ho/.fmain.c" "$ho/.fmainm.o" > /dev/null 2>&1 || fail "mooncc -c float caller"
$cc_g -no-pie -o "$ho/.fexe" "$ho/.fmainm.o" "$ho/.flibg.o" > /dev/null 2>&1 && "$ho/.fexe"; a=$?
[ $a -eq 42 ] || fail "float args and results, mooncc calling gcc (got $a want 42)"
moonrun -c "$ho/.flib.c" "$ho/.flibm.o" > /dev/null 2>&1 || fail "mooncc -c float callee"
$cc_g -O1 -c -o "$ho/.fmaing.o" "$ho/.fmain.c"
$cc_g -no-pie -o "$ho/.fexe2" "$ho/.fmaing.o" "$ho/.flibm.o" > /dev/null 2>&1 && "$ho/.fexe2"; a=$?
[ $a -eq 42 ] || fail "float args and results, gcc calling mooncc (got $a want 42)"

# -- -shared: a .so glibc's loader takes, importing from its exe
cat > "$ho/.so.c" <<'EOF'
int hook(int);
int twice(int x) { return hook(x) * 2; }
static int (*tab[2])(int) = {hook, twice};
int via(int x) { return tab[1](tab[0](x)); }
EOF
cat > "$ho/.somain.c" <<'EOF'
int twice(int), via(int);
int hook(int x) { return x + 1; }
int main() { return twice(4) + via(4) + 20; }
EOF
moonrun -shared -o "$ho/libmso.so" "$ho/.so.c" > /dev/null 2>&1 || fail "mooncc -shared"
$cc_g -o "$ho/.soexe" "$ho/.somain.c" -L"$ho" -lmso -rdynamic -Wl,-rpath,"$PWD/$ho" > /dev/null 2>&1 \
  && "$ho/.soexe"; a=$?
[ $a -eq 42 ] || fail "a -shared object under ld.so: plt import, abs64 import, relative (got $a want 42)"
# data imports, libc's environ and the exe's knob, reached through their got slots: gcc's own
# -shared build of the same file is the oracle
cat > "$ho/.sod.c" <<'EOF'
extern char **environ;
extern int knob;
static char ***pe = &environ;
int nenv(void) { int n = 0; while (environ[n]) n++; return n; }
int turn(void) { knob += 5; return knob; }
int same(void) { return *pe == environ; }
EOF
cat > "$ho/.sodmain.c" <<'EOF'
int knob = 24;
int nenv(void), turn(void), same(void);
int main() { return nenv() + turn() + 10 * same(); }
EOF
moonrun -shared -o "$ho/libmsod.so" "$ho/.sod.c" > /dev/null 2>&1 || fail "mooncc -shared: data imports"
$cc_g -shared -fpic -o "$ho/libgsod.so" "$ho/.sod.c"
for l in gsod msod; do
  $cc_g -o "$ho/.sod$l" "$ho/.sodmain.c" -L"$ho" -l$l -rdynamic -Wl,-rpath,"$PWD/$ho" > /dev/null 2>&1 \
    && env -i A=1 B=2 C=3 "$ho/.sod$l"; a=$?
  [ $a -eq 42 ] || fail "lib$l.so's data imports under ld.so (got $a want 42)"
done
[ "$(readelf -rW "$ho/libmsod.so" | awk '$3 == "R_X86_64_GLOB_DAT" {print $5}' | sort | tr '\n' ' ')" = "environ knob " ] \
  || fail "a -shared data import has no glob_dat slot"
# ..a64's adrp and add of one: the add a load from the slot
moonrun -t a64 -shared -o "$ho/libmsod64.so" "$ho/.sod.c" > /dev/null 2>&1 || fail "mooncc -t a64 -shared: data imports"
[ "$(readelf -rW "$ho/libmsod64.so" | awk '$3 == "R_AARCH64_GLOB_DAT" {print $5}' | sort | tr '\n' ' ')" = "environ knob " ] \
  || fail "an a64 -shared data import has no glob_dat slot"
if command -v aarch64-linux-gnu-gcc > /dev/null && command -v qemu-aarch64 > /dev/null && [ -d /usr/aarch64-linux-gnu/lib ]; then
  cp "$ho/libmsod64.so" "$ho/libmsoda.so"
  aarch64-linux-gnu-gcc -o "$ho/.soda" "$ho/.sodmain.c" -L"$ho" -lmsoda -rdynamic -Wl,-rpath,"$PWD/$ho" > /dev/null 2>&1 \
    && env -i A=1 B=2 C=3 qemu-aarch64 -L /usr/aarch64-linux-gnu "$ho/.soda"; a=$?
  [ $a -eq 42 ] || fail "an a64 -shared object's data imports under ld.so (got $a want 42)"
fi

# -- a library's thread-locals: gcc's build of the pair is the oracle. each library over the same
# program, three threads: ours, our object by gcc's link, gcc's objects of each model by ours,
# our -S by gcc; then the pair as one static program, and under the system loader
# ltls CC RUN FLAGS LABEL: moonrun's flags, the cross gcc and what runs its programs
ltls() {
  lc=$1 lr=$2 lf=$3 ln=$4 lx=$ho/.ltls.$4 li=$5 lu=$6
  ltgo() { timeout 120 $lr "$1" > "$lx.got" 2> /dev/null && cmp -s "$lx.want" "$lx.got" || fail "tls: $ln, $2 answers wrong"; }
  ltlib() {
    $lc -O1 -o "$lx.x" test/cc/tls/somain.c "$lx.so" -Wl,-rpath,"$PWD/$ho" -rdynamic -lpthread > "$lx.log" 2>&1 || { cat "$lx.log" >&2; fail "tls: $ln, $1 does not link"; }
    ltgo "$lx.x" "$1"; }
  ltmoon() { moonrun $lf "$@" > "$lx.log" 2>&1 || { cat "$lx.log" >&2; fail "tls: $ln, mooncc $*"; }; }
  $lc -O1 -shared -fPIC -o "$lx.so" test/cc/tls/so.c || fail "tls: $ln, the oracle library"
  $lc -O1 -o "$lx.x" test/cc/tls/somain.c "$lx.so" -Wl,-rpath,"$PWD/$ho" -rdynamic -lpthread || fail "tls: $ln, the oracle program"
  $lr "$lx.x" > "$lx.want" || fail "tls: $ln, the oracle"
  [ "$(wc -l < "$lx.want")" -eq 3 ] || fail "tls: $ln, the oracle printed no three lines"
  for o in 0 2; do
    ltmoon -O$o -shared -o "$lx.so" test/cc/tls/so.c; ltlib "our library at -O$o"
    ltmoon -O$o -fPIC -c -o "$lx.o" test/cc/tls/so.c
    $lc -shared -o "$lx.so" "$lx.o" || fail "tls: $ln, gcc's link of our object"; ltlib "our object at -O$o by gcc's link"
    ltmoon -O$o -o "$lx.s1" "$lx.o" test/cc/tls/somain.c; ltgo "$lx.s1" "our -fPIC object at -O$o in a static program"
    ltmoon -O$o -dynamic-linker "$li" -o "$lx.d1" test/cc/tls/so.c test/cc/tls/somain.c -l:libc.so.6
    ltgo "$lx.d1" "a -dynamic-linker program at -O$o"
  done
  for lm in "" $lu; do
    $lc -O2 -fPIC $lm -c -o "$lx.o" test/cc/tls/so.c || fail "tls: $ln, gcc $lm"
    ltmoon -shared -o "$lx.so" "$lx.o"; ltlib "gcc's object ($lm) by our link"
    ltmoon -o "$lx.s2" "$lx.o" test/cc/tls/somain.c; ltgo "$lx.s2" "gcc's object ($lm) in a static program"
  done
}
ltls "$cc_g" "" "" x64 /lib64/ld-linux-x86-64.so.2 "-ftls-model=initial-exec -mtls-dialect=gnu2"
moonrun -fPIC -S -o "$ho/.ltls.s" test/cc/tls/so.c > /dev/null 2>&1 && $cc_g -shared -o "$ho/.ltls.x64.so" "$ho/.ltls.s" || fail "tls: x64, gcc could not take mooncc -fPIC -S"
lx=$ho/.ltls.x64 lc=$cc_g lr= ln=x64; ltlib "our -S"
for t in a64:aarch64:/lib/ld-linux-aarch64.so.1 rv64:riscv64:/lib/ld-linux-riscv64-lp64d.so.1; do
  t2=${t#*:} t1=${t%%:*}; tm=${t2%%:*} ti=${t2#*:}
  if command -v $tm-linux-gnu-gcc > /dev/null && command -v qemu-$tm > /dev/null && [ -e "/usr/$tm-linux-gnu$ti" ]; then
    ltls "$tm-linux-gnu-gcc" "qemu-$tm -L /usr/$tm-linux-gnu" "-t $t1" $t1 "$ti" -ftls-model=initial-exec
  else
    gate_partly "  (a library's thread-locals on $t1 skipped: no $tm-linux-gnu-gcc, qemu-$tm or its glibc)"
  fi
done
# ..an object laid for a program refuses, by the name of the flag it wants
moonrun -c -o "$ho/.ltls.o" test/cc/tls/so.c > /dev/null 2>&1 || fail "tls: mooncc -c so.c"
moonrun -shared -o /dev/null "$ho/.ltls.o" 2>&1 | grep -q 'compile it with -fpic' || fail "tls: a program's thread-local in a -shared object was not refused by name"
echo "tls: a library's thread-locals, ours and gcc's, by either link, over three threads"

# -- -shared with a _start: run by the system loader itself, its libc named exactly
cat > "$ho/.sorun.c" <<'EOF'
#include <dlfcn.h>
#include <stdlib.h>
int rmain(int argc, char **argv) {
  unsigned long (*len)(const char *) = (unsigned long (*)(const char *)) dlsym(RTLD_DEFAULT, "strlen");
  return len ? argc * 20 + (int) len(argv[1]) : 1; }
__asm__(".globl _start\n_start:\n xor %ebp,%ebp\n mov (%rsp),%rdi\n lea 8(%rsp),%rsi\n and $-16,%rsp\n call rmain\n mov %eax,%edi\n call exit\n hlt\n");
EOF
moonrun -shared -o "$ho/.sorun" "$ho/.sorun.c" -l:libc.so.6 > /dev/null 2>&1 || fail "mooncc -shared -l:libc.so.6"
/lib64/ld-linux-x86-64.so.2 "$ho/.sorun" ab; a=$?
[ $a -eq 42 ] || fail "a -shared object with a _start, run by ld.so: entry, -l:FILE, dlsym (got $a want 42)"

# -- -dynamic-linker: a pie the loader runs, libc's own entry: argv, environ, stdio flushed at exit
cat > "$ho/.dyn.c" <<'EOF'
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
int main(int argc, char **argv) {
  char const *e = getenv("MOONDYN");
  printf("dyn %d %s %s", argc, argv[argc - 1], e ? e : "-");
  return argc * 10 + (int) strlen(argv[1]); }
EOF
moonrun -dynamic-linker /lib64/ld-linux-x86-64.so.2 -o "$ho/.dyn" "$ho/.dyn.c" -l:libc.so.6 > /dev/null 2>&1 || fail "mooncc -dynamic-linker"
o=$(MOONDYN=env "$ho/.dyn" ab cd); a=$?
[ $a -eq 32 ] && [ "$o" = "dyn 3 cd env" ] || fail "a -dynamic-linker exe under ld.so: __libc_start_main, argv, environ, exit's flush (got $a '$o')"
# ..a64, under qemu-user over a cross glibc where the box has both
if command -v qemu-aarch64 > /dev/null && [ -e /usr/aarch64-linux-gnu/lib/ld-linux-aarch64.so.1 ]; then
  moonrun -t a64 -dynamic-linker /lib/ld-linux-aarch64.so.1 -o "$ho/.dyn64" "$ho/.dyn.c" -l:libc.so.6 > /dev/null 2>&1 || fail "mooncc -t a64 -dynamic-linker"
  o=$(MOONDYN=env qemu-aarch64 -L /usr/aarch64-linux-gnu "$ho/.dyn64" ab cd); a=$?
  [ $a -eq 32 ] && [ "$o" = "dyn 3 cd env" ] || fail "an a64 -dynamic-linker exe (got $a '$o')"
else
  gate_partly "  (-dynamic-linker on a64 skipped: no qemu-aarch64 or /usr/aarch64-linux-gnu)"
fi
# a weak symbol nothing defines is null wherever the image lands, one defined is itself: our object
# and other compilers', static, slid by our startup and by the loader's
wkrun() { "$ho/.wk"; a=$?; [ $a -eq 42 ] || fail "weak: $1 (got $a want 42)"; }
for o in 0 2; do
  for p in "" -pie; do
    moonrun -O$o $p -o "$ho/.wk" test/cc/got/weakmain.c test/cc/got/weak.c > "$ho/.wk.log" 2>&1 || { cat "$ho/.wk.log" >&2; fail "weak: mooncc -O$o $p"; }
    wkrun "mooncc -O$o $p"
  done
  for k in "$cc_g" clang; do
    command -v ${k%% *} > /dev/null || { gate_partly "  (weak: no $k)"; continue; }
    $k -O$o -w -fPIC -c -o "$ho/.wk.o" test/cc/got/weak.c || fail "weak: $k -O$o could not build weak.c"
    for p in "" -pie "-dynamic-linker /lib64/ld-linux-x86-64.so.2"; do
      wl=; case "$p" in -d*) wl=-l:libc.so.6 ;; esac
      moonrun $p -o "$ho/.wk" test/cc/got/weakmain.c "$ho/.wk.o" $wl > "$ho/.wk.log" 2>&1 \
        || { cat "$ho/.wk.log" >&2; fail "weak: $k -O$o's object did not link $p"; }
      wkrun "$k -O$o's object, linked $p"
    done
  done
done
# a -pie program that asks nothing of libc still has its data's addresses slid
printf 'int z = 42; int *volatile p = &z;\nint main(void) { return *p; }\n' > "$ho/.wk.c"
moonrun -pie -o "$ho/.wk" "$ho/.wk.c" > /dev/null 2>&1 || fail "mooncc -pie with an address in its data"
wkrun "a -pie program's address in data, no libc asked for"
# a weak symbol the link does not define is the loader's to answer: a library's own reached, one
# nowhere null, in a program and in a library, from our object and other compilers'.
# wkdyn ISA LOADER HOSTCC CLANGTARGET RUN..
wkdyn() {
  wt=$1 wl=$2 wh=$3 wc=$4; shift 4
  for o in 0 2; do for k in ours "$wh" clang; do
    case "$k" in
      ours) moonrun -t $wt -fpic -O$o -c -o "$ho/.wd.o" test/cc/got/weakdyn.c > "$ho/.wd.log" 2>&1 ;;
      clang) command -v clang > /dev/null || { gate_partly "  (weak: no clang)"; continue; }
             clang --target=$wc -O$o -w -fPIC -c -o "$ho/.wd.o" test/cc/got/weakdyn.c > "$ho/.wd.log" 2>&1 ;;
      *) $k -O$o -w -fPIC -c -o "$ho/.wd.o" test/cc/got/weakdyn.c > "$ho/.wd.log" 2>&1 ;;
    esac
    [ $? -eq 0 ] || { cat "$ho/.wd.log" >&2; fail "weak import: $wt $k -O$o could not build weakdyn.c"; }
    moonrun -t $wt -dynamic-linker $wl -o "$ho/.wd" test/cc/got/weakdynmain.c "$ho/.wd.o" -l:libc.so.6 > "$ho/.wd.log" 2>&1 \
      || { cat "$ho/.wd.log" >&2; fail "weak import: $wt $k -O$o's object did not link -dynamic-linker"; }
    "$@" "$ho/.wd"; a=$?
    [ $a -eq 42 ] || fail "weak import: $wt $k -O$o's object in a program (got $a want 42)"
    moonrun -t $wt -shared -o "$ho/libwd.so" "$ho/.wd.o" -l:libc.so.6 > "$ho/.wd.log" 2>&1 \
      || { cat "$ho/.wd.log" >&2; fail "weak import: $wt $k -O$o's object did not link -shared"; }
    $wh -w -o "$ho/.wd" test/cc/got/weakdynmain.c "$ho/libwd.so" -Wl,-rpath,"$PWD/$ho" || fail "weak import: $wh could not link our library"
    "$@" "$ho/.wd"; a=$?
    [ $a -eq 42 ] || fail "weak import: $wt $k -O$o's object in our library (got $a want 42)"
  done; done
}
wkdyn x64 /lib64/ld-linux-x86-64.so.2 "$cc_g" x86_64-linux-gnu env
# ..arm's, with no loader here to run it: each weak name bound weak, its slot and its word the loader's
printf 'extern int f(int) __attribute__((weak));\nextern int v __attribute__((weak));\nint *p = &v;\nint g(void) { return f ? f(1) : &v == p; }\n' > "$ho/.wd.c"
moonrun -t t32a -fpic -shared -o "$ho/libwda.so" "$ho/.wd.c" -l:libc.so.6 > "$ho/.wd.log" 2>&1 || { cat "$ho/.wd.log" >&2; fail "weak import: arm -shared"; }
o=$(readelf -W --dyn-syms "$ho/libwda.so" | awk '$5 == "WEAK" && $7 == "UND" {print $8}' | sort | tr '\n' ' ')
[ "$o" = "f v " ] || fail "weak import: arm's weak dynamic symbols are '$o'"
o=$(readelf -W -r "$ho/libwda.so" | awk '/R_ARM/ {print $3, $5}' | sort | tr '\n' ' ')
[ "$o" = "R_ARM_ABS32 v R_ARM_GLOB_DAT f R_ARM_GLOB_DAT v " ] || fail "weak import: arm's relocations are '$o'"
# ..musl's loader is its libc, and its start takes glibc's leading arguments
if [ -e /lib/ld-musl-x86_64.so.1 ]; then
  moonrun -dynamic-linker /lib/ld-musl-x86_64.so.1 -o "$ho/.dynmu" "$ho/.dyn.c" -l:libc.so > /dev/null 2>&1 || fail "mooncc -dynamic-linker musl"
  o=$(MOONDYN=env "$ho/.dynmu" ab cd); a=$?
  [ $a -eq 32 ] && [ "$o" = "dyn 3 cd env" ] || fail "a -dynamic-linker exe under musl (got $a '$o')"
else
  gate_partly "  (-dynamic-linker under musl skipped: no /lib/ld-musl-x86_64.so.1)"
fi
# ..rv64 likewise, and a -shared object it dlopens: an import called, a table slid, the exe's hook
cat > "$ho/.dynso.c" <<'EOF'
#include <string.h>
int hook(int);
static int twice(int x) { return x * 2; }
static int (*tab[2])(int) = {twice, hook};
int via(char const *s) { return tab[0](tab[1]((int) strlen(s))); }
EOF
cat > "$ho/.dynmain.c" <<'EOF'
#include <dlfcn.h>
int hook(int x) { return x + 1; }
int main(int argc, char **argv) {
  void *h = dlopen(argv[1], RTLD_NOW);
  int (*via)(char const *) = h ? (int (*)(char const *)) dlsym(h, "via") : 0;
  return via ? via("abcdefghijklmnopqrst") : 1; }
EOF
if command -v qemu-riscv64 > /dev/null && [ -e /usr/riscv64-linux-gnu/lib/ld-linux-riscv64-lp64d.so.1 ]; then
  rl=/lib/ld-linux-riscv64-lp64d.so.1
  moonrun -t rv64 -dynamic-linker $rl -o "$ho/.dynrv" "$ho/.dyn.c" -l:libc.so.6 > /dev/null 2>&1 || fail "mooncc -t rv64 -dynamic-linker"
  o=$(MOONDYN=env qemu-riscv64 -L /usr/riscv64-linux-gnu "$ho/.dynrv" ab cd); a=$?
  [ $a -eq 32 ] && [ "$o" = "dyn 3 cd env" ] || fail "an rv64 -dynamic-linker exe (got $a '$o')"
  moonrun -t rv64 -shared -o "$ho/libdynrv.so" "$ho/.dynso.c" -l:libc.so.6 > /dev/null 2>&1 || fail "mooncc -t rv64 -shared"
  moonrun -t rv64 -dynamic-linker $rl -o "$ho/.dynrvm" "$ho/.dynmain.c" -l:libc.so.6 > /dev/null 2>&1 || fail "mooncc -t rv64 -dynamic-linker dlopen"
  qemu-riscv64 -L /usr/riscv64-linux-gnu "$ho/.dynrvm" "$PWD/$ho/libdynrv.so"; a=$?
  [ $a -eq 42 ] || fail "an rv64 -shared object dlopened: plt import, abs64 import, relative (got $a want 42)"
  printf '#include <string.h>\nint main(void){unsigned long (*volatile q)(char const *) = strlen; return (int) q("ab") + 40 * (q == strlen);}\n' > "$ho/.dynaddr.c"
  moonrun -t rv64 -dynamic-linker $rl -o "$ho/.dynaddr" "$ho/.dynaddr.c" -l:libc.so.6 > /dev/null 2>&1 || fail "an rv64 import's address did not link"
  qemu-riscv64 -L /usr/riscv64-linux-gnu "$ho/.dynaddr"; a=$?
  [ $a -eq 42 ] || fail "an rv64 import's address (got $a want 42)"
  # gcc's -fPIC objects: an address through the got, the loader's slot for an import, the link's own else
  if command -v riscv64-linux-gnu-gcc > /dev/null; then
    wkdyn rv64 $rl riscv64-linux-gnu-gcc riscv64-linux-gnu qemu-riscv64 -L /usr/riscv64-linux-gnu
    rvrun() { env -i A=1 qemu-riscv64 -L /usr/riscv64-linux-gnu "$1"; a=$?; [ $a -eq 42 ] || fail "rv64 got: $2 (got $a want 42)"; }
    cat > "$ho/.rvenv.c" <<'EOF'
extern char **environ; unsigned long strlen(const char *); extern int nope __attribute__((weak));
int main(void) { unsigned long (*volatile q)(const char *) = strlen; int *volatile z = &nope;
  return z ? 1 : !environ || !environ[0] || environ[1] ? 2 : q("abcd") == 4 && q == strlen ? 42 : 3; }
EOF
    for o in 0 2; do
      riscv64-linux-gnu-gcc -O$o -fPIC -c -o "$ho/.rvaddr.o" test/cc/got/addr.c || fail "rv64 got: gcc -O$o could not build addr.c"
      for pie in "" -pie; do
        moonrun -t rv64 $pie -o "$ho/.rvaddr" test/cc/got/addrmain.c "$ho/.rvaddr.o" > "$ho/.got.log" 2>&1 || { cat "$ho/.got.log" >&2; fail "rv64 got: gcc -O$o's object did not link $pie"; }
        rvrun "$ho/.rvaddr" "gcc -O$o's object, linked $pie"
      done
      moonrun -t rv64 -shared -o "$ho/librvaddr.so" "$ho/.rvaddr.o" > "$ho/.got.log" 2>&1 || { cat "$ho/.got.log" >&2; fail "rv64 got: gcc -O$o's object did not link -shared"; }
      riscv64-linux-gnu-gcc -w -fPIC -o "$ho/.rvaddrm" test/cc/got/addrmain.c "$ho/librvaddr.so" -Wl,-rpath,"$PWD/$ho" || fail "rv64 got: gcc could not link our library"
      rvrun "$ho/.rvaddrm" "gcc -O$o's object in our -shared library"
      riscv64-linux-gnu-gcc -O$o -fno-builtin -fPIC -c -o "$ho/.rvenv.o" "$ho/.rvenv.c" || fail "rv64 got: gcc -O$o could not build rvenv.c"
      moonrun -t rv64 -dynamic-linker $rl -o "$ho/.rvenv" "$ho/.rvenv.o" -l:libc.so.6 > "$ho/.got.log" 2>&1 || { cat "$ho/.got.log" >&2; fail "rv64 got: gcc -O$o's program did not link -dynamic-linker"; }
      rvrun "$ho/.rvenv" "gcc -O$o's program under ld.so"
    done
    # what is no load of the slot refuses
    for ins in "v|sd a1,%pcrel_lo(1b)(a0)" "v|addi a0,a0,%pcrel_lo(1b)" "v+8|ld a0,%pcrel_lo(1b)(a0)"; do
      printf '%s\n' '.globl main, v' main: "1: auipc a0,%got_pcrel_hi(${ins%%|*})" "${ins#*|}" .data v: '.quad 1, 2' > "$ho/.rvref.s"
      riscv64-linux-gnu-gcc -c -o "$ho/.rvref.o" "$ho/.rvref.s" || fail "rv64 got: the refusal's object"
      moonrun -t rv64 -o /dev/null "$ho/.rvref.o" 2>&1 | grep -q 'link-got "v"' || fail "rv64 got: '$ins' was not refused"
    done
  else
    gate_partly "  (gcc's -fPIC objects on rv64 skipped: no riscv64-linux-gnu-gcc)"
  fi
else
  gate_partly "  (-dynamic-linker and -shared on rv64 skipped: no qemu-riscv64 or /usr/riscv64-linux-gnu)"
fi
moonrun -shared -dynamic-linker /lib64/ld-linux-x86-64.so.2 -o /dev/null "$ho/.dyn.c" 2>&1 | grep -q "no -shared" || fail "-dynamic-linker with -shared was not refused"
# -rdynamic and -rpath: nothing to a static link (jimsh's line), refused where a loader would read them
moonrun -Wl,-rpath -Wl,/usr/local/lib -rdynamic -Wl,-rpath,/opt -o "$ho/.rdyn" "$ho/.dyn.c" > /dev/null 2>&1 \
  || fail "-rdynamic and -rpath on a static link were not taken as no-ops"
moonrun -shared -rdynamic -o /dev/null "$ho/.dyn.c" 2>&1 | grep -q "wants a loader" || fail "-rdynamic with -shared was not refused"
moonrun -dynamic-linker /lib64/ld-linux-x86-64.so.2 -Wl,-rpath=/opt -o /dev/null "$ho/.dyn.c" 2>&1 | grep -q "wants a loader" \
  || fail "-rpath with -dynamic-linker was not refused"

# -- constructors and destructors: priorities first in order, the plain last; destructors
# the other way about, after atexit's; static, -pie, a gcc object, every libc, a dlopened object
cat > "$ho/.ctor.c" <<'EOF'
#include <stdio.h>
#include <stdlib.h>
static char seen[8];
static int n;
__attribute__((constructor(200))) static void c200(void) { seen[n++] = 'b'; }
__attribute__((constructor)) static void cplain(void) { seen[n++] = 'c'; }
__attribute__((constructor(101))) static void c101(void) { seen[n++] = 'a'; }
__attribute__((destructor(101))) static void d101(void) { printf("z"); }
__attribute__((destructor)) static void dplain(void) { printf("x"); }
__attribute__((destructor(200))) static void d200(void) { printf("y"); }
static void ae(void) { printf("w"); }
int main(void) { atexit(ae); printf("%s ", seen); return 0; }
EOF
ctor() { o=$("$@"); [ "$o" = "abc wxyz" ] || fail "constructors and destructors, $ctw (got '$o')"; }
moonrun -o "$ho/.ctor" "$ho/.ctor.c" > /dev/null 2>&1 || fail "mooncc constructor"
ctw=static ctor "$ho/.ctor"
moonrun -pie -o "$ho/.ctorp" "$ho/.ctor.c" > /dev/null 2>&1 || fail "mooncc -pie constructor"
ctw=-pie ctor "$ho/.ctorp"
$cc_g -O1 -c -o "$ho/.ctorg.o" "$ho/.ctor.c"
moonrun -o "$ho/.ctorg" "$ho/.ctorg.o" > /dev/null 2>&1 || fail "mooncc linking gcc's init_array"
ctw="gcc's object" ctor "$ho/.ctorg"
moonrun -dynamic-linker /lib64/ld-linux-x86-64.so.2 -o "$ho/.ctord" "$ho/.ctor.c" -l:libc.so.6 > /dev/null 2>&1 || fail "mooncc -dynamic-linker constructor"
ctw=glibc ctor "$ho/.ctord"
if [ -e /lib/ld-musl-x86_64.so.1 ]; then
  moonrun -dynamic-linker /lib/ld-musl-x86_64.so.1 -o "$ho/.ctorm" "$ho/.ctor.c" -l:libc.so > /dev/null 2>&1 || fail "mooncc musl constructor"
  ctw=musl ctor "$ho/.ctorm"
else
  gate_partly "  (constructors under musl skipped: no /lib/ld-musl-x86_64.so.1)"
fi
if command -v qemu-aarch64 > /dev/null && [ -e /usr/aarch64-linux-gnu/lib/ld-linux-aarch64.so.1 ]; then
  moonrun -t a64 -o "$ho/.ctora" "$ho/.ctor.c" > /dev/null 2>&1 || fail "mooncc -t a64 constructor"
  ctw="a64 static" ctor qemu-aarch64 "$ho/.ctora"
  moonrun -t a64 -dynamic-linker /lib/ld-linux-aarch64.so.1 -o "$ho/.ctorad" "$ho/.ctor.c" -l:libc.so.6 > /dev/null 2>&1 || fail "mooncc -t a64 -dynamic-linker constructor"
  ctw="a64 glibc" ctor qemu-aarch64 -L /usr/aarch64-linux-gnu "$ho/.ctorad"
else
  gate_partly "  (constructors on a64 skipped: no qemu-aarch64 or /usr/aarch64-linux-gnu)"
fi
if command -v qemu-riscv64 > /dev/null && [ -e /usr/riscv64-linux-gnu/lib/ld-linux-riscv64-lp64d.so.1 ]; then
  moonrun -t rv64 -o "$ho/.ctorr" "$ho/.ctor.c" > /dev/null 2>&1 || fail "mooncc -t rv64 constructor"
  ctw="rv64 static" ctor qemu-riscv64 "$ho/.ctorr"
  moonrun -t rv64 -dynamic-linker /lib/ld-linux-riscv64-lp64d.so.1 -o "$ho/.ctorrd" "$ho/.ctor.c" -l:libc.so.6 > /dev/null 2>&1 || fail "mooncc -t rv64 -dynamic-linker constructor"
  ctw="rv64 glibc" ctor qemu-riscv64 -L /usr/riscv64-linux-gnu "$ho/.ctorrd"
else
  gate_partly "  (constructors on rv64 skipped: no qemu-riscv64 or /usr/riscv64-linux-gnu)"
fi
# ..a -shared object's: at dlopen and at dlclose
cat > "$ho/.ctorso.c" <<'EOF'
#include <stdio.h>
__attribute__((constructor)) static void up(void) { printf("up "); }
__attribute__((destructor)) static void down(void) { printf("down "); }
int val(void) { return 42; }
EOF
cat > "$ho/.ctorsom.c" <<'EOF'
#include <dlfcn.h>
#include <stdio.h>
int main(int argc, char **argv) {
  void *h = dlopen(argv[1], RTLD_NOW);
  int (*v)(void) = h ? (int (*)(void)) dlsym(h, "val") : 0;
  printf("%d ", v ? v() : -1);
  if (h) dlclose(h);
  printf("closed");
  return 0; }
EOF
moonrun -shared -o "$ho/libctor.so" "$ho/.ctorso.c" -l:libc.so.6 > /dev/null 2>&1 || fail "mooncc -shared constructor"
moonrun -dynamic-linker /lib64/ld-linux-x86-64.so.2 -o "$ho/.ctorsom" "$ho/.ctorsom.c" -l:libc.so.6 > /dev/null 2>&1 || fail "mooncc -dynamic-linker dlopen"
o=$("$ho/.ctorsom" "$PWD/$ho/libctor.so")
[ "$o" = "up 42 down closed" ] || fail "a -shared object's constructor at dlopen, destructor at dlclose (got '$o')"
printf '__attribute__((constructor)) static void f(void) {}\nint main(void) { return 0; }\n' > "$ho/.ctorw.c"
moonrun -t wasm -c -o /dev/null "$ho/.ctorw.c" 2>&1 | grep -q "constructor" || fail "a constructor on wasm was not refused"

# -- weak overriding
cat > "$ho/.wklib.c" <<'EOF'
__attribute__((weak)) int wpick(void){return 7;}
int main(){return wpick() + 30;}
EOF
printf 'int wpick(void){return 12;}\n' > "$ho/.wkstr.c"
moonrun -c "$ho/.wklib.c" "$ho/.wklib.o" > /dev/null 2>&1 || fail "mooncc -c weak"
$cc_g -no-pie -o "$ho/.wkdef" "$ho/.wklib.o" > /dev/null 2>&1 && "$ho/.wkdef"; a=$?
[ $a -eq 37 ] || fail "weak default (got $a want 37)"
$cc_g -O0 -c -o "$ho/.wkstr.o" "$ho/.wkstr.c"
$cc_g -no-pie -o "$ho/.wkovr" "$ho/.wklib.o" "$ho/.wkstr.o" > /dev/null 2>&1 && "$ho/.wkovr"; a=$?
[ $a -eq 42 ] || fail "weak override (got $a want 42)"

# -- callee-saved rbx across a cc call
printf 'long bump(long x){long r;__builtin_add_overflow(x,1,&r);return r;}\n' > "$ho/.rblib.c"
cat > "$ho/.rbmain.c" <<'EOF'
long bump(long);
int main(void){volatile long a=0;long s=a;for(int i=42;i--;)s=bump(s);return (int)s;}
EOF
moonrun -c "$ho/.rblib.c" "$ho/.rblib.o" > /dev/null 2>&1 || fail "mooncc -c rbx-callee"
$cc_g -O2 -c -o "$ho/.rbmain.o" "$ho/.rbmain.c"
$cc_g -no-pie -o "$ho/.rbexe" "$ho/.rbmain.o" "$ho/.rblib.o" > /dev/null 2>&1 || fail "ld rbx interop"
"$ho/.rbexe"; a=$?
[ $a -eq 42 ] || fail "callee-saved rbx across cc call (-O2 caller loop bound, got $a want 42)"

# -- guaranteed sibcalls
cat > "$ho/.sib.c" <<'EOF'
static long cd(long n,long a){if(n==0)return a;return cd(n-1,a+1);}
static long tb(long n);
static long ta(long n){if(n==0)return 21;return tb(n-1);}
static long tb(long n){if(n==0)return 22;return ta(n-1);}
static long dp(long(*f)(long,long),long n){return f(n,0);}
int main(void){long a=cd(50000000,0)/2500000;long b=ta(30000000);long c=dp(cd,1000000)/1000000;return (int)(a+b+c);}
EOF
moonrun "$ho/.sib.c" "$ho/.sibx" > /dev/null 2>&1 || fail "mooncc sibcall"
"$ho/.sibx"; a=$?
[ $a -eq 42 ] \
  || fail "sibcall flat recursion (50M-deep self + mutual + fn-ptr, got $a want 42 -- a non-tail call would stack-overflow to 139)"

# -- 16-byte stack alignment
printf 'long fork(void);long waitpid(long,int*,long);void _exit(long);long g;long id(long a){return a;}int main(void){g=id(fork());if(g==0)_exit(42);int st;waitpid(-1,&st,0);return ((st&127)==0&&((st>>8)&255)==42)?42:1;}\n' > "$ho/.aln.c"
moonrun -c "$ho/.aln.c" "$ho/.aln.o" > /dev/null 2>&1 || fail "mooncc -c stack-align"
$cc_g -no-pie -o "$ho/.alnx" "$ho/.aln.o" > /dev/null 2>&1 || fail "ld stack-align"
"$ho/.alnx"; a=$?
[ $a -eq 42 ] \
  || fail "16-byte stack alignment ('g=id(fork())' holds a temp across the call; a bare-push spill leaves rsp at 8 mod 16 and glibc fork's child movaps #GPs -- got $a want 42)"

# -- our own static linker
moonrun -c "$ho/.oext.c" "$ho/.oext2.o" > /dev/null 2>&1 || fail "mooncc -c ext"
moonrun "$ho/.omain.o" "$ho/.olib.o" "$ho/.oext2.o" -o "$ho/.lnk1" > /dev/null 2>&1 \
  || fail "mooncc link .o"
"$ho/.lnk1"; a=$?
[ $a -eq 42 ] || fail "mooncc-linked exe (own static linker, got $a want 42)"

moonrun "$ho/.mi1.c" "$ho/.mi2.c" -o "$ho/.lnk2" > /dev/null 2>&1 || fail "mooncc link multi-.c"
"$ho/.lnk2"; a=$?
[ $a -eq 42 ] || fail "mooncc multi-.c link (got $a want 42)"

moonrun -c "$ho/.wkstr.c" "$ho/.wkstr2.o" > /dev/null 2>&1 || fail "mooncc -c weak-strong"
moonrun "$ho/.wklib.o" -o "$ho/.lnk3" > /dev/null 2>&1 && "$ho/.lnk3"; a=$?
[ $a -eq 37 ] || fail "mooncc-link weak default (got $a want 37)"
moonrun "$ho/.wklib.o" "$ho/.wkstr2.o" -o "$ho/.lnk4" > /dev/null 2>&1 && "$ho/.lnk4"; a=$?
[ $a -eq 42 ] || fail "mooncc-link weak override (got $a want 42)"

# always_inline splices a body with a statement expression, a compound literal and struct and
# array locals (the kernel's per_cpu, an __init caller's own helpers): no out-of-line copy left
for t in x64 a64 rv64; do
  moonrun -t $t -c test/cc/317-always-inline-body.c -o "$ho/.awi.o" || fail "mooncc -t $t: 317-always-inline-body"
  nm "$ho/.awi.o" | grep -q ' t ii$' && fail "an always_inline body stayed out of line on $t"
done
# a plain static inline as well: its statement expressions, compound literal and aggregate locals,
# a do-while(0) wrapping and on x64 its asm, splice like any body under the size gate
for t in x64 a64 rv64; do
  moonrun -t $t -O2 -c test/cc/349-inline-body.c -o "$ho/.pib.o" || fail "mooncc -t $t: 349-inline-body"
  nm "$ho/.pib.o" | grep -q ' t \(sx\|cl\|sl\|al\|wo\|mul_ok\)$' && fail "a static inline body stayed out of line on $t"
done
printf 'static inline int ld(int *p) { int v; asm volatile("movl %%1, %%0" : "=r"(v) : "m"(*p)); return v; }\nint f(int *p) { return ld(p) + ld(p + 1); }\n' > "$ho/.pia.c"
moonrun -O2 -c "$ho/.pia.c" -o "$ho/.pia.o" || fail "mooncc: a static inline asm body"
nm "$ho/.pia.o" | grep -q ' t ld$' && fail "a static inline asm body stayed out of line"
# ..and under -fstack-protector-strong, whose canary over an address-taken scalar splices away,
# while a buffer's keeps its guard
printf 'extern void *km(unsigned long);\nextern void fill(char *);\nstatic inline void *ka(unsigned long n, unsigned long s) { unsigned long b; if (__builtin_mul_overflow(n, s, &b)) return 0; return km(b); }\nstatic inline int bf(void) { char c[16]; fill(c); return c[0]; }\nvoid *f(unsigned long n) { return ka(n, 8); }\nint g(void) { return bf(); }\n' > "$ho/.pis.c"
for t in x64 a64; do
  moonrun -t $t -O2 -fstack-protector-strong -c "$ho/.pis.c" -o "$ho/.pis.o" || fail "mooncc -t $t: a static inline under the stack protector"
  nm "$ho/.pis.o" | grep -q ' t ka$' && fail "a canary over a scalar kept a static inline out of line on $t"
  nm "$ho/.pis.o" | grep -q ' U __stack_chk_fail$' || fail "a buffer's canary went missing on $t"
done
# ..and never into the right of a decided 0 && (an asm goto to .subsection 1 keeps a dead arm laid),
# while a64's "Q" over a local, an inlined *&x, takes its address
cat > "$ho/.pid.c" <<'EOF'
extern int gone(void);
static inline int ok(unsigned int c) { switch (c) { case 35: return 0; } return 1; }
static inline int cap(unsigned long c) {
  if (!ok(c)) return 0;
#if defined(__aarch64__)
  asm goto("nop\n .subsection 1\n b %l[yes]\n .previous\n .hword %[c]" : : [c] "i"(c) : : yes);
#else
  asm goto("nop\n .subsection 1\n jmp %l[yes]\n .previous\n .short %c[c]" : : [c] "i"(c) : : yes);
#endif
  return 0;
yes:
  return 1;
}
int f(int x) { do { } while (0 && (!cap(35) && !gone())); return x; }
#if defined(__aarch64__)
static unsigned long rd(unsigned long *p) { unsigned long v; asm("ldr %0, %1" : "=r"(v) : "Q"(*p)); return v; }
unsigned long g(void) { unsigned long y = 7; return rd(&y); }
#endif
EOF
for t in x64 a64; do
  moonrun -t $t -O2 -c "$ho/.pid.c" -o "$ho/.pid.o" || fail "mooncc -t $t: a decided && over an inline asm goto, or a64's Q"
  nm "$ho/.pid.o" | grep -q ' U gone$' && fail "the right of a decided 0 && kept its call on $t"
done
# a compare the lowering knows decides its branch, and the dead arm's references go: a sizeof
# switch, a value of two defs, a shifted literal in a ternary, and a dead arm holding a value's other def
cat > "$ho/.kbr.c" <<'EOF'
extern void gone(void); extern unsigned gv;
struct d { void *n; };
static inline void *dn(struct d *d) { if (!0 || !d) return (void *)0; return d->n; }
int sw(int *p) { int r; switch (sizeof(*p)) { case 1: r = 1; break; case 4: r = *p; break; default: gone(); r = 0; } return r; }
int two(void) { int x = 1; x = 0; if (x) gone(); return x; }
int ter(int x) { int s = 4; int m = 1 << 14; return x + (s < m ? s : gv); }
void arm(struct d *d) { void *np; np = dn(d); if (!np) return; gone(); }
EOF
for t in x64 a64; do
  moonrun -t $t -O2 -c "$ho/.kbr.c" -o "$ho/.kbr.o" || fail "mooncc -t $t: a known compare"
  nm "$ho/.kbr.o" | grep -qE ' U (gone|gv)$' && fail "a dead arm kept its reference on $t"
done
# ..and only a known one: a value a loop writes again, or that a branch joins, stays read
cat > "$ho/.kbl.c" <<'EOF'
extern int printf(const char *, ...);
int m1(int c) { int x = 0; if (c) x = 1; if (x == 1) return 7; return 8; }
int m2(int c) { int x = 2; for (int i = 0; i < c; i++) { if (x == 2) x = 3; else x = 2; } return x; }
int m3(void) { long x = -1; if ((unsigned long)x > 5) return 1; return 0; }
int m4(void) { long x = -1; if (x > 5) return 1; return 0; }
int main(void) { printf("%d %d %d %d %d %d\n", m1(0), m1(1), m2(2), m2(3), m3(), m4()); return 0; }
EOF
moonrun "$ho/.kbl.c" -o "$ho/.kbl" || fail "mooncc: a compare a block does not know"
[ "$("$ho/.kbl")" = "8 7 2 3 1 0" ] || fail "a compare decided on a value it does not know"
# a bare sym+k in 16 and 32-bit code is the symbol and its addend, not a symbol of that name
# a rip reference in a 32-bit object's .code64 reads its data label, not symbol 0
cat > "$ho/.r64.S" <<'EOF'
.code64
.text
f: lgdt g(%rip)
 jmpq *b(%rip)
.section .rodata
.globl g
g: .long 7
.bss
.space 8
b: .space 8
EOF
moonrun -t i386 -c "$ho/.r64.S" -o "$ho/.r64.o" || fail "holo: a rip reference in i386's .code64"
readelf -rW "$ho/.r64.o" | grep -q 'PC32 .*\bg\b' || fail "holo: .code64 rip to a global binds its symbol"
readelf -rW "$ho/.r64.o" | grep -q 'ABS\|PC32 *$' && fail "holo: .code64 rip to a label reads symbol 0"
cat > "$ho/.s32.S" <<'EOF'
.code32
movl y+4, %edx
.code16
movw z+2, %dx
EOF
moonrun -t x64 -c "$ho/.s32.S" -o "$ho/.s32.o" || fail "holo: a bare sym+k in .code32"
readelf -rW "$ho/.s32.o" | grep -qE ' y \+ 4$' || fail "holo: a .code32 sym+k lost its addend"
readelf -rW "$ho/.s32.o" | grep -qE ' z \+ 2$' || fail "holo: a .code16 sym+k lost its addend"
# a64 unwind tables (the vdso's -fasynchronous-unwind-tables): an FDE per C function, none for
# the asm's; each frame shape's rows -- a frameless leaf's sp, the frame record riding x29 with
# the callee-saved slots, an early return's ret and the body after it -- and pac-ret's sign state
cat > "$ho/.uwt.c" <<'EOF'
extern long g(long);
long leaf(long a) { volatile long t[4]; t[a & 3] = a; return t[1]; }
long keep(long a, long n) { long s = 0; for (long i = 0; i < n; i++) s += g(i + a); return s; }
long early(long x) { if (x < 0) return -1; return g(x) + 1; }
asm(".globl lone\n.type lone, %function\nlone: ret\n.size lone, .-lone");
EOF
# -msign-return-address is -mbranch-protection's older spelling: non-leaf lays pac-ret's object, all refuses
printf 'int g(int); int f(int x) { return g(x) + 1; }\n' > "$ho/.sra.c"
moonrun -t a64 -mbranch-protection=pac-ret -c -o "$ho/.sra1.o" "$ho/.sra.c" && moonrun -t a64 -msign-return-address=non-leaf -c -o "$ho/.sra2.o" "$ho/.sra.c" &&
  cmp -s "$ho/.sra1.o" "$ho/.sra2.o" || fail "-msign-return-address=non-leaf is not -mbranch-protection=pac-ret"
moonrun -t a64 -msign-return-address=all -c -o /dev/null "$ho/.sra.c" > /dev/null 2>&1; [ $? -eq 2 ] || fail "-msign-return-address=all not refused"
moonrun -t a64 -O2 -mcmodel=tiny -fasynchronous-unwind-tables -mbranch-protection=pac-ret -c "$ho/.uwt.c" -o "$ho/.uwt.o" \
  || fail "mooncc -t a64: -mcmodel=tiny -fasynchronous-unwind-tables"
uw=$(readelf -wF "$ho/.uwt.o")
[ "$(echo "$uw" | grep -c ' FDE ')" = 3 ] || fail "unwind tables: not one FDE per C function, the asm's left out"
echo "$uw" | grep -qE '^0+4 +sp\+[0-9]+ *$' || fail "unwind tables: a frameless leaf's sub sp moved no cfa"
echo "$uw" | grep -qE '^[0-9a-f]+ +x29\+32( +c-[0-9]+)+ +c-32 +c-24 *$' || fail "unwind tables: the frame record and the callee-saved slots are not on x29"
# every function's last row is its entry's again, and early's body after its first ret is framed once more
echo "$uw" | awk '/ FDE /{if (r != "" && r !~ /^sp\+0( +u)* *$/) bad = 1; r = ""; n++} /^[0-9a-f]+ /{r = $0; sub(/^[0-9a-f]+ +/, "", r)}
                  / FDE /{st = 0} /^[0-9a-f]+ +x29/{if (st == 2) back = 1; st = 1} /^[0-9a-f]+ +sp\+0 /{if (st == 1) st = 2}
                  END {if (r !~ /^sp\+0( +u)* *$/) bad = 1; exit bad || !back}' || fail "unwind tables: an epilogue ends off its entry rows, or no row frames the body after an early ret"
[ "$(readelf -wf "$ho/.uwt.o" | grep -c negate_ra_state)" = 6 ] || fail "unwind tables: pac-ret's paciasp and autiasp do not each flip the ra sign state"
moonrun -t a64 -O2 -c "$ho/.uwt.c" -o "$ho/.uwt.o" || fail "mooncc -t a64 on .uwt.c"
readelf -SW "$ho/.uwt.o" | grep -q eh_frame && fail "an .eh_frame laid unasked"
moonrun -t x64 -c -mcmodel=tiny "$ho/.uwt.c" -o "$ho/.uwt.o" 2>/dev/null && fail "-mcmodel=tiny taken on x64"
# x64's: an FDE per C function; under -fno-omit-frame-pointer each keeps its rbp link
moonrun -t x64 -O2 -fno-omit-frame-pointer -fasynchronous-unwind-tables -c "$ho/.uwt.c" -o "$ho/.uwt.o" || fail "mooncc -t x64: -fasynchronous-unwind-tables"
[ "$(readelf -wf "$ho/.uwt.o" | grep -c ' FDE ')" = 3 ] || fail "x64 unwind tables: not one FDE per C function, the asm's left out"
readelf -wF "$ho/.uwt.o" | grep -qE '^[0-9a-f]+ +rbp\+16 ' || fail "x64 unwind tables: no row rides rbp"
for t in x64 i386; do
  moonrun -t $t -O2 -fno-omit-frame-pointer -c "$ho/.uwt.c" -o "$ho/.fp.o" || fail "mooncc -t $t -fno-omit-frame-pointer"
  [ "$(objdump -d --no-show-raw-insn "$ho/.fp.o" | grep -cE 'mov +%[er]sp,%[er]bp')" = 3 ] || fail "-t $t -fno-omit-frame-pointer: a C function lost its frame link"
done
# glibc's backtrace walks gcc's frames into mooncc's and back, a VLA's among them
cat > "$ho/.uwx.c" <<'EOF'
int probe(int);
__attribute__((noinline)) int c3(int x) { volatile int t[30]; t[x % 30] = x; return probe(t[x % 30]) + 1; }
__attribute__((noinline)) int c2(int x, int y) { volatile int v[x + y]; int s = 0; for (int i = 0; i < y; i++) { v[i] = c3(x + i); s += v[i]; } return s; }
__attribute__((noinline)) int c1(int x) { double d = x * 1.5; if (x < 0) return -1; return c2(x, (int)d / 7) * 2; }
EOF
cat > "$ho/.uwm.c" <<'EOF'
#include <execinfo.h>
#include <stdio.h>
#include <string.h>
int c1(int);
int probe(int x) {
  void *b[32]; int n = backtrace(b, 32); char **s = backtrace_symbols(b, n);
  const char *want[] = { "c3", "c2", "c1", "main" }; int k = 0;
  for (int i = 0; i < n && k < 4; i++) { char w[16]; snprintf(w, sizeof w, "(%s+", want[k]); if (strstr(s[i], w)) k++; }
  return k == 4 ? 0 : 100;
}
int main(void) { return c1(5) != 2; }
EOF
for o in 0 2; do
  for fp in "" -fno-omit-frame-pointer; do
    moonrun -t x64 -O$o $fp -fasynchronous-unwind-tables -c "$ho/.uwx.c" -o "$ho/.uwx.o" || fail "mooncc -O$o $fp: the backtrace corpus"
    $cc_g -rdynamic -o "$ho/.uwx" "$ho/.uwm.c" "$ho/.uwx.o" || fail "gcc: the backtrace link"
    "$ho/.uwx" || fail "x64 unwind tables -O$o $fp: a backtrace lost a mooncc frame"
  done
done
# ..however deep the chain: ten calls down, seven of them always_inline
for t in x64 a64 rv64; do
  moonrun -t $t -c test/cc/323-always-inline-deep.c -o "$ho/.awd.o" || fail "mooncc -t $t: 323-always-inline-deep"
  nm "$ho/.awd.o" | grep -q ' t \(cap\|a[1-7]\)$' && fail "a deep always_inline body stayed out of line on $t"
done
# the love_nifs bracket: two TUs packed into one section, __start_/__stop_ synthesized
cat > "$ho/.nf1.c" <<'EOF'
typedef struct { char *n; long v; } ent;
__attribute__((section("love_nifs"))) ent e1 = { "a", 30 };
EOF
cat > "$ho/.nf2.c" <<'EOF'
typedef struct { char *n; long v; } ent;
__attribute__((section("love_nifs"))) ent e2 = { "b", 12 };
extern ent __start_love_nifs[];
extern ent __stop_love_nifs[];
int main(){ long s=0; for (ent *p=__start_love_nifs; p<__stop_love_nifs; p++) s+=p->v; return (int)s; }
EOF
moonrun "$ho/.nf2.c" "$ho/.nf1.c" -o "$ho/.lnk5" > /dev/null 2>&1 || fail "mooncc link love_nifs"
"$ho/.lnk5"; a=$?
[ $a -eq 42 ] || fail "love_nifs bracket walk (two TUs packed + __start_/__stop_ synthesized, got $a want 42)"

# a section the linker has no word for stays whole: the entries adjacent, in order
cat > "$ho/.mt1.c" <<'EOF'
typedef struct { char *n; long v; } ent;
__attribute__((section("mytab"))) ent e1 = { "a", 30 };
EOF
cat > "$ho/.mt2.c" <<'EOF'
typedef struct { char *n; long v; } ent;
__attribute__((section("mytab"))) ent e2 = { "b", 12 };
extern ent e1;
int main(){ long d=(char*)&e2-(char*)&e1; if (d!=(long)sizeof(ent) && d!=-(long)sizeof(ent)) return 1; return (int)(e1.v+e2.v); }
EOF
moonrun "$ho/.mt2.c" "$ho/.mt1.c" -o "$ho/.lnk6" > /dev/null 2>&1 || fail "mooncc link a named section"
"$ho/.lnk6"; a=$?
[ $a -eq 42 ] || fail "named-section lane (two TUs, contiguous, got $a want 42; 1 = the entries were not adjacent)"

# its flags pick the lane it travels with
cat > "$ho/.hm1.c" <<'EOF'
const long __attribute__((section("rotab"))) c1 = 30;
__attribute__((section("mycode"),noinline)) int f12(int x){ return x + 10; }
EOF
cat > "$ho/.hm2.c" <<'EOF'
extern const long c1;
int f12(int);
__attribute__((section("mytab"))) long w1 = 12;
int main(){ if ((unsigned long)&c1 >= (unsigned long)&w1) return 1; return (int)(c1 + f12(2)); }
EOF
$cc_g -O2 -c -o "$ho/.hm1.o" "$ho/.hm1.c" || fail "gcc -c named sections"
moonrun "$ho/.hm2.c" "$ho/.hm1.o" -o "$ho/.lnk7" > /dev/null 2>&1 || fail "mooncc link named-section homes"
"$ho/.lnk7"; a=$?
[ $a -eq 42 ] || fail "named-section homes (AX->text, A->rodata below data, WA->data; got $a want 42; 1 = rodata did not land below data)"

# a named section of const reloc-free globals comes out alloc-only; one holding an address
# stays writable. mixtab mixes both in both orders: the writable reading wins
cat > "$ho/.hm3.c" <<'EOF'
int f13(int);
struct ent { void *p; long v; };
const long __attribute__((section("rotab2"))) c2 = 30;
const struct ent __attribute__((section("reltab"), used)) r2[] = { { (void *) f13, 2 } };
__attribute__((section("mytab2"))) long w2 = 12;
const long __attribute__((section("mixtab"), used)) m1 = 5;
long __attribute__((section("mixtab"), used)) m2 = 6;
long __attribute__((section("mixtab2"), used)) m3 = 7;
const long __attribute__((section("mixtab2"), used)) m4 = 8;
__attribute__((noinline)) int f13(int x){ return x + 10; }
int main(){ if (r2[0].p != (void *) f13) return 1;
            return (int)(c2 + w2 + m1 + m2 + m3 + m4 + f13(-36)); }
EOF
moonrun "$ho/.hm3.c" -o "$ho/.lnk8" > /dev/null 2>&1 || fail "mooncc link its own const named section"
"$ho/.lnk8"; a=$?
[ $a -eq 42 ] || fail "mooncc const named section (got $a want 42; 1 = the relocated entry is wrong)"
# read the home off nm: addresses order by declaration whatever the flags
nm "$ho/.lnk8" > "$ho/.hm3.nm" 2>&1 || fail "nm on the named-flags exe"
for s in "R c2" "D r2" "D w2" "D m1" "D m2" "D m3" "D m4"; do
  grep -q " $s\$" "$ho/.hm3.nm" \
    || fail "mooncc named-section flags: '$s' is not where it belongs ($(grep " ${s#* }\$" "$ho/.hm3.nm")) -- R c2 = const and reloc-free goes ALLOC-only, D r2 = one holding an address keeps its write bit, D m1 = one writable member decides for the whole section"
done

# -- a foreign gcc .o, linked whole
cat > "$ho/.fgn.c" <<'EOF'
long bigbuf[4096];
int zed;
static const char *const nms[]={"zero","one","two"};
const long tbl[4]={3,5,7,9};
long fill(long n){long i;for(i=0;i<n;i++)bigbuf[i]=i+1;zed=(int)bigbuf[n-1];return bigbuf[0]+bigbuf[n-1];}
const char *nm(int i){return nms[i];}
long tb(int i){return tbl[i];}
EOF
cat > "$ho/.fgnm.c" <<'EOF'
extern long bigbuf[];extern int zed;long fill(long);const char*nm(int);long tb(int);
static int eq(const char*a,const char*b){while(*a&&*a==*b){a++;b++;}return *a==*b;}
int main(void){if(zed||bigbuf[5]||bigbuf[4095])return 1;if(!eq(nm(1),"one"))return 2;if(tb(3)!=9)return 3;long s=fill(9);return (int)(s+zed+23);}
EOF
for mode in -fno-pie -fPIE; do
  $cc_g -O0 $mode -c -o "$ho/.fgn.o" "$ho/.fgn.c"
  moonrun "$ho/.fgnm.c" "$ho/.fgn.o" -o "$ho/.fgnx" > /dev/null 2>&1 \
    || fail "mooncc link foreign .o ($mode)"
  "$ho/.fgnx"; a=$?
  [ $a -eq 42 ] \
    || fail "foreign gcc .o link $mode (.bss arrives zeroed + .rodata/.data.rel.ro + abs32 relocs, got $a want 42)"
done

# -- .comment, the producer
# read by our own ELF walk: a link over a gcc object credits gcc too, and ours is the
# base of love-version only, the vcs suffix would break the fixpoint
cmt() { "$m" -l src/holo/elfsec.l \
          -e "(: r (elfsec \"$1\" \".comment\") _ (? (two? r) (puts <r) 0) _ (flush out) (quit 0))"; }
c=$(cmt "$ho/.fgnx" | tr '\0' ' ')
case "$c" in
  *GCC*love*) ;;
  *) fail "our link over a gcc .o must credit both in .comment, got '$c'" ;;
esac
c=$(cmt "$ho/.sibx" | tr '\0' ' ')
[ "$c" = "love $(cat VERSION) " ] \
  || fail "an all-ours link says 'love <base>' in .comment (base only -- the fixpoint law), got '$c'"

# our binaries carry a symbol table
nm "$ho/.fgnx" > "$ho/.fgn.nm" 2>&1 || fail "nm on our exe (no symbol table)"
for s in "T main" "T fill" "B bigbuf" "B zed" "R tbl"; do
  grep -q " $s\$" "$ho/.fgn.nm" \
    || fail "symtab missing '$s' (nm must classify by the section the symbol lives in)"
done

# -- const globals reach .rodata
# except a const pointee's pointer and a const array of addresses (the linker writes it) -- mutp = 0 is zeros, so .bss
cat > "$ho/.ro.c" <<'EOF'
const long rotbl[4] = {3,5,7,9};
const char romsg[] = "const bytes";
const char *mutp = 0;
static void h(void){}
void (*const fnp[1])(void) = { h };
long wtbl[2] = {1,2};
const long rozero[2];
volatile int r3 = 3;   /* rotbl and romsg read at places no fold knows, so they stay laid */
int main(){ return (int)(rotbl[r3] + romsg[r3 - 3] + wtbl[0] + rozero[0]
                         + (mutp!=0) + (fnp[0]!=0)); }
EOF
moonrun "$ho/.ro.c" -o "$ho/.rox" > /dev/null 2>&1 || fail "mooncc const-lane compile"
"$ho/.rox"; a=$?
[ $a -eq 110 ] || fail "const lane semantics (got $a want 110 = 9 + 'c' + 1 + 0 + 0 + 1)"
nm "$ho/.rox" > "$ho/.ro.nm" 2>&1 || fail "nm on the const-lane exe"
for s in "R rotbl" "R romsg" "B mutp" "D fnp" "D wtbl" "B rozero"; do
  grep -q " $s\$" "$ho/.ro.nm" \
    || fail "const lane: '$s' is not where it belongs ($(grep " ${s#* }\$" "$ho/.ro.nm"))"
done
# a block-scope static const lays as a file-scope one: .data holds the writable table alone
cat > "$ho/.rob.c" <<'EOF'
long bs(int i){ static const long t[4][2] = {{3,5},{7,9},{11,13},{15,17}};
                static const char m[] = "ro"; static volatile const int v = 4;
                static long w[2] = {1,2};
                return t[i][1] + m[0] + v + w[0]++; }
EOF
printf 'long bs(int);int main(){ return (int)(bs(1) + bs(3) - 200); }\n' > "$ho/.robm.c"
secsz() { readelf -SW "$1" | awk -v n="$2" '{sub(/^ *\[ *[0-9]+\] */,"")} $1 == n {print $5}'; }
moonrun -fno-pie -c "$ho/.rob.c" -o "$ho/.rob.o" > /dev/null 2>&1 || fail "mooncc block-static const compile"
[ "$(secsz "$ho/.rob.o" .data)" = 000010 ] \
  || fail "a block-scope static const is in .data (.data is $(secsz "$ho/.rob.o" .data) bytes, want 000010: w alone)"
moonrun "$ho/.robm.c" "$ho/.rob.o" -o "$ho/.robx" > /dev/null 2>&1 || fail "mooncc block-static const link"
"$ho/.robx"; a=$?
[ $a -eq 65 ] || fail "block-static const semantics (got $a want 65 = 128 + 137 - 200)"

echo "mooncc: cc (laws + a $(ls test/cc/*.c | wc -l)-program gcc battery + interop + our own linker) ok"


# -- the warm compiler
# one process compiles good, hard error, usage error, good: statuses 0 1 2 0, and the
# last object byte-identical to a cold compile
printf 'int wa(int x){return x+1;}\n' > "$ho/.wa.c"
printf 'int wb(void){ return nope; }\n' > "$ho/.wb.c"
# flags must not bleed between compiles in one process: a flagged compile, then a bare
# one equal to the bare compile run cold
moonrun -c "$ho/.wa.c" -o "$ho/.wa-bare.o" > /dev/null 2>&1 || fail "warm: the bare reference compile"
LOVE_NO_IMAGE= "$m" -e "(: mr (cite 'moon 'moon-run)
     a (mr (list \"-c\" \"-fno-inline\" \"-DLEAK=1\" \"-nostdinc\" \"$ho/.wa.c\" \"-o\" \"$ho/.wl1.o\"))
     b (mr (list \"-c\" \"$ho/.wa.c\" \"-o\" \"$ho/.wl2.o\")) (a + b))" </dev/null > /dev/null 2>&1 \
  || fail "warm: the flag-leak pair did not compile"
cmp -s "$ho/.wa-bare.o" "$ho/.wl2.o" || fail "warm: FLAGS BLED between compiles in one process"
moonrun -c "$ho/.wa.c" -o "$ho/.wa-cold.o" > /dev/null 2>&1 || fail "warm: the cold reference compile"
warm=$(printf '(: mr (cite (name "moon") (name "moon-run"))
                  a (mr (list "-c" "%s" "-o" "%s"))
                  b (mr (list "-c" "%s" "-o" "/dev/null"))
                  c (mr (list "-zzz"))
                  d (mr (list "-c" "%s" "-o" "%s"))
                  _ (say out (show a + " " + show b + " " + show c + " " + show d + "\n"))
                  (quit 0))' \
             "$ho/.wa.c" "$ho/.wa-warm.o" "$ho/.wb.c" "$ho/.wa.c" "$ho/.wa-warm.o")
LOVE_NO_IMAGE= "$m" -e "$warm" > "$ho/.warm.out" 2>/dev/null
r=$?
[ $r -eq 0 ] || fail "warm mooncc: the image did not survive a failed compile (exit $r)"
[ "$(tail -1 "$ho/.warm.out")" = "0 1 2 0" ] || fail "warm mooncc statuses: $(tail -1 "$ho/.warm.out")"
cmp -s "$ho/.wa-cold.o" "$ho/.wa-warm.o" \
  || fail "warm mooncc: the object after two failures differs from the cold one"
echo "mooncc: the warm compiler (moon-run answers, the image compiles on past a failure) ok"


# -- a program that names nothing of libc's still gets the runtime's startup: crt0's
# __love_start is weak, so the link must owe the real one, which runs the constructors
printf 'static int hit;\n__attribute__((constructor)) static void c(void) { hit = 42; }\nint main(void) { return hit; }\n' > "$ho/.bare-start.c"
for a in x64 i386 t32a; do
  case $a in x64) q=;; i386) q=qemu-i386;; t32a) q=qemu-arm;; esac
  [ -z "$q" ] || command -v $q > /dev/null || { gate_partly "  (the startup of a libc-free $a program skipped: no $q)"; continue; }
  "$m" cc -t $a -o "$ho/.bare-start" "$ho/.bare-start.c" || fail "startup: a libc-free $a program does not link"
  $q "$ho/.bare-start"; r=$?
  [ $r -eq 42 ] || fail "startup: a libc-free $a program ran without the runtime's __love_start (its constructor answered $r, want 42)"
done
echo "mooncc: a program that names nothing of libc's starts through the runtime's __love_start ok"

# -- the carried runtime is kernel-neutral
# the binary carries its own isa's archive, and the other isas' links take the ones make
# built (-rt); a warm cache hides a refusal, so ask the binary what it carries, then
# drop the cache so the clock means something
ra=$(uname -m | sed 's/x86_64/x64/; s/aarch64/a64/; s/riscv64/rv64/')
n=$(LOVE_NO_IMAGE= "$m" -q -e "(: _ (puts (show (tally (\"\" + cite (quote tree) (quote runtime-ar) \"$ra\")))) 0)" | head -1)
case $n in ''|*[!0-9]*) n=0;; esac
[ "$n" -gt 100000 ] \
  || fail "carried runtime: this binary carries no $ra archive (runtime-ar answered $n bytes)"
rm -f out/cache/moon/*.a                      # the clock below must measure the carried read
printf '#include <stdio.h>\nint main(void){ printf("os lane\\n"); return 0; }\n' > "$ho/.os.c"
for os in linux freebsd netbsd; do
  s0=$(date +%s)
  moonrun -os $os "$ho/.os.c" -o "$ho/.os.$os" > /dev/null 2>&1 \
    || fail "carried runtime: -os $os did not link"
  [ $(( $(date +%s) - s0 )) -lt 5 ] \
    || fail "carried runtime: -os $os took the member-compile lane (it refused the carried archive)"
done
for os in linux freebsd netbsd; do
  s0=$(date +%s)
  moonrun -t rv64 -os $os "$ho/.os.c" -o "$ho/.os.rv$os" > /dev/null 2>&1 \
    || fail "carried runtime: -t rv64 -os $os did not link"
  [ $(( $(date +%s) - s0 )) -lt 5 ] \
    || fail "carried runtime: -t rv64 -os $os took the member-compile lane (it refused the carried archive)"
done
# ..and where the arch has NO translation tables the refusal must stand: i386's os.c
# reads -os and only linux has an answer, so a BSD there owes a compile that #errors.
# handing it the carried (linux-built) archive would link linux's numbers in silence.
moonrun -t i386 "$ho/.os.c" -o "$ho/.os.i386" > /dev/null 2>&1 \
  || fail "carried runtime: -t i386 did not link"
# rv32 is linux alone: its carried archive links, and runs where qemu can
s0=$(date +%s)
moonrun -t rv32 "$ho/.os.c" -o "$ho/.os.rv32" > /dev/null 2>&1 \
  || fail "carried runtime: -t rv32 did not link"
[ $(( $(date +%s) - s0 )) -lt 5 ] \
  || fail "carried runtime: -t rv32 took the member-compile lane (it refused the carried archive)"
if have qemu-riscv32; then
  [ "$(qemu-riscv32 "$ho/.os.rv32")" = "os lane" ] || fail "carried runtime: the rv32 link did not run"
fi
moonrun -t i386 -os netbsd "$ho/.os.c" -o "$ho/.os.i386nb" > /dev/null 2>&1 \
  && fail "carried runtime: -t i386 -os netbsd linked -- it took linux's archive for a BSD"
echo "mooncc: the runtime is kernel-neutral (linux/freebsd/netbsd all take the carried one, and rv64's and rv32's the built one; i386's BSDs still refuse) ok"
# the built runtime: the bootstrap compiler carries no archive, so its link reads the groups
# make laid (-rt out/rt) where it would compile them. the same members in the same order as
# the carried archive, so its hello is love's own byte for byte, and no archive is cached for it
"$m" mooncc "$ho/.os.c" -o "$ho/.rt.car" > /dev/null 2>&1 || fail "built runtime: love's own hello does not link"
na=$(ls out/cache/moon 2>/dev/null | grep -c '\.a$')
moon0 -rt out/rt "$ho/.os.c" -o "$ho/.rt.blt" > "$ho/.rt.say" 2>&1 || fail "built runtime: -rt out/rt does not link"
[ -s "$ho/.rt.say" ] && fail "built runtime: a whole directory was not taken ($(head -1 "$ho/.rt.say"))"
[ "$(ls out/cache/moon 2>/dev/null | grep -c '\.a$')" = "$na" ] || fail "built runtime: the link cached an archive beside the built one"
cmp -s "$ho/.rt.car" "$ho/.rt.blt" || fail "built runtime: the hello it links is not the carried runtime's"
[ "$("$ho/.rt.blt")" = "os lane" ] || fail "built runtime: its hello does not run"
# a directory short of the roster is said once and the cache answers, with the same bytes
rm -rf "$ho/.rt.short"; mkdir -p "$ho/.rt.short/$ra"; cp "out/rt/$ra/ctype.a" "$ho/.rt.short/$ra/"
moon0 -rt "$ho/.rt.short" "$ho/.os.c" -o "$ho/.rt.sht" > "$ho/.rt.say" 2>&1 || fail "built runtime: a short directory does not fall to the cache"
[ "$(grep -c 'lacks .* members' "$ho/.rt.say")" = 1 ] || fail "built runtime: a short directory is not said once (got '$(cat "$ho/.rt.say")')"
cmp -s "$ho/.rt.car" "$ho/.rt.sht" || fail "built runtime: the cache's hello is not the carried runtime's"
# it refuses where the carried archive does
moon0 -rt out/rt -t i386 -os netbsd "$ho/.os.c" -o "$ho/.rt.nb" > /dev/null 2>&1 \
  && fail "built runtime: -t i386 -os netbsd linked -- it took linux's groups for a BSD"
echo "mooncc: the built runtime answers the bootstrap link (whole or not at all; refused where the carried one is) ok"

# -ffunction-sections -fdata-sections under --gc-sections (an executable's default): a function and a datum nothing reaches
# leave the link, each from its own section; a used static stays; the program answers as without
printf '__attribute__((noinline)) static int dead(int x) { return x * 3; }\nstatic const char gonestr[] = "never";\nint gone(int x) { return dead(x) + gonestr[x]; }\nint gonev = 5;\n__attribute__((used)) static int kept(void) { return 9; }\nint livev = 41;\n__attribute__((noinline)) int live(int x) { return x + 1; }\nint main(void) { return live(livev) - 42; }\n' > "$ho/.gcs.c"
moonrun -ffunction-sections -fdata-sections -c "$ho/.gcs.c" -o "$ho/.gcs.o" || fail "mooncc -ffunction-sections -fdata-sections"
[ "$(readelf -SW "$ho/.gcs.o" | grep -c '\.text\.')" -ge 4 ] || fail "-ffunction-sections laid no section a function"
moonrun -Wl,--gc-sections "$ho/.gcs.o" -o "$ho/.gcs" && "$ho/.gcs" || fail "a --gc-sections link of function sections ran wrong"
moonrun -Wl,--no-gc-sections "$ho/.gcs.o" -o "$ho/.gcs0" || fail "the same object linked whole"
g=$(readelf -sW "$ho/.gcs" | awk '{print $8}')
g0=$(readelf -sW "$ho/.gcs0" | awk '{print $8}')
for n in gone dead gonev gonestr; do
  echo "$g" | grep -qx "$n" && fail "--gc-sections kept $n, which nothing reaches"
  echo "$g0" | grep -qx "$n" || fail "the whole link lost $n"
done
for n in kept live livev main; do echo "$g" | grep -qx "$n" || fail "--gc-sections dropped $n"; done
[ "$(wc -c < "$ho/.gcs")" -lt "$(wc -c < "$ho/.gcs0")" ] || fail "--gc-sections dropped no bytes"
# unasked, a one-step build cuts and drops the dead; a -c object stays whole, as gcc's
moonrun "$ho/.gcs.c" -o "$ho/.gcs1" && "$ho/.gcs1" || fail "a one-step build of function sections ran wrong"
readelf -sW "$ho/.gcs1" | awk '{print $8}' | grep -qx gone && fail "a one-step build kept gone, which nothing reaches"
moonrun -c "$ho/.gcs.c" -o "$ho/.gcsc.o" || fail "mooncc -c the sections program"
[ "$(readelf -SW "$ho/.gcsc.o" | grep -c '\.text\.')" = 0 ] || fail "-c cut a section a function unasked"
# an alias laid just before its target shares the target's section
moonrun -ffunction-sections -fdata-sections -Wl,--gc-sections test/cc/103-alias.c -o "$ho/.gcsal" || fail "mooncc -ffunction-sections: aliases"
"$ho/.gcsal"; [ $? = 66 ] || fail "-ffunction-sections parted an alias from its target"
echo "mooncc: -ffunction-sections and -fdata-sections cut a section a name, --gc-sections drops the dead ok"

# a 64-bit compare of known values is its answer, on a word pair too; a word read off a wide global
# loads that word alone, a volatile one every word; a shift of two literals calls no helper
cat > "$ho/.wfold.c" <<'EOF'
long long g64;
volatile long long v64;
int lo32(void) { return (int) g64; }
int vlo(void) { return (int) v64; }
int kcmp(void) { long long a = -0x100000001LL, b = -1; return a < b; }
unsigned long long sh(void) { return 1ULL << 40; }
EOF
moonrun -t rv32 -O2 -c -o "$ho/.wfold.o" "$ho/.wfold.c" > /dev/null 2>&1 || fail "mooncc -t rv32 the wide fold probe"
if command -v llvm-objdump > /dev/null; then
  llvm-objdump -d --no-show-raw-insn "$ho/.wfold.o" > "$ho/.wfold.d"
  wbody() { sed -n "/<$1>:/,/ret/p" "$ho/.wfold.d"; }
  [ "$(wbody lo32 | grep -c 'lw')" = 1 ] || fail "rv32: a word of a wide global loaded more than the word"
  [ "$(wbody vlo | grep -c 'lw')" = 2 ] || fail "rv32: a word of a volatile wide global skipped a load"
  wbody kcmp | grep -qE 'slt|sltu|bne|beq|blt' && fail "rv32: a 64-bit compare of known values was laid"
else
  gate_partly "  (the wide fold probe's shapes skipped, no llvm-objdump)"
fi
moonrun -t avr -O2 -c -o "$ho/.wfoldav.o" "$ho/.wfold.c" > /dev/null 2>&1 || fail "mooncc -t avr the wide fold probe"
readelf -sW "$ho/.wfoldav.o" | grep -q '__ashldi3' && fail "avr: a shift of two literals called __ashldi3"
echo "mooncc: wide compares of known values fold, a wide global's word loads alone ok"
