; test/glaze2/surf.l: the surface law. every surface ev hands the hook while it compiles a form is
; csurf's print of one of core's sites, mint for mint: a lambda, or a let's body under its names
; reversed, its plain print, the one ev stashes; where ev stashes none, the let's body and a cell's
; thunk of its outer binding the marked print, the text ana walks.
; over the files in G2FILES; the tally goes to stderr ahead of each file, since the last one quits
; G2SHOW n shows the first n surfaces that pair with nothing (12)
(borrow 'posix)

; the recorder, bound as the glaze hook: each surface of the form's own compile, with whether
; its text is one cana stashed. an ev the form runs has another root
(: g2s {'l () 'root 0})
(ev '(: (g2suf? s t) (? (s == t) 1 (atom? s) 0 (g2suf? >s t))
        (g2st s l) (? (atom? l) 0 (g2suf? s >>(cap l)) 1 (g2st s >l))))
(ev '(: (natjit e s a gv farq lamsup nm iop apx inl rootc)
        (g2s 'l == () ? (pin g2s 'root rootc) 0,
         (g2s 'root == rootc ? (pin g2s 'l ((s . g2st s (peep rootc 'src ())) . g2s 'l)) 0),
         e)))

(: lg (cite 'guts) lo (lg 'ev-lower) er (lg 'ev-run) cgv (lg 'gv) dsug (lg 'dsug) bless? (lg 'bodyless?)
   ti (cgv 'iop 0) ta (cgv 'apx 0) letc (cgv 'letc 0)
   (fget p) (: q (open p "r") s (slurp q) (close q, s))
   (words s) (s @ "" () (w + " " + r) (w . words r) [s])
   T {}
   (add k n) (pin T k (peep T k 0 + n))
   (cut s) (#s < 400 ? s (snip s 0 400))
   (drop n l) (n < 1 ? l (drop (n - 1) >l))
   ; --- one shape for both sides: (x) is x, a ? chain nests, a let's rows desugared, its census
   ; rows off and its body there
   (q? e) (two? e && <e == '\ && two? >e && atom? >>e)
   (nz e) (?
     (atom? e) e
     (q? e) e
     (<e == letc) (nz (': . >>e))
     (atom? >e) (<e == '? || <e == ': || <e == '\ ? () (nz <e))
     (<e == '?) (nif >e)
     (<e == '\) ('\ . init >e + [(nz (last e))])
     (<e == ':) (: r (nl >e) (': . (bless? >e ? (r + [(r (#r - 2))]) r)))
     (map nz e))
   (nif as) (? (atom? as) () (atom? >as) (nz <as) (atom? >>as) ['? (nz <as) (nz <>as)] ['? (nz <as) (nz <>as) (nif >>as)])
   (nl bs) (? (atom? bs) () (atom? >bs) [(nz <bs)] (: nd (dsug <bs <>bs) (<nd . nz >nd . nl >>bs)))
   ; --- the comparison: () when a, core's print, is b, the surface, else the first pair apart.
   ; the two are one text but for their mints, core's binders being this run's and the surface's
   ; ev's: a mint of a stands for one mint of b and no other, a mark for itself alone
   none (mint 0)
   N {'b {}}                                  ; the form's binders by mint
   (bof x) (mint? x ? (peep (N 'b) x ()) ())
   (mark? x) (x == ti || x == ta)
   (fd a b M) (?
     (mark? a || mark? b) (a == b ? () (a . b))
     (mint? a) (: m (peep (M 'f) a none) r (mint? b ? (peep (M 'r) b none) none)
       (? !(mint? b) (a . b)
          (m !== none || r !== none) (m == b && r == a ? () (a . b))
          (pin (M 'f) a b, pin (M 'r) b a, ())))
     (atom? a || q? a) (a = b ? () (a . b))
     (fdl a b M))
   (fdl a b M) (? (atom? a) (a = b ? () (a . b))
                  (atom? b) (a . b)
                  (: d (fd <a <b M) (d != () ? d (fdl >a >b M))))
   (same a b) (fdl a b {'f {} 'r {}} == ())
   ; --- core's sites, each the tail a surface must end in
   (evens l) (? (atom? l) () (atom? >l) () (<l . evens >>l))
   ; a site's print: a lambda's plain, the rest marked
   (site k t) (: u >(nz ('\ . t)) {'k k 't u 'z (csize u) 'hit 0})
   (sites nm y a) (y @
     ['iop _ h as] (foldl (b \ e \ sites nm e b) (sites nm h a) as)
     ['apx _ h as] (foldl (b \ e \ sites nm e b) (sites nm h a) as)
     ['if t x e] (sites nm e (sites nm x (sites nm t a)))
     ['lam ps _ b] (sites nm b (site 'lam >(csurf 0 nm y) . a))
     ['let rows b _] (: l (cslet 0 nm rows b)  w (cslet 1 nm rows b)
                        ; a cell's thunk of its outer binding is a lambda ev compiles
                        th (catmap (c \ (cbout c @ () () o (sites nm o [(site 'thunk [(mint 0) (csurf 1 nm o)])]))) (cscells rows))
                        (sites nm b (foldl (c \ r \ sites nm <>r c) (th + (: (bt l) (rev (evens l) + [(last l)]) (site 'let (bt l) . site 'letw (bt w) . a))) rows)))
     a)
   shown {'n 0}
   cap0 (getenv "G2SHOW" @ v (string? v && 0 < #v ? (read v) 12))
   (csize e) (two? e ? (1 + csize <e + csize >e) 0)
   ; a surface no site prints: the site nearest it of its kind, by its params' spellings, then by size
   (miss st u n ix) (shown 'n >= cap0 ? 0 (:
     _ (pin shown 'n (shown 'n + 1))
     (pn x) (bof x != () ? (cbname (bof x)) x)
     (pen s k) ((map pn (init (s 't)) = map pn (init (drop (n - k) u)) ? 0 1000000) + (st == (s 'k == 'lam || s 'k == 'let) ? 0 500000))
     cands (catmap (k \ map (s \ (pen s k + abs (s 'z - csize (drop (n - k) u)) . s)) (peep ix k ())) (map (+ 1) ^n))
     best (foldl (a \ p \ (a == () || <p < <a ? p a)) () cands)
     (best == () ? (say err ("G2 surf: no site for " + cut (show u) + "\n"))
        (: bt (>best 't) d (fdl bt (drop (n - #bt) u) {'f {} 'r {}})
           (say err ("G2 surf: a " + (st ? "stashed" "walked") + " surface is no print of core's; nearest a " + show (>best 'k)
                     + "\n  surface " + cut (show (drop (n - #bt) u)) + "\n  core    " + cut (show bt)
                     + "\n  apart at core " + cut (show <d) + "\n        surface " + cut (show >d) + "\n"))))))
   (one f) (:
     l (lo f)
     _ (pin csrc 'on 1) _ (pin csrc 'l ()) _ (pin csrc 'b ()) _ (pin g2s 'l ())
     c (cres l)
     _ (pin N 'b (foldl (t \ b \ pin t (cbm b) b) {} (csrc 'b)))
     ss (sites (csnames c) c ())
     ix (foldl (t \ s \ (: k #(s 't) (pin t k (s . peep t k ())))) {} ss)
     v (er l)
     _ (ss == () ? (pin g2s 'l ()) 0)
     _ (each (g2s 'l) (sr \ (: u >(nz <sr) st >sr n #u
          ; a stashed text is a lambda's or a let body's, in plain print; a walked one a let body's or a thunk's, marked
          (pair s v) (st == (s 'k == 'lam || s 'k == 'let) && s 'z = csize v && same (s 't) v ? (pin s 'hit 1, 1) 0)
          (try k) (? (k > n) 0
                     (any (s \ pair s (drop (n - k) u)) (peep ix k ())) 1
                     (try (k + 1)))
          (? (try 1) (add (st ? 'lam 'body) 1) (add 'diff 1, miss st u n ix)))))
     _ (each ss (s \ (s 'hit || s 'k == 'letw ? 0 (add (s 'k @ 'lam 'core-lam 'let 'core-let 'core-thunk) 1))))
     v)
   (tell p) (say err ("G2 surf " + show (map (k \ [k (peep T k 0)]) '(lam body diff core-lam core-let core-thunk)) + " before " + p + "\n"))
   (each (words (getenv "G2FILES")) (p \ (tell p, each (reads (fget p)) one))))
