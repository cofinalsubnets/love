#!/bin/sh
# test/gate/uulean.sh -- lean over uu2lean's modules. a line of DIR/order is a step, its modules
# independent, so they compile side by side, at most 4 and 2 GB each; free memory is read again
# before each one starts, and short of 4 GB past its 2 it waits for those running. a failed module
# or a sorry fails the lane
#
# usage: uulean.sh LEAN DIR      (from the repo root; LEAN is a word list, not a path)
set -u
lean=$1 d=$2
. test/gate/jobs.sh
jobs_for 2048
[ "$jobs_j" -gt 4 ] && jobs_j=4
one() {
  LEAN_PATH=$d $lean -o $d/$1.olean $d/$1.lean > $d/$1.out 2>&1 || echo $1 >> $d/.bad
}
roomy() {
  [ -n "${TEST_JOBS:-}" ] && return 0
  a=$(awk '/^MemAvailable:/ { print int($2 / 1024) }' /proc/meminfo 2> /dev/null)
  [ -z "$a" ] || [ "$a" -ge 6144 ]
}
rm -f $d/.bad
while read -r line; do
  n=0
  for m in $line; do
    if [ "$n" -ge "$jobs_j" ] || { [ "$n" -gt 0 ] && ! roomy; }; then wait; n=0; fi
    one $m &
    n=$((n + 1))
  done
  wait
  if [ -s $d/.bad ]; then
    for m in $(cat $d/.bad); do echo "== $m"; cat $d/$m.out; done
    exit 1
  fi
done < $d/order
cat $d/*.out > out/.uulean.out
if grep -q sorryAx out/.uulean.out; then cat out/.uulean.out; exit 1; fi
exit 0
