; resolve: ev-lower's output -> core, each read pointing at its binder, scoped as ev scopes it.
; needs core.l
(: _ 0
   ; E: frames, innermost first, each [names lamcaps rows]: names a tablet name -> binder, lamcaps a
   ; lambda's capture box (() on a let), rows a let's box of the current row's reads
   (cres x) (cr x () 1)
   (cnew nm kind out) (: b (mint 0) (pin cbind b [nm kind out], pin csrc 'b (b . csrc 'b), b))
   ; a read: the binder, every lambda crossed capturing it, and the let it lands in noting the read
   (clook n E cs) (? (atom? E) ()
     (: f <E b (peep (f 0) n ()) rb (f 2)
      (? (b == ()) (clook n >E ((f 1) == () ? cs ((f 1) . cs)))
         (: _ (each cs (k \ (elem b (k 'c) ? 0 (pin k 'c (b . k 'c)))))
            _ (rb == () ? 0 (pin rb 'r ((n . (two? cs ? 1 0)) . rb 'r)))
            b))))
   (cvar n E) (: b (clook n E ())
     (b == () ? (: v (cgv n cgone) (v == cgone ? ['late n] ['global n v])) ['local b]))
   (cr x E top) (?
     (nom? x || mint? x) (x == () ? ['const ()] (cvar x E))   ; a mint is a name, as lowering lays one
     (atom? x) ['const x]
     (: h <x (?
       (atom? >x && (h == '? || h == ': || h == '\)) ['const ()]   ; (?) (:) (\) are ()
       (atom? >x) (cr h E top)                                  ; (x) is x
       (h == '\) (atom? >>x ? ['const <>x] (clam x E))
       (h == '?) (cif >x E top)
       (h == ':) (clet >x E top)
       ['app (cr h E top) (map (e \ cr e E top) >x)])))
   ; top: outside every lambda, where ev's scope is the root. a let's body is a lambda to ev
   (cif cs E top) (? (atom? cs) ['const ()]
                     (atom? >cs) (cr <cs E top)
                     ['if (cr <cs E top) (cr <>cs E top) (cif >>cs E top)])
   (clam x E) (: r (clp x) ps <r t {}
                 bs (map (p \ cnew p 'par ()) ps)
                 _ (each (czip ps bs) (pr \ pin t <pr >pr))
                 k {'c ()}
                 body (cr >r ([t k ()] . E) 0)
                 n ['lam bs (k 'c) body]
                 (pin csrc 'l ((>x . n) . csrc 'l), n))
   (czip a b) (two? a && two? b ? ((<a . <b) . czip >a >b) ())
   ; a let: one binder per name, a name bound twice one cell. the cell set and the hoist are
   ; boxset's and hoist's, asked of this let's own read graph
   (clet fs E top) (:
     bl (cbodyless? fs)
     pb (cbpr fs)  prs <pb  body >pb
     ns (map cap prs)
     un (foldl (a \ n \ (elem n a ? a (a + [n]))) () ns)
     glob (top && bl)
     t {} rb {'r ()}
     fr [t () rb]
     _ (each un (n \ pin t n (cnew n (glob ? 'glob 'val) ())))
     ; a global let's row sees the rows before it, a lambda row its lambda siblings too; a later
     ; name is the global. a local let's rows see every name
     lams (map cap (filter (p \ clambp >p) prs))
     (seen i lam) (foldl (u \ n \ pin u n (t n)) {} (take i ns + (lam ? lams ())))
     ; resolve each row, collecting its reads of this let's names
     rows (map (pi \ (: p >pi lam (clambp >p)
                       _ (pin rb 'r ())
                       v (cr >p ([(glob ? (seen <pi lam) t) () rb] . E) top)
                       [<p v (rb 'r)]))
               (zip ^#prs prs))
     es (map (r \ <r . (r 2)) rows)
     hs (hoist prs es)
     (up r) (elem <r hs)
     ; a global let neither boxes nor hoists: each row defines its global in turn
     rows2 (glob ? rows (filter up rows + filter (r \ !(up r)) rows))
     bx (glob ? () (cboxset (map (r \ <r . (prs (lidx2 r rows) @ (_ . d) d)) rows2) (map (r \ <r . (r 2)) rows2)))
     ; kinds: a lambda bound once is fn, a boxed name a cell starting from its outer binding
     _ (each un (n \ (: b (t n) c (filter (== n) ns)
         (pin cbind b [n (? (elem n bx) 'cell glob 'glob (#c = 1 && clambp (cdef n prs)) 'fn 'val)
                       (elem n bx ? (cout n E) ())]))))
     _ (each rows (r \ (: v (r 1) (<v == 'lam && #(filter (== <r) ns) = 1 ? (pin cfn (t <r) v) 0))))   ; a lambda row bound once
     bn (bl ? (cr (last ns) (fr . E) 0) (cr body (fr . E) 0))
     ['let (map (r \ [(t <r) <>r]) rows2) bn bl])
   (lidx2 r rows) ((: (go l i) (? (atom? l) -1 (<l == r) i (go >l (i + 1)))) rows 0)
   (cdef n prs) (prs @ () () ((m . d) . u) (m == n ? d (cdef n u)))
   ; a cell's outer binding: a lexical one, or a global bound now (read at the cell's first read)
   (cout n E) (: b (clook n E ()) (b != () ? ['local b] (cglob? n ? ['late n] ())))
   _ 0)
