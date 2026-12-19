; test/glaze2/direct.l: under the hook, a call whose head is a constant known a closure of its
; arity when laid, entered by its body. a peer takes its turns through such calls; a head bound
; again to another arity leaves the caller its old one; a scare in the callee is caught above
(: (d2 a b) (a * 2 + b))
(: (d1 a) (a + 1))
(: (sum n a) (n < 1 ? a (sum (n - 1) ((1 + d2 n (d1 a)) % 1000003))))
(: (lp n a) (n < 1 ? a (lp (n - 1) (d1 (d2 a n) % 1000003))))
(: box {'stop 0 'n 0})
(: _ (twirl (_ \ (: (go k) (box 'stop ? () (pin box 'n k, rest 0, go (k + 1))) (go 0))) ()))
(: _ (rest 0))
(: w0 (sum 5000 0)  w1 (lp 5000 0))
(: p0 (box 'n))
(: r1 (sum 3000000 0)  r2 (lp 3000000 0))
(: p1 (box 'n))
(: _ (pin box 'stop 1)  _ (rest 0))
; the same sums by ev's own arithmetic, no call in them
(: (sum0 n a) (n < 1 ? a (sum0 (n - 1) ((1 + (n * 2 + (a + 1))) % 1000003))))
(: (lp0 n a) (n < 1 ? a (lp0 (n - 1) ((a * 2 + n + 1) % 1000003))))
; bound again, another arity: the callers laid above keep the old ones
(: od2 d2  od1 d1)
(: (d2 a b c) 'new3)
(: (d1 a b) 'new2)
(: r3 (sum 2000 0)  r4 (lp 2000 0))
; a scare in a callee entered by its body, caught above its caller, and the caller sound after
(: (bad a b) (b = -1 ? (scare 'direct a) (a + b)))
(: (mid n a) (n < 1 ? a (mid (n - 1) (1 + bad n a))))
(: w2 (mid 5 0)  w3 (mid 6 0)  w4 (mid 3000 0))
(: r5 (trap (_ \ mid 9 -1) 0 (a \ b \ [a b])))
(: r6 (mid 6 0))
(: ok [(r1 = sum0 3000000 0) (r2 = lp0 3000000 0) (p1 > p0 + 10)
       (r3 = sum0 2000 0) (r4 = lp0 2000 0) (r5 = '(direct 9)) (r6 = w3) (r6 = 27)
       ((d2 1 2 3) = 'new3) ((od2 1 2) = 4)])
(say out ("glaze2-direct: " + (all id ok ? "ok" show ok) + " nat " + show (map nat? [sum lp mid od2 od1 bad]) + "\n"))
