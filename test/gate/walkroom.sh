#!/bin/sh
# test/gate/walkroom.sh -- a walk's room: a hash, an = or a compare keeps its worklist off
# the heap, on the C stack and then love_realloc's, so a value bigger than any gap answers as
# it would in a roomy session.
# usage: sh test/gate/walkroom.sh LOVE
set -u
love=${1:-out/love}
d=out/.walkroom && mkdir -p $d
fails=0

# a 1.5M-long list: its hash walks a word an element, far past a fresh nursery's gap
printf '%s\n' '(: l (jot 1500000) m (map (+ 0) l) t {} _ (pin t l (quote v))' \
  ' (puts (show [(dig l) (peep t m 0) (l = m) (sort [m l] = [l m])] + "\n")))' > $d/big.l
tight=$(LOVE_BUDGET_MB=96 "$love" $d/big.l 2>&1)
roomy=$(LOVE_BUDGET_MB=1024 "$love" $d/big.l 2>&1)
[ "$tight" = "$roomy" ] || { echo "FAIL walkroom: at 96 MB '$tight', at 1024 MB '$roomy'"; fails=$((fails+1)); }
case $tight in *" v 1 1)") ;; *) echo "FAIL walkroom: the big list answered '$tight'"; fails=$((fails+1)) ;; esac

# nested past the stack's buffer: =, a tablet key and a sort grow their worklists
printf '%s\n' '(: (nest n x) (n = 0 ? x (nest (n - 1) [x n])) a (nest 200000 0) b (nest 200000 0) t {} _ (pin t a (quote v))' \
  ' (puts (show [(a = b) (peep t b 0) (sort [b a] = [a b])] + "\n")))' > $d/deep.l
out=$(LOVE_BUDGET_MB=96 "$love" $d/deep.l 2>&1)
[ "$out" = "(1 v 1)" ] || { echo "FAIL walkroom: the deep value answered '$out'"; fails=$((fails+1)); }

[ $fails = 0 ] || exit 1
echo "walkroom: a walk past the gap answers as in a roomy session, nested deep or long"
