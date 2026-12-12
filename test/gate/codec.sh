#!/bin/sh
# test/gate/codec.sh -- the riscv or aarch64 table both ways (test/holo/ARCHcodec.l): every test/cc
# file compiled by mooncc at -O0 and -O2, and by clang when it targets ARCH, its .text cut out by
# llvm-objcopy or objcopy (ours copies linked images only); each word decoded by its row and laid
# back by the same row must come back. the objects are objdump.sh's when it ran to its end, else
# compiled here; rvgas.sh and a64gas.sh read them after. skips with neither objcopy.
# usage: codec.sh LOVE OUTDIR rv64|a64      (from the repo root; LOVE is a word list, not a path)
. test/gate/skip.sh
set -u
love=$1 ho=$2 t=$3
case $t in
  rv64) a=rv n=rvcodec ct="--target=riscv64-linux-gnu -march=rv64gc"
        hl="src/love/holo/rv64.l" ;;
  a64) a=a6 n=a64codec ct="--target=aarch64-linux-gnu"
       hl="src/love/holo/a64.l src/love/holo/rv64.l" ;;
  *) echo "codec.sh: no target $t"; exit 2 ;;
esac
oc=
for c in llvm-objcopy objcopy; do command -v $c > /dev/null 2>&1 && { oc=$c; break; }; done
[ -n "$oc" ] || gate_skip "test/holo/$n: no objcopy, skipped"
d=$ho/.$n
rm -rf $d && mkdir -p $d
s=$ho/.objdump
[ -s $s/all ] || s=
cl=
[ -z "$s" ] && command -v clang > /dev/null 2>&1 \
  && echo 'int f(void){return 0;}' | clang $ct -x c -c -o $d/probe.o - 2> /dev/null && cl=1
. test/gate/jobs.sh
jobs_for 512
# one object, objdump.sh's or compiled by CMD.., its .text cut and listed in its file's $d/$b.p
take() {
  x=$1 y=$2; shift 2
  if [ -n "$s" ]; then
    [ -s $s/$y.o ] && { ln -f $s/$y.o $x.o 2> /dev/null || cp $s/$y.o $x.o; } || return 0
  else
    "$@" -o $x.o $f > /dev/null 2>&1 || return 0
  fi
  $oc -O binary -j .text $x.o $x.bin > /dev/null 2>&1 && [ -s $x.bin ] && echo $x.bin >> $d/$b.p
  return 0
}
one() {
  f=$1 b=${1##*/}; b=${b%.c}
  : > $d/$b.p
  for o in 0 2; do
    take $d/$b.m.$o $b.$a.$o $love cc -t $t -O$o -c
    { [ -n "$s" ] || [ -n "$cl" ]; } && take $d/$b.c.$o $b.${a}clang.$o clang $ct -c -O$o
  done
}
for f in test/cc/*.c; do jobs_each one $f; done
wait
for f in test/cc/*.c; do b=${f##*/}; cat $d/${b%.c}.p; done > $d/pairs
[ -s $d/pairs ] || { echo "test/holo/$n: no object cut, nothing judged"; exit 1; }
{ cat src/love/holo/holo.l src/love/holo/x64.l $hl src/love/holo/dialect.l src/love/holo/decode.l
  sed "s|@PAIRS@|$d/pairs|" test/holo/$n.l
} | $love
