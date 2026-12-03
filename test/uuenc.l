; test/uuenc.l -- x64's reg-direct encoder (mov and six alu ops: rex, opcode, modrm mod=11) as
; uu terms: decode inverts encode on every op and every pair of the 16 registers, by evaluation.
; uu2l lays the proved encoder as love, the kernel holds the laid bytes, and they hold holo's
(: ue-uu (cite 'uu) ue-lof (ue-uu 'lof) ue-vof (ue-uu 'vof))
(: _ (transcribe 'uu '(defn defq defvc defvcs axm defcx defind elq)))

; --- the model ---
(test
 (defind xeop () () (xemov () xeop) (xeadd () xeop) (xesub () xeop) (xeand () xeop)
                    (xeor () xeop) (xexor () xeop) (xecmp () xeop))
 ; the primary opcode of the r/m64, r64 form: r/m the dest, reg the src
 (defn xeopc (pi o xeop nat) (lam o (xeop_rect (lam q nat) 137 1 41 33 9 49 57 o)))
 (defn xeix (pi o xeop nat) (lam o (xeop_rect (lam q nat) 0 1 2 3 4 5 6 o)))
 (defn xeoqb (pi a xeop b xeop bool) (lam a b (nateqb (xeix a) (xeix b))))
 (defn xebit (pi c bool v nat nat) (lam c v (lif nat c v 0)))
 ; n // k and n % k, one pass with a counter that wraps at k. both arms of a bool_rect are
 ; evaluated, so each step calls its ih once
 (defn xewrap (pi k nat r nat nat) (lam k r (lif nat (nateqb (succ r) k) 0 (succ r))))
 (defn xedv (pi k nat n nat nat)
   (lam k n ((nat_rect (lam q (pi r nat nat)) (lam r 0)
     (lam j ih (lam r (add (xebit (nateqb (succ r) k) 1) (ih (xewrap k r))))) n) 0)))
 (defn xemo (pi k nat n nat nat)
   (lam k n ((nat_rect (lam q (pi r nat nat)) (lam r r) (lam j ih (lam r (ih (xewrap k r)))) n) 0)))
 ; rex 0100WRXB: R when src is past 7 (modrm.reg), B when dest is (modrm.rm); W=0 zeroes
 (defn xerexw (pi w nat d nat s nat nat)
   (lam w d s (add (add (xebit (natgtb s 7) 4) (xebit (natgtb d 7) 1)) (add w 64))))
 ; add runs down its first operand, so the small one goes first
 (defn xemodrm (pi d nat s nat nat) (lam d s (add (add (mul (xemo 8 s) 8) (xemo 8 d)) 192)))
 (defn xel2 (pi a nat b nat (list nat)) (lam a b (lcons nat a (lcons nat b (lnil nat)))))
 ; xor r,r zeroes through the 32-bit form: no W, and no rex at all below r8
 (defn xezero (pi o xeop d nat s nat bool) (lam o d s (andb (xeoqb o xexor) (nateqb d s))))
 (defn xeenc (pi o xeop d nat s nat (list nat))
   (lam o d s (let t (xel2 (xeopc o) (xemodrm d s))
     (lif (list nat) (xezero o d s)
       (lif (list nat) (natgtb d 7) (lcons nat (xerexw 0 d s) t) t)
       (lcons nat (xerexw 8 d s) t)))))

 ; --- the decoder: an op, a dest and a src, or none ---
 (defind xeoo () () (xeono () xeoo) (xeoso (o xeop) xeoo))
 (defind xedec () () (xenone () xedec) (xesome (o xeop d nat s nat) xedec))
 (defn xedop (pi b nat xeoo)
   (lam b (lif xeoo (nateqb 137 b) (xeoso xemov) (lif xeoo (nateqb 1 b) (xeoso xeadd)
          (lif xeoo (nateqb 41 b) (xeoso xesub) (lif xeoo (nateqb 33 b) (xeoso xeand)
          (lif xeoo (nateqb 9 b) (xeoso xeor) (lif xeoo (nateqb 49 b) (xeoso xexor)
          (lif xeoo (nateqb 57 b) (xeoso xecmp) xeono)))))))))
 (defn xehd (pi l (list nat) nat) (lam l (lrec nat (lam q nat) 0 (lam x t ih x) l)))
 (defn xetl (pi l (list nat) (list nat)) (lam l (lrec nat (lam q (list nat)) (lnil nat) (lam x t ih t) l)))
 ; n - m, 0 below
 (defn xeminus (pi n nat m nat nat) (lam n m (nat_rect (lam q nat) n (lam k r (npred r)) m)))
 ; rex, opcode, modrm. rex's bits read the same off r - 64, 64 being sixteen fours, and
 ; modrm's off mr - 192
 (defn xedec3 (pi r nat oc nat mr nat xedec)
   (lam r oc mr (let x (xeminus r 64) (let m (xeminus mr 192)
     (xeoo_rect (lam q xedec) xenone
       (lam o (xesome o (add (xemo 8 m) (mul (xemo 2 x) 8)) (add (xemo 8 (xedv 8 m)) (mul (xemo 2 (xedv 4 x)) 8))))
       (xedop oc))))))
 ; two bytes are the rex-less form: a bare rex, 64, before them. both arms of a bool_rect
 ; are evaluated, so the bytes are chosen first and decoded once
 (defn xedecode (pi bs (list nat) xedec)
   (lam bs (let n (llen nat bs) (let b0 (xehd bs) (let b1 (xehd (xetl bs)) (let t (nateqb n 3)
     (lif xedec (orb (nateqb n 2) t)
       (xedec3 (lif nat t b0 64) (lif nat t b1 b0) (lif nat t (xehd (xetl (xetl bs))) b1))
       xenone)))))))

 ; --- the round trip, over the whole finite domain ---
 (defn xert (pi o xeop d nat s nat bool)
   (lam o d s (xedec_rect (lam q bool) false
     (lam p e f (andb (xeoqb o p) (andb (nateqb d e) (nateqb s f)))) (xedecode (xeenc o d s)))))
 (defn xeupto (pi n nat (list nat)) (lam n (nat_rect (lam q (list nat)) (lnil nat) (lam k ih (lcons nat k ih)) n)))
 (defn xeops (list xeop)
   (lcons xeop xemov (lcons xeop xeadd (lcons xeop xesub (lcons xeop xeand
     (lcons xeop xeor (lcons xeop xexor (lcons xeop xecmp (lnil xeop)))))))))
 (defn xeall bool
   (lall xeop (lam o (lall nat (lam d (lall nat (lam s (xert o d s)) (xeupto 16))) (xeupto 16))) xeops))
 (defn xeroundtrip (paths bool xeall true) (idpath true)))

; --- the laid encoder: bytes in the kernel, laid, and holo's, by hand. test_encver sweeps all
; 1792 and has llvm-mc read the laid bytes back (test/gate/encver.l) ---
(: ue-ops '((xemov mov m) (xeadd add a) (xesub sub a) (xeand and a) (xeor or a) (xexor xor a) (xecmp cmp m))
   ; holo's registers by hardware number: r0..r3 rax..rbx, r4..r6 rbp rsi rdi, r7..r14 r8..r15, sp rsp
   ue-regs '(r0 r1 r2 r3 sp r4 r5 r6 r7 r8 r9 r10 r11 r12 r13 r14)
   ue-enc (ue-lof 'xeenc)
   (ue-list v) (v @ ('in 'lcons _ x t) (x . ue-list t) ())
   (ue-laid o d s) (ue-list (ue-enc ['in o] d s))
   ; the kernel's own bytes: its list is a neutral spine of lcons
   (ue-kl v) (v @ ['na ['na ['na ['nv 'lcons] _] x] t] (x . ue-kl t) ())
   (ue-kernel o d s) (ue-kl (ue-vof 0 ['xeenc o d s]))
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
