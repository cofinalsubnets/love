; hook: LOVE_GLAZE=2's compile, in natnow's place: each closure natjit sees, the core cana
; printed its surface from through vlo, frame and tail A, installed with ev's entry
; as its twin; its inner lambdas likewise, each over a twin of its own. a letrec hole (no capset
; yet), a spill or a global let's own row read before it runs declines to the entry. g2st counts; a
; compile's own closures come back through natjit, and busy turns them away
; G2MAX=n compiles only the first n closures, to bisect; G2SHOW=n prints the nth's surface and core
(module 'glaze2
(: cg (cite 'guts)  gv (cg 'gv)  stack (cg 'stack)  cbname (cg 'cbname)  cbm (cg 'cbm)  cbkind (cg 'cbkind)  cbout (cg 'cbout)  miss (mint 0)
   ; tail A's cost grows faster than a lambda's size: past cap vlo forms (G2CAP) it declines
   g2cap (getenv "G2CAP" @ v (string? v && 0 < #v ? (read v) 1000))   ; not cap: the accessor, which @ patterns call by name
   g2st {'lam 0 'fs 0 'nat 0 'nb 0 'nocore 0 'hole 0 'ihole 0 'inner 0 'sib 0 'gfwd 0 'gin 0 'big 0 'bad 0 'spill 0 'scare 0 'busy 0 'shadow 0}
   (bump k n) (pin g2st k (g2st k + n))
   ; the frame's primitives: a closure is its entry applied to its captures in turn
   prims {'truth (x \ ?x)  'clos (h \ h)
          'late (n \ gv n miss @ v (v == miss ? (scare 'missing n) v))
          'def (n \ x \ (pin <(stack ()) n x, x))}
   ; the allocator's forms as the blob wants them: a ret is the jump out, a la of a label a lar
   (swap T fs) (map (f \ f @ ['ret] ['jmpr T] ['la d L] ['lar d L] _ f) fs)
   ; a global bound at the compile is read as its value, as ev folds it; one not yet bound is
   ; read by name when the closure runs, but a global let's own row not yet run ev reads off the
   ; let's frame, so that declines: ()
   (fold r rows) (: t {'k (r 'k) 'ok 1}
     fs (map (f \ f @ ['vlate d n] (gv n miss @ v (v == miss ? (any (== n) rows ? (pin t 'ok 0, f) f)
                                                    (: i #(t 'k) (pin t 'k (t 'k + [v]), ['vconst d i])))) _ f) (r 'fs))
     (t 'ok ? (pins r 'fs fs 'k (t 'k)) ()))
   ; the names of a global let's rows the core reads
   (rowreads y) (? (atom? y) () (y @ ['local b] (tablet? b && cbkind b == 'glob ? [(cbname b)] ()) _ (catmap rowreads y)))
   ; an inner lambda's entry takes its captures, then its params; its twin is ev's of the same,
   ; printed back with the captures as leading params, and it stands for the entry where lay declines
   (inner y) (bump 'inner 1, y @ ['lam ps cs b] (lay y (ev (cpr ['lam (cs + ps) () b]))))
   ; a global let's rows ev reads off its frame, which core spells glob: a let of glob rows
   ; inside the lambda, or an inner lambda capturing one, is read by name here and declines
   (inglob y) (? (atom? y) 0
     (y @ ['let rows _ _] (any (r \ cbkind <r == 'glob) rows || any inglob y)
          ['lam _ cs b] (any (c \ cbkind c == 'glob) cs || inglob b)
          _ (any inglob y)))
   (lay y e) (: tgt love-arch  G (cite 'glaze)  row ((G 'targets) tgt)  g (tctx tgt)  r (fold (vlo y) (rowreads y))
     (? (r != () && #(r 'fs) > g2cap) (bump 'big 1, e)
        (inglob (y 3)) (bump 'gin 1, e)
        (r == ()) (bump 'gfwd 1, e)
        (any (f \ <f == 'vcapset) (r 'fs)) (bump 'hole 1, e)
        (: o {'mk (_ \ (cite 'moon 'lomk) g) 'row row 'w (row 'word) 'ro (reach-offset 0) 'miss 0}
           fr (frame r o)  al (tailA g () (fr 'fs))
           (? (al == 'bad) (bump 'bad 1, e) (al == 'spill) (bump 'spill 1, e)
              (: by ((G 'asmt) tgt (swap (row 'tmp) al))
                 ex (map (p \ p @ ['k i] (r 'k i) ['q v] v ['prim n] (prims n) ['inner i] (inner (r 'l i)) _ (scare 'glaze2-pool p)) (fr 'pool))
                 (bump 'nat 1, bump 'fs #(r 'fs), bump 'nb #by, (G 'nifx) (cask by) e (fr 'ar) ex))))))
   ; the core cana printed this surface from: its tail past the imports is the print's own
   (core s rt) (: cs (peep rt 'core ())  (go t is) (? (atom? t) () (assq t cs @ () (go >t (is + [<t])) p [>p is])) (go >s ()))
   ; the frame takes its captures first, ev's entry its imports: the row is laid in ev's order,
   ; a name ev passes through for an inner closure a binder nothing reads. a glob capture vlo
   ; reads by name; one ev does not import (a letrec sibling's) declines
   ; a global let's own name ev reads off the let's frame, so imports, where core reads it by name
   ; ev's let-body lambda comes with 'fv for its captures: the binders its body reads free, in
   ; first-read order. a glob row declines, as inglob does
   (fv y) (? (atom? y) () (y @ ['const _] () ['quote _] () ['local b] (cbkind b == 'glob ? () [b])
     ['lam _ cs _] (filter (c \ cbkind c != 'glob) cs)
     ['let rows b _] (: bd (map cap rows) (filter (v \ !(any (== v) bd)) (catmap fv (map (r \ r 1) rows) + catmap fv (map cbout (filter (v \ cbkind v == 'cell) bd)) + fv b)))
     _ (catmap fv y)))
   (uniq l) (foldl (a \ x \ (any (== x) a ? a (a + [x]))) () l)
   (fvlam y) (y @ ['lam ps 'fv b] (: f (uniq (filter (v \ !(any (== v) ps)) (fv b)))
                                    (any (v \ cbkind v == 'glob) ps || #(uniq (map sp f)) != #f ? () ['lam ps f b]))
                  _ y)
   ; a binder as ev spells it: its imports and lams by these names
   (sp b) (cbkind b == 'glob ? (cbname b) (peep b 's (cbm b)))
   ; a global let's row ev imports is a slot of the let's frame, where core spells a global: an
   ; alias read plain stands for it throughout, so the native takes it as ev's entry does
   (alias y is) (: m (map (c \ [c {'m (cbm c) 'n (cbname c) 's (cbname c) 'k 'par}])
                          (filter (c \ cbkind c == 'glob && any (== (cbname c)) is) (y 2)))
     (m == () ? y (sub m y)))
   ; an inner lambda is ev's own entry, built and recorded (inl) before this compile, applied to its
   ; import names; a let's function row is read off its cell (rt 'cells) at each use and at its
   ; row, as ev reads it, so nothing is captured before it is built. a name resolves by spelling in scope, a cell's
   ; to its box. answers () where a lambda or a name is not found
   (inners y rt inl) (: cks (peep rt 'core ())  cls (peep rt 'cells ())  srcs (peep rt 'src ())
     (find p l) (gfind p l @ () miss x x)   ; a miss marks the answer, no flag: a literal flag bakes shared
     (args env ns) (map (n \ (: b (find (c \ sp c == n) env) (b == miss ? miss ['local (box b)]))) ns)
     (mk env h ns) (ns == () ? h ['apx 0 h (args env ns)])
     ; a row's cell by its lambda: core's key, the marked tail ev stashed it under, the cell there
     (cellof l) (: k (find (p \ >p == l) cks) q (k == miss ? miss (find (x \ >>x == <k) srcs))
                  (q == miss ? miss (find (c \ <c == <q) cls)))
     (go env fm y) (? (atom? y) y (y @
       ['const _] y  ['quote _] y  ['fold _ _] y  ['global _ _] y  ['late _] y
       ['local b] (gfind (p \ <p == b) fm @ () y p (: c >p (c == miss ? miss (mk env ['apx 0 ['const cofe] [['const c]]] >(peep c 0 [0])))))
       ['lam _ _ _] (: k (gfind (p \ >p == y) cks) r (k == () ? () (gfind (x \ two? x && x 1 == <k) inl))
                      (r == () ? y (mk env ['const <(r 2)] >(r 2))))
       ['let rows b bl] (: bs (map cap rows) env2 (bs + env)
                          fs (filter (r \ cbkind <r == 'fn && two? (r 1) && (r 1 0) == 'lam) rows)
                          fm2 (map (r \ (: c (cellof (r 1)) (<r . (c == miss ? miss >c)))) fs + fm)
                          ['let (map (r \ [<r (go env2 fm2 (any (== r) fs ? ['local <r] (r 1)))]) rows) (go env2 fm2 b) bl])
       _ (map (z \ go env fm z) y)))
     (y @ ['lam ps cs b] (: z ['lam ps cs (go (ps + cs) () b)] (has z ? () z))))
   (has x) (? (x == miss) 1 (two? x) (has <x || has >x) 0)
   ; a global let's function row ev reads off its cell, as a sibling's: its name may hold another
   ; module's, so the name stands only when it holds the row's own; a row with no plain cell to
   ; check declines (miss)
   (cellrows y lams) (? (atom? y) y
     (y @ ['local b] (: n (cbname b) cl (filter (p \ two? p && <p == n) lams)  v (gv n miss)
                       (? (cbkind b != 'glob) y
                          (#cl = 1 && >(peep ><cl 0 [0]) == ())
                            (v != miss && v == cofe ><cl ? y ['apx 0 ['const cofe] [['const ><cl]]])
                          (v == miss) y
                          miss))
          ['const _] y  ['quote _] y
          _ (map (z \ cellrows z lams) y)))
   (sub m y) (? (tablet? y) (gfind (p \ <p == y) m @ () y p (p 1))
                (atom? y) y
                (<y == 'const || <y == 'quote) y
                (map (sub m) y))
   ; a sibling function ev reads off its cell, applied to its own imports from this frame: a let
   ; row binds it so. a name two enclosing lets bind, or an import of the sibling's this frame lacks, declines
   (rerow y is lams) (y @ ['lam ps cs b]
     (: (bnd n) (gfind (c \ sp c == n) cs @ () {'m (mint 0) 'n n 's n 'k 'par} c c)
        (sib c) (: n (sp c) cl (filter (p \ two? p && <p == n) lams)
          (? (cbkind c != 'fn || #cl != 1) ()
             (: ns >(peep ><cl 0 [0]) f ['apx 0 ['const cofe] [['const ><cl]]]
                (all id (map (m \ any (== m) is) ns) ? [[c (ns == () ? f ['apx 0 f (map (m \ ['local (box (gfind (b \ sp b == m) bs))]) ns)])]] ()))))
        bs (map bnd is)
        ms (filter (c \ cbkind c != 'glob && !(any (== (sp c)) is)) cs)
        rs (map sib ms)
        (any (== ()) rs ? () ['lam ps bs (ms == () ? b ['let (map (r \ <r) rs) b 0])])))
   (cofe x) <(peep x 0 0)
   ; a cell's import is its box: the binder read plain, by the box's mint
   (box b) (cbkind b == 'cell ? {'m (cbm b) 'n (cbname b) 'k 'par} b)
   (gfind p l) (? (atom? l) () (p <l) <l (gfind p >l))
   (g2hook e s rt lams inl) (? (g2st 'busy || (getenv "G2MAX" @ v (string? v && read v <= g2st 'lam))) e
     (: _ (pin g2st 'busy 1)  _ (bump 'lam 1)  _ (getenv "G2SHOW" @ v (string? v && read v = g2st 'lam ? (say err ("show: " + show s + "\n")) 0))
        n (trap (_ \ (core s rt @ () (bump 'nocore 1, e) [y1 is] (fvlam y1 @ () (bump 'gin 1, e) y3 (inners y3 rt inl @ () (bump 'ihole 1, e) y2 (: y0 (cellrows (alias y2 is) lams) (has y0 ? (bump 'shadow 1, e) (rerow y0 is lams @ () (bump 'sib 1, e) y (getenv "G2SHOW" @ v (string? v && read v = g2st 'lam ? (say err ("core: " + show ((cite 'glaze2 'cpr) y) + "\n")) 0), lay y e))))))))
             0 (a \ b \ (bump 'scare 1, say err ("glaze2: " + show (g2st 'lam) + " " + snip (show [a b s]) 0 300 + "\n"), e)))
        (pin g2st 'busy 0, n)))))
