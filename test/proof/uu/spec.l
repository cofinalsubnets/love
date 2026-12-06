; test/proof/uu/spec.l -- the headline laws of test/spec.l: the combinator, numeral and absence
; core. spec's own models, prefixed s beside uuval.l's richer ones; integers are uuval.l's int

; --- the numeral lane: (n x) = x ** n, test/uu.l's uu-app
(test
 (defq sp-const-one (pi x nat (paths nat (uu-app 0 x) 1)) (lam x (idpath 1)))
 (defq sp-identity (pi x nat (paths nat (uu-app 1 x) x)) (lam x (natmultr1 x)))
 (defq sp-const-of-const (pi x nat (paths nat (uu-app (uu-app 0 0) x) x)) (lam x (natmultr1 x)))
 (defq sp-pow-3-2 (paths nat (uu-app 3 2) 8) (idpath 8))
 (defq sp-tower (paths nat (uu-app (uu-app 2 3) 4) 262144) (idpath 262144))
 (defq sp-tetration (paths nat (uu-app (uu-app (uu-app 2 2) 2) 2) 65536) (idpath 65536)))

; --- the function lane: (n f) iterates f n times
(test
 (defn sappf (pi A UU n nat f (pi x A A) x A A)
   (lam A n f x ((nat_rect (lam q (pi y A A)) (lam y y) (lam k r (lam y (f (r y)))) n) x)))
 (defq sp-church-two (pi A UU f (pi x A A) x A (paths A (sappf A 2 f x) (f (f x)))) (lam A f x (idpath (f (f x)))))
 (defq sp-inc-three (paths nat (sappf nat 3 (lam y (succ y)) 9) 12) (idpath 12))
 ; iterating multiply-by-x n times on 1 is x ** n
 (elq sp-lanes-agree (pi n nat x nat (paths nat (uu-app n x) (sappf nat n (lam y (mul x y)) 1)))
   (lam n x (ind n rfl (lam k ih (cong (lam w (mul x w)) ih))))))

; --- currying and the empty form: application is left-associative, and (f) = f
(test
 (defn sspine (pi f nat xs (list nat) nat)
   (lam f xs ((lrec nat (lam q (pi g nat nat)) (lam g g) (lam x t ih (lam g (ih (uu-app g x)))) xs) f)))
 (defq sp-empty-form (pi f nat (paths nat (sspine f (lnil nat)) f)) (lam f (idpath f)))
 (defq sp-curry (pi f nat x nat y nat (paths nat (sspine f (lcons nat x (lcons nat y (lnil nat)))) (uu-app (uu-app f x) y)))
   (lam f x y (idpath (uu-app (uu-app f x) y)))))

; --- the zero point as a unit: an unbound name reads as Pt, const-1 as operator, absorbing
; as a base. vapp is total
(test
 (defind svalue () () (sNum (n nat) svalue) (sCx () svalue) (sPt () svalue))
 (defn svapp (pi f svalue a svalue svalue)
   (lam f a (svalue_rect (lam q svalue)
     (lam n (svalue_rect (lam q svalue) (lam x (sNum (uu-app n x))) sCx sPt a))
     (svalue_rect (lam q svalue) (lam x sCx) sCx sPt a)
     (sNum 1)
     f)))
 (defq sp-unit-is-const-one (pi a svalue (paths svalue (svapp sPt a) (sNum 1))) (lam a (idpath (sNum 1))))
 (elq sp-unit-neq-zero (neg (paths svalue sPt (sNum 0))) (lam e (noconf e)))
 (defq sp-total (pi f svalue a svalue (total2 v svalue (paths svalue (svapp f a) v)))
   (lam f a (tpair (svapp f a) (idpath (svapp f a))))))

; --- comparing functions: = is alpha + structural, de bruijn terms
(test
 (defind stm () () (tVar (n nat) stm) (tLam (b stm) stm) (tApp (f stm a stm) stm))
 (defn tmone stm (tLam (tVar 0)))
 (defn tmzero stm (tLam (tLam (tVar 0))))
 (defn tmplus stm (tVar 7))
 (defn tmeqb (pi s stm t stm bool)
   (lam s (stm_rect (lam q (pi t stm bool))
     (lam n (lam t (stm_rect (lam q bool) (lam m (nateqb n m)) (lam b ib false) (lam f fh a ah false) t)))
     (lam b ib (lam t (stm_rect (lam q bool) (lam m false) (lam c ic (ib c)) (lam f fh a ah false) t)))
     (lam f fh a ah (lam t (stm_rect (lam q bool) (lam m false) (lam c ic false) (lam g gh x xh (andb (fh g) (ah x))) t)))
     s)))
 (elq sandbtt (pi a bool b bool ha (paths bool a true) hb (paths bool b true) (paths bool (andb a b) true))
   (lam a b ha hb (rw (sym ha) hb)))
 (elq tmeqbrefl (pi s stm (paths bool (tmeqb s s) true))
   (lam s (ind s (lam n (nateqbrefl n)) (lam b ib ib)
     (lam f fh a ah (sandbtt (tmeqb f f) (tmeqb a a) fh ah)))))
 (elq tmeqbsound (pi s stm t stm h (paths bool (tmeqb s t) true) (paths stm s t))
   (lam s (ind s
     (lam n (lam t (ind t (lam m h (cong (lam w (tVar w)) (nateqbtopaths n m h)))
       (lam c ic h (absurd (nopathsfalsetotrue h))) (lam g gh x xh h (absurd (nopathsfalsetotrue h))))))
     (lam b ib (lam t (ind t (lam m h (absurd (nopathsfalsetotrue h)))
       (lam c ic h (cong (lam w (tLam w)) (ib c h))) (lam g gh x xh h (absurd (nopathsfalsetotrue h))))))
     (lam f fh a ah (lam t (ind t (lam m h (absurd (nopathsfalsetotrue h))) (lam c ic h (absurd (nopathsfalsetotrue h)))
       (lam g gh x xh h (trans (cong (lam w (tApp w a)) (fh g (andbtruel (tmeqb f g) (tmeqb a x) h)))
                               (cong (lam w (tApp g w)) (ah x (andbtruer (tmeqb f g) (tmeqb a x) h)))))))))))
 ; two closed terms that tmeqb tells apart are not equal
 (elq tmneq (pi s stm t stm h (paths bool (tmeqb s t) false) (neg (paths stm s t)))
   (lam s t h e (nopathstruetofalse (trans (sym (trans (cong (lam w (tmeqb s w)) (sym e)) (tmeqbrefl s))) h))))
 ; alpha-equivalence is decidable structural equality
 (elq sp-alpha-dec (pi s stm t stm (coprod (paths stm s t) (neg (paths stm s t))))
   (lam s t (ldest (tmeqb s t) (lam c (coprod (paths stm s t) (neg (paths stm s t))))
     (lam e (ii1 (tmeqbsound s t e))) (lam e (ii2 (tmneq s t e))))))
 (defq sp-id-alpha (paths stm (tLam (tVar 0)) tmone) (idpath tmone))
 (defq sp-binders-by-position
   (paths stm (tLam (tLam (tApp (tApp tmplus (tVar 1)) (tVar 0)))) (tLam (tLam (tApp (tApp tmplus (tVar 1)) (tVar 0)))))
   (idpath (tLam (tLam (tApp (tApp tmplus (tVar 1)) (tVar 0))))))
 ; a free var is not a bound one; const-1's body is the identity; eta is not bridged
 (elq sp-free-neq-bound (neg (paths stm tmone (tLam (tVar 1)))) (tmneq tmone (tLam (tVar 1)) rfl))
 (defq sp-zero-is-const-one (paths stm tmzero (tLam tmone)) (idpath tmzero))
 (elq sp-zero-ne-const-two (neg (paths stm tmzero (tLam (tLam (tLam (tVar 0)))))) (tmneq tmzero (tLam (tLam (tLam (tVar 0)))) rfl))
 (elq sp-one-ne-zero (neg (paths stm tmone tmzero)) (tmneq tmone tmzero rfl))
 (elq sp-eta-not-bridged (neg (paths stm (tLam (tApp tmplus (tVar 0))) tmplus)) (lam e (noconf e))))

; --- reduction: what ev runs, not what = observes. de bruijn beta+eta; the examples close by
; computation, so an off-by-one in subst cannot typecheck
(test
 (defn tshift (pi d nat c nat t stm stm)
   (lam d c t ((stm_rect (lam q (pi c nat stm))
     (lam k (lam c (lif stm (natgtb c k) (tVar k) (tVar (add k d)))))
     (lam b ib (lam c (tLam (ib (succ c)))))
     (lam f fh a ah (lam c (tApp (fh c) (ah c))))
     t) c)))
 (defn tsubst (pi j nat s stm t stm stm)
   (lam j s t ((stm_rect (lam q (pi j nat (pi s stm stm)))
     (lam k (lam j s (lif stm (nateqb k j) s (lif stm (natgtb j k) (tVar k) (tVar (natminus k 1))))))
     (lam b ib (lam j s (tLam (ib (succ j) (tshift 1 0 s)))))
     (lam f fh a ah (lam j s (tApp (fh j s) (ah j s))))
     t) j s)))
 ; single-step beta+eta with full congruence
 (defind tstep () (a stm b stm)
   (stbeta (b stm a stm) (tstep (tApp (tLam b) a) (tsubst 0 a b)))
   (steta (f stm) (tstep (tLam (tApp (tshift 1 0 f) (tVar 0))) f))
   (stapp1 (f stm g stm a stm h (tstep f g)) (tstep (tApp f a) (tApp g a)))
   (stapp2 (f stm a stm b stm h (tstep a b)) (tstep (tApp f a) (tApp f b)))
   (stlam (b stm c stm h (tstep b c)) (tstep (tLam b) (tLam c))))
 (defind tsteps () (a stm b stm)
   (snrefl (t stm) (tsteps t t))
   (snstep (a stm b stm c stm h (tstep a b) r (tsteps b c)) (tsteps a c)))
 (elq sp-beta-id (pi a stm (tstep (tApp tmone a) a)) (lam a (stbeta (tVar 0) a)))
 (elq sp-beta-const (pi a stm (tstep (tApp tmzero a) tmone)) (lam a (stbeta (tLam (tVar 0)) a)))
 ; the beta bridge closure = observes: a held redex equals its contractum, one stbeta
 (elq sp-closure-beta-bridge (pi b stm a stm (tstep (tApp (tLam b) a) (tsubst 0 a b))) (lam b a (stbeta b a)))
 (elq sp-beta-nested (pi a stm (tsteps (tApp tmone (tApp tmone a)) a))
   (lam a (snstep _ _ _ (stbeta (tVar 0) (tApp tmone a)) (snstep _ _ _ (sp-beta-id a) (snrefl a)))))
 ; the eta-reduct is var 6, not var 7
 (elq sp-eta-redex-shifts (tstep (tLam (tApp (tVar 7) (tVar 0))) (tVar 6)) (steta (tVar 6))))

; --- + on sequences is the concatenation monoid; * is repeated + by a count
(test
 (elq sp-cat-assoc (pi A UU x (list A) y (list A) z (list A) (paths (list A) (lcat A (lcat A x y) z) (lcat A x (lcat A y z))))
   (lam A x y z (lcatassoc A x y z)))
 (defq sp-cat-nil-l (pi A UU x (list A) (paths (list A) (lcat A (lnil A) x) x)) (lam A x (idpath x)))
 (elq sp-cat-nil-r (pi A UU x (list A) (paths (list A) (lcat A x (lnil A)) x)) (lam A x (lcatnil A x)))
 (defq sp-cat-strings
   (paths (list nat) (lcat nat (lcons nat 97 (lcons nat 98 (lnil nat))) (lcons nat 99 (lcons nat 100 (lnil nat))))
     (lcons nat 97 (lcons nat 98 (lcons nat 99 (lcons nat 100 (lnil nat))))))
   (idpath (lcons nat 97 (lcons nat 98 (lcons nat 99 (lcons nat 100 (lnil nat)))))))
 (defn lrepeat (pi A UU x A n nat (list A)) (lam A x n (nat_rect (lam q (list A)) (lnil A) (lam k r (lcons A x r)) n)))
 (defn lconcat (pi A UU ls (list (list A)) (list A)) (lam A ls (lrec (list A) (lam q (list A)) (lnil A) (lam x t ih (lcat A x ih)) ls)))
 (defn srep (pi A UU n nat s (list A) (list A)) (lam A n s (lconcat A (lrepeat (list A) s n))))
 ; one more copy is one more concatenation
 (defq sp-star-is-repeated-plus (pi A UU n nat s (list A) (paths (list A) (srep A (succ n) s) (lcat A s (srep A n s))))
   (lam A n s (idpath (lcat A s (srep A n s)))))
 (elq srepadd (pi A UU n nat m nat s (list A) (paths (list A) (srep A (add n m) s) (lcat A (srep A n s) (srep A m s))))
   (lam A n m s (ind n rfl (lam k ih (trans (cong (lam w (lcat A s w)) ih) (sym (lcatassoc A s (srep A k s) (srep A m s))))))))
 ; a repeat commutes with one more of its block
 (elq srepswap (pi A UU n nat x (list A) (paths (list A) (lcat A (srep A n x) x) (lcat A x (srep A n x))))
   (lam A n x (ind n (sym (lcatnil A x))
     (lam k ih (trans (lcatassoc A x (srep A k x) x) (cong (lam w (lcat A x w)) ih))))))
 (elq sp-srep-mult (pi A UU a nat b nat s (list A) (paths (list A) (srep A (mul a b) s) (srep A a (srep A b s))))
   (lam A a b s (ind a rfl
     (lam k ih (trans (srepadd A (mul k b) b s)
       (trans (cong (lam w (lcat A w (srep A b s))) ih) (srepswap A k (srep A b s))))))))
 ; the cartesian product: tally is the hom, right-distributive on the nose
 (defn sprod (pi A UU B UU UU) (lam A B (total2 x A B)))
 (defn lflatmap (pi A UU B UU f (pi a A (list B)) l (list A) (list B))
   (lam A B f l (lrec A (lam q (list B)) (lnil B) (lam x t ih (lcat B (f x) ih)) l)))
 (defn cart (pi A UU B UU a (list A) b (list B) (list (sprod A B)))
   (lam A B a b (lflatmap A (sprod A B) (lam x (lmap B (sprod A B) (lam y (tpair x y)) b)) a)))
 (elq sp-cart-length (pi A UU B UU a (list A) b (list B) (paths nat (llen (sprod A B) (cart A B a b)) (mul (llen A a) (llen B b))))
   (lam A B a b (ind a rfl
     (lam x t ih (lin ih (llencat (sprod A B) (lmap B (sprod A B) (lam y (tpair x y)) b) (cart A B t b))
       (llenmap B (sprod A B) (lam y (tpair x y)) b))))))
 (elq sp-cart-distr-r (pi A UU B UU a (list A) b (list A) c (list B)
       (paths (list (sprod A B)) (cart A B (lcat A a b) c) (lcat (sprod A B) (cart A B a c) (cart A B b c))))
   (lam A B a b c (ind a rfl
     (lam x t ih (trans (cong (lam w (lcat (sprod A B) (lmap B (sprod A B) (lam y (tpair x y)) c) w)) ih)
       (sym (lcatassoc (sprod A B) (lmap B (sprod A B) (lam y (tpair x y)) c) (cart A B t c) (cart A B b c)))))))))

; --- mints: fresh, distinct, nameless points
(test
 (defind smint () () (smk (serial nat) smint))
 (defn smserial (pi m smint nat) (lam m (smint_rect (lam q nat) (lam s s) m)))
 (defn szero-point smint (smk 0))
 (defq sp-mint-self (pi m smint (paths smint m m)) (lam m (idpath m)))
 ; distinct iff serials agree
 (elq sp-mint-distinct (pi a nat b nat
       (total2 x (pi e (paths smint (smk a) (smk b)) (paths nat a b)) (pi e (paths nat a b) (paths smint (smk a) (smk b)))))
   (lam a b (tpair (lam e (cong (lam m (smserial m)) e)) (lam e (cong (lam n (smk n)) e))))))

; --- the crew as faces of top: source faces compose through feel, world faces are a
; coproduct, uniqueness stated pointwise
(test
 (defn ssource (pi Charm UU Form UU Top UU read (pi c Charm Form) feel (pi f Form Top) c Charm Top)
   (lam Charm Form Top read feel c (feel (read c))))
 (defq sp-source-factors (pi Charm UU Form UU Top UU read (pi c Charm Form) feel (pi f Form Top) c Charm
       (paths Top (ssource Charm Form Top read feel c) (feel (read c))))
   (lam Charm Form Top read feel c (idpath (feel (read c)))))
 (defn sfork (pi Loc UU Net UU Out UU bao (pi l Loc Out) ain (pi n Net Out) x (coprod Loc Net) Out)
   (lam Loc Net Out bao ain x (coprod_rect (lam q Out) bao ain x)))
 (defq sp-world-inl (pi Loc UU Net UU Out UU bao (pi l Loc Out) ain (pi n Net Out) l Loc
       (paths Out (sfork Loc Net Out bao ain (ii1 l)) (bao l)))
   (lam Loc Net Out bao ain l (idpath (bao l))))
 (defq sp-world-inr (pi Loc UU Net UU Out UU bao (pi l Loc Out) ain (pi n Net Out) n Net
       (paths Out (sfork Loc Net Out bao ain (ii2 n)) (ain n)))
   (lam Loc Net Out bao ain n (idpath (ain n))))
 ; any mediating map agreeing on the injections is fork, pointwise
 (elq sp-world-unique (pi Loc UU Net UU Out UU bao (pi l Loc Out) ain (pi n Net Out) h (pi x (coprod Loc Net) Out)
       hl (pi l Loc (paths Out (h (ii1 l)) (bao l))) hr (pi n Net (paths Out (h (ii2 n)) (ain n)))
       x (coprod Loc Net) (paths Out (h x) (sfork Loc Net Out bao ain x)))
   (lam Loc Net Out bao ain h hl hr x
     (coprod_rect (lam q (paths Out (h q) (sfork Loc Net Out bao ain q))) hl hr x)))
 ; everything is top: top is vacuous
 (defn sistop (pi Top UU x Top UU) (lam Top x unit))
 (defq sp-top-vacuous (pi Top UU x Top (sistop Top x)) (lam Top x tt)))


; --- int seen as its two parts: x is zsat x - zng x. < compares the parts crosswise, so an int
; order fact is a nat fact lin reads, and each + adds one nat equation, zaddpm
(test
 (defn zng (pi z int nat) (lam z (coprod_rect (lam w nat) (lam n 0) (lam n (succ n)) z)))
 (defn zltb (pi a int b int bool) (lam a b (natgtb (add (zsat b) (zng a)) (add (zsat a) (zng b)))))
 (elq zsuccpm (pi x int (paths nat (add (zsat (zsucc x)) (zng x)) (add (add (zsat x) 1) (zng (zsucc x)))))
   (lam x (coprod_rect (lam w (paths nat (add (zsat (zsucc w)) (zng w)) (add (add (zsat w) 1) (zng (zsucc w)))))
     (lam n lin) (lam n (ind n lin (lam k ih lin))) x)))
 (elq zpredpm (pi x int (paths nat (add (add (zsat (zpred x)) (zng x)) 1) (add (zsat x) (zng (zpred x)))))
   (lam x (coprod_rect (lam w (paths nat (add (add (zsat (zpred w)) (zng w)) 1) (add (zsat w) (zng (zpred w)))))
     (lam n (ind n lin (lam k ih lin))) (lam n lin) x)))
 (elq zaddnpm (pi a int n nat (paths nat (add (zsat (zaddn a n)) (zng a)) (add (add (zsat a) n) (zng (zaddn a n)))))
   (lam a n (ind n lin (lam k ih (lin ih (zsuccpm (zaddn a k)))))))
 (elq zsubnpm (pi a int n nat (paths nat (add (add (zsat (zsubn a n)) (zng a)) n) (add (zsat a) (zng (zsubn a n)))))
   (lam a n (ind n lin (lam k ih (lin ih (zpredpm (zsubn a k)))))))
 (elq zaddpm (pi a int b int
       (paths nat (add (add (zsat (zadd a b)) (zng a)) (zng b)) (add (add (zsat a) (zsat b)) (zng (zadd a b)))))
   (lam a b (coprod_rect
     (lam w (paths nat (add (add (zsat (zadd a w)) (zng a)) (zng w)) (add (add (zsat a) (zsat w)) (zng (zadd a w)))))
     (lam n (lin (zaddnpm a n))) (lam n (lin (zsubnpm a (succ n)))) b)))
 ; equal parts crosswise are equal ints, and back
 (elq zpmeq (pi a int b int h (paths nat (add (zsat a) (zng b)) (add (zsat b) (zng a))) (paths int a b))
   (lam a b (coprod_rect (lam u (pi h (paths nat (add (zsat u) (zng b)) (add (zsat b) (zng u))) (paths int u b)))
     (lam p (coprod_rect (lam v (pi h (paths nat (add p (zng v)) (add (zsat v) 0)) (paths int (ii1 p) v)))
       (lam q h (cong (lam w (ii1 w)) (the (paths nat p q) (lin h)))) (lam q h (lin h)) b))
     (lam p (coprod_rect (lam v (pi h (paths nat (add 0 (zng v)) (add (zsat v) (succ p))) (paths int (ii2 p) v)))
       (lam q h (lin h)) (lam q h (cong (lam w (ii2 w)) (the (paths nat p q) (lin h)))) b))
     a)))
 (elq zeqpm (pi a int b int e (paths int a b) (paths nat (add (zsat a) (zng b)) (add (zsat b) (zng a))))
   (lam a b e (rw (sym e) rfl)))
 (elq zaddcomm (pi a int b int (paths int (zadd a b) (zadd b a)))
   (lam a b (zpmeq (zadd a b) (zadd b a) (lin (zaddpm a b) (zaddpm b a)))))
 ; from here lin reads an int path through its parts
 (linembed 'int 'zeqpm 'zpmeq)
 (elq zaddassoc (pi a int b int c int (paths int (zadd (zadd a b) c) (zadd a (zadd b c))))
   (lam a b c (lin (zaddpm a b) (zaddpm (zadd a b) c) (zaddpm b c) (zaddpm a (zadd b c)))))
 (elq zaddcancel (pi a int b int c int h (paths int (zadd a c) (zadd b c)) (paths int a b))
   (lam a b c h (lin h (zaddpm a c) (zaddpm b c)))))


; --- true and false: the net measure and its saturation. false is nothing, net <= 0; a link
; nets car + cdr, so a dotted tail counts. $ clamps to [0, chmax], uuval.l's zsatc
(test
 (defind sV () () (sVnum (z int) sV) (sVnil () sV) (sVcons (a sV b sV) sV))
 (defn snet (pi v sV int) (lam v (sV_rect (lam q int) (lam z z) zzero (lam a ia b ib (zadd ia ib)) v)))
 (defn ssat (pi v sV nat) (lam v (zsatc (snet v))))
 (defn stru (pi v sV bool) (lam v (zltb zzero (snet v))))
 (defn snilp (pi v sV bool) (lam v (negb (stru v))))
 ; min with a smaller second is that second
 (elq snminr (pi a nat b nat h (paths bool (natgtb b a) false) (paths nat (natmin a b) b))
   (lam a (ind a (lam b h (lin h))
     (lam k ih (lam b (ind b (lam h rfl) (lam j r (lam h (cong (lam w (succ w)) (ih j h))))))))))
 ; the laws on an int, then on a net
 (elq znilsatp (pi p nat (paths bool (negb (zltb zzero (ii1 p))) (nateqb (nmin chmax p) 0)))
   (lam p (ind p rfl (lam k ih rfl))))
 (elq znilsat (pi z int (paths bool (negb (zltb zzero z)) (nateqb (nmin chmax (zsat z)) 0)))
   (lam z (coprod_rect (lam w (paths bool (negb (zltb zzero w)) (nateqb (nmin chmax (zsat w)) 0)))
     znilsatp (lam n (idpath true)) z)))
 (elq zsatkeeps (pi z int h1 (paths bool (zltb zzero z) true) h2 (paths bool (zltb (nint chmax) z) false)
       (paths int (nint (nmin chmax (zsat z))) z))
   (lam z (coprod_rect (lam w (pi h1 (paths bool (zltb zzero w) true) h2 (paths bool (zltb (nint chmax) w) false)
                                (paths int (nint (nmin chmax (zsat w))) w)))
     (lam p h1 h2 (cong (lam w (ii1 w)) (snminr chmax p (lin h2))))
     (lam n h1 h2 (absurd (nopathsfalsetotrue h1))) z)))
 (elq zsatceils (pi z int h (paths bool (zltb z (nint chmax)) false) (paths nat (nmin chmax (zsat z)) chmax))
   (lam z (coprod_rect (lam w (pi h (paths bool (zltb w (nint chmax)) false) (paths nat (nmin chmax (zsat w)) chmax)))
     (lam p h (trans (natmincomm chmax p) (snminr p chmax (lin h))))
     (lam n h (absurd (nopathstruetofalse h))) z)))
 (elq zsatclamps (pi z int h (paths bool (zltb zzero z) false) (paths nat (nmin chmax (zsat z)) 0))
   (lam z (coprod_rect (lam w (pi h (paths bool (zltb zzero w) false) (paths nat (nmin chmax (zsat w)) 0)))
     (lam p h (lin h (natminlel chmax p) (natminlel p chmax) (natmincomm chmax p)))
     (lam n h rfl) z)))
 ; !x == (0 = $x)
 (elq sp-nilp-iff-sat0 (pi v sV (paths bool (snilp v) (nateqb (ssat v) 0))) (lam v (znilsat (snet v))))
 ; $ is a nat, so never below 0; it keeps a net that fits and clamps at both ends
 (elq sp-sat-keeps (pi v sV h1 (paths bool (zltb zzero (snet v)) true) h2 (paths bool (zltb (nint chmax) (snet v)) false)
       (paths int (nint (ssat v)) (snet v)))
   (lam v (zsatkeeps (snet v))))
 (elq sp-sat-ceils (pi v sV h (paths bool (zltb (snet v) (nint chmax)) false) (paths nat (ssat v) chmax))
   (lam v (zsatceils (snet v))))
 (elq sp-sat-clamps (pi v sV h (paths bool (zltb zzero (snet v)) false) (paths nat (ssat v) 0))
   (lam v (zsatclamps (snet v))))
 ; () and 0 are distinct values, both nothing
 (defq sp-nil-nothing (paths bool (snilp sVnil) true) (idpath true))
 (defq sp-zero-nothing (paths bool (snilp (sVnum zzero)) true) (idpath true))
 (elq sp-nil-neq-zero (neg (paths sV sVnil (sVnum zzero))) (lam e (noconf e)))
 ; colours by the sign of the net: green >= 0, red < 0, blue = 0
 (defn sgreen (pi v sV UU) (lam v (paths bool (zltb (snet v) zzero) false)))
 (defn sred (pi v sV UU) (lam v (paths bool (zltb (snet v) zzero) true)))
 (defn sblue (pi v sV UU) (lam v (paths int (snet v) zzero)))
 (elq sp-blue-is-green (pi v sV h (sblue v) (sgreen v)) (lam v h (lin h)))
 (elq sp-green-or-red (pi v sV (coprod (sgreen v) (sred v)))
   (lam v (ldest (zltb (snet v) zzero) (lam c (coprod (sgreen v) (sred v))) (lam e (ii2 e)) (lam e (ii1 e)))))
 (elq sp-green-red-disjoint (pi v sV h (total2 g (sgreen v) (sred v)) empty)
   (lam v h (nopathsfalsetotrue (trans (sym (pr1 h)) (pr2 h)))))
 ; truth is positive green: above the blue floor, both ways
 (elq sp-truth-green (pi v sV h (paths bool (stru v) true) (total2 g (sgreen v) (neg (paths int (snet v) zzero))))
   (lam v h (tpair (lin h) (lam e (lin h e)))))
 (elq sp-green-truth (pi v sV g (sgreen v) n (neg (paths int (snet v) zzero)) (paths bool (stru v) true))
   (lam v g n (ldest (stru v) (lam c (paths bool (stru v) true)) (lam e e) (lam e (absurd (n (lin g e)))))))
 ; a proper list nets the sum of its elements' nets; + is the measure's homomorphism
 (defn svlist (pi xs (list sV) sV) (lam xs (lrec sV (lam q sV) sVnil (lam x t ih (sVcons x ih)) xs)))
 (defn snetl (pi xs (list sV) int) (lam xs (lrec sV (lam q int) zzero (lam x t ih (zadd (snet x) ih)) xs)))
 (elq sp-net-vlist (pi xs (list sV) (paths int (snet (svlist xs)) (snetl xs)))
   (lam xs (ind xs rfl (lam x t ih (cong (lam w (zadd (snet x) w)) ih)))))
 (elq sp-netl-app (pi xs (list sV) ys (list sV) (paths int (snetl (lcat sV xs ys)) (zadd (snetl xs) (snetl ys))))
   (lam xs ys (ind xs (lin (zaddpm zzero (snetl ys)))
     (lam x t ih (lin ih (zaddpm (snet x) (snetl (lcat sV t ys))) (zaddpm (snetl t) (snetl ys))
       (zaddpm (snet x) (snetl t)) (zaddpm (zadd (snet x) (snetl t)) (snetl ys)))))))
 ; the corpus computations
 (defn sl3 (pi a sV b sV c sV (list sV)) (lam a b c (lcons sV a (lcons sV b (lcons sV c (lnil sV))))))
 (defq sp-sat-123 (paths nat (ssat (svlist (sl3 (sVnum (ii1 1)) (sVnum (ii1 2)) (sVnum (ii1 3))))) 6) (idpath 6))
 (defq sp-sat-dotted (paths nat (ssat (sVcons (sVnum (ii1 1)) (sVnum (ii1 2)))) 3) (idpath 3))
 (defq sp-sat-dotted3 (paths nat (ssat (sVcons (sVnum (ii1 1)) (sVcons (sVnum (ii1 2)) (sVnum (ii1 3))))) 6) (idpath 6))
 (defq sp-nil-dotted (paths bool (snilp (sVcons (sVnum zzero) (sVnum (ii1 2)))) false) (idpath false))
 (defq sp-nothings (paths bool (snilp (svlist (lcons sV sVnil (lcons sV sVnil (lnil sV))))) true) (idpath true))
 (defq sp-net-red (paths int (snet (svlist (lcons sV (sVnum (ii2 1)) (lcons sV (sVnum (ii1 1)) (lnil sV))))) (ii2 0)) (idpath (ii2 0)))
 (defq sp-red-red (sred (svlist (lcons sV (sVnum (ii2 1)) (lcons sV (sVnum (ii1 1)) (lnil sV))))) (idpath true))
 (defq sp-blue-zero (sblue (sVnum zzero)) (idpath zzero)))


; --- order: < is a total order. bands symbol < string < number < product < map < top, one int
; key a band, lexicographic on the pair
(test
 (defind sO () () (sOnum (z int) sO) (sOstr (z int) sO) (sOsym (z int) sO)
                  (sOprod (z int) sO) (sOmap (z int) sO) (sOtop (z int) sO))
 (defn oband (pi o sO nat) (lam o (sO_rect (lam q nat) (lam z 2) (lam z 1) (lam z 0) (lam z 3) (lam z 4) (lam z 5) o)))
 (defn okey (pi o sO int) (lam o (sO_rect (lam q int) (lam z z) (lam z z) (lam z z) (lam z z) (lam z z) (lam z z) o)))
 ; band and key rebuild the value, so together they pin it down
 (defn sOmk (pi b nat z int sO)
   (lam b z (nat_rect (lam q sO) (sOsym z) (lam k r (nat_rect (lam q sO) (sOstr z) (lam j t (nat_rect (lam q sO) (sOnum z)
     (lam i u (nat_rect (lam q sO) (sOprod z) (lam h w (nat_rect (lam q sO) (sOmap z) (lam g x (sOtop z)) h)) i)) j)) k)) b)))
 (elq sOmkback (pi o sO (paths sO (sOmk (oband o) (okey o)) o))
   (lam o (ind o (lam z rfl) (lam z rfl) (lam z rfl) (lam z rfl) (lam z rfl) (lam z rfl))))
 (elq sp-eq-from-band-key (pi a sO b sO hb (paths nat (oband a) (oband b)) hk (paths int (okey a) (okey b)) (paths sO a b))
   (lam a b hb hk (trans (sym (sOmkback a))
     (trans (cong (lam w (sOmk w (okey a))) hb) (trans (cong (lam w (sOmk (oband b) w)) hk) (sOmkback b))))))
 (defn sOlt (pi a sO b sO UU)
   (lam a b (coprod (paths bool (natgtb (oband b) (oband a)) true)
                    (total2 e (paths nat (oband a) (oband b)) (paths bool (zltb (okey a) (okey b)) true)))))
 (defn sOle (pi a sO b sO UU) (lam a b (coprod (sOlt a b) (paths sO a b))))
 (elq sp-lt-irrefl (pi a sO h (sOlt a a) empty)
   (lam a h (coprod_rect (lam q empty) (lam x (lin x)) (lam x (lin (pr2 x))) h)))
 (elq sp-lt-trans (pi a sO b sO c sO h1 (sOlt a b) h2 (sOlt b c) (sOlt a c))
   (lam a b c h1 h2 (coprod_rect (lam q (sOlt a c))
     (lam x (coprod_rect (lam q (sOlt a c)) (lam y (ii1 (lin x y))) (lam y (ii1 (lin x (pr1 y)))) h2))
     (lam x (coprod_rect (lam q (sOlt a c)) (lam y (ii1 (lin (pr1 x) y)))
       (lam y (ii2 (tpair (trans (pr1 x) (pr1 y)) (lin (pr2 x) (pr2 y))))) h2))
     h1)))
 (elq sp-lt-asym (pi a sO b sO h1 (sOlt a b) h2 (sOlt b a) empty)
   (lam a b h1 h2 (sp-lt-irrefl a (sp-lt-trans a b a h1 h2))))
 (elq sp-lt-trichotomy (pi a sO b sO (coprod (sOlt a b) (coprod (paths sO a b) (sOlt b a))))
   (lam a b (ldest (natgtb (oband b) (oband a)) (lam c (coprod (sOlt a b) (coprod (paths sO a b) (sOlt b a))))
     (lam e (ii1 (ii1 e)))
     (lam e (ldest (natgtb (oband a) (oband b)) (lam c (coprod (sOlt a b) (coprod (paths sO a b) (sOlt b a))))
       (lam f (ii2 (ii2 (ii1 f))))
       (lam f (ldest (zltb (okey a) (okey b)) (lam c (coprod (sOlt a b) (coprod (paths sO a b) (sOlt b a))))
         (lam g (ii1 (ii2 (tpair (lin e f) g))))
         (lam g (ldest (zltb (okey b) (okey a)) (lam c (coprod (sOlt a b) (coprod (paths sO a b) (sOlt b a))))
           (lam i (ii2 (ii2 (ii2 (tpair (lin e f) i)))))
           (lam i (ii2 (ii1 (sp-eq-from-band-key a b (lin e f) (zpmeq (okey a) (okey b) (lin g i)))))))))))))))
 (defq sp-le-refl (pi a sO (sOle a a)) (lam a (ii2 (idpath a))))
 (elq sp-le-trans (pi a sO b sO c sO h1 (sOle a b) h2 (sOle b c) (sOle a c))
   (lam a b c h1 h2 (coprod_rect (lam q (sOle a c))
     (lam x (coprod_rect (lam q (sOle a c)) (lam y (ii1 (sp-lt-trans a b c x y)))
       (lam y (ii1 (transportf sO (lam w (sOlt a w)) b c y x))) h2))
     (lam x (transportb sO (lam w (sOle w c)) a b x h2))
     h1)))
 (elq sp-le-antisym (pi a sO b sO h1 (sOle a b) h2 (sOle b a) (paths sO a b))
   (lam a b h1 h2 (coprod_rect (lam q (paths sO a b))
     (lam x (coprod_rect (lam q (paths sO a b)) (lam y (absurd (sp-lt-asym a b x y))) (lam y (sym y)) h2))
     (lam x x) h1)))
 (elq sp-le-total (pi a sO b sO (coprod (sOle a b) (sOle b a)))
   (lam a b (coprod_rect (lam q (coprod (sOle a b) (sOle b a))) (lam x (ii1 (ii1 x)))
     (lam x (coprod_rect (lam q (coprod (sOle a b) (sOle b a))) (lam y (ii1 (ii2 y))) (lam y (ii2 (ii1 y))) x))
     (sp-lt-trichotomy a b))))
 ; the band chain, and () a floor mint below the number 0
 (defq sp-symbol-lt-string (pi x int y int (sOlt (sOsym x) (sOstr y))) (lam x y (ii1 (idpath true))))
 (defq sp-string-lt-number (pi x int y int (sOlt (sOstr x) (sOnum y))) (lam x y (ii1 (idpath true))))
 (defq sp-number-lt-product (pi x int y int (sOlt (sOnum x) (sOprod y))) (lam x y (ii1 (idpath true))))
 (defq sp-product-lt-map (pi x int y int (sOlt (sOprod x) (sOmap y))) (lam x y (ii1 (idpath true))))
 (defq sp-map-lt-top (pi x int y int (sOlt (sOmap x) (sOtop y))) (lam x y (ii1 (idpath true))))
 (defq sp-unit-lt-zero (pi z int (sOlt (sOsym z) (sOnum zzero))) (lam z (ii1 (idpath true)))))


; --- * by an int repeats |count| times, a hom from multiplicative int
(test
 (elq zabsneg (pi m nat (paths nat (zabs (znegof m)) m)) (lam m (ind m rfl (lam k ih rfl))))
 (elq zabsmul (pi a int b int (paths nat (zabs (zmul a b)) (mul (zabs a) (zabs b))))
   (lam a b (coprod_rect (lam u (paths nat (zabs (zmul u b)) (mul (zabs u) (zabs b))))
     (lam p (coprod_rect (lam v (paths nat (zabs (zmul (ii1 p) v)) (mul p (zabs v))))
       (lam q (idpath (mul p q))) (lam q (zabsneg (mul p (succ q)))) b))
     (lam p (coprod_rect (lam v (paths nat (zabs (zmul (ii2 p) v)) (mul (succ p) (zabs v))))
       (lam q (zabsneg (mul (succ p) q))) (lam q (idpath (mul (succ p) (succ q)))) b))
     a)))
 (elq zmulcomm (pi a int b int (paths int (zmul a b) (zmul b a)))
   (lam a b (coprod_rect (lam u (paths int (zmul u b) (zmul b u)))
     (lam p (coprod_rect (lam v (paths int (zmul (ii1 p) v) (zmul v (ii1 p))))
       (lam q (cong (lam w (ii1 w)) (natmultcomm p q))) (lam q (cong (lam w (znegof w)) (natmultcomm p (succ q)))) b))
     (lam p (coprod_rect (lam v (paths int (zmul (ii2 p) v) (zmul v (ii2 p))))
       (lam q (cong (lam w (znegof w)) (natmultcomm (succ p) q))) (lam q (cong (lam w (ii1 w)) (natmultcomm (succ p) (succ q)))) b))
     a)))
 (defn smul (pi A UU c int s (list A) (list A)) (lam A c s (srep A (zabs c) s)))
 (defq sp-star-ab-3 (paths (list nat) (smul nat (ii1 3) (lcons nat 97 (lcons nat 98 (lnil nat))))
       (lcons nat 97 (lcons nat 98 (lcons nat 97 (lcons nat 98 (lcons nat 97 (lcons nat 98 (lnil nat))))))))
   (idpath (lcons nat 97 (lcons nat 98 (lcons nat 97 (lcons nat 98 (lcons nat 97 (lcons nat 98 (lnil nat)))))))))
 ; "ab"*-3 is |-3| copies
 (defq sp-star-neg (paths (list nat) (smul nat (ii2 2) (lcons nat 97 (lcons nat 98 (lnil nat))))
       (lcons nat 97 (lcons nat 98 (lcons nat 97 (lcons nat 98 (lcons nat 97 (lcons nat 98 (lnil nat))))))))
   (idpath (lcons nat 97 (lcons nat 98 (lcons nat 97 (lcons nat 98 (lcons nat 97 (lcons nat 98 (lnil nat)))))))))
 (defq sp-star-zero (pi A UU s (list A) (paths (list A) (smul A zzero s) (lnil A))) (lam A s (idpath (lnil A))))
 (elq sp-smul-one (pi A UU s (list A) (paths (list A) (smul A (ii1 1) s) s)) (lam A s (lcatnil A s)))
 (elq sp-smul-hom (pi A UU a int b int s (list A) (paths (list A) (smul A (zmul a b) s) (smul A a (smul A b s))))
   (lam A a b s (trans (cong (lam w (srep A w s)) (zabsmul a b)) (sp-srep-mult A (zabs a) (zabs b) s)))))

; --- () is +'s identity and *'s zero. mixed bands degenerate under +, which buys associativity
; over the whole carrier; sequence * sequence is the cartesian, pairing by pr
(test
 (defind gval (A UU) () (GNum (z int) (gval A)) (GSeq (xs (list A)) (gval A)) (GNom (n nat) (gval A)))
 (defn GUnit (pi A UU (gval A)) (lam A (GNom A 0)))
 (defn gplus (pi A UU a (gval A) b (gval A) (gval A))
   (lam A a b (gval_rect A (lam q (gval A))
     (lam m (gval_rect A (lam q (gval A)) (lam n (GNum A (zadd m n))) (lam ys (GSeq A ys)) (lam n (GNum A m)) b))
     (lam xs (gval_rect A (lam q (gval A)) (lam n (GSeq A xs)) (lam ys (GSeq A (lcat A xs ys))) (lam n (GSeq A xs)) b))
     (lam m (gval_rect A (lam q (gval A)) (lam n b) (lam ys b) (lam n (GNom A (natmax m n))) b))
     a)))
 (defn gtimes (pi A UU pr (pi x A y A A) a (gval A) b (gval A) (gval A))
   (lam A pr a b (gval_rect A (lam q (gval A))
     (lam m (gval_rect A (lam q (gval A)) (lam n (GNum A (zmul m n))) (lam ys (GSeq A (smul A m ys))) (lam n (GUnit A)) b))
     (lam xs (gval_rect A (lam q (gval A)) (lam n (GSeq A (smul A n xs)))
       (lam ys (GSeq A (lflatmap A A (lam x (lmap A A (lam y (pr x y)) ys)) xs))) (lam n (GUnit A)) b))
     (lam m (GUnit A))
     a)))
 (elq natmaxr0 (pi m nat (paths nat (natmax m 0) m)) (lam m (ind m rfl (lam k ih rfl))))
 (elq natmaxidem (pi m nat (paths nat (natmax m m) m)) (lam m (ind m rfl (lam k ih (cong (lam w (succ w)) ih)))))
 (elq natmaxassoc (pi a nat b nat c nat (paths nat (natmax (natmax a b) c) (natmax a (natmax b c))))
   (lam a (ind a (lam b c rfl)
     (lam k ih (lam b (ind b (lam c rfl)
       (lam j r (lam c (ind c rfl (lam i u (cong (lam w (succ w)) (ih j i))))))))))))
 (elq sp-gunit-plus-l (pi A UU x (gval A) (paths (gval A) (gplus A (GUnit A) x) x))
   (lam A x (ind x (lam z rfl) (lam xs rfl) (lam n rfl))))
 (elq sp-gunit-plus-r (pi A UU x (gval A) (paths (gval A) (gplus A x (GUnit A)) x))
   (lam A x (ind x (lam z rfl) (lam xs rfl) (lam n (cong (lam w (GNom A w)) (natmaxr0 n))))))
 (elq sp-gunit-times-l (pi A UU pr (pi x A y A A) x (gval A) (paths (gval A) (gtimes A pr (GUnit A) x) (GUnit A)))
   (lam A pr x rfl))
 (elq sp-gunit-times-r (pi A UU pr (pi x A y A A) x (gval A) (paths (gval A) (gtimes A pr x (GUnit A)) (GUnit A)))
   (lam A pr x (ind x (lam z rfl) (lam xs rfl) (lam n rfl))))
 ; () is not 0: on a string 0 counts to the empty kind, () annihilates
 (defq sp-gzero-annihilates (pi A UU pr (pi x A y A A) ys (list A)
       (paths (gval A) (gtimes A pr (GNum A zzero) (GSeq A ys)) (GSeq A (lnil A))))
   (lam A pr ys (idpath (GSeq A (lnil A)))))
 (elq gnomseq (pi A UU n nat xs (list A) (neg (paths (gval A) (GNom A n) (GSeq A xs)))) (lam A n xs e (noconf e)))
 (elq sp-gunit-ne-zero (pi A UU pr (pi x A y A A) a A
       (neg (paths (gval A) (gtimes A pr (GUnit A) (GSeq A (lcons A a (lnil A)))) (gtimes A pr (GNum A zzero) (GSeq A (lcons A a (lnil A)))))))
   (lam A pr a (gnomseq A 0 (lnil A))))
 ; + associates over the whole carrier, no side conditions
 (elq sp-gplus-assoc (pi A UU x (gval A) y (gval A) z (gval A)
       (paths (gval A) (gplus A (gplus A x y) z) (gplus A x (gplus A y z))))
   (lam A x y z (ind x
     (lam m (ind y (lam n (ind z (lam p (cong (lam w (GNum A w)) (zaddassoc m n p))) (lam zs rfl) (lam k rfl)))
                   (lam ys (ind z (lam p rfl) (lam zs rfl) (lam k rfl)))
                   (lam j (ind z (lam p rfl) (lam zs rfl) (lam k rfl)))))
     (lam xs (ind y (lam n (ind z (lam p rfl) (lam zs rfl) (lam k rfl)))
                    (lam ys (ind z (lam p rfl) (lam zs (cong (lam w (GSeq A w)) (lcatassoc A xs ys zs))) (lam k rfl)))
                    (lam j (ind z (lam p rfl) (lam zs rfl) (lam k rfl)))))
     (lam i (ind y (lam n (ind z (lam p rfl) (lam zs rfl) (lam k rfl)))
                   (lam ys (ind z (lam p rfl) (lam zs rfl) (lam k rfl)))
                   (lam j (ind z (lam p rfl) (lam zs rfl) (lam k (cong (lam w (GNom A w)) (natmaxassoc i j k))))))))))
 ; the point lane: a bounded semilattice, commutative, idempotent, () the bottom
 (elq sp-gnom-plus-comm (pi A UU m nat n nat (paths (gval A) (gplus A (GNom A m) (GNom A n)) (gplus A (GNom A n) (GNom A m))))
   (lam A m n (cong (lam w (GNom A w)) (natmaxcomm m n))))
 (elq sp-gnom-plus-idem (pi A UU n nat (paths (gval A) (gplus A (GNom A n) (GNom A n)) (GNom A n)))
   (lam A n (cong (lam w (GNom A w)) (natmaxidem n))))
 (defq sp-gnom-unit-num (pi A UU n nat z int (total2 l (paths (gval A) (gplus A (GNom A n) (GNum A z)) (GNum A z))
                                                     (paths (gval A) (gplus A (GNum A z) (GNom A n)) (GNum A z))))
   (lam A n z (tpair (idpath (GNum A z)) (idpath (GNum A z)))))
 (defq sp-gnom-unit-seq (pi A UU n nat xs (list A) (total2 l (paths (gval A) (gplus A (GNom A n) (GSeq A xs)) (GSeq A xs))
                                                          (paths (gval A) (gplus A (GSeq A xs) (GNom A n)) (GSeq A xs))))
   (lam A n xs (tpair (idpath (GSeq A xs)) (idpath (GSeq A xs)))))
 (defq sp-gnom-times-l (pi A UU pr (pi x A y A A) n nat x (gval A) (paths (gval A) (gtimes A pr (GNom A n) x) (GUnit A)))
   (lam A pr n x (idpath (GUnit A))))
 (elq sp-gnom-times-r (pi A UU pr (pi x A y A A) n nat x (gval A) (paths (gval A) (gtimes A pr x (GNom A n)) (GUnit A)))
   (lam A pr n x (ind x (lam z rfl) (lam xs rfl) (lam j rfl))))
 ; * associates wherever the cartesian is not engaged
 (elq sp-gtimes-assoc-seq3 (pi A UU pr (pi x A y A A) a int b int s (list A)
       (paths (gval A) (gtimes A pr (gtimes A pr (GSeq A s) (GNum A a)) (GNum A b)) (gtimes A pr (GSeq A s) (gtimes A pr (GNum A a) (GNum A b)))))
   (lam A pr a b s (cong (lam w (GSeq A w))
     (trans (sym (sp-smul-hom A b a s)) (cong (lam w (smul A w s)) (zmulcomm b a))))))
 (elq sp-gtimes-assoc-seq2 (pi A UU pr (pi x A y A A) a int b int s (list A)
       (paths (gval A) (gtimes A pr (gtimes A pr (GNum A a) (GSeq A s)) (GNum A b)) (gtimes A pr (GNum A a) (gtimes A pr (GSeq A s) (GNum A b)))))
   (lam A pr a b s (cong (lam w (GSeq A w))
     (trans (sym (sp-smul-hom A b a s)) (trans (cong (lam w (smul A w s)) (zmulcomm b a)) (sp-smul-hom A a b s))))))
 (elq sp-gtimes-assoc-seq1 (pi A UU pr (pi x A y A A) a int b int s (list A)
       (paths (gval A) (gtimes A pr (gtimes A pr (GNum A a) (GNum A b)) (GSeq A s)) (gtimes A pr (GNum A a) (gtimes A pr (GNum A b) (GSeq A s)))))
   (lam A pr a b s (cong (lam w (GSeq A w)) (sp-smul-hom A a b s))))
 ; a number against a string answers the string whole
 (defq sp-degen-str-num (paths (gval nat) (gplus nat (GSeq nat (lcons nat 120 (lnil nat))) (GNum nat (ii1 66))) (GSeq nat (lcons nat 120 (lnil nat))))
   (idpath (GSeq nat (lcons nat 120 (lnil nat)))))
 (defq sp-degen-num-str (paths (gval nat) (gplus nat (GNum nat (ii1 66)) (GSeq nat (lcons nat 120 (lnil nat)))) (GSeq nat (lcons nat 120 (lnil nat))))
   (idpath (GSeq nat (lcons nat 120 (lnil nat))))))

(puts "spec: ok") (putc 10)
