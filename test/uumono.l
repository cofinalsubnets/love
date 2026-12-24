; test/uumono.l -- the monadic factoring (src/boot/prel.l's monofactor) as uu terms: a glued run
; of n bytes cut into rows of the monadic table, right to left, longest first. hit a b says
; bytes [a, b) spell a row; a span is [a b]; the answer is [ok spans], spans leftmost first.
; it reads test/uubox.l's natgtbsq, so it runs after it

(test
 (defn mfsp UU (total2 a nat nat))
 (defn mfr UU (total2 ok bool (list mfsp)))
 ; from a up to j, the first start whose span is a row and whose left part factors; c is
 ; fuel, j - a when called
 (defn mftry (pi hit (pi a nat b nat bool) sub (pi j nat acc (list mfsp) mfr)
                 j nat acc (list mfsp) c nat a nat mfr)
   (lam hit sub j acc c (nat_rect (lam q (pi a nat mfr))
     (lam a (tpair false acc))
     (lam c2 ih (lam a (bool_rect (lam q mfr)
       (let r (sub a (lcons mfsp (tpair a j) acc)) (bool_rect (lam q mfr) r (ih (succ a)) (pr1 r)))
       (ih (succ a))
       (andb (natgtb j a) (hit a j)))))
     c)))
 ; bytes [0, j) cut onto acc; fuel f, enough when it is j
 (defn mfgo (pi hit (pi a nat b nat bool) f nat j nat acc (list mfsp) mfr)
   (lam hit f (nat_rect (lam q (pi j nat acc (list mfsp) mfr))
     (lam j acc (tpair (nateqb j 0) acc))
     (lam g ih (lam j acc (bool_rect (lam q mfr) (tpair true acc) (mftry hit ih j acc j 0) (nateqb j 0))))
     f)))
 (defn mfac (pi hit (pi a nat b nat bool) n nat mfr) (lam hit n (mfgo hit n n (lnil mfsp))))
 ; spans leftmost first, from i to j, each a row
 (defn mfseg (pi hit (pi a nat b nat bool) i nat l (list mfsp) j nat bool)
   (lam hit i l j (lrec mfsp (lam q (pi i nat bool))
     (lam i (nateqb i j))
     (lam s t ih (lam i (andb (nateqb (pr1 s) i) (andb (natgtb (pr2 s) i) (andb (hit i (pr2 s)) (ih (pr2 s)))))))
     l i)))
 ; spans rightmost first, from 0 to j, each a row: a factoring, read the other way
 (defn mfrseg (pi hit (pi a nat b nat bool) l (list mfsp) j nat bool)
   (lam hit l (lrec mfsp (lam q (pi j nat bool))
     (lam j (nateqb j 0))
     (lam s t ih (lam j (andb (nateqb (pr2 s) j) (andb (natgtb j (pr1 s)) (andb (hit (pr1 s) j) (ih (pr1 s)))))))
     l))))

; rows "a" "ab" "b" "c" factor "abc" (bytes 0..3), and the empty run factors; with no rows "ab" does not
(: H '(lam a (lam b (orb (andb (nateqb a 0) (orb (nateqb b 1) (nateqb b 2)))
                       (orb (andb (nateqb a 1) (nateqb b 2)) (andb (nateqb a 2) (nateqb b 3))))))
 (test ((vof 0 ['pr1 ['mfac H 3]]) = 'true)
       ((vof 0 ['pr1 ['mfac H 0]]) = 'true)
       ((vof 0 ['pr1 ['mfac '(lam a (lam b false)) 2]]) = 'false)))

; --- the order and the bools the proofs need ---
(test
 (elq mfandb (pi a bool b bool ha (paths bool a true) hb (paths bool b true) (paths bool (andb a b) true))
   (lam a b (ifb a (lam e ha hb hb) (lam e ha hb (absurd (nopathsfalsetotrue ha))))))
 (elq natgtbirr (pi n nat (paths bool (natgtb n n) false)) (lam n (nind n rfl (lam j ih ih))))
 (elq natgt1 (pi j nat h (paths bool (natgtb 1 j) true) (paths bool (nateqb j 0) true))
   (lam j (nind j (lam h rfl) (lam j2 ih (lam h (absurd (nopathsfalsetotrue h)))))))
 ; a <= b and a != b, so a < b
 (elq natleneq (pi b nat a nat h (paths bool (natgtb (succ b) a) true) e (paths bool (nateqb a b) false)
       (paths bool (natgtb b a) true))
   (lam b (nind b
     (lam a (nind a (lam h e (absurd (nopathstruetofalse e))) (lam a2 ih2 (lam h e (absurd (nopathsfalsetotrue h))))))
     (lam b2 ih (lam a (nind a (lam h e rfl) (lam a2 ih2 (lam h e (ih a2 h e))))))))))

; --- sound: an answer that says ok is a factoring, spans leftmost first ---
(test
 (elq mftrysound (pi hit (pi a nat b nat bool) sub (pi j nat acc (list mfsp) mfr) n nat
       S (pi a nat acc2 (list mfsp) hs (paths bool (mfseg hit a acc2 n) true) ho (paths bool (pr1 (sub a acc2)) true)
          (paths bool (mfseg hit 0 (pr2 (sub a acc2)) n) true))
       j nat acc (list mfsp) hs (paths bool (mfseg hit j acc n) true)
       c nat a nat ho (paths bool (pr1 (mftry hit sub j acc c a)) true)
       (paths bool (mfseg hit 0 (pr2 (mftry hit sub j acc c a)) n) true))
   (lam hit sub n S j acc hs c (nind c
     (lam a ho (absurd (nopathsfalsetotrue ho)))
     (lam c2 ih (lam a (ifb (andb (natgtb j a) (hit a j))
       (lam eg (ifb (pr1 (sub a (lcons mfsp (tpair a j) acc)))
         (lam er ho (S a (lcons mfsp (tpair a j) acc)
           (mfandb _ _ (nateqbrefl a) (mfandb _ _ (andbtruel _ _ eg) (mfandb _ _ (andbtruer _ _ eg) hs))) er))
         (lam er ho (ih (succ a) ho))))
       (lam eg ho (ih (succ a) ho))))))))
 (elq mfsound (pi hit (pi a nat b nat bool) f nat j nat acc (list mfsp) n nat hs (paths bool (mfseg hit j acc n) true)
       ho (paths bool (pr1 (mfgo hit f j acc)) true) (paths bool (mfseg hit 0 (pr2 (mfgo hit f j acc)) n) true))
   (lam hit f (nind f
     (lam j acc n hs ho (nateqbat (lam w (paths bool (mfseg hit w acc n) true)) 0 j (trans (nateqbsymm 0 j) ho) hs))
     (lam g ih (lam j acc n hs (ifb (nateqb j 0)
       (lam e ho (nateqbat (lam w (paths bool (mfseg hit w acc n) true)) 0 j (trans (nateqbsymm 0 j) e) hs))
       (lam e ho (mftrysound hit (mfgo hit g) n (lam a acc2 hs2 ho2 (ih a acc2 n hs2 ho2)) j acc hs j 0 ho))))))))
 (elq mfacsound (pi hit (pi a nat b nat bool) n nat ho (paths bool (pr1 (mfac hit n)) true)
       (paths bool (mfseg hit 0 (pr2 (mfac hit n)) n) true))
   (lam hit n ho (mfsound hit n n (lnil mfsp) n (nateqbrefl n) ho))))

; --- complete: when some factoring exists the answer says ok ---
(test
 ; the try from a reaches b, a row whose left part factors, unless an earlier start answers first
 (elq mftryc (pi hit (pi a nat b nat bool) sub (pi j nat acc (list mfsp) mfr) j nat acc (list mfsp) b nat
       hj (paths bool (natgtb j b) true) hh (paths bool (hit b j) true)
       hs (pi acc2 (list mfsp) (paths bool (pr1 (sub b acc2)) true))
       c nat a nat hle (paths bool (natgtb (succ b) a) true) hlt (paths bool (natgtb (add a c) b) true)
       (paths bool (pr1 (mftry hit sub j acc c a)) true))
   (lam hit sub j acc b hj hh hs c (nind c
     (lam a hle hlt (absurd (nopathstruetofalse
       (trans (sym (natgtbsq b a b hle (rw (natplusr0 a) hlt))) (natgtbirr b)))))
     (lam c2 ih (lam a hle hlt (ifb (nateqb a b)
       (lam ea (nateqbat (lam w (paths bool (pr1 (mftry hit sub j acc (succ c2) w)) true)) a b ea
         (ifb (andb (natgtb j b) (hit b j))
           (lam eg (ifb (pr1 (sub b (lcons mfsp (tpair b j) acc)))
             (lam er er)
             (lam er (absurd (nopathsfalsetotrue (trans (sym er) (hs (lcons mfsp (tpair b j) acc))))))))
           (lam eg (absurd (nopathsfalsetotrue (trans (sym eg) (mfandb _ _ hj hh))))))))
       (lam ea
         (ifb (andb (natgtb j a) (hit a j))
           (lam eg (ifb (pr1 (sub a (lcons mfsp (tpair a j) acc)))
             (lam er er)
             (lam er (ih (succ a) (natleneq b a hle ea) (transportf nat (lam w (paths bool (natgtb w b) true)) (add a (succ c2)) (add (succ a) c2) (natplusnsm a c2) hlt)))))
           (lam eg (ih (succ a) (natleneq b a hle ea) (transportf nat (lam w (paths bool (natgtb w b) true)) (add a (succ c2)) (add (succ a) c2) (natplusnsm a c2) hlt))))))))))))
 (elq mfcomplete (pi hit (pi a nat b nat bool) f nat j nat l (list mfsp) hl (paths bool (mfrseg hit l j) true)
       hf (paths bool (natgtb (succ f) j) true) acc (list mfsp) (paths bool (pr1 (mfgo hit f j acc)) true))
   (lam hit f (nind f
     (lam j l hl hf acc (natgt1 j hf))
     (lam g ih (lam j l (ind l
       (lam hl hf acc (ifb (nateqb j 0) (lam e rfl) (lam e (absurd (nopathsfalsetotrue (trans (sym e) hl))))))
       (lam s t ih2 (lam hl hf acc (ifb (nateqb j 0)
         (lam e rfl)
         (lam e (mftryc hit (mfgo hit g) j acc (pr1 s)
           (andbtruel _ _ (andbtruer _ _ hl))
           (andbtruel _ _ (andbtruer _ _ (andbtruer _ _ hl)))
           (lam acc2 (ih (pr1 s) t (andbtruer _ _ (andbtruer _ _ (andbtruer _ _ hl)))
                       (natgtbsq (succ g) j (pr1 s) hf (andbtruel _ _ (andbtruer _ _ hl))) acc2))
           j 0 rfl (andbtruel _ _ (andbtruer _ _ hl)))))))))))))
 (elq mfaccomplete (pi hit (pi a nat b nat bool) n nat l (list mfsp) hl (paths bool (mfrseg hit l n) true)
       (paths bool (pr1 (mfac hit n)) true))
   (lam hit n l hl (mfcomplete hit n n l hl (natgthsnn n) (lnil mfsp))))
