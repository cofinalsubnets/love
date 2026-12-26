; uu -- the UniMath corpus, checked by the uu kernel, src/apps/uu.l
; the kernel surface the corpus reads bare re-leaks here, body-less, for later files
(: uu (cite 'uu) GLOB (uu 'GLOB) HELPC (uu 'HELPC) vof (uu 'vof)
   capp (uu 'capp) conv (uu 'conv)
   rejects (uu 'rejects)                    ; not defn/defq/elq/axm: a bound head hides its macro,
                                            ; and the macro is what quotes their operands
   lof (uu 'lof) bridge (uu 'bridge) univ (uu 'univ) kof (uu 'kof)
   elfold (uu 'elfold) linembed (uu 'linembed) ELT (uu 'ELT))
; ..so hoist the three macros here, in a form of their own: c0 compiles a whole form at once
(: _ (transcribe 'uu '(defn defq defvc defvcs axm defcx defind elq)))

; with `uu` missing every defn is a truthy no-op and the corpus paints fake green
(test
 (defn uu-alive (pi n nat nat) (lam n (succ n)),
  two? (peep GLOB 'uu-alive 0))
 (3 = vof 0 '(uu-alive 2)))

; a closure says how it reads its binder: 1 never, 2 only under a lambda or a branch, 0 at once.
; a codomain that never reads it is laid without the argument's value, and the argument is still checked
(test
 (vof 0 '(pi x nat nat) @ ['pi _ q] (kof q = 1) 0)
 (vof 0 '(pi x nat (paths nat x x)) @ ['pi _ q] (kof q = 0) 0)
 (vof 0 '(total2 x nat bool) @ ['sig _ q] (kof q = 1) 0)
 (vof 0 '(lam x 3) @ ['lam q] (kof q = 1) 0)
 (vof 0 '(lam x (bool_rect (lam b nat) x 0 true)) @ ['lam q] (kof q = 2) 0)
 (vof 0 '(lam x (lam y x)) @ ['lam q] (kof q = 2) 0)
 (vof 0 '(lam x (succ x)) @ ['lam q] (kof q = 0) 0)
 (defn uu-skip (pi p (paths nat 0 0) nat) (lam p 3))
 (3 = vof 0 '(uu-skip (idpath 0))))

; a recursor's literal fold runs a step's recursive result when it is read under a branch, and once:
; tick counts its calls
(: uu-ticks {}
   uu-tick ['lam ['clo (v \ (: _ (pin uu-ticks 0 (1 + uu-ticks 0)) v))]]
   (uu-recs n s) (: _ (pin uu-ticks 0 0)
                    v (vof [['tick uu-tick] ['x ['nv 'x]] ['named (vof [['tick uu-tick]] '(lam k (lam ih (tick k))))]]
                        ['nat_rect '(lam q nat) 0 s n])
                    [v (uu-ticks 0)])
   (uu-rec n b) (uu-recs n ['lam 'k ['lam 'ih b]]))
(test
 ('(7 1) = uu-rec 9 '(bool_rect (lam b nat) (pr2 (tpair (tick k) 7)) ih true))
 ('(9 9) = uu-rec 9 '(bool_rect (lam b nat) (succ (tick ih)) 0 true))
 ('(20 20) = uu-rec 20 '(bool_rect (lam b nat) (succ (pr1 (tpair ih (tick ih)))) 0 true))
 ('(9 9) = uu-rec 9 '(succ (tick ih)))
 ('(0 0) = uu-rec 0 '(bool_rect (lam b nat) (tick ih) ih true))
 ; a step that is a name and reads nothing runs once
 ('(8 1) = uu-recs 9 'named)
 ; how a step reads its result may change with the number: at 0 never, past it under a branch or at once
 ('(11 0) = uu-recs 5 '(lam k (bool_rect (lam b (pi i nat nat)) (lam ih 7) (lam ih (bool_rect (lam b nat) (succ ih) 0 true))
                                (nat_rect (lam q bool) true (lam a (lam b false)) k))))
 ('(11 0) = uu-recs 5 '(lam k (bool_rect (lam b (pi i nat nat)) (lam ih (bool_rect (lam b nat) 7 ih true)) (lam ih (succ ih))
                                (nat_rect (lam q bool) true (lam a (lam b false)) k))))
 ; a symbolic bound steps once for each succ
 (uu-rec '(succ (succ x)) '(bool_rect (lam b nat) (succ ih) 0 true) @ [['succ ['succ ['nnr _ _ _ _]]] 0] 1 0))

; --- UniMath Foundations PartA. definitions and statements from here down are ported from
; --- UniMath (https://github.com/UniMath/UniMath, Foundations/PartA.v et al), mit license,
; --- copyright (c) 2015 the UniMath Development Team. the kernel is our own ---
(test
 (defn idfun (pi T UU x T T) (lam T x x))
 (defn funcomp
   (pi X UU Y UU Z UU f (pi x X Y) g (pi y Y Z) x X Z)
   (lam X Y Z f g x (g (f x))))
 (defn iscontr (pi T UU UU) (lam T (total2 c T (pi t T (paths T t c)))))
 (defn hfiber
   (pi X UU Y UU f (pi x X Y) y Y UU)
   (lam X Y f y (total2 x X (paths Y (f x) y))))
 (defn isweq
   (pi X UU Y UU f (pi x X Y) UU)
   (lam X Y f (pi y Y (iscontr (hfiber X Y f y)))))
 (defn weq (pi X UU Y UU UU)
   (lam X Y (total2 f (pi x X Y) (isweq X Y f))))
 (defn transportf
   (pi A UU P (pi x A UU) a A b A e (paths A a b) p (P a) (P b))
   (lam A P a b e
      (paths_rect (lam bp ep (pi p (P a) (P bp))) (lam p p) e)))
 (defn pathsinv0
   (pi A UU a A b A e (paths A a b) (paths A b a))
   (lam A a b e
      (paths_rect (lam bp ep (paths A bp a)) (idpath a) e)))
 ; pathscomp0 inducts on its first argument, as UniMath's @; the right identity is a lemma
 (defn pathscomp0
   (pi A UU a A b A c A e1 (paths A a b) e2 (paths A b c) (paths A a c))
   (lam A a b c e1 e2
      ((paths_rect (lam bp ep (pi q (paths A bp c) (paths A a c)))
                   (lam q q)
                   e1)
       e2)))
 (defn maponpaths
   (pi A UU B UU f (pi x A B) a A b A e (paths A a b) (paths B (f a) (f b)))
   (lam A B f a b e
      (paths_rect (lam bp ep (paths B (f a) (f bp))) (idpath (f a)) e)))
 (defn uu-unitpath (pi u unit (paths unit u tt))
   (lam u (unit_rect (lam v (paths unit v tt)) (idpath tt) u)))
 (defn iscontrunit (iscontr unit) (tpair tt (lam t (uu-unitpath t))))
 (defn proofirrelevancecontr
   (pi X UU i (iscontr X) x X y X (paths X x y))
   (lam X i x y
      (pathscomp0 X x (pr1 i) y ((pr2 i) x) (pathsinv0 X y (pr1 i) ((pr2 i) y)))))
 (defn fromempty (pi P UU e empty P) (lam P e (empty_rect (lam x P) e)))
 (defn negb (pi b bool bool) (lam b (bool_rect (lam x bool) false true b)))
 (defn add (pi n nat m nat nat)
   (lam n m (nat_rect (lam x nat) m (lam k r (succ r)) n))))

; the eliminators compute: proofs by idpath are proofs by evaluation.
(test
 (defn uu-two-plus-two (paths nat (add 2 2) 4) (idpath 4))
 (defn uu-negb-true (paths bool (negb true) false) (idpath false))
 (defn uu-fromsum (pi v (coprod nat bool) nat)
   (lam v (coprod_rect (lam x nat) (lam a a) (lam b (bool_rect (lam x nat) 1 0 b)) v)))
 (defn uu-fromsum-ii2 (paths nat (uu-fromsum (ii2 true)) 1) (idpath 1))
 (4 = (vof 0 '(add 2 2))))

; idisweq (needs sigma-eta); univalence is the axiom over a checked eqweqmap
(test
 (defn idisweq (pi T UU (isweq T T (idfun T)))
   (lam T y (tpair (tpair y (idpath y))
      (lam t (paths_rect
        (lam bp ep (paths (hfiber T T (idfun T) bp)
                               (tpair (pr1 t) ep)
                               (tpair bp (idpath bp))))
        (idpath (tpair (pr1 t) (idpath (pr1 t))))
        (pr2 t))))))
 (defn idweq (pi T UU (weq T T)) (lam T (tpair (lam x x) (idisweq T))))
 (defn eqweqmap (pi X UU Y UU e (paths UU X Y) (weq X Y))
   (lam X Y e (paths_rect (lam Yp ep (weq X Yp)) (idweq X) e)))
 (axm univalenceAxiom
   (pi X UU Y UU (isweq (paths UU X Y) (weq X Y) (eqweqmap X Y))))
 ; the one axiom: funext is proved below
 (defn uu-eqweqmap-idpath
   (pi X UU (paths (weq X X) (eqweqmap X X (idpath X)) (idweq X)))
   (lam X (idpath (idweq X))))
 (defn invmap
   (pi X UU Y UU w (weq X Y) y Y X)
   (lam X Y w y (pr1 (pr1 ((pr2 w) y)))))
 (defn homotweqinvweq
   (pi X UU Y UU w (weq X Y) y Y (paths Y ((pr1 w) (invmap X Y w y)) y))
   (lam X Y w y (pr2 (pr1 ((pr2 w) y))))))

; the h-level ladder by nat-recursion from iscontr; the truncation is impredicative
(test
 (defn isaprop (pi X UU UU)
   (lam X (pi x X y X (iscontr (paths X x y)))))
 (defn isaset (pi X UU UU)
   (lam X (pi x X y X (isaprop (paths X x y)))))
 (defn isofhlevel (pi n nat X UU UU)
   (lam n (nat_rect (lam q (pi X UU UU))
                     iscontr
                     (lam k rec X (pi x X y X (rec (paths X x y))))
                     n)))
 (defn uu-isaprop-is-level1
   (pi X UU (paths UU (isaprop X) (isofhlevel 1 X)))
   (lam X (idpath (isaprop X))))
 (defn uu-isaset-is-level2
   (pi X UU (paths UU (isaset X) (isofhlevel 2 X)))
   (lam X (idpath (isaset X))))
 (defn hProp UU (total2 X UU (isaprop X)))
 (defn hSet UU (total2 X UU (isaset X)))
 (defn ishinh_UU (pi X UU UU)
   (lam X (pi P hProp f (pi x X (pr1 P)) (pr1 P))))
 (defn hinhpr (pi X UU x X (ishinh_UU X))
   (lam X x P f (f x)))
 (defn hinhuniv
   (pi X UU P hProp f (pi x X (pr1 P)) w (ishinh_UU X) (pr1 P))
   (lam X P f w (w P f))))

; sigma paths, the retraction, univalence's consequences. no neg/negf: a corpus global
; `neg` would shadow the prel's -x for every later test
(test
 (defn total2_paths_f
   (pi A UU P (pi x A UU)
      s (total2 x A (P x)) sp (total2 x A (P x))
        p (paths A (pr1 s) (pr1 sp))
          q (paths (P (pr1 sp)) (transportf A P (pr1 s) (pr1 sp) p (pr2 s)) (pr2 sp))
            (paths (total2 x A (P x)) s sp))
   (lam A P s sp p q
      ((paths_rect
         (lam bp ep
           (pi qp (P bp)
             qe (paths (P bp) (transportf A P (pr1 s) bp ep (pr2 s)) qp)
               (paths (total2 x A (P x)) s (tpair bp qp))))
         (lam qp qe
           (paths_rect
             (lam qpp e2 (paths (total2 x A (P x)) s (tpair (pr1 s) qpp)))
             (idpath s)
             qe))
         p)
       (pr2 sp) q)))
 (defn homotinvweqweq
   (pi X UU Y UU w (weq X Y) x X
      (paths X (invmap X Y w ((pr1 w) x)) x))
   (lam X Y w x
      (pathsinv0 X x (invmap X Y w ((pr1 w) x))
        (maponpaths (hfiber X Y (pr1 w) ((pr1 w) x)) X (lam t (pr1 t))
          (tpair x (idpath ((pr1 w) x)))
          (pr1 ((pr2 w) ((pr1 w) x)))
          ((pr2 ((pr2 w) ((pr1 w) x))) (tpair x (idpath ((pr1 w) x))))))))
 (defn isweqtoempty
   (pi X UU f (pi x X empty) (isweq X empty f))
   (lam X f y (empty_rect (lam e (iscontr (hfiber X empty f e))) y)))
 (defn weqtoempty
   (pi X UU f (pi x X empty) (weq X empty))
   (lam X f (tpair f (isweqtoempty X f))))
 (defn nopathstruetofalse (pi e (paths bool true false) empty)
   (lam e (transportf bool (lam b (bool_rect (lam x UU) unit empty b)) true false e tt)))
 (defn nopathsfalsetotrue (pi e (paths bool false true) empty)
   (lam e (transportf bool (lam b (bool_rect (lam x UU) empty unit b)) false true e tt)))
 (defn univalence
   (pi X UU Y UU (weq (paths UU X Y) (weq X Y)))
   (lam X Y (tpair (eqweqmap X Y) (univalenceAxiom X Y))))
 (defn weqtopaths
   (pi X UU Y UU w (weq X Y) (paths UU X Y))
   (lam X Y w (invmap (paths UU X Y) (weq X Y) (univalence X Y) w)))
 (defn weqpathsweq
   (pi X UU Y UU w (weq X Y)
      (paths (weq X Y) (eqweqmap X Y (weqtopaths X Y w)) w))
   (lam X Y w (homotweqinvweq (paths UU X Y) (weq X Y) (univalence X Y) w))))

; the path groupoid coherences and the retraction machinery; isapropunit checks bare,
; as iscontrpathsinunit's stored type is (isaprop unit) unfolded
(test
 (defn pathscomp0rid
   (pi A UU a A b A e (paths A a b)
      (paths (paths A a b) (pathscomp0 A a b b e (idpath b)) e))
   (lam A a b e
      (paths_rect (lam bp ep (paths (paths A a bp)
                                    (pathscomp0 A a bp bp ep (idpath bp)) ep))
                  (idpath (idpath a))
                  e)))
 (defn pathsinv0r
   (pi A UU a A b A e (paths A a b)
      (paths (paths A a a) (pathscomp0 A a b a e (pathsinv0 A a b e)) (idpath a)))
   (lam A a b e
      (paths_rect (lam bp ep (paths (paths A a a)
                                    (pathscomp0 A a bp a ep (pathsinv0 A a bp ep))
                                    (idpath a)))
                  (idpath (idpath a))
                  e)))
 (defn pathsinv0l
   (pi A UU a A b A e (paths A a b)
      (paths (paths A b b) (pathscomp0 A b a b (pathsinv0 A a b e) e) (idpath b)))
   (lam A a b e
      (paths_rect (lam bp ep (paths (paths A bp bp)
                                    (pathscomp0 A bp a bp (pathsinv0 A a bp ep) ep)
                                    (idpath bp)))
                  (idpath (idpath a))
                  e)))
 (defn iscontrretract
   (pi X UU Y UU p (pi x X Y) s (pi y Y X)
      eps (pi y Y (paths Y (p (s y)) y))
        is (iscontr X) (iscontr Y))
   (lam X Y p s eps is
      (tpair (p (pr1 is))
        (lam t (pathscomp0 Y t (p (s t)) (p (pr1 is))
                 (pathsinv0 Y (p (s t)) t (eps t))
                 (maponpaths X Y p (s t) (pr1 is) ((pr2 is) (s t))))))))
 (defn hfibershomotftog
   (pi X UU Y UU f (pi x X Y) g (pi x X Y)
      h (pi x X (paths Y (f x) (g x)))
        y Y t (hfiber X Y f y) (hfiber X Y g y))
   (lam X Y f g h y t
      (tpair (pr1 t)
        (pathscomp0 Y (g (pr1 t)) (f (pr1 t)) y
          (pathsinv0 Y (f (pr1 t)) (g (pr1 t)) (h (pr1 t)))
          (pr2 t)))))
 (defn hfibershomotgtof
   (pi X UU Y UU f (pi x X Y) g (pi x X Y)
      h (pi x X (paths Y (f x) (g x)))
        y Y t (hfiber X Y g y) (hfiber X Y f y))
   (lam X Y f g h y t
      (tpair (pr1 t)
        (pathscomp0 Y (f (pr1 t)) (g (pr1 t)) y
          (h (pr1 t))
          (pr2 t)))))
 (defn iscontrpathsinunit
   (pi x unit y unit (iscontr (paths unit x y)))
   (lam x y (tpair
      (pathscomp0 unit x tt y (uu-unitpath x) (pathsinv0 unit y tt (uu-unitpath y)))
      (lam e (paths_rect
               (lam yp ep (paths (paths unit x yp) ep
                          (pathscomp0 unit x tt yp (uu-unitpath x)
                                      (pathsinv0 unit yp tt (uu-unitpath yp)))))
               (pathsinv0 (paths unit x x)
                 (pathscomp0 unit x tt x (uu-unitpath x) (pathsinv0 unit x tt (uu-unitpath x)))
                 (idpath x)
                 (pathsinv0r unit x tt (uu-unitpath x)))
               e)))))
 (defn isapropunit (isaprop unit) iscontrpathsinunit))

; the grad lemma (isweq_iso): an isomorphism is a weak equivalence, by Voevodsky's
; hfiber route; weqtopaths then mints a path bool = bool that is not idpath
(test
 (defn path_assoc
   (pi A UU a A b A c A d A
      e1 (paths A a b) e2 (paths A b c) e3 (paths A c d)
        (paths (paths A a d)
          (pathscomp0 A a b d e1 (pathscomp0 A b c d e2 e3))
          (pathscomp0 A a c d (pathscomp0 A a b c e1 e2) e3)))
   (lam A a b c d e1 e2 e3
      ((paths_rect
         (lam bp ep (pi q2 (paths A bp c) q3 (paths A c d)
           (paths (paths A a d)
             (pathscomp0 A a bp d ep (pathscomp0 A bp c d q2 q3))
             (pathscomp0 A a c d (pathscomp0 A a bp c ep q2) q3))))
         (lam q2 q3 (idpath (pathscomp0 A a c d q2 q3)))
         e1)
       e2 e3)))
 (defn uu-pathsinv0comp
   (pi A UU a A b A c A p (paths A a b) q (paths A b c)
      (paths (paths A b c)
        (pathscomp0 A b a c (pathsinv0 A a b p) (pathscomp0 A a b c p q))
        q))
   (lam A a b c p q
      ((paths_rect
         (lam bp ep (pi qq (paths A bp c)
           (paths (paths A bp c)
             (pathscomp0 A bp a c (pathsinv0 A a bp ep) (pathscomp0 A a bp c ep qq))
             qq)))
         (lam qq (idpath qq))
         p)
       q)))
 (defn uu-transportf-paths-Fl
   (pi A UU B UU f (pi x A B) b B
      x1 A x2 A p (paths A x1 x2) e (paths B (f x1) b)
        (paths (paths B (f x2) b)
          (transportf A (lam x (paths B (f x) b)) x1 x2 p e)
          (pathscomp0 B (f x2) (f x1) b
            (pathsinv0 B (f x1) (f x2) (maponpaths A B f x1 x2 p))
            e)))
   (lam A B f b x1 x2 p e
      (paths_rect
        (lam xp pp (paths (paths B (f xp) b)
          (transportf A (lam x (paths B (f x) b)) x1 xp pp e)
          (pathscomp0 B (f xp) (f x1) b
            (pathsinv0 B (f x1) (f xp) (maponpaths A B f x1 xp pp))
            e)))
        (idpath e)
        p)))
 (defn iscontrhfiberl1
   (pi X UU Y UU f (pi x X Y) g (pi x X Y)
      h (pi x X (paths Y (f x) (g x)))
        y Y is (iscontr (hfiber X Y f y)) (iscontr (hfiber X Y g y)))
   (lam X Y f g h y is
      (iscontrretract (hfiber X Y f y) (hfiber X Y g y)
        (hfibershomotftog X Y f g h y)
        (hfibershomotgtof X Y f g h y)
        (lam t (total2_paths_f X (lam x (paths Y (g x) y))
                 ((hfibershomotftog X Y f g h y) ((hfibershomotgtof X Y f g h y) t))
                 t
                 (idpath (pr1 t))
                 (uu-pathsinv0comp Y (f (pr1 t)) (g (pr1 t)) y (h (pr1 t)) (pr2 t))))
        is)))
 (defn isweqhomot
   (pi X UU Y UU f (pi x X Y) g (pi x X Y)
      h (pi x X (paths Y (f x) (g x)))
        is (isweq X Y f) (isweq X Y g))
   (lam X Y f g h is
      y (iscontrhfiberl1 X Y f g h y (is y))))
 (defn isweq_iso
   (pi X UU Y UU f (pi x X Y) g (pi y Y X)
      egf (pi x X (paths X (g (f x)) x))
        efg (pi y Y (paths Y (f (g y)) y))
          (isweq X Y f))
   (lam X Y f g egf efg
      y
        (iscontrretract
          (hfiber Y Y (lam yp (f (g yp))) y)
          (hfiber X Y f y)
          (lam t (tpair (g (pr1 t)) (pr2 t)))
          (lam t (tpair (f (pr1 t))
                   (pathscomp0 Y (f (g (f (pr1 t)))) (f (pr1 t)) y
                     (maponpaths X Y f (g (f (pr1 t))) (pr1 t) (egf (pr1 t)))
                     (pr2 t))))
          (lam t (total2_paths_f X (lam x (paths Y (f x) y))
                   (tpair (g (f (pr1 t)))
                     (pathscomp0 Y (f (g (f (pr1 t)))) (f (pr1 t)) y
                       (maponpaths X Y f (g (f (pr1 t))) (pr1 t) (egf (pr1 t)))
                       (pr2 t)))
                   t
                   (egf (pr1 t))
                   (pathscomp0 (paths Y (f (pr1 t)) y)
                     (transportf X (lam x (paths Y (f x) y)) (g (f (pr1 t))) (pr1 t) (egf (pr1 t))
                       (pathscomp0 Y (f (g (f (pr1 t)))) (f (pr1 t)) y
                         (maponpaths X Y f (g (f (pr1 t))) (pr1 t) (egf (pr1 t)))
                         (pr2 t)))
                     (pathscomp0 Y (f (pr1 t)) (f (g (f (pr1 t)))) y
                       (pathsinv0 Y (f (g (f (pr1 t)))) (f (pr1 t))
                         (maponpaths X Y f (g (f (pr1 t))) (pr1 t) (egf (pr1 t))))
                       (pathscomp0 Y (f (g (f (pr1 t)))) (f (pr1 t)) y
                         (maponpaths X Y f (g (f (pr1 t))) (pr1 t) (egf (pr1 t)))
                         (pr2 t)))
                     (pr2 t)
                     (uu-transportf-paths-Fl X Y f y (g (f (pr1 t))) (pr1 t) (egf (pr1 t))
                       (pathscomp0 Y (f (g (f (pr1 t)))) (f (pr1 t)) y
                         (maponpaths X Y f (g (f (pr1 t))) (pr1 t) (egf (pr1 t)))
                         (pr2 t)))
                     (uu-pathsinv0comp Y (f (g (f (pr1 t)))) (f (pr1 t)) y
                       (maponpaths X Y f (g (f (pr1 t))) (pr1 t) (egf (pr1 t)))
                       (pr2 t)))))
          (iscontrhfiberl1 Y Y (idfun Y) (lam yp (f (g yp)))
            (lam yp (pathsinv0 Y (f (g yp)) yp (efg yp)))
            y
            (idisweq Y y)))))
 (defn isweqinvmap
   (pi X UU Y UU w (weq X Y) (isweq Y X (lam y (invmap X Y w y))))
   (lam X Y w
      (isweq_iso Y X (lam y (invmap X Y w y)) (pr1 w)
        (homotweqinvweq X Y w)
        (homotinvweqweq X Y w))))
 (defn invweq (pi X UU Y UU w (weq X Y) (weq Y X))
   (lam X Y w (tpair (lam y (invmap X Y w y)) (isweqinvmap X Y w))))
 (defn uu-isweqnegb (isweq bool bool negb)
   (isweq_iso bool bool negb negb
      (lam b (bool_rect (lam bp (paths bool (negb (negb bp)) bp))
               (idpath true) (idpath false) b))
      (lam b (bool_rect (lam bp (paths bool (negb (negb bp)) bp))
               (idpath true) (idpath false) b))))
 (defn uu-weqnegb (weq bool bool) (tpair negb uu-isweqnegb))
 (defn uu-boolbool (paths UU bool bool) (weqtopaths bool bool uu-weqnegb)))

; weq composition from the grad lemma; boolascoprod runs every eliminator inside one weq
(test
 (defn twooutof3c
   (pi X UU Y UU Z UU f (pi x X Y) g (pi y Y Z)
      isf (isweq X Y f) isg (isweq Y Z g)
        (isweq X Z (lam x (g (f x)))))
   (lam X Y Z f g isf isg
      (isweq_iso X Z (lam x (g (f x)))
        (lam z (invmap X Y (tpair f isf) (invmap Y Z (tpair g isg) z)))
        (lam x (pathscomp0 X
                 (invmap X Y (tpair f isf) (invmap Y Z (tpair g isg) (g (f x))))
                 (invmap X Y (tpair f isf) (f x))
                 x
                 (maponpaths Y X (lam yy (invmap X Y (tpair f isf) yy))
                   (invmap Y Z (tpair g isg) (g (f x))) (f x)
                   (homotinvweqweq Y Z (tpair g isg) (f x)))
                 (homotinvweqweq X Y (tpair f isf) x)))
        (lam z (pathscomp0 Z
                 (g (f (invmap X Y (tpair f isf) (invmap Y Z (tpair g isg) z))))
                 (g (invmap Y Z (tpair g isg) z))
                 z
                 (maponpaths Y Z g
                   (f (invmap X Y (tpair f isf) (invmap Y Z (tpair g isg) z)))
                   (invmap Y Z (tpair g isg) z)
                   (homotweqinvweq X Y (tpair f isf) (invmap Y Z (tpair g isg) z)))
                 (homotweqinvweq Y Z (tpair g isg) z))))))
 (defn weqcomp
   (pi X UU Y UU Z UU w1 (weq X Y) w2 (weq Y Z) (weq X Z))
   (lam X Y Z w1 w2
      (tpair (lam x ((pr1 w2) ((pr1 w1) x)))
             (twooutof3c X Y Z (pr1 w1) (pr1 w2) (pr2 w1) (pr2 w2)))))
 (defn boolascoprod (weq bool (coprod unit unit))
   (tpair (lam b (bool_rect (lam q (coprod unit unit)) (ii1 tt) (ii2 tt) b))
      (isweq_iso bool (coprod unit unit)
        (lam b (bool_rect (lam q (coprod unit unit)) (ii1 tt) (ii2 tt) b))
        (lam c (coprod_rect (lam q bool) (lam u true) (lam u false) c))
        (lam b (bool_rect
                 (lam bp (paths bool
                   (coprod_rect (lam q bool) (lam u true) (lam u false)
                     (bool_rect (lam q (coprod unit unit)) (ii1 tt) (ii2 tt) bp))
                   bp))
                 (idpath true) (idpath false) b))
        (lam c (coprod_rect
                 (lam cp (paths (coprod unit unit)
                   (bool_rect (lam q (coprod unit unit)) (ii1 tt) (ii2 tt)
                     (coprod_rect (lam q bool) (lam u true) (lam u false) cp))
                   cp))
                 (lam u (maponpaths unit (coprod unit unit) (lam uu (ii1 uu)) tt u
                          (pathsinv0 unit u tt (uu-unitpath u))))
                 (lam u (maponpaths unit (coprod unit unit) (lam uu (ii2 uu)) tt u
                          (pathsinv0 unit u tt (uu-unitpath u))))
                 c))))))

; hedberg: decidable equality makes a set, funext-free; the coconut starts the funext chain
(test
 (defn coconusfromt (pi T UU t T UU)
   (lam T t (total2 tp T (paths T t tp))))
 (defn iscontrcoconusfromt (pi T UU t T (iscontr (coconusfromt T t)))
   (lam T t (tpair (tpair t (idpath t))
      (lam w (paths_rect
               (lam bp ep (paths (coconusfromt T t) (tpair bp ep)
                                      (tpair t (idpath t))))
               (idpath (tpair t (idpath t)))
               (pr2 w))))))
 (defn invproofirrelevance
   (pi X UU h (pi x X y X (paths X x y)) (isaprop X))
   (lam X h x y
      (tpair
        (pathscomp0 X x x y (pathsinv0 X x x (h x x)) (h x y))
        (lam p (paths_rect
                 (lam yp pp (paths (paths X x yp) pp
                           (pathscomp0 X x x yp (pathsinv0 X x x (h x x)) (h x yp))))
                 (pathsinv0 (paths X x x)
                   (pathscomp0 X x x x (pathsinv0 X x x (h x x)) (h x x))
                   (idpath x)
                   (pathsinv0l X x x (h x x)))
                 p)))))
 (defn negpaths0sx (pi k nat e (paths nat 0 (succ k)) empty)
   (lam k e (transportf nat
      (lam n (nat_rect (lam q UU) unit (lam m r empty) n))
      0 (succ k) e tt)))
 (defn negpathssx0 (pi k nat e (paths nat (succ k) 0) empty)
   (lam k e (transportf nat
      (lam n (nat_rect (lam q UU) empty (lam m r unit) n))
      (succ k) 0 e tt)))
 (defn isdeceqbool
   (pi x bool y bool (coprod (paths bool x y) (pi e (paths bool x y) empty)))
   (lam x y
      ((bool_rect (lam xp (pi yy bool (coprod (paths bool xp yy)
                                              (pi e (paths bool xp yy) empty))))
         (lam yy (bool_rect (lam yp (coprod (paths bool true yp)
                                            (pi e (paths bool true yp) empty)))
                   (ii1 (idpath true)) (ii2 nopathstruetofalse) yy))
         (lam yy (bool_rect (lam yp (coprod (paths bool false yp)
                                            (pi e (paths bool false yp) empty)))
                   (ii2 nopathsfalsetotrue) (ii1 (idpath false)) yy))
         x)
       y)))
 (defn isaproppathsfromisolated
   (pi X UU x X
      is (pi y X (coprod (paths X x y) (pi e (paths X x y) empty)))
        y X (isaprop (paths X x y)))
   (lam X x is y
      (invproofirrelevance (paths X x y)
        (lam p q
          (pathscomp0 (paths X x y)
            p
            (pathscomp0 X x x y
              (pathsinv0 X x x
                (coprod_rect (lam d (paths X x x)) (lam e e)
                  (lam f (fromempty (paths X x x) (f (idpath x)))) (is x)))
              (coprod_rect (lam d (paths X x y)) (lam e e)
                (lam f (fromempty (paths X x y) (f p))) (is y)))
            q
            ; p = !g0 @ (G p), by J
            (paths_rect
              (lam yp pp (paths (paths X x yp) pp
                        (pathscomp0 X x x yp
                          (pathsinv0 X x x
                            (coprod_rect (lam d (paths X x x)) (lam e e)
                              (lam f (fromempty (paths X x x) (f (idpath x)))) (is x)))
                          (coprod_rect (lam d (paths X x yp)) (lam e e)
                            (lam f (fromempty (paths X x yp) (f pp))) (is yp)))))
              (pathsinv0 (paths X x x)
                (pathscomp0 X x x x
                  (pathsinv0 X x x
                    (coprod_rect (lam d (paths X x x)) (lam e e)
                      (lam f (fromempty (paths X x x) (f (idpath x)))) (is x)))
                  (coprod_rect (lam d (paths X x x)) (lam e e)
                    (lam f (fromempty (paths X x x) (f (idpath x)))) (is x)))
                (idpath x)
                (pathsinv0l X x x
                  (coprod_rect (lam d (paths X x x)) (lam e e)
                    (lam f (fromempty (paths X x x) (f (idpath x)))) (is x))))
              p)
            ; !g0 @ (G p) = !g0 @ (G q) = q
            (pathscomp0 (paths X x y)
              (pathscomp0 X x x y
                (pathsinv0 X x x
                  (coprod_rect (lam d (paths X x x)) (lam e e)
                    (lam f (fromempty (paths X x x) (f (idpath x)))) (is x)))
                (coprod_rect (lam d (paths X x y)) (lam e e)
                  (lam f (fromempty (paths X x y) (f p))) (is y)))
              (pathscomp0 X x x y
                (pathsinv0 X x x
                  (coprod_rect (lam d (paths X x x)) (lam e e)
                    (lam f (fromempty (paths X x x) (f (idpath x)))) (is x)))
                (coprod_rect (lam d (paths X x y)) (lam e e)
                  (lam f (fromempty (paths X x y) (f q))) (is y)))
              q
              ; ap (!G0 @ -) across (G p) = (G q): the normalizer is constant
              (maponpaths (paths X x y) (paths X x y)
                (lam r (pathscomp0 X x x y
                         (pathsinv0 X x x
                           (coprod_rect (lam d (paths X x x)) (lam e e)
                             (lam f (fromempty (paths X x x) (f (idpath x)))) (is x)))
                         r))
                (coprod_rect (lam d (paths X x y)) (lam e e)
                  (lam f (fromempty (paths X x y) (f p))) (is y))
                (coprod_rect (lam d (paths X x y)) (lam e e)
                  (lam f (fromempty (paths X x y) (f q))) (is y))
                (coprod_rect
                  (lam d (paths (paths X x y)
                           (coprod_rect (lam d2 (paths X x y)) (lam e e)
                             (lam f (fromempty (paths X x y) (f p))) d)
                           (coprod_rect (lam d2 (paths X x y)) (lam e e)
                             (lam f (fromempty (paths X x y) (f q))) d)))
                  (lam e (idpath e))
                  (lam f (fromempty
                           (paths (paths X x y)
                             (fromempty (paths X x y) (f p))
                             (fromempty (paths X x y) (f q)))
                           (f p)))
                  (is y)))
              ; and the J-lemma at q, reversed
              (pathsinv0 (paths X x y)
                q
                (pathscomp0 X x x y
                  (pathsinv0 X x x
                    (coprod_rect (lam d (paths X x x)) (lam e e)
                      (lam f (fromempty (paths X x x) (f (idpath x)))) (is x)))
                  (coprod_rect (lam d (paths X x y)) (lam e e)
                    (lam f (fromempty (paths X x y) (f q))) (is y)))
                (paths_rect
                  (lam yp pp (paths (paths X x yp) pp
                            (pathscomp0 X x x yp
                              (pathsinv0 X x x
                                (coprod_rect (lam d (paths X x x)) (lam e e)
                                  (lam f (fromempty (paths X x x) (f (idpath x)))) (is x)))
                              (coprod_rect (lam d (paths X x yp)) (lam e e)
                                (lam f (fromempty (paths X x yp) (f pp))) (is yp)))))
                  (pathsinv0 (paths X x x)
                    (pathscomp0 X x x x
                      (pathsinv0 X x x
                        (coprod_rect (lam d (paths X x x)) (lam e e)
                          (lam f (fromempty (paths X x x) (f (idpath x)))) (is x)))
                      (coprod_rect (lam d (paths X x x)) (lam e e)
                        (lam f (fromempty (paths X x x) (f (idpath x)))) (is x)))
                    (idpath x)
                    (pathsinv0l X x x
                      (coprod_rect (lam d (paths X x x)) (lam e e)
                        (lam f (fromempty (paths X x x) (f (idpath x)))) (is x))))
                  q))))))))
 (defn isasetifdeceq
   (pi X UU
      dec (pi x X y X (coprod (paths X x y) (pi e (paths X x y) empty)))
        (isaset X))
   (lam X dec x y (isaproppathsfromisolated X x (dec x) y)))
 (defn isasetbool (isaset bool) (isasetifdeceq bool isdeceqbool))
 (defn isdeceqnat
   (pi x nat y nat (coprod (paths nat x y) (pi e (paths nat x y) empty)))
   (lam x y
      ((nat_rect (lam xp (pi yy nat (coprod (paths nat xp yy)
                                            (pi e (paths nat xp yy) empty))))
         (lam yy (nat_rect (lam yp (coprod (paths nat 0 yp)
                                           (pi e (paths nat 0 yp) empty)))
                   (ii1 (idpath 0))
                   (lam m r (ii2 (negpaths0sx m)))
                   yy))
         (lam k IH yy
           (nat_rect (lam yp (coprod (paths nat (succ k) yp)
                                     (pi e (paths nat (succ k) yp) empty)))
             (ii2 (negpathssx0 k))
             (lam m r2
               (coprod_rect
                 (lam d (coprod (paths nat (succ k) (succ m))
                                (pi e (paths nat (succ k) (succ m)) empty)))
                 (lam e (ii1 (maponpaths nat nat (lam n (succ n)) k m e)))
                 (lam f (ii2 (lam e2 (f (maponpaths nat nat
                   (lam n (nat_rect (lam q nat) 0 (lam a r3 a) n))
                   (succ k) (succ m) e2)))))
                 (IH m)))
             yy))
         x)
       y)))
 (defn isasetnat (isaset nat) (isasetifdeceq nat isdeceqnat)))

; funext from univalence, UnivalenceAxiom.v's uah chain; natplusr0 + the demo mint a path
; (lam n (add n 0)) = (lam n n) that no conversion sees
(test
 (defn transportb
   (pi A UU P (pi x A UU) a A b A e (paths A a b) p (P b) (P a))
   (lam A P a b e (transportf A P b a (pathsinv0 A a b e))))
 (defn isweqtransportf
   (pi A UU P (pi x A UU) a A b A e (paths A a b)
      (isweq (P a) (P b) (transportf A P a b e)))
   (lam A P a b e
      (paths_rect
        (lam bp ep (isweq (P a) (P bp) (transportf A P a bp ep)))
        (idisweq (P a))
        e)))
 (defn isweqtransportb
   (pi A UU P (pi x A UU) a A b A e (paths A a b)
      (isweq (P b) (P a) (transportb A P a b e)))
   (lam A P a b e
      (isweqtransportf A P b a (pathsinv0 A a b e))))
 (defn invmaponpathsweq
   (pi X UU Y UU w (weq X Y) x X xp X
      e (paths Y ((pr1 w) x) ((pr1 w) xp)) (paths X x xp))
   (lam X Y w x xp e
      (pathscomp0 X x (invmap X Y w ((pr1 w) x)) xp
        (pathsinv0 X (invmap X Y w ((pr1 w) x)) x (homotinvweqweq X Y w x))
        (pathscomp0 X (invmap X Y w ((pr1 w) x)) (invmap X Y w ((pr1 w) xp)) xp
          (maponpaths Y X (lam y (invmap X Y w y)) ((pr1 w) x) ((pr1 w) xp) e)
          (homotinvweqweq X Y w xp)))))
 (defn iscontrweqb
   (pi X UU Y UU w (weq X Y) is (iscontr Y) (iscontr X))
   (lam X Y w is
      (iscontrretract Y X (lam y (invmap X Y w y)) (pr1 w)
        (homotinvweqweq X Y w) is)))
 (defn weqtransportbUAH
   (pi P (pi T UU UU)
      R (pi X UU Xp UU w (weq X Xp) p (P Xp) (P X))
        r (pi X UU p (P X) (paths (P X) (R X X (idweq X) p) p))
          X UU Xp UU w (weq X Xp) pp (P Xp)
            (paths (P X) (R X Xp w pp)
                   (transportb UU P X Xp (weqtopaths X Xp w) pp)))
   (lam P R r X Xp w pp
      (let uv (weqtopaths X Xp w)
        (pathscomp0 (P X)
          (R X Xp w pp)
          (R X Xp (eqweqmap X Xp uv) pp)
          (transportb UU P X Xp uv pp)
          (pathsinv0 (P X)
            (R X Xp (eqweqmap X Xp uv) pp)
            (R X Xp w pp)
            (maponpaths (weq X Xp) (P X) (lam v (R X Xp v pp))
              (eqweqmap X Xp uv) w (weqpathsweq X Xp w)))
          ((paths_rect
             (lam Xq ep (pi q (P Xq)
               (paths (P X) (R X Xq (eqweqmap X Xq ep) q)
                            (transportb UU P X Xq ep q))))
             (r X)
             uv)
           pp)))))
 (defn isweqweqtransportbUAH
   (pi P (pi T UU UU)
      R (pi X UU Xp UU w (weq X Xp) p (P Xp) (P X))
        r (pi X UU p (P X) (paths (P X) (R X X (idweq X) p) p))
          X UU Xp UU w (weq X Xp)
            (isweq (P Xp) (P X) (lam pp (R X Xp w pp))))
   (lam P R r X Xp w
      (isweqhomot (P Xp) (P X)
        (lam pp (transportb UU P X Xp (weqtopaths X Xp w) pp))
        (lam pp (R X Xp w pp))
        (lam pp (pathsinv0 (P X)
                  (R X Xp w pp)
                  (transportb UU P X Xp (weqtopaths X Xp w) pp)
                  (weqtransportbUAH P R r X Xp w pp)))
        (isweqtransportb UU P X Xp (weqtopaths X Xp w)))))
 (defn isweqcompwithweqUAH
   (pi X UU Xp UU w (weq X Xp) Y UU
      (isweq (pi x Xp Y) (pi x X Y) (lam f x (f ((pr1 w) x)))))
   (lam X Xp w Y
      (isweqweqtransportbUAH
        (lam T (pi t T Y))
        (lam X0 X0p w1 f x (f ((pr1 w1) x)))
        (lam X0 f (idpath f))
        X Xp w)))
 (defn eqcor0UAH
   (pi X UU Xp UU w (weq X Xp) Y UU
      f1 (pi x Xp Y) f2 (pi x Xp Y)
        ee (paths (pi x X Y) (lam x (f1 ((pr1 w) x))) (lam x (f2 ((pr1 w) x))))
          (paths (pi x Xp Y) f1 f2))
   (lam X Xp w Y f1 f2 ee
      (invmaponpathsweq (pi x Xp Y) (pi x X Y)
        (tpair (lam f x (f ((pr1 w) x))) (isweqcompwithweqUAH X Xp w Y))
        f1 f2 ee)))
 (defn pathsspace (pi T UU UU) (lam T (total2 x T (coconusfromt T x))))
 (defn pathsspacetriple
   (pi T UU t1 T t2 T e (paths T t1 t2) (pathsspace T))
   (lam T t1 t2 e (tpair t1 (tpair t2 e))))
 (defn deltap (pi T UU t T (pathsspace T))
   (lam T t (tpair t (tpair t (idpath t)))))
 (defn isweqdeltap (pi T UU (isweq T (pathsspace T) (deltap T)))
   (lam T (isweq_iso T (pathsspace T) (deltap T) (lam z (pr1 z))
      (lam t (idpath t))
      (lam z (total2_paths_f T (lam x (coconusfromt T x))
               (deltap T (pr1 z))
               z
               (idpath (pr1 z))
               (pathsinv0 (coconusfromt T (pr1 z))
                 (pr2 z)
                 (tpair (pr1 z) (idpath (pr1 z)))
                 ((pr2 (iscontrcoconusfromt T (pr1 z))) (pr2 z))))))))
 (defq apathpr1toprUAH
   (pi T UU (paths (pi z (pathsspace T) T)
              (lam z (pr1 z))
              (lam z (pr1 (pr2 z)))))
   (lam T (eqcor0UAH T (pathsspace T)
      (tpair (deltap T) (isweqdeltap T))
      T
      (lam z (pr1 z))
      (lam z (pr1 (pr2 z)))
      (idpath (lam t t)))))
 (elq funextfun
   (pi X UU Y UU f1 (pi x X Y) f2 (pi x X Y)
      e (pi x X (paths Y (f1 x) (f2 x)))
        (paths (pi x X Y) f1 f2))
   (by (intro X Y f1 f2 e)
     (exact (cong (lam g x (g (tpair (f1 x) (tpair (f2 x) (e x))))) (apathpr1toprUAH Y)))))
 (defn funextempty
   (pi X UU f (pi x X empty) g (pi x X empty) (paths (pi x X empty) f g))
   (lam X f g
      (funextfun X empty f g
        (lam x (fromempty (paths empty (f x) (g x)) (f x))))))
 (defn natplusr0 (pi n nat (paths nat (add n 0) n))
   (lam n (nat_rect (lam m (paths nat (add m 0) m))
             (idpath 0)
             (lam k IH (maponpaths nat nat (lam m (succ m)) (add k 0) k IH))
             n)))
 (defq uu-funext-demo
   (paths (pi n nat nat) (lam n (add n 0)) (lam n n))
   (funextfun nat nat (lam n (add n 0)) (lam n n) natplusr0))
 (defn uu-let-demo (paths nat (let two 2 (add two two)) 4) (idpath 4)))

; funextsec by the funcontr route: sections retract onto a contractible fiber. proofs Qed
(test
 (defn toforallpaths
   (pi T UU P (pi t T UU) f (pi t T (P t)) g (pi t T (P t))
      e (paths (pi t T (P t)) f g) t T (paths (P t) (f t) (g t)))
   (lam T P f g e t
      (maponpaths (pi tq T (P tq)) (P t) (lam h (h t)) f g e)))
 (defn coconustot (pi T UU t T UU)
   (lam T t (total2 tp T (paths T tp t))))
 (defn iscontrcoconustot (pi T UU t T (iscontr (coconustot T t)))
   (lam T t (tpair (tpair t (idpath t))
      (lam w (paths_rect
               (lam bp ep (paths (coconustot T bp)
                                      (tpair (pr1 w) ep)
                                      (tpair bp (idpath bp))))
               (idpath (tpair (pr1 w) (idpath (pr1 w))))
               (pr2 w))))))
 (defq isweqpr1
   (pi X UU P (pi x X UU) is (pi x X (iscontr (P x)))
      (isweq (total2 x X (P x)) X (lam s (pr1 s))))
   (lam X P is
      (isweq_iso (total2 x X (P x)) X (lam s (pr1 s))
        (lam x (tpair x (pr1 (is x))))
        (lam s (total2_paths_f X P
                 (tpair (pr1 s) (pr1 (is (pr1 s))))
                 s
                 (idpath (pr1 s))
                 (pathsinv0 (P (pr1 s)) (pr2 s) (pr1 (is (pr1 s)))
                   ((pr2 (is (pr1 s))) (pr2 s)))))
        (lam x (idpath x)))))
 (defq isweqcontrcontr
   (pi X UU Y UU f (pi x X Y) isx (iscontr X) isy (iscontr Y)
      (isweq X Y f))
   (lam X Y f isx isy
      (isweq_iso X Y f (lam y (pr1 isx))
        (lam x (proofirrelevancecontr X isx (pr1 isx) x))
        (lam y (proofirrelevancecontr Y isy (f (pr1 isx)) y)))))
 (defq isweqrcompwithweqUAH
   (pi Y UU Yp UU w (weq Y Yp) X UU
      (isweq (pi x X Y) (pi x X Yp) (lam a x ((pr1 w) (a x)))))
   (lam Y Yp w X
      (isweq_iso (pi x X Y) (pi x X Yp)
        (lam a x ((pr1 w) (a x)))
        (lam ap x (invmap Y Yp w (ap x)))
        (lam a (funextfun X Y (lam x (invmap Y Yp w ((pr1 w) (a x)))) a
                 (lam x (homotinvweqweq Y Yp w (a x)))))
        (lam ap (funextfun X Yp (lam x ((pr1 w) (invmap Y Yp w (ap x)))) ap
                 (lam x (homotweqinvweq Y Yp w (ap x))))))))
 (defq funcontrUAH
   (pi X UU P (pi x X UU) X0 (pi x X (iscontr (P x)))
      (iscontr (pi x X (P x))))
   (lam X P X0
      (let W1 (the (weq (total2 xx X (P xx)) X)
               (tpair (lam s (pr1 s)) (isweqpr1 X P X0)))
        (iscontrretract
          (hfiber (pi x X (total2 xx X (P xx))) (pi x X X)
            (lam a x ((pr1 W1) (a x)))
            (lam x x))
          (pi x X (P x))
          (lam se x (transportf X P (pr1 ((pr1 se) x)) x
                    (toforallpaths X (lam q X)
                      (lam xx (pr1 ((pr1 se) xx))) (lam xx xx) (pr2 se) x)
                    (pr2 ((pr1 se) x))))
          (lam a (tpair (lam x (tpair x (a x))) (idpath (lam x x))))
          (lam a (idpath a))
          ((isweqrcompwithweqUAH (total2 xx X (P xx)) X W1 X) (lam x x))))))
 (defq funextcontrUAH
   (pi T UU P (pi t T UU) g (pi t T (P t))
      (iscontr (total2 f (pi t T (P t)) (pi t T (paths (P t) (f t) (g t))))))
   (lam T P g
      (iscontrretract
        (pi t T (coconustot (P t) (g t)))
        (total2 f (pi t T (P t)) (pi t T (paths (P t) (f t) (g t))))
        (lam x (tpair (lam t (pr1 (x t))) (lam t (pr2 (x t)))))
        (lam y t (tpair ((pr1 y) t) ((pr2 y) t)))
        (lam y (idpath y))
        (funcontrUAH T (lam t (coconustot (P t) (g t)))
          (lam t (iscontrcoconustot (P t) (g t)))))))
 (defq funextsec
   (pi T UU P (pi t T UU) f (pi t T (P t)) g (pi t T (P t))
      e (pi t T (paths (P t) (f t) (g t)))
        (paths (pi t T (P t)) f g))
   (lam T P f g e
      (let CT (the UU (total2 h (pi t T (P t)) (pi t T (paths (P t) (h t) (g t)))))
        (maponpaths CT (pi t T (P t)) (lam z (pr1 z))
          (tpair f e)
          (tpair g (lam t (idpath (g t))))
          (proofirrelevancecontr CT
            (funextcontrUAH T P g)
            (tpair f e)
            (tpair g (lam t (idpath (g t)))))))))
 (defq uu-funextsec-demo
   (paths (pi n nat nat) (lam n (add n 0)) (lam n n))
   (funextsec nat (lam n nat) (lam n (add n 0)) (lam n n) natplusr0)))

; the girard canary: under type-in-type, but_seriously_the_world_explodes : empty checks.
; it runs with universes off; with them on, the_world_explodes is refused (test/uulevel.l)
(: canary-univ (univ 0))
; formers and the nat_rect tower stay transparent (descent's type must compute); proofs Qed
(test
 (defn wf (pi Flse UU T UU UU)
   (lam Flse T
      (total2 lt (pi x T y T UU)
        (total2 tr (pi x T y T z T p (lt x y) q (lt y z) (lt x z))
          (pi h (pi n nat T)
            ds (pi n nat (lt (h (succ n)) (h n)))
              Flse)))))
 (defn wfs (pi Flse UU UU)
   (lam Flse (total2 T UU (wf Flse T))))
 (defn uset (pi Flse UU w (wfs Flse) UU)
   (lam Flse w (pr1 w)))
 (defn uord
   (pi Flse UU w (wfs Flse) x (uset Flse w) y (uset Flse w) UU)
   (lam Flse w (pr1 (pr2 w))))
 (defn trans
   (pi Flse UU w (wfs Flse)
      x (uset Flse w) y (uset Flse w) z (uset Flse w)
        p (uord Flse w x y) q (uord Flse w y z) (uord Flse w x z))
   (lam Flse w (pr1 (pr2 (pr2 w)))))
 (defn wfp
   (pi Flse UU w (wfs Flse)
      h (pi n nat (uset Flse w))
        ds (pi n nat (uord Flse w (h (succ n)) (h n)))
          Flse)
   (lam Flse w (pr2 (pr2 (pr2 w)))))
 (defn wfs_wf_uord
   (pi Flse UU v (wfs Flse) w (wfs Flse) UU)
   (lam Flse v w
      (total2 f (pi x (uset Flse v) (uset Flse w))
        (total2 hm (pi x (uset Flse v) y (uset Flse v)
                     p (uord Flse v x y) (uord Flse w (f x) (f y)))
          (total2 y (uset Flse w)
            (pi x (uset Flse v) (uord Flse w (f x) y)))))))
 (defn ufun
   (pi Flse UU v (wfs Flse) w (wfs Flse)
      a (wfs_wf_uord Flse v w) x (uset Flse v) (uset Flse w))
   (lam Flse v w a (pr1 a)))
 (defn homo
   (pi Flse UU v (wfs Flse) w (wfs Flse)
      a (wfs_wf_uord Flse v w)
        x (uset Flse v) y (uset Flse v)
          p (uord Flse v x y) (uord Flse w ((pr1 a) x) ((pr1 a) y)))
   (lam Flse v w a (pr1 (pr2 a))))
 (defn domi
   (pi Flse UU v (wfs Flse) w (wfs Flse)
      a (wfs_wf_uord Flse v w) (uset Flse w))
   (lam Flse v w a (pr1 (pr2 (pr2 a)))))
 (defn domicom
   (pi Flse UU v (wfs Flse) w (wfs Flse)
      a (wfs_wf_uord Flse v w)
        x (uset Flse v) (uord Flse w ((pr1 a) x) (pr1 (pr2 (pr2 a)))))
   (lam Flse v w a (pr2 (pr2 (pr2 a)))))
 (defq wfs_wf_trans
   (pi Flse UU x (wfs Flse) y (wfs Flse) z (wfs Flse)
      f (wfs_wf_uord Flse x y) g (wfs_wf_uord Flse y z)
        (wfs_wf_uord Flse x z))
   (lam Flse x y z f g
      (tpair (lam a ((pr1 g) ((pr1 f) a)))
        (tpair (lam x0 y0 pp
                 (homo Flse y z g ((pr1 f) x0) ((pr1 f) y0)
                   (homo Flse x y f x0 y0 pp)))
          (tpair (domi Flse y z g)
            (lam x0
              (trans Flse z
                ((pr1 g) ((pr1 f) x0))
                ((pr1 g) (domi Flse x y f))
                (domi Flse y z g)
                (homo Flse y z g ((pr1 f) x0) (domi Flse x y f)
                  (domicom Flse x y f x0))
                (domicom Flse y z g (domi Flse x y f)))))))))
 (defn wfs_wf_wfp_shift
   (pi Flse UU f (pi n nat (wfs Flse))
      b (pi n nat (wfs_wf_uord Flse (f (succ n)) (f n)))
        n nat a (uset Flse (f n)) (uset Flse (f 0)))
   (lam Flse f b n
      (nat_rect (lam m (pi a (uset Flse (f m)) (uset Flse (f 0))))
        (lam a a)
        (lam m IH x (IH ((pr1 (b m)) x)))
        n)))
 (defn wfs_wf_wfp_seq
   (pi Flse UU f (pi n nat (wfs Flse))
      b (pi n nat (wfs_wf_uord Flse (f (succ n)) (f n)))
        n nat (uset Flse (f 0)))
   (lam Flse f b n
      ((wfs_wf_wfp_shift Flse f b n)
       (domi Flse (f (succ n)) (f n) (b n)))))
 (elq wfs_wf_wfp_compshift
   (pi Flse UU f (pi n nat (wfs Flse))
      b (pi n nat (wfs_wf_uord Flse (f (succ n)) (f n)))
        n nat x (uset Flse (f n)) y (uset Flse (f n))
          p (uord Flse (f n) x y)
            (uord Flse (f 0)
              ((wfs_wf_wfp_shift Flse f b n) x)
              ((wfs_wf_wfp_shift Flse f b n) y)))
   (by (intro Flse f b n)
     (induction n)
     (intro x y p)
     (exact p)
     (intro m IH x y p)
     (exact (IH ((pr1 (b m)) x) ((pr1 (b m)) y) (homo Flse (f (succ m)) (f m) (b m) x y p)))))
 (defq wfs_wf_wfp_desc
   (pi Flse UU f (pi n nat (wfs Flse))
      b (pi n nat (wfs_wf_uord Flse (f (succ n)) (f n)))
        n nat
          (uord Flse (f 0)
            (wfs_wf_wfp_seq Flse f b (succ n))
            (wfs_wf_wfp_seq Flse f b n)))
   (lam Flse f b n
      (wfs_wf_wfp_compshift Flse f b n
        ((pr1 (b n)) (domi Flse (f (succ (succ n))) (f (succ n)) (b (succ n))))
        (domi Flse (f (succ n)) (f n) (b n))
        (domicom Flse (f (succ n)) (f n) (b n)
          (domi Flse (f (succ (succ n))) (f (succ n)) (b (succ n)))))))
 (defn wfs_wf (pi Flse UU (wf Flse (wfs Flse)))
   (lam Flse
      (tpair (wfs_wf_uord Flse)
        (tpair (wfs_wf_trans Flse)
          (lam h b
            (wfp Flse (h 0)
              (wfs_wf_wfp_seq Flse h b)
              (wfs_wf_wfp_desc Flse h b)))))))
 (defn wfs_wf_t (pi Flse UU (wfs Flse))
   (lam Flse (tpair (wfs Flse) (wfs_wf Flse))))
 (defn maxi_fun
   (pi Flse UU w (wfs Flse) x (uset Flse w) (wfs Flse))
   (lam Flse w x
      (tpair (total2 y (uset Flse w) (uord Flse w y x))
        (tpair (lam a bb (uord Flse w (pr1 a) (pr1 bb)))
          (tpair (lam x0 y0 z0 p q
                   (trans Flse w (pr1 x0) (pr1 y0) (pr1 z0) p q))
            (lam h b
              (wfp Flse w (lam n (pr1 (h n))) b)))))))
 (defq maxi_homo
   (pi Flse UU w (wfs Flse) x (uset Flse w) y (uset Flse w)
      p (uord Flse w x y)
        (wfs_wf_uord Flse (maxi_fun Flse w x) (maxi_fun Flse w y)))
   (lam Flse w x y p
      (tpair (lam z (tpair (pr1 z) (trans Flse w (pr1 z) x y (pr2 z) p)))
        (tpair (lam x0 y0 q q)
          (tpair (tpair x p)
            (lam x0 (pr2 x0)))))))
 (defq maxidom
   (pi Flse UU w (wfs Flse) x (uset Flse w)
      (wfs_wf_uord Flse (maxi_fun Flse w x) w))
   (lam Flse w x
      (tpair (lam z (pr1 z))
        (tpair (lam x0 y0 p p)
          (tpair x
            (lam x0 (pr2 x0)))))))
 (defq maxi
   (pi Flse UU w (wfs Flse) (wfs_wf_uord Flse w (wfs_wf_t Flse)))
   (lam Flse w
      (tpair (maxi_fun Flse w)
        (tpair (maxi_homo Flse w)
          (tpair w (maxidom Flse w))))))
 (defq whoa
   (pi Flse UU (uord Flse (wfs_wf_t Flse) (wfs_wf_t Flse) (wfs_wf_t Flse)))
   (lam Flse (maxi Flse (wfs_wf_t Flse))))
 (defq irref
   (pi Flse UU w (wfs Flse) x (uset Flse w)
      p (uord Flse w x x) Flse)
   (lam Flse w x p
      (wfp Flse w (lam n x) (lam n p))))
 (defq the_world_explodes (pi Flse UU Flse)
   (lam Flse (irref Flse (wfs_wf_t Flse) (wfs_wf_t Flse) (whoa Flse))))
 (defq but_seriously_the_world_explodes empty
   (the_world_explodes empty)))
(univ canary-univ)

; the hprop logic layer (Propositions.v): impred_isaprop the engine, isapropiscontr the
; keystone. formers stay transparent (the demos project them with pr1); proofs Qed
(test
 (defq isapropempty (isaprop empty)
   (lam x y (fromempty (iscontr (paths empty x y)) x)))
 (defq isapropifcontr (pi X UU is (iscontr X) (isaprop X))
   (lam X is x y
      (tpair
        (pathscomp0 X x (pr1 is) y ((pr2 is) x) (pathsinv0 X y (pr1 is) ((pr2 is) y)))
        (lam e (paths_rect
                 (lam yp ep (paths (paths X x yp) ep
                           (pathscomp0 X x (pr1 is) yp ((pr2 is) x)
                             (pathsinv0 X yp (pr1 is) ((pr2 is) yp)))))
                 (pathsinv0 (paths X x x)
                   (pathscomp0 X x (pr1 is) x ((pr2 is) x)
                     (pathsinv0 X x (pr1 is) ((pr2 is) x)))
                   (idpath x)
                   (pathsinv0r X x (pr1 is) ((pr2 is) x)))
                 e)))))
 (defq iscontraprop1 (pi X UU ip (isaprop X) x X (iscontr X))
   (lam X ip x (tpair x (lam t (pr1 (ip t x))))))
 (defq impred_isaprop
   (pi T UU P (pi t T UU) ip (pi t T (isaprop (P t)))
      (isaprop (pi t T (P t))))
   (lam T P ip
      (invproofirrelevance (pi t T (P t))
        (lam f g
          (funextsec T P f g (lam t (pr1 (ip t (f t) (g t)))))))))
 (defq isapropiscontr (pi X UU (isaprop (iscontr X)))
   (lam X (invproofirrelevance (iscontr X)
      (lam c1 c2
        (total2_paths_f X (lam c (pi t X (paths X t c)))
          c1 c2
          ((pr2 c2) (pr1 c1))
          (funextsec X (lam t (paths X t (pr1 c2)))
            (transportf X (lam c (pi t X (paths X t c))) (pr1 c1) (pr1 c2)
              ((pr2 c2) (pr1 c1)) (pr2 c1))
            (pr2 c2)
            (lam t (proofirrelevancecontr (paths X t (pr1 c2))
                     (isapropifcontr X c1 t (pr1 c2))
                     (transportf X (lam c (pi tq X (paths X tq c))) (pr1 c1) (pr1 c2)
                       ((pr2 c2) (pr1 c1)) (pr2 c1) t)
                     ((pr2 c2) t)))))))))
 (defq isapropisaprop (pi X UU (isaprop (isaprop X)))
   (lam X (impred_isaprop X (lam x (pi y X (iscontr (paths X x y))))
      (lam x (impred_isaprop X (lam y (iscontr (paths X x y)))
        (lam y (isapropiscontr (paths X x y))))))))
 (defq isapropisweq
   (pi X UU Y UU f (pi x X Y) (isaprop (isweq X Y f)))
   (lam X Y f
      (impred_isaprop Y (lam y (iscontr (hfiber X Y f y)))
        (lam y (isapropiscontr (hfiber X Y f y))))))
 (defq isapropdirprod
   (pi A UU B UU ipa (isaprop A) ipb (isaprop B)
      (isaprop (total2 q A B)))
   (lam A B ipa ipb
      (invproofirrelevance (total2 q A B)
        (lam x y
          (total2_paths_f A (lam q B) x y
            (pr1 (ipa (pr1 x) (pr1 y)))
            (pr1 (ipb (transportf A (lam q B) (pr1 x) (pr1 y)
                        (pr1 (ipa (pr1 x) (pr1 y))) (pr2 x))
                      (pr2 y))))))))
 (defq isapropneg (pi X UU (isaprop (pi x X empty)))
   (lam X (impred_isaprop X (lam x empty) (lam x isapropempty))))
 (defq isapropishinh (pi X UU (isaprop (ishinh_UU X)))
   (lam X (impred_isaprop hProp (lam P (pi f (pi x X (pr1 P)) (pr1 P)))
      (lam P (impred_isaprop (pi x X (pr1 P)) (lam f (pr1 P))
        (lam f (pr2 P)))))))
 (defn ishinh (pi X UU hProp)
   (lam X (tpair (ishinh_UU X) (isapropishinh X))))
 (defn htrue hProp (tpair unit isapropunit))
 (defn hfalse hProp (tpair empty isapropempty))
 (defn hconj (pi P hProp Q hProp hProp)
   (lam P Q (tpair (total2 q (pr1 P) (pr1 Q))
      (isapropdirprod (pr1 P) (pr1 Q) (pr2 P) (pr2 Q)))))
 (defn hdisj (pi P UU Q UU hProp)
   (lam P Q (ishinh (coprod P Q))))
 (defn himpl (pi P UU Q hProp hProp)
   (lam P Q (tpair (pi p P (pr1 Q))
      (impred_isaprop P (lam p (pr1 Q)) (lam p (pr2 Q))))))
 (defn hneg (pi P UU hProp)
   (lam P (tpair (pi p P empty) (isapropneg P))))
 (defn hexists (pi X UU P (pi x X UU) hProp)
   (lam X P (ishinh (total2 x X (P x)))))
 (defq hdisj_in1 (pi P UU Q UU p P (pr1 (hdisj P Q)))
   (lam P Q p (hinhpr (coprod P Q) (ii1 p))))
 (defq hdisj_in2 (pi P UU Q UU q Q (pr1 (hdisj P Q)))
   (lam P Q q (hinhpr (coprod P Q) (ii2 q))))
 (defq uu-htrue-demo (pr1 htrue) tt)
 (defq uu-hconj-demo (pr1 (hconj htrue htrue)) (tpair tt tt))
 (defq uu-hdisj-demo (pr1 (hdisj unit empty)) (hdisj_in1 unit empty tt))
 (defq uu-squash-demo (pr1 htrue)
   (hinhuniv unit htrue (lam u u) (hinhpr unit tt))))

; setquot (Sets.v): the impredicative set quotient; setquotunivcomm checks by idpath
(test
 (defn hrel (pi X UU UU) (lam X (pi x X y X hProp)))
 (defn istrans (pi X UU R (hrel X) UU)
   (lam X R (pi x1 X x2 X x3 X
      r1 (pr1 (R x1 x2)) r2 (pr1 (R x2 x3)) (pr1 (R x1 x3)))))
 (defn isrefl (pi X UU R (hrel X) UU)
   (lam X R (pi x X (pr1 (R x x)))))
 (defn issymm (pi X UU R (hrel X) UU)
   (lam X R (pi x1 X x2 X r (pr1 (R x1 x2)) (pr1 (R x2 x1)))))
 (defn iseqrel (pi X UU R (hrel X) UU)
   (lam X R (total2 q (istrans X R) (total2 q2 (isrefl X R) (issymm X R)))))
 (defn eqrel (pi X UU UU) (lam X (total2 R (hrel X) (iseqrel X R))))
 (defn eqreltrans (pi X UU E (eqrel X) (istrans X (pr1 E)))
   (lam X E (pr1 (pr2 E))))
 (defn eqrelrefl (pi X UU E (eqrel X) (isrefl X (pr1 E)))
   (lam X E (pr1 (pr2 (pr2 E)))))
 (defn eqrelsymm (pi X UU E (eqrel X) (issymm X (pr1 E)))
   (lam X E (pr2 (pr2 (pr2 E)))))
 (defn hsubtype (pi X UU UU) (lam X (pi x X hProp)))
 (defn carrier (pi X UU A (hsubtype X) UU)
   (lam X A (total2 x X (pr1 (A x)))))
 (defn iseqclass (pi X UU R (hrel X) A (hsubtype X) UU)
   (lam X R A
      (total2 q (ishinh_UU (carrier X A))
        (total2 q2
          (pi x1 X x2 X r (pr1 (R x1 x2)) a (pr1 (A x1)) (pr1 (A x2)))
          (pi x1 X x2 X a1 (pr1 (A x1)) a2 (pr1 (A x2)) (pr1 (R x1 x2)))))))
 (defn eqax0
   (pi X UU R (hrel X) A (hsubtype X)
      is (iseqclass X R A) (ishinh_UU (carrier X A)))
   (lam X R A is (pr1 is)))
 (defn eqax1
   (pi X UU R (hrel X) A (hsubtype X)
      is (iseqclass X R A)
        x1 X x2 X r (pr1 (R x1 x2)) a (pr1 (A x1)) (pr1 (A x2)))
   (lam X R A is (pr1 (pr2 is))))
 (defn eqax2
   (pi X UU R (hrel X) A (hsubtype X)
      is (iseqclass X R A)
        x1 X x2 X a1 (pr1 (A x1)) a2 (pr1 (A x2)) (pr1 (R x1 x2)))
   (lam X R A is (pr2 (pr2 is))))
 (defn setquot (pi X UU R (hrel X) UU)
   (lam X R (total2 A (hsubtype X) (iseqclass X R A))))
 (defn setquotpr (pi X UU E (eqrel X) x0 X (setquot X (pr1 E)))
   (lam X E x0
      (tpair (lam x ((pr1 E) x0 x))
        (tpair (hinhpr (carrier X (lam x ((pr1 E) x0 x)))
                 (tpair x0 (eqrelrefl X E x0)))
          (tpair (lam x1 x2 r a
                   (eqreltrans X E x0 x1 x2 a r))
            (lam x1 x2 a1 a2
              (eqreltrans X E x1 x0 x2 (eqrelsymm X E x0 x1 a1) a2)))))))
 (defq isweqimplimpl
   (pi X UU Y UU f (pi x X Y) g (pi y Y X)
      ipx (isaprop X) ipy (isaprop Y) (isweq X Y f))
   (lam X Y f g ipx ipy
      (isweq_iso X Y f g
        (lam x (pr1 (ipx (g (f x)) x)))
        (lam y (pr1 (ipy (f (g y)) y))))))
 (defq hPropUnivalence
   (pi P hProp Q hProp
      f (pi p (pr1 P) (pr1 Q)) g (pi q (pr1 Q) (pr1 P))
        (paths hProp P Q))
   (lam P Q f g
      (let e (weqtopaths (pr1 P) (pr1 Q)
               (tpair f (isweqimplimpl (pr1 P) (pr1 Q) f g (pr2 P) (pr2 Q))))
        (total2_paths_f UU (lam Xq (isaprop Xq)) P Q
          e
          (pr1 ((isapropisaprop (pr1 Q))
                 (transportf UU (lam Xq (isaprop Xq)) (pr1 P) (pr1 Q) e (pr2 P))
                 (pr2 Q)))))))
 (elq isapropiseqclass
   (pi X UU R (hrel X) A (hsubtype X) (isaprop (iseqclass X R A)))
   (by (intro X R A)
     (exact (isapropdirprod _ _ (isapropishinh (carrier X A)) (isapropdirprod _ _
     (impred_isaprop X _ (lam x1 (impred_isaprop X _ (lam x2 (impred_isaprop _ _ (lam r (impred_isaprop _ _ (lam a (pr2 (A x2))))))))))
     (impred_isaprop X _ (lam x1 (impred_isaprop X _ (lam x2 (impred_isaprop _ _ (lam a1 (impred_isaprop _ _ (lam a2 (pr2 (R x1 x2)))))))))))))))
 (defq iscompsetquotpr
   (pi X UU E (eqrel X) x X xp X
      a (pr1 ((pr1 E) x xp))
        (paths (setquot X (pr1 E)) (setquotpr X E x) (setquotpr X E xp)))
   (lam X E x xp a
      (let p (funextsec X (lam q hProp)
               (lam y ((pr1 E) x y))
               (lam y ((pr1 E) xp y))
               (lam y (hPropUnivalence ((pr1 E) x y) ((pr1 E) xp y)
                        (lam r (eqreltrans X E xp x y (eqrelsymm X E x xp a) r))
                        (lam r (eqreltrans X E x xp y a r)))))
        (total2_paths_f (hsubtype X) (lam A (iseqclass X (pr1 E) A))
          (setquotpr X E x) (setquotpr X E xp)
          p
          (pr1 ((isapropiseqclass X (pr1 E) (lam y ((pr1 E) xp y)))
                 (transportf (hsubtype X) (lam A (iseqclass X (pr1 E) A))
                   (lam y ((pr1 E) x y)) (lam y ((pr1 E) xp y))
                   p
                   (pr2 (setquotpr X E x)))
                 (pr2 (setquotpr X E xp))))))))
 (defn image (pi X UU Y UU f (pi x X Y) UU)
   (lam X Y f (total2 y Y (ishinh_UU (hfiber X Y f y)))))
 (defn prtoimage (pi X UU Y UU f (pi x X Y) x X (image X Y f))
   (lam X Y f x
      (tpair (f x) (hinhpr (hfiber X Y f (f x)) (tpair x (idpath (f x)))))))
 (defq isapropsubtype
   (pi X UU A (hsubtype X)
      is (pi x1 X x2 X a1 (pr1 (A x1)) a2 (pr1 (A x2)) (paths X x1 x2))
        (isaprop (carrier X A)))
   (lam X A is
      (invproofirrelevance (carrier X A)
        (lam c1 c2
          (total2_paths_f X (lam x (pr1 (A x))) c1 c2
            (is (pr1 c1) (pr1 c2) (pr2 c1) (pr2 c2))
            (pr1 ((pr2 (A (pr1 c2)))
                   (transportf X (lam x (pr1 (A x))) (pr1 c1) (pr1 c2)
                     (is (pr1 c1) (pr1 c2) (pr2 c1) (pr2 c2))
                     (pr2 c1))
                   (pr2 c2))))))))
 (elq isapropimeqclass
   (pi X UU R (hrel X) Y hSet f (pi x X (pr1 Y))
       is (pi x1 X x2 X r (pr1 (R x1 x2)) (paths (pr1 Y) (f x1) (f x2)))
         c (setquot X R)
           (isaprop (image (carrier X (pr1 c)) (pr1 Y) (lam xc (f (pr1 xc))))))
   (by (intro X R Y f is c)
     (exact (isapropsubtype (pr1 Y)
     (lam y (tpair (ishinh_UU (hfiber (carrier X (pr1 c)) (pr1 Y) (lam xc (f (pr1 xc))) y)) (isapropishinh (hfiber (carrier X (pr1 c)) (pr1 Y) (lam xc (f (pr1 xc))) y))))
     (lam y1 y2 s1 s2 (hinhuniv _ (tpair (paths (pr1 Y) y1 y2) ((pr2 Y) y1 y2)) (lam fib1 (hinhuniv _ (tpair (paths (pr1 Y) y1 y2) ((pr2 Y) y1 y2)) (lam fib2
     (trans (sym (pr2 fib1)) (trans (is (pr1 (pr1 fib1)) (pr1 (pr1 fib2)) (eqax2 X R (pr1 c) (pr2 c) (pr1 (pr1 fib1)) (pr1 (pr1 fib2)) (pr2 (pr1 fib1)) (pr2 (pr1 fib2)))) (pr2 fib2)))) s2)) s1))))))
 (defn setquotuniv
   (pi X UU R (hrel X) Y hSet f (pi x X (pr1 Y))
      is (pi x1 X x2 X r (pr1 (R x1 x2)) (paths (pr1 Y) (f x1) (f x2)))
        c (setquot X R) (pr1 Y))
   (lam X R Y f is c
      (pr1 (hinhuniv (carrier X (pr1 c))
             (tpair (image (carrier X (pr1 c)) (pr1 Y) (lam xc (f (pr1 xc))))
                    (isapropimeqclass X R Y f is c))
             (lam xc (prtoimage (carrier X (pr1 c)) (pr1 Y) (lam xc2 (f (pr1 xc2))) xc))
             (eqax0 X R (pr1 c) (pr2 c))))))
 (defq setquotunivcomm
   (pi X UU E (eqrel X) Y hSet f (pi x X (pr1 Y))
      is (pi x1 X x2 X r (pr1 ((pr1 E) x1 x2)) (paths (pr1 Y) (f x1) (f x2)))
        x X
          (paths (pr1 Y)
            (setquotuniv X (pr1 E) Y f is (setquotpr X E x))
            (f x)))
   (lam X E Y f is x (idpath (f x))))
 ; bool by the total relation: the induced constant map computes by idpath
 (defn uu-trivrel (eqrel bool)
   (tpair (lam x y htrue)
      (tpair (lam x1 x2 x3 r1 r2 tt)
        (tpair (lam x tt)
          (lam x1 x2 r tt)))))
 (defq uu-setquot-demo
   (paths (setquot bool (pr1 uu-trivrel))
           (setquotpr bool uu-trivrel true)
           (setquotpr bool uu-trivrel false))
   (iscompsetquotpr bool uu-trivrel true false tt))
 (defq uu-setquotuniv-demo
   (paths nat
      (setquotuniv bool (pr1 uu-trivrel) (tpair nat isasetnat)
        (lam b 7)
        (lam x1 x2 r (idpath 7))
        (setquotpr bool uu-trivrel true))
      7)
   (idpath 7)))

; the quotient is a set, by path collapse (Kraus): hProp, products of sets, setquot
(test
 (defq uu-pathscollapse
   (pi X UU x X PF (pi y X UU)
      s (pi y X e (paths X x y) (PF y))
        p (pi y X q (PF y) (paths X x y))
          ip (pi y X (isaprop (PF y)))
            y X (isaprop (paths X x y)))
   (lam X x PF s p ip y
      (invproofirrelevance (paths X x y)
        (lam e1 e2
          (pathscomp0 (paths X x y)
            e1
            (pathscomp0 X x x y
              (pathsinv0 X x x (p x (s x (idpath x))))
              (p y (s y e1)))
            e2
            (paths_rect
              (lam yp ep (paths (paths X x yp) ep
                        (pathscomp0 X x x yp
                          (pathsinv0 X x x (p x (s x (idpath x))))
                          (p yp (s yp ep)))))
              (pathsinv0 (paths X x x)
                (pathscomp0 X x x x
                  (pathsinv0 X x x (p x (s x (idpath x))))
                  (p x (s x (idpath x))))
                (idpath x)
                (pathsinv0l X x x (p x (s x (idpath x)))))
              e1)
            (pathscomp0 (paths X x y)
              (pathscomp0 X x x y
                (pathsinv0 X x x (p x (s x (idpath x))))
                (p y (s y e1)))
              (pathscomp0 X x x y
                (pathsinv0 X x x (p x (s x (idpath x))))
                (p y (s y e2)))
              e2
              (maponpaths (paths X x y) (paths X x y)
                (lam r (pathscomp0 X x x y
                         (pathsinv0 X x x (p x (s x (idpath x))))
                         r))
                (p y (s y e1))
                (p y (s y e2))
                (maponpaths (PF y) (paths X x y) (p y)
                  (s y e1) (s y e2)
                  (pr1 ((ip y) (s y e1) (s y e2)))))
              (pathsinv0 (paths X x y)
                e2
                (pathscomp0 X x x y
                  (pathsinv0 X x x (p x (s x (idpath x))))
                  (p y (s y e2)))
                (paths_rect
                  (lam yp ep (paths (paths X x yp) ep
                            (pathscomp0 X x x yp
                              (pathsinv0 X x x (p x (s x (idpath x))))
                              (p yp (s yp ep)))))
                  (pathsinv0 (paths X x x)
                    (pathscomp0 X x x x
                      (pathsinv0 X x x (p x (s x (idpath x))))
                      (p x (s x (idpath x))))
                    (idpath x)
                    (pathsinv0l X x x (p x (s x (idpath x)))))
                  e2))))))))
 (defq isasethProp (isaset hProp)
   (lam P Q
      (uu-pathscollapse hProp P
        (lam Qp (total2 q (pi a (pr1 P) (pr1 Qp)) (pi b (pr1 Qp) (pr1 P))))
        (lam Qp e
          (paths_rect
            (lam Qpp ep (total2 q (pi a (pr1 P) (pr1 Qpp)) (pi b (pr1 Qpp) (pr1 P))))
            (tpair (lam a a) (lam b b))
            e))
        (lam Qp fg (hPropUnivalence P Qp (pr1 fg) (pr2 fg)))
        (lam Qp (isapropdirprod
                  (pi a (pr1 P) (pr1 Qp))
                  (pi b (pr1 Qp) (pr1 P))
                  (impred_isaprop (pr1 P) (lam a (pr1 Qp)) (lam a (pr2 Qp)))
                  (impred_isaprop (pr1 Qp) (lam b (pr1 P)) (lam b (pr2 P)))))
        Q)))
 (defq impred_isaset
   (pi T UU P (pi t T UU) ips (pi t T (isaset (P t)))
      (isaset (pi t T (P t))))
   (lam T P ips f
      (uu-pathscollapse (pi t T (P t)) f
        (lam g (pi t T (paths (P t) (f t) (g t))))
        (lam g e (toforallpaths T P f g e))
        (lam g pf (funextsec T P f g pf))
        (lam g (impred_isaprop T (lam t (paths (P t) (f t) (g t)))
                 (lam t (ips t (f t) (g t))))))))
 (defq isasethsubtype (pi X UU (isaset (hsubtype X)))
   (lam X (impred_isaset X (lam x hProp) (lam x isasethProp))))
 (defq isasetsetquot (pi X UU R (hrel X) (isaset (setquot X R)))
   (lam X R c1
      (uu-pathscollapse (setquot X R) c1
        (lam c2 (paths (hsubtype X) (pr1 c1) (pr1 c2)))
        (lam c2 e (maponpaths (setquot X R) (hsubtype X) (lam z (pr1 z)) c1 c2 e))
        (lam c2 q (total2_paths_f (hsubtype X) (lam A (iseqclass X R A)) c1 c2 q
                  (pr1 ((isapropiseqclass X R (pr1 c2))
                         (transportf (hsubtype X) (lam A (iseqclass X R A))
                           (pr1 c1) (pr1 c2) q (pr2 c1))
                         (pr2 c2)))))
        (lam c2 (isasethsubtype X (pr1 c1) (pr1 c2))))))
 (defn hPropset hSet (tpair hProp isasethProp))
 (defn setquotinset (pi X UU R (hrel X) hSet)
   (lam X R (tpair (setquot X R) (isasetsetquot X R)))))

; naturalnumbers: the additive monoid laws (add computes on the left)
(test
 (defq natplusl0 (pi n nat (paths nat (add 0 n) n))
   (lam n (idpath n)))
 (elq natplusnsm
   (pi n nat m nat (paths nat (add n (succ m)) (add (succ n) m)))
   (by (intro n m)
     (induction n)
     (exact (idpath (succ m)))
     (intro k IH)
     (exact (cong (lam w (succ w)) IH))))
 (elq natpluscomm
   (pi n nat m nat (paths nat (add n m) (add m n)))
   (by (intro n m)
     (induction n)
     (exact (sym (natplusr0 m)))
     (intro k IH)
     (exact (trans (cong (lam w (succ w)) IH) (sym (natplusnsm m k))))))
 (elq natplusassoc
   (pi n nat m nat k nat (paths nat (add (add n m) k) (add n (add m k))))
   (by (intro n m k)
     (induction n)
     (exact (idpath (add m k)))
     (intro j IH)
     (exact (cong (lam w (succ w)) IH))))
 (defn mul (pi n nat m nat nat)
   (lam n m (nat_rect (lam q nat) 0 (lam p pm (add pm m)) n)))
 (defq natmult0n (pi n nat (paths nat (mul 0 n) 0))
   (lam n (idpath 0)))
 (elq natmultn0
   (pi n nat (paths nat (mul n 0) 0))
   (by (intro n)
     (induction n)
     (exact (idpath 0))
     (intro p IH)
     (exact (trans (natplusr0 (mul p 0)) IH))))
 (defq hinhfun
   (pi X UU Y UU f (pi x X Y) w (ishinh_UU X) (ishinh_UU Y))
   (lam X Y f w P g (w P (lam x (g (f x))))))
 (defq hinhand
   (pi X UU Y UU w1 (ishinh_UU X) w2 (ishinh_UU Y)
      (ishinh_UU (total2 q X Y)))
   (lam X Y w1 w2
      P g (w1 P (lam x (w2 P (lam y (g (tpair x y)))))))))

; the multiplicative monoid laws: mul right-appends, as UniMath's
(test
 (6 = (vof 0 '(mul 2 3)))
 (defq multsnm
   (pi n nat m nat (paths nat (mul (succ n) m) (add m (mul n m))))
   (lam n m (natpluscomm (mul n m) m)))
 (elq multnsm
   (pi n nat m nat (paths nat (mul n (succ m)) (add n (mul n m))))
   (by (intro n m) (induction n) reflexivity (intro k IH)
     (exact (trans (cong (lam w (add w (succ m))) IH) (trans (natplusassoc k (mul k m) (succ m))
     (trans (cong (lam w (add k w)) (natplusnsm (mul k m) m)) (natplusnsm k (add (mul k m) m))))))))
 (elq natmultcomm
   (pi n nat m nat (paths nat (mul n m) (mul m n)))
   (by (intro n m) (induction n) (exact (sym (natmultn0 m))) (intro k IH)
     (exact (trans (multsnm k m) (trans (cong (lam w (add m w)) IH) (sym (multnsm m k)))))))
 (elq natrdistr
   (pi n nat m nat k nat
       (paths nat (mul (add n m) k) (add (mul n k) (mul m k))))
   (by (intro n m k) (induction n) reflexivity (intro j IH)
     (exact (trans (cong (lam w (add w k)) IH) (trans (natplusassoc (mul j k) (mul m k) k)
     (trans (cong (lam w (add (mul j k) w)) (natpluscomm (mul m k) k)) (sym (natplusassoc (mul j k) k (mul m k)))))))))
 (elq natldistr
   (pi m nat k nat n nat
       (paths nat (mul n (add m k)) (add (mul n m) (mul n k))))
   (by (intro m k n) (induction m) (exact (cong (lam w (add w (mul n k))) (sym (natmultn0 n)))) (intro j IH)
     (exact (trans (multnsm n (add j k)) (trans (cong (lam w (add n w)) IH)
     (trans (sym (natplusassoc n (mul n j) (mul n k))) (cong (lam w (add w (mul n k))) (sym (multnsm n j)))))))))
 (elq natmultassoc
   (pi n nat m nat k nat
       (paths nat (mul (mul n m) k) (mul n (mul m k))))
   (by (intro n m k) (induction n) reflexivity (intro j IH) (exact (trans (natrdistr (mul j m) m k) (cong (lam w (add w (mul m k))) IH)))))
 (defq natmultl1 (pi n nat (paths nat (mul 1 n) n))
   (lam n (idpath n)))
 (elq natmultr1
   (pi n nat (paths nat (mul n 1) n))
   (by (intro n)
     (exact (trans (natmultcomm n 1) (natmultl1 n))))))

; the numeral lane: uu-app n x = x^n
(test
 (defn uu-app (pi n nat x nat nat)
   (lam n x (nat_rect (lam q nat) 1 (lam p r (mul x r)) n)))
 (defn uu-app-const1 (pi x nat (paths nat (uu-app 0 x) 1)) (lam x (idpath 1)))
 (defn uu-app-ident (pi x nat (paths nat (uu-app 1 x) x)) (lam x (natmultr1 x)))
 (defn uu-app-const-of-const (pi x nat (paths nat (uu-app (uu-app 0 0) x) x)) (lam x (natmultr1 x)))
 (defn uu-app-3-2 (paths nat (uu-app 3 2) 8) (idpath 8))
 (defn uu-app-tower (paths nat (uu-app (uu-app 2 3) 4) 262144) (idpath 262144)))

; --- predicative universes, beside the type-in-type checker, sharing vof and conv.
; --- levels: a charm, (lsuc l), (lv x); UU0 is `UU`, uu_l is ('U l); UU : UU fails ---
(: (lsuc l) (charm? l ? (l + 1) ['lsuc l])   ; fold concretes
   (lle a b)                                 ; conservative
   (? (a = b) 1
      (a = 0) 1
      (charm? a && charm? b) (a <= b)
      (two? b && <b = 'lsuc) (lle a <>b)
      0)
   (umax a b) (? (charm? a && charm? b) (a < b ? b a)
                 (lle a b) b  (lle b a) a  ['lmax a b])
   (ulvl u) (? (u = 'UU) 0 (two? u && <u = 'U) <>u 'no)   ; 'no: not a universe
   (umk l) (l @ 0 'UU ['U l])

   ; --- the solver: a level parses to (base offset), x<=y an edge of weight off(x)-off(y);
   ;     bellman-ford, a positive cycle unsat ---
   (lparse l) (? (charm? l) ['ground l]
                 (two? l && <l = 'lsuc) (lparse <>l @ p [<p (1 + <>p)])
                 (two? l && <l = 'lv) [l 0]
                 ['ground 0])
   (atomset prs) ({} @ s (map (e \ pins s <e 1 <>e 1) prs, keys s))
   (usat? cs)                                                          ; each [x y] means x <= y
   (: prs (map (c \ (: x (lparse <c) y (lparse <>c) [<x <y (<>x - <>y)])) cs)
      atoms (atomset prs) pot {} _ (map (a \ pin pot a 0) atoms)
      (relax1 z) (foldl (ch \ e \ (: uu (peep pot <e 0) w <>>e v (peep pot <>e 0)
                                     (uu + w > v ? (pin pot <>e (uu + w), 1) ch))) 0 prs)
      (spin1 k) (k < #atoms ? (relax1 (), spin1 (k + 1)) 0)
      (spin1 0,
       !(relax1 ())))                                              ; still moving: a positive cycle

   ; --- implicit inference: bare UU elaborates to a fresh level metavar ---
   MVC {}
   (freshmv z) (peep MVC 0 0 @ i (pin MVC 0 (i + 1), ['mv i]))
   (elab t) (? (t = 'UU) ['UU (freshmv ())]                       ; annotated (UU l) is left alone
              (two? t && <t = 'UU) t  (two? t) (map elab t)  t)

   (psym cx x)
   (? (x = 'UU) '(U 1)
      (elem x '(nat bool unit empty)) 'UU
      (x = 'zero) 'nat (x = 'tt) 'unit (elem x '(true false)) 'bool
      (assoc x cx @ e (e ? <>e (peep GLOB x 0 @ g (g ? <g (scare 'uu-unbound x))))))

   (sortof cx en d T) (ulvl (pinf cx en d T) @ l (l @ 'no (scare 'uu-not-a-type T) l))

   (cleq d ti t)
   (ulvl ti != 'no && ulvl t != 'no ? (usat? [[(ulvl ti) (ulvl t)]]) (conv d ti t))

   (predpi cx en d t)                                                  ; -> U_max(i,j)
   (: i (sortof cx en d <>>t) fr ['nv d]
      j (sortof (. [<>t (vof en <>>t)] cx) (. [<>t fr] en) (d + 1) <>>>t)
      (umk (umax i j)))

   (pinf-spine cx en d f as)
   (? (atom? as) f
      (<f = 'pi) (<as @ a (pchk cx en d a <>f, pinf-spine cx en d (capp <>>f (vof en a)) >as))
      (scare 'uu-not-a-pi as))

   (pinf cx en d t)
   (? (charm? t) 'nat
      (nom? t) (psym cx t)
      (<t @ h
       (? (two? h)      (pinf-spine cx en d (pinf cx en d h) >t)
          (h = 'UU)     (umk (lsuc <>t))
          (h = 'pi)     (predpi cx en d t)
          (h = 'total2) (predpi cx en d t)
          (h = 'paths)  (: l (sortof cx en d <>t) Av (vof en <>t)
                            (pchk cx en d <>>t Av, pchk cx en d <>>>t Av, umk l))
          (h = 'succ)   (pchk cx en d <>t 'nat, 'nat)
          (h = 'the)    (: l (sortof cx en d <>t) Tv (vof en <>t) (pchk cx en d <>>t Tv, Tv))
          (h = 'let)    (: x <>t Av (pinf cx en d <>>t) va (vof en <>>t) (pinf (. [x Av] cx) (. [x va] en) d <>>>t))
          (h = 'idpath) (: Av (pinf cx en d <>t) v (vof en <>t) ['paths Av v v])
          (pinf-spine cx en d (pinf cx en d h) >t))))

   (pchk cx en d t T)
   (? (two? t && <t = 'lam)
      (<T @ 'pi
       (: x <>t fr ['nv d] (pchk (. [x <>T] cx) (. [x fr] en) (d + 1) <>>t (capp <>>T fr)))
       (scare 'uu-lam-needs-pi t))
      (two? t && <t = 'idpath)
      (<T @ 'paths
       (: _ (pchk cx en d <>t <>T) v (vof en <>t) (conv d v <>>T && conv d v <>>>T ? 1 (scare 'uu-idpath-mismatch t)))
       (scare 'uu-idpath-needs-paths t))
      (two? t && <t = 'let)
       (: x <>t Av (pinf cx en d <>>t) va (vof en <>>t) (pchk (. [x Av] cx) (. [x va] en) d <>>>t T))
      (pinf cx en d t @ Ti (cleq d Ti T ? 1 (scare 'uu-type-mismatch t))))

   (pdefn nm T t) (: _ (sortof 0 0 0 T) Tv (vof 0 T) (pchk 0 0 0 t Tv, nm))    ; vof normalizes (UU l)

   (qdefn nm T t)
   (: eT (elab T) _ (sortof 0 0 0 eT) Tv (vof 0 eT) (pchk 0 0 0 (elab t) Tv, nm)))

; plain booleans, so a false one scares before the negative tests install their help
(test
 (1 = ulvl (pinf 0 0 0 'UU))                                                                  ; not UU:UU
 (0 = ulvl (pinf 0 0 0 'nat))
 (1 = sortof 0 0 0 '(pi T UU T))                                                              ; forall(T:UU),T lives in uu1
 (0 = sortof 0 0 0 '(pi x nat nat))
 ('p-const1 = pdefn 'p-const1 '(pi x nat (paths nat (uu-app 0 x) 1)) '(lam x (idpath 1)))
 ('p-ident = pdefn 'p-ident  '(pi x nat (paths nat (uu-app 1 x) x)) '(lam x (natmultr1 x)))
 !(cleq 0 (pinf 0 0 0 'UU) 'UU)                                                            ; the keystone
 (cleq 0 (pinf 0 0 0 'UU) '(U 1))
; --- universe polymorphism ---
 ('pidfun = pdefn 'pidfun '(pi T (UU (lv a)) (pi x T T)) '(lam T (lam x x)))
 ('(lsuc (lv a)) = sortof 0 0 0 '(pi T (UU (lv a)) (pi x T T)))                ; forall(T:UU_a),T->T : UU_{a+1}
 ('idf0 = pdefn 'idf0 '(pi T (UU 0) (pi x T T)) '(lam T (lam x x)))
 ('idf1 = pdefn 'idf1 '(pi T (UU 1) (pi x T T)) '(lam T (lam x x)))
 !(cleq 0 (pinf 0 0 0 '(UU (lv a))) (vof 0 '(UU (lv a))))                   ; uu_a : uu_a rejected
; --- usat?: global satisfiability, beyond the conservative lle ---
 (usat? [['(lv a) '(lv b)] ['(lv b) '(lv c)]])
 (usat? [['(lv a) '(lv b)] ['(lv b) '(lv a)]])
 !(usat? [['(lsuc (lv a)) '(lv a)]])
 !(usat? [['(lv a) '(lv b)] ['(lsuc (lv b)) '(lv a)]])                         ; a cross-site cycle no local check sees
 !(usat? [[1 0]])
; --- implicit inference: bare UU, levels inferred ---
 ('qidfun = qdefn 'qidfun '(pi T UU (pi x T T)) '(lam T (lam x x)))
 ('qfuncomp = qdefn 'qfuncomp
    '(pi X UU (pi Y UU (pi Z UU (pi f (pi x X Y) (pi g (pi y Y Z) (pi x X Z))))))
    '(lam X (lam Y (lam Z (lam f (lam g (lam x (g (f x))))))))))                 ; three independent levels

; the order: natgtb by double rect, natgth the hProp; succ-succ steps land on their IH
(test
 (defn natgtb (pi n nat m nat bool)
   (lam n (nat_rect (lam q (pi m nat bool))
      (lam m false)
      (lam k IH m (nat_rect (lam r bool) true (lam j u (IH j)) m))
      n)))
 (vof 0 'true = vof 0 '(natgtb 5 3))
 (vof 0 'false = vof 0 '(natgtb 3 5))
 (vof 0 'false = vof 0 '(natgtb 4 4))
 (defn natgth (pi n nat m nat hProp)
   (lam n m (tpair (paths bool (natgtb n m) true)
                         (isasetbool (natgtb n m) true))))
 (defq negnatgth0n
   (pi n nat g (paths bool (natgtb 0 n) true) empty)
   (lam n g (nopathsfalsetotrue g)))
 (elq natgthsnn
   (pi n nat (paths bool (natgtb (succ n) n) true))
   (by (intro n) (induction n) (exact (idpath true)) (intro k IH) (exact IH)))
 (defq natgthsn0 (pi n nat (paths bool (natgtb (succ n) 0) true))
   (lam n (idpath true)))
 (elq negnatgth0tois0
   (pi n nat ng (pi g (paths bool (natgtb n 0) true) empty) (paths nat n 0))
   (by (intro n) (induction n) (intro ng) (exact (idpath 0)) (intro k IH ng)
     (exact (fromempty (paths nat (succ k) 0) (ng (natgthsn0 k))))))
 (defq nat1gthtois0
   (pi n nat g (paths bool (natgtb 1 n) true) (paths nat n 0))
   (lam n (nat_rect (lam q (pi g (paths bool (natgtb 1 q) true) (paths nat q 0)))
      (lam g (idpath 0))
      (lam k IH g (fromempty (paths nat (succ k) 0) (negnatgth0n k g)))
      n)))
 (elq istransnatgth
   (pi n nat m nat k nat g (paths bool (natgtb n m) true)
       h (paths bool (natgtb m k) true) (paths bool (natgtb n k) true))
   (by (intro n) (induction n) (intro m k g h) (exact (fromempty _ (negnatgth0n m g))) (intro p IHn m) (induction m) (intro k g h) (exact (fromempty _ (negnatgth0n k h)))
     (intro q u k) (induction k) (intro g h) reflexivity (intro j v g h) (exact (IHn q j g h))))
 (elq isirreflnatgth
   (pi n nat g (paths bool (natgtb n n) true) empty)
   (by (intro n) (induction n) (intro g) (exact (negnatgth0n 0 g)) (intro k IH) (exact IH)))
 (defq isasymmnatgth
   (pi n nat m nat g (paths bool (natgtb n m) true)
      h (paths bool (natgtb m n) true) empty)
   (lam n m g h
      (isirreflnatgth n (istransnatgth n m n g h)))))

; monotonicity: the strict order meets the monoids, every succ step on its own IH
(test
 (elq natgthandplusl
   (pi n nat m nat k nat g (paths bool (natgtb n m) true)
      (paths bool (natgtb (add k n) (add k m)) true))
   (by (intro n m k g)
     (induction k)
     (exact g)
     (intro p IH)
     (exact IH)))
 (elq natgthandplusr
   (pi n nat m nat k nat g (paths bool (natgtb n m) true)
       (paths bool (natgtb (add n k) (add m k)) true))
   (by (intro n m k g)
     (exact (trans (trans (cong (lam w (natgtb w (add m k))) (natpluscomm n k)) (cong (lam w (natgtb (add k n) w)) (natpluscomm m k))) (natgthandplusl n m k g)))))
 (defq natgthandmultl
   (pi n nat m nat k nat g (paths bool (natgtb n m) true)
      (paths bool (natgtb (mul (succ k) n) (mul (succ k) m)) true))
   (lam n m k g
      (nat_rect (lam q (paths bool (natgtb (mul (succ q) n) (mul (succ q) m)) true))
        g
        (lam p IH
          (istransnatgth (add (mul (succ p) n) n) (add (mul (succ p) m) n) (add (mul (succ p) m) m)
            (natgthandplusr (mul (succ p) n) (mul (succ p) m) n IH)
            (natgthandplusl n m (mul (succ p) m) g)))
        k)))
 (vof 0 'true = vof 0 '(natgtb (add 3 5) (add 3 2)))
 (vof 0 'true = vof 0 '(natgtb (mul 2 5) (mul 2 2))))

; the order is decidable and total: natgthorleh is one bool_rect on natgtb, no induction
(test
 (defn natlth (pi n nat m nat hProp)
   (lam n m (natgth m n)))
 (defn natleh (pi n nat m nat hProp)
   (lam n m (tpair (paths bool (natgtb n m) false) (isasetbool (natgtb n m) false))))
 (defn natgeh (pi n nat m nat hProp)
   (lam n m (natleh m n)))
 (defn natgthorleh
   (pi n nat m nat (coprod (paths bool (natgtb n m) true) (paths bool (natgtb n m) false)))
   (lam n m
      (bool_rect (lam b (coprod (paths bool b true) (paths bool b false)))
        (ii1 (idpath true))
        (ii2 (idpath false))
        (natgtb n m))))
 ; the dichotomy computes: 5>3 lands left, 3<5 right
 (vof 0 'true = vof 0 '(coprod_rect (lam c bool) (lam l true) (lam r false) (natgthorleh 5 3)))
 (vof 0 'false = vof 0 '(coprod_rect (lam c bool) (lam l true) (lam r false) (natgthorleh 3 5))))

; natleh is a partial order on its "natgtb is false" carrier
(test
 (defq isreflnatleh (pi n nat (paths bool (natgtb n n) false))
   (lam n (nat_rect (lam q (paths bool (natgtb q q) false))
      (idpath false)
      (lam k IH IH)
      n)))
 (elq istransnatleh
   (pi n nat m nat k nat g (paths bool (natgtb n m) false)
       h (paths bool (natgtb m k) false) (paths bool (natgtb n k) false))
   (by (intro n) (induction n) (intro m k g h) reflexivity (intro p IHn m) (induction m) (intro k g h) (exact (fromempty _ (nopathstruetofalse g)))
     (intro q u k) (induction k) (intro g h) (exact (fromempty _ (nopathstruetofalse h))) (intro j v g h) (exact (IHn q j g h))))
 (elq isantisymmnatleh
   (pi n nat m nat g (paths bool (natgtb n m) false)
       h (paths bool (natgtb m n) false) (paths nat n m))
   (by (intro n) (induction n) (intro m) (induction m) (intro g h) reflexivity (intro mp u g h) (exact (fromempty _ (nopathstruetofalse h)))
     (intro p IHn m) (induction m) (intro g h) (exact (fromempty _ (nopathstruetofalse g))) (intro q u g h) (exact (cong (lam w (succ w)) (IHn q g h))))))

; natleh <-> not natgth: the bool tautology (b = false) <-> not (b = true), no induction
(test
 (elq natlehtonegnatgth
   (pi n nat m nat p (paths bool (natgtb n m) false)
      q (paths bool (natgtb n m) true) empty)
   (by (intro n m p q)
     (exact (nopathstruetofalse (trans (sym q) p)))))
 (defq negnatgthtoleh
   (pi n nat m nat ng (pi q (paths bool (natgtb n m) true) empty)
      (paths bool (natgtb n m) false))
   (lam n m ng
      ((bool_rect (lam b (pi g (pi q (paths bool b true) empty) (paths bool b false)))
         (lam g (fromempty (paths bool true false) (g (idpath true))))
         (lam g (idpath false))
         (natgtb n m)) ng)))
 (defq natlthtoleh
   (pi n nat m nat g (paths bool (natgtb m n) true) (paths bool (natgtb n m) false))
   (lam n m g
      (negnatgthtoleh n m (lam q (isasymmnatgth n m q g))))))

; truncated subtraction: 0 - m and (succ k) - (succ j) are definitional
(test
 (defn natminus (pi n nat m nat nat)
   (lam n (nat_rect (lam x (pi m nat nat))
      (lam m 0)
      (lam k IH m (nat_rect (lam y nat)
         (succ k)
         (lam j u (IH j))
         m))
      n)))
 ; a step that ignores its recursive result is a case, whatever the head; these two are out of
 ; reach if it folds, the binomial of their literals
 (28 = vof 0 '(natminus 285 257))
 (vof 0 'false = vof 0 '(natgtb 300 400))
 (defq uu-case-succ (pi n nat (paths nat (nat_rect (lam q nat) 7 (lam k u k) (succ n)) n))
   (lam n (idpath n)))
 (7 = vof 0 '(nat_rect (lam q nat) 7 (lam k (lam u k)) 0))
 (4 = vof 0 '(nat_rect (lam q nat) 7 (lam k (lam u k)) 5))
 (12 = vof 0 '(nat_rect (lam q nat) 7 (lam k (lam u (succ u))) 5))
 (defq natminus0n (pi n nat (paths nat (natminus 0 n) 0))
   (lam n (idpath 0)))
 (defq natminusn0 (pi n nat (paths nat (natminus n 0) n))
   (lam n (nat_rect (lam q (paths nat (natminus q 0) q))
      (idpath 0)
      (lam k IH (idpath (succ k)))
      n)))
 (defq natminusnn (pi n nat (paths nat (natminus n n) 0))
   (lam n (nat_rect (lam q (paths nat (natminus q q) 0))
      (idpath 0)
      (lam k IH IH)
      n)))
 (elq natlehsucc
   (pi a nat k nat g (paths bool (natgtb a k) false) (paths bool (natgtb a (succ k)) false))
   (by (intro a) (induction a) (intro k g) (exact (idpath false)) (intro a' IH k) (induction k) (intro g)
     (exact (fromempty (paths bool (natgtb (succ a') (succ 0)) false) (nopathstruetofalse g))) (intro k' u g)
     (exact (IH k' g))))
 (elq natminusleh
   (pi n nat m nat (paths bool (natgtb (natminus n m) n) false))
   (by (intro n) (induction n) (intro m) (exact (idpath false)) (intro k IHn m) (induction m)
     (exact (isreflnatleh k)) (intro j u) (exact (natlehsucc (natminus k j) k (IHn j)))))
 (vof 0 '2 = vof 0 '(natminus 5 3))
 (vof 0 '0 = vof 0 '(natminus 2 5)))

; natminusplusnmm: m <= n gives (n - m) + m = n, a double rect down natminus's shape
(test
 (elq natminusplusnmm
   (pi n nat m nat h (paths bool (natgtb m n) false) (paths nat (add (natminus n m) m) n))
   (by (intro n) (induction n) (intro m) (induction m) (intro h) reflexivity (intro mp u h) (exact (fromempty _ (nopathstruetofalse h)))
     (intro np IHn m) (induction m) (intro h) (exact (natplusr0 (succ np))) (intro mp u h) (exact (trans (natplusnsm (natminus np mp) mp) (cong (lam w (succ w)) (IHn mp h))))))
 (vof 0 '7 = vof 0 '(add (natminus 7 3) 3)))   ; (7-3)+3 computes to 7

; natminus is monotone in the minuend, antitone in the subtrahend: triple rects down its shape
(test
 (elq natlehandminusl
   (pi n nat m nat k nat h (paths bool (natgtb n m) false)
       (paths bool (natgtb (natminus n k) (natminus m k)) false))
   (by (intro n) (induction n) (intro m k h) reflexivity (intro np IHn m) (induction m) (intro k h) (exact (fromempty _ (nopathstruetofalse h)))
     (intro mp um k) (induction k) (intro h) (exact h) (intro kp uk h) (exact (IHn mp kp h))))
 (elq natlehandminusr
   (pi n nat m nat k nat h (paths bool (natgtb k m) false)
       (paths bool (natgtb (natminus n m) (natminus n k)) false))
   (by (intro n) (induction n) (intro m k h) reflexivity (intro np IHn m) (induction m) (intro k) (induction k) (intro h) (exact (isreflnatleh np))
     (intro kp uk h) (exact (fromempty _ (nopathstruetofalse h)))
     (intro mp um k) (induction k) (intro h) (exact (natlehsucc (natminus np mp) np (natminusleh np mp))) (intro kp uk h) (exact (IHn mp kp h)))))

; --- the StackSet model, lux's zipper. lists are (Σ n, vec n) at nat: a universe
; --- variable only in a body strands the Lean export on a metavariable ---
(test
 (defn nvec (pi n nat UU)
   (lam n (nat_rect (lam q UU) unit (lam k r (total2 h nat r)) n)))
 (defn nlist UU (total2 n nat (nvec n)))
 (defn nnil nlist (tpair 0 tt))
 (defn ncons (pi x nat l nlist nlist)
   (lam x l (tpair (succ (pr1 l)) (tpair x (pr2 l)))))
 (defn nlen (pi l nlist nat) (lam l (pr1 l)))
 (defn lapp (pi a nlist b nlist nlist)
   (lam a b ((nat_rect (lam q (pi v (nvec q) nlist))
                     (lam v b)
                     (lam k IH v (ncons (pr1 v) (IH (pr2 v))))
                     (pr1 a))
                   (pr2 a))))
 (defn lrev (pi a nlist nlist)
   (lam a ((nat_rect (lam q (pi v (nvec q) nlist))
              (lam v nnil)
              (lam k IH v (lapp (IH (pr2 v)) (ncons (pr1 v) nnil)))
              (pr1 a))
            (pr2 a)))))

; --- decidable equality and the duplicate hunt, all booleans ---
(test
 (defn orb (pi a bool b bool bool)
   (lam a b (bool_rect (lam x bool) true b a)))
 (defn andb (pi a bool b bool bool)
   (lam a b (bool_rect (lam x bool) b false a)))
 (defn npred (pi m nat nat) (lam m (nat_rect (lam q nat) 0 (lam j r j) m)))
 (defn niszero (pi m nat bool) (lam m (nat_rect (lam q bool) true (lam j r false) m)))
 ; one recursive call per level: a fold value riding the outer IH blows up under NbE
 (defn nateqb (pi n nat m nat bool)
   (lam n ((nat_rect (lam q (pi m nat bool))
              (lam m (niszero m))
              (lam k IH m (bool_rect (lam x bool) false (IH (npred m)) (niszero m)))
              n))))
 (defn memb (pi w nat l nlist bool)
   (lam w l ((nat_rect (lam q (pi v (nvec q) bool))
                     (lam v false)
                     (lam k IH v (orb (nateqb w (pr1 v)) (IH (pr2 v))))
                     (pr1 l))
                   (pr2 l))))
 (defn nodupb (pi l nlist bool)
   (lam l ((nat_rect (lam q (pi v (nvec q) bool))
              (lam v true)
              (lam k IH v (andb (negb (memb (pr1 v) (tpair k (pr2 v)))) (IH (pr2 v))))
              (pr1 l))
            (pr2 l))))
 (vof 0 'true  = vof 0 '(nateqb 3 3))
 (vof 0 'false = vof 0 '(nateqb 3 4))
 (vof 0 'true  = vof 0 '(memb 9 (ncons 7 (ncons 9 nnil))))
 (vof 0 'false = vof 0 '(memb 8 (ncons 7 (ncons 9 nnil)))))

; --- the uu2l bridges are untrusted: every pin is checked vof against lof ---
(bridge 'add (n \ m \ n + m),
 bridge 'niszero (m \ m @ 0 'true 'false),
 bridge 'npred (m \ m @ 0 0 (m - 1)),
 bridge 'nateqb (n \ m \ n @ ^m 'true 'false),
 bridge 'natgtb (n \ m \ n > m ? 'true 'false),
 0)
(test
 ((vof 0 '(add 2 3)) = (lof '(add 2 3)))
 ((vof 0 '(add 0 7)) = (lof '(add 0 7)))
 ((vof 0 '(niszero 3)) = (lof '(niszero 3)))
 ((vof 0 '(niszero 0)) = (lof '(niszero 0)))
 ((vof 0 '(npred 4)) = (lof '(npred 4)))
 ((vof 0 '(npred 0)) = (lof '(npred 0)))
 ((vof 0 '(nateqb 3 3)) = (lof '(nateqb 3 3)))
 ((vof 0 '(nateqb 3 4)) = (lof '(nateqb 3 4)))
 ((vof 0 '(natgtb 4 3)) = (lof '(natgtb 4 3)))
 ((vof 0 '(natgtb 3 3)) = (lof '(natgtb 3 3)))
 ((vof 0 '(natgtb 2 3)) = (lof '(natgtb 2 3)))
; constructors, eliminators, an unbridged global, currying, a defq's sealed neutral
 ((vof 0 '(tpair (add 1 1) tt)) = (lof '(tpair (add 1 1) tt)))
 ((vof 0 '(ii1 (add 2 2))) = (lof '(ii1 (add 2 2))))
 ((vof 0 '(negb (negb false))) = (lof '(negb (negb false))))
 ((vof 0 '(uu-fromsum (ii2 true))) = (lof '(uu-fromsum (ii2 true))))
 ((vof 0 '(memb 9 (ncons 7 (ncons 9 nnil)))) = (lof '(memb 9 (ncons 7 (ncons 9 nnil)))))
 ((vof 0 '(lrev (ncons 1 (ncons 2 nnil)))) = (lof '(lrev (ncons 1 (ncons 2 nnil)))))
 ((vof 0 '(idpath (add 1 2))) = (lof '(idpath (add 1 2))))
; both eliminators compile to kseq, whose operands the translator hands over swapped
 ((vof 0 '(unit_rect (lam x nat) 7 tt)) = (lof '(unit_rect (lam x nat) 7 tt)))
 ((vof 0 '(paths_rect (lam b (lam p nat)) 5 (idpath 2)))
  = (lof '(paths_rect (lam b (lam p nat)) 5 (idpath 2)))))

; --- the stack substrate: focus x up x down, nonempty by construction; the moves are
; --- generated into test/uuwm.l ---
(test
 (defn stk UU (total2 f nat (total2 u nlist nlist)))
 (defn zmk (pi f nat u nlist d nlist stk)
   (lam f u d (tpair f (tpair u d))))
 (defn zfoc (pi z stk nat) (lam z (pr1 z)))
 (defn zup  (pi z stk nlist) (lam z (pr1 (pr2 z))))
 (defn zdn  (pi z stk nlist) (lam z (pr2 (pr2 z))))
 (defn zcount (pi z stk nat)
   (lam z (succ (add (nlen (zup z)) (nlen (zdn z)))))))

; --- the defaulting projections, hd0/tl0: how a translated move reads a row ---
(test
 (defn hd0 (pi l nlist nat)
   (lam l ((nat_rect (lam q (pi v (nvec q) nat))
              (lam v 0)
              (lam k IH v (pr1 v))
              (pr1 l))
            (pr2 l))))
 (defn tl0 (pi l nlist nlist)
   (lam l ((nat_rect (lam q (pi v (nvec q) nlist))
              (lam v nnil)
              (lam k IH v (tpair k (pr2 v)))
              (pr1 l))
            (pr2 l)))))

; --- what an orb/andb/negb verdict tells of its operands, by bool_rect ---
(test
 (elq orbfalsel
   (pi a bool b bool h (paths bool (orb a b) false) (paths bool a false))
   (by (intro a) (induction a) (intro b h) (exact h) (intro b h) (exact (idpath false))))
 (elq orbfalser
   (pi a bool b bool h (paths bool (orb a b) false) (paths bool b false))
   (by (intro a) (induction a) (intro b h) (exact (fromempty (paths bool b false) (nopathstruetofalse h)))
     (intro b h) (exact h)))
 (elq andbtruel
   (pi a bool b bool h (paths bool (andb a b) true) (paths bool a true))
   (by (intro a) (induction a) (intro b h) (exact (idpath true)) (intro b h)
     (exact (fromempty (paths bool false true) (nopathstruetofalse (sym h))))))
 (elq andbtruer
   (pi a bool b bool h (paths bool (andb a b) true) (paths bool b true))
   (by (intro a) (induction a) (intro b h) (exact h) (intro b h)
     (exact (fromempty (paths bool b true) (nopathstruetofalse (sym h))))))
 (defq negbtrue (pi t bool h (paths bool (negb t) true) (paths bool t false))
   (lam t (bool_rect (lam t2 (pi h (paths bool (negb t2) true) (paths bool t2 false)))
       (lam h (fromempty (paths bool true false) (nopathstruetofalse (pathsinv0 bool false true h))))
       (lam h (idpath false))
       t)))
 (elq nateqbsymm
   (pi n nat m nat (paths bool (nateqb n m) (nateqb m n)))
   (by (intro n) (induction n) (intro m) (induction m) (exact (idpath true)) (intro j r) (exact (idpath false))
     (intro k IH m) (induction m) (exact (idpath false)) (intro j r) (exact (IH j)))))

; --- lists over any type: the one list the uu files share ---
(test
 (defind list (A UU) () (lnil () (list A)) (lcons (x A t (list A)) (list A)))
 (defn lrec
   (pi A UU P (pi l (list A) UU) pn (P (lnil A))
       pc (pi x A t (list A) ih (P t) (P (lcons A x t)))
       l (list A) (P l))
   (lam A (list_rect A)))
 (defn neg (pi T UU UU) (lam T (pi x T empty)))
 (defn lif (pi A UU c bool x A y A A) (lam A c x y (bool_rect (lam q A) x y c)))
 ; a bool's value as a path, in each arm
 (defn ldest
   (pi b bool P (pi c bool UU)
       f (pi e (paths bool b true) (P true))
       g (pi e (paths bool b false) (P false))
       (P b))
   (lam b P f g ((bool_rect (lam c (pi e (paths bool b c) (P c))) f g b) (idpath b))))
 (defn llen (pi A UU l (list A) nat) (lam A l (lrec A (lam q nat) 0 (lam x t ih (succ ih)) l)))
 (defn lcat (pi A UU l (list A) m (list A) (list A))
   (lam A l m (lrec A (lam q (list A)) m (lam x t ih (lcons A x ih)) l)))
 (defn lmap (pi A UU B UU f (pi a A B) l (list A) (list B))
   (lam A B f l (lrec A (lam q (list B)) (lnil B) (lam x t ih (lcons B (f x) ih)) l)))
 (defn lfilter (pi A UU p (pi a A bool) l (list A) (list A))
   (lam A p l (lrec A (lam q (list A)) (lnil A) (lam x t ih (lif (list A) (p x) (lcons A x ih) ih)) l)))
 (defn lfoldl (pi A UU B UU f (pi b B a A B) z B l (list A) B)
   (lam A B f z l (lrec A (lam q (pi z B B)) (lam z z) (lam x t ih (lam z (ih (f z x)))) l z)))
 (defn lreverse (pi A UU l (list A) (list A))
   (lam A l (lfoldl A (list A) (lam a x (lcons A x a)) (lnil A) l)))
 (defn lany (pi A UU p (pi a A bool) l (list A) bool)
   (lam A p l (lrec A (lam q bool) false (lam x t ih (orb (p x) ih)) l)))
 (defn lall (pi A UU p (pi a A bool) l (list A) bool)
   (lam A p l (lrec A (lam q bool) true (lam x t ih (andb (p x) ih)) l)))
 (defn lmem (pi x nat l (list nat) bool) (lam x l (lany nat (lam y (nateqb x y)) l)))
 (defn lcount (pi x nat l (list nat) nat)
   (lam x l (lrec nat (lam q nat) 0 (lam y t ih (lif nat (nateqb x y) (succ ih) ih)) l)))
 ; the 1-based position of x's first occurrence, 0 when absent
 (defn lpos (pi x nat l (list nat) nat)
   (lam x l (lrec nat (lam q nat) 0
     (lam y t ih (lif nat (nateqb x y) 1 (nat_rect (lam q nat) 0 (lam k r (succ (succ k))) ih))) l)))
 (3 = vof 0 '(lpos 7 (lcons nat 5 (lcons nat 6 (lcons nat 7 (lnil nat))))))
 (0 = vof 0 '(lpos 8 (lcons nat 5 (lnil nat))))
 (2 = vof 0 '(lcount 5 (lcons nat 5 (lcons nat 6 (lcons nat 5 (lnil nat)))))))

; --- what append does to the others ---
(test
 (elq lcatnil (pi A UU l (list A) (paths (list A) (lcat A l (lnil A)) l))
   (lam A l (ind l rfl (lam x t ih (cong (lam w (lcons A x w)) ih)))))
 (elq lcatassoc (pi A UU l (list A) m (list A) n (list A)
       (paths (list A) (lcat A (lcat A l m) n) (lcat A l (lcat A m n))))
   (lam A l m n (ind l rfl (lam x t ih (cong (lam w (lcons A x w)) ih)))))
 (elq llencat (pi A UU l (list A) m (list A) (paths nat (llen A (lcat A l m)) (add (llen A l) (llen A m))))
   (lam A l m (ind l rfl (lam x t ih (cong (lam n (succ n)) ih)))))
 (elq llenmap (pi A UU B UU f (pi a A B) l (list A) (paths nat (llen B (lmap A B f l)) (llen A l)))
   (lam A B f l (ind l rfl (lam x t ih (cong (lam n (succ n)) ih)))))
 (elq lmapcat (pi A UU B UU f (pi a A B) l (list A) m (list A)
       (paths (list B) (lmap A B f (lcat A l m)) (lcat B (lmap A B f l) (lmap A B f m))))
   (lam A B f l m (ind l rfl (lam x t ih (cong (lam w (lcons B (f x) w)) ih)))))
 (elq lfiltercat (pi A UU p (pi a A bool) l (list A) m (list A)
       (paths (list A) (lfilter A p (lcat A l m)) (lcat A (lfilter A p l) (lfilter A p m))))
   (lam A p l m (ind l rfl (lam x t ih (ifb (p x) (lam e (cong (lam w (lcons A x w)) ih)) (lam e ih))))))
 (elq lanycat (pi A UU p (pi a A bool) l (list A) m (list A)
       (paths bool (lany A p (lcat A l m)) (orb (lany A p l) (lany A p m))))
   (lam A p l m (ind l rfl (lam x t ih (ifb (p x) (lam e rfl) (lam e ih))))))
 (elq lmemcat (pi x nat l (list nat) m (list nat)
       (paths bool (lmem x (lcat nat l m)) (orb (lmem x l) (lmem x m))))
   (lam x l m (lanycat nat (lam y (nateqb x y)) l m)))
 (elq lfoldlcat (pi A UU B UU f (pi b B a A B) l (list A) m (list A) z B
       (paths B (lfoldl A B f z (lcat A l m)) (lfoldl A B f (lfoldl A B f z l) m)))
   (lam A B f l m (ind l (lam z rfl) (lam x t ih (lam z (ih (f z x))))))))

; --- nateqb reads as equality, and the bool algebra the list laws need ---
(test
 (defq nateqbrefl (pi x nat (paths bool (nateqb x x) true))
   (lam x (nat_rect (lam q (paths bool (nateqb q q) true)) (idpath true) (lam k IH IH) x)))
 (elq nateqbtopaths
   (pi x nat y nat e (paths bool (nateqb x y) true) (paths nat x y))
   (by (intro x) (induction x) (intro y) (induction y) (intro e) (exact (idpath 0)) (intro j r e)
     (exact (fromempty (paths nat 0 (succ j)) (nopathsfalsetotrue e))) (intro k IH y) (induction y) (intro e)
     (exact (fromempty (paths nat (succ k) 0) (nopathsfalsetotrue e))) (intro j r e)
     (exact (cong (lam w (succ w)) (IH j e))))))
 ; what holds of x holds of v when nateqb says they are one
 (elq nateqbat (pi P (pi a nat UU) v nat x nat e (paths bool (nateqb v x) true) h (P x) (P v))
   (lam P v x e h (rw (sym (nateqbtopaths v x e)) h)))
 (elq orbfalse (pi b bool (paths bool (orb b false) b)) (lam b (ifb b (lam e rfl) (lam e rfl))))
 (elq andbfalse (pi b bool (paths bool (andb b false) false)) (lam b (ifb b (lam e rfl) (lam e rfl))))
 (elq orbtl (pi b bool c bool h (paths bool b true) (paths bool (orb b c) true))
   (lam b c (ifb b (lam e h rfl) (lam e h (absurd (nopathsfalsetotrue h))))))
 (elq orbswap (pi b bool c bool d bool (paths bool (orb b (orb c d)) (orb (orb c b) d)))
   (lam b c d (ifb c (lam e (ifb b (lam e2 rfl) (lam e2 rfl))) (lam e rfl))))

; --- membership and count through filter and reverse ---
(test
 (elq lmemfilter (pi p (pi a nat bool) v nat l (list nat)
       (paths bool (lmem v (lfilter nat p l)) (andb (lmem v l) (p v))))
   (lam p v l (ind l rfl (lam x t ih
     (ifb (p x)
       (lam ep (ifb (nateqb v x)
         (lam e (sym (nateqbat (lam a (paths bool (p a) true)) v x e ep)))
         (lam e ih)))
       (lam ep (ifb (nateqb v x)
         (lam e (let pf (nateqbat (lam a (paths bool (p a) false)) v x e ep)
           (trans ih (trans (cong (lam w (andb (lmem v t) w)) pf) (trans (andbfalse (lmem v t)) (sym pf))))))
         (lam e ih))))))))
 (elq lcountfiltert (pi p (pi a nat bool) v nat h (paths bool (p v) true) l (list nat)
       (paths nat (lcount v (lfilter nat p l)) (lcount v l)))
   (lam p v h l (ind l rfl (lam x t ih
     (ifb (p x)
       (lam ep (ifb (nateqb v x) (lam e (cong (lam n (succ n)) ih)) (lam e ih)))
       (lam ep (ifb (nateqb v x)
         (lam e (absurd (nopathstruetofalse (trans (sym h) (nateqbat (lam a (paths bool (p a) false)) v x e ep)))))
         (lam e ih))))))))
 (elq lcountfilterf (pi p (pi a nat bool) v nat h (paths bool (p v) false) l (list nat)
       (paths nat (lcount v (lfilter nat p l)) 0))
   (lam p v h l (ind l rfl (lam x t ih
     (ifb (p x)
       (lam ep (ifb (nateqb v x)
         (lam e (absurd (nopathstruetofalse (trans (sym (nateqbat (lam a (paths bool (p a) true)) v x e ep)) h))))
         (lam e ih)))
       (lam ep ih))))))
 (elq lcountmem0 (pi v nat l (list nat) h (paths bool (lmem v l) false) (paths nat (lcount v l) 0))
   (lam v l (ind l (lam h rfl) (lam x t ih (lam h (rw (sym (orbfalsel _ _ h)) (ih (orbfalser _ _ h))))))))
 (elq lmemrevapp (pi v nat l (list nat) a (list nat)
       (paths bool (lmem v (lfoldl nat (list nat) (lam a x (lcons nat x a)) a l)) (orb (lmem v l) (lmem v a))))
   (lam v l (ind l (lam a rfl) (lam x t ih (lam a
     (trans (ih (lcons nat x a)) (orbswap (lmem v t) (nateqb v x) (lmem v a))))))))
 (elq lmemreverse (pi v nat l (list nat) (paths bool (lmem v (lreverse nat l)) (lmem v l)))
   (lam v l (trans (lmemrevapp v l (lnil nat)) (orbfalse (lmem v l)))))
 (elq laddlif (pi n nat m nat c bool (paths nat (add n (lif nat c (succ m) m)) (add (lif nat c (succ n) n) m)))
   (lam n m c (ifb c (lam e (natplusnsm n m)) (lam e rfl))))
 (elq lcountrevapp (pi v nat l (list nat) a (list nat)
       (paths nat (lcount v (lfoldl nat (list nat) (lam a x (lcons nat x a)) a l)) (add (lcount v l) (lcount v a))))
   (lam v l (ind l (lam a rfl) (lam x t ih (lam a
     (trans (ih (lcons nat x a)) (laddlif (lcount v t) (lcount v a) (nateqb v x))))))))
 (elq lcountreverse (pi v nat l (list nat) (paths nat (lcount v (lreverse nat l)) (lcount v l)))
   (lam v l (trans (lcountrevapp v l (lnil nat)) (natplusr0 (lcount v l)))))
 (elq lcountfilterle (pi p (pi a nat bool) v nat l (list nat) h (paths bool (natgtb (lcount v l) 1) false)
       (paths bool (natgtb (lcount v (lfilter nat p l)) 1) false))
   (lam p v l h (ifb (p v)
     (lam e (rw (sym (lcountfiltert p v e l)) h))
     (lam e (rw (sym (lcountfilterf p v e l)) rfl))))))

; --- reverse twice is the list ---
(test
 (elq lrevapp (pi A UU l (list A) a (list A)
       (paths (list A) (lfoldl A (list A) (lam a x (lcons A x a)) a l) (lcat A (lreverse A l) a)))
   (lam A l (ind l (lam a rfl) (lam x t ih (lam a
     (trans (ih (lcons A x a))
            (sym (trans (cong (lam w (lcat A w a)) (ih (lcons A x (lnil A))))
                        (lcatassoc A (lreverse A t) (lcons A x (lnil A)) a)))))))))
 (elq lrevcat (pi A UU a (list A) b (list A)
       (paths (list A) (lreverse A (lcat A a b)) (lcat A (lreverse A b) (lreverse A a))))
   (lam A a b (trans (lfoldlcat A (list A) (lam a x (lcons A x a)) a b (lnil A)) (lrevapp A b (lreverse A a)))))
 (elq lrevrev (pi A UU l (list A) (paths (list A) (lreverse A (lreverse A l)) l))
   (lam A l (ind l rfl (lam x t ih
     (trans (cong (lam w (lreverse A w)) (lrevapp A t (lcons A x (lnil A))))
     (trans (lrevcat A (lreverse A t) (lcons A x (lnil A)))
            (cong (lam w (lcons A x w)) ih))))))))

; --- tablets: a map from nat, the newest pin first. laid as love's {} pin peep, where a pin
; --- may only meet a tablet nothing reads again ---
(test
 (defn tab (pi A UU UU) (lam A (list (total2 n nat A))))
 (defn tnew (pi A UU (tab A)) (lam A (lnil (total2 n nat A))))
 (defn tpin (pi A UU t (tab A) k nat v A (tab A)) (lam A t k v (lcons (total2 n nat A) (tpair k v) t)))
 (defn tpeep (pi A UU t (tab A) k nat d A A)
   (lam A t k d (list_rect (total2 n nat A) (lam q A) d
     (lam p r ih (bool_rect (lam q A) (pr2 p) ih (nateqb k (pr1 p)))) t)))
 ; the laws love's tablet keeps: a peep sees its key's newest pin, else the default
 (elq tpeepnew (pi A UU k nat d A (paths A (tpeep A (tnew A) k d) d)) (lam A k d rfl))
 (elq tpeeppin (pi A UU t (tab A) k nat v A j nat d A
       (paths A (tpeep A (tpin A t k v) j d) (lif A (nateqb j k) v (tpeep A t j d))))
   (lam A t k v j d rfl))
 (7 = vof 0 '(tpeep nat (tpin nat (tpin nat (tnew nat) 3 5) 3 7) 3 0))
 (5 = vof 0 '(tpeep nat (tpin nat (tpin nat (tnew nat) 3 5) 4 7) 3 0)))
; a lambda's own type solves the holes its goal names: here lanyext's p and q
(test
 (elq lanyext (pi A UU p (pi a A bool) q (pi a A bool) H (pi a A (paths bool (p a) (q a))) l (list A)
       (paths bool (lany A p l) (lany A q l)))
   (lam A p q H l (ind l rfl (lam x t ih (rw (H x) (rw ih rfl))))))
 (elq uu-lamhole (pi l (list nat) (paths bool (lany nat (lam x (orb (nateqb x 0) false)) l)
                                                (lany nat (lam x (orb false (nateqb x 0))) l)))
   (lam l (trans (lanyext nat _ _ (lam x (orbfalse (nateqb x 0))) l) (lanyext nat _ _ (lam x rfl) l)))))
; the kernel keeps uu's own; uu2src's caller lays them
(: _ (bridge 'tnew (lof 'tnew)) _ (bridge 'tpin (lof 'tpin)) (bridge 'tpeep (lof 'tpeep)))

; --- the middle-insert lemmas, by induction on the front list: every step a conversion ---
(test
 (elq membmid
   (pi u nat w nat b nlist hu (paths bool (nateqb u w) false)
       a nlist hm (paths bool (memb u (lapp a b)) false)
        (paths bool (memb u (lapp a (ncons w b))) false))
   (by (intro u w b hu a) (induction a) (intro n) (induction n) (intro v hm) (exact (trans (cong (lam t (orb t (memb u b))) hu) hm))
     (intro k IH v hm)
     (exact (trans (cong (lam t (orb t (memb u (lapp (tpair k (pr2 v)) (ncons w b))))) (orbfalsel (nateqb u (pr1 v)) (memb u (lapp (tpair k (pr2 v)) b)) hm))
     (IH (pr2 v) (orbfalser (nateqb u (pr1 v)) (memb u (lapp (tpair k (pr2 v)) b)) hm))))))
 (elq nodupmid
   (pi w nat b nlist a nlist hm (paths bool (memb w (lapp a b)) false)
       hs (paths bool (nodupb (lapp a b)) true)
        (paths bool (nodupb (lapp a (ncons w b))) true))
   (by (intro w b a) (induction a) (intro n) (induction n) (intro v hm hs) (exact (trans (cong (lam t (andb (negb t) (nodupb b))) hm) hs))
     (intro k IH v hm hs)
     (exact (trans (cong (lam t (andb (negb t) (nodupb (lapp (tpair k (pr2 v)) (ncons w b)))))
     (membmid (pr1 v) w b (trans (nateqbsymm (pr1 v) w) (orbfalsel (nateqb w (pr1 v)) (memb w (lapp (tpair k (pr2 v)) b)) hm))
     (tpair k (pr2 v)) (negbtrue _ (andbtruel _ _ hs))))
     (IH (pr2 v) (orbfalser (nateqb w (pr1 v)) (memb w (lapp (tpair k (pr2 v)) b)) hm) (andbtruer _ _ hs)))))))

; --- nfilt (the every-copy filter) and the maybe stack (ii1 empty, ii2 the survivor) ---
(test
 (defn nfilt (pi w nat l nlist nlist)
   (lam w l ((nat_rect (lam q (pi v (nvec q) nlist))
             (lam v nnil)
             (lam k IH v (bool_rect (lam x nlist)
                      (IH (pr2 v))
                      (ncons (pr1 v) (IH (pr2 v)))
                      (nateqb w (pr1 v))))
             (pr1 l)) (pr2 l))))
 (defn mstk UU (coprod unit stk)))

; --- the kernel refuses: ill-typed terms scare; the help cell catches them ---
(hear (p \ e \ peep HELPC () 0 @ h (h ? (h p e) 0)))
(test
 ('rejected = rejects (z \ defn uu-bad1 (paths nat 1 2) (idpath 1)))
 ; an obligation is checked and kept by no one: a false one refused, a cite of a true one unbound
 ('rejected = rejects (z \ defvc uu-vc-false (paths nat 1 2) (idpath 1)))
 (defvc uu-vc-true (paths nat 1 1) (idpath 1))
 (defcx uu-cx-vcs (z nat))
 ('rejected = rejects (z \ defvcs uu-vcs-bad 1 uu-cx-vcs (a nat) (paths nat a a) (idpath a) (paths nat a 0) (idpath a)))
 ('rejected = rejects (z \ defq uu-vc-cite (paths nat 1 1) uu-vc-true))
 ('rejected = rejects (z \ defn uu-bad2 (pi x nat nat) (lam x (succ y))))
 ('rejected = rejects (z \ defn uu-bad3 nat (lam x x)))
 ('rejected = rejects (z \ defn uu-bad4 (coprod nat bool) (ii1 true)))
 ('rejected = rejects (z \ defn uu-bad5 nat (let x (lam y y) x)))
 ('rejected = rejects (z \ defn uu-bad6 (pi x nat 5) (lam x x)))
 ; a name is pinned once: rebinding one under a sealed type's binder would prove empty
 (defn uu-once nat 0)
 (defq uu-once-q (pi x nat (paths nat uu-once 0)) (lam x (idpath 0)))
 ('rejected = rejects (z \ defn uu-once nat 1))
 ('rejected = rejects (z \ defq uu-once-bad (paths nat 1 0) (uu-once-q 0)))
 ('rejected = rejects (z \ defq uu-once nat 1))
 ('rejected = rejects (z \ defvc uu-once nat 1))
 ('rejected = rejects (z \ axm uu-once empty))
 ; nor does a refusal change what the name is
 ('rejected = rejects (z \ defn uu-once (pi A UU (pi a A A)) (lam A (lam a a))))
 ('rejected = rejects (z \ defn uu-once-fn nat (uu-once nat 3)))
 ('accepted = rejects (z \ defn uu-once-nat (paths nat uu-once 0) (idpath 0)))
 ; an argument whose value no codomain reads is still checked
 ('rejected = rejects (z \ defn uu-skip-bad nat (uu-skip (idpath 1))))
 ('rejected = rejects (z \ defn uu-skip-badp (total2 x nat bool) (tpair 0 7)))
 ('accepted = rejects (z \ defn uu-good (paths nat 2 2) (idpath 2))))

; universes: a type holds only smaller ones
(: univ-was (univ 1))
(test
 ('rejected = rejects (z \ defn uu-uu0 (UU 0) (UU 0)))
 ('accepted = rejects (z \ defn uu-uu01 (UU 1) (UU 0)))
 ; a cite takes fresh levels: uidf applies at its own type, a level up
 (defn uidf (pi T UU x T T) (lam T x x))
 ('accepted = rejects (z \ defn uidf-self (pi T UU x T T) (uidf (pi T UU x T T) uidf))))
(univ univ-was)
; levels: a definition's constraints are its own graph, the least levels none under zero
(: ufresh (uu 'ufresh) ule (uu 'ule) ucommit (uu 'ucommit) ureset (uu 'ureset))
(test
 (: a (ufresh 0) ('rejected = rejects (z \ (ureset 'uu-lv-old, ule a 1, ucommit 'uu-lv-old))))
 ('accepted = rejects (z \ (ureset 'uu-lv-ok, ufresh 0 @ a (ufresh 0 @ b (ule ['lv (a 1) 1] b, ule b 1, ucommit 'uu-lv-ok)))))
 ('rejected = rejects (z \ (ureset 'uu-lv-no, ufresh 0 @ a (ufresh 0 @ b (ule ['lv (a 1) 1] b, ule b 0, ucommit 'uu-lv-no))))))
; --- conv in pairs: a mixed-up env or de bruijn level would accept a bad proof
; --- silently. each negative needs its accepted twin ---
(test
 ('accepted = rejects (z \ defn uu-cv1 (pi x nat (paths nat x x))
                       (the (pi x nat (paths nat x x)) (lam x (idpath x)))))
 ('rejected = rejects (z \ defn uu-cv2 (pi x nat (paths nat x (succ x)))
                       (the (pi x nat (paths nat x x)) (lam x (idpath x)))))
; nested binders: the two shapes differ only by which fresh neutral each closure got
 ('accepted = rejects (z \ defn uu-cv3 (pi x nat (pi y nat (paths nat x x)))
                       (the (pi x nat (pi y nat (paths nat x x))) (lam x (lam y (idpath x))))))
 ('rejected = rejects (z \ defn uu-cv4 (pi x nat (pi y nat (paths nat y y)))
                       (the (pi x nat (pi y nat (paths nat x x))) (lam x (lam y (idpath x))))))
; the sigma codomain (conv's sig branch is pi's twin)
 ('accepted = rejects (z \ defn uu-cv5 (total2 x nat (paths nat x x))
                       (the (total2 x nat (paths nat x x)) (tpair 0 (idpath 0)))))
 ('rejected = rejects (z \ defn uu-cv6 (total2 x nat (paths nat x (succ x)))
                       (the (total2 x nat (paths nat x x)) (tpair 0 (idpath 0)))))
 ; a constant codomain still has to be compared
 ('rejected = rejects (z \ defn uu-cv7 (pi x nat bool) (the (pi x nat nat) (lam x x)))))
(hear test-strict)
; a run of obligations, each its own theorem, under the context and the binders
(test (defvcs uu-vcs 1 uu-cx-vcs (a nat) (paths nat a a) (idpath a) (paths nat z z) (idpath z)))

; --- bdec splits a bool goal on its atoms; noconf refutes a path between constructors ---
(test
 (elq uu-bd1 (pi a bool b bool h (paths bool (andb a b) true) (paths bool (orb b (negb a)) true)) (lam a b h (bdec h)))
 (elq uu-bd2 (pi a bool b bool h (paths bool (andb a b) true) h2 (paths bool b false) empty) (lam a b h h2 (bdec h h2)))
 (elq uu-bd3 (pi a bool b bool c bool h (paths bool (andb a (andb b c)) true) (paths bool (andb c a) true))
   (lam a b c h (bdec (andbtruer _ _ h) (andbtruel _ _ h))))
 (elq uu-bd4 (pi x nat l (list nat) m (list nat) h (paths bool (orb (lmem x l) (lmem x m)) true) hl (paths bool (lmem x l) false)
       (paths bool (lmem x m) true))
   (lam x l m h hl (bdec h hl)))
 (elq uu-bd5 (pi b bool h (paths bool (negb b) true) (paths bool b false)) (lam b h (bdec h)))
 ('el-bdec-false = trap (_ \ elq uu-bd6 (pi a bool b bool h (paths bool (orb a b) true) (paths bool a true)) (lam a b h (bdec h))) 0 (a \ b \ a))
 (elq uu-nc1 (pi L nat h (paths nat 0 (succ L)) empty) (lam L h (noconf h)))
 (elq uu-nc2 (pi h (paths bool true false) (paths nat 1 2)) (lam h (noconf h)))
 (elq uu-nc3 (pi x nat t (list nat) h (paths (list nat) (lcons nat x t) (lnil nat)) (paths nat x 0)) (lam x t h (noconf h)))
 ('el-noconf-same = trap (_ \ elq uu-nc4 (pi a nat b nat h (paths nat (succ a) (succ b)) empty) (lam a b h (noconf h))) 0 (a \ b \ a)))

; --- two uses of one name match by their operands first, and by their values where that fails ---
(test
 (defq uu-op-and (pi a bool b bool ha (paths bool a true) hb (paths bool b true) (paths bool (andb a b) true))
   (lam a b ha hb (transportf bool (lam q (paths bool (andb q b) true)) true a (pathsinv0 bool a true ha) hb)))
 ; andb true (andb x y) is andb x y, so the holes are x and y
 (elq uu-op1 (pi x bool y bool hx (paths bool x true) hy (paths bool y true) (paths bool (andb true (andb x y)) true))
   (lam x y hx hy (uu-op-and _ _ hx hy)))
 (defn uu-op-f (pi a nat b nat nat) (lam a b (add b a)))
 (defq uu-op-l (pi x nat (paths nat (uu-op-f x 1) (succ x))) (lam x (idpath (succ x))))
 ; the operands say x is y and then disagree: what they solved is forgotten, and x is succ y
 (elq uu-op2 (pi y nat (paths nat (uu-op-f y 2) (succ (succ y)))) (lam y (uu-op-l _))))

; --- an operand only a branch reads is worked out where the branch is taken: laid ahead, uu-lz1 takes 2 ** 60 steps ---
(test
 (defn uu-lz-t (pi n nat b bool bool)
   (lam n (nat_rect (lam q (pi b bool bool)) (lam b b) (lam j ih b (lif bool b true (andb (ih b) (ih (negb b))))) n)))
 (defq uu-lz1 (paths bool (uu-lz-t 60 true) true) (idpath true))
 (defn uu-lz-i (pi b bool x nat y nat nat) (lam b x y (bool_rect (lam q nat) x y b)))
 (3 = vof 0 '(uu-lz-i true (add 1 2) (add 5 5)))
 (10 = vof 0 '(uu-lz-i false (add 1 2) (add 5 5)))
 ('uu-idpath-mismatch = trap (_ \ defq uu-lz2 (paths nat (uu-lz-i false 3 (add 5 5)) 3) (idpath 3)) 0 (a \ b \ a)))
