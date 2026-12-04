; test/uubox.l -- boxset (src/love/boot/prel.l) as uu terms, laid as love by uu2l: which names
; of one `:` get a cell. a name is a nat, 0 is `_`; a row is [name lambda? reads], a read
; [name under-a-lambda?]. lists and bools are test/uu.l's. test/host/uubox.l holds the laid
; boxset to prel.l's on random lets

; --- a closure under reads: lgrow walks from x through nb, each name once; fuel more than the
; names of U not yet seen is enough, and then the set is closed under nb but for `_` (0) ---
(test
 (defn lgrow (pi nb (pi x nat (list nat)) k nat s (list nat) x nat (list nat))
   (lam nb k (nat_rect (lam q (pi s (list nat) x nat (list nat)))
     (lam s x s)
     (lam j ad (lam s x (bool_rect (lam q (list nat)) s (lfoldl nat (list nat) ad (lcons nat x s) (nb x))
       (orb (nateqb x 0) (lmem x s)))))
     k)))
 (defn lsub (pi a (list nat) b (list nat) UU)
   (lam a b (pi z nat h (paths bool (lmem z a) true) (paths bool (lmem z b) true))))
 (defn lsubnz (pi a (list nat) b (list nat) UU)
   (lam a b (pi z nat h (paths bool (lmem z a) true) hz (paths bool (nateqb z 0) false) (paths bool (lmem z b) true))))
 ; the names of U not in s
 (defn lunseen (pi U (list nat) s (list nat) nat)
   (lam U s (llen nat (lfilter nat (lam y (negb (lmem y s))) U))))
 ; what s gained over s0 is closed
 (defn lgrel (pi nb (pi x nat (list nat)) s0 (list nat) s (list nat) UU)
   (lam nb s0 s (pi y nat hy (paths bool (lmem y s) true) hn (paths bool (lmem y s0) false)
                  hz (paths bool (nateqb y 0) false) (lsubnz (nb y) s))))
 (defn lgres (pi nb (pi x nat (list nat)) s0 (list nat) s (list nat) x nat UU)
   (lam nb s0 s x (total2 a (lsub s0 s) (total2 b (paths bool (orb (nateqb x 0) (lmem x s)) true) (lgrel nb s0 s)))))
 (defn lgfres (pi nb (pi x nat (list nat)) L (list nat) s0 (list nat) s (list nat) UU)
   (lam nb L s0 s (total2 a (lsub s0 s) (total2 b (lsubnz L s) (lgrel nb s0 s))))))

; --- the order and the bools lgrow's proof needs ---
(test
 (elq natgtbsucc (pi n nat m nat g (paths bool (natgtb n m) true) (paths bool (natgtb (succ n) m) true))
   (lam n m g (istransnatgth (succ n) n m (natgthsnn n) g)))
 ; j + 1 > a > b, so j > b
 (elq natgtbsq (pi j nat a nat b nat g (paths bool (natgtb (succ j) a) true) h (paths bool (natgtb a b) true)
       (paths bool (natgtb j b) true))
   (lam j (nind j
     (lam a (nind a (lam b g h (absurd (nopathsfalsetotrue h))) (lam a2 ih2 (lam b g h (absurd (nopathsfalsetotrue g))))))
     (lam j2 ih (lam a (nind a (lam b g h (absurd (nopathsfalsetotrue h)))
       (lam a2 ih2 (lam b (nind b (lam g h rfl) (lam b2 ih3 (lam g h (ih a2 b2 g h))))))))))))
 ; j > a >= b, so j > b
 (elq natgtble (pi j nat a nat b nat g (paths bool (natgtb j a) true) h (paths bool (natgtb (succ a) b) true)
       (paths bool (natgtb j b) true))
   (lam j (nind j
     (lam a b g h (absurd (nopathsfalsetotrue g)))
     (lam j2 ih (lam a (nind a
       (lam b (nind b (lam g h rfl) (lam b2 ih3 (lam g h (absurd (nopathsfalsetotrue h))))))
       (lam a2 ih2 (lam b (nind b (lam g h rfl) (lam b2 ih3 (lam g h (ih a2 b2 g h))))))))))))
 (elq orbtrue2 (pi b bool c bool h (paths bool c true) (paths bool (orb b c) true))
   (lam b c (ifb b (lam e h rfl) (lam e h h))))
 (elq orbfalse1 (pi a bool b bool ha (paths bool a false) h (paths bool (orb a b) true) (paths bool b true))
   (lam a b (ifb a (lam e ha h (absurd (nopathstruetofalse ha))) (lam e ha h h))))
 (elq orbfalse2 (pi a bool b bool ha (paths bool a false) hb (paths bool b false) (paths bool (orb a b) false))
   (lam a b (ifb a (lam e ha hb (absurd (nopathstruetofalse ha))) (lam e ha hb hb)))))

; --- filtering by a weaker test keeps no more, and one fewer when it drops a member ---
(test
 (elq lfiltlen (pi p (pi a nat bool) q (pi a nat bool) H (pi y nat h (paths bool (q y) true) (paths bool (p y) true))
       l (list nat) (paths bool (natgtb (succ (llen nat (lfilter nat p l))) (llen nat (lfilter nat q l))) true))
   (lam p q H l (ind l rfl (lam x t ih
     (ifb (q x)
       (lam eq (ifb (p x) (lam ep ih) (lam ep (absurd (nopathstruetofalse (trans (sym (H x eq)) ep))))))
       (lam eq (ifb (p x) (lam ep (natgtbsucc (succ (llen nat (lfilter nat p t))) (llen nat (lfilter nat q t)) ih)) (lam ep ih))))))))
 (elq lfiltlt (pi p (pi a nat bool) q (pi a nat bool) H (pi y nat h (paths bool (q y) true) (paths bool (p y) true))
       v nat hp (paths bool (p v) true) hq (paths bool (q v) false) l (list nat) hm (paths bool (lmem v l) true)
       (paths bool (natgtb (llen nat (lfilter nat p l)) (llen nat (lfilter nat q l))) true))
   (lam p q H v hp hq l (ind l (lam hm (absurd (nopathsfalsetotrue hm))) (lam x t ih
     (ifb (nateqb v x)
       (lam e hm (let px (the (paths bool (p x) true) (rw (nateqbtopaths v x e) hp))
                 (let qx (the (paths bool (q x) false) (rw (nateqbtopaths v x e) hq))
         (ifb (p x)
           (lam ep (ifb (q x) (lam eq (absurd (nopathstruetofalse (trans (sym eq) qx)))) (lam eq (lfiltlen p q H t))))
           (lam ep (absurd (nopathstruetofalse (trans (sym px) ep))))))))
       (lam e hm (let ihv (ih hm)
         (ifb (q x)
           (lam eq (ifb (p x) (lam ep ihv) (lam ep (absurd (nopathstruetofalse (trans (sym (H x eq)) ep))))))
           (lam eq (ifb (p x) (lam ep (natgtbsucc (llen nat (lfilter nat p t)) (llen nat (lfilter nat q t)) ihv)) (lam ep ihv)))))))))))
 (elq lunseenle (pi U (list nat) s (list nat) s2 (list nat) hs (lsub s s2)
       (paths bool (natgtb (succ (lunseen U s)) (lunseen U s2)) true))
   (lam U s s2 hs (lfiltlen (lam y (negb (lmem y s))) (lam y (negb (lmem y s2)))
     (lam y (ifb (lmem y s2) (lam e2 h (absurd (nopathsfalsetotrue h)))
       (lam e2 h (ifb (lmem y s) (lam e1 (absurd (nopathstruetofalse (trans (sym (hs y e1)) e2)))) (lam e1 rfl)))))
     U)))
 (elq lunseenlt (pi U (list nat) s (list nat) x nat hu (paths bool (lmem x U) true) hx (paths bool (lmem x s) false)
       (paths bool (natgtb (lunseen U s) (lunseen U (lcons nat x s))) true))
   (lam U s x hu hx (lfiltlt (lam y (negb (lmem y s))) (lam y (negb (lmem y (lcons nat x s))))
     (lam y (ifb (lmem y s)
       (lam e (ifb (nateqb y x) (lam e2 h (absurd (nopathsfalsetotrue h))) (lam e2 h (absurd (nopathsfalsetotrue h)))))
       (lam e h rfl)))
     x (cong (lam w (negb w)) hx) (cong (lam w (negb (orb w (lmem x s)))) (nateqbrefl x)) U hu))))

; --- lgrow, fuel enough: it keeps s, takes x, and what it adds is closed ---
(test
 (elq lgfold (pi nb (pi x nat (list nat)) U (list nat) j nat g (pi s (list nat) x nat (list nat))
       G (pi s (list nat) x nat hk (paths bool (natgtb j (lunseen U s)) true) (lgres nb s (g s x) x))
       L (list nat) s0 (list nat) hk (paths bool (natgtb j (lunseen U s0)) true)
       (lgfres nb L s0 (lfoldl nat (list nat) g s0 L)))
   (lam nb U j g G L (ind L
     (lam s0 hk (tpair (lam z h h) (tpair (lam z h hz (absurd (nopathsfalsetotrue h)))
       (lam y hy hn hz (absurd (nopathstruetofalse (trans (sym hy) hn)))))))
     (lam x t ih (lam s0 hk
       (let r (G s0 x hk)
       (let q (ih (g s0 x) (natgtble j (lunseen U s0) (lunseen U (g s0 x)) hk (lunseenle U s0 (g s0 x) (pr1 r))))
       (tpair (lam z h ((pr1 q) z ((pr1 r) z h)))
       (tpair (lam z (ifb (nateqb z x)
                (lam e h hz (let hzx (the (paths bool (nateqb x 0) false) (rw (nateqbtopaths z x e) hz))
                  (nateqbat (lam w (paths bool (lmem w (lfoldl nat (list nat) g (g s0 x) t)) true)) z x e
                    ((pr1 q) x (orbfalse1 (nateqb x 0) (lmem x (g s0 x)) hzx (pr1 (pr2 r)))))))
                (lam e h hz ((pr1 (pr2 q)) z h hz))))
         (lam y hy hn hz (ifb (lmem y (g s0 x))
           (lam e1 (lam z h2 hz2 ((pr1 q) z ((pr2 (pr2 r)) y e1 hn hz z h2 hz2))))
           (lam e1 ((pr2 (pr2 q)) y hy e1 hz)))))))))))))
 (elq lgrowok (pi nb (pi x nat (list nat)) U (list nat)
       hU (pi x nat h (paths bool (lmem x U) false) (paths (list nat) (nb x) (lnil nat)))
       k nat s (list nat) x nat hk (paths bool (natgtb k (lunseen U s)) true) (lgres nb s (lgrow nb k s x) x))
   (lam nb U hU k (nind k
     (lam s x hk (absurd (nopathsfalsetotrue hk)))
     (lam j ih (lam s x hk
       (ifb (orb (nateqb x 0) (lmem x s))
         (lam e (tpair (lam z h h) (tpair e (lam y hy hn hz (absurd (nopathstruetofalse (trans (sym hy) hn)))))))
         (lam e (let hx0 (orbfalsel _ _ e) (let hxs (orbfalser _ _ e)
           (ifb (lmem x U)
             (lam eu (let q (lgfold nb U j (lgrow nb j) ih (nb x) (lcons nat x s)
                              (natgtbsq j (lunseen U s) (lunseen U (lcons nat x s)) hk (lunseenlt U s x eu hxs)))
               (tpair (lam z h ((pr1 q) z (orbtrue2 (nateqb z x) (lmem z s) h)))
               (tpair (orbtrue2 (nateqb x 0) _ ((pr1 q) x (orbtl (nateqb x x) (lmem x s) (nateqbrefl x))))
                 (lam y (ifb (nateqb y x)
                   (lam ey hy hn hz (nateqbat (lam w (lsubnz (nb w) (lfoldl nat (list nat) (lgrow nb j) (lcons nat x s) (nb x)))) y x ey
                     (pr1 (pr2 q))))
                   (lam ey hy hn hz ((pr2 (pr2 q)) y hy (orbfalse2 (nateqb y x) (lmem y s) ey hn) hz))))))))
             (lam eu (rw (sym (hU x eu))
               (the (lgres nb s (lcons nat x s) x)
                 (tpair (lam z h (orbtrue2 (nateqb z x) (lmem z s) h))
                 (tpair (orbtrue2 (nateqb x 0) _ (orbtl (nateqb x x) (lmem x s) (nateqbrefl x)))
                   (lam y (ifb (nateqb y x)
                     (lam ey hy hn hz (nateqbat (lam w (lsubnz (nb w) (lcons nat x s))) y x ey
                       (rw (sym (hU x eu)) (the (lsubnz (lnil nat) (lcons nat x s)) (lam z h2 hz2 (absurd (nopathsfalsetotrue h2)))))))
                     (lam ey hy hn hz (absurd (nopathstruetofalse (trans (sym hy) hn))))))))))))))))))))))

; --- boxset ---
(test
 (defn bxrd UU (total2 n nat bool))
 (defn bxrow UU (total2 n nat (total2 lm bool (list bxrd))))
 (defn bxrows UU (list bxrow))
 (defn bxname (pi r bxrow nat) (lam r (pr1 r)))
 (defn bxlam (pi r bxrow bool) (lam r (pr1 (pr2 r))))
 (defn bxreads (pi r bxrow (list bxrd)) (lam r (pr2 (pr2 r))))
 (defn bxrnames (pi r bxrow (list nat)) (lam r (lmap bxrd nat (lam d (pr1 d)) (bxreads r))))
 ; a name's first row says whether it is a lambda
 (defn bxlamq (pi rs bxrows v nat bool)
   (lam rs v (list_rect bxrow (lam q bool) false
     (lam r t ih (bool_rect (lam q bool) (bxlam r) ih (nateqb v (bxname r)))) rs)))
 ; every name a name's rows read, all its rows together
 (defn bxanyname (pi rs bxrows m nat (list nat))
   (lam rs m (lfoldl bxrow (list nat)
     (lam a r (bool_rect (lam q (list nat)) (lcat nat a (bxrnames r)) a (nateqb m (bxname r))))
     (lnil nat) rs)))
 ; the 1-based first row whose reads hold v by ok, 0 when none
 (defn bxfirst (pi rs bxrows ok (pi r bxrow d bxrd bool) v nat nat)
   (lam rs ok v (list_rect bxrow (lam q (pi i nat nat)) (lam i 0)
     (lam r t ih (lam i (bool_rect (lam q nat) i (ih (succ i))
       (lany bxrd (lam d (andb (nateqb v (pr1 d)) (ok r d))) (bxreads r)))))
     rs 1)))
 ; a read before v's row runs: any read for a value; for a lambda, one under no \ or in a value
 (defn bxnear (pi rs bxrows nm (list nat) v nat bool)
   (lam rs nm v (let m (bool_rect (lam q nat)
                     (bxfirst rs (lam r d (orb (negb (pr2 d)) (negb (bxlam r)))) v)
                     (bxfirst rs (lam r d true) v) (bxlamq rs v))
     (andb (negb (nateqb m 0)) (negb (natgtb m (lpos v nm)))))))
 ; closing under reads adds each name once, so one more than the rows is fuel enough
 (defn bxadd (pi rs bxrows k nat s (list nat) x nat (list nat)) (lam rs k (lgrow (bxanyname rs) k)))
 ; reach: a name an earlier row's closure captures, so its slot is wanted at construction
 (defn bxreach (pi rs bxrows nm (list nat) (list nat))
   (lam rs nm (let ad (bxadd rs (succ (lfoldl bxrow nat (lam a r (succ a)) 0 rs)))
     (list_rect bxrow (lam q (pi s (list nat) i nat (list nat))) (lam s i (lnil nat))
       (lam r t ih (lam s i
         (let rest (ih (lfoldl nat (list nat) ad s (bxrnames r)) (succ i))
         (bool_rect (lam q (list nat)) (lcons nat (bxname r) rest) rest
           (andb (nateqb (lpos (bxname r) nm) i) (lmem (bxname r) s))))))
       rs (lnil nat) 1))))
 ; the names in first-row order, each once, without `_`
 (defn bxuniq (pi a (list nat) v nat (list nat))
   (lam a v (bool_rect (lam q (list nat)) a (lcons nat v a) (orb (nateqb v 0) (lmem v a)))))
 (defn bxnz (pi v nat bool) (lam v (negb (nateqb v 0))))
 (defn bxnames (pi rs bxrows (list nat)) (lam rs (lmap bxrow nat bxname rs)))
 ; a name boxes when bound twice, or a value read near or reached; a lambda bound once holds
 ; it from the start
 (defn bxbox (pi rs bxrows v nat bool)
   (lam rs v (orb (negb (natgtb 2 (lcount v (bxnames rs))))
               (andb (negb (bxlamq rs v)) (orb (bxnear rs (bxnames rs) v) (lmem v (bxreach rs (bxnames rs))))))))
 (defn bxset (pi rs bxrows (list nat))
   (lam rs (lfilter nat (bxbox rs) (lreverse nat (lfoldl nat (list nat) bxuniq (lnil nat) (bxnames rs))))))
 ; the same set with the names and the reached set made once, not per name: what is laid
 (defn bxboxq (pi rs bxrows nm (list nat) rc (list nat) v nat bool)
   (lam rs nm rc v (orb (negb (natgtb 2 (lcount v nm)))
               (andb (negb (bxlamq rs v)) (orb (bxnear rs nm v) (lmem v rc))))))
 (defn bxsetq (pi rs bxrows (list nat))
   (lam rs (let nm (bxnames rs) (let rc (bxreach rs nm)
     (lfilter nat (bxboxq rs nm rc) (lreverse nat (lfoldl nat (list nat) bxuniq (lnil nat) nm)))))))
 (elq bxsetqeq (pi rs bxrows (paths (list nat) (bxsetq rs) (bxset rs))) (lam rs rfl))
 ; hoist: a name bound once to a lambda that a value row at or before it reaches, its row moved
 ; to the top, order kept
 (defn bxhoistq (pi rs bxrows (list nat))
   (lam rs (let ad (bxadd rs (succ (lfoldl bxrow nat (lam a r (succ a)) 0 rs)))
     (list_rect bxrow (lam q (pi s (list nat) (list nat))) (lam s (lnil nat))
       (lam r t ih (lam s
         (let rest (ih (bool_rect (lam q (list nat)) s (lfoldl nat (list nat) ad s (bxrnames r)) (bxlam r)))
         (bool_rect (lam q (list nat)) (lcons nat (bxname r) rest) rest
           (andb (bxlam r) (andb (nateqb (lcount (bxname r) (bxnames rs)) 1) (lmem (bxname r) s)))))))
       rs (lnil nat)))))
 ; the same with the names made once: what is laid
 (defn bxhoistqq (pi rs bxrows (list nat))
   (lam rs (let nm (bxnames rs) (let ad (bxadd rs (succ (lfoldl bxrow nat (lam a r (succ a)) 0 rs)))
     (list_rect bxrow (lam q (pi s (list nat) (list nat))) (lam s (lnil nat))
       (lam r t ih (lam s
         (let rest (ih (bool_rect (lam q (list nat)) s (lfoldl nat (list nat) ad s (bxrnames r)) (bxlam r)))
         (bool_rect (lam q (list nat)) (lcons nat (bxname r) rest) rest
           (andb (bxlam r) (andb (nateqb (lcount (bxname r) nm) 1) (lmem (bxname r) s)))))))
       rs (lnil nat))))))
 (elq bxhoistqqeq (pi rs bxrows (paths (list nat) (bxhoistqq rs) (bxhoistq rs))) (lam rs rfl))
 ; --- the reads by name made once: lkcat is a list fold here and one table when laid ---
 (defn lkcat (pi A UU l (list (total2 n nat (list A))) k nat (list A))
   (lam A l k (lfoldl (total2 n nat (list A)) (list A)
     (lam a p (bool_rect (lam q (list A)) (lcat A a (pr2 p)) a (nateqb k (pr1 p)))) (lnil A) l)))
 (elq lfoldlmap (pi A UU B UU C UU f (pi c C b B C) g (pi a A B) l (list A) z C
       (paths C (lfoldl B C f z (lmap A B g l)) (lfoldl A C (lam c a (f c (g a))) z l)))
   (lam A B C f g l (ind l (lam z rfl) (lam x t ih (lam z (ih (f z (g x))))))))
 (elq lfoldlext (pi A UU B UU f (pi b B a A B) g (pi b B a A B) H (pi b B a A (paths B (f b a) (g b a)))
       l (list A) z B (paths B (lfoldl A B f z l) (lfoldl A B g z l)))
   (lam A B f g H l (ind l (lam z rfl)
     (lam x t ih (lam z (trans (ih (f z x)) (cong (lam w (lfoldl A B g w t)) (H z x))))))))
 (elq lgrowext (pi nb1 (pi x nat (list nat)) nb2 (pi x nat (list nat)) H (pi x nat (paths (list nat) (nb1 x) (nb2 x)))
       k nat s (list nat) x nat (paths (list nat) (lgrow nb1 k s x) (lgrow nb2 k s x)))
   (lam nb1 nb2 H k (nind k (lam s x rfl)
     (lam j ih (lam s x
       (cong (lam w (bool_rect (lam q (list nat)) s w (orb (nateqb x 0) (lmem x s))))
         (trans (lfoldlext nat (list nat) (lgrow nb1 j) (lgrow nb2 j) ih (nb1 x) (lcons nat x s))
                (cong (lam w (lfoldl nat (list nat) (lgrow nb2 j) (lcons nat x s) w)) (H x)))))))))
 (defn bxrdmap (pi rs bxrows (list (total2 n nat (list nat))))
   (lam rs (lmap bxrow (total2 n nat (list nat)) (lam r (tpair (bxname r) (bxrnames r))) rs)))
 (defn bxanynameq (pi rs bxrows k nat (list nat)) (lam rs (lkcat nat (bxrdmap rs))))
 (elq bxanynameqeq (pi rs bxrows m nat (paths (list nat) (bxanynameq rs m) (bxanyname rs m)))
   (lam rs m (lfoldlmap bxrow (total2 n nat (list nat)) (list nat)
     (lam a p (bool_rect (lam q (list nat)) (lcat nat a (pr2 p)) a (nateqb m (pr1 p))))
     (lam r (tpair (bxname r) (bxrnames r))) rs (lnil nat))))
 (defn bxaddq (pi rs bxrows k nat s (list nat) x nat (list nat)) (lam rs k (lgrow (bxanynameq rs) k)))
 (elq bxaddqeq (pi rs bxrows k nat s (list nat) x nat (paths (list nat) (bxaddq rs k s x) (bxadd rs k s x)))
   (lam rs (lgrowext (bxanynameq rs) (bxanyname rs) (bxanynameqeq rs))))
 ; reach and hoist over their adder, which a pointwise equal one may replace
 (defn bxreachgo (pi ad (pi s (list nat) x nat (list nat)) nm (list nat) rs bxrows s (list nat) i nat (list nat))
   (lam ad nm rs (list_rect bxrow (lam q (pi s (list nat) i nat (list nat))) (lam s i (lnil nat))
     (lam r t ih (lam s i
       (let rest (ih (lfoldl nat (list nat) ad s (bxrnames r)) (succ i))
       (bool_rect (lam q (list nat)) (lcons nat (bxname r) rest) rest
         (andb (nateqb (lpos (bxname r) nm) i) (lmem (bxname r) s))))))
     rs)))
 (elq bxreachgoext (pi a1 (pi s (list nat) x nat (list nat)) a2 (pi s (list nat) x nat (list nat))
       H (pi s (list nat) x nat (paths (list nat) (a1 s x) (a2 s x))) nm (list nat) rs bxrows s (list nat) i nat
       (paths (list nat) (bxreachgo a1 nm rs s i) (bxreachgo a2 nm rs s i)))
   (lam a1 a2 H nm rs (ind rs (lam s i rfl)
     (lam r t ih (lam s i
       (cong (lam w (bool_rect (lam q (list nat)) (lcons nat (bxname r) w) w
                      (andb (nateqb (lpos (bxname r) nm) i) (lmem (bxname r) s))))
         (trans (ih (lfoldl nat (list nat) a1 s (bxrnames r)) (succ i))
                (cong (lam w (bxreachgo a2 nm t w (succ i)))
                      (lfoldlext nat (list nat) a1 a2 H (bxrnames r) s)))))))))
 (defn bxhoistgo (pi ad (pi s (list nat) x nat (list nat)) nm (list nat) rs bxrows s (list nat) (list nat))
   (lam ad nm rs (list_rect bxrow (lam q (pi s (list nat) (list nat))) (lam s (lnil nat))
     (lam r t ih (lam s
       (let rest (ih (bool_rect (lam q (list nat)) s (lfoldl nat (list nat) ad s (bxrnames r)) (bxlam r)))
       (bool_rect (lam q (list nat)) (lcons nat (bxname r) rest) rest
         (andb (bxlam r) (andb (nateqb (lcount (bxname r) nm) 1) (lmem (bxname r) s)))))))
     rs)))
 (elq bxhoistgoext (pi a1 (pi s (list nat) x nat (list nat)) a2 (pi s (list nat) x nat (list nat))
       H (pi s (list nat) x nat (paths (list nat) (a1 s x) (a2 s x))) nm (list nat) rs bxrows s (list nat)
       (paths (list nat) (bxhoistgo a1 nm rs s) (bxhoistgo a2 nm rs s)))
   (lam a1 a2 H nm rs (ind rs (lam s rfl)
     (lam r t ih (lam s
       (cong (lam w (bool_rect (lam q (list nat)) (lcons nat (bxname r) w) w
                      (andb (bxlam r) (andb (nateqb (lcount (bxname r) nm) 1) (lmem (bxname r) s)))))
         (trans (ih (bool_rect (lam q (list nat)) s (lfoldl nat (list nat) a1 s (bxrnames r)) (bxlam r)))
                (cong (lam w (bxhoistgo a2 nm t w))
                      (the (paths (list nat)
                             (bool_rect (lam q (list nat)) s (lfoldl nat (list nat) a1 s (bxrnames r)) (bxlam r))
                             (bool_rect (lam q (list nat)) s (lfoldl nat (list nat) a2 s (bxrnames r)) (bxlam r)))
                        (cong (lam w (bool_rect (lam q (list nat)) s w (bxlam r)))
                              (lfoldlext nat (list nat) a1 a2 H (bxrnames r) s)))))))))))
 ; what is laid: the spec's sets, the reads by name made once
 (defn bxlen (pi rs bxrows nat) (lam rs (succ (lfoldl bxrow nat (lam a r (succ a)) 0 rs))))
 (defn bxsetl (pi rs bxrows (list nat))
   (lam rs (let nm (bxnames rs) (let rc (bxreachgo (bxaddq rs (bxlen rs)) nm rs (lnil nat) 1)
     (lfilter nat (bxboxq rs nm rc) (lreverse nat (lfoldl nat (list nat) bxuniq (lnil nat) nm)))))))
 (elq bxsetleq (pi rs bxrows (paths (list nat) (bxsetl rs) (bxset rs)))
   (lam rs (trans (cong (lam w (lfilter nat (bxboxq rs (bxnames rs) w)
                                  (lreverse nat (lfoldl nat (list nat) bxuniq (lnil nat) (bxnames rs)))))
                        (bxreachgoext (bxaddq rs (bxlen rs)) (bxadd rs (bxlen rs)) (bxaddqeq rs (bxlen rs))
                          (bxnames rs) rs (lnil nat) 1))
                  (bxsetqeq rs))))
 (defn bxhoistl (pi rs bxrows (list nat))
   (lam rs (bxhoistgo (bxaddq rs (bxlen rs)) (bxnames rs) rs (lnil nat))))
 (elq bxhoistleq (pi rs bxrows (paths (list nat) (bxhoistl rs) (bxhoistq rs)))
   (lam rs (bxhoistgoext (bxaddq rs (bxlen rs)) (bxadd rs (bxlen rs)) (bxaddqeq rs (bxlen rs))
             (bxnames rs) rs (lnil nat))))
 ; --- the per-name questions made once: each lk- is a list question here and one table when laid ---
 (defn lkfst (pi A UU d A l (list (total2 n nat A)) k nat A)
   (lam A d l k (list_rect (total2 n nat A) (lam q A) d
     (lam p t ih (bool_rect (lam q A) (pr2 p) ih (nateqb k (pr1 p)))) l)))
 (defn lkcnt (pi l (list nat) k nat nat) (lam l k (lcount k l)))
 (defn lkpos (pi l (list nat) k nat nat) (lam l k (lpos k l)))
 (defn lkmem (pi l (list nat) k nat bool) (lam l k (lmem k l)))
 ; a lookup in a then b is a's with b's answer for its default
 (elq lkfstcat (pi A UU d A a (list (total2 n nat A)) b (list (total2 n nat A)) k nat
       (paths A (lkfst A d (lcat (total2 n nat A) a b) k) (lkfst A (lkfst A d b k) a k)))
   (lam A d a b k (ind a rfl (lam p t ih (cong (lam w (bool_rect (lam q A) (pr2 p) w (nateqb k (pr1 p)))) ih)))))
 ; one row's reads that pass, keyed to the row's number
 (defn bxrowq (pi ok (pi r bxrow d bxrd bool) r bxrow i nat (list (total2 n nat nat)))
   (lam ok r i (lmap bxrd (total2 n nat nat) (lam d (tpair (pr1 d) i)) (lfilter bxrd (ok r) (bxreads r)))))
 (elq lkfstrowl (pi okr (pi e bxrd bool) i nat d nat v nat ds (list bxrd)
       (paths nat (lkfst nat d (lmap bxrd (total2 n nat nat) (lam e (tpair (pr1 e) i)) (lfilter bxrd okr ds)) v)
                  (bool_rect (lam q nat) i d (lany bxrd (lam y (andb (nateqb v (pr1 y)) (okr y))) ds))))
   (lam okr i d v ds (ind ds rfl
     (lam e t ih (ifb (okr e)
       (lam h (ifb (nateqb v (pr1 e)) (lam h2 rfl) (lam h2 ih)))
       (lam h (ifb (nateqb v (pr1 e)) (lam h2 ih) (lam h2 ih))))))))
 (defn bxfqgo (pi ok (pi r bxrow d bxrd bool) rs bxrows i nat (list (total2 n nat nat)))
   (lam ok rs (list_rect bxrow (lam q (pi i nat (list (total2 n nat nat)))) (lam i (lnil (total2 n nat nat)))
     (lam r t ih (lam i (lcat (total2 n nat nat) (bxrowq ok r i) (ih (succ i))))) rs)))
 (defn bxfirstgo (pi ok (pi r bxrow d bxrd bool) v nat rs bxrows i nat nat)
   (lam ok v rs (list_rect bxrow (lam q (pi i nat nat)) (lam i 0)
     (lam r t ih (lam i (bool_rect (lam q nat) i (ih (succ i))
       (lany bxrd (lam d (andb (nateqb v (pr1 d)) (ok r d))) (bxreads r))))) rs)))
 (elq bxfirstgoeq (pi ok (pi r bxrow d bxrd bool) v nat rs bxrows i nat
       (paths nat (lkfst nat 0 (bxfqgo ok rs i) v) (bxfirstgo ok v rs i)))
   (lam ok v rs (ind rs (lam i rfl)
     (lam r t ih (lam i
       (trans (lkfstcat nat 0 (bxrowq ok r i) (bxfqgo ok t (succ i)) v)
       (trans (lkfstrowl (ok r) i (lkfst nat 0 (bxfqgo ok t (succ i)) v) v (bxreads r))
              (cong (lam w (bool_rect (lam q nat) i w (lany bxrd (lam y (andb (nateqb v (pr1 y)) (ok r y))) (bxreads r))))
                    (ih (succ i))))))))))
 (defn bxlammap (pi rs bxrows (list (total2 n nat bool)))
   (lam rs (lmap bxrow (total2 n nat bool) (lam r (tpair (bxname r) (bxlam r))) rs)))
 (elq bxlamqeq (pi rs bxrows v nat (paths bool (lkfst bool false (bxlammap rs) v) (bxlamq rs v)))
   (lam rs v (ind rs rfl (lam r t ih (cong (lam w (bool_rect (lam q bool) (bxlam r) w (nateqb v (bxname r)))) ih)))))
 (elq lfilterext (pi A UU p (pi a A bool) q (pi a A bool) H (pi a A (paths bool (p a) (q a))) l (list A)
       (paths (list A) (lfilter A p l) (lfilter A q l)))
   (lam A p q H l (ind l rfl (lam x t ih
     (trans (cong (lam w (lif (list A) w (lcons A x (lfilter A p t)) (lfilter A p t))) (H x))
            (cong (lam w (lif (list A) (q x) (lcons A x w) w)) ih))))))
 (defn bxokl (pi r bxrow d bxrd bool) (lam r d (orb (negb (pr2 d)) (negb (bxlam r)))))
 (defn bxokt (pi r bxrow d bxrd bool) (lam r d true))
 ; the box question over the tables
 (defn bxboxg (pi cn (pi k nat nat) ps (pi k nat nat) mr (pi k nat bool) v nat a bool b nat c nat bool)
   (lam cn ps mr v a b c (orb (negb (natgtb 2 (cn v)))
     (andb (negb a) (orb (let m (bool_rect (lam q nat) b c a) (andb (negb (nateqb m 0)) (negb (natgtb m (ps v)))))
                         (mr v))))))
 (elq bxboxgeq (pi rs bxrows nm (list nat) rc (list nat) v nat
       (paths bool (bxboxg (lkcnt nm) (lkpos nm) (lkmem rc) v (lkfst bool false (bxlammap rs) v)
                     (lkfst nat 0 (bxfqgo bxokl rs 1) v) (lkfst nat 0 (bxfqgo bxokt rs 1) v))
                   (bxboxq rs nm rc v)))
   (lam rs nm rc v
     (trans (cong (lam a (bxboxg (lkcnt nm) (lkpos nm) (lkmem rc) v a
                           (lkfst nat 0 (bxfqgo bxokl rs 1) v) (lkfst nat 0 (bxfqgo bxokt rs 1) v)))
                  (bxlamqeq rs v))
     (trans (cong (lam b (bxboxg (lkcnt nm) (lkpos nm) (lkmem rc) v (bxlamq rs v) b (lkfst nat 0 (bxfqgo bxokt rs 1) v)))
                  (bxfirstgoeq bxokl v rs 1))
            (cong (lam c (bxboxg (lkcnt nm) (lkpos nm) (lkmem rc) v (bxlamq rs v) (bxfirst rs bxokl v) c))
                  (bxfirstgoeq bxokt v rs 1))))))
 (defn bxsetm (pi rs bxrows (list nat))
   (lam rs (let nm (bxnames rs) (let rc (bxreachgo (bxaddq rs (bxlen rs)) nm rs (lnil nat) 1)
     (let fl (lkfst bool false (bxlammap rs)) (let fa (lkfst nat 0 (bxfqgo bxokl rs 1)) (let fb (lkfst nat 0 (bxfqgo bxokt rs 1))
     (let cn (lkcnt nm) (let ps (lkpos nm) (let mr (lkmem rc)
     (lfilter nat (lam v (bxboxg cn ps mr v (fl v) (fa v) (fb v)))
       (lreverse nat (lfoldl nat (list nat) bxuniq (lnil nat) nm)))))))))))))
 (elq bxsetmeq (pi rs bxrows (paths (list nat) (bxsetm rs) (bxset rs)))
   (lam rs (trans (lfilterext nat _ (bxboxq rs (bxnames rs) (bxreachgo (bxaddq rs (bxlen rs)) (bxnames rs) rs (lnil nat) 1))
                     (bxboxgeq rs (bxnames rs) (bxreachgo (bxaddq rs (bxlen rs)) (bxnames rs) rs (lnil nat) 1))
                     (lreverse nat (lfoldl nat (list nat) bxuniq (lnil nat) (bxnames rs))))
                  (bxsetleq rs))))
 (defn bxreachgo2 (pi ad (pi s (list nat) x nat (list nat)) ps (pi k nat nat) rs bxrows s (list nat) i nat (list nat))
   (lam ad ps rs (list_rect bxrow (lam q (pi s (list nat) i nat (list nat))) (lam s i (lnil nat))
     (lam r t ih (lam s i
       (let rest (ih (lfoldl nat (list nat) ad s (bxrnames r)) (succ i))
       (bool_rect (lam q (list nat)) (lcons nat (bxname r) rest) rest
         (andb (nateqb (ps (bxname r)) i) (lmem (bxname r) s))))))
     rs)))
 (defn bxsetn (pi rs bxrows (list nat))
   (lam rs (let nm (bxnames rs) (let ps (lkpos nm) (let rc (bxreachgo2 (bxaddq rs (bxlen rs)) ps rs (lnil nat) 1)
     (let fl (lkfst bool false (bxlammap rs)) (let fa (lkfst nat 0 (bxfqgo bxokl rs 1)) (let fb (lkfst nat 0 (bxfqgo bxokt rs 1))
     (let cn (lkcnt nm) (let mr (lkmem rc)
     (lfilter nat (lam v (bxboxg cn ps mr v (fl v) (fa v) (fb v)))
       (lreverse nat (lfoldl nat (list nat) bxuniq (lnil nat) nm)))))))))))))
 (elq bxsetneq (pi rs bxrows (paths (list nat) (bxsetn rs) (bxset rs)))
   (lam rs (trans (the (paths (list nat) (bxsetn rs) (bxsetm rs)) rfl) (bxsetmeq rs))))
 (defn bxhoistgo2 (pi ad (pi s (list nat) x nat (list nat)) cn (pi k nat nat) rs bxrows s (list nat) (list nat))
   (lam ad cn rs (list_rect bxrow (lam q (pi s (list nat) (list nat))) (lam s (lnil nat))
     (lam r t ih (lam s
       (let rest (ih (bool_rect (lam q (list nat)) s (lfoldl nat (list nat) ad s (bxrnames r)) (bxlam r)))
       (bool_rect (lam q (list nat)) (lcons nat (bxname r) rest) rest
         (andb (bxlam r) (andb (nateqb (cn (bxname r)) 1) (lmem (bxname r) s)))))))
     rs)))
 (defn bxhoistm (pi rs bxrows (list nat))
   (lam rs (bxhoistgo2 (bxaddq rs (bxlen rs)) (lkcnt (bxnames rs)) rs (lnil nat))))
 (elq bxhoistmeq (pi rs bxrows (paths (list nat) (bxhoistm rs) (bxhoistq rs)))
   (lam rs (trans (the (paths (list nat) (bxhoistm rs) (bxhoistl rs)) rfl) (bxhoistleq rs))))
 (defn bxhoist (pi rs bxrows bxrows)
   (lam rs (let hs (bxhoistq rs)
     (lcat bxrow (lfilter bxrow (lam r (lmem (bxname r) hs)) rs) (lfilter bxrow (lam r (negb (lmem (bxname r) hs))) rs)))))
 ; a set as one nat, base 8, so the kernel and the laid code compare as numbers
 (defn bxcode (pi l (list nat) nat)
   (lam l (lfoldl nat nat (lam a x (add (nat_rect (lam q nat) 0 (lam k r (add r a)) 8) x)) 0 l))))

; --- what boxset decides: a bound name other than `_` boxes exactly when bound twice, read
; near, or a reached value, and each once ---
(test
 (elq bxuniqmem (pi v nat l (list nat) a (list nat)
       (paths bool (lmem v (lfoldl nat (list nat) bxuniq a l)) (orb (lmem v a) (lmem v (lfilter nat bxnz l)))))
   (lam v l (ind l (lam a (sym (orbfalse (lmem v a)))) (lam x t ih (lam a
     (ifb (nateqb x 0)
       (lam e0 (ih a))
       (lam e0 (ifb (lmem x a)
         (lam em (ifb (nateqb v x)
           (lam e (let mv (nateqbat (lam w (paths bool (lmem w a) true)) v x e em)
             (trans (ih a) (trans (orbtl _ _ mv) (sym (orbtl _ _ mv))))))
           (lam e (ih a))))
         (lam em (trans (ih (lcons nat x a)) (sym (orbswap (lmem v a) (nateqb v x) (lmem v (lfilter nat bxnz t))))))))))))))
 (elq bxuniqonce (pi v nat l (list nat) a (list nat) h (paths bool (natgtb (lcount v a) 1) false)
       (paths bool (natgtb (lcount v (lfoldl nat (list nat) bxuniq a l)) 1) false))
   (lam v l (ind l (lam a h h) (lam x t ih (lam a h
     (ifb (nateqb x 0)
       (lam e0 (ih a h))
       (lam e0 (ifb (lmem x a)
         (lam em (ih a h))
         (lam em (ih (lcons nat x a) (ifb (nateqb v x)
           (lam e (rw (sym (lcountmem0 v a (nateqbat (lam w (paths bool (lmem w a) false)) v x e em))) rfl))
           (lam e h))))))))))))
 ; the characterisation
 (elq bxsetmem (pi rs bxrows v nat
       (paths bool (lmem v (bxset rs)) (andb (andb (lmem v (bxnames rs)) (bxnz v)) (bxbox rs v))))
   (lam rs v (trans (lmemfilter (bxbox rs) v (lreverse nat (lfoldl nat (list nat) bxuniq (lnil nat) (bxnames rs))))
     (cong (lam w (andb w (bxbox rs v)))
       (trans (lmemreverse v (lfoldl nat (list nat) bxuniq (lnil nat) (bxnames rs)))
         (trans (bxuniqmem v (bxnames rs) (lnil nat)) (lmemfilter bxnz v (bxnames rs))))))))
 ; `_` never boxes
 (elq bxsetnz (pi rs bxrows (paths bool (lmem 0 (bxset rs)) false))
   (lam rs (trans (bxsetmem rs 0) (cong (lam w (andb w (bxbox rs 0))) (andbfalse (lmem 0 (bxnames rs)))))))
 ; only bound names box
 (elq bxsetsub (pi rs bxrows v nat h (paths bool (lmem v (bxset rs)) true) (paths bool (lmem v (bxnames rs)) true))
   (lam rs v h (andbtruel _ _ (andbtruel _ _ (trans (sym (bxsetmem rs v)) h)))))
 ; and only by the rule
 (elq bxsetwhy (pi rs bxrows v nat h (paths bool (lmem v (bxset rs)) true) (paths bool (bxbox rs v) true))
   (lam rs v h (andbtruer _ _ (trans (sym (bxsetmem rs v)) h))))
 ; a bound name other than `_` the rule picks boxes
 (elq bxsetbox (pi rs bxrows v nat hm (paths bool (lmem v (bxnames rs)) true) hz (paths bool (nateqb v 0) false)
       hb (paths bool (bxbox rs v) true) (paths bool (lmem v (bxset rs)) true))
   (lam rs v hm hz hb (trans (bxsetmem rs v)
     (the (paths bool (andb (andb (lmem v (bxnames rs)) (bxnz v)) (bxbox rs v)) true)
       (rw (sym hb) (rw (sym hz) (rw (sym hm) rfl)))))))
 ; each name once
 (elq bxsetonce (pi rs bxrows v nat (paths bool (natgtb (lcount v (bxset rs)) 1) false))
   (lam rs v (lcountfilterle (bxbox rs) v (lreverse nat (lfoldl nat (list nat) bxuniq (lnil nat) (bxnames rs)))
     (rw (sym (lcountreverse v (lfoldl nat (list nat) bxuniq (lnil nat) (bxnames rs))))
       (bxuniqonce v (bxnames rs) (lnil nat) rfl))))))

; --- boxset's closure is lgrow's: a name without a row reads nothing, so fuel past the rows
; closes what bxadd adds ---
(test
 (elq bxanynil (pi rs bxrows m nat a (list nat) h (paths bool (lmem m (bxnames rs)) false)
       (paths (list nat) (lfoldl bxrow (list nat)
         (lam a r (bool_rect (lam q (list nat)) (lcat nat a (bxrnames r)) a (nateqb m (bxname r)))) a rs) a))
   (lam rs m (ind rs (lam a h rfl) (lam r t ih (lam a
     (ifb (nateqb m (bxname r)) (lam e h (absurd (nopathstruetofalse h))) (lam e h (ih a h))))))))
 (elq bxaddok (pi rs bxrows k nat s (list nat) x nat hk (paths bool (natgtb k (lunseen (bxnames rs) s)) true)
       (lgres (bxanyname rs) s (bxadd rs k s x) x))
   (lam rs (lgrowok (bxanyname rs) (bxnames rs) (lam x h (bxanynil rs x (lnil nat) h))))))

; --- the lk- questions laid as one table each, checked vof against lof ---
(: (ul v) (v @ ('in 'lcons _ x t) (x . ul t) ())
 (bridge 'lkcat (A \ l \ (: (lu l) (foldr (x \ t \ ['in 'lcons A x t]) ['in 'lnil A] l)
                            tb (foldl (t \ p \ pin t (p 1) (peep t (p 1) () + ul (p 2))) {} (ul l))
                          (k \ lu (peep tb k ())))),
  bridge 'lkfst (A \ d \ l \ (: tb (foldl (t \ p \ pin t (p 1) (p 2)) {} (rev (ul l))) (k \ peep tb k d))),
  bridge 'lkcnt (l \ (: tb (foldl (t \ x \ pin t x (peep t x 0 + 1)) {} (ul l)) (k \ peep tb k 0))),
  bridge 'lkpos (l \ (: (go l i t) (atom? l ? t (go >l (i + 1) (peep t <l 0 ? t (pin t <l i))))
                         tb (go (ul l) 1 {})
                       (k \ peep tb k 0))),
  bridge 'lkmem (l \ (: tb (foldl (t \ x \ pin t x 'true) {} (ul l)) (k \ peep tb k 'false)))))
(: nl '(lcons nat 4 (lcons nat 2 (lcons nat 4 (lcons nat 9 (lnil nat)))))
   bl '(lcons (total2 n nat bool) (tpair 4 false) (lcons (total2 n nat bool) (tpair 2 true)
        (lcons (total2 n nat bool) (tpair 4 true) (lnil (total2 n nat bool)))))
 (test (: _ (each [2 4 5 9] (k \ (vof 0 ['lkcnt nl k] = lof ['lkcnt nl k] || scare 'lkcnt k,
                              vof 0 ['lkpos nl k] = lof ['lkpos nl k] || scare 'lkpos k,
                              vof 0 ['lkmem nl k] = lof ['lkmem nl k] || scare 'lkmem k,
                              vof 0 ['lkfst 'bool 'false bl k] = lof ['lkfst 'bool 'false bl k] || scare 'lkfst k)))
          1)))
(: kl '(lcons (total2 n nat (list nat)) (tpair 2 (lcons nat 5 (lnil nat)))
        (lcons (total2 n nat (list nat)) (tpair 3 (lcons nat 6 (lnil nat)))
        (lcons (total2 n nat (list nat)) (tpair 2 (lcons nat 7 (lcons nat 8 (lnil nat))))
        (lnil (total2 n nat (list nat))))))
 (test (vof 0 ['bxcode ['lkcat 'nat kl 2]] = lof ['bxcode ['lkcat 'nat kl 2]])
       (vof 0 ['bxcode ['lkcat 'nat kl 3]] = lof ['bxcode ['lkcat 'nat kl 3]])
       (vof 0 ['bxcode ['lkcat 'nat kl 4]] = lof ['bxcode ['lkcat 'nat kl 4]])))

; --- the laid boxset: rows to and from love ---
(: bx-names '(_ a b c d e f g x y)
   (bx-num s) (: (go l i) (? (atom? l) (scare 'bx-name s) (<l == s) i (go >l (i + 1))) (go bx-names 0))
   (bx-ul l) (foldr (x \ t \ ['in 'lcons 0 x t]) ['in 'lnil 0] l)
   (bx-ub b) (b ? 'true 'false)
   ; rows of [name lambda? ((name . under) ..)] as the uu value bxset takes
   (bx-enc rs) (bx-ul (map (r \ ['chain (bx-num (r 0)) ['chain (bx-ub (r 1)) (bx-ul (map (d \ ['chain (bx-num <d) (bx-ub >d)]) (r 2)))]]) rs))
   (bx-dec v) (v @ ('in 'lcons _ x t) (bx-names x . bx-dec t) ())
   ; the same rows as uu syntax, for the kernel
   (bx-tl T l) (foldr (x \ t \ ['lcons T x t]) ['lnil T] l)
   (bx-tb b) (b ? 'true 'false)
   (bx-term rs) (bx-tl 'bxrow (map (r \ ['tpair (bx-num (r 0)) ['tpair (bx-tb (r 1)) (bx-tl 'bxrd (map (d \ ['tpair (bx-num <d) (bx-tb >d)]) (r 2)))]]) rs))
   bx-set (lof 'bxset) bx-ho (lof 'bxhoist)
   (bx-laid rs) (bx-dec (bx-set (bx-enc rs)))
   ; the hoisted rows' names, in order
   (bx-hoist rs) ((: (go v) (v @ ('in 'lcons _ ('chain x _) t) (bx-names x . go t) ())) (bx-ho (bx-enc rs)))
   (bx-kernel rs) (vof 0 ['bxcode ['bxset (bx-term rs)]])
   (bx-laidcode rs) (lof ['bxcode ['bxset (bx-term rs)]]))

(test
 ; the rule's cases, laid and in the kernel. bound twice
 (: rs '((a 0 ()) (a 0 ((a . 0)))) ('(a) = bx-laid rs && bx-kernel rs = bx-laidcode rs))
 ; a value read by an earlier row
 (: rs '((a 0 ((b . 0))) (b 0 ())) ('(b) = bx-laid rs && bx-kernel rs = bx-laidcode rs))
 ; a value a lambda row reads, even under its \
 (: rs '((g 1 ((x . 1))) (x 0 ())) ('(x) = bx-laid rs && bx-kernel rs = bx-laidcode rs))
 ; a lambda a sibling lambda calls under its \ holds it from the start: no cell
 (: rs '((f 1 ((g . 1))) (g 1 ())) ('() = bx-laid rs && bx-kernel rs = bx-laidcode rs))
 ; and when a value row calls that sibling first: b runs f, which reads g, before g's row
 (: rs '((f 1 ((g . 1))) (b 0 ((f . 0))) (g 1 ())) ('() = bx-laid rs && bx-kernel rs = bx-laidcode rs))
 ; a lambda read bare before its row: no cell either
 (: rs '((b 0 ((g . 0))) (g 1 ())) ('() = bx-laid rs && bx-kernel rs = bx-laidcode rs))
 ; reached: f's closure takes g's, which reads the value y, laid after f
 (: rs '((f 1 ((g . 1))) (y 0 ()) (g 1 ((y . 1)))) ('(y) = bx-laid rs && bx-kernel rs = bx-laidcode rs))
 ; `_` binds nothing
 (: rs '((_ 0 ()) (_ 0 ())) ('() = bx-laid rs && bx-kernel rs = bx-laidcode rs))
 ; hoisted: a lambda a value row reaches, through a sibling lambda too; not one read only by
 ; a lambda, nor one bound twice
 ('(f g b c) = bx-hoist '((b 0 ((f . 0))) (f 1 ((g . 1))) (g 1 ()) (c 1 ())))
 ('(f g b) = bx-hoist '((f 1 ((g . 1))) (g 1 ()) (b 0 ())))
 ('(b f f) = bx-hoist '((b 0 ((f . 0))) (f 1 ()) (f 1 ())))
 ('(f b a) = bx-hoist '((b 0 ((f . 0))) (a 0 ()) (f 1 ((a . 1))))))

; --- against prel.l's boxset, on the book only in an unbaked LOVE_NO_MOP boot ---
(: bx-ref (elem 'boxset (names ()) ? (ev 'boxset) ())
   ; a seeded generator, so a failure replays
   (bx-gen seed n) (: (nx x) ((x * 1103515245 + 12345) % 2147483648)
                      (pick x l) (l ((x // 65536) % #l))
                      (lets x k acc) (k == 0 ? acc
                        (: x1 (nx x) nr (1 + ((x1 // 65536) % 6))
                           (names x m a) (m == 0 ? [x a] (: y (nx x) (names y (m - 1) (pick y bx-names . a))))
                           nn (names x1 nr ()) x2 (nn 0) nms (nn 1)
                           (reads x m a) (m == 0 ? [x a] (: y (nx x) z (nx y) (reads z (m - 1) ((pick y nms . (z // 65536) % 2) . a))))
                           (rows x l a) (atom? l ? [x (rev a)]
                             (: y (nx x) zr (reads y ((y // 65536) % 4) ())
                              (rows (zr 0) >l ([<l ((y // 1048576) % 2) (zr 1)] . a))))
                           xr (rows x2 nms ())
                         (lets (xr 0) (k - 1) (xr 1 . acc))))
                    (lets seed n ()))
   (bx-love rs) (bx-ref (map (r \ r 0 . (r 1 ? '(\ x 0) 0)) rs) (map (r \ r 0 . r 2) rs))
   _ (? bx-ref
        (: ls (bx-gen 7 400) bad (filter (rs \ bx-love rs != bx-laid rs) ls)
         (putx ['uubox #ls #bad (#(filter (rs \ two? (bx-love rs)) ls) > 100 ? 'boxes 'few)])) 0))
