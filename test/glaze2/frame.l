; test/glaze2/frame.l: each lambda of the law lowered by vlo, laid by frame, allocated by moon's
; ra, assembled, installed and called beside the interpreter's own answer
(: G2 (cite 'glaze2)  vcore (G2 'vcore)  vlo (G2 'vlo)  frame (G2 'frame)  tctx (G2 'tctx)  tailA (G2 'tailA)
   nifx (cite 'glaze 'nifx)
   tgt love-arch
   row ((cite 'glaze 'targets) tgt)
   ; G2TAIL=lin: tail B, whose pool is the registers moon's allocator hands out, less the row's keep
   lin (getenv "G2TAIL" = "lin")
   _ (test (row 'pool = (filter (x \ !(elem x (row 'keep)) && x != 'q4) ((cite 'moon 'ragp) (tctx tgt)))))
   ; a closure is its entry applied to its captures in turn, so clos answers the entry
   prims {'truth (x \ ?x) 'clos (h \ h)}
   ; the allocator's forms as the blob wants them: a ret is the jump out, a la of a label a lar
   (swap T fs) (map (f \ f @ ['ret] ['jmpr T] ['la d L] ['lar d L] _ f) fs)
   (lay y) (: g (tctx tgt) r (vlo y)
     o (pins {} 'mk (lin ? (_ \ mint 0) (_ \ (cite 'moon 'lomk) g)) 'row row 'w (row 'word) 'ro (reach-offset 0))
     fr (frame r o)
     al (lin ? ((G2 'tailB) row (fr 'fs)) (tailA g () (fr 'fs)))
     _ (al == 'bad ? (scare 'frame-ra y) 0)
     ; tail A answers 'spill where the allocator ran out: a native has no machine frame
     _ (al == 'spill ? (scare 'frame-spill y) 0)
     by ((cite 'glaze 'asmt) tgt (swap (row 'tmp) al))
     ex (map (p \ p @ ['k i] (r 'k i) ['q v] v ['prim n] (prims n)
                      ['inner i] (inst (r 'l i) 0) _ (scare 'frame-pool p)) (fr 'pool))
     [by (fr 'ar) ex])
   ; an inner entry has no twin here: its captures come first, as no source lambda's do
   (inst y twin) (lay y @ l (nifx (cask (l 0)) twin (l 1) (l 2)))
   (one src args want) (:
     f (inst (vcore src) (ev 'ev src))
     _ (test (nat? f))
     got (foldl (h \ x \ h x) f args)
     (test (got = want)))
   _ (:
       _ (one '(\ a a) [7] 7)
       _ (one '(\ a b (+ a b)) [3 4] 7)
       _ (one '(\ a b c (* a (+ b c))) [2 3 4] 14)
       _ (one '(\ a (? a 'y 'n)) [1] 'y)
       _ (one '(\ a (? a 'y 'n)) [0] 'n)
       _ (one '(\ f x (f (f x))) [(+ 1) 5] 7)
       _ (one '(\ a ((\ x (+ x a)) 5)) [2] 7)
       _ (one '(\ a b (map (\ x (* x a)) b)) [3 [1 2 3]] [3 6 9])
       _ (one '(\ a (\ b (\ c [a b c]))) [1 2 3] [1 2 3])
       ; an n-ary call and its tail: a cur of exactly n, then each miss -- a partial, a number, a cur of
       ; more, a native of another width -- and 8 arguments, and 9, which chain
       k2 (ev 'ev '(\ x y (- x y)))  k3 (ev 'ev '(\ x y z (+ x (* y z))))  n3 (inst (vcore '(\ x y z (+ x (* y z)))) k3)
       s8 (ev 'ev '(\ a b c d e f g h (+ a (+ b (+ c (+ d (+ e (+ f (+ g h)))))))))
       s9 (ev 'ev '(\ a b c d e f g h i (+ a (+ b (+ c (+ d (+ e (+ f (+ g (+ h i))))))))))
       tl '(\ f a b (f a b))  nt '(\ f a b (+ 1 (f a b)))  nt5 '(\ f a b ((f a b) 5))
       _ (one tl [k2 9 4] 5)             _ (one nt [k2 9 4] 6)
       _ (one tl [(k3 1) 2 3] 7)         _ (one nt [(k3 1) 2 3] 8)
       _ (one tl [2 3 2] ((2 3) 2))      _ (one nt [2 3 2] (1 + (2 3) 2))
       _ (one tl [k3 1 2 5] 11)          _ (one nt5 [k3 1 2] 11)
       _ (one tl [n3 1 2 5] 11)          _ (one nt5 [n3 1 2] 11)
       _ (one '(\ f a b c d e g h i (f a b c d e g h i)) [s8 1 2 3 4 5 6 7 8] 36)
       _ (one '(\ f a b c d e g h i (+ 1 (f a b c d e g h i))) [s8 1 2 3 4 5 6 7 8] 37)
       _ (one '(\ f a b c d e g h i j (f a b c d e g h i j)) [s9 1 2 3 4 5 6 7 8 9] 45)
       _ (one '(\ f a b c d e g h i j (+ 1 (f a b c d e g h i j))) [s9 1 2 3 4 5 6 7 8 9] 46)
       ; a tail call wider than the frame's own argument
       _ (one '(\ a (+ a (* 2 3))) [1] 7)
       0)
   0)
