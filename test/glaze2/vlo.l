; test/glaze2/vlo.l: vlo over every lambda of the files in G2FILES, each form's core and the
; lambdas inside it; any scare is named. prints G2 VLO with the lambdas and forms lowered
(borrow 'posix)
(: lo (cite 'guts 'ev-lower)  cres (cite 'guts 'cres)
   (words s) (s @ "" () (w + " " + r) (w . words r) [s])
   (fget p) (: q (open p "r") s (slurp q) (close q, s))
   st {'lam 0 'fs 0 'bad 0}
   ; every lam node under y, outermost first
   (lams y) (? (atom? y) ()
     (<y == 'lam) (y . lams (y 3))
     (<y == 'let) (catmap (r \ lams (r 1)) (y 1) + lams (y 2))
     (<y == 'if) (lams (y 1) + lams (y 2) + lams (y 3))
     (<y == 'iop || <y == 'apx) (lams (y 2) + catmap lams (y 3))
     (<y == 'fold) (lams (y 2))
     ())
   ; a module's forms are its body's, each ev'd on its own
   (one p i f) (two? f && <f == 'module ? (each >>f (x \ one p i x)) (one1 p i f))
   (one1 p i f) (trap (_ \ (: y (cres (lo f))
                    (each (lams y) (l \ (: r (vlo l) (pin st 'lam (st 'lam + 1), pin st 'fs (st 'fs + #(r 'fs))))))))
                 0 (a \ b \ (pin st 'bad (st 'bad + 1), say err ("G2 VLO-SCARE " + p + " " + show i + " " + snip (show [a b]) 0 (min 200 #(show [a b])) + "\n"))))
   _ (each (words (getenv "G2FILES"))
       (p \ (: fs (reads (fget p)) (each (zip ^#fs fs) (z \ one p <z >z)))))
   _ (say err ("G2 VLO " + show (st 'lam) + " lambdas, " + show (st 'fs) + " forms, " + show (st 'bad) + " scares\n"))
   0)
