; test/uuearly.l -- the early-read rule of a `:` as uu terms: is v read under no lambda at or
; before its own first row (ev.l's bearly, glaze.l's searly), or read at all there, a closure's
; read too (oearly, soearly). a form is a cons tree, a symbol a nat: 0 is `\`, 1 is `:`.
; test/host/uuearly.l holds the laid rule to both copies, read out of their source
(test
 (defind sx () () (sxnil () sx) (sxnum () sx) (sxsym (n nat) sx) (sxcons (a sx d sx) sx))
 (defn sxif (pi c bool x bool y bool bool) (lam c x y (bool_rect (lam q bool) x y c)))
 (defn sxat (pi l (list bool) k nat bool)
   (lam l k (lrec bool (lam q (pi k nat bool)) (lam k false) (lam x t ih (lam k (nat_rect (lam q bool) x (lam j r (ih j)) k))) l k)))
 ; every question about v and a form, its answers listed by mode, each from its parts' lists:
 ;  0 bare: read under no lambda; a `:` binding v reads it only up to its first row
 ;  1 a list's elements, any bare        2 rows: bare before v's first row
 ;  3 4 5 6 after a row's name: plain and not v, plain and v, a define's and not v, a define's and v
 ;  7 rows: v among the names            8 after a row's name, the same
 ;  9 occurs at all                      10 rows: occurs before v's first row
 ;  11 12 after a row's name: not v, v   13 the leftmost atom is v
 ;  14 a cons                            15 16 the symbol `\`, the symbol `:`
 (defn sxans (pi v nat e sx (list bool))
   (lam v e (sx_rect (lam q (list bool))
     (lnil bool)
     (lnil bool)
     (lam n
       (lcons bool (nateqb v n)
       (lcons bool false
       (lcons bool false
       (lcons bool false
       (lcons bool false
       (lcons bool false
       (lcons bool false
       (lcons bool false
       (lcons bool false
       (lcons bool (nateqb v n)
       (lcons bool false
       (lcons bool false
       (lcons bool false
       (lcons bool (nateqb v n)
       (lcons bool false
       (lcons bool (nateqb n 0)
       (lcons bool (nateqb n 1) (lnil bool)))))))))))))))))))
     (lam a A d D
       (lcons bool (sxif (sxat A 15) false (sxif (sxat A 16) (sxif (sxat D 7) (sxat D 2) (sxat D 1)) (orb (sxat A 0) (sxat D 1))))
       (lcons bool (orb (sxat A 0) (sxat D 1))
       (lcons bool (sxif (sxat A 14) (sxif (sxat A 13) false (sxat D 5)) (sxif (sxat A 13) (sxat D 4) (sxat D 3)))
       (lcons bool (orb (sxat A 0) (sxat D 2))
       (lcons bool (sxat A 0)
       (lcons bool (sxat D 2)
       (lcons bool false
       (lcons bool (andb (sxat D 14) (orb (sxat A 13) (sxat D 8)))
       (lcons bool (sxat D 7)
       (lcons bool (orb (sxat A 9) (sxat D 9))
       (lcons bool (sxif (sxat A 13) (sxat D 12) (sxat D 11))
       (lcons bool (orb (sxat A 9) (sxat D 10))
       (lcons bool (sxat A 9)
       (lcons bool (sxat A 13)
       (lcons bool true
       (lcons bool false
       (lcons bool false (lnil bool)))))))))))))))))))
     e)))
 (defn sxq (pi v nat e sx m nat bool) (lam v e m (sxat (sxans v e) m)))
 (defn sxbare (pi v nat e sx bool) (lam v e (sxq v e 0)))
 (defn sxearly (pi v nat rows sx bool) (lam v rows (sxq v rows 2)))
 (defn sxoearly (pi v nat rows sx bool) (lam v rows (sxq v rows 10))))

; --- forms to and from love ---
(: er-uu (cite 'uu) er-lof (er-uu 'lof)
   er-syms '(\ : _ a b c f g)
   (er-num s) (: (go l i) (? (atom? l) (scare 'er-sym s) (<l == s) i (go >l (i + 1))) (go er-syms 0))
   ; a form as the laid value, and as kernel syntax
   (er-val e) (? (two? e) ['in 'sxcons (er-val <e) (er-val >e)] (e == ()) ['in 'sxnil]
                 (nom? e) ['in 'sxsym (er-num e)] ['in 'sxnum])
   (er-term e) (? (two? e) ['sxcons (er-term <e) (er-term >e)] (e == ()) 'sxnil (nom? e) ['sxsym (er-num e)] 'sxnum)
   er-q (er-lof 'sxq) er-a (er-lof 'sxans)
   (er-laid v e m) (er-q (er-num v) (er-val e) m == 'true)
   ; every mode's answer at once, as love truths
   (er-all v e) ((: (go l) (l @ ('in 'lcons _ x t) ((x == 'true) . go t) ())) (er-a (er-num v) (er-val e)))
   (er-kernel v e m) (vof 0 ['sxq (er-num v) (er-term e) m] == 'true)
   ; the laid rule on a v and a `:` form: [bare (bearly v >e) (oearly v >e)]
   (er-ask v e) [(er-laid v e 0) (er-laid v >e 2) (er-laid v >e 10)])

(test
 ; a read under a lambda is not bare; a `:` reading v before its row is early
 (er-laid 'a '(f a) 0)
 !(er-laid 'a '(\ a (f a)) 0)
 ([1 1 1] = er-ask 'a '(: b a a 1 b))
 ([0 0 0] = er-ask 'a '(: a 1 b a b))
 ([0 0 1] = er-ask 'a '(: b (\ c a) a 1 b))
 ; a define row is a lambda: its own reads are never bare, and it ends the walk at its name
 ([0 0 1] = er-ask 'a '(: (b c) a a 1 b))
 ([0 0 0] = er-ask 'a '(: (a c) 1 b a b))
 ; a `:` not binding v: every part, rows and body alike
 ([1 0 0] = er-ask 'a '(: b 1 (f a)))
 ; the laid rule is the kernel's
 (all (e \ all (m \ er-laid 'a e m = er-kernel 'a e m) [0 2 9 10]) ['(: b a a 1 b) '(: (b c) a a 1 b) '(\ a a)]))

; --- ev.l's and glaze.l's own rows, read out of their source, against the laid rule ---
; a seeded generator, so a failure replays; called by test/host/uuearly.l, where the source is
(: (er-gen seed n)
   (: (nx x) ((x * 1103515245 + 12345) % 2147483648)
      (r x k) ((x // 65536) % k)
      (sym x) ('(_ a b c f g) (r x 6))
      (forms x d m a) (m == 0 ? [x (rev a)] (form x d @ [y f] (forms y d (m - 1) (f . a))))
      (rowsg x d m a) (m == 0 ? [x a]
                       (: y (nx x) z (nx y) h (r y 3 == 0 ? [(sym y) (sym z)] (sym y))
                        (form z d @ [w f] (rowsg w d (m - 1) (a + [h f])))))
      (letf x d) (rowsg x d (1 + r x 3) () @ [w rs] (form w d @ [u b] [u (': . rs + [b])]))
      (form x d) (: y (nx x) k (d == 0 ? (r y 3) (r y 7)) z (nx y)
                  (? (k < 2) [y (sym z)]
                     (k == 2) [y 7]
                     (k == 3) (form z (d - 1) @ [w b] [w ['\ (sym y) b]])
                     (k == 4) (letf z (d - 1))
                     (forms z (d - 1) (1 + r z 3) ())))
      (gen x m a) (m == 0 ? a (: y (nx x) (letf y 3 @ [w f] (gen w (m - 1) (f . a)))))
    (gen seed n ()))
   ; every row of every `:` in a form, as [head body]
   (er-rows f) (? (atom? f) ()
                  (<f == ': || <f == ':-)
                  (: bs (<f == ':- ? >>f >f) (prs bs) (atom? bs || atom? >bs ? () ([<bs <>bs] . prs >>bs))
                   (prs bs + catmap er-rows >f))
                  (catmap er-rows f))
   ; the rows defining nms, each found once, closed into a list of the answers
   (er-fns fs nms ans) (: all (catmap er-rows fs)
                          (one n) (filter (r \ two? <r && <<r == n) all @ [r] r (scare 'er-row n))
                        (ev (': . catmap one nms + [('list . ans)])))
   (er-diff n)
   (: (src f) (reads (open f "r"))
      E (er-fns (src "src/love/boot/ev.l" + src "src/love/boot/prel.l")
                         '(bare bearly oearly colnms occn dsug) '(bare bearly oearly))
      G (er-fns (src "src/love/boot/glaze.l")
                            '(sbare searly soearly slrows dkname occurs?) '(sbare searly soearly slrows))
      (b x) (? x 1 0)
      (agree v e) (: a (er-all v e) d (er-all v >e) m [(a 0) (d 2) (d 10)]
                    (m = [(b (E 0 v e)) (b (E 1 v >e)) (b (E 2 v >e))]
                     && m = [(b (G 0 v e)) (b (G 1 v (G 3 >e))) (b (G 2 v (G 3 >e)))]))
      ls (er-gen 11 n)
      bad (filter (e \ !(all (v \ agree v e) '(a b c f))) ls)
      early (filter (e \ er-laid 'a >e 2) ls)
     ['uuearly #ls #bad (#early > n // 20 ? 'early 'few)]))
