; test/uuencli.l -- x64's immediate load as uu terms: `li d v` takes the shortest form, b8+r imm32
; when v zero-extends from 32 bits, rex.w c7 /0 imm32 when it sign-extends, else movabs's b8+r
; imm64. decode inverts encode on every register and 32 values, by evaluation.
; the value is its 64 bits as two of test/uuenc.l's words, low first
(: ul-uu (cite 'uu) ul-lof (ul-uu 'lof) ul-vof (ul-uu 'vof))
(: _ (transcribe 'uu '(defn defq defvc defvcs axm defcx defind elq)))

; --- the encoder ---
(test
 (defind xlq () () (xlquad (lo32 xw hi32 xw) xlq))
 (defn xlqeq (pi v xlq w xlq bool)
   (lam v w (xlq_rect (lam q bool) (lam a b (xlq_rect (lam q bool) (lam c d (andb (xweq a c) (xweq b d))) w)) v)))
 (defn xlsign (pi w xw bool) (lam w (xw_rect (lam q bool) (lam a b c d (xbtop d)) w)))
 ; the forms: a zero-extends from 32 bits, b sign-extends, c takes all 64
 (defind xlf () () (xlfa () xlf) (xlfb () xlf) (xlfc () xlf))
 (defn xlform (pi v xlq xlf)
   (lam v (xlq_rect (lam q xlf) (lam a b
     (lif xlf (xwzero b) xlfa (lif xlf (andb (xweq b (xwfill true)) (xlsign a)) xlfb xlfc))) v)))
 ; b8+r is 10111 and the register's low three bits; c7 /0 takes modrm 11 000 rm
 (defn xlmov (pi d xrg xbyte) (lam d (xrg_rect (lam q xbyte) (lam h a b c (xby true false true true true a b c)) d)))
 (defn xlc7 xbyte (xby true true false false false true true true))
 (defn xlmodrm (pi d xrg xbyte) (lam d (xrg_rect (lam q xbyte) (lam h a b c (xby true true false false false a b c)) d)))
 ; rex 0100WRXB, B the register's high bit
 (defn xlrex (pi w bool d xrg xbyte) (lam w d (xby false true false false w false false (xrgh d))))
 (defn xlenc (pi d xrg v xlq (list xbyte))
   (lam d v (xlq_rect (lam q (list xbyte)) (lam a b
     (let t (lcons xbyte (xlmov d) (xwbytes a))
     (xlf_rect (lam q (list xbyte))
       (lif (list xbyte) (xrgh d) (lcons xbyte (xlrex false d) t) t)
       (lcons xbyte (xlrex true d) (lcons xbyte xlc7 (lcons xbyte (xlmodrm d) (xwbytes a))))
       (lcons xbyte (xlrex true d) (lcat xbyte t (xwbytes b)))
       (xlform v)))) v)))

 ; --- the decoder: a register and a value, or none ---
 (defind xldec () () (xlnone () xldec) (xlsome (d xrg v xlq) xldec))
 ; a first byte 0100wrxb is a rex; b8+r is mov, zero-extending its imm32 without rex.w
 (defn xldecode (pi bs (list xbyte) xldec)
   (lam bs (xbyte_rect (lam q xldec) (lam p7 p6 p5 p4 p3 p2 p1 p0
     (let rx (andb (negb p7) (andb p6 (andb (negb p5) (negb p4))))
     (let t (lif (list xbyte) rx (xbtl bs) bs)
     (let rb (andb rx p0) (let rw (andb rx p3) (let s (xbtl t)
     (xbyte_rect (lam q xldec) (lam o7 o6 o5 o4 o3 o2 o1 o0
       (let mov (andb o7 (andb (negb o6) (andb o5 (andb o4 o3))))
       (xbyte_rect (lam q xldec) (lam m7 m6 m5 m4 m3 m2 m1 m0
         (lif xldec mov
           (xlsome (xreg rb o2 o1 o0)
             (xlquad (xword32 s) (lif xw rw (xword32 (xbtl (xbtl (xbtl (xbtl s))))) (xwfill false))))
           (lif xldec (andb rw (andb (xbyeq (xbhd t) xlc7) (andb m7 (andb m6 (andb (negb m5) (andb (negb m4) (negb m3)))))))
             (let lo (xword32 (xbtl s)) (xlsome (xreg rb m2 m1 m0) (xlquad lo (xwfill (xlsign lo)))))
             xlnone)))
        (xbhd s))))
      (xbhd t))))))))
     (xbhd bs))))

 ; --- the round trip ---
 (defn xlrt (pi d xrg v xlq bool)
   (lam d v (xldec_rect (lam q bool) false (lam e w (andb (xrgeq d e) (xlqeq v w))) (xldecode (xlenc d v)))))
 ; the values: each form's edges, both signs, the 32 and 64 bit tops
 (defn xlvals (list xlq)
   (lcons xlq (xlquad (xword (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false)) (xword (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false)))
   (lcons xlq (xlquad (xword (xby false false false false false false false true) (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false)) (xword (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false)))
   (lcons xlq (xlquad (xword (xby false false true true true true false false) (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false)) (xword (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false)))
   (lcons xlq (xlquad (xword (xby false true true true true true true true) (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false)) (xword (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false)))
   (lcons xlq (xlquad (xword (xby true false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false)) (xword (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false)))
   (lcons xlq (xlquad (xword (xby true true true true true true true true) (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false)) (xword (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false)))
   (lcons xlq (xlquad (xword (xby false true false false false false false false) (xby false true false false false false true false) (xby false false false false true true true true) (xby false false false false false false false false)) (xword (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false)))
   (lcons xlq (xlquad (xword (xby true true true true true true true true) (xby true true true true true true true true) (xby true true true true true true true true) (xby false true true true true true true true)) (xword (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false)))
   (lcons xlq (xlquad (xword (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false) (xby true false false false false false false false)) (xword (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false)))
   (lcons xlq (xlquad (xword (xby true true true true true true true true) (xby true true true true true true true true) (xby true true true true true true true true) (xby true true true true true true true true)) (xword (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false)))
   (lcons xlq (xlquad (xword (xby true true true true true true true true) (xby true true true true true true true true) (xby true true true true true true true true) (xby true true true true true true true true)) (xword (xby true true true true true true true true) (xby true true true true true true true true) (xby true true true true true true true true) (xby true true true true true true true true)))
   (lcons xlq (xlquad (xword (xby true true true true true true true false) (xby true true true true true true true true) (xby true true true true true true true true) (xby true true true true true true true true)) (xword (xby true true true true true true true true) (xby true true true true true true true true) (xby true true true true true true true true) (xby true true true true true true true true)))
   (lcons xlq (xlquad (xword (xby true false false false false false false false) (xby true true true true true true true true) (xby true true true true true true true true) (xby true true true true true true true true)) (xword (xby true true true true true true true true) (xby true true true true true true true true) (xby true true true true true true true true) (xby true true true true true true true true)))
   (lcons xlq (xlquad (xword (xby false true true true true true true true) (xby true true true true true true true true) (xby true true true true true true true true) (xby true true true true true true true true)) (xword (xby true true true true true true true true) (xby true true true true true true true true) (xby true true true true true true true true) (xby true true true true true true true true)))
   (lcons xlq (xlquad (xword (xby true true false false false false false false) (xby true false true true true true false true) (xby true true true true false false false false) (xby true true true true true true true true)) (xword (xby true true true true true true true true) (xby true true true true true true true true) (xby true true true true true true true true) (xby true true true true true true true true)))
   (lcons xlq (xlquad (xword (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false) (xby true false false false false false false false)) (xword (xby true true true true true true true true) (xby true true true true true true true true) (xby true true true true true true true true) (xby true true true true true true true true)))
   (lcons xlq (xlquad (xword (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false)) (xword (xby false false false false false false false true) (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false)))
   (lcons xlq (xlquad (xword (xby false false false false false false false true) (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false)) (xword (xby false false false false false false false true) (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false)))
   (lcons xlq (xlquad (xword (xby true true true true true true true true) (xby true true true true true true true true) (xby true true true true true true true true) (xby true true true true true true true true)) (xword (xby false false false false false false false true) (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false)))
   (lcons xlq (xlquad (xword (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false)) (xword (xby false false false false false false false false) (xby false false false false false false false true) (xby false false false false false false false false) (xby false false false false false false false false)))
   (lcons xlq (xlquad (xword (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false)) (xword (xby false false false false false false false false) (xby true true true true true true true true) (xby true true true true true true true true) (xby true true true true true true true true)))
   (lcons xlq (xlquad (xword (xby true true true true true true true true) (xby true true true true true true true true) (xby true true true true true true true true) (xby true true true true true true true true)) (xword (xby true true true true true true true true) (xby true true true true true true true true) (xby true true true true true true true true) (xby false true true true true true true true)))
   (lcons xlq (xlquad (xword (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false)) (xword (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false) (xby true false false false false false false false)))
   (lcons xlq (xlquad (xword (xby true true true true true true true true) (xby true true true true true true true true) (xby true true true true true true true true) (xby false true true true true true true true)) (xword (xby true true true true true true true true) (xby true true true true true true true true) (xby true true true true true true true true) (xby true true true true true true true true)))
   (lcons xlq (xlquad (xword (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false)) (xword (xby true true true true true true true true) (xby true true true true true true true true) (xby true true true true true true true true) (xby true true true true true true true true)))
   (lcons xlq (xlquad (xword (xby true true true true true true true true) (xby true true true true true true true true) (xby true true true true true true true true) (xby true true true true true true true true)) (xword (xby true true true true true true true false) (xby true true true true true true true true) (xby true true true true true true true true) (xby true true true true true true true true)))
   (lcons xlq (xlquad (xword (xby true true true true false false false false) (xby true true false true true true true false) (xby true false true true true true false false) (xby true false false true true false true false)) (xword (xby false true true true true false false false) (xby false true false true false true true false) (xby false false true true false true false false) (xby false false false true false false true false)))
   (lcons xlq (xlquad (xword (xby false false false true false false false false) (xby false false true false false false false true) (xby false true false false false false true true) (xby false true true false false true false true)) (xword (xby true false false false false true true true) (xby true false true false true false false true) (xby true true false false true false true true) (xby true true true false true true false true)))
   (lcons xlq (xlquad (xword (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false)) (xword (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false) (xby false true false false false false false false)))
   (lcons xlq (xlquad (xword (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false)) (xword (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false) (xby true true false false false false false false)))
   (lcons xlq (xlquad (xword (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false) (xby true false false false false false false false)) (xword (xby true true true true true true true true) (xby true true true true true true true true) (xby true true true true true true true true) (xby false true true true true true true true)))
   (lcons xlq (xlquad (xword (xby true true true true true true true true) (xby true true true true true true true true) (xby true true true true true true true true) (xby true true true true true true true true)) (xword (xby false false false false false false false false) (xby false false false false false false false false) (xby false false false false false false false false) (xby true false false false false false false false)))
   (lnil xlq))))))))))))))))))))))))))))))))))
 (defn xlall bool (lall xrg (lam d (lall xlq (lam v (xlrt d v)) xlvals)) xrgs))
 (defn xlroundtrip (paths bool xlall true) (idpath true)))

; --- the laid encoder: bytes in the kernel, laid, and holo's, by hand; the bytes llvm-mc's
; assembler lays for each. test_encver sweeps all 512 (test/gate/encli.l) ---
(: ul-enc (ul-lof 'xlenc)
   (ul-pw k) (k = 0 ? 1 (2 * ul-pw (k - 1)))
   (ul-bits n k) (map (i \ (n // ul-pw (k - 1 - i)) % 2 = 1 ? 'true 'false) ^k)
   (ul-u64 v) (v < 0 ? (v + ul-pw 64) v)
   (ul-vb v) (map (k \ (ul-u64 v // ul-pw (8 * k)) % 256) ^8)
   (ul-word bs) ('xword . map (b \ 'xby . ul-bits b 8) bs)
   ; laid values, and the kernel's terms
   (ul-lw bs) ('in . 'xword . map (b \ 'in . 'xby . ul-bits b 8) bs)
   (ul-lquad v) (: bs (ul-vb v) ['in 'xlquad (ul-lw (snip bs 0 4)) (ul-lw (snip bs 4 8))])
   (ul-kquad v) (: bs (ul-vb v) ['xlquad (ul-word (snip bs 0 4)) (ul-word (snip bs 4 8))])
   (ul-val bs) (foldl (\ a b (2 * a + (b == 'true ? 1 0))) 0 bs)
   (ul-list v) (v @ ('in 'lcons _ x t) (ul-val >>x . ul-list t) ())
   (ul-kbits v) (v @ ['na f b] (ul-kbits f + [b]) ())
   (ul-kl v) (v @ ['na ['na ['na ['nv 'lcons] _] x] t] (ul-val (ul-kbits x) . ul-kl t) ())
   (ul-laid d v) (ul-list (ul-enc ('in . 'xreg . ul-bits d 4) (ul-lquad v)))
   (ul-kernel d v) (ul-kl (ul-vof 0 ['xlenc ('xreg . ul-bits d 4) (ul-kquad v)]))
   (hexdig k) (k < 10 ? (48 + k) (87 + k))
   (ul-hex bs) (string (catmap (b \ [(hexdig (b // 16)) (hexdig (b % 16))]) bs))
   H (cite 'holo)
   ul-regs '(r0 r1 r2 r3 sp r4 r5 r6 r7 r8 r9 r10 r11 r12 r13 r14)
   (ul-holo d v) (H 'holo-hex 'x64 [['li (ul-regs d) v]])
   ; holo takes a fixnum immediate, and a 32-bit love's fixnums stop near 2**30
   (ul-hcheck v) (lit? H && (charm? v || charm? (ul-pw 40)))
   ; [register value llvm-mc's bytes]
   ul-cases '((0 0 "b800000000")                                  ; movl $0, %eax
              (9 4294967295 "41b9ffffffff")                       ; movl $4294967295, %r9d
              (4 -1 "48c7c4ffffffff")                             ; movq $-1, %rsp
              (13 -2147483648 "49c7c500000080")                   ; movq $-2147483648, %r13
              (2 4294967296 "48ba0000000001000000")               ; movabsq $4294967296, %rdx
              (15 -9223372036854775808 "49bf0000000000000080"))   ; movabsq $-2**63, %r15
   ul-bad (filter (c \ (: d (c 0) v (c 1) l (ul-laid d v)
                       (ul-hex l != c 2 || l != ul-kernel d v || (ul-hcheck v && ul-hex l != ul-holo d v))))
                  ul-cases)
 (test (() = ul-bad)))
