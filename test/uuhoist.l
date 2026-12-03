; test/uuhoist.l -- what the hoist's order gives the soundness law (test/uusound.l): for a value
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
