#!/bin/sh
# test/gate/bakerep.sh -- a bake is a function of the TREE, not of the machine.
#
# two bakes of one binary must be the same bytes, so a release can be checked by its hash
# and two people can agree they have the same artifact. what breaks it is always the
# baker's environment reaching the image: an address kept as itself (carrying the ASLR
# base), a pair of addresses whose GAP is preserved, a W^X pointer from a randomized
# mapping, a duration frozen from whichever machine baked.
#
# seconds, and it rides the slow gate on purpose: test_distboot proves the same law over
# the whole circle, but it is opt-in and minutes long, so a regression would sit unnoticed
# until a release.
#
# the path is NOT in the image -- `love-image` is the literal "<baked>" wherever the binary
# carries its own .image section (src/love/main.c), and a bake unpins it besides. the two below run
# at one path because that is the question's shape, bake THIS binary twice.
#
# usage: bakerep.sh OUTDIR PROFRAW  (the link the profile is taken of, the Makefile's prof_raw)
set -u

ho=$(cd "$1" && pwd) || exit 1
praw=${2:?bakerep.sh OUTDIR PROFRAW}
w=$(mktemp -d)
trap 'rm -rf "$w"' EXIT
fail() { echo "FAIL test_bakerep: $*" >&2; exit 1; }
. test/gate/skip.sh

[ -x "$ho/love" ] || fail "no $ho/love"
cp "$ho/love" "$w/seed" || fail "cannot copy $ho/love"

for i in 1 2; do
  cp "$w/seed" "$w/love" || fail "cannot stage bake $i"
  ( cd "$w" && ./love bake ) > "$w/bake$i.log" 2>&1 \
    || { cat "$w/bake$i.log"; fail "bake $i failed"; }
  mv "$w/love" "$w/b$i" || fail "bake $i produced nothing"
done

if ! cmp -s "$w/b1" "$w/b2"; then
  echo "  the two bakes differ in $(cmp -l "$w/b1" "$w/b2" 2>/dev/null | wc -l) bytes" >&2
  off=$(cmp "$w/b1" "$w/b2" 2>&1 | sed 's/.*byte //;s/,.*//')
  echo "  first at byte $off" >&2
  fail "a bake is not reproducible -- something of the MACHINE is in the image"
fi

# ..and the same bytes under a DIFFERENT GC BUDGET, through the crew bake the build runs:
# the canonical intern and serial orders make the bake a function of the live set alone.
# cwd stays the TREE, and that one is load-bearing -- the egg boot reads modules through
# cwd lib/. the path both lanes bake at is not.
for lane in "b4:LOVE_BUDGET_MB=128" "b3:"; do
  cp "$w/seed" "$w/love" || fail "cannot stage the budget bake"
  env LOVE_NO_IMAGE=1 ${lane#*:} "$w/love" bake -l "$ho/.dist-cat.l" > "$w/bake.log" 2>&1 \
    || { cat "$w/bake.log"; fail "crew bake (${lane#*:}) failed"; }
  mv "$w/love" "$w/${lane%%:*}" || fail "crew bake produced nothing"
done
cmp -s "$w/b3" "$w/b4" \
  || fail "the GC budget is in the image -- a bake must not care when collections fire"

# ..and the hot-first bake the build runs (src/tools/hotbake.sh): its glaze comes of the tree's
# call profile and its layout of the tree's hot profile, so each taken now must be the one the
# tree holds. an eager build (HCC) and a page other than 4 KiB profile differently, and are not
# asked the layout
calls() { sh src/tools/hotbake.sh -c "$praw" "$w/$1" "$ho/.dist-cat.l" > "$w/calls.log" 2>&1; }
calls c1 || { cat "$w/calls.log"; fail "the call profile failed"; }
calls c2 || { cat "$w/calls.log"; fail "the second call profile failed"; }
cmp -s "$w/c1" "$w/c2" || fail "the call profile is not reproducible -- it carries something of the machine"
cmp -s "$w/c1" src/tools/hot.calls || fail "src/tools/hot.calls is stale for this tree: make hotprof"
ps=$(getconf PAGESIZE 2>/dev/null || echo 4096)
prof() { sh src/tools/hotbake.sh -p "$praw" "$w/$1" "$ho/.dist-cat.l" > "$w/hot.log" 2>&1; }
if [ "$ps" != 4096 ]; then
  echo "  (hot profile not compared: the page is $ps bytes)"
elif ! prof p1; then
  grep -q "woke eagerly" "$w/hot.log" || { cat "$w/hot.log"; fail "the profile failed"; }
  echo "  (hot profile not compared: this build wakes eagerly)"
else
  prof p2 || { cat "$w/hot.log"; fail "the second profile failed"; }
  cmp -s "$w/p1" "$w/p2" || fail "the hot profile is not reproducible -- it carries something of the machine"
  cmp -s "$w/p1" src/tools/hot.prof || fail "src/tools/hot.prof is stale for this tree: make hotprof"
fi

# ..and the roster an egg lays is this tree's
"$ho/love" -e '((cite (quote roster) (quote roster-map)) out, flush out, quit 0)' > "$w/map" 2>&1 \
  || { cat "$w/map"; fail "the roster map failed"; }
cmp -s "$w/map" src/tools/roster.map || fail "src/tools/roster.map is stale for this tree: make rostermap"

# ..and the heap is the crew's, not the carried source's: prof_raw differs from love.raw only in
# the profiles it carries, so their images by one profile are one byte string -- the header's
# fingerprint and carried-C digest included, which a binary's address would break. a table keyed
# by a binary address, which the carried source moves, breaks it too. both bake to one path: the
# path a bake writes is in its heap
if [ "$praw" != "$ho/love.raw" ]; then
  for r in p:"$praw" r:"$ho/love.raw"; do
    env LOVE_NO_IMAGE=1 "${r#*:}" bake --profile layout src/tools/hot.calls -l "$ho/.dist-cat.l" "$w/img" > "$w/img.log" 2>&1 \
      || { cat "$w/img.log"; fail "the image bake of ${r#*:} failed"; }
    mv "$w/img" "$w/i${r%%:*}" || fail "cannot keep the image of ${r#*:}"
  done
  cmp -s "$w/ip" "$w/ir" || fail "the carried source is in the heap: prof_raw and love.raw bake different images"
  # ..and each wakes the other's: the tables and the C are one tree's
  out=$(env -u LOVE_NO_IMAGE "$praw" wake "$w/ir" -e '(puts "woke")' 2>&1)
  case $out in *woke*) ;; *) fail "prof_raw will not wake love.raw's image: [$out]" ;; esac
  # ..and a header naming other tables (bytes 32..39, fp) or other C (48..55, src), or with another
  # digest (80..87, sum), is refused, saying which
  for f in 32:"tables differ" 48:"other C" 80:"damaged"; do
    o=${f%%:*}
    { head -c $o "$w/ir"; printf 'XXXXXXXX'; tail -c +$((o + 9)) "$w/ir"; } > "$w/ix"
    out=$("$praw" wake "$w/ix" -e '(puts "woke")' 2>&1)
    case $out in *"${f#*:}"*) ;; *) fail "a header with byte $o moved wakes or says the wrong thing: [$out]" ;; esac
  done
  # ..and an image of the format before the digests (magic ..07) is another format
  { head -c 7 "$w/ir"; printf 7; tail -c +9 "$w/ir"; } > "$w/ix"
  out=$("$praw" wake "$w/ix" -e '(puts "woke")' 2>&1)
  case $out in *"another format"*) ;; *) fail "an ..07 image wakes or says the wrong thing: [$out]" ;; esac
fi

# ..and the bake WORD in an ordinary run, the road the build's compiler image takes (love0, the
# moon cat, then `image bake`): no main's bake branch runs there, so whatever a boot leaves in a
# global rides in. two to one path are the same bytes
if [ -x "$ho/love0" ] && [ -f "$ho/.mooncc-cat.l" ]; then
  for i in 1 2; do
    "$ho/love0" -l "$ho/.mooncc-cat.l" -e "(? ((cite (quote image) (quote bake) \"$w/mi\") = 1) (quit 0) (quit 1))" < /dev/null > "$w/mi.log" 2>&1 \
      || { cat "$w/mi.log"; fail "love0 could not bake the compiler image"; }
    mv "$w/mi" "$w/m$i" || fail "the compiler image bake $i produced nothing"
  done
  cmp -s "$w/m1" "$w/m2" \
    || fail "the bake word is not reproducible: two compiler images differ in $(cmp -l "$w/m1" "$w/m2" | wc -l) bytes -- something of the boot is in a global"
else
  gate_partly "  (the compiler image leg skipped: no $ho/love0 or its cat)"
fi

# ..and the thing still has to WAKE: a bake that is reproducible and dead passes everything
# above. GREP, never a whole-output compare -- `-e` prints the form's value as well as
# anything it said, so a probe that puts "x" answers `x"x"`.
out=$(cd "$w" && env -u LOVE_NO_IMAGE ./b1 -e '(puts (? (3 = 1 + 2) "wake-ok" "wake-bad"))' 2>&1) \
  || fail "the reproducible bake does not run"
case $out in *wake-ok*) ;; *) fail "the reproducible bake woke wrong: [$out]" ;; esac

# THE TWO STATES (src/love/image.c): a binary is baked or raw, and each state emits the other --
# a bake takes the crew off the carried source where no -l names one, and -n lays the
# section's stub back. the round trip has to land on the bytes it started from, both ways.
# it runs in $w, with no tree in reach, because that is the claim: the source is aboard.
cp "$w/b1" "$w/love" || fail "cannot stage the round trip"
( cd "$w" && ./love bake -n -i ) > "$w/rt.log" 2>&1 \
  || { cat "$w/rt.log"; fail "the strip failed"; }
cmp -s "$w/love" "$ho/love.raw" || fail "a stripped artifact is not the link it was baked from"
( cd "$w" && ./love bake -i ) > "$w/rt.log" 2>&1 \
  || { cat "$w/rt.log"; fail "the carried-source bake failed"; }
cmp -s "$w/love" "$w/b1" || fail "raw -> baked did not land on the bake it came from"
rm -f "$w/love"

echo "test_bakerep: two bakes of one binary are the same bytes, it wakes, and the raw/baked pair round-trips to the byte ($(sha256sum < "$w/b1" | cut -c1-16)..)"
