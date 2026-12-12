; test/glaze2/frame.l: each lambda of the law lowered by vlo, laid by frame, allocated by moon's
; ra, assembled, installed and called beside the interpreter's own answer
(: G2 (cite 'glaze2)  vcore (G2 'vcore)  vlo (G2 'vlo)  frame (G2 'frame)  tctx (G2 'tctx)  tailA (G2 'tailA)
   nifx (cite 'glaze 'nifx)
   tgt love-arch
   row ((cite 'glaze 'targets) tgt)
   ; a closure is its entry applied to its captures in turn, so clos answers the entry
   prims {'truth (x \ ?x) 'clos (h \ h)}
   ; the allocator's forms as the blob wants them: a ret is the jump out, a la of a label a lar
   (swap T fs) (map (f \ f @ ['ret] ['jmpr T] ['la d L] ['lar d L] _ f) fs)
   (lay y miss) (: g (tctx tgt) r (vlo y)
     o (pins {} 'mk (_ \ (cite 'moon 'lomk) g) 'row row 'w (row 'word) 'ro (reach-offset 0) 'miss miss)
     fr (frame r o)
     al (tailA g () (fr 'fs))
     _ (al == 'bad ? (scare 'frame-ra y) 0)
     by ((cite 'glaze 'asmt) tgt (swap (row 'tmp) al))
     ex (map (p \ p @ ['k i] (r 'k i) ['q v] v ['prim n] (prims n)
                      ['inner i] (inst (r 'l i) miss 0) _ (scare 'frame-pool p)) (fr 'pool))
     [by (fr 'ar) ex])
   ; an inner entry has no twin here: its captures come first, as no source lambda's do
   (inst y miss twin) (lay y miss @ l (nifx (cask (l 0)) twin (l 1) (l 2)))
   (one src args want miss) (:
     f (inst (vcore src) miss (ev 'ev src))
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
