#!/bin/sh
# test/gate/avr328pboard.sh -- mooncc's avr images on an atmega328p: test/avr/rt.c (the runtime's helpers
# and crt0's memory) and test/avr/isr.c (timer1's handlers firing through main's work), each linked for
# the 328p, written into its flash by src/tools/avrprog.l through its optiboot, then reset and read
# off its uart. green is each answering as the host's build of it prints. a host with the avr328p-uart
# cap holds the board, its tty fact giving BEE_TTY; a love of the host's own machine goes along. it
# writes the flash: by name only
# usage: avr328pboard.sh LOVE OUTDIR
. test/gate/skip.sh
. test/gate/shiplove.sh
set -u

t=test_avr328p_board love=$1 d=$2/avr328pboard
fail() { echo "FAIL $t: $*" >&2; exit 1; }
"$love" bee --on avr328p-uart --probe >/dev/null 2>&1 || gate_skip "$t: skipped (no host with avr328p-uart answers)"

rm -rf "$d"; mkdir -p "$d/ship"
: > "$d/want"
for p in rt isr; do
  "$love" mooncc -O2 -DHOST test/avr/$p.c -o "$d/$p.host" || fail "mooncc could not build test/avr/$p.c for the host"
  echo "$p $("$d/$p.host")" >> "$d/want"
  "$love" mooncc -t avr -mmcu=atmega328p -O2 test/avr/$p.c -o "$d/$p.elf" || fail "mooncc could not link test/avr/$p.c for the 328p"
  "$love" objcopy -O binary "$d/$p.elf" "$d/ship/$p.bin" || fail "objcopy could not lay $p.elf's flash"
done
there=$(ship_love "$love" avr328p-uart) || fail "no love to run on the host"
cp "$there" "$d/ship/love"
cp src/tools/avrprog.l "$d/ship/"
# rt sends 4 bytes, isr 5; the flash as it was before each write is kept beside, then dropped
cat > "$d/ship/run.sh" <<'EOF'
[ -n "${BEE_TTY:-}" ] || { echo "the host names no tty"; exit 1; }
for p in rt:4 isr:5; do
  b=${p%:*} n=${p#*:}
  ./love avrprog.l -p "$BEE_TTY" 328p write $b.bin $b.old > $b.log 2>&1 || { cat $b.log; echo "$b: the write failed"; exit 1; }
  printf '%s ' $b
  ./love avrprog.l -p "$BEE_TTY" 328p listen $n || { echo "$b: no answer off the uart"; exit 1; }
done
EOF

out=$("$love" bee --on avr328p-uart --ship "$d/ship" -- sh run.sh 2>&1)
rc=$?
echo "$out" | tr -d '\r' | grep -E '^(rt|isr) \(' > "$d/got"
[ $rc = 0 ] && cmp -s "$d/got" "$d/want" || { echo "$out"; echo "want: $(cat "$d/want")"; fail "the board answered otherwise than the host (rc $rc)"; }
got=$(cat "$d/got")
rm -rf "$d"
echo "$t: rt.c and isr.c written into the 328p's flash through optiboot, each answering off its uart as the host's build: $(echo $got)"
