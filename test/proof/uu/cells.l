; test/proof/uu/cells.l -- what boxset leaves out needs no cell: love builds a closure from its
; imports, copying an unboxed value then (ev.l's ale), so a name without a cell is a slot copied
; at each closure's construction. run as love runs a `:`, hoisted, with the values bound once
; that bxset leaves out copied so, it answers as with a cell for every name

; --- the run with a set of names copied into each closure as it is built ---
(test
 ; the closure's bindings: each name of C a fresh slot holding what its slot holds now
 (defn sdsnap (pi C (list nat) e (list sdbnd) s (list sdslot) (total2 e2 (list sdbnd) (list sdslot)))
   (lam C e s (lrec sdbnd (lam q (total2 e2 (list sdbnd) (list sdslot))) (tpair (lnil sdbnd) s)
     (lam p t ih (bool_rect (lam q (total2 e2 (list sdbnd) (list sdslot)))
       (tpair (lcons sdbnd (tpair (pr1 p) (llen sdslot (pr2 ih))) (pr1 ih)) (sdnew (pr2 ih) (sdget (pr2 ih) (pr2 p))))
       (tpair (lcons sdbnd p (pr1 ih)) (pr2 ih))
       (lmem (pr1 p) C)))
     e)))
 ; sdgo, but a lambda copies C's slots
 (defn sdgoc (pi C (list nat) o bool k nat s (list sdslot) e (list sdbnd) t sdtm sdres)
   (lam C o k (nat_rect (lam q (pi s (list sdslot) e (list sdbnd) t sdtm sdres))
     (lam s e t sdfuel)
     (lam j go (lam s e t (sdtm_rect (lam q sdres)
       (lam n (nat_rect (lam q sdres) (sdmiss n) (lam l r (sdrdl (succ (llen sdslot s)) s n l)) (sdlook e n)))
       (sdok (sdvnum false) s)
       (lam x b B (let p (sdsnap C e s) (sdok (sdclo (pr1 p) x b) (pr2 p))))
       (lam f F a A (bool_rect (lam q sdres)
         (sdbind (go s e f) (lam vf s1 (sdbind (go s1 e a) (lam va s2 (sdcall go vf va s2)))))
         (sdbind (go s e a) (lam va s1 (sdbind (go s1 e f) (lam vf s2 (sdcall go vf va s2)))))
         o))
       (lam r R (let p (sdenter e e s (lnil nat) (sdnames r)) (go (sdpre (pr1 p) (sdnames r) r (pr2 p)) (pr1 p) r)))
       (lam n v V r R (sdbind (go s e v) (lam w s1 (go (sdset s1 (npred (sdlook e n)) (sdfull w)) e r))))
       (lam b B (go s e b))
       t)))
     k)))
 ; sdrunh over sdgoc
 (defn sdrunhc (pi C (list nat) o bool k nat t sdtm sdres)
   (lam C o k t (nat_rect (lam q sdres) sdfuel
     (lam j ih (sdtm_rect (lam q sdres)
       (lam n (sdgoc C o (succ j) (lnil sdslot) (lnil sdbnd) t)) (sdgoc C o (succ j) (lnil sdslot) (lnil sdbnd) t)
       (lam x b B (sdgoc C o (succ j) (lnil sdslot) (lnil sdbnd) t)) (lam f F a A (sdgoc C o (succ j) (lnil sdslot) (lnil sdbnd) t))
       (lam r R (let p (sdenter (lnil sdbnd) (lnil sdbnd) (lnil sdslot) (lnil nat) (sdnames r)) (sdgoc C o j (pr2 p) (pr1 p) (sdhoist r))))
       (lam n v V r R (sdgoc C o (succ j) (lnil sdslot) (lnil sdbnd) t)) (lam b B (sdgoc C o (succ j) (lnil sdslot) (lnil sdbnd) t)) t))
     k)))
 ; a value row's name, bound once
 (defn sdvonce (pi r sdtm n nat bool)
   (lam r n (andb (nateqb (lcount n (sdnames r)) 1) (negb (bxlamq (sdbx r) (succ n))))))
 ; the names love binds without a cell: values bound once that bxset leaves out
 (defn sdcset (pi r sdtm (list nat))
   (lam r (lfilter nat (lam n (andb (sdvonce r n) (negb (lmem (succ n) (bxset (bxhoist (sdbx r))))))) (sdnames r))))
 (defn sdtopc (pi t sdtm (list nat))
   (lam t (sdtm_rect (lam q (list nat)) (lam n (lnil nat)) (lnil nat) (lam x b B (lnil nat)) (lam f F a A (lnil nat))
     (lam r R (sdcset r)) (lam n v V r R (lnil nat)) (lam b B (lnil nat)) t)))
 (defn sdrunhb (pi o bool k nat t sdtm sdres) (lam o k t (sdrunhc (sdtopc t) o k t)))
 ; every value bound once copied, boxset or not: the control a cell is wanted against
 (defn sdtopall (pi t sdtm (list nat))
   (lam t (sdtm_rect (lam q (list nat)) (lam n (lnil nat)) (lnil nat) (lam x b B (lnil nat)) (lam f F a A (lnil nat))
     (lam r R (lfilter nat (sdvonce r) (sdnames r))) (lam n v V r R (lnil nat)) (lam b B (lnil nat)) t)))
 (defn sdrunha (pi o bool k nat t sdtm sdres) (lam o k t (sdrunhc (sdtopall t) o k t))))

; --- laid: the copying run against the cells run, on the seeded lets ---
(: (cl-dec r) (r @ ('in 'sdok ('in 'sdvnum b) _) ['ok (b == 'true ? 1 0)] ('in 'sdok _ _) ['ok 'fn]
                   ('in 'sdmiss n) ['missing n] 'fuel)
   cl-h (sd-uu 'sdrunh) cl-b (sd-uu 'sdrunhb) cl-a (sd-uu 'sdrunha)
   (cl-run g o f) (cl-dec (g o 300 (sd-val f)))
   ; a value read by a closure built before its row: copied, it reads empty
   cl-ex '(: qf (\ qx qa) qa 0 (qf 0))
   _ (test (['ok 0] = cl-run cl-h 'true cl-ex) (['ok 0] = cl-run cl-b 'true cl-ex)
           (['missing 0] = cl-run cl-a 'true cl-ex))
   ; flat lets whose rows build closures over their siblings, and a body calling every name, so
   ; a closure built before a row it reads runs after it
   (cl-gen seed n)
   (: (nx x) ((x * 1103515245 + 12345) % 2147483648)
      (r x k) ((x // 65536) % k)
      (sym x) ('(qa qb qc qf qg) (r x 5))
      (val x) (: y (nx x) k (r x 5)
                (? (k == 0) 0 (k == 1) (sym y) (k == 2) ['\ 'qx (sym y)] (k == 3) ['\ 'qx [(sym y) 0]] [(sym y) 0]))
      (rows x m a) (m == 0 ? [x a] (: y (nx x) (rows (nx y) (m - 1) (a + [(sym y) (val y)]))))
      (one x) (rows x (2 + r x 4) () @ [w rs] [w (': . rs + [(foldr (v \ b \ [[0 [v 0]] b]) 0 (er-hs rs))])])
      (go x m a) (m == 0 ? a (one x @ [w f] (go w (m - 1) (f . a))))
    (go seed n ()))
   ls (sd-gen 11 30 + cl-gen 13 600)
   (both g f) (map (o \ cl-run g o f) '(true false))
   run (filter (f \ !(elem 'fuel (both cl-h f))) ls)
   bad (filter (f \ both cl-b f != both cl-h f) run)
   ctl (filter (f \ both cl-a f != both cl-h f) run)
   _ (test (#bad = 0) (#run > 400) (#ctl > 5)))
(puts "cells: ok") (putc 10)
