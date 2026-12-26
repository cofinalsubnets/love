; test/uulevel.l -- uu's universe levels: each use of a name carries its own, and two uses are one only
; where the levels its value shows are equal. each refusal has its accepted twin
(: uu (cite 'uu) univ (uu 'univ) rejects (uu 'rejects) level-was (univ 1)
   (yes th) ('accepted = rejects th) (no th) ('rejected = rejects th))
(hear (p \ e \ peep (uu 'HELPC) () 0 @ h (h ? (h p e) 0)))

; a transparent name: UU a level up holds it, never its own
(test
 (yes (z \ defn lv-u UU UU))
 (yes (z \ defn lv-up lv-u lv-u))
 (no (z \ defn lv-self (UU 0) (UU 0)))
 (no (z \ defn lv-under (UU 0) (the UU UU))))

; a sealed proof and an axiom of (total2 X UU (paths UU X UU)): at 0 its first part is UU 0, at 1 it is
; UU 1, and the two are not one
(test
 (yes (z \ defq lv-q (total2 X UU (paths UU X UU)) (tpair UU (idpath UU))))
 (yes (z \ defn lv-q0 (paths (UU 2) (pr1 lv-q) (UU 0)) (pr2 lv-q)))
 (yes (z \ defn lv-q1 (paths (UU 2) (pr1 lv-q) (UU 1)) (pr2 lv-q)))
 (no (z \ defn lv-q01 (paths (UU 2) (UU 0) (UU 1)) (paths_rect (lam y e (paths (UU 2) y (UU 1))) lv-q1 lv-q0)))
 (yes (z \ axm lv-a (total2 X UU (paths UU X UU))))
 (yes (z \ defn lv-a0 (paths (UU 2) (pr1 lv-a) (UU 0)) (pr2 lv-a)))
 (yes (z \ defn lv-a1 (paths (UU 2) (pr1 lv-a) (UU 1)) (pr2 lv-a)))
 (no (z \ defn lv-a01 (paths (UU 2) (UU 0) (UU 1)) (paths_rect (lam y e (paths (UU 2) y (UU 1))) lv-a1 lv-a0))))

; a family landing at UU holds the level: its constructor at 1 is no proof about 0
(test
 (yes (z \ defind lvf () (i (UU 5)) (lvmk () (lvf UU))))
 (yes (z \ defn lv-f0 (lvf (UU 0)) lvmk))
 (yes (z \ defn lv-f1 (lvf (UU 1)) lvmk))
 (yes (z \ defn lv-is0 (pi i (UU 5) t (lvf i) (paths (UU 5) i (UU 0))) (lvf_rect (lam i t (paths (UU 5) i (UU 0))) (idpath (UU 0)))))
 (no (z \ defn lv-f01 (paths (UU 5) (UU 1) (UU 0)) (lv-is0 (UU 1) lv-f1)))
 ; and still computes
 (yes (z \ defn lv-f00 (paths (paths (UU 5) (UU 0) (UU 0)) (lv-is0 (UU 0) lv-f0) (idpath (UU 0))) (idpath (idpath (UU 0))))))

; a hypothesis is had at the index its field lands at, UU at the constructor's level
(test
 (yes (z \ defind lvr () (i (UU 5)) (lvr0 () (lvr nat)) (lvr1 (x (lvr UU)) (lvr nat))))
 (yes (z \ defn lv-ix (pi i (UU 5) t (lvr i) (UU 5)) (lvr_rect (lam i t (UU 5)) nat (lam x h h))))
 (yes (z \ defn lv-at (pi P (pi i (UU 5) t (lvr i) UU) a (P nat lvr0) b (pi x (lvr (UU 3)) h (P (UU 3) x) (P nat (lvr1 x)))
                      x (lvr (UU 3)) (P nat (lvr1 x)))
                 (lam P a b x (lvr_rect P a b nat (lvr1 x)))))
 (yes (z \ defn lv-at3 (pi P (pi i (UU 5) t (lvr i) UU) a (P nat lvr0) b (pi x (lvr (UU 3)) h (P (UU 3) x) (P nat (lvr1 x)))
                         x (lvr (UU 3)) (paths (P nat (lvr1 x)) (lvr_rect P a b nat (lvr1 x)) (b x (lvr_rect P a b (UU 3) x))))
                  (lam P a b x (idpath (b x (lvr_rect P a b (UU 3) x)))))))

; one whose fields show no level is one family at every size; one that is refused leaves its names
(test
 (yes (z \ defind lvl (A UU) () (lvnl () (lvl A)) (lvcn (a A l (lvl A)) (lvl A))))
 (yes (z \ defn lv-ln (lvl nat) (lvcn nat 1 (lvnl nat))))
 (yes (z \ defn lv-lu (lvl UU) (lvcn UU nat (lvnl UU))))
 (no (z \ defind lvbad () () (lvbad1 (x (zero zero)) lvbad)))
 (yes (z \ defn lvbad nat zero)))

; a level laid in an argument takes its least value, and the value shows the level it follows
(test
 (yes (z \ defn lv-id (pi X (UU 10) x X X) (lam X x x)))
 (yes (z \ defn lv-arg (pi A UU (UU 9)) (lam A (lv-id (UU 9) (total2 X UU (pi x X A))))))
 (yes (z \ defn lv-wrap (UU 9) (lv-id (UU 9) lv-u)))
 (yes (z \ defn lv-wrap0 (paths (UU 9) (lv-id (UU 9) (UU 0)) (UU 0)) (idpath (UU 0))))
 (no (z \ defn lv-wrap01 (paths (UU 9) (lv-id (UU 9) (UU 0)) (UU 1)) (idpath (UU 1)))))

; one forced to a constant is that constant wherever the name is read: here UU holds UU 2, so it is UU 3
(test
 (yes (z \ defn lv-pin (total2 X (UU 8) X) (lv-id (total2 X (UU 8) X) (tpair UU (UU 2)))))
 (yes (z \ defn lv-pin3 (UU 3) (pr2 lv-pin)))
 (no (z \ defn lv-pin0 (UU 0) (pr2 lv-pin)))
 (yes (z \ defn lv-via (total2 X (UU 8) X) lv-pin))
 (no (z \ defn lv-via0 (UU 0) (pr2 lv-via)))
 (yes (z \ defq lv-sees (paths (UU 8) (pr1 lv-via) (UU 3)) (idpath (UU 3))))
 (no (z \ defq lv-seen (paths (UU 8) (pr1 lv-via) (UU 0)) (idpath (UU 0)))))

; a name checked with levels off proves nothing with them on
(test
 (: _ (univ 0) _ (defn lv-off UU UU) _ (univ 1) (no (z \ defn lv-on UU lv-off))))

; the girard canary of test/uu.l, its definitions renamed and checked with levels on: every piece passes, a
; collection of small orders being a large one, but the step that needs one of them to hold itself
(test
 (open "test/uu.l" "r" @ q
  (hot? q ?
   (: (from l) (l @ ([': 'canary-univ _] . r) r (_ . r) (from r) ())
      ds (filter (d \ two? d && two? (memq <d '(defn defq elq))) (from (reads q)  @ ((_ . r) . _) r))
      on (foldl (t \ d \ pin t (d 1) (intern "lv-\(d 1)")) {} ds)
      (ren t) (? (two? t) (ren <t . ren >t) (nom? t) (peep on t t) t)
      (go ds) (ds @ ([k n T t] . r) (rejects (_ \ (uu k) (ren n) (ren T) (ren t)) = 'accepted ? (go r) [n #r]) 'all)
    (close q, go ds = '(the_world_explodes 1)))
   1)))
(hear test-strict)
(univ level-was)
