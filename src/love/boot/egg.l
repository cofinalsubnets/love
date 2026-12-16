; boot -- a cold start off the book's deflated texts. the first form runs on C's own evaluator,
; so prefix forms only: prel (ev's half riding it), again on the ev it answers, then post on
; that ev. the rest run on it: ev's kinds, the glaze where the book holds one, the mop. io.c's egg is
; this over plain texts. each row leaves the book once read: nothing in an image may hold one
(: (z s) (lib () 'gz 'inflate s 0)
   (sit e x t) (: r (sound t) (? (two? r) (sit e (e (cap r)) (cup r)) x))
   p (z cat-prel)
   e (sit (sit ev () p) () p)
   _ (pin book 'ev e)
   _ (pull book 'cat-prel 0)
   _ (pull book 'cat-post 0)
   (sit e () (z cat-post)))
(cpkindfill 0)                  ; ev's kind table again, show bound now
(glaze-in ())
(mop ())
