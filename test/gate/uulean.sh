#!/bin/sh
# test/gate/uulean.sh -- lean over uu2lean's modules. a line of DIR/order is a step, its modules
# independent, so they compile side by side, at most 4 and 2 GB each. a failed module or a
# sorry fails the lane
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
rm -f $d/.bad
while read -r line; do
  for m in $line; do jobs_each one $m; done
  wait
  jobs_n=0
  if [ -s $d/.bad ]; then
    for m in $(cat $d/.bad); do echo "== $m"; cat $d/$m.out; done
    exit 1
  fi
done < $d/order
cat $d/*.out > out/.uulean.out
if grep -q sorryAx out/.uulean.out; then cat out/.uulean.out; exit 1; fi
exit 0
