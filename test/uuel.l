; test/uuel.l -- uu's elaborator and tactics (src/apps/uu.l): each tactic proves a goal it fits
; through defq, and on one it does not fails with its own scare. a wrong term reaches the kernel,
; which refuses it: a tactic adds no trust
(: (tl-why th) (trap th 0 (a \ b \ a))
   (tl-has t x) (t = x || (two? t && (tl-has <t x || tl-has >t x))))

; intro, exact, assumption, and a lemma held under the rest
(test
 (elq 'tl-id '(pi A UU x A A) '(by (intro A x) assumption))
 ('(lam A (lam x x)) = ELT 'tl-id)
 (elq 'tl-k '(pi A UU B UU x A y B A) '(by (intro A B x y) (exact x)))
 (elq 'tl-have '(pi A UU x A A) '(by (intro A x) (have y A) assumption assumption))
 ('(lam A (lam x (let y (the A x) y))) = ELT 'tl-have)
 ('tac-intro-needs-pi = tl-why (_ \ elq 'tl-no1 '(paths nat 0 0) '(by (intro x) reflexivity)))
 ('tac-intro-shadows = tl-why (_ \ elq 'tl-no2 '(pi A UU x A A) '(by (intro A A) assumption)))
 ('tac-assumption = tl-why (_ \ elq 'tl-no3 '(pi A UU B UU x A B) '(by (intro A B x) assumption))))

; paths: reflexivity up to computation, symmetry, change
(test
 (elq 'tl-refl '(paths nat (add 2 1) 3) '(by reflexivity))
 ('(idpath (the nat 3)) = ELT 'tl-refl)
 (elq 'tl-sym '(pi a nat b nat e (paths nat a b) (paths nat b a)) '(by (intro a b e) symmetry (exact e)))
 (elq 'tl-chg '(paths nat (succ 1) 2) '(by (change (paths nat 2 2)) reflexivity))
 ('tac-refl-differs = tl-why (_ \ elq 'tl-no4 '(paths nat 1 2) '(by reflexivity)))
 ('tac-refl-needs-paths = tl-why (_ \ elq 'tl-no5 'nat '(by reflexivity)))
 ('tac-change-differs = tl-why (_ \ elq 'tl-no6 '(paths nat 1 1) '(by (change (paths nat 1 2)) reflexivity))))

; sums and pairs
(test
 (elq 'tl-left '(coprod nat empty) '(by left (exact 3)))
 (elq 'tl-right '(coprod empty nat) '(by right (exact 3)))
 (elq 'tl-ex '(total2 n nat (paths nat n 3)) '(by (exists 3) reflexivity))
 ('tac-side-needs-coprod = tl-why (_ \ elq 'tl-no7 'nat '(by left)))
 ('tac-exists-needs-total2 = tl-why (_ \ elq 'tl-no8 'nat '(by (exists 3)))))

; apply: operands found by unifying with the goal, the rest left as goals
(test
 (elq 'tl-ap '(pi a nat b nat e (paths nat a b) (paths nat b a)) '(by (intro a b e) (apply pathsinv0) (exact e)))
 ('(lam a (lam b (lam e (pathsinv0 nat a b e)))) = ELT 'tl-ap)
 (elq 'tl-ap2 '(pi a nat b nat e (paths nat a b) (paths nat b a)) '(by (intro a b e) (apply (pathsinv0 nat _ _ e))))
 (elq 'tl-ap3 '(pi a nat b nat c nat e (paths nat a b) f (paths nat b c) (paths nat a c))
   '(by (intro a b c e f) (apply (pathscomp0 _ _ b)) (exact e) (exact f)))
 ('tac-apply-mismatch = tl-why (_ \ elq 'tl-no9 'nat '(by (apply pathsinv0))))
 ; pathscomp0's middle point is read by both its paths: neither can be a goal alone
 ('tac-apply-dependent = tl-why (_ \ elq 'tl-no10 '(pi a nat c nat (paths nat a c)) '(by (intro a c) (apply pathscomp0)))))

; revert lays a hypothesis back in the goal: a vector by induction on its length over every tail.
; induction on a path to a hypothesis abstracts both
(test
 (defn tl-vec (pi n nat UU) (lam n (nat_rect (lam q UU) unit (lam k r (total2 h nat r)) n)))
 (defn tl-vlen (pi l (total2 n nat (tl-vec n)) nat)
   (lam l ((nat_rect (lam q (pi v (tl-vec q) nat)) (lam v 0) (lam k IH v (succ (IH (pr2 v)))) (pr1 l)) (pr2 l))))
 (elq 'tl-vlen1 '(pi l (total2 n nat (tl-vec n)) (paths nat (tl-vlen l) (pr1 l)))
   '(by (intro l) (induction l) (intro n v) (revert v) (induction n)
        (intro v) reflexivity (intro k IH v) (exact (cong (lam m (succ m)) (IH (pr2 v))))))
 ('tac-revert-needed = tl-why (_ \ elq 'tl-no31 '(pi A UU x A (paths A x x)) '(by (intro A x) (revert A) (intro B y) reflexivity)))
 ('tac-revert-name = tl-why (_ \ elq 'tl-no32 '(pi A UU x A (paths A x x)) '(by (intro A x) (revert z) reflexivity)))
 (elq 'tl-pind '(pi A UU a A b A e (paths A a b) (paths A b a)) '(by (intro A a b e) (induction e) reflexivity))
 (tl-has (ELT 'tl-pind) 'paths_rect)
 (elq 'tl-ptr '(pi A UU P (pi x A UU) a A b A e (paths A a b) p (P a) (P b))
   '(by (intro A P a b e p) (revert p) (induction e) (intro p) (exact p)))
 ('tac-induction-paths = tl-why (_ \ elq 'tl-no33 '(pi x nat e (paths nat 0 (succ x)) empty) '(by (intro x e) (induction e))))
 ; a recursor laid whole may name sym, trans and cong in its methods
 (elq 'tl-rsn '(pi n nat (paths nat n n))
   '(lam n (nat_rect (lam m (paths nat m m)) (trans (idpath 0) (idpath 0)) (lam k ih (cong (lam x (succ x)) ih)) n)))
 (elq 'tl-rsc '(pi A UU w (coprod A A) (paths (coprod A A) w w))
   '(lam A w (coprod_rect (lam c (paths (coprod A A) c c)) (lam a (sym (idpath (ii1 a)))) (lam b (trans (idpath (ii2 b)) (idpath (ii2 b)))) w)))
 ; a part whose type is not inferred takes the goal's: trans's middle point is open
 (elq 'tl-rsi '(pi A UU B UU a A b B (paths (total2 x A B) (tpair a b) (tpair a b)))
   '(lam A B a b (trans (idpath (tpair a b)) (sym (idpath (tpair a b))))))
 (elq 'tl-rsu '(pi u unit (paths unit u u)) '(lam u (unit_rect (lam v (paths unit v v)) (sym (idpath tt)) u)))
 (elq 'tl-rsp '(pi A UU a A b A e (paths A a b) (paths A b a))
   '(lam A a b e (paths_rect (lam y q (paths A y a)) (sym (idpath a)) e))))

; induction, by the kernel's recursors and a declared family's; a case kept as a path; rewrite
(test
 (elq 'tl-plusr0 '(pi n nat (paths nat (add n 0) n))
   '(by (intro n) (induction n) reflexivity (intro j ih) (rewrite ih) reflexivity))
 (elq 'tl-bool '(pi b bool (coprod (paths bool b true) (paths bool b false)))
   '(by (intro b) (thenl (induction b) ((left reflexivity) (right reflexivity)))))
 (elq 'tl-cop '(pi A UU B UU w (coprod A B) (coprod B A))
   '(by (intro A B w) (induction w) (intro a) right (exact a) (intro b) left (exact b)))
 (elq 'tl-empty '(pi e empty (paths nat 0 1)) '(by (intro e) (induction e)))
 (elq 'tl-sig '(pi v (total2 n nat (paths nat n n)) (paths nat (pr1 v) (pr1 v))) '(by (intro v) (induction v) (intro n t) reflexivity))
 (elq 'tl-case '(pi f (pi n nat bool) n nat (coprod (paths bool (f n) true) (paths bool (f n) false)))
   '(by (intro f n) (case (f n) h) left reflexivity right reflexivity))
 (elq 'tl-case2 '(pi f (pi n nat bool) n nat e (paths bool (f n) false) (paths nat (bool_rect (lam c nat) 1 0 (f n)) 0))
   '(by (intro f n e) (case (f n) h) (exact (absurd (nopathstruetofalse (trans (sym h) e)))) reflexivity))
 (elq 'tl-case3 '(pi A UU B UU w (coprod A B) (coprod B A)) '(by (intro A B w) (case w h x) right (exact x) left (exact x)))
 (elq 'tl-case4 '(pi w (coprod unit unit) (paths nat (coprod_rect (lam c nat) (lam u 1) (lam u 1) w) 1))
   '(by (intro w) (case w h u) reflexivity reflexivity))
 ('tac-case-type = tl-why (_ \ elq 'tl-no20 '(pi n nat (paths nat n n)) '(by (intro n) (case n h) reflexivity)))
 ('tac-case-name = tl-why (_ \ elq 'tl-no24 '(pi w (coprod unit unit) unit) '(by (intro w) (case w h) (exact tt) (exact tt))))
 ; split cases on the first recursor the goal is stuck on, under its pis and outside its lambdas
 (elq 'tl-split '(pi n nat (paths nat (coprod_rect (lam c nat) (lam a 2) (lam b 2) (natgthorleh n 3)) 2))
   '(by (intro n) (split h) reflexivity reflexivity))
 (elq 'tl-split2 '(pi w (coprod unit unit) e (paths nat (coprod_rect (lam c nat) (lam u 1) (lam u 1) w) 1) (paths nat 1 1))
   '(by (intro w) (split h u) (intro e) (exact e) (intro e) (exact e)))
 ('tac-split-none = tl-why (_ \ elq 'tl-no26 '(pi n nat (paths nat n n)) '(by (intro n) (split h) reflexivity)))
 (defind tl-list (A UU) () (tl-nil () (tl-list A)) (tl-cons (x A l (tl-list A)) (tl-list A)))
 (elq 'tl-lst '(pi A UU l (tl-list A) (coprod (paths (tl-list A) l (tl-nil A)) unit))
   '(by (intro A l) (induction l) left reflexivity (intro x t ih) right (exact tt)))
 (defind tl-ev () (n nat) (tl-ev0 () (tl-ev 0)) (tl-evs (n nat e (tl-ev n)) (tl-ev (succ (succ n)))))
 ('tac-induction-indexed = tl-why (_ \ elq 'tl-no11 '(pi e (tl-ev 2) unit) '(by (intro e) (induction e))))
 ('tac-induction-type = tl-why (_ \ elq 'tl-no12 '(pi A UU x A A) '(by (intro A x) (induction x))))
 ('tac-rewrite-nothing = tl-why (_ \ elq 'tl-no13 '(pi e (paths nat 1 2) (paths nat 3 3)) '(by (intro e) (rewrite e) reflexivity)))
 ('tac-rewrite-needs-paths = tl-why (_ \ elq 'tl-no14 '(pi n nat (paths nat n n)) '(by (intro n) (rewrite n) reflexivity)))
 ; simp rewrites by any of its paths while one applies, and none is no step
 (elq 'tl-simp '(pi a nat b nat e1 (paths nat b 3) e2 (paths nat a b) (paths nat (add a 1) 4))
   '(by (intro a b e1 e2) (simp e1 e2) reflexivity))
 (elq 'tl-simp0 '(paths nat 2 2) '(by (simp) reflexivity))
 ('uu-unbound = tl-why (_ \ elq 'tl-no23 '(paths nat 2 2) '(by (rewrite ()) reflexivity)))
 ('tac-refl-differs = tl-why (_ \ elq 'tl-no22 '(pi a nat e (paths nat a 1) (paths nat a 2)) '(by (intro a e) (simp e) reflexivity))))

; a recursor with a script in a method checks it by the motive; one without passes as laid
(test
 (elq 'tl-nrec '(pi n nat (paths nat (add n 0) n))
   '(lam n (nat_rect (lam q (paths nat (add q 0) q)) (by reflexivity) (lam j ih (by (rewrite ih) reflexivity)) n)))
 (elq 'tl-brec '(pi b bool (paths bool (negb (negb b)) b))
   '(lam b (bool_rect (lam c (paths bool (negb (negb c)) c)) (by reflexivity) (by reflexivity) b)))
 (elq 'tl-raw '(pi n nat nat) '(lam n (nat_rect (lam q nat) 0 (lam j ih ih) n)))
 ('(lam n (nat_rect (lam q nat) 0 (lam j (lam ih ih)) n)) = ELT 'tl-raw)
 ('tac-refl-differs = tl-why (_ \ elq 'tl-no21 '(pi b bool (paths bool (negb b) b))
   '(lam b (bool_rect (lam c (paths bool (negb c) c)) (by reflexivity) (by reflexivity) b)))))

; a script's goal reads back through a head only where the head's term checks: nlen folds on a list,
; never on a vector. a rewrite whose motive is ill typed fails, as the kernel would refuse it
(test
 (elq 'tl-unf '(pi v (nvec 1) l nlist (paths nat (add (pr1 v) (nlen l)) (add (pr1 v) (nlen l)))) '(by (intro v l) reflexivity))
 ('(lam v (lam l (idpath (the nat (add (pr1 v) (nlen l)))))) = ELT 'tl-unf)
 ; a recursor's method binders take their types from it, so a fold under one is checked too
 (elq 'tl-meth '(pi w (coprod nlist nlist) (paths nat (coprod_rect (lam c nat) (lam a (nlen a)) (lam b (nlen b)) w)
                                            (coprod_rect (lam c nat) (lam a (nlen a)) (lam b (nlen b)) w)))
   '(by (intro w) reflexivity))
 ; ..though a goal as written reads back as written
 ('(lam w (idpath (the nat (coprod_rect (lam c nat) (lam a (nlen a)) (lam b (nlen b)) w)))) = ELT 'tl-meth)
 ; past a rewrite the goal has no written form, and the fold under the binder is the check's
 (elq 'tl-meth2 '(pi w (coprod nlist nlist) n nat e (paths nat n 0)
                   (paths nat (add n (coprod_rect (lam c nat) (lam a (nlen a)) (lam b (nlen b)) w))
                              (add n (coprod_rect (lam c nat) (lam a (nlen a)) (lam b (nlen b)) w))))
   '(by (intro w n e) (rewrite e) reflexivity))
 (tl-has (ELT 'tl-meth2) '(lam ez3 (nlen ez3)))
 ('tac-motive = tl-why (_ \ elq 'tl-no25 '(pi n nat v (nvec n) e (paths nat n 1) (paths (nvec n) v v))
   '(by (intro n v e) (rewrite e) reflexivity))))

; tacticals, and a script with terms inside
(test
 (elq 'tl-or '(pi A UU x A A) '(by (intro A x) (orelse reflexivity assumption)))
 (elq 'tl-try '(pi A UU x A A) '(by (intro A x) (try reflexivity) assumption))
 (elq 'tl-rep '(coprod (coprod nat empty) empty) '(by (repeat left) (exact 0)))
 (elq 'tl-then '(pi b bool (coprod (paths bool b b) empty)) '(by (intro b) (then (then (induction b) left) reflexivity)))
 (elq 'tl-mix '(pi a nat b nat e (paths nat a b) (paths nat b a)) '(lam a b e (by (exact (sym e)))))
 ('tac-repeat-bound = tl-why (_ \ elq 'tl-no15 'nat '(by (repeat idtac) (exact 0))))
 ('tac-thenl-count = tl-why (_ \ elq 'tl-no16 '(pi b bool (paths bool b b)) '(by (intro b) (thenl (induction b) ((reflexivity))))))
 ('tac-unknown = tl-why (_ \ elq 'tl-no17 'nat '(by auto))))

; no script proves a false goal: what a tactic leaves open stays open, and a wrong term the
; elaborator passes on is the kernel's to refuse
(test
 ('tac-unsolved = tl-why (_ \ elq 'tl-no18 '(paths nat 0 1) '(by (repeat (orelse reflexivity (orelse assumption left))))))
 ('uu-idpath-mismatch = tl-why (_ \ elq 'tl-no19 '(paths nat 0 1) '(by (exact (idpath 0)))))
 (all (n \ peep GLOB n 0 == 0) '(tl-no1 tl-no4 tl-no9 tl-no13 tl-no18 tl-no19 tl-no21 tl-no22 tl-no23 tl-no24 tl-no25 tl-no26)))

; a refold matches by its pattern's holes alone: a script's hole for a family, applied to a
; successor and met in a goal it reads back, stays open and the script fails, where it once
; solved itself and spun. which operand fails first is unspecified
(test
 (elq 'tl-l4 '(pi P (pi n nat hProp) h (isaprop (pi n nat (pr1 (P (succ n))))) (isaprop (pi n nat (pr1 (P (succ n))))))
      '(by (intro P h) (exact h)))
 (elem (tl-why (_ \ elq 'tl-no27 '(pi Q (pi n nat hProp) k (isaprop (pi n nat (pr1 (Q (succ n))))) (isaprop (pi n nat (pr1 (Q (succ n))))))
                     '(by (intro Q k) (exact (tl-l4 _ k)))))
       '(el-hole el-stuck))
 (peep GLOB 'tl-no27 0 == 0))

; a hole applied to distinct binders is a pattern: it solves by abstracting them, so a family
; impred_isaprop needs is left to the goal. a solution naming a binder made after its hole is refused
(test
 (elq 'tl-pat1 '(pi X UU P (pi x X hProp) (isaprop (pi x X (pr1 (P x)))))
      '(by (intro X P) (exact (impred_isaprop X _ (lam x (pr2 (P x)))))))
 ('(lam X (lam P (impred_isaprop X (lam ez2 (pr1 (P ez2))) (lam x (pr2 (P x)))))) = ELT 'tl-pat1)
 (elq 'tl-pat2 '(pi X UU R (hrel X) (isaprop (pi x1 X x2 X (pr1 (R x1 x2)))))
      '(by (intro X R) (exact (impred_isaprop X _ (lam x1 (impred_isaprop X _ (lam x2 (pr2 (R x1 x2)))))))))
 (elq 'tl-kk '(pi A UU P (pi a A UU) h (pi a A (P a)) (pi a A (pi b A (P a))))
      '(by (intro A P h a b) (exact (h a))))
 (elem (tl-why (_ \ elq 'tl-no28 '(pi X UU Q (pi x X (pi y X UU)) k (pi x X (pi y X (Q x y))) (pi x X (pi y X (Q x y))))
                     '(by (intro X Q k) (exact (tl-kk X _ _)))))
       '(el-hole el-stuck))
 (peep GLOB 'tl-no28 0 == 0))

; caseq keeps the goal whole and gives each arm only the scrutinee's value: an arm's term about
; the scrutinee as it stands fits, where case would have laid the value in the goal
(test
 (elq 'tl-cq '(pi b bool P (pi x bool UU) t (pi e (paths bool b true) (P b)) f (pi e (paths bool b false) (P b)) (P b))
      '(by (intro b P t f) (caseq b e) (exact (t e)) (exact (f e))))
 (tl-why (_ \ elq 'tl-no30 '(pi b bool P (pi x bool UU) t (pi e (paths bool b true) (P b)) f (pi e (paths bool b false) (P b)) (P b))
               '(by (intro b P t f) (case b e) (exact (t e)) (exact (f e)))))
 (peep GLOB 'tl-no30 0 == 0)
 (elq 'tl-cq2 '(pi A UU B UU s (coprod A B) C UU f (pi a A h (paths (coprod A B) s (ii1 a)) C)
                 g (pi b B h (paths (coprod A B) s (ii2 b)) C) C)
      '(by (intro A B s C f g) (caseq s h x) (exact (f x h)) (exact (g x h)))))

; a goal keeps its written form: induction on a hypothesis abstracts it from the goal as written,
; not from its normal form, where add on a numeral has computed away
(test
 (elq 'tl-wmot '(pi x nat (paths nat (add 2 x) (succ (succ x))))
      '(by (intro x) (induction x) reflexivity (intro k IH) reflexivity))
 (tl-has (ELT 'tl-wmot) '(lam ez1 (paths nat (add 2 ez1) (succ (succ ez1))))))

; a lemma keeps its statement as written: a trans through it meets the middle as the lemma says it
(test
 (elq 'tl-wst '(pi y nat (paths nat (succ (succ y)) (succ (succ y))))
      '(by (intro y) (exact (trans (sym (tl-wmot y)) (tl-wmot y)))))
 (tl-has (ELT 'tl-wst) '(add 2 y)))
