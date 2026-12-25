; test/proof/uu/fmsd.l -- test/uusound.l's `:` model is a fragment of test/proof/uu/form.l's: its
; terms map to forms, 0 and 1 to the integers, and the form run answers what the `:` run does, on
; every fuel and order. so the let law, the hoist and what boxset keeps hold of forms in it

; --- the map
(test
 (defn fmof (pi t sdtm fmtm)
   (lam t (sdtm_rect (lam q fmtm) (lam n (fmvar n)) (fmq (fdint zzero)) (lam x b B (fmlam x B)) (lam f F a A (fmapp F A))
     (lam r R (fmlet R)) (lam n v V r R (fmrow n V R)) (lam b B (fmend B)) t)))
 (defn fmofv (pi v sdval fmval) (lam v (sdval_rect (lam q fmval) (lam b (fmbv b)) (lam e x b (fvclo e x (fmof b))) v)))
 (defn fmofs (pi w sdslot fmslot) (lam w (sdslot_rect (lam q fmslot) fsempty (lam l (fsouter l)) (lam v (fsfull (fmofv v))) w)))
 (defn fmofl (pi s (list sdslot) (list fmslot)) (lam s (lmap sdslot fmslot fmofs s)))
 (defn fmofr (pi r sdres fmres) (lam r (sdres_rect (lam q fmres) (lam v s (frok (fmofv v) (fmofl s))) (lam n (frmiss n)) frfuel r))))

; --- the slots map along
(test
 (elq fmsdlen (pi s (list sdslot) (paths nat (llen fmslot (fmofl s)) (llen sdslot s)))
   (lam s (ind s rfl (lam x t ih (cong (lam w (succ w)) ih)))))
 (elq fmsdget (pi s (list sdslot) l nat (paths fmslot (fmget (fmofl s) l) (fmofs (sdget s l))))
   (lam s (ind s (lam l rfl) (lam x t ih (lam l (nind l rfl (lam j r (ih j))))))))
 (elq fmsdset (pi s (list sdslot) l nat w sdslot (paths (list fmslot) (fmset (fmofl s) l (fmofs w)) (fmofl (sdset s l w))))
   (lam s (ind s (lam l w rfl)
     (lam x t ih (lam l w (nind l rfl (lam j r (cong (lam z (lcons fmslot (fmofs x) z)) (ih j w)))))))))
 (elq fmsdnew (pi s (list sdslot) w sdslot (paths (list fmslot) (fmnew (fmofl s) (fmofs w)) (fmofl (sdnew s w))))
   (lam s (ind s (lam w rfl) (lam x t ih (lam w (cong (lam z (lcons fmslot (fmofs x) z)) (ih w)))))))
 ; the slot a name enters with
 (elq fmsdout (pi m nat (paths fmslot (nat_rect (lam q fmslot) fsempty (lam l r (fsouter l)) m)
                                    (fmofs (nat_rect (lam q sdslot) sdempty (lam l r (sdouter l)) m))))
   (lam m (nind m rfl (lam j r rfl))))
 (elq fmsdrdl (pi k nat s (list sdslot) n nat l nat (paths fmres (fmrdl k (fmofl s) n l) (fmofr (sdrdl k s n l))))
   (lam k (nind k (lam s n l rfl)
     (lam j ih (lam s n l (trans
       (cong (lam w (fmslot_rect (lam q fmres) (frmiss n) (lam m (fmrdl j (fmofl s) n m)) (lam v (frok v (fmofl s))) w)) (fmsdget s l))
       (ind (sdget s l) rfl (lam m (ih s n m)) (lam v rfl)))))))))

; --- entering a `:` and its lambda rows map along
(test
 (elq fmsdnames (pi r sdtm (paths (list nat) (fmnames (fmof r)) (sdnames r)))
   (lam r (ind r (lam n rfl) rfl (lam x b B rfl) (lam f F a A rfl) (lam r R rfl) (lam n v V r R (cong (lam w (lcons nat n w)) R)) (lam b B rfl))))
 (elq fmsdenter (pi e0 (list fmbnd) ns (list nat) e (list fmbnd) s (list sdslot) seen (list nat)
       (paths (total2 e2 (list fmbnd) (list fmslot)) (fmenter e0 e (fmofl s) seen ns)
              (tpair (pr1 (sdenter e0 e s seen ns)) (fmofl (pr2 (sdenter e0 e s seen ns))))))
   (lam e0 ns (ind ns (lam e s seen rfl)
     (lam n t ih (lam e s seen (ifb (lmem n seen)
       (lam h (ih e s seen))
       (lam h (trans (cong (lam L (fmenter e0 (lcons fmbnd (tpair n L) e) (fmnew (fmofl s) (nat_rect (lam q fmslot) fsempty (lam l r (fsouter l)) (fmlook e0 n))) (lcons nat n seen) t)) (fmsdlen s))
         (trans (cong (lam w (fmenter e0 (lcons fmbnd (tpair n (llen sdslot s)) e) (fmnew (fmofl s) w) (lcons nat n seen) t)) (fmsdout (sdlook e0 n)))
           (trans (cong (lam z (fmenter e0 (lcons fmbnd (tpair n (llen sdslot s)) e) z (lcons nat n seen) t))
                        (fmsdnew s (nat_rect (lam q sdslot) sdempty (lam l r (sdouter l)) (sdlook e0 n))))
             (ih (lcons fmbnd (tpair n (llen sdslot s)) e) (sdnew s (nat_rect (lam q sdslot) sdempty (lam l r (sdouter l)) (sdlook e0 n))) (lcons nat n seen))))))))))))
 (elq fmsdpre1 (pi e (list fmbnd) ns (list nat) n nat v sdtm s (list sdslot)
       (paths (list fmslot) (fmpre1 e ns n (fmof v) (fmofl s))
         (fmofl (sdtm_rect (lam q (list sdslot))
           (lam m s) s
           (lam x b B (bool_rect (lam q (list sdslot)) (sdset s (npred (sdlook e n)) (sdfull (sdclo e x b))) s (nateqb (lcount n ns) 1)))
           (lam f F a A s) (lam r2 R2 s) (lam m w W r2 R2 s) (lam b B s) v))))
   (lam e ns n v s (ind v (lam m rfl) rfl
     (lam x b B (ifb (nateqb (lcount n ns) 1) (lam h (fmsdset s (npred (sdlook e n)) (sdfull (sdclo e x b)))) (lam h rfl)))
     (lam f F a A rfl) (lam r R rfl) (lam m w W r R rfl) (lam b B rfl))))
 (elq fmsdpre (pi e (list fmbnd) ns (list nat) r sdtm s (list sdslot) (paths (list fmslot) (fmpre e ns (fmof r) (fmofl s)) (fmofl (sdpre e ns r s))))
   (lam e ns r (ind r (lam n s rfl) (lam s rfl) (lam x b B s rfl) (lam f F a A s rfl) (lam r R s rfl)
     (lam n v V r R (lam s (trans (cong (lam z (fmpre e ns (fmof r) z)) (fmsdpre1 e ns n v s)) (R _))))
     (lam b B s rfl)))))

; --- a step's parts map along
(test
 (elq fmsdbind (pi K (pi v sdval s (list sdslot) sdres) K2 (pi v fmval s (list fmslot) fmres)
       H (pi v sdval s (list sdslot) (paths fmres (K2 (fmofv v) (fmofl s)) (fmofr (K v s)))) r sdres
       (paths fmres (fmbind (fmofr r) K2) (fmofr (sdbind r K))))
   (lam K K2 H r (ind r (lam v s (H v s)) (lam n rfl) rfl)))
 (elq fmsdcall (pi go (pi s (list sdslot) e (list sdbnd) t sdtm sdres) go2 (pi s (list fmslot) e (list fmbnd) t fmtm fmres)
       Hg (pi s (list sdslot) e (list sdbnd) t sdtm (paths fmres (go2 (fmofl s) e (fmof t)) (fmofr (go s e t))))
       va sdval s2 (list sdslot) vf sdval
       (paths fmres (fmcall go2 (fmofv vf) (fmofv va) (fmofl s2)) (fmofr (sdcall go vf va s2))))
   (lam go go2 Hg va s2 vf (ind vf
     (lam b (ifb b (lam h rfl) (lam h rfl)))
     (lam e2 x b (trans (cong (lam L (go2 (fmnew (fmofl s2) (fsfull (fmofv va))) (lcons fmbnd (tpair x L) e2) (fmof b))) (fmsdlen s2))
       (trans (cong (lam z (go2 z (lcons fmbnd (tpair x (llen sdslot s2)) e2) (fmof b))) (fmsdnew s2 (sdfull va)))
         (Hg (sdnew s2 (sdfull va)) (lcons sdbnd (tpair x (llen sdslot s2)) e2) b)))))))
 (elq fmsdsel (pi A sdres B sdres X fmres Y fmres hx (paths fmres X (fmofr A)) hy (paths fmres Y (fmofr B)) b bool
       (paths fmres (bool_rect (lam q fmres) X Y b) (fmofr (bool_rect (lam q sdres) A B b))))
   (lam A B X Y hx hy b (ifb b (lam h hx) (lam h hy))))
 (elq fmsdvar (pi m nat s (list sdslot) n nat
       (paths fmres (nat_rect (lam q fmres) (frmiss n) (lam l r (fmrdl (succ (llen fmslot (fmofl s))) (fmofl s) n l)) m)
                    (fmofr (nat_rect (lam q sdres) (sdmiss n) (lam l r (sdrdl (succ (llen sdslot s)) s n l)) m))))
   (lam m s n (nind m rfl (lam l r (trans (cong (lam L (fmrdl (succ L) (fmofl s) n l)) (fmsdlen s)) (fmsdrdl (succ (llen sdslot s)) s n l)))))))

; --- the run maps along, step for step: the form run of a mapped term is the mapped `:` run
(test
 (elq fmsdgo (pi o bool k nat s (list sdslot) e (list sdbnd) t sdtm (paths fmres (fmgo o k (fmofl s) e (fmof t)) (fmofr (sdgo o k s e t))))
   (lam o k (nind k (lam s e t rfl)
     (lam j ih (lam s e t (ind t
       (lam n (fmsdvar (sdlook e n) s n))
       rfl
       (lam x b B rfl)
       (lam f F a A (fmsdsel
         (sdbind (sdgo o j s e f) (lam vf s1 (sdbind (sdgo o j s1 e a) (lam va s2 (sdcall (sdgo o j) vf va s2)))))
         (sdbind (sdgo o j s e a) (lam va s1 (sdbind (sdgo o j s1 e f) (lam vf s2 (sdcall (sdgo o j) vf va s2)))))
         (fmbind (fmgo o j (fmofl s) e (fmof f)) (lam vf s1 (fmbind (fmgo o j s1 e (fmof a)) (lam va s2 (fmcall (fmgo o j) vf va s2)))))
         (fmbind (fmgo o j (fmofl s) e (fmof a)) (lam va s1 (fmbind (fmgo o j s1 e (fmof f)) (lam vf s2 (fmcall (fmgo o j) vf va s2)))))
         (trans (cong (lam z (fmbind z (lam vf s1 (fmbind (fmgo o j s1 e (fmof a)) (lam va s2 (fmcall (fmgo o j) vf va s2)))))) (ih s e f))
           (fmsdbind (lam vf s1 (sdbind (sdgo o j s1 e a) (lam va s2 (sdcall (sdgo o j) vf va s2))))
             (lam vf s1 (fmbind (fmgo o j s1 e (fmof a)) (lam va s2 (fmcall (fmgo o j) vf va s2))))
             (lam vf s1 (trans (cong (lam z (fmbind z (lam va s2 (fmcall (fmgo o j) (fmofv vf) va s2)))) (ih s1 e a))
               (fmsdbind (lam va s2 (sdcall (sdgo o j) vf va s2)) (lam va s2 (fmcall (fmgo o j) (fmofv vf) va s2))
                 (lam va s2 (fmsdcall (sdgo o j) (fmgo o j) ih va s2 vf)) (sdgo o j s1 e a))))
             (sdgo o j s e f)))
         (trans (cong (lam z (fmbind z (lam va s1 (fmbind (fmgo o j s1 e (fmof f)) (lam vf s2 (fmcall (fmgo o j) vf va s2)))))) (ih s e a))
           (fmsdbind (lam va s1 (sdbind (sdgo o j s1 e f) (lam vf s2 (sdcall (sdgo o j) vf va s2))))
             (lam va s1 (fmbind (fmgo o j s1 e (fmof f)) (lam vf s2 (fmcall (fmgo o j) vf va s2))))
             (lam va s1 (trans (cong (lam z (fmbind z (lam vf s2 (fmcall (fmgo o j) vf (fmofv va) s2)))) (ih s1 e f))
               (fmsdbind (lam vf s2 (sdcall (sdgo o j) vf va s2)) (lam vf s2 (fmcall (fmgo o j) vf (fmofv va) s2))
                 (lam vf s2 (fmsdcall (sdgo o j) (fmgo o j) ih va s2 vf)) (sdgo o j s1 e f))))
             (sdgo o j s e a)))
         o))
       (lam r R (trans (cong (lam N (let q (fmenter e e (fmofl s) (lnil nat) N) (fmgo o j (fmpre (pr1 q) N (fmof r) (pr2 q)) (pr1 q) (fmof r)))) (fmsdnames r))
         (trans (cong (lam Q (fmgo o j (fmpre (pr1 Q) (sdnames r) (fmof r) (pr2 Q)) (pr1 Q) (fmof r))) (fmsdenter e (sdnames r) e s (lnil nat)))
           (trans (cong (lam z (fmgo o j z (pr1 (sdenter e e s (lnil nat) (sdnames r))) (fmof r)))
                        (fmsdpre (pr1 (sdenter e e s (lnil nat) (sdnames r))) (sdnames r) r (pr2 (sdenter e e s (lnil nat) (sdnames r)))))
             (ih (sdpre (pr1 (sdenter e e s (lnil nat) (sdnames r))) (sdnames r) r (pr2 (sdenter e e s (lnil nat) (sdnames r))))
                 (pr1 (sdenter e e s (lnil nat) (sdnames r))) r)))))
       (lam n v V r R (trans (cong (lam z (fmbind z (lam w s1 (fmgo o j (fmset s1 (npred (sdlook e n)) (fsfull w)) e (fmof r))))) (ih s e v))
         (fmsdbind (lam w s1 (sdgo o j (sdset s1 (npred (sdlook e n)) (sdfull w)) e r))
           (lam w s1 (fmgo o j (fmset s1 (npred (sdlook e n)) (fsfull w)) e (fmof r)))
           (lam w s1 (trans (cong (lam z (fmgo o j z e (fmof r))) (fmsdset s1 (npred (sdlook e n)) (sdfull w))) (ih (sdset s1 (npred (sdlook e n)) (sdfull w)) e r)))
           (sdgo o j s e v))))
       (lam b B (ih s e b))))))))
 (elq fmsdrun (pi o bool k nat t sdtm (paths fmres (fmrun o k (fmof t)) (fmofr (sdrun o k t))))
   (lam o k t (fmsdgo o k (lnil sdslot) (lnil sdbnd) t))))

; --- the box laws, of forms: boxset boxes every name a flat `:`'s form run reads empty, and the
; hoist, love's order, answers as the form run of a `:` with pure rows
(test
 (defn fmmissb (pi v nat r fmres bool) (lam v r (fmres_rect (lam q bool) (lam w s false) (lam n (nateqb n v)) false false r)))
 (elq fmsdmiss (pi v nat r sdres (paths bool (fmmissb v (fmofr r)) (sdmissb v r))) (lam v r (ind r (lam w s rfl) (lam n rfl) rfl)))
 (elq fmsound (pi o bool k nat r sdtm v nat
       h (paths bool (andb (andb (sdnolet r) (negb (sdparam v r))) (andb (lmem v (sdnames r)) (fmmissb v (fmrun o k (fmof (sdlet r)))))) true)
       (paths bool (bxbox (bxhoist (sdbx r)) (succ v)) true))
   (lam o k r v h (transportf bool (lam X (paths bool (bool_rect (lam q bool) (bxbox (bxhoist (sdbx r)) (succ v)) true X) true)) (sdpremb o k r v) true
     (transportf bool (lam X (paths bool (andb (andb (sdnolet r) (negb (sdparam v r))) (andb (lmem v (sdnames r)) X)) true))
       (fmmissb v (fmrun o k (fmof (sdlet r)))) (sdmissb v (sdrun o k (sdlet r)))
       (trans (cong (lam z (fmmissb v z)) (fmsdrun o k (sdlet r))) (fmsdmiss v (sdrun o k (sdlet r)))) h)
     (sdsoundok o k r v))))
 (elq fmkeep (pi o bool k nat r sdtm hp (paths bool (sdrowspure r) true) hf (paths bool (sdnf (sdrunh o k (sdlet r))) true)
       (paths fmres (fmrun o k (fmof (sdlet r))) (fmofr (sdrunh o k (sdlet r)))))
   (lam o k r hp hf (trans (fmsdrun o k (sdlet r)) (cong (lam z (fmofr z)) (sdkeep o k r hp hf)))))
 (elq fmkeepB (pi o bool k nat r sdtm hp (paths bool (sdrowspure r) true) hf (paths bool (sdnf (sdrun o k (sdlet r))) true)
       (paths fmres (fmrun o k (fmof (sdlet r))) (fmofr (sdrunh o (add k (sdnH (bxhoistq (sdbx r)) r)) (sdlet r)))))
   (lam o k r hp hf (trans (fmsdrun o k (sdlet r)) (cong (lam z (fmofr z)) (sdkeepB o k r hp hf))))))
