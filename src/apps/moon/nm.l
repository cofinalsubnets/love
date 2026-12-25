; src/apps/moon/nm.l -- the backend's normalise stage, lo.l's forms to lo.l's forms before ra.l:
; copy-then-op fused to three-address, copies and constants propagated, address arithmetic folded
; into loads and stores, extensions of values already in range dropped, unreachable forms dropped.
; each rule keeps the forms' meaning on its own
(module 'moon
(borrow 'holo)
(:
   ; x64's indexed twin of a load or store, and a store's immediate twin; a64 has neither the
   ; 32-bit indexed loads nor a store of an immediate, riscv only the word, halfword and byte twins
   nmxld {'ld 'ldx 'ldu1 'ldxb 'ldu2 'ldxh 'ldu4 'ldxw 'ld4 'ldxsw 'ldsd 'ldsdx 'ldss 'ldssx}
   nmxst {'st 'stx 'st1 'stxb 'stsd 'stsdx 'stss 'stssx}
   ; t32's word is ld4 and st4 too, and it has no float index
   nmxl32 {'ld 'ldx 'ld4 'ldx 'ldu4 'ldx 'ldu1 'ldxb}
   nmxs32 {'st 'stx 'st4 'stx 'st1 'stxb}
   nmsi {'st 'si 'st1 'si1 'st2 'si2 'st4 'si4}
   (nmu v) (v < 0 ? (v + 18446744073709551616) v)
   nmcc {'eq (a \ b \ a = b) 'ne (a \ b \ a != b) 'lt (a \ b \ a < b) 'le (a \ b \ a <= b)
         'gt (a \ b \ b < a) 'ge (a \ b \ b <= a) 'below (a \ b \ nmu a < nmu b) 'be (a \ b \ nmu a <= nmu b)
         'above (a \ b \ nmu b < nmu a) 'ae (a \ b \ nmu b <= nmu a)}
   (nmxop g op) (aa32? g ? (nmxl32 op) (nmxld op @ () () xo (? (x86? g) xo (rvx? g) (elem xo '(ldx ldxb ldxh) ? xo) (nelem xo '(ldxw ldxsw) ? xo))))
   (nmxsop g op) (? (v6m? g) () (aa32? g) (nmxs32 op) (nmxst op @ () () xo (rvx? g && nelem xo '(stx stxb) ? () xo)))
   ; a64 lays these through x16, so their displacement has to encode in the one instruction
   nmxw {'ldxh 2 'stx 8 'stxb 1 'stsdx 8 'stssx 4 'ldsdx 8 'ldssx 4}
   (nmxfar g xo o) (a64? g && cint? o && (nmxw xo @ () 0 w !(-256 <= o <= 255 || 0 <= o <= w * 4095 && o % w = 0)))

   ; -g's marks between two forms a pair rule would take as one go ahead of both: go is the rule's
   ; own walk, asked of the pair alone
   (dlrun l ms) (l @ ((m . u) && dlab? m) (dlrun u (m . ms)) _ [(rev ms) l])
   (dlflo go fs)
    (: (w l) (l @ (f . u) (? (dlab? f) (f . w u)
                             (dlrun u () @ [ms v] (two? ms && two? v && go [f <v] != go [f] + go [<v] ? (ms + (f . w v)) (f . w u))))
                  _ ())
       (any dlab? fs ? (w fs) fs))
   ; (mov d a) (op d d b) -> (op d a b): b is read before d is written. a64's register ALU
   ; cannot read sp
   (nmfuse g fs) (nmfuse1 g (dlflo (nmfuse1 g) fs))
   (nmfuse1 g fs)
    (fs @ ((['mov d a] . [op x y b] . u) && lovr? g d && d = x && d = y && b != d && elem op raalu && (x86? g || a != 'sp))
           ([op d a b] . nmfuse1 g u)
          (f . u) (f . nmfuse1 g u)
          _ ())
   ; a branch over a lone jump is the jump's branch; thumb's short branches stay put, and only
   ; x64's reaches a symbol
   (nminv g fs)
    (aa32? g ? fs
       (: labs (map (f \ f 1) (filter (f \ two? f && <f = 'label) fs))
          (go l) (l @ ((['br cc L] . ['jmp X] . u) && nmnext? u L && elem cc '(eq ne lt le gt ge below be above ae s ns) && (x64? g || elem X labs))
                       (['br (negcc cc) X] . go u)
                      ((['br cc L] . m . u) && dlab? m && (dlrun u () @ [_ (['jmp _] . v)] (nmnext? v L) _ 0))
                       (m . go (['br cc L] . u))
                      (f . u) (f . go u)
                      _ ())
          (go fs)))
   ; nothing reaches past a jump or a return but through a label; a jump or branch to a label just
   ; after it goes
   (nmreach fs)
    (fs @ ((['jmp L] . u) && nmnext? u L) (nmreach u)
          ((['cmp _ _] . ['br _ L] . u) && nmnext? u L && !(nmflg? (nmpast u))) (nmreach u)
          ((['br _ L] . u) && nmnext? u L) (nmreach u)
          (f . u) (f . nmreach (f @ (('jmp || 'ret) . _) (nmskip u) _ u))
          _ ())
   (nmnext? fs L) (fs @ (['label x] . u) (x = L || nmnext? u L) _ ())
   (nmskip fs) (fs @ ((('label . _) && !(dlab? <fs)) . _) fs (_ . u) (nmskip u) _ ())
   (nmpast fs) (fs @ (('label . _) . u) (nmpast u) _ fs)
   ; in a block, a pure def written again before any read goes: the later write a whole one, by a
   ; pure form not reading it. a label, a transfer, raw bytes, or any other write keeps it
   nmfull '(li la tpa lea mov add sub and or xor imul shl shr sar not neg sx1 sx2 sx4 zx1 zx2 zx4)
   (nmover g fs)
    (: (ud f) (raops g f @ [u d] [u d] _ ())
       (whole? f x) (two? f && elem <f nmfull && (ud f @ [u d] (d = [x] && nelem x u) _ ()))
       (dead? x l) (l @ (f . v) (? (dlab? f) (dead? x v)
                                   (ud f @ [u d] (? (elem x u) () (elem x d) (whole? f x) (elem <f '(label jmp br ret call callr fix raw)) () (dead? x v)) _ ()))
                       _ ())
       (go l) (l @ (f . v) (? (whole? f (f 1) && lovr? g (f 1) && !(nmflg? v) && dead? (f 1) v) (go v) (f . go v)) _ ())
       (go fs))

   ; a value's bounds [lo hi], forward through a block: an extension that cannot change its
   ; operand goes
   nmext {'zx1 [0 255] 'zx2 [0 65535] 'zx4 [0 4294967295] 'sx1 [-128 127] 'sx2 [-32768 32767] 'sx4 [-2147483648 2147483647]}
   nmldw {'ldu1 [0 255] 'ldxb [0 255] 'ldu2 [0 65535] 'ldxh [0 65535] 'ldu4 [0 4294967295] 'ldxw [0 4294967295]
          'ld1 [-128 127] 'ld2 [-32768 32767] 'ld4 [-2147483648 2147483647] 'ldxsw [-2147483648 2147483647]}
   nmneg {'lt 'ge 'ge 'lt 'le 'gt 'gt 'le 'eq 'ne 'ne 'eq 'below 'ae 'ae 'below 'be 'above 'above 'be}
   nmwctl {'label 1 'jmp 1 'br 1 'ret 1 'jmpt 1 'cmp 1}
   (nmcov n) (n < 1 ? 0 (2 * nmcov (n // 2) + 1))
   (nmin? a b) (<b <= <a && a 1 <= b 1)
   (nmor a b) [(min <a <b) (max (a 1) (b 1))]
   (nmnn (lo . _)) (0 <= lo)
   ; two values both in [-c-1 c] mix their bits there
   (nmbits x y) (nmcov (max (max (x 1) (-1 - <x)) (max (y 1) (-1 - <y))) @ c [(-1 - c) c])
   (nmand x y) (? (nmnn x && nmnn y) [0 (min (x 1) (y 1))] (nmnn x) [0 (x 1)] (nmnn y) [0 (y 1)]
                  (two? x && two? y) (nmbits x y) ())
   ; a word holds a bound as signed; one worked exactly that fits did not wrap
   ; g 'nmlim: a signed word's bounds [lo hi), pinned by cgen-core
   (nmok g x) (two? x && (g 'nmlim @ [lo hi] (lo <= <x && x 1 < hi)))
   ; x's bounds where (x cc y) holds, an unknown x the whole word
   (nmcut g x cc y)
    ((two? x ? x (g 'nmlim @ [l h] [l (h - 1)])) @ [lo hi]
       (!(two? y) ? x
          (cc @ 'lt [lo (min hi (y 1 - 1))] 'le [lo (min hi (y 1))]
                'gt [(max lo (<y + 1)) hi] 'ge [(max lo <y) hi]
                'eq [(max lo <y) (min hi (y 1))]
                'below (0 <= <y ? [(max lo 0) (min hi (y 1 - 1))] x)
                'be (0 <= <y ? [(max lo 0) (min hi (y 1))] x)
                _ x) @ z (<z <= z 1 ? z x)))
   ; a cmov just after (cmp a k), its target holding a's value: [a k] by the cmov's index
   (nmcmv g fs)
    (: at {}
       (same cs gn d a) (d = a || (cs d @ [x n] (x = a && n = peep gn a 0) _ 0))
       (go l j p cs gn)
        (l @ (f . u)
           (: _ (f @ (['cmov _ d _] && two? p && <p = 'cmp && same cs gn d (p 1)) (pin at j [(p 1) (p 2)]) _ 0)
              (f @ ((_ . _) && dlab? f) (go u (j + 1) p cs gn)
                   ('label . _) (go u (j + 1) f {} gn)
                   _ (raops g f @ [_ ds]
                        (: g2 (foldl (t \ x \ pin t x (peep t x 0 + 1)) gn ds)
                           c2 (foldl (t \ x \ pin t x ()) cs ds)
                           (go u (j + 1) f (f @ (['mov t a] && lovr? g t && lovr? g a) (pin c2 t [a (peep g2 a 0)]) _ c2) g2))
                        _ (go u (j + 1) f {} gn))))
           _ at)
       (go fs 0 () {} {}))
   ; the vregs a bound could matter for: an extension's operand, and what its bound is made of
   (nmdem g fs seeds)                                 ; seeds: these alone, no extension's operand
    (: dep {} dem {}
       (edge t l) (pin dep t (l + dep t))
       _ (map (f \ (f @ ['mov t a] (edge t [a])
                         [('and || 'or || 'xor || 'add || 'sub || 'imul) t x y] (edge t [x y])
                         ['cmov _ t a] (edge t [a])
                         ['cmp t k] (edge t [k])
                         _ 0)) fs)
       (want x) (dem x = () && lovr? g x ? (pin dem x 1, map want (dep x)))
       (two? seeds ? (map want seeds) (map (f \ (f @ ([op t] && two? (nmext op)) (want t) ['cmp t 0] (want t) _ 0)) fs), dem))
   ; x64: a 32-bit load one and, or or xor alone reads, right after it, is that op's own operand
   ; at 32 bits, which clears the answer's top half: exact for an and, and for the others where
   ; the other operand's top half is clear. the index of each such op -> its other operand. asked
   ; once the rounds are done, when a load's address has every fold it will get, and the bounds
   ; walked again only where there is such an op, for its operands alone
   nmx4 {'and '(andm4 andx4) 'or '(orm4 orx4) 'xor '(xorm4 xorx4)}
   (nmx4f g fs) (!(x64? g) || abl? g 'x4f ? fs (nmcand g fs @ c (#(keys c) = 0 ? fs (nmwid1 g fs (nmdem g fs (map c (keys c))) c))))
   (nmcand g fs)
    (: (ld p) (two? p && elem <p '(ldu4 ldxw) && lovr? g (p 2) && (<p = 'ldu4 || lovr? g (p 3)) ? <>p ())   ; the frame's own words keep their load
       (go l j acc)
        (l @ (p . f . u)
             (go (f . u) (j + 1)
                 (f @ ([op d x y] && two? (nmx4 op) && lovr? g d)
                       (ld p @ () acc t (? (x = t && y != t && lovr? g y && (d = y || nelem d >>p)) ([(j + 1) t y] . acc)
                                           (y = t && x != t && lovr? g x && (d = x || nelem d >>p)) ([(j + 1) t x] . acc)
                                           acc))
                      _ acc))
             _ acc)
       (go fs 0 () @ () {}
          cs (nmcnt g fs @ [dn un]
                (foldl (t \ c \ (c @ [j v a] (lovr? g v && peep dn v 0 = 1 && peep un v 0 = 1 ? (pin t j a) t))) {} cs))))
   (nmwid g fs)
    (: dem (nmdem g fs ())
       (#(keys dem) = 0 ? fs (nmwid1 g fs dem {})))
   (nmwid1 g fs dem cand)
    (: lb (vlabs fs)
       ; a table or asm goto's target knows nothing; a loop's head assumes its bounds until they hold
       bad {} back {}
       _ (foldl (i \ f \ (f @ ['jmp L] (peep lb L -1 <= i ? (pin back L 1))
                              ['br _ L] (peep lb L -1 <= i ? (pin back L 1))
                              ['jmpt _ _ ls] (map (L \ pin bad L 1) ls)
                              (('fix . _) && 4 < #f) (map (L \ pin bad L 1) (f 4))
                              _ 0,
                           i + 1)) 0 fs)
       ; only what can change a bound or a state is walked: each as (its index . the forms from it)
       cv (nmcmv g fs)
       (want? f) (f @ ['cmp t _] (dem t != ())
                      ('cmp . _) 0
                      _ (nmwctl <f || two? (nmext <f) || (raops g f @ [_ ds] (any dem ds) _ 0)))
       ws (: (go l j) (l @ (f . u) (want? f || cand j != () ? ((j . l) . go u (j + 1)) (go u (j + 1))) _ ())
             (go fs 0))
       ; one walk under the heads' assumptions A -> [the forms that go, the states into each label, each head's]
       (rnd A)
        (: pend {} hs {} gone {}
           (keep L w) (bad L ? 0 (pin pend L (nmcp w . pend L)))
           (go ws w last fall)
            (ws @ ((j . l) . v)
                   (: f <l u >l
                      (b x) (cint? x ? [x x] (w x))
                      ; any form with no bound to make or use, as itself
                      (rest _)
                       (: t0 (elem <f '(set cmov) ? (f 2) (f 1))
                          (bb x y) (b x @ () () n (b y @ () () m [n m]))
                          ; a load's op to fuse, marked under its own index below zero
                          _ (cand j @ () 0 a (<f = 'and || (b a @ () 0 n (nmin? n [0 4294967295])) ? (pin gone (-1 - j) 1) 0))
                          nb (dem t0 = () ? ()
                                (f @ ['li t k] (b k)
                                     ['mov t a] (b a)
                                     ([op t _ _] && two? (nmldw op)) (nmldw op)
                                     ([op t _ _ _ _] && two? (nmldw op)) (nmldw op)
                                     ([op t] && two? (nmext op)) (nmext op @ e (b t @ () e x (nmin? x e ? x e)))
                                     ['set _ t] [0 1]
                                     ['cmov cc t a] (b a @ () () m (: n (cv j @ [_ k] (nmcut g (b t) (nmneg cc) (b k)) _ (b t)) (two? n ? (nmor n m))))
                                     ['and t x y] (nmand (b x) (b y))
                                     [('or || 'xor) t x y] (bb x y @ () () [n m] (nmnn n && nmnn m ? [0 (nmcov (max (n 1) (m 1)))] (nmbits n m)))
                                     ['add t x y] (bb x y @ () () [n m] [(<n + <m) (n 1 + m 1)])
                                     ['sub t x y] (bb x y @ () () [n m] [(<n - m 1) (n 1 - <m)])
                                     ['imul t x y] (bb x y @ () () [n m] (: p [(<n * <m) (<n * m 1) (n 1 * <m) (n 1 * m 1)] [(foldl min <p >p) (foldl max <p >p)]))
                                     ['shr t k] (b t @ () () n (cint? k && nmnn n ? [(<n >> k) (n 1 >> k)]))
                                     ['sar t k] (b t @ () () n (cint? k ? [(<n >> k) (n 1 >> k)]))
                                     ['shl t k] (b t @ () () n (cint? k && k < 32 ? [(<n * 2 ** k) (n 1 * 2 ** k)]))
                                     _ ()))
                          _ (raops g f @ [_ ds]
                             (map (x \ w x != () ? (pin w x ())) ds,
                              lovr? g t0 && elem t0 ds && nmok g nb ? (pin w t0 nb))
                             _ 0)
                          (go v w j 1))
                      (!(nmwctl <f || two? (nmext <f)) ? (rest 0)
                      (f @ ['label L]
                            (: cs ((fall || j != last + 1 ? [w] ()) + pend L)
                               w0 (bad L || !(two? cs) ? {} (foldl nmmeet <cs >cs))
                               ; a head only jumped back to first guesses the state laid before it
                               w1 (back L ? (A L @ () (two? cs ? w0 (nmcp w)) a (two? cs ? (nmmeet w0 a) (nmcp a))) w0)
                               (back L ? (pin hs L (nmcp w1)), go v w1 j 1))
                           ([op t] && two? (nmext op) && two? (b t) && nmin? (b t) (nmext op)) (pin gone j 1, go v w j 1)
                           ; a value already 0 or 1 made boolean again
                           ['cmp t k] (u @ ((['set 'ne t2] . u2) && k = 0 && t = t2 && lovr? g t && two? (b t) && nmin? (b t) [0 1] && !(nmflg? u2)) (pin gone j 1, pin gone (j + 1) 1, go >v w (j + 1) 1)
                                           ; a branch on it bounds it either way
                                           ((['br cc L] . _) && lovr? g t)
                                            (: (cut c w2) (nmcut g (b t) c (b k) @ z (nmok g z ? (pin w2 t z) w2))
                                               (keep L (cut cc (nmcp w)), cut (nmneg cc) w, go >v w (j + 1) 1))
                                           _ (rest 0))
                           ['jmp L] (keep L w, go v w j 0)
                           ['br _ L] (keep L w, go v w j 1)
                           (('ret || 'jmpt) . _) (go v w j 0)
                           _ (rest 0))))
                  _ 0)
           (go ws {} -1 1, [gone pend hs]))
       ; a head holds when every way in stays under it; one that does not widens, and after six
       ; rounds every head knows nothing
       (held? pend hs L) (hs L @ () 1 h (all (c \ all (k \ (h k @ () 1 x (c k @ () 0 v (nmin? v x)))) (keys h)) (pend L)))
       (fix A k)
        (rnd A @ [out pend hs]
           (filter (L \ !(held? pend hs L)) (keys back) @
              () out
              ls (k < 1 ? (rnd (foldl (t \ L \ pin t L {}) {} (keys back)) @ [o2 _ _] o2)
                    (fix (foldl (t \ L \ pin t L (hs L @ h (nmwide g h (foldl nmmeet h (pend L))))) (nmcp A) ls) (k - 1)))))
       (fix {} 6 @ gone
          (: (fuse p f a) (f @ [op d _ _] ((d = a ? () [['mov d a]]) + [((nmx4 op) (<p = 'ldu4 ? 0 1) . d . >>p)]))
             (kept l j p) (l @ (f . u) (? (gone j) (kept u (j + 1) p)
                                         (gone (-2 - j)) (kept u (j + 1) f)
                                         (gone (-1 - j)) (fuse p f (cand j) + kept u (j + 1) ())
                                         (f . kept u (j + 1) ()))
                          _ ())
             (kept fs 0 ()))))
   ; a head's bounds after a round: each that grew, to 32 bits or none
   (nmwide g h m) (foldl (t \ k \ (m k @ v (pin t k (h k @ () (nmstep g v) x (nmin? v x ? v (nmstep g v)))))) {} (keys m))
   (nmstep g v) (? (nmin? v [0 4294967295] && nmok g [0 4294967295]) [0 4294967295]
                   (nmin? v [-2147483648 2147483647]) [-2147483648 2147483647] ())
   ; the next form reads the flags a compare left
   (nmflg? u) (u @ ((('br || 'set || 'cmov) . _) . _) 1 _ 0)
   (nmcp w) (foldl (t \ k \ (w k @ () t v (pin t k v))) {} (keys w))
   ; two blocks' bounds where they join: the span of each both know
   (nmmeet a b) (foldl (t \ k \ (a k @ () t x (b k @ () t y (pin t k (nmor x y))))) {} (keys a))

   ; per vreg its defs and its reads -> [defs reads]
   (nmcnt g fs)
    (: dn {} un {}
       (bump t x) (lovr? g x ? (pin t x (peep t x 0 + 1)))
       _ (map (f \ (raops g f @ [u d] (map (bump un) u, map (bump dn) d) _ 0)) fs)
       [dn un])

   ; only the defs
   (nmdn g fs)
    (: dn {}
       (map (f \ (raops g f @ [_ d] (map (x \ lovr? g x ? (pin dn x (peep dn x 0 + 1))) d) _ 0)) fs, dn))

   ; a one-def vreg copied from another, or holding a literal that fits an immediate -> [copies literals]
   (nmmaps g fs dn)
    (: cp {} kc {}
       (one? x) (lovr? g x && peep dn x 0 = 1)
       _ (map (f \ (f @ ([('mov || 'movapd) x y] && one? x && one? y) (pin cp x y)
                        (['li x k] && one? x && cint? k && fits32 k) (pin kc x k)
                        _ 0)) fs)
       [cp kc])
   ; a literal as a word narrower than 32 bits holds it, sign-extended; a wider word's as it is
   (nmw g n) (wsize g < 4 && cint? n ? (: m (2 ** (8 * wsize g)) r ((n % m + m) % m) (r < m // 2 ? r (r - m))) n)
   ; two literals under an op, the bitwise ones over naturals only | ()
   (nmk op x y) (op @ 'add (x + y) 'sub (x - y) 'imul (x * y)
                      _ (x < 0 || y < 0 ? () (op @ 'and (x & y) 'or (x | y) _ (x ^ y))))
   ; the copies' readers read the source, and a literal rides where the form takes an immediate;
   ; a one-def vreg folded to a literal is one from there on
   (nmsub g fs cp kc dn)
    (: (r x) (cp x @ () x y (r y))
       (lit d n) ((lovr? g d && peep dn d 0 = 1 ? (pin kc d n)), ['li d n])
       (k x) (kc (r x) @ () () n (nmw g n))
       (kv x) (cint? x ? (nmw g x) (k x))
       (imm f) (f @ ([op d a b] && elem op raalu)
                     (: x (kv a) y (kv b) n (cint? x && cint? y ? (nmk op x y))
                        (? (cint? n && (wsize g < 4 || fits32 n)) (lit d (nmw g n))
                           (cint? y && imma g op y) [op d a y]
                           (cint? x && elem op racomm && imma g op x) [op d b x]
                           f))
                    ([op d a b] && tf g 'adci && elem op '(adds adc adcs subs sbc sbcs)) (k b @ () f n [op d a n])
                    ([o a b] && elem o '(cmp cmpc)) (k b @ () f n (imma g 'cmp n ? [o a n] f))
                    ([op b o v] && x86? g && nmsi op) (k v @ () f n (k b @ () [(nmsi op) b o n] _ f))
                    ['mov d y] (k y @ () f n ['li d n])
                    f)
       ; an unsigned divide or remainder by a power of two: a shift or a mask
       (pw x) (cint? x && 0 < x && x & (x - 1) = 0)
       (dv f) (f @ (('udiv . d . a . b . _) && pw (kv b)) [['mov d a] ['shr d (nmlog (kv b))]]
                   (('urem . d . a . b . _) && pw (kv b) && imma g 'and (kv b - 1)) [['and d a (kv b - 1)]]
                   _ ())
       ; a compare of two known values decides its branch or select, lo.l laying a compare before each. in a
       ; block a value of more defs is known too, from its last literal
       (kb t x) (cint? x ? (nmw g x) (peep t x () @ () (k x) n n))
       ; a compare chain, low word first, every word known: its truth, the form reading the flags and what
       ; follows; () when a later form reads the flags too, unless a branch taken leaves them behind
       (kcv t l)
        (: (known? l) (foldl (a \ x \ a && cint? x) 1 l)
           ; the words as one number, each a word's bits whatever its literal's spelling, signed where cc is
           (kw ws cc) (: b (2 ** (8 * wsize g)) m (b ** #ws) v (foldl (a \ w \ a * b + (w % b + b) % b) 0 (rev ws))
                       (elem cc '(lt le gt ge) && m // 2 <= v ? (v - m) v))
           (go l xs ys)
            (l @ (['cmpc a b] . u) (go u (xs + [a]) (ys + [b]))
                 ((f . u) && (f @ (('br || 'set || 'cmov) . cc . _) (peep nmcc cc ()) _ ()))
                  (: as (map (kb t) xs) bs (map (kb t) ys)
                   (!(known? as && known? bs) ? ()
                    (: z (nmcc (f 1) (kw as (f 1)) (kw bs (f 1)) ? 1 0)
                     (nmflg? u && !(z && <f = 'br) ? () [z f u]))))
                 _ ())
         (l @ (['cmp a b] . u) (go u [a] [b]) _ ()))
       (kbr l t)
        (l @ ((['cmp _ _] . _) && two? (kcv t l))
              (kcv t l @ [1 ['br _ L] u] (['jmp L] . kbr u t)
                         [0 ['br _ _] u] (kbr u t)
                         [z ['cmov _ d s] u] (kbr (z = 1 ? (['mov d s] . u) u) t)
                         [z ['set _ d] u] (kbr (['li d z] . u) t))
             ; a cmov of the value its target already holds, and its compare when nothing else reads the flags
             ((['cmp _ _] . ['cmov _ d s] . u) && cint? (kb t d) && kb t d = kb t s && !(nmflg? u)) (kbr u t)
             ((['cmov _ d s] . u) && cint? (kb t d) && kb t d = kb t s) (kbr u t)
             (f . u)
              (: f2 (f @ ([op _ _ _] && elem op raalu && !(nmflg? u)) (kf t f) _ f)
                 (f2 . kbr u (f2 @ ((_ . _) && dlab? f2) t
                                 ('label . _) {}
                                 ['li d n] (pin t d (nmw g n))
                                 ['mov d y] (kb t y @ () (pin t d ()) n (pin t d n))
                                 ; a kit writes its operands as well as its defs, and raw bytes or a form raops
                                 ; can't read may write anything
                                 (('fix || 'raw) . _) {}
                                 _ (raops g f2 @ [_ ds] (foldl (t2 \ d \ pin t2 d ()) t ds) _ {}))))
             _ ())
       ; an op over values known in the block: their literal, or an identity's operand
       (kf t f)
        (f @ [op d a b]
             (: x (kb t a) y (kb t b) n (cint? x && cint? y ? (nmk op x y))
                (? (cint? n && (wsize g < 4 || fits32 n)) ['li d (nmw g n)]
                   ((x = 0 || y = 0) && elem op '(and imul)) ['li d 0]
                   ((y = 0 && elem op '(add sub or xor)) || (y = 1 && op = 'imul)) (mv d a)
                   ((x = 0 && elem op '(add or xor)) || (x = 1 && op = 'imul)) (mv d b)
                   f))
             _ f)
       ; a copy of an operand, which may be a literal the op took as its immediate
       (mv d v) (cint? v ? ['li d (nmw g v)] ['mov d v])
       (kbr (catmap (f \ (f @ ([('mov || 'movapd) x _] && peep cp x ()) ()
                         (_ . _) (map r f @ f2 (dv f2 @ () [(imm f2)] fs2 fs2))
                         [f])) fs) {}))
   (nmlog n) (n <= 1 ? 0 (1 + nmlog (n // 2)))
   ; a literal and the one-register rewrite after it: one literal
   nmun {'neg (k \ 0 - k) 'not (k \ -1 - k)
         'zx1 (k \ (k % 256 + 256) % 256) 'zx2 (k \ (k % 65536 + 65536) % 65536)
         'zx4 (k \ (k % 4294967296 + 4294967296) % 4294967296)
         'sx1 (k \ (k % 256 + 256) % 256 @ z (z < 128 ? z (z - 256)))
         'sx2 (k \ (k % 65536 + 65536) % 65536 @ z (z < 32768 ? z (z - 65536)))
         'sx4 (k \ (k % 4294967296 + 4294967296) % 4294967296 @ z (z < 2147483648 ? z (z - 4294967296)))}
   nmsv {'shlv 'shl 'shrv 'shr 'sarv 'sar}
   ; ..and a shift by a literal count, as the word lays it: a shl past the word's range stays
   (nmlit g fs)
    (: bw (8 * wsize g)
       h ((bw - 1) 2)
       (sh op k n) (? !(0 <= n && n < bw && 0 - h <= k && k < h) ()
                      (op = 'sar) [(k >> n)]
                      (op = 'shr) [((k < 0 ? (k + h + h) k) >> n)]
                      (k * n 2 @ r (0 - h <= r && r < h ? [r])))
       ; a value past the word's two spellings wraps into it
       (fit r) (0 - h <= r && r < h + h ? r ((r % (h + h) + h + h) % (h + h) @ z (z < h ? z (z - h - h))))
       (go fs)
        (fs @ ((['li t k] . [op t2] . u) && t = t2 && cint? k && peep nmun op ()) (go (['li t (fit (nmw g ((nmun op) k)))] . u))
              ((['li t k] . [op t2 n] . u) && t = t2 && cint? k && cint? n && elem op '(shl shr sar) && two? (sh op k n))
               (go (['li t <(sh op k n)] . u))
              ; a count lo.l copied to r1 for the one shift after it, known: the immediate shift
              ((['li 'r1 k] . [op d 'r1] . u) && cint? k && 0 <= k && k < bw && peep nmsv op ())
               (go ([(nmsv op) d k] . u))
              (f . u) (f . go u)
              _ ())
       (go (dlflo go fs)))

   ; within a block, a vreg's one def but its declaration's while what it read still holds: copies
   ; read through, an add or lea of a literal moves into the offset, an add of a scaled index into an
   ; indexed form. av: each def that holds, rv: per register the defs that read it, so a write drops
   ; them; a def that reads its own target is never held
   (nmloc g fs)
    (: dr (foldl (t \ f \ (f @ (('cdef . _) && !(abl? g 'nmdecl)) t
                                _ (raops g f @ [_ d] (foldl (t2 \ x \ (lovr? g x ? (pin t2 x (peep t2 x 0 + 1)) t2)) t d) _ t))) {} fs)
       (one? x) (lovr? g x && peep dr x 0 = 1)
       ; avr: an address two loads or stores read stays one pair, Z kept across them, not one ldx each
       nu (tpass? g 'idxshare && !(abl? g 'ldxone) ? (foldl (t \ f \ (raops g f @ (u . _) (foldl (t2 \ x \ (lovr? g x ? (pin t2 x (peep t2 x 0 + 1)) t2)) t u) _ t)) {} fs) {})
       (go fs av rv)
        (fs @ (f . u)
               (f @ ((_ . _) && dlab? f) (f . go u av rv)
                    ('label . _) (f . go u {} {})
                    _ (nmfold g f av nu @ f2
                       (raops g f2 @ [rs ds]
                          (: _ (map (d \ (map (t \ pin av t ()) (rv d), pin av d (), pin rv d ())) ds)
                             e (f2 @ ([('add || 'lea || 'imul || 'and) t _ _] && one? t && nelem t rs) rs
                                     (['mov t y] && one? t && lovr? g y && y != t) [y]
                                     (['li t k] && one? t) ()
                                     _ 'no)
                             _ (e = 'no ? 0 (pin av <>f2 f2, map (x \ pin rv x (<>f2 . rv x)) e))
                             (f2 . go u av rv))
                          _ (f2 . go u {} {}))))
              _ ())
       (go fs {} {}))
   (nmav av x) (av x)
   (nmfold g f0 av nu)
    (: (cpy x) (nmav av x @ ['mov _ y] y _ x)
       f (f0 @ (('fix || 'cdef || 'cuse) . _) f0 (_ . _) (map cpy f0) f0)
       ; a scale is a literal, or a register a literal loaded (a64 multiplies registers alone)
       (scl s) (cint? s ? s (nmav av s @ ['li _ k] k _ ()))
       (base b o) (nmav av b @ ([('add || 'lea) _ b2 k] && cint? k && cint? o && fits32 (o + k)) [b2 (o + k)] _ ())
       (idx b o) (? (1 < peep nu b 0) ()
                    (nmav av b @ (['add _ b2 x] && lovr? g x)
                                  (nmav av x @ (['imul _ i s] && elem (scl s) '(1 2 4 8)) [b2 i (scl s) o] _ [b2 x 1 o])
                                 _ ()))
       (f @ ([op d b o] && elem op (ldops9 + fldops))
             (base b o @ [b2 o2] [op d b2 o2]
                _ (nmxop g op @ () f xo (idx b o @ [b2 i s o2] (nmxfar g xo o2 ? f [xo d b2 i s o2]) _ f)))
            ([op b o v] && elem op (gstops + fstops))
             (base b o @ [b2 o2] [op b2 o2 v]
                _ (nmxsop g op @ () f xo (idx b o @ ([b2 i s o2] && (o2 = 0 || !(aa32? g))) (nmxfar g xo o2 ? f [xo b2 i s o2 v]) _ f)))
            ([op d b o] && elem op leaops)
             (base b o @ [b2 o2] [op d b2 o2]
                _ (<f = 'lea && o = 0 && lovr? g b ? ['mov d b] f))                 ; no offset is a copy
            ; an indexed form's base and displacement fold the same way, not a64's frame base, which
            ; may be sp, nor where v6-M's form has no displacement
            ([op d b i s o] && elem op (xops + fxops))
             (base b o @ ([b2 o2] && !(nmxfar g op o2) && !(a64? g && b2 = 'r4) && (o2 = 0 || !(v6m? g))) [op d b2 i s o2] _ f)
            ([op b i s o v] && elem op (stxops + fstxops))
             (base b o @ ([b2 o2] && !(nmxfar g op o2) && !(a64? g && b2 = 'r4) && (o2 = 0 || !(aa32? g))) [op b2 i s o2 v] _ f)
            ([op b o v] && elem op siops) (base b o @ [b2 o2] [op b2 o2 v] _ f)
            ; an add of a literal onto a literal's sum is one add
            (['add d a k] && cint? k && lovr? g a) (base a k @ ([b2 o2] && lovr? g b2) ['add d b2 o2] _ f)
            ['cmp t 0] (nmav av t @ (['and _ a k] && (!(charm? k) || immok g 'log k)) ['test a k] _ f)
            f))

   ; (op t ..) (mov x t), t's one def and one read: the op writes x
   (nmsink g fs)
    (nmcnt g fs @ [dn un]
       (: (own? f t x) (raops g f @ [u [d]] (d = t && nelem t u && #(filter (y \ y = t) f) = 1 &&
                                             !(<f = 'sub && elem x u) && nelem <f '(fix call callr cdef))
                                    _ ())
          (go fs) (fs @ ((f . [('mov || 'movapd) x t] . u) && lovr? g x && lovr? g t && lofr? g x = lofr? g t &&
                         peep dn t 0 = 1 && peep un t 0 = 1 && own? f t x)
                         ((map (y \ y = t ? x y) f) . go u)
                        (f . u) (f . go u)
                        _ ())
          (go (dlflo go fs))))

   (nmround g fs0)
    (nmwid g (nmlit g fs0) @ fs
       (nmdn g fs @ dn
          (nmmaps g fs dn @ [cp kc]
             ; the substitution may add defs, so the block pass counts again; a literal it copies
             ; down folds into the rewrite after it now
             (nmlit g (dlalias g cp (nmsub g fs cp kc dn)) @ f2 (nmdn g f2 @ d2 (nmsink g (radce g (nmshl g (nmloc g f2) d2))))))))
   ; -g keeps what the copies' readers read, so a C name whose vreg went is found under the other:
   ; 'dlal vreg -> vreg
   (dlalias g cp fs)
    (? !(g 'dlcur) fs
       (g 'dlal @ () (pin g 'dlal cp) u (foldl (\ a x (a x @ () (pin a x (cp x)) _ a)) u (keys cp)), fs))
   ; a multiply by a power of two the fold left is a shift, through a register too;
   ; x86's literal by 3, 5 or 9 of one a lea, then the shift
   (nmshl g fs dn)
    (: (lg n) (n = 1 ? 0 (1 + lg (n >> 1)))
       kv (foldl (t \ f \ (f @ (['li k n] && lovr? g k && peep dn k 0 = 1) (pin t k n) _ t)) {} fs)
       (p2 n) (cint? n && 1 < n && n & (n - 1) = 0)
       (odd n) (n & 1 = 1 ? n (odd (n >> 1)))
       (x86k d a k) (odd k @ m ((m = 1 ? (a = d ? () [['mov d a]]) [['leax d a a (m - 1) 0]]) + (1 < k // m ? [['shl d (lg (k // m))]])))
       (kx86? k) (cint? k && 1 < k && (k & (k - 1) = 0 || elem (odd k) '(3 5 9)))
       (go fs) (fs @ ((['mov d a] . ['imul d2 x k] . u) && d = d2 && d = x && kx86? k) (x86k d a k + go u)
                     (f . u) (((f @ (['imul d a k] && kx86? k) (x86k d a k)
                                     (['imul d a k] && lovr? g k && p2 (kv k)) ((a = d ? () [['mov d a]]) + [['shl d (lg (kv k))]])
                                     _ [f])) + go u)
                     ())
       (x86? g ? (go (dlflo go fs))
          (catmap (f \ (f @ (['imul d a k] && lovr? g k && p2 (kv k)) [['mov d a] ['shl d (lg (kv k))]]
                            ; a byte literal that rides as the immediate
                            (['imul d a k] && tf g 'mul8 && p2 k) [['mov d a] ['shl d (lg k)]]
                            _ [f])) fs)))
   ; a wide literal or an address a loop makes again each time round, one-def, is made once ahead of
   ; the outermost loop entered only by its head or a jump to its test; the same one again is a
   ; copy. a few to a loop, each a register held across it. -> fs itself when nothing moves
   nmhmax 4
   (nmhoist g fs)
    (: dn (nmdn g fs)
       lab {} ft {} n (foldl (i \ f \ (pin ft i f, (f @ ['label L] (pin lab L i) _ 0), i + 1)) 0 fs)
       (dests f) (f @ ['jmp L] [L] ['br _ L] [L] ['jmpt _ _ ls] ls (('fix . _) && 4 < #f) (f 4) _ ())
       refs (catmap (i \ map (L \ [i (peep lab L -1)]) (dests (ft i))) ^n)
       far (foldl (t \ r \ (r @ ([i a] && 0 <= a <= i && peep t a -1 < i) (pin t a i) _ t)) {} refs)   ; head -> last jump back
       spans (sort (keys far))
       (bk i) (0 <= i && dlab? (ft i) ? (bk (i - 1)) i)
       (pre a b)                                         ; the index the span's values go ahead of | ()
        (: q (bk (a - 1))
           p (0 <= q && (ft q @ ['jmp E] (a < peep lab E -1 <= b) _ 0) ? q a)
           (any (r \ r @ [i t] (a <= t <= b && !(a <= i <= b) && i != p) _ 0) refs ? () p))
       (hoist? f) (f @ (['li t k] && lovr? g t && peep dn t 0 = 1 && cint? k && !(fits32 k)) 1
                       (['la t _] && lovr? g t && peep dn t 0 = 1) 1
                       _ 0)
       ins {} out {}                                     ; index -> what goes ahead of it, last first; a form's fate
       (add p i f)
        (: k (show (f 2)) seen (peep ins p ())
           (assoc k seen @ () (#seen < nmhmax ? (pin ins p ((k . f) . seen), pin out i 1) 0)
                            e (pin out i ['mov (f 1) (>e 1)])))
       (seat l i f)
        (l @ (a . u) (a <= i <= far a ? (pre a (far a) @ () (seat u i f) p (add p i f)) (seat u i f)) _ 0)
       _ (map (i \ (hoist? (ft i) ? (seat spans i (ft i)) 0)) ^n)
       (#(keys out) = 0 ? fs
          (catmap (i \ map cup (rev (peep ins i ())) + (out i @ () [(ft i)] 1 () m [m])) ^n)))
   ; t32 has no scaled index. in an innermost rotated loop, (jmp E) (label L) .. (br cc L), entered
   ; only by that jump: an address B + (v << k), v the loop's one-step counter and B the same all
   ; through it, read only in its own straight run, becomes a pointer set ahead of the jump and
   ; stepped beside v; a load or store at the pointer, then its step in the same straight run, is
   ; one post-increment. -> fs itself when nothing moves
   nmpi {'ldss 'ldsspi 'ld4 'ldpi4 'ldu4 'ldpi4 'ld 'ldpi4}
   nmps {'stss 'stsspi 'st4 'stpi4 'st 'stpi4}
   (nmrd g f) (raops g f @ [u d] [u d] _ [() ()])
   (nmlsr g fs)
    (: lab {} ft {} n (foldl (i \ f \ (pin ft i f, (f @ ['label L] (pin lab L i) _ 0), i + 1)) 0 fs)
       (dests f) (f @ ['jmp L] [L] ['br _ L] [L] ['jmpt _ _ ls] ls (('fix . _) && 4 < #f) (f 4) _ ())
       refs (catmap (i \ map (L \ [i (peep lab L -1)]) (dests (ft i))) ^n)
       held {} _ (map (r \ (r @ [_ t] (pin held t 1) _ 0)) refs)
       ; no form strictly between i and j a referenced label or a transfer
       (run? i j) (all (x \ ft x @ ['label L] !(held (lab L)) (('jmp || 'br || 'jmpt || 'ret || 'jmpr) . _) 0 _ 1) (map (+ (i + 1)) ^(j - i - 1)))
       (loop? a b) (0 < a && (ft (a - 1) @ ['jmp E] (a < peep lab E -1 <= b) _ 0) &&
                    all (r \ r @ [i t] ((a <= t <= b ? (a <= i <= b || i = a - 1) 1) && (a <= i <= b && t <= i ? (i = b && t = a) 1)) _ 1) refs)
       loops (catmap (r \ r @ ([b a] && 0 <= a < b && loop? a b) [[a b]] _ ()) refs)
       us {} ds {}
       (cnt t x) (pin t x (peep t x 0 + 1))
       _ (map (f \ (nmrd g f @ [u d] (map (cnt us) u, map (cnt ds) d))) fs)
       (uses x) (filter (i \ nmrd g (ft i) @ [u _] (elem x u) _ 0) ^n)
       ; a loop's plan [drops renames pre steps]: forms gone, [vreg pointer] read through, forms ahead
       ; of the jump, [i P d] a step after form i
       (plan lp)
        (lp @ [a b]
           (: span (map (+ a) ^(b - a + 1))
              dl {} _ (map (i \ (nmrd g (ft i) @ [_ d] (map (cnt dl) d))) span)
              (ivat v) (filter (i \ ft i @ (['add x y c] && x = v && y = v && cint? c) 1 _ 0) span @ [i] i _ ())
              (iv? v) (peep dl v 0 = 1 && ivat v != ())
              (inv? x) (lovr? g x && peep dl x 0 = 0)
              (tri j)
               (ft j @ (['mov t v] && lovr? g t && lovr? g v && iv? v)
                        (ft (j + 1) @ (['shl t2 k] && t2 = t && cint? k && 0 <= k <= 3)
                           (ft (j + 2) @ (['add x p q] && (p = t && inv? q || q = t && inv? p) && lovr? g x &&
                                           peep ds x 0 = 1 && peep us t 0 = 2 && peep ds t 0 = 2)
                              (: e (uses x) s (ivat v)
                                 (two? e && all (i \ j + 2 < i < s && run? (j + 2) (i + 1)) e ? [j v k (p = t ? q p) x]))
                              _ ())
                           _ ())
                        _ ())
              ts (filter two? (map tri span))
              ps (foldl (t \ c \ (c @ [_ v k B _] (show [v k B] @ key (t key @ () (pin t key [(lomk g) v k B]) _ t)) _ t)) {} ts)
              (ptr c) (c @ [_ v k B _] <(ps (show [v k B])) _ ())
              ks (sort (keys ps))
              ; the exit (cmp v m) (br below L), v read by nothing else but its step: a pointer's
              ; test against B + (m << k), and v goes
              (lftr P v k2 B)
               (: s (ivat v) nv #(filter (c \ c 1 = v) ts)
                  (ft (b - 1) @ (['cmp x m] && x = v && (cint? m || inv? m) && (ft b @ ['br 'below _] 1 _ 0) &&
                                 0 < ft s 3 && peep us v 0 = nv + 2)
                     (lomk g @ E [[s] ((cint? m ? [['li E (m << k2)]] [['mov E m] ['shl E k2]]) + [['add E E B]]) [(b - 1) ['cmp P E]]])
                     _ ()))
              lf (ks @ (k . _) (ps k @ [P v k2 B] (lftr P v k2 B) _ ()) _ ())
              [(catmap (c \ c @ [j _ _ _ _] [j (j + 1) (j + 2)] _ ()) ts + (lf @ [d _ _] d _ ()))
               (map (c \ c @ [_ _ _ _ x] [x (ptr c)] _ ()) ts)
               (catmap (k \ ps k @ [P v k2 B] [['mov P v] ['shl P k2] ['add P P B]] _ ()) ks + (lf @ [_ p _] p _ ()))
               (map (k \ ps k @ [P v k2 B] [(ivat v) P (ft (ivat v) 3 * (1 << k2))] _ ()) ks)
               (lf @ [_ _ r] [r] _ ())])
         _ [() () () () ()])
       rs (map (lp \ [lp (plan lp)]) loops)
       (any (r \ r @ [_ [(_ . _) _ _ _ _]] 1 _ 0) rs ? (nmpinc g (nmlsr2 fs ft n rs)) fs))
   (nmlsr2 fs ft n rs)
    (: drop {} ren {} pre {} stp {} rep {}
       _ (map (r \ (r @ [[a _] [d e p s x]]
                       (map (j \ pin drop j 1) d, map (y \ pin ren (y 0) (y 1)) e, pin pre (a - 1) p,
                        map (y \ y @ [i P d2] (pin stp i (peep stp i () + [['add P P d2]])) _ 0) s,
                        map (y \ pin rep (y 0) (y 1)) x)
                       _ 0)) rs)
       (sub f) (atom? f ? f (map (x \ peep ren x x) f))
       (catmap (i \ peep pre i () + (drop i ? () [(sub (peep rep i (ft i)))]) + peep stp i ()) ^n))
   ; a pointer's step folds into the load or store just behind it in its straight run
   (nmpinc g fs)
    (: held {} _ (map (f \ (f @ ['jmp L] (pin held L 1) ['br _ L] (pin held L 1) ['jmpt _ _ ls] (map (L \ pin held L 1) ls) _ 0)) fs)
       (stop? f) (f @ ['label L] (held L) (('jmp || 'br || 'jmpt || 'ret || 'jmpr || 'fix || 'call || 'callr) . _) 1 _ 0)
       ; back from the step over forms that leave P be, to the one that reads it
       (fold acc P)
        (acc @ (f . u)
                (? (stop? f) ()
                   (f @ (['ldss w b 0] || ['ld4 w b 0] || ['ldu4 w b 0] || ['ld w b 0]) (b = P && w != P) _ 0)
                    (f @ [op w _ _] [([(nmpi op) w P] . u)] _ ())
                   (f @ (['stss b 0 w] || ['st4 b 0 w] || ['st b 0 w]) (b = P && w != P) _ 0)
                    (f @ [op _ _ w] [([(nmps op) P w] . u)] _ ())
                   (nmrd g f @ [x y] (elem P x || elem P y) _ 1) ()
                   (fold u P @ () () [l] [(f . l)]))
               _ ())
       (go acc l)
        (l @ ((['add P P 4] && lovr? g P) . u) (fold acc P @ () (go (<l . acc) u) [a2] (go a2 u))
             (f . u) (go (f . acc) u)
             _ (rev acc))
       (go () fs))
   ; avr: a compare of two values extended alike is a byte's, unsigned when both are
   ; zero-extended; then a value whose high byte no reader takes is worked a byte at a time, and
   ; its extension goes
   nmbop {'add 'addb 'sub 'subb 'and 'andb 'or 'orb 'xor 'xorb 'imul 'mulb 'li 'lib 'neg 'negb 'not 'notb
          'shl 'shlb 'ldu1 'ldb 'ld1 'ldb 'mov 'mov}
   nmbun {'lt 'below 'le 'be 'gt 'above 'ge 'ae}
   nmbcc '(eq ne lt le gt ge below be above ae)
   (nmbyte g fs) (!(tpass? g 'nmbyte) || abl? g 'byte || any (f \ elem <f '(jmpr jmpm)) fs ? fs (nmbhi g (nmxcmp g fs 1)))
   ; each vreg a bit, in the order first asked
   (nmbits1 _) (: ix {} nb {'n 0} (x \ ix x @ () (nb 'n @ k (pin nb 'n (k + 1), pin ix x (1 << k), 1 << k)) b b))
   ; forward, the vregs zero- and sign-extended from their low w bytes as [z s], over every way in;
   ; a compare whose operands both are reads only those bytes: cmpb for a byte, cmp4 for a word
   (nmxcmp g fs w)
    (: n #fs ft {} _ (foldl (i \ f \ (pin ft i f, i + 1)) 0 fs)
       sc (vsucc fs)
       pr (foldl (t \ i \ foldl (t2 \ j \ pin t2 j (i . t2 j)) t (sc i)) {} ^n)
       bit (nmbits1 0)
       zt (w @ 1 'zx1 'zx4) st (w @ 1 'sx1 'sx4)
       zm (nmext zt 1) sl <(nmext st) sm (nmext st 1)
       (zk? k) (0 <= k && k <= zm)
       (sk? k) (sl <= k && k <= sm)
       (zx? v x) (cint? x ? (zk? x) (lovr? g x && v 0 & bit x != 0))
       (sx? v x) (cint? x ? (sk? x) (lovr? g x && v 1 & bit x != 0))
       (clr v ds) (foldl (u \ x \ (lovr? g x ? (bit x @ m [((u 0 | m) ^ m) ((u 1 | m) ^ m)]) u)) v ds)
       (step v f)
        (: (one t z s) (!(lovr? g t) ? v (clr v [t] @ u (bit t @ m [(u 0 | (z ? m 0)) (u 1 | (s ? m 0))])))
           (rng t r) (one t (zk? <r && zk? (r 1)) (sk? <r && sk? (r 1)))
           (f @ ([op t] && two? (nmext op)) (rng t (nmext op))
                ((op . t . _) && two? (nmldw op)) (rng t (nmldw op))
                (['li t k] && cint? k) (one t (zk? k) (sk? k))
                ['mov t a] (one t (zx? v a) (sx? v a))
                ['and t x y] (one t (zx? v x || zx? v y) (sx? v x && sx? v y))
                [('or || 'xor) t x y] (one t (zx? v x && zx? v y) (sx? v x && sx? v y))
                ['set _ t] (one t 1 1)
                (['shr t k] && cint? k && 8 * w <= k) (one t 1 0)
                _ (raops g f @ [_ ds] (clr v ds) _ v)))
       out {} top [-1 -1]
       (inw i) (i = 0 ? [0 0] (foldl (a \ p \ (out p @ () a o [(a 0 & o 0) (a 1 & o 1)])) top (peep pr i ())))
       (sw i chg)
        (n <= i ? chg
           (: o (step (inw i) (ft i)) p (out i)
              (pin out i o, sw (i + 1) (two? p && p 0 = o 0 && p 1 = o 1 ? chg 1))))
       (fix _) (sw 0 0 @ 1 (fix 0) 0)
       _ (fix 0)
       rops (w @ 1 '(br set) '(br set cmov))
       ; the run reading a compare's flags, none past it
       (rdrs j) (ft j @ ((op . cc . _) && elem op rops && elem cc nmbcc) (j . rdrs (j + 1)) _ ())
       (flg? f) (two? f && elem <f '(br set cmov cmpc adc sbc adcs sbcs))
       (kind i)
        (ft i @ (['cmp a b] && lovr? g a)
                 (: v (inw i) rs (rdrs (i + 1))
                    (two? rs && !(flg? (ft (i + 1 + #rs))) ?
                       (? (zx? v a && zx? v b) ['u rs] (sx? v a && sx? v b) ['s rs] ())))
                _ ())
       op (w @ 1 'cmpb 'cmp4)
       (go i)
        (n <= i ? ()
           (kind i @ () (ft i . go (i + 1))
                     [k rs] ([[op (ft i 1) (ft i 2)]]
                             + map (j \ (ft j @ (o . cc . r) (o . (k = 'u ? (peep nmbun cc cc) cc) . r))) rs
                             + go (i + 1 + #rs))))
       (go 0))
   ; back, the vregs whose high byte a reader past each form takes; a form whose answer's high
   ; byte none takes, and that reads only its operands' low bytes, is the byte op
   (nmbhi g fs)
    (: n #fs ft {} _ (foldl (i \ f \ (pin ft i f, i + 1)) 0 fs)
       ud (foldl (t \ i \ (raops g (ft i) @ 'bad (pin t i [() ()]) p (pin t i p))) {} ^n)
       sc (vsucc fs)
       bit (nmbits1 0)
       (mask l) (foldl (a \ x \ a | bit x) 0 l)
       br (g 'lobret)
       ; the forms a byte op can lay
       (nok f) (f @ [('add || 'sub || 'and || 'or || 'xor || 'imul) d x y] (lovr? g d && lovr? g x && (lovr? g y || cint? y))
                    ['li d k] (lovr? g d && cint? k)
                    [('neg || 'not) d] (lovr? g d)
                    ['shl d k] (lovr? g d && cint? k)
                    [('ldu1 || 'ld1) d b o] (lovr? g d && lovr? g b && cint? o)
                    ; a register past the allocator's, sp's, has readers raops does not name
                    ['mov d _] (raok? g d)
                    _ 0)
       ; what a byte op still reads whole: a load's address
       (full f) (f @ [('ldu1 || 'ld1) _ b _] [b] _ ())
       (hin i o)
        (: f (ft i) p (ud i) u <p md (mask <>p) kill ((o | md) ^ md)
           (f @ [('zx1 || 'sx1) _] kill
                ['st1 b _ v] (kill | mask (filter (x \ x != v || x = b) u))
                ['cmpb _ _] kill
                (['test _ k] && cint? k && 0 <= k && k <= 255) kill
                ['ret] (br ? kill (kill | mask u))
                ((op . t . _) && nok f && o & bit t = 0) (kill | mask (full f))
                _ (kill | mask u)))
       hl {} ho {}
       (sw i chg)
        (i < 0 ? chg
           (: o (foldl (a \ j \ a | peep hl j 0) 0 (sc i)) h (hin i o)
              (pin ho i o, sw (i - 1) (h != peep hl i 0 ? (pin hl i h, 1) chg))))
       (fix _) (sw (n - 1) 0 @ 1 (fix 0) 0)
       _ (fix 0)
       (rw i f)
        (: o (peep ho i 0)
           (f @ ([('zx1 || 'sx1) t] && lovr? g t && o & bit t = 0) ()
                ((op . t . r) && op != 'mov && nok f && o & bit t = 0) [(nmbop op . t . r)]
                _ [f]))
       (catmap (i \ rw i (ft i)) ^n))
   ; avr: a global's address read only by loads and stores at fixed offsets, three bytes in all
   ; or fewer, goes: each lays lds or sts at the label (ldg ldg1 ldgu1 ldgb stg stg1)
   nmgw {'ld 2 'ld2 2 'ldu2 2 'ld1 1 'ldu1 1 'ldb 1 'st 2 'st2 2 'st1 1}
   nmgop {'ld 'ldg 'ld2 'ldg 'ldu2 'ldg 'ld1 'ldg1 'ldu1 'ldgu1 'ldb 'ldgb 'st 'stg 'st2 'stg 'st1 'stg1}
   (nmlds g fs)
    (!(tpass? g 'nmlds) || abl? g 'lds ? fs
       (: lab {} nd {} nb {}
          (ld? op) (elem op '(ld ld2 ldu2 ld1 ldu1 ldb))
          (st? op) (elem op '(st st2 st1))
          ; a use of x: its bytes when x is the base at a fixed offset, else 'no
          (use f x) (f @ ((op . d . b . o . _) && ld? op && b = x && cint? o) (nmgw op)
                         ((op . b . o . v . _) && st? op && b = x && v != x && cint? o) (nmgw op)
                         _ 'no)
          (add t x k) (peep t x 0 @ a (pin t x (a = 'no || k = 'no ? 'no (a + k))))
          _ (map (f \ (f @ ['la t s] (lovr? g t ? (pin lab t s)) _ 0,
                       raops g f @ (u . d . _) (map (x \ lovr? g x ? (add nd x 1)) d, map (x \ lovr? g x ? (add nb x (use f x))) u) _ 0))
                 fs)
          (go? t) (lab t != () && nd t = 1 && nb t != 'no && 0 < nb t && nb t <= 3)
          (catmap (f \ f @ (['la t _] && go? t) ()
                           ((op . d . b . r) && ld? op && go? b) [(nmgop op . d . lab b . r)]
                           ((op . b . r) && st? op && go? b) [(nmgop op . lab b . r)]
                           _ [f])
                  fs)))
   ; -> the forms normalised; a form whose reads raops cannot say leaves them as they are
   (nmall g fs)
    (any (f \ raops g f @ 'bad 1 _ ()) fs ? fs (nmsetbr g (nmlds g (nmbyte g (nmsf g (nmfwd g (nmx4f g (nmlow g (nmfix g (nmreach (nminv g (nmfuse g fs))) @ r (? (tpass? g 'nmhoist) (nmhoist g r @ h (h == r ? r (nmfix g h))) (tpass? g 'nmlsr) (nmlsr g r @ h (h == r ? r (nmfix g h))) r))))))))))
   ; a frame slot read again within a block, while a vreg still holds what was last stored there or
   ; read from it at that width, is a copy of the vreg. a label, a jump, or a form that might write
   ; memory past the frame forgets every slot; a store into the frame, the slots it may touch; a
   ; write to the vreg, its own
   (nmsfk op) (? (elem op '(ld st)) 'g (elem op '(ldss stss)) 'f 'd)
   (nmsfc c) (c @ 'g 'mov 'f 'movss _ 'movapd)
   (nmsfq g) (g 'nmsfq @ () (: q (foldl (t \ o \ pin t o 1) {} (ldops9 + fldops + leaops + xops + fxops + x4ops + m4ops + aluops + flagops + divops +
                                       wmops + vshops + unops + rafbin +
                                       '(mov movss movapd li fimm fli la tpa laa lapool set cmov cmp test shl shr sar rol ror ror4
                                         ucomiss ucomisd ucom0 br movdxr movdrx movqxr movqrx movqrr movrrq cuse cdef
                                         cvtsi2ss cvtsi2sd cvttss2si cvttsd2si cvtss2sd cvtsd2ss cvth2ss cvtss2h cvth2sd cvtsd2h negss negsd sqrtss sqrtsd))) (pins g 'nmsfq q, q)) t t)
   (nmsf g fs)
    (: (has k o c) (k @ ([o2 c2 v] . u) (o2 = o && c2 = c ? v (has u o c)) _ ())
       (near o k) (filter (e \ abs (<e - o) >= 8) k)
       ; w read again in its block before a write, so the copy keeps it no longer
       (rd? w u) (u @ (f . u2) (f @ ((_ . _) && dlab? f) (rd? w u2) ('label . _) 0 _ (raops g f @ [r d] (elem w r ? 1 (elem w d ? 0 (rd? w u2))) _ 0)) _ 0)
       (go fs k)
        (fs @ (f . u)
              (f @ ([op v 'r4 o] && elem op '(ld ldss ldsd) && charm? o && lovr? g v)
                    (: c (nmsfk op) k2 (filter (e \ e 2 != v) k)
                       (has k o c @ () (f . go u ([o c v] . k2))
                                    w (? (w = v) (go u k) (!(rd? w u)) (f . go u ([o c v] . k2)) ([(nmsfc c) v w] . go u k2))))
                   ([op 'r4 o v] && elem op '(st stss stsd) && charm? o && lovr? g v)
                    (f . go u ([o (nmsfk op) v] . near o k))
                   ([op 'r4 o _] && elem op stops9 && charm? o) (f . go u (near o k))
                   ((_ . _) && dlab? f) (f . go u k)
                   _ (!(two? f) || !(nmsfq g <f) ? (f . go u ())
                        (raops g f @ [_ d] (f . go u (filter (e \ nelem (e 2) d) k)) _ (f . go u ()))))
              _ ())
     (abl? g 'sf ? fs (go fs ())))
   ; a branch on the 0/1 a set just laid from a compare's flags branches on those flags, which
   ; nothing between has moved; the set goes too where that test was its answer's one reader
   ; -g's marks between the four go ahead of them, so -g lays the same code
   (nmsetbr g fs)
    (: un (nmcnt g fs 1)
       (win u0) (dlrun u0 () @ [m1 (s . u1)]
                  (dlrun u1 () @ [m2 (k . u2)] (dlrun u2 () @ [m3 (b . u)] [(m1 + m2 + m3) s k b u] _ ()) _ ())
                  _ ())
       (go l)
        (l @ (c . u0)
              (win u0 @ ([ms ['set cc t] [op t2 0] ['br bc L] u]
                          && two? c && elem <c '(cmp cmp4 test) && elem op '(cmp cmp4) && t = t2 && elem cc nmbcc
                          && elem bc '(ne eq) && lovr? g t)
                         (: b ['br (bc = 'ne ? cc (nmneg cc)) L]
                            (ms + [c] + (un t = 1 ? [b] [['set cc t] b]) + go u))
                        _ (c . go u0))
             _ ())
       (tpass? g 'setbr && !(abl? g 'setbr) ? (go fs) fs))
   ; a 32-bit extension of a vreg whose every reader takes only its low half goes. such a reader:
   ; the extension, a store of 4 bytes or less, a cmp4, or an add, sub, imul, and, or, xor or copy
   ; whose answer is such a vreg in turn or is extended by the next form. a cmp4 none of whose
   ; operands lost its high half is a cmp again
   ; a move into a register a (clo r ..) names, ahead of its call or ret, gives the callee 32 bits:
   ; it is marked (mov t a 'lo) for nmlow, and the clo goes
   (nmclo g fs)
    (: (go l s acc)
        (l @ (f . u) (f @ ('clo . rs) (go u rs acc)
                          (('call || 'callr || 'ret || 'label || 'jmp || 'br || 'jmpt || 'jmpr || 'jmpm) . _) (go u () (f . acc))
                          (['mov t a] && elem t s && !(lovr? g t)) (go u s (['mov t a 'lo] . acc))
                          _ (go u s (f . acc)))
             _ acc)
       (go (rev fs) () ()))
   (nmlow g fs0)
    (: fs (nmclo g (tpass? g 'cmp4 && !(abl? g 'cmp4) && !(any (f \ elem <f '(jmpr jmpm)) fs0) ? (nmxcmp g fs0 4) fs0))
       lv {}
       _ (map (f \ (raops g f @ [u _] (map (x \ lovr? g x ? (pin lv x 1)) u) _ 0)) fs)
       ; a form's full reads, nx the form after it
       (full f nx)
        (: (low? t) (lv t = 1 || (nx @ [('zx4 || 'sx4) v] (v = t) _ 0))
           (f @ [('zx4 || 'sx4) _] ()
                [('st4 || 'st2 || 'st1) b o _] [b o]
                ['cmp4 _ _] ()
                ['mov _ _ 'lo] ()
                [('add || 'sub || 'imul || 'and || 'or || 'xor) t x y] (low? t ? () [x y])
                ['mov t a] (lovr? g t && low? t ? () [a])
                _ (raops g f @ [u _] u _ ())))
       (sweep l c) (l @ (f . u) (sweep u (foldl (c2 \ x \ (lv x = 1 ? (pin lv x 0, 1) c2)) c (full f (dlrun u () @ [_ (n . _)] n _ ())))) _ c)
       (fix _) (sweep fs 0 @ 0 0 _ (fix 0))
       _ (fix 0)
       (lo? x) (lovr? g x && lv x = 1)
       (map (f \ (f @ (['cmp4 a b] && !(lo? a || lo? b)) ['cmp a b] ['mov t a 'lo] ['mov t a] _ f))
          (filter (f \ !(f @ [('zx4 || 'sx4) v] (lv v = 1) _ 0)) fs)))
   ; in a block, past (mov t v) a read of v reads t while neither is written, where that lets v die
   ; at the copy: ra's copy hint then gives the two one register. a form that also writes v or t
   ; (a cmov onto itself has no encoding), or an asm, ends it. a round leaves the names it moved to the next, over fresh liveness
   (nmfwd g fs) (abl? g 'fwd ? fs (nmfwd1 g fs 4))
   (nmfwd1 g fs k)
    (k = 0 ? fs
       (ralive g fs @ [ft ud _ _ out?]
          (: n #fs
             (end? f) (f @ ((_ . _) && dlab? f) 0 (('label || 'jmp || 'br || 'jmpt || 'ret || 'fix || 'cdef || 'cuse) . _) 1 _ 0)
             ; the reads past the copy to rewrite, the last one leaving v dead -> indices | ()
             (scan v t i acc)
              (n <= i ? ()
                 (ft i @ (('label . _) && !(dlab? (ft i))) ()
                    f (ud i @ [u d]
                         (: rd (elem v u) wv (elem v d) wt (elem t d)
                            (? (rd && (wv || wt || end? f)) ()
                               rd (: a2 (i . acc) (out? v i ? (scan v t (i + 1) a2) a2))
                               wv acc
                               (wt || end? f) (out? v i ? () acc)
                               (scan v t (i + 1) acc))))))
             (cp i) (ft i @ ([('mov || 'movapd) t v] && lovr? g t && lovr? g v && t != v && lofr? g t = lofr? g v) [t v] _ ())
             dirty {} rw {}
             _ (map (i \ (cp i @ [t v]
                            (!(dirty t) && !(dirty v) && out? v i ?
                               (scan v t (i + 1) () @ l
                                  (two? l && all (j \ !(two? (rw j))) l ? (map (j \ pin rw j [v t]) l, pin dirty t 1, pin dirty v 1))))
                            _ 0)) ^n)
             (!(two? (keys rw)) ? fs
                (nmfwd1 g (map (i \ (rw i @ [v t] (map (x \ x = v ? t x) (ft i)) _ (ft i))) ^n) (k - 1))))))
   ; a decided branch's dead arm may hold a value's other def: round again without it
   (nmfix g fs)
    (nmover g (nmround g (nmround g fs)) @ r
       (deadlabk (cg-refs (g 'fasecs) {}) (nmreach r) @ d (#d < #r ? (nmfix g d) d)))
)) ; module 'moon
