; test/uusound.l -- a `:` run as uu terms: rows in order, one slot per name, a read before its
; row has filled the slot takes the outer binding, missing when there is none; closures capture
; slots. test/host/uusound.l holds the laid run to love's own and checks that a name read
; empty is one boxset boxes
(test
 (defind tm () () (tvar (n nat) tm) (tnum () tm) (tlam (x nat b tm) tm) (tapp (f tm a tm) tm)
   (tlet (r tm) tm) (trow (n nat v tm r tm) tm) (tend (b tm) tm))
 ; a binding: a name and its slot
 (defn sbind UU (total2 n nat nat))
 (defind vl () () (vnum (b bool) vl) (vclo (e (list sbind) x nat b tm) vl))
 (defind slot () () (sempty () slot) (souter (l nat) slot) (sfull (v vl) slot))
 (defind res () () (rok (v vl s (list slot)) res) (rmiss (n nat) res) (rfuel () res))
 (defn rbind (pi r res k (pi v vl s (list slot) res) res)
   (lam r k (res_rect (lam q res) (lam v s (k v s)) (lam n (rmiss n)) rfuel r)))
 ; a name's slot plus one, 0 when unbound
 (defn elook (pi e (list sbind) n nat nat)
   (lam e n (lrec sbind (lam q nat) 0 (lam p t ih (bool_rect (lam q nat) (succ (pr2 p)) ih (nateqb n (pr1 p)))) e)))
 (defn sget (pi s (list slot) l nat slot)
   (lam s l (lrec slot (lam q (pi l nat slot)) (lam l sempty)
     (lam x t ih (lam l (nat_rect (lam q slot) x (lam j r (ih j)) l))) s l)))
 (defn sset (pi s (list slot) l nat w slot (list slot))
   (lam s l w (lrec slot (lam q (pi l nat (list slot))) (lam l (lnil slot))
     (lam x t ih (lam l (nat_rect (lam q (list slot)) (lcons slot w t) (lam j r (lcons slot x (ih j))) l))) s l)))
 (defn snew (pi s (list slot) w slot (list slot)) (lam s w (lcat slot s (lcons slot w (lnil slot)))))
 ; a slot's value, through the outer slots it starts from
 (defn rdl (pi k nat s (list slot) n nat l nat res)
   (lam k (nat_rect (lam q (pi s (list slot) n nat l nat res)) (lam s n l rfuel)
     (lam j go (lam s n l (slot_rect (lam q res) (rmiss n) (lam m (go s n m)) (lam v (rok v s)) (sget s l))))
     k)))
 (defn rnames (pi r tm (list nat))
   (lam r (tm_rect (lam q (list nat)) (lam n (lnil nat)) (lnil nat) (lam x b B (lnil nat))
     (lam f F a A (lnil nat)) (lam r R (lnil nat)) (lam n v V r R (lcons nat n R)) (lam b B (lnil nat)) r)))
 ; entering a `:`: a slot per name, bound twice or not, starting from the outer binding
 (defn lenter (pi e0 (list sbind) e (list sbind) s (list slot) seen (list nat) ns (list nat)
               (total2 e2 (list sbind) (list slot)))
   (lam e0 e s seen ns
     (lrec nat (lam q (pi e (list sbind) s (list slot) seen (list nat) (total2 e2 (list sbind) (list slot))))
       (lam e s seen (tpair e s))
       (lam n t ih (lam e s seen
         (bool_rect (lam q (total2 e2 (list sbind) (list slot)))
           (ih e s seen)
           (ih (lcons sbind (tpair n (llen slot s)) e)
               (snew s (nat_rect (lam q slot) sempty (lam l r (souter l)) (elook e0 n)))
               (lcons nat n seen))
           (lmem n seen))))
       ns e s seen)))
 ; a call: the parameter a new slot, the body in the closure's bindings. a number is 0 or 1,
 ; and applied it is love's power: (0 x) is 1, (1 x) is x
 (defn scall (pi go (pi s (list slot) e (list sbind) t tm res) vf vl va vl s2 (list slot) res)
   (lam go vf va s2 (vl_rect (lam q res) (lam b (bool_rect (lam q res) (rok va s2) (rok (vnum true) s2) b))
     (lam e2 x b (go (snew s2 (sfull va)) (lcons sbind (tpair x (llen slot s2)) e2) b)) vf)))
 ; the run, on fuel; o says which of an application's parts runs first
 (defn srun (pi o bool k nat s (list slot) e (list sbind) t tm res)
   (lam o k (nat_rect (lam q (pi s (list slot) e (list sbind) t tm res))
     (lam s e t rfuel)
     (lam j go (lam s e t (tm_rect (lam q res)
       (lam n (nat_rect (lam q res) (rmiss n) (lam l r (rdl (succ (llen slot s)) s n l)) (elook e n)))
       (rok (vnum false) s)
       (lam x b B (rok (vclo e x b) s))
       (lam f F a A (bool_rect (lam q res)
         (rbind (go s e f) (lam vf s1 (rbind (go s1 e a) (lam va s2 (scall go vf va s2)))))
         (rbind (go s e a) (lam va s1 (rbind (go s1 e f) (lam vf s2 (scall go vf va s2)))))
         o))
       (lam r R (let p (lenter e e s (lnil nat) (rnames r)) (go (pr2 p) (pr1 p) r)))
       (lam n v V r R (rbind (go s e v) (lam w s1 (go (sset s1 (npred (elook e n)) (sfull w)) e r))))
       (lam b B (go s e b))
       t)))
     k)))
 (defn sdrun (pi o bool k nat t tm res) (lam o k t (srun o k (lnil slot) (lnil sbind) t))))

; --- forms to and from love ---
(: sd-syms '(qa qb qc qf qg qx qy)
   (sd-num s) (: (go l i) (? (atom? l) (scare 'sd-sym s) (<l == s) i (go >l (i + 1))) (go sd-syms 0))
   ; a form as the laid term: a name, 0, (\ x b), (f a), (: n v .. b)
   (sd-rows l) (atom? >l ? ['in 'tend (sd-val <l)] ['in 'trow (sd-num <l) (sd-val <>l) (sd-rows >>l)])
   (sd-val f) (? (nom? f) ['in 'tvar (sd-num f)]
                 (atom? f) ['in 'tnum]
                 (<f == '\) ['in 'tlam (sd-num <>f) (sd-val <>>f)]
                 (<f == ':) ['in 'tlet (sd-rows >f)]
                 ['in 'tapp (sd-val <f) (sd-val <>f)])
   sd-run ((cite 'uu) 'lof 'sdrun)
   ; the laid run: (ok 0), (ok 1), (ok fn), (missing name), or fuel
   (sd-laid o f) ((sd-run (o ? 'true 'false) 300 (sd-val f)) @
                  ('in 'rok ('in 'vnum b) _) ['ok (b == 'true ? 1 0)] ('in 'rok _ _) ['ok 'fn]
                  ('in 'rmiss n) ['missing (sd-syms n)] 'fuel)
   ; love's own: the same, or another scare
   (sd-love f) (trap (_ \ (: v (ev f) ['ok (charm? v ? v 'fn)])) 0
                     (a \ b \ (a == 'missing ? ['missing b] ['scare a b]))))

(test
 ; a row reads a later row's name: missing; after its row, the value
 (['ok 0] = sd-laid 1 '(: qa 0 qb qa qb))
 (['missing 'qa] = sd-laid 1 '(: qb qa qa 0 qb))
 ; a closure reads its slot when called, not when made
 (['ok 0] = sd-laid 1 '(: qf (\ qx qa) qa 0 (qf 0)))
 (['missing 'qa] = sd-laid 1 '(: qf (\ qx qa) qb (qf 0) qa 0 qb))
 ; an inner `:` read before its row takes the outer binding
 (['ok 0] = sd-laid 1 '(: qa 0 qb (: qc qa qa (\ qx qx) qc) qb))
 ; a name bound twice is one slot: the second row reads the first's value
 (['ok 1] = sd-laid 1 '(: qa 0 qa (qa 0) qa))
 ; a parameter shadows
 (['ok 0] = sd-laid 1 '(: qb (\ qa qa) (qb 0))))

; --- love's own `:` and boxset, against the laid run on seeded random lets; called by
; test/host/uusound.l with test/uuearly.l's source readers ---
(: (sd-gen seed n)
   (: (nx x) ((x * 1103515245 + 12345) % 2147483648)
      (r x k) ((x // 65536) % k)
      (sym x) (sd-syms (r x 5))
      (rowsg x d m a) (m == 0 ? [x a] (: y (nx x) (form y d @ [w f] (rowsg w d (m - 1) (a + [(sym y) f])))))
      (letf x d) (rowsg x d (1 + r x 3) () @ [w rs] (form w d @ [u b] [u (': . rs + [b])]))
      (form x d) (: y (nx x) k (d == 0 ? (r y 3) (r y 6)) z (nx y)
                  (? (k < 2) [y (sym z)]
                     (k == 2) [y 0]
                     (k == 3) (form z (d - 1) @ [w b] [w ['\ (sym y) b]])
                     (k == 4) (form z (d - 1) @ [w f] (form w (d - 1) @ [u a] [u [f a]]))
                     (letf z (d - 1))))
      (gen x m a) (m == 0 ? a (: y (nx x) (letf y 3 @ [w f] (gen w (m - 1) (f . a)))))
      ; flat lets whose closures read and call their siblings, the body reading every name
      (arg x lam) (: k (r x 3) (? (k == 0) 0 (k == 1 || !lam) (sym (nx x)) 'qx))
      (val x) (: y (nx x) z (nx y) k (r x 5)
                (? (k == 0) 0 (k == 1) (sym y)
                   (k == 2) ['\ 'qx (arg z 1)]
                   (k == 3) [(sym y) (arg z 0)]
                   ['\ 'qx [(sym y) (arg z 1)]]))
      (flat x m rs) (m == 0 ? [x rs] (: y (nx x) (flat (nx y) (m - 1) (rs + [(sym y) (val y)]))))
      (flet x) (flat x (2 + r x 3) () @ [w rs] [w (': . rs + [(foldr (v \ b \ [[0 v] b]) 0 (er-hs rs))])])
      (gen2 x m a) (m == 0 ? a (: y (nx x) (flet y @ [w f] (gen2 w (m - 1) (f . a)))))
    (gen seed n () + gen2 seed n ()))
   (sd-diff n)
   (: (src f) (reads (open f "r"))
      (nomac f) (? (f == 'macros) '(\ k 0) (two? f) (map nomac f) f)
      B (er-fns (nomac (src "src/love/boot/prel.l")) '(boxset breads bpr lambp dsug lp ln) '(boxset breads bpr))
      (boxes f) (: prs <(B 2 >f) (B 0 prs (B 1 prs)))
      ls (sd-gen 5 n)
      ; both orders end within the fuel, so love's run ends too
      run (filter (f \ sd-laid 1 f != 'fuel && sd-laid 0 f != 'fuel) ls)
      ; love may drop a dead read that would scare, so where the run misses love may not
      (agree f) (: v (sd-love f) m (sd-laid 1 f)
                  (<m == 'missing ? (<v != 'scare) (v = m || v = sd-laid 0 f)))
      bad (filter (f \ !(agree f)) run)
      ; a top name read empty, rebound nowhere inside, is one boxset boxes
      (law f) (: m (sd-laid 1 f) (<m == 'missing && (: v (m 1) ((elem v (er-hs >f)) && !(er-in v f))) ? [(m 1)] ()))
      checked (filter (f \ two? (law f)) run)
      lawbad (filter (f \ !(elem <(law f) (boxes f))) checked)
     ['uusound #ls #run #bad #checked #lawbad]))
