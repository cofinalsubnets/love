; spec2uu: test/spec.l's closed asserts as uu laws, the generated half beside
; test/proof/uu/spec.l's. each (test ..) operand is opfix-factored and translated to a term
; over test/proof/uu/zbin.l's models, which cover every exact, computable domain in the corpus:
;   * bz / list bz / assoc lists for value equalities: integer algebra, lists, strings, arrays,
;     hashes, list functions with their function arguments as lambdas; predicates as 1|0
;   * the unit lane: () is the unit of + alone, absorbed by every other numeric op (bzo)
;   * text as spelling: strings are byte lists under + and *; a symbol never = a string
;   * a kind lattice for the type predicates and the band order symbol<string<number<chain<map
;   * gaussian twins over bz as (re,im): order and sign lex, truth and $ read the real part
;   * lambdas as de Bruijn terms: function = is alpha + structural, never eta/beta
;   * == on literals: interned noms and charms by value, fresh allocations never, () is not 0
; each law is (idpath true), computed by uu's kernel on binary integers: (3 3 3) = 3^27.
; floats, transcendental complex and quantified laws are left to spec.l; untranslatable
; asserts are counted as UNMODELED, never silently dropped. each numeral of a translated
; assert is moved by one in turn and love answers the mutant afresh: a translation that ignores
; part of its assert keeps the old answer, so the kernel refuses its mutant's law.
;   out/love src/tools/spec2uu.l > out/uu/uuspecgen.l   (test.mk's rule; uu reads it after zbin.l)

(borrow 'posix)
(: join (foldl (+) "")                           ; join a list of strings
   ; the interning tables lead the chain: bound beside their readers, a capturing closure
   ; resolves them as a global import (";; missing vtab")
   vtab {} vc {}      ; lambda params in flight: nom -> its var; vc the freshness counter
   ltab {} lc {}      ; free noms/operator heads -> lo index; lc the counter


   ; a translation is a term: a string names a constant, ['num text] a numeral, a list headed by
   ; a string applies it, and app cons pr zl zlp fun ap are forms pu lays. every leaf spells, so a
   ; term is true and 0 marks no translation
   (N x) ['num (show x)]

   ; the same term as uu, over test/proof/uu/zbin.l: a numeral is its bits, a list says its
   ; element type, and each constant is zbin's model of it
   (bp n) (n = 1 ? 'bpH [(n % 2 = 0 ? 'bpO 'bpI) (bp (n // 2))])
   (bzl n) (? (n = 0) 'bz0 (n > 0) ['bzp (bp n)] ['bzn (bp (0 - n))])
   un (foldl (\ t p (pin t <p >p)) {} [
     ("Z.eqb" . 'bzeqb) ("Z.leb" . 'bzleb) ("Z.ltb" . 'bzltb) ("Z.add" . 'bzadd) ("Z.sub" . 'bzsub)
     ("Z.mul" . 'bzmul) ("Z.quot" . 'bzquot) ("Z.rem" . 'bzrem) ("Z.div" . 'bzquot) ("Z.gcd" . 'bzgcd)
     ("Z.land" . 'bzland) ("Z.lor" . 'bzlor) ("Z.lxor" . 'bzlxor) ("shlz" . 'bzshl) ("shrz" . 'bzshr)
     ("Z.b2z" . 'bzb2z) ("Z.to_nat" . 'bztonat) ("Z.of_nat" . 'bzofnat) ("Z.abs_nat" . 'bzabsnat)
     ("Z.abs" . 'bzabs) ("negb" . 'negb) ("true" . 'true) ("false" . 'false) ("Nat.iter" . 'bzit)
     ("appZ" . 'zgappZ) ("asum" . 'zgasum) ("aprod" . 'zgaprod) ("amax" . 'zgamax) ("amin" . 'zgamin)
     ("vscale" . 'zgvscale) ("srep" . 'zglsrep) ("iotaZ" . 'zgiotaZ) ("satZ" . 'zgsatZ) ("leqb" . 'zgleqb)
     ("vaddt" . 'zgvaddt) ("sidx" . 'zgsidx) ("snip" . 'zgsnip) ("spin" . 'zgspin) ("vmeq" . 'zgvmeq) ("vquot" . 'zgvquot) ("vzip" . 'zgvzip) ("showz" . 'zgshowz) ("showl" . 'zgshowl) ("showt" . 'zgshowt) ("sbyte" . 'zgsbyte) ("vmapl" . 'zgvmapl) ("vmapr" . 'zgvmapr) ("hget" . 'zghget) ("uop" . 'zguop) ("uabs" . 'zguabs)
     ("umul" . 'zgumul) ("ulmul" . 'zgulmul) ("ueq" . 'zgueq) ("unet" . 'zgunet) ("ulop" . 'zgulop)
     ("uleq" . 'zguleq) ("insortby" . 'zginsortby) ("insort" . 'zginsort) ("lexltb" . 'zglexltb)
     ("gadd" . 'zggadd) ("gsub" . 'zggsub) ("gmul" . 'zggmul) ("gconj" . 'zggconj) ("geqb" . 'zggeqb)
     ("gltb" . 'zggltb) ("gpos" . 'zggpos) ("gsat" . 'zggsat) ("lteqb" . 'zglteqb)
     ("LO" . 'zgLO) ("LN" . 'zgLN) ("LAp" . 'zgLAp) ("LLam" . 'zgLLam)
     ("Vz" . 'zgVz) ("Vflo" . 'zgVflo) ("Vcx" . 'zgVcx) ("Vstr" . 'zgVstr) ("Vsym" . 'zgVsym)
     ("Vpair" . 'zgVpair) ("Vmap" . 'zgVmap) ("Varr" . 'zgVarr) ("Vunit" . 'zgVunit) ("Vbot" . 'zgVbot)
     ("fixp" . 'zgfixp) ("whole" . 'zgfixp) ("flop" . 'zgflop) ("comp" . 'zgcomp) ("strp" . 'zgstrp)
     ("nomp" . 'zgnomp) ("namep" . 'zgnomp) ("chainp" . 'zgchainp) ("tabp" . 'zgtabp) ("lamp" . 'zgtabp)
     ("setp" . 'zgsetp) ("nump" . 'zgnump) ("atomp" . 'zgatomp) ("vband" . 'zgvband)
     ("Some" . 'bzsome) ("None" . 'bznone) ("SomeL" . 'bzlsome) ("NoneL" . 'bzlnone)
     ("length" . '(llen bz)) ("nth" . 'zglnth) ("hd" . 'zglhd) ("last" . 'zgllast)
     ("firstn" . '(zgltake bz)) ("skipn" . '(zglskip bz)) ("map" . '(lmap bz bz))
     ("filter" . '(lfilter bz)) ("rev" . '(lreverse bz)) ("removelast" . 'zglrmlast)
     ("existsb" . '(lany bz)) ("forallb" . '(lall bz)) ("fold_right" . 'zglfoldr) ("[]" . '(lnil bz))
     ("(fun a b : Z => Z.leb b a)" . '(lam a b (bzleb b a)))])
   (lz l T) (foldr (\ x r ['lcons T (pu x) r]) ['lnil T] l)
   (hp h as) (two? h && <h != 'lam ? (h + as) (h . as))   ; a curried head takes the args in line
   (pu t) (: h <t
            (? (string? t) (peep un t (intern t))           ; else a bound param
               (h == 'num) (bzl (read <>t))
               (h == 'zl) (lz >t 'bz)
               (h == 'zlp) (lz >t 'bzz)
               (h == 'pr) ['bzpair (pu <>t) (pu <>>t)]
               (h == 'app) ['lcat 'bz (pu <>t) (pu <>>t)]
               (h == 'cons) ['lcons 'bz (pu <>t) (pu <>>t)]
               (h == 'fun) ['lam (intern <>t) (pu <>>t)]
               (h == 'ap) (<>t @ ('fun . _) ['let (intern (<>t 1)) (pu <>>t) (pu (<>t 2))] [(pu <>t) (pu <>>t)])  ; a lambda applied on the spot lets its param
               (h = "LV") ['zgLV (read (<>t 1))]          ; a de bruijn index is a nat
               (h = "fold_left") (hp '(lfoldl bz bz) (map pu [(t 1) (t 3) (t 2)]))
               (hp (pu h) (map pu >t))))

   ; exactly three elements? (structural chainp, never `!`: '(0) nets zero)
   (len3? [_ _ _]) 1
   ; opfix wraps an operator form one layer ((f) == f); unwrap a 1-element list
   (unwrap r) (two? r && atom? >r ? <r r)
   (fix1 x) (unwrap (unglue (opfix x)))          ; unglue: this file matches words, not glued values

   ; an integer binary operator symbol -> its function in a term, else 0
   (binop h) (h @ '+ "Z.add"   '- "Z.sub"  '* "Z.mul"
                  '// "Z.quot" '% "Z.rem"  'gcd "Z.gcd"
                  '& "Z.land"  '| "Z.lor"  '^ "Z.lxor"  0)
   (shiftf h) (h @ '<< "shlz" '>> "shrz" 0)  ; shifts: no width, and a negative count reverses
   ; a word-lane operand: an integer, a nested bitwise tree of them, or a numeral
   ; spine that lands back in a charm
   (wz? o) (? (whole? o) 1
              (len3? o && elem <o '(& | ^)) (wz? <>o && wz? <>>o)
              (two? o && charm? <o && allv? o) (charm? (ev o))
              0)
   bs '\                                                ; the quote symbol \ (for '(..) z-list data)
   (zel? e) (charm? e || e = ())                      ; a charm element, or the unit (reads 0)
   (zlist? l) (two? l ? (zel? <l && zlist? >l) (l = ()))  ; proper list of them (ends in (), not any atom)
   ; a quoted list that may hold noms (each nets its spelling): the measure lanes only, since
   ; extraction or elementwise = would conflate a nom with its net
   (znlist? l) (two? l ? ((zel? <l || nom? <l) && znlist? >l) (l = ()))
   (qnlist? x) (two? x && <x = bs && un2? x && znlist? <>x)
   (qlist? x) (two? x && <x = bs && un2? x && zlist? <>x)  ; '(1 2 3) (a lambda is 3+)
   (arrv? x)  (two? x && <x = 'tuple && zlist? >x)      ; @(1 2 3) = (tuple 1 2 3): a z-array
   (iotav? x) (two? x && <x = 'iota && un2? x && intv? <>x)  ; (iota n): the z-array 0..n-1
   (un2? x) (two? >x && atom? >>x)                      ; a 2-element (op arg) form

   ; -- lambdas as funs (single param, exact body), sections, escaped operators --
   (lamform? x) (two? x && <x = bs && two? >x && two? >>x)  ; (\ p .. b): 3+ elements (2 is quote)
   (lam1? x) (lamform? x && atom? >>>x && nom? <>x)           ; exactly (\ p b), p a nom
   (inlam f k) (: v ("v" + show (peep vc 0 0)) _ (pin vc 0 (1 + peep vc 0 0))
                  _ (pin vtab <>f v) r (k v) _ (pull vtab <>f 0) r)
   ; -- bindings: (: n v .. b), (@ e x b) and ((\ p .. b) a ..) as nested lets of fresh vars --
   (bind n k) (: v ("v" + show (peep vc 0 0)) _ (pin vc 0 (1 + peep vc 0 0)) o (peep vtab n 0)
                 _ (pin vtab n v) r (k v) _ (o ? (pin vtab n o) (pull vtab n 0)) r)
   (pairs l) (two? l && two? >l ? ([<l <>l] . pairs >>l) ())
   (zip2 a b) (two? a && two? b ? ([<a <b] . zip2 >a >b) ())
   ; a `:` of integer rows laid in order: a read before its row takes the outer binding, as
   ; a fresh var bound further in does, and a name bound again is its last row's
   (rowsok? rs) (all (r \ nom? (r 0)) rs)
   (letof x) (? (two? x && <x == ': && two? >x)
                 (: xs >x rs (pairs (init xs)) (#xs % 2 = 1 && rowsok? rs ? [rs (last xs) 0] 0))
                (len4? x && <x == '@ && nom? (x 2)) [[[(x 2) (x 1)]] (x 3) 1]
                (two? x && lamform? <x && two? >x)
                 (: ps (init ><x) (all nom? ps && #ps = #>x ? [(zip2 ps >x) (last <x) 1] 0))
                0)
   ; the rows' values (outer scope when the third slot says so) and the body all integers
   (rowsv? rs b o) (two? rs ? (intv? (<rs 1) && bind (<rs 0) (_ \ rowsv? >rs b o)) (intv? b))
   (outv? rs b) (all (r \ intv? (r 1)) rs && rowsv? (map (r \ [(r 0) 0]) rs) b 1)
   ; a quoted list of charms applied to a closed index inside it
   (inix? x) (two? x && qlist? <x && un2? x && concrete-int? <>x &&
              (ev <>x @ i (charm? i && 0 <= i && i < #(<x 1))))
   (letv? x) (letof x @ [rs b o] (o ? (outv? rs b) (rowsv? rs b 0)) 0)
   (rowst rs ts b) (two? rs ? (: t (ts ? <ts (tv (<rs 1)))
                                 (bind (<rs 0) (v \ ['ap ['fun v (rowst >rs (ts ? >ts 0) b)] t])))
                       (tv b))
   (lett x) (letof x @ [rs b o] (rowst rs (o ? (map (r \ tv (r 1)) rs) 0) b) 0)
   ; a function term (map/fold/compose argument, or a beta head) -> its fun, else 0
   (tfn f) (? (atom? f) 0
              (atom? >f && binop <f) (binop <f)                   ; (+) -- the escaped operator
              (un2? f && binop <f && intv? <>f)
                [(binop <f) (tv <>f)]                             ; (+ 1) -- the left section
              (lam1? f) (inlam f (v \ intv? <>>f ? ['fun v (tv <>>f)] 0))
              0)
   ; a predicate term (filter/all/any): a bool body rides bare, an integer body is true iff positive
   (tfb f) (lam1? f ? (inlam f (v \ (tp <>>f @ p
                                        (? p ['fun v p]
                                           (intv? <>>f) ['fun v ["Z.ltb" (N 0) (tv <>>f)]]
                                           0))))
              0)
   (tfn2 f) (two? f && atom? >f ? (binop <f) 0)                   ; (+) (*) as a fold's dyadic
   (cmpb f) (two? f && atom? >f ?                                 ; sortby's goes-before test
             (<f @ '< "Z.leb" '> "(fun a b : Z => Z.leb b a)" 0) 0)

   ; -- the unit lane: () (and a fresh mint) rides + and absorbs every numeric op --
   (mintv? ('mint . _)) 1
   (unit? x)  (x = () || mintv? x)
   ; a unit among the elements (never a proper list's own terminal ())
   (hasu? x)  (? (unit? x) 1 (two? x) (hasu? <x || (two? >x ? (hasu? >x) 0)) 0)
   (uzf h) (binop h || shiftf h || (h = '/ ? "Z.div" 0))  ; / only ever meets its unit
   ; scalar u-tree: + - * recurse; the narrower ops take their unit directly
   (uz? x) (? (unit? x) 1  (intv? x) 1
              (x @ [h i j] (? (elem h '(+ - *)) (uz? i && uz? j)
                              (uzf h)              ((unit? i && uz? j) || (uz? i && unit? j))
                              0)
                   0))
   (tuz x) (? (unit? x) "None"  (intv? x) ["Some" (tv x)]
              (<x = '*) ["umul" (tuz <>x) (tuz <>>x)]                   ; * : the unit annihilates
              (<x = '+) ["uop" (uzf <x) (tuz <>x) (tuz <>>x)]           ; + : it rides
              ["uabs" (uzf <x) (tuz <>x) (tuz <>>x)])                   ; the numeric lanes absorb
   ; list u-tree: a unit on either side of + answers the list side; under * it annihilates
   (ul? x) (? (lst? x) 1
              !(len3? x && (<x = '+ || <x = '*)) 0
              ((unit? <>x && ul? <>>x) || (ul? <>x && unit? <>>x)))
   (tul x) (? (unit? x) "NoneL"  (lst? x) ["SomeL" (tl x)]
              (<x = '*) ["ulmul" (tul <>x) (tul <>>x)]
              ["ulop" (tul <>x) (tul <>>x)])

   ; -- text as spelling: strings are byte lists under + (concat) and * (repeat); a symbol
   ;    stays out of this lane, and a symbol never = a string
   (qnom? x) (two? x && <x = bs && un2? x && nom? <>x)     ; 'ef
   (txt? x) (? (string? x) 1
               (atom? x) 0
               (string? <x) (all txtl? >x)                   ; a string applied to texts appends them
               (<x @ ('+ && len3? x) (txt? <>x && txt? <>>x)
                     ('* && len3? x) (txt? <>x && charm? <>>x)
                     ('string && un2? x) (txtl? <>x || intv? <>x || <>x = ())
                     ('show && un2? x) (showable? <>x)
                     (('nom || 'intern) && un2? x) (txt? <>x && #(ttl <>x) > 0)   ; "" interns to ()
                     ('snip && len4? x) (txt? <>x && intv? <>>x && intv? <>>>x)
                     ('pin && len4? x) (txt? <>x && intv? <>>x && intv? <>>>x)
                     0))
   (txtl? x) (txt? x || (qnom? x && !(<>x = ())))          ; a symbol's text is its spelling
   (tband x) (? (string? x) 1  (qnom? x) 0  (string? <x) 1
                (<x @ '+ (tband <>x = 0 ? (tband <>>x) 1)   ; a string wins
                      ('* || 'snip || 'pin) (tband <>x)
                      ('show || 'string) 1
                      ('nom || 'intern) 0
                      1))
   (ttl x) (? (string? x) (bytes x)
              (qnom? x) (bytes (show <>x))
              (string? <x) (foldl (\ a t ['app a (ttl t)]) (ttl <x) >x)
              (<x @ 'show (tshow <>x)
                    'string (? (intv? <>x) ["sbyte" (tv <>x)] (<>x = ()) (bytes "") (ttl <>x))
                    '+ ['app (ttl <>x) (ttl <>>x)]
                    '* ["srep" ["Z.to_nat" (tv <>>x)] (ttl <>x)]
                    'snip ["snip" (tv <>>x) (tv <>>>x) (ttl <>x)]
                    'pin ["spin" (tv <>>x) (tv <>>>x) (ttl <>x)]
                    (ttl <>x)))                             ; string, nom, intern: the spelling itself
   ; show of an integer, the unit, a flat list of integers, or a rank-1 tray of them
   (showable? y) (intv? y || y = () || qzlist? y || arrv? y || iotav? y)
   (qzlist? y) (qlist? y && all whole? <>y || two? y && <y = 'list && two? >y && all whole? >y)
   (tshow y) (? (intv? y) ["showz" (tv y)]
                (y = ()) (bytes "()")
                (qzlist? y) ["showl" (<y = 'list ? ('zl . map tv >y) (tl y))]
                ["showt" (tl y)])
   ; a string applied to an index: its byte, or () outside it
   (sidx? x) (two? x && string? <x && un2? x && intv? <>x)
   (sidxin? x) (sidx? x && concrete-int? <>x && (ev <>x @ i (charm? i && 0 <= i && i < #<x)))

   ; -- gaussian twins: exact complex over Z as (re im) pairs; the unit rides + and -, the
   ;    sign and order are lex on (re, im)
   (twinv? x) (len3? x && <x = 'twin && charm? <>x && charm? <>>x)
   ; a twin/conj/i anywhere: the gate into the gaussian lane (a charm or unit joins only then)
   (hasg? x) (? (nom? x) (elem x '(i twin conj)) (two? x) (hasg? <x || hasg? >x) 0)
   (gneg? x) (two? x && un2? x && two? <x &&
              (<x @ s (un2? s && <s = '- && <>s = 0)))        ; ((- 0) g): negation
   (gz? x) (? (twinv? x) 1  (x = 'i) 1  (charm? x) 1  (unit? x) 1
              (atom? x) 0
              (gneg? x) (gz? <>x)
              (<x @ ('conj && un2? x) (gz? <>x)
                    ; a unit under * or - leaves the band, so only + lets it ride
                    ((('* || '-)) && len3? x) (gz? <>x && gz? <>>x && !(hasu? <>x) && !(hasu? <>>x))
                    ('+ && len3? x) (gz? <>x && gz? <>>x)
                    0))
   (tg x) (? (twinv? x) ['pr (tv <>x) (tv <>>x)]
             (x = 'i) ['pr (N 0) (N 1)]
             (charm? x) ['pr (tv x) (N 0)]
             (gneg? x) ["gsub" ['pr (N 0) (N 0)] (tg <>x)]
             (<x @ h
                (? (h = 'conj) ["gconj" (tg <>x)]
                   (unit? <>x) (tg <>>x)                     ; the unit rides + : the twin side is the answer
                   (unit? <>>x) (tg <>x)
                   (h = '+) ["gadd" (tg <>x) (tg <>>x)]
                   (h = '-) ["gsub" (tg <>x) (tg <>>x)]
                   ["gmul" (tg <>x) (tg <>>x)])))
   ; a (list ..) / (galaxy n [..]) of gaussian elements: its net is the gadd fold
   (gels x) (<x = 'galaxy ? ><>>x >x)
   (allg? l) (two? l ? (gz? <l && allg? >l) 1)
   (glist? x) (two? x && (<x = 'list || <x = 'galaxy && charm? <>x)
               && two? (gels x) && allg? (gels x))
   (tgsum l) (two? >l ? ["gadd" (tg <l) (tgsum >l)] (tg <l))

   ; -- lambdas as data: a lambda literal translates to a de Bruijn term and = is lteqb. a
   ;    bound param is LV depth, a free nom or head interns to LO (ltab), a literal is LN;
   ;    quote data and special forms in a body stay out
   (lidx nm) (peep ltab nm 0 ||
              (: n (1 + peep lc 0 0) _ (pin lc 0 n) _ (pin ltab nm n) n))
   (idxof nm l k) (? (atom? l) -1 (<l = nm) k (idxof nm >l (k + 1)))
   colon ': qm '?
   (lt x env) (? (charm? x) ["LN" (tv x)]
                 (nom? x) (idxof x env 0 @ p
                             (p >= 0 ? ["LV" (N p)] ["LO" (N (lidx x))]))
                 (lamform? x) (ltlam >x () env)
                 (atom? x) 0
                 (elem <x [bs colon qm]) 0
                 (lt <x env @ r (r ? (ltap r >x env) 0)))
   (ltap acc args env) (atom? args ? acc
                          (lt <args env @ r
                             (r ? (ltap ["LAp" acc r] >args env) 0)))
   ; params then body: the last param is the innermost binder (LV 0 in the body)
   (ltlam rest ps env) (two? >rest ?
                          (nom? <rest ? (ltlam >rest (<rest . ps) env) 0)
                          (lt <rest (ps + env) @ r
                             (r ? (llwrap r #ps) 0)))
   (llwrap s n) (0 < n ? (llwrap ["LLam" s] (n - 1)) s)

   ; -- forms that read the unit: (:) (?) (\) '(), a cond with all literal tests failing and
   ;    no else, a map over (), && / || landing on nothing
   (qempty? x) (two? x && <x = bs && un2? x && <>x = ())   ; '()
   (nothing? x) (x = 0 || x = ())
   (condu? l) (? (atom? l) 1                                    ; pairs exhausted, no else: the unit
                 (atom? >l) 0                                   ; a lone else would answer
                 (nothing? <l && condu? >>l))
   (andu? l) (? (atom? l) 0
                (nothing? <l) 1
                (charm? <l) (andu? >l)
                0)
   (allnothing? l) (two? l ? (nothing? <l && allnothing? >l) 1)
   (unitv? x) (? (x = ()) 1  (qempty? x) 1
                 (atom? x) 0
                 (atom? >x) (elem <x [colon qm bs])   ; (:) (?) (\): an empty form reads its head
                 (<x @ '? (condu? >x)  '&& (andu? >x)  '|| (allnothing? >x)
                       ('map && len3? x) (<>>x = ())
                       0))
   ; == on literals: noms intern, a charm is its word, every unit-reading form is the one
   ; unit; two unequal quoted lists are never ==, equal ones and lambdas may merge, so they
   ; translate to nothing; the unit is not == 0
   (qplist? x) (two? x && <x = bs && un2? x && two? <>x)
   (idv a b) (? (qnom? a && qnom? b) (<>a = <>b ? "true" "false")
                (unitv? a && unitv? b) "true"
                (charm? a && charm? b) (a = b ? "true" "false")
                ((unitv? a && charm? b)  || (charm? a && unitv? b) ||
                 (unitv? a && qnom? b)   || (qnom? a && unitv? b) ||
                 (qplist? a && qplist? b && a != b) ||
                 (lamform? a && charm? b) || (charm? a && lamform? b)) "false"
                0)

   ; the kind of a collection value -- arrays broadcast elementwise, lists append
   ; a tray's bitwise op or shift, cell by cell, when no cell can leave the word: operand
   ; cells under 2**31 and counts under 32, love's own answer the witness
   (bwop h) (h @ '& "Z.land" '| "Z.lor" '^ "Z.lxor" '<< "shlz" '>> "shrz" 0)
   (cells v) (? (tray? v) (map v ^#v) [v])
   (small? v k) (all (c \ whole? c && abs c < k) (cells v))
   (warr? x) (len3? x && bwop <x != 0
              && (arr? <>x && (arr? <>>x || intv? <>>x) || intv? <>x && arr? <>>x)
              && (trap (_ \ (: a (ev <>x) b (ev <>>x)
                              (small? a 2147483648 && small? b (elem <x '(<< >>) ? 32 2147483648)))) 0 (_ \ _ \ 0)))
   (wtl x) (: f (bwop <x) a <>x b <>>x
            (? (arr? a && arr? b) ["vzip" f (tl a) (tl b)]
               (arr? a) ["vmapr" f (tl a) (tv b)]
               ["vmapl" f (tv a) (tl b)]))
   (arr? x) (arrv? x || iotav? x || warr? x ||
             (len3? x && (<x @ '+ (arr? <>x && arr? <>>x)
                               ('* || '//) (arr? <>x && intv? <>>x)
                               0)))
   (lst? x) (? (qlist? x) 1  (string? x) 1
               (atom? x) 0
               ; + is append, or degenerate when a number meets a list (the associativity law)
               (x @ ['+ a b] ((intv? a && lst? b) || (lst? a && (lst? b || intv? b)))
                    ['* a b] (lst? a && intv? b)                          ; repeat
                    ['map a b]    (tfn a && lst? b)
                    ['filter a b] (tfb a && lst? b)
                    ['sortby a b] (cmpb a && lst? b)
                    ['cat a b]    (lst? a && lst? b)
                    [('take || 'drop) a b] (intv? a && lst? b)
                    ['link a b]   (intv? a && (lst? b || b = ()))
                    [('rev || 'sort || 'init || 'cup) a] (lst? a)
                    ['jot a]      (intv? a)
                    0))
   (listv? x) (arr? x || lst? x)                     ; any collection value
   (lop? h) (elem h '(net prod tally max min))
   ; the saturate head in each spelling it arrives in: opfix makes glued $x `sat`, ($ x) keeps `$`
   (satf h) (elem h '(sat saturate $))
   ; a hash literal {k v ..} = (hash k v ..): an assoc list of fixnum chains (even count)
   (even? l) (two? l ? !(even? >l) 1)
   (hashv? x) (two? x && <x = 'hash && zlist? >x && even? >x)
   (len4? [_ _ _ _]) 1
   (chains l) (atom? l || atom? >l ? () (['pr (tv <l) (tv <>l)] . chains >>l))
   (th x) ('zlp . chains >x)                  ; {1 10 2 20} -> [(1, 10);(2, 20)]
   ; translate a collection value to a `list Z` -- a unit element reads 0, a nom its spelling
   (zv e) (? (charm? e) (tv e) (nom? e) (N (net e)) (N 0))
   (bytes s) ('zl . map (i \ N (s i)) ^(tally s))
   (tl x) (? (qnlist? x) ('zl . map zv <>x)          ; noms only via the measure lanes
             (arrv? x)   ('zl . map zv >x)
             (iotav? x)  ["iotaZ" (tv <>x)]
             (string? x) (bytes x)
             (warr? x)   (wtl x)
             (<x @ h                                          ; the broadcast / append / repeat ops
                (? (h = '+)  (? (arr? x)    ["vaddt" (tl <>x) (tl <>>x)]
                                  (intv? <>x)  (tl <>>x)   ; a number against a list is the unit
                                  (intv? <>>x) (tl <>x)
                                  ['app (tl <>x) (tl <>>x)])                          ; list append
                   (h = '*)  (arr? x ? ["vscale" (tv <>>x) (tl <>x)]                   ; array scale
                                  ["srep" ["Z.to_nat" (tv <>>x)] (tl <>x)])           ; list repeat, by a natural
                   (h = '//) ["vquot" (tv <>>x) (tl <>x)]
                   (h @ 'map    ["map" (tfn <>x) (tl <>>x)]
                        'filter ["filter" (tfb <>x) (tl <>>x)]
                        'sortby ["insortby" (cmpb <>x) (tl <>>x)]
                        'cat    ['app (tl <>x) (tl <>>x)]
                        'take   ["firstn" ["Z.to_nat" (tv <>x)] (tl <>>x)]
                        'drop   ["skipn" ["Z.to_nat" (tv <>x)] (tl <>>x)]
                        'link   ['cons (tv <>x) (<>>x = () ? "[]" (tl <>>x))]
                        'rev    ["rev" (tl <>x)]
                        'sort   ["insort" (tl <>x)]
                        'init   ["removelast" (tl <>x)]
                        'cup    ["skipn" ["Z.to_nat" (N 1)] (tl <>x)]
                        'jot    ["iotaZ" (tv <>x)]
                        "[]"))))

   ; integer-valued term? a fixnum, a bound param, an operator tree, a reducer or indexer,
   ; a fold, a beta/compose, a numeral spine, or a predicate (its 1|0 charm)
   (intv? x) (? (whole? x) 1
                (nom? x) (peep vtab x 0 ? 1 0)
                (two? x) (<x @ h
                            (? (binop h)     (len3? x &&
                                              (elem h '(& | ^)             ; bitwise is the word lane:
                                               ? (wz? <>x && wz? <>>x)        ; two's complement, any width
                                                 (intv? <>x && intv? <>>x)))
                               (shiftf h)    (len3? x && charm? <>x && charm? <>>x)
                               (satf h)        (un2? x && (intv? <>x || listv? <>x || hashv? <>x ||
                                                             qnlist? <>x || lamform? <>x ||
                                                             (hasg? <>x && glist? <>x)))
                               (h = 'peep)  (len4? x && (hashv? <>x || listv? <>x) && intv? <>>x && intv? <>>>x)
                               (lop? h)       (un2? x && (listv? <>x || qnlist? <>x || (h = 'net && intv? <>x)
                                                             || (h = 'tally && txt? <>x)))
                               (h = 'abs)   (un2? x && intv? <>x)
                               (elem h '(cap caup last)) (un2? x && lst? <>x)
                               (elem h '(foldl foldr))
                                              (len4? x && tfn2 <>x && intv? <>>x && lst? <>>>x)
                               (hashv? h)     (un2? x && intv? <>x)          ; ({..} k) map lookup
                               (letof x)      (letv? x)
                               (inix? x)      1
                               (sidxin? x)    1
                               (two? h && un2? x) (tfn h && intv? <>x)       ; direct beta / an applied section
                               (charm? h)     (allv? x ||
                                               (len3? x && tfn <>x && intv? <>>x))  ; n-fold compose
                               (tp x @ p (p ? 1 0))))                      ; a predicate, as its 1|0 charm
                0)
   (allv? l) (two? l ? (intv? <l && allv? >l) (atom? l))
   ; a closed tree of numeric literals under a modelled op, so its value can be checked: the
   ; model has no big kind, and a narrow op widens on a zero divisor ((% 7 0) is 0.0), which
   ; the syntactic kind lattice cannot see (tk)
   (concrete-int? x) (two? x ? (len3? x && binop <x &&
                                  concrete-int? <>x && concrete-int? <>>x)
                          (!(nom? x) && atom? x))

   ; translate an integer-valued term to a Z expression
   (tv x) (? (whole? x) (N x)
             (nom? x) (peep vtab x "?")                          ; a lambda param in flight
             (: h <x b (binop h)
                (? b [b (tv <>x) (tv <>>x)]
                   (shiftf h) [(shiftf h) (tv <>x) (tv <>>x)]
                   (satf h)        (? (lamform? <>x || hashv? <>x) (N 1)        ; a closure nets 1, and a tablet is one
                                        (hasg? <>x && glist? <>x) ["gsat" (tgsum (gels <>x))]
                                        (listv? <>x || qnlist? <>x) ["satZ" ["asum" (tl <>x)]]
                                        ["satZ" (tv <>x)])  ; the preamble's clamp
                   (h = 'net)   (intv? <>x ? (tv <>x) ["asum" (tl <>x)])
                   (h = 'tally) ["Z.of_nat" ["length" (txt? <>x ? (ttl <>x) (tl <>x))]]
                   (h = 'max)  ["amax" (tl <>x)]
                   (h = 'min)  ["amin" (tl <>x)]
                   (h = 'prod) ["aprod" (tl <>x)]
                   (h = 'abs)   ["Z.abs" (tv <>x)]
                   (h = 'cap)   ["hd" (N 0) (tl <>x)]
                   (h = 'caup)  ["nth" ["Z.to_nat" (N 1)] (tl <>x) (N 0)]
                   (h = 'last)  ["last" (tl <>x) (N 0)]
                   (h = 'foldl) ["fold_left" (tfn2 <>x) (tl <>>>x) (tv <>>x)]
                   (h = 'foldr) ["fold_right" (tfn2 <>x) (tv <>>x) (tl <>>>x)]
                   (h = 'peep)  (hashv? <>x ? ["hget" (th <>x) (tv <>>x) (tv <>>>x)]
                                     ["nth" ["Z.to_nat" (tv <>>x)] (tl <>x) (tv <>>>x)])
                   (hashv? h)     ["hget" (th h) (tv <>x) (N 0)]          ; ({..} k) -- lookup, default 0
                   (letof x)    (lett x)
                   (inix? x)    ["nth" ["Z.to_nat" (tv <>x)] (tl h) (N 0)]
                   (sidxin? x)  ["nth" ["Z.to_nat" (tv <>x)] (ttl h) (N 0)]
                   (two? h && tfn h) ['ap (tfn h) (tv <>x)]             ; beta / applied section
                   (charm? h && allv? x) (spine (tv h) >x)               ; (app .. ..) power spine
                   (charm? h) ["Nat.iter" ["Z.to_nat" (tv h)] (tfn <>x) (tv <>>x)]  ; n-fold compose
                   (tp x @ p ["Z.b2z" p]))))                             ; the predicate's charm
   (spine acc rest) (two? rest ? (spine ["appZ" acc (tv <rest)] >rest) acc)

   ; the kind tag of a literal for the type predicates, "Vbot" if untaggable; a closed int
   ; expression answers by its value's kind (a zero divisor widens, a big skips)
   (tk x) (? (unitv? x) "Vunit"                                        ; () and every form that reads it
             (intv? x) (? !(concrete-int? x) "Vz"
                          (ev x @ v (? (charm? v) "Vz" (gem? v) "Vflo" "Vbot")))
             (gem? x) "Vflo"  (string? x) "Vstr"  (x = 'i) "Vcx"
             (two? x) (<x @ h
                        (? (h = bs) (tkq <>x)                        ; '(..) or 'x
                           (elem h '(twin conj)) "Vcx"              ; (re ~ im); conj always answers a twin
                           (h = 'hash) "Vmap"                        ; {..}
                           (elem h '(tuple iota)) "Varr"            ; @(..) / (iota n)
                           "Vbot"))
             "Vbot")
   (tkq q) (? (nom? q) "Vsym" (two? q) "Vpair" (charm? q) "Vz" "Vbot")   ; the quoted datum's kind
   (kpred h) (h @ 'charm? "fixp"   'gem? "flop"   'twin? "comp"
                  'string? "strp"  'nom? "nomp"   'name? "namep"  'two? "chainp"
                  'tablet? "tabp"  'set? "setp"   'constellation? "nump"
                  'whole? "whole"  'atom? "atomp" 'numeric? "nump"
                  'lit? "lamp" 0)
   ; cross-band order: symbol<string<number<chain<map; same band stays value/lex
   (ordop? h) (elem h '(< <= > >=))
   (litband x) (tk x @ t
                 (? (t = "Vbot") -1  (t = "Vunit") -1                 ; the unit stays out of the band order
                    (t = "Vsym") 0 (t = "Vstr") 1
                    (t = "Vz" || t = "Vflo" || t = "Vcx" || t = "Varr") 2
                    (t = "Vpair") 3 (t = "Vmap") 4  9))
   (xband? f) (len3? f && ordop? <f && litband <>f >= 0 && litband <>>f >= 0 &&
               litband <>f != litband <>>f)                  ; both tagged, different bands
   (xband f) (: h <f a ["vband" (tk <>f)] b ["vband" (tk <>>f)]
               (h @ '<  ["Z.ltb" a b]  '<= ["Z.leb" a b]
                    '>  ["Z.ltb" b a]  ["Z.leb" b a]))

   ; translate a top-level predicate to a bool term, or 0 if not translatable.
   ; `!` factors to nil?: the bit "x is nothing" (x <= 0 for integers)
   (tp f) (atom? f ? 0
             (<f @ h
                (? (h = 'nil?) (<>f @ a
                                   (? (intv? a)  ["Z.leb" (tv a) (N 0)]
                                      (listv? a) ["Z.leb" ["asum" (tl a)] (N 0)]
                                      (unitv? a) "true"                              ; the unit is nothing
                                      (hasu? a && uz? a) ["Z.leb" ["unet" (tuz a)] (N 0)]
                                      (txt? a) ["Z.leb" ["asum" (ttl a)] (N 0)]
                                      (sidx? a) ["Z.leb" ["unet" ["sidx" (tv <>a) (ttl <a)]] (N 0)]
                                      (lamform? a || hashv? a) "false"                ; a closure or tablet nets 1
                                      (hasg? a && gz? a) ["negb" ["gpos" (tg a)]]    ; a twin is true iff lex-positive
                                      (hasg? a && glist? a) ["negb" ["gpos" (tgsum (gels a))]]
                                      (tp a @ p (p ? ["negb" p] 0))))
                   (kpred h)  (tk <>f @ t (t = "Vbot" ? 0 [(kpred h) t]))
                   ; all id asks a mask the whole question, any id whether any cell matches;
                   ; a number is one cell, so a comparison asks itself
                   ((h = 'all || h = 'any) && len3? f && <>f == 'id)
                     (<>>f @ ['= a b] (arr? a && arr? b ?
                                        [(h = 'all ? "leqb" "vmeq") (tl a) (tl b)] 0)
                             [(c && elem c '(< <= > >=)) a b] (intv? a && intv? b ? (tp <>>f) 0)
                             _ 0)
                   ; (long? n x): x chains at least n cells; an atom chains none
                   (h = 'long?) (len3? f && intv? <>f ?
                                  (<>>f @ x (? (qlist? x) ["Z.leb" (tv <>f) ["Z.of_nat" ["length" (tl x)]]]
                                               (string? x || whole? x || qnom? x || x = ()) ["Z.leb" (tv <>f) (N 0)]
                                               0)) 0)
                   (h = 'elem) (len3? f && intv? <>f && lst? <>>f ?
                                     ["existsb" ["Z.eqb" (tv <>f)] (tl <>>f)] 0)
                   ; over a list, a tray's cells, or a text's bytes
                   ((h = 'all || h = 'any) && len3? f && tfb <>f)
                     (: c <>>f q (h = 'all ? "forallb" "existsb")
                      (? (lst? c || arr? c) [q (tfb <>f) (tl c)]
                         (txtl? c) [q (tfb <>f) (ttl c)]
                         0))
                   !(len3? f) 0
                   (h = '==) (idv <>f <>>f)                        ; the verdict, or 0 (skip)
                   (h = '!=) (tp ['= <>f <>>f] @ p (p ? ["negb" p] 0))
                   (h = '=) (? (intv? <>f && intv? <>>f)   ["Z.eqb" (tv <>f) (tv <>>f)]
                                 ; a tray's = is a mask, true when a cell matches
                                 (arr? <>f && arr? <>>f) ["vmeq" (tl <>f) (tl <>>f)]
                                 (arr? <>f || arr? <>>f) 0
                                 (listv? <>f && listv? <>>f) ["leqb" (tl <>f) (tl <>>f)]
                                 ; gaussian =: numeric within the band, a zero-im twin = its charm
                                 ((hasg? <>f || hasg? <>>f) && gz? <>f && gz? <>>f)
                                   ["geqb" (tg <>f) (tg <>>f)]
                                 (lamform? <>f && lamform? <>>f)
                                   (: a (lt <>f ()) b (lt <>>f ())
                                      (a && b ? ["lteqb" a b] 0))
                                 ; no eta: a closure never = a plain nom
                                 ((lamform? <>f && nom? <>>f) || (nom? <>f && lamform? <>>f)) "false"
                                 ; a mint rides an op like a unit but never stands as an = side
                                 (!(mintv? <>f) && !(mintv? <>>f) &&
                                  (hasu? <>f || hasu? <>>f) && uz? <>f && uz? <>>f)
                                   ["ueq" (tuz <>f) (tuz <>>f)]
                                 (!(mintv? <>f) && !(mintv? <>>f) &&
                                  (hasu? <>f || hasu? <>>f) && ul? <>f && ul? <>>f)
                                   ["uleq" (tul <>f) (tul <>>f)]
                                 (txtl? <>f && txtl? <>>f)
                                   (tband <>f = tband <>>f ?
                                    ["leqb" (ttl <>f) (ttl <>>f)] 0)                    ; same band, same spelling
                                 (litband <>f >= 0 && litband <>>f >= 0 &&
                                  litband <>f != litband <>>f) "false"
                                 0)
                   (ordop? h && (hasg? <>f || hasg? <>>f) && gz? <>f && gz? <>>f)
                     (: a (tg <>f) b (tg <>>f)
                        (h @ '<  ["gltb" a b]
                             '>  ["gltb" b a]
                             '<= ["negb" ["gltb" b a]]
                                 ["negb" ["gltb" a b]]))
                   ; functions carry no strict order: < and > answer nothing
                   ((h = '< || h = '>) && lamform? <>f && lamform? <>>f) "false"
                   (xband? f) (xband f)
                   (ordop? h && lst? <>f && lst? <>>f)                ; same-band order is lex
                     (: a (tl <>f) b (tl <>>f)
                        (h @ '<  ["lexltb" a b]
                             '>  ["lexltb" b a]
                             '<= ["negb" ["lexltb" b a]]
                                 ["negb" ["lexltb" a b]]))
                   (ordop? h && (<>f = () || <>>f = ()) && uz? <>f && uz? <>>f)
                     (: a ["unet" (tuz <>f)] b ["unet" (tuz <>>f)]
                        (h @ '<  ["Z.ltb" a b]
                             '>  ["Z.ltb" b a]
                             '<= ["Z.leb" a b]
                                 ["Z.leb" b a]))
                   !(intv? <>f && intv? <>>f) 0
                   (h @ '<  ["Z.ltb" (tv <>f) (tv <>>f)]
                        '<= ["Z.leb" (tv <>f) (tv <>>f)]
                        '>  ["Z.ltb" (tv <>>f) (tv <>f)]
                        '>= ["Z.leb" (tv <>>f) (tv <>f)]
                        0))))

   ; each translated assert, shown above its law; the law is its term computed to true
   (thm n f s) ("; " + show f + "\n" + show ['defq (intern "zgen\(n)") ['paths 'bool (pu s) 'true] '(idpath true)] + "\n")

   ; each numeral of a translated side moved by one, love's answer read again by ev: a
   ; translation that ignores that numeral keeps the old answer, and its law is refused
   (bumps x) (? (charm? x) [(x + 1)]
                (two? x) (map (h \ h . >x) (bumps <x) + map (t \ <x . t) (bumps >x))
                ())
   (ansof x) (: v (trap ev x (a \ b \ ()))
                (? (whole? v && abs v < 4096 2) v (two? v && zlist? v) [bs v] ()))
   (mutl e) (? (whole? e || qlist? e) ()
               (foldr (\ e2 r (ansof e2 @ v (v == () ? r (['= v e2] . r)))) () (bumps e)))
   ; a predicate's mutant holds or fails as love says, its law the term or its negation
   (mutp g) (foldr (\ g2 r ((trap (x \ [(ev x)]) g2 (a \ b \ ())) @
                              [v] ([g2 (?v ? 1 0)] . r)
                              _ r)) () (bumps g))
   ; an = whose sides answer nothing ev can lay falls back to its truth
   (muts g) (: ms (len3? g && <g == '= ? (map (m \ [m 1]) (mutl <>g + mutl <>>g)) ())
              (two? ms ? ms (mutp g)))
   (mthm n m s) ("; ~ " + show m + "\n" + show ['defq (intern "zmut\(n)") ['paths 'bool (pu s) 'true] '(idpath true)] + "\n")

   nt {} ns {} nm {} nx {}                              ; translated / seen / mutants laid / not
   (bump b) (pin b 0 (1 + peep b 0 0))
   (walkops ops) (!ops ? 0
                 (: f <ops _ (bump ns) g (fix1 f) s (tp g)
                    _ (s ? (bump nt, dot (thm (peep nt 0 0) f s))
                           (say err ("  UNMODELED: " + show f + "\n")))
                    _ (s ? (each (muts g) (m \ (tp (m 0) @ q (q ? (bump nm, dot (mthm (peep nm 0 0) (m 0) (m 1 ? q ["negb" q])))
                                                                 (bump nx)))))
                           0)
                    (walkops >ops)))
   (walk fs) (!fs ? 0
                (: f <fs
                   _ (two? f && <f = 'test ? (walkops >f) 0)
                   (walk >fs)))

   _ (dot (join [
     "; test/spec.l's closed asserts as uu laws -- GENERATED by src/tools/spec2uu.l into out/uu, read\n"
     "; after test/proof/uu/zbin.l, whose binary integers and models it names, by test_uuproof,\n"
     "; uu2coq and uu2lean.\n"
     "; each law is (idpath true): uu's kernel computes the assert's term to true. each zmut law\n"
     "; is a translated assert with one numeral moved by one and love's own answer for it\n\n"]))
   _ (say err "spec2uu: UNMODELED asserts (seen but never proved) --\n")
   _ (walk (reads (open "test/spec.l" "r")))
   _ (dot ("\n; " + show (peep nt 0 0) + " laws laid from " + show (peep ns 0 0) + " asserts seen, and "
           + show (peep nm 0 0) + " of their mutants\n"))
   _ (say err $ "spec2uu: " + show (peep nt 0 0) + " translated, "
                + show (peep ns 0 0 - peep nt 0 0) + " UNMODELED, of "
                + show (peep ns 0 0) + " asserts seen; " + show (peep nm 0 0) + " mutants laid, "
                + show (peep nx 0 0) + " untranslated\n")
   (quit 0))
