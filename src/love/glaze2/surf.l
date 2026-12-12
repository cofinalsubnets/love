; csurf: core -> the surface ev hands the glaze. a binder is spelled by nm, a let's cells laid as
; boxfix lays them: a box per cell first, a cell's row a pin, its read a cellread.
; mk 1 keeps feel's marks, as a walked surface does; mk 0 is plain text, as a stashed lambda's;
; mk 2 is plain with every let as written, a cell a name bound twice: a lambda with no let over
; it, whose text no boxfix has reached
(: sg (cite 'guts) scn (sg 'cellnew) scr (sg 'cellread) sgv (sg 'gv)
   sti (sgv 'iop 0) sta (sgv 'apx 0) snf (sg 'nifop)
   ; a call the printer lays itself, a cell's, marked as feel marks a spliced value head: a nif by
   ; its op, a closure the optimistic apply
   (smk mk v as) (? (mk != 1) (v . as)
                    (: w (snf v) (charm? w && w != 0 ? (sti . w . as) (sta . 0 . v . as))))
   (csq v) (v == () || !(nom? v || mint? v || two? v) ? v ['\ v])
   (csurf mk nm y) (: (go e) (csurf mk nm e) (y @
     ['const v] (csq v)
     ['local b] (cbkind b @ 'cell (mk == 2 ? (nm b) (smk mk scr [(nm b) ['\ (cbname b)]])) 'glob (cbname b) (nm b))
     ['global n v] n
     ['late n] n
     ['app h as] (go h . map go as)
     ['prim v as] (csq v . map go as)
     ['iop op h as] (mk == 1 ? (sti . op . map go as) (go h . map go as))
     ['apx n h as] (mk == 1 ? (sta . n . go h . map go as) (go h . map go as))
     ['if t a e] (e = ['const ()] ? ['? (go t) (go a)] ['? (go t) (go a) (go e)])   ; no else, as most text has none
     ['lam ps _ b] ('\ . map nm ps + [(<b == 'lam ? [(go b)] (go b))])   ; a lambda body stays its own lambda
     ['let rows b _] (': . cslet mk nm rows b)
     (scare 'core-surf y)))
   ; the cells of a let's rows, in row order
   (cscells rows) (foldl (a \ r \ (: v <r (cbkind v == 'cell && !(any (== v) a) ? (a + [v]) a))) () rows)
   ; a let's binding list, its body always there: a body-less one answers its last name
   (cslet mk nm rows b) (: (go e) (csurf mk nm e)
    (mk == 2 ? (catmap (r \ [(cbkind <r == 'glob ? (cbname <r) (nm <r)) (go <>r)]) rows + [(go b)])
     (catmap (c \ [(nm c) (cbout c @ () (smk mk tablet [0]) o (smk mk scn [['\ (mint 0) (go o)]]))]) (cscells rows)
      + catmap (r \ (: v <r d (go <>r)
                       (cbkind v @ 'cell ['_ (smk mk pin [(nm v) ['\ (cbname v)] d])] 'glob [(cbname v) d] [(nm v) d]))) rows
      + [(go b)])))
   ; csnames: the spelling of each binder under y. a param and a let's name keep theirs and a
   ; cell's box is a mint. fresh 1: a let's name spelled as one in scope at its let takes a mint,
   ; since the glaze gives a name one slot wherever it is bound and refuses such a let
   (csnames fresh y) (: t {} none (mint 0)
     (w sc e) (e @
       ['app h as] (each (h . as) (w sc))
       ['prim _ as] (each as (w sc))
       ['iop _ h as] (each as (w sc))
       ['apx _ h as] (each (h . as) (w sc))
       ['if c a b] (each [c a b] (w sc))
       ['lam ps _ b] (: _ (each ps (p \ pin t (cbm p) (cbname p))) (w (map cbname ps + sc) b))
       ['let rows b _] (:
         _ (each rows (r \ (: v <r n (cbname v)
              (? (peep t (cbm v) none !== none) 0
                 (cbkind v == 'cell) (pin t (cbm v) (mint 0))
                 (cbkind v == 'glob) (pin t (cbm v) n)
                 (pin t (cbm v) (fresh && elem n sc ? (mint 0) n))))))
         sc2 (map (r \ t (cbm <r)) rows + sc)
         _ (each rows (r \ w sc2 <>r))
         (w sc2 b))
       0)
     _ (w () y)
     (b \ peep t (cbm b) (cbname b)))
   _ 0)
