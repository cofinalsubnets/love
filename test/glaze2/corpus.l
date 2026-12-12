; test/glaze2/corpus.l: the corpus run one way, G2MODE base (ev each form), print (ev core printed
; back: what core means) or scope (ev-run on core's own lowering, checking ev's imports against
; core's captures), over the files in G2FILES; the lane compares the stdouts.
; G2DEBUG marks each form on stderr before it runs
(borrow 'posix)

; scope's recorder, bound as the glaze hook: ev hands it each lambda's surface (\ imports.. params.. body),
; and its alpha's (fresh . old) pairs
(: g2hrec {'l () 'o ()})
(getenv "G2MODE" = "scope" ? (ev '(: (natjit e s a gv farq lamsup nm iop apx inl rootc)
                                      (pin g2hrec 'l (>s . g2hrec 'l), pin g2hrec 'o (peep rootc 'orig ()), e))) 0)

(: lo (cite 'guts 'ev-lower) er (cite 'guts 'ev-run)
   mode (getenv "G2MODE")
   dbg (getenv "G2DEBUG" @ v (string? v && 0 < #v))
   (words s) (s @ "" () (w + " " + r) (w . words r) [s])
   (fget p) (: q (open p "r") s (slurp q) (close q, s))
   (one f) (mode @ "base" (ev f)
                   "print" (ev (cpr (cres (lo f))))
                   (scope f))
   (mark p i) (say err ("G2 " + p + " " + show i + "\n"), flush err)
   ; a form that fails a test is named, and the failure cleared so the run goes on
   cgv (cite 'guts 'gv)
   (after p i f) (cgv 'test_get 0 @ 0 0
                   g (two? (g 'fail) ? (: _ (say err ("G2 FAIL " + p + " " + show i + " " + cut (show (g 'fail)) + "\n"))
                                        ((cgv 'test_set 0) 'fail ()))
                        0))

   ; --- scope: each core lambda found among the surfaces by its (params.. body); the rest its
   ; imports. ev rebuilds a lambda sibling in some places and imports it in others, so both sides
   ; count a once-bound lambda row as its own captures, and a cell as "cell"
   sc {'match 0 'miss 0 'bad 0}
   (bump k) (pin sc k (sc k + 1))
   (scope f) (: l (lo f) _ (pin csrc 'on 1) _ (pin csrc 'l ()) _ (pin csrc 'b ()) _ (pin g2hrec 'l ()) _ (pin g2hrec 'o ()) c (cres l)
                v (er l)
                ix (foldl (t \ u \ (: k (lastp u) (pin t k (u . peep t k ())))) {} (g2hrec 'l))
                ns (nomsin l {})
                bn (foldl (t \ b \ pin t (cbname b) (b . peep t (cbname b) ())) {} (csrc 'b))
                _ (each (csrc 'l) (p \ sclam ix ns bn <p >p))
                v)
   (drop n l) (n < 1 ? l (drop (n - 1) >l))
   ; every name in the lowered form: an import named nowhere in it is a cell's box, feel's own
   (nomsin x t) (? (nom? x || mint? x) (pin t x 1) (two? x) (nomsin >x (nomsin <x t)) t)
   (uni a r) (foldl (x \ y \ (elem y x ? x (y . x))) a r)
   ; core's captures: a binder by name, a lambda row by its own captures, each row expanded once
   (capbs bs) (: vis {}
     (go a b) (? (peep vis (cbm b) 0) a
                 (: _ (pin vis (cbm b) 1)
                    (? (cbkind b == 'cell) (uni a ["cell"])
                       (cbfn b != ()) (foldl go a (cbfn b 2))
                       (uni a [(show (cbname b))]))))
     (foldl go () bs))
   (capm m) (capbs (m 2))
   ; an import: feel's box a cell, a name of this form's lambda row its captures
   ; ev's import names a binder: the one this lambda reaches by that name, through its lambda rows'
   ; captures too, else any of this form's
   (reach bs) (: vis {}
     (go a b) (? (peep vis (cbm b) 0) a (: _ (pin vis (cbm b) 1) (cbfn b == () ? (b . a) (foldl go (b . a) (cbfn b 2)))))
     (foldl go () bs))
   ; a name alpha renamed apart is read by its old spelling
   (spell ns i) (? (peep ns i 0) i (: p (assoc i (g2hrec 'o)) (two? p ? (spell ns >p) i)))
   (capi ns bn n i) (? !(peep ns i 0) ["cell"]
                     (: own (filter (b \ cbname b == i) (reach (n 2))) bs (two? own ? own (peep bn i ()))
                      (? (any id (map (b \ cbkind b == 'cell) bs)) ["cell"]
                         (#bs = 1 && cbfn <bs != ()) (capbs bs)
                         [(show i)])))
   ; surfaces filed by their last param, the name before the body
   (lastp u) (#u < 2 ? () (u (#u - 2)))
   (sclam ix ns bn t n) (: k #t
     ; every surface ending so, any of them agreeing: one text may stand in several scopes, and a
     ; longer surface may be a merged curry, (x \ y \ y) for (y \ y)
     ms (filter (u \ #u >= k && drop (#u - k) u = t) (peep ix (lastp t) ()))
     co (sort (capm n))
     (evi m) (sort (foldl (a \ i \ uni a (capi ns bn n (spell ns i))) () (take (#m - k) m)))
     (? (ms == ()) (: _ (bump 'miss) (say err ("G2 scope miss: " + cut (show t) + "\n")))
        (any (m \ evi m = co) ms) (bump 'match)
        (: _ (bump 'bad)
           (say err ("G2 scope: " + cut (show t) + "\n  ev " + show (evi <ms) + "\n  core " + show co + "\n")))))
   (cut s) (#s < 300 ? s (snip s 0 300))

   ; the scope tally ahead of each file: the corpus's last file quits
   (sctally p) (mode = "scope" ? (say err ("G2 scope match miss bad " + show [(sc 'match) (sc 'miss) (sc 'bad)] + " before " + p + "\n")) 0)
   (each (words (getenv "G2FILES"))
     (p \ (: _ (sctally p) fs (reads (fget p)) (each (zip ^#fs fs) (z \ (dbg ? (mark p <z, one >z, after p <z >z) (one >z))))))))
