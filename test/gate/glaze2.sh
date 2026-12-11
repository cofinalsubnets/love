# test_glaze2: the glaze rewrite's core held to ev over the corpus, run three ways on the egg:
# base (ev), print (core printed back, run by ev: what core means) and scope (ev's imports against
# core's captures); and the surface law, each surface ev hands the hook against csurf's print of
# core. usage: glaze2.sh LOVE OUTDIR FILE..
set -u
love=$1; o=$2; shift 2
src=src/love/glaze2
cat $src/core.l test/glaze2/corpus.l > $o/.g2.l || exit 1
cat $src/surf.l test/glaze2/surf.l > $o/.g2surf.l || exit 1
# generated forms (src/love/glaze2/gen.l, one fixed seed) run last, before zz-fin's tally
cat $src/gen.l test/glaze2/genrun.l > $o/.g2gen.l || exit 1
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
for mode in base print scope; do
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
wait
rc=0
fail() { echo "FAIL glaze2: $*"; rc=1; }
for mode in base print scope; do
  grep -a -q '^G2 [^ ]*zz-fin.l' $o/.g2-$mode.err || fail "$mode stopped early: `grep -a -v '^G2 ' $o/.g2-$mode.err | tail -1`"
  grep -a '^G2 FAIL' $o/.g2-$mode.err | head -3 | sed "s/^/  $mode: /"
done
grep -a -q '^G2 FAIL' $o/.g2-base.err && fail "base fails a test"
grep -a -q '^G2 FAIL' $o/.g2-print.err && fail "print fails a test"
# the corpus ends on its elapsed time, which no two runs share
for mode in base print scope; do
  sed 's/ in [0-9.]* seconds$//' $o/.g2-$mode.out > $o/.g2-$mode.cmp
done
cmp -s $o/.g2-base.cmp $o/.g2-print.cmp || fail "print's output differs from base's"
grep -a -q '^G2 FAIL' $o/.g2-scope.err && fail "scope fails a test"
cmp -s $o/.g2-base.cmp $o/.g2-scope.cmp || fail "scope's output differs from base's"
grep -a -A2 '^G2 scope:' $o/.g2-scope.err | head -9
grep -a -q '^G2 scope:' $o/.g2-scope.err && fail "a lambda's imports differ from its captures"
[ -s $o/.g2-genbase.out ] && cmp -s $o/.g2-genbase.out $o/.g2-tight.out \
  || fail "under a 16 MB budget print answers otherwise: `tail -1 $o/.g2-tight.err`"
grep -a '^G2 scope match' $o/.g2-scope.err | tail -1 | sed 's/^/  /'
grep -a -A4 '^G2 surf:' $o/.g2-surf.err | head -15
s=`grep -a '^G2 surf ((' $o/.g2-surf.err | tail -1`
case $s in *zz-fin.l) ;; *) fail "surf stopped early: `grep -a -v '^G2 ' $o/.g2-surf.err | tail -1`";; esac
case $s in *"(diff 0)"*) ;; *) fail "a surface ev hands the hook is no print of core's";; esac
echo "  $s"
sed 's/^/  /' $o/.g2-gen.err
sed 's/^/  /;s/$/ (weighted to cells)/' $o/.g2-genc.err
[ $rc = 0 ] && echo "  glaze2: base, print and scope agree, print under a 16 MB budget too; each surface is core's print"
exit $rc
