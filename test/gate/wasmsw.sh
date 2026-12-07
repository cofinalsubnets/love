#!/bin/sh
# wasmsw.sh -- a dense switch on wasm is a br_table, on the structured lane and the dispatch loop,
# and goto * one over the labels the function takes the address of.
#   wasmsw.sh HO LOVE NODE
set -u
ho=$1 m=$2 node=$3
w=$ho/.wasmsw
rm -rf "$w"; mkdir -p "$w"
fail() { echo "FAIL wasmsw: $*"; exit 1; }
cc() { LOVE_NO_IMAGE= "$m" mooncc -t wasm "$@"; }
runs() { "$node" src/inle/wasm/loader.js "$1" > /dev/null 2>&1; }
s=test/cc/424-swtab.c
cc -o "$w/t.wasm" $s || fail "the table lane does not build"
runs "$w/t.wasm" || fail "the table lane answers wrong ($?)"
MOON_ABLATE=reloop cc -o "$w/d.wasm" $s || fail "the dispatch loop does not build"
runs "$w/d.wasm" || fail "a table jump in the dispatch loop answers wrong ($?)"
MOON_ABLATE=jtab cc -o "$w/c.wasm" $s || fail "the compare chain does not build"
runs "$w/c.wasm" || fail "the compare chain answers wrong ($?)"
[ "$(wc -c < "$w/t.wasm")" -lt "$(wc -c < "$w/c.wasm")" ] || fail "a table lays no fewer bytes than its compare chain"
# a label's value is its place from 1, and a value that names none -- 0, another function's --
# lands on the last label: C leaves it undefined, and here it is neither a trap nor a wild jump
cat > "$w/g.c" <<'XEOF'
__attribute__((noinline)) static int f(long v) {
  static void *const t[] = { &&a, &&b, &&c };
  void *p = v < 0 ? t[-v - 1] : (void *)v;
  goto *p;
a: return 1;
b: return 2;
c: return 3; }
int main(void) {
  if (f(-1) != 1 || f(-2) != 2 || f(-3) != 3) return 1;
  if (f(1) != 1 || f(2) != 2) return 2;
  if (f(0) != 3 || f(4) != 3 || f(1L << 40) != 3) return 3;
  return 0; }
XEOF
cc -o "$w/g.wasm" "$w/g.c" || fail "goto * does not build"
runs "$w/g.wasm" || fail "a label value is not its place, or a stray one does not land on the last label ($?)"
MOON_ABLATE=reloop cc -o "$w/gd.wasm" "$w/g.c" && runs "$w/gd.wasm" || fail "goto * in the dispatch loop ($?)"
echo "  wasmsw: ok -- table, dispatch loop and chain agree; goto * by place"
