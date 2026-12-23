; --- letrec captures under a shadowing binder: captures go by name, so a shadowing binder is minted first ---
(test
    ; a sibling's param shadows the name a later sibling captures; reads and calls both ways
    (5 = ((a \ (: (h a) (go a) (go b) (b * a) (h 5))) 1))
    (5 = ((a \ (: h (a \ go a) go (b \ b * a) (h 5))) 1))
    (6 = ((a \ (: (h a) (1 + go a) (go b) (b * a) (h 5))) 1))
    ('(5 6) = ((a \ (: (h a) (go a) (go b) (b * a) (map h [5 6]))) 1))
    (5 = ((a \ (: (h a) (go a) (k b) (b * a) (go c) (k c) (h 5))) 1))       ; a chain h -> k -> go
    (5 = ((a \ (: (h a) (: (in a) (go a) (in a)) (go b) (b * a) (h 5))) 1)) ; through a nested let
    (5 = ((a \ (: (h a) ((a \ go a) a) (go b) (b * a) (h 5))) 1))           ; an inline shadow too
    (5 = ((a \ (: (h x) ((a \ go a) x) (go b) (b * a) (h 5))) 1))
    ('(5 7) = ((a \ (: (h x) (map (a \ go a) [x 7]) (go b) (b * a) (h 5))) 1))   ; the inline survives
    ('(5 7) = ((a \ (: (go b) (b * a) (h x) (map (a \ go a) [x 7]) (h 5))) 1))   ; go first: same
    (5 = ((a \ (: (h a) (go a) (go b) (: (k a) (b * a) (k a)) (h 5))) 1))
    (5 = ((a \ (: (h a) (go a) (go b) ((c \ c * b) a) (h 5))) 1))
    (6 = ((a \ (: (h a) (: c (go a) c) (go b) (b + a) (h 5))) 1))
    (8 = ((a \ b \ (: (h a) (go a) (go x) (x + b) (h 5))) 1 3))
    (6 = ((a \ b \ (: (h b) (go b) (go x) (x + a) (h 5))) 1 3))
    (5 = ((a \ (: (h a) (go a) (go b) (b * a) (: (m a) (h a) (m 5)))) 1))
    (5 = ((a \ (: (h a) (go a) (go b) (b * a) (: z (h 5) z))) 1))
    (2 = ((a \ (: (h a) (? (a < 3) (go a) (h (a - 1))) (go b) (b * a) (h 5))) 1))  ; h recurs first
    (5 = ((a \ (: (h a) (go (go a)) (go b) (b * a) (h 5))) 1))
    (5 = ((a \ (: (f a) (g a) (g a) (h a) (h b) (b * a) (f 5))) 1))          ; f -> g -> h, one name
    ('(10 10) = ((a \ (: (h a) (go a) (go b) (b * a) [(h 5) (go 5)])) 2))
    ; a lambda in the let body shadowing the capture
    ('(5 6) = ((a \ (: (go b) (b * a) (map (a \ go a) [5 6]))) 1))
    ; an inner : value shadow, a sibling reading the let's own value name, a shadowed let name
    (2 = ((a \ (: go (b \ b + a) (: a 9 (go 1)))) 1))
    (11 = ((a \ (: v (a + 1) go (b \ b + v) h (v \ go v) (h 9))) 1))
    (4 = ((a \ (: (f y) (y * 2) g (f \ f 3) (g (z \ z + a)))) 1))
    ; every row sees every row: a read before its row has run takes the outer binding
    (43 = ((p \ (: p (p + 1) p)) 42))
    ('(43 7) = ((p \ (: q (p + 1) p 7 [q p])) 42))
    ; a sugared head's param shadowing a value sibling of the same `:`, both orders, and the lambda spelling
    (3 = (: (x f) f  f 2  (x 3)))
    (7 = (: (x f y) (f + y)  f 2  (x 3 4)))
    (3 = (: f 2  (x f) f  (x 3)))
    (3 = (: x (f \ f)  f 2  (x 3)))
    (11 = (: f 2  (g f) (f + 1)  (g 10))))

; each sibling calls the one before twice, fourteen deep: the node budget keeps inlining from laying 2^14 copies
(: (lr-hn i) (name ("h" + show i))
   (lr-defs i) (? (i < 1) ['(h0 x) '(x + 1)]
                  (lr-defs (i - 1) + [[(lr-hn i) 'x] [(lr-hn (i - 1)) [(lr-hn (i - 1)) 'x]]]))
   (lr-nodes x) (? (two? x) (1 + foldl (\ a y (a + lr-nodes y)) 0 x) 0)
   lr-f (ev (': . lr-defs 14 + [(lr-hn 14)]))
   lr-t ((cite 'guts 'threadir) lr-f 0)
 (test (16384 = lr-f 0) (lr-nodes (lr-t 1) < 1000)))

; a name bound twice is one cell: each row updates it, a closure reads it, a function row's too
(test (2 = ev '((\ k (: (f x) (x + k)  (f x) 2  (f 0))) 5))
      (7 = ev '(: (f n) 1  (f n) (n < 1 ? 7 (f (n - 1)))  (f 2)))           ; the recursion meets the second
      (two? (ev '(: x 1 x [(\ y x)] ((x 0) 0))))
      (7 = ev '(: (f q) (: (s n) (+ n 1) (s n) (+ n 2) (s q)) (f 5)))
      (2 = ev '(: x 1 x (x + 1) x))
      ('(1 2) = ev '(: x 1 (g _) x y (g 0) x 2 [y (g 0)])))                ; a closure sees each update
; an inner let's names cover all of it: a read before the row takes the outer binding
(test (6 = ev '(: x 5 (f a) (: z (a + x) x z) (f 1)))
      (6 = ev '(: x 5 (f a) (: z (a + x) x 9 z) (f 1)))
      (101 = ev '(: b 100 (F a) (: k (b + 1) b 3 (g x) (x + k) (g a)) (F 0)))
      (6 = ev '((\ x (: (f a) (: z (a + x) x 9 z) x 5 (f 1))) 100))
      ('(missing b) = trap (_ \ ev '(: a b  b 5  a)) 0 (a \ b \ [a b]))        ; with none, missing
      (10 = (: x 5 (f a) (: g (b \ b + x) x 9 (g a)) (f 1)))     ; a lambda def reads the inner one, called past its pin
      (4 = (: (F a) (: b 3 k (b + 1) (g x) (x + k) (g a)) (F 0))))

; a value row's closure reads a later row once that row is pinned; an eager read before the pin the outer
(: bxn 1)
(test (15 = (: fs [(\ x (x + bxn))] bxn 10 ((fs 0) 5)))
      (15 = ((\ _ (: fs [(\ x (x + bxn))] bxn 10 ((fs 0) 5))) 0))
      ('(6) = ev '(: fs (map (\ x (x + bxn)) [5]) bxn 10 fs))
      ('(6) = ev '((\ _ (: fs (map (\ x (x + bxn)) [5]) bxn 10 fs)) 0))
      ('(missing bxm) = trap (_ \ ev '(: fs (map (\ x (x + bxm)) [5]) bxm 10 fs)) 0 (a \ b \ [a b])))

; a hoisted lambda runs before the value rows above it: a constant there is still missing to it
(: (lem s) (trap (_ \ ev s) 0 (a \ b \ [a b])))
(test ('(missing v) = lem '(: a (f 0) v 5 f (\ x v) a))
      ('(missing v) = lem '(: a (f 0) v (+ 2 3) f (\ x v) a))
      ('(missing v) = lem '(: q 3 a (f 0) v (q + 1) f (\ x v) a))
      ('(missing v) = lem '(: a (f 0) v (tally (rev "abcde")) f (\ x v) a))
      ('(missing v) = lem '(: a (f 0) v 5 f (\ x v) v 6 a))
      (5 = lem '(: v 5 a (f 0) f (\ x v) a))
      (7 = lem '(: a (f 0) (f x) 7 a))
      (8 = lem '((\ _ (: a (f 0) (f x) (x + 8) a)) 0)))
; a top-level let's define row holds from the start under the glaze as well
(: lea (lef 0) (lef x) 7 (test (7 = lea)))

; (f x) body and f (\ x body) are one function row: generated lets, each run in both spellings
(: (bxsp x) (? (atom? x) x (<x == ': ? (': . bxrows >x) (map bxsp x)))
   (bxrows bs) (? (atom? bs) bs (atom? >bs) [(bxsp <bs)]
                  (two? <bs) (<<bs . ('\ . (><bs + [(bxsp <>bs)])) . bxrows >>bs)
                  (<bs . bxsp <>bs . bxrows >>bs))
   (bxo x) (trap (_ \ ev x) 0 (a \ b \ a))
   bxl [
     [6135320 '((\ a ((\ g ((\ f ((\ y ((\ b ((\ x (: a (f (: (f a) 0 a y x x (g x) x 8)) (g x) x x (+ a (+ (* y 7) ((\ x x) y))) (* (? (< 0 6) y (cap (map (\ y y) (list a)))) x))) 706)) 520)) 815)) (\ z (+ z 1000)))) (\ z (+ z 1000)))) 571)]
     [1 '((\ g ((\ b ((\ y ((\ f ((\ a (: x (* (f a) (: b a 3)) 1)) 243)) (\ z (+ z 1000)))) 542)) 570)) (\ z (+ z 1000)))]
     [1001 '((\ g ((\ a ((\ y ((\ f ((\ x ((\ b (: x (cap (map (\ x (f 3)) (list (? (< 0 (* y a)) a (* y x))))) (g (: (g y) x (f a) b b 1 b)))) 651)) 529)) (\ z (+ z 1000)))) 506)) 391)) (\ z (+ z 1000)))]
     [1007 '((\ f ((\ b ((\ x ((\ g (: (g y) ((\ a (f b)) (g (- y 7))) (cap (map (\ y ((\ a (f 7)) (cap (map (\ a a) (list y))))) (list x))))) (\ z (+ z 1000)))) 179)) 162)) (\ z (+ z 1000)))]
     [9 '((\ b ((\ g ((\ y ((\ f ((\ x ((\ a (: (g a) (cap (map (\ y (* (: x b x) x)) (list (: (g y) 2 (f y) x a x x b x)))) 9)) 847)) 162)) (\ z (+ z 1000)))) 705)) (\ z (+ z 1000)))) 304)]
     [405 '((\ x ((\ b ((\ a ((\ g (: (g a) (g ((\ a x) (g a))) a (? (< 0 6) a (cap (map (\ y (: (f a) 5 a a 5)) (list (: b x a))))) b)) (\ z (+ z 1000)))) 775)) 405)) 360)]
     [10836 '((\ g ((\ a ((\ b ((\ f ((\ y ((\ x (: (g a) x (* (: (g a) 3 b b x) (* ((\ a 7) x) (? (< 0 2) 9 5))))) 172)) 205)) (\ z (+ z 1000)))) 730)) 338)) (\ z (+ z 1000)))]
     [24 '((\ b ((\ g ((\ y ((\ a ((\ x ((\ f (: (g x) ((\ a (f (+ 4 4))) a) (: x (* 6 4) (g y) x b y ((\ a a) x)))) (\ z (+ z 1000)))) 289)) 865)) 659)) (\ z (+ z 1000)))) 121)]
     [8 '((\ b ((\ a ((\ f ((\ y (: x (cap (map (\ x 3) (list b))) a (? (< 0 (f (f 7))) (- (* x 2) x) 4) b (cap (map (\ x 2) (list 7))) (: (g x) (g 0) (f a) (- y y) x (: a 5 1) a x (+ x 7)))) 512)) (\ z (+ z 1000)))) 652)) 845)]
     [609 '((\ x ((\ a ((\ f ((\ g ((\ y (: (f y) 7 x)) 852)) (\ z (+ z 1000)))) (\ z (+ z 1000)))) 225)) 609)]
     [137 '((\ x ((\ b ((\ g ((\ a ((\ f (: (g x) 2 a)) (\ z (+ z 1000)))) 137)) (\ z (+ z 1000)))) 493)) 412)]
     [0 '((\ y ((\ b ((\ a ((\ g ((\ x ((\ f (: a (g b) 0)) (\ z (+ z 1000)))) 179)) (\ z (+ z 1000)))) 419)) 735)) 289)]
     [687 '((\ y ((\ x ((\ a ((\ b ((\ g ((\ f (: (g y) a (g (+ b ((\ y 6) 3))))) (\ z (+ z 1000)))) (\ z (+ z 1000)))) 105)) 687)) 159)) 427)]
     [-839 '((\ x ((\ a ((\ y ((\ b ((\ g (: (g y) (g (: (g a) y a 0 x y 5)) (cap (map (\ x (- (- a a) (cap (map (\ x x) (list a))))) (list x))))) (\ z (+ z 1000)))) 556)) 577)) 839)) 566)]
     ['missing '((\ b ((\ f ((\ y ((\ a (: x ((\ y (- ((\ y a) a) (f x))) (: (f y) 1 0)) (: a (cap (map (\ a x) (list 3))) b (+ x 5) (f a) (: x 9 a b b x y) (- 6 a)))) 832)) 681)) (\ z (+ z 1000)))) 281)]
     ['missing '((\ g ((\ f ((\ b ((\ x (: a (: a (g x) (g y) (- a y) b (+ x a) (f x) 4 (g x)) b (- 9 a) (: (g x) a (f y) (- x x) (cap (map (\ y a) (list 3)))))) 742)) 210)) (\ z (+ z 1000)))) (\ z (+ z 1000)))]
     ['missing '((\ b ((\ g ((\ y (: (f y) (cap (map (\ a (+ (+ 6 4) (cap (map (\ x x) (list 8))))) (list ((\ y (cap (map (\ a a) (list 7)))) 5)))) (f (? (< 0 (cap (map (\ a 8) (list 1)))) (+ a a) x)))) 381)) (\ z (+ z 1000)))) 600)]
     ['missing '((\ a ((\ f (: a ((\ a (cap (map (\ x (cap (map (\ a 9) (list a)))) (list 9)))) x) (: a (? (< 0 4) x 2) (g y) 5 (+ b 4)))) (\ z (+ z 1000)))) 429)]
     ]
   (test (all (c \ (: r (bxo (c 1)) (r = c 0 && r = bxo (bxsp (c 1))))) bxl)))
; --- a let's names scope at once: from its own lambdas, an inner name hides an outer one of its spelling ---
(test
    (3 = (: (go n) (n < 1 ? 0 (go (n - 1)))  (walk xs) (: (go a k) (two? a ? (go >a (k + 1)) k) (go xs 0))  (walk [1 2 3])))
    (3 = ((x \ (: f (y \ x)  x 3  (f 0))) 9))                    ; a lambda reads the later row, never the param
    (4 = ((x \ (: (g u) x  x 4  (g 0))) 9))
    (1 = (: (f a b) (a + b)  k (y \ y)  h (x \ (: f k (f x 1)))  (h 2))))   ; the inner f's arity, not the outer's
; --- an outer let's lambda row rebuilt under an inner let binding a name it imports ---
(: lrb 0)
(test
    (7 = (: k (: (f a) (? a (: (c u) 100 r (f 0) r) (c 3)) (f 1)) (c x) 7 k))     ; f's c, not the inner c
    (7 = (: k (: (f a) (? a (: f f (c u) 1 f) (c 3)) (f 1)) (c x) 7 (k 0)))      ; the inner f boxed
    (100 = (: k (: (f a) (? a (: (c u) 100 r (f 0) (q z) (c z) r (q 1)) (c 3)) (f 1)) (c x) 7 k))  ; q's c is the inner
    (7 = ((_ \ (: k (: (f a) (? a (: (c u) 100 r (f 0) r) (c 3)) (f 1)) (c x) 7 k)) 0))
    ; two lets down: zb's let rebinds za under it, which zc imports
    (1 = ((\ za (: (zc zd) (: q (zc za) (: za 1 (zb zf) (: y (zc 1) (za w) 1 y) zb)) 1)) 5))
    ; zc read before the inner let binds it reads zc's own row: that name stays
    (0 = ((_ \ (: (zc zd) (: zf zc zc zd zc 0) (zc 4))) 0))
    ; an inner let reading zd before its own zd row reads the param, through a lambda applied in place
    (1 = ((_ \ (: (zc zd) ((\ zf (zf zd)) (\ zb (: zf zd zc 1 zd 1))) (zc 2))) 0))
    ; the inner zc, a lambda calling itself, still goes apart: zf's zc is the param
    (7 = ((_ \ (: (zb zc) (: (zf za) (? za (: (zc zd) (zf 0) (zc 1)) zc) (zf 1)) (zb 7))) 0))
    (7 = ((_ \ (: (zb zc) (: (zf za) (? za (: (zc zd) (? zd (zc 0) (zf 0)) (zc 1)) zc) (zf 1)) (zb 7))) 0))
    ; a cell goes apart too: the inner zd, bound twice, reads za, which imports zb's zd
    (1 = ((_ \ (: (zb zb zc zd) (: (za zb) (? (< zb 1) (: zd 1 zf 1 za (: zd za zd zf 1) 1) (za zd)) 1) (zb 1 2 3))) 0))
    ; a body let whose zd goes apart stays its own: zd read before its row is the outer cell's
    (1 = ((_ \ (: (zc zf za zb) zd zd 1 zd 1 za -1 (: zd (zc -2.5 zd zd) 1))) 0))
    (1 = ((_ \ (: (zc zf za zb) zd zd 1 za -1 (: zd (zc -2.5 zd zd) 1))) 0))
    ; the inner zd, bound twice, starts as the row zd, rebuilt there: its import zc goes apart
    (1 = ((_ \ (: (zb zc zd zf) (: (zd zf) (? zf (: (zb zd zf) 9 zc) (: zd 3 zc 2 zd 4 zd)) (zd 1)) (zb 1 2 3))) 0))
    (4 = ((_ \ (: (zb zc zd zf) (: (zd zf) (? zf (: (zb zd zf) 9 zc) (: zd 3 zc 2 zd 4 zd)) (zd 0)) (zb 1 2 3))) 0))
    ; a let renamed apart twice: an inner let's read before its row follows its binder's newest name
    (7 = ((_ \ (: (zc zd) (: (za zb) (: za 7 zf (: zd za za zd za 1 zd) (: zc 0.25 zc za zf)) (za 1)) (zc 4))) 0))
    (2 = ((_ \ (: (zc zd) (: (za zb) (: za 1 za 2 zf (: zd za za zd za 1 zd) (: zc 0.25 zc za zf)) (za 1)) (zc 4))) 0))
    ; a name renamed apart whose old spelling is a row: the census reads the row there, so its let goes apart
    (1 = ((_ \ (: (lrf lrf) (lrb lrf 3) (: (lrb lrc) (? (< lrc 1) (lrf 1 lrc) (: (lrf lrd) (: lrd lrb lrd) lrd 1 lrb 1 lrd 1 1)) (lrb 2)))) 0))
    ; a copy of an inlined body keeps its binders' mints: a rename elsewhere leaves its pairs be
    (1 = ((_ \ (: (zb zd) (? (: zd 0 zb) (: zc 5 zf (\ za zb) zd zd zb zd 3) za) za 1 za 1 zd (zb 1 1) zd)) 0))
    ; an inlined argument's binder renames a let's lambda row apart: read before its row, it holds still
    (2 = ((\ za (: zc (zd 2) (zd zb) zb zc)) (\ zd 1)))
    (2 = ((\ za zq (: zc (zd 2) (zd zb) zb zc)) (\ zd 1) 0))
    ; and a value row so renamed, read before its row, is missing by its own name
    ('(missing zd) = trap (_ \ ((\ zc (zc (: zf 9 zf (zc zf) zd 2 (zc zb) ((\ za zb zd) 1 1) 1))) (\ za (: (zd za zb) 1 1)))) 0 (a \ b \ [a b]))
    ('(missing zd) = trap (_ \ (: zc (\ za (: (zd za zb) 1 1)) (zc (: zf 9 zf (zc zf) zd 2 (zc zb) ((\ za zb zd) 1 1) 1)))) 0 (a \ b \ [a b])))
; --- a body let spliced into its outer let: a row's own let reading the name, free there ---
(: lrglob 9)
(test
    (9 = ((_ \ (: a (: q 1 lrglob) (: (lrglob b) 7 a))) 0))      ; an inner let's body reads the global
    (9 = ((_ \ (: a (: lrglob lrglob lrglob) (: (lrglob b) 7 a))) 0))  ; a read before its row, the global
    (9 = (: d 9 (: a (: q 1 d) (: (d b) 7 a)))))
; --- a global let reads as a local one: a function row's read of a later value row sees that row ---
(module (lrfw-a lrfw-v) (: lrfw-v 9.0))
(module (lrfw-b lrfw-get lrfw-early lrfw-late) (borrow lrfw-a)       ; the outer binding, borrowed
 (: (lrfw-get _) lrfw-v  lrfw-early (lrfw-get 0)  lrfw-v 1.5  lrfw-late (lrfw-get 0)))
(module (lrfw-c lrfw-cget) (: (lrfw-cget _) lrfw-cv  lrfw-cv 2.5))   ; no outer binding
(: lrfw-d 9.0)
(: (lrfw-dget _) lrfw-d  lrfw-d 3.5)                                  ; a top-level let, no module
(borrow lrfw-b lrfw-c)
(test
    ; the local let it reads as: a read before the row takes the outer binding, after it the row's
    ('(1.5 9.0 1.5) = (: lrfw-v 9.0 ((_ \ (: (g _) lrfw-v  e (g 0)  lrfw-v 1.5  l (g 0)  [(g 0) e l])) 0)))
    ('(1.5 9.0 1.5) = [(lrfw-get 0) lrfw-early lrfw-late])
    (2.5 = trap lrfw-cget 0 (a \ b \ [a b]))
    ('(3.5 3.5) = [(lrfw-dget 0) lrfw-d]))
