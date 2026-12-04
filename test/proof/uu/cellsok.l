; --- the copy run's slots, tagged: its own, one a slot of the cells run; or a snapshot of one ---
(test
 (defind sdtag () () (sdown () sdtag) (sdsnp (k nat) sdtag))
 (defn sdisown (pi g sdtag bool) (lam g (sdtag_rect (lam q bool) true (lam k false) g)))
 ; slot i's tag, a snapshot of 0 past the end
 (defn sdtagat (pi T (list sdtag) i nat sdtag)
   (lam T (lrec sdtag (lam q (pi i nat sdtag)) (lam i (sdsnp 0))
     (lam g t ih (lam i (nat_rect (lam q sdtag) g (lam j r (ih j)) i))) T)))
 ; the cells run's slot for own slot i: the own slots before it
 (defn sdhix (pi T (list sdtag) i nat nat)
   (lam T (lrec sdtag (lam q (pi i nat nat)) (lam i 0)
     (lam g t ih (lam i (nat_rect (lam q nat) 0 (lam j r (bool_rect (lam q nat) (succ (ih j)) (ih j) (sdisown g))) i))) T)))
 (defn sdhcnt (pi T (list sdtag) nat)
   (lam T (lrec sdtag (lam q nat) 0 (lam g t ih (bool_rect (lam q nat) (succ ih) ih (sdisown g))) T)))
 ; erased: a slot's index in the cells run, a binding's, a value's, a slot's, the store
 (defn sderix (pi T (list sdtag) i nat nat)
   (lam T i (sdtag_rect (lam q nat) (sdhix T i) (lam k k) (sdtagat T i))))
 (defn sderenv (pi T (list sdtag) e (list sdbnd) (list sdbnd))
   (lam T e (lmap sdbnd sdbnd (lam p (tpair (pr1 p) (sderix T (pr2 p)))) e)))
 (defn sderval (pi T (list sdtag) v sdval sdval)
   (lam T v (sdval_rect (lam q sdval) (lam b (sdvnum b)) (lam e x b (sdclo (sderenv T e) x b)) v)))
 (defn sderslot (pi T (list sdtag) w sdslot sdslot)
   (lam T w (sdslot_rect (lam q sdslot) sdempty (lam l (sdouter l)) (lam v (sdfull (sderval T v))) w)))
 (defn sder (pi Tf (list sdtag) T (list sdtag) s (list sdslot) (list sdslot))
   (lam Tf T (lrec sdtag (lam q (pi s (list sdslot) (list sdslot))) (lam s (lnil sdslot))
     (lam g t ih (lam s (lrec sdslot (lam q (list sdslot)) (lnil sdslot)
       (lam x s2 r (bool_rect (lam q (list sdslot)) (lcons sdslot (sderslot Tf x) (ih s2)) (ih s2) (sdisown g))) s))) T))))

; --- reading and writing an own slot through the erasure ---
(test
 (elq sderget (pi Tf (list sdtag) T (list sdtag) s (list sdslot) i nat ho (paths bool (sdisown (sdtagat T i)) true)
       hl (paths bool (natgtb (llen sdslot s) i) true)
       (paths sdslot (sdget (sder Tf T s) (sdhix T i)) (sderslot Tf (sdget s i))))
   (lam Tf T (ind T
     (lam s i ho hl (absurd (nopathsfalsetotrue ho)))
     (lam g t ih (lam s (ind s
       (lam i ho hl (absurd (nopathsfalsetotrue hl)))
       (lam x s2 r (lam i (nind i
         (lam ho hl (ifb (sdisown g) (lam e rfl) (lam e (absurd (nopathsfalsetotrue (trans (sym e) ho))))))
         (lam j z ho hl (ifb (sdisown g) (lam e (ih s2 j ho hl)) (lam e (ih s2 j ho hl))))))))))))))

; --- looking a name up through the erasure, and what lall over the bindings gives the one found ---
(test
 (elq sdlookerenv (pi T (list sdtag) e (list sdbnd) n nat
       (paths nat (sdlook (sderenv T e) n) (nat_rect (lam q nat) 0 (lam l r (succ (sderix T l))) (sdlook e n))))
   (lam T e n (ind e rfl (lam p t ih (ifb (nateqb n (pr1 p)) (lam e rfl) (lam e ih))))))
 (elq sdlookall (pi P (pi n nat l nat bool) e (list sdbnd) n nat l nat
       h (paths bool (lall sdbnd (lam p (P (pr1 p) (pr2 p))) e) true) hl (paths nat (sdlook e n) (succ l))
       (paths bool (P n l) true))
   (lam P e n l (ind e
     (lam h hl (absurd (negpaths0sx l hl)))
     (lam p t ih (lam h hl (ifb (nateqb n (pr1 p))
       (lam eq (rw (sym (nateqbtopaths n (pr1 p) eq))
         (rw (maponpaths nat nat (lam z (npred z)) (succ (pr2 p)) (succ l)
                    (trans (sym (maponpaths bool nat (lam w (bool_rect (lam q nat) (succ (pr2 p)) (sdlook t n) w)) (nateqb n (pr1 p)) true eq)) hl))
           (andbtruel _ _ h))))
       (lam eq (ih (andbtruer _ _ h) (trans (sym (maponpaths bool nat (lam w (bool_rect (lam q nat) (succ (pr2 p)) (sdlook t n) w)) (nateqb n (pr1 p)) false eq)) hl)))))))))
 ; tags, the own count before, and the erased index, unmoved by slots added past i
 (elq sdtagatcat (pi T (list sdtag) X (list sdtag) i nat h (paths bool (natgtb (llen sdtag T) i) true)
       (paths sdtag (sdtagat (lcat sdtag T X) i) (sdtagat T i)))
   (lam T X (ind T (lam i h (absurd (nopathsfalsetotrue h)))
     (lam g t ih (lam i (nind i (lam h rfl) (lam j r (lam h (ih j h)))))))))
 (elq sdhixcat (pi T (list sdtag) X (list sdtag) i nat h (paths bool (natgtb (llen sdtag T) i) true)
       (paths nat (sdhix (lcat sdtag T X) i) (sdhix T i)))
   (lam T X (ind T (lam i h (absurd (nopathsfalsetotrue h)))
     (lam g t ih (lam i (nind i (lam h rfl)
       (lam j r (lam h (cong (lam w (bool_rect (lam q nat) (succ w) w (sdisown g))) (ih j h))))))))))
 (elq sderixcat (pi T (list sdtag) X (list sdtag) i nat h (paths bool (natgtb (llen sdtag T) i) true)
       (paths nat (sderix (lcat sdtag T X) i) (sderix T i)))
   (lam T X i h (trans (cong (lam g (sdtag_rect (lam q nat) (sdhix (lcat sdtag T X) i) (lam k k) g)) (sdtagatcat T X i h))
     (cong (lam m (sdtag_rect (lam q nat) m (lam k k) (sdtagat T i))) (sdhixcat T X i h))))))

; --- what the copy run keeps true: slots, bindings, terms. C the names copied, Z the cells run's
; slots of the names outside C, which a row may set again ---
(test
 (elq natgtbtr (pi n nat k nat m nat h1 (paths bool (natgtb n k) true) h2 (paths bool (natgtb n m) false) (paths bool (natgtb m k) true))
   (lam n (nind n (lam k m h1 h2 (absurd (nopathsfalsetotrue h1)))
     (lam n2 ih (lam k (nind k
       (lam m (nind m (lam h1 h2 (absurd (nopathstruetofalse h2))) (lam m2 r (lam h1 h2 rfl))))
       (lam k2 r (lam m (nind m (lam h1 h2 (absurd (nopathstruetofalse h2))) (lam m2 r2 (lam h1 h2 (ih k2 m2 h1 h2))))))))))))
 (defn sdfullb (pi w sdslot bool) (lam w (sdslot_rect (lam q bool) false (lam l false) (lam v true) w)))
 ; a read of a name of C finds a full slot
 (defn sdinvp (pi C (list nat) e (list sdbnd) s (list sdslot) m nat bool)
   (lam C e s m (orb (negb (lmem (npred m) C)) (orb (nateqb (sdlook e (npred m)) 0) (sdfullb (sdget s (npred (sdlook e (npred m)))))))))
 (defn sdinv (pi C (list nat) e (list sdbnd) s (list sdslot) t sdtm bool)
   (lam C e s t (lall nat (sdinvp C e s) (sdrn t))))
 ; a binding: its slot below n; a name of C bound outside Z; a snapshot only for a name of C
 (defn sdbndok (pi C (list nat) Z (list nat) T (list sdtag) n nat c nat k nat bool)
   (lam C Z T n c k (andb (natgtb n k) (andb (orb (negb (lmem c C)) (negb (lmem (sderix T k) Z)))
     (orb (sdisown (sdtagat T k)) (lmem c C))))))
 (defn sdcenv (pi C (list nat) Z (list nat) T (list sdtag) n nat e (list sdbnd) bool)
   (lam C Z T n e (lall sdbnd (lam p (sdbndok C Z T n (pr1 p) (pr2 p))) e)))
 (defn sdvalok (pi C (list nat) Z (list nat) T (list sdtag) s (list sdslot) v sdval bool)
   (lam C Z T s v (sdval_rect (lam q bool) (lam b true)
     (lam e x b (andb (sdcenv C Z T (llen sdslot s) e) (andb (sdpure b) (sdinv C e s b)))) v)))
 (defn sdslotv (pi C (list nat) Z (list nat) T (list sdtag) s (list sdslot) w sdslot bool)
   (lam C Z T s w (sdslot_rect (lam q bool) true (lam l false) (lam v (sdvalok C Z T s v)) w)))
 ; an own slot holds no outer slot and a good value; a snapshot's source lies outside Z
 (defn sdcslot (pi C (list nat) Z (list nat) T (list sdtag) s (list sdslot) i nat bool)
   (lam C Z T s i (sdtag_rect (lam q bool) (sdslotv C Z T s (sdget s i))
     (lam k (andb (negb (lmem k Z)) (sdslotv C Z T s (sdget s i)))) (sdtagat T i))))
 ; the store: a tag a slot, the cells run's slots N or more, each slot ok, a full snapshot
 ; holding its source erased
 (defn sdwf (pi C (list nat) Z (list nat) N nat T (list sdtag) s (list sdslot) UU)
   (lam C Z N T s (total2 a (paths nat (llen sdtag T) (llen sdslot s))
     (total2 b (paths bool (natgtb N (sdhcnt T)) false)
       (total2 c (pi i nat h (paths bool (natgtb (llen sdslot s) i) true) (paths bool (sdcslot C Z T s i) true))
         (pi i nat k nat v sdval h1 (paths sdtag (sdtagat T i) (sdsnp k)) h2 (paths sdslot (sdget s i) (sdfull v))
           (paths sdslot (sdget (sder T T s) k) (sdfull (sderval T v)))))))))
 ; a later store: tags added past the end, no shorter, every full slot still full
 (defn sdext (pi T (list sdtag) s (list sdslot) T2 (list sdtag) s2 (list sdslot) UU)
   (lam T s T2 s2 (total2 X (list sdtag) (total2 a (paths (list sdtag) T2 (lcat sdtag T X))
     (total2 b (paths bool (natgtb (llen sdslot s) (llen sdslot s2)) false)
       (pi i nat h (paths bool (sdfullb (sdget s i)) true) (paths bool (sdfullb (sdget s2 i)) true)))))))
 ; a result: both missing the name, both out of fuel, or the copy's value and store, erased,
 ; the cells run's, on a later good store
 (defn sdrel (pi C (list nat) Z (list nat) N nat T (list sdtag) s (list sdslot) rH sdres rB sdres UU)
   (lam C Z N T s rH rB (sdres_rect (lam q UU)
     (lam v s2 (total2 T2 (list sdtag) (total2 hx (sdext T s T2 s2) (total2 hw (sdwf C Z N T2 s2)
       (total2 hv (paths bool (sdvalok C Z T2 s2 v) true) (paths sdres rH (sdok (sderval T2 v) (sder T2 T2 s2))))))))
     (lam n (paths sdres rH (sdmiss n))) (paths sdres rH sdfuel) rB))))

; --- a later store keeps what an earlier one said: erasure, bindings, reads, values ---
(test
 (elq natgtbrefl (pi n nat (paths bool (natgtb n n) false)) (lam n (nind n rfl (lam j r r))))
 (elq natgtbtr2 (pi a nat b nat c nat h1 (paths bool (natgtb a b) false) h2 (paths bool (natgtb b c) false) (paths bool (natgtb a c) false))
   (lam a (nind a (lam b c h1 h2 rfl)
     (lam a2 ih (lam b (nind b (lam c h1 h2 (absurd (nopathstruetofalse h1)))
       (lam b2 r (lam c (nind c (lam h1 h2 (absurd (nopathstruetofalse h2))) (lam c2 r2 (lam h1 h2 (ih b2 c2 h1 h2))))))))))))
 (elq sdbndrng (pi C (list nat) Z (list nat) T (list sdtag) n nat c nat k nat h (paths bool (sdbndok C Z T n c k) true) (paths bool (natgtb n k) true))
   (lam C Z T n c k h (andbtruel (natgtb n k) (andb (orb (negb (lmem c C)) (negb (lmem (sderix T k) Z))) (orb (sdisown (sdtagat T k)) (lmem c C))) h)))
 (elq sdbndrest (pi C (list nat) Z (list nat) T (list sdtag) n nat c nat k nat h (paths bool (sdbndok C Z T n c k) true)
       (paths bool (andb (orb (negb (lmem c C)) (negb (lmem (sderix T k) Z))) (orb (sdisown (sdtagat T k)) (lmem c C))) true))
   (lam C Z T n c k h (andbtruer (natgtb n k) (andb (orb (negb (lmem c C)) (negb (lmem (sderix T k) Z))) (orb (sdisown (sdtagat T k)) (lmem c C))) h)))
 (elq sderenvcat (pi T (list sdtag) X (list sdtag) e (list sdbnd) h (paths bool (lall sdbnd (lam p (natgtb (llen sdtag T) (pr2 p))) e) true)
       (paths (list sdbnd) (sderenv (lcat sdtag T X) e) (sderenv T e)))
   (lam T X e (ind e (lam h rfl) (lam p t ih (lam h
     (rw (sderixcat T X (pr2 p) (andbtruel _ _ h)) (rw (ih (andbtruer _ _ h)) rfl)))))))
 (elq sdcenvrng (pi C (list nat) Z (list nat) T (list sdtag) n nat e (list sdbnd) h (paths bool (sdcenv C Z T n e) true)
       (paths bool (lall sdbnd (lam p (natgtb n (pr2 p))) e) true))
   (lam C Z T n e h (lallmono sdbnd (lam p (sdbndok C Z T n (pr1 p) (pr2 p))) (lam p (natgtb n (pr2 p)))
     (lam p hp (sdbndrng C Z T n (pr1 p) (pr2 p) hp)) e h)))
 (elq sdervalcat (pi C (list nat) Z (list nat) T (list sdtag) X (list sdtag) s (list sdslot) v sdval
       hT (paths nat (llen sdtag T) (llen sdslot s)) h (paths bool (sdvalok C Z T s v) true)
       (paths sdval (sderval (lcat sdtag T X) v) (sderval T v)))
   (lam C Z T X s v hT (ind v (lam b h rfl)
     (lam e x b h (cong (lam w (sdclo w x b)) (sderenvcat T X e
       (rw (sym hT) (sdcenvrng C Z T (llen sdslot s) e (andbtruel _ _ h)))))))))
 (elq sdbndmono (pi C (list nat) Z (list nat) T (list sdtag) X (list sdtag) n nat n2 nat c nat k nat
       hT (paths nat (llen sdtag T) n) hn (paths bool (natgtb n n2) false) h (paths bool (sdbndok C Z T n c k) true)
       (paths bool (sdbndok C Z (lcat sdtag T X) n2 c k) true))
   (lam C Z T X n n2 c k hT hn h
     (let hk (sdbndrng C Z T n c k h)
     (let hkT (the (paths bool (natgtb (llen sdtag T) k) true) (rw (sym hT) hk))
     (the (paths bool (andb (natgtb n2 k) (andb (orb (negb (lmem c C)) (negb (lmem (sderix (lcat sdtag T X) k) Z))) (orb (sdisown (sdtagat (lcat sdtag T X) k)) (lmem c C)))) true)
       (rw (sym (sderixcat T X k hkT)) (rw (sym (sdtagatcat T X k hkT))
         (andbboth (natgtb n2 k) (andb (orb (negb (lmem c C)) (negb (lmem (sderix T k) Z))) (orb (sdisown (sdtagat T k)) (lmem c C)))
           (natgtbtr n k n2 hk hn) (sdbndrest C Z T n c k h)))))))))
 (elq sdcenvmono (pi C (list nat) Z (list nat) T (list sdtag) X (list sdtag) n nat n2 nat e (list sdbnd)
       hT (paths nat (llen sdtag T) n) hn (paths bool (natgtb n n2) false) h (paths bool (sdcenv C Z T n e) true)
       (paths bool (sdcenv C Z (lcat sdtag T X) n2 e) true))
   (lam C Z T X n n2 e hT hn h (lallmono sdbnd (lam p (sdbndok C Z T n (pr1 p) (pr2 p))) (lam p (sdbndok C Z (lcat sdtag T X) n2 (pr1 p) (pr2 p)))
     (lam p hp (sdbndmono C Z T X n n2 (pr1 p) (pr2 p) hT hn hp)) e h)))
 (elq sdinvmono (pi C (list nat) e (list sdbnd) s (list sdslot) s2 (list sdslot) t sdtm
       hf (pi i nat h (paths bool (sdfullb (sdget s i)) true) (paths bool (sdfullb (sdget s2 i)) true))
       h (paths bool (sdinv C e s t) true) (paths bool (sdinv C e s2 t) true))
   (lam C e s s2 t hf h (lallmono nat (sdinvp C e s) (sdinvp C e s2)
     (lam m hm (orbmono2 _ _ _ (lam h2 (orbmono2 _ _ _ (lam h3 (hf (npred (sdlook e (npred m))) h3)) h2)) hm))
     (sdrn t) h)))
 (elq sdvalokmono (pi C (list nat) Z (list nat) T (list sdtag) s (list sdslot) T2 (list sdtag) s2 (list sdslot) v sdval
       hT (paths nat (llen sdtag T) (llen sdslot s)) hx (sdext T s T2 s2) h (paths bool (sdvalok C Z T s v) true)
       (paths bool (sdvalok C Z T2 s2 v) true))
   (lam C Z T s T2 s2 v hT hx (rw (sym (pr1 (pr2 hx))) (ind v (lam b h rfl)
     (lam e x b h (andbboth _ _ (sdcenvmono C Z T (pr1 hx) (llen sdslot s) (llen sdslot s2) e hT (pr1 (pr2 (pr2 hx))) (andbtruel _ _ h))
       (andbboth _ _ (andbtruel _ _ (andbtruer _ _ h)) (sdinvmono C e s s2 b (pr2 (pr2 (pr2 hx))) (andbtruer _ _ (andbtruer _ _ h))))))))))
 (elq sdextrefl (pi T (list sdtag) s (list sdslot) (sdext T s T s))
   (lam T s (tpair (lnil sdtag) (tpair (sym (lcatnil sdtag T)) (tpair (natgtbrefl (llen sdslot s)) (lam i h h))))))
 (elq sdexttr (pi T (list sdtag) s (list sdslot) T1 (list sdtag) s1 (list sdslot) T2 (list sdtag) s2 (list sdslot)
       h1 (sdext T s T1 s1) h2 (sdext T1 s1 T2 s2) (sdext T s T2 s2))
   (lam T s T1 s1 T2 s2 h1 h2 (tpair (lcat sdtag (pr1 h1) (pr1 h2))
     (tpair (trans (pr1 (pr2 h2)) (trans (cong (lam w (lcat sdtag w (pr1 h2))) (pr1 (pr2 h1))) (lcatassoc sdtag T (pr1 h1) (pr1 h2))))
       (tpair (natgtbtr2 _ _ _ (pr1 (pr2 (pr2 h1))) (pr1 (pr2 (pr2 h2))))
         (lam i h ((pr2 (pr2 (pr2 h2))) i ((pr2 (pr2 (pr2 h1))) i h)))))))))

; --- the erased store: its length, slots added past the end, a store whose values bind only
; slots below the tags' end erasing alike under more tags ---
(test
 (elq sdlenher (pi Tf (list sdtag) T (list sdtag) s (list sdslot) h (paths nat (llen sdtag T) (llen sdslot s))
       (paths nat (llen sdslot (sder Tf T s)) (sdhcnt T)))
   (lam Tf T (ind T
     (lam s (ind s (lam h rfl) (lam x t ih (lam h (absurd (negpaths0sx (llen sdslot t) h))))))
     (lam g t ih (lam s (ind s (lam h (absurd (negpathssx0 (llen sdtag t) h)))
       (lam x s2 r (lam h (ifb (sdisown g)
         (lam e (cong (lam n (succ n)) (ih s2 (cong (lam n (npred n)) h))))
         (lam e (ih s2 (cong (lam n (npred n)) h))))))))))))
 (elq sdercat (pi Tf (list sdtag) T (list sdtag) X (list sdtag) s (list sdslot) ys (list sdslot) h (paths nat (llen sdtag T) (llen sdslot s))
       (paths (list sdslot) (sder Tf (lcat sdtag T X) (lcat sdslot s ys)) (lcat sdslot (sder Tf T s) (sder Tf X ys))))
   (lam Tf T X (ind T
     (lam s (ind s (lam ys h rfl) (lam x t ih (lam ys h (absurd (negpaths0sx (llen sdslot t) h))))))
     (lam g t ih (lam s (ind s (lam ys h (absurd (negpathssx0 (llen sdtag t) h)))
       (lam x s2 r (lam ys h (ifb (sdisown g)
         (lam e (cong (lam w (lcons sdslot (sderslot Tf x) w)) (ih s2 ys (cong (lam n (npred n)) h))))
         (lam e (ih s2 ys (cong (lam n (npred n)) h))))))))))))
 ; a slot whose value binds only slots below n
 (defn sdslotrng (pi n nat w sdslot bool)
   (lam n w (sdslot_rect (lam q bool) true (lam l true)
     (lam v (sdval_rect (lam q bool) (lam b true) (lam e x b (lall sdbnd (lam p (natgtb n (pr2 p))) e)) v)) w)))
 (elq sderslotcat (pi T (list sdtag) X (list sdtag) w sdslot h (paths bool (sdslotrng (llen sdtag T) w) true)
       (paths sdslot (sderslot (lcat sdtag T X) w) (sderslot T w)))
   (lam T X w (sdslot_rect (lam w (pi h (paths bool (sdslotrng (llen sdtag T) w) true) (paths sdslot (sderslot (lcat sdtag T X) w) (sderslot T w))))
     (lam h rfl) (lam l h rfl)
     (lam v (ind v (lam b h rfl) (lam e x b h (cong (lam u (sdfull (sdclo u x b))) (sderenvcat T X e h))))) w)))
 (elq sdersame (pi Tf (list sdtag) X (list sdtag) T (list sdtag) s (list sdslot) h (paths bool (lall sdslot (sdslotrng (llen sdtag Tf)) s) true)
       (paths (list sdslot) (sder (lcat sdtag Tf X) T s) (sder Tf T s)))
   (lam Tf X T (ind T (lam s h rfl)
     (lam g t ih (lam s (ind s (lam h rfl)
       (lam x s2 r (lam h (ifb (sdisown g)
         (lam e (rw (sderslotcat Tf X x (andbtruel _ _ h)) (rw (ih s2 (andbtruer _ _ h)) rfl)))
         (lam e (ih s2 (andbtruer _ _ h))))))))))))
 ; what holds at every index below the length holds along the list
 (elq sdallget (pi P (pi w sdslot bool) s (list sdslot) h (pi i nat hi (paths bool (natgtb (llen sdslot s) i) true) (paths bool (P (sdget s i)) true))
       (paths bool (lall sdslot P s) true))
   (lam P s (ind s (lam h rfl)
     (lam x t ih (lam h (andbboth (P x) (lall sdslot P t) (h 0 rfl) (ih (lam i hi (h (succ i) hi)))))))))
 ; a good slot binds only below the store's end
 (elq sdslotvrng (pi C (list nat) Z (list nat) T (list sdtag) s (list sdslot) w sdslot h (paths bool (sdslotv C Z T s w) true)
       (paths bool (sdslotrng (llen sdslot s) w) true))
   (lam C Z T s w (sdslot_rect (lam w (pi h (paths bool (sdslotv C Z T s w) true) (paths bool (sdslotrng (llen sdslot s) w) true)))
     (lam h rfl) (lam l h rfl)
     (lam v (ind v (lam b h rfl) (lam e x b h (sdcenvrng C Z T (llen sdslot s) e (andbtruel _ _ h))))) w)))
 (elq sdcslotv (pi C (list nat) Z (list nat) T (list sdtag) s (list sdslot) i nat h (paths bool (sdcslot C Z T s i) true)
       (paths bool (sdslotv C Z T s (sdget s i)) true))
   (lam C Z T s i (ind (sdtagat T i) (lam h h) (lam k h (andbtruer _ _ h)))))
 (elq sdwfrng (pi C (list nat) Z (list nat) N nat T (list sdtag) s (list sdslot) hw (sdwf C Z N T s)
       (paths bool (lall sdslot (sdslotrng (llen sdtag T)) s) true))
   (lam C Z N T s hw (rw (sym (pr1 hw)) (sdallget (sdslotrng (llen sdslot s)) s
     (lam i hi (sdslotvrng C Z T s (sdget s i) (sdcslotv C Z T s i ((pr1 (pr2 (pr2 hw))) i hi))))))))
)

; --- a slot added past the end: the bounds, the tags, and the slot lemmas it wants ---
(test
 (elq natgtbsn (pi n nat (paths bool (natgtb n (succ n)) false)) (lam n (nind n rfl (lam j r r))))
 (elq natgtbsucceq (pi n nat i nat h (paths bool (natgtb (succ n) i) true) h2 (paths bool (natgtb n i) false) (paths nat i n))
   (lam n (nind n
     (lam i (nind i (lam h h2 rfl) (lam j r (lam h h2 (absurd (nopathsfalsetotrue h))))))
     (lam n2 ih (lam i (nind i (lam h h2 (absurd (nopathstruetofalse h2))) (lam j r (lam h h2 (cong (lam w (succ w)) (ih j h h2))))))))))
 (elq sdgetcat (pi A (list sdslot) B (list sdslot) k nat h (paths bool (natgtb (llen sdslot A) k) true)
       (paths sdslot (sdget (lcat sdslot A B) k) (sdget A k)))
   (lam A B (ind A (lam k h (absurd (nopathsfalsetotrue h)))
     (lam x t ih (lam k (nind k (lam h rfl) (lam j r (lam h (ih j h)))))))))
 (elq sdfullrng (pi s (list sdslot) i nat h (paths bool (sdfullb (sdget s i)) true) (paths bool (natgtb (llen sdslot s) i) true))
   (lam s i h (ifb (natgtb (llen sdslot s) i) (lam e rfl)
     (lam e (absurd (nopathstruetofalse (trans (sym h) (maponpaths sdslot bool sdfullb (sdget s i) sdempty (sdgetout s i e)))))))))
 (elq sdhcntle (pi T (list sdtag) X (list sdtag) (paths bool (natgtb (sdhcnt T) (sdhcnt (lcat sdtag T X))) false))
   (lam T X (ind T rfl (lam g t ih (ifb (sdisown g) (lam e ih) (lam e ih))))))
 (elq sdtagatlast (pi T (list sdtag) g sdtag (paths sdtag (sdtagat (lcat sdtag T (lcons sdtag g (lnil sdtag))) (llen sdtag T)) g))
   (lam T g (ind T rfl (lam x t ih ih))))
 (elq sdhixlast (pi T (list sdtag) X (list sdtag) (paths nat (sdhix (lcat sdtag T X) (llen sdtag T)) (sdhcnt T)))
   (lam T X (ind T (ind X rfl (lam x t ih rfl)) (lam g t ih (ifb (sdisown g) (lam e (cong (lam w (succ w)) ih)) (lam e ih))))))
 (elq sdslotvmono (pi C (list nat) Z (list nat) T (list sdtag) s (list sdslot) T2 (list sdtag) s2 (list sdslot) w sdslot
       hT (paths nat (llen sdtag T) (llen sdslot s)) hx (sdext T s T2 s2) h (paths bool (sdslotv C Z T s w) true)
       (paths bool (sdslotv C Z T2 s2 w) true))
   (lam C Z T s T2 s2 w hT hx (sdslot_rect (lam w (pi h (paths bool (sdslotv C Z T s w) true) (paths bool (sdslotv C Z T2 s2 w) true)))
     (lam h rfl) (lam l h (absurd (nopathsfalsetotrue h))) (lam v h (sdvalokmono C Z T s T2 s2 v hT hx h)) w)))
 ; a slot whose tag and contents stand still keeps its say on a later store
 (elq sdcslotmono (pi C (list nat) Z (list nat) T (list sdtag) s (list sdslot) T2 (list sdtag) s2 (list sdslot) i nat
       hT (paths nat (llen sdtag T) (llen sdslot s)) hx (sdext T s T2 s2)
       ht (paths sdtag (sdtagat T2 i) (sdtagat T i)) hs (paths sdslot (sdget s2 i) (sdget s i))
       h (paths bool (sdcslot C Z T s i) true) (paths bool (sdcslot C Z T2 s2 i) true))
   (lam C Z T s T2 s2 i hT hx ht hs h
     (the (paths bool (sdtag_rect (lam q bool) (sdslotv C Z T2 s2 (sdget s2 i)) (lam k (andb (negb (lmem k Z)) (sdslotv C Z T2 s2 (sdget s2 i)))) (sdtagat T2 i)) true)
       (rw (sym ht) (rw (sym hs)
         (let h2 (the (paths bool (sdtag_rect (lam q bool) (sdslotv C Z T s (sdget s i)) (lam k (andb (negb (lmem k Z)) (sdslotv C Z T s (sdget s i)))) (sdtagat T i)) true) h)
         (rev h2 (ind (sdtagat T i)
           (lam h2 (sdslotvmono C Z T s T2 s2 (sdget s i) hT hx h2))
           (lam k h2 (andbboth _ _ (andbtruel _ _ h2) (sdslotvmono C Z T s T2 s2 (sdget s i) hT hx (andbtruer _ _ h2)))))))))))))

; --- one slot added past the end, tagged g: a snapshot whose source holds it erased, or an own
; slot; the store stays good, later, and erases to the old one with the new slot if own ---
(test
 (defn sdtagok (pi C (list nat) Z (list nat) T (list sdtag) s (list sdslot) g sdtag w sdslot bool)
   (lam C Z T s g w (sdtag_rect (lam q bool) (sdslotv C Z T s w) (lam k (andb (negb (lmem k Z)) (sdslotv C Z T s w))) g)))
 (elq sdtagokv (pi C (list nat) Z (list nat) T (list sdtag) s (list sdslot) g sdtag w sdslot h (paths bool (sdtagok C Z T s g w) true)
       (paths bool (sdslotv C Z T s w) true))
   (lam C Z T s g w h (rev h (ind g (lam h h) (lam k h (andbtruer _ _ h))))))
 (elq sdtagokmono (pi C (list nat) Z (list nat) T (list sdtag) s (list sdslot) T2 (list sdtag) s2 (list sdslot) g sdtag w sdslot
       hT (paths nat (llen sdtag T) (llen sdslot s)) hx (sdext T s T2 s2) h (paths bool (sdtagok C Z T s g w) true)
       (paths bool (sdtagok C Z T2 s2 g w) true))
   (lam C Z T s T2 s2 g w hT hx h (rev h (ind g
     (lam h (sdslotvmono C Z T s T2 s2 w hT hx h))
     (lam k h (andbboth _ _ (andbtruel _ _ h) (sdslotvmono C Z T s T2 s2 w hT hx (andbtruer _ _ h))))))))
 (elq sdcslotat (pi C (list nat) Z (list nat) T (list sdtag) s (list sdslot) i nat g sdtag w sdslot
       ht (paths sdtag (sdtagat T i) g) hs (paths sdslot (sdget s i) w) h (paths bool (sdtagok C Z T s g w) true)
       (paths bool (sdcslot C Z T s i) true))
   (lam C Z T s i g w ht hs h
     (the (paths bool (sdtag_rect (lam q bool) (sdslotv C Z T s (sdget s i)) (lam k (andb (negb (lmem k Z)) (sdslotv C Z T s (sdget s i)))) (sdtagat T i)) true)
       (rw (sym ht) (rw (sym hs) h)))))
 (elq sdcslottagok (pi C (list nat) Z (list nat) T (list sdtag) s (list sdslot) i nat h (paths bool (sdcslot C Z T s i) true)
       (paths bool (sdtagok C Z T s (sdtagat T i) (sdget s i)) true))
   (lam C Z T s i h h))
 (elq sdwfnew (pi C (list nat) Z (list nat) N nat T (list sdtag) s (list sdslot) g sdtag w sdslot hw (sdwf C Z N T s)
       hg (paths bool (sdtagok C Z T s g w) true)
       ha (pi k nat v sdval h1 (paths sdtag g (sdsnp k)) h2 (paths sdslot w (sdfull v)) (paths sdslot (sdget (sder T T s) k) (sdfull (sderval T v))))
       (total2 hx (sdext T s (lcat sdtag T (lcons sdtag g (lnil sdtag))) (sdnew s w))
         (total2 hw2 (sdwf C Z N (lcat sdtag T (lcons sdtag g (lnil sdtag))) (sdnew s w))
           (paths (list sdslot) (sder (lcat sdtag T (lcons sdtag g (lnil sdtag))) (lcat sdtag T (lcons sdtag g (lnil sdtag))) (sdnew s w))
             (lcat sdslot (sder T T s) (sder T (lcons sdtag g (lnil sdtag)) (lcons sdslot w (lnil sdslot))))))))
   (lam C Z N T s g w hw hg ha
     (let hT (the (paths nat (llen sdtag T) (llen sdslot s)) (pr1 hw))
     (let hx (the (sdext T s (lcat sdtag T (lcons sdtag g (lnil sdtag))) (sdnew s w))
               (tpair (lcons sdtag g (lnil sdtag)) (tpair rfl
                 (tpair (the (paths bool (natgtb (llen sdslot s) (llen sdslot (sdnew s w))) false) (rw (sym (sdlennew s w)) (natgtbsn (llen sdslot s))))
                   (lam i h (the (paths bool (sdfullb (sdget (sdnew s w) i)) true) (rw (sym (sdgetnew s w i (sdfullrng s i h))) h)))))))
     (let hgv (sdtagokv C Z T s g w hg)
     (let hwr (the (paths bool (sdslotrng (llen sdtag T) w) true) (rw (sym hT) (sdslotvrng C Z T s w hgv)))
     (let hE (the (paths (list sdslot) (sder (lcat sdtag T (lcons sdtag g (lnil sdtag))) (lcat sdtag T (lcons sdtag g (lnil sdtag))) (sdnew s w))
                 (lcat sdslot (sder T T s) (sder T (lcons sdtag g (lnil sdtag)) (lcons sdslot w (lnil sdslot)))))
               (trans (sdersame T (lcons sdtag g (lnil sdtag)) (lcat sdtag T (lcons sdtag g (lnil sdtag))) (sdnew s w)
                        (rw (sym (lallcat sdslot (sdslotrng (llen sdtag T)) s (lcons sdslot w (lnil sdslot))))
                          (andbboth _ _ (sdwfrng C Z N T s hw) (andbboth _ _ hwr rfl))))
                 (sdercat T T (lcons sdtag g (lnil sdtag)) s (lcons sdslot w (lnil sdslot)) hT)))
     (let hti (the (paths sdtag (sdtagat (lcat sdtag T (lcons sdtag g (lnil sdtag))) (llen sdslot s)) g) (rw hT (sdtagatlast T g)))
     (let hgv2 (sdtagokmono C Z T s (lcat sdtag T (lcons sdtag g (lnil sdtag))) (sdnew s w) g w hT hx hg)
     ; the old agreement, and the erased value unmoved by the new tag, for a slot below the old end
     (let old (the (pi i nat k nat v sdval e (paths bool (natgtb (llen sdslot s) i) true) h1 (paths sdtag (sdtagat (lcat sdtag T (lcons sdtag g (lnil sdtag))) i) (sdsnp k))
                     h2 (paths sdslot (sdget (sdnew s w) i) (sdfull v))
                     (total2 a (paths sdslot (sdget (sder T T s) k) (sdfull (sderval T v))) (paths bool (sdvalok C Z T s v) true)))
               (lam i k v e h1 h2
                 (let eT (the (paths bool (natgtb (llen sdtag T) i) true) (rw (sym hT) e))
                 (let h1o (trans (sym (sdtagatcat T (lcons sdtag g (lnil sdtag)) i eT)) h1)
                 (let h2o (trans (sym (sdgetnew s w i e)) h2)
                 (tpair ((pr2 (pr2 (pr2 hw))) i k v h1o h2o)
                   (transportf sdslot (lam u (paths bool (sdslotv C Z T s u) true)) (sdget s i) (sdfull v) h2o
                     (sdtagokv C Z T s (sdtagat T i) (sdget s i) (sdcslottagok C Z T s i ((pr1 (pr2 (pr2 hw))) i e))))))))))
     (let new (the (pi k nat v sdval h1 (paths sdtag g (sdsnp k)) h2 (paths sdslot w (sdfull v))
                     (total2 a (paths sdslot (sdget (sder T T s) k) (sdfull (sderval T v))) (paths bool (sdvalok C Z T s v) true)))
               (lam k v h1 h2 (tpair (ha k v h1 h2) (transportf sdslot (lam u (paths bool (sdslotv C Z T s u) true)) w (sdfull v) h2 hgv))))
     ; either way the source's slot in the old erasure, so in the new
     (let fin (the (pi k nat v sdval a (paths sdslot (sdget (sder T T s) k) (sdfull (sderval T v))) hv (paths bool (sdvalok C Z T s v) true)
                     (paths sdslot (sdget (sder (lcat sdtag T (lcons sdtag g (lnil sdtag))) (lcat sdtag T (lcons sdtag g (lnil sdtag))) (sdnew s w)) k)
                       (sdfull (sderval (lcat sdtag T (lcons sdtag g (lnil sdtag))) v))))
               (lam k v a hv (rw (sym hE) (rw (sym (sdervalcat C Z T (lcons sdtag g (lnil sdtag)) s v hT hv))
                 (trans (sdgetcat (sder T T s) (sder T (lcons sdtag g (lnil sdtag)) (lcons sdslot w (lnil sdslot))) k
                          (sdfullrng (sder T T s) k (maponpaths sdslot bool sdfullb (sdget (sder T T s) k) (sdfull (sderval T v)) a))) a)))))
     (tpair hx (tpair
       (tpair (trans (llencat sdtag T (lcons sdtag g (lnil sdtag))) (trans (cong (lam n (add n 1)) hT) (sym (llencat sdslot s (lcons sdslot w (lnil sdslot))))))
         (tpair (natgtbtr2 N (sdhcnt T) (sdhcnt (lcat sdtag T (lcons sdtag g (lnil sdtag)))) (pr1 (pr2 hw)) (sdhcntle T (lcons sdtag g (lnil sdtag))))
           (tpair (lam i hi (ifb (natgtb (llen sdslot s) i)
               (lam e (sdcslotmono C Z T s (lcat sdtag T (lcons sdtag g (lnil sdtag))) (sdnew s w) i hT hx
                 (sdtagatcat T (lcons sdtag g (lnil sdtag)) i (the (paths bool (natgtb (llen sdtag T) i) true) (rw (sym hT) e)))
                 (sdgetnew s w i e) ((pr1 (pr2 (pr2 hw))) i e)))
               (lam e (let eqi (natgtbsucceq (llen sdslot s) i (transportf nat (lam n (paths bool (natgtb n i) true)) (llen sdslot (sdnew s w)) (succ (llen sdslot s)) (sdlennew s w) hi) e)
                 (rw (sym eqi) (sdcslotat C Z (lcat sdtag T (lcons sdtag g (lnil sdtag))) (sdnew s w) (llen sdslot s) g w hti (sdgetnewat s w) hgv2))))))
             (lam i k v h1 h2 (ifb (natgtb (llen sdslot s) i)
               (lam e (let o (old i k v e h1 h2) (fin k v (pr1 o) (pr2 o))))
               (lam e (let eqi (natgtbsucceq (llen sdslot s) i (transportf nat (lam n (paths bool (natgtb n i) true)) (llen sdslot (sdnew s w)) (succ (llen sdslot s)) (sdlennew s w) (sdfullrng (sdnew s w) i (maponpaths sdslot bool sdfullb (sdget (sdnew s w) i) (sdfull v) h2))) e)
                 (let o (new k v (trans (sym hti) (rw eqi h1)) (trans (sym (sdgetnewat s w)) (rw eqi h2))) (fin k v (pr1 o) (pr2 o))))))))))
       hE)))))))))))))))
