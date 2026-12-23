# test_glaze2: the glaze rewrite's core held to ev over the corpus, run two ways on the egg:
# base (ev) and print (core printed back, run by ev: what core means); and the surface law, each surface ev hands the hook against csurf's print of
# core; and vlo, baked, over every lambda of them on the image, laid by the frame; the frame's law, plain and collecting on every return
# into a native; the in-place fair's; and the starvation law, under a clock; those four again under qemu-user on each
# cross love G2X names (out/x-ARCH/love); the tally and the four by tail B (lin.l) as by tail A.
# usage: glaze2.sh LOVE OUTDIR FILE..
. test/gate/skip.sh
set -u
love=$1; o=$2; shift 2
src=src/glaze2
cat $src/core.l test/glaze2/corpus.l > $o/.g2.l || exit 1
cat $src/surf.l test/glaze2/surf.l > $o/.g2surf.l || exit 1
# generated forms (src/glaze2/gen.l, one fixed seed) run last, before zz-fin's tally
cat $src/gen.l test/glaze2/genrun.l > $o/.g2gen.l || exit 1
cat test/glaze2/tailA.l test/glaze2/vlo.l > $o/.g2vlo.l || exit 1
cat test/00-init.l test/glaze2/frame.l test/zz-fin.l > $o/.g2frame.l || exit 1
cat test/00-init.l test/glaze2/door.l test/zz-fin.l > $o/.g2door.l || exit 1
LOVE_NO_IMAGE=1 LOVE_NO_MOP=1 LOVE_NO_GLAZE=1 $love $o/.g2gen.l > $o/.g2-gen.l 2> $o/.g2-gen.err
grep -a -q '^G2 gen ' $o/.g2-gen.err || { echo "FAIL glaze2: the generator stopped: `tail -1 $o/.g2-gen.err`"; exit 1; }
grep -a -q '^G2 gen [0-9]* forms, 0 that' $o/.g2-gen.err || { echo "FAIL glaze2: ev refuses generated forms: `grep -a '^G2 gen ' $o/.g2-gen.err`"; exit 1; }
# and a second seed weighted to lets and cells, where ev rewrites a lambda's text
LOVE_NO_IMAGE=1 LOVE_NO_MOP=1 LOVE_NO_GLAZE=1 G2CELLS=40 G2SEED=20261211 G2N=600 $love $o/.g2gen.l > $o/.g2-genc.l 2> $o/.g2-genc.err
grep -a -q '^G2 gen [0-9]* forms, 0 that' $o/.g2-genc.err || { echo "FAIL glaze2: ev refuses generated forms weighted to cells: `tail -1 $o/.g2-genc.err`"; exit 1; }
fs=
for f in "$@"; do
  case $f in *zz-fin.l) fs="$fs $o/.g2-gen.l $o/.g2-genc.l $f";; *) fs="$fs $f";; esac
done
for mode in base print; do
  LOVE_NO_IMAGE=1 LOVE_NO_MOP=1 LOVE_NO_GLAZE=1 G2DEBUG=1 G2MODE=$mode G2FILES="$fs" \
    $love $o/.g2.l > $o/.g2-$mode.out 2> $o/.g2-$mode.err &
done
# a knob: the generated forms printed back under a 16 MB budget, so collections fall often among
# core's cells; it answers what base does
LOVE_BUDGET_MB=16 LOVE_NO_IMAGE=1 LOVE_NO_MOP=1 LOVE_NO_GLAZE=1 G2MODE=print G2FILES=$o/.g2-gen.l \
  $love $o/.g2.l > $o/.g2-tight.out 2> $o/.g2-tight.err &
LOVE_NO_IMAGE=1 LOVE_NO_MOP=1 LOVE_NO_GLAZE=1 G2MODE=base G2FILES=$o/.g2-gen.l \
  $love $o/.g2.l > $o/.g2-genbase.out 2> $o/.g2-genbase.err &
LOVE_NO_IMAGE=1 LOVE_NO_MOP=1 LOVE_NO_GLAZE=1 G2FILES="$fs" $love $o/.g2surf.l > $o/.g2-surf.out 2> $o/.g2-surf.err &
# vlo, baked with the glaze, over every lambda of the corpus and the generated forms, on the image,
# each laid by the frame, through tail A (radce, raall) and assembled
G2TAIL=dce G2FILES="$fs" $love $o/.g2vlo.l > $o/.g2-vlo.out 2> $o/.g2-vlo.err &
# ..and by tail B, our own allocator
G2TAIL=lin G2FILES="$fs" $love $o/.g2vlo.l > $o/.g2-vlob.out 2> $o/.g2-vlob.err &
# a law of counted tests, its exit kept: b by tail B, c collecting on every return into a native,
# h after every allocation in a native, each pair's test for room laid to fail and a native's
# return into a native caller left its own
nleg() { n=$1
  case $n in
    bframec) G2TAIL=lin LOVE_G2_COLLECT=1 $love $2 > $o/.g2-$n.out 2> $o/.g2-$n.err;;
    framec) LOVE_G2_COLLECT=1 $love $2 > $o/.g2-$n.out 2> $o/.g2-$n.err;;
    bframeh) G2TAIL=lin LOVE_G2_COLLECT=2 G2HAV0=1 $love $2 > $o/.g2-$n.out 2> $o/.g2-$n.err;;
    frameh) LOVE_G2_COLLECT=2 G2HAV0=1 $love $2 > $o/.g2-$n.out 2> $o/.g2-$n.err;;
    b*) G2TAIL=lin $love $2 > $o/.g2-$n.out 2> $o/.g2-$n.err;;
    *) $love $2 > $o/.g2-$n.out 2> $o/.g2-$n.err;;
  esac
  echo $? > $o/.g2-$n.rc; }
# the frame's law: lambdas installed and called beside the interpreter; again collecting on every
# return into a native; the in-place fair by a hand-laid native
nleg frame $o/.g2frame.l &
nleg framec $o/.g2frame.l &
nleg frameh $o/.g2frame.l &
nleg door $o/.g2door.l &
# a native applying its argument to itself in tail position forever, and a peer that must still finish
timeout 60 $love test/glaze2/starve.l > $o/.g2-starve.out 2> $o/.g2-starve.err &
# the four again, allocated by tail B
nleg bframe $o/.g2frame.l &
nleg bframec $o/.g2frame.l &
nleg bframeh $o/.g2frame.l &
nleg bdoor $o/.g2door.l &
G2TAIL=lin timeout 60 $love test/glaze2/starve.l > $o/.g2-bstarve.out 2> $o/.g2-bstarve.err &
# the hook's own lambdas: a tail call to the closure itself is its loop, a primitive's is not; and collecting
LOVE_GLAZE=2 LOVE_GLAZE_HOT=eager timeout 120 $love test/glaze2/self.l > $o/.g2-self.out 2> $o/.g2-self.err &
LOVE_GLAZE=2 LOVE_GLAZE_HOT=eager LOVE_G2_COLLECT=1 timeout 120 $love test/glaze2/self.l > $o/.g2-selfc.out 2> $o/.g2-selfc.err &
# a call's width against its callee's: glaze1, the hook hot, eager, and eager collecting
for v in g1 hot eager eagerc; do
  case $v in g1) e=;; hot) e="LOVE_GLAZE=2";; eager) e="LOVE_GLAZE=2 LOVE_GLAZE_HOT=eager";; *) e="LOVE_GLAZE=2 LOVE_GLAZE_HOT=eager LOVE_G2_COLLECT=1";; esac
  env $e timeout 120 $love test/glaze2/width.l > $o/.g2-width-$v.out 2> $o/.g2-width-$v.err &
done
# a let's sibling called with its imports first, against the interpreter; and collecting
LOVE_NO_GLAZE=1 timeout 120 $love test/glaze2/part.l > $o/.g2-part0.out 2> $o/.g2-part0.err &
LOVE_GLAZE=2 LOVE_GLAZE_HOT=eager timeout 120 $love test/glaze2/part.l > $o/.g2-part.out 2> $o/.g2-part.err &
LOVE_GLAZE=2 LOVE_GLAZE_HOT=eager LOVE_G2_COLLECT=1 timeout 120 $love test/glaze2/part.l > $o/.g2-partc.out 2> $o/.g2-partc.err &
# ..and from the egg, where the hook lays its own primitives once they run hot
LOVE_NO_IMAGE=1 LOVE_NO_MOP=1 LOVE_GLAZE=2 timeout 300 $love test/glaze2/part.l > $o/.g2-parti.out 2> $o/.g2-parti.err &
# a call whose head is a constant closure of its arity enters the head's body: a peer's turns, a head
# bound again, a scare caught above; and with such calls left to the row (G2D0)
LOVE_GLAZE=2 timeout 120 $love test/glaze2/direct.l > $o/.g2-direct.out 2> $o/.g2-direct.err &
# a sibling called through its cell's pool word: the interpreter, the hook hot, eager, and eager collecting
for v in 0 hot eager eagerc; do
  case $v in 0) e="LOVE_NO_GLAZE=1";; hot) e="LOVE_GLAZE=2";; eager) e="LOVE_GLAZE=2 LOVE_GLAZE_HOT=eager";; *) e="LOVE_GLAZE=2 LOVE_GLAZE_HOT=eager LOVE_G2_COLLECT=1";; esac
  env $e timeout 120 $love test/glaze2/cell.l > $o/.g2-cell-$v.out 2> $o/.g2-cell-$v.err &
done
LOVE_GLAZE=2 G2D0=1 timeout 120 $love test/glaze2/direct.l > $o/.g2-direct0.out 2> $o/.g2-direct0.err &
wait
# the frame's four laws on the other targets, over each cross love's egg, by tail A then by tail B, one
# target's four at a time, and the sibling law by the hook. a leg keeps its exit status beside its output
# a leg's own switches, by its name
xenv() { case $1 in
    *framec-*) echo LOVE_G2_COLLECT=1;;
    *frameh-*) echo LOVE_G2_COLLECT=2 G2HAV0=1;;
    part0-*|cell0-*) echo LOVE_NO_GLAZE=1;;
    direct0-*) echo LOVE_GLAZE=2 G2D0=1;;
    direct-*|part-*) echo LOVE_GLAZE=2;;
    partc-*|cellc-*) echo LOVE_GLAZE=2 LOVE_GLAZE_HOT=eager LOVE_G2_COLLECT=1;;
    celle-*) echo LOVE_GLAZE=2 LOVE_GLAZE_HOT=eager;;
  esac; }
xleg() { n=$1; shift
  env `xenv $n` LOVE_NO_IMAGE=1 LOVE_NO_MOP=1 "$@" > $o/.g2-$n.out 2>&1
  echo $? > $o/.g2-$n.rc; }
# a64's legs as one batch on an a64 host when one answers (a64run.sh), each under its own name;
# under qemu here otherwise, as the other targets
. test/gate/a64run.sh
xhost() { d=$o/.g2-a64
  a64_jobs $d
  cp out/x-a64/love $o/.g2frame.l $o/.g2door.l test/glaze2/starve.l test/glaze2/part.l test/glaze2/direct.l test/glaze2/cell.l $d/ || return 1
  for j in frame:.g2frame.l framec:.g2frame.l frameh:.g2frame.l door:.g2door.l starve:starve.l \
           part0:part.l part:part.l partc:part.l direct:direct.l direct0:direct.l cell0:cell.l celle:cell.l cellc:cell.l \
           bframe:.g2frame.l bframec:.g2frame.l bframeh:.g2frame.l bdoor:.g2door.l bstarve:starve.l; do
    n=${j%%:*}; t=
    case $n in b*) t=G2TAIL=lin;; esac
    a64_job $n-a64 "env `xenv $n-a64` $t LOVE_NO_IMAGE=1 LOVE_NO_MOP=1 timeout 1800 \$RUN ./love ${j#*:}"
  done
  a64_run $d || return 1
  for f in $d/res/*-a64.out $d/res/*-a64.rc; do cp $f $o/.g2-${f##*/} || return 1; done; }
xs=
for xa in ${G2X:-}; do
  case $xa in x64) qe=qemu-x86_64;; a64) qe=qemu-aarch64;; rv64) qe=qemu-riscv64;; t32) qe=qemu-arm;; *) echo "FAIL glaze2: no qemu for $xa"; exit 1;; esac
  a64_via=
  [ $xa != a64 ] || a64_how $love
  if [ "$a64_via" = host ]; then
    xs="$xs $xa"
    xhost || { echo "FAIL glaze2: a64's legs on the host: the batch did not come back"; exit 1; }
  elif command -v $qe >/dev/null; then
    xs="$xs $xa"
    q="timeout 1800 $qe out/x-$xa/love"
    xleg frame-$xa $q $o/.g2frame.l &
    xleg framec-$xa $q $o/.g2frame.l &
    xleg frameh-$xa $q $o/.g2frame.l &
    xleg door-$xa $q $o/.g2door.l &
    xleg starve-$xa $q test/glaze2/starve.l &
    wait
    xleg part0-$xa $q test/glaze2/part.l &
    xleg part-$xa $q test/glaze2/part.l &
    xleg partc-$xa $q test/glaze2/part.l &
    xleg direct-$xa $q test/glaze2/direct.l &
    xleg direct0-$xa $q test/glaze2/direct.l &
    wait
    xleg cell0-$xa $q test/glaze2/cell.l &
    xleg celle-$xa $q test/glaze2/cell.l &
    xleg cellc-$xa $q test/glaze2/cell.l &
    wait
    export G2TAIL=lin
    xleg bframe-$xa $q $o/.g2frame.l &
    xleg bframec-$xa $q $o/.g2frame.l &
    xleg bframeh-$xa $q $o/.g2frame.l &
    xleg bdoor-$xa $q $o/.g2door.l &
    xleg bstarve-$xa $q test/glaze2/starve.l &
    wait
    unset G2TAIL
  else gate_partly "glaze2: $xa's frame laws skipped (no $qe)"
  fi
done
rc=0
fail() { echo "FAIL glaze2: $*"; rc=1; }
# a law of counted tests: its exit, its count, and no test failed
tp() { [ "`cat $o/.g2-$1.rc 2>/dev/null`" = 0 ] && grep -a -q 'tests pass' $o/.g2-$1.out && [ -z "`grep -a ' failed:' $o/.g2-$1.out`" ]; }
for mode in base print; do
  grep -a -q '^G2 [^ ]*zz-fin.l' $o/.g2-$mode.err || fail "$mode stopped early: `grep -a -v '^G2 ' $o/.g2-$mode.err | tail -1`"
  grep -a '^G2 FAIL' $o/.g2-$mode.err | head -3 | sed "s/^/  $mode: /"
done
grep -a -q '^G2 FAIL' $o/.g2-base.err && fail "base fails a test"
grep -a -q '^G2 FAIL' $o/.g2-print.err && fail "print fails a test"
# the corpus ends on its elapsed time, which no two runs share
for mode in base print; do
  sed 's/ in [0-9.]* seconds$//' $o/.g2-$mode.out > $o/.g2-$mode.cmp
done
cmp -s $o/.g2-base.cmp $o/.g2-print.cmp || fail "print's output differs from base's"
[ -s $o/.g2-genbase.out ] && cmp -s $o/.g2-genbase.out $o/.g2-tight.out \
  || fail "under a 16 MB budget print answers otherwise: `tail -1 $o/.g2-tight.err`"
grep -a -A4 '^G2 surf:' $o/.g2-surf.err | head -15
s=`grep -a '^G2 surf ((' $o/.g2-surf.err | tail -1`
case $s in *zz-fin.l) ;; *) fail "surf stopped early: `grep -a -v '^G2 ' $o/.g2-surf.err | tail -1`";; esac
case $s in *"(diff 0)"*) ;; *) fail "a surface ev hands the hook is no print of core's";; esac
echo "  $s"
v=`grep -a '^G2 VLO [0-9]' $o/.g2-vlo.err | tail -1`
case $v in "G2 VLO 0 "*|"") fail "vlo lowered nothing: `tail -1 $o/.g2-vlo.err`";; *", 0 scares") ;; *) fail "vlo scares: `grep -a '^G2 VLO-SCARE' $o/.g2-vlo.err | head -3`";; esac
echo "  $v"
t=`grep -a '^G2 TAILA ' $o/.g2-vlo.err | tail -1`
case $t in *" 0 refused, "*) echo "  $t";; *) fail "tail A refuses: $t";; esac
t=`grep -a '^G2 TAILA lin ' $o/.g2-vlob.err | tail -1`
case $t in *" 0 refused, 0 back, 0 spill") echo "  $t";; *) fail "tail B refuses, meets a branch back or spills: $t `grep -a -v '^G2 ' $o/.g2-vlob.err | tail -1`";; esac
tp frame || fail "the frame's law: `tail -1 $o/.g2-frame.err`"
tp framec || fail "the frame's law, collecting on every return: `tail -1 $o/.g2-framec.err`"
tp frameh || fail "the frame's law, collecting after every allocation: `tail -1 $o/.g2-frameh.err`"
tp door || fail "the in-place fair's law: `tail -1 $o/.g2-door.err`"
grep -a -q '^glaze2-starve: ok' $o/.g2-starve.out || fail "a native's tail calls starve a peer: `tail -1 $o/.g2-starve.err`"
for l in frame framec frameh door; do
  tp b$l || fail "the $l law by tail B: `tail -1 $o/.g2-b$l.err`"
done
grep -a -q '^glaze2-starve: ok' $o/.g2-bstarve.out || fail "by tail B, a native's tail calls starve a peer: `tail -1 $o/.g2-bstarve.err`"
grep -a -q '^glaze2-self: ok' $o/.g2-self.out || fail "the hook's self tail call: `tail -1 $o/.g2-self.out` `tail -1 $o/.g2-self.err`"
grep -a -q '^glaze2-self: ok' $o/.g2-selfc.out || fail "the hook's self tail call, collecting: `tail -1 $o/.g2-selfc.out` `tail -1 $o/.g2-selfc.err`"
for v in g1 hot eager eagerc; do
  grep -a -q '^glaze2-width: ok' $o/.g2-width-$v.out || fail "a call's width, $v: `tail -1 $o/.g2-width-$v.out` `tail -1 $o/.g2-width-$v.err`"
done
grep -a -q '^glaze2-part: ' $o/.g2-part0.out || fail "the sibling law, interpreted: `tail -1 $o/.g2-part0.err`"
for l in part partc parti; do
  cmp -s $o/.g2-part0.out $o/.g2-$l.out || fail "the hook's sibling calls ($l) against the interpreter: `tail -1 $o/.g2-$l.out` `tail -1 $o/.g2-$l.err`"
  grep -a -q '^glaze2-part-nat: (1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1)' $o/.g2-$l.err || fail "the sibling law's lambdas not all laid ($l): `grep -a nat $o/.g2-$l.err`"
done
for l in direct direct0; do
  grep -a -q '^glaze2-direct: ok nat (1 1 1 1 1 1)' $o/.g2-$l.out || fail "the direct call's law ($l): `tail -1 $o/.g2-$l.out` `tail -1 $o/.g2-$l.err`"
done
grep -a -q '^glaze2-cell: ' $o/.g2-cell-0.out || fail "the pool word's law, interpreted: `tail -1 $o/.g2-cell-0.err`"
for v in hot eager eagerc; do
  cmp -s $o/.g2-cell-0.out $o/.g2-cell-$v.out || fail "the pool word's law ($v) against the interpreter: `tail -1 $o/.g2-cell-$v.out` `tail -1 $o/.g2-cell-$v.err`"
done
for v in eager eagerc; do
  grep -a -q '^cof ([1-9][0-9]* [1-9][0-9]*)' $o/.g2-cell-$v.err || fail "the pool word's law ($v) laid or patched none: `grep -a '^cof' $o/.g2-cell-$v.err`"
done
# a loop's let in a let's body finds its cell: the hook declines none of them
for v in hot eager eagerc; do
  grep -a -q -x 'ihole 0' $o/.g2-cell-$v.err || fail "the nested let's cell ($v) not found: `grep -a '^ihole' $o/.g2-cell-$v.err`"
done
echo "  frame: `grep -a 'tests pass' $o/.g2-frame.out | sed 's/ in [0-9.]* seconds$//'`; collecting, `grep -a 'tests pass' $o/.g2-framec.out | sed 's/ in [0-9.]* seconds$//'`; fair, `grep -a 'tests pass' $o/.g2-door.out | sed 's/ in [0-9.]* seconds$//'`; no starving; the same by tail B"
for xa in $xs; do
  was=$rc; rc=0
  for l in frame framec frameh door starve bframe bframec bframeh bdoor bstarve; do
    case $l in *starve) ok='^glaze2-starve: ok';; *) ok='tests pass';; esac
    [ "`cat $o/.g2-$l-$xa.rc`" = 0 ] && grep -a -q "$ok" $o/.g2-$l-$xa.out && [ -z "`grep -a ' failed:' $o/.g2-$l-$xa.out`" ] \
      || fail "$xa, the $l law, exit `cat $o/.g2-$l-$xa.rc`: `tail -3 $o/.g2-$l-$xa.out | tr '\n' ' '`"
  done
  for l in part0 part partc; do
    [ "`cat $o/.g2-$l-$xa.rc`" = 0 ] && grep -a -q -x -F "`cat $o/.g2-part0.out`" $o/.g2-$l-$xa.out \
      || fail "$xa, the sibling law ($l) against the interpreter, exit `cat $o/.g2-$l-$xa.rc`: `tail -2 $o/.g2-$l-$xa.out | tr '\n' ' '`"
  done
  for l in part partc; do
    grep -a -q '^glaze2-part-nat: (1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1)' $o/.g2-$l-$xa.out || fail "$xa, the sibling law's lambdas not all laid ($l)"
  done
  for l in cell0 celle cellc; do
    [ "`cat $o/.g2-$l-$xa.rc`" = 0 ] && grep -a -q -x -F "`cat $o/.g2-cell-0.out`" $o/.g2-$l-$xa.out \
      || fail "$xa, the pool word's law ($l) against the interpreter, exit `cat $o/.g2-$l-$xa.rc`: `tail -2 $o/.g2-$l-$xa.out | tr '\n' ' '`"
  done
  for l in celle cellc; do
    grep -a -q '^cof ([1-9][0-9]* [1-9][0-9]*)' $o/.g2-$l-$xa.out || fail "$xa, the pool word's law ($l) laid or patched none"
    grep -a -q -x 'ihole 0' $o/.g2-$l-$xa.out || fail "$xa, the nested let's cell ($l) not found: `grep -a '^ihole' $o/.g2-$l-$xa.out`"
  done
  for l in direct direct0; do
    [ "`cat $o/.g2-$l-$xa.rc`" = 0 ] && grep -a -q '^glaze2-direct: ok nat (1 1 1 1 1 1)' $o/.g2-$l-$xa.out \
      || fail "$xa, the direct call's law ($l), exit `cat $o/.g2-$l-$xa.rc`: `tail -2 $o/.g2-$l-$xa.out | tr '\n' ' '`"
  done
  [ $rc = 0 ] && echo "  $xa: the frame's laws, collecting too; fair; no starving; by tail A and by tail B; the sibling law; the direct call's; the pool word's"
  [ $was = 0 ] || rc=1
done
sed 's/^/  /' $o/.g2-gen.err
sed 's/^/  /;s/$/ (weighted to cells)/' $o/.g2-genc.err
[ $rc = 0 ] && echo "  glaze2: base and print agree, print under a 16 MB budget too; each surface is core's print"
exit $rc
