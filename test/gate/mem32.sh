#!/bin/sh
# mem32.sh -- -mmemory32: the module's memory is 32-bit and each access wraps its address,
# pointers and long staying eight bytes. a program answers as its 64-bit build does, growth
# and a longjmp included, and the module says which memory it carries.
#   mem32.sh HO LOVE NODE
set -u
ho=$1 m=$2 node=$3
w=$ho/.mem32
rm -rf "$w"; mkdir -p "$w"
fail() { echo "FAIL mem32: $*"; exit 1; }
cc() { LOVE_NO_IMAGE= "$m" mooncc "$@"; }
wrun() { "$node" src/inle/wasm/loader.js "$1"; }
# a memory's width, by how it grows: a 64-bit one takes a BigInt, a 32-bit one refuses it
wide() { "$node" -e '
  const i = new WebAssembly.Instance(new WebAssembly.Module(require("fs").readFileSync(process.argv[1])),
                                     { env: { __love_sys: () => 0n } });
  try { i.exports.mem.grow(0n); console.log(64); } catch (e) { i.exports.mem.grow(0); console.log(32); }' "$1"; }
cat > "$w/a.c" <<'XEOF'
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <setjmp.h>
struct s { long a; double d; float f; char c[40]; short h; };
static jmp_buf jb;
static int cmp(const void *a, const void *b) { return *(const int *) a - *(const int *) b; }
static void deep(int n) { volatile char pad[64]; pad[0] = n; if (n == 0) longjmp(jb, 7); deep(n - 1); }
static long sum(long (*f)(long), long n) { long t = 0; while (n--) t += f(n); return t; }
static long sq(long x) { return x * x; }
int main(void) {
  struct s x = { 5, 2.5, 1.25f, "hello", -3 }, y = x, *p = malloc(sizeof *p);
  int v[64], i, at = 1; char *big;
  *p = y; p->a += sizeof(void *) + sizeof(long);
  for (i = 0; i < 64; i++) v[i] = (i * 37) % 64;
  qsort(v, 64, sizeof *v, cmp);
  big = malloc(3 << 20); memset(big, 3, 3 << 20);          /* past the first pages: the memory grows */
  __atomic_exchange_n(&at, 5, 5);
  printf("%ld %g %g %s %d %d %d %d %ld %d\n", p->a, p->d, p->f * 2, p->c, p->h, v[0], v[63], big[(3 << 20) - 1],
         sum(sq, 10), at);
  i = setjmp(jb); if (!i) deep(5);
  printf("jmp %d\n", i);
  free(big); free(p); return 0; }
XEOF
cc -t wasm -o "$w/a64.wasm" "$w/a.c" || fail "the 64-bit build"
cc -t wasm -mmemory32 -o "$w/a32.wasm" "$w/a.c" || fail "the 32-bit build"
cc -t wasm -mmemory32 -Os -o "$w/a32s.wasm" "$w/a.c" || fail "the 32-bit build at -Os"
[ "$(wide "$w/a64.wasm")" = 64 ] || fail "the default memory is not 64-bit"
[ "$(wide "$w/a32.wasm")" = 32 ] || fail "-mmemory32 left a 64-bit memory"
want="21 2.5 2.5 hello -3 0 63 3 285 5
jmp 7"
for b in a64 a32 a32s; do
  [ "$(wrun "$w/$b.wasm")" = "$want" ] || fail "$b answers wrong: $(wrun "$w/$b.wasm" 2>&1 | head -3)"
done
echo "  mem32: ok -- a 32-bit memory answers as the 64-bit one ($(wc -c < "$w/a32.wasm" | tr -d ' ') against $(wc -c < "$w/a64.wasm" | tr -d ' ') B)"
