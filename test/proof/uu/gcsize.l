; test/proof/uu/gcsize.l -- how big the major pool gets. N the nursery, M the pool, U its occupancy,
; K the step; the adversary promotes p words per minor, dead by the next major

; division by repeated succ: the remainder wraps at d, the quotient counts the wraps
(test
 (defn natmod (pi n nat d nat nat)
   (lam n d (nat_rect (lam q nat) 0 (lam k r (lif nat (nateqb (succ r) d) 0 (succ r))) n)))
 (defn natdiv (pi n nat d nat nat)
   (lam n d (nat_rect (lam q nat) 0 (lam k q (lif nat (nateqb (succ (natmod k d)) d) (succ q) q)) n)))
 ([3 2 0 7] = map (vof 0) '((natdiv 17 5) (natmod 17 5) (natdiv 7 0) (natmod 7 0)))
 (elq natdivmod (pi n nat d nat (paths nat (add (mul (natdiv n d) d) (natmod n d)) n))
   (lam n d (ind n rfl (lam k ih (ifb (nateqb (succ (natmod k d)) d)
     (lam e (lin ih (nateqbtopaths (succ (natmod k d)) d e)))
     (lam e (lin ih)))))))
 (elq natneqle (pi a nat b nat h (paths bool (natgtb a b) false) e (paths bool (nateqb a b) false)
       (paths bool (natgtb b a) true))
   (lam a (ind a (lam b (ind b (lam h e (absurd (nopathstruetofalse e))) (lam j r (lam h e rfl))))
     (lam k ih (lam b (ind b (lam h e (absurd (nopathstruetofalse h))) (lam j r (lam h e (ih j h e)))))))))
 (elq natmodlt (pi n nat d nat hd (paths bool (natgtb d 0) true) (paths bool (natgtb d (natmod n d)) true))
   (lam n d hd (ind n hd (lam k ih (ifb (nateqb (succ (natmod k d)) d)
     (lam e hd)
     (lam e (natneqle (succ (natmod k d)) d (lgt2le d (natmod k d) ih) e)))))))
 (elq natdivsucc (pi n nat d nat (paths bool (natgtb (natdiv n d) (natdiv (succ n) d)) false))
   (lam n d (ifb (nateqb (succ (natmod n d)) d) (lam e lin) (lam e (isreflnatleh (natdiv n d))))))
 (elq natdivplus (pi k nat a nat d nat (paths bool (natgtb (natdiv a d) (natdiv (add k a) d)) false))
   (lam k a d (ind k (isreflnatleh (natdiv a d))
     (lam j ih (istransnatleh (natdiv a d) (natdiv (add j a) d) (natdiv (succ (add j a)) d) ih (natdivsucc (add j a) d))))))
 (elq natdivmono (pi a nat b nat d nat h (paths bool (natgtb a b) false) (paths bool (natgtb (natdiv a d) (natdiv b d)) false))
   (lam a b d h (rw (natminusplusnmm b a h) (natdivplus (natminus b a) a d)))))

; --- the current policy: a major asks for room for the pool and a full nursery, never less
(test
 (defind st () () (mkst (n nat m nat u nat) st))
 (defn sN (pi s st nat) (lam s (st_rect (lam q nat) (lam n m u n) s)))
 (defn sM (pi s st nat) (lam s (st_rect (lam q nat) (lam n m u m) s)))
 (defn sU (pi s st nat) (lam s (st_rect (lam q nat) (lam n m u u) s)))
 (defcx gk (K nat) (hK (paths bool (natgtb K 0) true)))
 ; the pool lacks room for a nursery's promotion: please's forcing test
 (defn forced (pi s st bool) (lam s (natgtb (add (add (sU s) (sN s)) 16) (sM s))))
 ; an ask in whole steps
 (defn ceils (pi K nat w nat nat) (lam K w (mul (natdiv (natminus (add w K) 1) K) K)))
 (defn gneed (pi s st nat) (lam s (add (add (add (add (sU s) (sN s)) (add (sN s) 16)) (natdiv (add (sU s) (sN s)) 4)) 16)))
 (defn grown (pi K nat s st nat) (lam K s (natmax K (ceils K (gneed s)))))
 ; one collection: a major keeps the L live words, a minor promotes p
 (defn step (pi K nat L nat p nat s st st)
   (lam K L p s (lif st (forced s) (mkst (sN s) (grown K s) L) (mkst (sN s) (sM s) (add (sU s) p)))))
 (defn iter (pi n nat f (pi x st st) x st st)
   (lam n f x ((nat_rect (lam q (pi x st st)) (lam x x) (lam k r (lam x (r (f x)))) n) x)))
 (elq iteradd (pi a nat b nat f (pi x st st) x st (paths st (iter (add a b) f x) (iter b f (iter a f x))))
   (lam a b f (ind a (lam x rfl) (lam k ih (lam x (ih (f x)))))))
 (elq onelek (under gk (pi w nat (paths bool (natgtb 1 (add w K)) false))) (given gk (lam w (lin hK))))
 (elq ceilge (under gk (pi w nat (paths bool (natgtb w (ceils K w)) false)))
   (given gk (lam w (lin (natdivmod (natminus (add w K) 1) K) (natmodlt (natminus (add w K) 1) K hK)
     (natminusplusnmm (add w K) 1 (onelek K hK w))))))
 ; a major asks for more than the pool it collects
 (elq majorgrows (under gk (pi s st F (paths bool (forced s) true) (paths bool (natgtb (grown K s) (sM s)) true)))
   (given gk (lam s F (lin F (ceilge K hK (gneed s)) (natmaxgel (ceils K (gneed s)) K) (natmaxcomm (ceils K (gneed s)) K))))))

(puts "gcsize: ok") (putc 10)
