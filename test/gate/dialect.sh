#!/bin/sh
# test/gate/dialect.sh -- the x86 dialect lens (src/love/holo/dialect.l) against gcc's own two
# spellings: every test/cc file compiled with -masm=att and with -masm=intel must read to the
# same value. gcc is the oracle for what each dialect says; test/holo/dialect.l is the judge.
# skips without gcc.
#
# usage: dialect.sh LOVE OUTDIR      (from the repo root; LOVE is a word list, not a path)
. test/gate/skip.sh
set -u
love=$1 ho=$2
command -v gcc > /dev/null 2>&1 || gate_skip "test/holo/dialect: no gcc, skipped"
d=$ho/.dialect
mkdir -p $d/att $d/intel
: > $d/pairs
flags="-S -O0 -fno-asynchronous-unwind-tables -fno-stack-protector"
. test/gate/jobs.sh
jobs_for 512
# one file in both spellings, its pair in $d/$b.p
one() {
  f=$1 b=${1##*/}; b=${b%.c}
  : > $d/$b.p
  gcc $flags -masm=att -o $d/att/$b.s $f > /dev/null 2>&1 || return
  gcc $flags -masm=intel -o $d/intel/$b.s $f > /dev/null 2>&1 || return
  # a segment override (thread-local storage) is outside the lens: both readers refuse it
  grep -q '%fs:\|%gs:' $d/att/$b.s && return
  # so is the x87 stack (long double): the Intel reader has no st(i) and no TBYTE
  grep -q '%st\b\|fldt\|fstpt' $d/att/$b.s && return
  echo "$d/att/$b.s $d/intel/$b.s" >> $d/$b.p
}
for f in test/cc/*.c; do jobs_each one $f; done
wait
for f in test/cc/*.c; do b=${f##*/}; cat $d/${b%.c}.p; done > $d/pairs
{ cat src/love/holo/holo.l src/love/holo/x64.l src/love/holo/dialect.l
  sed "s|@PAIRS@|$d/pairs|" test/holo/dialect.l
} | $love
