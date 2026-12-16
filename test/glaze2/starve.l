; test/glaze2/starve.l: a native that applies its argument to itself in tail position, forever, beside
; a peer that must still finish: each such call takes the fair's turn, or the peer never runs and
; the gate's clock ends this. the peer prints and leaves for both
(: G2 (cite 'glaze2)  vcore (G2 'vcore)  vlo (G2 'vlo)  frame (G2 'frame)  tctx (G2 'tctx)  tailA (G2 'tailA)
   nifx (cite 'glaze 'nifx)  tgt love-arch  row ((cite 'glaze 'targets) tgt)
   lin (getenv "G2TAIL" = "lin")
   (inst src) (: g (tctx tgt) r (vlo (vcore src))
     fr (frame r (pins {} 'mk (lin ? (_ \ mint 0) (_ \ (cite 'moon 'lomk) g)) 'row row 'w (row 'word) 'ro (reach-offset 0)))
     al (lin ? ((G2 'tailB) row (fr 'fs)) (tailA g () (fr 'fs)))
     _ (two? al ? 0 (scare 'starve-tail al))
     sw (map (f \ f @ ['ret] ['jmpr (row 'tmp)] ['la d L] ['lar d L] _ f) al)
     (nifx (cask ((cite 'glaze 'asmt) tgt sw)) (ev 'ev src) (fr 'ar) ()))
   a (inst '(\ s (s s)))  b (inst '(\ t (t t)))
   _ (nat? a && nat? b ? 0 (scare 'starve-not-native 0))
   _ (twirl (_ \ (: (go k) (k < 1000 ? (rest 0, go (k + 1)) (puts "glaze2-starve: ok\n", quit 0)) (go 0))) ())
   (a b))
