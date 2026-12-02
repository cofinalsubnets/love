#!/bin/sh
# test/gate/softfp128.sh -- moonlibc's tf.c, the binary128 helpers, held bit-equal to a native
# binary128: the system cc's __float128 (its libgcc) here, and long double on aarch64 and
# riscv64 by their cross gcc under qemu. mooncc builds the same code on TFSTRUCT for x64, a64,
# rv64, rv32 and wasm, each printing the per-helper digests the native leg printed.
# usage: softfp128.sh OUTDIR LOVE
. test/gate/skip.sh
. test/gate/a64run.sh
. test/gate/cclib.sh
set -u

ho=$1
m=$2
d=$ho/softfp128
mkdir -p "$d"
rc=0
src=test/gate/softfp128.c
n=1000000      # the native legs

fail() { echo "FAIL $*" >&2; rc=1; }

# the reference: the system cc's __float128 (x64) or its long double, where either is binary128
cc=${CC:-cc}
ref=
if command -v "$cc" >/dev/null 2>&1 && "$cc" -O2 -w -I. -DREF -DREFQ -DTF=__float128 -o "$d/ref" $src 2>"$d/ref.err"; then
  "$d/ref" $n > "$d/ref.out" 2>&1 || fail "softfp128 under $cc: $(tail -1 "$d/ref.out")"
  echo "$cc __float128: $(tail -1 "$d/ref.out")"
  "$d/ref" > "$d/ref.dig" && ref=$d/ref.dig
else gate_partly "softfp128: $cc has no __float128, the native leg skipped"; fi

# long double is binary128 on aarch64 and riscv64: their cross gcc, under qemu
for a in aarch64 riscv64; do
  g=$a-linux-gnu-gcc
  command -v $g >/dev/null 2>&1 && command -v qemu-$a >/dev/null 2>&1 \
    || { gate_partly "softfp128: no $g or qemu-$a, the $a leg skipped"; continue; }
  $g -static -O2 -w -I. -DREF '-DTF=long double' -o "$d/$a" $src 2>"$d/$a.err" \
    || { fail "$g build of softfp128.c"; sed -n 1,5p "$d/$a.err"; continue; }
  qemu-$a "$d/$a" 200000 > "$d/$a.out" 2>&1 || fail "softfp128 on $a: $(tail -1 "$d/$a.out")"
  echo "$a long double: $(tail -1 "$d/$a.out")"
done

# mooncc's builds of the same code, on TFSTRUCT and the driver's own count: their digests are the reference's
[ -n "$ref" ] || gate_partly "softfp128: no reference digests, mooncc's legs only run"
a64_how "$m"
for t in x64 a64 rv64 rv32 wasm; do
  moonrun -t $t -I. $src "$d/m$t" > "$d/m$t.err" 2>&1 \
    || { fail "mooncc -t $t build of softfp128.c"; sed -n 1,5p "$d/m$t.err"; continue; }
  ok=1
  case $t in
  x64) "$d/m$t" > "$d/m$t.out" 2>&1 || ok=0 ;;
  a64) [ -n "$a64_via" ] || { gate_partly "softfp128: no a64 runner, the a64 leg skipped"; continue; }
       a64_one "$m" "$d/m$t" > "$d/m$t.out" 2>&1 || ok=0 ;;
  rv64|rv32) command -v qemu-riscv${t#rv} >/dev/null 2>&1 || { gate_partly "softfp128: no qemu-riscv${t#rv}, the $t leg skipped"; continue; }
       qemu-riscv${t#rv} "$d/m$t" > "$d/m$t.out" 2>&1 || ok=0 ;;
  wasm) command -v node >/dev/null 2>&1 || { gate_partly "softfp128: no node, the wasm leg skipped"; continue; }
       node src/inle/wasm/loader.js "$d/m$t" > "$d/m$t.out" 2>&1 || ok=0 ;;
  esac
  [ $ok = 1 ] || { fail "softfp128 -t $t: $(tail -1 "$d/m$t.out")"; continue; }
  if [ -n "$ref" ]; then
    # rv32 has no __int128: its digests are the reference's less the ti helpers
    if [ $t = rv32 ]; then grep -Ev '^(fixtfti|fixunstfti|floattitf|floatuntitf) ' "$ref" > "$d/ref.rv32"; r=$d/ref.rv32; else r=$ref; fi
    diff "$r" "$d/m$t.out" > "$d/m$t.diff" 2>&1 || { fail "softfp128 -t $t: digests part from the reference"; head -6 "$d/m$t.diff"; continue; }
  fi
  echo "mooncc -t $t: digests the reference's"
done

[ $rc -eq 0 ] && echo "softfp128: tf.c bit-exact against native binary128 on every leg built"
exit $rc
