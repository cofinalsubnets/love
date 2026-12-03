; test/uubox.l -- boxset (src/love/boot/prel.l) as uu terms, laid as love by uu2l: which names
; of one `:` get a cell. a name is a nat, 0 is `_`; a row is [name lambda? reads], a read
; [name under-a-lambda?]. lists and bools are test/uu.l's. test/host/uubox.l holds the laid
; boxset to prel.l's on random lets

; --- boxset ---
(test
 (defn bxrd UU (total2 n nat bool))
 (defn bxrow UU (total2 n nat (total2 lm bool (list bxrd))))
 (defn bxrows UU (list bxrow))
 (defn bxname (pi r bxrow nat) (lam r (pr1 r)))
 (defn bxlam (pi r bxrow bool) (lam r (pr1 (pr2 r))))
 (defn bxreads (pi r bxrow (list bxrd)) (lam r (pr2 (pr2 r))))
 (defn bxrnames (pi r bxrow (list nat)) (lam r (lmap bxrd nat (lam d (pr1 d)) (bxreads r))))
 ; a name's first row says whether it is a lambda
 (defn bxlamq (pi rs bxrows v nat bool)
   (lam rs v (list_rect bxrow (lam q bool) false
     (lam r t ih (bool_rect (lam q bool) (bxlam r) ih (nateqb v (bxname r)))) rs)))
 ; every name a name's rows read, all its rows together
 (defn bxanyname (pi rs bxrows m nat (list nat))
   (lam rs m (lfoldl bxrow (list nat)
     (lam a r (bool_rect (lam q (list nat)) (lcat nat a (bxrnames r)) a (nateqb m (bxname r))))
     (lnil nat) rs)))
 ; the 1-based first row whose reads hold v by ok, 0 when none
 (defn bxfirst (pi rs bxrows ok (pi r bxrow d bxrd bool) v nat nat)
   (lam rs ok v (list_rect bxrow (lam q (pi i nat nat)) (lam i 0)
     (lam r t ih (lam i (bool_rect (lam q nat) i (ih (succ i))
       (lany bxrd (lam d (andb (nateqb v (pr1 d)) (ok r d))) (bxreads r)))))
     rs 1)))
 ; a read before v's row runs: any read for a value; for a lambda, one under no \ or in a value
 (defn bxnear (pi rs bxrows nm (list nat) v nat bool)
   (lam rs nm v (let m (bool_rect (lam q nat)
                     (bxfirst rs (lam r d (orb (negb (pr2 d)) (negb (bxlam r)))) v)
                     (bxfirst rs (lam r d true) v) (bxlamq rs v))
     (andb (negb (nateqb m 0)) (negb (natgtb m (lpos v nm)))))))
 ; closing under reads adds each name once, so one more than the rows is fuel enough
 (defn bxadd (pi rs bxrows k nat s (list nat) x nat (list nat))
   (lam rs k (nat_rect (lam q (pi s (list nat) x nat (list nat)))
     (lam s x s)
     (lam j ad (lam s x (bool_rect (lam q (list nat)) s
       (lfoldl nat (list nat) ad (lcons nat x s) (bxanyname rs x)) (orb (nateqb x 0) (lmem x s)))))
     k)))
 ; reach: a name an earlier row's closure captures, so its slot is wanted at construction
 (defn bxreach (pi rs bxrows nm (list nat) (list nat))
   (lam rs nm (let ad (bxadd rs (succ (lfoldl bxrow nat (lam a r (succ a)) 0 rs)))
     (list_rect bxrow (lam q (pi s (list nat) i nat (list nat))) (lam s i (lnil nat))
       (lam r t ih (lam s i
         (let rest (ih (lfoldl nat (list nat) ad s (bxrnames r)) (succ i))
         (bool_rect (lam q (list nat)) (lcons nat (bxname r) rest) rest
           (andb (nateqb (lpos (bxname r) nm) i) (lmem (bxname r) s))))))
       rs (lnil nat) 1))))
 ; the names in first-row order, each once, without `_`
 (defn bxuniq (pi a (list nat) v nat (list nat))
   (lam a v (bool_rect (lam q (list nat)) a (lcons nat v a) (orb (nateqb v 0) (lmem v a)))))
 (defn bxnz (pi v nat bool) (lam v (negb (nateqb v 0))))
 (defn bxnames (pi rs bxrows (list nat)) (lam rs (lmap bxrow nat bxname rs)))
 ; a name boxes when bound twice, or a value read near or reached; a lambda bound once holds
 ; it from the start
 (defn bxbox (pi rs bxrows v nat bool)
   (lam rs v (orb (negb (natgtb 2 (lcount v (bxnames rs))))
               (andb (negb (bxlamq rs v)) (orb (bxnear rs (bxnames rs) v) (lmem v (bxreach rs (bxnames rs))))))))
 (defn bxset (pi rs bxrows (list nat))
   (lam rs (lfilter nat (bxbox rs) (lreverse nat (lfoldl nat (list nat) bxuniq (lnil nat) (bxnames rs))))))
 ; hoist: a name bound once to a lambda that a value row at or before it reaches, its row moved
 ; to the top, order kept
 (defn bxhoistq (pi rs bxrows (list nat))
   (lam rs (let ad (bxadd rs (succ (lfoldl bxrow nat (lam a r (succ a)) 0 rs)))
     (list_rect bxrow (lam q (pi s (list nat) (list nat))) (lam s (lnil nat))
       (lam r t ih (lam s
         (let rest (ih (bool_rect (lam q (list nat)) s (lfoldl nat (list nat) ad s (bxrnames r)) (bxlam r)))
         (bool_rect (lam q (list nat)) (lcons nat (bxname r) rest) rest
           (andb (bxlam r) (andb (nateqb (lcount (bxname r) (bxnames rs)) 1) (lmem (bxname r) s)))))))
       rs (lnil nat)))))
 (defn bxhoist (pi rs bxrows bxrows)
   (lam rs (let hs (bxhoistq rs)
     (lcat bxrow (lfilter bxrow (lam r (lmem (bxname r) hs)) rs) (lfilter bxrow (lam r (negb (lmem (bxname r) hs))) rs)))))
 ; a set as one nat, base 8, so the kernel and the laid code compare as numbers
 (defn bxcode (pi l (list nat) nat)
   (lam l (lfoldl nat nat (lam a x (add (nat_rect (lam q nat) 0 (lam k r (add r a)) 8) x)) 0 l))))

; --- what boxset decides: a bound name other than `_` boxes exactly when bound twice, read
; near, or a reached value, and each once ---
(test
 (elq bxuniqmem (pi v nat l (list nat) a (list nat)
       (paths bool (lmem v (lfoldl nat (list nat) bxuniq a l)) (orb (lmem v a) (lmem v (lfilter nat bxnz l)))))
   (lam v l (ind l (lam a (sym (orbfalse (lmem v a)))) (lam x t ih (lam a
     (ifb (nateqb x 0)
       (lam e0 (ih a))
       (lam e0 (ifb (lmem x a)
         (lam em (ifb (nateqb v x)
           (lam e (let mv (nateqbat (lam w (paths bool (lmem w a) true)) v x e em)
             (trans (ih a) (trans (orbtl _ _ mv) (sym (orbtl _ _ mv))))))
           (lam e (ih a))))
         (lam em (trans (ih (lcons nat x a)) (sym (orbswap (lmem v a) (nateqb v x) (lmem v (lfilter nat bxnz t))))))))))))))
 (elq bxuniqonce (pi v nat l (list nat) a (list nat) h (paths bool (natgtb (lcount v a) 1) false)
       (paths bool (natgtb (lcount v (lfoldl nat (list nat) bxuniq a l)) 1) false))
   (lam v l (ind l (lam a h h) (lam x t ih (lam a h
     (ifb (nateqb x 0)
       (lam e0 (ih a h))
       (lam e0 (ifb (lmem x a)
         (lam em (ih a h))
         (lam em (ih (lcons nat x a) (ifb (nateqb v x)
           (lam e (rw (sym (lcountmem0 v a (nateqbat (lam w (paths bool (lmem w a) false)) v x e em))) rfl))
           (lam e h))))))))))))
 ; the characterisation
 (elq bxsetmem (pi rs bxrows v nat
       (paths bool (lmem v (bxset rs)) (andb (andb (lmem v (bxnames rs)) (bxnz v)) (bxbox rs v))))
   (lam rs v (trans (lmemfilter (bxbox rs) v (lreverse nat (lfoldl nat (list nat) bxuniq (lnil nat) (bxnames rs))))
     (cong (lam w (andb w (bxbox rs v)))
       (trans (lmemreverse v (lfoldl nat (list nat) bxuniq (lnil nat) (bxnames rs)))
         (trans (bxuniqmem v (bxnames rs) (lnil nat)) (lmemfilter bxnz v (bxnames rs))))))))
 ; `_` never boxes
 (elq bxsetnz (pi rs bxrows (paths bool (lmem 0 (bxset rs)) false))
   (lam rs (trans (bxsetmem rs 0) (cong (lam w (andb w (bxbox rs 0))) (andbfalse (lmem 0 (bxnames rs)))))))
 ; only bound names box
 (elq bxsetsub (pi rs bxrows v nat h (paths bool (lmem v (bxset rs)) true) (paths bool (lmem v (bxnames rs)) true))
   (lam rs v h (andbtruel _ _ (andbtruel _ _ (trans (sym (bxsetmem rs v)) h)))))
 ; and only by the rule
 (elq bxsetwhy (pi rs bxrows v nat h (paths bool (lmem v (bxset rs)) true) (paths bool (bxbox rs v) true))
   (lam rs v h (andbtruer _ _ (trans (sym (bxsetmem rs v)) h))))
 ; a bound name other than `_` the rule picks boxes
 (elq bxsetbox (pi rs bxrows v nat hm (paths bool (lmem v (bxnames rs)) true) hz (paths bool (nateqb v 0) false)
       hb (paths bool (bxbox rs v) true) (paths bool (lmem v (bxset rs)) true))
   (lam rs v hm hz hb (trans (bxsetmem rs v)
     (the (paths bool (andb (andb (lmem v (bxnames rs)) (bxnz v)) (bxbox rs v)) true)
       (rw (sym hb) (rw (sym hz) (rw (sym hm) rfl)))))))
 ; each name once
 (elq bxsetonce (pi rs bxrows v nat (paths bool (natgtb (lcount v (bxset rs)) 1) false))
   (lam rs v (lcountfilterle (bxbox rs) v (lreverse nat (lfoldl nat (list nat) bxuniq (lnil nat) (bxnames rs)))
     (rw (sym (lcountreverse v (lfoldl nat (list nat) bxuniq (lnil nat) (bxnames rs))))
       (bxuniqonce v (bxnames rs) (lnil nat) rfl))))))

; --- the laid boxset: rows to and from love ---
(: bx-names '(_ a b c d e f g x y)
   (bx-num s) (: (go l i) (? (atom? l) (scare 'bx-name s) (<l == s) i (go >l (i + 1))) (go bx-names 0))
   (bx-ul l) (foldr (x \ t \ ['in 'lcons 0 x t]) ['in 'lnil 0] l)
   (bx-ub b) (b ? 'true 'false)
   ; rows of [name lambda? ((name . under) ..)] as the uu value bxset takes
   (bx-enc rs) (bx-ul (map (r \ ['chain (bx-num (r 0)) ['chain (bx-ub (r 1)) (bx-ul (map (d \ ['chain (bx-num <d) (bx-ub >d)]) (r 2)))]]) rs))
   (bx-dec v) (v @ ('in 'lcons _ x t) (bx-names x . bx-dec t) ())
   ; the same rows as uu syntax, for the kernel
   (bx-tl T l) (foldr (x \ t \ ['lcons T x t]) ['lnil T] l)
   (bx-tb b) (b ? 'true 'false)
   (bx-term rs) (bx-tl 'bxrow (map (r \ ['tpair (bx-num (r 0)) ['tpair (bx-tb (r 1)) (bx-tl 'bxrd (map (d \ ['tpair (bx-num <d) (bx-tb >d)]) (r 2)))]]) rs))
   bx-set (lof 'bxset) bx-ho (lof 'bxhoist)
   (bx-laid rs) (bx-dec (bx-set (bx-enc rs)))
   ; the hoisted rows' names, in order
   (bx-hoist rs) ((: (go v) (v @ ('in 'lcons _ ('chain x _) t) (bx-names x . go t) ())) (bx-ho (bx-enc rs)))
   (bx-kernel rs) (vof 0 ['bxcode ['bxset (bx-term rs)]])
   (bx-laidcode rs) (lof ['bxcode ['bxset (bx-term rs)]]))

(test
 ; the rule's cases, laid and in the kernel. bound twice
 (: rs '((a 0 ()) (a 0 ((a . 0)))) ('(a) = bx-laid rs && bx-kernel rs = bx-laidcode rs))
 ; a value read by an earlier row
 (: rs '((a 0 ((b . 0))) (b 0 ())) ('(b) = bx-laid rs && bx-kernel rs = bx-laidcode rs))
 ; a value a lambda row reads, even under its \
 (: rs '((g 1 ((x . 1))) (x 0 ())) ('(x) = bx-laid rs && bx-kernel rs = bx-laidcode rs))
 ; a lambda a sibling lambda calls under its \ holds it from the start: no cell
 (: rs '((f 1 ((g . 1))) (g 1 ())) ('() = bx-laid rs && bx-kernel rs = bx-laidcode rs))
 ; and when a value row calls that sibling first: b runs f, which reads g, before g's row
 (: rs '((f 1 ((g . 1))) (b 0 ((f . 0))) (g 1 ())) ('() = bx-laid rs && bx-kernel rs = bx-laidcode rs))
 ; a lambda read bare before its row: no cell either
 (: rs '((b 0 ((g . 0))) (g 1 ())) ('() = bx-laid rs && bx-kernel rs = bx-laidcode rs))
 ; reached: f's closure takes g's, which reads the value y, laid after f
 (: rs '((f 1 ((g . 1))) (y 0 ()) (g 1 ((y . 1)))) ('(y) = bx-laid rs && bx-kernel rs = bx-laidcode rs))
 ; `_` binds nothing
 (: rs '((_ 0 ()) (_ 0 ())) ('() = bx-laid rs && bx-kernel rs = bx-laidcode rs))
 ; hoisted: a lambda a value row reaches, through a sibling lambda too; not one read only by
 ; a lambda, nor one bound twice
 ('(f g b c) = bx-hoist '((b 0 ((f . 0))) (f 1 ((g . 1))) (g 1 ()) (c 1 ())))
 ('(f g b) = bx-hoist '((f 1 ((g . 1))) (g 1 ()) (b 0 ())))
 ('(b f f) = bx-hoist '((b 0 ((f . 0))) (f 1 ()) (f 1 ())))
 ('(f b a) = bx-hoist '((b 0 ((f . 0))) (a 0 ()) (f 1 ((a . 1))))))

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
