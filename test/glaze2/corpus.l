; test/glaze2/corpus.l: the corpus run one way, G2MODE base (ev each form) or print (ev core printed
; back: what core means), over the files in G2FILES; the lane compares the stdouts.
; G2DEBUG marks each form on stderr before it runs
(borrow 'posix)

(: cpr (cite 'glaze2 'cpr)  lo (cite 'guts 'ev-lower)
   mode (getenv "G2MODE")
   dbg (getenv "G2DEBUG" @ v (string? v && 0 < #v))
   (words s) (s @ "" () (w + " " + r) (w . words r) [s])
   (fget p) (: q (open p "r") s (slurp q) (close q, s))
   (one f) (mode @ "base" (ev f) (ev (cpr (cres (lo f)))))
   (mark p i) (say err ("G2 " + p + " " + show i + "\n"), flush err)
   ; a form that fails a test is named, and the failure cleared so the run goes on
   cgv (cite 'guts 'gv)
   (after p i f) (cgv 'test_get 0 @ 0 0
                   g (two? (g 'fail) ? (: _ (say err ("G2 FAIL " + p + " " + show i + " " + cut (show (g 'fail)) + "\n"))
                                        ((cgv 'test_set 0) 'fail ()))
                        0))
   (cut s) (#s < 300 ? s (snip s 0 300))
   (each (words (getenv "G2FILES"))
     (p \ (: fs (reads (fget p)) (each (zip ^#fs fs) (z \ (dbg ? (mark p <z, one >z, after p <z >z) (one >z))))))))
