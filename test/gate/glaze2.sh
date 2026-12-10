# test_glaze2: the glaze rewrite's core held to ev over the corpus, run four ways on the egg:
# base (ev), print (core printed back, run by ev), core (cint) and scope (ev's imports against
# core's captures). usage: glaze2.sh LOVE OUTDIR FILE..
set -u
love=$1; o=$2; shift 2
src=src/love/glaze2
cat $src/core.l $src/resolve.l $src/cint.l test/glaze2/corpus.l > $o/.g2.l || exit 1
for mode in base print core scope; do
  LOVE_NO_IMAGE=1 LOVE_NO_MOP=1 LOVE_NO_GLAZE=1 G2DEBUG=1 G2MODE=$mode G2FILES="$*" \
    $love $o/.g2.l > $o/.g2-$mode.out 2> $o/.g2-$mode.err &
done
wait
rc=0
fail() { echo "FAIL glaze2: $*"; rc=1; }
for mode in base print core scope; do
  grep -a -q '^G2 [^ ]*zz-fin.l' $o/.g2-$mode.err || fail "$mode stopped early: `grep -a -v '^G2 ' $o/.g2-$mode.err | tail -1`"
  grep -a '^G2 FAIL' $o/.g2-$mode.err | head -3 | sed "s/^/  $mode: /"
done
grep -a -q '^G2 FAIL' $o/.g2-base.err && fail "base fails a test"
grep -a -q '^G2 FAIL' $o/.g2-print.err && fail "print fails a test"
# the corpus ends on its elapsed time, which no two runs share
for mode in base print core scope; do
  sed 's/ in [0-9.]* seconds$//' $o/.g2-$mode.out > $o/.g2-$mode.cmp
done
cmp -s $o/.g2-base.cmp $o/.g2-print.cmp || fail "print's output differs from base's"
grep -a -q '^G2 FAIL' $o/.g2-core.err && fail "core fails a test"
cmp -s $o/.g2-base.cmp $o/.g2-core.cmp || fail "core's output differs from base's"
grep -a -A2 '^G2 scope:' $o/.g2-scope.err | head -9
grep -a -q '^G2 scope:' $o/.g2-scope.err && fail "a lambda's imports differ from its captures"
grep -a '^G2 scope match' $o/.g2-scope.err | tail -1 | sed 's/^/  /'
[ $rc = 0 ] && echo "  glaze2: base, print, core and scope agree"
exit $rc
