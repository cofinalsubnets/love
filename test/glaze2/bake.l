; test_glaze2_bake's questions of an image baked from the egg under LOVE_GLAZE=2 (test/gate/g2bake.sh)
; the closures met before the glaze2 module waited in a queue: all drained, some to a native, some left to ev
(: f (ev 'fires)  T (cite 'glaze2 'g2st)  n (peep f 'g2qn 0)  e (peep f 'g2qe 0)
   ; a library word through a value the compiler cannot see through, and a glued accessor inline
   ws {'map map 'filter filter 'foldl foldl}
   (acc p) (<p + <>p)
   ok [(peep f 'g2q 0 == ()) (n > 0) (e > 0) (peep T 'nat 0 > 0)
       ((ws 'map) (+ 1) [1 2 3] = [2 3 4]) ((ws 'filter) (x \ x > 1) [1 2 3] = [2 3]) ((ws 'foldl) (+) 0 [1 2 3] = 6)
       (acc [3 4] = 7)]
   (puts ("g2bake " + show ok + " drained " + show n + " left " + show e + "\n")))
