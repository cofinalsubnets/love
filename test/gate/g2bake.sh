# test_glaze2_bake: the egg baked under LOVE_GLAZE=2, by the call profile the raw carries and again
# as a counting image. the closures made before the glaze2 module is in wait in a queue: the first
# image says they drained, some to natives and some left to ev, and passes the corpus under
# LOVE_GLAZE=2; the second counts a queued word's calls from zero (snap.c lays a counting cell 0).
# usage: g2bake.sh RAW OUTDIR CAT FILE..
. test/gate/skip.sh
set -u
raw=$1; o=$2; cat=$3; shift 3
w=$o/.g2bake
mkdir -p $w || exit 1
fail() { echo "FAIL glaze2_bake: $*"; exit 1; }
LOVE_NO_IMAGE=1 LOVE_GLAZE=2 LOVE_BUDGET_MB=1024 $raw bake -o $w/love -l $cat > $w/bake.log 2>&1 \
  || fail "the bake by the call profile died: `tail -1 $w/bake.log`"
LOVE_GLAZE=2 $w/love test/glaze2/bake.l > $w/ask.out 2>&1 < /dev/null
grep -a -q '^g2bake (1 1 1 1 1 1 1 1) ' $w/ask.out || fail "the baked image: `tail -1 $w/ask.out`"
cat "$@" > $w/corpus.l || exit 1
LOVE_GLAZE=2 $w/love $w/corpus.l > $w/corpus.out 2>&1 < /dev/null || fail "the corpus on the baked image: `tail -1 $w/corpus.out`"
grep -a -q 'tests pass' $w/corpus.out || fail "the corpus on the baked image did not finish: `tail -1 $w/corpus.out`"
LOVE_NO_IMAGE=1 LOVE_GLAZE=2 LOVE_BUDGET_MB=1024 $raw bake --profile calls -o $w/lovec -l $cat > $w/bakec.log 2>&1 \
  || fail "the counting bake died: `tail -1 $w/bakec.log`"
: > $w/count
LOVE_BAKE_COUNT=$w/count $w/lovec test/glaze2/bakecount.l > $w/count.out 2>&1 < /dev/null || fail "the counting image: `tail -1 $w/count.out`"
for n in 1 32; do
  grep -q "^map:1 $n\$" $w/count || fail "a queued word's calls are not counted from zero (map:1 $n): `grep -c . $w/count` lines"
done
echo "glaze2_bake: ok (`sed -n 's/^g2bake ([1 ]*) //p' $w/ask.out`)"
