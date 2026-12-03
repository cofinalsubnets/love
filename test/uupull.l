; test/uupull.l -- the conflictor slice of patch merge as uu proof terms: a slot holds a value or a
; clash of its base and a canonical rival set (test/uupatch.l's cins), and pull merges a patch into
; a tree of slots. rivals merge in either order, a pull is idempotent, a clash records the base
; and both rivals, a resolution undoes a pull, and a frontier is stable under an adjacent swap.
; loads after test/uupatch.l, whose cins, lcode and their laws it uses

; --- the conflictor: a slot holds a value or a clash of the base and its rival set ---
(test
 (defind slot () () (splain (sv nat) slot) (sclash (cbase nat crivals nlist) slot))
 (defn sloteqb (pi a slot b slot bool)
   (lam a b (slot_rect (lam q bool)
     (lam u (slot_rect (lam q bool) (lam v (nateqb u v)) (lam v vs false) b))
     (lam u us (slot_rect (lam q bool) (lam v false) (lam v vs (andb (nateqb u v) (nateqb (lcode us) (lcode vs)))) b))
     a)))
 (elq sloteqbrefl (pi s slot (paths bool (sloteqb s s) true))
   (by (intro s) (induction s) (intro u) (exact (nateqbrefl u))
     (intro u us) (change (paths bool (andb (nateqb u u) (nateqb (lcode us) (lcode us))) true))
     (rewrite (nateqbrefl u)) (exact (nateqbrefl (lcode us)))))
 (elq sloteqbtrue (pi a slot b slot e (paths bool (sloteqb a b) true) (paths slot a b))
   (by (intro a) (induction a)
     (intro u b) (induction b)
       (intro v e) (exact (cong (lam w (splain w)) (nateqbtopaths u v e)))
       (intro v vs e) (exact (fromempty (paths slot (splain u) (sclash v vs)) (nopathsfalsetotrue e)))
     (intro u us b) (induction b)
       (intro v e) (exact (fromempty (paths slot (sclash u us) (splain v)) (nopathsfalsetotrue e)))
       (intro v vs e)
       (exact (trans (cong (lam w (sclash w us)) (nateqbtopaths u v (andbtruel (nateqb u v) (nateqb (lcode us) (lcode vs)) e)))
                     (cong (lam z (sclash v z)) (lcode-inj us vs (nateqbtopaths (lcode us) (lcode vs)
                       (andbtruer (nateqb u v) (nateqb (lcode us) (lcode vs)) e))))))))
 ; one slot's merge: the old value takes the new, a settled one stays, two rivals open a clash
 ; and a rival on the clash's base joins it
 (defn merge1 (pi v slot o slot n slot slot)
   (lam v o n (bool_rect (lam c slot) n
     (bool_rect (lam c slot) v
       (slot_rect (lam q slot)
         (lam w (slot_rect (lam q slot) (lam a (slot_rect (lam q slot) (lam b (sclash a (cins b (ncons w nnil)))) (lam b bs v) n)) (lam a a2 v) o))
         (lam base rs (slot_rect (lam q slot) (lam a (slot_rect (lam q slot)
           (lam b (bool_rect (lam c slot) (sclash a (cins b rs)) v (nateqb base a))) (lam b bs v) n)) (lam a a2 v) o))
         v)
       (sloteqb v n))
     (sloteqb v o))))
 (defind spatch () () (mks (spk nat spa slot spb slot) spatch))
 (defn sk (pi p spatch nat) (lam p (spatch_rect (lam q nat) (lam k a b k) p)))
 (defn sa (pi p spatch slot) (lam p (spatch_rect (lam q slot) (lam k a b a) p)))
 (defn sb (pi p spatch slot) (lam p (spatch_rect (lam q slot) (lam k a b b) p)))
 (defn stree UU (pi k nat slot))
 ; pull merges a patch's slot and leaves the rest
 (defn pull (pi t stree p spatch stree)
   (lam t p k (bool_rect (lam c slot) (merge1 (t (sk p)) (sa p) (sb p)) (t k) (nateqb k (sk p)))))
 (defn sinv (pi p spatch spatch) (lam p (mks (sk p) (sb p) (sa p))))
 (elq pullother (pi t stree p spatch k nat h (paths bool (nateqb k (sk p)) false) (paths slot (pull t p k) (t k)))
   (by (intro t p k h) (rewrite h) reflexivity))
 (elq pullat (pi t stree p spatch (paths slot (pull t p (sk p)) (merge1 (t (sk p)) (sa p) (sb p))))
   (by (intro t p) (rewrite (nateqbrefl (sk p))) reflexivity))
 (elq pullat0 (pi t stree p spatch k nat e (paths bool (nateqb k (sk p)) true) (paths slot (pull t p k) (merge1 (t (sk p)) (sa p) (sb p))))
   (by (intro t p k e) (rewrite e) reflexivity))
 ; different slots never interact
 (elq pullindepat (pi t stree p spatch q spatch h (paths bool (nateqb (sk p) (sk q)) false)
       (paths slot (pull (pull t p) q (sk p)) (pull (pull t q) p (sk p))))
   (by (intro t p q h) (simp h (nateqbrefl (sk p))) reflexivity))
 (elq pullindep (pi t stree p spatch q spatch h (paths bool (nateqb (sk p) (sk q)) false) k nat
       (paths slot (pull (pull t p) q k) (pull (pull t q) p k)))
   (by (intro t p q h k) (caseq (nateqb k (sk p)) e1)
     (exact (nateqbat (lam z (paths slot (pull (pull t p) q z) (pull (pull t q) p z))) k (sk p) e1 (pullindepat t p q h)))
     (caseq (nateqb k (sk q)) e2)
     (exact (nateqbat (lam z (paths slot (pull (pull t p) q z) (pull (pull t q) p z))) k (sk q) e2
       (sym (pullindepat t q p (trans (nateqbsymm (sk q) (sk p)) h)))))
     (simp e1 e2) reflexivity))
 ; --- merge1's five outcomes ---
 (elq mold (pi v slot o slot n slot e (paths bool (sloteqb v o) true) (paths slot (merge1 v o n) n))
   (by (intro v o n e) (rewrite e) reflexivity))
 (elq mkept (pi v slot o slot n slot e1 (paths bool (sloteqb v o) false) e2 (paths bool (sloteqb v n) true)
       (paths slot (merge1 v o n) v))
   (by (intro v o n e1 e2) (rewrite e1) (rewrite e2) reflexivity))
 (elq mopen (pi w nat a nat b nat e1 (paths bool (nateqb w a) false) e2 (paths bool (nateqb w b) false)
       (paths slot (merge1 (splain w) (splain a) (splain b)) (sclash a (cins b (ncons w nnil)))))
   (by (intro w a b e1 e2) (rewrite e1) (rewrite e2) reflexivity))
 (elq mjoin (pi base nat rs nlist a nat b nat e (paths bool (nateqb base a) true)
       (paths slot (merge1 (sclash base rs) (splain a) (splain b)) (sclash a (cins b rs))))
   (by (intro base rs a b e) (rewrite e) reflexivity))
 (elq mbreach (pi base nat rs nlist a nat b nat e (paths bool (nateqb base a) false)
       (paths slot (merge1 (sclash base rs) (splain a) (splain b)) (sclash base rs)))
   (by (intro base rs a b e) (rewrite e) reflexivity))

 ; --- (M1) two rivals of one base merge in either order, from any slot ---
 (defn mcomm (pi v slot a nat b nat c nat UU)
   (lam v a b c (paths slot (merge1 (merge1 v (splain a) (splain b)) (splain a) (splain c))
                            (merge1 (merge1 v (splain a) (splain c)) (splain a) (splain b)))))
 ; the slot at the base: each rival opens the clash the other joins
 (elq mcommbase (pi a nat b nat c nat hba (paths bool (nateqb b a) false) hca (paths bool (nateqb c a) false)
       hbc (paths bool (nateqb b c) false) hcb (paths bool (nateqb c b) false) (mcomm (splain a) a b c))
   (lam a b c hba hca hbc hcb
     (trans (trans (cong (lam s (merge1 s (splain a) (splain c))) (mold (splain a) (splain a) (splain b) (nateqbrefl a)))
                   (mopen b a c hba hbc))
       (trans (cong (lam z (sclash a z)) (cinscomm c b nnil))
         (sym (trans (cong (lam s (merge1 s (splain a) (splain b))) (mold (splain a) (splain a) (splain c) (nateqbrefl a)))
                     (mopen c a b hca hcb)))))))
 ; the slot already at one rival: the other opens the clash, which absorbs the first again
 (elq mcommrival (pi a nat b nat c nat hba (paths bool (nateqb b a) false) hbc (paths bool (nateqb b c) false)
       (mcomm (splain b) a b c))
   (lam a b c hba hbc
     (trans (trans (cong (lam s (merge1 s (splain a) (splain c))) (mkept (splain b) (splain a) (splain b) hba (nateqbrefl b)))
                   (mopen b a c hba hbc))
       (sym (trans (trans (cong (lam s (merge1 s (splain a) (splain b))) (mopen b a c hba hbc))
                          (mjoin a (cins c (ncons b nnil)) a b (nateqbrefl a)))
              (cong (lam z (sclash a z))
                (trans (cinscomm b c (ncons b nnil)) (cong (lam l (cins c l)) (cinsabsorb b nnil)))))))))
 ; a slot apart from all three: either order opens it to both
 (elq mcommfresh (pi w nat a nat b nat c nat hwa (paths bool (nateqb w a) false) hwb (paths bool (nateqb w b) false)
       hwc (paths bool (nateqb w c) false) (mcomm (splain w) a b c))
   (lam w a b c hwa hwb hwc
     (trans (trans (cong (lam s (merge1 s (splain a) (splain c))) (mopen w a b hwa hwb))
                   (mjoin a (cins b (ncons w nnil)) a c (nateqbrefl a)))
       (trans (cong (lam z (sclash a z)) (cinscomm c b (ncons w nnil)))
         (sym (trans (cong (lam s (merge1 s (splain a) (splain b))) (mopen w a c hwa hwc))
                     (mjoin a (cins c (ncons w nnil)) a b (nateqbrefl a))))))))
 (elq mcommjoin (pi base nat rs nlist a nat b nat c nat e (paths bool (nateqb base a) true) (mcomm (sclash base rs) a b c))
   (lam base rs a b c e
     (trans (trans (cong (lam s (merge1 s (splain a) (splain c))) (mjoin base rs a b e))
                   (mjoin a (cins b rs) a c (nateqbrefl a)))
       (trans (cong (lam z (sclash a z)) (cinscomm c b rs))
         (sym (trans (cong (lam s (merge1 s (splain a) (splain b))) (mjoin base rs a c e))
                     (mjoin a (cins c rs) a b (nateqbrefl a))))))))
 (elq mcommbreach (pi base nat rs nlist a nat b nat c nat e (paths bool (nateqb base a) false) (mcomm (sclash base rs) a b c))
   (lam base rs a b c e
     (trans (trans (cong (lam s (merge1 s (splain a) (splain c))) (mbreach base rs a b e)) (mbreach base rs a c e))
       (sym (trans (cong (lam s (merge1 s (splain a) (splain b))) (mbreach base rs a c e)) (mbreach base rs a b e))))))
 (elq merge1comm (pi v slot a nat b nat c nat hba (paths bool (nateqb b a) false) hca (paths bool (nateqb c a) false)
       (mcomm v a b c))
   (by (intro v) (induction v)
     (intro w a b c hba hca) (caseq (nateqb b c) ebc)
       (exact (nateqbat (lam z (mcomm (splain w) a z c)) b c ebc
         (idpath (merge1 (merge1 (splain w) (splain a) (splain c)) (splain a) (splain c)))))
       (caseq (nateqb w a) ewa)
         (exact (nateqbat (lam z (mcomm (splain z) a b c)) w a ewa (mcommbase a b c hba hca ebc (trans (nateqbsymm c b) ebc))))
         (caseq (nateqb w b) ewb)
           (exact (nateqbat (lam z (mcomm (splain z) a b c)) w b ewb (mcommrival a b c hba ebc)))
           (caseq (nateqb w c) ewc)
             (exact (nateqbat (lam z (mcomm (splain z) a b c)) w c ewc
               (sym (mcommrival a c b hca (trans (nateqbsymm c b) ebc)))))
             (exact (mcommfresh w a b c ewa ewb ewc))
     (intro base rs a b c hba hca) (caseq (nateqb base a) e)
       (exact (mcommjoin base rs a b c e))
       (exact (mcommbreach base rs a b c e))))
 (elq pullmergecomm (pi t stree k nat a nat b nat c nat hba (paths bool (nateqb b a) false) hca (paths bool (nateqb c a) false) j nat
       (paths slot (pull (pull t (mks k (splain a) (splain b))) (mks k (splain a) (splain c)) j)
                   (pull (pull t (mks k (splain a) (splain c))) (mks k (splain a) (splain b)) j)))
   (by (intro t k a b c hba hca j) (caseq (nateqb j k) e)
     (exact (nateqbat (lam z (paths slot (pull (pull t (mks k (splain a) (splain b))) (mks k (splain a) (splain c)) z)
                                         (pull (pull t (mks k (splain a) (splain c))) (mks k (splain a) (splain b)) z)))
       j k e
       (trans (trans (pullat (pull t (mks k (splain a) (splain b))) (mks k (splain a) (splain c)))
                     (cong (lam s (merge1 s (splain a) (splain c))) (pullat t (mks k (splain a) (splain b)))))
         (trans (merge1comm (t k) a b c hba hca)
           (sym (trans (pullat (pull t (mks k (splain a) (splain c))) (mks k (splain a) (splain b)))
                       (cong (lam s (merge1 s (splain a) (splain b))) (pullat t (mks k (splain a) (splain c))))))))))
     (exact (trans (trans (pullother (pull t (mks k (splain a) (splain b))) (mks k (splain a) (splain c)) j e)
                          (pullother t (mks k (splain a) (splain b)) j e))
              (sym (trans (pullother (pull t (mks k (splain a) (splain c))) (mks k (splain a) (splain b)) j e)
                          (pullother t (mks k (splain a) (splain c)) j e)))))))

 ; --- (M2) pulling is idempotent ---
 (elq mnew (pi o slot n slot (paths slot (merge1 n o n) n))
   (by (intro o n) (caseq (sloteqb n o) e)
     (exact (mold n o n e)) (exact (mkept n o n e (sloteqbrefl n)))))
 (elq midemopen (pi v slot o slot n slot e1 (paths bool (sloteqb v o) false) e2 (paths bool (sloteqb v n) false)
       (paths slot (merge1 (merge1 v o n) o n) (merge1 v o n)))
   (by (intro v) (induction v)
     (intro w o) (induction o)
       (intro a n) (induction n)
         (intro b e1 e2)
         (exact (trans (trans (cong (lam s (merge1 s (splain a) (splain b))) (mopen w a b e1 e2))
                              (mjoin a (cins b (ncons w nnil)) a b (nateqbrefl a)))
                  (trans (cong (lam z (sclash a z)) (cinsabsorb b (ncons w nnil))) (sym (mopen w a b e1 e2)))))
         (intro b bs e1 e2) (simp e1 e2) reflexivity
       (intro a as n e1 e2) (simp e1 e2) reflexivity
     (intro base rs o) (induction o)
       (intro a n) (induction n)
         (intro b e1 e2) (caseq (nateqb base a) e)
           (exact (trans (trans (cong (lam s (merge1 s (splain a) (splain b))) (mjoin base rs a b e))
                                (mjoin a (cins b rs) a b (nateqbrefl a)))
                    (trans (cong (lam z (sclash a z)) (cinsabsorb b rs)) (sym (mjoin base rs a b e)))))
           (exact (cong (lam s (merge1 s (splain a) (splain b))) (mbreach base rs a b e)))
         (intro b bs e1 e2) (simp e1 e2) reflexivity
       (intro a as n e1 e2) (simp e1 e2) reflexivity))
 (elq merge1idem (pi v slot o slot n slot (paths slot (merge1 (merge1 v o n) o n) (merge1 v o n)))
   (by (intro v o n) (caseq (sloteqb v o) e1)
     (exact (trans (cong (lam s (merge1 s o n)) (mold v o n e1)) (trans (mnew o n) (sym (mold v o n e1)))))
     (caseq (sloteqb v n) e2)
       (exact (cong (lam s (merge1 s o n)) (mkept v o n e1 e2)))
       (exact (midemopen v o n e1 e2))))
 (elq pullidem (pi t stree p spatch k nat (paths slot (pull (pull t p) p k) (pull t p k)))
   (by (intro t p k) (caseq (nateqb k (sk p)) e)
     (exact (nateqbat (lam z (paths slot (pull (pull t p) p z) (pull t p z))) k (sk p) e
       (trans (trans (pullat (pull t p) p) (cong (lam s (merge1 s (sa p) (sb p))) (pullat t p)))
         (trans (merge1idem (t (sk p)) (sa p) (sb p)) (sym (pullat t p))))))
     (exact (trans (trans (pullother (pull t p) p k e) (pullother t p k e)) (sym (pullother t p k e))))))
 ; --- (M3) a conflict records the base and both rivals ---
 (elq pullrecords (pi t stree k nat a nat b nat c nat ht (paths slot (t k) (splain a))
       hba (paths bool (nateqb b a) false) hbc (paths bool (nateqb b c) false)
       (paths slot (pull (pull t (mks k (splain a) (splain b))) (mks k (splain a) (splain c)) k)
                   (sclash a (cins c (ncons b nnil)))))
   (lam t k a b c ht hba hbc
     (trans (pullat (pull t (mks k (splain a) (splain b))) (mks k (splain a) (splain c)))
       (trans (cong (lam s (merge1 s (splain a) (splain c)))
                (trans (pullat t (mks k (splain a) (splain b)))
                  (trans (cong (lam s (merge1 s (splain a) (splain b))) ht)
                         (mold (splain a) (splain a) (splain b) (nateqbrefl a)))))
              (mopen b a c hba hbc)))))

 ; --- (M5) a resolution is just a patch ---
 (elq merge1resolve (pi o slot n slot (paths slot (merge1 (merge1 o o n) n o) o))
   (lam o n (trans (cong (lam s (merge1 s n o)) (mold o o n (sloteqbrefl o))) (mold n n o (sloteqbrefl n)))))
 (elq resolveroundtrip (pi t stree p spatch ht (paths slot (t (sk p)) (sa p)) k nat
       (paths slot (pull (pull t p) (sinv p) k) (t k)))
   (by (intro t p ht k) (caseq (nateqb k (sk p)) e)
     (exact (nateqbat (lam z (paths slot (pull (pull t p) (sinv p) z) (t z))) k (sk p) e
       (trans (trans (pullat (pull t p) (sinv p)) (cong (lam s (merge1 s (sb p) (sa p))) (pullat t p)))
         (trans (cong (lam s (merge1 (merge1 s (sa p) (sb p)) (sb p) (sa p))) ht)
           (trans (merge1resolve (sa p) (sb p)) (sym ht))))))
     (exact (trans (pullother (pull t p) (sinv p) k e) (pullother t p k e)))))

 ; --- (M4) a frontier is stable under any adjacent swap ---
 (elq pullext (pi t1 stree t2 stree p spatch h (pi k nat (paths slot (t1 k) (t2 k))) k nat
       (paths slot (pull t1 p k) (pull t2 p k)))
   (by (intro t1 t2 p h k) (caseq (nateqb k (sk p)) e)
     (exact (trans (pullat0 t1 p k e) (trans (cong (lam s (merge1 s (sa p) (sb p))) (h (sk p))) (sym (pullat0 t2 p k e)))))
     (exact (trans (pullother t1 p k e) (trans (h k) (sym (pullother t2 p k e)))))))
 (elq foldpullext (pi ps (list spatch) t1 stree t2 stree h (pi k nat (paths slot (t1 k) (t2 k))) k nat
       (paths slot (lfoldl spatch stree pull t1 ps k) (lfoldl spatch stree pull t2 ps k)))
   (by (intro ps) (induction ps)
     (intro t1 t2 h k) (exact (h k))
     (intro p rest IH t1 t2 h k) (exact (IH (pull t1 p) (pull t2 p) (pullext t1 t2 p h) k))))
 (elq spatcheta (pi p spatch (paths spatch p (mks (sk p) (sa p) (sb p))))
   (by (intro p) (induction p) (intro k a b) reflexivity))
 ; pull_merge_comm with the rivals read off the patches
 (elq pullrivals (pi t stree p spatch q spatch a nat b nat c nat hk (paths bool (nateqb (sk p) (sk q)) true)
       hap (paths slot (sa p) (splain a)) hbp (paths slot (sb p) (splain b))
       haq (paths slot (sa q) (splain a)) hbq (paths slot (sb q) (splain c))
       hba (paths bool (nateqb b a) false) hca (paths bool (nateqb c a) false) j nat
       (paths slot (pull (pull t p) q j) (pull (pull t q) p j)))
   (lam t p q a b c hk hap hbp haq hbq hba hca j
     (rw (sym (trans (spatcheta p) (trans (cong (lam x (mks (sk p) x (sb p))) hap) (cong (lam y (mks (sk p) (splain a) y)) hbp))))
       (rw (sym (trans (spatcheta q) (trans (cong (lam kk (mks kk (sa q) (sb q))) (sym (nateqbtopaths (sk p) (sk q) hk)))
             (trans (cong (lam x (mks (sk p) x (sb q))) haq) (cong (lam y (mks (sk p) (splain a) y)) hbq)))))
         (pullmergecomm t (sk p) a b c hba hca j)))))
 ; independent or rival, an adjacent swap never changes the merged tree
 (defn swapok (pi p spatch q spatch UU)
   (lam p q (coprod (paths bool (nateqb (sk p) (sk q)) false)
     (total2 a nat (total2 b nat (total2 c nat
       (total2 h1 (paths slot (sa p) (splain a)) (total2 h2 (paths slot (sb p) (splain b))
       (total2 h3 (paths slot (sa q) (splain a)) (total2 h4 (paths slot (sb q) (splain c))
       (total2 h5 (paths bool (nateqb b a) false) (paths bool (nateqb c a) false))))))))))))
 (elq pullswap (pi t stree p spatch q spatch w (swapok p q) k nat (paths slot (pull (pull t p) q k) (pull (pull t q) p k)))
   (by (intro t p q w k) (case w h x)
     (exact (pullindep t p q x k))
     (caseq (nateqb (sk p) (sk q)) e)
       (exact (pullrivals t p q (pr1 x) (pr1 (pr2 x)) (pr1 (pr2 (pr2 x))) e
         (pr1 (pr2 (pr2 (pr2 x)))) (pr1 (pr2 (pr2 (pr2 (pr2 x))))) (pr1 (pr2 (pr2 (pr2 (pr2 (pr2 x))))))
         (pr1 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 x))))))) (pr1 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 x))))))))
         (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 (pr2 x)))))))) k))
       (exact (pullindep t p q e k))))
 (elq pullfoldswap (pi pre (list spatch) p spatch q spatch post (list spatch) t stree w (swapok p q) k nat
       (paths slot (lfoldl spatch stree pull t (lcat spatch pre (lcons spatch p (lcons spatch q post))) k)
                   (lfoldl spatch stree pull t (lcat spatch pre (lcons spatch q (lcons spatch p post))) k)))
   (lam pre p q post t w k
     (trans (cong (lam f (f k)) (lfoldlcat spatch stree pull pre (lcons spatch p (lcons spatch q post)) t))
       (trans (foldpullext post (pull (pull (lfoldl spatch stree pull t pre) p) q) (pull (pull (lfoldl spatch stree pull t pre) q) p)
                (pullswap (lfoldl spatch stree pull t pre) p q w) k)
         (sym (cong (lam f (f k)) (lfoldlcat spatch stree pull pre (lcons spatch q (lcons spatch p post)) t))))))))
