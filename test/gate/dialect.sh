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
  echo "$d/att/$b.s $d/intel/$b.s" >> $d/$b.p
}
for f in test/cc/*.c; do jobs_each one $f; done
wait
for f in test/cc/*.c; do b=${f##*/}; cat $d/${b%.c}.p; done > $d/pairs
# modified symbols through mooncc's assembler: the relocations gas lays, offset to addend
if command -v as > /dev/null 2>&1 && command -v readelf > /dev/null 2>&1; then
  printf '%s\n' '.text' 'movl %fs:tls@tpoff, %edx' 'movl $1, %fs:tls@tpoff' 'addl %fs:a@tpoff(,%rdi,4), %eax' \
    'movl %fs:12+a@tpoff, %eax' 'addq $8+a@tpoff, %rax' 'movq ex@gottpoff(%rip), %rax' \
    'movzbl %fs:c@tpoff, %eax' 'movq %rax, %fs:l@tpoff' \
    'movq g@GOTPCREL(%rip), %rax' 'movl g@GOTPCREL(%rip), %r9d' 'movq g+8@GOTPCREL(%rip), %rcx' \
    'call *f@GOTPCREL(%rip)' 'jmp *f@GOTPCREL(%rip)' 'pushq g@GOTPCREL(%rip)' 'xorq g@GOTPCREL(%rip), %rax' \
    'testl %eax, g@GOTPCREL(%rip)' 'addq %rax, g@GOTPCREL(%rip)' 'leaq g@GOTPCREL(%rip), %rcx' \
    'movw g@GOTPCREL(%rip), %ax' 'movzbl g@GOTPCREL(%rip), %eax' 'cmpl $1, g@GOTPCREL(%rip)' \
    'movl $1, g@GOTPCREL(%rip)' 'leaq f@PLT(%rip), %rax' 'call f@PLT' 'jmp f@PLT' 'jne f@PLT' \
    'movabsq $g, %rax' 'movabsq $g-1, %rcx' 'movabs g+8, %eax' 'movabs %al, g' > $d/mod.s
  as --64 -o $d/mod.gas.o $d/mod.s && $love mooncc -c $d/mod.s -o $d/mod.moon.o || exit 1
  for o in gas moon; do readelf -rW $d/mod.$o.o | awk '/R_X86/ {print $1, $3, $5, $6, $7}' | sort > $d/mod.$o.r; done
  cmp -s $d/mod.gas.r $d/mod.moon.r || { echo "FAIL test/holo/dialect: modified symbols' relocations"; diff $d/mod.gas.r $d/mod.moon.r; exit 1; }
  echo "test/holo/dialect: $(wc -l < $d/mod.gas.r) modified symbols' relocations as gas lays them"
  # utf-8 names, bare in at&t and quoted in intel: the symbols gas lays
  as --64 -o $d/ucn.gas.o $d/att/138-ucn.s && $love mooncc -c $d/intel/138-ucn.s -o $d/ucn.moon.o || exit 1
  for o in gas moon; do readelf -sW $d/ucn.$o.o | awk '$4 != "FILE" && $4 != "SECTION" && NR > 3 {print $3, $4, $5, $8}' | sort > $d/ucn.$o.s; done
  cmp -s $d/ucn.gas.s $d/ucn.moon.s || { echo "FAIL test/holo/dialect: utf-8 names' symbols"; diff $d/ucn.gas.s $d/ucn.moon.s; exit 1; }
  # what gcc's kernel output leans on: local commons' type and size, a link-order section per
  # symbol it follows, a `#` in a string past an escaped quote
  printf '%s\n' '.text' '.globl f' '.type f, @function' 'f: ret' '.size f, .-f' 'g: ret' \
    '.section __pfe,"awo",@progbits,f' '.quad f' '.section __pfe,"awo",@progbits,g' '.quad g' \
    '.section .rodata' '.string "\"a#b"' '.local lc' '.comm lc,8,8' '.lcomm lb,4' > $d/kobj.s
  as --64 -o $d/kobj.gas.o $d/kobj.s && $love mooncc -c $d/kobj.s -o $d/kobj.moon.o || exit 1
  for o in gas moon; do
    { readelf -sW $d/kobj.$o.o | awk '$4 != "FILE" && $4 != "SECTION" && NR > 3 {print $3, $4, $5, $8}' | sort
      readelf -SW $d/kobj.$o.o | sed 's/\[ */[/' | awk '{n[$1] = $2} $2 == "__pfe" {p[$1] = $9} END {for (i in p) print "__pfe", n["[" p[i] "]"]}' | sort
      objcopy -O binary -j .rodata $d/kobj.$o.o /dev/stdout | od -An -tx1; } > $d/kobj.$o.t
  done
  cmp -s $d/kobj.gas.t $d/kobj.moon.t || { echo "FAIL test/holo/dialect: commons, link-order sections, strings"; diff $d/kobj.gas.t $d/kobj.moon.t; exit 1; }
fi
{ cat src/love/holo/holo.l src/love/holo/x64.l src/love/holo/dialect.l
  sed "s|@PAIRS@|$d/pairs|" test/holo/dialect.l
} | $love
