; test/gate/rebind.l -- the let law, for rebind.sh: a name a `:` binds twice is one cell each row
; updates; a read before its row has run takes the outer binding, missing when there is none.
; each form through ev, so a bare top-level `:` meets the glaze
(puts (show (map (f \ trap (_ \ ev f) 0 (a \ b \ a))
                 ['(: f 1  (f x) 2  (f 0))
                  '(: (f x) 1  (f x) (+ x 10)  (f 0))
                  '(: a 1  a (+ a 1)  a)
                  '(: a 1  a' (+ a 1)  a'' (* 2 a')  a'')
                  '(: a b  b 5  a)
                  '(: f (\ _ b)  v (f 0)  b 5  v)
                  '(: f (\ _ b)  b 5  v (f 0)  v)
                  '(: (f n) (? (< n 1) 7 (g (- n 1)))  (g n) (f n)  (f 2))
                  '((\ p (: q (+ p 1)  p 7  (list q p))) 42)
                  '(: x 1  (g _) x  y (g 0)  x 2  (list y (g 0)))]))
      + "\n")
