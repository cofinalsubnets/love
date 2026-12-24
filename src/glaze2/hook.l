; hook: LOVE_GLAZE=2's compile, in natnow's place: each closure natjit sees, the core cana
; printed its surface from through vlo, frame and tail A, installed with ev's entry
; as its twin; its inner lambdas likewise, each over a twin of its own. a letrec hole (no capset
; yet), a spill or a global let's own row read before it runs declines to the entry. g2st counts; a
; compile's own closures come back through natjit, and busy turns them away
; G2MAX=n compiles only the first n closures, to bisect; G2SHOW=n prints the nth's surface and core;
; G2WHY says each decline before lay, with its surface; G2NOMEMO lays with no assembler memo
(module 'glaze2
(: cg (cite 'guts)  cgp (cg 'pick)  cgk (cg 'peek)  dir2 (\ a b a)  gv (cg 'gv)  stack (cg 'stack)  cbname (cg 'cbname)  cbm (cg 'cbm)  cbkind (cg 'cbkind)  cbout (cg 'cbout)  miss (mint 0)  cofm (mint 0)
   ; past cap vlo forms (G2CAP) a lambda declines
   g2cap (getenv "G2CAP" @ v (string? v && 0 < #v ? (read v) 1000))   ; not cap: the accessor, which @ patterns call by name
   g2st {'lam 0 'fs 0 'nat 0 'nb 0 'nocore 0 'hole 0 'ihole 0 'inner 0 'sib 0 'gfwd 0 'gin 0 'big 0 'bad 0 'spill 0 'scare 0 'busy 0 'shadow 0 'back 0 'loop 0 'self 0 'cof 0 'cofn 0 'trm 0}
   (bump k n) (pin g2st k (g2st k + n))
   ; the frame's primitives: a closure is its entry applied to its captures in turn. a truth is
   ; nil? of nil?, by values, so one laid calls the builtins and never the primitive it is
   prims (: N nil?  E (=)  L (<)  M (<=)
           {'truth (x \ N (N x))  'clos (h \ h)  'eqt (a \ b \ N (N (E a b)))  'ltt (a \ b \ N (N (L a b)))  'lte (a \ b \ N (N (M a b)))
          'late (n \ gv n miss @ v (v == miss ? (scare 'missing n) v))
          'def (n \ x \ (pin <(stack ()) n x, x))})
   ; the allocator's forms as the blob wants them: a ret is the jump out, a la of a label a lar
   (swap T fs) (map (f \ f @ ['ret] ['jmpr T] ['la d L] ['lar d L] _ f) fs)
   ; a global is what ev folded it to (gz, its scope's row), whatever the book holds by the
   ; compile; one ev left unfolded it reads by name when the closure runs, and so does this
   (gzof rt) (: row (peep rt 'row {}) (n \ peep row n miss))
   (fold r gz) (: t {'k (r 'k) 'ok 1}
     fs (map (f \ f @ ['vlate d n] (gz n @ v (? (v == miss) f  (charm? v) ['vimm d v]
                                                    (: i #(t 'k) (pin t 'k (t 'k + [v]), ['vconst d i])))) _ f) (r 'fs))
     (t 'ok ? (pins r 'fs fs 'k (t 'k)) ()))
   ; an inner lambda's entry takes its captures, then its params; its twin is ev's of the same,
   ; printed back with the captures as leading params, and it stands for the entry where lay declines
   (inner y gz) (bump 'inner 1, y @ ['lam ps cs b] (lay y (ev (cpr ['lam (cs + ps) () b])) gz))
   ; a global let's rows ev reads off its frame, which core spells glob: a let of glob rows
   ; inside the lambda, or an inner lambda capturing one, is read by name here and declines
   (inglob y) (? (atom? y) 0
     (y @ ['let rows _ _] (any (r \ cbkind <r == 'glob) rows || any inglob y)
          ['lam _ cs b] (any (c \ cbkind c == 'glob) cs || inglob b)
          _ (any inglob y)))
   ; a run's assembler memo on the target's backend, pinned at its first lay: a bake keeps none
   (memo-on tgt) (: be (peep (cite 'holo 'backends) tgt 0)
                    (? (!(tablet? be) || peep be 'lowstate 0 || tablet? (peep be 'memo 0) || gv 'cmdline 0 == 0 || getenv "G2NOMEMO") 0 (pin be 'memo {'m {} 'n 0})))
   (lay y e gz) (: tgt love-arch  G (cite 'glaze)  row ((G 'targets) tgt)  r (fold (vlo y) gz)
     (? (r != () && #(r 'fs) > g2cap) (bump 'big 1, e)
        (inglob (y 3)) (bump 'gin 1, e)
        (r == ()) (bump 'gfwd 1, e)
        (any (f \ <f == 'vcapset) (r 'fs)) (bump 'hole 1, e)
        (: o {'mk (_ \ mint 0) 'row row 'w (row 'word) 'ro (reach-offset 0) 'eo (end-offset 0) 'miss 0
              ; a constant that may be this closure at a call: itself, or a native made before it
              'own (i \ (: v (r 'k i) (v == e || nat? v)))
              'dir (i \ n \ (: v (r 'k i) (? (charm? v || v == ()) 0 (n = 1) 1 (cgp 0 v == cgp 0 dir2 && cgk 1 v = n))))}
           fr (frame r o)  al (tailB row (fr 'fs))
           (? (al == 'bad) (bump 'bad 1, e) (al == 'back) (bump 'back 1, e) (al == 'spill) (bump 'spill 1, e)
              (: _ (memo-on tgt)
                 by ((G 'asms) tgt (swap (row 'tmp) al))
                 ex (map (p \ p @ ['k i] (r 'k i) ['q v] v ['prim n] (prims n) ['inner i] (inner (r 'l i) gz) _ (scare 'glaze2-pool p)) (fr 'pool))
                 pk (g2pool ex)
                 _ (each (zip ^#ex ex) (z \ (cof? >z ? (poke <z (cofp pk <z (>z 1)) pk) 0)))
                 (bump 'nat 1, bump 'loop (fr 'self ? 1 0), bump 'trm (fr 'trm ? 1 0), bump 'fs #(r 'fs), bump 'nb #by, (G 'nifx) by e (fr 'ar) pk))))))
   ; the core cana printed this surface from: its tail past the imports is the print's own
   (core s rt) (: cs (peep rt 'core ())  (go t is) (? (atom? t) () (assq t cs @ () (go >t (is + [<t])) p [>p is])) (go >s ()))
   ; the frame takes its captures first, ev's entry its imports: the row is laid in ev's order,
   ; a name ev passes through for an inner closure a binder nothing reads. a glob capture vlo
   ; reads by name; one ev does not import (a letrec sibling's) declines
   ; a global let's own name ev reads off the let's frame, so imports, where core reads it by name
   ; ev's let-body lambda comes with 'fv for its captures: the binders its body reads free, in
   ; first-read order, a glob row too: alias makes one ev imports a param
   (fv y) (? (atom? y) () (y @ ['const _] () ['quote _] () ['local b] [b]
     ['lam _ cs _] cs
     ['let rows b _] (: bd (map cap rows) (filter (v \ !(any (== v) bd)) (catmap fv (map (r \ r 1) rows) + catmap fv (map cbout (filter (v \ cbkind v == 'cell) bd)) + fv b)))
     _ (catmap fv y)))
   (uniq l) (foldl (a \ x \ (any (== x) a ? a (a + [x]))) () l)
   (fvlam y) (y @ ['lam ps 'fv b] (: f (uniq (filter (v \ !(any (== v) ps)) (fv b)))
                                    (any (v \ cbkind v == 'glob) ps || #(uniq (map sp f)) != #f ? () ['lam ps f b]))
                  _ y)
   ; a binder as ev spells it: its imports and lams by these names
   (sp b) (cbkind b == 'glob ? (cbname b) (peep b 's (cbm b)))
   ; an import nothing here reads, only passed on to an inner lambda or a sibling, gets its binder
   ; before inners, so each pass finds the one rerow lays
   (imps y is) (y @ ['lam ps cs b] (: have (map sp (ps + cs))
                                       ['lam ps (cs + map (n \ {'m (mint 0) 'n n 's n 'k 'par}) (filter (n \ !(any (== n) have)) is)) b])
                  _ y)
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
     (args env ns) (map (n \ (: b (find (c \ sp c == n) env) (b == miss ? (wmiss 'arg n) ['local (box b)]))) ns)
     (wmiss k n) (getenv "G2WHY" ? (say err ("why-inner " + show k + " " + show n + "\n"), miss) miss)
     (mk env h ns) (ns == () ? h ['apx 'part h (args env ns)])
     (built env p) (: c >p (c == miss ? miss (mk env (cofer c) >(peep c 0 [0]))))
     ; a row's cell by its lambda: core's key, the marked tail ev stashed it under, the cell there
     (cellof l) (: k (find (p \ >p == l) cks) q (k == miss ? miss (find (x \ >>x == <k) srcs))
                  (q == miss ? miss (find (c \ <c == <q) cls)))
     (go env fm y) (? (atom? y) y (y @
       ['const _] y  ['quote _] y  ['fold _ _] y  ['global _ _] y  ['late _] y
       ; a sibling not laid yet is built where it is called; read as a value it would be another
       ; closure than its row's, so the lambda declines
       ['apx n ['local b] as] (gfind (p \ <p == b) fm @ () (map (z \ go env fm z) y) p ['apx n (built env p) (map (z \ go env fm z) as)])
       ['local b] (gfind (p \ <p == b) fm @ () y p miss)
       ['lam _ _ _] (: k (gfind (p \ >p == y) cks) r (k == () ? () (gfind (x \ two? x && x 1 == <k) inl))
                      (r == () ? y (mk env ['const <(r 2)] >(r 2))))
       ['let rows b bl] (: bs (map cap rows) env2 (bs + env)
                          fs (filter (r \ cbkind <r == 'fn && two? (r 1) && (r 1 0) == 'lam) rows)
                          fm2 (map (r \ (: c (cellof (r 1)) (<r . (c == miss ? (wmiss 'cell (sp <r)) >c)))) fs + fm)
                          ; a function row holds its lambda from the start, as ev's: a row reads a sibling
                          ; laid above it, and the body every one, as its own closure. one still to come
                          ; is built where it is called, and declines read as a value
                          (row a r) (: fr (filter (p \ !(any (== <p) (a 1))) fm2)
                                      [(<a + [[<r (any (== r) fs ? (built env2 (gfind (p \ <p == <r) fr)) (go env2 fr (r 1)))]]) (<r . a 1)])
                          ['let <(foldl row [() ()] rows) (go env2 fm b) bl])
       _ (map (z \ go env fm z) y)))
     (y @ ['lam ps cs b] (: z ['lam ps cs (go (ps + cs) () b)] (has z ? () z))))
   (has x) (? (x == miss) 1 (two? x) (has <x || has >x) 0)
   ; a global let's function row ev reads off its cell, as a sibling's: its name may hold another
   ; module's, so the name stands only when it holds the row's own. a row ev neither folded nor
   ; built a cell for it reads by name; one whose cell captures takes the caller's imports, else declines (miss)
   (cellrows y lams gz bs) (? (atom? y) y
     (y @ ['local b] (: n (cbname b) cl (filter (p \ two? p && <p == n) lams)  v (gz n)
                       (? (cbkind b != 'glob) y
                          (#cl = 1 && >(peep ><cl 0 [0]) == ())
                            (v != miss && v == cofe ><cl ? y (cofer ><cl))
                          (v == miss && cl == ()) y
                          ; a sibling row ev calls off its cell with the imports the caller carries
                          (#cl = 1 && v == miss) (: as (map (m \ gfind (c \ cbname c == m) bs @ () (gz m @ k (k == miss ? miss ['const k])) c ['local c]) >(peep ><cl 0 [0]))
                                                   (any (== miss) as ? (getenv "G2WHY" ? (say err ("why-imp " + show n + " " + show >(peep ><cl 0 [0]) + " in " + show (map cbname bs) + "\n"), miss) miss) ['apx 'part (cofer ><cl) as]))
                          (getenv "G2WHY" ? (say err ("why-row " + show n + " cells " + show #cl + "\n"), miss) miss)))
          ['lam ps cs z] ['lam ps cs (cellrows z lams gz (ps + cs))]
          ['const _] y  ['quote _] y
          _ (map (z \ cellrows z lams gz bs) y)))
   (sub m y) (? (tablet? y) (gfind (p \ <p == y) m @ () y p (p 1))
                (atom? y) y
                (<y == 'const || <y == 'quote) y
                (map (sub m) y))
   ; a sibling function ev reads off its cell, applied to its own imports from this frame: a let
   ; row binds it so. a name two enclosing lets bind, or an import of the sibling's this frame lacks, declines.
   ; the lambda's own name with no imports is the closure as entered: me, ev's core of it, is its binder's f
   (rerow y is lams me) (y @ ['lam ps cs b]
     (: (bnd n) (gfind (c \ sp c == n) cs @ () {'m (mint 0) 'n n 's n 'k 'par} c c)
        (sib c) (: n (sp c) cl (filter (p \ two? p && <p == n) lams)
          (? (cbkind c != 'fn || #cl != 1) ()
             (: ns >(peep ><cl 0 [0]) f (cofer ><cl)
                (? (ns == () && peep c 'f 0 == me) (bump 'self 1, [[c ['self]]])
                   (all id (map (m \ any (== m) is) ns)) [[c (ns == () ? f ['apx 'part f (map (m \ ['local (box (gfind (b \ sp b == m) bs))]) ns)])]]
                   ()))))
        bs (map bnd is)
        ms (filter (c \ cbkind c != 'glob && !(any (== (sp c)) is)) cs)
        rs (map sib ms)
        (any (== ()) rs ? () ['lam ps bs (ms == () ? b ['let (map (r \ <r) rs) b 0])])))
   (cofe x) <(peep x 0 0)
   ; a sibling's entry, a constant once its cell is filled, as ev's own sites are patched; else read at each call
   (cofer c) (cofe c @ 0 ['apx 1 ['const cofe] [['const c]]] f ['const f])   ; cofe takes one: the read, then the call
   ; at a call's head the read is a pool word, cofp's until the cell is filled, then the entry itself
   (cofh y) (? (atom? y) y (y @ ['const _] y  ['quote _] y
                                 ['apx n ['apx 1 ['const k] [['const c]]] as] (k == cofe ? (bump 'cof 1, ['apx n ['const [cofm c]] (cofh as)]) (map cofh y))
                                 _ (map cofh y)))
   (cof? v) (two? v && <v == cofm)
   (cofp k i c) (a \ (: f (cofe c) _ (f == 0 ? 0 (bump 'cofn 1, poke i f k)) (f a)))
   ; a cell's import is its box: the binder read plain, by the box's mint
   (box b) (cbkind b == 'cell ? {'m (cbm b) 'n (cbname b) 'k 'par} b)
   (gfind p l) (? (atom? l) () (p <l) <l (gfind p >l))
   ; a decline counted, and under G2WHY said with the surface it turned away
   (why k s) (bump k 1, getenv "G2WHY" ? (say err ("why " + show k + " " + snip (show s) 0 200 + "\n")) 0)
   (g2hook e s rt lams inl) (? (g2st 'busy || (getenv "G2MAX" @ v (string? v && read v <= g2st 'lam))) e
     (: _ (pin g2st 'busy 1)  _ (bump 'lam 1)  _ (getenv "G2SHOW" @ v (string? v && read v = g2st 'lam ? (say err ("show: " + show s + "\n")) 0))
        n (trap (_ \ (core s rt @ () (why 'nocore s, e) [y1 is] (fvlam y1 @ () (why 'gin s, e) y3 (inners (imps y3 is) rt inl @ () (why 'ihole s, e) y2 (: gz (gzof rt) y0 (cellrows (alias y2 is) lams gz ()) (has y0 ? (why 'shadow s, e) (rerow y0 is lams y1 @ () (why 'sib s, e) y (getenv "G2SHOW" @ v (string? v && read v = g2st 'lam ? (say err ("core: " + show ((cite 'glaze2 'cpr) y) + "\n")) 0), lay (cofh y) e gz))))))))
             0 (a \ b \ (bump 'scare 1, say err ("glaze2: " + show (g2st 'lam) + " " + snip (show [a b s]) 0 300 + "\n"), e)))
        (pin g2st 'busy 0, n)))))
