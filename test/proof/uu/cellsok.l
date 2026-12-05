; --- the copy run's slots, tagged: its own, one a slot of the cells run; or a snapshot of one ---
(test
 (defind sdtag () () (sdown () sdtag) (sdsnp (k nat) sdtag))
 (defn sdisown (pi g sdtag bool) (lam g (sdtag_rect (lam q bool) true (lam k false) g)))
 ; slot i's tag, a snapshot of 0 past the end
 (defn sdtagat (pi T (list sdtag) i nat sdtag) (lam T (lrec sdtag (lam q (pi i nat sdtag)) (lam i (sdsnp 0))
   (lam g t ih (lam i (nat_rect (lam q sdtag) g (lam j r (ih j)) i))) T)))
 ; the cells run's slot for own slot i: the own slots before it
 (defn sdhix (pi T (list sdtag) i nat nat) (lam T (lrec sdtag (lam q (pi i nat nat)) (lam i 0)
   (lam g t ih (lam i (nat_rect (lam q nat) 0 (lam j r (bool_rect (lam q nat) (succ (ih j)) (ih j) (sdisown g))) i))) T)))
 (defn sdhcnt (pi T (list sdtag) nat) (lam T (lrec sdtag (lam q nat) 0 (lam g t ih (bool_rect (lam q nat) (succ ih) ih (sdisown g))) T)))
 ; erased: a slot's index in the cells run, a binding's, a value's, a slot's, the store
 (defn sderix (pi T (list sdtag) i nat nat) (lam T i (sdtag_rect (lam q nat) (sdhix T i) (lam k k) (sdtagat T i))))
 (defn sderenv (pi T (list sdtag) e (list sdbnd) (list sdbnd)) (lam T e (lmap sdbnd sdbnd (lam p (tpair (pr1 p) (sderix T (pr2 p)))) e)))
 (defn sderval (pi T (list sdtag) v sdval sdval) (lam T v (sdval_rect (lam q sdval) (lam b (sdvnum b)) (lam e x b (sdclo (sderenv T e) x b)) v)))
 (defn sderslot (pi T (list sdtag) w sdslot sdslot) (lam T w (sdslot_rect (lam q sdslot) sdempty (lam l (sdouter l)) (lam v (sdfull (sderval T v))) w)))
 (defn sder (pi Tf (list sdtag) T (list sdtag) s (list sdslot) (list sdslot)) (lam Tf T (lrec sdtag (lam q (pi s (list sdslot) (list sdslot)))
   (lam s (lnil sdslot))
   (lam g t ih (lam s (lrec sdslot (lam q (list sdslot)) (lnil sdslot)
     (lam x s2 r (bool_rect (lam q (list sdslot)) (lcons sdslot (sderslot Tf x) (ih s2)) (ih s2) (sdisown g))) s)))
   T))))

; --- reading and writing an own slot through the erasure ---
(test
 (elq sderget
   (pi Tf (list sdtag) T (list sdtag) s (list sdslot) i nat ho (paths bool (sdisown (sdtagat T i)) true) hl (paths bool (natgtb (llen sdslot s) i) true) (paths
     sdslot (sdget (sder Tf T s) (sdhix T i)) (sderslot Tf (sdget s i))))
   (lam Tf T (ind T (lam s i ho hl (absurd (nopathsfalsetotrue ho))) (lam g t ih (lam s (ind s (lam i ho hl (absurd (nopathsfalsetotrue hl))) (lam x s2 r (lam i (nind
     i (lam ho hl (ifb (sdisown g) (lam e rfl) (lam e (absurd (nopathsfalsetotrue (trans (sym e) ho))))))
     (lam j z ho hl (ifb (sdisown g) (lam e (ih s2 j ho hl)) (lam e (ih s2 j ho hl))))))))))))))

; --- looking a name up through the erasure, and what lall over the bindings gives the one found ---
(test
 (elq sdlookerenv
   (pi T (list sdtag) e (list sdbnd) n nat (paths nat (sdlook (sderenv T e) n) (nat_rect (lam q nat) 0 (lam l r (succ (sderix T l))) (sdlook e n))))
   (lam T e n (ind e rfl (lam p t ih (ifb (nateqb n (pr1 p)) (lam e rfl) (lam e ih))))))
 (elq sdlookall
   (pi P (pi n nat l nat bool) e (list sdbnd) n nat l nat h (paths bool (lall sdbnd (lam p (P (pr1 p) (pr2 p))) e) true) hl (paths nat (sdlook e n) (succ l)) (paths
     bool (P n l) true))
   (lam P e n l (ind e (lam h hl (absurd (negpaths0sx l hl))) (lam p t ih (lam h hl (ifb (nateqb n (pr1 p))
     (lam eq (rw (sym (nateqbtopaths n (pr1 p) eq)) (rw
       (maponpaths nat nat (lam z (npred z)) (succ (pr2 p)) (succ l) (trans (sym (cong (lam w (bool_rect (lam q nat) (succ (pr2 p)) (sdlook t n) w)) eq)) hl))
       (andbtruel _ _ h))))
     (lam eq (ih (andbtruer _ _ h) (trans (sym (cong (lam w (bool_rect (lam q nat) (succ (pr2 p)) (sdlook t n) w)) eq)) hl)))))))))
 ; tags, the own count before, and the erased index, unmoved by slots added past i
 (elq sdtagatcat (pi T (list sdtag) X (list sdtag) i nat h (paths bool (natgtb (llen sdtag T) i) true) (paths sdtag (sdtagat (lcat sdtag T X) i) (sdtagat T i))) (lam
   T X (ind T (lam i h (absurd (nopathsfalsetotrue h))) (lam g t ih (lam i (nind i (lam h rfl) (lam j r (lam h (ih j h)))))))))
 (elq sdhixcat (pi T (list sdtag) X (list sdtag) i nat h (paths bool (natgtb (llen sdtag T) i) true) (paths nat (sdhix (lcat sdtag T X) i) (sdhix T i))) (lam T
   X
   (ind T (lam i h (absurd (nopathsfalsetotrue h))) (lam g t ih (lam i (nind i (lam h rfl) (lam j r (lam h (cong
     (lam w (bool_rect (lam q nat) (succ w) w (sdisown g))) (ih j h))))))))))
 (elq sderixcat (pi T (list sdtag) X (list sdtag) i nat h (paths bool (natgtb (llen sdtag T) i) true) (paths nat (sderix (lcat sdtag T X) i) (sderix T i))) (lam
   T X i h
   (trans (cong (lam g (sdtag_rect (lam q nat) (sdhix (lcat sdtag T X) i) (lam k k) g)) (sdtagatcat T X i h)) (cong
     (lam m (sdtag_rect (lam q nat) m (lam k k) (sdtagat T i))) (sdhixcat T X i h))))))

; --- what the copy run keeps true: slots, bindings, terms. C the names copied, Z the cells run's
; slots of the names outside C, which a row may set again ---
(test
 (elq natgtbtr (pi n nat k nat m nat h1 (paths bool (natgtb n k) true) h2 (paths bool (natgtb n m) false) (paths bool (natgtb m k) true)) (lam n (nind n
   (lam k m h1 h2 (absurd (nopathsfalsetotrue h1)))
   (lam n2 ih (lam k (nind k (lam m (nind m (lam h1 h2 (absurd (nopathstruetofalse h2))) (lam m2 r (lam h1 h2 rfl)))) (lam k2 r (lam m (nind m
     (lam h1 h2 (absurd (nopathstruetofalse h2))) (lam m2 r2 (lam h1 h2 (ih k2 m2 h1 h2))))))))))))
 (defn sdfullb (pi w sdslot bool) (lam w (sdslot_rect (lam q bool) false (lam l false) (lam v true) w)))
 ; a read of a name of C finds a full slot
 (defn sdinvp (pi C (list nat) e (list sdbnd) s (list sdslot) m nat bool) (lam C e s m (orb (negb (lmem (npred m) C)) (orb (nateqb (sdlook e (npred m)) 0) (sdfullb (sdget
   s (npred (sdlook e (npred m)))))))))
 (defn sdinv (pi C (list nat) e (list sdbnd) s (list sdslot) t sdtm bool) (lam C e s t (lall nat (sdinvp C e s) (sdrn t))))
 ; a binding: its slot below n; a name of C bound outside Z; a snapshot only for a name of C
 (defn sdbndok (pi C (list nat) Z (list nat) T (list sdtag) n nat c nat k nat bool) (lam C Z T n c k (andb (natgtb n k) (andb
   (orb (negb (lmem c C)) (negb (lmem (sderix T k) Z))) (orb (sdisown (sdtagat T k)) (lmem c C))))))
 (defn sdcenv (pi C (list nat) Z (list nat) T (list sdtag) n nat e (list sdbnd) bool) (lam C Z T n e (lall sdbnd (lam p (sdbndok C Z T n (pr1 p) (pr2 p))) e)))
 (defn sdvalok (pi C (list nat) Z (list nat) T (list sdtag) s (list sdslot) v sdval bool) (lam C Z T s v (sdval_rect (lam q bool) (lam b true)
   (lam e x b (andb (sdcenv C Z T (llen sdslot s) e) (andb (sdpure b) (sdinv C e s b)))) v)))
 (defn sdslotv (pi C (list nat) Z (list nat) T (list sdtag) s (list sdslot) w sdslot bool) (lam C Z T s w (sdslot_rect (lam q bool) true (lam l false)
   (lam v (sdvalok C Z T s v)) w)))
 ; an own slot holds no outer slot and a good value; a snapshot's source lies outside Z
 (defn sdcslot (pi C (list nat) Z (list nat) T (list sdtag) s (list sdslot) i nat bool) (lam C Z T s i (sdtag_rect (lam q bool) (sdslotv C Z T s (sdget s i))
   (lam k (andb (negb (lmem k Z)) (sdslotv C Z T s (sdget s i)))) (sdtagat T i))))
 ; the store: a tag a slot, the cells run's slots N or more, each slot ok, a full snapshot
 ; holding its source erased
 (defn sdwf (pi C (list nat) Z (list nat) N nat T (list sdtag) s (list sdslot) UU) (lam C Z N T s (total2 a (paths nat (llen sdtag T) (llen sdslot s)) (total2 b
   (paths bool (natgtb N (sdhcnt T)) false)
   (total2 c (pi i nat h (paths bool (natgtb (llen sdslot s) i) true) (paths bool (sdcslot C Z T s i) true)) (pi i nat k nat v sdval h1
     (paths sdtag (sdtagat T i) (sdsnp k)) h2 (paths sdslot (sdget s i) (sdfull v)) (paths sdslot (sdget (sder T T s) k) (sdfull (sderval T v)))))))))
 ; a later store: tags added past the end, no shorter, every full slot still full
 (defn sdextw (pi T (list sdtag) s (list sdslot) T2 (list sdtag) s2 (list sdslot) UU) (lam T s T2 s2 (total2 X (list sdtag) (total2 a
   (paths (list sdtag) T2 (lcat sdtag T X))
   (total2 b (paths bool (natgtb (llen sdslot s) (llen sdslot s2)) false) (pi i nat h (paths bool (sdfullb (sdget s i)) true) (paths bool (sdfullb (sdget s2 i)) true)))))))
 ; and every old slot as it was
 (defn sdext (pi T (list sdtag) s (list sdslot) T2 (list sdtag) s2 (list sdslot) UU) (lam T s T2 s2 (total2 X (list sdtag) (total2 a
   (paths (list sdtag) T2 (lcat sdtag T X))
   (total2 b (paths bool (natgtb (llen sdslot s) (llen sdslot s2)) false) (total2 c
     (pi i nat h (paths bool (sdfullb (sdget s i)) true) (paths bool (sdfullb (sdget s2 i)) true))
     (pi i nat h (paths bool (natgtb (llen sdslot s) i) true) (paths sdslot (sdget s2 i) (sdget s i)))))))))
 ; a result: both missing the name, both out of fuel, or the copy's value and store, erased,
 ; the cells run's, on a later good store
 (defn sdrel (pi C (list nat) Z (list nat) N nat T (list sdtag) s (list sdslot) rH sdres rB sdres UU) (lam C Z N T s rH rB (sdres_rect (lam q UU)
   (lam v s2 (total2 T2 (list sdtag) (total2 hx (sdext T s T2 s2) (total2 hw (sdwf C Z N T2 s2) (total2 hv (paths bool (sdvalok C Z T2 s2 v) true) (paths sdres
     rH (sdok (sderval T2 v) (sder T2 T2 s2))))))))
   (lam n (paths sdres rH (sdmiss n))) (paths sdres rH sdfuel) rB))))

; --- a later store keeps what an earlier one said: erasure, bindings, reads, values ---
(test
 (elq natgtbrefl (pi n nat (paths bool (natgtb n n) false)) (lam n (nind n rfl (lam j r r))))
 (elq natgtbtr2 (pi a nat b nat c nat h1 (paths bool (natgtb a b) false) h2 (paths bool (natgtb b c) false) (paths bool (natgtb a c) false)) (lam a (nind a
   (lam b c h1 h2 rfl)
   (lam a2 ih (lam b (nind b (lam c h1 h2 (absurd (nopathstruetofalse h1))) (lam b2 r (lam c (nind c (lam h1 h2 (absurd (nopathstruetofalse h2))) (lam c2 r2 (lam
     h1 h2 (ih b2 c2 h1 h2))))))))))))
 (elq sdbndrng (pi C (list nat) Z (list nat) T (list sdtag) n nat c nat k nat h (paths bool (sdbndok C Z T n c k) true) (paths bool (natgtb n k) true)) (lam C Z
   T n c k h (andbtruel (natgtb n k) (andb (orb (negb (lmem c C)) (negb (lmem (sderix T k) Z))) (orb (sdisown (sdtagat T k)) (lmem c C))) h)))
 (elq sdbndrest
   (pi C (list nat) Z (list nat) T (list sdtag) n nat c nat k nat h (paths bool (sdbndok C Z T n c k) true) (paths bool
     (andb (orb (negb (lmem c C)) (negb (lmem (sderix T k) Z))) (orb (sdisown (sdtagat T k)) (lmem c C))) true))
   (lam C Z T n c k h (andbtruer (natgtb n k) (andb (orb (negb (lmem c C)) (negb (lmem (sderix T k) Z))) (orb (sdisown (sdtagat T k)) (lmem c C))) h)))
 (elq sderenvcat
   (pi T (list sdtag) X (list sdtag) e (list sdbnd) h (paths bool (lall sdbnd (lam p (natgtb (llen sdtag T) (pr2 p))) e) true) (paths (list sdbnd)
     (sderenv (lcat sdtag T X) e) (sderenv T e)))
   (lam T X e (ind e (lam h rfl) (lam p t ih (lam h (rw (sderixcat T X (pr2 p) (andbtruel _ _ h)) (rw (ih (andbtruer _ _ h)) rfl)))))))
 (elq sdcenvrng
   (pi C (list nat) Z (list nat) T (list sdtag) n nat e (list sdbnd) h (paths bool (sdcenv C Z T n e) true) (paths bool
     (lall sdbnd (lam p (natgtb n (pr2 p))) e) true))
   (lam C Z T n e h (lallmono sdbnd (lam p (sdbndok C Z T n (pr1 p) (pr2 p))) (lam p (natgtb n (pr2 p))) (lam p hp (sdbndrng C Z T n (pr1 p) (pr2 p) hp)) e h)))
 (elq sdervalcat
   (pi C (list nat) Z (list nat) T (list sdtag) X (list sdtag) s (list sdslot) v sdval hT (paths nat (llen sdtag T) (llen sdslot s)) h
     (paths bool (sdvalok C Z T s v) true) (paths sdval (sderval (lcat sdtag T X) v) (sderval T v)))
   (lam C Z T X s v hT (ind v (lam b h rfl) (lam e x b h (cong (lam w (sdclo w x b)) (sderenvcat T X e (rw (sym hT) (sdcenvrng C Z T (llen sdslot s) e (andbtruel
     _ _ h)))))))))
 (elq sdbndmono
   (pi C (list nat) Z (list nat) T (list sdtag) X (list sdtag) n nat n2 nat c nat k nat hT (paths nat (llen sdtag T) n) hn (paths bool (natgtb n n2) false) h
     (paths bool (sdbndok C Z T n c k) true) (paths bool (sdbndok C Z (lcat sdtag T X) n2 c k) true))
   (lam C Z T X n n2 c k hT hn h (let hk (sdbndrng C Z T n c k h) (let hkT (the (paths bool (natgtb (llen sdtag T) k) true) (rw (sym hT) hk)) (the
     (paths bool
       (andb (natgtb n2 k) (andb (orb (negb (lmem c C)) (negb (lmem (sderix (lcat sdtag T X) k) Z))) (orb (sdisown (sdtagat (lcat sdtag T X) k)) (lmem c C))))
       true)
     (rw (sym (sderixcat T X k hkT)) (rw (sym (sdtagatcat T X k hkT)) (andbboth (natgtb n2 k)
       (andb (orb (negb (lmem c C)) (negb (lmem (sderix T k) Z))) (orb (sdisown (sdtagat T k)) (lmem c C))) (natgtbtr n k n2 hk hn) (sdbndrest C Z T n c k h)))))))))
 (elq sdcenvmono
   (pi C (list nat) Z (list nat) T (list sdtag) X (list sdtag) n nat n2 nat e (list sdbnd) hT (paths nat (llen sdtag T) n) hn (paths bool (natgtb n n2) false) h
     (paths bool (sdcenv C Z T n e) true) (paths bool (sdcenv C Z (lcat sdtag T X) n2 e) true))
   (lam C Z T X n n2 e hT hn h (lallmono sdbnd (lam p (sdbndok C Z T n (pr1 p) (pr2 p))) (lam p (sdbndok C Z (lcat sdtag T X) n2 (pr1 p) (pr2 p)))
     (lam p hp (sdbndmono C Z T X n n2 (pr1 p) (pr2 p) hT hn hp)) e h)))
 (elq sdinvmono
   (pi C (list nat) e (list sdbnd) s (list sdslot) s2 (list sdslot) t sdtm hf
     (pi i nat h (paths bool (sdfullb (sdget s i)) true) (paths bool (sdfullb (sdget s2 i)) true)) h (paths bool (sdinv C e s t) true)
     (paths bool (sdinv C e s2 t) true))
   (lam C e s s2 t hf h (lallmono nat (sdinvp C e s) (sdinvp C e s2)
     (lam m hm (orbmono2 _ _ _ (lam h2 (orbmono2 _ _ _ (lam h3 (hf (npred (sdlook e (npred m))) h3)) h2)) hm)) (sdrn t) h)))
 (elq sdextweak (pi T (list sdtag) s (list sdslot) T2 (list sdtag) s2 (list sdslot) hx (sdext T s T2 s2) (sdextw T s T2 s2)) (lam T s T2 s2 hx (tpair (pr1 hx) (tpair
   (pr1 (pr2 hx)) (tpair (pr1 (pr2 (pr2 hx))) (pr1 (pr2 (pr2 (pr2 hx)))))))))
 (elq sdvalokmono
   (pi C (list nat) Z (list nat) T (list sdtag) s (list sdslot) T2 (list sdtag) s2 (list sdslot) v sdval hT (paths nat (llen sdtag T) (llen sdslot s)) hx
     (sdextw T s T2 s2) h (paths bool (sdvalok C Z T s v) true) (paths bool (sdvalok C Z T2 s2 v) true))
   (lam C Z T s T2 s2 v hT hx (rw (sym (pr1 (pr2 hx))) (ind v (lam b h rfl) (lam e x b h (andbboth _ _
     (sdcenvmono C Z T (pr1 hx) (llen sdslot s) (llen sdslot s2) e hT (pr1 (pr2 (pr2 hx))) (andbtruel _ _ h))
     (andbboth _ _ (andbtruel _ _ (andbtruer _ _ h)) (sdinvmono C e s s2 b (pr2 (pr2 (pr2 hx))) (andbtruer _ _ (andbtruer _ _ h))))))))))
 (elq sdextrefl (pi T (list sdtag) s (list sdslot) (sdext T s T s)) (lam T s (tpair (lnil sdtag) (tpair (sym (lcatnil sdtag T)) (tpair
   (natgtbrefl (llen sdslot s)) (tpair (lam i h h) (lam i h rfl)))))))
 (elq sdexttr
   (pi T (list sdtag) s (list sdslot) T1 (list sdtag) s1 (list sdslot) T2 (list sdtag) s2 (list sdslot) h1 (sdext T s T1 s1) h2 (sdext T1 s1 T2 s2) (sdext T s
     T2 s2))
   (lam T s T1 s1 T2 s2 h1 h2 (tpair (lcat sdtag (pr1 h1) (pr1 h2)) (tpair
     (trans (pr1 (pr2 h2)) (trans (cong (lam w (lcat sdtag w (pr1 h2))) (pr1 (pr2 h1))) (lcatassoc sdtag T (pr1 h1) (pr1 h2))))
     (tpair (natgtbtr2 _ _ _ (pr1 (pr2 (pr2 h1))) (pr1 (pr2 (pr2 h2)))) (tpair (lam i h ((pr1 (pr2 (pr2 (pr2 h2)))) i ((pr1 (pr2 (pr2 (pr2 h1)))) i h))) (lam i
       h (trans ((pr2 (pr2 (pr2 (pr2 h2)))) i (natgtbtr (llen sdslot s) i (llen sdslot s1) h (pr1 (pr2 (pr2 h1))))) ((pr2 (pr2 (pr2 (pr2 h1)))) i h))))))))))

; --- the erased store: its length, slots added past the end, a store whose values bind only
; slots below the tags' end erasing alike under more tags ---
(test
 (elq sdlenher
   (pi Tf (list sdtag) T (list sdtag) s (list sdslot) h (paths nat (llen sdtag T) (llen sdslot s)) (paths nat (llen sdslot (sder Tf T s)) (sdhcnt T)))
   (lam Tf T (ind T (lam s (ind s (lam h rfl) (lam x t ih (lam h (absurd (negpaths0sx (llen sdslot t) h)))))) (lam g t ih (lam s (ind s
     (lam h (absurd (negpathssx0 (llen sdtag t) h)))
     (lam x s2 r (lam h (ifb (sdisown g) (lam e (cong (lam n (succ n)) (ih s2 (cong (lam n (npred n)) h)))) (lam e (ih s2 (cong (lam n (npred n)) h))))))))))))
 (elq sdercat
   (pi Tf (list sdtag) T (list sdtag) X (list sdtag) s (list sdslot) ys (list sdslot) h (paths nat (llen sdtag T) (llen sdslot s)) (paths (list sdslot)
     (sder Tf (lcat sdtag T X) (lcat sdslot s ys)) (lcat sdslot (sder Tf T s) (sder Tf X ys))))
   (lam Tf T X (ind T (lam s (ind s (lam ys h rfl) (lam x t ih (lam ys h (absurd (negpaths0sx (llen sdslot t) h)))))) (lam g t ih (lam s (ind s
     (lam ys h (absurd (negpathssx0 (llen sdtag t) h)))
     (lam x s2 r (lam ys h (ifb (sdisown g) (lam e (cong (lam w (lcons sdslot (sderslot Tf x) w)) (ih s2 ys (cong (lam n (npred n)) h)))) (lam e (ih s2 ys (cong
       (lam n (npred n)) h))))))))))))
 ; a slot whose value binds only slots below n
 (defn sdslotrng (pi n nat w sdslot bool) (lam n w (sdslot_rect (lam q bool) true (lam l true)
   (lam v (sdval_rect (lam q bool) (lam b true) (lam e x b (lall sdbnd (lam p (natgtb n (pr2 p))) e)) v)) w)))
 (elq sderslotcat
   (pi T (list sdtag) X (list sdtag) w sdslot h (paths bool (sdslotrng (llen sdtag T) w) true) (paths sdslot (sderslot (lcat sdtag T X) w) (sderslot T w)))
   (lam T X w (sdslot_rect (lam w (pi h (paths bool (sdslotrng (llen sdtag T) w) true) (paths sdslot (sderslot (lcat sdtag T X) w) (sderslot T w)))) (lam h rfl)
     (lam l h rfl) (lam v (ind v (lam b h rfl) (lam e x b h (cong (lam u (sdfull (sdclo u x b))) (sderenvcat T X e h))))) w)))
 (elq sdersame
   (pi Tf (list sdtag) X (list sdtag) T (list sdtag) s (list sdslot) h (paths bool (lall sdslot (sdslotrng (llen sdtag Tf)) s) true) (paths (list sdslot)
     (sder (lcat sdtag Tf X) T s) (sder Tf T s)))
   (lam Tf X T (ind T (lam s h rfl) (lam g t ih (lam s (ind s (lam h rfl) (lam x s2 r (lam h (ifb (sdisown g)
     (lam e (rw (sderslotcat Tf X x (andbtruel _ _ h)) (rw (ih s2 (andbtruer _ _ h)) rfl))) (lam e (ih s2 (andbtruer _ _ h))))))))))))
 ; what holds at every index below the length holds along the list
 (elq sdallget
   (pi P (pi w sdslot bool) s (list sdslot) h (pi i nat hi (paths bool (natgtb (llen sdslot s) i) true) (paths bool (P (sdget s i)) true)) (paths bool
     (lall sdslot P s) true))
   (lam P s (ind s (lam h rfl) (lam x t ih (lam h (andbboth (P x) (lall sdslot P t) (h 0 rfl) (ih (lam i hi (h (succ i) hi)))))))))
 ; a good slot binds only below the store's end
 (elq sdslotvrng
   (pi C (list nat) Z (list nat) T (list sdtag) s (list sdslot) w sdslot h (paths bool (sdslotv C Z T s w) true) (paths bool (sdslotrng (llen sdslot s) w) true))
   (lam C Z T s w (sdslot_rect (lam w (pi h (paths bool (sdslotv C Z T s w) true) (paths bool (sdslotrng (llen sdslot s) w) true))) (lam h rfl) (lam l h rfl)
     (lam v (ind v (lam b h rfl) (lam e x b h (sdcenvrng C Z T (llen sdslot s) e (andbtruel _ _ h))))) w)))
 (elq sdcslotv
   (pi C (list nat) Z (list nat) T (list sdtag) s (list sdslot) i nat h (paths bool (sdcslot C Z T s i) true) (paths bool (sdslotv C Z T s (sdget s i)) true))
   (lam C Z T s i (ind (sdtagat T i) (lam h h) (lam k h (andbtruer _ _ h)))))
 (elq sdwfrng
   (pi C (list nat) Z (list nat) N nat T (list sdtag) s (list sdslot) hw (sdwf C Z N T s) (paths bool (lall sdslot (sdslotrng (llen sdtag T)) s) true))
   (lam C Z N T s hw (rw (sym (pr1 hw)) (sdallget (sdslotrng (llen sdslot s)) s (lam i hi (sdslotvrng C Z T s (sdget s i) (sdcslotv C Z T s i ((pr1 (pr2 (pr2 hw)))
     i hi)))))))))

; --- a slot added past the end: the bounds, the tags, and the slot lemmas it wants ---
(test
 (elq natgtbsn (pi n nat (paths bool (natgtb n (succ n)) false)) (lam n (nind n rfl (lam j r r))))
 (elq natgtbsucceq (pi n nat i nat h (paths bool (natgtb (succ n) i) true) h2 (paths bool (natgtb n i) false) (paths nat i n)) (lam n (nind n
   (lam i (nind i (lam h h2 rfl) (lam j r (lam h h2 (absurd (nopathsfalsetotrue h))))))
   (lam n2 ih (lam i (nind i (lam h h2 (absurd (nopathstruetofalse h2))) (lam j r (lam h h2 (cong (lam w (succ w)) (ih j h h2))))))))))
 (elq sdgetcat (pi A (list sdslot) B (list sdslot) k nat h (paths bool (natgtb (llen sdslot A) k) true) (paths sdslot (sdget (lcat sdslot A B) k) (sdget A k))) (lam
   A B (ind A (lam k h (absurd (nopathsfalsetotrue h))) (lam x t ih (lam k (nind k (lam h rfl) (lam j r (lam h (ih j h)))))))))
 (elq sdfullrng (pi s (list sdslot) i nat h (paths bool (sdfullb (sdget s i)) true) (paths bool (natgtb (llen sdslot s) i) true)) (lam s i h (ifb
   (natgtb (llen sdslot s) i) (lam e rfl) (lam e (absurd (nopathstruetofalse (trans (sym h) (cong sdfullb (sdgetout s i e)))))))))
 (elq sdhcntle (pi T (list sdtag) X (list sdtag) (paths bool (natgtb (sdhcnt T) (sdhcnt (lcat sdtag T X))) false)) (lam T X (ind T rfl (lam g t ih (ifb
   (sdisown g) (lam e ih) (lam e ih))))))
 (elq sdtagatlast (pi T (list sdtag) g sdtag (paths sdtag (sdtagat (lcat sdtag T (lcons sdtag g (lnil sdtag))) (llen sdtag T)) g)) (lam T g (ind T rfl (lam x t
   ih ih))))
 (elq sdhixlast (pi T (list sdtag) X (list sdtag) (paths nat (sdhix (lcat sdtag T X) (llen sdtag T)) (sdhcnt T))) (lam T X (ind T (ind X rfl (lam x t ih rfl)) (lam
   g t ih (ifb (sdisown g) (lam e (cong (lam w (succ w)) ih)) (lam e ih))))))
 (elq sdslotvmono
   (pi C (list nat) Z (list nat) T (list sdtag) s (list sdslot) T2 (list sdtag) s2 (list sdslot) w sdslot hT (paths nat (llen sdtag T) (llen sdslot s)) hx
     (sdextw T s T2 s2) h (paths bool (sdslotv C Z T s w) true) (paths bool (sdslotv C Z T2 s2 w) true))
   (lam C Z T s T2 s2 w hT hx (sdslot_rect (lam w (pi h (paths bool (sdslotv C Z T s w) true) (paths bool (sdslotv C Z T2 s2 w) true))) (lam h rfl)
     (lam l h (absurd (nopathsfalsetotrue h))) (lam v h (sdvalokmono C Z T s T2 s2 v hT hx h)) w)))
 ; a slot whose tag and contents stand still keeps its say on a later store
 (elq sdcslotmono
   (pi C (list nat) Z (list nat) T (list sdtag) s (list sdslot) T2 (list sdtag) s2 (list sdslot) i nat hT (paths nat (llen sdtag T) (llen sdslot s)) hx
     (sdextw T s T2 s2) ht (paths sdtag (sdtagat T2 i) (sdtagat T i)) hs (paths sdslot (sdget s2 i) (sdget s i)) h (paths bool (sdcslot C Z T s i) true)
     (paths bool (sdcslot C Z T2 s2 i) true))
   (lam C Z T s T2 s2 i hT hx ht hs h (the
     (paths bool (sdtag_rect (lam q bool) (sdslotv C Z T2 s2 (sdget s2 i)) (lam k (andb (negb (lmem k Z)) (sdslotv C Z T2 s2 (sdget s2 i)))) (sdtagat T2 i)) true)
     (rw (sym ht) (rw (sym hs) (let h2
       (the
         (paths bool (sdtag_rect (lam q bool) (sdslotv C Z T s (sdget s i)) (lam k (andb (negb (lmem k Z)) (sdslotv C Z T s (sdget s i)))) (sdtagat T i)) true)
         h)
       (rev h2 (ind (sdtagat T i) (lam h2 (sdslotvmono C Z T s T2 s2 (sdget s i) hT hx h2)) (lam k h2 (andbboth _ _ (andbtruel _ _ h2) (sdslotvmono C Z T s T2
         s2 (sdget s i) hT hx (andbtruer _ _ h2)))))))))))))

; --- one slot added past the end, tagged g: a snapshot whose source holds it erased, or an own
; slot; the store stays good, later, and erases to the old one with the new slot if own ---
(test
 (defn sdtagok (pi C (list nat) Z (list nat) T (list sdtag) s (list sdslot) g sdtag w sdslot bool) (lam C Z T s g w (sdtag_rect (lam q bool) (sdslotv C Z T s w)
   (lam k (andb (negb (lmem k Z)) (sdslotv C Z T s w))) g)))
 (elq sdtagokv
   (pi C (list nat) Z (list nat) T (list sdtag) s (list sdslot) g sdtag w sdslot h (paths bool (sdtagok C Z T s g w) true) (paths bool (sdslotv C Z T s w) true))
   (lam C Z T s g w h (rev h (ind g (lam h h) (lam k h (andbtruer _ _ h))))))
 (elq sdtagokmono
   (pi C (list nat) Z (list nat) T (list sdtag) s (list sdslot) T2 (list sdtag) s2 (list sdslot) g sdtag w sdslot hT (paths nat (llen sdtag T) (llen sdslot s))
     hx (sdextw T s T2 s2) h (paths bool (sdtagok C Z T s g w) true) (paths bool (sdtagok C Z T2 s2 g w) true))
   (lam C Z T s T2 s2 g w hT hx h (rev h (ind g (lam h (sdslotvmono C Z T s T2 s2 w hT hx h)) (lam k h (andbboth _ _ (andbtruel _ _ h) (sdslotvmono C Z T s T2
     s2 w hT hx (andbtruer _ _ h))))))))
 (elq sdcslotat
   (pi C (list nat) Z (list nat) T (list sdtag) s (list sdslot) i nat g sdtag w sdslot ht (paths sdtag (sdtagat T i) g) hs (paths sdslot (sdget s i) w) h
     (paths bool (sdtagok C Z T s g w) true) (paths bool (sdcslot C Z T s i) true))
   (lam C Z T s i g w ht hs h (the
     (paths bool (sdtag_rect (lam q bool) (sdslotv C Z T s (sdget s i)) (lam k (andb (negb (lmem k Z)) (sdslotv C Z T s (sdget s i)))) (sdtagat T i)) true)
     (rw (sym ht) (rw (sym hs) h)))))
 (elq sdcslottagok
   (pi C (list nat) Z (list nat) T (list sdtag) s (list sdslot) i nat h (paths bool (sdcslot C Z T s i) true) (paths bool
     (sdtagok C Z T s (sdtagat T i) (sdget s i)) true))
   (lam C Z T s i h h))
 (elq sdwfnew
   (pi C (list nat) Z (list nat) N nat T (list sdtag) s (list sdslot) g sdtag w sdslot hw (sdwf C Z N T s) hg (paths bool (sdtagok C Z T s g w) true) ha
     (pi k nat v sdval h1 (paths sdtag g (sdsnp k)) h2 (paths sdslot w (sdfull v)) (paths sdslot (sdget (sder T T s) k) (sdfull (sderval T v))))
     (total2 hx (sdext T s (lcat sdtag T (lcons sdtag g (lnil sdtag))) (sdnew s w)) (total2 hw2
       (sdwf C Z N (lcat sdtag T (lcons sdtag g (lnil sdtag))) (sdnew s w))
       (paths (list sdslot) (sder (lcat sdtag T (lcons sdtag g (lnil sdtag))) (lcat sdtag T (lcons sdtag g (lnil sdtag))) (sdnew s w)) (lcat sdslot (sder T T s) (sder
         T (lcons sdtag g (lnil sdtag)) (lcons sdslot w (lnil sdslot))))))))
   (lam C Z N T s g w hw hg ha (let hT (the (paths nat (llen sdtag T) (llen sdslot s)) (pr1 hw)) (let hx
     (the (sdext T s (lcat sdtag T (lcons sdtag g (lnil sdtag))) (sdnew s w)) (tpair (lcons sdtag g (lnil sdtag)) (tpair rfl (tpair
       (the (paths bool (natgtb (llen sdslot s) (llen sdslot (sdnew s w))) false) (rw (sym (sdlennew s w)) (natgtbsn (llen sdslot s))))
       (tpair (lam i h (the (paths bool (sdfullb (sdget (sdnew s w) i)) true) (rw (sym (sdgetnew s w i (sdfullrng s i h))) h))) (lam i h (sdgetnew s w i h)))))))
     (let hxw (sdextweak T s (lcat sdtag T (lcons sdtag g (lnil sdtag))) (sdnew s w) hx) (let hgv (sdtagokv C Z T s g w hg) (let hwr
       (the (paths bool (sdslotrng (llen sdtag T) w) true) (rw (sym hT) (sdslotvrng C Z T s w hgv)))
       (let hE
         (the
           (paths (list sdslot) (sder (lcat sdtag T (lcons sdtag g (lnil sdtag))) (lcat sdtag T (lcons sdtag g (lnil sdtag))) (sdnew s w)) (lcat sdslot
             (sder T T s) (sder T (lcons sdtag g (lnil sdtag)) (lcons sdslot w (lnil sdslot)))))
           (trans
             (sdersame T (lcons sdtag g (lnil sdtag)) (lcat sdtag T (lcons sdtag g (lnil sdtag))) (sdnew s w) (rw
               (sym (lallcat sdslot (sdslotrng (llen sdtag T)) s (lcons sdslot w (lnil sdslot)))) (andbboth _ _ (sdwfrng C Z N T s hw) (andbboth _ _ hwr rfl))))
             (sdercat T T (lcons sdtag g (lnil sdtag)) s (lcons sdslot w (lnil sdslot)) hT)))
         (let hti (the (paths sdtag (sdtagat (lcat sdtag T (lcons sdtag g (lnil sdtag))) (llen sdslot s)) g) (rw hT (sdtagatlast T g))) (let hgv2
           (sdtagokmono C Z T s (lcat sdtag T (lcons sdtag g (lnil sdtag))) (sdnew s w) g w hT hxw hg)
           ; the old agreement, and the erased value unmoved by the new tag, for a slot below the old end
           (let old
             (the
               (pi i nat k nat v sdval e (paths bool (natgtb (llen sdslot s) i) true) h1
                 (paths sdtag (sdtagat (lcat sdtag T (lcons sdtag g (lnil sdtag))) i) (sdsnp k)) h2 (paths sdslot (sdget (sdnew s w) i) (sdfull v))
                 (total2 a (paths sdslot (sdget (sder T T s) k) (sdfull (sderval T v))) (paths bool (sdvalok C Z T s v) true)))
               (lam i k v e h1 h2 (let eT (the (paths bool (natgtb (llen sdtag T) i) true) (rw (sym hT) e)) (let h1o
                 (trans (sym (sdtagatcat T (lcons sdtag g (lnil sdtag)) i eT)) h1)
                 (let h2o (trans (sym (sdgetnew s w i e)) h2) (tpair ((pr2 (pr2 (pr2 hw))) i k v h1o h2o) (transportf sdslot
                   (lam u (paths bool (sdslotv C Z T s u) true)) (sdget s i) (sdfull v) h2o
                   (sdtagokv C Z T s (sdtagat T i) (sdget s i) (sdcslottagok C Z T s i ((pr1 (pr2 (pr2 hw))) i e))))))))))
             (let new
               (the
                 (pi k nat v sdval h1 (paths sdtag g (sdsnp k)) h2 (paths sdslot w (sdfull v)) (total2 a
                   (paths sdslot (sdget (sder T T s) k) (sdfull (sderval T v))) (paths bool (sdvalok C Z T s v) true)))
                 (lam k v h1 h2 (tpair (ha k v h1 h2) (transportf sdslot (lam u (paths bool (sdslotv C Z T s u) true)) w (sdfull v) h2 hgv))))
               ; either way the source's slot in the old erasure, so in the new
               (let fin
                 (the
                   (pi k nat v sdval a (paths sdslot (sdget (sder T T s) k) (sdfull (sderval T v))) hv (paths bool (sdvalok C Z T s v) true) (paths sdslot
                     (sdget (sder (lcat sdtag T (lcons sdtag g (lnil sdtag))) (lcat sdtag T (lcons sdtag g (lnil sdtag))) (sdnew s w)) k)
                     (sdfull (sderval (lcat sdtag T (lcons sdtag g (lnil sdtag))) v))))
                   (lam k v a hv (rw (sym hE) (rw (sym (sdervalcat C Z T (lcons sdtag g (lnil sdtag)) s v hT hv)) (trans
                     (sdgetcat (sder T T s) (sder T (lcons sdtag g (lnil sdtag)) (lcons sdslot w (lnil sdslot))) k (sdfullrng (sder T T s) k (cong sdfullb a)))
                     a)))))
                 (tpair hx (tpair
                   (tpair
                     (trans (llencat sdtag T (lcons sdtag g (lnil sdtag))) (trans (cong (lam n (add n 1)) hT) (sym (llencat sdslot s (lcons sdslot w (lnil sdslot))))))
                     (tpair
                       (natgtbtr2 N (sdhcnt T) (sdhcnt (lcat sdtag T (lcons sdtag g (lnil sdtag)))) (pr1 (pr2 hw)) (sdhcntle T (lcons sdtag g (lnil sdtag))))
                       (tpair
                         (lam i hi (ifb (natgtb (llen sdslot s) i)
                           (lam e (sdcslotmono C Z T s (lcat sdtag T (lcons sdtag g (lnil sdtag))) (sdnew s w) i hT hxw
                             (sdtagatcat T (lcons sdtag g (lnil sdtag)) i (the (paths bool (natgtb (llen sdtag T) i) true) (rw (sym hT) e))) (sdgetnew s w i e)
                             ((pr1 (pr2 (pr2 hw))) i e)))
                           (lam e (let eqi
                             (natgtbsucceq (llen sdslot s) i
                               (transportf nat (lam n (paths bool (natgtb n i) true)) (llen sdslot (sdnew s w)) (succ (llen sdslot s)) (sdlennew s w) hi) e)
                             (rw (sym eqi) (sdcslotat C Z (lcat sdtag T (lcons sdtag g (lnil sdtag))) (sdnew s w) (llen sdslot s) g w hti (sdgetnewat s w) hgv2))))))
                         (lam i k v h1 h2 (ifb (natgtb (llen sdslot s) i) (lam e (let o (old i k v e h1 h2) (fin k v (pr1 o) (pr2 o)))) (lam e (let eqi
                           (natgtbsucceq (llen sdslot s) i
                             (transportf nat (lam n (paths bool (natgtb n i) true)) (llen sdslot (sdnew s w)) (succ (llen sdslot s)) (sdlennew s w) (sdfullrng
                               (sdnew s w) i (cong sdfullb h2)))
                             e)
                           (let o (new k v (trans (sym hti) (rw eqi h1)) (trans (sym (sdgetnewat s w)) (rw eqi h2))) (fin k v (pr1 o) (pr2 o))))))))))
                   hE))))))))))))))))

; --- cases that keep their equation; reading a copy slot through the erasure; a read's say ---
(test
 (elq tagrem (pi P (pi g sdtag UU) g sdtag fo (pi e (paths sdtag g sdown) (P sdown)) fs (pi k nat e (paths sdtag g (sdsnp k)) (P (sdsnp k))) (P g)) (lam P g fo
   fs ((sdtag_rect (lam x (pi e (paths sdtag g x) (P x))) fo fs g) (idpath g))))
 (elq natrem (pi P (pi m nat UU) m nat fz (pi e (paths nat m 0) (P 0)) fs (pi l nat e (paths nat m (succ l)) (P (succ l))) (P m)) (lam P m fz fs ((nat_rect
   (lam x (pi e (paths nat m x) (P x))) fz (lam l r (fs l)) m) (idpath m))))
 (elq slotrem
   (pi P (pi w sdslot UU) w sdslot fe (pi e (paths sdslot w sdempty) (P sdempty)) fo (pi l nat e (paths sdslot w (sdouter l)) (P (sdouter l))) ff
     (pi v sdval e (paths sdslot w (sdfull v)) (P (sdfull v))) (P w))
   (lam P w fe fo ff ((sdslot_rect (lam x (pi e (paths sdslot w x) (P x))) fe fo ff w) (idpath w))))
 (elq natgtbsself (pi n nat (paths bool (natgtb (succ n) n) true)) (lam n (nind n rfl (lam j r r))))
 ; a full slot of the copy reads, erased, as the cells run's slot for it
 (elq sderread
   (pi C (list nat) Z (list nat) N nat T (list sdtag) s (list sdslot) l nat v sdval hw (sdwf C Z N T s) hl (paths bool (natgtb (llen sdslot s) l) true) hv
     (paths sdslot (sdget s l) (sdfull v)) (paths sdslot (sdget (sder T T s) (sderix T l)) (sdfull (sderval T v))))
   (lam C Z N T s l v hw hl hv (tagrem (lam g (paths sdslot (sdget (sder T T s) (sderix T l)) (sdfull (sderval T v)))) (sdtagat T l)
     (lam e (transportf nat (lam x (paths sdslot (sdget (sder T T s) x) (sdfull (sderval T v)))) (sdhix T l) (sderix T l)
       (sym (maponpaths sdtag nat (lam g (sdtag_rect (lam q nat) (sdhix T l) (lam k k) g)) (sdtagat T l) sdown e))
       (trans (sderget T T s l (maponpaths sdtag bool sdisown (sdtagat T l) sdown e) hl) (maponpaths sdslot sdslot (sderslot T) (sdget s l) (sdfull v) hv))))
     (lam k e (transportf nat (lam x (paths sdslot (sdget (sder T T s) x) (sdfull (sderval T v)))) k (sderix T l)
       (sym (maponpaths sdtag nat (lam g (sdtag_rect (lam q nat) (sdhix T l) (lam k k) g)) (sdtagat T l) (sdsnp k) e)) ((pr2 (pr2 (pr2 hw))) l k v e hv))))))
 ; a read of a name of C bound to slot l: its say is that l is full
 (elq sdinvpget
   (pi C (list nat) e (list sdbnd) s (list sdslot) m nat l nat hm (paths bool (lmem (npred m) C) true) hl (paths nat (sdlook e (npred m)) (succ l)) h
     (paths bool (sdinvp C e s m) true) (paths bool (sdfullb (sdget s l)) true))
   (lam C e s m l hm hl h (transportf nat (lam x (paths bool (orb (nateqb x 0) (sdfullb (sdget s (npred x)))) true)) (sdlook e (npred m)) (succ l) hl (transportf
     bool (lam b (paths bool (orb (negb b) (orb (nateqb (sdlook e (npred m)) 0) (sdfullb (sdget s (npred (sdlook e (npred m))))))) true)) (lmem (npred m) C)
     true hm h))))
 (elq sdinvpput
   (pi C (list nat) e (list sdbnd) s (list sdslot) m nat l nat hm (paths bool (lmem (npred m) C) true) hl (paths nat (sdlook e (npred m)) (succ l)) h
     (paths bool (sdfullb (sdget s l)) true) (paths bool (sdinvp C e s m) true))
   (lam C e s m l hm hl h (rw (sym hm) (rw (sym hl) h))))
 (elq sdinvpzero (pi C (list nat) e (list sdbnd) s (list sdslot) m nat hl (paths nat (sdlook e (npred m)) 0) (paths bool (sdinvp C e s m) true)) (lam C e s m hl (ifb
   (lmem (npred m) C) (lam hm (rw (sym hl) rfl)) (lam hm rfl))))
 (elq sdinvpnotc (pi C (list nat) e (list sdbnd) s (list sdslot) m nat hm (paths bool (lmem (npred m) C) false) (paths bool (sdinvp C e s m) true)) (lam C e s m
   hm (rw (sym hm) rfl))))

; --- a closure's snapshot: the old slots stand, each name of C now bound to a copy holding what
; its slot held, a name unbound stays unbound, and so each read's say carries over ---
(test
 (elq sdsnappre
   (pi C (list nat) e (list sdbnd) s (list sdslot) (total2 a (paths bool (natgtb (llen sdslot s) (llen sdslot (pr2 (sdsnap C e s)))) false) (pi k nat h
     (paths bool (natgtb (llen sdslot s) k) true) (paths sdslot (sdget (pr2 (sdsnap C e s)) k) (sdget s k)))))
   (lam C e s (ind e (tpair (natgtbrefl (llen sdslot s)) (lam k h rfl)) (lam p t ih (ifb (lmem (pr1 p) C)
     (lam ec (let s1 (pr2 (sdsnap C t s)) (let w (sdget (pr2 (sdsnap C t s)) (pr2 p)) (tpair
       (natgtbtr2 (llen sdslot s) (llen sdslot s1) (llen sdslot (sdnew s1 w)) (pr1 ih) (rw (sym (sdlennew s1 w)) (natgtbsn (llen sdslot s1))))
       (lam k h (trans (sdgetnew s1 w k (natgtbtr (llen sdslot s) k (llen sdslot s1) h (pr1 ih))) ((pr2 ih) k h)))))))
     (lam ec ih))))))
 (elq sdsnaplook
   (pi C (list nat) e (list sdbnd) s (list sdslot) n nat l nat hr (paths bool (lall sdbnd (lam p (natgtb (llen sdslot s) (pr2 p))) e) true) hm
     (paths bool (lmem n C) true) hl (paths nat (sdlook e n) (succ l))
     (total2 l2 nat (total2 a (paths nat (sdlook (pr1 (sdsnap C e s)) n) (succ l2)) (total2 b (paths bool (natgtb (llen sdslot (pr2 (sdsnap C e s))) l2) true) (paths
       sdslot (sdget (pr2 (sdsnap C e s)) l2) (sdget s l))))))
   (lam C e s n (ind e (lam l hr hm hl (absurd (negpaths0sx l hl))) (lam p t ih (lam l hr hm hl (let hr1
     (andbtruel (natgtb (llen sdslot s) (pr2 p)) (lall sdbnd (lam p (natgtb (llen sdslot s) (pr2 p))) t) hr)
     (let hr2 (andbtruer (natgtb (llen sdslot s) (pr2 p)) (lall sdbnd (lam p (natgtb (llen sdslot s) (pr2 p))) t) hr) (let s1 (pr2 (sdsnap C t s)) (let w
       (sdget (pr2 (sdsnap C t s)) (pr2 p))
       (ifb (lmem (pr1 p) C)
         (lam ec (ifb (nateqb n (pr1 p))
           (lam en (let hl2
             (maponpaths nat nat (lam z (npred z)) (succ (pr2 p)) (succ l) (trans (sym (cong (lam b (bool_rect (lam q nat) (succ (pr2 p)) (sdlook t n) b)) en)) hl))
             (tpair (llen sdslot s1) (tpair rfl (tpair (rw (sym (sdlennew s1 w)) (natgtbsself (llen sdslot s1))) (trans (sdgetnewat s1 w) (trans
               ((pr2 (sdsnappre C t s)) (pr2 p) hr1) (cong (lam z (sdget s z)) hl2))))))))
           (lam en (let r (ih l hr2 hm (trans (sym (cong (lam b (bool_rect (lam q nat) (succ (pr2 p)) (sdlook t n) b)) en)) hl)) (tpair (pr1 r) (tpair
             (pr1 (pr2 r))
             (tpair (rw (sym (sdlennew s1 w)) (natgtbsucc (llen sdslot s1) (pr1 r) (pr1 (pr2 (pr2 r))))) (trans (sdgetnew s1 w (pr1 r) (pr1 (pr2 (pr2 r)))) (pr2 (pr2 (pr2 r)))))))))))
         (lam ec (ifb (nateqb n (pr1 p))
           (lam en (absurd (nopathstruetofalse (trans (sym (transportf nat (lam x (paths bool (lmem x C) true)) n (pr1 p) (nateqbtopaths n (pr1 p) en) hm)) ec))))
           (lam en (ih l hr2 hm (trans (sym (cong (lam b (bool_rect (lam q nat) (succ (pr2 p)) (sdlook t n) b)) en)) hl)))))))))))))))
 (elq sdsnapzero (pi C (list nat) e (list sdbnd) s (list sdslot) n nat hl (paths nat (sdlook e n) 0) (paths nat (sdlook (pr1 (sdsnap C e s)) n) 0)) (lam C e s n (ind
   e (lam hl rfl)
   (lam p t ih (lam hl (ifb (lmem (pr1 p) C)
     (lam ec (ifb (nateqb n (pr1 p))
       (lam en (absurd (negpathssx0 (pr2 p) (trans (sym (cong (lam b (bool_rect (lam q nat) (succ (pr2 p)) (sdlook t n) b)) en)) hl))))
       (lam en (ih (trans (sym (cong (lam b (bool_rect (lam q nat) (succ (pr2 p)) (sdlook t n) b)) en)) hl)))))
     (lam ec (ifb (nateqb n (pr1 p))
       (lam en (absurd (negpathssx0 (pr2 p) (trans (sym (cong (lam b (bool_rect (lam q nat) (succ (pr2 p)) (sdlook t n) b)) en)) hl))))
       (lam en (ih (trans (sym (cong (lam b (bool_rect (lam q nat) (succ (pr2 p)) (sdlook t n) b)) en)) hl)))))))))))
 (elq sdsnapinv
   (pi C (list nat) e (list sdbnd) s (list sdslot) m nat hr (paths bool (lall sdbnd (lam p (natgtb (llen sdslot s) (pr2 p))) e) true) h
     (paths bool (sdinvp C e s m) true) (paths bool (sdinvp C (pr1 (sdsnap C e s)) (pr2 (sdsnap C e s)) m) true))
   (lam C e s m hr h (ldest (lmem (npred m) C) (lam c (paths bool (sdinvp C (pr1 (sdsnap C e s)) (pr2 (sdsnap C e s)) m) true))
     (lam hm (natrem (lam x (paths bool (sdinvp C (pr1 (sdsnap C e s)) (pr2 (sdsnap C e s)) m) true)) (sdlook e (npred m))
       (lam hz (sdinvpzero C (pr1 (sdsnap C e s)) (pr2 (sdsnap C e s)) m (sdsnapzero C e s (npred m) hz)))
       (lam l hl (let r (sdsnaplook C e s (npred m) l hr hm hl) (sdinvpput C (pr1 (sdsnap C e s)) (pr2 (sdsnap C e s)) m (pr1 r) hm (pr1 (pr2 r)) (rw
         (sym (pr2 (pr2 (pr2 r)))) (sdinvpget C e s m l hm hl h)))))))
     (lam hm (sdinvpnotc C (pr1 (sdsnap C e s)) (pr2 (sdsnap C e s)) m hm))))))

; --- the snapshot keeps the store good and later, erases to the same store, and binds each name
; as before once erased ---
(test
 (elq sdsnapok
   (pi C (list nat) Z (list nat) N nat T (list sdtag) s (list sdslot) e (list sdbnd) hw (sdwf C Z N T s) he (paths bool (sdcenv C Z T (llen sdslot s) e) true) (total2
     T2 (list sdtag)
     (total2 hx (sdext T s T2 (pr2 (sdsnap C e s))) (total2 hw2 (sdwf C Z N T2 (pr2 (sdsnap C e s))) (total2 hE
       (paths (list sdslot) (sder T2 T2 (pr2 (sdsnap C e s))) (sder T T s))
       (total2 hv (paths bool (sdcenv C Z T2 (llen sdslot (pr2 (sdsnap C e s))) (pr1 (sdsnap C e s))) true) (paths (list sdbnd)
         (sderenv T2 (pr1 (sdsnap C e s))) (sderenv T e))))))))
   (lam C Z N T s e hw (let hT (the (paths nat (llen sdtag T) (llen sdslot s)) (pr1 hw)) (ind e
     (lam he (tpair T (tpair (sdextrefl T s) (tpair hw (tpair rfl (tpair rfl rfl))))))
     (lam p t ih (lam he (let he1 (andbtruel (sdbndok C Z T (llen sdslot s) (pr1 p) (pr2 p)) (sdcenv C Z T (llen sdslot s) t) he) (let he2
       (andbtruer (sdbndok C Z T (llen sdslot s) (pr1 p) (pr2 p)) (sdcenv C Z T (llen sdslot s) t) he)
       (let r (ih he2) (let T1 (pr1 r) (let hx1 (pr1 (pr2 r)) (let hw1 (pr1 (pr2 (pr2 r))) (let hE1 (pr1 (pr2 (pr2 (pr2 r)))) (let hv1
         (pr1 (pr2 (pr2 (pr2 (pr2 r)))))
         (let hr1 (pr2 (pr2 (pr2 (pr2 (pr2 r))))) (let s1 (pr2 (sdsnap C t s)) (let e1 (pr1 (sdsnap C t s)) (let hT1
           (the (paths nat (llen sdtag T1) (llen sdslot s1)) (pr1 hw1))
           (let hTX (the (paths (list sdtag) T1 (lcat sdtag T (pr1 hx1))) (pr1 (pr2 hx1))) (let hrng (sdbndrng C Z T (llen sdslot s) (pr1 p) (pr2 p) he1) (let
             hrngT (the (paths bool (natgtb (llen sdtag T) (pr2 p)) true) (rw (sym hT) hrng))
             ; the source's erased index, the same under T1
             (let hk
               (the (paths nat (sderix T1 (pr2 p)) (sderix T (pr2 p))) (trans (cong (lam u (sderix u (pr2 p))) hTX) (sderixcat T (pr1 hx1) (pr2 p) hrngT)))
               (ifb (lmem (pr1 p) C)
                 (lam ec (let k (sderix T1 (pr2 p)) (let w (sdget s1 (pr2 p)) (let hwv
                   (the (paths sdslot w (sdget s (pr2 p))) ((pr2 (sdsnappre C t s)) (pr2 p) hrng))
                   (let hzT
                     (the (paths bool (negb (lmem (sderix T (pr2 p)) Z)) true) (transportf bool
                       (lam b (paths bool (orb (negb b) (negb (lmem (sderix T (pr2 p)) Z))) true)) (lmem (pr1 p) C) true ec
                       (andbtruel _ _ (sdbndrest C Z T (llen sdslot s) (pr1 p) (pr2 p) he1))))
                     (let hz (the (paths bool (negb (lmem k Z)) true) (rw (sym hk) hzT)) (let hsv
                       (the (paths bool (sdslotv C Z T1 s1 w) true) (rw (sym hwv) (sdslotvmono C Z T s T1 s1 (sdget s (pr2 p)) hT (sdextweak T s T1 s1 hx1) (sdtagokv
                         C Z T s (sdtagat T (pr2 p)) (sdget s (pr2 p)) (sdcslottagok C Z T s (pr2 p) ((pr1 (pr2 (pr2 hw))) (pr2 p) hrng))))))
                       (let new
                         (sdwfnew C Z N T1 s1 (sdsnp k) w hw1 (andbboth _ _ hz hsv) (lam k2 v h1 h2 (let hkk
                           (the (paths nat k k2) (cong (lam g (sdtag_rect (lam q nat) 0 (lam x x) g)) h1))
                           (let hsf (the (paths sdslot (sdget s (pr2 p)) (sdfull v)) (trans (sym hwv) h2)) (let hvo
                             (the (paths bool (sdvalok C Z T s v) true) (transportf sdslot (lam u (paths bool (sdslotv C Z T s u) true)) (sdget s (pr2 p))
                               (sdfull v) hsf
                               (sdtagokv C Z T s (sdtagat T (pr2 p)) (sdget s (pr2 p)) (sdcslottagok C Z T s (pr2 p) ((pr1 (pr2 (pr2 hw))) (pr2 p) hrng)))))
                             (let hvT
                               (the (paths sdval (sderval T1 v) (sderval T v)) (trans (cong (lam u (sderval u v)) hTX) (sdervalcat C Z T (pr1 hx1) s v hT hvo)))
                               (rw (sym hE1) (rw (trans (sym hk) hkk) (rw (sym hvT) (sderread C Z N T s (pr2 p) v hw hrng hsf))))))))))
                         (let s2 (sdnew s1 w) (let T2 (lcat sdtag T1 (lcons sdtag (sdsnp k) (lnil sdtag))) (let hti
                           (the (paths sdtag (sdtagat T2 (llen sdslot s1)) (sdsnp k)) (rw hT1 (sdtagatlast T1 (sdsnp k))))
                           (let hix
                             (the (paths nat (sderix T2 (llen sdslot s1)) k) (cong (lam g (sdtag_rect (lam q nat) (sdhix T2 (llen sdslot s1)) (lam x x) g)) hti))
                             (let hlen (the (paths bool (natgtb (llen sdslot s1) (llen sdslot s2)) false) (pr1 (pr2 (pr2 (pr1 new))))) (let head
                               (the
                                 (paths bool
                                   (andb (natgtb (llen sdslot s2) (llen sdslot s1)) (andb
                                     (orb (negb (lmem (pr1 p) C)) (negb (lmem (sderix T2 (llen sdslot s1)) Z)))
                                     (orb (sdisown (sdtagat T2 (llen sdslot s1))) (lmem (pr1 p) C))))
                                   true)
                                 (andbboth _ _ (rw (sym (sdlennew s1 w)) (natgtbsself (llen sdslot s1))) (andbboth _ _ (orbtrue2 _ _ (rw (sym hix) hz)) (orbtrue2
                                   _ _ ec))))
                               (tpair T2 (tpair (sdexttr T s T1 s1 T2 s2 hx1 (pr1 new)) (tpair (pr1 (pr2 new)) (tpair
                                 (trans (pr2 (pr2 new)) (trans (lcatnil sdslot (sder T1 T1 s1)) hE1))
                                 (tpair
                                   (andbboth _ _ head (sdcenvmono C Z T1 (lcons sdtag (sdsnp k) (lnil sdtag)) (llen sdslot s1) (llen sdslot s2) e1 hT1 hlen hv1))
                                   (trans (cong (lam x (lcons sdbnd (tpair (pr1 p) x) (sderenv T2 e1))) (trans hix hk)) (cong
                                     (lam u (lcons sdbnd (tpair (pr1 p) (sderix T (pr2 p))) u))
                                     (trans (sderenvcat T1 (lcons sdtag (sdsnp k) (lnil sdtag)) e1 (rw (sym hT1) (sdcenvrng C Z T1 (llen sdslot s1) e1 hv1))) hr1))))))))))))))))))))))
                 (lam ec (tpair T1 (tpair hx1 (tpair hw1 (tpair hE1 (tpair
                   (andbboth _ _ (rw (sym hTX) (sdbndmono C Z T (pr1 hx1) (llen sdslot s) (llen sdslot s1) (pr1 p) (pr2 p) hT (pr1 (pr2 (pr2 hx1))) he1)) hv1)
                   (trans (cong (lam x (lcons sdbnd (tpair (pr1 p) x) (sderenv T1 e1))) hk) (cong (lam u (lcons sdbnd (tpair (pr1 p) (sderix T (pr2 p))) u)) hr1))))))))))))))))))))))))))))))))

; --- results: rewritten, lifted to an earlier store, and sequenced through sdbind ---
(test
 (elq sdrelrw
   (pi C (list nat) Z (list nat) N nat T (list sdtag) s (list sdslot) rH sdres rH2 sdres rB sdres rB2 sdres eH (paths sdres rH rH2) eB (paths sdres rB rB2) h
     (sdrel C Z N T s rH2 rB2) (sdrel C Z N T s rH rB))
   (lam C Z N T s rH rH2 rB rB2 eH eB h (rw (sym eH) (rw (sym eB) h))))
 (elq sdrellift
   (pi C (list nat) Z (list nat) N nat T (list sdtag) s (list sdslot) T1 (list sdtag) s1 (list sdslot) rH sdres rB sdres hx (sdext T s T1 s1) h
     (sdrel C Z N T1 s1 rH rB) (sdrel C Z N T s rH rB))
   (lam C Z N T s T1 s1 rH rB hx (sdres_rect (lam rB (pi h (sdrel C Z N T1 s1 rH rB) (sdrel C Z N T s rH rB)))
     (lam v s2 h (tpair (pr1 h) (tpair (sdexttr T s T1 s1 (pr1 h) s2 hx (pr1 (pr2 h))) (pr2 (pr2 h))))) (lam n h h) (lam h h) rB)))
 (elq sdbindrel
   (pi C (list nat) Z (list nat) N nat T (list sdtag) s (list sdslot) rH sdres rB sdres KH (pi v sdval s (list sdslot) sdres) KB
     (pi v sdval s (list sdslot) sdres) h (sdrel C Z N T s rH rB) hk
     (pi v sdval s1 (list sdslot) T1 (list sdtag) hx (sdext T s T1 s1) hw (sdwf C Z N T1 s1) hv (paths bool (sdvalok C Z T1 s1 v) true) (sdrel C Z N T1 s1
       (KH (sderval T1 v) (sder T1 T1 s1)) (KB v s1)))
     (sdrel C Z N T s (sdbind rH KH) (sdbind rB KB)))
   (lam C Z N T s rH rB KH KB (sdres_rect
     (lam rB (pi h (sdrel C Z N T s rH rB) hk
       (pi v sdval s1 (list sdslot) T1 (list sdtag) hx (sdext T s T1 s1) hw (sdwf C Z N T1 s1) hv (paths bool (sdvalok C Z T1 s1 v) true) (sdrel C Z N T1 s1
         (KH (sderval T1 v) (sder T1 T1 s1)) (KB v s1)))
       (sdrel C Z N T s (sdbind rH KH) (sdbind rB KB))))
     (lam v s1 h hk (sdrelrw C Z N T s (sdbind rH KH) (KH (sderval (pr1 h) v) (sder (pr1 h) (pr1 h) s1)) (KB v s1) (KB v s1)
       (cong (lam x (sdbind x KH)) (pr2 (pr2 (pr2 (pr2 h))))) rfl
       (sdrellift C Z N T s (pr1 h) s1 (KH (sderval (pr1 h) v) (sder (pr1 h) (pr1 h) s1)) (KB v s1) (pr1 (pr2 h)) (hk v s1 (pr1 h) (pr1 (pr2 h))
         (pr1 (pr2 (pr2 h))) (pr1 (pr2 (pr2 (pr2 h))))))))
     (lam n h hk (cong (lam x (sdbind x KH)) h)) (lam h hk (cong (lam x (sdbind x KH)) h)) rB)))
 ; a slot past the cells run's first N is in no Z below N
 (elq sdzout
   (pi N nat Z (list nat) m nat hZ (paths bool (lall nat (lam z (natgtb N z)) Z) true) hm (paths bool (natgtb N m) false) (paths bool (lmem m Z) false))
   (lam N Z m hZ hm (rev hZ (ind Z (lam hZ rfl) (lam z t ih (lam hZ (ifb (nateqb m z)
     (lam e (absurd (nopathsfalsetotrue (trans (sym hm) (rw (sym (nateqbtopaths m z e)) (andbtruel _ _ hZ)))))) (lam e (ih (andbtruer _ _ hZ))))))))))
 ; a call's parameter slot: full, so every read keeps its say
 (elq sdinvparam
   (pi C (list nat) e (list sdbnd) s (list sdslot) x nat w sdval t sdtm h (paths bool (sdinv C e s t) true) (paths bool
     (sdinv C (lcons sdbnd (tpair x (llen sdslot s)) e) (sdnew s (sdfull w)) t) true))
   (lam C e s x w t h (lallmono nat (sdinvp C e s) (sdinvp C (lcons sdbnd (tpair x (llen sdslot s)) e) (sdnew s (sdfull w)))
     (lam m hm (ldest (lmem (npred m) C) (lam c (paths bool (sdinvp C (lcons sdbnd (tpair x (llen sdslot s)) e) (sdnew s (sdfull w)) m) true))
       (lam hc (ldest (nateqb (npred m) x) (lam c (paths bool (sdinvp C (lcons sdbnd (tpair x (llen sdslot s)) e) (sdnew s (sdfull w)) m) true))
         (lam ex (sdinvpput C (lcons sdbnd (tpair x (llen sdslot s)) e) (sdnew s (sdfull w)) m (llen sdslot s) hc
           (cong (lam b (bool_rect (lam q nat) (succ (llen sdslot s)) (sdlook e (npred m)) b)) ex) (cong sdfullb (sdgetnewat s (sdfull w)))))
         (lam ex (let hlk
           (the (paths nat (sdlook (lcons sdbnd (tpair x (llen sdslot s)) e) (npred m)) (sdlook e (npred m))) (cong
             (lam b (bool_rect (lam q nat) (succ (llen sdslot s)) (sdlook e (npred m)) b)) ex))
           (natrem (lam y (paths bool (sdinvp C (lcons sdbnd (tpair x (llen sdslot s)) e) (sdnew s (sdfull w)) m) true)) (sdlook e (npred m))
             (lam hz (sdinvpzero C (lcons sdbnd (tpair x (llen sdslot s)) e) (sdnew s (sdfull w)) m (trans hlk hz)))
             (lam l hl (let hf (sdinvpget C e s m l hc hl hm) (sdinvpput C (lcons sdbnd (tpair x (llen sdslot s)) e) (sdnew s (sdfull w)) m l hc (trans hlk hl) (rw
               (sym (sdgetnew s (sdfull w) l (sdfullrng s l hf))) hf)))))))))
       (lam hc (sdinvpnotc C (lcons sdbnd (tpair x (llen sdslot s)) e) (sdnew s (sdfull w)) m hc))))
     (sdrn t) h))))

; --- the step: on a pure term, the cells run on the erased state answers the copy run, erased ---
(test
 (defn sdmainP (pi C (list nat) Z (list nat) N nat o bool j nat UU) (lam C Z N o j (pi t sdtm s (list sdslot) e (list sdbnd) T (list sdtag) hw (sdwf C Z N T s)
   he (paths bool (sdcenv C Z T (llen sdslot s) e) true) hp (paths bool (sdpure t) true) hi (paths bool (sdinv C e s t) true)
   (sdrel C Z N T s (sdgo o j (sder T T s) (sderenv T e) t) (sdgoc C o j s e t)))))
 ; the own slot added at the end erases to the cells run's next slot
 (elq sdcallix
   (pi C (list nat) Z (list nat) N nat T (list sdtag) s (list sdslot) hw (sdwf C Z N T s) (paths nat
     (sderix (lcat sdtag T (lcons sdtag sdown (lnil sdtag))) (llen sdslot s)) (sdhcnt T)))
   (lam C Z N T s hw (let hT (the (paths nat (llen sdtag T) (llen sdslot s)) (pr1 hw)) (let hti
     (the (paths sdtag (sdtagat (lcat sdtag T (lcons sdtag sdown (lnil sdtag))) (llen sdslot s)) sdown) (rw hT (sdtagatlast T sdown)))
     (trans (cong (lam g (sdtag_rect (lam q nat) (sdhix (lcat sdtag T (lcons sdtag sdown (lnil sdtag))) (llen sdslot s)) (lam k k) g)) hti) (rw hT (sdhixlast T (lcons
       sdtag sdown (lnil sdtag)))))))))
 ; a call's body: its bindings good on the store with the parameter's own slot
 (elq sdcallenv
   (pi C (list nat) Z (list nat) N nat hZ (paths bool (lall nat (lam z (natgtb N z)) Z) true) T (list sdtag) s (list sdslot) e2 (list sdbnd) x nat va sdval hw
     (sdwf C Z N T s) he (paths bool (sdcenv C Z T (llen sdslot s) e2) true) hx (paths bool (natgtb (llen sdslot s) (llen sdslot (sdnew s (sdfull va)))) false)
     (paths bool (sdcenv C Z (lcat sdtag T (lcons sdtag sdown (lnil sdtag))) (llen sdslot (sdnew s (sdfull va))) (lcons sdbnd (tpair x (llen sdslot s)) e2)) true))
   (lam C Z N hZ T s e2 x va hw he hx (let hT (the (paths nat (llen sdtag T) (llen sdslot s)) (pr1 hw)) (let hti
     (the (paths sdtag (sdtagat (lcat sdtag T (lcons sdtag sdown (lnil sdtag))) (llen sdslot s)) sdown) (rw hT (sdtagatlast T sdown)))
     (let hix (sdcallix C Z N T s hw) (andbboth _ _
       (the
         (paths bool
           (andb (natgtb (llen sdslot (sdnew s (sdfull va))) (llen sdslot s)) (andb
             (orb (negb (lmem x C)) (negb (lmem (sderix (lcat sdtag T (lcons sdtag sdown (lnil sdtag))) (llen sdslot s)) Z)))
             (orb (sdisown (sdtagat (lcat sdtag T (lcons sdtag sdown (lnil sdtag))) (llen sdslot s))) (lmem x C))))
           true)
         (andbboth _ _ (rw (sym (sdlennew s (sdfull va))) (natgtbsself (llen sdslot s))) (andbboth _ _
           (orbtrue2 _ _ (rw (sym hix) (cong negb (sdzout N Z (sdhcnt T) hZ (pr1 (pr2 hw)))))) (orbtl _ _ (cong sdisown hti)))))
       (sdcenvmono C Z T (lcons sdtag sdown (lnil sdtag)) (llen sdslot s) (llen sdslot (sdnew s (sdfull va))) e2 hT hx he))))))))
(test
 ; a call: a number answers as love's power, a closure runs its body over a new own slot
 (elq sdcallrel
   (pi C (list nat) Z (list nat) N nat o bool j nat hZ (paths bool (lall nat (lam z (natgtb N z)) Z) true) IH (sdmainP C Z N o j) T (list sdtag) s (list sdslot)
     vf sdval va sdval hw (sdwf C Z N T s) hvf (paths bool (sdvalok C Z T s vf) true) hva (paths bool (sdvalok C Z T s va) true)
     (sdrel C Z N T s (sdcall (sdgo o j) (sderval T vf) (sderval T va) (sder T T s)) (sdcall (sdgoc C o j) vf va s)))
   (lam C Z N o j hZ IH T s vf va hw (ind vf
     (lam b hvf hva (ifb b (lam eb (tpair T (tpair (sdextrefl T s) (tpair hw (tpair hva rfl))))) (lam eb (tpair T (tpair (sdextrefl T s) (tpair hw (tpair rfl rfl)))))))
     (lam e2 x b hvf hva (let hT (the (paths nat (llen sdtag T) (llen sdslot s)) (pr1 hw)) (let new
       (sdwfnew C Z N T s sdown (sdfull va) hw hva (lam k v h1 h2 (absurd (nopathstruetofalse (cong sdisown h1)))))
       (let T3 (lcat sdtag T (lcons sdtag sdown (lnil sdtag))) (let s3 (sdnew s (sdfull va)) (let e3 (lcons sdbnd (tpair x (llen sdslot s)) e2) (let hrng
         (the (paths bool (lall sdbnd (lam q (natgtb (llen sdtag T) (pr2 q))) e2) true) (rw (sym hT) (sdcenvrng C Z T (llen sdslot s) e2 (andbtruel _ _ hvf))))
         (let he3 (sdcallenv C Z N hZ T s e2 x va hw (andbtruel _ _ hvf) (pr1 (pr2 (pr2 (pr1 new))))) (let r
           (IH b s3 e3 T3 (pr1 (pr2 new)) he3 (andbtruel _ _ (andbtruer _ _ hvf)) (sdinvparam C e2 s x va b (andbtruer _ _ (andbtruer _ _ hvf))))
           (let eqS (the (paths (list sdslot) (sder T3 T3 s3) (sdnew (sder T T s) (sdfull (sderval T va)))) (pr2 (pr2 new))) (let eqE
             (the (paths (list sdbnd) (sderenv T3 e3) (lcons sdbnd (tpair x (llen sdslot (sder T T s))) (sderenv T e2))) (trans
               (cong (lam y (lcons sdbnd (tpair x y) (sderenv T3 e2))) (trans (sdcallix C Z N T s hw) (sym (sdlenher T T s hT))))
               (cong (lam u (lcons sdbnd (tpair x (llen sdslot (sder T T s))) u)) (sderenvcat T (lcons sdtag sdown (lnil sdtag)) e2 hrng))))
             (sdrellift C Z N T s T3 s3
               (sdgo o j (sdnew (sder T T s) (sdfull (sderval T va))) (lcons sdbnd (tpair x (llen sdslot (sder T T s))) (sderenv T e2)) b) (sdgoc C o j s3 e3 b)
               (pr1 new)
               (sdrelrw C Z N T3 s3 (sdgo o j (sdnew (sder T T s) (sdfull (sderval T va))) (lcons sdbnd (tpair x (llen sdslot (sder T T s))) (sderenv T e2)) b)
                 (sdgo o j (sder T3 T3 s3) (sderenv T3 e3) b) (sdgoc C o j s3 e3 b) (sdgoc C o j s3 e3 b)
                 (sym (trans (cong (lam u (sdgo o j u (sderenv T3 e3) b)) eqS) (cong (lam u (sdgo o j (sdnew (sder T T s) (sdfull (sderval T va))) u b)) eqE)))
                 rfl r)))))))))))))))))

; --- the step's cases: a read, a lambda ---
(test
 (defn sdrdk (pi s (list sdslot) n nat w sdslot sdres) (lam s n w (sdslot_rect (lam q sdres) (sdmiss n) (lam m (sdrdl (llen sdslot s) s n m)) (lam v (sdok v s)) w)))
 (defn sdvarres (pi s (list sdslot) n nat k nat sdres) (lam s n k (nat_rect (lam q sdres) (sdmiss n) (lam l r (sdrdk s n (sdget s l))) k)))
 ; a read: missing alike, or the copy's slot, erased, is the cells run's
 (elq sdvarrel
   (pi C (list nat) Z (list nat) N nat o bool j nat T (list sdtag) s (list sdslot) e (list sdbnd) n nat hw (sdwf C Z N T s) he
     (paths bool (sdcenv C Z T (llen sdslot s) e) true) hi (paths bool (sdinv C e s (sdvar n)) true)
     (sdrel C Z N T s (sdgo o (succ j) (sder T T s) (sderenv T e) (sdvar n)) (sdgoc C o (succ j) s e (sdvar n))))
   (lam C Z N o j T s e n hw he hi (let hi1 (andbtruel (sdinvp C e s (succ n)) true hi) (natrem
     (lam y (sdrel C Z N T s (sdgo o (succ j) (sder T T s) (sderenv T e) (sdvar n)) (sdgoc C o (succ j) s e (sdvar n)))) (sdlook e n)
     (lam hz (sdrelrw C Z N T s (sdgo o (succ j) (sder T T s) (sderenv T e) (sdvar n)) (sdmiss n) (sdgoc C o (succ j) s e (sdvar n)) (sdmiss n)
       (maponpaths nat sdres (sdvarres (sder T T s) n) (sdlook (sderenv T e) n) 0 (trans (sdlookerenv T e n) (maponpaths nat nat
         (lam y (nat_rect (lam q nat) 0 (lam l r (succ (sderix T l))) y)) (sdlook e n) 0 hz)))
       (maponpaths nat sdres (sdvarres s n) (sdlook e n) 0 hz) rfl))
     (lam l hl (let EB1 (maponpaths nat sdres (sdvarres s n) (sdlook e n) (succ l) hl) (let EH1
       (maponpaths nat sdres (sdvarres (sder T T s) n) (sdlook (sderenv T e) n) (succ (sderix T l)) (trans (sdlookerenv T e n) (maponpaths nat nat
         (lam y (nat_rect (lam q nat) 0 (lam l r (succ (sderix T l))) y)) (sdlook e n) (succ l) hl)))
       (let bk (sdlookall (lam c k (sdbndok C Z T (llen sdslot s) c k)) e n l he hl) (let hrng (sdbndrng C Z T (llen sdslot s) n l bk) (let hsv
         (the (paths bool (sdslotv C Z T s (sdget s l)) true) (sdtagokv C Z T s (sdtagat T l) (sdget s l) (sdcslottagok C Z T s l ((pr1 (pr2 (pr2 hw))) l hrng))))
         (slotrem (lam w (sdrel C Z N T s (sdgo o (succ j) (sder T T s) (sderenv T e) (sdvar n)) (sdgoc C o (succ j) s e (sdvar n)))) (sdget s l)
           (lam he0 (let hHs
             (tagrem (lam g (paths sdslot (sdget (sder T T s) (sderix T l)) sdempty)) (sdtagat T l)
               (lam et (trans
                 (maponpaths nat sdslot (lam y (sdget (sder T T s) y)) (sderix T l) (sdhix T l) (maponpaths sdtag nat
                   (lam g (sdtag_rect (lam q nat) (sdhix T l) (lam k k) g)) (sdtagat T l) sdown et))
                 (trans (sderget T T s l (maponpaths sdtag bool sdisown (sdtagat T l) sdown et) hrng) (maponpaths sdslot sdslot (sderslot T) (sdget s l) sdempty he0))))
               (lam k et (absurd (ldest (lmem n C) (lam c empty)
                 (lam hm (nopathstruetofalse (trans (sym (sdinvpget C e s (succ n) l hm hl hi1)) (maponpaths sdslot bool sdfullb (sdget s l) sdempty he0))))
                 (lam hm (nopathsfalsetotrue (trans (sym hm) (transportf sdtag (lam g (paths bool (orb (sdisown g) (lmem n C)) true)) (sdtagat T l) (sdsnp k) et (andbtruer
                   _ _ (sdbndrest C Z T (llen sdslot s) n l bk))))))))))
             (sdrelrw C Z N T s (sdgo o (succ j) (sder T T s) (sderenv T e) (sdvar n)) (sdmiss n) (sdgoc C o (succ j) s e (sdvar n)) (sdmiss n)
               (trans EH1 (maponpaths sdslot sdres (sdrdk (sder T T s) n) (sdget (sder T T s) (sderix T l)) sdempty hHs))
               (trans EB1 (maponpaths sdslot sdres (sdrdk s n) (sdget s l) sdempty he0)) rfl)))
           (lam l2 he0 (absurd (nopathsfalsetotrue (trans (sym (maponpaths sdslot bool (sdslotv C Z T s) (sdget s l) (sdouter l2) he0)) hsv))))
           (lam v he0 (sdrelrw C Z N T s (sdgo o (succ j) (sder T T s) (sderenv T e) (sdvar n)) (sdok (sderval T v) (sder T T s))
             (sdgoc C o (succ j) s e (sdvar n)) (sdok v s)
             (trans EH1 (maponpaths sdslot sdres (sdrdk (sder T T s) n) (sdget (sder T T s) (sderix T l)) (sdfull (sderval T v)) (sderread C Z N T s l v hw hrng he0)))
             (trans EB1 (maponpaths sdslot sdres (sdrdk s n) (sdget s l) (sdfull v) he0))
             (tpair T (tpair (sdextrefl T s) (tpair hw (tpair (transportf sdslot (lam u (paths bool (sdslotv C Z T s u) true)) (sdget s l) (sdfull v) he0 hsv) rfl)))))))))))))))))
 ; a lambda: the snapshot's closure, erased, is the cells run's
 (elq sdlamrel
   (pi C (list nat) Z (list nat) N nat o bool j nat T (list sdtag) s (list sdslot) e (list sdbnd) x nat b sdtm hw (sdwf C Z N T s) he
     (paths bool (sdcenv C Z T (llen sdslot s) e) true) hp (paths bool (sdpure b) true) hi (paths bool (sdinv C e s b) true)
     (sdrel C Z N T s (sdgo o (succ j) (sder T T s) (sderenv T e) (sdlam x b)) (sdgoc C o (succ j) s e (sdlam x b))))
   (lam C Z N o j T s e x b hw he hp hi (let sn (sdsnapok C Z N T s e hw he) (tpair (pr1 sn) (tpair (pr1 (pr2 sn)) (tpair (pr1 (pr2 (pr2 sn))) (tpair
     (andbboth _ _ (pr1 (pr2 (pr2 (pr2 (pr2 sn))))) (andbboth _ _ hp (lallmono nat (sdinvp C e s) (sdinvp C (pr1 (sdsnap C e s)) (pr2 (sdsnap C e s)))
       (lam m hm (sdsnapinv C e s m (sdcenvrng C Z T (llen sdslot s) e he) hm)) (sdrn b) hi)))
     (sym (trans (cong (lam u (sdok (sdclo u x b) (sder (pr1 sn) (pr1 sn) (pr2 (sdsnap C e s))))) (pr2 (pr2 (pr2 (pr2 (pr2 sn)))))) (cong
       (lam u (sdok (sdclo (sderenv T e) x b) u)) (pr1 (pr2 (pr2 (pr2 sn)))))))))))))))

; --- the application: each part in either order, then the call ---
(test
 ; a part run on a later store, under the bindings of an earlier
 (elq sdmainext
   (pi C (list nat) Z (list nat) N nat o bool j nat IH (sdmainP C Z N o j) T (list sdtag) s (list sdslot) T1 (list sdtag) s1 (list sdslot) e (list sdbnd) t sdtm
     hT (paths nat (llen sdtag T) (llen sdslot s)) hx (sdext T s T1 s1) hw1 (sdwf C Z N T1 s1) he (paths bool (sdcenv C Z T (llen sdslot s) e) true) hp
     (paths bool (sdpure t) true) hi (paths bool (sdinv C e s t) true) (sdrel C Z N T1 s1 (sdgo o j (sder T1 T1 s1) (sderenv T e) t) (sdgoc C o j s1 e t)))
   (lam C Z N o j IH T s T1 s1 e t hT hx hw1 he hp hi (let hTX (the (paths (list sdtag) T1 (lcat sdtag T (pr1 hx))) (pr1 (pr2 hx))) (let he1
     (the (paths bool (sdcenv C Z T1 (llen sdslot s1) e) true) (rw (sym hTX) (sdcenvmono C Z T (pr1 hx) (llen sdslot s) (llen sdslot s1) e hT
       (pr1 (pr2 (pr2 hx))) he)))
     (let hrng (the (paths bool (lall sdbnd (lam q (natgtb (llen sdtag T) (pr2 q))) e) true) (rw (sym hT) (sdcenvrng C Z T (llen sdslot s) e he))) (let hE
       (the (paths (list sdbnd) (sderenv T1 e) (sderenv T e)) (trans (cong (lam u (sderenv u e)) hTX) (sderenvcat T (pr1 hx) e hrng)))
       (sdrelrw C Z N T1 s1 (sdgo o j (sder T1 T1 s1) (sderenv T e) t) (sdgo o j (sder T1 T1 s1) (sderenv T1 e) t) (sdgoc C o j s1 e t) (sdgoc C o j s1 e t)
         (cong (lam u (sdgo o j (sder T1 T1 s1) u t)) (sym hE)) rfl (IH t s1 e T1 hw1 he1 hp (sdinvmono C e s s1 t (pr1 (pr2 (pr2 (pr2 hx)))) hi)))))))))
 ; a value made on an earlier store, carried to a later one
 (elq sdvalcarry
   (pi C (list nat) Z (list nat) T1 (list sdtag) s1 (list sdslot) T2 (list sdtag) s2 (list sdslot) v sdval hT1 (paths nat (llen sdtag T1) (llen sdslot s1)) hx
     (sdext T1 s1 T2 s2) hv (paths bool (sdvalok C Z T1 s1 v) true)
     (total2 a (paths sdval (sderval T2 v) (sderval T1 v)) (paths bool (sdvalok C Z T2 s2 v) true)))
   (lam C Z T1 s1 T2 s2 v hT1 hx hv (tpair (trans (cong (lam u (sderval u v)) (pr1 (pr2 hx))) (sdervalcat C Z T1 (pr1 hx) s1 v hT1 hv)) (sdvalokmono C Z T1 s1
     T2 s2 v hT1 (sdextweak T1 s1 T2 s2 hx) hv))))
 (elq sdapprel
   (pi C (list nat) Z (list nat) N nat hZ (paths bool (lall nat (lam z (natgtb N z)) Z) true) o bool j nat IH (sdmainP C Z N o j) T (list sdtag) s (list sdslot)
     e (list sdbnd) f sdtm a sdtm hw (sdwf C Z N T s) he (paths bool (sdcenv C Z T (llen sdslot s) e) true) hp (paths bool (sdpure (sdapp f a)) true) hi
     (paths bool (sdinv C e s (sdapp f a)) true) (sdrel C Z N T s (sdgo o (succ j) (sder T T s) (sderenv T e) (sdapp f a)) (sdgoc C o (succ j) s e (sdapp f a))))
   (lam C Z N hZ o (bool_rect
     (lam o (pi j nat IH (sdmainP C Z N o j) T (list sdtag) s (list sdslot) e (list sdbnd) f sdtm a sdtm hw (sdwf C Z N T s) he
       (paths bool (sdcenv C Z T (llen sdslot s) e) true) hp (paths bool (sdpure (sdapp f a)) true) hi (paths bool (sdinv C e s (sdapp f a)) true)
       (sdrel C Z N T s (sdgo o (succ j) (sder T T s) (sderenv T e) (sdapp f a)) (sdgoc C o (succ j) s e (sdapp f a)))))
     (lam j IH T s e f a hw he hp hi (let hT (the (paths nat (llen sdtag T) (llen sdslot s)) (pr1 hw)) (let hi2
       (the (paths bool (andb (sdinv C e s f) (sdinv C e s a)) true) (trans (sym (lallcat nat (sdinvp C e s) (sdrn f) (sdrn a))) hi))
       (sdbindrel C Z N T s (sdgo true j (sder T T s) (sderenv T e) f) (sdgoc C true j s e f)
         (lam vf s1 (sdbind (sdgo true j s1 (sderenv T e) a) (lam va s2 (sdcall (sdgo true j) vf va s2))))
         (lam vf s1 (sdbind (sdgoc C true j s1 e a) (lam va s2 (sdcall (sdgoc C true j) vf va s2)))) (IH f s e T hw he (andbtruel _ _ hp) (andbtruel _ _ hi2))
         (lam vf s1 T1 hx1 hw1 hvf (sdbindrel C Z N T1 s1 (sdgo true j (sder T1 T1 s1) (sderenv T e) a) (sdgoc C true j s1 e a)
           (lam va s2 (sdcall (sdgo true j) (sderval T1 vf) va s2)) (lam va s2 (sdcall (sdgoc C true j) vf va s2))
           (sdmainext C Z N true j IH T s T1 s1 e a hT hx1 hw1 he (andbtruer _ _ hp) (andbtruer _ _ hi2))
           (lam va s2 T2 hx2 hw2 hva (let cv (sdvalcarry C Z T1 s1 T2 s2 vf (pr1 hw1) hx2 hvf) (sdrelrw C Z N T2 s2
             (sdcall (sdgo true j) (sderval T1 vf) (sderval T2 va) (sder T2 T2 s2)) (sdcall (sdgo true j) (sderval T2 vf) (sderval T2 va) (sder T2 T2 s2))
             (sdcall (sdgoc C true j) vf va s2) (sdcall (sdgoc C true j) vf va s2)
             (cong (lam u (sdcall (sdgo true j) u (sderval T2 va) (sder T2 T2 s2))) (sym (pr1 cv))) rfl
             (sdcallrel C Z N true j hZ IH T2 s2 vf va hw2 (pr2 cv) hva))))))))))
     (lam j IH T s e f a hw he hp hi (let hT (the (paths nat (llen sdtag T) (llen sdslot s)) (pr1 hw)) (let hi2
       (the (paths bool (andb (sdinv C e s f) (sdinv C e s a)) true) (trans (sym (lallcat nat (sdinvp C e s) (sdrn f) (sdrn a))) hi))
       (sdbindrel C Z N T s (sdgo false j (sder T T s) (sderenv T e) a) (sdgoc C false j s e a)
         (lam va s1 (sdbind (sdgo false j s1 (sderenv T e) f) (lam vf s2 (sdcall (sdgo false j) vf va s2))))
         (lam va s1 (sdbind (sdgoc C false j s1 e f) (lam vf s2 (sdcall (sdgoc C false j) vf va s2)))) (IH a s e T hw he (andbtruer _ _ hp) (andbtruer _ _ hi2))
         (lam va s1 T1 hx1 hw1 hva (sdbindrel C Z N T1 s1 (sdgo false j (sder T1 T1 s1) (sderenv T e) f) (sdgoc C false j s1 e f)
           (lam vf s2 (sdcall (sdgo false j) vf (sderval T1 va) s2)) (lam vf s2 (sdcall (sdgoc C false j) vf va s2))
           (sdmainext C Z N false j IH T s T1 s1 e f hT hx1 hw1 he (andbtruel _ _ hp) (andbtruel _ _ hi2))
           (lam vf s2 T2 hx2 hw2 hvf (let cv (sdvalcarry C Z T1 s1 T2 s2 va (pr1 hw1) hx2 hva) (sdrelrw C Z N T2 s2
             (sdcall (sdgo false j) (sderval T2 vf) (sderval T1 va) (sder T2 T2 s2)) (sdcall (sdgo false j) (sderval T2 vf) (sderval T2 va) (sder T2 T2 s2))
             (sdcall (sdgoc C false j) vf va s2) (sdcall (sdgoc C false j) vf va s2)
             (cong (lam u (sdcall (sdgo false j) (sderval T2 vf) u (sder T2 T2 s2))) (sym (pr1 cv))) rfl
             (sdcallrel C Z N false j hZ IH T2 s2 vf va hw2 hvf (pr2 cv)))))))))))
     o))))

; --- every pure term, on any fuel ---
(test
 (elq sdmain0
   (pi C (list nat) Z (list nat) N nat o bool (pi t sdtm s (list sdslot) e (list sdbnd) T (list sdtag) hw (sdwf C Z N T s) he
     (paths bool (sdcenv C Z T (llen sdslot s) e) true) hp (paths bool (sdpure t) true) hi (paths bool (sdinv C e s t) true)
     (sdrel C Z N T s (sdgo o 0 (sder T T s) (sderenv T e) t) (sdgoc C o 0 s e t))))
   (lam C Z N o t s e T hw he hp hi rfl))
 (elq sdmainS
   (pi C (list nat) Z (list nat) N nat hZ (paths bool (lall nat (lam z (natgtb N z)) Z) true) o bool j nat IH (sdmainP C Z N o j) (pi t sdtm s (list sdslot) e
     (list sdbnd) T (list sdtag) hw (sdwf C Z N T s) he (paths bool (sdcenv C Z T (llen sdslot s) e) true) hp (paths bool (sdpure t) true) hi
     (paths bool (sdinv C e s t) true) (sdrel C Z N T s (sdgo o (succ j) (sder T T s) (sderenv T e) t) (sdgoc C o (succ j) s e t))))
   (lam C Z N hZ o j IH t (sdtm_rect
     (lam t (pi s (list sdslot) e (list sdbnd) T (list sdtag) hw (sdwf C Z N T s) he (paths bool (sdcenv C Z T (llen sdslot s) e) true) hp
       (paths bool (sdpure t) true) hi (paths bool (sdinv C e s t) true)
       (sdrel C Z N T s (sdgo o (succ j) (sder T T s) (sderenv T e) t) (sdgoc C o (succ j) s e t))))
     (lam n s e T hw he hp hi (sdvarrel C Z N o j T s e n hw he hi)) (lam s e T hw he hp hi (tpair T (tpair (sdextrefl T s) (tpair hw (tpair rfl rfl)))))
     (lam x b B s e T hw he hp hi (sdlamrel C Z N o j T s e x b hw he hp hi)) (lam f F a A s e T hw he hp hi (sdapprel C Z N hZ o j IH T s e f a hw he hp hi))
     (lam r R s e T hw he hp hi (absurd (nopathsfalsetotrue hp))) (lam n v V r R s e T hw he hp hi (absurd (nopathsfalsetotrue hp)))
     (lam b B s e T hw he hp hi (IH b s e T hw he hp hi)) t)))
 (elq sdmain
   (pi C (list nat) Z (list nat) N nat hZ (paths bool (lall nat (lam z (natgtb N z)) Z) true) o bool j nat (pi t sdtm s (list sdslot) e (list sdbnd) T
     (list sdtag) hw (sdwf C Z N T s) he (paths bool (sdcenv C Z T (llen sdslot s) e) true) hp (paths bool (sdpure t) true) hi (paths bool (sdinv C e s t) true)
     (sdrel C Z N T s (sdgo o j (sder T T s) (sderenv T e) t) (sdgoc C o j s e t))))
   (lam C Z N hZ o j (nind j (sdmain0 C Z N o) (lam j IH (sdmainS C Z N hZ o j IH))))))

; --- a row's write to an own slot, in both runs ---
(test
 (elq sderset
   (pi Tf (list sdtag) T (list sdtag) s (list sdslot) L nat w sdslot h (paths bool (sdisown (sdtagat T L)) true) (paths (list sdslot) (sder Tf T (sdset s L w)) (sdset
     (sder Tf T s) (sdhix T L) (sderslot Tf w))))
   (lam Tf T (ind T (lam s L w h rfl) (lam g t ih (lam s (ind s (lam L w h rfl) (lam x s2 ihs (lam L (nind L
     (lam w (ifb (sdisown g) (lam e h rfl) (lam e h (absurd (nopathsfalsetotrue h)))))
     (lam L2 r (lam w h (ifb (sdisown g) (lam e (cong (lam u (lcons sdslot (sderslot Tf x) u)) (ih s2 L2 w h))) (lam e (ih s2 L2 w h))))))))))))))
 (elq sdextset (pi T (list sdtag) s (list sdslot) L nat w sdval (sdextw T s T (sdset s L (sdfull w)))) (lam T s L w (tpair (lnil sdtag) (tpair
   (sym (lcatnil sdtag T))
   (tpair (rw (sym (sdlenset s L (sdfull w))) (natgtbrefl (llen sdslot s))) (lam i h (sdsetpres (lam x (paths bool (sdfullb x) true)) s L i (sdfull w) rfl h)))))))
 (elq sdwfset
   (pi C (list nat) Z (list nat) N nat T (list sdtag) s (list sdslot) L nat w sdval hw (sdwf C Z N T s) hl (paths bool (natgtb (llen sdslot s) L) true) ho
     (paths sdtag (sdtagat T L) sdown) hv (paths bool (sdvalok C Z T s w) true) hns
     (pi i nat k nat h1 (paths sdtag (sdtagat T i) (sdsnp k)) h2 (paths bool (sdfullb (sdget s i)) true) (paths bool (nateqb k (sdhix T L)) false))
     (total2 hx (sdextw T s T (sdset s L (sdfull w))) (total2 hw2 (sdwf C Z N T (sdset s L (sdfull w))) (paths (list sdslot) (sder T T (sdset s L (sdfull w))) (sdset
       (sder T T s) (sdhix T L) (sdfull (sderval T w)))))))
   (lam C Z N T s L w hw hl ho hv (let s2 (sdset s L (sdfull w)) (let hT (the (paths nat (llen sdtag T) (llen sdslot s)) (pr1 hw)) (let hx (sdextset T s L w) (let
     hown (the (paths bool (sdisown (sdtagat T L)) true) (maponpaths sdtag bool sdisown (sdtagat T L) sdown ho))
     (let hE (the (paths (list sdslot) (sder T T s2) (sdset (sder T T s) (sdhix T L) (sdfull (sderval T w)))) (sderset T T s L (sdfull w) hown)) (lam hns (tpair
       hx
       (tpair
         (tpair (trans hT (sym (sdlenset s L (sdfull w)))) (tpair (pr1 (pr2 hw)) (tpair
           (lam i h (ifb (nateqb L i)
             (lam e (let eq (the (paths nat L i) (nateqbtopaths L i e)) (transportf nat (lam y (paths bool (sdcslot C Z T s2 y) true)) L i eq (transportf sdtag
               (lam g (paths bool (sdtag_rect (lam q bool) (sdslotv C Z T s2 (sdget s2 L)) (lam k (andb (negb (lmem k Z)) (sdslotv C Z T s2 (sdget s2 L)))) g) true))
               sdown (sdtagat T L) (sym ho)
               (transportf sdslot (lam u (paths bool (sdslotv C Z T s2 u) true)) (sdfull w) (sdget s2 L) (sym (sdgetsetat s L (sdfull w) hl)) (sdvalokmono C Z T
                 s T s2 w hT hx hv))))))
             (lam e (sdcslotmono C Z T s T s2 i hT hx rfl (sdgetsetne s L i (sdfull w) e) ((pr1 (pr2 (pr2 hw))) i (transportf nat
               (lam y (paths bool (natgtb y i) true)) (llen sdslot s2) (llen sdslot s) (sdlenset s L (sdfull w)) h))))))
           (lam i k v h1 h2 (ifb (nateqb L i)
             (lam e (absurd (nopathstruetofalse (maponpaths sdtag bool sdisown (sdown) (sdsnp k) (trans (sym ho) (transportf nat
               (lam y (paths sdtag (sdtagat T y) (sdsnp k))) i L (sym (nateqbtopaths L i e)) h1))))))
             (lam e (let hs (the (paths sdslot (sdget s i) (sdfull v)) (trans (sym (sdgetsetne s L i (sdfull w) e)) h2)) (let hk
               (hns i k h1 (maponpaths sdslot bool sdfullb (sdget s i) (sdfull v) hs))
               (trans (maponpaths (list sdslot) sdslot (lam u (sdget u k)) (sder T T s2) (sdset (sder T T s) (sdhix T L) (sdfull (sderval T w))) hE) (trans
                 (sdgetsetne (sder T T s) (sdhix T L) k (sdfull (sderval T w)) (trans (nateqbsymm (sdhix T L) k) hk)) ((pr2 (pr2 (pr2 hw))) i k v h1 hs)))))))))))
         hE)))))))))))

; --- the walk down a `:`'s rows: what it keeps, and the answer it owes ---
(test
 ; every name of C a term reads is one whose row has run
 (defn sdokF (pi C (list nat) F (list nat) t sdtm bool) (lam C F t (lall nat (lam m (orb (negb (lmem (npred m) C)) (lmem (npred m) F))) (sdrn t))))
 (defn sdordw (pi C (list nat) F (list nat) t sdtm bool) (lam C F t ((sdtm_rect (lam q (pi F (list nat) bool)) (lam n (lam F false)) (lam F false)
   (lam x b B (lam F false)) (lam f FF a A (lam F false)) (lam r R (lam F false)) (lam n v V r R (lam F (andb (sdokF C F v) (R (lcons nat n F)))))
   (lam b B (lam F (sdokF C F b))) t) F)))
 ; rows ending in a body, each pure
 (defn sdchain (pi t sdtm bool) (lam t (sdtm_rect (lam q bool) (lam n false) false (lam x b B false) (lam f F a A false) (lam r R false)
   (lam n v V r R (andb (sdpure v) R)) (lam b B (sdpure b)) t)))
 ; the walk's answer: alike, a value erased
 (defn sdrelw (pi rH sdres rB sdres UU) (lam rH rB (sdres_rect (lam q UU)
   (lam v s2 (total2 T2 (list sdtag) (paths sdres rH (sdok (sderval T2 v) (sder T2 T2 s2))))) (lam n (paths sdres rH (sdmiss n))) (paths sdres rH sdfuel) rB)))
 (elq sdrelweak (pi C (list nat) Z (list nat) N nat T (list sdtag) s (list sdslot) rH sdres rB sdres h (sdrel C Z N T s rH rB) (sdrelw rH rB)) (lam C Z N T s rH
   rB (sdres_rect (lam rB (pi h (sdrel C Z N T s rH rB) (sdrelw rH rB))) (lam v s2 h (tpair (pr1 h) (pr2 (pr2 (pr2 (pr2 h)))))) (lam n h h) (lam h h) rB)))
 (elq sdrelwrw (pi rH sdres rH2 sdres rB sdres rB2 sdres eH (paths sdres rH rH2) eB (paths sdres rB rB2) h (sdrelw rH2 rB2) (sdrelw rH rB)) (lam rH rH2 rB rB2
   eH eB h (rw (sym eH) (rw (sym eB) h))))
 (elq sdbindrelw
   (pi C (list nat) Z (list nat) N nat T (list sdtag) s (list sdslot) rH sdres rB sdres KH (pi v sdval s (list sdslot) sdres) KB
     (pi v sdval s (list sdslot) sdres) h (sdrel C Z N T s rH rB) hk
     (pi v sdval s1 (list sdslot) T1 (list sdtag) hx (sdext T s T1 s1) hw (sdwf C Z N T1 s1) hv (paths bool (sdvalok C Z T1 s1 v) true) (sdrelw
       (KH (sderval T1 v) (sder T1 T1 s1)) (KB v s1)))
     (sdrelw (sdbind rH KH) (sdbind rB KB)))
   (lam C Z N T s rH rB KH KB (sdres_rect
     (lam rB (pi h (sdrel C Z N T s rH rB) hk
       (pi v sdval s1 (list sdslot) T1 (list sdtag) hx (sdext T s T1 s1) hw (sdwf C Z N T1 s1) hv (paths bool (sdvalok C Z T1 s1 v) true) (sdrelw
         (KH (sderval T1 v) (sder T1 T1 s1)) (KB v s1)))
       (sdrelw (sdbind rH KH) (sdbind rB KB))))
     (lam v s1 h hk (sdrelwrw (sdbind rH KH) (KH (sderval (pr1 h) v) (sder (pr1 h) (pr1 h) s1)) (KB v s1) (KB v s1)
       (cong (lam x (sdbind x KH)) (pr2 (pr2 (pr2 (pr2 h))))) rfl (hk v s1 (pr1 h) (pr1 (pr2 h)) (pr1 (pr2 (pr2 h))) (pr1 (pr2 (pr2 (pr2 h)))))))
     (lam n h hk (cong (lam x (sdbind x KH)) h)) (lam h hk (cong (lam x (sdbind x KH)) h)) rB)))
 (elq sdinvpmono
   (pi C (list nat) e (list sdbnd) s (list sdslot) s2 (list sdslot) m nat hf
     (pi i nat h (paths bool (sdfullb (sdget s i)) true) (paths bool (sdfullb (sdget s2 i)) true)) h (paths bool (sdinvp C e s m) true)
     (paths bool (sdinvp C e s2 m) true))
   (lam C e s s2 m hf h (orbmono2 _ _ _ (lam h2 (orbmono2 _ _ _ (lam h3 (hf (npred (sdlook e (npred m))) h3)) h2)) h)))
 (elq sdinvF
   (pi C (list nat) E (list sdbnd) s (list sdslot) F (list nat) t sdtm h (paths bool (sdokF C F t) true) hf
     (pi m nat h (paths bool (lmem (npred m) F) true) (paths bool (sdinvp C E s m) true)) (paths bool (sdinv C E s t) true))
   (lam C E s F t h hf (lallmono nat (lam m (orb (negb (lmem (npred m) C)) (lmem (npred m) F))) (sdinvp C E s)
     (lam m hm (ldest (lmem (npred m) C) (lam c (paths bool (sdinvp C E s m) true))
       (lam hc (hf m (transportf bool (lam b (paths bool (orb (negb b) (lmem (npred m) F)) true)) (lmem (npred m) C) true hc hm)))
       (lam hc (sdinvpnotc C E s m hc))))
     (sdrn t) h)))
 (elq natgtbdown (pi a nat c nat h (paths bool (natgtb a (succ c)) true) (paths bool (natgtb a c) true)) (lam a (nind a
   (lam c h (absurd (nopathsfalsetotrue h))) (lam a2 ih (lam c (nind c (lam h rfl) (lam c2 r (lam h (ih c2 h)))))))))
 ; a name bound once is in no row after its own
 (elq sdcnt1 (pi n nat l (list nat) h (paths bool (natgtb 2 (lcount n (lcons nat n l))) true) (paths bool (lmem n l) false)) (lam n l h (lcount0 n l (natrem
   (lam y (paths nat (lcount n l) 0)) (lcount n l) (lam hz hz)
   (lam c hc (absurd (nopathsfalsetotrue (trans (sym (cong (natgtb 1) hc)) (transportf bool
     (lam b (paths bool (natgtb 2 (lif nat b (succ (lcount n l)) (lcount n l))) true)) (nateqb n n) true (nateqbrefl n) h)))))))))
 (elq sdcntcons (pi x nat y nat l (list nat) h (paths bool (natgtb 2 (lcount x (lcons nat y l))) true) (paths bool (natgtb 2 (lcount x l)) true)) (lam x y l (ifb
   (nateqb x y) (lam e h (natgtbdown 2 (lcount x l) h)) (lam e h h)))))

; --- one row: its value run, its own slot written in both runs, the rest walked ---
(test
 (defn sdwalkP (pi C (list nat) Z (list nat) N nat o bool E (list sdbnd) j nat UU) (lam C Z N o E j (pi t sdtm T (list sdtag) s (list sdslot) F (list nat) hw
   (sdwf C Z N T s) he (paths bool (sdcenv C Z T (llen sdslot s) E) true) hown
   (pi n nat L nat h (paths nat (sdlook E n) (succ L)) (paths sdtag (sdtagat T L) sdown)) hzc
   (pi n nat L nat h (paths nat (sdlook E n) (succ L)) hc (paths bool (lmem n C) false) (paths bool (lmem (sdhix T L) Z) true)) hpend
   (pi n nat L nat h (paths nat (sdlook E n) (succ L)) hc (paths bool (lmem n C) true) hn (paths bool (lmem n (sdnames t)) true) (paths sdslot (sdget s L) sdempty))
   hu (pi n nat hc (paths bool (lmem n C) true) (paths bool (natgtb 2 (lcount n (sdnames t))) true)) hnz
   (pi n nat h (paths bool (lmem n (sdnames t)) true) (paths bool (nateqb (sdlook E n) 0) false)) hch (paths bool (sdchain t) true) hord
   (paths bool (sdordw C F t) true) hfull (pi m nat h (paths bool (lmem (npred m) F) true) (paths bool (sdinvp C E s m) true))
   (sdrelw (sdgo o j (sder T T s) (sderenv T E) t) (sdgoc C o j s E t)))))
 (elq sdwalkrow
   (pi C (list nat) Z (list nat) N nat hZ (paths bool (lall nat (lam z (natgtb N z)) Z) true) o bool E (list sdbnd) hinj (sdinj E) j nat IH
     (sdwalkP C Z N o E j) n nat v sdtm r sdtm T (list sdtag) s (list sdslot) F (list nat) hw (sdwf C Z N T s) he
     (paths bool (sdcenv C Z T (llen sdslot s) E) true) hown (pi n nat L nat h (paths nat (sdlook E n) (succ L)) (paths sdtag (sdtagat T L) sdown)) hzc
     (pi n nat L nat h (paths nat (sdlook E n) (succ L)) hc (paths bool (lmem n C) false) (paths bool (lmem (sdhix T L) Z) true)) hpend
     (pi n2 nat L nat h (paths nat (sdlook E n2) (succ L)) hc (paths bool (lmem n2 C) true) hn (paths bool (lmem n2 (sdnames (sdrow n v r))) true) (paths sdslot
       (sdget s L) sdempty))
     hu (pi n2 nat hc (paths bool (lmem n2 C) true) (paths bool (natgtb 2 (lcount n2 (sdnames (sdrow n v r)))) true)) hnz
     (pi n2 nat h (paths bool (lmem n2 (sdnames (sdrow n v r))) true) (paths bool (nateqb (sdlook E n2) 0) false)) hch (paths bool (sdchain (sdrow n v r)) true)
     hord (paths bool (sdordw C F (sdrow n v r)) true) hfull (pi m nat h (paths bool (lmem (npred m) F) true) (paths bool (sdinvp C E s m) true))
     (sdrelw (sdgo o (succ j) (sder T T s) (sderenv T E) (sdrow n v r)) (sdgoc C o (succ j) s E (sdrow n v r))))
   (lam C Z N hZ o E hinj j IH n v r T s F hw he hown hzc hpend hu hnz hch hord hfull (let hT (the (paths nat (llen sdtag T) (llen sdslot s)) (pr1 hw)) (let hm
     (sdmain C Z N hZ o j v s E T hw he (andbtruel _ _ hch) (sdinvF C E s F v (andbtruel _ _ hord) hfull))
     (let hrngE
       (the (paths bool (lall sdbnd (lam q (natgtb (llen sdtag T) (pr2 q))) E) true) (transportf nat
         (lam y (paths bool (lall sdbnd (lam q (natgtb y (pr2 q))) E) true)) (llen sdslot s) (llen sdtag T) (sym hT) (sdcenvrng C Z T (llen sdslot s) E he)))
       (let rngS
         (the (pi n2 nat L2 nat h (paths nat (sdlook E n2) (succ L2)) (paths bool (natgtb (llen sdslot s) L2) true)) (lam n2 L2 h (sdbndrng C Z T
           (llen sdslot s) n2 L2 (sdlookall (lam c k (sdbndok C Z T (llen sdslot s) c k)) E n2 L2 he h))))
         (let rngT
           (the (pi n2 nat L2 nat h (paths nat (sdlook E n2) (succ L2)) (paths bool (natgtb (llen sdtag T) L2) true)) (lam n2 L2 h (transportf nat
             (lam y (paths bool (natgtb y L2) true)) (llen sdslot s) (llen sdtag T) (sym hT) (rngS n2 L2 h))))
           (natrem (lam y (sdrelw (sdgo o (succ j) (sder T T s) (sderenv T E) (sdrow n v r)) (sdgoc C o (succ j) s E (sdrow n v r)))) (sdlook E n)
             (lam hz (absurd (nopathstruetofalse (trans (sym (maponpaths nat bool (lam y (nateqb y 0)) (sdlook E n) 0 hz)) (hnz n (orbtl _ _ (nateqbrefl n)))))))
             (lam L hl (sdbindrelw C Z N T s (sdgo o j (sder T T s) (sderenv T E) v) (sdgoc C o j s E v)
               (lam w s1 (sdgo o j (sdset s1 (npred (sdlook (sderenv T E) n)) (sdfull w)) (sderenv T E) r))
               (lam w s1 (sdgoc C o j (sdset s1 (npred (sdlook E n)) (sdfull w)) E r)) hm
               (lam w s1 T1 hx hw1 hv (let hLs (rngS n L hl) (let hLT (rngT n L hl) (let hL1
                 (natgtbtr (llen sdslot s) L (llen sdslot s1) hLs (pr1 (pr2 (pr2 hx))))
                 (let hTX (the (paths (list sdtag) T1 (lcat sdtag T (pr1 hx))) (pr1 (pr2 hx))) (let catT
                   (the (pi L2 nat h (paths bool (natgtb (llen sdtag T) L2) true) (paths sdtag (sdtagat T1 L2) (sdtagat T L2))) (lam L2 h (trans
                     (maponpaths (list sdtag) sdtag (lam u (sdtagat u L2)) T1 (lcat sdtag T (pr1 hx)) hTX) (sdtagatcat T (pr1 hx) L2 h))))
                   (let catH
                     (the (pi L2 nat h (paths bool (natgtb (llen sdtag T) L2) true) (paths nat (sdhix T1 L2) (sdhix T L2))) (lam L2 h (trans
                       (maponpaths (list sdtag) nat (lam u (sdhix u L2)) T1 (lcat sdtag T (pr1 hx)) hTX) (sdhixcat T (pr1 hx) L2 h))))
                     (let ho (the (paths sdtag (sdtagat T L) sdown) (hown n L hl)) (let ho1 (the (paths sdtag (sdtagat T1 L) sdown) (trans (catT L hLT) ho)) (let
                       hix1 (the (paths nat (sdhix T1 L) (sdhix T L)) (catH L hLT))
                       (let hixT
                         (the (paths nat (sderix T L) (sdhix T L)) (maponpaths sdtag nat (lam g (sdtag_rect (lam q nat) (sdhix T L) (lam k k) g)) (sdtagat T L)
                           sdown ho))
                         (let hHE
                           (the (paths nat (npred (sdlook (sderenv T E) n)) (sdhix T1 L)) (trans
                             (maponpaths nat nat npred (sdlook (sderenv T E) n) (succ (sderix T L)) (trans (sdlookerenv T E n) (maponpaths nat nat
                               (lam y (nat_rect (lam q nat) 0 (lam l r (succ (sderix T l))) y)) (sdlook E n) (succ L) hl)))
                             (trans hixT (sym hix1))))
                           (let hns
                             (the
                               (pi i nat k nat h1 (paths sdtag (sdtagat T1 i) (sdsnp k)) h2 (paths bool (sdfullb (sdget s1 i)) true) (paths bool
                                 (nateqb k (sdhix T1 L)) false))
                               (lam i k h1 h2 (ldest (nateqb k (sdhix T1 L)) (lam c (paths bool (nateqb k (sdhix T1 L)) false))
                                 (lam ek (absurd (ldest (lmem n C) (lam c empty)
                                   (lam hc (let he1
                                     (the (paths sdslot (sdget s1 L) sdempty) (trans ((pr2 (pr2 (pr2 (pr2 hx)))) L hLs) (hpend n L hl hc (orbtl _ _ (nateqbrefl n)))))
                                     (let hH
                                       (the (paths sdslot (sdget (sder T1 T1 s1) (sdhix T1 L)) sdempty) (trans
                                         (sderget T1 T1 s1 L (maponpaths sdtag bool sdisown (sdtagat T1 L) sdown ho1) hL1)
                                         (maponpaths sdslot sdslot (sderslot T1) (sdget s1 L) sdempty he1)))
                                       (slotrem (lam u empty) (sdget s1 i)
                                         (lam e (nopathsfalsetotrue (trans (sym (maponpaths sdslot bool sdfullb (sdget s1 i) sdempty e)) h2)))
                                         (lam l2 e (nopathsfalsetotrue (trans (sym (maponpaths sdslot bool sdfullb (sdget s1 i) (sdouter l2) e)) h2)))
                                         (lam v2 e (nopathsfalsetotrue (maponpaths sdslot bool sdfullb sdempty (sdfull (sderval T1 v2)) (trans (sym hH) (transportf
                                           nat (lam y (paths sdslot (sdget (sder T1 T1 s1) y) (sdfull (sderval T1 v2)))) k (sdhix T1 L)
                                           (nateqbtopaths k (sdhix T1 L) ek) ((pr2 (pr2 (pr2 hw1))) i k v2 h1 e))))))))))
                                   (lam hc (let hcs (the (paths bool (sdcslot C Z T1 s1 i) true) ((pr1 (pr2 (pr2 hw1))) i (sdfullrng s1 i h2))) (let hnk
                                     (the (paths bool (negb (lmem k Z)) true) (andbtruel _ _ (transportf sdtag
                                       (lam g (paths bool
                                         (sdtag_rect (lam q bool) (sdslotv C Z T1 s1 (sdget s1 i))
                                           (lam k2 (andb (negb (lmem k2 Z)) (sdslotv C Z T1 s1 (sdget s1 i)))) g)
                                         true))
                                       (sdtagat T1 i) (sdsnp k) h1 hcs)))
                                     (nopathsfalsetotrue (trans (sym (maponpaths bool bool negb (lmem (sdhix T L) Z) true (hzc n L hl hc))) (trans
                                       (maponpaths nat bool (lam y (negb (lmem y Z))) (sdhix T L) k (sym (trans (nateqbtopaths k (sdhix T1 L) ek) hix1))) hnk)))))))))
                                 (lam ek ek))))
                             (let set (sdwfset C Z N T1 s1 L w hw1 hL1 ho1 hv hns) (let s2 (sdset s1 L (sdfull w)) (let he2
                               (the (paths bool (sdcenv C Z T1 (llen sdslot s2) E) true) (transportf nat (lam y (paths bool (sdcenv C Z T1 y E) true))
                                 (llen sdslot s1) (llen sdslot s2) (sym (sdlenset s1 L (sdfull w)))
                                 (transportf (list sdtag) (lam u (paths bool (sdcenv C Z u (llen sdslot s1) E) true)) (lcat sdtag T (pr1 hx)) T1 (sym hTX) (sdcenvmono
                                   C Z T (pr1 hx) (llen sdslot s) (llen sdslot s1) E hT (pr1 (pr2 (pr2 hx))) he))))
                               (let hown2
                                 (the (pi n2 nat L2 nat h (paths nat (sdlook E n2) (succ L2)) (paths sdtag (sdtagat T1 L2) sdown)) (lam n2 L2 h (trans
                                   (catT L2 (rngT n2 L2 h)) (hown n2 L2 h))))
                                 (let hzc2
                                   (the
                                     (pi n2 nat L2 nat h (paths nat (sdlook E n2) (succ L2)) hc (paths bool (lmem n2 C) false) (paths bool
                                       (lmem (sdhix T1 L2) Z) true))
                                     (lam n2 L2 h hc (transportf nat (lam y (paths bool (lmem y Z) true)) (sdhix T L2) (sdhix T1 L2)
                                       (sym (catH L2 (rngT n2 L2 h))) (hzc n2 L2 h hc))))
                                   (let hpend2
                                     (the
                                       (pi n2 nat L2 nat h (paths nat (sdlook E n2) (succ L2)) hc (paths bool (lmem n2 C) true) hn
                                         (paths bool (lmem n2 (sdnames r)) true) (paths sdslot (sdget s2 L2) sdempty))
                                       (lam n2 L2 h hc hn (ldest (nateqb L L2) (lam c (paths sdslot (sdget s2 L2) sdempty))
                                         (lam eL (absurd (let e2
                                           (the (paths nat n2 n) (nateqbtopaths n2 n (hinj n2 n
                                             (trans h (trans (maponpaths nat nat (lam y (succ y)) L2 L (sym (nateqbtopaths L L2 eL))) (sym hl)))
                                             (maponpaths nat bool (lam y (nateqb y 0)) (sdlook E n2) (succ L2) h))))
                                           (let hcn (the (paths bool (lmem n C) true) (transportf nat (lam y (paths bool (lmem y C) true)) n2 n e2 hc)) (nopathsfalsetotrue (trans
                                             (sym (sdcnt1 n (sdnames r) (hu n hcn))) (transportf nat (lam y (paths bool (lmem y (sdnames r)) true)) n2 n e2 hn)))))))
                                         (lam eL (trans (sdgetsetne s1 L L2 (sdfull w) eL) (trans ((pr2 (pr2 (pr2 (pr2 hx)))) L2 (rngS n2 L2 h)) (hpend n2 L2 h
                                           hc (orbtrue2 _ _ hn))))))))
                                     (let hfull2
                                       (the (pi m nat h (paths bool (lmem (npred m) (lcons nat n F)) true) (paths bool (sdinvp C E s2 m) true)) (lam m hm (ldest
                                         (nateqb (npred m) n) (lam c (paths bool (sdinvp C E s2 m) true))
                                         (lam en (ldest (lmem (npred m) C) (lam c (paths bool (sdinvp C E s2 m) true))
                                           (lam hc (sdinvpput C E s2 m L hc
                                             (trans (maponpaths nat nat (sdlook E) (npred m) n (nateqbtopaths (npred m) n en)) hl)
                                             (maponpaths sdslot bool sdfullb (sdget s2 L) (sdfull w) (sdgetsetat s1 L (sdfull w) hL1))))
                                           (lam hc (sdinvpnotc C E s2 m hc))))
                                         (lam en (sdinvpmono C E s s2 m
                                           (lam i hi (sdsetpres (lam x (paths bool (sdfullb x) true)) s1 L i (sdfull w) rfl ((pr1 (pr2 (pr2 (pr2 hx)))) i hi)))
                                           (hfull m (transportf bool (lam b (paths bool (orb b (lmem (npred m) F)) true)) (nateqb (npred m) n) false en hm)))))))
                                       (let rec
                                         (IH r T1 s2 (lcons nat n F) (pr1 (pr2 set)) he2 hown2 hzc2 hpend2 (lam n2 hc (sdcntcons n2 n (sdnames r) (hu n2 hc)))
                                           (lam n2 h (hnz n2 (orbtrue2 _ _ h))) (andbtruer _ _ hch) (andbtruer _ _ hord) hfull2)
                                         (let storeEq
                                           (the
                                             (paths (list sdslot) (sdset (sder T1 T1 s1) (npred (sdlook (sderenv T E) n)) (sdfull (sderval T1 w))) (sder T1 T1 s2))
                                             (trans
                                               (maponpaths nat (list sdslot) (lam y (sdset (sder T1 T1 s1) y (sdfull (sderval T1 w))))
                                                 (npred (sdlook (sderenv T E) n)) (sdhix T1 L) hHE)
                                               (sym (pr2 (pr2 set)))))
                                           (let envEq
                                             (the (paths (list sdbnd) (sderenv T E) (sderenv T1 E)) (sym (trans
                                               (maponpaths (list sdtag) (list sdbnd) (lam u (sderenv u E)) T1 (lcat sdtag T (pr1 hx)) hTX)
                                               (sderenvcat T (pr1 hx) E hrngE))))
                                             (sdrelwrw
                                               (sdgo o j (sdset (sder T1 T1 s1) (npred (sdlook (sderenv T E) n)) (sdfull (sderval T1 w))) (sderenv T E) r)
                                               (sdgo o j (sder T1 T1 s2) (sderenv T1 E) r) (sdgoc C o j (sdset s1 (npred (sdlook E n)) (sdfull w)) E r)
                                               (sdgoc C o j s2 E r)
                                               (trans
                                                 (maponpaths (list sdslot) sdres (lam u (sdgo o j u (sderenv T E) r))
                                                   (sdset (sder T1 T1 s1) (npred (sdlook (sderenv T E) n)) (sdfull (sderval T1 w))) (sder T1 T1 s2) storeEq)
                                                 (maponpaths (list sdbnd) sdres (lam u (sdgo o j (sder T1 T1 s2) u r)) (sderenv T E) (sderenv T1 E) envEq))
                                               (maponpaths nat sdres (lam y (sdgoc C o j (sdset s1 (npred y) (sdfull w)) E r)) (sdlook E n) (succ L) hl) rec)))))))))))))))))))))))))))))))))))

; --- the walk, on any fuel ---
(test
 (elq sdcwalk0
   (pi C (list nat) Z (list nat) N nat o bool E (list sdbnd) t sdtm (pi T (list sdtag) s (list sdslot) F (list nat) hw (sdwf C Z N T s) he
     (paths bool (sdcenv C Z T (llen sdslot s) E) true) hown (pi n nat L nat h (paths nat (sdlook E n) (succ L)) (paths sdtag (sdtagat T L) sdown)) hzc
     (pi n nat L nat h (paths nat (sdlook E n) (succ L)) hc (paths bool (lmem n C) false) (paths bool (lmem (sdhix T L) Z) true)) hpend
     (pi n nat L nat h (paths nat (sdlook E n) (succ L)) hc (paths bool (lmem n C) true) hn (paths bool (lmem n (sdnames t)) true) (paths sdslot (sdget s L) sdempty))
     hu (pi n nat hc (paths bool (lmem n C) true) (paths bool (natgtb 2 (lcount n (sdnames t))) true)) hnz
     (pi n nat h (paths bool (lmem n (sdnames t)) true) (paths bool (nateqb (sdlook E n) 0) false)) hch (paths bool (sdchain t) true) hord
     (paths bool (sdordw C F t) true) hfull (pi m nat h (paths bool (lmem (npred m) F) true) (paths bool (sdinvp C E s m) true))
     (sdrelw (sdgo o 0 (sder T T s) (sderenv T E) t) (sdgoc C o 0 s E t))))
   (lam C Z N o E t T s F hw he hown hzc hpend hu hnz hch hord hfull rfl))
 (elq sdcwalkS
   (pi C (list nat) Z (list nat) N nat hZ (paths bool (lall nat (lam z (natgtb N z)) Z) true) o bool E (list sdbnd) hinj (sdinj E) j nat IH
     (sdwalkP C Z N o E j) t sdtm
     (pi T (list sdtag) s (list sdslot) F (list nat) hw (sdwf C Z N T s) he (paths bool (sdcenv C Z T (llen sdslot s) E) true) hown
       (pi n nat L nat h (paths nat (sdlook E n) (succ L)) (paths sdtag (sdtagat T L) sdown)) hzc
       (pi n nat L nat h (paths nat (sdlook E n) (succ L)) hc (paths bool (lmem n C) false) (paths bool (lmem (sdhix T L) Z) true)) hpend
       (pi n nat L nat h (paths nat (sdlook E n) (succ L)) hc (paths bool (lmem n C) true) hn (paths bool (lmem n (sdnames t)) true) (paths sdslot (sdget s L) sdempty))
       hu (pi n nat hc (paths bool (lmem n C) true) (paths bool (natgtb 2 (lcount n (sdnames t))) true)) hnz
       (pi n nat h (paths bool (lmem n (sdnames t)) true) (paths bool (nateqb (sdlook E n) 0) false)) hch (paths bool (sdchain t) true) hord
       (paths bool (sdordw C F t) true) hfull (pi m nat h (paths bool (lmem (npred m) F) true) (paths bool (sdinvp C E s m) true))
       (sdrelw (sdgo o (succ j) (sder T T s) (sderenv T E) t) (sdgoc C o (succ j) s E t))))
   (lam C Z N hZ o E hinj j IH t (sdtm_rect
     (lam t (pi T (list sdtag) s (list sdslot) F (list nat) hw (sdwf C Z N T s) he (paths bool (sdcenv C Z T (llen sdslot s) E) true) hown
       (pi n nat L nat h (paths nat (sdlook E n) (succ L)) (paths sdtag (sdtagat T L) sdown)) hzc
       (pi n nat L nat h (paths nat (sdlook E n) (succ L)) hc (paths bool (lmem n C) false) (paths bool (lmem (sdhix T L) Z) true)) hpend
       (pi n nat L nat h (paths nat (sdlook E n) (succ L)) hc (paths bool (lmem n C) true) hn (paths bool (lmem n (sdnames t)) true) (paths sdslot (sdget s L) sdempty))
       hu (pi n nat hc (paths bool (lmem n C) true) (paths bool (natgtb 2 (lcount n (sdnames t))) true)) hnz
       (pi n nat h (paths bool (lmem n (sdnames t)) true) (paths bool (nateqb (sdlook E n) 0) false)) hch (paths bool (sdchain t) true) hord
       (paths bool (sdordw C F t) true) hfull (pi m nat h (paths bool (lmem (npred m) F) true) (paths bool (sdinvp C E s m) true))
       (sdrelw (sdgo o (succ j) (sder T T s) (sderenv T E) t) (sdgoc C o (succ j) s E t))))
     (lam n T s F hw he hown hzc hpend hu hnz hch hord hfull (absurd (nopathsfalsetotrue hch)))
     (lam T s F hw he hown hzc hpend hu hnz hch hord hfull (absurd (nopathsfalsetotrue hch)))
     (lam x b B T s F hw he hown hzc hpend hu hnz hch hord hfull (absurd (nopathsfalsetotrue hch)))
     (lam f FF a A T s F hw he hown hzc hpend hu hnz hch hord hfull (absurd (nopathsfalsetotrue hch)))
     (lam r R T s F hw he hown hzc hpend hu hnz hch hord hfull (absurd (nopathsfalsetotrue hch)))
     (lam n v V r R T s F hw he hown hzc hpend hu hnz hch hord hfull (sdwalkrow C Z N hZ o E hinj j IH n v r T s F hw he hown hzc hpend hu hnz hch hord hfull))
     (lam b B T s F hw he hown hzc hpend hu hnz hch hord hfull (sdrelweak C Z N T s (sdgo o j (sder T T s) (sderenv T E) b) (sdgoc C o j s E b) (sdmain C Z N hZ
       o j b s E T hw he hch (sdinvF C E s F b hord hfull))))
     t)))
 (elq sdcwalk
   (pi C (list nat) Z (list nat) N nat hZ (paths bool (lall nat (lam z (natgtb N z)) Z) true) o bool E (list sdbnd) hinj (sdinj E) j nat t sdtm (pi T
     (list sdtag) s (list sdslot) F (list nat) hw (sdwf C Z N T s) he (paths bool (sdcenv C Z T (llen sdslot s) E) true) hown
     (pi n nat L nat h (paths nat (sdlook E n) (succ L)) (paths sdtag (sdtagat T L) sdown)) hzc
     (pi n nat L nat h (paths nat (sdlook E n) (succ L)) hc (paths bool (lmem n C) false) (paths bool (lmem (sdhix T L) Z) true)) hpend
     (pi n nat L nat h (paths nat (sdlook E n) (succ L)) hc (paths bool (lmem n C) true) hn (paths bool (lmem n (sdnames t)) true) (paths sdslot (sdget s L) sdempty))
     hu (pi n nat hc (paths bool (lmem n C) true) (paths bool (natgtb 2 (lcount n (sdnames t))) true)) hnz
     (pi n nat h (paths bool (lmem n (sdnames t)) true) (paths bool (nateqb (sdlook E n) 0) false)) hch (paths bool (sdchain t) true) hord
     (paths bool (sdordw C F t) true) hfull (pi m nat h (paths bool (lmem (npred m) F) true) (paths bool (sdinvp C E s m) true))
     (sdrelw (sdgo o j (sder T T s) (sderenv T E) t) (sdgoc C o j s E t))))
   (lam C Z N hZ o E hinj j (nind j (sdcwalk0 C Z N o E) (lam j IH (sdcwalkS C Z N hZ o E hinj j IH))))))

; --- the order bxset leaves: a value of C is read by no row at or before its own ---
(test
 ; no row up to v's own reads v
 (defn bxsafe (pi v nat X bxrows bool) (lam v X (list_rect bxrow (lam q bool) true
   (lam x t ih (andb (negb (lany bxrd (lam d (andb (nateqb v (pr1 d)) true)) (bxreads x))) (bool_rect (lam q bool) true ih (nateqb v (bxname x))))) X)))
 (elq natgtbup (pi a nat c nat h (paths bool (natgtb a c) false) (paths bool (natgtb a (succ c)) false)) (lam a c h (ldest (natgtb a (succ c))
   (lam q (paths bool (natgtb a (succ c)) false)) (lam e (absurd (nopathstruetofalse (trans (sym (natgtbdown a c e)) h)))) (lam e e))))
 (elq natgtbaddself (pi a nat k nat (paths bool (natgtb a (add k a)) false)) (lam a k (nind k (natgtbrefl a) (lam k2 r (natgtbup a (add k2 a) r)))))
 (elq addS (pi a nat b nat (paths nat (add a (succ b)) (succ (add a b)))) (lam a b (nind a rfl (lam k r (cong (lam y (succ y)) r)))))
 (elq lposmem (pi v nat l (list nat) h (paths bool (lmem v l) true) (paths bool (nateqb (lpos v l) 0) false)) (lam v l (ind l
   (lam h (absurd (nopathsfalsetotrue h)))
   (lam y t ih (lam h (rev h (ifb (nateqb v y) (lam e h rfl) (lam e h (natrem
     (lam q (paths bool (nateqb (nat_rect (lam q nat) 0 (lam k r (succ (succ k))) (lpos v t)) 0) false)) (lpos v t)
     (lam hz (absurd (nopathstruetofalse (trans (sym (cong (lam y (nateqb y 0)) hz)) (ih h)))))
     (lam k hk (cong (lam y (nateqb (nat_rect (lam q nat) 0 (lam k r (succ (succ k))) y) 0)) hk)))))))))))
 ; not near, counted from row i0 + 1, keeps every row up to v's own off v
 (elq bxsafeof
   (pi v nat X bxrows i0 nat hv (paths bool (lmem v (bxnames X)) true) h
     (paths bool (orb (nateqb (bxfw (lam r d true) v X (succ i0)) 0) (natgtb (bxfw (lam r d true) v X (succ i0)) (add (lpos v (bxnames X)) i0))) true)
     (paths bool (bxsafe v X) true))
   (lam v X (ind X (lam i0 hv h (absurd (nopathsfalsetotrue hv))) (lam x t ih (lam i0 hv (let hp (lposmem v (bxnames (lcons bxrow x t)) hv) (ifb
     (lany bxrd (lam d (andb (nateqb v (pr1 d)) true)) (bxreads x))
     (lam e h (absurd (natrem (lam y empty) (lpos v (bxnames (lcons bxrow x t))) (lam hz (nopathstruetofalse (trans (sym (cong (lam y (nateqb y 0)) hz)) hp))) (lam
       k hk
       (nopathsfalsetotrue (trans (sym (natgtbaddself i0 k)) (transportf nat (lam y (paths bool (natgtb (succ i0) (add y i0)) true))
         (lpos v (bxnames (lcons bxrow x t))) (succ k) hk h)))))))
     (lam e h (rev h (ifb (nateqb v (bxname x)) (lam e2 h rfl) (lam e2 h (let hv2
       (the (paths bool (lmem v (bxnames t)) true) (transportf bool (lam b (paths bool (orb b (lmem v (bxnames t))) true)) (nateqb v (bxname x)) false e2 hv))
       (natrem (lam y (paths bool (bxsafe v t) true)) (lpos v (bxnames t))
         (lam hz (absurd (nopathstruetofalse (trans (sym (cong (lam y (nateqb y 0)) hz)) (lposmem v (bxnames t) hv2)))))
         (lam k hk (ih (succ i0) hv2 (rw (sym hk) (rw (sym (addS k i0)) (transportf nat
           (lam y (paths bool
             (orb (nateqb (bxfw (lam r d true) v t (succ (succ i0))) 0) (natgtb (bxfw (lam r d true) v t (succ (succ i0))) (add
               (nat_rect (lam q nat) 0 (lam k r (succ (succ k))) y) i0)))
             true))
           (lpos v (bxnames t)) (succ k) hk h))))))))))))))))))
 (elq lallat (pi p (pi a nat bool) l (list nat) x nat h (paths bool (lall nat p l) true) hx (paths bool (lmem x l) true) (paths bool (p x) true)) (lam p l x (ind
   l (lam h hx (absurd (nopathsfalsetotrue hx)))
   (lam y t ih (lam h hx (ldest (nateqb x y) (lam c (paths bool (p x) true)) (lam e (rw (sym (nateqbtopaths x y e)) (andbtruel _ _ h))) (lam e (ih
     (andbtruer _ _ h) (transportf bool (lam b (paths bool (orb b (lmem x t)) true)) (nateqb x y) false e hx)))))))))
 (elq sdrnnz (pi t sdtm (paths bool (lall nat (lam m (negb (nateqb m 0))) (sdrn t)) true)) (lam t (sdtm_rect
   (lam t (paths bool (lall nat (lam m (negb (nateqb m 0))) (sdrn t)) true)) (lam n rfl) rfl (lam x b B B)
   (lam f F a A (trans (lallcat nat (lam m (negb (nateqb m 0))) (sdrn f) (sdrn a)) (andbboth _ _ F A))) (lam r R R)
   (lam n v V r R (trans (lallcat nat (lam m (negb (nateqb m 0))) (sdrn v) (sdrn r)) (andbboth _ _ V R))) (lam b B B) t)))
 ; a walk is in order while each name of C has run or is safe ahead
 (elq sdordok
   (pi C (list nat) t sdtm F (list nat) hch (paths bool (sdchain t) true) hi
     (pi c nat hc (paths bool (lmem c C) true) (paths bool (orb (lmem c F) (andb (lmem c (sdnames t)) (bxsafe (succ c) (sdbx t)))) true))
     (paths bool (sdordw C F t) true))
   (lam C t (sdtm_rect
     (lam t (pi F (list nat) hch (paths bool (sdchain t) true) hi
       (pi c nat hc (paths bool (lmem c C) true) (paths bool (orb (lmem c F) (andb (lmem c (sdnames t)) (bxsafe (succ c) (sdbx t)))) true))
       (paths bool (sdordw C F t) true)))
     (lam n F hch hi (absurd (nopathsfalsetotrue hch))) (lam F hch hi (absurd (nopathsfalsetotrue hch))) (lam x b B F hch hi (absurd (nopathsfalsetotrue hch)))
     (lam f FF a A F hch hi (absurd (nopathsfalsetotrue hch))) (lam r R F hch hi (absurd (nopathsfalsetotrue hch)))
     (lam n v V r R F hch hi (andbboth _ _
       (lallmono nat (lam m (lmem m (sdrn v))) (lam m (orb (negb (lmem (npred m) C)) (lmem (npred m) F)))
         (lam m hm (ldest (lmem (npred m) C) (lam q (paths bool (orb (negb (lmem (npred m) C)) (lmem (npred m) F)) true))
           (lam hc (ldest (lmem (npred m) F) (lam q (paths bool (orb (negb (lmem (npred m) C)) (lmem (npred m) F)) true)) (lam hf (rw (sym hc) hf)) (lam hf (absurd (let
             hsafe
             (the (paths bool (negb (lany bxrd (lam d (andb (nateqb (succ (npred m)) (pr1 d)) true)) (sdrds v false))) true) (andbtruel _ _ (andbtruer _ _ (transportf
               bool (lam b (paths bool (orb b (andb (lmem (npred m) (sdnames (sdrow n v r))) (bxsafe (succ (npred m)) (sdbx (sdrow n v r))))) true))
               (lmem (npred m) F) false hf (hi (npred m) hc)))))
             (let hrd (bxrdany m (sdrds v false) (rw (sym (sdrdsn v false)) hm)) (let hnz
               (the (paths bool (negb (nateqb m 0)) true) (lallat (lam m (negb (nateqb m 0))) (sdrn v) m (sdrnnz v) hm))
               (let hsm
                 (the (paths nat (succ (npred m)) m) (natrem (lam y (paths nat (succ (npred m)) m)) m
                   (lam hz (absurd (nopathsfalsetotrue (trans (sym (cong (lam y (negb (nateqb y 0))) hz)) hnz))))
                   (lam k hk (trans (cong (lam y (succ (npred y))) hk) (sym hk)))))
                 (nopathsfalsetotrue (trans (sym (cong negb hrd)) (rw hsm hsafe)))))))))))
           (lam hc (rw (sym hc) rfl))))
         (sdrn v) (lallmemself (sdrn v)))
       (R (lcons nat n F) (andbtruer _ _ hch) (lam c hc (let h1 (hi c hc) (ldest (lmem c F)
         (lam q (paths bool (orb (lmem c (lcons nat n F)) (andb (lmem c (sdnames r)) (bxsafe (succ c) (sdbx r)))) true)) (lam hf (orbtl _ _ (orbtrue2 _ _ hf)))
         (lam hf (let h2
           (the (paths bool (andb (lmem c (sdnames (sdrow n v r))) (bxsafe (succ c) (sdbx (sdrow n v r)))) true) (transportf bool
             (lam b (paths bool (orb b (andb (lmem c (sdnames (sdrow n v r))) (bxsafe (succ c) (sdbx (sdrow n v r))))) true)) (lmem c F) false hf h1))
           (ldest (nateqb c n) (lam q (paths bool (orb (lmem c (lcons nat n F)) (andb (lmem c (sdnames r)) (bxsafe (succ c) (sdbx r)))) true))
             (lam en (orbtl _ _ (orbtl _ _ en)))
             (lam en (orbtrue2 _ _ (andbboth _ _
               (transportf bool (lam b (paths bool (orb b (lmem c (sdnames r))) true)) (nateqb c n) false en (andbtruel _ _ h2))
               (transportf bool (lam b (paths bool (bool_rect (lam q bool) true (bxsafe (succ c) (sdbx r)) b) true)) (nateqb c n) false en (andbtruer _ _ (andbtruer
                 _ _ h2)))))))))))))))
     (lam b B F hch hi (lallmono nat (lam m true) (lam m (orb (negb (lmem (npred m) C)) (lmem (npred m) F)))
       (lam m hm (ldest (lmem (npred m) C) (lam q (paths bool (orb (negb (lmem (npred m) C)) (lmem (npred m) F)) true))
         (lam hc (ldest (lmem (npred m) F) (lam q (paths bool (orb (negb (lmem (npred m) C)) (lmem (npred m) F)) true)) (lam hf (rw (sym hc) hf)) (lam hf (absurd (nopathsfalsetotrue (transportf
           bool (lam b (paths bool (orb b false) true)) (lmem (npred m) F) false hf (hi (npred m) hc)))))))
         (lam hc (rw (sym hc) rfl))))
       (sdrn b) (lalltrue nat (sdrn b))))
     t))))

; --- the hoisted rows: boxset's rows hoisted, the same names as often, rows ending in a body ---
(test
 (elq lfilterext (pi A UU p (pi a A bool) q (pi a A bool) f (pi x A (paths bool (p x) (q x))) l (list A) (paths (list A) (lfilter A p l) (lfilter A q l))) (lam
   A p q f l
   (ind l rfl (lam x t ih (trans (cong (lam b (lif (list A) b (lcons A x (lfilter A p t)) (lfilter A p t))) (f x)) (cong
     (lam u (lif (list A) (q x) (lcons A x u) u)) ih))))))
 (elq sdbxtail (pi r sdtm (paths bxrows (sdbx (sdtail r)) (lnil bxrow))) (lam r (sdtm_rect (lam r (paths bxrows (sdbx (sdtail r)) (lnil bxrow))) (lam n rfl) rfl
   (lam x b B rfl) (lam f F a A rfl) (lam r R rfl) (lam n v V r R R) (lam b B rfl) r)))
 (elq sdbxsel
   (pi hs (list nat) c bool r sdtm tl sdtm (paths bxrows (sdbx (sdhsel hs c r tl)) (lcat bxrow
     (lfilter bxrow (lam x (bool_rect (lam q bool) c (negb c) (lmem (bxname x) hs))) (sdbx r)) (sdbx tl))))
   (lam hs c r tl (sdtm_rect
     (lam r (paths bxrows (sdbx (sdhsel hs c r tl)) (lcat bxrow (lfilter bxrow (lam x (bool_rect (lam q bool) c (negb c) (lmem (bxname x) hs))) (sdbx r)) (sdbx tl))))
     (lam n rfl) rfl (lam x b B rfl) (lam f F a A rfl) (lam r R rfl)
     (lam n v V r2 R (ifb (bool_rect (lam q bool) c (negb c) (lmem (succ n) hs))
       (lam e (cong (lam u (lcons bxrow (tpair (succ n) (tpair (sdislam v) (sdrds v false))) u)) R)) (lam e R)))
     (lam b B rfl) r)))
 (elq sdbxhoist (pi r sdtm (paths bxrows (sdbx (sdhoist r)) (bxhoist (sdbx r)))) (lam r (let hs (bxhoistq (sdbx r)) (let X (sdbx r) (let E2
   (the (paths bxrows (sdbx (sdhsel hs false r (sdtail r))) (lfilter bxrow (lam x (negb (lmem (bxname x) hs))) X)) (trans (sdbxsel hs false r (sdtail r)) (trans
     (cong (lam u (lcat bxrow (lfilter bxrow (lam x (bool_rect (lam q bool) false (negb false) (lmem (bxname x) hs))) X) u)) (sdbxtail r))
     (trans (lcatnil bxrow (lfilter bxrow (lam x (bool_rect (lam q bool) false (negb false) (lmem (bxname x) hs))) X)) (lfilterext bxrow
       (lam x (bool_rect (lam q bool) false (negb false) (lmem (bxname x) hs))) (lam x (negb (lmem (bxname x) hs)))
       (lam x (ifb (lmem (bxname x) hs) (lam e rfl) (lam e rfl))) X)))))
   (trans (sdbxsel hs true r (sdhsel hs false r (sdtail r))) (trans
     (cong (lam u (lcat bxrow (lfilter bxrow (lam x (bool_rect (lam q bool) true (negb true) (lmem (bxname x) hs))) X) u)) E2)
     (cong (lam u (lcat bxrow u (lfilter bxrow (lam x (negb (lmem (bxname x) hs))) X))) (lfilterext bxrow
       (lam x (bool_rect (lam q bool) true (negb true) (lmem (bxname x) hs))) (lam x (lmem (bxname x) hs))
       (lam x (ifb (lmem (bxname x) hs) (lam e rfl) (lam e rfl))) X)))))))))
 (elq sdhoistcnt (pi r sdtm c nat (paths nat (lcount c (sdnames (sdhoist r))) (lcount c (sdnames r)))) (lam r c (trans
   (sym (lcountsucc c (sdnames (sdhoist r))))
   (trans (cong (lam l (lcount (succ c) l)) (sym (sdbxnames (sdhoist r)))) (trans (cong (lam X (lcount (succ c) (bxnames X))) (sdbxhoist r)) (trans
     (bxhoistcnt (sdbx r) (succ c)) (trans (cong (lam l (lcount (succ c) l)) (sdbxnames r)) (lcountsucc c (sdnames r)))))))))
 (elq sdhoistmem (pi r sdtm n nat h (paths bool (lmem n (sdnames (sdhoist r))) true) (paths bool (lmem n (sdnames r)) true)) (lam r n h (ldest
   (lmem n (sdnames r)) (lam q (paths bool (lmem n (sdnames r)) true)) (lam e e)
   (lam e (absurd (nopathsfalsetotrue (trans (sym (lcount0 n (sdnames (sdhoist r)) (trans (sdhoistcnt r n) (lcountmem0 n (sdnames r) e)))) h)))))))
 (elq sdhoistmem2 (pi r sdtm n nat h (paths bool (lmem n (sdnames r)) true) (paths bool (lmem n (sdnames (sdhoist r))) true)) (lam r n h (ldest
   (lmem n (sdnames (sdhoist r))) (lam q (paths bool (lmem n (sdnames (sdhoist r))) true)) (lam e e)
   (lam e (absurd (nopathsfalsetotrue (trans (sym (lcount0 n (sdnames r) (trans (sym (sdhoistcnt r n)) (lcountmem0 n (sdnames (sdhoist r)) e)))) h)))))))
 (elq sdchainsel
   (pi hs (list nat) c bool r sdtm tl sdtm hr (paths bool (sdchain r) true) htl (paths bool (sdchain tl) true) (paths bool (sdchain (sdhsel hs c r tl)) true))
   (lam hs c r tl (sdtm_rect (lam r (pi hr (paths bool (sdchain r) true) htl (paths bool (sdchain tl) true) (paths bool (sdchain (sdhsel hs c r tl)) true)))
     (lam n hr htl htl) (lam hr htl htl) (lam x b B hr htl htl) (lam f F a A hr htl htl) (lam r R hr htl htl)
     (lam n v V r2 R hr htl (ifb (bool_rect (lam q bool) c (negb c) (lmem (succ n) hs)) (lam e (andbboth _ _ (andbtruel _ _ hr) (R (andbtruer _ _ hr) htl))) (lam
       e (R (andbtruer _ _ hr) htl))))
     (lam b B hr htl htl) r)))
 (elq sdchaintail (pi r sdtm hr (paths bool (sdchain r) true) (paths bool (sdchain (sdtail r)) true)) (lam r (sdtm_rect
   (lam r (pi hr (paths bool (sdchain r) true) (paths bool (sdchain (sdtail r)) true))) (lam n hr hr) (lam hr hr) (lam x b B hr hr) (lam f F a A hr hr)
   (lam r R hr hr) (lam n v V r2 R hr (R (andbtruer _ _ hr))) (lam b B hr hr) r)))
 (elq sdchainhoist (pi r sdtm hr (paths bool (sdchain r) true) (paths bool (sdchain (sdhoist r)) true)) (lam r hr (sdchainsel (bxhoistq (sdbx r)) true r
   (sdhsel (bxhoistq (sdbx r)) false r (sdtail r)) hr (sdchainsel (bxhoistq (sdbx r)) false r (sdtail r) hr (sdchaintail r hr))))))

; --- a value bxset leaves out is safe in hoisted order ---
(test
 (elq lanynone (pi v nat X bxrows h (paths bool (lmem v (bxnames X)) false) (paths bool (lany bxrow (lam x (andb (nateqb v (bxname x)) (bxlam x))) X) false)) (lam
   v X (ind X (lam h rfl) (lam x t ih (lam h (rw (sym (orbfl _ _ h)) (ih (orbfr _ _ h))))))))
 (elq bxlamqone
   (pi v nat X bxrows h (paths nat (lcount v (bxnames X)) 1) (paths bool (bxlamq X v) (lany bxrow (lam x (andb (nateqb v (bxname x)) (bxlam x))) X)))
   (lam v X (ind X (lam h (absurd (nopathstruetofalse (cong (lam y (nateqb y 0)) h)))) (lam x t ih (lam h (rev h (ifb (nateqb v (bxname x))
     (lam e h (trans (sym (orbfalse (bxlam x))) (cong (lam b (orb (bxlam x) b)) (sym (lanynone v t (lcount0 v (bxnames t) (cong npred h))))))) (lam e h (ih h)))))))))
 (elq bxlamqhoist (pi X bxrows v nat h (paths nat (lcount v (bxnames X)) 1) (paths bool (bxlamq (bxhoist X) v) (bxlamq X v))) (lam X v h (trans
   (bxlamqone v (bxhoist X) (trans (bxhoistcnt X v) h))
   (trans
     (lanycat bxrow (lam x (andb (nateqb v (bxname x)) (bxlam x))) (lfilter bxrow (lam r (lmem (bxname r) (bxhoistq X))) X) (lfilter bxrow
       (lam r (negb (lmem (bxname r) (bxhoistq X)))) X))
     (trans (lanysplit bxrow (lam x (andb (nateqb v (bxname x)) (bxlam x))) (lam r (lmem (bxname r) (bxhoistq X))) X) (sym (bxlamqone v X h)))))))
 (elq addzero (pi n nat (paths nat (add n 0) n)) (lam n (nind n rfl (lam k r (cong (lam y (succ y)) r)))))
 (elq demorg (pi a bool b bool h (paths bool (andb (negb a) (negb b)) false) (paths bool (orb a b) true)) (lam a b (ifb a (lam e h rfl) (lam e (ifb b
   (lam e2 h rfl) (lam e2 h (absurd (nopathstruetofalse h))))))))
 (elq sdcsafe
   (pi r sdtm c nat hc (paths bool (lmem c (sdcset r)) true) (paths bool (andb (lmem c (sdnames (sdhoist r))) (bxsafe (succ c) (sdbx (sdhoist r)))) true))
   (lam r c hc (let X (sdbx r) (let H (bxhoist (sdbx r)) (let v (succ c) (let hf
     (the (paths bool (andb (lmem c (sdnames r)) (andb (sdvonce r c) (negb (lmem (succ c) (bxset (bxhoist (sdbx r))))))) true) (trans
       (sym (lmemfilter (lam n (andb (sdvonce r n) (negb (lmem (succ n) (bxset (bxhoist (sdbx r))))))) c (sdnames r))) hc))
     (let hon (andbtruel _ _ (andbtruer _ _ hf)) (let hc1
       (the (paths nat (lcount c (sdnames r)) 1) (nateqbtopaths (lcount c (sdnames r)) 1 (andbtruel _ _ hon)))
       (let hlam (the (paths bool (bxlamq (sdbx r) (succ c)) false) (negbtrue _ (andbtruer _ _ hon))) (let hcX
         (the (paths nat (lcount (succ c) (bxnames (sdbx r))) 1) (trans (cong (lam l (lcount (succ c) l)) (sdbxnames r)) (trans (lcountsucc c (sdnames r)) hc1)))
         (let hcH (the (paths nat (lcount (succ c) (bxnames H)) 1) (trans (bxhoistcnt (sdbx r) (succ c)) hcX)) (let hlamH
           (the (paths bool (bxlamq H (succ c)) false) (trans (bxlamqhoist (sdbx r) (succ c) hcX) hlam))
           (let hmH
             (the (paths bool (lmem (succ c) (bxnames H)) true) (ldest (lmem (succ c) (bxnames H)) (lam q (paths bool (lmem (succ c) (bxnames H)) true))
               (lam e e) (lam e (absurd (nopathstruetofalse (cong (lam y (nateqb y 0)) (trans (sym (lcountmem0 (succ c) (bxnames H) e)) hcH)))))))
             (let hnset (the (paths bool (lmem (succ c) (bxset H)) false) (negbtrue _ (andbtruer _ _ (andbtruer _ _ hf)))) (let hbox
               (the (paths bool (bxbox H (succ c)) false) (ldest (bxbox H (succ c)) (lam q (paths bool (bxbox H (succ c)) false))
                 (lam e (absurd (nopathstruetofalse (trans (sym (bxsetbox H (succ c) hmH rfl e)) hnset)))) (lam e e)))
               (let hb2
                 (the (paths bool (orb (bxnear H (bxnames H) (succ c)) (lmem (succ c) (bxreach H (bxnames H)))) false) (transportf nat
                   (lam y (paths bool
                     (orb (negb (natgtb 2 y)) (andb (negb false) (orb (bxnear H (bxnames H) (succ c)) (lmem (succ c) (bxreach H (bxnames H)))))) false))
                   (lcount (succ c) (bxnames H)) 1 hcH
                   (transportf bool
                     (lam b (paths bool
                       (orb (negb (natgtb 2 (lcount (succ c) (bxnames H)))) (andb (negb b) (orb (bxnear H (bxnames H) (succ c)) (lmem (succ c) (bxreach H (bxnames H))))))
                       false))
                     (bxlamq H (succ c)) false hlamH hbox)))
                 (let hn2
                   (the
                     (paths bool
                       (andb (negb (nateqb (bxfirst H (lam r d true) (succ c)) 0)) (negb (natgtb (bxfirst H (lam r d true) (succ c)) (lpos (succ c) (bxnames H)))))
                       false)
                     (transportf bool
                       (lam b (paths bool
                         (andb
                           (negb (nateqb
                             (bool_rect (lam q nat) (bxfirst H (lam r d (orb (negb (pr2 d)) (negb (bxlam r)))) (succ c)) (bxfirst H (lam r d true) (succ c)) b)
                             0))
                           (negb (natgtb
                             (bool_rect (lam q nat) (bxfirst H (lam r d (orb (negb (pr2 d)) (negb (bxlam r)))) (succ c)) (bxfirst H (lam r d true) (succ c)) b)
                             (lpos (succ c) (bxnames H)))))
                         false))
                       (bxlamq H (succ c)) false hlamH (orbfl _ _ hb2)))
                   (let hsafe (bxsafeof (succ c) H 0 hmH (rw (sym (addzero (lpos (succ c) (bxnames H)))) (demorg _ _ hn2))) (andbboth _ _
                     (sdhoistmem2 r c (andbtruel _ _ hf)) (rw (sym (sdbxhoist r)) hsafe)))))))))))))))))))))

; --- the start: the entered store tagged all own, Z the slots of names outside C ---
(test
 (defn sdtall (pi S (list sdslot) (list sdtag)) (lam S (lmap sdslot sdtag (lam x sdown) S)))
 (elq sdtagown (pi S (list sdslot) L nat h (paths bool (natgtb (llen sdslot S) L) true) (paths sdtag (sdtagat (sdtall S) L) sdown)) (lam S (ind S
   (lam L h (absurd (nopathsfalsetotrue h))) (lam x t ih (lam L (nind L (lam h rfl) (lam j r (lam h (ih j h)))))))))
 (elq sdhixall (pi S (list sdslot) L nat h (paths bool (natgtb (llen sdslot S) L) true) (paths nat (sdhix (sdtall S) L) L)) (lam S (ind S
   (lam L h (absurd (nopathsfalsetotrue h))) (lam x t ih (lam L (nind L (lam h rfl) (lam j r (lam h (cong (lam y (succ y)) (ih j h))))))))))
 (elq sdhcntall (pi S (list sdslot) (paths nat (sdhcnt (sdtall S)) (llen sdslot S))) (lam S (ind S rfl (lam x t ih (cong (lam y (succ y)) ih)))))
 (elq sderixall (pi S (list sdslot) k nat h (paths bool (natgtb (llen sdslot S) k) true) (paths nat (sderix (sdtall S) k) k)) (lam S k h (trans
   (cong (lam g (sdtag_rect (lam q nat) (sdhix (sdtall S) k) (lam k k) g)) (sdtagown S k h)) (sdhixall S k h))))
 (elq sderall (pi Tf (list sdtag) S (list sdslot) h (sdempt S) (paths (list sdslot) (sder Tf (sdtall S) S) S)) (lam Tf S (ind S (lam h rfl) (lam x t ih (lam h (let
   hx (the (paths sdslot x sdempty) (h 0))
   (trans (maponpaths (list sdslot) (list sdslot) (lam w (lcons sdslot (sderslot Tf x) w)) (sder Tf (sdtall t) t) t (ih (lam l (h (succ l))))) (maponpaths
     sdslot (list sdslot) (lam w (lcons sdslot w t)) (sderslot Tf x) x (trans (maponpaths sdslot sdslot (lam w (sderslot Tf w)) x sdempty hx) (sym hx))))))))))
 (elq sderenvall
   (pi S (list sdslot) E (list sdbnd) h (paths bool (lall sdbnd (lam p (natgtb (llen sdslot S) (pr2 p))) E) true) (paths (list sdbnd) (sderenv (sdtall S) E) E))
   (lam S E (ind E (lam h rfl) (lam p t ih (lam h (trans
     (maponpaths sdbnd (list sdbnd) (lam q (lcons sdbnd q (sderenv (sdtall S) t))) (tpair (pr1 p) (sderix (sdtall S) (pr2 p))) p (maponpaths nat sdbnd
       (lam k (tpair (pr1 p) k)) (sderix (sdtall S) (pr2 p)) (pr2 p) (sderixall S (pr2 p) (andbtruel _ _ h))))
     (maponpaths (list sdbnd) (list sdbnd) (lam u (lcons sdbnd p u)) (sderenv (sdtall S) t) t (ih (andbtruer _ _ h)))))))))
 ; sdenter binds each name once: every binding is its name's first
 (defn sdfirst (pi e (list sdbnd) p sdbnd bool) (lam e p (nateqb (sdlook e (pr1 p)) (succ (pr2 p)))))
 (elq sdenterfirst
   (pi ns (list nat) e (list sdbnd) s (list sdslot) seen (list nat) h (paths bool (lall sdbnd (lam p (andb (lmem (pr1 p) seen) (sdfirst e p))) e) true) (paths
     bool (lall sdbnd (sdfirst (pr1 (sdenter (lnil sdbnd) e s seen ns))) (pr1 (sdenter (lnil sdbnd) e s seen ns))) true))
   (lam ns (ind ns (lam e s seen h (lallmono sdbnd (lam p (andb (lmem (pr1 p) seen) (sdfirst e p))) (sdfirst e) (lam p hp (andbtruer _ _ hp)) e h)) (lam n t ih (lam
     e s seen
     (ifb (lmem n seen) (lam en h (ih e s seen h)) (lam en h (ih (lcons sdbnd (tpair n (llen sdslot s)) e)
       (sdnew s (nat_rect (lam q sdslot) sdempty (lam l r (sdouter l)) (sdlook (lnil sdbnd) n))) (lcons nat n seen)
       (andbboth _ _ (andbboth _ _ (orbtl _ _ (nateqbrefl n)) (rw (sym (nateqbrefl n)) (nateqbrefl (succ (llen sdslot s))))) (lallmono sdbnd
         (lam p (andb (lmem (pr1 p) seen) (sdfirst e p))) (lam p (andb (lmem (pr1 p) (lcons nat n seen)) (sdfirst (lcons sdbnd (tpair n (llen sdslot s)) e) p)))
         (lam p hp (let hm (andbtruel _ _ hp) (let hne
           (the (paths bool (nateqb (pr1 p) n) false) (ldest (nateqb (pr1 p) n) (lam q (paths bool (nateqb (pr1 p) n) false))
             (lam eq (absurd (nopathstruetofalse (trans (sym (transportf nat (lam y (paths bool (lmem y seen) true)) (pr1 p) n (nateqbtopaths (pr1 p) n eq) hm)) en))))
             (lam eq eq)))
           (andbboth _ _ (orbtrue2 _ _ hm) (rw (sym hne) (andbtruer _ _ hp))))))
         e h))))))))))
 (elq sdbndat (pi E (list sdbnd) S (list sdslot) hb (sdbnd1 E S) q sdbnd hq (paths bool (sdfirst E q) true) (paths bool (natgtb (llen sdslot S) (pr2 q)) true)) (lam
   E S hb q hq
   (transportf nat (lam y (paths bool (natgtb (succ (llen sdslot S)) y) true)) (sdlook E (pr1 q)) (succ (pr2 q))
     (nateqbtopaths (sdlook E (pr1 q)) (succ (pr2 q)) hq) (hb (pr1 q)))))
 (elq sdbndall
   (pi E (list sdbnd) S (list sdslot) hb (sdbnd1 E S) hf (paths bool (lall sdbnd (sdfirst E) E) true) (paths bool
     (lall sdbnd (lam p (natgtb (llen sdslot S) (pr2 p))) E) true))
   (lam E S hb hf (lallmono sdbnd (sdfirst E) (lam p (natgtb (llen sdslot S) (pr2 p))) (sdbndat E S hb) E hf)))
 ; Z: the slots of bindings outside C
 (defn sdzof (pi C (list nat) e (list sdbnd) (list nat)) (lam C e (lmap sdbnd nat (lam p (pr2 p)) (lfilter sdbnd (lam p (negb (lmem (pr1 p) C))) e))))
 (elq sdlookz
   (pi C (list nat) e (list sdbnd) n nat L nat h (paths nat (sdlook e n) (succ L)) hc (paths bool (lmem n C) false) (paths bool (lmem L (sdzof C e)) true))
   (lam C e n L (ind e (lam h hc (absurd (nopathstruetofalse (cong (lam y (nateqb y 0)) h)))) (lam p t ih (lam h hc (rev h (ifb (nateqb n (pr1 p))
     (lam en h (let hc1 (transportf nat (lam y (paths bool (lmem y C) false)) n (pr1 p) (nateqbtopaths n (pr1 p) en) hc) (rw (sym hc1) (orbtl _ _ (rw
       (sym (cong npred h)) (nateqbrefl L))))))
     (lam en h (let IH (ih h hc) (ldest (lmem (pr1 p) C) (lam z (paths bool (lmem L (sdzof C (lcons sdbnd p t))) true)) (lam e1 (rw (sym e1) IH)) (lam e1 (rw
       (sym e1) (orbtrue2 _ _ IH)))))))))))))
 (elq sdzfree
   (pi C (list nat) E (list sdbnd) hinj (sdinj E) l (list sdbnd) hl (paths bool (lall sdbnd (sdfirst E) l) true) c nat k nat hc (paths bool (lmem c C) true) hk
     (paths nat (sdlook E c) (succ k)) (paths bool (lmem k (sdzof C l)) false))
   (lam C E hinj l (ind l (lam hl c k hc hk rfl) (lam q t ih (lam hl c k hc hk (let IH (ih (andbtruer _ _ hl) c k hc hk) (let hq
     (nateqbtopaths (sdlook E (pr1 q)) (succ (pr2 q)) (andbtruel _ _ hl))
     (ldest (lmem (pr1 q) C) (lam z (paths bool (lmem k (sdzof C (lcons sdbnd q t))) false)) (lam e1 (rw (sym e1) IH)) (lam e1 (let hne
       (the (paths bool (nateqb k (pr2 q)) false) (ldest (nateqb k (pr2 q)) (lam z (paths bool (nateqb k (pr2 q)) false))
         (lam ek (absurd (let hlk (trans hq (trans (cong (lam y (succ y)) (sym (nateqbtopaths k (pr2 q) ek))) (sym hk))) (let hz
           (transportf nat (lam y (paths bool (nateqb y 0) false)) (succ (pr2 q)) (sdlook E (pr1 q)) (sym hq) rfl)
           (let hqc (hinj (pr1 q) c hlk hz) (nopathstruetofalse (trans
             (sym (transportf nat (lam y (paths bool (lmem y C) true)) c (pr1 q) (sym (nateqbtopaths (pr1 q) c hqc)) hc)) e1)))))))
         (lam ek ek)))
       (rw (sym e1) (rw (sym hne) IH))))))))))))
 (elq sdzbound
   (pi C (list nat) N nat e (list sdbnd) h (paths bool (lall sdbnd (lam p (natgtb N (pr2 p))) e) true) (paths bool (lall nat (lam z (natgtb N z)) (sdzof C e)) true))
   (lam C N e (ind e (lam h rfl) (lam p t ih (lam h (ldest (lmem (pr1 p) C)
     (lam z (paths bool (lall nat (lam z (natgtb N z)) (sdzof C (lcons sdbnd p t))) true)) (lam e1 (rw (sym e1) (ih (andbtruer _ _ h))))
     (lam e1 (rw (sym e1) (andbboth _ _ (andbtruel _ _ h) (ih (andbtruer _ _ h))))))))))))

; --- the law: a let run with C's names copied answers as the cells run, up to erasure ---
(test
 (elq sdstartwf (pi C (list nat) Z (list nat) S0 (list sdslot) hemp (sdempt S0) (sdwf C Z (llen sdslot S0) (sdtall S0) S0)) (lam C Z S0 hemp (tpair
   (llenmap sdslot sdtag (lam x sdown) S0)
   (tpair (rw (sym (sdhcntall S0)) (natgtbrefl (llen sdslot S0))) (tpair (lam i h (rw (sym (sdtagown S0 i h)) (rw (sym (hemp i)) rfl))) (lam i k v h1 h2 (absurd (nopathstruetofalse (cong
     (lam w (sdslot_rect (lam q bool) true (lam l true) (lam v false) w)) (trans (sym (hemp i)) h2))))))))))
 (elq sdstartenv
   (pi C (list nat) E0 (list sdbnd) S0 (list sdslot) hb (sdbnd1 E0 S0) hinj (sdinj E0) hf (paths bool (lall sdbnd (sdfirst E0) E0) true) (paths bool
     (sdcenv C (sdzof C E0) (sdtall S0) (llen sdslot S0) E0) true))
   (lam C E0 S0 hb hinj hf (lallmono sdbnd (sdfirst E0) (lam p (sdbndok C (sdzof C E0) (sdtall S0) (llen sdslot S0) (pr1 p) (pr2 p)))
     (lam q hq (let hk (sdbndat E0 S0 hb q hq) (let hlk (nateqbtopaths (sdlook E0 (pr1 q)) (succ (pr2 q)) hq) (andbboth _ _ hk (andbboth _ _
       (ldest (lmem (pr1 q) C) (lam z (paths bool (orb (negb (lmem (pr1 q) C)) (negb (lmem (sderix (sdtall S0) (pr2 q)) (sdzof C E0)))) true))
         (lam e1 (rw (sym e1) (rw (sym (sderixall S0 (pr2 q) hk)) (rw (sym (sdzfree C E0 hinj E0 hf (pr1 q) (pr2 q) e1 hlk)) rfl)))) (lam e1 (rw (sym e1) rfl)))
       (rw (sym (sdtagown S0 (pr2 q) hk)) rfl))))))
     E0 hf)))
 ; from any entered store: empty slots, bounded, injective, every name seen, each binding its name's first
 (elq sdcstart
   (pi o bool j nat r sdtm hch (paths bool (sdchain r) true) E0 (list sdbnd) S0 (list sdslot) hei (sdei E0 S0 (lcat nat (sdnames r) (lnil nat))) hf
     (paths bool (lall sdbnd (sdfirst E0) E0) true) (sdrelw (sdgo o j S0 E0 (sdhoist r)) (sdgoc (sdcset r) o j S0 E0 (sdhoist r))))
   (lam o j r hch E0 S0 hei hf (let hbnd (sdbndall E0 S0 (pr1 (pr2 hei)) hf) (transportf (list sdslot)
     (lam s (sdrelw (sdgo o j s E0 (sdhoist r)) (sdgoc (sdcset r) o j S0 E0 (sdhoist r)))) (sder (sdtall S0) (sdtall S0) S0) S0
     (sderall (sdtall S0) S0 (pr1 hei))
     (transportf (list sdbnd) (lam e (sdrelw (sdgo o j (sder (sdtall S0) (sdtall S0) S0) e (sdhoist r)) (sdgoc (sdcset r) o j S0 E0 (sdhoist r))))
       (sderenv (sdtall S0) E0) E0 (sderenvall S0 E0 hbnd)
       (sdcwalk (sdcset r) (sdzof (sdcset r) E0) (llen sdslot S0) (sdzbound (sdcset r) (llen sdslot S0) E0 hbnd) o E0 (pr1 (pr2 (pr2 hei))) j (sdhoist r)
         (sdtall S0) S0 (lnil nat) (sdstartwf (sdcset r) (sdzof (sdcset r) E0) S0 (pr1 hei))
         (sdstartenv (sdcset r) E0 S0 (pr1 (pr2 hei)) (pr1 (pr2 (pr2 hei))) hf)
         (lam n L h (sdtagown S0 L (transportf nat (lam y (paths bool (natgtb (succ (llen sdslot S0)) y) true)) (sdlook E0 n) (succ L) h ((pr1 (pr2 hei)) n))))
         (lam n L h hc (rw
           (sym (sdhixall S0 L (transportf nat (lam y (paths bool (natgtb (succ (llen sdslot S0)) y) true)) (sdlook E0 n) (succ L) h ((pr1 (pr2 hei)) n))))
           (sdlookz (sdcset r) E0 n L h hc)))
         (lam n L h hc hn ((pr1 hei) L))
         (lam n hc (rw
           (sym (trans (sdhoistcnt r n) (nateqbtopaths (lcount n (sdnames r)) 1 (andbtruel _ _ (andbtruel _ _ (andbtruer _ _ (trans
             (sym (lmemfilter (lam n (andb (sdvonce r n) (negb (lmem (succ n) (bxset (bxhoist (sdbx r))))))) n (sdnames r))) hc)))))))
           rfl))
         (lam n h ((pr2 (pr2 (pr2 hei))) n (rw (sym (lcatnil nat (sdnames r))) (sdhoistmem r n h)))) (sdchainhoist r hch)
         (sdordok (sdcset r) (sdhoist r) (lnil nat) (sdchainhoist r hch) (lam c hc (sdcsafe r c hc))) (lam m h (absurd (nopathsfalsetotrue h)))))))))
 (elq sdcellsS (pi o bool j nat r sdtm hch (paths bool (sdchain r) true) (sdrelw (sdrunh o (succ j) (sdlet r)) (sdrunhb o (succ j) (sdlet r)))) (lam o j r hch (sdcstart
   o j r hch (pr1 (sdenter (lnil sdbnd) (lnil sdbnd) (lnil sdslot) (lnil nat) (sdnames r)))
   (pr2 (sdenter (lnil sdbnd) (lnil sdbnd) (lnil sdslot) (lnil nat) (sdnames r))) (sdenterok (sdnames r) (lnil sdbnd) (lnil sdslot) (lnil nat) sdeinit)
   (sdenterfirst (sdnames r) (lnil sdbnd) (lnil sdslot) (lnil nat) rfl))))
 (elq sdcellsok (pi o bool k nat r sdtm hch (paths bool (sdchain r) true) (sdrelw (sdrunh o k (sdlet r)) (sdrunhb o k (sdlet r)))) (lam o k r hch (natrem
   (lam y (sdrelw (sdrunh o y (sdlet r)) (sdrunhb o y (sdlet r)))) k (lam e rfl) (lam j e (sdcellsS o j r hch))))))

; --- with the hoist's: a pure let whose cells run ends in normal form copies C and answers as it ---
(test
 (elq sdcellskeep
   (pi o bool k nat r sdtm hch (paths bool (sdchain r) true) hp (paths bool (sdrowspure r) true) hn (paths bool (sdnf (sdrunh o k (sdlet r))) true) (sdrelw
     (sdrun o k (sdlet r)) (sdrunhb o k (sdlet r))))
   (lam o k r hch hp hn (rw (sym (sdkeep o k r hp hn)) (sdcellsok o k r hch)))))
(puts "cellsok: ok")
(putc 10)
