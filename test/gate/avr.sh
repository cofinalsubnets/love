#!/bin/sh
# test/gate/avr.sh -- holo's avr: test/holo/avrlaw.l holds the interpreter (avrrun.l) to the manual's
# flags and the refusals of a family; test/holo/avrcodec.l lays a corpus of every row of avr-tab, which
# llvm-mc assembles and llvm-objdump reads back as decode.l does; test/holo/avrqemu.l runs one image in
# the interpreter and on qemu's uno, whose bytes out the uart must agree; kore's objdump -d reads
# clang's object as llvm-objdump does; test/holo/avrobj.l lays an object
# whose relocations are llvm-mc's, which lld links alike; test/holo/avrlink.l links through holo as lld does
# and test/avr/rt.c through mooncc's avr crt0 and runtime, run as the host runs it; test/avr/isr.c's interrupt
# handlers fire on qemu's uno through work that answers as the host's; test/avr/keep.c holds each
# runtime helper to every register but its answer; test/avr/dend.c's copy ends on the image's last byte;
# test/avr/blk.c's block copies and fills loop a byte a turn
# usage: avr.sh LOVE OUTDIR
. test/gate/skip.sh
set -u

name=test_avr
love=$1
d=$2/avr
mkdir -p "$d"
fail() { echo "FAIL $name: $*"; exit 1; }
src="src/love/holo/holo.l src/love/holo/avr.l src/love/holo/decode.l"

cat $src test/holo/avrrun.l test/holo/avrlaw.l | $love > "$d/law.log" 2>&1 || { cat "$d/law.log"; fail "the interpreter's laws"; }
grep -q 'avrlaw: 0 missed' "$d/law.log" || { cat "$d/law.log"; fail "avrlaw.l did not finish"; }

co=""
for t in llvm-mc llvm-objcopy llvm-objdump; do command -v $t > /dev/null 2>&1 || co="no $t"; done
if [ -z "$co" ]; then
  # the tidy ends of llvm's lines: the address, a tab, the text
  tidy() { sed -E 's/^[[:space:]]+//; s/:[[:space:]]+/:\t/; s/[[:space:]]+$//'; }
  for p in avr5:atmega32u4 avr25:attiny85; do
    f=${p%%:*}; c=${p##*:}
    cat $src test/holo/avrcodec.l | AVR_FAM=$f $love > "$d/$f.s" 2> "$d/$f.log" || { cat "$d/$f.log"; fail "avrcodec.l could not lay $f"; }
    llvm-mc --triple=avr --mcpu=$c -filetype=obj "$d/$f.s" -o "$d/$f.o" || fail "llvm-mc refused the $f corpus"
    llvm-objcopy -O binary -j .text "$d/$f.o" "$d/$f.bin" || fail "llvm-objcopy"
    llvm-objdump -d --no-show-raw-insn --mcpu=$c "$d/$f.o" | grep -E '^ *[0-9a-f]+:|^[[:space:]]+\.\.\.' | tidy > "$d/$f.ref"
    cat $src test/holo/avrcodec.l | AVR_FAM=$f AVR_BIN="$d/$f.bin" $love > "$d/$f.out" 2> "$d/$f.log" || { cat "$d/$f.log"; fail "a $f row laid back wrong"; }
    tidy < "$d/$f.out" > "$d/$f.txt"
    [ -s "$d/$f.ref" ] && cmp -s "$d/$f.ref" "$d/$f.txt" || { diff "$d/$f.ref" "$d/$f.txt" | head -10; fail "decode.l reads the $f corpus otherwise than llvm-objdump"; }
  done
  co="; every row of the table as llvm-mc and llvm-objdump have it, avr5 and avr25"
else
  gate_partly "$name: the table unchecked ($co)"; co=""
fi

qe=""
if command -v qemu-system-avr > /dev/null 2>&1; then
  cat $src test/holo/avrrun.l test/holo/avrqemu.l | AVR_OUT="$d/q.bin" AVR_REF="$d/q.ref" $love > "$d/q.log" 2>&1 || { cat "$d/q.log"; fail "avrqemu.l could not run"; }
  [ -s "$d/q.ref" ] || fail "the interpreter sent nothing"
  # the image ends in a jump to itself, so qemu is stopped once its bytes are in, or after 60 s
  rm -f "$d/q.got"
  qemu-system-avr -M uno -display none -monitor none -serial "file:$d/q.got" -bios "$d/q.bin" < /dev/null > "$d/qemu.log" 2>&1 &
  q=$!
  want=$(wc -c < "$d/q.ref"); n=0
  while [ $n -lt 60 ] && { [ ! -e "$d/q.got" ] || [ "$(wc -c < "$d/q.got")" -lt "$want" ]; }; do sleep 1; n=$((n + 1)); done
  sleep 1
  kill $q 2> /dev/null; wait $q 2> /dev/null
  cmp "$d/q.got" "$d/q.ref" || { cat "$d/qemu.log"; fail "qemu's uno answers otherwise than avrrun.l"; }
  qe="; one image alike in the interpreter and on qemu's uno"
else
  gate_partly "$name: qemu's run skipped (no qemu-system-avr)"
fi

kr=""
for t in clang llvm-objdump; do command -v $t > /dev/null 2>&1 || kr="no $t"; done
if [ -z "$kr" ]; then
  printf 'int x = 3;\nint g(int);\nint f(int a) { return g(a) + x; }\nint g(int a) { return a * x; }\nlong h(long a, char *p) { while (*p++) a += a << 3; return a; }\n' > "$d/k.c"
  for c in atmega32u4 attiny85; do
    clang --target=avr -mmcu=$c -Os -ffreestanding -c "$d/k.c" -o "$d/k.o" || fail "clang could not lay k.c"
    $love objdump -d "$d/k.o" > "$d/kore.txt" 2>&1; llvm-objdump -d "$d/k.o" > "$d/ref.txt" 2>&1
    cmp -s "$d/kore.txt" "$d/ref.txt" || { diff "$d/ref.txt" "$d/kore.txt" | head -10; fail "kore objdump -d reads $c's k.o otherwise than llvm-objdump"; }
  done
  kr="; kore's objdump -d as llvm's"
else
  gate_partly "$name: kore's objdump unchecked ($kr)"; kr=""
fi
ob=""
osrc="src/love/holo/holo.l src/love/holo/elf.l src/love/holo/avr.l src/love/holo/obj.l"
for t in llvm-mc llvm-readelf llvm-objcopy; do command -v $t > /dev/null 2>&1 || ob="no $t"; done
for p in avr5:atmega32u4 avr25:attiny85; do
  f=${p%%:*}; c=${p##*:}
  cat $osrc test/holo/avrobj.l | AVR_FAM=$f AVR_OBJ="$d/$f.our.o" $love > "$d/$f.obj.log" 2>&1 || { cat "$d/$f.obj.log"; fail "avrobj.l could not lay $f"; }
  grep -q 'avrobj: ok' "$d/$f.obj.log" || { cat "$d/$f.obj.log"; fail "avrobj.l did not finish"; }
  [ -z "$ob" ] || continue
  far=""; [ $f = avr5 ] && far='call ext
 call f
 jmp ext+6'
  cat > "$d/$f.ref.s" <<EOF
.text
.global f
f: rjmp f
 rjmp ext
 rjmp ext+4
 breq loc
 brne ext
 $far
 ldi r24, lo8(v+5)
 ldi r25, hi8(v+5)
 ldi r24, lo8(v-3)
 ldi r25, hi8(v-3)
 ldi r24, lo8(-(v+5))
 ldi r25, hi8(-(v+5))
 ldi r30, pm_lo8(ext)
 ldi r31, pm_hi8(ext)
 .word ext
loc: ret
.data
.global v
v: .word ext
 .word v+2
 .word pm(ext)
 .long ext
 .byte v
 .byte 0
EOF
  llvm-mc --triple=avr --mcpu=$c -filetype=obj "$d/$f.ref.s" -o "$d/$f.ref.o" || fail "llvm-mc refused the $f object"
  for x in our ref; do
    llvm-readelf -rW "$d/$f.$x.o" | awk '/R_AVR/ { print $1, $3, $5, $6, $7 } /^Relocation/ { print $3 }' > "$d/$f.$x.rel"
    for q in text data; do llvm-objcopy -O binary -j .$q "$d/$f.$x.o" "$d/$f.$x.$q" || fail "llvm-objcopy"; done
    llvm-readelf -h "$d/$f.$x.o" | sed -n 's/.*Flags: *\(0x[0-9a-fA-F]*\).*/\1/p' > "$d/$f.$x.fl"
  done
  [ -s "$d/$f.ref.rel" ] && cmp -s "$d/$f.our.rel" "$d/$f.ref.rel" || { diff "$d/$f.ref.rel" "$d/$f.our.rel"; fail "our $f object's relocations are not llvm-mc's"; }
  # lld reads either; a branch's and an address's own field is the linker's, so a link tells the rest
  if command -v ld.lld > /dev/null 2>&1; then
    printf '.text\n.global ext\next: ret\n' > "$d/ext.s"; llvm-mc --triple=avr --mcpu=$c -filetype=obj "$d/ext.s" -o "$d/ext.o"
    for x in our ref; do ld.lld --image-base=0 -Ttext=0 -Tdata=0x80 -e f "$d/$f.$x.o" "$d/ext.o" -o "$d/$f.$x.elf" 2> "$d/lld.log" || { cat "$d/lld.log"; fail "lld refused $f $x"; }
      llvm-objcopy -O binary -j .text "$d/$f.$x.elf" "$d/$f.$x.lt" && llvm-objcopy -O binary -j .data "$d/$f.$x.elf" "$d/$f.$x.ld"; done
    cmp "$d/$f.our.lt" "$d/$f.ref.lt" && cmp "$d/$f.our.ld" "$d/$f.ref.ld" || fail "lld lays the $f objects differently"
  else
    gate_partly "$name: no link of the objects (no ld.lld)"
  fi
  # ours clears the relaxable bit, 0x80
  [ "$(printf '%d' $(cat "$d/$f.our.fl"))" = "$(( $(cat "$d/$f.ref.fl") & 127 ))" ] || fail "$f e_flags $(cat "$d/$f.our.fl") against $(cat "$d/$f.ref.fl")"
done
[ -z "$ob" ] && ob="; objects as llvm-mc's, linked alike by lld" || { gate_partly "$name: objects unchecked ($ob)"; ob=""; }

# holo's link against lld's: each kind with its target either side of every edge, text at 0 and data in ram.
# where lld links, the same text, data and symbols; where it refuses, ours refuses as out of reach
lk=""
for t in llvm-mc ld.lld llvm-objcopy llvm-nm; do command -v $t > /dev/null 2>&1 || lk="no $t"; done
nk=0
# one case: family, chip, data address, the assembly
both() {
  printf '%s\n' "$4" > "$d/k.s"
  llvm-mc --triple=avr --mcpu=$2 -filetype=obj "$d/k.s" -o "$d/k.o" || fail "llvm-mc refused: $4"
  rm -f "$d/k.ll" "$d/k.hl"
  ld.lld --image-base=0 -Ttext=0 -Tdata=$3 -e f "$d/k.o" -o "$d/k.ll" > /dev/null 2>&1; l=$?
  nk=$((nk + 1))
  if [ $l -ne 0 ]; then
    AVR_IN="$d/k.o" AVR_DATA=$3 AVR_REFUSE=link-range $love test/holo/avrlink.l > "$d/k.log" 2>&1 \
      || { cat "$d/k.log"; fail "$1: lld refuses, ours links or scares otherwise: $4"; }
    return
  fi
  AVR_IN="$d/k.o" AVR_DATA=$3 AVR_OUT="$d/k.hl" $love test/holo/avrlink.l > "$d/k.log" 2>&1 \
    || { cat "$d/k.log"; fail "$1: lld links, ours refuses: $4"; }
  for x in ll hl; do
    for q in text data; do llvm-objcopy -O binary -j .$q "$d/k.$x" "$d/k.$x.$q" || fail "llvm-objcopy"; done
    llvm-nm --defined-only "$d/k.$x" | sort > "$d/k.$x.nm"
  done
  for q in text data nm; do cmp -s "$d/k.ll.$q" "$d/k.hl.$q" || { diff "$d/k.ll.$q" "$d/k.hl.$q" | head -5; fail "$1: $q not lld's: $4"; }; done
}
# INSN reaching g, N bytes ahead of it or N behind
fwd() { both $1 $2 $3 ".text
.global f
f: $4
 .fill $5, 1, 0
g: ret
.data
h: .byte 1"; }
back() { both $1 $2 $3 ".text
g: ret
 .fill $5, 1, 0
.global f
f: $4"; }
# INSN on h, N bytes into data
dat() { both $1 $2 $3 ".text
.global f
f: $4
.data
 .fill $5, 1, 0
h: .byte 1"; }
if [ -z "$lk" ]; then
  for p in avr5:atmega32u4:0x800100 avr25:attiny85:0x800060; do
    f=${p%%:*}; r=${p#*:}; c=${r%%:*}; ram=${r#*:}
    for n in 124 125 126 127 128; do fwd $f $c $ram "breq g" $n; done
    for n in 122 123 124 125 126 127; do back $f $c $ram "brne g" $n; done
    for n in 4092 4093 4094 4095 4096 8190; do fwd $f $c $ram "rjmp g" $n; done
    for n in 4090 4092 4093 4094; do back $f $c $ram "rcall g" $n; done
    for n in 0 1 510; do fwd $f $c $ram ".word pm(g)" $n; fwd $f $c $ram "ldi r30, pm_lo8(g)" $n; fwd $f $c $ram "ldi r31, pm_hi8(g)" $n; done
    for n in 0 1 250 300; do fwd $f $c $ram ".byte g" $n; fwd $f $c $ram ".word g" $n; done
    # n0 puts h+5 on a 256 boundary, where a negated hi8 borrows from nothing
    n0=$(( (256 - ((ram + 5) & 255)) & 255 ))
    for n in 0 255 256 1000 $n0; do
      for i in "ldi r24, lo8(h+5)" "ldi r25, hi8(h+5)" "ldi r24, lo8(-(h+5))" "ldi r25, hi8(-(h+5))" ".word h" ".long h" ".byte h" ".word h+0x10000"; do dat $f $c $ram "$i" $n; done
    done
    if [ $f = avr5 ]; then
      for n in 0 1 0x10000; do fwd $f $c $ram "call g" $n; fwd $f $c $ram "jmp g+0x400000" $n; done
    fi
    # the object corpus, holo's and llvm-mc's, with data where the corpus's .byte reaches it
    [ -s "$d/$f.ref.o" ] && [ -s "$d/ext.s" ] || continue
    for x in our ref; do
      llvm-mc --triple=avr --mcpu=$c -filetype=obj "$d/ext.s" -o "$d/ext.o"
      AVR_IN="$d/$f.$x.o $d/ext.o" AVR_DATA=0x80 AVR_OUT="$d/$f.$x.hl" $love test/holo/avrlink.l > "$d/k.log" 2>&1 || { cat "$d/k.log"; fail "holo's link refused the $f $x corpus"; }
      ld.lld --image-base=0 -Ttext=0 -Tdata=0x80 -e f "$d/$f.$x.o" "$d/ext.o" -o "$d/$f.$x.elf" || fail "lld refused $f $x"
      for q in text data; do llvm-objcopy -O binary -j .$q "$d/$f.$x.hl" "$d/$f.$x.hl.$q"; llvm-objcopy -O binary -j .$q "$d/$f.$x.elf" "$d/$f.$x.ll.$q"
        cmp -s "$d/$f.$x.hl.$q" "$d/$f.$x.ll.$q" || fail "the $f $x corpus's $q is not lld's"; done
      [ "$(llvm-readelf -h "$d/$f.$x.hl" | sed -n 's/.*Flags: *\(0x[0-9a-fA-F]*\).*/\1/p')" = "$(cat "$d/$f.our.fl")" ] || fail "$f image's e_flags"
    done
  done
  # one family to a link
  [ -s "$d/ext.s" ] && llvm-mc --triple=avr --mcpu=attiny85 -filetype=obj "$d/ext.s" -o "$d/ext25.o"
  [ -s "$d/ext25.o" ] && { AVR_IN="$d/avr5.ref.o $d/ext25.o" AVR_DATA=0x80 AVR_REFUSE=link-avr-family $love test/holo/avrlink.l > "$d/k.log" 2>&1 || { cat "$d/k.log"; fail "avr5 linked with avr25"; }; }
  lk="; links as lld's, $nk cases either side of each reach"
else
  gate_partly "$name: links unchecked ($lk)"; lk=""
fi

# mooncc's avr link: crt0 and the runtime (src/apps/moon/lib/avr) under test/avr/rt.c, whose checksum
# the 328p's uart answers as the host's build prints it, in the interpreter, and on qemu's uno when
# there is one; clang's object of it over our runtime alike; an image past the chip's room refused;
# the soft float held to the host's binary32
cat $src test/holo/avrrun.l test/avr/run.l > "$d/run.l"
arun() { AVR_BIN=$1 AVR_MAX=20000000 $love "$d/run.l" 2>&1 | tail -1; }
$love mooncc -O2 -DHOST test/avr/rt.c -o "$d/rth" || fail "mooncc could not build test/avr/rt.c for the host"
want=$("$d/rth")
$love mooncc -t avr -mmcu=atmega328p -O2 test/avr/rt.c -o "$d/rt.elf" || fail "mooncc could not link test/avr/rt.c for the 328p"
$love objcopy -O binary "$d/rt.elf" "$d/rt.bin" || fail "objcopy could not lay rt.elf's flash"
got=$(arun "$d/rt.bin")
[ "${got#avr: halt 1 }" != "$got" ] && [ "${got##* out }" = "$want" ] || fail "rt.c on the 328p: $got, the host $want"
rt="; mooncc's avr link answers as the host"
# test/avr/dend.c: copied bytes ending short of .bss's alignment, copied no further than the image
$love mooncc -t avr -mmcu=atmega328p -O2 -Itest/avr test/avr/dend.c -o "$d/dend.elf" || fail "mooncc could not link test/avr/dend.c for the 328p"
$love objcopy -O binary "$d/dend.elf" "$d/dend.bin" || fail "objcopy could not lay dend.elf's flash"
got=$(arun "$d/dend.bin")
[ "${got#avr: halt 1 }" != "$got" ] && [ "${got##* out }" = "(15 0)" ] || fail "dend.c on the 328p: $got, (15 0) wanted"
rt="$rt, its data copied to the image's last byte"
# test/avr/blk.c: struct copies and zero fills as byte loops, past 256 bytes too
$love mooncc -t avr -mmcu=atmega328p -O2 -Itest/avr test/avr/blk.c -o "$d/blk.elf" || fail "mooncc could not link test/avr/blk.c for the 328p"
$love objcopy -O binary "$d/blk.elf" "$d/blk.bin" || fail "objcopy could not lay blk.elf's flash"
$love objdump -d "$d/blk.elf" | /usr/bin/grep -q 'ld	r0, Z+' || fail "blk.c's copies laid no ld r0, Z+ loop"
got=$(arun "$d/blk.bin")
[ "${got#avr: halt 1 }" != "$got" ] && [ "${got##* out }" = "(0)" ] || fail "blk.c on the 328p: $got, (0) wanted: no byte copied or zeroed wrong"
rt="$rt, its block copies and zero fills byte loops"
if command -v qemu-system-avr > /dev/null 2>&1; then
  rm -f "$d/rt.got"
  qemu-system-avr -M uno -display none -monitor none -serial "file:$d/rt.got" -bios "$d/rt.bin" < /dev/null > "$d/rtq.log" 2>&1 &
  q=$!; n=0
  while [ $n -lt 60 ] && { [ ! -e "$d/rt.got" ] || [ "$(wc -c < "$d/rt.got")" -lt 4 ]; }; do sleep 1; n=$((n + 1)); done
  sleep 1
  kill $q 2> /dev/null; wait $q 2> /dev/null
  qg="($(od -An -tu1 "$d/rt.got" | tr -s ' \n' '  ' | sed 's/^ //; s/ $//'))"
  [ "$qg" = "$want" ] || { cat "$d/rtq.log"; fail "rt.c on qemu's uno: $qg, the host $want"; }
  rt="$rt, on qemu's uno too"
  # test/avr/isr.c: timer1's handlers firing through main's passes, which answer as the host's one
  $love mooncc -O2 -DHOST test/avr/isr.c -o "$d/isrh" || fail "mooncc could not build test/avr/isr.c for the host"
  iw=$("$d/isrh")
  $love mooncc -t avr -mmcu=atmega328p -O2 test/avr/isr.c -o "$d/isr.elf" || fail "mooncc could not link test/avr/isr.c for the 328p"
  $love objcopy -O binary "$d/isr.elf" "$d/isr.bin" || fail "objcopy could not lay isr.elf's flash"
  rm -f "$d/isr.got"
  qemu-system-avr -M uno -display none -monitor none -serial "file:$d/isr.got" -bios "$d/isr.bin" < /dev/null > "$d/isrq.log" 2>&1 &
  q=$!; n=0
  while [ $n -lt 60 ] && { [ ! -e "$d/isr.got" ] || [ "$(wc -c < "$d/isr.got")" -lt 5 ]; }; do sleep 1; n=$((n + 1)); done
  sleep 1
  kill $q 2> /dev/null; wait $q 2> /dev/null
  qg="($(od -An -tu1 "$d/isr.got" | tr -s ' \n' '  ' | sed 's/^ //; s/ $//'))"
  [ "$qg" = "$iw" ] || { cat "$d/isrq.log"; fail "isr.c on qemu's uno: $qg, the host $iw"; }
  rt="$rt, its interrupt handlers keeping main's registers"
fi
# long double as avr-gcc's: binary64 by default and under -mlong-double=64, a float's under =32
printf '#include <float.h>\n_Static_assert(sizeof(long double) == W && LDBL_MANT_DIG == M && __LDBL_MANT_DIG__ == M, "");\n' > "$d/ldw.c"
for f in "8 53" "8 53 -mlong-double=64" "4 24 -mlong-double=32"; do
  set -- $f
  $love mooncc -t avr -mmcu=atmega328p -DW=$1 -DM=$2 ${3:-} -c "$d/ldw.c" -o "$d/ldw.o" || fail "avr's long double not $1 bytes of $2 bits${3:+ under $3}"
done
rt="$rt, its long double avr-gcc's either width"
printf 'struct s { int a, b, c; };\nint g(struct s *p, struct s *q) { return p->b + q->c; }\n' > "$d/off.c"
$love mooncc -t avr -mmcu=atmega328p -Os -c "$d/off.c" -o "$d/off.o" || fail "mooncc could not lay off.c for the 328p"
$love objdump -d "$d/off.o" > "$d/off.txt" 2>&1
! grep -q adiw "$d/off.txt" && grep -q 'Z+4' "$d/off.txt" || { cat "$d/off.txt"; fail "a field off a pointer argument summed into Z, not ldd's displacement"; }
rt="$rt, a field near a pointer read through ldd's displacement"
printf 'struct s { int a, b, c; };\nvoid k(struct s *p, int v) { p->a = v; p->b = v; p->c = v; }\n' > "$d/zr.c"
$love mooncc -t avr -mmcu=atmega328p -Os -c "$d/zr.c" -o "$d/zr.o" || fail "mooncc could not lay zr.c for the 328p"
$love objdump -d "$d/zr.o" > "$d/zr.txt" 2>&1
[ "$(grep -c 'movw	r30' "$d/zr.txt")" = 1 ] || { cat "$d/zr.txt"; fail "a run of stores off one pointer moved it into Z more than once"; }
rt="$rt, a run of them off one pointer moving it into Z once"
printf 'struct s { long a, b, c, d, e; };\nstruct s A, B;\nvoid __vector_1(void) __attribute__((signal));\nvoid __vector_1(void) { A = B; }\nvoid cp(struct s *d, struct s const *s) { *d = *s; }\n' > "$d/bx.c"
$love mooncc -t avr -mmcu=atmega328p -Os -c "$d/bx.c" -o "$d/bx.o" || fail "mooncc could not lay bx.c for the 328p"
$love objdump -d "$d/bx.o" > "$d/bx.txt" 2>&1
[ "$(grep -c 'push	r26' "$d/bx.txt")" = 1 ] && [ "$(sed -n '/<cp>:/,$p' "$d/bx.txt" | grep -c 'push')" = 0 ] || { cat "$d/bx.txt"; fail "a block copy kept X itself, or a handler copying a block left X unkept"; }
rt="$rt, a block copy writing X unkept but in a handler, which keeps it"
printf 'struct i2 { int i; };\nstruct i2 mk(int v) { struct i2 r; r.i = v; return r; }\n' > "$d/s2.c"
$love mooncc -t avr -mmcu=atmega328p -Os -c "$d/s2.c" -o "$d/s2.o" || fail "mooncc could not lay s2.c for the 328p"
$love objdump -d "$d/s2.o" > "$d/s2.txt" 2>&1
! grep -q 'r28\|0x3d' "$d/s2.txt" || { cat "$d/s2.txt"; fail "a two-byte struct laid a frame, not its word"; }
rt="$rt, a two-byte struct a word"
printf '"m" __INT_MAX__ __DBL_MAX__\n' > "$d/lim.c"
got=$($love mooncc -t avr -mmcu=atmega328p -E "$d/lim.c" | grep '"m"' | sed 's/^ *//')
[ "$got" = '"m" 0x7fff 3.40282346638528859811704183484516925e+38' ] || fail "the 328p's __INT_MAX__ and __DBL_MAX__: $got, int's and float's wanted"
rt="$rt, __INT_MAX__ and __DBL_MAX__ its int's and double's"
printf 'void f(void) __attribute__((signal));\nvoid f(void) {}\n' > "$d/sig.c"
$love mooncc -c "$d/sig.c" -o "$d/sig.o" > "$d/sig.log" 2>&1 && fail "signal laid on x64, where it means nothing"
grep -q 'attribute__((signal)) is not carried out' "$d/sig.log" || { cat "$d/sig.log"; fail "signal on x64 refused otherwise than by name"; }
printf 'void g(void);\nvoid __vector_3(void) __attribute__((signal));\nvoid __vector_3(void) { __attribute__((musttail)) return g(); }\n' > "$d/mt.c"
$love mooncc -t avr -O2 -c "$d/mt.c" -o "$d/mt.o" > "$d/mt.log" 2>&1 && fail "a handler's musttail laid, past its reti"
grep -q 'a musttail call in an interrupt handler' "$d/mt.log" || { cat "$d/mt.log"; fail "a handler's musttail refused otherwise than by name"; }
rt="$rt, signal refused off avr and a musttail in a handler"
printf 'long long f(long long a, long long b, long long c) __attribute__((preserve_all));\nlong long f(long long a, long long b, long long c) { return a + b + c; }\n' > "$d/pa.c"
$love mooncc -t avr -O2 -c "$d/pa.c" -o "$d/pa.o" > "$d/pa.log" 2>&1 && fail "a preserve_all fn laid with an argument the stack carries"
grep -q 'a preserve_all fn whose arguments or answer do not all ride registers' "$d/pa.log" || { cat "$d/pa.log"; fail "a preserve_all fn's stack argument refused otherwise than by name"; }
$love mooncc -c "$d/pa.c" -o "$d/pa.o" > "$d/pa.log" 2>&1 && fail "preserve_all laid on x64, where it means nothing here"
grep -q 'attribute__((preserve_all)) is not carried out' "$d/pa.log" || { cat "$d/pa.log"; fail "preserve_all on x64 refused otherwise than by name"; }
rt="$rt, preserve_all refused off avr and past the registers"
if command -v clang > /dev/null 2>&1; then
  clang --target=avr -mmcu=atmega328p -O2 -ffreestanding -w -c test/avr/rt.c -o "$d/rtc.o" || fail "clang could not lay rt.c"
  $love mooncc -t avr -mmcu=atmega328p "$d/rtc.o" -o "$d/rtc.elf" || fail "mooncc could not link clang's rt.o"
  $love objcopy -O binary "$d/rtc.elf" "$d/rtc.bin" || fail "objcopy could not lay rtc.elf's flash"
  got=$(arun "$d/rtc.bin")
  [ "${got#avr: halt 1 }" != "$got" ] && [ "${got##* out }" = "$want" ] || fail "clang's rt.o over our runtime: $got, the host $want"
  rt="$rt, clang's object over our runtime alike"
  # test/avr/keep.c: every wrapped helper keeps each register but its answer, as avr-gcc's callers assume
  clang --target=avr -mmcu=atmega328p -O2 -ffreestanding -w -Itest/avr -c test/avr/keep.c -o "$d/keep.o" || fail "clang could not lay keep.c"
  $love mooncc -t avr -mmcu=atmega328p "$d/keep.o" -o "$d/keep.elf" || fail "mooncc could not link clang's keep.o"
  $love objcopy -O binary "$d/keep.elf" "$d/keep.bin" || fail "objcopy could not lay keep.elf's flash"
  got=$(arun "$d/keep.bin")
  [ "${got#avr: halt 1 }" != "$got" ] && [ "${got##* out }" = "(39 0)" ] || fail "keep.c: $got, (39 0) wanted: 39 helpers, no register changed"
  rt="$rt, its helpers keeping every register but their answers"
else
  gate_partly "$name: clang's object over our runtime unchecked (no clang)"
fi
for k in FLASH RAM; do
  $love mooncc -t avr -mmcu=atmega328p -D$k test/avr/big.c -o "$d/big.elf" > "$d/big.log" 2>&1 && fail "big.c -D$k linked past the 328p's room"
  grep -q "overfills atmega328p's" "$d/big.log" || { cat "$d/big.log"; fail "big.c -D$k refused otherwise than by its room"; }
done
$love mooncc -O2 test/avr/sfhw.c -o "$d/sfhw" || fail "mooncc could not build test/avr/sfhw.c"
"$d/sfhw" > "$d/sfhw.log" || { cat "$d/sfhw.log"; fail "the avr soft float parts from the host's binary32"; }
$love mooncc -O2 test/avr/dfhw.c -o "$d/dfhw" || fail "mooncc could not build test/avr/dfhw.c"
"$d/dfhw" > "$d/dfhw.log" || { cat "$d/dfhw.log"; fail "the avr long double parts from the host's binary64"; }
rt="$rt, past its room refused, its soft float and long double the host's"

echo "$name: the interpreter's flags and refusals by the manual$co$qe$kr$ob$lk$rt"
