#!/bin/sh
# test/gate/rebind.sh LOVE LOVE0 -- test/gate/rebind.l three ways: the glazed love, the same with
# LOVE_NO_GLAZE=1, and love0; each must answer the let law
love=$1 love0=$2 want='(2 10 2 4 missing missing 5 7 (43 7) (1 2))'
g=$($love test/gate/rebind.l 2>&1 | tail -1)
u=$(LOVE_NO_GLAZE=1 $love test/gate/rebind.l 2>&1 | tail -1)
z=$(LOVE_NO_IMAGE= $love0 test/gate/rebind.l 2>&1 | tail -1)
[ "$g" = "$want" ] || { echo "FAIL rebind (glazed): want $want, got $g"; exit 1; }
[ "$u" = "$want" ] || { echo "FAIL rebind (unglazed): want $want, got $u"; exit 1; }
[ "$z" = "$want" ] || { echo "FAIL rebind (love0): want $want, got $z"; exit 1; }
echo "rebind: a rebinding updates, an early read takes the outer -- glazed, unglazed and in love0"
