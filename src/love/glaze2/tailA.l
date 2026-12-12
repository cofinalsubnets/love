; tailA: moon's allocator over a frame's lo forms, stage 1's mooncc route. (tctx tgt) is a
; fresh context; the frame lays vlo's v forms as lo forms over its vregs (lomk) and labels
; (nlab), and (tailA g passes fs) answers them allocated, or 'bad where ra refuses. passes is
; moon's middle end to run before ra: () for radce alone, or (nm) for nmall. moon is cited at
; each call, since the glaze loads before moon is reachable
(module 'glaze2
(: (mo k) ((cite 'moon) k)
   (tctx tgt) (: g {'n 0 'tgt tgt 'abl ((mo 'ablenv) 0) 'census ((mo 'cenv) 0) 'fns {} 'sigs {} 'inl {} 'glob {} 'off 0
                    'mo [() () () () () () () () () () () () () () () () () ()]}
                 m (2 ** (8 * (mo 'wsize) g - 1))
                 (pin g 'nmlim [-m m]))
   (tailA g passes fs) (: m (? (elem 'nm passes) ((mo 'nmall) g fs) ((mo 'radce) g fs))
                          ((mo 'raall) g ((mo 'raentry) g m)))))
