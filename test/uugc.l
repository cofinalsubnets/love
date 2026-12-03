; test/uugc.l -- the generational minor in uu, young the nursery and the survivors before it: it is
; sound under a complete write barrier, leaves its rem set complete again, its work is bounded by
; the young, and its cheney drain is an exact fixpoint.
; a list and reach are declared families

; lists, lif, ldest and neg are test/uu.l's

; --- the model: an object is an address and its out-edges, a region a list of them ---
(test
 (defn gnl UU (list nat))
 (defn gobj UU (total2 a nat gnl))
 (defn greg UU (list gobj))
 (defn gnatb (pi a nat b nat bool)
   (lam a b (coprod_rect (lam c bool) (lam e true) (lam ne false) (isdeceqnat a b))))
 (defn gedges (pi a nat r greg gnl)
   (lam a r (lrec gobj (lam q gnl) (lnil nat)
     (lam o t ih (lif gnl (gnatb a (pr1 o)) (pr2 o) ih)) r)))
 (defn gin (pi b nat l gnl UU)
   (lam b l (lrec nat (lam q UU) empty (lam x t ih (coprod (paths nat x b) ih)) l)))
 (defn gfst (pi r greg gnl)
   (lam r (lrec gobj (lam q gnl) (lnil nat) (lam o t ih (lcons nat (pr1 o) ih)) r)))
 (defn gpresent (pi a nat r greg UU) (lam a r (gin a (gfst r))))
 (defn gany (pi a nat l gnl bool)
   (lam a l (lrec nat (lam q bool) false (lam x t ih (lif bool (gnatb a x) true ih)) l)))
 (defn gpresentb (pi a nat r greg bool) (lam a r (gany a (gfst r))))
 (defn gfilter (pi f (pi x nat bool) l gnl gnl)
   (lam f l (lrec nat (lam q gnl) (lnil nat)
     (lam x t ih (lif gnl (f x) (lcons nat x ih) ih)) l)))
 (defn gflat (pi f (pi x nat gnl) l gnl gnl)
   (lam f l (lrec nat (lam q gnl) (lnil nat) (lam x t ih (lcat nat (f x) ih)) l)))
 ; reachability, an absent object a dead end: a seed, or an edge from a reached object
 (defind greach (r greg s gnl) (a nat)
   (gseed (a nat h (gin a s)) (greach r s a))
   (gstep (a nat b nat h (greach r s a) i (gin b (gedges a r))) (greach r s b)))
 (defn gyoung (pi nur greg roots gnl gnl) (lam nur roots (gfilter (lam a (gpresentb a nur)) roots)))
 (defn gremyoung (pi nur greg old greg rem gnl gnl)
   (lam nur old rem (gflat (lam oa (gfilter (lam y (gpresentb y nur)) (gedges oa old))) rem)))
 (defn gseeds (pi nur greg old greg rem gnl roots gnl gnl)
   (lam nur old rem roots (lcat nat (gyoung nur roots) (gremyoung nur old rem))))
 (defn gremcomplete (pi nur greg old greg rem gnl UU)
   (lam nur old rem (pi a nat y nat h (gpresent a old) i (gin y (gedges a old)) j (gpresent y nur) (gin a rem))))
 (defn gdisjoint (pi nur greg old greg UU)
   (lam nur old (pi a nat h (gpresent a nur) (neg (gpresent a old))))))

; --- the model computes: 1 and 2 reach each other and 3; 9 is dead, 7 absent, and the drain says so ---
(test
 (defn gl2 (pi a nat b nat gnl) (lam a b (lcons nat a (lcons nat b (lnil nat)))))
 (defn gr3 greg
   (lcons gobj (tpair 1 (lcons nat 2 (lnil nat)))
     (lcons gobj (tpair 2 (gl2 1 3))
       (lcons gobj (tpair 3 (lnil nat))
         (lcons gobj (tpair 9 (lcons nat 1 (lnil nat))) (lnil gobj))))))
 (vof 0 'true = vof 0 '(gpresentb 9 gr3))
 (vof 0 'false = vof 0 '(gpresentb 7 gr3))
 ((vof 0 '(gl2 1 3)) = (vof 0 '(gedges 2 gr3)))
 ((vof 0 '(lnil nat)) = (vof 0 '(gedges 7 gr3))))

; --- reach's induction: its recursor, the motive blind to the derivation ---
(test
 (defq greachind
   (pi r greg s gnl P (pi a nat UU)
       hs (pi a nat h (gin a s) (P a))
       ht (pi a nat b nat h (greach r s a) p (P a) i (gin b (gedges a r)) (P b))
       a nat h (greach r s a) (P a))
   (lam r s P (greach_rect r s (lam a h (P a))))))

; --- gnatb reads as equality ---
(test
 (elfold '(gnl greg gseeds gyoung gremyoung lif lcat gedges gfst gany gpresentb gpresent gin gfilter gflat gnodup ggray gcond gdel gcheney gnatb add))

(elq gnatbeq (pi a nat b nat h (paths bool (gnatb a b) true) (paths nat a b))
   (lam a b (cases (isdeceqnat a b) (lam e h e) (lam ne h (absurd (nopathsfalsetotrue h))))))
 (elq gnatbne (pi a nat b nat h (paths bool (gnatb a b) false) (neg (paths nat a b)))
   (lam a b (cases (isdeceqnat a b) (lam e h (absurd (nopathstruetofalse h))) (lam ne h ne))))
 (elq gnatbrefl (pi a nat (paths bool (gnatb a a) true))
   (lam a (cases (isdeceqnat a a) (lam e rfl) (lam ne (absurd (ne rfl))))))
 (elq gnatbt (pi a nat b nat e (paths nat a b) (paths bool (gnatb a b) true))
   (lam a b e (rw e (gnatbrefl a)))))

; --- membership: presentb reads as present, and app and filter and flat keep it ---
(test
 (elq gany2in (pi a nat l gnl h (paths bool (gany a l) true) (gin a l))
   (lam a l (ind l
      (lam h (absurd (nopathsfalsetotrue h)))
      (lam x t ih (ifb (gnatb a x)
        (lam e h (ii1 (sym (gnatbeq _ _ e))))
        (lam e h (ii2 (ih h))))))))
 (elq gin2any (pi a nat l gnl h (gin a l) (paths bool (gany a l) true))
   (lam a l (ind l
      (lam h (absurd h))
      (lam x t ih h (ifb (gnatb a x)
        (lam e rfl)
        (lam e (cases h (lam p (absurd (gnatbne _ _ e (sym p)))) (lam p (ih p)))))))))
 (elq ginappl (pi b nat l gnl m gnl h (gin b l) (gin b (lcat nat l m)))
   (lam b l m (ind l
      (lam h (absurd h))
      (lam x t ih h (cases h (lam p (ii1 p)) (lam p (ii2 (ih p))))))))
 (elq ginappr (pi b nat l gnl m gnl h (gin b m) (gin b (lcat nat l m)))
   (lam b l m h (ind l h (lam x t ih (ii2 ih)))))
 (elq ginappor (pi b nat l gnl m gnl h (gin b (lcat nat l m)) (coprod (gin b l) (gin b m)))
   (lam b l m (ind l
      (lam h (ii2 h))
      (lam x t ih h (cases h
        (lam p (ii1 (ii1 p)))
        (lam p (cases (ih p) (lam p2 (ii1 (ii2 p2))) (lam p2 (ii2 p2)))))))))
 (elq gfilterin (pi f (pi x nat bool) y nat l gnl h (gin y l) hf (paths bool (f y) true) (gin y (gfilter f l)))
   (lam f y l (ind l
      (lam h hf (absurd h))
      (lam x t ih h hf (ifb (f x)
        (lam e (cases h (lam p (ii1 p)) (lam p (ii2 (ih p hf)))))
        (lam e (cases h
          (lam p (absurd (nopathsfalsetotrue (trans (sym e) (trans (cong f p) hf)))))
          (lam p (ih p hf)))))))))
 (elq ginflat (pi f (pi x nat gnl) y nat a nat l gnl h (gin a l) i (gin y (f a)) (gin y (gflat f l)))
   (lam f y a l (ind l
      (lam h i (absurd h))
      (lam x t ih h i (cases h
        (lam p (ginappl y (f x) (gflat f t) (rw (sym p) i)))
        (lam p (ginappr y (f x) (gflat f t) (ih p i)))))))))

; --- edges: an absent address has none, an edge witnesses its source, an append reads through ---
(test
 (elq gedgesabsent (pi a nat r greg h (neg (gpresent a r)) (paths gnl (gedges a r) (lnil nat)))
   (lam a r (ind r
      (lam h rfl)
      (lam o t ih h (ifb (gnatb a (pr1 o))
        (lam e (absurd (h (ii1 (sym (gnatbeq _ _ e))))))
        (lam e (ih (lam p (h (ii2 p))))))))))
 (elq gedgespresent (pi a nat b nat r greg h (gin b (gedges a r)) (gpresent a r))
   (lam a b r (ind r
      (lam h (absurd h))
      (lam o t ih (ifb (gnatb a (pr1 o))
        (lam e h (ii1 (sym (gnatbeq _ _ e))))
        (lam e h (ii2 (ih h))))))))
 (elq gedgesappl (pi a nat p greg q greg h (gpresent a p) (paths gnl (gedges a (lcat gobj p q)) (gedges a p)))
   (lam a p q (ind p
      (lam h (absurd h))
      (lam o t ih h (ifb (gnatb a (pr1 o))
        (lam e rfl)
        (lam e (cases h
          (lam m (absurd (gnatbne _ _ e (sym m))))
          (lam m (ih m)))))))))
 (elq gedgesappr (pi a nat p greg q greg h (neg (gpresent a p)) (paths gnl (gedges a (lcat gobj p q)) (gedges a q)))
   (lam a p q (ind p
      (lam h rfl)
      (lam o t ih h (ifb (gnatb a (pr1 o))
        (lam e (absurd (h (ii1 (sym (gnatbeq _ _ e))))))
        (lam e (ih (lam m (h (ii2 m)))))))))))

; --- a complete barrier loses no live young object ---
(test
 (elq gindec (pi a nat l gnl (coprod (gin a l) (neg (gin a l))))
   (lam a l (ifb (gany a l)
      (lam e (ii1 (gany2in _ _ e)))
      (lam e (ii2 (lam h (nopathstruetofalse (trans (sym (gin2any _ _ h)) e))))))))
 (elq gbarriersound (pi nur greg old greg rem gnl roots gnl hd (gdisjoint nur old) hr (gremcomplete nur old rem)
       y nat py (gpresent y nur) ry (greach (lcat gobj nur old) roots y)
       (greach nur (gseeds nur old rem roots) y))
   (lam nur old rem roots hd hr y py ry
     ((greachind (lcat gobj nur old) roots
       (lam a (pi p (gpresent a nur) (greach nur (gseeds nur old rem roots) a)))
       (lam a h p (gseed _ _ a (ginappl a (gyoung nur roots) (gremyoung nur old rem)
         (gfilterin (lam w (gpresentb w nur)) a roots h (gin2any a (gfst nur) p)))))
       (lam a b hra ih i p (cases (gindec a (gfst nur))
         (lam an (gstep _ _ a b (ih an) (rw (gedgesappl a nur old an) i)))
         (lam an (let j (the (gin b (gedges a old)) (rw (gedgesappr a nur old an) i))
           (gseed _ _ b (ginappr b (gyoung nur roots) (gremyoung nur old rem)
             (ginflat (lam oa (gfilter (lam w (gpresentb w nur)) (gedges oa old))) b a rem
               (hr a b (gedgespresent a b old j) j p)
               (gfilterin (lam w (gpresentb w nur)) b (gedges a old) j (gin2any b (gfst nur) p)))))))))
       y ry) py)))
 (defq gminorloses
   (pi nur greg old greg rem gnl roots gnl y nat hd (gdisjoint nur old) py (gpresent y nur)
       ry (greach (lcat gobj nur old) roots y)
       lost (neg (greach nur (gseeds nur old rem roots) y))
       (neg (gremcomplete nur old rem)))
   (lam nur old rem roots y hd py ry lost
     (lam hr (lost (gbarriersound nur old rem roots hd hr y py ry))))))

; --- the pause bound: survivors never outnumber the nursery, and old does not appear ---
(test
 (defn gnodup (pi l gnl UU)
   (lam l (lrec nat (lam q UU) unit (lam x t ih (total2 u (neg (gin x t)) ih)) l)))
 (defn gincl (pi l gnl m gnl UU) (lam l m (pi y nat h (gin y l) (gin y m))))
 (defn gdel (pi x nat m gnl gnl)
   (lam x m (lrec nat (lam q gnl) (lnil nat)
     (lam z t ih (lif gnl (gnatb x z) t (lcons nat z ih))) m)))
 (elq gdellen (pi x nat m gnl h (gin x m) (paths nat (llen nat m) (succ (llen nat (gdel x m)))))
   (lam x m (ind m
      (lam h (absurd h))
      (lam z t ih h (ifb (gnatb x z)
        (lam e rfl)
        (lam e (cases h
          (lam p (absurd (gnatbne _ _ e (sym p))))
          (lam p (cong (lam n (succ n)) (ih p))))))))))
 (elq gdelin (pi x nat y nat ne (neg (paths nat y x)) m gnl h (gin y m) (gin y (gdel x m)))
   (lam x y ne m (ind m
      (lam h h)
      (lam z t ih h (ifb (gnatb x z)
        (lam e (cases h (lam p (absurd (ne (sym (trans (gnatbeq _ _ e) p))))) (lam p p)))
        (lam e (cases h (lam p (ii1 p)) (lam p (ii2 (ih p))))))))))
 (elq gpigeon (pi l gnl nd (gnodup l) m gnl inc (gincl l m) (paths bool (natgtb (llen nat l) (llen nat m)) false))
   (lam l (ind l
      (lam nd m inc rfl)
      (lam x t ih nd m inc
        (rw (sym (gdellen x m (inc x (ii1 rfl))))
          (ih (pr2 nd) (gdel x m)
            (lam y hy (gdelin x y (lam p ((pr1 nd) (rw p hy))) m (inc y (ii2 hy))))))))))
 (elq gfstlen (pi r greg (paths nat (llen nat (gfst r)) (llen gobj r)))
   (lam r (ind r rfl (lam o t ih (cong (lam n (succ n)) ih)))))
 (defn gpromoted (pi nur greg seeds gnl y nat UU)
   (lam nur seeds y (total2 u (gpresent y nur) (greach nur seeds y))))
 (elq gminorbounded (pi nur greg seeds gnl l gnl nd (gnodup l) all (pi y nat h (gin y l) (gpromoted nur seeds y))
       (paths bool (natgtb (llen nat l) (llen gobj nur)) false))
   (lam nur seeds l nd all (rw (gfstlen nur) (gpigeon l nd (gfst nur) (lam y h (pr1 (all y h))))))))

; --- tenured growth that keeps no pointer into the nursery leaves the survivors the same ---
(test
 (elq gfilternone (pi f (pi x nat bool) es gnl h (pi y nat i (gin y es) (paths bool (f y) false))
       (paths gnl (gfilter f es) (lnil nat)))
   (lam f es (ind es
      (lam h rfl)
      (lam x t ih h (ifb (f x)
        (lam e (absurd (nopathstruetofalse (trans (sym e) (h x (ii1 rfl))))))
        (lam e (ih (lam y i (h y (ii2 i))))))))))
 (elq gflatext (pi f (pi x nat gnl) g (pi x nat gnl) l gnl h (pi x nat i (gin x l) (paths gnl (f x) (g x)))
       (paths gnl (gflat f l) (gflat g l)))
   (lam f g l (ind l
      (lam h rfl)
      (lam x t ih h (trans
        (cong (lam w (lcat nat w (gflat f t))) (h x (ii1 rfl)))
        (cong (lam w (lcat nat (g x) w)) (ih (lam y i (h y (ii2 i))))))))))
 (defn gtenureblind (pi nur greg ext greg UU)
   (lam nur ext (pi a nat y nat i (gin y (gedges a ext)) (neg (gpresent y nur)))))
 (elq gseedsblind (pi nur greg old greg ext greg rem gnl roots gnl hb (gtenureblind nur ext)
       (paths gnl (gseeds nur (lcat gobj old ext) rem roots) (gseeds nur old rem roots)))
   (lam nur old ext rem roots hb
     (cong (lam w (lcat nat (gyoung nur roots) w))
       (gflatext
         (lam oa (gfilter (lam w (gpresentb w nur)) (gedges oa (lcat gobj old ext))))
         (lam oa (gfilter (lam w (gpresentb w nur)) (gedges oa old)))
         rem
         (lam oa i (cases (gindec oa (gfst old))
           (lam hp (cong (gfilter (lam w (gpresentb w nur))) (gedgesappl oa old ext hp)))
           (lam hq (trans
             (cong (gfilter (lam w (gpresentb w nur))) (gedgesappr oa old ext hq))
             (trans
               (gfilternone (lam w (gpresentb w nur)) (gedges oa ext)
                 (lam y hy (ifb (gpresentb y nur)
                   (lam e (absurd (hb oa y hy (gany2in _ _ e))))
                   (lam e rfl))))
               (sym (cong (gfilter (lam w (gpresentb w nur))) (gedgesabsent oa old hq))))))))))))
 (defn giff (pi A UU B UU UU) (lam A B (total2 f (pi a A B) (pi b B A))))
 (elq gminorflat (pi nur greg old greg ext greg rem gnl roots gnl y nat hb (gtenureblind nur ext)
       (giff (gpromoted nur (gseeds nur (lcat gobj old ext) rem roots) y)
             (gpromoted nur (gseeds nur old rem roots) y)))
   (lam nur old ext rem roots y hb (tpair
     (lam h (rw (gseedsblind nur old ext rem roots hb) h))
     (lam h (rw (sym (gseedsblind nur old ext rem roots hb)) h))))))

; --- graying: a present, unseen target goes gray, and counts as seen for the next edge ---
(test
 (defn gcond (pi r greg s gnl b nat bool)
   (lam r s b (andb (gpresentb b r) (negb (gany b s)))))
 (defn ggray (pi r greg s gnl es gnl gnl)
   (lam r s es
     ((lrec nat (lam q (pi c gnl gnl))
        (lam c (lnil nat))
        (lam b t ih c (lif gnl (gcond r c b) (lcons nat b (ih (lcons nat b c))) (ih c)))
        es)
      s)))
 (elq gcondp (pi r greg s gnl e nat h (paths bool (gcond r s e) true) (gpresent e r))
   (lam r s e (ifb (gpresentb e r)
     (lam x h (gany2in _ _ x))
     (lam x h (absurd (nopathsfalsetotrue h))))))
 (elq gcondn (pi r greg s gnl e nat h (paths bool (gcond r s e) true) (neg (gin e s)))
   (lam r s e (ifb (gpresentb e r)
     (lam x (ifb (gany e s)
       (lam y h (absurd (nopathsfalsetotrue h)))
       (lam y h hin (nopathstruetofalse (trans (sym (gin2any _ _ hin)) y)))))
     (lam x h (absurd (nopathsfalsetotrue h))))))
 (elq gnotany (pi a nat l gnl h (neg (gin a l)) (paths bool (gany a l) false))
   (lam a l h (ifb (gany a l) (lam e (absurd (h (gany2in _ _ e)))) (lam e rfl))))
 (elq gcondt (pi r greg s gnl e nat hp (gpresent e r) hq (neg (gin e s)) (paths bool (gcond r s e) true))
   (lam r s e hp hq (trans
     (cong (lam w (andb w (negb (gany e s)))) (gin2any e (gfst r) hp))
     (cong negb (gnotany e s hq)))))
 (elq gcondf (pi r greg s gnl e nat h (paths bool (gcond r s e) false) hp (gpresent e r) (gin e s))
   (lam r s e h hp (cases (gindec e s)
     (lam i i)
     (lam n (absurd (nopathstruetofalse (trans (sym (gcondt r s e hp n)) h)))))))
 (elq gcondno (pi r greg s gnl e nat h (coprod (paths bool (gpresentb e r) false) (gin e s))
       (paths bool (gcond r s e) false))
   (lam r s e h (cases h
     (lam p (cong (lam w (andb w (negb (gany e s)))) p))
     (lam i (ifb (gpresentb e r) (lam x (cong negb (gin2any e s i))) (lam x rfl))))))
 (elq ggraysub (pi r greg s gnl es gnl b nat h (gin b (ggray r s es)) (gin b es))
   (lam r s es b (rev s (ind es
     (lam c h h)
     (lam e t ih c (ifb (gcond r c e)
       (lam x h (cases h (lam p (ii1 p)) (lam p (ii2 (ih (lcons nat e c) p)))))
       (lam x h (ii2 (ih c h)))))))))
 (elq ggraypresent (pi r greg s gnl es gnl b nat h (gin b (ggray r s es)) (gpresent b r))
   (lam r s es b (rev s (ind es
     (lam c h (absurd h))
     (lam e t ih c (ifb (gcond r c e)
       (lam x h (cases h (lam p (rw p (gcondp r c e x))) (lam p (ih (lcons nat e c) p))))
       (lam x h (ih c h))))))))
 (elq ggraynew (pi r greg s gnl es gnl b nat h (gin b (ggray r s es)) (neg (gin b s)))
   (lam r s es b (rev s (ind es
     (lam c h (absurd h))
     (lam e t ih c (ifb (gcond r c e)
       (lam x h (cases h (lam p (rw p (gcondn r c e x))) (lam p (lam i (ih (lcons nat e c) p (ii2 i))))))
       (lam x h (ih c h))))))))
 (elq ggraynodup (pi r greg s gnl es gnl (gnodup (ggray r s es)))
   (lam r s es (rev s (ind es
     (lam c tt)
     (lam e t ih c (ifb (gcond r c e)
       (lam x (tpair (lam i (ggraynew r (lcons nat e c) t e i (ii1 rfl))) (ih (lcons nat e c))))
       (lam x (ih c))))))))
 (elq ggraycovers (pi r greg es gnl s gnl b nat h (gin b es) hp (gpresent b r)
       (coprod (gin b s) (gin b (ggray r s es))))
   (lam r es s b (rev s (ind es
     (lam c h hp (absurd h))
     (lam e t ih c (ifb (gcond r c e)
       (lam x h hp (cases h
         (lam p (ii2 (ii1 p)))
         (lam p (cases (ih (lcons nat e c) p hp)
           (lam i (cases i (lam m (ii2 (ii1 m))) (lam m (ii1 m))))
           (lam g (ii2 (ii2 g)))))))
       (lam x h hp (cases h
         (lam p (ii1 (rw p (gcondf r c e x (rw (sym p) hp)))))
         (lam p (ih c p hp))))))))))
 (elq ggraynone (pi r greg es gnl s gnl h (pi b nat i (gin b es) (coprod (paths bool (gpresentb b r) false) (gin b s)))
       (paths gnl (ggray r s es) (lnil nat)))
   (lam r es s (rev s (ind es
     (lam c h rfl)
     (lam e t ih c h
       (rw (sym (gcondno r c e (h e (ii1 rfl)))) (ih c (lam b i (h b (ii2 i)))))))))))

; --- append's laws, and that appending keeps nodup ---
(test
 (elq gstepshape (pi b gnl a nat gs gnl g gnl
       (paths gnl (lcat nat (lcat nat b (lcons nat a (lnil nat))) (lcat nat gs g))
                  (lcat nat (lcat nat b (lcons nat a gs)) g)))
   (lam b a gs g (trans (lcatassoc nat b (lcons nat a (lnil nat)) (lcat nat gs g)) (sym (lcatassoc nat b (lcons nat a gs) g)))))
 (elq gnodupapp (pi l gnl m gnl hl (gnodup l) hm (gnodup m) hd (pi x nat i (gin x m) (neg (gin x l)))
       (gnodup (lcat nat l m)))
   (lam l m (ind l
     (lam hl hm hd hm)
     (lam a t ih hl hm hd (tpair
       (lam i (cases (ginappor a t m i) (lam p ((pr1 hl) p)) (lam p (hd a p (ii1 rfl)))))
       (ih (pr2 hl) hm (lam x i j (hd x i (ii2 j)))))))))
 ; one step keeps the copied set duplicate-free: what graying adds is fresh
 (elq gstepnodup (pi r greg black gnl a nat gs gnl nd (gnodup (lcat nat black (lcons nat a gs)))
       (gnodup (lcat nat (lcat nat black (lcons nat a gs)) (ggray r (lcat nat black (lcons nat a gs)) (gedges a r)))))
   (lam r black a gs nd (let W (lcat nat black (lcons nat a gs))
     (gnodupapp W (ggray r W (gedges a r)) nd (ggraynodup r W (gedges a r)) (lam x i (ggraynew r W (gedges a r) x i)))))))

; --- the copy loop: [] and gray matched first, so an empty answer only means an unfinished scan ---
(test
 (defn gopt UU (coprod gnl unit))
 (defn gcheney (pi r greg fuel nat black gnl gray gnl gopt)
   (lam r fuel
     (nat_rect (lam q (pi black gnl gray gnl gopt))
       (lam black gray (lrec nat (lam w gopt) (ii1 black) (lam a gs ih (ii2 tt)) gray))
       (lam f rec black gray (lrec nat (lam w gopt) (ii1 black)
         (lam a gs ih (rec (lcat nat black (lcons nat a (lnil nat)))
                           (lcat nat gs (ggray r (lcat nat black (lcons nat a gs)) (gedges a r)))))
         gray))
       fuel)))
 (defn gdrain (pi r greg roots gnl gopt)
   (lam r roots (gcheney r (succ (llen gobj r)) (lnil nat) (ggray r (lnil nat) roots))))
 (defn gclosed (pi r greg l gnl m gnl UU)
   (lam r l m (pi b nat h (gin b l) y nat i (gin y (gedges b r)) j (gpresent y r) (gin y m))))
 (defn gall (pi P (pi a nat UU) l gnl UU) (lam P l (pi b nat h (gin b l) (P b))))
 (defn gstepok (pi r greg P (pi a nat UU) UU)
   (lam r P (pi a nat y nat p (P a) i (gin y (gedges a r)) (P y))))
 (defn gconcl (pi r greg P (pi a nat UU) l gnl res gnl UU)
   (lam r P l res
     (total2 u (gnodup res) (total2 v (gincl l res) (total2 w (gclosed r res res) (gall P res))))))
 (defn gchgoal (pi r greg P (pi a nat UU) fuel nat black gnl gray gnl res gnl UU)
   (lam r P fuel black gray res
     (pi hc (paths gopt (gcheney r fuel black gray) (ii1 res))
         nd (gnodup (lcat nat black gray))
         hcl (gclosed r black (lcat nat black gray))
         hp (gall P (lcat nat black gray))
         (gconcl r P (lcat nat black gray) res))))
 ; an empty answer is not a some, and a some gives up what it holds
 (defq gnone (pi res gnl h (paths gopt (ii2 tt) (ii1 res)) empty)
   (lam res h (transportf gopt
     (lam o (coprod_rect (lam w UU) (lam w empty) (lam w unit) o))
     (ii2 tt) (ii1 res) h tt)))
 (elq gsome (pi l gnl res gnl h (paths gopt (ii1 l) (ii1 res)) (paths gnl l res))
   (lam l res h (cong (lam o (coprod_rect (lam w gnl) (lam w w) (lam w l) o)) h)))
 (elq gchdone (pi r greg P (pi a nat UU) black gnl res gnl hc (paths gopt (ii1 black) (ii1 res))
       nd (gnodup (lcat nat black (lnil nat)))
       hcl (gclosed r black (lcat nat black (lnil nat)))
       hp (gall P (lcat nat black (lnil nat)))
       (gconcl r P (lcat nat black (lnil nat)) res))
   (lam r P black res hc nd hcl hp (let e (lcatnil nat black)
     (rw (gsome _ _ hc) (tpair (rw e nd) (tpair (lam y h (rw e h))
       (tpair (lam b h y i j (rw e (hcl b h y i j))) (lam b h (hp b (rw (sym e) h))))))))))
 ; one induction for every conclusion; P is unit or (greach r roots)
 (elq gchinv (pi r greg P (pi a nat UU) hs (gstepok r P) fuel nat black gnl gray gnl res gnl
       (gchgoal r P fuel black gray res))
   (lam r P hs fuel (nind fuel
     (lam black gray res (lrec nat (lam q (gchgoal r P 0 black q res))
       (lam hc nd hcl hp (gchdone r P black res hc nd hcl hp))
       (lam a gs ih hc nd hcl hp (absurd (gnone res hc)))
       gray))
     (lam f ih black gray res (lrec nat (lam q (gchgoal r P (succ f) black q res))
       (lam hc nd hcl hp (gchdone r P black res hc nd hcl hp))
       (lam a gs ih2 hc nd hcl hp
           (let W (lcat nat black (lcons nat a gs))
           (let G (ggray r W (gedges a r))
           (let B (lcat nat black (lcons nat a (lnil nat)))
           (let R (lcat nat gs G)
           (let e (gstepshape black a gs G)
           (let e2 (sym e)
           (let X (ih B R res hc
               (rw e2 (gstepnodup r black a gs nd))
               (lam b hb y hy hpr (rw e2 (cases (ginappor b black (lcons nat a (lnil nat)) hb)
                 (lam bb (ginappl y W G (hcl b bb y hy hpr)))
                 (lam ba (cases ba
                   (lam pab (cases (ggraycovers r (gedges a r) W y (rw (sym pab) hy) hpr)
                     (lam g (ginappl y W G g))
                     (lam g (ginappr y W G g))))
                   (lam z (absurd z)))))))
               (lam b hb (cases (ginappor b W G (rw e hb))
                 (lam hw (hp b hw))
                 (lam hg (hs a b (hp a (ginappr a black (lcons nat a gs) (ii1 rfl)))
                   (ggraysub r W (gedges a r) b hg))))))
             (tpair (pr1 X)
               (tpair
                 (lam y h ((pr1 (pr2 X)) y (rw e2 (ginappl y W G h))))
                 (pr2 (pr2 X))))))))))))
       gray))))))

; --- nodup bounds copies by the from-space, which closes the fuel argument ---
(test
 (elq gadd1 (pi b nat (paths nat (add b 1) (succ b)))
   (lam b (nind b rfl (lam j ih (cong (lam n (succ n)) ih)))))
 (elq gaddstep (pi f nat b nat (paths nat (add f (add b 1)) (succ (add f b))))
   (lam f b (nind f (gadd1 b) (lam j ih (cong (lam n (succ n)) ih)))))
 (elq ggtadd (pi b nat g nat r nat h (paths bool (natgtb b r) true) (paths bool (natgtb (add b g) r) true))
   (lam b g (nind b
     (lam r h (absurd (nopathsfalsetotrue h)))
     (lam j ih r (nind r (lam h rfl) (lam k u h (ih k h)))))))
 (defn gfueled (pi r greg fuel nat black gnl UU)
   (lam r fuel black (paths bool (natgtb (add fuel (llen nat black)) (llen gobj r)) true)))
 (defn genough (pi r greg fuel nat black gnl gray gnl UU)
   (lam r fuel black gray
     (pi nd (gnodup (lcat nat black gray))
         inc (gincl (lcat nat black gray) (gfst r))
         lt (gfueled r fuel black)
         (total2 res gnl (paths gopt (gcheney r fuel black gray) (ii1 res))))))
 (elq gcheneyenough (pi r greg fuel nat black gnl gray gnl (genough r fuel black gray))
   (lam r fuel (nind fuel
     (lam black gray (lrec nat (lam q (genough r 0 black q))
       (lam nd inc lt (tpair black rfl))
       (lam a gs ih nd inc lt (absurd (nopathstruetofalse (trans
         (sym (ggtadd (llen nat black) (llen nat (lcons nat a gs)) (llen gobj r) lt))
         (rw (llencat nat black (lcons nat a gs))
           (rw (gfstlen r) (gpigeon (lcat nat black (lcons nat a gs)) nd (gfst r) inc)))))))
       gray))
     (lam f ih black gray (lrec nat (lam q (genough r (succ f) black q))
       (lam nd inc lt (tpair black rfl))
       (lam a gs ih2 nd inc lt
           (let W (lcat nat black (lcons nat a gs))
           (let G (ggray r W (gedges a r))
           (let B (lcat nat black (lcons nat a (lnil nat)))
           (let R (lcat nat gs G)
           (let e (gstepshape black a gs G)
           (let e2 (sym e)
             (ih B R
               (rw e2 (gstepnodup r black a gs nd))
               (lam x hx (cases (ginappor x W G (rw e hx))
                 (lam h (inc x h))
                 (lam h (ggraypresent r W (gedges a r) x h))))
               (rw (sym (llencat nat black (lcons nat a (lnil nat))))
                 (rw (sym (gaddstep f (llen nat black))) lt))))))))))
       gray)))))
 ; the scan pointer catches the allocation pointer
 (elq gdrainterminates (pi r greg roots gnl (total2 res gnl (paths gopt (gdrain r roots) (ii1 res))))
   (lam r roots
     (gcheneyenough r (succ (llen gobj r)) (lnil nat) (ggray r (lnil nat) roots)
       (ggraynodup r (lnil nat) roots)
       (lam x h (ggraypresent r (lnil nat) roots x h))
       (transportf nat (lam w (paths bool (natgtb w (llen gobj r)) true)) _ _
         (sym (maponpaths nat nat (lam n (succ n)) _ _ (natplusr0 (llen gobj r))))
         (natgthsnn (llen gobj r)))))))

; --- the drain copies each once, nothing dead, nothing live lost; a second pass copies nothing ---
(test
 (elq gdrainsound (pi r greg roots gnl res gnl y nat h (paths gopt (gdrain r roots) (ii1 res)) i (gin y res) (greach r roots y))
   (lam r roots res y h i
     ((pr2 (pr2 (pr2 (gchinv r (lam a (greach r roots a)) (lam a b p j (gstep r roots a b p j))
         (succ (llen gobj r)) (lnil nat) (ggray r (lnil nat) roots) res h
         (ggraynodup r (lnil nat) roots)
         (lam b j z k l (absurd j))
         (lam b j (gseed r roots b (ggraysub r (lnil nat) roots b j)))))))
      y i)))
 (elq gdrainunit (pi r greg roots gnl res gnl h (paths gopt (gdrain r roots) (ii1 res))
       (gconcl r (lam a unit) (ggray r (lnil nat) roots) res))
   (lam r roots res h
     (gchinv r (lam a unit) (lam a y p i tt) (succ (llen gobj r)) (lnil nat) (ggray r (lnil nat) roots) res h
       (ggraynodup r (lnil nat) roots)
       (lam b i y j k (absurd i))
       (lam b i tt))))
 (defq gdrainonce (pi r greg roots gnl res gnl h (paths gopt (gdrain r roots) (ii1 res)) (gnodup res))
   (lam r roots res h (pr1 (gdrainunit r roots res h))))
 (elq gdraincomplete (pi r greg roots gnl res gnl y nat h (paths gopt (gdrain r roots) (ii1 res))
       hr (greach r roots y) hp (gpresent y r) (gin y res))
   (lam r roots res y h hr hp
     ((greachind r roots (lam a (pi p (gpresent a r) (gin a res)))
       (lam a i p ((pr1 (pr2 (gdrainunit r roots res h))) a
         (cases (ggraycovers r roots (lnil nat) a i p) (lam s (absurd s)) (lam g g))))
       (lam a b hra ih i p
         ((pr1 (pr2 (pr2 (gdrainunit r roots res h)))) a (ih (gedgespresent a b r i)) b i p))
       y hr) hp)))
 (elq gdrainsecond (pi r greg roots gnl res gnl a nat h (paths gopt (gdrain r roots) (ii1 res)) i (gin a res)
       (paths gnl (ggray r res (gedges a r)) (lnil nat)))
   (lam r roots res a h i
     (ggraynone r (gedges a r) res
       (lam b j (cases (gindec b (gfst r))
         (lam p (ii2 ((pr1 (pr2 (pr2 (gdrainunit r roots res h)))) a i b j p)))
         (lam n (ii1 (gnotany b (gfst r) n)))))))))

; --- the drain on the model, and what the kernel refuses of it ---
(test
 ((vof 0 '(the gopt (ii1 (lcons nat 1 (gl2 2 3))))) = (vof 0 '(gdrain gr3 (gl2 1 7))))
 ((vof 0 '(the gopt (ii2 tt))) = (vof 0 '(gcheney gr3 0 (lnil nat) (gl2 1 7))))
 ((vof 0 '(lcons nat 1 (lnil nat))) = (vof 0 '(ggray gr3 (lnil nat) (gl2 1 1))))
 ((vof 0 '(lcons nat 1 (lnil nat))) = (vof 0 '(gfilter (lam w (gpresentb w gr3)) (gl2 1 7)))))

(hear (p \ e \ peep HELPC () 0 @ h (h ? (h p e) 0)))
(test
 ('rejected = rejects (z \ defq gnofuel (paths gopt (gcheney gr3 0 (lnil nat) (gl2 1 7)) (ii1 (lnil nat))) (idpath (ii2 tt))))
 ; nothing live lost does not come free: membership needs the drain's own answer
 ('rejected = rejects (z \ defq gbadsound
   (pi r greg roots gnl res gnl y nat hr (greach r roots y) (gin y res))
   (lam r roots res y hr (fromempty (gin y res) hr))))
 ; the elaborator proves nothing: what it makes the kernel still checks
 ('rejected = rejects (z \ elq gbadrfl (paths nat 0 1) rfl))
 ('rejected = rejects (z \ elq gbadind (pi l gnl (paths nat (llen nat l) 0)) (lam l (ind l rfl (lam x t ih rfl))))))
(hear test-strict)

; --- ageing: young is the nursery and the survivors before it. a minor copies a live nursery
; --- object into the survivors' block while it has room and tenures the rest, the survivors
; --- before among them. an address stays put across a copy, so a region is its objects ---
(test
 ; some edge lands in s
 (defn ghits (pi s greg es gnl bool)
   (lam s es (lrec nat (lam q bool) false (lam x t ih (lif bool (gpresentb x s) true ih)) es)))
 ; the rem set after a minor over reg = old ++ ten: a remembered object stays while it holds a
 ; survivor, a tenured one joins when it does
 (defn grem2 (pi sv greg reg greg rem gnl ten greg gnl)
   (lam sv reg rem ten (lcat nat (gfilter (lam o (ghits sv (gedges o reg))) rem)
     (gfilter (lam o (ghits sv (gedges o reg))) (gfst ten)))))
 (elq ghitsin (pi s greg es gnl y nat h (gin y es) p (gpresent y s) (paths bool (ghits s es) true))
   (by (intro s es) (induction es)
     (intro y h p) (exact (absurd h))
     (intro x t ih y h p) (caseq (gpresentb x s) E)
       (rewrite E) reflexivity
       (rewrite E)
       (exact (cases h
         (lam e (absurd (nopathstruetofalse
           (trans (sym (gin2any x (gfst s) (transportf nat (lam z (gpresent z s)) y x (sym e) p))) E))))
         (lam h2 (ih y h2 p))))))
 (elq gfstcat (pi p greg q greg (paths gnl (gfst (lcat gobj p q)) (lcat nat (gfst p) (gfst q))))
   (lam p q (ind p rfl (lam o t ih (cong (lam l (lcons nat (pr1 o) l)) ih)))))
 (elq gpresentcat (pi a nat p greg q greg h (gpresent a (lcat gobj p q)) (coprod (gpresent a p) (gpresent a q)))
   (lam a p q h (ginappor a (gfst p) (gfst q)
     (transportf gnl (lam l (gin a l)) (gfst (lcat gobj p q)) (lcat nat (gfst p) (gfst q)) (gfstcat p q) h))))
 ; the rem set stays complete across a minor: an old object with a survivor was remembered
 ; before, as survivors were young; a tenured one holding a survivor hit it in the drain
 (elq gremafter (pi young greg sv greg ten greg old greg rem gnl
       hs (pi a nat h (gpresent a sv) (gpresent a young)) hr (gremcomplete young old rem)
       (gremcomplete sv (lcat gobj old ten) (grem2 sv (lcat gobj old ten) rem ten)))
   (lam young sv ten old rem hs hr a y h i j
     (cases (gpresentcat a old ten h)
       (lam ao (ginappl a (gfilter (lam o (ghits sv (gedges o (lcat gobj old ten)))) rem)
         (gfilter (lam o (ghits sv (gedges o (lcat gobj old ten)))) (gfst ten))
         (gfilterin (lam o (ghits sv (gedges o (lcat gobj old ten)))) a rem
           (hr a y ao (transportf gnl (lam l (gin y l)) (gedges a (lcat gobj old ten)) (gedges a old)
             (gedgesappl a old ten ao) i) (hs y j))
           (ghitsin sv (gedges a (lcat gobj old ten)) y i j))))
       (lam at (ginappr a (gfilter (lam o (ghits sv (gedges o (lcat gobj old ten)))) rem)
         (gfilter (lam o (ghits sv (gedges o (lcat gobj old ten)))) (gfst ten))
         (gfilterin (lam o (ghits sv (gedges o (lcat gobj old ten)))) a (gfst ten) at
           (ghitsin sv (gedges a (lcat gobj old ten)) y i j)))))))
 ; a block that ran out remembers no new tenure, so a second pass tenures every survivor:
 ; with none left, any rem set is complete
 (elq gremnone (pi old greg rem gnl (gremcomplete (lnil gobj) old rem))
   (lam old rem a y h i j (absurd j)))
 ; 1 -> 5 stays remembered while 5 survives, and drops once 5 tenures; tenured 6 -> 5 joins
 ((vof 0 '(lcons nat 1 (lnil nat))) =
   (vof 0 '(grem2 (lcons gobj (tpair 5 (lnil nat)) (lnil gobj)) (lcons gobj (tpair 1 (lcons nat 5 (lnil nat))) (lnil gobj))
              (lcons nat 1 (lnil nat)) (lnil gobj))))
 ((vof 0 '(lnil nat)) =
   (vof 0 '(grem2 (lnil gobj) (lcons gobj (tpair 1 (lcons nat 5 (lnil nat))) (lcons gobj (tpair 5 (lnil nat)) (lnil gobj)))
              (lcons nat 1 (lnil nat)) (lcons gobj (tpair 5 (lnil nat)) (lnil gobj)))))
 ((vof 0 '(lcons nat 1 (lcons nat 6 (lnil nat)))) =
   (vof 0 '(grem2 (lcons gobj (tpair 5 (lnil nat)) (lnil gobj))
              (lcons gobj (tpair 1 (lcons nat 5 (lnil nat))) (lcons gobj (tpair 6 (lcons nat 5 (lnil nat))) (lnil gobj)))
              (lcons nat 1 (lnil nat)) (lcons gobj (tpair 6 (lcons nat 5 (lnil nat))) (lnil gobj))))))
