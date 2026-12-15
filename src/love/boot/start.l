; start -- a hosted cold start off the book, read a form at a time: the hatch, the glaze, the
; mop, the spawn doors. the first form runs on C's own evaluator, so core forms only; past
; the hatch ev is ev.l's. LOVE_NO_MOP keeps the internal names (egg.l)
(: _ (? (getenv "LOVE_NO_MOP") (pin book 'nomop 1) 0)
   _ (pin book 'latemop 1)                       ; the egg leaves its mop here, run past the glaze
   (ev (cap (sound (book 'cat-hatch)))))

; the glaze, unless LOVE_NO_GLAZE: an egg that never loads it, as an unglazed arch's, for an
; image a core that cannot enter the natives will wake. then its own borrow of holo, the book
; layer under the head, goes
(: g (peep book 'cat-glaze ())
   (run t) (sound t @ r (two? r ? (ev <r, run >r) (r == 'torn ? (scare 'unfinished-form ()) 0)))
   _ (pull book 'cat-glaze 0)
   (string? g && !(getenv "LOVE_NO_GLAZE") ?
      (: _ (run ((cite 'gz 'inflate) g 0))
         s (stack ())
         (two? >s ? (setstack (<s . >>s)) 0))))

(latemop ())                                     ; the egg's mop

(: spawn0 spawn  spawnio0 spawnio  spawnmap0 spawnmap  wait0 wait
   tether0 tether  still0 still
   seat-doors (: t (tablet 6) _ (pin t 0 spawn0) _ (pin t 1 spawnio0)
                 _ (pin t 2 spawnmap0) _ (pin t 3 wait0)
                 _ (pin t 4 tether0) _ (pin t 5 still0) t)
   (spawn argv) (peep seat-doors 0 0 argv)
   (spawnio argv i o e cl pg fg) (peep seat-doors 1 0 argv i o e cl pg fg)
   (spawnmap argv fdm cl pg fg) (peep seat-doors 2 0 argv fdm cl pg fg)
   (wait p) (peep seat-doors 3 0 p)
   (tether argv) (peep seat-doors 4 0 argv)
   (still p sig) (peep seat-doors 5 0 p sig))

; a bake pulls book past the crew, and bake-calls with it: the glaze's while the crew bakes
(: _ (pull book 'nif 0)
   _ (pull book 'nifx 0)
   _ (pull book 'cat-start 0)
   b (book 'start-bake)
   _ (pull book 'start-bake 0)
   (b ? 0 (pull book 'book 0)))
