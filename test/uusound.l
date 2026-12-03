; test/uusound.l -- a `:` run as uu terms: rows in order, one slot per name, a read before its
; row has filled the slot takes the outer binding, missing when there is none, but a name bound
; once to a lambda holds it from the start; closures capture slots. test/host/uusound.l holds the laid run to love's own and checks that a name read
; empty is one boxset boxes
(test
 (defind sdtm () () (sdvar (n nat) sdtm) (sdnum () sdtm) (sdlam (x nat b sdtm) sdtm) (sdapp (f sdtm a sdtm) sdtm)
   (sdlet (r sdtm) sdtm) (sdrow (n nat v sdtm r sdtm) sdtm) (sdend (b sdtm) sdtm))
 ; a binding: a name and its slot
 (defn sdbnd UU (total2 n nat nat))
 (defind sdval () () (sdvnum (b bool) sdval) (sdclo (e (list sdbnd) x nat b sdtm) sdval))
 (defind sdslot () () (sdempty () sdslot) (sdouter (l nat) sdslot) (sdfull (v sdval) sdslot))
 (defind sdres () () (sdok (v sdval s (list sdslot)) sdres) (sdmiss (n nat) sdres) (sdfuel () sdres))
 (defn sdbind (pi r sdres k (pi v sdval s (list sdslot) sdres) sdres)
   (lam r k (sdres_rect (lam q sdres) (lam v s (k v s)) (lam n (sdmiss n)) sdfuel r)))
 ; a name's slot plus one, 0 when unbound
 (defn sdlook (pi e (list sdbnd) n nat nat)
   (lam e n (lrec sdbnd (lam q nat) 0 (lam p t ih (bool_rect (lam q nat) (succ (pr2 p)) ih (nateqb n (pr1 p)))) e)))
 (defn sdget (pi s (list sdslot) l nat sdslot)
   (lam s l (lrec sdslot (lam q (pi l nat sdslot)) (lam l sdempty)
     (lam x t ih (lam l (nat_rect (lam q sdslot) x (lam j r (ih j)) l))) s l)))
 (defn sdset (pi s (list sdslot) l nat w sdslot (list sdslot))
   (lam s l w (lrec sdslot (lam q (pi l nat (list sdslot))) (lam l (lnil sdslot))
     (lam x t ih (lam l (nat_rect (lam q (list sdslot)) (lcons sdslot w t) (lam j r (lcons sdslot x (ih j))) l))) s l)))
 (defn sdnew (pi s (list sdslot) w sdslot (list sdslot)) (lam s w (lcat sdslot s (lcons sdslot w (lnil sdslot)))))
 ; a slot's value, through the outer slots it starts from
 (defn sdrdl (pi k nat s (list sdslot) n nat l nat sdres)
   (lam k (nat_rect (lam q (pi s (list sdslot) n nat l nat sdres)) (lam s n l sdfuel)
     (lam j go (lam s n l (sdslot_rect (lam q sdres) (sdmiss n) (lam m (go s n m)) (lam v (sdok v s)) (sdget s l))))
     k)))
 (defn sdnames (pi r sdtm (list nat))
   (lam r (sdtm_rect (lam q (list nat)) (lam n (lnil nat)) (lnil nat) (lam x b B (lnil nat))
     (lam f F a A (lnil nat)) (lam r R (lnil nat)) (lam n v V r R (lcons nat n R)) (lam b B (lnil nat)) r)))
 ; entering a `:`: a slot per name, bound twice or not, starting from the outer binding
 (defn sdenter (pi e0 (list sdbnd) e (list sdbnd) s (list sdslot) seen (list nat) ns (list nat)
               (total2 e2 (list sdbnd) (list sdslot)))
   (lam e0 e s seen ns
     (lrec nat (lam q (pi e (list sdbnd) s (list sdslot) seen (list nat) (total2 e2 (list sdbnd) (list sdslot))))
       (lam e s seen (tpair e s))
       (lam n t ih (lam e s seen
         (bool_rect (lam q (total2 e2 (list sdbnd) (list sdslot)))
           (ih e s seen)
           (ih (lcons sdbnd (tpair n (llen sdslot s)) e)
               (sdnew s (nat_rect (lam q sdslot) sdempty (lam l r (sdouter l)) (sdlook e0 n)))
               (lcons nat n seen))
           (lmem n seen))))
       ns e s seen)))
 ; a name bound once to a lambda holds it from the start: its slot filled before any row runs
 (defn sdpre (pi e (list sdbnd) ns (list nat) r sdtm s (list sdslot) (list sdslot))
   (lam e ns r (sdtm_rect (lam q (pi s (list sdslot) (list sdslot)))
     (lam n (lam s s)) (lam s s) (lam x b B (lam s s)) (lam f F a A (lam s s)) (lam r R (lam s s))
     (lam n v V r R (lam s (R (sdtm_rect (lam q (list sdslot))
       (lam m s) s
       (lam x b B (bool_rect (lam q (list sdslot)) (sdset s (npred (sdlook e n)) (sdfull (sdclo e x b))) s
         (nateqb (lcount n ns) 1)))
       (lam f F a A s) (lam r2 R2 s) (lam m w W r2 R2 s) (lam b B s) v))))
     (lam b B (lam s s)) r)))
 ; a call: the parameter a new slot, the body in the closure's bindings. a number is 0 or 1,
 ; and applied it is love's power: (0 x) is 1, (1 x) is x
 (defn sdcall (pi go (pi s (list sdslot) e (list sdbnd) t sdtm sdres) vf sdval va sdval s2 (list sdslot) sdres)
   (lam go vf va s2 (sdval_rect (lam q sdres) (lam b (bool_rect (lam q sdres) (sdok va s2) (sdok (sdvnum true) s2) b))
     (lam e2 x b (go (sdnew s2 (sdfull va)) (lcons sdbnd (tpair x (llen sdslot s2)) e2) b)) vf)))
 ; the run, on fuel; o says which of an application's parts runs first
 (defn sdgo (pi o bool k nat s (list sdslot) e (list sdbnd) t sdtm sdres)
   (lam o k (nat_rect (lam q (pi s (list sdslot) e (list sdbnd) t sdtm sdres))
     (lam s e t sdfuel)
     (lam j go (lam s e t (sdtm_rect (lam q sdres)
       (lam n (nat_rect (lam q sdres) (sdmiss n) (lam l r (sdrdl (succ (llen sdslot s)) s n l)) (sdlook e n)))
       (sdok (sdvnum false) s)
       (lam x b B (sdok (sdclo e x b) s))
       (lam f F a A (bool_rect (lam q sdres)
         (sdbind (go s e f) (lam vf s1 (sdbind (go s1 e a) (lam va s2 (sdcall go vf va s2)))))
         (sdbind (go s e a) (lam va s1 (sdbind (go s1 e f) (lam vf s2 (sdcall go vf va s2)))))
         o))
       (lam r R (let p (sdenter e e s (lnil nat) (sdnames r)) (go (sdpre (pr1 p) (sdnames r) r (pr2 p)) (pr1 p) r)))
       (lam n v V r R (sdbind (go s e v) (lam w s1 (go (sdset s1 (npred (sdlook e n)) (sdfull w)) e r))))
       (lam b B (go s e b))
       t)))
     k)))
 (defn sdrun (pi o bool k nat t sdtm sdres) (lam o k t (sdgo o k (lnil sdslot) (lnil sdbnd) t))))

; --- the soundness law. take a `:` with no `:` inside, and a name it binds that no lambda takes
; as a parameter. if running the `:` reads that name before its row has filled it, boxset gives
; the name a cell, deciding on the rows as hoist orders them. boxset numbers names from 1, 0
; being `_`, so the run's name n is boxset's n + 1 ---
(test
 (defn sdrds (pi t sdtm u bool (list bxrd))
   (lam t (sdtm_rect (lam q (pi u bool (list bxrd)))
     (lam n (lam u (lcons bxrd (tpair (succ n) u) (lnil bxrd))))
     (lam u (lnil bxrd))
     (lam x b B (lam u (B true)))
     (lam f F a A (lam u (lcat bxrd (F u) (A u))))
     (lam r R R)
     (lam n v V r R (lam u (lcat bxrd (V u) (R u))))
     (lam b B B) t)))
 (defn sdislam (pi t sdtm bool)
   (lam t (sdtm_rect (lam q bool) (lam n false) false (lam x b B true) (lam f F a A false) (lam r R false)
     (lam n v V r R false) (lam b B false) t)))
 ; the rows as boxset reads them: name, lambda?, reads
 (defn sdbx (pi r sdtm bxrows)
   (lam r (sdtm_rect (lam q bxrows) (lam n (lnil bxrow)) (lnil bxrow) (lam x b B (lnil bxrow)) (lam f F a A (lnil bxrow))
     (lam r R (lnil bxrow))
     (lam n v V r R (lcons bxrow (tpair (succ n) (tpair (sdislam v) (sdrds v false))) R))
     (lam b B (lnil bxrow)) r)))
 ; flat: no `:` inside; and v no lambda's parameter
 (defn sdnolet (pi t sdtm bool)
   (lam t (sdtm_rect (lam q bool) (lam n true) true (lam x b B B) (lam f F a A (andb F A)) (lam r R false)
     (lam n v V r R (andb V R)) (lam b B B) t)))
 (defn sdparam (pi v nat t sdtm bool)
   (lam v t (sdtm_rect (lam q bool) (lam n false) false (lam x b B (orb (nateqb x v) B)) (lam f F a A (orb F A))
     (lam r R R) (lam n w W r R (orb W R)) (lam b B B) t)))
 (defn sdmissb (pi v nat r sdres bool)
   (lam v r (sdres_rect (lam q bool) (lam w s false) (lam n (nateqb n v)) false r)))
 ; the premise: a flat `:` binding v, v no parameter, the run missing v
 (defn sdpremb (pi o bool k nat r sdtm v nat bool)
   (lam o k r v (andb (andb (sdnolet r) (negb (sdparam v r))) (andb (lmem v (sdnames r)) (sdmissb v (sdrun o k (sdlet r)))))))
 (defn sdsoundb (pi o bool k nat r sdtm v nat bool)
   (lam o k r v (bool_rect (lam q bool) (bxbox (bxhoist (sdbx r)) (succ v)) true (sdpremb o k r v)))))

; --- the run's slots: a new slot goes last, a set changes only its own ---
(test
 (elq sdgetnew (pi s (list sdslot) w sdslot l nat h (paths bool (natgtb (llen sdslot s) l) true)
       (paths sdslot (sdget (sdnew s w) l) (sdget s l)))
   (lam s w (ind s (lam l h (absurd (nopathsfalsetotrue h)))
     (lam x t ih (lam l (nind l (lam h rfl) (lam j r (lam h (ih j h)))))))))
 (elq sdgetnewat (pi s (list sdslot) w sdslot (paths sdslot (sdget (sdnew s w) (llen sdslot s)) w))
   (lam s w (ind s rfl (lam x t ih ih))))
 (elq sdlennew (pi s (list sdslot) w sdslot (paths nat (llen sdslot (sdnew s w)) (succ (llen sdslot s))))
   (lam s w (ind s rfl (lam x t ih (cong (lam n (succ n)) ih)))))
 (elq sdlenset (pi s (list sdslot) l nat w sdslot (paths nat (llen sdslot (sdset s l w)) (llen sdslot s)))
   (lam s (ind s (lam l w rfl) (lam x t ih (lam l w (nind l rfl (lam j r (cong (lam n (succ n)) (ih j w)))))))))
 (elq sdgetsetat (pi s (list sdslot) l nat w sdslot h (paths bool (natgtb (llen sdslot s) l) true)
       (paths sdslot (sdget (sdset s l w) l) w))
   (lam s (ind s (lam l w h (absurd (nopathsfalsetotrue h)))
     (lam x t ih (lam l w (nind l (lam h rfl) (lam j r (lam h (ih j w h)))))))))
 (elq sdgetsetne (pi s (list sdslot) l nat m nat w sdslot h (paths bool (nateqb l m) false)
       (paths sdslot (sdget (sdset s l w) m) (sdget s m)))
   (lam s (ind s (lam l m w h rfl)
     (lam x t ih (lam l (nind l
       (lam m (nind m (lam w h (absurd (nopathstruetofalse h))) (lam j r (lam w h rfl))))
       (lam i r (lam m (nind m (lam w h rfl) (lam j r2 (lam w h (ih i j w h))))))))))))
 (elq sdgetnil (pi l nat (paths sdslot (sdget (lnil sdslot) l) sdempty)) (lam l rfl)))

; --- the names a term reads, numbered as boxset's ---
(test
 (defn sdrn (pi t sdtm (list nat))
   (lam t (sdtm_rect (lam q (list nat)) (lam n (lcons nat (succ n) (lnil nat))) (lnil nat) (lam x b B B)
     (lam f F a A (lcat nat F A)) (lam r R R) (lam n v V r R (lcat nat V R)) (lam b B B) t)))
 (elq lcat2 (pi a (list nat) b (list nat) c (list nat) d (list nat) e1 (paths (list nat) a c) e2 (paths (list nat) b d)
       (paths (list nat) (lcat nat a b) (lcat nat c d)))
   (lam a b c d e1 e2 (trans (cong (lam w (lcat nat w b)) e1) (cong (lam w (lcat nat c w)) e2))))
 (elq sdrdsn (pi t sdtm u bool (paths (list nat) (lmap bxrd nat (lam d (pr1 d)) (sdrds t u)) (sdrn t)))
   (lam t (sdtm_rect (lam t (pi u bool (paths (list nat) (lmap bxrd nat (lam d (pr1 d)) (sdrds t u)) (sdrn t))))
     (lam n (lam u rfl))
     (lam u rfl)
     (lam x b B (lam u (B true)))
     (lam f F a A (lam u (trans (lmapcat bxrd nat (lam d (pr1 d)) (sdrds f u) (sdrds a u))
       (lcat2 (lmap bxrd nat (lam d (pr1 d)) (sdrds f u)) (lmap bxrd nat (lam d (pr1 d)) (sdrds a u)) (sdrn f) (sdrn a) (F u) (A u)))))
     (lam r R R)
     (lam n v V r R (lam u (trans (lmapcat bxrd nat (lam d (pr1 d)) (sdrds v u) (sdrds r u))
       (lcat2 (lmap bxrd nat (lam d (pr1 d)) (sdrds v u)) (lmap bxrd nat (lam d (pr1 d)) (sdrds r u)) (sdrn v) (sdrn r) (V u) (R u)))))
     (lam b B B)
     t))))

; --- entering the `:`: every slot empty, a name's slot one past its lookup, no two names one slot ---
(test
 (defn sdempt (pi s (list sdslot) UU) (lam s (pi l nat (paths sdslot (sdget s l) sdempty))))
 (defn sdbnd1 (pi e (list sdbnd) s (list sdslot) UU)
   (lam e s (pi n nat (paths bool (natgtb (succ (llen sdslot s)) (sdlook e n)) true))))
 (defn sdinj (pi e (list sdbnd) UU)
   (lam e (pi n nat m nat h (paths nat (sdlook e n) (sdlook e m)) hz (paths bool (nateqb (sdlook e n) 0) false)
     (paths bool (nateqb n m) true))))
 (defn sdseen (pi e (list sdbnd) seen (list nat) UU)
   (lam e seen (pi n nat h (paths bool (lmem n seen) true) (paths bool (nateqb (sdlook e n) 0) false))))
 (defn sdei (pi e (list sdbnd) s (list sdslot) seen (list nat) UU)
   (lam e s seen (total2 a (sdempt s) (total2 b (sdbnd1 e s) (total2 c (sdinj e) (sdseen e seen))))))
 (elq sdemptnew (pi s (list sdslot) h (sdempt s) (sdempt (sdnew s sdempty)))
   (lam s (ind s (lam h l (nind l rfl (lam j r rfl)))
     (lam x t ih (lam h l (nind l (h 0) (lam j r (ih (lam l (h (succ l))) j))))))))
 (elq sdbndpush (pi e (list sdbnd) s (list sdslot) n nat h (sdbnd1 e s) (sdbnd1 (lcons sdbnd (tpair n (llen sdslot s)) e) (sdnew s sdempty)))
   (lam e s n h m (transportf nat (lam w (paths bool (natgtb (succ w) (sdlook (lcons sdbnd (tpair n (llen sdslot s)) e) m)) true)) (succ (llen sdslot s)) (llen sdslot (sdnew s sdempty))
     (pathsinv0 nat (llen sdslot (sdnew s sdempty)) (succ (llen sdslot s)) (sdlennew s sdempty))
     (ifb (nateqb m n) (lam e1 (natgthsnn (succ (llen sdslot s)))) (lam e1 (natgtbsucc (succ (llen sdslot s)) (sdlook e m) (h m)))))))
 (elq sdinjpush (pi e (list sdbnd) s (list sdslot) n nat hb (sdbnd1 e s) h (sdinj e) (sdinj (lcons sdbnd (tpair n (llen sdslot s)) e)))
   (lam e s n hb h m1 m2 (ifb (nateqb m1 n)
     (lam e1 (ifb (nateqb m2 n)
       (lam e2 hp hz (nateqbat (lam a (paths bool (nateqb a m2) true)) m1 n e1 (trans (nateqbsymm n m2) e2)))
       (lam e2 hp hz (absurd (isirreflnatgth (succ (llen sdslot s))
         (transportf nat (lam w (paths bool (natgtb (succ (llen sdslot s)) w) true)) (sdlook e m2) (succ (llen sdslot s)) (sym hp) (hb m2)))))))
     (lam e1 (ifb (nateqb m2 n)
       (lam e2 hp hz (absurd (isirreflnatgth (succ (llen sdslot s))
         (transportf nat (lam w (paths bool (natgtb (succ (llen sdslot s)) w) true)) (sdlook e m1) (succ (llen sdslot s)) hp (hb m1)))))
       (lam e2 hp hz (h m1 m2 hp hz)))))))
 (elq sdseenpush (pi e (list sdbnd) s (list sdslot) seen (list nat) n nat h (sdseen e seen) (sdseen (lcons sdbnd (tpair n (llen sdslot s)) e) (lcons nat n seen)))
   (lam e s seen n h m (ifb (nateqb m n) (lam e1 h2 rfl) (lam e1 h2 (h m h2)))))
 (elq sdseenw (pi e (list sdbnd) a (list nat) b (list nat) h (sdseen e a) f (pi m nat h (paths bool (lmem m b) true) (paths bool (lmem m a) true))
       (sdseen e b))
   (lam e a b h f m hm (h m (f m hm))))
 (elq sdeipush (pi e (list sdbnd) s (list sdslot) seen (list nat) n nat h (sdei e s seen) (sdei (lcons sdbnd (tpair n (llen sdslot s)) e) (sdnew s sdempty) (lcons nat n seen)))
   (lam e s seen n h (tpair (sdemptnew s (pr1 h)) (tpair (sdbndpush e s n (pr1 (pr2 h)))
     (tpair (sdinjpush e s n (pr1 (pr2 h)) (pr1 (pr2 (pr2 h)))) (sdseenpush e s seen n (pr2 (pr2 (pr2 h)))))))))
 (elq sdeiseen (pi e (list sdbnd) s (list sdslot) a (list nat) b (list nat) h (sdei e s a)
       f (pi m nat h (paths bool (lmem m b) true) (paths bool (lmem m a) true)) (sdei e s b))
   (lam e s a b h f (tpair (pr1 h) (tpair (pr1 (pr2 h)) (tpair (pr1 (pr2 (pr2 h))) (sdseenw e a b (pr2 (pr2 (pr2 h))) f))))))
 (elq lmemins (pi m nat n nat t (list nat) seen (list nat) h (paths bool (lmem m (lcat nat t seen)) true)
       (paths bool (lmem m (lcat nat t (lcons nat n seen))) true))
   (lam m n t (ind t (lam seen h (orbtrue2 (nateqb m n) (lmem m seen) h))
     (lam x t2 ih (lam seen (ifb (nateqb m x) (lam e h rfl) (lam e h (ih seen h))))))))
 (elq lmemhere (pi m nat n nat t (list nat) seen (list nat) e (paths bool (nateqb m n) true)
       (paths bool (lmem m (lcat nat t (lcons nat n seen))) true))
   (lam m n t (ind t (lam seen e (orbtl (nateqb m n) (lmem m seen) e))
     (lam x t2 ih (lam seen e (ifb (nateqb m x) (lam e2 rfl) (lam e2 (ih seen e))))))))
 (elq sdenterok (pi ns (list nat) e (list sdbnd) s (list sdslot) seen (list nat) h (sdei e s seen)
       (sdei (pr1 (sdenter (lnil sdbnd) e s seen ns)) (pr2 (sdenter (lnil sdbnd) e s seen ns)) (lcat nat ns seen)))
   (lam ns (ind ns (lam e s seen h h) (lam n t ih (lam e s seen (ifb (lmem n seen)
     (lam en h (sdeiseen (pr1 (sdenter (lnil sdbnd) e s seen t)) (pr2 (sdenter (lnil sdbnd) e s seen t)) (lcat nat t seen) (lcons nat n (lcat nat t seen))
       (ih e s seen h)
       (lam m (ifb (nateqb m n)
         (lam e1 hm2 (nateqbat (lam a (paths bool (lmem a (lcat nat t seen)) true)) m n e1
           (trans (lmemcat n t seen) (orbtrue2 (lmem n t) (lmem n seen) en))))
         (lam e1 hm2 hm2)))))
     (lam en h (sdeiseen (pr1 (sdenter (lnil sdbnd) (lcons sdbnd (tpair n (llen sdslot s)) e) (sdnew s sdempty) (lcons nat n seen) t)) (pr2 (sdenter (lnil sdbnd) (lcons sdbnd (tpair n (llen sdslot s)) e) (sdnew s sdempty) (lcons nat n seen) t))
       (lcat nat t (lcons nat n seen)) (lcons nat n (lcat nat t seen))
       (ih (lcons sdbnd (tpair n (llen sdslot s)) e) (sdnew s sdempty) (lcons nat n seen) (sdeipush e s seen n h))
       (lam m (ifb (nateqb m n) (lam e1 hm2 (lmemhere m n t seen e1)) (lam e1 hm2 (lmemins m n t seen hm2)))))))))))))

; --- forms to and from love ---
(: sd-syms '(qa qb qc qf qg qx qy qr)
   (sd-num s) (: (go l i) (? (atom? l) (scare 'sd-sym s) (<l == s) i (go >l (i + 1))) (go sd-syms 0))
   ; a form as the laid term: a name, 0, (\ x b), (f a), (: n v .. b)
   (sd-rows l) (atom? >l ? ['in 'sdend (sd-val <l)] ['in 'sdrow (sd-num <l) (sd-val <>l) (sd-rows >>l)])
   (sd-val f) (? (nom? f) ['in 'sdvar (sd-num f)]
                 (atom? f) ['in 'sdnum]
                 (<f == '\) ['in 'sdlam (sd-num <>f) (sd-val <>>f)]
                 (<f == ':) ['in 'sdlet (sd-rows >f)]
                 ['in 'sdapp (sd-val <f) (sd-val <>f)])
   (sd-uu nm) ((cite 'uu) 'lof nm)
   sd-run (sd-uu 'sdrun)
   ; the laid run: (ok 0), (ok 1), (ok fn), (missing name), or fuel
   (sd-laid o f) ((sd-run (o ? 'true 'false) 300 (sd-val f)) @
                  ('in 'sdok ('in 'sdvnum b) _) ['ok (b == 'true ? 1 0)] ('in 'sdok _ _) ['ok 'fn]
                  ('in 'sdmiss n) ['missing (sd-syms n)] 'fuel)
   ; love's own: the same, or another scare
   (sd-love f) (trap (_ \ (: v (ev f) ['ok (charm? v ? v 'fn)])) 0
                     (a \ b \ (a == 'missing ? ['missing b] ['scare a b]))))

(test
 ; a row reads a later row's name: missing; after its row, the value
 (['ok 0] = sd-laid 1 '(: qa 0 qb qa qb))
 (['missing 'qa] = sd-laid 1 '(: qb qa qa 0 qb))
 ; a closure reads its slot when called, not when made
 (['ok 0] = sd-laid 1 '(: qf (\ qx qa) qa 0 (qf 0)))
 (['missing 'qa] = sd-laid 1 '(: qf (\ qx qa) qb (qf 0) qa 0 qb))
 ; an inner `:` value read before its row takes the outer binding; a lambda its own
 (['ok 0] = sd-laid 1 '(: qa 0 qb (: qc qa qa (qa 0) qc) qb))
 (: f '(: qa 0 qb (: qc qa qa (\ qx qx) qc) qb) (['ok 'fn] = sd-laid 1 f && ['ok 'fn] = sd-love f))
 ; a name bound twice is one slot: the second row reads the first's value
 (['ok 1] = sd-laid 1 '(: qa 0 qa (qa 0) qa))
 ; a parameter shadows
 (['ok 0] = sd-laid 1 '(: qb (\ qa qa) (qb 0)))
 ; a lambda called before its row, through a sibling or bare: the inner one, in the run and
 ; in love; a value read so takes the outer
 (: f '(: qg (\ qx 0) qr (: qf (\ qx (qg 0)) qb (qf 0) qg (\ qx (0 0)) qb) qr)
    (['ok 1] = sd-laid 1 f && ['ok 1] = sd-love f))
 (: f '(: qg (\ qx 0) qr (: qb (qg 0) qg (\ qx (0 0)) qb) qr)
    (['ok 1] = sd-laid 1 f && ['ok 1] = sd-love f))
 (: f '(: qa 0 qr (: qf (\ qx qa) qb (qf 0) qa (0 0) qb) qr)
    (['ok 0] = sd-laid 1 f && ['ok 0] = sd-love f))
 ; the law's premise met, and boxset boxing: a value read early through a later lambda the
 ; hoist moves above it, and directly
 (: (law f) (: r ((sd-val f) 2) [((sd-uu 'sdpremb) 'true 300 r 0) ((sd-uu 'sdsoundb) 'true 300 r 0)])
  (all (f \ law f = '(true true)) '((: qa (qf 0) qf (\ qx qa) qa) (: qb (qf 0) qa qb qf (\ qx (qg 0)) qg (\ qx qa) qa)
                                    (: qb qa qa 0 qb)))))

; --- love's own `:` and boxset, against the laid run on seeded random lets; called by
; test/host/uusound.l with test/uuearly.l's source readers ---
(: (sd-gen seed n)
   (: (nx x) ((x * 1103515245 + 12345) % 2147483648)
      (r x k) ((x // 65536) % k)
      (sym x) (sd-syms (r x 5))
      (rowsg x d m a) (m == 0 ? [x a] (: y (nx x) (form y d @ [w f] (rowsg w d (m - 1) (a + [(sym y) f])))))
      (letf x d) (rowsg x d (1 + r x 3) () @ [w rs] (form w d @ [u b] [u (': . rs + [b])]))
      (form x d) (: y (nx x) k (d == 0 ? (r y 3) (r y 6)) z (nx y)
                  (? (k < 2) [y (sym z)]
                     (k == 2) [y 0]
                     (k == 3) (form z (d - 1) @ [w b] [w ['\ (sym y) b]])
                     (k == 4) (form z (d - 1) @ [w f] (form w (d - 1) @ [u a] [u [f a]]))
                     (letf z (d - 1))))
      (gen x m a) (m == 0 ? a (: y (nx x) (letf y 3 @ [w f] (gen w (m - 1) (f . a)))))
      ; flat lets whose closures read and call their siblings, the body reading every name
      (arg x lam) (: k (r x 3) (? (k == 0) 0 (k == 1 || !lam) (sym (nx x)) 'qx))
      (val x) (: y (nx x) z (nx y) k (r x 5)
                (? (k == 0) 0 (k == 1) (sym y)
                   (k == 2) ['\ 'qx (arg z 1)]
                   (k == 3) [(sym y) (arg z 0)]
                   ['\ 'qx [(sym y) (arg z 1)]]))
      (flat x m rs) (m == 0 ? [x rs] (: y (nx x) (flat (nx y) (m - 1) (rs + [(sym y) (val y)]))))
      (flet x) (flat x (2 + r x 3) () @ [w rs] [w (': . rs + [(foldr (v \ b \ [[0 v] b]) 0 (er-hs rs))])])
      (gen2 x m a) (m == 0 ? a (: y (nx x) (flet y @ [w f] (gen2 w (m - 1) (f . a)))))
    (gen seed n () + gen2 seed n ()))
   (sd-diff n)
   (: (src f) (reads (open f "r"))
      (nomac f) (? (f == 'macros) '(\ k 0) (two? f) (map nomac f) f)
      B (er-fns (nomac (src "src/love/boot/prel.l")) '(boxset breads bpr hoist hoisted lambp dsug lp ln)
              '(boxset breads bpr hoist hoisted lambp))
      ; the rows boxfix boxes on: the hoisted lambdas first
      (boxes f) (: prs <(B 2 >f) es (B 1 prs) hs (B 3 prs es) (B 0 (B 4 hs prs) (B 4 hs es)))
      ; prel.l's rows as test/uubox.l's, and its hoist against bxhoist
      (bn s) (s == '_ ? '_ (bx-names (1 + sd-num s)))
      (zp ps rs) (atom? ps ? () ([(bn <<ps) (B 5 ><ps ? 1 0) (map (d \ bn <d . >d) ><rs)] . zp >ps >rs))
      (hrows f) (: prs <(B 2 >f) (zp prs (B 1 prs)))
      (hwant f) (: prs <(B 2 >f) (map (p \ bn <p) (B 4 (B 3 prs (B 1 prs)) prs)))
      (hagree f) (hwant f = bx-hoist (hrows f))
      (hmoved f) (: w (hwant f) (w != map cap (hrows f)))
      ls (sd-gen 5 n)
      ; both orders end within the fuel, so love's run ends too
      run (filter (f \ sd-laid 1 f != 'fuel && sd-laid 0 f != 'fuel) ls)
      ; love may drop a dead read that would scare, so where the run misses love may not
      (agree f) (: v (sd-love f) m (sd-laid 1 f)
                  (<m == 'missing ? (<v != 'scare) (v = m || v = sd-laid 0 f)))
      bad (filter (f \ !(agree f)) run)
      ; a top name read empty, rebound nowhere inside, is one boxset boxes
      (law f) (: m (sd-laid 1 f) (<m == 'missing && (: v (m 1) ((elem v (er-hs >f)) && !(er-in v f))) ? [(m 1)] ()))
      checked (filter (f \ two? (law f)) run)
      lawbad (filter (f \ !(elem <(law f) (boxes f))) checked)
      hbad (filter (f \ !(hagree f)) ls)
      ; the law in uu, laid: on every let, name and order
      sp (sd-uu 'sdpremb) ss (sd-uu 'sdsoundb)
      (lawq q f) (: r ((sd-val f) 2) (any (v \ any (o \ q o 300 r v == 'true) '(true false)) ^5))
      (lawu f) (: r ((sd-val f) 2) (all (v \ all (o \ ss o 300 r v == 'true) '(true false)) ^5))
      ubad (filter (f \ !(lawu f)) ls)
      uchk (filter (f \ lawq sp f) ls)
     ['uusound #ls #bad #lawbad #hbad #ubad (#checked > n // 5 && #(filter hmoved ls) > n // 20 && #uchk > n // 5 ? 'checks 'few)]))
