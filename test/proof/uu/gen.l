; prel.l's generated boxset is a fresh laying of test/uubox.l's decision, and each bridged
; name's laid source answers as the kernel does on its uu definition
(: ls (lines (slurp (open "src/love/boot/prel.l" "r")))
   c (boxgen-cut ls)
 (test (c 1 = boxgen-lines (boxgen 0))))

(: (gd t) (t @ 'true 1 'false 0
               ('na ('nv 'lnil) _) ()
               ('na ('na ('na ('nv 'lcons) _) x) r) (gd x . gd r)
               ('chain a b) (gd a . gd b)
               t)
   (run n as) (foldl (f \ a \ f a) (ev (boxgen-src n)) as)
   (law n ua na) (gd (vof 0 (n . ua)) = run n na || scare 'boxgen-bridge (n . ua))
   L '(lcons nat 4 (lcons nat 2 (lcons nat 4 (lcons nat 9 (lnil nat)))))   nL [4 2 4 9]
   M '(lcons nat 3 (lcons nat 7 (lnil nat)))                                nM [3 7]
   P '(lcons (total2 n nat nat) (tpair 4 7) (lcons (total2 n nat nat) (tpair 2 3)
       (lcons (total2 n nat nat) (tpair 4 1) (lnil (total2 n nat nat)))))   nP [(4 . 7) (2 . 3) (4 . 1)]
   Q '(lcons (total2 n nat (list nat)) (tpair 2 (lcons nat 5 (lnil nat)))
       (lcons (total2 n nat (list nat)) (tpair 3 (lcons nat 6 (lnil nat)))
       (lcons (total2 n nat (list nat)) (tpair 2 (lcons nat 7 (lcons nat 8 (lnil nat))))
       (lnil (total2 n nat (list nat))))))                                   nQ '((2 5) (3 6) (2 7 8))
   _ (each [0 2 4 5 9] (k \ (law 'lkfst ['nat 0 P k] [0 0 nP k], law 'lkcnt [L k] [nL k], law 'lkpos [L k] [nL k],
                             law 'lkmem [L k] [nL k], law 'lkcat ['nat Q k] [0 nQ k],
                             law 'add [k 3] [k 3], law 'niszero [k] [k], law 'npred [k] [k],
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

; the laid rows answer as the spec on seeded lets, names numbered as prel.l's bxin numbers them
(: (ag-in prs) (: nm (map cap prs)
     ix ((: (go l i t) (atom? l ? t (go >l (i + 1) (peep t <l 0 ? t (pin t <l i))))) nm 1 (tablet 0))
     (num v) (v == '_ ? 0 (peep ix v 0))
   (map (r \ (num (r 0) . ((r 1 ? 1 0) . map (d \ num <d . (>d ? 1 0)) (r 2)))) prs))
   gen (ev (': . (catmap 1 (boxgen 0) + [('list . map boxgen-nom boxgen-roots)])))
   hq (lof 'bxhoistq)
   (out rs v) (: nm (map cap rs) (map (k \ nm (k - 1)) v))
   ls (bx-gen 11 400)
 (test (all (rs \ out rs (gen 0 (ag-in rs)) = bx-laid rs && out rs (gen 1 (ag-in rs)) = bx-dec (hq (bx-enc rs))) ls)))
