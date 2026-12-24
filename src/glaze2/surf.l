; csurf: core -> the surface ev hands the glaze, as cana prints it. a binder is spelled by nm, a
; let's cells laid first: a box per cell, a cell's row a pin, its read a cellread.
; mk 1 keeps the marks, as the text ana walks does; mk 0 is plain, as a lambda's stashed text
(: sg (cite 'guts) scn (sg 'cellnew) scr (sg 'cellread) sgv (sg 'gv)
   sti (sgv 'iop 0) sta (sgv 'apx 0) snf (sg 'nifop)
   ; a call the printer lays itself, a cell's, marked as a spliced value head is: a nif by its op,
   ; a closure the optimistic apply
   (smk mk v as) (? (mk != 1) (v . as)
                    (: w (snf v) (charm? w && w != 0 ? (sti . w . as) (sta . 0 . v . as))))
   (csq v) (v == () || !(nom? v || mint? v || two? v) ? v ['\ v])
   (csb? b) (cbkind b == 'cell || cbkind b == 'gcell)   ; read off a box
   (csbx nm b) (cbkind b == 'gcell ? (cbm b) (nm b))      ; its box's spelling: a gcell's name is its global's
   (csurf mk nm y) (: (go e) (csurf mk nm e) (y @
     ['const v] (csq v)
     ['quote v] ['\ v]
     ['fold v h] (mk == 1 ? (csq v) (go h))                 ; the head fold chose, marked; as written, plain
     ['local b] (csb? b ? (smk mk scr [(csbx nm b) ['\ (cbname b)]]) (nm b))
     ['global n v] n
     ['late n] n
     ['iop op h as] (mk == 1 ? (sti . op . map go as) (go h . map go as))
     ['apx n h as] (mk == 1 ? (sta . n . go h . map go as) (go h . map go as))
     ['if t a e] (e = ['const ()] ? ['? (go t) (go a)] ['? (go t) (go a) (go e)])   ; no else, as most text has none
     ['lam ps _ b] ('\ . map nm ps + [(<b == 'lam ? [(go b)] (go b))])   ; a lambda body stays its own lambda
     ['let rows b _] (': . cslet mk nm rows b)
     (scare 'core-surf y)))
   ; the cells of a let's rows, in row order
   (cscells rows) (foldl (a \ r \ (: v <r (csb? v && !(any (== v) a) ? (a + [v]) a))) () rows)
   ; a let's binding list, its body always there: a body-less one answers its last name
   (cslet mk nm rows b) (: (go e) (csurf mk nm e)
     (catmap (c \ [(csbx nm c) (cbout c @ () (smk mk tablet [0]) o (smk mk scn [['\ (mint 0) (go o)]]))]) (cscells rows)
      + catmap (r \ (: v <r d (go <>r) as [(csbx nm v) ['\ (cbname v)]] p ['_ (smk mk pin (as + [d]))]
                       (cbkind v @ 'cell p 'gcell (p + [(nm v) (smk mk scr as)]) [(nm v) d]))) rows
      + [(go b)]))
   ; csnames: the spelling of each binder under y, cana's rule. a global's is its name and a
   ; cell's box its mint; another keeps its name but where a binder in scope spells it, there
   ; its mint, so no name in the text shadows another
   (csnames y) (: t {}
     (sp S b) (: n (cbname b)
                 s (? (cbkind b == 'glob || cbkind b == 'gcell) n
                      (cbkind b != 'cell && (nom? n || mint? n) && !(elem n S)) n
                      (cbm b))
                 (pin t (cbm b) s, s . S))
     (w S e) (e @
       ['iop _ h as] (each (h . as) (w S))
       ['apx _ h as] (each (h . as) (w S))
       ['if c a b] (each [c a b] (w S))
       ['lam ps _ b] (w (foldl sp S ps) b)
       ['let rows b _] (: S2 (foldl sp S (foldl (a \ r \ (any (== <r) a ? a (a + [<r]))) () rows))
         _ (each (cscells rows) (c \ (cbout c @ () 0 o (w S2 o))))
         _ (each rows (r \ w S2 <>r))
         (w S2 b))
       0)
     _ (w () y)
     (b \ peep t (cbm b) (cbname b)))
   _ 0)
