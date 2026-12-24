; prel.l's sections laid by uu2src from the decisions test/uu*.l prove: boxset and hoist from
; test/uubox.l, the monadic factoring from test/uumono.l, @'s decision dag from test/uupat.l.
; it runs after test/00-init.l test/uu.l and those files; `make boxgen` writes prel.l's
; blocks, and test_uuproof's test/proof/uu/gen.l holds prel.l to them
; a section: [the prefix its names wear, its roots, the file that proves it]
(: boxgen-bx ["bxg-" '(bxsetf bxhoistf) "test/uubox.l"]
   boxgen-mf ["mfg-" '(mfac) "test/uumono.l"]
   boxgen-pd ["pdg-" '(pdtree pdex) "test/uupat.l"]
   boxgen-sections [boxgen-bx boxgen-mf boxgen-pd]
   (boxgen-nom s n) (nom (s 0 + show n))
   ; uu's list words are love's own once laid
   (bg-ul v) (v @ ('in 'lcons _ x t) (x . bg-ul t) ())
   (bg-lu A l) (foldr (x \ t \ ['in 'lcons A x t]) ['in 'lnil A] l)
   _ (bridge 'lfoldl (A \ B \ f \ z \ l \ foldl (a \ x \ f a x) z (bg-ul l)))
   _ (bridge 'lmap (A \ B \ f \ l \ bg-lu B (map f (bg-ul l))))
   _ (bridge 'lfilter (A \ p \ l \ bg-lu A (filter (x \ p x == 'true) (bg-ul l))))
   _ (bridge 'lany (A \ p \ l \ (any (x \ p x == 'true) (bg-ul l) ? 'true 'false)))
   _ (bridge 'lreverse (A \ l \ bg-lu A (rev (bg-ul l))))
   _ (bridge 'lcat (A \ l \ m \ bg-lu A (bg-ul l + bg-ul m)))
   _ (bridge 'lall (A \ p \ l \ (all (x \ p x == 'true) (bg-ul l) ? 'true 'false)))
   _ (bridge 'lnull (A \ l \ (atom? (bg-ul l) ? 'true 'false)))
   ; the laid source of each bridged name; gen.l checks each against the kernel
   boxgen-src {'add '(\ n m (+ n m)) 'niszero '(\ m (? (== m 0) 1 0)) 'npred '(\ m (? (== m 0) 0 (- m 1)))
               'nateqb '(\ n m (== n m)) 'natgtb '(\ n m (> n m)) 'list '(\ A (. 'ty (. 'list ())))
               'lfoldl '(\ A B f z l (foldl f z l)) 'lmap '(\ A B f l (map f l)) 'lfilter '(\ A p l (filter p l))
               'lany '(\ A p l (any p l)) 'lreverse '(\ A l (rev l)) 'lcat '(\ A l m (+ l m))
               'lall '(\ A p l (all p l)) 'lnull '(\ A l (atom? l))
               'tnew '(\ A (tablet 0)) 'tpin '(\ A t k v (pin t k v)) 'tpeep '(\ A t k d (peep t k d))}
   ; dead places out: a parameter no live use reads leaves the row and every call, then eta
   ; aliases and unreached rows go. a row named as a value, or called short, keeps those places
   (boxgen-erase rows roots)
     (: lam <(rows 0 1)
        (quo? e) (two? e && <e == lam && #e == 2)
        R (foldl (t \ r \ pin t (r 0) (r 1)) (tablet 0) rows)
        (row? s) (nom? s && R s != ())
        (pars f) (: x (R f) (take (#x - 2) >x))
        L (tablet 0) C (tablet 0)
        (live f i) (peep (peep L f (tablet 0)) i 0)
        (mark f i) (live f i ? 0 (pin L f (pin (peep L f (tablet 0)) i 1), pin C 0 1))
        (ix x l i) (atom? l ? -1 (<l == x ? i (ix x >l (i + 1))))
        (pre e) (? (nom? e) (row? e ? (each (jot #(pars e)) (i \ mark e i)) 0)
                   (atom? e || quo? e) 0
                   (row? <e) (: n #(pars <e) (each (jot n) (i \ (i >= #>e || i == n - 1 ? (mark <e i) 0))), each >e pre)
                   (each e pre))
        (walk f ps e) (? (nom? e) (: i (ix e ps 0) (i >= 0 ? (mark f i) 0))
                         (atom? e || quo? e) 0
                         (row? <e) (: g <e (go a j) (two? a ? ((j >= #(pars g) || live g j ? (walk f ps <a) 0), go >a (j + 1)) 0) (go >e 0))
                         (each e (x \ walk f ps x)))
        (fix _) (pin C 0 0, each rows (r \ walk (r 0) (pars (r 0)) (last (r 1))), (C 0 ? (fix 0) 0))
        (keep g a i) (atom? a ? () (i >= #(pars g) || live g i ? (<a . keep g >a (i + 1)) (keep g >a (i + 1))))
        (rw e) (? (atom? e || quo? e) e (row? <e) (<e . map rw (keep <e >e 0)) (map rw e))
        (nrow r) [(r 0) (lam . keep (r 0) (pars (r 0)) 0 + [(rw (last (r 1)))])]
        ; names a laid form binds, which no alias may take
        (bnd e acc) (? (atom? e || quo? e) acc
                       (<e == lam) (foldl (a \ x \ bnd x a) (take (#e - 2) >e + acc) e)
                       (<e == ':) (: (go l a) (atom? l || atom? >l ? a (go >>l (<l @ (h . ps) (h . (ps + a)) h (h . a))))
                                  (foldl (a \ x \ bnd x a) (go >e acc) e))
                       (foldl (a \ x \ bnd x a) acc e))
        B (foldl (a \ r \ bnd (r 1) a) () rows)
        (op? s) (: c ((show s) 0) !((c >= 97 && c <= 122) || (c >= 65 && c <= 90)))
        ; a row that hands its places on in order: another row, or a love word that is not a form
        (alias r) (: x (r 1) ps (take (#x - 2) >x) b (last x) h (two? b ? <b ())
                    (!(memq (r 0) roots) && ps && nom? h && h != r 0 && >b = ps
                     && (row? h || !(memq h '(? : \ @)) && !(memq h B)) ? h ()))
        (res A s) (A s @ () s t (res A t))
        (val A s) (: h (res A s) (row? h || !(op? h) ? h [h]))
        ; a row that hands its places on to a form is the form where it is called in full
        (form r) (: x (N1 r) ps (take (#x - 2) >x) b (last x)
                   (ps && two? b && memq <b '(? : \ @) && >b = ps ? [<b #ps] ()))
        (sub A e) (? (nom? e) (val A e) (atom? e || quo? e) e
                     (nom? <e) (: g (res A <e) f (row? g ? (form g) ())
                                (f && #>e == f 1 ? (f 0 . map (x \ sub A x) >e) (g . map (x \ sub A x) >e)))
                     (map (x \ sub A x) e))
        (refs e acc) (? (nom? e) (row? e && !(memq e acc) ? (reach e acc) acc) (atom? e || quo? e) acc (foldl (a \ x \ refs x a) acc e))
        (reach s acc) (refs (R s) (s . acc))
        _ (each rows (r \ pre (last (r 1)))) _ (fix 0)
        n1 (map nrow rows)
        N1 (foldl (t \ r \ pin t (r 0) (r 1)) (tablet 0) n1)
        A (foldl (t \ r \ (alias r @ () t h (pin t (r 0) h))) (tablet 0) n1)
        n2 (map (r \ [(r 0) (sub A (r 1))]) (filter (r \ A (r 0) == ()) n1))
        _ (each n2 (r \ pin R (r 0) (r 1)))
        rc (foldl (a \ s \ reach s a) () roots)
        ; a lambda that hands its places on to a word is the word, or its partial on plain names
        (etar ps b) (: h (two? b ? <b ()) k (#b - 1 - #ps)
                      (nom? h && !(memq h '(? : \ @)) && !(memq h ps) && k >= 0 && drop k >b = ps
                       && all (x \ charm? x || (nom? x && !(memq x ps))) (take k >b)
                       ? (k == 0 ? (row? h || !(op? h) ? h [h]) (h . take k >b)) ()))
        (eta e) (? (atom? e || quo? e) e
                   (<e == lam && #e >= 3) (: ps (take (#e - 2) >e) b (eta (last e)) r (etar ps b) (r == () ? (lam . ps + [b]) r))
                   (map eta e))
        (body r) (: x (r 1) [(r 0) (lam . take (#x - 2) >x + [(eta (last x))])])
      (map body (filter (r \ memq (r 0) rc) n2)))
   ; uu's tpin is a new tablet, love's pin changes the old one: they agree only where nothing
   ; reads the old one again. so a fresh tablet only seeds a foldl whose step is a lambda, and
   ; that step's tablet meets pin last, peep before, or comes back as it is
   (boxgen-tabok s rows)
     (: tn (boxgen-nom s 'tnew)
        (bad r) (scare 'boxgen-tablet r)
        (has t e) (? (two? e) (<e != 'quote && (has t <e || has t >e)) (e == t))
        (arms l) (atom? l ? () (atom? >l ? [<l] (<>l . arms >>l)))
        (lets l) (atom? >l ? [[<l 1]] ([<>l 0] . lets >>l))
        (names l) (atom? >l ? () (<l . names >>l))
        (use t e tl) (? (e == t) (tl || bad e)
                        (atom? e || <e == 'quote) 1
                        (<e == 'pin && #e == 4 && e 1 == t) (tl && use t (e 2) 0 && use t (e 3) 0 || bad e)
                        (<e == 'peep && #e == 4 && e 1 == t) (use t (e 2) 0 && use t (e 3) 0)
                        (<e == '?) (use t (e 1) 0 && all (a \ use t a tl) (arms >>e))
                        (<e == ':) (!(any (has t) (names >e)) && all (p \ use t (p 0) (p 1 && tl)) (lets >e) || bad e)
                        (<e == '\) (!(has t e) || bad e)
                        (chk e && all (a \ use t a 0) e))
        (chk e) (? (atom? e || <e == 'quote) 1
                   (<e == 'foldl && #e == 4 && two? (e 2) && <(e 2) == tn) (: s (e 1)
                     (two? s && <s == '\ && #s == 4 ? (use (s 1) (s 3) 1 && chk (e 3)) (bad e)))
                   (<e == 'pin || <e == tn || <e == 'tablet) (bad e)
                   (all chk e))
      (each rows (r \ (r 0 == tn || chk (r 1) || bad r))))
   (boxgen s) (: ds ((uu 'uu2src) (boxgen-nom s) 20 (s 1))
                 rows (map (d \ [(boxgen-nom s (d 0)) (d 1 == () ? (boxgen-src (d 0)) (d 1))]) ds)
                 _ (each rows (r \ (r 1 == () ? (scare 'boxgen-nosrc (r 0)) 0)))
                 er (boxgen-erase rows (map (boxgen-nom s) (s 1)))
                 _ (boxgen-tabok s er)
               er)
   (boxgen-lines rows) (map (r \ "   " + show (r 0) + " " + show (r 1)) rows)
   (boxgen-mark s) ("   ; generated by uu2src from " + s 2 + ": do not edit")
   boxgen-end "   ; end of the generated rows"
   ; prel.l's lines as [before block after], the block between s's mark and the next end
   (boxgen-cut s ls) (: (rows l a) (? (atom? l) (scare 'boxgen-noend (s 2)) (<l = boxgen-end) [(rev a) l] (rows >l (<l . a)))
                        (go b l) (? (atom? l) (scare 'boxgen-nomark (s 2))
                                    (<l = boxgen-mark s) (: r (rows >l ()) [(rev (<l . b)) (r 0) (r 1)])
                                    (go (<l . b) >l))
                      (go () ls))
   (boxgen-write p) (: ls (foldl (ls \ s \ (: c (boxgen-cut s ls) (c 0 + boxgen-lines (boxgen s) + c 2)))
                                 (lines (slurp (open p "r"))) boxgen-sections)
                       q (open p "w")
                     (say q (unlines ls), close q)))
