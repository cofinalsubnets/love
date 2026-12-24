; prel.l -- love prel: data, function and macro definitions.
; prefix only down to the `operators` table: c0 compiles this before opfix and the church
; add/mul hooks exist, and an operator up here cores the egg.
; FIXME move ev support functions to ev where possible
(: id 1
   (const x _) x
   (co f x y) (f y x)
   flip co
   link? two?
   name nom intern nom mint nom
   saturate sat)
(: : () ? () \ ())
(: e 2.718281828459045
   i (twin 0 1) ;; FIXME up top

   (atom? x) (nil? (two? x))
   one? atom?
   ; a fresh layer: its macro table at key 0, the pre-enter chain and name at charm key 31337,
   ; which no name can collide with. (enter ()) is anonymous.
   (enter nm) (: F (tablet 0) _ (pin F 0 (tablet 0)) _ (pin F 31337 (. (stack ()) nm))
                 _ (setstack (. F (stack ()))) ())

   ; unwind to the pre-enter chain, register the layer under its name, answer the book.
   ; a layer never entered has no chain: leave drops the one below the head instead.
   (leave _)  (: F (cap (stack ())) s (peep F 31337 ())
                 (? (two? s)
                    (: _ (pull F 31337 0) _ (setstack (cap s))
                       _ (? (nil? (cup s)) 0 (pin (lib ()) (cup s) F)) F)
                    (setstack (. F (cuup (stack ()))))))

   (caap x) (cap (cap x)) (caup x) (cap (cup x))
   (cuap x) (cup (cap x)) (cuup x) (cup (cup x))

 (cuuup x) (cup (cuup x)))
; an operand that is not an integer answers ()
(: (gcd a b) (? (| (charm? a) (sun? a))
                (? (| (charm? b) (sun? b))
                   (? (= b 0) (? (< a 0) (- 0 a) a) (gcd b (% a b)))))
   (modpow b k m) (? (< k 1) 1 (: h (modpow b (// k 2) m) h2 (% (* h h) m)
                                 (? (= 0 (% k 2)) h2 (% (* h2 b) m)))))
; `::` defines a macro in the head layer's table, the same book a plain `:` defglobs to
(: ; look a macro up across the layer chain, the twin of tablet.c's stacklook_macro: keep in
   ; step. each book holds its table at key 0; a layer without one is skipped. 0 = no macro.
   (macros k) (: (go c) (? (nil? (two? c)) 0
                           (: m (peep (cap c) 0 ())
                              (? (tablet? m) (: v (peep m k 0) (? v v (go (cup c))))
                                 (go (cup c)))))
                 (go (stack ())))
   (:: a b) (: F (cap (stack ())) m (peep F 0 ())
               (pin (? (tablet? m) m (: t (tablet 0) _ (pin F 0 t) t)) a b))

)
(:
   ;; FIXME rename | -> bit-or to free | for pipe operator
   (constellation? x) (numeric? x)   ; the whole numeric tower, trays too
   (whole? n) (| (charm? n) (sun? n))       ; integer-valued
   ; the machine word: a charm spends one bit, so the word reaches twice as far.
   ; what fits here fits an int tray cell.
   max-word (+ (* max-charm 2) 1)
   min-word (* min-charm 2)
   (ipow b k) (? (< k 1) 1 (: h (ipow b (// k 2)) h2 (* h h) (? (= 0 (% k 2)) h2 (* h2 b))))
   ; x ** n across the tower: a tray exponent -> fpow elementwise, an integer -> exact squaring
   ; (a negative one the reciprocal, so (-1 x) == (/ 1 x)), else the inexact `fpow`
   (powg x n) (? (tray? n) (fpow x n)
                 (whole? n) (: m (abs n) (? (< n 0) (/ 1 (ipow x m)) (ipow x m)))
                 (fpow x n))
   ; church application: a numeric operand gives x ** n, a function composes n times.
   ; keep cmp2..cmp8 straight-line: a counting applier measures ~45% slower at k=2..8.
   _ (: (cmp2 f x) (f (f x))
        (cmp3 f x) (f (f (f x)))
        (cmp4 f x) (f (f (f (f x))))
        (cmp5 f x) (f (f (f (f (f x)))))
        (cmp6 f x) (f (f (f (f (f (f x))))))
        (cmp7 f x) (f (f (f (f (f (f (f x)))))))
        (cmp8 f x) (f (f (f (f (f (f (f (f x))))))))
        ; frequency-ordered, so it stays a chain: a table would only pay past k=6
        (cmp k) (? (= k 2) cmp2 (= k 3) cmp3 (= k 4) cmp4 (= k 5) cmp5 (= k 6) cmp6 (= k 7) cmp7 (= k 8) cmp8 0)
        ; past cmp8 a count composes by counting, in constant space
        (nfloop n f x) (? (< n 1) x (nfloop (+ -1 n) f (f x)))
        ; a coin whose kind pins star is numeric by declaration, so a numeral powers it through
        ; its own * (ipow is generic)
        (starred? x) (? (coin? x) (: e (kreg 0 (kind x)) (? (two? e) (= 1 (cup e 'star)) 0)) 0)
        ; the charms 1 and 0 answer first: 1 is the identity and 0 the constant 1, on every x
        (num-ap n x) (? (== n 1) x (== n 0) 1
                        (constellation? x) (powg x n)
                        (starred? x)
                        (? (whole? n) (: m (abs n) (? (< n 0) (/ 1 (ipow x m)) (ipow x m))) ())
                        (? (whole? n) (< n 0) 1) ()       ; a power of a function is a natural one: no inverse, no root
                        (nil? x) ()
                        (: c (cmp n) (? c (c x) (nfloop n x))))
        (pin book 'num-ap num-ap)))
; seal-hook caches num-ap into the VM, so it must follow the pin above.
(seal-hook 0 num-ap)
; the + and * of two functions: the a threaded into both of arrange's operands is what
; makes + agree with church addition
(: (arrange f g a x) (f a (g a x))                ; (+ f g)
   (compose f g x) (f (g x))                      ; (* f g)
   _ (seal-hook 1 arrange)
   _ (seal-hook 2 compose))
; map runs left to right
(: (map f l) (? (two? l) ((\ f x l (. x (map f l))) f (f (cap l)) (cup l)))
   (foldl f z l) (? (two? l) (foldl f (f z (cap l)) (cup l)) z)
   (foldr f z l) (? (two? l) (f (cap l) (foldr f z (cup l))) z)
   ; (rev l) glued onto acc in one pass
   (revcat l acc) (? (two? l) (revcat (cup l) (. (cap l) acc)) acc))
; the monadic words behind the glued sigils. a starred coin nets itself, else its kind's 'net
; measures it, else its payload. net (. a b) = net a + net b at every link.
; measure is what C's truth asks of a compound (hook 5): net, with a starred coin read by its
; 'net too -- net keeps it whole so a sum of rationals stays rational, truth wants its sign
(: (netsum a l) (? (two? l) (netsum (+ a (net (cap l))) (cup l)) (+ a (net l)))
   (ktab x) (: e (kreg 0 (kind x)) (? (two? e) (cup e) ()))
   ; a tray's cell i in row-major order: peep reads a flat index at rank 1 and a coordinate
   ; list above it
   (tdec i s) (? (two? (cup s)) (: r (prod (cup s)) (. (// i r) (tdec (% i r) (cup s)))) (. i ()))
   (tcell x i) (: sh (shape x) (peep x (? (two? (cup sh)) (tdec i sh) i) ()))
   ; an object tray (atype 3) nets its elements, and an undefined total nets 0, as netsum's
   (onet x) (: n (tally x) (go i a) (? (< i n) (go (+ i 1) (+ a (net (tcell x i)))) (+ a 0)) (go 0 0))
   (net x) (? (tray? x) (? (= 3 (atype x)) (onet x) (asum x))
              (constellation? x) x
              (two? x) (netsum 0 x)
              (coin? x) (: t (ktab x) f (t 'net)
                           (? (= 1 (t 'star)) x                 ; starred: the fixpoint
                              (lit? f) (f x)                    ; the kind's own measure
                              (net (melt x))))
              (saturate x))
   (measure x) (? (coin? x) (: f (ktab x 'net) (? (lit? f) (f x) (net x)))
                  (net x))
   _ (seal-hook 5 measure)
   (prod x) (? (tray? x) (aprod x)
               (two? x) (foldl (\ a e (* a (prod e))) 1 x)
               x)
   negate (- 0)
   reciprocal (/ 1)
   (fraction x) (% x 1)
   (bit x) (nil? (nil? x))
   (!== a b) (nil? (== a b))
   ; a star is the fixpoint of net. ==, not `=`: a tray's net is a fresh sum, so star? and
   ; galaxy? stay disjoint
   (star? x) (== x (net x))
)
(: (filter p l) (? (two? l) (: m (filter p (cup l)) (? (p (cap l)) (. (cap l) m) m)))
   (init l) (? (two? (cup l)) (. (cap l) (init (cup l))))
   (last l) (? (two? (cup l)) (last (cup l)) (cap l))
   (each l f) (? (two? l) (: _ (f (cap l)) (each (cup l) f)))
   (ldel x l) (? (two? l) (? (= (cap l) x) (cup l) (. (cap l) (ldel x (cup l)))))
   ; truth bits (0/1), not (), over a list, a tray's cells, a text's bytes as chars reads them,
   ; or a number as one cell. id over a tray is aall's or aany's scan in C, which stops at the
   ; first cell that decides
   (allc f n c) (: (go i) (? (< i n) (? (f (c i)) (go (+ i 1)) 0) 1) (go 0))   ; cells c 0 .. n-1
   (anyc f n c) (: (go i) (? (< i n) (? (f (c i)) 1 (go (+ i 1))) 0) (go 0))
   (all f l) (? (tray? l) (? (== f id) (aall l) (allc f (tally l) (tcell l)))
             (two? l) (? (f (cap l)) (all f (cup l)) 0)
             (string? l) (allc f (tally l) l)
             (nom? l) (: t (string l) (allc f (tally t) t))
             (numeric? l) (? (f l) 1 0)
             1)
   (any f l) (? (tray? l) (? (== f id) (aany l) (anyc f (tally l) (tcell l)))
             (two? l) (? (f (cap l)) 1 (any f (cup l)))
             (string? l) (anyc f (tally l) l)
             (nom? l) (: t (string l) (anyc f (tally t) t))
             (numeric? l) (? (f l) 1 0)
             0)
   ; iterate `step` until `size` stops changing. size must be strictly monotone under step until
   ; the fixpoint, and is read before the step, so a step that mutates in place is still seen.
   (monofix st step size) (: b (size st) nx (step st) (? (= (size nx) b) nx (monofix nx step size)))

   ; the one constant-form recognizer: (1 . value) or (), wrapped because a constant's value
   ; can itself be nothing. no `&&`: c0 is single-pass and it is defined later.
   (kconst e) (? (nom? e) ()
                 (atom? e) (. 1 e)
                 (== (cap e) '\) (? (atom? (cuup e)) (. 1 (caup e))))    ; (\ v), a quoted atom; a real lambda -> ()
   (cat a b) (foldr (.) b a))
; cats is the foldr of + over a list, in C when its pieces are all strings or all lists and
; this fold for the rest. so catmap concatenates lists and joins strings; () is the unit of both.
(seal-hook 7 (\ l (foldr (+) () l)))
(: (catmap f l) (cats (map f l))
   (assoc x l) (? (two? l) (? (= x (caap l)) (cap l) (assoc x (cup l))))
   ; assoc by identity, for a nom or charm key
   (assq x l) (? (two? l) (? (== x (caap l)) (cap l) (assq x (cup l))))
   (lidx x) ((: (f n l) (? (two? l) (? (= x (cap l)) n (f (+ 1 n) (cup l))) -1)) 0)
   (zip a b) (? (two? a) (? (two? b) (. (. (cap a) (cap b)) (zip (cup a) (cup b)))))
   (rev l) (revcat l ())
   ; every nom on the layer chain, deduped. noms only: a layer's keys also hold the macro
   ; table and the unwind chain
   (names _) (filter nom? (keys (foldl (\ t k (pin t k 1)) (tablet 0) (catmap keys (stack ())))))

   ; the range 0..x-1 (iota its tray twin), lifted over a list so ^^3 is (jot (jot 3))
   (jot x) (? (two? x) (map jot x) (: n (saturate x) (go i) (? (< i n) (. i (go (+ i 1)))) (go 0)))
   (drop n l) (? n (drop (- n 1) (cup l)) l)
   (take n l) (? n (? (two? l) (. (cap l) (take (- n 1) (cup l)))))   ; stops at the end of l
)

; jot's counted twins: ev's fold calls one in a walker's place when its list operand is (jot x),
; the same calls in the same order, the range never built. x as jot reads it, a list by jot itself.
; jotfuse maps a walker, by value and by name, to [k arity twin ntwin], k the list operand's place,
; ntwin the twin for an x that is a whole number for certain, with no list lane and no saturate;
; 'jot -> jot, which a walker's value never is. the glaze keys the walkers it re-declares
(: jotfuse (tablet 0)
   _ (: (foldn f z x) (? (two? x) (foldl f z (jot x)) (: n (saturate x) (go i a) (? (< i n) (go (+ i 1) (f a i)) a) (go 0 z)))
        (foldrn f z x) (? (two? x) (foldr f z (jot x)) (: n (saturate x) (go i) (? (< i n) (f i (go (+ i 1))) z) (go 0)))
        (eachn x f) (? (two? x) (each (jot x) f) (: n (saturate x) (go i) (? (< i n) (: _ (f i) (go (+ i 1)))) (go 0)))
        (mapn f x) (? (two? x) (map f (jot x)) (: n (saturate x) (go i) (? (< i n) (: e (f i) (. e (go (+ i 1))))) (go 0)))
        (foldnn f z n) (: (go i a) (? (< i n) (go (+ i 1) (f a i)) a) (go 0 z))
        (foldrnn f z n) (: (go i) (? (< i n) (f i (go (+ i 1))) z) (go 0))
        (eachnn n f) (: (go i) (? (< i n) (: _ (f i) (go (+ i 1)))) (go 0))
        (mapnn f n) (: (go i) (? (< i n) (: e (f i) (. e (go (+ i 1))))) (go 0))
        (allnn f n) (: (go i) (? (< i n) (? (f i) (go (+ i 1)) 0) 1) (go 0))
        (anynn f n) (: (go i) (? (< i n) (? (f i) 1 (go (+ i 1))) 0) (go 0))
        (fuse w nm k ar t nt) (: e (. k (. ar (. t (. nt ())))) _ (pin jotfuse nm e) (pin jotfuse w e))
        (alln f x) (? (two? x) (all f (jot x)) (: n (saturate x) (go i) (? (< i n) (? (f i) (go (+ i 1)) 0) 1) (go 0)))
        (anyn f x) (? (two? x) (any f (jot x)) (: n (saturate x) (go i) (? (< i n) (? (f i) 1 (go (+ i 1))) 0) (go 0)))
        _ (pin jotfuse 'jot jot)
        _ (pin jotfuse 'filter filter)                   ; no twin: fusion's stage, by value
        _ (fuse foldl 'foldl 2 3 foldn foldnn)
        _ (fuse foldr 'foldr 2 3 foldrn foldrnn)
        _ (fuse each 'each 0 2 eachn eachnn)
        _ (fuse all 'all 1 2 alln allnn)
        _ (fuse any 'any 1 2 anyn anynn)
        (fuse map 'map 1 2 mapn mapnn)))

(: l (foldr (\ a l (. (.) (. a (. l ())))) ()) (:: 'list l))
; connectives answer one of their operands: && the first falsy one, || the first truthy one,
; else the last; each operand evaluates once
(:: '&& (\ l (: (and l) (? (two? (cup l)) (: y (nom 0) (list ': y (cap l) (list '? y (and (cup l)) y))) (cap l)) (? (two? l) (and l) 1))))
(:: '|| (\ l (: (or l) (? (two? (cup l)) (: y (nom 0) (list ': y (cap l) (list '? y y (or (cup l))))) (cap l)) (? (two? l) (or l) 0))))
; end weighting: the head argument moves to the tail, so the form a long body would have
; buried is read first. the expansion is opfixed, so a destructuring head lowers as under `:`
(:: ':- (\ a (. ': (cat (cup a) (. (cap a) ())))))
(:: '?- (\ a (. '? (cat (cup a) (. (cap a) ())))))
; @ carries a subject the other two lack, so @- moves the second argument, not the
; first: (x @- dflt p v ..) is (x @ p v .. dflt), and the subject stays where it reads.
; named by nom: read before the operator bytes are sealed, '@- is @ around -
(:: (nom "@-") (\ a (. '@ (. (cap a) (cat (cuup a) (. (caup a) ()))))))

; (pins t k v ..): pin each pair onto an existing tablet; an odd trailing operand is dropped
(:: 'pins (\ l (: (go t r) (? (two? (cup r)) (go (list pin t (cap r) (caup r)) (cuup r)) t)
                  (go (cap l) (cup l)))))

(: (** a b) (? (tray? b) (fpow a b) (b a))      ; a tray applied indexes, so its power is fpow's
   $ 1 ! nil?  (!= a b) (- 1 (= a b))                 ; a bit, or a tray's mask, flipped
   ; `nil?`, not glued `!`: a glued sigil factors through mono, bound further down
   (nelem x l) (nil? (elem x l)))

; lisp compatibility synonyms
(: seqx (\ l (. ': (foldr (\ l r (. '_ (. l r))) (list (last l)) (init l))))
   ifx (. '?) letx (. ':) lamx (. '\ )
   _ (:: ', seqx) _ (:: 'do seqx) _ (:: 'begin seqx) _ (:: 'progn seqx)
   _ (:: 'let letx)
   _ (:: 'cond ifx) _ (:: 'if ifx)
   _ (:: 'quote lamx) _ (:: 'lambda lamx))

; --- module: filesystem-free definition --------------------------------------
; (module 'nm form ..): open nm's layer -- the registered tablet on a reopen, a fresh one
; otherwise -- eval each form there, leave registers; answers the tablet. (module () ..) is
; a scratch layer, registered nowhere. each form compiles at its eval, after the open, so
; bindings defglob into the module layer and a macro form serves the next form, not its own.
(: _
 (: (mopen nm) (: r (? (nil? nm) () (peep (lib ()) nm ()))
                  F (? (tablet? r) r (: t (tablet 0) _ (pin t 0 (tablet 0)) t))
                  _ (pin F 31337 (. (stack ()) nm))
                  (setstack (. F (stack ()))))
    ; a list head is (name export..): every nom the body added and did not name is pulled off
    ; the tablet; what it held at the open stays (C rows, an earlier opening's exports).
    ; quote the list head: unquoted, an operator nom in it re-associates the list under opfix
    (mrun nm fs) (: n  (? (two? nm) (cap nm) nm)
                     xs (? (two? nm) (cup nm) ())
                     _  (mopen n)
                     F  (cap (stack ()))
                     ks (keys F)
                     _  (each fs (\ f (ev 'ev f)))
                     _  (? (two? xs)
                           (each (keys F) (\ k (? (nom? k) (? (elem k xs) 0 (elem k ks) 0 (pull F k 0)) 0)))
                           0)
                     (leave ()))
    ; quote the forms list whole, one element per form. 'x reads as (\ x), so unwrap one.
    (:: 'module (\ l (: h (cap l)
                        n (? (two? h) (? (== (cap h) '\) (caup h) h) h)
                        (list mrun (list '\ n) (list '\ (cup l))))))))

; --- reader operators: the operators tablet + the opfix factor pass ---------
(: operators (pins (tablet 0)
 0 (pins (tablet 0)                                 ; --- arity 0: glued. takes nothing from the form
 '< cap '> cup '+ net '* prod '| abs '- negate '/ reciprocal
 '% fraction '? bit '$ sat '! nil? '^ jot
 '# tally '~ conj)
 1 (tablet 0)                                       ; --- arity 1: a right operand and no left. no walk yet
 2 (pins (tablet 0)                                 ; --- arity 2: spaced. a left operand and a right
 '~ '(twin 99)                                      ; tightest, so a complex literal binds before any operator
 '/// 99                                           ; the rational, the twin's peer
 '** 70
 '* -60 '/ -60 '% -60 '// -60                       ; a negative band is left-handed
 '+ -50 '- -50
 '<< -47 '>> -47
 '& -46 '^ -45 '| -44                               ; bitwise, C's order
 '&& 31 '|| 30
 '. 25
 '$ 5 '\ 5)                                         ; weak apply and the lambda, one band: at equal band the
                                                    ; right hand yields, (map $ a \ f a) is (map (\ a (f a)))
 -1 (pins (tablet 0)                                ; --- arity -1: spaced, no bound. a left, then all of them
 '? 10 '@ 10 (nom "@-") 10                          ; every arm stays an operand; :- and ?- are prefix-only
                                                    ; @- by nom, as at its macro: read before the seal
 ': 3 ':= ':)                                       ; := is a bare nom, an alias of `:` and its band
 -2 (pins (tablet 0)                                ; --- arity -2: spaced, and it chains. a left and a right, but
 '= 40 '!= 40 '< 40 '<= 40 '> 40 '>= 40 '== 40 '!== 40)))          ; a same-band neighbour joins the run instead of nesting
 ; the spaced rows are noms, so a binding of the sigil is seen by the text that uses it. the
 ; glued lane holds values -- `<x` is the function `cap` -- so a local `cap` cannot re-aim it

; value -> the word the glued sigil means, and the walk that puts the words back through a
; factored form, for every reader of post-opfix source that wants noms
(: opnoms (pins (tablet 0)
   cap 'cap cup 'cup net 'net prod 'prod abs 'abs negate 'negate
   reciprocal 'reciprocal fraction 'fraction bit 'bit sat 'sat
   nil? 'nil? jot 'jot atom? 'atom? two? 'two? tally 'tally conj 'conj)
   (opnom v) (? (two? v) 0 (peep opnoms v 0))       ; a list is never a row; keep it off the hash
   (opword v) (: n (opnom v) (? n n v))             ; the word, or v untouched
   (unglue x) (? (nil? (two? x)) x
                 (. (: h (cap x) n (opnom h) (? n n (unglue h)))
                       (ungluet (cup x))))
   (ungluet l) (? (nil? (two? l)) l (. (unglue (cap l)) (ungluet (cup l))))
   _ (pin book 'opnom opnom)
   _ (pin book 'opword opword)
   (pin book 'unglue unglue))

;;; FIXME the code below is rather old and hoary and can probably be freshened up.
;;; remember we can't use operators or pattern matching yet here though.
;;; catalog all the op-* functions,
(: ; the lanes are the tablets in `operators`, not copies, so a `grip` write is seen here at once
   monadics (operators 0) dyadics (operators 2) naries (operators -1) chains (operators -2)
   (op-punc-byte c) (? (&& (<= 97 c) (<= c 122)) 0
                       (&& (<= 48 c) (<= c 57)) 0
                       (&& (<= 65 c) (<= c 90)) 0
                       (= c 95) 0
                       1)
   ; only an all-punct symbol can factor. the four ranges above run commonest-first
   (op-puncp x)
    (? (nom? x)
       (: s (string x)
          (? (string? s) ;;; FIXME string should *always* return a string, if !(string? (string x)) that's a bug
             (: n (tally s)
                (? (< 0 n)
                   ((: (go i) (? (< i n) (? (op-punc-byte (s i)) (go (+ 1 i)) 0) 1)) 0)
                   0))
             0)) ;;; FIXME dangling 0 clauses like these are bad end-weight coding and
       0) ;;; they may not even be semantically needed since ? fall-through returns ()

   ; a band is a signed charm: the magnitude is the level (higher binds tighter), the sign the
   ; hand, negative left. never 0: a tablet miss answers 0.
   (op-band? b) (&& (charm? b) (nil? (= 0 b)))   ; != is not a function yet
   (op-row nm b ar) (. nm (. (abs b) (. (? (< b 0) 1 0) ar)))       ; -> (name band hand . arity)
   ; an alias tail: (nom band) as a list, since `.` has no row yet up here; a pair reads too
   (op-tail v) (? (charm? (cup v)) (cup v) (&& (two? (cup v)) (charm? (caup v))) (caup v) 0)
   ; k's row in the spaced lane t of arity ar -> (name band hand . ar), or 0. a charm is the band;
   ; a nom is an alias, one hop, so none can cycle; a (nom band) pair is an alias with its own
   ; band, for a target that has no row to lend
   (op-lane k t ar)
    (: v (t k)
       (? (op-band? v) (op-row k v ar)
          (nom? v) (: b (t v) (? (op-band? b) (op-row v b ar) 0))
          (? (two? v) (nom? (cap v)) 0) (: b (op-tail v) (? (op-band? b) (op-row (cap v) b ar) 0))
          0))
   ; a nom in two spaced lanes reads as the first asked. arity 1 has no walk, so is never asked
   (op-ent k) (: d (op-lane k dyadics 2)
                 (? (two? d) d (: c (op-lane k chains -2) (? (two? c) c (op-lane k naries -1)))))
   (op-chain? k) (two? (op-lane k chains -2))
   ; a glued run factored against the monadic table -> the word list (outermost first), or ().
   ; right to left, longest first, so on "abc" rows `a` `bc` beat `ab` `c`; it backtracks, and
   ; test/uumono.l proves a run factors iff some split exists. an unfactorable one falls through
   ; to plain application. a hit is asked out of band against the miss answer -- truth would
   ; drop a word netting nothing
   ; generated by uu2src from test/uumono.l: do not edit
   mfg-mfac (\ hit n (mfg-mfgo hit n n ()))
   mfg-mfgo (\ hit f (: m0 f (mfg-mfgo/1 m0 hit 0 (\ j acc (. (== j 0) acc)))))
   mfg-mftry (\ hit sub j acc c (: m1 c (mfg-mftry/3 m1 j hit sub acc 0 (\ a (. 0 acc)))))
   mfg-mfgo/0 (\ hit ih j acc (? (== j 0) (. 1 acc) (mfg-mftry hit ih j acc j 0)))
   mfg-mfgo/1 (\ m0 hit m2 m3 (? (== m2 m0) m3 (mfg-mfgo/1 m0 hit (+ m2 1) (mfg-mfgo/0 hit m3))))
   mfg-mftry/2 (\ j hit sub acc ih a (? (? (> j a) (hit a j) 0) (: r (sub a ((.) (. a j) acc)) (? (cap r) r (ih (+ a 1)))) (ih (+ a 1))))
   mfg-mftry/3 (\ m1 j hit sub acc m4 m5 (? (== m4 m1) m5 (mfg-mftry/3 m1 j hit sub acc (+ m4 1) (mfg-mftry/2 j hit sub acc m5))))
   ; end of the generated rows
   (monofactor s) (: nm (string s)
                     (word a b) (monadics (intern (snip nm a b)))
                     r (mfg-mfac (\ a b (? (== () (word a b)) 0 1)) (tally nm))
                   (? (cap r) (map (\ p (word (cap p) (cup p))) (cup r)) ()))
; the walk. a pending-operator frame is (orig name need band . got) -- source symbol, resolved
; name, operands still wanted, captured band, operands so far reversed; out/pend = (out . pend).
; need 0 is filled with the fold deferred, so a later operator can steal the last operand (that
; deferral is right-associativity); -1 is that steal spent, growing a span; -2 is n-ary, never
; fills.
   (op-fr o nm nd g gt) (. o (. nm (. nd (. g gt))))
   (op-fro f) (cap f) (op-frn f) (caup f)
   (op-frd f) (cap (cuup f)) (op-frband f) (cap (cuuup f)) (op-frg f) (cup (cuuup f))
   ; a frame is only rebuilt with a new need + got
   (op-frw f nd g) (op-fr (op-fro f) (op-frn f) nd (op-frband f) g)
   ; wrap a chain of monadic words around a datum, outermost first
   (op-fin ch x) (? (two? ch) (. (cap ch) (. (op-fin (cup ch) x) ())) x)
   ; fold a collected span (out, reversed) into one operand: a lone datum stays itself, more
   ; become an application
   (op-span out) (? (two? (cup out)) (rev out) (cap out))
   ; the binders fold back through op-core, lowering as the prefix spelling does. a `:` chain is
   ; one scope: op-steal's nesting splices flat, so (a : 1 b : 2 (a + b)) is (: a 1 b 2 (a + b))
   (op-cl-splice fs)
    (? (atom? (cup fs))
       (: b (cap fs)
          (? (&& (two? b) (== (cap b) ':)) (cup b) fs))
       (. (cap fs) (op-cl-splice (cup fs))))
   ; a chain, arity -2: (a < b <= c) is (a < b) and (b <= c), a shared compound operand bound so
   ; it evaluates once, inside the conjunction so && still short-circuits. os is (a b op c op d ..):
   ; the head operator is the frame's name, later ones inline.
   (op-chn-rest pv r)                                        ; r = (op z op z ..), or a dangling op
    (? (atom? r) 0
       (: op (cap r)
          (? (atom? (cup r)) (. op (. pv ()))              ; a trailing operator: the curry law, per link
             (: z (caup r) v (? (atom? z) z (nom 0))
                e (. op (. pv (. v ()))) t (op-chn-rest v (cuup r))
                bd (? (two? t) (. '&& (. e (. t ()))) e)
                (? (== v z) bd (. ': (. v (. z (. bd ())))))))))
   ; a chain is its links' && alone: a scalar link answers 0 or 1, so the chain does
   (op-chn nm os)
    (: a (cap os) b (caup os) u (? (atom? a) a (nom 0)) v (? (atom? b) b (nom 0))
       e (. nm (. u (. v ()))) t (op-chn-rest v (cuup os))
       bd (? (two? t) (. '&& (. e (. t ()))) e)
       b2 (? (== v b) bd (. ': (. v (. b (. bd ())))))
       (? (== u a) b2 (. ': (. u (. a (. b2 ()))))))
   ; fold a frame with what it has: nothing collected gives the plain symbol, a shortfall the
   ; partial application. kind tests throughout the walk, never truth: (0) or ("") nets zero.
   ; an operator symbol as an operand is wrapped, (x), or the next pass reads it infix again
   (op-val o) (? (op-puncp o) (. o ()) o)
   (op-fold dn f) (? (atom? (op-frg f)) (op-fro f)
                  (: nm (op-frn f) os (rev (op-frg f))
                     (? (== nm '\) (op-core dn (. '\ os))
                        (== nm ':) (op-core dn (. ': (op-cl-splice os)))
                        (&& (two? (cup os)) (&& (two? (cuup os)) (op-chain? nm))) (op-chn nm os)
                        (. nm (map op-val os)))))
   ; deliver datum d -> (out' . pend'). a collecting frame takes it; a filled infix frame extends
   ; its right operand into a span: (a = b c) is (= a (b c)). need 0 = a lone datum, -1 = growing
   (op-del d out pend)
    (? (atom? pend) (. (. d out) pend)
       (: f (cap pend) nd (op-frd f)
          (? (= nd -2) (. out (. (op-frw f -2 (. d (op-frg f))) (cup pend)))  ; n-ary: a new operand, always
             (< 0 nd)  (. out (. (op-frw f (- nd 1) (. d (op-frg f))) (cup pend)))
             (: op (cap (op-frg f))                          ; the frame's right operand
                nx (? (= 0 nd) (. op (. d ()))
                      (cat op (. d ())))
                f2 (op-frw f -1 (. nx (cup (op-frg f))))
                (. out (. f2 (cup pend)))))))
   ; take a left operand for an incoming operator of band g and hand h -> (. (out' . pend')), or 0.
   ; at equal band the incomer's hand decides: right-handed steals, left-handed yields. at top
   ; level the whole leading span is taken: (a b = c) captures (a b), not just b. an n-ary frame
   ; holding only its scrutinee has none to give, which keeps (c ? a + b) reading (? c (+ a b)).
   (op-steal dn g h out pend)
    (? (two? pend)
       (: f (cap pend) nd (op-frd f)
          (? (< nd 1)
             (? (? h (<= g (op-frband f)) (< g (op-frband f)))
                (: r (op-del (op-fold dn f) out (cup pend)) (op-steal dn g h (cap r) (cup r)))
                (? (? (= nd -2) (atom? (cup (op-frg f))) 0) 0
                   (. (cap (op-frg f))
                         (. out (. (op-frw f (? (= nd -2) -2 1) (cup (op-frg f))) (cup pend))))))
             0))
       (two? out) (. (op-span out) (. () pend))
       0)
   ; fold every pending frame tighter than an incoming (g,h) -> (out . pend): op-steal's climb,
   ; split out so the chain join sees the frame it meets, as in (a < b + c < d)
   (op-climb dn g h out pend)
    (? (&& (two? pend) (&& (< (op-frd (cap pend)) 1)
                           (? h (<= g (op-frband (cap pend))) (< g (op-frband (cap pend))))))
       (: r (op-del (op-fold dn (cap pend)) out (cup pend)) (op-climb dn g h (cap r) (cup r))) (. out pend))
   ; drain at end of list: fold every pending frame innermost-out
   (op-drain dn out pend)
    (? (atom? pend) (rev out)
       (: r (op-del (op-fold dn (cap pend)) out (cup pend))
          (op-drain dn (cap r) (cup r))))
   (op-w dn l out pend)
    (? (atom? l) (op-drain dn out pend)
       (: e (cap l)
          (? (op-puncp e)
             ; an unrowed sigil takes the house band, and with no left operand still folds
             ; to the plain symbol
             (: en0 (op-ent e)
                en (? (two? en0) en0 (. e (. 95 (. 0 2))))   ; (e house right . arity 2)
                nm (cap en) gp (caup en) hd (cap (cuup en))
                ; fresh noms: this `:` is one scope, so rebinding out/pend here would make the
                ; op-climb call read its own later binding
                cl (op-climb dn gp hd out pend) ou (cap cl) pd (cup cl)
                st (op-steal dn gp hd ou pd)
                ; the join: a chainable sigil meeting a filled chainable frame at its own band
                ; pushes its nom into that frame's got and asks for one more, so the run stays
                ; flat. filled is need below 1, not need 0: (97 <= s 0 <= 122) grows a span, -1
                (? (&& (= -2 (cup (cuup en)))
                       (&& (two? pd)
                           (&& (< (op-frd (cap pd)) 1)
                               (&& (= gp (op-frband (cap pd))) (op-chain? (op-frn (cap pd)))))))
                    (op-w dn (cup l) ou (. (op-frw (cap pd) 1 (. nm (op-frg (cap pd)))) (cup pd)))
                   (two? st) (op-w dn (cup l) (caup st)
                            (. (op-fr e nm (? (= -1 (cup (cuup en))) -2 1) gp (. (cap st) ()))   ; -2 = n-ary: the row's lane, so an alias inherits it
                                  (cuup st)))
                   (: r (op-del e ou pd)     ; no left operand: the plain symbol
                      (op-w dn (cup l) (cap r) (cup r)))))
             (: r (op-del (op-core dn e) out pend)
                (op-w dn (cup l) (cap r) (cup r))))))
   ; a `:` binds, it does not apply: binders stay verbatim but for `_`, and only each pair's
   ; value and the trailing body factor. the pairing matches eval's.
   (op-colon dn fs)
    (? (atom? fs) fs
       (atom? (cup fs)) (. (op-core dn (cap fs)) ())        ; a lone form is the body
       (: r (op-dpb (cap fs))                             ; define-sugar binds a \ too: lower its patterns
          (. (cap r)
                (. (op-core dn (op-wrap (cup r) (caup fs))) ; the value: wrapped, then factored
                      (op-colon dn (cuup fs))))))
   ; a \ lambda: the args stay verbatim, only the body factors. (\ x) is quote, kept whole by op-core
   (op-lam dn fs)
    (? (atom? (cup fs)) (. (op-core dn (cap fs)) ())
       (. (cap fs) (op-lam dn (cup fs))))
   ; a param that is not a nom is a pattern: (\ [a b] x) is (\ v (@ v [a b] x)), v fresh. it
   ; emits the `@` symbol and stops; pat expands it at the reader's own compile.
   (op-wrap ws b) (? (atom? ws) b
                     (op-wrap (cup ws) (. (nom "@") (. (caap ws) (. (caup (cap ws))
                                                       (. b ()))))))
   ; a `_` binder binds nothing: it takes a fresh nom no body can spell, so a read of `_` misses
   (op-un p) (? (== p '_) (nom 0) p)
   (op-depat ol ws)
    (? (atom? (cup ol)) (. (op-wrap ws (cap ol)) ())          ; the body: wrapped outermost-last
       (: p (cap ol)
          (? (nom? p) (. (op-un p) (op-depat (cup ol) ws))
             (: v (nom 0) (. v (op-depat (cup ol) (. (. v (. p ())) ws)))))))
   ; the same over a param list with no body -> (params . wraps)
   (op-dp ol ws)
    (? (atom? ol) (. () ws)
       (: p (cap ol)
          (? (nom? p) (: r (op-dp (cup ol) ws) (. (. (op-un p) (cap r)) (cup r)))
             (: v (nom 0) r (op-dp (cup ol) (. (. v (. p ())) ws))
                (. (. v (cap r)) (cup r))))))
   ; a define-sugar binder is a lambda: (: (f [a b]) V ..) is (: (f v) (@ v [a b] V) ..).
   ; position 0 is the name, or the curried binder carrying it; every later position lowers.
   ; a curried binder's inner params come first, so its wraps go outside this level's.
   (op-dpb b)
    (? (atom? b) (. (op-un b) ())
       (: hr (op-dpb (cap b)) pr (op-dp (cup b) ())
          (. (. (cap hr) (cap pr)) (cat (cup pr) (cup hr)))))
   ; flatten a directly-nested lambda body -- (\ a (\ b B)) -> (\ a b B) -- so neither compiler
   ; builds the extra closure. shadowing stays nested: (\ x (\ x x)) must not merge.
   (op-mem? y l)      (? (atom? l) 0 (== y (cap l)) 1 (op-mem? y (cup l)))
   (op-disjoint? a b) (? (atom? b) 1 (op-mem? (cap b) a) 0 (op-disjoint? a (cup b)))
   (op-params ol)     (? (atom? (cup ol)) () (. (cap ol) (op-params (cup ol))))
   ; the inner lambda's patterns lower before the shadow check, so it compares noms:
   ; (\ [a b] (\ a x)) must not merge
   (op-flat-ol ol seen)                                      ; -> the flattened operand list, body left raw
    (? (atom? (cup ol))
       (: b (cap ol)
          (? (&& (two? b) (== (cap b) '\) (two? (cuup b)))  ; a real lambda, not quote
             (: ol2 (op-depat (cup b) ())
                (? (op-disjoint? seen (op-params ol2)) (op-flat-ol ol2 seen) ol))
             ol))
       (. (cap ol) (op-flat-ol (cup ol) (. (cap ol) seen))))
   ; the comma layer, the loosest grouping, above infix and `:`: (a, b c) -> (, a (b c)), the
   ; `,` macro; empty clauses drop. the symbol is interned, never written literally.
   (op-cm? l)   (? (atom? l) 0 (== (cap l) ',) 1 (op-cm? (cup l)))
   (op-take l)  (? (atom? l) () (== (cap l) ',) () (. (cap l) (op-take (cup l))))
   (op-drop l)  (? (atom? l) () (== (cap l) ',) (cup l) (op-drop (cup l)))
   (op-split l) (: c (op-take l) r (? (op-cm? l) (op-split (op-drop l)) ())
                   (? (two? c) (. c r) r))
   ; op-core: the factor pass. quote interiors stay verbatim, binding forms keep their binders,
   ; everything else walks. idempotent. has-top-op? gates the lone-operand splice: a bare
   ; list-of-one like ((mov r3 r12)) is data and stays wrapped.
   (has-top-op? x) (? (atom? x) 0 (op-puncp (cap x)) 1 (has-top-op? (cup x)))
   ; map in place: an unchanged list answers itself
   (op-mapi f x) (? (atom? x) x (: e (f (cap x)) r (op-mapi f (cup x)) (? (&& (== e (cap x)) (== r (cup x))) x (. e r))))
   ; dn: subtrees already factored, met by identity and kept whole
   (op-done? x dn) (? (atom? dn) 0 (== x (cap dn)) 1 (op-done? x (cup dn)))
   (op-core dn x)
    (? (atom? x) x
       (op-done? x dn) x
       (: h (cap x)
          (? (&& (== h '\) (atom? (cuup x))) x              ; (\) / (\ x): quote, verbatim
             (op-cm? (cup x))
              (: cs (op-split x)
                 (? (atom? cs) ()                            ; commas alone: nothing
                    (atom? (cup cs)) (op-core dn (cap cs))
                    (. (nom ",") (map (op-core dn) cs))))
             (== h '\) (. '\ (op-lam dn (op-flat-ol (op-depat (cup x) ()) ())))
             (== h ':) (. ': (op-colon dn (cup x)))
             ; the reader's glued run (mono (run d)): factor the run monadically around the
             ; factored datum; an unfactorable run is the plain application (run d)
             (&& (== h 'mono) (two? (cup x)) (two? (caup x)))
              (: p (caup x) r (cap p) d (op-core dn (caup p))
                 fs (? (nom? r) (monofactor r) 0)
                 (? (two? fs) (op-fin fs d) (. r (. d ()))))
             (nil? (has-top-op? x)) (op-mapi (op-core dn) x)
             (: res (op-w dn x 0 0)
                (? (&& (two? res) (atom? (cup res)) (two? (cap res))) (cap res) res))))) ; (a = b) -> (= a b), not ((= a b))
   (opfix x) (op-core () x)
   ; x factored where dn's subtrees, already factored, stand: a macro's expansion, whose
   ; operands came in factored, costs only its own cells
   (opfix-past x dn) (op-core dn x)

   ; the grip door: the one write into the operator table, and its only reach once the egg mops
   ; `operators`. (grip ar nm v) answers the row it replaced, so (grip ar nm (grip ar nm new))
   ; restores; () clears a row. a shape the lane refuses rolls back and scares; a lane with no
   ; key is refused. the glued lane accepts anything: a value there is the emitted head.
   (op-lane-ok? t ar nm) (? (= ar 0) 1 (two? (op-lane nm t ar)))
   (grip ar nm v)
    (: t (operators ar)
       (? (nil? (nom? nm)) (scare 'bad-grip nm)
          (nil? (tablet? t)) (scare 'bad-grip ar)
          (: old (peep t nm ())
             ; identity, never truth: a left-handed band is negative, and (nil? -60) is true
             (? (== () v) (: _ (pull t nm 0) old)
                (: _ (pin t nm v)
                   (? (op-lane-ok? t ar nm) old                      ; the lane's own read is the acceptor
                      (: _ (? (== () old) (pull t nm 0) (pin t nm old))
                         (scare 'bad-grip nm))))))))

   ; --- this `:` has a body, so the helpers above are local ------------------
   _ (pin book 'grip grip)
   _ (pin book 'opfix-past opfix-past)
   (pin book 'opfix opfix))
; sealed into g's hooks, so no later rebind of the name reaches the reader
(seal-hook 3 opfix)
(seal-hook 9 (\ p (opfix-past (cap p) (filter two? (cup p)))))
; the ops ev's jotin splices into a loop, as values: none a loop's body can shadow
(pin jotfuse 'ops [whole? (<) (+) (.) tally])

; --- text + sequence batteries ------------------------------------------------
; one copy of each, `sep` first so a partial application reads, and -1 for absent.
(: (fsub s sub i)                                       ; first index >= i of sub in s, or -1
    (? (string? s && string? sub) (subidx s sub i)
       (i + #sub > #s) -1 (snip s i (i + #sub) = sub) i (fsub s sub (i + 1)))

   (join sep l)    (? (atom? l) "" (atom? >l) <l                   ; one cats, not a + per piece
                      (cats (rev (foldl (a \ x \ x . sep . a) [<l] >l))))
   (split sep s)                                        ; always >= 1 piece; "" splits nowhere
    (: (go i) (: j (fsub s sep i)
                 (#sep = 0 || j < 0 ? [(snip s i #s)] (snip s i j . go (j + #sep))))
       (go 0))

)

; --- tray element-type inference + shape coercion (shared by `tuple` and `galaxy`).
; a-type answers a witness star of the highest tier present: `tray` reads the tier off a
; witness. a shape dimension may be any numeric and saturates to a nat.
(: ; the int tier is a question of magnitude, not of the numeral's box. whole? first: love
   ; orders across kinds, so a bare magnitude test would put a twin in the int tier
   (a-rank x) (? (gem? x) 1 (twin? x) 2 (whole? x && min-word <= x <= max-word) 0 3)
   (a-emax m x) (: k (a-rank x) (m < k ? k m))
   (a-type d) (: k (foldl a-emax 0 d) (? (k = 0) 0 (k = 1) 0.0 (k = 2) (twin 0 0) ()))
   (a-dim d) (two? d ? #d $d)
   (a-shape s) (two? s ? (map a-dim s) (list (a-dim s))))

;;; FIXME we new names for these. tuple isn't too bad but "hash" for the tablet constructor is wrong
; the read-back targets of the printed @(..) and {..}
(: (spread l) (tray (a-type l) (list (foldl (\ n _ (1 + n)) 0 l)) l))
(:: 'tuple (a \ (list 'spread ('list . a))))
; an odd trailing operand lands at key (): {5} is {() 5}
(: (hashtx a) (? (atom? a) '(tablet 0)
                 (atom? >a) (list 'pin (hashtx 0) () <a)
                 (list 'pin (hashtx >>a) <a <>a)))
(:: 'hash (a \ (hashtx a)))


; an object tray whose cells C does not take -- a tray, a coin, a twin: op k (C's enum vop) over
; the cells C paired, each the whole op, so a cell that is itself a tray goes round again.
; the bit ops never come (C refuses them on an object tray) and `=` stays in C
(seal-hook 8 (: ops [(+) (-) (*) (/) (%) (//) 0 0 0 0 0 max min (<) (<=) (>) (>=) (=)]
                (go f a b) (two? a ? (f <a <b . go f >a >b) ())
                (\ k as bs sh (tray () sh (go (ops k) as bs)))))

; recursive-value boxing for `:`, letrec* capture by location. a reference at-or-before its own
; binding is forward and indirects through a cell keyed by the binding site's nom, so a pre-fill
; read is a map miss, the missing condition. it emits nif values, not names, so the egg's mop
; cannot break it. 0 when nothing needs boxing, else (prs' . body').
; a cell with its outer binding's thunk at key 0; whether a name is bound in any book now
(: (cellnew f) (pin (tablet 0) 0 f)
   (glob? k) ((: (go m k s) (two? s && (peep <s k m == m ? (go m k >s) 1))) (tablet 0) k (stack ())))   ; m a fresh miss
(: (lambp x) (two? x && == '\ <x && two? >>x) ; \ with a param, not quote
   (dsug n d) (atom? n ? (n . d) (dsug <n ('\ . >n + list d)))
   (lp x) (: a >x (atom? >a ? (0 . <a) (init a . last a)))
   (ln bs) (? (atom? bs) () (atom? >bs) () (<(dsug <bs 0) . ln >>bs))
   ; w/wl: does x / binding-list bs reference symbol v? \ and : shadow, one-operand \ is quote,
   ; macros expand. u tracks lambda depth; dm counts only references not under a lambda.
   (w v x bnd u dm) (?
    (nom? x) (&& (dm ? !u 1) (x == v) !(elem v bnd))
    (atom? x) 0
    (: h <x (?
      (h == '\) (atom? >>x ? 0 (: r (lp x) (w v >r (<r + bnd) 1 dm)))
      (h == ':) (wl v >x (cat (ln >x) bnd) u dm)
      (: m (nom? h ? (macros h) 0) (m && !(elem h bnd) ? (w v (m >x) bnd u dm) (any (e \ w v e bnd u dm) x))))))
   (wl v bs bnd u dm) (?
    (atom? bs) 0
    (atom? >bs) (w v <bs bnd u dm)
    (: nd (dsug <bs <>bs) (w v >nd bnd u dm ? 1 (wl v >>bs bnd u dm))))
   ; a name wants a cell when something that runs before its slot is filled can read it: a read
   ; from a binding at or before it, or from anywhere the earlier bindings reach through the
   ; let's own names. a name bound once to a lambda holds it from the start and needs none; a
   ; name bound twice always has one, each row a pin. hoist: a lambda bound once that a value
   ; row at or before its row can reach moves to the top, order kept; answers the names it moves.
   ; both are test/uubox.l's model, laid by uu2src below: a name is its first row's number from
   ; 1, `_` 0; a row (name lambda? . reads), a read (name . under-a-lambda?)
   (bxin prs es) (: nm (map cap prs)
     ix ((: (go l i t) (atom? l ? t (go >l (i + 1) (peep t <l 0 ? t (pin t <l i))))) nm 1 (tablet 0))
     (num v) (v == '_ ? 0 (peep ix v 0))
     (zip ps rs) (atom? ps ? () ((num <<ps . (lambp ><ps ? 1 0) . map (d \ num <d . >d) ><rs) . zip >ps >rs))
     (zip prs es))
   (bxout v nm) (map (k \ nm (k - 1)) v)
   (boxset prs es) (bxout (bxg-bxsetf (bxin prs es)) (map cap prs))
   (hoist prs es) (bxout (bxg-bxhoistf (bxin prs es)) (map cap prs))
   ; generated by uu2src from test/uubox.l: do not edit
   bxg-bxsetf (\ rs (? (all (\ m0 (atom? (cup (cup m0)))) rs) (bxg-bxdup rs) (bxg-bxsetn rs)))
   bxg-bxhoistf (\ rs (? (all (\ m1 (atom? (cup (cup m1)))) rs) () (bxg-bxhoistm rs)))
   bxg-bxdup (\ rs (: nm (map cap rs) (filter (\ v (? (> 2 (bxg-lcount/0 v nm)) 0 1)) (rev (foldl bxg-bxuniq () nm)))))
   bxg-bxsetn (\ rs (: nm (map cap rs) (: ps (bxg-lkfst 'nat 0 (bxg-lidx/1 nm 1)) (: rc (bxg-bxreachgo2/2 (bxg-lgrow (bxg-lkcat 'nat (bxg-bxrdmap rs)) (bxg-bxlen rs)) ps rs () 1) (: fl (bxg-lkfst 'bool 0 (bxg-bxlammap rs)) (: fa (bxg-lkfst 'nat 0 (bxg-bxfqgo/5 bxg-bxokl rs 1)) (: fb (bxg-lkfst 'nat 0 (bxg-bxfqgo/5 bxg-bxokt rs 1)) (: cn (bxg-lkcnt nm) (: mr (bxg-lkmem rc) (filter (\ v (bxg-bxboxg cn ps mr v (fl v) (fa v) (fb v))) (rev (foldl bxg-bxuniq () nm))))))))))))
   bxg-bxhoistm (\ rs (bxg-bxhoistgo2/6 (bxg-lgrow (bxg-lkcat 'nat (bxg-bxrdmap rs)) (bxg-bxlen rs)) (bxg-lkcnt (map cap rs)) rs ()))
   bxg-list (\ A (. 'ty (. 'list ())))
   bxg-bxuniq (\ a v (? (? (== v 0) 1 (any (== v) a)) a ((.) v a)))
   bxg-lkfst (\ A d l (: t (foldl (\ t p (pin t (cap p) (cup p))) (bxg-tnew A) (rev l)) (\ k (peep t k d))))
   bxg-lgrow (\ nb k (: m3 k (bxg-lgrow/4 m3 nb 0 (\ s x s))))
   bxg-lkcat (\ A l (: t (foldl (\ t p (pin t (cap p) (+ (peep t (cap p) ()) (cup p)))) (bxg-tnew (bxg-list A)) l) (\ k (peep t k ()))))
   bxg-bxrdmap (\ rs (map (\ r (. (cap r) (map cap (cup (cup r))))) rs))
   bxg-bxlen (\ rs (+ (foldl (\ a r (+ a 1)) 0 rs) 1))
   bxg-bxlammap (\ rs (map (\ r (. (cap r) (cap (cup r)))) rs))
   bxg-bxokl (\ r d (? (? (cup d) 0 1) 1 (? (cap (cup r)) 0 1)))
   bxg-bxokt (\ r d 1)
   bxg-lkcnt (\ l (: t (foldl (\ t x (pin t x (+ (peep t x 0) 1))) (bxg-tnew 'nat) l) (\ k (peep t k 0))))
   bxg-lkmem (\ l (: t (foldl (\ t x (pin t x 1)) (bxg-tnew 'bool) l) (\ k (peep t k 0))))
   bxg-bxboxg (\ cn ps mr v a b c (? (? (> 2 (cn v)) 0 1) 1 (? (? a 0 1) (? (: m (? a b c) (? (? (== m 0) 0 1) (? (> m (ps v)) 0 1) 0)) 1 (mr v)) 0)))
   bxg-tnew (\ A (tablet 0))
   bxg-bxrowq (\ ok r i (map (\ d (. (cap d) i)) (filter (ok r) (cup (cup r)))))
   bxg-lcount/0 (\ x m5 (? (atom? m5) 0 (: m6 (bxg-lcount/0 x (cup m5)) (? (== x (cap m5)) (+ m6 1) m6))))
   bxg-lidx/1 (\ m7 (? (atom? m7) (\ i ()) (: m8 (bxg-lidx/1 (cup m7)) (\ i ((.) (. (cap m7) i) (m8 (+ i 1)))))))
   bxg-bxreachgo2/2 (\ ad ps m9 (? (atom? m9) (\ s i ()) (: m10 (bxg-bxreachgo2/2 ad ps (cup m9)) (\ s i (: rest (m10 (foldl ad s (map cap (cup (cup (cap m9))))) (+ i 1)) (? (? (== (ps (cap (cap m9))) i) (: m12 (cap (cap m9)) (any (== m12) s)) 0) ((.) (cap (cap m9)) rest) rest))))))
   bxg-lgrow/3 (\ nb ad s x (? (? (== x 0) 1 (any (== x) s)) s (foldl ad ((.) x s) (nb x))))
   bxg-lgrow/4 (\ m3 nb m15 m16 (? (== m15 m3) m16 (bxg-lgrow/4 m3 nb (+ m15 1) (bxg-lgrow/3 nb m16))))
   bxg-bxfqgo/5 (\ ok m17 (? (atom? m17) (\ i ()) (: m18 (bxg-bxfqgo/5 ok (cup m17)) (\ i (+ (bxg-bxrowq ok (cap m17) i) (m18 (+ i 1)))))))
   bxg-bxhoistgo2/6 (\ ad cn m19 (? (atom? m19) (\ s ()) (: m20 (bxg-bxhoistgo2/6 ad cn (cup m19)) (\ s (: rest (m20 (? (cap (cup (cap m19))) s (foldl ad s (map cap (cup (cup (cap m19))))))) (? (? (cap (cup (cap m19))) (? (== (cn (cap (cap m19))) 1) (: m22 (cap (cap m19)) (any (== m22) s)) 0) 0) ((.) (cap (cap m19)) rest) rest))))))
   ; end of the generated rows
   ; rows and their reads with the hoisted names' rows first, order kept
   (hoisted hs l) (atom? hs ? l (: (up p) (elem <p hs) (filter up l + filter (p \ !(up p)) l)))
   ; breads: the read graph boxset takes -- per def, every sibling name it reads, tagged with
   ; whether the read sat under a \ (u). macros expand, but a head this let binds is a variable.
   ; ev.l's census hands boxfix-es the same graph off its own walk.
   (breads prs) (: nm (map cap prs)
     (bref x bnd u acc) (?
      (nom? x) (elem x nm && !(elem x bnd) ? ((x . u) . acc) acc)
      (atom? x) acc
      (: h <x (?
        (h == '\) (atom? >>x ? acc (: r (lp x) (bref >r (<r + bnd) 1 acc)))
        (h == ':) (brefl >x (ln >x) bnd u acc)
        (: m (nom? h ? (macros h) 0)
           (m && !(elem h bnd) && !(elem h nm) ? (bref (m >x) bnd u acc)
              (foldl (a \ e \ bref e bnd u a) acc x))))))
     (brefl bs ns bnd u acc) (?
      (atom? bs) acc
      (atom? >bs) (bref <bs (ns + bnd) u acc)
      (: nd (dsug <bs <>bs) (brefl >>bs ns bnd u (bref >nd (ns + bnd) u acc))))
     (map (p \ <p . bref >p 0 0 ()) prs))
   (mkcs bx out) (map (v \ v . mint 0 . apo v out) bx)   ; a cell keyed and named by its old spelling
   ; a cell starts with the name's outer binding, a lexical one in out or a global bound now,
   ; read through a thunk at the cell's first read; with none it starts empty
   ; a cell starts as a thunk of its outer binding, read by its old spelling when it took a fresh one:
   ; the (fresh . old) pairs out carries beside its names
   (apo n out) (: p (assoc n (filter two? out)) (two? p ? >p n))
   (cellbinds cs out) (map (c \ (: o (apo <c out) (<>c . (elem o out || glob? o ? (list cellnew (list '\ (mint 0) o)) (list tablet 0))))) cs)
   ; the cell read boxfix emits: before the first pin, the outer binding, else `missing` with the
   ; binder's name. `sent` is closure-private, so no cell value poses as absence
   cellread (: sent (mint 0)
               (\ c nm (: v (peep c nm sent)
                          (v == sent ? (: f (peep c 0 sent) (f == sent ? (scare 'missing nm) (f 0))) v)))))

; boxfix-core: the rewrite, refs via sub/subl since c0 has no analysis-time redirect. answers
; (cells pairs.. . body), or () when nothing boxes or moves.
; the law: every row and the body see every row, so a read at or before its row's run is a
; cell's, missing until the pin. vis: the boxed let's names the read sees
(: (boxfix-core prs body es out fw) (: (rmc cs ns) (filter (p \ !(elem <p ns)) cs)
   ; bnd: the lexical binder set, seeded with the scope's own names, so a local is never a macro head.
   ; cs holds cells (v m . v) and renames (v . m)
   (sub cs x bnd vis) (?
    (nom? x) (: p (assoc x cs)
                (? (atom? p) x
                   (nom? >p) >p
                   (elem x vis) (list cellread <>p (list '\ >>p))
                   x))
    (atom? x) x
    (: h <x (?
      (h == '\) (atom? >>x ? x (: r (lp x) ('\ . <r + list (sub (rmc cs <r) >r (<r + bnd) vis))))
      (h == ':) (: rn (rens cs (ln >x) vis) bs (renb >x rn)
                   (': . subl (rn + cs) bs (ln bs) bnd vis))
      (: m (macros h) (m && !(elem h bnd) ? (sub cs (m >x) bnd vis) (map (e \ sub cs e bnd vis) x))))))
   ; an inner let rebinding a boxed name takes a fresh one: its own cell's outer would be the
   ; boxed one's current value, which its thunk cannot reach, so it reads as missing instead
   (rens cs ns vis) (foldl (a \ v \ (: p (assoc v cs)
                                     (two? p && two? >p && elem v vis && !(two? (assoc v a)) ? ((v . mint 0) . a) a)))
                           () ns)
   (renb bs rn) (? (atom? rn) bs (atom? bs) bs (atom? >bs) bs
                   (: nd (dsug <bs <>bs) p (assoc <nd rn)
                      ((two? p ? >p <nd) . >nd . renb >>bs rn)))
   ; an inner let by the same law: ns its names
   (subl cs bs ns bnd vis) (?
    (atom? bs) bs
    (atom? >bs) (list (sub (rmc cs ns) <bs (cat ns bnd) vis))
    (: nd (dsug <bs <>bs)
       (<nd . sub (rmc cs ns) >nd (cat ns bnd) vis . subl cs >>bs ns bnd vis)))
   ; fw: a global let's names a lambda row reads before their rows, each a cell made now, its
   ; row pinning it and defining the global off it. answers the binding list
   (gc ns0) (: cs (map (n \ n . (glob? n ? (: v (gbval n) (cellnew (_ \ v))) (tablet 0)) . n) fw)
     (one p) (: c (assoc <p cs)
               (? (lambp >p) [<p (sub cs >p ns0 fw)]
                  (two? c) ['_ (list pin <>c (list '\ <p) >p) <p (list cellread <>c (list '\ <p))]
                  [<p >p]))
     (catmap one prs))
   (two? fw ? (gc (map cap prs)) (: hs (hoist prs es) ps (hoisted hs prs) bx (boxset ps (hoisted hs es))
      (() == bx && atom? hs ? ()
       (: cs (mkcs bx out) ns0 (map cap prs)
          (one p) (: d (sub cs >p ns0 ns0)
                        (elem <p bx ?
                           (: c (assoc <p cs) ('_ . list pin <>c (list '\ >>c) d))
                           (cap p . d)))
          (cs . cellbinds cs out + map one ps . sub cs body ns0 ns0)))))))
; the flat-list adapters: a `:` binding list -> (the rewritten list . the cells laid), the input
; and () when nothing boxes. boxfix-es takes the read graph; boxfix walks for its own. ev.c
; calls "boxfix" off the book, so c0 compiles through it: it must exist before ev.l does.
(: (boxfix-es fs es out) (bodyless? fs ? (fs . ())
    (: pb (bpr fs) r (boxfix-core <pb >pb es out ())
       (two? r ? ((catmap (p \ list <p >p) <>r + list >>r) . <r) (fs . ()))))
   (bodyless? l) (? (atom? l) 1 (atom? >l) 0 (bodyless? >>l))
   (bpr fs) (atom? >fs ? (0 . <fs)
               (: r (bpr >>fs) ((dsug <fs <>fs . <r) . >r))))
; boxlet: a let's rows boxed on their own read graph
(: (boxlet fs b) <(boxfix-es fs (bodyless? fs ? () (breads <(bpr fs))) b))
; gbox: a global let, its lambda rows' reads of a name before its row boxed; a global read now
(: gbvm (mint 0)
   (gbval k) ((: (go s) (? (atom? s) () (: v (peep <s k gbvm) (v == gbvm ? (go >s) v)))) (stack ()))
   (gbox fs) (: prs <(bpr fs) ns (map cap prs) lams (map cap (filter (p \ lambp >p) prs)) rd (breads prs)
     fw (foldl (a \ i \ (? (lambp >(prs i))
                 (foldl (a \ r \ (: n <r (elem n (take i ns + lams) || elem n a ? a (a + [n])))) a >(rd i)) a))
               () ^#prs)
     (two? fw ? (boxfix-core prs () () () fw) fs)))
; prebox: the lets nested in a let's rows box first, so a cell's thunk of its outer binding is a
; free read. d is under a lambda, where a body-less let answers its last row, and out of one it
; binds globals and stays; l 1: x is a let's rows, 2: a form's operands
(: (pbody h v) (atom? h ? v (pbody <h (last v)))        ; a sugared head's body in its lambdas
   (prebox x b d l) (?
    (l == 2) (atom? x ? x (prebox <x b d 0 . prebox >x b d 2))
    l (? (atom? x) x
         (atom? >x) [(prebox <x b d 0)]
         (: nd (dsug <x <>x)                             ; a sugared head stays: it lowers its patterns
            (<x . pbody <x (prebox >nd b d 0) . prebox >>x b d 1)))
    (atom? x) x
    (<x == '\) (atom? >>x ? x (: r (lp x) ('\ . <r + [(prebox >r (<r + b) 1 0)])))
    (<x == ':) (: fs >x f0 (d && bodyless? fs ? (fs + [(last (ln fs))]) fs)
                  (': . boxlet (prebox f0 (ln f0 + b) d 1) b))
    (nom? <x && !(elem <x b) && macros <x) x              ; a macro form waits for c0, which boxes it in scope
    (prebox x b d 2)))
; lapart: a let's names that ns holds, each a fresh one, so every binder of a fresh name is its
; own: an inner binder of the same spelling takes another. answers (the let . (fresh . old) pairs),
; old what a let's read before its row of that fresh name wants: its cell's thunk reads it. a name
; inside a macro form or a pattern param, whose binders apsp cannot see, stays, and so does _, the
; name boxfix's own rows take
(: (apsp x n m t) (?
    (atom? x) (x == n ? m x)
    (<x == '\) (atom? >>x ? x                                    ; a quote
                 (: r (lp x) (elem n <r ? (: m2 (mint 0) ('\ . map (p \ p == n ? m2 p) <r + [(apsp >r n m2 t)]))
                                       ('\ . <r + [(apsp >r n m t)]))))
    (<x == ':) (elem n (ln >x) ? (: m2 (mint 0) _ (pin t 0 ((m2 . m) . t 0)) (': . apspl >x n m2 t))
                                 (': . apspl >x n m t))
    (map (e \ apsp e n m t) x))
   ; a let's rows, define-sugar laid out, so a row's params are a lambda's
   (apspl bs n m t) (? (atom? bs) bs
                       (atom? >bs) [(apsp <bs n m t)]
                       (: nd (dsug <bs <>bs) ((<nd == n ? m <nd) . apsp >nd n m t . apspl >>bs n m t)))
   (apocc n x) (? (two? x) (apocc n <x || apocc n >x) (x == n))
   (apname? x) (nom? x || mint? x)
   (apblind n x) (? (atom? x) 0
                    (<x == '\) (atom? >>x ? 0 (: r (lp x) (!(all apname? <r) && apocc n <r || apblind n >r)))
                    (<x == ':) (any (e \ apblind n e) >x)
                    (nom? <x && macros <x) (apocc n x)
                    (any (e \ apblind n e) x))
   (lapart fs ns) (: t (pin (tablet 0) 0 ())
                     f (foldl (bs \ n \ (: m (mint 0) _ (pin t 0 ((m . n) . t 0)) (apspl bs n m t))) fs
                              (filter (n \ n != '_ && elem n ns && !(any (e \ apblind n e) fs)) (apuniq (ln fs))))
                     (f . t 0))
   (apuniq l) (foldl (a \ x \ (elem x a ? a (a + [x]))) () l))
; c0's door: out the names an enclosing binder holds, d under a lambda. c0 rebuilds a let's lambda
; from its imports by name, so under a lambda a let's name that shadows one goes apart first
(: (boxfix fs out d) (: r (d ? (lapart fs out) (fs . ())) f1 <r o (>r + out) x (prebox f1 (ln f1 + o) d 1)
                        (!d && bodyless? x ? (gbox x) (boxlet x o))))

; pat -- @ : pattern matching, one macro and no special form. laws in test/pat.l.
;
; (@ x pat body .. else) reads like `?` with a shape where the test goes: the first pattern
; that fits x runs its body with the pattern's noms bound, an odd trailing operand is the
; else, and no match with no else is the zero point. spaced `@` is infix at `?`'s band,
; n-ary like it: (x @ p b .. else); glued @( is the tray sigil.
; a pattern in a \ param or a define-sugar binder is opfix's (op-depat, op-dpb above).
;
; a pattern is its constructor, read backwards: the same text that builds a value matches it.
; opfix runs before macros, so the walk sees core forms. a nom binds, `_` swallows, any other
; atom matches itself, and a form's head is its destructuring tag:
;   (a b c)                an untagged form: a chain of exactly three, ('lam x b) fits (lam x b)
;   [a b]  (list a b)      a chain of exactly two
;   (a . t)  (. a t)       the cons: head a, tail t, and it chains. [a b . t] is
;                          (. (list a b) t) -- a head that is the two-chain (a b).
;   ([a b] + t)            a split: the leading run, then t over what is left. the left side
;                          must be a bracket -- its length picks the split point -- and it
;                          needs its own parens inside @'s operands, like any infix.
;   ("v" + t)              a string split, when a string literal is among the pieces (the
;   (k + "=" + v)          string split below). (s + "") fits any string
;   'a  (\ a)              the literal a, never a binding
;   {'f x}  (hash 'f x)    a map carrying key 'f -- the key an expression, the value a
;                          pattern, matched by subset
;   @(a b)  (tuple a b)    a tray of exactly two
;   (pat && g)             a guard, left to right: pat must fit and g must hold, and it
;                          chains: (c && 0 < c && c < 10)
;   (? g pat)              the guard the other way round; (&& ..) lowers to exactly this
;   (? g)                  the guard alone -- fits anything g holds for
;   (p1 || p2)             alternatives: either shape fits. the single & and | are no tags
;   (v @ pat)              the as-pattern, and the only and-pattern: both sides patterns.
;                          spaced: glued v@pat is one nom
;   ^x  (jot x)            the pin: x is read from outside and the value must equal it
;   () or []               the empty list, exactly
; a map key is read for presence, not truth: a pinned () matches, an absent key does not.
; a head naming no tag means the plain form it looks like.
;
; the guard is the one pattern read for truth, not shape, so it needs a tag: (two? x) is
; also a fine untagged pattern. g binds nothing and sees every nom the arm binds: guards run
; at the end of the conjunction, in source order, after the structural tests, so a guard's
; position does not short-circuit any earlier.
;
; a repeated nom matches non-linearly: [a a] fits a pair of equals and nothing else.
;
; the expansion is plain core: ((\ v (? test bound-body .. else)) x), each bound body a
; lambda over the pattern's noms applied to the accessor forms, read in the outer scope, so
; a pattern nom may wear the name of an accessor its own test needs.
(: gone (mint 0)                 ; absence out of band: no stored value poses as a fresh mint
   rtag (mint 0)                 ; heads a string split's run of anchors
   (lit d) ['\ d]               ; d, as the code that answers d
   ; a quoted literal is compared with `=`, nom or not: numeric across kinds, 5 matches 5.0
   (weq d v) [[(=) (lit d) v]]
   wnil [() () ()]
   (wts ts) [ts () ()]
   (wgd g) [() () [g]]
   (wcat x y) [(<x + <y) (<>x + <>y) (<>>x + <>>y)]

   ; `&&` is the guard, left to right: (p && g ..) is (? g .. p). a chain arrives nested,
   ; (&& p (&& a b)), and the inner `&&` is never a guard on its own: flatten it
   (gand? x) (two? x && == <x '&&)
   (gchain as) (? (atom? >as) as
                  (gand? <>as) (<as . gchain ><>as)
                  as)
   (gwrap p gs) (two? gs ? ['? <gs (gwrap p >gs)] p)   ; nested, so `arms` still distributes
   (gnorm p) (: fl (gchain >p) (gwrap <fl >fl))

   ; (pw p v) -- one walk, three answers: the tests over the access form v, the
   ; (nom access) pairs its body binds, and the guards, which are neither.
   ; a test's head goes in as the function itself, so a row of the same name cannot catch it
   (pw p v)
     (? (nom? p) (p = '_ ? wnil [() [[p v]] ()])
        (p == ()) (wts [[(=) () v]])                        ; () is the empty list, and asks for it
        (atom? p) (wts [[(=) p v]])
        (: h (opword <p) as >p                     ; opfix's glued heads are values; opword names them
           (? (h = '?) (? (atom? as) (wlist p v)           ; a guard: (? g1 .. gn pat), or (? g)
                          (atom? >as) (wgd <as)
                          (wq as v))
              (h = '&&) (pw (gnorm p) v)
              ; the and-pattern: both sides read the same value, so the walks concatenate,
              ; and ([a _] @ [_ a]) fits a pair of equals
              (h = '@) (foldl wcat wnil (map (q \ pw q v) as))
              ; the pin, ^x: an equality against x read from outside, one operand only
              (h = 'jot && 1 = #as) (wts [[(=) <as v]])
              ; alternatives, anywhere: one test, the branches ||ed, each owning its equalities
              ; and guards. a nom is read from whichever branch matched, () where none binds it
              (h = '||)
              (: ws (map (q \ pw q v) as)
                 ds (map (w \ dedup <>w ()) ws)
                 ts (map (e \ two? e && two? >e ? (: w <e d <>e (pand (<w + <d + map (bind <>d) <>>w)))) (zip ws ds))
                 bss (map caup ds)
                 uni (foldl (u \ g \ adds u (map cap g)) () bss)
                 [[('|| . ts)] (map (n \ [n (across n bss ts)]) uni) ()])
              (h = '\) (two? >as ? (wlist p v) (wts (weq <as v)))      ; (\ x b) is a lambda, a form
              (h = 'list) (wlist as v)
              (h = '.) (2 = #as ?                         ; the cons tag
                                        (wcat (wts [[two? v]])
                                              (wcat (pw <as [cap v]) (pw <>as [cup v])))
                                        (wlist p v))
              ; a text hole, (weave (list "x" (v) "y")), is the + chain of its pieces: a hole is a
              ; singleton round its sub-pattern. holes side by side, nothing to cut between them,
              ; are each as short as can be: all but the last of the run take ""
              (weave? p)
               (: sq (holerun (splat p))
                  ps <sq
                  (wcat (foldl wcat wnil (map (q \ pw q "") <>sq))
                        (? (atom? ps) (pw "" v)
                           (atom? >ps) (pw <ps v)
                           (pw (foldr (\ q t ['+ q t]) (last ps) (init ps)) v))))
              (h = '+) (2 != #as ? (wlist p v)      ; a split: the left run, then the rest
                          (: l <as t <>as ps (splat p)
                             (? (wstr? ps) (wstr ps v)          ; a string literal among the pieces
                                (two? l ? (<l = 'list) ()) (wrest >l t v)
                                ; `+` is left-handed: ([a b] + [c] + t) re-associates right
                                (two? l ? (<l = '+) ()) (pw ['+ <>l ['+ <>>l t]] v)
                                (wlist p v))))
              (h = 'hash) (wcat (wts [[tablet? v]]) (wkv as v))
              (h = 'tuple) (wcat (wts [[tray? v] [(=) #as [tally v]]])
                                 (widx as v 0))
              (wlist p v))))                               ; untagged: the form's own shape, exact
   (wq as v) (two? >as ? (wcat (wgd <as) (wq >as v)) (pw <as v))   ; guards, then the shape
   ; [the pieces kept, the holes that take ""]: a free piece followed by a free piece goes
   (holerun ps) (? (atom? ps) [() ()]
                   (: r (holerun >ps)
                      (two? >ps && !(anchor? <ps) && !(anchor? <>ps) ? [<r (<ps . <>r)] [(<ps . <r) <>r])))
   ; a nom's access across an alternative: the first branch that matches supplies every nom,
   ; and one it does not bind reads ()
   (across n bss ts) (atom? bss ? (lit ())
                      (: e (assoc n <bss)
                         ['? <ts (atom? e ? (lit ()) <>e) (across n >bss >ts)]))
   ; a pattern longer than its value must never reach a `cap`, so the run is claimed before it
   ; is read: `two?` on the head, then one `long?` for the rest. the head's test stays separate:
   ; the decision tree hoists it, and the tag compare must come before the arity walk.
   (warity k v) (k = 1 ? [[two? v]] [[long? k v]])
   (wrun ps v end)
     (atom? ps ? (end v)
      (: n #ps
       (wcat (wcat (wts [[two? v]]) (pw <ps [cap v]))
             (n = 1 ? (end [cup v])
              (wcat (wts (warity (n - 1) [cup v])) (wskip >ps [cup v] end))))))
   (wskip ps v end) (atom? ps ? (end v) (wcat (pw <ps [cap v]) (wskip >ps [cup v] end)))
   (wlist as v) (wrun as v (r \ wts [[(=) () r]]))
   (wrest ps t v) (wrun ps v (pw t))

   ; --- the string split -------------------------------------------------------
   ; a + chain with a string literal among its pieces cuts a string. a literal or a pin ^x is
   ; an anchor, standing exactly there; every other piece is free and takes what the anchors
   ; leave. anchors are laid from both ends first; between two free pieces the anchors are one
   ; needle, found at its first occurrence, so each free piece is as short as it can be.
   ; a text hole's pieces join the chain it sits in: (k && 0 < #k) + " \(v)" cuts at the " "
   (splat p) (? (two? p && <p = '+ && 2 = #>p) (splat <>p + splat <>>p)
                (weave? p) (catmap (q \ splat (two? q && atom? >q ? <q q)) (filter (q \ q != "") ><>p))
                [p])
   (weave? p) (two? p && <p = 'weave && 1 = #>p && two? <>p && <<>p = 'list)
   (wpin? q) (two? q ? (opword <q = 'jot ? (1 = #>q)))
   (anchor? q) (string? q || wpin? q)
   (atext q) (string? q ? q <>q)
   (alen q) (string? q ? #q [tally <>q])
   (padd a b) (? (charm? a && charm? b) (a + b) (b == 0) a (a == 0) b [(+) a b])
   (psub a b) (? (charm? a && charm? b) (a - b) (b == 0) a [(-) a b])
   (acat a b) (string? a && string? b ? (a + b) [(+) a b])
   ; the pieces, a run of anchors gathered under rtag
   (aruns ps) (? (atom? ps) ()
                 (anchor? <ps) (: r (aruns >ps)
                                  (run? <r ? ((rtag . <ps . ><r) . >r) ([rtag <ps] . r)))
                 (<ps . aruns >ps))
   (run? x) (two? x ? (<x == rtag))
   (rlen r) (foldl (\ n q (padd n (alen q))) 0 r)
   ; a run's tests, one per anchor, laid from pos forwards or back from end. a literal anchor
   ; is sits?, in place; a pin's text is read at match time, so it snips. the nif goes in as
   ; the head's value, not quoted: ev inlines a value head at its arity
   (lfwd r pos v) (atom? r ? () (: e (padd pos (alen <r))
                                   ((string? <r ? [sits? v pos <r] [(=) (atext <r) [snip v pos e]]) . lfwd >r e v)))
   (lbck r end v) (lfwd r (psub end (rlen r)) v)
   (meet? rs) (two? >rs ? (!(run? <rs) && !(run? <>rs) ? 1 (meet? >rs)))
   ; a literal among the pieces, no bracket, and no two free pieces side by side: anything
   ; else is the list split, since @ refuses no pattern
   (wstr? ps) (any string? ps && !(any (q \ two? q && (<q = 'list)) ps) && !(meet? (aruns ps)))
   (wstr ps v)
     (: rs (aruns ps)
        ; the left run, the right run, and between them free pieces and needles, alternating
        lr (run? <rs ? ><rs ())
        m0 (run? <rs ? >rs rs)
        rr (two? m0 ? (run? (last m0) ? >(last m0)))
        mid (two? rr ? (init m0) m0)
        lo (rlen lr)
        hi (psub [tally v] (rlen rr))
        pre ([[string? v]] + map (q \ [string? <>q]) (filter wpin? ps)
             + lfwd lr 0 v + lbck rr [tally v] v
             + [(two? mid ? [(<=) lo hi] [(=) lo hi])])
        ; a free piece's text: the whole value when nothing is cut off it
        (part a b) (a == 0 ? (same? b [tally v] ? v [snip v a b]) [snip v a b])
        ; each needle is sought from where the free piece before it starts
        (cut ms cur)
          (atom? >ms ? (pw <ms (part cur hi))
             (: rn ><>ms n (foldl acat "" (map atext rn))
                at [subidx v n cur] e (padd at (rlen rn))     ; v and the needle are strings by now
                (wcat (wts [[(<=) 0 at] [(<=) e hi]])
                      (wcat (pw <ms [snip v cur at]) (cut >>ms e)))))
        (wcat (wts pre) (two? mid ? (cut mid lo) wnil)))
   (wkv as v) (atom? >as ? wnil
               (: g [peep v <as (lit gone)]
                (wcat (wcat (wts [[nil? [(=) (lit gone) g]]]) (pw <>as g))
                      (wkv >>as v))))
   (widx as v i) (atom? as ? wnil (wcat (pw <as [peep v i ()]) (widx >as v (i + 1))))

   ; the non-linear pass: a nom already sighted becomes an `=` against the access
   ; form that first bound it, and drops out of the binder list.
   (dedup bs seen)
    (atom? bs ? wnil
     (: b <bs e (assoc <b seen)
      (wcat (atom? e ? [() [b] ()] (wts [[(=) <>e <>b]]))
       (dedup >bs (atom? e ? (b . seen) seen)))))

   (pand ts) (? (atom? ts) 1 (atom? >ts) <ts  ('&& . ts))

   ; the wrapper is ev's to remove: its read-once refinement inlines a nom read once
   (bind bs body) (atom? bs ? body (('\ . map cap bs + [body]) . map caup bs))

   ; --- the decision dag --------------------------------------------------------
   ; a clause is [tests body guards]. the first live clause's next test is asked once and every
   ; clause hears the answer: yes drops it from those that ask it and drops those it rules out,
   ; no drops those that need it. a test is asked only where its clause's earlier tests held, so
   ; its accessors are safe; guards are never shared. a clause the test leaves alone rides both
   ; answers, so each residual takes the smaller of its dag and its flat chain, under a fuel cap.
   ; test/uupat.l proves the dag answers what the flat chain does, and pdex what it rules out
   (same? a b) (? (two? a) (two? b ? (same? <a <b ? (same? >a >b)))
                  (two? b) ()
                  (a == b))
   ; a size in lowered nodes: each && operand past the first lowers to a let and a ?, (: b t (? b R b))
   (cost x) (atom? x ? 1 (foldl (\ n e (n + cost e)) (<x = '&& ? (4 * #>x - 3) 1) x))
   ; what pdex reads: x = 'a or x = () (eqk?), two? x (two1?), and each one's subject
   (kon? c) (c == () || two? c && <c = '\ && two? >c && atom? >>c && nom? <>c)
   (eqk? t) (two? t && <t == (=) && two? >t && kon? <>t && two? >>t && atom? >>>t)
   (two1? t) (two? t && <t == two? && two? >t && atom? >>t)
   (sbj t) (eqk? t ? <>>t <>t)
   ; generated by uu2src from test/uupat.l: do not edit
   pdg-pdtree (\ me mb mg mt mf ex ct cb gn gs ce fu cs (pdg-pddag me mb mg mt mf ex ct cb gn gs ce (pdg-pdmeas/3 cs) fu cs))
   pdg-pdex (\ ek tw ss sk t u (? (ek t) (? (ek u) (? (ss t u) (? (sk t u) 0 1) 0) (? (tw u) (ss t u) 0)) (? (tw t) (? (ek u) (ss u t) 0) 0)))
   pdg-pddag (\ me mb mg mt mf ex ct cb gn gs ce n (: m0 n (pdg-pddag/2 m0 me mb mg mt mf ex ct cb gn gs ce 0 (\ fu cs (pdg-pddag/0 me ce fu mf cs ct cb gn gs cs)))))
   pdg-pdstep (\ me mb mg mt mf ex ct cb gn gs ce ih fu cs (pdg-pdstep/5 me ce fu mf cs ct cb gn gs ih mg mb ex mt cs))
   pdg-pdflc (\ ct cb gn gs ce cs (+ 2 (pdg-pdflc/6 ce gn ct gs cb cs)))
   pdg-pdand (\ n s (: m1 n (? (== m1 0) 1 ((\ m r (: m2 m (? (== m2 0) s ((\ p r2 (+ (+ m (+ m (+ m m))) (+ 2 s))) (- m2 1) 0)))) (- m1 1) 0))))
   pdg-pdyes (\ ex t cs (pdg-pdyes/8 t ex cs))
   pdg-pdno (\ t cs (filter (\ d (? (any (== t) (cup d)) 0 1)) cs))
   pdg-pddag/0 (\ me ce fu mf cs ct cb gn gs m4 (? (atom? m4) (. me (. ce fu)) (. (mf cs) (. (pdg-pdflc ct cb gn gs ce cs) fu))))
   pdg-pddag/2 (\ m0 me mb mg mt mf ex ct cb gn gs ce m5 m6 (? (== m5 m0) m6 (pdg-pddag/2 m0 me mb mg mt mf ex ct cb gn gs ce (+ m5 1) (pdg-pdstep me mb mg mt mf ex ct cb gn gs ce m6))))
   pdg-pdmeas/3 (\ m7 (? (atom? m7) 0 (+ (+ (pdg-llen/7 (cup (cap m7))) (pdg-pdmeas/3 (cup m7))) 1)))
   pdg-pdstep/4 (\ gn m8 ih f mg gs cb mb ex cs ct ce mf mt m9 (? (atom? m9) (? (> (gn (cap (cap m8))) 0) (: r (ih f (cup m8)) (. (mg (cap (cap m8)) (cap r)) (. (+ (+ 2 (pdg-pdand (gn (cap (cap m8))) (gs (cap (cap m8))))) (+ (cb (cap (cap m8))) (cap (cup r)))) (cup (cup r))))) (. (mb (cap (cap m8))) (. (cb (cap (cap m8))) f))) (: ry (ih f (pdg-pdyes ex (cap m9) cs)) (: rn (ih (cup (cup ry)) (pdg-pdno (cap m9) cs)) (: dg (+ (+ 2 (ct (cap m9))) (+ (cap (cup ry)) (cap (cup rn)))) (: fl (pdg-pdflc ct cb gn gs ce cs) (? (> dg fl) (. (mf cs) (. fl (cup (cup rn)))) (. (mt (cap m9) (cap ry) (cap rn)) (. dg (cup (cup rn)))))))))))
   pdg-pdstep/5 (\ me ce fu mf cs ct cb gn gs ih mg mb ex mt m8 (? (atom? m8) (. me (. ce fu)) (: m10 fu (? (== m10 0) (. (mf cs) (. (pdg-pdflc ct cb gn gs ce cs) 0)) ((\ f ih3 (pdg-pdstep/4 gn m8 ih f mg gs cb mb ex cs ct ce mf mt (cup (cap m8)))) (- m10 1) 0)))))
   pdg-pdflc/6 (\ ce gn ct gs cb m11 (? (atom? m11) ce (+ (+ (pdg-pdand (+ (pdg-llen/7 (cup (cap m11))) (gn (cap (cap m11)))) (+ (pdg-pdsum/9 ct (cup (cap m11))) (gs (cap (cap m11))))) (cb (cap (cap m11)))) (pdg-pdflc/6 ce gn ct gs cb (cup m11)))))
   pdg-llen/7 (\ m12 (? (atom? m12) 0 (+ (pdg-llen/7 (cup m12)) 1)))
   pdg-pdyes/8 (\ t ex m13 (? (atom? m13) () (: m14 (pdg-pdyes/8 t ex (cup m13)) (? (any (== t) (cup (cap m13))) ((.) (. (cap (cap m13)) (filter (\ x (? (== x t) 0 1)) (cup (cap m13)))) m14) (? (any (ex t) (cup (cap m13))) m14 ((.) (cap m13) m14))))))
   pdg-pdsum/9 (\ ct m16 (? (atom? m16) 0 (+ (ct (cap m16)) (pdg-pdsum/9 ct (cup m16)))))
   ; end of the generated rows
   ; the dag over numbers: a test is its first same? among those met, a clause [k tests], and
   ; the builders lay the forms
   (tree cs els)
     (: C (foldl (\ t k (pin t k (cs k))) {} ^#cs)
        U (rev (foldl (\ u c (foldl (\ v t (any (same? t) v ? v (t . v))) u <c)) () cs))
        T (foldl (\ t i (pin t i (U i))) {} ^#U)
        (id t) ((: (go i) (same? t (T i) ? i (go (i + 1))) go) 0)
        (gds k) (: g (C k 2) (two? g ? g ()))
        (mg k r) ['? (pand (gds k)) (C k 1) r]
        (mt i y n) ['? (T i) y n]
        (mf ds) ('? . catmap (d \ [(pand (map T >d + gds <d)) (C <d 1)]) ds + [els])
        (ek i) (eqk? (T i) ? 1 0)
        (tw i) (two1? (T i) ? 1 0)
        (ss i j) (same? (sbj (T i)) (sbj (T j)) ? 1 0)
        (sk i j) (same? <>(T i) <>(T j) ? 1 0)
        (ex i j) (pdg-pdex ek tw ss sk i j)
        (gs k) (foldl (\ n g (n + cost g)) 0 (gds k))
        r (pdg-pdtree els (k \ C k 1) mg mt mf ex (i \ cost (T i)) (k \ cost (C k 1)) (k \ #(gds k)) gs (cost els)
                      4000 (map (k \ (k . map id <(C k))) ^#cs))
      <r)
   ; --- alternatives ----------------------------------------------------------
   ; (p1 || p2), or `|`, fits when either does. a nom sits somewhere else in every branch, so one
   ; access cannot serve two shapes. two lanes, both first-branch-wins: at the top of an arm, one
   ; clause per branch sharing the body; nested, one clause, the branches `||`ed (pw above). the
   ; body binds the union, a nom this branch did not bind to (), so it cannot reach whatever wears
   ; that name outside. a guard wrapping an alternative belongs to every branch, asked once per branch.
   (arms p) (atom? p ? [[p ()]]
               (: h <p as >p
                  (? (h = '||) (catmap arms as)
                     (h = '&&) (arms (gnorm p))
                     (h = '? && 2 = #as)
                       (map (b \ [<b (<as . <>b)]) (arms <>as))
                     [[p ()]])))
   (wgds w gs) (foldl (\ x g (wcat x (wgd g))) w gs)
   (adds u ns) (u + filter (n \ !(elem n u)) ns)    ; u, then what it did not have
   _ (:: '@ (\ a
       (: v (nom 0)
          ; the clause a walk answers: its tests, its non-linear equalities, its guards, and a
          ; body bound over `uni`, whatever this branch did not bind reading ()
          (clofu w uni b)
            (: d (dedup <>w ())
               dd <>d
               mf (n \ [n (lit ())])
               ff (n \ !(assoc n dd))
               bs (dd + map mf (filter ff uni))
               gs (map (bind bs) <>>w)
               [(<w + <d) (bind bs b) gs])
          (clof w b) (clofu w () b)
          (arm p b)                                    ; the clauses one arm answers for
            (: qs (arms p)
               (? (atom? >qs) [(clof (pw p v) b)]   ; one branch: pw takes any guard itself
                  (: ws (map (q \ wgds (pw <q v) <>q) qs)
                     (? (all (atom? * caup) ws) [(clof (pw p v) b)]   ; none binds: pw's one test
                        (: uni (foldl (\ u w (adds u (map cap <>(dedup <>w ())))) () ws)
                           (map (w \ clofu w uni b) ws))))))
          (cls r) (? (atom? r) [() ()]              ; no clause and no else: the zero point
                     (atom? >r) [() <r]             ; the odd tail is the else
                     (: rest (cls >>r)
                        [(arm <r <>r + <rest) <>rest]))
          cl (cls >a)
          [['\ v (tree <cl <>cl)] <a])))
   ())
