#!/bin/sh
# test/gate/abi.sh -- calls between mooncc and gcc, clang on x64, i386, a64, rv64, t32a, t16, t32sp, rv32, mips or xtensa,
# both ways, by test/cc/abi/gen.l. on the first four the peers link by theirs (glibc) and one set by ours (moonlibc); the
# rest have no glibc here, so every pairing links by ours, the peers' objects alone theirs, and mips has no gcc.
# mips's peers lay no small data (-G0): our link sets no gp; i386's and mips's are no pic: it lays no got. arm's gcc takes _Float16 by -mfp16-format=ieee. t16 and t32sp are bare: their objects link into a t32a binary, report.c and the runtime t32a's (rf), crossing
# only by integers, under qemu-arm; their enums are the bare EABI's short ones, clang told so.
# xtensa has no clang: esp gcc (the esp32s2's, soft float as qemu's dc233c) is its judge, every link ours and bare, by bare.c.
# objects call f*, ck and keep only.
# every binary is linked first and run as one batch: here, rv64 under qemu, a64 on an a64 host, else qemu (a64run.sh).
# what mooncc is known to do otherwise is TARGET.expect, held line for line: a new one or a lost one is red.
# usage: abi.sh OUTDIR LOVE TARGET [N] [SEED]
. test/gate/skip.sh
set -u

ho=$1 m=$2 t=$3 n=${4:-200} seed=${5:-1}
rtd=$(pwd)/out/rt  # the runtimes make built, for an isa out/love carries not
src=test/cc/abi d=$1/abi-$t
# the judge is clang as llvm.sh abi builds it: a distro's clang moves with its updates
cv=23.1.6 cl=${ABI_CLANG:-$HOME/.cache/abi/llvm-$cv}/bin/clang
# xtensa's judge is esp gcc where esp-idf installs it, else on PATH
xg=$HOME/.espressif/tools/xtensa-esp-elf/esp-15.2.0_20251204/xtensa-esp-elf/bin/xtensa-esp32s2-elf-gcc
[ -x "$xg" ] || xg=xtensa-esp32s2-elf-gcc
case $t in
  x64) name=test_abi gcc=gcc clang=$cl ld="gcc -no-pie" nm=nm tf= run= ;;
  i386) name=test_abi_i386 gcc="gcc -m32 -fno-pic" clang="$cl -m32 -fno-pic" ld="gcc -m32 -no-pie" nm=nm tf="-t i386" run= ;;
  a64) name=test_abi_a64 gcc=aarch64-linux-gnu-gcc clang="$cl --target=aarch64-linux-gnu" ld="aarch64-linux-gnu-gcc -static" nm=aarch64-linux-gnu-nm tf="-t a64" run= ;;
  rv64) name=test_abi_rv64 gcc=riscv64-linux-gnu-gcc clang="$cl --target=riscv64-linux-gnu --sysroot=/usr/riscv64-linux-gnu" ld="riscv64-linux-gnu-gcc -no-pie" nm=riscv64-linux-gnu-nm tf="-t rv64" run="qemu-riscv64 -L /usr/riscv64-linux-gnu" ;;
  t32a) name=test_abi_t32 gcc="arm-none-eabi-gcc -mthumb -march=armv7-a -mfpu=vfpv3-d16 -mfloat-abi=hard -fno-short-enums -mfp16-format=ieee" clang="$cl --target=armv7a-linux-gnueabihf -mthumb -mfpu=vfpv3-d16" ld=ours nm=llvm-nm tf="-t t32a" run=qemu-arm ;;
  t16) name=test_abi_t16 gcc="arm-none-eabi-gcc -mthumb -mcpu=cortex-m0 -mfloat-abi=soft -mfp16-format=ieee" clang="$cl --target=thumbv6m-none-eabi -mfloat-abi=soft -fshort-enums" ld=ours nm=llvm-nm tf="-t t16" rf="-t t32a" run=qemu-arm ;;
  t32sp) name=test_abi_t32sp gcc="arm-none-eabi-gcc -mthumb -mcpu=cortex-m4 -mfpu=fpv4-sp-d16 -mfloat-abi=hard -mfp16-format=ieee" clang="$cl --target=thumbv7em-none-eabihf -mfpu=fpv4-sp-d16 -fshort-enums" ld=ours nm=llvm-nm tf="-t t32sp" rf="-t t32a" run=qemu-arm ;;
  rv32) name=test_abi_rv32 gcc="riscv64-linux-gnu-gcc -march=rv32imac -mabi=ilp32" clang="$cl --target=riscv32-linux-gnu -march=rv32imac -mabi=ilp32" ld=ours nm=llvm-nm tf="-t rv32" run=qemu-riscv32 ;;
  xtensa) name=test_abi_xtensa gcc="${ABI_XTGCC:-$xg} -mabi=call0" clang= ld=bare nm=llvm-nm tf="-t xtensa -os none" run="qemu-xtensa -cpu dc233c" ;;
  mips) name=test_abi_mips gcc= clang="$cl --target=mips-linux-gnu -mips32r2 -msoft-float -mno-abicalls -fno-pic -G0" ld=ours nm=llvm-nm tf="-t mips" run="qemu-mips -cpu 24Kc" ;;
  *) echo "FAIL abi.sh: no target $t"; exit 1 ;;
esac
rf=${rf:-$tf}
for c in ${gcc%% *} $nm ${run%% *}; do command -v $c >/dev/null 2>&1 || gate_skip "$name: no $c, skipped"; done
if [ -n "$clang" ]; then
  [ -x "$cl" ] || { echo "FAIL $name: no clang at $cl -- build it with src/tools/llvm.sh abi"; exit 1; }
  [ "`$cl --version | head -n1`" = "clang version $cv" ] || { echo "FAIL $name: $cl is not clang $cv"; exit 1; }
fi
[ "`uname -m`" = x86_64 ] || gate_skip "$name: not an x64 box, skipped"
# the peers: gcc a witness where the box has one, clang the judge; with no clang, gcc
ps="gcc clang"; [ -n "$gcc" ] || ps=clang; [ -n "$clang" ] || ps=gcc
ref=${ps%% *}
if [ $t = a64 ]; then
  . test/gate/a64run.sh
  a64_how "$m"
  [ -n "$a64_via" ] || gate_skip "$name: no a64 host and no qemu-aarch64, skipped"
fi
rm -rf "$d"; mkdir -p "$d/b" "$d/res"; d=`cd "$d" && pwd`
echo "ABI $d${a64_via:+ (run by $a64_via)}"
fl="-w -Wno-psabi -O2 -fno-pie -fno-stack-protector"
# our link takes no relaxation and no unwind table's add/sub pairs
case $t in rv64|rv32) fl="$fl -mno-relax -fno-asynchronous-unwind-tables -fno-unwind-tables" ;; esac
die() { echo "FAIL $name: $*"; exit 1; }
# a peer needs its target's libc
echo 'int main(void) { return 0; }' > $d/probe.c
if [ "$ld" = bare ]; then
  # every link is ours and bare: bare.c's start and floor, rt.c's helpers
  "$m" mooncc $rf -c $src/bare.c -o $d/bare.o || die "mooncc bare.c"
  "$m" mooncc $rf -c src/apps/moon/lib/rt.c -o $d/rt.o || die "mooncc rt.c"
  ld="$m mooncc $rf -nostdlib -Ttext 0x10000 $d/bare.o $d/rt.o"
  $ld $d/probe.c -o $d/probe 2>/dev/null || die "our link of a probe"
  ours=1
elif [ "$ld" = ours ]; then
  # every link is ours, mooncc's linker and moonlibc
  ld="$m mooncc -rt $rtd $rf"
  $ld $d/probe.c -o $d/probe 2>/dev/null || die "our link of a probe"
  ours=1
else
  $gcc -c $d/probe.c -o $d/probe.o 2>/dev/null && $ld $d/probe.o -o $d/probe 2>/dev/null || gate_skip "$name: $ld links nothing, skipped"
  ours=
fi
pc() { [ $1 = gcc ] && echo "$gcc" || echo "$clang"; }
peer() { `pc $1` $fl -c "$2.c" -o "$2.$1.o" || die "$1 $2"; }
moon() { "$m" mooncc $tf -c "$1.c" -o "$1.moon.o" 2> "$1.err"; }
# what an object leaves undefined, beyond the calls it is for, a binary128 long double's helpers,
# binary16's conversions and mooncc's word on floats past the named arguments
calls() { $nm -u "$1" | awk '{print $2}' | /usr/bin/grep -vE '^(f[0-9]+|ck|keep|G|V|W|memcpy|memset|__moon_(no)?fp)$' | /usr/bin/grep -vE '^__([a-z]+tf[a-z0-9]*|extendhfsf2|trunc[sdxt]fhf2|aeabi_[fdh]2[fh]|extendbfsf2|trunc[sdxt]fbf2)$'; }
cnt() { /usr/bin/grep -c '^static void t' "$d/$1-caller.c"; }
# bin NAME LINK..: a binary for the batch. pair GROUP CALLER CALLEE: one group's calls, NAME GROUP.CALLER.CALLEE
jobs=
bin() { j=$1; shift; "$@" -o $d/b/$j 2>/dev/null || die "link $j"; jobs="$jobs $j"; }
# ours has no --defsym: a group's report object names its run and count
rep() { [ -f $d/report.$1.o ] || "$m" mooncc $rf "-DRUN=run_$1" "-DNCK=$((2*`cnt $1`))" -c $d/report.c -o $d/report.$1.o || die "report for $1"; }
pair() {
  if [ -n "$ours" ]; then rep $1; bin $1.$2.$3 $ld $d/report.$1.o $d/$1-caller.$2.o $d/$1-callee.$3.o
  else bin $1.$2.$3 $ld -Wl,--defsym=run=run_$1,--defsym=ncalls=$((2*`cnt $1`)) $d/report.o $d/$1-caller.$2.o $d/$1-callee.$3.o; fi
}
runall() {
  if [ $t = a64 ]; then
    a64_jobs $d/a64
    for j in $jobs; do cp $d/b/$j $d/a64/; a64_job $j "timeout 20 \$RUN ./$j"; done
    a64_run $d/a64 || die "the a64 batch"
    cp $d/a64/res/*.out $d/a64/res/*.rc $d/res/
  else
    for j in $jobs; do ( cd $d/b && timeout 20 $run ./$j < /dev/null > $d/res/$j.out 2>&1; echo $? > $d/res/$j.rc ); done
  fi
}
ok() { [ "`cat $d/res/$1.rc 2>/dev/null`" = 0 ]; }
said() { head -5 $d/res/$1.out; }

cp $src/report.c "$d" || die copy
"$m" $src/gen.l $t $src/$t.expect $seed $n "$d" || die gen.l
[ -n "$ours" ] || $gcc -w -O1 -fno-pie -c $d/report.c -o $d/report.o || die report
for g in fix va; do
  for s in caller callee; do
    f=$d/$g-$s
    moon $f || { cat $f.err; die "mooncc $f"; }
    for p in $ps; do peer $p $f; done
    c=`calls $f.moon.o`; [ -z "$c" ] || die "$f calls $c"
  done
  for p in $ps; do for w in "moon $p" "$p moon" "$p $p" "moon moon"; do pair $g $w; done; done
  [ "$ps" != "gcc clang" ] || pair $g gcc clang
  # the same set by our linker and libc: a64's and rv64's binary128 helpers are moonlibc's, and i386's
  # binary16 ones (libgcc's are pic, and ours lays no got), elsewhere gcc's runtime
  [ -n "$ours" ] && continue
  rt=`$gcc -print-libgcc-file-name`; case $t in a64|rv64|i386) rt= ;; esac
  ( cd "$d" && "$m" mooncc -rt "$rtd" $tf "-DRUN=run_$g" "-DNCK=$((2*`cnt $g`))" report.c $g-caller.moon.o $g-callee.gcc.o $rt -o b/$g.ours ) || die "our link of $g"
  jobs="$jobs $g.ours"
done

# a group with clang alone: x64's ms_abi, where gcc misreads a by-reference aggregate from an ms
# va_list and answers a long double, or an aggregate holding one, by a pointer where clang uses
# st(0); arm's _Float16, which gcc lays a struct of wrong against itself, and its _BitInt past 32
# bits, whose bits above clang leaves unset where gcc reads them extended; rv64's _BitInt past 64
# bits, which gcc aligns to 16 and clang to 8
solo=; case $t in x64) solo=ms ;; t32a|t16|t32sp|rv64) solo=hf ;; esac
if [ -n "$solo" ]; then
  for s in caller callee; do
    f=$d/$solo-$s
    moon $f || { cat $f.err; die "mooncc $f"; }
    peer clang $f
    c=`calls $f.moon.o`; [ -z "$c" ] || die "$f calls $c"
  done
  for w in "moon clang" "clang moon" "clang clang" "moon moon"; do pair $solo $w; done
fi

# what a signature cannot see: saved registers, alignment, al, va_list handed over, callbacks, setjmp
seams=
case $t in x64|i386|a64|rv64|t32a|rv32|mips) seams=1 ;; esac
[ -z "$seams" ] || {
cp $src/seam-m.c $src/seam-p.c $d
# linked by ours, the watching side reads moonlibc's headers: its setjmp and jmp_buf, not the peer's libc's
sinc=; [ -z "$ours" ] || sinc="-nostdinc -isystem $(pwd)/src/apps/moon/include"
moon $d/seam-m || { cat $d/seam-m.err; die seam-m; }
c=`$nm -u $d/seam-m.moon.o | awk '{print $2}' | /usr/bin/grep -vE '^(p_|__moon_(no)?fp$|__aeabi_)'`; [ -z "$c" ] || die "seam calls $c"
for p in $ps; do
  peer $p $d/seam-m; `pc $p` $fl $sinc -DLIVE=232 -c $d/seam-p.c -o $d/seam-p.$p.o || die "$p seam-p"
  `pc $p` $fl $sinc -DLIVE=232 -DHELD -c $d/seam-p.c -o $d/seam-h.$p.o || die "$p seam-p"
  for w in moon $p; do
    h=p; [ $w = moon ] && h=h
    bin seam.$p.$w $ld $d/seam-$h.$p.o $d/seam-m.$w.o
  done
done
}

# what compiles of a group: KIND TAG lines for refusals, else its pairings join the batch
built=
build() {
  local f=$d/$1 a b p
  moon $f-caller; a=$?; moon $f-callee; b=$?
  case "$a$b" in
    00) ;;
    01) /usr/bin/grep -q "$t: no va_arg of this type" $f-callee.err && echo "$3refuse $2" || echo "other $1 `tail -n1 $f-callee.err`"; return ;;
    11) /usr/bin/grep -q "$t: no " $f-caller.err && /usr/bin/grep -q "$t: no " $f-callee.err && echo "$3pass $2" || echo "other $1 `tail -n1 $f-callee.err`"; return ;;
    10) /usr/bin/grep -q "$t: no " $f-caller.err && echo "$3pass $2" || echo "other $1 `tail -n1 $f-caller.err`"; return ;;
    *) echo "other $1 $a$b `cat $f-caller.err $f-callee.err | tail -n1`"; return ;;
  esac
  for p in $ps; do
    peer $p $f-caller; peer $p $f-callee
    pair $1 $p $p; pair $1 moon $p; pair $1 $p moon
  done
  pair $1 moon moon
  built="$built $1:$2:$3"
}
# judge GROUP KIND TAG: with which peers it is right both ways; a peer wrong against itself on a
# kind (a64's gcc reading some vectors from a va_list) is named, and the kind judged by the rest
judge() {
  local r= p q= nc=
  for p in $ps; do
    ok $1.$p.$p || { [ "$1" != "${1#vax_}" ] || die "control: $p with itself on $1"; echo "${3-}noctl $2 $p"; nc=1; continue; }
    q="$q $p"
    ok $1.moon.$p && ok $1.$p.moon && r="$r $p"
  done
  [ -n "$q" ] || die "control: no peer right with itself on $1"
  ok $1.moon.moon || echo "self $1"
  case "$r" in '') echo "${3-}wrong $2" ;; "$q") [ -n "$nc" ] || echo "${3-}right $2" ;; *) echo "${3-}split $2$r" ;; esac
}
: > $d/seen
for k in `cat $d/refuse`; do build vax_$k $k va >> $d/seen; done
for k in `cat $d/odd`; do build odd_$k $k '' >> $d/seen; done

# sizes, alignments, member offsets, ours against each peer's
cat > $d/lay.c <<'X'
#include <stdio.h>
typedef unsigned long long ul;
typedef union { ul u; float f; double d; } cell;
#include "report.h"
extern const ul lay[];
int main(void) { for (int i = 0; i < (int)(sizeof lays / sizeof *lays); i++) printf("%s|%ld\n", lays[i], (long)lay[i]); }
X
moon $d/layout || { cat $d/layout.err; die layout; }
for p in $ps; do peer $p $d/layout; done
if [ -n "$ours" ]; then "$m" mooncc $rf -c $d/lay.c -o $d/lay.o; else $gcc -w -c $d/lay.c -o $d/lay.o; fi || die lay.c
for c in moon $ps; do bin lay.$c $ld $d/lay.o $d/layout.$c.o; done

runall

bad=0
for g in fix va; do
  for p in $ps; do
    for w in "moon $p" "$p moon" "$p $p" "moon moon"; do
      j=$g.`echo $w | tr ' ' .`
      ok $j || { bad=1; echo "FAIL $name: $g, caller and callee $w"; said $j; }
    done
  done
  [ "$ps" != "gcc clang" ] || ok $g.gcc.clang || die "control: gcc and clang differ on $g"
  [ -n "$ours" ] || ok $g.ours || { bad=1; echo "FAIL $name: $g by our linker"; said $g.ours; }
done
if [ -n "$solo" ]; then
  ok $solo.clang.clang || die "control: clang with itself on $solo"
  for w in "moon clang" "clang moon" "moon moon"; do
    j=$solo.`echo $w | tr ' ' .`
    ok $j || { bad=1; echo "FAIL $name: $solo, caller and callee $w"; said $j; }
  done
fi
[ -z "$seams" ] || for p in $ps; do
  for w in moon $p; do ok seam.$p.$w || { bad=1; echo "FAIL $name: seam, $w under $p"; said seam.$p.$w; }; done
done
for x in $built; do judge `echo $x | tr ':' ' '`; done >> $d/seen
for c in moon $ps; do ok lay.$c || die "layout $c"; done
[ "$ps" != "gcc clang" ] || cmp -s $d/res/lay.gcc.out $d/res/lay.clang.out || die "control: gcc and clang lay differently"
paste -d'|' $d/res/lay.moon.out $d/res/lay.$ref.out | awk -F'|' '$2 != $4 {print "layout " $1 " " $2 " " $4}' >> $d/seen

sort $d/seen > $d/seen.s
/usr/bin/grep -v '^#' $src/$t.expect | sort > $d/want.s
diff $d/want.s $d/seen.s || { echo "FAIL $name: < $t.expect, > seen"; bad=1; }
ms=; [ -n "$solo" ] && ms=", `cnt $solo` $solo"; [ $t = x64 ] && ms=", `cnt ms` ms_abi"
[ $bad = 0 ] && echo "ok $name: `cnt fix` fixed and `cnt va` variadic signatures$ms right both ways, `wc -l < $d/want.s` known differences as listed"
exit $bad
