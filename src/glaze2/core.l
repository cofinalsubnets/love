; core's printer: core -> love source, binders as mints, cells explicit. core and its resolver
; (cres, the binder rows) are ev.l's. a glaze2 member: the hook prints an inner lambda's twin
(module 'glaze2
(: cg (cite 'guts)
   ccellnew (cg 'cellnew) ccellread (cg 'cellread)
   (cbake v) (v == () || !(nom? v || two? v) ? v ['\ v])
   (cpr y) (y @
     ['const v] (cbake v)
     ['quote v] ['\ v]
     ['fold _ h] (cpr h)
     ['local b] (cbkind b @ ('cell || 'gcell) [ccellread (cbm b) ['\ (cbname b)]] 'glob (cbname b) (cbm b))
     ['global n v] n                                   ; by name: ev folds it as it folds the source
     ['late n] n
     ['self] 'self                                     ; the closure as entered
     ['iop _ h as] (cpr h . map cpr as)                ; the head it folded from: ev folds it again
     ['apx _ h as] (cpr h . map cpr as)
     ['if t a e] ['? (cpr t) (cpr a) (cpr e)]
     ['lam ps _ b] ('\ . map cbm ps + [(<b == 'lam ? [(cpr b)] (cpr b))])   ; a lambda body stays its own lambda
     ['let rows b bl] (cplet rows b bl)
     (scare 'core-print y))
   ; a cell is bound to its box first, pinned at its rows, a gcell's row defining its global off it
   (cplet rows b bl) (: cs (foldl (a \ r \ (: v <r (elem (cbkind v) '(cell gcell) && !(elem v a) ? (a + [v]) a))) () rows)
     (': . catmap (c \ [(cbm c) (cbout c @ () [tablet 0] o [ccellnew ['\ (mint 0) (cpr o)]])]) cs
          + catmap (r \ (: v <r p ['_ ['pin (cbm v) ['\ (cbname v)] (cpr <>r)]]
                         (cbkind v @ 'cell p 'gcell (p + [(cbname v) [ccellread (cbm v) ['\ (cbname v)]]])
                                     'glob [(cbname v) (cpr <>r)] [(cbm v) (cpr <>r)]))) rows
          + (bl && any (r \ elem (cbkind <r) '(glob gcell)) rows ? () [(cpr b)])))   ; a local body-less let answers its last name
   _ 0)
)
