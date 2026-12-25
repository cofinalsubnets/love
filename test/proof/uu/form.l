; test/proof/uu/form.l -- love's core forms as uu terms, the one model proofs about laid forms
; share: data, names with slots as test/uusound.l's `:` has them, ?, &&, lambdas, calls and a few
; pure words, run on fuel. a form the model does not cover answers frout, never a guess. the run
; is held to love's own ev at the end, on seeded random forms

; --- forms, values, slots
(test
 ; quoted data: () , an integer, a symbol by its bytes, a pair
 (defind fmdat () () (fdnil () fmdat) (fdint (z int) fmdat) (fdsym (s (list nat)) fmdat) (fdpair (a fmdat b fmdat) fmdat))
 ; the words: two? cap cup !, and . = + - * < <=
 (defind fmop1 () () (o1two () fmop1) (o1cap () fmop1) (o1cup () fmop1) (o1not () fmop1))
 (defind fmop2 () () (o2cons () fmop2) (o2eq () fmop2) (o2add () fmop2) (o2sub () fmop2) (o2mul () fmop2) (o2lt () fmop2) (o2le () fmop2))
 ; a name, a quote, (\ x b), (f a), (? c t e), (&& a b), a word's call, and a `:` as rows
 (defind fmtm () () (fmvar (n nat) fmtm) (fmq (d fmdat) fmtm) (fmlam (x nat b fmtm) fmtm) (fmapp (f fmtm a fmtm) fmtm)
   (fmif (c fmtm t fmtm e fmtm) fmtm) (fmand (a fmtm b fmtm) fmtm) (fmp1 (p fmop1 a fmtm) fmtm) (fmp2 (p fmop2 a fmtm b fmtm) fmtm)
   (fmlet (r fmtm) fmtm) (fmrow (n nat v fmtm r fmtm) fmtm) (fmend (b fmtm) fmtm))
 ; a binding: a name and its slot
 (defn fmbnd UU (total2 n nat nat))
 (defind fmval () () (fvnil () fmval) (fvint (z int) fmval) (fvsym (s (list nat)) fmval) (fvpair (a fmval b fmval) fmval)
   (fvclo (e (list fmbnd) x nat b fmtm) fmval))
 (defind fmslot () () (fsempty () fmslot) (fsouter (l nat) fmslot) (fsfull (v fmval) fmslot))
 (defind fmres () () (frok (v fmval s (list fmslot)) fmres) (frmiss (n nat) fmres) (frfuel () fmres) (frout () fmres))
 (defn fmbind (pi r fmres k (pi v fmval s (list fmslot) fmres) fmres)
   (lam r k (fmres_rect (lam q fmres) (lam v s (k v s)) (lam n (frmiss n)) frfuel frout r)))
 (defn fmdv (pi d fmdat fmval)
   (lam d (fmdat_rect (lam q fmval) fvnil (lam z (fvint z)) (lam s (fvsym s)) (lam a A b B (fvpair A B)) d))))

; --- truth, equality and the words. a value nets to an integer: () 0, a symbol its bytes, a pair
; its parts, a closure 1; it is true when the net is positive
(test
 (defn fmsum (pi s (list nat) nat) (lam s (lrec nat (lam q nat) 0 (lam x t ih (add x ih)) s)))
 (defn fmnet (pi v fmval int)
   (lam v (fmval_rect (lam q int) zzero (lam z z) (lam s (nint (fmsum s))) (lam a A b B (zadd A B)) (lam e x b (nint 1)) v)))
 (defn fmbit (pi v fmval bool)
   (lam v (coprod_rect (lam w bool) (lam n (negb (niszero n))) (lam n false) (fmnet v))))
 (defn fmbv (pi b bool fmval) (lam b (bool_rect (lam q fmval) (fvint (nint 1)) (fvint zzero) b)))
 (defn fmleq (pi s (list nat) t (list nat) bool)
   (lam s (lrec nat (lam q (pi t (list nat) bool))
     (lam t (lrec nat (lam q bool) true (lam y u ih false) t))
     (lam x r ih (lam t (lrec nat (lam q bool) false (lam y u ih2 (andb (nateqb x y) (ih u))) t))) s)))
 ; a closure is where = leaves the model: love compares lambdas by their code
 (defn fmclo (pi v fmval bool)
   (lam v (fmval_rect (lam q bool) false (lam z false) (lam s false) (lam a A b B (orb A B)) (lam e x b true) v)))
 (defn fmeqb (pi u fmval w fmval bool)
   (lam u (fmval_rect (lam q (pi w fmval bool))
     (lam w (fmval_rect (lam q bool) true (lam z false) (lam s false) (lam a A b B false) (lam e x b false) w))
     (lam z (lam w (fmval_rect (lam q bool) false (lam y (zeqb z y)) (lam s false) (lam a A b B false) (lam e x b false) w)))
     (lam s (lam w (fmval_rect (lam q bool) false (lam y false) (lam t (fmleq s t)) (lam a A b B false) (lam e x b false) w)))
     (lam a A b B (lam w (fmval_rect (lam q bool) false (lam y false) (lam t false) (lam c C d D (andb (A c) (B d))) (lam e x b2 false) w)))
     (lam e x b (lam w false))
     u)))
 ; an atom is its own cap and its cup is (); a closure's are love's business
 (defn fmp1v (pi p fmop1 v fmval s (list fmslot) fmres)
   (lam p v s (fmop1_rect (lam q fmres)
     (frok (fmbv (fmval_rect (lam q bool) false (lam z false) (lam t false) (lam a A b B true) (lam e x b false) v)) s)
     (fmval_rect (lam q fmres) (frok v s) (lam z (frok v s)) (lam t (frok v s)) (lam a A b B (frok a s)) (lam e x b frout) v)
     (fmval_rect (lam q fmres) (frok fvnil s) (lam z (frok fvnil s)) (lam t (frok fvnil s)) (lam a A b B (frok b s)) (lam e x b frout) v)
     (frok (fmbv (negb (fmbit v))) s)
     p)))
 ; integers: -z, a product by signs, a < b by the sign of a - b. love's arithmetic past
 ; integers is its own, so the words answer only of two
 (defn fmzneg (pi z int int)
   (lam z (coprod_rect (lam w int) (lam n (nat_rect (lam q int) zzero (lam m r (ii2 m)) n)) (lam n (ii1 (succ n))) z)))
 (defn fmzmul (pi a int b int int)
   (lam a b (coprod_rect (lam w int)
     (lam m (coprod_rect (lam w int) (lam n (ii1 (mul m n))) (lam n (fmzneg (ii1 (mul m (succ n))))) b))
     (lam m (coprod_rect (lam w int) (lam n (fmzneg (ii1 (mul (succ m) n)))) (lam n (ii1 (mul (succ m) (succ n)))) b))
     a)))
 (defn fmzlt0 (pi z int bool) (lam z (coprod_rect (lam w bool) (lam n false) (lam n true) z)))
 (defn fmints (pi u fmval w fmval f (pi a int b int fmval) s (list fmslot) fmres)
   (lam u w f s (fmval_rect (lam q fmres) frout
     (lam a (fmval_rect (lam q fmres) frout (lam b (frok (f a b) s)) (lam t frout) (lam c C d D frout) (lam e x b frout) w))
     (lam t frout) (lam c C d D frout) (lam e x b frout) u)))
 (defn fmp2v (pi p fmop2 u fmval w fmval s (list fmslot) fmres)
   (lam p u w s (fmop2_rect (lam q fmres)
     (frok (fvpair u w) s)
     (bool_rect (lam q fmres) frout (frok (fmbv (fmeqb u w)) s) (orb (fmclo u) (fmclo w)))
     (fmints u w (lam a b (fvint (zadd a b))) s)
     (fmints u w (lam a b (fvint (zadd a (fmzneg b)))) s)
     (fmints u w (lam a b (fvint (fmzmul a b))) s)
     (fmints u w (lam a b (fmbv (fmzlt0 (zadd a (fmzneg b))))) s)
     (fmints u w (lam a b (fmbv (negb (fmzlt0 (zadd b (fmzneg a)))))) s)
     p))))

; --- the slots, as test/uusound.l's: one per name in a `:`, a read before its row takes the outer
; binding, a name bound once to a lambda holds it from the start
(test
 ; a name's slot plus one, 0 when unbound
 (defn fmlook (pi e (list fmbnd) n nat nat)
   (lam e n (lrec fmbnd (lam q nat) 0 (lam p t ih (bool_rect (lam q nat) (succ (pr2 p)) ih (nateqb n (pr1 p)))) e)))
 (defn fmget (pi s (list fmslot) l nat fmslot)
   (lam s l (lrec fmslot (lam q (pi l nat fmslot)) (lam l fsempty)
     (lam x t ih (lam l (nat_rect (lam q fmslot) x (lam j r (ih j)) l))) s l)))
 (defn fmset (pi s (list fmslot) l nat w fmslot (list fmslot))
   (lam s l w (lrec fmslot (lam q (pi l nat (list fmslot))) (lam l (lnil fmslot))
     (lam x t ih (lam l (nat_rect (lam q (list fmslot)) (lcons fmslot w t) (lam j r (lcons fmslot x (ih j))) l))) s l)))
 (defn fmnew (pi s (list fmslot) w fmslot (list fmslot)) (lam s w (lcat fmslot s (lcons fmslot w (lnil fmslot)))))
 ; a slot's value, through the outer slots it starts from
 (defn fmrdl (pi k nat s (list fmslot) n nat l nat fmres)
   (lam k (nat_rect (lam q (pi s (list fmslot) n nat l nat fmres)) (lam s n l frfuel)
     (lam j go (lam s n l (fmslot_rect (lam q fmres) (frmiss n) (lam m (go s n m)) (lam v (frok v s)) (fmget s l))))
     k)))
 (defn fmnames (pi r fmtm (list nat))
   (lam r (fmtm_rect (lam q (list nat)) (lam n (lnil nat)) (lam d (lnil nat)) (lam x b B (lnil nat)) (lam f F a A (lnil nat))
     (lam c C t T e E (lnil nat)) (lam a A b B (lnil nat)) (lam p a A (lnil nat)) (lam p a A b B (lnil nat))
     (lam r R (lnil nat)) (lam n v V r R (lcons nat n R)) (lam b B (lnil nat)) r)))
 (defn fmenter (pi e0 (list fmbnd) e (list fmbnd) s (list fmslot) seen (list nat) ns (list nat)
               (total2 e2 (list fmbnd) (list fmslot)))
   (lam e0 e s seen ns
     (lrec nat (lam q (pi e (list fmbnd) s (list fmslot) seen (list nat) (total2 e2 (list fmbnd) (list fmslot))))
       (lam e s seen (tpair e s))
       (lam n t ih (lam e s seen
         (bool_rect (lam q (total2 e2 (list fmbnd) (list fmslot)))
           (ih e s seen)
           (ih (lcons fmbnd (tpair n (llen fmslot s)) e)
               (fmnew s (nat_rect (lam q fmslot) fsempty (lam l r (fsouter l)) (fmlook e0 n)))
               (lcons nat n seen))
           (lmem n seen))))
       ns e s seen)))
 ; a row's value, if a lambda, fills its name's slot ahead when the name is bound once
 (defn fmpre1 (pi e (list fmbnd) ns (list nat) n nat v fmtm s (list fmslot) (list fmslot))
   (lam e ns n v s (fmtm_rect (lam q (list fmslot))
     (lam m s) (lam d s)
     (lam x b B (bool_rect (lam q (list fmslot)) (fmset s (npred (fmlook e n)) (fsfull (fvclo e x b))) s
       (nateqb (lcount n ns) 1)))
     (lam f F a A s) (lam c C t T e2 E s) (lam a A b B s) (lam p a A s) (lam p a A b B s)
     (lam r R s) (lam m w W r R s) (lam b B s) v)))
 (defn fmpre (pi e (list fmbnd) ns (list nat) r fmtm s (list fmslot) (list fmslot))
   (lam e ns r (fmtm_rect (lam q (pi s (list fmslot) (list fmslot)))
     (lam n (lam s s)) (lam d (lam s s)) (lam x b B (lam s s)) (lam f F a A (lam s s))
     (lam c C t T e2 E (lam s s)) (lam a A b B (lam s s)) (lam p a A (lam s s)) (lam p a A b B (lam s s))
     (lam r R (lam s s))
     (lam n v V r R (lam s (R (fmpre1 e ns n v s))))
     (lam b B (lam s s)) r))))

; --- the run, on fuel; o says which operand runs first, as love leaves that open. a call binds
; its parameter in a new slot; () applied is (), 0 applied is 1, 1 the identity
(test
 (defn fmcall (pi go (pi s (list fmslot) e (list fmbnd) t fmtm fmres) vf fmval va fmval s2 (list fmslot) fmres)
   (lam go vf va s2 (fmval_rect (lam q fmres)
     (frok fvnil s2)
     (lam z (coprod_rect (lam w fmres)
       (lam n (nat_rect (lam q fmres) (frok (fvint (nint 1)) s2)
         (lam m r (nat_rect (lam q fmres) (frok va s2) (lam m2 r2 frout) m)) n))
       (lam n frout) z))
     (lam t frout)
     (lam a A b B frout)
     (lam e2 x b (go (fmnew s2 (fsfull va)) (lcons fmbnd (tpair x (llen fmslot s2)) e2) b))
     vf)))
 ; one step: the subforms run by go
 (defn fmstep (pi o bool go (pi s (list fmslot) e (list fmbnd) t fmtm fmres) s (list fmslot) e (list fmbnd) t fmtm fmres)
   (lam o go s e t (fmtm_rect (lam q fmres)
       (lam n (nat_rect (lam q fmres) (frmiss n) (lam l r (fmrdl (succ (llen fmslot s)) s n l)) (fmlook e n)))
       (lam d (frok (fmdv d) s))
       (lam x b B (frok (fvclo e x b) s))
       (lam f F a A (bool_rect (lam q fmres)
         (fmbind (go s e f) (lam vf s1 (fmbind (go s1 e a) (lam va s2 (fmcall go vf va s2)))))
         (fmbind (go s e a) (lam va s1 (fmbind (go s1 e f) (lam vf s2 (fmcall go vf va s2)))))
         o))
       (lam c C t2 T e2 E (fmbind (go s e c) (lam vc s1 (bool_rect (lam q fmres) (go s1 e t2) (go s1 e e2) (fmbit vc)))))
       (lam a A b B (fmbind (go s e a) (lam va s1 (bool_rect (lam q fmres) (go s1 e b) (frok va s1) (fmbit va)))))
       (lam p a A (fmbind (go s e a) (lam va s1 (fmp1v p va s1))))
       (lam p a A b B (bool_rect (lam q fmres)
         (fmbind (go s e a) (lam va s1 (fmbind (go s1 e b) (lam vb s2 (fmp2v p va vb s2)))))
         (fmbind (go s e b) (lam vb s1 (fmbind (go s1 e a) (lam va s2 (fmp2v p va vb s2)))))
         o))
       (lam r R (let q (fmenter e e s (lnil nat) (fmnames r)) (go (fmpre (pr1 q) (fmnames r) r (pr2 q)) (pr1 q) r)))
       (lam n v V r R (fmbind (go s e v) (lam w s1 (go (fmset s1 (npred (fmlook e n)) (fsfull w)) e r))))
       (lam b B (go s e b))
       t)))
 (defn fmgo (pi o bool k nat s (list fmslot) e (list fmbnd) t fmtm fmres)
   (lam o k (nat_rect (lam q (pi s (list fmslot) e (list fmbnd) t fmtm fmres)) (lam s e t frfuel) (lam j go (fmstep o go)) k)))
 (defn fmrun (pi o bool k nat t fmtm fmres) (lam o k t (fmgo o k (lnil fmslot) (lnil fmbnd) t)))
 ; globals: names bound in the run's first frame, each slot full, an earlier one shadowing a later
 (defn fmgl UU (total2 n nat fmval))
 (defn fmgenv (pi G (list fmgl) (total2 e (list fmbnd) (list fmslot)))
   (lam G (lrec fmgl (lam q (total2 e (list fmbnd) (list fmslot))) (tpair (lnil fmbnd) (lnil fmslot))
     (lam p t ih (tpair (lcons fmbnd (tpair (pr1 p) (llen fmslot (pr2 ih))) (pr1 ih)) (fmnew (pr2 ih) (fsfull (pr2 p))))) G)))
 (defn fmrung (pi o bool k nat G (list fmgl) t fmtm fmres) (lam o k G t (fmgo o k (pr2 (fmgenv G)) (pr1 (fmgenv G)) t)))
 (elq fmrungnil (pi o bool k nat t fmtm (paths fmres (fmrung o k (lnil fmgl) t) (fmrun o k t))) (lam o k t rfl)))

; --- more fuel never changes an answer: a run either ran out or answers what a longer one does
(test
 (defn fmle (pi r fmres r2 fmres UU) (lam r r2 (coprod (paths fmres r frfuel) (paths fmres r r2))))
 (elq fmlerefl (pi r fmres (fmle r r)) (lam r (ii2 rfl)))
 (elq fmletrans (pi r2 fmres r3 fmres h2 (fmle r2 r3) r fmres h1 (fmle r r2) (fmle r r3))
   (lam r2 r3 h2 r h1 (coprod_rect (lam w (fmle r r3)) (lam e (ii1 e)) (lam e (rw (sym e) h2)) h1)))
 (elq fmbindle (pi k (pi v fmval s (list fmslot) fmres) k2 (pi v fmval s (list fmslot) fmres)
       hk (pi v fmval s (list fmslot) (fmle (k v s) (k2 v s))) r fmres r2 fmres h (fmle r r2)
       (fmle (fmbind r k) (fmbind r2 k2)))
   (lam k k2 hk r (ind r
     (lam v s r2 h (coprod_rect (lam w (fmle (k v s) (fmbind r2 k2))) (lam e (noconf e)) (lam e (rw e (hk v s))) h))
     (lam n r2 h (coprod_rect (lam w (fmle (frmiss n) (fmbind r2 k2))) (lam e (noconf e)) (lam e (rw e (fmlerefl (frmiss n)))) h))
     (lam r2 h (ii1 rfl))
     (lam r2 h (coprod_rect (lam w (fmle frout (fmbind r2 k2))) (lam e (noconf e)) (lam e (rw e (fmlerefl frout))) h)))))
 (elq fmselle (pi X fmres Y fmres X2 fmres Y2 fmres hx (fmle X X2) hy (fmle Y Y2) b bool
       (fmle (bool_rect (lam q fmres) X Y b) (bool_rect (lam q fmres) X2 Y2 b)))
   (lam X Y X2 Y2 hx hy b (ifb b (lam e hx) (lam e hy))))
 (elq fmcallle (pi go (pi s (list fmslot) e (list fmbnd) t fmtm fmres) go2 (pi s (list fmslot) e (list fmbnd) t fmtm fmres)
       hg (pi s (list fmslot) e (list fmbnd) t fmtm (fmle (go s e t) (go2 s e t))) va fmval s2 (list fmslot) vf fmval
       (fmle (fmcall go vf va s2) (fmcall go2 vf va s2)))
   (lam go go2 hg va s2 vf (ind vf (ii2 rfl) (lam z (ii2 rfl)) (lam t (ii2 rfl)) (lam a A b B (ii2 rfl))
     (lam e2 x b (hg (fmnew s2 (fsfull va)) (lcons fmbnd (tpair x (llen fmslot s2)) e2) b)))))
 ; a step over a longer run is a longer step
 (elq fmsteple (pi o bool go (pi s (list fmslot) e (list fmbnd) t fmtm fmres) go2 (pi s (list fmslot) e (list fmbnd) t fmtm fmres)
       IH (pi s (list fmslot) e (list fmbnd) t fmtm (fmle (go s e t) (go2 s e t)))
       s (list fmslot) e (list fmbnd) t fmtm (fmle (fmstep o go s e t) (fmstep o go2 s e t)))
   (lam o go go2 IH s e t (ind t
       (lam n (ii2 rfl))
       (lam d (ii2 rfl))
       (lam x b B (ii2 rfl))
       (lam f F a A (fmselle _ _ _ _
         (fmbindle _ _ (lam vf s1 (fmbindle _ _ (lam va s2 (fmcallle go go2 IH va s2 vf)) _ _ (IH s1 e a))) _ _ (IH s e f))
         (fmbindle _ _ (lam va s1 (fmbindle _ _ (lam vf s2 (fmcallle go go2 IH va s2 vf)) _ _ (IH s1 e f))) _ _ (IH s e a))
         o))
       (lam c C t2 T e2 E (fmbindle _ _ (lam vc s1 (fmselle _ _ _ _ (IH s1 e t2) (IH s1 e e2) (fmbit vc))) _ _ (IH s e c)))
       (lam a A b B (fmbindle _ _ (lam va s1 (fmselle _ _ _ _ (IH s1 e b) (fmlerefl (frok va s1)) (fmbit va))) _ _ (IH s e a)))
       (lam p a A (fmbindle _ _ (lam va s1 (fmlerefl (fmp1v p va s1))) _ _ (IH s e a)))
       (lam p a A b B (fmselle _ _ _ _
         (fmbindle _ _ (lam va s1 (fmbindle _ _ (lam vb s2 (fmlerefl (fmp2v p va vb s2))) _ _ (IH s1 e b))) _ _ (IH s e a))
         (fmbindle _ _ (lam vb s1 (fmbindle _ _ (lam va s2 (fmlerefl (fmp2v p va vb s2))) _ _ (IH s1 e a))) _ _ (IH s e b))
         o))
       (lam r R (IH _ _ r))
       (lam n v V r R (fmbindle _ _ (lam w s1 (IH (fmset s1 (npred (fmlook e n)) (fsfull w)) e r)) _ _ (IH s e v)))
       (lam b B (IH s e b)))))
 (elq fmmono (pi o bool k nat s (list fmslot) e (list fmbnd) t fmtm (fmle (fmgo o k s e t) (fmgo o (succ k) s e t)))
   (lam o k (nind k (lam s e t (ii1 rfl)) (lam j IH (fmsteple o (fmgo o j) (fmgo o (succ j)) IH)))))
 ; ..by any amount
 (elq fmmore (pi o bool m nat k nat s (list fmslot) e (list fmbnd) t fmtm (fmle (fmgo o k s e t) (fmgo o (add m k) s e t)))
   (lam o m k s e t (nind m (fmlerefl _)
     (lam m2 ih (fmletrans _ _ (fmmono o (add m2 k) s e t) _ ih))))))

; --- the run on a few forms, closed by computation
(test
 (defn fmsa (list nat) (lcons nat 97 (lnil nat)))
 (defn fmsb (list nat) (lcons nat 98 (lnil nat)))
 (defn fmi (pi n nat fmdat) (lam n (fdint (nint n))))
 ; (? (two? '(1 . 2)) 'a 'b) is a
 (elq fmex1 (paths fmres (fmrun true 9 (fmif (fmp1 o1two (fmq (fdpair (fmi 1) (fmi 2)))) (fmq (fdsym fmsa)) (fmq (fdsym fmsb))))
                     (frok (fvsym fmsa) (lnil fmslot))) rfl)
 ; (&& 1 0) is 0, (&& () 2) is ()
 (elq fmex2 (paths fmres (fmrun true 9 (fmand (fmq (fmi 1)) (fmq (fmi 0)))) (frok (fvint zzero) (lnil fmslot))) rfl)
 (elq fmex3 (paths fmres (fmrun true 9 (fmand (fmq fdnil) (fmq (fmi 2)))) (frok fvnil (lnil fmslot))) rfl)
 ; (: f (\ x (cap x)) (f '(3 4))) is 3, either order
 (defn fmt4 fmtm (fmlet (fmrow 0 (fmlam 1 (fmp1 o1cap (fmvar 1))) (fmend (fmapp (fmvar 0) (fmq (fdpair (fmi 3) (fdpair (fmi 4) fdnil))))))))
 (elq fmex4 (paths fmval (fmres_rect (lam q fmval) (lam v s v) (lam n fvnil) fvnil fvnil (fmrun true 9 fmt4)) (fvint (nint 3))) rfl)
 (elq fmex5 (paths fmval (fmres_rect (lam q fmval) (lam v s v) (lam n fvnil) fvnil fvnil (fmrun false 9 fmt4)) (fvint (nint 3))) rfl)
 ; a row reading a later row's name misses it: (: a b b 0 a)
 (elq fmex6 (paths fmres (fmrun true 9 (fmlet (fmrow 0 (fmvar 1) (fmrow 1 (fmq (fmi 0)) (fmend (fmvar 0)))))) (frmiss 1)) rfl)
 ; = on data, and on a lambda where the model stops
 (elq fmex7 (paths fmres (fmrun true 9 (fmp2 o2eq (fmq (fdpair (fmi 1) (fdsym fmsa))) (fmq (fdpair (fmi 1) (fdsym fmsa)))))
                     (frok (fvint (nint 1)) (lnil fmslot))) rfl)
 (elq fmex8 (paths fmres (fmrun true 9 (fmp2 o2eq (fmlam 0 (fmvar 0)) (fmlam 0 (fmvar 0)))) frout) rfl)
 ; (+ 2 -3) is -1, (* -2 3) and (* 3 -2) -6, (< -1 0) and (<= 2 2) are 1; (+ 1 'a) is love's own
 (elq fmex9 (paths fmres (fmrun true 9 (fmp2 o2add (fmq (fmi 2)) (fmq (fdint (zneg 2))))) (frok (fvint (zneg 0)) (lnil fmslot))) rfl)
 (elq fmex10 (paths fmres (fmrun true 9 (fmp2 o2mul (fmq (fdint (zneg 1))) (fmq (fmi 3)))) (frok (fvint (zneg 5)) (lnil fmslot))) rfl)
 (elq fmex10b (paths fmres (fmrun true 9 (fmp2 o2mul (fmq (fmi 3)) (fmq (fdint (zneg 1))))) (frok (fvint (zneg 5)) (lnil fmslot))) rfl)
 (elq fmex11 (paths fmres (fmrun true 9 (fmp2 o2lt (fmq (fdint (zneg 0))) (fmq (fmi 0)))) (frok (fvint (nint 1)) (lnil fmslot))) rfl)
 (elq fmex12 (paths fmres (fmrun true 9 (fmp2 o2le (fmq (fmi 2)) (fmq (fmi 2)))) (frok (fvint (nint 1)) (lnil fmslot))) rfl)
 (elq fmex13 (paths fmres (fmrun true 9 (fmp2 o2add (fmq (fmi 1)) (fmq (fdsym fmsa)))) frout) rfl)
 ; a global read, and a local name shadowing it
 (defn fmG (list fmgl) (lcons fmgl (tpair 5 (fvint (nint 7))) (lnil fmgl)))
 (elq fmex14 (paths fmres (fmrung true 9 fmG (fmp2 o2add (fmvar 5) (fmq (fmi 1))))
                      (frok (fvint (nint 8)) (lcons fmslot (fsfull (fvint (nint 7))) (lnil fmslot)))) rfl)
 (elq fmex15 (paths fmval (fmres_rect (lam q fmval) (lam v s v) (lam n fvnil) fvnil fvnil
                        (fmrung true 9 fmG (fmapp (fmlam 5 (fmvar 5)) (fmq (fmi 2))))) (fvint (nint 2))) rfl))

; --- forms to and from love: a name, a number, (quote d), (\ x .. b), (? ..), (&& ..), two? cap
; cup nil? . = + - * < <=, (: n v .. b), else (f a ..) curried. a result as a tree: [i n] [n]
; [s bytes] [p a b] [f]. two globals, love's and the run's first frame
(: fm-syms '(qa qb qc qf qx qgd qgf)
   fm-globs '((qgd (quote (2 3))) (qgf (\ qx (+ qx 1))))
   _ (each fm-globs (g \ ev [': <g <>g]))
   fm-ws ['. '= '+ '- '* '< '<=]
   (fm-ix h l) (<l == h ? 0 (1 + fm-ix h >l))
   (fm-num s) (: (go l i) (? (atom? l) (scare 'fm-sym s) (<l == s) i (go >l (i + 1))) (go fm-syms 0))
   (fm-int n) (n < 0 ? ['i2 (-1 - n)] ['i1 n])
   (fm-sb s) (: t (show s) (map t ^#t))
   (fm-bytes s) (foldr (c \ l \ ['in 'lcons 'nat c l]) ['in 'lnil 'nat] (fm-sb s))
   (fm-dat d) (? (== d ()) ['in 'fdnil] (charm? d) ['in 'fdint (fm-int d)] (nom? d) ['in 'fdsym (fm-bytes d)]
                 ['in 'fdpair (fm-dat <d) (fm-dat >d)])
   (fm-rows l) (atom? >l ? ['in 'fmend (fm-tm <l)] ['in 'fmrow (fm-num <l) (fm-tm <>l) (fm-rows >>l)])
   (fm-lam l) (atom? >l ? (fm-tm <l) ['in 'fmlam (fm-num <l) (fm-lam >l)])
   (fm-w2 h) ['in ('(o2cons o2eq o2add o2sub o2mul o2lt o2le) (fm-ix h fm-ws))]
   (fm-p1 h a) ['in 'fmp1 ['in (h == 'two? ? 'o1two h == 'cap ? 'o1cap h == 'cup ? 'o1cup 'o1not)] (fm-tm a)]
   ; a head by value, as @ lays it, reads as its name
   (fm-hd h) (? (== h (=)) '= (== h two?) 'two? (== h cap) 'cap (== h cup) 'cup (== h nil?) 'nil? (== h (.)) '. h)
   ; (? c1 x1 .. else) nests, no else being (); (&& a ..) nests right, none being 1
   (fm-if as) (? (atom? as) ['in 'fmq ['in 'fdnil]] (atom? >as) (fm-tm <as) ['in 'fmif (fm-tm <as) (fm-tm <>as) (fm-if >>as)])
   (fm-and as) (? (atom? as) ['in 'fmq ['in 'fdint ['i1 1]]] (atom? >as) (fm-tm <as) ['in 'fmand (fm-tm <as) (fm-and >as)])
   (fm-tm f) (? (nom? f) ['in 'fmvar (fm-num f)]
                (atom? f) ['in 'fmq (fm-dat f)]
                (: h (fm-hd <f)
                   (? (h == 'quote) ['in 'fmq (fm-dat <>f)]
                      (h == '\) (fm-lam >f)
                      (h == '?) (fm-if >f)
                      (h == '&&) (fm-and >f)
                      (memq h '(two? cap cup nil?)) (fm-p1 h (f 1))
                      (memq h fm-ws && #f = 3) ['in 'fmp2 (fm-w2 h) (fm-tm (f 1)) (fm-tm (f 2))]
                      (h == ':) ['in 'fmlet (fm-rows >f)]
                      (foldl (a \ x \ ['in 'fmapp a (fm-tm x)]) (fm-tm <f) >f))))
   (fm-lb l) (l @ ('in 'lcons _ c t) (c . fm-lb t) ())
   (fm-cv v) (v @ ('in 'fvnil) ['n] ('in 'fvint ('i1 n)) ['i n] ('in 'fvint ('i2 n)) ['i (-1 - n)]
                  ('in 'fvsym l) ['s (fm-lb l)] ('in 'fvpair a b) ['p (fm-cv a) (fm-cv b)] ['f])
   (fm-lv v) (? (== v ()) ['n] (charm? v) ['i v] (nom? v) ['s (fm-sb v)] (two? v) ['p (fm-lv <v) (fm-lv >v)] ['f])
   fm-run ((cite 'uu) 'lof 'fmrung)
   ; the globals' values, each run in the model on its own
   fm-G (foldr (n \ G \ ['in 'lcons 'fmgl ['chain (fm-num <n) (fm-run 'true 400 ['in 'lnil 'fmgl] (fm-tm <>n) @ ('in 'frok v _) v)] G])
               ['in 'lnil 'fmgl] fm-globs)
   (fm-laid o f) ((fm-run (o ? 'true 'false) 400 fm-G (fm-tm f)) @
                  ('in 'frok v _) ['ok (fm-cv v)] ('in 'frmiss n) ['missing (fm-syms n)] ('in 'frout) 'out 'fuel)
   (fm-love f) (trap (_ \ ['ok (fm-lv (ev f))]) 0 (a \ b \ (a == 'missing ? ['missing b] ['scare a b]))))

(test
 (['ok ['i 3]] = fm-laid 1 '(: qf (\ qx (cap qx)) (qf (quote (3 4)))))
 (['ok ['s [97]]] = fm-laid 1 ['? ['two? ['quote (1 . 2)]] ['quote 'a] ['quote 'b]])
 (['missing 'qb] = fm-laid 1 '(: qa qb qb 0 qa))
 ('out = fm-laid 1 '(= (\ qx qx) (\ qx qx))))

; seeded random forms: each one love answers as the run does, in one order or the other. where the
; run misses a name love may answer, having dropped a dead read. a lambda's parameters differ:
; love binds a name given twice by how the call is laid
(: (fm-gen seed n)
   (: (nx x) ((x * 1103515245 + 12345) % 2147483648)
      (r x k) ((x // 65536) % k)
      (sym x) (fm-syms (r x 5))
      ; a name read: mostly one in scope, ns, else now and then one that is not
      (rd x ns) (? (r x 8 == 0) (sym x) (r x 8 == 1) ('(qgd qgf) (r (nx x) 2)) (atom? ns) (r (nx x) 3) (ns (r (nx x) (tally ns))))
      (dat x d) (: k (d == 0 ? (r x 4) (r x 5)) y (nx x)
                  (? (k == 0) () (k == 1) (r y 5 - 1) (k == 2) ('(a b c) (r y 3)) (k == 3) (r y 2)
                     (. (dat y (d - 1)) (dat (nx y) (d - 1)))))
      (rows x d m a ns) (m == 0 ? [x a ns]
                          (: y (nx x) v (sym y) (form y d ns @ [w f] (rows w d (m - 1) (a + [v f]) (v . ns)))))
      (form x d ns) (: y (nx x) z (nx y) k (d == 0 ? (r y 3) (r y 15))
                  (two x) (form x (d - 1) ns @ [w a] (form w (d - 1) ns @ [u b] [u a b]))
                  (? (k == 0) [y (rd z ns)]
                     (k == 1) [y (r z 5 - 1)]
                     (k == 2) [y ['quote (dat z 2)]]
                     (k == 3) (: v (sym y) (form z (d - 1) (v . ns) @ [w b] [w ['\ v b]]))
                     (k == 4) (: v (sym y) (form z (d - 1) ns @ [w a] (form w (d - 1) (v . ns) @ [u b] [u [['\ v b] a]])))
                     (k == 5) (two z @ [u a b] [u [a b]])
                     (k == 6) (form z (d - 1) ns @ [w c] (two w @ [u a b] [u ['? c a b]]))
                     (k == 7) (two z @ [u a b] [u ['&& a b]])
                     (k == 8) (form z (d - 1) ns @ [w a] [w [('(two? cap cup nil?) (r y 4)) a]])
                     (k == 9) (two z @ [u a b] [u [(fm-ws (r y 7)) a b]])
                     (k == 10) (: v (sym y) w (fm-syms ((fm-num v + 1 + r z 4) % 5)) (two z @ [u a c] (form u (d - 1) (v . w . ns) @ [t b] [t [['\ v w b] a c]])))
                     (k == 11) (form z (d - 1) ns @ [w a] [w ['qgf a]])
                     (k == 12) (: f (sym x) v (sym y) w (fm-syms ((fm-num v + 1 + r z 4) % 5))
                                 (form z (d - 1) (v . w . ns) @ [t b] (two t @ [u a c] [u [': f ['\ v w b] [f a c]]])))
                     ; an integer read through a word that is not symmetric
                     (k == 13) (: v (sym y) [z [': v (r z 5 - 1) [('(- < <= .) (r y 4)) v (r (nx z) 5 - 1)]]])
                     (rows z (d - 1) (1 + r z 3) () ns @ [w rs ms] (form w (d - 1) ms @ [u b] [u (': . rs + [b])]))))
      (gen x m a) (m == 0 ? a (: y (nx x) (form y 5 () @ [w f] (gen w (m - 1) (f . a)))))
    (gen seed n ()))
   (fm-diff n)
   (: ls (fm-gen 7 n)
      run (filter (f \ (: a (fm-laid 1 f) b (fm-laid 0 f) (a != 'fuel && a != 'out && b != 'fuel && b != 'out))) ls)
      (agree f) (: v (fm-love f) m (fm-laid 1 f)
                  (<m == 'missing ? (<v != 'scare) (v = m || v = fm-laid 0 f)))
      bad (filter (f \ !(agree f)) run)
      ok (filter (f \ <(fm-laid 1 f) == 'ok) run)
     [#ls #run #ok bad]))

(test
 ; a row calling a lambda bound below it, once: the lambda holds its slot from the start
 (: f '(: qa (qf 1) qf (\ qx qx) qa) (['ok ['i 1]] = fm-laid 1 f && ['ok ['i 1]] = fm-love f))
 ; 300 forms: none disagree, and over two in five answer a value both ways
 (: d (fm-diff 300) (atom? (d 3) && d 2 > 120)))
