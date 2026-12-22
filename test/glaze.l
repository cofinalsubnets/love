; the glaze, arch-neutral: the install seam's guards and the decline laws.
; claims go by key: a bare `nif` is off the book and would answer 1
(: G (cite 'glaze)
   (? G (: N (G 'nif)
           (test (lit? N)
                   !(N 5 0 1) !(N 'x 0 1) !(N () 0 1) !(N "" 0 1)))
      0))

; --- the group lane declines what it cannot emit ---
; it holds only a frame param or an integer leaf, and declines silently
(: (scar-sp n)   (: (go k acc) (k < 1 ? acc (go (k - 1) (acc + " "))) (go n ""))    ; string built by +
   (scar-dash z) (: (g j) (j < 1 ? "" ("-" + g (j - 1))) (g #z))                     ; ..the argument-applying twin
   (scar-lit n)  (: (go k acc) (k < 1 ? acc (go (k - 1) "Q")) (go n 0))               ; a bare string constant
   (scar-link n) (: (go k acc) (k < 1 ? acc (go (k - 1) (acc . 1))) (go n 0))       ; a cons
   _ (test
      ("   " = scar-sp 3)
      ("--" = scar-dash "ab")
      ("Q" = scar-lit 2)
      ((((0 . 1) . 1) . 1) = scar-link 3))
   0)

; --- a tail self-call's args read the old regs, whatever order they land in ---
(: (sw n)   (: (go k a b) (k < 1 ? (a * 10 + b) (go (k - 1) b a)) (go n 1 2))                  ; a swap
   (fib n)  (: (go k a b) (k < 1 ? a (go (k - 1) b (a + b))) (go n 0 1))
   (rot n)  (: (go k a b c) (k < 1 ? (a * 100 + b * 10 + c) (go (k - 1) b c a)) (go n 1 2 3))
   (mix n)  (: (go k a b) (k < 1 ? (a + b) (go (k - 1) (a + k) b)) (go n 0 7))                ; b stays, a reads k
   _ (test (21 = sw 5) (55 = fib 10) (231 = rot 4) (17 = mix 4))
   0)

; --- a chain walk: atom? tests two?, a car read as an int deopts on any other car ---
(: (hsh acc l)  (atom? l ? acc (hsh ((acc * 31 + <l) % 1000000007) >l))
   (nlt k l)    (atom? l ? 0 (<l < k ? (1 + nlt k >l) (nlt k >l)))
   _ (test (1026 = hsh 0 [1 2 3]) (33 = hsh 0 (1 . 2 . 3)) (5 = hsh 5 ())
           (33.5 = hsh 0 [1 2.5]) ((hsh 0 [1 99999999999999999999]) = (31 + 99999999999999999999) % 1000000007)
           (2 = nlt 3 [5 1 2 7]) (2 = nlt 3 [1 "a"]) (0 = nlt 3 ()))
   0)

; --- the constant fold passes a pair whose own params spell the constant's name ---
; through `ev`, since only a bare top-level letrec meets the fold
(test
    (3  = (ev '(: (x f) f  f 2  (x 3))))
    (7  = (ev '(: (x f y) (+ f y)  f 2  (x 3 4))))
    (3  = (ev '(: f 2  (x f) f  (x 3))))
    (3  = (ev '(: x (\ f f)  f 2  (x 3))))
    (11 = (ev '(: f 2  (g f) (+ f 1)  (g 10))))
    (7  = (ev '(: tw (\ h (h 1))  (g tw) (tw (\ y (+ y 5)))  (g (\ k 7)))))   ; dehof's lamc fold holds the same law
    (12 = (ev '(: m 7  (g x) (+ x m)  (g 5)))))                                ; ..and an unshadowed const still folds

; --- the named-let lift's inline respects the fn's own params ---
; a param of the fn, or of a lambda in it, spelling an inlined value's name binds it there
(test
    (3 = (ev '(: (f n) (: k 0  (g k) k  (g n))  (f 3))))
    (1 = (ev '(: (f n) (: k 0  (g k x) ((\ i (? (< i k) 1 2)) x)  (g n 1))  (f 3))))
    (4 = (ev '(: (f n) (: k 0  (g x) ((\ k (+ k x)) 1)  (g n))  (f 3))))
    (5 = (ev '(: (f n) (: m 2  (g x) (+ x m)  (g n))  (f 3)))))                  ; ..and an unshadowed value still inlines

; --- a hoisted loop's captures, and a helper's own params, past a same-named let value ---
; plift passes a hoisted loop's let values by name; a helper param spelling one must not
; be passed in its place, nor shadowed by the weave's by-name captures
(test
    (4 = (ev '(: (p n vs) (: k #vs  (helper x i) (? (< i 1) (+ x k) (helper x (- i 1)))
                              (along k x) (helper (+ x k) 2)  (along n 1))  (p 3 []))))
    (3 = (ev '(: (p n vs) (: k #vs  (helper x i) (? (< i 1) (+ x k) (helper x (- i 1)))
                              (along k x) (: (step i) (? (< i k) (step (+ i 1)) (helper i 1)) (step x))
                              (caller y) (along y 0)  (caller n))  (p 3 [])))))

; --- the desugar declines a word an enclosing letrec rebinds ---
; each local answers 7; the bodies compute, or a fold would beat the desugar to them
(: (one? e)  (charm? e ? 7 9)
   (nil? e)  (charm? e ? 7 9)
   (atom? e) (charm? e ? 7 9)
   (!= a b)  (charm? a ? 7 9)
   (!== a b) (charm? a ? 7 9)
   (c1 r) (two? r && (one? <r))
   (c2 r) (two? r && (nil? <r))
   (c3 r) (two? r && (atom? <r))
   (c4 r) (two? r && (!= <r <r))
   (c5 r) (two? r && (!== <r <r))
   q [0 "x"]
   _ (test (7 = c1 q) (7 = c2 q) (7 = c3 q) (7 = c4 q) (7 = c5 q))
   0)
; ..and canon respells a synonym as its canonical word only where no binder took that word:
; a local atom? leaves one? the global's, a local two? leaves link? the global's
(: (atom? e) (charm? e ? 7 9)
   (c r) (one? r)
   _ (test (1 = c ()) (0 = c [1]))
   0)
(: (two? e) (charm? e ? 7 9)
   (c r) (link? r)
   _ (test (1 = c [1]) (0 = c ()))
   0)
; ..and `list`, in a letrec of its own: a local spelling owns that scope's [..] too
(: (list a) (charm? a ? 7 9)
   (c6 r) (two? r && (list <r))
   q (. 0 (. "x" ()))
   _ (test (7 = c6 q))
   0)

; --- a head the amble reads by name is that head only while no letrec rebinds it ---
; each local answers 7, each loop runs past the amble's threshold, and each driver
; avoids the ops its own group shadows
(: (+ a b) (charm? a ? 7 9)   (- a b) (charm? a ? 7 9)   (* a b) (charm? a ? 7 9)
   (// a b) (charm? a ? 7 9)  (% a b) (charm? a ? 7 9)
   (go l acc) (two? l ? (go >l [(+ <l <l) (- <l <l) (* <l <l) (// <l <l) (% <l <l)]) acc)
   _ (test (all (x \ x = 7) (go ^40 0)))
   0)
(: (& a b) (charm? a ? 7 9)   (| a b) (charm? a ? 7 9)   (^ a b) (charm? a ? 7 9)
   (go l acc) (two? l ? (go >l [(& <l <l) (| <l <l) (^ <l <l)]) acc)
   _ (test (all (x \ x = 7) (go ^40 0)))
   0)
(: (< a b) (charm? a ? 7 9)   (<= a b) (charm? a ? 7 9)  (> a b) (charm? a ? 7 9)
   (>= a b) (charm? a ? 7 9)  (= a b) (charm? a ? 7 9)   (== a b) (charm? a ? 7 9)
   (go l acc) (two? l ? (go >l [(< <l <l) (<= <l <l) (> <l <l) (>= <l <l) (= <l <l) (== <l <l)]) acc)
   _ (test (all (x \ 7 == x) (go ^40 0)))
   0)
; ..and the heads the loop above needs for itself, driven by arithmetic instead
(: (two? a) (charm? a ? 7 9)  (cap a) (charm? a ? 7 9)   (cup a) (charm? a ? 7 9)
   (. a b) (charm? a ? 7 9)   (|| a b) (charm? a ? 7 9)  (tally a) (charm? a ? 7 9)
   (go n acc) (n <= 0 ? acc (go (n - 1) [(two? n) (cap n) (cup n) (. n n) (|| n n) (tally n)]))
   _ (test (all (x \ x = 7) (go 40 0)))
   0)

; --- every word in aopnames has a row below or is wordless: an unclassified addition goes red ---
(: G (cite 'glaze)
   (? G (: gw (G 'gopword)
           named [[two? 'two?] [cap 'cap] [cup 'cup] [(.) '.] [(==) '==] [peep 'peep] [tally 'tally] [long? 'long?]
                  [(+) '+] [(-) '-] [(*) '*] [(//) '//] [(%) '%] [(&) '&] [(|) '|] [(^) '^]
                  [(<) '<] [(<=) '<=] [(>) '>] [(>=) '>=] [(=) '=] [atom? 'atom?] [nil? 'nil?]]
           wordless '(list && || one? != !==)
           _ (test
              (all (r \ (<>r = gw <r)) named)                                 ; a value answers its word
              ('zz = gw 'zz)                                                   ; a nom is its own word
              (sort ((map (r \ <>r) named) + wordless) = sort (G 'aopnames))) ; and the two halves ARE the roster
           0)
      0))
; and a head as a nom or a value gives the same answer
(: plus (+)
   (mk h) [': ['f 'n 'acc]
              ['? ['= 'n 0] 'acc ['f ['- 'n 1] [h 'acc 'n]]]
              ['f 10 0]]
   _ (test (55 = ev (mk '+)) (55 = ev (mk plus)) (ev (mk '+) = ev (mk plus)))
   0)
; an integer leaf is a 64-bit immediate, so a big in a body declines the lane
(: (f _) 18446744073709551615
   (g _) 18446744073709551616
   (m x) (x % 18446744073709551616)
   _ (test (f 0 = 18446744073709551615) (g 0 = 18446744073709551616) (m -5 = -5))
   0)
; a polynomial fold over jot closes to its form: a sum of squares, as the interpreter's
(: dq '(: (s n) (foldl (+) 0 (map (\ x (* x x)) (jot n))) (s 100))
   _ (test (328350 = ev dq))
   0)
; (t 'k) in an ambled body probes a tablet inline: hit, miss, a key of the other kind,
; a grown table, and a non-tablet callee all answer as the interpreter does
(: ks ['a 'b 'c 'link 'type 'width 'height 'depth 'glue 'font 'char 'sub 'id 'x 'y 'z 'shift 'list]
   (gz-reads l acc) (? (atom? l) (rev acc) (: t <l (gz-reads >l ([(t 'a) (t 'link) (t 'z) (t 'id)] . acc))))
   (gz-mk n) (: t {} _ (map (k \ pin t (ks (k % #ks)) (k * 7)) ^n) _ (pin t 3 'three) t)
   got (gz-reads (map gz-mk [0 1 8 18 40] + [(k \ [k 1]) "s" [1 2]]) ())
   _ (test (got = [[() () () ()] [0 () () ()] [0 21 () ()] [0 21 105 84] [252 273 231 210]
                   [['a 1] ['link 1] ['z 1] ['id 1]] ["sa" "slink" "sz" "sid"] [() () () ()]]))
   0)
; a loop hoisted out of a fn is found by a later value binding; one answered as a value is
; partially applied to its captures
(: (gzo-f x) (x + 1)
   (gzo-s n) (: gzo-f (\ x (x * 10)) (h y acc) (? (y = 0) acc (h (y - 1) (acc + gzo-f y))) (h n 0))
   (gzo-v n) (: (h y acc) (? (y = 0) acc (h (y - 1) (acc + y + n))) h)
   _ (test (gzo-s 4 = 100) (gzo-v 0 4 0 = 10) (gzo-v 2 4 0 = 18))
   0)
; a helper above the sibling it calls compiles once every sibling is built, into the cell
; its callers hold: a float deopts, and it keys a tablet the same. glaze-hook.l reads gzfm
(module (gzfm gzfm-sum gzfm-walk)
 (:
  (gzfm-sum l acc) (? (two? l) (gzfm-sum >l (acc + gzfm-sq <l)) acc)
  (gzfm-walk l n) (? (two? l) (gzfm-walk >l (n + gzfm-len <l)) n)
  (gzfm-sq x) (x * x)
  (gzfm-len s) (? (string? s) (tally s) (gzfm-sum s 0))))
(: gzfm-s (cite 'gzfm 'gzfm-sum)  gzfm-w (cite 'gzfm 'gzfm-walk)  gzfm-t {gzfm-s 1}
   _ (test (gzfm-s [1 2 3] 0 = 14) (gzfm-s [1.5] 0 = 2.25) ((gzfm-t gzfm-s) = 1)
           (gzfm-w ["ab" [1 2] "c"] 0 = 8))
   0)
; a body spelling a float computes + - * and the orders on doubles in place, a fixnum either side
; converted; = and any other kind take the twin's answer, and a long run boxes past the collector
(: (gzf-a x) (x + 0.25)   (gzf-s x) (2.5 - x)   (gzf-m x) (x * -1.5)
   (gzf-lt x) (x < 0.5)   (gzf-le x) (x <= 0.5)   (gzf-gt x) (-0.5 > x)   (gzf-ge x) (x >= -0.5)
   (gzf-eq x) (x = 0.5)   (gzf-ob a b) (a + 0.0 < b)   (gzf-ab a b) (a * b - 0.0)
   (gzf-run i acc) (i = 0 ? acc (gzf-run (i - 1) (acc + 0.5 * 3)))
   ins [0 -3 0.5 1e308 4611686018427387903 -4611686018427387904 (1 /// 3) (0.5 ~ 1) "s" ()]
   ; the printed doubles are a 64-bit word's: a 32-bit one's floats are single
   _ (test (word ? (show (map gzf-a ins) = "(0.25 -2.75 0.75 1e308 4.611686018427388e18 -4.611686018427388e18 0.5833333333333333 (0.75 ~ 1.0) \"s\" 0.25)") 1)
           (word ? (show (map gzf-s ins) = "(2.5 5.5 2.0 -1e308 -4.611686018427388e18 4.611686018427388e18 2.1666666666666665 (2.0 ~ -1.0) () ())") 1)
           (word ? (show (map gzf-m ins) = "(-0.0 4.5 -0.75 -1.5e308 -6.917529027641082e18 6.917529027641082e18 -0.5 (-0.75 ~ -1.5) () ())") 1)
           (map gzf-lt ins = [1 1 0 0 0 1 1 0 1 1]) (map gzf-le ins = [1 1 1 0 0 1 1 0 1 1])
           (map gzf-gt ins = [0 1 0 0 0 1 0 0 1 1]) (map gzf-ge ins = [1 0 1 1 1 0 1 1 0 0])
           (map gzf-eq ins = [0 0 1 0 0 0 0 0 0 0])
           ([(gzf-ob 1 1.5) (gzf-ob 1.5 1) (gzf-ob -1 -1) (gzf-ob 2 2.0) (gzf-ob "a" 1)] = [1 0 0 0 1])
           (show [(gzf-ab 3 0.5) (gzf-ab -2 -2) (gzf-ab 1e200 1e200) (gzf-ab -0.0 1)] = "(1.5 4.0 infinity -0.0)")
           (show (gzf-run 300000 0) = "450000.0"))
   0)
; a 3-arg peep predicate beside a pin on the same tablet answers the tablet, either order, in a loop
(: (gzpp-put t k v) (? (peep t k 0) t (pin t k v))
   (gzpp-swap t k v) (? (peep t k 0) (pin t k v) t)
   (gzpp-fill i t) (? (i = 300) t (gzpp-fill (i + 1) (gzpp-put t (i % 7) i)))
   _ (test (show (gzpp-put {} 5 9) = "{5 9}") (show (gzpp-put {5 1} 5 9) = "{5 1}")
           (show (gzpp-swap {} 5 9) = "{}") (show (gzpp-swap {5 1} 5 9) = "{5 9}")
           (sort (keys (gzpp-fill 0 {})) = [0 1 2 3 4 5 6]) (gzpp-fill 0 {} 0 = 7))
   0)
; (long? k x) inlines as k chain checks, and a two? or long? above an access makes its
; cap and cup bare loads
(: (gzl-1 x) (long? 1 >x)   (gzl-2 x) (long? 2 x)   (gzl-3 x) (long? 3 >x)
   (gzl-f x) (two? x && long? 3 >x && () == >>>>x && <>>x)
   ins ['(1) '(1 2) '(1 2 3) '(1 2 3 4) () 5 'a "ab"]
   _ (test (map gzl-1 ins = [0 1 1 1 0 0 0 0])
           (map gzl-2 ins = [0 1 1 1 0 0 0 0])
           (map gzl-3 ins = [0 0 0 1 0 0 0 0])
           (map gzl-f ins = [0 0 0 3 0 0 0 0]))
   0)
; a form a `:` of which binds a name twice is left whole for ev to scare: `_` binds nothing, a quote is data
(: G (cite 'glaze)
   (? G (: gzdb (G 'dupbind?)
           (test (gzdb '(: a 1  (f x) (: b 1  b 2  b)  g 3) = 1)
                 (gzdb '(: _ 1  _ 2  (f x) x) = 0)
                 (gzdb '(: a 1  g '(: c 1  c 2)  a) = 0)))
      0))
; a lexer body calling an emitter declines on cost whether the emitter is a sibling lambda or
; a value import: one verdict for one body, the same natives under either spelling. glaze2 lays
; each lambda alone, so its count follows the spelling
(: G (cite 'glaze)
   gzsp-body '(? (n <= i) acc (? (s i = 32) (emit acc 'sp i (i + 1)) (? (s i = 10) (emit acc 'nl i (i + 1)) (? (s i = 9) (emit acc 'tab i (i + 1)) (? (s i < 48) (emit acc 'punct i (i + 1)) (? (s i < 58) (emit acc 'digit i (i + 1)) (? (s i < 65) (emit acc 'sym i (i + 1)) (emit acc 'word i (i + 1)))))))))
   (gzsp-n src) (: F (ev 'fires) a (peep F () 0) lx (ev src 1) [(getenv "LOVE_GLAZE" = "2" ? 0 (peep F () 0 - a)) (nat? lx) (lx "a 1" 3 0 ())])
   (? G (test ((gzsp-n ['\ 'keep [': '(emit acc k a b) '(keep && a < b ? ([k a b] . acc) acc) '(lx s n i acc) gzsp-body 'lx]])
              = gzsp-n ['\ 'keep [': '(mk-emit kp) '(\ acc k a b (kp && a < b ? ([k a b] . acc) acc)) 'emit '(mk-emit keep) '(lx s n i acc) gzsp-body 'lx]]))
      0))
; a deopt reruns a group from its entry: a cask written blind reruns the same, one written after a read of
; itself need not, so the group check takes the first and refuses the second -- answering, never a miss
(: G (cite 'glaze)
   (? G (: R (G 'jgir-rerun-ok?)
           (gzro d) (trap (_ \ R d ()) 0 (a \ _ \ 'scared))
           (test (1 = gzro [(['f 'c 'i 'n] . '(? (= i n) c (f (pin c i 65) (+ i 1) n)))])
                 (0 = gzro [(['f 'c 'i 'n] . '(? (= i n) c (f (pin c i (+ 1 (peep c i))) (+ i 1) n)))])))
      0))
; a list literal led by a constant, ['p x], glazes as its cons spelling does: the known prefix
; of a saturated nif stays an operand, never a partial for a head
(: (gzqh-l s i acc) (i = #s ? acc (gzqh-l s (i + 1) (['p (s i)] . acc)))
   (gzqh-c s i acc) (i = #s ? acc (gzqh-c s (i + 1) ((. 'p (. (s i) ())) . acc)))
   (gzqh-n s i acc) (i = #s ? acc (gzqh-n s (i + 1) ([7 (s i)] . acc)))
   _ (test (gzqh-l "ab" 0 () = [['p 98] ['p 97]]) (gzqh-l "ab" 0 () = gzqh-c "ab" 0 ())
           (gzqh-n "ab" 0 () = [[7 98] [7 97]])
           (nat? gzqh-l = nat? gzqh-c) (nat? gzqh-n = nat? gzqh-c))
   0)
; a text literal in a loop glazes as its quote does: the same node, so the same answers and the
; same identity. a leaf with one stays interpreted, its native not worth the bytes
(: (gzsl-b s i acc) (i < 1 ? acc (gzsl-b s (i - 1) (? (= s "ab") (+ acc 1) acc)))
   (gzsl-q s i acc) (i < 1 ? acc (gzsl-q s (i - 1) (? (= s '"ab") (+ acc 1) acc)))
   (gzsl-k i acc) (i < 1 ? acc (gzsl-k (i - 1) "ab"))
   (gzsl-f s) (? (= s "ab") 1 0)
   gzsl-now (: (live _) (arena 0 1 - arena 0 2) b (live 0) f (ev '(\ x (x * 3 + 1))) (b < live 0))   ; made is compiled: not a hot-calls count
   _ (test (gzsl-b "ab" 3 0 = 3) (gzsl-b "ac" 3 0 = 0) (gzsl-b "ab" 3 0 = gzsl-q "ab" 3 0)
           (gzsl-k 2 0 = "ab") (gzsl-k 2 0 == gzsl-k 3 0)
           (nat? gzsl-b = nat? gzsl-q) (nat? gzsl-k = nat? gzsl-q)
           (gzsl-f "ab" = 1) (gzsl-f "b" = 0) (gzsl-now && getenv "LOVE_GLAZE" != "2" ? !(nat? gzsl-f) 1))   ; glaze2 lays the leaf
   0)

; --- a map param's probe reads and writes the group's own registers ---
(: gzmp-t (pins (tablet 8) 5 50 6 60 7 70)
   gzmp-r (ev '(: (scan m i acc) (? (< i 8) (scan m (+ i 1) (+ acc (peep m i 0))) acc)
                  (fill m i) (? (< i 3) (fill (pin m i (+ i 1)) (+ i 1)) m)
                  (go m) (scan (fill m 0) 0 0)
                  go))
   _ (test (gzmp-r gzmp-t = 186) (gzmp-t 2 = 3))
   0)

; --- a grid past an imm12 still answers: a64 declines it, x64 compiles it ---
(: gzg-b (ev '(: (mand c z it)
                 (it < 3 && re z * re z + im z * im z <= 4.0 ? (mand c (z * z + c) (it + 1)) it)
                 (col px py acc) (py < 5000 ? (col px (py + 1) (acc + mand ((3.0 + px * 0.25) ~ (py * 0.25)) (0.0 ~ 0.0) 0)) acc)
                 (grid px acc) (px < 2 ? (grid (px + 1) (acc + col px 0 0)) acc)
                 grid))
   gzg-l (ev '(: (mand c z it)
                 (it < 5000 && re z * re z + im z * im z <= 4.0 ? (mand c (z * z + c) (it + 1)) it)
                 (col px py acc) (py < 3 ? (col px (py + 1) (acc + mand ((3.0 + px * 0.25) ~ (py * 0.25)) (0.0 ~ 0.0) 0)) acc)
                 (grid px acc) (px < 2 ? (grid (px + 1) (acc + col px 0 0)) acc)
                 grid))
   _ (test (gzg-b 0 0 = 10000) (gzg-l 0 0 = 6))
   ; the nest's native stands for its loops called at their start only: any other entry runs the loops
   gzg-s (ev '(: (mand c z it)
                 (it < 3 && re z * re z + im z * im z <= 4.0 ? (mand c (z * z + c) (it + 1)) it)
                 (col px py acc) (py < 3 ? (col px (py + 1) (acc + mand ((3.0 + px * 0.25) ~ (py * 0.25)) (0.0 ~ 0.0) 0)) acc)
                 (grid px acc) (px < 2 ? (grid (px + 1) (acc + col px 0 0)) acc)
                 grid))
   gzg-c (ev '(: (mand c z it)
                 (it < 3 && re z * re z + im z * im z <= 4.0 ? (mand c (z * z + c) (it + 1)) it)
                 (col px py acc) (py < 5000 ? (col px (py + 1) (acc + mand ((3.0 + px * 0.25) ~ (py * 0.25)) (0.0 ~ 0.0) 0)) acc)
                 col))
   _ (test (show [(gzg-s 0 0) (gzg-s 1 0) (gzg-s 0 5) (gzg-s 0 1.5) (gzg-s 3 0) (gzg-s 0 0.0)] = "(6 3 11 7.5 0 6.0)")
           ([(gzg-c 0 0 0) (gzg-c 0 4990 0) (gzg-c 1 4999 7)] = [5000 10 8]))
   ; a constant twin folds to a twin literal, which lowers as a twin; a recurrence left spelling re and im stays the twin's
   gzg-t (ev '(: (mand c z it)
                 (it < 3 && re z * re z + im z * im z <= 4.0 ? (mand c (z * z + c) (it + 1)) it)
                 (col px py acc) (py < 5000 ? (col px (py + 1) (acc + mand ((3.0 + px * 0.25) ~ (py * 0.25)) (0.0 ~ 0.0) 0)) acc)
                 [(mand (3.0 ~ 1247.5) (0.0 ~ 0.0) 0) (mand (3.0 ~ 1247.5) (0.0 ~ 0.0) 0) (col 0 4990 0)]))
   ; the constants spelled in the source, (mand c z 0) at each cell of a 50-cell loop
   (gzg-k cz) (ev (': . ['(mand c z it) '(it < 3 && re z * re z + im z * im z <= 4.0 ? (mand c (z * z + c) (it + 1)) it)
                         '(col px py acc) ['? '(py < 50) ['col 'px '(py + 1) ['+ 'acc ['mand <cz <>cz 0]]] 'acc]
                         '(col 0 0 0)]))
   _ (test (gzg-t = [1 1 10])
           (map gzg-k [[(5.0 ~ 1.0) (0.0 ~ 0.0)] [(0.1 ~ 0.2) (0.0 ~ 0.0)] [5 0] [5.0 0.0]] = [50 150 50 50]))
   ; a nest answers the interp's, on the native's shape or off it: an inner call's start and acc, the recurrence's starts, a step
   gzg-m '(mand c z it)  gzg-mb '(it < 3 && re z * re z + im z * im z <= 4.0 ? (mand c (z * z + c) (it + 1)) it)
   gzg-o '(grid px acc)  gzg-ob '(px < 4 ? (grid (px + 1) (acc + col px 0 0)) acc)
   (gzg-i k a) (ev (': . [gzg-m gzg-mb '(col px py acc) '(py < 8 ? (col px (py + 1) (acc + mand ((3.0 + px * 0.25) ~ (py * 0.25)) (0.0 ~ 0.0) 0)) acc)
                          gzg-o ['? '(px < 4) ['grid '(px + 1) ['+ 'acc ['col 'px k a]]] 'acc] '(grid 0 0)]))
   (gzg-r z i) (ev (': . [gzg-m gzg-mb '(col px py acc) ['? '(py < 8) ['col 'px '(py + 1) ['+ 'acc ['mand '((3.0 + px * 0.25) ~ (py * 0.25)) z i]]] 'acc]
                          gzg-o gzg-ob '(grid 0 0)]))
   (gzg-p st) (ev (': . [gzg-m gzg-mb '(col px py acc) ['? '(py < 8) ['col 'px ['+ 'py st] '(acc + mand ((3.0 + px * 0.25) ~ (py * 0.25)) (0.0 ~ 0.0) 0)] 'acc]
                         gzg-o gzg-ob '(grid 0 0)]))
   _ (test (map (ka \ gzg-i <ka <>ka) [[0 0] [5 0] [0 100] [7 1]] = [32 12 432 8])
           (map (zi \ gzg-r <zi <>zi) [[(0.0 ~ 0.0) 0] [(0.0 ~ 0.0) 2] [(1.5 ~ 1.5) 0] [(0.0 ~ 0.0) 5]] = [32 96 0 160])
           (map gzg-p [1 2 3] = [32 16 12])
           (ev (': . [gzg-m '(it < 3 && re z * re z + im z * im z <= 4.0 + 0 * it ? (mand c (z * z + c) (it + 1)) it)
                      '(col px py acc) '(py < 8 ? (col px (py + 1) (acc + mand ((3.0 + px * 0.25) ~ (py * 0.25)) (0.0 ~ 0.0) 0)) acc)
                      gzg-o gzg-ob '(grid 0 0)]) = 32))
   ; the native takes the outer loop's own args, a literal inner start, and deopts on a non-fixnum or an acc past a fixnum;
   ; where it is native and the float lanes run, half the nest runs at least 3x its declined twin (a test the native will not read), best of three
   (gzg-nest t k w) (ev (': . ['(mand c z it) ['? ['&& '(it < 40) t] '(mand c (z * z + c) (it + 1)) 'it]
                              ['col 'px 'py 'acc] ['? '(py < 20) ['col 'px '(py + 1) ['+ 'acc ['mand ['twin ['- ['* 'px (3.0 / w)] 2.0] '(py * 0.15 - 1.5)] '(0.0 ~ 0.0) 0]]] 'acc]
                              gzg-o ['? ['px '< w] ['grid '(px + 1) ['+ 'acc ['col 'px k 0]]] 'acc] 'grid]))
   gzg-q '(re z * re z + im z * im z <= 4.0)
   gzg-g (gzg-nest gzg-q 0 40)  gzg-h (gzg-nest gzg-q 7 40)
   (gzg-t1 f) (: t0 (clock 0) r (f 100 0) [r (clock t0)])
   (gzg-tm f) (: w (gzg-t1 f) a (gzg-t1 f) b (gzg-t1 f) c (gzg-t1 f) [<w (min <>a (min <>b <>c))])
   _ (test (map (ab \ gzg-g <ab <>ab) [[0 0] [20 0] [20 7] [39 0] [40 5] [50 5] [-3 0] [0 1.5] [20.5 0] [0 4611686018427387900]]
            = [8574 5430 5437 45 5 5 8634 8575.5 5383 4611686018427396474])
           (map (ab \ gzg-h <ab <>ab) [[0 0] [20 0] [1 1]] = [7265 4475 7214])
           (!(nat? gzg-g) || !(cite 'glaze 'targets love-arch 'float) || (: na (gzg-tm (gzg-nest gzg-q 0 1000)) tw (gzg-tm (gzg-nest '(abs z <= 2.0) 0 1000))
                                (<na = <tw && 3 * <>na < <>tw))))
   ; the host row's word is the vm's: a charm holds 8w-1 bits, signed
   _ (cite 'glaze 'targets love-arch @ row
        (row == () ? 0
           (: top (2 ** (8 * row 'word - 2))
              (test (charm? (top - 1)) !(charm? top) (charm? -top) !(charm? (-top - 1))))))
   0)
; a float grid past its registers still glazes: a constant past f7 loads where it is read (seven and eight of
; them here), and a dry pool spills to the stack (five fvars with binop updates against three free registers)
(: G (cite 'glaze)
   (gzk-c t u) ['(mand cx cy zx zy it) ['? ['&& '(< it 40) ['<= ['+ '(* 0.25 zx) ['+ 'zx t]] 4.0]] ['mand 'cx 'cy 'zy ['+ 2.0 ['- u '(* 0.5 zx)]] '(+ it 1)] 'it]
                '(row px acc) '(? (< px 9) (row (+ px 1) (+ acc (mand (+ (- 0 2.0) (* px 0.125)) 0.25 0.0 0.0 0))) acc) '(row 0 0)]
   gzk-ps [(': . gzk-c 0.25 2.0) (': . gzk-c 0.1 2.0) (': . gzk-c 0.375 3.0)
           '(: (mand cx a b c d e it) (? (&& (< it 20) (<= (+ a b) 4.0)) (mand cx (+ (* a 0.5) cx) (+ b cx) (+ c a) (+ d b) (* e 0.5) (+ it 1)) it)
               (row px acc) (? (< px 8) (row (+ px 1) (+ acc (mand (* px 0.125) 0.0 0.0 0.0 0.0 0.0 0))) acc) (row 0 0))]
   (gzk-gl? x) (: l ((G 'canon) ((G 'ev-lower) x)) w ((G 'twolow) ((G 'castbuild) l)) (show ((G 'autonat) w) != show w))
   (? G (test (map ev gzk-ps = [18 18 18 83]) (map (G 'base-ev) gzk-ps = [18 18 18 83])
              (!(G 'targets love-arch 'float) || map gzk-gl? >gzk-ps = [1 1 1]))
      0))
; a grid's writeback is a parallel move: an update naming an fvar another update writes reads it first, in
; the packed kernel (two loops, an even inner trip, on x64) and the scalar one (an odd trip), and a swap lays
(: G (cite 'glaze)
   gwb-m ['(mand cx cy zx zy it) '(? (&& (< it 20) (<= (+ zx (* zy 2.0)) 4.0)) (mand cx cy (+ zy cy) zx (+ it 1)) it)]
   (gwb-2 n) (': . gwb-m + ['(col px py acc) ['? ['< 'py n] '(col px (+ py 1) (+ acc (mand (* px 0.125) (* py 0.125) 0.0 0.0 0))) 'acc]
                         '(grid px acc) '(? (< px 4) (grid (+ px 1) (+ acc (col px 0 0))) acc) '(grid 0 0)])
   (gwb-1 zs) ['(mand cx zx zy it) ['? '(&& (< it 20) (<= (+ zx (* zy 2.0)) 4.0)) (['mand 'cx] + zs + ['(+ it 1)]) 'it]
                '(row px acc) '(? (< px 9) (row (+ px 1) (+ acc (mand (* px 0.125) 0.0 0.0 0))) acc) '(row 0 0)]
   gwb-ps [(gwb-2 4) (gwb-2 5) (': . gwb-1 '((+ zy cx) zx)) (': . gwb-1 '(zy zx))]
   (gwb-gl? x) (: l ((G 'canon) ((G 'ev-lower) x)) w ((G 'twolow) ((G 'castbuild) l)) (show ((G 'autonat) w) != show w))
   (? G (test (map ev gwb-ps = [240 264 83 180]) (map (G 'base-ev) gwb-ps = [240 264 83 180])
              (!(G 'targets love-arch 'float) || map gwb-gl? gwb-ps = [1 1 1 1]))
      0))
