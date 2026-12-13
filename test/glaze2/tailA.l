; test/glaze2/tailA.l: vlo's answer laid by glaze2's frame, allocated by tail A and assembled
; for this arch; g2tail answers [forms bytes], or 'bad where ra or holo refuses, or 'spill. G2TAIL names
; the passes (dce or nm), or lin for tail B (src/love/glaze2/lin.l), which answers 'back too
(: G2 (cite 'glaze2)  frame (G2 'frame)  tctx (G2 'tctx)  tailA (G2 'tailA)
   tgt love-arch  row ((cite 'glaze 'targets) tgt)  asmt (cite 'glaze 'asmt)
   passes (getenv "G2TAIL" = "nm" ? '(nm) ())
   lin (getenv "G2TAIL" = "lin")
   (swap T fs) (map (f \ f @ ['ret] ['jmpr T] ['la d L] ['lar d L] _ f) fs)
   (g2tail r) (: g (tctx tgt)
     o {'mk (lin ? (_ \ mint 0) (_ \ (cite 'moon 'lomk) g)) 'row row 'w (row 'word) 'ro (reach-offset 0) 'miss 0}
     fs ((frame r o) 'fs)
     a (lin ? ((G2 'tailB) row fs) (tailA g passes fs))
     (a == 'bad || a == 'back || a == 'spill ? a (: by (asmt tgt (swap (row 'tmp) a)) (two? by ? [#a #by] 'bad)))))
