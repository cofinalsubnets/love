; a numeral head: 1 the identity and 0 the constant 1 on every operand, a count past 8 a loop,
; and no cap on a count or on a power's size
(: na-big (100 2) na-tr @(1 2 3) na-tb {'a 1} na-l [1 [2] "c"]
   (na-inc x) (x + 1)
   (na-ap f x) (f x)                 ; the head unknown where it is applied
   na-all [7 -7 na-big 1.5 (0 ~ 1) (1 /// 3) na-tr "ab" 'nom () na-l na-tb na-inc]
   (test
    (all (x \ x == 1 x) na-all)                       ; 1 answers its operand itself, a tray too
    (all (x \ x == na-ap 1 x) na-all) (all (x \ x == na-ap id x) na-all)
    (all (x \ 1 = 0 x) na-all) (all (x \ 1 = na-ap 0 x) na-all)
    (na-l == <(map id [na-l])) (5 = 1 na-inc 4) (4 = 0 na-inc 4)   ; (0 f) is 1, and (1 4) is 4
    ("4.0" = show (1.0 4)) ("1.0" = show (0.0 4)) (3.0 = 0.5 9)    ; a gem head keeps the float lane
    ; a count composes: straight-line to 8, a loop past it, built mid-curry
    (map (k \ k na-inc 0) [2 8 9 1024 1025] = [2 8 9 1024 1025])
    (9 na-inc @ f (lit? f && 19 = f 10))
    (1048577 = 1048577 na-inc 0)                      ; a million steps is a long loop, no more
    (all (x \ () = -3 x) [na-inc "ab" na-l na-tb]) (() = (0 - na-big) na-inc)   ; no inverse: a count under 0 is ()
    (all (n \ () == n na-inc) [-0.5 0.5 2.5 3.0 (0 ~ 1) (3 ~ 4) (7 /// 2) na-tr])  ; nor a root: only a natural composes
    (() == 2 ()) (() == na-big ()) (1 = 0 ()) (() == 1 ())                       ; () stays (), but under 0
    (all (n \ (2 * n) na-inc 0 == 2 (n na-inc) 0) [0 1 3 2.5])                    ; (a * b) f = a (b f), a b naturals; a float too
    ; powers: exact squaring either sign, with no bound but the heap
    (1024 = 10 2) (0.5 = -1 2) (0 < 21 2 2) (1 = na-big 1) (0 = na-big 0) (1 = na-big -1)
    (1048576 < 25 2 2.0)))                            ; a gem base rides to inf
