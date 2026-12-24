#!/bin/sh
# test/gate/dialect.sh -- the x86 dialect lens (src/holo/dialect.l) against gcc's own two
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
  # what gcc's kernel output leans on: local commons' place, type and size, a link-order section per
  # symbol it follows, a `#` in a string past an escaped quote
  printf '%s\n' '.text' '.globl f' '.type f, @function' 'f: ret' '.size f, .-f' 'g: ret' \
    '.section __pfe,"awo",@progbits,f' '.quad f' '.section __pfe,"awo",@progbits,g' '.quad g' \
    '.section .rodata' '.string "\"a#b"' '.bss' 'bx: .zero 4' '.local lc' '.comm lc,8,8' '.lcomm lb,4' 'by: .zero 4' > $d/kobj.s
  as --64 -o $d/kobj.gas.o $d/kobj.s && $love mooncc -c $d/kobj.s -o $d/kobj.moon.o || exit 1
  for o in gas moon; do
    { readelf -sW $d/kobj.$o.o | awk '$4 != "FILE" && $4 != "SECTION" && NR > 3 {print $2, $3, $4, $5, $8}' | sort
      readelf -SW $d/kobj.$o.o | sed 's/\[ */[/' | awk '{n[$1] = $2} $2 == "__pfe" {p[$1] = $9} END {for (i in p) print "__pfe", n["[" p[i] "]"]}' | sort
      objcopy -O binary -j .rodata $d/kobj.$o.o /dev/stdout | od -An -tx1; } > $d/kobj.$o.t
  done
  cmp -s $d/kobj.gas.t $d/kobj.moon.t || { echo "FAIL test/holo/dialect: commons, link-order sections, strings"; diff $d/kobj.gas.t $d/kobj.moon.t; exit 1; }
  # an object's metadata as gas lays it: the file symbol, exported commons, .ident's .comment,
  # notes and thread templates typed by name, a thread-local reach by its symbol in code and in
  # -g's offsets, each section at its alignment in the file, .rela's info link
  printf '%s\n' '.file "a/b.c"' '.text' '.p2align 2' 'f: movl %fs:t@tpoff, %eax' 'movq e@GOTPCREL(%rip), %rax' 'call f' \
    '.data' '.byte 5' '.align 8' 'v: .quad 2' '.ident "X 1"' '.section .note.foo,"a"' '.byte 1' '.p2align 2' '.long 1' \
    '.section .tdata,"awT",@progbits' 's: .byte 3' '.section .tbss,"awT",@nobits' 't: .zero 4' '.section .rodata' '.byte 1' '.section .debug_info,"",@progbits' \
    '.long t@dtpoff, 0' '.quad s@dtpoff' '.long xt@dtpoff' \
    '.ident "Y"' '.comm a,4' '.comm b,24' '.comm c,100,64' '.comm d,3' '.local l' '.comm l,3' > $d/meta.s
  as --64 -o $d/meta.gas.o $d/meta.s && $love mooncc -c $d/meta.s -o $d/meta.moon.o || exit 1
  for o in gas moon; do
    { readelf -sW $d/meta.$o.o | awk 'NR > 3 && $4 != "SECTION" && $8 != "_GLOBAL_OFFSET_TABLE_" {print $2, $3, $4, $5, ($7 ~ /^[0-9]+$/ ? "in" : $7), $8}' | sort
      readelf -SW $d/meta.$o.o | sed 's/\[ */[/' | awk '$2 ~ /^\.(text|data|bss|comment|note\.foo|tdata|tbss|rodata|rela\.text)$/ {print $2, $3, ($3 == "NOBITS" || $3 == "RELA" ? "-" : $5), $6, $7, (NF == 11 ? $8 : "-"), $NF}' | sort
      readelf -rW $d/meta.$o.o | awk 'NF >= 5 && $1 ~ /^0/ {print $1, $3, $5, $6, $7}'
      readelf -x .comment $d/meta.$o.o | tail -n +3; } > $d/meta.$o.t
  done
  cmp -s $d/meta.gas.t $d/meta.moon.t || { echo "FAIL test/holo/dialect: file symbol, commons, .comment, notes, tls, offsets"; diff $d/meta.gas.t $d/meta.moon.t; exit 1; }
  # commons at link: one slot for a name two objects share, at its alignment; a definition wins
  printf '%s\n' '.text' '.globl seta' 'seta: movl $7, cb+4(%rip)' 'ret' '.comm cb,64,32' '.comm c1,1' > $d/cma.s
  printf '%s\n' '.text' '.globl getb' 'getb: movl cb+4(%rip), %eax' 'ret' '.comm cb,64,32' '.comm c2,4' > $d/cmb.s
  printf '%s\n' '#include <stdio.h>' 'void seta(void); int getb(void); extern char cb[64]; extern int c2; char c1 = 5;' \
    'int main(void) { seta(); c2 = 3; printf("%d %d %d %d\n", getb(), (int)((unsigned long)cb % 32), c1, c2); return 0; }' > $d/cmm.c
  $love mooncc $d/cma.s $d/cmb.s $d/cmm.c -o $d/cm || exit 1
  [ "$($d/cm)" = "7 0 5 3" ] || { echo "FAIL test/holo/dialect: commons at link"; $d/cm; exit 1; }
  # unwind and line rows as gas lays them: each .cfi_ op and advance width, two sections;
  # .loc's options, a row laid at the next instruction or at once by a view, a view read as data
  printf '%s\n' '.file 0 "/d" "u.c"' '.file 1 "u.c"' '.file 2 "sub/h.h"' '.text' 'f: .cfi_startproc' \
    '.loc 1 2 3' 'pushq %rbp' '.cfi_def_cfa_offset 16' '.cfi_offset %rbp, -16' '.loc 1 3 1 prologue_end' 'movq %rsp, %rbp' \
    '.cfi_def_cfa_register %rbp' '.cfi_remember_state' '.skip 70' '.loc 2 1 7 is_stmt 0 view .LVU1' \
    '.loc 2 1 9 discriminator 2 view .LVU2' '.cfi_offset 3, 8' '.cfi_rel_offset 12, -8' '.skip 300' '.cfi_escape 0x2e,0x10' \
    '.cfi_undefined 14' '.cfi_same_value 15' '.cfi_register 13, 3' '.cfi_val_offset 2, -24' '.loc 1 900 1 is_stmt 1' \
    '.skip 70000' '.cfi_restore 3' '.cfi_restore_state' '.cfi_def_cfa 7, 8' '.loc 1 4 2 epilogue_begin' 'ret' '.cfi_endproc' \
    '.section .text.unlikely,"ax",@progbits' 'g: .cfi_startproc' '.loc 1 9 1' 'subq $40, %rsp' '.cfi_adjust_cfa_offset 40' \
    '.loc 1 10 1' 'addq $40, %rsp' '.cfi_adjust_cfa_offset -40' 'ret' '.cfi_endproc' '.loc 1 11 1' \
    '.data' '.uleb128 .LVU2' '.byte .LVU1' > $d/uw.s
  as --64 --compress-debug-sections=none -o $d/uw.gas.o $d/uw.s && $love mooncc -c $d/uw.s -o $d/uw.moon.o || exit 1
  for o in gas moon; do
    { for s in .eh_frame .debug_line .debug_line_str .data; do readelf -x $s $d/uw.$o.o | tail -n +3; done
      readelf -rW $d/uw.$o.o | awk '/^Relocation section/ {on = /eh_frame|debug_line/; next} on && NF >= 5 {print $1, $3, $5, $6, $7}' | sort; } > $d/uw.$o.t
  done
  cmp -s $d/uw.gas.t $d/uw.moon.t || { echo "FAIL test/holo/dialect: .cfi_ and .loc rows"; diff $d/uw.gas.t $d/uw.moon.t; exit 1; }
  # jumps sized in order, as gas does. jx: four that grow move the align ahead, which then takes up
  # their growth, so a short je over it still reaches. jy: a jump past an align leaves its label
  # where it was, so the je waits a pass, and the jmp back, asked while it waits, stays long.
  # al: a pad past its most bytes is not laid. pc: a chain of pads, each sized by the one before
  # (linux's idt stubs), settles in a pass, not a pass a pad
  printf '%s\n' '.text' 'f:' 'je .Lfar' 'je .Lfar' 'je .Lfar' 'je .Lfar' 'je .Lnear' '.p2align 6,0xcc' \
    '.fill 80,1,0x90' '.Lnear: ret' '.fill 200,1,0x90' '.Lfar: ret' > $d/jx.s
  printf '%s\n' '.text' 'f:' 'jmp .Lend' '.fill 29,1,0x90' '.p2align 5,0xcc' 'je .Lj' '.Lt:' '.fill 95,1,0x90' \
    '.p2align 5,0xcc' 'nop' 'jmp .Lt' '.Lj: ret' '.fill 200,1,0x90' '.Lend: ret' > $d/jy.s
  printf '%s\n' '.text' 'f: ret' 'ret' '.p2align 4,0xcc,10' '.p2align 3,0xcc' 'ret' '.section .rodata' '.byte 1' \
    '.p2align 3,,4' '.byte 2' '.p2align 3,,8' '.byte 3' > $d/al.s
  printf '%s\n' '.text' 'a:' 'i = 0' '.rept 40' 'jmp .Lb' 'i = i + 1' '.fill a + i*13 - ., 1, 0xcc' '.endr' \
    '.balign 16' '.Lb: ret' > $d/pc.s
  for t in jx jy al pc; do
    as --64 -o $d/$t.gas.o $d/$t.s && $love mooncc -c $d/$t.s -o $d/$t.moon.o || exit 1
    for o in gas moon; do for s in .text .rodata; do objcopy -O binary -j $s $d/$t.$o.o /dev/stdout; done | od -An -tx1 > $d/$t.$o.t; done
    cmp -s $d/$t.gas.t $d/$t.moon.t || { echo "FAIL test/holo/dialect: $t, jumps and pads over an align"; diff $d/$t.gas.t $d/$t.moon.t; exit 1; }
  done
fi
{ cat src/holo/holo.l src/holo/x64.l src/holo/dialect.l
  sed "s|@PAIRS@|$d/pairs|" test/holo/dialect.l
} | $love
