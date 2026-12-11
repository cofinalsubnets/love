; avr -- the 8-bit avr for holo: one instruction table, its encoder and the chips' facts.
; a word is 16 bits, little-endian; call, jmp, lds and sts carry a second, the low half of a
; row's 32-bit match and mask. decode.l reads the same rows.

(module 'holo
(: ;; what a family has beyond the common core, its pc's bytes on the stack and its e_flags number
   avr-fams {'avr5  ['(mul jmp) 2 5]
             'avr25 [() 2 25]}
   ;; a chip: family, flash bytes, ram's start and size, interrupt vectors
   avr-devs {'atmega32u4 '(avr5 32768 0x100 2560 43)
             'atmega328p '(avr5 32768 0x100 2048 26)
             'attiny85   '(avr25 8192 0x60 512 15)}
   (avr-fam f) (peep avr-fams f () @ r (two? r ? r (scare 'avr-family f)))
   (avr-dev d) (peep avr-devs d () @ r (two? r ? r (scare 'avr-device d)))

   ;; an operand kind: [tag mask base step signed]. the value is base + step * field, the field's
   ;; bits low to high in the mask's. a value rides as (r n) (im n) (rel off) (abs a) (dsp p q) (ptr p)
   avr-kinds {'d5 '(r 0x1f0 0 1 0) 'r5 '(r 0x20f 0 1 0) 'd4 '(r 0xf0 16 1 0) 'r4 '(r 0xf 16 1 0)
              'd3 '(r 0x70 16 1 0) 'r3 '(r 7 16 1 0) 'dw '(r 0xf0 0 2 0) 'rw '(r 0xf 0 2 0)
              'da '(r 0x30 24 2 0) 'rr '(r 0x1f0 0 1 0)           ; rr: one register in both fields
              'k8 '(im 0xf0f 0 1 0) 'k6 '(im 0xcf 0 1 0) 'a6 '(im 0x60f 0 1 0) 'a5 '(im 0xf8 0 1 0)
              'b3 '(im 7 0 1 0) 'b7 '(rel 0x3f8 0 2 1) 'b12 '(rel 0xfff 0 2 1)
              'k22 '(abs 0x1f1ffff 0 2 0) 'k16 '(abs 0xffff 0 1 0)
              'Yq '(dsp 0x2c07 0 1 0) 'Zq '(dsp 0x2c07 0 1 0)}
   (av-get m w) (: (go m w o b) (m = 0 ? o (go (m >> 1) (w >> 1) (m & 1 = 1 ? (o | (w & 1) << b) o) (b + (m & 1)))) (go m w 0 0))
   (av-put m v) (: (go m v o b) (m = 0 ? o (m & 1 = 1 ? (go (m >> 1) (v >> 1) (o | (v & 1) << b) (b + 1)) (go (m >> 1) v o (b + 1)))) (go m v 0 0))
   (av-bits m) (m = 0 ? 0 ((m & 1) + av-bits (m >> 1)))

   avr-ptrs '(("Z+" 1) ("-Z" 2) ("Y+" 9) ("-Y" 10) ("X" 12) ("X+" 13) ("-X" 14))
   ;; a row [name match mask kinds fact]: the fact a family must have, or ()
   (av-r m k r) [<r (r 1) m k (two? >>r ? (r 2) ())]
   avr-tab (catall [
     ;; one register twice, ahead of the two-register rows llvm shows it instead of
     (map (av-r 0xfc00 '(rr)) '((lsl 0x0c00) (rol 0x1c00) (tst 0x2000) (clr 0x2400)))
     (map (av-r 0xfc00 '(d5 r5))
          '((cpc 0x0400) (sbc 0x0800) (add 0x0c00) (cpse 0x1000) (cp 0x1400) (sub 0x1800) (adc 0x1c00)
            (and 0x2000) (eor 0x2400) (or 0x2800) (mov 0x2c00) (mul 0x9c00 mul)))
     [['nop 0 0xffff () ()] ['movw 0x0100 0xff00 '(dw rw) ()] ['muls 0x0200 0xff00 '(d4 r4) 'mul]]
     (map (av-r 0xff88 '(d3 r3)) '((mulsu 0x0300 mul) (fmul 0x0308 mul) (fmuls 0x0380 mul) (fmulsu 0x0388 mul)))
     (map (av-r 0xf000 '(d4 k8)) '((cpi 0x3000) (sbci 0x4000) (subi 0x5000) (ori 0x6000) (andi 0x7000) (ldi 0xe000)))
     [['ldd 0x8000 0xd208 '(d5 Zq) ()] ['ldd 0x8008 0xd208 '(d5 Yq) ()]
      ['std 0x8200 0xd208 '(Zq d5) ()] ['std 0x8208 0xd208 '(Yq d5) ()]
      ['lds 0x90000000 0xfe0f0000 '(d5 k16) ()] ['sts 0x92000000 0xfe0f0000 '(k16 d5) ()]]
     (map (r \ ['ld (0x9000 | r 1) 0xfe0f ['d5 <r] ()]) avr-ptrs)
     (map (r \ ['st (0x9200 | r 1) 0xfe0f [<r 'd5] ()]) avr-ptrs)
     [['lpm 0x9004 0xfe0f ['d5 "Z"] ()] ['lpm 0x9005 0xfe0f ['d5 "Z+"] ()]
      ['elpm 0x9006 0xfe0f ['d5 "Z"] 'elpm] ['elpm 0x9007 0xfe0f ['d5 "Z+"] 'elpm]]
     (map (av-r 0xfe0f '(d5))
          '((pop 0x900f) (push 0x920f) (com 0x9400) (neg 0x9401) (swap 0x9402) (inc 0x9403)
            (asr 0x9405) (lsr 0x9406) (ror 0x9407) (dec 0x940a)))
     (map (av-r 0xfe0e0000 '(k22)) '((jmp 0x940c0000 jmp) (call 0x940e0000 jmp)))
     (map (av-r 0xffff ())
          '((sec 0x9408) (sez 0x9418) (sen 0x9428) (sev 0x9438) (ses 0x9448) (seh 0x9458) (set 0x9468) (sei 0x9478)
            (clc 0x9488) (clz 0x9498) (cln 0x94a8) (clv 0x94b8) (cls 0x94c8) (clh 0x94d8) (clt 0x94e8) (cli 0x94f8)
            (ijmp 0x9409) (eijmp 0x9419 eind) (icall 0x9509) (eicall 0x9519 eind) (ret 0x9508) (reti 0x9518)
            (sleep 0x9588) (break 0x9598) (wdr 0x95a8) (lpm 0x95c8) (elpm 0x95d8 elpm) (spm 0x95e8)))
     (map (av-r 0xff00 '(da k6)) '((adiw 0x9600) (sbiw 0x9700)))
     (map (av-r 0xff00 '(a5 b3)) '((cbi 0x9800) (sbic 0x9900) (sbi 0x9a00) (sbis 0x9b00)))
     [['in 0xb000 0xf800 '(d5 a6) ()] ['out 0xb800 0xf800 '(a6 d5) ()]
      ['rjmp 0xc000 0xf000 '(b12) ()] ['rcall 0xd000 0xf000 '(b12) ()]]
     (map (av-r 0xfc07 '(b7))
          '((brlo 0xf000) (breq 0xf001) (brmi 0xf002) (brvs 0xf003) (brlt 0xf004) (brhs 0xf005) (brts 0xf006) (brie 0xf007)
            (brsh 0xf400) (brne 0xf401) (brpl 0xf402) (brvc 0xf403) (brge 0xf404) (brhc 0xf405) (brtc 0xf406) (brid 0xf407)))
     (map (av-r 0xfe08 '(d5 b3)) '((bld 0xf800) (bst 0xfa00) (sbrc 0xfc00) (sbrs 0xfe00)))])
   (av-long? r) (0xffff < r 2)
   (av-has? fam r) (r 4 = () || elem (r 4) (<(avr-fam fam)))

   ;; a kind's field mask in a row: a two-word row's first word is its high half
   (av-mask r k m) (av-long? r && nelem k '(k22 k16) ? (m << 16) m)
   ;; an operand's field as a kind lays it, or () where it does not fit
   (av-fit k v)
    (peep avr-kinds k () @ f
     (!(two? f) ? (v = ['ptr k] ? 0 ())
      (: n (av-bits (f 1)) x (last v - f 2) q (x // f 3)
         lo (f 4 = 1 ? (0 - (1 << (n - 1))) 0) hi (f 4 = 1 ? ((1 << (n - 1)) - 1) ((1 << n) - 1))
         (<v = <f && (<f != 'dsp || v 1 = (k = 'Yq ? 'Y 'Z)) && x = q * f 3 && lo <= q <= hi
          ? (q & ((1 << n) - 1)) ()))))
   (av-lay1 r k q)
    (peep avr-kinds k () @ f
     (!(two? f) ? 0 (av-put (av-mask r k (f 1)) q | (k = 'rr ? (av-put 0x20f q) 0))))
   ;; a row's word for ops, or ()
   (av-lay r ops)
    (: (go ks vs w) (? !(two? ks) (two? vs ? () w) !(two? vs) ()
                       (av-fit <ks <vs @ q (q = () ? () (go >ks >vs (w | av-lay1 r <ks q)))))
       (go (r 3) ops (r 1)))
   avr-byname (foldl (\ t r (pin t <r (peep t <r () + [r]))) {} avr-tab)
   ;; the bytes of mn's first row to take ops, scaring by name for one the family lacks
   (avr-bytes fam mn ops)
    (: (go rs) (? !(two? rs) (scare 'avr-enc [mn ops])
                  (: w (av-lay <rs ops)
                     (? (w = ()) (go >rs)
                        !(av-has? fam <rs) (scare 'avr-lacks [fam mn])
                        (av-long? <rs) (le16 (w >> 16) + le16 (w & 0xffff))
                        (le16 w))))
       (go (peep avr-byname mn ())))

   ;; the linker's field writer: kind, the field's bytes, S + A, P -> the bytes, () out of reach. as lld
   ;; has them: a branch counts from P + 2, wants an even S + A - P, and only breq's kind checks its reach;
   ;; a pm kind wants an even target, and 16 keeps the low half, so data at 0x800000 up reads as its ram address;
   ;; a gs kind is pm within a word's reach, and out of reach past it, where avr-ld would lay a stub
   (av-set w m q) ((w & (0xffffffff ^ m)) | av-put m q)
   (avr-refix k bs t0 p w)
    (: t (s64 t0) v (t - p - 2) o (bs 0 | (bs 1 << 8)) ev (t % 2 = 0) evv (v % 2 = 0)
       (ldi x) (le16 (av-set o 0xf0f (x & 255)))
       (? (k == 'av7) (evv && -128 <= v <= 126 ? (le16 (av-set o 0x3f8 ((v // 2) & 127))))
          (k == 'av13) (evv ? (le16 (av-set o 0xfff ((v // 2) & 0xfff))))
          (k == 'avcall) (ev ? (t32 (av-set ((o << 16) | bs 2 | (bs 3 << 8)) 0x1f1ffff ((t // 2) & 0x3fffff))))
          (k == 'av16pm) (ev ? (le16 (t // 2)))
          (k == 'av16) (le16 t)
          (k == 'av8) (0 <= t <= 255 ? [t])
          (k == 'avlo8) (ldi t)
          (k == 'avhi8) (ldi (t >> 8))
          (k == 'avlo8neg) (ldi (0 - t))
          (k == 'avhi8neg) (ldi ((0 - t) >> 8))
          (k == 'avlo8pm) (ev ? (ldi (t // 2)))
          (k == 'avhi8pm) (ev ? (ldi ((t // 2) >> 8)))
          (k == 'avlo8gs) (ev && 0 <= t < 0x20000 ? (ldi (t // 2)))
          (k == 'avhi8gs) (ev && 0 <= t < 0x20000 ? (ldi ((t // 2) >> 8)))
          (scare 'avr-refix k)))

   ;; -- the compiler's backend: each IR register a pair, its low register's number here. r0 is
   ;; holo's scratch byte and r1 its zero; Z (r30:r31) its scratch pair; Y (r28:r29) the frame.
   ;; the IR's sp is SP + 1, the lowest byte in use; a call pushes the return address the IR's
   ;; lr cell stands for, so lr's push and pop lay nothing. every reach stays a relocation:
   ;; a branch skips a jmp, a call is a call --
   avr-preg {'r0 24 'r1 22 'r2 20 'r3 18 'r7 26 'r12 26 'r8 16 'r9 14 'r10 12 'r11 10
             'r13 8 'r14 6 'r15 4 'r16 2 'fp 28 'z 30}   ; z: lo.l's lozr, Z already holding the base
   (ap r) (look avr-preg r 'avr-badreg)
   (ao mn ops) (avr-bytes 'avr5 mn ops)
   (aR n) ['r n]
   (aK n) ['im n]
   (a2 mn d s) (ao mn [(aR d) (aR s)])
   (a1 mn d) (ao mn [(aR d)])
   (au16 k) (k & 65535)
   ;; SP from Z, interrupts held over the two halves; the IR's sp is one above it
   (av-wsp _) (catall [(ao 'in [(aR 0) (aK 63)]) (ao 'cli ()) (ao 'out [(aK 62) (aR 31)]) (ao 'out [(aK 63) (aR 0)]) (ao 'out [(aK 61) (aR 30)])])
   (av-rsp _) (catall [(ao 'in [(aR 30) (aK 61)]) (ao 'in [(aR 31) (aK 62)])])
   ;; a byte k into register d: ldi reaches r16 up, the rest through r30; 0 is r1's copy
   (ab-li d k) (? (k & 255 = 0) (a2 'mov d 1)
                  (16 <= d) (ao 'ldi [(aR d) (aK (k & 255))])
                  (catall [(ao 'ldi [(aR 30) (aK (k & 255))]) (a2 'mov d 30)]))
   (aw-li d k) (? (d < 16 && k & 255 = k >> 8 & 255 && k & 255 != 0)   ; one byte twice: r30 once
                  (catall [(ab-li d k) (a2 'mov (d + 1) 30)])
                  (catall [(ab-li d k) (ab-li (d + 1) (k >> 8))]))
   (aw-mov d s) (d = s ? () (a2 'movw d s))
   (avr-li d k) (aw-li (ap d) (au16 k))
   (avr-mov d s) (? (s = 'sp) (catall [(ao 'in [(aR (ap d)) (aK 61)]) (ao 'in [(aR (ap d + 1)) (aK 62)]) (aw-addk (ap d) 1)])
                    (d = 'sp) (catall [(aw-mov 30 (ap s)) (aw-addk 30 -1) (av-wsp 0)])
                    (aw-mov (ap d) (ap s)))
   ;; d += k: adiw on r24 up for 1..63, subi and sbci from r16, else k through Z
   (aw-addk d k0)
    (: k (au16 k0) n (au16 (0 - k))
       (? (k = 0) ()
          (elem d '(24 26 28 30) && k < 64) (ao 'adiw [(aR d) (aK k)])
          (elem d '(24 26 28 30) && n < 64) (ao 'sbiw [(aR d) (aK n)])
          (16 <= d) (catall [(ao 'subi [(aR d) (aK (n & 255))]) (ao 'sbci [(aR (d + 1)) (aK (n >> 8))])])
          (catall [(aw-li 30 k) (a2 'add d 30) (a2 'adc (d + 1) 31)])))
   ;; b op k as a register: Z holds an immediate
   (aw-src b) (reg? b ? [() (ap b)] [(aw-li 30 (au16 b)) 30])
   ;; the two-byte op: lo then hi, op1 on the low byte, op2 the carry's
   (aw-op2 o1 o2 d s) (catall [(a2 o1 d s) (a2 o2 (d + 1) (s + 1))])
   ;; d = a o b for a commutative o
   (aw-comm o1 o2 d0 a0 b)
    (: d (ap d0) a (ap a0)
       (aw-src b @ [bs bn]
          (? (d = bn) (catall [bs (aw-op2 o1 o2 d a)])
             (catall [bs (aw-mov d a) (aw-op2 o1 o2 d bn)]))))
   ;; d = a o b, o not commuting: d may be b, so through Z
   (aw-ncomm o1 o2 d0 a0 b)
    (: d (ap d0) a (ap a0)
       (aw-src b @ [bs bn]
          (? (d = bn && d != a) (catall [bs (aw-mov 30 a) (aw-op2 o1 o2 30 bn) (aw-mov d 30)])
             (catall [bs (aw-mov d a) (aw-op2 o1 o2 d bn)]))))
   (avr-add d a b) (reg? b ? (aw-comm 'add 'adc d a b) (catall [(aw-mov (ap d) (ap a)) (aw-addk (ap d) b)]))
   (avr-sub d a b) (reg? b ? (aw-ncomm 'sub 'sbc d a b) (avr-add d a (0 - b)))
   ;; an immediate a byte at a time: one that changes nothing lays nothing, and's 0 and or's 255
   ;; a constant, xor's 255 com; andi and ori from r16, the rest through r30
   (ab-log o oi n k)
    (? (o = 'and && k = 255 || o != 'and && k = 0) ()
       (o = 'and && k = 0) (a2 'mov n 1)
       (o = 'or && k = 255) (ab-li n 255)
       (o = 'eor && k = 255) (a1 'com n)
       (oi && 16 <= n) (ao oi [(aR n) (aK k)])
       (catall [(ao 'ldi [(aR 30) (aK k)]) (a2 o n 30)]))
   (avr-log o oi d a b)
    (? (reg? b) (aw-comm o o d a b)
       (: dn (ap d) k (au16 b)
          (catall [(aw-mov dn (ap a)) (ab-log o oi dn (k & 255))
                   (av-z2? k (ab-logz o oi dn (k & 255)) ? (a2 o (dn + 1) 30) (ab-log o oi (dn + 1) (k >> 8)))])))
   ;; whether ab-log lays byte k through r30
   (ab-logz o oi n k) (!(k = 0 || k = 255) && !(oi && 16 <= n))
   ;; a word's two bytes alike, the low one already in r30: the high one reads it there
   (av-z2? k z) (k & 255 = k >> 8 && z)
   ;; d = a * b's low word: three byte products into Z, then r1 cleared; a literal in -256..255
   ;; is a byte's, from r30, or r26 when a is in Z
   (avr-mul d a0 b0)
    (? !(reg? b0)
        (: k (au16 b0) x (ap a0 = 30 ? 26 30)
           (catall [(x = 26 ? (ao 'push [(aR 26)]) ()) (ao 'ldi [(aR x) (aK (k & 255))])
                    (av-mulb (ap d) (ap a0) x (k >> 8 ? (ap a0) ()) (x = 26 ? (ao 'pop [(aR 26)]) ()))]))
    (: a (ap a0) (aw-src b0 @ [bs b0n]
       (: b (b0n = 30 ? 26 b0n)
          (catall [bs (b0n = 30 ? (catall [(ao 'push [(aR 26)]) (ao 'push [(aR 27)]) (aw-mov 26 30)]) ())
                   (a2 'mul a b) (aw-mov 30 0) (a2 'mul a (b + 1)) (a2 'add 31 0) (a2 'mul (a + 1) b) (a2 'add 31 0)
                   (a1 'clr 1) (b0n = 30 ? (catall [(ao 'pop [(aR 27)]) (ao 'pop [(aR 26)])]) ()) (aw-mov (ap d) 30)])))))

   ;; d = a * a byte in bn: two products, r31 the hi's partial once a's hi is read; less a's
   ;; low byte from the hi for a negative literal's 255. pre lands before d is written
   (av-mulb dn an bn neg pre)
    (catall [(a2 'mul (an + 1) bn) (a2 'mov 31 0) (a2 'mul an bn) (a2 'add 1 31)
             (neg ? (a2 'sub 1 neg) ()) pre (aw-mov dn 0) (a1 'clr 1)])
   (avr-mulb d a b) (av-mulb (ap d) (ap a) (ap b) () ())
   (avr-mulbb d a b) (catall [(a2 'mul (ap a) (ap b)) (aw-mov (ap d) 0) (a1 'clr 1)])

   ;; byte ops: d's low byte alone, its high left as it was
   (ab-mv d a) (d = a ? () (a2 'mov d a))
   ;; d += k: inc and dec, subi from r16, the rest through r30
   (ab-addk d k)
    (? (k = 0) () (k = 1) (a1 'inc d) (k = 255) (a1 'dec d)
       (16 <= d) (ao 'subi [(aR d) (aK ((256 - k) & 255))])
       (catall [(ao 'ldi [(aR 30) (aK k)]) (a2 'add d 30)]))
   ;; d = a o b for a commuting o
   (avr-bop o d0 a0 b)
    (: d (ap d0) a (ap a0)
       (? (reg? b) (: bn (ap b) (d = bn ? (a2 o d a) (catall [(ab-mv d a) (a2 o d bn)])))
          (o = 'add) (catall [(ab-mv d a) (ab-addk d (au16 b & 255))])
          (catall [(ab-mv d a) (ab-log o (o @ 'and 'andi 'or 'ori _ ()) d (au16 b & 255))])))
   ;; d = a - b: b's own register negated, then a added
   (avr-subb d0 a0 b)
    (: d (ap d0) a (ap a0)
       (? !(reg? b) (catall [(ab-mv d a) (ab-addk d ((0 - au16 b) & 255))])
          (: bn (ap b) (d = bn && d != a ? (catall [(a1 'neg d) (a2 'add d a)]) (catall [(ab-mv d a) (a2 'sub d bn)])))))
   (avr-mulbl d a b)
    (catall [(reg? b ? (a2 'mul (ap a) (ap b)) (catall [(ao 'ldi [(aR 30) (aK (au16 b & 255))]) (a2 'mul (ap a) 30)]))
             (a2 'mov (ap d) 0) (a1 'clr 1)])
   (avr-shlb d k) (: n (ap d) (k & 15 < 8 ? (catall (map (_ \ a1 'lsl n) ^(k & 15))) (a2 'mov n 1)))
   (avr-ldb d base off) (av-at base off 1 @ [bs p q] (catall [bs (av-ldb (ap d) p q)]))
   (avr-cmpb a b) (reg? b ? (a2 'cp (ap a) (ap b)) (av-cpb 'cp (ap a) (au16 b & 255)))
   ;; a global's bytes by lds and sts: the opcode's word, then the address, s + k by R_AVR_16
   (av-gs op n s k) (catall [(le16 (op | n << 4)) [(fix 2 'av16 s ((k & 0xffffffff) << 32))]])
   (avr-ldg d s k) (: n (ap d) (catall [(av-gs 0x9000 n s k) (av-gs 0x9000 (n + 1) s (k + 1))]))
   (avr-ldg1 sx d s k) (: n (ap d) (catall [(av-gs 0x9000 n s k) (sx ? (aw-sx1 n) (a2 'mov (n + 1) 1))]))
   (avr-stg s k v) (: n (ap v) (catall [(av-gs 0x9200 n s k) (av-gs 0x9200 (n + 1) s (k + 1))]))

   ;; the address base + off into a pointer register able to reach it: [bytes ptr q], an offset
   ;; ldd reaches riding Z's displacement, the base left whole in Z (lo.l's lozr reads it there
   ;; again as 'z). a frame slot's sum keeps SREG in r0: a reload may fall between a carry's two ops
   (av-sreg bs) (catall [(ao 'in [(aR 0) (aK 63)]) bs (ao 'out [(aK 63) (aR 0)])])
   (av-at base off n)
    (? (base = 'sp) [(av-sreg (catall [(av-rsp 0) (aw-addk 30 (off + 1))])) 30 0]
       (: b (ap base)
          (? ((b = 28 || b = 30) && 0 <= off && off + n <= 64) [() b off]
             (b != 28 && 0 <= off && off + n <= 64) [(aw-mov 30 b) 30 off]
             (b = 28) [(av-sreg (catall [(aw-mov 30 b) (aw-addk 30 off)])) 30 0]
             [(catall [(aw-mov 30 b) (aw-addk 30 off)]) 30 0])))
   (av-ldb d p q) (ao 'ldd [(aR d) ['dsp (p = 28 ? 'Y 'Z) q]])
   (av-stb p q s) (ao 'std [['dsp (p = 28 ? 'Y 'Z) q] (aR s)])
   ;; a word load: through Z when the base is the destination's own low register
   (avr-ld d base off)
    (av-at base off 2 @ [bs p q]
       (: dn (ap d) (catall [bs (av-ldb dn p q) (av-ldb (dn + 1) p (q + 1))])))
   (avr-ld1 sx d base off)
    (av-at base off 1 @ [bs p q]
       (: dn (ap d) (catall [bs (av-ldb dn p q) (sx ? (aw-sx1 dn) (a2 'mov (dn + 1) 1))])))
   (aw-sx1 dn) (catall [(a2 'mov (dn + 1) dn) (a1 'lsl (dn + 1)) (a2 'sbc (dn + 1) (dn + 1))])
   (avr-st base off s)
    (av-at base off 2 @ [bs p q]
       (: sn (ap s) (catall [bs (av-stb p q sn) (av-stb p (q + 1) (sn + 1))])))
   (avr-st1 base off s) (av-at base off 1 @ [bs p q] (catall [bs (av-stb p q (ap s))]))
   (avr-lea d base off)
    (: dn (ap d)
       (? (base = 'sp) (catall [(ao 'in [(aR dn) (aK 61)]) (ao 'in [(aR (dn + 1)) (aK 62)]) (aw-addk dn (off + 1))])
          (d = 'sp) (catall [(aw-mov 30 (ap base)) (aw-addk 30 (off - 1)) (av-wsp 0)])
          (catall [(aw-mov dn (ap base)) (aw-addk dn off)])))
   (avr-lead d base off) (d = 'sp ? (catall [(aw-mov 30 (ap base)) (aw-addk 30 (off - 1)) (av-wsp 0)]) (avr-lea d base off))
   ;; sp moved by k, a frame's allocation
   (avr-spk k) (catall [(av-rsp 0) (aw-addk 30 k) (av-wsp 0)])
   (avr-addsp op d a b) (? (d = 'sp && a = 'sp && !(reg? b)) (avr-spk (op = 'add ? b (0 - b)))
                           (d = 'sp || a = 'sp) (scare 'avr-sp [op d a b])
                           (op = 'add ? (avr-add d a b) (avr-sub d a b)))
   ;; Z = base + index * scale + disp
   (av-ea base index scale disp)
    (: sh (scale @ 1 0 2 1 4 2 8 3 (scare 'avr-badscale scale))
       (catall [(aw-mov 30 (ap index)) (catall (map (_ \ (catall [(a1 'lsl 30) (a1 'rol 31)])) ^sh))
                (base = 'sp ? (scare 'avr-spx base) (aw-op2 'add 'adc 30 (ap base))) (aw-addk 30 disp)]))
   (avr-ldx w d base index scale disp)
    (: dn (ap d) (catall [(av-ea base index scale disp) (av-ldb dn 30 0)
                          (w = 1 ? (a2 'mov (dn + 1) 1) (av-ldb (dn + 1) 30 1))]))
   (avr-stx w base index scale disp s)
    (: sn (ap s) (catall [(av-ea base index scale disp) (av-stb 30 0 sn) (w = 1 ? () (av-stb 30 1 (sn + 1)))]))
   (avr-leax d base index scale disp) (catall [(av-ea base index scale disp) (aw-mov (ap d) 30)])

   (avr-push s) (s = 'lr ? () (: n (ap s) (catall [(ao 'push [(aR (n + 1))]) (ao 'push [(aR n)])])))
   (avr-pop d) (d = 'lr ? () (: n (ap d) (catall [(ao 'pop [(aR n)]) (ao 'pop [(aR (n + 1))])])))
   (avr-neg d) (: n (ap d) (catall [(a1 'com n) (a1 'com (n + 1)) (ao 'sec ()) (a2 'adc n 1) (a2 'adc (n + 1) 1)]))
   (avr-not d) (: n (ap d) (catall [(a1 'com n) (a1 'com (n + 1))]))
   (avr-sx w d) (w = 1 ? (aw-sx1 (ap d)) ())
   (avr-zx w d) (w = 1 ? (a2 'mov (ap d + 1) 1) ())

   ;; shifts: a byte's move at 8 and up, then one bit a turn
   (av-sh1 op n) (op @ 'shl (catall [(a1 'lsl n) (a1 'rol (n + 1))])
                        'shr (catall [(a1 'lsr (n + 1)) (a1 'ror n)])
                        'sar (catall [(a1 'asr (n + 1)) (a1 'ror n)]))
   ;; by 7, a bit back across a byte's move; by 15, the one bit left over
   (av-sh7 op n)
    (op @ 'shl (catall [(a1 'lsr (n + 1)) (a2 'mov (n + 1) n) (a2 'mov n 1) (a1 'ror (n + 1)) (a1 'ror n)])
          (catall [(a1 'lsl n) (a2 'mov n (n + 1)) (a1 'rol n)
                   (op = 'shr ? (catall [(a2 'mov (n + 1) 1) (a1 'rol (n + 1))]) (a2 'sbc (n + 1) (n + 1)))]))
   (av-sh15 op n)
    (op @ 'shl (catall [(a1 'lsr n) (a2 'mov n 1) (a2 'mov (n + 1) 1) (a1 'ror (n + 1))])
          'shr (catall [(a1 'lsl (n + 1)) (a2 'mov n 1) (a2 'mov (n + 1) 1) (a1 'rol n)])
          (catall [(a1 'lsl (n + 1)) (a2 'sbc n n) (a2 'mov (n + 1) n)]))
   (avr-shift op d c)
    (: n (ap d) k (c & 15)
       (? (k = 7) (av-sh7 op n)
          (k = 15) (av-sh15 op n)
          (k < 8) (catall (map (_ \ av-sh1 op n) ^k))
          (catall [(op @ 'shl (catall [(a2 'mov (n + 1) n) (a2 'mov n 1)])
                         'shr (catall [(a2 'mov n (n + 1)) (a2 'mov (n + 1) 1)])
                         'sar (catall [(a2 'mov n (n + 1)) (a1 'lsl (n + 1)) (a2 'sbc (n + 1) (n + 1))]))
                   (catall (map (_ \ (op @ 'shl (a1 'lsl (n + 1)) 'shr (a1 'lsr n) 'sar (a1 'asr n))) ^(k - 8)))])))
   ;; by a count in c: r0 counts down, the body skipped into at its test
   ;; d = a's low byte over b's high, the hi first when d is a, through r0 when d is both
   (avr-mid d a b)
    (: dn (ap d) an (ap a) bn (ap b)
       (? (dn != an) (catall [(a2 'mov dn (bn + 1)) (a2 'mov (dn + 1) an)])
          (dn != bn) (catall [(a2 'mov (dn + 1) an) (a2 'mov dn (bn + 1))])
          (catall [(a2 'mov 0 an) (a2 'mov dn (bn + 1)) (a2 'mov (dn + 1) 0)])))
   (avr-shiftv op d c)
    (: n (ap d) body (av-sh1 op n) m #body
       (catall [(a2 'mov 0 (ap c)) (ao 'rjmp [['rel m]]) body (a1 'dec 0) (ao 'brpl [['rel (0 - m - 4)]])]))

   ;; compares: cp and cpc leave Z, C and S for the pair, cmpc's carrying a lower word's on;
   ;; a literal byte by cpi, r1 or r30, as ldi keeps the flags. test the and's against zero
   (av-cpb mn n k) (? (k = 0) (a2 mn n 1)
                      (mn = 'cp && 16 <= n) (ao 'cpi [(aR n) (aK k)])
                      (catall [(ao 'ldi [(aR 30) (aK k)]) (a2 mn n 30)]))
   (avr-cmpw lo a b)
    (: an (ap a)
       (reg? b ? (aw-op2 lo 'cpc an (ap b))
          (au16 b @ k (catall [(av-cpb lo an (k & 255))
                               (av-z2? k (k & 255 != 0 && !(lo = 'cp && 16 <= an)) ? (a2 'cpc (an + 1) 30) (av-cpb 'cpc (an + 1) (k >> 8)))]))))
   (avr-test a b)
    (? (!(reg? b) && (au16 b < 256 || au16 b & 255 = 0))
        (: k (au16 b) n (ap a + (k < 256 ? 0 1)) (catall [(a2 'mov 30 n) (ao 'andi [(aR 30) (aK (k < 256 ? k (k >> 8)))])]))
     (catall [(aw-mov 30 (ap a))
             (reg? b ? (aw-op2 'and 'and 30 (ap b)) (catall [(ao 'andi [(aR 30) (aK (au16 b & 255))]) (ao 'andi [(aR 31) (aK (au16 b >> 8))])]))
             (a2 'cp 30 1) (a2 'cpc 31 1)]))
   ;; a condition as [one-branch or two]: (br n) its short branch skipping n bytes when it fails
   av-inv {'eq 'brne 'ne 'breq 'lt 'brge 'ge 'brlt 'below 'brsh 'ae 'brlo 's 'brpl 'ns 'brmi}
   (av-skip cond n)
    (? (peep av-inv cond ()) (ao (av-inv cond) [['rel n]])
       (cond @ 'gt (catall [(ao 'breq [['rel (n + 2)]]) (ao 'brlt [['rel n]])])
               'above (catall [(ao 'breq [['rel (n + 2)]]) (ao 'brlo [['rel n]])])
               'le (catall [(ao 'breq [['rel 2]]) (ao 'brge [['rel n]])])
               'be (catall [(ao 'breq [['rel 2]]) (ao 'brsh [['rel n]])])
               (scare 'avr-badcc cond)))
   (av-jmp label) [(fix 4 'avcall label 0x940c0000)]
   (avr-br cond label) (catall [(av-skip cond 4) (av-jmp label)])
   ;; the relaxer's short forms: a branch its own, or two for a condition with none, and rjmp;
   ;; each a 7- or 13-bit relocation as the long jmp's is
   av-dir {'eq 'breq 'ne 'brne 'lt 'brlt 'ge 'brge 'below 'brlo 'ae 'brsh 's 'brmi 'ns 'brpl}
   (av-w mn ops) (ao mn ops @ bs (bs 0 | bs 1 << 8))
   (av-rel mn label) [(fix 2 'av7 label (av-w mn [['rel 0]]))]
   (av7? v) (-128 <= v <= 126)
   (avr-short ins c rel)
    (? (<ins = 'jmp) (-4096 <= rel - 2 <= 4094 ? [(fix 2 'av13 (ins 1) (av-w 'rjmp [['rel 0]]))])
       ; out of a branch's reach, the condition skips an rjmp
       (: cond (ins 1) l (ins 2) sk (av-skip cond 2) m #sk
          (? (peep av-dir cond () && av7? (rel - 2)) (av-rel (av-dir cond) l)
             (!(peep av-dir cond ()) && av7? (rel - 2) && av7? (rel - 4))
              (cond @ 'gt (catall [(ao 'breq [['rel 2]]) (av-rel 'brge l)])
                      'above (catall [(ao 'breq [['rel 2]]) (av-rel 'brsh l)])
                      'le (catall [(av-rel 'breq l) (av-rel 'brlt l)])
                      'be (catall [(av-rel 'breq l) (av-rel 'brlo l)])
                      ())
             (-4096 <= rel - m - 2 <= 4094) (catall [sk [(fix 2 'av13 l (av-w 'rjmp [['rel 0]]))]])
             ())))
   (avr-set cond d) (: n (ap d) (catall [(a2 'mov n 1) (a2 'mov (n + 1) 1) (av-skip cond 2) (a1 'inc n)]))
   (avr-call label) [(fix 4 'avcall label 0x940e0000)]
   (avr-callr d) (catall [(aw-mov 30 (ap d)) (ao 'icall ())])
   (avr-jmpr d) (catall [(aw-mov 30 (ap d)) (ao 'ijmp ())])
   (avr-jmpt d tl labs) (avr-jmpr d)
   ;; la: ldi's low and high halves, into r16 up or through Z
   (av-ldiw r) (ao 'ldi [(aR r) (aK 0)] @ [lo hi] (lo | hi << 8))
   (avr-la d label)
    (: n (ap d) t (16 <= n ? n 30)
       (catall [[(fix 2 'avlo8 label (av-ldiw t)) (fix 2 'avhi8 label (av-ldiw (t + 1)))] (aw-mov n t)]))
   ;; lapm: a function's word address, as gs() lays it
   (avr-lapm d label)
    (: n (ap d) t (16 <= n ? n 30)
       (catall [[(fix 2 'avlo8pm label (av-ldiw t)) (fix 2 'avhi8pm label (av-ldiw (t + 1)))] (aw-mov n t)]))
   ;; the pair kit's carry ops: two-byte ops whose carry runs through
   (avr-cy o1 o2 d a b)
    (? (reg? b) (aw-ncomm o1 o2 d a b)
       (: dn (ap d) k (au16 b)
          (catall [(aw-mov dn (ap a)) (ab-cy o1 dn (k & 255))
                   (av-z2? k (k & 255 != 0 && !(elem o1 '(sub sbc) && 16 <= dn)) ? (a2 o2 (dn + 1) 30) (ab-cy o2 (dn + 1) (k >> 8)))])))
   ;; a literal byte into a carry op: 0 is r1, subi and sbci from r16, the rest through r30
   (ab-cy o n k)
    (: oi (o @ 'sub 'subi 'sbc 'sbci _ ())
       (? (k = 0) (a2 o n 1)
          (nom? oi && 16 <= n) (ao oi [(aR n) (aK k)])
          (catall [(ao 'ldi [(aR 30) (aK k)]) (a2 o n 30)])))
   (avr-ors d a b) (catall [(aw-comm 'or 'or d a b) (a2 'cp (ap d) 1) (a2 'cpc (ap d + 1) 1)])
   ;; a block of n bytes, a byte a turn through post-increment: the count in a byte register c the
   ;; loop runs down to zero, a first loop of n % 256 turns (0 is 256) and a 256 after for each
   ;; whole 256 left, c zero again at each; the count rides r30, set before Z
   (av-loop c body) (catall [body (a1 'dec c) (ao 'brne [['rel (0 - (#body + 4))]])])
   (av-count c n) (? (n % 256 != 0) (catall [(ao 'ldi [(aR 30) (aK (n % 256))]) (a2 'mov c 30)])
                     (c = 1) ()
                     (a2 'mov c 1))
   (av-turns c n body) (: t (n % 256 = 0 ? 256 (n % 256)) (catall (map (_ \ av-loop c body) ^(1 + (n - t) // 256))))
   ;; copy: Z the source, X the destination, r1 the count, zero again after. X holds no value
   ;; across a form (moon's pool leaves it out), and lo.l's loisr counts it as written here
   (avr-blkcpy d s n)
    (n < 1 ? ()
       (catall [(av-count 1 n) (aw-mov 30 (ap s)) (aw-mov 26 (ap d))
                (av-turns 1 n (catall [(ao 'ld [(aR 0) ['ptr "Z+"]]) (ao 'st [['ptr "X+"] (aR 0)])]))]))
   ;; zero: Z the destination, r0 the count
   (avr-blkz d n)
    (n < 1 ? () (catall [(av-count 0 n) (aw-mov 30 (ap d)) (av-turns 0 n (ao 'st [['ptr "Z+"] (aR 1)]))]))

   avr-emitters (emsof
        [('li . avr-li) ('mov . avr-mov) ('cmp . avr-cmpw 'cp) ('cmpc . avr-cmpw 'cpc) ('test . avr-test)
          ('add . avr-addsp 'add) ('sub . avr-addsp 'sub)
          ('and . avr-log 'and 'andi) ('or . avr-log 'or 'ori) ('xor . avr-log 'eor ())
          ('imul . avr-mul)
          ('adds . avr-cy 'add 'adc) ('adc . avr-cy 'adc 'adc) ('adcs . avr-cy 'adc 'adc)
          ('subs . avr-cy 'sub 'sbc) ('sbc . avr-cy 'sbc 'sbc) ('sbcs . avr-cy 'sbc 'sbc) ('ors . avr-ors)
          ('ld . avr-ld) ('ld2 . avr-ld) ('ldu2 . avr-ld) ('st . avr-st) ('st2 . avr-st)
          ('ld1 . avr-ld1 1) ('ldu1 . avr-ld1 ()) ('st1 . avr-st1)
          ('sx1 . avr-sx 1) ('sx2 . avr-sx 2) ('sx4 . avr-sx 4)
          ('zx1 . avr-zx 1) ('zx2 . avr-zx 2) ('zx4 . avr-zx 4)
          ('shl . avr-shift 'shl) ('shr . avr-shift 'shr) ('sar . avr-shift 'sar)
          ('shlc . (d \ av-sh1 'shl (ap d))) ('rolc . (d \ : n (ap d) (catall [(a1 'rol n) (a1 'rol (n + 1))])))
          ('shrc . (d \ av-sh1 'shr (ap d))) ('sarc . (d \ av-sh1 'sar (ap d)))
          ('rorc . (d \ : n (ap d) (catall [(a1 'ror (n + 1)) (a1 'ror n)])))
          ('mid . avr-mid) ('imulb . avr-mulb) ('imulbb . avr-mulbb)
         ('cmpb . avr-cmpb) ('addb . avr-bop 'add) ('andb . avr-bop 'and) ('orb . avr-bop 'or) ('xorb . avr-bop 'eor)
         ('subb . avr-subb) ('mulb . avr-mulbl) ('lib . (d \ k \ ab-li (ap d) k)) ('negb . (d \ a1 'neg (ap d)))
         ('notb . (d \ a1 'com (ap d))) ('shlb . avr-shlb) ('ldb . avr-ldb)
         ('ldg . avr-ldg) ('ldg1 . avr-ldg1 1) ('ldgu1 . avr-ldg1 ()) ('ldgb . (d \ s \ k \ av-gs 0x9000 (ap d) s k))
         ('stg . avr-stg) ('stg1 . (s \ k \ v \ av-gs 0x9200 (ap v) s k))
          ('shlv . avr-shiftv 'shl) ('shrv . avr-shiftv 'shr) ('sarv . avr-shiftv 'sar)
          ('lea . avr-lead) ('lean . avr-lead) ('leax . avr-leax)
          ('ldx . avr-ldx 2) ('ldxb . avr-ldx 1) ('ldxh . avr-ldx 2) ('stx . avr-stx 2) ('stxb . avr-stx 1)
          ('push . avr-push) ('pop . avr-pop) ('neg . avr-neg) ('not . avr-not)
          ('inc . (d \ avr-add d d 1)) ('dec . (d \ avr-add d d -1))
          ('set . avr-set) ('jmp . av-jmp) ('br . avr-br) ('call . avr-call)
          ('jmpr . avr-jmpr) ('jmpt . avr-jmpt) ('callr . avr-callr) ('la . avr-la) ('lapm . avr-lapm)
          ('blkcpy . avr-blkcpy) ('blkz . avr-blkz)
          ('raw . 1)
          ('ret . (ao 'ret ()))
          ('nop . (le16 0))
          ('trap . (ao 'break ()))])
   (avr-lower ins) (lower-via @ f (lit? f ? (f avr-emitters ins) (scare 'holo-bake-stale 'lower-via)))
   (avr-patch kind target site width aux) (scare 'avr-patch kind)
   _ (defbackend 'avr {'lower avr-lower 'patch avr-patch 'refix avr-refix 'short avr-short 'nop (le16 0) 'eflags (avr-fam 'avr5 2)}))
) ; module 'holo
