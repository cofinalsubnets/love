; test/glaze2/self.l: under the hook, a lambda whose tail call names itself. the callee is a pool
; constant there, and the hook says which constants may be the closure: the count of natives laid
; with the test rises for a loop and stays for a primitive in tail position. a peer takes its turns.
; the two are made by ev as the law runs, since a let's rows are all laid before its first runs.
; compiled when made, its own name is the closure as entered, not a read of its cell: 'self rises
(: st (cite 'glaze2 'g2st)  (loops _) (peep st 'loop 0)
   n0 (loops 0)  s0 (peep st 'self 0)
   cnt (ev '(: (cnt n a) (? (< n 1) a (cnt (- n 1) (+ a 1))) cnt))
   r1 (cnt 1000000 0)
   n1 (loops 0)  s1 (peep st 'self 0)
   add (ev '(: (add a b) (+ a b) add))
   r2 (add 3 4)
   n2 (loops 0)
   ; a pair laid each turn, the closure made afresh each time
   (mk k) (: (acc n a) (? (< n 1) a (acc (- n 1) (. (+ n k) a))) acc)
   r3 (map (i \ (mk i) 3000 ()) ^40)
   (swp n a b) (? (< n 1) (. a b) (swp (- n 1) b a))
   r4 [(swp 1001 'a 'b) (swp 1000 'a 'b)]
   box {'stop 0 'n 0}
   _ (twirl (_ \ (: (go k) (box 'stop ? () (pin box 'n k, rest 0, go (k + 1))) (go 0))) ())
   _ (rest 0)
   p0 (box 'n)
   r5 (cnt 3000000 0)
   p1 (box 'n)
   _ (pin box 'stop 1)
   _ (rest 0)
   ; a name bound again after its lambda is compiled. in a let the name is one cell, so the old one calls
   ; the new; a global rebound after a recursive definition keeps the old self in that definition
   rb (ev '(: (w a) (? (two? a) (. (cap a) (w (cup a))) 7)  r1 (w '(1 2 3))  k w  (w a) 9  [r1 (k '(1 2 3))]))
   rt (ev '(: (c a n) (? (= a 0) n (c (- a 1) (+ n 1)))  r1 (c 5 0)  k c  (c a n) 'new  [r1 (k 5 0)]))
   _ (ev '(: (g2rbw a) (? (two? a) (. (cap a) (g2rbw (cup a))) 7)))
   k6 (ev 'g2rbw)  r6 (k6 '(1 2 3))
   _ (ev '(: (g2rbw a) 9))
   r7 (k6 '(1 2 3))
   got [r1 (n1 > n0) (s1 > s0) r2 (n2 = n1) (all id (map (z \ #>z = 3000 && <>z = 1 + <z) (zip ^40 r3)))
        (r4 = [(. 'b 'a) (. 'a 'b)]) r5 (p1 > p0)
        (rb = [(1 . 2 . 3 . 7) (1 . 9)]) (rt = [5 'new]) (r6 = (1 . 2 . 3 . 7)) (r7 = (1 . 2 . 3 . 7) && ev '(g2rbw 0) = 9)]
   (got = [1000000 1 1 7 1 1 1 3000000 1 1 1 1 1] ? (puts "glaze2-self: ok\n") (puts ("glaze2-self: " + show got + "\n"))))
