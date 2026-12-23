; test/glaze2/frame.l: each lambda of the law lowered by vlo, laid by frame, allocated by moon's
; ra, assembled, installed and called beside the interpreter's own answer
(: G2 (cite 'glaze2)  vcore (G2 'vcore)  vlo (G2 'vlo)  frame (G2 'frame)  tctx (G2 'tctx)  tailA (G2 'tailA)
   nifx (cite 'glaze 'nifx)
   ; a native's extras: the pool's values as the thread the frame reads
   pool (G2 'g2pool)
   tgt love-arch
   row ((cite 'glaze 'targets) tgt)
   ; G2TAIL=lin: tail B, whose pool is the registers moon's allocator hands out, less the row's keep
   lin (getenv "G2TAIL" = "lin")
   ; G2HAV0: the frame lays a pair's test for room to fail
   hz (getenv "G2HAV0" ? 1 0)
   _ (test (row 'pool = (filter (x \ !(elem x (row 'keep)) && x != 'q4) ((cite 'moon 'ragp) (tctx tgt)))))
   ; a closure is its entry applied to its captures in turn, so clos answers the entry
   ; truth counts its calls: a fixnum or () is decided inline
   tc {'n 0}
   prims {'truth (x \ (pin tc 'n (tc 'n + 1), ?x)) 'clos (h \ h)  'eqt (a \ b \ (a = b ? 1 0))  'ltt (a \ b \ (a < b ? 1 0))  'lte (a \ b \ (a <= b ? 1 0))}
   ; the allocator's forms as the blob wants them: a ret is the jump out, a la of a label a lar
   (swap T fs) (map (f \ f @ ['ret] ['jmpr T] ['la d L] ['lar d L] _ f) fs)
   short (pin {} (quote on) 0)
   (lay y) (: g (tctx tgt) r (vlo y)
     o (pins {} 'mk (lin ? (_ \ mint 0) (_ \ (cite 'moon 'lomk) g)) 'row row 'w (row 'word) 'ro (reach-offset 0))
     fr (frame r o)
     ; ..its entry's test for room made to fail, where a law wants the twin's way taken
     fs (short 'on ? (map (f \ f @ ['br 'below 'twin] ['br 'ne 'twin] _ f) (fr 'fs)) (fr 'fs))
     al (lin ? ((G2 'tailB) row fs) (tailA g () fs))
     _ (al == 'bad || al == 'back ? (scare 'frame-ra al) 0)
     ; tail A answers 'spill where the allocator ran out: a native has no machine frame
     _ (al == 'spill ? (scare 'frame-spill y) 0)
     ; where a row lays branches short, tail B's bound on a form's bytes is never under what the
     ; assembler lays for it alone
     (alone f) (f @ ['br _ L] [f ['label L]] ['mulo _ _ _ _ L] [f ['label L]] ['jmp L] [f ['label L]] ['la _ L] [f ['label L]] _ [f])
     (fits f) (<f == 'label || <f == 'br8 || <f == 'jmp8 ? 1
                (#((cite 'glaze 'asmt) tgt (swap (row 'tmp) (alone f))) <= (G2 'g2ub) f))
     _ (lin && row 'near != () ? (each al (f \ (fits f ? 0 (test (['over f] = 0))))) 0)
     by ((cite 'glaze 'asmt) tgt (swap (row 'tmp) al))
     ex (map (p \ p @ ['k i] (r 'k i) ['q v] v ['prim n] (prims n)
                      ['inner i] (inst (r 'l i) 0) _ (scare 'frame-pool p)) (fr 'pool))
     ; a frame that calls out lays a resume address
     ; ..and its short and long branches, counted
     [by (fr 'ar) ex (any (f \ <f = 'la) fs)
      #(filter (f \ <f == 'br8 || <f == 'jmp8) al) #(filter (f \ <f == 'br || <f == 'jmp) al) (fr 'late) (fr 'resv) (fr 'havz) (fr 'slots)])
   ; an inner entry has no twin here: its captures come first, as no source lambda's do
   (inst y twin) (lay y @ l (nifx (cask (l 0)) twin (l 1) (pool (l 2))))
   (one src args want) (:
     f (inst (vcore src) (ev 'ev src))
     _ (test (nat? f))
     got (foldl (h \ x \ h x) f args)
     (test (got = want)))
   ; a primitive the frame lays whole: the interpreter's answer on every kind, and no way out; under a
   ; ? the predicate is the branch, with no truth call laid
   small ['(1 2) '(1) () 0 5 -3 0.5 "abc" "" @(1 2 3) {'a 1} 'sym (mint 0) (0 ~ 1) (x \ x) cap]
   kinds ((100 2) . small)
   (whole src nargs leaf) (: e (ev 'ev src) l (lay (vcore src)) f (nifx (cask (l 0)) e (l 1) (pool (l 2)))  n0 (tc 'n)
     _ (test (nat? f))
     _ (test (leaf = !(l 3)))
     (nargs = 1 ? (each kinds (x \ test (f x == e x)))
        (each kinds (x \ each kinds (y \ test (f x y == e x y)))),
      test (tc 'n = n0)))
   _ (:
       _ (whole '(\ a (two? a)) 1 1)     _ (whole '(\ a (atom? a)) 1 1)
       _ (whole '(\ a (cap a)) 1 1)      _ (whole '(\ a (cup a)) 1 1)
       _ (whole '(\ a b (== a b)) 2 1)
       _ (whole '(\ a (cap (cup a))) 1 1)
       _ (whole '(\ a (charm? a)) 1 1)
       _ (whole '(\ a (? (two? a) (cap a) a)) 1 1)
       _ (whole '(\ a b (? (== a b) (cup a) (atom? b))) 2 1)
       0)
   ; two fixnums in the frame, the rest and a sum past the edge by the call: the interpreter's answer, or its scare
   mx (charm? 4611686018427387903 ? 4611686018427387903 1073741823)
   nums [0 1 -1 2 -2 7 mx (mx - 1) (0 - mx) (-1 - mx) (mx // 2) (mx // 2 + 1) (-1 - mx // 2) (0 - mx // 2 - 2)]
   (res f x y) (show (trap (_ \ f x y) 0 (a \ b \ ['scare a b])))
   (arithk ns ks src) (: e (ev 'ev src) l (lay (vcore src)) f (nifx (cask (l 0)) e (l 1) (pool (l 2)))
     _ (test (nat? f))
     _ (each ns (x \ each ns (y \ test (res f x y = res e x y))))
     (each ks (x \ each ks (y \ test (res f x y = res e x y)))))
   (arith src) (arithk nums kinds src)
   _ (:
       _ (arith '(\ a b (+ a b)))   _ (arith '(\ a b (- a b)))
       _ (arith '(\ a b (< a b)))   _ (arith '(\ a b (<= a b)))   _ (arith '(\ a b (= a b)))
       _ (arith '(\ a b (? (< a b) (+ a b) (- a b))))
       _ (arith '(\ a b (+ a (- b a))))
       ; a product past the edge, a divisor of 0, and the one quotient past it, by the call; each sign cut toward zero
       _ (arith '(\ a b (* a b)))   _ (arith '(\ a b (// a b)))   _ (arith '(\ a b (% a b)))
       _ (arith '(\ a b (+ (* a b) (% a b))))   _ (arith '(\ a b (- (// a b) (% b a))))
       _ (arith '(\ a b (? (< (% a b) (// b a)) (* a a) (* b (% a b)))))
       _ (each '((* a 3) (* 3 a) (* a 0) (* a -1) (* a 40000) (// a 3) (// a -3) (// a 1) (// a -1) (// a 0) (// 7 a) (// -7 a)
                 (% a 3) (% a -3) (% a 1) (% a -1) (% a 0) (% 7 a) (% -7 a) (% (* a 16807) 2147483647))
            (b \ arith ('(\ a b) + [b])))
       ; a pair laid at Hp: held across a call's return, and through the collections a long chain of them forces
       ; a known fixnum on a side, small and not, each way round
       _ (each '((+ a 1) (- a 1) (+ 1 a) (- 1 a) (+ a -3) (- a -3) (+ a 0) (+ a 40000) (- a 40000) (< a 5) (< 5 a) (<= a 0) (= a 0) (= 1 a))
            (b \ arith ('(\ a b) + [b])))
       ; & ^ of two fixnums, >> by a known count, a list's length to a known few, nom?: inline, the
       ; rest by the call, a count the frame cannot know among them. a long? stops at its count however long the list
       bits '((& a b) (^ a b) (& a 255) (^ 1 a) (>> a 0) (>> a 1) (>> a 3) (>> a 29) (>> a 30) (>> a 61) (>> a 62) (>> a 63) (>> a -1) (>> a (& b 7))
              (long? 0 a) (long? 1 a) (long? 2 a) (long? 3 a) (long? 4 a) (long? 5 a) (long? b a) (long? 2 (cup a))
              (nom? a) (? (long? 2 a) 1 2) (? (nom? a) a b) (? (& a 1) a b))
       _ (each bits (b \ arith ('(\ a b) + [b])))
       _ (each bits
            (b \ (: src ('(\ a b) + [b]) e (ev 'ev src) l (lay (vcore src)) f (nifx (cask (l 0)) e (l 1) (pool (l 2)))
                    xs [(1 /// 3) (0 ~ 2) (mx * 4) (0 - mx * 4) @(6 -3) 1.5 '(1 2 3) '(1 2 3 4) '(1 2 3 4 5) (. 1 (. 2 3)) (. 1 'z) (jot 100000) 3 -8 'z ()]
                    (each xs (x \ each xs (y \ test (res f x y = res e x y)))))))
       ; a frame laid late: a call's slow arm with no home written, some, all; in one arm after a
       ; home written only in the other; the same arm met again; a frame wider than a call's room
       ; whose only call is its last; each laid late, and beside the interpreter, its scare too
       _ (each '((: x (. a b) y (. b a) z (+ a b) (. x (. y z)))
                 (? (< a 0) (: x (. a a) (. x (+ a b))) (+ b a))
                 (: s (+ a b) t (+ s b) u (+ t a) (. s (. t u)))
                 (: x (. a b) (? (= a b) (. x (+ a 1)) (: y (. b x) (. y (- a b)))))
                 (: x (? (two? a) (. (cap a) b) b) y (+ b 1) (. x y))
                 (? a (: x (. a b) (? b (. x (+ a b)) x)) (. b a))
                 (: c0 (. a b) c1 (. c0 b) c2 (. c1 b) c3 (. c2 b) c4 (. c3 b) c5 (. c4 b) c6 (. c5 b) c7 (. c6 b) c8 (. c7 b) c9 (. c8 b) c10 (. c9 b) c11 (. c10 b) c12 (. c11 b) c13 (. c12 b) c14 (. c13 b) c15 (. c14 b) c16 (. c15 b) c17 (. c16 b) (. (+ a b) (. c17 (. c9 c0)))))
            (b \ (: src ('(\ a b) + [b]) (test ((lay (vcore src)) 6), arith src))))
       ; a frame whose only calls are its pairs' heap-short arms, to eight of them, asks for their
       ; words at the entry and lays them unasked, a leaf: pairs in a pair, in both arms, before a
       ; tail call. a ninth pair, or any other call, keeps the frame and each pair's own test
       ; ..but under G2HAV0, where every pair keeps its own test, laid to fail
       (rs src) ((lay (vcore src)) 7)
       _ (each '((. a b) (. a (. b ())) (. (. a b) (. b a)) (? (two? a) (. a (. b a)) (. b (. a (. a b)))) (. a (. b (. a (. b (. a (. b (. a (. b a)))))))))
            (b \ (: src ('(\ a b) + [b]) (test (hz ? (rs src = 0) (0 < rs src && !((lay (vcore src)) 3))), arith src))))
       ; the last applies one argument to the other, and a count near a word or past it never ends: the small ones
       _ (each '((. a (. b (. a (. b (. a (. b (. a (. b (. a b))))))))) (. a (+ a b)))
            (b \ (: src ('(\ a b) + [b]) (test (rs src = 0), arith src))))
       _ (: src '(\ a b (. (cap b) (. a (b a)))) (test (rs src = 0), arithk [0 1 -1 2 -2 7] small src))
       ; ..and through entries that come up short of room and leave by the twin, counted
       ; ..and an entry short of room leaves by the twin, each time
       _ (: src '(\ a b (. (. b (. b ())) a)) _ (pin short 'on 1) l (lay (vcore src)) _ (pin short 'on 0) k {'n 0}
            f (nifx (cask (l 0)) (a \ b \ (pin k 'n (k 'n + 1), [b b] . a)) (l 1) (pool (l 2)))
            _ (test (l 7 = (hz ? 0 3)))
            _ (test (foldl f () '(1 2 3) = '((3 3) (2 2) (1 1))))
            (test (k 'n = 3)))
       ; a pair a fused two? let through, or a fused atom? sent on, gives its cap and cup untested: on
       ; every kind the interpreter's answer, and where a way came round the test the test is still made
       _ (each '((? (two? a) (. (cap a) (cup a)) b) (? (atom? a) b (. (cup a) (cap a)))
                 (? (|| b (two? a)) (cap a) 0) (? (|| b (two? a)) (cup a) 0) (? (&& b (atom? a)) 0 (cap a))
                 (? (two? a) (? (two? b) (. (cap a) (cap b)) (cup a)) (? (two? b) (cap b) (cap a)))
                 (? (&& (two? a) (two? b)) (. (cap a) (cup b)) (. (cup a) (cap b)))
                 (? (two? a) (? b (cap a) (cup a)) (cup a)) (. (? (two? a) (cap a) 0) (cup a))
                 (? (two? a) (? (two? (cup a)) (cap (cup a)) (cap a)) (cap b)))
            (b \ arith ('(\ a b) + [b])))
       ; ..and the test is gone where it is known: the same row with the other operand is the longer
       _ (: (nb y) #((lay (vcore y)) 0)
            (test (nb '(\ a b (? (two? a) (cap a) b)) < nb '(\ a b (? (two? b) (cap a) b)))
                  (nb '(\ a b (? (atom? a) b (cup a))) < nb '(\ a b (? (atom? b) b (cup a))))))
       ; a tail call to the frame's own closure stores each argument in its own slot and runs the body
       ; again: arguments that trade places, that turn, that stay, and more trades than registers take
       _ (each [['(\ s n a b (? (< n 1) (. a b) (s s (- n 1) b a))) [1001 'x 'y] (. 'y 'x)]
                ['(\ s n a b (? (< n 1) (. a b) (s s (- n 1) b a))) [1000 'x 'y] (. 'x 'y)]
                ['(\ s n a b c (? (< n 1) [a b c] (s s (- n 1) b c a))) [1000 1 2 3] [2 3 1]]
                ['(\ s n a b c (? (< n 1) [a b c] (s s (- n 1) a (. n b) c))) [3 1 () 3] [1 '(1 2 3) 3]]
                ['(\ s n a b c d e (? (< n 1) [a b c d e] (s s (- n 1) e a b c d))) [1001 1 2 3 4 5] [5 1 2 3 4]]
                ['(\ s n a (? (< n 1) a (s s (- n 1) (+ a n)))) [100000 0] 5000050000]]
            (z \ (: f (inst (vcore <z) (ev 'ev <z)) (test (nat? f) (foldl (h \ x \ h x) (f f) (z 1) = z 2)))))
       ; a primitive answered at once leaves by a tail call: no frame, no resume address
       _ (each '((+ a b) (- a b) (< a b) (= a b) (. a b) (+ a 1))
            (b \ test (!((lay (vcore ('(\ a b) + [b]))) 3))))
       ; a predicate fused into its branch: the fast test, and a call's answer by its truth, a mask's too
       _ (each '((? (< a b) a b) (? (<= a b) a b) (? (= a b) a b) (? (== a b) a b) (? (< a 3) a b) (? (= a 0) a b)
                 (? (two? a) a b) (? (atom? a) a b) (? (charm? a) a b) (? (= a b) (? (< a b) 1 2) (? (two? b) 3 4)))
            (b \ arith ('(\ a b) + [b])))
       _ (each '((? (< a b) 1 2) (? (<= a b) 1 2) (? (= a b) 1 2))
            (b \ (: src ('(\ a b) + [b]) e (ev 'ev src) l (lay (vcore src)) f (nifx (cask (l 0)) e (l 1) (pool (l 2)))
                    (each [[@(1 2) @(3 4)] [@(3 4) @(1 2)] [@(1 2) @(1 2)] [@(1 2) @(1 5)] [@(1 2) 2] [0 @(1 -5)]]
                      (p \ test (res f <p (p 1) = res e <p (p 1)))))))
       ; a truth read only by its branch is the branch, with no value laid: the fixnums at each edge
       ; and every kind (arith's grids), a float's -0.0, its infinities and their difference by the call; one read again is laid
       _ (each '((? a 1 2) (? a b a) (? (+ a b) 1 2) (? (cap a) b 1) (: t a (? t t b)) (? (? a b a) 1 2))
            (b \ arith ('(\ a b) + [b])))
       _ (each '((? a 1 2) (? (< a b) 1 2) (? (<= a b) 1 2) (? (= a b) 1 2) (? (+ a b) 1 2))
            (b \ (: src ('(\ a b) + [b]) e (ev 'ev src) l (lay (vcore src)) f (nifx (cask (l 0)) e (l 1) (pool (l 2)))
                    inf (1e308 * 10)  fl [(-1 * 0.0) inf (0 - inf) (inf - inf) 0.0 1.5 -1.5 0 1 "a" ""]
                    (each fl (x \ each fl (y \ test (res f x y = res e x y)))))))
       ; = with a nom on a side never takes its call: the two heads are read off the right reach slots
       _ (: src '(\ a b (= a b)) l (lay (vcore src)) k {'n 0} m (mint 0)
            f (nifx (cask (l 0)) (ev 'ev src) (l 1) (pool (map (x \ (x == (=) ? (a \ b \ (pin k 'n (k 'n + 1), a = b)) x)) (l 2))))
            _ (each [['a 'a] ['a 'b] ['a 5] [5 'a] [m m] [m 'a] ['a "s"] [() 'a] ['a '(1 2)] [3 4]]
                 (p \ test (f <p (p 1) = (<p = p 1))))
            _ (test (k 'n = 0))
            _ (test (f "s" "s" = 1))
            (test (k 'n = 1)))
       ; ..and a predicate read again past its branch is laid, not fused
       _ (each '((: t (< a b) (? t t b)) (: t (= a b) (? t t a)) (: t (two? a) (? t t b)) (: t (== a b) (? t b t)))
            (b \ arith ('(\ a b) + [b])))
       ; a slot read again past a pair's call, which may have collected
       _ (arith '(\ a b (. (. a b) (. b a))))
       _ (: src '(\ a b (. a (. a b))) l (lay (vcore src)) f (nifx (cask (l 0)) (ev 'ev src) (l 1) (pool (l 2)))
            n 100000 x (foldl (a \ i \ f i a) () ^n)
            _ (test (#x = 2 * n))
            (test (+x = n * (n - 1))))
       _ (arith '(\ a b (. a b)))
       _ (arith '(\ a b (: p (. a b) (? b (. p (. b p)) (. p a)))))
       _ (: src '(\ a b (. a b)) l (lay (vcore src)) f (nifx (cask (l 0)) (ev 'ev src) (l 1) (pool (l 2)))
            n 200000 x (foldl (a \ i \ f i a) () ^n)
            _ (test (#x = n))
            (test (+x = n * (n - 1) // 2)))
       0)
   _ (:
       t0 (tc 'n)
       _ (one '(\ a a) [7] 7)
       _ (one '(\ a b (+ a b)) [3 4] 7)
       _ (one '(\ a b c (* a (+ b c))) [2 3 4] 14)
       _ (one '(\ a (? a 'y 'n)) [1] 'y)
       _ (one '(\ a (? a 'y 'n)) [0] 'n)
       _ (one '(\ a (? a 'y 'n)) [-1] 'n)
       _ (one '(\ a (? a 'y 'n)) [()] 'n)
       _ (one '(\ a b (? a (? b 1 2) (? b 3 4))) [5 ()] 2)
       _ (test (tc 'n = t0))
       _ (one '(\ a (? a 'y 'n)) ['(1 -0.5)] 'y)
       _ (one '(\ a (? a 'y 'n)) ['(1 -1.5)] 'n)
       _ (one '(\ a (? a 'y 'n)) [0.5] 'y)
       _ (one '(\ a (? a 'y 'n)) [-0.5] 'n)
       _ (one '(\ a (? a 'y 'n)) [(100 2)] 'y)
       _ (one '(\ a (? a 'y 'n)) [(0 - 100 2)] 'n)
       _ (one '(\ a (? a 'y 'n)) ["a"] 'y)
       _ (one '(\ a (? a 'y 'n)) [-4611686018427387904] 'n)
       _ (one '(\ a (? a 'y 'n)) [4611686018427387903] 'y)
       _ (test (tc 'n = t0 + 7 + (charm? 4611686018427387903 ? 0 2)))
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
       ; where the row has a short branch tail B lays the near ones short and the far ones long, and
       ; a lambda whose branches shrank still resumes from its calls and falls to its twin
       _ (lin && row 'near != () ? (: l (lay (vcore '(\ x y (? (= x y) 1 (+ x y))))) (test (l 4 > 0 && l 5 > 0))) 0)
       _ (one '(\ f x y (? (= x y) (f x) (+ (f x) (f y)))) [(+ 1) "a" "a"] ((+ 1) "a"))
       _ (one '(\ f x y (? (= x y) (f x) (+ (f x) (f y)))) [(* 2) 3 4] 14)
       ; a tail call to the frame's own closure runs the body again in place: widths 1 to 4, the
       ; arguments swapped each turn, a pair laid each turn (and under collection the closure moved)
       (nat y) (inst (vcore y) (ev 'ev y))
       l1 '(\ p (? (< (cup p) 1) 'done ((cap p) (. (cap p) (- (cup p) 1)))))
       l2 '(\ f n (? (< n 1) 'done (f f (- n 1))))
       l3 '(\ f n a (? (< n 1) a (f f (- n 1) (+ a 1))))
       l4 '(\ f n a b (? (< n 1) (. a b) (f f (- n 1) b a)))
       lc '(\ f n a (? (< n 1) a (f f (- n 1) (. n a))))
       g1 (nat l1)  g2 (nat l2)  g3 (nat l3)  g4 (nat l4)  gc (nat lc)  e3 (ev 'ev l3)
       _ (test (g1 (g1 . 300000) = 'done))
       _ (test (g2 g2 1000000 = 'done))
       _ (test (g3 g3 1000000 0 = 1000000))
       _ (test (g4 g4 1001 'a 'b = (. 'b 'a)))    _ (test (g4 g4 1000 'a 'b = (. 'a 'b)))
       _ (: x (gc gc 200000 ()) (test (#x = 200000 && <x = 1 && +x = 200000 * 200001 // 2)))
       ; ..another closure of the same width, or one that hands the turn back, goes by the row
       _ (test (g3 e3 1000 0 = 1000))
       w3 ((ev 'ev '(\ g (\ f n a (g g n (+ a 2))))) g3)
       _ (test (g3 w3 1000 0 = 1002))
       ; ..and a peer on the ring takes its turns while the loop runs
       pb {'stop 0 'n 0}
       _ (twirl (_ \ (: (go k) (pb 'stop ? () (pin pb 'n k, rest 0, go (k + 1))) (go 0))) ())
       _ (rest 0)
       n0 (pb 'n)
       _ (test (g3 g3 3000000 0 = 3000000))
       _ (test (pb 'n > n0))
       ; a native's answer back in the native that called it: a callee of each width, a leaf and a
       ; framed one, one reached by a tail call; an interpreted caller; a callee the interpreter
       ; runs, and a primitive
       ri (!(getenv "LOVE_G2_COLLECT"))
       sb '(\ x y (- x y))  pr '(\ x y (. x y))
       m2 (nat sb)  m1 (nat '(\ x (- 10 x)))  m3 (nat '(\ x y z (+ x (* y z))))  mf (nat nt)  mp (nat pr)
       cn (nat nt)  ce (ev 'ev nt)
       ; G2HAV0 lays a pair's test for room to fail, and only it
       _ (: l (lay (vcore pr)) (test (hz = (l 8 > 0 ? 1 0))))
       _ (test (cn m2 9 4 = 6))
       _ (test (ce m2 9 4 = 6))
       _ (test ((nat '(\ f a (+ 1 (f a)))) m1 3 = 8))
       _ (test ((nat '(\ f a b c (+ 1 (f a b c)))) m3 1 2 5 = 12))
       _ (test ((nat '(\ f g a b (+ 1 (f g a b)))) mf m2 9 4 = 7))
       _ (test ((nat '(\ t f a b (+ 1 (t f a b)))) (nat tl) m2 9 4 = 6))
       _ (test (cn k2 9 4 = 6))
       _ (test (cn (-) 9 4 = 6))
       ; ..a scare in the callee, and one in the caller past the return, caught as the interpreter's
       _ (test (res (cn m2) 'x 4 = res (ce (ev 'ev sb)) 'x 4))
       _ (test (res (cn mp) 1 2 = res (ce (ev 'ev pr)) 1 2))
       _ (test (cn m2 9 4 = 6))
       ; ..from a depth that grows the stack, a pair laid at each return; where every return
       ; collects, a depth that still ends
       dp (nat '(\ f n (? (< n 1) 0 (+ 1 (f f (- n 1))))))
       dq (nat '(\ f n (? (< n 1) () (. n (f f (- n 1))))))
       dn (ri ? 300000 2000)
       _ (test (dp dp dn = dn))
       _ (: x (dq dq dn) (test (#x = dn && +x = dn * (dn + 1) // 2)))
       ; ..and a peer takes its turns through calls that all return
       fb (nat '(\ f n (? (< n 2) n (+ (f f (- n 1)) (f f (- n 2))))))
       n1 (pb 'n)
       _ (test (ri ? (fb fb 27 = 196418) (fb fb 16 = 987)))
       _ (test (pb 'n > n1))
       ; ..a call as an argument of a call, each width to 8, down a depth that grows the stack, a
       ; pair laid by each outer call
       _ (each (map (+ 1) (jot 8)) (n \ (:
            ks (map (_ \ 'k) (jot (n - 1)))
            ps (map (i \ '(a b c d e h i) i) (jot (n - 1)))
            gn (nat ('(\ x) + ps + [(n > 1 ? ['. (ps (n - 2)) 'x] '(. 1 x))]))
            dd (nat ('(\ f g k) + [['? '(< k 1) () (['g '(f f g (- k 1))] + ks)]]))
            m (ri ? 100000 500)
            x (dd dd gn m)
            (test (#x = m && +x = (n > 1 ? (m * (m + 1) // 2) m))))))
       ; ..a callee that hands its turn away before it answers, one that traps a scare of its own,
       ; and a native a primitive calls
       mr (nat '(\ r x (. x (r 0))))  cc (nat '(\ f a b (+ 1 (cap (f a b)))))
       n2 (pb 'n)
       _ (test (all id (map (i \ cc mr rest i = i + 1) (jot 200))))
       _ (test (pb 'n > n2))
       tr (ev 'ev '(\ x (trap (\ u (scare 'in x)) 0 (\ a b b))))
       mt (nat '(\ t x (+ x (t x))))
       _ (test (cn mt tr 5 = 11))
       _ (test (trap (cn m2 9) 4 (a \ b \ 'no) = 6))
       _ (test (map (cn m2 9) '(4 5 6) = '(6 5 4)))
       _ (pin pb 'stop 1)
       _ (rest 0)
       ; homes never live at once share a slot, past the frame's three: a chain of calls keeps one,
       ; a value live across the next call keeps its own
       (slots src) ((lay (vcore src)) 9)
       _ (getenv "G2SH0" ? 0
            (: _ (test (slots '(\ f n (: x (f n) y (f x) z (f y) z)) = 4))
               _ (test (slots '(\ f n (? (= n 0) 0 (: r (f f (- n 1)) (+ r 0)))) = 5))
               (test (slots '(\ f n (: x (f n) y (f x) (f x y))) = 6))))
       ; the pool is a thread of its constants: thirteen of every kind, each read at its own index
       cs ["s0" 'n1 0.5 "s3" (mint 0) (x \ x) 'n6 "" (100 2) @(1 2 3) {'a 1} (0 ~ 1) "s12"]
       ps (foldr (c \ y \ ['. ['quote c] y]) 'x cs)
       _ (: f (inst (vcore ('(\ x) + [ps])) 0) got (f ())
            _ (test (#got = 13))
            (each (zip cs got) (z \ test (<z == >z))))
       ; a tail call wider than the frame's own argument
       _ (one '(\ a (+ a (* 2 3))) [1] 7)
       0)
   0)
