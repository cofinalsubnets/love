; typed multi-rank arrays (trays): construction, indexing, broadcast, reductions, printing

(test
 ; --- constructor + accessors
 (2 = rank (star-tray '(2 3) 0))
 (6 = #(star-tray '(2 3) 0))
 (star-tray = tier (star-tray '(2 3) 0))
 (gem-tray = tier (gem-tray '(4) 0))
 ('(2 3) = shape (star-tray '(2 3) 0))
 !(rank 5)                     ; non-tuple -> nil
 !(tier "x")

 ; --- only rank 0 demotes to a scalar; a rank-1 length-1 array stays an array ---
 (0 = star-tray 0 0)
 (gem? (gem-tray 0 0)) (0.0 = gem-tray 0 0)
 (tray? (star-tray '(1) '(5)))              ; rank-1 len-1 -> a one-cell array, not the fixnum 5
 (5 = (peep (star-tray '(1) '(5)) 0 -1))
 (tray? @(3.5)) (tray? (3.5 = @(3.5)))      ; @(3.5) is a one-cell array: = with its scalar is a mask, not a bit
 (1 = tally @(3.5)) (1 = rank @(3.5))
 !(rank (star-tray 0 0))           ; a demoted scalar is not a tuple
 !#(gem-tray 0 0)
 !(shape (star-tray 0 0))

 ; --- get: rank-1 fixnum index
 (10 = peep (star-tray '(3) '(10 20 30)) 0 -1)
 (20 = peep (star-tray '(3) '(10 20 30)) 1 -1)
 (30 = peep (star-tray '(3) '(10 20 30)) 2 -1)
 (-1 = peep (star-tray '(3) '(10 20 30)) 3 -1)  ; out of bounds -> default
 (-1 = peep (star-tray '(3) '(10 20 30)) -1 -1)

 ; --- get: rank-N shape-list index, row-major ---
 (1 = peep (star-tray '(2 2) '(1 2 3 4)) '(0 0) -1)
 (2 = peep (star-tray '(2 2) '(1 2 3 4)) '(0 1) -1)
 (3 = peep (star-tray '(2 2) '(1 2 3 4)) '(1 0) -1)
 (4 = peep (star-tray '(2 2) '(1 2 3 4)) '(1 1) -1)
 (-1 = peep (star-tray '(2 2) '(1 2 3 4)) '(2 0) -1)
 (-1 = peep (star-tray '(2 2) 0) 0 -1)               ; wrong-rank key -> default
 (-1 = peep (star-tray '(2 2) 0) '(0) -1)            ; too-few indices -> default

 ; --- rank-0 deref: an empty key yields the lone scalar
 (2.5 = peep 2.5 0 -9)

 (1.5 = peep (gem-tray '(2) '(1.5 2.5)) 0 -1)
 (gem? (peep (gem-tray '(2) '(1.5 2.5)) 0 -1))
 ; rank 0 answers its scalar, whether or not a collection lands between the tray and its box
 ('ok = (: (go i) (? (i < 300000) (? ((twin-tray () [(1 ~ 2)]) = (1 ~ 2)) (go (i + 1)) i) 'ok) (go 0)))
 ('ok = (: (go i) (? (i < 300000) (? ((gem-tray () [5.5]) = 5.5) (go (i + 1)) i) 'ok) (go 0)))
 ('ok = (: (go i) (? (i < 300000) (? ((star-tray () [(2 ** 70)]) = (2 ** 70)) (go (i + 1)) i) 'ok) (go 0)))

 ; --- scalar broadcast
 (all id (star-tray '(3) '(11 21 31) = (star-tray '(3) '(10 20 30) + 1)))
 (all id (star-tray '(3) '(9 19 29) = (star-tray '(3) '(10 20 30) - 1)))
 (all id (star-tray '(2) '(4 6) = (star-tray '(2) '(2 3) * 2)))
 (all id (star-tray '(2) '(3 5) = (star-tray '(2) '(7 11) // 2)))
 (gem-tray = tier (star-tray '(2) '(7 11) / 2))                 ; `/` promotes (7/2 inexact) -> r
 (all id (gem-tray '(2) '(3.5 5.5) = (star-tray '(2) '(7 11) / 2)))
 (all id (star-tray '(2) '(4 6) = (star-tray '(2) '(8 12) / 2)))   ; `/` stays z when every element divides evenly
 (all id (gem-tray '(2) [9223372036854775808.0 2.0] = (@(-9223372036854775808 4) / @(-1 2))))   ; -2^63 / -1 is past z
 (all id (star-tray '(2) '(1 1) = (star-tray '(2) '(7 11) % 2)))
 (all id (star-tray '(3) '(2 4 6) = (1 + star-tray '(3) '(1 3 5))))

 ; --- array (op) array, same shape
 (all id ((star-tray '(3) '(11 22 33)) = (star-tray '(3) '(10 20 30) + star-tray '(3) '(1 2 3))))
 (all id ((star-tray '(3) '(9 18 27)) = (star-tray '(3) '(10 20 30) - star-tray '(3) '(1 2 3))))

 ; --- numpy broadcasting
 (all id ((star-tray '(3 3) '(11 21 31 12 22 32 13 23 33)) = (star-tray '(3 1) '(1 2 3) + star-tray '(1 3) '(10 20 30))))
 ; size-1 axis stretches
 (all id ((star-tray '(2 2) '(11 21 12 22)) = (star-tray '(2 2) '(1 1 2 2) + star-tray '(1 2) '(10 20))))

 ; --- mixed element types promote to the widest
 (gem-tray = tier (star-tray '(2) 0 + 1.5))
 (all id (gem-tray '(2) '(1.5 1.5) = (star-tray '(2) 0 + 1.5)))
 (star-tray = tier (star-tray '(2) 0 + star-tray '(2) 0))
 (star-tray = tier (star-tray '(2) 0 + 1))                ; scalar int never widens the array

 ; --- comparison -> 0/1 array
 (all id (star-tray '(3) '(1 2 3) < 10))
 !(all id (star-tray '(3) '(1 2 30) < 10))
 (sat (star-tray '(3) '(1 20 30) < 10))
 !(sat (star-tray '(3) '(10 20 30) < 5))
 (all id (star-tray '(3) '(1 0 1) = (star-tray '(3) '(1 5 2) < 3)))
 (star-tray = tier (star-tray '(3) 0 < 1))               ; bool array is z
 ; whole-array equality is just (= a b) -- `=` answers {0,1} on every kind
 (all id (star-tray '(2) '(5 6) = star-tray '(2) '(5 6)))
 !(all id (star-tray '(2) '(5 6) = star-tray '(2) '(5 7)))

 ; --- reductions
 (60 = net (star-tray '(3) '(10 20 30)))
 (6000 = prod (star-tray '(3) '(10 20 30)))
 (30 = amax (star-tray '(3) '(10 30 20)))
 (10 = amin (star-tray '(3) '(20 10 30)))
 (6.0 = net (gem-tray '(3) '(1.0 2.0 3.0)))
 (21 = net (star-tray '(2 3) '(1 2 3 4 5 6)))
 (all id (star-tray '(3) '(1 2 3)))
 !(all id (star-tray '(3) '(1 0 3)))
 !(all id (star-tray '(2) '(1 -1)))             ; ..and a negative one: the truth law, not nonzero
 !(all id (gem-tray '(2) '(1.5 -0.5)))
 (sat (star-tray '(3) '(0 0 3)))
 !(sat (star-tray '(3) 0))

 ; --- reductions are the identity on a scalar (rank-agnostic idiom) ---
 (5 = net 5)
 (5 = amax 5)
 (1 = all id 1)
 (0 = all id 0)
 (all id (1 < 2))
 !(all id (2 < 1))
 (all id (star-tray '(2) '(1 2) < star-tray '(2) '(3 4)))
 ; all and any walk a tray's cells at any rank, a text's bytes, a list's elements
 (all (x \ x > 2) (star-tray '(2 2) '(3 4 5 6)))
 !(all (x \ x > 3) (star-tray '(2 2) '(3 4 5 6)))
 (any (x \ x = 6) (star-tray '(2 2) '(3 4 5 6)))
 (all id (iota 0)) !(any id (iota 0))
 !(all id '(1 0))
 (all (c \ c > 96) "ab") !(all (c \ c > 97) "ab") (any (c \ c = 98) 'ab)
 (all (c \ c > 96) 'ab = all (c \ c > 96) (chars 'ab))
 ('(97 98) = chars 'ab)

 ; --- truthiness is the net (spec.l); only the shapes an array adds
 !(gem-tray '(2 2) 0)           ; a zero float array, at rank 2
 (nil? @(-2 1)) !(nil? @(-2 3)) ; the cells sum before the gate

 ; --- elementwise transcendentals
 (all id (gem-tray '(2) '(2.0 3.0) = ((1 / 2) (gem-tray '(2) '(4.0 9.0)))))
 (gem-tray = tier ((1 / 2) (star-tray '(3) 0)))

 ; --- print: rank 1 as @(…), rank 2+ as (galaxy '(shape) [elem …]) ---
 ("@(10 20 30)" = show (star-tray '(3) '(10 20 30)))
 ("(galaxy '(2 2) [1 2 3 4])" = show (star-tray '(2 2) '(1 2 3 4)))
 ("(top-tray '(2 1) ['a 'b])" = show (top-tray '(2 1) '(a b)))
 (galaxy = star-tray)
 (star-tray = tier (galaxy [2] [1 2])) (gem-tray = tier (galaxy [2] [1.5 2])) (twin-tray = tier (galaxy [2] [1 (1 ~ 1)]))
 (twin-tray = tier (galaxy [3] [(1 ~ 1) 1.5 1])) (star-tray = tier (galaxy [0] []))
 (: w (word ? 63 31)                                            ; the word's bits less the sign
    (star-tray = tier (galaxy [2] [(2 ** (w - 1)) (0 - 2 ** (w - 1))]) && star-tray = tier (galaxy [2] [(2 ** w - 1) (0 - 2 ** w)])))
 (top-tray = tier (galaxy [1] [(2 ** 63)])) (top-tray = tier (galaxy [1] [(0 - 2 ** 63 - 1)])) (top-tray = tier (galaxy [1] [(2 ** 70)]))
 (top-tray = tier (galaxy [1] [(1 /// 2)])) (gem-tray = tier (galaxy [2] ['a 1.5]))
 (all id (@(0 2) = galaxy [2] ['a 2])) (all id (@(1.0 2.0) = gem-tray [2] [1 2]))
 (all id (@(1 2) = galaxy 2 [1 2]))
 ("@(1.5 2.5)" = show (gem-tray '(2) '(1.5 2.5)))
 ("@(1 2 3)" = show (star-tray '(3) '(1 2 3)))   ; z aliases the word-int kind
 ; @(…) reads back to an equal array; the explicit form is a plain constructor call
 (all id (star-tray '(3) '(10 20 30) = @(10 20 30)))
 (all id (gem-tray '(2) '(1.5 2.5) = @(1.5 2.5)))
 (all id (star-tray '(2 2) '(1 2 3 4) = star-tray '(2 2) '(1 2 3 4)))
 ; the printed form reads back to an equal array
 (all id (star-tray '(3) '(10 20 30) = tuple 10 20 30))
 (all id (star-tray '(2 2) '(1 2 3 4) = star-tray '(2 2) '(1 2 3 4)))
 (all id (gem-tray '(2) '(1.5 2.5) = tuple 1.5 2.5))

 ; --- non-conforming / non-numeric -> nil ---
 !(star-tray '(3) 0 + star-tray '(4) 0)
 ("x" = (star-tray '(3) 0 + "x"))       ; a tray is number-band: against a string it degenerates
 !(star-tray '(3) 0))

; --- empty arrays: broadcast keeps a 0-axis empty (a 1-axis takes the other size, 0
; included), and empty reductions answer their monoid units ---
(star-tray '(0) 0 @ e
 (test
  ("@()" = (show e)) ('(0) = (shape e)) (1 = (rank e)) (0 = #e)
  (0 = (net e)) (1 = (prod e)) (all id e)                         ; the monoid units
  !e (0 = $e)
  (0 = #(e + e)) (0 = #(e * 2)) (0 = #(1 + e))
  (0 = #(e < 1)) (0 = #(e = e))
  (0 = #(2 ** e))                              ; an empty exponent array powers empty
  (0 = #(sine e)) (0 = #(2 e))
  (0 = #((star-tray '(1) '(5)) + e))           ; a 1-axis broadcasts to 0, not 1
  (-1 = (peep e 0 -1))
  ('(0 3) = (shape ((gem-tray '(0 3) 0) + 1))) ; rank-2 empties keep their shape
  (@() @ rt                                    ; the printed form (@()) reads back
   (0 = #rt && '(0) = shape rt && star-tray = tier rt))))

; --- the apl rule: `=` and `!=` are masks, a whole question a reduction; max/min binary ---
(test
 (all id (@(1 0 1) = (@(1 2 3) = @(1 5 3))))
 (all id (@(0 1 0) = (@(1 2 3) != @(1 5 3))))
 (all id (@(0 1 0) = (@(1 2 3) = 2)))
 (0 = (@(1 2) = @(1 2 3)))                           ; non-conformant: 0, not a mask
 (all id (@(1 1) = @(1 1))) !(all id (@(1 2) = @(1 3)))
 (any id (@(1 2) = @(1 3))) !(any id (@(1 2) = @(5 6))) !(any id (star-tray '(0) 0))
 (any id (star-tray '(2) '(-1 1))) !(any id (star-tray '(2) '(-1 0)))   ; the truth law
 (1 = any id 1) (0 = any id 0)
 (5 = max 3 5) (3 = min 3 5) (charm? (max 3 5))
 (2.5 = max 2.5 -1) (-1 = min 2.5 -1)
 (all id (@(3 5 3) = max @(1 5 2) 3)) (all id (@(1 3 2) = min @(1 5 2) 3))
 (all id (@(1.5 4.0) = max @(1.5 2.0) @(0.0 4.0)))
 (star-tray = tier (max @(1 5 2) 3))
 ("b" = max "a" "b") ('(2) = max '(1) '(2))          ; the order < keeps, across kinds
 (30 = amax @(10 30 20)) (10 = amin @(20 10 30))
 (2 = floor 2.7) (-3 = floor -2.5) (2 = floor 2) (charm? (floor 2.7))
 (all id (@(1 -3) = floor @(1.5 -2.5))) (all id (@(1 2) = floor @(1 2)))
 (star-tray = tier (floor @(1.5 -2.5))) (star-tray = tier (floor @(1 2)))   ; ..to an int tray, as the scalar
 (all id (@(1 -2) = int @(1.5 -2.5))) (star-tray = tier (int @(1.5 -2.5)))   ; int truncates the same way
 (all id (@(1 2) = int @(1 2)))
 ; gather: peep by an index tray, in the indices' shape and the tray's kind
 (all id (@(30 10 -1) = peep @(10 20 30) @(2 0 5) -1))
 (all id (@(1.5 0.5) = peep @(0.5 1.5) @(1 0) 0)) (gem-tray = tier (peep @(0.5 1.5) @(1 0) 0))
 ('(2 2) = shape (peep @(7 8 9) (star-tray '(2 2) '(0 1 2 0)) 0))
 (star-tray = tier (peep @(7 8 9) @(1) 0.5))
 ('x = peep @(1 2) @(0) 'x) ('x = peep @(1 2) @(0.0) 'x)
 ; scatter: pin by an index tray into a fresh tray; a later index wins, a miss skipped
 (all id (@(10 9 30) = pin @(10 20 30) @(1) @(9)))
 (all id (@(1 7 7) = pin @(1 2 3) @(2 1) 7))
 (all id (@(0.0 2.5) = pin @(0.0 1.0) @(1) @(2.5))) (gem-tray = tier (pin @(0.0 1.0) @(1) 2))
 (all id (@(5 0) = pin @(0 0) @(0 0) @(4 5)))
 (all id (@(1 2) = pin @(1 2) @(-1 9) @(7 8)))
 ; a float into an int tray saturates, as floor does, on every isa
 (: m (word ? (2 ** 63 - 1) (2 ** 31 - 1))
    (all id (star-tray '(4) [m (0 - m - 1) m 2] = pin (pin (pin (pin @(0 0 0 0) 0 1e30) 1 -1e30) 2 9223372036854775808.0) 3 2.7)))
 (star-tray = tier (pin @(1 2) @(0) @(3.5))) (all id (@(3 2) = pin @(1 2) @(0) @(3.5)))
 (all id (@(1 2) = pin @(1 2) @(0 1) @(5)))                    ; values the wrong length: untouched
 (: a @(1 2) _ (pin a @(0) 9) (all id (a = @(1 2))))           ; the tray pinned is left as it was
 ; where: iota of a mask, the flat indices it holds at
 (all id (@(1 2 4) = iota @(0 1 1 0 3))) (all id (@(0 2) = iota @(0.5 0.0 -1.0)))
 (0 = #(iota @(0 0))) (star-tray = tier (iota (@(1.0 2.0) < 1.5)))
 (all id (@(1 3) = iota (star-tray '(2 2) '(0 1 0 1))))
 (: m (@(5 1 7 2) > 3) w (iota m) (all id (@(5 7) = peep @(5 1 7 2) w 0))))

; --- a tray applied indexes, as (peep t k ()): an index or [i j ..] by axis its element, an
; int tray of indices gathers in its shape, () where any misses; its power is ** ---
(test
 (6 = @(5 6 7) 1) (2.5 = @(1.5 2.5) 1) (() = @(5 6 7) 3) (() = @(5 6 7) -1) (() = @() 0)
 (() = @(5 6 7) 'a) (() = @(5 6 7) 1.0) (3 = star-tray '(2 2) '(1 2 3 4) [1 0])
 (all id (@(7 5) = @(5 6 7) @(2 0))) (all id (@(2.5 2.5) = @(1.5 2.5) @(1 1))) (() = @(5 6 7) @(0 3))
 ('(2 2) = shape (@(5 6 7) (star-tray '(2 2) '(0 1 2 0))))
 ([5 7] = map @(5 6 7) [0 2]) (peep @(5 6 7) 3 0 = 0)
 (all id (@(2.0 4.0 8.0) = 2 ** @(1 2 3))) (all id (@(1 4 9) = @(1 2 3) ** 2))
 (all id (@(1.0 8.0) = @(1 2) ** @(2 3))) (all id (@(2.0) = 4.0 ** @(0.5))))

; an int tray against floats compares exactly, at the edge of the word's float mantissa
(: m (word ? (53 2) (24 2)) z (star-tray '(2) [(m + 1) m]) f (gem-tray '(2) [(m + 0.0) (m + 0.0)])
   b (70 2) fb (gem-tray '(1) [(b + 0.0)])
   (test (all id (@(0 1) = (z = f))) (all id (@(1 0) = (z > f))) (all id (@(1 0) = (f < z)))
         (all id (@(0 1) = (z = m + 0.0))) (all id (@(1 1) = (z >= m + 0.0))) !(elem z [f])
         (all id (@(1) = (fb = b))) (all id (@(1) = (fb < b + 1))) (all id (@(0) = (fb = b + 1)))
         (all id (@(1 1) = (z < 1 / 0.0)))))

; a net is a star: an undefined element nets 0, and so does an undefined total; a product keeps
; IEEE, amax and amin skip an undefined element, and a twin with an undefined part is ()
(: i (1 / 0) d (@(i) - @(i)) u (@(i 1.0) + @((0 - i) 1.0)) w @(i (0 - i)) c (d * (0 ~ 1))
   (test (0 = +d) (2.0 = +u) (0 = +w) (0 = +[d]) (star? +d) (star? +w) (star? +c)
         (?w = ?(+w)) (0 = ?w) (0 = $w) (0 = ceil w) (0 = re +c) (0 = im +c)
         (() = *d) (() = *@(i 0.0)) (i = *@(i 2.0))
         (3.0 = amax (@(i 1.0 3.0) - @(i 0.0 0.0))) (2.0 = amin (@(i 2.0) - @(i 0.0)))
         (() = amax d) (() = amin d) (() = (i ~ 0) - (i ~ 0)) (() = (i ~ 1) * 0)
         (0 = +@("a" i (0 - i))) (0 = +@("a" (i ~ 0) ((0 - i) ~ 0))) (0 = +(@(i (0 - i)) * @(@(1) @(1))))
         (all id (map (x \ star? (net x)) [5 (2 ** 100) (1 /// 3) 1.5 i (1 ~ 2) () 'a "ab" [1 2] [[1 2] [3]]
           [i (0 - i)] [[i] [(0 - i)]] @(1 2) w d c @("a" 1) @("a" i (0 - i)) @("a" (i ~ 0) ((0 - i) ~ 0))
           ((i ~ 0) + ((0 - i) ~ 0)) {'a 1} (x \ x) [(2 ** 1023.0) (2 ** 1023.0)] [1 (1 /// 3) 0.5 (1 ~ 1)]
           (@(i (0 - i)) * @(@(1) @(1)))]))))

; an int tray's sum and product are exact, as a list's: past the fixnums, past the word, and back
(: w (word ? (62 2) (30 2)) m (w + (w - 1)) x (0 - w - w)
   (test (w = +@((w - 1) 1)) (2 * m = +@(m m)) (2 * x = +@(x x)) (m = +@(m 1 -1)) (x = +@(x -1 1))
         (0 = +@(m m (0 - m) (0 - m))) (+[m m 5 x] = +@(m m 5 x))
         (4 * w = *@(w 4)) (m * m = *@(m m)) (0 - x = *@(x -1)) (w - 1 = *@((w - 1) 1))
         (0 = *@(m m 0)) (*[x 3 -5] = *@(x 3 -5)) (*[2 w w] = *@(2 w w))))
