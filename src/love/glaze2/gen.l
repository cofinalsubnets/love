; gen: programs in the shapes that bit the glaze, for core held to ev. names collide and shadow at
; every depth, lets read rows before they run and bind a name twice, globals rebind under the
; closures that read them, calls go partial and over-full, operands tick, numbers leave the
; fixnums. (g2gen n) answers the forms, drawn from the run's rng. a value never holds a lambda
; and no call recurs past the one counted shape, so every form ends and its answer shows alike
(: _ 0
   g2pool '(za zb zc zd zf)
   g2nums [0 1 2 3 -1 7 1.5 0.25 -2.5 4611686018427387903 -4611686018427387904 4611686018427387904]
   ; a weight the caller sets: that many in a hundred a let where any shape could stand, its names
   ; drawn from three, so most rows are cells. 0 draws nothing more
   g2w {'let 0}
   (gp l) (l (rand #l))
   (gch n) (rand 100 < n)                                       ; n in a hundred
   (grot l i) (i < 1 ? l (grot (>l + [<l]) (i - 1)))
   (gps k) (take k (grot g2pool (rand #g2pool)))                ; k distinct names
   ; env: [name kind arity], kind v a value, f a function, c one param answering a one-param function
   (gnames env k) (map cap (filter (e \ e 1 == k) env))
   (gdrop env ns) (filter (e \ !(elem <e ns)) env)
   (gvs ps) (map (p \ [p 'v 0]) ps)
   ; a leaf: a value in scope or a number. no name free here: a value may go unread, and a dead
   ; read need not run, so its missing scare is either way. a read before its row still scares
   (gleaf env) (: vs (gnames env 'v)
     (? (two? vs && gch 70) (gp vs)
        (gch 5) ['~ (gp g2nums) (gp g2nums)]
        (gp g2nums)))
   (gx env d) (? (d < 1 || gch 12) (gleaf env)
     (g2w 'let > 0 && gch (g2w 'let)) (glet env (d - 1))
     (: e (d - 1) fs (filter (x \ x 1 == 'f) env) cs (gnames env 'c)
      (rand 13 @
        0 [(gp '(+ - * // % < = /)) (gx env e) (gx env e)]
        1 [(gp '(+ - *)) (gx env e) (gx env e)]
        2 ['? (gx env e) (gx env e) (gx env e)]
        3 (two? fs ? (gcall env e (gp fs)) (gx env e))
        4 (two? fs ? (gcall env e (gp fs)) (glet env e))
        5 (two? cs ? [(gp cs) (gx env e) (gx env e)] (gx env e))    ; over-full
        6 (glet env e)
        7 (glet env e)
        8 (gapp env e)
        9 ['tick (gx env e)]
        10 (ghof env e)
        11 (grec env e)
        (gx env e))))
   ; a call at its arity, or partial and then the rest
   (gcall env e f) (: as (map (_ \ gx env e) ^(f 2))
     (#as > 1 && gch 30 ? ([<f <as] . >as) (<f . as)))
   ; a lambda applied where it stands, whole or a param at a time
   (gapp env e) (: ps (gps (1 + rand 3))
     lam ('\ . ps + [(gx (gvs ps + gdrop env ps) e)])
     as (map (_ \ gx env e) ps)
     (#as > 1 && gch 30 ? ([lam <as] . >as) (lam . as)))
   ; a lambda handed a lambda, its param named from the pool too
   (ghof env e) (: h (gp g2pool) p (gp g2pool)
     benv ([h 'f 1] . gdrop env [h])
     [['\ h ['+ [h (gx benv e)] [h (gx benv e)]]] ['\ p (gx ([p 'v 0] . gdrop env [p]) e)]])
   ; the one recursion: counted down from a small number
   (grec env e) (: ps (gps 2) f <ps k <>ps env2 ([k 'v 0] . gdrop env ps)
     [': [f k] ['? ['< k 1] (gx env2 e) ['+ (gx env2 e) [f ['- k 1]]]] [f (rand 5)]])
   ; a let: a name drawn twice is one cell, a value; a name drawn once may be a lambda, calling
   ; only the lambda rows above it; a value row calls any of them, and reads any row, run or not
   ; a value row never shadows a function: read before it runs, it would answer the function
   (glet env e) (: n (1 + rand (g2w 'let > 0 ? 6 4))
     pool (g2w 'let > 0 ? (take 3 g2pool) g2pool)
     ns0 (map (_ \ gp pool) ^n)
     fnn (map cap (filter (r \ r 1 != 'v) env))
     vp (filter (x \ !(elem x fnn)) g2pool @ () ['zv] l l)
     (cnt x l) #(filter (== x) l)
     ns (map (x \ (elem x fnn && cnt x ns0 > 1 ? (gp vp) x)) ns0)
     (once? x) (cnt x ns = 1)
     rs (map (x \ (once? x && (elem x fnn || gch 40) ? (gp [[x 'f 1] [x 'f 2] [x 'f 3] [x 'c 1]]) [x 'v 0])) ns)
     out (gdrop env ns)
     vals (filter (r \ r 1 == 'v) rs)
     lams (filter (r \ r 1 != 'v) rs)
     ; a value row reads a value of this let's only once its row has run, or where an outer one
     ; answers the read: a read with none would scare, and may go dead
     (ran i v) (any (j \ rs j = v) ^i || elem <v (map cap env))
     (row i r) (: x <r k (r 1)
       (? (k == 'v) [x (gx (filter (v \ ran i v) vals + lams + out) e)]
          (: ps (gps (r 2))
             above (filter (l \ l 1 != 'v) (take i rs))
             benv (gvs ps + gdrop (vals + above + out) ps)
             (k == 'c ? (: q (gp g2pool) [(x . ps) ['\ q (gx ([q 'v 0] . gdrop benv [q]) e)]])
                [(x . ps) (gx benv e)]))))
     flat (catmap id (map (z \ row <z >z) (zip ^n rs)))
     ; body-less answers its last row, so only when that row is a value
     (last rs 1 == 'v && gch 30 ? (': . flat) (': . flat + [(gx (rs + out) e)])))
   ; a top-level form's answer, its scare caught
   (gout i x) ['g2o i ['g2try ['\ '_ x]]]
   ; globals: a value or a function rebound under a closure that read it, and a global let
   ; reading rows before and after it (each global bound first, so a read before its row is the
   ; last value)
   (gglob i) (: g (gp '(zg0 zg1 zg2)) k (gp '(zk0 zk1)) h (gp '(zh0 zh1))
     (rand 3 @
       0 [[': g (gp g2nums)] [': [k 'x] ['+ 'x g]] (gout i [k 1]) [': g (gp g2nums)] (gout (i + 0.5) [k 1])]
       1 [[': [h 'x] ['* 'x 2]] [': [k 'y] [h 'y]] (gout i [k 3]) [': [h 'x] ['+ 'x 100]] (gout (i + 0.5) [k 3])]
       [[': 'zg0 ['g2try ['\ '_ (gx () 2)]] 'zg1 ['+ 'zg0 'zg2] 'zg2 ['g2try ['\ '_ (gx () 2)]]] (gout i ['+ 'zg0 'zg1])]))
   (g2gen n) (catmap (i \ (gch 12 ? (gglob i) [(gout i (gx () (1 + rand (gch 5 ? 8 5))))])) ^n)
   _ 0)
