#!/bin/sh
# test/gate/decode.sh -- the x86 decoder (src/love/holo/decode.l) against objdump: every test/cc
# file compiled to an object at -O0 and -O2, its .text decoded by decode.l and disassembled by
# objdump, and the two must agree on every instruction boundary and mnemonic. objdump is the
# oracle for what the bytes say; test/holo/decode.l is the judge. skips without gcc or objdump.
#
# usage: decode.sh LOVE OUTDIR      (from the repo root; LOVE is a word list, not a path)
. test/gate/skip.sh
set -u
love=$1 ho=$2
command -v gcc > /dev/null 2>&1 || gate_skip "test/holo/decode: no gcc, skipped"
command -v objdump > /dev/null 2>&1 || gate_skip "test/holo/decode: no objdump, skipped"
command -v objcopy > /dev/null 2>&1 || gate_skip "test/holo/decode: no objcopy, skipped"
d=$ho/.decode
mkdir -p $d
. test/gate/jobs.sh
jobs_for 512
# one file's two objects, cut and disassembled, its pairs in $d/$b.p
one() {
  f=$1 b=${1##*/}; b=${b%.c}
  : > $d/$b.p
  for o in 0 2; do
    gcc -c -O$o -fno-asynchronous-unwind-tables -fno-stack-protector -o $d/$b.$o.o $f > /dev/null 2>&1 || continue
    objcopy -O binary -j .text $d/$b.$o.o $d/$b.$o.bin 2> /dev/null || continue
    objdump -d --no-show-raw-insn -j .text $d/$b.$o.o > $d/$b.$o.dis 2> /dev/null || continue
    echo "$d/$b.$o.bin $d/$b.$o.dis" >> $d/$b.p
  done
}
for f in test/cc/*.c; do jobs_each one $f; done
wait
for f in test/cc/*.c; do b=${f##*/}; cat $d/${b%.c}.p; done > $d/pairs
{ cat src/love/holo/holo.l src/love/holo/x64.l src/love/holo/dialect.l src/love/holo/decode.l
  sed "s|@PAIRS@|$d/pairs|" test/holo/decode.l
} | $love
