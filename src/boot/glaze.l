; glaze -- ev but faster: a closure compiled to native code and installed as a transparent
; applicable value, =/show identical to its source. it deopts to the interpreter on overflow,
; so native is never wrong, only faster.
;
; laid in bake order with holo's holo/x64/a64 trailing, since the glaze folds `assemble`:
;   (module 'glaze  emit   the native emitter
;                   auto)  ev's source recognizer, which reads emit's names bare
;   hook   the ala creation hook -- leaks natjit/fires/fired?/bake, so outside the module
;   walk   prel's list walkers re-declared through the glazed compiler
;
; the decline law: cggir's dispatch ends in a silent (), so an operand it cannot emit leaves
; the accumulator as it was. a recognizer admitting one shape too many answers a plausible
; number, forever.
;
; the boundary: a value crosses in as its raw tagged word and the result is re-tagged.
; nothing allocates or holds a heap pointer inside, which keeps it GC-safe. `nat` installs
; [code code interp lvm_ret 0], value[1] the deopt fallback, in a W^X arena.
;
; a glaze wins only when it owns the loop: a native called from an interpreted loop pays a
; call boundary heavier than interpreting a small body.

(borrow 'holo)
(module 'glaze
; emit -- neutral holo IR, assembled per target, roles named through `greg`. putfix is
; `adds A A A` then `or A A 1`: the overflow flag is the 62-bit fixnum gate.

; nif/nifx leave the book on boot; a body-less `:` rebinds the outer ones rather than letrec-ing
(: nif nif  nifx nifx)
(: gkn {})   ; the group lane's chain facts: a global, since a sibling-captured value-local misses in the hatched ev

(: ; body-less, so it leaks into the module's book: the concat helper is `bcat`, never `holo`.
   ; glazeasm takes the hook's assembler pins at install; unpinned, the module's own serves
   glazeasm {}
   ; a target, one row per isa. g/ip/hp/sp are the C args, and those and every other role are
   ; caller-saved, since a blob enters and leaves by jmp. loop: a counted fold's N/counter/acc.
   ; args/ovf: the group lane's callee-saved bank, each H saving its own. slot: the push/pop unit.
   ; link: the return address is a register an H saves. kept: the first callee-saved grid counter,
   ; by encoding. packed: 2-wide doubles with a lane mask. word: a vm word's bytes, the unit of
   ; every frame slot and cell field the lanes address. group: the group lane runs here. float: the
   ; float lanes run here, their gem a double. save: the C convention leaves too few free registers,
   ; so a blob saves what it uses (tsave)
   ; 'keep: the callee-saved registers moon's allocator would take, which glaze2's frame holds back
   ; 'pool: the registers glaze2's own allocator hands out, moon's file less 'keep
   ; 'near: a short branch's reach in bytes, where the target has one
   targets {'x64  {'g 'r6 'ip 'r5 'hp 'r2 'sp 'r1 'acc 'r0 'tmp 'r7 'anchor 'r8 'scratch 'r10
                   'loop '(r8 r9 r10) 'args '(r3 r12 r13 r14) 'ovf 'r11 'slot 8 'link 0 'kept 12 'packed 1 'word 8 'group 1 'float 1
                   'keep '(r3 r11 r12 r13 r14) 'pool '(r0 r1 r2 r5 r6 r7 r8 r9 r10) 'near 127}
            'a64  {'g 'r0 'ip 'r1 'hp 'r2 'sp 'r3 'acc 'r4 'tmp 'r5 'anchor 'r9 'scratch 'r10
                   'loop '(r6 r7 r8) 'args '(r19 r20 r21 r22) 'ovf 'r23 'slot 16 'link 1 'kept 16 'packed 0 'word 8 'group 1 'float 1
                   'keep '(r19 r20 r21 r22 r23 r24 r25 r26 r27 r28) 'pool '(r0 r1 r2 r3 r5 r6 r7 r8 r9 r10 r11 r12 r13 r14)}
            'rv64 {'g 'r0 'ip 'r1 'hp 'r2 'sp 'r3 'acc 'r4 'tmp 'r5 'anchor 'r9 'scratch 'r10
                   'loop '(r6 r7 r8) 'args '(r19 r20 r21 r22) 'ovf 'r23 'slot 16 'link 1 'kept 14 'packed 0 'word 8 'group 1 'float 1
                   'keep '(r13 r14 r15 r19 r20 r21 r22 r23 r24 r25 r26) 'pool '(r0 r1 r2 r3 r5 r6 r7 r8 r9 r10 r11)}
            't32  {'g 'r0 'ip 'r1 'hp 'r2 'sp 'r3 'acc 'r4 'tmp 'r5 'anchor 'r9 'scratch 'r10
                   'loop '(r6 r7 r8) 'args () 'ovf () 'slot 4 'link 1 'kept 4 'packed 0 'word 4 'group 0 'float 0 'save 1 'keep ()
                   'pool '(r0 r1 r2 r3 r5 r6 r7 r8 r9 r10)}}
   letc (cite 'guts 'letc)                 ; (letc rows . binds): the hook's twin carries it where a surface is missing
   threadir (cite 'guts 'threadir)
   leafops '(+ - * // % & | ^ < <= > >= =)   ; the ops the integer lanes emit
   (le8 n) (: u (n < 0 ? (n + 18446744073709551616) n)                        ; & is broken on a bignum >= 2^63,
              (map (i \ u // i 256 % 256) ^8))   ; so //% splits n into 8 LE bytes
   (le4 n) (map (i \ (n >> 8 * i) & 255) ^4)  ; offsets < 2^31, so & is safe
   (emit l) (cask l)
   (jit lam) (jitir lam 'x64)            ; (jit '(\ x E)): an arity-1 arith leaf
   (argix e ps i) (atom? ps ? 0 (e = <ps) i (argix e >ps (i + 1)))
   (jitn lam) (jitnir lam 'x64)          ; (jitn '(\ p0 .. E)): arity>=2 (natn curries to saturation)
   (jit2 lam) (jitn lam)
   (gfind p l) (atom? l ? () (p <l) <l (gfind p >l))
   ; a blob names no address of the binary: sentinels and drives are reached through g
   (reach tgt r k) ['ld r (greg tgt 'g) (reach-offset 0 + wd tgt * k)]
   ; the countdown: g's fair takes one per native loop step or call (fairck), or 64 at every 64th step
   ; of a loop counting by one (fairbit, off the counter's bits); at 0 it refills, g's ticks counts it, and
   ; at every 16th tick, a slice near the interpreter's, GfAsk takes the lane's yield yl, which falls
   ; through. r s scratch; fair rides past reach, the flags word right before it (love.h asserts both)
   nreach 16                                                          ; 0 chain 1 str 2 map 3 nom 4 mint 5 gem 6 cask 7 drive 8 resume 9 cur 10 unc 11 gap 12 fair 13 setcup 14 park 15 tally
   (fairo tgt) (reach-offset 0 + nreach * wd tgt)
   (fairtk tgt r s o ok yl) (: G (greg tgt 'g) W (wd tgt)
                             ([['li r 64] ['st G o r] ['ld r G (o + W)] ['add r r 1] ['st G (o + W) r] ['test r 15] ['br 'ne ok]
                               ['ld r G (reach-offset 0 - 8)] ['test r 1] ['br 'eq ok]] + yl + [['label ok]]))
   (fairck tgt r s yl) (: o (fairo tgt) ok (mint 0) ([['decm (greg tgt 'g) o] ['br 'gt ok]] + fairtk tgt r s o ok yl))
   (fairbit tgt cv r s yl) (: G (greg tgt 'g) o (fairo tgt) ok (mint 0)
                            ([['test cv 63] ['br 'ne ok] ['ld r G o] ['sub r r 64] ['st G o r] ['cmp r 0] ['br 'gt ok]] + fairtk tgt r s o ok yl))
   ; a loop lane's yield: the raw registers rs ride the VM stack as tagged halves under the resume
   ; frame [x, charm 0, bb], Ip (the own cell, arity 1) as itself, so a collection meanwhile moves
   ; nothing it holds. no room, no yield this time
   (lyield tgt rs) (: A (greg tgt 'acc) T (greg tgt 'tmp) S (greg tgt 'sp) IP (greg tgt 'ip) HP (greg tgt 'hp)
                      W (wd tgt) n #rs m (2 * n + 4) bb (mint 0) sk (mint 0)
                      (hi j) (0 - W * (2 * j + 3))
                      ([['lea T HP (W * (m + 8))] ['cmp S T] ['br 'below sk] ['st S (0 - W) IP]]
                       + catmap (j \ [['mov A (rs j)] ['sar A 32] ['leax A A A 1 1] ['st S (hi j) A]
                                      ['mov A (rs j)] ['shl A 32] ['shr A 31] ['or A A 1] ['st S (hi j + W) A]]) ^n
                       + [['li A 1] ['st S (0 - W * m) A] ['st S (0 - W * (m - 1)) A] ['lar A bb] ['st S (0 - W * (m - 2)) A]
                          (reach tgt IP 12) ['sub S S (W * m)] ['ld T IP 0] ['jmpr T]
                          ['label bb] ['add S S (W * (m - 2))] ['ld IP S (0 - W)]]
                       + catmap (j \ [['ld (rs j) S (hi j)] ['sar (rs j) 1] ['shl (rs j) 32]
                                      ['ld A S (hi j + W)] ['shr A 1] ['or (rs j) (rs j) A]]) ^n
                       + [['label sk]]))
   mapmix 0x9e3779b97f4a7c15                                       ; must match the C map hash multiplier
   (hasm tgt ir) (: f (glazeasm 'f) ((lit? f ? f (cite 'holo 'assemble)) tgt (tsave tgt ir)))
   ; a blob is entered at its start and at the resume labels lar takes, and leaves by jmpr. where the
   ; target saves, r4..r11 that the ir names are pushed at each way in and popped before each way out,
   ; an even count for the stack's 8-byte alignment; the jump goes through r12, which no pop touches.
   ; the push at the start sits ahead of its label, so a self tail call's jump back to it saves nothing
   tsaveable '(r4 r5 r6 r7 r8 r9 r10 r11)
   (tsave tgt ir) (targets tgt 'save ? (tsaves ir) ir)
   (tsaves ir)
    (: (names f) (foldl (\ a x (two? x ? (a + x) (x . a))) () >f)
       used (filter (r \ any (f \ elem r (names f)) ir) tsaveable)
       rs (#used % 2 = 0 ? used (used + [(gfind (r \ !(elem r used)) tsaveable)]))
       top (<<ir = 'label ? (last <ir))
       ins (foldl (\ a f (<f = 'lar && last f != top ? (last f . a) a)) () ir)
       (way? f) (<f = 'label && elem (last f) ins)
       (go fs) (fs @ (f . r) (? (way? f) (f . ['pushm rs] . go r)
                                 (<f = 'jmpr) (['mov 'r12 (f 1)] . ['popm rs] . ['jmpr 'r12] . go r)
                                 (f . go r))
                     ())
       (? !rs ir
          (any (f \ elem <f '(jmp br) && elem (last f) ins) ir) (scare 'tsave-jump-in ir)   ; a resume only from outside
          (['pushm rs] . go ir)))
   (asmx ir) (hasm 'x64 ir 'bytes)
   (asmt tgt ir) (hasm tgt ir 'bytes)
   ; ..and as one string, holo's assemble-str: the bytes glaze2's nifx takes as they are
   (asms tgt ir) (: f (glazeasm 's) ((lit? f ? f (cite 'holo 'assemble-str)) tgt (tsave tgt ir) 'bytes))
   ; a tablet's raw len and cap: [lvm_tab back serial len cap], the serial 64 bits on every word
   (tab-len tgt) (wd tgt * (2 + 8 // wd tgt))
   (tab-cap tgt) (wd tgt * (3 + 8 // wd tgt))
   ; the map probe: map in r0, tagged key in r10, ends branched to hit (match) / miss (gap).
   ; holo r7..r10 are x86 r8..r11. r0 stands for the lane's acc: mreg lays it
   (mprobe-ir tgt) (: W (wd tgt)
      [['ld 'r8 'r0 (tab-cap tgt)] '(dec r8) ['ld 'r7 'r0 W]                                ; r8=cap-1 (mask); r7=&slots, the backing
       ['li 'r0 mapmix] '(imul r0 r0 r10) '(rol r0 32) '(and r0 r0 r8) '(mov r9 r0)    ; I = rot(mix*tagkey)&mask -> r9
       '(label loop) '(leax r0 r9 r9 1 0) ['ldx 'r0 'r7 'r0 W 0] '(cmp r0 r10) '(br eq hit)
       '(test r0 1) '(br eq miss) '(inc r9) '(and r9 r9 r8) '(jmp loop)])                 ; gap (even) -> miss
   (mreg A ir) (map (f \ map (x \ (x = 'r0 ? A x)) f) ir)
   (mget-ir tgt A d) (: W (wd tgt) (mreg A (mprobe-ir tgt                            ; miss -> d, or OVF with no d; hit -> slot[I].value, untagged
      + [['label 'miss] (d = () ? '(jmp OVF) ['li 'r0 d]) '(jmp end)
         '(label hit) '(leax r0 r9 r9 1 0) ['ldx 'r0 'r7 'r0 W W] '(test r0 1) '(br eq OVF) '(sar r0 1) '(label end)])))   ; a heap value OVFs
   (asmx-seed ir nm addr) (: t {nm addr} f (glazeasm 'at)
                             (((lit? f ? f (cite 'holo 'assemble-at)) 'x64 ir t) 'bytes))   ; one pre-bound external label nm->addr
   ; the write tails: insert-or-update. a near-full table wants a grow native cannot do, so it
   ; deopts through the caller-seeded label; fixnum keys and values, so no write barrier. R
   ; holds the map, past the probe's registers
   (mput-ir tgt A R) (: W (wd tgt) (mreg A (mprobe-ir tgt + [['label 'miss]
      ['ld 'r0 R (tab-len tgt)] '(cmp r0 r8) '(br ge deopt)                         ; len >= mask -> near-full -> deopt
      '(leax r0 r9 r9 1 0) ['stx 'r7 'r0 W 0 'r10]
      '(pop r8) '(leax r8 r8 r8 1 1) ['stx 'r7 'r0 W W 'r8]
      ['ld 'r0 R (tab-len tgt)] '(inc r0) ['st R (tab-len tgt) 'r0] '(jmp end)      ; len++
      '(label hit) '(leax r0 r9 r9 1 0) '(pop r8) '(leax r8 r8 r8 1 1) ['stx 'r7 'r0 W W 'r8]
      '(label end)])))
   ; the param-kind probes: how the group body uses P picks the entry guard mkouterir lays for its slot
   (hasl e) (two? e ? (<e = '. || foldl (a \ x \ a || hasl x) 0 >e) 0)   ; a cons -> the group is value-typed
   (suse? e P) (? (atom? e) 0  (elem <e '(peep tally pin) && <>e = P) 1  (foldl (a \ x \ a || suse? x P) 0 >e))
   (buse? e P) (? (atom? e) 0  (<e = 'pin && <>e = P) 1  (foldl (a \ x \ a || buse? x P) 0 >e))   ; a cask: the guard wants the buf kind, not str
   (cuse? e P) (? (atom? e) 0  (elem <e '(cap cup ucar two?) && <>e = P) 1  (foldl (a \ x \ a || cuse? x P) 0 >e))   ; a chain: raw, no entry guard, since two? is total
   (puse? e P) (two? e ? (<e = 'peep && <>e = P ? 1 (foldl (a \ x \ a || puse? x P) 0 >e)) 0)
   (tuse? e P) (two? e ? (<e = 'tally && <>e = P ? 1 (foldl (a \ x \ a || tuse? x P) 0 >e)) 0)
   (ause? e P) (two? e ? (<e = P && 2 = #e ? 1 (foldl (a \ x \ a || ause? x P) 0 >e)) 0)   ; (P k): a map applied
   ; a point key, (P = <..) or (<.. = P): raw word identity guarded nom|mint, since a charm
   ; could bridge (2 = 2.0)
   (nuse? e P)
    (? (atom? e) 0
       (e @- 0 ('= x1 y1) (x1 = P && two? y1 && elem <y1 '(cap cup)
                        || y1 = P && two? x1 && elem <x1 '(cap cup)))
        1
       (foldl (a \ x \ a || nuse? x P) 0 >e))
   ; param-kind inference: a param has a kind if its body uses it so (use) or it is passed to a sibling's
   ; param of that kind, to a fixpoint over the (name . mask) map; masks only grow, so monofix converges
   (dedup l) (atom? l ? () (elem <l >l) (dedup >l) (<l . dedup >l))
   (gsm nm smap) (atom? smap ? () (nm = <<smap) ><smap (gsm nm >smap))
   (fnkm use fp body smap)
    (dedup ((: (walk e acc)
              (two? e ?
                (: gm (gsm <e smap)
                   a2 (atom? gm ? acc (foldl (\ ac j (: arg (>e j) (elem arg fp ? (posof arg fp 0 . ac) ac))) acc gm))   ; a kinded arg that is our param -> our kinded param
                   (foldl (\ ac x (walk x ac)) a2 >e))
                acc))
              body (filter (k \ use body (fp k)) (rangeL 0 #fp))))                        ; seeded with the direct uses
   (sm-size smap) (foldl (a \ e \ a + #>e) 0 smap)                                          ; the ascending measure
   (kfix use info) (monofix (map (f \ <f . filter (j \ use (f 2) (f 1 j)) (rangeL 0 (f 3))) info)
                            (st \ map (f \ <f . fnkm use (f 1) (f 2) st) info) sm-size)
   ; the counted fold loop: acc = fold of body(cv) over cv while (cmp cv N), N the tagged Sp[0]
   (foldinit op)  (op = '* ? 1 0)
   (loopregs tgt) (targets tgt 'loop)
   ; putfix acc, then Continue (Ip += 16 ; jmp [Ip])
   (loopepi tgt) (: A (greg tgt 'acc) S (greg tgt 'sp) IP (greg tgt 'ip) T (greg tgt 'tmp) W (wd tgt)
      ([['adds A A A]] + ldeopt tgt 0 + [['or A A 1] ['st S 0 A] ['add IP IP (2 * W)] ['ld T IP 0] ['jmpr T]]))
   (exitcc cmp) (cmp @ '< 'ge  '<= 'gt  '> 'le  '>= 'lt  '= 'ne  ())   ; exit on the inverse of the continue-comparison
   (loopcode body cv op cmp tgt)
    (: rs (loopregs tgt) N (rs 0) CV (rs 1) ACC (rs 2) A (greg tgt 'acc) S (greg tgt 'sp)
       bodyir (cgvir tgt (\ e d (e = cv && [['mov A CV]])) body 0)      ; body -> A; the counter is read from cv
       accir  (op @ '+ ([['adds ACC ACC A]] + ldeopt tgt 0)
                    '* (: dl (mint 0) ok (mint 0)                                                ; mulo sets no a64 flag, so it branches
                        ([['mulo ACC ACC A (greg tgt 'scratch) dl] ['jmp ok] ['label dl]] + deoptbody tgt 0 + [['label ok]])))
       pre  ([['ld N S 0] ['test N 1]] + zdeopt tgt 0 + [['sar N 1] ['li CV 0] ['li ACC (foldinit op)]])   ; N a fixnum, else the twin from entry
       (asmt tgt (pre + ['(label top) ['cmp CV N] ['br (exitcc cmp) 'end]]
              + bodyir + accir + [['inc CV]] + fairbit tgt CV (greg tgt 'tmp) A (lyield tgt [N CV ACC]) + ['(jmp top) '(label end) ['mov A ACC]] + loopepi tgt)))
   ; (\ n (sum_{i<n} body(i))) as a native counted loop, an x86 self-test helper
   (jitsum body)
    (: src ['\ 'n [[': ['go 'i 'a] ['? ['< 'i 'n] ['go ['+ 'i 1] ['+ 'a body]] 'a]] 0 0]]
       (nif (emit (loopcode body 'i '+ '< 'x64)) (ev src) 1))
   ; --- the stackless call-out drive ---
   ; a counted loop over (clos i) with no C frame: the blob lays the frame on Sp, tail-jumps into
   ; callout_drive, and resumes at bb -- laid by `lar`, since la's adrp mis-pages a mmap blob.
   ; the six reserved Sp slots R[0..5] are a GC root; a gate deopts into the plain twin at value[1]
   ; with Sp restored to entry, dropping the partial sa. offsets are VM words on both targets
   ; coacc/coend fold the result (tagged at Sp[0], Sp = R-8) into sa @ Sp[8]: `+` keeps sa tagged
   ; and adds the even 2r, `*` keeps it raw and retags in coend; both deopt to codeopt at Sp = R-8
   (coacc tgt op) (: A (greg tgt 'acc) SP (greg tgt 'sp) T (greg tgt 'tmp) SC (greg tgt 'scratch) W (wd tgt)
      (op = '* ? [['sar A 1] ['ld T SP W] ['mulo T T A SC 'codeopt] ['st SP W T]]
         [['sub A A 1] ['ld T SP W] ['adds T T A] ['br 'vc 'sok] ['jmp 'codeopt] ['label 'sok] ['st SP W T]]))
   (coend tgt op) (: A (greg tgt 'acc) SP (greg tgt 'sp) W (wd tgt)
      (op = '* ? [['ld A SP 0] ['adds A A A] ['br 'vc 'etag] ['sub SP SP W] ['jmp 'codeopt0] ['label 'etag] ['or A A 1]]  ; overflow -> the rest at Sp = R-8
         [['ld A SP 0]]))
   ; caargir: a computed arg over the counter -> acc raw. exprp admits only the counter as a name,
   ; so a nom loads unguarded; nesting rides the machine stack, so coff is constant across sub-exprs
   (caargir tgt e coff)
    (: A (greg tgt 'acc) S (greg tgt 'sp) T (greg tgt 'tmp)
       (bin a b fin) (caargir tgt a coff + [['push A]] + caargir tgt b coff + fin)
       (? (nom? e) [['ld A S coff]]
          (whole? e) [['li A e]]
          (e @ ('? _ _ _) (qrun e (q \ y \ el \ en \ [(caargir tgt q coff) [['cmp A 0] ['br 'le el]] (caargir tgt y coff) [['jmp en] ['label el]]])
                                 (x \ caargir tgt x coff))
               (op a b) (? (elem op '(+ - *))       (bin a b ([['pop T]] + arithir tgt op))
                           (elem op '(// %) && divc? b) (caargir tgt a coff + [['mov T A]] + divk tgt op b)
                           (elem op '(// %))        (bin a b ([['test A A] '(br eq deopt) ['pop T]] + divir tgt op))
                           (elem op '(& | ^))       (bin a b [['pop T] [(bitop op) A A T]])
                           (elem op '(< <= > >= =)) (bin a b [['pop T] ['cmp T A] ['set (ccof op) A]])
                           ())
               ())))
   ; caarg: F[0] = Sp[-32] = tag(ARG(counter)); a bare counter tags unguarded (a loop index is a fixnum)
   (caarg tgt arg) (: A (greg tgt 'acc) SP (greg tgt 'sp) T (greg tgt 'tmp) AN (greg tgt 'anchor) W (wd tgt)
      (nom? arg ? [['ld T SP W] ['leax T T T 1 1] ['st SP (-4 * W) T]]
         ([['lea AN 'sp 0]]                                                                                     ; anchor the machine sp for the arg-expr deopt unwind
          + caargir tgt arg W
          + [['adds A A A] ['br 'vs 'deopt] ['or A A 1] ['st SP (-4 * W) A]])))
   ; caargdeopt: unwind the machine sp to the anchor, Sp R -> R-8, fall into codeopt; computed args only
   (caargdeopt tgt) (: SP (greg tgt 'sp) AN (greg tgt 'anchor) W (wd tgt)
      ['(label deopt) ['lea 'sp AN 0] ['sub SP SP W] ['jmp 'codeopt0]])
   ; codeopt: the rest in the interpreter from where the loop stands, so no call runs twice. the
   ; reserved slots become its args in place, [hi i k f lo r] under the entry frame: the sum split
   ; at 16 bits, which fit a fixnum at every word size, the counter, k = 1 when r, a call's answer,
   ; is pending (codeopt), 0 when not (codeopt0). Sp = R-8 on either, R[5] the rest, a cur entered
   ; at its body. codeoptr, at Sp = R with none pending, writes nothing below R: the loop's top
   ; takes it short of room for a call frame
   (corestir tgt op) (: A (greg tgt 'acc) IP (greg tgt 'ip) SP (greg tgt 'sp) T (greg tgt 'tmp) U (greg tgt 'scratch) W (wd tgt)
      [['label 'codeopt0] ['li T 1] ['st SP 0 T] ['li U 1] ['jmp 'cdo] ['label 'codeopt] ['li U 3] ['label 'cdo]
       ['ld IP SP (6 * W)] ['ld T SP 0] ['st SP (6 * W) T] ['add SP SP W] ['jmp 'cdr]
       ['label 'codeoptr] ['ld IP SP (5 * W)] ['li T 1] ['st SP (5 * W) T] ['li U 1]
       ['label 'cdr] ['st SP (2 * W) U]
       ['ld T SP W] ['leax T T T 1 1] ['st SP W T]
       ['ld A SP 0] (op = '+ ? ['sar A 1] ['mov A A])
       ['mov T A] ['sar T 16] ['leax T T T 1 1] ['st SP 0 T]
       ['shl A (8 * W - 16)] ['shr A (8 * W - 16)] ['leax A A A 1 1] ['st SP (4 * W) A]
       ['lea IP IP (2 * W)] ['ld T IP 0] ['jmpr T]])
   ; the rest's source: the loop over the lambda's own params, started at the slots' state
   (corest lam) (: ps (init >lam)
      ((last >lam) @ [[': [GO I A] ['? [cmp I N] [GO ['+ I 1] [op A [_ ARG]]] A]] _ _]
         (: h (nom 0) i0 (nom 0) k (nom 0) f (nom 0) lo (nom 0) r (nom 0)
            a0 ['+ ['* h 65536] lo]
            (ev (['\ h i0 k f lo r] + ps
                 + [[[': [GO I A] ['? [cmp I N] [GO ['+ I 1] [op A [f ARG]]] A]] ['? k ['+ i0 1] i0] ['? k [op a0 r] a0]]])))
         0))
   (cocmp lam) ((last >lam) @ [[': _ ['? [cmp _ _] _ _]] _ _] cmp '<)
   (calloutir tgt op arg cmp)
    (: A (greg tgt 'acc)  IP (greg tgt 'ip)  SP (greg tgt 'sp)  T (greg tgt 'tmp)  U (greg tgt 'scratch)  W (wd tgt)
       HP (greg tgt 'hp)
       (['(label entry0)                                      ; the resume-offset anchor (lvm_resume jumps base + tagged offset)
          ['lea T HP (W * (5 + 7 + 4))] ['cmp SP T] ['br 'below 'twin0]   ; room: R, the result slot, a call frame and the floor, else the twin
          ['sub SP SP (6 * W)]                                     ; Sp = R
          ['ld U IP (4 * W)] ['ld T U W] ['st SP (3 * W) T]           ; R[3] clos, the extras pair's cap (IP still &value[0])
          ['ld U U (2 * W)] ['st SP (5 * W) U]                     ; R[5] the rest, its cup
          ['li T 1] ['st SP 0 T] ['li T 0] ['st SP W T]   ; R[0] sa = tag(0), tagged so gate 2 checks the fixnum boundary; R[1] SC = 0
          ['lar T 'entry0] ['st SP (4 * W) T]                      ; R[4] the blob base
          ['ld T SP (6 * W)] ['test T 1] ['br 'ne 'ngood] ['sub SP SP W] ['jmp 'codeopt0]   ; a bound not a fixnum: the rest from 0
          ['label 'ngood] ['sar T 1] ['st SP (2 * W) T]]            ; R[2] sn = untag(arg @ R[6])
        + ['(label top)
           ['ld T SP W] ['ld U SP (2 * W)] ['cmp T U] ['br (exitcc cmp) 'end]
           ['lea T HP (W * (5 + 4))] ['cmp SP T] ['br 'below 'codeoptr]]   ; room for the call frame, else the rest from here
        + caarg tgt arg
        + [['ld T SP (3 * W)] ['st SP (-3 * W) T]                      ; F[1] = clos
           ['lar T 'bb] ['ld U SP (4 * W)] ['subs T T U]          ; F[2] = tag(&bb - base): an odd charm, GC-walk-clean
           ['leax T T T 1 1] ['st SP (-2 * W) T]
           ['st SP -W U]                                       ; F[3] = base, out-of-pool so the walk leaves it
           (reach tgt IP 8) ['sub SP SP (4 * W)]         ; Ip = callout_resume
           ['ld T IP 0] ['jmpr T]]                            ; -> lvm_ap -> clos -> lvm_resume -> bb
        + ['(label bb)
           ['ld A SP 0]                                        ; the result, Sp = R-8
           ['test A 1] ['br 'eq 'codeopt]]                    ; gate 1: a non-fixnum result
        + coacc tgt op                                        ; gate 2: overflow
        + [['ld T SP (2 * W)] ['add T T 1] ['st SP (2 * W) T]
           ['add SP SP W] ['jmp 'top]]
        + ['(label end)]
        + coend tgt op
        + [['add SP SP (6 * W)] ['st SP 0 A]
           ['ld IP SP W] ['st SP W A] ['add SP SP W]         ; inline ret0
           ['ld T IP 0] ['jmpr T]]
        + [['label 'twin0] ['ld T IP W] ['mov IP T] ['ld T IP 0] ['jmpr T]]   ; short of room at entry: the twin, value[1], on the entry frame
        + corestir tgt op
        + (nom? arg ? () (caargdeopt tgt))))
   (jitcalloutsum clos) (jitcalloutx clos ['\ 'n 0] '+ 'i 'i 'x64)
   ; the loop a call-out lane lays, as source, for a caller that hands no loop (the self-tests)
   (cosrc op iv arg) (: n (nom 0) go (nom 0) a (nom 0) f (nom 0)
      ['\ n [[': [go iv a] ['? ['< iv n] [go ['+ iv 1] [op a [f arg]]] a]] 0 (foldinit op)]])
   (jitcalloutx clos src op iv arg tgt)
    (: fop (op = '* ? (*) (+))  a0 (foldinit op)                             ; the op as a value: a bare `* +` mid-list mis-factors
       argfn (nom? arg ? 0 (ev ['\ iv arg]))
       twin (nom? arg ? (n \ foldl (\ a i (fop a (clos i))) a0 ^n)
                         (n \ foldl (\ a i (fop a (clos (argfn i)))) a0 ^n))
       lam (charm? (corest src) ? (cosrc op iv arg) src)
       (nifx (emit (asmt tgt (calloutir tgt op arg (cocmp lam)))) twin 1 (clos . corest lam)))   ; clos and the rest ride the extras slot
   ; --- the captured / multi-arg call-out ---
   ; the same sum over (F i), F and N read from the frame at Sp[8*idx]. a is the whole frame size
   ; (cont at Sp[a]), the ret hand-rolled since the call-out clobbers Ip; a>=2, so the twin e is a cur cell
   (calloutframeir tgt Fidx Nidx a op arg cmp)
    (: A (greg tgt 'acc)  IP (greg tgt 'ip)  SP (greg tgt 'sp)  T (greg tgt 'tmp)  U (greg tgt 'scratch)  W (wd tgt)
       HP (greg tgt 'hp)
       (['(label entry0)
          ['ld U SP (W * Fidx)]
          ['ld A SP (W * Nidx)] ['test A 1] ['br 'ne 'ngood]]
        + [['label 'twin0] ['ld T IP W] ['lea IP T (2 * W)] ['ld T IP 0] ['jmpr T]]   ; N not a fixnum, or short of room -> e's body (Sp = E, IP valid)
        + ['(label ngood)
           ['lea T HP (W * (5 + 7 + 4))] ['cmp SP T] ['br 'below 'twin0]   ; room: R, the result slot, a call frame and the floor
           ['sar A 1]
           ['ld T IP (4 * W)]                                  ; T = the rest, the extras slot
           ['sub SP SP (6 * W)]                                     ; Sp = R
           ['st SP (3 * W) U] ['st SP (2 * W) A] ['st SP (5 * W) T]         ; sf = F ; sn = N ; the rest
           ['li T 1] ['st SP 0 T] ['li T 0] ['st SP W T]   ; sa = tag(0) ; SC = 0
           ['lar T 'entry0] ['st SP (4 * W) T]]                     ; the blob base
        + ['(label top)
           ['ld T SP W] ['ld U SP (2 * W)] ['cmp T U] ['br (exitcc cmp) 'end]
           ['lea T HP (W * (5 + 4))] ['cmp SP T] ['br 'below 'codeoptr]]   ; room for the call frame, else the rest from here
        + caarg tgt arg
        + [['ld T SP (3 * W)] ['st SP (-3 * W) T]                      ; F[1] = sf
           ['lar T 'bb] ['ld U SP (4 * W)] ['subs T T U]          ; F[2] = tag(&bb - base)
           ['leax T T T 1 1] ['st SP (-2 * W) T]
           ['st SP -W U]                                       ; F[3] = base
           (reach tgt IP 8) ['sub SP SP (4 * W)]         ; Ip = callout_resume
           ['ld T IP 0] ['jmpr T]]                            ; -> lvm_ap -> F -> lvm_resume -> bb
        + ['(label bb)
           ['ld A SP 0] ['test A 1] ['br 'eq 'codeopt]]
        + coacc tgt op
        + [['ld T SP (2 * W)] ['add T T 1] ['st SP (2 * W) T]
           ['add SP SP W] ['jmp 'top]]
        + ['(label end)]
        + coend tgt op
        + [['add SP SP (6 * W)] ['st SP 0 A]
           ['ld IP SP (W * a)] ['st SP (W * a) A] ['add SP SP (W * a)]   ; hand-rolled lvm_ret(n=a)
           ['ld T IP 0] ['jmpr T]]
        + corestir tgt op
        + (nom? arg ? () (caargdeopt tgt))))
   (njit-calloutframe src Fidx Nidx a e op arg tgt)
    (nifx (emit (asmt tgt (calloutframeir tgt Fidx Nidx a op arg (cocmp src)))) e a (corest src))   ; e the twin, a bound not a fixnum enters it
   ; --- amble: the boring-tier translator ---
   ; a per-op translation of what every other lane declined: values stay tagged, temporaries ride
   ; reserved vm-sp slots (GC roots), never the machine stack; a surprise deopts by restart (asafe)
   amble-nil (:)
   amble-lam (mint 0)                                             ; the inner-lambda site marker: (amble-lam i n v..), entry i of arity n, curried through the imports v..
   (amax a b) (a < b ? b a)
   (adistinct l) (: (go l t) (l @ (a . u) (peep t a 0 ? 0 (go u (pin t a 1))) 1) (go l {}))
   (amentions? x e) (? (aquote? e) 0  (e = x) 1  (two? e) (foldl (\ a y (a || amentions? x y)) 0 e)  0)
   ; the params name distinct slots; a captured sequencing binder may arrive as several _, harmless
   ; while nothing reads _
   (aparams? ps M) (adistinct (filter (p \ p != '_) ps) && (adistinct ps || !(amentions? '_ M)))
   ; a constant rides as the immediate 2e+1, so only a fixnum (charm?): a big would be laid truncated, silently
   (afix? e) (charm? e)
   (aconst? e) (afix? e || e = amble-nil)
   (aop2? op) (elem op '(+ - * // % & | ^ < <= > >= = == .))
   (acmp? op) (elem op '(< <= > >= =))
   (aquote? e) (two? e && (<e = '\) && 2 = #e)            ; the reader's quote: (\ X) at exactly two
   (aqnom? e) (aquote? e && nom? <>e)                          ; a point, so (a = 'sym) is raw identity
   (astr? e) (? (aquote? e) 0  (string? e) 1  (two? e) (foldl (\ a x (a || astr? x)) 0 e)  0)   ; a bare text literal in e
   (aflo? e) (? (aquote? e) (gem? <>e)  (two? e) (foldl (\ a x (a || aflo? x)) 0 e)  0)        ; a float literal in e, once desugared
   (amemq x l) (atom? l ? 0  (x = <l) 1  (amemq x >l))     ; interp's quote answers the source node, so two
   (aposq x l i) (x = <l ? i (aposq x >l (i + 1)))         ; =-equal quote nodes stay distinct slots
   (aq e acc) (? (aquote? e) (amemq e acc ? acc (e . acc))          ; never walk into quoted data
                 (two? e) (foldl (\ ac x (aq x ac)) acc e)
                 acc)
   aopheads '(? : two? cap cup + - * // % & | ^ < <= > >= = == .)
   ; every head the amble reads by name, masked out of all three recognizers when a frame takes it.
   ; list/&&/|| have no arm and ride for the mask alone; ? and : are reader syntax, never names
   aopnames '(two? cap cup + - * // % & | ^ < <= > >= = == . || && tally long? list
              one? nil? atom? != !== peep)
   (ahascall? env go e)                                                  ; any non-op head: the bisect knob's test
    (? (aquote? e) 0
       (two? e) (: op <e
          (nom? op && !(op = go) && !(elem op aopheads) && !(along? e)
           || acomp? op
           || foldl (\ a x (a || ahascall? env go x)) 0 >e))
       0)
   ; aheads: the free call heads of e, the global-callee candidates. go is never one: a non-tail
   ; (go ..) must decline, not resolve a leaked namesake. over-approximate; amble-ok? is the gate
   (acomp? h) (two? h && !(aquote? h))                              ; a computed head: its value is the callee
   (along? e) (<e = 'long? && 3 = #e && whole? <>e && 0 < <>e <= 8)   ; (long? k x), k small: inline, no call
   (aheads env go e acc)
    (? (aquote? e) acc
       (two? e)
        (: op <e                                                    ; a2, not a rebind of acc: a `:` is one scope, so `acc (.. acc ..)`
           a2 (nom? op && !(op = go) && !(elem op env) && !(elem op acc)
               && !(elem op aopheads) && !(along? e) ?
                 (op . acc) acc)                                      ; would read the unpinned local
           (foldl (\ ac x (aheads env go x ac)) a2 (acomp? op ? e >e)))
       acc)
   ; amble-ok?: does e compile? env = visible names, shd = op names this frame may not claim, gn =
   ; resolvable global heads, go/k = the loop name and arity (0 outside), tl = tail position ((go ..) is a jump)
   (amble-ok? env shd gn go k tl e)
    (? (nom? e) (elem e env)                                                      ; a mint too: an inlined callee's let-bound arg
       (aconst? e) 1
       (aquote? e) 1
       (two? e)
        (: op <e  as >e  n #as  oop (elem op shd ? 0 op)      ; a name the frame took is a call
           (? (op = '?) (2 <= n <= 3 && amble-ok? env shd gn go k 0 <as   ; a 2-arm ?'s missing else is amble-nil
                           && amble-ok? env shd gn go k tl <>as
                           && amble-ok? env shd gn go k tl <>>as)
              (op = ':) (!(#e % 2)                                        ; a value let: binders enter env in order, so a forward
                           && ((: (gol l ev)                                       ; read declines rather than reading a stale slot
                                (atom? >l ? (amble-ok? ev shd gn go k tl <l)
                                   (amble-ok? ev shd gn go k 0 <>l
                                    && gol >>l (<l = '_ ? ev (<l . ev)))))
                               as env))
              (elem oop '(two? cap cup)) (n = 1 && amble-ok? env shd gn go k 0 <as)
              (oop && along? e) (amble-ok? env shd gn go k 0 <>as)
              (aop2? oop) (n = 2 && amble-ok? env shd gn go k 0 <as && amble-ok? env shd gn go k 0 <>as)
              (op = amble-lam) (all (v \ elem v env) >>as)                 ; an inner lambda site: its imports are frame reads
              (op = go) (tl && n = k && all (x \ amble-ok? env shd gn go k 0 x) as)
              (nom? op) (0 < n && (elem op env || elem op gn)
                          && all (x \ amble-ok? env shd gn go k 0 x) as)
              (acomp? op) (0 < n && all (x \ amble-ok? env shd gn go k 0 x) e)
              0))
       0)
   ; amble-depth: an upper bound on the spill slots e needs; cx op = the extra curry steps a head
   ; carries (a sibling callee's import count), 0 for any other
   (admax go cx as) (foldl (\ a x (amax a (amble-depth go cx x))) 0 as)
   (amble-depth go cx e)
    (? (atom? e) 0
       (aquote? e) 0
       (: op <e  as >e
          (? (op = '?) (amax (amble-depth go cx <as) (amax (amble-depth go cx <>as) (amble-depth go cx <>>as)))
             (op = ':) (admax go cx as)                             ; lets ride their own slots; parts run sequentially
             (elem op '(two? cap cup)) (amble-depth go cx <as)
             (op = amble-lam) 0                                     ; the site lays its chain straight onto the heap
             (op = '=) (2 + amax (amble-depth go cx <as) (1 + amble-depth go cx <>as))   ; aeq2's slow lane spills the partial + the operand
             (aop2? op) (amax (amble-depth go cx <as) (1 + amble-depth go cx <>as))
             (op = go) (#as + admax go cx as)
             (acomp? op) (amax (amble-depth go cx op) (1 + #as + admax go cx as))   ; the head's spill, then a call's
             (cx op + #as + admax go cx as))))                      ; a call spills a partial per curry step, so an n-arg call reserves n
   ; amble-loop: match the named-let body, both def sugars x both spellings -> (go vars GB inits) | 0
   ;   applied:  ((: (go v..) GB) i..)  |  ((: go (\ v.. GB)) i..)
   ;   trigger:  (: (go v..) GB (go i..))  |  (: go (\ v.. GB) (go i..))
   (amble-let1 S inits)
    (S @ (': D1 D2)
         (? (two? D1 && nom? <D1 && all nom? >D1 && 0 < #>D1)
              [<D1 >D1 D2 inits]
            (nom? D1 && two? D2 && <D2 = '\ && two? >D2 && two? >>D2)
              [D1 (init >D2) (last >D2) inits]
            0)
       0)
   (amble-loop M)
    (? (atom? M) 0
       (two? <M) (amble-let1 <M >M)
       (M @ (': DEF GB trg)
            (: r (amble-let1 [': DEF GB] ())
               (r && two? trg && (<trg = <r) ?              ; the trigger fires the same name; its args are the inits
                  [<r <>r <>>r >trg]                        ; amble-ok? gates them: a (go ..) inside one declines
                  0))
            0))
   ; asub: whole-form substitution, capture-free since the grammar admits no inner binders. renames
   ; a loop var that shadows a param, so inits read the params and the body the renamed vars
   (asub old new e) (? (e = old) new  (aquote? e) e  (two? e) (map (x \ asub old new x) e)  e)
   ; aopv: a macro splices op values as heads, so a value head is named back to its nom,
   ; ==-keyed, unless env-shadowed; a miss falls through to opnom
   aopv [[two? 'two?] [cap 'cap] [cup 'cup] [(.) '.] [(==) '==] [peep 'peep]
           [tally 'tally] [long? 'long?] [(+) '+] [(-) '-] [(*) '*] [(<) '<] [(<=) '<=]
           [(>) '>] [(>=) '>=] [(=) '=] [(//) '//] [(%) '%] [(&) '&] [(|) '|] [(^) '^]]
   ; iop carries a nif as its op word (a charm), which aopv's values never equal: word -> nom
   ; for the globals amble can name, filled at the first ask; the readers are cited before the mop
   aopix {}
   aopnf (cite 'guts 'nifop)  aopgv (cite 'guts 'gv)
   akeep {}                                                               ; bake-calls's name keys, read at the first ask
   (akeepw v i j) (? (i < j) (pin akeep (snip v i j) 1) 0)
   (akeepfill v i j) (? (j = #v) (akeepw v i j)
                        (v j = 32) (: _ (akeepw v i j) (akeepfill v (j + 1) (j + 1)))
                        (akeepfill v i (j + 1)))
   (akeep? k) (: _ (? (peep akeep () 0) 0
                      (: v (aopgv 'bake-calls 0)  _ (pin akeep () 1)
                         (? (string? v) (akeepfill v 0 0) 0)))
                 (peep akeep k 0))
   probebox {}                                                            ; slot 0 set: amble answers 1 where it would compile, and emits nothing
   (aopw x)
    (: _ (#(keys aopix) = 0 ?
            (: nf aopnf gv aopgv
               (each '(pin peep elem max min snip tally long? two? cap cup + - * // % & | ^ < <= > >= = == .
                       rev cat assoc last string charm? nom? tablet? lit? string? gem? atom? nil? abs)
                     (n \ (: v (gv ? (gv n 0) 0) w (nf && v && !(charm? v) ? (nf v) 0)
                             (charm? w && w != 0 ? (pin aopix w n) 0))))))
       (peep aopix x 0))
   (aopn x l) (atom? l ? (: n (opnom x) (? n n (charm? x) (aopw x) 0)) (x = <<l) <><l (aopn x >l))
   ; the words a source lane reads by name, against their values as the glaze loads (filled past the walkers).
   opwords '(+ - * / // % & | ^ << >> < <= > >= = == != !== . ! && || ? tally peep pin two? atom? nil? one? whole? long? ucar
             cap cup caap caup cuap cuup mget mput list tablet hash twin re im conj net
             \ abs negate max min elem snip string cat rev assoc last charm? nom? tablet? lit? string? gem?)
   opwas {}  opmoved {}
   opmiss (mint 0)
   ; the analyzer's row (ev.l's rowpin) as a global read. a name it lacks is canon's, a word as the lanes know it
   (rowgv row) (n \ d \ (peep row n opmiss @ v (? (v == opmiss) (peep opwas n d)  v)))
   (spells? ws e) (? (two? e) (spells? ws <e || spells? ws >e) (nom? e) (elem e ws) 0)
   ; does s spell a word the lanes read by name that has another value now?
   (stale? gv s) (: ws (filter (n \ gv n opmiss !== peep opwas n opmiss) (keys opwas)) (two? ws && spells? ws s))
   ; gopword: a head as its canonical word; a compound or unmapped head passes through;
   ; shadowing is the caller's
   (gopword h) (? (nom? h) h  (two? h) h  (: w (aopn h aopv) (w ? w h)))
   ; adesug: rewrite by source identity what amble can own, so the twin is untouched: (X) is X (an
   ; infix span wraps), a value head is its nom. list/&&/|| have lowered themselves before this
   (adesug env ti ta e)
    (? (aquote? e) e
       (string? e) ['\ e]                       ; a text literal is the quote of its own node, so it rides qs
       (gem? e) ['\ e]                          ; ..and a float literal
       (atom? e) e
       ; the analyzer's uninterned tags, handed down by ala: ta = (apx n head args..) the apply,
       ; ti = (iop value args..) the VM op as a value, named back through aopv
       (<e = ta) (two? >e && whole? <>e && two? >>e ? (adesug env ti ta >>e) e)
       (<e = ti) (two? >e && two? >>e ?
                      (: vn (aopn <>e aopv)
                         (vn && !(elem vn env) ? (adesug env ti ta (vn . >>e)) e))
                      e)
       (<e = letc) (adesug env ti ta (': . >>e))                                 ; its census rows dropped
       ; the (X) singleton by atom?, never nil?: a tail of nameless mints nets to 0, and that would
       ; unwrap (\ m1 m2 m2) to a bare \, a quote-shaped wreck compiled as the constant \
       (atom? >e) (adesug env ti ta <e)
       (: op0 <e
          vn (nom? op0 || two? op0 ? 0 (aopn op0 aopv))
          op (vn && !(elem vn env) ? vn op0)
          as >e
          (? (op = '? && 3 < #as)                                            ; a cond chain nests: (? c a c2 b e) is (? c a (? c2 b e))
               ((: (go l) (atom? >l ? (adesug env ti ta <l)
                             (['? (adesug env ti ta <l) (adesug env ti ta <>l)] + (two? >>l ? [(go >>l)] ()))))
                as)
             (op = 'nil? && 1 = #as && !(elem op env))    ; opfix spells the negations as ?s: (nil? x) is (? x 0 1),
               ['? (adesug env ti ta <as) 0 1]                 ; (atom? x) is (? (two? x) 0 1), (!= a b) is (? (= a b) 0 1)
             ((op = 'one? || op = 'atom?) && 1 = #as && !(elem op env))
               ['? ['two? (adesug env ti ta <as)] 0 1]
             (op = '!= && 2 = #as && !(elem op env))
               ['? ['= (adesug env ti ta <as) (adesug env ti ta <>as)] 0 1]
             (op = '!== && 2 = #as && !(elem op env))
               ['? ['== (adesug env ti ta <as) (adesug env ti ta <>as)] 0 1]
             ((op = op0 ? (adesug env ti ta op0) op) . map (x \ adesug env ti ta x) as))))
   ; alets: the value-let binders of e, or 'bad: even tally (the body-less form binds the enclosing
   ; scope), name binders, no shadowing (enc = those in scope); one slot serves a name wherever bound.
   ; past 48, more than the slots ok allows, it stops: 'bad
   (alets e acc) (alt e acc ())
   (alt e acc enc)
    (? (acc = 'bad) 'bad
       (aquote? e) acc
       (atom? e) acc
       (<e = ':)
        (#e % 2 ? 'bad
           ((: (gol l ac en)
             (? (ac = 'bad) 'bad
                (atom? >l) (alt <l ac en)
                (: p <l  v <>l
                   (!(nom? p) || p = () ? 'bad                           ; a binder is a name, or the mint an inlined callee's arg wears
                      (: a2 (alt v ac en)
                         (? (a2 = 'bad) 'bad
                            (p = '_) (gol >>l a2 en)
                            (elem p en) 'bad
                            (gol >>l (elem p a2 ? a2 (48 <= #a2 ? 'bad (p . a2))) (p . en))))))))
            >e acc enc))
       (foldl (\ ac x (alt x ac enc)) acc e))
   ; adrv?: does e drive -- a self-call or an applied frame nom? the non-loop cost gate: a body whose
   ; only calls go to globals is a one-shot wrapper, not worth the compile
   (adrv? env sf e)
    (? (aquote? e) 0
       (two? e) (: op <e
          (nom? op && (op = sf || (elem op env && two? >e))
           || foldl (a \ x \ a || adrv? env sf x) 0 >e))
       0)
   ; aself?: does e call itself. a param applied is often an index, not a call, and a large
   ; body that only indexes glazes to tens of KB entered from interpreted code: it drives by
   ; self alone, a small one (acells) by either
   (aself? sf e) (? (aquote? e) 0
                    (two? e) (nom? <e && <e = sf || foldl (a \ x \ a || aself? sf x) 0 >e)
                    0)
   (acells e) (two? e ? (1 + acells <e + acells >e) 0)
   ; atrm?: a tail position of e conses onto a saturated self-call, (. X (sf ..n)): the cons-tail loop
   (atself? sf n x) (two? x && <x = sf && #>x = n)
   (atrm? sf n e) (? (atom? e) 0  (aquote? e) 0
                     (<e = '?) (atrm? sf n <>>e || two? >>>e && atrm? sf n <>>>e)
                     (<e = ':) (atrm? sf n (last e))
                     (<e = '.) (3 = #e && atself? sf n <>>e)
                     0)
   ; ainl: every inner lambda ala recorded (inl = ((exp src-tail (entry . imports))..), matched by
   ; node) becomes (amble-lam i n v..): entry i in st, arity n = imports + params, v.. the import names
   (ainlr t inl) (atom? inl ? 0  (t = <<inl || (t = <><inl)) <>><inl  (ainlr t >inl))
   (alam? e) (? (aquote? e) 0  (atom? e) 0  (<e = '\ && two? >e && two? >>e) 1  (foldl (\ a x (a || alam? x)) 0 e))
   (ainl e inl st) (two? inl && alam? e ? (ainl0 e inl st) e)
   (ainl0 e inl st)
    (? (aquote? e) e
       (atom? e) e
       (<e = '\ && two? >e && two? >>e)
        (: r (ainlr >e inl)
           (r ? (: i #(st 'l)
                   _ (pin st 'l (st 'l + [<r]))
                   (amble-lam . i . #>r + #e - 2 . >r))
              e))
       (map (x \ ainl0 x inl st) e))
   ; njit-amble: the hook entry -- compile s (deopt -> e) or answer 0 (decline; the hook keeps e).
   ; farq = ala's letrec-local predicate; lams = ((name . (entry . import-names))..), lz's frozen sites
   (njit-amble s a e gv farq lams nm ti ta inl tgt)
    (: ps (init >s)  M (: m (last >s) (two? m && <m = letc ? (': . >>m) m))   ; a walked let at the top reads as its surface
       lp (amble-loop M)
       go   (lp ? <lp 0)     vars0 (lp ? <>lp ())
       GB0  (lp ? (lp 2) 0)  inits0 (lp ? (lp 3) ())
       shad (filter (v \ elem v ps) vars0)
       ren  (map (v \ [v (nom 0)]) shad)
       vars (map (v \ (: r (assoc v ren) (r ? <>r v))) vars0)
       st   {}                                                 ; 'l = the inner-lambda entries, in site order (the marker's index)
       GB   (lp ? (foldl (b \ pr \ asub <pr <>pr b) (ainl GB0 inl st) ren) 0)   ; the sites first, so a shadowing loop var renames their imports too
       k    #vars
       body0 (lp ? GB (ainl M inl st))
       env  (vars + ps)
       ; shd = the op words this frame or an enclosing letrec (farq) rebinds; adesug, amble-ok?, asafe
       ; and acg all mask through it, since env alone cannot see the enclosing binder
       shd  (filter (nm \ elem nm env || farq nm) aopnames)
       denv (env + shd)
       body (adesug denv ti ta body0)
       inits (map (i \ adesug denv ti ta (ainl i inl st)) inits0)
       ins  (st 'l)
       nin  #ins
       ; self: the letrec name (ala's nm, 0 when anonymous). a saturated tail self-call jumps the body
       ; top on a rewritten frame; any other drives the own cell read off Ip at the prologue
       sc   (assoc nm lams)                                  ; the self lams cell: its kept import row names the frame's leading slots,
       scc  (two? sc ? (peep >sc 0 0) 0)                     ; so a self-call re-supplies the imports the way the wire's site does
       simp (two? scc ? >scc ())
       ni   #simp
       self (? (nm = 0) 0  (elem nm ps) 0  (elem nm vars0) 0  (nm = go) 0
               (elem nm '(? two? cap cup == + - * < <= > >= = || tally list &&)) 0
               (simp != take ni ps) 0
               (1 < #(filter (l \ two? l && <l = nm) lams)) 0         ; a name two enclosing lets bind: a call to it may be the other's
               nm)
       sfq  (self != 0)
       ; the value lets ride slots past the spills, one flat namespace (alets declined any rebind)
       lts0 (foldl (flip alets) (alets body ()) inits)
       lts  (? (lts0 = 'bad) 'bad
               (foldl (\ ac p (ac || elem p env || p = go || p = self)) 0 lts0) 'bad
               lts0)
       nl   (lts = 'bad ? 0 #lts)
       envl (lts = 'bad ? env (env + lts))
       ; a free head that is not farq resolves via gv at compile (redefinition-stale); a farq name is a
       ; woven sibling, called as entry(imports.. args..) off lz's frozen (entry . import-names), never gv
       cand (lts = 'bad ? () (filter (f \ !(f = self)) (foldl (\ ac i (aheads envl go i ac)) (aheads envl go body ()) inits)))
       ; the gate reads an import (the self cell's row) as the sibling call it would be spelled as: a free head, no frame param
       envg (filter (v \ !(elem v simp)) envl)
       gcand (lts = 'bad ? () (filter (f \ !(f = self)) (foldl (\ ac i (aheads envg go i ac)) (aheads envg go body ()) inits)))
       ; free heads and inner lambdas ride only a body that drives itself, or a param while small
       cst  (lts != 'bad && !(lp ? 1 (two? gcand || two? ins ? (aself? self body || adrv? envg self body && acells body <= 64) 1)))
       ; a text literal costs a quote slot and a native a leaf would not repay: only a body that loops or drives
       drv  (lp || aself? self body || adrv? envg self body)
       txok (!(astr? M) || drv)
       ; a bake by a call profile (bake-calls, the bake's alone) keeps a leaf's native, or one the cost
       ; rule declines, only where the profile called it often; a counting image (bake-count,
       ; `bake --profile calls`) gives each a counting cell instead
       cnt  (aopgv 'bake-count 0 && (!drv || cst))
       kept (string? (aopgv 'bake-calls 0) && akeep? (: fz (aopgv 'fires 0) (tablet? fz ? (peep fz 'nk "") "")))
       drok (lts != 'bad && (!cst || cnt || kept))          ; a declining body or refused lets skip the walks
       dvok (? cnt 1 (string? (aopgv 'bake-calls 0)) (drv && !cst || kept) txok)
       csx  (drok ? (map (f \ [f (farq f ?                   ; only a letrec-local can be a sibling, and farq is the cheap gate
                              (: lfd (assoc f lams)          ; the cell's box slot 0
                                 (two? lfd ? (peep >lfd 0 0) 0))
                              0)])
                 cand) ())
       cgood (filter (p \ (: cc <>p                    ; import names must be frame params, where fixcaps pours them,
                             (two? cc && <cc && all (x \ elem x ps) >cc))) csx)   ; never loop vars: bytecode reads the propagated capture
       cn    (map cap cgood)
       cvals (map caaup cgood)
       (cimp f) ><>(assoc f cgood)
       gps  (drok ? (filter (p \ lit? <>p)
             (map (f \ [f (gv f 0)])
              (filter (f \ !(farq f)) (filter (f \ !(elem f cn)) cand)))) ())
       gn   (map cap gps)
       gvals (map caup gps)
       qs   (drok ? (foldl (flip aq) (aq body ()) inits) ())   ; the quoted constants, ==-deduped source nodes
       nq   #qs
       eqv  (=)                                     ; aeq2's generic lane drives it off an extras slot
       cx   (op \ (? (op = self) ni (elem op cn) #(cimp op) 0))
       ; fbk: a body with a call never restarts: its guards jump stubs that drive the op's own value
       ; (fb1/fb2/atruth), pulled off the extras chain past the inner entries into the one ovo slot
       ; trm: a tail (. X (self ..)) loops: its cell links into the last one's cup (the hole) and the
       ; args jump sgo, the head answering at the end. the no-room lane drives (.), so fallback is on
       trm  (drok && sfq && !(elem '. shd) && !(getenv "LOVE_AMBLE_NOTRMC") && atrm? self (a - ni) body)
       fbk  (drok && (trm || ahascall? env go body || foldl (\ ac i (ac || ahascall? env go i)) 0 inits))
       ; the float lane on every arithmetic guard costs a run-time compile its size, so past the bake
       ; it rides only a body that spells a float
       flk  (targets tgt 'float && (aopgv 'bake-count 0 || string? (aopgv 'bake-calls 0) || aflo? body || any aflo? inits))
       ovs  (fbk ? '(bit + - < = . <= > >= * // % & | ^) ())   ; the most driven first: a stub walks to its own
       ovals (map (o \ o = 'bit ? bit <<(filter (p \ o = <>p) aopv)) ovs)   ; the glaze's own values: the book's may be a module's namesake
       nd0  (drok ? (amax (amble-depth go cx body) (foldl (\ acd i (amax acd (amble-depth 0 cx i))) 0 inits)) 0)
       nd   (nd0 + (fbk ? 1 0))                                  ; the stubs read the right operand off one spill past its op
       kn   (sfq ? (self . gn + cn) (gn + cn))
       lpok (lp ? (all nom? vars && adistinct vars && k = #inits
                   && !(elem go vars) && !(elem go ps)) 1)
       ; the restart law: a deopt re-runs the twin from the restart point (the arg slots), repeating any
       ; call-out made since, so a restarting guard may not follow a call. asafe walks acg's order carrying
       ; "a call has run" and answers the flag, or 'bad; a saturated tail self-call rewrites the slots and clears it
       (asafe tl cl ex)
        (: (aseq c l) (foldl (asafe 0) c l)
           (aguard c) (c = 'bad || c ? 'bad 0)
           (? (cl = 'bad) 'bad
              (atom? ex) cl
              (aquote? ex) cl
              (: op <ex  as >ex  oop (elem op shd ? 0 op)
                 (? (op = ':) ((: (gol l c) (atom? >l ? (asafe tl c <l) (gol >>l (asafe 0 c <>l)))) as cl)
                    (op = '?)
                     (: ct (fbk ? (asafe 0 cl <as) (aguard (asafe 0 cl <as)))
                        (ct = 'bad ? 'bad
                           (: ca (asafe tl ct <>as)  cb (asafe tl ct <>>as)    ; each arm follows the test; either call poisons the sequel
                              (ca = 'bad || cb = 'bad ? 'bad (ca || cb)))))
                    (sfq && tl && op = self && #as = a - ni)
                     (aseq cl as @ 'bad 'bad 0)                ; the self back edge
                    (trm && tl && op = '. && atself? self (a - ni) <>as)
                     (aseq cl (<as . >(<>as)) @ 'bad 'bad 0)    ; the cons-tail back edge
                    (op = go) (fbk ? (aseq cl as) (aguard (aseq cl as)))     ; the named-let back edge
                    (elem oop '(two? == cap cup)) (aseq cl as)                   ; total, inline: no guard
                    (oop && along? ex) (aseq cl as)
                    (oop = '= && (aqnom? <as || aqnom? <>as || lit? eqv)) (aseq cl as)
                    (oop = 'tally && elem 'tally gn && atom? >as) (aseq cl as)
                    (op = amble-lam) (two? >>as ? (aguard cl) cl)            ; the site's room guard, over frame reads
                    (elem oop '(. + - * // % & | ^ < <= > >= =)) (fbk ? (aseq cl as) (aguard (aseq cl as)))   ; stubs in fallback mode
                    (oop = 'peep) (aguard (aseq cl as))         ; reads: a guard, never a call-out
                    (acomp? op) (aseq cl ex @ 'bad 'bad 1)                  ; the head runs before the args
                    (aseq cl as @ 'bad 'bad 1)))))
       ok (two? s && two? >s && all nom? ps && aparams? ps M
           && a = #ps && 0 < a && lpok && drok && dvok && lts != 'bad && two? body
           && (targets tgt 'float || !(aflo? body || any aflo? inits))              ; no float lane: a float body only deopts
           && (getenv "LOVE_AMBLE_NOCALL" ? !(ahascall? env go body) 1)                ; the bisect knob: splits the call machinery from the rest
           && all lit? gvals && all lit? ovals && nd < 48 && k + #gn + #cn + nq + nin + nl + !!fbk < 48   ; slots are cheap once the prologue guards the room
           && all (amble-ok? ps shd kn 0 0 0) inits
           && amble-ok? env shd kn go k 1 body
           && asafe 1 (foldl (\ ac i (asafe 0 ac i)) 0 inits) body != 'bad)
       _ (getenv "LOVE_AMBLE_WHY" && !ok ?
            (: (small e) (? (atom? e) e (aquote? e) e
                            (: bad (filter (x \ two? x && !(aquote? x) && !(amble-ok? envl shd kn go k 0 x)) >e)
                               (two? bad ? (small <bad) e)))
               why (? !(two? s && two? >s && all nom? ps && aparams? ps M && a = #ps && 0 < a) 'shape
                      !lpok 'loop (lts = 'bad) 'lets !drok 'cost !dvok (txok ? 'calls 'text) !(two? body) 'nobody
                      !(targets tgt 'float || !(aflo? body || any aflo? inits)) 'float
                      !(all lit? gvals) ['globals (filter (p \ !(lit? <>p)) (map (f \ [f (gv f 0)]) gn))] !(all lit? ovals) 'ops
                      !(nd < 48 && k + #gn + #cn + nq + nin + nl + !!fbk < 48) 'slots
                      !(all (amble-ok? ps shd kn 0 0 0) inits) 'inits
                      !(amble-ok? env shd kn go k 1 body) ['grammar (small body)]
                      'restart)
               (say err ("why: " + show why + "  " + snip (show s) 0 (min 160 #(show s)) + "\n")))
            0)
       (? (ok && cnt) (: fz (aopgv 'fires 0)  _ (peep probebox 0 0 ? 0 (pin fz 'cc (peep fz 'ix 0)))  0)
          (ok && peep probebox 0 0) 1
          ok
          (: _ (getenv "LOVE_AMBLE_TRACE" ? (puts ("amble: " + show s + "\n")) 0)
             ng (1 + #gn + #cn + nq + (lit? eqv ? 1 0) + nin)   ; extras = [() | globals | siblings | quotes | = | inner entries] (+ op values, chain-only):
                                                                ; heap values riding the nifx chain into GC-walked slots; () is the empty mint, not li 1
             R (k + 3 + ng + nd + nl + (fbk ? 2 0) + (trm ? 2 0))   ; loopvars | Se | So | budget | extras | spills | lets | op value, op values' link | head, hole
             A (greg tgt 'acc)  T (greg tgt 'tmp)  X (greg tgt 'anchor)  SC (greg tgt 'scratch)
             SP (greg tgt 'sp)  IP (greg tgt 'ip)  HP (greg tgt 'hp)  GR (greg tgt 'g)  W (wd tgt)
             seo (W * k)  soo (W * (k + 1))  budo (W * (k + 2))  gbo (W * (k + 3))  spo (W * (k + 3 + ng))  fro (W * R)
             (voff v) (? (elem v vars) (W * posof v vars 0)  (elem v lts) (lvo v)  (fro + W * posof v ps 0))
             (spill d) (spo + W * d)
             eqo (gbo + W * (1 + #gn + #cn + nq))
             ino (eqo + W * (lit? eqv ? 1 0))
             ovo (W * (k + 3 + ng + nd + nl))                       ; fallback mode only: a stub fills it off the chain
             ovt (ovo + W)                                        ; the chain's first op value, laid by the prologue past the extras
             hdo (W * (k + 3 + ng + nd + nl + (fbk ? 2 0)))       ; the cons-tail loop's head, then its hole: a charm while none
             hlo (hdo + W)
             (ovload o) ([['ld T SP ovt]] + map (_ \ ['ld T T (2 * W)]) ^(posof o ovs 0) + [['ld X T W] ['st SP ovo X]])
             lto (W * (k + 3 + ng + nd))
             (lvo v) (lto + W * posof v lts 0)
             ; the chain facts: an access a two? or long? test above has proven a chain loads bare, no
             ; guard or stub. a let bound to such a test carries it (how && arrives, (: b T (? b R b)));
             ; rebinding a name drops what mentions it
             kf {}  kl (mint 0)
             (kacc? x) (nom? x || two? x && elem <x '(cap cup) && !(elem <x shd) && two? >x && atom? >>x && kacc? <>x)
             (kmen? n x) (x == n || two? x && kmen? n <>x)
             (kfacts q) (? (nom? q) (kf q)
                           (atom? q) ()
                           (<q = 'two? && !(elem 'two? shd) && 2 = #q && kacc? <>q) [<>q]
                           (<q = 'long? && !(elem 'long? shd) && 3 = #q && whole? <>q && kacc? <>>q)
                            ((: (cups x n) (0 < n ? (x . cups ['cup x] (n - 1)))) <>>q <>q)
                           ())
             (kwith xs f) (two? xs ? (: o (kf kl) _ (pin kf kl (xs + o)) r (f 0) _ (pin kf kl o) r) (f 0))
             (kbind bn bv bf) (bn = '_ ? (bf 0)
                                 (: o (kf kl) on (kf bn) ob (kb bn) nf (kfacts bv) nb (kbool? bv)
                                    _ (pins kf kl (filter (x \ !(kmen? bn x)) o) bn nf)
                                    _ (pin kb bn nb)
                                    r (bf 0)
                                    _ (pins kf kl o bn on)
                                    _ (pin kb bn ob)
                                    r))
             (kn? x) (elem x (kf kl))
             ; a boolean test answers 0 or 1, so its ? needs no truth guard: two? == long?, an = against
             ; a quoted nom, and a let bound to one
             kb {}
             (kbool? q) (? (nom? q) (kb q)
                           (atom? q) 0
                           (: oop (elem <q shd ? 0 <q)
                              (? (elem oop '(two? ==)) (2 <= #q)
                                 (oop && along? q) 1
                                 (oop = '=) (aqnom? <>q || aqnom? <>>q)
                                 0)))
             (fx2 lbl) [['mov X T] ['and X X A] ['test X 1] ['br 'eq lbl]]    ; both T and A fixnums, else lbl
             (asimp? x) (nom? x || whole? x || x = amble-nil || aquote? x)           ; one load into A, nothing else touched
             (abin sa sb d fin) (acg sa d + [['st SP (spill d) A]]
                                 + (asimp? sb ? ([['mov T A]] + acg sb (d + 1)) (acg sb (d + 1)))
                                 + (fbk ? [['st SP (spill (d + 1)) A]] ())
                                 + (asimp? sb ? () [['ld T SP (spill d)]]) + fin)   ; T = a, A = b (both spilled for a stub)
             (refb seq fb) (map (i \ map (x \ (x = 'deopt || x = 'rdeopt) ? fb x) i) seq)
             ; a float operand to + - * or an order: f1 = a, f0 = b, a fixnum converted, any other kind to gn
             (afld r f gn) (: fx (mint 0) dn (mint 0)
                             [['test r 1] ['br 'ne fx] ['ld X r 0] (reach tgt SC 5) ['cmp X SC] ['br 'ne gn]
                              ['ldsd f r 8] ['jmp dn] ['label fx] ['sar r 1] ['cvtsi2sd f r] ['label dn]])
             ; the float lane past fin's fixnum guard ('flt), T = a and A = b still: a NaN, which answers (),
             ; a full heap, or any other kind takes the deopt (the twin, or fb2's stub)
             (afl op fin) (: fl (mint 0) en (mint 0) gn (mint 0) ok (mint 0)
                            (!flk ? (map (i \ map (x \ x = 'flt ? 'deopt x) i) fin)
                             (map (i \ map (x \ x = 'flt ? fl x) i) fin + [['jmp en] ['label fl]]
                             + afld T 'f1 gn + afld A 'f0 gn
                             + (elem op '(+ - *)
                                ? ([['lea X HP (16 + 8 * W)] ['cmp SP X] ['br 'below 'rdeopt]]   ; a gem and an 8w margin
                                   + fbinop op + [['ucomisd 'f0 'f0] ['br 'np ok] ['jmp gn] ['label ok]
                                                  (reach tgt X 5) ['st HP 0 X] ['stsd HP 8 'f0]   ; struct gem: the double 8-aligned
                                                  ['mov A HP] ['add HP HP 16] ['jmp en]])
                                [['ucomisd 'f1 'f0] ['set (op @ '< 'below '<= 'be '> 'above 'ae) A]
                                 ['leax A A A 1 1] ['jmp en]])
                             + [['label gn] ['jmp 'deopt] ['label en]])))
             (fb2 op d fin) (!fbk ? fin                                                            ; the two-operand stub: drive op's value over a (spill d) then b
                              (: fb (mint 0) en (mint 0)                                          ; (spill d+1), the partial rolling through spill d, answer in A
                                 (refb fin fb + [['jmp en] ['label fb]] + ovload op + [['ld A SP (spill d)]] + adrive ovo
                                  + [['st SP (spill d) A] ['ld A SP (spill (d + 1))]] + adrive (spill d) + [['label en]])))
             (fb1 op fin) (!fbk ? fin                                                              ; the one-operand stub: A still holds the operand at the guard
                            (: fb (mint 0) en (mint 0)
                               (refb fin fb + [['jmp en] ['label fb]] + ovload op + adrive ovo + [['label en]])))
             (atruth _) (: fb (fbk ? (mint 0) 'deopt) tk (mint 0)                                     ; the truth guard and its stub: bit's value answers 0/1, back to the compare
                         [[['test A 1] ['br 'ne tk] ['ld X SP gbo] ['cmp A X] ['br 'ne fb] ['li A 1] ['label tk]]   ; () is 0 inline
                          (fbk ? ([['label fb]] + ovload 'bit + adrive ovo + [['jmp tk]]) ())])   ; ovload spares A
             (aar op sa sb d)
              (abin sa sb d (fb2 op d (afl op
               (op @ '+ (fx2 'flt + [['sub A A 1] ['adds A A T] ['br 'vs 'deopt]])           ; 2y + (2x+1) = tag(x+y)
                    '- (fx2 'flt + [['subs T T A] ['br 'vs 'deopt] ['lea A T 1]])            ; 2(x-y) then tag
                    (fx2 'flt + [['sar A 1] ['sub T T 1] ['mulo A A T SC 'deopt] ['or A A 1]])))))   ; y * 2x = 2xy, mulo the tag-range gate
             (acmp2 op sa sb d) (abin sa sb d (fb2 op d
              (op = '= ? (fx2 'deopt + [['cmp T A] ['set (ccof op) A] ['leax A A A 1 1]])
                 (afl op (fx2 'flt + [['cmp T A] ['set (ccof op) A] ['leax A A A 1 1]])))))
             (adm op sa sb d) (abin sa sb d (fb2 op d                                             ; /-by-0 -> twin; truncates toward zero
              (fx2 'deopt + [['sar T 1] ['sar A 1]]                                              ; the adds gate catches most-negative // -1
               + (divc? sb ? (divk tgt op sb) ([['test A A] ['br 'eq 'deopt]] + divir tgt op))
               + [['adds A A A] ['br 'vs 'deopt] ['or A A 1]])))
             (abit op sa sb d) (abin sa sb d (fb2 op d                                            ; & | ride the tags whole (2x+1 op 2y+1 = tag(x op y)); ^ re-tags
              (fx2 'deopt + (op @ '^ [['xor A A T] ['or A A 1]] [[(bitop op) A A T]]))))
             ; aeq2: the generic =, total: fixnums and points decide inline (a point equals only itself),
             ; anything structural -- strings, gems (NaN, the bridges), bigs, lists -- drives the = value
             (aeq2 sa sb d) (: ys (mint 0)  no (mint 0)  sl (mint 0)  dn (mint 0)  ne1 (mint 0)  et (mint 0)
              (abin sa sb d
               ([['cmp T A] ['br 'ne ne1]
                 ['test A 1] ['br 'ne ys]
                 ['ld X A 0] (reach tgt SC 3) ['cmp X SC] ['br 'eq ys]
                 (reach tgt SC 4) ['cmp X SC] ['br 'eq ys] ['jmp sl]                                ; the same box may still differ (NaN): drive
                 ['label ne1] ['test T 1] ['br 'eq et]
                 ['test A 1] ['br 'ne no]
                 ['ld X A 0] (reach tgt SC 3) ['cmp X SC] ['br 'eq no]
                 (reach tgt SC 4) ['cmp X SC] ['br 'eq no] ['jmp sl]
                 ['label et] ['ld X T 0] (reach tgt SC 3) ['cmp X SC] ['br 'eq no]
                 (reach tgt SC 4) ['cmp X SC] ['br 'eq no] ['jmp sl]
                 ['label ys] ['li A 3] ['jmp dn]
                 ['label no] ['li A 1] ['jmp dn]
                 ['label sl] ['st SP (spill (d + 1)) A] ['mov A T]]
                + adrive eqo                                                                     ; A = (= a)
                + [['st SP (spill d) A] ['ld A SP (spill (d + 1))]]
                + adrive (spill d)                                                               ; A = (= a b)
                + [['label dn]])))
             (aid sa sb d) (abin sa sb d [['cmp T A] ['set 'eq A] ['leax A A A 1 1]])                ; raw word identity: total, no guard
             (atwo sx d) (: ln (mint 0)
              (kn? sx ? [['li A 3]]
                 (acg sx d + [['li T 1] ['test A 1] ['br 'ne ln]
                              ['ld X A 0] (reach tgt A 0) ['cmp X A] ['br 'ne ln]
                              ['li T 3] ['label ln] ['mov A T]])))
             ; a non-chain's cap is itself and its cup (), as C's: no guard, no call-out
             (acap sx d off) (kn? sx ? (acg sx d + [['ld A A off]])
                              (: nl (mint 0) pr (mint 0) en (mint 0)
                                 (acg sx d + (off = W
                                  ? [['test A 1] ['br 'ne en] ['ld X A 0] (reach tgt T 0) ['cmp X T] ['br 'ne en]
                                     ['ld A A off] ['label en]]
                                  [['test A 1] ['br 'ne nl] ['ld X A 0] (reach tgt T 0) ['cmp X T] ['br 'eq pr]
                                   ['label nl] ['ld A SP gbo] ['jmp en] ['label pr] ['ld A A off] ['label en]]))))
             ; (long? k x): k two? steps down the cups, any a fact has proven skipped
             (along lk x d) (: no (mint 0) en (mint 0)
              (: (step f i) (i < lk ? ((kn? f ? () [['test A 1] ['br 'ne no] ['ld X A 0] (reach tgt T 0) ['cmp X T] ['br 'ne no]])
                                       + (i + 1 < lk ? [['ld A A (2 * W)]] ()) + step ['cup f] (i + 1)) ())
                 (acg x d + step x 0 + [['li A 3] ['jmp en] ['label no] ['li A 1] ['label en]])))
             (alink sa sb d) (abin sa sb d (fb2 '. d                                                ; room for 3w + floor, else deopt (no GC mid-native)
                                             [['lea X HP (11 * W)] ['cmp SP X] ['br 'below 'rdeopt]        ; or the stub, whose cons collects
                                              (reach tgt X 0) ['st HP 0 X] ['st HP W T] ['st HP (2 * W) A]
                                              ['mov A HP] ['add HP HP (3 * W)]]))
             ; a negated test swaps its arms: (? (? Q 0 1) y n) is (? Q n y), so atom? branches on two?
             ; and the chain facts reach the arm that holds them
             (aneg e) (e @ ('? ('? q 0 1) y n) (aneg ['? q n y])
                           ('? ('? q 1 0) y n) (aneg ['? q y n])
                           ('? q y n) ['? q y (aneg n)]
                           e)
             ; atest: [falls through when q holds, else jumps le; its stubs]. two? and an order branch
             ; on the flags; anything else answers a value its truth guard tests
             (atest q d le) (: oop (two? q && !(elem <q shd) ? <q 0)
              (? (oop = 'two? && 2 = #q && kn? <>q) [() ()]
                 (oop = 'two? && 2 = #q)
                  [(acg <>q d + [['test A 1] ['br 'ne le] ['ld X A 0] (reach tgt T 0) ['cmp X T] ['br 'ne le]]) ()]
                 (elem oop '(< <= > >=) && 3 = #q)
                  (: tk (mint 0) tr (atruth 0)
                     [((abin <>q <>>q d (fb2 oop d (afl oop (fx2 'flt + [['cmp T A] ['br (ccnot (ccof oop)) le] ['jmp tk]]))))
                       + <tr + [['cmp A 1] ['br 'le le] ['label tk]])
                      <>tr])
                 (: tr (kbool? q ? [() ()] (atruth 0))
                    [(acg q d + <tr + [['cmp A 1] ['br 'le le]]) <>tr])))           ; heap truth -> twin or the bit stub; tag(x)<=1 <=> x<=0
             (acq st sth sel d) (qrun (aneg ['? st sth sel])
                                  (q \ y \ le \ ln \ (atest q d le @ [tc sc]
                                     [tc (kwith (kfacts q) (_ \ acg y d)) [['jmp ln]] sc [['label le]]]))
                                  (x \ acg x d))
             (adrive cso) (: bb (mint 0)                                                                    ; apply the value at Sp[cso] to A, via the walkable resume:
              [['st SP (-4 * W) A] ['ld T SP cso] ['st SP (-3 * W) T]                                         ; frame [arg, callee, tag(bb-entry0), entry0] -- an odd charm + an out-of-
                 ['lar T bb] ['lar X 'entry0] ['subs T T X] ['leax T T T 1 1]                       ; pool code base, so a GC with the call pending walks it clean
                 ['st SP (-2 * W) T] ['st SP -W X]
                 (reach tgt IP 8) ['sub SP SP (4 * W)] ['ld T IP 0] ['jmpr T]                  ; -> lvm_ap -> callee -> lvm_resume -> bb
                 ['label bb] ['ld A SP 0] ['add SP SP W]])
             ; adrivet: adrive in tail position. the arg lands where our last was, our frame is popped and the
             ; callee runs in our place under our continuation, as lvm_tap; a charm is driven
             (adrivet so t) (!t ? (adrive so) (: sw (mint 0)  o (fro + W * (a - 1))
              ([['ld X SP so] ['test X 1] ['br 'ne sw]
                ['st SP o A] ['mov IP X] ['add SP SP o] ['ld T IP 0] ['jmpr T]
                ['label sw]] + adrive so)))
             ; ayl: a peer waits at the countdown. nothing rides a register, so the frame walks as at a
             ; call-out: [x, charm(bb - entry0), entry0] off the fair resume. no room, no yield this time
             (ayl _) (: bb (mint 0) sk (mint 0)
              [['lea T HP (W * 12)] ['cmp SP T] ['br 'below sk]
               ['li T 1] ['st SP (-3 * W) T] ['lar T bb] ['lar X 'entry0] ['subs T T X] ['leax T T T 1 1]
               ['st SP (-2 * W) T] ['st SP (-1 * W) X]
               (reach tgt IP 12) ['sub SP SP (3 * W)] ['ld T IP 0] ['jmpr T]
               ['label bb] ['add SP SP W] ['label sk]])
             ; the partial in A applied to the value at Sp[so], by the same walkable resume
             (adrivep so) (: bb (mint 0)
              [['st SP (-3 * W) A] ['ld A SP so] ['st SP (-4 * W) A]
                 ['lar T bb] ['lar X 'entry0] ['subs T T X] ['leax T T T 1 1]
                 ['st SP (-2 * W) T] ['st SP -W X]
                 (reach tgt IP 8) ['sub SP SP (4 * W)] ['ld T IP 0] ['jmpr T]
                 ['label bb] ['ld A SP 0] ['add SP SP W]])
             (achain as cso d t) (atom? >as
                                  ? (acg <as d + adrivet cso t)
                                    (acg <as d + adrive cso + [['st SP (spill d) A]]
                                     + achain >as (spill d) (d + 1) t))
             ; asite: (amble-lam i n v..) lays lvm_cur's partial cells on the heap under one room guard:
             ; [cur n-1 unc arg cont tag] while curry remains, [unc arg cont tag] last; cont = callee+2, tag = cell|2
             (asite as d) (: so (ino + W * <as)  n <>as  vs >>as
                             (acur v a) (a > 2 ?
                                           [(reach tgt X 9) ['st HP 0 X] ['li X (2 * a - 1)] ['st HP W X]
                                            (reach tgt X 10) ['st HP (2 * W) X] ['ld X SP (voff v)] ['st HP (3 * W) X] ['lea X T (2 * W)] ['st HP (4 * W) X]
                                            ['mov X HP] ['or X X 2] ['st HP (5 * W) X] ['mov T HP] ['add HP HP (6 * W)]]
                                           [(reach tgt X 10) ['st HP 0 X] ['ld X SP (voff v)] ['st HP W X] ['lea X T (2 * W)] ['st HP (2 * W) X]
                                            ['mov X HP] ['or X X 2] ['st HP (3 * W) X] ['mov T HP] ['add HP HP (4 * W)]])
                             (gov l a) (two? l ? (acur <l a + gov >l (a - 1)) ())
                             (two? vs ?
                                ([['lea X HP (W * (8 + 6 * #vs))] ['cmp SP X] ['br 'below 'rdeopt] ['ld T SP so]]
                                 + gov vs n + [['mov A T]])
                                [['ld A SP so]]))
             (astr1 cso t) (: ld (mint 0) ok (mint 0) en (mint 0)                                             ; the string fast lane at a 1-arg frame-callee site: (s i) on a text and an
              ([['ld T SP cso] ['test T 1] ['br 'ne ld]                                             ; in-range charm reads the byte; anything else drives, never deopts. one
                  ['ld X T 0] (reach tgt SC 1) ['cmp X SC] ['br 'ne ld]                             ; unsigned compare rejects negative and past-end alike
                  ['test A 1] ['br 'eq ld]
                  ['mov X A] ['sar X 1] ['ld SC T W]
                  ['cmp X SC] ['br 'below ok]
                  ['jmp ld]
                  ['label ok] ['ldxb A T X 1 (2 * W)] ['leax A A A 1 1]
                  ['jmp en] ['label ld]]
               + adrivet cso t
               + [['label en]]))
             ; the tablet fast lane at a 1-arg site keyed by a quoted nom, (t 'k): a map callee is probed
             ; inline off the nom's cached hash (dig, word 2) -- a hit its value, a gap () -- and anything
             ; else drives. a slot holding another nom of the same dig may be =, so that drives too
             (amap1 cso d t) (: lp (mint 0) nx (mint 0) ht (mint 0) ms (mint 0) ld (mint 0) dr (mint 0) en (mint 0)
              ([['ld T SP cso] ['test T 1] ['br 'ne dr]
                 ['ld X T 0] (reach tgt SC 2) ['cmp X SC] ['br 'ne dr]                                   ; not a map: drive, the key still in A
                 ['st SP (spill d) A]
                 ['ld X T (tab-cap tgt)] ['dec X] ['ld T T W]                                                ; mask ; T = the slots, the backing
                 ['ld SC A (2 * W)] ['and SC SC X]                                                           ; i = dig & mask
                 ['label lp] ['leax A SC SC 1 0] ['ldx A T A W 0]
                 ['ld X SP (spill d)] ['cmp A X] ['br 'eq ht]
                 (reach tgt X 11) ['cmp A X] ['br 'eq ms]
                 ['test A 1] ['br 'ne nx]
                 ['ld X A 0] (reach tgt A 3) ['cmp X A] ['br 'ne nx]                                  ; another nom of the same dig -> drive
                 ['leax A SC SC 1 0] ['ldx A T A W 0] ['ld A A (2 * W)]
                 ['ld X SP (spill d)] ['ld X X (2 * W)] ['cmp A X] ['br 'eq ld]
                 ['label nx] ['inc SC] ['ld X SP cso] ['ld X X (tab-cap tgt)] ['dec X] ['and SC SC X] ['jmp lp]
                 ['label ht] ['leax A SC SC 1 0] ['ldx A T A W W] ['jmp en]
                 ['label ms] ['ld A SP gbo] ['jmp en]
                 ['label ld] ['ld A SP (spill d)] ['label dr]]
               + adrivet cso t
               + [['label en]]))
             ; (tally X): gtally answers a fixnum, mint, chain, text or map; else (an even A back) drives
             ; the tally global off its gn slot. where no gtally is laid, a text inline and the rest drives
             (atally sx d) (: ld (mint 0) en (mint 0)
              (targets tgt 'group
               ? (acg sx d + hsave tgt + [(reach tgt T 15) ['callr T]] + hrest tgt + [['test A 1] ['br 'ne en]]
                  + adrive (gbo + W * (1 + posof 'tally gn 0)) + [['label en]])
               (acg sx d
               + [['test A 1] ['br 'ne ld]
                    ['ld X A 0] (reach tgt SC 1) ['cmp X SC] ['br 'ne ld]
                    ['ld X A W] ['leax A X X 1 1] ['jmp en]
                    ['label ld]]
               + adrive (gbo + W * (1 + posof 'tally gn 0))
               + [['label en]])))
             ; asat: a saturated n-ary call. a callee cur cell of arity exactly n takes the apn frame
             ; [args cont tag base] and enters its body at cell+2; anything else drives the chain over the same spills
             (asat as cso d) (: bb (mint 0)  sw (mint 0)  dn (mint 0)  n #as  w (n + 3)
              (agous as 0 d
               + [['ld X SP cso] ['test X 1] ['br 'ne sw]
                  ['ld T X 0] (reach tgt SC 9) ['cmp T SC] ['br 'ne sw]                               ; entry = lvm_cur?
                  ['ld T X W] ['cmp T (2 * n + 1)] ['br 'ne sw]                                  ; arity = n?
                  ['lea T HP (W * (w + 8))] ['cmp SP T] ['br 'below sw]]                            ; room again: a call-out may have spent the entry guard's
               + catmap (j \ [['ld A SP (spill (d + j))] ['st SP (W * j - W * w) A]]) ^n
               + [(reach tgt T 8) ['add T T W] ['st SP (W * n - W * w) T]                         ; cont = &resume[1]
                  ['lar T bb] ['lar A 'entry0] ['subs T T A] ['leax T T T 1 1] ['st SP (W * (n + 1) - W * w) T]
                  ['st SP (W * (n + 2) - W * w) A]
                  ['lea IP X (2 * W)] ['sub SP SP (W * w)] ['ld T IP 0] ['jmpr T]
                  ['label bb] ['ld A SP 0] ['add SP SP W] ['jmp dn]
                  ['label sw]]
               + (: (goj j so) (j < n ?                                                            ; the chain: each partial rolls through spill d
                                  ([['ld A SP (spill (d + j))]] + adrive so
                                   + (j < (n - 1) ? [['st SP (spill d) A]] ())
                                   + goj (j + 1) (spill d))
                                  ()) (goj 0 cso))
               + [['label dn]]))
             ; atsat: asat in tail position. a callee cur cell of arity n, n no more than this frame's own a,
             ; takes its args where ours were, under our continuation, and runs in our place: no frame of
             ; ours is left, so a loop through a sibling or a parent never grows. anything else, the chain, its last apply a tail one
             (atsat as cso d) (: sw (mint 0)  n #as  o (fro + W * (a - n))
              (n > a ? (asat as cso d)
                 (agous as 0 d
                  + [['ld X SP cso] ['test X 1] ['br 'ne sw]
                     ['ld T X 0] (reach tgt SC 9) ['cmp T SC] ['br 'ne sw]                             ; entry = lvm_cur?
                     ['ld T X W] ['cmp T (2 * n + 1)] ['br 'ne sw]]                                ; arity = n?
                  + catmap (j \ [['ld A SP (spill (d + j))] ['st SP (o + W * j) A]]) ^n              ; the args over ours: above the frame, so no spill is overwritten
                  + [['lea IP X (2 * W)] ['add SP SP o] ['ld T IP 0] ['jmpr T]                         ; our frame popped, our continuation theirs
                     ['label sw]]
                  + (: (goj j so) (j < n ?
                                     ([['ld A SP (spill (d + j))]] + adrivet so (j = n - 1)
                                      + (j < (n - 1) ? [['st SP (spill d) A]] ())
                                      + goj (j + 1) (spill d))
                                     ()) (goj 0 cso)))))
             ; the string fast lane rides looping bodies and frame callees only: a gn or sibling callee is never a string
             (acall f as d t)
              (? (acomp? f) (acg f d + [['st SP (spill d) A]]                                        ; the head at spill d, then a frame callee's lanes
                               + (two? >as ? ((t ? atsat asat) as (spill d) (d + 1)) (achain as (spill d) (d + 1) t)))
                 (f = self)                                                                               ; saturated -> the direct frame jump; partial or over-applied ->
                 (#as = (a - ni) ?                                                                  ; curry the own cell through its imports, then the args (a saturated
                    (aselfcall as d)                                                                        ; tail self-call took sgo instead)
                    (achain (simp + as) soo d t))
                 (elem f cn)                                                                             ; a sibling: its frozen entry takes the import names (all in the frame
                 (: sas (cimp f + as)  sso (gbo + W * (1 + #gn + posof f cn 0))            ; by fixcaps) then the args, saturated when it can be
                    (two? >sas ? ((t ? atsat asat) sas sso d) (achain sas sso d t)))
                 (: fr  (elem f vars || elem f ps || elem f lts)
                    cso (fr ? (voff f) (gbo + W * (1 + posof f gn 0)))
                    (? (atom? >as && aqnom? <as) (acg <as d + amap1 cso d t)
                       ((lp ? 1 sfq) && atom? >as && fr) (acg <as d + astr1 cso t)
                       (two? >as) ((t ? atsat asat) as cso d)
                       (achain as cso d t))))
             (agous us j d) (two? us ? (acg <us (d + j) + [['st SP (spill (d + j)) A]] + agous >us (j + 1) d))
             (agomv j d) (j >= 0 ? ([['ld A SP (spill (d + j))] ['st SP (W * j) A]] + agomv (j - 1) d))
             (ago as d) (agous as 0 d + (k > 0 ? ([['st SP (W * (k - 1)) A]] + agomv (k - 2) d) ()) + fairck tgt SC T (ayl 0) + [['jmp 'top]])   ; updates read the old vars (spilled first); the last is still in A
             (asmv j d) (j >= 0 ? ([['ld A SP (spill (d + j))] ['st SP (fro + W * (ni + j)) A]] + asmv (j - 1) d))
             ; aselfcall: a saturated non-tail self-call enters the own blob on the frame [imports.. args..
             ; resume tag(bb-entry0) entry0], Ip off So; its hand-rolled ret returns through lvm_resume to bb
             (aselfcall as d) (: bb (mint 0)  ch (mint 0)  dn (mint 0)  w (a + 3)
              (agous as 0 d
               + [['lea T HP (W * (w + 8))] ['cmp SP T] ['br 'below ch]]                           ; no room: the chain below
               + (: (gimp l i) (two? l ? ([['ld T SP (voff <l)] ['st SP (W * i - W * w) T]] + gimp >l (i + 1)) ()) (gimp simp 0))
               + (: (garg j) (j < a - ni ? ([['ld T SP (spill (d + j))] ['st SP (W * (ni + j) - W * w) T]] + garg (j + 1)) ()) (garg 0))
               + [(reach tgt T 8) ['add T T W] ['st SP (W * a - W * w) T]                          ; cont = &resume[1]: ret jumps the cell's word 0 = lvm_resume
                  ['lar T bb] ['lar X 'entry0] ['subs T T X] ['leax T T T 1 1] ['st SP (W * (a + 1) - W * w) T]
                  ['st SP (W * (a + 2) - W * w) X]
                  ['ld IP SP soo]]
               + (a = 1 ? () [['add IP IP (2 * W)]])
               + [['sub SP SP (W * w)] ['jmp 'entry0]
                  ['label bb] ['ld A SP 0] ['add SP SP W] ['jmp dn]
                  ['label ch] ['ld A SP soo]]
               + catmap (i \ adrivep (voff i)) simp + catmap (j \ adrivep (spill (d + j))) ^(a - ni)
               + [['label dn]]))
             ; ahole: the hole's cup takes A, bare while the hole is in the nursery (g->end, the pool
             ; past the struct, up to Hp), else through the setcup resume's barrier. T = the hole, A's copy at Sp[sv]
             (ahole sv) (: sl (mint 0) bb (mint 0) dn (mint 0)
              [['lea X GR (end-offset 0)] ['cmp T X] ['br 'below sl] ['cmp T HP] ['br 'ae sl]
               ['st T (2 * W) A] ['jmp dn]
               ['label sl] ['st SP (-4 * W) T] ['ld X SP sv] ['st SP (-3 * W) X]               ; [hole, v, charm(bb - entry0), entry0]
               ['lar T bb] ['lar X 'entry0] ['subs T T X] ['leax T T T 1 1] ['st SP (-2 * W) T] ['st SP (-1 * W) X]
               (reach tgt IP 13) ['sub SP SP (4 * W)] ['ld T IP 0] ['jmpr T]
               ['label bb] ['add SP SP W] ['label dn]])
             ; atrmc: (. X (self as..)) in tail position. X at spill d, the args past it, the cell laid
             ; (or (.) driven), the args over ours; the first cell is the head, a later fills the hole
             (atrmc sx as d) (: nr (mint 0) lk (mint 0) fs (mint 0) nx (mint 0)
              (acg sx d + [['st SP (spill d) A]] + agous as 1 d
               + [['lea X HP (11 * W)] ['cmp SP X] ['br 'below nr]
                  (reach tgt X 0) ['st HP 0 X] ['ld T SP (spill d)] ['st HP W T] ['ld T SP gbo] ['st HP (2 * W) T]
                  ['mov A HP] ['add HP HP (3 * W)] ['jmp lk]
                  ['label nr]]
               + ovload '. + [['ld A SP (spill d)]] + adrive ovo + [['st SP (spill d) A] ['ld A SP gbo]] + adrive (spill d)
               + [['label lk] ['st SP (spill d) A]]
               + catmap (j \ [['ld A SP (spill (d + 1 + j))] ['st SP (fro + W * (ni + j)) A]]) ^#as
               + [['ld A SP (spill d)] ['ld T SP hlo] ['test T 1] ['br 'ne fs]]
               + ahole (spill d) + [['ld A SP (spill d)] ['jmp nx] ['label fs] ['st SP hdo A] ['label nx] ['st SP hlo A]]
               + fairck tgt SC T (ayl 0) + [['jmp 'sgo]]))
             (aselfgo as d) (: m (a - ni - 1)                                                                ; saturated tail self-call: new args (spilled first) over the arg slots (imports keep), jump the body top
                             (agous as 0 d + (m >= 0 ? ([['st SP (fro + W * (ni + m)) A]] + asmv (m - 1) d) ()) + fairck tgt SC T (ayl 0) + [['jmp 'sgo]]))
             (acqt st sth sel d) (qrun (aneg ['? st sth sel])
                                   (q \ y \ le \ ln \ (atest q d le @ [tc sc]
                                      [tc (kwith (kfacts q) (_ \ acgt y d)) [['jmp ln]] sc [['label le]]]))
                                   (x \ acgt x d))
             (acgt e d)                                                                             ; tail position, threaded through ? and lets so a saturated self-call jumps
              (? (aquote? e) (acg e d)
                 (atom? e) (acg e d)
                 (: op <e  as >e
                    (? (op = '?) (acqt <as <>as <>>as d)
                       (op = ':) ((: (gol l) (atom? >l ? (acgt <l d)
                                                  (acg <>l d
                                                   + (<l != '_ ? [['st SP (lvo <l) A]])
                                                   + kbind <l <>l (_ \ gol >>l)))) as)
                       (trm && op = '. && atself? self (a - ni) <>as) (atrmc <as >(<>as) d)
                       (sfq && op = self && #as = a - ni) (aselfgo as d)
                       (acg2 e d !trm))))                                                       ; a tail call out would drop the head
             (acg e d) (acg2 e d 0)
             (acg2 e d t)
              (? (nom? e) [['ld A SP (voff e)]]
                 (whole? e) [['li A (2 * e + 1)]]
                 (e = amble-nil) [['ld A SP gbo]]
                 (aquote? e) [['ld A SP (gbo + W * (1 + #gn + #cn + aposq e qs 0))]]
                 (: op <e  as >e  oop (elem op shd ? 0 op)
                    (? (op = ':) ((: (gol l) (atom? >l ? (acg <l d)
                                                  (acg <>l d
                                                   + (<l = '_ ? () [['st SP (lvo <l) A]])
                                                   + kbind <l <>l (_ \ gol >>l)))) as)
                       (op = '?) (acq <as <>as <>>as d)
                       (oop = 'two?) (atwo <as d)
                       (oop && along? e) (along <as <>as d)
                       (oop = 'cap) (acap <as d W)
                       (oop = 'cup) (acap <as d (2 * W))
                       (oop = '==) (aid <as <>as d)
                       (oop = '.) (alink <as <>as d)
                       (oop = '= && (aqnom? <as || aqnom? <>as))
                        (aid <as <>as d)                                               ; a point equals only itself: raw identity, total
                       (oop = '= && lit? eqv) (aeq2 <as <>as d)
                       (acmp? oop) (acmp2 op <as <>as d)
                       (elem oop '(+ - *)) (aar op <as <>as d)
                       (elem oop '(// %)) (adm op <as <>as d)
                       (elem oop '(& | ^)) (abit op <as <>as d)
                       (oop = 'tally && elem 'tally gn && atom? >as)
                        (atally <as d)                                       ; a taken name or multi-arg falls to the call paths
                       (op = amble-lam) (asite as d)
                       (op = go) (ago as d)
                       (acall op as d t))))
             ; every reserved slot valid before any call (GC walks them), but those unpk lays straight
             ; after with nothing between that collects: Se So budget, the extras, ovt
             initR ([['li T 1]] + map (j \ ['st SP (W * j) T]) (filter (j \ !(k <= j < k + 3 + ng || fbk && W * j = ovt)) ^R))
             unpk ([['ld T IP W] ['st SP seo T]]                                                  ; Se = value[1] = e
                   + (a = 1 ? [['st SP soo IP]] [['mov T IP] ['sub T T (2 * W)] ['st SP soo T]])     ; So = the own cell (Ip, or Ip-16 past the cur pair)
                   + [['ld T IP (4 * W)]                                                               ; the nifx extras chain
                       ['st SP budo T] ['ld T T (2 * W)]]                                                    ; link 0 = the budget cell, slots after it
                   + (:- (gou 0) (gou j) (j < ng ? ([['ld X T W] ['st SP (gbo + W * j) X] ['ld T T (2 * W)]] + gou (j + 1))))
                   + (fbk ? [['st SP ovt T]] ()))
             initsir (: (goj is j) (two? is ? (acg <is 0 + [['st SP (W * j) A]] + goj >is (j + 1)))
                        (goj inits 0))
             bodyir ((sfq ? ['(label sgo)] ())                                                     ; the self-jump landing
                     + (lp ? (initsir + ['(label top)] + acgt body 0) (acgt body 0)))
             ; the cons-tail loop's end: the hole takes the answer, and the head answers
             hret (mint 0)
             tlr (!trm ? () (: ep (mint 0)
                    ([['label hret] ['ld T SP hlo] ['test T 1] ['br 'ne ep] ['st SP (spill 0) A]]
                     + ahole (spill 0) + [['ld A SP hdo] ['label ep]])))
             epi [['add SP SP fro] ['st SP 0 A]                                                       ; hand-rolled lvm_ret (a drive call clobbered Ip)
                    ['ld IP SP (W * a)] ['st SP (W * a) A] ['add SP SP (W * a)]
                    ['ld T IP 0] ['jmpr T]]
             dpt (['(label deopt)
                      ['ld X SP budo] ['ld SC X W] ['sub SC SC 2] ['st X W SC]                      ; budget -= 1 (tagged): a restart is the profitability signal
                   '(label rdeopt)]                                                                 ; a full heap restarts uncounted: room is the gc's timing, not the body's
                  + (!trm ? () (: od (mint 0)                                                          ; a hole: the twin answers the rest, called on our args
                                 ([['ld T SP hlo] ['test T 1] ['br 'ne od] ['ld A SP fro]] + adrive seo
                                  + catmap (j \ adrivep (fro + W * (j + 1))) ^(a - 1) + [['jmp hret] ['label od]])))
                  + [['ld T SP seo] ['add SP SP fro]]                                                 ; d0 entries never count
                  + (a = 1 ? [['mov IP T]] [['lea IP T (2 * W)]])                                      ; a=1: re-apply e; else enter e's body on the saturated frame
                  + [['ld T IP 0] ['jmpr T]])
             prog (['(label entry0)                                                                    ; the resume-offset anchor, the blob's first byte
                      ['lea X HP (W * (5 + R + 4 + amax a nd))] ['cmp SP X] ['br 'below 'd0]    ; room guard: the reservation + the widest call frame (nd bounds any site's args) + floor must fit Sp-Hp
                      ['ld T IP (4 * W)] ['ld X T W] ['cmp X 1] ['br 'le 'd0]                            ; the budget spent, every call takes d0
                      ['sub SP SP fro]]                                                                   ; straight to the twin: a perma-deopting native heals to bytecode
                   + initR + unpk + fairck tgt SC T (ayl 0) + bodyir + tlr + epi + dpt   ; past unpk, where Ip is dead
                   + ['(label d0) ['ld T IP W]] + (a = 1 ? [['mov IP T]] [['lea IP T (2 * W)]]) + [['ld T IP 0] ['jmpr T]])
             (nifx (emit (asmt tgt prog)) e a (8 . (amble-nil . gvals + cvals + (map (q \ <>q) qs) + (lit? eqv ? [eqv] ()) + ins + ovals))))
          0))
   ; --- the general tail-recursive counted loop, n loop vars ---
   ; (\ n ((: (go v0..vk) (? TEST (go U0..Uk) RESULT)) I0..Ik)), up to 3 loop vars raw in the loopregs
   ; bank, n the tagged Sp[0]. every Uj is pushed before any reg is popped, so updates read the old values
   (lvreg tgt j) (loopregs tgt j)
   (loopcode-n n vars updates test result inits tgt)
    ; nvld: n from Sp[0] (fxvir, guarded), a loop var from its register
    (: A (greg tgt 'acc)
       nvld (\ e d (? (e = n) (fxvir tgt 0 d)
                      (elem e vars) [['mov A (lvreg tgt (argix e vars 0))]]))
       pre  ((: (go j is) (two? is ? ([['li (lvreg tgt j) <is]] + go (j + 1) >is) ())) 0 inits)
       ups  ((: (go j us) (two? us ? (cgvir tgt nvld <us j + [['push A]] + go (j + 1) >us) ())) 0 updates)
       pops ((: (go j) (j < 0 ? () ([['pop (lvreg tgt j)]] + go (j - 1)))) (#updates - 1))
       tb   (cgvir tgt nvld test 0)
       rb   (cgvir tgt nvld result 0)
       (asmt tgt (pre + '((label top))
              + tb + [['cmp A 0] '(br eq end)]
              + ups + pops + (: j ((: (go l i) (atom? l ? -1 (>l = ['+ <l 1] ? i (go >l (i + 1))))) (zip vars updates) 0)   ; a var stepping by one counts the loop
                               (: T (greg tgt 'tmp) yl (lyield tgt (map (lvreg tgt) ^#vars))                ; acc and tmp: the loop bank holds scratch and anchor
                                  (j < 0 ? (fairck tgt T A yl) (fairbit tgt (lvreg tgt j) T A yl)))) + '((jmp top) (label end))
              + rb + loopepi tgt)))
   ; a general N-var loop -> native, an x86 self-test helper
   (jitloop-n lam vars updates test result inits)
    (nif (emit (loopcode-n <>lam vars updates test result inits 'x64)) (ev lam) 1)
   ; --- the float lane: unboxed doubles in xmm/d ---
   ; f0 is the accumulator, a nested operand spills to the machine stack, and a constant is built
   ; arithmetically (fbits) since peek is mopped. no overflow guard: doubles saturate, never promote
   (fbits x)                                                          ; a finite double -> its IEEE-754 bits
    (x = 0.0 ? 0
       (: s (x < 0.0 ? 1 0) ax (x < 0.0 ? (0.0 - x) x)
          eu ((: (go e) ((e + 1) 2.0 <= ax ? (go (e + 1)) e)) (int (log ax / log 2.0)))   ; raise past the log's error
          e  ((: (go e) (ax < e 2.0 ? (go (e - 1)) e)) eu)                                    ; then lower; (e 2.0) is the tower, 2.0 ** e
          (s * 9223372036854775808 + (e + 1023) * 4503599627370496 + int ((ax / e 2.0 - 1.0) * 4503599627370496.0))))
   ; the float spill uses slotsz (a64's sp alignment), so deoptbody's slotsz*d unwind matches
   (xpushir tgt) [['sub 'sp 'sp (slotsz tgt)] '(stsd sp 0 f0)]
   (xpop1ir tgt) ['(ldsd f1 sp 0) ['add 'sp 'sp (slotsz tgt)]]
   (fconst tgt c) (fconstr tgt c 'f0)
   (fconstr tgt c f) (: A (greg tgt 'acc) [['li A (fbits c)] ['movqxr f A]])
   (fbinop op) (op @ '+ '((addsd f0 f1))                       ; two-address: f0 = f1 op f0
                     '* '((mulsd f0 f1))
                     '- '((subsd f1 f0) (movsd f0 f1))
                     '/ '((divsd f1 f0) (movsd f0 f1)))
   ; cgf: a float subexpr over the fixnum param (fxvir-guarded, then cvtsi2sd) and consts -> f0
   (cgf tgt v e d) (? (e = v) (fxvir tgt 0 d + [['cvtsi2sd 'f0 (greg tgt 'acc)]])
                  (gem? e)  (fconst tgt e)
                  (whole? e)(fconst tgt (e + 0.0))
                  (e @ [op a b] (elem op '(+ - * /) && cgf tgt v a d + xpushir tgt + cgf tgt v b (d + 1) + xpop1ir tgt + fbinop op)))
   ; cgfp: a float predicate (cmp a b) -> acc 0/1; x86-only, the ucomisd ccs being x86 unsigned
   (cgfp tgt v e d) (: op <e a <>e b <>>e
      cc (op @ '< 'below  '<= 'be  '> 'above  '>= 'ae  'eq)
      (cgf tgt v a d + xpushir tgt + cgf tgt v b (d + 1) + xpop1ir tgt + '((ucomisd f1 f0)) + [['set cc (greg tgt 'acc)]]))
   ; (jitf '(\ x (cmp <fexpr> <fexpr>))): a float predicate over a fixnum arg -> native 0/1, an x86 helper
   (jitf lam) (: v <>lam (nif (emit (asmx (cgfp 'x64 v <>>lam 0 + loopepi 'x64))) (ev lam) 1))
   ; --- heap result: (jitfr '(\ x <fexpr>)) returns a gem ---
   ; the lane cannot GC (raw regs are not roots), so a room guard deopts when the box will not fit;
   ; the box is [Hp]=lvm_gembox, [Hp+8]=the double, NaN -> 0 (mk_gem's law)
   ; nanc: NaN -> 0.0 in f0
   (nanc tgt) (: ok (mint 0) ['(ucomisd f0 f0) ['br 'np ok] '(xorpd f0 f0) ['label ok]])
   (jitfr lam tgt) (jitfrx lam tgt (ev lam))
   ; the hook passes e, ala's twin: (ev lam) there would re-enter ala -> natjit -> ...
   (jitfrx lam tgt interp)
    (: v <>lam
       A (greg tgt 'acc) S (greg tgt 'sp) HP (greg tgt 'hp) IP (greg tgt 'ip) T (greg tgt 'tmp) ok (mint 0)
       (nif (emit (asmt tgt (cgf tgt v <>>lam 0
          + [['lea A HP (16 + 8 * wd tgt)] ['cmp S A] ['br 'ae ok]]   ; a gem and an 8w margin
          + deoptbody tgt 0 + [['label ok]] + nanc tgt             ; depth 0: cgf balances its spills
          + [(reach tgt T 5) ['st HP 0 T]
              ['stsd HP 8 'f0]                                          ; struct gem: the double 8-aligned, 16 bytes
              ['mov A HP] ['add HP HP 16]
              ['st S 0 A] ['add IP IP (2 * wd tgt)] ['ld T IP 0] ['jmpr T]])))   ; no putfix: acc is the gem
        interp 1))
   (clook k ce) (? (atom? ce) () (k = <<ce) <ce (clook k >ce))   ; counter env: name -> (name regbytes)
   ; constant hoisting: the kernel's distinct float constants preload into f2..f7 once (f0/f1 scratch,
   ; f8.. locals) and the body reads the register; past six, the rest stay inline fconst
   (memv? v l) (? (atom? l) 0 (v = <l) 1 (memv? v >l))
   (fcc e acc) (? (gem? e) (memv? e acc ? acc (e . acc))
                  (whole? e) (: v (e + 0.0) (memv? v acc ? acc (v . acc)))
                  (two? e) (fcc <>>e (fcc <>e acc))
                  acc)
   (fccl es acc) (two? es ? (fccl >es (fcc <es acc)) acc)
   (htbl cs i) (? (atom? cs) () (i > 7) () ([<cs i] . htbl >cs (i + 1)))   ; value -> reg (2..7)
   (hlook v ht) (? (atom? ht) -1 (v = <<ht) <><ht (hlook v >ht))
   (hcon tgt v ht) (: r (hlook v ht) (-1 < r ? [['movsd 'f0 (fr r)]] (fconst tgt v)))
   ; the float-body allocator: a value-numbered DAG (cse) plus linear scan over the root exprs, all
   ; register-only. leaves sit in fixed regs from env; a binop result takes the pool, freed at last use
   (snoc l x) (l + [x])
   (dfind nd dag i) (? (atom? dag) -1 (nd = <dag) i (dfind nd >dag (i + 1)))
   (dadd nd dag) (: i (dfind nd dag 0) (-1 < i ? [i dag] [#dag (snoc dag nd)]))
   (vnum e dag) (two? e ? (: ra (vnum <>e dag) rb (vnum <>>e <>ra)
                             (dadd [<e <ra <rb] <>rb))            ; a binop: (op vn-a vn-b)
                          (dadd ['L e 0] dag))                    ; a leaf: (L datum 0)
   (vnall rs dag acc) (two? rs ? (: r (vnum <rs dag) (vnall >rs <>r (snoc acc <r))) [acc dag])
   (binop? dag v) (<(dag v) != 'L)                                       ; a K, a constant with no register, dies like a binop
   (opnode? d) !(elem <d '(L K))                                         ; reads operands: a leaf's datum is no index
   (luse v dag rv n) ((: (go i ds best) (atom? ds ? (elem v rv ? n best)         ; the last index using v (roots live to n)
       (go (i + 1) >ds (opnode? <ds && (v = <><ds || v = <>><ds) ? i best)))) 0 dag -1)
   (dies? v i dag rv n) (binop? dag v && luse v dag rv n = i && !(elem v rv))
   (rgof leaf env) (: e (clook leaf env) (two? e ? <>e (scare 'glaze-leaf leaf)))
   (bcat ps) (cats ps)
   ; a ? chain, (? c t (? c2 t2 .. f)), laid as one run: per arm (arm c t el en)'s pieces -- the
   ; test, the branch, a jump to the one end, the else label -- then (last f) and the end
   (qrun e arm last) (: en (mint 0)
      (go e acc) (e @ ('? c t f) (go f (rev (arm c t (mint 0) en) + acc))
                       (cats (rev ([['label en]] . last e . acc))))
      (go e ()))
   (efold names i) (two? names ? ([<names i] . efold >names (i + 1)) ())   ; names -> (name reg) from reg i
   ; --- the nested grid owner, D-dimensional ---
   ; a whole counted-loop nest as one native kernel: D integer loops, M derived-float invariants per
   ; cell, a float recurrence over N fvars counting into an integer checksum. starts: each loop's literal
   ; start; at arity 2 the outermost starts at Sp[0] and the acc at Sp[1], both fixnum-guarded, else arity 1
   ; and the arg ignored
   (rangeL a b) (a < b ? (a . rangeL (a + 1) b) ())
   (map2 f a b) (two? a ? (f <a <b . map2 f >a >b) ())
   ; a parallel move: each [d s] writes d from s, each (r n) or (m k); a move whose d no pending s reads
   ; goes first, and a cycle saves one d to tmp. answers the moves in order
   (pmove ms tmp) (: (reads d ps) (any (m \ <>m = d) ps)
      (go ps acc) (? (atom? ps) (rev acc)
         (: ok (filter (m \ !(reads <m ps)) ps)
            (two? ok ? (go (filter (m \ !(m = <ok)) ps) (<ok . acc))
               (: d <<ps (go (map (m \ [<m (<>m = d ? tmp <>m)]) ps) ([tmp d] . acc))))))
      (go (filter (m \ !(<m = <>m)) ms) ()))
   ; cgFd: a derive expr over the counters and hoisted consts, spilling to [sp], never an f8.. local
   (cgFd tgt ht ce e) (? (gem? e)   (hcon tgt e ht)
                     (whole? e) (hcon tgt (e + 0.0) ht)
                     (atom? e)  (: cb (clook e ce) (two? cb ? <>cb ()))
                     (e @ (op a b)
                          (elem op '(+ - * /)
                           && cgFd tgt ht ce a + xpushir tgt + cgFd tgt ht ce b + xpop1ir tgt + fbinop op)
                          ()))
   ; a grid deopt: unwind d pushes, then arity 1 re-applies value[1] to Sp[0], arity 2 enters its body, value[2]
   (gdeopt tgt d ar) (: A (greg tgt 'acc) IP (greg tgt 'ip) W (wd tgt)
      ((d > 0 ? [['add 'sp 'sp (slotsz tgt * d)]] ()) + [['ld A IP W] (ar = 2 ? ['lea IP A (2 * W)] ['mov IP A]) ['ld A IP 0] ['jmpr A]]))
   (gfx tgt i) (: A (greg tgt 'acc) ok (mint 0)
      ([['ld A (greg tgt 'sp) (wd tgt * i)] ['test A 1] ['br 'ne ok]] + gdeopt tgt 0 2 + [['label ok]]))
   (gridargs tgt ar) (ar = 2 ? (gfx tgt 0 + gfx tgt 1) ())                                 ; the guards, before any push
   ; loopepi through gdeopt: putfix acc, then Continue
   (gridepi tgt ar) (: A (greg tgt 'acc) S (greg tgt 'sp) IP (greg tgt 'ip) T (greg tgt 'tmp) W (wd tgt) ok (mint 0)
      ([['adds A A A] ['br 'vc ok]] + gdeopt tgt 0 ar + [['label ok] ['or A A 1] ['st S 0 A] ['add IP IP (2 * W)] ['ld T IP 0] ['jmpr T]]))
   (gridacc tgt ar) (: S (greg tgt 'sp) (ar = 2 ? [['ld 'r8 S (wd tgt)] '(sar r8 1)] '((li r8 0))))
   (gridstart tgt ar starts ci cr) (ci = 0 && ar = 2 ? [['ld cr (greg tgt 'sp) 0] ['sar cr 1]] [['li cr (starts ci)]])
   (loopcode-gridn dims starts ar cnames invs invd fvars updates testexpr cmpop bound lim tgt)
    ; k=r7, acc=r8, counters r9.. through gr; f2..=consts, f8..=invariants, fvars next, the rest the DAG
    ; pool. a callee-saved counter spills, and is restored before the acc deopt
    (: D #dims  M #invs  N #fvars  SCR (greg tgt 'acc)
       cregs (rangeL 10 (10 + D))                                             ; outer->inner
       saved (filter (r \ r >= targets tgt 'kept) cregs)
       fenv (invs + fvars)
       cenv (map2 (\ nm r [nm [['cvtsi2sd 'f0 (gr r)]]]) cnames cregs)
       ht (htbl (fcc bound (fccl invd (fccl updates (fcc testexpr ())))) 2)
       derives (foldl (\ a p (a + cgFd tgt ht cenv >p + [['movsd (fr (8 + <p)) 'f0]])) () (map2 (\ i d (i . d)) (rangeL 0 M) invd))   ; inv i -> f(8+i)
       zerof (foldl (\ a j (a + [['xorpd (fr (8 + M + j)) (fr (8 + M + j))]])) () (rangeL 0 N))   ; fvar j -> f(8+M+j) = 0
       aenv (efold fenv 8 + ht)
       pool ([0 1] + rangeL (8 + M + N) 16)
       AR (vnall (testexpr . updates) () ())  rootv <AR  nn #(<>AR)
       dag (map (d \ <d = 'L && !(two? (clook <>d aenv)) && (gem? <>d || whole? <>d) ? ['K (<>d + 0.0) 0] d) <>AR)   ; a constant past f7
       W (slotsz tgt)
       AL (allocp dag rootv aenv nn pool 'movsd sseops W (\ v f (fconstr tgt v f)))  bodyc <AL  rg <>AL
       magr (peep rg <rootv 0)  breg (fr (hlook bound ht))
       (wsrc x) (two? x ? x ['r x])
       wbm (pmove (map (j \ [['r (8 + M + j)] (wsrc (peep rg (rootv (1 + j)) 0))]) (rangeL 0 N)) ['m (AL 2)])   ; a cycle's tmp: one slot past the spills
       (wb1 m) (: d <m s <>m (? (<d = 'm) [['stsd 'sp ((d 1) * W) (fr (s 1))]]
                                (<s = 'm) [['ldsd (fr (d 1)) 'sp ((s 1) * W)]]
                                [['movsd (fr (d 1)) (fr (s 1))]]))
       wb (foldl (\ a m (a + wb1 m)) () wbm)
       F (W * (AL 2 + (any (m \ <<m = 'm) wbm ? 1 0)))  fsub (0 < F ? [['sub 'sp 'sp F]] ())  fadd (0 < F ? [['add 'sp 'sp F]] ())   ; the spill frame
       iter (['(label itop) ['cmp 'r7 lim] '(br ge iesc)]                   ; while k<lim and (cmp mag bound)
             + bodyc + [['ucomisd (fr magr) breg] ['br (ucmpx cmpop) 'iesc]]
             + wb + '((inc r7) (jmp itop) (label iesc)))
       popsv (foldl (\ a r (a + [['pop (gr r)]])) () (rev saved))
       accb (['(adds r8 r8 r7) '(br vc cont)] + fadd + popsv + gdeopt tgt 0 ar + '((label cont)))
       cell (derives + zerof + '((li r7 0)) + iter + accb)
       (loop-nest ci body) (: cr (gr (cregs ci))  b (dims ci)                 ; outer->inner, single-step
          tp (intern ("lt" + show ci))  en (intern ("le" + show ci))
          inner (ci = (D - 1) ? body (loop-nest (ci + 1) body))
          (gridstart tgt ar starts ci cr + [['label tp] ['cmp cr b] ['br 'ge en]] + inner + [['inc cr] ['jmp tp] ['label en]]))
       pushsv (foldl (\ a r (a + [['push (gr r)]])) () saved)
       popsv2 (foldl (\ a r (a + [['pop (gr r)]])) () (rev saved))
       preload (foldl (\ a e (a + [['li SCR (fbits <e)] ['movqxr (fr <>e) SCR]])) () ht)
       (gridargs tgt ar + pushsv + fsub + preload + gridacc tgt ar + loop-nest 0 cell + fadd + popsv2 + [['mov SCR 'r8]]))
   ; --- the 2-wide packed grid kernel ---
   ; the innermost dim two cells at a time, lanes [c, c+1] packed per xmm; the escape test ands a
   ; per-lane mask into a sticky alive and `psubq count,alive` counts it (alive = -1). x86 only (sse2)
   (fr n)   (intern ("f" + show n))
   (gr p)   (intern ("r" + show (p - 1)))                                              ; a physical GPR encoding (>=8) -> its IR name (r10 -> r9 ..)
   (sseop op)  (op @ '+ 'addpd  '* 'mulpd  '- 'subpd  '/ 'divpd  'movupd)
   (sseops op) (op @ '+ 'addsd  '* 'mulsd  '- 'subsd  '/ 'divsd  'movsd)
   (ucmpx op) (op @ '<= 'above  '< 'ae  '>= 'be  '> 'below  ())             ; the exit cc after ucomisd: the inverse of the continue cmp
   ; allocp: cse plus linear scan, emitting through mv and opmap so one walk serves both kernels. a K leaf loads by kl
   ; where it is read; a dry pool spills the live value read furthest on to a W-byte slot at sp, or with W 0 answers ().
   ; answers [forms rg slots], a node in a slot held in rg as (m k)
   (allocp dag rv env n pool mv opmap W kl)
    (: rg {} own {} pl (pin {} 'p pool) sl (pin (pin {} 'f ()) 'n 0) dry (pin {} 0 0)
       (pop u) (: p (pl 'p) _ (pin pl 'p >p) <p)
       (push r) (pin pl 'p (r . pl 'p))
       (claim r i) (pin own r i, pin rg i r, r)
       (free r) (pin own r -1, push r)
       (nuse v i) (: (go j) (? (n <= j) (elem v rv ? n -1)
                               (: d (dag j) (opnode? d && (v = <>d || v = <>>d))) j
                               (go (j + 1)))
                     (go (i + 1)))
       (slot u) (: f (sl 'f) (two? f ? (pin sl 'f >f, <f) (: k (sl 'n) (pin sl 'n (k + 1), k))))
       ; a register for node i: the pool's, else the one whose value is read furthest on, that value to a slot; av stays
       (take av i) (? (two? (pl 'p)) [(pop 0) ()]
                      (W = 0) (pin dry 0 1, [<pool ()])
                      (: rs (filter (r \ -1 < peep own r -1 && !(elem r av)) (sort (keys own)))
                         r (foldl (\ b r (nuse (own r) i > nuse (own b) i ? r b)) <rs >rs)
                         k (slot 0)
                         _ (pin rg (own r) ['m k])
                         [r [['stsd 'sp (k * W) (fr r)]]]))
       ; v back in a register when a slot holds it
       (rl v av i) (rg v @ ('m k) (: t (take av i) _ (pin sl 'f (k . sl 'f)) _ (claim <t v) (<>t + [['ldsd (fr <t) 'sp (k * W)]])) ())
       (inreg v) (: x (rg v) (charm? x ? [x] ()))
       forms ((: (go i acc) (i = n ? acc
          (: nd (dag i)
             (? (<nd = 'L) (pin rg i (rgof <>nd env), go (i + 1) acc)
                (<nd = 'K) (: t (take () i) _ (claim <t i) (go (i + 1) (acc + <>t + kl <>nd (fr <t))))
                (: op <nd a <>nd b <>>nd
                   ca (rl a (inreg b) i)  cb (rl b (inreg a) i)
                   ra (rg a) rb (rg b)
                   adie (dies? a i dag rv n) bdie (dies? b i dag rv n)
                   t (adie ? [ra ()] (take [ra rb] i))  dst <t
                   _ (bdie && !(rb = dst) ? (free rb) 0) _ (claim dst i)
                   mvc (dst = ra ? () [[mv (fr dst) (fr ra)]])
                   (go (i + 1) (acc + ca + cb + <>t + mvc + [[(opmap op) (fr dst) (fr rb)]]))))))) 0 ())
       tail (rl <rv () n)                                                       ; the test root is read from a register
       (dry 0 ? () [(forms + tail) rg (sl 'n)]))
   (cmppd-imm op) (op @ '<= 2  '< 1  ())                                    ; the cmppd predicate: le / lt
   (grid2-ok? dims starts invs fvars updates testexpr cmpop bound)                       ; D<=2, M+N<=4 (f8..f11), <=2 inner consts (f2,f3), an even innermost trip
    (elem cmpop '(< <=) && #dims < 3 && whole? (last starts)
     && (last dims - last starts @ n (1 < n && 0 = n % 2))
     && #invs + #fvars < 5
     && #(htbl (fcc bound (fccl updates (fcc testexpr ()))) 2) < 3)
   ; gp: r0=scratch, r5=Ip (the deopt tail), r7=k, r8=acc, r9../r10..=the grid counters. xmm: f2,f3=consts,
   ; f4=count, f5=alive, f6=scratch, f8,f9=invariants, f10,f11=fvars, f0,f1,f12..f15 the DAG pool
   (loopcode-grid2 dims starts ar cnames invs invd fvars updates testexpr cmpop bound lim)
    (: D #dims  M #invs  N #fvars
       cregs (rangeL 10 (10 + D))  rinner (last cregs)  iir (gr rinner)                  ; bumped for lane1
       fenv (invs + fvars)
       cenv (map2 (\ nm r [nm [['cvtsi2sd 'f0 (gr r)]]]) cnames cregs)
       ht (htbl (fcc bound (fccl updates (fcc testexpr ()))) 2)                          ; only inner-recurrence consts -> f2,f3; derive consts inline
       breg (fr (hlook bound ht))  pred (cmppd-imm cmpop)
       idx (map2 (\ i d (i . d)) (rangeL 0 M) invd)
       d0 (foldl (\ a p (a + cgFd 'x64 ht cenv >p + [['movsd (fr (8 + <p)) 'f0]])) () idx)       ; lane0 -> low of f(8+i)
       d1 (foldl (\ a p (a + cgFd 'x64 ht cenv >p + [['unpcklpd (fr (8 + <p)) 'f0]])) () idx)    ; lane1 (counter+1) -> high
       derives (d0 + [['inc iir]] + d1 + [['dec iir]])
       zerof (foldl (\ a j (a + [['xorpd (fr (8 + M + j)) (fr (8 + M + j))]])) () (rangeL 0 N))
       aenv (efold fenv 8 + ht)
       pool ([0 1] + rangeL (8 + M + N) 16)
       AR (vnall (testexpr . updates) () ())  rootv <AR  dag <>AR  nn #dag
       AL (allocp dag rootv aenv nn pool 'movupd sseop 0 ())  bodyc <AL  rg <>AL   ; no packed spill: a dry pool answers (), the scalar kernel's
       magr (peep rg <rootv 0)
       wbm (pmove (map (j \ [['r (8 + M + j)] ['r (peep rg (rootv (1 + j)) 0)]]) (rangeL 0 N)) '(r 6))   ; f6 is free past maskc
       wb (foldl (\ a m (a + [['movupd (fr (<m 1)) (fr (<>m 1))]])) () wbm)
       maskc [['movupd 'f6 (fr magr)] ['cmppd 'f6 breg pred] '(andpd f5 f6) '(psubq f4 f5) '(movmskpd r0 f5)]
       iter (['(label itop) ['cmp 'r7 lim] '(br ge iesc)] + bodyc + maskc             ; while k<lim and any lane alive
             + '((test r0 r0) (br eq iesc)) + wb + '((inc r7) (jmp itop) (label iesc)))
       deopt (gdeopt 'x64 0 ar)
       accb ('((movqrx r0 f4) (adds r8 r8 r0) (br vc cont0)) + deopt                     ; acc += count.lane0
             + '((label cont0) (movhlps f6 f4) (movqrx r0 f6) (adds r8 r8 r0) (br vc cont1)) + deopt + '((label cont1)))   ; acc += count.lane1
       cell (derives + zerof + '((xorpd f4 f4) (pcmpeqd f5 f5) (li r7 0)) + iter + accb)   ; count=0; alive=ones; k=0
       (loop-nest ci body) (: p (cregs ci) cr (gr p) b (dims ci)               ; outer->inner; innermost steps by 2
          tp (intern ("lt" + show ci)) en (intern ("le" + show ci))
          inner (ci = D - 1 ? body (loop-nest (ci + 1) body))
          step  (ci = D - 1 ? [['add cr cr 2]] [['inc cr]])
          (gridstart 'x64 ar starts ci cr + [['label tp] ['cmp cr b] ['br 'ge en]] + inner + step + [['jmp tp] ['label en]]))
       preload (foldl (\ a e (a + [['li 'r0 (fbits <e)] ['movqxr (fr <>e) 'r0] ['unpcklpd (fr <>e) (fr <>e)]])) () ht)   ; broadcast each const [c,c]
       (atom? AL ? () (gridargs 'x64 ar + preload + gridacc 'x64 ar + loop-nest 0 cell + '((mov r0 r8)))))
   ; jitfgridn: the packed kernel where the shape fits (x86 only: neon has no movmskpd), else scalar; () where
   ; nif declines, answering its twin
   (jitfgridn lam cnames dims starts ar invs invd fvars updates testexpr cmpop bound lim tgt)
    (: pk (targets tgt 'packed && grid2-ok? dims starts invs fvars updates testexpr cmpop bound
             ? (loopcode-grid2 dims starts ar cnames invs invd fvars updates testexpr cmpop bound lim) ())
       prog (atom? pk ? (loopcode-gridn dims starts ar cnames invs invd fvars updates testexpr cmpop bound lim tgt) pk)
       tw (ev lam)  n (nif (emit (asmt tgt (prog + gridepi tgt ar))) tw ar)
       (n == tw ? () n))
   ; jitfgrid: the 2D mandelbrot-class signature onto the general kernel, D=2 over (px py), M=2 (cx cy)
   (jitfgrid lam pxn pyn cxd cyd fvars updates testexpr cmpop bound lim tgt)
    (jitfgridn lam '(px py) [pxn pyn] [0 0] 1 '(cx cy) [cxd cyd] fvars updates testexpr cmpop bound lim tgt)
   ; --- the auto-hook grid recognizer ---
   ; a float-recurrence grid nest read from source into jitfgrid's structure, else ():
   ;   (\ cx cy zx zy it (? (&& (it < LIM) (cmp TEST BOUND)) (mand ..updates.. (it + 1)) it)) under two counted loops
   (opd e i) (>e i)
   (classify ps args)                                               ; mand params vs recursive args -> (fvars updates invariants)
    (two? ps ? (: p <ps a <args r (classify >ps >args)
                  (? (a = p)       [<r <>r (p . (r 2))]            ; an invariant
                     (a = ['+ p 1]) r                              ; a counter
                                    [(p . <r) (a . <>r) (r 2)]))   ; an fvar and its update
               [() () ()])
   (posof k l i) (k = <l ? i (posof k >l (i + 1)))
   (grok glam mps mbody cbody gbody tgt)
    (: cond (opd mbody 0)  then (opd mbody 1)
       c2 (opd cond 1)  lim (opd (opd cond 0) 1)  cmpop <c2  testexpr (opd c2 0)  bound (opd c2 1)
       cl (classify mps >then)  fvars <cl  updates <>cl  invs (cl 2)
       pyn (opd (opd cbody 0) 1)  margs >(opd ((>(opd cbody 1)) 2) 1)
       cxd (margs (posof (invs 0) mps 0))  cyd (margs (posof (invs 1) mps 0))
       pxn (opd (opd gbody 0) 1)
       (2 = #invs && 2 = #fvars
          ? (jitfgrid glam pxn pyn cxd cyd fvars updates testexpr cmpop bound lim tgt) ()))
   ; --- the neutral-IR lanes ---
   ; greg: a role -> its abstract holo register
   (greg tgt role) (targets tgt role)
   (wd tgt) (targets tgt 'word)
   (ccof op)  (op @ '< 'lt  '<= 'le  '> 'gt  '>= 'ge  '= 'eq  ())
   (bitop op) (op @ '& 'and  '| 'or  '^ 'xor  ())

   ; fxir: param i from Sp[i], fixnum-guarded, untagged into acc
   (fxir tgt i) (: A (greg tgt 'acc) S (greg tgt 'sp) [['ld A S (wd tgt * i)] ['test A 1] '(br eq deopt) ['sar A 1]])
   ; arithir: acc = (the popped a) OP acc, overflow -> deopt
   (arithir tgt op) (: A (greg tgt 'acc) T (greg tgt 'tmp) SC (greg tgt 'scratch)
      (op @ '+ [['adds A A T] '(br vs deopt)]
            '- [['subs T T A] '(br vs deopt) ['mov A T]]
            '* [['mulo A A T SC 'deopt]]
            ()))
   (divir tgt op) (: A (greg tgt 'acc) T (greg tgt 'tmp) SC (greg tgt 'scratch)   ; the caller emits the /-by-0 guard
      (op @ '// [['div A T A]]  '% [['rem A T A SC]]  ()))
   ; divk: tmp / the literal k >= 2 by magic multiply (Hacker's Delight 10-1, signed 64-bit): q = mulh(n, M)
   ; (+ n when M < 0) >> s, + 1 for negative n so it truncates toward zero like idiv; % is n - q*k
   (divc? b) (charm? b && b >= 2)
   (magic k b) (: two63 ((b - 1) 2)  two64 (b 2)                                   ; b the word's bits
                anc (two63 - 1 - two63 % k)
                (go p q1 r1 q2 r2)
                 (: p1 (p + 1)
                    q1a (2 * q1) r1a (2 * r1)
                    q1b (r1a >= anc ? (q1a + 1) q1a) r1b (r1a >= anc ? (r1a - anc) r1a)
                    q2a (2 * q2) r2a (2 * r2)
                    q2b (r2a >= k ? (q2a + 1) q2a) r2b (r2a >= k ? (r2a - k) r2a)
                    delta (k - r2b)
                    (q1b < delta || (q1b = delta) && (r1b = 0) ? (go p1 q1b r1b q2b r2b)
                       (: M (q2b + 1) ((M >= two63 ? (M - two64) M) . (p1 - b)))))
                (go (b - 1) (two63 // anc) (two63 - (two63 // anc) * anc) (two63 // k) (two63 - (two63 // k) * k)))
   (pow2 k) ((: (go j) (? (j 2 < k) (go (j + 1)) (j 2 = k) j 0)) 1)                  ; k = 2^j -> j, else 0
   (divk tgt op k) (: A (greg tgt 'acc) T (greg tgt 'tmp) SC (greg tgt 'scratch) j (pow2 k) b (8 * wd tgt)
      (j ? ([['mov A T] ['sar A (b - 1)] ['shr A (b - j)] ['add A A T] ['sar A j]]               ; bias a negative n by k-1, then shift
            + (op @ '% [['shl A j] ['sub T T A] ['mov A T]] ()))
         (: m (magic k b) M <m s >m
            ([['li SC M] ['mulh A T SC]]
             + (M < 0 ? [['add A A T]] ())
             + (s > 0 ? [['sar A s]] ())
             + [['mov SC T] ['shr SC (b - 1)] ['add A A SC]]
             + (op @ '% [['li SC k] ['imul SC A SC] ['sub T T SC] ['mov A T]] ())))))
   ; cgir: an arith expr over params ps -> acc, operands on the machine stack, one shared deopt label.
   ; it reads every op by name, never shd: sound only while amble-ok? declines a frame that rebinds one
   (cgir tgt ps e)
    (: A (greg tgt 'acc) T (greg tgt 'tmp)
       (bin a b fin) (cgir tgt ps a + [['push A]] + cgir tgt ps b + fin)
       (? (elem e ps) (fxir tgt (argix e ps 0))
          (whole? e) [['li A e]]
          (e @ ('? _ _ _) (qrun e (q \ y \ el \ en \ [(cgir tgt ps q) [['cmp A 0] ['br 'le el]] (cgir tgt ps y) [['jmp en] ['label el]]])
                                 (x \ cgir tgt ps x))
               (op a b) (? (elem op '(+ - *))       (bin a b ([['pop T]] + arithir tgt op))
                           (elem op '(// %) && divc? b) (cgir tgt ps a + [['mov T A]] + divk tgt op b)
                           (elem op '(// %))        (bin a b ([['test A A] '(br eq deopt) ['pop T]] + divir tgt op))
                           (elem op '(& | ^))       (bin a b [['pop T] [(bitop op) A A T]])
                           (elem op '(< <= > >= =)) (bin a b [['pop T] ['cmp T A] ['set (ccof op) A]])
                           ())
               ())))
   ; deoptir: unwind the machine sp to the anchor, then tail-apply interp: arity 1 re-applies value[1]
   ; to the arg, arity>=2 enters value[2], its body, the saturated args already on Sp
   (deoptir tgt bodyp) (: AN (greg tgt 'anchor) IP (greg tgt 'ip) T (greg tgt 'tmp) W (wd tgt)
      [['label 'deopt] ['lea 'sp AN 0] ['ld T IP W] (bodyp ? ['lea IP T (2 * W)] ['mov IP T]) ['ld T IP 0] ['jmpr T]])
   (coreir tgt ps body deoptblk)
    (: AN (greg tgt 'anchor) S (greg tgt 'sp) A (greg tgt 'acc) IP (greg tgt 'ip) T (greg tgt 'tmp)
       ([['lea AN 'sp 0]] + cgir tgt ps body + [['adds A A A] '(br vs deopt) ['or A A 1] ['st S 0 A] ['add IP IP (2 * wd tgt)] ['ld T IP 0] ['jmpr T]] + deoptblk))
   ; a leaf by hand: ev compiles it, the thread lane glazes what ev wrote
   (jitir lam tgt)  (: f (ev lam) j (jitthread f tgt) (lit? j ? j f))
   (jitnir lam tgt) (jitir lam tgt)
   ; the leaf off the thread: threadir reads an entry as [arity node], and a node in the leaf
   ; grammar reads as the (\ p0 .. body) the leaf lane takes. 0 when it is not one
   (tleaf? n x) (x @ ('p i) (0 <= i && i < n)
                     ('k v) (charm? v)
                     ('o op [a b]) (elem op leafops && tleaf? n a && tleaf? n b)
                     ('c t a b) (tleaf? n t && tleaf? n a && tleaf? n b)
                     0)
   (tform ps x) (x @ ('p i) (ps i)
                    ('k v) v
                    ('o op as) (op . map (tform ps) as)
                    ('c t a b) ['? (tform ps t) (tform ps a) (tform ps b)]
                    0)
   (pnames n) (map (_ \ nom 0) ^n)
   ; a body that computes nothing, a param or a constant, runs faster than a native call
   (thleaf t) (: n (two? t ? (t 0) 0)
               (0 < n && elem <(t 1) '(o c) && tleaf? n (t 1) ?
                  (: ps (pnames n) ('\ . ps + [(tform ps (t 1))]))
                  0))
   ; an existing function glazed by the leaf lane, deopting to its own thread; 0 on decline
   (jitthread e tgt) (: l (thleaf (threadir e leafops))
                      (two? l ? (: ps (init >l)
                                 (nif (emit (asmt tgt (coreir tgt ps (last l) (deoptir tgt (#ps = 1 ? 0 1))))) e #ps))
                         0))

   ; --- the loop-body neutral IR ---
   ; cgvir: cgir's grammar for the loop lanes, which leave no free reg for an anchor, so a guard deopts
   ; inline: unwind the d pending pushes, then tail-apply value[1] to the arg still in Sp[0]. varld loads a var
   (deoptbody tgt d) (: A (greg tgt 'acc) IP (greg tgt 'ip)
      ((d > 0 ? [['add 'sp 'sp (slotsz tgt * d)]] ()) + [['ld A IP (wd tgt)] ['mov IP A] ['ld A IP 0] ['jmpr A]]))
   (ldeopt tgt d) (: ok (mint 0) ([['br 'vc ok]] + deoptbody tgt d + [['label ok]]))
   (zdeopt tgt d) (: ok (mint 0) ([['br 'ne ok]] + deoptbody tgt d + [['label ok]]))
   (fxvir tgt i d) (: A (greg tgt 'acc) S (greg tgt 'sp)
      ([['ld A S (wd tgt * i)] ['test A 1]] + zdeopt tgt d + [['sar A 1]]))
   (arithl tgt op d) (: A (greg tgt 'acc) T (greg tgt 'tmp) SC (greg tgt 'scratch) dl (mint 0) ok (mint 0)
      (op @ '+ ([['adds A A T]] + ldeopt tgt d)
            '* ([['mulo A A T SC dl]] + [['jmp ok] ['label dl]] + deoptbody tgt d + [['label ok]])   ; mulo sets no a64 flag, so it branches
            '- ([['subs T T A]] + ldeopt tgt d + [['mov A T]])
            ()))
   (divl tgt op d) (: A (greg tgt 'acc) T (greg tgt 'tmp) SC (greg tgt 'scratch)   ; a popped into tmp, b in acc
      ([['pop T] ['test A A]] + zdeopt tgt d + (op @ '// [['div A T A]]  '% [['rem A T A SC]]  ())))
   (cgvir tgt varld e d)
    (: A (greg tgt 'acc) T (greg tgt 'tmp)
       (bin a b fin) (cgvir tgt varld a d + [['push A]] + cgvir tgt varld b (d + 1) + fin)
       vl (varld e d)
       (? vl vl
          (whole? e) [['li A e]]
          (e @ ('? _ _ _) (qrun e (q \ y \ el \ en \ [(cgvir tgt varld q d) [['cmp A 0] ['br 'le el]] (cgvir tgt varld y d) [['jmp en] ['label el]]])
                                 (x \ cgvir tgt varld x d))
               (op a b) (? (elem op '(+ - *))       (bin a b ([['pop T]] + arithl tgt op d))
                           (elem op '(// %) && divc? b) (cgvir tgt varld a d + [['mov T A]] + divk tgt op b)
                           (elem op '(// %))        (bin a b (divl tgt op d))
                           (elem op '(& | ^))       (bin a b [['pop T] [(bitop op) A A T]])
                           (elem op '(< <= > >= =)) (bin a b [['pop T] ['cmp T A] ['set (ccof op) A]])
                           ())
               ())))
   ; --- the neutral-IR group lane ---
   ; mutually recursive first-order integer fns, each H a (label <name>) called by (call <name>). args
   ; ride the callee-saved bank beside the OVF anchor, and each H saves, loads and restores its own
   ; (a64 also lr). mov to or from sp is `lea`: the ORR mov reads XZR for reg 31
   (slotsz tgt) (targets tgt 'slot)
   (govf tgt)   (targets tgt 'ovf)                                           ; the OVF anchor
   (argregir tgt i) (targets tgt 'args i)
   (hsave tgt)  (targets tgt 'link ? ['(push lr)] ())
   (hrest tgt)  (targets tgt 'link ? ['(pop lr)] ())
   (saveargsir tgt k) (foldl (\ a i (bcat [a [['push (argregir tgt i)]]])) () (rangeL 0 k))
   (restargsir tgt k) (foldl (\ a i (bcat [a [['pop (argregir tgt ((k - 1) - i))]]])) () (rangeL 0 k))
   (loadargsir tgt k) (foldl (\ a i (bcat [a [['ld (argregir tgt i) 'sp (slotsz tgt * (2 * k - i))]]])) () (rangeL 0 k))   ; the passed arg at [sp + slotsz*(2k-i)]
   (garith tgt op) (: A (greg tgt 'acc) T (greg tgt 'tmp) SC (greg tgt 'scratch)   ; acc = (popped a) OP acc
      (op @ '+ [['adds A A T] '(br vs OVF)]
            '- [['subs T T A] '(br vs OVF) ['mov A T]]
            '* [['mulo A A T SC 'OVF]]
            ()))
   ; the reg/imm peephole: a param (already in an arg reg) or a small immediate combines with acc directly
   (pimm? x) (whole? x && (x < 0 ? (0 - x) x) <= 4095)                      ; an immediate every target adds, subs and compares directly
   (preg tgt ps x) (elem x ps && argregir tgt (argix x ps 0))
   (garith-r tgt op R) (: A (greg tgt 'acc) SC (greg tgt 'scratch)
      (? (op = '+) [['adds A A R] '(br vs OVF)]
         (op = '-) [['subs A A R] '(br vs OVF)]
         (op = '*) [['mulo A A R SC 'OVF]] ()))
   (garith-i tgt op imm) (: A (greg tgt 'acc)
      (op @ '+ [['adds A A imm] '(br vs OVF)]
            '- [['subs A A imm] '(br vs OVF)]
            ()))
   (flipc op) (op @ '< '>  '<= '>=  '> '<  '>= '<=  op)
   (deoptmn tgt bodyp) (: IP (greg tgt 'ip) T (greg tgt 'tmp) W (wd tgt)         ; bodyp: enter value[1]'s body (value[2], arity>=2)
      [['ld T IP W] (bodyp ? ['lea IP T (2 * W)] ['mov IP T]) ['ld T IP 0] ['jmpr T]])
   ; cggir: a group expr over params ps (in arg regs); syms are the group fns, the call targets. overflow
   ; and /-by-0 jump the shared OVF handler; the operand patterns are exact-arity, groupok?'s grammar
   (cggir tgt syms ps e)
    (: A (greg tgt 'acc) T (greg tgt 'tmp)
       (go x) (cggir tgt syms ps x)
       (? (elem e ps) [['mov A (argregir tgt (argix e ps 0))]]
          (whole? e) [['li A e]]
          (atom? e) ()
          (elem <e syms)
            (bcat [(gargsir tgt syms ps >e) [['call <e]] [['add 'sp 'sp (slotsz tgt * #>e)]]])
          (e @ (op a b)
            (? (elem op '(+ - *))
                 (: pa (preg tgt ps a) pb (preg tgt ps b)
                    (? pb                             (bcat [(go a) (garith-r tgt op pb)])   ; (E op p)
                       (pimm? b && !(op = '*))   (bcat [(go a) (garith-i tgt op b)])    ; (E op C)
                       (pa && elem op '(+ *))   (bcat [(go b) (garith-r tgt op pa)])   ; (p op E): commute
                       (pimm? a && op = '+)     (bcat [(go b) (garith-i tgt op a)])    ; (C + E): an imm `*` has no a64 form, so it stays generic
                       (bcat [(go a) [['push A]] (go b) [['pop T]] (garith tgt op)])))
               (elem op '(// %) && divc? b) (bcat [(go a) [['mov T A]] (divk tgt op b)])
               (elem op '(// %))
                 (bcat [(go a) [['push A]] (go b) [['test A A] '(br eq OVF) ['pop T]] (divir tgt op)])
               (elem op '(& | ^))
                 (bcat [(go a) [['push A]] (go b) [['pop T] [(bitop op) A A T]]])
               (elem op '(< <= > >= =)) (gcmpir tgt syms ps op a b @ [c cc] (bcat [c [['set cc A]]]))
               (op = 'mget) (: R (argregir tgt (argix a ps 0)) lp (mint 0) ht (mint 0) ms (mint 0) en (mint 0)    ; (mget MAP k): an applied map, a miss OVFs
                  (bcat [(go b) [['leax 'r10 A A 1 1] ['mov A R]] (relabel (mget-ir tgt A ()) lp ht ms en 'deopt)]))
               ())
            (op a b c)
            (? (op = '?)
                 (qrun e (q \ y \ el \ en \ [(gtestir tgt syms ps q el) (gkwith q (_ \ go y)) [['jmp en] ['label el]]]) go)
               (op = 'peep) (: R (argregir tgt (argix a ps 0)) inl (mint 0) endl (mint 0)   ; i unsigned-vs-len: out of range -> d, else the byte at [STR+i+2w]
                  (bcat [(go b)
                         [['ld T R (wd tgt)] ['cmp A T] ['br 'below inl] ['li A (whole? c ? c 0)] ['jmp endl] ['label inl] ['ldxb A R A 1 (2 * wd tgt)] ['label endl]]]))
               (op = 'pin) (: R (argregir tgt (argix a ps 0))                              ; (pin C i V): V's low byte at C's backing[i], answers C
                  (bcat [(go b) [['push A]] (go c)
                         [['pop T] ['ld 'r8 R (wd tgt)] ['stxb 'r8 T 1 (2 * wd tgt) A] ['mov A R]]]))
               (op = 'mget) (: R (argregir tgt (argix a ps 0)) lp (mint 0) ht (mint 0) ms (mint 0) en (mint 0)    ; (mget MAP k d): the raw value, a gap-miss -> d
                  (bcat [(go b) [['leax 'r10 A A 1 1] ['mov A R]] (relabel (mget-ir tgt A (whole? c ? c 0)) lp ht ms en 'deopt)]))
               (op = 'mput) (: R (argregir tgt (argix a ps 0)) lp (mint 0) ht (mint 0) ms (mint 0) en (mint 0)    ; (mput MAP k v): a grow-due miss -> OVF; answers the map
                  (bcat [(go c) [['push A]] (go b) [['leax 'r10 A A 1 1] ['mov A R]] (relabel (mput-ir tgt A R) lp ht ms en 'OVF) [['mov A R]]]))   ; v pushed as the spill mput-ir's (pop r8) takes
               ())
            (op a)
            (? (op = 'tally) (: R (argregir tgt (argix a ps 0)) [['ld A R (wd tgt)]])       ; the raw len at [STR+w]
               (op = 'two?) (: z (mint 0) en (mint 0)                                       ; total, since a non-chain reads 0
                  (bcat [(go a) [['test A 1] ['br 'ne z] ['ld T A 0] (reach tgt 'r8 0) ['cmp T 'r8] ['br 'ne z] ['li A 1] ['jmp en] ['label z] ['li A 0] ['label en]]]))
               (op = 'whole?) (bcat [(go a) [['test A 1] ['br 'eq 'OVF] ['li A 1]]])         ; a heap value (a big, a float, ..) deopts
               (op = 'cap) (bcat [(go a) (gkpair tgt a) [['ld A A (wd tgt)]]])                ; a non-chain deopts
               (op = 'cup) (bcat [(go a) (gkpair tgt a) [['ld A A (2 * wd tgt)]]])
               (op = 'ucar) (bcat [(go a) (gkpair tgt a) [['ld A A (wd tgt)] ['test A 1] ['br 'eq 'OVF] ['sar A 1]]])   ; ..and a non-fixnum car
               ())
            ())))
   ; the chain facts: a param a two? test above has proven a chain is read bare. gkn 0 holds them
   ; while the arm the test guards compiles; a group body binds no names, so none goes stale
   (gkwith q f) (q @ ('two? x) (nom? x ? (: o (peep gkn 0 ()) _ (pin gkn 0 (x . o)) r (f 0) _ (pin gkn 0 o) r) (f 0))
                     _ (f 0))
   (gkpair tgt a) (nom? a && elem a (peep gkn 0 ()) ? ()
                     [['test (greg tgt 'acc) 1] ['br 'ne 'OVF] ['ld (greg tgt 'tmp) (greg tgt 'acc) 0] (reach tgt 'r8 0)
                      ['cmp (greg tgt 'tmp) 'r8] ['br 'ne 'OVF]])
   ; gcmpir: a comparison's operands to flags -> [code cc], cc the condition that holds when it does
   (gcmpir tgt syms ps op a b)
    (: A (greg tgt 'acc) T (greg tgt 'tmp) pa (preg tgt ps a) pb (preg tgt ps b) (go x) (cggir tgt syms ps x)
       (? pb        [(bcat [(go a) [['cmp A pb]]]) (ccof op)]
          (pimm? b) [(bcat [(go a) [['cmp A b]]]) (ccof op)]
          pa        [(bcat [(go b) [['cmp pa A]]]) (ccof op)]                          ; (p op E): flags p-acc = a-b, cc kept
          (pimm? a) [(bcat [(go b) [['cmp A a]]]) (ccof (flipc op))]                   ; (C op E): b-a, flip cc
          [(bcat [(go a) [['push A]] (go b) [['pop T] ['cmp T A]]]) (ccof op)]))
   (ccnot c) (c @ 'lt 'ge  'ge 'lt  'le 'gt  'gt 'le  'eq 'ne  'ne 'eq  c)
   ; gtestir: q's code, branching to el when q fails; a comparison branches on its own flags
   (gtestir tgt syms ps q el)
    (q @ ((op a b) && elem op '(< <= > >= =)) (gcmpir tgt syms ps op a b @ [c cc] (bcat [c [['br (ccnot cc) el]]]))
         ('two? x) (bcat [(cggir tgt syms ps x) [['test (greg tgt 'acc) 1] ['br 'ne el] ['ld (greg tgt 'tmp) (greg tgt 'acc) 0]
                                                 (reach tgt 'r8 0) ['cmp (greg tgt 'tmp) 'r8] ['br 'ne el]]])
         _ (bcat [(cggir tgt syms ps q) [['cmp (greg tgt 'acc) 0] ['br 'le el]]]))
   ; tailir: a tail self-call's args into the arg regs. an arg that is its own param stays put; one no
   ; other changed arg reads computes straight into its reg, and when none is left so, the rest compute
   ; from the old regs, all but the last pushed, the last moved from acc
   (tailir tgt syms ps as Lbody)
    (: A (greg tgt 'acc)
       (rd? x nm) (x = nm || two? x && !(all (y \ !(rd? y nm)) x))
       (put i) (bcat [(cggir tgt syms ps (as i)) [['mov (argregir tgt i) A]]])
       (go ch) (: fr (filter (j \ all (i \ i = j || !(rd? (as i) (ps j))) ch) ch)
                  (? !(two? ch) [['jmp Lbody]]
                     (two? fr) (bcat [(put <fr) (go (filter (i \ !(i = <fr)) ch))])
                     (: rv (rev ch)
                        (bcat [(cats (map (i \ bcat [(cggir tgt syms ps (as i)) [['push A]]]) (rev >rv)))
                               (put <rv) (cats (map (i \ [['pop (argregir tgt i)]]) >rv)) [['jmp Lbody]]]))))
       (go (filter (i \ !(as i = ps i)) (rangeL 0 #ps))))
   (gargsir tgt syms ps as) (atom? as ? () (bcat [(cggir tgt syms ps <as) [['push (greg tgt 'acc)]] (gargsir tgt syms ps >as)]))
   ; per-site gensyms for the probe's fixed labels, so one probe IR splices N times into a group assemble
   (relabel ir lp ht ms en dp) (map (f \ map (x \ (x @ 'loop lp  'hit ht  'miss ms  'end en  'deopt dp  x)) f) ir)
   ; consir: a chain cell on the heap -> acc. the room guard runs first, so no GC fires mid-native; an even pointer is the
   ; value, so no putfix. r9/r10 are free scratch in the group ABI (args r3/r12-r14, anchor r11, acc r0, tmp r7, sp r1, hp r2, ip r5)
   (consir tgt) (: A (greg tgt 'acc) T (greg tgt 'tmp) S (greg tgt 'sp) HP (greg tgt 'hp) W (wd tgt)
      [['lea 'r9 HP (W * 11)] ['cmp S 'r9] '(br below OVF)                       ; room for 3w + an 8w margin
        (reach tgt 'r10 0) ['st HP 0 'r10]
        ['st HP W T] ['st HP (2 * W) A]                                          ; cap = the popped a, cup = b
        ['mov A HP] ['add HP HP (3 * W)]])
   ; cggvir: value mode -- e yields a love value (a heap pointer or a tagged scalar) in acc, not a raw int
   (cggvir tgt syms ps e)
    (: A (greg tgt 'acc) T (greg tgt 'tmp)
      (? (whole? e) [['li A (2 * e + 1)]]
         (elem e ps) (: R (argregir tgt (argix e ps 0)) [['leax A R R 1 1]])
         (atom? e) ()
         (elem <e syms) (cggir tgt syms ps e)                                   ; a value-group call already answers the value
         (e @ ('. a b) (bcat [(cggvir tgt syms ps a) [['push A]] (cggvir tgt syms ps b) [['pop T]] (consir tgt)])
              ('? _ _ _) (qrun e (q \ y \ el \ en \ [(gtestir tgt syms ps q el) (gkwith q (_ \ cggvir tgt syms ps y)) [['jmp en] ['label el]]])
                              (x \ cggvir tgt syms ps x))
              ())))
   ; cggtir: e in tail position. a tail self-call of matching arity lays its args in the arg regs (tailir) and
   ; jumps Lbody past save/load: the frame is reused. self only; a sibling tail-call stays a plain `call`
   (cggtir tgt syms ps e selfnm Lbody)
    (: A (greg tgt 'acc) k #ps
       (two? e && (<e = selfnm) && #>e = k ?
            (tailir tgt syms ps >e Lbody)
          (e @ ('? _ _ _) (qrun e (q \ y \ el \ en \ [(gtestir tgt syms ps q el) (gkwith q (_ \ cggtir tgt syms ps y selfnm Lbody)) [['jmp en] ['label el]]])
                                 (x \ cggtir tgt syms ps x selfnm Lbody))
               (cggir tgt syms ps e))))
   ; mkhir: one function. a value body (it conses) takes cggvir with no tco; an int body takes cggtir.
   ; an all-integer group on x64, a64 and rv64 runs on love's stack (lspark below); any other's frames ride
   ; the machine stack, which no yield keeps: a peer waiting at the countdown takes OVF, and the twin
   ; runs the call again (the group is rerun-safe), yielding at its first call. a call deeper than
   ; gdepth bytes below the outer's anchor deopts, so deep recursion runs on the heap stack
   gdepth 262144                                                                   ; well inside inle's 1 MiB kernel stack
   (mkhir tgt syms nm ps body)
    (: k #ps Lbody (mint 0) ls (peep gkn 1 0)
       (bcat [[['label nm]] (ls ? (lsroom tgt) [['lea 'r9 (govf tgt) (0 - gdepth)] ['lea 'r10 'sp 0] ['cmp 'r10 'r9] '(br below OVF)])
              (hsave tgt) (saveargsir tgt k) (loadargsir tgt k) [['label Lbody]] (fairck tgt 'r10 'r9 (ls ? (lspark tgt k) [['jmp 'OVF]]))
              (hasl body ? (cggvir tgt syms ps body) (cggtir tgt syms ps body nm Lbody))
              (restargsir tgt k) (hrest tgt) ['(ret)]]))
   ; the love-stack group (x64, a64 and rv64, an all-integer group): the machine sp rides love's stack below
   ; Sp, so a call keeps call/ret and the depth bound is the heap gap. no collection runs inside a group,
   ; so its raw words need hiding only at a yield: lspark copies the segment into a string, whose bytes
   ; the collector moves whole and never reads
   (lsroom tgt) [['lea 'r9 (greg tgt 'hp) (wd tgt * 4096)] ['lea 'r10 'sp 0] ['cmp 'r10 'r9] '(br below OVF)]
   (lsroomS tgt) [['lea 'r9 (greg tgt 'hp) (wd tgt * 4096)] ['cmp (greg tgt 'sp) 'r9] '(br below DEOPT)]   ; the outer's, on Sp
   ; the switch onto love's stack: sp to Sp aligned down to a slot, the machine sp pushed there, the
   ; anchor on it; a 16-byte slot keeps Sp's offset below it, tagged, in its second word
   (lsenter tgt) (: S (greg tgt 'sp)
      (slotsz tgt = 16 ? [['lea 'r10 'sp 0] ['and 'r9 S -16] ['lea 'sp 'r9 0] ['push 'r10] ['sub 'r9 S 'r9]
                           ['leax 'r9 'r9 'r9 1 1] ['st 'sp 8 'r9]]
                         [['lea 'r10 'sp 0] ['lea 'sp S 0] ['push 'r10]]))
   (lsorig tgt OV) (: S (greg tgt 'sp)                                              ; Sp again, off the anchor
      (slotsz tgt = 16 ? [['ld 'r9 OV 8] ['sar 'r9 1] ['lea S OV 16] ['add S S 'r9]] [['lea S OV (wd tgt)]]))
   ; the park by copy, in the binary (gpark.l's out/lib/gpark.h) at reach 14: a site pushes its args and
   ; calls it, its return riding the segment. it lays [sp, anchor slot] at Hp as a string, puts the
   ; machine state back, then [Ip, the string] above the fair resume frame, itself the base. at bb
   ; the outer's saves are made again and the string's words but its top slot laid back below the
   ; new anchor, and it returns; short of room there, the resume frame asks for it first. no room, no yield
   (lspark tgt k) (saveargsir tgt k + [(reach tgt 'r10 14) ['callr 'r10]] + restargsir tgt k)
   (gpark tgt) (: S (greg tgt 'sp) IP (greg tgt 'ip) T (greg tgt 'tmp) A (greg tgt 'acc) HP (greg tgt 'hp)
                  W (wd tgt) OV (govf tgt) ss (slotsz tgt) bb (mint 0) sk (mint 0)
                  l1 (mint 0) l2 (mint 0) l3 (mint 0) l4 (mint 0) rm (mint 0)
      ([['label 'gbase]] + hsave tgt
      + [['lea 'r10 'sp 0] ['lea 'r9 OV ss] ['sub 'r9 'r9 'r10]                      ; r9 = the segment's bytes
         ['lea T HP (3 * W)] ['add T T 'r9] ['cmp 'r10 T] ['br 'below sk]
         (reach tgt T 1) ['st HP 0 T] ['st HP W 'r9] ['lea A HP (2 * W)]              ; [str, len, words.., 0]
         ['label l1] ['cmp 'r9 0] ['br 'eq l2] ['ld T 'r10 0] ['st A 0 T] ['add 'r10 'r10 W] ['add A A W]
         ['sub 'r9 'r9 W] ['jmp l1] ['label l2] ['li T 0] ['st A 0 T] ['mov T HP] ['lea HP A W] ['mov A T]]
      + lsorig tgt OV + [['ld 'r10 OV 0] ['lea 'sp 'r10 0]]
      + restargsir tgt 4 + [['pop OV]] + hrest tgt
      + [['st S (-1 * W) A] ['st S (-2 * W) IP] ['sub S S (2 * W)]
         ['li T 1] ['st S (-3 * W) T] ['lar T bb] ['lar 'r10 'gbase] ['sub T T 'r10] ['leax T T T 1 1]
         ['st S (-2 * W) T] ['st S (-1 * W) 'r10] (reach tgt IP 12) ['sub S S (3 * W)] ['ld T IP 0] ['jmpr T]
         ['label bb] ['add S S W] ['ld A S W] ['ld 'r9 A W] ['lea 'r10 HP (16 * W)] ['add 'r10 'r10 'r9]
         ['cmp S 'r10] ['br 'ae rm]                                                    ; room for the segment and a margin, else
         ['shr 'r9 2] ['add 'r9 'r9 33] ['st S (-3 * W) 'r9] ['lar T bb] ['lar 'r10 'gbase] ['sub T T 'r10]  ; ask the fair resume for its words
         ['leax T T T 1 1] ['st S (-2 * W) T] ['st S (-1 * W) 'r10] (reach tgt IP 12) ['sub S S (3 * W)] ['ld T IP 0] ['jmpr T]
         ['label rm] ['ld IP S 0] ['add S S (2 * W)]]
      + hsave tgt + [['push OV]] + saveargsir tgt 4
      + lsenter tgt + [['lea OV 'sp 0]
         ['ld 'r9 A W] ['sub 'r9 'r9 ss] ['lea 'r10 OV 0] ['sub 'r10 'r10 'r9] ['lea 'sp 'r10 0] ['add A A (2 * W)]
         ['label l3] ['cmp 'r9 0] ['br 'eq l4] ['ld T A 0] ['st 'r10 0 T] ['add A A W] ['add 'r10 'r10 W]
         ['sub 'r9 'r9 W] ['jmp l3] ['label l4] ['label sk]]
      + hrest tgt + ['(ret)]))
   ; tally in the binary (gpark.l's out/lib/gpark.h) at reach 15, called by a site with A the value: A
   ; answers its tally for a fixnum, mint, chain, string or map, as love_count does; anything else comes
   ; back as it went, even, and the site drives tally. clobbers T, the anchor and scratch, no stack
   (gtally tgt) (: A (greg tgt 'acc) T (greg tgt 'tmp) X (greg tgt 'anchor) SC (greg tgt 'scratch) W (wd tgt)
                   ch (mint 0) lp (mint 0) dn (mint 0) st (mint 0) tb (mint 0) z (mint 0)
      [['test A 1] ['br 'ne z] ['ld X A 0]
       (reach tgt T 0) ['cmp X T] ['br 'eq ch]
       (reach tgt SC 1) ['cmp X SC] ['br 'eq st]
       (reach tgt SC 4) ['cmp X SC] ['br 'eq z]
       (reach tgt SC 2) ['cmp X SC] ['br 'eq tb]
       '(ret)
       ['label st] ['ld X A W] ['leax A X X 1 1] '(ret)
       ['label tb] ['ld X A (tab-len tgt)] ['leax A X X 1 1] '(ret)
       ['label z] ['li A 1] '(ret)
       ['label ch] ['li SC 0]                                                   ; T holds the chain's tag
       ['label lp] ['add SC SC 1] ['ld A A (2 * W)] ['test A 1] ['br 'ne dn] ['ld X A 0] ['cmp X T] ['br 'eq lp]
       ['label dn] ['leax A SC SC 1 1] '(ret)])
   ; mkouterir: the entry's outer -- anchor = sp, kind-guard and push the args, call H_entry, putfix + Continue.
   ; OVF restores sp from the anchor, abandoning the group's frames, then falls into deopt
   (mkouterir tgt k entry arity valt smask mmask bufmask cmask pmask)              ; valt: a value-typed entry stores acc as-is, with no putfix
    (: A (greg tgt 'acc) S (greg tgt 'sp) IP (greg tgt 'ip) T (greg tgt 'tmp) OVFR (govf tgt) ss (slotsz tgt)
       strk 1 mapk 2 bufk 6                                                            ; reach slots of the kind sentinels
       (pusharg1 i) (: o (wd tgt * i)
          (? (elem i cmask) [['ld A S o] ['push A]]                          ; a chain: raw, no guard -- two? is total and cap/cup deopt a non-chain inline
             (elem i smask || (elem i mmask || elem i bufmask))
               (: kind (? (elem i mmask) mapk (elem i bufmask) bufk strk)
                  [['ld A S o] ['test A 1] '(br ne OVF) ['ld T A 0] (reach tgt 'r8 kind) ['cmp T 'r8] '(br ne OVF) ['push A]])
             (elem i pmask)                                                     ; a point key: nom or mint, pushed raw -- word identity is its whole equality,
               (: pok (mint 0)                                                     ; and a charm deopts, since only interp knows the bridges like (2 = 2.0)
                  [['ld A S o] ['test A 1] '(br ne OVF)
                    ['ld T A 0] (reach tgt 'r8 3) ['cmp T 'r8] ['br 'eq pok]
                    (reach tgt 'r8 4) ['cmp T 'r8] '(br ne OVF) ['label pok] ['push A]])
             [['ld A S o] ['test A 1] '(br eq OVF) ['sar A 1] ['push A]]))
       pushargs (foldl (\ a i (bcat [a (pusharg1 i)])) () (rangeL 0 k))
       epi (valt ? [['st S 0 A] ['add IP IP (2 * wd tgt)] ['ld T IP 0] ['jmpr T]]
                 [['adds A A A] '(br vs DEOPT) ['or A A 1] ['st S 0 A] ['add IP IP (2 * wd tgt)] ['ld T IP 0] ['jmpr T]])
       ls (peep gkn 1 0)
       lsargs (foldl (\ a i (bcat [a [['ld A S (wd tgt * i)] ['test A 1] '(br eq OVF) ['sar A 1] ['push A]]])) () (rangeL 0 k))
       (ls ? (bcat [(lsroomS tgt) (hsave tgt) [['push OVFR]] (saveargsir tgt 4)             ; room before a word lands below Sp
                    (lsenter tgt) [['lea OVFR 'sp 0]] lsargs                                  ; the anchor holds the machine sp
                    [['call entry] ['add 'sp 'sp (ss * k)] ['ld 'r10 'sp 0] ['lea 'sp 'r10 0]] (restargsir tgt 4) [['pop OVFR]] (hrest tgt)
                    epi
                    [['label 'OVF] ['ld 'r10 OVFR 0] ['lea 'sp 'r10 0]] (restargsir tgt 4) [['pop OVFR]] (hrest tgt)
                    [['label 'DEOPT]] (deoptmn tgt (arity > 1))])
       (bcat [(hsave tgt) [['push OVFR]] (saveargsir tgt k) [['lea OVFR 'sp 0]] pushargs
              [['call entry] ['add 'sp 'sp (ss * k)]] (restargsir tgt k) [['pop OVFR]] (hrest tgt)   ; on a64 bl clobbers x30, the return address the outer tail-jumps onward with
              epi
              [['label 'OVF] ['lea 'sp OVFR 0]] (restargsir tgt k) [['pop OVFR]] (hrest tgt)
              [['label 'DEOPT]] (deoptmn tgt (arity > 1))])))
   ; jgir-ok?: does the group lane implement every op at the arity cggir lowers? the backstop for
   ; natjit, which has no recognizer. jgir-arity counts the head too; another arity would drop operands in silence
   jgir-arity {'+ 3 '- 3 '* 3 '// 3 '% 3 '& 3 '| 3 '^ 3 '< 3 '<= 3 '> 3 '>= 3 '= 3 '. 3
               '? 4 'peep 4 'pin 4
               'tally 2 'two? 2 'cap 2 'cup 2 'ucar 2 'whole? 2}
   (jgir-ops-ok? syms ps e)                                   ; ps: a param applied, (P k), is a map read
    (atom? e ? (gem? e || twin? e ? 0 1)                       ; a smooth-numeric leaf is out of the integer lane
       (: op <e
          n (jgir-arity op)
          ((elem op syms || elem op ps && #e = 2 || n && #e = n) && all (x \ jgir-ops-ok? syms ps x) >e)))
   ; the lane's copy of a def: a whole? test answers 1 there or deopts, so its else arm is dead in the lane --
   ; it runs in the interpreter, where the deopt takes the def as written
   ; (atom? x) is (? (two? x) 0 1), and a negated test swaps its arms; a chain's car as an arith or
   ; order operand is ucar, the fixnum it holds or a deopt
   (jgir-lane e) (? (atom? e) e
                    (#e = 4 && <e = '? && two? (e 1) && <(e 1) = 'whole? && #(e 1) = 2) ['? (jgir-lane (e 1)) (jgir-lane (e 2)) 0]
                    (#e = 2 && <e = 'atom?) ['? ['two? (jgir-lane (e 1))] 0 1]
                    (#e = 3 && elem <e '(+ - * // % & | ^ < <= > >=)) [<e (jucar (jgir-lane (e 1))) (jucar (jgir-lane (e 2)))]
                    (#e = 4 && <e = '?) (jneg ['? (jgir-lane (e 1)) (jgir-lane (e 2)) (jgir-lane (e 3))])
                    (map jgir-lane e))
   (jucar x) (two? x && 2 = #x && <x = 'cap ? ['ucar (x 1)] x)
   (jneg e) (e @ ('? ('? q 0 1) y n) ['? q n y]  ('? ('? q 1 0) y n) ['? q y n]  e)
   (jgir-lane-def d) (<d . jgir-lane >d)
   (jgir-ok? defs0 mp) (: defs (map jgir-lane-def defs0) syms (map (d \ <<d) defs)
      (all (d \ jgir-ops-ok? syms ><d >d) defs && jgir-kinds-ok? defs mp
       && !(any (d \ any (p \ elem p syms) ><d) defs)))                              ; a param named like a group fn shadows it: cggir would call the fn
   ; a deopt reruns the whole call from the entry, so the group's writes must come out the same twice:
   ; a blind write does, a write after a read of that same kind need not. maps alias across params,
   ; so a map's pin beside any map's read declines; a cask is only read through its own peep'd param
   (jhas? op e) (? (atom? e) 0 (<e = op) 1 (any (jhas? op) >e))
   (jgir-reach n defs) (: syms (map (d \ <<d) defs)
      (go seen) (: nx (dedup (seen + filter (s \ any (d \ elem <<d seen && jhas? s >d) defs) syms))
                   (#nx = #seen ? seen (go nx)))
      (filter (d \ elem <<d (go [n])) defs))
   (jgir-entry-ok? n defs mp) (jgir-rerun-ok? (jgir-reach n defs) mp)      ; a deopt reruns only the call that entered
   (jgir-rerun-ok? defs mp)
    (: info (jgir-info defs) km (jgir-kmaps info mp)
       (mapped? use) (any (i \ any (j \ elem 1 (jgir-kind km <i j) && use (i 2) (i 1 j)) (rangeL 0 (i 3))) info)
       (!(mapped? buse? && (mapped? puse? || mapped? ause?))
        && all (i \ all (j \ !(elem 2 (jgir-kind km <i j)) || !(puse? (i 2) (i 1 j))) (rangeL 0 (i 3))) info))
   ; the param kinds at the fixpoint: only the entry's slots are guarded, so every group call must hand a
   ; kinded slot a value of that same kind -- a param of the caller kinded alike (or a pin on one,
   ; which answers it), or a cell of a chain
   (jgir-info defs) (map (d \ (: nf <d [<nf >nf >d #>nf])) defs)          ; (name params body arity)
   ; kinds 0..4: string map cask chain point. a map is the tablet fact, mp, never a guess from use
   (jgir-kmaps info mp) (: k (map (u \ kfix u info) [suse? buse? cuse? nuse?]) [(k 0) mp (k 1) (k 2) (k 3)])
   (jgir-kind km nm j) (: ks0 (filter (k \ elem j (gsm nm (km k))) (rangeL 0 5))
      ks (elem 1 ks0 ? (filter (k \ k != 0 && k != 2) ks0) ks0)                 ; a map's peep and pin are its own
      (elem 3 ks ? (filter (k \ k != 4) ks) ks))                            ; a chain-used param is never a point
   (jgir-kinds-ok? defs mp)
    (: info (jgir-info defs) km (jgir-kmaps info mp) syms (map cap info)
       (cellv? a) (two? a && elem <a '(cap cup .))
       (argp a) (? (two? a && <a = 'pin) <>a a)          ; (pin P ..) answers P
       (argok? f fp g j a0) (: kg (jgir-kind km g j) a (argp a0)
          (? (elem a fp) (kg = jgir-kind km f (posof a fp 0))
             (atom? kg) 1
             (all (k \ k >= 3) kg && cellv? a)))
       (callok? f fp e) (? (atom? e) 1
          (: g <e as >e
             ((!(elem g syms) || all (j \ argok? f fp g j (as j)) (rangeL 0 #as))
              && all (callok? f fp) as)))
       (pok? f fp body j) (: ks (jgir-kind km f j) P (fp j)                    ; a map has no raw tally, and only a map applies
          (elem ks ['() '(0) '(0 2) '(1) '(3) '(4)] && (ks = '(1) ? !(tuse? body P) !(ause? body P))))
       (all (i \ (: f <i fp (i 1)
                     (all (j \ pok? f fp (i 2) j) (rangeL 0 #fp) && callok? f fp (i 2)))) info))
   ; the (def.. entry) tail the deopt fallback re-evaluates
   (jgir-lrf entry ds) (atom? ds ? [entry] (: d <ds (<d . (>d . jgir-lrf entry >ds))))
   ; jitgroupir: defs are ((nameform . body) ..), the entry is the group's value, the deopt fallback (ev <group>).
   ; mp: the params the tablet fact makes maps, (name . indices) per fn
   (jitgroupir defs entry tgt) (jitgroupirm defs entry tgt ())
   (jitgroupirm defs entry tgt mp) (jitgroupirx defs entry tgt (ev-run (': . jgir-lrf entry defs)) mp)
   ; the deopt copies, one compile for the group: name -> its interpreted fn
   (jgir-copies ds) (: ns (map (d \ two? <d ? <<d <d) ds)
                       fs (ev-run (': . jgir-lrf (jgir-all ns) ds))
                       (jgir-cps ns fs {}))
   (jgir-all ns) (two? ns ? ['. <ns (jgir-all >ns)] ())                ; the body: every fn, as a list
   (jgir-cps ns fs t) (two? ns ? (jgir-cps >ns >fs (pin t <ns <fs)) t)
   ; the lane's map ops: a map param's peep, pin and application, in the lane's copy only
   (mlane M e) (? (atom? e) e
                  (4 = #e && elem <e '(peep pin) && elem (e 1) M) [(<e = 'peep ? 'mget 'mput) (e 1) (mlane M (e 2)) (mlane M (e 3))]
                  (2 = #e && elem <e M) ['mget <e (mlane M (e 1))]
                  (map (mlane M) e))
   ; jitgroupirx takes the deopt target directly: the natjit hook passes the bytecode twin `e`, so a group-bearing
   ; closure native-backs without re-entering the evaluator mid-ala
   (jitgroupirx defs0 entry tgt deopt mp)
    (: _ (pin gkn 0 ())                                                   ; no chain fact outlives its compile
       defs (map jgir-lane-def defs0)
       km (jgir-kmaps (jgir-info defs) mp)
       parse (map (d \ (: nf <d M (filter (P \ elem 1 (jgir-kind km <nf (posof P >nf 0))) >nf)
                         [<nf >nf (mlane M >d)])) defs)                             ; (name params body) per fn
       syms (map cap parse)
       efn (gfind (f \ (<f = entry)) parse)  eps (efn 1)  eb (efn 2)  k #eps
       ord (efn . filter (f \ !(<f = entry)) parse)                      ; the entry first, so H_entry sits right after the outer
       valt (hasl eb)
       (kmask i) (filter (j \ elem i (jgir-kind km entry j)) (rangeL 0 k))
       smask (kmask 0)
       mmask (kmask 1)
       bufmask (kmask 2)
       cmask (kmask 3)
       pmask (kmask 4)
       _ (pin gkn 1 (elem tgt '(x64 a64 rv64) && !valt && all (f \ !(hasl (f 2))) parse
                     && all (f \ all (j \ !(two? (jgir-kind km <f j))) (rangeL 0 #(f 1))) parse))
       outer (mkouterir tgt k entry k valt smask mmask bufmask cmask pmask)
       Hs (foldl (\ a f (bcat [a (mkhir tgt syms <f (f 1) (f 2))])) () ord)
       (nif (emit (assemble tgt (bcat [outer Hs]) 'bytes)) deopt k))
)
; auto -- rebind `ev` so a qualifying closure compiles to native with no verb and no annotation, =/show-identical to
; its source; anything else falls through to the base interpreter. every recognizer is exact-arity: (+ x 1 2) is a tower.
; ev stays 1-arg, so the loader's `(ev 'ev r)` survives the rebind, and the jits call the captured base-ev, never ev.
; every name reaches by (cite 'glaze 'k), none touches the book
(: sfuel {})   ; autospec's unfold fuel and hot names; a global, since a sibling-captured value-local misses in the hatched ev
(: glaze-loaded? (lit? (cite 'glaze))   ; read before this load defglobs anything: `glaze` registered means the baked glaze is installed
   ; the registry, never `book`: a woken image has `book` sealed away
   base-ev (: G (cite 'glaze) (G ? (G 'base-ev) ev))   ; on a re-load ev is auto-ev already, so read it out of the module, else autospec's fold re-enters the glaze
   ev-lower (cite 'guts 'ev-lower)  ev-run (cite 'guts 'ev-run)   ; auto-ev lowers once, ahead of its source passes
   arch love-arch                         ; a row of targets; glaze loads only on these
   ; the emitter's expression grammar over var v, exact arity: (+ x 1 2) is a tower, not x + 1
   (exprp e v) (? (e = v) 1  (charm? e) 1  (atom? e) 0
                  (e @ (op a b) (elem op '(+ - * // % & | ^ < <= > >= =) && exprp a v && exprp b v)
                       ('? c a b) (exprp c v && exprp a v && exprp b v)
                       0))
   (distinctp l) (l @ (a . u) (!(elem a u) && distinctp u) 1)
   ; --- the loops off the thread: an outer of one param n that calls a lambda G over the frame
   ;     (n v0..vk), n passed along and the inits constants; G's body (? T (G n U0..Uk) R), its
   ;     self call known by identity. the letrec's (\ a a) wrapper reads through
   (thspine x) (: (go x acc) (x @ ('a f as) (go f (as + acc)) [x acc]) (go x ()))
   (thid? h) (h @ ('k v) (: t (threadir v leafops) (two? t && t 0 = 1 && t 1 = ['p 0])) 0)
   (thcall h as) (thid? h && two? as ? (: s (thspine <as) (thcall <s (s 1 + >as))) [h as])
   ; [n vars updates test result inits], forms over p0 .. pk, or 0
   (thloop t)
    (!(two? t && t 0 = 1) ? 0
       (: s (thspine (t 1))  sp (thcall <s (s 1))  as (sp 1)
          G ((sp 0) @ ('k v) v 0)
          tg (G ? (threadir G leafops) 0)
          n (two? tg ? (tg 0) 0)
          (!(1 < n && n < 5 && #as = n && as 0 = ['p 0] && all (a \ a @ ('k c) (charm? c) 0) >as) ? 0
             ((tg 1) @ ('c T S R)
              (: ss (thspine S)  us (ss 1)
                 (((ss 0) @ ('k v) (v == G) 0)
                  && #us = n && us 0 = ['p 0]
                  && (T @ ('o cmp _) (elem cmp '(< <= > >= =)) 0)
                  && tleaf? n T && all (tleaf? n) >us && tleaf? n R ?
                    (: ps (pnames n)
                       [<ps >ps (map (tform ps) >us) (tform ps T) (tform ps R) (map (a \ (a 1)) >as)])
                    0))
              0))))
   ; the counted sum inside it, as [B I op cmp]
   (thcount l)
    (l @ [N [I A] [U1 [op A2 B]] [cmp I2 N2] R [i0 z2]]
       (U1 = ['+ I 1] && A2 = A && I2 = I && N2 = N && R = A && i0 = 0
        && elem op '(+ *) && z2 = foldinit op && exprp B I ?
          [B I op cmp] 0)
       0)
   ; --- call-out loop: the counted sum's shape, with the per-step term a call (F ARG) rather than arithmetic.
   ; answers (F op i ARG); the caller resolves F and compiles ARG for jitcalloutx
   (calloutinfo lam)                                                    ; the one param means F is free, hence a global
    (lam @ ['\ N [[': [GO I A] ['? [cmp I N] [GO ['+ I 1] [op A [F ARG]]] A]] 0 z2]]
          (nom? N && nom? GO && nom? I && nom? A && I !== A
           && elem cmp '(< <= > >= =)
           && elem op '(+ *) && z2 = (foldinit op)
           && nom? F && F !== I && F !== A && F !== N && exprp ARG I
           ? [F op I ARG] 0)
          0)
   ; --- the same sum-over-(F i), with F and the bound N read from the [imps args] frame instead of baked:
   ; a captured import (ala prepends the imp) or a genuine multi-arg. answers (Fidx Nidx op ARG).
   (calloutinfo-frame lam)
    (: ps (init >lam)
       ((last >lam) @ [[': [GO I A] ['? [cmp I N] [GO ['+ I 1] [op A [F ARG]]] A]] 0 z2]
          (two? lam && <lam = '\ && 1 < #ps && all nom? ps && distinctp ps
           && nom? GO && nom? I && nom? A && I !== A
           && elem cmp '(< <= > >= =)
           && elem op '(+ *) && z2 = (foldinit op)
           && elem N ps && N !== I && N !== A
           && nom? F && elem F ps && F !== I && F !== A && F !== N
           && exprp ARG I
           ? [(posof F ps 0) (posof N ps 0) op ARG] 0)
          0))
   (njit-loop B cv op cmp interp) (nif (emit (loopcode B cv op cmp arch)) interp 1)
   ; interp is the loop's own thread, what show and = read the native back through
   (njit-loop-n nv vars updates test result inits interp)
    (nif (emit (loopcode-n nv vars updates test result inits arch)) interp 1)
   ; --- float-result leaf (\ x <fexpr>): boxes a gem. native cvtsi2sd's the param at every use, where the interpreter keeps an
   ;     int subexpression exact until a float forces it ((x * 3) + 1.5 diverges at 2^53+1), so allsafe rejects the param inside an I-typed compound
   (fty e v) (? (e = v) 'I  (gem? e) 'F  (charm? e) 'I
                (e @- 0
                 [('+ || '- || '*) a b]
                  (: ta (fty a v) tb (fty b v)
                   (? (ta = 0 || tb = 0) 0 (ta = 'F || tb = 'F) 'F 'I))
                 ['/ a b]                                              ; int/int is value-dependent -> reject
                   (: ta (fty a v) tb (fty b v)
                      (? (ta = 0 || tb = 0) 0 (ta = 'F || tb = 'F) 'F 0))))
   (allsafe e v) (? !(occurs? v e) 1  (atom? e) 1  (fty e v = 'I) 0
                    (allsafe <>e v && allsafe <>>e v))
   (qualfr ['\ v body]) (nom? v && fty body v = 'F && allsafe body v)
   ; --- the grid nest, D-dimensional: a letrec of D counted-loop defs wrapping a float recurrence under an (&& (it < LIM)
   ;     (cmp TEST BOUND)) escape test, the outermost driven by a trailing (driver 0 ..). M invariants + N float-vars <= 6, the xmm budget
   (anat-defs bs) (atom? >bs ? [() <bs]             ; a : binding list -> (pairs body); pairs = ((nameform . body)..)
                     (: r (anat-defs >>bs)
                        [((<bs . <>bs) . <r) <>r]))
   ; the float DAG reads every compound as (op a b) and every leaf as a float var or a number: a recurrence still
   ; spelling re, im or a call, or reading its counter, is not one
   (anat-fop? vs e) (atom? e ? (gem? e || whole? e || elem e vs)
                       (e @ [op a b] (elem op '(+ - * /) && anat-fop? vs a && anat-fop? vs b) 0))
   (afind pred l) (? (atom? l) () (pred <l) <l (afind pred >l))
   ; the recurrence pair: a (? (? A _ A) (SELF ..) ..), a lowered &&, whose then-branch self-calls (head = its own name)
   (anat-rec? p) (: nm <<p
                    (>p @ ['? ['? a _ b] then _] (a = b && two? a && two? then && <then = nm)
                          0))
   ; anat-callee: the next-inner fn a loop def calls, or () off the loop shape; the outermost loop is the one no other loop names
   (anat-callee q)
    (>q @ ['? _ (then @ (_ . t)) _] (last t @ ['+ _ (a . _)] a))
   ; loopchain: walk loopnm's pair recording (cnt N rec-args) down innercall's head to the recurrence recnm, outer->inner;
   ; () on any mismatch, so autonat bails to the unchanged form
   (loopchain loopnm pairs recnm)
    (afind (q \ <<q = loopnm) pairs @
     (_ . ['? ['< cnt bnd] (then @ (_ . t)) _])
      (last t @ ['+ _ (ic @ (a . u))]
       (a @ ^recnm [[cnt bnd u]]                    ; innermost: the recurrence call's args
        (: rest (loopchain a pairs recnm)
         (two? rest ? ([cnt bnd ()] . rest))))))
   ; the shape the native assumes, else the nest declines: each loop steps its counter by 1, passes the rest through
   ; and adds its inner call to its last param, the acc; an inner call passes the counters by name, starts its
   ; callee's counter at a literal and its acc at 0, and the recurrence's fvars and counter at 0, its own self-call
   ; stepping only that counter
   (all2 f a b) (two? a ? (f <a <b && all2 f >a >b) 1)
   (anat-rec-ok? recps sargs it) (#sargs = #recps
      && all2 (r \ a \ r = it ? (a = ['+ it 1]) (a != ['+ r 1])) recps sargs)
   (anat-call-ok? q args ps pacc)
    (>q @ ['? ['< cnt _] _ acc]
     (#args = #><q && all2 (r \ x \ (? (r = cnt) (whole? x) (r = acc) (x == 0) (x = r && r != pacc && elem r ps))) ><q args) 0)
   (anat-shape? q pairs recp it fvars)
    (: nm <<q ps ><q acc (last ps)
     (>q @ ['? ['< cnt bnd] (^nm . sargs) ^acc]
      (whole? bnd && #sargs = #ps
       && all2 (p \ s \ p = cnt ? (s = ['+ cnt 1]) (p = acc || s = p)) ps sargs
       && (last sargs @ ['+ ^acc (a . args)]
           (a = <<recp ? (#args = #><recp && all2 (r \ x \ elem r fvars ? (x = 0) (r = it ? (x == 0) 1)) ><recp args)
              (: q2 (afind (p \ <<p = a) pairs)
                 (two? q2 && anat-call-ok? q2 args ps acc && anat-shape? q2 pairs recp it fvars)))
           0))
      0))
   ; each inner loop's start, read off the call that enters it, outer->inner
   (anat-starts q pairs recnm)
    (>q @ ['? _ (_ . sargs) _]
     (last sargs @ ['+ _ (a . args)]
      (a = recnm ? () (: q2 (afind (p \ <<p = a) pairs) (args (posof (>q2 1 1) ><q2 0) . anat-starts q2 pairs recnm)))
      ())
     ())
   ; rebuild a : binding list, the outermost loop bound to the native, a value no binding of the form can respell
   (anat-rebind bs outernm ng)
    (atom? >bs ? bs
     (: nm <bs (two? nm && <nm = outernm ? (outernm . ng . >>bs) (nm . <>bs . anat-rebind >>bs outernm ng))))
   ; the twin: the binding list answering the outermost loop, applied to that loop's own params
   (anat-drive bs outer) (atom? >bs ? [<outer] (<bs . <>bs . anat-drive >>bs outer))
   (anat-lam ps body) (atom? ps ? body ['\ <ps (anat-lam >ps body)])
   (anat-twin bs outer) (anat-lam >outer ((': . anat-drive bs outer) . >outer))
   ; --- autogroup: the maximal closed subset of a `:`'s mutually-recursive arithmetic fns (groupok?'s fragment; a fn calling
   ;     out drops, with its callers), each binding rewritten to its own native while the calls among the group stay in the buffer
   ; --- lambda-lifting: a body ((: (g q..) GBODY) inits..) lifts g to a top-level (g' FV.. q..), FV the enclosing params free
   ;     in GBODY threaded through g's self-calls, the body becoming (g' FV.. inits..). one level only
   (occurs? s e) (two? e ? (foldl (a \ x \ a || occurs? s x) 0 e) (e = s))
   ; s read under no lambda, so before a let's later pins; a let rebinding s reads it so up to its own first row
   (sbare s e) (? (e = s) 1 (atom? e) 0 (<e = '\) 0
                  (<e = ':) (: rows (slrows >e) (any (r \ dkname <r = s) rows ? (searly s rows) (any (sbare s) >e)))
                  (any (sbare s) e))
   (searly s rows) (two? rows && (!(two? <<rows) && sbare s ><rows || dkname <<rows != s && searly s >rows))
   (soearly s rows) (two? rows && (occurs? s ><rows || dkname <<rows != s && soearly s >rows))   ; any read, a closure's too
   ; (g A..) -> (gn fv.. A..) and a bare g its partial, through dren: no binder captures fv or rebinds g. gn is a mint, so
   ;   dflat splices only the heads the substitution laid
   (scval gn fv) (two? fv ? (gn . fv) gn)
   (dflat gn x) (? (atom? x || dquote? x) x (: y (map (dflat gn) x) (two? <y && <<y = gn ? (<y + >y) y)))
   (subst-call g gn fv e) (dflat gn (dsub g (scval gn fv) e))
   ; a define ((g q..) . B) hoisted as ((gn fv.. q'..) . B'), its params bound over B as ev binds them
   (subst-def g gn fv pr) (: r (dsubrow [(g . scval gn fv)] pr) ((gn . fv + ><r) . dflat gn >r))
   (named-let? e) (two? e && (: nl <e                                                      ; e = ((: (g q..) GBODY) inits..)
                      (two? nl && <nl = ': && two? >nl
                       && (: gnf <>nl
                             (two? gnf && nom? <gnf && 1 < #gnf && all nom? >gnf && distinctp >gnf
                              && two? >>nl && atom? >>>nl               ; (: (g q..) GBODY), body-less (one binding)
                              && #>e = #>gnf)))))                       ; inits arity == g's arity
   (subst-sym nm val e) (? (e = nm) val (dquote? e) e (two? e) (map (x \ subst-sym nm val x) e) e)   ; symbol nm -> val in e; a quote is data
   ; norm-let: (: aux.. (g q..) GBODY (g inits..)) -> the named-let ((: (g q..) GBODY[aux inlined]) inits..) lift handles. the
   ; aux values close against each other left to right and every use is a copy, so only a dcheap? value goes: a call would recompute per use
   (auxclose aps) (foldl (\ acc ap ((<ap . dren acc acc >ap) . acc)) () aps)      ; each value closed over the auxes before it
   (auxinl aps x) (: env (auxclose aps) (dren env env x))                           ; at once, so an inlined value is never substituted again
   (norm-let body)
    (!(two? body && <body = ': && !(atom? >body)) ? body
       (: parsed (anat-defs >body) pairs <parsed result <>parsed
          fnps (filter (pr \ two? <pr) pairs) auxps (filter (pr \ !(two? <pr)) pairs)
          (? !(1 = #fnps && two? result) body                                         ; exactly one local fn + a call result
             !(all (dcheap? * cup) auxps) body
             (: g <<<fnps q ><<fnps gbody ><fnps
                (!(<result = g && #>result = #q) ? body            ; result must be (g inits..) matching arity
                   (: inl (auxinl auxps)                                             ; inline every aux name -> its closed value,
                      gl (inl ('\ . q + [gbody]))                                    ; in gbody as a lambda over q, so g's own params stay g's
                      ([': (g . init >gl) (last gl)] . map inl >result)))))))
   (lift-pair p)                                                                                  ; (nameform . body) -> (rewritten-pair newdefs)
    (: nf <p pb0 (norm-let >p)
       gd (two? pb0 && 4 = #pb0 && <pb0 = '? && two? (pb0 1) && <(pb0 1) == whole?)   ; (? (whole? N) LOOP TWIN), jotin's guard by its value: the loop lifts
       pbody (gd ? (norm-let (pb0 2)) pb0)
       (!(two? nf && nom? <nf && 1 < #nf && named-let? pbody) ? [p ()]
          (: F <nf P >nf  nl <pbody inits >pbody
             gnf <>nl g <gnf q >gnf GBODY <>>nl
             gn (nom 0)
             fv (filter (pp \ occurs? pp GBODY && !(elem pp q)) P)                        ; enclosing params free in gbody
             call (gn . fv + inits)
             [(nf . (gd ? ['? (pb0 1) call (pb0 3)] call))
               [(subst-def g gn fv (gnf . GBODY))]])))
   (unpair ps body) (atom? ps ? [body] (: pr <ps (<pr . (>pr . unpair >ps body))))    ; pairs + body -> a : binding list
   (lift form)
    (!(two? form && <form = ': && two? >form) ? form
       (: parsed (anat-defs >form) pairs <parsed body <>parsed
          results (map lift-pair pairs)
          allpairs (foldl (a \ r \ a + (<r . <>r)) () results)                       ; each lifted def right behind its fn: a later value binding may call it
          hasbody (1 = #>form % 2)
          (': . (hasbody ? (unpair allpairs body) (cbflat allpairs)))))
   ; --- plift: hoist a read-only self-loop out of a nested `:` to the top level, its captures as leading params -- the case
   ;     lift can't reach, a read loop among allocating siblings that stay interpreted. no roalloc head, no sibling call
   roalloc '(pin pull . tablet hash cask say pour jug tap put puts putc putn putx flush dot see sip slurp sound read reads load rand randf twirl catch scare ev)   ; a `_`-bound one is an effect that must not be dropped or hoisted
   (uses-head? hs e) (two? e ? (elem <e hs || foldl (a \ x \ a || uses-head? hs x) 0 >e) 0)
   (fnpair? pr) (: nf <pr (two? nf && nom? <nf && 1 < #nf && all nom? >nf && distinctp >nf))  ; (g q..) define-sugar
   (roloop? pr sibs) (: g <<pr body >pr
      (fnpair? pr && occurs? g body && !(uses-head? roalloc body)
       && !(any (s \ s != g && occurs? s body) sibs)))
   ; --- write-loop: a read-modify-write self-loop (g i) (? COND (: k.. _ (pin H k V) (g STEP)) H) over a captured map, hoisted
   ;     with (pin H k V) threaded into the call's H slot and base H -> 0 (native answers a fixnum): sound only where H's result is discarded, bumpok?'s job
   (wmaph pr sibs) (: g <<pr body >pr                                                   ; the captured map H, else ()
      (!(fnpair? pr && occurs? g body && !(any (s \ s != g && occurs? s body) sibs)
           && two? body && <body = '? && 4 = #body) ? ()
         (: THEN (opd body 1) BASE (opd body 2)
            (!(nom? BASE && two? THEN && <THEN = ': && two? >THEN) ? ()
               (: pp (anat-defs >THEN) binds <pp call <>pp
                  pinpr (afind (b \ (: v >b (two? v && <v = 'pin && 4 = #v && <>v = BASE))) binds)
                  (two? pinpr
                   && all (b \ b = pinpr || !(uses-head? roalloc >b)) binds   ; the only effect is that one pin
                   && two? call && <call = g ? BASE ()))))))
   (wthread g gn fv H pr) (: body >pr COND (opd body 0) THEN (opd body 1)                    ; the tablet fact makes H a map
      pp (anat-defs >THEN) binds <pp call <>pp
      pinpr (afind (b \ (: v >b (two? v && <v = 'pin && <>v = H))) binds)
      pv >pinpr K (opd pv 1) V (opd pv 2)
      others (filter (!= pinpr) binds)
      inl (auxinl others)
      nc (map (x \ x = H ? ['pin H (inl K) (inl V)] x) (subst-call g gn fv call))          ; pin answers H
      ['? (subst-call g gn fv COND) nc 0])
   (other-use? nm self ipairs ibody) (occurs? nm ibody || any (pr \ !(pr = self) && occurs? nm >pr) ipairs)
   (bumpok? g defpr ipairs ibody)                                                                ; every (g ..) call but g's def is a discarded whole-binding value
    (!(occurs? g ibody)
     && all (pr \ pr = defpr || !(occurs? g >pr)
                   || !(fnpair? pr)
                      && (: v >pr (two? v && <v = g))
                      && !(other-use? <pr pr ipairs ibody)) ipairs)
   (subst-pairs g gn fv pairs) (map (pr \ (: r (dsubrow [(g . scval gn fv)] pr) (<r . dflat gn >r))) pairs)   ; (g A..) in every pair
   (plift-fn Fpair)                                                                               ; ((F P..) . FBODY) -> `(Fpair' newdefs)
    (: nf <Fpair FBODY0 >Fpair
       (!(two? nf && nom? <nf && two? FBODY0 && <FBODY0 = ': && two? >FBODY0) ? [Fpair ()]
          (: F <nf P >nf
             FBODY FBODY0
             parsed (anat-defs >FBODY) ipairs <parsed ibody <>parsed
             sibnames (map caap (filter fnpair? ipairs))
             valnames (map cap (filter (nil? * fnpair?) ipairs))
             wlifts (filter (pr \ !(elem <<pr ><pr) && nom? (wmaph pr sibnames) && bumpok? <<pr pr ipairs ibody) ipairs)   ; a param named g: no self-call
             mapsz (foldl (\ m w (: H (wmaph w sibnames) bd >w                                  ; each write-loop's map H -> its counted bound N
                            cnd (two? bd && <bd = '? ? (opd bd 0))
                            N (two? cnd && <cnd = '< ? (opd cnd 1))                   ; cond (i < N) -> the bound
                            (nom? H && N != () ? ((H . N) . m) m))) () wlifts)       ; so `(tablet 0)` -> `(tablet N)`: the native inserts never grow
             (caps pr) (filter (s \ !(s = '_) && !(elem s ><pr) && occurs? s >pr) (P + valnames))
             lifts (filter (pr \ roloop? pr sibnames) ipairs + wlifts)
             (atom? lifts ? [Fpair ()]
                (: remain (filter (pr \ !(any (lp \ (pr = lp)) lifts)) ipairs)                ; the non-lifted inner bindings (by identity)
                   specs (map (pr \ <<pr                                               ; per lift a spec (g gn fv..): name, hoisted name F_g, captures
                               . ((nom 0) . caps pr)) lifts)   ; `_` is rebound locally by the loop's pin slot, never a capture
                   (presz pr) (fnpair? pr ? pr (: ms (afind (x \ (<x = <pr)) mapsz) v >pr   ; a map binding `(H (tablet 0))` -> `(H (tablet N))`
                                (two? ms && two? v && <v = 'tablet ? (<pr . ['tablet >ms]) pr)))    ; presize `(tablet N)` so the N native inserts never grow
                   rwp (map presz (foldl (\ ps sp (subst-pairs <sp <>sp >>sp ps)) remain specs))
                   rwb (foldl (\ b sp (subst-call <sp <>sp >>sp b)) ibody specs)
                   newdefs (map (sp \ (: lp (afind (pr \ (<<pr = <sp)) lifts)
                                  wl (any (w \ (w = lp)) wlifts)
                                  (wl ? ((<>sp . >>sp + ><lp) . wthread <sp <>sp >>sp (wmaph lp sibnames) lp)
                                     (subst-def <sp <>sp >>sp lp)))) specs)
                   [(nf . (': . unpair rwp rwb)) newdefs])))))
   (plift form)
    (!(two? form && <form = ': && two? >form) ? form
       (: parsed (anat-defs >form) pairs <parsed body <>parsed
          results (map plift-fn pairs)
          extradefs (foldl (a \ r \ a + <>r) () results)
          hasbody (1 = #>form % 2)
        (atom? extradefs ? form
         (: allp (foldl (a \ r \ a + (<r . <>r)) () results)                          ; each hoisted def right behind its fn: a later value binding may call it
          (': . (hasbody ? (unpair allp body) (cbflat allp)))))))
   ; --- the tablet fact: a group fn's param every call hands a tablet -- (tablet n) or (hash ..), a name a `:` binds
   ;     to one, or a param of the caller that is one, (pin P ..) answering P -- is a map. a greatest fixpoint, so a
   ;     self-call keeps it; the entry's map guard backstops a `tablet` rebound
   (tabval? v) (two? v && elem <v '(tablet hash))
   (tnoms x) (? (nom? x) [x] (two? x) (tnoms <x + tnoms >x) ())
   (tshad cf ps) (two? cf ? (<cf . map (p \ elem p ps ? () p) >cf) cf)
   (tdrop ns l) (filter (n \ !(elem n ns)) l)
   ; each call of a group fn in e as [g args tabs cf]: tabs the tablet names in scope, cf the calling fn's
   ; (name . params); a group name off a call's head escapes, ['esc g]
   (tsites gs e tb cf)
    (? (atom? e) (elem e gs ? [['esc e]] ())
       (aquote? e) ()
       (<e = '\ ) (: ps (init >e) (tsites gs (last e) (tdrop ps tb) (tshad cf ps)))
       (<e = ': && two? >e)
        (: pd (anat-defs >e) prs <pd
           ns (cats (map (pr \ fnpair? pr ? [<<pr] (tnoms <pr)) prs))
           g2 (tdrop ns gs)
           tb2 (tdrop ns tb + map cap (filter (pr \ nom? <pr && tabval? >pr) prs))
           (cats (map (pr \ fnpair? pr ? (tsites g2 >pr (tdrop ><pr tb2) (tshad cf ><pr)) (tsites g2 >pr tb2 cf)) prs)
            + tsites g2 <>pd tb2 cf))
       (elem <e gs) ([<e >e tb cf] . cats (map (x \ tsites gs x tb cf) >e))
       (cats (map (x \ tsites gs x tb cf) e)))
   ; mp for jitgroupirm: per group fn, the params the fact holds for
   (tabfact form gs)
    (: pd (anat-defs >form) prs <pd
       tb (map cap (filter (pr \ nom? <pr && tabval? >pr) prs))
       sites (cats (map (pr \ fnpair? pr ? (tsites gs >pr (tdrop ><pr tb) (elem <<pr gs ? <pr ())) (tsites gs >pr tb ())) prs)
              + tsites gs <>pd tb ())
       (ar g) (: pr (afind (pr \ fnpair? pr && <<pr = g) prs) #><pr)
       (tab? S a st) (: x (two? a && <a = 'pin ? <>a a) cf (st 3)                    ; st: the site [g args tabs cf]
                        (tabval? x || nom? x && (elem x (st 2) || two? cf && elem x >cf && elem [<cf (posof x >cf 0)] S)))
       (ok? S g j) (: ss (filter (s \ <s = g) sites)
                      (!(elem ['esc g] sites) && two? ss && all (s \ j < #(s 1) && tab? S (s 1 j) s) ss))
       (go S) (: S2 (filter (gj \ ok? S (gj 0) (gj 1)) S) (#S2 = #S ? S (go S2)))
       S (go (cats (map (g \ map (j \ [g j]) (rangeL 0 (ar g))) gs)))
       (map (g \ g . map (gj \ gj 1) (filter (gj \ gj 0 = g) S)) gs))
   ; --- castbuild: (: (g v.. s ..) (? COND (g u.. (s + X) ..) s) (g i.. "" ..)) appends O(n^2). the single-byte counted case lowers
   ;     to a cask-fill (cbcask); the rest threads a `jug` in the accumulator's own loop slot, since autogroup's inliners would copy an aux (jug 0) into both use sites
   (cbquote? x) (two? x && <x = '\ && 2 = #x)
   (cbsay? x)   (string? x || two? x && <x = 'string && 2 = #x) ; already string-valued -> say x as-is
   (cbcall? e g ar) (two? e && <e = g && #>e = ar)
   (cbset l i v) (i @ 0 (v . >l) (<l . cbset >l (i - 1) v))
   (cbnotelse? s as si) (foldl (a \ j \ a && (j = si || !(occurs? s (as j)))) 1 (rangeL 0 #as))   ; s in no arg but si
   (cbacc nf)                                                                        ; -> (si X g q COND RECUR recur-is-then?), else ()
    (!(named-let? nf) ? ()
       (: nl <nf inits >nf gnf <>nl g <gnf q >gnf B <>>nl
          (!(two? B && <B = '? && 4 = #B) ? ()
             (: ar #q c (opd B 0) e1 (opd B 1) e2 (opd B 2)
                rth (cbcall? e1 g ar) r (? rth e1 (cbcall? e2 g ar) e2 ()) base (rth ? e2 e1)
                (!(two? r && nom? base && elem base q) ? ()                ; a self-call branch + a param-returning base
                   (: si (posof base q 0) sa (>r si) IN (inits si)
                      (!(two? sa && <sa = '+ && 3 = #sa && opd sa 0 = base) ? ()   ; arg_si = (s + X)
                         (: X (opd sa 1)
                            (string? IN && 0 = #IN && !(occurs? base c) && !(occurs? base X) && cbnotelse? base >r si ?
                               [si X g q c r rth] ())))))))))
   (cbrw nf [si X g q c r rth])                                                  ; the accumulator param becomes a jug, init (jug 0)
    (: inits >nf  s (q si)
       app  (cbsay? X ? ['say s X] ['say s ['string X]])
       r2   (': . ['_ app (g . cbset >r si s)])                        ; pass the jug unchanged
       b2   (rth ? ['? c r2 ['slurp s]] ['? c ['slurp s] r2])
       (': . [(g . q) b2 (g . cbset inits si '(jug 0))]))                ; the jug born once at the call
   (cbwalk e) (? (atom? e) e  (cbquote? e) e
                 (: nf (norm-let e) info (cbacc nf) (two? info ? (cbrw nf info) (map cbwalk e))))
   ; --- the native cask variant: a single-byte counted builder, i:0-by-1 the cask index and E a charm expr -> a counted byte-store.
   ;     the epilogue tags rax as a fixnum, so the cask cannot come back: the loop lifts to a sibling F-fill answering the count, the wrapper F holds the cask
   (cbbyte? e i) (? (charm? e) 1  (e = i) 1  (two? e && <e = 'peep) 1                ; const | the counter | a peep byte | arith thereof
                    (two? e && elem <e '(+ - * // % & | ^ << >>) && 3 = #e) (cbbyte? (opd e 0) i && cbbyte? (opd e 1) i) 0)
   (cbcask nlval nf)                                                                              ; -> (wrapper-pair fill-pair), else ()
    (!(two? nf && nom? <nf && 1 < #nf) ? ()                                    ; nf must be (F p..) to sibling the fill
       ((cbacc nlval) @ [si X g q cond r rth]
          (: inits >nlval
             (!(rth && two? cond && <cond = '< && 3 = #cond && elem (opd cond 0) q
                 && two? X && <X = 'string && 2 = #X && cbbyte? (opd X 0) (opd cond 0)) ? ()   ; append = (string E), E a charm in the counter
                (: i (opd cond 0) n (opd cond 1) ci (posof i q 0) E (opd X 0) rargs >r ia (rargs ci)
                   (!(0 = inits ci && two? ia && (<ia = '+) && 3 = #ia && (opd ia 0 = i) && 1 = opd ia 1) ? ()   ; counter init 0, step (i + 1)
                      (: F <nf Fp >nf s (q si) fillnm (nom 0) cbn (nom 0)
                         fv (filter (p \ occurs? p cond || occurs? p r) Fp)
                         fbody ['? cond (fillnm . fv + (cbset rargs si ['pin s i E])) i]
                         wbody (': . [cbn ['cask n] '_ (fillnm . fv + (cbset inits si cbn)) ['string cbn]])
                         [(nf . wbody) ((fillnm . fv + q) . fbody)])))))
          ()))
   (cbcpair p) (: info (cbcask (norm-let >p) <p) (two? info ? info [(<p . cbwalk >p)]))    ; the cask variant, else the jug
   (cbflat ps) (atom? ps ? () (: pr <ps (<pr . (>pr . cbflat >ps))))   ; pairs -> a binding list, no trailing body
   (castbuild form)
    (!(two? form && <form = ': && !(atom? >form)) ? (cbwalk form)
       (: parsed (anat-defs >form) pairs <parsed body <>parsed
          newpairs (foldl (\ a r (a + r)) () (map cbcpair pairs))
          (1 = #>form % 2 ? (': . unpair newpairs (cbwalk body))             ; odd count -> has a body
             (': . cbflat newpairs))))                                                       ; body-less leaks its bindings globally: keep it so
   (prps pr) (? (two? <pr) ><pr (two? >pr && <>pr = '\) (ho-initl >>pr) ())   ; a pair's params, sugared or a \ value
   ; --- dehof: a non-recursive lambda-constant binding inlines into every body and dsimp beta-collapses the literal curried
   ;     application to first-order arithmetic. dehead desugars the head first: glazeability must not turn on how a binding was spelled
   (dehead pr) (: h <pr (atom? h ? pr (<h . ('\ . >h + [>pr]))))    ; (f a..) body -> (f . (\ a.. body)); a plain name binding passes through
   ; --- higher-order inference: a fn is ho iff it returns a function or takes a function param, and only those inline -- the
   ;     group lane is first-order. a monotone fixpoint over the call graph, marked only when provable, so a missed hof falls to interp
   (ho-initl l) (atom? >l ? () (<l . ho-initl >l))                         ; all but the last
   (ho-lamb? v) (two? v && <v = '\ && 2 < #v)
   (ho-any p l) (foldl (a \ x \ a || p x) 0 l)
   (ho-memb x l) (? (atom? l) 0 (<l = x) 1 (ho-memb x >l))
   (ho-posn x l i) (? (atom? l) -1 (<l = x) i (ho-posn x >l (i + 1)))
   (ho-dedup l) (? (atom? l) () (ho-memb <l >l) (ho-dedup >l) (<l . ho-dedup >l))
   (ho-assq k l) (? (atom? l) () (<<l = k) <l (ho-assq k >l))
   (ho-fpm nm hm) (: e (ho-assq nm hm) (two? e ? >>e))                                  ; nm's func-param mask
   (ho-rf nm hm) (: e (ho-assq nm hm) (two? e ? <>e 0))                                    ; nm returns a function?
   (ho-ar nm info) (: e (ho-assq nm info) (two? e ? #<>e -1))                       ; -1 if not a group fn
   (ho-walkfp fp body hm)
    (ho-dedup ((: (walk acc e) (!(two? e) ? acc
                  (: hd <e a0 (ho-memb hd fp ? (ho-posn hd fp 0 . acc) acc)            ; p applied as a fn
                     gm (ho-fpm hd hm)
                     a1 (atom? gm ? a0 (foldl (\ ac j (: arg (>e j) (ho-memb arg fp ? (ho-posn arg fp 0 . ac) ac))) a0 gm))   ; our param at a callee's func-pos
                     (foldl walk a1 >e)))) () body))
   (ho-ret? e fp fpm info hm)                                                                     ; does e yield a function?
    (? (atom? e) (ho-memb e fp && ho-memb (ho-posn e fp 0) fpm)
       (<e = '\) (ho-lamb? e)
       (<e = '?) (ho-any (b \ ho-ret? b fp fpm info hm) >e)
       (: hd <e ar (ho-ar hd info) (? (ar < 0) 0 (#>e < ar) 1 (ho-rf hd hm))))    ; non-group -> 0; partial -> fn; full -> g's result
   (ho-fn fp body info hm) (: fpm (ho-walkfp fp body hm) ((ho-ret? body fp fpm info hm ? 1 0) . fpm))
   (ho-sz hm) (foldl (a \ e \ a + <>e + #>>e) 0 hm)                            ; the ascending measure: rflags + |fpmask|
   (ho-fix info hm) (monofix hm (st \ map (f \ <f . ho-fn (f 1) (f 2) info st) info) ho-sz)
   (dehof form)
    (!(two? form && <form = ': && !(atom? >form)) ? form
       (: parsed (anat-defs >form) pairs <parsed body <>parsed
          fns (filter (ho-lamb? * cup) (map dehead pairs))
          info (map (p \ [<p (ho-initl >>p) (last >p)]) fns)                 ; (name params body)
          hm (ho-fix info (map (f \ <f . 0 . ()) info))
          ho? (nm \ (ho-assq nm hm @ e (two? e && (<>e || two? >>e))))
          lamc? (pr \ (: nd (dehead pr) (ho-lamb? >nd && !(dcount <nd >nd) && ho? <nd)))   ; a non-recursive higher-order const
          lamcs0 (map dehead (filter lamc? pairs))
          ; a lamc named in another lamc's body stays bound: the fold substitutes each value as written, so inlining both would leave the dropped binding dangling
          lamcs (filter (q \ !(ho-any (r \ <r != <q && occurs? <q >r) lamcs0)) lamcs0)
          (atom? lamcs ? form                                                                  ; leave the form for the other lanes (dsimp mangles string/cask/loop forms)
             (: sub (\ ps e (: env (drm ps lamcs) (dsimp (dren env env e))))   ; inline each lamc the pair does not shadow, then beta-collapse
                hasbody (1 = #>form % 2)
                ; a body-less `:` exports every binding, so an inlined hof const stays bound (its callers are outside the form);
                ; dropping it is dead-binding elimination, sound only for a body-having `:`
                keep (hasbody ? (filter (pr \ !(ho-any (q \ <q = <(dehead pr)) lamcs)) pairs)
                                pairs)                                                           ; non-inlined bindings keep their raw form (grpfix recognizes define-sugar heads)
                subbed (map (pr \ <pr . sub (prps pr) >pr) keep)
                (': . (hasbody ? (unpair subbed (sub () body)) (cbflat subbed)))))))
   ; --- delet: a pure value-let (: n1 v1 .. result) with distinct plain binders inlines by ordered substitution, so a fn naming
   ;     its intermediates joins the group. a call-valued binding bails to the unchanged `:`: a dup recomputes, a move breaks the sequence law
   (dcount s e) (? (e = s) 1 (two? e) (foldl (a \ x \ a + dcount s x) 0 e) 0)
   (dcheap? e) (? (atom? e) 1  (dquote? e) 0                                                  ; dup-cheap: arith/cmp/bit/peep/tally, no call
                  (: h <e (elem h '(? + - * // % & | ^ < <= > >= = peep tally) ? (all dcheap? >e) 0)))
   (delet-go pairs result orig)
    (atom? pairs ? result
       (: pr <pairs nm <pr val >pr rest >pairs
          uses (foldl (a \ e \ a + dcount nm e) 0 (map cup rest + [result]))
          ; a value naming a later binder reads past it: substituted there, the binder would capture it
          (!(dcheap? val) || any (p \ occurs? <p val) rest ? orig
             (delet-go (map (p \ <p . subst-sym nm val >p) rest) (subst-sym nm val result) orig))))
   (delet-body e)                                                                             ; bottom-up, root or nested
    (? (atom? e) e
       (<e = '\) e                                                                     ; a quote / lambda is opaque
       (<e != ':) (map delet-body e)
       (atom? >e) e
       (: parsed (anat-defs >e) pairs <parsed result <>parsed names (map cap pairs)
          hasbody (1 = #>e % 2)                                                  ; even -> body-less (a named-let returning its fn)
          pairs2  (map (pr \ <pr . delet-body >pr) pairs)
          result2 (delet-body result)
          (!hasbody || !(all nom? names && distinctp names) || uses-head? roalloc e ? ; body-less, a local fn, or an effectful let keeps the structure,
               (': . (hasbody ? (unpair pairs2 result2) (cbflat pairs2)))                   ; but surfaces a value-let nested in any body (else it survives lift -> deopt)
             (delet-go pairs2 result2 (': . unpair pairs2 result2)))))
   (delet form)
    (!(two? form && <form = ': && two? >form) ? form
       (: parsed (anat-defs >form) pairs <parsed body <>parsed
          hasbody (1 = #>form % 2)
          pairs2 (map (pr \ <pr . (two? <pr ? (delet-body >pr) >pr)) pairs)
          (': . (hasbody ? (unpair pairs2 body) (cbflat pairs2)))))
   ; --- deabs: (abs x) = (? (x < 0) (0 - x) x), x dup-cheap, bottom-up: the int group's abs. a tray's abs is elementwise, but
   ;     a group is ints or it declines, and a decline drops the lowered form. a binary (min a b) is the tower, not lowered
   (deabs e) (? (atom? e) e  (dquote? e) e
                (: y (map deabs e) (gopword <y = 'abs && 1 = #>y && dcheap? <>y ? ['? ['< <>y 0] ['- 0 <>y] <>y] y)))
   ; --- autospec: the 1st Futamura projection as a recognizer -- an interpreter applied to a static program (a const-bound
   ;     quoted AST) folds its dispatch away to straight-line arithmetic. a static-driven recursion unrolls, bounded by the descent guard and sfuel
   (sstat v) ['s v]  (sdyn c) ['r c]  (sstat? p) (<p = 's)  (spval p) <>p
   (sqv v) ['\ v]
   (sreify p) (: v <>p (sstat? p && !(constellation? v) ? (sqv v) v))  ; non-number static -> quoted
   (sstatval? p v) (sstat? p && v = spval p)
   (szipenv ps apv) (atom? ps ? () ([<ps <apv] . szipenv >ps >apv))
   (slook env k) (? (atom? env) (sdyn k) (k = <<env) <><env (slook >env k))  ; unbound -> dynamic
   (sdeflook nm defs) (? (atom? defs) () (nm = <<defs) <defs (sdeflook nm >defs))
   (sprim? h) (elem h '(* - + ! < <= > >= = cap cup caap caup cuap cuup ==))   ; arith, comparisons, static AST navigation
   (ssimp1 h a b)
    (? (h = '* && sstatval? a 1) b   (h = '* && sstatval? b 1) a       ; drop the * and + units on a residual
       (h = '+ && sstatval? a 0) b   (h = '+ && sstatval? b 0) a
       (sdyn [h (sreify a) (sreify b)]))
   (speprim h apv)
    (? (all sstat? apv) (sstat (base-ev (h . map sqv (map spval apv))))       ; all static -> fold over quoted data
       (2 = #apv) (ssimp1 h <apv <>apv)
       (sdyn (h . map sreify apv)))
   (spcondm cs env seen defs)
    (atom? >cs ? (spe <cs env seen defs)                              ; lone else
       (: cv (spe <cs env seen defs)
          (? !(sstat? cv) (sdyn ('? . sresidcl cv <>cs >>cs env seen defs))  ; dynamic test -> residual tail
             !(spval cv) (spcondm >>cs env seen defs)
             (spe <>cs env seen defs))))
   (sresidcl cv then rest env seen defs)
    (sreify cv . (sreify (spe then env seen defs) . sresidtl rest env seen defs))
   (sresidtl cs env seen defs)
    (atom? >cs ? [(sreify (spe <cs env seen defs))]
       (: cv (spe <cs env seen defs)
          (? !(sstat? cv) (sresidcl cv <>cs >>cs env seen defs)
             !(spval cv) (sresidtl >>cs env seen defs)
             [(sreify (spe <>cs env seen defs))])))
   ; the descent guard: an unfold re-entering a fn must strictly shrink its static weight (an AST walk does, every level); a
   ; non-descending re-entry residualizes as a plain call. a same-signature seen-set would unroll (n - 1) to the fuel floor. seen = (nm . weight) pairs
   (ssz v) (v @ (a . u) (ssz a + ssz u) 1)                          ; the leaf count of a static datum
   (sw apv) (foldl (a \ p \ sstat? p ? (a + ssz (spval p)) a) 0 apv)
   (sanc nm seen) (? (atom? seen) -1 (nm = <<seen) ><seen (sanc nm >seen))   ; nearest in-progress weight for nm (-1 = none)
   (specall def apv seen defs)
    (: nm <def ps <>def bd <>>def sz (sw apv)
       w (sanc nm seen) n (peep sfuel 'n 0)
       (? (#apv != #ps) (sdyn (nm . map sreify apv))                      ; a partial or over-full call is no body to unfold
          (0 <= w && w <= sz) (sdyn (nm . map sreify apv))               ; no strict descent -> residual call
          !n (sdyn (nm . map sreify apv))                                 ; fuel out -> residual call
          (pin sfuel 'n (n - 1), spe bd (szipenv ps apv) ((nm . sz) . seen) defs)))
   (spe x env seen defs)                                                          ; the partial evaluator
    (? (constellation? x) (sstat x)
       (nom? x) (slook env x)
       (atom? x) (sstat x)
       (: h <x a >x
          (args _) (map (e \ sreify (spe e env seen defs)) a)
          (? (h = '\ && atom? >a) (sstat <a)
             (h = '\) (spelam x env seen defs)
             (h = ':) (spelet a env seen defs)
             (h = '?) (spcondm a env seen defs)
             (sin? env h) (sdyn (sreify (slook env h) . args 0))                  ; a local head is a value, never a prim or a def
             (sprim? h) (speprim h (map (e \ spe e env seen defs) a))
             (sdeflook h defs @ d (? d (specall d (map (e \ spe e env seen defs) a) seen defs)
                                     (nom? h) (sdyn (h . args 0))
                                     (sdyn (sreify (spe h env seen defs) . args 0)))))))   ; a computed head is walked like an operand
   ; spe's binders: each bound dynamic in env, renamed to a mint only where it would capture: a name an unfold reads free
   ; (sfuel's hot) or one a dynamic value it binds over reads. a form spe cannot keep exact declines the whole call: a residual call is missing work, never a wrong one
   (sin? env k) (? (atom? env) 0 (k = <<env) 1 (sin? >env k))
   (sren ps env) (: vs (map (b \ <><>b) (filter (b \ !(elem <b ps) && !(sstat? <>b)) env)) hot (peep sfuel 'hot ())
      (map (p \ [p (p = '_ || !(elem p hot || any (occurs? p) vs) ? p (nom 0))]) ps))
   (sbind rn env) (map (r \ [<r (sdyn <>r)]) rn + env)
   (sdecl _) (scare 'sdecline ())
   (spelam x env seen defs) (: ps (init >x) rn (sren ps env)
      (all nom? ps || sdecl 0,
       sdyn ('\ . map (r \ <>r) rn + [(sreify (spe (last x) (sbind rn env) seen defs))])))
   ; a `:`'s rows [binder value] and its body, [b] or 0 for none
   (slrows bs) (atom? bs || atom? >bs ? () ([<bs <>bs] . slrows >>bs))
   (slend bs) (? (atom? bs) 0 (atom? >bs) [<bs] (slend >>bs))
   ; each row takes a fresh name; every row and the body see every row.
   ;   a body-less `:` exports its names: it stays whole, the static env substituted through dren
   (spelet bs env seen defs)
    (: rows (slrows bs) end (slend bs) ns (map (r \ dkname <r) rows)
       _ (any (r \ !(all nom? (dkps <r))) rows && sdecl 0)                        ; a param that is no name: malformed
       (end == 0 ? (sdyn (: e2 (map (b \ <b . sreify <>b) env) (dren e2 e2 (': . bs))))
          (: un (foldl (a \ n \ (elem n a ? a (n . a))) () ns) ru (sren un env)     ; a name bound twice is one name
             rn (map (n \ assoc n ru) ns) full (sbind ru env)
             (row k r) (: f <>(rn k)
                (two? <r ? (: qs (sren (dkps <r) full) [(dkre <r f (map (q \ <q . <>q) qs)) (sreify (spe <>r (sbind qs full) seen defs))])
                   [f (sreify (spe <>r full seen defs))]))
             l (': . catmap (k \ row k (rows k)) (jot #rows) + [(sreify (spe <end full seen defs))])
             ; a name read at or before its first row reads its outer: bound around the let by its new name
             (early n) (searly n rows)
             (outer p) (: o (assoc <p env) f <>p                    ; a static stands anywhere, a renamed outer may not exist
                          (? (<p == '_) () (two? o) (soearly <p rows ? [f (sreify <>o)] ()) (f != <p && early <p) [f <p] ()))
             wr (catmap outer ru)
             (sdyn (atom? wr ? l (': . wr + [l]))))))
   ; the residual-size gate: a param's residual lands at every occurrence, so nested unfolds share a DAG whose tree reading is
   ; exponential, and every downstream walker reads trees: an over-budget residual is a hang. stsz walks with a step budget, 0 = blown
   (stsz e n) (? (n < 1) 0 (atom? e) (n - 1) (stsz <e (n - 1) @ m (!m ? 0 (stsz >e m))))
   (smix call statenv defs hot) (: _ (pin sfuel 'n 100000) _ (pin sfuel 'hot hot)
                               r (trap (_ \ sreify (spe call statenv () defs)) 0 (a \ b \ a == 'sdecline ? call (scare a b)))
                               (stsz r 20000 ? r call))   ; small residuals only
   ; autospec proper: fn bindings + names bound to a quoted datum; every defined-fn call mentioning a static name, or the
   ; quote lowering propagated in its place, is specialized in place
   (sconst? v) (two? v && <v = '\ && 2 = #v)
   (sment? e statn) (? (nom? e || dquote? e) (elem e statn)  (two? e) (srefany? e statn)  0)
   (srefany? args statn) (atom? args ? 0 (sment? <args statn || srefany? >args statn))
   (specall? e defn statn) (two? e && elem <e defn && srefany? >e statn)
   ; the names e reads free as ev scopes them: bnd over bare reads, lb under a \
   (sfree e bnd lb) (? (nom? e) (elem e bnd ? () [e])
                       (atom? e || dquote? e) ()
                       (<e = '\) (: b2 (init >e + lb) (sfree (last e) b2 b2))
                       (<e = ':) (: rows (slrows >e) ns (map (r \ dkname <r) rows) end (slend >e) l2 (ns + lb)
                                    (foldl (a \ k \ (: r (rows k) (a + (two? <r ? (: b2 (dkps <r + l2) (sfree <>r b2 b2)) (sfree <>r (ns + bnd) l2)))))
                                       (end == 0 ? () (sfree <end (ns + bnd) l2)) (jot #rows)))
                       (foldl (a \ x \ a + sfree x bnd lb) () e))
   ; the call-site walk. a binder of a name an unfold reads -- a def, a static, a def's free name, all hot -- is renamed
   ;   through dren where it stands, so the unfolded body reads them as its def does
   (shot? hot ns) (any (n \ n != '_ && elem n hot) ns)
   (shide hot) [((nom 0) . hot)]                                                    ; one value reading every hot name: dren mints a binder of one
   (swalk e statenv defs defn statn hot)
    (? (atom? e) e
       (dquote? e) e
       (<e = '\) (: ps (init >e)
                    (shot? hot ps ? (swalk (: h (shide hot) (dren h h e)) statenv defs defn statn hot) ('\ . ps + [(swalk (last e) statenv defs defn statn hot)])))
       (<e = ':) (: rows (slrows >e) bs (catmap (r \ dkname <r . dkps <r) rows)
                    (? !(shot? hot bs) (': . swrows >e statenv defs defn statn hot 0)
                       (slend >e != 0) (swalk (: h (shide hot) (dren h h e)) statenv defs defn statn hot)
                       e))                                                          ; a body-less `:` exports its names: whole
       (specall? e defn statn) (smix e statenv defs hot)
       (map (x \ swalk x statenv defs defn statn hot) e))                           ; every element: a list head holds the loop body
   ; a `:`'s rows: the binder kept, the value walked. top: the form's own rows, the defs and statics, a def's params renamed
   ;   where hot
   (swrows bs statenv defs defn statn hot top)
    (? (atom? bs) bs
       (atom? >bs) [(swalk <bs statenv defs defn statn hot)]
       (: b <bs v <>bs
          ((top && two? b && shot? hot (dkps b) ? (: r (dsubrow (shide hot) (b . v)) [<r (swalk >r statenv defs defn statn hot)])
              [b (swalk v statenv defs defn statn hot)])
           + swrows >>bs statenv defs defn statn hot top)))
   (autospec form)
    (!(two? form && <form = ': && !(atom? >form)) ? form
       (: parsed (anat-defs >form) pairs <parsed
          fnps (filter (pr \ two? <pr) pairs)
          defs (map (pr \ <<pr . (><pr . (>pr . ()))) fnps)   ; (name (p..) body)
          statps (filter (pr \ nom? <pr && sconst? >pr) pairs)
          statenv (map (pr \ [<pr (sstat <>>pr)]) statps)
          dn (map cap defs) sn (map cap statenv)
          hot (foldl (a \ d \ a + sfree <>>d <>d <>d) (dn + sn) defs)
          (!(two? defs && two? statenv) ? form
             (': . swrows >form statenv defs dn (sn + map cup statps) hot 1))))   ; a static name, or its quote as propagated
   ; --- dsimp: dehof's beta-collapse, capture-avoiding
   (dquote? x) (two? x && <x = '\ && 2 = #x)
   (drm ks env) (filter (p \ !(elem <p ks)) env)
   ; dren: capture-avoiding multi-substitution over every binder ev binds: a \'s params, a `:`'s rows, plain or define,
   ;   curried too, every row seeing every row. a binder renames to a mint only where it would capture. e serves bare reads, le reads under a \. a body-less `:`
   ;   exports its names, kept
   (dlook env n) (: c (assoc n env) (two? c ? >c n))
   ; ps over env: a mint for a name free in a value env substitutes under it, else the name kept
   (dfresh ps env) (: vs (map cup (drm ps env)) (map (p \ p . (p = '_ || !(any (occurs? p) vs) ? p (nom 0))) ps))
   (dkname k) (two? k ? (dkname <k) k)                                            ; a define row's name, (f a) or ((f a) b)
   (dkps k) (two? k ? (dkps <k + >k) ())
   (dkre k nm pr) (two? k ? (dkre <k nm pr . map (dlook pr) >k) nm)
   (dren e le x)
    (? (nom? x) (dlook e x)
       (atom? x) x
       (dquote? x) x
       (<x = '\) (atom? >>x ? x
          (: ps (init >x) ren (dfresh ps le) e2 (ren + drm ps le)
             ('\ . map cup ren + [(dren e2 e2 (last x))])))
       (<x = ':) (dlet e le >x)
       (map (dren e le) x))
   ; a name bound twice is one cell, so one name: the renaming runs over the distinct names. a name
   ;   read at or before its first row whose outer the substitution moves keeps it bound around the let
   (dlet e le bs)
    (: rows (slrows bs) end (slend bs) ns (map (r \ dkname <r) rows)
       un (foldl (a \ n \ (elem n a ? a (n . a))) () ns)
       ru (end == 0 ? (map (n \ n . n) un) (dfresh un (e + le)))
       rn (map (n \ assoc n ru) ns)
       full (rev rn + drm ns le)
       (row k r) (: kk <r v <>r
          (two? kk ? (: pr (dfresh (dkps kk) full) e2 (pr + drm (dkps kk) full) [(dkre kk >(rn k) pr) (dren e2 e2 v)])
             [>(rn k) (dren (rev rn + drm ns e) full v)]))
       l (': . catmap (k \ row k (rows k)) (jot #rows) + (end == 0 ? () [(dren (rev rn + drm ns e) full <end)]))
       (early n) (searly n rows)   ; read at or before its first row
       wr (end == 0 ? () (catmap (p \ (: o (dlook e <p) (<p == '_ || >p = o || !((o = <p ? early (n \ soearly n rows)) <p) ? () [>p o]))) ru))
       (atom? wr ? l (': . wr + [l])))
   (dsub old new B) (dren [(old . new)] [(old . new)] B)
   ; a row (k . v) of a `:` whose body sees every row: a define's params bound over v alone
   (dsubrow env pr) (: k <pr (two? k ? (: ps (dkps k) fr (dfresh ps env) e2 (fr + drm ps env) (dkre k (dkname k) fr . dren e2 e2 >pr))
                                 (k . dren env env >pr)))
   (dspecial? ('? || '\ || ':)) 1
   (dsimp x) (dsimpm (macro-names 0) x)                                     ; to first order: beta unary lambdas, flatten curried heads
   ; a macro takes its args whole, so its call never flattens: ((list a b) i) indexes, (list a b i) is longer
   (dsimpm ms x)
    (? (atom? x)   x
       (dquote? x) x
       (: y (dsimpm ms <x . map (dsimpm ms) >x) h <y as >y
          (? (atom? h) y
             (<h = '\ && 3 = #h && 1 = #as) (dsimpm ms (dsub <>h <as <>>h))
             (atom? <h && !(dspecial? <h) && !(elem <h ms)) (dsimpm ms (<h . >h + as))
             y)))
   ; --- loopclose: a polynomial accumulation (foldl/foldr (+) z SRC) closes to its form in the bound by finite differences,
   ;     Σ_{i<N} g(i) = Σ_k c_k C(N,k+1) with c_k = Δ^k g(0), as falling factorials over k!. the body is sampled through base-ev
   (lcfd ys)    (atom? >ys ? () (<>ys - <ys . lcfd >ys))
   (lclead ys)  (atom? ys ? () (<ys . lclead (lcfd ys)))                          ; leading diagonal c_0..c_d
   (lctopfd ys) (atom? >ys ? <ys (lctopfd (lcfd ys)))                             ; Δ^(L-1) g(0)
   (lcsamp g d) (:- (go 0) (go i) (i <= d ? (g i . go (i + 1))))                   ; (g 0)..(g d)
   (lcdeg g cp) (: (go d) (d >= cp ? -1 (0 = lctopfd (lcsamp g (d + 1)) ? d (go (d + 1)))) (go 0))   ; -1 if not polynomial within cp; `0 =`, not nil?, which also fires on a negative top difference
   (lcfac r)    (: (go k a) (k < 2 ? a (go (k - 1) (a * k))) (go r 1))                      ; r!, a literal at glaze time
   (lcsub N j)  (j = 0 ? N ['- N j])
   (lcff N j r) (j = r - 1 ? (lcsub N j) ['* (lcsub N j) (lcff N (j + 1) r)])            ; falling factorial N(N-1)..(N-r+1) as source
   (lccbn N r)  (r @ 1 N ['// (lcff N 0 r) (lcfac r)])                                   ; C(N,r): r consecutive ints / r!, exact
   (lcmul c t)  (c @ 1 t ['* c t])
   (lcadd a b)  (b @ 0 a ['+ a b])
   (lcsum cks N) (: (go ks k) (atom? ks ? 0 (: rest (go >ks (k + 1)) (<ks = 0 ? rest (lcadd (lcmul <ks (lccbn N (k + 1))) rest)))) (go cks 0))   ; Σ_k c_k C(N,k+1), nonzero terms
   (lcfinal z sum) (z @ 0 sum ['+ z sum])
   (lcemit z g M) (: d (lcdeg g 8) (d >= 0 ? [(lcfinal z (lcsum (lclead (lcsamp g d)) M))]))    ; wrapped; () declines
   (lcjot? s)   (two? s && <s = 'jot && 2 = #s)
   (lcmap? s)   (two? s && <s = 'map && 3 = #s)
   (lcfilt? s)  (two? s && <s = 'filter && 3 = #s)
   (lcplus? f)  (f = '+ || (two? f && <f = '+ && 1 = #f))
   (lcfold? x)  (two? x && elem <x '(foldl foldr) && 4 = #x && lcplus? (opd x 0))
   (lcsrc s)                                                                                  ; -> (Fsrc Psrc Nexpr) | (), F/P () when absent
    (? (lcjot? s)  [() () (opd s 0)]
       (lcfilt? s) (opd s 1 @ in (lcjot? in ? [() (opd s 0) (opd in 0)]))
       (lcmap? s)  (opd s 1 @ in (? (lcjot? in) [(opd s 0) () (opd in 0)]
                                    (lcfilt? in && lcjot? (opd in 1)) [(opd s 0) (opd in 0) (opd (opd in 1) 0)])))
   ; only a pure polynomial body (+ - * over the param and int consts) closes: its difference table dies exactly at its
   ; degree, where a body with //, %, <, or ? can fit the first samples and break later
   (lc1lam? f)   (two? f && <f = '\ && 3 = #f && nom? (opd f 0))
   (lcpoly? v e) (? (e = v) 1 (charm? e) 1
                    (two? e && elem <e '(+ - *) && 3 = #e) (lcpoly? v (opd e 0) && lcpoly? v (opd e 1))
                    0)
   (lcpolyf? f)  (lc1lam? f && lcpoly? (opd f 0) (opd f 1))
   ; the filter predicate is recognized structurally, never by sampling (a longer period could fool it): (v % 2)/(1 = (v % 2)) odd, (0 = (v % 2)) even
   (lcmod2? e v) (two? e && <e = '% && 3 = #e && opd e 0 = v && opd e 1 = 2)
   (lcoddp? f) (!(lc1lam? f) ? ()                                                          ; -> 'odd | 'even | ()
                (: v (opd f 0) b (opd f 1)
                 (? (lcmod2? b v) 'odd
                    (two? b && <b = '= && 3 = #b)
                     (: a (opd b 0) c (opd b 1)
                      (? (a = 1 && lcmod2? c v) 'odd  (c = 1 && lcmod2? a v) 'odd
                         (a = 0 && lcmod2? c v) 'even (c = 0 && lcmod2? a v) 'even)))))
   ; the closed form holds for a whole N >= 0 and a whole z; any other bound or seed runs the fold as written
   (lcrejot n0 s) (? (lcjot? s) ['jot n0] (two? s) (map (lcrejot n0) s) s)              ; SRC with its (jot N) read from n0
   (lcguard z0 n0 c o) ['? ['whole? n0] ['? ['<= 0 n0] (whole? z0 ? c ['? ['whole? z0] c o]) z0] o]   ; a whole N below 0 folds over ()
   (lcclose1 x)                                                                               ; -> (closed-source) | () decline
    (: z (opd x 1) p (lcsrc (opd x 2))
       (atom? p ? ()
          (: Fsrc <p Psrc <>p N0 <>>p n0 (mint 0) z0 (whole? z ? z (mint 0))
             N n0
             Fc (? (() = Fsrc) 1 (lcpolyf? Fsrc) (base-ev Fsrc) ())          ; identity if no map; else F must be a pure polynomial
             c (? (() = Fc) ()
                  (() = Psrc) (lcemit z0 Fc N)
                  (lcoddp? Psrc @
                   'odd  (lcemit z0 (j \ Fc (1 + 2 * j)) ['// N 2])        ; k=2j+1, M=N//2
                   'even (lcemit z0 (j \ Fc (2 * j)) ['// ['+ N 1] 2])))   ; k=2j,   M=(N+1)//2
             o [<x <>x z0 (lcrejot n0 (opd x 2))]                                       ; the fold as written, over n0 and z0
             (atom? c ? ()
                [(z0 = z ? [': n0 N0 (lcguard z0 n0 <c o)]
                    [': z0 z n0 N0 (lcguard z0 n0 <c o)])]))))
   (lcquote? x) (two? x && (<x = '\) && 2 = #x)
   (lc:form? x) (two? x && <x = ': && !(atom? >x))
   (lcocc? v e) (? (e = v) 1 (atom? e) 0 (lcquote? e) 0 (any (s \ lcocc? v s) >e))
   ; --- named-let accumulator: (NM i a) (? (i < N) (NM (i + 1) (a + B)) a), B a pure polynomial in i and N invariant, closes to
   ;     Σ_{i<=j<N} g(j) = G[N]-G[i] under the original test, so i>=N still answers acc. lcpoly? rejects a reference to acc or an outer var
   (lcacc? name val)
    (two? name && 3 = #name && nom? <name && nom? <>name && nom? <>>name
     && <>name != <>>name
     && two? val && <val = '? && 4 = #val
     && (: NM <name I <>name A <>>name
           T (opd val 0) THEN (opd val 1) ELS (opd val 2)
           (two? T && <T = '< && 3 = #T && opd T 0 = I
            && atom? (opd T 1) && !(lcocc? I (opd T 1)) && !(lcocc? A (opd T 1))            ; N a name or constant, invariant in i,a
            && ELS = A
            && two? THEN && <THEN = NM && 3 = #THEN
            && (: STEP (opd THEN 0) ACC (opd THEN 1)
                  (two? STEP && <STEP = '+ && 3 = #STEP && opd STEP 0 = I && opd STEP 1 = 1
                   && two? ACC && <ACC = '+ && 3 = #ACC && opd ACC 0 = A
                   && lcpoly? I (opd ACC 1))))))
   (lcaccsum gfn N i)                                                                          ; G[N]-G[i] source, wrapped; () declines
    (: d (lcdeg gfn 8) (d < 0 ? () (: cks (lclead (lcsamp gfn d)) [['- (lcsum cks N) (lcsum cks i)]])))
   (lcaccrw name val)
    (: I <>name A <>>name T (opd val 0)
       N (opd T 1) B (opd (opd (opd val 1) 1) 1)
       cs (lcaccsum (base-ev ['\ I B]) N I)
       ok ['? ['whole? I] ['? ['whole? A] ['whole? N] 0] 0]                                    ; the closed form holds over whole i, a and N
       (atom? cs ? val ['? ok ['+ A ['? T <cs 0]] val]))
   (lc-bs bl) (? (atom? bl) bl  (atom? >bl) [(lcwalk <bl)]
                 (<bl . ((lcacc? <bl <>bl ? (lcaccrw <bl <>bl) (lcwalk <>bl)) . lc-bs >>bl)))
   (lcwalk x) (? (atom? x) x (lcquote? x) x
                 (lc:form? x) (': . lc-bs >x)
                 (: c (lcfold? x ? (lcclose1 x) ())
                    (atom? c ? (<x . map lcwalk >x) <c)))
   (lc-bs-has? bl) (? (atom? bl) 0  (atom? >bl) (lc-has-acc? <bl)
                      (lcacc? <bl <>bl || (lc-has-acc? <>bl || lc-bs-has? >>bl)))
   (lc-has-acc? x) (? (atom? x) 0 (lcquote? x) 0 (lc:form? x) (lc-bs-has? >x) (any lc-has-acc? >x))
   (lc-has-fold? x) (? (atom? x) 0 (lcquote? x) 0 (lcfold? x) 1 (any lc-has-fold? >x))
   (loopclose form) (lc-has-fold? form || lc-has-acc? form ? (lcwalk form) form)          ; byte-identical when nothing closes
   (clook2 nm al) (? (atom? al) -1 (nm = <<al) <><al (clook2 nm >al))   ; (name arity) alist -> arity (-1 absent)
   (cmlook nm cm) (? (atom? cm) () (nm = <<cm) ><cm (cmlook nm >cm))          ; (name . index-list) -> indices (() absent)
   ; cok?: e is chain-valued, a raw chain word that may only flow to two?/cap/cup or a callee's chain slot, never an arith/cmp
   ; operand. cap/cup are read by name here and in cuse? (chps): one classification, so gopword goes in both or neither
   (cok? cm cands cps ps e) (? (elem e cps) 1
                               (two? e && elem <e '(cap cup) && tally e = 2) (cok? cm cands cps ps <>e)
                               0)
   ; pwcar?: w is a raw chain-car word, <ce/>ce over a chain-valued operand -- the point-= production is the one compare it may reach
   (pwcar? cm cands cps ps w) (two? w && elem <w '(cap cup) && 2 = #w && cok? cm cands cps ps <>w)
   (gargok? cm pm cands cps pps ps as i callee)
    (atom? as ||
     (? (elem i (cmlook callee cm)) (cok? cm cands cps ps <as)
        (elem i (cmlook callee pm)) (elem <as pps)                             ; a point slot takes a point param only: the guard is at the entry
                                    (groupok? cm pm cands cps pps ps <as))
     && gargok? cm pm cands cps pps ps >as (i + 1) callee)
   (groupok? cm pm cands cps pps ps e)                                                        ; int-valued e over cands; cps/pps = the fn's chain-/point-param names
    (? (elem e cps) 0                                                                       ; a chain param is valid only via cok?
       (elem e pps) 0                                                                       ; a point param only in the point-= and point slots
       (elem e ps) 1  (charm? e) 1
       (two? e) (: op <e ar (clook2 op cands)
          (? (elem op ps && 2 = #e) (groupok? cm pm cands cps pps ps <>e)                  ; (P k): a map read, if the fact holds
             (-1 < ar) (#>e = ar && gargok? cm pm cands cps pps ps >e 0 op)
             (op = '= && 3 = #e                                              ; point-=: word identity, total since P is entry-guarded nom|mint
              && (: x1 <>e y1 <>>e                                             ; and equals only itself whatever the car's kind
                  (elem x1 pps && pwcar? cm cands cps ps y1
                   || elem y1 pps && pwcar? cm cands cps ps x1))) 1
             (elem op '(+ - * // % & | ^ < <= > >= =))
              (3 = #e && groupok? cm pm cands cps pps ps <>e && groupok? cm pm cands cps pps ps <>>e)
             (op @ '? (4 = #e && groupok? cm pm cands cps pps ps <>e && groupok? cm pm cands cps pps ps <>>e && groupok? cm pm cands cps pps ps <>>>e)
             'tally   (2 = #e && elem <>e ps)
             'peep    (4 = #e && elem <>e ps && groupok? cm pm cands cps pps ps <>>e && charm? <>>>e)   ; d a const
             'pin     (4 = #e && elem <>e ps && groupok? cm pm cands cps pps ps <>>e && groupok? cm pm cands cps pps ps <>>>e)
             'two?    (2 = #e && cok? cm cands cps ps <>e)
             'ucar    (2 = #e && cok? cm cands cps ps <>e)                     ; a chain's car as an int: guarded at the load
             'whole?  (2 = #e && groupok? cm pm cands cps pps ps <>e)
             0)))                                                                               ; bare cap/cup are chain-valued, never in an int position
       0)
   ; --- vok?: the value grammar for a heap-allocating body: int const | param | (. V V) | (? INT V V) | a call to a value-typed
   ;     candidate. vok?'s calls resolve only in vcands and groupok?'s only in icands, so neither kind can call the other
   (vok? cm pm icands vcands cps pps ps e)
    (? (charm? e) 1
       (elem e cps) 0  (elem e pps) 0                                                   ; raw-word params are not values: cggvir would re-tag them
       (elem e ps) 1
       (two? e) (: op <e ar (clook2 op vcands)
          (? (-1 < ar)         (#>e = ar && gargok? cm pm icands cps pps ps >e 0 op)
             (op = '.)                    (3 = #e && vok? cm pm icands vcands cps pps ps <>e && vok? cm pm icands vcands cps pps ps <>>e)
             (op = '?)       (4 = #e && groupok? cm pm icands cps pps ps <>e && vok? cm pm icands vcands cps pps ps <>>e && vok? cm pm icands vcands cps pps ps <>>>e)
             0))
       0)
   (chps body ps) (filter (k \ cuse? body (ps k)) (rangeL 0 #ps))                ; chain-param indices
   (grpok-1 fns cm pm icands vcands vnames c) (: p (afind (q \ <<q = <c) fns)
                                cps (map ><p (cmlook <c cm))
                                pps (map ><p (cmlook <c pm))
                                (elem <c vnames ? (vok? cm pm icands vcands cps pps ><p >p)
                                   (groupok? cm pm icands cps pps ><p >p)))
   ; the membership fixpoint, a descending monofix: each step drops candidates failing the int/value grammar over the surviving set
   (gfix fns cm pm vnames cands)
    (monofix cands
       (st \ (: icands (filter (c \ !(elem <c vnames)) st)
                vcands (filter (c \ elem <c vnames) st)
                (filter (c \ grpok-1 fns cm pm icands vcands vnames c) st)))
       tally)
   (grpfix fns cands) (: cm (map (f \ <<f . chps >f ><f) fns)
                         pm (map (f \ (: fps ><f cix (chps >f fps)              ; point-compared ((P = <..)), never chain-used
                                         (<<f . filter (k \ nuse? >f (fps k) && !(elem k cix)) (rangeL 0 #fps)))) fns)
                         vnames (map (f \ <<f) (filter (f \ hasl >f) fns))    ; the value-typed candidates (body conses)
                         (gfix fns cm pm vnames cands))
   (rewrite-bindings bl gnames gdefs mp cps) (atom? >bl ? bl
      (: nf <bl val <>bl  hit (two? nf && elem <nf gnames)
         ok (hit && targets arch 'group && jgir-ok? gdefs mp && jgir-entry-ok? <nf gdefs mp)   ; a declined group keeps its define-sugar
         ((ok ? <nf nf)
            . ((ok ? (jitgroupirx gdefs <nf arch (cps <nf) mp) val)
                  . (rewrite-bindings >>bl gnames gdefs mp cps)))))
   ; a laid group member is a closure, no lambda the hoist knows: its rows go first, as the hoist
   ; moves a lambda, since a member reads only its params and the group
   (grouptop bl gnames) (: (rows l) (atom? l || atom? >l ? () ([<l <>l] . rows >>l))
      (tail l) (atom? l || atom? >l ? l (tail >>l))
      (up r) (nom? <r && elem <r gnames)
      (catmap id (filter up (rows bl)) + catmap id (filter (r \ !(up r)) (rows bl)) + tail bl))
   ; memo-leak?: a candidate reading a `:`-sibling map free. the group lane touches only a fn's own params, so a free map is a silent miscompile: decline to interp
   (memo-leak? form)
    (: ps <(anat-defs >form)
       mn (filter (p \ atom? <p && two? >p && elem <>p '(tablet hash)) ps)
       !(atom? (filter (p \ (two? <p)
       && !(atom? (filter (m \ occurs? <m >p && !(elem <m ><p)) mn))) ps)))   ; a fn body reading a map name that is not its param
   ; --- group swallow: a member calling an external global int fn would drop the group, so srcrec records every body-less `:`
   ;     (the global-leaking define) and swgather pulls a called global in as a synthetic member, to a fixpoint, emitted as an
   ;     in-blob sibling under the group's one ovf/deopt. groupok?'s grammar rejects a swallowed body over a free var, so it declines, never miscompiles
   ; srcreg: name -> (params . body) once lowered, or the form's shared cell {'form f} until a pull first asks for one of its
   ; names -- forms are recorded by the thousand and pulled by the handful, so the lowering waits for the first pull
   srcreg {}
   (srcdrop _) (map (k \ pin srcreg k 0) (keys srcreg))                                ; the bake's last word: what it recorded stays out of the image
   (swfnpair? pr) (: nf <pr (two? nf && 1 < #nf < 6 && all nom? >nf && distinctp >nf))
   (srcrec form0)
    (two? form0 && <form0 = ': && !(atom? >form0) && 0 = #>form0 % 2 && !(dupbind? form0) ?              ; body-less `:` only, none rebinding
     ({'form form0} @ cell (foldl (\ _ n (pin srcreg n cell)) () (swbnds form0))))
   (swlow c) (peep c 'low 0 ? 0
      (: _ (pin c 'low 1)
         f (c 'form)
         low (plift (lift (delet (loopclose (autospec (deabs (dehof f)))))))   ; autogroup's full lowering
         (foldl (\ _ pr (swfnpair? pr && (: cur (peep srcreg <<pr 0) (cur = 0 || (cur = c))) ?
                            (pin srcreg <<pr (><pr . >pr)) ())) () <(anat-defs >low))))
   (swsrc h) (: d (peep srcreg h 0)                                                   ; a recorded global's lowered pair, or 0
    (? (d == 0) 0
       !(tablet? d) d
       (swlow d,                                                                       ; kind tests throughout: a source list nets, so it is never a truth value
        (: d2 (peep srcreg h 0) (tablet? d2 ? (pin srcreg h 0, 0) d2)))))
   (swuniq l) (? (atom? l) () (elem <l >l) (swuniq >l) (<l . swuniq >l))
   (swbnds e) (map (p \ two? <p ? <<p <p) <(anat-defs >e))                       ; a `:`'s binding names
   ; a `:` anywhere in e binding one name twice (`_` aside, never read): ev scares it, and the passes below key
   ; bindings by name, so it is left whole
   (dupbind? e) (? (atom? e || aquote? e) 0
                   (<e = ':) (!(distinctp (filter (n \ n != '_) (swbnds e))) || any dupbind? >e)
                   (any dupbind? e))
   ; collect call heads, skipping a `\` subform whole (its params never leak). the walk reads lowered source, so an infix
   ; operand never masquerades as a head; bnd = the `:` names + params that filter local heads
   (swwalk e bnd acc) (? (atom? e) acc  (two? e && <e = '\) acc
      (two? e && <e = ':) (foldl (a \ x \ swwalk x (swbnds e + bnd) a) acc >e)
      (: h <e acc2 (nom? h && !(elem h bnd) ? (h . acc) acc)
         (foldl (a \ x \ swwalk x bnd a) acc2 >e)))
   (swgather fns) (: names (map caap fns)                                                 ; enlarge fns with reachable recorded globals, to a fixpoint
      heads (foldl (a \ p \ swwalk >p ><p a) () fns)                                ; the fn's own params bind too
      new (swuniq (filter (h \ !(elem h names) && swsrc h != 0) heads))
      (atom? new ? fns
         (swgather (foldr (\ h a (: d (swsrc h) (((h . <d) . >d) . a))) fns new))))
   ; swhope?: body e could pass groupok? or vok? were every recorded global it calls a member. both grammars take only a
   ;     charm or a param at a leaf and a head that is a grammar word, a candidate or a swallowed global, so a body that fails
   ;     here fails grpfix whatever the swallow lowers -- the check that spares lowering a whole module to learn it
   (swhope? names ps e) (? (charm? e) 1  (atom? e) (elem e ps)
                           (: h <e (nom? h && (elem h '(+ - * // % & | ^ < <= > >= = ? . tally peep pin two? cap cup ucar whole?)
                                               || elem h ps || elem h names || peep srcreg h 0 != 0)
                                      && all (x \ swhope? names ps x) >e)))
   (autogroup form0)
    (srcrec form0, ; before any decline
     (? (atom? form0) form0
       (<form0 != ':) form0
       (atom? >form0) form0
       ; decline a body-less `:`, the global-leaking define every crew file is made of: autogroup is all-or-nothing per form and
       ; only a few one-line integer predicates survive grpfix there, so the whole file would pay the lifting. srcrec still lowers these for the swallow
       (0 = #>form0 % 2) form0
       (memo-leak? form0) form0                                                                ; a `:`-sibling map memo (fact/bell) -> interp, sound
       (dupbind? form0) form0                                                                  ; a name bound twice in one `:` -> ev scares it
       (: form (plift (lift (delet (loopclose (autospec (deabs (dehof form0)))))))
          parsed (anat-defs >form) pairs <parsed
          fns0 (filter (p \ (: nf <p (two? nf && 1 < #nf < 6 && all nom? >nf && distinctp >nf))) pairs)   ; (name p..), 1..4 distinct sym params
          ; swallow called globals -- unless no candidate could join any group
          fns (any (p \ swhope? (map caap fns0) ><p (jgir-lane >p)) fns0 ? (swgather fns0) ())
          (!(two? fns) ? form0
             (: armap (map (p \ [<<p (#<p - 1)]) fns)
                grp (grpfix (map jgir-lane-def fns) armap)                                                        ; the closed glazeable subset
                (? (atom? grp) form0                                                          ; nothing survives -> the original, un-lifted
                   ; a group of swallowed members only rewrites nothing here, so committing the lowered form stakes the file on it for nothing
                   !(ho-any (p \ elem (two? <p ? <<p <p) (map cap grp)) pairs) form0
                   (: gnames (map cap grp)
                      gdefs (filter (p \ elem <<p gnames) fns)
                      mp (tabfact form gnames)
                      (jgir-ok? gdefs mp && any (n \ jgir-entry-ok? n gdefs mp) gnames ? (': . grouptop (rewrite-bindings >form gnames gdefs mp (jgir-copies gdefs)) gnames) form0))))))))   ; a group the lane declines stakes nothing on the lowered form
   ; --- twolow: a complex-recurrence grid becomes the real-pair float grid autonat glazes: each twin param p splits into (p_r p_i),
   ;     twin ops become real-pair arithmetic, call-site twin args split in two; a fixpoint picks the twin params. bit-exact: z*z's imag rides 2*re*im, and scaling by 2 is exact
   (twolow form)
    (:
       (op2 e i)  (>e i)
       (memq x l) (? (atom? l) 0 (<l = x) 1 (memq x >l))
       (negf x)   ['- 0.0 x]
       (zero0? x) (gem? x && x = 0.0)
       (mkadd a b) (? (zero0? a) b (zero0? b) a ['+ a b])
       (mksub a b) (zero0? b ? a ['- a b])
       (mkmul a b) (zero0? a || zero0? b ? 0.0 ['* a b])
       (adefs bs) (atom? >bs ? (() . <bs)                          ; binding list -> (pairs . body)
                     (: r (adefs >>bs) (((<bs . <>bs) . <r) . >r)))
       (fnpair? pr) (two? <pr)
       (fnname pr) <<pr  (fnparams pr) ><pr  (fnbody pr) >pr
       (? !(two? form && <form = ':) form
          (atom? >form) form
          (: parsed (adefs >form) pairs <parsed body >parsed
             (!(all fnpair? pairs) ? form                                      ; only the all-function-def `:` shape
                (: fnames (map fnname pairs)
                   pt {} chg {}                                   ; [fn i] -> 1 if param i of fn is twin
                   tw {} (twname fn p h) (peep tw [fn p h] 0 @ m (mint? m ? m (: n (nom 0) _ (pin tw [fn p h] n) n)))   ; a twin param's half, one mint each
                   ; twin-type inference under env (param-name -> twin bool)
                   (tty e env) (atom? e ? (twin? e || peep env e 0)                      ; a folded twin literal is a twin
                                  (e @ ('twin . _) 1
                                       (('re || 'im) . _) 0
                                       (('+ || '- || '*) a b) (tty a env || tty b env)
                                       ('? _ a b) (tty a env || tty b env)
                                       0))                                         ; a defined-fn call returns int here
                   (mkenv fn ps) (: e {} _ (mke fn ps 0 e) e)
                   (mke fn ps i e) (atom? ps ? e (pin e <ps (peep pt [fn i] 0), mke fn >ps (i + 1) e))
                   (propargs g as i env) (atom? as ? 0
                      ((memq g fnames && tty <as env && !(peep pt [g i] 0) ? (pin pt [g i] 1, pin chg 0 1) 0),
                       propargs g >as (i + 1) env))
                   (walkprop env e) (!(two? e) ? 0
                      (: op <e _ (memq op fnames ? (propargs op >e 0 env) 0) (map (a \ walkprop env a) >e, 0)))
                   (infer _) (pin chg 0 0,                                        ; monotone: flags only flip 0->1
                              map (pr \ walkprop (mkenv (fnname pr) (fnparams pr)) (fnbody pr)) pairs,
                              walkprop {} body,
                              (peep chg 0 0 ? (infer ()) 0))
                   _ (infer ())
                   (anytwin? prs) (atom? prs ? 0 (twfn? (fnname <prs) 0 || anytwin? >prs))
                   (twfn? fn i) (? (peep pt [fn i] 0) 1 (i < 8) (twfn? fn (i + 1)) 0)
                   (!(anytwin? pairs) ? form
                      ; lowering: loR scalar-valued; loT twin-valued -> (re-expr . im-expr)
                      (: (mknmap fn ps) ({} @ m (mkn fn ps 0 m, m))      ; twin param -> (p_r . p_i)
                         (mkn fn ps i m) (atom? ps ? m ((peep pt [fn i] 0 ? (pin m <ps (twname fn <ps 0 . twname fn <ps 1)) 0), mkn fn >ps (i + 1) m))
                         (flatps fn ps i) (atom? ps ? ()
                            (: p <ps rest (flatps fn >ps (i + 1))
                               (peep pt [fn i] 0 ? (twname fn p 0 . (twname fn p 1 . rest)) (p . rest))))
                         (loR e env nm) (atom? e ? e
                            (e @ ['re x] (tty x env ? <(loT x env nm) (loR x env nm))
                                 ['im x] (tty x env ? >(loT x env nm) 0.0)
                                 (: op <e (memq op fnames ? (op . splitargs op >e 0 env nm)
                                               (op . map (a \ loR a env nm) >e)))))
                         (loT2 e env nm) (tty e env ? (loT e env nm) (loR e env nm . 0.0))
                         (loT e env nm) (atom? e ? (twin? e ? (re e . im e) (peep nm e (e . e)))
                            (e @ ['twin u v] (loR u env nm . loR v env nm)
                                 ['twin u] (tty u env ? (: p (loT u env nm) (<p . negf >p)) (loR u env nm . 0.0))
                                 ['+ u v] (: a (loT2 u env nm) b (loT2 v env nm) (mkadd <a <b . mkadd >a >b))
                                 ['- u v] (: a (loT2 u env nm) b (loT2 v env nm) (mksub <a <b . mksub >a >b))
                                 ['* u v] (: a (loT2 u env nm)
                                             (u = v ?                                       ; z*z: imag = 2*ar*ai, one product
                                                (: ar <a ai >a (mksub (mkmul ar ar) (mkmul ai ai) . mkmul (mkmul 2.0 ar) ai))
                                                (: b (loT2 v env nm) ar <a ai >a br <b bi >b
                                                   (mksub (mkmul ar br) (mkmul ai bi) . mkadd (mkmul ar bi) (mkmul ai br)))))
                                 ['? t u v] (: c (loR t env nm) a (loT u env nm) b (loT v env nm)
                                               (['? c <a <b] . ['? c >a >b]))
                                 (e . e)))
                         (splitargs g as i env nm) (atom? as ? ()
                            (: a <as rest (splitargs g >as (i + 1) env nm)
                               (peep pt [g i] 0 ? (: p (loT2 a env nm) (<p . (>p . rest))) (loR a env nm . rest))))
                         (lowerfn pr) (: fn (fnname pr) ps (fnparams pr) bd (fnbody pr) env (mkenv fn ps) nm (mknmap fn ps)
                                         ((fn . flatps fn ps 0) . loR bd env nm))
                         (rebuild lowfns) (atom? lowfns ? (loR body {} {} . ())
                            (: lf <lowfns (<lf . (>lf . rebuild >lowfns))))
                         lows (map lowerfn pairs)
                         ; a twin param read anywhere the lowering does not rewrite would survive as a free name: keep the form
                         (leak? pr lw) (: fn (fnname pr) ps (fnparams pr) (any (i \ peep pt [fn i] 0 && occurs? (ps i) >lw) (rangeL 0 #ps)))
                         (any (i \ leak? (pairs i) (lows i)) (rangeL 0 #pairs) ? form (': . rebuild lows)))))))))
   (autonat form)
    (? !(two? form) form
       !(<form = ':) form
       (atom? >form) form
       (: parsed (anat-defs >form) pairs <parsed
          (!(1 < #pairs) ? form                        ; a recurrence + >=1 loop
             (: recp (afind anat-rec? pairs)
                (!(two? recp) ? form
                   (: recnm <<recp recps ><recp
                      (>recp @ (['? ['? ['< it lim] [cmpop testexpr bound] lt] then _] && lt = ['< it lim])   ; a lowered &&
                         (: cl (classify recps >then) fvars <cl updates <>cl invs (cl 2)
                            looppairs (filter (q \ !(q = recp)) pairs)
                            callees (map anat-callee looppairs)
                            outerp (afind (q \ !(elem <<q callees)) looppairs)   ; the loop no loop calls
                            (!(two? outerp) ? form
                               (: chain (loopchain <<outerp pairs recnm)
                                  D #chain M #invs N #fvars
                                  (!(two? chain && elem cmpop '(< <= > >=) && 0 < N && M + N < 7 && D < 7
                                     && all (anat-fop? (invs + fvars)) (testexpr . bound . updates)
                                     && anat-rec-ok? recps >then it && anat-shape? outerp pairs recp it fvars
                                     && #><outerp = 2) ? form
                                     (: cnames (map cap chain) dims (map caup chain)
                                        margs (last chain 2)
                                        invd (map (iv \ margs (posof iv recps 0)) invs)
                                        starts ('arg . anat-starts outerp pairs recnm)
                                        glam (anat-twin >form <outerp)        ; the interp nest from its args: deopt fallback and =/show
                                        ng (targets arch 'float && all (anat-fop? cnames) invd ? (jitfgridn glam cnames dims starts 2 invs invd fvars updates testexpr cmpop bound lim arch) ())
                                        (lit? ng ? (': . anat-rebind >form <<outerp ng) form))))))
                         form)))))))
   ; compile cache: each source \-expr compiles once, keyed by source, so structurally-equal closures share the native (they are =).
   ; a counting wrapper is not =/show its source, so the trigger is "compile on first request"; pins natives for the run
   cache {}
   (memo e mk) (: g (peep cache e 0) (g ? g (: h (mk e) (pin cache e h, h))))
   ; auto-ev: a whole-form lambda -> native (cached), else the base interpreter. a creation hook cannot sit here: pre-macroexpansion
   ; it would disturb a macro's data args. equal closures may be == (the bake merges equal code); a mint is the unique name
   ; canon: a free nom respelled by the value it names, toward the canonical spelling ((: add +) reads +, link reads .), so a synonym
   ; meets the recognizers, which read source by name. gv is ala's global read, pinned into gvbox by the hook's first closure; before that the spelling stands
   gvbox {}
   gone (mint 0)
   canon-names '(+ - * // % & | ^ < <= > >= = == twin re im cap cup . two? atom? tally peep pin   ; one canonical spelling per value:
                 map filter foldl foldr jot iota net string list)                       ; link reads ., one? reads atom?, ~ reads twin
   ctab {}
   (ctable gv) (peep ctab 'ok 0 ? ctab
                (each canon-names (n \ (: v (gv n gone) (v = gone ? 0 (pin ctab v n)))),
                 pin ctab 'ok 1,
                 ctab))
   (canon e) (: gv (peep gvbox 0 0) mt {}                                                      ; mt: nom -> its answer, one form's worth (tab is value-keyed, and a closure hashes by its body)
                (gv ? (: tab (ctable gv)
                         (cnom x bnd) (elem x bnd ? x
                                        (: c (: m (peep mt x gone)
                                              (m = gone ? (: v (gv x gone) c (v = gone ? 0 (peep tab v 0)) w (peep opwas x gone)
                                                             _ (pin mt x c) _ (w !== gone && v !== w ? (pin opmoved 0 1) 0) c) m))
                                           (cword x c bnd)))
                         (cword x c bnd) (!(nom? c) || elem c bnd ? x c)                   ; c, x's canonical word, unless a binder took it
                         ; an op value a macro, opfix or cprop spliced reads as its word too
                         (cval x bnd) (cword x (x == () ? 0 (peep tab x 0)) bnd)
                         ; an infix word as an operand is parenthesised: (+) reads as the value under any later opfix
                         ops '(+ - * // % & | ^ < <= > >= = .)
                         (co y bnd) (: z (cw y bnd) (nom? z && elem z ops && !(elem z bnd) ? [z] z))
                         (cbinders bs) (atom? >bs ? () (: b <bs ((two? b ? <b b) . cbinders >>bs)))   ; a :'s names, sugared heads too
                         (cw x bnd) (?
                          (nom? x) (cnom x bnd)
                          (atom? x) (cval x bnd)
                          (<x = '\) (atom? >>x ? x                                           ; (\ v): a quote
                                       (: ps (init >x) (. '\ (ps + [(co (last x) (ps + bnd))]))))
                          (<x = ':) (: bnd2 (cbinders >x + bnd)
                                       (cbs bs) (? (atom? bs) bs
                                                   (atom? >bs) [(co <bs bnd2)]
                                                   (: b <bs (. b (. (co <>bs (cps b + bnd2)) (cbs >>bs)))))
                                       (cps k) (atom? k ? () (cps <k + >k))         ; a define's params, curried heads too
                                       (': . cbs >x))
                          (cw <x bnd . map (y \ co y bnd) >x))
                         (co e ()))
                   e))
   ; the integer leaf and the loops are the hook's, read off the thread base-ev writes
   (auto-ev e) (? (atom? e) (ev-run e)                                                 ; an atom has nothing to lower
                  (targets arch 'float && qualfr e) (stale? aopgv e ? (ev-run e) (memo e (l \ jitfr l arch)))
                  ; cask-build a string loop, lower a complex grid to real pairs, then a float-grid nest or an arith group, else interp.
                  ; with no float lane the pairs would only run interpreted, slower than the twins
                  (: l (ev-lower e)  _ (pin opmoved 0 0)  f (canon l)
                     (? (peep opmoved 0 0) (ev-run l)                               ; canon met a word the passes read by name with another value now
                        (ev-run (autogroup (autonat ((targets arch 'float ? twolow id) (castbuild f))))))))
   ; `ev` is orth, which a module layer cannot write, so the boot installs (: ev (cite 'glaze 'ev)). a re-load hands the baked
   ; auto-ev back; a trampoline build (love-tco 0) stays the interpreter, since glazed code Continues by tail-jump, which only the threaded vm honors
   ev (? glaze-loaded? ev
         (0 < love-tco && tablet? (targets arch)) auto-ev   ; an arch with no row keeps the interpreter
         ev)
)

)
(: ev (cite 'glaze 'ev))
; hook -- the native-creation hook. `ala` reads book['natjit] on every closure built: a qualifying body is native-backed
; at creation and deopts into the closure's own bytecode `e`. a fresh cell per ala call keeps == honest. outside the
; `glaze` module on purpose: ala reads (gv 'natjit) and fires/fired? are its probe, so all three must be on the book,
; which a post-egg stream reaches only by a body-less `:`
(: fires {0}                                                              ; closures the hook native-backed
   natjit
    (: arch love-arch
       G (cite 'glaze)                                                    ; not in the module: every name arrives by key
       defercell (cite 'guts 'defercell)  deferpatch (cite 'guts 'deferpatch)    ; off the book, cited before the mop
       hotcell (cite 'guts 'hotcell)  countcell (cite 'guts 'countcell)
       emit (G 'emit)  coreir (G 'coreir)  deoptir (G 'deoptir)
       njit-loop (G 'njit-loop)  njit-loop-n (G 'njit-loop-n)
       calloutinfo (G 'calloutinfo)  jitcalloutx (G 'jitcalloutx)
       calloutinfo-frame (G 'calloutinfo-frame)  njit-calloutframe (G 'njit-calloutframe)
       qualfr (G 'qualfr)  jitfrx (G 'jitfrx)  flo ((G 'targets) arch 'float)  grp ((G 'targets) arch 'group)
       anat-defs (G 'anat-defs)  jgir-ok? (G 'jgir-ok?)  jgir-rerun-ok? (G 'jgir-rerun-ok?)  jitgroupirx (G 'jitgroupirx)  grpfix (G 'grpfix)
       njit-amble (G 'njit-amble)
       ga (G 'glazeasm)                                                   ; the egg's holo till the blob's reload pins its own, glazed;
       _ (pin ga 'f (cite 'holo 'assemble))                               ; the cat's later reopen of holo never moves it
       _ (pin ga 'at (cite 'holo 'assemble-at))
       _ (pin ga 's (cite 'holo 'assemble-str))
       (asm t ir) (ga 'f t ((G 'tsave) t ir))                          ; a blob saves what it uses where the target asks
       gvbox (G 'gvbox)                                                     ; canon reads globals through ala's gv, pinned here on the first closure
       probebox (G 'probebox)  stale? (G 'stale?)  rowgv (G 'rowgv)
       (hit l x) (pin fires () (1 + peep fires () 0), pin fires 'lane l, x)   ; l names the lane, for LOVE_GLAZE_LANES
       ; a closure's name key, the call profile's: its name and the nth of that name, else the last
       ; key and the anonymous ones since. the bake's order drifts across arches, the names do not;
       ; a mint's spelling is its serial, so a mint counts as anonymous
       nms (tablet 0)
       (nmkey nm) (? (nom? nm && !(mint? nm))
                     (: c (1 + peep nms nm 0)  k (show nm + ":" + show c)
                        _ (pin nms nm c)  _ (pin fires 'last k)  _ (pin fires 'an 0)  k)
                     (: c (1 + peep fires 'an 0)  _ (pin fires 'an c)
                        (peep fires 'last "-" + "+" + show c)))
       ; grp-ok?: autogroup's recognizer over the defs jitgroupirx compiles. jgir-ok? only says the ops exist -- a body past
       ; the grammar reaches cggir, whose ? chain ends in a silent () that emits no code
       (grp-ok? gds) (: cands (map (gd \ [<<gd (#<gd - 1)]) gds) (#(grpfix gds cands) = #gds))
       (opnd-ok? ps e) (? (two? e) (all (opnd-ok? ps) >e)  (nom? e) (elem e ps)  1)   ; every operand leaf a frame param: jgir has no slot for a free capture
       (gdefs-ok? gds) (all (gd \ opnd-ok? ><gd >gd) gds)
       threadir (G 'threadir)  leafops (G 'leafops)  thleaf (G 'thleaf)  thloop (G 'thloop)  thcount (G 'thcount)
       ; a nested operand is a native push, and a lane's own pushes are under no stack check: a body
       ; nested past gnest declines to its thread
       gnest 1024
       (nest? x n) (? (n <= 0) 1 (two? x) (any (y \ nest? y (n - 1)) x) 0)
       ; e = the bytecode entry (deopt target), s = the surface (\ frame.. body), a = arity, gv = ala's folded global resolver,
       ; farq = the letrec-local predicate (a farq name is wire-resolved: never gv it, the book namesake is stale), lams = the scope's
       ; lambda siblings ((name . cell)..; entry 0 declines), nm = the letrec name being bound (0 anonymous), ti/ta = the uninterned iop/apx markers, inl = the inner-closure record amble's site reads,
       ; rt = the top scope of the form being compiled, where a compile waiting on a sibling not yet built is deferred to (0: compile now or never).
       ; LOVE_LAZY_GLAZE, read per closure, waits for the closure's first call (hotcell), and the compile sees the siblings as they are then;
       ; outside a bake, a closure made at run time waits for its call past hot-calls (LOVE_GLAZE_HOT=N; off never compiles, any other word at once)
       hot-calls 1024
       ; the calls a closure waits: 0 its first, () at once (a bake, or LOVE_GLAZE_HOT a word), 'off never
       (hot-n gv) (? (getenv "LOVE_LAZY_GLAZE" @ v (string? v && 0 < #v)) 0
                     (gv 'cmdline 0 == 0) ()                                 ; a bake: main.c binds cmdline only past one
                     (getenv "LOVE_GLAZE_HOT" @ v (string? v && 0 < #v))
                      (: v (getenv "LOVE_GLAZE_HOT") (dg i n) (i < #v ? (48 <= v i <= 57 ? (dg (i + 1) (n * 10 + v i - 48)) ()) n) (v = "off" ? 'off (dg 0 0)))
                     hot-calls)
       ; stage 1's compile, in natnow's place, under the same ceiling: the cells and ev's row are
       ; read when it runs
       ; the root's cells are the lets of the lambda ev compiled last: a later compile pins its own back
       ; the hook waits for its module: from the egg a closure may be made before glaze2 is
       ; at a bake a closure met before the module waits on a deferred cell, compiled once the hook is in
       ; and idle. a bake by a call profile keeps a native that loops on itself or that the profile
       ; called often; a counting bake lays a counting cell where no loop is
       (g2jit e s a gv rt lams inl nm) (: _ (peep gvbox 'on 0 ? 0 (pin gvbox 0 gv, pin gvbox 'on 1))   ; canon's globals, as natnow's arm pins them
          hn (hot-n gv)  cl (peep rt 'cells ())  (go _) (pin rt 'cells cl, (cite 'glaze2 'g2hook) e s rt lams inl @ r (r == e ? e (hit 'g2 r)))
          bk (gv 'cmdline 0 == 0)  nk (nmkey nm)                             ; a bake, not a run told to compile as met; the call profile's key
          (cnt _) (bk && gv 'bake-count 0 = 1)
          (prof _) (bk && (peep fires 'kprof () @ () (: v (string? ((cite 'guts 'gv) 'bake-calls 0)) (pin fires 'kprof v, v)) v v))   ; read once: the bake pulls it
          (count _) (countcell e a nk @ c (c == 0 ? e c))
          (tried _) (: T (cite 'glaze2 'g2st)  l0 (peep T 'loop 0)  r (go 0)  [r (peep T 'loop 0 > l0)])   ; the hook's answer, and whether it laid a self loop
          (kept _) (? (cnt 0) (tried 0 @ [r lp] (? lp r (r == e) e (count 0)))
                      !(prof 0) (go 0)
                      ((G 'akeep?) nk) (go 0)
                      (tried 0 @ [r lp] (lp ? r e)))
          (bump k) (pin fires k (1 + peep fires k 0))                         ; the queue's tally: g2qn drained to a native, g2qe left to ev
          M (cite 'glaze2)  hk (tablet? M && lit? (M 'g2hook))
          _ (hk && two? (peep fires 'g2q ()) && !(peep (M 'g2st) 'busy 0)
             ? (: q (fires 'g2q)  _ (pin fires 'g2q ()) (each (rev q) (t \ t 0))) 0)
         (? (hn = 'off) e
            !hk (? !bk e
                   (cnt 0) (count 0)
                   (defercell e a @ () e L (pin fires 'g2q ((_ \ (kept 0 @ r (bump (r == e ? 'g2qe 'g2qn), deferpatch L r))) . peep fires 'g2q ()), L)))
            (charm? hn) (hotcell e a (\ L (deferpatch L (go 0))) hn @ () (go 0) L L)
            (kept 0)))
       (natjit e s a gv farq lams nm ti ta inl rt)
        (getenv "LOVE_GLAZE" = "2" ? (g2jit e s a gv rt lams inl nm)
        (: _ (pin fires 'ix (1 + peep fires 'ix 0))                          ; this closure's place in the bake
           _ (pin fires 'nk (nmkey nm))                                      ; ..and its name key, the call profile's
           _ (peep gvbox 'on 0 ? 0 (pin gvbox 0 gv, pin gvbox 'on 1))          ; canon's globals, from the first closure built, compiled or not. a flag: in an image, reading gv expands it
           hn (hot-n gv)
           gz (rowgv (peep rt 'row {}))                             ; the names as the twin folded them, whatever the book says by the compile
        (? (hn = 'off) e
           (charm? hn)
           (: sv (self-now lams nm)
              L (hotcell e a (\ L (deferpatch L (natnow e s a gz farq (frozen lams nm sv) nm ti ta inl 0))) hn)
              (L == () ? (natnow e s a gz farq lams nm ti ta inl rt) L))
           (: _ (pin fires 'lane 'defer)  r (natnow e s a gz farq lams nm ti ta inl rt)  ix (peep fires 'ix 0)
              ; LOVE_GLAZE_LANES: each closure the bake compiles, by name key and the lane that took it
              _ (getenv "LOVE_GLAZE_LANES" ? (say err ("lane " + show (peep fires 'nk 0) + " " + show (r == e ? 'declined (fires 'lane)) + "\n")) 0)
              (r == e && peep fires 'cc 0 = ix ? (countcell e a (peep fires 'nk 0)) r)))))
       ; the self cell as it is now: a later compile reads its own import row as this one would
       ; a waiting compile keeps only its own value, not a copy of every sibling's row
       (self-now lams nm) (assoc nm lams @ () 0 sc (peep >sc 0 0))
       (frozen lams nm v) (: sc (assoc nm lams) (map (p \ (two? sc && p == sc ? (<p . {0 v}) p)) lams))
       (freeze-self lams nm) (frozen lams nm (self-now lams nm))
       (natnow e s a gv farq lams nm ti ta inl rt)
        (: _ (pin probebox 0 0)
           ps (init >s)  body (last >s)
           deep (nest? body gnest)
           t (deep ? 0 (threadir e leafops))                                                            ; read once for every thread lane
           lf (thleaf t)
           lp (two? lf ? 0 (thloop t))
           (? deep e
              (two? lf) (hit 'leaf (nif (emit (peep (asm arch (coreir arch (init >lf) (last lf) (deoptir arch (a = 1 ? 0 1)))) 'bytes 0)) e a))
              (two? lp) (thcount lp @ [B I op cmp] (hit 'loop (njit-loop B I op cmp e))
                         (hit 'loopn (njit-loop-n (lp 0) (lp 1) (lp 2) (lp 3) (lp 4) (lp 5) e)))
              (stale? gv s) e                                               ; the source lanes read it by name, the thread's off the twin
              !(all nom? ps) e                                                        ; a pattern binder in the frame declines every source lane
              (flo && qualfr s) (hit 'float (jitfrx s arch e))                                      ; deopt to e, never (ev s), which re-enters ala
                (: cs (last s @ [[': GO ['\ I A B] GO2] X Y]   ; the call-out lanes read a loop row as written,
                                (GO == GO2 ? (init s + [[[': [GO I A] B] X Y]]) s) s)   ; (: (go i a) B), not lowered
                   ci (calloutinfo cs)
                   fv (ci && !(farq <ci) && gv <ci 0)
                   (lit? fv ? (ci @ [_ op iv arg] (hit 'callout (jitcalloutx fv cs op iv arg arch)))
                      (calloutinfo-frame cs @ [F N op arg] (hit 'calloutframe (njit-calloutframe cs F N a e op arg arch))
                       ; the group lane: a first-order mutually recursive arith group under the frame, its tail either (entry frame..) --
                       ; flat -- or any arith over group calls through a synthetic ((__outer . frame) . tail) entry. post-feel every def is name (\ p.. B)
                       (: pd (two? body && <body = ': ? (anat-defs >body) ())
                          dds (pd ? <pd ())  tail (pd ? <>pd ())
                          okshape (pd && two? tail && all (dd \ dd @ (n . '\ . _ . _) (nom? n) 0) dds)
                          gdefs (okshape ? (map (dd \ (<dd . init >>dd) . last >>dd) dds) ())     ; ((name p..) . B)
                          gnames (map caap gdefs)
                          flat? (okshape && elem <tail gnames && >tail = ps)
                          osym '__outer  agdefs (okshape ? (gdefs + [((osym . ps) . tail)]) ())
                          (? (grp && flat? && grp-ok? gdefs && jgir-ok? gdefs () && jgir-rerun-ok? gdefs () && gdefs-ok? gdefs)   ; a target with the group lane
                             (hit 'group (jitgroupirx gdefs <tail arch e ()))
                             (grp && okshape && !(elem osym gnames) && opnd-ok? ps tail && grp-ok? agdefs && jgir-ok? agdefs () && jgir-rerun-ok? agdefs () && gdefs-ok? gdefs)
                             (hit 'groupouter (jitgroupirx agdefs osym arch e ()))
                             (: aj (njit-amble s a e gv farq lams nm ti ta inl arch)                 ; the last lane
                                (aj ? (hit 'amble aj)
                                   (defer e s a gv farq lams nm ti ta inl rt))))))))))
       ; a decline that a sibling not yet built may have caused: amble asked again as though every
       ; sibling were (entry 1), and if that would compile, a cell of a native's shape stands in
       ; (defercell) and the compile waits for the end of the form, where deferpatch lays it in. it
       ; sees the siblings as they are by then, and itself as it was here
       (defer e s a gv farq lams nm ti ta inl rt)
        (: (no _) (getenv "LOVE_AMBLE_TRACE2" && puts ("amble-DECLINE: " + show s + "\n"), e)
           (unbuilt? p) (: c (peep >p 0 0) (<p != nm && charm? <c))
           (!(rt && any unbuilt? lams) ? (no 0)
              (: ns (: (go t x) (? (nom? x) (pin t x 1) (two? x) (go (go t <x) >x) t) (go {} s))   ; the names the body spells
                 (wait? p) (unbuilt? p && peep ns <p 0)
                 fk (map (p \ (wait? p ? (<p . {0 (1 . >(peep >p 0 0))}) p)) lams)
                 ok (any wait? lams ?
                       (: _ (pin probebox 0 1)  r (njit-amble s a e gv farq fk nm ti ta inl arch)  _ (pin probebox 0 0)  r)
                       0)
                 (!ok ? (no 0)
                    (: L (defercell e a)
                       lz (freeze-self lams nm)
                       _ (pin rt 'defer ((_ \ (deferpatch L (natnow e s a gv farq lz nm ti ta inl 0))) . peep rt 'defer ()))
                       L)))))
       (tablet? ((G 'targets) arch) ? natjit ()))                         ; the closure, its aliases private; none on an arch with no row
   (fired? n) (n < peep fires () 0)
   ; a function already built, glazed off its thread: the native, or f itself on a decline
   (glaze-thread f) (: j ((cite 'glaze 'jitthread) f love-arch) (lit? j ? j f)))

; walk -- re-declare the prel list walkers through the glazed compiler: the prel originals are egg-baked pre-glaze, these compile
; under the live natjit. bodies verbatim from prel, caap spelled through cap (a free accessor head declines); egg-baked consumers keep the closures they folded.
; all and any walk a list here, the other kinds in allo and anyo, which the glaze declines
(0 < love-tco ?
   (ev '(: (foldl f z l) (? (two? l) (foldl f (f z (cap l)) (cup l)) z)
           (foldr f z l) (? (two? l) (f (cap l) (foldr f z (cup l))) z)
           (filter p l) (? (two? l) (: m (filter p (cup l)) (? (p (cap l)) (. (cap l) m) m)))
           (revcat l acc) (? (two? l) (revcat (cup l) (. (cap l) acc)) acc)
           (rev l) (revcat l ())
           (map f l) (? (two? l) ((\ f x l (. x (map f l))) f (f (cap l)) (cup l)))
           (each l f) (? (two? l) (: _ (f (cap l)) (each (cup l) f)))
           (catmap f l) (cats (map f l))
           (assoc x l) (? (two? l) (? (= x (cap (cap l))) (cap l) (assoc x (cup l))))
           (assq x l) (? (two? l) (? (== x (cap (cap l))) (cap l) (assq x (cup l))))
           (all f l) (? (two? l) (? (f (cap l)) (all f (cup l)) 0) (allo f l))
           (allo f l) (? (tray? l) (? (== f id) (aall l) (allc f (tally l) (tcell l)))
                      (string? l) (allc f (tally l) l)
                      (nom? l) (: t (string l) (allc f (tally t) t))
                      (numeric? l) (? (f l) 1 0)
                      1)
           (any f l) (? (two? l) (? (f (cap l)) 1 (any f (cup l))) (anyo f l))
           (anyo f l) (? (tray? l) (? (== f id) (aany l) (anyc f (tally l) (tcell l)))
                      (string? l) (anyc f (tally l) l)
                      (nom? l) (: t (string l) (anyc f (tally t) t))
                      (numeric? l) (? (f l) 1 0)
                      0)
           (zip a b) (? (two? a) (? (two? b) (. (. (cap a) (cap b)) (zip (cup a) (cup b)))))
           (drop n l) (? n (drop (- n 1) (cup l)) l)
           (take n l) (? n (? (two? l) (. (cap l) (take (- n 1) (cup l)))))
           (init l) (? (two? (cup l)) (. (cap l) (init (cup l))))
           (last l) (? (two? (cup l)) (last (cup l)) (cap l))
           (ldel x l) (? (two? l) (? (= (cap l) x) (cup l) (. (cap l) (ldel x (cup l)))))))
   0)
; the words as the lanes know them, from here on
(: ow (cite 'glaze 'opwas) og (cite 'guts 'gv) om (cite 'glaze 'opmiss)
   (og == () ? 0 (each (cite 'glaze 'opwords) (n \ og n om @ v (v == om ? 0 (pin ow n v))))))   ; a load before the mop has no gv yet
; jot's counted twins again under the live natjit, verbatim from prel, and each walker keyed to
; its twin (prel's jotfuse): the ones re-declared above, by their new values; jotin's rev too
(0 < love-tco ?
   (: jf (cite 'guts 'jotfuse)
      tw (ev '(: (foldn f z x) (? (two? x) (foldl f z (jot x)) (: n (saturate x) (go i a) (? (< i n) (go (+ i 1) (f a i)) a) (go 0 z)))
                 (foldrn f z x) (? (two? x) (foldr f z (jot x)) (: n (saturate x) (go i) (? (< i n) (f i (go (+ i 1))) z) (go 0)))
                 (eachn x f) (? (two? x) (each (jot x) f) (: n (saturate x) (go i) (? (< i n) (: _ (f i) (go (+ i 1)))) (go 0)))
                 (mapn f x) (? (two? x) (map f (jot x)) (: n (saturate x) (go i) (? (< i n) (: e (f i) (. e (go (+ i 1))))) (go 0)))
                 (alln f x) (? (two? x) (all f (jot x)) (: n (saturate x) (go i) (? (< i n) (? (f i) (go (+ i 1)) 0) 1) (go 0)))
                 (anyn f x) (? (two? x) (any f (jot x)) (: n (saturate x) (go i) (? (< i n) (? (f i) 1 (go (+ i 1))) 0) (go 0)))
                 (foldnn f z n) (: (go i a) (? (< i n) (go (+ i 1) (f a i)) a) (go 0 z))
                 (foldrnn f z n) (: (go i) (? (< i n) (f i (go (+ i 1))) z) (go 0))
                 (eachnn n f) (: (go i) (? (< i n) (: _ (f i) (go (+ i 1)))) (go 0))
                 (mapnn f n) (: (go i) (? (< i n) (: e (f i) (. e (go (+ i 1))))) (go 0))
                 (allnn f n) (: (go i) (? (< i n) (? (f i) (go (+ i 1)) 0) 1) (go 0))
                 (anynn f n) (: (go i) (? (< i n) (? (f i) 1 (go (+ i 1))) 0) (go 0))
                 (list foldn foldrn eachn mapn alln anyn foldnn foldrnn eachnn mapnn allnn anynn)))
      (each [['foldl foldl 0] ['foldr foldr 1] ['each each 2] ['map map 3] ['all all 4] ['any any 5]]
            ([nm w i] \ (jf nm @ e (pin jf nm [<e (e 1) (tw i) (tw (i + 6))], pin jf w (jf nm)))),
       pin jf 'filter filter,
       (jf 'ops @ o (pin jf 'ops (take 4 o + [rev] + drop 5 o)))))
   0)
