; test/glaze2/part.l: a let's sibling over the outer function's captures, which the hook calls
; with its imports first when its name is only ever called. each case's answer is printed, and the
; gate holds the hook's line to the interpreter's: the name escaping (returned, in a pair, ==, to
; map), called short (a partial still made) and past its arity, a name bound twice (one cell), one
; sibling calling another, and the same closure read from a row, the body and before its row. made
; by ev as the law runs, so the hook lays each
(: fs (ev '[(k \ (: (g x) (x + k) (g 1 + g 2)))                       ; called only: no closure
            (k \ (: (g x) (x + k) g))                                 ; returned
            (k \ (: (g x) (x + k) [(g 1) g]))                         ; in a pair
            (k \ (: (g x) (x + k) (g == g)))                          ; compared
            (k \ (: (g x) (x + k) (map g [1 2 3])))                   ; to map
            (k \ (: (g x y) (x * y + k) h (g 2) (h 5 + h 6)))         ; short: a partial
            (k \ (: (g x) (y \ x * y + k) (g 2 3)))                   ; past its arity
            (k \ (: g (x \ x + k)  g (x \ x * k) (g 3)))              ; bound twice: one cell
            (k \ (: (g x) (x + k) (h y) (g y * 2) (h 5)))             ; a sibling calls it
            (k \ (: (go i a) (i = 0 ? a (go (i - 1) (a + k))) (go 10 0)))   ; it calls itself
            (k \ (: (g x) (x + k) (h y) (g (g y)) (h 1 + g 1)))       ; called from both
            (k \ (: (g x) (x + k) f (x \ g x * 2) (f 4)))            ; an inner lambda captures it
            (k \ (: (g x) (x + k) h [g g] ((h 0) == (h 1))))         ; read twice in a row
            (k \ (: (g x) (x + k) h [g] (g == (h 0))))               ; in a row and in the body
            (k \ (: h [g] (g x) (x + k) (g == (h 0))))               ; read before its row
            (k \ (: (g x) (x + k) (f y) g (f 0 == g)))])             ; handed back by a sibling
   (out r) (r @ (f && !(charm? f) && !(two? f)) (f 10) [a b] (two? a ? [a b] [a (b 10)]) _ r)
   rs (map (f \ out (f 7)) fs)
   _ (say err ("glaze2-part-nat: " + show (map nat? fs) + "\n"))
   (puts ("glaze2-part: " + show rs + "\n")))
