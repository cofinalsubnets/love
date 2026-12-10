; vats, numeric trays written in place: pin writes into one and answers it; applied, peep, #
; and net read one as its tray, and kind answers vat, as a cask's answers cask
(test
 ; --- a copy of its tray, read as one ---
 (: t @(1 2 3) v (vat t)
    (v 1 = 2 && peep v 2 0 = 3 && peep v 9 -1 = -1 && #v = 3 && net v = 6 && kind v = 'vat
     && hot? v && !(tray? v) && !(hot? t) && all id (v @(2 0) = @(3 1)) && tray? (v @(2 0))))

 ; --- pin writes in place and answers the vat; the tray it was made from stays ---
 (: t @(1 2 3) v (vat t)
    (pin v 1 9 == v && v 1 = 9 && t 1 = 2))
 ; ..an int tray of indices scatters, a later one winning, and a tray of values goes with them
 (: v (vat (iota 5 * 0.0))
    _ (pin v @(4 1 4) 2.5) _ (pin v @(0 2) @(7.0 8.0))
    (all id (v (iota 5) = @(7.0 2.5 8.0 0.0 2.5))))
 ; ..a complex one at an index
 (: v (vat (iota 2 * (0 ~ 0)))
    _ (pin v 1 (3 ~ 4))
    (v 1 = (3 ~ 4) && v 0 = 0))

 ; --- out of range, a wrong index or a non-number writes nothing ---
 (: v (vat @(1 2))
    _ (pin v 5 7) _ (pin v -1 7) _ (pin v 'a 7) _ (pin v 0 "x") _ (pin v @(0 9) @(5 6 7))
    (all id (v (iota 2) = @(1 2))))

 ; --- a vat is made from a numeric tray or another vat, copied; anything else answers () ---
 (: v (vat @(1 2)) w (vat v)
    _ (pin w 0 5)
    (v 0 = 1 && w 0 = 5))
 (vat 5 = ()) (vat "ab" = ()) (vat [1 2] = ()) (vat () = ())

 ; --- each vat its own: = is the same vat ---
 (: v (vat @(1 2)) (v = v && !(v = vat @(1 2))))

 ; --- it keeps what is written through collections, made young and written old ---
 (: v (vat (iota 64))
    _ (each ^2000 (i \ (pin v (i % 64) i, iota 50)))
    (v 63 = 1983 && v 0 = 1984)))
