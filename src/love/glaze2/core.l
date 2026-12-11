; core: one resolved tree, every read pointing at its binder. made from ev-lower's output.
; nodes: [const v] [local b] [global n v] [late n] [app h as] [prim v as] [if t a e]
;        [lam ps caps body] [let rows body bodyless]
; a binder is a mint; cbind holds its row [name kind outer]: kind par fn val cell glob, outer
; the node a cell starts from (a local or global of its name outside the let), else ()
(: cg (cite 'guts)
   cgv (cg 'gv) cbpr (cg 'bpr) cboxset (cg 'boxset) clambp (cg 'lambp) clp (cg 'lp)
   cbodyless? (cg 'bodyless?) cglob? (cg 'glob?) ccellnew (cg 'cellnew) ccellread (cg 'cellread)
   cgone (mint 0)
   cbind {}
   cfn {}                                     ; a lambda row's binder -> its lam node
   csrc {'l () 'b ()}                         ; (source tail . lam node) and every binder made, newest first
   (cbname b) <(cbind b)
   (cbkind b) (cbind b 1)

   ; print: core -> love source, binders as mints, cells explicit
   (cbake v) (v == () || !(nom? v || two? v) ? v ['\ v])
   (cpr y) (y @
     ['const v] (cbake v)
     ['local b] (cbkind b @ 'cell [ccellread b ['\ (cbname b)]] 'glob (cbname b) b)
     ['global n v] n                                   ; by name: ev folds it as it folds the source
     ['late n] n
     ['app h as] (cpr h . map cpr as)
     ['prim v as] (cbake v . map cpr as)
     ['if t a e] ['? (cpr t) (cpr a) (cpr e)]
     ['lam ps _ b] ('\ . ps + [(<b == 'lam ? [(cpr b)] (cpr b))])   ; a lambda body stays its own lambda
     ['let rows b bl] (cplet rows b bl)
     (scare 'core-print y))
   ; a cell is bound to its box first, pinned at its rows; the rest as they were
   (cplet rows b bl) (: cs (foldl (a \ r \ (: v <r (cbkind v == 'cell && !(elem v a) ? (a + [v]) a))) () rows)
     (': . catmap (c \ [c (cbind c 2 @ () [tablet 0] o [ccellnew ['\ (mint 0) (cpr o)]])]) cs
          + catmap (r \ (: v <r (cbkind v @ 'cell ['_ ['pin v ['\ (cbname v)] (cpr <>r)]] 'glob [(cbname v) (cpr <>r)] [v (cpr <>r)]))) rows
          + (bl && any (r \ cbkind <r == 'glob) rows ? () [(cpr b)])))   ; a local body-less let answers its last name
   _ 0)
