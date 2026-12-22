; lin: tail B, an allocator of our own over a frame's lo forms. (tailB row fs) answers them
; over registers, or 'bad, or 'back, or 'spill where the pool runs out. row is the target's, its
; 'pool the registers to hand out; any other name in a register's place is a vreg.
; one walk from the end gives each form's live names, exact while every branch goes forward: a
; branch to a label not yet met is 'back, and a vreg live into a cdef or a form unknown here 'bad.
; a def keeps the names live past it, but a mov's source. names then take registers in order of
; first def, a mov's other side first: none that a name live past one of its defs holds, none
; defined while it is live. a mov left with one register on both sides is dropped. a register
; outside the pool rides no live set: nothing can take it
(module 'glaze2
(: ; a form's bytes at most, on a row whose branches come short ('near, their reach): by op and
   ; immediate width, never under what the assembler lays; an op unknown here spans no short branch
   (g2ub f) (: (im k) (? (nom? k) 0 (-128 <= k && k <= 127) 1 4)
     (<f @ 'label 0  'cdef 0  'cuse 0  'mov 3  'br 6  'jmp 5  'la 7  'ret 3
           'li (: k (f 2) (-2147483648 <= k && k <= 2147483647 ? 7 10))
           ('ld || 'lea) (4 + im (f 3))  'st (4 + im (f 2))
           'cmp (3 + im (f 2))
           ('add || 'sub || 'and || 'xor) (7 + im (f 3))  'sar 5
           _ 1000))
   ; a forward branch whose label is within reach by those bounds is laid short
   (g2near n fs) (: at {}
     ; each form's end by the bounds, a label's place kept on the way
     (go l p) (? (atom? l) () (: f <l q (p + g2ub f) (<f == 'label ? (pin at (f 1) p) 0, q . go >l q)))
     (mk l qs) (? (atom? l) () (: f <l q <qs
       ((f @ ['br c L] (: d (peep at L -1) (q <= d && d - q <= n ? ['br8 c L] f))
              ['jmp L] (: d (peep at L -1) (q <= d && d - q <= n ? ['jmp8 L] f))
              _ f) . mk >l >qs)))
     (mk fs (go fs 0)))
   tailB (:
   (del x l) (? (atom? l) () (<l = x) >l (<l . del x >l))
   (add1 l x) (elem x l ? l (x . l))
   (first l no) (? (atom? l) () (elem <l no) (first >l no) <l)
   (tailB row fs) (:
     pool (row 'pool)
     P (foldl (t \ r \ pin t r 1) {} (pool + row 'keep + [(row 'g) (row 'ip) (row 'hp) (row 'sp) (row 'tmp)]))
     ; defs: a vreg's live sets, one a def. ban: the registers defined while it is live. twice: the
     ; vregs with more than one def that are defined while it is live
     defs {} pref {} ban {} twice {} labs {} col {} st {'ord () 'bad 0 'spill 0}
     (vr? x) (P x = ())
     (push t k x) (pin t k (x . peep t k ()))
     (bad why) (pin st 'bad why, ())
     ; ..but to a label a loop form past the jump declares, with the names live into it
     loops {}
     (at L) (peep labs L 0 @ 0 (peep loops L 0 @ 0 (bad 'back) x x) x x)
     (inside l m) (all id (map (x \ !(vr? x) || elem x m) l))
     (def d live) (vr? d ? (: o (peep defs d ()) (pin defs d (live . o), (two? o && atom? >o ? (push st 'multi d) 0), push st 'ord d))
                           (each live (x \ (vr? x ? (push ban x d) 0))))
     (pf a b) (vr? a ? (push pref a b) 0)
     ; a form and the names live past it -> the names live into it
     (hld f live) (: d (f 1) (def d live, add1 (del d live) (f 2)))
     (hli f live) (: d (f 1) (def d live, del d live))
     (hop f live) (: d (f 1) x (f 3) l (add1 (del d live) (f 2))
                     (def d (nom? x ? (add1 live x) live), (nom? x ? (add1 l x) l)))
     H (pins {}
        'label (f \ live \ (peep loops (f 1) 0 @ 0 0 m (inside live m ? 0 (bad 'back)), pin labs (f 1) live, live))
        'loop (f \ live \ (pin loops (f 1) >>f, live))
        'jmp (f \ live \ at (f 1))
        'br (f \ live \ foldl add1 live (at (f 2)))
        'ret (f \ live \ ())
        'cdef (f \ live \ ((any vr? live ? (bad 'bad) 0), foldl (l \ r \ del r l) live >f))
        'cuse (f \ live \ foldl add1 live (filter (r \ elem r pool) >f))
        'mov (f \ live \ (: d (f 1) s (f 2) (def d (del s live), pf d s, pf s d, add1 (del d live) s)))
        'ld hld 'lea hld 'li hli 'la hli 'add hop 'sub hop 'and hop 'xor hop
        'sar (f \ live \ (: d (f 1) (def d live, add1 live d)))
        ; a product and its flag, the flag and the scratch apart from the rest; a quotient or a remainder, which costs x64 its r0
        'mulf (f \ live \ (: d (f 1) o (f 2) a (f 3) b (f 4) t (f 5) ab (add1 (add1 live a) b)
                 (def t (add1 (add1 ab d) o), def o (add1 ab d), def d (add1 live o), add1 (add1 (del t (del o (del d live))) a) b)))
        'div (f \ live \ (: d (f 1) a (f 2) b (f 3) (def 'r0 (del d live), def d live, add1 (add1 (del d live) a) b)))
        'rem (f \ live \ (: d (f 1) a (f 2) b (f 3) t (f 4) ab (add1 (add1 live a) b)
                 (def 'r0 (del d live), def t ab, def d live, add1 (add1 (del t (del d live)) a) b)))
        'st (f \ live \ add1 (add1 live (f 1)) (f 3))
        'cmp (f \ live \ (: x (f 2) l (add1 live (f 1)) (nom? x ? (add1 l x) l))))
     (go l live) (? (atom? l) live (: h (H <<l) (h = () ? (bad 'bad, go >l live) (go >l (h <l live)))))
     (reg x) (peep col x x)
     (used l a) (? (atom? l) a (used >l (peep col <l <l . a)))
     (useds ls a) (? (atom? ls) a (useds >ls (used <ls a)))
     (paint v) (col v != () ? 0
       (: no (useds (defs v) (used (peep twice v ()) (peep ban v ())))
          r (first (filter (r \ elem r pool) (map reg (peep pref v ())) + pool) no)
          (r = () ? (pin st 'spill 1) (pin col v r))))
     (put x) (nom? x ? (peep col x x) x)
     _ (go (rev fs) ())
     _ (each (peep st 'multi ()) (d \ each (defs d) (l \ each l (x \ (x != d && vr? x ? (push twice x d) 0)))))
     _ (each (st 'ord) paint)
     (? (st 'bad != 0) (st 'bad) (st 'spill = 1) 'spill
        (: (puts l) (? (atom? l) () (put <l . puts >l))
           (emit l) (? (atom? l) () (: f <l h <f r (emit >l)
             (? (h = 'cdef || h = 'cuse || h = 'loop) r
                (: g (h . puts >f)
                   (? (h = 'mov && g 1 = g 2) r
                      (h = 'mulf) (: L (mint 0) o (g 2) (['li o 1] . ['mulo (g 1) (g 3) (g 4) (g 5) L] . ['li o 0] . ['label L] . r))
                      (g . r))))))
           out (emit fs)
           (row 'near @ () out n (g2near n out)))))
   tailB))
)
