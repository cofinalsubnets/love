; src/apps/moon/lo.l -- the backend's lowering: AST -> forms over vregs (%nK). a physical
; register appears only in a copy next to the form that demands it (args, results, returns,
; params on entry, the shift count). an arm with no lane answers 'bad and lorefuse names why.
; ra.l lays first and mints the vregs. a value is (ty vreg forms), an lvalue ('v vreg ty) or
; ('a addr-value ty off). ra.l allocates what this lays
(module 'moon
(borrow 'holo)
(:

   (losc? ty) (elem ty ints9 || ty = 'bool || ptr? ty)
   (lofl? ty) (ty = 'double || ty = 'float || h16? ty)
   ; the 16-bit floats, binary16 and bfloat16, stored and passed alike
   (h16? ty) (ty = 'half || ty = 'bf16)
   ; a single's image in its register: a float, or a 16-bit float's bits in its low half
   (lo4? ty) (ty = 'float || h16? ty)
   (losv? ty) (losc? ty || lofl? ty)
   (lomkt g ty) (lofl? ty ? (lomkf g) (lomk g))
   ; a double's bits into the float file, and out: a 32-bit target's two words any two registers
   (lobits g d bits)
    (? (dp? g) (: m (1 << wbits g) u (dsgl? g ? (bits & 4294967295) (u64 bits))
                  (lomk g @ l (lomk g @ h [['li l (u % m)] ['li h (u // m)] ['movqrr d l h]])))
       (lomk g @ t [['li t bits] ['movqxr d t]]))
   ; a constant float tree folded as the target's doubles answer it
   (lofold g e) (dsgl? g ? (ffoldw (gtm g) e) (ffold e))
   ; a zero of ty: riscv reads a single whose upper word is not all ones as a nan
   (lofz g d ty) (rv64? g && ty = 'float ? (lomk g @ t [['li t 0] ['movdxr d t]]) (lobits g d 0))
   (lomv d s) (lofr0? d ? (lofo? d || lofo? s ? ['movss d s] ['movapd d s]) ['mov d s])
   ; a pointer's step: the pointee's size, void and functions one byte
   (lostep g ty) (<>ty @ 'void 1 ('fn . _) 1 ('varr . _) 'bad t (tsz g t))
   (lok g e) (knum g e @ ((k . _) && fits32 k && !(i16? g && !(-32768 <= k && k <= 32767))) [k] ())
   ; d op= k, and lork3 d = a op k: the literal an immediate where the target takes it, else a register
   (lork g op d k) (lork3 g op d d k)
   (lork3 g op d a k) (imma g op k ? [[op d a k]] (lomk g @ t [['li t k] [op d a t]]))
   ; a float compare's condition: arm's fcmp reads unordered as above, so gt and ge stand in
   (lofcc g c) (arm? g ? (c @ 'above 'gt 'ae 'ge 'be 'le 'below 'lt _ c) c)

   ; a fresh register for a value, and the copy of one: a 32-bit pair is two of each
   (lomkv g ty) (? (lowide? g ty) (lomkw g) (pair? g ty || lovw? g ty) (lomk g @ l (lomk g @ h [l h])) (lomkt g ty))
   ; a wide value's local: a vreg a part
   (lovw? g ty) (wval? g ty && tf g 'wvreg)
   (lowide? g ty) (lovw? g ty && 2 < #(lokr g))    ; ..of more than two parts
   (lomvs d s) (two? d ? (lowmv d s) [(lomv d s)])
   ; a float constant's load, kept by its register with the very ops that lay it: a value whose
   ; ops are those, and no others, holds that constant
   (lofc g v x) (: t (peep g 'fcst ()) t2 (t = () ? {} t) (pin g 'fcst (pin t2 (x 1) [(x 2) v]), x))
   (lofk g r fs) (: t (peep g 'fcst ()) e (t = () ? () (peep t r ())) (two? e && <e == fs ? <>e))
   ; a value converted to ty, copied when the conversion writes
   (lotr g [vt r fs] ty)
    (? (cxl? ty || cxl? vt) (vt = ty ? [ty r fs] (locxl g [vt r fs] ty))
       (vt = 'bf16 || ty = 'bf16) (vt = ty ? [ty r fs] (lobtr g [vt r fs] ty))
       (vt = 'half || ty = 'half) (vt = ty ? [ty r fs] (lohtr g [vt r fs] ty))
       (vt = 'f128 || ty = 'f128 || vt = 'f64 || ty = 'f64) (vt = ty ? [ty r fs] (loqtr g [vt r fs] ty))
       (vt = 'f80 || ty = 'f80) (? (vt = ty) [ty r fs] (ia32? g) (x9tr g [vt r fs] ty) (x8tr g [vt r fs] ty))
       (no128? g && (d128? ty || d128? vt)) (t32w? g ? (lowtr g [vt r fs] ty) (lono g ['wide ty], [ty r fs]))
       ((wval? g ty || wval? g vt) && !(gcplx? ty || gcplx? vt)) (lowtr g [vt r fs] ty)
       (vt != ty && (lofl? ty || lofl? vt) && lohk g 'fcvt ()) ((lohk g 'fcvt ()) g [vt r fs] ty)
       (pair? g ty || pair? g vt) (lotrp g [vt r fs] ty)
       (gcplx? ty || gcplx? vt) (locxsame? vt ty ? [vt r fs] (locvt g [vt r fs] ty))
       ; a float constant's own load, made an integer: the integer laid, no float register
       (lofl? vt && ity? ty && lofk g r fs @ v (gem? v && v - v = 0.0))
        (lofk g r fs @ v (lomk g @ d [ty d [['li d (ty = 'bool ? (v = 0.0 ? 0 1) (wrapt (gtm g) ty (ftrunc v)))]]]))
       (lofl? ty || lofl? vt) (lotrf g [vt r fs] ty)
       (two? (cvt g ty 'r0) && !(irfit? g vt ty)) (lomk g @ t [ty t (fs + [['mov t r]] + cvt g ty t)])
       [ty r fs])
   ; binary16 rides the float file as its bits in a single's low half, riscv's boxed in ones above.
   ; its arithmetic is a float's, as clang's: a read widens, and a store, cast, argument or return
   ; rounds once. a float, double or long double rounds straight to it, the rest through a float
   (lohin g ty t fs) (lomkf g @ w [ty w (fs + (rvhf? g ? (lomk g @ k [['li k -65536] ['or t t k]]) ()) + [['movdxr w t]])])
   (lohkn g v) (lomk g @ t (lohin g 'half t [['li t (fbits16 v)]]))
   (lohtr g [vt r fs] ty)
    (: k (? (lofl? vt) (lofk g r fs @ v (gem? v ? v)) (lokfl? vt r fs) (0.0 + (<fs 2)))
       (? (a64? g && vt = 'half && lofl? ty) (lomkf g @ d [ty d (fs + [[(ty = 'float ? 'cvth2ss 'cvth2sd) d r]])])
          (vt = 'half) (lotr g (? (a64? g) (lomkf g @ d ['float d (fs + [['cvth2ss d r]])])
                                  (aa32? g) (lowfcb g [vt r fs] 'float "__aeabi_h2f")
                                  (lowfc g [vt r fs] 'float "__extendhfsf2")) ty)
          (charm? k || gem? k) (lohkn g k)
          ; a64 converts by fcvt, a single or a double straight to binary16
          (a64? g && lofl? vt) (lomkf g @ d ['half d (fs + [[(vt = 'float ? 'cvtss2h 'cvtsd2h) d r]])])
          (vt = 'f64) (lono g ['cast 'half vt])
          (aa32? g && lofl? vt) (lowfcb g [vt r fs] 'half (vt = 'float ? "__aeabi_f2h" "__aeabi_d2h"))
          (lofl? vt || elem vt '(f80 f128))
           (lowfc g [vt r fs] 'half (vt @ 'float "__truncsfhf2" 'double (dsgl? g ? "__truncsfhf2" "__truncdfhf2") 'f80 "__truncxfhf2" _ "__trunctfhf2"))
          (lotr g [vt r fs] 'float @ f (lotr g f 'half))))
   ; bfloat16 the same, its bits a single's top half: a read widens by a shift, and a narrowing
   ; rounds by the trunc*fbf2 family, a binary16 or an integer through a float, as clang
   (lobtr g [vt r fs] ty)
    (: k (? (lofl? vt) (lofk g r fs @ v (gem? v ? v)) (lokfl? vt r fs) (0.0 + (<fs 2)))
       (? (vt = 'bf16) (lomk g @ t (lomkf g @ d (lotr g ['float d (fs + [['movdrx t r] ['shl t 16] ['movdxr d t]])] ty)))
          (charm? k || gem? k) (lomk g @ t (lohin g 'bf16 t [['li t (fbitsbf k)]]))
          (vt = 'f64) (lono g ['cast 'bf16 vt])
          (lofl? vt && vt != 'half || elem vt '(f80 f128))
           (lowfc g [vt r fs] 'bf16 (vt @ 'float "__truncsfbf2" 'double (dsgl? g ? "__truncsfbf2" "__truncdfbf2") 'f80 "__truncxfbf2" _ "__trunctfbf2"))
          (lotr g [vt r fs] 'float @ f (lotr g f 'bf16))))
   ; -- the 32-bit pair: a value [ty [lo hi] fs], a local two registers, the carry in the flags --
   lokl '(r0 r1 r2 r3 r12 f0 f1)
   ; ..what a helper's call clobbers there: riscv's caller-saved file
   (lokc g) (w32s? g ? (racl g) lokl)
   ; a target's own lowering, where it lays a step its own way: wbin a wide value's operation, fcvt
   ; a float's conversion, pshk a pair's constant shift, bi its builtins ('no where it has none);
   ; soft its float ops softened before allocation, post its pass after it, perm its frame's slots
   (lohks tgt)
    (tgt @ 'x64 {'post (g \ b \ lo32op (lofuse g (cmpfuse g b)))}
           't32sp {'soft losoft}
           ('rv32 || 'xtensa || 'mips || 't16) {'soft losoft6}
           'avr {'wbin lowav 'fcvt loavf 'pshk lopav 'bi lobiav 'soft losoft6 'post (_ \ b \ avlirun b) 'perm avperm}
           _ {})
   (losoft6 g fs) (lov6 g (losoft g fs))
   (lohk g k d) (peep (lohks (peep g 'tgt 'x64)) k d)
   ; a pair's low and high word in memory at o: big-endian lays the high word first
   (plo g o) (mp? g ? (o + wsize g) o)
   (phi g o) (mp? g ? o (o + wsize g))
   ; a value as a pair -> [fs lo hi]: a word widens by its source's signedness, a pointer as
   ; unsigned but where its gcc widens it signed (ptrsx)
   (lop g v)
    (v @ ([vt [l h] fs] && pair? g vt) [fs l h]
         ; ..a literal's high half a literal too, and a truth's zero
         [vt r fs] (: n (rev fs @ (['li x k] . _) (x = r && cint? k ? k) (['set _ x] . _) (x = r ? 0) _ ())
                      (lomk g @ l (lomk g @ h [(fs + [['mov l r]] + (? (usg? vt || ptr? vt && !(tf g 'ptrsx) || charm? n && 0 <= n) [['li h 0]]
                                                                        (charm? n) [['li h -1]]
                                                                        [['mov h l] ['sar h (wbits g - 1)]])) l h]))))
   ; to or from a pair: the float file through kits, a word its low half
   (lotrp g [vt r fs] ty)
    (? (pair? g ty && pair? g vt) [ty r fs]
       (pair? g ty && lofl? vt && (aa32? g || w32s? g))
        (lotr g [vt r fs] 'double @ [_ x f2]
           (lomk g @ l (lomk g @ h
              [ty [l h] (f2 + (ap g 0 @ [a b] [['movrrq a b x] ['cuse a b]]) + [['call (usg? ty ? '__aeabi_d2ulz '__aeabi_d2lz)]]
                       + (rp g @ [a b] [['mov l a] ['mov h b]]))])))
       (pair? g ty && lofl? vt)
        (lotr g [vt r fs] 'double @ [_ x f2]
           (lomk g @ l (lomk g @ h
              [ty [l h] (f2 + [['movapd 'f0 x] ['fix '(f0) (lokc g) (cvtdll g (usg? ty))] ['mov l 'r0] ['mov h 'r1]])])))
       (pair? g ty) (lop g [vt r fs] @ [f2 l h] [ty [l h] f2])
       (lofl? ty && (sp64? g || soft? g))
        (lomkf g @ d
           [ty d (fs + (ap g 0 @ [a b] [['mov a <r] ['mov b <>r] ['cuse a b]])
                        + [['call (ty = 'float ? (usg? vt ? '__aeabi_ul2f '__aeabi_l2f) (usg? vt ? '__aeabi_ul2d '__aeabi_l2d))]
                           (ty = 'float ? ['movdxr d 'r0] (rp g @ [a b] ['movqrr d a b]))])])
       (lofl? ty)
        (lomkf g @ d
           [ty d (fs + [['mov 'r0 <r] ['mov 'r1 <>r] ['fix '(r0 r1) (lokc g) (cvtlld g (usg? vt) (ty = 'float))]
                        [(ty = 'float ? 'cvtsd2ss 'movapd) d 'f0]])])
       (ty = 'bool) (lotest g [vt r fs] @ [_ d f2] ['bool d f2])
       (lotr g [(uwty g) <r fs] ty))
   ; a low op and the high one its carry feeds. i386 keeps two addresses, its copies ahead of
   ; the flags: a zero one folds to lays an xor
   (lopcy g lo hi dl dh al ah bl bh)
    (? (w32s? g)                    ; no flags: the carry an unsigned compare, the borrow taken first
        (lomk g @ t (lomk g @ c
           (lo = 'adds ? [['add t al bl] ['cmp t al] ['set 'below c] ['add dh ah bh] ['add dh dh c] ['mov dl t]]
              [['cmp al bl] ['set 'below c] ['sub t al bl] ['sub dh ah bh] ['sub dh dh c] ['mov dl t]])))
       (v6m? g) [['mov 'r0 al] ['mov 'r1 ah] ['mov 'r2 bl] ['mov 'r3 bh] ['fix '(r0 r1 r2 r3) '(r0 r1) [[lo 'r0 'r0 'r2] [hi 'r1 'r1 'r3]]] ['mov dl 'r0] ['mov dh 'r1]]   ; a far reload's li sets flags
       (ia32? g) [['mov dh ah] ['mov dl al] [lo dl dl bl] [hi dh dh bh]]
       [[lo dl al bl] [hi dh ah bh]])
   ; a pair relation over flags -> [cc forms]. gt and le subtract the other way
   (lopcc g op u al ah bl bh fs)
    (lomk g @ t (lomk g @ k
       (? (!(w32s? g) && !u && elem op '(lt ge) && lolit fs bl = 0 && lolit fs bh = 0)
           [op [['cmp ah 0]]]                     ; a signed pair against zero: its high word's sign
          (w32s? g)                 ; the words' relations combined, then against zero, as lowrv
           (: c (lomk g) s (elem op '(lt le) ? 'lt 'gt)
              (elem op '(eq ne) ? [op [['mov t al] ['xor t t bl] ['mov k ah] ['xor k k bh] ['or t t k] ['cmp t 0]]]
                 ['ne [['cmp ah bh] ['set (scc s u) t] ['cmp ah bh] ['set 'eq k] ['cmp al bl] ['set (scc op 1) c]
                       ['and k k c] ['or t t k] ['cmp t 0]]]))
          ; avr: cp then cpc, a literal's words folded in; gt and le against a literal are ge and lt past it
          (av? g)
           (: K (lopk fs bl bh)
              (? (elem op '(eq ne lt ge)) [(scc op u) [['cmp al bl] ['cmpc ah bh]]]
                 (charm? K && (u ? (K < 4294967295) (K != 2147483647)))
                  (lomk g @ x (lomk g @ y [(scc (op = 'gt ? 'ge 'lt) u) [['li x (K + 1 & 65535)] ['li y (K + 1 >> 16 & 65535)] ['cmp al x] ['cmpc ah y]]]))
                 [(scc (op = 'gt ? 'lt 'ge) u) [['cmp bl al] ['cmpc bh ah]]]))
          (elem op '(eq ne)) [op [['mov t al] ['xor t t bl] ['mov k ah] ['xor k k bh] ['ors t t k]]]
          (elem op '(lt ge)) [(scc op u) (lopcy g 'subs 'sbcs t k al ah bl bh)]
          [(scc (op = 'gt ? 'lt 'ge) u) (lopcy g 'subs 'sbcs t k bl bh al ah)])))
   ; a pair by a literal count
   (lopshk g op rt fa al ah k)
    (: w (wbits g)
     (lomk g @ l (lomk g @ h
       [rt [l h] (fa +
          (? (k < 1) [['mov l al] ['mov h ah]]
             (2 * w - 1 < k && op != 'sar) [['li l 0] ['li h 0]]
             (k < 16 && lohk g 'pshk ()) ((lohk g 'pshk ()) g op l h al ah k)
             (op = 'shl)
              (w <= k ? ([['mov h al]] + (k = w ? () [['shl h (k - w)]]) + [['li l 0]])
                 (lomk g @ c [['mov c al] ['shr c (w - k)] ['mov h ah] ['shl h k] ['or h h c] ['mov l al] ['shl l k]]))
             (w <= k)
              ([['mov l ah]] + (k = w ? () [[op l (min (w - 1) (k - w))]]) +
               (op = 'shr ? [['li h 0]] [['mov h ah] ['sar h (w - 1)]]))
             (lomk g @ c [['mov c ah] ['shl c (w - k)] ['mov l al] ['shr l k] ['or l l c] ['mov h ah] [op h k]])))])))
   ; avr: a byte by mid and a word's shift, then the bits a turn through the carry, three or
   ; more in a loop
   (lopav g op l h al ah k)
    (: j (k & 7) turn (op = 'shl ? [['shlc l] ['rolc h]] [[(op = 'shr ? 'shrc 'sarc) h] ['rorc l]])
       ((? (k < 8) [['mov l al] ['mov h ah]]
           (op = 'shl) [['mid h ah al] ['mov l al] ['shl l 8]]
           [['mid l ah al] ['mov h ah] [op h 8]])
        + (? (j < 3) (catmap (_ \ turn) ^j)
             (lomk g @ n (nlab g ".pk" @ top ([['li n j] ['label top]] + turn + [['subs n n 1] ['br 'ne top]]))))))
   (lopsh g op a b kb)
    (: ta (vty a) kd (op = 'shl ? 'shl (usg? ta ? 'shr 'sar))
       (? !(pair? g ta) (lotr g b 'int @ b2 (lobin g op a b2 kb))
          (lop g a @ [fa al ah]
             (kb @ ([k] && 0 <= k) (lopshk g kd ta fa al ah k)
                   [_] 'bad
                   ; no shift by a register: a bit a turn through the carry, the count down to below
                   ; zero. subs, as the branch reads its flags, not n: a plain sub would look dead
                   (? (tf g 'noshv)
                    (lotr g b 'int @ [_ c fb] (lomk g @ l (lomk g @ h (lomk g @ n (nlab g ".ps" @ top (nlab g ".pt" @ tst
                       [ta [l h] (fa + fb + [['mov l al] ['mov h ah] ['mov n c] ['jmp tst] ['label top]]
                                  + (kd = 'shl ? [['shlc l] ['rolc h]] [[(kd = 'shr ? 'shrc 'sarc) h] ['rorc l]])
                                  + [['label tst] ['subs n n 1] ['br 'ns top]])]))))))
                   (lotr g b 'int @ [_ c fb] (lomk g @ l (lomk g @ h
                      [ta [l h] (fa + fb + [['mov 'r0 al] ['mov 'r1 ah] ['mov 'r2 c] ['fix '(r0 r1 r2) (lokc g) (pshiftv g kd)]
                                            ['mov l 'r0] ['mov h 'r1]])]))))))))
   ; a truth laid by a last (set cc d) and branched on: the branch takes cc itself
   (cc-not c) (c @ 'eq 'ne 'ne 'eq 'lt 'ge 'ge 'lt 'gt 'le 'le 'gt 'below 'ae 'ae 'below 'above 'be 'be 'above ())
   (lobrset fs d sense L)
    (rev fs @ ((['set c d2] . r) && d2 = d && cc-not c) (rev r + [['br (sense ? c (cc-not c)) L]])
              _ (fs + [['cmp d 0] ['br (sense ? 'ne 'eq) L]]))
   ; a pair's literal, two words' | ()
   (lopk fs bl bh) (: kl (lolit fs bl) kh (lolit fs bh) (charm? kl && charm? kh ? ((kl & 65535) | (kh & 65535) << 16)))
   ; a word's literal, where fs's last write to x is an li, or a copy of a vreg's, and no label
   ; joins between | 'no
   (lolit fs x) (: (go l x) (? !(two? l) 'no (<l @ ('label . _) 'no ['li y k] (y = x ? (charm? k ? k 'no) (go >l x)) (['mov y z] && show z 0 = 37) (go >l (y = x ? z x))
                                                 (_ . (y . _)) (y = x ? 'no (go >l x)) _ (go >l x)))
                   (go (rev fs) x))
   ; one word of a pair's & | ^, a literal word folded: and 0 and or all-ones a constant, the
   ; identities a copy
   (lopbw g w d a b k)
    (: m ((1 << wbits g) - 1) z (charm? k && k & m = 0) o (charm? k && k & m = m)
       (? (w = 'and && z) [['li d 0]]
          (w = 'or && o) [['li d -1]]
          (w = 'and && o || w != 'and && z) [['mov d a]]
          [['mov d a] [w d d b]]))
   ; widened by its source's signedness: the high half's last form says
   (lozx? fs h) (rev fs @ (['li x 0] . _) (x = h) _ ())
   (losx? g fs h) (rev fs @ (['sar x k] . _) (x = h && k = wbits g - 1) _ ())
   (lopbin g op a b kb)
    (: ta (vty a) tb (vty b) rt (rbin g ta tb) u (cmpu g ta tb)
       (? (elem op '(shl shr)) (lopsh g op a b kb)
          (ptr? ta || ptr? tb) (lobin g op (ptr? ta ? a (lotr g a (wty g))) (ptr? tb ? b (lotr g b (wty g))) kb)
          !(losc? ta && losc? tb) (lono g ['bin op ta tb])
          (lop g a @ [fa al ah] (lop g b @ [fb bl bh]
             (: fs (fa + fb)
                (? (locmp? op)
                    (lopcc g op u al ah bl bh fs @ [cc ff] (lomk g @ d ['int d (fs + ff + [['set cc d]])]))
                   (lomk g @ l (lomk g @ h
                      (op @ '+ (? (tf g 'subk && charm? (lopk fs bl bh))
                                  ; a literal added is its negation subtracted, subi and sbci its words
                                  (: n (0 - lopk fs bl bh & 4294967295)
                                     (lomk g @ x (lomk g @ y [rt [l h] (fs + [['li x (n & 65535)] ['li y (n >> 16)]] + lopcy g 'subs 'sbc l h al ah x y)])))
                                  [rt [l h] (fs + lopcy g 'adds 'adc l h al ah bl bh)])
                            '- (? (tf g 'subk && lopk fs al ah = 0)
                                   ; a pair negated in place, its complement plus one
                                   [rt [l h] (fs + [['mov l bl] ['mov h bh] ['not l] ['not h] ['adds l l 1] ['adc h h 0]])]
                                   [rt [l h] (fs + lopcy g 'subs 'sbc l h al ah bl bh)])
                            '* (? (av? g && (lozx? fa ah || losx? g fa ah) && (lozx? fb bh || losx? g fb bh))
                                   ; two widened words: libgcc's widening multiply, r19:r18 by r27:r26
                                   (: za (lozx? fa ah) zb (lozx? fb bh)
                                      [rt [l h] (fs + [['mov 'r3 (za || !zb ? al bl)] ['mov 'r7 (za || !zb ? bl al)] '(cuse r3 r7)
                                                       ['call (? (za && zb) '__umulhisi3 (za || zb) '__usmulhisi3 '__mulhisi3)]]
                                                   + (rp g @ [a b] [['mov l a] ['mov h b]]))])
                                  (av? g)   ; libgcc's __mulsi3 over r25:r22 and r21:r18
                                   [rt [l h] (fs + (ap g 0 @ [a b] (ap g 2 @ [c e] [['mov a al] ['mov b ah] ['mov c bl] ['mov e bh] ['cuse a b c e]]))
                                                 + [['call '__mulsi3]] + (rp g @ [a b] [['mov l a] ['mov h b]]))]
                                  (rv32? g || mp? g)
                                   (lomk g @ t (lomk g @ k
                                      [rt [l h] (fs + [['imul t al bh] ['imul k ah bl] ['umulh h al bl] ['imul l al bl] ['add h h t] ['add h h k]])]))
                                  ; xtensa's muluh is the esp32's, past qemu's cores: the helper
                                  (v6m? g || xt? g)
                                   [rt [l h] (fs + [['mov 'r0 al] ['mov 'r1 ah] ['mov 'r2 bl] ['mov 'r3 bh] '(cuse r0 r1 r2 r3) '(call __aeabi_lmul) ['mov l 'r0] ['mov h 'r1]])]
                                  (ia32? g)
                                   ; the cross terms by imul, lo*lo by mul, the sum into hi
                                   [rt [l h] (fs + [['mov 'r2 al] ['mov 'r3 ah] ['mov 'r0 bl] ['mov 'r1 bh]
                                                    ['fix '(r0 r1 r2 r3) lokl ['(imul r3 r3 r0) '(imul r1 r1 r2) '(add r3 r3 r1)
                                                                               ['raw (m16b g + [247 226])] '(add r1 r2 r3)]]
                                                    ['mov l 'r0] ['mov h 'r1]])]
                                  (lozx? fa ah && lozx? fb bh) [rt [l h] (fs + [['umull l h al bl]])]
                                  (losx? g fa ah && losx? g fb bh) [rt [l h] (fs + [['smull l h al bl]])]
                                  (lomk g @ t (lomk g @ k
                                     [rt [l h] (fs + [['imul t al bh] ['imul k ah bl] ['umull l h al bl] ['add h h t] ['add h h k]])])))
                            ('& || '| || '^)
                             (irop op @ w [rt [l h] (fs + lopbw g w l al bl (lolit fs bl) + lopbw g w h ah bh (lolit fs bh))])
                            ('/ || '%)
                             (ia32? g
                              ? [rt [l h] (fs + [['sub 'sp 'sp 16] ['st 'sp 0 al] ['st 'sp 4 ah] ['st 'sp 8 bl] ['st 'sp 12 bh]
                                                 ['call (op = '/ ? (usg? rt ? '__udivdi3 '__divdi3) (usg? rt ? '__umoddi3 '__moddi3))]
                                                 ['add 'sp 'sp 16] ['mov l 'r0] ['mov h 'r2]])]
                              [rt [l h] (fs + (ap g 0 @ [a b] (ap g 2 @ [c e] [['mov a al] ['mov b ah] ['mov c bl] ['mov e bh] ['cuse a b c e]]))
                                              ; a divmod helper answers the quotient in the second pair, the remainder in the first
                                              + [['call (: m (loqi' g rt) u (usg? rt ? "u" "")
                                                           (intern (? (tf g 'wdivmod) "__\(u)divmod\(m)4" (op = '/) "__\(u)div\(m)3" "__\(u)mod\(m)3")))]]
                                              + ((tf g 'wdivmod && op = '/ ? (ap g 2) (rp g)) @ [a b] [['mov l a] ['mov h b]]))])
                            (lono g ['bin op]))))))))))
   ; -- the wide value: [ty parts fs], low part first, two registers or t32's four; a local in memory.
   ; the kit's ops work rax:rdx or r0-r3, each in a fix over the registers it reads and writes --
   ; holo lays the kit on x64, a64 and t32's four-word face; rv64 and wasm compose words
   (lo128? g) (tf g 'kit)
   ; ..and where a wide value is passed and returned
   (lowlane? g) (tf g 'wlane)
   (lokr g) (tf g 'wkit)
   avbr '(r11 r10 r9 r8)                         ; avr: a helper's second eight-byte argument
   (lowabi g) (tf g 'wabi)
   (lowd g) (tf g 'wpart)
   (lomkw g) (map (_ \ lomk g) (lokr g))
   (lowin g ws) (map (k \ [(lokr g k) (ws k)]) ^#ws)
   (lowmv ds rs) (map (k \ ['mov (ds k) (rs k)]) ^#ds)
   ; a value as its parts -> [fs parts] | 'bad: a word or a 32-bit pair widens by its source's signedness
   (lopair g v)
    (v @ ([vt ws fs] && wval? g vt) [fs ws]
         ([vt [l h] fs] && pair? g vt)
          (lomk g @ s [(fs + (usg? vt ? [['li s 0]] [['mov s h] ['sar s (8 * wsize g - 1)]])) [l h s s]])
         ([vt _ _] && pair? g 'long && losc? vt) (lopair g (lotr g v (usg? vt || ptr? vt ? 'ulong 'long)))
         ([vt _ _] && losc? vt)
          (: u (usg? vt || ptr? vt)
             (lotr g v (u ? 'ulong 'long) @ [_ l fs]
                (lomk g @ h [(fs + (u ? [['li h 0]] [['mov h l] ['sar h (8 * wsize g - 1)]])) (t32w? g ? [l h h h] [l h])])))
         _ 'bad)
   ; ins [register vreg].. moved in, the kit's forms, the parts out of the kit's registers
   (lokit g ty pre ins uses defs body)
    (!(lo128? g) ? (lono g ['kit <body])
       (lomkw g @ ds
          [ty ds (pre + map (p \ ['mov <p <>p]) ins + [['fix uses defs body]] + lowmv ds (lokr g))]))
   ; to or from the wide value: a word widens, read as a word it is its low part, its truth any part
   (lowtr g v ty)
    (? (t32w? g && (lofl? (vty v) || lofl? ty)) (lono g ['cast (vty v) ty])
       (lofl? (vty v) && wval? g ty) (lowfc g v ty "__fix\(usg? ty ? "uns" "")\(loqf g (vty v))\(loqi' g ty)")
       (lofl? ty && wval? g (vty v)) (lowfc g v ty "__float\(usg? (vty v) ? "un" "")\(loqi' g (vty v))\(loqf g ty)")
       (wval? g ty) (lopair g v @ 'bad (lono g ['cast (vty v) ty]) [fs ws] [ty ws fs])
       (v @ ([vt ws fs] && wval? g vt && pair? g ty) [ty [(ws 0) (ws 1)] fs]
            ([vt ws fs] && wval? g vt && losc? ty) (ty = 'bool ? (lotest g v @ [_ d f2] ['bool d f2]) (lotr g [(lowd g = tmlong (gtm g) ? 'ulong 'uint) <ws fs] ty))
            _ (lono g ['cast (vty v) ty])))
   ; a conversion or divide past the kit: the runtime's call, the name gcc's objects call too
   (lofs ty) (ty = 'float ? "sf" "df")
   (lowfc g v ty fn) (locall1 g () ty [(vty v)] () () [['lov v]] [['call (intern fn)]] ())
   ; ..under the base AAPCS, arm's __aeabi_ helpers: a float's bits in the core registers on a hard-float target too
   (lowfcb g v ty fn) (locall1 g () ty [(vty v)] 1 () [['lov v]] [['call (intern fn)]] ())
   (lowti g rt pre as bs fn)
    (locall1 g () rt [rt rt] () () [['lov [rt as ()]] ['lov [rt bs ()]]] [['call fn]] () @ [t d f] [t d (pre + f)] _ 'bad)
   ; -- binary128, and avr's binary64: every operation calls the runtime's helper under libgcc's
   ; name; a compare answers the helper's int against zero, as clang folds it --
   (loqk g) (gldk g @ 'f80 'f128 k k)
   (loqs g) (loqk g = 'f64 ? "df" "tf")
   (loqcc g op) (intern "__\(op @ 'eq "eq" 'ne "ne" 'lt "lt" 'le "le" 'gt "gt" "ge")\(loqs g)2")
   (loqbin g op a b)
    (: k (loqk g)
       (lotr g a k @ 'bad 'bad
          [_ as fa] (lotr g b k @ 'bad 'bad
             [_ bs fb]
              (? (lowide? g k && av? g)
                  ; a value of four parts: the operands over libgcc's two eight-byte argument blocks, a
                  ; compare's answer its truth in r24, as avr-gcc's double comparison is built (bool, not tristate)
                  (? (locmp? op) (lomk g @ t (lomk g @ d
                                    (pin g 'fesc 1, ['int d (fa + fb + lowmv (lokr g) as + lowmv avbr bs
                                                             + [('(cuse) + lokr g + avbr) ['call (loqcc g op)] ['mov t 'r0] ['sx1 t] ['cmp t 0] ['set 'ne d]])])))
                     (elem op '(+ - * /)) (lowavc g k (fa + fb) as bs (intern "__\(op @ '+ "add" '- "sub" '* "mul" "div")df3"))
                     (lono g ['bin op k k]))
                 (locmp? op)
                  (locall1 g () 'int '(f128 f128) () () [['lov ['f128 as ()]] ['lov ['f128 bs ()]]] [['call (loqcc g op)]] () @
                     [_ d f] (lomk g @ c ['int c (fa + fb + f + [['cmp d 0] ['set (scc op ()) c]])])
                     _ 'bad)
                 (elem op '(+ - * /)) (lowti g 'f128 (fa + fb) as bs (op @ '+ '__addtf3 '- '__subtf3 '* '__multf3 '__divtf3))
                 (lono g ['bin op 'f128 'f128])))))
   ; to or from binary128: a narrow integer by way of an int, a bool its truth. avr's binary64
   ; takes a long (si) or a long long (di), its float and double both single
   (loqi ty) (? (elem ty '(i128 u128)) "ti" (elem ty '(long ulong llong ullong)) "di" "si")
   (loqi' g ty) (tsz g ty @ 16 "ti" 8 "di" _ "si")
   (loqw g ty) (elem ty '(int uint long ulong llong ullong i128 u128) && 4 <= tsz g ty)
   (loqf g ty) (tsz g ty = 4 ? "sf" "df")
   (loqtr g v ty)
    (: vt (vty v) k (loqk g) s (loqs g)
       (? (ty = k)
           (? (lofl? vt) (lowfc g v ty "__extend\(loqf g vt)\(s)2")
              (loqw g vt) (lowfc g v ty "__float\(usg? vt ? "un" "")\(loqi' g vt)\(s)")
              (losc? vt) (lotr g v (? (ptr? vt) 'ulong (sity g = 'int) 'int (usg? vt ? 'ulong 'long)) @ 'bad 'bad v2 (loqtr g v2 ty))
              (lono g ['cast vt ty]))
          (lofl? ty) (lowfc g v ty "__trunc\(s)\(loqf g ty)2")
          (ty = 'bool) (lotest g v @ [_ d f] ['bool d f] _ 'bad)
          (loqw g ty) (lowfc g v ty "__fix\(usg? ty ? "uns" "")\(s)\(loqi' g ty)")
          (losc? ty && !(ptr? ty)) (: w (sity g) (lowfc g v w "__fix\(s)si" @ 'bad 'bad v2 (lotr g v2 ty)))
          (lono g ['cast vt ty])))
   ; -- x87's extended, x64's long double: its words [significand, sign and exponent], each
   ; operation one raw block that stores them below sp, works on the x87 and loads the answer
   ; back (x64 never stores below sp, so the block is its own). float and double stay sse --
   (x8a op r d) (op + [((d = 0 ? 0 64) | r << 3 | 4) 36] + (d = 0 ? () [d]))   ; op r, [rsp+d]
   x8dn [72 141 100 36 224]                         ; lea rsp, [rsp-32]
   x8up [72 141 100 36 32]
   (x8st r d) (x8a [72 137] r d)                    ; mov [rsp+d], r
   (x8ld r d) (x8a [72 139] r d)
   (x8fld d) (x8a [219] 5 d)                        ; fldt
   (x8fst d) (x8a [219] 7 d)                        ; fstpt
   x8out [219 60 36 72 139 4 36 72 139 84 36 8]     ; the top, popped, to rax:rdx: fstpt [rsp]; mov rax/rdx
   ; a call's answer off st(0), and a return's onto it
   x8pop [['fix () '(r0 r2) [['raw ([72 141 100 36 240] + x8out + [72 141 100 36 16])]]]]
   x8push [['fix '(r0 r2) () [['raw [72 141 100 36 240 72 137 4 36 72 137 84 36 8 219 44 36 72 141 100 36 16]]]]]   ; mov [rsp] rax/rdx; fldt [rsp]
   (x8blk g ins outs bs ty)                         ; ins [register value].., the answer from outs
    (: ds (map (o \ o = 'f0 ? (lomkf g) (lomk g)) outs) (mv d s) [(d = 'f0 || s = 'f0 ? 'movapd 'mov) d s]
       [ty (#ds = 1 ? <ds ds) (map (p \ mv <p <>p) ins + [['fix (map cap ins) outs [['raw (x8dn + bs + x8up)]]]]
                              + map (k \ mv (ds k) (outs k)) ^#ds)])
   (x8w g v) (lotr g v 'f80 @ 'bad 'bad [_ ws fs] [ws fs])
   ; + - * / with a in st(1), b on top; a compare answers the flags of fucomip, unordered false
   ; but for !=. the c* forms read st(1) - st(0) and st(1) / st(0)
   (x8bin g op a b)
    (x8w g a @ 'bad 'bad [as fa]
       (x8w g b @ 'bad 'bad [bs fb]
          (: ins [['r0 <as] ['r2 <>as] ['r1 <bs] ['r5 <>bs]]                 ; rax rdx rcx rsi
             two (x8st 0 0 + x8st 2 8 + x8st 1 16 + x8st 6 24)
             (? (locmp? op)
                 (: sw (elem op '(lt le)) b2 (two + x8fld (sw ? 0 16) + x8fld (sw ? 16 0) + [223 233 221 216])   ; fucomip; fstp st0
                    (x8blk g ins '(r0) (b2 + x8cc op) 'int @ [t d f] [t d (fa + fb + f)]))
                (elem op '(+ - * /))
                 (x8blk g ins '(r0 r2) (two + x8fld 0 + x8fld 16 + [222 (op @ '+ 193 '* 201 '- 233 249)] + x8out) 'f80 @
                    [t d f] [t d (fa + fb + f)])
                (lono g ['bin op 'f80 'f80])))))
   ; fucomip's flags to eax, 0 or 1: eq and ne fold the parity in through ah, unordered false but for ne
   (x8cc op) ((op @ 'eq [15 148 192 15 155 196 32 224] 'ne [15 149 192 15 154 196 8 224] ('lt || 'gt) [15 151 192] [15 147 192]) + [15 182 192])
   ; to or from x87's: a float or double through xmm0, an integer through a 64-bit one, a bool its truth
   (x8tr g v ty)
    (: vt (vty v) sf (vt = 'float || ty = 'float)
       (? (ty = 'f80)
           (? (lofl? vt) (v @ [_ r fs]
                            (x8blk g [['f0 r]] '(r0 r2) (x8a (sf ? [243 15 17] [242 15 17]) 0 0 + x8a (sf ? [217] [221]) 0 0 + x8out) 'f80 @
                               [t d f] [t d (fs + f)]))
              (elem vt '(i128 u128)) (lowfc g v ty (vt = 'u128 ? "__floatuntixf" "__floattixf"))   ; xf.c's
              (losc? vt) (: u (usg? vt || ptr? vt)
                            (lotr g v (u ? 'ulong 'long) @ 'bad 'bad [_ r fs]
                               (x8blk g [['r0 r]] '(r0 r2)
                                  (x8st 0 0 + x8a [223] 5 0                                 ; fild qword
                                   + (u ? [72 133 192 121 12 199 68 36 8 0 0 128 95 216 68 36 8] ())   ; past 2^63: + 2^64
                                   + x8out) 'f80 @ [t d f] [t d (fs + f)])))
              (lono g ['cast vt ty]))
          (x8w g v @ 'bad 'bad [ws fs]
             (: ins [['r0 <ws] ['r2 <>ws]] in (x8st 0 0 + x8st 2 8 + x8fld 0)
                (? (lofl? ty)
                    (x8blk g ins '(f0) (in + x8a (sf ? [217] [221]) 3 0 + x8a (sf ? [243 15 16] [242 15 16]) 0 0) ty @
                       [t d f] [t d (fs + f)])
                   (ty = 'bool) (lotest g v @ [_ d f] ['bool d f] _ 'bad)
                   (elem ty '(i128 u128)) (lowfc g v ty (ty = 'u128 ? "__fixunsxfti" "__fixxfti"))
                   (elem ty '(ulong ullong))                  ; past 2^63 less 2^63 first, its top bit set after
                    (x8blk g ins '(r0) (in + [199 68 36 16 0 0 0 95 217 68 36 16 223 233 118 9]
                                         + [221 12 36 72 139 4 36 235 16]
                                         + [216 100 36 16 221 12 36 72 139 4 36 72 15 186 248 63]) ty @ [t d f] [t d (fs + f)])
                   (losc? ty && !(ptr? ty))
                    (x8blk g ins '(r0) (in + x8a [221] 1 0 + x8ld 0 0) 'long @ [t d f] (lotr g [t d (fs + f)] ty))   ; fisttp qword
                   (lono g ['cast vt ty]))))))
   ; -- i386's x87: a long double lives in memory, its value a fresh 12-byte temp's address. each
   ; operation is one block reading its operands by eax and edx, writing a temp by ecx. a block is
   ; [kind bytes] instructions, kind the prefixes a 16-bit segment wants: g a 32-bit register
   ; with memory, r one without, m memory alone (x87, sse), n neither --
   (x9? g ty) (ia32? g && ty = 'f80)
   (x9s g l) (catmap ([k b] \ (m16? g ? (k @ 'g [102 103] 'r [102] 'm [103] ()) ()) + b) l)
   (x9tmp g k) (ntmp g 'f80 @ o (lomk g @ t (loesc g 'r4, k t [['lea t 'r4 o]])))
   (x9blk g ins outs l)
    (map (p \ [(<p = 'f0 || <>p = 'f0 ? 'movapd 'mov) <p <>p]) ins + [['fix (map cap ins) outs [['raw (x9s g l)]]]])
   (x9v g v k) (lotr g v 'f80 @ 'bad 'bad [_ a fs] (k a fs))
   (x9cp g a d) (locopya g a d 0 12 4)
   (x9to g fs ins l) (x9tmp g (d \ fd \ ['f80 d (fs + fd + x9blk g (ins + [['r1 d]]) () (l + [['m [219 57]]]))]))   ; fstpt [ecx]
   ; esp moved by n around a block
   (x9sp n l) ([['r [131 236 n]]] + l + [['r [131 196 n]]])
   (x9bin g op a b)
    (x9v g a (pa \ fa \ x9v g b (pb \ fb \
       (? (locmp? op)
           (: ld (elem op '(lt le) ? [['m [219 40]] ['m [219 42]]] [['m [219 42]] ['m [219 40]]])   ; fldt [eax] [edx]: b on top for lt le
              cc (op @ 'eq [['n [15 148 192]] ['n [15 155 196]] ['n [32 224]]] 'ne [['n [15 149 192]] ['n [15 154 196]] ['n [8 224]]]
                       ('lt || 'gt) [['n [15 151 192]]] [['n [15 147 192]]])
              (lomk g @ d ['int d (fa + fb + x9blk g [['r0 pa] ['r2 pb]] '(r0) (ld + [['n [223 233 221 216]]] + cc + [['r [15 182 192]]]) + [['mov d 'r0]])]))
          (elem op '(+ - * /))
           (x9to g (fa + fb) [['r0 pa] ['r2 pb]] [['m [219 40]] ['m [219 42]] ['n [222 (op @ '+ 193 '* 201 '- 233 249)]]])
          (lono g ['bin op 'f80 'f80])))))
   ; to x87's from xmm0 or a 32 or 64-bit integer, through the stack; from it by fisttp, its
   ; unsigned long long past 2^63 less 2^63 first, the top bit set after
   (x9tr g v ty)
    (: vt (vty v) sf (vt = 'float || ty = 'float)
       st01 [['g [137 4 36]] ['g [137 84 36 4]]]                    ; mov [esp] eax, [esp+4] edx
       (k8 x) [['g ([199 68 36 8] + les 4 x)]]                       ; mov dword [esp+8], x
       ld01 [['g [139 4 36]] ['g [139 84 36 4]]]                     ; eax, edx from [esp]
       fx64 [['m [221 12 36]]]                                       ; fisttp qword [esp]
       (? (ty = 'f80)
           (v @ [_ r fs]
              (? (lofl? vt) (x9to g fs [['f0 r]] (x9sp 8 [['m ((sf ? [243 15 17] [242 15 17]) + [4 36])] ['m [(sf ? 217 221) 4 36]]]))
                 (pair? g vt)
                  (x9to g fs [['r0 <r] ['r2 <>r]]
                     (x9sp 12 (st01 + k8 1602224128 + [['m [223 44 36]]]                       ; fild qword; 2^64 at [esp+8]
                               + (usg? vt ? [['r [133 210]] ['n [121 (#(x9s g [['m [216 68 36 8]]]))]] ['m [216 68 36 8]]] ()))))
                 (losc? vt)
                  (: u (usg? vt || ptr? vt)
                     (lotr g v (u ? 'uint 'int) @ 'bad 'bad
                        [_ r2 f2] (x9to g f2 [['r0 r2]] (u ? (x9sp 8 ([<st01] + [['g [199 68 36 4 0 0 0 0]] ['m [223 44 36]]]))
                                                             (x9sp 4 ([<st01] + [['m [219 4 36]]]))))))
                 (lono g ['cast vt ty])))
          (x9v g v (a \ fs \
             (: (blk outs l t2) (lomk g @ d (lomk g @ e
                   (: f (fs + x9blk g [['r0 a]] outs (x9sp 12 ([['m [219 40]]] + l)))
                      (? (lofl? t2) (lomkf g @ x [t2 x (f + [['movapd x 'f0]])])
                         (pair? g t2) [t2 [d e] (f + [['mov d 'r0] ['mov e 'r2]])]
                         [t2 d (f + [['mov d 'r0]])]))))
                big (k8 1593835520 + [['m [217 68 36 8]] ['n [223 241]]])   ; 2^63 against it, popped
                hi ([['m [216 100 36 8]]] + fx64 + ld01 + [['r [129 242 0 0 0 128]]])
                lo (fx64 + ld01)
                (? (lofl? ty) (blk '(f0) [['m [(sf ? 217 221) 28 36]] ['m ((sf ? [243 15 16] [242 15 16]) + [4 36])]] ty)
                   (ty = 'bool) (lotest g ['f80 a fs] @ [_ d f] ['bool d f] _ 'bad)
                   (pair? g ty)
                    (blk '(r0 r2) (usg? ty ? (big + [['n [119 (#(x9s g hi) + 2)]]] + hi + [['n [235 #(x9s g lo)]]] + lo) lo) ty)
                   (losc? ty && (usg? ty || ptr? ty))
                    (blk '(r0) (fx64 + [<ld01]) 'uint @ 'bad 'bad w (lotr g w ty))   ; its low word
                   (losc? ty) (blk '(r0) [['m [219 12 36]] ['g [139 4 36]]] 'int @ 'bad 'bad w (lotr g w ty))   ; fisttp dword
                   (lono g ['cast vt ty])))))))
   ; -- rv64 and wasm's wide value: no kit and no flags, words and an unsigned compare's carry --
   (low3 o d a b) [['mov d a] [o d d b]]
   (lowrv g op rt u pre [al ah] [bl bh])
    (: l (lomk g) h (lomk g) c (lomk g) (cy x y) [['cmp x y] ['set (scc 'lt 1) c]]
       (op @ '+ [rt [l h] (pre + low3 'add l al bl + cy l bl + low3 'add h ah bh + [['add h h c]])]
             '- [rt [l h] (pre + cy al bl + low3 'sub l al bl + low3 'sub h ah bh + [['sub h h c]])]
             '* (lowmul g rt pre al ah bl bh)
             ('eq || 'ne) ['long c (pre + low3 'xor l al bl + low3 'xor h ah bh + [['or l l h] ['cmp l 0] ['set (scc op 1) c]])]
             (: s (elem op '(lt le) ? 'lt 'gt) x (lomk g)
                ['long x (pre + [['cmp ah bh] ['set (scc s u) l] ['cmp ah bh] ['set (scc 'eq 1) h]
                                 ['cmp al bl] ['set (scc op 1) c] ['and h h c] ['mov x l] ['or x x h]])])))
   ; the low words' high half by 32-bit pieces, then the cross terms
   (lowmul g rt pre al ah bl bh)
    (: k (lomk g) a0 (lomk g) a1 (lomk g) b0 (lomk g) b1 (lomk g) t (lomk g) w1 (lomk g) w2 (lomk g)
       u (lomk g) v (lomk g) h (lomk g) l (lomk g) x (lomk g)
       (hi d s) [['mov d s] ['shr d 32]]
       [rt [l h] (pre + [['li k 4294967295]] + low3 'and a0 al k + hi a1 al + low3 'and b0 bl k + hi b1 bl
                  + low3 'imul t a0 b0 + low3 'imul w1 a1 b0 + hi u t + [['add w1 w1 u]]
                  + low3 'imul w2 a0 b1 + low3 'and v w1 k + [['add w2 w2 v]]
                  + low3 'imul h a1 b1 + hi u w1 + [['add h h u]] + hi v w2 + [['add h h v]]
                  + low3 'imul x al bh + [['add h h x]] + low3 'imul x ah bl + [['add h h x]]
                  + low3 'imul l al bl)])
   ; a shift by a constant, 0 < k < 128; by a register, the hardware taking its count mod 64
   (lowks g ty pre [al ah] o k)
    (: l (lomk g) h (lomk g) t (lomk g) (sh d x p n) [['mov d x] [p d n]]
       [ty [l h] (pre + (? (o = 'shl)
                           (k < 64 ? (sh l al 'shl k + sh h ah 'shl k + sh t al 'shr (64 - k) + [['or h h t]])
                                     ([['li l 0]] + sh h al 'shl (k - 64)))
                           (k < 64 ? (sh h ah o k + sh l al 'shr k + sh t ah 'shl (64 - k) + [['or l l t]])
                                     (sh l ah o (k - 64) + (o = 'shr ? [['li h 0]] (sh h ah 'sar 63))))))])
   (lowvs g ty pre [al ah] o c)
    (: l (lomk g) h (lomk g) t (lomk g) k (lomk g) m (lomk g) n (lomk g) x (lomk g) y (lomk g) z (lomk g) f (lomk g) p (lomk g)
       (vs d s q w) [['mov d s] ['mov 'r1 w] [q d 'r1]]
       ; m all ones from 64 up, n its opposite, t 63 less the count
       ms [['mov t c] ['shr t 6] ['li k 1] ['and t t k] ['li m 0] ['sub m m t] ['mov n m] ['not n] ['mov t c] ['li k 63] ['xor t t k]]
       [ty [l h] (pre + ms +
          (? (o = 'shl)
             (vs x al 'shlv c + vs y ah 'shlv c + [['mov z al] ['shr z 1]] + vs z z 'shrv t + [['or y y z]]
              + low3 'and l x n + low3 'and h y n + low3 'and p x m + [['or h h p]])
             (vs x ah (o = 'shr ? 'shrv 'sarv) c + vs y al 'shrv c + [['mov z ah] ['shl z 1]] + vs z z 'shlv t + [['or y y z]]
              + (o = 'shr ? [['li f 0]] [['mov f ah] ['sar f 63]])
              + low3 'and l y n + low3 'and p x m + [['or l l p]] + low3 'and h x n + low3 'and p f m + [['or h h p]])))])
   ; a divisor whose high half is zero: an unsigned word, a literal no less than 0, or a value widened so
   (lohz? v) (v @ ([vt _ fs] && !(d128? vt)) (usg? vt || ptr? vt || (fs @ [['li _ k]] (0 <= k) _ ()))
                  ([vt ws fs] && d128? vt) (all (x \ elem ['li x 0] fs) (#ws = 4 ? [(ws 2) (ws 3)] [(ws 1)]))
                  _ ())
   ; t32: the left in a 16-byte cell at sp, the right on r0-r3
   (lowcell g as bs) ([['sub 'sp 'sp 16]] + map (k \ ['st 'sp (4 * k) (as k)]) ^4 + lowmv (lokr g) bs)
   (lowfx g rt pre as bs body)
    (lomkw g @ ds [rt ds (pre + lowcell g as bs + [['fix (lokr g) (lokr g) body] '(add sp sp 16)] + lowmv ds (lokr g))])
   ; ..or rt.c's call, its answer back in the cell
   (lowrt g rt pre as bs fn)
    (lomkw g @ ds [rt ds (pre + lowcell g as bs + [('(cuse) + lokr g) ['call fn]]
                          + map (k \ ['ld (ds k) 'sp (4 * k)]) ^4 + ['(add sp sp 16)])])
   ; a shift by a register: rcx on x64, r12 on t32, its first part if it has parts
   (lovsh g ty pre ws c v9)
    (t32w? g ? (lokit g ty pre (lowin g ws + [['r5 c]]) '(r0 r1 r2 r3 r5) (lokr g) [['mov 'r12 'r5] [v9]])
       (lokit g ty pre (lowin g ws + [['r1 c]]) '(r0 r1 r2) (lokr g) [[v9]]))
   (lowbin g op a b kb)
    (: ta (vty a) tb (vty b) rt (wbin ta tb) u (rt = 'u128)
       (? (lofl? ta || lofl? tb) (lono g ['bin op ta tb])
          (elem op '(shl shr))
           (lopair g a @ 'bad 'bad
              [fa ws] (: o9 (? (op = 'shl) 'shl (usg? ta) 'shr 'sar)
                          k9 (? (op = 'shl) 'shl128 (usg? ta) 'shr128 'sar128)
                          v9 (? (op = 'shl) 'shl128v (usg? ta) 'shr128v 'sar128v)
                          (? !(wval? g ta) (lono g ['bin op ta tb])
                             (two? kb) (? (<kb < 0 || 127 < <kb) (lono g ['shift <kb])
                                          (<kb = 0) [ta ws fa]
                                          (rv64? g) (lowks g ta fa ws o9 <kb)
                                          (lokit g ta fa (lowin g ws) (lokr g) (lokr g) [[k9 <kb]]))
                             (b @ ([_ (c . _) fb] && (wval? g tb || pair? g tb)) (rv64? g ? (lowvs g ta (fa + fb) ws o9 c) (lovsh g ta (fa + fb) ws c v9))
                                  ([_ c fb] && losc? tb) (rv64? g ? (lowvs g ta (fa + fb) ws o9 c) (lovsh g ta (fa + fb) ws c v9))
                                  _ (lono g ['bin op ta tb])))))
          (lopair g a @ 'bad 'bad
             [fa as] (lopair g b @ 'bad 'bad
                [fb bs]
                 (: pre (fa + fb) lr [['r6 <as] ['r5 <>as] ['r0 <bs] ['r2 <>bs]] t4 (t32w? g)
                    (? (rv64? g && !(elem op '(& | ^ / %))) (lowrv g op rt u pre as bs)
                    (op @ '+ (t4 ? (lowfx g rt pre as bs '((a128 sp)))
                                (lokit g rt pre lr '(r0 r2 r5 r6) '(r0 r2) '((a128r r6 r5))))
                          ; s128r answers (r6:r5) - (rax:rdx), its operand pair spent
                          '- (t4 ? (lowfx g rt pre as bs '((s128 sp)))
                                (lokit g rt pre lr '(r0 r2 r5 r6) '(r0 r2 r5 r6) '((s128r r6 r5))))
                          '* (? t4 (lowrt g rt pre as bs '__moon_m128)
                                (lohz? a && lohz? b) (lokit g rt pre [['r0 <bs] ['r5 <as]] '(r0 r5) '(r0 r2) '((mw128r r5)))
                                (lokit g rt pre lr '(r0 r2 r5 r6) '(r0 r1 r2) '((m128r r6 r5))))
                          ('& || '| || '^)
                           (lomkw g @ ds
                              [rt ds (pre + catmap (k \ [['mov (ds k) (as k)] [(irop op) (ds k) (ds k) (bs k)]]) ^#ds)])
                          ; 0/1 of (r6:r5) cond (rax:rdx)
                          ('eq || 'ne || 'lt || 'le || 'gt || 'ge)
                           (? !(lo128? g) (lono g ['kit 'c128r])
                              t4 (lomk g @ d ['long d (pre + lowcell g as bs
                                                       + [['fix (lokr g) (lokr g) [['c128 (scc op u) 'sp]]] '(add sp sp 16) ['mov d 'r0]])])
                              (lomk g @ d ['long d (pre + map (p \ ['mov <p <>p]) lr +
                                                    [['fix '(r0 r2 r5 r6) '(r0 r1 r2) [['c128r (scc op u) 'r6 'r5]]] ['mov d 'r0]])]))
                          ; u128 by a divisor whose high half is zero: the dividend in a cell at sp
                          ('/ || '%)
                           (? (t4 && !(u && lohz? b))
                               (lowrt g rt pre as bs (op @ '/ (u ? '__moon_ud128 '__moon_sd128) (u ? '__moon_um128 '__moon_sm128)))
                              (rv64? g || !(u && lohz? b))
                               (lowti g rt pre as bs (op @ '/ (u ? '__udivti3 '__divti3) (u ? '__umodti3 '__modti3)))
                              t4 (lowrt g rt pre as bs (op @ '/ '__moon_dv128 '__moon_rm128))
                              (lokit g rt pre [['r6 <as] ['r5 <>as] ['r0 <bs]] '(r0 r5 r6) '(r0 r1 r2)
                                 [['sub 'sp 'sp 16] ['st 'sp 0 'r6] ['st 'sp 8 'r5] [(op @ '/ 'dv128 'rm128) 'sp] ['add 'sp 'sp 16]]))
                          (lono g ['bin op ta tb]))))))))
   ; -- avr's long long: four words, low first. add, subtract and compare chain the carry; multiply,
   ; divide and shift call libgcc's names as avr-gcc lays them: the left in r25..r18, the right in
   ; r17..r10, a shift's count in r16, the answer in r25..r18. those are callee-saved, so a call
   ; bars the function's sibcalls: the epilogue would restore them before the jump --
   (lowavc g rt pre as bs fn)
    (lomkw g @ ds
       (pin g 'fesc 1, [rt ds (pre + lowmv (lokr g) as + lowmv avbr bs + [('(cuse) + lokr g + avbr) ['call fn]] + lowmv ds (lokr g))]))
   ; a long long by a literal count: whole words moved, the rest a bit a turn through the carry
   (lowavsh g op ta as fa k)
    (: m (k // 16) b (k % 16)
       (lomkw g @ ds (lomk g @ s
          [ta ds (fa + (op = 'sar ? [['mov s (as 3)] ['sar s 15]] ())
                  + catmap (i \ (: j (op = 'shl ? (i - m) (i + m))
                                  [(0 <= j < 4 ? ['mov (ds i) (as j)] (op = 'sar ? ['mov (ds i) s] ['li (ds i) 0]))])) ^4
                  + catmap (_ \ (op = 'shl ? [['shlc (ds 0)] ['rolc (ds 1)] ['rolc (ds 2)] ['rolc (ds 3)]]
                                   [[(op = 'shr ? 'shrc 'sarc) (ds 3)] ['rorc (ds 2)] ['rorc (ds 1)] ['rorc (ds 0)]])) ^b)])))
   (lowav g op a b kb)
    (: ta (vty a) tb (vty b)
       (? (ptr? ta || ptr? tb) (lobin g op (ptr? ta ? a (lotr g a (wty g))) (ptr? tb ? b (lotr g b (wty g))) kb)
          (elem op '(shl shr))
           ; a literal count rides kb, b then holding no value
           (lotr g a (wval? g ta ? ta 'llong) @ 'bad 'bad
              [_ as fa] (? (two? kb && <kb = 0) [ta as fa]
                           (two? kb && !(0 < <kb < 64)) (lono g ['shift <kb])
                           (two? kb && <kb % 16 = 0) (lowavsh g (? (op = 'shl) 'shl (usg? ta) 'shr 'sar) ta as fa <kb)
                           ((two? kb ? [() [['li 'r8 <kb]]] (lotr g b 'int @ [_ c fb] [fb [['mov 'r8 c]]] _ 'bad)) @ 'bad 'bad
                            [fb mc] (lomkw g @ ds
                                      (pin g 'fesc 1, [ta ds (fa + fb + lowmv (lokr g) as + mc + [('(cuse r8) + lokr g)
                                        ['call (? (op = 'shl) '__ashldi3 (usg? ta) '__lshrdi3 '__ashrdi3)]] + lowmv ds (lokr g))])))))
          (: rt (wbin ta tb) u (usg? rt)
             (lotr g a rt @ 'bad 'bad
                [_ as fa] (lotr g b rt @ 'bad 'bad
                   [_ bs fb]
                    (: pre (fa + fb)
                       (chain o1 o2 xs ys) (lomkw g @ ds [rt ds (pre + catmap (k \ [[(k = 0 ? o1 o2) (ds k) (xs k) (ys k)]]) ^4)])
                       ; a relation as cp then cpc down the words, no difference kept
                       (rel o xs ys) (lomk g @ d ['int d (pre + catmap (k \ [[(k = 0 ? 'cmp 'cmpc) (xs k) (ys k)]]) ^4 + [['set (scc o u) d]])])
                       (op @ '+ (chain 'adds 'adc as bs)
                             '- (chain 'subs 'sbc as bs)
                             ('& || '| || '^) (lomkw g @ ds [rt ds (pre + catmap (k \ lopbw g (irop op) (ds k) (as k) (bs k) (lolit pre (bs k))) ^4)])
                             ('eq || 'ne) (rel op as bs)
                             ('lt || 'ge) (rel op as bs)
                             'gt (rel 'lt bs as)
                             'le (rel 'ge bs as)
                             '* (lowavc g rt pre as bs '__muldi3)
                             '/ (lowavc g rt pre as bs (u ? '__udivdi3 '__divdi3))
                             '% (lowavc g rt pre as bs (u ? '__umoddi3 '__moddi3))
                             (lono g ['bin op ta tb]))))))))
   ; -- C99 complex: a two-part struct, a value its address; arithmetic over the parts in vregs --
   (locxsame? a b) (gcplx? a && gcplx? b && <>a = <>b)
   (lofo n p) (name "\(n)\(p = 'float ? "ss" "sd")")
   ; a complex or real value's parts in precision p, a real's im zero -> [fs re im] | 'bad
   (loparts g v p)
    (v @ ([vt r fs] && gcplx? vt)
          (: b (cxb vt) w (tsz g b) re (lomkf g) im (lomkf g)
             (ld x o) [(b = 'float ? 'ldss 'ldsd) x r o]
             (cv x) (b = p ? () [[(p = 'double ? 'cvtss2sd 'cvtsd2ss) x x]])
             [(fs + [(ld re 0)] + cv re + [(ld im w)] + cv im) re im])
         ([vt _ _] && losv? vt)
          (lotr g v p @ [_ re f2] (lomk g @ t (lomkf g @ im [(f2 + [['li t 0] (? (p = 'float) ['movdxr im t] (dp? g) ['movqrr im t t] ['movqxr im t])]) re im])))
         _ 'bad)
   ; parts in precision p into a fresh temp of complex type rt; its address answers
   (lopack g rt p [fs re im])
    (: b (cxb rt) w (tsz g b) o (ntmp g rt)
       (put x k) ((b = p ? [] [[(b = 'double ? 'cvtss2sd 'cvtsd2ss) x x]]) + [[(b = 'float ? 'stss 'stsd) 'r4 (o + k) x]])
       (lomk g @ t (loesc g 'r4, [rt t (fs + put re 0 + put im w + [['lea t 'r4 o]])])))
   ; to or from a complex: a width flip per part, a real's im zero, a complex read as a real its re
   (locvt g v ty)
    (? (gcplx? ty) (loparts g v (cxb ty) @ 'bad 'bad ps (lopack g ty (cxb ty) ps))
       (: p (ty = 'float ? 'float 'double)
          (loparts g v p @ 'bad 'bad [fs re _] (lotr g [p re fs] ty))))
   ; + - * / of a complex left (the parser lifts a real one): a float complex over a float complex,
   ; or / by a real no double, rounds in singles; the rest in doubles, a float answer only of two floats
   (locxbin g op a b)
    (: ta (vty a) tb (vty b)
       fa (gcplx? ta && cxb ta = 'float) fb (gcplx? tb && cxb tb = 'float)
       rt (fa && fb ? '(struct "__cplx_float") '(struct "__cplx_double"))
       (? (!(gcplx? ta) || !(elem op '(+ - * /))) (lono g ['bin op ta tb])
          (fa && op = '/ && !(gcplx? tb) && tb != 'double) (locxdivr g a b 'float ta)
          (fa && fb && op != '/) (locxar g op a b 'float ta)
          (op = '/ && !(gcplx? tb)) (locxdivr g a b 'double rt)
          (locxar g op a b 'double rt)))
   ; a real divisor divides each part
   (locxdivr g a b p rt)
    (loparts g a p @ 'bad 'bad
       [fa x y] (lotr g b p @ [_ c fc]
                   (lomkf g @ re (lomkf g @ im
                      (lopack g rt p [(fa + fc + [['movapd re x] [(lofo "div" p) re c] ['movapd im y] [(lofo "div" p) im c]]) re im])))))
   ; (x + yi) op (c + di) over the parts
   (locxar g op a b p rt)
    (loparts g a p @ 'bad 'bad
       [fa x y] (loparts g b p @ 'bad 'bad
                   [fb c d] (lomkf g @ re (lomkf g @ im (lomkf g @ s (lomkf g @ u
                      (: (o n z w) [(lofo n p) z w] (mv z w) ['movapd z w]
                         ops (op @ '+ [(mv re x) (o "add" re c) (mv im y) (o "add" im d)]
                                   '- [(mv re x) (o "sub" re c) (mv im y) (o "sub" im d)]
                                   ; re = xc - yd, im = yc + xd
                                   '* [(mv re x) (o "mul" re c) (mv s y) (o "mul" s d) (o "sub" re s)
                                       (mv s x) (o "mul" s d) (mv im y) (o "mul" im c) (o "add" im s)]
                                   ; den = c^2 + d^2, re = (xc + yd) / den, im = (yc - xd) / den
                                   [(mv s c) (o "mul" s c) (mv u d) (o "mul" u d) (o "add" s u)
                                    (mv re x) (o "mul" re c) (mv u y) (o "mul" u d) (o "add" re u) (o "div" re s)
                                    (mv im y) (o "mul" im c) (mv u x) (o "mul" u d) (o "sub" im u) (o "div" im s)])
                         (lopack g rt p [(fa + fb + ops) re im]))))))))
   ; -z: each part's sign bit flips, a nan's too
   (locxneg g v)
    (: p (cxb (vty v))
       (loparts g v p @ 'bad 'bad
          [fs x y] (lomkf g @ re (lomkf g @ im
                      (lopack g (vty v) p [(fs + lofneg g p re x + lofneg g p im y) re im])))))
   ; -- a long double's complex: its parts through the tree again, each a long double's lane.
   ; a value's address read twice, its forms laid once --
   (loxv v) ['lov [(vty v) (vreg v) ()]]
   (loxtr g v e) (lox g () e @ [t d f2] [t d ((v 2) + f2)] _ 'bad)
   (loxpart v f) (gcplx? (vty v) || cxl? (vty v) ? ['dot (loxv v) f] (f = "re" ? (loxv v) '(flo 0.0)))
   ; to or from one: each part converted, a real's im zero, a complex read as a real its re
   (locxl g v ty)
    (loxtr g v (gcplx? ty || cxl? ty ? ['clit ty ['init [(loxpart v "re") (loxpart v "im")]]] ['cast ty (loxpart v "re")]))
   ; + - * of two complexes, the parser lifting a real side; / by a real divides each part
   (locxlbin g op a b)
    (: cb (gcplx? (vty b) || cxl? (vty b)) w (cxl? (vty a) ? (vty a) (vty b))
       x (loxpart a "re") y (loxpart a "im") c (loxpart b "re") d (loxpart b "im")
       (bn o l r) ['bin o l r]
       ps (? (!(gcplx? (vty a) || cxl? (vty a))) ()
             (op = '+) [(bn '+ x c) (bn '+ y d)]
             (op = '-) [(bn '- x c) (bn '- y d)]
             ; re = xc - yd, im = yc + xd
             (op = '*) [(bn '- (bn '* x c) (bn '* y d)) (bn '+ (bn '* y c) (bn '* x d))]
             (op = '/ && !cb) [(bn '/ x c) (bn '/ y c)]
             ())
       (two? ps ? (lox g () ['clit w ['init ps]] @ [t r f] [t r ((a 2) + (b 2) + f)] _ 'bad)
          (lono g ['bin op (vty a) (vty b)])))
   (locxlneg g v) (loxtr g v ['clit (vty v) ['init [['un 'neg (loxpart v "re")] ['un 'neg (loxpart v "im")]]]])
   ; a float's sign flipped through the general registers, a 32-bit double's in its high word;
   ; t32's float file flips a single's itself
   (lofneg g ty d r)
    (lomk g @ t (lomk g @ k
       (? (ty = 'float && t32f? g) [['negss d r]]
          (fpair? g) (lomk g @ h [['movrrq t h r] ['li k (1 << (wbits g - 1))] ['xor h h k] ['movqrr d t h]])   ; a single's sign, its high word's top
          (ty = 'float || !(dp? g))
          (: s (ty = 'float) [[(s ? 'movdrx 'movqrx) t r] ['li k (s ? 2147483648 -9223372036854775808)] ['xor t t k]
                              [(s ? 'movdxr 'movqxr) d t]])
          (lomk g @ h [['movrrq t h r] ['li k 2147483648] ['xor h h k] ['movqrr d t h]]))))
   ; an integer literal a double holds exactly converts now
   (lokfl? vt r fs)
    (fs @ [['li d n]] (d = r && cint? n && -9007199254740992 <= n <= 9007199254740992 && !(usg? vt && n < 0)) _ ())
   ; a conversion through the float file: the 64-bit forms, ulong by a kit
   (lotrf g [vt r fs] ty)
    (? (vt = ty) [ty r fs]
       ((lofl? vt || lofl? ty) && lohk g 'fcvt ()) ((lohk g 'fcvt ()) g [vt r fs] ty)
       (lofl? vt && lofl? ty) (lomkf g @ t [ty t (fs + [[(ty = 'float ? 'cvtsd2ss 'cvtss2sd) t r]])])
       (lofl? ty && ilp32? g && (usg? vt || ptr? vt)) (lomkf g @ t [ty t (fs + [[(ty = 'float ? 'cvtui2ss 'cvtui2sd) t r]])])
       (ilp32? g && lofl? vt && usg? ty && 4 = tsz g ty) (lomk g @ t [ty t (fs + [[(vt = 'float ? 'cvttss2ui 'cvttsd2ui) t r]])])
       ; a float rounds once: a top bit set halves with the lost bit stuck on, and doubles back
       (ty = 'float && elem vt '(ulong ullong))
        (: d (lomkf g) t (lomk g) k (lomk g) ln (nlab g ".uf") le (nlab g ".ufe")
           ['float d (fs + [['cmp r 0] ['br 'lt ln] ['cvtsi2ss d r] ['jmp le] ['label ln]
                            ['li k 1] ['and k k r] ['mov t r] ['shr t 1] ['or t t k] ['cvtsi2ss d t] ['addss d d] ['label le]])])
       (lofl? ty && elem vt '(ulong ullong))
        (loren2 g [['r0 r]] 'f0 'double ul2d @ [_ d f2] (lotrf g ['double d (fs + f2)] ty))
       (lofl? ty && lokfl? vt r fs) (lox g () (: v ['flo (0.0 + (<fs 2))] (ty = 'float ? ['cast 'float v] v)))
       (lofl? ty) (lomkf g @ t [ty t (fs + [[(ty = 'float ? 'cvtsi2ss 'cvtsi2sd) t r]])])
       (ty = 'bool) (lotest g [vt r fs] @ [_ d f2] ['bool d f2])
       (elem ty '(ulong ullong))
        (lotrf g [vt r fs] 'double @ [_ d f1] (loren2 g [['f0 d]] 'r0 ty (dtoul g) @ [_ x f2] [ty x (f1 + f2)]))
       (lomk g @ t [ty t (fs + [[(vt = 'float ? 'cvttss2si 'cvttsd2si) t r]] + cvt g ty t)]))
   ; avr: a conversion is libgcc's over a long's registers, a float and a double one single
   (loavf g [vt r fs] ty)
    (? (lofl? vt && lofl? ty) [ty r fs]
       (llt? vt || llt? ty) (lono g ['avr 'llong])
       (ty = 'bool) (lotest g [vt r fs] @ [_ d f2] ['bool d f2])
       (lofl? ty && lokfl? vt r fs && !(abl? g 'avkfl)) (lox g () (: v ['flo (0.0 + (<fs 2))] (ty = 'float ? ['cast 'float v] v)))
       (lofl? ty)
        (: u (usg? vt || ptr? vt || vt = 'bool) d (lomkf g)
           ws (pair? g vt ? [r ()] (lomk g @ h [[r h] (u ? [['li h 0]] [['mov h r] ['sar h 15]])]))
           [ty d (fs + ws 1 + (ap g 0 @ [a b] (<ws @ [l h] [['mov a l] ['mov b h] ['cuse a b]]))
                  + [['call (u ? '__floatunsisf '__floatsisf)]] + (rp g @ [a b] [['movqrr d a b]]))])
       (: cl (ap g 0 @ [a b] [['movrrq a b r] ['cuse a b] ['call (usg? ty ? '__fixunssfsi '__fixsfsi)]])
          (rp g @ [a b]
             (? (pair? g ty) (lomk g @ l (lomk g @ h [ty [l h] (fs + cl + [['mov l a] ['mov h b]])]))
                (lomk g @ t [ty t (fs + cl + [['mov t a]] + cvt g ty t)])))))
   ; a scalar's truth as an int 0/1: a float against 0.0, a NaN true
   (lotest g [vt r fs])
    (? (h16? vt) (lotest g (lotr g [vt r fs] 'float))
       (vt = 'f128 || vt = 'f64) (lomk g @ z (loqbin g 'ne [vt r fs] ['int z [['li z 0]]]))
       (x9? g vt) (lomk g @ z (x9bin g 'ne [vt r fs] ['int z [['li z 0]]]))
       (vt = 'f80) (lomk g @ l (lomk g @ h (x8bin g 'ne [vt r fs] ['f80 [l h] [['li l 0] ['li h 0]]])))
       (wval? g vt || pair? g vt) (lomk g @ d ['int d (fs + [['mov d <r]] + map (x \ ['or d d x]) >r + [['cmp d 0] ['set 'ne d]])])
       (lofl? vt)
        (: t (lomk g) z (lomkf g) a (lomk g) b (lomk g) d (lomk g)
           ['int d (fs + lofz g z vt + [[(vt = 'float ? 'ucomiss 'ucomisd) r z]
                          ['set 'ne a] ['set 'p b] ['mov d a] ['or d d b]])])
       (lomk g @ d ['int d (fs + [['cmp r 0] ['set 'ne d]])]))
   ; a copy, so the caller may write it in place
   (locp g [vt r fs]) (lomkv g vt @ t [vt t (fs + lomvs t r)])
   ; a 32-bit unsigned meeting a signed operand: the signed side's pattern zero-extends
   (loz g v other)
    (u32bin? g (vty v) (vty other) && !(usg? (vty v)) && !(ptr? (vty v)) ?
       (locp g v @ [vt t fs] [vt t (fs + [['zx4 t]])]) v)

   ; the names whose address the body takes live in memory, and every name under a call that
   ; returns twice: its second return restores no register
   (lotk? g nm) (g 'twice || elem nm (g 'lotk))
   ; ..and a volatile one, its entry's mask in the seventh slot: every access a load or a store
   (lovq? e) (charm? (e 6) && e 6 & 2 > 0)
   ; avr's pun: a union of two, four or eight bytes whose members are scalars of its own size, its name
   ; never bare, never under & or an asm
   (lopun? g ty nm)
    (tf g 'split && stru? ty && (g 'utag) <>ty && !(lotk? g nm) && nelem nm (g 'lobare)
     && (tsz g ty @ n (elem n '(2 4 8) && (g 'stag <>ty @ e (two? e && all (f \ (f 2) @ mt ((losv? mt || wval? g mt) && tsz g mt = n)) <e)))))
   (lopunt g ty) (tsz g ty @ 8 'ullong 4 'ulong _ 'uint)
   ; avr's split: a struct of two to eight bytes, each member a scalar on a word boundary, its address
   ; never taken, lives as its words in vregs, the low word first; a whole read lays it in a temp
   (losplit? g ty nm)
    (tf g 'split && stru? ty && !((g 'utag) <>ty) && !(lotk? g nm) && nelem nm (g 'loaddr)
     && (tsz g ty @ n (elem n '(2 4 6 8) && (g 'stag <>ty @ e (two? e && all (f \ (f 2) @ mt
           ((losv? mt || wval? g mt) && f 1 % 2 = 0 && tsz g mt % 2 = 0)) <e)))))
   (lowords g ty) (map (_ \ lomk g) ^(tsz g ty // 2))
   ; the words of a member n bytes wide at o: one word a register, more a list
   (lowds r o n) (? (atom? r) r (n = 2) (r (o // 2)) (map (k \ r (o // 2 + k)) ^(n // 2)))
   (lowst g off r) (map (k \ ['st2 'r4 (off + 2 * k) (r k)]) ^#r)
   ; a split struct's braces: its words zeroed, then each member through its slice
   (lospin g env r ty ini)
    (unelide g env ty ini @ i2
       (: fields <(peep (g 'stag) <>ty 0)
          (go l cur acc)
           (l @ (it . u)
                 (: ci (it @ ('dfield . nm . _) (fidx fields nm) _ cur)
                    (nthfield fields ci @
                       'bad (lono g 'field)
                       ; the words start zeroed, so a zero member lays nothing
                       (z && (elval it @ ['num 0] 1 ['cast _ ['num 0]] 1 _ ())) (go u (fnext g fields ci) acc)
                       fe (lox g env (elval it) @ 'bad 'bad
                             v (lost g ['pv (lowds r (fe 1) (tsz g (fe 2))) (fe 2)] v @ [f2 _] (go u (fnext g fields ci) (acc + f2)) 'bad))))
                acc)
          (go <>i2 0 (map (w \ ['li w 0]) r))))
   (lowld g a r) (catmap (k \ (loeb g 'int a (2 * k) 2 @ [w f] (f + [['mov (r k) w]]))) ^#r)
   ; the names under & however deep (a member's address too), or in an asm
   (loaddr x acc)
    (: (all x a) (x @ ['var n] (elem n a ? a (n . a)) (_ . _) (foldl (b \ y \ all y b) a x) a)
       (x @ ['addr y] (all y acc) ('asm . _) (all x acc) (_ . _) (foldl (a \ y \ loaddr y a) acc x) acc))
   ; the names read other than as a member's base: bare, under &, in an asm
   (lobare x acc)
    (: (all x a) (x @ ['var n] (elem n a ? a (n . a)) (_ . _) (foldl (b \ y \ all y b) a x) a)
       (x @ ['dot ['var _] _] acc
            ['addr y] (all y acc)
            ('asm . _) (all x acc)
            ['var n] (elem n acc ? acc (n . acc))
            (_ . _) (foldl (a \ y \ lobare y a) acc x)
            acc))
   (lotaken x acc)
    (x @ ['addr ['var n]] (elem n acc ? acc (n . acc))
         ; win64's va_arg steps its list where it lives (lomsva)
         ['vaarg ['var n] _] (elem n acc ? acc (n . acc))
         ['decl es] (foldl (a \ e \ (lovq? e && nelem <e a ? (<e . a) a)) (foldl (a \ y \ lotaken y a) acc x) es)
         ; an asm's memory operand takes its name's address
         ('asm . _ . os . is . _)
          (foldl (a \ o \ (o @ (c . ['var n] . _) (any (k \ elem (c k) '(109 111 81)) ^#c && nelem n a ? (n . a) a) _ a))
                 (foldl (a \ y \ lotaken y a) acc x) (os + is))
         (_ . _) (foldl (a \ y \ lotaken y a) acc x)
         acc)
   ; a for whose step cannot leave an int: (i < e) holds before it, e no wider than an int, i an
   ; int in a register the body never writes, the step one toward e. its re-narrow is the identity
   (loivok g env c stp body)
    (: (one s) (s @ ['post ['var v] k] ((k = 1 || k = -1) ? [v k])
                    ['asn ['var v] ['bin op ['var w] ['num 1]]] (v = w && elem op '(+ -) ? [v (op @ '+ 1 -1)])
                    ['rmw op ['var v] ['num 1]] (elem op '(+ -) ? [v (op @ '+ 1 -1)]))
       (narrow? e) (elem (lopeek g env e) '(int short schar char cchar uchar ushort bool))
       ; an inclusive bound takes a literal short of the far end: i <= 9 steps up, i >= 0 down
       (shy? op e k) (op = (k @ 1 'le 'ge) && (e @ ['num n] (k @ 1 (n < 2147483647) (n > -2147483648))))
       (bound v k) (c @ ['bin op ['var w] e] (v = w && narrow? e && (op = (k @ 1 'lt 'gt) || shy? op e k))
                        ['bin op e ['var w]] (v = w && narrow? e && (op = (k @ 1 'gt 'lt) || shy? (op @ 'ge 'le 'le 'ge) e k)))
       (wr v x) (x @ ['asn ['var w] _] (v = w) ['post ['var w] _] (v = w) ['rmw _ ['var w] _] (v = w))
       (dirty v x) (x @ (('lbl || 'case || 'asm) . _) 1
                        (_ . _) (wr v x || any (dirty v) x))
       (one stp @ [v k] (lovar g env v @ ['v _ 'int] (bound v k && !(dirty v body)))))

   ; -- the environment: (name 'v vreg ty) | (name 'm off ty), and ('brk L) ('cont L) ('sw tab ty) --
   (lovar g env nm)
    (assoc nm env @ (_ . en) en
       ; a global register variable is its register
       (g 'gregs nm @ (s . y . _) (gas-regname (gtgt g) s @ r (nom? r ? ['v r y] 'bad))
          _ (g 'glob nm @ (a . b . _) ['g a b] 'bad)))
   ; the form that takes a global's address
   ; ..a thread-local's by the loader where the object may be a library's: a call, whose name
   ; picla lays as the target's own sequence
   (lola g t lbl)
    (? !(tls? g lbl) [['la t lbl]]
       (xkask? g 'gd) [['call 'tgd lbl] ['mov t 'r0]]
       [['tpa t lbl]])
   ; a wide literal's label, its image laid beside the static compound literals -> label | 'bad
   (lowlit g ty ini)
    (: m (peep g 'wlitm () @ m0 (m0 ? m0 (: t {} _ (pin g 'wlitm t) t)))
       k [ty ini]
       (peep m k () @ l
          (l ? l
             (cgimage g ty ini @ b
                (bad? b ? 'bad
                   (nlab g ".C" @ l2
                      (pin m k l2, pin g 'clits ([l2 (max 8 (tal g ty)) b] . g 'clits), l2)))))))
   (lolv g env e)
    (e @ ['var nm]
          (lovar g env nm @ ['v r ty] ['v r ty]
                            ['m off ty] ['a [(wty g) 'r4 ()] ty off]
                            ; a VLA: its block's address in a cell
                            ['p po ty] (lomk g @ t ['a [(wty g) t [['ld t 'r4 po]]] ty 0])
                            ['g lbl ty] (lomk g @ t ['a [(wty g) t (lola g t lbl)] ty 0])
                            (lono g ['var nm]))
         ['deref p]
          ; a pointer's third slot, where it is not 0, the alignment its pointee's address carries
          (lox g env p @ [('ptr . pt . s) r fs] (two? s && 0 < <s ? (loal g [['ptr pt] r fs] pt 0 <s) ['a [['ptr pt] r fs] pt 0])
                       'bad 'bad (_ _ _) (lono g 'deref))
         ['dot base fld]
          (lolv g env base @ (['v r ty] && stru? ty) (fmem g ty fld @ [o mt] ['pv (lowds r o (tsz g mt)) mt] 'bad (lono g ['member fld]))
                             ['a av ty off]
                              (fmem g ty fld @ 'bad (lono g ['member fld])
                                               ([o bt] && bitf? bt) ['b av bt (off + o) (lobfa g bt (loma g ty o))]
                                               [o mt] (loal g av mt (off + o) (loma g ty o)))
                             'bad 'bad
                             _ (lono g 'dotbase))
         ; a wide literal: a static object, laid once, equal ones on one label
         ['clit ty ini 'lit]
          (lowlit g ty ini @ 'bad 'bad l (lomk g @ t ['a [(wty g) t [['la t l]]] ty 0]))
         ; a compound literal: a temp filled as a local would be, an lvalue in the frame
         ['clit ty ini]
          ; a complex one is a scalar's: one value converted, or its two parts
          (? (gcplx? ty && (ini @ ['init [_ _]] 1 _ ()))
              (map elval <>ini @ [x y] (cxb ty @ b
                 (lox g env x @ 'bad 'bad
                    vx (lox g env y @ 'bad 'bad
                          vy (lotr g vx b @ [_ re fx] (lotr g vy b @ [_ im fy]
                                (lopack g ty b [(fx + fy) re im] @ [_ t fs] ['a [(wty g) t fs] ty 0])))))))
             (gcplx? ty && (ini @ ['init (_ . _ . _)] 1 _ ())) (lono g 'complex)
             (ntmp g ty @ off
                (aggish? ty && !(gcplx? ty) ?
                   (lofill g env off ty ini @ 'bad 'bad fs ['a [(wty g) 'r4 (lozfill g off (aup (tsz g ty) (cellw g)) fs)] ty off])
                   (lox g env (ini @ ['init (x . _)] x ['init ()] ['num 0] _ ini) @ 'bad 'bad
                      v (lost g ['a [(wty g) 'r4 ()] ty off] v @ [fs _] ['a [(wty g) 'r4 fs] ty off] 'bad)))))
         ; a struct rvalue (a call's, a cond's): its address
         (lox g env e @ ([ty r fs] && stru? ty) ['a [ty r fs] ty 0] 'bad 'bad _ (lono g ['lval <e])))
   ; the type of e without its forms (arrays undecayed), every accumulator handed back: peekty over a lo env
   (lopeek g env e)
    (: o0 (peep g 'off 0) h0 (peep g 'offhw 0) sl0 (g 'slots) s0 (g 'strs) fe0 (g 'fesc) w0 (g 'lowhy)
       ty (lolv g env e @ (('v || 'a || 'b || 'u) . _ . ty . _) ty _ (lox g env e @ [t _ _] t _ 'bad))
       (pins g 'off o0 'offhw h0 'slots sl0 'strs s0 'fesc fe0 'lowhy w0, ty))
   ; a register variable named as an asm operand: its register | ()
   (lovpin g env e) (e @ ['var nm] (lovar g env nm @ ['v r _] (g 'lopins r) _ ()) _ ())
   ; a refusal, its first cause kept for lorefuse
   (lono g why) (g 'lowhy @ () (pin g 'lowhy why, 'bad) _ 'bad)
   ; a refusal C itself makes, said in C's words rather than as a missing lane
   (locerr g why) (g 'cerr @ () (pin g 'cerr why, lono g 'cerr) _ (lono g 'cerr))
   ; the member at 0 of a scalar's type, else of its size -> its name | ()
   (lounm g ty vt)
    (: fs (filter (f \ f 1 = 0 && losv? (f 2)) <(peep (g 'stag) <>ty 0))
       (? !(losv? vt) () (filter (f \ f 2 = vt) fs @ (f . _) <f _ (filter (f \ tsz g (f 2) = tsz g vt) fs @ (f . _) <f _ ()))))
   (lowno g nm w) (nolane g (tgtno g "\(nm) of a \(show w)-byte object"))
   (loarity g who n va m)
    (pin g 'arity "\(who) wants \(show n)\(va ? " or more" "")\(n = 1 ? " argument" " arguments"), given \(show m)", lono g 'arity)
   ; what a refusal says, unless its arm named it already
   (lorefuse g)
    (g 'nolane ? 'bad
       (g 'lowhy @ ['var nm] (pin g 'undecl nm, 'bad)
                   why (nolane g (tgtno g (lowant g why)))))
   (lowant g why)
    (why @ ('fn . _) (g 'abad ? "alloca where an operand is parked on the stack" "function of this signature")
           'complex "C99 complex arithmetic"
           'vla "variable-length array"
           'igoto "computed goto"
           'vaw "variadic __int128"
           ('abi || ('abi _)) "wide values in a signature"
           ['arg t] "\(tsz g t)-byte struct argument by value"
           ['ret t] "\(tsz g t)-byte struct returned by value"
           (('vaarg . _) || 'vaarg) "va_arg of this type"
           ['atomic _] "atomic operation of this kind"
           ['call nm] (string? nm ? nm (show nm))
           ['retas vt rt] "\(show vt) returned as \(show rt)"
           ['bfunit n] "bit-field in a \(n)-byte unit"
           'case "case range compare at this width"
           () "lowering (cause unnamed)"
           ['level nm] "\(nm) past level 0"
           (('wide _) || ('cast 'u128 _)) "__int128 here"
           _ (show why))
   ; a frame address become a value: no sibling call may jump past it
   ; a frame address become a value: sibcalls stop, a musttail still jumps
   (loesc g r) (r @ 'r4 (pin g 'fescv 1) 0)
   ; a scalar load from an address
   (loload g [_ r fs] ty off)
    (? (x9? g ty) (x9tmp g (d \ fd \ (lomk g @ s (loesc g r, ['f80 d (fs + fd + [['lea s r off]] + x9cp g s d)]))))
       (pair? g ty) (lomk g @ l (lomk g @ h [ty [l h] (fs + [['ld l r (plo g off)] ['ld h r (phi g off)]])]))
       (losc? ty && !(wval? g ty)) (lomk g @ t [ty t (fs + [[(ldop g ty) t r off]])])
       (h16? ty) (lomk g @ t (lohin g ty t (fs + [['ldu2 t r off]])))
       (lofl? ty) (lomkf g @ t [ty t (fs + [[(ty = 'float ? 'ldss 'ldsd) t r off]])])
       (wval? g ty) (lomkw g @ ws [ty ws (fs + map (k \ ['ld (ws k) r (off + k * lowd g)]) ^#ws)])
       (lono g ['load ty]))
   ; an lvalue's value: an array decays, an aggregate refuses
   (lorv g lv)
    (lv @ (['v r ty] && stru? ty) (ntmp g ty @ off (lomk g @ t (loesc g 'r4, [ty t (lowst g off r + [['lea t 'r4 off]])])))
          ['v r ty] [ty r ()]
          ['pv r mt] (? (lofl? mt) (lomkf g @ d [mt d [['movqrr d <r <>r]]]) [mt r ()])
          ['a [_ r fs] (('arr || 'varr) . et . _) off] (lomk g @ t (loesc g r, [['ptr et] t (fs + [['lea t r off]])]))
          (['a [_ r fs] ty off] && stru? ty) (lomk g @ t (loesc g r, [ty t (fs + [['lea t r off]])]))
          ; a function designator decays to its address
          ['a [_ r fs] ('fn . ft) off] (lomk g @ t (loesc g r, [['ptr ('fn . ft)] t (fs + [['lea t r off]])]))
          ['a av ty off] (loload g av ty off)
          ['u [_ r fs] (('arr || 'varr) . et . _) off a] (lomk g @ t (loesc g r, [['ptr et a] t (fs + [['lea t r off]])]))
          ['u av ty off a] (loldu g av ty off a)
          ; a field past eight bytes: a word's bits and the ninth byte's
          ; ..big-endian: the first eight bytes carry the field's high bits, the ninth its low ones
          (['b [_ r fs] bt off a] && 8 < tsz g bt && mp? g)
           (lobf9be bt @ [fa fb n]
              (lotr g (lorv g ['b [(wty g) r ()] fa off a]) 'ullong @ x
                 (lorv g ['b [(wty g) r ()] fb (off + 8) a] @ y
                    (lobf9v g bt (lobin g '| y (lobfk g 'shl x n) ()) @ [t d f2] [t d (fs + f2)]))))
          (['b [_ r fs] bt off a] && 8 < tsz g bt)
           (lobf9 bt @ [fl fh nl]
              (lorv g ['b [(wty g) r ()] fl off a] @ l
                 (lotr g (lorv g ['b [(wty g) r ()] fh (off + 8) a]) 'ullong @ h
                    (lobf9v g bt (lobin g '| l (lobfk g 'shl h nl) ()) @ [t d f2] [t d (fs + f2)]))))
          ; a unit past two words, on a short word: the field as one or two pieces in pairs, joined
          (['b [_ r fs] bt off a] && lobfq? g bt)
           (lobfq g bt @ [fl ol fh oh nl]
              (lotr g (lorv g ['b [(wty g) r ()] fl (off + ol) a]) 'ullong @ l
                 (? !(two? fh) (lobf9v g bt l @ [t d f2] [t d (fs + f2)])
                    (lotr g (lorv g ['b [(wty g) r ()] fh (off + oh) a]) 'ullong @ h
                       (lobf9v g bt (lobin g '| l (lobfk g 'shl h nl) ()) @ [t d f2] [t d (fs + f2)])))))
          ; a bitfield: its unit, then two shifts (sar signed, shr unsigned; a bool never sign-extends);
          ; a unit up to two words as their pair, shifted within its width
          (['b [_ r fs] bt off a] && wsize g < tsz g bt)
           (: w (bt 3) pt (lobfpt g bt) nb (16 * wsize g)
              (? !pt (lono g ['bfunit (tsz g bt)])
                 (lobfwld g bt r off @ [ul uh fu]
                    (lopshk g 'shl pt (fs + fu) ul uh (nb - (bt 2 + w)) @ [_ [sl sh] f2]
                       (lopshk g (usg? <>bt ? 'shr 'sar) pt f2 sl sh (nb - w) @ [_ [l h] f3]
                          (lobfwv g bt l h f3))))))
          ['b [_ r fs] bt off a]
           (: uty <>bt bitoff <>>bt width <>>>bt hi (8 * wsize g - (bitoff + width)) lo (8 * wsize g - width)
              (lobfld g bt r off a @ [_ t f2]
                 [(pprom (gtm g) bt) t (fs + f2 + (0 < hi ? [['shl t hi]]) + (0 < lo ? [[(usg? uty || uty = 'bool ? 'shr 'sar) t lo]]))]))
          'bad)
   ; a bitfield's unit at b+off into a fresh vreg, and back: one access as its type says, or the
   ; chunks when packed, their scratch renamed
   (lobfld g bt b off a)
    (bfpk? bt || a ? (loga g b off (tsz g bt) (lobfal g a))
       (lomk g @ t [(wty g) t [[(uldop (tsz g bt)) t b off]]]))
   (lobfst g bt b off u a)
    (bfpk? bt || a ? (lostu g b off (tsz g bt) (lobfal g a) u)
       [[(stop g <>bt) b off u]])
   ; what a packed unit's chunks may assume: v6-M, xtensa, mips and riscv take no word off its alignment
   (lobfal g a) (a ? a (v6m? g || xt? g || mp? g || rvm? g && mal? g ? 1 8))
   ; a unit past the word, as two: as its type says, or a packed one's chunks
   (lobfwld g bt b off)
    (: d (wsize g)
       (bfpk? bt
        ? (mp? g ? (tsz g bt @ n (loga g b (off + n - d) d (lobfal g ()) @ [_ l fl] (loga g b off (n - d) (lobfal g ()) @ [_ h fh] [l h (fl + fh)])))
             (loga g b off d (lobfal g ()) @ [_ l fl] (loga g b (off + d) (tsz g bt - d) (lobfal g ()) @ [_ h fh] [l h (fl + fh)])))
        (lomk g @ l (lomk g @ h [l h [['ld l b (plo g off)] ['ld h b (phi g off)]]]))))
   (lobfwst g bt b off l h)
    (: d (wsize g)
       (? (bfpk? bt && mp? g) (tsz g bt @ n (lostu g b (off + n - d) d (lobfal g ()) l + lostu g b off (n - d) (lobfal g ()) h))
          (bfpk? bt) (lostu g b off d (lobfal g ()) l + lostu g b (off + d) (tsz g bt - d) (lobfal g ()) h)
          [['st b (plo g off) l] ['st b (phi g off) h]]))
   ; the unsigned pair of words a unit up to two words rides in: a 32-bit target's long long, avr's long | ()
   (lobfpt g bt) ((wsize g < 4 ? 'ulong 'ullong) @ t (pair? g t && tsz g bt <= tsz g t ? t ()))
   ; a unit over a pair and up to two, on a word under four bytes: avr's long long
   (lobfq? g bt) (wsize g < 4 && tsz g 'ulong < tsz g bt && tsz g bt <= 2 * tsz g 'ulong)
   ; its field as pieces in pair-wide units inside it: the low one's field and offset, the high one's
   ; or (), and the low one's width
   (lobfq g bt)
    (: p (tsz g 'ulong) n (tsz g bt) o (bt 2) w (bt 3)
       b0 (min (o // 8) (n - p)) s0 (o - 8 * b0) w0 (min w (8 * p - s0))
       b1 (min (b0 + p) (n - p)) s1 (8 * (b0 + p - b1))
       [['bitfield 'ulong s0 w0 p] b0 (w0 < w ? ['bitfield 'ulong s1 (w - w0) p] ()) b1 w0])
   ; a field over nine bytes, as the field in the first eight, the one in the last, and the first's width
   ; ..big-endian, its shift o counted from the ninth byte's bottom: the eight bytes' low bits, the
   ; ninth's top ones, and the ninth's width
   (lobf9be bt) (: o (bt 2) [['bitfield 'ullong 0 (o + bt 3 - 8) 8] ['bitfield 'ullong o (8 - o) 1] (8 - o)])
   (lobf9 bt) (64 - bt 2 @ nl [['bitfield 'ullong (bt 2) nl 8] ['bitfield 'ullong 0 (bt 3 - nl) 1] nl])
   ; a shift by a constant, and those bits as the field's value
   (lobfk g op v k) (lomk g @ t (lobin g op v ['int t [['li t k]]] [k]))
   (lobf9v g bt u)
    (: sh (64 - bt 3) (lotr g (sh = 0 ? u (lobfk g 'shr (lotr g (lobfk g 'shl u sh) (usg? <>bt ? 'ullong 'llong)) sh)) (pprom (gtm g) bt)))
   ; a field's two words as the value it promotes to: a pair, widened past it, or the low word
   (lobfwv g bt l h fs)
    (pprom (gtm g) bt @ t (? (pair? g t) [t [l h] fs] (wval? g t) (lotr g [(usg? <>bt ? 'ulong 'long) [l h] fs] t) [t l fs]))
   ; -- -mstrict-align: no access wider than the alignment its address carries --
   ; what a member at o keeps of its struct's alignment
   (loma g ty o) (lowb o @ 0 (tal g ty) lb (min (tal g ty) lb))
   ; an lvalue at an a-aligned address: a struct short of it keeps a on its type, the rest ride 'u
   (loal g av ty off a)
    (? !(mal? g && a < salk g (stru? ty || arr? ty ? (tal g ty) (tsz g ty)) || lovfu? g ty a) ['a av ty off]
       (stru? ty) ['a av ([<ty <>ty a] + drop 3 ty) off]
       ['u av ty off a])
   ; ..arm's vldr and vstr fault short of a word: a float there goes by words through a frame temp
   (lovfu? g ty a) (t32vfp? g && lofl? ty && a < 4)
   ; ..a bitfield's unit its alignment where that falls short, else ()
   (lobfa g bt a) (mal? g && a < salk g (tsz g bt) ? a)
   ; ..an initializer's slot in the frame, its offset all it knows
   (loelv g ty off) (loal g [(wty g) 'r4 ()] ty off (lowb off @ 0 16 b b))
   ; n bytes at b+off by the chunks a carries, and back
   (loga g b off n a) (loren2 g () 'r2 (wty g) (ldal g 'r2 b off n a))
   (lostu g b off n a v) (loren2 g () 'r3 (wty g) (stal g b off n a v) @ [_ _ fs] fs)
   ; ..a float on v6-M, whose float file is soft, or arm's short of a word: its bits by words through a frame temp
   (lofws g ty) (filter (p \ p % 4 = 0) ^(tsz g ty))
   (loldu g [_ r fs] ty off a)
    (? (h16? ty) (loga g r off 2 a @ [_ t f2] (lohin g ty t (fs + f2)))
       (lofl? ty && (soft? g || t32vfp? g))
        (ntmp g ty @ tm
           (foldl (acc \ p \ (loga g r (off + p) 4 a @ [_ t f2] (acc + f2 + [['st 'r4 (tm + p) t]]))) () (lofws g ty) @ f3
              (lomkf g @ w [ty w (fs + f3 + [[(ty = 'float ? 'ldss 'ldsd) w 'r4 tm]])])))
       (lovw? g ty)
        (: d (lowd g) (foldl (acc \ k \ (acc @ [ws f1] (loga g r (off + d * k) d a @ [_ t f2] [(ws + [t]) (f1 + f2)]))) [() fs] ^(tsz g ty // d) @ [ws f3] [ty ws f3]))
       (wval? g ty) (loga g r off 8 a @ [_ l fl] (loga g r (off + 8) 8 a @ [_ h fh] [ty [l h] (fs + fl + fh)]))
       (pair? g ty) (loga g r (plo g off) (wsize g) a @ [_ l fl] (loga g r (phi g off) (wsize g) a @ [_ h fh] [ty [l h] (fs + fl + fh)]))
       (lofl? ty) (loga g r off (tsz g ty) a @ [_ t f2] (lomkf g @ w [ty w (fs + f2 + [[(ty = 'float ? 'movdxr 'movqxr) w t]])]))
       (loga g r off (tsz g ty) a @ [_ t f2] [ty t (fs + f2 + cvt g ty t)]))
   ; a store of v (converted) to an lvalue -> [forms value] | 'bad
   (lost g lv v)
    (lv @ (['v r ty] && stru? ty) (v @ [vt ('wd . ws) fs] [(fs + lowmv r ws) [vt ('wd . r) ()]] [vt a fs] [(fs + lowld g a r) [vt a ()]] 'bad)
          ['v r ty] (lotr g v ty @ [_ c fs] [(fs + lomvs r c) [ty r ()]])
          ['pv r mt] (? (lofl? mt) (lotr g v mt @ [_ c fs] [(fs + [['movrrq <r <>r c]]) [mt c ()]]) (lost g ['v r mt] v))
          (['a [_ b _] ty off] && losc? ty && !(pair? g ty || wval? g ty)) (lotr g v ty @ [_ c fs] [(fs + [[(stop g ty) b off c]]) [ty c ()]])
          (['a [_ b _] ty off] && h16? ty) (lotr g v ty @ [_ c fs] (lomk g @ t [(fs + [['movdrx t c] ['st2 b off t]]) [ty c ()]]))
          (['a [_ b _] ty off] && lofl? ty) (lotr g v ty @ [_ c fs] [(fs + [[(ty = 'float ? 'stss 'stsd) b off c]]) [ty c ()]])
          (['a [_ b _] ty off] && x9? g ty) (lotr g v ty @ [_ c fs] [(fs + locopya g c b off 12 4) [ty c ()]] _ 'bad)
          ; a bitfield: read-modify-write its unit, the truncated value answers
          ['u [_ b _] ty off a]
           (lotr g v ty @
              [_ c fs] (? (lovw? g ty) (: d (lowd g) [(fs + catmap (k \ lostu g b (off + d * k) d a (c k)) ^(tsz g ty // d)) [ty c ()]])
                          (wval? g ty) [(fs + lostu g b off 8 a <c + lostu g b (off + 8) 8 a <>c) [ty c ()]]
                          (pair? g ty) [(fs + lostu g b (plo g off) (wsize g) a <c + lostu g b (phi g off) (wsize g) a <>c) [ty c ()]]
                          (h16? ty) (lomk g @ t [(fs + [['movdrx t c]] + lostu g b off 2 a t) [ty c ()]])
                          (lofl? ty && (soft? g || t32vfp? g))
                           (ntmp g ty @ tm [(fs + [[(ty = 'float ? 'stss 'stsd) 'r4 tm c]]
                                             + catmap (p \ (lomk g @ t ([['ld t 'r4 (tm + p)]] + lostu g b (off + p) 4 a t))) (lofws g ty)) [ty c ()]])
                          (lofl? ty) (lomk g @ t [(fs + [[(ty = 'float ? 'movdrx 'movqrx) t c]] + lostu g b off (tsz g ty) a t) [ty c ()]])
                          [(fs + lostu g b off (tsz g ty) a c) [ty c ()]])
              _ 'bad)
          (['b [_ b _] bt off a] && 8 < tsz g bt && mp? g)
           (lobf9be bt @ [fa fb n]
              (lotr g v 'ullong @ u
                 (['ullong (vreg u) ()] @ c
                    (lost g ['b [(wty g) b ()] fb (off + 8) a] c @ [f1 _]
                       (lost g ['b [(wty g) b ()] fa off a] (lobfk g 'shr c n) @ [f2 _]
                          (lobf9v g bt c @ [t d f3] [(vfs u + f1 + f2 + f3) [t d ()]]))))))
          (['b [_ b _] bt off a] && 8 < tsz g bt)
           (lobf9 bt @ [fl fh nl]
              (lotr g v 'ullong @ u
                 (['ullong (vreg u) ()] @ c
                    (lost g ['b [(wty g) b ()] fl off a] c @ [f1 _]
                       (lost g ['b [(wty g) b ()] fh (off + 8) a] (lobfk g 'shr c nl) @ [f2 _]
                          (lobf9v g bt c @ [t d f3] [(vfs u + f1 + f2 + f3) [t d ()]]))))))
          (['b [_ b _] bt off a] && lobfq? g bt)
           (lobfq g bt @ [fl ol fh oh nl]
              (lotr g v 'ullong @ u
                 (['ullong (vreg u) ()] @ c
                    (lost g ['b [(wty g) b ()] fl (off + ol) a] c @ [f1 _]
                       ((two? fh ? (lost g ['b [(wty g) b ()] fh (off + oh) a] (lobfk g 'shr c nl) @ [f2 _] f2) ()) @ f2
                          (lobf9v g bt c @ [t d f3] [(vfs u + f1 + f2 + f3) [t d ()]]))))))
          (['b [_ b _] bt off a] && wsize g < tsz g bt)
           (: w (bt 3) wm ((1 << w) - 1) fm (wm << bt 2) pt (lobfpt g bt) nb (16 * wsize g)
              hw (1 << (8 * wsize g)) (lw x) (x % hw) (hiw x) (x // hw)
              (? !pt (lono g ['bfunit (tsz g bt)])
                 (lotr g v pt @ [_ [cl ch] fs]
                    (lomk g @ k (lomk g @ ml (lomk g @ mh
                       (lopshk g 'shl pt () ml mh (bt 2) @ [_ [sl sh] f2]
                          (lobfwld g bt b off @ [ul uh fu]
                             ((usg? <>bt ? (lopshk g 'shr pt () ml mh 0) (lopshk g 'shl pt () ml mh (nb - w) @ [_ [tl th] f3] (lopshk g 'sar pt f3 tl th (nb - w)))) @ [_ [al ah] f4]
                                [(fs + [['mov ml cl] ['li k (lw wm)] ['and ml ml k] ['mov mh ch] ['li k (hiw wm)] ['and mh mh k]] + f2 + fu +
                                  [['li k (hw - 1 - lw fm)] ['and ul ul k] ['li k (hw - 1 - hiw fm)] ['and uh uh k]
                                   ['or ul ul sl] ['or uh uh sh]] + lobfwst g bt b off ul uh + f4)
                                 (lobfwv g bt al ah ())])))))
                    _ (lono g ['bfunit (tsz g bt)])))))
          ['b [_ b _] bt off a]
           (: uty <>bt bitoff <>>bt width <>>>bt mask ((1 << width) - 1) cmask (0 - (mask << bitoff) - 1)
              (lotr g v (pair? g uty || wval? g uty ? (uwty g) uty) @ [_ c fs]
                 (: k (lomk g) m (lomk g) u (lomk g) x (lomk g)
                    (lobfld g bt b off a @ [_ u fu]
                       [(fs + [['mov m c] ['li k (cfit g (wty g) mask)] ['and m m k]] + fu + [['li k (cfit g (wty g) cmask)] ['and u u k]
                               ['mov x m]] + (0 < bitoff ? [['shl x bitoff]]) + [['or u u x]] + lobfst g bt b off u a +
                         ; the field's value, a signed one's top bit its sign
                         (usg? uty || uty = 'bool || 8 * wsize g <= width ? () [['shl m (8 * wsize g - width)] ['sar m (8 * wsize g - width)]]))
                        [(pprom (gtm g) bt) m ()]]))))
          (['a [_ b _] ty off] && (wval? g ty || pair? g ty))
           (lotr g v ty @ [_ ws fs] [(fs + map (k \ ['st b (? !(pair? g ty) (off + k * lowd g) (k = 0) (plo g off) (phi g off)) (ws k)]) ^#ws) [ty ws ()]] _ 'bad)
          (['a _ ty _] && (gcplx? ty && !(locxsame? (vty v) ty) || cxl? ty && vty v != ty)) (lotr g v ty @ 'bad 'bad v2 (lost g lv v2))
          (['a [_ b _] ty off] && stru? ty)
           (v @ ([vt r fs] && stru? vt && tsz g vt = tsz g ty)
                 (lomk g @ t (loesc g b, [(fs + locopya g r b off (tsz g ty) (min (tal g vt) (tal g ty)) + [['lea t b off]]) [ty t ()]]))
                 ; a padded atomic from the plain struct: its bytes, then zeros
                 ([vt r fs] && atpad? ty && stru? vt && <>vt = <>ty)
                 (: n (tsz g vt)
                    (lomk g @ t (lomk g @ z
                       (loesc g b, [(fs + locopya g r b off n (min (tal g vt) (tal g ty)) + [['li z 0]]
                                     + map (k \ ['st1 b (off + n + k) z]) ^(tsz g ty - n) + [['lea t b off]]) [ty t ()]]))))
                _ (lono g ['store ty]))
          (_ . _ . ty . _) (lono g ['store ty])
          'bad)
   ; sz bytes from address s to d + doff, widest first
   (locopy g s d doff sz) (locopya g s d doff sz (wsize g))
   ; ..no wider than an alignment a, where a member's load keeps to its own
   (locopya g s d doff sz a)
    (? (loblk? g sz 4) (loptr g d doff @ [fd d2] (loptr g s 0 @ [fs s2] (fd + fs + [['blkcpy d2 s2 sz]])))
       (: ch (min 8 (loch g a)) n (sz < 16 * wsize g ? 0 (sz - sz % (4 * ch)))
          (lomk g @ t (locpl g s d doff n ch t
                       + catmap ([p k] \ [[(uldop k) t s (n + p)] [(stw k) d (doff + n + p) t]]) (alchunks (sz - n) (loch g a))))))
   ; ..a copy of 16 words or more moves its first n bytes four chunks a turn of a loop, from the top
   ; down, as lozero zeroes
   (locpl g s d doff n ch t)
    (n = 0 ? ()
       (loptr g s 0 @ [fs s2] (loptr g d doff @ [fd d2]
          (lomk g @ c (lomk g @ x (lomk g @ y (nlab g ".cp" @ l1 (nlab g ".cp" @ l2
             (fs + fd + [['li c n] ['label l1] ['cmp c 0] ['br 'eq l2] ['sub c c (4 * ch)] ['mov x s2] ['add x x c] ['mov y d2] ['add y y c]]
              + catmap (k \ [[(uldop ch) t x (k * ch)] [(stw ch) y (k * ch) t]]) ^4 + [['jmp l1] ['label l2]])))))))))
   ; avr: a block past k bytes moves a byte a turn of holo's loop (blkcpy, blkz), fewer bytes than
   ; a load and store a word
   (loblk? g sz k) (tf g 'blkloop && k < sz && !(abl? g 'blk))
   ; ..each pointer a register of its own: a frame or stack base and an offset take a lea -> [fs r]
   (loptr g b off) (? (off = 0 && nelem b '(sp r4 fp)) [() b] (lomk g @ t [[['lea t b off]] t]))
   (loch g a) (mal? g ? (salk g a) (wsize g))
   ; an aggregate in the frame: zeroed, then filled from its braces (cgzero and cgfill's arms)
   ; a span of 16 words or more zeroes four words a turn of a loop, from the top down, the
   ; words past the last four and the bytes past the last word straight after; avr's past 6 bytes
   ; is holo's byte loop
   (lozero g off span)
    (? (loblk? g span 6) (loptr g 'r4 off @ [fs q] (fs + [['blkz q span]]))
     (lomk g @ z
       (: w (wsize g) b (4 * w) n (span < 16 * w ? 0 (span - span % b))
          (go o rem) (? (w <= rem) (['st 'r4 o z] . go (o + w) (rem - w))
                        (0 < rem) (['st1 'r4 o z] . go (o + 1) (rem - 1))
                        ())
          loop (n = 0 ? ()
                  (lomk g @ q (lomk g @ c (lomk g @ a (nlab g ".z" @ l1 (nlab g ".z" @ l2
                     [['lea q 'r4 off] ['li c n] ['label l1] ['cmp c 0] ['br 'eq l2] ['sub c c b] ['mov a q] ['add a a c]
                      ['st a 0 z] ['st a w z] ['st a (2 * w) z] ['st a (3 * w) z] ['jmp l1] ['label l2]]))))))
          (['li z 0] . loop + go (off + n) (span - n)))))
   ; the zeroing, less each store the fill lays over whole, and the fill less each zero it stores
   ; where no other of its stores lands, when the fill reads nothing of the frame and calls
   ; nothing that might
   (lozfill g off span fs)
    (: sw {'st (wsize g) 'stsd 8 'st4 4 'stss 4 'st2 2 'st1 1}   ; a store's bytes: st is a word
       (st? f) (two? f && peep sw <f 0 > 0 && f 1 = 'r4 && cint? (f 2))
       (rd? f) (two? f && (elem <f '(call callr asm fix) || !(st? f) && elem 'r4 >f))
       ; a register holding 0: each form that writes it, by raops, an li of 0, a copy of such a register, or its own extend
       xs '(sx1 sx2 sx4 zx1 zx2 zx4)
       ; the forms that write each register, indexed once; a form raops cannot read writes them all
       wfs (filter (f \ two? f && !(st? f)) fs)
       unk (filter (f \ raops g f @ [_ _] 0 _ 1) wfs)
       wr (foldl (t \ f \ raops g f @ [_ d] (foldl (t2 \ r \ pin t2 r (f . peep t2 r ())) t d) _ t) {} wfs)
       (zr r seen) (: ws (peep wr r () + unk)
                      (!(elem r seen) && any (f \ !(elem <f xs)) ws
                       && all (f \ (f @ ['li _ 0] 1 ['mov _ q] (zr q (r . seen)) _ (elem <f xs && #f = 2))) ws))
       (zero? r) (zr r ())
       (zst? f) (st? f && elem <f '(st st4 st2 st1) && zero? (f 3))
       (cover l) (foldl (t \ f \ (foldl (t2 \ b \ pin t2 (f 2 + b) 1) t ^(sw <f))) {} (filter st? l))
       nz (cover (filter (f \ !(zst? f)) fs))
       (dead? f) (zst? f && all (b \ nz (f 2 + b) = ()) ^(sw <f))
       fs2 (filter (f \ !(dead? f)) fs)
       cov (cover fs2)
       (over? f) (st? f && all (b \ cov (f 2 + b) != ()) ^(sw <f))
       (any rd? fs ? (lozero g off span + fs) (filter (f \ !(over? f)) (lozero g off span) + fs2)))
   (lostr g off text) (lomk g @ t (catmap (i \ [['li t (text i)] ['st1 'r4 (off + i) t]]) ^#text))
   (lofill g env off ty ini0)
    (unelide g env ty ini0 @ ini
       (? (ini @ ('str . _) 1 ()) (arr? ty ? (lostr g off (snip <>ini 0 (min #<>ini (tsz g ty)))) (lono g 'strinit))
          !(ini @ ('init . _) 1 ()) (lono g ['init ty])
          (arr? ty)
           (: elt <>ty esz (tsz g elt)
              (go l idx acc)
               (l @ (it . u) (: ci (it @ ('didx . k . _) k _ idx)
                                (loelt g env (off + ci * esz) elt (elval it) @ 'bad 'bad fs (go u (ci + 1) (acc + fs))))
                    acc)
              (go <>ini 0 ()))
          (stru? ty)
           (: fields <(peep (g 'stag) <>ty 0)
              (go l cur acc)
               (l @ (it . u)
                     (: ci (it @ ('dfield . nm . _) (fidx fields nm) _ cur)
                        (nthfield fields ci @
                           'bad (lono g 'field)
                           fe (? (bitf? (fe 2))
                                  (lox g env (elval it) @ 'bad 'bad
                                     v (lost g ['b [(wty g) 'r4 ()] (fe 2) (off + fe 1) (lobfa g (fe 2) (lowb (off + fe 1)))] v @
                                          [f2 _] (go u (fnext g fields ci) (acc + f2))
                                          'bad))
                                 (loelt g env (off + fe 1) (fe 2) (elval it) @ 'bad 'bad
                                    fs (go u (fnext g fields ci) (acc + fs))))))
                    acc)
              (go <>ini 0 ()))
          (lono g ['init ty])))
   (loelt g env off ty val)
    (? (aggish? ty && (val @ ('init . _) 1 ()) || arr? ty && (val @ ('str . _) 1 ())) (lofill g env off ty val)
       (arr? ty) (lono g ['init ty])
       (lox g env val @ 'bad 'bad v (lost g (loelv g ty off) v @ [fs _] fs 'bad)))

   ; the lvalue's own forms, laid once before its use, and the lvalue without them
   (lolvfs lv) (lv @ (('a || 'b || 'u) . [_ _ fs] . _) fs ())
   (lolvbare lv) (lv @ [k [t r _] ty off] [k [t r ()] ty off] [k [t r _] ty off a] [k [t r ()] ty off a] lv)

   ; a pointer to a VLA steps by its row's bytes, the dim evaluated at the step: p +- i, i + p, p - q
   ; as the char arithmetic they are -> an expression | ()
   (lovrow g ty) (ty @ ('ptr . ('varr . el . n . _) . _) ['bin '* ['cast (wty g) n] ['num (tsz g el)]] _ ())
   (lovstep g op a b va vb)
    (: ra (lovrow g (vty va)) rb (lovrow g (vty vb)) (cp x) ['cast ['ptr 'char] x]
       (? !(elem op '(+ -)) ()
          (ra && rb) (op = '- ? ['bin '/ ['bin '- (cp a) (cp b)] ra])
          ra ['cast (vty va) ['bin op (cp a) ['bin '* b ra]]]
          (rb && op = '+) ['cast (vty vb) ['bin '+ (cp b) ['bin '* a rb]]]
          ()))
   ; an int's + - * ride a long, overflow left to the word. beside an unsigned int C says the
   ; int converts, so a long this tree calls an int does
   (lo32i? g env e)
    (e @ ['bin ('+ || '- || '* || '/ || '% || '& || '| || '^) a b] (lo32i? g env a && lo32i? g env b)
         ['bin ('shl || 'shr) a _] (lo32i? g env a)
         ['un ('neg || 'bnot) x] (lo32i? g env x)
         ['cond _ a b] (lo32i? g env a && lo32i? g env b)
         _ (elem (lopeek g env e) '(int short schar char cchar uchar ushort bool)))
   (loui g env e v w)
    (two? v && two? w && vty v = 'long && u32? g (vty w) && lo32i? g env e ? (lotr g v 'uint) v)
   ; -- the idioms read whole --
   ; x / or % a positive literal: a shift, or the reciprocal's high word -> a value | 'no
   (lomulh g u t m x)
    ((u ? 'umulh 'mulh) @ op
       (x86? g ? [['mov 'r0 x] ['li 'r1 m] ['fix '(r0 r1) '(r0 r1) [[op 'r1 'r0 'r1]]] ['mov t 'r1]]
          [['li t m] [op t t x]]))
   (lodivk g op a b)
    (b @ ([_ t0 [['li t1 n]]] && t0 = t1 && cint? n && 0 < n && !(abl? g 'divk))
          (: u (cmpu g (vty a) (vty b)) rt (rbin g (vty a) (vty b)) bw (8 * wsize g) rem (op = '%)
             q (lodivl g rem u a n rt bw)
             (? (q != 'no) q
                (u && pow2? n) 'no
                (pow2? n) (loz g a b @ [_ x fx] (lodivp g rem x fx rt n bw))
                (n < 3) 'no
                ; no high multiply: a 32-bit operand's whole product fits a 64-bit word
                (tf g 'nomulh) (wsize g = 8 && tsz g rt = 4 && n < 1 << (u ? 32 31) ? (loz g a b @ [_ x fx] (lodivm g rem u x fx rt n 32)) 'no)
                !(n < 1 << (u ? bw (bw - 1))) 'no
                (loz g a b @ [_ x fx] (lodivm g rem u x fx rt n bw))))
         _ 'no)
   ; a literal by a literal: C's answer, truncated toward zero; an unsigned negative one only at the word
   (lodivl g rem u a n rt bw)
    (a @ ([_ t [['li t2 k]]] && t = t2 && cint? k && (!u || 0 <= k || tsz g rt = wsize g))
          (: W (bw 2)
             x (u && k < 0 ? (k + W) k)
             v (rem ? (x % n) (x // n))
             (lomk g @ d [rt d [['li d (u && W // 2 <= v ? (v - W) v)]]]))
         _ 'no)
   ; C rounds toward zero and sar toward -inf: a negative dividend takes n - 1 first
   (lodivp g rem x fx rt n bw)
    (lomk g @ t (lomk g @ d
       (: k (lg2 n) bias ([['mov t x] ['sar t (bw - 1)] ['shr t (bw - k)] ['add t t x]])
          (? (n = 1) [rt d (rem ? (fx + [['li d 0]]) (fx + [['mov d x]]))]
             rem [rt d (fx + bias + lork g 'and t (0 - n) + [['mov d x] ['sub d d t]])]
             [rt t (fx + bias + [['sar t k]])]))))
   ; Granlund-Montgomery's reciprocal, magic1's M, its top bit folded back. mw the reciprocal's
   ; width: the word's, or half of it where the product's high half is a shift away
   (lodivm g rem u x fx rt n mw)
    (magic1 n mw !u @ [m s add]
       (lomk g @ t (lomk g @ f
          (: bw (8 * wsize g)
             hi (fx + (mw = bw ? (lomulh g u t m x)
                         [['li t (u && m < 0 ? (m + (1 << mw)) m)] ['imul t t x] [(u ? 'shr 'sar) t mw]]))
             (back q a) (lork g 'imul q n + [['mov a x] ['sub a a q]])
             (? !u (: q (hi + (add ? [['add t t x]]) + (0 < s ? [['sar t s]]) + [['mov f x] ['sar f (bw - 1)] ['sub t t f]])
                      (rem ? [rt f (q + back t f)] [rt t q]))
                add (: q (hi + [['mov f x] ['sub f f t] ['shr f 1] ['add f f t]] + (0 < s ? [['shr f s]]))
                       (rem ? [rt t (q + back f t)] [rt f q]))
                (: q (hi + (0 < s ? [['shr t s]]))
                   (rem ? [rt f (q + back t f)] [rt t q])))))))
   ; (x >> n) | (x << (W - n)), either way round: one rotate -> a value | 'bad | 'no
   (lorot g env L R)
    (L @ ['bin o1 _ _]
          (R @ ['bin o2 _ _]
                (? (!(rot4? g) || !(elem o1 '(shl shr)) || !(elem o2 '(shl shr)) || o1 = o2) 'no
                   (: s (o1 = 'shr ? L R) l (o1 = 'shr ? R L) x <>>s cs <>>>s cl <>>>l
                      (!(<>>l = x) || !(rotp? x) ? 'no
                         (rotw g env x @
                            () 'no
                            w (: ks (rotk g cs) kl (rotk g cl) rt (w = 32 ? 'uint 'ulong)
                                 (? (charm? ks && charm? kl)
                                     (ks + kl = w && 0 < ks && ks < w ?
                                        (lox g env x @ [_ r fs] (lomk g @ d [rt d (fs + [['mov d r] [(w = 32 ? 'ror4 'ror) d ks]])]) 'bad 'bad)
                                        'no)
                                    (charm? ks || charm? kl) 'no
                                    (rotc? g w cl cs) (lorotv g env x w cs () rt)
                                    (rotc? g w cs cl) (lorotv g env x w cl 1 rt)
                                    'no))))))
                _ 'no)
         _ 'no)
   (lorotv g env x w c ng rt)
    (lox g env x @ 'bad 'bad
       [_ r fx] (lox g env c @ 'bad 'bad
          [_ k fk] (lomk g @ d [rt d (fx + fk + [['mov d r] ['mov 'r1 k]] + (ng ? [['neg 'r1]]) + [[(w = 32 ? 'rorv4 'rorv) d 'r1]])])))
   ; c ? a : b with no branch, its arms laid ahead of the compare: what cannot fault or be written by it -> a value | 'bad | 'no
   (lospec? g env e)
    (e @ ['var nm] (lovar g env nm @ (['v _ ty] && losc? ty && !(wval? g ty)) 1
                                     (['m _ ty] && losc? ty && !(wval? g ty)) 1
                                     _ ())
         ['num _] 1
         ['bin op a b] (!(elem op '(/ %)) && lospec? g env a && lospec? g env b)
         ['un _ a] (lospec? g env a)
         ['cast ty a] (!(flo? ty || wval? g ty) && lospec? g env a)
         ())
   ; what an arm costs every time it speculates: its operators
   (loops e)
    (e @ ['bin _ a b] (1 + loops a + loops b)
         ['un _ a] (1 + loops a)
         ['cast _ a] (loops a)
         0)
   (lowsel? g) (wasm? g && !(abl? g 'wsel))        ; wasm's select
   (losel g env c a b)
    (? (relish? c && a = ['num 1] && b = ['num 0]) (lox g env c)
       (relish? c && a = ['num 0] && b = ['num 1]) (lox g env ['un 'not c])
       !(x64? g || a64? g || lowsel? g) 'no
       (wrany? c || callish? c || two? (knum g c)) 'no
       (lominmax g env c a b @ 'no (losel1 g env c a b) v v))
   ; minsd and maxsd are x64's, fmin's NaN apart
   (lominmax g env c a b)
    (c @ (['bin op p q] && x64? g && elem op '(lt gt) && (a = p && b = q || a = q && b = p) && !(wrany? a || callish? a || wrany? b || callish? b))
          (lox g env a @ 'bad 'bad
             ([ta x fx] && ta = 'double)
              (lox g env b @ 'bad 'bad
                 ([tb y fy] && tb = 'double)
                  (lomkf g @ d ['double d (fx + fy + [['movapd d x] [(a = p ? (op @ 'lt 'minsd 'maxsd) (op @ 'lt 'maxsd 'minsd)) d y]])])
                 _ 'no)
             _ 'no)
         _ 'no)
   (losel1 g env c a b)
    (? !(lospec? g env a && lospec? g env b) 'no
       ; past two operators the branch, which runs one arm, wins
       (2 < loops a + loops b) 'no
       (lox g env a @ 'bad 'bad
          va (lox g env b @ 'bad 'bad
             vb (: xa (loui g env a va vb) xb (loui g env b vb va) ta (vty xa) tb (vty xb)
                   (? (lofl? ta || lofl? tb || !(losc? ta && losc? tb) || wval? g ta || wval? g tb) 'no
                      (: rt (? (ptr? ta && ptr? tb) (ptrjoin ta tb) (ptr? ta) ta (ptr? tb) tb (rbin g ta tb)) (z v w) (loz g (lotr g v rt) w)
                         L (nlab g ".lo")
                         (lobr g env c 1 L @ 'bad 'bad
                            fc (rev fc @ (['br cc L2] . u)
                                  (: bl (rev u)
                                     (L2 = L && lbmen fc L = 1 ?
                                        (z xa xb @ [_ x fx] (z xb xa @ [_ y fy] (lomk g @ d
                                           [rt d (fx + fy + [['mov d y]] + bl + [['cmov cc d x]])])))
                                        'no))
                                  _ 'no))))))))
   ; __builtin_expect's mark on an arm: tailarm leaves a hot one, lays a cold one past the function
   (lohint g t le)
    (t @ ('blk (('nop m) . _)) (elem m '(hot cold) ? (pin g m (le . g m))) _ ())
   ; -- binary operators over two values --
   (locmp? op) (elem op '(eq ne lt le gt ge))
   (lobin g op a b kb)
    (? (bad? a || bad? b) 'bad
       ; a literal multiplier sits on the right
       (op = '* && losc? (vty a) && (a @ ([_ t [['li t2 k]]] && t = t2) 1 0) && !(b @ ([_ t [['li t2 k]]] && t = t2) 1 0)) (lobin g op b a (kb @ ['b8 x y] ['b8 y x] _ ()))
       (cxl? (vty a) || cxl? (vty b)) (locxlbin g op a b)
       (gcplx? (vty a) || gcplx? (vty b)) (locxbin g op a b)
       (vty a = 'f128 || vty b = 'f128 || vty a = 'f64 || vty b = 'f64) (loqbin g op a b)
       (vty a = 'f80 || vty b = 'f80) ((ia32? g ? x9bin x8bin) g op a b)
       (wval? g (vty a) || wval? g (vty b)) ((lohk g 'wbin lowbin) g op a b kb)
       (lofl? (vty a) || lofl? (vty b)) (lobinf g op a b)
       (pair? g (vty a) || pair? g (vty b)) (lopbin g op a b kb)
       !(losc? (vty a) && losc? (vty b)) (lono g ['bin op (vty a) (vty b)])
       (: ta (vty a) tb (vty b)
          k8a (lob8? a || kb @ ['b8 x _] x _ ()) k8b (lob8? b || kb @ ['b8 _ y] y _ ())
          (? (locmp? op)
              (loz g a b @ [_ x fx] (loz g b a @ [_ y fy] (lomk g @ d
                 ['int d (fx + fy + [['cmp x y] ['set (scc op (cmpu g ta tb)) d]])])))
             (elem op '(shl shr)) (losh g op a b kb)
             (elem op '(+ -) && ptr? ta && ptr? tb)
              (op = '+ ? 'bad
                 (lostep g ta @ 'bad 'bad
                    sz (lomk g @ d
                          (: fs (vfs a + vfs b + [['mov d (vreg a)] ['sub d d (vreg b)]])
                             [(wty g) d (? (sz = 1) fs
                                         (sz & (sz - 1) = 0) (fs + [['sar d (lolog sz)]])
                                         (lomk g @ k (fs + [['li k sz] ['div d d k]])))]))))
             (elem op '(+ -) && (ptr? ta || op = '+ && ptr? tb))
              (: p (ptr? ta ? a b) i (ptr? ta ? b a)
                 (lostep g (vty p) @ 'bad 'bad
                    sz (lomk g @ s (lomk g @ d
                          [(vty p) d (vfs a + vfs b + (sz = 1 ? [['mov s (vreg i)]] (lork3 g 'imul s (vreg i) sz)) +
                                      [['mov d (vreg p)] [(irop op) d d s]])]))))
             ; a word by a zero-extended byte, or two, skips the products of a zero byte; a
             ; literal that rides as the immediate does better
             (tf g 'mul8 && op = '* && (k8a || k8b) && !(b @ ([_ t [['li t2 k]]] && t = t2 && imma g 'imul k) 1 0))
              (: x (k8b ? a b) y (k8b ? b a) nar (nar32 g op ta tb 1) rt (lonrw g op a b (rbin g ta tb))
                 (lomk g @ d [rt d (vfs a + vfs b + [['mov d (vreg x)] [(k8a && k8b ? 'imulbb 'imulb) d d (vreg y)]] + (nar ? [[nar d]]))]))
             (elem op '(+ - * & | ^))
              (: nar (nar32 g op ta tb 1) rt (lonrw g op a b (rbin g ta tb))
                 ; a literal right side rides as the immediate
                 (b @ ([_ t [['li t2 k]]] && t = t2 && imma g (irop op) k) (lomk g @ d [rt d (vfs a + [['mov d (vreg a)] [(irop op) d d k]] + (nar ? [[nar d]]))])
                      _ (lomk g @ d [rt d (vfs a + vfs b + [['mov d (vreg a)] [(irop op) d d (vreg b)]] + (nar ? [[nar d]]))])))
             (elem op '(/ %))
              (lodivk g op a b @ v (v != 'no ? v
              (: u (cmpu g ta tb) io (op = '/ ? (u ? 'udiv 'div) (u ? 'urem 'rem))
                 ; a remainder's scratch: x64's rax, else a register apart from both operands
                 (loz g a b @ [_ x fx] (loz g b a @ [_ y fy] (lomk g @ d (lomk g @ t
                    [(rbin g ta tb) d (fx + fy + [(io @ ('rem || 'urem) [io d x y (x86? g ? 'r0 t)] [io d x y])])])))))))
             (lono g ['bin op]))))
   ; a value an unsigned byte's
   (lou8? v) (v @ [ty _ _] (elem ty '(uchar cchar bool)) _ ())
   ; a value whose last form zero-extends a byte into it
   (lob8? v) (v @ [_ t fs] (rev fs @ (('zx1 . x . _) . _) (x = t) (('ldu1 . x . _) . _) (x = t) _ ()) _ ())
   ; a value's range: a lone literal its own, else its type's | ()
   (lorng g v) (v @ ([_ t [['li t2 k]]] && t = t2 && cint? k) [k k] [ty _ _] (irng g ty) _ ())
   ; a widened + - * whose operands' ranges keep it within int is an int, sign-extended already
   (lonrw g op a b rt)
    (: ra (lorng g a) rb (lorng g b)
       (? !(rt = 'long && two? ra && two? rb && elem op '(+ - *))  rt
          (: cs (op @ '+ [(<ra + <rb) (ra 1 + rb 1)] '- [(<ra - rb 1) (ra 1 - <rb)]
                      (map (x \ <x * <>x) [[<ra <rb] [<ra (rb 1)] [(ra 1) <rb] [(ra 1) (rb 1)]]))
             (-2147483648 <= foldl min <cs >cs && foldl max <cs >cs <= 2147483647 ? 'int rt))))
   ; the float lane: both sides to the wider of float and double, two-address
   (lobinf g op a b)
    (: ta (vty a) tb (vty b)
       ft (ta = 'double || tb = 'double ? 'double 'float)
       s (ft = 'float)
       (? !(losv? ta && losv? tb) (lono g ['bin op ta tb])
          (lotr g a ft @ [_ x fx]
             (lotr g b ft @ [_ y fy]
                (? (elem op '(+ - * /))
                    (lomkf g @ d [ft d (fx + fy + [['movapd d x]
                                                   [(op @ '+ (s ? 'addss 'addsd) '- (s ? 'subss 'subsd) '* (s ? 'mulss 'mulsd) (s ? 'divss 'divsd)) d y]])])
                   (locmp? op) (lofcmp g op s x y (fx + fy))
                   (lono g ['bin op ft]))))))
   ; x64's above and ae are false on a NaN: lt and le compare swapped, eq and ne carry parity
   (lofcmp g op s x y fs)
    (: uc (s ? 'ucomiss 'ucomisd)
       (op @ ('lt || 'le) (lomk g @ d ['int d (fs + [[uc y x] ['set (lofcc g (op = 'lt ? 'above 'ae)) d]])])
             ('gt || 'ge) (lomk g @ d ['int d (fs + [[uc x y] ['set (lofcc g (op = 'gt ? 'above 'ae)) d]])])
             _ (: a (lomk g) b (lomk g) d (lomk g)
                  ['int d (fs + [[uc x y]] + (op = 'eq ? [['set 'eq a] ['set 'np b] ['mov d a] ['and d d b]]
                                                          [['set 'ne a] ['set 'p b] ['mov d a] ['or d d b]]))])))
   (lolog n) (n <= 1 ? 0 (1 + lolog (n // 2)))
   ; a shift keeps the left type; x64's variable count rides r1
   (losh g op [ta ra fa] b kb)
    (: uL (usg? ta)
       u32 (op = 'shl && u32? g ta)
       ; gcc's signed << wraps in its type, -fwrapv or not, so an int's narrows again
       s32 (s32bin? g ta 'int || op = 'shl && !(iword? g) && s32? ta)
       ; a signed shift right keeps an int-ranged value in range
       rt (? (u32? g ta) 'uint s32 'int uL (uwty g) (op = 'shr && irfit? g ta 'int) 'int (wty g))
       iop (op = 'shl ? 'shl (uL ? 'shr 'sar))
       vop (op = 'shl ? 'shlv (uL ? 'shrv 'sarv))
       d (lomk g)
       nar (? u32 [['zx4 d]] (s32 && op = 'shl) [['sx4 d]] ())
       ; a literal count past the word (undefined, often in an arm never taken) as the machine's
       (kb @ [k] [rt d (fa + [['mov d ra] [iop d (k & 63)]] + nar)]
             [rt d (fa + vfs b + [['mov d ra] ['mov 'r1 (vreg b)] [vop d 'r1]] + nar)]))

   ; forms laid by thunks run in list order (argument order is unspecified, and they mint), the
   ; first 'bad the answer
   (loseq l) (foldl (a \ t \ (bad? a ? 'bad (t 0 @ 'bad 'bad fs (a + fs)))) () l)
   (lol x _) x

   ; a float's post step: the old value answers, the store takes it plus the step
   (lopostf g env l lb o step)
    (locp g o @ [ty t fo]
       (lox g env ['num step] @ 'bad 'bad
          kv (lobin g '+ [ty t ()] kv () @ 'bad 'bad
                nv (lost g lb nv @ [fs _] [ty t (lolvfs l + fo + fs)] 'bad))))

   ; -- branches: to L when e's truth is sense --
   ; the builtins a 32-bit target lowers here: the rest's snippets count on the 64-bit word
   lobi16 '("__builtin_expect" "__builtin_prefetch" "__builtin_trap" "__builtin_unreachable" "__builtin_avr_sei" "__builtin_avr_cli"
            "__builtin_bswap16" "__builtin_add_overflow" "__builtin_sub_overflow" "__builtin_mul_overflow"
            "__builtin_add_overflow_p" "__builtin_sub_overflow_p" "__builtin_mul_overflow_p"
            "__builtin_return_address" "__builtin_frame_address")
   ; avr's bit builtins call libgcc's helpers as avr-gcc does, which keep every register but their
   ; answers: name -> [helper words], the operand an int in r0, a long in r1:r0, a long long in r3..r0
   avbits '(("__builtin_popcount" __popcounthi2 1) ("__builtin_popcountl" __popcountsi2 2) ("__builtin_popcountll" __popcountdi2 4)
            ("__builtin_clz" __clzhi2 1) ("__builtin_clzl" __clzsi2 2) ("__builtin_clzll" __clzdi2 4)
            ("__builtin_ctz" __ctzhi2 1) ("__builtin_ctzl" __ctzsi2 2) ("__builtin_ctzll" __ctzdi2 4)
            ("__builtin_ffs" __ffshi2 1) ("__builtin_ffsl" __ffssi2 2) ("__builtin_ffsll" __ffsdi2 4)
            ("__builtin_bswap32" __bswapsi2 2) ("__builtin_bswap64" __bswapdi2 4))
   (avbit nm) (filter (e \ <e = nm) avbits @ ((_ . r) . _) r _ ())
   ; ..laid: a swap answers its operand's width, the rest an int in r0
   (lobav g env [h k] as)
    (lox g env <as @ 'bad 'bad
       v (lotr g v (k @ 1 'uint 2 'ulong 'ullong) @ 'bad 'bad
            [ty r fs]
             (: rs (k @ 1 '(r0) 2 '(r1 r0) (lokr g))
                os (elem h '(__bswapsi2 __bswapdi2) ? rs '(r0))
                ds (map (_ \ lomk g) os)
                b (fs + lowmv rs (k = 1 ? [r] r) + [['fix rs os [['call h]]]] + lowmv ds os)
                (#os = 1 ? ['int <ds b] [ty ds b]))))
   lobi32 '("__builtin_expect" "__builtin_prefetch" "__builtin_inf" "__builtin_nan" "__builtin_nanf"
            "__builtin_trap" "__builtin_unreachable" "__builtin_return_address" "__builtin_frame_address"
            "__builtin_clz" "__builtin_clzl" "__builtin_clzll" "__builtin_ctz" "__builtin_ctzl" "__builtin_ctzll"
            "__builtin_bswap16" "__builtin_bswap32" "__builtin_bswap64" "__builtin_isinf" "__builtin_alloca"
            "__builtin_popcount" "__builtin_popcountl" "__builtin_popcountll" "__builtin_ffs" "__builtin_ffsl" "__builtin_ffsll"
            "__builtin_add_overflow" "__builtin_sub_overflow" "__builtin_mul_overflow"
            "__builtin_add_overflow_p" "__builtin_sub_overflow_p" "__builtin_mul_overflow_p")
   (lopr? g a b) (losc? (vty a) && losc? (vty b) && (pair? g (vty a) || pair? g (vty b)) && !(wval? g (vty a) || wval? g (vty b)))
   (lobr g env e sense L)
    (: (br x s L2 _) (lobr g env x s L2)
       ; a constant condition: the jump or nothing, so no edge leaves that never runs
       (knum g e @ ((k . _) && cint? k) ((k != 0) = (sense != 0) ? [['jmp L]])
          _ (e @ ['land a b]
             (sense ? (nlab g ".lo" @ k (loseq [(br a 0 k) (br b 1 L) (lol [['label k]])]))
                (loseq [(br a 0 L) (br b 0 L)]))
            ['lor a b]
             (sense ? (loseq [(br a 1 L) (br b 1 L)])
                (nlab g ".lo" @ k (loseq [(br a 1 k) (br b 0 L) (lol [['label k]])])))
            ['un 'not x] (lobr g env x (sense ? 0 1) L)
            ; a hint is its first argument's test
            ('call ('var "__builtin_expect") (x . _)) (lobr g env x sense L)
            (['bin op a b] && locmp? op)
             (lox g env a @ 'bad 'bad
                va0 (lox g env b @ 'bad 'bad
                      vb0 (: va (loui g env a va0 vb0) vb (loui g env b vb0 va0)
                            (? ((lofl? (vty va) || lofl? (vty vb)) && losv? (vty va) && losv? (vty vb))
                             (lofbr g op va vb sense L)
                            (lopr? g va vb)
                             (lop g va @ [fa al ah] (lop g vb @ [fb bl bh]
                                (lopcc g (sense ? op (negrel op)) (cmpu g (vty va) (vty vb)) al ah bl bh (fa + fb) @ [cc ff] (fa + fb + ff + [['br cc L]]))))
                            (!(losc? (vty va) && losc? (vty vb)) || wval? g (vty va) || wval? g (vty vb))
                             (lobin g op va vb () @ [_ d fs] (lobrset fs d sense L) 'bad)
                            (loz g va vb @ [_ x fx] (loz g vb va @ [_ y fy]
                               (fx + fy + [['cmp x y] ['br (scc (sense ? op (negrel op)) (cmpu g (vty va) (vty vb))) L]])))))))
            ; a pair's or a wide integer's parts or'd and branched on, no truth laid between
            (lox g env e @ ([ty r fs] && (pair? g ty || wval? g ty && losc? ty))
                            (: nz (filter (x \ lolit fs x != 0) r)   ; a word known 0 says nothing
                               (? !(two? nz) (sense ? fs (fs + [['jmp L]]))
                                  (lomk g @ d (fs + [['mov d <nz]] + map (x \ ['or d d x]) >nz + [['cmp d 0] ['br (sense ? 'ne 'eq) L]]))))
                           ([ty r fs] && losc? ty && !(wval? g ty)) (fs + [['cmp r 0] ['br (sense ? 'ne 'eq) L]])
                           ([ty r fs] && lofl? ty) (lomkf g @ z (lofbr g 'ne [ty r fs] [ty z (lofz g z ty)] sense L))
                           ([ty r fs] && (wval? g ty || x9? g ty)) (lotest g [ty r fs] @ [_ d f2] (f2 + [['cmp d 0] ['br (sense ? 'ne 'eq) L]]))
                           'bad))))

   ; a float compare straight into its branch: above and ae are false on a NaN, so lt and le
   ; compare swapped, and the sense flipped takes be and below. a NaN is ne: parity jumps with
   ; ne, and steps over eq
   (lofbr g op va vb sense L)
    (: ft (vty va = 'double || vty vb = 'double ? 'double 'float)
       uc (ft = 'float ? 'ucomiss 'ucomisd)
       (lotr g va ft @ [_ x fx]
          (lotr g vb ft @ [_ y fy]
             ; a64's fcmp answers unordered as ne: no parity there
             (? (elem op '(eq ne))
                 (? !(x86? g) (fx + fy + [[uc x y] ['br ((op = 'ne) = (sense != 0) ? 'ne 'eq) L]])
                    ((op = 'ne) = (sense != 0)) (fx + fy + [[uc x y] ['br 'ne L] ['br 'p L]])
                    (nlab g ".lo" @ k (fx + fy + [[uc x y] ['br 'p k] ['br 'eq L] ['label k]])))
                (fx + fy + [(elem op '(lt le) ? [uc y x] [uc x y])
                            ['br (lofcc g (op @ ('lt || 'gt) (sense ? 'above 'be) _ (sense ? 'ae 'below))) L]]))
             _ 'bad)
          _ 'bad))

   ; -- expressions -> (ty vreg forms) | 'bad --
   ; what the 32-bit targets take yet: no wide or complex value, and a pair's two registers
   (lox g env e)
    (lox0 g env e @ ((ty . _) && no128? g && d128? ty && !(lo128? g)) (lono g ['wide ty])
                    ((ty . r . _) && pair? g ty && !(two? r)) (lono g ['pairleak ty])
                    ((ty . _) && tf g 'nocplx && (gcplx? ty || cxl? ty)) (lono g [(g 'tgt) ty])
                    v v)
   ; a tree of double literals, which folds as the runtime would answer: a float inside rounds first
   (lokd? e) (e @ ['flo _] 1 ['un 'neg x] (lokd? x) ['bin op a b] (elem op '(+ - * /) && (lokd? a ? lokn? b (lokq? a && lokd? b))) ['cast 'double x] (lokn? x) 0)
   (lokn? e) (e @ ['num _] 1 (['cast ty x] && ity? ty) (lokn? x) (lokd? e))   ; a propagated local arrives cast
   ; a file-scope integer of more than a word, no block's name, not volatile -> [label type] | ()
   (lonw g env nm)
    (assoc nm env @ (_ . _) ()
       _ (lovar g env nm @ (['g lbl ty0] && ity? ty0 && (wval? g ty0 || pair? g ty0) && peep (g 'gqs) nm 0 & 2 = 0) [lbl ty0] _ ()))
   (lokq? e) (e @ ['num _] 1 (['cast ty x] && ity? ty) (lokq? x) 0)   ; an integer literal, cast or not
   (lox0 g env e)
    (e @ () ['void () ()]
         ['lov v] v                                 ; a value already lowered
         ((('bin || 'un) . _) && lokd? e && gem? (lofold g e)) (lox g env ['flo (lofold g e)])
         (['cast 'float x] && <x != 'flo && lokd? x && gem? (lofold g x)) (lox g env ['cast 'float ['flo (lofold g x)]])
         ; a word or less read off a file-scope integer past a word, not volatile: its low word's load alone
         ((['cast ty ['var nm]] && ity? ty && !(wval? g ty || pair? g ty)) && two? (lonw g env nm))
          (lonw g env nm @ [lbl ty0]
             (lomk g @ t (lox g env ['cast ty ['lov (loload g [(wty g) t (lola g t lbl)] (wty g) (mp? g ? (tsz g ty0 - wsize g) 0))]])))
         ; a shift, product or quotient of two integer literals: its value, never a helper's call
         ((['bin op a b] && elem op '(shl shr * / %) && lokq? a && lokq? b) && (cfty (gtm g) e @ [v ty] (cint? v && ity? ty) _ ()))
          (cfty (gtm g) e @ [v ty] (lox g env ['cast ty ['num v]]))
         ; a 16-bit int: past it a long's pair, past that long long's four words
         (['num v] && i16? g && !(-32768 <= v && v <= 32767))
          (? (-2147483648 <= v && v <= 4294967295)
              ((v < 0 ? (v + 4294967296) v) @ u (lomk g @ l (lomk g @ h [(2147483647 < v ? 'ulong 'long) [l h] [['li l (u % 65536)] ['li h (u // 65536)]]])))
             (-9223372036854775808 <= v && v <= 18446744073709551615)
              (u64 v @ u (lomkw g @ ws [(v < 0 || v <= 9223372036854775807 ? 'llong 'ullong) ws (map (k \ ['li (ws k) (u // ([1 65536 4294967296 281474976710656] k) % 65536)]) ^4)]))
             (lono g [(g 'tgt) 'llong]))
         (['num v] && ilp32? g && 2147483647 < v && v <= 4294967295) (lomk g @ t ['ulong t [['li t v]]])
         (['num v] && ilp32? g && !(-2147483648 <= v && v <= 2147483647) && -9223372036854775808 <= v <= 18446744073709551615)
          (u64 v @ u (lomk g @ l (lomk g @ h [(v < 0 ? 'llong 'ullong) [l h] [['li l (u % 4294967296)] ['li h (u // 4294967296)]]])))
         ['num v]
          (? (-9223372036854775808 <= v && v <= 18446744073709551615) (lomk g @ t [(numty v) t [['li t v]]])
             ; past the word: the wide value, split by // and % (a big has no bitwise ops)
             ((v < 0 ? (v + 64 2 * 64 2) v) % (64 2 * 64 2) @ u
                (: b (t32w? g ? 4294967296 18446744073709551616)
                   (cut n w) (n = 0 ? () ((w % b) . cut (n - 1) (w // b)))
                   (lomkw g @ ws (cut #ws u @ ks ['u128 ws (map (k \ ['li (ws k) (ks k)]) ^#ws)])))))
         ; sizeof a VLA local: its stashed bytes; a VLA type: its dim times its row
         ['szof e2]
          (lopeek g env e2 @
             ('varr . _ . _ . k . _) (g 'vslots k @ [_ so] (lomk g @ t [(uwty g) t [['ld t 'r4 so]]]) _ (lono g 'vla))
             ('varr . el . n . _) (lox g env ['cast (uwty g) ['bin '* ['cast (wty g) n] ['num (tsz g el)]]])
             'bad 'bad
             ty (lomk g @ t [(uwty g) t [['li t (tsz g ty)]]]))
         ; gcc's &&L
         ['laddr nm] (wasm? g ? (lomk g @ t [['ptr 'void] t [['li t (lolix g nm)]]]) (lomk g @ t [['ptr 'void] t [[(tf g 'codela) t (name "\(g 'fn).\(nm)")]]]))
         ; a binary128, x87 or avr binary64 constant: its words
         ((('fq || 'cast || 'un || 'bin) . _) && qty? e && qfold (gtm g) (gldk g) e != 'bad)
          (qlay (gldk g) (qfold (gtm g) (gldk g) e) @ b
             (? (ia32? g)
                 (x9tmp g (d \ fd \ (lomk g @ k ['f80 d (fd + catmap (i \ [['li k (b >> 32 * i & 4294967295)] ['st d (4 * i) k]]) ^3)])))
                (: w (8 * lowd g) (lomkv g (gldk g) @ ws [(gldk g) ws (map (i \ ['li (ws i) ((b >> (w * i)) & ((1 << w) - 1))]) ^#ws)]))))
         ['flo v] (lomkf g @ w
                    (lofc g v ['double w (? (x64? g && fsel? g) [['ldsdl w (dblab g v)]]
                                  ((a64? g || rv64? g) && fsel? g) (lomk g @ t [['la t (dblab g v)] ['ldsd w t 0]])
                                  (lobits g w (dsgl? g ? (fbits32 v) (fbits v))))]))
         ['str s]
          (nlab g ".S" @ lbl
             (pin g 'strs ([lbl s] . g 'strs),
              lomk g @ t [['ptr (gchar g)] t [['la t lbl]]]))
         ['var nm]
          (lovar g env nm @ 'bad (g 'fns nm ? (lofna g nm) (lono g ['var nm]))
                            _ (lorv g (lolv g env e)))
         (['deref _] || ['dot _ _] || ['clit _ _] || ['clit _ _ _]) (lorv g (lolv g env e))
         (['addr ['var nm]] && bad? (lovar g env nm) && g 'fns nm) (lofna g nm)
         ['addr lv]
          (lolv g env lv @ (('a || 'u) . [_ r fs] . ty . off . _) (lomk g @ t (loesc g r, [['ptr ty] t (fs + [['lea t r off]])])) 'bad)
         ['asn dst rhs]
          (lolv g env dst @ 'bad 'bad
             l (lox g env rhs @ 'bad 'bad
                  v (lost g (lolvbare l) v @ [fs [ty r _]] [ty r (lolvfs l + fs)] 'bad)))
         (['post dst step] && charm? step)
          (lolv g env dst @ 'bad 'bad
             l (: lb (lolvbare l)
                  (lorv g lb @ 'bad 'bad
                     o (: ty (vty o)
                          (? (x9? g ty)
                              ; x87's in memory: the old temp answers, a new one stored
                              (o @ ([_ a _] && (step = 1 || step = -1))
                                    (lomk g @ t (x9bin g (step = 1 ? '+ '-) o ['int t [['li t 1]]] @ 'bad 'bad
                                       n (lost g lb n @ [fs _] [ty a (lolvfs l + fs)] 'bad)))
                                   _ (lono g ['post ty]))
                             (wval? g ty)
                              ; the pair steps by one in the kit, the old answers
                              (o @ ([_ ws fo] && (step = 1 || step = -1))
                                    (lomkw g @ ov
                                       ((fo + lowmv ov ws) @ f2
                                          ((? (ty = 'f128 || ty = 'f64) (lomk g @ t (loqbin g (step = 1 ? '+ '-) [ty ws f2] ['int t [['li t 1]]]))
                                              (ty = 'f80) (lomk g @ t (x8bin g (step = 1 ? '+ '-) [ty ws f2] ['int t [['li t 1]]]))
                                              (rv64? g) (lomk g @ t (lowbin g (step = 1 ? '+ '-) [ty ws f2] ['long t [['li t 1]]] ()))
                                              (lohk g 'wbin ()) (lomk g @ t ((lohk g 'wbin ()) g (step = 1 ? '+ '-) [ty ws f2] ['int t [['li t 1]]] ()))
                                             (lokit g ty f2 (lowin g ws) (lokr g) (lokr g) [[(step = 1 ? 'inc128 'dec128)]])) @
                                             n (lost g lb n @ [fs _] [ty ov (lolvfs l + fs)] 'bad))))
                                   _ (lono g ['post ty]))
                             (lofl? ty || pair? g ty) (lopostf g env l lb o step)
                             (lostep g (ptr? ty ? ty ['ptr 'void]) @ 'bad 'bad
                             sz (locp g o @ [_ t fo] (lomk g @ n
                                   (lost g lb [(ptr? ty ? ty (rbin g ty 'int)) n ([['mov n t]] + lork g 'add n (step * sz) + (s32bin? g ty 'int ? [['sx4 n]]))] @
                                      [fs _] [ty t (lolvfs l + fo + fs)] 'bad)))))))))
         ['rmw op dst rhs]
          (lolv g env dst @ 'bad 'bad
             l (: lb (lolvbare l)
                  vo (lorv g lb) vr (lox g env rhs)
                  (lobin g op vo (elem op '(shl shr) ? vr (loui g env rhs vr vo)) (elem op '(shl shr) ? (lok g rhs)) @ 'bad 'bad
                     r (lost g lb r @ [fs [ty x _]] [ty x (lolvfs l + fs)] 'bad))))
         ['cast 'void x] (lox g env x @ [_ _ fs] ['void () fs] 'bad)
         ; a function type's value is its address, a function's own type standing
         ['cast ('fn . ft) x]
          (lox g env x @ ([vt r fs] && ptr? vt) [(vt @ ('ptr . ('fn . _) . _) vt _ ['ptr ('fn . ft)]) r fs]
                         v v)
         ['cast 'float ['flo v]] (lomk g @ t (lomkf g @ w (lofc g v ['float w (fpair? g ? (lobits g w (fbits32 v)) [['li t (fbits32 v)] ['movdxr w t]])])))
         ; a float of a wide constant, folded exactly; peeked only once it folds, as a peek lowers
         ; x and nested casts would repeat it at every level. one that does not fold is the last arm's
         (['cast ty x] && lofl? ty && cint? (cfold tm-lp64 x) && wval? g (lopeek g env x))
          (lox g env ['cast ty ['flo (0.0 + cfold tm-lp64 x)]])
         ; an integer of a constant float: folded as a constant context folds it, no float laid.
         ; the operand is known float by the folds, never by lowering it, which nested casts
         ; would repeat at every level
         (['cast ty x] && ity? ty && !(wval? g ty) && !(cint? (cfold (gtm g) x)) && fcfold (gtm g) x != 'bad
          && cint? (cfold (gtm g) e))
          (lox g env ['cast ty ['num (cfold (gtm g) e)]])
         ; gcc's cast to a union: the member of the operand's type takes it
         (['cast ty x] && stru? ty && !(gcplx? ty) && lounm g ty (lopeek g env x) != ())
          (lox g env ['clit ty ['init [['dfield (lounm g ty (lopeek g env x)) x]]]])
         ['cast ty x]
          (lox g env x @ ([vt r fs] && (pair? g ty || pair? g vt) && losv? ty && losv? vt) (lotr g [vt r fs] ty)
                         ([vt r fs] && (cxl? ty || cxl? vt)) (lotr g [vt r fs] ty)
                         ([vt r fs] && (gcplx? ty || gcplx? vt) && (losv? ty || gcplx? ty)) (lotr g [vt r fs] ty)
                         ([vt r fs] && (wval? g ty || wval? g vt) && (losv? ty || wval? g ty) && (losv? vt || wval? g vt)) (lotr g [vt r fs] ty)
                         ([vt r fs] && (x9? g ty || x9? g vt) && (losv? ty || x9? g ty) && (losv? vt || x9? g vt)) (lotr g [vt r fs] ty)
                         ([vt r fs] && losc? ty && losc? vt)
                          (two? (cvt g ty r) ? (locp g [vt r fs] @ [_ t f2] [ty t (f2 + cvt g ty t)]) [ty r fs])
                         ([vt r fs] && losv? ty && losv? vt) (lotr g [vt r fs] ty)
                         ; gcc's cast of a struct to its own type
                         ([vt r fs] && stru? ty && stru? vt && tsz g ty = tsz g vt) [ty r fs]
                         'bad 'bad
                         v (lono g ['cast (vty v) ty]))
         ; -1 and ~0 are literals, typed as C reads them
         (['un _ _] && two? (litv e)) (lox g env ['num <(litv e)])
         ['un 'not x]
          (lox g env x @ ([ty r fs] && pair? g ty) (lotest g [ty r fs] @ [_ t f2] (lomk g @ d ['int d (f2 + [['cmp t 0] ['set 'eq d]])]))
                         ([ty r fs] && losc? ty && !(wval? g ty)) (lomk g @ d ['int d (fs + [['cmp r 0] ['set 'eq d]])])
                         ([ty r fs] && (lofl? ty || wval? g ty || x9? g ty)) (lotest g [ty r fs] @ [_ t f2] (lomk g @ d ['int d (f2 + [['cmp t 0] ['set 'eq d]])]))
                         'bad)
         ; a float literal's negation is its image with the sign flipped
         ['un 'neg ['cast 'float ['flo v]]] (lomk g @ t (lomkf g @ w ['float w (fpair? g ? (lobits g w (fbits32 v ^ 2147483648)) [['li t (fbits32 v ^ 2147483648)] ['movdxr w t]])]))
         (['un op x] && elem op '(neg bnot))
          (lox g env x @ ([ty [l h] fs] && pair? g ty)
                          (lomk g @ l2 (lomk g @ h2
                             ; avr negates as the complement plus one
                             [ty [l2 h2] (fs + (op = 'neg && !(tf g 'subk) ? (lomk g @ z ([['li z 0]] + lopcy g 'subs 'sbc l2 h2 z z l h))
                                                  ([['mov l2 l] ['not l2] ['mov h2 h] ['not h2]] + (op = 'neg ? [['adds l2 l2 1] ['adc h2 h2 0]]))))]))
                         ([ty r fs] && gcplx? ty && op = 'neg) (locxneg g [ty r fs])
                         ([ty r fs] && cxl? ty && op = 'neg) (locxlneg g [ty r fs])
                         ; x87's sign in memory: a copy, its top word's bit 15 flipped
                         ([ty a fs] && x9? g ty && op = 'neg)
                          (x9tmp g (d \ fd \ (lomk g @ k (lomk g @ m ['f80 d (fs + fd + x9cp g a d + [['ld k d 8] ['li m 32768] ['xor k k m] ['st d 8 k]])]))))
                         ; binary128's sign is its high word's top bit
                         ([ty [l h] fs] && (ty = 'f128 || ty = 'f80) && op = 'neg)
                          (lomk g @ l2 (lomk g @ h2 (lomk g @ k
                             [ty [l2 h2] (fs + [['mov l2 l] ['mov h2 h] ['li k (ty = 'f80 ? 32768 -9223372036854775808)] ['xor h2 h2 k]])])))
                         ; avr's binary64's sign, and rv32's binary128's, is its top word's top bit
                         ([ty ws fs] && (ty = 'f64 || ty = 'f128) && op = 'neg)
                          (lomkw g @ ds (lomk g @ k [ty ds (fs + map (i \ ['mov (ds i) (ws i)]) ^4 + [['li k (ty = 'f64 ? 32768 -2147483648)] ['xor (ds 3) (ds 3) k]])]))
                         ([ty ws fs] && wval? g ty)
                          (op = 'neg ? (? (rv64? g) (lomk g @ t (lowbin g '- ['long t [['li t 0]]] [ty ws fs] () @ [_ d f2] [ty d f2]))
                                          (lohk g 'wbin ()) (lomk g @ t ((lohk g 'wbin ()) g '- [ty (map (_ \ t) ws) [['li t 0]]] [ty ws fs] ()))
                                          (lokit g ty fs (lowin g ws) (lokr g) (lokr g) '((n128))))
                             (lomkw g @ ds [ty ds (fs + catmap (k \ [['mov (ds k) (ws k)] ['not (ds k)]]) ^#ds)]))
                         ([ty r fs] && losc? ty)
             (: uty (usg? ty && !(elem ty '(uchar cchar ushort)) || ty = 'ushort && i16? g)   ; avr's ushort promotes to uint
                ty' (ty = 'ushort && i16? g ? 'uint ty)
                sty (op = 'neg && !uty && s32bin? g ty' 'int)
                (locp g [ty' r fs] @ [_ d f2]
                   [(? uty ty' sty 'int (wty g)) d
                    (f2 + [[(op = 'neg ? 'neg 'not) d]] + (? uty (ty' = 'uint && !(i16? g) ? [['zx4 d]] ()) sty [['sx4 d]] ()))]))
             ; a float's sign flips through the gp file
             ([ty r fs] && h16? ty && op = 'neg) (lotr g [ty r fs] 'float @ [_ x f2] (lomkf g @ d ['float d (f2 + lofneg g 'float d x)]))
             ([ty r fs] && lofl? ty && op = 'neg)
              (lomkf g @ d [ty d (fs + lofneg g ty d r)])
             'bad)
         ['comma a b] (lox g env a @ [_ _ fa] (lox g env b @ [t r fb] [t r (fa + fb)] 'bad) 'bad)
         ; a statement expression: its items, then the value in the env they end on
         ; a lowering's own statement expression: the names its body takes the address of stay in memory
         ['sexpr items ve _]
          (pin g 'lotk (lotaken [items ve] (g 'lotk)), loitems2 g env items @
             [fs e2] (ve @ () ['void () fs] _ (lox g e2 ve @ [t r f2] [t r (fs + f2)] 'bad))
             'bad)
         (('land || 'lor) . _)
          (nlab g ".lo" @ lf (nlab g ".lo" @ ld (lomk g @ d
             (lobr g env e 0 lf @ 'bad 'bad
                f ['int d (f + [['li d 1] ['jmp ld] ['label lf] ['li d 0] ['label ld]])]))))
         ['cond c a b]
          ((fsel? g || lowsel? g ? (losel g env c a b) 'no) @ sel (sel != 'no ? sel
          ; arms a select would run but for their cost: no guess which is colder, so tailarm leaves the else
          (nlab g ".lo" @ le ((fsel? g && lospec? g env a && lospec? g env b ? (pin g 'hot (le . g 'hot))), nlab g ".lo" @ ld
             (lobr g env c 0 le @ 'bad 'bad
                fc (lox g env a @ 'bad 'bad
                      va (lox g env b @ 'bad 'bad
                            vb (? (vty va = 'void || vty vb = 'void)
                                   ['void () (fc + vfs va + [['jmp ld] ['label le]] + vfs vb + [['label ld]])]
                                  ; two structs: the chosen one's address
                                  (stru? (vty va) && stru? (vty vb))
                                   (tsz g (vty va) != tsz g (vty vb) ? (lono g ['cond (vty va) (vty vb)])
                                      (lomk g @ d [(vty va) d (fc + vfs va + [['mov d (vreg va)] ['jmp ld] ['label le]] +
                                                               vfs vb + [['mov d (vreg vb)] ['label ld]])]))
                                  ; x87's in memory: the chosen temp's address
                                  (x9? g (vty va) || x9? g (vty vb))
                                   (x9v g va (x \ fx \ x9v g vb (y \ fy \ (lomk g @ d
                                      ['f80 d (fc + fx + [['mov d x] ['jmp ld] ['label le]] + fy + [['mov d y] ['label ld]])]))))
                                  ; a wide side: both wide, each part joined
                                  (wval? g (vty va) || wval? g (vty vb))
                                   (: rt (wbin (vty va) (vty vb))
                                      (lotr g va rt @ [_ xs fx]
                                         (lotr g vb rt @ [_ ys fy]
                                            (lomkw g @ ds
                                               [rt ds (fc + fx + lowmv ds xs + [['jmp ld] ['label le]] +
                                                       fy + lowmv ds ys + [['label ld]])])
                                            _ 'bad)
                                         _ 'bad))
                                  !(losv? (vty va) && losv? (vty vb)) (lono g ['cond (vty va) (vty vb)])
                                  (: xa (loui g env a va vb) xb (loui g env b vb va) ta (vty xa) tb (vty xb)
                                     fl (lofl? ta || lofl? tb)
                                     rt (? (ptr? ta && ptr? tb) (ptrjoin ta tb) (ptr? ta) ta (ptr? tb) tb fl (? (h16? ta && ta = tb) ta (ta = 'double || tb = 'double) 'double 'float) (rbin g ta tb))
                                     (z v w) (fl ? (lotr g v rt) (loz g (lotr g v rt) w))
                                     (z xa xb @ [_ x fx] (z xb xa @ [_ y fy] (lomkv g rt @ d
                                        [rt d (fc + fx + lomvs d x + [['jmp ld] ['label le]] + fy + lomvs d y + [['label ld]])]))))))))))))
         ['bin op a b]
          (: kb (elem op '(shl shr) ? (lok g b))
             gz (op = '| ? (gather g env e))
             ro (op = '| && !gz ? (lorot g env a b) 'no)
             (? gz (lox g env gz) (ro != 'no) ro
             (: va (lox g env a)
             vb (two? kb ? ['int () ()] (lox g env b))
             sh (elem op '(shl shr)) va2 (sh ? va (loui g env a va vb)) vb2 (sh ? vb (loui g env b vb va))
                ; avr's multiply hears which operands were bytes before they widened
                (lovstep g op a b va2 vb2 @ () (lobin g op va2 vb2 (tf g 'mul8 && op = '* ? ['b8 (lou8? va) (lou8? vb)] kb)) x (lox g env x)))))
         ; a64 walks the lines; elsewhere the args for their effects alone
         ['call ['var "__builtin___clear_cache"] as]
          (a64? g && #as = 2 ?
             (lox g env <as @ 'bad 'bad [_ a fa]
                (lox g env <>as @ 'bad 'bad [_ b fb]
                   ['void () (fa + fb + [['mov 'r0 a] ['mov 'r1 b] ['fix '(r0 r1) '(r2 r3 r9) (a64flush g)]])]))
             (loseq (map (x \ (lox g env x @ [_ _ fs] (lol fs) _ (lol 'bad))) as) @ 'bad 'bad fs ['void () fs]))
         ['call fh as] (lomem g env fh as @ 'no (locall g env fh as) v v)
         ; the va_list's fields, as cgexpr's SysV arms lay them
         ['vastart ap]
          (lox g env ap @ [_ p fs]
             (lomk g @ t (pin g 'fesc 1,
                (: ngp (peep g 'vagp 0) nfp (peep g 'vaxmm 0) nov (peep g 'vaov 0) rsa (peep g 'rsa 0)
                   ['void () (fs + (? (tf g 'vaptr) [['lea t 'r4 (ovb g + nov)] ['st p 0 t]]
                      (aa32? g || mp? g) [['lea t 'r4 (ngp < 4 ? (ovb g + 4 * ngp) (ovb g + 16 + nov))] ['st p 0 t]]   ; mips: a0-a3 in the caller's home words
                      (a64? g)
                      ; AAPCS64: __stack past the named overflow, each top past its file's saves, each offs
                      ; the unnamed registers' bytes below it
                      [['lea t 'r4 (ovb g + 8 * nov)] ['st p 0 t] ['lea t 'r4 (rsa + 64)] ['st p 8 t]
                       ['lea t 'r4 (rsa + 192)] ['st p 16 t] ['li t (0 - 8 * (8 - ngp))] ['st4 p 24 t]
                       ['li t (nofp? g ? 0 (0 - 16 * (8 - nfp)))] ['st4 p 28 t]]
                      ; xtensa, as gcc: the six saves, __va_stk 32 bytes below the first stack word, the index
                      ; past the named words, or past 32 and the named stack once the registers are spent
                      (xt? g) [['lea t 'r4 (ovb g + vab g)] ['st p 4 t] ['lea t 'r4 (ovb g)] ['st p 0 t]
                               ['li t (ngp < 6 ? (4 * ngp) (32 + nov))] ['st p 8 t]]
                      ; the eight-word block holds the argument registers at its top (ngp is the named count here)
                      (w32s? g) (#(argr g) @ k [['lea t 'r4 (ngp < k ? (ovb g + 4 * (8 - k) + 4 * ngp) (ovb g + 32 + nov))] ['st p 0 t]])
                      (rv64? g) [['lea t 'r4 (ovb g + 8 * ngp + 8 * nov)] ['st p 0 t]]   ; riscv: past the named words
                      [['li t (8 * ngp)] ['st4 p 0 t] ['li t (48 + 16 * nfp)] ['st4 p 4 t]
                       ['lea t 'r4 (16 + 8 * nov)] ['st p 8 t] ['lea t 'r4 rsa] ['st p 16 t]]))])))
             'bad)
         ; va_end lays nothing, but its operand's side effects stand
         ['vaend ap] (lox g env ap @ [_ _ fs] ['void () fs] 'bad)
         ['vaarg ap ty]
          (? (a64? g) (lox g env ap @ [_ p fs] (lovaarg64 g p fs ty) 'bad)
             (rv64? g) (lox g env ap @ [_ p fs] (lovaargrv g p fs ty) 'bad)
             (x64? g) (lox g env ap @ ([t _ _] && ptr? t && qbare <>t = 'char) (lomsva g env ap ty) [_ p fs] (lovaarg g p fs ty) 'bad)
             (lo32? g) (lox g env ap @ [_ p fs] (lo32vaarg g p fs ty) 'bad)
             (lono g 'vaarg))
         (lono g ['expr <e]))

   ; win64's va_arg: __builtin_ms_va_list a char * at the next slot, a by-reference kind through its word
   (lomsva g env ap ty)
    (lox g env ['addr ap] @ 'bad 'bad [_ q fs]
       (lomk g @ p (lomk g @ n
          ((: f2 (fs + [['ld p q 0] ['add n p 8] ['st q 0 n]])
              (lomsref? g ty ? (lomk g @ a [a (f2 + [['ld a p 0]])]) [p f2])) @ [a f2]
           (stru? ty ? [ty a f2] (loload g [ty a f2] ty 0))))))
   ; va_arg off the list at p: the old walk, the list in r0 and the fetch address out of r2,
   ; renamed; a struct's value is that address
   (lovaarg g p fs ty)
    (: lov (nlab g ".vo") ld (nlab g ".vd")
       fl (lofl? ty) foff (fl ? 4 0) lim (fl ? 176 48) step (fl ? 16 8)
       ovs (n8 \ ['(ld r2 r0 8) '(mov r3 r2) ['add 'r3 'r3 n8] '(st r0 8 r3)])
       walk ([['ld4 'r1 'r0 foff] ['cmp 'r1 lim] ['br 'ge lov] '(ld r2 r0 16) '(add r2 r2 r1)
              ['add 'r1 'r1 step] ['st4 'r0 foff 'r1] ['jmp ld] ['label lov]] + ovs 8 + [['label ld]])
       (at w) (loren2 g [['r0 p]] 'r2 (wty g) w @ [_ a f2] [a (fs + f2)])
       ; the overflow area rounded to 16 first for a 16-aligned value
       (ov16 n8) (ova 16 n8)
       (ova a n8) [['ld 'r2 'r0 8] ['add 'r2 'r2 (a - 1)] ['li 'r3 (0 - a)] ['and 'r2 'r2 'r3]
                   '(mov r3 r2) ['add 'r3 'r3 n8] '(st r0 8 r3)]
       ; a value of ni gp and ns sse eightbytes: the whole of it from the overflow area unless both files
       ; hold their share, else each piece copied from its own save (gp 8 apart, sse 16) into a frame slot
       (split ps)
        (: ip (filter (c \ <c = 'int) ps) sp (filter (c \ <c = 'sse) ps) ni #ip ns #sp tm (ntmp g ty)
           (cp off k step0 pcs) (k = 0 ? () ([['ld4 'r1 'r0 off] '(ld r2 r0 16) '(add r2 r2 r1)]
                                 + catmap (i \ [['ld 'r1 'r2 (step0 * i)] ['st 'r4 (tm + pcs i 1) 'r1]]) ^k))
           (bump off n) [['ld4 'r1 'r0 off] ['add 'r1 'r1 n] ['st4 'r0 off 'r1]]
           (loesc g 'r4,
            at ((ni > 0 ? [['ld4 'r1 'r0 0] ['cmp 'r1 (49 - 8 * ni)] ['br 'ge lov]] ())
                + (ns > 0 ? [['ld4 'r1 'r0 4] ['cmp 'r1 (177 - 16 * ns)] ['br 'ge lov]] ())
                + cp 0 ni 8 ip + cp 4 ns 16 sp + bump 0 (8 * ni) + bump 4 (16 * ns)
                + [['lea 'r2 'r4 tm] ['jmp ld] ['label lov]] + ovs (8 * #ps) + [['label ld]])))
       (? (ty = 'float) (lono g ['vaarg ty])
          ; x87's: the overflow area, 16-aligned
          (ty = 'f80) (at (ov16 16) @ [a f2] (loload g [ty a f2] ty 0))
          (wval? g ty)
           (at ([['ld4 'r1 'r0 0] ['cmp 'r1 33] ['br 'ge lov] '(ld r2 r0 16) '(add r2 r2 r1)
                 ['add 'r1 'r1 16] ['st4 'r0 0 'r1] ['jmp ld] ['label lov]] + ov16 16 + [['label ld]]) @
            [a f2] (loload g [ty a f2] ty 0))
          (stru? ty)
           ; a 16-aligned one, or one holding an x87 long double, from a 16-aligned overflow slot
           (: n8 (8 * aslots g ty) a16 (16 <= asalign g ty || (g 'ldtag) <>ty) (ovf n) (a16 ? (ova (max 16 (asalign g ty)) n) (ovs n))
              (? (amem? g ty) (at (ovf n8) @ [a f2] [ty a f2])
                 ; its registers by its eightbytes' classes, a padding one taking none; its slot whole
                 (aone g ty = 'int || ipair? g ty)
                  (min n8 (8 * #(aclass g ty)) @ ng
                     (at ([['ld4 'r1 'r0 0] ['cmp 'r1 (49 - ng)] ['br 'ge lov] '(ld r2 r0 16) '(add r2 r2 r1)
                           ['add 'r1 'r1 ng] ['st4 'r0 0 'r1] ['jmp ld] ['label lov]] + ovf n8 + [['label ld]]) @
                      [a f2] [ty a f2]))
                 (lopcs g ty @ (ps && two? ps && !a16) (split ps @ [a f2] [ty a f2])
                               _ (lono g ['vaarg ty]))))
          !(losv? ty) (lono g ['vaarg ty])
          (at walk @ [a f2] (lomkt g ty @ d [ty d (f2 + [(fl ? ['ldsd d a 0] [(ldop g ty) d a 0])])]))))

   ; a call: the first six gp scalars in registers, the rest in a 16-aligned block at sp. a
   ; direct callee is a known fn, an indirect one a pointer value read after the args
   (locall g env fh as)
    (fh @ (['var nm] && bad? (lovar g env nm) && starts? nm "__builtin_") (lobi g env nm as)
          (['var nm] && bad? (lovar g env nm) && (two? (atomop nm) || elem nm '("__sync_lock_test_and_set" "__sync_lock_release")))
           (loat g env nm as)
          (['var nm] && bad? (lovar g env nm) && g 'fns nm)
           (g 'sigs nm @
              ; a call off its prototype's count refuses
              ((_ . ptys . va . _) && 0 < #ptys && (va ? (#as < #ptys) (#as != #ptys))) (loarity g "call to '\(nm)'" #ptys va #as)
              (rt . ptys . va . rest)
               (locall1 g env rt ptys va (rest @ ('ms . _) 1 ()) as [['call (intern nm)]] ())
              (lono g ['call nm]))
          _ (lox g env fh @
               ; va -1 is a callee with no prototype: placed as a fixed one, with al
               [('ptr . ['fn rt ptys] . _) r fs] (locall1 g env rt ptys (two? ptys ? () -1) () as (locr g r) [r fs])
               [('ptr . ['fn rt ptys k] . _) r fs]
                (locall1 g env rt ptys (elem k '(va msva) ? 1 ()) (elem k '(ms msva)) as (locr g r) [r fs])
               [('ptr . ['fn rt] . _) r fs] (locall1 g env rt () -1 () as (locr g r) [r fs])
               'bad 'bad
               (ty . _) (lono g ['callee ty])))
   ; a snippet over r0..r3 renamed onto fresh vregs, r0 the operand in and the answer out
   (loren g v fs) (loren2 g [['r0 v]] 'r0 (wty g) fs)
   ; ..and over f0..f3 too: ins [register value].. copied in, the answer out of o
   (loren2 g ins o ty fs)
    (foldl (t \ r \ pin t r (lofr? g r ? (lomkf g) (lomk g))) {} '(r0 r1 r2 r3 f0 f1 f2 f3) @
     t [ty (t o) (map (p \ lomv (t <p) <>p) ins + map (f \ map (x \ peep t x x) f) fs)])
   ; forms on fixed registers: the operand in r0, the answer out of it, ds what it writes
   (lofix g v ds fs)
    (lomk g @ d [(wty g) d [['mov 'r0 v] ['fix '(r0) ds fs] ['mov d 'r0]]])
   ; ..that write r0 alone and leave its top half clear: the answer is a uint as it stands
   (lofixu g v fs)
    (lomk g @ d ['uint d [['mov 'r0 v] ['fix '(r0) () fs] ['mov d 'r0]]])
   ; ..a pair's operand in r0:r1, to a word in r0 or a pair in r0:r1
   (lofixp g v pr fs)
    (lotr g v 'llong @
     'bad 'bad
     [_ [l h] f0]
      (: b [['mov 'r0 l] ['mov 'r1 h] ['fix '(r0 r1) (lokc g) fs]]
         (lomk g @ d
            (pr ? (lomk g @ e ['ullong [d e] (f0 + b + [['mov d 'r0] ['mov e 'r1]])])
               [(wty g) d (f0 + b + [['mov d 'r0]])]))))
   ; one scalar operand -> [ty r fs] | 'bad
   (lobi1 g env e)
    (lox g env e @ ([vt r fs] && losc? vt && !(wval? g vt)) [vt r fs]
                   'bad 'bad
                   (vt . _) (lono g ['arg vt]))
   ; a builtin of a pair at 32 bits, pr if it answers one
   (lobp g env e pr fs)
    (lox g env e @ 'bad 'bad v (lofixp g v pr fs))
   ; a builtin, its spec
   (lobi g env nm as) ((lohk g 'bi lobino) g env nm as @ 'no (lobi0 g env nm as) v v)
   (lobino g env nm as) 'no
   (lobis g) (? (wsize g = 4) lobi32 (wsize g = 2) lobi16 ())   ; what a narrow word lays; the rest a call
   ; avr's own builtins: its bit helpers, its gate words and its frame's addresses, else 'no
   (lobiav g env nm as)
    (? (avbit nm) (lobav g env (avbit nm) as)
       ; avr-gcc's gate words: a fix, so no memory value is carried across one
       (elem nm '("__builtin_avr_sei" "__builtin_avr_cli"))
        (lomk g @ d [(wty g) d [['fix () () [['raw ((cite 'holo 'avr-bytes) 'avr5 (nm = "__builtin_avr_sei" ? 'sei 'cli) ())]]] ['li d 0]]])
       (elem nm '("__builtin_return_address" "__builtin_frame_address"))
        ; level 0 only, as avr-gcc. the frame is the saved Y's slot above the locals, the
        ; call's word address above it, high byte first. a caller's frame size is nowhere, so a
        ; level past 0 refuses
        (as @ [['num 0]]
               (lomk g @ d (lomk g @ t
                  (pin g 'fesc 1, pin g 'fpin 1,
                   ['(ptr void) d (nm = "__builtin_frame_address" ? [['lean d 'r4 0]]
                                     [['ldu1 d 'r4 2] ['ldu1 t 'r4 3] ['shl d 8] ['or d d t]])])))
              _ (lono g ['level nm]))
       'no)
   (lobi0 g env nm as)
    (: (one f) (lobi1 g env <as @ 'bad 'bad [vt r fs] (f r @ 'bad 'bad [t d fs2] [t d (fs + fs2)]))
       ll (elem nm '("__builtin_clzll" "__builtin_clzl" "__builtin_ctzll" "__builtin_ctzl"))
       (? (lobis g && nelem nm (lobis g)) (lono g ['call nm])
          (elem nm '("__builtin_expect" "__builtin_prefetch")) (lobi1 g env <as)
       ; the _p forms: the plain one, storing to a fresh temp of the third operand's type
       (elem nm '("__builtin_add_overflow_p" "__builtin_sub_overflow_p" "__builtin_mul_overflow_p"))
        (? (#as != 3) (lono g ['call nm])
           (peekty g env (as 2) @
              'bad 'bad
              ty (ntmp g ty @ off
                    (lox g env (as 2) @ 'bad 'bad
                       v (lost g ['a [(wty g) 'r4 ()] ty off] v @
                            [f0 _] (lobi g ([".ovp" 'm off ty] . env) (snip nm 0 (#nm - 2)) [<as <>as ['addr ['var ".ovp"]]] @
                                      [vt r fs] [vt r (f0 + fs)]
                                      _ 'bad)
                            _ 'bad)))))
       ; the exact a op b stored modulo *r's width, answering whether it did not fit: ovlow's
       ; expression, or for three signed words the machine's own flag
       (elem nm '("__builtin_add_overflow" "__builtin_sub_overflow" "__builtin_mul_overflow"))
        (? (#as != 3) (lono g ['call nm])
           (ovlow g env nm as @
              () (lobi1 g env <as @ 'bad 'bad
                    a (lobi1 g env <>as @ 'bad 'bad
                         b (lox g env (as 2) @ 'bad 'bad
                              [_ p pf] (lomk g @ t (lomk g @ d
                                 ['int d (vfs a + vfs b + pf + [['mov 'r0 (vreg a)] ['mov 'r1 (vreg b)]
                                          ['fix '(r0 r1) (tf g 'ovfr @ () (lokc g) r r) (ovfops g nm)]
                                          ['mov t 'r0] ['mov d 'r1] ['st p 0 t]])])))))
              x (lox g env x)))
       ; |x| is infinite: the bits shifted past the sign are inf's
       (nm = "__builtin_isinf")
        (lox g env <as @ ([vt r f0] && lofl? vt)
           (lotr g [vt r f0] 'double @ [_ w fs]
              (dp? g ?
                 (lomk g @ l (lomk g @ h (lomk g @ k (lomk g @ d
                    [(wty g) d (fs + [['movrrq l h w] ['li k 2147483647] ['and h h k] ['li k 2146435072]
                                    ['xor h h k] ['or h h l] ['cmp h 0] ['set 'eq d]])]))))
                 (lomk g @ t (lomk g @ k (lomk g @ d
                    [(wty g) d (fs + [['movqrx t w] ['shl t 1] ['li k 18437736874454810624] ['cmp t k] ['set 'eq d]])])))))
           _ (lono g ['call nm]))
       ; an infinity, a quiet NaN (the tag ignored): their bits
       (elem nm '("__builtin_inf" "__builtin_nan" "__builtin_nanf"))
        (lomkf g @ w ['double w (lobits g w (? (dsgl? g) (nm = "__builtin_inf" ? 2139095040 2143289344) (nm = "__builtin_inf") 9218868437227405312 9221120237041090560))])
          (elem nm '("__builtin_trap" "__builtin_unreachable"))
           (lomk g @ d [(wty g) d [['fix () () [[(x86? g ? 'ud2 'trap)]]] ['li d 0]]])
          (nm = "__builtin_alloca")
           (? (g 'abad) (lono g ['call nm])
              (one (v \ (: t (lomk g) u (lomk g) d (lomk g)
                           (pin g 'fesc 1, pin g 'hasasm 1,
                            ['(ptr void) d ([['mov t v] ['add t t 15] ['shr t 4] ['shl t 4] ['lea u 'sp 0]
                                             ['sub u u t] ['lea 'sp u 0]] + (avz? g ? (lovz g u t)) + [['lea d 'sp 0]])])))))
          (elem nm '("__builtin_return_address" "__builtin_frame_address"))
           ; riscv's saved ra rides a padded push, and its saved s0 is no caller's base
           (as @ ([['num k]] && 0 <= k && !(rvx? g && 0 < k) && !(wasm? g && nm = "__builtin_return_address"))
                  (lomk g @ d
                     (pin g 'fesc 1, pin g 'fpin 1,
                      ['(ptr void) d (['lean d 'r4 0] . map (_ \ ['ld d d 0]) ^k +
                                      (nm = "__builtin_return_address" ? [['ld d d (rvx? g ? 16 (wsize g))]]))]))
                 _ (lono g [(wasm? g && nm = "__builtin_return_address" ? 'call 'level) nm]))
          (elem nm '("__builtin_clz" "__builtin_clzl" "__builtin_clzll"))
           (: w (nm = "__builtin_clzll" || !(nm = "__builtin_clz") && 8 = tmlong (gtm g))
              (llp? g && w ? (lobp g env <as 0 (clzops g w))
                 (one (v \ lofix g v (x64? g || a64? g ? () (lokc g)) (clzops g w)))))
          (elem nm '("__builtin_ctz" "__builtin_ctzl" "__builtin_ctzll"))
           (: w (nm = "__builtin_ctzll" || !(nm = "__builtin_ctz") && 8 = tmlong (gtm g))
              (? (llp? g && w)
                  (aa32? g ? (lono g ['call nm]) (lobp g env <as 0 (ctzops g w)))
                 (one (v \ lofix g v (x64? g || a64? g ? () (lokc g)) (ctzops g w)))))
          ; one instruction where there is one: bswap, and rol ax,8 with its top cleared; rev, and rev16 with uxth
          (nm = "__builtin_bswap16" && (x64? g || a64? g))
           (one (v \ lofixu g v (x64? g ? '((raw (102 193 192 8 15 183 192) fsafe)) '((raw (0 4 192 90 0 60 0 83) fsafe)))))
          (nm = "__builtin_bswap32" && (x64? g || a64? g))
           (one (v \ lofixu g v (x64? g ? '((raw (15 200) fsafe)) '((raw (0 8 192 90) fsafe)))))
          (nm = "__builtin_bswap64" && (x64? g || a64? g))
           (one (v \ lofix g v () (x64? g ? '((raw (72 15 200) fsafe)) '((raw (0 12 192 218) fsafe)))))
          (nm = "__builtin_bswap16")
           ; a 16-bit word is the short itself, typed so it widens by zeros
           (one (v \ loren2 g [['r0 v]] 'r0 (wsize g = 2 ? 'ushort (wty g))
                         '((li r2 255) (mov r1 r0) (shr r1 8) (and r1 r1 r2) (and r0 r0 r2) (shl r0 8) (or r0 r0 r1))))
          ; on a 4-byte word the answer is the uint itself, typed so it widens by zeros
          (nm = "__builtin_bswap32") (one (v \ loren2 g [['r0 v]] 'r0 (wsize g = 4 ? 'uint (wty g)) bsw32))
          (nm = "__builtin_bswap64" && llp? g) (lobp g env <as 1 (bs64ops g))
          (nm = "__builtin_bswap64")
           (one (v \ loren g v '((li r2 71777214294589695)
                                 (mov r1 r0) (shr r1 8) (and r1 r1 r2)
                                 (and r0 r0 r2) (shl r0 8) (or r0 r0 r1)
                                 (li r2 281470681808895)
                                 (mov r1 r0) (shr r1 16) (and r1 r1 r2)
                                 (and r0 r0 r2) (shl r0 16) (or r0 r0 r1)
                                 (mov r1 r0) (shr r1 32) (shl r0 32) (or r0 r0 r1))))
          (nm = "__builtin_popcountll" && llp? g) (lobp g env <as 0 (pc64ops g))
          (elem nm '("__builtin_popcount" "__builtin_popcountl" "__builtin_popcountll"))
           (one (v \ loren g v (popops g (nm = "__builtin_popcount" || tmlong (gtm g) < 8))))
          (nm = "__builtin_ffsll" && llp? g) (lono g ['call nm])
          (elem nm '("__builtin_ffs" "__builtin_ffsl" "__builtin_ffsll"))
           (nlab g ".ffs" @ lz
              (: w32 (nm = "__builtin_ffs" || tmlong (gtm g) < 8)
                 (one (v \ loren g v ((w32 && !(iword? g) ? '((li r2 4294967295) (and r0 r0 r2))) +
                                      ['(cmp r0 0) ['br 'eq lz] '(mov r1 r0) '(sub r1 r1 1) '(xor r0 r0 r1)] +
                                      popops g w32 + [['label lz]])))))
          (lono g ['call nm])))
   ; an atomic, x64's arms of cgatomic: raw loops on fixed registers, the operands copied in
   (loat g env nm as)
    (: k (atomop nm) kind (k @ (kd . _) kd 'lock)
       ; the order: a constant, or anything else laid for its effects and taken as seq_cst
       mo (? (nm @ ("__sync_" + _) 1 ()) [5 ()] (elem kind '(lockfree generic)) [5 ()]
             (as (#as - 1) @ ['num o] [o ()]
                             e (lox g env e @ 'bad 'bad [_ _ fs] [5 fs])))
       (fx u d fs) ['fix u d fs]
       ; t32's exclusive loops keep strex's status in r4, and mips's sc its own there, named so
       ; the frame saves it; where r4 is in the pool as q4, the loop writes that too
       ; riscv's narrow loop spends all of r0..r3
       (lx w u d fs) (fx u (rvnar? g w ? '(r0 r1 r2 r3) t2c? g && !(abl? g 't2q4) ? ('q4 . d) d) (aa32? g || mp? g ? ('(li r4 0) . fs) fs))
       (? (bad? mo) 'bad
          (kind = 'generic) (nolane g "\(nm) is not carried out (its _n form is)")
          (kind = 'fence) (lomk g @ d [(wty g) d (<>mo + (<mo = 0 ? () [(fx () () (afence g))]) + [['li d 0]])])
          (kind = 'sfence) (lomk g @ d [(wty g) d (<>mo + [(fx () () (abar g))] + [['li d 0]])])
          (kind = 'lockfree)
           (cfold (gtm g) <as @ n
              (charm? n ? (lomk g @ d ['int d [['li d (elem n (awidths g) ? 1 0)]]]) (lono g ['call nm])))
          (lobi1 g env <as @
             'bad 'bad
             ([('ptr . pt . _) p pf] && amw g pt)
              (: w (amw g pt) z (lomk g)
                 ; a fence ahead of a store or a load's read, and after one
                 fa (mo0 \ (mo0 = 0 || x86? g ? () [(fx () () (afence g))]))
                 fb (mo0 \ (mo0 = 5 && !(x86? g) ? [(fx () () (afence g))]))
                 (? (llp? g && w = 8 || tf g 'atomw < w) (lowno g nm w)    ; a wider access is two, an interrupt between
                    (elem kind '(rmw cas vcas bcas tas lock) && !(elem (kind = 'tas ? 1 w) (awidths g))) (lowno g nm (kind = 'tas ? 1 w))
                    (kind = 'lock)
                     (? (nm = "__sync_lock_release")
                         (? !(elem w (ilp32? g ? '(4) '(4 8))) (lowno g nm w)
                            !(x86? g)
                             [(wty g) z (pf + [['mov 'r1 p] ['li 'r0 0] ['fix '(r0 r1) '(r0 r1) (arel g w)] ['li z 0]])]
                            [(wty g) z (pf + [['li z 0] [(stw w) p 0 z]])])
                        (lobi1 g env (as 1) @
                           'bad 'bad
                           [_ v vf] (? !(elem w (ilp32? g ? '(4) '(4 8))) (lowno g nm w)
                                       (lomk g @ d
                                          [pt d (pf + vf + [['mov 'r0 v] ['mov 'r1 p]
                                                            (fx '(r0 r1) (x86? g ? '(r0) '(r0 r2 r3)) (axchg g w))
                                                            ['mov d 'r0]] + cvt g pt d)]))))
                    (kind = 'load)
                     (lomk g @ d [pt d (<>mo + pf + fb (<mo) + [[(ldop g pt) d p 0]] + fa (<mo))])
                    (kind = 'clear)
                     [(wty g) z (<>mo + pf + [['li z 0]] + (<mo = 0 || x86? g ? () [(fx () () (afence g))]) + [['st1 p 0 z]]
                               + (<mo = 5 ? [(fx () () (afence g))]))]
                    (kind = 'tas)
                     (: o (lomk g) d (lomk g)
                        ['int d (<>mo + pf + [['li 'r2 1] ['mov 'r1 p] (lx 1 '(r1 r2) '(r0 r3) (armw g 1 'set))
                                              ['mov o 'r0] ['zx1 o] ['li z 0] ['cmp o z] ['set 'ne d]])])
                    (kind = 'cas)
                     (lobi1 g env (as 1) @ 'bad 'bad
                        [_ ep ef]
                         (lobi1 g env (as 2) @ 'bad 'bad
                            [_ dv df]
                             (: t (lomk g) o (lomk g) d (lomk g) ok (nlab g ".casok")
                                ['int d (<>mo + pf + ef + df +
                                         [[(uldop w) t ep 0] ['mov 'r0 t]] + aexp g w + [['mov 'r1 p] ['mov 'r2 dv]
                                          (lx w '(r0 r1 r2) '(r0 r2 r3) (acas g w))
                                          ['mov o 'r0] ['mov d 'r2] ['li z 0] ['cmp d z] ['br 'ne ok]
                                          [(stw w) ep 0 o] ['label ok]])])))
                    (lobi1 g env (as 1) @
                       'bad 'bad
                       [_ v vf]
                        (? (kind = 'store) [(wty g) z (<>mo + pf + vf + fa (<mo) + [[(stop g pt) p 0 v]] + (<mo = 5 ? [(fx () () (afence g))]))]
                           (kind = 'rmw)
                            (lomk g @ d
                               [pt d (<>mo + pf + vf + [['mov 'r1 p] ['mov 'r2 v] (lx w '(r1 r2) '(r0 r3) (armw g w (k 1)))
                                                        ['mov d (k 2 = 'new ? 'r3 'r0)]] + cvt g pt d)])
                           (elem kind '(vcas bcas))
                            (lobi1 g env (as 2) @ 'bad 'bad
                               [_ nv nf]
                                (lomk g @ d
                                   (kind = 'vcas ?
                                      [pt d (pf + vf + nf + [['mov 'r0 v]] + aexp g w + [['mov 'r1 p] ['mov 'r2 nv]
                                                             (lx w '(r0 r1 r2) '(r0 r2 r3) (acas g w)) ['mov d 'r0]]
                                                    + cvt g pt d)]
                                      ['int d (pf + vf + nf + [['mov 'r0 v]] + aexp g w + [['mov 'r1 p] ['mov 'r2 nv]
                                                              (lx w '(r0 r1 r2) '(r0 r2 r3) (acas g w)) ['mov d 'r2]])])))
                           (lono g ['call nm])))))
             (vt . _) (lono g ['atomic vt]))))
   ; cl the call form, fv the callee's (vreg forms) | (); va also lays al, the vector count
   ; ms an ms_abi callee, win64's places (lomsplace) above a 32-byte shadow
   ; a call's ABI is its callee's: a variadic's base AAPCS, while it lays
   (locall1 g env rt ptys va ms as cl fv)
    (peep g 'lobase () @ o (pin g 'lobase ?va, locall2 g env rt ptys va ms as cl fv @ r (pin g 'lobase o, r)))
   (locall2 g env rt ptys va ms as cl fv)
    (? (vecno? g (rt . ptys + map (lopeek g env) as) || ms && any (vecin? g) (rt . ptys + map (lopeek g env) as)) (lono g ['vector (ms ? 'ms_abi (g 'tgt))])
       !(rt = 'void || losv? rt || wval? g rt || loagg? g rt || lonil? g rt || x9? g rt || ms && stru? rt) (lono g ['ret rt])
       (0 < #ptys && (va ? (#as < #ptys) (#as != #ptys))) (loarity g "this call" #ptys va #as)
       ; past SysV and AAPCS64 a pair has no lane
       (!(lowlane? g) && (ms || wval? g rt || any (wval? g) ptys)) (lono g 'abi)
       (ilp32? g && !(lot32sig g (rt . ptys))) (lono g 'abi)
       (av? g && !(lo16sig? g rt ptys va)) (lono g 'abi)
       (: (arg e pt)
           (? (e @ ['var nm] (tf g 'split && (lovar g env nm @ (['v r t] && stru? t && two? r) 1 _ ())) _ ())
               (lovar g env <>e @ ['v r t] [t ('wd . r) ()])
           (lox g env e @ ([vt r fs] && !(lowlane? g) && wval? g vt) (lono g ['abi vt])
                          ([vt r fs] && (losv? vt || wval? g vt || x9? g vt))
                           (pt @ 'none (vt = 'float ? (lotr g [vt r fs] 'double) [vt r fs])
                                 p9 (losv? p9 || wval? g p9 || x9? g p9 || gcplx? p9 || cxl? p9 ? (lotr g [vt r fs] p9) (lono g ['arg p9])))
                          ([vt r fs] && (gcplx? vt || cxl? vt) && (gcplx? pt || cxl? pt) && vt != pt) (lotr g [vt r fs] pt)
                          ([vt r fs] && loarg? g vt) [vt r fs]
                          'bad 'bad
                          (vt . _) (lono g ['arg vt])))
          ; a riscv variadic call: an unnamed double rides the gp file
          (rvva i v) (v @ ([vt r fs] && rv64? g && va && two? ptys && #ptys <= i && lofl? vt)
                            (lomk g @ t ['long t (fs + [['movqrx t r]])]) _ v)
          (go l i acc)
           (l @ (e . u) (arg e (i < #ptys ? (ptys i) 'none) @
                           'bad 'bad
                           ; past a prototype's named ones the four-word pair's place is no va_arg's
                           ([vt _ _] && va && t32w? g && 0 < #ptys <= i && wval? g vt) (lono g 'vaw)
                           ; wasm lays a variadic's float apart from a fixed call's, and no prototype says which
                           ([vt _ _] && va = -1 && wasm? g && (lofl? vt || gcplx? vt))
                            (cl @ [['call s]] (nolane g (tgtno g "float argument to '\(show s)' without a prototype"))
                                  _ (nolane g (tgtno g "float argument to a call without a prototype")))
                           ; an argument past the named ones (a variadic's, or no prototype's) that is no integer
                           ; or pointer: the file may print a float
                           v ((#ptys <= i && !(losc? <v || d128? <v || llt? <v) ? (pin g 'fpva 1)),
                              go u (i + 1) (acc + [(rvva i v)])))
                acc)
          ; a returned aggregate lands in a temp; in the memory class its address is the hidden first arg
          sret (ms ? (stru? rt && lomsref? g rt) (losr? g rt))
          ; ..or in a split struct's words, where one asked for them
          wa (peep g 'lowant ()) _ (pin g 'lowant ())
          wd (stru? rt && !ms && tf g 'split && !sret && two? wa && #wa = #(lopcs g rt))
          (go as 0 () @ 'bad 'bad
             vs (: rto (stru? rt || rvq? g rt ? (ntmp g rt) 0)
                   hv (sret ? (lomk g @ h [[['ptr rt] h (loalp g rt h rto)]]))
                   ; the hidden pointer: SysV's first arg, AAPCS64's x8
                   pl (ms ? (lomsplace g (hv + vs) (va ? (#hv + #ptys) 1000000000))
                          (lo32? g ? (lo32place g (hv + vs) va (va && two? ptys ? (#hv + #ptys) 1000000000)) (loplace g (a64? g ? vs (hv + vs)) (va && two? ptys ? (#hv + #ptys) 1000000000))))
                   sh (? ms 32 (mp? g) 16 0)       ; ms_abi's shadow, o32's home words
                   nf (pl 1) rg (pl 2 + (a64? g && sret ? [['r8 (vreg <hv)]])) sk (pl 3) pre (pl 4) rs (map lorgnm rg)
                   ; an argument register the callee saves: the epilogue's restores would clobber a sibcall's
                   _ (any (r \ elem r (tf g 'csargs)) rs ? (pin g 'fesc 1))
                   d (wval? g rt ? (lomkw g) (lomkv g rt))
                   ; SysV's count of the vector registers in al, unless -mskip-rax-setup
                   al ((va || va = -1) && x64? g && !ms && !(x86k? g 'nal) ? [['li 'r0 nf]])
                   (stk x o) (x @ ['at v n _] (: ty (vty v)
                                              (? (stru? ty) (locopya g (vreg v) 'sp o n (tal g ty))
                                                 (x9? g ty) (locopya g (vreg v) 'sp o 12 4)
                                                 (pair? g ty) [['st 'sp (plo g o) <(vreg v)] ['st 'sp (phi g o) <>(vreg v)]]
                                                 (wval? g ty) (map (k \ ['st 'sp (o + lowd g * k) (vreg v k)]) ^4)
                                                 (n = 1 && tf g 'sgrain = 1) [['st1 'sp o (vreg v)]]
                                                 [[(ty @ ('float || 'half || 'bf16) 'stss 'double 'stsd 'st) 'sp o (vreg v)]]))
                                  ['w2 v n] [['st 'sp o <(vreg v)] ['st 'sp (o + n // 2) <>(vreg v)]]
                                  ['w v _] [[(vty v @ ('float || 'half || 'bf16) 'stss 'double 'stsd 'st) 'sp o (vreg v)]]
                                  ['s v n] (locopya g (vreg v) 'sp o n (tal g (vty v))))
                   ; a pair on the stack sits 16-aligned
                   (sgo l o acc) (l @ (x . u) ((x @ ['w2 _ n] (aup o n) ['at _ _ f] (sh + f) (['s v2 _] && 1 < slotw g (vty v2)) (aup o (8 * slotw g (vty v2))) _ o) @ p (sgo u (p + x 2) (acc + stk x p))) [o acc])
                   ; an x64 argument aligned past the block's: sp rounds down to it first, as alloca moves it
                   sal (foldl (m \ x \ (x @ (['s v2 _] && x64? g) (max m (8 * slotw g (vty v2))) _ m)) (tf g 'salign) sk)
                   rea (tf g 'salign < sal ? (lomk g @ u (pin g 'fesc 1, pin g 'hasasm 1,
                                                         [['lea u 'sp 0] ['shr u (lg2 sal)] ['shl u (lg2 sal)] ['lea 'sp u 0]])))
                   so (sgo sk sh ()) sfs (so 1) blk (aup <so sal)
                   res (? (rt = 'void) ()
                          (lofl? rt && sfab? g) [(lo4? rt && !(fpair? g) ? ['movdxr d 'r0] (rp g @ [a b] ['movqrr d a b]))]
                          (lofl? rt) ((ia32? g && !(h16? rt) ? [['fix () lokl [['raw (x87raw g (rt = 'float) 1)]]]]) + [['movapd d 'f0]])
                          (a64? g && rt = 'f128) (loqout <d <>d 'f0)
                          ; x87's answer on st(0), popped to rax:rdx; an aggregate of one into its temp
                          (x64? g && rt = 'f80) (x8pop + lowmv d '(r0 r2))
                          ; i386's st(0) into a temp
                          (x9? g rt) (ntmp g rt @ o (loesc g 'r4, [['lea d 'r4 o]] + (x9blk g [['r1 d]] () [['m [219 57]]])))
                          (x8s? g rt && !ms) (loesc g 'r4, x8pop + [['st 'r4 rto 'r0] ['st 'r4 (rto + 8) 'r2] ['lea d 'r4 rto]])
                          ; a long double's complex: re off st(0), then im
                          (x8c? g rt && !ms) (loesc g 'r4, x8pop + [['st 'r4 rto 'r0] ['st 'r4 (rto + 8) 'r2]] + x8pop
                                                          + [['st 'r4 (rto + 16) 'r0] ['st 'r4 (rto + 24) 'r2] ['lea d 'r4 rto]])
                          ; win64's __int128 answers in xmm0, its high half by pshufd $0xee
                          (ms && d128? rt) [['movqrx <d 'f0] ['fix '(f0) '(f0) [['raw [102 15 112 192 238]]]] ['movqrx <>d 'f0]]
                          (rvq? g rt) (loesc g 'r4, map (k \ ['ld (d k) 'r4 (rto + 4 * k)]) ^4)
                          (wval? g rt) (lowmv d (lowabi g))
                          (pair? g rt) (ia32? g ? [['mov <d 'r0] ['mov <>d 'r2]] (rp g @ [a b] [['mov <d a] ['mov <>d b]]))
                          wd (lowmv wa (lorav (lopcs g rt)))
                          (ms && stru? rt && !sret) (loesc g 'r4, loebst g [['int 0 (tsz g rt)]] 'r4 rto + [['lea d 'r4 rto]])
                          ; an empty one answers nothing
                          (lonil? g rt && !sret) (loesc g 'r4, [['lea d 'r4 rto]])
                          (stru? rt) (loesc g 'r4, (sret ? (ia32? g && !(srreg? g va) ? [['fix () lokl [['raw (m16b g + [131 236 4])]]]])
                                                          (loebst g (lopcsr g rt) 'r4 rto)) + (sret ? (loalp g rt d rto) [['lea d 'r4 rto]]))
                          (['mov d 'r0] . map (f \ [<f d]) (rext g rt)))
                   [rt (? (rt = 'void) () wd ('wd . wa) d)
                    (catmap vfs (hv + vs) + (fv @ [_ ffs] ffs ()) + pre +
                     (blk = 0 ? () (rea + [['sub 'sp 'sp blk]] + sfs)) +
                     catmap (lorgmv g) rg + al +
                     [('(cuse) + rs + (two? al ? '(r0)))] +
                     (filter (p \ (p @ [_ _ 'lo] 1 _ 0)) rg @ () () l [('clo . map cap l)]) + cl +
                     res + (blk = 0 ? () [['add 'sp 'sp blk]]))]))))
   ; the last call of a musttail ret's forms, marked 'must | 'bad
   (lomust g fs)
    (: (go l) (l @ () (lono g 'musttail)
                   ((f . u) && two? f && elem <f '(call callr)) ((f + '(must)) . u)
                   (f . u) (go u @ 'bad 'bad r (f . r)))
       (go (rev fs) @ 'bad 'bad r (rev r)))
   ; an indirect call through a park its sibcall jumps by: x64's r11, caller-saved and no arg's
   (locr g r) ((x64? g ? 'r10 (pkr g)) @ p [['mov p r] ['callr p]])
   ; an aggregate the SysV rules carry by value: classed in eightbytes, or the memory class
   (loagg? g ty) (stru? ty && 0 < tsz g ty && (asalign g ty <= 8 || x8in? g ty || loovr? g ty || aa32? g || rvref? g ty || mp? g || xt? g))
   ; an aggregate aligned 16 or more: x64, i386, a64, riscv and wasm take it whole; AAPCS32
   ; takes any, its alignment capped at 8
   (loovr? g ty) (16 <= asalign g ty && (x64? g || ia32? g || a64? g || rv64? g))
   ; its stack slot rounds to 16: x64 and riscv by its alignment, a64 by its members' (AAPCS64's
   ; natural alignment, which the aggregate's own aligned attribute does not raise)
   (st16? g ty) (x8in? g ty || stru? ty && (a64? g ? (lonat g ty = 16) (asalign g ty = 16)))
   ; ..and x64's past 16 rounds to its own: its slot's grain in words
   (slotw g ty) (? (x64? g && stru? ty && 16 < asalign g ty) (asalign g ty // 8) (st16? g ty) 2 1)
   ; an aligned temp's address into d: the frame base holds fbal, so one asking more rounds up
   ; (ntmp leaves it the room)
   (loalp g ty d off) (: a (tal g ty) ([['lea d 'r4 off]] + (fbal g < a ? [['add d d (a - 1)] ['shr d (lg2 a)] ['shl d (lg2 a)]])))
   ; ..and a64 takes it from an even register, but for a binary128 HFA, which rides q registers
   (even16? g ty) (a64? g && stru? ty && lonat g ty = 16 && !(elem (hfab g ty) '(f128 v8 v16)))   ; ..or an HVA, which rides v registers
   ; the members' alignment: each its type's, or its own ask (an aligned member, or an aligned typedef's)
   (lonat g ty)
    (vecty? ty ? (tal g ty)                ; a vector's is its own, never its elements'
    (: asks (peep (g 'fasks) <>ty ())
       (peep (g 'stag) <>ty 0 @ e
          (!(two? e) ? 8
             (foldl (m \ f \ (<>>f @ mty (assoc <f asks @ ak
                                         (max m (? (two? ak) <>ak (two? mty && <mty = 'bitfield) (tal g (mty 1)) (tal g mty)))))) 1 <e)))))
   ; x64's aggregate holding an x87 long double: memory's class, 16-aligned on the stack each way
   (x8in? g ty) (x64? g && stru? ty && f80in? g ty)
   (f80in? g ty) (? (ty = 'f80) 1 (arr? ty) (f80in? g <>ty)
                    (stru? ty) (peep (g 'stag) <>ty 0 @ se (two? se && any (f \ f80in? g <>>f) <se))
                    ())
   ; an argument: an aggregate, or an empty struct, which takes no register or slot (gcc's C)
   (loarg? g ty) (loagg? g ty || lonil? g ty)
   (lonil? g ty) (stru? ty && tsz g ty = 0)
   ; the args to their registers in order, each file its own count; an aggregate's eightbytes take
   ; registers only all together, else it goes whole to the block -> [nf rg sk pre]: rg [reg vreg]..,
   ; sk ['w v 8] | ['s v bytes].., pre the eightbyte loads
   ; an int or unsigned the callee reads 32 bits of: its register is marked, (clo r ..) past the cuse,
   ; for nmlow to leave its upper half unextended
   (lo4a? g ty) (elem ty '(int uint) && tpass? g 'sxarg && !(abl? g 'sxarg))
   (loplace g vs nv)
    (foldl (s \ i \ (s @ [gi fi rg sk pre]
              (: v (vs i) ty (vty v) x (vreg v)
                 (? (pair? g ty)
                     (aup gi 2 @ ge
                        (ge + 2 <= ngp g ? [(ge + 2) fi (rg + [[(argr g ge) <x] [(argr g (ge + 1)) <>x]]) sk pre]
                           [(ngp g) fi rg (sk + [['w2 v 8]]) pre]))
                    ; x87's: always the stack, 16-aligned
                    (x64? g && ty = 'f80) [gi fi rg (sk + [['w2 v 16]]) pre]
                    ; AAPCS64's binary128: a q register, else 16-aligned on the stack, the file closed
                    (a64? g && ty = 'f128)
                     (fi < 8 ? [gi (fi + 1) (rg + [[['q (xmmreg fi)] x]]) sk pre] [gi 8 rg (sk + [['w2 v 16]]) pre])
                    (wval? g ty)
                     ; AAPCS64: an even pair, and none left closes the file; riscv splits a named one over the
                     ; last register, an unnamed one takes an even pair or the stack, closing the file
                     (: even (a64? g || rv64? g && nv <= i)
                        ((even ? (gi + gi % 2) gi) @ j
                           (? (j + 2 <= ngp g) [(j + 2) fi (rg + [[(argr g j) <x] [(argr g (j + 1)) <>x]]) sk pre]
                              (rv64? g && j + 1 = ngp g) [(ngp g) fi (rg + [[(argr g j) <x]]) (sk + [['w ['long <>x ()] 8]]) pre]
                              [(even ? (ngp g) gi) fi rg (sk + [['w2 v 16]]) pre])))
                    (lonil? g ty) s
                    (stru? ty)
                     (lopcs g ty @
                        ; AAPCS64 past 16 bytes: a copy of the caller's, its address the arg
                        'ref (ntmp g ty @ off (lomk g @ p
                                (: cp (loesc g 'r4, loalp g ty p off + locopya g x p 0 (tsz g ty) (tal g (vty v)))
                                   (gi < ngp g ? [(gi + 1) fi (rg + [[(argr g gi) p]]) sk (pre + cp)]
                                      [gi fi rg (sk + [['w ['long p ()] 8]]) (pre + cp)]))))
                        p0 (rvfit g ty p0 gi fi (nv <= i) @ pcs (: ng #(filter (p \ <p = 'int) pcs) nx (#pcs - ng)
                               ; riscv's and wasm's unnamed 16-aligned one takes an even pair too
                               gi (even16? g ty || rv64? g && nv <= i && asalign g ty = 16 ? (gi + gi % 2) gi)
                               (? (two? pcs && gi + ng <= ngp g && fi + nx <= 8)
                                  (foldl (t \ p \ (t @ [gi fi rg sk pre]
                                            (p @ [c o n] (loeba g c x o n (tal g (vty v)) @ [w fs]
                                               (? (c = 'q) [gi (fi + 1) (rg + [[['q (xmmreg fi)] w]]) sk (pre + fs)]
                                                  (c = 'sse) [gi (fi + 1) (rg + [[(xmmreg fi) w]]) sk (pre + fs)]
                                                  [(gi + 1) fi (rg + [[(argr g gi) w]]) sk (pre + fs)])))))
                                         [gi fi rg sk pre] pcs)
                                  ; riscv splits a gp pair over the last register and the stack
                                  (rv64? g && nx = 0 && ng = 2 && gi + 1 = ngp g)
                                   (loeb g 'int x 0 8 @ [w0 f0]
                                      (loeb g 'int x 8 ((pcs 1) 2) @ [w1 f1]
                                         [(ngp g) fi (rg + [[(argr g gi) w0]]) (sk + [['w ['long w1 ()] 8]]) (pre + f0 + f1)]))
                                  ; whole to the block; AAPCS64 then closes the file it wanted
                                  [(a64? g && 0 < ng ? (ngp g) gi) (a64? g && 0 < nx ? 8 fi) rg (sk + [['s v (8 * aslots g ty)]]) pre]))))
                    ; ..riscv's float past fa7 takes the next a register, its bits
                    (lofr? g x) (? (fi < 8) [gi (fi + 1) (rg + [[(xmmreg fi) x]]) sk pre]
                                 (rvhf? g && gi < ngp g)
                                  (lomk g @ t [(gi + 1) fi (rg + [[(argr g gi) t]]) sk (pre + [[(lo4? ty ? 'movdrx 'movqrx) t x]])])
                                 [gi fi rg (sk + [['w v 8]]) pre])
                    (gi < ngp g) [(gi + 1) fi (rg + [(lo4a? g ty ? [(argr g gi) x 'lo] [(argr g gi) x])]) sk pre]
                    [gi fi rg (sk + [['w v (wsize g)]]) pre]))))
           [0 0 () () ()] ^#vs)
   ; win64's places, slot i by position: an int register or xmm i, past four the stack above the shadow; an
   ; aggregate of 1, 2, 4 or 8 bytes its bits, any other, a long double or an __int128 a copy's address;
   ; an unnamed double rides xmm i and its int register both -> loplace's [gi nf rg sk pre]
   (lomsref? g ty) (? (stru? ty) !(elem (tsz g ty) '(1 2 4 8)) (wval? g ty))
   (lomsplace g vs nv)
    (foldl (s \ i \ (s @ [_ _ rg sk pre]
              (: v (vs i) ty (vty v) x (vreg v) r (i < 4 ? ('(r1 r2 r7 r8) i))
                 (slot w f) (i < 4 ? [0 0 (rg + [[r w]]) sk (pre + f)] [0 0 rg (sk + [['w ['long w ()] 8]]) (pre + f)])
                 (? (lomsref? g ty)
                     (ntmp g ty @ off (lomk g @ p
                        (slot p (loesc g 'r4, loalp g ty p off + (stru? ty ? (locopya g x p 0 (tsz g ty) (tal g ty))
                                                                   (map (k \ ['st p (lowd g * k) (x k)]) ^#x))))))
                    (stru? ty) (loeba g 'int x 0 (tsz g ty) (tal g ty) @ [w f] (slot w f))
                    (4 <= i) [0 0 rg (sk + [['w v 8]]) pre]
                    (lofr? g x)
                     (? (nv <= i) (lomk g @ t [0 0 (rg + [[(xmmreg i) x] [r t]]) sk (pre + [[(lo4? ty ? 'movdrx 'movqrx) t x]])])
                        [0 0 (rg + [[(xmmreg i) x]]) sk pre])
                    (slot x ())))))
           [0 0 () () ()] ^#vs)
   ; -- AAPCS32's places: a float its lowest free s slot, a double the lowest free d, an HFA its run,
   ; and past a miss the float file is full; a word the next register, a pair or 8-aligned composite an
   ; even one, closing the file behind what goes to the stack, a composite split at r3 while the stack
   ; is empty. a variadic's floats ride the words. -> ['f slot n base] | ['r reg words] | ['x reg regs words] | ['m off] --
   (lo32words g ty) (? (stru? ty) ((aup (tsz g ty) 4) // 4) (wval? g ty) 4 (x9? g ty) 3 (ty = 'double || pair? g ty) 2 1)
   ; AAPCS32 pairs by the members' natural alignment, not an aligned attribute's
   (lo32al8 g ty) (? (tf g 'al < 8) () (rv32? g) (8 <= tal g ty) (stru? ty) (aa32? g ? (8 <= lonat g ty) (8 <= asalign g ty)) (2 <= lo32words g ty))
   ; a value's alignment in the argument words: xtensa's aggregate keeps its own up to 16, the rest stop at 8
   (lo32al g ty) (? (xt? g && stru? ty && 16 <= asalign g ty) 16 (lo32al8 g ty) 8 4)
   ; riscv carries an aggregate past 8 bytes by its copy's address, placed as a pointer
   (rvref? g t) (rv32? g && (stru? t && 8 < tsz g t || t = 'f128))
   ; cdecl: words up the stack; -mregparm's run eax edx ecx, a whole value or none, a variadic none
   (lo386cl g ts va)
    (: (go l gi ov acc)
        (l @ () (rev acc)
             ((ty . u) && lonil? g ty) (go u gi ov (['e] . acc))
             (ty . u)
              (: nw (lo32words g ty)
                 ; a float, a complex or a long double spends no register
                 fk (lofl? ty || gcplx? ty || x9? g ty)
                 (? (!va && !fk && gi + nw <= ngp g) (go u (gi + nw) ov (['r gi nw] . acc))
                    (go u (fk ? gi (ngp g)) (ov + 4 * nw) (['m ov] . acc)))))
       (go ts 0 0 ()))
   ; avr-gcc's: each value its bytes rounded up to pairs from r25 down to r8, and from the first
   ; that misses, or every one of a variadic's, the rest on the stack byte by byte
   (loavcl g ts va)
    (: (go l gi ov acc)
        (l @ () (rev acc)
             (ty . u) (: n (tsz g ty) nw ((n + 1) // 2)
                         (? (n = 0) (go u gi ov (['e] . acc))
                            (gi + nw <= ngp g) (go u (gi + nw) ov (['r gi nw] . acc))
                            (go u (ngp g) (ov + n) (['m ov] . acc)))))
       (go ts (va ? (ngp g) 0) 0 ()))
   ; avr: a value's words to or from its registers, the low word in the last, an odd byte alone
   (loavst g off i nw sz) (map (j \ [(2 * j + 1 < sz ? 'st2 'st1) 'r4 (off + 2 * j) (argr g (i + nw - 1 - j))]) ^nw)
   (loavld g x i nw sz a rg pre)
    (foldl (s \ j \ (s @ [rg2 p2] (loeba g 'int x (2 * j) (min 2 (sz - 2 * j)) a @ [w f] [(rg2 + [[(argr g (i + nw - 1 - j)) w]]) (p2 + f)])))
           [rg pre] ^nw)
   (lo32cl g ts va nv)
    (ia32? g || av? g ? ((av? g ? loavcl lo386cl) g ts va)
    (: (word u ty gi m ov acc)
        ; riscv pairs registers evenly only for a variadic's unnamed values (from the nv'th place on),
        ; and splits any value over a7 and the stack; xtensa splits only a complex, its parts two values
        (: nw (lo32words g ty) al (lo32al g ty) ge (4 < al && (!(rv32? g) || va && nv <= #acc) ? (aup gi (al // 4)) gi)
           (? (ge + nw <= ngp g) (go u (ge + nw) m ov (['r ge nw] . acc))
              (ge < ngp g && ov = 0 && (xt? g ? (gcplx? ty) (stru? ty || rv32? g))) (go u (ngp g) m (4 * (ge + nw - ngp g)) (['x ge (ngp g - ge) nw] . acc))
              ((aup ov al) @ o (go u (ngp g) m (o + 4 * nw) (['m o] . acc)))))
       (go l gi m ov acc)
        (l @ () (rev acc)
             ((ty . u) && lonil? g ty) (go u gi m ov (['e] . acc))
             (ty . u)
              (: hb (!va && t32vfp? g && stru? ty && t32hfa? g ty ? (hfab g ty))
                 (? (hb || !va && t32vfp? g && lofl? ty)
                     (: b (hb || ty) w (h16? b ? 4 (tsz g b)) n (hb ? (tsz g ty // w) 1) sl (w // 4 * n)   ; a half a single's slot
                        ((w = 8 ? (vfpn m sl 2) (vfpn m sl 1)) @ k
                           (0 <= k ? (go u gi (vfpm m k sl) ov (['f k n b] . acc))
                              ((w = 8 ? (aup ov 8) ov) @ o (go u gi vfpx (o + w * n) (['m o] . acc))))))
                    (word u ty gi m ov acc))))
       ((go (map (t \ rvref? g t ? '(ptr void) t) ts) 0 0 0 ()) @ cs (map (i \ rvref? g (ts i) ? ['ref (cs i)] (cs i)) ^#cs))))
   ; a slot's register, and a slot read into a float vreg: an odd one has no name and bounces off r12
   (lo32sn k) (xmmreg (k // 2))
   ; ..on t32sp every slot is a register: an odd one f(16+k/2), a single read by its own copy
   (lo32s1 k) (0 = k & 1 ? (lo32sn k) (name "f\(16 + k // 2)"))
   (lo32rd g k d ty) (? (sp64? g && lo4? ty) [['movss d (lo32s1 k)]]
                        (0 = k & 1) [['movapd d (lo32sn k)]]
                        [['movsnrx 'r12 k] ['cuse (lo32sn k)] ['movdxr d 'r12]])
   ; a call's places -> loplace's [gi fi rg sk pre], an odd slot's rg entry ['s k vreg] last
   (lo32place g vs va nv)
    (: ps (lo32cl g (map vty vs) va nv)
       ; big-endian o32 lays an aggregate's short last word at the top of its register, as memory does
       (word x i n a) (loeba g 'int x (4 * i) (min 4 n) a @ [w f] (mp? g && n < 4 ? [w (f + [['shl w (8 * (4 - n))]])] [w f]))
       (regs r x base nw sz a rg pre)
        (foldl (s \ i \ (s @ [rg2 p2] (word x i (sz - 4 * i) a @ [w f] [(rg2 + [[(argr g (r + i - base)) w]]) (p2 + f)]))) [rg pre] (map (+ base) ^nw))
       ; a split struct's words: straight into its registers, else laid in a temp for the rest
       (wdv? x) (x @ ('wd . _) 1 _ ())
       (one s v p)
        (s @ [rg sk pre]
           (: ty (vty v) x (vreg v)
              (p @ (pp && wdv? x)
                    (x @ ('wd . ws) (pp @ ['r i nw] [(rg + map (j \ [(argr g (i + nw - 1 - j)) (ws j)]) ^nw) sk pre]
                                          _ (ntmp g ty @ off (lomk g @ q (loesc g 'r4, one [rg sk (pre + lowst g off ws + [['lea q 'r4 off]])] [ty q ()] pp)))))
                   ['ref c]
                    (ntmp g ty @ off (lomk g @ q
                       (: cp (loesc g 'r4, (wval? g ty ? (map (k \ ['st 'r4 (off + lowd g * k) (x k)]) ^#x) (locopya g x 'r4 off (tsz g ty) (tal g ty))) + [['lea q 'r4 off]])
                          (one [rg sk (pre + cp)] ['(ptr void) q ()] c))))
                   (['f k 1 _] && stru? ty)
                     (loeb g 'sse x 0 (tsz g ty) @ [w f]
                        [(rg + [[(0 = k & 1 ? (lo32sn k) ['s k]) w]]) sk (pre + f)])
                   (['f k n b] && stru? ty)
                    (: e (tsz g b)
                       (foldl (t \ i \ (t @ [rg2 p2]
                                 (loeb g 'sse x (e * i) e @ [w f]
                                    (: kk (k + (e = 8 ? (2 * i) i))
                                       [(rg2 + [[(0 = kk & 1 ? (lo32sn kk) ['s kk]) w]]) (p2 + f)]))))
                              [rg pre] ^n @ [rg2 p2] [rg2 sk p2]))
                   ['f k _ _] [(rg + [[(? (0 = k & 1) (lo32sn k) (sp64? g) (lo32s1 k) ['s k]) x]]) sk pre]
                   ['r i nw]
                    (? (stru? ty && av? g) (loavld g x i nw (tsz g ty) (tal g ty) rg pre @ [rg2 p2] [rg2 sk p2])
                       (stru? ty) (regs i x 0 nw (tsz g ty) (tal g ty) rg pre @ [rg2 p2] [rg2 sk p2])
                       (pair? g ty) (ap g i @ [a b] [(rg + [[a <x] [b <>x]]) sk pre])
                       (wval? g ty) [(rg + map (j \ [(argr g (av? g ? (i + 3 - j) (i + j))) (x j)]) ^4) sk pre]
                       (lofl? ty && wsize g < tsz g ty) (lomk g @ l (lomk g @ h (ap g i @ [a b] [(rg + [[a l] [b h]]) sk (pre + [['movrrq l h x]])])))
                       (lo4? ty) (lomk g @ l [(rg + [[(argr g i) l]]) sk (pre + [['movdrx l x]])])
                       [(rg + [[(argr g i) x]]) sk pre])
                   (['x i _ _] && !(stru? ty))
                    (? (pair? g ty) [(rg + [[(argr g i) <x]]) (sk + [['at ['int <>x ()] 4 0]]) pre]
                       (lomk g @ l (lomk g @ h [(rg + [[(argr g i) l]]) (sk + [['at ['int h ()] 4 0]]) (pre + [['movrrq l h x]])])))
                   ['x i rn nw]
                    (lomk g @ t
                       (regs i x 0 rn (tsz g ty) (tal g ty) rg pre @ [rg2 p2]
                          [rg2 (sk + [['at [ty t ()] (tsz g ty - 4 * rn) 0]]) (p2 + [['lea t x (4 * rn)]])]))
                   ['m o] [rg (sk + [['at v (stru? ty || x9? g ty ? (tsz g ty) (aup (tsz g ty) (tf g 'sgrain))) o]]) pre]
                   _ [rg sk pre])))
       ((foldl (s \ i \ one s (vs i) (ps i)) [() () ()] ^#vs) @ [rg sk pre]
          [0 0 (filter (p \ !(two? <p)) rg + filter (p \ two? <p) rg) sk pre]))
   ; a copy into an argument's register, and the register a call reads for it
   (lorgmv g p) (p @ [['s k] x] [['movdrx 'r12 x] ['movsnxr k 'r12]] [['q f] [l h]] (x64? g ? [['movapd f l] ['unpcklpd f h]] (loqin f l h)) _ [(lomv <p <>p)])
   (lorgnm p) (p @ [['s k] _] (lo32sn k) [['q f] _] f _ <p)
   ; a64: a binary128's words into q register f and out, its high doubleword through x16 by ins and umov
   (lo4b w) (map (k \ (w // k 256) % 256) ^4)
   (loqn f) (show f @ s (read (snip s 1 #s "")))
   (loqin f l h) [['movqxr f l] ['mov 'r16 h] ['fix ['r16 f] [f] [['raw (lo4b (0x4e181c00 | 16 << 5 | loqn f))]]]]
   (loqout l h f) [['movqrx l f] ['fix [f] '(r16) [['raw (lo4b (0x4e183c00 | loqn f << 5 | 16))]]] ['mov h 'r16]]
   (loqst g b o f) (x64? g ? [['stsd b o f] ['movapd 'f15 f] '(movhlps f15 f15) ['stsd b (o + 8) 'f15]]   ; x64: xmm15 free at an entry or a call's return
                      [['stsd b o f] ['fix [f] '(r17) [['raw (lo4b (0x4e183c00 | loqn f << 5 | 17))]]] ['st b (o + 8) 'r17]])   ; x17: a far store's address takes x16
   ; a fn's params -> [gi fi ov forms env]: a variadic's all in place above the link, r0-r3 pushed there
   (lo32par g params va sret vz sr)
    (: ps (lo32cl g ((sret ? ['(ptr void)]) + map (p \ <>p) params) va 1000000000) ps2 (sret ? >ps ps)
       sk4 (sret && ia32? g && !(srreg? g va))
       ; big-endian o32 widens a narrow scalar to its word, its own bytes the word's last
       (be ty o) (mp? g && !(stru? ty) && tsz g ty < 4 ? (o + 4 - tsz g ty) o)
       (one s p loc)
        (s @ [odd acc post env]
           (: nm <p ty <>p
              (loc @ ['e] (ntmp g ty @ off [odd acc post ([nm 'm off ty] . env)])
                     ['ref ['r i _]]
                      (va ? [odd acc post ([nm 'p (ovb g + 4 * i) ty] . env)]
                         (nslot g 4 @ po [odd (acc + [['st 'r4 po (argr g i)]]) post ([nm 'p po ty] . env)]))
                     ['ref ['m o]] [odd acc post ([nm 'p (ovb g + (mp? g ? 16 (va ? 32 0)) + o) ty] . env)]
                     ; avr: a split struct or an eight-byte scalar on the stack, its words loaded once
                     (['m o] && av? g && !va && (losplit? g ty nm || wval? g ty && !(lotk? g nm)))
                      (: r (lowords g ty) [odd (acc + map (k \ ['ldu2 (r k) 'r4 (ovb g + o + 2 * k)]) ^#r) post ([nm 'v r ty] . env)])
                     ['m o] [odd acc post ([nm 'm (be ty (ovb g + (va && aa32? g || mp? g ? 16 0) + (va && w32s? g && !(mp? g) ? 32 0) + o)) ty] . env)]
                     (['r i _] && va) [odd acc post ([nm 'm (be ty (ovb g + vab g + 4 * i)) ty] . env)]
                     (['x i _ _] && va) [odd acc post ([nm 'm (ovb g + vab g + 4 * i) ty] . env)]
                     (['r i nw] && av? g && (losplit? g ty nm || wval? g ty && !(lotk? g nm)))
                      (: r (map (_ \ lomk g) ^nw)
                         [odd (acc + map (j \ ['mov (r j) (argr g (i + nw - 1 - j))]) ^nw) post ([nm 'v r ty] . env)])
                     (['r i nw] && av? g && (stru? ty || wval? g ty || lotk? g nm))
                      (ntmp g ty @ off [odd (acc + loavst g off i nw (tsz g ty)) post ([nm 'm off ty] . env)])
                     ['r i nw]
                      (? (stru? ty || wval? g ty || lotk? g nm)
                          (ntmp g ty @ off
                             [odd (acc + map (j \ ['st 'r4 (off + 4 * j) (argr g (i + j))]) ^nw) post ([nm 'm off ty] . env)])
                         (lomkv g ty @ r
                            [odd (acc + (? (two? r) (ap g i @ [a b] [['mov <r a] ['mov <>r b]])
                                       (lofl? ty && wsize g < tsz g ty) (ap g i @ [a b] [['movqrr r a b]])
                                       (lo4? ty) [['movdxr r (argr g i)]]
                                       [['mov r (argr g i)]]))
                             (post + (two? r ? () (cvt g ty r))) ([nm 'v r ty] . env)]))
                     ['x i rn nw]
                      (ntmp g ty @ off (lomk g @ t
                         [odd (acc + map (j \ ['st 'r4 (off + 4 * j) (argr g (i + j))]) ^rn)
                          (post + catmap (j \ [['ld t 'r4 (ovb g + (mp? g ? 16 0) + 4 * j)] ['st 'r4 (off + 4 * (rn + j)) t]]) ^(nw - rn))
                          ([nm 'm off ty] . env)]))
                     ['f k 1 _]
                      (? (stru? ty || lotk? g nm)
                          (ntmp g ty @ off
                             (0 = k & 1 ? [odd (acc + [[(ty = 'double || tsz g ty = 8 ? 'stsd 'stss) 'r4 off (lo32sn k)]]) post ([nm 'm off ty] . env)]
                                [(odd + vfpsv k 'r4 off) acc post ([nm 'm off ty] . env)]))
                         (lomkf g @ r
                            (0 = k & 1 ? [odd (acc + lo32rd g k r ty) post ([nm 'v r ty] . env)]
                               [(odd + lo32rd g k r ty) acc post ([nm 'v r ty] . env)])))
                     ['f k n b]
                      (ntmp g ty @ off
                         (: e (tsz g b)
                            [(odd + catmap (i \ (e = 4 && (k + i) & 1 ? (vfpsv (k + i) 'r4 (off + 4 * i)) ())) ^n)
                             (acc + catmap (i \ (e = 8 ? [['stsd 'r4 (off + 8 * i) (lo32sn (k + 2 * i))]]
                                                    (0 = (k + i) & 1 ? (vfpsv (k + i) 'r4 (off + 4 * i)) ()))) ^n)
                             post ([nm 'm off ty] . env)]))
                     s)))
       ; where a va_start begins: the next register, else past the named stack
       (end a i) (a @ [gi ov] ((ps2 i) @ ['r j n] [(j + n) ov]
                                         ['x _ rn nw] [(ngp g) (4 * (nw - rn))]
                                         ['m o] [(ngp g) (o + aup (tsz g (<>(params i))) (tf g 'sgrain))]
                                         ['ref ['r j _]] [(j + 1) ov]
                                         ['ref ['m o]] [(ngp g) (o + 4)]
                                         _ a))
       ((foldl (s \ i \ one s (params i) (ps2 i)) [() (sret ? (sk4 ? [['ld sr 'r4 (ovb g)]] [['mov sr (argr g 0)]])) vz ()] ^#params) @ [odd acc post env]
          ((foldl end [(sret ? 1 0) (sk4 ? 4 0)] ^#params) @ [gi ov]
             [gi 0 ov (odd + acc + post) env])))
   ; a variadic's next word: the cursor over the pushed registers and the caller's block
   (lo32vaarg g p fs ty)
    (wval? g ty && !(tf g 'wvreg) ? (lono g 'vaw)
    (lomk g @ a (lomk g @ n
       (: sz (? (rvref? g ty) 4 (aup (tsz g ty) (tf g 'sgrain)))
          af (xt? g ? (loren2 g [['r0 p]] 'r2 (wty g) (lovaxt g sz (lo32al g ty)) @ [_ x f2] (fs + f2 + [['mov a x]]))
                (fs + [['ld a p 0]] + (!(rvref? g ty) && lo32al8 g ty ? (lomk g @ k [['add a a 7] ['li k -8] ['and a a k]]) ()) +
                 [['mov n a] ['add n n sz] ['st p 0 n]]))
          (? (rvq? g ty) (lomk g @ r (lomkw g @ ws [ty ws (af + [['ld r a 0]] + map (k \ ['ld (ws k) r (4 * k)]) ^4)]))
             (rvref? g ty) (lomk g @ r [ty r (af + [['ld r a 0]])])
             (xt? g && gcplx? ty) (loxtcx g p fs ty)
             (stru? ty) [ty a af]
             (x9? g ty) (loload g [ty a af] ty 0)
             (wval? g ty) (lomkw g @ ws [ty ws (af + map (k \ ['ld (ws k) a (lowd g * k)]) ^4)])
             (pair? g ty) (lomk g @ l (lomk g @ h [ty [l h] (af + [['ld l a (plo g 0)] ['ld h a (phi g 0)]])]))
             (h16? ty) (lomk g @ t (lohin g ty t (af + [['ld t a 0]])))   ; its word, the bits low as a named one's
             (lofl? ty) (lomkf g @ d [ty d (af + [['ldsd d a 0]])])
             (lomk g @ d [ty d (af + [[(ldop g ty) d a 0]])]))))))
   ; xtensa's complex, as gcc: each part its own va_arg, the two met in a temp
   (loxtcx g p fs ty)
    (: e (cxb ty) w (tsz g e) al (lo32al g e)
       (part _) (loren2 g [['r0 p]] 'r2 (wty g) (lovaxt g w al) @ [_ x f] [x f])
       (cp x o) (catmap (k \ lomk g @ t [['ld t x (4 * k)] ['st 'r4 (o + 4 * k) t]]) ^(w // 4))
       (part 0 @ [x1 f1] (part 0 @ [x2 f2] (ntmp g ty @ off (lomk g @ q
          (loesc g 'r4, [ty q (fs + f1 + f2 + cp x1 off + cp x2 (off + w) + [['lea q 'r4 off]])]))))))
   ; xtensa's next sz bytes, as gcc: the index past them, from the saves while it reaches no further
   ; than a7, else from the stack, a value that would straddle a7 starting the stack whole
   (lovaxt g sz al)
    (: st (nlab g ".vs") ld (nlab g ".vd") k (nlab g ".vk")
       ([['ld 'r1 'r0 8]] + (4 < al ? [['add 'r1 'r1 (al - 1)] ['li 'r3 (0 - al)] '(and r1 r1 r3)] ()) +
        [['mov 'r3 'r1] ['add 'r3 'r3 sz] '(cmp r3 25) ['br 'ge st] ['ld 'r2 'r0 4] ['jmp ld]
         ['label st] '(cmp r1 25) ['br 'ge k] ['li 'r3 (32 + sz)] ['label k] '(ld r2 r0 0)
         ['label ld] '(st r0 8 r3) '(add r2 r2 r3) ['add 'r2 'r2 (0 - sz)]]))
   ; eightbyte n bytes at a+off into a fresh vreg of class c -> [vreg forms]: exact widths, the
   ; odd ones by the old chunk arm
   (loeb g c a off n)
    (? (c = 'sse && !(elem n '(4 8))) (loeb g 'int a off n @ [t fs] (n = 2 ? (lohin g 'half t fs @ [_ w f2] [w f2]) (lomkf g @ w [w (fs + [[(n < 4 ? 'movdxr 'movqxr) w t]])])))
       (c = 'sse) (lomkf g @ w [w [[(n <= 4 ? 'ldss 'ldsd) w a off]]])
       (lomk g @ t [t (n @ 8 [['ld t a off]] 4 [['ldu4 t a off]] 2 [['ldu2 t a off]] 1 [['ldu1 t a off]]
                         _ (loren2 g () 'r2 (wty g) (ldal g 'r2 a off n 8) @ [_ y fs] (fs + [['mov t y]])))]))
   ; ..no wider than al where -mstrict-align holds it, a float's bits through a word
   (loeba g c a off n al)
    (? (c = 'q) (: k (x64? g ? 'sse 'int) (loeb g k a off 8 @ [l f1] (loeb g k a (off + 8) 8 @ [h f2] [[l h] (f1 + f2)])))
       !(sal? g && al < salk g n) (loeb g c a off n)
       (c = 'sse) (loga g a off n al @ [_ t fs] (n = 2 ? (lohin g 'half t fs @ [_ w f2] [w f2]) (lomkf g @ w [w (fs + [[(n <= 4 ? 'movdxr 'movqxr) w t]])])))
       (loga g a off n al @ [_ t fs] [t fs]))
   ; an aggregate's register pieces [class offset bytes].. : SysV's eightbytes; AAPCS64's HFA one
   ; float register a member, else one gp register an eightbyte to 16 bytes. 'ref when its address
   ; rides instead (AAPCS64 past 16), () in memory (SysV's class)
   (lopcs g ty)
    (: sz (tsz g ty)
       (? (av? g) (sz <= 8 ? (map (k \ ['int (2 * k) (min 2 (sz - 2 * k))]) ^((sz + 1) // 2)))
          (ia32? g) (cxf32? g ty ? [['int 0 4] ['int 4 4]])   ; a float complex answers on edx:eax
          (aa32? g)
           (? (t32hab? g && t32hfa? g ty) (tsz g (hfab g ty) @ w (map (k \ ['sse (w * k) w]) ^(sz // w)))
              (sz <= 4) [['int 0 sz]]
              ())
          (a64? g)
           ; an HFA: a float register a member, a binary128's a q register
           (? (hfab g ty @ b ((hfl? b || b = 'f128) && sz <= 4 * hbw g b))
               (hbw g (hfab g ty) @ w (map (k \ [(w = 16 ? 'q 'sse) (w * k) w]) ^(sz // w)))
              (16 < sz) 'ref
              (map (k \ ['int (8 * k) (min 8 (sz - 8 * k))]) ^(aslots g ty)))
          ; riscv: SysV's eightbytes to 16 bytes, by reference past them; ilp32's words to 8
          ; o32: every aggregate answers in memory but a complex, its words in v0 v1 a0 a1 (clang's)
          (mp? g) (gcplx? ty ? (map (k \ ['int (4 * k) 4]) ^(sz // 4)) 'ref)
          ; xtensa's CALL0: words to 16 bytes in a2-a5, in memory past them
          (xt? g) (16 < sz ? 'ref (map (k \ ['int (4 * k) (min 4 (sz - 4 * k))]) ^((sz + 3) // 4)))
          (w32s? g) (? (8 < sz) 'ref (sz <= 4) [['int 0 sz]] [['int 0 4] ['int 4 (sz - 4)]])
          (rv64? g && 16 < sz) 'ref
          (rvhf? g) (rvfl g ty @ () (rvint g ty) p p)
          (aclass g ty @ () () ('sse 'sseup) [['q 0 16]] cls (map (i \ [(cls i) (8 * i) (min 8 (sz - 8 * i))]) ^#cls))))
   ; riscv's integer rule: every eightbyte a gp register
   (rvint g ty) (: sz (tsz g ty) (map (k \ ['int (8 * k) (min 8 (sz - 8 * k))]) ^(aslots g ty)))
   ; riscv's float leaves -> pieces, when they ride the float file: one float, two, or a float and an
   ; integer (a bitfield one of its type), none past eight bytes, in member order; a union never, else ()
   (rvfl g ty)
    (: (walk o mty acc)
        (? (acc = 'no) 'no
           (two? mty && <mty = 'bitfield) (['int o (tsz g (mty 1))] . acc)
           (arr? mty) (: esz (tsz g <>mty) (foldl (a \ i \ walk (o + i * esz) <>mty a) acc ^(<>>mty)))
           (vecty? mty) 'no                                        ; a vector is integers to riscv
           (stru? mty) (? ((g 'utag) <>mty) 'no
                          (peep (g 'stag) <>mty 0 @ e2 (!(two? e2) ? 'no (fields o <e2 acc))))
           (8 < tsz g mty) 'no
           ([(flo? mty ? 'sse 'int) o (tsz g mty)] . acc))
       (fields o fs acc) (!(two? fs) ? acc (<fs @ f (fields o >fs (walk (o + <>f) <>>f acc))))
       (walk 0 ty () @ 'no ()
          l (0 < #(filter (p \ <p = 'sse) l) && #l <= 2 ? (rev l) ())))
   ; ..and the integer rule for pieces past the registers left, or an unnamed argument's, which
   ; va_arg reads from the gp saves on wasm too
   (rvfit g ty pcs gi fi un)
    (!(rvhf? g || un && rv64? g) || !(any (p \ <p = 'sse) pcs) ? pcs
       (: ng #(filter (p \ <p = 'int) pcs)
          (un || ngp g < gi + ng || 8 < fi + #pcs - ng ? (rvint g ty) pcs)))
   ; a return in memory: SysV's memory class, AAPCS64's by-reference size
   (losr? g ty) (rvq? g ty || stru? ty && (0 < tsz g ty || ia32? g || mp? g) && !(x8s? g ty) && !(x8c? g ty) && (lopcsr g ty @ 'ref 1 () 1 _ ()))
   ; an answer's pieces: an argument's, but x64's one-double vector rides xmm0, and one of 32 or 64
   ; bytes xmm0 up, sixteen a register, as clang lays them with no avx
   (lopcsr g ty) (? (x64? g && vd1? g ty) [['sse 0 8]]
                    (x64? g && vecty? ty && elem (tsz g ty) '(32 64)) (map (k \ ['q (16 * k) 16]) ^(tsz g ty // 16))
                    ; a64's vector short of eight bytes answers in v0: one element, or floats, as its bytes;
                    ; integers each widened to a lane of 64 / their count bits ('wv offset bytes width)
                    (a64? g && vecty? ty && tsz g ty < 8)
                     (: fs <(peep (g 'stag) <>ty 0) e (tsz g <>><fs)
                        (1 < #fs && ity? <>><fs ? [['wv 0 (tsz g ty) e]] [['sse 0 (tsz g ty)]]))
                    (lopcs g ty))
   ; ..'wv's lanes from bytes at r+o into a fresh float vreg, and back to b+off from register f
   (lowvld g r o n k)
    (: m (n // k) ln (64 // m) ld (k = 1 ? 'ldu1 'ldu2)
       (lomk g @ t (lomk g @ u (lomkf g @ w
          [w ([[ld t r o]] + catmap (i \ [[ld u r (o + i * k)] ['shl u (i * ln)] ['or t t u]]) >^m + [['movqxr w t]])]))))
   (lowvst g b off n k f)
    (: m (n // k) ln (64 // m) st (k = 1 ? 'st1 'st2)
       (lomk g @ t ([['movqrx t f]] + catmap (i \ (0 < i ? [['shr t ln]] ()) + [[st b (off + i * k) t]]) ^m)))
   ; the return registers of pieces pcs: ints rax then rdx (x0 then x1 on a64, a0 a1 on riscv), floats from f0
   (lorregs g pcs)
    (av? g ? (lorav pcs) (aa32? g && two? pcs && <<pcs = 'sse && <pcs 2 = 4
     ; t32's float HFA: its s slots, an odd one with no name of its own
     ? (map (k \ (0 = k & 1 ? (lo32sn k) ['s k])) ^#pcs)
     (foldl (s \ p \ (s @ [gs xs acc] (? (<p = 'q) [gs (>xs) (acc + [['q <xs]])] (elem <p '(sse wv)) [gs (>xs) (acc + [<xs])] [(>gs) xs (acc + [<gs])])))
           [(? (mp? g || xt? g) '(r0 r1 r2 r3) (a8? g || w32s? g) '(r0 r1) '(r0 r2)) '(f0 f1 f2 f3) ()] pcs @ [_ _ rs] rs)))
   ; avr's answer: two bytes in r25:r24, four from r22, eight from r18, the low word lowest
   (lorav pcs) (: n #pcs (take n (rev (take (n < 2 ? 1 (n < 3 ? 2 4)) '(r0 r1 r2 r3)))))
   ; a piece stored from register r at b+off, as wide as its class reads
   ; ..riscv's integer leaf as wide as itself, so a float beside it stands
   ; ..a float piece short of four or eight bytes, binary16's, by its bits -> forms
   (lopst g p b off r)
    (p @ ['wv o n k] (lowvst g b (off + o) n k r)
         ([c o n] && c = 'sse && !(elem n '(4 8))) (lomk g @ t ([[(n < 4 ? 'movdrx 'movqrx) t r]] + lostu g b (off + o) n 2 t))
         [c o n] [[(? (c = 'sse) (n = 4 ? 'stss 'stsd) (rvhf? g && elem n [1 2 4]) (n @ 1 'st1 2 'st2 'st4) 'st) b (off + o) r]])
   ; ..the return registers stored whole into the 8-aligned temp at b+off
   (loebst g pcs b off)
    (lorregs g pcs @ rs (catmap (i \ (rs i @ ['s k] (vfpsv k b (off + (pcs i) 1)) ['q f] (loqst g b (off + (pcs i) 1) f) r (lopst g (pcs i) b off r))) ^#pcs))

   ; AAPCS64's va_list {__stack, __gr_top, __vr_top, __gr_offs, __vr_offs}: a scalar from its file's
   ; saves while the offs is negative, else from __stack
   (lovaarg64 g p fs ty)
    (: lov (nlab g ".vo") ld (nlab g ".vd")
       fl (lofl? ty) foff (fl ? 28 24) toff (fl ? 16 8) step (fl ? 16 8)
       walk [['ld4 'r1 'r0 foff] '(cmp r1 0) ['br 'ge lov] ['ld 'r2 'r0 toff] '(add r2 r2 r1)
             ['add 'r1 'r1 step] ['st4 'r0 foff 'r1] ['jmp ld] ['label lov]
             '(ld r2 r0 0) '(mov r3 r2) '(add r3 r3 8) '(st r0 0 r3) ['label ld]]
       ; a gp composite: whole, from the save area while it fits, else the stack, closing the file;
       ; past 16 bytes a slot holding its copy's address
       (al16 o) [['add o o 15] '(li r3 -16) ['and o o 'r3]]
       (? (refm? g ty) (loren2 g [['r0 p]] 'r2 (wty g) walk @ [_ a f2]
                          (lomk g @ d [ty d (fs + f2 + [['ld d a 0]])]))
          ; a binary128: a q register's save, else 16 bytes of the stack aligned to 16
          (ty = 'f128)
           (loren2 g [['r0 p]] 'r2 (wty g)
              ([['ld4 'r1 'r0 28] '(cmp r1 0) ['br 'ge lov] '(mov r3 r1) '(add r3 r3 16) '(st4 r0 28 r3)
                '(cmp r3 1) ['br 'ge lov] '(ld r2 r0 16) '(add r2 r2 r1) ['jmp ld] ['label lov] '(ld r2 r0 0)]
               + al16 'r2 + ['(mov r3 r2) '(add r3 r3 16) '(st r0 0 r3) ['label ld]])
            @ [_ a f2] (loload g [ty a (fs + f2)] ty 0))
          ; a wide value: an even gp pair from the saves, else 16 bytes of the stack aligned to 16
          (wval? g ty)
           (loren2 g [['r0 p]] 'r2 (wty g)
              ([['ld4 'r1 'r0 24] '(cmp r1 0) ['br 'ge lov]] + al16 'r1 +
               ['(mov r3 r1) '(add r3 r3 16) '(st4 r0 24 r3) '(cmp r3 1) ['br 'ge lov] '(ld r2 r0 8) '(add r2 r2 r1)
                ['jmp ld] ['label lov] '(ld r2 r0 0)] + al16 'r2 + ['(mov r3 r2) '(add r3 r3 16) '(st r0 0 r3) ['label ld]])
            @ [_ a f2] (loload g [ty a (fs + f2)] ty 0))
          ; an HFA of binary128s: its q saves lie 16 apart, so whole in place, else 16-aligned off the stack
          (stru? ty && elem (hfab g ty) '(f128 v16) && tsz g ty <= 64)
           (: n (tsz g ty)
              (loren2 g [['r0 p]] 'r2 (wty g)
                 ([['ld4 'r1 'r0 28] '(cmp r1 0) ['br 'ge lov] '(mov r3 r1) ['add 'r3 'r3 n] '(st4 r0 28 r3)
                   '(cmp r3 1) ['br 'ge lov] '(ld r2 r0 16) '(add r2 r2 r1) ['jmp ld] ['label lov] '(ld r2 r0 0)]
                  + al16 'r2 + ['(mov r3 r2) ['add 'r3 'r3 n] '(st r0 0 r3) ['label ld]])
               @ [_ a f2] [ty a (fs + f2)]))
          ; an HFA: a member a v register's save 16 apart, gathered into a frame copy; else whole
          ; off the stack in 8-byte slots
          (stru? ty && hfab g ty @ b (hfl? b && tsz g ty <= 4 * hbw g b))
           (: w (hbw g (hfab g ty)) nm (tsz g ty // w) tm (ntmp g ty) n8 (8 * aslots g ty)
              (ldw ld2 ld4 ld) (w @ 2 ld2 4 ld4 _ ld)
              (loesc g 'r4,
               loren2 g [['r0 p]] 'r2 (wty g)
                  ([['ld4 'r1 'r0 28] '(cmp r1 0) ['br 'ge lov] '(mov r3 r1) ['add 'r3 'r3 (16 * nm)] '(st4 r0 28 r3)
                    '(cmp r3 1) ['br 'ge lov] '(ld r2 r0 16) '(add r2 r2 r1)]
                   + catmap (i \ [[(ldw 'ldu2 'ldu4 'ld) 'r1 'r2 (16 * i)] [(ldw 'st2 'st4 'st) 'r4 (tm + w * i) 'r1]]) ^nm
                   + [['lea 'r2 'r4 tm] ['jmp ld] ['label lov] '(ld r2 r0 0) '(mov r3 r2) ['add 'r3 'r3 n8] '(st r0 0 r3) ['label ld]])
               @ [_ a f2] [ty a (fs + f2)]))
          ; ..one of natural alignment 16 from an even register, or a 16-aligned stack slot
          (stru? ty && (asalign g ty <= 8 || loovr? g ty) && !(hfab g ty @ b (hfl? b && tsz g ty <= 4 * hbw g b)))
           (: n8 (8 * aslots g ty) (ev o) (even16? g ty ? (al16 o) ())
              (loren2 g [['r0 p]] 'r2 (wty g)
                 ([['ld4 'r1 'r0 24] '(cmp r1 0) ['br 'ge lov]] + ev 'r1
                  + ['(mov r3 r1) ['add 'r3 'r3 n8] ['st4 'r0 24 'r3]
                     '(cmp r3 1) ['br 'ge lov] '(ld r2 r0 8) '(add r2 r2 r1) ['jmp ld] ['label lov] '(ld r2 r0 0)]
                  + ev 'r2 + ['(mov r3 r2) ['add 'r3 'r3 n8] '(st r0 0 r3) ['label ld]])
               @ [_ a f2] [ty a (fs + f2)]))
          (ty = 'float || !(losv? ty)) (lono g ['vaarg ty])
          (loren2 g [['r0 p]] 'r2 (wty g) walk @ [_ a f2]
             (lomkt g ty @ d [ty d (fs + f2 + [(fl ? ['ldsd d a 0] [(ldop g ty) d a 0])])]))))

   ; riscv's va_list is a cursor over 8-byte slots, doubles riding gp ones and a gp composite
   ; whole slots, its value their address
   (lovaargrv g p fs ty)
    (: (at n8) (loren2 g [['r0 p]] 'r2 (wty g) ['(ld r2 r0 0) '(mov r3 r2) ['add 'r3 'r3 n8] '(st r0 0 r3)] @ [_ a f2] [a (fs + f2)])
       ; a composite to 16 bytes whole slots: unnamed, riscv's floats ride the gp file too
       (? (stru? ty && asalign g ty <= 8 && tsz g ty <= 16) (at (8 * aslots g ty) @ [a f2] [ty a f2])
          ; a 16-aligned one to 16 bytes: an aligned slot pair
          (stru? ty && loovr? g ty && tsz g ty <= 16)
           (loren2 g [['r0 p]] 'r2 (wty g)
              ['(ld r2 r0 0) '(add r2 r2 15) '(li r3 -16) '(and r2 r2 r3) '(mov r3 r2) ['add 'r3 'r3 (8 * aslots g ty)] '(st r0 0 r3)]
            @ [_ a f2] [ty a (fs + f2)])
          ; past 16 bytes a slot holds its copy's address
          (refm? g ty) (at 8 @ [a f2] (lomk g @ d [ty d (f2 + [['ld d a 0]])]))
          ; a wide value: an aligned slot pair, the cursor rounded to 16
          (wval? g ty)
           (loren2 g [['r0 p]] 'r2 (wty g) ['(ld r2 r0 0) '(add r2 r2 15) '(li r3 -16) '(and r2 r2 r3) '(mov r3 r2) '(add r3 r3 16) '(st r0 0 r3)]
            @ [_ a f2] (loload g [ty a (fs + f2)] ty 0))
          (ty = 'float || !(losv? ty)) (lono g ['vaarg ty])
          (at 8 @ [a f2] (lomkt g ty @ d [ty d (f2 + [(lofl? ty ? ['ldsd d a 0] [(ldop g ty) d a 0])])]))))

   (lodl g pfx l f) (peep g 'dln 0 @ k (pin g 'dln (k + 1), name "\(pfx).\(k):\(l):\(f || "")"))
   ; a local's C spelling, its respells and unrolled copies' (nm`2, nm`u1) cut, an inlined copy's
   ; (nm`a3) inside its own splice alone; () for what no C names here
   (dlnm g nm)
    (: ps (split "`" nm) (dig? s) (0 < #s && all digit? (map s ^#s)) (tl s) (snip s 1 #s)
       (? (<ps != "" && all (s \ dig? s || starts? s "u" && dig? (tl s) || starts? s "a" && elem (tl s) (g 'dlik)) >ps) <ps))
   ; -g's blocks: one that binds a C name has a mark at its start and a record in 'dlsc: (k parent
   ; bindings in span), k 0 the body's own and -1 the params, neither marked; it runs to the first row it did not lay (obj.l). in: (fn file line) of the
   ; call where the block is an inlined copy. span: the line marks' counts laid in it
   (dlrec g k par e2 env in n0)
    (: (go e a) (e == env || atom? e ? a (go >e (string? <<e && dlnm g <<e @ () a n ((n . ><e) . a))))
       (pin g 'dlsc ([k par (go e2 ()) in [n0 (peep g 'dln 0)]] . g 'dlsc)))
   (dlbinds? g items) (any (s \ s @ (('decl || 'sdecl) ps) (any (p \ dlnm g <p) ps) _ ()) items)
   ; ainl's marks at a splice's ends: the copy's block, its code at the callee's `{` and what follows
   ; at the call's line. 'dlis the open ones, 'dlik their splices
   (dlopen g env f l k nm)
    (: id (peep g 'dlbn 1) par (g 'dlb) at (peep (g 'dlfnl) nm [f l]) n0 (peep g 'dln 0)
       (pins g 'dlbn (id + 1) 'dlb id 'dlis ([k id par env nm f l n0] . g 'dlis) 'dlik ("\(k)" . g 'dlik) 'dlcur at,
        [['label (name ".dlb.\(id)")] ['label (lodl g ".dl" (at 1) <at)]]))
   (dlclose g env f l k)
    (any (e \ <e = k) (g 'dlis) ?
       (<(g 'dlis) @ [k2 id par e0 nm cf cl n0]
          (dlrec g id par env e0 [nm cf cl] n0,
           pins g 'dlb par 'dlis >(g 'dlis) 'dlik >(g 'dlik),
           (k2 = k ? (pin g 'dlcur [f l], [['label (lodl g ".dl" l f)]]) (dlclose g env f l k)))))
   ; ..those a return's prune left open, at their block's end. is: the ones open ahead of it
   (dlshut g env is)
    (two? (g 'dlis) && g 'dlis != is ?
       (<(g 'dlis) @ [k id par e0 nm f l n0]
          (dlrec g id par env e0 [nm f l] n0, pins g 'dlb par 'dlis >(g 'dlis) 'dlik >(g 'dlik), dlshut g env is)))
   ; f lays a block's forms -> [forms env] | 'bad, under its marks where it asks them
   (dlscope g env ask f)
    (: par (g 'dlb) top (par = ())
       (? (!top && !(ask && g 'dlcur)) (f 0)
          (: k (? top 0 (peep g 'dlbn 1)) _ (top ? 0 (pin g 'dlbn (k + 1))) _ (pin g 'dlb k) n0 (peep g 'dln 0)
             r (f 0) _ (pin g 'dlb par)
             (r @ [fs e2] (dlrec g k par e2 env () n0, (top ? r [([['label (name ".dlb.\(k)")]] + fs) e2])) _ r))))
   ; -- statements -> forms | 'bad --
   (lost1 g env s)
    (: ; an arm that lays code and opens with no mark takes one of the statement around it, so code moved out of line keeps a row
       (st x e2 _) (lost1 g e2 x @ 'bad 'bad
                      fs (g 'dlcur @ [f l] (two? x && !(x @ ('blk (('loc . _) . _)) 1 _ 0) && any (y \ <y != 'label) fs ? ([['label (lodl g ".dl" l f)]] + fs) fs) _ fs))
       (br x s L _) (lobr g env x s L)
       ; a loop's step and test take the loop's row again, the body's being the last laid
       lp (g 'dlcur) (row L _) ([['label L]] + (lp @ [f l] (pin g 'dlcur lp, [['label (lodl g ".dl" l f)]]) _ ()))
       (s @ () ()
            ((_ . _) . _) (loitems g env s)
            ('nop . _) ()
            ; -g's line mark: a label named for it, one per copy, read off the laid lanes (obj.l o-dwarf);
            ; its own counter, so the other labels number as under -g0
            ['loc f l] (pin g 'dlcur [f l], [['label (lodl g ".dl" l f)]])
            ['loc f l _] (pin g 'dlcur [f l], [['label (lodl g ".dlf" l f)]])   ; a body's `{`
            ('loc . _) ()
            ('tdef . _) ()
            ; the canary at fp-16, the frame keeps its cell; the blob puts back what it borrows
            ('ssp k) [['fix () () (sspblob g k)]]
            ; avr: a split struct taking a call's answer asks it as words, off the answer registers
            ['expr e]
             (? (e @ ['asn ['var nm] ('call . _)] (tf g 'split && (lovar g env nm @ (['v r t] && stru? t && two? r) 1 _ ())) _ ())
                 (lovar g env (e 1 1) @ ['v r t]
                    (: _ (pin g 'lowant r) v (lox g env (e 2)) _ (pin g 'lowant ())
                       (v @ 'bad 'bad _ (lost g ['v r t] v @ [fs _] fs 'bad))))
                (lox g env e @ [_ _ fs] fs 'bad))
            ['ret] (peep g 'epi epi)
            ; clay's (ret e PRE), a musttail: its call marked for the sibcall that must jump it
            ['ret e _] (lost1 g env ['ret e] @ 'bad 'bad fs (lomust g fs))
            ['ret e]
             (: rt <(peep (g 'sigs) (g 'fn) [(wty g) ()]) epj (peep g 'epi epi)
                sp (e @ ['var nm] (tf g 'split && stru? rt && (lovar g env nm @ (['v r t] && stru? t && tsz g t = tsz g rt) r _ ())) _ ())
                ; ..and a call's answer asked as words
                cv (? (!sp && tf g 'split && stru? rt && !(losr? g rt) && (e @ ('call . _) 1 _ ()))
                       (: ws (lowords g rt) _ (pin g 'lowant ws) v (lox g env e) _ (pin g 'lowant ()) v))
                (? sp (lowmv (lorav (lopcs g rt)) sp + epj)
                   ((cv != () ? cv (lox g env (losv? rt && (lopeek g env e @ t (wval? g t || x9? g t)) || gcplx? rt || cxl? rt || (lopeek g env e @ t (gcplx? t || cxl? t)) ? ['cast rt e] e))) @ 'bad 'bad
                   [_ ('wd . ws) f9] (f9 + lowmv (lorav (lopcs g rt)) ws + epj)
                   ([_ _ fs] && rt = 'void) (fs + epj)
                   ; an int's upper half is the caller's to extend; lp64 has it leave sign-extended, unsigned too
                   ([vt r fs] && pair? g rt && losv? vt)
                    (lotr g [vt r fs] rt @ [_ [l h] f2] (f2 + (ia32? g ? [['mov 'r0 l] ['mov 'r2 h]] (rp g @ [a b] [['mov a l] ['mov b h]])) + epj))
                   ([vt r fs] && lofl? rt && losv? vt && sfab? g)
                    (lotr g [vt r fs] rt @ [_ c f2] (f2 + [(lo4? rt && !(fpair? g) ? ['movdrx 'r0 c] (rp g @ [a b] ['movrrq a b c]))] + epj))
                   ; rv32's binary128: out through the hidden pointer
                   ([vt r fs] && rvq? g rt && (losv? vt || wval? g vt))
                    (lotr g [vt r fs] rt @ [_ ws f2] (g 'losret @ h (f2 + map (k \ ['st h (4 * k) (ws k)]) ^4 + [['mov 'r0 h]] + epj)) _ 'bad)
                   ([vt r fs] && lowide? g rt)
                    (lotr g [vt r fs] rt @ [_ ws f2] (f2 + lowmv (lowabi g) ws + epj) _ 'bad)
                   ([vt r fs] && losv? rt && losv? vt)
                    (lotr g [vt r fs] (elem rt '(int uint) && losc? vt ? (g 'tgt = 'rv64 ? 'int (wty g)) rt) @ [_ c f2] (f2 + [(lomv (lofl? rt ? 'f0 'r0) c)]
                                                                                                               + (ia32? g && lofl? rt && !(h16? rt) ? [['fix '(f0) lokl [['raw (x87raw g (rt = 'float) ())]]]])
                                                                                                               + epj))
                   ([vt r fs] && a64? g && rt = 'f128 && (losv? vt || wval? g vt))
                    (lotr g [vt r fs] rt @ [_ ws f2] (f2 + loqin 'f0 <ws <>ws + epj) _ 'bad)
                   ; x87's onto st(0); an aggregate of one loaded from its address
                   ([vt r fs] && x9? g rt && (losv? vt || x9? g vt))
                    (lotr g [vt r fs] rt @ [_ a f2] (f2 + (x9blk g [['r0 a]] () [['m [219 40]]]) + epj) _ 'bad)
                   ([vt r fs] && x64? g && rt = 'f80 && (losv? vt || wval? g vt))
                    (lotr g [vt r fs] rt @ [_ ws f2] (f2 + lowmv '(r0 r2) ws + x8push + epj) _ 'bad)
                   ([vt r fs] && x8s? g rt && tsz g vt = 16)
                    (fs + [['ld 'r0 r 0] ['ld 'r2 r 8]] + x8push + epj)
                   ; im pushed first, so re is st(0)
                   ([vt r fs] && x8c? g rt && vt = rt)
                    (fs + [['ld 'r0 r 16] ['ld 'r2 r 24]] + x8push + [['ld 'r0 r 0] ['ld 'r2 r 8]] + x8push + epj)
                   ([vt r fs] && wval? g rt && (losv? vt || wval? g vt))
                    (lotr g [vt r fs] rt @ [_ ws f2] (f2 + lowmv (lowabi g) ws + epj) _ 'bad)
                   ; an aggregate: out through the hidden pointer, or its eightbytes into the return registers
                   ([vt r fs] && stru? rt && tsz g vt = tsz g rt)
                    (g 'losret @ () (: pcs (lopcsr g rt) rs (lorregs g pcs)
                                       (foldl (t \ p \ (t @ [acc ws]
                                                 (p @ ['wv o n k] (lowvld g r o n k @ [w f2] [(acc + f2) (ws + [w])])
                                                      [c o n] (loeba g c r o n (tal g vt) @ [w f2] [(acc + f2) (ws + [w])]))))
                                              [fs ()] pcs @
                                        [f2 ws] (f2 + catmap (i \ lorgmv g [(rs i) (ws i)]) ^#pcs + epj)))
                                 h (fs + locopya g r h 0 (tsz g rt) (tal g vt) + [['mov 'r0 h]] + epj))
                   [vt _ _] (lono g ['retas vt rt])
                   'bad)))
            ; a block's cells come back at its end, the frame kept to the deepest any block reached
            ['blk items]
             (abl? g 'blkoff ? (loitems g env items)
                (: o0 (peep g 'off 0) r (loitems g env items)
                   (pins g 'offhw (max (peep g 'offhw 0) (peep g 'off 0)) 'off o0, r)))
            ['if c t]
             (nlab g ".lo" @ le (lohint g t le, loseq [(br c 0 le) (st t env) (lol [['label le]])]))
            ['if c t el]
             (nlab g ".lo" @ le (nlab g ".lo" @ ld
                (lohint g t le, loseq [(br c 0 le) (st t env) (lol [['jmp ld] ['label le]]) (st el env) (lol [['label ld]])])))
            ; a loop tests at its bottom, entered by a jump to the test
            ['while c body]
             (nlab g ".lo" @ lc (nlab g ".lo" @ lb (nlab g ".lo" @ lt
                (loseq [(lol [['jmp lc] ['label lt]]) (st body (['brk lb] . ['cont lc] . env)) (row lc)
                        (br c 1 lt) (lol [['label lb]])]))))
            ['do body c]
             (nlab g ".lo" @ lt (nlab g ".lo" @ lc (nlab g ".lo" @ lb
                (loseq [(lol [['label lt]]) (st body (['brk lb] . ['cont lc] . env)) (row lc) (br c 1 lt) (lol [['label lb]])]))))
            ['for init c stp body]
             (nlab g ".lo" @ lt (nlab g ".lo" @ lc (nlab g ".lo" @ lb (nlab g ".lo" @ lq
                (dlscope g env (dlbinds? g [init]) (_ \
                ((init @ () [() env]
                         ['decl ps] (lodecl g env ps)
                         [_ x] (lox g env x @ [_ _ fs] [fs env] 'bad)
                         'bad) @
                 [fi e1]
                  (loseq [(lol (fi + (c @ () () _ [['jmp lq]]) + [['label lt]]))
                          (st body (['brk lb] . ['cont lc] . e1)) (row lc)
                          (u \ (stp @ () () _ (lox g e1 stp @ [_ _ fs] (loivok g e1 c stp body ? (filter (f \ !(f @ ['sx4 _] 1)) fs) fs) 'bad)))
                          (u \ (c @ () [['jmp lt] ['label lb]]
                                   _ (lobr g e1 c 1 lt @ 'bad 'bad fs ([['label lq]] + fs + [['label lb]]))))] @ 'bad 'bad fs [fs e1])
                  'bad)) @ [fs _] fs 'bad)))))
            ('brk . _) (assoc 'brk env @ [_ L] [['jmp L]] 'bad)
            ('cont . _) (assoc 'cont env @ [_ L] [['jmp L]] 'bad)
            ['goto nm] [['jmp (name "\(g 'fn).\(nm)")]]
            ; goto *e: a table jump over every label whose address the fn takes
            ; ..wasm's sites share one, the hub at the fn's end
            ['igoto e]
             (map (nm \ name "\(g 'fn).\(nm)") (g 'ltaken) @
                () (lono g 'igoto)
                ls (lox g env e @ [_ r fs] (fs + (wasm? g ? (lohub g @ [ix L] [['mov ix r] ['jmp L]]) [['jmpt r <ls ls]])) 'bad))
            ['lbl nm] [['label (name "\(g 'fn).\(nm)")]]
            ['switch ce body] (loswitch g env ce body)
            ['case lo hi] (assoc 'sw env @ [_ tab _] (tab "\(lo):\(hi)" @ () 'bad L [['label L]]) 'bad)
            ['case cv] (assoc 'sw env @ [_ tab ty] (tab (lokey g ty cv) @ () 'bad L [['label L]]) 'bad)
            ('dflt . _) (assoc 'sw env @ [_ tab _] (tab 'dflt @ () 'bad L [['label L]]) 'bad)
            ('asm . _) (trap (loasm g env) s (a \ b \ (a = 'leave ? (scare a b) (lono g ['asm a]))))
            (lono g ['stmt <s])))
   ; an asm, its operands seated as asmplan seats them: the values moved to their registers, the body
   ; one fix form reading the inputs' and writing the outputs' and the clobbers', the outputs stored
   ; a narrow integer out of a register asm leaves: its own width, the bits above it unsaid
   (lonar g ty t)
    (!(charm? (tsz g ty)) || lofl? ty || ty = 'bool ? () (cvt g ty t))
   (loasm g env s)
    (asmplan g env s @
       'bad (lono g ['asm (g 'nolane)])
       [ops asgn kills saves _ labs tls txt neutral? _]
       (: tgt (gtgt g)
          (in? o) (elem <o '(x i b))
          (out? o) (elem <o '(o x f))
          ; an in-out operand's lvalue is worked out once: its store lays the address, its load reuses it
          lvs (map (i \ <(ops i) = 'x ? (lolv g env ((ops i) 2))) ^#ops)
          (bare lv) (lv @ ((k . [t r _] . more) && elem k '(a b u)) (k . [t r ()] . more) _ lv)
          (ld i)
           (: o (ops i) a (asgn i)
            (? (<o = 'x) (lvs i @ 'bad 'bad lv (lorv g (bare lv))) (lox g env (o 2)) @
              'bad 'bad
              ([vt _ _] && stru? vt) (lono g 'asmstruct)
              ; a thumb pair: the value's two halves
              (v && two? a) (lotr g v 'llong @ [_ [l h] fs] [fs [['mov <a l] ['mov <>a h]]] _ 'bad)
              ([_ r _] && two? r) (lono g 'asmwide)
              ; a float in a general register refuses
              ([_ r _] && lofr? g r && !(freg? a)) (lono g 'asmfl)
              [vt r fs] [fs [(? (freg? a && lofr? g r) ['movapd a r]
                                (freg? a) [(o 3 <= 4 ? 'movdxr 'movqxr) a r]
                                ['mov a r])]]))
          (st i)
           (: o (ops i) a (asgn i)
            (? (<o = 'x) (lvs i) (lolv g env (o 2)) @
              'bad 'bad
              ; a struct or union a register holds whole stores as the integer its size is
              (['a av ty off] && stru? ty && <o = 'o && !(freg? a) && elem (tsz g ty) [1 2 4 8])
               (st1 o a ['a av (tsz g ty @ 1 'uchar 2 'ushort 4 (iword? g && wsize g = 2 ? 'ulong 'uint) _ 'ulong) off])
              lv (st1 o a lv)))
          (st1 o a lv)
           (lv 2 @ ty
              (? (stru? ty || arr? ty || lofl? ty && !(freg? a) || !(two? a) != !(pair? g ty)) (lono g 'asmout)
                 (two? a) (lomk g @ l (lomk g @ h
                             [[['mov l <a] ['mov h <>a]] (lost g lv [ty [l h] ()] @ [fs _] fs 'bad) (lolvfs lv)]))
                 ; an xmm output into an integer lvalue: its bits
                 ((freg? a && lofl? ty ? (lomkf g) (lomk g)) @ t
                    [[(freg? a && !(lofl? ty) ? [(o 3 <= 4 ? 'movdrx 'movqrx) t a] (lomv t a))]
                     (lost g lv [ty t ()] @ [fs _] (freg? a ? fs (lonar g ty t + fs)) 'bad)
                     (lolvfs lv)])))
          ins (filter (i \ in? (ops i)) ^#ops)
          outs (filter (i \ out? (ops i)) ^#ops)
          lds (map ld ins)
          sts (map st outs)
          ; a goto's edges are not unframe's to see
          ab (asmbody g tgt neutral? txt)
          (flat l) (catmap (a \ two? a ? a [a]) l)
          ; a callee-saved output whose value dies leaves no mov behind: named here, csframe still saves it
          named (map (r \ ['li r 0]) (filter (r \ elem r (csregs g) && nelem r (flat (map asgn ins))) (flat (map asgn outs))))
          body (named + map (r \ ['push r]) saves + (two? labs ? ab (asmfsafe txt ab)) + map (r \ ['pop r]) (rev saves)
                + catmap (i \ (ops i @ ('f . _ . _ . _ . c . _) [['set c (asgn i)]] _ ())) outs)
          (any bad? lds || any bad? sts ? 'bad
             (: post (catmap cap sts + catmap (x \ x 1) sts)
                fx ['fix (flat (map asgn ins)) (flat (map asgn outs) + kills) body tls]
                ; an asm goto with outputs jumps to a trampoline per label that stores them and goes on
                ; an output's address is worked out before the inputs take their registers
                (catmap (x \ x 2) sts + catmap cap lds + catmap (x \ x 1) lds +
                 (tls = labs ? (fx . post)
                    (nlab g "\(g 'fn).ag" @ done
                       ([fx ['jmp done]] + catmap (i \ [['label (tls i)]] + post + [['jmp (labs i)]]) ^#tls +
                        [['label done]] + post))))))))
   ; a case value at the switch's width; a 32-bit pair keeps all 64 bits
   (lofit g ty v)
    (!(pair? g ty || wval? g ty && tsz g ty = 8) ? (cfit g ty v)
       (u64 v @ u (usg? ty || u < 9223372036854775808 ? u (u - 18446744073709551616))))
   (lokey g ty cv) (cint? cv ? (lofit g ty cv) 'bad)
   ; a case table already holds a value in [l, h]: a key, or a wide range
   (locased tab l h)
    (any (k \ cint? k && l <= k <= h) (keys tab) ||
     any (r \ (r @ [a n _] (a <= h && l <= a + n))) (tab 'rng))
   ; a switch as a compare chain: its cases, nested switches aside, each take a label
   (loswitch g env ce body)
    (lox g env ce @ ([ty r fs] && losc? ty)
       (: tab {}
          (bad why) (peep tab 'bad () @ () (pin tab 'bad why) _ tab)   ; the first cause stands
          (walk x) (x @ ('switch . _) 0
                        ; a repeated value or default refuses
                        ['case cv] (lokey g ty cv @ 'bad (bad "case label is not an integer constant")
                                     k (locased tab k k ? (bad "duplicate case value \(show k)") (pin tab k (nlab g ".lo"))))
                        ['case lo hi]
                         (? !(cint? lo && cint? hi && lo <= hi) (bad "empty or non-constant case range")
                            (locased tab (lofit g ty lo) (lofit g ty hi)) (bad "case range \(show lo) ... \(show hi) overlaps another case")
                            ; a narrow range a label a value, a wide one a compare of its own
                            (nlab g ".lo" @ L
                               (pin tab "\(lo):\(hi)" L,
                                hi - lo < 64 ? (map (k \ pin tab (lofit g ty (lo + k)) L) ^(hi - lo + 1))
                                   (pin tab 'rng ([(lofit g ty lo) (hi - lo) L] . tab 'rng)))))
                        ('dflt . _) (tab 'dflt ? (bad "two default labels in one switch") (pin tab 'dflt (nlab g ".lo")))
                        (_ . _) (map walk x)
                        0)
          _ (walk body)
          (peep tab 'bad () @
             () (nlab g ".lo" @ lb
                (: ks (sort (filter cint? (keys tab)))
                   dl (peep tab 'dflt lb)
                   tst (? (wval? g ty) (lochainw g [ty r ()] tab ks) (two? r) (lochainp g [ty r ()] tab ks) (lojt g r tab ks dl @ () (lochain g r tab ks) fs fs))
                   (lost1 g (['brk lb] . ['sw tab ty] . env) body @ 'bad 'bad
                      fb (fs + tst + [['jmp dl]] + fb + [['label lb]]))))
             why (locerr g why)))
       'bad)
   ; memset and memcpy of a small constant size, straight-line: not where
   ; a local shadows the name or the fn is the library's own -> the destination | 'no
   (lomem g env fh as)
    (fh @ (['var bi] && string? bi && 3 = #as && !(abl? g 'meminl) && !(two? (assoc bi env)) && g 'fn != bi)
           (memk g (as 2) @ n
              (? !(charm? n && 0 <= n && n <= meminl g) 'no
                 (memnm? g bi "memset")
                  (memk g (as 1) @ c
                     (!(charm? c) ? 'no
                        (lox g env <as @ [ty d fd]
                           (lobase [ty d fd] @ [b o]
                              (lomk g @ v
                                 ['(ptr void) d (fd + [['li v ((c & 255) * (wsize g = 4 ? 16843009 72340172838076673))]] +
                                                 map ([p k] \ [(stw k) b (o + p) v]) (alchunks n (salk g (lomemal g env <as))))]))
                           'bad)))
                 (memnm? g bi "memcpy")
                  (lox g env <as @ [ty d fd]
                     (lox g env <>as @ sv
                        (vfs sv @ fs (lobase [ty d fd] @ [db do] (lobase sv @ [sb so]
                           (lomk g @ t
                              ['(ptr void) d (fd + fs + catmap ([p k] \ [[(uldop k) t sb (so + p)] [(stw k) db (do + p) t]])
                                                       (alchunks n (salk g (min (lomemal g env <as) (lomemal g env <>as)))))]))))
                        'bad)
                     'bad)
                 'no))
          _ 'no)
   ; a pointer as a base and offset: a local's address reads off the frame, its lea left to die
   ; where the value goes unused -> [base off]
   (lobase v) (v @ [_ t fs] (rev fs @ (['lea t2 'r4 o] . _) (t = t2 ? ['r4 o] [t 0]) _ [t 0]))
   ; what a mem builtin's pointer is known to align: under -mstrict-align a named object's own, else a byte
   (lomemal g env e)
    (!(sal? g) ? (wsize g)
       (e @ ['cast _ x] (lomemal g env x)
            ['addr ['var nm]] (lovar g env nm @ ['m _ ty] (tal g ty) ['g _ ty] (tal g ty) _ 1)
            1))
   ; a switch's compares: each key, then each wide range as r - lo unsigned at most the span
   (lochain g r tab ks)
    (catmap (k \ (imma g 'cmp k ? [['cmp r k] ['br 'eq (tab k)]] (lomk g @ t [['li t k] ['cmp r t] ['br 'eq (tab k)]]))) ks +
     catmap (x \ (x @ [lo n L] (lomk g @ t (lomk g @ k
                   ([['mov t r] ['li k lo] ['sub t t k]] + (imma g 'cmp n ? [['cmp t n]] [['li k n] ['cmp t k]]) + [['br 'be L]])))))
            (tab 'rng))
   ; ..over a 32-bit pair: the high halves first, a wide range its 64-bit difference
   ; ..avr's long long: its four words, the high first where a range compares
   (lochainw g v tab ks)
    (: (ws k) (u64 k @ u (map (i \ u // ([1 65536 4294967296 281474976710656] i) % 65536) ^4))
       r (vreg v)
       (key k L) (ws k @ w (nlab g ".lo" @ n (lomk g @ t
                    (catmap (i \ [['li t (w i)] ['cmp (r i) t] ['br 'ne n]]) ^3 + [['li t (w 3)] ['cmp (r 3) t] ['br 'eq L] ['label n]]))))
       (catmap (k \ key k (tab k)) ks +
        catmap (x \ (x @ [lo n L]
                     (ws lo @ a (lomkw g @ ps
                        (lowav g '- v [(vty v) ps (map (i \ ['li (ps i) (a i)]) ^4)] () @ [_ ds fs]
                           (ws n @ c (nlab g ".lo" @ e (lomk g @ t
                              (fs + catmap (i \ [['li t (c (3 - i))] ['cmp (ds (3 - i)) t] ['br 'below L] ['br 'above e]]) ^3
                                  + [['li t (c 0)] ['cmp (ds 0) t] ['br 'be L] ['label e]]))))
                         _ (lono g 'case, ()))))))
               (tab 'rng)))
   (lochainp g v tab ks)
    (: (hl k) (u64 k @ u [(u % 4294967296) (u // 4294967296)])
       r (vreg v)
       (key k L) (hl k @ [a b] (nlab g ".lo" @ n (lomk g @ t
                    [['li t b] ['cmp <>r t] ['br 'ne n] ['li t a] ['cmp <r t] ['br 'eq L] ['label n]])))
       (catmap (k \ key k (tab k)) ks +
        catmap (x \ (x @ [lo n L]
                     (hl lo @ [a b] (lomk g @ p (lomk g @ q
                        (lobin g '- v [(vty v) [p q] [['li p a] ['li q b]]] () @ [_ [dl dh] fs]
                           (hl n @ [c d] (nlab g ".lo" @ e (lomk g @ t
                              (fs + [['li t d] ['cmp dh t] ['br 'below L] ['br 'above e] ['li t c] ['cmp dl t] ['br 'be L] ['label e]]))))
                         _ (lono g 'case, ())))))))
               (tab 'rng)))
   ; wasm: a label's value is its place among the labels the fn takes the address of, from 1;
   ; goto * is a table jump over them, and a value that names none lands on the last
   (lolix g nm) (: (go l i) (? (atom? l) 0 (<l = nm) i (go >l (i + 1))) (go (g 'ltaken) 1))
   ; the hub's index register and label, made at the fn's first goto *
   (lohub g) (g 'ighub || (pin g 'ighub [(lomk g) (nlab g ".ig")], g 'ighub))
   (lohubz g) (g 'ighub @ [ix L] [['label L] ['sub ix ix 1] ['jmpt ix () (map (nm \ name "\(g 'fn).\(nm)") (g 'ltaken))]] _ ())
   ; the table lane: six keys or more, a third full at least, no wide
   ; range, -fno-jump-tables off. rel32 cells off the table's label, one unsigned compare to the
   ; default -> forms | ()
   (lojt g r tab ks dl)
    (: n #ks lo (two? ks ? <ks 0) span (two? ks ? (ks (n - 1) - lo + 1) 0)
       (? (n < 6 || 4096 < span || span > 3 * n || two? (tab 'rng) || abl? g 'jtab || njt? g || lo32? g || !(fits32 lo)) ()
          ; wasm: no table, the register indexes the labels, a hole the default's
          (wasm? g) (lomk g @ i
             ([['mov i r]] + (lo = 0 ? () [['sub i i lo]]) +
              [['cmp i (span - 1)] ['br 'above dl] ['jmpt i () (map (j \ peep tab (lo + j) dl) ^span)]]))
          (nlab g ".J" @ tl (lomk g @ i (lomk g @ t
             (: labs (foldl (l \ k \ elem (tab k) l ? l (tab k . l)) [dl] ks)
                (pin g 'jtabs ([tl (catall (map (j \ [['fix 4 'rel32 (peep tab (lo + j) dl) 0]]) ^span))] . g 'jtabs),
                 [['mov i r]] + (lo = 0 ? () [['sub i i lo]]) +
                 [['cmp i (span - 1)] ['br 'above dl] ['la t tl] ['leax t t i 4 4] ['ld4 i t -4] ['add t t i] ['jmpt t tl labs]])))))))
   ; a block's items, decls threading the env -> forms | 'bad, and with the env it ends on
   (loitems g env items) (loitems2 g env items @ [fs _] fs 'bad)
   (loitems2 g env items)
    (: (go l env acc)
        (l @ (['decl ps] . u) (lodecl g env ps @ [fs e2] (go u e2 (acc + fs)) 'bad)
             (['sdecl ps] . u) (go u (losdecl g env ps) acc)
             (['loc f ln 'in k nm] . u) (go u env (acc + dlopen g env f ln k nm))
             (['loc f ln 'out k nm] . u) (go u env (acc + dlclose g env f ln k))
             (it . u) (lost1 g env it @ 'bad 'bad fs (go u env (acc + fs)))
             (dlshut g env is, [acc env]))
       b (g 'dlb) is (g 'dlis) ik (g 'dlik)
       r (dlscope g env (dlbinds? g items) (_ \ go items env ()))
       (pins g 'dlb b 'dlis is 'dlik ik, r))
   ; a VLA's block: the prior one this site laid given back (a loop runs the decl again), the bytes
   ; stashed, sp down by them rounded to 16, the block's address stashed. sp moves: no sibcall, no
   ; unframing
   (lovla g env ty po so)
    ; -mstack-alignment=8 holds no element that asks 16
    (? (x86k? g 'sa8 && 8 < tal g (varel ty)) (lono g 'vla)
    (lox g env (varn ty) @ ([nt r0 f0] && losc? nt && !(wval? g nt))
       (lotr g [nt r0 f0] (wty g) @ [_ n fs]
          (lomk g @ t (lomk g @ q (lomk g @ z (nlab g ".vla" @ lf
             (: es (tsz g (varel ty)) (up r) [['add r r 15] ['shr r 4] ['shl r 4]]
                (pins g 'fesc 1 'hasasm 1,
                 [['ld t 'r4 so] ['cmp t 0] ['br 'eq lf]] + up t + [['ld q 'r4 po] ['add q q t] ['mov 'sp q] ['label lf]] +
                 fs + [['mov z n]] + (es = 1 ? () (lork g 'imul z es)) + [['st 'r4 so z]] + up z +
                 [['mov q 'sp] ['sub q q z] ['mov 'sp q] ['st 'r4 po q]] +
                 (avz? g ? (lovz g q z)))))))))
       'bad 'bad
       _ (lono g 'vla)))
   ; -ftrivial-auto-var-init=zero: z bytes at q word by word, from the top down, z spent
   (lovz g q z)
    (lomk g @ k (lomk g @ a (nlab g ".vla" @ l1 (nlab g ".vla" @ l2
       [['li k 0] ['label l1] ['cmp z 0] ['br 'eq l2] ['sub z z (wsize g)] ['mov a q] ['add a a z] ['st a 0 k]
        ['jmp l1] ['label l2]]))))
   ; statics: a data label each, laid after the fn, the initializer's names to earlier ones
   ; spelled by label now -> env
   (losdecl g env ps)
    (foldl (e2 \ p \
              (: nm <p ty <>p al (3 < #p && string? (p 3))
                 lbl (al ? (name (p 3)) (nlab g "\(g 'fn)."))   ; an asm label names it, a local symbol as gcc's
                 (fix x) (? !(two? x) x
                            (<x == 'laddr) (wasm? g ? ['num (lolix g <>x)] ['lsym "\(g 'fn).\(<>x)"])
                            (<x == 'var && string? <>x)
                             (? (<>x = nm) ['var lbl] (assoc <>x e2 @ [_ 'g l _] ['var l] x))
                            (map fix x))
                 (pin (g 'glob) lbl [lbl ty (fix <>>p)],
                  (4 < #p && 0 < p 4 ? (pin (g 'aligns) lbl (p 4))),
                  (5 < #p ? (pin (g 'sects) lbl (p 5))),
                  ; a const one with an initializer is a .rodata candidate, as a file-scope one: 2 volatile
                  (6 < #p && 0 < (p 6 & 1) && two? <>>p ? (pin (g 'consts) lbl (0 < (p 6 & 2) ? 2 1))),
                  pin g 'statics (lbl . g 'statics),
                  (al ? (pin g 'slabs (pin (peep g 'slabs {}) lbl 1))),
                  [nm 'g lbl ty] . e2)))
           env ps)
   ; -> [forms env] | 'bad
   (lodecl g env ps)
    (: (go l env acc)
        (l @ ((nm . ty . rest) . u)
              (: init (rest @ (i . _) i ())
                 ; a register variable: a plain vreg, its register named for asmplan
                 ap (rest @ (_ . x . _) (string? x ? (gas-regname (gtgt g) x)) _ ())
                 (? (ap && !(nom? ap && asmreg? g ap && losv? ty && !(lotk? g nm))) (lono g 'regasm)
                    (gvarr? ty)
                     (? (init != () || gvarr? <>ty) (lono g 'vla)
                        (g 'vslots (varix ty) @
                           [po so] (lovla g env ty po so @ 'bad 'bad fs (go u ([nm 'p po ty] . env) (acc + fs)))
                           _ (lono g 'vla)))
                    (losv? ty && (init @ ('init . _) 1 ())) (lono g ['init ty])
                    ; avr: a union of same-size scalars, named only by its members, is one value in the words
                    (init = () && lopun? g ty nm)
                     (lomkv g (lopunt g ty) @ r
                        (go u ([nm 'v r ty] . env)
                           (acc + (? (two? r) (!(avz? g) ? [('cdef . r)] (map (x \ ['li x 0]) r)) !(avz? g) [['cdef r]] [['li r 0]]))))
                    (losplit? g ty nm && (init @ ('init . its) (all (it \ (elval it @ ('init . _) () _ 1)) its) _ 1))
                     (lowords g ty @ r
                        (: e2 ([nm 'v r ty] . env)
                           (init @ () (go u e2 (acc + (!(avz? g) ? [('cdef . r)] (map (x \ ['li x 0]) r))))
                                   ('init . _) (lospin g e2 r ty init @ 'bad 'bad fs (go u e2 (acc + fs)))
                                   _ (lox g e2 init @ 'bad 'bad v (lost g ['v r ty] v @ [fs _] (go u e2 (acc + fs)) 'bad)))))
                    ((losv? ty && !(wval? g ty) || lovw? g ty) && !(lotk? g nm))
                     (lomkv g ty @ r
                        (: _ (ap ? (pin (g 'lopins) r ap))
                           e2 ([nm 'v r ty] . env)
                           ; no init: a def that lays nothing, so the vreg lives from here; zero under
                           ; -ftrivial-auto-var-init=zero
                           (init @ () (go u e2 (acc + (? (two? r) (!(avz? g) ? [('cdef . r)] (map (x \ ['li x 0]) r))
                                                           !(avz? g) [['cdef r]]
                                                           (lofl? ty) (lofz g r ty)
                                                           [['li r 0]])))
                                   ; a name is in scope in its own initializer
                                   _ (lox g e2 init @ 'bad 'bad
                                        v (lost g ['v r ty] v @ [fs _] (go u e2 (acc + fs)) 'bad)))))
                    ; a slot aligned to the type's ask or the decl's own, the record's fifth
                    (naslot g (aup (tsz g ty) (cellw g)) (max (tal g ty) (rest @ (_ . _ . a . _) (charm? a ? a 0) _ 0)) @ off
                       (: e2 ([nm 'm off ty] . env)
                          (? (init = ()) (go u e2 (acc + (avz? g ? (lozero g off (aup (tsz g ty) (cellw g))))))
                             (losv? ty || wval? g ty || x9? g ty)
                              (lox g e2 init @ 'bad 'bad
                                 v (lost g ['a [(wty g) 'r4 ()] ty off] v @ [fs _] (go u e2 (acc + fs)) 'bad))
                             ((init @ ('init . _) 1 ()) || arr? ty && (init @ ('str . _) 1 ()) || clarr? ty init)
                              (lofill g e2 off ty init @ 'bad 'bad fs (go u e2 (acc + lozfill g off (aup (tsz g ty) (cellw g)) fs)))
                             (stru? ty) (loelt g e2 off ty init @ 'bad 'bad fs (go u e2 (acc + fs)))
                             (lono g ['init ty]))))))
             [acc env])
       (go ps env ()))

   ; -- the fn: params home off their registers, then the body -> forms over vregs | 'bad --
   ; MOON_LOLOG=1 names each fn, and why it refused
   ; the t32 signatures this path takes yet
   ; what avr takes yet: all but complex
   (lo16sig? g rt ts va) (all (t \ t = 'void || t = 'f64 || losv? t || loarg? g t) (rt . ts))
   ; a function's address; avr's is a word address its own relocations lay
   (lofna g nm) (lomk g @ t [['ptr (fnty g nm)] t [[(tf g 'codela) t (name nm)]]])
   (lot32sig g ts) (all (t \ t = 'void || losv? t || loarg? g t || x9? g t || wval? g t && (t32w? g || rvq? g t)) ts)
   (lofn g f params sig)
    (vecno? g (<sig . map (p \ <>p) params) || elem (sig 2) '(ms msva) && any (vecin? g) (<sig . map (p \ <>p) params) ? (lono g ['vector (g 'tgt)])
    ((pins g 'lopeek lopeek 'lovpin lovpin 'lopins {} 'lobase (sig @ (_ . _ . va . _) ?va _ 0), lofn1 g f params sig) @ r
       (pins g 'lopeek () 'lovpin () 'lobase (), getenv "MOON_LOLOG" @ () r _ (puts ";; lo \(<>f) \(bad? r ? "refused \(show (g 'lowhy))" "ok")\n", r))))
   (lofn1 g f params sig)
    (sig @ ((rt . _ . va . _) && (rt = 'void || losv? rt || wval? g rt || loagg? g rt || lonil? g rt || x9? g rt) && all (p \ losv? <>p || wval? g <>p || loarg? g <>p || x9? g <>p) params &&
            !(g 'abad) &&
            ; past SysV and AAPCS64 a pair has no lane
            (lowlane? g || !(wval? g rt || any (p \ wval? g <>p) params)) &&
            !(ilp32? g && !(lot32sig g (rt . map (p \ <>p) params))) &&
            !(av? g && !(lo16sig? g rt (map (p \ <>p) params) va)))
       ; a returned aggregate of the memory class: its address comes in rdi and goes back in rax
       (: sret (losr? g rt)
          _ (pins g 'lon 0 'lovt () 'lovf () 'dlb () 'dlis () 'dlik () 'dlsc () 'dltw () 'dlal () 'dlst () 'dlfd [0 0] 'dlpm 0)
          ; riscv's saves ride csframe here, so every exit restores at its marker
          _ (rvx? g || v6m? g ? (pin g 'epi ('((rests)) + peep g 'epi epi)))
          sr (sret ? (lomk g))
          _ (pins g 'lotk (lotaken (f 3) (map cap (filter lovq? (f 2)))) 'lobare (tf g 'split ? (lobare (f 3) ())) 'loaddr (tf g 'split ? (loaddr (f 3) ())) 'lowhy () 'ighub () 'losret sr
                  ; avr: a byte's answer, its high byte the caller's to extend (nm.l nmbhi)
                  'lobret (tf g 'bret && elem rt '(char schar cchar uchar bool))
                  'loret (? (rt = 'void) () (lofl? rt) (sfab? g ? (lo4? rt && !(fpair? g) ? '(r0) (rp g)) '(f0)) (a64? g && rt = 'f128) '(f0) (rvq? g rt) '(r0) (wval? g rt) (lowabi g) (pair? g rt) (ia32? g ? '(r0 r2) '(r0 r1)) (stru? rt && !sret) (filter (x \ !(two? x)) (map (x \ (x @ ['q f] f _ x)) (lorregs g (lopcsr g rt)))) '(r0)))
          ; the params, each file's registers in order, the rest above the link at ovb step 8
          ; ..past the a0-a7 block a riscv variadic fn pushes
          ovo (ovb g + (va && rv64? g ? 64 0))
          (ovm ty ov) ['m (ovo + wsize g * ov) ty]
          ; the copies off the registers first, their conversions after (post)
          (go l gi fi ov env acc post)
           (l @ ((nm . ty . _) . u)
                 (? (pair? g ty)
                     ; even and odd registers, else 8-aligned above the link with the file closed
                     (aup gi 2 @ ge
                        (? (ngp g < ge + 2) ((aup ov 2) @ o (go u (ngp g) fi (o + 2) ((nm . ovm ty o) . env) acc post))
                           (lotk? g nm)
                            (ntmp g ty @ off (go u (ge + 2) fi ov ([nm 'm off ty] . env)
                                                 (acc + [['st 'r4 off (argr g ge)] ['st 'r4 (off + 4) (argr g (ge + 1))]]) post))
                           (lomkv g ty @ r (go u (ge + 2) fi ov ([nm 'v r ty] . env)
                                               (acc + [['mov <r (argr g ge)] ['mov <>r (argr g (ge + 1))]]) post))))
                    ; x87's: 16-aligned above the link
                    (x64? g && ty = 'f80) ((ov + ov % 2) @ o (go u gi fi (o + 2) ((nm . ovm ty o) . env) acc post))
                    ; AAPCS64's binary128: its q register to a cell, else 16-aligned above the link, the file closed
                    (a64? g && ty = 'f128)
                     (? (fi < 8) (ntmp g ty @ off (go u gi (fi + 1) ov ([nm 'm off ty] . env) (acc + loqst g 'r4 off (xmmreg fi)) post))
                        ((ov + ov % 2) @ o (go u gi 8 (o + 2) ((nm . ovm ty o) . env) acc post)))
                    (wval? g ty)
                     ; a pair: two gp registers, else 16-aligned above the link; AAPCS64's are even, riscv's may split
                     ((a64? g ? (gi + gi % 2) gi) @ j
                        (? (j + 2 <= ngp g)
                           (ntmp g ty @ off (go u (j + 2) fi ov ([nm 'm off ty] . env)
                                                (acc + [['st 'r4 off (argr g j)] ['st 'r4 (off + 8) (argr g (j + 1))]]) post))
                           (rv64? g && j + 1 = ngp g)
                           (ntmp g ty @ off (lomk g @ t (go u (ngp g) fi (ov + 1) ([nm 'm off ty] . env)
                                                (acc + [['st 'r4 off (argr g j)] ['ld t 'r4 (ovo + 8 * ov)] ['st 'r4 (off + 8) t]]) post)))
                           ((ov + ov % 2) @ o (go u (a64? g ? (ngp g) gi) fi (o + 2) ((nm . ovm ty o) . env) acc post))))
                    (lonil? g ty) (ntmp g ty @ off (go u gi fi ov ([nm 'm off ty] . env) acc post))
                    (stru? ty)
                     (lopcs g ty @
                        ; AAPCS64 past 16 bytes: the caller's copy, read through its address in a cell
                        'ref (gi < ngp g ?
                                (nslot g (cellw g) @ po (go u (gi + 1) fi ov ([nm 'p po ty] . env) (acc + [['st 'r4 po (argr g gi)]]) post))
                                (go u gi fi (ov + 1) ([nm 'p (ovo + 8 * ov) ty] . env) acc post))
                        p0 (rvfit g ty p0 gi fi () @ pcs (: ng #(filter (p \ <p = 'int) pcs) nx (#pcs - ng)
                               gi (even16? g ty ? (gi + gi % 2) gi)
                               (two? pcs && gi + ng <= ngp g && fi + nx <= 8 ?
                                  (ntmp g ty @ off
                                     (foldl (t \ p \ (t @ [gi fi fs]
                                               (? (<p = 'q) [gi (fi + 1) (fs + loqst g 'r4 (off + p 1) (xmmreg fi))]
                                                  (<p = 'sse) [gi (fi + 1) (fs + lopst g p 'r4 off (xmmreg fi))]
                                                  [(gi + 1) fi (fs + lopst g p 'r4 off (argr g gi))])))
                                            [gi fi ()] pcs @
                                      [g2 f2 fs] (go u g2 f2 ov ([nm 'm off ty] . env) (acc + fs) post)))
                                  (? (rv64? g && nx = 0 && ng = 2 && gi + 1 = ngp g)
                                      ; riscv's split pair: the last register, then the first stack slot
                                      (ntmp g ty @ off (lomk g @ t
                                         (go u (ngp g) fi (ov + 1) ([nm 'm off ty] . env)
                                             (acc + [['st 'r4 off (argr g gi)] ['ld t 'r4 (ovo + 8 * ov)] ['st 'r4 (off + 8) t]]) post)))
                                     (aup ov (slotw g ty) @ o
                                        (go u (a64? g && 0 < ng ? (ngp g) gi) (a64? g && 0 < nx ? 8 fi) (o + aslots g ty)
                                            ((nm . ovm ty o) . env) acc post)))))))
                    ; ..riscv's float past fa7 rides the next a register, its bits
                    (rvhf? g && lofl? ty && 8 <= fi && gi < ngp g)
                     (: A (argr g gi)
                        (lotk? g nm ?
                           (ntmp g ty @ off (go u (gi + 1) fi ov ([nm 'm off ty] . env) (acc + [[(ty @ 'float 'st4 ('half || 'bf16) 'st2 _ 'st) 'r4 off A]]) post))
                           (lomkt g ty @ r (go u (gi + 1) fi ov ([nm 'v r ty] . env) (acc + [[(lo4? ty ? 'movdxr 'movqxr) r A]]) post))))
                    (lofl? ty ? (8 <= fi) (ngp g <= gi)) (go u gi fi (ov + 1) ((nm . ovm ty ov) . env) acc post)
                    (: fl (lofl? ty) A (fl ? (xmmreg fi) (argr g gi)) g2 (fl ? gi (gi + 1)) f2 (fl ? (fi + 1) fi)
                       (lotk? g nm ?
                          (ntmp g ty @ off
                             (go u g2 f2 ov ([nm 'm off ty] . env)
                                 ; a narrow store narrows on its own
                                 (acc + (h16? ty ? (lomk g @ t [['movdrx t A] ['st2 'r4 off t]]) [[(fl ? (ty = 'float ? 'stss 'stsd) (stop g ty)) 'r4 off A]])) post))
                          (lomkt g ty @ r (go u g2 f2 ov ([nm 'v r ty] . env) (acc + [(lomv r A)]) (post + (fl ? () (cvt g ty r))))))))
                [gi fi ov (acc + post) env])
          ; each VLA site's size cell reads 0 until its decl runs
          vz (keys (g 'vslots) @ () () ks (lomk g @ z (['li z 0] . map (k \ ['st 'r4 (g 'vslots k 1) z]) (sort ks))))
          ((lo32? g ? (lo32par g params va sret vz sr) (go params (sret && !(a64? g) ? 1 0) 0 0 () (sret ? [['mov sr (srreg g)]]) vz)) @ [gi fi ov pe env]
             (pins g 'vagp gi 'vaxmm fi 'vaov ov 'lova va,
              (va ? (lovasave g)) @ vs
              (loitems g env (f 3 @ ['blk items] items x [x]) @ 'bad 'bad
                 body (dlrec g -1 () env () () 0, pin g 'off (max (peep g 'off 0) (peep g 'offhw 0)), lobuild g f (vs + pe + body + fz0 g <>f + peep g 'epi epi + lohubz g))))))
       (pin g 'lowhy ['fn (sig @ (rt . p . va . _) [rt va (map (x \ <>x) params)] 'nosig)
                           (g 'abad)], 'bad))

   ; a variadic fn: SysV's 176-byte save area, gp at +0 step 8, xmm at +48 step 16; AAPCS64's 192,
   ; x0-x7 then q0-q7 whole at +64
   (lovasave g)
    (rv64? g || lo32? g ? (pin g 'fesc 1, ()) (: ng (ngp g) fb (8 * ng) n (fb + 128)
       (nslot g n @ rsa
         (pins g 'rsa rsa 'fesc 1,
           map (i \ ['st 'r4 (rsa + 8 * i) (argr g i)]) ^ng +
           (nofp? g ? () (catmap (i \ (a64? g ? (loqst g 'r4 (rsa + fb + 16 * i) (xmmreg i)) [['stsd 'r4 (rsa + fb + 16 * i) (xmmreg i)]])) ^8))))))

   ; sp64's fpu has no double arithmetic: each op calls its helper, doubles in core pairs. a compare
   ; takes the branch or set behind it, where a parity dance folds to one answer
   (losoft g l)
    (: (ga x lo hi) ['movrrq lo hi x]
       A (argr g)                          ; the helpers' argument words, o32's from a0
       a2 (x \ y \ [(ap g 0 @ [a b] (ga x a b)) (ap g 2 @ [a b] (ga y a b)) ['cuse (A 0) (A 1) (A 2) (A 3)]])
       a1 (x \ [(ap g 0 @ [a b] (ga x a b)) ['cuse (A 0) (A 1)]])
       (ansd d) (rp g @ [a b] ['movqrr d a b])
       (cc c tail9 u)
        (sf-cc c @ [h k] [['call h] '(cmp r0 0) (tail9 k)] _ (lono g ['softcc c], []))
       (fcc c tail9 u)
        (sf-cc c @ [h k] [['call (sf-ccs h)] '(cmp r0 0) (tail9 k)] _ (lono g ['softcc c], []))
       ; a single in a pair: two words over ap and rp, a compare's answer a signed byte, tested as one
       (acc c tail9 u)
        (sfp-cc c @ [h k] ([['call h]] + (abl? g 'fccb ? '((sx1 r0) (cmp r0 0)) '((cmpb r0 0))) + [(tail9 k)]) _ (lono g ['softcc c], []))
       (av2 x y) (ap g 0 @ [a b] (ap g 2 @ [c e] [(ga x a b) (ga y c e) ['cuse a b c e]]))
       (go l)
        (!(two? l) ? l
           (: f <l r >l
              (f @ ([op d y] && fpair? g && sfp-bin op) (av2 d y + [['call (sfp-bin op)] (ansd d)] + go r)
                   ([('ucomiss || 'ucomisd) a b] && fpair? g)
                    (av2 a b + (r @ (['set 'eq _] . ['set 'np _] . ['mov d _] . ['and _ _ _] . u)
                                     (acc 'eq (k \ ['set k d]) u + go u)
                                   (['set 'ne _] . ['set 'p _] . ['mov d _] . ['or _ _ _] . u)
                                     (acc 'ne (k \ ['set k d]) u + go u)
                                   (['br c L] . u) (acc c (k \ ['br k L]) u + go u)
                                   (['set c d] . u) (acc c (k \ ['set k d]) u + go u)
                                   _ (lono g ['softcc (two? r ? <r)], [])))
                   ([('cvtss2sd || 'cvtsd2ss) d x] && dsgl? g) ([['movapd d x]] + go r)
                   ((op . _) && fpair? g && elem op '(cvtsi2ss cvtui2ss cvtsi2sd cvtui2sd cvttss2si cvttss2ui cvttsd2si cvttsd2ui))
                    (lono g ['softop op], [])
                   ([op d y] && soft? g && sf-bin1 op)
                    ([['movdrx (A 0) d] ['movdrx (A 1) y] ['cuse (A 0) (A 1)] ['call (sf-bin1 op)] ['movdxr d 'r0]] + go r)
                   ([('cvtsi2ss || 'cvtui2ss) d x] && soft? g)
                    ([['mov (A 0) x] ['cuse (A 0)] ['call (<f = 'cvtsi2ss ? '__aeabi_i2f '__aeabi_ui2f)] ['movdxr d 'r0]] + go r)
                   ([('cvttss2si || 'cvttss2ui) d x] && soft? g)
                    ([['movdrx (A 0) x] ['cuse (A 0)] ['call (<f = 'cvttss2si ? '__aeabi_f2iz '__aeabi_f2uiz)] ['mov d 'r0]] + go r)
                   (['ucomiss a b] && soft? g)
                    ([['movdrx (A 0) a] ['movdrx (A 1) b] ['cuse (A 0) (A 1)]]
                     + (r @ (['set 'eq _] . ['set 'np _] . ['mov d _] . ['and _ _ _] . u)
                              (fcc 'eq (k \ ['set k d]) u + go u)
                            (['set 'ne _] . ['set 'p _] . ['mov d _] . ['or _ _ _] . u)
                              (fcc 'ne (k \ ['set k d]) u + go u)
                            (['br c L] . u) (fcc c (k \ ['br k L]) u + go u)
                            (['set c d] . u) (fcc c (k \ ['set k d]) u + go u)
                            _ (lono g ['softcc (two? r ? <r)], [])))
                   ([op d y] && sf-bin op) (a2 d y + [['call (sf-bin op)] (ansd d)] + go r)
                   [('cvtsi2sd || 'cvtui2sd) d x]
                    ([['mov (A 0) x] ['cuse (A 0)] ['call (<f = 'cvtsi2sd ? '__aeabi_i2d '__aeabi_ui2d)] (ansd d)] + go r)
                   [('cvttsd2si || 'cvttsd2ui) d x]
                    (a1 x + [['call (<f = 'cvttsd2si ? '__aeabi_d2iz '__aeabi_d2uiz)] ['mov d 'r0]] + go r)
                   ['cvtss2sd d x] ([['movdrx (A 0) x] ['cuse (A 0)] '(call __aeabi_f2d) (ansd d)] + go r)
                   ['cvtsd2ss d x] (a1 x + ['(call __aeabi_d2f) ['movdxr d 'r0]] + go r)
                   ['ucomisd a b]
                    (a2 a b + (r @ (['set 'eq _] . ['set 'np _] . ['mov d _] . ['and _ _ _] . u)
                                   (cc 'eq (k \ ['set k d]) u + go u)
                                 (['set 'ne _] . ['set 'p _] . ['mov d _] . ['or _ _ _] . u)
                                   (cc 'ne (k \ ['set k d]) u + go u)
                                 (['br c L] . u) (cc c (k \ ['br k L]) u + go u)
                                 (['set c d] . u) (cc c (k \ ['set k d]) u + go u)
                                 _ (lono g ['softcc (two? r ? <r)], [])))
                   (f . go r))))
       (go l))

   ; v6-M has no float file: each %w splits into core vregs, its high half only where a double
   ; reaches it. every divide owns r0..r3 in holo
   (lov6 g fs)
    (: hi {} los {} his {}
       (dbl? f) (f @ ['ldsd d _ _] d ['movqrr d _ _] d ['stsd _ _ s] s ['movrrq _ _ s] s _ ())
       (mem t x) (peep t x () @ () (lomk g @ n (pin t x n, n)) n n)
       (l x) (mem los x) (h x) (mem his x)
       _ (map (f \ dbl? f @ () () d (pin hi d 1)) fs)
       (prop _) (foldl (c \ f \ (f @ ['movapd d s] (hi s && !(hi d) ? (pin hi d 1, c + 1) c) _ c)) 0 fs @ 0 0 _ (prop 0))
       _ (prop 0)
       (dv op d a b) [['mov 'r0 a] ['mov 'r1 b] ['fix '(r0 r1) '(r0 r1 r2 r3) [op]] ['mov d 'r0]]
       ; a float in a pair: a single in two words; a move through one register holds half of it
       (avs f)
        (f @ (['movapd d s] || ['movss d s]) [['mov (l d) (l s)] ['mov (h d) (h s)]]
             (['ldsd d b o] || ['ldss d b o]) [['ld (l d) b (plo g o)] ['ld (h d) b (phi g o)]]
             (['stsd b o s] || ['stss b o s]) [['st b (plo g o) (l s)] ['st b (phi g o) (h s)]]
             ['movqrr d a b] [['mov (l d) a] ['mov (h d) b]]
             ['movrrq a b s] [['mov a (l s)] ['mov b (h s)]]
             (('cdef || 'cuse) . xs) [(<f . catmap (x \ (lovr? g x && lofr? g x ? [(l x) (h x)] [x])) xs)]
             ((_ . _) && any (x \ lovr? g x && lofr? g x) f) (lono g ['softop <f], [f])
             _ (sp f))
       (sp f)
        (f @ ['movapd d s] ([['mov (l d) (l s)]] + (hi s ? [['mov (h d) (h s)]]))
             ['movss d s] [['mov (l d) (l s)]]
             ['ldsd d b o] [['ld (l d) b (plo g o)] ['ld (h d) b (phi g o)]]
             ['ldss d b o] [['ld (l d) b o]]
             ['stsd b o s] [['st b (plo g o) (l s)] ['st b (phi g o) (h s)]]
             ['stss b o s] [['st b o (l s)]]
             ['movqrr d a b] [['mov (l d) a] ['mov (h d) b]]
             ['movrrq a b s] [['mov a (l s)] ['mov b (h s)]]
             ['movdxr d r] [['mov (l d) r]]
             ['movdrx r s] [['mov r (l s)]]
             ([('div || 'udiv) d a b] && v6m? g) (dv [<f 'r0 'r0 'r1] d a b)
             ; libgcc's divmod, the quotient in r23:r22 and the remainder in r25:r24
             ((op . d . a . b . _) && tf g 'wdivmod && elem op divops)
              [['mov 'r0 a] ['mov 'r1 b] ['fix '(r0 r1) '(r0 r1 r2 r12) [['call (tf g 'wdivmod (elem op '(div rem) ? 0 1))]]]
               ['mov d (elem op '(div udiv) ? 'r1 'r0)]]
             ([('rem || 'urem) d a b _] && v6m? g) (dv [<f 'r0 'r0 'r1 'r2] d a b)
             (('cdef || 'cuse) . xs) [(<f . catmap (x \ (lovr? g x && lofr? g x ? (hi x ? [(l x) (h x)] [(l x)]) [x])) xs)]
             ((_ . _) && any (x \ lovr? g x && lofr? g x) f) (lono g ['softop <f], [f])
             _ [f])
       (catmap (fpair? g ? avs sp) fs))

   ; allocated, then framed: the link, the frame, the saves marker csframe lays out
   (lobuild g f fs9)
    (: (li32 fs) (!(ia32? g) ? fs (map (f \ f @ (['li d k] && cint? k && !(-2147483648 <= k <= 4294967295)) ['li d (k & 4294967295)] _ f) fs))   ; nm's folds run wide
       ; an i386 struct return's ret $4, and a v6-M variadic's jump past its saved block, are a plain
       ; ret to the allocator, laid back after it
       (ret4? f) (f @ ['raw ([194 4 0] || [102 194 4 0])] 1 ['jmpr 'r3] 1 _ 0)
       ret4 (filter ret4? fs9 @ (x . _) x _ ())
       fs0 (: s (lohk g 'soft ()) f1 (s ? (s g fs9) fs9) (tf g 'ret4 ? (map (f \ ret4? f ? '(ret) f) f1) f1))
       (leak? (h . t)) (!(elem h '(fix jmpt)) && any two? t)
       (? (llp? g && (g 'lowhy || any leak? fs0)) (lono g ['pairleak (filter leak? fs0 @ (x . _) x _ ())])
    (mprof 'ra0 (_ \ raentry g (t2nx g fs0 @ fs1 ((sp64? g ? (t2mov g) 1) ((t32f? g ? (t2fimm g) 1) (li32 (getenv "MOON_NONM" @ () (mprof 'nm (_ \ nmall g fs1)) _ (radce g fs1))))))) @ fs
     ((getenv "MOON_LOLOG" @ "2" (map (x \ (putx x, putc 10)) fs) 0),
     mprof 'raplan (_ \ raplan g fs) @ 'bad (lono g 'ra)
       [f2 loc]
        ((getenv "MOON_LOLAW" @ () ()
            _ (rachk g fs f2 loc @ ws
                 (map (w \ (puts ";; lolaw \(<>f) ", putx w, putc 10)) (getenv "MOON_LOLOG" @ () () _ ws),
                  pins g 'lolawn (peep g 'lolawn 0 + 1) 'lolaw ((g 'lolaw) + map (w \ [<>f w]) ws)))),
         ; the target's pass after allocation (x64: a frame load only a compare reads becomes the compare's memory operand)
         (mprof 'rasub (_ \ raunmark (radrl g (rakeep g (dlout g (rasubk g (dlstates g f2 loc) loc)))) @ b0 (lohk g 'post () @ () (ret4 ? (map (f \ f = '(ret) ? ret4 f) b0) b0) p (p g b0)))) @ body
         ((getenv "MOON_LOLOG" @ "2" (puts ";; allocated\n", map (x \ (putx x, putc 10)) body) 0),
             (: F (aup (peep g 'off 0) (tf g 'fal) + (? (ia32? g) 8 (v6m? g) 4 0))
                (rvx? g ? (sibcall g ([['label (name <>f)] '(push lr) '(push fp) ['sub 'sp 'sp F] '(lea fp sp 0) '(saves)] + body) @ 'bad 'bad
                              s9 (lorvf g (g 'sigs <>f @ s (two? s && s 2)) (a4ize s9)))
                   (((a64? g || aa32? g) ? a4ize 1) (sibcall g ([['label (name <>f)]] + (aa32? g && (g 'sigs <>f @ s (two? s && s 2)) ? '((push r3) (push r2) (push r1) (push r0))) + (v6m? g ? ['(push lr) '(push fp) '(push r4) '(lea fp sp 0) ['sub 'sp 'sp F] '(lea r4 sp 0)] (a64? g || aa32? g ? pro-a64 pro4) + [['sub 'sp 'sp F]]) + ['(saves)] + body)))))))))))
   ; avr: in a run of li, a word an earlier one already holds is its movw
   (avlirun fs)
    (: (hit s k) (s @ ([k2 d2] . r) (k2 = k ? d2 (hit r k)) _ ())
       (go fs s) (fs @ (f . u) (f @ (['li d k] && charm? k && d != 'sp && d != 'fp)
                                      (: s2 (filter (p \ p 1 != d) s)
                                         (hit s2 (k & 65535) @ () (f . go u ([(k & 65535) d] . s2)) d0 (['mov d d0] . go u s2)))
                                      _ (f . go u ()))
                     _ ())
       (go fs ()))
   ; riscv links last, so fp is the frame's bottom: the saves laid, each fp slot rebased by the
   ; frame they leave, then a variadic fn's a0-a7 block ahead of the link (avr's ride the stack)
   (lorvf g va fs)
    (csframe g fs @ f2
       (rvslots (lohk g 'perm () @ () f2 p (p g f2 (f2 3 3))) (f2 3 3) @ f3
          (? (va && mp? g) (<f3 . (map (i \ ['st 'sp (4 * i) (argr g i)]) ^(ngp g) + >f3))   ; o32: the caller's home words
             (va && !(tf g 'vaptr)) (wsize g @ w (<f3 . ([['sub 'sp 'sp (8 * w)]] + map (i \ ['st 'sp (vab g + w * i) (argr g i)]) ^(ngp g) + >f3)))
             f3)))
   ; the variadic block's bytes below its first argument register: xtensa's six sit at the top of eight
   (vab g) (xt? g ? 8 0)
   ; t32's vfp, before allocation: a float literal (li t k) (movdxr w t) lays w by vmov #imm where
   ; k encodes in eight bits, and a compare against a +0.0 literal is vcmp #0, the literal going
   ; when nothing else reads it
   (vfpimm? k) (k & 524287 = 0 && ((k >> 25 & 31) @ e (e = 0 && k >> 30 & 1 = 1 || e = 31 && k >> 30 & 1 = 0)))
   (t2fimm g fs)
    (: us {} ds {}
       (cnt t x) (pin t x (peep t x 0 + 1))
       _ (map (f \ (raops g f @ [u d] (map (cnt us) u, map (cnt ds) d) _ 0)) fs)
       ; t read and written there alone; a zero's w is written there alone too. a single no imm8
       ; reaches is fli, t its scratch, which lpool may load from a pool instead
       (lit? t) (peep us t 0 = 1 && peep ds t 0 = 1)
       zs {} zc {}
       _ (foldl (p \ f \ ((p @ ['li t 0] (f @ (['movdxr w t2] && t = t2 && lit? t && peep ds w 0 = 1) (pin zs w 1) _ 0) _ 0), f)) () fs)
       _ (map (f \ (f @ (['ucomiss a z] && a != z && zs z) (cnt zc z) _ 0)) fs)
       (go l)
        (l @ ((['li t k] . ['movdxr w t2] . u) && t = t2 && cint? k && lit? t)
              (: b (k & 4294967295)
                 (? (zs w && peep zc w 0 = peep us w 0) (go u)
                    (vfpimm? b) (['fimm w b] . go u)
                    (['fli w t b] . go u)))
             ((['ucomiss a z] . u) && a != z && zs z) (['ucom0 a] . go u)
             (f . u) (f . go u)
             _ ())
       (go fs))
   ; an sp-only vfp, before allocation: a copy of two vregs neither of which can hold a double's
   ; high half is one vmov.f32. a high half rides in from a double load, a gp pair or a machine
   ; register (a parameter, a call's answer) and on through copies, as lov6 has it
   (t2mov g fs)
    (: hi {}
       (dbl? f) (f @ ['ldsd d _ _] d ['movqrr d _ _] d ['stsd _ _ s] s ['movrrq _ _ s] s
                     (['movapd d s] && !(lovr? g s)) d _ ())
       _ (map (f \ (dbl? f @ () () d (pin hi d 1))) fs)
       (prop _) (foldl (c \ f \ (f @ (['movapd d s] && hi s && !(hi d)) (pin hi d 1, c + 1) _ c)) 0 fs @ 0 0 _ (prop 0))
       _ (prop 0)
       (map (f \ (f @ (['movapd d s] && lovr? g d && lovr? g s && !(hi d) && !(hi s)) ['movss d s] _ f)) fs))
   ; x64, after allocation: a 64-bit op and the zero-extend of its answer are its 32-bit op, where
   ; that is one instruction
   (lo32op fs)
    (fs @ (([op d a b] . ['zx4 x] . u) && x = d && elem op '(add sub and or xor)
           && (a = d || op = 'add || b = d && op != 'sub))
           (['alu4 op d a b] . lo32op u)
          ((['shl d k] . ['zx4 x] . u) && x = d && cint? k && 0 < k < 32)
           (['shl4 d k] . lo32op u)
          (f . u) (f . lo32op u)
          _ ())
   ; after allocation, a full-word load one form alone reads, dying there, folds into it: a copy
   ; loads its copy, an alu op takes the word as its right side (a commuting one as its left)
   (lofuse g fs)
    (: (fold f nx)
        (f @ ['ld X b o]
           (nx @ (['mov Y x] && x = X && Y != X) ['ld Y b o]
                 ([op d a c] && elem op '(add sub and or xor) && c = X && a = d && d != X) ['alurm op 8 d b o]
                 ([op d a c] && elem op '(add and or xor) && a = X && c = d && d != X) ['alurm op 8 d b o]
                 _ ())
           _ ())
       (go l)
        (? !(two? l) l
           (: f <l r (two? >l ? >>l)
              m (two? >l ? (fold f <>l))
              (two? m && dieb? g <>f fs r ? (m . go r) (f . go >l))))
       (go fs))
   ; sp-only vfp, after allocation: a single's copy into d and the op on d after it are one
   ; three-operand op, d = a op b, where b is not d
   (t2op3 g fs)
    (: (go l) (l @ ((['movss d a] . [op d2 b] . u) && d = d2 && b != d && elem op '(addss subss mulss divss))
                    ([(name "\(show op)3") d a b] . go u)
                   (f . u) (f . go u)
                   _ ())
       (sp64? g ? (go fs) fs))
   ; v6-M: a frame slot off r4, the frame's bottom, its size known once csframe has laid the saves
   (lov6s g fs) (!(tpass? g 'lov6s) ? fs (filter (f \ f @ ('sub 'sp 'sp k) (charm? k) _ ()) fs @ ((_ _ _ k) . _) (t16slots fs k) _ fs))
   ; xtensa's literal pool goes last, ahead of the fn's label, where no pass reads the head
   (xtpool g fs) (tpass? g 'xtpool ? (xtla g fs) fs)
   ; an avr interrupt handler: r0, r1 and SREG, then the call-clobbered pairs, kept around the
   ; fn's own frame, r1 zeroed; interrupt opens the gate again (sei) once they are kept; each ret a
   ; reti. a preserve_all fn keeps the pairs alone, but its answer's, and rets. each keeps only Z,
   ; holo's scratch, and the pairs it writes: those its registers name, blkcpy's X, and its callees' -- a
   ; preserve_all fn's or a wrapped helper's answer, __csave's X and Z, an earlier strong fn of the
   ; unit its own (clobs) -- any other call, or an asm, all of them
   (avouts sz) (? (sz < 1) () (sz <= 2) [24] (sz <= 4) [22 24] [18 20 22 24])
   (loisr g fs)
    (? !(tpass? g 'loisr && two? fs) fs
       (: ab (cite 'holo 'avr-bytes) (a mn ops) (ab 'avr5 mn ops)
          pm (cite 'holo 'avr-preg)
          k (peep (g 'isrs) (g 'fn) ())
          gate [(a 'sei ()) (a 'cli ())]
          labs (foldl (t \ f \ (f @ ('label x) (pin t x 1) _ t)) {} fs)
          (nm c) (string? c ? c (show c))
          (rsz f) (<(peep (g 'sigs) f ['void ()]) @ 'void 0 t (tsz g t))
          (cost c0) (: c (nm c0)
                       (? (peep (g 'isrs) c () = 'keep) (avouts (rsz c))
                          (elem c ["__csave" "__csavef"]) [26 30]
                          (starts? c "__crest") ()
                          (peep (cite 'moon 'avr-houts) c () @ () (g 'clobs != () && nelem c (g 'weaks) ? (peep (g 'clobs) c 'all) 'all)
                                                             o (filter (n \ n % 2 = 0) o))))
          (un a b) (b = 'all ? 'all (foldl (x \ p \ (elem p x ? x (p . x))) a b))
          ; a raw ldi writes its own pair; sei and cli none
          (rawc bs) (? (elem bs gate) ()
                       (#bs = 2 && charm? (bs 0) && charm? (bs 1) && bs 1 >> 4 = 14) [(16 + (bs 0 >> 4)) // 2 * 2]
                       'all)
          (walk x acc) (? !(two? x) (peep pm x () @ () acc p (p < 28 && nelem p acc ? (p . acc) acc))
                          (<x = 'raw) (un acc (rawc <>x))
                          (<x = 'call) (un acc (cost <>x))
                          (<x = 'jmp && !(labs <>x)) (un acc (cost <>x))
                          (elem <x '(callr jmpr asm)) 'all
                          (<x = 'cuse) acc
                          (<x = 'blkcpy) (walk >x (un acc [26]))
                          (foldl (a \ y \ (a = 'all ? a (walk y a))) acc x))
          us (g 'hasasm ? 'all (walk fs []))
          _ (g 'clobs != () ? (pin (g 'clobs) (g 'fn) (us = 'all ? 'all (filter (p \ 18 <= p) us))))
          os (k = 'keep ? (avouts (rsz (g 'fn))))
          cs (catall (map (p \ [p (p + 1)]) (filter (p \ nelem p os && (us = 'all || p = 30 || elem p us)) [18 20 22 24 26 30])))
          (ps mn l) (catall (map (n \ a mn [['r n]]) l))
          in ['raw (? (k = 'keep) (ps 'push cs)
                      (catall [(ps 'push [0 1]) (a 'in [['r 0] ['im 0x3f]]) (ps 'push [0]) (a 'eor [['r 1] ['r 1]])
                               (ps 'push cs) (k = 'interrupt ? (a 'sei ()) ())]))]
          out ['raw (? (k = 'keep) (catall [(ps 'pop (rev cs)) (a 'ret ())])
                       (catall [(ps 'pop (rev cs)) (ps 'pop [0]) (a 'out [['im 0x3f] ['r 0]]) (ps 'pop [1 0]) (a 'reti ())]))]
          (go l) (l @ (f . u) (? (f = '(ret)) (out . go u) (f @ ('label _) (f . in . map (x \ x = '(ret) ? out x) u) (f . go u))) _ ())
          (k = () ? fs (go fs))))
   ; avr -Os: the saves ride __csave and __crestL when that lays fewer bytes than the pushes and
   ; pops. __csave runs first, above any frame record; each exit's pops (csframe's run mirrored) go,
   ; its frame comes down, and __crestL lays the ret. a frame of at most 255 bytes rides the helpers
   ; too (__csavef, __crestf), saves or none. the helper pushes 18 - L bytes between the return and
   ; the frame record, so what fp reads from the record up (the return, stack params) moves by that.
   ; an interrupt handler keeps its own
   (avcsv g fs)
    (? !(tpass? g 'avcsv && (osz? g || xkask? g 'cpro) && !(xkask? g 'ncp) && peep (g 'isrs) (g 'fn) () = ()) fs
       (: cs (csregs g) fb (fbase g)
          (pu? f) (two? f && <f = 'push && elem <>f cs)
          (po? f) (two? f && <f = 'pop && elem <>f cs)
          (td? f) (f @ ('lea 'sp _ _) 1 ('pop x) (elem x ['lr fb]) _ ())     ; the frame coming down
          (tk p l) (two? l && p <l ? (<l . tk p >l) ())
          (pre l) (? (!(two? l) || pu? <l) () (<l . pre >l))
          hd (pre fs) ps (tk pu? (drop #hd fs)) rest (drop (#hd + #ps) fs)
          rg (map (f \ <>f) ps) n #rg
          pops (map (r \ ['pop r]) (rev rg))
          pm (cite 'holo 'avr-preg)
          lo (foldl (a \ r \ min a (pm r)) 18 rg)
          dl (18 - lo)
          ; the frame's size, when hd sets fp
          nf (? (any (f \ f = ['lea fb 'sp 0]) hd) (foldl (a \ f \ (f @ ('sub 'sp 'sp k) k _ a)) 0 hd))
          ; hd as the label and the frame's own forms, which __csavef lays
          ff (nf != () && charm? nf && nf <= 255 && two? hd && (<hd @ ('label _) 1 _ ())
              && all (f \ (f @ ('push x) (elem x ['lr fb]) ('sub 'sp 'sp _) 1 _ (f = ['lea fb 'sp 0]))) >hd)
          (reb f) (: bp (two? f ? (peep a4base <f -1) -1) up (two? f ? (peep uoff <f -1) -1)
                     (bp >= 0 && up >= 0 && f bp = fb && charm? (f up) && nf + 2 <= f up ? (reop f up (f up + dl)) f))
          (ldi r k) ['raw (cite 'holo 'avr-bytes 'avr5 'ldi [['r r] ['im k]])]
          cl (name "__crest\(lo)")
          (ex? l) (po? <l || (!(two? rg) && td? <l))
          (go l)                                        ; -> [forms exits] | 'bad
           (? !(two? l) [() 0]
              (pu? <l) 'bad
              (ex? l) (: k (tk po? l) t (tk td? (drop #k l))
                         (k != pops || (ff && nelem ['lea 'sp fb nf] t) || (drop (#k + #t) l @ (('ret) . _) 0 _ 1) ? 'bad
                            (go (drop (#k + #t + 1) l) @ 'bad 'bad
                               [o e] [((ff ? [['lapm 'r12 cl] (ldi 30 nf) ['jmp '__crestf]] (t + [['jmp cl]])) + o) (e + 1)])))
              (go >l @ 'bad 'bad [o e] [((nf != () ? (reb <l) <l) . o) e]))
          (? !(two? ps || ff) fs
             (go rest @ 'bad fs
                [o e] (? ff (8 + 10 * e < 4 * n + 26 + e * (4 * n + 22) ? ([<hd (ldi 26 lo) (ldi 27 nf) ['call '__csavef]] + o) fs)
                         (6 + 4 * e < 4 * n + e * (4 * n + 2)) ([<hd (ldi 26 lo) ['call '__csave]] + >hd + o)
                         fs)))))
   ; avr: Z kept across a run of loads and stores: one off a base at a reach of ldd's displacement
   ; leaves the base's pair in Z (holo's av-at), so the next one off that pair reads through 'z and
   ; lays no movw. a frame slot in reach keeps Z; any other form, or a label a jump may reach, forgets it
   (lozr g fs)
    (? (!(tpass? g 'lozr) || abl? g 'lozr) fs
       (: pm (cite 'holo 'avr-preg)
          lds '(ld ld2 ldu2 ld1 ldu1 ldb)
          sts '(st st2 st1)
          (dl? f) (f @ ('label nm) (starts? (show nm) ".dl") _ ())
          (wd o) (elem o '(ld1 ldu1 ldb st1) ? 1 2)
          (go l zb)
           (l @ (f . u)
              (? (dl? f) (f . go u zb)
                 !(two? f && #f = 4 && (elem <f lds || elem <f sts)) (f . go u ())
                 (: ld (elem <f lds)
                    b (ld ? (f 2) (f 1)) off (ld ? (f 3) (f 2))
                    p (peep pm b ())
                    dp (ld ? (peep pm (f 1) ()) ())
                    near (charm? off && 0 <= off && off + wd <f <= 64)
                    f2 (p != () && p = zb && near ? (ld ? [<f (f 1) 'z off] [<f 'z off (f 3)]) f)
                    z2 (? (b = 'fp) (near ? zb ())
                          (p = () || p = 28 || !near) ()
                          p)
                    (f2 . go u (ld && dp != () && dp = z2 ? () z2))))
              _ ())
          (go fs ())))
   ; the frame and emit tail
   (lotail g ir)
    (ir = 'bad ? 'bad (loisr g (lozr g (avcsv g (dp 'final (xtpool g (fldcut g (thunks g (pushsv g (rjoin g (t2pm g (absg g (rawclean (a64sp g (twmv g (bprot g (frrec g (swrap g
     (tailarm g (kelse g (jmpm g (csdrop g (cskeep g (rvunframe g (unframe g (lov6s g (csframe g (t2op3 g (deadlabk (cg-refs (g 'fasecs) {}) (tpass? g 't16la ? (t16la ir) ir))))))))))))))))))))))))))))))
)) ; module 'moon
