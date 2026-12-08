; a nested elementwise op's answer may be written over by the op it feeds; nothing bound or
; handed back ever is
(test
 ; --- the answers stand, and the operands are as they were ---
 (: a @(1.0 2.0 3.0) b @(3.0 6.0 9.0) m @(0.5 0.25 0.0)
    (aall (a + m * (b - a) = @(2.0 3.0 3.0)) && aall (a = @(1.0 2.0 3.0)) && aall (b = @(3.0 6.0 9.0))
     && aall (m = @(0.5 0.25 0.0))))
 (: a @(4 5 6) (aall ((a - 1) * (a + 1) = @(15 24 35)) && aall (a = @(4 5 6))))

 ; --- a bound answer is never the one written ---
 (: a @(1.0 2.0) t (a * 2.0) u (t + 1.0) (aall (t = @(2.0 4.0)) && aall (u = @(3.0 5.0))))
 ; ..nor one an op handed back unchanged, as + does with a point
 (: a @(1.0 2.0) t ((a * 2.0) + ()) u ((t * 1.0) * 3.0) (aall (t = @(2.0 4.0)) && aall (u = @(6.0 12.0))))
 ; ..nor one a function hands back
 (: a @(1.0 2.0) k (a * 1.0) (f x) k u ((f 0 * 2.0) + 1.0) (aall (k = @(1.0 2.0)) && aall (u = @(3.0 5.0))))

 ; --- an int answer under a float op, and a broadcast, take a new one ---
 (: a @(1 2 3) (aall ((a + 1) * 0.5 = @(1.0 1.5 2.0)) && aall ((a + 1) / 2 = @(1 1.5 2))))
 (: a @(1.0 2.0) (aall ((a * 1.0) + iota 2 = @(1.0 3.0))
                  && aall ((a * 1.0) + gem-tray [2 2] [1.0 2.0 3.0 4.0] = gem-tray [2 2] [2.0 4.0 4.0 6.0])))

 ; --- the same cells again and again: each time its own ---
 (: (go i acc) (i = 0 ? acc (go (i - 1) (acc + (acc * 0.5 - acc * 0.25))))
    k @(4.0 8.0) r (go 4 k)
    (aall (k = @(4.0 8.0)) && aall (r = k * (1.25 ** 4)))))
