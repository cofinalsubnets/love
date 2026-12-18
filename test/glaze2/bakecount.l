; test_glaze2_bake's workload on the counting image: a word made before the glaze2 module, called
; through a table, counts from the image's zero
(: ws {'map map}  (go i) (i < 40 ? (: _ ((ws 'map) (+ i) [1 2 3]) (go (i + 1))) 0) (go 0))
