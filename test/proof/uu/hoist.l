; test/proof/uu/hoist.l -- what the hoist's order gives the soundness law (test/uusound.l): for a value
; v bound once, rows A before it and B after, the rows boxset reads before v hold A, every
; hoisted lambda, and so every lambda v's row calls; reach's set there is closed, and v in it,
; or read in A or its own row, boxes v

; --- the bools and lists these need ---
(test
 (elq orbassoc (pi a bool b bool c bool (paths bool (orb (orb a b) c) (orb a (orb b c))))
   (lam a b c (ifb a (lam e rfl) (lam e rfl))))
 (elq orbleft (pi a bool b bool c bool (paths bool (orb a (orb b c)) (orb b (orb a c))))
   (lam a b c (ifb a (lam e (ifb b (lam e2 rfl) (lam e2 rfl))) (lam e rfl))))
 ; a list split by a test, either side, is the list
 (elq lanysplit (pi T UU p (pi a T bool) f (pi a T bool) l (list T)
       (paths bool (orb (lany T p (lfilter T f l)) (lany T p (lfilter T (lam a (negb (f a))) l))) (lany T p l)))
   (lam T p f l (ind l rfl (lam x t ih (ifb (f x)
     (lam e (trans (orbassoc (p x) (lany T p (lfilter T f t)) (lany T p (lfilter T (lam a (negb (f a))) t)))
              (cong (lam w (orb (p x) w)) ih)))
     (lam e (trans (orbleft (lany T p (lfilter T f t)) (p x) (lany T p (lfilter T (lam a (negb (f a))) t)))
              (cong (lam w (orb (p x) w)) ih))))))))
 (elq lfiltrue (pi T UU l (list T) (paths (list T) (lfilter T (lam a true) l) l))
   (lam T l (ind l rfl (lam x t ih (cong (lam w (lcons T x w)) ih)))))
 (elq lcntfold (pi T UU l (list T) z nat (paths nat (lfoldl T nat (lam a r (succ a)) z l) (add (llen T l) z)))
   (lam T l (ind l (lam z rfl) (lam x t ih (lam z (trans (ih (succ z)) (natplusnsm (llen T t) z)))))))
 (elq lunseenbound (pi U (list nat) s (list nat) (paths bool (natgtb (succ (llen nat U)) (lunseen U s)) true))
   (lam U s (trans (sym (cong (lam w (natgtb (succ (llen nat w)) (lunseen U s))) (lfiltrue nat U)))
     (lfiltlen (lam a true) (lam y (negb (lmem y s))) (lam y h rfl) U))))
 (elq lposcat (pi x nat l (list nat) m (list nat) h (paths bool (lmem x l) false)
       (paths nat (lpos x (lcat nat l (lcons nat x m))) (succ (llen nat l))))
   (lam x l m (ind l
     (lam h (ifb (nateqb x x) (lam e rfl) (lam e (absurd (nopathstruetofalse (trans (sym (nateqbrefl x)) e))))))
     (lam y t ih (ifb (nateqb x y)
       (lam e h (absurd (nopathstruetofalse h)))
       (lam e h (cong (lam w (nat_rect (lam q nat) 0 (lam k r (succ (succ k))) w)) (ih h))))))))
 (elq natgtbnot (pi a nat b nat h (paths bool (natgtb (succ a) b) true) (paths bool (natgtb b a) false))
   (lam a b h (ifb (natgtb b a) (lam e (absurd (isirreflnatgth b (natgtble b a b e h)))) (lam e rfl)))))

; --- boxset's walks as functions of the rows walked, the rest held: reach's, its set, the
; hoist's, its set, and the first row reading v ---
(test
 (defn bxrw (pi ad (pi s (list nat) x nat (list nat)) nm (list nat) X bxrows s (list nat) i nat (list nat))
   (lam ad nm X (list_rect bxrow (lam q (pi s (list nat) i nat (list nat))) (lam s i (lnil nat))
     (lam r t ih (lam s i
       (let rest (ih (lfoldl nat (list nat) ad s (bxrnames r)) (succ i))
       (bool_rect (lam q (list nat)) (lcons nat (bxname r) rest) rest
         (andb (nateqb (lpos (bxname r) nm) i) (lmem (bxname r) s))))))
     X)))
 (defn bxsw (pi ad (pi s (list nat) x nat (list nat)) X bxrows s (list nat) (list nat))
   (lam ad X s (lfoldl bxrow (list nat) (lam s r (lfoldl nat (list nat) ad s (bxrnames r))) s X)))
 (defn bxhw (pi ad (pi s (list nat) x nat (list nat)) nm (list nat) X bxrows s (list nat) (list nat))
   (lam ad nm X (list_rect bxrow (lam q (pi s (list nat) (list nat))) (lam s (lnil nat))
     (lam r t ih (lam s
       (let rest (ih (bool_rect (lam q (list nat)) s (lfoldl nat (list nat) ad s (bxrnames r)) (bxlam r)))
       (bool_rect (lam q (list nat)) (lcons nat (bxname r) rest) rest
         (andb (bxlam r) (andb (nateqb (lcount (bxname r) nm) 1) (lmem (bxname r) s)))))))
     X)))
 (defn bxhs (pi ad (pi s (list nat) x nat (list nat)) X bxrows s (list nat) (list nat))
   (lam ad X s (lfoldl bxrow (list nat)
     (lam s r (bool_rect (lam q (list nat)) s (lfoldl nat (list nat) ad s (bxrnames r)) (bxlam r))) s X)))
 (defn bxfw (pi ok (pi r bxrow d bxrd bool) v nat X bxrows i nat nat)
   (lam ok v X (list_rect bxrow (lam q (pi i nat nat)) (lam i 0)
     (lam r t ih (lam i (bool_rect (lam q nat) i (ih (succ i))
       (lany bxrd (lam d (andb (nateqb v (pr1 d)) (ok r d))) (bxreads r)))))
     X)))
 (defn bxfuel (pi rs bxrows nat) (lam rs (succ (lfoldl bxrow nat (lam a r (succ a)) 0 rs))))
 (elq bxreachw (pi rs bxrows nm (list nat)
       (paths (list nat) (bxreach rs nm) (bxrw (bxadd rs (bxfuel rs)) nm rs (lnil nat) 1)))
   (lam rs nm rfl))
 (elq bxhoistw (pi rs bxrows (paths (list nat) (bxhoistq rs) (bxhw (bxadd rs (bxfuel rs)) (bxnames rs) rs (lnil nat))))
   (lam rs rfl))
 (elq bxfirstw (pi rs bxrows ok (pi r bxrow d bxrd bool) v nat (paths nat (bxfirst rs ok v) (bxfw ok v rs 1)))
   (lam rs ok v rfl)))

; --- subsets as bools, lists of rows' reads ---
(test
 (elq andbboth (pi a bool b bool ha (paths bool a true) hb (paths bool b true) (paths bool (andb a b) true))
   (lam a b (ifb a (lam e ha hb hb) (lam e ha hb (absurd (nopathsfalsetotrue ha))))))
 (elq orbmono2 (pi a bool b bool c bool f (pi h (paths bool b true) (paths bool c true)) h (paths bool (orb a b) true)
       (paths bool (orb a c) true))
   (lam a b c f (ifb a (lam e h rfl) (lam e h (f h)))))
 (elq lallmono (pi T UU p (pi a T bool) q (pi a T bool) f (pi x T h (paths bool (p x) true) (paths bool (q x) true))
       l (list T) h (paths bool (lall T p l) true) (paths bool (lall T q l) true))
   (lam T p q f l (ind l (lam h rfl) (lam x t ih (lam h
     (andbboth (q x) (lall T q t) (f x (andbtruel _ _ h)) (ih (andbtruer _ _ h))))))))
 (elq lsubtrans (pi a (list nat) b (list nat) c (list nat) f (lsub a b) g (lsub b c) (lsub a c))
   (lam a b c f g (lam z h (g z (f z h)))))
 (elq lsubnzw (pi a (list nat) b (list nat) c (list nat) f (lsubnz a b) g (lsub b c) (lsubnz a c))
   (lam a b c f g (lam z h hz (g z (f z h hz)))))
 (defn lsubb (pi a (list nat) b (list nat) bool) (lam a b (lall nat (lam z (orb (nateqb z 0) (lmem z b))) a)))
 (elq lsubbto (pi a (list nat) b (list nat) h (paths bool (lsubb a b) true) (lsubnz a b))
   (lam a b (ind a (lam h z hz hz0 (absurd (nopathsfalsetotrue hz))) (lam x t ih (lam h z
     (ifb (nateqb z x)
       (lam e hz hz0 (nateqbat (lam w (paths bool (lmem w b) true)) z x e
         (orbfalse1 (nateqb x 0) (lmem x b) (rw (nateqbtopaths z x e) hz0) (andbtruel _ _ h))))
       (lam e hz hz0 (ih (andbtruer _ _ h) z hz hz0))))))))
 (elq lsubbof (pi a (list nat) b (list nat) f (lsubnz a b) (paths bool (lsubb a b) true))
   (lam a b (ind a (lam f rfl) (lam x t ih (lam f
     (andbboth (orb (nateqb x 0) (lmem x b)) (lsubb t b)
       (ifb (nateqb x 0) (lam e rfl) (lam e (f x (orbtl (nateqb x x) (lmem x t) (nateqbrefl x)) e)))
       (ih (lam z h hz (f z (orbtrue2 (nateqb z x) (lmem z t) h) hz)))))))))
 (defn bxrall (pi rs bxrows (list nat)) (lam rs (lrec bxrow (lam q (list nat)) (lnil nat) (lam r t ih (lcat nat (bxrnames r) ih)) rs)))
 (elq bxrallcat (pi z nat X bxrows Y bxrows
       (paths bool (lmem z (bxrall (lcat bxrow X Y))) (orb (lmem z (bxrall X)) (lmem z (bxrall Y)))))
   (lam z X Y (ind X rfl (lam r t ih
     (trans (lmemcat z (bxrnames r) (bxrall (lcat bxrow t Y)))
       (trans (cong (lam w (orb (lmem z (bxrnames r)) w)) ih)
         (trans (sym (orbassoc (lmem z (bxrnames r)) (lmem z (bxrall t)) (lmem z (bxrall Y))))
           (cong (lam w (orb w (lmem z (bxrall Y)))) (sym (lmemcat z (bxrnames r) (bxrall t))))))))))))
 ; a row's reads lie in any set holding every read of the rows a test keeps
 (elq bxrallrow (pi f (pi r bxrow bool) X bxrows T (list nat) h (lsubnz (bxrall (lfilter bxrow f X)) T)
       (paths bool (lall bxrow (lam r (orb (negb (f r)) (lsubb (bxrnames r) T))) X) true))
   (lam f X T (ind X (lam h rfl) (lam r t ih
     (ifb (f r)
       (lam e h (andbboth (lsubb (bxrnames r) T) (lall bxrow (lam r (orb (negb (f r)) (lsubb (bxrnames r) T))) t)
         (lsubbof (bxrnames r) T (lam z h2 hz (h z (trans (lmemcat z (bxrnames r) (bxrall (lfilter bxrow f t)))
                                                   (orbtl _ _ h2)) hz)))
         (ih (lam z h2 hz (h z (trans (lmemcat z (bxrnames r) (bxrall (lfilter bxrow f t))) (orbtrue2 _ _ h2)) hz)))))
       (lam e h (andbboth true (lall bxrow (lam r (orb (negb (f r)) (lsubb (bxrnames r) T))) t) rfl (ih h))))))))

; --- reach's set: fuel is always enough, so it holds every read of the rows walked and is closed ---
(test
 (defn bxad (pi rs bxrows (pi s (list nat) x nat (list nat))) (lam rs (bxadd rs (bxfuel rs))))
 (elq bxfuelok (pi rs bxrows s (list nat) (paths bool (natgtb (bxfuel rs) (lunseen (bxnames rs) s)) true))
   (lam rs s (trans (cong (lam w (natgtb w (lunseen (bxnames rs) s)))
       (the (paths nat (bxfuel rs) (succ (llen nat (bxnames rs))))
         (cong (lam w (succ w)) (trans (lcntfold bxrow rs 0) (trans (natplusr0 (llen bxrow rs)) (sym (llenmap bxrow nat bxname rs)))))))
     (lunseenbound (bxnames rs) s))))
 (elq bxrowok (pi rs bxrows s (list nat) L (list nat)
       (lgfres (bxanyname rs) L s (lfoldl nat (list nat) (bxad rs) s L)))
   (lam rs s L (lgfold (bxanyname rs) (bxnames rs) (bxfuel rs) (bxad rs) (lam s x hk (bxaddok rs (bxfuel rs) s x hk))
     L s (bxfuelok rs s))))
 (elq lgcomp (pi nb (pi x nat (list nat)) s (list nat) s1 (list nat) s2 (list nat) g1 (lgrel nb s s1) f (lsub s1 s2)
       g2 (lgrel nb s1 s2) (lgrel nb s s2))
   (lam nb s s1 s2 g1 f g2 (lam y hy hn hz (ifb (lmem y s1)
     (lam e1 (lsubnzw (nb y) s1 s2 (g1 y e1 hn hz) f)) (lam e1 (g2 y hy e1 hz))))))
 (elq bxswok (pi rs bxrows X bxrows s (list nat) (lgfres (bxanyname rs) (bxrall X) s (bxsw (bxad rs) X s)))
   (lam rs X (ind X
     (lam s (tpair (lam z h h) (tpair (lam z h hz (absurd (nopathsfalsetotrue h)))
       (lam y hy hn hz (absurd (nopathstruetofalse (trans (sym hy) hn)))))))
     (lam r t ih (lam s
       (let q1 (bxrowok rs s (bxrnames r))
       (let q2 (ih (lfoldl nat (list nat) (bxad rs) s (bxrnames r)))
       (tpair (lsubtrans s (lfoldl nat (list nat) (bxad rs) s (bxrnames r)) (bxsw (bxad rs) t (lfoldl nat (list nat) (bxad rs) s (bxrnames r)))
                (pr1 q1) (pr1 q2))
       (tpair (lam z h hz (ifb (lmem z (bxrnames r))
                (lam e1 ((pr1 q2) z ((pr1 (pr2 q1)) z e1 hz)))
                (lam e1 ((pr1 (pr2 q2)) z (orbfalse1 _ _ e1 (trans (sym (lmemcat z (bxrnames r) (bxrall t))) h)) hz))))
         (lgcomp (bxanyname rs) s (lfoldl nat (list nat) (bxad rs) s (bxrnames r))
           (bxsw (bxad rs) t (lfoldl nat (list nat) (bxad rs) s (bxrnames r))) (pr2 (pr2 q1)) (pr1 q2) (pr2 (pr2 q2)))))))))))))

; --- reach and the hoist across a split, and the hoist taking every lambda bound once that a
; value row before it reads ---
(test
 (elq bxrwcat (pi ad (pi s (list nat) x nat (list nat)) nm (list nat) X bxrows Y bxrows z nat s (list nat) i nat
       h (paths bool (lmem z (bxrw ad nm Y (bxsw ad X s) (add (llen bxrow X) i))) true)
       (paths bool (lmem z (bxrw ad nm (lcat bxrow X Y) s i)) true))
   (lam ad nm X Y z (ind X (lam s i h h) (lam r t ih (lam s i h
     (let hr (ih (lfoldl nat (list nat) ad s (bxrnames r)) (succ i) (rw (sym (natplusnsm (llen bxrow t) i)) h))
       (ifb (andb (nateqb (lpos (bxname r) nm) i) (lmem (bxname r) s))
         (lam e (orbtrue2 (nateqb z (bxname r)) _ hr))
         (lam e hr))))))))
 (elq bxconsmem (pi n nat R (list nat) c bool h (paths bool c true)
       (paths bool (lmem n (bool_rect (lam q (list nat)) (lcons nat n R) R c)) true))
   (lam n R c (ifb c (lam e h (orbtl (nateqb n n) _ (nateqbrefl n))) (lam e h (absurd (nopathsfalsetotrue h))))))
 (elq bxrwhead (pi ad (pi s (list nat) x nat (list nat)) nm (list nat) r bxrow Q bxrows s (list nat) i nat
       hp (paths bool (nateqb (lpos (bxname r) nm) i) true) hm (paths bool (lmem (bxname r) s) true)
       (paths bool (lmem (bxname r) (bxrw ad nm (lcons bxrow r Q) s i)) true))
   (lam ad nm r Q s i hp hm (bxconsmem (bxname r) (bxrw ad nm Q (lfoldl nat (list nat) ad s (bxrnames r)) (succ i))
     (andb (nateqb (lpos (bxname r) nm) i) (lmem (bxname r) s)) (andbboth _ _ hp hm))))
 (elq bxhwcat (pi ad (pi s (list nat) x nat (list nat)) nm (list nat) X bxrows Y bxrows z nat s (list nat)
       h (paths bool (lmem z (bxhw ad nm Y (bxhs ad X s))) true)
       (paths bool (lmem z (bxhw ad nm (lcat bxrow X Y) s)) true))
   (lam ad nm X Y z (ind X (lam s h h) (lam r t ih (lam s h
     (let hr (ih (bool_rect (lam q (list nat)) s (lfoldl nat (list nat) ad s (bxrnames r)) (bxlam r)) h)
       (ifb (andb (bxlam r) (andb (nateqb (lcount (bxname r) nm) 1) (lmem (bxname r) s)))
         (lam e (orbtrue2 (nateqb z (bxname r)) _ hr))
         (lam e hr))))))))
 ; the hoist's test on a row, against a set s0 the walk's set holds
 (defn bxhc (pi nm (list nat) s0 (list nat) r bxrow bool)
   (lam nm s0 r (andb (bxlam r) (andb (nateqb (lcount (bxname r) nm) 1) (andb (negb (nateqb (bxname r) 0)) (lmem (bxname r) s0))))))
 (defn bxhstep (pi rs bxrows s (list nat) r bxrow (list nat))
   (lam rs s r (bool_rect (lam q (list nat)) s (lfoldl nat (list nat) (bxad rs) s (bxrnames r)) (bxlam r))))
 (elq bxhstepsub (pi rs bxrows s (list nat) r bxrow (lsub s (bxhstep rs s r)))
   (lam rs s r (ifb (bxlam r) (lam e (lam z h h)) (lam e (pr1 (bxrowok rs s (bxrnames r)))))))
 ; a row the test passes is in what the walk takes; what it took before stays
 (elq bxcondrow (pi n nat R (list nat) c bool hcr bool f (pi h (paths bool hcr true) (paths bool c true))
       (paths bool (orb (negb hcr) (lmem n (bool_rect (lam q (list nat)) (lcons nat n R) R c))) true))
   (lam n R c hcr (ifb hcr (lam e f (bxconsmem n R c (f rfl))) (lam e f rfl))))
 (elq bxcondsub (pi m nat n nat R (list nat) c bool h (paths bool (lmem m R) true)
       (paths bool (lmem m (bool_rect (lam q (list nat)) (lcons nat n R) R c)) true))
   (lam m n R c h (ifb c (lam e (orbtrue2 (nateqb m n) _ h)) (lam e h))))
 ; the walk's output past row r, and r's own test
 (defn bxhcond (pi rs bxrows s (list nat) r bxrow bool)
   (lam rs s r (andb (bxlam r) (andb (nateqb (lcount (bxname r) (bxnames rs)) 1) (lmem (bxname r) s)))))
 (elq bxhwone (pi rs bxrows s0 (list nat) s (list nat) hs (lsubnz s0 s) r bxrow R (list nat)
       (paths bool (orb (negb (bxhc (bxnames rs) s0 r)) (lmem (bxname r)
         (bool_rect (lam q (list nat)) (lcons nat (bxname r) R) R (bxhcond rs s r)))) true))
   (lam rs s0 s hs r R (bxcondrow (bxname r) R (bxhcond rs s r) (bxhc (bxnames rs) s0 r)
     (lam eh (let L (bxlam r) (let C (nateqb (lcount (bxname r) (bxnames rs)) 1)
               (let N (negb (nateqb (bxname r) 0)) (let M (lmem (bxname r) s0)
               (let e1 (andbtruer L (andb C (andb N M)) eh) (let e2 (andbtruer C (andb N M) e1)
       (andbboth L (andb C (lmem (bxname r) s)) (andbtruel L (andb C (andb N M)) eh)
         (andbboth C (lmem (bxname r) s) (andbtruel C (andb N M) e1)
           (hs (bxname r) (andbtruer N M e2) (negbtrue (nateqb (bxname r) 0) (andbtruel N M e2)))))))))))))))
 (elq bxhwtail (pi rs bxrows s0 (list nat) n nat R (list nat) c bool t bxrows
       h (paths bool (lall bxrow (lam x (orb (negb (bxhc (bxnames rs) s0 x)) (lmem (bxname x) R))) t) true)
       (paths bool (lall bxrow (lam x (orb (negb (bxhc (bxnames rs) s0 x))
         (lmem (bxname x) (bool_rect (lam q (list nat)) (lcons nat n R) R c)))) t) true))
   (lam rs s0 n R c t h (lallmono bxrow
     (lam x (orb (negb (bxhc (bxnames rs) s0 x)) (lmem (bxname x) R)))
     (lam x (orb (negb (bxhc (bxnames rs) s0 x)) (lmem (bxname x) (bool_rect (lam q (list nat)) (lcons nat n R) R c))))
     (lam x h (orbmono2 _ _ _ (lam h2 (bxcondsub (bxname x) n R c h2)) h)) t h)))
 (defn bxhwp (pi rs bxrows s0 (list nat) Y bxrows s (list nat) bool)
   (lam rs s0 Y s (lall bxrow (lam x (orb (negb (bxhc (bxnames rs) s0 x)) (lmem (bxname x) (bxhw (bxad rs) (bxnames rs) Y s)))) Y)))
 (elq bxhwstep (pi rs bxrows s0 (list nat) r bxrow t bxrows
       ih (pi s (list nat) hs (lsubnz s0 s) (paths bool (bxhwp rs s0 t s) true))
       s (list nat) hs (lsubnz s0 s) (paths bool (bxhwp rs s0 (lcons bxrow r t) s) true))
   (lam rs s0 r t ih s hs
     (andbboth
       (orb (negb (bxhc (bxnames rs) s0 r)) (lmem (bxname r) (bool_rect (lam q (list nat))
         (lcons nat (bxname r) (bxhw (bxad rs) (bxnames rs) t (bxhstep rs s r))) (bxhw (bxad rs) (bxnames rs) t (bxhstep rs s r))
         (bxhcond rs s r))))
       (lall bxrow (lam x (orb (negb (bxhc (bxnames rs) s0 x)) (lmem (bxname x) (bool_rect (lam q (list nat))
         (lcons nat (bxname r) (bxhw (bxad rs) (bxnames rs) t (bxhstep rs s r))) (bxhw (bxad rs) (bxnames rs) t (bxhstep rs s r))
         (bxhcond rs s r))))) t)
       (bxhwone rs s0 s hs r (bxhw (bxad rs) (bxnames rs) t (bxhstep rs s r)))
       (bxhwtail rs s0 (bxname r) (bxhw (bxad rs) (bxnames rs) t (bxhstep rs s r)) (bxhcond rs s r) t
         (ih (bxhstep rs s r) (lsubnzw s0 s (bxhstep rs s r) hs (bxhstepsub rs s r)))))))
 ; every row the test passes, its name hoisted
 (defq bxhwrow (pi rs bxrows s0 (list nat) Y bxrows s (list nat) hs (lsubnz s0 s) (paths bool (bxhwp rs s0 Y s) true))
   (lam rs s0 Y (list_rect bxrow (lam Y (pi s (list nat) hs (lsubnz s0 s) (paths bool (bxhwp rs s0 Y s) true)))
     (lam s hs (idpath true)) (lam r t ih (bxhwstep rs s0 r t ih)) Y))))

; --- the first row reading v: at or after i, and within the rows that read it ---
(test
 (elq natgtbadd (pi n nat m nat (paths bool (natgtb (succ (add n m)) m) true))
   (lam n m (nind n (natgthsnn m) (lam j ih (natgtbsucc (succ (add j m)) m ih)))))
 (elq natgtb0nz (pi i nat h (paths bool (natgtb i 0) true) (paths bool (negb (nateqb i 0)) true))
   (lam i (nind i (lam h (absurd (nopathsfalsetotrue h))) (lam j ih (lam h rfl)))))
 (defn bxfany (pi ok (pi r bxrow d bxrd bool) v nat X bxrows bool)
   (lam ok v X (lany bxrow (lam r (lany bxrd (lam d (andb (nateqb v (pr1 d)) (ok r d))) (bxreads r))) X)))
 (elq bxfwcat (pi ok (pi r bxrow d bxrd bool) v nat X bxrows Y bxrows i nat hi (paths bool (natgtb i 0) true)
       h (paths bool (bxfany ok v X) true)
       (total2 a (paths bool (negb (nateqb (bxfw ok v (lcat bxrow X Y) i) 0)) true)
         (paths bool (natgtb (add (llen bxrow X) i) (bxfw ok v (lcat bxrow X Y) i)) true)))
   (lam ok v X Y (ind X (lam i hi h (absurd (nopathsfalsetotrue h))) (lam r t ih (lam i hi
     (ifb (lany bxrd (lam d (andb (nateqb v (pr1 d)) (ok r d))) (bxreads r))
       (lam e h (tpair (natgtb0nz i hi) (natgtbadd (llen bxrow t) i)))
       (lam e h (let q (ih (succ i) rfl h)
         (tpair (pr1 q) (trans (cong (lam w (natgtb w (bxfw ok v (lcat bxrow t Y) (succ i))))
                                   (sym (natplusnsm (llen bxrow t) i))) (pr2 q))))))))))))

; --- membership in the reads lists, as anys and alls over rows ---
(test
 (elq andbassoc (pi a bool b bool c bool (paths bool (andb (andb a b) c) (andb a (andb b c))))
   (lam a b c (ifb a (lam e rfl) (lam e rfl))))
 (elq lallcat (pi T UU p (pi a T bool) l (list T) m (list T)
       (paths bool (lall T p (lcat T l m)) (andb (lall T p l) (lall T p m))))
   (lam T p l m (ind l rfl (lam x t ih
     (trans (cong (lam w (andb (p x) w)) ih) (sym (andbassoc (p x) (lall T p t) (lall T p m))))))))
 (elq lallzip (pi T UU p (pi a T bool) q (pi a T bool) r (pi a T bool)
       f (pi x T hp (paths bool (p x) true) hq (paths bool (q x) true) (paths bool (r x) true))
       l (list T) hp (paths bool (lall T p l) true) hq (paths bool (lall T q l) true) (paths bool (lall T r l) true))
   (lam T p q r f l (ind l (lam hp hq rfl) (lam x t ih (lam hp hq
     (andbboth (r x) (lall T r t) (f x (andbtruel _ _ hp) (andbtruel _ _ hq)) (ih (andbtruer _ _ hp) (andbtruer _ _ hq))))))))
 (elq bxrallany (pi z nat X bxrows (paths bool (lmem z (bxrall X)) (lany bxrow (lam r (lmem z (bxrnames r))) X)))
   (lam z X (ind X rfl (lam r t ih
     (trans (lmemcat z (bxrnames r) (bxrall t)) (cong (lam w (orb (lmem z (bxrnames r)) w)) ih))))))
 (defn bxanyf (pi y nat a (list nat) r bxrow (list nat))
   (lam y a r (bool_rect (lam q (list nat)) (lcat nat a (bxrnames r)) a (nateqb y (bxname r)))))
 (elq bxanymemg (pi rs bxrows y nat z nat a (list nat)
       (paths bool (lmem z (lfoldl bxrow (list nat) (bxanyf y) a rs))
         (orb (lmem z a) (lany bxrow (lam r (andb (nateqb y (bxname r)) (lmem z (bxrnames r)))) rs))))
   (lam rs y z (ind rs (lam a (sym (orbfalse (lmem z a)))) (lam r t ih (lam a
     (trans (ih (bxanyf y a r))
       (ifb (nateqb y (bxname r))
         (lam e (trans (cong (lam w (orb w (lany bxrow (lam r (andb (nateqb y (bxname r)) (lmem z (bxrnames r)))) t)))
                         (lmemcat z a (bxrnames r)))
                  (orbassoc (lmem z a) (lmem z (bxrnames r)) (lany bxrow (lam r (andb (nateqb y (bxname r)) (lmem z (bxrnames r)))) t))))
         (lam e rfl))))))))
 (elq bxanymem (pi rs bxrows y nat z nat
       (paths bool (lmem z (bxanyname rs y)) (lany bxrow (lam r (andb (nateqb y (bxname r)) (lmem z (bxrnames r)))) rs)))
   (lam rs y z (bxanymemg rs y z (lnil nat)))))

; --- names: what a filter keeps, what the hoist takes, and v's first row past rows without it ---
(test
 (elq bxnamefilt (pi f (pi r bxrow bool) X bxrows z nat h (paths bool (lmem z (bxnames (lfilter bxrow f X))) true)
       (paths bool (lany bxrow (lam r (andb (nateqb z (bxname r)) (f r))) X) true))
   (lam f X z (ind X (lam h h) (lam r t ih
     (ifb (f r)
       (lam ef (ifb (nateqb z (bxname r)) (lam ez h rfl) (lam ez h (ih h))))
       (lam ef h (orbtrue2 (andb (nateqb z (bxname r)) false) _ (ih h))))))))
 (elq bxanyname1 (pi g (pi n nat bool) X bxrows z nat h (paths bool (lany bxrow (lam r (andb (nateqb z (bxname r)) (g (bxname r)))) X) true)
       (paths bool (g z) true))
   (lam g X z (ind X (lam h (absurd (nopathsfalsetotrue h))) (lam r t ih
     (ifb (nateqb z (bxname r))
       (lam ez h (ifb (g (bxname r))
         (lam eg (nateqbat (lam w (paths bool (g w) true)) z (bxname r) ez eg))
         (lam eg (ih (orbfalse1 (g (bxname r)) _ eg h)))))
       (lam ez h (ih h)))))))
 (elq bxanynames (pi f (pi r bxrow bool) X bxrows z nat h (paths bool (lany bxrow (lam r (andb (nateqb z (bxname r)) (f r))) X) true)
       (paths bool (lmem z (bxnames X)) true))
   (lam f X z (ind X (lam h h) (lam r t ih
     (ifb (nateqb z (bxname r)) (lam ez h rfl) (lam ez h (ih h)))))))
 (elq bxlamqcat (pi P bxrows r bxrow Q bxrows h (paths bool (lmem (bxname r) (bxnames P)) false)
       (paths bool (bxlamq (lcat bxrow P (lcons bxrow r Q)) (bxname r)) (bxlam r)))
   (lam P r Q (ind P
     (lam h (ifb (nateqb (bxname r) (bxname r)) (lam e rfl)
       (lam e (absurd (nopathstruetofalse (trans (sym (nateqbrefl (bxname r))) e))))))
     (lam p t ih (ifb (nateqb (bxname r) (bxname p)) (lam e h (absurd (nopathstruetofalse h))) (lam e h (ih h)))))))
 ; the hoist names only lambda rows
 (elq bxhwlone (pi z nat n nat R (list nat) c bool lm bool L bool
       hc (pi e (paths bool c true) (paths bool lm true)) hR (pi h (paths bool (lmem z R) true) (paths bool L true))
       h (paths bool (lmem z (bool_rect (lam q (list nat)) (lcons nat n R) R c)) true)
       (paths bool (orb (andb (nateqb z n) lm) L) true))
   (lam z n R c lm L hc hR (ifb c
     (lam e (ifb (nateqb z n) (lam ez h (orbtl lm L (hc e))) (lam ez h (orbtrue2 (andb false lm) L (hR h)))))
     (lam e h (orbtrue2 (andb (nateqb z n) lm) L (hR h))))))
 (defn bxlamany (pi z nat X bxrows bool) (lam z X (lany bxrow (lam r (andb (nateqb z (bxname r)) (bxlam r))) X)))
 (elq bxhwlstep (pi ad (pi s (list nat) x nat (list nat)) nm (list nat) r bxrow t bxrows
       ih (pi s (list nat) z nat h (paths bool (lmem z (bxhw ad nm t s)) true) (paths bool (bxlamany z t) true))
       s (list nat) z nat h (paths bool (lmem z (bxhw ad nm (lcons bxrow r t) s)) true) (paths bool (bxlamany z (lcons bxrow r t)) true))
   (lam ad nm r t ih s z h
     (bxhwlone z (bxname r) (bxhw ad nm t (bool_rect (lam q (list nat)) s (lfoldl nat (list nat) ad s (bxrnames r)) (bxlam r)))
       (andb (bxlam r) (andb (nateqb (lcount (bxname r) nm) 1) (lmem (bxname r) s))) (bxlam r) (bxlamany z t)
       (lam e (andbtruel (bxlam r) (andb (nateqb (lcount (bxname r) nm) 1) (lmem (bxname r) s)) e))
       (lam h2 (ih (bool_rect (lam q (list nat)) s (lfoldl nat (list nat) ad s (bxrnames r)) (bxlam r)) z h2)) h)))
 (defq bxhwlam (pi ad (pi s (list nat) x nat (list nat)) nm (list nat) X bxrows s (list nat) z nat
       h (paths bool (lmem z (bxhw ad nm X s)) true) (paths bool (bxlamany z X) true))
   (lam ad nm X (list_rect bxrow (lam X (pi s (list nat) z nat h (paths bool (lmem z (bxhw ad nm X s)) true) (paths bool (bxlamany z X) true)))
     (lam s z h h) (lam r t ih (bxhwlstep ad nm r t ih)) X))))


; --- the split: rows A, v's value row rv, rows B, v named in neither. the hoist leaves rv where
; it is, so the rows boxset reads are P, rv, Q: P the hoisted rows and A's others ---
(test
 (elq boolcontra (pi x bool y bool f (pi e (paths bool x true) (paths bool y true)) hy (paths bool y false) (paths bool x false))
   (lam x y (ifb x (lam e f hy (absurd (nopathstruetofalse (trans (sym (f rfl)) hy)))) (lam e f hy rfl))))
 (elq addone (pi n nat (paths nat (add n 1) (succ n)))
   (lam n (trans (natplusnsm n 0) (cong (lam w (succ w)) (natplusr0 n)))))
 (defn bxR (pi A bxrows rv bxrow B bxrows bxrows) (lam A rv B (lcat bxrow A (lcons bxrow rv B))))
 (defn bxhf (pi hs (list nat) r bxrow bool) (lam hs r (lmem (bxname r) hs)))
 (defn bxnhf (pi hs (list nat) r bxrow bool) (lam hs r (negb (lmem (bxname r) hs))))
 (defn bxP (pi A bxrows rv bxrow B bxrows bxrows)
   (lam A rv B (lcat bxrow (lfilter bxrow (bxhf (bxhoistq (bxR A rv B))) (bxR A rv B)) (lfilter bxrow (bxnhf (bxhoistq (bxR A rv B))) A))))
 (defn bxQ (pi A bxrows rv bxrow B bxrows bxrows) (lam A rv B (lfilter bxrow (bxnhf (bxhoistq (bxR A rv B))) B)))
 (defn bxH (pi A bxrows rv bxrow B bxrows bxrows) (lam A rv B (lcat bxrow (bxP A rv B) (lcons bxrow rv (bxQ A rv B)))))
 (elq bxvnohs (pi A bxrows rv bxrow B bxrows hl (paths bool (bxlam rv) false)
       hv (paths bool (lmem (bxname rv) (bxnames A)) false) hB (paths bool (lmem (bxname rv) (bxnames B)) false)
       (paths bool (lmem (bxname rv) (bxhoistq (bxR A rv B))) false))
   (lam A rv B hl hv hB
     (let P (the (pi r bxrow bool) (lam r (andb (nateqb (bxname rv) (bxname r)) (bxlam r))))
     (boolcontra (lmem (bxname rv) (bxhoistq (bxR A rv B))) (bxlamany (bxname rv) (bxR A rv B))
       (lam e (bxhwlam (bxad (bxR A rv B)) (bxnames (bxR A rv B)) (bxR A rv B) (lnil nat) (bxname rv) e))
       (trans (lanycat bxrow P A (lcons bxrow rv B))
         (orbfalse2 (lany bxrow P A) (lany bxrow P (lcons bxrow rv B))
           (boolcontra (lany bxrow P A) (lmem (bxname rv) (bxnames A)) (lam e2 (bxanynames (lam r (bxlam r)) A (bxname rv) e2)) hv)
           (orbfalse2 (andb (nateqb (bxname rv) (bxname rv)) (bxlam rv)) (lany bxrow P B)
             (trans (cong (lam w (andb (nateqb (bxname rv) (bxname rv)) w)) hl) (andbfalse (nateqb (bxname rv) (bxname rv))))
             (boolcontra (lany bxrow P B) (lmem (bxname rv) (bxnames B)) (lam e2 (bxanynames (lam r (bxlam r)) B (bxname rv) e2)) hB))))))))
 (elq bxfiltrv (pi A bxrows rv bxrow B bxrows hs (list nat)
       (paths bxrows (lfilter bxrow (bxnhf hs) (bxR A rv B))
          (lcat bxrow (lfilter bxrow (bxnhf hs) A) (lif bxrows (negb (lmem (bxname rv) hs)) (lcons bxrow rv (lfilter bxrow (bxnhf hs) B)) (lfilter bxrow (bxnhf hs) B)))))
   (lam A rv B hs (lfiltercat bxrow (bxnhf hs) A (lcons bxrow rv B))))
 (elq bxlifrv (pi A bxrows rv bxrow Q bxrows hs (list nat) e (paths bool (lmem (bxname rv) hs) false)
       (paths bxrows (lcat bxrow A (lif bxrows (negb (lmem (bxname rv) hs)) (lcons bxrow rv Q) Q)) (lcat bxrow A (lcons bxrow rv Q))))
   (lam A rv Q hs e (cong (lam w (lcat bxrow A (lif bxrows (negb w) (lcons bxrow rv Q) Q))) e)))
 (elq bxnhfsplit (pi A bxrows rv bxrow B bxrows hl (paths bool (bxlam rv) false)
       hv (paths bool (lmem (bxname rv) (bxnames A)) false) hB (paths bool (lmem (bxname rv) (bxnames B)) false)
       (paths bxrows (lfilter bxrow (bxnhf (bxhoistq (bxR A rv B))) (bxR A rv B)) (lcat bxrow (lfilter bxrow (bxnhf (bxhoistq (bxR A rv B))) A) (lcons bxrow rv (bxQ A rv B)))))
   (lam A rv B hl hv hB (trans (bxfiltrv A rv B (bxhoistq (bxR A rv B)))
      (bxlifrv (lfilter bxrow (bxnhf (bxhoistq (bxR A rv B))) A) rv (bxQ A rv B) (bxhoistq (bxR A rv B)) (bxvnohs A rv B hl hv hB)))))
 (elq bxHsplit0 (pi A bxrows rv bxrow B bxrows hl (paths bool (bxlam rv) false)
       hv (paths bool (lmem (bxname rv) (bxnames A)) false) hB (paths bool (lmem (bxname rv) (bxnames B)) false)
       (paths bxrows (bxhoist (bxR A rv B)) (lcat bxrow (lfilter bxrow (bxhf (bxhoistq (bxR A rv B))) (bxR A rv B)) (lcat bxrow (lfilter bxrow (bxnhf (bxhoistq (bxR A rv B))) A) (lcons bxrow rv (bxQ A rv B))))))
   (lam A rv B hl hv hB (cong (lam w (lcat bxrow (lfilter bxrow (bxhf (bxhoistq (bxR A rv B))) (bxR A rv B)) w)) (bxnhfsplit A rv B hl hv hB))))
 (elq bxHassoc (pi A bxrows rv bxrow B bxrows
       (paths bxrows (lcat bxrow (lfilter bxrow (bxhf (bxhoistq (bxR A rv B))) (bxR A rv B)) (lcat bxrow (lfilter bxrow (bxnhf (bxhoistq (bxR A rv B))) A) (lcons bxrow rv (bxQ A rv B)))) (bxH A rv B)))
   (lam A rv B (sym (lcatassoc bxrow (lfilter bxrow (bxhf (bxhoistq (bxR A rv B))) (bxR A rv B))
              (lfilter bxrow (bxnhf (bxhoistq (bxR A rv B))) A) (lcons bxrow rv (bxQ A rv B))))))
 (elq bxHsplit (pi A bxrows rv bxrow B bxrows hl (paths bool (bxlam rv) false)
       hv (paths bool (lmem (bxname rv) (bxnames A)) false) hB (paths bool (lmem (bxname rv) (bxnames B)) false)
       (paths bxrows (bxhoist (bxR A rv B)) (bxH A rv B)))
   (lam A rv B hl hv hB (pathscomp0 bxrows (bxhoist (bxR A rv B))
     (lcat bxrow (lfilter bxrow (bxhf (bxhoistq (bxR A rv B))) (bxR A rv B)) (lcat bxrow (lfilter bxrow (bxnhf (bxhoistq (bxR A rv B))) A) (lcons bxrow rv (bxQ A rv B))))
     (bxH A rv B) (bxHsplit0 A rv B hl hv hB) (bxHassoc A rv B))))
 (elq bxvnoP (pi A bxrows rv bxrow B bxrows hl (paths bool (bxlam rv) false)
       hv (paths bool (lmem (bxname rv) (bxnames A)) false) hB (paths bool (lmem (bxname rv) (bxnames B)) false)
       (paths bool (lmem (bxname rv) (bxnames (bxP A rv B))) false))
   (lam A rv B hl hv hB
     (pathscomp0 bool (lmem (bxname rv) (bxnames (bxP A rv B))) (lmem (bxname rv) (lcat nat (bxnames (lfilter bxrow (bxhf (bxhoistq (bxR A rv B))) (bxR A rv B))) (bxnames (lfilter bxrow (bxnhf (bxhoistq (bxR A rv B))) A)))) false
       (maponpaths (list nat) bool (lam w (lmem (bxname rv) w)) (bxnames (bxP A rv B)) (lcat nat (bxnames (lfilter bxrow (bxhf (bxhoistq (bxR A rv B))) (bxR A rv B))) (bxnames (lfilter bxrow (bxnhf (bxhoistq (bxR A rv B))) A)))
         (lmapcat bxrow nat bxname (lfilter bxrow (bxhf (bxhoistq (bxR A rv B))) (bxR A rv B)) (lfilter bxrow (bxnhf (bxhoistq (bxR A rv B))) A)))
     (pathscomp0 bool (lmem (bxname rv) (lcat nat (bxnames (lfilter bxrow (bxhf (bxhoistq (bxR A rv B))) (bxR A rv B))) (bxnames (lfilter bxrow (bxnhf (bxhoistq (bxR A rv B))) A)))) (orb (lmem (bxname rv) (bxnames (lfilter bxrow (bxhf (bxhoistq (bxR A rv B))) (bxR A rv B)))) (lmem (bxname rv) (bxnames (lfilter bxrow (bxnhf (bxhoistq (bxR A rv B))) A)))) false
       (lmemcat (bxname rv) (bxnames (lfilter bxrow (bxhf (bxhoistq (bxR A rv B))) (bxR A rv B))) (bxnames (lfilter bxrow (bxnhf (bxhoistq (bxR A rv B))) A)))
       (orbfalse2 (lmem (bxname rv) (bxnames (lfilter bxrow (bxhf (bxhoistq (bxR A rv B))) (bxR A rv B)))) (lmem (bxname rv) (bxnames (lfilter bxrow (bxnhf (bxhoistq (bxR A rv B))) A)))
         (boolcontra (lmem (bxname rv) (bxnames (lfilter bxrow (bxhf (bxhoistq (bxR A rv B))) (bxR A rv B)))) (lmem (bxname rv) (bxhoistq (bxR A rv B)))
           (lam e (bxanyname1 (lam n (lmem n (bxhoistq (bxR A rv B)))) (bxR A rv B) (bxname rv)
             (bxnamefilt (bxhf (bxhoistq (bxR A rv B))) (bxR A rv B) (bxname rv) e))) (bxvnohs A rv B hl hv hB))
         (boolcontra (lmem (bxname rv) (bxnames (lfilter bxrow (bxnhf (bxhoistq (bxR A rv B))) A))) (lmem (bxname rv) (bxnames A))
           (lam e (bxanynames (bxnhf (bxhoistq (bxR A rv B))) A (bxname rv) (bxnamefilt (bxnhf (bxhoistq (bxR A rv B))) A (bxname rv) e))) hv))))))
 (elq bxlposH (pi A bxrows rv bxrow B bxrows hl (paths bool (bxlam rv) false)
       hv (paths bool (lmem (bxname rv) (bxnames A)) false) hB (paths bool (lmem (bxname rv) (bxnames B)) false)
       (paths nat (lpos (bxname rv) (bxnames (bxH A rv B))) (succ (llen bxrow (bxP A rv B)))))
   (lam A rv B hl hv hB
     (pathscomp0 nat (lpos (bxname rv) (bxnames (bxH A rv B))) (lpos (bxname rv) (lcat nat (bxnames (bxP A rv B)) (lcons nat (bxname rv) (bxnames (bxQ A rv B))))) (succ (llen bxrow (bxP A rv B)))
       (maponpaths (list nat) nat (lam w (lpos (bxname rv) w)) (bxnames (bxH A rv B)) (lcat nat (bxnames (bxP A rv B)) (lcons nat (bxname rv) (bxnames (bxQ A rv B))))
         (lmapcat bxrow nat bxname (bxP A rv B) (lcons bxrow rv (bxQ A rv B))))
     (pathscomp0 nat (lpos (bxname rv) (lcat nat (bxnames (bxP A rv B)) (lcons nat (bxname rv) (bxnames (bxQ A rv B))))) (succ (llen nat (bxnames (bxP A rv B)))) (succ (llen bxrow (bxP A rv B)))
       (lposcat (bxname rv) (bxnames (bxP A rv B)) (bxnames (bxQ A rv B)) (bxvnoP A rv B hl hv hB))
       (maponpaths nat nat (lam w (succ w)) (llen nat (bxnames (bxP A rv B))) (llen bxrow (bxP A rv B)) (llenmap bxrow nat bxname (bxP A rv B)))))))
)

; --- v boxes when reach's set at its row holds it, or its own row reads it. boxset decides on
; the hoisted rows, and those are P, rv, Q ---
(test
 (elq bxboxof (pi rs bxrows v nat hl (paths bool (bxlamq rs v) false)
       h (paths bool (orb (bxnear rs (bxnames rs) v) (lmem v (bxreach rs (bxnames rs)))) true) (paths bool (bxbox rs v) true))
   (lam rs v hl h (orbtrue2 (negb (natgtb 2 (lcount v (bxnames rs))))
     (andb (negb (bxlamq rs v)) (orb (bxnear rs (bxnames rs) v) (lmem v (bxreach rs (bxnames rs)))))
     (andbboth (negb (bxlamq rs v)) (orb (bxnear rs (bxnames rs) v) (lmem v (bxreach rs (bxnames rs))))
       (maponpaths bool bool (lam b (negb b)) (bxlamq rs v) false hl) h))))
 (elq bxnearof (pi rs bxrows nm (list nat) v nat hl (paths bool (bxlamq rs v) false) m nat
       hm (paths nat m (bxfirst rs (lam r d true) v)) h1 (paths bool (negb (nateqb m 0)) true) h2 (paths bool (natgtb m (lpos v nm)) false)
       (paths bool (bxnear rs nm v) true))
   (lam rs nm v (ifb (bxlamq rs v) (lam e hl (absurd (nopathstruetofalse hl)))
     (lam e hl m hm h1 h2 (transportf nat (lam w (paths bool (andb (negb (nateqb w 0)) (negb (natgtb w (lpos v nm)))) true))
       m (bxfirst rs (lam r d true) v) hm
       (andbboth (negb (nateqb m 0)) (negb (natgtb m (lpos v nm))) h1 (maponpaths bool bool (lam b (negb b)) (natgtb m (lpos v nm)) false h2)))))))
 (elq bxrdany (pi v nat ds (list bxrd) h (paths bool (lmem v (lmap bxrd nat (lam d (pr1 d)) ds)) true)
       (paths bool (lany bxrd (lam d (andb (nateqb v (pr1 d)) true)) ds) true))
   (lam v ds (ind ds (lam h h) (lam d t ih
     (ifb (nateqb v (pr1 d)) (lam e h rfl) (lam e h (ih h)))))))
 (elq bxlamqH (pi A bxrows rv bxrow B bxrows hl (paths bool (bxlam rv) false) hv (paths bool (lmem (bxname rv) (bxnames A)) false) hB (paths bool (lmem (bxname rv) (bxnames B)) false) (paths bool (bxlamq (bxH A rv B) (bxname rv)) false))
   (lam A rv B hl hv hB (pathscomp0 bool (bxlamq (bxH A rv B) (bxname rv)) (bxlam rv) false
     (bxlamqcat (bxP A rv B) rv (bxQ A rv B) (bxvnoP A rv B hl hv hB)) hl)))
 (elq bxreachH (pi A bxrows rv bxrow B bxrows hl (paths bool (bxlam rv) false) hv (paths bool (lmem (bxname rv) (bxnames A)) false) hB (paths bool (lmem (bxname rv) (bxnames B)) false) hT (paths bool (lmem (bxname rv) (bxsw (bxad (bxH A rv B)) (bxP A rv B) (lnil nat))) true)
       (paths bool (lmem (bxname rv) (bxreach (bxH A rv B) (bxnames (bxH A rv B)))) true))
   (lam A rv B hl hv hB hT
     (bxrwcat (bxad (bxH A rv B)) (bxnames (bxH A rv B)) (bxP A rv B) (lcons bxrow rv (bxQ A rv B)) (bxname rv) (lnil nat) 1
       (bxrwhead (bxad (bxH A rv B)) (bxnames (bxH A rv B)) rv (bxQ A rv B) (bxsw (bxad (bxH A rv B)) (bxP A rv B) (lnil nat)) (add (llen bxrow (bxP A rv B)) 1)
         (pathscomp0 bool (nateqb (lpos (bxname rv) (bxnames (bxH A rv B))) (add (llen bxrow (bxP A rv B)) 1)) (nateqb (succ (llen bxrow (bxP A rv B))) (add (llen bxrow (bxP A rv B)) 1)) true
           (maponpaths nat bool (lam w (nateqb w (add (llen bxrow (bxP A rv B)) 1))) (lpos (bxname rv) (bxnames (bxH A rv B))) (succ (llen bxrow (bxP A rv B))) (bxlposH A rv B hl hv hB))
           (pathscomp0 bool (nateqb (succ (llen bxrow (bxP A rv B))) (add (llen bxrow (bxP A rv B)) 1)) (nateqb (succ (llen bxrow (bxP A rv B))) (succ (llen bxrow (bxP A rv B)))) true
             (maponpaths nat bool (lam w (nateqb (succ (llen bxrow (bxP A rv B))) w)) (add (llen bxrow (bxP A rv B)) 1) (succ (llen bxrow (bxP A rv B))) (addone (llen bxrow (bxP A rv B))))
             (nateqbrefl (succ (llen bxrow (bxP A rv B))))))
         hT))))
 (elq bxnearH (pi A bxrows rv bxrow B bxrows hl (paths bool (bxlam rv) false) hv (paths bool (lmem (bxname rv) (bxnames A)) false) hB (paths bool (lmem (bxname rv) (bxnames B)) false) hr (paths bool (lmem (bxname rv) (bxrnames rv)) true)
       (paths bool (bxnear (bxH A rv B) (bxnames (bxH A rv B)) (bxname rv)) true))
   (lam A rv B hl hv hB hr
     (let q (bxfwcat (lam r d true) (bxname rv) (lcat bxrow (bxP A rv B) (lcons bxrow rv (lnil bxrow))) (bxQ A rv B) 1 rfl
              (pathscomp0 bool (bxfany (lam r d true) (bxname rv) (lcat bxrow (bxP A rv B) (lcons bxrow rv (lnil bxrow)))) (orb (bxfany (lam r d true) (bxname rv) (bxP A rv B)) (bxfany (lam r d true) (bxname rv) (lcons bxrow rv (lnil bxrow)))) true
                (lanycat bxrow (lam r (lany bxrd (lam d (andb (nateqb (bxname rv) (pr1 d)) true)) (bxreads r))) (bxP A rv B) (lcons bxrow rv (lnil bxrow)))
                (orbtrue2 (bxfany (lam r d true) (bxname rv) (bxP A rv B)) (bxfany (lam r d true) (bxname rv) (lcons bxrow rv (lnil bxrow)))
                  (orbtl (lany bxrd (lam d (andb (nateqb (bxname rv) (pr1 d)) true)) (bxreads rv)) false (bxrdany (bxname rv) (bxreads rv) hr)))))
     (bxnearof (bxH A rv B) (bxnames (bxH A rv B)) (bxname rv) (bxlamqH A rv B hl hv hB) (bxfw (lam r d true) (bxname rv) (lcat bxrow (lcat bxrow (bxP A rv B) (lcons bxrow rv (lnil bxrow))) (bxQ A rv B)) 1)
       (maponpaths bxrows nat (lam w (bxfw (lam r d true) (bxname rv) w 1)) (lcat bxrow (lcat bxrow (bxP A rv B) (lcons bxrow rv (lnil bxrow))) (bxQ A rv B)) (bxH A rv B) (lcatassoc bxrow (bxP A rv B) (lcons bxrow rv (lnil bxrow)) (bxQ A rv B)))
       (pr1 q)
       (natgtbnot (lpos (bxname rv) (bxnames (bxH A rv B))) (bxfw (lam r d true) (bxname rv) (lcat bxrow (lcat bxrow (bxP A rv B) (lcons bxrow rv (lnil bxrow))) (bxQ A rv B)) 1)
         (transportf nat (lam w (paths bool (natgtb w (bxfw (lam r d true) (bxname rv) (lcat bxrow (lcat bxrow (bxP A rv B) (lcons bxrow rv (lnil bxrow))) (bxQ A rv B)) 1)) true)) (add (llen bxrow (lcat bxrow (bxP A rv B) (lcons bxrow rv (lnil bxrow)))) 1) (succ (lpos (bxname rv) (bxnames (bxH A rv B))))
           (pathscomp0 nat (add (llen bxrow (lcat bxrow (bxP A rv B) (lcons bxrow rv (lnil bxrow)))) 1) (succ (succ (llen bxrow (bxP A rv B)))) (succ (lpos (bxname rv) (bxnames (bxH A rv B))))
             (pathscomp0 nat (add (llen bxrow (lcat bxrow (bxP A rv B) (lcons bxrow rv (lnil bxrow)))) 1) (succ (llen bxrow (lcat bxrow (bxP A rv B) (lcons bxrow rv (lnil bxrow))))) (succ (succ (llen bxrow (bxP A rv B))))
               (addone (llen bxrow (lcat bxrow (bxP A rv B) (lcons bxrow rv (lnil bxrow)))))
               (maponpaths nat nat (lam w (succ w)) (llen bxrow (lcat bxrow (bxP A rv B) (lcons bxrow rv (lnil bxrow)))) (succ (llen bxrow (bxP A rv B)))
                 (pathscomp0 nat (llen bxrow (lcat bxrow (bxP A rv B) (lcons bxrow rv (lnil bxrow)))) (add (llen bxrow (bxP A rv B)) 1) (succ (llen bxrow (bxP A rv B)))
                   (llencat bxrow (bxP A rv B) (lcons bxrow rv (lnil bxrow))) (addone (llen bxrow (bxP A rv B))))))
             (maponpaths nat nat (lam w (succ w)) (succ (llen bxrow (bxP A rv B))) (lpos (bxname rv) (bxnames (bxH A rv B))) (pathsinv0 nat (lpos (bxname rv) (bxnames (bxH A rv B))) (succ (llen bxrow (bxP A rv B))) (bxlposH A rv B hl hv hB))))
           (pr2 q)))))))
 (elq bxboxH (pi A bxrows rv bxrow B bxrows hl (paths bool (bxlam rv) false) hv (paths bool (lmem (bxname rv) (bxnames A)) false) hB (paths bool (lmem (bxname rv) (bxnames B)) false)
       h (paths bool (orb (bxnear (bxH A rv B) (bxnames (bxH A rv B)) (bxname rv)) (lmem (bxname rv) (bxreach (bxH A rv B) (bxnames (bxH A rv B))))) true)
       (paths bool (bxbox (bxhoist (bxR A rv B)) (bxname rv)) true))
   (lam A rv B hl hv hB h
     (transportf bxrows (lam w (paths bool (bxbox w (bxname rv)) true)) (bxH A rv B) (bxhoist (bxR A rv B))
       (pathsinv0 bxrows (bxhoist (bxR A rv B)) (bxH A rv B) (bxHsplit A rv B hl hv hB))
       (bxboxof (bxH A rv B) (bxname rv) (bxlamqH A rv B hl hv hB) h))))
 (elq bxboxT (pi A bxrows rv bxrow B bxrows hl (paths bool (bxlam rv) false) hv (paths bool (lmem (bxname rv) (bxnames A)) false) hB (paths bool (lmem (bxname rv) (bxnames B)) false) hT (paths bool (lmem (bxname rv) (bxsw (bxad (bxH A rv B)) (bxP A rv B) (lnil nat))) true)
       (paths bool (bxbox (bxhoist (bxR A rv B)) (bxname rv)) true))
   (lam A rv B hl hv hB hT (bxboxH A rv B hl hv hB
     (orbtrue2 (bxnear (bxH A rv B) (bxnames (bxH A rv B)) (bxname rv)) (lmem (bxname rv) (bxreach (bxH A rv B) (bxnames (bxH A rv B)))) (bxreachH A rv B hl hv hB hT)))))
 (elq bxboxN (pi A bxrows rv bxrow B bxrows hl (paths bool (bxlam rv) false) hv (paths bool (lmem (bxname rv) (bxnames A)) false) hB (paths bool (lmem (bxname rv) (bxnames B)) false) hr (paths bool (lmem (bxname rv) (bxrnames rv)) true)
       (paths bool (bxbox (bxhoist (bxR A rv B)) (bxname rv)) true))
   (lam A rv B hl hv hB hr (bxboxH A rv B hl hv hB
     (orbtl (bxnear (bxH A rv B) (bxnames (bxH A rv B)) (bxname rv)) (lmem (bxname rv) (bxreach (bxH A rv B) (bxnames (bxH A rv B)))) (bxnearH A rv B hl hv hB hr))))))

; --- reach's set at v's row: it holds every read of A, and is closed under every row's reads ---
(test
 (elq orbcase (pi a bool b bool c bool h (paths bool (orb a b) true)
       f (pi e (paths bool a true) (paths bool c true)) g (pi e (paths bool b true) (paths bool c true)) (paths bool c true))
   (lam a b c (ifb a (lam e h f g (f rfl)) (lam e h f g (g h)))))
 (elq bxrallL (pi z nat X bxrows Y bxrows h (paths bool (lmem z (bxrall X)) true) (paths bool (lmem z (bxrall (lcat bxrow X Y))) true))
   (lam z X Y h (trans (bxrallcat z X Y) (orbtl (lmem z (bxrall X)) (lmem z (bxrall Y)) h))))
 (elq bxrallR (pi z nat X bxrows Y bxrows h (paths bool (lmem z (bxrall Y)) true) (paths bool (lmem z (bxrall (lcat bxrow X Y))) true))
   (lam z X Y h (trans (bxrallcat z X Y) (orbtrue2 (lmem z (bxrall X)) (lmem z (bxrall Y)) h))))
 (elq bxrallto (pi z nat X bxrows h (paths bool (lmem z (bxrall X)) true) (paths bool (lany bxrow (lam r (lmem z (bxrnames r))) X) true))
   (lam z X h (trans (sym (bxrallany z X)) h)))
 (elq bxrallfrom (pi z nat X bxrows h (paths bool (lany bxrow (lam r (lmem z (bxrnames r))) X) true) (paths bool (lmem z (bxrall X)) true))
   (lam z X h (trans (bxrallany z X) h)))
 (elq bxPA (pi A bxrows rv bxrow B bxrows z nat h (paths bool (lmem z (bxrall A)) true) (paths bool (lmem z (bxrall (bxP A rv B))) true))
   (lam A rv B z h (orbcase (lany bxrow (lam r (lmem z (bxrnames r))) (lfilter bxrow (bxhf (bxhoistq (bxR A rv B))) A)) (lany bxrow (lam r (lmem z (bxrnames r))) (lfilter bxrow (bxnhf (bxhoistq (bxR A rv B))) A)) (lmem z (bxrall (bxP A rv B)))
     (pathscomp0 bool (orb (lany bxrow (lam r (lmem z (bxrnames r))) (lfilter bxrow (bxhf (bxhoistq (bxR A rv B))) A)) (lany bxrow (lam r (lmem z (bxrnames r))) (lfilter bxrow (bxnhf (bxhoistq (bxR A rv B))) A))) (lany bxrow (lam r (lmem z (bxrnames r))) A) true
       (lanysplit bxrow (lam r (lmem z (bxrnames r))) (bxhf (bxhoistq (bxR A rv B))) A) (bxrallto z A h))
     (lam e (bxrallL z (lfilter bxrow (bxhf (bxhoistq (bxR A rv B))) (bxR A rv B)) (lfilter bxrow (bxnhf (bxhoistq (bxR A rv B))) A)
       (transportf bxrows (lam w (paths bool (lmem z (bxrall w)) true)) (lcat bxrow (lfilter bxrow (bxhf (bxhoistq (bxR A rv B))) A) (lfilter bxrow (bxhf (bxhoistq (bxR A rv B))) (lcons bxrow rv B))) (lfilter bxrow (bxhf (bxhoistq (bxR A rv B))) (bxR A rv B))
         (pathsinv0 bxrows (lfilter bxrow (bxhf (bxhoistq (bxR A rv B))) (bxR A rv B)) (lcat bxrow (lfilter bxrow (bxhf (bxhoistq (bxR A rv B))) A) (lfilter bxrow (bxhf (bxhoistq (bxR A rv B))) (lcons bxrow rv B))) (lfiltercat bxrow (bxhf (bxhoistq (bxR A rv B))) A (lcons bxrow rv B)))
         (bxrallL z (lfilter bxrow (bxhf (bxhoistq (bxR A rv B))) A) (lfilter bxrow (bxhf (bxhoistq (bxR A rv B))) (lcons bxrow rv B)) (bxrallfrom z (lfilter bxrow (bxhf (bxhoistq (bxR A rv B))) A) e)))))
     (lam e (bxrallR z (lfilter bxrow (bxhf (bxhoistq (bxR A rv B))) (bxR A rv B)) (lfilter bxrow (bxnhf (bxhoistq (bxR A rv B))) A) (bxrallfrom z (lfilter bxrow (bxnhf (bxhoistq (bxR A rv B))) A) e))))))
 (elq bxTA (pi A bxrows rv bxrow B bxrows (lsubnz (bxrall A) (bxsw (bxad (bxH A rv B)) (bxP A rv B) (lnil nat))))
   (lam A rv B z h hz ((pr1 (pr2 (bxswok (bxH A rv B) (bxP A rv B) (lnil nat)))) z (bxPA A rv B z h) hz)))
 (elq bxanyhoist (pi rs bxrows y nat z nat h (paths bool (lmem z (bxanyname rs y)) true)
       (paths bool (lmem z (bxanyname (bxhoist rs) y)) true))
   (lam rs y z h (pathscomp0 bool (lmem z (bxanyname (bxhoist rs) y)) (lany bxrow (lam r (andb (nateqb y (bxname r)) (lmem z (bxrnames r)))) (bxhoist rs)) true
     (bxanymem (bxhoist rs) y z)
     (pathscomp0 bool (lany bxrow (lam r (andb (nateqb y (bxname r)) (lmem z (bxrnames r)))) (bxhoist rs))
       (orb (lany bxrow (lam r (andb (nateqb y (bxname r)) (lmem z (bxrnames r)))) (lfilter bxrow (bxhf (bxhoistq rs)) rs)) (lany bxrow (lam r (andb (nateqb y (bxname r)) (lmem z (bxrnames r)))) (lfilter bxrow (bxnhf (bxhoistq rs)) rs))) true
       (lanycat bxrow (lam r (andb (nateqb y (bxname r)) (lmem z (bxrnames r)))) (lfilter bxrow (bxhf (bxhoistq rs)) rs) (lfilter bxrow (bxnhf (bxhoistq rs)) rs))
       (pathscomp0 bool (orb (lany bxrow (lam r (andb (nateqb y (bxname r)) (lmem z (bxrnames r)))) (lfilter bxrow (bxhf (bxhoistq rs)) rs)) (lany bxrow (lam r (andb (nateqb y (bxname r)) (lmem z (bxrnames r)))) (lfilter bxrow (bxnhf (bxhoistq rs)) rs)))
         (lany bxrow (lam r (andb (nateqb y (bxname r)) (lmem z (bxrnames r)))) rs) true
         (lanysplit bxrow (lam r (andb (nateqb y (bxname r)) (lmem z (bxrnames r)))) (bxhf (bxhoistq rs)) rs)
         (trans (sym (bxanymem rs y z)) h))))))
 (elq bxTclosed (pi A bxrows rv bxrow B bxrows hl (paths bool (bxlam rv) false) hv (paths bool (lmem (bxname rv) (bxnames A)) false) hB (paths bool (lmem (bxname rv) (bxnames B)) false) y nat hy (paths bool (lmem y (bxsw (bxad (bxH A rv B)) (bxP A rv B) (lnil nat))) true) hz (paths bool (nateqb y 0) false)
       (lsubnz (bxanyname (bxR A rv B) y) (bxsw (bxad (bxH A rv B)) (bxP A rv B) (lnil nat))))
   (lam A rv B hl hv hB y hy hz z h hz2
     ((pr2 (pr2 (bxswok (bxH A rv B) (bxP A rv B) (lnil nat)))) y hy rfl hz z
       (transportf bxrows (lam w (paths bool (lmem z (bxanyname w y)) true)) (bxhoist (bxR A rv B)) (bxH A rv B) (bxHsplit A rv B hl hv hB)
         (bxanyhoist (bxR A rv B) y z h))
       hz2)))
 ; a lambda bound once that v's row reads: its row's reads lie in reach's set at v
 (elq impl3 (pi c bool M bool L bool h bool hp (paths bool (orb (negb c) M) true)
       hq (paths bool (orb (negb h) L) true) f (pi e (paths bool M true) (paths bool h true)) (paths bool (orb (negb c) L) true))
   (lam c M L h (ifb c
     (lam e hp (ifb h (lam e2 hq f hq) (lam e2 hq f (absurd (nopathsfalsetotrue (f hp))))))
     (lam e hp hq f rfl))))
 (elq bxvstep (pi rs bxrows r bxrow s (list nat) hl (paths bool (bxlam r) false)
       (lsubnz (bxrnames r) (bool_rect (lam q (list nat)) s (lfoldl nat (list nat) (bxad rs) s (bxrnames r)) (bxlam r))))
   (lam rs r s (ifb (bxlam r) (lam e hl (absurd (nopathstruetofalse hl)))
     (lam e hl (pr1 (pr2 (bxrowok rs s (bxrnames r))))))))
 (elq bxS1 (pi A bxrows rv bxrow B bxrows hl (paths bool (bxlam rv) false) hv (paths bool (lmem (bxname rv) (bxnames A)) false) hB (paths bool (lmem (bxname rv) (bxnames B)) false) (lsubnz (bxrnames rv) (bxhs (bxad (bxR A rv B)) (lcat bxrow A (lcons bxrow rv (lnil bxrow))) (lnil nat))))
   (lam A rv B hl hv hB (transportf (list nat) (lam w (lsubnz (bxrnames rv) w))
     (lfoldl bxrow (list nat) (lam s r (bool_rect (lam q (list nat)) s (lfoldl nat (list nat) (bxad (bxR A rv B)) s (bxrnames r)) (bxlam r))) (lfoldl bxrow (list nat) (lam s r (bool_rect (lam q (list nat)) s (lfoldl nat (list nat) (bxad (bxR A rv B)) s (bxrnames r)) (bxlam r))) (lnil nat) A) (lcons bxrow rv (lnil bxrow))) (bxhs (bxad (bxR A rv B)) (lcat bxrow A (lcons bxrow rv (lnil bxrow))) (lnil nat))
     (pathsinv0 (list nat) (bxhs (bxad (bxR A rv B)) (lcat bxrow A (lcons bxrow rv (lnil bxrow))) (lnil nat)) (lfoldl bxrow (list nat) (lam s r (bool_rect (lam q (list nat)) s (lfoldl nat (list nat) (bxad (bxR A rv B)) s (bxrnames r)) (bxlam r))) (lfoldl bxrow (list nat) (lam s r (bool_rect (lam q (list nat)) s (lfoldl nat (list nat) (bxad (bxR A rv B)) s (bxrnames r)) (bxlam r))) (lnil nat) A) (lcons bxrow rv (lnil bxrow)))
       (lfoldlcat bxrow (list nat) (lam s r (bool_rect (lam q (list nat)) s (lfoldl nat (list nat) (bxad (bxR A rv B)) s (bxrnames r)) (bxlam r))) A (lcons bxrow rv (lnil bxrow)) (lnil nat)))
     (bxvstep (bxR A rv B) rv (bxhs (bxad (bxR A rv B)) A (lnil nat)) hl))))
 (elq bxhwB (pi A bxrows rv bxrow B bxrows z nat h (paths bool (lmem z (bxhw (bxad (bxR A rv B)) (bxnames (bxR A rv B)) B (bxhs (bxad (bxR A rv B)) (lcat bxrow A (lcons bxrow rv (lnil bxrow))) (lnil nat)))) true) (paths bool (lmem z (bxhoistq (bxR A rv B))) true))
   (lam A rv B z h (transportf bxrows (lam w (paths bool (lmem z (bxhw (bxad (bxR A rv B)) (bxnames (bxR A rv B)) w (lnil nat))) true))
     (lcat bxrow (lcat bxrow A (lcons bxrow rv (lnil bxrow))) B) (bxR A rv B) (lcatassoc bxrow A (lcons bxrow rv (lnil bxrow)) B)
     (bxhwcat (bxad (bxR A rv B)) (bxnames (bxR A rv B)) (lcat bxrow A (lcons bxrow rv (lnil bxrow))) B z (lnil nat) h))))
 (elq bxlallB (pi p (pi x bxrow bool) A bxrows rv bxrow B bxrows h (paths bool (lall bxrow p (lcat bxrow A (lcons bxrow rv B))) true)
       (paths bool (lall bxrow p B) true))
   (lam p A rv B h (andbtruer (p rv) (lall bxrow p B)
     (andbtruer (lall bxrow p A) (lall bxrow p (lcons bxrow rv B)) (trans (sym (lallcat bxrow p A (lcons bxrow rv B))) h)))))
 (elq bxTlam (pi A bxrows rv bxrow B bxrows hl (paths bool (bxlam rv) false) hv (paths bool (lmem (bxname rv) (bxnames A)) false) hB (paths bool (lmem (bxname rv) (bxnames B)) false) (paths bool (lall bxrow (lam x (orb (negb (bxhc (bxnames (bxR A rv B)) (bxrnames rv) x)) (lsubb (bxrnames x) (bxsw (bxad (bxH A rv B)) (bxP A rv B) (lnil nat))))) B) true))
   (lam A rv B hl hv hB
     (lallzip bxrow (lam x (orb (negb (bxhc (bxnames (bxR A rv B)) (bxrnames rv) x)) (lmem (bxname x) (bxhw (bxad (bxR A rv B)) (bxnames (bxR A rv B)) B (bxhs (bxad (bxR A rv B)) (lcat bxrow A (lcons bxrow rv (lnil bxrow))) (lnil nat)))))) (lam x (orb (negb (bxhf (bxhoistq (bxR A rv B)) x)) (lsubb (bxrnames x) (bxsw (bxad (bxH A rv B)) (bxP A rv B) (lnil nat))))) (lam x (orb (negb (bxhc (bxnames (bxR A rv B)) (bxrnames rv) x)) (lsubb (bxrnames x) (bxsw (bxad (bxH A rv B)) (bxP A rv B) (lnil nat)))))
       (lam x hp hq (impl3 (bxhc (bxnames (bxR A rv B)) (bxrnames rv) x) (lmem (bxname x) (bxhw (bxad (bxR A rv B)) (bxnames (bxR A rv B)) B (bxhs (bxad (bxR A rv B)) (lcat bxrow A (lcons bxrow rv (lnil bxrow))) (lnil nat)))) (lsubb (bxrnames x) (bxsw (bxad (bxH A rv B)) (bxP A rv B) (lnil nat))) (bxhf (bxhoistq (bxR A rv B)) x)
         hp hq (lam hm (bxhwB A rv B (bxname x) hm))))
       B
       (bxhwrow (bxR A rv B) (bxrnames rv) B (bxhs (bxad (bxR A rv B)) (lcat bxrow A (lcons bxrow rv (lnil bxrow))) (lnil nat)) (bxS1 A rv B hl hv hB))
       (bxlallB (lam x (orb (negb (bxhf (bxhoistq (bxR A rv B)) x)) (lsubb (bxrnames x) (bxsw (bxad (bxH A rv B)) (bxP A rv B) (lnil nat))))) A rv B
         (bxrallrow (bxhf (bxhoistq (bxR A rv B))) (bxR A rv B) (bxsw (bxad (bxH A rv B)) (bxP A rv B) (lnil nat))
           (lam z h hz ((pr1 (pr2 (bxswok (bxH A rv B) (bxP A rv B) (lnil nat)))) z (bxrallL z (lfilter bxrow (bxhf (bxhoistq (bxR A rv B))) (bxR A rv B)) (lfilter bxrow (bxnhf (bxhoistq (bxR A rv B))) A) h) hz)))))))
)
