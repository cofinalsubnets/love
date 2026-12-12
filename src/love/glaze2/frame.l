; frame: vlo's answer -> lo.l's forms for one native, the frame and the call protocol laid. every
; value is a tagged word; a vreg live into a call sits in a love-stack slot the GC scans, and no
; register holds one across a safepoint. the roles (g ip hp sp) are vregs, taken off their
; registers at the entry and at each resume label (cdef) and put back at each way out (cuse, then
; a ret the tail swaps for a jmpr of tmp once its allocator is done; a la of a label here it swaps
; for a lar). the callee-saved registers ride each cdef and cuse, so no allocator takes one
;   the frame, from Sp up: [x off entry0] the fair record, kept; the own cell; the pool; the
;   homes; then the captures, the params and the return cell as the caller left them
;   a call lays [x f charm(bb - entry0) entry0] under Sp and leaves through the resume thread; a
;   call short of room asks the in-place fair for it first, off the kept record
;   (frame r o): r vlo's answer; o 'mk a fresh vreg, 'row the target's roles and its 'keep, the callee-saved
;   registers, 'w the word, 'ro reach's offset in g, 'miss every reserve misses once
;   -> 'fs the forms, 'pool what the extras list holds, in order: (k i) vlo's
;   constant, (q v) a value, (prim n) a primitive by name, (inner i) an inner lambda; 'ar the arity
(module 'glaze2
(: frame (:
   (idx v l i) (? (atom? l) -1 (<l = v) i (idx v >l (i + 1)))
   (uni a b) (foldl (s \ x \ elem x s ? s (x . s)) a b)
   (les a b) (filter (x \ !(elem x b)) a)
   ; -- the u forms: (li d n) (konst d p) (param d i) (cap d i) (ap d f x) (tap f x) (ret x)
   ;    (dec d x), and lo's mov cmp br jmp label --
   (pidx s p) (: l (s 'pool) i (idx p l 0) (i < 0 ? (pin s 'pool (l + [p]), #l) i))
   (kon s p) (: d (mint 0) [d [['konst d (pidx s p)]]])
   ; f applied to each of xs in turn, the last answer in d
   (apps d f xs) (two? xs ? (two? >xs ? (: t (mint 0) (['ap t f <xs] . apps d t >xs)) [['ap d f <xs]]) [['mov d f]])
   (prim s d n xs) (kon s ['prim n] @ [p fs] (fs + apps d p xs))
   (un s f) (f @
     ['vparam d i] [['param d i]]
     ['vcap d i] [['cap d i]]
     ['vconst d k] [['konst d (pidx s ['k k])]]
     ['vlate d n] (kon s ['q n] @ [c fs] (fs + prim s d 'late [c]))
     ['vcall d h as] (1 < #as && #as < 9 ? [['apn d h as]] (apps d h as))
     ['vtail h as] (: t (mint 0) (? (1 < #as && #as < 9) [['tapn h as]]
                                   (two? >as) (apps t h (init as) + [['tap t (last as)]])
                                   [['tap h <as]]))
     ['vtruth d x] (: t (mint 0) (prim s t 'truth [x] + [['dec d t]]))
     ['vclos d i cs] (: h (kon s ['inner i])
                        ks (map (c \ (c = () ? (kon s ['q ()]) [c ()])) cs)
                        (<>h + catmap (k \ <>k) ks + prim s d 'clos (<h . map cap ks)))
     ['vcapset c i x] (: n (mint 0) t (mint 0) (['li n i] . prim s t 'capset [c n x]))
     ['vdef n x] (kon s ['q n] @ [c fs] (: t (mint 0) (fs + prim s t 'def [c x])))
     ['vret x] [['ret x]]
     _ [f])
   ; a u form's [reads defs]
   (rd f) (f @
     ['ap d h x] [[h x] [d]]   ['tap h x] [[h x] ()]   ['ret x] [[x] ()]
     ['apn d h xs] [(h . xs) [d]]   ['tapn h xs] [(h . xs) ()]
     ['mov d x] [[x] [d]]      ['dec d x] [[x] [d]]    ['cmp x _] [[x] ()]
     ['li d _] [() [d]]   ['konst d _] [() [d]]   ['param d _] [() [d]]   ['cap d _] [() [d]]
     _ [() ()])
   ; the vregs live into a call or a tail call, by one walk from the end: vlo's branches all go
   ; forward. what is left to registers is a few at once, so an allocator never spills
   (homes us) (: labs {}
     (go l live acc) (? (atom? l) acc
       (: f <l p (rd f) in (uni (les live (p 1)) (p 0))
          (f @ ['label L] (pin labs L live, go >l live acc)
               ['jmp L] (go >l (labs L) acc)
               ['br _ L] (go >l (uni live (labs L)) acc)
               (('tap || 'tapn) . _) (go >l (p 0) (uni acc (p 0)))
               ('ret . _) (go >l (p 0) acc)
               (('ap || 'apn) . _) (go >l in (uni acc in))
               _ (go >l in acc))))
     (rev (go (rev us) () ())))
   (frame r o) (:
     s {'pool ()}
     us (catmap (f \ un s f) (r 'fs))
     hs (homes us)
     W (o 'w) mk (o 'mk) row (o 'row) ro (o 'ro)
     Gr (row 'g) Ir (row 'ip) Hr (row 'hp) Sr (row 'sp) Tr (row 'tmp)
     nc (r 'nc) a (nc + r 'np)
     ; a tail call wider than this frame's own arguments lays its words over the top of the frame: pad
     pad (foldl (m \ f \ (f @ ['tapn _ xs] (max m (#xs + 1 - a)) _ m)) 0 us)
     F (5 + #hs + pad)
     G (mk 0) H (mk 0) S (mk 0) I (mk 0)
     vm {} lm {} ln {'n 0}
     (lab L) (lm L @ () (: n (name "f\(ln 'n)") (pin ln 'n (ln 'n + 1), pin lm L n, n)) n n)
     (new _) (lab (mint 0))
     (home v) (: i (idx v hs 0) (i < 0 ? () (W * (5 + i))))
     (reg v) (vm v @ () (: x (mk 0) (pin vm v x, x)) x x)
     ; a read: [the vreg, the forms before]; a write: [the vreg, the forms after]
     (use v) (home v @ () [(reg v) ()] off (: t (mk 0) [t [['ld t S off]]]))
     (def v) (home v @ () [(reg v) ()] off (: t (mk 0) [t [['st S off t]]]))
     marks ([Gr Ir Hr Sr] + row 'keep)
     take [('cdef . marks) ['mov G Gr] ['mov H Hr] ['mov S Sr]]
     ; out by the cell at ip, Sp at sp
     (leave ip sp) (: t (mk 0)
       [['ld t ip 0] ['mov Sr sp] ['mov Hr H] ['mov Gr G] ['mov Ir ip] ['mov Tr t] ('cuse . Tr . marks) '(ret)])
     (rise n) (n = 0 ? [S ()] (: t (mk 0) [t [['add t S (W * n)]]]))
     ; charm(L - entry0) into b, entry0 into e, off the kept record
     (off b e L) [['la b L] ['ld e S (2 * W)] ['sub b b e] ['add b b b] ['add b b 1]]
     ; the stubs, one a blob: a site leaves its resume label in B and jumps. door asks the in-place
     ; fair for the largest record; (out n) lays the record's tail and leaves by the n-ary row, 1 the resume thread
     B (mk 0) st {'door 0 'outs ()}
     need (foldl (m \ f \ (f @ ['apn _ _ xs] (max m (#xs + 3)) _ m)) 4 us)
     (rowat n k) (: ip (mk 0) [ip [['ld ip G (ro + 12 * W)] ['add ip ip (W * (4 + 6 * (n - 2) + k))]]])
     (outl n) (name "out\(n)")
     (out n) (: b (mk 0) e (mk 0) sp (mk 0) k (n = 1 ? 4 (n + 3))
       ipf (n = 1 ? (: ip (mk 0) [ip [['ld ip G (ro + 8 * W)]]]) (rowat n 0))
       ([['label (outl n)] ['ld e S (2 * W)] ['sub b B e] ['add b b b] ['add b b 1] ['st S (-2 * W) b] ['st S (0 - W) e]]
        + <>ipf + [['add sp S (0 - W * k)]] + leave <ipf sp))
     doorfs (: t (mk 0) b (mk 0) e (mk 0) ip (mk 0)
       ([['label 'door] ['li t (2 * need + 1)] ['st S 0 t] ['ld e S (2 * W)] ['sub b B e] ['add b b b] ['add b b 1] ['st S W b]
         ['ld ip G (ro + 12 * W)] ['add ip ip (2 * W)]] + leave ip S))
     ; a call's room: the check, its miss cold, and under 'miss the door once first
     (room k) (: Lc (new 0) Lm (new 0) Lr (new 0) t (mk 0)
       _ (pin st 'door 1)
       _ (pin cold 'fs (cold 'fs + [['label Lm] ['la B Lr] ['jmp 'door] ['label Lr]] + take + [['jmp Lc]]))
       ((o 'miss ? (: Ld (new 0) ([['la B Ld] ['jmp 'door] ['label Ld]] + take)) ())
        + [['label Lc] ['lea t H (k * W)] ['cmp S t] ['br 'below Lm]]))
     ; out by stub n, back at the answer in d
     (call n d) (: Lb (new 0) v (mk 0)
       _ (elem n (st 'outs) ? 0 (pin st 'outs (n . st 'outs)))
       ([['la B Lb] ['jmp (outl n)] ['label Lb]] + take + [['ld v S 0] ['add S S W]]
        + (def d @ [x post] (['mov x v] . post))))
     cold {'fs ()}
     (em f) (f @
       ['li d n] (def d @ [x post] (['li x (2 * n + 1)] . post))
       ['param d i] (def d @ [x post] (['ld x S (W * (F + nc + i))] . post))
       ['cap d i] (def d @ [x post] (['ld x S (W * (F + i))] . post))
       ['konst d p] (def d @ [x post] (: t (mk 0)
         ([['ld t S (4 * W)]] + map (_ \ ['ld t t (2 * W)]) ^p + [['ld x t W]] + post)))
       ['mov d y] (use y @ [u pre] (def d @ [x post] (pre + [['mov x u]] + post)))
       ['dec d y] (use y @ [u pre] (def d @ [x post] (pre + [['add x u -1]] + post)))
       ['cmp y k] (use y @ [u pre] (pre + [['cmp u k]]))
       ['br c L] [['br c (lab L)]]
       ['jmp L] [['jmp (lab L)]]
       ['label L] [['label (lab L)]]
       ['ret y] (use y @ [u pre] (rise F @ [sp fs] (: ip (mk 0)
         (pre + [['st S (W * F) u] ['ld ip S (3 * W)] ['add ip ip (2 * W)]] + fs + leave ip sp))))
       ; a tail call: a cell is entered on [x ret]; a number rides the drive over [x f ret]
       ['tap h y] (use h @ [fh pf] (use y @ [u pu] (: t (mk 0) k (mk 0) ip (mk 0) Lo (new 0) top (F + a)
         (pf + pu + [['li k 1] ['mov t fh] ['and t t k] ['cmp t 0] ['br 'ne Lo] ['st S (W * (top - 1)) u]]
          + (rise (top - 1) @ [sp fs] (fs + leave fh sp))
          + [['label Lo] ['st S (W * (top - 2)) u] ['st S (W * (top - 1)) fh] ['ld ip G (ro + 7 * W)]]
          + (rise (top - 2) @ [sp fs] (fs + leave ip sp))))))
       ['ap d h y] (room 4 + (use h @ [fh pf] (use y @ [u pu] (pf + pu + [['st S (-4 * W) u] ['st S (-3 * W) fh]]))) + call 1 d)
       ; n arguments at once: [a1..an f off entry0] and the interpreter's own n-ary apply
       ['apn d h ys] (: n #ys
         (room (n + 3)
          + catmap (z \ (use >z @ [u pu] (pu + [['st S (W * (<z - n - 3)) u]]))) (zip ^n ys)
          + (use h @ [fh pf] (pf + [['st S (-3 * W) fh]]))
          + call n d))
       ; ..and its tail: [a1..an f] laid under the return cell, the frame dropped
       ['tapn h ys] (: n #ys lo (F + a - n - 1)
         (catmap (z \ (use >z @ [u pu] (pu + [['st S (W * (lo + <z)) u]]))) (zip ^n ys)
          + (use h @ [fh pf] (pf + [['st S (W * (lo + n)) fh]]))
          + (rowat n 3 @ [ip fi] (rise lo @ [sp fs] (fi + fs + leave ip sp)))))
       _ (scare 'frame f))
     body (catmap em us)
     t (mk 0) z (mk 0) e (mk 0) p (mk 0) q (mk 0)
     pro ([['label 'entry0]] + take + [['mov I Ir] ['lea t H (W * F)] ['cmp S t] ['br 'below 'twin]
           ['add S S (0 - W * F)] ['li z 1]]
          + map (i \ ['st S (W * i) z]) (les ^F '(2 3 4))
          + [['la e 'entry0] ['st S (2 * W) e] ['st S (3 * W) I] ['ld p I (4 * W)] ['st S (4 * W) p]])
     ; short of room at the entry: the twin on the entry frame, past its cur pair when it has one
     twin ([['label 'twin] ['ld q I W]] + (a = 1 ? () [['add q q (2 * W)]]) + leave q S)
     _ (a < 1 ? (scare 'frame-arity a) 0)
     stubs ((st 'door ? doorfs ()) + catmap out (st 'outs))
     {'fs (pro + body + cold 'fs + stubs + twin) 'pool (s 'pool) 'ar a 'slots F})
   frame))
)
