; test/uupat.l -- @'s decision dag (src/boot/prel.l's tree) as uu terms. a clause is [k tests]:
; its index and the tests still to ask, each a number; ex t u says t and u never hold at once.
; the dag is laid over any tree R, its five builders handed in, and answers [tree cost fuel]

(test
 (defn pdcl UU (total2 k nat (list nat)))
 (defn pdr (pi R UU UU) (lam R (total2 tr R (total2 c nat nat))))
 (defn pdmk (pi R UU tr R c nat f nat (pdr R)) (lam R tr c f (tpair tr (tpair c f))))
 ; sizes as prel.l's cost counts them: a form 1 and its parts, (&& ..) over n operands of size
 ; s 4n - 2 + s, one operand itself, none 1
 (defn pdand (pi n nat s nat nat)
   (lam n s (nat_rect (lam q nat) 1 (lam m r (nat_rect (lam q nat) s (lam p r2 (add (add m (add m (add m m))) (add 2 s))) m)) n)))
 (defn pdsum (pi ct (pi t nat nat) ts (list nat) nat)
   (lam ct ts (lrec nat (lam q nat) 0 (lam x t ih (add (ct x) ih)) ts)))
 ; the flat chain's size: (? tests1 body1 .. else)
 (defn pdflc (pi ct (pi t nat nat) cb (pi k nat nat) gn (pi k nat nat) gs (pi k nat nat) ce nat cs (list pdcl) nat)
   (lam ct cb gn gs ce cs (add 2 (lrec pdcl (lam q nat) ce
     (lam d t ih (add (add (pdand (add (llen nat (pr2 d)) (gn (pr1 d))) (add (pdsum ct (pr2 d)) (gs (pr1 d)))) (cb (pr1 d))) ih)) cs))))
 ; t answered yes: a clause asking t asks it no more, one ruled out by t goes
 (defn pdyes (pi ex (pi t nat u nat bool) t nat cs (list pdcl) (list pdcl))
   (lam ex t cs (lrec pdcl (lam q (list pdcl)) (lnil pdcl)
     (lam d r ih (bool_rect (lam q (list pdcl))
       (lcons pdcl (tpair (pr1 d) (lfilter nat (lam x (negb (nateqb x t))) (pr2 d))) ih)
       (bool_rect (lam q (list pdcl)) ih (lcons pdcl d ih) (lany nat (ex t) (pr2 d)))
       (lmem t (pr2 d))))
     cs)))
 (defn pdno (pi t nat cs (list pdcl) (list pdcl))
   (lam t cs (lfilter pdcl (lam d (negb (lmem t (pr2 d)))) cs)))
 (defn pdmeas (pi cs (list pdcl) nat)
   (lam cs (lrec pdcl (lam q nat) 0 (lam d t ih (succ (add (llen nat (pr2 d)) ih))) cs)))
 ; one level: the first clause's next test asked, or its body, or the flat chain when fuel is out
 (defn pdstep (pi R UU me R mb (pi k nat R) mg (pi k nat r R R) mt (pi t nat y R n R R) mf (pi cs (list pdcl) R)
                 ex (pi t nat u nat bool) ct (pi t nat nat) cb (pi k nat nat) gn (pi k nat nat) gs (pi k nat nat) ce nat
                 ih (pi fu nat cs (list pdcl) (pdr R)) fu nat cs (list pdcl) (pdr R))
   (lam R me mb mg mt mf ex ct cb gn gs ce ih fu cs
     (lrec pdcl (lam q (pdr R)) (pdmk R me ce fu)
       (lam c rest ih2 (nat_rect (lam q (pdr R))
         (pdmk R (mf cs) (pdflc ct cb gn gs ce cs) 0)
         (lam f ih3 (lrec nat (lam q (pdr R))
           (bool_rect (lam q (pdr R))
             (let r (ih f rest) (pdmk R (mg (pr1 c) (pr1 r)) (add (add 2 (pdand (gn (pr1 c)) (gs (pr1 c)))) (add (cb (pr1 c)) (pr1 (pr2 r)))) (pr2 (pr2 r))))
             (pdmk R (mb (pr1 c)) (cb (pr1 c)) f)
             (natgtb (gn (pr1 c)) 0))
           (lam t ts ih4
             (let ry (ih f (pdyes ex t cs))
               (let rn (ih (pr2 (pr2 ry)) (pdno t cs))
                 (let dg (add (add 2 (ct t)) (add (pr1 (pr2 ry)) (pr1 (pr2 rn))))
                   (let fl (pdflc ct cb gn gs ce cs)
                     (bool_rect (lam q (pdr R))
                       (pdmk R (mf cs) fl (pr2 (pr2 rn)))
                       (pdmk R (mt t (pr1 ry) (pr1 rn)) dg (pr2 (pr2 rn)))
                       (natgtb dg fl)))))))
           (pr2 c)))
         fu))
       cs)))
 (defn pddag (pi R UU me R mb (pi k nat R) mg (pi k nat r R R) mt (pi t nat y R n R R) mf (pi cs (list pdcl) R)
                 ex (pi t nat u nat bool) ct (pi t nat nat) cb (pi k nat nat) gn (pi k nat nat) gs (pi k nat nat) ce nat
                 n nat fu nat cs (list pdcl) (pdr R))
   (lam R me mb mg mt mf ex ct cb gn gs ce n (nat_rect (lam q (pi fu nat cs (list pdcl) (pdr R)))
     (lam fu cs (lrec pdcl (lam q (pdr R)) (pdmk R me ce fu) (lam c t ih (pdmk R (mf cs) (pdflc ct cb gn gs ce cs) fu)) cs))
     (lam m ih (pdstep R me mb mg mt mf ex ct cb gn gs ce ih))
     n)))
 (defn pdtree (pi R UU me R mb (pi k nat R) mg (pi k nat r R R) mt (pi t nat y R n R R) mf (pi cs (list pdcl) R)
                 ex (pi t nat u nat bool) ct (pi t nat nat) cb (pi k nat nat) gn (pi k nat nat) gs (pi k nat nat) ce nat
                 fu nat cs (list pdcl) (pdr R))
   (lam R me mb mg mt mf ex ct cb gn gs ce fu cs (pddag R me mb mg mt mf ex ct cb gn gs ce (pdmeas cs) fu cs))))

; the tree the proofs read, and what it answers: 0 for the else, k + 1 for clause k's body
(test
 (defind pdt () () (pde () pdt) (pdb (k nat) pdt) (pdg (k nat r pdt) pdt) (pdq (t nat y pdt n pdt) pdt) (pdf (cs (list pdcl)) pdt))
 ; the flat chain: the first clause whose tests and guards all hold
 (defn pdfirst (pi rho (pi t nat bool) g (pi k nat bool) cs (list pdcl) nat)
   (lam rho g cs (lrec pdcl (lam q nat) 0
     (lam d t ih (bool_rect (lam q nat) (succ (pr1 d)) ih (andb (lall nat rho (pr2 d)) (g (pr1 d))))) cs)))
 (defn pdev (pi rho (pi t nat bool) g (pi k nat bool) d pdt nat)
   (lam rho g d (pdt_rect (lam q nat) 0 (lam k (succ k))
     (lam k r ih (bool_rect (lam q nat) (succ k) ih (g k)))
     (lam t y ihy n ihn (bool_rect (lam q nat) ihy ihn (rho t)))
     (lam cs (pdfirst rho g cs))
     d))))

; --- what a yes and a no leave of the flat chain ---
(test
 (elq pdallfilt (pi rho (pi t nat bool) t nat ht (paths bool (rho t) true) l (list nat)
       (paths bool (lall nat rho (lfilter nat (lam x (negb (nateqb x t))) l)) (lall nat rho l)))
   (lam rho t ht l (ind l rfl (lam x tl ih (ifb (nateqb x t)
     (lam e (rw (sym (nateqbat (lam a (paths bool (rho a) true)) x t e ht)) ih))
     (lam e (cong (lam w (andb (rho x) w)) ih)))))))
 (elq pdanyex (pi rho (pi t nat bool) ex (pi t nat u nat bool) t nat ht (paths bool (rho t) true)
       hx (pi t nat u nat e1 (paths bool (rho t) true) e2 (paths bool (ex t u) true) (paths bool (rho u) false))
       l (list nat) h (paths bool (lany nat (ex t) l) true) (paths bool (lall nat rho l) false))
   (lam rho ex t ht hx l (ind l (lam h (absurd (nopathsfalsetotrue h)))
     (lam x tl ih (ifb (ex t x)
       (lam e h (rw (sym (hx t x ht e)) rfl))
       (lam e h (ifb (rho x) (lam e2 (ih h)) (lam e2 rfl))))))))
 (elq pdmemf (pi rho (pi t nat bool) t nat hf (paths bool (rho t) false) l (list nat)
       h (paths bool (lmem t l) true) (paths bool (lall nat rho l) false))
   (lam rho t hf l (ind l (lam h (absurd (nopathsfalsetotrue h)))
     (lam x tl ih (ifb (nateqb t x)
       (lam e h (rw (sym (nateqbat (lam a (paths bool (rho a) false)) x t (trans (nateqbsymm x t) e) hf)) rfl))
       (lam e h (ifb (rho x) (lam e2 (ih h)) (lam e2 rfl))))))))
 (elq pdfyes (pi rho (pi t nat bool) g (pi k nat bool) ex (pi t nat u nat bool) t nat ht (paths bool (rho t) true)
       hx (pi t nat u nat e1 (paths bool (rho t) true) e2 (paths bool (ex t u) true) (paths bool (rho u) false))
       cs (list pdcl) (paths nat (pdfirst rho g (pdyes ex t cs)) (pdfirst rho g cs)))
   (lam rho g ex t ht hx cs (ind cs rfl (lam d r ih (ifb (lmem t (pr2 d))
     (lam em (rw (sym (pdallfilt rho t ht (pr2 d))) (ifb (andb (lall nat rho (pr2 d)) (g (pr1 d))) (lam e rfl) (lam e ih))))
     (lam em (ifb (lany nat (ex t) (pr2 d))
       (lam ea (rw (sym (pdanyex rho ex t ht hx (pr2 d) ea)) ih))
       (lam ea (ifb (andb (lall nat rho (pr2 d)) (g (pr1 d))) (lam e rfl) (lam e ih))))))))))
 (elq pdfno (pi rho (pi t nat bool) g (pi k nat bool) t nat hf (paths bool (rho t) false) cs (list pdcl)
       (paths nat (pdfirst rho g (pdno t cs)) (pdfirst rho g cs)))
   (lam rho g t hf cs (ind cs rfl (lam d r ih (ifb (lmem t (pr2 d))
     (lam em (rw (sym (pdmemf rho t hf (pr2 d) em)) ih))
     (lam em (ifb (andb (lall nat rho (pr2 d)) (g (pr1 d))) (lam e rfl) (lam e ih)))))))))

; --- sound: the dag answers what the flat chain does, for any truth of the tests that keeps ex,
; --- a clause without guards passing its guards ---
(test
 (elq pdpick (pi rho (pi t nat bool) g (pi k nat bool) X nat b bool A (pdr pdt) B (pdr pdt)
       ha (paths nat (pdev rho g (pr1 A)) X) hb (paths nat (pdev rho g (pr1 B)) X)
       (paths nat (pdev rho g (pr1 (bool_rect (lam q (pdr pdt)) A B b))) X))
   (lam rho g X b A B ha hb (ifb b (lam e ha) (lam e hb))))
 (elq pdqpick (pi rho (pi t nat bool) g (pi k nat bool) X nat t nat y pdt n pdt
       hy (pi e (paths bool (rho t) true) (paths nat (pdev rho g y) X))
       hn (pi e (paths bool (rho t) false) (paths nat (pdev rho g n) X))
       (paths nat (pdev rho g (pdq t y n)) X))
   (lam rho g X t y n hy hn (ifb (rho t) (lam e (hy e)) (lam e (hn e)))))
 (elq pdarmsound (pi rho (pi t nat bool) g (pi k nat bool) ex (pi t nat u nat bool) ct (pi t nat nat) cb (pi k nat nat)
       gn (pi k nat nat) gs (pi k nat nat) ce nat
       hx (pi t nat u nat e1 (paths bool (rho t) true) e2 (paths bool (ex t u) true) (paths bool (rho u) false))
       hg (pi k nat e (paths bool (natgtb (gn k) 0) false) (paths bool (g k) true))
       ih (pi fu nat cs (list pdcl) (pdr pdt))
       IH (pi fu nat cs (list pdcl) (paths nat (pdev rho g (pr1 (ih fu cs))) (pdfirst rho g cs)))
       f nat k nat rest (list pdcl) ts (list nat)
       (paths nat (pdev rho g (pr1 (pdstep pdt pde pdb pdg pdq pdf ex ct cb gn gs ce ih (succ f) (lcons pdcl (tpair k ts) rest))))
                  (pdfirst rho g (lcons pdcl (tpair k ts) rest))))
   (lam rho g ex ct cb gn gs ce hx hg ih IH f k rest ts (ind ts
     (ifb (natgtb (gn k) 0)
       (lam e (cong (lam w (bool_rect (lam q nat) (succ k) w (g k))) (IH f rest)))
       (lam e (rw (sym (hg k e)) rfl)))
     (lam t ts2 ih4 (pdpick rho g _ _ _ _ rfl
       (pdqpick rho g _ t _ _
         (lam et (trans (IH f (pdyes ex t (lcons pdcl (tpair k (lcons nat t ts2)) rest)))
                        (pdfyes rho g ex t et hx (lcons pdcl (tpair k (lcons nat t ts2)) rest))))
         (lam et (trans (IH _ (pdno t (lcons pdcl (tpair k (lcons nat t ts2)) rest)))
                        (pdfno rho g t et (lcons pdcl (tpair k (lcons nat t ts2)) rest))))))))))
 (elq pdstepsound (pi rho (pi t nat bool) g (pi k nat bool) ex (pi t nat u nat bool) ct (pi t nat nat) cb (pi k nat nat)
       gn (pi k nat nat) gs (pi k nat nat) ce nat
       hx (pi t nat u nat e1 (paths bool (rho t) true) e2 (paths bool (ex t u) true) (paths bool (rho u) false))
       hg (pi k nat e (paths bool (natgtb (gn k) 0) false) (paths bool (g k) true))
       ih (pi fu nat cs (list pdcl) (pdr pdt))
       IH (pi fu nat cs (list pdcl) (paths nat (pdev rho g (pr1 (ih fu cs))) (pdfirst rho g cs)))
       fu nat cs (list pdcl)
       (paths nat (pdev rho g (pr1 (pdstep pdt pde pdb pdg pdq pdf ex ct cb gn gs ce ih fu cs))) (pdfirst rho g cs)))
   (lam rho g ex ct cb gn gs ce hx hg ih IH fu cs (ind cs rfl (lam c rest ih2 (nind fu rfl
     (lam f ih3 (pdarmsound rho g ex ct cb gn gs ce hx hg ih IH f (pr1 c) rest (pr2 c))))))))
 (elq pdsound (pi rho (pi t nat bool) g (pi k nat bool) ex (pi t nat u nat bool) ct (pi t nat nat) cb (pi k nat nat)
       gn (pi k nat nat) gs (pi k nat nat) ce nat
       hx (pi t nat u nat e1 (paths bool (rho t) true) e2 (paths bool (ex t u) true) (paths bool (rho u) false))
       hg (pi k nat e (paths bool (natgtb (gn k) 0) false) (paths bool (g k) true))
       n nat fu nat cs (list pdcl)
       (paths nat (pdev rho g (pr1 (pddag pdt pde pdb pdg pdq pdf ex ct cb gn gs ce n fu cs))) (pdfirst rho g cs)))
   (lam rho g ex ct cb gn gs ce hx hg n (nind n
     (lam fu cs (ind cs rfl (lam c t ih rfl)))
     (lam m ih (lam fu cs (pdstepsound rho g ex ct cb gn gs ce hx hg
       (pddag pdt pde pdb pdg pdq pdf ex ct cb gn gs ce m) ih fu cs))))))
 (elq pdtreesound (pi rho (pi t nat bool) g (pi k nat bool) ex (pi t nat u nat bool) ct (pi t nat nat) cb (pi k nat nat)
       gn (pi k nat nat) gs (pi k nat nat) ce nat
       hx (pi t nat u nat e1 (paths bool (rho t) true) e2 (paths bool (ex t u) true) (paths bool (rho u) false))
       hg (pi k nat e (paths bool (natgtb (gn k) 0) false) (paths bool (g k) true))
       fu nat cs (list pdcl)
       (paths nat (pdev rho g (pr1 (pdtree pdt pde pdb pdg pdq pdf ex ct cb gn gs ce fu cs))) (pdfirst rho g cs)))
   (lam rho g ex ct cb gn gs ce hx hg fu cs (pdsound rho g ex ct cb gn gs ce hx hg (pdmeas cs) fu cs))))

; --- exclusion: ek t says t is x = K for a constant K, tw t that it is two? x, ss t u that t and u
; --- read one subject, sk t u one constant. t and u never hold at once when both are x = K for
; --- two constants, or one is x = K and the other two? x: a constant is no pair
(test
 (defn pdex (pi ek (pi t nat bool) tw (pi t nat bool) ss (pi t nat u nat bool) sk (pi t nat u nat bool) t nat u nat bool)
   (lam ek tw ss sk t u (bool_rect (lam q bool)
     (bool_rect (lam q bool) (bool_rect (lam q bool) (negb (sk t u)) false (ss t u))
                             (bool_rect (lam q bool) (ss t u) false (tw u)) (ek u))
     (bool_rect (lam q bool) (bool_rect (lam q bool) (ss u t) false (ek u)) false (tw t))
     (ek t))))
 ; vs t the value of t's subject, kv t its constant's, pv v whether v is a pair
 (elq pdexsound (pi rho (pi t nat bool) ek (pi t nat bool) tw (pi t nat bool) ss (pi t nat u nat bool) sk (pi t nat u nat bool)
       vs (pi t nat nat) kv (pi t nat nat) pv (pi v nat bool)
       h0 (pi t nat e (paths bool (ek t) true) (paths bool (rho t) (nateqb (vs t) (kv t))))
       h1 (pi t nat e (paths bool (tw t) true) (paths bool (rho t) (pv (vs t))))
       hs (pi t nat u nat e (paths bool (ss t u) true) (paths nat (vs t) (vs u)))
       hk (pi t nat u nat e1 (paths bool (ek t) true) e2 (paths bool (ek u) true) e3 (paths bool (sk t u) false)
            (paths bool (nateqb (kv t) (kv u)) false))
       ha (pi t nat e (paths bool (ek t) true) (paths bool (pv (kv t)) false))
       t nat u nat e1 (paths bool (rho t) true) e2 (paths bool (pdex ek tw ss sk t u) true) (paths bool (rho u) false))
   (lam rho ek tw ss sk vs kv pv h0 h1 hs hk ha t u e1 (ifb (ek t)
     (lam et (ifb (ek u)
       (lam eu (ifb (ss t u)
         (lam es (ifb (sk t u)
           (lam ek2 e2 (absurd (nopathsfalsetotrue e2)))
           (lam ek2 e2 (rw (sym (h0 u eu)) (rw (hs t u es)
             (nateqbat (lam a (paths bool (nateqb a (kv u)) false)) (vs t) (kv t) (trans (sym (h0 t et)) e1) (hk t u et eu ek2)))))))
         (lam es e2 (absurd (nopathsfalsetotrue e2)))))
       (lam eu (ifb (tw u)
         (lam ew (ifb (ss t u)
           (lam es e2 (rw (sym (h1 u ew)) (rw (hs t u es)
             (nateqbat (lam a (paths bool (pv a) false)) (vs t) (kv t) (trans (sym (h0 t et)) e1) (ha t et)))))
           (lam es e2 (absurd (nopathsfalsetotrue e2)))))
         (lam ew e2 (absurd (nopathsfalsetotrue e2)))))))
     (lam et (ifb (tw t)
       (lam ew (ifb (ek u)
         (lam eu (ifb (ss u t)
           (lam es e2 (rw (sym (h0 u eu)) (ifb (nateqb (vs u) (kv u))
             (lam e3 (absurd (nopathsfalsetotrue
               (trans (sym (nateqbat (lam a (paths bool (pv a) false)) (vs u) (kv u) e3 (ha u eu)))
                      (trans (cong (lam w (pv w)) (hs u t es)) (trans (sym (h1 t ew)) e1))))))
             (lam e3 rfl))))
           (lam es e2 (absurd (nopathsfalsetotrue e2)))))
         (lam eu e2 (absurd (nopathsfalsetotrue e2)))))
       (lam ew e2 (absurd (nopathsfalsetotrue e2))))))))
 ; the dag over pdex answers what the flat chain does, from what the four recognizers mean
 (elq pdtreexsound (pi rho (pi t nat bool) g (pi k nat bool) ek (pi t nat bool) tw (pi t nat bool) ss (pi t nat u nat bool)
       sk (pi t nat u nat bool) vs (pi t nat nat) kv (pi t nat nat) pv (pi v nat bool)
       h0 (pi t nat e (paths bool (ek t) true) (paths bool (rho t) (nateqb (vs t) (kv t))))
       h1 (pi t nat e (paths bool (tw t) true) (paths bool (rho t) (pv (vs t))))
       hs (pi t nat u nat e (paths bool (ss t u) true) (paths nat (vs t) (vs u)))
       hk (pi t nat u nat e1 (paths bool (ek t) true) e2 (paths bool (ek u) true) e3 (paths bool (sk t u) false)
            (paths bool (nateqb (kv t) (kv u)) false))
       ha (pi t nat e (paths bool (ek t) true) (paths bool (pv (kv t)) false))
       ct (pi t nat nat) cb (pi k nat nat) gn (pi k nat nat) gs (pi k nat nat) ce nat
       hg (pi k nat e (paths bool (natgtb (gn k) 0) false) (paths bool (g k) true))
       fu nat cs (list pdcl)
       (paths nat (pdev rho g (pr1 (pdtree pdt pde pdb pdg pdq pdf (pdex ek tw ss sk) ct cb gn gs ce fu cs))) (pdfirst rho g cs)))
   (lam rho g ek tw ss sk vs kv pv h0 h1 hs hk ha ct cb gn gs ce hg fu cs
     (pdtreesound rho g (pdex ek tw ss sk) ct cb gn gs ce (pdexsound rho ek tw ss sk vs kv pv h0 h1 hs hk ha) hg fu cs))))

; --- order: a test is asked only where its clause's earlier tests held. ys are the tests answered
; --- yes on the path, O k clause k's tests, ks the clauses; a live clause keeps its tests not in ys,
; --- in order, so the flat chain asks each after its clause's earlier ones too
(test
 (defn pdkeep (pi ys (list nat) x nat bool) (lam ys x (negb (lmem x ys))))
 (defn pdinv (pi O (pi k nat (list nat)) ks (list nat) ys (list nat) cs (list pdcl) UU)
   (lam O ks ys cs (lrec pdcl (lam q UU) unit
     (lam d r ih (total2 e1 (paths bool (lmem (pr1 d) ks) true)
                   (total2 e2 (paths (list nat) (pr2 d) (lfilter nat (pdkeep ys) (O (pr1 d)))) ih))) cs)))
 ; t sits in l with every test before it in ys
 (defn pdafter (pi ys (list nat) t nat l (list nat) bool)
   (lam ys t l (lrec nat (lam q bool) false (lam x tl ih (bool_rect (lam q bool) true (andb (lmem x ys) ih) (nateqb x t))) l)))
 (defn pdsafe (pi O (pi k nat (list nat)) ks (list nat) d pdt ys (list nat) UU)
   (lam O ks d (pdt_rect (lam q (pi ys (list nat) UU))
     (lam ys unit)
     (lam k ys (paths bool (lall nat (lam x (lmem x ys)) (O k)) true))
     (lam k r ih ys (total2 e (paths bool (lall nat (lam x (lmem x ys)) (O k)) true) (ih ys)))
     (lam t y ihy n ihn ys (total2 k nat (total2 e1 (paths bool (lmem k ks) true)
       (total2 e2 (paths bool (pdafter ys t (O k)) true) (total2 e3 (ihy (lcons nat t ys)) (ihn ys))))))
     (lam cs ys (pdinv O ks ys cs))
     d)))
 ; each clause's own tests, before any answer
 (defn pdown (pi O (pi k nat (list nat)) ks (list nat) cs (list pdcl) UU)
   (lam O ks cs (lrec pdcl (lam q UU) unit
     (lam d r ih (total2 e1 (paths bool (lmem (pr1 d) ks) true) (total2 e2 (paths (list nat) (pr2 d) (O (pr1 d))) ih))) cs))))

(test
 (elq pdnilcons (pi x nat r (list nat) h (paths (list nat) (lcons nat x r) (lnil nat)) empty)
   (lam x r h (nopathsfalsetotrue (cong (lam l (lrec nat (lam q bool) true (lam a b c false) l)) h))))
 (elq pdhead (pi x nat y nat r (list nat) s (list nat) h (paths (list nat) (lcons nat x r) (lcons nat y s)) (paths nat x y))
   (lam x y r s h (cong (lam l (lrec nat (lam q nat) x (lam a b c a) l)) h)))
 (elq pdkeepnil (pi l (list nat) (paths (list nat) (lfilter nat (pdkeep (lnil nat)) l) l))
   (lam l (ind l rfl (lam x tl ih (cong (lam w (lcons nat x w)) ih)))))
 (elq pdfilt2 (pi ys (list nat) t nat l (list nat)
       (paths (list nat) (lfilter nat (lam x (negb (nateqb x t))) (lfilter nat (pdkeep ys) l)) (lfilter nat (pdkeep (lcons nat t ys)) l)))
   (lam ys t l (ind l rfl (lam x tl ih (ifb (lmem x ys)
     (lam e2 (ifb (nateqb x t) (lam e ih) (lam e ih)))
     (lam e2 (ifb (nateqb x t) (lam e ih) (lam e (cong (lam w (lcons nat x w)) ih)))))))))
 (elq pdfiltout (pi ys (list nat) t nat l (list nat) h (paths bool (lmem t (lfilter nat (pdkeep ys) l)) false)
       (paths (list nat) (lfilter nat (pdkeep (lcons nat t ys)) l) (lfilter nat (pdkeep ys) l)))
   (lam ys t l (ind l (lam h rfl) (lam x tl ih (ifb (nateqb x t)
     (lam e (ifb (lmem x ys)
       (lam e2 h (ih h))
       (lam e2 h (absurd (nopathsfalsetotrue (trans (sym h) (cong (lam w (orb w (lmem t (lfilter nat (pdkeep ys) tl)))) (trans (sym (nateqbsymm x t)) e))))))))
     (lam e (ifb (lmem x ys)
       (lam e2 h (ih h))
       (lam e2 h (cong (lam w (lcons nat x w)) (ih (orbfalser (nateqb t x) (lmem t (lfilter nat (pdkeep ys) tl)) h)))))))))))
 (elq pdfiltnil (pi ys (list nat) l (list nat) h (paths (list nat) (lfilter nat (pdkeep ys) l) (lnil nat))
       (paths bool (lall nat (lam x (lmem x ys)) l) true))
   (lam ys l (ind l (lam h rfl) (lam x tl ih (ifb (lmem x ys)
     (lam e h (ih h))
     (lam e h (absurd (pdnilcons x _ h))))))))
 (elq pdfiltcons (pi ys (list nat) t nat r (list nat) l (list nat) h (paths (list nat) (lfilter nat (pdkeep ys) l) (lcons nat t r))
       (paths bool (pdafter ys t l) true))
   (lam ys t r l (ind l (lam h (absurd (pdnilcons t r (sym h)))) (lam x tl ih (ifb (lmem x ys)
     (lam e h (ifb (nateqb x t) (lam e2 rfl) (lam e2 (ih h))))
     (lam e h (ifb (nateqb x t) (lam e2 rfl)
       (lam e2 (absurd (nopathsfalsetotrue (trans (sym e2)
         (trans (cong (lam w (nateqb w t)) (pdhead x t (lfilter nat (pdkeep ys) tl) r h)) (nateqbrefl t))))))))))))))

(test
 (elq pdyesinv (pi O (pi k nat (list nat)) ks (list nat) ys (list nat) t nat ex (pi t nat u nat bool) cs (list pdcl)
       H (pdinv O ks ys cs) (pdinv O ks (lcons nat t ys) (pdyes ex t cs)))
   (lam O ks ys t ex cs (ind cs (lam H tt) (lam d r ih (lam H (ifb (lmem t (pr2 d))
     (lam em (tpair (pr1 H) (tpair (trans (cong (lam l (lfilter nat (lam x (negb (nateqb x t))) l)) (pr1 (pr2 H))) (pdfilt2 ys t (O (pr1 d))))
                                   (ih (pr2 (pr2 H))))))
     (lam em (ifb (lany nat (ex t) (pr2 d))
       (lam ea (ih (pr2 (pr2 H))))
       (lam ea (tpair (pr1 H) (tpair (trans (pr1 (pr2 H)) (sym (pdfiltout ys t (O (pr1 d))
                                        (trans (sym (cong (lam l (lmem t l)) (pr1 (pr2 H)))) em))))
                                     (ih (pr2 (pr2 H))))))))))))))
 (elq pdnoinv (pi O (pi k nat (list nat)) ks (list nat) ys (list nat) t nat cs (list pdcl)
       H (pdinv O ks ys cs) (pdinv O ks ys (pdno t cs)))
   (lam O ks ys t cs (ind cs (lam H tt) (lam d r ih (lam H (ifb (lmem t (pr2 d))
     (lam em (ih (pr2 (pr2 H))))
     (lam em (tpair (pr1 H) (tpair (pr1 (pr2 H)) (ih (pr2 (pr2 H))))))))))))
 (elq pdowninv (pi O (pi k nat (list nat)) ks (list nat) cs (list pdcl) H (pdown O ks cs) (pdinv O ks (lnil nat) cs))
   (lam O ks cs (ind cs (lam H tt) (lam d r ih (lam H
     (tpair (pr1 H) (tpair (trans (pr1 (pr2 H)) (sym (pdkeepnil (O (pr1 d))))) (ih (pr2 (pr2 H)))))))))))

(test
 (elq pdpicks (pi O (pi k nat (list nat)) ks (list nat) ys (list nat) b bool A (pdr pdt) B (pdr pdt)
       ha (pdsafe O ks (pr1 A) ys) hb (pdsafe O ks (pr1 B) ys)
       (pdsafe O ks (pr1 (bool_rect (lam q (pdr pdt)) A B b)) ys))
   (lam O ks ys b A B ha hb (ifb b (lam e ha) (lam e hb))))
 (elq pdarmsafe (pi O (pi k nat (list nat)) ks (list nat) ex (pi t nat u nat bool) ct (pi t nat nat) cb (pi k nat nat)
       gn (pi k nat nat) gs (pi k nat nat) ce nat
       ih (pi fu nat cs (list pdcl) (pdr pdt))
       IH (pi fu nat cs (list pdcl) ys (list nat) H (pdinv O ks ys cs) (pdsafe O ks (pr1 (ih fu cs)) ys))
       f nat k nat rest (list pdcl) ts (list nat) ys (list nat) H (pdinv O ks ys (lcons pdcl (tpair k ts) rest))
       (pdsafe O ks (pr1 (pdstep pdt pde pdb pdg pdq pdf ex ct cb gn gs ce ih (succ f) (lcons pdcl (tpair k ts) rest))) ys))
   (lam O ks ex ct cb gn gs ce ih IH f k rest ts (ind ts
     (lam ys H (ifb (natgtb (gn k) 0)
       (lam e (tpair (pdfiltnil ys (O k) (sym (pr1 (pr2 H)))) (IH f rest ys (pr2 (pr2 H)))))
       (lam e (pdfiltnil ys (O k) (sym (pr1 (pr2 H)))))))
     (lam t ts2 ih4 (lam ys H (pdpicks O ks ys _ _ _ H
       (tpair k (tpair (pr1 H) (tpair (pdfiltcons ys t ts2 (O k) (sym (pr1 (pr2 H))))
         (tpair (IH f (pdyes ex t (lcons pdcl (tpair k (lcons nat t ts2)) rest)) (lcons nat t ys)
                    (pdyesinv O ks ys t ex (lcons pdcl (tpair k (lcons nat t ts2)) rest) H))
                (IH (pr2 (pr2 (ih f (pdyes ex t (lcons pdcl (tpair k (lcons nat t ts2)) rest))))) (pdno t (lcons pdcl (tpair k (lcons nat t ts2)) rest)) ys
                    (pdnoinv O ks ys t (lcons pdcl (tpair k (lcons nat t ts2)) rest) H))))))))))))
 (elq pdstepsafe (pi O (pi k nat (list nat)) ks (list nat) ex (pi t nat u nat bool) ct (pi t nat nat) cb (pi k nat nat)
       gn (pi k nat nat) gs (pi k nat nat) ce nat
       ih (pi fu nat cs (list pdcl) (pdr pdt))
       IH (pi fu nat cs (list pdcl) ys (list nat) H (pdinv O ks ys cs) (pdsafe O ks (pr1 (ih fu cs)) ys))
       fu nat cs (list pdcl) ys (list nat) H (pdinv O ks ys cs)
       (pdsafe O ks (pr1 (pdstep pdt pde pdb pdg pdq pdf ex ct cb gn gs ce ih fu cs)) ys))
   (lam O ks ex ct cb gn gs ce ih IH fu cs (ind cs (lam ys H tt) (lam c rest ih2 (nind fu (lam ys H H)
     (lam f ih3 (pdarmsafe O ks ex ct cb gn gs ce ih IH f (pr1 c) rest (pr2 c))))))))
 (elq pddagsafe (pi O (pi k nat (list nat)) ks (list nat) ex (pi t nat u nat bool) ct (pi t nat nat) cb (pi k nat nat)
       gn (pi k nat nat) gs (pi k nat nat) ce nat n nat fu nat cs (list pdcl) ys (list nat) H (pdinv O ks ys cs)
       (pdsafe O ks (pr1 (pddag pdt pde pdb pdg pdq pdf ex ct cb gn gs ce n fu cs)) ys))
   (lam O ks ex ct cb gn gs ce n (nind n
     (lam fu cs (ind cs (lam ys H tt) (lam c t ih (lam ys H H))))
     (lam m ih (lam fu cs (pdstepsafe O ks ex ct cb gn gs ce (pddag pdt pde pdb pdg pdq pdf ex ct cb gn gs ce m) ih fu cs))))))
 ; the laid tree asks each test after its clause's earlier tests held, and a guard or a body after all
 (elq pdtreesafe (pi O (pi k nat (list nat)) ks (list nat) ex (pi t nat u nat bool) ct (pi t nat nat) cb (pi k nat nat)
       gn (pi k nat nat) gs (pi k nat nat) ce nat fu nat cs (list pdcl) H (pdown O ks cs)
       (pdsafe O ks (pr1 (pdtree pdt pde pdb pdg pdq pdf ex ct cb gn gs ce fu cs)) (lnil nat)))
   (lam O ks ex ct cb gn gs ce fu cs H
     (pddagsafe O ks ex ct cb gn gs ce (pdmeas cs) fu cs (lnil nat) (pdowninv O ks cs H)))))
