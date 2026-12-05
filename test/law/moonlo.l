; test/law/moonlo.l -- the backend's invariants (lo.l, ra.l): each check bites a planted break,
; then holds over every fn a corpus lowers. run by test_moon, before moon.l's laws.

; a source for tgt with the checks on -> [fns checked, what broke] | 'bad
(: (lolaw src tgt)
    (setenv "MOON_LOLAW" "1",
     (cparse <>(clex src) @ r (okv? r ? (cgen-core <>r <>>r <>>>r <>>>>r () tgt))) @ v
       (setenv "MOON_LOLAW" (),
        v @ (g . _) [(g 'lolawn) (g 'lolaw)] _ 'bad))
   ; a source through the default backend refused, or griped at
   (lnay src) (cparse <>(clex src) @ r (okv? r ? (cgen <>r <>>r <>>>r <>>>>r () 'x64) @ () 1 x (gripe? x)))
   ; a planted fn's vregs spelt n0 n1 .., marked in g as a mint marks them
   (lv fs) (map (f \ map (x \ (nom? x && (show x @ t (1 < #t && t 0 = 110 && 48 <= t 1 <= 57)) ? (lomark g 0 (name "%\(show x)")) x)) f) fs)
   g (cparse <>(clex "int main() { return 0; }") @ r <(cgen-core <>r <>>r <>>>r <>>>>r () 'x64))
   ; the corpus: calls on the stack and in registers, aggregates, varargs, the wide pair, control, asm,
   ; floats, VLAs, complex, small memset and memcpy
   corpus [
    "long f(long a, long b, long c, long d, long e, long f, long g, double x) { return a + g + (long) x; }
     int main() { return f(1, 2, 3, 4, 5, 6, 7, 1.5); }"
    "struct p { long a, b; }; struct p mk(long x) { struct p r = { x, x + 1 }; return r; }
     int main() { struct p q = mk(3); return q.a + q.b; }"
    "struct b { long a[5]; }; struct b mk(void) { struct b r = { { 1, 2, 3, 4, 5 } }; return r; }
     long use(struct b x) { return x.a[4]; } int main() { return use(mk()); }"
    "int s(int n, ...) { __builtin_va_list ap; __builtin_va_start(ap, n); int t = 0;
       while (n--) t += __builtin_va_arg(ap, int); __builtin_va_end(ap); return t; }
     int main() { return s(3, 1, 2, 3); }"
    "unsigned __int128 m(unsigned __int128 a, unsigned __int128 b) { return a * b + (a >> 3) - b / 7 + (a < b); }
     __int128 n(long x, __int128 y) { return -y << 2 | x; }
     int main() { return (int) m(5, 9) + (int) n(1, 2); }"
    "int f(int x) { int s = 0; for (int i = 0; i < x; i++) { switch (i & 3) { case 0: s += i; break;
       case 1 ... 2: s -= 1; break; default: s ^= i; } } return s > 3 ? s : -s; }
     int main() { return f(9); }"
    "long f(long x) { long y; __asm__(\"lea 1(%1), %0\" : \"=r\"(y) : \"r\"(x)); return y; }
     int main() { return f(4); }"
    "long g(long x) { return x * 3; }
     long f(long n) { long a = 0, b = 1; while (n--) { long t = g(a); a = b; b = t + a; } return a + b; }
     int main() { return f(5); }"
    "double f(double a, float b, int c) { return a * b + c / (a + 1.0); }
     int main() { return (int) f(2.0, 3.0f, 4); }"
    "int f(int n) { int a[n]; for (int i = 0; i < n; i++) a[i] = i; return a[n - 1]; }
     int main() { return f(5); }"
    "_Complex double f(_Complex double a, _Complex double b) { return a * b + a / b; }
     int main() { return (int) (double) f(1.0, 2.0); }"
    "void *memset(void *, int, unsigned long); void *memcpy(void *, const void *, unsigned long);
     struct s { char b[24]; }; int main() { struct s a, b; memset(&a, 1, sizeof a); memcpy(&b, &a, sizeof b); return b.b[3] - 1; }"
     ]
   (test
      ; a physical register in arithmetic, and one live across it
      (rachkp g (lv [['li 'n0 1] ['add 'n1 'r6 'n0] ['mov 'r0 'n1] ['ret]]) @ [['phys ['r6] _]] 1 _ 0)
      (rachkp g (lv [['li 'n0 1] ['mov 'r6 'n0] ['add 'n1 'n0 'n0] ['cuse 'r6] ['call 'f] ['mov 'r0 'n1] ['ret]])
         @ [['across ['r6] _]] 1 _ 0)
      ; copies to a call and from its answer
      (rachkp g (lv [['li 'n0 1] ['mov 'r6 'n0] ['cuse 'r6] ['call 'f] ['mov 'n1 'r0] ['mov 'r0 'n1] ['ret]]) = ())
      ; a def on one path only
      (rachkd g (lv [['li 'n0 1] ['cmp 'n0 0] ['br 'ne 'L] ['li 'n1 2] ['label 'L] ['add 'n2 'n1 'n0] ['mov 'r0 'n2] ['ret]])
         @ [['undef [_] _]] 1 _ 0)
      (rachkd g (lv [['li 'n0 1] ['li 'n1 2] ['cmp 'n0 0] ['br 'ne 'L] ['li 'n1 3] ['label 'L] ['add 'n2 'n1 'n0] ['mov 'r0 'n2] ['ret]]) = ())
      ; a value across a call: clobbered in r1, kept in r3
      (rachkc g (lv [['li 'n0 1] ['call 'f] ['mov 'r0 'n0] ['ret]]) {(name "%n0") 'r1} @ [['call [[_ 'r1]] _]] 1 _ 0)
      (rachkc g (lv [['li 'n0 1] ['call 'f] ['mov 'r0 'n0] ['ret]]) {(name "%n0") 'r3} = ())
      ; normalise: a copy-then-subtract of itself stays two-address; literals fold through to a load's offset
      (nmfuse g (lv [['mov 'n0 'n1] ['sub 'n0 'n0 'n0]]) = lv [['mov 'n0 'n1] ['sub 'n0 'n0 'n0]])
      (nmall g (lv [['mov 'n0 'r6] ['li 'n1 2] ['li 'n2 4] ['imul 'n3 'n1 'n2] ['add 'n4 'n0 'n3] ['ld 'n5 'n4 0]
                    ['mov 'r0 'n5] ['ret]])
         = lv [['mov 'n0 'r6] ['ld 'n5 'n0 8] ['mov 'r0 'n5] ['ret]])
      ; a frame slot read again is a copy of the vreg still holding it, when that vreg is read again
      ; anyway; a dead holder or a label keeps the load, and forms past the slots stay as they are
      (nmsf g (lv [['li 'n0 1] ['st 'r4 -8 'n0] ['ld 'n1 'r4 -8] ['add 'n2 'n1 'n0] ['ld 'n3 'r4 -8] ['label 'L] ['ld 'n4 'r4 -8] ['ret]])
         = lv [['li 'n0 1] ['st 'r4 -8 'n0] ['mov 'n1 'n0] ['add 'n2 'n1 'n0] ['ld 'n3 'r4 -8] ['label 'L] ['ld 'n4 'r4 -8] ['ret]])
      (nmsf g '((li n0 1) (mov r0 n0) (ret) (li r0 0) (ret)) = '((li n0 1) (mov r0 n0) (ret) (li r0 0) (ret)))
      ; a literal under not is one literal; an unsigned divide by 16 shifts its own copy, not its source
      (nmlit g (lv [['li 'n0 3] ['not 'n0]]) = lv [['li 'n0 -4]])
      ; ..and under a literal shift as the word lays it; a shl past the word stays, a known count rides the immediate
      (nmlit g (lv [['li 'n0 -1] ['shr 'n0 4]]) = lv [['li 'n0 1152921504606846975]])
      (nmlit g (lv [['li 'n0 -9] ['sar 'n0 1]]) = lv [['li 'n0 -5]])
      (nmlit g (lv [['li 'n0 1] ['shl 'n0 40]]) = lv [['li 'n0 1099511627776]])
      (nmlit g (lv [['li 'n0 3] ['shl 'n0 63]]) = lv [['li 'n0 3] ['shl 'n0 63]])
      (nmlit g (lv [['li 'r1 63] ['shrv 'n0 'r1]]) = lv [['shr 'n0 63]])
      (nmall g (lv [['mov 'n0 'r6] ['li 'n1 16] ['udiv 'n2 'n0 'n1] ['add 'n3 'n2 'n0] ['mov 'r0 'n3] ['ret]])
         = lv [['mov 'n0 'r6] ['mov 'n2 'n0] ['shr 'n2 4] ['add 'n3 'n2 'n0] ['mov 'r0 'n3] ['ret]])
      ; a loop's head keeps the bounds its ways in agree on: the or of two 32-bit values needs no extension
      (nmwid g (lv [['mov 'n1 'r6] ['zx4 'n1] ['li 'n0 0] ['jmp 'T] ['label 'B] ['or 'n2 'n0 'n1] ['zx4 'n2] ['mov 'n0 'n2]
                    ['label 'T] ['cmp 'n0 'r5] ['br 'below 'B] ['mov 'r0 'n0] ['ret]])
         = lv [['mov 'n1 'r6] ['zx4 'n1] ['li 'n0 0] ['jmp 'T] ['label 'B] ['or 'n2 'n0 'n1] ['mov 'n0 'n2]
               ['label 'T] ['cmp 'n0 'r5] ['br 'below 'B] ['mov 'r0 'n0] ['ret]])
      ; the entry's fast region falling into a call copies its twin back ahead of the argument setup
      (raentry g (lv [['mov 'n0 'r6] ['li 'n1 1] ['mov 'r6 'n1] ['cuse 'r6] ['call 'f] ['mov 'r0 'n0] ['ret]])
         @ [_ _ ['mov a _] ['mov 'r6 _] ['cuse 'r6] ['call 'f] _ _] (a = name "%n0") _ 0)
      ; x64's park in r3 and its unpark to r10 fold to one mov only when r3 is dead past them
      (: hd ['(label f) '(push r4) '(mov r4 sp) '(sub sp sp 24) '(st r4 -8 r3) '(call g)]
         tl ['(ld r3 r4 -8) '(mov sp r4) '(pop r4)]
         (elem '(mov r3 r0) (unframe g (hd + ['(mov r3 r0) '(mov r10 r3) '(cmp r3 0) '(br eq L) '(mov r0 r3) '(label L)] + tl + ['(ret)])) &&
          elem '(mov r10 r0) (unframe g (hd + ['(mov r3 r0) '(mov r10 r3)] + tl + ['(jmpr r10)]))))
      ; x64 keeps the frame where its slots are the shorter code off r4 by 64 bytes, and drops it under that
      (: hd ['(label f) '(push r4) '(mov r4 sp) '(sub sp sp 512)]
         tl ['(mov sp r4) '(pop r4) '(ret)]
         (far n) (map (i \ ['st 'r4 (-8 * (i + 1)) 'r0]) ^n)
         (elem '(push r4) (unframe g (hd + far 24 + tl)) && !(elem '(push r4) (unframe g (hd + far 8 + tl)))))
      ; a spill slot its register still holds: the reload past a call that keeps it goes, and the store back
      ; of it, until a label
      (rakeep (pin g 'rasls '(-16)) [['st 'r4 -16 'r3] ['call 'f] ['ld 'r3 'r4 -16] ['add 'r0 'r0 'r3] ['st 'r4 -16 'r3]
                                     ['label 'L] ['st 'r4 -16 'r3]])
         = [['st 'r4 -16 'r3] ['call 'f] ['add 'r0 'r0 'r3] ['label 'L] ['st 'r4 -16 'r3]]
      ; ..and a divide forgets them, its scratch past what its form names
      (rakeep (pin g 'rasls '(-16)) [['ld 'r1 'r4 -16] ['udiv 'r0 'r0 'r1] ['ld 'r1 'r4 -16] ['imul 'r1 'r0 'r1]])
         = [['ld 'r1 'r4 -16] ['udiv 'r0 'r0 'r1] ['ld 'r1 'r4 -16] ['imul 'r1 'r0 'r1]]
      ; a spill slot's reload the next call takes unread goes; one the call reads, a runtime helper's
      ; call with no cuse, or past a label, stays. a store back of what the slot holds goes first
      (: g2 (pin g 'rasls '(-16)) tl [['li 'r0 1] ['cuse 'r0] ['call 'f] ['ret]]
         (radrl g2 (['ld 'r1 'r4 -16] . tl) = tl &&
          radrl g2 [['ld 'r1 'r4 -16] ['cuse 'r0 'r1] ['call 'f] ['ret]] = [['ld 'r1 'r4 -16] ['cuse 'r0 'r1] ['call 'f] ['ret]] &&
          radrl g2 (['ld 'r1 'r4 -16] . ['label 'L] . tl) = (['ld 'r1 'r4 -16] . ['label 'L] . tl) &&
          radrl g2 [['ld 'r1 'r4 -16] ['call 'f] ['ret]] = [['ld 'r1 'r4 -16] ['call 'f] ['ret]] &&
          radrl g2 (rakeep g2 [['ld 'r1 'r4 -16] ['st 'r4 -16 'r1] ['cuse 'r0] ['call 'f] ['ret]]) = [['cuse 'r0] ['call 'f] ['ret]]))
      ; what a diagnosis refuses
      (all lnay ["int main() { double d; asm(\"syscall\" : : \"r\"(d)); return 0; }"
                 "int f(int a, int b, ...); int f(int a,int b,...){return a;} int main() { return f(1); }"
                 "int main() { switch (1) { default: return 2; default: return 3; } }"
                 "int main() { switch (1) { case 1 ... 5: return 2; case 3: return 3; } return 0; }"
                 "int main() { switch (1) { case 1: return 2; case 1: return 3; } return 0; }"
                 "int main() { return *bb; }"])
      (all (src \ lolaw src 'x64 @ [n ()] (0 < n) _ 0) corpus)
      (+(map (src \ lolaw src 'x64 @ [n _] n _ 0) corpus) >= 2 * #corpus)
      ; off x64, all but x64's asm and the wide pair holds too
      (: c2 (filter (src \ !(has? src "__asm__" || has? src "__int128")) corpus)
         (all (t \ all (src \ lolaw src t @ [_ ()] 1 _ 0) c2 && +(map (src \ lolaw src t @ [n _] n _ 0) c2) >= #c2) '(a64 rv64)))))
