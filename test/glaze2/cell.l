; test/glaze2/cell.l: a sibling called through its cell's pool word, before the cell fills and after,
; and a sibling bound again later in its group. each answer is the interpreter's
(: (top x) (low x + 1)  (low x) (x * 2))
(: (grp k) (: (f x) (g x + k)  (g x) (x * 3)  [(f 1) (f 2) (f 3)]))
(: (twice k) (: (f x) (g x + k)  (g x) (x * 2)  a (f 1)  (g x) (x * 5)  b (f 1)  [a b (f 2)]))
(: (part k) (: (f x y) (g x y + k)  (g x y) (x * 10 + y)  h (f 1)  [(h 2) (h 3) (f 4 5)]))
; a global bound again after its caller has run: the caller keeps the one ev folded
(: (uf x) (ug x + 1)  (ug x) (x * 2))
(: ua (uf 1))
(: (ug x) (x * 7))
(: ub (uf 1))
; a loop's let in the body of a let with a row: the loop's cell is the function's, so the hook lays it
(: st0 (cite 'glaze2 'g2st)  h0 (tablet? st0 ? (peep st0 'ihole 0) 0))
(: (nest ar k) (: n (ar k) (: (go j a) (j < 1 ? a (go (j - 1) (a + n))) (go k 0))))
(: (nesth ar k) (: n (ar k) ((: (go j a) (j < 1 ? a (go (j - 1) (n . a))) go) (k % 4) ())))
(: (run n) (map (i \ [(top i) (grp i) (twice i) (part i) (nest [3 5 7] (i % 3)) (nesth [3 5 7 9] (i % 4))]) ^n))
(: r (run 1500)  st (cite 'glaze2 'g2st))
(say out ("glaze2-cell: " + show [ua ub #r (r 0) (r 7) (r 1499) (+(map (x \ +(x 1)) r))] + "\n"))
(say err ("ihole " + show (tablet? st ? (peep st 'ihole 0 - h0) -1) + "\n"))
; under the hook eager, the pool words laid and patched
(say err ("cof " + show (tablet? st ? [(peep st 'cof 0) (peep st 'cofn 0)] -1) + "\n"))
