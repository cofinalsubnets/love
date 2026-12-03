; test/uuenc.l -- x64's reg-direct encoder (mov and six alu ops: rex, opcode, modrm mod=11) as
; uu terms: decode inverts encode on every op and every pair of the 16 registers, by evaluation.
; uu2l lays the proved encoder as love, the kernel holds the laid bytes, and they hold holo's.
; a byte is its eight bits, high first, so the fields are the manual's bit slices; a register is
; four bits, and a word four bytes, low first. test/uuencmem.l and test/uuencli.l share them
(: ue-uu (cite 'uu) ue-lof (ue-uu 'lof) ue-vof (ue-uu 'vof))
(: _ (transcribe 'uu '(defn defq defvc defvcs axm defcx defind elq)))

; --- bits, bytes, registers ---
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
 (defn xbhd (pi l (list xbyte) xbyte) (lam l (lrec xbyte (lam q xbyte) (xbfill false) (lam x t ih x) l)))
 (defn xbtl (pi l (list xbyte) (list xbyte)) (lam l (lrec xbyte (lam q (list xbyte)) (lnil xbyte) (lam x t ih t) l)))
 ; a 32-bit word, four bytes low first
 (defind xw () () (xword (w0 xbyte w1 xbyte w2 xbyte w3 xbyte) xw))
 (defn xweq (pi v xw w xw bool)
   (lam v w (xw_rect (lam q bool) (lam a b c d (xw_rect (lam q bool)
     (lam e f g h (andb (xbyeq a e) (andb (xbyeq b f) (andb (xbyeq c g) (xbyeq d h))))) w)) v)))
 (defn xwfill (pi c bool xw) (lam c (let e (xbfill c) (xword e e e e))))
 (defn xwzero (pi w xw bool) (lam w (xweq w (xwfill false))))
 (defn xwbytes (pi w xw (list xbyte))
   (lam w (xw_rect (lam q (list xbyte)) (lam a b c d
     (lcons xbyte a (lcons xbyte b (lcons xbyte c (lcons xbyte d (lnil xbyte)))))) w)))
 (defn xword32 (pi t (list xbyte) xw)
   (lam t (xword (xbhd t) (xbhd (xbtl t)) (xbhd (xbtl (xbtl t))) (xbhd (xbtl (xbtl (xbtl t))))))))

; --- the model ---
(test
 (defind xeop () () (xemov () xeop) (xeadd () xeop) (xesub () xeop) (xeand () xeop)
                    (xeor () xeop) (xexor () xeop) (xecmp () xeop))
 ; the primary opcode of the r/m64, r64 form: r/m the dest, reg the src
 (defn xeopc (pi o xeop xbyte) (lam o (xeop_rect (lam q xbyte) (xby true false false false true false false true) (xby false false false false false false false true) (xby false false true false true false false true) (xby false false true false false false false true) (xby false false false false true false false true) (xby false false true true false false false true) (xby false false true true true false false true) o)))
 (defn xeoqb (pi a xeop b xeop bool) (lam a b (xbyeq (xeopc a) (xeopc b))))
 ; rex 0100WRXB: R the src's high bit (modrm.reg), B the dest's (modrm.rm); W=0 zeroes
 (defn xerex (pi w bool d xrg s xrg xbyte) (lam w d s (xby false true false false w (xrgh s) false (xrgh d))))
 ; modrm 11 reg rm
 (defn xemodrm (pi d xrg s xrg xbyte)
   (lam d s (xrg_rect (lam q xbyte) (lam dh da db dc (xrg_rect (lam q xbyte) (lam sh sa sb sc
     (xby true true sa sb sc da db dc)) s)) d)))
 ; xor r,r zeroes through the 32-bit form: no W, and no rex at all below r8
 (defn xezero (pi o xeop d xrg s xrg bool) (lam o d s (andb (xeoqb o xexor) (xrgeq d s))))
 (defn xeenc (pi o xeop d xrg s xrg (list xbyte))
   (lam o d s (let t (lcons xbyte (xeopc o) (lcons xbyte (xemodrm d s) (lnil xbyte)))
     (lif (list xbyte) (xezero o d s)
       (lif (list xbyte) (xrgh d) (lcons xbyte (xerex false d s) t) t)
       (lcons xbyte (xerex true d s) t)))))

 ; --- the decoder: an op, a dest and a src, or none ---
 (defind xeoo () () (xeono () xeoo) (xeoso (o xeop) xeoo))
 (defind xedec () () (xenone () xedec) (xesome (o xeop d xrg s xrg) xedec))
 (defn xedop (pi b xbyte xeoo)
   (lam b (lif xeoo (xbyeq (xby true false false false true false false true) b) (xeoso xemov) (lif xeoo (xbyeq (xby false false false false false false false true) b) (xeoso xeadd) (lif xeoo (xbyeq (xby false false true false true false false true) b) (xeoso xesub) (lif xeoo (xbyeq (xby false false true false false false false true) b) (xeoso xeand) (lif xeoo (xbyeq (xby false false false false true false false true) b) (xeoso xeor) (lif xeoo (xbyeq (xby false false true true false false false true) b) (xeoso xexor) (lif xeoo (xbyeq (xby false false true true true false false true) b) (xeoso xecmp) xeono)))))))))
 ; a first byte 0100xxxx is a rex; none of the opcodes is, so without one the bare rex 40 stands
 ; in. both arms of a bool_rect are evaluated, so the bytes are chosen first and decoded once
 (defn xedecode (pi bs (list xbyte) xedec)
   (lam bs (let b0 (xbhd bs) (let b1 (xbhd (xbtl bs))
     (xbyte_rect (lam q xedec) (lam p7 p6 p5 p4 p3 p2 p1 p0
       (let rx (andb (negb p7) (andb p6 (andb (negb p5) (negb p4))))
       (xbyte_rect (lam q xedec) (lam r7 r6 r5 r4 rw rr rs rb
         (xbyte_rect (lam q xedec) (lam m1 m0 g2 g1 g0 a2 a1 a0
           (xeoo_rect (lam q xedec) xenone
             (lam o (lif xedec (andb m1 m0) (xesome o (xreg rb a2 a1 a0) (xreg rr g2 g1 g0)) xenone))
             (xedop (lif xbyte rx b1 b0))))
           (lif xbyte rx (xbhd (xbtl (xbtl bs))) b1)))
         (lif xbyte rx b0 (xby false true false false false false false false)))))
       b0)))))

 ; --- the round trip, over the whole finite domain ---
 (defn xert (pi o xeop d xrg s xrg bool)
   (lam o d s (xedec_rect (lam q bool) false
     (lam p e f (andb (xeoqb o p) (andb (xrgeq d e) (xrgeq s f)))) (xedecode (xeenc o d s)))))
 (defn xeops (list xeop)
   (lcons xeop xemov (lcons xeop xeadd (lcons xeop xesub (lcons xeop xeand
     (lcons xeop xeor (lcons xeop xexor (lcons xeop xecmp (lnil xeop)))))))))
 (defn xeall bool
   (lall xeop (lam o (lall xrg (lam d (lall xrg (lam s (xert o d s)) xrgs)) xrgs)) xeops))
 (defn xeroundtrip (paths bool xeall true) (idpath true)))

; --- the laid encoder: bytes in the kernel, laid, and holo's, by hand. test_encver sweeps all
; 1792 and has llvm-mc read the laid bytes back (test/gate/encver.l) ---
(: ue-ops '((xemov mov m) (xeadd add a) (xesub sub a) (xeand and a) (xeor or a) (xexor xor a) (xecmp cmp m))
   ; holo's registers by hardware number: r0..r3 rax..rbx, r4..r6 rbp rsi rdi, r7..r14 r8..r15, sp rsp
   ue-regs '(r0 r1 r2 r3 sp r4 r5 r6 r7 r8 r9 r10 r11 r12 r13 r14)
   ue-enc (ue-lof 'xeenc)
   (ue-pw k) (k = 0 ? 1 (2 * ue-pw (k - 1)))
   (ue-bits n k) (map (i \ (n // ue-pw (k - 1 - i)) % 2 = 1 ? 'true 'false) ^k)
   (ue-val bs) (foldl (\ a b (2 * a + (b == 'true ? 1 0))) 0 bs)
   (ue-list v) (v @ ('in 'lcons _ x t) (ue-val >>x . ue-list t) ())
   (ue-laid o d s) (ue-list (ue-enc ['in o] ('in . 'xreg . ue-bits d 4) ('in . 'xreg . ue-bits s 4)))
   ; the kernel's own bytes: its list is a neutral spine of lcons, a byte one of xby
   (ue-kbits v) (v @ ['na f b] (ue-kbits f + [b]) ())
   (ue-kl v) (v @ ['na ['na ['na ['nv 'lcons] _] x] t] (ue-val (ue-kbits x) . ue-kl t) ())
   (ue-kernel o d s) (ue-kl (ue-vof 0 ['xeenc o ('xreg . ue-bits d 4) ('xreg . ue-bits s 4)]))
   (ue-hex bs) (string (catmap (b \ [(hexdig (b // 16)) (hexdig (b % 16))]) bs))
   (hexdig k) (k < 10 ? (48 + k) (87 + k))
   H (cite 'holo)
   (ue-holo o d s) (: r (ue-regs d) q (ue-regs s) m (o 1)
                      (H 'holo-hex 'x64 (o 2 == 'a ? [[m r r q]] [[m r q]])))
   ; low and high registers each side, and r,r for xor's zeroing forms
   ue-cases (catmap (o \ map (p \ [o (p 0) (p 1)]) '((0 1) (3 9) (8 15) (12 4) (5 5) (9 9))) ue-ops)
   ue-bad (filter (c \ (: o <(c 0) d (c 1) s (c 2) l (ue-laid o d s)
                        (l != ue-kernel o d s || (lit? H && ue-hex l != ue-holo (c 0) d s))))
                  ue-cases)
 (test (() = ue-bad)
       ("4889c8" = ue-hex (ue-laid 'xemov 0 1))      ; mov rax, rcx
       ("4d01f9" = ue-hex (ue-laid 'xeadd 9 15))     ; add r9, r15
       ("31ed" = ue-hex (ue-laid 'xexor 5 5))        ; xor ebp, ebp
       ("4531c9" = ue-hex (ue-laid 'xexor 9 9))      ; xor r9d, r9d
       ("4839e3" = ue-hex (ue-laid 'xecmp 3 4))))    ; cmp rbx, rsp
