#!/bin/sh
# test/gate/dwarf.sh -- mooncc -g through the link: each unit's debug sections laid past the
# image and relocated, judged by llvm-dwarfdump --verify on x64, a64 and rv64, and by gdb on
# this box breaking by line in each unit and unwinding by .debug_frame. a link of objects
# without -g lays none; strip takes them.
# skips a leg whose oracle is missing.
# usage: dwarf.sh OUTDIR
. test/gate/skip.sh
set -u

ho=$1
name=test_dwarf
dd=`command -v llvm-dwarfdump 2>/dev/null || true`
gdb=`command -v gdb 2>/dev/null || true`
[ -n "$dd" ] || [ -n "$gdb" ] || gate_skip "$name: no llvm-dwarfdump or gdb, skipped"

d=$ho/dwarf
rm -rf "$d"; mkdir -p "$d"
echo "DWARF $d"
cat > "$d/t.c" <<'EOF'
struct pt { int x, y; };
int twice(int);
static int sq(int v) { return v * v; }
int dist(struct pt *p, int k) {
  int s = 0;
  for (int i = 0; i < k; i++) s += sq(p[i].x) + sq(p[i].y);
  return s;
}
int main(void) { struct pt a[2] = {{1,2},{3,4}}; return dist(a, 2) + twice(1); }
EOF
cat > "$d/u.c" <<'EOF'
int twice(int v) {
  return v + v;
}
EOF

fail() { echo "FAIL $name: $*"; exit 1; }
mc() { "$ho/love" mooncc "$@" || { echo "FAIL $name: mooncc $*"; exit 1; }; }
for t in x64 a64 rv64 rv32; do
  mc -t $t -g -c "$d/t.c" -o "$d/t.$t.o"
  mc -t $t -g -c "$d/u.c" -o "$d/u.$t.o"
  mc -t $t -os linux "$d/t.$t.o" "$d/u.$t.o" -o "$d/two.$t"
  if [ -n "$dd" ]; then
    "$dd" --verify "$d/two.$t" > "$d/v.$t" 2>&1 || { cat "$d/v.$t"; echo "FAIL $name: $t --verify"; exit 1; }
    n=`"$dd" --debug-info "$d/two.$t" | grep -c DW_TAG_compile_unit`
    [ "$n" = 2 ] || { echo "FAIL $name: $t has $n units, not 2"; exit 1; }
    # a subprogram for each function laid, named, at its body's line
    "$dd" --debug-info "$d/two.$t" > "$d/i.$t"
    for f in dist:4 main:9 twice:1; do
      grep -A1 "DW_AT_name.*\"${f%:*}\")" "$d/i.$t" | grep -q "DW_AT_low_pc" \
        && grep -A4 "DW_AT_name.*\"${f%:*}\")" "$d/i.$t" | grep -q "DW_AT_decl_line.*(${f#*:})" \
        || { echo "FAIL $name: $t's subprogram ${f%:*} at line ${f#*:}"; exit 1; }
    done
  fi
done
[ -n "$dd" ] || gate_partly "$name: no llvm-dwarfdump, --verify skipped"
# .debug_frame under -g, an fde for each function: raster.c's, past jump tables, restores and d29
for t in x64 a64 rv64 rv32 t32 t32sp t32a; do
  case $t in t32|t32sp) os=;; t32a) os='-os linux';; *) os='-os linux'
    [ -z "$dd" ] || "$dd" --debug-frame "$d/two.$t" | grep -q ' FDE ' || { echo "FAIL $name: $t has no fde"; exit 1; };; esac
  mc -t $t $os -g -Isrc -Isrc/inle -Iout -Iout/lib -I. -c src/apps/lore/raster.c -o "$d/raster.o"
  if [ -n "$dd" ]; then
    "$dd" --debug-info "$d/raster.o" | awk '/DW_TAG/ {f = /subprogram/} f && /low_pc/ {gsub(/[^0-9a-fx]/, "", $2); print substr($2, 3)}' | sed 's/^0*//' | sort -u > "$d/r.fns"
    "$dd" --debug-frame "$d/raster.o" | sed -n 's/.* FDE .*pc=0*\([0-9a-f]*\)\.\.\..*/\1/p' | sort -u > "$d/r.fdes"
    n=`comm -23 "$d/r.fns" "$d/r.fdes" | wc -l`
    [ -s "$d/r.fns" ] && [ "$n" = 0 ] || { echo "FAIL $name: $t raster.c: $n of `wc -l < "$d/r.fns"` functions without an fde"; exit 1; }
  fi
done
# under -Os paths that restored and paths that need not share a tail: each function still has an fde
cat > "$d/e.c" <<'EOF'
long opq(long);
long rec(long n) {
  if (n < 2) return n;
  long a = rec(n - 1);
  if (a > 40) return a;
  return a + rec(n - 2); }
long many(long a, long b, long c, long d, long e) {
  long x = opq(a), y = opq(b), z = opq(c);
  if (x > y) return opq(x + z) + d + x;
  if (y > z) return y + e + a;
  if (x == 7) return z;
  return opq(x * y + z) + b + c + d + e + x; }
EOF
for t in x64 a64 i386; do
  mc -t $t -os linux -Os -g -c "$d/e.c" -o "$d/e.$t.o"
  if [ -n "$dd" ]; then
    n=`"$dd" --debug-frame "$d/e.$t.o" | grep -c ' FDE '`
    [ "$n" = 2 ] || { echo "FAIL $name: $t -Os has $n of 2 fdes"; exit 1; }
    # compiled C saves what it writes: no row of its own says a register is lost
    "$dd" --debug-frame "$d/e.$t.o" | grep -q '=undefined' && { echo "FAIL $name: $t -Os loses a register: `"$dd" --debug-frame "$d/e.$t.o" | grep -m1 '=undefined'`"; exit 1; }
  fi
done
# x64's rec saves rbx past its first branch, and its fde says so
for fl in -O2 -Os; do
  mc -t x64 -os linux $fl -g -c "$d/e.c" -o "$d/w.x64.o"
  if [ -n "$dd" ]; then
    n=`"$dd" --debug-frame "$d/w.x64.o" | awk '/ FDE /{f++} f==1 && /DW_CFA_offset: RBX/{n++} END{print n+0}'`
    [ "$n" -gt 0 ] || { echo "FAIL $name: x64 $fl rec's fde has no save of rbx"; exit 1; }
  fi
done
# the walk past the first branch, by asm on each isa that has it: a save, a written register
# stored, one written on one path, a restore and a second save, a save on one path meeting
# none (undefined at mk5), a byte over the save (undefined at mk6), a restore then a write (the slot
# still at mk7). R the register's name
hx() { awk -v s="$1" 'BEGIN { s = tolower(s); v = 0; for (i = 1; i <= length(s); i++) v = v * 16 + index("0123456789abcdef", substr(s, i, 1)) - 1; print v }'; }
rows() { "$dd" --debug-frame "$1" | awk '
  function h(s,  i, v) { v = 0; s = tolower(s); for (i = 1; i <= length(s); i++) v = v * 16 + index("0123456789abcdef", substr(s, i, 1)) - 1; return v }
  / FDE / { split($0, a, "pc="); split(a[2], b, "\\.\\.\\."); lo = h(b[1]) }
  /^  0x[0-9a-f]+: CFA=/ { x = $1; sub(/^0x/, "", x); sub(/:$/, "", x); $1 = ""; print lo, h(x), $0 }'; }
sym() { hx `llvm-nm "$1" | awk -v n="$2" '$3 == n { print $1 }'`; }
fn() { awk -v lo=`sym "$1" $2` '$1 == lo' "$1.rows"; }
at() { awk -v p=`sym "$1" $2` '$2 <= p { r = $0 } END { print r }' "$1.rows"; }
walk() {
  t=$1 R=$2 o=$d/walk.$1.o
  case $t in
  x64) A='sub $16, %rsp' S='mov %r13, 8(%rsp)' S2='mov %r13, (%rsp)' W='mov %rdi, %r13'
       L='mov 8(%rsp), %r13' L2='mov (%rsp), %r13' F='add $16, %rsp' N='movb $0, 8(%rsp)' ;;
  i386) A='sub $16, %esp' S='mov %edi, 8(%esp)' S2='mov %edi, (%esp)' W='mov %eax, %edi'
       L='mov 8(%esp), %edi' L2='mov (%esp), %edi' F='add $16, %esp' N='movb $0, 8(%esp)' ;;
  a64) A='sub sp, sp, #16' S='str x28, [sp, #8]' S2='str x28, [sp]' W='mov x28, x0'
       L='ldr x28, [sp, #8]' L2='ldr x28, [sp]' F='add sp, sp, #16' N='strb wzr, [sp, #8]' ;;
  rv64) A='addi sp, sp, -16' S='sd s11, 8(sp)' S2='sd s11, 0(sp)' W='mv s11, a0'
       L='ld s11, 8(sp)' L2='ld s11, 0(sp)' F='addi sp, sp, 16' N='sb zero, 8(sp)' ;;
  rv32) A='addi sp, sp, -16' S='sw s11, 8(sp)' S2='sw s11, 0(sp)' W='mv s11, a0'
       L='lw s11, 8(sp)' L2='lw s11, 0(sp)' F='addi sp, sp, 16' N='sb zero, 8(sp)' ;;
  t32) A='sub sp, sp, #16' S='str r10, [sp, #8]' S2='str r10, [sp]' W='mov r10, r0'
       L='ldr r10, [sp, #8]' L2='ldr r10, [sp]' F='add sp, sp, #16' N='mov r12, sp\n\t.short 0xF88C\n\t.short 0x0008' ;;
  t16) A='sub sp, #16' S='str r6, [sp, #8]' S2='str r6, [sp]' W='mov r6, r0'
       L='ldr r6, [sp, #8]' L2='ldr r6, [sp]' F='add sp, #16' N='mov r1, sp\n\t.short 0x7208' ;;
  esac
  cat > "$d/walk.$t.c" <<C
long g(long);
#define A(s) __asm__ volatile (s)
long f1(long n) { if (n < 2) return n; A("$A\n\t$S"); A("$W"); A("$L\n\t$F"); return g(n) + 1; }
long f2(long n) { if (n < 2) return n; A("$W"); A("$A\n\t$S"); A("$L\n\t$F"); return g(n) + 1; }
long f3(long n) { if (n < 2) return n; if (n & 1) A("$W"); A("$A\n\t$S"); A("$L\n\t$F"); return g(n) + 1; }
long f4(long n) { if (n < 2) return n; A("$A\n\t$S"); A("$W"); A("$L"); A("$S2"); A("$W"); A("$L2\n\t$F"); return g(n) + 1; }
long f5(long n) { if (n < 2) return n; A("$A"); if (n & 1) A("$S\n\t$W"); A(".globl mk5\\nmk5:"); A("$F"); return g(n) + 1; }
long f6(long n) { if (n < 2) return n; A("$A\n\t$S"); A("$W"); A("$N"); A(".globl mk6\\nmk6:"); A("$L\n\t$F"); return g(n) + 1; }
long f7(long n) { if (n < 2) return n; A("$A\n\t$S"); A("$W"); A("$L"); A("$W"); A(".globl mk7\\nmk7:"); A("$L\n\t$F"); return g(n) + 1; }
C
  mc -t $t -os linux -g -c "$d/walk.$t.c" -o "$o"
  [ -n "$dd" ] || return 0
  rows "$o" > "$o.rows"
  fn "$o" f1 | grep -q " $R=\[CFA" || fail "$t: no save of $R past the branch"
  fn "$o" f2 | grep -q " $R=\[CFA" && fail "$t: a written $R stored is taken for its save"
  fn "$o" f3 | grep -q " $R=\[CFA" && fail "$t: $R written on one path, stored past the merge, is taken for its save"
  n=`fn "$o" f4 | grep -o " $R=\[CFA[-+0-9]*\]" | sort -u | wc -l`
  [ $n -ge 2 ] || fail "$t: $n of $R's 2 saves, past a restore"
  at "$o" mk5 | grep -q " $R=undefined" || fail "$t: a path that saved $R meets one that never did: `at "$o" mk5`"
  at "$o" mk6 | grep -q " $R=undefined" || fail "$t: a store over $R's save: `at "$o" mk6`"
  at "$o" mk7 | grep -q " $R=\[CFA" || fail "$t: $R restored, then written, loses its slot: `at "$o" mk7`"
}
if command -v llvm-nm > /dev/null 2>&1; then
  for tr in "x64 R13" "i386 EDI" "a64 W28" "rv64 X27" "rv32 X27" "t32 R10" "t16 R6"; do walk $tr; done
  # a pushf moves the cfa
  cat > "$d/pf.c" <<'EOF'
long f7(long n) { if (n < 2) return n; __asm__ volatile ("push %r13\n\tmov %rdi, %r13\n\t.globl pf7\npf7:\n\tpop %r13"); return n + 1; }
long f8(long n) { if (n < 2) return n; __asm__ volatile ("pushf\n\tpush %r13\n\tmov %rdi, %r13\n\t.globl pf8\npf8:\n\tpop %r13\n\tpopf"); return n + 1; }
EOF
  mc -t x64 -os linux -g -c "$d/pf.c" -o "$d/pf.o"
  if [ -n "$dd" ]; then
    rows "$d/pf.o" > "$d/pf.o.rows"
    a=`at "$d/pf.o" pf7 | sed -n 's/.*R13=\[CFA-\([0-9]*\)\].*/\1/p'`
    b=`at "$d/pf.o" pf8 | sed -n 's/.*R13=\[CFA-\([0-9]*\)\].*/\1/p'`
    [ -n "$a" ] && [ -n "$b" ] && [ "$b" -eq `expr $a + 8` ] || fail "x64: r13 at cfa-$a, and past a pushf at cfa-$b"
  fi
  # i386: an x87 store lays its own width, an fxsave its 512 bytes, and compiled C loses nothing
  cat > "$d/x87.c" <<'EOF'
long g(long);
long h1(long n) { if (n < 2) return n; __asm__ volatile ("sub $16, %%esp\n\tmov %%edi, 8(%%esp)\n\tmov %%eax, %%edi\n\tlea -8(%%esp), %%esp\n\tfstpl (%%esp)\n\t.globl x1\nx1:\n\tlea 8(%%esp), %%esp\n\tmov 8(%%esp), %%edi\n\tadd $16, %%esp" ::: "memory"); return g(n) + 1; }
long h2(long n) { if (n < 2) return n; __asm__ volatile ("sub $608, %%esp\n\tmov %%edi, 100(%%esp)\n\tmov %%eax, %%edi\n\tfxsave (%%esp)\n\t.globl x2\nx2:\n\tmov 100(%%esp), %%edi\n\tadd $608, %%esp" ::: "memory"); return g(n) + 1; }
EOF
  mc -t i386 -os linux -g -c "$d/x87.c" -o "$d/x87.o"
  mc -t i386 -os linux -Os -g -c "$d/e.c" -o "$d/e.i386.o"
  if [ -n "$dd" ]; then
    rows "$d/x87.o" > "$d/x87.o.rows"
    at "$d/x87.o" x1 | grep -q " EDI=\[CFA" || fail "i386: an fstpl below edi's save ends it: `at "$d/x87.o" x1`"
    at "$d/x87.o" x2 | grep -q " EDI=undefined" || fail "i386: an fxsave over edi's save leaves it: `at "$d/x87.o" x2`"
    "$dd" --debug-frame "$d/e.i386.o" | grep -q '=undefined' && fail "i386 -Os loses a register: `"$dd" --debug-frame "$d/e.i386.o" | grep -m1 '=undefined'`"
  fi
else gate_partly "$name: no llvm-nm, the walk's cases skipped"; fi
# mips has no inline asm: its cases over words
cat test/00-init.l test/law/ehwalk.l | sh test/gate/run.sh ehwalk "$ho/love" "test/law/ehwalk:" > "$d/ehwalk.out" || { cat "$d/ehwalk.out"; fail "mips's walk"; }

# types and globals: a struct that points at itself and a pair that point at each other, each
# compile held to 1 GB and a minute, so a walk that never ends fails here and takes no more
cat > "$d/y.c" <<'EOF'
struct node { int v; struct node *nx; };
struct a;
struct b { struct a *pa; int k; };
struct a { struct b *pb; short s; };
union u { float f; char c[4]; };
struct node head = {7, 0};
struct a aa;
struct b bb = {&aa, 4};
union u uu;
long (*fp)(int);
static unsigned long cnt = 3;
int y(struct node *n, unsigned long k) { return n->v + k + cnt + bb.k; }
int main(void) { return y(&head, 1) - 15; }
EOF
tmo=`command -v timeout 2>/dev/null || true`
# linked whole: y, inlined into main, keeps its own code for gdb to type
for t in x64 a64 rv64; do
  ( ulimit -v 1048576; LOVE_BUDGET_MB=512 $tmo ${tmo:+60} "$ho/love" mooncc -t $t -os linux -g -Wl,--no-gc-sections "$d/y.c" -o "$d/y.$t" ) \
    || { echo "FAIL $name: $t types under 1 GB and a minute"; exit 1; }
  if [ -n "$dd" ]; then
    "$dd" --verify "$d/y.$t" > "$d/vy.$t" 2>&1 || { cat "$d/vy.$t"; echo "FAIL $name: $t types --verify"; exit 1; }
  fi
done

# an enum is its own type, as gcc's: a tagged one by name with its base and enumerators, as a
# struct member, a param, a global, a local, and inlined; a name its function declares twice, as
# an enum and an unsigned, takes the type it lays as
cat > "$d/en.c" <<'EOF'
enum color { RED, GREEN = 5, BLUE };
enum sign { NEG = -2, POS = 3 };
struct cell { enum color c; int n; };
enum color g = BLUE;
struct cell gc = { GREEN, 1 };
void use(void *p) { (void)p; }
int pick(enum sign s, int k) {
  enum color here = RED;
  if (k) { enum color twice = GREEN; use(&twice); here = twice; }
  else { unsigned twice = 2; use(&twice); here = (enum color)twice; }
  { enum color once = BLUE; use(&once); here += once; }
  return (int)here + (int)s;
}
int main(void) { return pick(POS, 1) + g + gc.c - 31; }
EOF
# the types the dies named NAME carry
ety() { awk -v n="(\"$2\")" 'f && /DW_AT_type/ { sub(/^[^"]*"/, ""); sub(/".*/, ""); print; f = 0 } /DW_AT_name/ { f = index($0, n) > 0 }' "$1" | sort -u | tr '\n' ' '; }
for t in x64 a64 rv64; do
  mc -t $t -os linux -g "$d/en.c" -o "$d/en.$t"
  if [ -n "$dd" ]; then
    "$dd" --verify "$d/en.$t" > "$d/ve.$t" 2>&1 || { cat "$d/ve.$t"; fail "$t enums --verify"; }
    "$dd" --debug-info "$d/en.$t" > "$d/e.$t"
    n=`grep -c DW_TAG_enumeration_type "$d/e.$t"`
    [ "$n" = 2 ] || fail "$t has $n enum types, not 2"
    grep -A1 '"BLUE"' "$d/e.$t" | grep -q 'const_value.*(6)' || fail "$t: BLUE is not 6"
    grep -A1 '"NEG"' "$d/e.$t" | grep -q 'const_value.*(-2)' || fail "$t: NEG is not -2"
    for w in "color:unsigned int " "sign:int " "g:color " "c:color " "s:sign " "here:color " "once:color " "twice:unsigned int "; do
      [ "`ety "$d/e.$t" "${w%%:*}"`" = "${w#*:}" ] || fail "$t: ${w%%:*} typed `ety "$d/e.$t" "${w%%:*}"`, not ${w#*:}"
    done
  fi
done

# locals and params in memory and registers, each block its own scope: a shadowed name, a static, a vla, a
# struct by value, a copy the optimizer takes in, a param at the entry, under callee-saved registers
cat > "$d/l.c" <<'EOF'
struct s { long a, b, c; };
static long sum;
static void use(void *p) { sum += *(char *)p; }
static void (*volatile go)(void *) = use;
long loc(int n, struct s by, long k) {
  int x = n; go(&x);
  { long x = k * 2; go(&x);
    for (int i = 0; i < by.a; i++) { char z[4] = "abc"; go(z);
      sum += n + k; } }
  { short x = 9; static int cnt = 40; cnt++; go(&x);
    sum += x + cnt; }
  int v[n]; v[0] = 77; go(v);
  sum += v[0];
  return x + by.b + n + k;
}
__attribute__((noinline)) long al(long a, long b) {
  long p = a * b;
  go(&sum); go(&sum);
  return p + a; }
int main(void) { struct s s = {1, 22, 3}; long r = loc(5, s, 100); r += al(6, 7); return r - 180; }
EOF
for t in x64 a64 rv64; do
  mc -t $t -os linux -g "$d/l.c" -o "$d/l.$t"
  if [ -n "$dd" ]; then
    "$dd" --verify "$d/l.$t" > "$d/vl.$t" 2>&1 || { cat "$d/vl.$t"; echo "FAIL $name: $t locals --verify"; exit 1; }
    n=`"$dd" --debug-info "$d/l.$t" | grep -c DW_TAG_lexical_block`
    [ "$n" = 4 ] || { echo "FAIL $name: $t has $n blocks, not 4"; exit 1; }
  fi
done

# a call spliced as statements is an inlined copy, one inside another too, one in an arm laid out of line: its callee, its call's place, its names
cat > "$d/i.c" <<'EOF'
static long sum;
__attribute__((noinline)) long opq(long v) {
  sum += v;
  return sum; }
static inline __attribute__((always_inline)) void add(long v, int n) {
  long t = v * n;
  opq(t);
  sum += t; }
static inline __attribute__((always_inline)) void both(long q) {
  long u = q + 1;
  opq(u);
  add(u, 2); }
int main(int c, char **v) {
  add(c + 4, c + 2);
  both(c + 9);
  opq(c);
  return 0; }
int sq(int x) {
  int y = x * x;
  return y + 1; }
int q(int a) { if (a)
    return sq(a);
  return 7; }
EOF
for t in x64 a64 rv64; do
  mc -t $t -os linux -g "$d/i.c" -o "$d/i.$t"
  if [ -n "$dd" ]; then
    "$dd" --verify "$d/i.$t" > "$d/vi.$t" 2>&1 || { cat "$d/vi.$t"; echo "FAIL $name: $t inlined --verify"; exit 1; }
    n=`"$dd" --debug-info "$d/i.$t" | grep -c DW_TAG_inlined_subroutine`
    [ "$n" = 4 ] || { echo "FAIL $name: $t has $n inlined copies, not 4"; exit 1; }
  fi
done

# a copy whose arm moved covers no code moved from elsewhere: no line row in one is a line of no callee's
cat > "$d/o.c" <<'EOF'
long opq(long);
struct g { long a, b, n; char *p; };
static inline __attribute__((always_inline)) long torn(struct g *g, long k) {
  g->n = k;
  g->b = 0;
  return -1; }
static inline __attribute__((always_inline)) long same(long v) {
  if (v < 0)
    return -1;
  return opq(v); }
long read1(struct g *g, long c) {
  for (;;) {
    c = opq(c);
    if (c == 1) return torn(g, 4);
    if (c == 2) { g->a += c; continue; }
    if (c == 3) {
      g->b = opq(g->a);
      if (g->b < 0) return torn(g, 5);
      break; }
    if (c > 90) return torn(g, c);
    g->n++; }
  for (long i = 0; i < g->a; i++) {
    g->p[i] = i;
    if (opq(i) < 0) return same(i); }
  return same(g->a); }
EOF
for t in x64 a64 rv64; do
  mc -t $t -os linux -g -c "$d/o.c" -o "$d/o.$t"
  if [ -n "$dd" ]; then
    "$dd" --debug-line "$d/o.$t" | awk '/^0x/ && !/end_sequence/ {print "x" substr($1, 3), $2}' > "$d/o.rows"
    "$dd" --debug-info "$d/o.$t" | awk '/DW_TAG/ {i = /inlined_subroutine/} i && /low_pc/ {gsub(/[^0-9a-fx]/, "", $2); lo = "x" substr($2, 3)}
      i && /high_pc/ {gsub(/[^0-9a-fx]/, "", $2); print lo, "x" substr($2, 3)}' > "$d/o.copies"
    b=`awk 'NR == FNR {lo[NR] = $1; hi[NR] = $2; n = NR; next} $2 > 11 {for (i = 1; i <= n; i++) if (lo[i] <= $1 && $1 < hi[i]) print $1, $2}' "$d/o.copies" "$d/o.rows"`
    n=`wc -l < "$d/o.copies"`
    [ -z "$b" ] && [ "$n" -ge 5 ] || { cat "$d/o.copies"; echo "FAIL $name: $t: $n copies, rows of another's code in them: $b"; exit 1; }
  fi
done

# the 32-bit targets, linked: addresses of 4 bytes in the target's order, a unit whose range is its code,
# and no thumb bit in either
for t in rv32 mips t32a i386; do
  mc -t $t -os linux -g "$d/y.c" -o "$d/y.$t"
  mc -t $t -os linux -g "$d/l.c" -o "$d/l.$t"
  if [ -n "$dd" ]; then
    for f in y l; do
      "$dd" --verify "$d/$f.$t" > "$d/v$f.$t" 2>&1 || { cat "$d/v$f.$t"; echo "FAIL $name: $t $f --verify"; exit 1; }
      "$dd" --debug-info "$d/$f.$t" > "$d/i$f.$t" 2>&1
      grep -q 'addr_size = 0x04' "$d/i$f.$t" || { echo "FAIL $name: $t's addresses are not 4 bytes"; exit 1; }
      m=`"$ho/love" nm "$d/$f.$t" | awk '$3 == "main" {print $1}' | sed 's/^0*//'`
      [ $t = t32a ] && m=`printf %x $(( 0x$m / 2 * 2 ))`
      # the unit's ranges, one a section of code: main in one of them
      r=`sed -n '/DW_AT_ranges/,/))$/ s/.*\[0x\([0-9a-f]*\), 0x\([0-9a-f]*\)).*/\1 \2/p' "$d/i$f.$t"`
      in=
      set -- $r
      while [ $# -ge 2 ]; do
        [ -n "$m" ] && [ `printf %d 0x$1` -le `printf %d 0x$m` ] && [ `printf %d 0x$m` -lt `printf %d 0x$2` ] && in=1
        shift 2
      done
      [ -n "$in" ] || { cat "$d/i$f.$t" | head -30; echo "FAIL $name: $t's unit does not cover main ($m in $r)"; exit 1; }
      "$dd" --debug-line "$d/$f.$t" | grep -q "^0x0*$m " || { echo "FAIL $name: $t has no line row at main"; exit 1; }
    done
  fi
done

# without -g no debug section; strip -g takes them
mc -c "$d/u.c" -o "$d/u0.o"
mc -t x64 -os linux -c "$d/t.c" -o "$d/t0.o"
mc -os linux "$d/t0.o" "$d/u0.o" -o "$d/two0"
"$ho/love" readelf -S "$d/two0" | grep -q debug && { echo "FAIL $name: a link without -g lays debug"; exit 1; }
"$ho/love" strip -g -o "$d/two.s" "$d/two.x64" || { echo "FAIL $name: strip -g"; exit 1; }
"$ho/love" readelf -S "$d/two.s" | grep -q debug && { echo "FAIL $name: strip -g leaves debug"; exit 1; }

if [ -n "$gdb" ] && [ "`uname -m`" = x86_64 ]; then
  ( cd "$d" && "$gdb" -q -batch -nx -ex 'break u.c:2' -ex 'break t.c:6' -ex 'info scope twice' -ex run -ex continue -ex bt -ex finish ./two.x64 ) > "$d/gdb.out" 2>&1
  grep -q 'Breakpoint 2, dist (p=.*, k=.*) at .*t.c:6' "$d/gdb.out" && grep -q 'Breakpoint 1, twice (v=.*) at .*u.c:2' "$d/gdb.out" \
    || { cat "$d/gdb.out"; echo "FAIL $name: gdb by line"; exit 1; }
  grep -q 'Symbol v is' "$d/gdb.out" || grep -q 'No locals' "$d/gdb.out" || grep -q 'contains no locals' "$d/gdb.out" \
    || { cat "$d/gdb.out"; echo "FAIL $name: gdb finds no scope for twice"; exit 1; }
  grep -q '^#1  0x[0-9a-f]* in main () at .*t.c:' "$d/gdb.out" && grep -q '^0x[0-9a-f]* in main () at .*t.c:' "$d/gdb.out" \
    || { cat "$d/gdb.out"; echo "FAIL $name: gdb's bt and finish by .debug_frame"; exit 1; }
  ( cd "$d" && "$gdb" -q -batch -nx -ex 'ptype head' -ex 'ptype struct a' -ex 'ptype uu' -ex 'ptype y' -ex 'ptype fp' \
      -ex 'print head' -ex 'print cnt' -ex 'print bb.k' ./y.x64 ) > "$d/gdby.out" 2>&1
  for w in 'struct node \*nx;' 'struct b \*pb;' 'char c\[4\];' 'type = int (struct node \*, unsigned long)' \
           'type = long (\*)(' '= {v = 7, nx = 0x0}' '= 3$' '= 4$'; do
    grep -q "$w" "$d/gdby.out" || { cat "$d/gdby.out"; echo "FAIL $name: gdb's types: $w"; exit 1; }
  done
  ( cd "$d" && "$gdb" -q -batch -nx -ex 'break l.c:9' -ex 'break l.c:11' -ex 'break l.c:14' -ex run \
      -ex 'echo A\n' -ex 'print x' -ex 'print z' -ex 'print by.b' -ex 'print n' -ex 'print k' -ex 'print i' -ex continue -ex 'echo B\n' -ex 'print x' -ex 'print cnt' -ex 'print n' \
      -ex continue -ex 'echo C\n' -ex 'print x' -ex 'print v[0]' -ex 'up' -ex 'print s.b' \
      -ex 'break *al' -ex 'break l.c:19' -ex continue -ex 'echo D\n' -ex 'print b' -ex continue -ex 'echo E\n' -ex 'print p' ./l.x64 ) > "$d/gdbl.out" 2>&1
  l=`sed -n 's/^\([A-E]\)$/\1/p; s/^\$[0-9]* = //p' "$d/gdbl.out" | tr '\n' ' '`
  [ "$l" = 'A 200 "abc" 22 5 100 0 B 9 41 5 C 5 77 22 D 7 E 42 ' ] || { cat "$d/gdbl.out"; echo "FAIL $name: gdb's locals: $l"; exit 1; }
  ( cd "$d" && "$gdb" -q -batch -nx -ex 'break opq' -ex run -ex bt -ex 'up' -ex 'print t' -ex continue -ex continue -ex bt -ex up -ex up -ex 'print u' \
      -ex continue -ex bt ./i.x64 ) > "$d/gdbi.out" 2>&1
  l=`sed -n 's/^#\([0-9]\)  *\(0x[0-9a-f]* in \)\{0,1\}\([a-z]*\) (.*i\.c:\([0-9]*\)$/\1\3:\4/p; s/^\$[0-9]* = //p' "$d/gdbi.out" | tr '\n' ' '`
  [ "$l" = '0opq:3 1add:5 2main:14 1add:5 15 0opq:3 1add:5 2both:9 3main:15 1add:5 2both:9 <optimized out> 0opq:3 1main:16 ' ] \
    || { cat "$d/gdbi.out"; echo "FAIL $name: gdb's inlined copies: $l"; exit 1; }
else
  gate_partly "$name: no gdb on x64 here, its session skipped"
fi
cat > "$d/fd.c" <<'EOF'
__attribute__((noinline)) int lf(int x) { return x + 1; }
int (*volatile lp)(int) = lf;
__attribute__((noinline)) double mid(double a, double b, int n) {
  volatile int q[3] = {11, 22, 33};
  int u = n + 1, v = n * 3, w = n ^ 5, x = n - 7, y = n | 64, z = n << 2;
  double s = a, t = b;
  for (int i = 0; i < 2; i++) { s += lp((int)t); t += s * b; u += lp(v); v += lp(w); w += x; x += lp(y); y += z; z += lp(u); }
  return s + t + u + v + w + x + y + z + q[n & 1]; }
__attribute__((noinline)) double top(double a, int n) {
  int u = lp(n), v = lp(u * 3), w = lp(v * 5), x = lp(w + 7), y = lp(x + u), z = lp(y + v);
  double k = a * lp(2), j = k * 5, r = mid(a, 2, n);
  return r + k + j + lp(u) + v + lp(w) + x + lp(y) + z + u + w + y; }
int main(void) { return (int)top(1.5, 9); }
EOF
# top's callee-saved registers, in lf under mid, are those at mid's entry, and mid's local reads: regs RUN DIR TARGET REGS..
regs() {
  run=$1; b=$2; t=$3; shift 3; r="$*"
  pr=; for x in $r; do pr="$pr -ex p/x\$$x"; done
  $run fd gdbd -ex 'break *mid' -ex continue -ex 'delete' -ex 'echo A\n' $pr -ex 'break *lf' -ex continue -ex 'up' -ex 'echo Q\n' -ex 'print q[1]' -ex 'up' -ex 'echo B\n' $pr -ex 'info symbol $pc'
  sed -n '/^A$/,/^Q$/ s/^\$[0-9]* = //p' "$b/gdbd" > "$b/ra"; sed -n '/^B$/,$ s/^\$[0-9]* = //p' "$b/gdbd" > "$b/rb"
  l=`sed -n '/^Q$/,/^B$/ s/^\$[0-9]* = //p' "$b/gdbd"`
  [ "$l" = 22 ] || { cat "$b/gdbd"; fail "$t's local in a frame that saves registers: $l"; }
  n=`sort -u "$b/ra" | wc -l`
  [ $n -ge 4 ] || { cat "$b/gdbd"; fail "$t's callee-saved registers are alike, $n values"; }
  [ `wc -l < "$b/ra"` = `echo $r | wc -w` ] && cmp -s "$b/ra" "$b/rb" && grep -q '^top + ' "$b/gdbd" \
    || { cat "$b/gdbd"; fail "$t's callee-saved registers through mid's frame"; }
}
# the same on a64, rv64, rv32, mips, arm and i386, under qemu's user stub
for t in a64 rv64 rv32 mips t32a i386; do
  case $t in a64) q=qemu-aarch64;; rv64) q=qemu-riscv64;; rv32) q=qemu-riscv32;; t32a) q=qemu-arm;; i386) q=qemu-i386;; *) q=qemu-mips;; esac
  [ -f "$d/two.$t" ] || mc -t $t -os linux -g "$d/t.c" "$d/u.c" -o "$d/two.$t"
  if [ -z "$gdb" ] || ! command -v $q > /dev/null 2>&1 || ! "$gdb" -q -batch -nx -ex "file $d/two.$t" -ex 'info line main' 2>/dev/null | grep -q 'Line 9'; then
    gate_partly "$name: no gdb or $q for $t, its session skipped"; continue
  fi
  # ses PROGRAM OUT gdb-args..
  ses() {
    sp=$1; so=$2; shift 2
    ( cd "$d" && rm -f q.sock && { $q -g q.sock ./$sp > /dev/null 2>&1 & }
      n=0; while [ ! -S q.sock ] && [ $n -lt 50 ]; do sleep 0.1; n=`expr $n + 1`; done
      $tmo ${tmo:+60} "$gdb" -q -batch -nx -ex "file $sp" -ex 'target remote q.sock' "$@" ) > "$d/$so" 2>&1 < /dev/null
  }
  ses two.$t gdbt.$t -ex 'break *twice' -ex 'break t.c:6' -ex continue -ex bt -ex continue -ex bt -ex finish -ex 'print $pc' -ex kill
  grep -q 'Breakpoint 2, dist (p=.*, k=.*) at .*t.c:6' "$d/gdbt.$t" && grep -q 'Breakpoint 1, twice (v=1) at .*u.c:[12]' "$d/gdbt.$t" \
    && grep -q '^#1  0x[0-9a-f]* in main () at .*t.c:' "$d/gdbt.$t" && grep -q '^0x[0-9a-f]* in main () at .*t.c:' "$d/gdbt.$t" \
    || { cat "$d/gdbt.$t"; echo "FAIL $name: $t's gdb, by line, bt and finish"; exit 1; }
  ses l.$t gdbl.$t -ex 'break l.c:9' -ex 'break l.c:11' -ex 'break l.c:14' -ex continue \
      -ex 'echo A\n' -ex 'print x' -ex 'print z' -ex 'print by.b' -ex 'print n' -ex 'print k' -ex 'print i' -ex continue -ex 'echo B\n' -ex 'print x' -ex 'print cnt' -ex 'print n' \
      -ex continue -ex 'echo C\n' -ex 'print x' -ex 'print v[0]' -ex 'up' -ex 'print s.b' \
      -ex 'break *al' -ex 'break l.c:19' -ex continue -ex 'echo D\n' -ex 'print b' -ex continue -ex 'echo E\n' -ex 'print p' -ex kill
  l=`sed -n 's/^\([A-E]\)$/\1/p; s/^\$[0-9]* = //p' "$d/gdbl.$t" | tr '\n' ' '`
  [ "$l" = 'A 200 "abc" 22 5 100 0 B 9 41 5 C 5 77 22 D 7 E 42 ' ] || { cat "$d/gdbl.$t"; echo "FAIL $name: $t's gdb's locals: $l"; exit 1; }
  case $t in t32a) r='r4 r5 r6 r7 r8 r9 r10 d8 d9 d10 d11 d12 d13 d14 d15';; i386) r='ebx ebp esi edi';; *) continue;; esac
  mc -t $t -os linux -g "$d/fd.c" -o "$d/fd.$t"; mkdir -p "$d/$t"
  user() { sp=$1; so=$2; shift 2; ses $sp.$t $t/$so "$@" -ex kill; }
  regs user "$d/$t" $t $r
done
# the thumbs, on a board under qemu-system-arm: by line, bt, finish and the locals, and d8-d15 given back to the caller
have() { command -v $1 > /dev/null 2>&1; }
. test/gate/thumbrt.sh
if [ -n "$gdb" ] && have arm-none-eabi-gcc && have arm-none-eabi-ld && have qemu-system-arm \
   && "$gdb" -q -batch -nx -ex 'set architecture armv7e-m' 2>&1 | grep -q 'set to "armv7e-m"'; then
  for t in t16 t32 t32sp; do
    b=$d/$t; mkdir -p "$b"; thumb_board $t "$b"
    for p in two l fd; do
      case $p in two) c="$d/t.c $d/u.c";; *) c=$d/$p.c;; esac
      o=
      for f in $c; do x=$b/`basename $f .c`.o; mc -t $t -g -Dmain=run -c $f -o $x; o="$o $x"; done
      arm-none-eabi-ld -T "$b/link.ld" "$b/start.o" $o "$lg" -o "$b/$p.elf" || fail "$t's $p links"
    done
    # board PROGRAM OUT gdb-args..
    board() {
      sp=$1; so=$2; shift 2
      ( cd "$b" && rm -f q.sock && { qemu-system-arm -M $mach -semihosting -nographic -S -gdb unix:q.sock,server=on,wait=off -kernel $sp.elf > /dev/null 2>&1 < /dev/null & }
        n=0; while [ ! -S q.sock ] && [ $n -lt 50 ]; do sleep 0.1; n=`expr $n + 1`; done
        $tmo ${tmo:+60} "$gdb" -q -batch -nx -ex "file $sp.elf" -ex 'target remote q.sock' "$@" -ex kill ) > "$b/$so" 2>&1 < /dev/null
    }
    board two gdbt -ex 'break *twice' -ex 'break t.c:6' -ex continue -ex bt -ex continue -ex bt -ex finish
    grep -q 'Breakpoint 2, dist (p=.*, k=.*) at .*t.c:6' "$b/gdbt" && grep -q 'Breakpoint 1, twice (v=1) at .*u.c:[12]' "$b/gdbt" \
      && grep -q '^#1  0x[0-9a-f]* in run () at .*t.c:' "$b/gdbt" && grep -q '^0x[0-9a-f]* in run () at .*t.c:' "$b/gdbt" \
      || { cat "$b/gdbt"; fail "$t's gdb, by line, bt and finish"; }
    board l gdbl -ex 'break l.c:9' -ex 'break l.c:11' -ex 'break l.c:14' -ex continue \
      -ex 'echo A\n' -ex 'print x' -ex 'print z' -ex 'print by.b' -ex 'print n' -ex 'print k' -ex 'print i' -ex continue -ex 'echo B\n' -ex 'print x' -ex 'print cnt' -ex 'print n' \
      -ex continue -ex 'echo C\n' -ex 'print x' -ex 'print v[0]' -ex 'up' -ex 'print s.b' \
      -ex 'break *al' -ex 'break l.c:19' -ex continue -ex 'echo D\n' -ex 'print b' -ex continue -ex 'echo E\n' -ex 'print p'
    l=`sed -n 's/^\([A-E]\)$/\1/p; s/^\$[0-9]* = //p' "$b/gdbl" | tr '\n' ' '`
    [ "$l" = 'A 200 "abc" 22 5 100 0 B 9 41 5 C 5 77 22 D 7 E 42 ' ] || { cat "$b/gdbl"; fail "$t's gdb's locals: $l"; }
    [ $t = t16 ] && r='r4 r5 r6 r7' || r='r4 r5 r6 r7 r8 r9 r10 d8 d9 d10 d11 d12 d13 d14 d15'
    regs board "$b" $t $r
  done
else
  gate_partly "$name: no gdb for arm, arm-none-eabi toolchain or qemu-system-arm, the thumbs' sessions skipped"
fi
# gcc's rv64 object: its unwind rows and dwarf hold label differences the link settles once it has
# shortened the calls. ours, laid where GNU ld's is, reads the same
if [ -n "$dd" ] && have riscv64-linux-gnu-gcc && have riscv64-linux-gnu-ld; then
  cat > "$d/r.c" <<'EOF'
/* unwind rows a short, a one-byte and a two-byte advance apart, and values tracked across them */
int far(int (*f)(int), int n) {
  volatile char x[300];
  if (n < 0) { for (int i = 0; i < 300; i++) x[i] = i * i / 3 % 7; for (int i = 0; i < 300; i++) x[i] += i * 11 / 5; return x[7]; }
  int r = f(n);
  for (int i = 0; i < r; i++) x[i] = r / (i + 1) % 5 + n * i;
  return r + f(r) + x[0];
}
static __attribute__((noinline)) int one(int v) { return v + 1; }
__attribute__((noinline)) int two(int a, int b) { int s = 0; for (int i = a; i < b; i++) { int k = far(one, i); s += k * i; if (s > 99) s -= one(k); } return s; }
int main(void) { return two(1, 3); }
void _start(void) { main(); for (;;); }
EOF
  : > "$d/r.rel"
  for o in 0 2; do
    riscv64-linux-gnu-gcc -march=rv64g -O$o -g -w -ffreestanding -fno-pie -fno-stack-protector -fno-reorder-functions \
      -fno-asynchronous-unwind-tables -fno-unwind-tables -c -o "$d/r.o" "$d/r.c" || fail "gcc's rv64 object"
    riscv64-linux-gnu-readelf -rW "$d/r.o" >> "$d/r.rel"
    mc -t rv64 -g -nostdlib -o "$d/r.ours" "$d/r.o"
    at=`riscv64-linux-gnu-nm -n "$d/r.ours" | sed -n 's/ [Tt] .*//p' | head -n 1`
    riscv64-linux-gnu-ld --no-relax-gp -Ttext 0x$at -o "$d/r.gnu" "$d/r.o" || fail "GNU ld's link of the rv64 object"
    for x in ours gnu; do "$dd" --debug-info --debug-line --debug-frame "$d/r.$x" | sed 1d > "$d/r.$x.txt"; done
    grep -q DW_CFA_advance_loc2 "$d/r.gnu.txt" || [ $o = 2 ] || fail "the rv64 object has no two-byte advance"
    cmp -s "$d/r.ours.txt" "$d/r.gnu.txt" || { diff "$d/r.gnu.txt" "$d/r.ours.txt" | head -20; fail "gcc's rv64 object at -O$o: our link's dwarf is not GNU ld's"; }
  done
  for k in SET6 SUB6 SET8 SUB8 SET16 SUB16 SET_ULEB128 SUB_ULEB128; do
    grep -q "R_RISCV_$k " "$d/r.rel" || fail "gcc's rv64 objects hold no $k"
  done
  # a difference past its field refuses
  printf '%s\n' .text a: '.space 200' b: ret .data '.reloc ., R_RISCV_SET_ULEB128, b' '.reloc ., R_RISCV_SUB_ULEB128, a' '.byte 0' > "$d/ru.s"
  riscv64-linux-gnu-gcc -c -o "$d/ru.o" "$d/ru.s" || fail "the uleb128 object"
  "$ho/love" mooncc -t rv64 -shared -o "$d/ru.so" "$d/ru.o" > "$d/ru.log" 2>&1 && fail "a uleb128 past its field was laid"
  grep -q link-range "$d/ru.log" || { cat "$d/ru.log"; fail "a uleb128 past its field: not refused by range"; }
else
  gate_partly "$name: no riscv64-linux-gnu-gcc and ld, gcc's rv64 dwarf by our link skipped"
fi
echo "dwarf: two units on x64 a64 rv64 rv32 verified, gdb breaks by line in each and unwinds, reads types, globals, locals and inlined copies; on mips, arm, i386 and the thumbs' boards too, less the copies; every function of raster.c has an fde; gcc's rv64 dwarf and unwind rows by our link are GNU ld's"
