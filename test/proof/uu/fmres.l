; test/proof/uu/fmres.l -- ev's core as forms of test/proof/uu/form.l: every binder a name of its
; own, a cell the name of the binding it starts from. run on an egg, where cres is cited: the core
; ev lowers and resolves a form answers as the form does
(: lg (cite 'guts) lo (lg 'ev-lower) cres (lg 'cres)
   cbkind (lg 'cbkind) cbout (lg 'cbout) cbname (lg 'cbname)
   ; data the model holds: (), an integer, a symbol, a pair of them
   (fm-data? v) (? (== v ()) 1 (charm? v) 1 (nom? v) 1 (two? v) (fm-data? <v && fm-data? >v) 0)
   ; a form the model leaves out: a closure's cap
   fm-out ['in 'fmp1 ['in 'o1cap] ['in 'fmlam 0 ['in 'fmvar 0]]]
   fm-w1 '(two? cap cup nil?)
   ; a head's name, through what fold chose for it
   (fm-hn h) (h @ ('global n _) n ('fold _ g) (fm-hn g) ())
   ; each binder's name by its number, so a core's miss reads as the form's
   fm-idn {}
   (fm-core c)
   (: ids {} next {'n 100}
      ; a binder's name: a cell's is its outer binding's, else one of its own
      (bid b) (: o (cbout b)
        (? (cbkind b == 'cell && two? o) (onm o)
           (peep ids (b 'm) () @ () (: k (next 'n) (pin next 'n (k + 1), pin ids (b 'm) k, pin fm-idn k (: n (cbname b) (memq n fm-syms ? (fm-num n) k)), k)) k k)))
      (onm o) (o @ ('local b) (bid b) ('late n) (fm-num n) 0)
      (word h as) (: n (fm-hn h)
        (? (memq n fm-w1 && #as = 1) ['in 'fmp1 ['in ('(o1two o1cap o1cup o1not) (fm-ix n fm-w1))] (go <as)]
           (memq n fm-ws && #as = 2) ['in 'fmp2 (fm-w2 n) (go <as) (go <>as)]
           (foldl (a \ x \ ['in 'fmapp a (go x)]) (go h) as)))
      (lams bs b) (atom? bs ? (go b) ['in 'fmlam (bid <bs) (lams >bs b)])
      (rows rs b) (atom? rs ? ['in 'fmend (go b)] ['in 'fmrow (bid <(<rs)) (go <>(<rs)) (rows >rs b)])
      (go c) (c @ ('const v) (fm-data? v ? ['in 'fmq (fm-dat v)] fm-out)
                  ('quote v) (fm-data? v ? ['in 'fmq (fm-dat v)] fm-out)
                  ('local b) ['in 'fmvar (bid b)]
                  ('global n _) (memq n fm-syms ? ['in 'fmvar (fm-num n)] fm-out)
                  ('late n) (memq n fm-syms ? ['in 'fmvar (fm-num n)] fm-out)
                  ('iop _ h as) (word h as)
                  ('apx _ h as) (word h as)
                  ('fold _ h) (go h)
                  ('if t a e) ['in 'fmif (go t) (go a) (go e)]
                  ('lam bs _ b) (lams bs b)
                  ('let rs b _) ['in 'fmlet (rows rs b)]
                  fm-out)
     (go c))
   (fm-lt o t) ((fm-run (o ? 'true 'false) 400 fm-G t) @
                ('in 'frok v _) ['ok (fm-cv v)] ('in 'frmiss n) ['missing (peep fm-idn n n)] ('in 'frout) 'out 'fuel)
   ; unlowered, cprop's folding left out: a quote lowered alone, (&& a b) as (? a b a), the rest
   ; as written
   (fm-raw f) (? (atom? f) f (<f == 'quote) (lo f) (<f == '&&) (: a (fm-raw (f 1)) ['? a (fm-raw (f 2)) a]) (map fm-raw f))
   ; a form against its core, lowered by L: where the form answers, the core answers alike in one
   ; order or the other
   (fm-cdiff L n)
   (: ls (fm-gen 11 n)
      (both f) (: c (fm-core (cres (L f))) [(fm-lt 1 (fm-tm f)) (fm-lt 0 (fm-tm f)) (fm-lt 1 c) (fm-lt 0 c)])
      rs (map (f \ (f . both f)) ls)
      (fin r) (r != 'fuel && r != 'out)
      run (filter (r \ all fin >r) rs)
      ; a name missed may be read dead and dropped, or another missed first: operand order is open
      (agree r) (: a (r 1) (any (c \ (c = r 1) || (c = r 2) || (<a == 'missing && (<c == 'ok || (<c == 'missing && charm? (c 1) && (c 1 < #fm-syms))))) [(r 3) (r 4)]))
      bad (filter (r \ !(agree r)) run)
      ok (filter (r \ <(r 1) == 'ok) run)
     [#ls #run #ok bad]))

(test
 ; a row reading a later row's name: the later is a cell, and the core answers as the form
 (: f '(: qa (qb 1) qb (\ qx qx) qc qb qa) c (fm-core (cres (lo f))) (fm-lt 1 c = fm-lt 1 (fm-tm f)))
 ; a cell starting from the binding outside its `:`: qa reads qb before qb's row
 (: f '((\ qb (: qa qb qb 2 qa)) 1) (fm-lt 1 (fm-core (cres (fm-raw f))) = ['ok ['i 1]] && fm-lt 1 (fm-tm f) = ['ok ['i 1]]))
 ; 300 forms, lowered and not: none disagree, and over two in five answer a value both ways
 (: d (fm-cdiff lo 300) (atom? (d 3) && d 2 > 120))
 (: d (fm-cdiff fm-raw 300) (atom? (d 3) && d 2 > 120)))
