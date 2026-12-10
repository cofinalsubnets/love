; cint: core run directly, the meaning stage 1's code is held to. needs core.l
(: _ 0
   ; an env is (tablet . parent); a let's binder unset is read as its cell's outer, else missing
   cunset (mint 0)
   (cget b env) (? (atom? env) cunset (: v (peep <env b cunset) (v == cunset ? (cget b >env) v)))
   (cset b v env) (pin <env b v, v)
   (crun y env) (y @
     ['const v] v
     ['local b] (: v (cget b env) (v == cunset ? (cearly b env) v))
     ['global n v] v
     ['late n] (: v (cgv n cgone) (v == cgone ? (scare 'missing n) v))
     ['app h as] (foldl (f \ a \ f a) (crun h env) (map (a \ crun a env) as))
     ['prim v as] (foldl (f \ a \ f a) v (map (a \ crun a env) as))
     ['if t a e] (crun t env ? (crun a env) (crun e env))
     ['lam ps cs b] (cs == () ? (cclosed y) (ccl ps b env))
     ['let rows b _] (: e2 ({} . env)
                      _ (each rows (r \ (: v <r (cbkind v == 'fn ? (cset v (crun <>r e2) e2) 0))))
                      _ (each rows (r \ (: v <r k (cbkind v)
                                          (k == 'fn ? 0 (: w (cset v (crun <>r e2) e2) (k == 'glob ? (ev [': (cbname v) ['\ w]]) w))))))
                      (crun b e2))
     (scare 'core-run y))
   (cearly b env) (: o (cbind b 2) (o == () ? (scare 'missing (cbname b)) (crun o env)))
   ; a closure: a lambda of its params' arity, as love sees arity, running the body in a frame of them
   (cwrap n) (peep cwr n () @ () (: as (map (_ \ mint 0) ^n) k (mint 0)
                                     w (ev ['\ k ('\ . as + [[k ('list . as)]])])
                                   (pin cwr n w, w))
                             w w)
   ; a lambda capturing nothing is a constant: ev's own, made once
   (cclosed y) (peep ccls y cunset @ v (v != cunset ? v (: w (ev (cpr y)) (pin ccls y w, w))))
   (ccl ps b env) (cwrap #ps (vs \ crun b ((foldl (t \ p \ pin t <p >p) {} (czip ps vs)) . env)))
   _ 0)
