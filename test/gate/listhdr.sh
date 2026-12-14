#!/bin/sh
# the kernel's file lists follow the file list, not the Makefile's mtime: a list newer than the
# Makefile but stale, as a cp -a seed leaves one, is laid again; a current one is left alone.
# each is put back byte for byte with its own mtime, so nothing that includes it rebuilds.
# $1 the make to run
mk=${1:?usage: listhdr.sh MAKE}
hs="out/lib/korelist.h out/lib/crewlist.h out/lib/distlist.h"
$mk -s $hs > /dev/null || { echo "FAIL listhdr: make $hs"; exit 1; }
for h in $hs; do
  cp -p "$h" "$h.good" && printf '"src/stale.l"\n' > "$h"
done
$mk -s $hs > /dev/null || { echo "FAIL listhdr: make over stale lists"; exit 1; }
r=0
for h in $hs; do
  cmp -s "$h.good" "$h" || { echo "FAIL listhdr: a stale $h was not laid again"; r=1; }
  cp -p "$h.good" "$h" && rm -f "$h.good"
done
[ $r = 0 ] || exit 1
for h in $hs; do touch -r "$h" "$h.ref"; done
$mk -s $hs > /dev/null || { echo "FAIL listhdr: make over current lists"; exit 1; }
for h in $hs; do
  [ "$h" -nt "$h.ref" ] && { echo "FAIL listhdr: a current $h was laid again"; r=1; }
  rm -f "$h.ref"
done
[ $r = 0 ] || exit 1
echo "listhdr: ok -- a stale list is laid again, a current one kept"
