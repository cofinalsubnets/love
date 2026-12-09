#!/bin/sh
# nofp.sh -- printf's float door. a link whose every object says it passes no float to an
# unnamed argument binds the door to its empty twin; one object that passes one, or says
# nothing (assembly, another compiler's), keeps float formatting whole.
#   nofp.sh HO LOVE NODE
set -u
ho=$1 m=$2 node=$3
w=$ho/.nofp
rm -rf "$w"; mkdir -p "$w"
fail() { echo "FAIL nofp: $*"; exit 1; }
cc() { LOVE_NO_IMAGE= "$m" mooncc "$@"; }
sz() { wc -c < "$1" | tr -d ' '; }
cat > "$w/int.c" <<'XEOF'
#include <stdio.h>
int main(void) { printf("%d %s %x\n", 42, "x", 255); return 0; }
XEOF
cat > "$w/flo.c" <<'XEOF'
#include <stdio.h>
int main(void) { char b[32]; snprintf(b, sizeof b, "%.1f", 2.25);
  printf("%g %s %Lg %e\n", 1.5, b, 0.75L, 1000.0); return 0; }
XEOF
# the float crosses a file: the wrapper's own file passes none
cat > "$w/wrap.c" <<'XEOF'
#include <stdio.h>
#include <stdarg.h>
void say(const char *f, ...) { va_list a; va_start(a, f); vprintf(f, a); va_end(a); }
XEOF
cat > "$w/use.c" <<'XEOF'
void say(const char *f, ...);
int main(void) { say("%d %.2f\n", 7, 0.5); return 0; }
XEOF
# no prototype in sight: every argument is unnamed. C leaves the call undefined, and the
# register ABIs carry it; wasm, whose variadic call is its own shape, refuses a float there
cat > "$w/kr.c" <<'XEOF'
int printf();
int main(void) { printf("%.3f\n", 0.125); return 0; }
XEOF
want_int="42 x ff"
want_flo="1.5 2.2 0.75 1.000000e+03"
want_use="7 0.50"
want_kr="0.125"
legs() {  # tag, compile flags.., then how a product runs
  t=$1 run=$2; shift 2
  cc "$@" -o "$w/int.$t" "$w/int.c" || fail "$t: the integer program does not build"
  cc "$@" -o "$w/flo.$t" "$w/flo.c" || fail "$t: the float program does not build"
  cc "$@" -c -o "$w/wrap.$t.o" "$w/wrap.c" && cc "$@" -c -o "$w/use.$t.o" "$w/use.c" || fail "$t: the pair does not compile"
  cc "$@" -o "$w/use.$t" "$w/wrap.$t.o" "$w/use.$t.o" || fail "$t: the pair does not link"
  [ "$($run "$w/int.$t")" = "$want_int" ] || fail "$t: integers print wrong: $($run "$w/int.$t")"
  [ "$($run "$w/flo.$t")" = "$want_flo" ] || fail "$t: floats print wrong: $($run "$w/flo.$t")"
  [ "$($run "$w/use.$t")" = "$want_use" ] || fail "$t: a float through another file's va_list prints wrong: $($run "$w/use.$t")"
  [ $(($(sz "$w/int.$t") + 4000)) -lt "$(sz "$w/flo.$t")" ] || fail "$t: the integer program carries float formatting ($(sz "$w/int.$t") against $(sz "$w/flo.$t"))"
}
wrun() { "$node" src/inle/wasm/loader.js "$1"; }
nrun() { "$1"; }
legs wasm wrun -t wasm
cat > "$w/kri.c" <<'XEOF'
int printf();
int main(void) { printf("%d %s\n", 42, "x"); return 0; }
XEOF
cc -t wasm -o "$w/kri.wasm" "$w/kri.c" || fail "wasm: an unprototyped call of integers does not build"
[ "$(wrun "$w/kri.wasm")" = "42 x" ] || fail "wasm: an unprototyped call of integers prints wrong: $(wrun "$w/kri.wasm")"
if cc -t wasm -o "$w/kr.wasm" "$w/kr.c" 2> "$w/kr.err"; then fail "wasm: a float to an unprototyped printf compiles"; fi
grep -q "wasm: no float argument to 'printf' without a prototype" "$w/kr.err" || fail "wasm: the refusal does not name the call: $(head -2 "$w/kr.err")"
case $(uname -m) in
x86_64)
  legs x64 nrun
  cc -o "$w/kr" "$w/kr.c" || fail "the unprototyped call does not build"
  [ "$("$w/kr")" = "$want_kr" ] || fail "a float to an unprototyped printf prints wrong: $("$w/kr")"
  # an object that says nothing keeps the door whole: assembly here, as another compiler's would
  cat > "$w/quiet.s" <<'XEOF'
	.text
	.globl show
show:	subq $8, %rsp
	leaq fmt(%rip), %rdi
	movsd val(%rip), %xmm0
	movl $1, %eax
	call printf
	addq $8, %rsp
	ret
	.data
fmt:	.asciz "%.2f\n"
val:	.quad 0x4004000000000000
XEOF
  cat > "$w/qmain.c" <<'XEOF'
#include <stdio.h>
void show(void);
int main(void) { printf("%d\n", 3); show(); return 0; }
XEOF
  cc -o "$w/quiet" "$w/qmain.c" "$w/quiet.s" || fail "the assembly pair does not build"
  [ "$("$w/quiet")" = "3
2.50" ] || fail "an unmarked object lost float formatting: $("$w/quiet")" ;;
esac
echo "  nofp: ok -- integers alone leave float formatting out ($(sz "$w/int.wasm") against $(sz "$w/flo.wasm") B on wasm); a float, an unprototyped call or a quiet object keeps it"
