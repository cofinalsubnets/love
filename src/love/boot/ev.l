; iop/apx/letc: tag markers feel emits ((iop op . args), (apx nary head . args),
; (letc rows . binds)) and ana dispatches on. globals, so they stay out of ev's captured frame.
(: iop (mint 0)
   apx (mint 0)
   letc (mint 0))

; gone: avw's not-in-book sentinel. a global because it folds into avw as a kim constant, and
; only a global resolves identically in every bootstrap generation.
(: gone (mint 0))

; gv: the layered global read -- (stack ()) walked head-first, `gone` the per-layer miss (a
; stored () shadows), d on total miss. the twin of tablet.c's stacklook: keep in step. the
; test is `==`, never the pin `^gone`, which compiles to `=` and walks what the layer stored.
(: (gv k d) ((: (go c) (c @ (a . u) (: v (peep a k gone) (v == gone ? (go u) v)) d))
             (stack ())))

; feels: value->ap memo for global fns, built once by scanning every global. an ap folds an
; application to a value when its args are constant (pure fns only), else emits an (iop op . args)
; node iap inlines (any nif of matching arity), else leaves it. a nif is found by text shape
; (lvm_ret0 terminator), fold eligibility from `pureset`. a global, so the table stays out of ev's
; value. pureset is keyed by value, and shared with cprop's inliner and the purity gates.
(: pureset (: names ('(+ - * / % & | < <= = >= >) +
          '(// << >> ^
            == gcd modpow abs norm
            . cap cup caap caup cuap cuup
            dig lidx assoc elem last rev cat
            max min != !== bit
            charm? numeric? nom? two? tablet? lit? string? nil? gem? twin? atom?
            snip string
            re im conj arg gem twin
            sin cos tan atan atan2 exp sqrt log fpow))
   (foldl (\ t s (: v (gv s ()) (v ? (pin t v 1) t))) {} names)))
; the container doors, pure or not by what they are handed, so not in pureset: on a tablet peep
; and tally read mutable state and pin writes it; on text or a chain pin answers a fresh container
(: readset (: names '(peep pin tally)
   (foldl (\ t s (: v (gv s ()) (v ? (pin t v 1) t))) {} names)))
; what cprop knows of a value's kind, keyed by value as pureset is: a test's answers by kind (1 a
; charm, 2 a string, 3 a pair) then the kind its truth and its falsehood each make certain (0 none),
; or ('head arity kind) for a head that answers one kind. cpkindfill
; pins the ones bound so far; the egg calls it again past post, once show is
(: cpkinds {}
   (cpkindfill _) (each '((two? 0 0 1 3 0) (atom? 1 1 0 0 3) (charm? 1 0 0 1 0) (string? 0 1 0 2 0) (nom? 0 0 0 0 0) (tray? 0 0 0 0 0)
                        (tally head 1 1) (show head 1 2) (. head 2 3))
                      (r \ (: v (gv <r ()) (v ? (pin cpkinds v >r)))))
   _ (cpkindfill 0))
(: feels (:
   lvm_cur  (pick 0 (+))
   lvm_ret0 (pick 1 cap)
   (bake v) (charm? v ? v ['\ v])           ; value -> source: fixnum bare else quote
   ; (op . arity) iff v is a nif: [op ret0], or [cur arity op ret0]. `pick` reads the
   ; instruction cells and `peek` the arity; a value cell answers () through pick.
   (opof v) (? (lvm_ret0 == pick 1 v) (pick 0 v . 1)
               (lvm_cur == pick 0 v && lvm_ret0 == pick 3 v) (pick 2 v . peek 1 v))
   ; a mint, name or tablet compares by address, so a constant operand of those kinds licenses
   ; lvm_same at lvm_eq's site. eqop rides sameop so a book carrying only one keeps lvm_eq.
   sameop <(opof (gv '== ()))
   eqop (sameop && <(opof (gv '= ())))
   ; () is a mint nom? declines, and the only one, so it compares by address too
   (byaddr? v) (nom? v || tablet? v || v == ())
   (addreq? k as) (any (a \ (: c (k a) (<c && byaddr? >c))) as)
   ; the decision, pure: k reads an arg as (1 . value) or (). answers [const v], [iop op as], or
   ; [apx n h as] with h the head's value, v itself when no static prefix folded
   (hgen v op ar pure k as) (: n #as
    (go hv a) (atom? a ? ['const hv]           ; all args constant -> fold to a value
     (: cv (k <a)
      (? (pure && <cv) (go (hv >cv) >a)         ; static arg: fold it into the partial
         (op && n = ar) ['iop (op == eqop && addreq? k as ? sameop op) as]   ; matching-arity nif -> inline
         (hv == v)                                            ; no static prefix folded -> the original apply
          ['apx (? (1 < ar && ar <= n) ar      ;   multi-arg fn the args saturate -> n-ary apply
                   (ar = 1) 1 0) v as]           ;   one-arg -> the l2r chain, else the optimistic apply
         ['apx 0 hv a])))                       ; static prefix folded -> apply the partial to the rest
    (go v as))
   (add t s) (: v (gv s ())
    (charm? v ? t
     (: o (opof v) p (pureset v)
      (o || p ?
       (: op (o ? <o 0)
          ar (? o >o (lvm_cur == pick 0 v) (peek 1 v) 0)   ; nif/multi-arg-fn arity
          (pin t v (hgen v op ar p)))
       t))))
   (foldl add {} (catmap keys (stack ())))))

; napof: v is a non-nif multi-arg fn the n>1 call args saturate -> its arity, the width of the
; leading n-ary apply; a surplus arg curries onto that answer, not the head. 1 = a value that
; is no cur, which takes its args one at a time; 0 = unknown (not yet bound, or a cur the args
; leave short), the optimistic apply. the peeps are `==`-safe: a non-fn value never matches the cur
(: napof (: cur (pick 0 (+))
   (v \ args \ (? (charm? v) 1
                  (cur !== pick 0 v) (v == () ? 0 1)
                  (: ar (peek 1 v) (1 < ar && ar <= #args ? ar 0))))))

; core: one resolved tree, every read pointing at its binder. nodes: [const v] [local b]
; [global n v] [late n] [iop w h as] [apx n h as] [if t a e] [lam ps caps body] [let rows body bodyless],
; iop and apx fold's decision as feel lays them, h the head it folded from.
; a binder is its row, a tablet: m its mint, n its name, k its kind (par fn val cell glob), o the
; node a cell starts from (a local or global of its name outside the let), f a lambda row's lam
(: csrc {'on 0 'l () 'b ()}                   ; while on: (source tail . lam node) and every binder made, newest first
   (cbind? x) (tablet? x && mint? (peep x 'm ()))
   (cbm b) (b 'm)
   (cbname b) (b 'n)
   (cbkind b) (b 'k)
   (cbout b) (peep b 'o ())
   (cbfn b) (peep b 'f ()))
; cres: ev-lower's output -> core, each read pointing at its binder, scoped as ev scopes it
(: cres (:
   cgone (mint 0)
   ; E: frames, innermost first, each [names lamcaps rows]: names a tablet name -> binder, lamcaps a
   ; lambda's capture box (() on a let), rows a let's box of the current row's reads
   (cnew nm kind) (: b {'m (mint 0) 'n nm 'k kind} (csrc 'on ? (pin csrc 'b (b . csrc 'b)) 0, b))
   ; a read: the binder, every lambda crossed capturing it, and the let it lands in noting the read
   (clook n E cs) (? (atom? E) ()
     (: f <E b (peep (f 0) n ()) rb (f 2)
      (? (b == ()) (clook n >E ((f 1) == () ? cs ((f 1) . cs)))
         (: _ (each cs (k \ (any (== b) (k 'c) ? 0 (pin k 'c (b . k 'c)))))
            _ (rb == () ? 0 (pin rb 'r ((n . (two? cs ? 1 0)) . rb 'r)))
            b))))
   (cvar n E) (: b (clook n E ())
     (b == () ? (: v (gv n cgone) (v == cgone ? ['late n] ['global n v])) ['local b]))
   (cr x E top) (?
     (nom? x || mint? x) (x == () ? ['const ()] (cvar x E))   ; a mint is a name, as lowering lays one
     (atom? x) ['const x]
     (: h <x (?
       (atom? >x && (h == '? || h == ': || h == '\)) ['const ()]   ; (?) (:) (\) are ()
       (atom? >x) (cr h E top)                                  ; (x) is x
       (h == '\) (atom? >>x ? ['const <>x] (clam x E))
       (h == '?) (cif >x E top)
       (h == ':) (clet >x E top)
       (capp (cr h E top) (map (e \ cr e E top) >x)))))
   ; an app: a global head, or a value one, takes fold's decision, the args read as constants
   ; where they are; any other head is the optimistic apply
   (capp hd as) (: t <hd
     v (chv hd)
     f (? (t == 'global) (feels v) (t == 'const && !(charm? v || two? v)) (feels v) ())
     tw (t == 'global ? (cjot v as) ())
     (? (two? tw) tw
        f (cfd (f (a \ <a == 'const ? (1 . a 1) ()) as) hd v)
        (t == 'global) ['apx (napof v as) hd as]
        ['apx 0 hd as]))
   (chv h) (? (<h == 'global) (h 2) (<h == 'const) (h 1) cgone)   ; a head's value, as fold reads it
   ; a walker over (jot N): its twin over N, a number's own when N is a number or a tally
   (cjot v as) (: jf (nom? v ? () (jotfuse v))
     a (two? jf && jf 1 = #as ? (as <jf) ())
     N (two? a && <a == 'apx && a 1 = 0 && chv (a 2) == jotfuse 'jot && #(a 3) = 1 ? <(a 3) ())
     (two? N ? ['apx (napof v as) ['const (cjnum? N ? (jf 3) (jf 2))] (csub as <jf N)] ()))
   (cjnum? N) (: ops (jotfuse 'ops) T (two? ops ? (ops 4) cgone)
     (? (<N == 'const) (charm? (N 1))
        (two? ops && #(N 3) = 1) (? (<N == 'iop) (N 1 == pick 0 T) (<N == 'apx) (chv (N 2) == T) 0)
        0))
   (csub as k n) (k = 0 ? (n . >as) (<as . csub >as (k - 1) n))
   ; the decision as core: an iop keeps the head it came from, and a head nothing folded into
   ; stays the node it was
   (cfd d hd v) (? (<d == 'const) d
                   (<d == 'iop) ['iop (d 1) hd (d 2)]
                   ['apx (d 1) (d 2 == v ? hd ['const (d 2)]) (d 3)])
   ; top: outside every lambda, where ev's scope is the root. a let's body is a lambda to ev
   (cif cs E top) (? (atom? cs) ['const ()]
                     (atom? >cs) (cr <cs E top)
                     ['if (cr <cs E top) (cr <>cs E top) (cif >>cs E top)])
   (clam x E) (: r (lp x) ps <r t {}
                 bs (map (p \ cnew p 'par) ps)
                 _ (each (czip ps bs) (pr \ pin t <pr >pr))
                 k {'c ()}
                 body (cr >r ([t k ()] . E) 0)
                 n ['lam bs (k 'c) body]
                 (csrc 'on ? (pin csrc 'l ((>x . n) . csrc 'l)) 0, n))
   (czip a b) (two? a && two? b ? ((<a . <b) . czip >a >b) ())
   ; a let: one binder per name, a name bound twice one cell. the cell set and the hoist are
   ; boxset's and hoist's, asked of this let's own read graph
   (clet fs E top) (:
     bl (bodyless? fs)
     pb (bpr fs)  prs <pb  body >pb
     ns (map cap prs)
     un (foldl (a \ n \ (elem n a ? a (a + [n]))) () ns)
     glob (top && bl)
     t {} rb {'r ()}
     fr [t () rb]
     _ (each un (n \ pin t n (cnew n (glob ? 'glob 'val))))
     ; a global let's row sees the rows before it, a lambda row its lambda siblings too; a later
     ; name is the global. a local let's rows see every name
     lams (map cap (filter (p \ lambp >p) prs))
     (seen i lam) (foldl (u \ n \ pin u n (t n)) {} (take i ns + (lam ? lams ())))
     ; resolve each row, collecting its reads of this let's names
     rows (map (pi \ (: p >pi lam (lambp >p)
                       _ (pin rb 'r ())
                       v (cr >p ([(glob ? (seen <pi lam) t) () rb] . E) top)
                       [<p v (rb 'r)]))
               (zip ^#prs prs))
     es (map (r \ <r . (r 2)) rows)
     hs (hoist prs es)
     (up r) (elem <r hs)
     ; a global let neither boxes nor hoists: each row defines its global in turn
     rows2 (glob ? rows (filter up rows + filter (r \ !(up r)) rows))
     bx (glob ? () (boxset (map (r \ <r . (prs (lidx2 r rows) @ (_ . d) d)) rows2) (map (r \ <r . (r 2)) rows2)))
     ; kinds: a lambda bound once is fn, a boxed name a cell starting from its outer binding
     _ (each un (n \ (: b (t n) c (filter (== n) ns)
         (pin b 'k (? (elem n bx) 'cell glob 'glob (#c = 1 && lambp (cdef n prs)) 'fn 'val),
          elem n bx ? (pin b 'o (cout n E)) 0))))
     _ (each rows (r \ (: v (r 1) (<v == 'lam && #(filter (== <r) ns) = 1 ? (pin (t <r) 'f v) 0))))   ; a lambda row bound once
     bn (bl ? (cr (last ns) (fr . E) 0) (cr body (fr . E) 0))
     ['let (map (r \ [(t <r) <>r]) rows2) bn bl])
   (lidx2 r rows) ((: (go l i) (? (atom? l) -1 (<l == r) i (go >l (i + 1)))) rows 0)
   (cdef n prs) (prs @ () () ((m . d) . u) (m == n ? d (cdef n u)))
   ; a cell's outer binding: a lexical one, or a global bound now (read at the cell's first read)
   (cout n E) (: b (clook n E ()) (b != () ? ['local b] (glob? n ? ['late n] ())))
   (x \ cr x () 1)))

; cana: core -> the marked form ana compiles. a binder is its mint (a global's, its name); a let is
; letc with a capture row per lambda row. a cell is boxed first, pinned at its rows, read off its box
(: cana (:
   cnew' (gv 'cellnew ()) cread (gv 'cellread ()) cpin (gv 'pin ()) ctab (gv 'tablet ())
   ; a call cana lays itself, marked as fold marks one with no constant operand
   (mk v as) (: f (feels v) d (f ? (f (_ \ ()) as) ())
     (? (two? d && <d == 'iop) (iop . d 1 . as) (two? d && <d == 'apx) (apx . d 1 . v . as) (apx . 0 . v . as)))
   (q v) (v == () || !(nom? v || mint? v || two? v) ? v ['\ v])
   (nm b) (cbkind b == 'glob ? (cbname b) (cbm b))
   (fn? b) (cbkind b != 'cell && cbfn b != ())
   ; a capture row: each binder read across the lambda, in read order. a lambda row of a let whose
   ; lambda rows enclose it (D) is rebuilt there from its own captures; in a let's body it is an import
   (row D bs) (: vis {}
     (go a b) (? (peep vis (cbm b) 0) a
                 (: _ (pin vis (cbm b) 1)
                    (peep D (cbm b) 0 && cbfn b != () ? (foldl go a (rev (cbfn b 2))) (a + [(nm b)]))))
     (foldl go () (rev bs)))
   (pr D y) (: (go e) (pr D e) (y @
     ['const v] (q v)
     ['local b] (cbkind b == 'cell ? (mk cread [(cbm b) ['\ (cbname b)]]) (nm b))
     ['global n v] n
     ['late n] n
     ['iop op h as] (iop . op . map go as)
     ['apx n h as] (apx . n . go h . map go as)
     ['if t a e] (e = ['const ()] ? ['? (go t) (go a)] ['? (go t) (go a) (go e)])
     ['lam ps _ b] ('\ . map nm ps + [(<b == 'lam ? [(go b)] (go b))])   ; a lambda body stays its own
     ['let rows b bl] (plet D rows b bl)
     (scare 'cana y)))
   (cells rows) (foldl (a \ r \ (: v <r (cbkind v == 'cell && !(any (== v) a) ? (a + [v]) a))) () rows)
   (plet D rows b bl) (:
     fs (filter fn? (map cap rows))
     Dr (foldl (t \ v \ pin t (cbm v) 1) (foldl (t \ k \ pin t k 1) {} (keys D)) fs)   ; under its lambda rows
     bx (catmap (c \ [(cbm c) (cbout c @ () (mk ctab [0]) o (mk cnew' [['\ (mint 0) (pr D o)]]))]) (cells rows))
     rs (catmap (r \ (: v <r d (pr (fn? v ? Dr D) <>r)
                       (cbkind v @ 'cell ['_ (mk cpin [(cbm v) ['\ (cbname v)] d])] [(nm v) d]))) rows)
     (letc . map (v \ nm v . row Dr (cbfn v 2)) fs . bx + rs
      + (bl && two? rows && cbkind <<rows == 'glob ? () [(pr D b)])))   ; a body-less global let defines its names
   (y \ pr {} y)))

; ev = opfix (factor sigils), feel (lower, then mark), ana. its book doors: ev-lower answers
; the lowering alone, ev-run marks and compiles a form lowered already
(:- (x \ evk (opfix x) 0)
  lvm_cur (pick 0 (+))
  lvm_ret0 (pick 1 cap)
  ; the nil? nif for aco's flipped test: opfix's glued lane splices the value, so `!e` reaches
  ; the peephole unnamed
  nilv (gv 'nil? ())
  nilop (lvm_ret0 == pick 1 nilv ? (pick 0 nilv) -1)
  ; npow's test and products, spliced as values so no local of either name can catch them
  numv (gv 'numeric? ())
  mulv (gv '* ())
  lev (gv '<= ())
  peepv (gv 'peep ())
  apv (gv 'apcap ())
  (evk x lo) (: c (sco 0 [()] ())
                k (trim (ana c (cana (cres (lo ? x (lower x)))) (k0 c) 0 0))
                _ (each (rev (peep c 'defer ())) (t \ t 0))   ; the glaze's compiles that waited on a sibling
                k)
  (sco p a i) {'arg a 'imp i 'par p 'sn 0 'st {} 'row (!p ? {} (p 'row))}
  ; row: each free name's value as the bytecode folds it; one read at run time is not in it. the hook compiles from it
  (rowpin c x v) (: r (c 'row) (pin r x v, v))
  (rootc c) (: p (c 'par) (!p ? c (rootc p)))   ; top scope: where feel stashes 'src
  ; --- the emission interface (the codegen seam) ---
  ; ana emits through curried emitters (\ k n ..): k = the continuation emitter, n = the current
  ; cell index; the thread builds backward, poke -1 prepending. `compose` sequences them. the
  ; leaves: kim x a quote, karg i an arg ref at frame index i, em1/em2 a 1- or 2-word vm op,
  ; kap n an n-ary apply (peeps the continuation for lvm_ret -> a tail call), aco a cond, k0 the
  ; thread terminator. fuse/spa/spq are the peepholes; ava (avw, the scope walker) resolves a
  ; variable to karg (a local), kim (a global constant) or em2 lvm_index. glaze.l implements
  ; the same leaf interface natively, via the ala creation hook (natjit).
  ; `place` writes the op cells, `poke` the operand cells: a cell's kind is its position, so
  ; neither door ever holds a code address.
  (p2 i x) (place -1 i * poke -1 x)
  (em1 x k) (place -1 x * k * (+ 1))
  (em2 i x k) (place -1 i * poke -1 x * k * (+ 2))
  ; karg/kim: emit an arg ref / a quote, fusing with an immediately-following 1-ary apply (lvm_ap)
  ; or tail-call (lvm_tap) kap already wrote into the continuation head -- overwrite that op cell
  ; with the operand (seek 1 keeps what follows) and prepend the fused op. kap over-reserves a
  ; word, so the reclaimed cell becomes -1 slack (spin memsets it; GC-safe).
  ; spa/spq: a zero-operand opcode for the hottest arg indices / quote constants. a compare
  ; chain, not a `peep`, which costs boot more; spq's charm? guard keeps heap values out.
  (spa i) (i @ 0 lvm_arg0 1 lvm_arg1 2 lvm_arg2 3 lvm_arg3 0)
  (spq v) (charm? v ? (v @ 0 lvm_quo0 1 lvm_quo1 2 lvm_quo2
                           3 lvm_quo3 -1 lvm_quom1 -2 lvm_quom2 0) 0)
  ; --- run fusion: the peephole's second axis --------------------------------------
  ; one op for two consecutive loads (lvm_aa/aq/qa/qq, and aap/aqp/qap/qqp when the second
  ; load carries the apply). code builds backward, so a load's successor is already at
  ; `tail`. growing is the ap-fusion move, which leaves the successor's own operands where
  ; they sat, backpatch sites (qsite) included. an operand-specialized successor has no
  ; operand cell, so its implicit value is written out first, spending the second reserved
  ; word. an op that is not a growable load is absent from `rsh`, so a pair never grows
  ; into a triple and nothing grows onto a tap.
  rsh {lvm_arg 1 lvm_arg0 1 lvm_arg1 1 lvm_arg2 1 lvm_arg3 1 lvm_quote 2 lvm_quo0 2 lvm_quo1 2 lvm_quo2 2 lvm_quo3 2 lvm_quom1 2 lvm_quom2 2 lvm_argap 3 lvm_quoteap 4}
  ; the specialized loads and the operand each implies; absent = wide, an explicit operand cell
  rimm {lvm_arg0 0 lvm_arg1 1 lvm_arg2 2 lvm_arg3 3 lvm_quo0 0 lvm_quo1 1 lvm_quo2 2 lvm_quo3 3 lvm_quom1 -1 lvm_quom2 -2}
  ; the shape code names a 1-load run: 1 a, 2 q, 3 argap, 4 quoteap. gop grows one by a
  ; leading load (gs: 1 arg, 2 quote) into a pair, where it stops
  (gop c gs) (gs @ 1 (c @ 1 lvm_aa 2 lvm_aq 3 lvm_aap lvm_aqp)
                     (c @ 1 lvm_qa 2 lvm_qq 3 lvm_qap lvm_qqp))
  ; --- the other axis: fuse a load with the op that consumes it -----------------
  ; the same move, sound because all four consumers keep whatever followed them where it
  ; was, `?`'s else-address included. arg only: a quote consumed by one of these folds at
  ; compile time. the consumer ops are nif bodies, not names in the book, so read them off
  ; the nif value ((pick 0 f) is a 1-arg nif's code slot); lvm_cond resolves by name.
  lvm_cup_ (pick 0 cup) lvm_cap_ (pick 0 cap) lvm_two_ (pick 0 two?)
  ; () when the head is not a known consumer
  (cfuse h) (? (h == lvm_cup_) lvm_argcup (h == lvm_cap_) lvm_argcap
               (h == lvm_two_) lvm_argtwo (h == lvm_cond) lvm_argcond)
  ; load + predicate + cond in one op. h2 is the cell after the predicate's op, always
  ; readable since a thread ends in its terminator. the triple costs no new word: op at
  ; tail, index over the cond, else-address left at tail+2. overwriting the cond cell is
  ; safe because nothing jumps to a cond, only falls into it. only two?: cap/cup before a
  ; cond are rare.
  (cfuse2 h h2) (h2 == lvm_cond && h == lvm_two_ ? lvm_argtwocond ())   ; the () miss is the guard's, so spell it
  ;                                       a=ap-op o=tap-op(0=none) t=plain-op sp=specializer
  ; pc/tc are the shape codes to memoize for the ap-fused and the plain op; gs is our
  ; letter (1=arg, 2=quote)
  (fuse a o t sp pc tc gs x k n)
   (: tail (k (2 + n)) h (pick 0 tail)
      cf (gs = 1 ? (cfuse h))
      c2 (gs = 1 ? (cfuse2 h (pick 1 tail)))
    ; cfuse/cfuse2 miss with (), which no op index spells, so the guard is `!== ()`
    (? (h == lvm_ap)       (p2 a x (seek 1 tail))
       (o && h == lvm_tap) (p2 o x (seek 1 tail))
       (c2 !== ())         (poke 1 x tail, place 0 c2 tail)
       (cf !== ())         (p2 cf x (seek 1 tail))
       (: c (rsh h)
        (c ? (p2 (gop c gs) x (rimm h @ () (seek 1 tail) i (poke -1 i (seek 1 tail))))
           (: s (sp x) (s ? (place -1 s tail)
                            (p2 t x tail)))))))
  ; arg fuses both ap and tap; quote only ap. quote;tap (a constant arg to a tail call) is left
  ; unfused: overwriting the shared tap cell in some emit contexts corrupts a branch's jump target.
  (karg x k n) (fuse lvm_argap   lvm_argtap lvm_arg   spa 3 1 1 x k n)
  (kim  x k n) (fuse lvm_quoteap 0           lvm_quote spq 4 2 2 x k n)
  (k0 c n) (place -1 lvm_ret (poke (1 + n) (ary c) (spin (2 + n))))
  (ary c) (#(c 'arg) + #(c 'imp))
  (pro f) (charm? f ? f (: a (pick 0 f) (?- f
   (a == lvm_unc) (pro (seek -2 (peek 2 f)))
   (a == lvm_cur) (?- f (lvm_unc == pick 2 f)
                          (pro (seek -2 (peek 4 f)))))))
  ; feel: source->source pre-pass before `ana` -- expands macros, constant-folds, and marks applies
  ; with their n-ary-vs-l2r strategy. tail position is untracked; kap detects it at analysis.
  (feel c x lo) (:
   ; under a lambda, a let's body counted: a body-less let there is local, elsewhere it binds globals
   dp {'n (tablet? c && c 'par ? 1 0)}
   (deeper f) (: _ (pin dp 'n (dp 'n + 1)) v (f 0) _ (pin dp 'n (dp 'n - 1)) v)
   (wx x bnd)
    (: h <x (h @
     ^x x
     '\ (atom? >>x ? x (wxl1 c x (lp x) bnd))
     '? (atom? >x ? '? (keep x (mapi (e \ wx e bnd) >x) '?))
     ': (? (atom? >x) ':
           (atom? >>x) (keep x (keep1 >x (wx <>x bnd)) ':)
           ; a local body-less let answers its last row: that name is its body, so it scopes whole
           (: fs >x fs0 (dp 'n > 0 && bodyless? fs ? (fs + [(last (ln fs))]) fs)
              fs1 (nestbox fs0 (ln fs0 + bnd) (dp 'n > 0))   ; nested lets box first
              cr (census fs1 bnd) bs <cr rows >cr    ; boxfix rides the census
              ns (ln bs)
              (letc . rows . wxb bs (ns + bnd) [rows #bnd #ns])))   ; a let's names all shadow throughout
     ; no macro lane: cprop's output is macro-free
     (fold c (mapi (e \ wx e bnd) x) bnd)))
   ; nestbox: a let's nested lets boxed first, so the census sees a cell's read of its outer.
   ; a sibling, so the rewrite it holds is laid once, as the census's is
   (nestbox fs b d) (prebox fs (b + peep c 'orig ()) d 1)
   ; census: one walk of the defs answers boxfix's read graph and, per lambda sibling, the names
   ; it captures, resolved as ana will. an enclosing let's lambda sibling, seen from inside one of
   ; that let's lambda defs, is rebuilt at each reference from its imports, so its row reads there
   ; in its place; the let's own lambda siblings pour and drop; a boxed name is its cell; every
   ; other binder is an import. the rows ride the form to ale as the closures' import rows, so a
   ; letrec builds each lambda once. a nom in head position reads like any other.
   ; c 'fr is the enclosing lets' frames [rows base n], base and n placing a let's names in bnd
   ; from its end, pushed while its lambda defs walk (wxd): the innermost binder of a name decides.
   ; answers (the boxfixed binding list . rows).
   (census bs bnd) (: ns (ln bs) vis (ns + bnd) n #vis frs (c 'fr)
    ; a name's place, as a tablet
    (at l i t) (atom? l ? t (at >l (i + 1) (peep t <l -1 < 0 ? (pin t <l i) t)))
    vt (at vis 0 {})
    ; rd: every read of a covered name, (x u . sh): u 1 under a \, sh the binders over the read
    (rd x sh u acc) (?
     (nom? x) (x != () && 0 <= peep vt x -1 && !(elem x sh) ? ((x . u . sh) . acc) acc)
     (atom? x) acc
     (<x == '\) (atom? >>x ? acc (: r (lp x) (rd >r (<r + sh) 1 acc)))
     (<x == ':) (rdl >x (ln >x) sh u acc)
     (foldl (a \ e \ rd e sh u a) acc x))
    ; an inner let's names shadow throughout it: every def and its body see them all
    (rdl bs ns sh u acc) (? (atom? bs) acc
     (atom? >bs) (rd <bs (ns + sh) u acc)
     (: nd (dsug <bs <>bs) (rdl >>bs ns sh u (rd >nd (ns + sh) u acc))))
    (pairs bs) (atom? >bs ? () (dsug <bs <>bs . pairs >>bs))
    ds (pairs bs)
    rs (map (p \ <p . rd >p () 0 ()) ds)                                            ; per def, its reads
    (own? x) (0 <= peep vt x -1 < #ns)                                              ; one of this let's names
    es (map (r \ <r . foldl (a \ e \ (own? <e ? ((<e . <>e) . a) a)) () >r) rs)  ; the sibling reads, for boxfix
    (tab l) (foldl (t \ r \ pin t <r r) {} l)                                      ; rows by name
    bf (boxfix-es bs es (bnd + peep c 'orig ())) cs >bf ct (tab cs)   ; a fresh cell's thunk by its old spelling
    (cell v) (: p (ct v) (two? p ? <>p v))
    (add y sh acc) (elem y sh || elem y acc ? acc (y . acc))
    ; res: a read into (row . seen). a name resolves the same at every read but one an outer
    ; row reads for, whose names answer to the binders over that read, so only those stay unseen
    (res x sh b) (elem x >b ? b
     (: i (peep vt x -1)
      (i < #ns ? (add (cell x) sh <b . x . >b) (frame x (n - 1 - i) frs sh b))))
    (frame x e fs sh b) (fs @
     ([rows base m] . u) (? (base + m <= e) (add x sh <b . x . >b)             ; bound nearer than this let
                            (base <= e) (: p (assoc x rows) (two? p ? (foldl (a \ y \ add y sh a) <b >p . >b) (add x sh <b . x . >b)))
                            (frame x e u sh b))
     (add x sh <b . x . >b))
    ; per lambda row: reads in source order, the row's slot order
    (rowsof ds rs) (? (atom? ds) ()
     (: p <ds w (rowsof >ds >rs)
        (lambp >p && !(two? (ct <p)) ? ((<p . <(foldl (b \ e \ res <e >>e b) (() . ()) (rev ><rs))) . w) w)))
    rows (rowsof ds rs)
    ; a call to a sibling captures what it captures
    wt (tab rows)
    (grow s) (: s2 (foldl (a \ m \ (two? (wt m) ? (foldl (b \ v \ (elem v b ? b (v . b))) a >(wt m)) a)) s s)
                (#s2 = #s ? s (grow s2)))
    (<bf . map (r \ <r . filter (v \ !(two? (wt v))) (grow >r)) rows))
   (wxl1 c x r bnd) (wxl2 c x (relam x r (deeper (_ \ wx >r (<r + bnd)))))
   (wxl2 c x lam) (push c 'src (>lam . x), lam)            ; surface src for ala, stashed even on identity to keep the assoc order
   (wxb bs bnd fr) (?
    (atom? bs) bs
    (atom? >bs) (keep1 bs (deeper (_ \ wx <bs bnd)))
    (: nd (dsug <bs <>bs)               ; desugar (f a..) so wx's \ adds params to bnd
     (keep3 bs <nd (wxd >nd bnd fr) (wxb >>bs bnd fr))))
   (wxd d bnd fr) (!(lambp d) ? (wx d bnd)                        ; a lambda def walks under its let's frame
                     (push c 'fr fr, (: w (wx d bnd) (pop c 'fr, w))))
   (mark y) (tablet? c ? (wx (alpha y () c !(c 'par)) ()) y)                   ; c 0 answers the lowering unmarked
   (mark (lo ? x (lower x))))
  ; feel's helpers that read nothing of its frame: built once here, not at each compile
  ; alpha, before feel: an enclosing let's lambda row, met under a let, is rebuilt there from its
  ; imports by name, so a name of that let's that such a row could import takes a fresh one through
  ; the let (prel's lapart) and the import reads past it; c 'orig keeps each fresh name's old
  ; spelling for its cell's thunk. frs: per enclosing let, [its lambda rows' names, a list of sets of
  ; names: every name their texts hold, and the outer frames' sets those reach]. top: outside every
  ; lambda and let body, where a body-less let binds globals, read by name at run time, so it is
  ; no frame. names go in sets, so each let's text is walked once
  (anset x t) (? (nom? x || mint? x) (pin t x 1) (two? x) (anset >x (anset <x t)) t)
  ; each answers its x itself when nothing in it changes
  (alpha x frs c top) (?
   (atom? x) x
   (<x == '\) (atom? >>x ? x (: r (lp x) b (alpha >r frs c 0) (b == >r ? x ('\ . <r + [b]))))
   (<x == ':) (: o0 (peep c 'orig ())
                 ; a let reads a row where its text does, and where a name of its holds the row as its old
                 ; spelling: a cell's thunk reads it there, and the census follows the pair
                 ns (ln >x)
                 tx (anset >x {})
                 to (foldl (t \ n \ pin t (apo n o0) 1) {} ns)
                 hs (filter (f \ any (s \ peep tx s 0 || peep to s 0) <f) frs)
                 im (filter (n \ any (f \ any (u \ peep u n 0) (f 1)) hs) ns)
                 r (two? im ? (lapart >x im) (>x . ()))
                 ; a mint renamed again: pairs of this let's inner binders that named it name its new one.
                 ; only those: an inlined body copies its binders, mints and all, elsewhere
                 bk (map (p \ >p . <p) >r) ax (two? >r ? (anset <r {}) {})
                 rt (q \ (: h (mint? >q && peep ax <q 0 ? (assoc >q bk) ()) (two? h ? (<q . >h) q)))
                 _ (two? >r ? (pin c 'orig (map (p \ <p . apo >p o0) >r + map rt o0)) 0)
                 fs <r
                 ls (top && bodyless? fs ? () (filter (p \ lambp >p) (alprs fs)))
                 n0 (foldl (t \ p \ anset >p t) {} ls)
                 fr [(map cap ls) (n0 . catmap (f \ any (s \ peep n0 s 0) <f ? (f 1) ()) frs)]
                 f2 (alphal fs (two? ls ? (fr . frs) frs) c top)
                 (f2 == >x ? x (': . f2)))
   (mapi (e \ alpha e frs c top) x))
  (alprs bs) (atom? bs || atom? >bs ? () (dsug <bs <>bs . alprs >>bs))
  (alphal bs frs c top) (? (atom? bs) bs
                     (atom? >bs) (keep1 bs (alpha <bs frs c 0))
                     (: nd (dsug <bs <>bs) v (alpha >nd frs c top) r (alphal >>bs frs c top)
                        (v == >nd && r == >>bs ? bs (<nd . v . r))))
  ; --- the identity kit: unchanged -> the original, no copy --------------------------------
  ; a `:`-bound non-tail call allocates where an arg/tail-position call is free, so a walk
  ; result rides to its comparison as a sibling-call argument, never a fresh binding.
  (keep x r h) (r == >x ? x (h . r))                        ; the walked tail vs the original
  (keep2 x h r) (h == <x && r == >x ? x (h . r))           ; walked head and tail vs the original
  (keep1 b e) (e == <b ? b [e])
  (keep3 b p q r) (p == <b && q == <>b && r == >>b ? b (p . q . r))
  (mapi f x) (atom? x ? x (mapi2 x (f <x) (mapi f >x)))
  (mapi2 x e r) (e == <x && r == >x ? x (e . r))
  (relam x r b) (b == >r ? x ('\ . <r + [b]))              ; r = (lp x), b the walked body
  ; cst: kconst re-read as (const? . falsy?), so a folded test prunes its dead branch
  (cst t) (: c (kconst t)
             (? <c (1 . !>c)
                (atom? >t && atom? <t && !(nom? <t)) (1 . !<t)  ; (c) == c: a folded test lands wrapped
                0))
  ; fold: un-shadowed global head -> ap (fold/iop/apx); else an apx node (apx n head . args)
  ; carrying the strategy: n > 1 = the leading n-ary apply's width, 0 = the l2r chain.
  (fold c x bnd) (: h <x
   (? (atom? >x) x                          ; (f): ana's (atom? b) handles it
      ; a value head (opfix's glued lane, a macro splice): no binding reaches a value, so it
      ; takes feels' lane. a name: a shadowed one, or one with no global to shadow, is a local head
      (: g (nom? h)  v (g ? (gv h ()) h)
       (? (g ? ((v == () && !(feels v)) || elem h bnd) (charm? h || two? h)) (apx . 0 . x)
          (: _ (g ? (rowpin c h v) 0) hd (feels v) jf (g && !(nom? v) ? (jotfuse v) ()) n (two? jf ? (jotn x jf bnd) ())
           (? (two? n) (apx . napof v >x . ['\ (jnum? <n bnd (jotfuse 'ops) ? (jf 3) (jf 2))] . jotsub >x <jf <n)   ; a walker over jot: its twin, a number's own
              hd (flay (hd kconst >x) v x)
              g (apx . napof v >x . x)
              (apx . 0 . x)))))))
  ; flay: fold's decision laid as feel's markers, the head as x spells it when nothing folded into it
  (flay d v x) (: t <d (bake w) (charm? w ? w ['\ w])
                 (? (t == 'const) (bake (d 1))
                    (t == 'iop) (iop . d 1 . d 2)
                    (d 2 == v) (apx . d 1 . x)
                    (apx . d 1 . bake (d 2) . d 3)))
  ; the walked operand of a walker call is (jot N), as fold leaves it: (apx 0 jot N), the head
  ; book's jot by name or by value -> [N], else ()
  (jotn x jf bnd) (: a (two? jf && jf 1 = #>x && >x <jf) j (jotfuse 'jot)
   (two? a && <a == apx && 4 = #a && <>a == 0
    && (: h <>>a (h == j || h == 'jot && !(elem 'jot bnd) && gv 'jot () == j)) ? [<>>>a] ()))
  (jotsub as k n) (k = 0 ? (n . >as) (<as . jotsub >as (k - 1) n))
  ; jotin: a walker over (jot N) whose step is a lambda literal -> a counted loop with the step's
  ; body inline, the twin kept for a list N. the loop's own names are fresh and its ops spliced
  ; as values, so the body captures nothing. a fold's Z and N trade places only when one of them
  ; is plain
  ; dv: the local names as fusion's oracle reads them, jdefs' rows, a param [n 0]
  (jotin x bnd dv) (? (atom? x) x
                   (<x == '\) (atom? >>x ? x (: r (lp x) ps (jsyms <r) (relam x r (jotin >r (ps + bnd) (jvars ps + dv)))))
                   (<x == ':) (atom? >x ? x (: ns (ln >x) (keep x (jotinb >x (ns + bnd) (jdefs >x ns + dv)) ':)))
                   (npow (jotx (mapi (e \ jotin e bnd dv) (jfuse x bnd dv)) bnd)))
  ; (N x), N a literal 2..4: a number under apcap takes ipow's own products inline, the same tree
  ; and so the same answer; the rest, a function's church power, data's, a scare, keeps num-ap's lane
  (npow y) (two? y && charm? <y && 2 <= <y && <y <= 4 && 2 = #y ? (npow1 <y <>y) y)
  (npow1 n a) (: t (nom 0) h (nom 0) q (nom 0)
                 pw [': h [mulv 1 t] (n @ 2 [mulv h h]
                                           3 [mulv [mulv h h] t]
                                           [': q [mulv h h] [mulv q q]])]
                 [': t a ['? [numv t] ['? [lev n [peepv apv 0 0]] pw [n t]] [n t]]])
  (jotinb bs bnd dv) (? (atom? bs) bs
                        (atom? >bs) (keep1 bs (jotin <bs bnd dv))
                        (keep3 bs <bs (two? <bs ? (: ps (jsyms <bs) (jotin <>bs (ps + bnd) (jvars ps + dv))) (jotin <>bs bnd dv))
                               (jotinb >>bs bnd dv)))
  (jvars ps) (map (p \ [p 0]) ps)
  ; a :'s rows: a helper bound once [n 'fn lambda], a constant [n 'lit], else [n 0]
  (jdefs bs ns) (atom? bs || atom? >bs ? () (jdef <bs <>bs ns + jdefs >>bs ns))
  (jdef k v ns) (? (two? k) (nom? <k && 1 = #(filter (== <k) ns) ? [[<k 'fn ('\ . >k + [v])]] (jvars (jsyms k)))
                   (1 < #(filter (== k) ns)) [[k 0]]
                   (string? v || charm? v || gem? v) [[k 'lit]]
                   (two? v && <v == '\) [[k (atom? >>v ? 'lit 'fn) v]]
                   [[k 0]])
  (jdv h dv) (? (atom? dv) () (<<dv == h) <dv (jdv h >dv))
  ; fusion interleaves a stage's calls with the consumer's, so a stage fuses only when pure: each
  ; call a pure fn's, a pure local helper's (its own recursion taken as pure), a constant's, or a
  ; read where rd licenses one, the consumer writing nothing. vs: the helpers being visited
  jreads (map (n \ gv n ()) '(peep tally keys))
  (jp? x dv rd vs) (? (atom? x) 1
                      (<x == '\) (atom? >>x || (: r (lp x) (jp? >r (jvars (jsyms <r) + dv) rd vs)))
                      (<x == '? || <x == ':) (all (e \ atom? e || jp? e dv rd vs) >x)
                      (jph? <x >x dv rd vs && all (e \ jp? e dv rd vs) >x))
  (jph? h as dv rd vs) (? (nom? h) (: e (jdv h dv)
                                      (? (two? e) (e 1 @ 'fn (elem h vs || jp? (e 2) dv rd (h . vs)) 'lit 1 0)
                                         (jpv? (gv h ()) as dv rd vs)))
                          (two? h) 0
                          (jpv? h as dv rd vs))
  ; a walker is as pure as the fn it is handed
  (jpv? v as dv rd vs) (string? v || constellation? v || pure-hv? v as || rd && elem v jreads
                        || (jwalk? v && two? as && jpf? <as dv rd vs))
  (jpf? f dv rd vs) (nom? f ? (jph? f () dv rd vs) (jp? f dv rd vs))
  (jwalk? v) (v != () && (two? (jotfuse v) || v == jotfuse 'filter))
  ; fusion: a walker over a map/filter chain takes the stages into its step, one pass and no list
  ; between. a stage's fn and the consumer apply to fresh names, so nothing captures. [list step] places by kind
  (jfuse x bnd dv) (: h <x jf (nom? h && !(elem h bnd) ? (jotfuse (gv h ())) ())
     (? !(two? jf) x
        (: kind (jkind jf) (? (kind = 3) x
           ((? (kind < 2) [2 0] (kind = 2) [0 1] [1 0]) @ [li si]
            (: as >x F (as si) pl (jpeel (as li) bnd ())
              (? (atom? <pl || #as != jf 1 || !(atom? F || <F == '\ || jp? F dv 0 ())) x
                 (: rd (jpf? F dv 1 ()) ss <pl
                    (? !(all (s \ jpf? (s 1) dv rd ()) ss) x
                       (: a (nom 0) i (nom 0)
                          (step b) (? (kind = 0) ['\ a i b] (kind = 1) ['\ i a b] ['\ i b])
                          sk (? (kind < 2) a (kind = 2) () (kind = 4) 1 0)
                          (done v) (japp F (? (kind = 0) [a v] (kind = 1) [v a] [v]))
                          (<x . jput as li <>pl si (step (jbody ss i sk done)))))))))))))
  (jkind jf) (? (jf == jotfuse 'foldl) 0 (jf == jotfuse 'foldr) 1 (jf == jotfuse 'each) 2 (jf == jotfuse 'map) 3 (jf == jotfuse 'all) 4 5)
  (jput as li l si f) (atom? as ? as ((? (li = 0) l (si = 0) f <as) . jput >as (li - 1) l (si - 1) f))
  ; the stages, innermost first, and the list under them
  (jstage L bnd) (two? L && 3 = #L && nom? <L && !(elem <L bnd) ? (: v (gv <L ()) (? (jotfuse v == jotfuse 'map) 1 (v == jotfuse 'filter) 2 0)) 0)
  (jpeel L bnd ss) (: t (jstage L bnd) (t ? (jpeel <>>L bnd ([t <>L] . ss)) [ss L]))
  ; the step's body: v the element, sk a filtered one's answer, done the consumer on the last
  (jbody ss v sk done) (? (atom? ss) (done v)
                          (<ss @ [t f] (t = 1 ? (: w (nom 0) [': w (japp f [v]) (jbody >ss w sk done)])
                                                ['? (japp f [v]) (jbody >ss v sk done) sk])))
  ; f applied to fresh names: a plain lambda as a let, a partial flattened, else the call
  (japp f as) (? (two? f && <f == '\ && two? (jstep f #as)) (': . (jrows (init >f) as + [(last f)]))
                 (two? f && nom? <f && !(elem <f ['? '\ ':])) (f + as)
                 (f . as))
  (jrows ps as) (atom? ps ? () (<ps . <as . jrows >ps >as))
  (jsyms p) (? (nom? p) [p] (atom? p) () (jsyms <p + jsyms >p))
  (jplain? e) (atom? e || <e == '\ && atom? >>e)
  ; the step's params when it is (\ p.. B) with np distinct plain names, else ()
  (jstep s np) (two? s && <s == '\ && #s = np + 2 && (: ps (init >s)
                 (all (p \ nom? p && p != ()) ps && #ps = #(foldl (a \ p \ (elem p a ? a (p . a))) () ps))) ? (init >s) ())
  (jotx y bnd) (: h <y ops (jotfuse 'ops)
                  jf (nom? h && two? ops ? (gv h () @ v (nom? v || elem h bnd ? () (jotfuse v))) ())   ; a shadowed head has none
                  (? (two? jf && (jf 1) = #>y) (jotk y jf (jsrc (>y <jf) bnd) ops bnd) y))
  ; the source operand (jot N), the book's jot by name or by value -> [N], else ()
  (jsrc L bnd) (two? L && 2 = #L && (: j (jotfuse 'jot) h <L (h == j || h == 'jot && !(elem 'jot bnd) && gv 'jot () == j)) ? [<>L] ())
  (jotk y jf n ops bnd) (: as >y k <jf
                       (? !(two? n) y
                          (: kind (jkind jf)
                             F (as (k = 0 ? 1 0))
                             ps (jstep F (kind < 2 ? 2 1))
                             (? !(two? ps) y
                                (kind < 2 && !(jplain? <n || jplain? (as 1))) y
                                (jotloop kind F ps (last F) <n (as 1) ['\ (jf 2)] ops (jnum? <n bnd ops))))))
  ; N is a number for certain -- a numeric literal, or a book tally -- so no list can reach the loop
  ; ..or, as wx has lowered it, an (iop OP x) of tally's own op
  (jnum? N bnd ops) (charm? N || two? N && two? ops
                     && (: T (ops 4) h <N
                           (2 = #N && (h == T || h == 'tally && !(elem 'tally bnd) && gv 'tally () == T)
                            || 3 = #N && h == iop && <>N == pick 0 T)))
  (jotloop kind F ps B N Z tw ops num) (jotloop1 kind F ps B N Z tw ops @ [b n f l] (num ? (b + [l]) (b + [['? [<ops n] l f]])))   ; a whole N loops, the rest is the twin's
  ; -> [(: n N z Z) awaiting its body, n, the twin's call, the loop]
  (jotloop1 kind F ps B N Z tw ops)
   (: lt <>ops pl <>>ops cons (ops 3)
      n (nom 0) z (nom 0) go (nom 0) e (nom 0) I (kind = 1 ? <ps (ps (#ps - 1))) A <ps
      (? (kind = 0) [[': n N z Z] n [tw F z n] [': [go I A] ['? [lt I n] [go [pl I 1] B] A] [go 0 z]]]
         (kind = 1) [[': n N z Z] n [tw F z n] [': [go I] ['? [lt I n] [': (ps 1) [go [pl I 1]] B] z] [go 0]]]
         (kind = 2) [[': n N] n [tw n F] [': [go I] ['? [lt I n] [': e B [go [pl I 1]]]] [go 0]]]
         (kind > 3) (: t [go [pl I 1]] u (kind = 4)
                       [[': n N] n [tw F n] [': [go I] ['? [lt I n] (u ? ['? B t 0] ['? B 1 t]) u] [go 0]]])
         [[': n N] n [tw F n] [': [go I] ['? [lt I n] [': e B [cons e [go [pl I 1]]]]] [go 0]]]))   ; map: one list, front to back
  ; cprop: the partial-evaluation pre-pass, before wx and boxfix. it propagates a constant-bound
  ; var and folds a pure-fn call on constant args; pureset is the fold license and a
  ; bnd-shadowed head never folds (the alpha law). it prunes a cond's dead arms and unfolds no
  ; recursion. only an already-constant RHS propagates, so it is letrec-safe, and a
  ; non-constant rebind or a lambda param kills the name.
  (propk? v) <(kconst v)
  ; se, the static value env: a scope per binder, (tablet . parent). a name maps to its
  ; (name value) entry, or to segone where the binder hides an outer one; a miss asks the parent.
  ; a (segk kind) entry hides as segone does, its value unknown but its kind certain
  ; a (segal y kind) entry names another local, y, whose reads it stands for while no binder
  ; between hides y; a narrowing's scope (segnar) binds nothing
  segone (mint 0) segk (mint 0) segal (mint 0) segnar (mint 0)
  (seget x se) (? (atom? se) () (: v (peep <se x 0) (? (v == segone) () (two? v) (<v == segk || <v == segal ? () v) (seget x >se))))
  (sekind x se) (? (atom? se) () (: v (peep <se x 0) (? (v == segone) () (two? v) (<v == segk ? <>v (<v == segal) ? (v 2)) (sekind x >se))))
  ; the local x reads as, x itself unless an alias whose y is seen here as where it was bound
  (cpal x se) (: v (cpent x se) (two? v && <v == segal && cpsee <>v x se ? <>v x))
  (cpent x se) (? (atom? se) () (: v (peep <se x 0) (v == 0 ? (cpent x >se) v)))
  (cpsee y x se) (: f <se (peep f x 0 !== 0 ? 1 (peep f y 0 !== 0 && peep f segnar 0 == 0) 0 (cpsee y x >se)))
  ; cpkinds' row for a head by name or by value; a shadowed name is no book head, asked only on a hit
  (khead h hr bnd) (: r (peep cpkinds (nom? h ? (gv h ()) hr) ()) (two? r && !(nom? h && elem h bnd) ? r))
  ; a one-operand kind test whose operand's kind is certain -> (answer), else ()
  (cpktest h hr as se bnd) (: t (two? as && atom? >as ? (khead h hr bnd)) k (two? t && <t != 'head ? (cpkind <as se bnd))
                              (k ? [(t (k - 1))]))
  ; the kind e answers for certain, else ()
  (cpkind e se bnd) (? (charm? e) 1 (string? e) 2
                       (nom? e) (sekind e se)
                       (two? e) (: r (khead <e <e bnd) (two? r && <r == 'head && r 1 = #>e ? (r 2)))
                       ())
  ; a test (T x) of a local whose kind is not yet known -> [x then else], the kinds its holding
  ; and its failing make certain, else ()
  (cpnar c se bnd) (: x (two? c && two? >c && atom? >>c && nom? <>c ? (cpal <>c se))
                      r (nom? x && elem x bnd && atom? (seget x se) && sekind x se == () ? (khead <c <c bnd))
                      (two? r && <r != 'head ? [x (r 3) (r 4)]))
  ; se past that test: i 1 where it held, 2 where it failed
  (cpsek n i se) (: k (two? n ? (n i) 0) (k == 0 ? se (pin (pin {} segnar 1) <n [segk k] . se)))
  ; an arm of ? sees what its test made certain, the arms past a test what its failing did. a
  ; constant test keeps its live arm alone, so nothing walks the dead one
  (cpif as se fl op bnd pb) (? (atom? as) as
     (atom? >as) (keep1 as (cprop <as se fl op bnd pb))
     (: n (cpnar <as se bnd) t (cprop <as se fl op bnd pb) k (cst t)
        (? (atom? k) (keep3 as t (cprop <>as (cpsek n 1 se) fl op bnd pb) (cpif >>as (cpsek n 2 se) fl op bnd pb))
           >k (atom? >>as ? [()] (cpif >>as se fl op bnd pb))
           [(cprop <>as se fl op bnd pb)])))
  ; && and ||'s operands, each seeing what the ones before it made certain by reaching it
  (cpops h as se fl op bnd pb) (? (atom? as) as
     (atom? >as) [(cprop <as se fl op bnd pb)]
     (cprop <as se fl 0 bnd pb . cpops h >as (cpsek (cpnar <as se bnd) (h == '&& ? 1 2) se) fl op bnd pb))
  (sehide ns se) (foldl (\ t n (pin t n segone)) {} ns . se)   ; a binder's scope, its names hidden
  (cbake v) (v == () || !(nom? v || two? v) ? v ['\ v])                       ; folded value -> source
  (kval v) (atom? v ? v <>v)                                                  ; a const form -> its value
  allk (all propk?)
  ; apply the fn to the consts. a partial of a pure fn is pure at every arity, so this applies
  ; without re-asking; but over-application can make a church numeral, so a step that grows
  ; residualizes the rest, as cpap does.
  (foldc o as) (atom? as ? (cbake o)
                (: r (o (kval <as))
                 (cpgrew? o r ? (cbake o . as)
                                (foldc r >as))))
  ; cpap: fold a head's known prefix, one operand at a time, while the value in hand still
  ; applies purely: ("ab" "cd" x) leaves ("abcd" x), (3 2 x) leaves (8 x). a numeric head is
  ; held to a charm-sized answer, since church application can answer an unboundedly large
  ; value from a tiny form. `star?` drops the containers, whose magnitude says nothing of size.
  (cpgrew? v r) (constellation? v && !(star? r && abs r <= max-charm))
  ; a nif the args saturate inlines as an iop in feels' lane, so its prefix stays an operand
  (nifsat? v as) (!(charm? v) && lvm_cur == pick 0 v && lvm_ret0 == pick 3 v && peek 1 v = #as)
  (cpap v as) (: k (two? as ? (kconst <as))
   (? (atom? as) (cbake v)                                              ; every operand consumed -> the value
      !(<k && pure-ap? v >k) (cbake v . as)                      ; unknown operand or an impure apply -> stop
      (: r (v >k) (cpgrew? v r ? (cbake v . as)                      ; ... or a numeral that left the charm band
                      (cpap r >as)))))
  ; --- the known-lambda inliner (cprop's beta-reduction lane) ----------------------------
  ; beta-reduce an application whose resolved head is a statically-known lambda. three gates: the
  ; lambda is inlinable (non-recursive, body bsub-safe, and closed, so it means the same at the
  ; call site), the args are pure (allp), and a fuel bound caps the cascade. an under-saturated
  ; call substitutes the given args and answers a \ of the rest.
  ; `=` does not bridge beta, so a beta-produced closure must never escape where =/==/show could
  ; observe it: one is committed only when consumed (op=1, an enclosing application's head), and
  ; at a value position (op=0) the un-inlined source stays.
  ; the purity oracle: applying v to this known first operand is effect-free. readset is pure
  ; only on an immutable container, which is why k is a parameter.
  (pure-fn? v k) (pureset v || readset v && (string? k || two? k))
  ; two operands, always: under-applied this answers a closure, which is truthy, and every
  ; purity gate below silently opens. `as` is the arg forms: a non-constant denies readset.
  (pure-hv? v as) (pure-fn? v (: k (two? as ? (kconst <as)) (<k ? >k)))
  (pure-head? h as) (pure-hv? (gv h ()) as)
  ; pure-ap?: the same question for cpap's walk, widened by the data lanes, which never run what
  ; they are handed. a partial of a pure fn is not itself in pureset, so the walk stops at one:
  ; ((+) 1 2 x) folds ((+) 1) and no further. () is named apart: nom? declines it.
  (pure-ap? v k) (string? v || two? v || nom? v || v == () || constellation? v || pure-fn? v k)
  (allp as se) (all (a \ purep a se) as)
  (purep a se) (: h <a (?                                                                     ; effect-free -> duplicable/droppable
   (h = '\ || atom? a) 1
   (h = '?) (allp >a se)
   (nom? h) (: e (seget h se)                                              ; a known pure lambda or a pure fn, applied to pure args
    (? (two? e && lambp <>e) (allp >a se) (pure-head? h >a) (allp >a se)))))
  (smpl? x) (?                                                                        ; bsub-safe body: no : / macro head
   (atom? x) 1
   (<x == ':) 0
   (<x == '\) (atom? >>x || smpl? <>x)
   (nom? <x) (!(macros <x) && all smpl? x)
   (all smpl? x))
  (fvs x bs) (?                                                                       ; free vars of a simple term
   (nom? x) (x == () || elem x bs ? () [x])
   (atom? x) ()
   (<x == '\) (two? >>x ? (: r (lp x) (fvs (last x) (<r + bs))))
   (foldl (a \ e \ a + fvs e bs) () x))
  (closedl? lam) (all (v \ gv v ()) (fvs lam ()))                            ; every free var a global (means the same elsewhere)
  (pbody? x bnd) (?                                                                   ; body is pure: every call head a pure fn or a param
   (atom? x) 1
   (<x == '?) (all (e \ pbody? e bnd) >x)
   (<x == '\) (atom? >>x ? 1 (: r (lp x) (pbody? (last x) (<r + bnd))))
   (nom? <x) ((pure-head? <x >x || elem <x bnd) && all (e \ pbody? e bnd) >x)
   (all (e \ pbody? e bnd) x))
  (inlinable? nm lam) (lambp lam && smpl? lam && closedl? lam && pbody? lam () && !(w nm lam 0 0 0))
  (rmkeys ps env) (filter (p \ !(elem <p ps)) env)                         ; drop shadowed substitutions
  (colnms bs) (atom? >bs ? ()                                                  ; a :'s binder noms, a define's head too
               (: n <(dsug <bs 0) (nom? n ? (n . colnms >>bs) (colnms >>bs))))
  ; ps over env: a mint for a name some value substituted under it reads, else the name kept
  (occn v e) (? (e == v) 1 (atom? e) 0 (occn v <e || occn v >e))
  ; v read under no lambda, so before a let's later pins; a let rebinding v reads it so up to its own first row
  (bare v e) (? (e == v) 1 (atom? e) 0 (<e == '\) 0
                (<e == ':) (elem v (colnms >e) ? (bearly v >e) (any (bare v) >e))
                (any (bare v) e))
  (bearly v bs) (two? bs && two? >bs && (!(two? <bs) && bare v <>bs || <(dsug <bs 0) != v && bearly v >>bs))
  (oearly v bs) (two? bs && two? >bs && (occn v <>bs || <(dsug <bs 0) != v && oearly v >>bs))   ; any read, a closure's too
  (bfresh ps env) (: vs (map cup (rmkeys ps env)) (map (p \ p . (p != '_ && any (occn p) vs ? (nom 0) p)) ps))
  (bsub env x) (?                                                                     ; capture-avoiding substitution
   (nom? x) (assq x env @ (_ . x) x x)
   (atom? x) x
   (<x == '\) (atom? >>x ? x
      (: r (lp x) ps <r ren (bfresh ps env)                                ; a binder renames only where it would capture
         ('\ . (map cup ren + [(bsub (ren + rmkeys ps env) (last x))]))))
   (<x == ':) (: y (': . dsrows >x) nms (colnms >y)                       ; whole-form: every row and the body see every row
                 un (foldl (a \ n \ (elem n a ? a (n . a))) () nms)          ; a name bound twice is one cell, so one name
                 ren (bfresh un env)
                 in (map (e \ bsub (ren + rmkeys nms env) e) y)
                 ; a name read at or before its first row starts at its outer value: when the
                 ; substitution or a rename moves that, it is bound around the let by its new name.
                 ; a substituted value stands anywhere, so any read binds it; a renamed outer may
                 ; not exist, so only a bare read, which would have scared anyway. a name bound
                 ; once to a lambda holds it from the start and reads no outer
                 (outer n) (: r (assq n ren @ (_ . m) m n) s (assq n env) o (s @ (_ . v) v n)
                              (n == '_ || r == o || lam1 n || !((two? s ? oearly bearly) n >y) ? () [r o]))
                 (lam1 n) (#(filter (== n) nms) = 1 && lambp (rowof n >y))
                 out (catmap outer un)
              (atom? out ? in (': . out + [in])))
   (map (e \ bsub env e) x))
  (rowof n bs) (? (atom? bs || atom? >bs) () (<bs == n) <>bs (rowof n >>bs))   ; over dsrows' (n d ..)
  (dsrows bs) (atom? >bs ? bs (dsug <bs <>bs @ (n . d) (n . d . dsrows >>bs)))   ; (f a) B as f (\ a B), so the renaming sees f
  (beta lam as) (: r (lp lam) ps <r np #ps                               ; apply a lambda to args (curried)
   (#as < np ?                                                             ; under-saturated -> substitute the given,
      (bsub (zip ps as) ('\ . drop #as ps + [(last lam)]))             ;   answer a \ of the rest
      (: bd2 (bsub (zip ps (take np as)) (last lam)) rest (drop np as)
         (two? rest ? (bd2 . rest) bd2))))
  ; --- the binding splice (laws: test/uuspllaw.l) --------------
  ; a saturated known-lambda call with an impure arg. pure args substitute; the last effectful
  ; arg substitutes too when its param is read exactly once, unconditionally, and the body is
  ; otherwise pure. every other effectful arg binds once to a fresh nom, in call order, ahead
  ; of the body. a read-many effectful form is never substituted.
  ; rdn: reads of param v in x. an occurrence under \ or ? counts double (it can run zero or
  ; many times), a shadowing binder zeroes its subtree, a quote is data.
  (rdn v x) (?
   (nom? x) (x == v)
   (atom? x) 0
   (<x == '\) (atom? >>x ? 0 (: r (lp x) (elem v <r ? 0 (2 * rdn v (last x)))))
   (<x == '?) (2 * foldl (a \ e \ a + rdn v e) 0 >x)
   (<x == ':) (elem v (colnms >x) ? 0 (foldl (a \ e \ a + rdn v e) 0 >x))
   (foldl (a \ e \ a + rdn v e) 0 x))
  (lasti ps as se) (atom? ps ? -1                                             ; index of the last effectful arg, -1 = none
   (: k (lasti >ps >as se)
    (0 <= k ? (1 + k) (purep <as se) -1 0)))
  (spl ps as se i si bd) (atom? ps ? '(())                               ; (binds . env), call order; si = the substitutable index
   (: r (spl >ps >as se (i + 1) si bd) p <ps a <as
    (? (purep a se) (<r . ((p . a) . >r))
       (i = si && 1 = rdn p bd) (<r . ((p . a) . >r))                  ; the licensed effectful substitution
       (: n (nom 0) ((n . a . <r) . ((p . n) . >r))))))
  (bspl x h h2 hr as se fl op bnd pb) (: r (lp hr) np #<r
   (#as < np ? (keep2 x h2 as)                                           ; under-saturated -> decline: a partial's effects fire at build time
    (: bd0 (last hr)
       ; a nom head resolved through se already passed pbody? at admission
       bok (nom? h || pbody? hr ())
       sp (spl <r (take np as) se 0 (bok ? (lasti <r (take np as) se) -1) bd0)
       bd (bsub >sp bd0)
       rest (drop np as)
     (op || two? rest || !(lambp bd) ?
        (: f2 (atom? <sp ? bd (': . (<sp + [bd])))                          ; no binding left -> no let: the call is gone
           (cprop (two? rest ? (f2 . rest) f2) se (burn fl) op bnd pb))
        (keep2 x h2 as)))))                                                     ; a lambda body escaping at a value position -> decline (the escape law)
  ; a param that shadows an enclosing lambda param or let name renames to a fresh mint (with its
  ; like-named inners: one cluster) -- ana's letrec loads
  ; a sibling's captures by name at each reference site, and a shadow would hand it its own value.
  (cplam x se fl op bnd pb) (atom? >>x ? x                                       ; (\ v) quote -> leave
   (: r (lp x)
    (any (p \ p != '_ && elem p pb) <r ?
       (cplam (foldl (\ z p (p != '_ && elem p pb ? (sub1 z p (nom 0)) z)) x <r) se fl op bnd pb)
       (relam x r (cprop >r (sehide <r se) fl 0 (<r + bnd) (<r + pb))))))          ; the body is a value -> op 0
  ; se is the let's own scope, its names hidden on the way in: each binding pins its name as it
  ; goes, so a value sees the bindings before it and the body sees them all
  ; a name bound twice (dn) is a cell's, so it enters se as unknown. a lambda the hoist moves
  ; runs before the value rows above it, so they are hidden from it again (vs, hs lazily)
  (cpbinds bs se fl op bnd pb dn vs hs) (?
   (atom? bs) bs
   (atom? >bs) (keep1 bs (cprop <bs se fl op bnd pb))                              ; the let's body inherits the let's op
   (: nd (dsug <bs <>bs) nm <nd lm (lambp >nd)
      v1 (cprop >nd (lm && two? vs && elem nm (hs 0) ? (sehide vs se) se) fl 0 bnd pb)   ; a binding value is a value -> op 0
      _ (pin <se nm (elem nm dn ? segone
                     (propk? v1 || inlinable? nm v1) [nm v1]                  ; a const or a known pure lambda enters se,
                      (nom? v1 && v1 != () && elem v1 bnd && peep <se v1 0 == 0) [segal v1 (cpkind v1 se bnd)]   ; a local of an outer scope its alias,
                      (cpkind v1 se bnd @ k (k ? [segk k] segone))))                 ; else its kind
      b (two? <bs ? (usug <bs v1) segone)                                    ; a define keeps its sugar
      vs2 (lm || nm == '_ ? vs (nm . vs))
      (b == segone ? (keep3 bs nm v1 (cpbinds >>bs se fl op bnd pb dn vs2 hs)) (keep3 bs <bs b (cpbinds >>bs se fl op bnd pb dn vs2 hs)))))
  ; the names the hoist moves, asked once
  (cphs fs) (: m {} (_ \ (: c (peep m 0 ()) (two? c ? <c
                (: h (cpbless? fs ? () (: prs <(bpr fs) (hoist prs (breads prs)))) _ (pin m 0 [h]) h)))))
  ; an alias row nothing else in the let reads goes; a bodyless let's rows bind, and a const's
  ; row stays for the glaze's autospec, which reads it
  (cpdead bs) (cpbless? bs || !(cpalr bs) ? bs (: t (ocnt bs {})
                    (go r) (? (atom? r || atom? >r) r
                              (nom? <r && <r != () && t <r == 1 && nom? <>r && <>r != ()) (go >>r)
                              (<r . <>r . go >>r))
                    (go bs)))
  (cpbless? l) (? (atom? l) 1 (atom? >l) 0 (cpbless? >>l))
  (cpalr l) (? (atom? l || atom? >l) 0 (nom? <>l && <>l != ()) 1 (cpalr >>l))
  (ocnt e t) (? (nom? e) (pin t e (peep t e 0 + 1)) (atom? e) t (ocnt >e (ocnt <e t)))
  ; usug: the body under a define's head (f a..), dsug undone, or segone where cprop changed its lambdas
  (usug k v) (? (atom? k) v
                (: w (usug <k v) (w != segone && two? w && <w == '\ && init >w = >k ? (last w) segone)))
  ; bnd: the lexical binder set (\ params + : names): a local is never a macro head, and se can't
  ; stand in, since absence from se doesn't tell local from global.
  ; the atom test stays out of the @ chain: as the pin ^x it would compile to a deep `=`
  (cprop x se fl op bnd pb) (atom? x ?
   (nom? x ? (cpent x se @ (n . e . _) (n == segal ? (cpsee e x se ? e x) (n == segk || lambp e) ? x e) x) x)   ; a const var -> its value, an alias its local; a lambda stays its name
   (<x @
   '\ (cplam x se fl op bnd pb)
   ': (ln >x @ ns (: s (sehide ns se) dn (filter (n \ n != '_ && 1 < #(filter (m \ m == n) ns)) ns)
                    d (cpdead (cpbinds >x s fl op (ns + bnd) (ns + pb) dn () (cphs >x)))
                    (atom? >d ? <d (keep x d ':))))
   '? (cpif >x se fl op bnd pb @ r (two? r && atom? >r ? <r (keep x r '?)))   ; a lone arm is the cond
   h (: e0 (nom? h ? (cpent h se) ())
     (? (two? e0 && <e0 == segal && cpsee <>e0 h se) (cprop (<>e0 . >x) se fl op bnd pb)   ; an alias head reads as its local
     (: m (nom? h ? (macros h) 0)                                          ; an unshadowed macro head expands on raw args
      (? (m && !(elem h bnd) && (h == '&& || h == '||)) (cpand h (cpops h >x se fl op bnd pb) bnd)
         (m && !(elem h bnd)) (cprop (opfix-past (m >x) (filter two? >x)) se fl op bnd pb)     ; the expansion is source: opfix lowers its binders' patterns
         (: as (mapi (e \ cprop e se fl 0 bnd pb) >x)
            hr (nom? h ? (two? e0 && <e0 != segk && <e0 != segal ? <>e0 h) (cprop h se fl 1 bnd pb)) ; head is consumed -> op 1
            h2 (nom? h ? (propk? hr && (kind hr) != 'lambda ? hr h) hr)       ; a const-bound nom emits its value; a closure stays a nom
            hk (kconst hr)
            kv (cpktest h hr as se bnd)
            (? (two? kv) <kv                                                                                    ; (two? n): its kind answers
               (dch? hr as bnd se fl) (cprop (dch-ap <as hr >as) se fl op bnd pb)                 ; (N f x ..)
               (two? hr && 2 = #hr && dch? <hr (>hr + as) bnd se fl)
                 (cprop (dch-ap <>hr <hr as) se fl op bnd pb)                                     ; ((N f) x ..)
               (lambp hr && two? as && fuel? fl hr)
                (? (allp as se)
                    (: red (cprop (beta hr as) se (burn fl) op bnd pb)                         ; known lambda -> beta, re-cprop (fuel-bounded)
                     (op || !(lambp red) ? red (keep2 x h2 as)))                    ; escaping lambda result -> keep the closure
                   (bspl x h h2 hr as se fl op bnd pb))
               (nom? h && allk as && pure-head? h as && !(elem h bnd))            ; pure-fn on consts -> fold; a binder
                 (foldc (gv h ()) as)                                                ;   spelled like an op still shadows
               ; the same fold for a value head, a macro splice: no name to shadow, so no bnd
               ; guard. ahead of cpap: cpap's licence stops at the first partial, and its
               ; residual reads as a two? head that feels' lane then declines.
               (<hk && atom? >hk && allk as && pure-hv? >hk as)
                 (foldc >hk as)
               (two? as && propk? <as && <hk && pure-ap? >hk (kval <as) && !(nifsat? >hk as))   ; fold the known prefix; an unknown tail
                 (cpap >hk as)                                                       ;   keeps the value as its head
               (keep2 x h2 as)))))))))
  ; && and || keep the macro's answer without its let where the left operand may be read twice:
  ; (? a b a) and (? a a b), the shape the glaze's recognizers read
  ; its operands come propagated: a sibling cprop's show would carry twice
  (cpand h as bnd) (? (atom? as) (h == '&& ? 1 0)
     (atom? >as) <as
     (: a <as r (cpand h >as bnd)
        (? (cp01? a bnd) (h == '&& ? ['? a r 0] ['? a 1 r])                  ; a kind test answers 0 or 1
           (dupok? a bnd) (h == '&& ? ['? a r a] ['? a a r])
           (: y (nom 0) [': y a (h == '&& ? ['? y r y] ['? y y r])]))))
  (cp01? a bnd) (two? a && nom? <a && !(elem <a bnd) && two? >a && atom? >>a
                 && (: k (peep cpkinds (gv <a ()) ()) (two? k && <k != 'head)))
  ; dupok?: a leaf, or a pure fn over dupok? operands in nine nodes or fewer: cheap to read twice, the same answer both times
  (dupok? a bnd) (? (atom? a) 1
                    (9 < nsz a) 0
                    (: h <a ((? (nom? h) (!(elem h bnd) && pure-head? h >a)
                                (atom? h) (pure-hv? h >a)
                                0)
                             && all (e \ dupok? e bnd) >a)))
  ; dechurch: a numeral N under 64 applied to a literal function -- a lambda, or a dyadic op's
  ; partial on pure operands, which a copy evaluates no more often -- and an operand is f nested
  ; N deep, love's church power, written out so the beta lane above can take each f
  dch-ops '(+ - * // % & | ^)
  (dch-op? o bnd) (nom? o ? (elem o dch-ops && !(elem o bnd)) (any (s \ o == gv s ()) dch-ops))
  (dch-fn? f bnd se) (lambp f || two? f && 2 = #f && dch-op? <f bnd && allp >f se)
  (dch? n as bnd se fl) (charm? n && 0 <= n && n < 64 && two? as && two? >as && dch-fn? <as bnd se
                         && n * nsz <as <= left fl)
  (dch-nest f n x) (: y (n = 0 ? x (dch-nest f (n - 1) x)) (? (n = 0) x (lambp f) [f y] (f + [y])))   ; a partial takes its operand curried: (+ i y)
  (dch-ap f n as) (: y (dch-nest f n <as) (atom? >as ? y (y . >as)))
  (sub1 x p m) (? (x == p) m  (atom? x) x  (<x == '\ && atom? >>x) x
                  (mapi2 x (sub1 <x p m) (sub1 >x p m)))
  ; the fuel: (depth . box), the betas left on this path and the nodes the whole form may
  ; still copy. depth alone bounds a chain, not a tree, where each level can double. a form
  ; copies at most 256 plus 16 per node of its own. the box holds [form] until the first beta
  ; asks, so a form that inlines nothing is never measured
  (left fl) (: b >fl v (peep b 0 0) (? (two? v) (: n (256 + 16 * nsz <v) _ (pin b 0 n) n) v))
  (fuel? fl lam) (: n (nsz (last lam)) _ (pin >fl 'z n) (0 < <fl && n <= left fl))   ; z: the size asked, for burn
  (burn fl) (: b >fl _ (pin b 0 (left fl - peep b 'z 0)) ((<fl - 1) . b))
  (nsz y) (? (two? y) (nsz <y + nsz >y) 1)
  ; lower: cprop then jotin. bnd seeds (), not 0: `list + 0` would carry 0 into every binder set
  (lower y) (jotin (cprop y () (64 . {0 [y]}) 0 () ()) () ())
  ; a bare symbol is a variable reference, except (), a literal: as a variable it would become a
  ; spurious import. the test is `!= ()`, not nil?: boxfix's cell names are nameless mints, also
  ; nil?, and must still reach ava.
  ; iop/apx stay `=` tests, not ^-pins in an @ chain: a pin reads the name at compile, and these
  ; are letrec siblings not yet built, so the lane would go missing.
  (ana c x) (? (nom? x && x != ())  (ava c x)
               (atom? x) (kim x)
               (: a <x b >x (?
                (atom? b) (ana c a)
                (a = '? ) (aco c b)
                (a = '\ ) (atom? >b ? (kim <b) (ana c (ala c () b 0 1)))
                (a = ': ) (ale c <b >b ())               ; the singleton (: x); feel tags every other let
                (a = letc) (ale c <>b >>b <b)
                (a = iop) (iap c b)
                (a = apx) (apxh c b)
                (app c a b))))     ; never a macro: feel expanded them all
  (push c k x) (pin c k (x . c k), x)
  (pop c k) (c k @ (a . u) (pin c k u, a))
  ; the stack: 'sn slots deep; 'st has each depth's name (a charm key) and each name's depths,
  ; newest first. a restore only lowers 'sn, so a name's depth holds while 'st has it there
  (sput c n) (: k (c 'sn) t (c 'st)
               (pin t k n, charm? n || pin t n (k . t n), pin c 'sn (k + 1), n))
  ; sat: the depth of x's topmost slot, or -1; the stale depths ahead of it go
  (sat c x) (!c ? -1 (: t (c 'st) n (c 'sn)
              (live l) (two? l && !(<l < n && t <l == x) ? (live >l) l)
              l (t x) l2 (live l)
             (l2 == l || pin t x l2, two? l2 ? <l2 -1)))
  (sidx c x) (c 'sn - 1 - sat c x)   ; x's slot counted from the top, as karg takes it
  (iap c b) (: op <b as >b                       ; (iop op . args) -> inline the vm op
   (atom? >as ? (ana c <as * em1 op)      ; one arg
      (: s (c 'sn) k (apr2l c as) (pin c 'sn s, k * em1 op)))) ; n-ary, r2l args
  ; apxh: (apx n head . args) -> apply. n > 1 -> r2l eval of the leading n args and one n-ary
  ; apply, surplus args curried onto the answer l2r; n = 1 -> the plain 1-ary chain; n = 0 ->
  ; unknown, the optimistic apply. n comes from fold/napof, read off the head's value.
  (apxh c b) (: nary <b head <>b args >>b
              ; lvm_apn enters the callee at cell+2, past the lvm_cur prologue, so `apn n` is sound
              ; only where n is the callee's arity, which napof reads off the value itself. any
              ; other width rides apo, which checks the callee and lays the l2r chain when it misses.
              n2 (? (1 < nary) nary
                    (1 = nary || atom? >args) 0      ; a one-arg head, or one arg: the chain
                    #args)
              f (ana c head) s (c 'sn) _ (sput c 0) s2 (c 'sn)
              g (n2 ? (napn c args n2 s2 (1 < nary ? 0 1)) (apl2r c args))
              (pin c 'sn s, f * g))
  ; napn: the n-ary apply, then the surplus. the pin puts the compile-time stack back at the head
  ; slot -- apn consumes its arg slots and leaves the answer there, which is where l2r addresses from.
  ; o: the apo lane, the width a guess apo checks
  (napn c args n s o) (: r (drop n args)
                       g (apr2l c (take n args) * (o ? kapo kap) n)
                     (pin c 'sn s,
                      atom? r ? g (g * apl2r c r)))
  (app c a b) (: f (ana c a)
                 s (c 'sn)
                 g (sput c 0,
                    apimp c b)
               (pin c 'sn s, f * g))
 (apl2r c b) (?- id (two? b) (: f (ana c <b) g (apl2r c >b) (f * kap 1 * g)))
 ; apimp: a closure's entry applied to its imports, which are loads and leave it short -- two
 ; or more lay one partial, an uncn cell, where the chain lays one a name
 (apimp c b) (? (atom? b || atom? >b || !(all nom? b)) (apl2r c b)
                (: s (c 'sn) g (apr2l c b * kpart #b) (pin c 'sn s, g)))
 (apr2l c b) (?- id (two? b) (: g (apr2l c >b) f (ana c <b) (sput c 0, g * f)))
 (kap n k m) (kapv lvm_apn lvm_tapn n k m)
 (kapo n k m) (kapv lvm_apo lvm_tapo n k m)
 (kpart n k m) (kapv lvm_part lvm_tpart n k m)
 (kapv a t n k m)
  (:- (p j)
    j (k (2 + m))
    p (pick 0 j == lvm_ret ?                              ; peep the continuation for ret -> tail
       (n > 1 ? (place -1 t * poke 0 n) (place 0 lvm_tap))
       (n > 1 ? (p2 a n) (place -1 lvm_ap))))

  ; aco -- compile a cond (? test result .. else). jump-threaded: a test branches (lvm_cond) to the
  ; next clause on false, else runs its result and jumps to the join, the cond's continuation k,
  ; recorded on the 'join stack for the duration. a constant test picks its branch outright.
  (aco c b) (:- (: f (clauses b) (\ k n (: k2 (f (push c 'join * k) n) (pop c 'join, k2))))
   ; tojoin: after a result, jump to the join (top of 'join), or copy a ret/tap/tapn join inline
   (tojoin k n) (:
    j (k $ 3 + n)
    a <(c 'join)
    i (pick 0 a)
    (? (lvm_ret == i || lvm_tap == i) (p2 i (peek 1 a) j)
       (lvm_tapn == i || lvm_tapo == i) (p2 i (peek 1 a) (poke -1 (peek 2 a) j))
                                      (p2 lvm_jump a j)))
   ; clauses: t/result pairs then a trailing else. a constant test folds to one branch; else emit
   ; lvm_cond -- true runs `then` + jumps to join, false falls to `rest`.
   (clauses b) (?
    (atom? b) (kim () * tojoin)                       ; no else: (), then join
    (atom? >b) (ana c <b * tojoin)            ; trailing else: result, then join
    ((atom? >>b || atom? >>>b) && two? (nilt c <b)) (clauses [<(nilt c <b) (atom? >>b ? () <>>b) <>b])   ; (nil? e) c el is e el c
    (: test (ana c <b)
       then (ana c <>b)
       rest (clauses >>b)
       ; both peeled alike: kim is a closure, and pro peels a one-import partial but not an uncn
       (pro kim = pro test ? (peek 3 test ? (then * tojoin) rest)   ; constant test -> pick a branch
        (x \ (test (n \
         (: k (push c 'alt * rest x)                  ; k = the false branch (the rest)
            j (then (tojoin k) $ 2 + n)                    ; true: then, jump to join, into k
            (p2 lvm_cond (pop c 'alt) j)))))))))

  ; an exact (nil? e) -> [e], else (): fold's (iop OP e), the nif's value as head, or its name
  ; where no local binds it
  (nilt c t) (two? t && two? >t && (? (<t == iop) (3 = #t && <>t == nilop ? [(t 2)])
                                      (atom? >>t && (<t == nilv || <t == 'nil? && !(aloc? c 'nil?))) [<>t]))
  (aloc? c x) (? !c 0 (two? (assq x (c 'lam)) || 0 <= sat c x || 0 <= lidx x (c 'imp + c 'arg)) 1
                 (aloc? (c 'par) x))
  ; recursive-fn ref: a built closure is a constant like any other, through kim's fusion, else
  ; `quote 0` + a backpatch site (lfd . box-of-cell) on the scope for wire to resolve. the cell
  ; rides a box (pin, barriered): a raw poke into tenured data escapes the precise barrier.
  (qsite site k n) (: cell (poke -1 0 * k $ 2 + n)
                      _ (pin >site 0 cell)
                    (place -1 lvm_quote cell))
  ; a closure cell is a box holding (entry . imports): mkc makes, cof reads, cput stores
  (mkc v) {0 v}
  (cof e) (peep >e 0 0)
  (cput e v) (pin >e 0 v, v)
  (lz c lfd scope)(: code <(cof lfd)
                   p (code ? (kim code)
                        (: site (lfd . {})
                         (pin scope 'sites (site . scope 'sites),
                          qsite site)))
                   q (sput c 0,
                      apimp c >(cof lfd))
                 (pin c 'sn (c 'sn - 1),
                  p * q))
  (ava c x) (avw c c x)
  (avw c d x)
   (!d ?
    (: y (gv x gone) (y == gone ? (em2 lvm_index x) (rowpin c x y, kim y)))   ; ==, not the pin: see gv
    (: lfd (assq x (d 'lam)) home (d == c)
     (? (two? lfd) (lz c lfd d)
        (: (stki d2) (lidx x (d2 'imp + d2 'arg))
           (q i j m) (karg (i + stki c) j m)
         (?- (avw c (d 'par) x)
          (0 <= sat d x) (home ? (karg (sidx c x))
                         (c 'par ? (push c 'imp x), q (c 'sn)))
          (elem x (d 'lets) && !(peep d 'glob 0)) (scare 'ev-inconsistent [x 'no-slot])   ; a read before its row
          ; a global let's name its row cannot see reads the global, past the let
          (stki d >= 0) (home ? (q (c 'sn))
                         (c 'par ? (push c 'imp x), q (c 'sn))))))))
  ; lambda analyzer
  (ala c imp exp nm hq) (:
   d (sco c (init exp) imp)
   ic (pin (tablet 0) 'l ())                       ; this lambda's inner-closure record, filled by the alas under it
   _ (pin d 'inl ic)
   ; a profiling love names the thread: the binding's name, its enclosing lambdas' after it, an
   ; anonymous one counted, in a cell ahead of the entry, where the sampler reads it off the head.
   ; love-prof is a constant, so elsewhere the arms fold away and no row of theirs is left
   k (love-prof
      ? (: (up s) (? !(tablet? s) 0 (peep s 'pnm 0 @ 0 (up (s 'par)) _ s))
           o (up c)
           b (? (nm == 0 || mint? nm) (: t (tablet? o ? o (rootc c)) j (peep t 'anon 0 + 1) (pin t 'anon j, j)) nm)
           (pin d 'pnm (b . (tablet? o ? (o 'pnm) ())), ana d (last exp) (k0 d)))
      (ana d (last exp) (k0 d)))
   a (ary d)
   e (love-prof ? (seek 1 (trim (poke -1 (d 'pnm) ((a = 1 ? k (em2 lvm_cur a k)) 1))))
                (trim ((a = 1 ? k (em2 lvm_cur a k)) 0)))
   os (assq exp (rootc c 'src))
   ; the surface (\ imps.. params.. body), for the hook to compile from
   s ('\ . (d 'imp + (two? os ? >>os exp)))
   hk (gv 'natjit 0)
   r ((!hk ? e (hq ? (hk e s a gv (farq c) (lamsup c) nm iop apx (ic 'l) (rootc c)) e)) . d 'imp)
   ; the record (exp src-tail (entry . imports)) rides up to the nearest enclosing lambda's,
   ; ahead of its subtree's, so a hook finds an inner lambda site under its body by identity
   up (lamsco c)
   _ (up == 0 ? 0
        (pin up 'l ((hq && nm == 0 ? ([exp (two? os ? >>os 0) r] . ic 'l) (ic 'l)) + up 'l)))
   r)
  (lamsco c) (!c ? 0 (: t (peep c 'inl 0) (t == 0 ? (lamsco (c 'par)) t)))
  ; a closure whose compile captures other than its census row: ev disagrees with itself
  (ev-odd n im cm) (scare 'ev-inconsistent [n 'compile-captures im 'census-row cm])
  ; every enclosing letrec's lambda siblings, the nearest first: an outer sibling is called as a
  ; near one is, off its cell and the imports the caller carries
  (lamsup c) (!c ? () (: l (peep c 'lam ()) r (lamsup (c 'par)) (two? l ? (l + r) r)))
  (farq k x) (? !k 0 (elem x (k 'lets)) 1 (farq (k 'par) x))

  (ale c a b rows) (?                          ; rows: feel's census, (name . imports) per lambda sibling
   (atom? b) (ana c a)
   (:- (wire <cb <>cb >>cb (closures <cb))
    q (sco c (c 'arg) (c 'imp))
    ; collect: (name . def) pairs in source order -> (prs body . even). even = a body-less let,
    ; whose last value is the result and whose names defglob
    (collect prs n d rest) (: nd (dsug n d)
     (? (atom? rest)       (rev (nd . prs) . <nd . 1)   ; body-less: the last name is the body
        (atom? >rest)      (rev (nd . prs) . <rest . 0)   ; a trailing body form
                           (collect (nd . prs) <rest <>rest >>rest)))
    cb (collect 0 a <b >b)
    _ (pin q 'lets (map cap <cb))                ; every name in scope before any row compiles
    _ (>>cb && !(c 'par) ? (pin q 'glob 1) 0)    ; a global let's
    ; closures: a cell per lambda sibling, (0 . imports) off its census row, so no closure is
    ; built to learn its captures
    (closures prs) (foldl (a \ pr \ (lambp >pr ? ((<pr . mkc (0 . >(assoc <pr rows))) . a) a)) () prs)

   (wire prs body even lams) (:
    ; weave: emit the binding defs left-to-right; a top-level body-less let's name is defglob'd
    (weave nds) (atom? nds ? id
     (: nd <nds n <nd d0 >nd l (lambp d0)
        d (?- d0 l (: cls (assoc n lams) im >(assoc n rows)
                             x (ala q im >d0 n 1)
                             ; the import row is frozen: every compiled ref site applied
                             ; its census row, so a compile that captures otherwise would misapply them
                           (>x != im ? (ev-odd n >x im),
                            cput cls x)))
        f (ana c d)
        g (?- id (even && !(c 'par) && !(mint? n)) (em2 lvm_defglob n))  ; a `_` row (opfix's fresh nom) never reaches the book
        h (sput c n,
           weave >nds)
        (f * g * h)))
    s (pin q 'lam lams,
       c 'sn)
    ; the values run in c, which sees a local let's names: a read takes its slot. a global let's
    ; value reads a later name as the global
    ol (c 'lets)
    g (even && !(c 'par) || pin c 'lets (map cap prs + ol),
       sput c 0,
       weave prs)
    ; closures final -> backpatch each recorded recursive-fn ref
    f (each (q 'sites) (s \ poke 0 <(cof <s) (peep >s 0 0)),
       pin q 'sites 0,
       pin c 'sn s,
       pin c 'lets ol,
       ; body-lambda analyzed after inits (it takes the bindings as args; never makes sites)
       ana c ('\ . revcat (map cap prs) [body]))
    h (kap #prs)
    (pin c 'sn s,
     f * g * h))))
  ; the glaze's doors, which egg moves to guts: it lowers once and runs canon's passes between them
  _ (pins book 'ev-lower (x \ lower (opfix x)) 'ev-run (x \ evk x 1)))
