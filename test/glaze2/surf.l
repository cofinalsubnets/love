; test/glaze2/surf.l: the surface law. every surface ev hands the hook while it compiles a form is
; csurf's print of one of core's sites, but for binder spellings: a lambda (plain text), a let's
; body under its names reversed (marked text), a cell's thunk of its outer binding.
; over the files in G2FILES; the tally goes to stderr ahead of each file, since the last one quits
; G2SHOW n shows the first n surfaces that pair with nothing (12), G2SEE k a few pairs of exception k
(borrow 'posix)

; the recorder, bound as the glaze hook: each surface of the form's own compile, with whether
; its text is one feel stashed, and the alpha's (fresh . old) pairs. an ev the form runs has
; another root
(: g2s {'l () 'o () 'root 0})
(ev '(: (g2suf? s t) (? (s == t) 1 (atom? s) 0 (g2suf? >s t))
        (g2st s l) (? (atom? l) 0 (g2suf? s >>(cap l)) 1 (g2st s >l))))
(ev '(: (natjit e s a gv farq lamsup nm iop apx inl rootc)
        (g2s 'l == () ? (pin g2s 'root rootc) 0,
         (g2s 'root == rootc ? (pin g2s 'l ((s . g2st s (peep rootc 'src ())) . g2s 'l), pin g2s 'o (peep rootc 'orig ())) 0),
         e)))

(: lg (cite 'guts) lo (lg 'ev-lower) er (lg 'ev-run) nifop (lg 'nifop) cgv (lg 'gv) dsug (lg 'dsug) bless? (lg 'bodyless?)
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
   ; a binder is its mint in a and stands for one name of b, spelled as the binder is or a mint.
   ; the named exceptions are counted: a constant quoted on one side, an app one side folded, a
   ; walker over jot core has as its twin, a let's lambdas core moved up, an else the text spells () and core's print leaves out, a binder the surface spells fresh (respelt)
   ; or csnames does (kept), and a mark core does not carry
   none (mint 0)
   ; the form's binder spellings, csnames's; the surface at hand stashed; its binders by mint
   N {'f id 'st 0 'b {}}
   (bof x) (mint? x ? (peep (N 'b) x ()) ())
   C {}                                       ; one attempt's exceptions, kept when it matches
   see (getenv "G2SEE" @ v (string? v && 0 < #v ? v 0))     ; a class to show, a few of its pairs
   (exc k a b) (see && show k = see ? (pin C 'see (a . b)) 0, pin C k (peep C k 0 + 1))
   (sp i) (: p (assoc i (g2s 'o)) (two? p ? (sp >p) i))
   ; a head's value: a global by name, or the value a macro spliced; none for a local or a form
   (hv h) (? (mint? h || two? h) none (nom? h) (cgv h none) h)
   (app? x) (two? x && !(q? x) && <x != '? && <x != ': && <x != '\ && <x != ti && <x != ta && hv <x !== none)
   (kon? x) (atom? x ? (x == () || !(nom? x || mint? x)) (q? x))
   ; k is the fold of x: a pure global over constants, whose answer k is
   (kv k) (q? k ? <>k k)
   (fold? k x) (: v (hv <x)
     (pureset v && all kon? >x && trap (_ \ foldl (f \ y \ f (kv y)) v >x = kv k) 0 (_ \ _ \ 0)))
   (fd a b M) (?
     (a == ti || a == ta) (a == b ? () (a . b))
     (mint? a) (: m (peep M a none)
       (? (m !== none) (m == b ? () (a . b))
          !(nom? b || mint? b) (a . b)
          (b == ()) (a . b)
          (bof a != () && cbkind (bof a) != 'cell && !(mint? b) && sp b != cbname (bof a)) (a . b)
          (bof a != () && cbkind (bof a) != 'cell && mint? (N 'f (bof a)) != mint? b) (exc (mint? b ? 'respelt 'kept) a b, pin M a b, ())
          (pin M a b, ())))
     (q? a && !(two? b) && <>a = b) (exc 'quote a b, ())
     (q? b && !(two? a) && <>b = a) (exc 'quote a b, ())
     (kon? a && app? b) (fold? a b ? (exc 'fold a b, ()) (a . b))
     (kon? b && app? a) (fold? b a ? (exc 'fold-back a b, ()) (a . b))
     ; a cell's quoted name: the surface's a fresh one, its old spelling the binder's or lost
     (q? a && q? b && mint? <>b && <>a !== <>b && (nom? <>a || mint? <>a)) (exc (sp <>b = <>a ? 'requote 'requote-lost) a b, ())
     (atom? a || q? a) (a = b ? () (a . b))
     ; a jot walker: core calls its twin, a stashed text still the walker over jot
     (N 'st && two? b && atom? <a && kind <a == 'lambda && app? b && nom? <b && hv <b !== <a) (exc 'twin a b, ())
     (two? b && <b == ti && <a != ti) (? !(app? a) (a . b)
                                         (nifop (hv <a) == <>b) (exc 'iop a b, fdl >a >>b M)
                                         (#>a = #>>b) (exc 'iop-other a b, fdl >a >>b M)
                                         (a . b))
     (two? b && <b == ta && <a != ta) (exc 'apx a b, fdl a >>b M)
     (<a == '? && <b == '? && #a = 3 && #b = 4 && b 3 == ()) (exc 'else-nil a b, fdl a (init b) M)
     ; a let as written, where core has moved its once-bound lambdas up: the text's rows moved so
     (N 'st && <a == ': && <b == ': && #a = #b) (: h (hrun >a) r (hmove h >b)
       (r == >b ? (fdl a b M) (exc 'hoist a b, fdl >a r M)))
     (fdl a b M))
   ; core's leading rows that bind a lambda once, by spelling; the text's rows with those first
   (hrun l) (? (atom? l || atom? >l) ()
               (bof <l != () && cbkind (bof <l) == 'fn) (cbname (bof <l) . hrun >>l)
               ())
   (hrow n l) (? (atom? l || atom? >l) () (sp <l == n) [<l <>l] (hrow n >>l))
   (hrest h l) (? (atom? l || atom? >l) l (elem (sp <l) h) (hrest h >>l) (<l . <>l . hrest h >>l))
   (hmove h l) (: m (catmap (n \ hrow n l) h) (#m = 2 * #h ? (m + hrest h l) l))
   (fdl a b M) (? (atom? a) (a = b ? () (a . b))
                  (atom? b) (a . b)
                  (: d (fd <a <b M) (d != () ? d (fdl >a >b M))))
   ; --- core's sites, each the tail a surface must end in
   (evens l) (? (atom? l) () (atom? >l) () (<l . evens >>l))
   ; t the plain print, a stashed surface's; m the marked one, a walked surface's
   (site k t m) (: u >(nz ('\ . t)) w >(nz ('\ . m)) {'k k 't u 'z (csize u) 'm w 'zm (csize w) 'hit 0})
   ; ul: under a let, where boxfix has reached a lambda's text
   (sites y a ul) (y @
     ['app h as] (foldl (b \ e \ sites e b ul) (sites h a ul) as)
     ['prim _ as] (foldl (b \ e \ sites e b ul) a as)
     ['iop _ h as] (foldl (b \ e \ sites e b ul) a as)
     ['apx _ h as] (foldl (b \ e \ sites e b ul) (sites h a ul) as)
     ['if t x e] (sites e (sites x (sites t a ul) ul) ul)
     ['lam ps _ b] (sites b (site 'lam >(csurf (ul ? 0 2) cbm y) >(csurf 1 cbm y) . a) ul)
     ['let rows b _] (: l (cslet 1 cbm rows b)
                        ; a cell's thunk of its outer binding is a lambda ev compiles
                        th (catmap (c \ (cbout c @ () () o [(site 'thunk [(mint 0) (csurf 0 cbm o)] [(mint 0) (csurf 1 cbm o)])])) (cscells rows))
                        (sites b (foldl (c \ r \ sites <>r c 1) (th + (: bt (rev (evens l) + [(last l)]) (site 'let bt bt . a))) rows) 1))
     a)
   ; G2VERDICT: the glaze's own alets, and the op words a frame's names mask, asked of core's
   ; print, as csnames spells it (kept) and every binder its mint (mints), and of the surface; a site's answers tallied by what it carries
   vd (getenv "G2VERDICT" @ v (string? v && 0 < #v))
   ga (vd ? (cite 'glaze 'alets) 0) gn (vd ? (cite 'glaze 'aopnames) ())
   (spell x) (? (two? x) (spell <x . spell >x) (bof x != ()) (N 'f (bof x)) x)
   (shd ps l) (: env (ps + (l == 'bad ? () l)) (filter (n \ elem n env) gn))
   (verdict s) (: c0 (s (N 'st ? 't 'm)) (verd "kept" (spell c0), verd "mints" (blank c0)))
   (blank x) (? (two? x) (blank <x . blank >x) (bof x != () && cbname (bof x) == '_) '_ x)
   (verd w c) (: v (N 'v)
     la (ga (last c) ()) lb (ga (last v) ())
     av (? (la == 'bad && lb == 'bad) 'same (la == 'bad) 'core-bad (lb == 'bad) 'surf-bad (#la = #lb) 'same 'slots)
     sv (shd (init c) la = shd (init v) lb ? 'same 'mask)
     cl (? (peep C 'twin 0 > 0) 'twin (peep C 'respelt 0 + peep C 'requote 0 + peep C 'requote-lost 0 > 0) 'respelt 'exact)
     (add (w + " " + show cl + " lets " + show av + " ops " + show sv) 1))
   (hit s) (: w (peep C 'see 0) _ (pin C 'see 0) _ (vd ? (verdict s) 0)
              _ (two? w && peep T 'seen 0 < 10 ? (add 'seen 1, say err ("G2 see " + show (s 'k) + "\n  core    " + cut (show <w) + "\n  surface " + cut (show >w) + "\n  in core    " + cut (show (s (N 'st ? 't 'm))) + "\n  in surface " + cut (show (N 'v)) + "\n")) 0)
              (pin s 'hit 1, each (keys C) (c \ (c != 'see && C c > 0 ? (add (N 'st ? (show c + "/plain") c) (C c)) 0)), 1))
   shown {'n 0}
   cap0 (getenv "G2SHOW" @ v (string? v && 0 < #v ? (read v) 12))
   (csize e) (two? e ? (1 + csize <e + csize >e) 0)
   ; a surface no site prints: the site nearest it by its params' spellings, then by size
   (miss st u n ix) (shown 'n >= cap0 ? 0 (:
     _ (pin shown 'n (shown 'n + 1))
     (pn x) (? (bof x != ()) (cbname (bof x)) (nom? x || mint? x) (sp x) x)
     (pen s k) ((map pn (init (s 't)) = map pn (init (drop (n - k) u)) ? 0 1000000) + (st ? (s 'k == 'let ? 500000 0) (s 'k == 'let ? 0 500000)))
     cands (catmap (k \ map (s \ (pen s k + abs (csize (s 't) - csize (drop (n - k) u)) . s)) (peep ix k ())) (map (+ 1) ^n))
     best (foldl (a \ p \ (a == () || <p < <a ? p a)) () cands)
     (best == () ? (say err ("G2 surf: no site for " + cut (show u) + "\n"))
        (: bt (>best 't) d (fdl bt (drop (n - #bt) u) {})
           (say err ("G2 surf: a " + (st ? "lambda" "let body") + " is no print of core's; nearest a " + show (>best 'k)
                     + "\n  surface " + cut (show (drop (n - #bt) u)) + "\n  core    " + cut (show bt)
                     + "\n  apart at core " + cut (show <d) + "\n        surface " + cut (show >d) + "\n"))))))
   (one f) (:
     l (lo f)
     _ (pin csrc 'on 1) _ (pin csrc 'l ()) _ (pin csrc 'b ()) _ (pin g2s 'l ()) _ (pin g2s 'o ())
     c (cres l)
     _ (pin N 'b (foldl (t \ b \ pin t (cbm b) b) {} (csrc 'b)))
     _ (pin N 'f (csnames 0 c))
     ss (sites c () 0)
     ix (foldl (t \ s \ (: k #(s 't) (pin t k (s . peep t k ())))) {} ss)   ; a site's two prints are one length
     v (er l)
     _ (ss == () ? (pin g2s 'l ()) 0)
     _ (each (g2s 'l) (sr \ (: u >(nz <sr) st >sr n #u
          (pair s v) (each (keys C) (c \ pin C c 0), pin C 'see 0, pin N 'v v, fdl (s (st ? 't 'm)) v {} == () ? (hit s) 0)
          zk (st ? 'z 'zm)
          _ (pin N 'st st)
          ; the same size first: the exceptions that change a size are few
          (try k) (? (k > n) 0
                     (: v (drop (n - k) u) z (csize v) cs (peep ix k ())
                        (any (s \ (s zk = z ? (pair s v) 0)) cs || any (s \ (s zk = z ? 0 (pair s v))) cs)) 1
                     (try (k + 1)))
          (? (try 1) (add (st ? 'lam 'body) 1) (add 'diff 1, miss st u n ix)))))
     _ (each ss (s \ (s 'hit ? 0 (add (s 'k @ 'lam 'core-lam 'let 'core-let 'core-thunk) 1))))
     v)
   (tell p) (say err ("G2 surf " + show (map (k \ [k (peep T k 0)]) '(lam body diff core-lam core-let core-thunk))
                       + " apart by " + show (map (k \ [k (T k)]) (sort (filter (k \ !(elem k '(lam body diff core-lam core-let core-thunk seen))) (keys T))))
                       + " before " + p + "\n"))
   (each (words (getenv "G2FILES")) (p \ (tell p, each (reads (fget p)) one))))
