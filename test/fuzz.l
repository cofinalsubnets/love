; property fuzzer over the functional rng: a generator is st -> (value . st').
; fz-find runs one n times from a fixed seed, answering (1 0) or (0 counterexample)
(:
 ; --- generator monad over the functional rng ---
 fz-pure (.)
 (fz-map f g) (st \ g st @ r (f <r . >r))
 (fz-bind g k) (st \ g st @ r (k <r >r))
 ; --- primitive draws: every range keeps hi > lo so random never mods by 0 ---
 (fz-nat n) (st \ random st n)                     ; [0, n)
 (fz-int lo hi) (fz-map (+ lo) (fz-nat (hi - lo))) ; [lo, hi)
 (fz-elt l) (st \ random st #l @ r (<(drop <r l) . >r))
 (fz-oneof gs) (fz-bind (fz-nat #gs) (k \ <(drop k gs)))
 (fz-rep n g) (n < 1 ? (fz-pure ())
    (st \ (: a (g st) b (fz-rep (n - 1) g >a) ((<a . <b) . >b))))
 (fz-list mx g) (st \ random st (1 + mx) @ r (fz-rep <r g >r))        ; length in [0,mx]
 (fz-pair2 ga gb) (st \ (: a (ga st) b (gb >a) ([<a <b] . >b)))
 (fz-trip ga gb gc)
   (st \ (: a (ga st) b (gb >a) c (gc >b) ([<a <b <c] . >c)))
 ; --- the driver: n trials from seed sd, first counterexample wins ---
 (fz-find n sd g p)
   (: (go n st) (n < 1 ? (1 . 0)
        (g st @ r (p <r ? (go (n - 1) >r) (0 . <r))))
      (go n (wheel sd)))
 (fz-ok n sd g p) <(fz-find n sd g p))

; --- value generators over the numeric tower ---
(: fz-fix    (fz-int -1000 1000)
   fz-fix-nz (fz-map (x \ x = 0 ? 1 x) fz-fix)           ; a safe divisor
   ; s * 2^e, e up to 160: the box and bignum tiers, both signs
   fz-bignum (fz-bind (fz-int 58 160) (e \ fz-map (s \ s * e 2) (fz-elt '(-3 -1 1 3 5))))
   fz-num    (fz-oneof [fz-fix fz-bignum])
   fz-num-nz (fz-map (x \ x = 0 ? 1 x) fz-num)
   fz-elem   (fz-int -20 20)
   fz-l      (fz-list 8 fz-elem))                        ; length 0..8

; ---- numeric-tower algebra across fixnum / box / bignum ----
(test
 (fz-ok 400 1 (fz-pair2 fz-num fz-num) (v \ <v + <>v = <>v + <v))
 (fz-ok 400 2 (fz-pair2 fz-num fz-num) (v \ <v * <>v = <>v * <v))
 (fz-ok 300 3 (fz-trip fz-num fz-num fz-num)
   (v \ (<v + <>v) + <>>v = <v + (<>v + <>>v)))
 (fz-ok 300 4 (fz-trip fz-num fz-num fz-num)
   (v \ (<v * <>v) * <>>v = <v * (<>v * <>>v)))
 (fz-ok 300 5 (fz-trip fz-num fz-num fz-num)
   (v \ <v * (<>v + <>>v) = <v * <>v + <v * <>>v))
 (fz-ok 400 6 fz-num (a \ a = 0 - (0 - a)))
 (fz-ok 300 7 (fz-pair2 fz-num fz-num) (v \ <v - <>v = 0 - (<>v - <v)))
 (fz-ok 300 8 fz-num (a \ 0 = a * 0))
 (fz-ok 300 9 fz-num (a \ a = a * 1))
 ; divmod: a = (a//b)*b + a%b
 (fz-ok 400 10 (fz-pair2 fz-num fz-num-nz)
   (v \ <v = <v // <>v * <>v + (<v % <>v)))
 ; the remainder wears the dividend's sign (truncated division)
 (fz-ok 400 11 (fz-pair2 fz-fix fz-fix-nz)
   (v \ (<v % <>v) @ r (r = 0 || (r < 0) = (<v < 0))))
 ; the power recurrence, and modpow against ** then %
 (fz-ok 300 12 (fz-pair2 (fz-int -6 7) (fz-nat 14))
   (v \ (1 + <>v) <v = (<v * <>v <v)))
 (fz-ok 250 13 (fz-trip (fz-nat 30) (fz-nat 14) (fz-int 2 500))
   (v \ modpow <v <>v <>>v = <>v <v % <>>v))
 (fz-ok 300 14 (fz-pair2 fz-fix-nz fz-fix-nz)
   (v \ gcd <v <>v @ g (0 = <v % g && 0 = <>v % g))))

; ---- church numerals: the operator stays 0..6 so no exponent or depth runs away ----
(: fz-op (fz-int 0 7))
(test
 ; (n m) == m ** n
 (fz-ok 300 15 (fz-pair2 fz-op (fz-int -4 5))
   (v \ <v <>v = <v <>v))
 ; ((n (+ k)) x) == x + n*k
 (fz-ok 300 16 (fz-trip fz-op (fz-int -3 4) (fz-int -10 10))
   (v \ <v * <>v + <>>v = (<v (+ <>v) <>>v))))

; ---- list-combinator identities ----
(test
 (fz-ok 300 20 fz-l (l \ l = rev (rev l)))
 (fz-ok 300 21 fz-l (l \ l = map id l))
 (fz-ok 300 22 fz-l (l \ l = foldr (.) () l))
 ; $ of a cat is the saturated sum of both element sums
 (fz-ok 300 23 (fz-pair2 fz-l fz-l)
   (v \ (: (sum x) (foldl (+) 0 x)
           a <v b <>v
           (#(a + b) = #a + #b && $(a + b) = $(sum a + sum b)))))
 (fz-ok 300 24 (fz-pair2 fz-l fz-l)
   (v \ rev (<v + <>v) = rev <>v + rev <v))
 (fz-ok 300 25 fz-l (l \ #(map (+ 1) l) = #l))
 ; take n ++ drop n, n within [0, length]
 (fz-ok 300 26 (fz-bind fz-l (l \ fz-map (n \ [l n]) (fz-int 0 (1 + #l))))
   (v \ <v = take <>v <v + drop <>v <v))
 ; filter never grows the spine (the clamped $ may grow)
 (fz-ok 300 27 fz-l
   (l \ (: p (x \ 0 = x % 2)
           (all p (filter p l) && #(filter p l) <= #l))))
 (fz-ok 300 28 (fz-pair2 fz-elem fz-l) (v \ elem <v (<v . <>v))))

; ---- print -> read round trip on random s-expressions ----
(: (fz-s2cl s) ((: (g i) (? (i < #s) (peep s i 0 . g (1 + i)))) 0)
   (fz-rd x) (rd-test (fz-s2cl (show x)) @ r (two? r ? <r r))
   fz-syms '(a b c d foo bar baz qux)
   fz-leaf (fz-oneof [(fz-elt fz-syms) (fz-int -500 500)])
   (fz-sexp d) (d < 1 ? fz-leaf
      (st \ random st 3 @ r               ; 1/3 leaf, 2/3 a bounded list
            (<r = 0 ? (fz-leaf >r)
               (fz-list 4 (fz-sexp (d - 1)) >r)))))
(test
 (fz-ok 200 30 fz-leaf (x \ x = fz-rd x))
 (fz-ok 200 31 (fz-sexp 3) (x \ x = fz-rd x))
 (fz-ok 150 32 (fz-sexp 4) (x \ x = fz-rd x)))

; ---- array broadcasting and reduction ----
; same random length, so elementwise ops line up
(: fz-arrpair (fz-bind (fz-int 1 6) (n \ (st \
                                               (: a (fz-rep n fz-elem st) b (fz-rep n fz-elem >a)
                                                  ([(star-tray [n] <a) (star-tray [n] <b)] . >b))))))
(test
 (fz-ok 250 40 fz-arrpair (v \ all id (<v + <>v = <>v + <v)))
 (fz-ok 250 41 fz-arrpair (v \ all id (<v * <>v = <>v * <v)))
 (fz-ok 250 42 fz-arrpair (v \ +(<v + <>v) = +<v + +<>v)))

; ---- strings ----
; an empty snip may be nil, which `=` tells from "", so such a comparison goes through fz-norm
(: fz-byte (fz-int 0 256)
   (fz-cl->str cl) (two? cl ? (string cl) "")
   (fz-norm x) (x ? x "")
   (fz-str mx) (fz-map fz-cl->str (fz-list mx fz-byte))    ; length 0..mx
   fz-s    (fz-str 12)
   fz-s2   (fz-pair2 fz-s fz-s)
   fz-s3   (fz-trip fz-s fz-s fz-s)
   fz-cl1  (fz-bind (fz-int 1 12) (n \ fz-rep n fz-byte))
   ; a string and a split point i in [0, length]
   fz-s-i  (fz-bind fz-s (s \ fz-map (. s) (fz-int 0 (1 + #s))))
   ; a string with 0 <= i <= j <= length
   fz-s-ij (fz-bind fz-s (s \ fz-bind (fz-int 0 (1 + #s))
             (i \ fz-map (j \ [s i j]) (fz-int i (1 + #s))))))
(test
 ; +: length adds, associative, "" a two-sided identity
 (fz-ok 300 50 fz-s2 (v \ $(<v + <>v) = $<v + $<>v))
 (fz-ok 250 51 fz-s3 (v \ (<v + <>v) + <>>v = <v + (<>v + <>>v)))
 (fz-ok 300 52 fz-s (s \ s = "" + s))
 (fz-ok 300 53 fz-s (s \ s = s + ""))
 ; snip: any split reconcatenates. 64-bit words only: elsewhere the rng stream diverges
 ; into inputs that fail
 (word ? (fz-ok 300 54 fz-s-i (v \ <v = fz-norm (fz-norm (snip <v 0 >v) +
                                                 fz-norm (snip <v >v #<v)))) 1)
 (word ? (fz-ok 300 55 fz-s (s \ s = fz-norm (snip s 0 #s))) 1)
 ; the snip length is j-i, and out-of-range indices clamp to [0, length]
 (fz-ok 300 56 fz-s-ij (v \ <>>v - <>v = #(snip <v <>v <>>v)))
 (fz-ok 300 57 fz-s (s \ fz-norm (snip s 0 #s) = fz-norm (snip s -9 (99 + #s))))
 (fz-ok 250 58 fz-s2 (v \ <v = fz-norm (snip (<v + <>v) 0 #<v)))
 (fz-ok 250 59 fz-s2 (v \ <>v = fz-norm (snip (<v + <>v) #<v (#<v + #<>v))))
 ; charlist->string round-trips by bytes and length
 (fz-ok 300 60 fz-s (s \ s = string s))
 (fz-ok 250 61 fz-cl1 (cl \ cl = fz-s2cl (string cl)))
 (fz-ok 250 62 fz-cl1 (cl \ (: (ln x) (foldl (n \ _ \ 1 + n) 0 x) (ln cl = #(string cl)))))
 ; peep yields the default outside [0, length)
 (fz-ok 300 63 fz-s (s \ 'oob = peep s #s 'oob && 'oob = peep s -1 'oob))
 (fz-ok 250 64 fz-s (s \ s = fz-rd s)))

; ---- mixed-band + and *: associativity across the bands ----
; `*` on chains (the cartesian product) associates only up to reassociation: fz-mul-skip
; leaves those shapes out
(: fz-nomv (fz-elt '(sym alpha b))
   ; * against a chain repeats it, so the count stays small; it repeats by a natural, and a count
   ; under 0 is no count, so * draws naturals: two under 0 make one above
   fz-small (fz-int -4 5)
   fz-mix  (fz-oneof [fz-small fz-s fz-nomv fz-l])
   fz-mix3 (fz-trip fz-mix fz-mix fz-mix)
   fz-mixn (fz-oneof [(fz-int 0 5) fz-s fz-nomv fz-l])
   fz-mixn3 (fz-trip fz-mixn fz-mixn fz-mixn)
   (fz-txt? v) ((string? v || (v = () ? 0 (nom? v))) ? 1 0)
   (fz-ch? v)  (two? v ? 1 0)
   (fz-mul-skip a b c) (fz-ch? a && (fz-ch? b || fz-ch? c) && !(fz-txt? b) && !(fz-txt? c))
   (fz-add-assoc v)
    (v @ (a b c) (a + b + c = a + (b + c)))
   (fz-mul-assoc v)
    (v @ (a b c) (fz-mul-skip a b c ? 1 (a * b * c = a * (b * c))))
   fz-rows
    [['add-assoc-mixed 400 70 fz-mix3 fz-add-assoc]
     ['mul-assoc-mixed 400 71 fz-mixn3 fz-mul-assoc]]
   (fz-row r)
    (r @ (nom n sd g p)
       (fz-find n sd g p @ res
        (<res ? 1 (puts ("fuzz FAILED: " + string nom + "   at " + show >res + "\n"), 0))))
   (fz-all rs) (atom? rs ? 1 (fz-row <rs && fz-all >rs)))
(test (fz-all fz-rows))

; ---- a number of each kind beside a list or a text: + answers that, - * / answer ()
; and a fixnum * repeats it, an improper list's tail dropped. gcd answers () unless both are
; integers, and always answers
(: fz-knum (fz-oneof [fz-fix fz-bignum (fz-map (x \ x / 7) fz-fix) (fz-map (x \ x ~ 1) fz-elem)
                      (fz-bind fz-elem (n \ fz-map (d \ n /// d) (fz-int 2 9)))
                      (fz-map (x \ iota 3 + x) fz-elem) (fz-map (x \ iota 2 / x) fz-fix-nz)])
   fz-tail (fz-oneof [fz-elem fz-nomv (fz-elt ["" "s" "ab"])])
   fz-kseq (fz-oneof [(fz-bind fz-elem (x \ fz-map (t \ (. x t)) fz-tail))   ; an improper list
                      fz-l fz-s])
   fz-kop (fz-elt [(+) (-) (*) (/)])
   (fz-proper l) (two? l ? (. <l (fz-proper >l)) ())
   (fz-kside v) (v @ (k c f)
     (: l (f k c) r (f c k)
      (? (nil? c) 1                                     ; () is the point, not a list
         (f == (+)) (l = c && r = c)
         (f == (*) && charm? k) (!(two? c) || l = k * fz-proper c && r = l)   ; the tail drops
         (l = () && r = ()))))
   fz-kany (fz-oneof [fz-knum fz-kseq fz-nomv])
   (fz-kgcd v) (v @ (a b)
     (gcd a b @ d (whole? a && whole? b ? (d = 0 ? (a = 0 && b = 0) (0 = a % d && 0 = b % d)) (d = ()))))
   fz-krows
    [['num-beside-seq 600 80 (fz-trip fz-knum fz-kseq fz-kop) fz-kside]
     ['gcd-total 600 81 (fz-pair2 fz-kany fz-kany) fz-kgcd]])
(test (fz-all fz-krows))
(test ([1 1] = 2 * (. 1 'z))                     ; the tail drops, by choice
      ([1 2 1 2] = (. 1 (. 2 "s")) * 2) !((. 1 (. 2 "s")) * -2)
      ((. 1 'z) = 1 /// 3 + (. 1 'z))
      !(gcd 4 'z) !(gcd 4 ()) !(gcd 4 2.0) (2 = gcd (2 ** 70) 6))

; ---- net is a star: a seeded generator of every kind, nested; a failure prints its seed and a
; shrunk recipe. the oracle leg holds a tray's net, and an int tray's product, to its list's
(: fzn-i (1 / 0)
   fzn-w (word ? (62 2) (30 2))
   fzn-zs [0 1 -1 7 -12 (fzn-w - 1) fzn-w (0 - fzn-w) (fzn-w + (fzn-w - 1)) (0 - fzn-w - fzn-w)]
   fzn-rs [0.0 -0.0 1.0 -1.0 0.5 -2.5 3.0 fzn-i (0 - fzn-i)]
   (fzn-pick l) (l (rand #l))
   (fzn-twin _) (: a (fzn-pick fzn-rs) b (fzn-pick fzn-rs) (a ~ b))
   (fzn-scalar _)
    (rand 12 @ 0 (fzn-pick fzn-zs)
               1 (: e (58 + rand 100) s (fzn-pick [-3 -1 1 3]) (s * e 2))
               2 (: a (rand 41 - 20) b (1 + rand 9) (a /// b))
               3 (fzn-pick fzn-rs)
               4 (fzn-twin 0)
               5 ()
               6 (fzn-pick ['a 'zz])
               7 (nom 0)
               8 (fzn-pick ["" "ab"])
               9 (rand 2001 - 1000)
               10 {'a 1}
               (x \ x))
   ; recipes: [0 x] a value, (1 . rs) a list, (2 c sh . es) a tray of ctor c, [3 r] a tablet,
   ; [4] an undefined element of a float or twin tray
   (fzn-rec d) (: k (d < 1 ? 0 (rand 5))
                 (k @ 0 [0 (fzn-scalar 0)]
                      1 (. 1 (fzn-recs (rand 4) (d - 1)))
                      4 [3 (fzn-rec (d - 1))]
                      (fzn-tray (d - 1))))
   (fzn-recs n d) (n < 1 ? () (: a (fzn-rec d) b (fzn-recs (n - 1) d) (. a b)))
   (fzn-dims r m) (r < 1 ? () (: a (1 + rand m) b (fzn-dims (r - 1) m) (. a b)))
   (fzn-tray d) (: c (rand 4) r (1 + rand 3) sh (fzn-dims r (r = 1 ? 5 2)) es (fzn-elts c (prod sh) d)
                  (. 2 (. c (. sh es))))
   (fzn-elt c d) (c @ 0 [0 (fzn-pick fzn-zs)]
                      1 (rand 6 ? [0 (fzn-pick fzn-rs)] [4])
                      2 (rand 6 @ 0 [4] 1 [0 (fzn-pick fzn-rs)] [0 (fzn-twin 0)])
                      (fzn-rec d))
   (fzn-elts c n d) (n < 1 ? () (: a (fzn-elt c d) b (fzn-elts c (n - 1) d) (. a b)))
   (fzn-build r) (<r @ 0 <>r
                       1 (map fzn-build >r)
                       3 (pin {} 'k (fzn-build <>r))
                       4 ()
                       (fzn-trayof <>r <>>r >>>r))
   ; an undefined element is inf - inf
   (fzn-trayof c sh es)
    (: vs (map (e \ <e = 4 ? fzn-i (fzn-build e)) es)
       ms (map (e \ <e = 4 ? fzn-i 0.0) es)
       (c @ 0 (star-tray sh vs)
            1 (gem-tray sh vs - gem-tray sh ms)
            2 (twin-tray sh vs - twin-tray sh ms)
            (top-tray sh vs)))
   ; the same number either way: across a twin and a real, re and im
   (fzn-same a b) (a = b || ((twin? a || twin? b) && re a = re b && im a = im b))
   ; an int tray's product is its list's too: a float one keeps IEEE
   (fzn-bad r) (: x (fzn-build r) n (net x)
                 (!(star? n) || ((<r = 2) && (: l (map fzn-build >>>r)
                                                (!(fzn-same n (net l)) || ((<>r = 0) && !(prod x = prod l)))))))
   (fzn-drop l k) (k < 1 ? >l (. <l (fzn-drop >l (k - 1))))
   ; smaller recipes: a part, or one part fewer (a tray then rank 1)
   (fzn-cands r)
    (<r @ 1 (>r + map (k \ (. 1 (fzn-drop >r k))) (jot #>r))
          2 (: es >>>r n #es
               (filter (e \ <e != 4) es
                + (n < 2 ? () (map (k \ (. 2 (. <>r (. [(n - 1)] (fzn-drop es k))))) (jot n)))))
          3 [<>r]
          ())
   (fzn-shrink r) (: c (filter fzn-bad (fzn-cands r)) (two? c ? (fzn-shrink <c) r))
   ; seeds lo up to hi, each its own stream, depth d; 1, or 0 after printing the first failure
   (fzn-run lo hi d)
    (: (go s) (s >= hi ? 1
                (: _ (rng-set (wheel s)) r (fzn-rec d)
                   (fzn-bad r ? (: m (fzn-shrink r)
                                  (puts ("net fuzz FAILED seed " + show s + ": " + show (fzn-build m)
                                         + "   recipe " + show m + "\n"), 0))
                      (go (s + 1)))))
       st (rng-get 0) a (go lo)
       (rng-set st, a)))
(test (fzn-run 1 301 3))
