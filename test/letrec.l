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
    ; let*: a pre-pin read sees the outer
    (43 = ((p \ (: p (p + 1) p)) 42))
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

; a let binding one name twice: the later binding is the name's, and each compiles with its
; own captures -- the first reads k and the second does not
(test (2 = ((\ k (: (f x) (x + k)  (f x) 2  (f 0))) 5))
      (5 = ((\ k (: (f x) 2  (f x) (x + k)  (f 0))) 5)))
; a rebinding's body calls the earlier binding; one before both calls the latest, one between the earlier
(test (1 = ((\ k (: (f n) k  (f n) (n < 1 ? 7 (f (n - 1)))  (f 2))) 1))
      (2 = ((\ k (: (g x) (f x)  (f x) k  (f x) 2  (g 0))) 1))
      (1 = ((\ k (: (f x) k  (g x) (f x)  (f x) 2  (g 0))) 1)))
; an inner let's value reads the outer name its later sibling rebinds: the capture is the outer's
(test (6 = (: x 5 (f a) (: z (a + x) x z) (f 1)))
      (6 = (: x 5 f (a \ (: z (a + x) x z)) (f 1)))
      (2 = (: x 5 (f a) (: y (a + x) x y q 2) (f 1)))
      (10 = (: x 5 (f a) (: g (b \ b + x) x 9 (g a)) (f 1))))   ; a lambda def sees the later one
; ..and stays unbound or the outer's when the let inlines: a later binder never captures it
(test (6 = ev '(: x 5 (f a) (: z (a + x) x 9 z) (f 1)))
      ('(missing y) = trap (_ \ ev '(: (f a) (: z (a + y) y 30 z) (f 1))) 0 (a \ b \ [a b]))
      (4 = ev '(: (f a) (: z (a + 1) y (z * 2) y) (f 1))))
; ..nor when a local loop's helper values inline into it
(test ('(missing b) = trap (_ \ ev '(: (F a) (: k (b + 1) b 3 (g x) (x + k) (g a)) (F 0))) 0 (a \ b \ [a b]))
      (101 = ev '(: b 100 (F a) (: k (b + 1) b 3 (g x) (x + k) (g a)) (F 0)))
      (4 = ev '(: (F a) (: b 3 k (b + 1) (g x) (x + k) (g a)) (F 0))))
; ..and when the outer name is a later row the lambda sees: the outer's, never a farther one past it
(test (6 = (: (f a) (: z (a + x) x 9 z) x 5 (f 1)))
      (6 = ev '(: (f a) (: z (a + x) x 9 z) x 5 (f 1)))
      (6 = ((\ x (: (f a) (: z (a + x) x 9 z) x 5 (f 1))) 100))
      (6 = ((\ x (: x 5 (f a) (: z (a + x) x 9 z) (f 1))) 100))
      (13 = ((\ x (: (f a) (: z (a + x) x 7 (z + x)) x 5 (f 1))) 100))
      (101 = ev '(: (F a) (: k (b + 1) b 3 (g x) (x + k) (g a)) b 100 (F 0))))

; a value row sees the rows before it and the function rows, under a lambda too, never itself
(: bxn 1)
(test (6 = (: fs [(\ x (x + bxn))] bxn 10 ((fs 0) 5)))
      (6 = ((\ _ (: fs [(\ x (x + bxn))] bxn 10 ((fs 0) 5))) 0))
      ([6] = (: fs (map (\ x (x + bxn)) [5]) bxn 10 fs))
      ([6] = ((\ _ (: fs (map (\ x (x + bxn)) [5]) bxn 10 fs)) 0))
      (1 = (: x 1 x [(\ y x)] ((x 0) 0))))

; a name bound twice: each function row captures for its own body, and a call takes the
; binding compiled before it, else the last
(test (7 = (: (s n) (+ n 1) (s n) (+ n 2) (s 5)))
      (8 = ((\ k j (: (f q) (: (s n) (+ n k) (t n) (s n) (s n) (+ n j) (t q)) (f 5))) 3 4))
      (9 = ((\ k j (: (f q) (: (s n) (+ n k) (s n) (+ n j) (t n) (s n) (t q)) (f 5))) 3 4))
      (22 = (: (f q) (: s (k1 + 0) (s n) (+ n k2) (s q)) k1 10 k2 20 (f 2))))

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
