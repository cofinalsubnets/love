#!/bin/sh
# moon-parity.sh -- one C feature per row, every mooncc target per column: which lanes
# exist where. doc/misc/moon-c-gaps.md's parity table is this script's output, and
# `moon-parity.sh check` holds the doc to it. a lane x64 has and rv64 lacks is invisible
# to a single-target sweep (moon-sweep.sh) and to gcc (moon-reject.sh).
#
# three verdicts per cell:
#   ok       -- an object came out, referencing nothing the probe did not declare.
#   rt.c     -- an object came out that calls into the compiler runtime,
#               src/apps/moon/lib/rt.c: an undefined symbol the probe never declared,
#               so libgcc spellings (__divti3, __muldc3) count as well as __aeabi_.
#   —        -- refused; `moon-parity.sh why` prints the cause.
#
# the symbols come from `love nm -u` (holo's ELF reader), one wake over every object.
# a cell is a compile, not a run: `ok` says the lane exists, not that it is right --
# test_cts and the cross gates say that.
# thumb2sp is its own column: its SP-only FPU (the Playdate's STM32F746) softens f64 to
# __aeabi_* where thumb2's fpv5-d16 does it in hardware. arm is thumb2's code hosted on
# linux (-t thumb2 -os linux, or -t arm), its own column for the lanes a hosted link alone reaches.
#
# usage: moon-parity.sh [table | check | why]
#   table  (default) the markdown table, ready to paste into doc/misc/moon-c-gaps.md
#   check  diff the measured matrix against the table the doc carries; nonzero on drift
#   why    every refusal with the cause the compiler gave, and every call-out with its symbol
set -e

# mooncc and the kore tools are love's own verbs (the layered bake); MOONCC/KORE still override.
# `env`, not a bare assignment prefix: $mc expands AFTER assignment-recognition, so a
# literal `LOVE_NO_IMAGE=` in the expansion would run as a command name.
love=${LOVE:-b/love}
mc=${MOONCC:-env LOVE_NO_IMAGE= $love mooncc}
kore=${KORE:-env LOVE_NO_IMAGE= $love}
doc=${DOC:-doc/misc/moon-c-gaps.md}
mode=${1:-table}
d=${TMPDIR:-/tmp}/moon-parity.$$
[ -x "$love" ] || { echo "moon-parity: no $love -- run make host"; exit 0; }
mkdir -p "$d"
trap 'rm -rf "$d"' EXIT

targets='x64 a64 rv64 thumb2 thumb2sp thumb1 arm'

# p LABEL SOURCE [DECLARED..] -- one feature, compiled on every target. LABEL is the
# doc's row spelling and the join key; keep the two identical or `check` reports drift
# that is only a rename. DECLARED names the externs the SOURCE itself declares, which
# are undefined symbols that mean nothing about the lane; anything else undefined is
# the borrow.
n=0
p() {
  n=$((n+1))
  printf '%s\n' "$2" > "$d/p$n.c"
  printf '%s' "$1" > "$d/p$n.label"
  shift 2
  : > "$d/p$n.allow"
  for s in "$@"; do printf '%s\n' "$s" >> "$d/p$n.allow"; done
  for t in $targets; do
    if $mc -t "$t" -c "$d/p$n.c" -o "$d/p$n.$t.o" 2>"$d/p$n.$t.log"; then
      printf 'ok' > "$d/p$n.$t.v"
      printf '%s\n' "$d/p$n.$t.o" >> "$d/objs"
    else printf '%s' '—' > "$d/p$n.$t.v"; fi
  done
}

# --- the probes. Each is the smallest program that reaches ONE lane, and each
# DEFINES what it exercises: a bare prototype compiles on every target and would
# score a lane that is not there (doc/misc/moon-c-gaps, the 16B-return trap).
p '`__int128`' \
'unsigned __int128 f(unsigned long a,unsigned long b){return (unsigned __int128)a*b;}'
p '`_Complex` arithmetic' \
'_Complex double f(_Complex double a,_Complex double b){return a*b;}'
p 'variable-length array' \
'int f(int n){int a[n];a[0]=1;return a[0];}'
p 'by-value composite arg, ≤16B, registers free' \
'typedef struct{int a,b,c,d;}S; static int t(S s){return s.a+s.d;} int g(void){S s={1,2,3,4};return t(s);}'
p 'by-value composite arg, MEMORY class' \
'typedef struct{long a[10];}S; static int t(S s){return (int)s.a[9];} int g(void){S s={{0}};return t(s);}'
p 'composite passed at a variadic call site' \
'typedef struct{int a,b;}S; int v(int n,...); int g(void){S s={1,2};return v(1,s);}' v
p 'composite NAMED in a variadic parameter list' \
'typedef struct{int a,b;}S; int v(int n,S s,...){return s.a+n;}'
p 'va_arg of a composite, ≤16B all-int' \
'typedef struct{int a,b,c;}S; int v(int n,...){__builtin_va_list ap;__builtin_va_start(ap,n);S s=__builtin_va_arg(ap,S);__builtin_va_end(ap);return s.c+n;}'
p 'composite return, 16B all-int' \
'typedef struct{int a,b,c,d;}R; static R mk(int x){R r={x,x,x,x};return r;} int g(void){return mk(3).a;}'
p 'composite return, MEMORY class' \
'typedef struct{long a[10];}R; static R mk(long x){R r={{0}};r.a[9]=x;return r;} int g(void){return (int)mk(3).a[9];}'
p '`__builtin_bswap64`' \
'unsigned long long f(unsigned long long x){return __builtin_bswap64(x);}'
p '`__sync` spin-lock pair' \
'static volatile int L; int f(void){int o=__sync_lock_test_and_set(&L,1);__sync_lock_release(&L);return o;}'
p 'signed 64-bit `/` and `%`' \
'long long f(long long a,long long b){return a/b+a%b;}'
p '64-bit `*` and shifts' \
'long long f(long long a,int n){return (a*a)+(a<<n)+(a>>n);}'
p '`double`/`float` arithmetic' \
'double f(double a,double b){return a*b/(a+b);} float g(float a,float b){return a*b/(a+b);}'

# --- ONE wake over every object the sweep laid: `love nm -u` prints the undefined
# symbols of each, under a `path:` header. An object whose every lane is ours shows
# its header and no rows, which is the answer, not a silence.
if [ -s "$d/objs" ]; then
  # shellcheck disable=SC2046
  $kore nm -u $(cat "$d/objs") 2>/dev/null > "$d/undef.txt" || true
  one=$(head -1 "$d/objs")
  awk -v one="$one" '
    /^\/.*:$/ { f=substr($0,1,length($0)-1); next }
    $1=="U" && NF==2 { print (f==""?one:f), $2 }
  ' "$d/undef.txt" > "$d/pairs.txt"
  while read -r f s; do
    b=${f##*/}; b=${b%.o}                 # p3.a64
    i=${b%%.*}; i=${i#p}                  # 3
    t=${b#*.}                             # a64
    grep -qx -- "$s" "$d/p$i.allow" 2>/dev/null && continue
    printf 'rt.c' > "$d/p$i.$t.v"
    printf '%s\n' "$s" >> "$d/p$i.$t.callout"
  done < "$d/pairs.txt"
fi

cell() { v=$(cat "$d/p$1.$2.v"); [ "$v" = ok ] && printf '✓' || printf '%s' "$v"; }

emit_table() {
  echo '| lane | x64 | a64 | rv64 | thumb2 | thumb2sp | thumb1 | arm |'
  echo '|---|:-:|:-:|:-:|:-:|:-:|:-:|:-:|'
  i=0
  while [ $i -lt $n ]; do
    i=$((i+1))
    printf '| %s | %s | %s | %s | %s | %s | %s | %s |\n' "$(cat "$d/p$i.label")" \
      "$(cell $i x64)" "$(cell $i a64)" "$(cell $i rv64)" \
      "$(cell $i thumb2)" "$(cell $i thumb2sp)" "$(cell $i thumb1)" "$(cell $i arm)"
  done
}

case "$mode" in
table) emit_table ;;

why)
  i=0
  while [ $i -lt $n ]; do
    i=$((i+1))
    for t in $targets; do
      v=$(cat "$d/p$i.$t.v")
      [ "$v" = ok ] && continue
      if [ "$v" = rt.c ]; then
        printf '  %-46s %-9s calls out to %s\n' "$(cat "$d/p$i.label")" "$t" \
          "$(tr '\n' ' ' < "$d/p$i.$t.callout")"
      else
        printf '  %-46s %-9s %s\n' "$(cat "$d/p$i.label")" "$t" \
          "$(sed 's/.*: //; s/ (in .*//' "$d/p$i.$t.log" | head -1)"
      fi
    done
  done
  ;;

check)
  emit_table > "$d/measured.md"
  # the doc's copy: the table opening `| lane |` through the first line that is not a row
  awk '/^\| lane \| x64 \|/{on=1} on && !/^\|/{exit} on' "$doc" > "$d/doc.md"
  [ -s "$d/doc.md" ] || { echo "moon-parity: no parity table found in $doc"; exit 1; }
  if diff -u "$d/doc.md" "$d/measured.md" > "$d/drift.txt"; then
    echo "moon-parity: $doc matches the compiler on $n lanes × 7 targets."
  else
    echo "moon-parity: DRIFT -- $doc disagrees with the compiler."
    echo "             -doc  +measured; regenerate with 'src/tools/moon-parity.sh table'."
    sed '1,2d' "$d/drift.txt"
    exit 1
  fi
  ;;

*) echo "usage: moon-parity.sh [table | check | why]"; exit 2 ;;
esac
