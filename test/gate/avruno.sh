#!/bin/sh
# test/gate/avruno.sh IMAGE -- one flash image on qemu's uno, as ccbat's avr run.c lays it: main's
# int comes out the uart low byte first and the image spins. the low byte is the status, both bytes
# the output; 124 when they do not come in 50 s, so qemu is gone before the batch's timeout fires
b=$1
o=$b.uart
: > "$o"
qemu-system-avr -M uno -display none -monitor none -serial "file:$o" -bios "$b" < /dev/null > /dev/null 2>&1 &
p=$!
i=0
while [ "$(wc -c < "$o")" -lt 2 ]; do
  i=$((i + 1))
  [ $i -le 1000 ] || { kill $p; wait $p 2> /dev/null; exit 124; }
  sleep 0.05
done
kill $p; wait $p 2> /dev/null
set -- $(od -An -tu1 -N2 "$o")
echo "$1 $2"
exit $1
