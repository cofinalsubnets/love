; frame: vlo's answer -> lo.l's forms for one native, the frame and the call protocol laid. every
; value is a tagged word; a vreg live into a call sits in a love-stack slot the GC scans, and no
; register holds one across a safepoint. the roles g hp sp are the row's own registers, never
; vregs: defined at the entry and at each resume label (cdef) and used at each way out (cuse, then
; a ret the tail swaps for a jmpr of tmp once its allocator is done; a la of a label here it swaps
; for a lar). the callee-saved registers ride each cdef and cuse, so no allocator takes one
;   the frame, from Sp up: entry0, the own cell, the pool, the homes, a tail call's staging and
;   its width past this frame's arguments; then the captures, the params and the return cell as
;   the caller left them. a lambda with no call but a tail call has no frame but those last two
;   a call lays [a1..an f charm(bb - entry0) entry0] under Sp and rides the interpreter's n-ary
;   apply; no site checks for room, since a return into a native leaves it `room` words. so stage 1
;   has no reserve of its own, and the every-reserve-misses knob waits for stage 2's allocation
;   (frame r o): r vlo's answer; o 'mk a fresh vreg, 'row the target's roles and its 'keep, the callee-saved
;   registers, 'w the word, 'ro reach's offset in g, 'own whether vlo's constant i may be this closure
;   -> 'fs the forms, 'pool what the extras hold, in order, a thread of them (g2pool): (k i) vlo's
;   constant, (q v) a value, (prim n) a primitive by name, (inner i) an inner lambda; 'ar the arity;
;   'self whether a tail call of its own width tests for the closure itself
(module 'glaze2
(: ; a native's pool: the extras' words in order as one plain thread, a constant at its index; none is ()
   (g2pool l) (? (atom? l) () (: k (spin #l) (each (zip ^#l l) (z \ poke <z >z k), k)))
   frame (:
   (idx v l i) (? (atom? l) -1 (<l = v) i (idx v >l (i + 1)))
   (uni a b) (? (atom? b) a (uni (elem <b a ? a (<b . a)) >b))
   (les a b) (? (atom? b) a (atom? a) () (elem <a b) (les >a b) (<a . les >a b))
   ; -- the u forms: (li d n) (konst d p) (param d i) (cap d i) (ap d f x) (tap f x) (ret x)
   ;    (dec d x) (odd d x) (cmpv x y) (fld d x i) (chn d) (op3 o d x y) (hav n) (cons d c x y) (imm d n) (addi d x k) (rch d k),
;    and lo's mov cmp br jmp label; (mulf p o a b t) is a product in p, o 0 where it fits the word, t a scratch,
;    which each tail lays its own way --
   (pidx s p) (: t (s 'pt) i (peep t p -1) (i < 0 ? (: l (s 'pool) (pin s 'pool (l + [p]), pin t p #l, #l)) i))
   (kon s p) (: d (mint 0) [d [['konst d (pidx s p)]]])
   ; f applied to each of xs in turn, the last answer in d
   (apps d f xs) (two? xs ? (two? >xs ? (: t (mint 0) (['ap t f <xs] . apps d t >xs)) [['ap d f <xs]]) [['mov d f]])
   (prim s d n xs) (kon s ['prim n] @ [p fs] (fs + apps d p xs))
   ; a primitive by its value. a pair is an even word whose head is the chain sentinel, which no nom's is
   (pairq x Ln) (: o (mint 0) h (mint 0) c (mint 0)
     [['odd o x] ['cmp o 0] ['br 'ne Ln] ['fld h x 0] ['chn c] ['cmpv h c] ['br 'ne Ln]])
   (bit d Ln y) (: Le (mint 0) [['li d y] ['jmp Le] ['label Ln] ['li d (1 - y)] ['label Le]])
   ; two fixnums: both words odd. else, and past a sum's edge, the call
   ; a vreg a vimm laid is a fixnum already, and tests nothing
   (imm s v) (peep (s 'imm) v ())
   (one a Ls) (: o (mint 0) [['odd o a] ['cmp o 0] ['br 'eq Ls]])
   (both s a b Ls) (? (imm s b != ()) (imm s a != () ? () (one a Ls)) (imm s a != ()) (one b Ls)
     (: t (mint 0) o (mint 0) [['op3 'and t a b] ['odd o t] ['cmp o 0] ['br 'eq Ls]]))
   ; a small n added whole: the edge is crossed when the answer's sign left a's the way n points
   (sumi d h as a n) (: Ls (mint 0) Le (mint 0) r (mint 0) p (mint 0) m (mint 0)
     (one a Ls + [['addi r a (2 * n)]] + (n = 0 ? () [['op3 'xor p a r] ['op3 'and m p (n > 0 ? r a)] ['cmp m 0] ['br 'lt Ls]])
      + [['mov d r]] + slow d h as Ls Le))
   (small n) (n != () && -32768 < n && n < 32768)
   (slow d h as Ls Le) [['jmp Le] ['label Ls] ['apn d h as] ['label Le]]
   (sum s d h as sub) (: a <as b (as 1) Ls (mint 0) Le (mint 0) e (mint 0) r (mint 0) p (mint 0) q (mint 0) m (mint 0)
     (? (small (imm s b) && imm s a = ()) (sumi d h as a (sub ? (0 - imm s b) (imm s b)))
        (!sub && small (imm s a) && imm s b = ()) (sumi d h as b (imm s a))
     (both s a b Ls + [['dec e b] ['op3 (sub ? 'sub 'add) r a e] ['op3 'xor p a r] (sub ? ['op3 'xor q a e] ['op3 'xor q e r])
                     ['op3 'and m p q] ['cmp m 0] ['br 'lt Ls] ['mov d r]]
      + slow d h as Ls Le)))
   (ord s d h as cc) (: a <as b (as 1) Ls (mint 0) Ln (mint 0) Le (mint 0)
     (both s a b Ls + [['cmpv a b] ['br cc Ln] ['li d 1] ['jmp Le] ['label Ln] ['li d 0]] + slow d h as Ls Le))
   ; = past two fixnums: a nom on either side settles it by identity, as the interpreter's own = does
   (nomq x ks kn Li Lo) (: o (mint 0) t (mint 0)
     [['odd o x] ['cmp o 0] ['br 'ne Lo] ['fld t x 0] ['cmpv t ks] ['br 'eq Li] ['cmpv t kn] ['br 'eq Li] ['label Lo]])
   ; the two heads a nom wears, off reach: a nom's and a mint's
   (noms ts tn) [['rch ts 3] ['rch tn 4]]
   (eqv s d h as) (: a <as b (as 1) Ls (mint 0) Ln (mint 0) Lm (mint 0) Li (mint 0) Le (mint 0)
     ts (mint 0) tn (mint 0)
     (both s a b Ls + [['cmpv a b] ['br 'ne Ln] ['li d 1] ['jmp Le] ['label Ln] ['li d 0] ['jmp Le] ['label Ls]]
      + noms ts tn
      + nomq a ts tn Li (mint 0) + nomq b ts tn Li (mint 0)
      + [['apn d h as] ['jmp Le] ['label Li] ['cmpv a b] ['br 'ne Lm] ['li d 1] ['jmp Le] ['label Lm] ['li d 0] ['label Le]]))
   ; & and ^ of two fixnums, an xor's tag put back; >> by a known count under any word's width
   (bitw s d h as o) (: a <as b (as 1) Ls (mint 0) Le (mint 0) r (mint 0)
     (both s a b Ls + [['op3 o r a b] (o == 'xor ? ['addi d r 1] ['mov d r])] + slow d h as Ls Le))
   (shk s k) (: n (imm s k) (n != () && 0 <= n && n < 30 ? n ()))
   (shr s d h as n) (: a <as Ls (mint 0) Le (mint 0)
     (one a Ls + [(n = 0 ? ['mov d a] ['sari d a n])] + slow d h as Ls Le))
   ; (long? k x), k known and small: k pairs down x's cups, to Ln at the first that is none
   (lgk s k) (: n (imm s k) (n != () && 0 < n && n < 5 ? n ()))
   (lgq x n Ln) (n = 1 ? (pairq x Ln) (: t (mint 0) (pairq x Ln + [['fld t x 2]] + lgq t (n - 1) Ln)))
   ; a nom, () apart: one of a nom's two heads
   (nomv s x Li Lo) (: ts (mint 0) tn (mint 0) Lz (mint 0) n (kon s ['q ()])
     (<>n + [['cmpv x <n] ['br 'eq Lz]] + noms ts tn + nomq x ts tn Li Lz + [['jmp Lo]]))
   ; a pair laid at Hp while the heap holds it and the room a call wants; else the call
   (pair d h as) (: Ls (mint 0) Le (mint 0) c (mint 0)
     ([['hav 3] ['br 'below Ls] ['chn c] ['cons d c <as (as 1)]] + slow d h as Ls Le))
   ; a product of two fixnums that stays one; a quotient or a remainder of two, cut toward zero, the
   ; divisor not 0, nor -1 under //, whose one quotient leaves the fixnums
   (mul s d h as) (: a <as b (as 1) Ls (mint 0) Le (mint 0) r (mint 0) o (mint 0)
     (both s a b Ls + [['mulv r o a b] ['cmp o 0] ['br 'ne Ls] ['mov d r]] + slow d h as Ls Le))
   (dvm s d h as q) (: a <as b (as 1) Ls (mint 0) Le (mint 0) r (mint 0)
     (both s a b Ls + [['cmp b 1] ['br 'eq Ls]] + (q ? [['cmp b -1] ['br 'eq Ls]] ())
      + [['divv (q ? 'div 'rem) r a b] ['mov d r]] + slow d h as Ls Le))
   (vop s d v h as) (: Ln (mint 0) Le (mint 0) x <as
     (? (v == (==)) ([['cmpv x (as 1)] ['br 'ne Ln]] + bit d Ln 1)
        (v == two?) (pairq x Ln + bit d Ln 1)
        (v == atom?) (pairq x Ln + bit d Ln 0)
        (v == cap) (pairq x Ln + [['fld d x 1] ['jmp Le] ['label Ln] ['mov d x] ['label Le]])
        (v == cup) (kon s ['q ()] @ n (pairq x Ln + [['fld d x 2] ['jmp Le] ['label Ln]] + <>n + [['mov d <n] ['label Le]]))
        (#as = 2 && v == (+)) (sum s d h as 0)
        (#as = 2 && v == (-)) (sum s d h as 1)
        (#as = 2 && v == (*)) (mul s d h as)
        (#as = 2 && v == (//) && s 'dv) (dvm s d h as 1)
        (#as = 2 && v == (%) && s 'dv) (dvm s d h as 0)
        (#as = 2 && v == (<)) (ord s d h as 'ge)
        (#as = 2 && v == (<=)) (ord s d h as 'gt)
        (#as = 2 && v == (=)) (eqv s d h as)
        (#as = 2 && v == (.)) (pair d h as)
        (#as = 2 && v == (&)) (bitw s d h as 'and)
        (#as = 2 && v == (^)) (bitw s d h as 'xor)
        (#as = 2 && v == (>>) && shk s (as 1) != ()) (shr s d h as (shk s (as 1)))
        (#as = 2 && v == long? && lgk s x != ()) (lgq (as 1) (lgk s x) Ln + bit d Ln 1)
        (#as = 1 && v == nom?) (: Li (mint 0) (nomv s x Li Ln + [['label Li]] + bit d Ln 1))
        (#as = 1 && v == charm?) (: o (mint 0) ([['odd o x] ['cmp o 0] ['br 'eq Ln]] + bit d Ln 1))
        (1 < #as && #as < 9) [['apn d h as]]
        (apps d h as)))
   ; a predicate read only by the branch after it: the test is the branch, to L when false. a call's
   ; answer, a mask or a method's, still goes by its truth
   (fusable v n) (? (v == (==) || v == (<) || v == (<=) || v == (=)) (n = 2) (v == two? || v == atom? || v == charm?) (n = 1) 0)
   (truthb s t L) (un s ['vtb t L])
   ; past fixnums, one call answers the test's truth, 0 or 1, by the primitive named n
   (tob s n as L) (: t (mint 0) (kon s ['prim n] @ [p fs] (fs + [['apn t p as] ['cmp t 1] ['br 'eq L]])))
   (ordb s n as cc L) (: a <as b (as 1) Ls (mint 0) Lt (mint 0)
     (both s a b Ls + [['cmpv a b] ['br cc L] ['jmp Lt] ['label Ls]] + tob s n as L + [['label Lt]]))
   (eqb s h as L) (: a <as b (as 1) Ls (mint 0) Lt (mint 0) Li (mint 0) t (mint 0) ts (mint 0) tn (mint 0)
     (both s a b Ls + [['cmpv a b] ['br 'ne L] ['jmp Lt] ['label Ls]] + noms ts tn
      + nomq a ts tn Li (mint 0) + nomq b ts tn Li (mint 0)
      + tob s 'eqt as L + [['jmp Lt] ['label Li] ['cmpv a b] ['br 'ne L] ['label Lt]]))
   (vopb s v h as L) (: x <as Ln (mint 0) o (mint 0)
     (? (v == (==)) [['cmpv x (as 1)] ['br 'ne L]]
        (v == two?) (pairq x L)
        (v == atom?) (pairq x Ln + [['jmp L] ['label Ln]])
        (v == charm?) [['odd o x] ['cmp o 0] ['br 'eq L]]
        (v == (<)) (ordb s 'ltt as 'ge L)
        (v == (<=)) (ordb s 'lte as 'gt L)
        (eqb s h as L)))
   ; a primitive whose answer is returned at once: its call, where it has one, is a tail call
   (tailv d fs) (:
     (go l) (? (atom? l) [['ret d]]
       (<l @ ['apn e h as] (e == d ? (['tapn h as] . skip >l) (<l . go >l))
             ['ap e h x] (e == d ? (['tap h x] . skip >l) (<l . go >l))
             _ (<l . go >l)))
     (skip l) (? (atom? l) () (<l @ ['jmp _] (go >l) _ (go l)))
     (go fs))
   ; how often each leaf of the row stands in it: a vreg laid once and read once stands twice
   (occs m x) (? (two? x) (occs (occs m <x) >x) (x = ()) m (pin m x (peep m x 0 + 1)))
   (tails oc l) (? (atom? l) () (atom? >l) l
     ([<l (l 1)] @ [['vop d v n h as] ['vret x]] (x == d ? (['vopt d v n h as] . tails oc >>l) (<l . tails oc >l))
                   [['vop d v n h as] ['vtruth c x]]
                     (>>l @ (['cmp e 0] . ['br 'eq L] . m)
                              (x == d && e == c && oc d = 2 && oc c = 2 && fusable v #as ? (['vopb d v h as L] . tails oc m) (<l . tails oc >l))
                            _ (<l . tails oc >l))
                   ; a truth read only by the branch after it is that branch
                   [['vtruth c x] ['cmp e 0]]
                     (>>l @ (['br 'eq L] . m) (e == c && oc c = 2 ? (['vtb x L] . tails oc m) (<l . tails oc >l))
                            _ (<l . tails oc >l))
                   _ (<l . tails oc >l)))
   ; a vreg a fused two? let through, or a fused atom? sent on, is a pair wherever every way there
   ; passed that test: its cap and cup are the fields, untested. a label meets what its ways hold,
   ; 'all where none leads; a vreg laid again is known no more
   ; a call whose answer is the cup of a pair returned at once: the cons-tail loop's site, marked
   ; before the call for a frame whose own closure the head may be. G2TRM0: none is marked
   (trms oc l) (? (atom? l) () (atom? >l) l
     ([<l (l 1)] @ [['vcall r h as] ['vopt d v _ _ xs]]
                     (v == (.) && #xs = 2 && xs 1 == r && !(<xs == r) && oc r = 2 && #as < 9 && !(getenv "G2TRM0")
                        ? (['vtrm h as <xs] . <l . trms oc >l) (<l . trms oc >l))
                   _ (<l . trms oc >l)))
   (pairs fs) (: labs {}
     (meet a b) (? (a == 'all) b (b == 'all) a (filter (x \ elem x b) a))
     (to L d) (pin labs L (meet (peep labs L 'all) d))
     (add d x) (? (d == 'all) d (elem x d) d (x . d))
     (kill d f) (? (d == 'all || atom? >f) d (filter (x \ !(x == f 1)) d))
     (fld e v x) ['vfld e x (v == cap ? 1 2)]
     (known d v x) ((v == cap || v == cup) && d != 'all && elem x d)
     (go l d acc) (? (atom? l) (rev acc)
       (: f <l
          (f @ ['label L] (go >l (meet d (peep labs L 'all)) (f . acc))
               ['jmp L] (to L d, go >l 'all (f . acc))
               ['br _ L] (to L d, go >l d (f . acc))
               ['vtb _ L] (to L d, go >l d (f . acc))
               ['vopb _ v _ as L] (? (v == two?) (to L d, go >l (add d <as) (f . acc))
                                     (v == atom?) (to L (add d <as), go >l d (f . acc))
                                     (to L d, go >l d (f . acc)))
               ['vop e v _ _ as] (known d v <as ? (go >l (kill d f) (fld e v <as . acc)) (go >l (kill d f) (f . acc)))
               ['vopt e v _ _ as] (known d v <as ? (go >l 'all (['vret e] . fld e v <as . acc)) (go >l 'all (f . acc)))
               (('vret || 'vtail) . _) (go >l 'all (f . acc))
               _ (go >l (kill d f) (f . acc)))))
     (go fs () ()))
   (un s f) (f @
     ['vparam d i] [['param d i]]
     ['vcap d i] [['cap d i]]
     ['vconst d k] [['konst d (pidx s ['k k])]]
     ['vimm d n] (pin (s 'imm) d n, [['imm d n]])
     ['vself d] [['selfk d]]                                   ; the closure as entered: read off the frame at each use
     ['vlate d n] (kon s ['q n] @ [c fs] (fs + prim s d 'late [c]))
     ['vcall d h as] (1 < #as && #as < 9 ? [['apn d h as]] (apps d h as))
     ['vtail h as] (: t (mint 0) (? (1 < #as && #as < 9) [['tapn h as]]
                                   (two? >as) (apps t h (init as) + [['tap t (last as)]])
                                   [['tap h <as]]))
     ; d is 0 for false. a fixnum is true above 0 and () is false; net decides the rest, by the call
     ['vtruth d x] (: t (mint 0) o (mint 0) z (mint 0) Ls (mint 0) Lz (mint 0) Le (mint 0) n (kon s ['q ()])
       ([['odd o x] ['cmp o 0] ['br 'eq Ls] ['cmp x 1] ['br 'le Lz] ['dec d x] ['jmp Le] ['label Ls]]
        + <>n + [['cmpv x <n] ['br 'eq Lz]] + prim s t 'truth [x]
        + [['dec d t] ['jmp Le] ['label Lz] ['li z 0] ['dec d z] ['label Le]]))
     ; ..and as a branch, to L when false, with no value laid
     ['vtb x L] (: t (mint 0) o (mint 0) Ls (mint 0) Lt (mint 0) n (kon s ['q ()])
       ([['odd o x] ['cmp o 0] ['br 'eq Ls] ['cmp x 1] ['br 'le L] ['jmp Lt] ['label Ls]]
        + <>n + [['cmpv x <n] ['br 'eq L]] + prim s t 'truth [x] + [['cmp t 1] ['br 'eq L] ['label Lt]]))
     ['vclos d i cs] (: h (kon s ['inner i])
                        ks (map (c \ (c = () ? (kon s ['q ()]) [c ()])) cs)
                        (<>h + catmap (k \ <>k) ks + prim s d 'clos (<h . map cap ks)))
     ['vcapset c i x] (: n (mint 0) t (mint 0) (['li n i] . prim s t 'capset [c n x]))
     ['vdef n x] (kon s ['q n] @ [c fs] (: t (mint 0) (fs + prim s t 'def [c x])))
     ['vop d v _ h as] (vop s d v h as)
     ['vopt d v _ h as] (tailv d (vop s d v h as))
     ['vopb d v h as L] (pin s 'fz (d . s 'fz), vopb s v h as L)
     ['vret x] [['ret x]]
     ['vtrm h as x] [['trm h as x]]
     ['vfld d x i] [['fld d x i]]
     _ [f])
   ; a u form's [reads defs]
   (rd f) (f @
     ['ap d h x] [[h x] [d]]   ['tap h x] [[h x] ()]   ['ret x] [[x] ()]
     ['apn d h xs] [(h . xs) [d]]   ['tapn h xs] [(h . xs) ()]   ['trm h xs x] [(h . x . xs) ()]
     ['mov d x] [[x] [d]]      ['dec d x] [[x] [d]]    ['cmp x _] [[x] ()]
     ['odd d x] [[x] [d]]      ['cmpv x y] [[x y] ()]  ['fld d x _] [[x] [d]]  ['chn d] [() [d]]
     ['op3 _ d x y] [[x y] [d]]   ['cons d c x y] [[c x y] [d]]   ['addi d x _] [[x] [d]]   ['sari d x _] [[x] [d]]   ['imm d _] [() [d]]   ['rch d _] [() [d]]
     ['mulv d o x y] [[x y] [d o]]   ['divv _ d x y] [[x y] [d]]
     ['li d _] [() [d]]   ['konst d _] [() [d]]   ['selfk d] [() [d]]   ['param d _] [() [d]]   ['cap d _] [() [d]]
     _ [() ()])
   ; the vregs live into a call or a tail call, by one walk from the end: vlo's branches all go
   ; forward. what is left to registers is a few at once, so an allocator never spills
   ; ..and, in t, those live into each call by the vreg it answers in
   ; ps each form's (rd f)
   (homes us ps t) (: labs {}
     (go l ps live acc) (? (atom? l) acc
       (: f <l h <f p <ps
          (? (h == 'label) (pin labs (f 1) live, go >l >ps live acc)
             (h == 'jmp) (go >l >ps (labs (f 1)) acc)
             (h == 'br) (go >l >ps (uni live (labs (f 2))) acc)
             (h == 'tap || h == 'tapn) (go >l >ps <p (uni acc <p))
             (h == 'ret) (go >l >ps <p acc)
             (: in (uni (les live (p 1)) <p)
                (h == 'ap || h == 'apn ? (pin t (f 1) in, go >l >ps in (uni acc in)) (go >l >ps in acc))))))
     (rev (go (rev us) (rev ps) () ())))
   ; which homes may not share a slot: one written while the other is live, by the same walk from the end
   (clash us ps hs) (: labs {} ht (foldl (m \ v \ pin m v 1) {} hs) x {}
     (hon l) (filter (v \ peep ht v 0) l)
     (mark d live) (each (hon live) (w \ (w == d ? 0 (pin x d (uni (peep x d ()) [w]), pin x w (uni (peep x w ()) [d])))))
     (go l ps live) (? (atom? l) x
       (: f <l h <f p <ps
          (? (h == 'label) (pin labs (f 1) live, go >l >ps live)
             (h == 'jmp) (go >l >ps (labs (f 1)))
             (h == 'br) (go >l >ps (uni live (labs (f 2))))
             (h == 'tap || h == 'tapn || h == 'ret) (go >l >ps <p)
             (: _ (each (hon (p 1)) (d \ mark d (uni live (p 1))))
                (go >l >ps (uni (les live (p 1)) <p))))))
     (go (rev us) (rev ps) ()))
   ; which homes are surely written on every way to each call, by the vreg it answers in: a walk from
   ; the start, a label met by what every branch to it holds. a call leaves every home hs
   ; written, and 'fr, the frame's own words. 'all stands where no way leads
   (musts us hs) (: labs {} t {} ht (foldl (m \ v \ pin m v 1) {} hs)
     (meet a b) (? (a == 'all) b (b == 'all) a (filter (x \ elem x b) a))
     (to L d) (pin labs L (meet (peep labs L 'all) d))
     (go l d) (? (atom? l) t
       (: f <l e (d == 'all ? d (uni d (filter (v \ peep ht v 0) ((rd f) 1))))
          (f @ ['label L] (go >l (meet d (peep labs L 'all)))
               ['jmp L] (to L d, go >l 'all)
               ['br _ L] (to L d, go >l d)
               ('apn . _) (pin t (f 1) d, go >l (d == 'all ? d (uni ('fr . hs) ((rd f) 1))))
               _ (go >l e))))
     (go us ()))
   ; a way from the start to a leaving with no call on it
   (quiet us) (: labs {}
     (go l c) (? (atom? l) 0
       (<l @ ['label L] (go >l (c || peep labs L 0))
             ['jmp L] (c ? (pin labs L 1) 0, go >l 0)
             ['br _ L] (c ? (pin labs L 1) 0, go >l c)
             ('apn . _) (go >l 0)
             (('tapn || 'ret) . _) (c || go >l 0)
             _ (go >l c)))
     (go us 1))
   ; a frame whose every call is a pair's heap-short arm, a tail call when the pair is the answer,
   ; and of those a few: [its forms with each pair laid unasked, how many], for an entry that asks
   ; for them all at once; else ()
   (resv us) (:
     (go l k acc) (? (atom? l) (0 < k && k < 9 ? [(rev acc) k] ())
       (<l @ ['hav 3] (>l @ (['br 'below Ls] . c . d . ['jmp _] . ['label Lt] . (('apn || 'tapn) . _) . m)
                             (Ls == Lt && <c == 'chn && <d == 'cons ? (go m (k + 1) (d . c . acc)) ())
                           _ ())
             ('apn . _) ()
             _ (go >l k (<l . acc))))
     (go us 0 ()))
   (backs l seen) (? (atom? l) 0
     (<l @ ['label L] (backs >l (L . seen)) ['jmp L] (elem L seen || backs >l seen) ['br _ L] (elem L seen || backs >l seen)
           _ (backs >l seen)))
   (frame r o) (:
     ; 'dv: the target divides in one instruction on every core, which a 32-bit arm's need not
     s (pin (pin (pin (pin (pin {} 'pool ()) 'pt {}) 'imm {}) 'fz ()) 'dv (o 'w = 8))
     ; one argument is the n-ary form with one
     u0 (map (f \ f @ ['ap d h x] ['apn d h [x]] ['tap h x] ['tapn h [x]] _ f) (catmap (f \ un s f) (pairs (occs {} (r 'fs) @ oc (trms oc (tails oc (r 'fs)))))))
     nc (r 'nc) a (nc + r 'np)
     km (foldl (m \ f \ (f @ ['konst d p] (pin m d p) ['selfk d] (pin m d 'self) _ m)) {} u0)
     ; the cons-tail loop: a marked site whose head may be this closure, on a target that says where the nursery starts
     eo (peep o 'eo ())
     pm0 (foldl (m \ f \ (f @ ['param d i] (pin m d (nc + i)) ['cap d i] (pin m d i) _ m)) {} u0)
     ; ..and its arguments' moves read at most three slots an earlier one overwrote
     (thz m ws seen) (? (atom? ws) () (: w <ws q (m (w 1)) ((q = () ? () (elem q seen ? [(w 1)] ())) + thz m >ws (<w . seen))))
     (tfew m ys) (#(foldl (l \ v \ elem v l ? l (l + [v])) () (thz m (filter (w \ m (w 1) != <w) (map (z \ [<z >z]) (zip ^#ys ys))) ())) < 4)
     (turns m f) (f @ ['trm h xs _] (mine ['tapn h xs] && tfew m xs) _ 0)
     trm (eo != () && any (turns pm0) u0)
     self (trm || any mine u0)
     ; G2HAV0: a pair's test for room laid to fail, each pair by its call
     hz (getenv "G2HAV0" ? 1 0)
     ; pairs alone, and no loop to lay them twice: the entry's one test stands for each pair's
     rv (self || hz ? () (resv u0))
     us (rv = () ? u0 <rv)  ke (rv = () ? 0 (rv 1))
     ; a fused predicate's vreg was never laid: nothing else may read it
     rds (map rd us)
     _ (s 'fz != () && any (p \ any (v \ elem v (s 'fz)) <p) rds ? (scare 'frame-fused 0) 0)
     W (o 'w) mk (o 'mk) row (o 'row) ro (o 'ro)
     Gr (row 'g) Ir (row 'ip) Hr (row 'hp) Sr (row 'sp) Tr (row 'tmp)
     ; a param or a capture stays in its argument slot and a constant in the pool: neither wants a home
     pm (foldl (m \ f \ (f @ ['param d i] (pin m d (nc + i)) ['cap d i] (pin m d i) _ m)) {} us)
     im (foldl (m \ f \ (f @ ['imm d n] (pin m d n) _ m)) {} us)
     lv {}
     ; ..in the order they are first written, so those unwritten at a call are mostly the last few
     fd (foldl (m \ z \ (foldl (m \ v \ (peep m v () = () ? (pin m v <z) m)) m <>>z)) {} (zip ^#us rds))
     hs (map (z \ z 1) (sort (map (v \ [(peep fd v 0) v]) (filter (v \ pm v = () && km v = () && im v = ()) (homes us rds lv)))))
     ; a home's slot: the lowest no home it clashes with holds. G2SH0: each keeps a slot of its own
     col (getenv "G2SH0" ? (foldl (m \ z \ pin m >z <z) {} (zip ^#hs hs))
           (: cl (clash us rds hs)
              (foldl (m \ v \ (: bad (map (w \ peep m w -1) (peep cl v ())) (low i) (elem i bad ? (low (i + 1)) i) (pin m v (low 0)))) {} hs)))
     nh (foldl (n \ v \ max n (1 + peep col v 0)) 0 hs)
     ; a leaf makes no call but a tail call: no record, no cell or pool slot, no safepoint, ip kept
     ; a tail call as wide as a captureless frame may be to this very closure: its site tests for
     ; that, and jumps back to the body where it is
     ; ..by a head the frame computes, or a constant the caller's 'own says may be it
     (mine f) (f @ ['tapn h xs] (nc = 0 && #xs = a && (km h @ () 1 'self 1 p ((s 'pool) p @ ['k i] (o 'own @ () 0 w (w i)) _ 0))) _ 0)
     leaf (!self && !(any (f \ f @ ('apn . _) 1 _ 0) us))
     ; a frame with a way through that makes no call lays its slots late: the entry leaves them
     ; as they lie, and a call, before it goes, lays a charm in each slot not surely written by
     ; then, its stub entry0. so a collection meets what it meets in any frame, and the quiet way lays
     ; none; a slot live into a call yet not surely written keeps the frame an early one
     pre (!self && !leaf && quiet us)
     mu (pre ? (musts us hs) {})
     (wrote d v) (mu d @ w (w == 'all || elem v w))
     late (pre
           && all (f \ f @ ['apn d _ _] (all (v \ !(elem v hs) || wrote d v) (lv d)) _ 1) us)
     ; ..and so runs to its end unasked: every branch of it goes forward
     _ (leaf && backs us () ? (scare 'frame-leaf-loop 0) 0)
     ; a frame's first slots: entry0, the own cell, the pool
     base (leaf ? 0 3)
     ; ..then the loop's two: the hole, the last pair it laid, its cup to fill, and the head, the first. charms until a turn
     hb (trm ? 2 0)  ho (W * base)  hdo (W * (base + 1))
     ; a tail call's words [rel v], rel from the frame's top, in the order they are laid; and those
     ; read from an argument slot an earlier one has overwritten
     (words f) (f @ ['tapn h xs] (: n #xs (map (z \ [(a - n - 1 + <z) >z]) (zip ^n xs) + [[(a - 1) h]])) _ ())
     (hzs ws seen) (? (atom? ws) () (: w <ws q (pm (w 1))
       ((q = () ? () (elem q seen ? [(w 1)] ())) + hzs >ws (<w . seen))))
     (haz f) (foldl (l \ v \ elem v l ? l (l + [v])) () (hzs (words f) ()))
     ; the top of the frame: a tail call wider than this frame's arguments lays its words there, a
     ; tail call with more than three overwritten reads stages them under those
     wide (foldl (m \ f \ (f @ ['tapn _ xs] (max m (#xs + 1 - a)) _ m)) 0 us)
     stage (foldl (m \ f \ (#(haz f) @ k (k > 3 ? (max m k) m))) 0 us)
     F (base + hb + nh + stage + wide)
     G Gr H Hr S Sr I (mk 0)
     vm {} lm {} ln {'n 0}
     (lab L) (lm L @ () (: n (name "f\(ln 'n)") (pin ln 'n (ln 'n + 1), pin lm L n, n)) n n)
     (new _) (lab (mint 0))
     hm (foldl (m \ v \ pin m v (W * (base + hb + peep col v 0))) {} hs)
     (home v) (peep hm v ())
     (reg v) (vm v @ () (: x (mk 0) (pin vm v x, x)) x x)
     (walk p) (: t (mk 0) [t [(leaf ? ['ld t I (4 * W)] ['ld t S (2 * W)]) ['ld t t (W * p)]]])
     ; a read: [the vreg, the forms before]; a write: [the vreg, the forms after]
     ; ..and a slot read or written is kept in its register to the next label or call, where a
     ; collection may have moved what it held
     ucb {'m {}}
     (fresh _) (pin ucb 'm {})
     (seen v t) (pin (ucb 'm) v t)
     (use v) (: n (im v) (? (n != ()) (: t (mk 0) [t [['li t (2 * n + 1)]]])
       (: c (peep (ucb 'm) v ()) (? (c != ()) [c ()]
       (: q (pm v) (? (q != ()) (: t (mk 0) (seen v t, [t [['ld t S (W * (F + q))]]]))
       (: k (km v) (? (k == 'self) (: t (mk 0) [t ([(leaf ? ['mov t I] ['ld t S W])] + (a = 1 ? () [['add t t (-2 * W)]]))])
                      (k != ()) (walk k)
                      (home v @ () [(reg v) ()] off (: t (mk 0) (seen v t, [t [['ld t S off]]])))))))))))
     (def v) (home v @ () [(reg v) ()] off (: t (mk 0) (seen v t, [t [['st S off t]]])))
     marks ([Gr Ir Hr Sr] + row 'keep)
     take [('cdef . marks)]
     ; out by the cell at ip, Sp at sp
     (leave ip sp) (: t (mk 0)
       [['ld t ip 0] ['mov Sr sp] ['mov Ir ip] ['mov Tr t] ('cuse . Tr . marks) '(ret)])
     (rise n) (n = 0 ? [S ()] (: t (mk 0) [t [['add t S (W * n)]]]))
     ; a call lays [a1..an f] under Sp, leaves its resume label in B and jumps to the blob's stub for
     ; n, which lays charm(B - entry0) and entry0 over them and leaves by the n-ary row. no site checks
     ; for room: a return into a native leaves it `room` words, and the entry asks for them
     room 16
     ; a return goes straight back into a native caller
     rin (!(getenv "G2R0"))
     B (mk 0) st {'outs () 'lays () 'runs () 'rets 0 'havz 0 'setc 0 'fair 0}
     (rowat n k) (: ip (mk 0) [ip [['ld ip G (ro + 12 * W)] ['add ip ip (W * (4 + 6 * (n - 1) + k))]]])
     (outl n) (name "out\(n)")
     ; ..or, for a head known a closure of n when laid, by the stub's upper entry (100 + n) into
     ; the head itself as the row's apply would enter it: the row's resume cell laid where the head
     ; was, ip the head's body. with a peer waiting, the row, whose apply counts the turn
     (dirk h n) (? (getenv "G2D0") 0 (km h @ () 0 p ((s 'pool) p @ ['k i] (o 'dir @ () 0 w (w i n)) _ 0)))
     (rowl n) (name "row\(n)")
     ; ..and a head not known, one argument: any word but a charm is entered as the row's apply would
     unk (!(getenv "G2U0") && !(getenv "G2D0"))
     unkt (unk && !(getenv "G2UT0"))
     (oddto u Lo) (: t (mk 0) [['and t u 1] ['cmp t 0] ['br 'ne Lo]])
     (out m) (: n (m % 100) b (mk 0) e (mk 0) sp (mk 0) f (mk 0) r (mk 0) q (mk 0) j (mk 0)
       ([['label (outl m)]] + (late ? [['la e 'entry0] ['st S 0 e]] [['ld e S 0]]) + [['sub b B e] ['add b b b] ['add b b 1] ['st S (-2 * W) b] ['st S (0 - W) e]]
        + (m < 100 && !(unk && n = 1) ? ()
            (peer r q (rowl n) + [['ld f S (-3 * W)]] + (m < 100 ? (oddto f (rowl n)) ())
             + (rowat n (n = 1 ? 1 2) @ [rp fi] (fi + [['st S (-3 * W) rp]]))
             + [['add sp S (0 - W * (n + 3))]]
             + (n = 1 ? (leave f sp) ([['add j f (2 * W)]] + leave j sp))))
        + (m < 100 ? ([['label (rowl n)]] + (: sq (mk 0) (rowat n 0 @ [ip fi] (fi + [['add sq S (0 - W * (n + 3))]] + leave ip sq)))) ())))
     ; out by stub n, back at the answer in d
     ; ..by way of the slots ds, filled first with the frame's own cell, as good a word as any a
     ; collection may meet: the last slots of the frame by the run of stores before stub n, entered at the
     ; first of them; any other set by a block of its own, which calls alike in n and ds share
     (runl n i) (: k [n i] (elem k (st 'runs) ? 0 (pin st 'runs (k . st 'runs)), name "run\(n)x\(i)"))
     ; the slots of ds under its last run of neighbours up to the frame's top, and where that run starts
     (cut ds) (: r (rev ds) (go l e) (? (two? l) (<l = e - 1 ? (go >l <l) [(rev l) e]) [() e])
       (<r = F - 1 ? (go >r <r) [ds F]))
     (layl n ds) (? (ds = ()) (outl n)
       (ds = map (+ <ds) ^(F - <ds)) (runl n <ds)
       (: k [n ds] i (idx k (st 'lays) 0)
          j (i < 0 ? (pin st 'lays (st 'lays + [k]), #(st 'lays) - 1) i) (name "lay\(j)")))
     (call n d ds) (: Lb (new 0) v (mk 0)
       _ (elem n (st 'outs) ? 0 (pin st 'outs (n . st 'outs)))
       _ (n < 100 || elem (n % 100) (st 'outs) ? 0 (pin st 'outs ((n % 100) . st 'outs)))
       ([['la B Lb] ['jmp (layl n ds)] ['label Lb]] + take + [['ld v S 0] ['add S S W]]
        + (def d @ [x post] (['mov x v] . post))))
     ; a tail call's words laid, [a1..an f] a slot under where the row's apply leaves them: f this
     ; frame's own closure, by the cell the collector keeps in the frame, with no peer on the ring
     ; and none parked, the words move up into the arguments' own slots and the body runs again.
     ; else the row, whose apply counts the turn and yields
     ; no peer: GfAsk clear, bit 0 of the 64-bit flags 8 bytes before reach, its low word on every target (love.h asserts it)
     (peer r q Lo) [['ld r G (ro - 8)] ['and r r 1] ['cmp r 0] ['br 'ne Lo]]
     (again n) (: f (mk 0) c (mk 0) r (mk 0) q (mk 0) t (mk 0) Lo (new 0)
       ([['ld f S (W * (F + a - 1))] ['ld c S W]] + (n = 1 ? () [['add f f (2 * W)]]) + [['cmp f c] ['br 'ne Lo]
          ] + peer r q Lo
        + catmap (i \ [['ld t S (W * (F + i - 1))] ['st S (W * (F + i)) t]]) (rev ^n)
        + [['jmp 'top] ['loop 'top G H S] ['label Lo]]))
     ; ..and tested before a word is laid: the self way stores each argument in its own slot, one
     ; that is its own param not at all, a read an earlier store overwrites taken first
     (selfway h dw dh n) (: c (mk 0) r (mk 0) q (mk 0) t (mk 0) Lo (new 0)
       uh (use h)
       hm (foldl (m \ v \ pin m v (mk 0)) {} dh)
       pre (catmap (v \ (use v @ [u pu] (pu + [['mov (hm v) u]]))) dh)
       (src v) (hm v @ () (use v) x [x ()])
       lay (catmap (w \ (src (w 1) @ [u pu] (pu + [['st S (W * (F + <w)) u]]))) dw)
       (<>uh + [['ld c S W]] + (n = 1 ? [['cmp <uh c]] [['add t <uh (2 * W)] ['cmp t c]]) + [['br 'ne Lo]
          ] + peer r q Lo
        + pre + lay + [['jmp 'top] ['loop 'top G H S] ['label Lo]]))
     ; ..and a head known a closure of n when laid, no peer waiting: each argument stored in the
     ; slot the row's apply would move it to, the frame dropped, out into the head's body
     (dirt h n) (? (getenv "G2T0") 0 (dirk h n))
     ; ..the head read first, and tested when it is not known
     (dirway h dw dh n kn) (: r (mk 0) q (mk 0) j (mk 0) Lo (new 0)
       uh (use h)
       hm (foldl (m \ v \ pin m v (mk 0)) {} dh)
       pre (catmap (v \ (use v @ [u pu] (pu + [['mov (hm v) u]]))) dh)
       (src v) (hm v @ () (use v) x [x ()])
       lay (catmap (w \ (src (w 1) @ [u pu] (pu + [['st S (W * (F + <w)) u]]))) dw)
       go (rise (F + a - n) @ [sp fs] (fs + (n = 1 ? (leave <uh sp) ([['add j <uh (2 * W)]] + leave j sp))))
       (peer r q Lo + <>uh + (kn ? () (oddto <uh Lo)) + pre + lay + go + [['label Lo]]))
     ; a pair in the nursery, from the pool's start up to Hp, takes a store bare; else to Ls
     (young x Ls) (: t (mk 0) [['lea t G eo] ['cmp x t] ['br 'below Ls] ['cmp x H] ['br 'ae Ls]])
     ; ..where the store is the setcup row's, through the barrier: [hole v charm(bb - entry0) entry0] under
     ; Sp, back at v on the stack as a call's answer comes
     (setc x v) (: Lb (new 0) (pin st 'setc 1, [['st S (-4 * W) x] ['st S (-3 * W) v] ['la B Lb] ['jmp 'setc] ['label Lb]] + take))
     (setcs _) (: e (mk 0) b (mk 0) ip (mk 0) sp (mk 0)
       ([['label 'setc] ['ld e S 0] ['sub b B e] ['add b b b] ['add b b 1] ['st S (-2 * W) b] ['st S (0 - W) e]
         ['ld ip G (ro + 13 * W)] ['add sp S (-4 * W)]] + leave ip sp))
     ; the hole in x, to L while it is a charm: no turn yet
     (fairs _) (: e (mk 0) b (mk 0) ip (mk 0) sp (mk 0)
       ([['label 'fairs] ['ld e S 0] ['sub b B e] ['add b b b] ['add b b 1] ['st S (-2 * W) b] ['st S (0 - W) e]
         ['ld ip G (ro + 12 * W)] ['add sp S (-3 * W)]] + leave ip sp))
     (open x b L) [['ld x S ho] ['and b x 1] ['cmp b 0] ['br 'ne L]]
     ; a turn of the loop: the frame's own closure at the head, no peer waiting, room for the pair past a
     ; call's: the pair laid with x and a charm, the arguments stored as the self way stores them, the
     ; pair the hole's cup, or the head where it is the first, and the hole after; the body runs again.
     ; else on into the call
     (turn h ys x) (: n #ys c (mk 0) r (mk 0) q (mk 0) t (mk 0) e (mk 0) p (mk 0) cw (mk 0) k (mk 0) kz (mk 0) hl (mk 0) b (mk 0)
       Lo (new 0) Lf (new 0) Ln (new 0) Ls (new 0) Lg (new 0) Lb (new 0) fo (ro + 16 * W)
       uh (use h)
       _ (fresh 0)
       ux (use x)
       dw (filter (w \ pm (w 1) != <w) (map (z \ [<z >z]) (zip ^n ys)))
       dh (foldl (l \ v \ elem v l ? l (l + [v])) () (hzs dw ()))
       hm (foldl (m \ v \ pin m v (mk 0)) {} dh)
       pre (catmap (v \ (use v @ [u pu] (pu + [['mov (hm v) u]]))) dh)
       (src v) (hm v @ () (use v) g [g ()])
       lay (catmap (w \ (src (w 1) @ [u pu] (pu + [['st S (W * (F + <w)) u]]))) dw)
       sc (setc hl p)
       _ (fresh 0)
       _ (pin st 'fair 1)
       (<>uh + [['ld c S W]] + (n = 1 ? [['cmp <uh c]] [['add t <uh (2 * W)] ['cmp t c]]) + [['br 'ne Lo]]
        ; a peer waiting: g's fair counts the turn as the glaze's loops count theirs, and the fair row
        ; yields in place at its sixteenth refill; what was in a register is read again past it
        + [['ld r G (ro - 8)] ['and r r 1] ['cmp r 0] ['br 'eq Lg]
           ['ld q G fo] ['add q q -1] ['st G fo q] ['cmp q 0] ['br 'gt Lg]
           ['li q 64] ['st G fo q] ['ld q G (fo + W)] ['add q q 1] ['st G (fo + W) q] ['and q q 15] ['cmp q 0] ['br 'ne Lg]
           ['li k 1] ['st S (-3 * W) k] ['la B Lb] ['jmp 'fairs] ['label Lb]] + take + [['add S S W] ['label Lg]]
        + (hz ? [['lea e S W] ['cmp S e] ['br 'below Lo]] [['lea e H (W * (3 + room))] ['cmp S e] ['br 'below Lo]])
        + <>ux + [['ld cw G ro] ['st H 0 cw] ['st H W <ux] ['li kz 1] ['st H (2 * W) kz] ['mov p H] ['add H H (3 * W)]]
        + pre + lay
        + open hl b Lf + young hl Ls + [['st hl (2 * W) p] ['jmp Ln] ['label Ls]]
        + sc + [['ld p S 0] ['add S S W] ['jmp Ln]
                ['label Lf] ['st S hdo p] ['label Ln] ['st S ho p] ['jmp 'top] ['loop 'top G H S] ['label Lo]]))
     ; ..and every return of such a frame: the hole open, the answer is its cup and the head the answer
     (retts _) (: hl (mk 0) b (mk 0) u (mk 0) hd (mk 0) h2 (mk 0) Lp (new 0) Ls (new 0)
       sc (setc hl u)
       ([['label 'rett]] + open hl b Lp + [['ld u S (W * F)]]
        + young hl Ls + [['st hl (2 * W) u] ['ld hd S hdo] ['st S (W * F) hd] ['label Lp]]
        + (rin ? (pin st 'rets 1, [['jmp 'retw]]) (retc 0))
        + [['label Ls]] + sc + [['add S S W] ['ld h2 S hdo] ['st S (W * F) h2]]
        + (rin ? [['jmp 'retw]] (retc 0))))
     (em f) (f @
       ['li d n] (def d @ [x post] (['li x (2 * n + 1)] . post))
       ['param _ _] ()
       ['cap _ _] ()
       ['konst _ _] ()
       ['selfk _] ()
       ['imm _ _] ()
       ['addi d y k] (use y @ [u pre] (def d @ [x post] (pre + [['add x u k]] + post)))
       ['mov d y] (use y @ [u pre] (def d @ [x post] (pre + [['mov x u]] + post)))
       ['dec d y] (use y @ [u pre] (def d @ [x post] (pre + [['add x u -1]] + post)))
       ['cmp y k] (use y @ [u pre] (pre + [['cmp u k]]))
       ['cmpv y k] (use y @ [u pre] (use k @ [v pk] (pre + pk + [['cmp u v]])))
       ['fld d y i] (use y @ [u pre] (def d @ [x post] (pre + [['ld x u (W * i)]] + post)))
       ['chn d] (def d @ [x post] (['ld x G ro] . post))
       ['rch d k] (def d @ [x post] (['ld x G (ro + W * k)] . post))
       ['op3 o d y k] (use y @ [u pre] (use k @ [v pk] (def d @ [x post] (pre + pk + [[o x u v]] + post))))
       ['odd d y] (use y @ [u pre] (def d @ [x post] (pre + [['and x u 1]] + post)))
       ; the product's word in d, o 0 where it stayed a fixnum
       ['mulv d o y k] (use y @ [u pre] (use k @ [v pk] (def d @ [x post] (def o @ [xo po]
         (: a (mk 0) b (mk 0) p (mk 0) t (mk 0)
            (pre + pk + [['add a u -1] ['mov b v] ['sar b 1] ['mulf p xo a b t] ['add x p 1]] + post + po))))))
       ['divv q d y k] (use y @ [u pre] (use k @ [v pk] (def d @ [x post]
         (: a (mk 0) b (mk 0) p (mk 0) t (mk 0)
            (pre + pk + [['mov a u] ['sar a 1] ['mov b v] ['sar b 1] (q == 'div ? ['div p a b] ['rem p a b t]) ['add x p p] ['add x x 1]] + post)))))
       ['sari d y k] (use y @ [u pre] (def d @ [x post] (pre + [['mov x u] ['sar x k] ['and x x -2] ['add x x 1]] + post)))
       ; n words at Hp and a call's room past them, or below
       ['hav n] (: t (mk 0) (hz ? (pin st 'havz (st 'havz + 1), [['lea t S W] ['cmp S t]]) [['lea t H (W * (n + room))] ['cmp S t]]))
       ['cons d c y k] (use c @ [uc pc] (use y @ [u pre] (use k @ [v pk] (def d @ [x post]
         (pc + pre + pk + [['st H 0 uc] ['st H W u] ['st H (2 * W) v] ['mov x H] ['add H H (3 * W)]] + post)))))
       ['br c L] [['br c (lab L)]]
       ['jmp L] [['jmp (lab L)]]
       ['label L] (fresh 0, [['label (lab L)]])
       ['ret y] (use y @ [u pre] (pre + [['st S (W * F) u]] + (? trm [['jmp 'rett]] rin (pin st 'rets 1, [['jmp 'retw]]) (retc 0))))
       ['trm h ys x] (trm && turns pm f ? (turn h ys x) ())
       ; n arguments at once: [a1..an f off entry0] and the interpreter's own n-ary apply
       ['apn d h ys] (: n #ys
         as (catmap (z \ (use >z @ [u pu] (pu + [['st S (W * (<z - n - 3)) u]]))) (zip ^n ys))
         hf (use h @ [fh pf] (pf + [['st S (-3 * W) fh]]))
         _ (fresh 0)
         ds (late ? (map (+ base) (filter (i \ !(any (v \ peep col v 0 = i && wrote d v) hs)) ^nh) + (wrote d 'fr ? () (map (+ (base + nh)) ^(stage + wide)))) ())
         (as + hf + call (n + 100 * dirk h n) d ds))
       ; ..and its tail: [a1..an f] laid under the return cell, the frame dropped. a read an earlier
       ; word overwrites is taken first, to a register, or past three of them to the staging slots
       ['tapn h ys] (: n #ys ws (words f) hv (haz f) far (#hv > 3)
         dw (filter (w \ pm (w 1) != <w) (map (z \ [<z >z]) (zip ^n ys)))
         dh (foldl (l \ v \ elem v l ? l (l + [v])) () (hzs dw ()))
         sf (mine f && #dh < 4 ? (selfway h dw dh n) ())
         _ (sf = () ? 0 (fresh 0))
         ; the hole open, no tail call but the self way's: the call, and its answer returned
         cw (trm ? (: Lt (new 0) hl (mk 0) b (mk 0) d (mint 0)
                      ca (em ['apn d h ys])  cr (em ['ret d])  _ (fresh 0)
                      (open hl b Lt + ca + cr + [['label Lt]])) ())
         tw (filter (w \ pm (w 1) != <w) (map (z \ [(a - n + <z) >z]) (zip ^n ys)))
         th (foldl (l \ v \ elem v l ? l (l + [v])) () (hzs tw ()))
         kn (dirt h n)
         dr (? (kn && #th < 4) (dirway h tw th n 1) (unkt && n = 1 && #th < 3) (dirway h tw th n 0) ())
         _ (dr = () ? 0 (fresh 0))
         hm (foldl (m \ z \ (pin m >z (far ? (W * (base + hb + nh + <z)) (mk 0)))) {} (zip ^#hv hv))
         pre (catmap (v \ (use v @ [u pu] (pu + [(far ? ['st S (hm v) u] ['mov (hm v) u])]))) hv)
         (src v) (hm v @ () (use v) x (far ? (: t (mk 0) [t [['ld t S x]]]) [x ()]))
         (sf + cw + dr + pre + catmap (w \ (src (w 1) @ [u pu] (pu + [['st S (W * (F + <w)) u]]))) ws
          + (mine f && sf = () ? (again n) ())
          + (rowat n 3 @ [ip fi] (rise (F + a - n - 1) @ [sp fs] (fi + fs + leave ip sp)))))
       _ (scare 'frame f))
     ; the answer at the frame's top, out by the closure's own ret cell
     (retc _) (rise F @ [sp fs] (: ip (mk 0)
       ([(leaf ? ['add ip I (2 * W)] ['ld ip S W])] + (leaf ? () [['add ip ip (2 * W)]]) + fs + leave ip sp)))
     ; ..or, the return cell one of the rows' resume cells, straight back into the native that called:
     ; its entry and the label's offset the two words under, as the cell would read them. a native
     ; leaves its caller the room it had, so none is asked for here
     (retw _) (: k (mk 0) rr (mk 0) d (mk 0) sp (mk 0) off (mk 0) e (mk 0) u (mk 0) Lf (new 0)
       ([['label 'retw] ['ld k S (W * (F + a))] ['ld d k 0] ['ld rr G (ro + 12 * W)] ['ld rr rr (52 * W)] ['cmp d rr] ['br 'eq Lf]]
        + retc 0
        + [['label Lf] ['ld off S (W * (F + a + 1))] ['ld e S (W * (F + a + 2))] ['sar off 1] ['add e e off] ['ld u S (W * F)] ['st S (W * (F + a + 2)) u]
           ['add sp S (W * (F + a + 2))] ['mov Sr sp] ['mov Ir k] ['mov Tr e] ('cuse . Tr . marks) '(ret)]))
     body (catmap em us)
     t (mk 0) z (mk 0) e (mk 0) p (mk 0) q (mk 0)
     ; a leaf's slots hold nothing a collection could meet; a frame's are charms until written
     pro ([['label 'entry0]] + take + [['mov I Ir]]
          + (F = 0 && ke = 0 ? () ([['lea t H (W * (F + (leaf ? 0 room) + (ke = 0 ? 0 (3 * ke + room))))] ['cmp S t] ['br 'below 'twin]]
                                    + (F = 0 ? () [['add S S (0 - W * F)]])))
          + (leaf ? () late [['st S W I] ['ld p I (4 * W)] ['st S (2 * W) p]]
                ((F > 3 ? [['li z 1]] ()) + map (i \ ['st S (W * i) z]) (les ^F '(0 1 2))
                 + [['la e 'entry0] ['st S 0 e] ['st S W I] ['ld p I (4 * W)] ['st S (2 * W) p]])))
     ; short of room at the entry: the twin on the entry frame, past its cur pair when it has one
     twin (F = 0 && ke = 0 ? () ([['label 'twin] ['ld q I W]] + (a = 1 ? () [['add q q (2 * W)]]) + leave q S))
     _ (a < 1 ? (scare 'frame-arity a) 0)
     cz (mk 0)
     lays (catmap (z \ (: k >z c (cut (k 1)) ([['label (name "lay\(<z)")] ['ld cz S W]] + map (i \ ['st S (W * i) cz]) <c + [['jmp (c 1 = F ? (outl <k) (runl <k (c 1)))]])))
                  (zip ^#(st 'lays) (st 'lays)))
     (run n) (: is (map (k \ k 1) (filter (k \ <k = n) (st 'runs)))
       (is = () ? () (catmap (i \ ((elem i is ? [['label (name "run\(n)x\(i)")] ['ld cz S W]] ()) + [['st S (W * i) cz]])) (map (+ (foldl min F is)) ^(F - foldl min F is)))))
     rts (trm ? (retts 0) ())
     scs ((st 'setc ? (setcs 0) ()) + (st 'fair ? (fairs 0) ()))
     stubs (lays + catmap (n \ run n + out n) (rev (sort (st 'outs))) + rts + scs + (st 'rets ? (retw 0) ()))   ; an upper entry before its row
     {'fs (pro + (self ? '((label top)) ()) + body + stubs + twin) 'pool (s 'pool) 'ar a 'slots F 'self self 'trm trm 'late late 'resv ke 'havz (st 'havz)})
   frame))
)
