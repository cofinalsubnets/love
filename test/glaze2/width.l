; test/glaze2/width.l: a call's width against its callee's. each answer is the one ev gives,
; under glaze1, the hook hot and the hook eager alike
(: got (ev '(:
   ; wider: a callee of two whose answer takes the third
   (f2 a b) (c \ [a b c])
   (w1 x) (f2 x 2 3)
   ; narrower: the partial, then the rest
   (add3 a b c) (a + b + c)
   (n1 x) (: p (add3 x 2) (p 3))
   ; a curried chain, one argument at a time and all at once
   (ch a) (b \ c \ d \ [a b c d])
   (c1 x) (((ch x) 1) 2 3)
   (c2 x) (ch x 1 2 3)
   ; a tablet of functions read and called, both spellings
   ops {'inc (x \ x + 1) 'mul (a \ b \ a * b)}
   (t1 x) ((ops 'inc) x)
   (t2 x) (ops 'mul x 6)
   ; siblings in one let, with an import and without, the cell read before the sibling runs
   (sb k n) (: (ev? n) (? (n = 0) k (od? (n - 1)))  (od? n) (? (n = 0) (k + 1) (ev? (n - 1)))  (ev? n))
   (s0 n) (: (pa n a) (? (n = 0) a (pb (n - 1) (a + 1)))  (pb n a) (? (n = 0) a (pa (n - 1) (a + 2)))  (pa n 0))
   [(w1 1) (n1 1) (c1 10) (c2 10) (t1 4) (t2 7) (sb 5 10000) (sb 5 10001) (s0 10000)]))
   ; a global its caller named at one arity, rebound to another after: the caller keeps the one ev folded
   _ (ev '(: (g2wg a b) (a + b)))
   _ (ev '(: (g2wc x) (g2wg x 1)))
   r0 (ev '(g2wc 2))
   _ (ev '(: (g2wg a) (b \ a * b)))
   r1 (ev '(g2wc 5))
   all [got r0 r1]
   (all = [[[1 2 3] 6 [10 1 2 3] [10 1 2 3] 5 42 5 6 15000] 3 6] ? (puts "glaze2-width: ok\n") (puts ("glaze2-width: " + show all + "\n"))))
