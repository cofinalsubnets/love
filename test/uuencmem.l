; test/uuencmem.l -- x64's base+disp mov load and store as uu terms: rsp and r12 take a sib,
; rbp and r13 a forced disp, the disp the shortest that holds the offset. decode inverts encode on
; both ops, every data and base register and twenty offsets, by evaluation.
; a byte is its eight bits, high first, so the fields are the manual's bit slices; a register is
; four bits, and an offset its 32-bit two's-complement word, four bytes low first
(: um-uu (cite 'uu) um-lof (um-uu 'lof) um-vof (um-uu 'vof))
(: _ (transcribe 'uu '(defn defq defvc defvcs axm defcx defind elq)))

; --- bits, bytes, registers, words ---
(test
 (defn xbeq (pi a bool b bool bool) (lam a b (bool_rect (lam q bool) b (negb b) a)))
 (defind xbyte () () (xby (b7 bool b6 bool b5 bool b4 bool b3 bool b2 bool b1 bool b0 bool) xbyte))
 (defn xbyeq (pi x xbyte y xbyte bool)
   (lam x y (xbyte_rect (lam q bool) (lam a7 a6 a5 a4 a3 a2 a1 a0 (xbyte_rect (lam q bool)
     (lam c7 c6 c5 c4 c3 c2 c1 c0
       (andb (xbeq a7 c7) (andb (xbeq a6 c6) (andb (xbeq a5 c5) (andb (xbeq a4 c4)
       (andb (xbeq a3 c3) (andb (xbeq a2 c2) (andb (xbeq a1 c1) (xbeq a0 c0)))))))))
     y)) x)))
 (defn xbtop (pi x xbyte bool) (lam x (xbyte_rect (lam q bool) (lam a7 a6 a5 a4 a3 a2 a1 a0 a7) x)))
 (defn xbfill (pi c bool xbyte) (lam c (xby c c c c c c c c)))
 (defind xrg () () (xreg (h bool a bool b bool c bool) xrg))
 (defn xrgeq (pi r xrg s xrg bool)
   (lam r s (xrg_rect (lam q bool) (lam h a b c (xrg_rect (lam q bool)
     (lam i d e f (andb (xbeq h i) (andb (xbeq a d) (andb (xbeq b e) (xbeq c f))))) s)) r)))
 (defn xrgh (pi r xrg bool) (lam r (xrg_rect (lam q bool) (lam h a b c h) r)))
 ; the sixteen, rax to r15
 (defn xrgs (list xrg)
   (lcons xrg (xreg false false false false) (lcons xrg (xreg false false false true) (lcons xrg (xreg false false true false) (lcons xrg (xreg false false true true) (lcons xrg (xreg false true false false) (lcons xrg (xreg false true false true) (lcons xrg (xreg false true true false) (lcons xrg (xreg false true true true) (lcons xrg (xreg true false false false) (lcons xrg (xreg true false false true) (lcons xrg (xreg true false true false) (lcons xrg (xreg true false true true) (lcons xrg (xreg true true false false) (lcons xrg (xreg true true false true) (lcons xrg (xreg true true true false) (lcons xrg (xreg true true true true) (lnil xrg))))))))))))))))))
 (defind xmw () () (xmword (w0 xbyte w1 xbyte w2 xbyte w3 xbyte) xmw))
 (defn xmweq (pi v xmw w xmw bool)
   (lam v w (xmw_rect (lam q bool) (lam a b c d (xmw_rect (lam q bool)
     (lam e f g h (andb (xbyeq a e) (andb (xbyeq b f) (andb (xbyeq c g) (xbyeq d h))))) w)) v))))

; --- the encoder ---
(test
 (defind xmop () () (xmld () xmop) (xmst () xmop))
 ; 8b and 89: mov r64, r/m64 and mov r/m64, r64
 (defn xmopc (pi o xmop xbyte)
   (lam o (xmop_rect (lam q xbyte) (xby true false false false true false true true) (xby true false false false true false false true) o)))
 (defn xmopeq (pi o xmop p xmop bool) (lam o p (xbyeq (xmopc o) (xmopc p))))
 (defn xmzero (pi w xmw bool) (lam w (xmweq w (xmword (xbfill false) (xbfill false) (xbfill false) (xbfill false)))))
 ; a disp8 holds the word when its upper bytes are the sign of the low one
 (defn xmfits8 (pi w xmw bool) (lam w (xmw_rect (lam q bool) (lam a b c d (let e (xbfill (xbtop a))
   (andb (xbyeq b e) (andb (xbyeq c e) (xbyeq d e))))) w)))
 ; mod as its two bits: 00 none, 01 disp8, 10 disp32. mod 00 with rbp or r13 is rip-relative,
 ; so they take a disp even at zero
 (defind xmm () () (xmm0 () xmm) (xmm8 () xmm) (xmm32 () xmm))
 (defn xmmod (pi bp bool w xmw xmm)
   (lam bp w (lif xmm (andb (xmzero w) (negb bp)) xmm0 (lif xmm (xmfits8 w) xmm8 xmm32))))
 (defn xmm1 (pi m xmm bool) (lam m (xmm_rect (lam q bool) false false true m)))
 (defn xmm0b (pi m xmm bool) (lam m (xmm_rect (lam q bool) false true false m)))
 (defn xmdisp (pi m xmm w xmw (list xbyte))
   (lam m w (xmw_rect (lam q (list xbyte)) (lam a b c d
     (xmm_rect (lam q (list xbyte)) (lnil xbyte) (lcons xbyte a (lnil xbyte))
       (lcons xbyte a (lcons xbyte b (lcons xbyte c (lcons xbyte d (lnil xbyte))))) m)) w)))
 ; rex 0100WRXB, W set, R the data's high bit, B the base's
 (defn xmrex (pi d xrg b xrg xbyte) (lam d b (xby false true false false true (xrgh d) false (xrgh b))))
 (defn xmenc (pi o xmop d xrg b xrg w xmw (list xbyte))
   (lam o d b w (xrg_rect (lam q (list xbyte)) (lam bh ba bb bc (xrg_rect (lam q (list xbyte)) (lam dh da db dc
     ; rm 100 (rsp, r12) escapes to a sib; rm 101 (rbp, r13) is bp-like
     (let sib (andb ba (andb (negb bb) (negb bc))) (let m (xmmod (andb ba (andb (negb bb) bc)) w)
     (lcons xbyte (xmrex d b) (lcons xbyte (xmopc o)
       (lcons xbyte (xby (xmm1 m) (xmm0b m) da db dc ba bb bc)
         (lcat xbyte (lif (list xbyte) sib (lcons xbyte (xby false false true false false true false false) (lnil xbyte)) (lnil xbyte))
           (xmdisp m w)))))))) d)) b)))

 ; --- the decoder ---
 (defind xmdec () () (xmnone () xmdec) (xmsome (o xmop d xrg b xrg w xmw) xmdec))
 (defn xbhd (pi l (list xbyte) xbyte) (lam l (lrec xbyte (lam q xbyte) (xbfill false) (lam x t ih x) l)))
 (defn xbtl (pi l (list xbyte) (list xbyte)) (lam l (lrec xbyte (lam q (list xbyte)) (lnil xbyte) (lam x t ih t) l)))
 (defn xmword32 (pi t (list xbyte) xmw)
   (lam t (xmword (xbhd t) (xbhd (xbtl t)) (xbhd (xbtl (xbtl t))) (xbhd (xbtl (xbtl (xbtl t)))))))
 (defn xmword8 (pi a xbyte xmw) (lam a (let e (xbfill (xbtop a)) (xmword a e e e))))
 (defn xmdecode (pi bs (list xbyte) xmdec)
   (lam bs (let rest (xbtl (xbtl (xbtl bs)))
     (xbyte_rect (lam q xmdec) (lam r7 r6 r5 r4 rw rr rx rb
       (xbyte_rect (lam q xmdec) (lam m1 m0 g2 g1 g0 a2 a1 a0
         (let sib (andb a2 (andb (negb a1) (negb a0)))
         (let tail (lif (list xbyte) sib (xbtl rest) rest)
         (let base (xbyte_rect (lam q xrg) (lam s7 s6 s5 s4 s3 s2 s1 s0
                     (lif xrg sib (xreg rb s2 s1 s0) (xreg rb a2 a1 a0))) (xbhd rest))
         (let w (lif xmw (andb (negb m1) (negb m0)) (xmword (xbfill false) (xbfill false) (xbfill false) (xbfill false))
                  (lif xmw m0 (xmword8 (xbhd tail)) (xmword32 tail)))
         (let oc (xbhd (xbtl bs))
         (lif xmdec (xbyeq oc (xmopc xmld)) (xmsome xmld (xreg rr g2 g1 g0) base w)
           (lif xmdec (xbyeq oc (xmopc xmst)) (xmsome xmst (xreg rr g2 g1 g0) base w) xmnone))))))))
         (xbhd (xbtl (xbtl bs)))))
       (xbhd bs)))))

 ; --- the round trip ---
 (defn xmrt (pi o xmop d xrg b xrg w xmw bool)
   (lam o d b w (xmdec_rect (lam q bool) false
     (lam p e f v (andb (xmopeq o p) (andb (xrgeq d e) (andb (xrgeq b f) (xmweq w v)))))
     (xmdecode (xmenc o d b w)))))
 ; the offsets: every mod class, both signs, the byte edges
 (defn xmoffs (list xmw)
   (lcons xmw (xmword (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false))
   (lcons xmw (xmword (xby false false false false false false false true) (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false))
   (lcons xmw (xmword (xby true true true true true true true true) (xby true true true true true true true true) (xby true true true true true true true true) (xby true true true true true true true true))
   (lcons xmw (xmword (xby false false false false true false false false) (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false))
   (lcons xmw (xmword (xby true true true true true false false false) (xby true true true true true true true true) (xby true true true true true true true true) (xby true true true true true true true true))
   (lcons xmw (xmword (xby false true true false false true false false) (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false))
   (lcons xmw (xmword (xby true false false true true true false false) (xby true true true true true true true true) (xby true true true true true true true true) (xby true true true true true true true true))
   (lcons xmw (xmword (xby false true true true true true true true) (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false))
   (lcons xmw (xmword (xby true false false false false false false true) (xby true true true true true true true true) (xby true true true true true true true true) (xby true true true true true true true true))
   (lcons xmw (xmword (xby true false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false))
   (lcons xmw (xmword (xby true false false false false false false false) (xby true true true true true true true true) (xby true true true true true true true true) (xby true true true true true true true true))
   (lcons xmw (xmword (xby false true true true true true true true) (xby true true true true true true true true) (xby true true true true true true true true) (xby true true true true true true true true))
   (lcons xmw (xmword (xby true true true true true true true true) (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false))
   (lcons xmw (xmword (xby false false false false false false false false) (xby true true true true true true true true) (xby true true true true true true true true) (xby true true true true true true true true))
   (lcons xmw (xmword (xby false false false false false false false false) (xby false false false true false false false false) (xby false false false false false false false false) (xby false false false false false false false false))
   (lcons xmw (xmword (xby false false false false false false false false) (xby true true true true false false false false) (xby true true true true true true true true) (xby true true true true true true true true))
   (lcons xmw (xmword (xby true false true false false false false false) (xby true false false false false true true false) (xby false false false false false false false true) (xby false false false false false false false false))
   (lcons xmw (xmword (xby false true true false false false false false) (xby false true true true true false false true) (xby true true true true true true true false) (xby true true true true true true true true))
   (lcons xmw (xmword (xby false false false false false false false false) (xby true false false true false true false false) (xby false false true true false true false true) (xby false true true true false true true true))
   (lcons xmw (xmword (xby false false false false false false false false) (xby false true true false true true false false) (xby true true false false true false true false) (xby true false false false true false false false))
   (lnil xmw))))))))))))))))))))))
 (defn xmops (list xmop) (lcons xmop xmld (lcons xmop xmst (lnil xmop))))
 (defn xmall bool 
   (lall xmop (lam o (lall xrg (lam d (lall xrg (lam b (lall xmw (lam w (xmrt o d b w)) xmoffs)) xrgs)) xrgs)) xmops))
 (defn xmroundtrip (paths bool xmall true) (idpath true)))

; --- the laid encoder: bytes in the kernel, laid, and holo's, by hand; the bytes llvm-mc's
; assembler lays for each. test_encver sweeps all 10240 (test/gate/encver.l) ---
(: um-enc (um-lof 'xmenc)
   (um-pw k) (k = 0 ? 1 (2 * um-pw (k - 1)))
   (um-bits n k) (map (i \ (n // um-pw (k - 1 - i)) % 2 = 1 ? 'true 'false) ^k)
   (um-u32 off) (off < 0 ? (off + 4294967296) off)
   (um-wb off) (map (k \ (um-u32 off // um-pw (8 * k)) % 256) ^4)
   ; laid values, and the kernel's terms
   (um-lreg r) ('in . 'xreg . um-bits r 4)
   (um-lword off) ('in . 'xmword . map (b \ 'in . 'xby . um-bits b 8) (um-wb off))
   (um-kword off) ('xmword . map (b \ 'xby . um-bits b 8) (um-wb off))
   (um-val bs) (foldl (\ a b (2 * a + (b == 'true ? 1 0))) 0 bs)
   (um-list v) (v @ ('in 'lcons _ x t) (um-val >>x . um-list t) ())
   (um-kbits v) (v @ ['na f b] (um-kbits f + [b]) ())
   (um-kl v) (v @ ['na ['na ['na ['nv 'lcons] _] x] t] (um-val (um-kbits x) . um-kl t) ())
   (um-laid o d b off) (um-list (um-enc ['in o] (um-lreg d) (um-lreg b) (um-lword off)))
   (um-kernel o d b off) (um-kl (um-vof 0 ['xmenc o ('xreg . um-bits d 4) ('xreg . um-bits b 4) (um-kword off)]))
   (hexdig k) (k < 10 ? (48 + k) (87 + k))
   (um-hex bs) (string (catmap (b \ [(hexdig (b // 16)) (hexdig (b % 16))]) bs))
   H (cite 'holo)
   ue-regs '(r0 r1 r2 r3 sp r4 r5 r6 r7 r8 r9 r10 r11 r12 r13 r14)
   (um-holo o d b off) (: r (ue-regs d) q (ue-regs b)
                          (H 'holo-hex 'x64 (o == 'xmld ? [['ld r q off]] [['st q off r]])))
   ; [op data base offset llvm-mc's bytes]
   um-cases '((xmld 0 4 0 "488b0424")                    ; mov rax, [rsp]: a sib
              (xmld 2 13 0 "498b5500")                   ; mov rdx, [r13]: a forced disp8
              (xmst 9 12 -129 "4d898c247fffffff")        ; mov [r12-129], r9: sib and disp32
              (xmld 1 5 127 "488b4d7f")                  ; mov rcx, [rbp+127]
              (xmst 15 0 128 "4c89b880000000")           ; mov [rax+128], r15
              (xmst 6 11 -2000000000 "4989b3006cca88"))  ; mov [r11-2000000000], rsi
   um-bad (filter (c \ (: o (c 0) d (c 1) b (c 2) off (c 3) l (um-laid o d b off)
                       (um-hex l != c 4 || l != um-kernel o d b off || (lit? H && um-hex l != um-holo o d b off))))
                  um-cases)
 (test (() = um-bad)))
