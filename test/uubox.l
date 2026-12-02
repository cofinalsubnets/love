; test/uubox.l -- boxset (src/love/boot/prel.l) as uu terms, laid as love by uu2l: which names
; of one `:` get a cell. a name is a nat, 0 is `_`; a row is [name lambda? reads], a read
; [name under-a-lambda?]. test/host/uubox.l holds the laid boxset to prel.l's on random lets
(: bx-uu (cite 'uu) bx-lof (bx-uu 'lof) bx-vof (bx-uu 'vof) bx-bridge (bx-uu 'bridge))
(: _ (transcribe 'uu '(defn defq defvc defvcs axm defcx defind elq)))

; --- bools, nats, lists ---
(test
 (defind bxl (A UU) () (bxnil () (bxl A)) (bxcons (x A t (bxl A)) (bxl A)))
 (defn bxnot (pi b bool bool) (lam b (bool_rect (lam q bool) false true b)))
 (defn bxand (pi a bool b bool bool) (lam a b (bool_rect (lam q bool) b false a)))
 (defn bxor (pi a bool b bool bool) (lam a b (bool_rect (lam q bool) true b a)))
 (defn bxeq (pi a nat b nat bool)
   (lam a (nat_rect (lam q (pi b nat bool))
     (lam b (nat_rect (lam q bool) true (lam k r false) b))
     (lam k ih (lam b (nat_rect (lam q bool) false (lam j r (ih j)) b)))
     a)))
 (defn bxle (pi a nat b nat bool)
   (lam a (nat_rect (lam q (pi b nat bool))
     (lam b true)
     (lam k ih (lam b (nat_rect (lam q bool) false (lam j r (ih j)) b)))
     a)))
 (defn bxfoldl (pi A UU B UU f (pi b B a A B) z B l (bxl A) B)
   (lam A B f z l (bxl_rect A (lam q (pi z B B)) (lam z z) (lam x t ih (lam z (ih (f z x)))) l z)))
 (defn bxmap (pi A UU B UU f (pi a A B) l (bxl A) (bxl B))
   (lam A B f l (bxl_rect A (lam q (bxl B)) (bxnil B) (lam x t ih (bxcons B (f x) ih)) l)))
 (defn bxfilter (pi A UU p (pi a A bool) l (bxl A) (bxl A))
   (lam A p l (bxl_rect A (lam q (bxl A)) (bxnil A) (lam x t ih (bool_rect (lam q (bxl A)) (bxcons A x ih) ih (p x))) l)))
 (defn bxapp (pi A UU l (bxl A) m (bxl A) (bxl A))
   (lam A l m (bxl_rect A (lam q (bxl A)) m (lam x t ih (bxcons A x ih)) l)))
 (defn bxrev (pi A UU l (bxl A) (bxl A))
   (lam A l (bxfoldl A (bxl A) (lam a x (bxcons A x a)) (bxnil A) l)))
 (defn bxany (pi A UU p (pi a A bool) l (bxl A) bool)
   (lam A p l (bxl_rect A (lam q bool) false (lam x t ih (bxor (p x) ih)) l)))
 (defn bxmem (pi x nat l (bxl nat) bool) (lam x l (bxany nat (lam y (bxeq x y)) l)))
 (defn bxcount (pi x nat l (bxl nat) nat)
   (lam x l (bxl_rect nat (lam q nat) 0 (lam y t ih (bool_rect (lam q nat) (succ ih) ih (bxeq x y))) l)))
 ; the 1-based position of x's first occurrence, 0 when absent
 (defn bxpos (pi x nat l (bxl nat) nat)
   (lam x l (bxl_rect nat (lam q nat) 0
     (lam y t ih (bool_rect (lam q nat) 1 (nat_rect (lam q nat) 0 (lam k r (succ (succ k))) ih) (bxeq x y))) l)))
 (3 = bx-vof 0 '(bxpos 7 (bxcons nat 5 (bxcons nat 6 (bxcons nat 7 (bxnil nat))))))
 (0 = bx-vof 0 '(bxpos 8 (bxcons nat 5 (bxnil nat)))))

; --- boxset ---
(test
 (defn bxrd UU (total2 n nat bool))
 (defn bxrow UU (total2 n nat (total2 lm bool (bxl bxrd))))
 (defn bxrows UU (bxl bxrow))
 (defn bxname (pi r bxrow nat) (lam r (pr1 r)))
 (defn bxlam (pi r bxrow bool) (lam r (pr1 (pr2 r))))
 (defn bxreads (pi r bxrow (bxl bxrd)) (lam r (pr2 (pr2 r))))
 (defn bxrnames (pi r bxrow (bxl nat)) (lam r (bxmap bxrd nat (lam d (pr1 d)) (bxreads r))))
 ; a name's first row says whether it is a lambda
 (defn bxlamq (pi rs bxrows v nat bool)
   (lam rs v (bxl_rect bxrow (lam q bool) false
     (lam r t ih (bool_rect (lam q bool) (bxlam r) ih (bxeq v (bxname r)))) rs)))
 ; every name a name's rows read, all its rows together
 (defn bxanyname (pi rs bxrows m nat (bxl nat))
   (lam rs m (bxfoldl bxrow (bxl nat)
     (lam a r (bool_rect (lam q (bxl nat)) (bxapp nat a (bxrnames r)) a (bxeq m (bxname r))))
     (bxnil nat) rs)))
 ; the 1-based first row whose reads hold v by ok, 0 when none
 (defn bxfirst (pi rs bxrows ok (pi r bxrow d bxrd bool) v nat nat)
   (lam rs ok v (bxl_rect bxrow (lam q (pi i nat nat)) (lam i 0)
     (lam r t ih (lam i (bool_rect (lam q nat) i (ih (succ i))
       (bxany bxrd (lam d (bxand (bxeq v (pr1 d)) (ok r d))) (bxreads r)))))
     rs 1)))
 ; a read before v's row runs: any read for a value; for a lambda, one under no \ or in a value
 (defn bxnear (pi rs bxrows nm (bxl nat) v nat bool)
   (lam rs nm v (let m (bool_rect (lam q nat)
                     (bxfirst rs (lam r d (bxor (bxnot (pr2 d)) (bxnot (bxlam r)))) v)
                     (bxfirst rs (lam r d true) v) (bxlamq rs v))
     (bxand (bxnot (bxeq m 0)) (bxle m (bxpos v nm))))))
 ; closing under reads adds each name once, so one more than the rows is fuel enough
 (defn bxadd (pi rs bxrows k nat s (bxl nat) x nat (bxl nat))
   (lam rs k (nat_rect (lam q (pi s (bxl nat) x nat (bxl nat)))
     (lam s x s)
     (lam j ad (lam s x (bool_rect (lam q (bxl nat)) s
       (bxfoldl nat (bxl nat) ad (bxcons nat x s) (bxanyname rs x)) (bxmem x s))))
     k)))
 ; reach: a name an earlier row's closure captures, so its slot is wanted at construction
 (defn bxreach (pi rs bxrows nm (bxl nat) (bxl nat))
   (lam rs nm (let ad (bxadd rs (succ (bxfoldl bxrow nat (lam a r (succ a)) 0 rs)))
     (bxl_rect bxrow (lam q (pi s (bxl nat) i nat (bxl nat))) (lam s i (bxnil nat))
       (lam r t ih (lam s i
         (let rest (ih (bxfoldl nat (bxl nat) ad s (bxrnames r)) (succ i))
         (bool_rect (lam q (bxl nat)) (bxcons nat (bxname r) rest) rest
           (bxand (bxeq (bxpos (bxname r) nm) i) (bxmem (bxname r) s))))))
       rs (bxnil nat) 1))))
 ; a name boxes when bound twice, read near, or, for a value, reached
 ; a set as one nat, base 8, so the kernel and the laid code compare as numbers
 (defn bxplus (pi a nat b nat nat) (lam a b (nat_rect (lam q nat) a (lam k r (succ r)) b)))
 (defn bxcode (pi l (bxl nat) nat)
   (lam l (bxfoldl nat nat (lam a x (bxplus (nat_rect (lam q nat) 0 (lam k r (bxplus r a)) 8) x)) 0 l)))
 (defn bxset (pi rs bxrows (bxl nat))
   (lam rs
     (let nm (bxmap bxrow nat bxname rs)
     (let rch (bxreach rs nm)
     (let un (bxrev nat (bxfoldl nat (bxl nat)
               (lam a v (bool_rect (lam q (bxl nat)) a (bxcons nat v a) (bxor (bxeq v 0) (bxmem v a))))
               (bxnil nat) nm))
     (bxfilter nat (lam v (bxor (bxle 2 (bxcount v nm)) (bxor (bxnear rs nm v) (bxand (bxnot (bxlamq rs v)) (bxmem v rch))))) un)))))))

; --- the laid boxset: nat comparison native, held to the kernel; rows to and from love ---
(: bx-names '(_ a b c d e f g x y)
   (bx-num s) (: (go l i) (? (atom? l) (scare 'bx-name s) (<l == s) i (go >l (i + 1))) (go bx-names 0))
   (bx-ul l) (foldr (x \ t \ ['in 'bxcons 0 x t]) ['in 'bxnil 0] l)
   (bx-ub b) (b ? 'true 'false)
   ; rows of [name lambda? ((name . under) ..)] as the uu value bxset takes
   (bx-enc rs) (bx-ul (map (r \ ['chain (bx-num (r 0)) ['chain (bx-ub (r 1)) (bx-ul (map (d \ ['chain (bx-num <d) (bx-ub >d)]) (r 2)))]]) rs))
   (bx-dec v) (v @ ('in 'bxcons _ x t) (bx-names x . bx-dec t) ())
   ; the same rows as uu syntax, for the kernel
   (bx-tl T l) (foldr (x \ t \ ['bxcons T x t]) ['bxnil T] l)
   (bx-tb b) (b ? 'true 'false)
   (bx-term rs) (bx-tl 'bxrow (map (r \ ['tpair (bx-num (r 0)) ['tpair (bx-tb (r 1)) (bx-tl 'bxrd (map (d \ ['tpair (bx-num <d) (bx-tb >d)]) (r 2)))]]) rs))
   _ (bx-bridge 'bxeq (a \ b \ (a == b ? 'true 'false)))
   _ (bx-bridge 'bxle (a \ b \ (a <= b ? 'true 'false)))
   bx-set (bx-lof 'bxset)
   (bx-laid rs) (bx-dec (bx-set (bx-enc rs)))
   (bx-kernel rs) (bx-vof 0 ['bxcode ['bxset (bx-term rs)]])
   (bx-laidcode rs) (bx-lof ['bxcode ['bxset (bx-term rs)]]))

(test
 ; the bridges answer as the kernel's definitions do
 (all (a \ all (b \ bx-vof 0 ['bxeq a b] = bx-lof ['bxeq a b] && bx-vof 0 ['bxle a b] = bx-lof ['bxle a b]) ^5) ^5)
 ; the rule's cases, laid and in the kernel. bound twice
 (: rs '((a 0 ()) (a 0 ((a . 0)))) ('(a) = bx-laid rs && bx-kernel rs = bx-laidcode rs))
 ; a value read by an earlier row
 (: rs '((a 0 ((b . 0))) (b 0 ())) ('(b) = bx-laid rs && bx-kernel rs = bx-laidcode rs))
 ; a value a lambda row reads, even under its \
 (: rs '((g 1 ((x . 1))) (x 0 ())) ('(x) = bx-laid rs && bx-kernel rs = bx-laidcode rs))
 ; a lambda a sibling lambda calls under its \ is filled before the call: no cell
 (: rs '((f 1 ((g . 1))) (g 1 ())) ('() = bx-laid rs && bx-kernel rs = bx-laidcode rs))
 ; reached: f's closure takes g's, which reads the value y, laid after f
 (: rs '((f 1 ((g . 1))) (y 0 ()) (g 1 ((y . 1)))) ('(y) = bx-laid rs && bx-kernel rs = bx-laidcode rs))
 ; `_` binds nothing
 (: rs '((_ 0 ()) (_ 0 ())) ('() = bx-laid rs && bx-kernel rs = bx-laidcode rs)))

; --- against prel.l's boxset, on the book only in an unbaked LOVE_NO_MOP boot ---
(: bx-ref (elem 'boxset (names ()) ? (ev 'boxset) ())
   ; a seeded generator, so a failure replays
   (bx-gen seed n) (: (nx x) ((x * 1103515245 + 12345) % 2147483648)
                      (pick x l) (l ((x // 65536) % #l))
                      (lets x k acc) (k == 0 ? acc
                        (: x1 (nx x) nr (1 + ((x1 // 65536) % 6))
                           (names x m a) (m == 0 ? [x a] (: y (nx x) (names y (m - 1) (pick y bx-names . a))))
                           nn (names x1 nr ()) x2 (nn 0) nms (nn 1)
                           (reads x m a) (m == 0 ? [x a] (: y (nx x) z (nx y) (reads z (m - 1) ((pick y nms . (z // 65536) % 2) . a))))
                           (rows x l a) (atom? l ? [x (rev a)]
                             (: y (nx x) zr (reads y ((y // 65536) % 4) ())
                              (rows (zr 0) >l ([<l ((y // 1048576) % 2) (zr 1)] . a))))
                           xr (rows x2 nms ())
                         (lets (xr 0) (k - 1) (xr 1 . acc))))
                    (lets seed n ()))
   (bx-love rs) (bx-ref (map (r \ r 0 . (r 1 ? '(\ x 0) 0)) rs) (map (r \ r 0 . r 2) rs))
   _ (? bx-ref
        (: ls (bx-gen 7 400) bad (filter (rs \ bx-love rs != bx-laid rs) ls)
         (putx ['uubox #ls #bad (#(filter (rs \ two? (bx-love rs)) ls) > 100 ? 'boxes 'few)])) 0))
