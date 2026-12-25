; each of prel.l's generated sections is a fresh laying of its decision, and each bridged
; name's laid source answers as the kernel does on its uu definition
(: ls (lines (slurp (open "src/boot/prel.l" "r")))
 (test (all (s \ (boxgen-cut s ls 1 = boxgen-lines (boxgen s))) boxgen-sections)))

(: (gd t) (t @ 'true 1 'false 0
               ('na ('nv 'lnil) _) ()
               ('na ('na ('na ('nv 'lcons) _) x) r) (gd x . gd r)
               ('chain a b) (gd a . gd b)
               t)
   (run n as) (foldl (f \ a \ f a) (ev (boxgen-src n)) as)
   (law n ua na) (gd (vof 0 (n . ua)) = run n na || scare 'boxgen-bridge (n . ua))
   L '(lcons nat 4 (lcons nat 2 (lcons nat 4 (lcons nat 9 (lnil nat)))))   nL [4 2 4 9]
   M '(lcons nat 3 (lcons nat 7 (lnil nat)))                                nM [3 7]
   ; love's tablet keeps the model's laws: a peep sees its key's newest pin, else the default
   T '(tpin nat (tpin nat (tpin nat (tnew nat) 4 7) 2 3) 4 1)
   (lt _) (run 'tpin [0 (run 'tpin [0 (run 'tpin [0 (run 'tnew [0]) 4 7]) 2 3]) 4 1])
   _ (each [0 2 4 5 9] (k \ (gd (vof 0 ['tpeep 'nat T k 0]) = run 'tpeep [0 (lt 0) k 0] || scare 'boxgen-bridge ['tpeep k])))
   _ (each [0 2 4 5 9] (k \ (law 'add [k 3] [k 3], law 'niszero [k] [k], law 'npred [k] [k],
                             law 'nateqb [k 4] [k 4], law 'natgtb [k 4] [k 4])))
   _ (law 'lfoldl ['nat 'nat '(lam a (lam x (add (add a a) x))) 1 L] [0 0 (a \ x \ a + a + x) 1 nL])
   _ (law 'lmap ['nat 'nat '(lam x (succ x)) L] [0 0 (x \ x + 1) nL])
   _ (each [0 3 4 9] (k \ (law 'lfilter ['nat ['lam 'x ['natgtb 'x k]] L] [0 (x \ x > k) nL],
                          law 'lany ['nat ['lam 'x ['nateqb 'x k]] L] [0 (x \ x == k) nL])))
   _ (each [0 3 4 9] (k \ law 'lall ['nat ['lam 'x ['natgtb 'x k]] L] [0 (x \ x > k) nL]))
   _ (law 'lnull ['nat L] [0 nL])
   _ (law 'lnull ['nat '(lnil nat)] [0 ()])
   _ (law 'lreverse ['nat L] [0 nL])
   _ (law 'lcat ['nat L M] [0 nL nM])
 (test 1))

; a pin that meets a tablet read again is refused
(: (try r) (trap (_ \ (boxgen-tabok boxgen-bx [['r r]], 'ok)) 0 (a \ b \ a))
   (fold b) ['\ 'l ['foldl ['\ 't 'x b] '(bxg-tnew 0) 'l]]
 (test ('ok = try (fold '(pin t x (+ (peep t x 0) 1)))) ('ok = try (fold '(? (peep t x 0) t (pin t x 1))))
       (all (b \ 'boxgen-tablet = try (fold b)) '((: u (pin t x 1) (peep t x 0)) (pin t x (\ y (peep t y 0)))
                                                  (. t (pin t x 1)) (pin t x t) (pin (pin t x 1) x 2)))
       ('boxgen-tablet = try '(\ l (: s (bxg-tnew 0) (pin s 1 2))))))

; the laid rows answer as the spec on seeded lets, names numbered as prel.l's bxin numbers them
(: (ag-in prs) (: nm (map cap prs)
     ix ((: (go l i t) (atom? l ? t (go >l (i + 1) (peep t <l 0 ? t (pin t <l i))))) nm 1 (tablet 0))
     (num v) (v == '_ ? 0 (peep ix v 0))
   (map (r \ (num (r 0) . ((r 1 ? 1 0) . map (d \ num <d . (>d ? 1 0)) (r 2)))) prs))
   gen (ev (': . (catmap 1 (boxgen boxgen-bx) + [('list . map (boxgen-nom boxgen-bx) (boxgen-bx 1))])))
   hq (lof 'bxhoistq)
   (out rs v) (: nm (map cap rs) (map (k \ nm (k - 1)) v))
   ls (bx-gen 11 400)
 (test (all (rs \ out rs (gen 0 (ag-in rs)) = bx-laid rs && out rs (gen 1 (ag-in rs)) = bx-dec (hq (bx-enc rs))) ls)))

; the laid factoring answers as the model: ok or not, and its [a b] spans, on every table of
; spans over up to 3 bytes and on pseudo-random ones over 4 to 6
(: mf (ev (': . (catmap 1 (boxgen boxgen-mf) + ['mfg-mfac])))
   (spans l) (l @ ('na ('na ('na ('nv 'lcons) _) ('chain a b)) r) ([a b] . spans r) ())
   (uhit t) ['lam 'a ['lam 'b (foldr (p \ e \ ['orb ['andb ['nateqb 'a (p 0)] ['nateqb 'b (p 1)]] e]) 'false t)]]
   (lhit t) (a \ b \ (any (p \ p = [a b]) t ? 1 0))
   (agree n t) (: u (vof 0 ['mfac (uhit t) n]) l (mf (lhit t) n)
                ((u 1 == 'true ? 1 0) == <l && spans (u 2) = map (s \ [<s >s]) >l))
   (pairs n) (catmap (a \ map (b \ [a (b + 1)]) (filter (b \ b >= a) (jot n))) (jot n))
   (subsets l) (atom? l ? [()] (: r (subsets >l) (r + map (s \ <l . s) r)))
   small (catmap (n \ map (t \ [n t]) (subsets (pairs n))) (jot 4))
   (nx x) ((x * 1103515245 + 12345) % 2147483648)
   (draw x k acc) (k == 0 ? acc
                    (: y (nx x) n (4 + (y // 65536) % 3)
                       (spans x m a) (m == 0 ? [x a] (: p (nx x) q (nx p) b (1 + (q // 65536) % n)
                                                     (spans q (m - 1) ([((p // 65536) % b) b] . a))))
                       r (spans y (1 + (y // 4096) % 7) ())
                     (draw (r 0) (k - 1) ([n (r 1)] . acc))))
   cs (small + draw 11 150 ())
 (test (all (c \ agree (c 0) (c 1)) cs) (any (c \ <(mf (lhit (c 1)) (c 0)) == 1 && c 0 > 3) cs)))

; prel.l's tree over the laid dag answers as its flat chain, the first clause whose tests and
; guards hold, under every truth of the tests that keeps their exclusions, on pseudo-random
; clause sets; and it does ask tests in a tree where that is smaller
(: B (filter (f \ two? f && <f == ': && <>f == 'gone) (reads (open "src/boot/prel.l" "r")) @ [b] b ())
   (prs bs) (atom? bs || atom? >bs ? () ([<bs <>bs] . prs >>bs))
   (key r) (two? <r ? <<r <r)
   (pd? k) (show k @ ("pdg-" + _) 1 0)
   rows (filter (r \ memq (key r) '(same? cost kon? eqk? two1? excl? pand tree) || pd? (key r)) (prs >B))
   tree (ev (': . catmap 1 rows + ['tree]))
   ; tests name their heads by value, as @ lays them
   pool (map (t \ (<t @ '= ((=) . >t) 'two? (two? . >t) t)) '((= 'a x) (= 'b x) (= () x) (two? x) (= 'a y) (two? y) (p x) (q y)))
   xs [[0 1] [0 2] [1 2] [0 3] [1 3] [2 3] [4 5]]
   (bit n i) (n // (i 2) % 2)
   (keeps r) (all (p \ !(bit r (p 0) && bit r (p 1))) xs)
   rhos (filter keeps ^256)
   (pos t) ((: (go i) (i == #pool ? -1 (pool i = t ? i (go (i + 1)))) go) 0)
   (ev1 f r g) (? (f == 'E) 0
                  (two? f && <f == '?) ((: (go a) (atom? >a ? (ev1 <a r g) (ev1 <a r g ? (ev1 <>a r g) (go >>a)))) >f)
                  (two? f && <f == '&&) (all (t \ ev1 t r g) >f)
                  (two? f && <f == 'b) (f 1 + 1)
                  (two? f && <f == 'g) (bit g (f 1))
                  (f == 1) 1
                  (bit r (pos f)))
   (flat cs r g) ((: (go i l) (atom? l ? 0 (all (t \ bit r (pos t)) <<l && (two? (<l 2) ? (bit g i) 1) ? (i + 1) (go (i + 1) >l))) go) 0 cs)
   (nx x) ((x * 1103515245 + 12345) % 2147483648)
   (pick x n) ((x // 65536) % n)
   (draw x k acc) (k == 0 ? acc
                    (: y (nx x) n (1 + pick y 5)
                       (cls x i a) (i == n ? [x (rev a)]
                                    (: p (nx x) q (nx p) w (nx q) m (pick p 4)
                                       ts ((: (tk z j l) (j == 0 ? l (: z2 (nx z) t (pool (pick z2 8)) (tk z2 (j - 1) (memq t l ? l (t . l))))) tk) q m ())
                                     (cls w (i + 1) ([ts ['b i] (pick w 3 == 0 ? [['g i]] ())] . a))))
                       r (cls y 0 ())
                     (draw (r 0) (k - 1) (r 1 . acc))))
   cs (draw 7 300 ())
   (agree c) (: t (tree c 'E) (all (r \ all (g \ ev1 t r g == flat c r g) ^32) rhos))
 (test (all agree cs) (any (c \ (: t (tree c 'E) (two? t && <t == '? && #t == 4 && two? (c 0 0)))) cs)))

; prel.l's cost counts a form's nodes, an (&& ..) beside them what its lowering adds
(: B (filter (f \ two? f && <f == ': && <>f == 'gone) (reads (open "src/boot/prel.l" "r")) @ [b] b ())
   (prs bs) (atom? bs || atom? >bs ? () ([<bs <>bs] . prs >>bs))
   cost (ev (': . catmap 1 (filter (r \ two? <r && <<r == 'cost) (prs >B)) + ['cost]))
 (test (1 = cost 'a) (4 = cost '(a b c)) (8 = cost '(&& a b)) (17 = cost '(? (&& a b c) x y))))
