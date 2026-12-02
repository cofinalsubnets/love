; test/gate/rebind.l -- the let law, for rebind.sh: a `:` binds a name once, a second scares
; `rebound`; every row and the body see every row, so a read before its row has run is missing.
; each form through ev, so a bare top-level `:` meets the glaze
(puts (show (map (f \ trap (_ \ ev f) 0 (a \ b \ a))
                 ['(: f 1  (f x) 2  (f 0))
                  '(: (f x) 1  (f x) (+ x 10)  (f 0))
                  '(: a 1  a (+ a 1)  a)
                  '(: a 1  a' (+ a 1)  a'' (* 2 a')  a'')
                  '(: a b  b 5  a)
                  '(: f (\ _ b)  v (f 0)  b 5  v)
                  '(: f (\ _ b)  b 5  v (f 0)  v)
                  '(: (f n) (? (< n 1) 7 (g (- n 1)))  (g n) (f n)  (f 2))]))
      + "\n")
