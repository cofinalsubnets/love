; test/proof/uu/ring.l -- what nlin leaves to the kernel: a nat expression of + and * read as a qexp
; over its atoms, its normal form a list of terms, each a coefficient and a monomial's exponents, and
; pnormsound: the expression is its normal form's sum. a monomial reads back the same however it
; was reached, so lin takes it as one atom
(test
 (defind qexp () () (qvar (i nat) qexp) (qnum (n nat) qexp) (qadd (a qexp b qexp) qexp) (qmul (a qexp b qexp) qexp))
 (defn qeval (pi env (list nat) e qexp nat)
   (lam env e (qexp_rect (lam q nat) (lam i (lnth env i)) (lam n n) (lam a A b B (add A B)) (lam a A b B (mul A B)) e)))
 ; b ** k, the power built so that b ** 1 is b on the nose
 (defn npow (pi b nat k nat nat) (lam b k (nat_rect (lam q nat) 1 (lam j r (mul r b)) k)))
 ; a monomial: env's atoms to the exponents in m, the first atom outermost, an absent one no factor
 (defn mval (pi env (list nat) m (list nat) nat)
   (lam env m (lrec nat (lam q (pi env (list nat) nat)) (lam env 1)
     (lam k t ih (lam env (nat_rect (lam q nat) (ih (ltl env)) (lam j r (mul (ih (ltl env)) (npow (lnth env 0) (succ j)))) k))) m env)))
 (defind pterm () () (pt (c nat m (list nat)) pterm))
 (defn ptv (pi env (list nat) t pterm nat) (lam env t (pterm_rect (lam q nat) (lam c m (mul c (mval env m))) t)))
 (defn pev (pi env (list nat) p (list pterm) nat)
   (lam env p (lrec pterm (lam q nat) 0 (lam t u ih (add (ptv env t) ih)) p)))
 (defn ptmul (pi t pterm u pterm pterm)
   (lam t u (pterm_rect (lam q pterm) (lam c m (pterm_rect (lam q pterm) (lam d k (pt (mul c d) (fadd m k))) u)) t)))
 (defn pmulp (pi p (list pterm) r (list pterm) (list pterm))
   (lam p r (lrec pterm (lam q (list pterm)) (lnil pterm)
     (lam t u ih (lcat pterm (lmap pterm pterm (lam s (ptmul t s)) r) ih)) p)))
 (defn pnorm (pi e qexp (list pterm))
   (lam e (qexp_rect (lam q (list pterm))
     (lam i (lcons pterm (pt 1 (funit i)) (lnil pterm)))
     (lam n (lcons pterm (pt n (lnil nat)) (lnil pterm)))
     (lam a A b B (lcat pterm A B))
     (lam a A b B (pmulp A B)) e)))
 (6 = vof 0 '(qeval (lcons nat 2 (lcons nat 3 (lnil nat))) (qmul (qvar 0) (qvar 1))))
 (35 = vof 0 '(pev (lcons nat 2 (lcons nat 3 (lnil nat))) (pnorm (qmul (qadd (qvar 0) (qnum 5)) (qadd (qvar 1) (qvar 0)))))))

; the monoid shuffles, then each operation's value
(test
 (elq natmulrot (pi p nat q nat r nat (paths nat (mul (mul p q) r) (mul (mul p r) q)))
   (lam p q r (trans (natmultassoc p q r) (trans (cong (lam w (mul p w)) (natmultcomm q r)) (sym (natmultassoc p r q))))))
 (elq natmul4 (pi a nat b nat c nat d nat (paths nat (mul (mul a b) (mul c d)) (mul (mul a c) (mul b d))))
   (lam a b c d (trans (sym (natmultassoc (mul a b) c d))
     (trans (cong (lam w (mul w d)) (natmulrot a b c)) (natmultassoc (mul a c) b d)))))
 (elq npowadd (pi x nat a nat b nat (paths nat (npow x (add a b)) (mul (npow x a) (npow x b))))
   (lam x a b (ind a rfl
     (lam k ih (trans (cong (lam w (mul w x)) ih) (natmulrot (npow x k) (npow x b) x))))))
 (elq mvalcons (pi env (list nat) k nat t (list nat) (paths nat (mval env (lcons nat k t)) (mul (mval (ltl env) t) (npow (lnth env 0) k))))
   (lam env k t (ind k (sym (natmultr1 (mval (ltl env) t))) (lam j r rfl))))
 (elq mvalfadd (pi m (list nat) k (list nat) env (list nat) (paths nat (mval env (fadd m k)) (mul (mval env m) (mval env k))))
   (lam m (ind m (lam k env rfl)
     (lam a t ih (lam k (ind k (lam env (sym (natmultr1 (mval env (lcons nat a t)))))
       (lam b u r (lam env (trans (mvalcons env (add a b) (fadd t u))
         (trans (cong (lam w (mul (mval (ltl env) (fadd t u)) w)) (npowadd (lnth env 0) a b))
         (trans (cong (lam w (mul w (mul (npow (lnth env 0) a) (npow (lnth env 0) b)))) (ih u (ltl env)))
         (trans (natmul4 (mval (ltl env) t) (mval (ltl env) u) (npow (lnth env 0) a) (npow (lnth env 0) b))
           (sym (trans (cong (lam w (mul w (mval env (lcons nat b u)))) (mvalcons env a t))
                       (cong (lam w (mul (mul (mval (ltl env) t) (npow (lnth env 0) a)) w)) (mvalcons env b u))))))))))))))))
 (elq mvalunit (pi i nat env (list nat) (paths nat (mval env (funit i)) (lnth env i)))
   (lam i (ind i (lam env rfl)
     (lam k ih (lam env (trans (ih (ltl env)) (sym (lnthtl env k))))))))
 (elq pevcat (pi env (list nat) p (list pterm) r (list pterm) (paths nat (pev env (lcat pterm p r)) (add (pev env p) (pev env r))))
   (lam env p r (ind p rfl (lam t u ih (lin ih)))))
 (elq ptmulval (pi env (list nat) t pterm u pterm (paths nat (ptv env (ptmul t u)) (mul (ptv env t) (ptv env u))))
   (lam env t u (ind t (lam c m (ind u (lam d k
     (trans (cong (lam w (mul (mul c d) w)) (mvalfadd m k env)) (natmul4 c d (mval env m) (mval env k)))))))))
 (elq pevmap (pi env (list nat) t pterm r (list pterm)
       (paths nat (pev env (lmap pterm pterm (lam s (ptmul t s)) r)) (mul (ptv env t) (pev env r))))
   (lam env t r (ind r (sym (natmultn0 (ptv env t)))
     (lam u v ih (trans (cong (lam w (add w (pev env (lmap pterm pterm (lam s (ptmul t s)) v)))) (ptmulval env t u))
       (trans (cong (lam w (add (mul (ptv env t) (ptv env u)) w)) ih)
         (sym (natldistr (ptv env u) (pev env v) (ptv env t)))))))))
 (elq pevmul (pi env (list nat) p (list pterm) r (list pterm) (paths nat (pev env (pmulp p r)) (mul (pev env p) (pev env r))))
   (lam env p r (ind p rfl
     (lam t u ih (trans (pevcat env (lmap pterm pterm (lam s (ptmul t s)) r) (pmulp u r))
       (trans (cong (lam w (add w (pev env (pmulp u r)))) (pevmap env t r))
         (trans (cong (lam w (add (mul (ptv env t) (pev env r)) w)) ih)
           (sym (natrdistr (ptv env t) (pev env u) (pev env r))))))))))
 (elq pnormsound (pi env (list nat) e qexp (paths nat (qeval env e) (pev env (pnorm e))))
   (lam env e (ind e
     (lam i (lin (mvalunit i env)))
     (lam n lin)
     (lam a A b B (trans (cong (lam w (add w (qeval env b))) A)
       (trans (cong (lam w (add (pev env (pnorm a)) w)) B) (sym (pevcat env (pnorm a) (pnorm b))))))
     (lam a A b B (trans (cong (lam w (mul w (qeval env b))) A)
       (trans (cong (lam w (mul (pev env (pnorm a)) w)) B) (sym (pevmul env (pnorm a) (pnorm b))))))))))


; nlin: lin with each product's ring normal form as a fact
(test
 (elq nlin-t1 (pi x nat y nat (paths nat (mul x y) (mul y x))) (lam x y nlin))
 (elq nlin-t2 (pi x nat (paths nat (mul (add x 1) (add x 1)) (add (add (mul x x) (mul 2 x)) 1))) (lam x nlin))
 (elq nlin-t3 (pi x nat y nat z nat h (paths nat (mul x y) z) (paths nat (mul (mul y x) 2) (add z z))) (lam x y z h (nlin h)))
 (elq nlin-t4 (pi a nat b nat c nat (paths nat (mul (add a b) c) (add (mul c b) (mul a c)))) (lam a b c nlin)))

(puts "ring: ok") (putc 10)
