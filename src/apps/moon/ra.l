; src/apps/moon/ra.l -- the backend's allocator over lo.l's forms: liveness per form, live
; ranges with holes per vreg, linear scan in start order, and a spilled vreg reloaded at every
; touch, the scan then run again. a physical register's live points bar every vreg live at one
(module 'moon
(borrow 'holo)
(:

   ; each target's files, caller-saved first: a callee-saved one costs its save. every x64 xmm is
   ; caller-saved; a64 keeps r4 out (a4ize reads it as the frame base), x15 to the callr park, x16-x18
   ; to holo and the platform, d8-d15 for their saves; riscv keeps r4 out likewise and t4 (r12) to the
   ; park, and its float file is caller-saved whole; t32 keeps r4 out, r12 to the park and holo, d15
   ; to holo's scratch, and takes d8-d14 last, callee-saved; t32 takes r4 last, by a name of
   ; its own, q4, that a4ize spells r4 once the frame's r4 is fp
   (ragp g) (t2c? g && !(abl? g 't2q4) ? '(r0 r1 r2 r3 r5 r6 r7 r8 r9 r10 q4) (tf g 'ragp))
   (ragf g) (tf g 'ragf)
   (rapool g) (ragp g + ragf g)
   ; what a call clobbers: the caller-saved gp file and every float register the pool takes, but t32's d8 up
   ; and their odd halves
   (racl g) (wasm? g && !(abl? g 'wclob) ? '(r0 r1 f0 f1)
               (lvgp g + (aa32? g ? (filter (r \ !(elem r '(f8 f9 f10 f11 f12 f13 f14 f24 f25 f26 f27 f28 f29 f30))) (ragf g)) (ragf g))))
   ; the vregs lo.l mints: %nK on the gp file, %wK on the float file. a mint marks its vreg in the
   ; fn's 'lovt, a float one in 'lovf too, so a test is a lookup; the laws plant theirs by lomark
   (lomk g) (peep g 'lon 0 @ k (pin g 'lon (k + 1), lomark g 0 (name "%n\(k)")))
   (lomkf g) (peep g 'lon 0 @ k (pin g 'lon (k + 1), lomark g 1 (name "%w\(k)")))
   (lotab g k) (g k @ () (: t {} (pin g k t, t)) t t)
   (lomark g fl v) (pin (lotab g 'lovt) v 1, (fl ? (pin (lotab g 'lovf) v 1)), v)
   ; a symbol orders by its spelling, so a prefix is a range: the float file f0..f9..
   vf0 (name "f0") vf1 (name "f:") vw0 (name "%w") vw1 (name "%x")
   ; ..and by spelling, where no fn is at hand: lomv's callers
   (lofr0? x) (nom? x && (vw0 <= x && x < vw1 || vf0 <= x && x < vf1))
   (lovr? g x) (nom? x && g 'lovt x = 1)
   (lofr? g x) (nom? x && (g 'lovf x = 1 || vf0 <= x && x < vf1))
   ; the unit's pool as a set, and a call's clobbers in it, laid once per unit
   (rasets g) (g 'rasets @
                 () (: p (rapool g) s [(foldl (t \ r \ pin t r 1) {} p) (filter (r \ elem r p) (racl g))]
                       (pin g 'rasets s, s))
                 s s)
   (raok? g x) (lovr? g x || (<(rasets g)) x)
   ; the float forms rdsp does not see: two-address ops, copies, compares, the gp crossings
   rafbin '(addsd subsd mulsd divsd minsd maxsd addss subss mulss divss minss maxss xorpd andpd unpcklpd movhlps)
   ; the three-address ops, and those of them that commute
   raalu '(add sub and or xor imul)
   racomm '(add and or xor imul)
   ; the ops a double rides: on t32sp their float vregs keep a whole d
   rawide '(movapd movsd movupd ldsd stsd ldsdx stsdx ldsdl movqrr movrrq movqxr movqrx cvtss2sd cvtsd2ss cvtsi2sd
            cvtui2sd cvttsd2si cvttsd2ui addsd subsd mulsd divsd minsd maxsd ucomisd sqrtsd xorpd andpd)
   rafmv '(movapd movsd movss negss cvtss2sd cvtsd2ss cvth2ss cvtss2h cvth2sd cvtsd2h cvtsi2sd cvtsi2ss cvtui2sd cvtui2ss movqxr movdxr cvttsd2si cvttss2si cvttsd2ui cvttss2ui movqrx movdrx)
   ; each head's own shape, the rest rdsp's
   raky (: (cls t k ops) (foldl (t \ op \ pin t op k) t ops)
           t0 (cls (cls (cls (cls (cls (cls (cls (cls (cls {} 'fbin rafbin) 'fmv rafmv) 'div divops) 'ctl '(jmp br label))
                 'ucom '(ucomisd ucomiss)) 'fld '(ldsd ldss)) 'fst '(stsd stss)) 'fldx '(ldsdx ldssx)) 'fstx '(stsdx stssx))
           (foldl (t \ op \ pin t op op) t0 '(cuse cdef clo fix call callr ret movqrr movrrq ldsdl)))
   ; a form's [reads defs] over the file and the vregs | 'bad. the answer is the form's own but at
   ; an exit (the fn's return registers), so the unit keeps the rest by their value
   (raops g f)
    (? (!(two? f) || elem <f '(ret pop)) (raops0 g f)
       (: m (g 'raopm @ () (pin g 'raopm {}, g 'raopm) m m)
          (m f @ () (raops0 g f @ r (pin m f r, r)) r r)))
   (raops0 g f)
    ((: (gen f) (rdsp g f @ 'bar 'bad (u . d . _) [u d])
        (two? f ? (raky <f @
                     () (gen f)
                     'cuse [>f ()]
                     'clo [() ()]
                     'cdef [() >f]
                     'fix (f @ ('fix . u . d . _) [u d] _ (gen f))
                     'movqrr (f @ [_ d a b] [[a b] [d]] _ (gen f))
                     'movrrq (f @ [_ a b s] [[s] [a b]] _ (gen f))
                     'call 'call
                     'callr (f @ ('callr . r . _) [[r] 'call] _ (gen f))
                     'ret [(peep g 'loret '(r0)) ()]
                     'fbin (f @ [_ d s] [[d s] [d]] _ (gen f))
                     'fmv (f @ [_ d s] [[s] [d]] _ (gen f))
                     'ucom (f @ [_ a b] [[a b] ()] _ (gen f))
                     'fld (f @ [_ d b _] [[b] [d]] _ (gen f))
                     'fst (f @ [_ b _ v] [[b v] ()] _ (gen f))
                     'fldx (f @ [_ d b i _ _] [[b i] [d]] _ (gen f))
                     'fstx (f @ [_ b i _ _ v] [[b i v] ()] _ (gen f))
                     'ctl [() ()]
                     'ldsdl (f @ [_ d _] [() [d]] _ (gen f))
                     'div (f @ (_ . d . a . b . t) (x86? g ? [[a b] [d 'r0]] [[a b] (d . t)]) _ (gen f)))
           (gen f))) @
     'bad 'bad
     'call [() <>(rasets g)]
     [u 'call] [(filter (raok? g) u) <>(rasets g)]
     [u d] [(filter (raok? g) u) (filter (raok? g) d)])

   ; -- sorted int sets --
   (ramin a b) (? (atom? a) () (atom? b) a
                  (<a < <b) (<a . ramin >a b)
                  (<b < <a) (ramin a >b)
                  (ramin >a >b))
   (raset l) (foldl (s \ x \ vun s [x]) () l)
   ; positions, descending with repeats -> ranges [s e] ascending, neighbours joined
   (rarng l) (foldl (a \ p \ (a @ ([s e] . u) (p = s || p + 1 = s ? ([p e] . u) ([p p] . a)) _ [[p p]])) () l)
   ; two ascending range lists share a position
   (raovl a b)
    (? (atom? a || atom? b) ()
       (: x <a y <b
          (? (x 1 < y 0) (raovl >a b)
             (y 1 < x 0) (raovl a >b)
             1)))

   ; a fn's blocks, descending, as [first last]: each form runs on to the next but a block's last
   (rablocks sc n)
    (: lead (foldl (t \ i \ (sc i @ ([j] && j = i + 1) t
                                js (map (j \ pin t j 1) js, pin t (i + 1) 1, t))) (pin {} 0 1) ^n)
       (go l) (l @ (s . u) ([s ((u @ (t . _) t _ n) - 1)] . go u) _ ())
       (rev (go (filter lead ^n))))

   ; one round: ids, liveness, hulls, the scan -> [loc spills calls] | 'bad, calls: per call the
   ; spilled vregs it outlives
   ; the line marks take no position; calls' positions come back counting them
   (raround g fs nosp)
    (? !(any dlab? fs) (raround1 g fs nosp)
       (raround1 g (filter (f \ !(dlab? f)) fs) nosp @
          [loc sp cr] (: back {}
                         _ (foldl ([i j] \ f \ (dlab? f ? [i (j + 1)] (cr i @ () 0 xs (pin back j xs), [(i + 1) (j + 1)]))) [0 0] fs)
                         [loc sp back])
          r r))
   (raround1 g fs nosp)
    (: n #fs
       ft {} _ (foldl (i \ f \ (pin ft i f, i + 1)) 0 fs)
       ids {} nms {}
       (id x) (peep ids x -1 @ -1 (peep nms 'n 0 @ j (pins nms 'n (j + 1) j x, pin ids x j, j)) k k)
       _ (map id (rapool g))
       ud (: t {}
             (go i) (n <= i ? t
                       (raops g (ft i) @ 'bad 'bad
                          [u d] (pin t i [(raset (map id u)) (raset (map id d))], go (i + 1))))
             (go 0))
       (ud @ 'bad 'bad
          _ (: sc (vsucc fs)
               bs (rablocks sc n)
               ; a block's reads before any write in it, and its writes, by its first form
               (bud1 s i a w) (ud i @ [u d] (: a2 (vun u (ramin a d)) w2 (vun w d)
                                               (i = s ? [a2 w2] (bud1 s (i - 1) a2 w2))))
               bud (foldl (t \ b \ (b @ [s e] (pin t s (bud1 s e () ())))) {} bs)
               lin {} lout {}
               (sweep l chg)
                (l @ ([s e] . u)
                      (: o (foldl (a \ j \ vun a (lin j)) () (sc e))
                         li (bud s @ [a w] (vun a (ramin o w)))
                         c2 (#li != #(lin s) ? 1 chg)
                         (pin lout s o, pin lin s li, sweep u c2))
                     _ chg)
               (fix _) (sweep bs 0 @ 1 (fix 0) 0)
               _ (fix 0)
               np #(rapool g)
               ; each id's live positions as ranges, with the holes between them, laid last to first
               lo {} hi {} rg {}
               (add x s e) ((rg x @ ([a b] . u) (e + 1 = a ? (pin rg x ([s b] . u)) (pin rg x ([s e] . rg x)))
                                    _ (pin rg x [[s e]], x < np ? 0 (pin hi x e))),
                            x < np ? 0 (pin lo x s))
               ; a sub's right side outlives its def, which may not overwrite it before the subtract;
               ; a remainder's scratch is written before its operands are done
               (late i) (ft i @ (['sub _ _ b] && raok? g b) [(id b)]
                                ((op _ a b _) && elem op '(rem urem) && !(x86? g)) (map id (filter (raok? g) [a b]))
                                _ ())
               ; open: each id live here, to the end of its range. a form touches only what it names
               (blk s e)
                (: op {}
                   (on x p) (op x @ () (pin op x p) _ 0)
                   (step i)
                    (ud i @ [u d]
                       (: p (2 * i + 1)
                          (map (x \ on x p) d,
                           map (x \ (op x != () || elem x u ? (on x p) (add x p p))) (late i),
                           map (x \ (nelem x u ? (add x p (op x), pin op x ()))) d,
                           map (x \ on x (2 * i)) u,
                           s < i ? (step (i - 1)))))
                   (map (x \ pin op x (2 * e + 1)) (lout s),
                    step e,
                    map (x \ (op x @ () 0 t (add x (2 * s) t))) (keys op)))
               _ (foldl (_ \ b \ (b @ [s e] (blk s e))) 0 bs)
               ; the copies hint their two sides together, a three-address op its def to its left
               ; side (either side when it commutes); a divide's quotient never takes rdx
               hint {} forb {}
               (link x y) (pin hint x (y . hint x))
               (link2 a b) (raok? g a && raok? g b ? (: x (id a) y (id b) (link x y, link y x)))
               _ (map (f \ (f @ [('mov || 'movapd || 'movss) a b] (link2 a b)
                                ([op d a b] && elem op raalu) (link2 d a, elem op racomm ? (link2 d b))
                                ((op . d . _) && elem op divops && x86? g) (pin forb (id d) ['r2])
                                0)) fs)
               vs (sortby (a \ b \ lo a < lo b || lo a = lo b && a < b) (filter (x \ np <= x) (keys lo)))
               loc {}
               ; x the interval being placed: nothing before it matters to later ones either, so y's
               ; ranges behind it are passed for good
               cu {}
               (past l p) (l @ ([_ e] . u) (e < p && two? u ? (past u p) l) _ l)
               (ovl? x y) (raovl (rg x) (past (cu y @ () (rg y) c c) (lo x) @ l (pin cu y l, l)))
               ; t32sp: a vreg a double op names is wide, takes an even single, and holds its odd
               ; half too; any other single takes either. two singles at one d's halves clash only
               ; when one of them is wide
               wv {}
               (wmark x) (lovr? g x && lofr? g x ? (pin wv (id x) 1) 0)
               _ (sp64? g ? (map (f \ (two? f && elem <f rawide ? (map wmark >f)
                                        (f @ ('fix . u . d . _) (map wmark (u + d)) _ 0))) fs))
               (wid? x) (peep wv x 0 = 1)
               (al r) (sp64? g ? (rafo g r))
               (clash? x r y) (ovl? x y && (loc y = r || (al r @ () () a (loc y = a && (wid? x || wid? y)))))
               (fits? r x) (nelem r (forb x) && !(ovl? x (id r)) && (al r @ () 1 a (wid? x || lofo? r ? !(ovl? x (id a)) 1)))
               (free? r x act) (!(any (clash? x r) act) && fits? r x)
               (flx x fl) (wid? x ? (filter (r \ !(lofo? r)) fl) fl)
               (pick l x act) (l @ (r . u) (free? r x act ? r (pick u x act)) _ ())
               (hreg x fl) (filter (r \ elem r fl) (map (y \ y < np ? (nms y) (loc y)) (hint x)))
               ; a spill's weight: its touches, each 8^loop depth, a branch's cold way down to a sixteenth
               spn (raspans fs) fqw (rafreq g fs sc)
               wt (foldl (t \ i \ ((vwt spn i @ v (max (v / 16) (min v (fqw i)))) @ w (ud i @ [u d] (map (x \ pin t x (peep t x 0 + w)) (vun u d), t)))) {} ^n)
               (wt? x) (peep wt x 0)
               ; coalescing: a copy's two sides take one interval where their ranges never meet, the
               ; heaviest copies first; the scan places the one and the copy goes. org keeps a merged
               ; interval's own ranges for the calls it outlives
               rep {} org {} mem {}
               (find x) (rep x @ () x r (find r))
               (rmerge a b) (? (atom? a) b (atom? b) a (<<a < <<b) (<a . rmerge >a b) (<b . rmerge a >b))
               (cls x) (lofr? g (nms x))
               ; a cmov's two sides never share a register
               ap (foldl (t \ f \ (f @ (['cmov _ x y] && lovr? g x && lovr? g y) (: a (id x) b (id y) (pin t a (b . peep t a ()), pin t b (a . peep t b ()))) _ t)) {} fs)
               (apart? a b) (any (x \ any (y \ elem y (peep ap x ())) (b . peep mem b ())) (a . peep mem a ()))
               ; per file, the vregs live at each position; a merge keeps to where all fit
               pz (foldl (t \ x \ (: c (cls x ? 'f 'g) d (peep t c {})
                                     (map (r \ (pin d <r (peep d <r 0 + 1), pin d (r 1 + 1) (peep d (r 1 + 1) 0 - 1))) (rg x),
                                      pin t c d))) {} (filter (x \ np <= x) (keys lo)))
               pk (foldl (t \ c \ (: d (peep pz c {}) e {} (foldl (a \ p \ ((a + peep d p 0) @ v (pin e p v, v))) 0 ^(2 * n + 2), pin t c e))) {} '(g f))
               rmc {}
               (room1 x) (: e (pk (cls x ? 'f 'g)) k #(cls x ? (ragf g) (ragp g))
                            (all (r \ all (p \ peep e p 0 < k) (map (+ <r) ^(r 1 - <r + 1))) (rg x)))
               (room? x) (peep rmc x () @ () (room1 x @ v (pin rmc x v, v)) v v)
               ; a side that outlives no call keeps a caller-saved register, and the copy stays
               cq (catmap (i \ (ft i @ (('call || 'callr) . _) [[(2 * i + 1) (2 * i + 1)]] _ ())) ^n)
               (xc? x) (raovl (rg x) cq)
               (join x y)
                (: a (find x) b (find y)
                   (a != b && np <= a && np <= b && cls a = cls b && !(nosp (nms a)) && !(nosp (nms b)) &&
                    !(raovl (rg a) (rg b)) && !(apart? a b) && xc? a = xc? b && room? a && room? b ?
                    (org a = () ? (pin org a (rg a)), pin rg a (rmerge (rg a) (rg b)),
                     pin lo a (min (lo a) (lo b)), pin hi a (max (hi a) (hi b)), pin wt a (wt? a + wt? b),
                     pin forb a (peep forb a () + peep forb b ()), pin hint a (peep hint a () + peep hint b ()),
                     pin mem a (b . (peep mem b () + peep mem a ())), pin rep b a, pin rmc a 1,
                    wid? b ? (pin wv a 1))))
               cw (sortby (p \ q \ p 2 > q 2)
                          (catmap (i \ (ft i @ ([('mov || 'movapd || 'movss) a b] && lovr? g a && lovr? g b)
                                                 [[(id a) (id b) (vwt spn i @ v (max (v / 16) (min v (fqw i))))]] _ ())) ^n))
               _ (map (c \ (c @ [x y _] (join x y) _ 0)) cw)
               vs2 (sortby (a \ b \ lo a < lo b || lo a = lo b && a < b) (filter (x \ rep x = ()) vs))
               ; the others w's register would still clash with: on t32sp a wide one evicts the
               ; singles at its odd half too, when each may spill
               (mates x w act) (filter (y \ y != w && clash? x (loc w) y) act)
               (held? x w act) (mates x w act @ () 0 ys (!(sp64? g && wid? x) || any (y \ nosp (nms y)) ys))
               ; the lightest active interval whose register serves this one alone, or none when
               ; this one weighs less and may spill itself. light is touches per span: a short
               ; interval spilled frees little, its reload's temp holding it as long
               (span x) (hi x - lo x + 1)
               (lt? a b) (wt? a * span b < wt? b * span a)
               (victim x act)
                (foldl (b \ w \ (? (nosp (nms w) || !(ovl? x w) || !(fits? (loc w) x) || wid? x && lofo? (loc w) ||
                                     held? x w act) b
                                   (b @ () w _ (lt? w b ? w b))))
                       () act @
                   () ()
                   w (!(nosp (nms x)) && !(lt? w x) ? () w))
               (scan fl l act sp)
                (l @ ()
                      sp
                     (x . u)
                      (: a2 (filter (w \ lo x <= hi w) act)
                         ((pick (hreg x (flx x fl)) x a2 @ () (pick (flx x fl) x a2) r r) @
                          () (victim x a2 @
                               () (nosp (nms x) ? 'bad (scan fl u a2 (nms x . sp)))
                               w (mates x w a2 @ ys
                                  (pin loc x (loc w), scan fl u (x . filter (y \ y != w && nelem y ys) a2) (nms w . (map nms ys + sp)))))
                          r (pin loc x r, scan fl u (x . a2) sp))))
               (fv? x) (lofr? g (nms x))
               (scan (ragp g) (filter (x \ !(fv? x)) vs2) () () @ 'bad 'bad
                  sg (scan (ragf g) (filter fv? vs2) () sg @ 'bad 'bad
                        sp (: _ (map (x \ pin rg x (org x)) (keys org))
                              ; a merged vreg goes where its interval went
                              _ (map (x \ map (y \ pin loc y (loc x)) (mem x)) (filter (x \ rep x = ()) (keys mem)))
                              sp2 (sp + catmap (v \ map (y \ nms y) (peep mem (id v) ())) sp)
                              si (map id sp2)
                              ; per call, the spilled vregs it outlives
                              cr (foldl (t \ i \ (ft i @ (('call || 'callr) . _)
                                                      (filter (x \ raovl (rg x) [[(2 * i + 1) (2 * i + 1)]]) si @
                                                         () t
                                                         xs (pin t i (map nms xs)))
                                                      _ t)) {} ^n)
                              [(foldl (t \ k \ pin t (nms k) (loc k)) {} (keys loc)) sp2 cr]))))))

   ; the back edges' spans [label jump], for vwt's loop depth
   (raspans fs)
    (: lb (vlabs fs)
       (go l i) (l @ (f . u) (: j (f @ ['jmp t] (peep lb t -1) ['br _ t] (peep lb t -1) _ -1)
                                (0 <= j && j <= i ? ([j i] . go u (i + 1)) (go u (i + 1))))
                    _ ())
       (go fs 0))

   ; a spilled vreg: a slot, stored after each write and reloaded before a read, a temp holding it
   ; until a label or a call ends the run (the last nk kept). x64's and a64's one-def wide literal or
   ; address takes no slot and is made again at each read; a literal 0 might write the flags.
   ; t32's literal likewise, which keeps the flags. one split before keeps its split's slot, ssl,
   ; and its copies to and from it go
   (raspill g fs sp nosp nk ssl)
    (: w (x64? g || a64? g)
       dn (w || t2c? g && !(abl? g 't2lit) ? (foldl (t \ f \ (raops g f @ [_ d] (map (v \ pin t v (peep t v 0 + 1)) d) _ 0, t)) {} fs) {})
       rem (foldl (t \ f \ (f @ ((op . v . k . _) && elem v sp && peep dn v 0 = 1 &&
                                  (w ? (elem op '(li la tpa) && k != 0) (op = 'li && charm? k)))
                                (pin t v f) _ t)) {} fs)
       (redo v r) (rem v @ [op _ k] [op r k])
       ss (filter (v \ !(two? (rem v))) sp)
       sl (foldl (t \ v \ pin t v (ssl v @ () (nslot g (cellw g)) k k)) {} ss)
       _ (pin g 'rasls (map sl ss + g 'rasls), dlslot g ss sl)
       (tmp v) ((lofr? g v ? (lomkf g) (lomk g)) @ k (pin nosp k 1, k))
       (go fs c)
        (fs @ ((f . u) && two? >f && rem (f 1) == f) (go u c)
              (([('ld || 'ldsd) v 'r4 o] && sl v = o) . u) (go u c)
              (([('st || 'stsd) 'r4 o v] && sl v = o) . u) (go u c)
              ((['mov p v] && !(lovr? g p) && two? (rem v) && raget c v = ()) . u) ((redo v p) . go u c)
              ((['mov p v] && !(lovr? g p) && elem v sp && raget c v = ()) . u)   ; a fixed register's reload needs no temp, which might take another's
               (['ld p 'r4 (sl v)] . go u c)
              ; t32's odd s-register goes by r12 with the float file full: to and from its slot straight,
              ; a store through s30, as a far slot wants r12 for its address
              ((['movdxr v 'r12] && aa32? g && elem v sp) . u)
               (['movdxr 'f15 'r12] . ['stss 'r4 (sl v) 'f15] . go u (filter (e \ <e != v) c))
              ((['movdxr v r] && aa32? g && elem v sp) . u)
               (['st 'r4 (sl v) r] . go u (filter (e \ <e != v) c))
              ((['movdrx r v] && aa32? g && elem v sp && !(lovr? g r) && raget c v = ()) . u)
               (['ld r 'r4 (sl v)] . go u c)
              (f . u)
               (: c0 (f @ ((_ . _) && dlab? f) c (('label || 'call || 'callr) . _) () _ c)
                  (raops g f @
                     [u0 d0]
                      (: us (filter (x \ elem x sp) u0) ds (filter (x \ elem x sp) d0)
                         vs (foldl (a \ x \ elem x a ? a (x . a)) () (us + ds))
                         m (foldl (t \ v \ pin t v (raget c0 v @ () (tmp v) k k)) {} vs)
                         lds (map (v \ (two? (rem v) ? (redo v (m v)) [(lofr? g v ? 'ldsd 'ld) (m v) 'r4 (sl v)])) (filter (v \ raget c0 v = ()) us))
                         sts (map (v \ [(lofr? g v ? 'stsd 'st) 'r4 (sl v) (m v)]) ds)
                         c2 (take nk (map (v \ [v (m v)]) vs + filter (e \ nelem <e vs) c0))
                         ((vs @ () [f] _ (lds + [(map (x \ peep m x x) f)] + sts)) + go u c2))
                     _ (f . go u c0)))
              _ ())
       (go fs ()))
   (raget c v) (foldl (a \ e \ (a @ () (<e = v ? <>e) _ a)) () c)

   ; -> [forms loc]: the round that fit, over the forms its spills left | 'bad
   ; the entry's fast region: the forms the entry reaches through no call, a label only when every
   ; way in comes from the region. a vreg the entry run sets once and the rest of the fn needs lives
   ; in the region as a twin, copied back on each edge out (a branch's through a stub at the end), so
   ; the region writes no callee-saved register and swrap can move the frame onto its exits
   (raentry g fs)
    (: n #fs
       ft {} _ (foldl (i \ f \ (pin ft i f, i + 1)) 0 fs)
       sc (vsucc fs) lb (vlabs fs)
       pr (foldl (t \ i \ foldl (t2 \ j \ pin t2 j (i . t2 j)) t (sc i)) {} ^n)
       (hd i) (ft i @ (h . _) h _ ())
       (call? i) (elem (hd i) '(call callr))
       inr {}
       (in? i) (inr i)
       (sw i chg)
        (n <= i ? chg
           (: ok (!(call? i) && (i = 0 || (pr i @ () ()
                                             ps (hd i = 'label ? (all in? ps) (any in? ps)))))
              (ok && !(in? i) ? (pin inr i 1, sw (i + 1) 1) (sw (i + 1) chg))))
       (fix _) (sw 0 0 @ 1 (fix 0) 0)
       _ (fix 0)
       ; the entry run: up to the first label, jump, branch, call or return
       k (: (go i) (i < n && (dlab? (ft i) || nelem (hd i) '(label jmp br call callr ret jmpt fix)) ? (go (i + 1)) i) (go 0))
       dfs (foldl (t \ i \ (raops g (ft i) @ [_ d] (map (x \ pin t x (i . t x)) (filter (lovr? g) d), t) _ t)) {} ^n)
       outs (foldl (t \ i \ (in? i ? t (raops g (ft i) @ [u d] (map (x \ pin t x 1) (filter (lovr? g) (u + d)), t) _ t))) {} ^n)
       vs (filter (v \ outs v && (dfs v @ [i] (i < k) _ ()))
                  (raund () (catmap (i \ raops g (ft i) @ [_ d] (filter (lovr? g) d) _ ()) ^k)))
       ; an asm goto out of the region has no edge to lay copies on
       (? (!(two? vs) || !(any (i \ !(in? i)) ^n) ||
           any (i \ in? i && hd i = 'fix && 4 < #(ft i) && any (j \ !(in? j)) (sc i)) ^n) fs
          (: tw (foldl (t \ v \ pin t v (lofr? g v ? (lomkf g) (lomk g))) {} vs)
             _ (pin g 'dltw (map (v \ [(tw v) v]) vs))
             (cp v) [(lofr? g v ? 'movapd 'mov) v (tw v)]
             cps (map cp vs)
             (ren f) (f @ (('fix || 'cdef) . _) f (_ . _) (map (x \ peep tw x x) f) f)
             stubs {}
             (stub L) (stubs L @ () (nlab g ".lo" @ T (pin stubs L T, T)) T T)
             ; a fall into a call copies ahead of its argument setup, whose registers the copies may take
             (setup? i) (dlab? (ft i) || ft i @ ('cuse . _) 1 ((op . d . _) && elem op '(mov movapd movss li la tpa lea)) (!(lovr? g d)) _ 0)
             (back i) (0 < i && in? (i - 1) && setup? (i - 1) ? (back (i - 1)) i)
             pre {}
             _ (map (i \ (in? i && i + 1 < n && !(in? (i + 1)) && setup? i ? (pin pre (back i) 1))) ^n)
             body (catmap (i \ (? !(in? i) [(ft i)]
                                   (: f (ren (ft i))
                                      nx (i + 1 < n && !(in? (i + 1)) && nelem (hd i) '(jmp ret) && !(setup? i) ? cps)
                                      ((pre i ? cps) +
                                      (f @ ['jmp L] (in? (peep lb L -1) ? [f] (cps + [f]))
                                           ['br c L] ((in? (peep lb L -1) ? [f] [['br c (stub L)]]) + nx)
                                           ; a table's ways out go by stubs, in the form and in its cells
                                           ['jmpt t tl ls] [['jmpt t tl (map (L \ in? (peep lb L -1) ? L (stub L)) ls)]]
                                           _ ([f] + nx))))))
                          ^n)
             tls (catmap (i \ (in? i ? (ft i @ ['jmpt _ tl _] [tl] _ ()))) ^n)
             (cell c) (c @ ['fix 4 'rel32 L o] ['fix 4 'rel32 (peep stubs L L) o] _ c)
             _ (pin g 'jtabs (map (e \ (e @ ([tl cs] && elem tl tls) [tl (map cell cs)] _ e)) (g 'jtabs)))
             (body + catmap (L \ [['label (stubs L)]] + cps + [['jmp L]]) (sort (keys stubs))))))

   ; a vreg spilled across calls splits there first when that weighs less, a full spill when it
   ; misses again
   ; a small file can run out under the temps a spill keeps: then again with none kept
   (raplan g fs) ((raplan1 g fs 4) @ 'bad (raplan1 g fs 0) r r)
   (raplan1 g fs nk)
    (: nosp {} split {} ssl {}
       _ (pins g 'rasls () 'dlsl {})
       (go fs k)
        (k = 0 ? 'bad
           (raround g fs nosp @
              'bad 'bad
              [loc () _] [(radse g fs (g 'rasls)) loc]
              [_ sp cr] (: xs (foldl (t \ i \ (map (v \ pin t v 1) (cr i), t)) {} (keys cr))
                           s1 (abl? g 'csplit ? () (filter (v \ xs v && !(split v)) sp))
                           (rasplit g fs s1 cr @ [f2 ok s]
                              (map (v \ pin split v 1) s1, map (v \ pin ssl v (s v)) ok,
                               go (raspill g f2 (filter (v \ nelem v ok) sp) nosp nk ssl) (k - 1))))))
       (go fs 16))
   ; a spill slot's store goes when no path reads the slot back before writing it again or
   ; leaving: the slots are ra's own, so only its loads and stores name them
   (radse g fs sls) (!(two? sls) ? fs (radse1 g fs sls))
   (radse1 g fs sls)
    (: isl (foldl (t \ o \ pin t o 1) {} sls)
       sl {}
       _ (foldl (i \ f \ (f @ ([('ld || 'ldsd) _ 'r4 o] && isl o) (pin sl i ['ld o])
                              ([('st || 'stsd) 'r4 o _] && isl o) (pin sl i ['st o])
                              _ 0,
                           i + 1)) 0 fs)
       sc (vsucc fs)
       bs (rablocks sc #fs)
       ; a block's reads before any write in it, and its writes, by its first form
       (bud1 s i a w)
        (sl i @ ['ld k] (bnext s i (raund [k] a) w)
                ['st k] (bnext s i (filter (x \ x != k) a) (raund [k] w))
                _ (bnext s i a w))
       (bnext s i a w) (i = s ? [a w] (bud1 s (i - 1) a w))
       bud (foldl (t \ b \ (b @ [s e] (pin t s (bud1 s e () ())))) {} bs)
       lin {} lout {}
       (sweep l chg)
        (l @ ([s e] . u)
              (: o (foldl (a \ j \ raund a (lin j)) () (sc e))
                 li (bud s @ [a w] (raund a (filter (x \ nelem x w) o)))
                 c2 (#li != #(lin s) || #o != #(lout s) ? 1 chg)
                 (pin lout s o, pin lin s li, sweep u c2))
             _ chg)
       (fix _) (sweep bs 0 @ 1 (fix 0) 0)
       _ (fix 0)
       ; a store goes when nothing after it in its block, or past, reads the slot first
       dead {}
       (walk s i o)
        (: o2 (sl i @ ['ld k] (raund [k] o)
                      ['st k] ((nelem k o ? (pin dead i 1)), filter (x \ x != k) o)
                      _ o)
           (s < i ? (walk s (i - 1) o2)))
       _ (map (b \ (b @ [s e] (walk s e (lout s)))) bs)
       ; slots that hold values at once share no cell: a store's slot (a single's stss too) against each
       ; slot live past it; the rest fold onto the fewest cells, the shallowest first, when the slots
       ; are the frame's last cells, one cell apart. a slot named any other way keeps the frame as it is
       (sto f) (f @ ([('st || 'stsd || 'stss) 'r4 o _] && isl o) [o] _ ())
       (ldo f) (f @ ([('ld || 'ldsd) _ 'r4 o] && isl o) [o] _ ())
       (nsl? l) (l @ ('r4 o . u) (isl o || nsl? (o . u)) (_ . u) (nsl? u) _ ())
       sx {} odd {}
       _ (foldl (i \ f \ (sto f @ [k] (pin sx i k) _ (two? (ldo f) || !(two? f) || !(nsl? f) ? 0 (pin odd 0 1)), i + 1)) 0 fs)
       ig {}
       (adj a b) (pin ig a (raund [b] (peep ig a ())), pin ig b (raund [a] (peep ig b ())))
       (iw s i o)
        (: _ (sx i @ () 0 k (map (x \ (x != k ? (adj k x) 0)) o))
           o2 (sl i @ ['ld k] (raund [k] o) ['st k] (filter (x \ x != k) o) _ o)
           (s < i ? (iw s (i - 1) o2)))
       ord (rev (sort (keys isl)))
       tight (two? ord && peep g 'off 0 = 0 - ord (#ord - 1)
              && all (i \ ord i = (<ord - (i * cellw g))) ^#ord)
       col {}
       (pick nb c) (elem c nb ? (pick nb (c + 1)) c)
       nc (? (odd 0 || !tight || abl? g 'slotcol) #ord
             (: _ (map (b \ (b @ [s e] (iw s e (lout s)))) bs)
                _ (map (o \ pin col o (pick (map (x \ peep col x -1) (peep ig o ())) 0)) ord)
                (foldl (a \ o \ max a (col o + 1)) 0 ord)))
       ; worth it only when the frame, aligned, ends sooner
       sh (nc < #ord && aup (0 - ord (nc - 1)) (tf g 'fal) < aup (peep g 'off 0) (tf g 'fal))
       (rm o) (ord (col o))
       (rmf f) (!sh ? f (f @ ([op 'r4 o v] && isl o) [op 'r4 (rm o) v] ([op d 'r4 o] && isl o) [op d 'r4 (rm o)] _ f))
       _ (sh ? (racells g ord nc (map (o \ [o (rm o)]) ord)) 0)
       (keep l i) (l @ (f . u) (dead i ? (keep u (i + 1)) (rmf f . keep u (i + 1))) _ ())
       (keep fs 0))
   ; the slots folded onto their first nc cells, mv each old one's new: ra's slots and -g's map
   ; follow, and the frame ends at the last one kept
   (racells g ord nc mv)
    (: dl (peep g 'dlsl {}) d2 {}
       _ (map (e \ (e @ [o n] (peep dl o () @ () 0 l (pin d2 n (raund l (peep d2 n ())))))) mv)
       gone (drop nc ord)
       (pins g 'rasls (take nc ord) 'dlsl d2 'off (0 - ord (nc - 1)) 'slots (filter (s \ nelem <s gone) (g 'slots))))

   ; -g's register locals: a mark ahead of a form where the homes of the C's vregs change, and at
   ; each block's start, since the tail may move one. 'dlst holds each mark's (k ((v home)..)), all
   ; of them from there to the next: ('r reg), or ('f o) its slot's. a home lasts while a read of it
   ; is ahead, so it holds what the C's name does.
   ; the first mark is the entry's, the function's lowest k
   (dlslot g vs sl) (g 'dlsl @ () 0 t (map (v \ pin t (sl v) (raund [v] (peep t (sl v) ()))) vs))
   ; own: each vreg and slot that holds a C vreg's value -> those it holds
   (dlstates g fs loc)
    (: al (g 'dlal @ () {} t t)
       own {}
       (put y vs) (pin own y (raund vs (peep own y ())))
       (chain y v) (put y [v], al y @ () 0 z (chain z v))
       vs (catmap (s \ catmap (b \ b @ [_ 'v v _] (two? v ? () [v]) _ ()) (s 2)) (g 'dlsc))
       _ (map (v \ chain v v) vs)
       _ (map (e \ (own (e 1) @ () 0 l (put <e l))) (g 'dltw))
       sls (peep g 'dlsl {})
       _ (map (o \ map (v \ (own v @ () 0 l (put o l))) (sls o)) (keys sls))
       (g 'dlcur && dlcfa g && two? vs ? (dlstates1 g fs loc own) (pin g 'dlst (), fs)))
   (dlstates1 g fs loc own)
    (: n #fs
       ft {} _ (foldl (i \ f \ (pin ft i f, i + 1)) 0 fs)
       sc (vsucc fs) bs (rablocks sc n)
       (has x) (own x != ())
       (mine l) (raund () (filter has l))
       ud (foldl (t \ i \ pin t i
             (ft i @ ([('ld || 'ldsd) d 'r4 o] && has o) [[o] (mine [d])]
                     ([('st || 'stsd) 'r4 o v] && has o) [(mine [v]) [o]]
                     f (raops g f @ [u d] [(mine u) (mine d)] _ [() ()]))) {} ^n)
       (less d s) (filter (x \ nelem x d) s)
       (back i s o k) (ud i @ [u d] (: o2 (raund u (less d o)) _ (k i o2) (i = s ? o2 (back (i - 1) s o2 k))))
       lin {}
       (out e) (foldl (a \ j \ raund a (peep lin j ())) () (sc e))
       (sweep l chg) (l @ ([s e] . u) (: li (back e s (out e) (\ i o 0)) (sweep u (#li != #(peep lin s ()) ? (pin lin s li, 1) chg))) _ chg)
       (fix _) (sweep bs 0 @ 1 (fix 0) 0)
       _ (fix 0)
       lv {} lead {}
       _ (map (b \ (pin lead <b 1, back (b 1) <b (out (b 1)) (\ i o (pin lv i o)))) bs)
       ; at the entry a param is where it came till the copy off its register: (v reg index)..
       ent (: (go i a)
               (? (n <= i) a
                  (ft i @ ([('mov || 'movapd || 'movss) v p] && !(lovr? g p) && !(any (e \ e 1 = p) a))
                           (go (i + 1) (own v @ () a l (map (b \ [b p i]) l + a)))
                          ((_ . _) && dlab? (ft i)) (go (i + 1) a)
                          _ a))
              (go 0 ()))
       (came i s) (s + catmap (e \ (e 2 < i || any (b \ <b = <e) s ? () [[<e ['r (e 1)]]])) ent)
       ; a vreg's register over a slot of its
       (st l)
        (: rs (catmap (x \ charm? x || loc x = () ? () (map (v \ [v ['r (loc x)]]) (own x))) l)
           (miss v t) !(any (r \ <r = v) t)
           ss (catmap (x \ charm? x ? (map (v \ [v ['f x]]) (filter (v \ miss v rs) (own x))) ()) l)
           (sort (uniq (rs + ss))))
       (lab? f) (two? f && <f = 'label && !(dlab? f))
       (go i cur pend acc)
        (? (n <= i) (rev acc)
           (: f (ft i) p (pend || lead i)
              (? (lab? f || dlab? f) (go (i + 1) cur p (f . acc))
                 (: s (came i (st (peep lv i ())))
                    (? (cur = 'none || p && cur != () || s != (cur @ () () [c] c))
                       (peep g 'dlsn 0 @ k
                          (pins g 'dlsn (k + 1) 'dlst ([k s] . g 'dlst),
                           go (i + 1) [s] () (f . ['label (name ".dls.\(k)")] . acc)))
                       (go (i + 1) cur () (f . acc)))))))
       (pin g 'dlst (), go 0 'none () ()))
   ; each form's estimated frequency, its block's: one at entry; of a branch's two ways the one
   ; inside more loops goes 7 in 8, else each half; solved by sweeps, so a loop weighs about 8.
   ; the solve sees only the blocks' ways by ordinal, so g keeps the last and a round that only
   ; added spill code takes it again
   (rafreq g fs sc)
    (: bs (rev (rablocks sc #fs))
       sp (raspans fs)
       (dep i) #(filter (s \ s 0 <= i && i <= s 1) sp)
       ord {} bof {}
       (fill i e k) (i <= e ? (pin bof i k, fill (i + 1) e k))
       _ (foldl (k \ b \ (pin ord (b 0) k, fill (b 0) (b 1) k, k + 1)) 0 bs)
       (ways ss) (ss @ [a] [[a 1]]
                       [a b] (: da (dep a) db (dep b)
                                (? (da = db) [[a 0.5] [b 0.5]] (db < da) [[a 0.875] [b 0.125]] [[a 0.125] [b 0.875]]))
                       l (map (x \ [x (1 / #l)]) l))
       ky (map (b \ map (w \ (w @ [t p] [(ord t) p])) (ways (sc (b 1)))) bs)
       fq (g 'rafk = ky ? (g 'rafv) (rafsolve ky @ v (pins g 'rafk ky 'rafv v, v)))
       (i \ peep fq (bof i) 0))
   ; ky: per block, its ways [ordinal share] -> per ordinal its frequency
   (rafsolve ky)
    (: m #ky
       inc {}
       _ (foldl (k \ ws \ (map (w \ (w @ [t p] (pin inc t ([k p] . inc t)))) ws, k + 1)) 0 ky)
       fq {}
       (sweep s d) (s < m ? (: v (foldl (a \ e \ a + peep fq (e 0) 0 * e 1) (s = 0 ? 1 0) (inc s))
                               o (peep fq s 0)
                               (pin fq s v, sweep (s + 1) (max d (abs (v - o) / (v + 1)))))
                         d)
       (fix k) (sweep 0 0 < 0.001 || k = 0 ? 0 (fix (k - 1)))
       (fix 400, fq))
   ; a vreg split at the calls it outlives, cr: per call those of vs. its slot is written after each
   ; def and read back before each read its register may not hold (a forward must-availability
   ; where a call holds none), or read back after each such call instead, or also written only
   ; before each such call; a read of the slot where no call ran first has no write before it, so
   ; a slot written at the calls is read only after them. the lightest by rafreq, and only where it
   ; weighs less than a full spill -> [forms split slots]
   (rasplit g fs vs cr)
    (: n #fs
       ft {} _ (foldl (i \ f \ (pin ft i f, i + 1)) 0 fs)
       (ld v) [(lofr? g v ? 'ldsd 'ld) v 'r4 (sl v)]
       (st v) [(lofr? g v ? 'stsd 'st) 'r4 (sl v) v]
       ud (foldl (t \ i \ pin t i (raops g (ft i) @ [u d] [(filter (x \ elem x vs) u) (filter (x \ elem x vs) d)] _ [() ()])) {} ^n)
       sc (vsucc fs)
       pr (foldl (t \ i \ foldl (t2 \ j \ pin t2 j (i . t2 j)) t (sc i)) {} ^n)
       aout {}
       (meet a s) (a @ 'all s _ (s @ 'all a _ (filter (x \ elem x s) a)))
       (ain i) (pr i @ () () ps (foldl (a \ p \ meet a (peep aout p 'all)) 'all ps))
       (sz s) (s @ 'all -1 _ #s)
       (sw i chg)
        (n <= i ? chg
           (: o (ft i @ (('call || 'callr) . _) ()
                       _ (ain i @ 'all 'all a (ud i @ [u d] (raund (raund a u) d))))
              c2 (sz o != sz (peep aout i 'all) ? 1 chg)
              (pin aout i o, sw (i + 1) c2)))
       (fix _) (sw 0 0 @ 1 (fix 0) 0)
       _ (two? vs ? (fix 0))
       fq (two? vs ? (rafreq g fs sc))
       (has a) (ain a @ 'all () h h)
       ; per vreg its weights: the calls it outlives, its defs, its reads, those reads unheld
       wc {} wd {} wr {} wm {}
       (bump t v w) (pin t v (peep t v 0 + w))
       _ (two? vs ? (map (i \ (: w (fq i)
                                  (map (v \ bump wc v w) (peep cr i ()),
                                   ud i @ [u d] (map (v \ bump wd v w) d,
                                                 map (v \ (bump wr v w, nelem v (has i) ? (bump wm v w))) u))))
                         ^n))
       ; [store-after-defs? reload-at-reads?] where the split pays
       plan (foldl (t \ v \ (: c (peep wc v 0) d (peep wd v 0) m (peep wm v 0)
                                a (d + m) b (d + c) e (c + c)
                                (min a (min b e) < d + peep wr v 0 ?
                                   (pin t v (? (a <= b && a <= e) [1 1] (b <= e) [1 0] [0 0])) t)))
                   {} vs)
       ok (filter (v \ two? (plan v)) vs)
       sl (foldl (t \ v \ pin t v (nslot g (cellw g))) {} ok)
       (sd? v) (<(plan v)) (rr? v) (plan v 1)
       (at i) (filter (v \ two? (plan v)) (peep cr i ()))
       ; a call's stores go ahead of its cuse, where its argument registers are still live, and
       ; of the mov into a park the pool never holds: a far store takes t32's r12, the park itself
       (lead? i) (ft i @ ('cuse . _) 1 ('mov . p . _) (p = pkr g && nelem p (ragp g)) _ 0)
       (cj i) (lead? i ? (cj (i + 1)) (ft i @ (('call || 'callr) . _) i _ -1))
       (cu? i) (lead? i && 0 <= cj i)
       (pre i) (filter (v \ !(sd? v)) (cu? (i - 1) ? () (at (cu? i ? (cj i) i))))
       (vs @ () [fs () {}]
          _ [(catmap (i \ (ud i @ [u d]
                              (: a (has i)
                                 rl (filter (v \ two? (plan v) && rr? v && nelem v a) u)
                                 ; a park's reload goes straight in: past the cuse a temp may take an arg's register
                                 pk (lead? i && (ft i @ ['mov _ v] (elem v rl) _ 0))
                                 ((pk ? () (map ld rl))
                                  + map st (pre i) + [(pk ? (ft i @ ['mov p v] ['ld p 'r4 (sl v)]) (ft i))]
                                  + map st (filter (v \ two? (plan v) && sd? v) d)
                                  + map ld (filter (v \ !(rr? v)) (at i))))))
                    ^n)
             (pin g 'rasls (map sl ok + g 'rasls), dlslot g ok sl, ok) sl]))
   ; a spill slot a register still holds: its reload into that register, or its store back from it,
   ; goes. a label forgets them all, and a divide, whose fix rasub has dropped (holo's owns
   ; r0..r3 on v6-M, rdx on x86); a store near the slot, or into the frame by an index, the slot;
   ; a write the register
   (rakeep g fs)
    (: sls (foldl (t \ o \ pin t o 1) {} (g 'rasls))
       (has k o r) (any (e \ e = [o r]) k)
       (fst? f) (peep a4base <f -1 = 1 && f 1 = 'r4)
       (go fs k)
        (fs @ (f . u)
              (f @ (['ld r 'r4 o] && sls o && has k o r) (go u k)
                   (['st 'r4 o r] && sls o && has k o r) (go u k)
                   (['ld r 'r4 o] && sls o && raok? g r) (f . go u ([o r] . filter (e \ <e != o && <>e != r) k))
                   (['st 'r4 o r] && sls o && raok? g r) (f . go u ([o r] . filter (e \ <e != o) k))
                   ('label . _) (f . go u ())
                   ((op . _) && elem op divops) (f . go u ())
                   _ (fst? f ? (f . go u (charm? (f 2) && elem <f stops9 ? (filter (e \ abs (<e - f 2) >= 8) k) ()))
                        (raops g f @ [_ d] (f . go u (filter (e \ nelem <>e d) k)) _ (f . go u ()))))
              _ ())
     (two? (g 'rasls) ? (go fs ()) fs))
   ; a spill slot's gp reload whose register a call or a write takes before any read, on its run
   ; to a label or a jump, goes. over registers, while a call's cuse still says its reads: a call
   ; with none ahead of it (a runtime helper's) may read any
   (radrl g fs)
    (: sls (foldl (t \ o \ pin t o 1) {} (g 'rasls))
       (dead? r u c)
        (u @ (f . u2)
             (f @ (('label || 'jmp || 'jmpr || 'jmpm || 'jmpt || 'br || 'ret || 'raw) . _) 0
                  ((('call || 'callr) . _) && !c) 0
                  _ (raops g f @ [a d] (? (elem r a) 0 (elem r d) 1 (dead? r u2 (<f = 'cuse))) _ 0))
             _ 0)
       (go fs) (fs @ (f . u) (f @ (['ld r 'r4 o] && sls o && dead? r u ()) (go u) _ (f . go u)) _ ())
     (two? (g 'rasls) && !(abl? g 'drl) ? (go fs) fs))
   ; the forms over their registers: a copy onto itself gone, a fix its body; rasubk keeps the use
   ; markers for the passes over registers that read them
   (rasubk g fs loc)
    (: (sub x) (lovr? g x ? (loc x) x)
       (catmap (f \ (f @ ('fix . _ . _ . fs . _) fs
                         ([('mov || 'movapd || 'movss) a b] && sub a = sub b) ()
                         (_ . _) [(map sub f)]
                         [f])) fs))
   (raunmark fs) (filter (f \ f @ (('cuse || 'cdef || 'clo) . _) 0 _ 1) fs)
   (rasub g fs loc) (raunmark (rasubk g fs loc))
   ; dead defs: a pure form whose every def is a vreg no other form reads goes, to a fixpoint.
   ; no flag-setter a branch reads is pure here: lo.l lays a compare before every branch
   rapure (foldl (t \ op \ pin t op 1) {} '(li la tpa lea mov movapd movss negss fimm add sub and or xor imul shl shr sar not neg
                                              sx1 sx2 sx4 zx1 zx2 zx4 set movqxr movdxr movqrx movdrx movqrr movrrq))
   (radce g fs)
    (: cnt (foldl (t \ f \ (raops g f @ [u _] (foldl (t2 \ x \ (lovr? g x ? (pin t2 x (peep t2 x 0 + 1)) t2)) t u) _ t)) {} fs)
       (own x u) #(filter (y \ y = x) u)
       ; a frame read is pure where no name lives in memory, so none is volatile
       fr (!(two? (g 'lotk)) && !(g 'twice))
       (dead? f) (two? f && (rapure <f || fr && <f = 'ld && f 2 = 'r4) &&
                  (raops g f @ [u d] (two? d && all (x \ lovr? g x && peep cnt x 0 = own x u) d) _ ()))
       ; a form that goes gives back its reads, so a walk from the end takes a chain at once
       (kill f) (raops g f @ [u _] (map (x \ lovr? g x ? (pin cnt x (peep cnt x 0 - 1))) u))
       (go fs) (foldl (a \ f \ (dead? f ? (kill f, a) (f . a))) () (rev fs) @ f2 (#f2 < #fs ? (go f2) fs))
       (go fs))
   ; -> forms over registers | 'bad
   (raall g fs) (raplan g fs @ 'bad 'bad [f2 loc] (rasub g f2 loc))

   ; -- the laws' checks over a fn's forms: MOON_LOLAW=1 pins what breaks on g 'lolaw --
   ; a physical register but the frame and stack bases
   (raphys? g x) (elem x (rapool g) && nelem x '(r4 sp))
   ; the forms a physical register may stand in or live across: copies, crossings, control
   raglue '(cdef mov movapd movss movqrx movdrx movqxr movdxr li la tpa st st1 st2 st4 stsd stss ld ldsd ldss cuse jmp label rests pop)
   ; the forms with a fixed register operand: the count in rcx, a divide's rax
   rafixed '(fix call callr ret shlv shrv sarv div rem udiv urem)
   (raund a b) (foldl (s \ x \ elem x s ? s (x . s)) a b)
   ; -> [forms reads-defs live-in live-out live-out?]: forms and reads-defs tablets by index, live-in
   ; and live-out an index's names, live-out? a name and an index. a set is a mask, a bit a name
   (ralive g fs)
    (: n #fs ft {} _ (foldl (i \ f \ (pin ft i f, i + 1)) 0 fs)
       ud (foldl (t \ i \ (raops g (ft i) @ 'bad (pin t i [() ()]) p (pin t i p))) {} ^n)
       ix {} nms {'l ()}
       (bit x) (ix x @ () (#(nms 'l) @ k (pins nms 'l (x . nms 'l), pin ix x (1 << k), 1 << k)) b b)
       (mask l) (foldl (a \ x \ a | bit x) 0 l)
       um {} dm {}
       _ (map (i \ (ud i @ [u d] (pin um i (mask u), pin dm i (mask d)))) ^n)
       sc (vsucc fs) lin {} lout {}
       (sw i chg)
        (i < 0 ? chg
           (: o (foldl (a \ j \ a | peep lin j 0) 0 (sc i))
              li (um i | (o ^ (o & dm i)))
              c2 (li != peep lin i 0 ? 1 chg)
              (pin lout i o, pin lin i li, sw (i - 1) c2)))
       (fix _) (sw (n - 1) 0 @ 1 (fix 0) 0)
       (names m) (filter (x \ m & ix x != 0) (nms 'l))
       (fix 0, [ft ud (i \ names (peep lin i 0)) (i \ names (peep lout i 0)) (x \ i \ peep lout i 0 & peep ix x 0 != 0)]))
   ; a physical register named outside the glue, or live across a form that is not glue (an sp
   ; adjustment is the arm targets' frame teardown)
   (rachkp g fs)
    (ralive g fs @ [ft ud lin lout _]
       (catmap (i \ (ft i @ (hd . a)
                       (? (elem hd raglue || elem hd rafixed || elem hd '(lea add sub) && <a = 'sp) ()
                          (filter (raphys? g) a @ () (filter (x \ raphys? g x && elem x (lout i) && nelem x <>(ud i)) (lin i) @
                                                    () () ps [['across ps (ft i)]])
                                             ps [['phys ps (ft i)]]))
                       _ ()))
               ^#fs))
   ; a vreg read where some path reaches without its def: defined-on-entry by a forward fixpoint, top 'all
   (rachkd g fs)
    (ralive g fs @ [ft ud _ _ _]
       (: n #fs sc (vsucc fs)
          pr (foldl (t \ i \ foldl (t2 \ j \ pin t2 j (i . t2 j)) t (sc i)) {} ^n)
          dout {}
          (meet a s) (a @ 'all s _ (s @ 'all a _ (filter (x \ elem x s) a)))
          (din i) (i = 0 ? () (foldl (a \ p \ meet a (peep dout p 'all)) 'all (pr i)))
          (sz s) (s @ 'all -1 _ #s)
          (sw i chg)
           (n <= i ? chg
              (: o (din i @ 'all 'all s (raund s (filter (lovr? g) <>(ud i))))
                 c2 (sz o != sz (peep dout i 'all) ? 1 chg)
                 (pin dout i o, sw (i + 1) c2)))
          (fix _) (sw 0 0 @ 1 (fix 0) 0)
          (fix 0,
           catmap (i \ (din i @ 'all ()
                          s (filter (x \ lovr? g x && nelem x s) <(ud i) @ () () vs [['undef vs (ft i)]])))
                  ^n)))
   ; a vreg live across a call, homed in a register the call clobbers
   (rachkc g fs loc)
    (ralive g fs @ [ft _ _ lout _]
       (: cs (racl g)
          (catmap (i \ (ft i @ (('call || 'callr) . _)
                          (filter (x \ lovr? g x && elem (loc x) cs) (lout i) @ () () vs [['call (map (x \ [x (loc x)]) vs) (ft i)]])
                          _ ()))
                  ^#fs)))
   (rachk g fs f2 loc) (rachkp g fs + rachkd g fs + rachkc g f2 loc)
)) ; module 'moon
