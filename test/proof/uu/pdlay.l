; test/proof/uu/pdlay.l -- @'s dag laid as forms of test/proof/uu/form.l answers what the flat chain
; picks. a test, a guard: a form and the value it answers, run pure in one scope; tp t is test t,
; gp k clause k's guards, bf k its body, ef the else

; --- (&& ..) of pure forms: none is 1, one itself, more nest right; it answers the first false
; operand's value or the last's, and is true when all are
(test
 (defn fmpf UU (total2 f fmtm fmval))
 (defn fmpbit (pi p fmpf bool) (lam p (fmbit (pr2 p))))
 (defn fmone fmval (fvint (nint 1)))
 ; f answers v in scope s e, leaving the slots, whatever the fuel lets it finish
 (defn fmruns (pi o bool s (list fmslot) e (list fmbnd) f fmtm v fmval UU)
   (lam o s e f v (pi k nat (fmle (fmgo o k s e f) (frok v s)))))
 (defn fmrunsl (pi o bool s (list fmslot) e (list fmbnd) ps (list fmpf) UU)
   (lam o s e ps (lrec fmpf (lam q UU) unit (lam p r ih (total2 h (fmruns o s e (pr1 p) (pr2 p)) ih)) ps)))
 (defn fmands1 (pi r (list fmpf) p fmpf fmtm)
   (lam r (lrec fmpf (lam q (pi p fmpf fmtm)) (lam p (pr1 p)) (lam q r2 ih (lam p (fmand (pr1 p) (ih q)))) r)))
 (defn fmandv1 (pi r (list fmpf) p fmpf fmval)
   (lam r (lrec fmpf (lam q (pi p fmpf fmval)) (lam p (pr2 p))
     (lam q r2 ih (lam p (bool_rect (lam w fmval) (ih q) (pr2 p) (fmbit (pr2 p))))) r)))
 (defn fmands (pi ps (list fmpf) fmtm)
   (lam ps (lrec fmpf (lam q fmtm) (fmq (fdint (nint 1))) (lam p r ih (fmands1 r p)) ps)))
 (defn fmandv (pi ps (list fmpf) fmval)
   (lam ps (lrec fmpf (lam q fmval) fmone (lam p r ih (fmandv1 r p)) ps)))
 (elq fmbindok (pi K (pi v fmval s (list fmslot) fmres) v fmval s (list fmslot) r fmres h (fmle r (frok v s))
       (fmle (fmbind r K) (K v s)))
   (lam K v s r h (coprod_rect (lam w (fmle (fmbind r K) (K v s)))
     (lam e (rw (sym e) (ii1 rfl)))
     (lam e (rw (sym e) (fmlerefl (K v s)))) h)))
 (elq fmandk (pi X fmres v fmval s (list fmslot) w fmval hx (fmle X (frok w s))
       (fmle (bool_rect (lam q fmres) X (frok v s) (fmbit v)) (frok (bool_rect (lam q fmval) w v (fmbit v)) s)))
   (lam X v s w hx (ifb (fmbit v) (lam e hx) (lam e (fmlerefl (frok v s))))))
 (elq fmands1ok (pi o bool s (list fmslot) e (list fmbnd) r (list fmpf) p fmpf H (fmrunsl o s e (lcons fmpf p r)) k nat
       (fmle (fmgo o k s e (fmands1 r p)) (frok (fmandv1 r p) s)))
   (lam o s e r (ind r
     (lam p H k ((pr1 H) k))
     (lam q r2 ih (lam p H k (nind k (ii1 rfl) (lam j jh
       (fmletrans (bool_rect (lam w fmres) (fmgo o j s e (fmands1 r2 q)) (frok (pr2 p) s) (fmbit (pr2 p)))
                  (frok (fmandv1 (lcons fmpf q r2) p) s)
                  (fmandk (fmgo o j s e (fmands1 r2 q)) (pr2 p) s (fmandv1 r2 q) (ih q (pr2 H) j))
                  (fmgo o (succ j) s e (fmands1 (lcons fmpf q r2) p))
                  (fmbindok (lam va s1 (bool_rect (lam w fmres) (fmgo o j s1 e (fmands1 r2 q)) (frok va s1) (fmbit va)))
                            (pr2 p) s (fmgo o j s e (pr1 p)) ((pr1 H) j))))))))))
 (elq fmandsok (pi o bool s (list fmslot) e (list fmbnd) ps (list fmpf) H (fmrunsl o s e ps) k nat
       (fmle (fmgo o k s e (fmands ps)) (frok (fmandv ps) s)))
   (lam o s e ps (ind ps
     (lam H k (nind k (ii1 rfl) (lam j jh (ii2 rfl))))
     (lam p r ih (lam H k (fmands1ok o s e r p H k))))))
 (elq fmandbit1 (pi r (list fmpf) p fmpf (paths bool (fmbit (fmandv1 r p)) (lall fmpf fmpbit (lcons fmpf p r))))
   (lam r (ind r
     (lam p (ifb (fmbit (pr2 p)) (lam e rfl) (lam e rfl)))
     (lam q r2 ih (lam p (ifb (fmbit (pr2 p)) (lam e (ih q)) (lam e e)))))))
 (elq fmandbit (pi ps (list fmpf) (paths bool (fmbit (fmandv ps)) (lall fmpf fmpbit ps)))
   (lam ps (ind ps rfl (lam p r ih (fmandbit1 r p))))))

; --- the dag laid as forms: a guard node (? guards body r), a test node (? test y n), the flat
; chain (? tests-and-guards body .. else). pdbody i is what pdev's i names: 0 the else, k + 1 body k
(test
 (defn pdmg (pi gp (pi k nat (list fmpf)) bf (pi k nat fmtm) k nat r fmtm fmtm) (lam gp bf k r (fmif (fmands (gp k)) (bf k) r)))
 (defn pdmt (pi tp (pi t nat fmpf) t nat y fmtm n fmtm fmtm) (lam tp t y n (fmif (pr1 (tp t)) y n)))
 (defn pdcs (pi tp (pi t nat fmpf) gp (pi k nat (list fmpf)) d pdcl (list fmpf))
   (lam tp gp d (lcat fmpf (lmap nat fmpf tp (pr2 d)) (gp (pr1 d)))))
 (defn pdmf (pi tp (pi t nat fmpf) gp (pi k nat (list fmpf)) bf (pi k nat fmtm) ef fmtm cs (list pdcl) fmtm)
   (lam tp gp bf ef cs (lrec pdcl (lam q fmtm) ef (lam d r ih (fmif (fmands (pdcs tp gp d)) (bf (pr1 d)) ih)) cs)))
 (defn pdlay (pi tp (pi t nat fmpf) gp (pi k nat (list fmpf)) bf (pi k nat fmtm) ef fmtm d pdt fmtm)
   (lam tp gp bf ef d (pdt_rect (lam q fmtm) ef (lam k (bf k)) (lam k r ih (pdmg gp bf k ih))
     (lam t y Y n N (pdmt tp t Y N)) (lam cs (pdmf tp gp bf ef cs)) d)))
 (defn pdbody (pi bf (pi k nat fmtm) ef fmtm i nat fmtm) (lam bf ef i (nat_rect (lam q fmtm) ef (lam k r (bf k)) i)))
 (defn pdrho (pi tp (pi t nat fmpf) t nat bool) (lam tp t (fmbit (pr2 (tp t)))))
 (defn pdgd (pi gp (pi k nat (list fmpf)) k nat bool) (lam gp k (lall fmpf fmpbit (gp k)))))

(test
 (elq fmifk (pi o bool s (list fmslot) e (list fmbnd) v fmval b bool hb (paths bool (fmbit v) b) x fmtm y fmtm X fmtm Y fmtm
       hx (pi u nat (fmle (fmgo o u s e x) (fmgo o u s e X))) hy (pi u nat (fmle (fmgo o u s e y) (fmgo o u s e Y))) j nat
       (fmle (bool_rect (lam w fmres) (fmgo o j s e x) (fmgo o j s e y) (fmbit v)) (fmgo o (succ j) s e (bool_rect (lam q fmtm) X Y b))))
   (lam o s e v b hb x y X Y hx hy j (rw hb (ifb (fmbit v)
     (lam e2 (fmletrans (fmgo o j s e X) (fmgo o (succ j) s e X) (fmmono o j s e X) (fmgo o j s e x) (hx j)))
     (lam e2 (fmletrans (fmgo o j s e Y) (fmgo o (succ j) s e Y) (fmmono o j s e Y) (fmgo o j s e y) (hy j)))))))
 ; (? c x y) where c answers v, true as b: x if b, else y, as far as x and y go
 (elq fmifle (pi o bool s (list fmslot) e (list fmbnd) c fmtm v fmval hc (fmruns o s e c v) b bool hb (paths bool (fmbit v) b)
       x fmtm y fmtm X fmtm Y fmtm hx (pi u nat (fmle (fmgo o u s e x) (fmgo o u s e X))) hy (pi u nat (fmle (fmgo o u s e y) (fmgo o u s e Y)))
       j nat (fmle (fmgo o (succ j) s e (fmif c x y)) (fmgo o (succ j) s e (bool_rect (lam q fmtm) X Y b))))
   (lam o s e c v hc b hb x y X Y hx hy j
     (fmletrans (bool_rect (lam w fmres) (fmgo o j s e x) (fmgo o j s e y) (fmbit v))
       (fmgo o (succ j) s e (bool_rect (lam q fmtm) X Y b))
       (fmifk o s e v b hb x y X Y hx hy j)
       (fmgo o (succ j) s e (fmif c x y))
       (fmbindok (lam vc s1 (bool_rect (lam w fmres) (fmgo o j s1 e x) (fmgo o j s1 e y) (fmbit vc))) v s (fmgo o j s e c) (hc j)))))
 (elq pdbif (pi bf (pi k nat fmtm) ef fmtm i1 nat i2 nat c bool
       (paths fmtm (bool_rect (lam q fmtm) (pdbody bf ef i1) (pdbody bf ef i2) c) (pdbody bf ef (bool_rect (lam q nat) i1 i2 c))))
   (lam bf ef i1 i2 c (ifb c (lam e rfl) (lam e rfl))))
 (elq pdandassoc (pi a bool b bool c bool (paths bool (andb a (andb b c)) (andb (andb a b) c)))
   (lam a b c (ifb a (lam e rfl) (lam e rfl))))
 (elq pdcsruns (pi o bool s (list fmslot) e (list fmbnd) tp (pi t nat fmpf) gp (pi k nat (list fmpf))
       HT (pi t nat (fmruns o s e (pr1 (tp t)) (pr2 (tp t)))) HG (pi k nat (fmrunsl o s e (gp k))) k nat ts (list nat)
       (fmrunsl o s e (lcat fmpf (lmap nat fmpf tp ts) (gp k))))
   (lam o s e tp gp HT HG k ts (ind ts (HG k) (lam t r ih (tpair (HT t) ih)))))
 (elq pdcsbit (pi tp (pi t nat fmpf) gp (pi k nat (list fmpf)) k nat ts (list nat)
       (paths bool (lall fmpf fmpbit (lcat fmpf (lmap nat fmpf tp ts) (gp k))) (andb (lall nat (pdrho tp) ts) (pdgd gp k))))
   (lam tp gp k ts (ind ts rfl (lam t r ih
     (trans (cong (lam w (andb (pdrho tp t) w)) ih) (pdandassoc (pdrho tp t) (lall nat (pdrho tp) r) (pdgd gp k)))))))
 ; the flat chain laid picks the first clause whose tests and guards hold
 (elq pdflat (pi o bool s (list fmslot) e (list fmbnd) tp (pi t nat fmpf) gp (pi k nat (list fmpf)) bf (pi k nat fmtm) ef fmtm
       HT (pi t nat (fmruns o s e (pr1 (tp t)) (pr2 (tp t)))) HG (pi k nat (fmrunsl o s e (gp k))) cs (list pdcl) u nat
       (fmle (fmgo o u s e (pdmf tp gp bf ef cs)) (fmgo o u s e (pdbody bf ef (pdfirst (pdrho tp) (pdgd gp) cs)))))
   (lam o s e tp gp bf ef HT HG cs (ind cs (lam u (fmlerefl (fmgo o u s e ef)))
     (lam d r ih (lam u (nind u (ii1 rfl) (lam j jh
       (rw (pdbif bf ef (succ (pr1 d)) (pdfirst (pdrho tp) (pdgd gp) r) (andb (lall nat (pdrho tp) (pr2 d)) (pdgd gp (pr1 d))))
         (fmifle o s e (fmands (pdcs tp gp d)) (fmandv (pdcs tp gp d))
           (fmandsok o s e (pdcs tp gp d) (pdcsruns o s e tp gp HT HG (pr1 d) (pr2 d)))
           (andb (lall nat (pdrho tp) (pr2 d)) (pdgd gp (pr1 d))) (trans (fmandbit (pdcs tp gp d)) (pdcsbit tp gp (pr1 d) (pr2 d)))
           (bf (pr1 d)) (pdmf tp gp bf ef r) (bf (pr1 d)) (pdbody bf ef (pdfirst (pdrho tp) (pdgd gp) r))
           (lam u2 (fmlerefl (fmgo o u2 s e (bf (pr1 d))))) ih j)))))))))
 ; any dag laid answers what pdev reads off it
 (elq pdlaysound (pi o bool s (list fmslot) e (list fmbnd) tp (pi t nat fmpf) gp (pi k nat (list fmpf)) bf (pi k nat fmtm) ef fmtm
       HT (pi t nat (fmruns o s e (pr1 (tp t)) (pr2 (tp t)))) HG (pi k nat (fmrunsl o s e (gp k))) d pdt u nat
       (fmle (fmgo o u s e (pdlay tp gp bf ef d)) (fmgo o u s e (pdbody bf ef (pdev (pdrho tp) (pdgd gp) d)))))
   (lam o s e tp gp bf ef HT HG d (ind d
     (lam u (fmlerefl (fmgo o u s e ef)))
     (lam k u (fmlerefl (fmgo o u s e (bf k))))
     (lam k r R (lam u (nind u (ii1 rfl) (lam j jh
       (rw (pdbif bf ef (succ k) (pdev (pdrho tp) (pdgd gp) r) (pdgd gp k))
         (fmifle o s e (fmands (gp k)) (fmandv (gp k)) (fmandsok o s e (gp k) (HG k)) (pdgd gp k) (fmandbit (gp k))
           (bf k) (pdlay tp gp bf ef r) (bf k) (pdbody bf ef (pdev (pdrho tp) (pdgd gp) r))
           (lam u2 (fmlerefl (fmgo o u2 s e (bf k)))) R j))))))
     (lam t y Y n N (lam u (nind u (ii1 rfl) (lam j jh
       (rw (pdbif bf ef (pdev (pdrho tp) (pdgd gp) y) (pdev (pdrho tp) (pdgd gp) n) (pdrho tp t))
         (fmifle o s e (pr1 (tp t)) (pr2 (tp t)) (HT t) (pdrho tp t) rfl
           (pdlay tp gp bf ef y) (pdlay tp gp bf ef n) (pdbody bf ef (pdev (pdrho tp) (pdgd gp) y)) (pdbody bf ef (pdev (pdrho tp) (pdgd gp) n))
           Y N j))))))
     (lam cs (pdflat o s e tp gp bf ef HT HG cs))))))

; --- the dag built over forms is the dag built over pdt, laid: pdstep passes trees through and
; builds them only with the builders, so the two runs agree on every cost and fuel
(test
 (defn pdmap (pi tp (pi t nat fmpf) gp (pi k nat (list fmpf)) bf (pi k nat fmtm) ef fmtm r (pdr pdt) (pdr fmtm))
   (lam tp gp bf ef r (pdmk fmtm (pdlay tp gp bf ef (pr1 r)) (pr1 (pr2 r)) (pr2 (pr2 r)))))
 (elq pdmapif (pi tp (pi t nat fmpf) gp (pi k nat (list fmpf)) bf (pi k nat fmtm) ef fmtm A (pdr pdt) B (pdr pdt) c bool
       (paths (pdr fmtm) (bool_rect (lam q (pdr fmtm)) (pdmap tp gp bf ef A) (pdmap tp gp bf ef B) c)
                         (pdmap tp gp bf ef (bool_rect (lam q (pdr pdt)) A B c))))
   (lam tp gp bf ef A B c (ifb c (lam e rfl) (lam e rfl))))
 ; a test node: its no branch's run rewritten, both sides lay alike
 (elq pdq2nat (pi tp (pi t nat fmpf) gp (pi k nat (list fmpf)) bf (pi k nat fmtm) ef fmtm
       ex (pi t nat u nat bool) ct (pi t nat nat) cb (pi k nat nat) gn (pi k nat nat) gs (pi k nat nat) ce nat
       t nat cs (list pdcl) ryp (pdr pdt) rnf (pdr fmtm) rnp (pdr pdt) Hn (paths (pdr fmtm) rnf (pdmap tp gp bf ef rnp))
       (paths (pdr fmtm)
         (bool_rect (lam q (pdr fmtm)) (pdmk fmtm (pdmf tp gp bf ef cs) (pdflc ct cb gn gs ce cs) (pr2 (pr2 rnf)))
           (pdmk fmtm (pdmt tp t (pdlay tp gp bf ef (pr1 ryp)) (pr1 rnf)) (add (add 2 (ct t)) (add (pr1 (pr2 ryp)) (pr1 (pr2 rnf)))) (pr2 (pr2 rnf)))
           (natgtb (add (add 2 (ct t)) (add (pr1 (pr2 ryp)) (pr1 (pr2 rnf)))) (pdflc ct cb gn gs ce cs)))
         (pdmap tp gp bf ef (bool_rect (lam q (pdr pdt)) (pdmk pdt (pdf cs) (pdflc ct cb gn gs ce cs) (pr2 (pr2 rnp)))
           (pdmk pdt (pdq t (pr1 ryp) (pr1 rnp)) (add (add 2 (ct t)) (add (pr1 (pr2 ryp)) (pr1 (pr2 rnp)))) (pr2 (pr2 rnp)))
           (natgtb (add (add 2 (ct t)) (add (pr1 (pr2 ryp)) (pr1 (pr2 rnp)))) (pdflc ct cb gn gs ce cs))))))
   (lam tp gp bf ef ex ct cb gn gs ce t cs ryp rnf rnp Hn (rw (sym Hn)
     (pdmapif tp gp bf ef (pdmk pdt (pdf cs) (pdflc ct cb gn gs ce cs) (pr2 (pr2 rnp)))
       (pdmk pdt (pdq t (pr1 ryp) (pr1 rnp)) (add (add 2 (ct t)) (add (pr1 (pr2 ryp)) (pr1 (pr2 rnp)))) (pr2 (pr2 rnp)))
       (natgtb (add (add 2 (ct t)) (add (pr1 (pr2 ryp)) (pr1 (pr2 rnp)))) (pdflc ct cb gn gs ce cs))))))
 (elq pdarmnat (pi tp (pi t nat fmpf) gp (pi k nat (list fmpf)) bf (pi k nat fmtm) ef fmtm
       ex (pi t nat u nat bool) ct (pi t nat nat) cb (pi k nat nat) gn (pi k nat nat) gs (pi k nat nat) ce nat
       ihf (pi fu nat cs (list pdcl) (pdr fmtm)) ihp (pi fu nat cs (list pdcl) (pdr pdt))
       H (pi fu nat cs (list pdcl) (paths (pdr fmtm) (ihf fu cs) (pdmap tp gp bf ef (ihp fu cs))))
       f nat k nat rest (list pdcl) ts (list nat)
       (paths (pdr fmtm) (pdstep fmtm ef bf (pdmg gp bf) (pdmt tp) (pdmf tp gp bf ef) ex ct cb gn gs ce ihf (succ f) (lcons pdcl (tpair k ts) rest))
                         (pdmap tp gp bf ef (pdstep pdt pde pdb pdg pdq pdf ex ct cb gn gs ce ihp (succ f) (lcons pdcl (tpair k ts) rest)))))
   (lam tp gp bf ef ex ct cb gn gs ce ihf ihp H f k rest ts (ind ts
     (ifb (natgtb (gn k) 0) (lam e (rw (sym (H f rest)) rfl)) (lam e rfl))
     (lam t ts2 ih4
       (rw (sym (H f (pdyes ex t (lcons pdcl (tpair k (lcons nat t ts2)) rest))))
         (pdq2nat tp gp bf ef ex ct cb gn gs ce t (lcons pdcl (tpair k (lcons nat t ts2)) rest)
           (ihp f (pdyes ex t (lcons pdcl (tpair k (lcons nat t ts2)) rest)))
           (ihf (pr2 (pr2 (ihp f (pdyes ex t (lcons pdcl (tpair k (lcons nat t ts2)) rest))))) (pdno t (lcons pdcl (tpair k (lcons nat t ts2)) rest)))
           (ihp (pr2 (pr2 (ihp f (pdyes ex t (lcons pdcl (tpair k (lcons nat t ts2)) rest))))) (pdno t (lcons pdcl (tpair k (lcons nat t ts2)) rest)))
           (H (pr2 (pr2 (ihp f (pdyes ex t (lcons pdcl (tpair k (lcons nat t ts2)) rest))))) (pdno t (lcons pdcl (tpair k (lcons nat t ts2)) rest)))))))))
 (elq pdstepnat (pi tp (pi t nat fmpf) gp (pi k nat (list fmpf)) bf (pi k nat fmtm) ef fmtm
       ex (pi t nat u nat bool) ct (pi t nat nat) cb (pi k nat nat) gn (pi k nat nat) gs (pi k nat nat) ce nat
       ihf (pi fu nat cs (list pdcl) (pdr fmtm)) ihp (pi fu nat cs (list pdcl) (pdr pdt))
       H (pi fu nat cs (list pdcl) (paths (pdr fmtm) (ihf fu cs) (pdmap tp gp bf ef (ihp fu cs)))) fu nat cs (list pdcl)
       (paths (pdr fmtm) (pdstep fmtm ef bf (pdmg gp bf) (pdmt tp) (pdmf tp gp bf ef) ex ct cb gn gs ce ihf fu cs)
                         (pdmap tp gp bf ef (pdstep pdt pde pdb pdg pdq pdf ex ct cb gn gs ce ihp fu cs))))
   (lam tp gp bf ef ex ct cb gn gs ce ihf ihp H fu cs (ind cs rfl (lam c rest ih2 (nind fu rfl
     (lam f ih3 (pdarmnat tp gp bf ef ex ct cb gn gs ce ihf ihp H f (pr1 c) rest (pr2 c))))))))
 (elq pddagnat (pi tp (pi t nat fmpf) gp (pi k nat (list fmpf)) bf (pi k nat fmtm) ef fmtm
       ex (pi t nat u nat bool) ct (pi t nat nat) cb (pi k nat nat) gn (pi k nat nat) gs (pi k nat nat) ce nat n nat fu nat cs (list pdcl)
       (paths (pdr fmtm) (pddag fmtm ef bf (pdmg gp bf) (pdmt tp) (pdmf tp gp bf ef) ex ct cb gn gs ce n fu cs)
                         (pdmap tp gp bf ef (pddag pdt pde pdb pdg pdq pdf ex ct cb gn gs ce n fu cs))))
   (lam tp gp bf ef ex ct cb gn gs ce n (nind n
     (lam fu cs (ind cs rfl (lam c t ih rfl)))
     (lam m ih (lam fu cs (pdstepnat tp gp bf ef ex ct cb gn gs ce
       (pddag fmtm ef bf (pdmg gp bf) (pdmt tp) (pdmf tp gp bf ef) ex ct cb gn gs ce m)
       (pddag pdt pde pdb pdg pdq pdf ex ct cb gn gs ce m) ih fu cs)))))))

; --- the headline: @'s dag laid as forms answers what the flat chain does. take any tests and
; guards that run pure in one scope, any exclusion their answers keep, and a clause with no
; guards passing its guards: the laid tree's run answers the first clause whose tests and
; guards hold, as far as the run goes
(test
 (elq pdtreelay (pi o bool s (list fmslot) e (list fmbnd) tp (pi t nat fmpf) gp (pi k nat (list fmpf)) bf (pi k nat fmtm) ef fmtm
       ex (pi t nat u nat bool) ct (pi t nat nat) cb (pi k nat nat) gn (pi k nat nat) gs (pi k nat nat) ce nat
       HT (pi t nat (fmruns o s e (pr1 (tp t)) (pr2 (tp t)))) HG (pi k nat (fmrunsl o s e (gp k)))
       hx (pi t nat u nat e1 (paths bool (pdrho tp t) true) e2 (paths bool (ex t u) true) (paths bool (pdrho tp u) false))
       hg (pi k nat e (paths bool (natgtb (gn k) 0) false) (paths bool (pdgd gp k) true))
       fu nat cs (list pdcl) u nat
       (fmle (fmgo o u s e (pr1 (pdtree fmtm ef bf (pdmg gp bf) (pdmt tp) (pdmf tp gp bf ef) ex ct cb gn gs ce fu cs)))
             (fmgo o u s e (pdbody bf ef (pdfirst (pdrho tp) (pdgd gp) cs)))))
   (lam o s e tp gp bf ef ex ct cb gn gs ce HT HG hx hg fu cs u
     (rw (sym (pddagnat tp gp bf ef ex ct cb gn gs ce (pdmeas cs) fu cs))
       (rw (pdtreesound (pdrho tp) (pdgd gp) ex ct cb gn gs ce hx hg fu cs)
         (pdlaysound o s e tp gp bf ef HT HG (pr1 (pdtree pdt pde pdb pdg pdq pdf ex ct cb gn gs ce fu cs)) u))))))

; --- prel.l's tree lays what pdlay lays. its own source is read, and run twice on pseudo-random
; clause sets: as it stands, and with pdt's constructors for builders, answering the dag with its
; numbering; pdlay, laid by uu, lays that dag through the numbering, and must spell the same form
(borrow 'posix)
(: B (filter (f \ two? f && <f == ': && <>f == 'gone) (reads (open "src/boot/prel.l" "r")) @ [b] b ())
   (prs bs) (atom? bs || atom? >bs ? () ([<bs <>bs] . prs >>bs))
   (key r) (two? <r ? <<r <r)
   (pd? k) (show k @ ("pdg-" + _) 1 0)
   rows (filter (r \ memq (key r) '(same? cost kon? eqk? two1? sbj pand tree) || pd? (key r)) (prs >B))
   tree (ev (': . catmap 1 rows + ['tree]))
   ; the dag itself: the builders pdt's constructors, the answer [dag T C gds]
   (lc l) (foldr (x \ r \ ['in 'lcons 'nat x r]) ['in 'lnil 'nat] l)
   (lcl ds) (foldr (d \ r \ ['in 'lcons 'pdcl ['chain <d (lc >d)] r]) ['in 'lnil 'pdcl] ds)
   ks [['quote ['in 'pde]] ['quote (k \ ['in 'pdb k])] ['quote (k \ r \ ['in 'pdg k r])]
       ['quote (t \ y \ n \ ['in 'pdq t y n])] ['quote (ds \ ['in 'pdf (lcl ds)])]]
   ; the call keeps its head and its arguments past the five builders
   (redag v) (: (go l) (? (atom? l) () (atom? >l) [['list ['cap 'r] 'T 'C 'gds]]
                          (<l == 'r) ('r . ('pdg-pdtree . ks + >>>>>>(<>l)) . go >>l)
                          (<l . <>l . go >>l))
              (': . go >v))
   dag (ev (': . catmap 1 (map (r \ key r == 'tree ? [<r (redag <>r)] r) rows) + ['tree]))
   L ((cite 'uu) 'lof 'pdlay)
   (pf f) ['chain (fm-tm f) ['in 'fvnil]]
   (fl l) (foldr (x \ r \ ['in 'lcons 'fmpf x r]) ['in 'lnil 'fmpf] l)
   (laid c els) (dag c els @ [d T C gds]
                  (L (t \ pf (T t)) (k \ fl (map pf (gds k))) (k \ fm-tm (C k 1)) (fm-tm els) d))
   ; tests over qx and qa, heads by value as @ lays them; a body is its index, a guard (qf i)
   pool (map (t \ (<t @ '= ((=) . >t) 'two? (two? . >t) t))
             '((= (quote a) qx) (= (quote b) qx) (= () qx) (two? qx) (= (quote a) qa) (two? qa) (qf qx) (qf qa)))
   (nx x) ((x * 1103515245 + 12345) % 2147483648)
   (pick x n) ((x // 65536) % n)
   (draw x k acc) (k == 0 ? acc
                    (: y (nx x) n (1 + pick y 5)
                       (cls x i a) (i == n ? [x (rev a)]
                                    (: p (nx x) q (nx p) w (nx q) m (pick p 4)
                                       ts ((: (tk z j l) (j == 0 ? l (: z2 (nx z) t (pool (pick z2 8)) (tk z2 (j - 1) (memq t l ? l (t . l))))) tk) q m ())
                                     (cls w (i + 1) ([ts ['quote i] (pick w 3 == 0 ? [['qf i]] ())] . a))))
                       r (cls y 0 ())
                     (draw (r 0) (k - 1) (r 1 . acc))))
   cs (draw 9 200 ())
   E ['quote 'e]
   (same c) (fm-tm (tree c E) = laid c E)
 (test (all same cs) (any (c \ (: t (tree c E) (two? t && <t == '? && #t == 4))) cs)))
