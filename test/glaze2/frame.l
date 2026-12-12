; test/glaze2/frame.l: each lambda of the law lowered by vlo, laid by frame, allocated by moon's
; ra, assembled, installed and called beside the interpreter's own answer
(borrow 'moon)
(: lo (cite 'guts 'ev-lower)  cres (cite 'guts 'cres)
   nifx (cite 'glaze 'nifx)
   tgt love-arch
   ; a target: the glaze's roles, and the callee-saved registers moon's allocator would take
   targets (cite 'glaze 'targets)
   keeps {'x64 '(r3 r11 r12 r13 r14) 'a64 '(r19 r20 r21 r22 r23 r24 r25 r26 r27 r28)
          'rv64 '(r13 r14 r15 r19 r20 r21 r22 r23 r24 r25 r26) 't32 ()}
   rows (pins {} tgt {'row (targets tgt) 'keep (keeps tgt) 'w (targets tgt 'word)})
   (gnew _) {'n 0 'tgt tgt 'abl (ablenv 0) 'census (cenv 0) 'fns {} 'sigs {} 'inl {} 'glob {} 'off 0
      'mo [() () () () () () () () () () () () () () () () () ()] 'nmlim [-9223372036854775808 9223372036854775808]}
   ; a closure is its entry applied to its captures in turn, so clos answers the entry
   prims {'truth (x \ ?x) 'clos (h \ h)}
   ; the allocator's forms as the blob wants them: a ret is the jump out, a la of a label a lar
   (swap T fs) (map (f \ f @ ['ret] ['jmpr T] ['la d L] ['lar d L] _ f) fs)
   (lay y miss) (: g (gnew 0) r (vlo y)
     o (pins {} 'mk (_ \ lomk g) 'row (rows tgt 'row) 'keep (rows tgt 'keep) 'w (rows tgt 'w) 'ro (reach-offset 0) 'miss miss)
     fr (frame r o)
     al (raall g (raentry g (fr 'fs)))
     _ (al == 'bad ? (scare 'frame-ra y) 0)
     by ((cite 'glaze 'asmt) tgt (swap (rows tgt 'row 'tmp) al))
     ex (map (p \ p @ ['k i] (r 'k i) ['q v] v ['prim n] (prims n)
                      ['inner i] (inst (r 'l i) miss 0) _ (scare 'frame-pool p)) (fr 'pool))
     [by (fr 'ar) ex])
   ; an inner entry has no twin here: its captures come first, as no source lambda's do
   (inst y miss twin) (lay y miss @ l (nifx (cask (l 0)) twin (l 1) (l 2)))
   (one src args want miss) (:
     f (inst (cres (lo src)) miss (ev 'ev src))
     _ (test (nat? f))
     got (foldl (h \ x \ h x) f args)
     (test (got = want)))
   _ (each '(0 1) (m \ (:
       _ (one '(\ a a) [7] 7 m)
       _ (one '(\ a b (+ a b)) [3 4] 7 m)
       _ (one '(\ a b c (* a (+ b c))) [2 3 4] 14 m)
       _ (one '(\ a (? a 'y 'n)) [1] 'y m)
       _ (one '(\ a (? a 'y 'n)) [0] 'n m)
       _ (one '(\ f x (f (f x))) [(+ 1) 5] 7 m)
       _ (one '(\ a ((\ x (+ x a)) 5)) [2] 7 m)
       _ (one '(\ a b (map (\ x (* x a)) b)) [3 [1 2 3]] [3 6 9] m)
       _ (one '(\ a (\ b (\ c [a b c]))) [1 2 3] [1 2 3] m)
       0)))
   0)
