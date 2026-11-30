; test/uuinf.l -- the lemmas test/uuinfvc.l's and test/uuzbvc.l's proofs cite. C subtraction wraps and
; natminus truncates, so a subtraction owes its no-wrap beside its bound

; --- the order, as inflate's checks read it ---
(test
 (defn inf-le (pi a nat b nat UU) (lam a b (paths bool (natgtb a b) false)))
 (defn inf-lt (pi a nat b nat UU) (lam a b (paths bool (natgtb b a) true)))
 (defq inf-lelts (pi a nat b nat g (inf-le a b) (inf-lt a (succ b)))
   (lam a (nat_rect (lam q (pi b nat g (inf-le q b) (inf-lt q (succ b))))
     (lam b g (idpath true))
     (lam k IH b (nat_rect (lam r (pi g (inf-le (succ k) r) (inf-lt (succ k) (succ r))))
       (lam g (fromempty (inf-lt (succ k) 1) (nopathstruetofalse g)))
       (lam j u g (IH j g))
       b))
     a)))
 (defq inf-ltsle (pi a nat b nat g (inf-lt a (succ b)) (inf-le a b))
   (lam a (nat_rect (lam q (pi b nat g (inf-lt q (succ b)) (inf-le q b)))
     (lam b g (idpath false))
     (lam k IH b (nat_rect (lam r (pi g (inf-lt (succ k) (succ r)) (inf-le (succ k) r)))
       (lam g (fromempty (inf-le (succ k) 0) (nopathsfalsetotrue g)))
       (lam j u g (IH j g))
       b))
     a)))
 (defq inf-ltsu (pi a nat b nat g (inf-lt a b) (inf-le (succ a) b))
   (lam a (nat_rect (lam q (pi b nat g (inf-lt q b) (inf-le (succ q) b)))
     (lam b (nat_rect (lam r (pi g (inf-lt 0 r) (inf-le 1 r)))
       (lam g (fromempty (inf-le 1 0) (nopathsfalsetotrue g)))
       (lam j u g (idpath false))
       b))
     (lam k IH b (nat_rect (lam r (pi g (inf-lt (succ k) r) (inf-le (succ (succ k)) r)))
       (lam g (fromempty (inf-le (succ (succ k)) 0) (nopathsfalsetotrue g)))
       (lam j u g (IH j g))
       b))
     a)))
 (defq inf-ltle (pi a nat b nat g (inf-lt a b) (inf-le a b))
   (lam a b g (natlthtoleh a b g)))
 (defq inf-lttrans (pi a nat b nat c nat g (inf-lt a b) h (inf-le b c) (inf-lt a c))
   (lam a b c g h
     (inf-lelts (succ a) c (istransnatleh (succ a) b c (inf-ltsu a b g) h))))
 (defq inf-letr (pi a nat b nat c nat e (paths nat a b) g (inf-le a c) (inf-le b c))
   (lam a b c e g (transportf nat (lam x (inf-le x c)) a b e g)))
 (defq inf-letl (pi a nat b nat c nat e (paths nat b c) g (inf-le a b) (inf-le a c))
   (lam a b c e g (transportf nat (lam x (inf-le a x)) b c e g)))
 (defq inf-lttr (pi a nat b nat c nat e (paths nat a b) g (inf-lt a c) (inf-lt b c))
   (lam a b c e g (transportf nat (lam x (inf-lt x c)) a b e g)))
 ; a branch on a bool, its answer in hand
 (defn inf-case (pi b bool P (pi x bool UU)
     t (pi e (paths bool b true) (P true)) f (pi e (paths bool b false) (P false)) (P b))
   (lam b P t f
     ((bool_rect (lam x (pi e (paths bool b x) (P x))) t f b) (idpath b)))))

; --- sums: monotone both ways, strictly when strictly ---
(test
 (defq inf-addl (pi c nat a nat b nat g (inf-le a b) (inf-le (add c a) (add c b)))
   (lam c a b g (nat_rect (lam q (inf-le (add q a) (add q b))) g (lam k IH IH) c)))
 (defq inf-leaddl (pi c nat b nat (inf-le c (add b c)))
   (lam c b (nat_rect (lam q (inf-le c (add q c)))
     (isreflnatleh c)
     (lam k IH (natlehsucc c (add k c) IH))
     b)))
 (defq inf-leaddr (pi a nat b nat (inf-le a (add a b)))
   (lam a b (nat_rect (lam q (inf-le q (add q b))) (idpath false) (lam k IH IH) a)))
 (defq inf-addr (pi a nat b nat c nat g (inf-le a b) (inf-le (add a c) (add b c)))
   (lam a (nat_rect (lam q (pi b nat c nat g (inf-le q b) (inf-le (add q c) (add b c))))
     (lam b c g (inf-leaddl c b))
     (lam k IH b (nat_rect
       (lam r (pi c nat g (inf-le (succ k) r) (inf-le (add (succ k) c) (add r c))))
       (lam c g (fromempty (inf-le (add (succ k) c) c) (nopathstruetofalse g)))
       (lam j u c g (IH j c g))
       b))
     a)))
 (defq inf-add2 (pi a nat b nat c nat d nat g (inf-le a b) h (inf-le c d)
     (inf-le (add a c) (add b d)))
   (lam a b c d g h
     (istransnatleh (add a c) (add b c) (add b d) (inf-addr a b c g) (inf-addl b c d h))))
 (defq inf-ltaddl (pi c nat a nat b nat g (inf-lt a b) (inf-lt (add c a) (add c b)))
   (lam c a b g (nat_rect (lam q (inf-lt (add q a) (add q b))) g (lam k IH IH) c)))
 (defq inf-ltaddr (pi a nat b nat c nat g (inf-lt a b) (inf-lt (add a c) (add b c)))
   (lam a b c g
     (inf-lelts (succ (add a c)) (add b c) (inf-addr (succ a) b c (inf-ltsu a b g)))))
 (defq inf-dbl (pi a nat b nat g (inf-le a b) (inf-le (add a a) (add b b)))
   (lam a b g (inf-add2 a b a b g g))))

; --- differences ---
(test
 (defq inf-suble (pi a nat b nat (inf-le (natminus a b) a))
   (lam a (nat_rect (lam q (pi b nat (inf-le (natminus q b) q)))
     (lam b (idpath false))
     (lam k IH b (nat_rect (lam r (inf-le (natminus (succ k) r) (succ k)))
       (isreflnatleh (succ k))
       (lam j u (natlehsucc (natminus k j) k (IH j)))
       b))
     a)))
 (elq 'inf-submono
   '(pi a nat b nat c nat g (inf-le a b) (inf-le (natminus a c) (natminus b c)))
   '(by (intro a) (induction a) (intro b c g) reflexivity (intro k IH b) (induction b) (intro c g) (exact (fromempty _ (nopathstruetofalse g)))
     (intro j u c) (induction c) (intro g) (exact g) (intro m v g) (exact (IH j m g))))
 (elq 'inf-addsub
   '(pi b nat a nat g (inf-le b a) (paths nat (add b (natminus a b)) a))
   '(by (intro b) (induction b) (intro a g) (exact (natminusn0 a)) (intro k IH a) (induction a) (intro g) (exact (fromempty _ (nopathstruetofalse g)))
     (intro j u g) (exact (cong (lam w (succ w)) (IH j g)))))
 ; the walk's step: c past f and short of f + n stands short of n
 (elq 'inf-subshort
   '(pi f nat c nat n nat g (inf-le f c) h (inf-lt c (add f n))
      (inf-lt (natminus c f) n))
   '(by (intro f) (induction f) (intro c n g h) (exact (inf-lttr c (natminus c 0) n (sym (natminusn0 c)) h)) (intro k IH c) (induction c)
     (intro n g h) (exact (fromempty _ (nopathstruetofalse g))) (intro j u n g h) (exact (IH j n g h)))))

; --- class 1: an index a check guards. inflate.h 184-190 ---
(test
 (defq inf-lidx (pi sy nat g (inf-le sy 285) (inf-lt (natminus sy 257) 29))
   (lam sy g (inf-lelts (natminus sy 257) 28 (inf-submono sy 285 257 g)))))

; --- class 2: an index a mask bounds. bb & ((1 << k) - 1) is bb mod 2^k, which is what the model
; --- says: the generator owes the spelling
(test
 (defn inf-mod (pi m nat x nat nat)
   (lam m x (nat_rect (lam q nat) 0
     (lam k r (bool_rect (lam b nat) (succ r) 0 (natgtb m (succ r))))
     x)))
 (5 = vof 0 '(inf-mod 8 21))
 (15 = vof 0 '(inf-mod 16 15))
 (defq inf-modlt (pi p nat x nat (inf-lt (inf-mod (succ p) x) (succ p)))
   (lam p x (nat_rect (lam q (inf-lt (inf-mod (succ p) q) (succ p)))
     (idpath true)
     (lam k IH (inf-case (natgtb (succ p) (succ (inf-mod (succ p) k)))
       (lam b (inf-lt (bool_rect (lam c nat) (succ (inf-mod (succ p) k)) 0 b) (succ p)))
       (lam e e)
       (lam e (idpath true))))
     x))))

; --- class 3: a match copy. inflate.h 191-205, past its two checks ---
(test
 ; d <= op: dp[k] and sp[k]
 (defq inf-cw (pi op nat k nat l nat cap nat g (inf-lt k l) h (inf-le (add op l) cap)
     (inf-lt (add op k) cap))
   (lam op k l cap g h
     (inf-lttrans (add op k) (add op l) cap (inf-ltaddl op k l g) h)))
 ; d > op: h = min (d - op) l comes from the dictionary, the rest from the output
 (defn inf-h (pi d nat op nat l nat nat)
   (lam d op l (bool_rect (lam b nat) (natminus d op) l (natgtb l (natminus d op)))))
 (defq inf-hle (pi d nat op nat l nat (inf-le (inf-h d op l) (natminus d op)))
   (lam d op l (inf-case (natgtb l (natminus d op))
     (lam b (inf-le (bool_rect (lam c nat) (natminus d op) l b) (natminus d op)))
     (lam e (isreflnatleh (natminus d op)))
     (lam e e))))
 (defq inf-hlel (pi d nat op nat l nat (inf-le (inf-h d op l) l))
   (lam d op l (inf-case (natgtb l (natminus d op))
     (lam b (inf-le (bool_rect (lam c nat) (natminus d op) l b) l))
     (lam e (inf-ltle (natminus d op) l e))
     (lam e (isreflnatleh l)))))
 ; memcpy (.., dic + nd - (d - op), h): start no wrap, end within nd
 (defq inf-cancel (pi a nat b nat (paths nat (natminus (add a b) a) b))
   (lam a b (nat_rect (lam q (paths nat (natminus (add q b) q) b))
     (natminusn0 b)
     (lam k IH IH)
     a)))
 (defq inf-dnowrap (pi d nat op nat nd nat g (inf-le d (add op nd)) (inf-le (natminus d op) nd))
   (lam d op nd g
     (inf-letl (natminus d op) (natminus (add op nd) op) nd (inf-cancel op nd)
       (inf-submono d (add op nd) op g))))
 (defq inf-dr (pi d nat op nat l nat nd nat g (inf-le d (add op nd))
     (inf-le (add (natminus nd (natminus d op)) (inf-h d op l)) nd))
   (lam d op l nd g
     (inf-letl (add (natminus nd (natminus d op)) (inf-h d op l))
       (add (natminus nd (natminus d op)) (natminus d op)) nd
       (pathscomp0 nat (add (natminus nd (natminus d op)) (natminus d op))
         (add (natminus d op) (natminus nd (natminus d op))) nd
         (natpluscomm (natminus nd (natminus d op)) (natminus d op))
         (inf-addsub (natminus d op) nd (inf-dnowrap d op nd g)))
       (inf-addl (natminus nd (natminus d op)) (inf-h d op l) (natminus d op) (inf-hle d op l)))))
 ; out[op + k - d] past the dictionary: k past h has left it, so the reach no longer wraps
 (defq inf-dknowrap (pi d nat op nat l nat k nat g (inf-le op d)
     x (inf-le (inf-h d op l) k) y (inf-lt k l) (inf-le d (add op k)))
   (lam d op l k g
     (inf-case (natgtb l (natminus d op))
       (lam b (pi x (inf-le (bool_rect (lam c nat) (natminus d op) l b) k)
         y (inf-lt k l) (inf-le d (add op k))))
       (lam e x y
         (inf-letr (add op (natminus d op)) d (add op k) (inf-addsub op d g)
           (inf-addl op (natminus d op) k x)))
       (lam e x y
         (fromempty (inf-le d (add op k)) (natlehtonegnatgth l k x y)))))))

; --- the counts to come
(test
 (defn inf-sum (pi cnt (pi l nat nat) f nat l nat nat)
   (lam cnt f (nat_rect (lam q (pi l nat nat))
     (lam l 0)
     (lam k IH l (add (cnt l) (IH (succ l))))
     f))))

; --- class 5: what a loop left in an array. inf_build, prefix.h 16-20: ofs[v] after i symbols is what
; --- came before v plus the v's so far, so sym[ofs[lens[i]]++] stays under nsym on any lengths at all
(test
 (defn inf-eqb (pi n nat m nat bool)
   (lam n (nat_rect (lam q (pi m nat bool))
     (lam m (nat_rect (lam r bool) true (lam j u false) m))
     (lam k IH m (nat_rect (lam r bool) false (lam j u (IH j)) m))
     n)))
 (defq inf-eqp (pi a nat b nat e (paths bool (inf-eqb a b) true) (paths nat a b))
   (lam a (nat_rect (lam q (pi b nat e (paths bool (inf-eqb q b) true) (paths nat q b)))
     (lam b (nat_rect (lam r (pi e (paths bool (inf-eqb 0 r) true) (paths nat 0 r)))
       (lam e (idpath 0))
       (lam j u e (fromempty (paths nat 0 (succ j)) (nopathsfalsetotrue e)))
       b))
     (lam k IH b (nat_rect (lam r (pi e (paths bool (inf-eqb (succ k) r) true) (paths nat (succ k) r)))
       (lam e (fromempty (paths nat (succ k) 0) (nopathsfalsetotrue e)))
       (lam j u e (maponpaths nat nat (lam w (succ w)) k j (IH j e)))
       b))
     a)))
 (defq inf-gtne (pi x nat l nat g (inf-lt x l) (paths bool (inf-eqb x l) false))
   (lam x (nat_rect (lam q (pi l nat g (inf-lt q l) (paths bool (inf-eqb q l) false)))
     (lam l (nat_rect (lam r (pi g (inf-lt 0 r) (paths bool (inf-eqb 0 r) false)))
       (lam g (fromempty (paths bool (inf-eqb 0 0) false) (nopathsfalsetotrue g)))
       (lam j u g (idpath false))
       l))
     (lam k IH l (nat_rect (lam r (pi g (inf-lt (succ k) r) (paths bool (inf-eqb (succ k) r) false)))
       (lam g (idpath false))
       (lam j u g (IH j g))
       l))
     x)))
 (defn inf-d (pi x nat v nat nat) (lam x v (bool_rect (lam b nat) 1 0 (inf-eqb x v))))
 (defn inf-count (pi L (pi i nat nat) v nat n nat nat)
   (lam L v n (nat_rect (lam q nat) 0 (lam k r (add (inf-d (L k) v) r)) n)))

 ; a sum over lengths splits, and a snoc is what the C's ofs[l + 1] = ofs[l] + cnt[l] walks
 (defq inf-lswap (pi b nat c nat d nat (paths nat (add b (add c d)) (add c (add b d))))
   (lam b c d (nat_rect (lam q (paths nat (add q (add c d)) (add c (add q d))))
     (idpath (add c d))
     (lam k IH (pathscomp0 nat (succ (add k (add c d))) (succ (add c (add k d))) (add c (succ (add k d)))
       (maponpaths nat nat (lam w (succ w)) (add k (add c d)) (add c (add k d)) IH)
       (pathsinv0 nat (add c (succ (add k d))) (succ (add c (add k d))) (natplusnsm c (add k d)))))
     b)))
 (defq inf-swap4 (pi a nat b nat c nat d nat
     (paths nat (add (add a b) (add c d)) (add (add a c) (add b d))))
   (lam a b c d (nat_rect (lam q (paths nat (add (add q b) (add c d)) (add (add q c) (add b d))))
     (inf-lswap b c d)
     (lam k IH (maponpaths nat nat (lam w (succ w))
       (add (add k b) (add c d)) (add (add k c) (add b d)) IH))
     a)))
 (elq 'inf-sumadd
   '(pi f (pi v nat nat) g (pi v nat nat) o nat l nat
      (paths nat (inf-sum (lam v (add (f v) (g v))) o l) (add (inf-sum f o l) (inf-sum g o l))))
   '(by (intro f g o) (induction o) (intro l) reflexivity (intro k IH l)
     (exact (trans (cong (lam w (add (add (f l) (g l)) w)) (IH (succ l))) (inf-swap4 (f l) (g l) (inf-sum f k (succ l)) (inf-sum g k (succ l)))))))
 (elq 'inf-snoc
   '(pi f (pi v nat nat) o nat l nat
      (paths nat (inf-sum f (succ o) l) (add (inf-sum f o l) (f (add l o)))))
   '(by (intro f o) (induction o) (intro l) (exact (trans (natplusr0 (f l)) (cong f (sym (natplusr0 l)))))
     (intro k IH l) (exact (trans (cong (lam w (add (f l) w)) (IH (succ l))) (trans (sym (natplusassoc (f l) (inf-sum f k (succ l)) (f (add (succ l) k))))
     (cong (lam w (add (add (f l) (inf-sum f k (succ l))) (f w))) (sym (natplusnsm l k))))))))

 ; one symbol has one length, so over the lengths it counts at most once
 (defq inf-dzero (pi x nat o nat l nat g (inf-lt x l) (paths nat (inf-sum (inf-d x) o l) 0))
   (lam x o (nat_rect (lam q (pi l nat g (inf-lt x l) (paths nat (inf-sum (inf-d x) q l) 0)))
     (lam l g (idpath 0))
     (lam k IH l g
       (inf-case (inf-eqb x l)
         (lam b (paths nat (add (bool_rect (lam c nat) 1 0 b) (inf-sum (inf-d x) k (succ l))) 0))
         (lam e (fromempty (paths nat (succ (inf-sum (inf-d x) k (succ l))) 0)
           (nopathstruetofalse (pathscomp0 bool true (inf-eqb x l) false
             (pathsinv0 bool (inf-eqb x l) true e) (inf-gtne x l g)))))
         (lam e (IH (succ l) (inf-lelts x l (inf-ltle x l g))))))
     o)))
 (elq 'inf-done
   '(pi x nat o nat l nat (inf-le (inf-sum (inf-d x) o l) 1))
   '(by (intro x o) (induction o) (intro l) reflexivity (intro k IH l) (case (inf-eqb x l) e)
     (exact (inf-letr 0 (inf-sum (inf-d x) k (succ l)) 0 (sym (inf-dzero x k (succ l) (inf-lelts x l (inf-letl x x l (inf-eqp x l e) (isreflnatleh x))))) (idpath false)))
     (exact (IH (succ l)))))
 (defq inf-sum0 (pi o nat l nat (paths nat (inf-sum (lam v 0) o l) 0))
   (lam o (nat_rect (lam q (pi l nat (paths nat (inf-sum (lam v 0) q l) 0)))
     (lam l (idpath 0))
     (lam k IH l (IH (succ l)))
     o)))
 ; so all the counts together are at most the symbols: cnt[1] + .. + cnt[15] <= nsym
 (elq 'inf-sumcount
   '(pi L (pi i nat nat) o nat l nat n nat
      (inf-le (inf-sum (lam v (inf-count L v n)) o l) n))
   '(by (intro L o l n) (induction n) (exact (inf-letr 0 (inf-sum (lam v 0) o l) 0 (sym (inf-sum0 o l)) (idpath false))) (intro k IH)
     (exact (inf-letr _ (inf-sum (lam v (add (inf-d (L k) v) (inf-count L v k))) o l) (succ k) (sym (inf-sumadd (inf-d (L k)) (lam v (inf-count L v k)) o l))
     (inf-add2 (inf-sum (inf-d (L k)) o l) 1 (inf-sum (lam v (inf-count L v k)) o l) k (inf-done (L k) o l) IH)))))

 ; a later symbol of the same length sees this one counted
 (defq inf-countmono (pi L (pi i nat nat) v nat i nat m nat
     (inf-le (inf-count L v i) (inf-count L v (add m i))))
   (lam L v i m (nat_rect (lam q (inf-le (inf-count L v i) (inf-count L v (add q i))))
     (isreflnatleh (inf-count L v i))
     (lam k IH
       (istransnatleh (inf-count L v i) (inf-count L v (add k i)) (inf-count L v (succ (add k i))) IH
         (inf-leaddl (inf-count L v (add k i)) (inf-d (L (add k i)) v))))
     m)))
 (elq 'inf-counthit
   '(pi L (pi i nat nat) v nat i nat N nat g (inf-lt i N)
      e (paths bool (inf-eqb (L i) v) true) (inf-lt (inf-count L v i) (inf-count L v N)))
   '(by (intro L v i N g e)
     (exact (inf-lelts (succ (inf-count L v i)) (inf-count L v N) (inf-letr (inf-count L v (succ i)) (succ (inf-count L v i)) (inf-count L v N)
     (maponpaths bool nat (lam b (add (bool_rect (lam c nat) 1 0 b) (inf-count L v i))) (inf-eqb (L i) v) true e)
     (inf-letl (inf-count L v (succ i)) (inf-count L v (add (natminus N (succ i)) (succ i))) (inf-count L v N)
     (maponpaths nat nat (lam w (inf-count L v w)) (add (natminus N (succ i)) (succ i)) N (trans (natpluscomm (natminus N (succ i)) (succ i)) (inf-addsub (succ i) N (inf-ltsu i N g))))
     (inf-countmono L v (succ i) (natminus N (succ i)))))))))
 (defq inf-symclosed (pi L (pi i nat nat) N nat i nat o nat g (inf-lt i N)
     e (paths bool (inf-eqb (L i) (succ o)) true)
       (inf-lt (add (inf-sum (lam v (inf-count L v N)) o 1) (inf-count L (succ o) i)) N))
   (lam L N i o g e
     (inf-lttrans (add (inf-sum (lam v (inf-count L v N)) o 1) (inf-count L (succ o) i))
       (add (inf-sum (lam v (inf-count L v N)) o 1) (inf-count L (succ o) N)) N
       (inf-ltaddl (inf-sum (lam v (inf-count L v N)) o 1) (inf-count L (succ o) i) (inf-count L (succ o) N)
         (inf-counthit L (succ o) i N g e))
       (inf-letr (inf-sum (lam v (inf-count L v N)) (succ o) 1)
         (add (inf-sum (lam v (inf-count L v N)) o 1) (inf-count L (succ o) N)) N
         (inf-snoc (lam v (inf-count L v N)) o 1)
         (inf-sumcount L (succ o) 1 N)))))

 ; the C loop itself: ofs as an array, one write per nonzero length
 (defn inf-upd (pi f (pi j nat nat) k nat v nat j nat nat)
   (lam f k v j (bool_rect (lam b nat) v (f j) (inf-eqb k j)))))

; --- class 6: the bit buffer. inflate.h's FILL and TAKE. what is consumed plus what is buffered is
; --- what was read, which is the no-wrap, the shift range and the termination measure at once
(test
 (defn inf-by8 (pi x nat nat)
   (lam x (nat_rect (lam q nat) 0
     (lam k r (succ (succ (succ (succ (succ (succ (succ (succ r)))))))))
     x)))
 (defq inf-by8add (pi a nat b nat (paths nat (inf-by8 (add a b)) (add (inf-by8 a) (inf-by8 b))))
   (lam a b (nat_rect (lam q (paths nat (inf-by8 (add q b)) (add (inf-by8 q) (inf-by8 b))))
     (idpath (inf-by8 b))
     (lam k IH (maponpaths nat nat (lam w (add 8 w))
       (inf-by8 (add k b)) (add (inf-by8 k) (inf-by8 b)) IH))
     a)))
 (defq inf-by8refl (pi a nat b nat g (inf-le (inf-by8 a) (inf-by8 b)) (inf-le a b))
   (lam a (nat_rect (lam q (pi b nat g (inf-le (inf-by8 q) (inf-by8 b)) (inf-le q b)))
     (lam b g (idpath false))
     (lam k IH b (nat_rect
       (lam r (pi g (inf-le (inf-by8 (succ k)) (inf-by8 r)) (inf-le (succ k) r)))
       (lam g g)
       (lam j u g (IH j g))
       b))
     a)))
 (defq inf-by8mono (pi a nat b nat g (inf-le a b) (inf-le (inf-by8 a) (inf-by8 b)))
   (lam a (nat_rect (lam q (pi b nat g (inf-le q b) (inf-le (inf-by8 q) (inf-by8 b))))
     (lam b g (idpath false))
     (lam k IH b (nat_rect
       (lam r (pi g (inf-le (succ k) r) (inf-le (inf-by8 (succ k)) (inf-by8 r))))
       (lam g (fromempty (inf-le (inf-by8 (succ k)) 0) (nopathstruetofalse g)))
       (lam j u g (IH j g))
       b))
     a)))
 ; bc >> 3 and bc & 7
 (defn inf-div8 (pi x nat nat)
   (lam x (nat_rect (lam q nat) 0
     (lam k r (bool_rect (lam b nat) r (succ r) (natgtb 8 (succ (inf-mod 8 k)))))
     x)))
 (elq 'inf-divmod
   '(pi x nat (paths nat (add (inf-by8 (inf-div8 x)) (inf-mod 8 x)) x))
   '(by (intro x) (induction x) reflexivity (intro k IH) (split e)
     (exact (trans (natplusnsm (inf-by8 (inf-div8 k)) (inf-mod 8 k)) (cong (lam w (succ w)) IH)))
     (exact (trans (natplusr0 (inf-by8 (succ (inf-div8 k)))) (trans (trans (natpluscomm 8 (inf-by8 (inf-div8 k))) (natplusnsm (inf-by8 (inf-div8 k)) 7))
     (cong (lam w (succ w)) (trans (maponpaths nat nat (lam w (add (inf-by8 (inf-div8 k)) w)) 7 (inf-mod 8 k) (isantisymmnatleh 7 (inf-mod 8 k) e (inf-ltsle (inf-mod 8 k) 7 (inf-modlt 7 k)))) IH)))))))
 (defq inf-div8le (pi x nat g (inf-le x 63) (inf-le (inf-div8 x) 7))
   (lam x g
     (coprod_rect (lam c (inf-le (inf-div8 x) 7))
       (lam e (fromempty (inf-le (inf-div8 x) 7) (nopathstruetofalse
         (istransnatleh 64 (inf-by8 (inf-div8 x)) 63
           (inf-by8mono 8 (inf-div8 x) (inf-ltsu 7 (inf-div8 x) e))
           (istransnatleh (inf-by8 (inf-div8 x)) x 63
             (inf-letl (inf-by8 (inf-div8 x)) (add (inf-by8 (inf-div8 x)) (inf-mod 8 x)) x
               (inf-divmod x) (inf-leaddr (inf-by8 (inf-div8 x)) (inf-mod 8 x)))
             g)))))
       (lam e e)
       (natgthorleh (inf-div8 x) 7))))
 (defq inf-swap3 (pi a nat b nat c nat (paths nat (add (add a b) c) (add (add a c) b)))
   (lam a b c (pathscomp0 nat (add (add a b) c) (add a (add b c)) (add (add a c) b)
     (natplusassoc a b c)
     (pathscomp0 nat (add a (add b c)) (add a (add c b)) (add (add a c) b)
       (maponpaths nat nat (lam w (add a w)) (add b c) (add c b) (natpluscomm b c))
       (pathsinv0 nat (add (add a c) b) (add a (add c b)) (natplusassoc a c b))))))
 ; the invariant is carry + (by8 ip) = cons + bc: what came before these bytes, read, consumed,
 ; buffered. a stream read at one go carries 0
 (defn inf-bits-inv (pi carry nat ip nat cons nat bc nat UU)
   (lam carry ip cons bc (paths nat (add carry (inf-by8 ip)) (add cons bc))))
 (defq inf-carry (pi b nat x nat y nat c nat i (paths nat (add b x) c) (paths nat (add b (add x y)) (add c y)))
   (lam b x y c i
     (pathscomp0 nat (add b (add x y)) (add (add b x) y) (add c y)
       (pathsinv0 nat (add (add b x) y) (add b (add x y)) (natplusassoc b x y))
       (maponpaths nat nat (lam z (add z y)) (add b x) c i))))
 ; TAKE
 (defq inf-take (pi carry nat ip nat cons nat bc nat k nat g (inf-le k bc) i (inf-bits-inv carry ip cons bc)
     (inf-bits-inv carry ip (add cons k) (natminus bc k)))
   (lam carry ip cons bc k g i
     (pathscomp0 nat (add carry (inf-by8 ip)) (add cons bc) (add (add cons k) (natminus bc k))
       i
       (pathscomp0 nat (add cons bc) (add cons (add k (natminus bc k))) (add (add cons k) (natminus bc k))
         (maponpaths nat nat (lam w (add cons w)) bc (add k (natminus bc k))
           (pathsinv0 nat (add k (natminus bc k)) bc (inf-addsub k bc g)))
         (pathsinv0 nat (add (add cons k) (natminus bc k)) (add cons (add k (natminus bc k)))
           (natplusassoc cons k (natminus bc k)))))))
 ; bc + 8 * (7 - (bc >> 3)) is 56 + (bc & 7), which is bc | 56
 (elq 'inf-fillw56
   '(pi bc nat g (inf-le bc 63)
      (paths nat (add bc (inf-by8 (natminus 7 (inf-div8 bc)))) (add 56 (inf-mod 8 bc))))
   '(by (intro bc g)
     (exact (trans (cong (lam w (add w (inf-by8 (natminus 7 (inf-div8 bc))))) (sym (inf-divmod bc)))
     (trans (inf-swap3 (inf-by8 (inf-div8 bc)) (inf-mod 8 bc) (inf-by8 (natminus 7 (inf-div8 bc))))
     (cong (lam w (add w (inf-mod 8 bc))) (trans (sym (inf-by8add (inf-div8 bc) (natminus 7 (inf-div8 bc))))
     (cong inf-by8 (inf-addsub (inf-div8 bc) 7 (inf-div8le bc g))))))))))
 ; FILL's wide path: ip += 7 - (bc >> 3), bc |= 56, and what spilled is read again
 (elq 'inf-fillw
   '(pi carry nat ip nat cons nat bc nat g (inf-le bc 63) i (inf-bits-inv carry ip cons bc)
      (inf-bits-inv carry (add ip (natminus 7 (inf-div8 bc))) cons (add 56 (inf-mod 8 bc))))
   '(by (intro carry ip cons bc g i)
     (exact (trans (cong (lam z (add carry z)) (inf-by8add ip (natminus 7 (inf-div8 bc))))
     (trans (inf-carry carry (inf-by8 ip) (inf-by8 (natminus 7 (inf-div8 bc))) (add cons bc) i)
     (trans (natplusassoc cons bc (inf-by8 (natminus 7 (inf-div8 bc)))) (cong (lam w (add cons w)) (inf-fillw56 bc g))))))))
 ; a wide fill leaves bc | 56, and a take only lowers bc: a shift by bc stays under the word
 (defq inf-or56 (pi bc nat (inf-le (add 56 (inf-mod 8 bc)) 63))
   (lam bc (inf-addl 56 (inf-mod 8 bc) 7 (inf-ltsle (inf-mod 8 bc) 7 (inf-modlt 7 bc)))))
 (defq inf-sub63 (pi bc nat k nat s (inf-le bc 63) (inf-le (natminus bc k) 63))
   (lam bc k s (istransnatleh (natminus bc k) bc 63 (inf-suble bc k) s)))
 ; a stored block's pos = ip - (bc >> 3), bc whole bytes by then: it does not wrap
 (defq inf-pos (pi ip nat cons nat q nat i (inf-bits-inv 0 ip cons (inf-by8 q)) (inf-le q ip))
   (lam ip cons q i
     (inf-by8refl q ip
       (inf-letl (inf-by8 q) (add cons (inf-by8 q)) (inf-by8 ip)
         (pathsinv0 nat (inf-by8 ip) (add cons (inf-by8 q)) i)
         (inf-leaddl (inf-by8 q) cons)))))

 (defn inf-go (pi S UU R UU step (pi s S (coprod S R)) f nat s S (coprod R unit))
   (lam S R step f (nat_rect (lam q (pi s S (coprod R unit)))
     (lam s (ii2 tt))
     (lam k IH s
       (coprod_rect (lam c (coprod R unit)) (lam t (IH t)) (lam r (ii1 r)) (step s)))
     f)))
 )

; --- class 7: widths. nat has none, so each law says a value stays under a power, named and never
; --- evaluated: 2^31 as a literal would be unary in rocq and an endless fold here
(test
 (defn inf-pow (pi k nat nat) (lam k (nat_rect (lam q nat) 1 (lam j p (add p p)) k)))
 (defq inf-powpos (pi k nat (inf-lt 0 (inf-pow k)))
   (lam k (nat_rect (lam q (inf-lt 0 (inf-pow q)))
     (idpath true)
     (lam j IH (inf-lttrans 0 (inf-pow j) (add (inf-pow j) (inf-pow j)) IH (inf-leaddr (inf-pow j) (inf-pow j))))
     k)))
 (defq inf-powle (pi a nat b nat g (inf-le a b) (inf-le (inf-pow a) (inf-pow b)))
   (lam a (nat_rect (lam q (pi b nat g (inf-le q b) (inf-le (inf-pow q) (inf-pow b))))
     (lam b g (inf-ltsu 0 (inf-pow b) (inf-powpos b)))
     (lam k IH b (nat_rect (lam r (pi g (inf-le (succ k) r) (inf-le (inf-pow (succ k)) (inf-pow r))))
       (lam g (fromempty (inf-le (inf-pow (succ k)) (inf-pow 0)) (nopathstruetofalse g)))
       (lam j u g (inf-dbl (inf-pow k) (inf-pow j) (IH j g)))
       b))
     a)))
 (defq inf-lelt (pi a nat b nat c nat g (inf-le a b) h (inf-lt b c) (inf-lt a c))
   (lam a b c g h
     (inf-lttrans a (succ b) c (inf-lelts a b g) (inf-ltsu b c h))))
 (defq inf-lt2 (pi a nat (inf-lt a (add a 2)))
   (lam a (nat_rect (lam q (inf-lt q (add q 2))) (idpath true) (lam k IH IH) a)))
 ; code's two steps: the or, then the shift. code + 2 <= 2^l, the room the or and the shift take up
 (defq inf-wor (pi a nat b nat p nat h (inf-le b 1) g (inf-le (add a 2) p) (inf-lt (add a b) p))
   (lam a b p h g
     (inf-lelt (add a b) (add a 1) p (inf-addl a b 1 h)
       (inf-lttrans (add a 1) (add a 2) p (inf-ltaddl a 1 2 (idpath true)) g))))
 (defq inf-two (pi y nat (paths nat (add (add y 1) (add y 1)) (add (add y y) 2)))
   (lam y (pathscomp0 nat (add (add y 1) (add y 1)) (add y (succ (add y 1))) (add (add y y) 2)
     (natplusassoc y 1 (add y 1))
     (pathscomp0 nat (add y (succ (add y 1))) (add y (add y 2)) (add (add y y) 2)
       (maponpaths nat nat (lam w (add y w)) (succ (add y 1)) (add y 2)
         (pathsinv0 nat (add y 2) (succ (add y 1)) (natplusnsm y 1)))
       (pathsinv0 nat (add (add y y) 2) (add y (add y 2)) (natplusassoc y y 2))))))
 (defq inf-wsh (pi a nat b nat p nat h (inf-le b 1) g (inf-le (add a 2) p)
     (inf-le (add (add (add a b) (add a b)) 2) (add p p)))
   (lam a b p h g
     (inf-letr (add (add (add a b) 1) (add (add a b) 1)) (add (add (add a b) (add a b)) 2) (add p p)
       (inf-two (add a b))
       (inf-dbl (add (add a b) 1) p
         (istransnatleh (add (add a b) 1) (add a 2) p
           (inf-letr (add a (add b 1)) (add (add a b) 1) (add a 2)
             (pathsinv0 nat (add (add a b) 1) (add a (add b 1)) (natplusassoc a b 1))
             (inf-addl a (add b 1) 2 (inf-addr b 1 1 h)))
           g)))))
 ; inf_build's cnt[lens[i]]++: each count is at most the symbols, so uint16_t holds it
 (defq inf-dle (pi x nat v nat (inf-le (inf-d x v) 1))
   (lam x v (inf-case (inf-eqb x v) (lam b (inf-le (bool_rect (lam z nat) 1 0 b) 1))
     (lam e (idpath false)) (lam e (idpath false)))))
 (defq inf-cntle (pi L (pi i nat nat) v nat n nat (inf-le (inf-count L v n) n))
   (lam L v n (nat_rect (lam q (inf-le (inf-count L v q) q))
     (idpath false)
     (lam k IH (inf-add2 (inf-d (L k) v) 1 (inf-count L v k) k (inf-dle (L k) v) IH))
     n)))
 ; a tab entry, (s << 4) | l, in uint16_t: s under 4096 and l under 16
 (defn inf-by16 (pi x nat nat) (lam x (nat_rect (lam q nat) 0 (lam k r (add 16 r)) x)))
 (defq inf-by16mono (pi a nat b nat g (inf-le a b) (inf-le (inf-by16 a) (inf-by16 b)))
   (lam a (nat_rect (lam q (pi b nat g (inf-le q b) (inf-le (inf-by16 q) (inf-by16 b))))
     (lam b g (idpath false))
     (lam k IH b (nat_rect (lam r (pi g (inf-le (succ k) r) (inf-le (inf-by16 (succ k)) (inf-by16 r))))
       (lam g (fromempty (inf-le (inf-by16 (succ k)) (inf-by16 0)) (nopathstruetofalse g)))
       (lam j u g (IH j g))
       b))
     a)))
 (defq inf-entry (pi s nat l nat p nat g (inf-lt s p) h (inf-lt l 16)
     (inf-lt (add (inf-by16 s) l) (inf-by16 p)))
   (lam s l p g h
     (inf-lttrans (add (inf-by16 s) l) (inf-by16 (succ s)) (inf-by16 p)
       (transportf nat (lam x (inf-lt (add (inf-by16 s) l) x))
         (add (inf-by16 s) 16) (add 16 (inf-by16 s)) (natpluscomm (inf-by16 s) 16)
         (inf-ltaddl (inf-by16 s) l 16 h))
       (inf-by16mono (succ s) p (inf-ltsu s p g)))))
 ; p at 4096 is 2^16, so uint16_t holds it
 (65536 = vof 0 '(inf-by16 4096))
 ; j += 1u << l, for j under the table and l at most its root: the sum stays under twice the table
 (defq inf-tabstep (pi j nat l nat r nat g (inf-lt j (inf-pow r)) h (inf-le l r)
     (inf-lt (add j (inf-pow l)) (inf-pow (succ r))))
   (lam j l r g h
     (inf-lttrans (add j (inf-pow l)) (add (inf-pow r) (inf-pow l)) (add (inf-pow r) (inf-pow r))
       (inf-ltaddr j (inf-pow r) (inf-pow l) g)
       (inf-addl (inf-pow r) (inf-pow l) (inf-pow r) (inf-powle l r h)))))
 (defq inf-bstep (pi cnt (pi l nat nat) n nat k nat l nat idx nat
     g (inf-le (add idx (inf-sum cnt (succ k) l)) n)
       (inf-le (add (add idx (cnt l)) (inf-sum cnt k (succ l))) n))
   (lam cnt n k l idx g
     (inf-letr (add idx (add (cnt l) (inf-sum cnt k (succ l))))
       (add (add idx (cnt l)) (inf-sum cnt k (succ l))) n
       (pathsinv0 nat (add (add idx (cnt l)) (inf-sum cnt k (succ l)))
         (add idx (add (cnt l) (inf-sum cnt k (succ l))))
         (natplusassoc idx (cnt l) (inf-sum cnt k (succ l))))
       g)))
 (defq inf-updle (pi f (pi j nat nat) k nat v nat B nat g (pi j nat (inf-le (f j) B)) h (inf-le v B)
     j nat (inf-le (inf-upd f k v j) B))
   (lam f k v B g h j
     (inf-case (inf-eqb k j)
       (lam b (inf-le (bool_rect (lam z nat) v (f j) b) B))
       (lam e h)
       (lam e (g j)))))
 ; the fast lane's word copy: from 266 bytes of room a word starting before op + l ends within cap
 (defq inf-fastw (pi op nat l nat dp nat cap nat g (inf-lt dp (add op l)) h (inf-le l 258)
     r (inf-le (add op 266) cap) (inf-le (add dp 8) cap))
   (lam op l dp cap g h r
     (istransnatleh (add dp 8) (add op 266) cap
       (inf-ltle (add dp 8) (add op 266)
         (inf-lttrans (add dp 8) (add (add op l) 8) (add op 266)
           (inf-ltaddr dp (add op l) 8 g)
           (inf-letr (add op (add l 8)) (add (add op l) 8) (add op 266)
             (pathsinv0 nat (add (add op l) 8) (add op (add l 8)) (natplusassoc op l 8))
             (inf-addl op (add l 8) 266 (inf-addr l 258 8 h)))))
       r)))
 ; and its budget for a pair, topped up to 48: 15 + 5 + 15 + 13 bits leave bc no wrap
 (defq inf-fastbits (pi a nat b nat c nat d nat bc nat
     ga (inf-le a 15) gb (inf-le b 5) gc (inf-le c 15) gd (inf-le d 13) g (inf-le 48 bc)
       (inf-le (add a (add b (add c d))) bc))
   (lam a b c d bc ga gb gc gd g
     (istransnatleh (add a (add b (add c d))) 48 bc
       (inf-add2 a 15 (add b (add c d)) 33 ga
         (inf-add2 b 5 (add c d) 28 gb (inf-add2 c 15 d 13 gc gd)))
       g)))
 )

; --- what the generated inf_walk owes, test/uuinfvc.l asks for these ---
(test
 (defq inf-powfit (pi x nat l nat w nat g (inf-lt x (inf-pow l)) h (inf-le l w)
     (inf-lt x (inf-pow w)))
   (lam x l w g h
     (inf-lttrans x (inf-pow l) (inf-pow w) g (inf-powle l w h))))
 (defq inf-lew (pi l nat w nat g (inf-lt l 16) h (inf-le 31 w) (inf-le l w))
   (lam l w g h
     (istransnatleh l 16 w (inf-ltle l 16 g) (istransnatleh 16 31 w (idpath false) h))))
 (defq inf-subsucc (pi n nat l nat g (inf-lt l n)
     (paths nat (natminus n l) (succ (natminus n (succ l)))))
   (lam n (nat_rect (lam q (pi l nat g (inf-lt l q) (paths nat (natminus q l) (succ (natminus q (succ l))))))
     (lam l g (fromempty (paths nat (natminus 0 l) (succ (natminus 0 (succ l)))) (nopathsfalsetotrue g)))
     (lam m IH l (nat_rect
       (lam r (pi g (inf-lt r (succ m)) (paths nat (natminus (succ m) r) (succ (natminus (succ m) (succ r))))))
       (lam g (maponpaths nat nat (lam x (succ x)) m (natminus m 0) (pathsinv0 nat (natminus m 0) m (natminusn0 m))))
       (lam j u g (IH j g))
       l))
     n)))
 (defq inf-subfall (pi n nat l nat g (inf-lt l n) (inf-lt (natminus n (succ l)) (natminus n l)))
   (lam n l g
     (transportf nat (lam y (inf-lt (natminus n (succ l)) y))
       (succ (natminus n (succ l))) (natminus n l)
       (pathsinv0 nat (natminus n l) (succ (natminus n (succ l))) (inf-subsucc n l g))
       (inf-lelts (natminus n (succ l)) (natminus n (succ l)) (isreflnatleh (natminus n (succ l)))))))
 ; the counts to come, one length on: the walk's index and the fill's idx both step so
 (defq inf-sumnext (pi cnt (pi l nat nat) n nat l nat idx nat m nat g (inf-lt l n)
     h (inf-le (add idx (inf-sum cnt (natminus n l) l)) m)
       (inf-le (add (add idx (cnt l)) (inf-sum cnt (natminus n (succ l)) (succ l))) m))
   (lam cnt n l idx m g h
     (inf-bstep cnt m (natminus n (succ l)) l idx
       (transportf nat (lam y (inf-le (add idx (inf-sum cnt y l)) m))
         (natminus n l) (succ (natminus n (succ l))) (inf-subsucc n l g) h))))
 (defq inf-sumhead (pi cnt (pi l nat nat) n nat l nat idx nat m nat g (inf-lt l n)
     h (inf-le (add idx (inf-sum cnt (natminus n l) l)) m)
       (inf-le (add idx (cnt l)) m))
   (lam cnt n l idx m g h
     (istransnatleh (add idx (cnt l))
       (add (add idx (cnt l)) (inf-sum cnt (natminus n (succ l)) (succ l))) m
       (inf-leaddr (add idx (cnt l)) (inf-sum cnt (natminus n (succ l)) (succ l)))
       (inf-sumnext cnt n l idx m g h))))
 ; a multiple of p + 1 and j more leaves j, and p + 1 more is a multiple again
 (elq 'inf-modbump
   '(pi p nat x nat e (paths nat (inf-mod (succ p) x) 0) j nat g (inf-le j p)
      (paths nat (inf-mod (succ p) (add j x)) j))
   '(by (intro p x e j) (induction j) (intro g) (exact e) (intro k IH g)
     (rewrite (IH (istransnatleh k (succ k) p (natlehsucc k k (isreflnatleh k)) g))) (rewrite (inf-lelts (succ k) p g)) reflexivity))
 (defq inf-modtop (pi p nat x nat e (paths nat (inf-mod (succ p) x) 0)
     (paths nat (inf-mod (succ p) (add (succ p) x)) 0))
   (lam p x e
     (transportf nat
       (lam r (paths nat (bool_rect (lam b nat) (succ r) 0 (natgtb (succ p) (succ r))) 0))
       p (inf-mod (succ p) (add p x))
       (pathsinv0 nat (inf-mod (succ p) (add p x)) p (inf-modbump p x e p (isreflnatleh p)))
       (transportf bool (lam b (paths nat (bool_rect (lam c nat) (succ p) 0 b) 0))
         false (natgtb (succ p) (succ p))
         (pathsinv0 bool (natgtb (succ p) (succ p)) false (isreflnatleh p))
         (idpath 0)))))
 (defq inf-moddbl (pi x nat (paths nat (inf-mod 2 (add x x)) 0))
   (lam x (nat_rect (lam q (paths nat (inf-mod 2 (add q q)) 0))
     (idpath 0)
     (lam k IH
       (transportf nat (lam y (paths nat (inf-mod 2 (succ y)) 0))
         (succ (add k k)) (add k (succ k))
         (pathsinv0 nat (add k (succ k)) (succ (add k k)) (natplusnsm k k))
         (inf-modtop 1 (add k k) IH)))
     x)))
 ; of any modulus, or the kernel unfolds inf-mod sixteen levels over a stuck term, 2^16 nodes
 (defn inf-times (pi p nat s nat nat)
   (lam p s (nat_rect (lam q nat) 0 (lam k r (add (succ p) r)) s)))
 (defq inf-timeslow (pi p nat s nat (paths nat (inf-mod (succ p) (inf-times p s)) 0))
   (lam p s (nat_rect (lam q (paths nat (inf-mod (succ p) (inf-times p q)) 0))
     (idpath 0)
     (lam k IH (inf-modtop p (inf-times p k) IH))
     s)))
 (defq inf-by16low (pi s nat (paths nat (inf-mod 16 (inf-by16 s)) 0))
   (lam s (inf-timeslow 15 s)))
 (defq inf-by16add (pi a nat b nat (paths nat (inf-by16 (add a b)) (add (inf-by16 a) (inf-by16 b))))
   (lam a b (nat_rect (lam q (paths nat (inf-by16 (add q b)) (add (inf-by16 q) (inf-by16 b))))
     (idpath (inf-by16 b))
     (lam k IH
       (pathscomp0 nat (add 16 (inf-by16 (add k b))) (add 16 (add (inf-by16 k) (inf-by16 b)))
         (add (add 16 (inf-by16 k)) (inf-by16 b))
         (maponpaths nat nat (lam x (add 16 x)) (inf-by16 (add k b)) (add (inf-by16 k) (inf-by16 b)) IH)
         (pathsinv0 nat (add (add 16 (inf-by16 k)) (inf-by16 b)) (add 16 (add (inf-by16 k) (inf-by16 b)))
           (natplusassoc 16 (inf-by16 k) (inf-by16 b)))))
     a)))
 (defq inf-by16pow (pi k nat (paths nat (inf-by16 (inf-pow k)) (inf-pow (add 4 k))))
   (lam k (nat_rect (lam q (paths nat (inf-by16 (inf-pow q)) (inf-pow (add 4 q))))
     (idpath 16)
     (lam j IH
       (pathscomp0 nat (inf-by16 (add (inf-pow j) (inf-pow j)))
         (add (inf-by16 (inf-pow j)) (inf-by16 (inf-pow j)))
         (add (inf-pow (add 4 j)) (inf-pow (add 4 j)))
         (inf-by16add (inf-pow j) (inf-pow j))
         (transportf nat
           (lam y (paths nat (add (inf-by16 (inf-pow j)) (inf-by16 (inf-pow j))) (add y y)))
           (inf-by16 (inf-pow j)) (inf-pow (add 4 j)) IH
           (idpath (add (inf-by16 (inf-pow j)) (inf-by16 (inf-pow j)))))))
     k)))
 ; (s << 4) | l for s of h bits, h at most 16: it fits any int of 31 bits or more
 (defq inf-by16or (pi x nat b nat h nat w nat g (inf-lt x (inf-pow h)) i (inf-lt b 16)
     j (inf-le h 16) k (inf-le 31 w) (inf-lt (add (inf-by16 x) b) (inf-pow w)))
   (lam x b h w g i j k
     (inf-lttrans (add (inf-by16 x) b) (inf-pow (add 4 h)) (inf-pow w)
       (transportf nat (lam y (inf-lt (add (inf-by16 x) b) y))
         (inf-by16 (inf-pow h)) (inf-pow (add 4 h)) (inf-by16pow h)
         (inf-entry x b (inf-pow h) g i))
       (inf-powle (add 4 h) w
         (istransnatleh (add 4 h) 20 w (inf-addl 4 h 16 j) (istransnatleh 20 31 w (idpath false) k))))))
 )

; --- what the generated inf_build owes, test/uuinfvc.l asks for these ---
(test
 ; x << k, and bit b of x, of which only that it is under 2 is asked
 (defn inf-zero (pi k nat nat) (lam k 0))
 (defn inf-dk (pi x nat k nat nat) (lam x k (nat_rect (lam q nat) x (lam j r (add r r)) k)))
 (defn inf-half (pi x nat nat) (lam x (nat_rect (lam q nat) 0 (lam k r (add r (inf-mod 2 k))) x)))
 (defn inf-shr (pi x nat b nat nat) (lam x b (nat_rect (lam q nat) x (lam k r (inf-half r)) b)))
 (defn inf-sb (pi x nat b nat nat) (lam x b (inf-mod 2 (inf-shr x b))))
 (defq inf-add1 (pi x nat (paths nat (add x 1) (succ x)))
   (lam x (nat_rect (lam q (paths nat (add q 1) (succ q))) (idpath 1)
     (lam k IH (maponpaths nat nat (lam z (succ z)) (add k 1) (succ k) IH)) x)))
 (defq inf-refl (pi x nat (inf-le x x))
   (lam x (nat_rect (lam q (inf-le q q)) (idpath false) (lam k IH IH) x)))
 (defq inf-letrans (pi a nat b nat c nat g (inf-le a b) h (inf-le b c) (inf-le a c))
   (lam a b c g h (istransnatleh a b c g h)))
 (defq inf-ltself (pi x nat (inf-lt x (succ x))) (lam x (inf-lelts x x (inf-refl x))))
 (defq inf-lt1 (pi x nat n nat g (inf-lt x n) (inf-le (add x 1) n))
   (lam x n g (inf-letr (succ x) (add x 1) n (pathsinv0 nat (add x 1) (succ x) (inf-add1 x)) (inf-ltsu x n g))))
 (defq inf-lesl (pi a nat b nat g (inf-le (succ a) b) (inf-lt a b))
   (lam a b g (inf-lttrans a (succ a) b (inf-ltself a) g)))
 (defq inf-addcong (pi a nat b nat c nat d nat e (paths nat a b) f (paths nat c d) (paths nat (add a c) (add b d)))
   (lam a b c d e f
     (pathscomp0 nat (add a c) (add b c) (add b d)
       (maponpaths nat nat (lam z (add z c)) a b e)
       (maponpaths nat nat (lam z (add b z)) c d f))))
 (defq inf-ant (pi a nat b nat g (inf-le a b) h (inf-le b a) (paths nat a b))
   (lam a (nat_rect (lam q (pi b nat g (inf-le q b) h (inf-le b q) (paths nat q b)))
     (lam b (nat_rect (lam z (pi g (inf-le 0 z) h (inf-le z 0) (paths nat 0 z)))
       (lam g h (idpath 0))
       (lam m u g h (fromempty (paths nat 0 (succ m)) (nopathstruetofalse h)))
       b))
     (lam k IH b (nat_rect (lam z (pi g (inf-le (succ k) z) h (inf-le z (succ k)) (paths nat (succ k) z)))
       (lam g h (fromempty (paths nat (succ k) 0) (nopathstruetofalse g)))
       (lam m u g h (maponpaths nat nat (lam z (succ z)) k m (IH m g h)))
       b))
     a)))
 (defq inf-le1 (pi k nat g (inf-le 1 k) (inf-lt 0 k))
   (lam k (nat_rect (lam q (pi g (inf-le 1 q) (inf-lt 0 q)))
     (lam g (fromempty (inf-lt 0 0) (nopathstruetofalse g)))
     (lam m u g (idpath true))
     k)))
 ; double what is under p and it stays under double p
 (defq inf-ltdbl (pi p nat g (inf-lt 0 p) (inf-lt p (add p p)))
   (lam p (nat_rect (lam q (pi g (inf-lt 0 q) (inf-lt q (add q q))))
     (lam g g)
     (lam k u g (inf-lttr (add (succ k) 0) (succ k) (add (succ k) (succ k)) (natplusr0 (succ k))
       (inf-ltaddl (succ k) 0 (succ k) (idpath true))))
     p)))
 (defq inf-ltpow (pi x nat (inf-lt x (inf-pow x)))
   (lam x (nat_rect (lam q (inf-lt q (inf-pow q)))
     (idpath true)
     (lam k IH (inf-lelt (succ k) (inf-pow k) (add (inf-pow k) (inf-pow k)) (inf-ltsu k (inf-pow k) IH)
       (inf-ltdbl (inf-pow k) (inf-powpos k))))
     x)))
 (defq inf-powlt (pi a nat b nat g (inf-lt a b) (inf-lt (inf-pow a) (inf-pow b)))
   (lam a b g (inf-lttrans (inf-pow a) (add (inf-pow a) (inf-pow a)) (inf-pow b)
     (inf-ltdbl (inf-pow a) (inf-powpos a)) (inf-powle (succ a) b (inf-ltsu a b g)))))
 (defq inf-small (pi x nat w nat h (inf-le x w) (inf-lt x (inf-pow w)))
   (lam x w h (inf-powfit x x w (inf-ltpow x) h)))
 (defq inf-two2 (pi a nat p nat g (inf-lt a p) (inf-le (add (add a a) 2) (add p p)))
   (lam a p g (inf-letr (add (add a 1) (add a 1)) (add (add a a) 2) (add p p) (inf-two a)
     (inf-dbl (add a 1) p (inf-lt1 a p g)))))
 (defq inf-dblfit (pi a nat p nat g (inf-lt a p) (inf-lt (add a a) (add p p)))
   (lam a p g (inf-lttrans (add a a) (add (add a a) 2) (add p p) (inf-lt2 (add a a)) (inf-two2 a p g))))
 (defq inf-revstep (pi a nat p nat b nat g (inf-lt a p) h (inf-lt b 2) (inf-lt (add (add a a) b) (add p p)))
   (lam a p b g h (inf-wor (add a a) b (add p p) (inf-ltsle b 1 h) (inf-two2 a p g))))
 ; the first of a run of lengths
 (defq inf-o1 (pi f (pi l nat nat) o nat g (inf-lt o 1) (paths nat 0 (inf-sum f o 1)))
   (lam f o (nat_rect (lam q (pi g (inf-lt q 1) (paths nat 0 (inf-sum f q 1))))
     (lam g (idpath 0))
     (lam k u g (fromempty (paths nat 0 (inf-sum f (succ k) 1)) (nopathsfalsetotrue g)))
     o)))
 ; cnt[lens[i]]++ is the count one symbol on
 (defq inf-cntstep (pi L (pi i nat nat) Cn (pi k nat nat) i nat a2 (pi k nat (paths nat (Cn k) (inf-count L k i))) k nat
     (paths nat (inf-upd Cn (L i) (add (Cn (L i)) 1) k) (inf-count L k (succ i))))
   (lam L Cn i a2 k (inf-case (inf-eqb (L i) k)
     (lam b (paths nat (bool_rect (lam z nat) (add (Cn (L i)) 1) (Cn k) b)
                       (add (bool_rect (lam z nat) 1 0 b) (inf-count L k i))))
     (lam e (pathscomp0 nat (add (Cn (L i)) 1) (succ (Cn (L i))) (succ (inf-count L k i)) (inf-add1 (Cn (L i)))
       (maponpaths nat nat (lam z (succ z)) (Cn (L i)) (inf-count L k i)
         (pathscomp0 nat (Cn (L i)) (inf-count L (L i) i) (inf-count L k i) (a2 (L i))
           (maponpaths nat nat (lam z (inf-count L z i)) (L i) k (inf-eqp (L i) k e))))))
     (lam e (a2 k)))))
 ; counts past length 0, once the loop has seen every symbol
 (defq inf-hk (pi Cn (pi k nat nat) L (pi i nat nat) i nat n nat a1 (inf-le i n) ni (inf-le n i)
     a2 (pi k nat (paths nat (Cn k) (inf-count L k i))) k nat g (inf-le 1 k)
     (paths nat (inf-upd Cn 0 0 k) (inf-count L k n)))
   (lam Cn L i n a1 ni a2 k g
     (pathscomp0 nat (inf-upd Cn 0 0 k) (Cn k) (inf-count L k n)
       (maponpaths bool nat (lam b (bool_rect (lam z nat) 0 (Cn k) b)) (inf-eqb 0 k) false (inf-gtne 0 k (inf-le1 k g)))
       (pathscomp0 nat (Cn k) (inf-count L k i) (inf-count L k n) (a2 k)
         (maponpaths nat nat (lam z (inf-count L k z)) i n (inf-ant i n a1 ni))))))
 (defq inf-sumcong (pi f (pi k nat nat) g (pi k nat nat) h (pi k nat p (inf-le 1 k) (paths nat (f k) (g k))) o nat l nat p (inf-le 1 l)
     (paths nat (inf-sum f o l) (inf-sum g o l)))
   (lam f g h o (nat_rect (lam q (pi l nat p (inf-le 1 l) (paths nat (inf-sum f q l) (inf-sum g q l))))
     (lam l p (idpath 0))
     (lam k IH l p (inf-addcong (f l) (g l) (inf-sum f k (succ l)) (inf-sum g k (succ l)) (h l p) (IH (succ l) (idpath false))))
     o)))
 ; ofs[l] + cnt[l] is the sum through l, which the offsets hold
 (defq inf-sumlast (pi C (pi k nat nat) Of (pi k nat nat) l nat b1 (inf-le 1 l)
     b3 (pi o nat g (inf-lt o l) (paths nat (Of (succ o)) (inf-sum C o 1)))
     (paths nat (add (Of l) (C l)) (inf-sum C l 1)))
   (lam C Of l (nat_rect (lam q (pi b1 (inf-le 1 q) b3 (pi o nat g (inf-lt o q) (paths nat (Of (succ o)) (inf-sum C o 1)))
                                  (paths nat (add (Of q) (C q)) (inf-sum C q 1))))
     (lam b1 b3 (fromempty (paths nat (add (Of 0) (C 0)) 0) (nopathstruetofalse b1)))
     (lam m u b1 b3 (pathscomp0 nat (add (Of (succ m)) (C (succ m))) (add (inf-sum C m 1) (C (succ m))) (inf-sum C (succ m) 1)
       (maponpaths nat nat (lam z (add z (C (succ m)))) (Of (succ m)) (inf-sum C m 1) (b3 m (inf-ltself m)))
       (pathsinv0 nat (inf-sum C (succ m) 1) (add (inf-sum C m 1) (C (succ m))) (inf-snoc C m 1))))
     l)))
 (defq inf-ltne (pi o nat l nat g (inf-le o l) e (paths bool (inf-eqb l o) false) (inf-lt o l))
   (lam o (nat_rect (lam q (pi l nat g (inf-le q l) e (paths bool (inf-eqb l q) false) (inf-lt q l)))
     (lam l (nat_rect (lam z (pi g (inf-le 0 z) e (paths bool (inf-eqb z 0) false) (inf-lt 0 z)))
       (lam g e (fromempty (inf-lt 0 0) (nopathstruetofalse e)))
       (lam m u g e (idpath true))
       l))
     (lam k IH l (nat_rect (lam z (pi g (inf-le (succ k) z) e (paths bool (inf-eqb z (succ k)) false) (inf-lt (succ k) z)))
       (lam g e (fromempty (inf-lt (succ k) 0) (nopathstruetofalse g)))
       (lam m u g e (IH m g e))
       l))
     o)))
 ; ofs[l + 1] = ofs[l] + cnt[l], one offset further
 (elq 'inf-ofstep
   '(pi C (pi k nat nat) Of (pi k nat nat) l nat b1 (inf-le 1 l)
      b3 (pi o nat g (inf-lt o l) (paths nat (Of (succ o)) (inf-sum C o 1))) o nat g (inf-lt o (succ l))
      (paths nat (inf-upd Of (add l 1) (add (Of l) (C l)) (succ o)) (inf-sum C o 1)))
   '(by (intro C Of l b1 b3 o g) (case (inf-eqb (add l 1) (succ o)) e)
     (exact (trans (inf-sumlast C Of l b1 b3) (maponpaths nat nat (lam z (inf-sum C z 1)) l o
     (maponpaths nat nat (lam z (nat_rect (lam q nat) 0 (lam k r k) z)) (succ l) (succ o) (trans (sym (inf-add1 l)) (inf-eqp (add l 1) (succ o) e))))))
     (exact (b3 o (inf-ltne o l (inf-ltsle o l g) (trans (sym (maponpaths nat bool (lam z (inf-eqb z (succ o))) (add l 1) (succ l) (inf-add1 l))) e))))))
 (defq inf-eqself (pi x nat (paths bool (inf-eqb x x) true))
   (lam x (nat_rect (lam q (paths bool (inf-eqb q q) true)) (idpath true) (lam k IH IH) x)))
 ; sym[ofs[lens[i]]] is in, the closed form of the offsets carrying inf-symclosed over
 (elq 'inf-ofs
   '(pi L (pi i nat nat) C (pi k nat nat) Of (pi k nat nat) n nat i nat w (inf-lt i n)
      e2 (pi o nat g (inf-lt o 15) (paths nat (Of (succ o)) (add (inf-sum C o 1) (inf-count L (succ o) i))))
      hs (pi o nat (paths nat (inf-sum C o 1) (inf-sum (lam v (inf-count L v n)) o 1)))
      x nat ex (paths nat (L i) x) p (inf-lt 0 x) h (inf-le x 15) (inf-lt (Of x) n))
   '(by (intro L C Of n i w e2 hs x) (induction x) (intro ex p h) (exact (fromempty _ (nopathsfalsetotrue p)))
     (intro o u ex p h)
     (exact (inf-lttr _ (Of (succ o)) n (sym (trans (e2 o (inf-lesl o 15 h)) (cong (lam z (add z (inf-count L (succ o) i))) (hs o))))
     (inf-symclosed L n i o w (transportf nat (lam z (paths bool (inf-eqb z (succ o)) true)) (succ o) (L i) (sym ex) (inf-eqself (succ o))))))))
 ; the fill's step: this length's offset takes the symbol
 (elq 'inf-fillstep
   '(pi Of (pi k nat nat) L (pi i nat nat) i nat z0 nat o nat e (paths nat (Of (succ o)) (add z0 (inf-count L (succ o) i)))
      (paths nat (inf-upd Of (L i) (add (Of (L i)) 1) (succ o)) (add z0 (inf-count L (succ o) (succ i)))))
   '(by (intro Of L i z0 o e) (case (inf-eqb (L i) (succ o)) h)
     (exact (trans (cong (lam z (add z 1)) (trans (cong Of (inf-eqp (L i) (succ o) h)) e))
     (trans (inf-add1 (add z0 (inf-count L (succ o) i))) (sym (natplusnsm z0 (inf-count L (succ o) i))))))
     (exact e)))
 ; a length of 0 counts for none
 (defq inf-fillzero (pi L (pi i nat nat) i nat o nat e (paths nat (L i) 0)
     (paths nat (inf-count L (succ o) (succ i)) (inf-count L (succ o) i)))
   (lam L i o e (maponpaths bool nat (lam b (add (bool_rect (lam z nat) 1 0 b) (inf-count L (succ o) i)))
     (inf-eqb (L i) (succ o)) false
     (maponpaths nat bool (lam z (inf-eqb z (succ o))) (L i) 0 e))))
 (defq inf-uplt (pi f (pi j nat nat) k nat v nat B nat g (pi j nat (inf-lt (f j) B)) h (inf-lt v B)
     j nat (inf-lt (inf-upd f k v j) B))
   (lam f k v B g h j
     (inf-case (inf-eqb k j)
       (lam b (inf-lt (bool_rect (lam z nat) v (f j) b) B))
       (lam e h)
       (lam e (g j)))))
 ; a stride under the table falls: what is left past j + d is under what is left past j
 (defq inf-subpos2 (pi P nat d nat g (inf-lt 0 P) p (inf-lt 0 d) (inf-lt (natminus P d) P))
   (lam P (nat_rect (lam q (pi d nat g (inf-lt 0 q) p (inf-lt 0 d) (inf-lt (natminus q d) q)))
     (lam d g p (fromempty (inf-lt (natminus 0 d) 0) (nopathsfalsetotrue g)))
     (lam m u d (nat_rect (lam z (pi g (inf-lt 0 (succ m)) p (inf-lt 0 z) (inf-lt (natminus (succ m) z) (succ m))))
       (lam g p (fromempty (inf-lt (natminus (succ m) 0) (succ m)) (nopathsfalsetotrue p)))
       (lam e v g p (inf-lelts (natminus m e) m (inf-suble m e)))
       d))
     P)))
 (defq inf-subby (pi j nat P nat d nat g (inf-lt j P) p (inf-lt 0 d) (inf-lt (natminus P (add j d)) (natminus P j)))
   (lam j (nat_rect (lam q (pi P nat d nat g (inf-lt q P) p (inf-lt 0 d) (inf-lt (natminus P (add q d)) (natminus P q))))
     (lam P d g p (inf-lttrans (natminus P d) P (natminus P 0) (inf-subpos2 P d g p)
       (inf-letr P P (natminus P 0) (idpath P) (inf-letl P P (natminus P 0) (pathsinv0 nat (natminus P 0) P (natminusn0 P)) (inf-refl P)))))
     (lam k IH P (nat_rect (lam z (pi d nat g (inf-lt (succ k) z) p (inf-lt 0 d)
                                    (inf-lt (natminus z (add (succ k) d)) (natminus z (succ k)))))
       (lam d g p (fromempty (inf-lt (natminus 0 (add (succ k) d)) (natminus 0 (succ k))) (nopathsfalsetotrue g)))
       (lam m u d g p (IH m d g p))
       P))
     j)))
 ; the code: twice it stays under the index shifted by the length, so it fits through length 15
 (defq inf-ltaddpos (pi x nat y nat p (inf-lt 0 y) (inf-lt x (add x y)))
   (lam x y p (inf-lttr (add x 0) x (add x y) (natplusr0 x) (inf-ltaddl x 0 y p))))
 (defq inf-dkmono (pi a nat b nat k nat g (inf-le a b) (inf-le (inf-dk a k) (inf-dk b k)))
   (lam a b k g (nat_rect (lam q (inf-le (inf-dk a q) (inf-dk b q))) g
     (lam j IH (inf-dbl (inf-dk a j) (inf-dk b j) IH)) k)))
 (defq inf-dkinc (pi x nat k nat (inf-lt (inf-dk x k) (inf-dk (add x 1) k)))
   (lam x k (nat_rect (lam q (inf-lt (inf-dk x q) (inf-dk (add x 1) q)))
     (inf-ltaddpos x 1 (idpath true))
     (lam j IH (inf-dblfit (inf-dk x j) (inf-dk (add x 1) j) IH)) k)))
 (defq inf-code2 (pi c nat x nat l nat h1 (inf-le 1 l) h (inf-le (add c c) (inf-dk x l))
     (inf-le (add (add c 1) (add c 1)) (inf-dk (add x 1) l)))
   (lam c x l (nat_rect (lam q (pi h1 (inf-le 1 q) h (inf-le (add c c) (inf-dk x q))
                                 (inf-le (add (add c 1) (add c 1)) (inf-dk (add x 1) q))))
     (lam h1 h (fromempty (inf-le (add (add c 1) (add c 1)) (add x 1)) (nopathstruetofalse h1)))
     (lam m u h1 h (inf-letr (add (add c c) 2) (add (add c 1) (add c 1)) (inf-dk (add x 1) (succ m))
       (pathsinv0 nat (add (add c 1) (add c 1)) (add (add c c) 2) (inf-two c))
       (inf-letrans (add (add c c) 2) (add (add (inf-dk x m) (inf-dk x m)) 2) (inf-dk (add x 1) (succ m))
         (inf-addr (add c c) (add (inf-dk x m) (inf-dk x m)) 2 h)
         (inf-two2 (inf-dk x m) (inf-dk (add x 1) m) (inf-dkinc x m)))))
     l)))
 ; the walk of the counts through a loop
 (defq inf-subpos (pi c nat i nat g (inf-lt i c) (inf-lt 0 (natminus c i)))
   (lam c i g (transportf nat (lam z (inf-lt 0 z)) (succ (natminus c (succ i))) (natminus c i)
     (pathsinv0 nat (natminus c i) (succ (natminus c (succ i))) (inf-subsucc c i g)) (idpath true))))
 (defq inf-idxin (pi idx nat c nat i nat r nat n nat g (inf-lt i c) h (inf-le (add (add idx (natminus c i)) r) n) (inf-lt idx n))
   (lam idx c i r n g h (inf-lttrans idx (add idx (natminus c i)) n (inf-ltaddpos idx (natminus c i) (inf-subpos c i g))
     (inf-letrans (add idx (natminus c i)) (add (add idx (natminus c i)) r) n (inf-leaddr (add idx (natminus c i)) r) h))))
 (defq inf-idxstep (pi idx nat c nat i nat r nat n nat g (inf-lt i c) h (inf-le (add (add idx (natminus c i)) r) n)
     (inf-le (add (add (add idx 1) (natminus c (succ i))) r) n))
   (lam idx c i r n g h (inf-letr (add (add idx (natminus c i)) r) (add (add (add idx 1) (natminus c (succ i))) r) n
     (maponpaths nat nat (lam z (add z r)) (add idx (natminus c i)) (add (add idx 1) (natminus c (succ i)))
       (pathscomp0 nat (add idx (natminus c i)) (add idx (succ (natminus c (succ i)))) (add (add idx 1) (natminus c (succ i)))
         (maponpaths nat nat (lam z (add idx z)) (natminus c i) (succ (natminus c (succ i))) (inf-subsucc c i g))
         (pathscomp0 nat (add idx (succ (natminus c (succ i)))) (add (succ idx) (natminus c (succ i))) (add (add idx 1) (natminus c (succ i)))
           (natplusnsm idx (natminus c (succ i)))
           (maponpaths nat nat (lam z (add z (natminus c (succ i)))) (succ idx) (add idx 1) (pathsinv0 nat (add idx 1) (succ idx) (inf-add1 idx))))))
     h)))
 (defq inf-idxout (pi idx nat y nat r nat n nat h (inf-le (add (add idx y) r) n) (inf-le (add idx r) n))
   (lam idx y r n h (inf-letrans (add idx r) (add (add idx y) r) n (inf-addr idx (add idx y) r (inf-leaddr idx y)) h)))
 (defq inf-idxenter (pi C (pi k nat nat) l nat idx nat m nat g (inf-lt l 16)
     h (inf-le (add idx (inf-sum C (natminus 16 l) l)) m)
     (inf-le (add (add idx (natminus (C l) 0)) (inf-sum C (natminus 16 (succ l)) (succ l))) m))
   (lam C l idx m g h (inf-letr (add (add idx (C l)) (inf-sum C (natminus 16 (succ l)) (succ l)))
       (add (add idx (natminus (C l) 0)) (inf-sum C (natminus 16 (succ l)) (succ l))) m
     (maponpaths nat nat (lam z (add (add idx z) (inf-sum C (natminus 16 (succ l)) (succ l)))) (C l) (natminus (C l) 0)
       (pathsinv0 nat (natminus (C l) 0) (C l) (natminusn0 (C l))))
     (inf-sumnext C 16 l idx m g h))))
 (defq inf-leby16 (pi q nat (inf-le q (inf-by16 q)))
   (lam q (nat_rect (lam z (inf-le z (inf-by16 z)))
     (idpath false)
     (lam k IH (inf-letrans k (inf-by16 k) (add 15 (inf-by16 k)) IH (inf-leaddl (inf-by16 k) 15)))
     q))))

; --- what the generated bit reader owes ---
(test
 (defq inf-wlit (pi x nat w nat gw (inf-le 32 w) g (inf-le x 63) (inf-lt x (inf-pow w)))
   (lam x w gw g (inf-lelt x 63 (inf-pow w) g
     (inf-lttrans 63 128 (inf-pow w) (idpath true) (inf-powle 7 w (inf-letrans 7 32 w (idpath false) gw))))))
 (defq inf-modpos (pi p nat x nat g (inf-lt 0 p) (inf-lt (inf-mod p x) p))
   (lam p x (nat_rect (lam q (pi g (inf-lt 0 q) (inf-lt (inf-mod q x) q)))
     (lam g (fromempty (inf-lt (inf-mod 0 x) 0) (nopathsfalsetotrue g)))
     (lam j IH g (inf-modlt j x))
     p)))
 (defq inf-masklt (pi x nat k nat (inf-lt (inf-mod (inf-pow k) x) (inf-pow k)))
   (lam x k (inf-modpos (inf-pow k) x (inf-powpos k))))
 (defq inf-fill1b (pi carry nat ip nat cons nat bc nat i (inf-bits-inv carry ip cons bc)
     (inf-bits-inv carry (add ip 1) cons (add bc 8)))
   (lam carry ip cons bc i
     (pathscomp0 nat (add carry (inf-by8 (add ip 1))) (add carry (add (inf-by8 ip) 8)) (add cons (add bc 8))
       (maponpaths nat nat (lam z (add carry z)) (inf-by8 (add ip 1)) (add (inf-by8 ip) 8) (inf-by8add ip 1))
       (pathscomp0 nat (add carry (add (inf-by8 ip) 8)) (add (add cons bc) 8) (add cons (add bc 8))
         (inf-carry carry (inf-by8 ip) 8 (add cons bc) i)
         (natplusassoc cons bc 8)))))
 (defq inf-subfall1 (pi n nat l nat g (inf-lt l n) (inf-lt (natminus n (add l 1)) (natminus n l)))
   (lam n l g
     (inf-lttr (natminus n (succ l)) (natminus n (add l 1)) (natminus n l)
       (maponpaths nat nat (lam z (natminus n z)) (succ l) (add l 1) (pathsinv0 nat (add l 1) (succ l) (inf-add1 l)))
       (inf-subfall n l g))))
 (defq inf-nfit (pi a nat k nat n nat w nat g (inf-le a n) h (inf-le k 8) f (inf-lt (add n 8) (inf-pow w))
     (inf-lt (add a k) (inf-pow w)))
   (lam a k n w g h f (inf-lelt (add a k) (add n 8) (inf-pow w) (inf-add2 a n k 8 g h) f)))
 (defq inf-roomle (pi a nat c nat l nat g (inf-le l (natminus c a)) h (inf-le a c) (inf-le (add a l) c))
   (lam a c l g h (inf-letl (add a l) (add a (natminus c a)) c (inf-addsub a c h) (inf-addl a l (natminus c a) g))))
 ; dropping to a byte: what stays is whole bytes, so its >> 3 reads back exactly
 (defq inf-modle8 (pi x nat (inf-le (inf-mod 8 x) x))
   (lam x (inf-letl (inf-mod 8 x) (add (inf-by8 (inf-div8 x)) (inf-mod 8 x)) x (inf-divmod x)
     (inf-leaddl (inf-mod 8 x) (inf-by8 (inf-div8 x))))))
 (defq inf-by8low (pi q nat (paths nat (inf-mod 8 (inf-by8 q)) 0)) (lam q (inf-timeslow 7 q)))
 (defq inf-bytes (pi x nat (paths nat (natminus x (inf-mod 8 x)) (inf-by8 (inf-div8 x))))
   (lam x (pathscomp0 nat (natminus x (inf-mod 8 x))
       (natminus (add (inf-mod 8 x) (inf-by8 (inf-div8 x))) (inf-mod 8 x)) (inf-by8 (inf-div8 x))
     (maponpaths nat nat (lam z (natminus z (inf-mod 8 x))) x (add (inf-mod 8 x) (inf-by8 (inf-div8 x)))
       (pathscomp0 nat x (add (inf-by8 (inf-div8 x)) (inf-mod 8 x)) (add (inf-mod 8 x) (inf-by8 (inf-div8 x)))
         (pathsinv0 nat (add (inf-by8 (inf-div8 x)) (inf-mod 8 x)) x (inf-divmod x))
         (natpluscomm (inf-by8 (inf-div8 x)) (inf-mod 8 x))))
     (inf-cancel (inf-mod 8 x) (inf-by8 (inf-div8 x))))))
 (defq inf-whole8 (pi x nat e (paths nat (inf-mod 8 x) 0) (paths nat (inf-by8 (inf-div8 x)) x))
   (lam x e (pathscomp0 nat (inf-by8 (inf-div8 x)) (add (inf-by8 (inf-div8 x)) 0) x
     (pathsinv0 nat (add (inf-by8 (inf-div8 x)) 0) (inf-by8 (inf-div8 x)) (natplusr0 (inf-by8 (inf-div8 x))))
     (pathscomp0 nat (add (inf-by8 (inf-div8 x)) 0) (add (inf-by8 (inf-div8 x)) (inf-mod 8 x)) x
       (maponpaths nat nat (lam z (add (inf-by8 (inf-div8 x)) z)) 0 (inf-mod 8 x) (pathsinv0 nat (inf-mod 8 x) 0 e))
       (inf-divmod x)))))
 (defq inf-dropwhole (pi x nat (paths nat (inf-by8 (inf-div8 (natminus x (inf-mod 8 x)))) (natminus x (inf-mod 8 x))))
   (lam x (inf-whole8 (natminus x (inf-mod 8 x))
     (pathscomp0 nat (inf-mod 8 (natminus x (inf-mod 8 x))) (inf-mod 8 (inf-by8 (inf-div8 x))) 0
       (maponpaths nat nat (inf-mod 8) (natminus x (inf-mod 8 x)) (inf-by8 (inf-div8 x)) (inf-bytes x))
       (inf-by8low (inf-div8 x))))))
 (defq inf-dropinv (pi ip nat cons nat bc nat i (inf-bits-inv 0 ip cons bc)
     (inf-bits-inv 0 ip (add cons (inf-mod 8 bc)) (inf-by8 (inf-div8 (natminus bc (inf-mod 8 bc))))))
   (lam ip cons bc i
     (pathscomp0 nat (inf-by8 ip) (add (add cons (inf-mod 8 bc)) (natminus bc (inf-mod 8 bc)))
       (add (add cons (inf-mod 8 bc)) (inf-by8 (inf-div8 (natminus bc (inf-mod 8 bc)))))
       (inf-take 0 ip cons bc (inf-mod 8 bc) (inf-modle8 bc) i)
       (maponpaths nat nat (lam z (add (add cons (inf-mod 8 bc)) z))
         (natminus bc (inf-mod 8 bc)) (inf-by8 (inf-div8 (natminus bc (inf-mod 8 bc))))
         (pathsinv0 nat (inf-by8 (inf-div8 (natminus bc (inf-mod 8 bc)))) (natminus bc (inf-mod 8 bc))
           (inf-dropwhole bc))))))
 ; pos = ip - q reads no bit consumed: byte pos, in bits, is what was consumed
 (elq 'inf-posb
   '(pi ip nat cons nat q nat i (inf-bits-inv 0 ip cons (inf-by8 q))
      (paths nat (inf-by8 (natminus ip q)) cons))
   '(by (intro ip cons q i)
     (exact (trans (sym (inf-cancel (inf-by8 q) (inf-by8 (natminus ip q))))
     (trans (cong (lam z (natminus z (inf-by8 q))) (trans (sym (inf-by8add q (natminus ip q)))
     (trans (cong inf-by8 (inf-addsub q ip (inf-pos ip cons q i))) (trans i (natpluscomm cons (inf-by8 q))))))
     (inf-cancel (inf-by8 q) cons))))))
 ; a stored block ends past pos, and consumption grows
 (defq inf-storedc (pi ip nat cons nat m nat q nat k nat l nat i (inf-bits-inv 0 ip (add cons m) (inf-by8 q))
     (inf-le cons (inf-by8 (add (add (natminus ip q) k) l))))
   (lam ip cons m q k l i
     (inf-letrans cons (add cons m) (inf-by8 (add (add (natminus ip q) k) l))
       (inf-leaddr cons m)
       (inf-letr (inf-by8 (natminus ip q)) (add cons m) (inf-by8 (add (add (natminus ip q) k) l))
         (inf-posb ip (add cons m) q i)
         (inf-by8mono (natminus ip q) (add (add (natminus ip q) k) l)
           (inf-letrans (natminus ip q) (add (natminus ip q) k) (add (add (natminus ip q) k) l)
             (inf-leaddr (natminus ip q) k) (inf-leaddr (add (natminus ip q) k) l)))))))
 ; min (d - op) l, as the copy takes it
 (defq inf-htt (pi d nat op nat l nat g (inf-lt (natminus d op) l) (paths nat (natminus d op) (inf-h d op l)))
   (lam d op l g (inf-case (natgtb l (natminus d op))
     (lam b (pi e (paths bool b true) (paths nat (natminus d op) (bool_rect (lam c nat) (natminus d op) l b))))
     (lam e h (idpath (natminus d op)))
     (lam e h (fromempty (paths nat (natminus d op) l) (nopathsfalsetotrue h)))
     g)))
 (defq inf-hff (pi d nat op nat l nat g (inf-le l (natminus d op)) (paths nat l (inf-h d op l)))
   (lam d op l g (inf-case (natgtb l (natminus d op))
     (lam b (pi e (paths bool b false) (paths nat l (bool_rect (lam c nat) (natminus d op) l b))))
     (lam e h (fromempty (paths nat l (natminus d op)) (nopathstruetofalse h)))
     (lam e h (idpath l))
     g)))
 ; a built code's counts: each is at most the symbols, the zero's the build sets
 (defq inf-cphi (pi C (pi k nat nat) L (pi i nat nat) n nat u nat
     hk (pi k nat g (inf-le 1 k) (paths nat (C k) (inf-count L k n)))
     h0 (inf-lt (C 0) u) gm (inf-lt n u) i nat (inf-lt (C i) u))
   (lam C L n u hk h0 gm i
     (nat_rect (lam q (inf-lt (C q) u))
       h0
       (lam j IH (inf-lelt (C (succ j)) n u
         (inf-letr (inf-count L (succ j) n) (C (succ j)) n
           (pathsinv0 nat (C (succ j)) (inf-count L (succ j) n) (hk (succ j) (idpath false)))
           (inf-cntle L (succ j) n))
         gm))
       i)))
 (defq inf-wfit288 (pi w nat gw (inf-le 32 w) (inf-lt 288 (inf-pow w)))
   (lam w gw (inf-lttrans 288 512 (inf-pow w) (idpath true) (inf-powle 9 w (inf-letrans 9 32 w (idpath false) gw)))))
 (defq inf-wnine (pi w nat gw (inf-le 32 w) (inf-lt 512 (inf-pow w)))
   (lam w gw (inf-lttrans 512 1024 (inf-pow w) (idpath true) (inf-powle 10 w (inf-letrans 10 32 w (idpath false) gw)))))
 (defq inf-pos3 (pi x nat y nat p (inf-lt 0 y) (inf-lt 0 (add x y)))
   (lam x y p (inf-lelt 0 x (add x y) (idpath false) (inf-ltaddpos x y p))))
 (defn inf-shift (pi f (pi k nat nat) a nat k nat nat) (lam f a k (f (add a k))))
 (defq inf-bitsub (pi a nat b nat c nat g (inf-le (add a b) c) (inf-le b (natminus c a)))
   (lam a b c g (inf-letr (natminus (add a b) a) b (natminus c a) (inf-cancel a b) (inf-submono (add a b) c a g))))
 ; the pair's bits, each out of what the last left
 (defq inf-fastb1 (pi a nat b nat bc nat ga (inf-le a 15) gb (inf-le b 5) g (inf-le 48 bc) (inf-le b (natminus bc a)))
   (lam a b bc ga gb g
     (inf-bitsub a b bc (inf-letrans (add a b) 48 bc (inf-letrans (add a b) 20 48 (inf-add2 a 15 b 5 ga gb) (idpath false)) g))))
 (defq inf-fastb2 (pi a nat b nat c nat bc nat ga (inf-le a 15) gb (inf-le b 5) gc (inf-le c 15) g (inf-le 48 bc)
     (inf-le c (natminus (natminus bc a) b)))
   (lam a b c bc ga gb gc g
     (inf-bitsub b c (natminus bc a) (inf-bitsub a (add b c) bc
       (inf-letrans (add a (add b c)) 48 bc (inf-letrans (add a (add b c)) 35 48 (inf-add2 a 15 (add b c) 20 ga (inf-add2 b 5 c 15 gb gc)) (idpath false)) g)))))
 (defq inf-fastb3 (pi a nat b nat c nat d nat bc nat ga (inf-le a 15) gb (inf-le b 5) gc (inf-le c 15) gd (inf-le d 13) g (inf-le 48 bc)
     (inf-le d (natminus (natminus (natminus bc a) b) c)))
   (lam a b c d bc ga gb gc gd g
     (inf-bitsub c d (natminus (natminus bc a) b) (inf-bitsub b (add c d) (natminus bc a) (inf-bitsub a (add b (add c d)) bc
       (inf-fastbits a b c d bc ga gb gc gd g))))))
 ; a table's base and its extra bits stay under what base + 2^bits does
 (defq inf-baseadd (pi a nat x nat m nat T nat g (inf-le (add a (inf-pow x)) T) (inf-lt (add a (inf-mod (inf-pow x) m)) T))
   (lam a x m T g (inf-lttrans (add a (inf-mod (inf-pow x) m)) (add a (inf-pow x)) T (inf-ltaddl a (inf-mod (inf-pow x) m) (inf-pow x) (inf-masklt m x)) g)))
 (defq inf-step8 (pi k nat l nat g (inf-lt k l) (inf-le (add k 8) (add l 7)))
   (lam k l g (inf-letr (add (add k 1) 7) (add k 8) (add l 7) (natplusassoc k 1 7) (inf-addr (add k 1) l 7 (inf-lt1 k l g)))))
 (defq inf-basele (pi a nat x nat m nat T nat h (inf-lt m (inf-pow x)) g (inf-le (add a (inf-pow x)) T) (inf-lt (add a m) T))
   (lam a x m T h g (inf-lttrans (add a m) (add a (inf-pow x)) T (inf-ltaddl a m (inf-pow x) h) g)))
 ; less taken leaves more
 (defq inf-subanti (pi a nat b nat c nat g (inf-le a b) (inf-le (natminus c b) (natminus c a)))
   (lam a (nat_rect (lam q (pi b nat c nat g (inf-le q b) (inf-le (natminus c b) (natminus c q))))
     (lam b c g (inf-letl (natminus c b) c (natminus c 0) (pathsinv0 nat (natminus c 0) c (natminusn0 c)) (inf-suble c b)))
     (lam k IH b (nat_rect (lam z (pi c nat g (inf-le (succ k) z) (inf-le (natminus c z) (natminus c (succ k)))))
       (lam c g (fromempty (inf-le (natminus c 0) (natminus c (succ k))) (nopathstruetofalse g)))
       (lam m u c (nat_rect (lam y (pi g (inf-le (succ k) (succ m)) (inf-le (natminus y (succ m)) (natminus y (succ k)))))
         (lam g (idpath false))
         (lam y v g (IH m y g))
         c))
       b))
     a)))
 (defq inf-subfrom (pi a nat b nat c nat d nat h (inf-le a b) g (inf-lt b c) p (inf-lt 0 d)
     (inf-lt (natminus c (add b d)) (natminus c a)))
   (lam a b c d h g p (inf-lttrans (natminus c (add b d)) (natminus c b) (natminus c a) (inf-subby b c d g p) (inf-subanti a b c h))))
 ; what is consumed stays within the input, so taking more always lowers what is left
 (defq inf-substrict (pi a nat b nat c nat h (inf-lt a b) g (inf-le b c) (inf-lt (natminus c b) (natminus c a)))
   (lam a b c h g (inf-lelt (natminus c b) (natminus c (succ a)) (natminus c a)
     (inf-subanti (succ a) b c (inf-ltsu a b h)) (inf-subfall c a (inf-lttrans a b c h g)))))
 (defq inf-consfall (pi carry nat ip nat c nat bc nat n nat a nat i (inf-bits-inv carry ip c bc) g (inf-le ip n) h (inf-lt a c)
     (inf-lt (natminus (add carry (inf-by8 n)) c) (natminus (add carry (inf-by8 n)) a)))
   (lam carry ip c bc n a i g h (inf-substrict a c (add carry (inf-by8 n)) h
     (inf-letrans c (add c bc) (add carry (inf-by8 n)) (inf-leaddr c bc)
       (inf-letr (add carry (inf-by8 ip)) (add c bc) (add carry (inf-by8 n)) i (inf-addl carry (inf-by8 ip) (inf-by8 n) (inf-by8mono ip n g)))))))
 ; a stored run skips the buffer: k bytes read, 8k bits consumed
 (defq inf-advb (pi carry nat ip nat cons nat bc nat k nat i (inf-bits-inv carry ip cons bc)
     (inf-bits-inv carry (add ip k) (add cons (inf-by8 k)) bc))
   (lam carry ip cons bc k i
     (pathscomp0 nat (add carry (inf-by8 (add ip k))) (add carry (add (inf-by8 ip) (inf-by8 k))) (add (add cons (inf-by8 k)) bc)
       (maponpaths nat nat (lam z (add carry z)) (inf-by8 (add ip k)) (add (inf-by8 ip) (inf-by8 k)) (inf-by8add ip k))
       (pathscomp0 nat (add carry (add (inf-by8 ip) (inf-by8 k))) (add (add cons bc) (inf-by8 k)) (add (add cons (inf-by8 k)) bc)
         (inf-carry carry (inf-by8 ip) (inf-by8 k) (add cons bc) i)
         (inf-swap3 cons bc (inf-by8 k))))))
 (defq inf-dec1 (pi n nat g (inf-lt 0 n) (inf-lt (natminus n 1) n))
   (lam n g (transportf nat (lam x (inf-lt (natminus n 1) x)) (natminus n 0) n (natminusn0 n) (inf-subfall n 0 g))))
 ; a table's fact, over its whole domain: none of them answers true, which the kernel can run
 (defn inf-anyb (pi P (pi k nat bool) n nat bool)
   (lam P n (nat_rect (lam q bool) false (lam k r (bool_rect (lam b bool) true r (P k))) n)))
 (defq inf-orl (pi a bool r bool e (paths bool (bool_rect (lam b bool) true r a) false) (paths bool a false))
   (lam a (bool_rect (lam x (pi r bool e (paths bool (bool_rect (lam b bool) true r x) false) (paths bool x false)))
     (lam r e (fromempty (paths bool true false) (nopathstruetofalse e)))
     (lam r e (idpath false))
     a)))
 (defq inf-orr (pi a bool r bool e (paths bool (bool_rect (lam b bool) true r a) false) (paths bool r false))
   (lam a (bool_rect (lam x (pi r bool e (paths bool (bool_rect (lam b bool) true r x) false) (paths bool r false)))
     (lam r e (fromempty (paths bool r false) (nopathstruetofalse e)))
     (lam r e e)
     a)))
 (defq inf-anyno (pi P (pi k nat bool) n nat e (paths bool (inf-anyb P n) false) k nat g (inf-lt k n) (paths bool (P k) false))
   (lam P n (nat_rect (lam q (pi e (paths bool (inf-anyb P q) false) k nat g (inf-lt k q) (paths bool (P k) false)))
     (lam e k g (fromempty (paths bool (P k) false) (nopathsfalsetotrue g)))
     (lam m IH e k g
       (inf-case (inf-eqb m k) (lam x (paths bool (P k) false))
         (lam e1 (transportf nat (lam x (paths bool (P x) false)) m k (inf-eqp m k e1) (inf-orl (P m) (inf-anyb P m) e)))
         (lam e1 (IH (inf-orr (P m) (inf-anyb P m) e) k (inf-ltne k m (inf-ltsle k m g) e1)))))
     n)))
 ; one entry of a table, zero off it
 (defn inf-tv (pi i nat v nat k nat nat) (lam i v k (bool_rect (lam b nat) v 0 (inf-eqb i k))))
 ; the code's scale: a symbol times 16 fits its table entry, and doubling through length 15 fits w
 (defq inf-dkpow (pi a nat k nat (paths nat (inf-dk (inf-pow a) k) (inf-pow (add k a))))
   (lam a k (nat_rect (lam q (paths nat (inf-dk (inf-pow a) q) (inf-pow (add q a))))
     (idpath (inf-pow a))
     (lam j IH (maponpaths nat nat (lam z (add z z)) (inf-dk (inf-pow a) j) (inf-pow (add j a)) IH))
     k)))
 (defq inf-topk (pi w nat gw (inf-le 32 w) k nat g (inf-le k 15) (inf-lt (inf-dk (inf-pow 12) k) (inf-pow w)))
   (lam w gw k g
     (inf-lttr (inf-pow (add k 12)) (inf-dk (inf-pow 12) k) (inf-pow w)
       (pathsinv0 nat (inf-dk (inf-pow 12) k) (inf-pow (add k 12)) (inf-dkpow 12 k))
       (inf-lttrans (inf-pow (add k 12)) (add (inf-pow (add k 12)) (inf-pow (add k 12))) (inf-pow w)
         (inf-ltaddpos (inf-pow (add k 12)) (inf-pow (add k 12)) (inf-powpos (add k 12)))
         (inf-powle (succ (add k 12)) w
           (inf-ltsu (add k 12) w (inf-lelt (add k 12) 27 w (inf-addr k 15 12 g) (inf-lttrans 27 32 w (idpath true) gw))))))))
 ; what a feed's bounds fit: powers under a word, and what two of them sum to
 (defq inf-wpow (pi w nat k nat gw (inf-le 32 w) g (inf-lt k 32) (inf-lt (inf-pow k) (inf-pow w)))
   (lam w k gw g (inf-powlt k w (inf-lttrans k 32 w g gw))))
 (defq inf-powdbl (pi k nat a nat b nat g (inf-le a (inf-pow k)) h (inf-le b (inf-pow k)) (inf-le (add a b) (inf-pow (succ k))))
   (lam k a b g h (inf-add2 a (inf-pow k) b (inf-pow k) g h)))
 (defq inf-fitlim (pi w nat l nat a nat b nat gw (inf-le 32 w) m (inf-lt l 31) g (inf-le a (inf-pow l)) h (inf-le b (inf-pow l)) (inf-lt (add a b) (inf-pow w)))
   (lam w l a b gw m g h (inf-lelt (add a b) (inf-pow (succ l)) (inf-pow w) (inf-powdbl l a b g h)
     (inf-wpow w (succ l) gw (inf-lelts (succ l) 31 (inf-ltsu l 31 m))))))
 ; a feed's first guess, four times its input and a little: stated for any k, so no power is ever computed
 (defq inf-four (pi k nat l nat a nat g (inf-le a (inf-pow k)) h (inf-le (succ (succ (succ k))) l)
                  (inf-le (add (add a a) (add a a)) (inf-pow l)))
   (lam k l a g h (inf-letrans (add (add a a) (add a a)) (inf-pow (succ (succ k))) (inf-pow l)
     (inf-powdbl (succ k) (add a a) (add a a) (inf-powdbl k a a g g) (inf-powdbl k a a g g))
     (inf-powle (succ (succ k)) l (inf-letrans (succ (succ k)) (succ (succ (succ k))) l (natlehsucc (succ (succ k)) (succ (succ k)) (inf-refl (succ (succ k)))) h)))))
 (defq inf-fourp (pi k nat l nat a nat p nat g (inf-le a (inf-pow k)) i (inf-le p (inf-pow k)) h (inf-le (succ (succ (succ k))) l)
                   (inf-le (add (add (add a a) (add a a)) p) (inf-pow l)))
   (lam k l a p g i h (inf-letrans (add (add (add a a) (add a a)) p) (inf-pow (succ (succ (succ k)))) (inf-pow l)
     (inf-powdbl (succ (succ k)) (add (add a a) (add a a)) p
       (inf-powdbl (succ k) (add a a) (add a a) (inf-powdbl k a a g g) (inf-powdbl k a a g g))
       (inf-letrans p (inf-pow k) (inf-pow (succ (succ k))) i (inf-powle k (succ (succ k)) (natlehsucc k (succ k) (natlehsucc k k (inf-refl k))))))
     (inf-powle (succ (succ (succ k))) l h))))
 (defq inf-subfit (pi a nat b nat g (inf-le b a) (inf-le (add (natminus a b) b) a))
   (lam a b g (inf-letl (add (natminus a b) b) (add b (natminus a b)) a (inf-addsub b a g)
     (inf-letr (add b (natminus a b)) (add (natminus a b) b) (add b (natminus a b)) (natpluscomm b (natminus a b)) (inf-refl (add b (natminus a b)))))))
 (defq inf-subdown (pi P nat a nat b nat g (inf-lt a b) h (inf-le b P) (inf-lt (natminus P b) (natminus P a)))
   (lam P a b g h (inf-lttr (natminus P (add a (natminus b a))) (natminus P b) (natminus P a)
     (maponpaths nat nat (lam q (natminus P q)) (add a (natminus b a)) b (inf-addsub a b (inf-ltle a b g)))
     (inf-subby a P (natminus b a) (inf-lttrans a b P g h) (inf-subpos b a g)))))
 (defq inf-topq (inf-le (inf-by16 (inf-pow 12)) (inf-pow 16))
   (inf-letr (inf-pow (add 4 12)) (inf-by16 (inf-pow 12)) (inf-pow 16)
     (pathsinv0 nat (inf-by16 (inf-pow 12)) (inf-pow (add 4 12)) (inf-by16pow 12))
     (inf-refl (inf-pow 16)))))

; --- a byte's value: what inf_copy writes, for any bytes ---
(test
 (defn inf-blk (pi f (pi j nat nat) i nat g (pi j nat nat) s nat n nat x nat nat)
   (lam f i g s n x
     (bool_rect (lam b nat) (f x)
       (bool_rect (lam b nat) (g (add s (natminus x i))) (f x) (natgtb (add i n) x))
       (natgtb i x))))
 (defq inf-blklo (pi f (pi j nat nat) i nat g (pi j nat nat) s nat n nat x nat h (inf-lt x i)
     (paths nat (inf-blk f i g s n x) (f x)))
   (lam f i g s n x h
     (maponpaths bool nat (lam b (bool_rect (lam c nat) (f x)
         (bool_rect (lam c nat) (g (add s (natminus x i))) (f x) (natgtb (add i n) x)) b))
       (natgtb i x) true h)))
 (defq inf-blkin (pi f (pi j nat nat) i nat g (pi j nat nat) s nat n nat x nat a (inf-le i x) h (inf-lt x (add i n))
     (paths nat (inf-blk f i g s n x) (g (add s (natminus x i)))))
   (lam f i g s n x a h
     (pathscomp0 nat (inf-blk f i g s n x)
       (bool_rect (lam c nat) (g (add s (natminus x i))) (f x) (natgtb (add i n) x))
       (g (add s (natminus x i)))
       (maponpaths bool nat (lam b (bool_rect (lam c nat) (f x)
           (bool_rect (lam c nat) (g (add s (natminus x i))) (f x) (natgtb (add i n) x)) b))
         (natgtb i x) false a)
       (maponpaths bool nat (lam b (bool_rect (lam c nat) (g (add s (natminus x i))) (f x) b))
         (natgtb (add i n) x) true h))))
 (defq inf-blkhi (pi f (pi j nat nat) i nat g (pi j nat nat) s nat n nat x nat h (inf-le (add i n) x)
     (paths nat (inf-blk f i g s n x) (f x)))
   (lam f i g s n x h
     (pathscomp0 nat (inf-blk f i g s n x)
       (bool_rect (lam c nat) (g (add s (natminus x i))) (f x) (natgtb (add i n) x))
       (f x)
       (maponpaths bool nat (lam b (bool_rect (lam c nat) (f x)
           (bool_rect (lam c nat) (g (add s (natminus x i))) (f x) (natgtb (add i n) x)) b))
         (natgtb i x) false (inf-letrans i (add i n) x (inf-leaddr i n) h))
       (maponpaths bool nat (lam b (bool_rect (lam c nat) (g (add s (natminus x i))) (f x) b))
         (natgtb (add i n) x) false h))))
 ; the order's two sides
 (defq inf-ltcan (pi c nat a nat b nat h (inf-lt (add c a) (add c b)) (inf-lt a b))
   (lam c (nat_rect (lam q (pi a nat b nat h (inf-lt (add q a) (add q b)) (inf-lt a b)))
     (lam a b h h)
     (lam k IH a b h (IH a b h))
     c)))
 (defq inf-addcan (pi c nat a nat b nat e (paths nat (add c a) (add c b)) (paths nat a b))
   (lam c (nat_rect (lam q (pi a nat b nat e (paths nat (add q a) (add q b)) (paths nat a b)))
     (lam a b e e)
     (lam k IH a b e (IH a b (maponpaths nat nat (lam z (nat_rect (lam y nat) 0 (lam p u p) z))
       (succ (add k a)) (succ (add k b)) e)))
     c)))
 (defq inf-ltcong (pi a nat b nat c nat d nat e (paths nat a b) f (paths nat c d) h (inf-lt a c) (inf-lt b d))
   (lam a b c d e f h
     (transportf nat (lam z (inf-lt b z)) c d f
       (transportf nat (lam z (inf-lt z c)) a b e h))))
 (defq inf-subadd (pi a nat b nat (paths nat (natminus (add a b) a) b))
   (lam a b (inf-addcan a (natminus (add a b) a) b (inf-addsub a (add a b) (inf-leaddr a b)))))
 ; (a - c) + (b - a) = b - c
 (defq inf-subsum (pi a nat b nat c nat g (inf-le c a) h (inf-le a b)
     (paths nat (add (natminus a c) (natminus b a)) (natminus b c)))
   (lam a b c g h
     (inf-addcan c (add (natminus a c) (natminus b a)) (natminus b c)
       (pathscomp0 nat (add c (add (natminus a c) (natminus b a))) (add (add c (natminus a c)) (natminus b a)) (add c (natminus b c))
         (pathsinv0 nat (add (add c (natminus a c)) (natminus b a)) (add c (add (natminus a c) (natminus b a))) (natplusassoc c (natminus a c) (natminus b a)))
         (pathscomp0 nat (add (add c (natminus a c)) (natminus b a)) b (add c (natminus b c))
           (pathscomp0 nat (add (add c (natminus a c)) (natminus b a)) (add a (natminus b a)) b
             (maponpaths nat nat (lam z (add z (natminus b a))) (add c (natminus a c)) a (inf-addsub c a g))
             (inf-addsub a b h))
           (pathsinv0 nat (add c (natminus b c)) b (inf-addsub c b (inf-letrans c a b g h))))))))
 ; x - d < y when x < y + d
 (defq inf-subltr (pi x nat y nat d nat g (inf-le d x) h (inf-lt x (add y d)) (inf-lt (natminus x d) y))
   (lam x y d g h
     (inf-ltcan d (natminus x d) y
       (inf-ltcong x (add d (natminus x d)) (add y d) (add d y)
         (pathsinv0 nat (add d (natminus x d)) x (inf-addsub d x g))
         (natpluscomm y d) h))))
 (defq inf-ltnle (pi P UU a nat b nat h (inf-lt a b) g (inf-le b a) P)
   (lam P a b h g (fromempty P (nopathstruetofalse
     (pathscomp0 bool true (natgtb b a) false (pathsinv0 bool (natgtb b a) true h) g)))))
 (defq inf-addassoc (pi a nat b nat c nat (paths nat (add a (add b c)) (add (add a b) c)))
   (lam a b c (pathsinv0 nat (add (add a b) c) (add a (add b c)) (natplusassoc a b c))))
 ; one write of n bytes from n back, n no more than d: the copy so far stays a copy
 (elq 'inf-lzself
   '(pi f (pi j nat nat) op nat k nat d nat n nat t nat
      gd (inf-le d (add op k)) gn (inf-le n d) gt (inf-lt t (add k n)) g1 (inf-le d (add op t))
      IH (pi u nat a (inf-lt u k) b (inf-le d (add op u)) (paths nat (f (add op u)) (f (natminus (add op u) d))))
      (paths nat (inf-blk f (add op k) f (natminus (add op k) d) n (add op t))
                 (inf-blk f (add op k) f (natminus (add op k) d) n (natminus (add op t) d))))
   '(by (intro f op k d n t gd gn gt g1 IH) (case (natgtb k t) e)
     (exact (trans (inf-blklo f (add op k) f (natminus (add op k) d) n (add op t) (inf-ltaddl op t k e))
     (trans (IH t e g1) (sym (inf-blklo f (add op k) f (natminus (add op k) d) n (natminus (add op t) d)
     (inf-lelt (natminus (add op t) d) (add op t) (add op k) (inf-suble (add op t) d) (inf-ltaddl op t k e)))))))
     (exact (trans (trans (inf-blkin f (add op k) f (natminus (add op k) d) n (add op t) (inf-addl op k t e)
     (inf-ltcong (add op t) (add op t) (add op (add k n)) (add (add op k) n) (idpath (add op t)) (inf-addassoc op k n) (inf-ltaddl op t (add k n) gt)))
     (cong f (inf-subsum (add op k) (add op t) d gd (inf-addl op k t e))))
     (sym (inf-blklo f (add op k) f (natminus (add op k) d) n (natminus (add op t) d)
     (inf-subltr (add op t) (add op k) d g1 (inf-lttrans (add op t) (add (add op k) n) (add (add op k) d)
     (inf-ltcong (add op t) (add op t) (add op (add k n)) (add (add op k) n) (idpath (add op t)) (inf-addassoc op k n) (inf-ltaddl op t (add k n) gt))
     (inf-addl (add op k) n d gn)))))))))
 ; an index in the write's reach, for the loop's other invariants
 (defq inf-lzlo (pi f (pi j nat nat) O (pi j nat nat) op nat k nat g (pi j nat nat) s nat n nat x nat
     h (inf-lt x op) IH (paths nat (f x) (O x))
     (paths nat (inf-blk f (add op k) g s n x) (O x)))
   (lam f O op k g s n x h IH
     (pathscomp0 nat (inf-blk f (add op k) g s n x) (f x) (O x)
       (inf-blklo f (add op k) g s n x (inf-lttrans x op (add op k) h (inf-leaddr op k)))
       IH)))
 (defq inf-lzhi (pi f (pi j nat nat) O (pi j nat nat) op nat k nat g (pi j nat nat) s nat n nat x nat
     h (inf-le (add op (add k n)) x) IH (pi z (inf-le (add op k) x) (paths nat (f x) (O x)))
     (paths nat (inf-blk f (add op k) g s n x) (O x)))
   (lam f O op k g s n x h IH
     (pathscomp0 nat (inf-blk f (add op k) g s n x) (f x) (O x)
       (inf-blkhi f (add op k) g s n x
         (inf-letr (add op (add k n)) (add (add op k) n) x (inf-addassoc op k n) h))
       (IH (inf-letrans (add op k) (add op (add k n)) x (inf-addl op k (add k n) (inf-leaddr k n)) h)))))
 ; d > op: the first bytes are the dictionary's
 (defq inf-lzdict (pi f (pi j nat nat) op nat D (pi j nat nat) S nat m nat t nat h (inf-lt t m)
     (paths nat (inf-blk f op D S m (add op t)) (D (add S t))))
   (lam f op D S m t h
     (pathscomp0 nat (inf-blk f op D S m (add op t)) (D (add S (natminus (add op t) op))) (D (add S t))
       (inf-blkin f op D S m (add op t) (inf-leaddr op t) (inf-ltaddl op t m h))
       (maponpaths nat nat (lam z (D (add S z))) (natminus (add op t) op) t (inf-subadd op t)))))
 ; a position past d is past the dictionary's part
 (defq inf-lzpast (pi d nat op nat m nat t nat g (inf-le m (natminus d op)) o (inf-lt op d) h (inf-lt t m)
     (inf-lt (add op t) d))
   (lam d op m t g o h
     (inf-ltcong (add op t) (add op t) (add op (natminus d op)) d (idpath (add op t))
       (inf-addsub op d (inf-ltle op d o))
       (inf-ltaddl op t (natminus d op) (inf-lttrans t m (natminus d op) h g)))))
 ; t short of l and of d - op is short of the dictionary's part
 (defq inf-hgt (pi d nat op nat l nat t nat g (inf-lt t l) h (inf-lt (add op t) d) (inf-lt t (inf-h d op l)))
   (lam d op l t g h (inf-case (natgtb l (natminus d op))
     (lam b (inf-lt t (bool_rect (lam c nat) (natminus d op) l b)))
     (lam e (inf-ltcan op t (natminus d op)
       (inf-ltcong (add op t) (add op t) d (add op (natminus d op)) (idpath (add op t))
         (pathsinv0 nat (add op (natminus d op)) d
           (inf-addsub op d (inf-letrans op (add op t) d (inf-leaddr op t) (inf-ltle (add op t) d h))))
         h)))
     (lam e g))))
 ; the claim is not empty: at op 1, d 2, the third byte copied is the dictionary's, two bytes back
 (defq inf-lzeg (pi Ot (pi j nat nat) D (pi j nat nat) S nat
     e1 (pi t nat a (inf-lt t 4) b (inf-le 2 (add 1 t)) (paths nat (Ot (add 1 t)) (Ot (natminus (add 1 t) 2))))
     e2 (pi t nat a (inf-lt t 4) b (inf-lt (add 1 t) 2) (paths nat (Ot (add 1 t)) (D (add S t))))
     (paths nat (Ot 3) (D (add S 0))))
   (lam Ot D S e1 e2
     (pathscomp0 nat (Ot 3) (Ot 1) (D (add S 0)) (e1 2 (idpath true) (idpath false)) (e2 0 (idpath true) (idpath true)))))
 )

; --- a bit's value: the reader's buffer as what each position holds ---
(test
 (defq inf-mod8add (pi x nat (paths nat (inf-mod 8 (add 8 x)) (inf-mod 8 x)))
   (lam x (nat_rect (lam q (paths nat (inf-mod 8 (add 8 q)) (inf-mod 8 q)))
     (idpath 0)
     (lam k IH (maponpaths nat nat (lam r (bool_rect (lam b nat) (succ r) 0 (natgtb 8 (succ r))))
       (inf-mod 8 (add 8 k)) (inf-mod 8 k) IH))
     x)))
 (defq inf-div8swap (pi d nat b bool
     (paths nat (bool_rect (lam c nat) (succ d) (succ (succ d)) b) (succ (bool_rect (lam c nat) d (succ d) b))))
   (lam d b (bool_rect (lam b1 (paths nat (bool_rect (lam c nat) (succ d) (succ (succ d)) b1) (succ (bool_rect (lam c nat) d (succ d) b1))))
     (idpath (succ d)) (idpath (succ (succ d))) b)))
 (defq inf-div8add (pi x nat (paths nat (inf-div8 (add 8 x)) (succ (inf-div8 x))))
   (lam x (nat_rect (lam q (paths nat (inf-div8 (add 8 q)) (succ (inf-div8 q))))
     (idpath 1)
     (lam k IH
       (pathscomp0 nat (inf-div8 (add 8 (succ k)))
         (bool_rect (lam c nat) (succ (inf-div8 k)) (succ (succ (inf-div8 k))) (natgtb 8 (succ (inf-mod 8 k))))
         (succ (inf-div8 (succ k)))
         (pathscomp0 nat (inf-div8 (add 8 (succ k)))
           (bool_rect (lam c nat) (succ (inf-div8 k)) (succ (succ (inf-div8 k))) (natgtb 8 (succ (inf-mod 8 (add 8 k)))))
           (bool_rect (lam c nat) (succ (inf-div8 k)) (succ (succ (inf-div8 k))) (natgtb 8 (succ (inf-mod 8 k))))
           (maponpaths nat nat (lam r (bool_rect (lam c nat) r (succ r) (natgtb 8 (succ (inf-mod 8 (add 8 k))))))
             (inf-div8 (add 8 k)) (succ (inf-div8 k)) IH)
           (maponpaths nat nat (lam m (bool_rect (lam c nat) (succ (inf-div8 k)) (succ (succ (inf-div8 k))) (natgtb 8 (succ m))))
             (inf-mod 8 (add 8 k)) (inf-mod 8 k) (inf-mod8add k)))
         (inf-div8swap (inf-div8 k) (natgtb 8 (succ (inf-mod 8 k))))))
     x)))
 (elq 'inf-modself
   '(pi t nat h (inf-lt t 8) (paths nat (inf-mod 8 t) t))
   '(by (intro t) (induction t) (intro h) reflexivity (intro k IH h)
     (exact (trans (cong (lam r (bool_rect (lam b nat) (succ r) 0 (natgtb 8 (succ r)))) (IH (inf-lttrans k (succ k) 8 (inf-ltself k) (inf-ltle (succ k) 8 h))))
     (cong (lam b (bool_rect (lam c nat) (succ k) 0 b)) h)))))
 (elq 'inf-divself
   '(pi t nat h (inf-lt t 8) (paths nat (inf-div8 t) 0))
   '(by (intro t) (induction t) (intro h) reflexivity (intro k IH h)
     (exact (trans (trans (cong (lam m (bool_rect (lam c nat) (inf-div8 k) (succ (inf-div8 k)) (natgtb 8 (succ m)))) (inf-modself k (inf-lttrans k (succ k) 8 (inf-ltself k) (inf-ltle (succ k) 8 h))))
     (cong (lam r (bool_rect (lam c nat) r (succ r) (natgtb 8 (succ k)))) (IH (inf-lttrans k (succ k) 8 (inf-ltself k) (inf-ltle (succ k) 8 h)))))
     (cong (lam b (bool_rect (lam c nat) 0 1 b)) h)))))
 
 (defn inf-ib (pi In (pi k nat nat) p nat nat) (lam In p (inf-sb (In (inf-div8 p)) (inf-mod 8 p))))
 ; byte i of In, bit r of it: position 8i + r
 (defq inf-ibat (pi i nat In (pi k nat nat) r nat h (inf-lt r 8)
     (paths nat (inf-ib In (add (inf-by8 i) r)) (inf-sb (In i) r)))
   (lam i (nat_rect (lam q (pi In (pi k nat nat) r nat h (inf-lt r 8) (paths nat (inf-ib In (add (inf-by8 q) r)) (inf-sb (In q) r))))
     (lam In r h
       (pathscomp0 nat (inf-sb (In (inf-div8 r)) (inf-mod 8 r)) (inf-sb (In 0) (inf-mod 8 r)) (inf-sb (In 0) r)
         (maponpaths nat nat (lam z (inf-sb (In z) (inf-mod 8 r))) (inf-div8 r) 0 (inf-divself r h))
         (maponpaths nat nat (lam z (inf-sb (In 0) z)) (inf-mod 8 r) r (inf-modself r h))))
     (lam k IH In r h
       (pathscomp0 nat (inf-sb (In (inf-div8 (add 8 (add (inf-by8 k) r)))) (inf-mod 8 (add 8 (add (inf-by8 k) r))))
         (inf-sb (In (succ (inf-div8 (add (inf-by8 k) r)))) (inf-mod 8 (add (inf-by8 k) r)))
         (inf-sb (In (succ k)) r)
         (pathscomp0 nat (inf-sb (In (inf-div8 (add 8 (add (inf-by8 k) r)))) (inf-mod 8 (add 8 (add (inf-by8 k) r))))
           (inf-sb (In (succ (inf-div8 (add (inf-by8 k) r)))) (inf-mod 8 (add 8 (add (inf-by8 k) r))))
           (inf-sb (In (succ (inf-div8 (add (inf-by8 k) r)))) (inf-mod 8 (add (inf-by8 k) r)))
           (maponpaths nat nat (lam z (inf-sb (In z) (inf-mod 8 (add 8 (add (inf-by8 k) r)))))
             (inf-div8 (add 8 (add (inf-by8 k) r))) (succ (inf-div8 (add (inf-by8 k) r))) (inf-div8add (add (inf-by8 k) r)))
           (maponpaths nat nat (lam z (inf-sb (In (succ (inf-div8 (add (inf-by8 k) r)))) z))
             (inf-mod 8 (add 8 (add (inf-by8 k) r))) (inf-mod 8 (add (inf-by8 k) r)) (inf-mod8add (add (inf-by8 k) r))))
         (IH (lam u (In (succ u))) r h)))
     i)))

 ; the buffer as a function from position to bit, and the C's operations on it
 (defn inf-max (pi a nat b nat nat) (lam a b (bool_rect (lam c nat) a b (natgtb a b))))
 (defn inf-bor (pi a (pi j nat nat) b (pi j nat nat) j nat nat) (lam a b j (inf-max (a j) (b j))))
 (defn inf-bshl (pi a (pi j nat nat) k nat j nat nat)
   (lam a k j (bool_rect (lam c nat) 0 (bool_rect (lam c nat) (a (natminus j k)) 0 (natgtb 64 j)) (natgtb k j))))
 (defn inf-bshr (pi a (pi j nat nat) k nat j nat nat) (lam a k j (a (add j k))))
 (defn inf-bld (pi In (pi j nat nat) i nat j nat nat)
   (lam In i j (bool_rect (lam c nat) (inf-ib In (add (inf-by8 i) j)) 0 (natgtb 64 j))))
 (defn inf-bbyte (pi v nat j nat nat) (lam v j (bool_rect (lam c nat) (inf-sb v j) 0 (natgtb 8 j))))
 (defn inf-val (pi f (pi j nat nat) k nat nat)
   (lam f k (nat_rect (lam q nat) 0 (lam i r (add r (bool_rect (lam c nat) (inf-pow i) 0 (natgtb (f i) 0)))) k)))
 (defn inf-get (pi In (pi j nat nat) c nat k nat nat) (lam In c k (inf-val (lam j (inf-ib In (add c j))) k)))
 (defq inf-maxl0 (pi a nat (paths nat (inf-max a 0) a))
   (lam a (nat_rect (lam q (paths nat (inf-max q 0) q)) (idpath 0) (lam k IH (idpath (succ k))) a)))
 (defq inf-maxle (pi a nat b nat h (inf-le a b) (paths nat (inf-max a b) b))
   (lam a b h (maponpaths bool nat (lam c (bool_rect (lam d nat) a b c)) (natgtb a b) false h)))
 (defq inf-maxbd (pi a nat b nat d nat x (inf-le a d) y (inf-le b d) (inf-le (inf-max a b) d))
   (lam a b d x y (bool_rect (lam c (inf-le (bool_rect (lam e nat) a b c) d)) x y (natgtb a b))))
 (defq inf-lez (pi a nat c nat e (paths nat a 0) (inf-le a c))
   (lam a c e (transportf nat (lam z (inf-le z c)) 0 a (pathsinv0 nat a 0 e) (idpath false))))
 (defq inf-eqle (pi a nat b nat e (paths nat a b) (inf-le a b))
   (lam a b e (transportf nat (lam z (inf-le a z)) a b e (inf-refl a))))
 (defq inf-lecan (pi c nat a nat b nat h (inf-le (add c a) (add c b)) (inf-le a b))
   (lam c (nat_rect (lam q (pi a nat b nat h (inf-le (add q a) (add q b)) (inf-le a b)))
     (lam a b h h)
     (lam k IH a b h (IH a b h))
     c)))
 (defq inf-bshllo (pi a (pi j nat nat) k nat j nat h (inf-lt j k) (paths nat (inf-bshl a k j) 0))
   (lam a k j h (maponpaths bool nat (lam b (bool_rect (lam c nat) 0 (bool_rect (lam c nat) (a (natminus j k)) 0 (natgtb 64 j)) b))
     (natgtb k j) true h)))
 (defq inf-bshlup (pi a (pi j nat nat) k nat j nat g (inf-le k j)
     (paths nat (inf-bshl a k j) (bool_rect (lam c nat) (a (natminus j k)) 0 (natgtb 64 j))))
   (lam a k j g (maponpaths bool nat (lam b (bool_rect (lam c nat) 0 (bool_rect (lam c nat) (a (natminus j k)) 0 (natgtb 64 j)) b))
     (natgtb k j) false g)))
 (defq inf-bshlin (pi a (pi j nat nat) k nat j nat g (inf-le k j) h (inf-lt j 64) (paths nat (inf-bshl a k j) (a (natminus j k))))
   (lam a k j g h (pathscomp0 nat (inf-bshl a k j) (bool_rect (lam c nat) (a (natminus j k)) 0 (natgtb 64 j)) (a (natminus j k))
     (inf-bshlup a k j g)
     (maponpaths bool nat (lam b (bool_rect (lam c nat) (a (natminus j k)) 0 b)) (natgtb 64 j) true h))))
 (defq inf-bshlhi (pi a (pi j nat nat) k nat j nat g (inf-le k j) h (inf-le 64 j) (paths nat (inf-bshl a k j) 0))
   (lam a k j g h (pathscomp0 nat (inf-bshl a k j) (bool_rect (lam c nat) (a (natminus j k)) 0 (natgtb 64 j)) 0
     (inf-bshlup a k j g)
     (maponpaths bool nat (lam b (bool_rect (lam c nat) (a (natminus j k)) 0 b)) (natgtb 64 j) false h))))
 ; a source of m stream bits from position B, shifted up to where the buffer ends
 (elq 'inf-srceq
   '(pi In (pi j nat nat) g (pi j nat nat) m nat cons nat bc nat B nat i (paths nat B (add cons bc))
      hg (pi r nat h (inf-lt r m) (paths nat (g r) (inf-ib In (add B r))))
      j nat a (inf-le bc j) b (inf-lt j (add bc m)) c (inf-lt j 64)
      (paths nat (inf-bshl g bc j) (inf-ib In (add cons j))))
   '(by (intro In g m cons bc B i hg j a b c)
     (exact (trans (inf-bshlin g bc j a c) (trans (hg (natminus j bc) (inf-subltr j m bc a (inf-ltcong j j (add bc m) (add m bc) (idpath j) (natpluscomm bc m) b)))
     (cong (lam z (inf-ib In z)) (trans (maponpaths nat nat (lam z (add z (natminus j bc))) B (add cons bc) i) (trans (natplusassoc cons bc (natminus j bc)) (cong (lam z (add cons z)) (inf-addsub bc j a))))))))))
 (defq inf-srcle (pi In (pi j nat nat) g (pi j nat nat) m nat cons nat bc nat B nat i (paths nat B (add cons bc))
     hg (pi r nat h (inf-lt r m) (paths nat (g r) (inf-ib In (add B r))))
     hz (pi r nat h (inf-le m r) (paths nat (g r) 0))
     j nat (inf-le (inf-bshl g bc j) (inf-ib In (add cons j))))
   (lam In g m cons bc B i hg hz j
     (inf-case (natgtb bc j) (lam b (inf-le (inf-bshl g bc j) (inf-ib In (add cons j))))
       (lam e (inf-lez (inf-bshl g bc j) (inf-ib In (add cons j)) (inf-bshllo g bc j e)))
       (lam e (inf-case (natgtb 64 j) (lam b (inf-le (inf-bshl g bc j) (inf-ib In (add cons j))))
         (lam c (inf-case (natgtb (add bc m) j) (lam b (inf-le (inf-bshl g bc j) (inf-ib In (add cons j))))
           (lam b (inf-eqle (inf-bshl g bc j) (inf-ib In (add cons j)) (inf-srceq In g m cons bc B i hg j e b c)))
           (lam b (inf-lez (inf-bshl g bc j) (inf-ib In (add cons j))
             (pathscomp0 nat (inf-bshl g bc j) (g (natminus j bc)) 0
               (inf-bshlin g bc j e c)
               (hz (natminus j bc) (inf-lecan bc m (natminus j bc)
                 (transportf nat (lam z (inf-le (add bc m) z)) j (add bc (natminus j bc))
                   (pathsinv0 nat (add bc (natminus j bc)) j (inf-addsub bc j e)) b))))))))
         (lam c (inf-lez (inf-bshl g bc j) (inf-ib In (add cons j)) (inf-bshlhi g bc j e c))))))))
 (elq 'inf-borx
   '(pi f (pi j nat nat) s (pi j nat nat) I (pi j nat nat) bc nat bd nat
      hx (pi j nat h (inf-lt j bc) (paths nat (f j) (I j)))
      hy (pi j nat (inf-le (f j) (I j)))
      lo (pi j nat h (inf-lt j bc) (paths nat (s j) 0))
      up (pi j nat a (inf-le bc j) h (inf-lt j bd) (paths nat (s j) (I j)))
      j nat h (inf-lt j bd) (paths nat (inf-bor f s j) (I j)))
   '(by (intro f s I bc bd hx hy lo up j h) (case (natgtb bc j) e)
     (exact (trans (cong (lam z (inf-max (f j) z)) (lo j e)) (trans (inf-maxl0 (f j)) (hx j e))))
     (exact (trans (inf-maxle (f j) (s j) (transportf nat (lam z (inf-le (f j) z)) (I j) (s j) (sym (up j e h)) (hy j))) (up j e h)))))
 ; or-ing a source in: what the buffer holds is the stream, to the new count
 (defq inf-fillx (pi In (pi j nat nat) f (pi j nat nat) g (pi j nat nat) m nat cons nat bc nat B nat i (paths nat B (add cons bc))
     hx (pi j nat h (inf-lt j bc) (paths nat (f j) (inf-ib In (add cons j))))
     hy (pi j nat (inf-le (f j) (inf-ib In (add cons j))))
     hg (pi r nat h (inf-lt r m) (paths nat (g r) (inf-ib In (add B r))))
     bd nat hm (inf-le bd (add m bc)) h6 (inf-le bd 64)
     j nat h (inf-lt j bd) (paths nat (inf-bor f (inf-bshl g bc) j) (inf-ib In (add cons j))))
   (lam In f g m cons bc B i hx hy hg bd hm h6
     (inf-borx f (inf-bshl g bc) (lam t (inf-ib In (add cons t))) bc bd hx hy
       (lam j h (inf-bshllo g bc j h))
       (lam j a h (inf-srceq In g m cons bc B i hg j a
         (inf-ltcong j j (add m bc) (add bc m) (idpath j) (natpluscomm m bc) (inf-lttrans j bd (add m bc) h hm))
         (inf-lttrans j bd 64 h h6))))))
 (defq inf-filly (pi In (pi j nat nat) f (pi j nat nat) g (pi j nat nat) m nat cons nat bc nat B nat i (paths nat B (add cons bc))
     hy (pi j nat (inf-le (f j) (inf-ib In (add cons j))))
     hg (pi r nat h (inf-lt r m) (paths nat (g r) (inf-ib In (add B r))))
     hz (pi r nat h (inf-le m r) (paths nat (g r) 0))
     j nat (inf-le (inf-bor f (inf-bshl g bc) j) (inf-ib In (add cons j))))
   (lam In f g m cons bc B i hy hg hz j
     (inf-maxbd (f j) (inf-bshl g bc j) (inf-ib In (add cons j)) (hy j) (inf-srcle In g m cons bc B i hg hz j))))
 ; the two sources
 (defq inf-bldg (pi In (pi j nat nat) i nat r nat h (inf-lt r 64) (paths nat (inf-bld In i r) (inf-ib In (add (inf-by8 i) r))))
   (lam In i r h (maponpaths bool nat (lam b (bool_rect (lam c nat) (inf-ib In (add (inf-by8 i) r)) 0 b)) (natgtb 64 r) true h)))
 (defq inf-bldz (pi In (pi j nat nat) i nat r nat h (inf-le 64 r) (paths nat (inf-bld In i r) 0))
   (lam In i r h (maponpaths bool nat (lam b (bool_rect (lam c nat) (inf-ib In (add (inf-by8 i) r)) 0 b)) (natgtb 64 r) false h)))
 (defq inf-bytg (pi In (pi j nat nat) i nat r nat h (inf-lt r 8) (paths nat (inf-bbyte (In i) r) (inf-ib In (add (inf-by8 i) r))))
   (lam In i r h (pathscomp0 nat (inf-bbyte (In i) r) (inf-sb (In i) r) (inf-ib In (add (inf-by8 i) r))
     (maponpaths bool nat (lam b (bool_rect (lam c nat) (inf-sb (In i) r) 0 b)) (natgtb 8 r) true h)
     (pathsinv0 nat (inf-ib In (add (inf-by8 i) r)) (inf-sb (In i) r) (inf-ibat i In r h)))))
 (defq inf-bytz (pi v nat r nat h (inf-le 8 r) (paths nat (inf-bbyte v r) 0))
   (lam v r h (maponpaths bool nat (lam b (bool_rect (lam c nat) (inf-sb v r) 0 b)) (natgtb 8 r) false h)))
 ; k bits taken: the buffer starts k further on
 (defq inf-shradd (pi In (pi j nat nat) cons nat j nat k nat (paths nat (inf-ib In (add cons (add j k))) (inf-ib In (add (add cons k) j))))
   (lam In cons j k (maponpaths nat nat (lam z (inf-ib In z)) (add cons (add j k)) (add (add cons k) j)
     (pathscomp0 nat (add cons (add j k)) (add cons (add k j)) (add (add cons k) j)
       (maponpaths nat nat (lam z (add cons z)) (add j k) (add k j) (natpluscomm j k))
       (inf-addassoc cons k j)))))
 (defq inf-shrx (pi In (pi j nat nat) f (pi j nat nat) cons nat bc nat k nat g (inf-le k bc)
     hx (pi j nat h (inf-lt j bc) (paths nat (f j) (inf-ib In (add cons j))))
     j nat h (inf-lt j (natminus bc k)) (paths nat (inf-bshr f k j) (inf-ib In (add (add cons k) j))))
   (lam In f cons bc k g hx j h
     (pathscomp0 nat (f (add j k)) (inf-ib In (add cons (add j k))) (inf-ib In (add (add cons k) j))
       (hx (add j k) (inf-ltcong (add k j) (add j k) (add k (natminus bc k)) bc (natpluscomm k j) (inf-addsub k bc g)
         (inf-ltaddl k j (natminus bc k) h)))
       (inf-shradd In cons j k))))
 (defq inf-shry (pi In (pi j nat nat) f (pi j nat nat) cons nat k nat
     hy (pi j nat (inf-le (f j) (inf-ib In (add cons j))))
     j nat (inf-le (inf-bshr f k j) (inf-ib In (add (add cons k) j))))
   (lam In f cons k hy j
     (transportf nat (lam z (inf-le (f (add j k)) z)) (inf-ib In (add cons (add j k))) (inf-ib In (add (add cons k) j))
       (inf-shradd In cons j k) (hy (add j k)))))
 ; what the mask answers
 (elq 'inf-valcong
   '(pi f (pi j nat nat) g (pi j nat nat) k nat h (pi j nat q (inf-lt j k) (paths nat (f j) (g j))) (paths nat (inf-val f k) (inf-val g k)))
   '(by (intro f g k) (induction k) (intro h) reflexivity (intro i IH h)
     (exact (trans (cong (lam z (add z (bool_rect (lam c nat) (inf-pow i) 0 (natgtb (f i) 0)))) (IH (lam j u (h j (inf-lttrans j i (succ i) u (inf-ltle i (succ i) (inf-ltself i)))))))
     (cong (lam z (add (inf-val g i) (bool_rect (lam c nat) (inf-pow i) 0 (natgtb z 0)))) (h i (inf-ltself i)))))))
 (elq 'inf-vallt
   '(pi f (pi j nat nat) k nat (inf-lt (inf-val f k) (inf-pow k)))
   '(by (intro f k) (induction k) reflexivity (intro i IH)
     (exact (inf-lelt _ (add (inf-val f i) (inf-pow i)) (add (inf-pow i) (inf-pow i))
     (inf-addl (inf-val f i) _ (inf-pow i) (bool_rect (lam b (inf-le (bool_rect (lam c nat) (inf-pow i) 0 b) (inf-pow i))) (inf-refl (inf-pow i)) (idpath false) (natgtb (f i) 0)))
     (inf-ltcong _ _ _ _ (natpluscomm (inf-pow i) (inf-val f i)) (idpath (add (inf-pow i) (inf-pow i))) (inf-ltaddl (inf-pow i) (inf-val f i) (inf-pow i) IH))))))
 (defq inf-takev (pi In (pi j nat nat) f (pi j nat nat) c nat c0 nat bc nat k nat e (paths nat c c0) g (inf-le k bc)
     hx (pi j nat h (inf-lt j bc) (paths nat (f j) (inf-ib In (add c j))))
     (paths nat (inf-val f k) (inf-get In c0 k)))
   (lam In f c c0 bc k e g hx
     (inf-valcong f (lam j (inf-ib In (add c0 j))) k
       (lam j q (pathscomp0 nat (f j) (inf-ib In (add c j)) (inf-ib In (add c0 j))
         (hx j (inf-lttrans j k bc q g))
         (maponpaths nat nat (lam z (inf-ib In (add z j))) c c0 e))))))
 ; a short answer is a true one: the stream ends before k more bits
 (defq inf-short (pi ip nat n nat c nat c0 nat bc nat k nat i (inf-bits-inv 0 ip c bc) e (paths nat ip n)
     a (paths nat c c0) g (inf-lt bc k) (inf-lt (inf-by8 n) (add c0 k)))
   (lam ip n c c0 bc k i e a g
     (inf-ltcong (add c bc) (inf-by8 n) (add c k) (add c0 k)
       (pathscomp0 nat (add c bc) (inf-by8 ip) (inf-by8 n)
         (pathsinv0 nat (inf-by8 ip) (add c bc) i)
         (maponpaths nat nat (lam z (inf-by8 z)) ip n e))
       (maponpaths nat nat (lam z (add z k)) c c0 a)
       (inf-ltaddl c bc k g))))
 ; an empty buffer stands, and what the bits are worth, worked
 (defq inf-bit0x (pi In (pi j nat nat) j nat h (inf-lt j 0) (paths nat 0 (inf-ib In (add 0 j))))
   (lam In j h (fromempty (paths nat 0 (inf-ib In (add 0 j))) (nopathstruetofalse (pathsinv0 bool (natgtb 0 j) true h)))))
 (defq inf-geteg (paths nat (inf-get (lam q (nat_rect (lam y nat) 165 (lam p r 60) q)) 4 8) 202)
   (idpath 202))
)
