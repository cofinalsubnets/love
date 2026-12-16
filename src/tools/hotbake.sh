#!/bin/sh
# src/tools/hotbake.sh -- the profiles of the hot-first bake: a plain `love bake` lays the objects
# a short run touches first, by the hot.prof the binary carries, so a lazy wake decodes a few
# chunks, not one in two, and glazes by the hot.calls it carries.
#   sh src/tools/hotbake.sh -p RAW PROF CAT  profile RAW, writing "anchor offset length" ranges to PROF
#   sh src/tools/hotbake.sh -c RAW CALLS CAT profile RAW's calls, writing "key exponent" to CALLS for those kept
# the call profile: a leaf (a body that neither loops nor drives), or one the glaze's cost rule
# declines, keeps its native only when the workloads below called it 2 ** 10 times or more; each is
# known by its name key (glaze.l nmkey), so one profile serves every arch. its bake gives each a
# counting cell, each count the last power of two it passed, and CALLS keeps that power's exponent.
# the word ranges are of the image the call profile glazes, so -p bakes by the tree's hot.calls.
# the profile is kept in the tree so the image is a function of the tree alone, not of the
# page size or libc of the machine that bakes it. a change to anything baked moves the
# heap under it: `make hotprof` writes it again, and test_bakerep fails while it is stale.
# the RAW profiled is the Makefile's prof_raw, a link carrying the tree less hot.prof and
# hot.calls: a profile never measures itself, so one pass is its fixed point.
# `bake --profile layout` bakes RAW with page-sized stream chunks, and -p runs the fixed workloads below on
# that, each recording the chunks it woke (LOVE_TOUCH_OUT). both bakes are of the one crew,
# so their heaps agree word for word. each range is kept by the nearest string before it, the same
# bytes on every arch, and the bake finds it again in its own heap (image.c img_resolve). the workloads read only files made here and the tree's
# own sources, under an empty environment, and the binary runs as `love` off PATH: a verb is found by the name it
# is run as, so any other name touches other slots.
set -u
here=$(cd "$(dirname "$0")" && pwd) || exit 1
if [ "${1:-}" = -c ]; then
  raw=$2 calls=$3 cat=$4
  d=$(mktemp -d) || exit 1
  trap 'rm -rf "$d"' EXIT
  # the counting image: each leaf a counting cell, each count appended to LOVE_BAKE_COUNT
  env LOVE_NO_IMAGE=1 "$raw" bake --profile calls -o "$d/love" -l "$cat" || exit 1
  mkdir "$d/w" || exit 1
  ln -s "$here/../.." "$d/w/t" || exit 1
  i=0
  while [ $i -lt 2000 ]; do
    echo "row$((i % 37)) $((i * i % 1009)) of the fixture, $((i % 11)) left: abc$((i % 5))"
    i=$((i + 1))
  done > "$d/w/in"
  # ..and a preprocessed TU, what cpp sees of a header-heavy one: line markers, joined strings
  i=0
  while [ $i -lt 1200 ]; do
    printf '# 1 "include/h%d.h" 1 3\nstatic char const t%d[] __attribute__((unused)) = "s%d\\tof" " the fixture\\n" "%%d \\x41\\\\";\n# %d "t.c" 2\n\n' \
      $i $i $i $((i * 4 + 3))
    i=$((i + 1))
  done > "$d/w/fx.i"
  # the tree's C is read by one relative path, so the counts never carry where the tree is
  run() { (cd "$d/w" && env -i PATH="$d" LOVE_BAKE_COUNT="$d/count" love "$@" > /dev/null 2>&1 < /dev/null); }
  for c in cb compress/zstd; do run mooncc -D tco=1 -It -It/src/love -It/src/inle -c "t/src/love/$c.c" -o o; done
  run mooncc -c fx.i -o o
  run sed -n 's/^\(row[0-9]*\) \([0-9]*\)/\2 \1/p' in
  run sed -E '/left: abc[13]/{s/[0-9]+/N/g;y/abc/ABC/};3,9d' in
  run awk '{ n[$1] += $2; s += length($0) } END { for (k in n) t += n[k]; print t, s }' in
  run awk '$2 ~ /^[0-9]+7$/ { printf "%s %d\n", toupper($1), $2 * 2 }' in
  # the apps and commands, each its own hot set: a build, the kore tools, vi, lore. no shell script:
  # a leaf its forks run native wakes again in every child
  i=0
  { echo 'all: o/x0'; while [ $i -lt 200 ]; do
      echo "o/x$i: o/x$((i + 1)) \$(wildcard t/src/love/*.h)"; printf '\t@echo $@ $(patsubst %%.h,%%.o,$(notdir $^))\n'
      i=$((i + 1)); done; echo 'o/x200:'; } > "$d/w/Makefile"
  run make -n
  run sort -k2 -n in
  run grep -rn 'lvm_' t/src/love/love.h
  run diff t/src/love/love.c t/src/love/ev.c
  run find t/src/apps -name '*.l'
  run gzip -c in
  for p in ps-args lf-lines r1-chain; do run pic "t/test/gpic/$p.pic"; done
  run libra t/src/apps/kore/core.l
  run -e "(borrow '(vi cli posix)) (: (bytes s) (: (go i acc) (i < 0 ? acc (go (i - 1) (s i . acc))) (go (#s - 1) ())) ls (split \"\\n\" (slurp (open \"t/src/apps/kore/text.l\" \"r\"))) ks \"/lines\\rnnnciwrows\\033jjddp10jyyP:s/acc/ac/g\\r:%s/n/N/g\\rGggdGu200jx.x.x.\\033:1,40>\\r\" (go k st) (k = 0 ? st (go (k - 1) (vfeed st (bytes ks)))) _ (go 20 (vnew ls \"t.l\")) 0)"
  # the savers at a fixed moon, and court in its own run below at a fixed time: a saver left to the
  # clock would profile the hour (pom's phase) and the year (court's)
  run -e "(borrow 'saver) (: (go nms) (two? nms ? ((: (f t) (t < 8 ? (saver-frame <nms 40 120 (t * 100) 0.5, f (t + 1)) 0)) 0, go >nms) 0) _ (go (filter (n \\ !(n = \"court\")) saver-names)) 0)"
  for g in court stones; do
    run -e "(borrow '($g view posix)) (: kb (view-bind view-binds $g-binds) st ($g-new 120 40 [(1.0 * 1790812800 + 15.0 * 3600.0) 3600]$([ $g = stones ] && echo ' 7')) keys [107 107 107 104 107 108 107 106 107 107] (go i) (i < 10 ? ($g-step st (kb (keys (i % 10))), $g-move st, $g-frame st, go (i + 1)) 0) _ (go 0) 0)"
  done
  [ -s "$d/count" ] || { echo "hotbake: $raw counted no calls" >&2; exit 1; }
  (cd "$d" && env -i PATH="$d" love awk '$2 > m[$1] { m[$1] = $2 } END { for (i in m) { e = 0; for (v = m[i]; v > 1; v = int(v / 2)) e++; if (e >= 10) print i, e } }' count \
     | env -i PATH="$d" love sort) > "$calls"
elif [ "${1:-}" = -p ]; then
  raw=$2 prof=$3 cat=$4
  d=$(mktemp -d) || exit 1
  trap 'rm -rf "$d"' EXIT
  env LOVE_NO_IMAGE=1 LOVE_ANCHOR_OUT="$d/anchors" "$raw" bake --profile layout "$here/hot.calls" -o "$d/love" -l "$cat" || exit 1
  mkdir "$d/w" || exit 1
  i=0
  while [ $i -lt 40 ]; do
    echo "line $((i * 7 % 40)) of the lvm fixture: $((i * i)) words, $((40 - i)) left"
    i=$((i + 1))
  done > "$d/w/in"
  echo 'int main(void) { return 0; }' > "$d/w/m.c"
  i=0
  { echo 'all: o/x0'; while [ $i -lt 40 ]; do
      echo "o/x$i: o/x$((i + 1)) in"; printf '\t@echo $@ $(patsubst %%.c,%%.o,$(notdir $^))\n'
      i=$((i + 1)); done; echo 'o/x40:'; } > "$d/w/Makefile"
  run() { (cd "$d/w" && env -i PATH="$d" LOVE_TOUCH_OUT="$d/touch" love "$@" > /dev/null 2>&1 < /dev/null); }
  run -e 1
  run echo hi
  run ls .
  run cat in
  run sort in
  run grep -c lvm in
  run wc in
  run head -3 in
  run tail -3 in
  (cd "$d/w" && env -i PATH="$d" LOVE_TOUCH_OUT="$d/touch" love tr a-z A-Z < in > /dev/null 2>&1)
  run cut -d' ' -f2 in
  run sed 's/line/row/' in
  run awk '{ s += $2 } END { print s }' in
  # a script's own machinery: a loop, a builtin, a verb in-process and one forked. no pipe: its
  # stages run at once, and a fork starts with what its siblings woke so far, so it races
  run lush -c 'for f in a b; do test -n "$f" && echo "$f"; done; tr a-z A-Z < in; mkdir -p x; rm -r x'
  # a build whose wake is eager (not moonlibc's: HCC, the gcc lanes) records no touch
  [ -s "$d/touch" ] || { echo "hotbake: $raw woke eagerly, no profile" >&2; exit 1; }
  # the toolchain's class, laid after the commands' so it never thins theirs: an empty range ends a class
  echo '0 0' >> "$d/touch"
  run cc -o m m.c
  # ..and make's, after it
  echo '0 0' >> "$d/touch"
  run make -n
  # each "a b" by its anchor, the last string at or before a that is the only one of its bytes; key 0 the base.
  # a class's ranges only add weight, so each class goes in heap order, an anchor written once for its run
  { echo '0 0'; cat "$d/anchors" 2> /dev/null; } > "$d/anc"
  (cd "$d" && env -i PATH="$d" love awk 'FNR == 1 { pass++ }
    pass == 1 { c[$2]++; next }
    pass == 2 { if (c[$2] == 1) { n++; o[n] = $1 + 0; k[n] = $2 } next }
    { a = $1 + 0; b = $2 + 0
      if (a >= b) { print cl++ + 0, 1, 0, 0, 0, 0; next }
      lo = 1; hi = n
      while (lo < hi) { m = int((lo + hi + 1) / 2); if (o[m] <= a) lo = m; else hi = m - 1 }
      print cl + 0, 0, a, k[lo], a - o[lo], b - a }' anc anc touch |
    env -i PATH="$d" love sort -n -k1,1 -k2,2 -k3,3 -k6,6 |
    env -i PATH="$d" love awk 'NF != 6 { print "hotbake: a bad range: " $0 > "/dev/stderr"; exit 1 }
      $2 == 1 { print "0 0 0"; p = ""; next }
      { k = $4 "" }
      k == p { print $5, $6; next }
      { print k, $5, $6; p = k }') > "$prof"
else
  echo "usage: hotbake.sh -c RAW CALLS CAT | -p RAW PROF CAT" >&2
  exit 2
fi
