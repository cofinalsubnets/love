; test/glaze2/verdict.l: what the glaze answers at its hook, a line per call, for two binaries to
; be diffed by. the real natjit runs and its answer stands; the line is the form, the call in it,
; the arity, the text's size, whether it compiled, whether the text was stashed, and alets'
; answer and the op words its names mask. G2PLAIN: the unmarked text asked as well, a last column.
; over the files in G2FILES, lines to stderr as "G2V ..". run with LOVE_GLAZE_HOT=now
(borrow 'posix)

(: g2v {'real natjit 'f 0 'n 0 'rec 0})
(ev '(: (g2suf? s t) (? (s == t) 1 (atom? s) 0 (g2suf? >s t))
        (g2st s l) (? (atom? l) 0 (g2suf? s >>(cap l)) 1 (g2st s >l))))
(ev '(: (natjit e s a gv farq lamsup nm iop apx inl rootc)
        (: r ((g2v 'real) e s a gv farq lamsup nm iop apx inl rootc)
           _ (pin g2v 'ti iop) _ (pin g2v 'ta apx)
           _ (? (g2v 'rec == 0) 0 ((g2v 'rec) e s a r (g2st s (peep rootc 'src ())) (k \ (g2v 'real) e k a gv farq lamsup nm iop apx inl rootc)))
           r)))

(: letc (peep (cite 'glaze) 'letc () @ () (cite 'guts 'letc) m m)
   gl (cite 'glaze) alets (gl 'alets) opn (gl 'aopnames) aopn (gl 'aopn) aopv (gl 'aopv)
   plain (getenv "G2PLAIN" @ v (string? v && 0 < #v))
   (fget p) (: q (open p "r") s (slurp q) (close q, s))
   (words s) (s @ "" () (w + " " + r) (w . words r) [s])
   (csize e) (two? e ? (1 + csize <e + csize >e) 0)
   (q? x) (two? x && <x == '\ && two? >x && atom? >>x)
   ; a walked let as the let it is
   (unl x) (? (atom? x || q? x) x (<x == letc) (': . map unl >>x) (map unl x))
   ; the text with no marks: an op by its word, an apply its head and args
   (unm x) (? (atom? x || q? x) x
              (<x == letc) (': . map unm >>x)
              (<x == g2v 'ti && two? >x) (: w (aopn <>x aopv) ((w ? w <>x) . map unm >>x))
              (<x == g2v 'ta && two? >x && two? >>x) (map unm >>x)
              (map unm x))
   (lets b) (: l (alets (unl b) ()) (l == 'bad ? 'bad #l))
   (mask ps b) (: l (alets (unl b) ()) env (ps + (l == 'bad ? () l)) #(filter (n \ elem n env) opn))
   (rec e s a r st again) (:
     ps (init >s) b (last >s)
     _ (pin g2v 'n (g2v 'n + 1))
     (say err ("G2V " + show (g2v 'f) + " " + show (g2v 'n) + " " + show a + " " + show (csize s) + " " + (r == e ? "D" "C")
               + " " + show st + " " + show (lets b) + " " + show (mask ps b)
               + (plain ? (" " + (again (unm s) == e ? "D" "C")) "") + "\n")))
   (one f) (: _ (pin g2v 'f (g2v 'f + 1)) _ (pin g2v 'n 0) (ev f))
   _ (pin g2v 'rec rec)
   (each (words (getenv "G2FILES")) (p \ (say err ("G2V file " + p + "\n"), each (reads (fget p)) one))))
