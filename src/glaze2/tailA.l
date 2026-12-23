; tailA: moon's allocator over a frame's lo forms, stage 1's mooncc route. (tctx tgt) is a
; fresh context; the frame lays vlo's v forms as lo forms over its vregs (lomk) and labels
; (nlab), and (tailA g passes fs) answers them allocated, or 'bad where ra refuses, or 'spill
; where ra ran out of registers: a spill is r4-relative, and a native has no machine frame.
; after that check, t32's q4 (moon's name for the real r4) is spelled r4. passes is
; moon's middle end to run before ra: () for radce alone, or (nm) for nmall. moon is cited at
; each call, since the glaze loads before moon is reachable
(module 'glaze2
(: (mo k) ((cite 'moon) k)
   (tctx tgt) (: g {'n 0 'tgt tgt 'abl ((mo 'ablenv) 0) 'census ((mo 'cenv) 0) 'fns {} 'sigs {} 'inl {} 'glob {} 'off 0
                    'mo [() () () () () () () () () () () () () () () () () ()]}
                 m (2 ** (8 * (mo 'wsize) g - 1))
                 (pin g 'nmlim [-m m]))
   (names? x r) (? (x == r) 1 (two? x) (names? <x r || names? >x r) 0)
   (q4 x) (? (x == 'q4) 'r4 (two? x) (q4 <x . q4 >x) x)
   ; a product and its flag over fixed registers, which ra takes whole
   (mulf f) (f @ ['mulf p o a b _] (: L (mint 0) E (mint 0)
                    [['mov 'r0 a] ['mov 'r1 b] ['fix '(r0 r1) '(r0 r1 r2) [['mulo 'r0 'r0 'r1 'r2 L] '(li r1 0) ['jmp E] ['label L] '(li r1 1) ['label E]]]
                     ['mov p 'r0] ['mov o 'r1]])
                 _ [f])
   ; the frame names g hp sp by their registers; ra wants them vregs, taken at each cdef and put back at each cuse
   (roles g fs) (: row ((cite 'glaze 'targets) (g 'tgt)) rs [(row 'g) (row 'hp) (row 'sp)] vs (map (_ \ (mo 'lomk) g) rs)
                   (sb x) (? (two? x) (sb <x . sb >x) (x == <rs) <vs (x == rs 1) (vs 1) (x == rs 2) (vs 2) x)
                   in (map (z \ ['mov <z >z]) (zip vs rs)) out (map (z \ ['mov >z <z]) (zip vs rs))
                   (catmap (f \ (? (<f == 'cdef) (f . in) (<f == 'cuse) (out + [f]) [(sb f)])) fs))
   (tailA g passes fs0) (: fs (catmap mulf (roles g (filter (f \ <f != 'loop) fs0)))  m (? (elem 'nm passes) ((mo 'nmall) g fs) ((mo 'radce) g fs))
                          a ((mo 'raall) g ((mo 'raentry) g m))
                          (? (a == 'bad) 'bad (names? a 'r4) 'spill (q4 a)))))
