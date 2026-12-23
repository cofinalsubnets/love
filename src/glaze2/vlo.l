; vlo: core -> lo.l's forms over vregs, every value a tagged word. stage 1's generic lowering:
; every node goes through its primitive's own value, nothing declines. the frame and the call
; protocol are the v forms', which a tail lays; vlo names no register and no tag. a vreg or a
; label is a mint, which a tail maps to its own
;   (vparam d i) (vcap d i) (vconst d k) (vimm d n) (vlate d n) (vself d) (vcall d f as) (vtail f as) (vtruth d x)
;   (vclos d i cs) (vcapset c i x) (vdef n x) (vret x), (vop d v n f as) a primitive at its arity,
;   v its value (a frame keys on v, n only names it) and f a vreg holding it for the slow call,
;   and lo.l's (mov d x) (cmp x 0) (br eq L)
;   (jmp L) (label L). k indexes the pool, i the inner lambdas, both in the answer; a () in
;   vclos's captures is a letrec sibling's, which a vcapset fills once the sibling is made.
;   the answer: fs, k, l, and np nc, the params and captures as the callee takes them.
; it rides the glaze's baked text, so its guts are cited before the boot's mop
(module 'glaze2
; vcore: a form's core, as the hook and the laws take it
(: vcore (: lo ((cite 'guts) 'ev-lower)  cres ((cite 'guts) 'cres) (f \ cres (lo f))))
(: vlo (:
   cg (cite 'guts)  cgv (cg 'gv)
   cbkind (cg 'cbkind)  cbm (cg 'cbm)  cbname (cg 'cbname)  cbout (cg 'cbout)   ; guts': an image keeps them there only
   cellread (cg 'cellread)  cellnew (cg 'cellnew)   ; read at load, before the mop pulls them
   ; s: 'fs the forms newest first, 'k the pool, 'l the inner lambdas, 'e a binder's mint -> its
   ; vreg, 'fix the holes left to fill
   (emit s f) (pin s 'fs (f . s 'fs))
   (vr _) (mint 0)
   (idx v l i) (? (atom? l) -1 (<l == v) i (idx v >l (i + 1)))
   (pool s v) (: k (s 'k) i (idx v k 0) (i < 0 ? (pin s 'k (k + [v]), #k) i))
   (konst s v) (: d (vr 0) (emit s (charm? v ? ['vimm d v] ['vconst d (pool s v)]), d))   ; a fixnum is laid, not pooled
   (bvr s b) (peep (s 'e) (cbm b) ())
   (bind s b d) (pin (s 'e) (cbm b) d)
   (ret s tl d) (tl ? (emit s ['vret d], ()) d)
   ; tl: the node is in tail position, so it returns and answers ()
   (lw s y tl) (y @
     ['const v] (ret s tl (konst s v))
     ['quote v] (ret s tl (konst s v))
     ['fold v _] (ret s tl (konst s v))
     ['global _ v] (ret s tl (konst s v))
     ['late n] (: d (vr 0) (emit s ['vlate d n], ret s tl d))
     ['self] (: d (vr 0) (emit s ['vself d], ret s tl d))       ; the closure as entered
     ['local b] (ret s tl (rd s b))
     ['iop _ ['const v] [x]] (v == nil? ? (lif s x ['const 0] ['const 1] tl) (call s ['const v] [x] tl))   ; !x
     ['iop _ h as] (h @ ['global n v] (vop s (v == (=) && any knom as ? (==) v) n h as tl) _ (call s h as tl))
     ['apx _ ['apx n1 h a0] as] (charm? n1 && n1 > 0 ? (call s ['apx n1 h a0] as tl)   ; a known width: the inner call is its own
                                  (lw s ['apx 0 h (a0 + as)] tl))   ; ((f a..) b..) is (f a.. b..): one call, no partial
     ['apx _ ['local b] as] (peep (s 'pt) (cbm b) () @ () (call s ['local b] as tl) p (lw s ['apx 0 p as] tl))
     ['apx w h as] (charm? w && 0 < w && w < #as ? (: f (lw s h 0) A (map (a \ lw s a 0) as) (byone s (app s f (take w A) 0) (drop w A) tl)) ; the callee's width, the rest one at a time
       (h @ ['global n v] (v == atom? && #as = 1 ? (vop s v n h as tl) (call s h as tl)) _ (call s h as tl)))
     ['if t a e] (lif s t a e tl)
     ['lam _ _ _] (ret s tl (clos s y))
     ['let rows b _] (llet s rows b tl)
     (scare 'vlo y))
   (rd s b) (cbkind b @
     'glob (: d (vr 0) (emit s ['vlate d (cbname b)], d))
     ('cell || 'gcell) (: f (konst s cellread) n (konst s (cbname b)) (app s f [(bvr s b) n] 0))
     (bvr s b @ () (scare 'vlo-unbound (cbname b)) d d))
   ; = with a nom on either side is identity, as the interpreter's own = settles it
   (knom a) (a @ ['const v] (nom? v) ['quote v] (nom? v) _ 0)
   (call s h as tl) (: f (lw s h 0) A (map (a \ lw s a 0) as) (app s f A tl))
   ; a primitive at its arity (a nif ev made an iop, or prel's atom? by its value), for the frame to
   ; lay inline by its value
   (vop s v n h as tl) (: f (lw s h 0) A (map (a \ lw s a 0) as) d (vr 0) (emit s ['vop d v n f A], ret s tl d))
   (app s f A tl) (tl ? (emit s ['vtail f A], ()) (: d (vr 0) (emit s ['vcall d f A], d)))
   ; a surplus applied to an answer one argument at a time, as ev lays it
   (byone s f A tl) (two? >A ? (byone s (app s f [<A] 0) >A tl) (app s f A tl))
   ; t as a test: on to the next form when true, to L when false. an if's arms are tests too, and
   ; an arm that rereads the test's local (|| and && as ev lowers them) is known there
   (same a b) (a @ ['local p] (b @ ['local q] (p == q) _ 0) _ 0)
   (test s t L) (t @
     ['if a b c] (: Lc (vr 0) Lj (vr 0)
       (test s a Lc, (? (same a b) 0 (test s b L)), emit s ['jmp Lj], emit s ['label Lc],
        (? (same a c) (emit s ['jmp L]) (test s c L)), emit s ['label Lj]))
     ['iop _ ['const v] [x]] (v == nil? ? (: Lt (vr 0) (test s x Lt, emit s ['jmp L], emit s ['label Lt])) (truth s t L))
     ['const v] (? ?v 0 (emit s ['jmp L]))
     ['quote v] (? ?v 0 (emit s ['jmp L]))
     (truth s t L))
   (truth s t L) (: c (vr 0) (emit s ['vtruth c (lw s t 0)], emit s ['cmp c 0], emit s ['br 'eq L]))
   (lif s t a e tl) (: L1 (vr 0)
     _ (test s t L1)
     (? tl (lw s a 1, emit s ['label L1], lw s e 1, ())
        (: d (vr 0) L2 (vr 0)
           _ (emit s ['mov d (lw s a 0)])
           _ (emit s ['jmp L2])
           _ (emit s ['label L1])
           _ (emit s ['mov d (lw s e 0)])
           _ (emit s ['label L2])
           d)))
   ; a capture: its vreg, a glob read by name in the lambda, a sibling not made yet a hole
   (capv s d i b) (? (cbkind b == 'glob) (konst s ())
                     (bvr s b @ () (pin s 'fix ([d i b] . s 'fix), ()) v v))
   (clos s y) (y @ ['lam _ cs _]
     (: i #(s 'l) _ (pin s 'l (s 'l + [y])) d (vr 0)
        (emit s ['vclos d i (map (z \ capv s d <z >z) (zip ^#cs cs))], d)))
   (fixes s) (pin s 'fix (filter (f \ f @ [d i b] (bvr s b @ () 1 v (emit s ['vcapset d i v], 0))) (s 'fix)))
   ; a cell starts as cellnew over a thunk of its outer binding, or a bare tablet; each row pins it.
   ; a call's head is laid before its operands, as call lays one: the pool numbers in that order
   (newcell s c) (cbout c @
     () (: f (konst s tablet) (app s f [(konst s 0)] 0))
     o (: p {'m (mint 0) 'n (mint 0) 'k 'par} f (konst s cellnew)
          (app s f [(clos s ['lam [p] (o @ ['local b] [b] _ ()) o])] 0)))
   ; a row bound to an entry over its imports (the hook's 'part) and read only as a call's head is
   ; no closure: each call takes the imports first
   (vuse v y) (? (atom? y) 0
     (y @ ['local x] (cbm x == cbm v)
          ['apx _ ['local _] as] (any (vuse v) as)
          ['lam _ cs z] (any (c \ cbm c == cbm v) cs || vuse v z)
          ['let rs z _] (any (vrow v) rs || vuse v z)
          _ (any (vuse v) y)))
   (part? r rows b) (: v <r (!(elem (cbkind v) '(cell glob gcell)) && (r 1 @ ['apx 'part _ _] 1 _ 0)
                               && !(any (vrow v) rows) && !(vuse v b)))
   (vrow v q) (vuse v (q 1) || (elem (cbkind <q) '(cell gcell) && vuse v (cbout <q)))   ; a cell starts as its outer binding
   (llet s rows b tl) (:
     cs (foldl (a \ r \ (: v <r (elem (cbkind v) '(cell gcell) && !(elem v a) ? (a + [v]) a))) () rows)
     _ (each cs (c \ bind s c (newcell s c)))
     _ (each rows (r \ part? r rows b ? (pin (s 'pt) (cbm <r) (r 1)) (: v <r x (lw s <>r 0)
         (pn _) (: f (konst s (cgv 'pin 0)) n (konst s (cbname v)) (app s f [(bvr s v) n x] 0))
         (cbkind v @ 'cell (pn 0)
                     'gcell (pn 0, emit s ['vdef (cbname v) (rd s v)])   ; a gcell's global off its box
                     'glob (emit s ['vdef (cbname v) x])
                     (bind s v x)))))
     _ (fixes s)
     (lw s b tl))
   (x \ x @ ['lam ps cs b]
     (: s {'fs () 'k () 'l () 'e {} 'fix () 'pt {}}
        _ (each (zip ^#ps ps) (z \ (: d (vr 0) (emit s ['vparam d <z], bind s >z d))))
        _ (each (zip ^#cs cs) (z \ (cbkind >z == 'glob ? 0 (: d (vr 0) (emit s ['vcap d <z], bind s >z d)))))
        _ (lw s b 1)
        _ (two? (s 'fix) ? (scare 'vlo-hole (map (f \ cbname (f 2)) (s 'fix))) 0)
        {'fs (rev (s 'fs)) 'k (s 'k) 'l (s 'l) 'np #ps 'nc #cs})   ; nc counts every capture, a glob's slot holding ()
     (scare 'vlo-not-a-lambda x))))
)
