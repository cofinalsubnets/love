; wasmfn -- holo IR to wasm: one function's lowering, and the whole-program link. the IR is
; what gen.l emits for rv64 (the a8 argument shape, the sp/fp/lr frame, la for every address).
;
; every abstract register is an i64 local and every f-register an f64 local; sp is global 0,
; the shadow stack in linear memory. control flow is structured wherever the graph is
; reducible, and one loop over a br_table on a label local where it is not: every (label l)
; opens a segment, the entry is segment 0, falling out of block j runs segment j, whose tail
; falls into j+1; a jmp sets the local and branches to the loop at depth k-j, a br the same
; under an if, one deeper. the flags are locals: A B the last cmp's operands, V the overflow
; sign adds/subs leave, FA FB the last ucomisd's (rv64's float law); which compare came last
; is read in emission order. a narrowed f-register holds the single's bits in its low word;
; the conversions saturate.
;
; the convention: ONE function type for the whole program, (i64 x 8, f64 x 8) ->
; (i64 i64 f64 f64) -- r0..r7 and f0..f7 in, r0 r1 f0 f1 out (a 16-byte aggregate rides a
; pair) -- because a callr carries no arity and C lets a call disagree with its callee
; anyway. so every function is in the table at its own index, a function's address encodes
; that index (w-fnaddr), callr is call_indirect and a jmpr (gen.l's tail call)
; return_call_indirect. a call clobbers only the four answer registers.
; the hand lane (wasm-program) keeps a per-arity layout, mode n instead of 'uni.
;
; longjmp throws tag 0 with the buffer; a function that calls __sigsetjmp runs its dispatch
; loop in a try_table, and the buffer it saved its activation in lands it back at the site.
; the buffer: activation, sp, the site's segment, the value. longjmp.c holds the names.

(module 'holo
(: ;; register -> local. uni: r0..r7 0..7, f0..f7 8..15, then r8..r26 fp lr, lab (i32),
   ;; A B V, f8..f19, FA FB. per-arity n: r0..r26 fp lr, lab, A B V, f0..f19, FA FB
   w-st {}                                   ; 'uni 'fl (1 after ucomisd) 'labs 'env 'k
   (w-uni? _) (peep w-st 'uni 0)
   w-regs {'r0 0 'r1 1 'r2 2 'r3 3 'r4 4 'r5 5 'r6 6 'r7 7
           'r8 8 'r9 9 'r10 10 'r11 11 'r12 12 'r13 13 'r14 14
           'r15 15 'r16 16 'r17 17 'r18 18 'r19 19 'r20 20
           'r21 21 'r22 22 'r23 23 'r24 24 'r25 25 'r26 26
           'fp 27 'lr 28}
   w-fregs {'f0 0 'f1 1 'f2 2 'f3 3 'f4 4 'f5 5 'f6 6 'f7 7
            'f8 8 'f9 9 'f10 10 'f11 11 'f12 12 'f13 13 'f14 14
            'f15 15 'f16 16 'f17 17 'f18 18 'f19 19}
   ;; a function that reads ni and nf of its argument registers has those alone for parameters,
   ;; so the uni numbers are names: w-loc lays one where this function keeps it -- the
   ;; parameters, the argument registers that are not, the rest in their order. 41 on stay put
   w-perms {}
   (w-perm ni nf)
    (peep w-perms (ni * 16 + nf) () @ p
       (string? p ? p
          (pin w-perms (ni * 16 + nf)
               (string (map (i \ (? (i < 8) (i < ni ? i (i + nf))
                                    (i < 16) (i - 8 < nf ? (ni + i - 8) (i + 25))
                                    (i < 41) (i + nf - 8)
                                    i))
                            ^57)),
           w-perms (ni * 16 + nf))))
   (w-loc i) (w-st 'pm i)
   (w-reg r) (: n (peep w-regs r -1)                 ; r0 is 0, so the miss is -1
                (? (n < 0) (scare 'wasm-badreg r) (w-uni? 0) (w-loc (n < 8 ? n (n + 8))) n))
   (w-freg r) (peep w-fregs r -1 @ n
                 (? (n < 0) (scare 'wasm-badfreg r) (w-uni? 0) (w-loc (n < 8 ? (n + 8) (n + 33))) (n + 33)))
   (w-lab _) (w-uni? 0 ? (w-loc 37) 29)
   (w-A _) (w-uni? 0 ? (w-loc 38) 30)  (w-B _) (w-uni? 0 ? (w-loc 39) 31)  (w-V _) (w-uni? 0 ? (w-loc 40) 32)
   w-FA 53  w-FB 54
   w-me 55  w-jb 56                          ; a __sigsetjmp caller's activation, and a caught buffer
   (w-locals n) (w-uni? 0 ? (peep w-st 'me () @ s (two? s ? [[(29 - <s) 'i64] '(1 i32) '(3 i64) [(22 - <>s) 'f64]]
                                                       '((21 i64) (1 i32) (3 i64) (14 f64))))
                   [[(29 - n) 'i64] '(1 i32) '(3 i64) '(22 f64)])
   (w-val x) (? (x = 'sp) '((global.get 0)) (reg? x) [['local.get (w-reg x)]] [['i64.const x]])
   (w-set r) (r = 'sp ? '((global.set 0)) [['local.set (w-reg r)]])
   (w-fval r) [['local.get (w-freg r)]]
   (w-fset r) [['local.set (w-freg r)]]

   w-alu {'add 'i64.add 'sub 'i64.sub 'and 'i64.and 'or 'i64.or
          'xor 'i64.xor 'imul 'i64.mul 'div 'i64.div_s 'udiv 'i64.div_u
          'rem 'i64.rem_s 'urem 'i64.rem_u
          'shl 'i64.shl 'shr 'i64.shr_u 'sar 'i64.shr_s 'rol 'i64.rotl 'ror 'i64.rotr
          'shlv 'i64.shl 'shrv 'i64.shr_u 'sarv 'i64.shr_s 'rorv 'i64.rotr}
   w-cc {'eq 'i64.eq 'ne 'i64.ne 'lt 'i64.lt_s 'le 'i64.le_s
         'gt 'i64.gt_s 'ge 'i64.ge_s 'below 'i64.lt_u 'be 'i64.le_u
         'above 'i64.gt_u 'ae 'i64.ge_u}
   w-fp3 {'addsd 'f64.add 'subsd 'f64.sub 'mulsd 'f64.mul 'divsd 'f64.div
          'addss 'f32.add 'subss 'f32.sub 'mulss 'f32.mul 'divss 'f32.div}
   w-unss '((i64.reinterpret_f64) (i32.wrap_i64) (f32.reinterpret_i32))      ; a single's bits off its f64 local
   w-pkss '((i32.reinterpret_f32) (i64.extend_i32_u) (f64.reinterpret_i64))  ; ..and back on
   (w-fab _) [['local.get w-FA] ['local.get w-FB]]  (w-fba _) [['local.get w-FB] ['local.get w-FA]]
   (w-fcond c)                                       ; FA against FB, rv64's law
    (c @ ('above || 'gt) (w-fba 0 + '((f64.lt)))
         ('be || 'le)    (w-fba 0 + '((f64.lt) (i32.eqz)))
         ('ae || 'ge)    (w-fba 0 + '((f64.le)))
         ('below || 'lt) (w-fba 0 + '((f64.le) (i32.eqz)))
         'eq (w-fab 0 + '((f64.eq)))
         'ne (w-fab 0 + '((f64.eq) (i32.eqz)))
         'np [['local.get w-FA] ['local.get w-FA] '(f64.eq) ['local.get w-FB] ['local.get w-FB] '(f64.eq) '(i32.and)]
         'p  [['local.get w-FA] ['local.get w-FA] '(f64.eq) ['local.get w-FB] ['local.get w-FB] '(f64.eq) '(i32.and) '(i32.eqz)]
             (scare 'wasm-badfcond c))
   (w-cond c)                                        ; -> an i32 on the stack
    (peep w-st 'fl 0 ? (w-fcond c)
       (c @ 's  [['local.get (w-A 0)] ['local.get (w-B 0)] '(i64.sub) '(i64.const 0) '(i64.lt_s)]
            'ns [['local.get (w-A 0)] ['local.get (w-B 0)] '(i64.sub) '(i64.const 0) '(i64.ge_s)]
            'vs [['local.get (w-V 0)] '(i64.const 0) '(i64.lt_s)]
            'vc [['local.get (w-V 0)] '(i64.const 0) '(i64.ge_s)]
                (peep w-cc c () @ op
                   (!(nom? op) ? (scare 'wasm-badcond c) [['local.get (w-A 0)] ['local.get (w-B 0)] [op]]))))
   (w-flags a b) (pin w-st 'fl 0, w-val a + [['local.set (w-A 0)]] + w-val b + [['local.set (w-B 0)]])
   ;; adds/subs: d = a op b off saved operands (d may alias), V the overflow sign, flags d vs 0
   (w-addsub op d a b)
    (w-flags a b
     + [['local.get (w-A 0)] ['local.get (w-B 0)] [(w-alu op)]] + w-set d
     + (op = 'add ?
          (w-val d + [['local.get (w-A 0)] '(i64.xor)] + w-val d + [['local.get (w-B 0)] '(i64.xor)])
          ([['local.get (w-A 0)] ['local.get (w-B 0)] '(i64.xor) ['local.get (w-A 0)]] + w-val d + '((i64.xor))))
     + [['i64.and] ['local.set (w-V 0)]]
     + w-flags d 0)
   ;; mulo: d = a*b, the branch on signed overflow -- no wide multiply, so the quotient check,
   ;; guarded where the division itself would trap (-1 against the minimum)
   (w-mulo-cond d a b)                               ; -> an i32 on the stack
    (w-flags a b
     + [['local.get (w-A 0)] ['local.get (w-B 0)] '(i64.mul)] + w-set d
     + [['local.get (w-A 0)] '(i64.eqz) '(if i32) '(i32.const 0) '(else)
        ['local.get (w-A 0)] '(i64.const -1) '(i64.eq) '(if i32)
        ['local.get (w-B 0)] '(i64.const -9223372036854775808) '(i64.eq) '(else)]
     + w-val d + [['local.get (w-A 0)] '(i64.div_s) ['local.get (w-B 0)] '(i64.ne) '(end) '(end)])
   (w-mulo d a b lbl dep) (w-mulo-cond d a b + '((if)) + w-jump lbl (dep + 1) + '((end)))

   ;; memory: (forms . memarg-offset); a negative displacement folds into the address
   (w-mem base off) (off < 0 ? ((w-val base + [['i64.const off] '(i64.add)]) . 0) ((w-val base) . off))
   (w-memx base ix sc dp)
    (: a (w-val base + w-val ix + [['i64.const sc] '(i64.mul) '(i64.add)])
       (dp < 0 ? ((a + [['i64.const dp] '(i64.add)]) . 0) (a . dp)))
   w-ld {'ld '(i64.load 3) 'ld1 '(i64.load8_s 0) 'ld2 '(i64.load16_s 1) 'ld4 '(i64.load32_s 2)
         'ldu1 '(i64.load8_u 0) 'ldu2 '(i64.load16_u 1) 'ldu4 '(i64.load32_u 2)}
   w-st-ops {'st '(i64.store 3) 'st1 '(i64.store8 0) 'st2 '(i64.store16 1) 'st4 '(i64.store32 2)}
   ;; a 32-bit memory takes an i32 address: the i64's low half
   (w-ea a) (peep w-st 'm32 0 ? (a + '((i32.wrap_i64))) a)
   (w-load op m d) (w-ld op @ r (w-ea <m + [[<r (r 1) >m]] + w-set d))
   (w-store op m s) (w-st-ops op @ r (w-ea <m + w-val s + [[<r (r 1) >m]]))
   ;; push and pop move sp by 16, the word at the low end: the frame stays 16-aligned, and
   ;; gen.l's frame offsets count on it
   (w-push s) ('((global.get 0) (i64.const 16) (i64.sub) (global.set 0)) + w-ea '((global.get 0)) + w-val s + '((i64.store 3 0)))
   (w-pop d) (w-ea '((global.get 0)) + '((i64.load 3 0)) + w-set d + '((global.get 0) (i64.const 16) (i64.add) (global.set 0)))
   ;; r0 <-> [r1], w bytes: the old value (sign-extended) lands in r0
   (w-xchg w)
    (w-ea (w-val 'r1) + [[(w = 4 ? 'i64.load32_s 'i64.load) (w = 4 ? 2 3) 0] ['local.set (w-A 0)]]
     + w-ea (w-val 'r1) + w-val 'r0 + [[(w = 4 ? 'i64.store32 'i64.store) (w = 4 ? 2 3) 0]]
     + [['local.get (w-A 0)]] + w-set 'r0)

   ;; env: name -> (fn idx [n]) | (data addr) | (null). a call under uni hands every argument
   ;; local and takes all four answers back; the per-arity lane counts.
   ;; a function's address is base + 8i, not its table index: word-aligned and above any data
   ;; address, since love reads a word's low bits as its tag. w-indirect takes the index back out
   w-fnbase (1 << 40)
   (w-fnaddr i) (w-fnbase + 8 * i)
   (w-sym x) (peep (peep w-st 'env {}) x ())
   ;; a callee's shape, (ni nf ri rf) off the link's 'sg by its index: the argument registers
   ;; it takes and the answers it leaves. () is the whole sixteen and four, a callr's type
   (w-sig e) (two? e ? (peep (peep w-st 'sg {}) (e 1) ()) ())
   (w-res s) (two? s ? (s 2 + 4 * s 3) 10)
   (w-get i) ['local.get (w-loc i)]
   (w-put i) ['local.set (w-loc i)]
   (w-args e) (w-uni? 0 ? (w-sig e @ s (two? s ? (map w-get ^<s + map (i \ w-get (i + 8)) ^<>s) (map w-get ^16)))
                 (catmap (i \ [['local.get i]]) ^(e 2)))
   (w-rets e) (w-uni? 0 ? (w-sig e @ s (two? s ? (map (i \ w-put (i + 8)) (rev ^(s 3)) + map w-put (rev ^(s 2)))
                                          [(w-put 9) (w-put 8) (w-put 1) (w-put 0)]))
                 [['local.set 0]])
   (w-indirect d op) (w-uni? 0 ? (w-args () + w-val d
                                  + [['i64.const w-fnbase] ['i64.sub] ['i64.const 3] ['i64.shr_u]
                                     ['i32.wrap_i64] [op 0 0]])
                        (scare 'wasm-indirect-needs-uni d))
   (w-la d x)
    (w-sym x @- (scare 'wasm-la x)
     ('fn . u . _)   ([['i64.const (w-fnaddr u)]] + w-set d)
     ('data . u . _) ([['i64.const u]] + w-set d)
     ('null . _) ([['i64.const 0]] + w-set d))
   (w-jump l d) (: labs (peep w-st 'labs {}) j (peep labs l -1)
                   (j < 0 ? (scare 'wasm-nolabel l) [['i32.const j] ['local.set (w-lab 0)] ['br d]]))
   ;; a jmp names a label of this function, or a function: gen.l's direct tail call
   (w-jmp l d) (: labs (peep w-st 'labs {}) j (peep labs l -1)
                  (0 <= j ? (w-jump l d)
                     (w-sym l @ e
                        ; a return_call's answers are the caller's own; the link sees that they are
                        (? (two? e && <e = 'fn && w-uni? 0)
                            (w-res (w-sig e) = w-res (peep w-st 'me ()) ? (w-args e + [['return_call (e 1)]])
                               (w-args e + [['call (e 1)]] + w-rets e + w-ret 0))
                           (two? e && <e = 'null) '((unreachable))
                           (scare 'wasm-nolabel l)))))
   (w-call x) (w-sym x @ e
                 (? (x = '__love_wthrow && peep w-st 'tag 0) (w-val 'r0 + '((throw 0)))
                    (two? e && <e = 'null) '((unreachable))         ; the C guards the call; reaching it is a trap
                    !(two? e && <e = 'fn) (scare 'wasm-nocall x)
                    (w-args e + [['call (e 1)]] + w-rets e)))
   (w-ret _) (w-uni? 0 ? (peep w-st 'me () @ s
                            ((two? s ? (map w-get ^(s 2) + map (i \ w-get (i + 8)) ^(s 3))
                                [(w-get 0) (w-get 1) (w-get 8) (w-get 9)]) + '((return))))
                '((local.get 0) (return)))

   ;; one IR form, at segment depth d. refused: sys (the kernel is an import, __love_sys), tp,
   ;; raw, the 128-bit lane
   (w-ins f d)
    (<f @
     'li   (w-val (f 2) + w-set (f 1))
     'mov  (w-val (f 2) + w-set (f 1))
     ('add || 'sub || 'and || 'or || 'xor || 'imul || 'div || 'udiv || 'rem || 'urem)
           (w-val (f 2) + w-val (f 3) + [[(w-alu <f)]] + w-set (f 1))
     'adds (w-addsub 'add (f 1) (f 2) (f 3))
     'subs (w-addsub 'sub (f 1) (f 2) (f 3))
     'mulo (w-mulo (f 1) (f 2) (f 3) (f 5) d)
     ('shl || 'shr || 'sar || 'rol || 'ror || 'shlv || 'shrv || 'sarv || 'rorv)
           (w-val (f 1) + w-val (f 2) + [[(w-alu <f)]] + w-set (f 1))
     ('ror4 || 'rorv4)                                   ; the 32-bit rotate, zero-extending
           (w-val (f 1) + '((i32.wrap_i64)) + w-val (f 2) + '((i32.wrap_i64) (i32.rotr) (i64.extend_i32_u)) + w-set (f 1))
     'neg  ([['i64.const 0]] + w-val (f 1) + '((i64.sub)) + w-set (f 1))
     'not  (w-val (f 1) + '((i64.const -1) (i64.xor)) + w-set (f 1))
     'inc  (w-val (f 1) + '((i64.const 1) (i64.add)) + w-set (f 1))
     'dec  (w-val (f 1) + '((i64.const 1) (i64.sub)) + w-set (f 1))
     'sx1  (w-val (f 1) + '((i64.extend8_s)) + w-set (f 1))
     'sx2  (w-val (f 1) + '((i64.extend16_s)) + w-set (f 1))
     'sx4  (w-val (f 1) + '((i64.extend32_s)) + w-set (f 1))
     'zx1  (w-val (f 1) + '((i64.const 255) (i64.and)) + w-set (f 1))
     'zx2  (w-val (f 1) + '((i64.const 65535) (i64.and)) + w-set (f 1))
     'zx4  (w-val (f 1) + '((i64.const 4294967295) (i64.and)) + w-set (f 1))
     'clz  (w-val (f 2) + '((i64.clz)) + w-set (f 1))
     'cmp  (w-flags (f 1) (f 2))
     'test (pin w-st 'fl 0,
            w-val (f 1) + w-val (f 2) + [['i64.and] ['local.set (w-A 0)] ['i64.const 0] ['local.set (w-B 0)]])
     'set  (w-cond (f 1) + '((i64.extend_i32_u)) + w-set (f 2))
     'cmov (w-val (f 3) + w-val (f 2) + w-cond (f 1) + '((select)) + w-set (f 2))
     ('jmp || 'jmp8) (w-jmp (f 1) d)
     ('br || 'br8)   (w-cond (f 1) + [['if]] + w-jump (f 2) (d + 1) + [['end]])
     ;; a table jump here: the loop's own br_table carries each jmpt's labels past its segments
     ;; ('jx: the lists and where each begins), so the index, held to the list, is the label local
     'jmpt (: n #(f 3)
              (base l) (? (atom? l) (scare 'wasm-nojmpt (f 3)) (<(<l) = f 3) (<l 1) (base >l))
              (w-val (f 1) + '((i32.wrap_i64)) + [['i32.const (n - 1)]] + w-val (f 1) + [['i64.const n]]
               + '((i64.lt_u) (select)) + [['i32.const (base (peep w-st 'jx ()))] '(i32.add) ['local.set (w-lab 0)] ['br d]]))
     ('ld || 'ld1 || 'ld2 || 'ld4 || 'ldu1 || 'ldu2 || 'ldu4) (w-load <f (w-mem (f 2) (f 3)) (f 1))
     ('st || 'st1 || 'st2 || 'st4) (w-store <f (w-mem (f 1) (f 2)) (f 3))
     'ldx  (w-load 'ld (w-memx (f 2) (f 3) (f 4) (f 5)) (f 1))
     'stx  (w-store 'st (w-memx (f 1) (f 2) (f 3) (f 4)) (f 5))
     'ldxb (w-load 'ldu1 (w-memx (f 2) (f 3) (f 4) (f 5)) (f 1))
     'ldxh (w-load 'ldu2 (w-memx (f 2) (f 3) (f 4) (f 5)) (f 1))
     'stxb (w-store 'st1 (w-memx (f 1) (f 2) (f 3) (f 4)) (f 5))
     ('lea || 'lean) (w-val (f 2) + [['i64.const (f 3)] '(i64.add)] + w-set (f 1))
     'leax (w-memx (f 2) (f 3) (f 4) (f 5) @ m (<m + [['i64.const >m] '(i64.add)] + w-set (f 1)))
     ('la || 'lar) (w-la (f 1) (f 2))
     'push (w-push (f 1))
     'pop  (w-pop (f 1))
     'call (w-call (f 1))
     'wsj (w-reg 'r0 @ a
             (w-ea [['local.get a]] @ ea
                (ea + [['local.get w-me] '(i64.store 3 0)] + ea + '((global.get 0) (i64.store 3 8))
                 + ea + [['i64.const (peep (peep w-st 'labs {}) (f 1) -1)] '(i64.store 3 16) '(i64.const 0) ['local.set a]])))
     'callr (w-indirect (f 1) 'call_indirect + w-rets ())
     'jmpr  (w-indirect (f 1) 'return_call_indirect)
     'ret  (w-ret 0)
     ;; raw bytes are refused but for an empty asm and gen.l's rv64 sync idioms, on one thread:
     ;; the fence is nothing, amoswap.w/d.aq a0,a0,(a1) an exchange through A
     'raw (f 1 @ bs
             (? (atom? bs || bs = '(15 0 16 3)) ()
                (bs = '(47 165 165 12)) (w-xchg 4)
                (bs = '(47 181 165 12)) (w-xchg 8)
                (scare 'wasm-noasm bs)))
     'trap '((unreachable))
     ('nop || 'align) ()
     ('movsd || 'movapd || 'movss) (w-fval (f 2) + w-fset (f 1))
     ('addsd || 'subsd || 'mulsd || 'divsd)
           (w-fval (f 1) + w-fval (f 2) + [[(w-fp3 <f)]] + w-fset (f 1))
     'xorpd (w-fval (f 1) + '((i64.reinterpret_f64)) + w-fval (f 2) + '((i64.reinterpret_f64) (i64.xor) (f64.reinterpret_i64)) + w-fset (f 1))
     'ucomisd (pin w-st 'fl 1, w-fval (f 1) + [['local.set w-FA]] + w-fval (f 2) + [['local.set w-FB]])
     'ucomiss (pin w-st 'fl 1,                                     ; promotion is exact
               w-fval (f 1) + w-unss + [['f64.promote_f32] ['local.set w-FA]]
               + w-fval (f 2) + w-unss + [['f64.promote_f32] ['local.set w-FB]])
     ('addss || 'subss || 'mulss || 'divss)
           (w-fval (f 1) + w-unss + w-fval (f 2) + w-unss + [[(w-fp3 <f)]] + w-pkss + w-fset (f 1))
     'cvtsi2ss  (w-val (f 2) + '((f32.convert_i64_s)) + w-pkss + w-fset (f 1))
     'cvtui2ss  (w-val (f 2) + '((f32.convert_i64_u)) + w-pkss + w-fset (f 1))
     'cvttss2si (w-fval (f 2) + w-unss + '((i64.trunc_sat_f32_s)) + w-set (f 1))
     'cvttss2ui (w-fval (f 2) + w-unss + '((i64.trunc_sat_f32_u)) + w-set (f 1))
     'movdxr (w-val (f 2) + '((i32.wrap_i64) (i64.extend_i32_u) (f64.reinterpret_i64)) + w-fset (f 1))
     'movdrx (w-fval (f 2) + '((i64.reinterpret_f64) (i32.wrap_i64) (i64.extend_i32_u)) + w-set (f 1))
     'cvtsi2sd  (w-val (f 2) + '((f64.convert_i64_s)) + w-fset (f 1))
     'cvtui2sd  (w-val (f 2) + '((f64.convert_i64_u)) + w-fset (f 1))
     'cvttsd2si (w-fval (f 2) + '((i64.trunc_sat_f64_s)) + w-set (f 1))
     'cvttsd2ui (w-fval (f 2) + '((i64.trunc_sat_f64_u)) + w-set (f 1))
     'movqxr (w-val (f 2) + '((f64.reinterpret_i64)) + w-fset (f 1))
     'movqrx (w-fval (f 2) + '((i64.reinterpret_f64)) + w-set (f 1))
     'cvtsd2ss (w-fval (f 2) + '((f32.demote_f64) (i32.reinterpret_f32) (i64.extend_i32_u) (f64.reinterpret_i64)) + w-fset (f 1))
     'cvtss2sd (w-fval (f 2) + '((i64.reinterpret_f64) (i32.wrap_i64) (f32.reinterpret_i32) (f64.promote_f32)) + w-fset (f 1))
     'ldsd (w-mem (f 2) (f 3) @ m (w-ea <m + [['f64.load 3 >m]] + w-fset (f 1)))
     'stsd (w-mem (f 1) (f 2) @ m (w-ea <m + w-fval (f 3) + [['f64.store 3 >m]]))
     'ldss (w-mem (f 2) (f 3) @ m (w-ea <m + [['i32.load 2 >m]] + '((i64.extend_i32_u) (f64.reinterpret_i64)) + w-fset (f 1)))
     'stss (w-mem (f 1) (f 2) @ m (w-ea <m + w-fval (f 3) + '((i64.reinterpret_f64) (i32.wrap_i64)) + [['i32.store 2 >m]]))
           (scare 'wasm-noins <f))
   ;; split at the labels: (segments . label tablet), the entry segment 0, labels 1..k in order
   (w-segs prog)
    (: labs {}
       (go l cur segs k)
        (atom? l ? (rev ((rev cur) . segs))
           (<l @ ins
              (<ins = 'label ? (pin labs (ins 1) (k + 1), go >l () ((rev cur) . segs) (k + 1))
                 (go >l (ins . cur) segs k))))
       ((go prog () () 0) . labs))
   ;; the relooper: structured block, loop, br_if wherever the graph is reducible, else the
   ;; dispatch loop (always, under MOON_ABLATE=reloop). the shape is Ramsey's (Beyond
   ;; Relooper): a node's merge children wear blocks, a loop header a loop, a branch to either
   ;; is a br, and any other branch inlines its target, which only that branch reaches.
   ;; pass 1, in the IR's order -- the flags mode reads emission order, so every form is
   ;; lowered here and the emission below only arranges. a block is [code kind target cond]:
   ;; kind 'jmp (to a label), 'br (to a label on cond, an i32, else on to the next block),
   ;; 'sw (a jmpt: to the cond'th of its labels, an i32 in range), 'fall, 'end (cond the lowered exit: ret, a tail call, a trap)
   (w-blocks prog)
    (: labset (w-labels prog)
       labs {}
       (mk code kind tg cond) [(rev code) kind tg cond]
       (go l cur acc)
        (atom? l ? (rev (mk cur 'fall () () . acc))
           (: f <l op <f
              (? (op = 'label) (mk cur 'fall () () . acc @ bs (pin labs (f 1) #bs, go >l () bs))
                 ((op = 'jmp || op = 'jmp8) && labset (f 1)) (go >l () (mk cur 'jmp (f 1) () . acc))
                 (op = 'br || op = 'br8) (go >l () (mk cur 'br (f 2) (w-cond (f 1)) . acc))
                 (op = 'mulo) (go >l () (mk cur 'br (f 5) (w-mulo-cond (f 1) (f 2) (f 3)) . acc))
                 (op = 'jmpt) (go >l () (mk cur 'sw (f 3) (w-val (f 1) + '((i32.wrap_i64))) . acc))
                 (elem op '(jmp jmp8 ret jmpr trap)) (go >l () (mk cur 'end () (w-ins f 0) . acc))
                 (go >l (rev (w-ins f 0) + cur) acc))))
       bs (go prog () ())
       ((map (b \ [<b (b 1) ((b 1) @ ('jmp || 'br) (labs (b 2)) 'sw (map labs (b 2)) ()) (b 3)]) bs) . labs))
   (w-abl? nm) (: s (getenv "MOON_ABLATE") t (show nm) n (string? s ? #s 0) m #t   ; nm anywhere in it
                  (go i) (? (n < i + m) 0 (snip s i (i + m) = t) 1 (go (i + 1)))
                  (n ? (go 0) 0))
   ;; the lowered blocks tidied (MOON_ABLATE=wtidy leaves them as laid): a local set and read
   ;; back at once is a tee, or neither where nothing reads it after -- at once, or past plain
   ;; pushes, which then go ahead of the value's own forms; a set nothing reads is a drop, which
   ;; goes with a plain push ahead of it. liveness is read off the wasm, a bit a local, over the
   ;; blocks' own edges; a function whose forms carry control of their own is left
   w-ctl {'if 1 'else 1 'end 1 'block 1 'loop 1 'br 1 'br_if 1 'br_table 1 'try_table 1}
   ;; what a form pops, where it pushes one and does nothing else
   w-ar (foldl (t \ o \ pin t o 2)
               (foldl (t \ o \ pin t o 1)
                      (foldl (t \ o \ pin t o 0) {} '(local.get i64.const i32.const f64.const global.get))
                      '(i64.eqz i32.eqz i64.clz i64.ctz i64.popcnt i64.extend8_s i64.extend16_s i64.extend32_s
                        i64.extend_i32_u i64.extend_i32_s i32.wrap_i64 i64.reinterpret_f64 f64.reinterpret_i64
                        i32.reinterpret_f32 f32.reinterpret_i32 f64.promote_f32 f32.demote_f64
                        f64.convert_i64_s f64.convert_i64_u f32.convert_i64_s f32.convert_i64_u
                        i64.trunc_sat_f64_s i64.trunc_sat_f64_u i64.trunc_sat_f32_s i64.trunc_sat_f32_u
                        i64.load i64.load8_s i64.load16_s i64.load32_s i64.load8_u i64.load16_u i64.load32_u
                        f64.load i32.load))
               '(i64.add i64.sub i64.mul i64.div_s i64.div_u i64.rem_s i64.rem_u i64.and i64.or i64.xor
                 i64.shl i64.shr_u i64.shr_s i64.rotl i64.rotr i64.eq i64.ne i64.lt_s i64.le_s i64.gt_s
                 i64.ge_s i64.lt_u i64.le_u i64.gt_u i64.ge_u i32.and i32.or i32.rotr f64.add f64.sub f64.mul f64.div
                 f32.add f32.sub f32.mul f32.div f64.eq f64.lt f64.le))
   (w-tidy bs succs)
    (: n #bs
       (bit i) (1 << i)
       (has m i) (0 < (m & bit i))
       (off m i) (has m i ? (m - bit i) m)
       ; a run's reads ahead of a write and its writes, onto g k; () where a form carries control
       ; or names a local past 59
       (gk l g k) (atom? l ? [g k]
                    (<l @ f
                       (!(two? f) ? (gk >l g k)
                          (<f @ 'local.get (<>f @ i (59 < i ? () (gk >l (has k i ? g (g | bit i)) k)))
                                ('local.set || 'local.tee) (<>f @ i (59 < i ? () (gk >l g (k | bit i))))
                                op (peep w-ctl op 0 ? () (gk >l g k))))))
       gks {} sst {} lin {}
       _ (foldl (i \ b \ (pin gks i (gk <b 0 0 @ a (two? a ? (gk (b 3) <a (a 1)) ())), pin sst i (succs i), i + 1)) 0 bs)
       (out i) (foldl (m \ j \ (j < n ? (m | peep lin j 0) m)) 0 (sst i))
       (pass i ch) (i < 0 ? ch
                      ((gks i) @ [g k] (: o (out i) v (g | (o - (o & k)))
                                         (v = peep lin i 0 ? (pass (i - 1) ch) (pin lin i v, pass (i - 1) 1)))))
       (fix _) (pass (n - 1) 0 ? (fix 0) 0)
       ; the forms, last first, that push the one value on top and do nothing else -> how many | -1
       (prod u need m) (? (need = 0) m
                          (atom? u || 48 < m) -1
                          (peep w-ar <(<u) -1 @ a (a < 0 ? -1 (prod >u (need - 1 + a) (m + 1)))))
       ; the plain pushes ahead of a read of i -> how many | -1
       (lead a i k) (? !(two? a) -1
                       (<a = ['local.get i]) k
                       (3 < k) -1
                       (peep w-ar <(<a) -1 = 0) (lead >a i (k + 1))
                       -1)
       ; back over a run: r the forms last first, acc what stays, lv the live set after each of
       ; acc's, live the one after the point -> [forms live]
       (back r acc lv live)
        (atom? r ? [acc live]
           (: x <r u >r
              ((two? x ? <x 0) @
                 'local.get
                  (<>x @ i (two? acc && <(<acc) = 'drop ? (back u >acc >lv live) (back u (x . acc) (live . lv) (live | bit i))))
                 'local.set
                  (: i <>x
                     k (lead acc i 0)
                     m (? (k = 0) 0 (0 < k) (prod u 1 0) -1)
                     (? (0 <= k && 0 <= m)
                         ((drop k lv) 0 @ la
                            (back ((has la i ? [['local.tee i]] ()) + take m u + rev (take k acc) + drop m u)
                                  (drop (k + 1) acc) (drop (k + 1) lv) la))
                        (has live i) (back u (x . acc) (live . lv) (off live i))
                        (back u ('(drop) . acc) (live . lv) live)))
                 'local.tee
                  (<>x @ i (has live i ? (back u (x . acc) (live . lv) (off live i)) (back u acc lv live)))
                 ('i64.const || 'i32.const || 'f64.const || 'global.get)
                  (two? acc && <(<acc) = 'drop ? (back u >acc >lv live) (back u (x . acc) (live . lv) live))
                 _ (back u (x . acc) (live . lv) live))))
       ; a block's condition is laid straight after its code, so the two are one run
       (blk i b) [<(back (rev (b 3) + rev <b) () () (out i)) (b 1) (b 2) ()]
       (? (any (i \ !(two? (gks i))) ^n) bs
          (fix 0, rev >(foldl (a \ b \ ((<a + 1) . (blk <a b . >a))) [0] bs))))
   ;; the body, or () where the graph is irreducible
   (w-reloop prog)
    (: bs0 <(w-blocks prog) n #bs0
       (succs i) (: b (bs0 i) nx (i + 1 < n ? [(i + 1)] ())
                    ((b 1) @ 'jmp [(b 2)]
                            'br  (elem (b 2) nx ? nx ((b 2) . nx))
                            'sw  (foldl (a \ j \ elem j a ? a (j . a)) () (b 2))
                            'fall nx
                            ()))
       bs (w-abl? 'wtidy ? bs0 (w-tidy bs0 succs))
       ;; reverse postorder from the entry; what it misses is dead and never laid
       seen {}
       (visit i acc) (seen i ? acc (pin seen i 1, i . foldl (a \ j \ visit j a) acc (succs i)))
       rpo (visit 0 ())
       rpon (foldl (t \ k \ pin t (rpo k) k) {} ^#rpo)
       (rk i) (peep rpon i -1)
       pr (foldl (t \ i \ (map (j \ pin t j (i . t j)) (succs i), t)) {} rpo)
       ;; dominators, the iterative way (Cooper, Harvey, Kennedy)
       dm (pin {} 0 0)
       (idom i) (peep dm i -1)
       (inter a b) (? (a = b) a (rk a > rk b) (inter (idom a) b) (inter a (idom b)))
       (step _) (foldl (\ ch v (v = 0 ? ch
                                 (: ps (filter (p \ 0 <= idom p) (pr v))
                                    nw (foldl inter <ps >ps)
                                    (nw = idom v ? ch (pin dm v nw, 1)))))
                       0 rpo)
       (fix _) (step 0 ? (fix 0) 0)
       _ (fix 0)
       (dom? v u) (? (u = v) 1 (u = 0) 0 (dom? v (idom u)))          ; v dominates u
       ;; an edge back to a dominator is a loop's; any other edge against the order is
       ;; irreducible, and the dispatch loop keeps that function
       reducible (foldl (\ a u (a && foldl (\ a2 v (a2 && (rk u < rk v || dom? v u))) 1 (succs u))) 1 rpo)
       hds (foldl (t \ v \ pin t v (foldl (\ a u (a || dom? v u)) 0 (pr v))) {} rpo)
       ;; a br_table inlines no target: each wears a block
       swt (foldl (t \ i \ ((bs i) 1 = 'sw ? (foldl (t2 \ j \ pin t2 j 1) t ((bs i) 2)) t)) {} rpo)
       mgs (foldl (t \ v \ pin t v (peep swt v 0 || 2 <= #(filter (u \ !(dom? v u)) (pr v)))) {} rpo)
       (hd? v) (peep hds v 0)  (mg? v) (peep mgs v 0)
       (merge-kids x) (filter (v \ v != 0 && mg? v && idom v = x) (rev rpo))   ; last in order outermost
       ;; the emission. ctx: the labels open around the point, innermost first --
       ;; (loop . h), (block . y), if
       (depth e c k) (? (atom? c) (scare 'wasm-reloop e) (<c = e) k (depth e >c (k + 1)))
       (needs-br? x y) (y < n && (dom? y x || mg? y))
       (br-to x y ctx) [['br (depth (dom? y x ? ('loop . y) ('block . y)) ctx 0)]]
       (tree x ctx)
        (: hd (hd? x) c2 (hd ? (('loop . x) . ctx) ctx)
           body (within x (merge-kids x) c2)
           (hd ? ('((loop)) + body + '((end))) body))
       (within x ks ctx)
        (two? ks ? ('((block)) + within x >ks (('block . <ks) . ctx) + '((end)) + tree <ks ctx)
           (bs x 0 + term x ctx))
       (branch x y ctx) (? (n <= y) '((unreachable)) (needs-br? x y) (br-to x y ctx) (tree y ctx))
       (term x ctx)
        (: b (bs x) nx (x + 1)
           ((b 1) @ 'jmp  (branch x (b 2) ctx)
                   'fall (branch x nx ctx)
                   'end  (b 3)
                   'sw   (map (y \ depth (dom? y x ? ('loop . y) ('block . y)) ctx 0) (b 2) @ ds
                            (b 3 + [['br_table ds (ds (#ds - 1))]]))
                   'br   (: t (b 2) cc (b 3)
                            (? (t = nx) (cc + '((drop)) + branch x nx ctx)
                               (needs-br? x t) (cc + [['br_if (depth (dom? t x ? ('loop . t) ('block . t)) ctx 0)]] + branch x nx ctx)
                               (needs-br? x nx) (cc + '((i32.eqz)) + [['br_if (depth (dom? nx x ? ('loop . nx) ('block . nx)) ctx 0)]] + tree t ctx)
                               (cc + '((if)) + tree t ('if . ctx) + '((else)) + branch x nx ('if . ctx) + '((end)))))))
       (reducible ? (tree 0 () + '((unreachable)))))
   ;; each __sigsetjmp call becomes the save, and a label to land on
   (w-sjsites l i)
    (atom? l ? ()
       (<l = '(call __sigsetjmp)
        ? (nom ".sj\(i)" @ s (['wsj s] . (['label s] . w-sjsites >l (i + 1))))
        (<l . w-sjsites >l i)))
   ;; a __sigsetjmp caller around its dispatch loop: the next activation, and a catch that lands
   ;; a buffer of its own or throws it on
   (w-sjwrap body)
    (w-ea [['local.get w-jb]] @ jb
     ('((global.get 1)) + [['local.tee w-me]] + '((i64.const 1) (i64.add) (global.set 1) (loop) (block i64) (try_table void ((0 0))))
      + body
      + '((end) (unreachable) (end)) + [['local.set w-jb]] + jb + ['(i64.load 3 0) ['local.get w-me] '(i64.eq) '(if void)]
      + jb + ['(i64.load 3 24) ['local.set (w-reg 'r0)]]
      + jb + '((i64.load 3 8) (global.set 0))
      + jb + ['(i64.load 3 16) '(i32.wrap_i64) ['local.set (w-lab 0)] '(br 1) '(end)
              ['local.get w-jb] '(throw 0) '(end) '(unreachable)]))
   ;; -> (locals . body). mode: 'uni, or the parameter count of the per-arity lane
   (wasm-fn prog0 mode env)
    (: uni (mode = 'uni)
       _ (pin w-st 'uni (uni ? 1 0)) _ (pin w-st 'fl 0) _ (pin w-st 'env env)
       _ (pin w-st 'pm (peep w-st 'me () @ s (two? s ? (w-perm <s <>s) (w-perm 8 8))))
       _ (pin w-st 'labs {})
       sj (uni && peep w-st 'tag 0 && elem '(call __sigsetjmp) prog0)
       prog (sj ? (w-sjsites prog0 0) prog0)
       r (sj || w-abl? 'reloop ? () (w-reloop prog))
       (two? r ? ((w-locals (uni ? 0 mode)) . r)
          (: _ (pin w-st 'fl 0)
             s (w-segs prog) segs <s k (#segs - 1)
             _ (pin w-st 'labs >s)
             jls (foldl (a \ f \ (two? f && <f = 'jmpt && !(elem (f 3) a) ? (f 3 . a) a)) () prog)
             jx (rev >(foldl (a \ ls \ ((<a + #ls) . ([ls <a] . >a))) [(k + 1)] (rev jls)))
             _ (pin w-st 'jx jx)
             (seg j) (catmap (f \ (w-ins f (k - j))) (segs j))
             loop ('((loop)) + catmap (_ \ '((block))) ^(k + 1)
                   + [['local.get (w-lab 0)] ['br_table (map (j \ j) ^(k + 1) + catmap (e \ map (l \ peep >s l 0) <e) jx) 0]]
                   + catall (map (j \ ('((end)) + seg j)) ^(k + 1))
                   + '((end) (unreachable)))
             ((w-locals (uni ? 0 mode) + (sj ? '((2 i64))))
              . [['i32.const 0] ['local.set (w-lab 0)]] + (sj ? (w-sjwrap loop) loop)))))

   ;; the hand lane's program: functions by name, one type per arity in use.
   ;; p: {'imports ((mod name n) ..) 'fns ((name n prog) ..) 'exports (name ..)
   ;;     'memory (min [max]) 'data .. 'start name}
   (wasm-program p)
    (: imps (p 'imports)  fns (p 'fns)
       ars ({} @ t (map (i \ (pin t (i 2) 1)) imps, map (f \ (pin t (f 1) 1)) fns, sort (keys t)))
       tyof ({} @ t (map (i \ pin t (ars i) i) (jot #ars), t))
       (ty n) (tyof n)
       env (: t {} ni #imps
              (map (i \ (pin t (nom (imps i 1)) ['fn i (imps i 2)])) ^ni,   ; a call names it by nom
               map (i \ pin t (fns i 0) ['fn (i + ni) (fns i 1)]) (jot #fns),
               t))
       (idx name) (peep env name () @ e (atom? e ? (scare 'wasm-noname name) (e 1)))
       n (#imps + #fns)
       start (p 'start)
       {'types (map (a \ [(map (_ \ 'i64) ^a) '(i64)]) ars)
        'imports (map (i \ [(i 0) (i 1) ['func (ty (i 2))]]) imps)
        'funcs (map (f \ (wasm-fn (f 2) (f 1) env @ r [(ty (f 1)) <r >r])) fns)
        'table n 'elem ^n
        'memory (peep p 'memory '(1))
        'data (p 'data)
        'exports (map (e \ [(show e) 'func (idx e)]) (p 'exports) + '(("mem" memory 0)))
        'start (start = () ? -1 (idx start))})

   ;; the whole program, off gen.l's objects. a tu is cgen-obj's tuple with the weak names
   ;; appended: (tforms dforms fnames gnames nforms iforms lnames xsecs bforms rforms xfns
   ;; weaks). the names are strings, the labels in the forms noms.
   ;; the symbol positions: where a nom in a form is a label and not a register or an op
   (w-symap f ren)
    (: (m x) (peep ren x x)
       (atom? f ? f
          (<f @ ('label || 'call || 'jmp || 'jmp8 || 'lapool) [<f (m (f 1))]
                ('la || 'lar) [<f (f 1) (m (f 2))]
                'br [<f (f 1) (m (f 2))]
                'mulo [<f (f 1) (f 2) (f 3) (f 4) (m (f 5))]
                'jmpt [<f (f 1) (f 2) (map m (f 3))]
                'raw [<f (map (x \ (two? x && <x = 'fix ? [<x (x 1) (x 2) (m (x 3)) (x 4)] x)) (f 1))]
                f)))
   ;; the noms a stream defines (its labels) and the ones it names
   (w-labels-into t forms) (foldl (\ a f (two? f && <f = 'label ? (pin a (f 1) 1) a)) t forms)
   (w-labels forms) (w-labels-into {} forms)
   (w-refs forms t)
    (:- (foldl f1 t forms)
     (f2 a2 x) (x @- a2 ('fix . u) (pin a2 <>>u 1))
     (f1 a f) (f @- a (m . n) (m @- a ('call || 'jmp || 'jmp8 || 'lapool) (pin a <n 1)
                                      ('la || 'lar)                       (pin a <>n 1)
                                      'raw                                (foldl f2 a <n))))
   (w-tu-streams tu) (<tu + <>tu + tu 4 + tu 5 + tu 8 + tu 9 + catmap caup (tu 7 + tu 10))
   ;; one tu's (defs . refs): the global names it defines and the names it wants from outside
   (wasm-tu-syms tu)
    (: defs (map nom $ <>>tu + <>>>tu)
       labs (w-labels (w-tu-streams tu))
       refs (filter (nil? * labs) (keys (w-refs (w-tu-streams tu) {})))
       (defs . refs))
   ;; the text stream split at the function labels -> ((name forms) ..), between-function
   ;; alignment dropped; the sectioned functions (xfns) ride the same shape
   ;; -> (((name forms) ..) . aliases): a second function label on code nothing has been
   ;; laid for yet is another name for the same function (an alias attribute)
   (w-split forms fnset)
    (: als {}
       (go l cur name acc)
        (atom? l ? (rev (name = () ? acc ([name (rev cur)] . acc)))
           (<l @ f
              (? (two? f && <f = 'label && fnset <>f)
                 (name != () && atom? cur ? (pin als <>f name, go >l cur name acc)
                    (go >l () <>f (name = () ? acc ([name (rev cur)] . acc))))
                 (two? f && <f = 'align) (go >l cur name acc)
                 (go >l (f . cur) name acc))))
       (go forms () () () . als))
   ;; a data stream laid at addr: (addr' items) with items ((addr . bytes) | (addr fix-sym aux)),
   ;; where bytes is one byte or a string standing for every byte in it
   (w-lay-data forms addr syms items)
    (forms @- [addr items] (f . fs)
     (<f @ 'label (pin syms <>f ['data addr], w-lay-data >forms addr syms items)
           'align (: n <>f a2 (addr + (n - addr % n) % n)
                          (w-lay-data >forms a2 syms items))
           ; a run of plain bytes lands as one string item, not a cons and an address per byte
           'raw (:- (go <>f addr items () addr) (go xs a acc run r0)
                 (: (flush _) (two? run ? ((r0 . string (rev run)) . acc) acc)
                    (xs @- (w-lay-data >forms a syms (flush 0))
                     (x . xs) (? (two? x)   (go xs (a + 8) ([a (x 3) (x 4)] . flush 0) () (a + 8))
                                 (string? x) (go xs (a + #x) ((a . x) . flush 0) () (a + #x))
                                 (go xs (a + 1) acc (x . run) (two? run ? r0 a))))))
           x (scare 'wasm-data-form x)))
   ;; an object off disk: the gen tuple as text, or a container -- `wo1 TEXTLEN BLOBLEN..` on
   ;; the first line, the text, then the blobs, each standing as (blob k) in its raw form, so
   ;; the reader never conses a big literal per byte. () when the text is not an object.
   (wo-head text)                                   ; -> [(textlen bloblen ..) start]
    (:- (go 4 0 () 0) (go i n acc any)
     (text i @ c
        (? (c = 10) [(rev (any ? (n . acc) acc)) (i + 1)]
           (c = 32) (go (i + 1) 0 (any ? (n . acc) acc) 0)
           (go (i + 1) (n * 10 + c - 48) acc 1))))
   (wo-blobs text lens at)
    (:- (go lens at ()) (go ls a acc) (atom? ls ? (rev acc) (go >ls (a + <ls) (snip text a (a + <ls) . acc))))
   (wo-fill tu blobs)
    (: (item x) (two? x && <x = 'blob ? (blobs (x 1)) x)
       (form f) (two? f && <f = 'raw ? ['raw (map item (f 1))] f)
       (<tu . (map form (tu 1)) . >>tu))
   (wasm-tu-read text)
    (: h (text @ ("wo1 " + _) (wo-head text) ())
       r (sound (two? h ? (snip text <>h (<>h + <<h)) text))
       (? !(two? r && two? <r) () (two? h) (wo-fill <r (wo-blobs text >(<h) (<>h + <<h))) <r))
   ;; opts: 'imports (name ..) the functions the environment supplies, or 'any; 'exports (name ..) | 'all,
   ;; and under a list 'exports? (name ..), exported where defined; a list drops what it cannot reach;
   ;; 'offers (name ..), exported where the drop kept it, and no root;
   ;; 'stack bytes; 'base addr; 'marker the drop's marker, reach unless a law hands another: the
   ;; laws' door. an input is a tu, or its text -- read here, so the link holds
   ;; one copy of the program
   (wasm-link tus0 opts)
    (: ntu #tus0
       ;; 1. per object: every tu-local label wears the tu's number, so two statics never meet,
       ;;    and the text streams split into functions at once. a part: [fns names gnames weaks
       ;;    dforms nforms iforms xsecs bforms rforms aliases]
       parts (map (i \ (: tu (tus0 i @ t (string? t ? (wasm-tu-read t) t))
                          _ (two? tu || scare 'wasm-object i)
                          glob ({} @ t (map (s \ pin t (nom s) 1) (tu 2 + tu 3), t))
                          labs (w-labels (w-tu-streams tu))
                          r {}
                          _ (map (l \ (peep glob l 0 ? 0 (pin r l (nom (show l + "." + show i))))) (keys labs))
                          (rn forms) (map (f \ (w-symap f r)) forms)
                          ;; every label of a text stream that is a function symbol opens one (the
                          ;; rest are the function's own); a static wears its tu
                          fs ({} @ t (map (s \ pin t (peep r (nom s) (nom s)) 1) (tu 2 + tu 6),
                                      map (x \ (map (f \ (two? f && <f = 'label ? (pin t (f 1) 1) 0)) (x 1))) (tu 10),
                                      t))
                          sp ((w-split (rn (tu 0)) fs) . map (x \ (w-split (rn (x 1)) fs)) (tu 10))
                          [(catmap cap sp) (tu 2) (tu 3) (tu 11)
                           (rn (tu 1)) (rn (tu 4)) (rn (tu 5)) (map (x \ [(x 0) (rn (x 1)) (x 2)]) (tu 7))
                           (rn (tu 8)) (rn (tu 9))
                           (catmap (s \ (map (k \ [k (>s k)]) (keys >s))) sp)]))
                   ^ntu)
       ;; 2. weak against strong: a weak definition with a strong twin elsewhere keeps its
       ;;    body under a private name; two weak ones, the first stands. a function is renamed
       ;;    at its head, a data label in its stream
       strong ({} @ t (map (p \ (map (s \ (elem s (p 3) ? 0 (pin t (nom s) 1))) (p 1 + p 2))) parts, t))
       wkseen {}
       ren2 (map (i \ (: p (parts i) r {}
                          (map (s \ (nom s @ l
                                       (? (nelem s (p 3)) 0
                                          (peep strong l 0) (pin r l (nom (show l + ".wk." + show i)))
                                          (peep wkseen l 0) (pin r l (nom (show l + ".wk." + show i)))
                                          (pin wkseen l 1))))
                               (p 1 + p 2),
                           r)))
                 ^ntu)
       (rd i forms) (map (f \ (two? f && <f = 'label ? (w-symap f (ren2 i)) f)) forms)   ; the definition alone
       (r2 i x) (peep (ren2 i) x x)
       ;; 3. the functions, in tu order and stream order
       fns0 (catmap (i \ (map (fn \ ((r2 i <fn) . >fn)) (parts i 0))) ^ntu)
       als (catmap (i \ (map (a \ [(r2 i (a 0)) (r2 i (a 1))]) (parts i 10))) ^ntu)   ; (alias . name) pairs
       (dl k) (map (i \ (rd i (parts i k))) ^ntu)                 ; one data lane across the tus
       d1 (dl 4)  d4 (dl 5)  d5 (dl 6)  d8 (dl 8)  d9 (dl 9)
       d7 (map (i \ (map (x \ [(x 0) (rd i (x 1)) (x 2)]) (parts i 7))) ^ntu)
       ;; 3b. the drop: under a named export list a function is laid only if the exports or the
       ;;     data reach it -- by a call or a jump, by its address taken in code (la, a pool
       ;;     word), or by a pointer in a data lane. data stays whole, so whatever it names is a
       ;;     root. a name is its function's: an alias its target's, a label inside one the one
       ;;     it is in. 'all lays every function
       want (peep opts 'exports 'all)
       fns (want = 'all ? fns0
              (: own {}
                 _ (map (fn \ (map (l \ pin own l <fn) (keys (w-labels <>fn)))) fns0)
                 _ (map (a \ pin own (a 0) (peep own (a 1) (a 1))) (als + als))
                 (of x) (peep own x x)
                 units (map (fn \ (<fn . map of (keys (w-refs <>fn {})))) fns0)
                 dref ({} @ t (map (d \ (w-refs d t)) (d1 + d4 + d5 + d8 + d9 + catmap (xs \ map (x \ x 1) xs) d7), t))
                 roots (map of (map nom (want + peep opts 'exports? ()) + keys dref))
                 (reach-keep fns0 ((peep opts 'marker reach) units roots))))
       ;; 4. the data, section-major across the tus: rodata, data, love_nifs, .love.image, then
       ;;    the named sections grouped by name, then every bss. a lane the ELF linker brackets
       ;;    (love_nifs, love_rela, every named section) gets its __start_/__stop_ pair here.
       syms {}
       base (peep opts 'base 4096)
       (lay st forms) (w-lay-data forms (aup <st 16) syms (st 1) @ r [<r (r 1)])
       (lane st forms) (foldl lay st forms)
       ;; a bracketed lane is read as an array of one struct, so its tus butt, with no 16-align
       ;; between them; an explicit aligned(N) still lands, as its own form
       (snug st forms) (w-lay-data forms <st syms (st 1) @ r [<r (r 1)])
       (bracket nm st forms)
        (: a (aup <st 16) r (foldl snug [a (st 1)] forms)
           (pin syms (nom ("__start_" + nm)) ['data a],
            pin syms (nom ("__stop_" + nm)) ['data <r],
            r))
       xnames (: (go l acc) (atom? l ? (rev acc) (go >l (elem <l acc ? acc (<l . acc))))
                 (go (catmap (x \ map cap x) d7) ()))
       st1 (lane [base ()] d9)
       st2 (lane st1 d1)
       st3 (bracket "love_nifs" st2 d4)
       st4 (bracket "love_rela" st3 ())
       st5 (lane st4 d5)
       st6 (foldl (\ st nm (bracket nm st (catmap (xs \ catmap (x \ <x @ ^nm [(x 1)]) xs) d7)))
                  st5 xnames)
       dend <st6
       _ (pin syms '__data_start__ ['data base]) _ (pin syms '__data_load__ ['data base])
       _ (pin syms '__data_end__ ['data dend])
       st7 (lane [(aup dend 16) (st6 1)] d8)
       bend <st7
       _ (pin syms '__bss_start__ ['data (aup dend 16)]) _ (pin syms '__bss_end__ ['data bend])
       _ (pin syms '__load_size__ ['data (bend - base)])
       items (rev (st7 1))
       ;; 5. the index space: the imports the program names, then the functions. what is
       ;;    defined: every function's name and its own labels, every data label
       dlanes (d1 + d4 + d5 + d8 + d9 + catmap (xs \ map (x \ x 1) xs) d7)
       defd ({} @ t (map (fn \ (pin t <fn 1, w-labels-into t <>fn)) fns,
                     map (a \ pin t <a 1) als,
                     map (w-labels-into t) dlanes,
                     t))
       refs (keys ({} @ t (map (fn \ (w-refs <>fn t)) fns, map (d \ (w-refs d t)) dlanes, t)))
       owed0 (filter (x \ !(peep defd x 0) && atom? (syms x)) refs)   ; a bracket is the link's
       ;; a name the drop took while what it kept still names it is the drop's own error, never a null
       def0 ({} @ t (want = 'all ? 0 (map (fn \ (pin t <fn 1, w-labels-into t <>fn)) fns0), t))
       lost (filter (x \ peep def0 x 0) owed0)
       _ (two? lost ? (scare 'wasm-dropped lost) 0)
       ;; a weak reference nothing defines is null, as at a static link; the rest are imports
       wkall (foldl (\ a p (map (s \ pin a (nom s) 1) (p 3), a)) {} parts)
       _ (pin wkall 'main 1)                            ; a module with its own exports has no main
       _ (map (x \ (peep wkall x 0 ? (pin syms x '(null)) 0)) owed0)
       owed (filter (x \ !(peep wkall x 0)) owed0)
       allowed (opts 'imports = 'any ? owed (map nom (opts 'imports)))     ; 'any: whatever is owed
       bad (filter (x \ (nelem x allowed)) owed)
       _ (two? bad ? (scare 'wasm-undefined bad) 0)
       imps (filter (x \ (elem x owed)) allowed)
       ni #imps
       _ (map (i \ pin syms (imps i) ['fn i]) ^ni)
       _ (map (i \ pin syms (fns i 0) ['fn (i + ni)]) (jot #fns))
       _ (map (a \ (pin syms (a 0) (syms (a 1)))) (als + als))   ; twice: an alias of an alias
       ;; 6. the data image, its pointers resolved. symidx is the module's own numbering (a
       ;; funcidx, what the export section wants); symval is the ADDRESS a data word holds,
       ;; which for a function is w-fnaddr's -- the same word w-la lays for it.
       (symidx x) (peep syms x () @ e (atom? e ? (scare 'wasm-unresolved x) (e 1)))
       (symval x) (peep syms x () @ e
                     (? (atom? e) (scare 'wasm-unresolved x)
                        (<e = 'fn) (w-fnaddr (e 1))
                        (e 1)))
       dsize (dend - base)
       img (cask dsize)
       _ (map (it \ (? (two? >it)                             ; (addr sym aux): an abs64 pointer
                        (: v (symval (it 1) + it 2) a (<it - base)
                           (map (j \ pin img (a + j) ((v // 256 ** j) % 256)) ^8))
                        ; a run goes in whole; pour clamps to the image either side, so bss stays zero
                        (string? >it) (pour img (<it - base) >it 0 #>it)
                        (<it < dend ? (pin img (<it - base) >it) 0)))
              items)
       ;; 7. the stack above the data, sp at its top; the memory holds it all
       stack (peep opts 'stack 4194304)
       sp0 (aup bend 16 + stack)
       pages ((sp0 + 65535) // 65536 + 1)
       exports (: e (peep opts 'exports 'all)
                  seen {}                                 ; a weak twin names the same export once
                  (ff s) (seen s @ () (pin seen s 1, two? (syms (nom s))))
                  ; a named list: each must stand; an 'exports? name rides only where defined
                  (e = 'all ? (catmap (p \ filter ff (p 1)) parts)
                     (map (s \ pin seen s 1) e, e + filter ff (peep opts 'exports? () + peep opts 'offers ()))))
       _ (pin w-st 'tag (two? (syms '__love_wthrow)))
       _ (pin w-st 'm32 (peep opts 'mem32 0))
       ;; 8. the shapes. under its label a function wears gen.l's (sig ni nf ri rf): the argument
       ;; registers it reads, the answers it leaves. one with none, or whose address code or data
       ;; takes, keeps the whole sixteen and four, a callr's type. a tail call is a return_call,
       ;; whose answers are the caller's own: functions a jmp joins share the wider answers, and
       ;; one with a jmpr leaves all four. MOON_ABLATE=wsig reads no sig
       nfn #fns
       (sig? fm) (two? fm && two? <fm && <(<fm) = 'sig)
       nosig (w-abl? 'wsig)
       (fnix x) (peep syms x () @ e (two? e && <e = 'fn ? (e 1) -1))
       tk {} jr {} sg0 {}
       (take x) (fnix x @ j (0 <= j ? (pin tk j 1) 0))
       (scan i a f)
        (!(two? f) ? a
           (<f @ ('la || 'lar) (take (f 2), a)
                 'lapool (take (f 1), a)
                 'raw (two? (f 1) ? (map (x \ (two? x && <x = 'fix ? (take (x 3)) 0)) (f 1), a) a)
                 ('jmp || 'jmp8) (fnix (f 1) @ j (0 <= j ? ((i . j) . a) a))
                 'jmpr (pin jr i 1, a)
                 a))
       el >(foldl (a \ f \ (: i (ni + <a) fm (f 1)
                            hd (sig? fm)
                            _ (hd && !nosig ? (pin sg0 i >(<fm)) 0)
                            ((<a + 1) . foldl (scan i) >a (hd ? >fm fm))))
                  '(0) fns)
       _ (map take (keys ({} @ t (map (d \ (w-refs d t)) dlanes, t))))
       rs {}
       _ (map (i \ (pin rs i (two? (sg0 i) && !(tk i) && !(jr i) ? (sg0 i 2 + 4 * sg0 i 3) 10))) ^(ni + nfn))
       (wide a b) (max (a % 4) (b % 4) + 4 * max (a // 4) (b // 4))
       (rfix _) (foldl (ch \ e \ (: a (rs <e) b (rs >e) j (wide a b)
                                   (a = j && b = j ? ch (pin rs <e j, pin rs >e j, 1))))
                       0 el ? (rfix 0) 0)
       _ (rfix 0)
       sg {}
       _ (map (i \ (two? (sg0 i) && !(tk i) ? (pin sg i [(sg0 i 0) (sg0 i 1) (rs i % 4) (rs i // 4)]) 0)) ^(ni + nfn))
       _ (pin w-st 'sg sg)
       ;; one type a shape, in the functions' order
       (tykey s) (s 0 + 9 * s 1 + 81 * s 2 + 243 * s 3)
       tyix {}
       tys (rev (foldl (a \ k \ (sg (ni + k) @ s
                                  (!(two? s) || 0 < peep tyix (tykey s) 0 ? a
                                     (pin tyix (tykey s) (2 + #a), s . a))))
                       () ^nfn))
       (tyof i) (sg i @ s (two? s ? (tyix (tykey s)) 0))
       ;; each function lowered and encoded as it comes, a body a string from here on
       funcs (rev >(foldl (a \ f \ (: i (ni + <a) fm (f 1)
                                     _ (pin w-st 'me (sg i))
                                     ((<a + 1) . (wasm-fn (sig? fm ? >fm fm) 'uni syms @ r [(tyof i) (wentry <r >r)]) . >a)))
                          '(0) fns))
       _ (pins w-st 'me () 'sg {})
       ;; the face stays the whole sixteen and four, what a host calls and a process lays in the
       ;; table: an export of a narrower function names a wrapper that hands on what it reads
       ;; and fills the answers out
       th {}
       wraps (rev (foldl (a \ x \ (: i (symidx (nom x)) s (sg i)
                                    (!(two? s) || 0 < peep th i 0 ? a
                                       (: c (s 2) d (s 3)
                                          (pin th i (ni + nfn + #a),
                                           [0 (wentry ()
                                                (map (j \ ['local.get j]) ^<s + map (j \ ['local.get (j + 8)]) ^<>s
                                                 + [['call i]]
                                                 + (c < 2 && 0 < d ? (map (j \ ['local.set (j + 8)]) (rev ^d)
                                                                      + map (j \ ['local.get j]) (filter (j \ c <= j) '(0 1))
                                                                      + '((local.get 8) (local.get 9)))
                                                      (map (j \ ['local.get j]) (filter (j \ c <= j) '(0 1))
                                                       + map (j \ ['local.get (j + 8)]) (filter (j \ d <= j) '(0 1))))))]
                                           . a)))))
                         () exports))
       (face x) (symidx (nom x) @ i (peep th i i))
       {'types ('(((i64 i64 i64 i64 i64 i64 i64 i64 f64 f64 f64 f64 f64 f64 f64 f64) (i64 i64 f64 f64)) ((i64) ()))
                + map (s \ [(map (_ \ 'i64) ^<s + map (_ \ 'f64) ^<>s) (map (_ \ 'i64) ^(s 2) + map (_ \ 'f64) ^(s 3))]) tys)
        'tags (peep w-st 'tag 0 ? '(1))
        'imports (map (x \ ["env" (show x) '(func 0)]) imps)
        'funcs (funcs + wraps)
        'table (ni + nfn) 'elem ^(ni + nfn)
        'memory [pages] 'mem64 (peep opts 'mem32 0 ? 0 1)
        'globals [['i64 1 [['i64.const sp0]]] ['i64 1 [['i64.const 1]]]]
        ; the table too, which a process re-aims at its own doors (proc.mjs)
        'exports (map (s \ [s 'func (face s)]) exports + '(("mem" memory 0) ("table" table 0)))
        'data [(base . string img)]
        'names (map (i \ [i (show (imps i))]) ^ni + map (i \ [(i + ni) (show (fns i 0))]) (jot #fns))
        'start -1}))
) ; module 'holo
