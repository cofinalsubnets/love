; test/uuearly.l -- the early-read rule of a `:` as uu terms: is v read under no lambda at or
; before its own first row (ev.l's bearly, glaze.l's searly), or read at all there, a closure's
; read too (oearly, soearly); and boxset's near between them. a form is a cons tree, a symbol a
; nat: 0 is `\`, 1 is `:`. test/host/uuearly.l holds the laid rule to both copies, read out of
; their source, and near to test/uubox.l's on prel.l's breads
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
 ;  17 rows: v's first row is a lambda's   18 rows: v occurs in a value row at or before its first
 ;  19 a lambda: `\` with a param          20 a cons whose rest is a cons
 ;  21 22 after a row's name, for 17: not v, a plain v's    23 24 25 for 18: a define's and not v,
 ;  plain and v, plain and not v
 (defn sxleaf (pi v nat n nat (list bool)) (lam v n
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
   (lcons bool (nateqb n 1)
   (lcons bool false
   (lcons bool false
   (lcons bool false
   (lcons bool false
   (lcons bool false
   (lcons bool false
   (lcons bool false
   (lcons bool false
   (lcons bool false (lnil bool)))))))))))))))))))))))))))))
 (defn sxnode (pi A (list bool) D (list bool) (list bool)) (lam A D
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
   (lcons bool false
   (lcons bool (sxif (sxat A 14) (sxif (sxat A 13) true (sxat D 21)) (sxif (sxat A 13) (sxat D 22) (sxat D 21)))
   (lcons bool (sxif (sxat A 14) (sxif (sxat A 13) false (sxat D 23)) (sxif (sxat A 13) (sxat D 24) (sxat D 25)))
   (lcons bool (andb (sxat A 15) (sxat D 20))
   (lcons bool (sxat D 14)
   (lcons bool (sxat D 17)
   (lcons bool (sxat A 19)
   (lcons bool (sxat D 18)
   (lcons bool (andb (negb (sxat A 19)) (sxat A 9))
   (lcons bool (orb (andb (negb (sxat A 19)) (sxat A 9)) (sxat D 18)) (lnil bool)))))))))))))))))))))))))))))
 (defn sxans (pi v nat e sx (list bool))
   (lam v e (sx_rect (lam q (list bool))
     (lnil bool)
     (lnil bool)
     (lam n (sxleaf v n))
     (lam a A d D (sxnode A D))
     e)))
 (defn sxq (pi v nat e sx m nat bool) (lam v e m (sxat (sxans v e) m)))
 (defn sxbare (pi v nat e sx bool) (lam v e (sxq v e 0)))
 (defn sxearly (pi v nat rows sx bool) (lam v rows (sxq v rows 2)))
 (defn sxoearly (pi v nat rows sx bool) (lam v rows (sxq v rows 10)))
 (defn sxocc (pi v nat e sx bool) (lam v e (sxq v e 9)))
 ; v has a row; near: boxset's test, a read at or before v's first row, for a lambda name in a value row
 (defn sxbound (pi v nat rows sx bool) (lam v rows (sxq v rows 7)))
 (defn sxnear (pi v nat rows sx bool)
   (lam v rows (andb (sxq v rows 7) (sxif (sxq v rows 17) (sxq v rows 18) (sxq v rows 10))))))

; --- how the rules relate: a bare read is an occurrence, an early one is near, and a near one an
; early occurrence. one induction carries every mode's implication its parent needs ---
(test
 (elq orbtr (pi b bool c bool h (paths bool c true) (paths bool (orb b c) true))
   (lam b c (ifb b (lam e h rfl) (lam e h h))))
 (elq orbim (pi a bool b bool c bool d bool f (pi h (paths bool a true) (paths bool c true))
               g (pi h (paths bool b true) (paths bool d true)) h (paths bool (orb a b) true) (paths bool (orb c d) true))
   (lam a b c d f g (ifb a (lam e h (orbtl c d (f e))) (lam e h (orbtr c d (g h))))))
 (elq andbtt (pi a bool b bool ha (paths bool a true) hb (paths bool b true) (paths bool (andb a b) true))
   (lam a b (ifb a (lam e ha hb hb) (lam e ha hb (absurd (nopathsfalsetotrue ha))))))
 (elq andbr (pi a bool b bool h (paths bool (andb a b) true) (paths bool b true))
   (lam a b (ifb a (lam e h h) (lam e h (absurd (nopathsfalsetotrue h))))))
 (defn sxim (pi L (list bool) i nat j nat UU)
   (lam L i j (pi h (paths bool (sxat L i) true) (paths bool (sxat L j) true))))
 (defn sxin (pi L (list bool) i nat j nat UU)
   (lam L i j (pi h (paths bool (sxat L i) true) (paths bool (negb (sxat L j)) true))))
 ; 0 9, 1 9, 2 10, 3 11, 4 12, 5 11, 10 9, 11 9, 12 9; a bare read is no lambda's; 2 18, 3 25,
 ; 4 24, 5 23, 18 10, 23 11, 24 12, 25 11
 (defn sxinv (pi L (list bool) UU)
   (lam L
     (total2 p0 (sxim L 0 9) (total2 p1 (sxim L 1 9) (total2 p2 (sxim L 2 10)
     (total2 p3 (sxim L 3 11) (total2 p4 (sxim L 4 12) (total2 p5 (sxim L 5 11)
     (total2 p6 (sxim L 10 9) (total2 p7 (sxim L 11 9) (total2 p8 (sxim L 12 9)
     (total2 p9 (sxin L 0 19) (total2 p10 (sxim L 2 18) (total2 p11 (sxim L 3 25)
     (total2 p12 (sxim L 4 24) (total2 p13 (sxim L 5 23) (total2 p14 (sxim L 18 10)
     (total2 p15 (sxim L 23 11) (total2 p16 (sxim L 24 12) (sxim L 25 11))))))))))))))))))))
 (elq sxinvnil (sxinv (lnil bool))
   (tpair (lam h (absurd (nopathsfalsetotrue h)))
   (tpair (lam h (absurd (nopathsfalsetotrue h)))
   (tpair (lam h (absurd (nopathsfalsetotrue h)))
   (tpair (lam h (absurd (nopathsfalsetotrue h)))
   (tpair (lam h (absurd (nopathsfalsetotrue h)))
   (tpair (lam h (absurd (nopathsfalsetotrue h)))
   (tpair (lam h (absurd (nopathsfalsetotrue h)))
   (tpair (lam h (absurd (nopathsfalsetotrue h)))
   (tpair (lam h (absurd (nopathsfalsetotrue h)))
   (tpair (lam h (absurd (nopathsfalsetotrue h)))
   (tpair (lam h (absurd (nopathsfalsetotrue h)))
   (tpair (lam h (absurd (nopathsfalsetotrue h)))
   (tpair (lam h (absurd (nopathsfalsetotrue h)))
   (tpair (lam h (absurd (nopathsfalsetotrue h)))
   (tpair (lam h (absurd (nopathsfalsetotrue h)))
   (tpair (lam h (absurd (nopathsfalsetotrue h)))
   (tpair (lam h (absurd (nopathsfalsetotrue h)))
   (lam h (absurd (nopathsfalsetotrue h)))))))))))))))))))))
 (elq sxinvleaf (pi v nat n nat (sxinv (sxleaf v n)))
   (lam v n
     (tpair (lam h h)
     (tpair (lam h (absurd (nopathsfalsetotrue h)))
     (tpair (lam h (absurd (nopathsfalsetotrue h)))
     (tpair (lam h (absurd (nopathsfalsetotrue h)))
     (tpair (lam h (absurd (nopathsfalsetotrue h)))
     (tpair (lam h (absurd (nopathsfalsetotrue h)))
     (tpair (lam h (absurd (nopathsfalsetotrue h)))
     (tpair (lam h (absurd (nopathsfalsetotrue h)))
     (tpair (lam h (absurd (nopathsfalsetotrue h)))
     (tpair (lam h rfl)
     (tpair (lam h (absurd (nopathsfalsetotrue h)))
     (tpair (lam h (absurd (nopathsfalsetotrue h)))
     (tpair (lam h (absurd (nopathsfalsetotrue h)))
     (tpair (lam h (absurd (nopathsfalsetotrue h)))
     (tpair (lam h (absurd (nopathsfalsetotrue h)))
     (tpair (lam h (absurd (nopathsfalsetotrue h)))
     (tpair (lam h (absurd (nopathsfalsetotrue h)))
     (lam h (absurd (nopathsfalsetotrue h))))))))))))))))))))))
 (elq sxinvnode (pi A (list bool) D (list bool) ia (sxinv A) id (sxinv D) (sxinv (sxnode A D)))
   (lam A D ia id
     (let Ac0 (pr1 ia)
     (let An0 (pr1 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 ia))))))))))
     (let Dc1 (pr1 (pr2 id))
     (let Dc10 (pr1 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 id)))))))
     (let Dc11 (pr1 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 id))))))))
     (let Dc12 (pr1 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 id)))))))))
     (let Dc2 (pr1 (pr2 (pr2 id)))
     (let Dc3 (pr1 (pr2 (pr2 (pr2 id))))
     (let Dc4 (pr1 (pr2 (pr2 (pr2 (pr2 id)))))
     (let Dc5 (pr1 (pr2 (pr2 (pr2 (pr2 (pr2 id))))))
     (let De18 (pr1 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 id)))))))))))))))
     (let De2 (pr1 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 id)))))))))))
     (let De23 (pr1 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 id))))))))))))))))
     (let De24 (pr1 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 id)))))))))))))))))
     (let De25 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 id)))))))))))))))))
     (let De3 (pr1 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 id))))))))))))
     (let De4 (pr1 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 id)))))))))))))
     (let De5 (pr1 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 id))))))))))))))
     ; 0 9: a `\` reads nothing bare; a `:` reads its rows, binding v or not; else every part
     (tpair (ifb (sxat A 15) (lam e h (absurd (nopathsfalsetotrue h)))
              (lam e (ifb (sxat A 16)
                (lam e2 (ifb (sxat D 7)
                  (lam e3 h (orbtr (sxat A 9) (sxat D 9) (Dc10 (Dc2 h))))
                  (lam e3 h (orbtr (sxat A 9) (sxat D 9) (Dc1 h)))))
                (lam e2 h (orbim (sxat A 0) (sxat D 1) (sxat A 9) (sxat D 9) Ac0 Dc1 h)))))
     (tpair (lam h (orbim (sxat A 0) (sxat D 1) (sxat A 9) (sxat D 9) Ac0 Dc1 h))
     ; 2 10: a row's name says where the walk goes on
     (tpair (ifb (sxat A 14) (lam e (ifb (sxat A 13) (lam e2 h (absurd (nopathsfalsetotrue h))) (lam e2 Dc5)))
              (lam e (ifb (sxat A 13) (lam e2 Dc4) (lam e2 Dc3))))
     (tpair (lam h (orbim (sxat A 0) (sxat D 2) (sxat A 9) (sxat D 10) Ac0 Dc2 h))
     (tpair Ac0
     (tpair (lam h (orbtr (sxat A 9) (sxat D 10) (Dc2 h)))
     (tpair (ifb (sxat A 13) (lam e h (orbtr (sxat A 9) (sxat D 9) (Dc12 h)))
              (lam e h (orbtr (sxat A 9) (sxat D 9) (Dc11 h))))
     (tpair (lam h (orbim (sxat A 9) (sxat D 10) (sxat A 9) (sxat D 9) (lam x x) Dc10 h))
     (tpair (lam h (orbtl (sxat A 9) (sxat D 9) h))
     (tpair (ifb (sxat A 15) (lam e h (absurd (nopathsfalsetotrue h))) (lam e h rfl))
     ; 2 18: a bare read is in a value row
     (tpair (ifb (sxat A 14) (lam e (ifb (sxat A 13) (lam e2 h (absurd (nopathsfalsetotrue h))) (lam e2 De5)))
              (lam e (ifb (sxat A 13) (lam e2 De4) (lam e2 De3))))
     (tpair (lam h (orbim (sxat A 0) (sxat D 2) (andb (negb (sxat A 19)) (sxat A 9)) (sxat D 18)
                     (lam x (andbtt (negb (sxat A 19)) (sxat A 9) (An0 x) (Ac0 x))) De2 h))
     (tpair (lam h (andbtt (negb (sxat A 19)) (sxat A 9) (An0 h) (Ac0 h)))
     (tpair De2
     ; 18 10: a near read is an early occurrence
     (tpair (ifb (sxat A 14) (lam e (ifb (sxat A 13) (lam e2 h (absurd (nopathsfalsetotrue h))) (lam e2 De23)))
              (lam e (ifb (sxat A 13) (lam e2 De24) (lam e2 De25))))
     (tpair (lam h (orbtr (sxat A 9) (sxat D 10) (De18 h)))
     (tpair (lam h (andbr (negb (sxat A 19)) (sxat A 9) h))
     (lam h (orbim (andb (negb (sxat A 19)) (sxat A 9)) (sxat D 18) (sxat A 9) (sxat D 10)
              (andbr (negb (sxat A 19)) (sxat A 9)) De18 h)))))))))))))))))))))))))))))))))))))))
 ; plain terms: defq checks them without the elaborator, which costs ten times as much here
 (defq sxinvall (pi v nat e sx (sxinv (sxans v e)))
   (lam v e (sx_rect (lam q (sxinv (sxans v q))) sxinvnil sxinvnil (lam n (sxinvleaf v n))
     (lam a ia d id (sxinvnode (sxans v a) (sxans v d) ia id)) e)))
 (defq sxbareocc (pi v nat e sx h (paths bool (sxbare v e) true) (paths bool (sxocc v e) true))
   (lam v e (pr1 (sxinvall v e))))
 (defq sxearlyoearly (pi v nat rows sx h (paths bool (sxearly v rows) true) (paths bool (sxoearly v rows) true))
   (lam v rows (pr1 (pr2 (pr2 (sxinvall v rows))))))
 (defq sxoearlyocc (pi v nat rows sx h (paths bool (sxoearly v rows) true) (paths bool (sxocc v rows) true))
   (lam v rows (pr1 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (sxinvall v rows))))))))))
 (elq sxifboth (pi c bool x bool y bool z bool f (pi h (paths bool z true) (paths bool x true))
                 g (pi h (paths bool z true) (paths bool y true)) h (paths bool z true) (paths bool (sxif c x y) true))
   (lam c x y z f g h (ifb c (lam e (f h)) (lam e (g h)))))
 (elq sxifjoin (pi c bool x bool y bool z bool f (pi h (paths bool x true) (paths bool z true))
                 g (pi h (paths bool y true) (paths bool z true)) h (paths bool (sxif c x y) true) (paths bool z true))
   (lam c x y z f g (ifb c (lam e h (f h)) (lam e h (g h)))))
 (defq sxearlynear (pi v nat rows sx hb (paths bool (sxbound v rows) true) h (paths bool (sxearly v rows) true)
                    (paths bool (sxnear v rows) true))
   (lam v rows hb h (andbtt (sxq v rows 7) (sxif (sxq v rows 17) (sxq v rows 18) (sxq v rows 10)) hb
     (sxifboth (sxq v rows 17) (sxq v rows 18) (sxq v rows 10) (sxq v rows 2)
       (pr1 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (sxinvall v rows)))))))))))) (pr1 (pr2 (pr2 (sxinvall v rows)))) h))))
 (defq sxnearoearly (pi v nat rows sx h (paths bool (sxnear v rows) true) (paths bool (sxoearly v rows) true))
   (lam v rows h (sxifjoin (sxq v rows 17) (sxq v rows 18) (sxq v rows 10) (sxq v rows 10)
     (pr1 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (sxinvall v rows)))))))))))))))) (lam k k)
     (andbr (sxq v rows 7) (sxif (sxq v rows 17) (sxq v rows 18) (sxq v rows 10)) h)))))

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
 (all (e \ all (m \ er-laid 'a e m = er-kernel 'a e m) [0 2 9 10 17 18]) ['(: b a a 1 b) '(: (b c) a a 1 b) '(\ a a)]))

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
   ; does a let rebind v inside: a lambda's param, a define's param, an inner `:`'s name
   (er-hs bs) (atom? bs || atom? >bs ? () (<bs . er-hs >>bs))
   (er-vs bs) (? (atom? bs) () (atom? >bs) [<bs] (<>bs . er-vs >>bs))
   (er-rb v f) (? (atom? f) 0
                  (<f == '\ && two? >f && two? >>f) (elem v (init >f) || any (er-rb v) >f)
                  (<f == ':) (any (h \ h == v || two? h && elem v >h) (er-hs >f) || any (er-rb v) (er-vs >f))
                  (any (er-rb v) f))
   (er-in v e) (any (h \ two? h && elem v >h) (er-hs >e) || any (er-rb v) (er-vs >e))
   (er-diff n)
   (: (src f) (reads (open f "r"))
      E (er-fns (src "src/love/boot/ev.l" + src "src/love/boot/prel.l")
                         '(bare bearly oearly colnms occn dsug) '(bare bearly oearly))
      G (er-fns (src "src/love/boot/glaze.l")
                            '(sbare searly soearly slrows dkname occurs?) '(sbare searly soearly slrows))
      ; the generated lets call no macro, and the book's lookup is not a test's to make
      (nomac f) (? (f == 'macros) '(\ k 0) (two? f) (map nomac f) f)
      P (er-fns (nomac (src "src/love/boot/prel.l")) '(breads bpr lambp dsug lp ln) '(breads bpr lambp))
      (b x) (? x 1 0)
      (agree v e) (: a (er-all v e) d (er-all v >e) m [(a 0) (d 2) (d 10)]
                    (m = [(b (E 0 v e)) (b (E 1 v >e)) (b (E 2 v >e))]
                     && m = [(b (G 0 v e)) (b (G 1 v (G 3 >e))) (b (G 2 v (G 3 >e)))]))
      ; boxset's rows, as prel.l's breads reads them, laid for test/uubox.l's bxnear
      (zp ps rs) (atom? ps ? () ([<<ps (b (P 2 ><ps)) ><rs] . zp >ps >rs))
      (bxrows e) (: prs <(P 1 >e) (zp prs (P 0 prs)))
      sn (er-lof 'sxnear) bn (er-lof 'bxnear) bns (er-lof 'bxnames)
      (near v e) (sn (er-num v) (er-val >e) == 'true)
      (nagree v e) (er-in v e || near v e = (: l (bx-enc (bxrows e)) (bn l (bns l) (bx-num v) == 'true)))
      ; each kind of row before and at a lambda name's and a value name's own
      hand '((: b (\ c a) a (\ c 1) b) (: b (f (\ c a)) a (\ c 1) b) (: (b c) a a (\ c 1) b)
             (: b a a 1 b) (: b (\ c a) a 1 b) (: a 1 b a b) (: a (\ c a) b 1 a) (: a (f a) b 1 a))
      ls (hand + er-gen 11 n)
      bad (filter (e \ !(all (v \ agree v e && nagree v e) '(a b c f))) ls)
      early (filter (e \ er-laid 'a >e 2) ls)
      nr (filter (e \ near 'a e) ls)
     ['uuearly (#ls - #hand) #bad (#early > n // 20 && #nr > n // 10 ? 'early 'few)]))
