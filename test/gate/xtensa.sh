#!/bin/sh
# test/gate/xtensa.sh -- holo's xtensa backend run whole on qemu-xtensa's dc233c, an LX core
# with the esp32's mul32, div32 and sext: test/holo/xtrun.l lays its checks as one linux
# program, which exits 42 when every answer held and 100+n at the first miss; test/holo/xtlink.l
# links its objects, a call0 and a j past their reach by veneers and an l32r from a .literal
# laid behind its code, which exit 42 too; test/holo/xtdata.c, by mooncc under -Tdata, finds
# its constants with the data.
# usage: xtensa.sh LOVE OUTDIR
. test/gate/skip.sh
set -u

name=test_xtensa
love=$1
d=$2/xtensa
mkdir -p "$d"
fail() { echo "FAIL $name: $*"; exit 1; }

command -v qemu-xtensa > /dev/null 2>&1 || gate_skip "$name: skipped (no qemu-xtensa)"
cat src/holo/holo.l src/holo/xtensa.l test/holo/xtrun.l \
  | XT_OUT="$d/run.elf" $love > "$d/law.log" 2>&1 || { cat "$d/law.log"; fail "love could not lay xtrun.l"; }
chmod +x "$d/run.elf"
timeout 60 qemu-xtensa -cpu dc233c "$d/run.elf"
a=$?
[ "$a" -eq 42 ] || fail "the program answered $a, want 42 (100+n names the first miss in test/holo/xtrun.l)"
XT_OUT="$d/link.elf" $love test/holo/xtlink.l > "$d/link.log" 2>&1 || { cat "$d/link.log"; fail "love could not link xtlink.l"; }
chmod +x "$d/link.elf"
timeout 60 qemu-xtensa -cpu dc233c "$d/link.elf"
a=$?
[ "$a" -eq 42 ] || fail "the linked program answered $a, want 42"
# qemu maps a segment only at an address congruent to its file offset, and a bare link lays the
# data run straight after the code: link once for that offset (the second program header's)
xtdata() { LOVE_NO_IMAGE= $love mooncc -t xtensa -nostdlib -Ttext 0x10000 -Tdata "$1" -o "$d/data.elf" test/holo/xtdata.c \
  > "$d/data.log" 2>&1 || { cat "$d/data.log"; fail "mooncc could not build xtdata.c"; }; }
xtdata 4194304
off=$(od -An -tu4 -j 88 -N 4 "$d/data.elf" | tr -d ' ')
xtdata $((4194304 + off % 4096))
timeout 60 qemu-xtensa -cpu dc233c "$d/data.elf"
a=$?
[ "$a" -eq 42 ] || fail "xtdata.c answered $a, want 42 (100+n names the miss)"
# a bare link that pulls the runtime: setjmp's leaves and the soft doubles come from the archive
LOVE_NO_IMAGE= $love mooncc -t xtensa -Isrc/apps/moon/include -Ttext 0x10000 -o "$d/jmp.elf" test/holo/xtjmp.c \
  > "$d/jmp.log" 2>&1 || { cat "$d/jmp.log"; fail "mooncc could not build xtjmp.c"; }
timeout 60 qemu-xtensa -cpu dc233c "$d/jmp.elf"
a=$?
[ "$a" -eq 42 ] || fail "xtjmp.c answered $a, want 42 (100+n names the miss in test/t32/libj.c)"
echo "$name: $(sed -n 's/^xtrun: //p' "$d/law.log"), every answer as love's own on qemu-xtensa; objects linked and run, far calls by veneers, .literal behind its code; -Tdata's constants with the data; setjmp and longjmp from the runtime"
