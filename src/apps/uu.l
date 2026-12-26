; uu -- MLTT with the UniMath Preamble's seven inductives (empty unit bool coprod nat paths
; total2), bidirectional checking, NbE conversion (de bruijn levels as fresh vars, sigma- and
; pi-eta), cumulative universes, each definition polymorphic in its own. an axiom is a book
; entry with a type and no value.
; names follow UniMath.
;
; terms are quoted lists: UU nat bool unit empty zero tt true false <fixnum>
;   (pi x A B) (lam x b) (total2 x A B) (tpair a b) (pr1 w) (pr2 w) (succ n)
;   (coprod A B) (ii1 a) (ii2 b) (paths a a b) (idpath a) (the T t)
;   (nat_rect P z s n) (bool_rect P t f b) (unit_rect P u x)
;   (coprod_rect P f g v) (empty_rect P e) (paths_rect P pr e)
;   (let x a b) -- definitional: x binds the value of a, transparent to conv
; and any other list is an application spine. (f) == f here too.
; the defn/defq/axm macros live in this module's macro table.

; --- the kernel: values, evaluation, conversion, checking ---
(module '(uu axm bridge capp chk conv defcx defind defn defq defvc defvcs elfold elq ELT GLOB HELPC indsig kof linembed lof rejects sugar ucommit ufresh ule ureset univ uu2src vcs-of vof)
; STM: each statement as written; only the elaborator's readback reads it, never a check
(: KT {} RECT {} CON {} GLOB {} STM {} HELPC {} SRC {} CMEM {} BRIDGE {} CX {} IND {} UST {} UPOLY {} UOFF {} U2S {}
   U2KW '(lam let the pi total2 coprod paths tpair pr1 pr2 succ ii1 ii2 idpath
          nat_rect bool_rect unit_rect coprod_rect paths_rect empty_rect)
   URECT '(nat_rect bool_rect unit_rect coprod_rect paths_rect empty_rect)
   ULKW ('UU . ('uu-at . U2KW)))

(: (vsucc v) (charm? v ? (v + 1) (two? v && <v == 'gl ? (vsucc (ung v)) ['succ v]))
   ; a definition's value glued to its name and the operands it was given, last first: the
   ; value as computed, which every reader takes through ung, and the name readback can show.
   ; the operands sit behind a function, so a walk of the value as data sees only the value.
   ; made only while the elaborator runs, GLUE 0 set: the kernel computes on bare values
   GLUE {}
   (gl? v) (two? v && <v == 'gl)
   (ung v) (two? v && <v == 'gl ? (ung (v 3)) v)
   (gargs v) (v 2 0)
   (glue x v) (peep GLUE 0 0 && !(two? v && <v == 'nv) ? ['gl x () v] v)
   (vstrip v) (? (gl? v) (vstrip (v 3)) (two? v && <v != 'clo) (map vstrip v) v)

   ; a uu closure ('clo f) carries a love function, so applying one is an application, not a
   ; re-walk of syntax. only capp opens one. a lambda's, pi's or sigma's carries a third, a cell
   ; saying how f reads its argument: 1 never, 2 only under a lambda or a branch, 0 at once
   (capp cl v) (<>cl v)
   (vapp f a) (f @ ['lam cl] (capp cl a) ['gl x k v] (: as (k 0) ['gl x (_ \ (a . as)) (vapp v a)]) ['na f a])
   ; a bare value meets its arms first; a glue its value's, as the last arm
   (dop1 v) (v @ ['chain a _] a ['gl _ _ _] (ung v @ ['chain a _] a ['np1 v]) ['np1 v])
   (dop2 v) (v @ ['chain _ b] b ['gl _ _ _] (ung v @ ['chain _ b] b ['np2 v]) ['np2 v])
   ; a step that reads its recursive result only under a lambda or a branch gets a memo cell
   (donr P z s m) (charm? m ?
    (m = 0 ? z
     (: m1 (vapp s (m - 1))  k (ung m1 @ ['lam q] (kof q) 0)
        (go i acc) (i = m - 1 ? acc (go (i + 1) (vapp (vapp s i) acc)))
      (k @ 1 (vapp m1 0)
           2 (vapp m1 (lzy (_ \ donr P z s (m - 1))))
             (vapp m1 (go 0 z)))))
    (m @ ['succ n] (vapp (vapp s n) (donr P z s n)) ['gl _ _ _] (donr P z s (ung m)) ['nnr P z s m]))
   ; a step that never reads its recursive result needs none computed, a case and no fold:
   ; a double recursion, natgtb or natminus, costs a sum of its literals and not their binomial
   (dosr P z s m) (charm? m ? (m @ 0 z (vapp (vapp s (m - 1)) 0))
    (m @ ['succ n] (vapp (vapp s n) 0) ['gl _ _ _] (dosr P z s (ung m)) ['nnr P z s m]))
   (reads? x t) (t == x || two? t && (reads? x <t || reads? x >t))
   (stepless? s) (s @ ['lam _ ['lam u b]] !(reads? u b) 0)
   (dobr P x y v) (v @ 'true x  'false y  ['gl _ _ _] (ung v @ 'true x  'false y  ['nbr P x y v]) ['nbr P x y v])
   (dour P x v) (v @ 'tt x ['gl _ _ _] (ung v @ 'tt x ['nur P x v]) ['nur P x v])
   (docr P f g v) (v @ ['i1 a] (vapp f a) ['i2 b] (vapp g b) ['gl _ _ _] (ung v @ ['i1 a] (vapp f a) ['i2 b] (vapp g b) ['ncr P f g v])
                    ['ncr P f g v])
   (doer P v) ['ner P v]
   (dojr P r ev) (ev @ ['refl _] r ['gl _ _ _] (ung ev @ ['refl _] r ['njr P r ev]) ['njr P r ev])
   ; a flag is worked out the first time it is asked for, once for every closure a compile makes
   (kcell f) {1 f}
   (kof q) (q 2 @ c (c @ () 0 (c 0 @ () (: v ((c 1) 0) (pin c 0 v, v)) k k)))
   (strict? x t) (? (t == x) 1
                    (two? t) (t @ ['lam _ _] 0
                                 ['pi _ A _] (strict? x A)
                                 ['total2 _ A _] (strict? x A)
                                 ['bool_rect P _ _ w] (strict? x P || strict? x w)
                                 (any (u \ strict? x u) t))
                    0)
   ; a recursor's hypothesis: skipped when the method never reads it, a memo cell when it reads it
   ; only under a lambda or a branch, else computed. a lookup runs the cell
   (lzy th) ['lz {0 th}]
   (lzm m th) (ung m @ ['lam q] (kof q @ 1 0 2 (lzy th) (th 0)) (th 0))
   (frc v) (two? v && <v == 'lz ? (v 1 @ c (peep c 1 0 ? (c 0) (: x ((c 0) 0) (pin c 0 x, pin c 1 1, x)))) v)
   (vof-sym en x) (? (two? en) (? (<<en == x) (frc (<en 1)) (vof-sym >en x)) (GLOB x @ (_ y) (glue x (frc y)) (scare 'uu-unbound x)))

   ; --- comp: a term walked once into a love function of the env. vof-sym stays inside the
   ; (\ en ..): a later defn must be visible to a term compiled earlier.
   (comp t)
   (? (charm? t) (en \ t)
      (at? t) (compat (t 1) (t 2))
      (nom? t) (t @ ('UU || 'nat || 'bool || 'unit || 'empty || 'tt || 'true || 'false) (en \ t)
                    'zero (en \ 0)
                    (en \ vof-sym en t))
      (compk t (comp * t) (lazc * t)))
   ; a term's tree: [its function, then each element's tree], built once for a check to run
   ; again and again; (sub c i) is element i's
   (ctree t) (atom? t || at? t ? [(comp t)] (: ks (map ctree t) f (cap * ks) (compk t f f . ks)))
   (sub c i) (c (i + 1))
   ; a use of a name at its levels: ['uu-at nm L], a level for each of the name's own. only ulab
   ; lays one. its value is the name's own unless it shows a level
   (at? t) (two? t && <t == 'uu-at)
   (compat nm L) (UPOLY nm @ [_ _ _ _ cv _] (cv == 0 ? (en \ vof-sym 0 nm) (en \ cv [['uu-lvls (map (lget en) L)]]))
                             (scare 'uu-unbound nm))
   (lget en l) (l @ ['lp i n] (assq 'uu-lvls en @ (_ L) (L i @ ['lv k m] ['lv k (m + n)] m (m + n)) (scare 'uu-level-unbound i)) l)
   ; a binder's body compiled the first time it runs: a term run once may never open it
   (lazc t) (: c {} (en \ (c 0 @ () (: g (comp t) (pin c 0 g, g)) f f) en))
   ; a node from ks, element i's function. arms run most frequent first (lam and succ are half);
   ; they are exclusive, so order is free. a spine's list head matches no tag: the else
   (compk t ks bs)
      (t @
         ['lam x b]             (: cb (bs 2) k (kcell (_ \ reads? x b ? (strict? x b ? 0 2) 1))
                                 (en \ ['lam ['clo (v \ cb ([x v] . en)) k]]))
         ['succ a]              (ks 1 @ ca (en \ vsucc (ca en)))
         ['pi x A B]            (: cA (ks 2) cB (bs 3) k (kcell (_ \ reads? x B ? 0 1))
                                 (en \ ['pi (cA en) ['clo (v \ cB ([x v] . en)) k]]))
         ['paths A a b]         (: cA (ks 1) ca (ks 2) cb (ks 3)
                                 (en \ ['paths (cA en) (ca en) (cb en)]))
         ['nat_rect P z s n]    (: cP (ks 1) cz (ks 2) cs (ks 3) cn (ks 4)
                                   go (stepless? s ? dosr donr)
                                 (en \ go (cP en) (cz en) (cs en) (cn en)))
         ['tpair a b]           (: ca (ks 1) cb (ks 2) (en \ ['chain (ca en) (cb en)]))
         ['idpath a]            (ks 1 @ ca (en \ ['refl (ca en)]))
         ['paths_rect P r e]    (: cP (ks 1) cr (ks 2) ce (ks 3)
                                 (en \ dojr (cP en) (cr en) (ce en)))
         ['bool_rect P x y w]   (: cP (ks 1) cx (ks 2) cy (ks 3) cw (ks 4)   ; only the branch taken
                                 (en \ (cw en @ v (ung v @ 'true (cx en) 'false (cy en) ['nbr (cP en) (cx en) (cy en) v]))))
         ['coprod A B]          (: cA (ks 1) cB (ks 2) (en \ ['coprod (cA en) (cB en)]))
         ['coprod_rect P f g w] (: cP (ks 1) cf (ks 2) cg (ks 3) cw (ks 4)
                                 (en \ docr (cP en) (cf en) (cg en) (cw en)))
         ['empty_rect P e]      (: cP (ks 1) ce (ks 2) (en \ doer (cP en) (ce en)))
         ['unit_rect P u x]     (: cP (ks 1) cu (ks 2) cx (ks 3)
                                 (en \ dour (cP en) (cu en) (cx en)))
         ['UU ['lp i n]]        (en \ ['U (lget en ['lp i n])])
         ['UU 0]                (en \ 'UU)
         ['UU l]                (en \ ['U l])
         ['the T u]             (ks 2)                      ; the ascription is the term
         ['let x a b]           (: ca (ks 2) cb (ks 3) (en \ cb ([x (ca en)] . en)))
         ['total2 x A B]        (: cA (ks 2) cB (bs 3) k (kcell (_ \ reads? x B ? 0 1))
                                 (en \ ['sig (cA en) ['clo (v \ cB ([x v] . en)) k]]))
         ['pr1 w]               (ks 1 @ ca (en \ dop1 (ca en)))
         ['pr2 w]               (ks 1 @ ca (en \ dop2 (ca en)))
         ['ii1 a]               (ks 1 @ ca (en \ ['i1 (ca en)]))
         ['ii2 b]               (ks 1 @ ca (en \ ['i2 (ca en)]))
         ; an application: its operands in turn, a name's or a lambda's laid at once
         (foldl (\ f i (: a (ks (i + 1)) u (t (i + 1))
                         (two? u && !(at? u) && <u != 'lam ? (en \ vaq en (f en) a) (en \ vapp (f en) (a en)))))
          (ks 0) ^(#t - 1)))

   ; an operand waits in a cell where the lambda reads it only under a lambda or a branch
   (vaq en f a)
   (? (<f == 'lam) (: q (f 1) k (kof q) (? (k == 0) (capp q (a en)) (k == 1) (capp q 0) (capp q (lzy (_ \ a en)))))
      (vapp f (a en)))

   vog (flip comp)                               ; compile, then run
   ; out of the module a value is the one computed, every glue taken off; none is made unless
   ; a proof is being made
   (vof en t) (peep GLUE 0 0 ? (vstrip (vog en t)) (vog en t))

   ; --- universes: on unless (univ 0), which gives UU : UU. each bare UU a level var, a level a fixnum or
   ; ('lv k n), var k plus n. a constraint x+a <= y+b is an edge x -> y of weight a-b in the graph
   ; of the definition being checked, 'z the zero: 'p its edges as they come, 'pot and 'out the graph
   (univ on) (: was (peep UST 'on 1) (pin UST 'on on, was))
   (uon? _) (peep UST 'on 1)
   (univ? v) (v == 'UU || two? v && (<v == 'U || (<v == 'gl && univ? (ung v))))
   (ulvl v) (? (v == 'UU) 0 (<v == 'gl) (ulvl (ung v)) <>v)
   (umk l) (l == 0 ? 'UU ['U l])
   (lsucc l) (charm? l ? (l + 1) ['lv <>l (<>>l + 1)])
   (uup l n) (l @ ['lv k m] ['lv k (m + n)] (l + n))
   (unode l) (charm? l ? ['z l] [<>l <>>l])
   (ufresh _) (: k (peep UST 'n 0) (pin UST 'n (k + 1), ['lv k 0]))
   (ule a b)
    (? (charm? a && charm? b) (a <= b)
       (a = b) 1
       (: x (unode a) y (unode b)
        (pin UST 'p ([<x <y (x 1 - y 1)] . UST 'p), 1)))
   (ueq a b) (ule a b && ule b a)
   (ueqs a b) (two? a ? (two? b && ueq <a <b && ueqs >a >b) (atom? b))
   (umax i j) (? (i = j || j == 0) i (i == 0) j (charm? i && charm? j) (i < j ? j i)
                 (ufresh 0 @ k (ule i k, ule j k, k)))
   ; an edge x -> y raises y's potential past x's by w, and on through y's edges: the potentials
   ; are the least levels, none under zero. raising x itself closes a positive cycle, and raising
   ; 'z asks zero to be more; par is the way there
   (uedge x y w)
    (: P (UST 'pot) O (UST 'out) par {}
       (pot v) (peep P v 0)
       (raise st) (st @ ([v p f] . u)
                   (? (pot v >= p) (raise u)
                      (v == x || v == 'z) (pin UST 'par par, pin UST 'end f, 0)
                      (pin P v p, pin par v f, raise (foldl (\ a e ([<e (p + e 1) v] . a)) u (peep O v ()))))
                   1)
     (pin O x ([y w] . peep O x ()),
      raise [[y (pot x + w) x]]))
   ; the levels round the cycle a refused definition closed
   (ucycle _) (: par (UST 'par) (go v seen) (two? (memq v seen) || v == () ? seen (go (peep par v ()) (v . seen))) (go (UST 'end) ()))
   ; a definition's edges have a model, or it is refused. a level older than it has no business here
   (ucommit nm)
    (: es (peep UST 'p ()) n0 (peep UST 'n0 0) (old? k) (charm? k && k < n0)
     (? (any (e \ old? <e || old? (e 1)) es) (scare 'uu-level-stale nm)
        (all (e \ uedge <e (e 1) (e 2)) (rev es)) 1
        (scare 'uu-universe-inconsistency [nm (ucycle 0)])))
   (ureset nm) (pin UST 'p (), pin UST 'n0 (peep UST 'n 0), pin UST 'pot {}, pin UST 'out {}, pin UST 'fl {})
   ; --- polymorphism: a name's levels are the ones its type and its value show, made fresh at each
   ; use, the constraints carried as the longest paths the definition's edges imply between them
   ; and zero. a use shows only the levels the name's value holds. a level laid in an argument, 'fl,
   ; is no choice of the writer's: it takes its least value, when that is a constant or one other
   ; level and a constant
   (uvars t acc) (? (two? t) (t @ ['UU ['lv k _]] (two? (memq k acc) ? acc (k . acc))
                                  ['uu-at nm L] (foldl (\ a i (L i @ ['lv k _] (two? (memq k a) ? a (k . a)) a)) acc (UPOLY nm 3))
                                  (foldl (flip uvars) acc t)) acc)
   (uidx k V) (: (go i u) (u @ (v . w) (v = k ? i (go (i + 1) w)) ()) (go 0 V))
   ; a labelled term with each level put through g
   (lvmap g t) (? (two? t) (t @ ['UU l] ['UU (g l)]
                              ['uu-at nm L] ['uu-at nm (map g L)]
                              (map (lvmap g) t)) t)
   (lvto V l) (l @ ['lv k n] (uidx k V @ i (i == () ? 0 ['lp i n])) l)
   ; the longest paths from u
   (ufrom u) (: D {} O (UST 'out)
                (go st) (st @ ([v p] . r) (: q (peep D v ())
                                           (q != () && p <= q ? (go r)
                                            (pin D v p, go (foldl (\ a e ([<e (p + e 1)] . a)) r (peep O v ()))))) 1)
              (go [[u 0]], D))
   ; does t, its levels through sb, show a constant over zero no one wrote? its value is not then the
   ; one of the term as written, where a bare UU is at 0
   (upin sb t) (? (two? t) (t @ ['UU l] (!(charm? l) && over? (sb l))
                               ['uu-at nm L] (: p (UPOLY nm) (p 5 || any (i \ over? (sb (L i))) (p 3)))
                               (any (upin sb) t)) 0)
   (over? l) (charm? l && l > 0)
   ; nm's type T, held the levels its value holds, u its value's term or (), (val sb V R) the value as a
   ; function of the env, sb and V the levels it is laid through
   (upoly nm T held u val)
    (: V0 (uvars T held) F (UST 'fl) (free? k) (peep F k 0 = 0)
       ; zero reaches every level, its paths the least levels
       P (UST 'pot) S0 (['z P] . map (k \ [k (ufrom k)]) (filter free? V0))
       ; a laid level's least value, () when it has none of that shape
       (least k) (: c (peep P k 0)
                  (filter (e \ peep (e 1) k () != ()) >S0 @ () c
                   [[j D]] (c <= peep P j 0 + D k ? ['lv j (D k)] ()) ()))
       M (foldl (\ t k (free? k ? t (least k @ () t l (pin t k l)))) {} V0)
       (sb l) (l @ ['lv k n] (peep M k () @ () l l1 (uup l1 n)) l)
       out? (k \ peep M k () == ())
       V (filter out? V0)
       ; the levels the value shows once laid, a laid level's own standing in for it
       H (foldl (\ a k (sb ['lv k 0] @ ['lv j _] (two? (memq j a) ? a (j . a)) a)) () held)
       S (S0 + map (k \ [k (ufrom k)]) (filter (k \ !(free? k)) V))
       cons (catmap (u \ catmap (v \ (: w (peep (u 1) v ()) (v != <u && w != () && (<u != 'z || w > 0) ? [[<u v w]] ()))) ('z . V)) S)
       R (map (k \ uidx k V) H)
       pin? (upin sb u)
     (two? V || pin? || upin sb T
      ? (pin UPOLY nm [V (comp (lvmap (lvto V * sb) T)) cons R (two? R || pin? ? (val sb V R) 0) pin?], 1)
      (pin UPOLY nm (), 0)))
   ; a use's type, its constraints asked for
   (inf-at nm L)
    (UPOLY nm @ (V . cT . cons . _)
     (: (ren v) (v == 'z ? 0 (L (uidx v V)))
      (each cons (e \ ule (uup (ren <e) (e 2)) (ren (e 1))),
       cT [['uu-lvls L]]))
     (scare 'uu-unbound nm))
   ; a term's bare UUs and its uses of names with levels, given fresh ones; bs the binders over it,
   ; fl set in an argument or a motive
   (ulab bs fl t)
    (? (nom? t) (? (t == 'UU) ['UU (ulay fl)]
                   (UPOLY t @ (V . _) (two? (memq t bs) ? t ['uu-at t (map (_ \ ulay fl) V)]) t))
       (atom? t) t
       (nom? <t && two? (memq <t ULKW))
        (t @ ['lam x b] ['lam x (ulab (x . bs) fl b)]
             [('pi || 'total2) x A B] [<t x (ulab bs fl A) (ulab (x . bs) fl B)]
             ['let x a b] ['let x (ulab bs fl a) (ulab (x . bs) fl b)]
             ('UU . l) (l @ [n] (charm? n && n >= 0 ? t (scare 'uu-level t)) (scare 'uu-level t))
             ('uu-at . _) (scare 'uu-level t)
             (h . u) (two? (memq h URECT) ? (h . (ulab bs 1 <u . map (ulab bs fl) >u)) (h . map (ulab bs fl) u)))
       (ulab bs fl <t . map (ulab bs 1) >t))
   (ulay fl) (ufresh 0 @ l (fl ? (pin (UST 'fl) (l 1) 1, l) l))
   ; a statement's levels are all the writer's: (ulab () 0 t) but in no argument
   (ustat bs t)
    (: F (UST 'fl) _ (pin UST 'fl {}) r (ulab bs 0 t) _ (pin UST 'fl F) r)
   (uval u sb V _) (comp (lvmap (lvto V * sb) u))
   ; a name that is its own value shows its levels itself, and mk makes the value of that neutral
   (unv nm mk _ _ R en) (mk ['nv ['uu-at nm (map (i \ lget en ['lp i 0]) R)]])
   ; a motive's universe: any, a fresh var
   (uany _) (uon? 0 ? ['U (ufresh 0)] 'UU)
   ; a type: its level
   (usort cx en d A) (inf cx en d A @ T (univ? T ? (ulvl T) (scare 'uu-not-a-type A)))
   ; a closed statement checked a type, and its value
   (ksort T) (: c (ctree T) (usortc 0 0 0 T c, <c 0))
   ; a <= b: universes climb, a pi's codomain with them
   (cumul d a0 b0)
   (: a (ung a0) b (ung b0)
   (? (a == b) 1
      (univ? a && univ? b) (ule (ulvl a) (ulvl b))
      (two? a && two? b && <a == 'pi && <b == 'pi)
       (conv d <>a <>b && (['nv d] @ fr (cumul (d + 1) (capp <>>a fr) (capp <>>b fr))))
      (conv d a b)))

   ; `==`, not `=`: `=` walks closures, exponential over shared environments. a `?`, not a
   ; pattern, which would build [a b] per call
   (conv d a b) (cv 1 d a b)
   ; two glues of one name compare their operands first, unfolding nothing (u 0), then the
   ; values: a quick no costs one walk, never a second unfolding inside it
   (cv u d a b)
   (? (a == b) 1
      (gl? a || gl? b)
       (? (gl? a && gl? b && a 1 == b 1 && (: p (gargs a) q (gargs b) (#p = #q && cv-args 0 d p q))) 1
          (u == 0) 0
          (cv u d (ung a) (ung b)))
      (atom? a || atom? b) (univ? a && univ? b && ueq (ulvl a) (ulvl b))
      (<a == 'U || <b == 'U) (univ? a && univ? b && ueq (ulvl a) (ulvl b))
      (<a = 'lam || <b = 'lam)
       (['nv d] @ fr (cv u (d + 1) (vapp a fr) (vapp b fr)))
      (<a = 'chain && <b != 'chain)
       (cv u d <>a (dop1 b) && cv u d <>>a (dop2 b))
      (<b = 'chain && <a != 'chain)
       (cv u d (dop1 a) <>b && cv u d (dop2 a) <>>b)
      (<a = 'pi && <b = 'pi)
       (cv u d <>a <>b && (['nv d] @ fr (cv u (d + 1) (capp <>>a fr) (capp <>>b fr))))
      (<a = 'sig && <b = 'sig)
       (cv u d <>a <>b && (['nv d] @ fr (cv u (d + 1) (capp <>>a fr) (capp <>>b fr))))
      (<a == 'uu-at && <b == 'uu-at)
       (a 1 == b 1 && ueqs (a 2) (b 2))
      (<a = <b)
       (cv-args u d >a >b))

   (cv-args u d as bs)
   (atom? as && atom? bs || two? as && two? bs && cv u d <as <bs && cv-args u d >as >bs)

   (inf-sym cx x)
   (x @ 'UU (uon? 0 ? ['U 1] 'UU)
        ('nat || 'bool || 'unit || 'empty) 'UU
        'zero 'nat
        'tt 'unit
        ('true || 'false) 'bool
        (assq x cx @ (_ T) T (uon? 0 && (UPOLY x != () || UOFF x != ()) ? (scare 'uu-no-levels x) (GLOB x @ (g . _) g (scare 'uu-unbound x)))))

   ; a codomain that never reads its binder is laid without the argument's value
   (carg q en c) (kof q == 1 ? 0 (<c en))
   (inf-spine cx en d f as cs)
   (as @ (a . u) (f @ ('pi A q) (chkc cx en d a <cs A, inf-spine cx en d (capp q (carg q en <cs)) u >cs)
                      ['gl _ _ _] (inf-spine cx en d (ung f) as cs)
                      (scare 'uu-not-a-pi as)) f)

   ; the kernel walks a term beside its tree c (ctree), so each subterm is compiled once however
   ; often its value is asked for; chk and inf build the tree
   (chk cx en d t T0) (chkc cx en d t (ctree t) T0)
   (inf cx en d t) (infc cx en d t (ctree t))
   (usortc cx en d A c) (infc cx en d A c @ T (univ? T ? (ulvl T) (scare 'uu-not-a-type A)))
   ; a motive's type, compiled the first time it is asked for
   (kt k t) (KT k @ () (: g (comp t) (pin KT k g, g)) f f)

   ; each arm matches the term, then the type; the inner else is the mismatch
   (chkc cx en d t c T0)
   (: T (two? T0 && <T0 == 'gl ? (ung T0) T0)
   (t @
      ['lam x b]   (T @ ('pi A q) (['nv d] @ fr
                                     (chkc ([x A] . cx) ([x fr] . en) (d + 1) b (sub c 2) (capp q fr)))
                        (scare 'uu-lam-needs-pi t))
      ['tpair a b] (T @ ['sig A q] (chkc cx en d a (sub c 1) A,
                                    chkc cx en d b (sub c 2) (capp q (carg q en (sub c 1))))
                        (scare 'uu-tpair-needs-total2 t))
      ['ii1 a]     (T @ ['coprod A _] (chkc cx en d a (sub c 1) A) (scare 'uu-ii1-needs-coprod t))
      ['ii2 b]     (T @ ['coprod _ B] (chkc cx en d b (sub c 1) B) (scare 'uu-ii2-needs-coprod t))
      ['idpath a]  (T @ ['paths A av bv]
                          (: ca (sub c 1) v (chkc cx en d a ca A, <ca en)
                           (conv d v av && conv d v bv || scare 'uu-idpath-mismatch t))
                        (scare 'uu-idpath-needs-paths t))
      ['let x a b] (: ca (sub c 2) Av (infc cx en d a ca)
                      va (<ca en)
                    (chkc ([x Av] . cx) ([x va] . en) d b (sub c 3) T))
      (infc cx en d t c @ Ti
         (cumul d Ti T || scare 'uu-type-mismatch t))))

   ; the else is the spine; a tag at the wrong length reaches it too and scares unbound
   (infc cx en d t c)
   (? (charm? t) 'nat
      (nom? t) (inf-sym cx t)
      (at? t) (inf-at (t 1) (t 2))
      (t @
         [('pi || 'total2) x A B]
          (: cA (sub c 2) i (usortc cx en d A cA) fr ['nv d]
           (umk (umax i (usortc ([x (<cA en)] . cx) ([x fr] . en) (d + 1) B (sub c 3)))))
         ['coprod A B] (umk (umax (usortc cx en d A (sub c 1)) (usortc cx en d B (sub c 2))))
         ['paths A a b]
          (: cA (sub c 1) l (usortc cx en d A cA) Av (<cA en)
           (chkc cx en d a (sub c 2) Av, chkc cx en d b (sub c 3) Av, umk l))
         ['UU l] (umk (lsucc l))
         ['succ n] (chkc cx en d n (sub c 1) 'nat, 'nat)
         ['idpath a]
          (: ca (sub c 1) Av (infc cx en d a ca) v (<ca en) ['paths Av v v])
         ['pr1 w]
          (ung (infc cx en d w (sub c 1)) @ ['sig A _] A (scare 'uu-pr1-needs-total2 t))
         ['pr2 w]
          (: cw (sub c 1) (ung (infc cx en d w cw) @ ['sig _ q] (capp q (dop1 (<cw en))) (scare 'uu-pr2-needs-total2 t)))
         ['the T u]
          (: cT (sub c 1) Tv (usortc cx en d T cT, <cT en) (chkc cx en d u (sub c 2) Tv, Tv))
         ['let x a b]
          (: ca (sub c 2) Av (infc cx en d a ca) va (<ca en) (infc ([x Av] . cx) ([x va] . en) d b (sub c 3)))
         ['nat_rect P z s n]
          (: cP (sub c 1) Pv (chkc cx en d n (sub c 4) 'nat,
                 chkc cx en d P cP ['pi 'nat ['clo (uany 0 @ U (_ \ U))]],
                 <cP en)
           (chkc cx en d z (sub c 2) (vapp Pv 0),
            chkc cx en d s (sub c 3) (kt 'kns '(pi k nat (pi r (P k) (P (succ k)))) [['P Pv]]),
            vapp Pv (<(sub c 4) en)))
         ['bool_rect P x y w]
          (: cP (sub c 1) Pv (chkc cx en d w (sub c 4) 'bool,
                 chkc cx en d P cP ['pi 'bool ['clo (uany 0 @ U (_ \ U))]],
                 <cP en)
           (chkc cx en d x (sub c 2) (vapp Pv 'true),
            chkc cx en d y (sub c 3) (vapp Pv 'false),
            vapp Pv (<(sub c 4) en)))
         ['unit_rect P u w]
          (: cP (sub c 1) Pv (chkc cx en d w (sub c 3) 'unit,
                 chkc cx en d P cP ['pi 'unit ['clo (uany 0 @ U (_ \ U))]],
                 <cP en)
           (chkc cx en d u (sub c 2) (vapp Pv 'tt),
            vapp Pv (<(sub c 3) en)))
         ['empty_rect P e]
          (: cP (sub c 1) ce (sub c 2)
           (chkc cx en d e ce 'empty,
            chkc cx en d P cP ['pi 'empty ['clo (uany 0 @ U (_ \ U))]],
            vapp (<cP en) (<ce en)))
         ['coprod_rect P f g w]
          (: cP (sub c 1) cw (sub c 4)
           (ung (infc cx en d w cw) @
            ['coprod A B]
             (: Pv (chkc cx en d P cP (kt 'kcp '(pi x (coprod A B) K) [['A A] ['B B] ['K (uany 0)]]),
                    <cP en)
              (chkc cx en d f (sub c 2) (kt 'kca '(pi a A (P (ii1 a))) [['A A] ['P Pv]]),
               chkc cx en d g (sub c 3) (kt 'kcb '(pi b B (P (ii2 b))) [['B B] ['P Pv]]),
               vapp Pv (<cw en)))
            (scare 'uu-coprod_rect t)))
         ['paths_rect P r e]
          (: cP (sub c 1) ce (sub c 3)
           (ung (infc cx en d e ce) @
            ['paths A av bv]
             (: Pv (chkc cx en d P cP (kt 'kjp '(pi b A (pi e (paths A a b) K)) [['A A] ['a av] ['K (uany 0)]]),
                    <cP en)
              (chkc cx en d r (sub c 2) (vapp (vapp Pv av) ['refl av]),
               vapp (vapp Pv bv) (<ce en)))
            (scare 'uu-paths_rect t)))
         (('lam || 'tpair || 'ii1 || 'ii2) . _) (scare 'uu-cannot-infer t)
         (inf-spine cx en d (infc cx en d <t (c 1)) >t >>c))))

; --- drivers: defn checks then pins; an axiom's value is its own neutral name; rejects runs a
; sugar, gone before the kernel sees a term: (pi x A y B C) and (lam x y b) nest, and a context
; defcx names binds its telescope, (under cx C) as pis and (given cx b) as lams. the exporters read it too
(: (cx-of c) (CX c @ b (two? b ? b (scare 'uu-no-context c)))
   (pis r) (r @ [b] (sugar b) (x . A . u) ['pi x (sugar A) (pis u)])
   (lams r) (r @ [b] (sugar b) (x . u) ['lam x (lams u)])
   (cx-pis bs b) (bs @ ([x A] . u) ['pi x A (cx-pis u b)] (sugar b))
   (cx-lams bs b) (bs @ ([x _] . u) ['lam x (cx-lams u b)] (sugar b))
   (sugar t)
    (atom? t ? t
     (t @ ('pi . r) (pis r)
          ('lam . r) (lams r)
          ['under c b] (cx-pis (cx-of c) b)
          ['given c b] (cx-lams (cx-of c) b)
          (map sugar t)))
   ; (defcx name [parent] (x A) ..): a parent's binders first
   (defcx nm r)
    (: own (x \ [<x (sugar (x 1))])
     (pin CX nm (name? <r ? (cx-of <r + map own >r) (map own r)), nm)))

; thunk expecting the kernel to refuse
; a name is pinned once, asked before anything is laid: a value is read when a closure runs, so
; a second would change what a sealed type says
; a statement and its term have their bare UUs made level vars; the source keeps them bare
(: (gnew nm) (? (IND nm != ()) (scare 'uu-defind-owns nm)
                (GLOB nm != ()) (scare 'uu-taken nm)
                (ureset nm))
   (ulabs t) (uon? 0 ? (ustat () t) t)
   (ulabv t) (uon? 0 ? (ulab () 0 t) t)
   ; nm checked: its book entry, type and value, from the terms as written, and with universes on its
   ; levels, T and u the terms they label. one checked with them off is marked, and refused where they are on
   (book nm Tv v1 T u val)
    (ucommit nm,
     (uon? 0 ? (upoly nm T (uvars u ()) (u == T ? () u) val) (pin UOFF nm 1)),
     pin GLOB nm [Tv v1])
   ; a statement's value as written, its checked one when no level parts them
   (bare T1 T Tv) (T = T1 ? Tv (vog 0 T1))
   ; th run with glue made, as a proof's check compares names before it unfolds them
   (glued th) (: was (peep GLUE 0 0)
               (trap (_ \ (pin GLUE 0 1, th 0 @ r (pin GLUE 0 was, r))) 0 (a \ b \ (pin GLUE 0 was, scare a b))))
   (defn nm T0 t0)
   (: _ (gnew nm) t (sugar t0) T1 (sugar T0) T (ulabs T1) u (ulabv t) cu (ctree u) Tv (ksort T)
    (chkc 0 0 0 u cu Tv,
     ; the value runs the tree the check compiled, when no level parts the two terms
     book nm (bare T1 T Tv) (<(u = t ? cu (ctree t)) 0) T u (uval u),
     pin SRC nm [t], pin STM nm [T1],
     nm))
   (axm nm T0)
   (: _ (gnew nm) T1 (sugar T0) T (ulabs T1)
    (usort 0 0 0 T,
     book nm (vog 0 T1) ['nv nm] T T (unv nm id), pin STM nm [T1],
     nm))
   ; Qed: checked like defn, then sealed with its own neutral as value, so applying the proof
   ; never builds its beta-normal form
   (defq nm T0 t0)
   (: _ (gnew nm) T1 (sugar T0) T (ulabs T1) u (ulabv (sugar t0)) Tv (ksort T)
    (glued (_ \ chk 0 0 0 u Tv),
     book nm (bare T1 T Tv) ['nv nm] T T (unv nm id), pin STM nm [T1],
     nm))
   ; an obligation no one cites: checked, its type not kept. the mark tells the exporters it
   ; ran, and a cite of it is unbound
   (defvc nm T0 t0)
   (: _ (gnew nm) T (ulabs (sugar T0)) u (ulabs (sugar t0)) Tv (ksort T)
    (chk 0 0 0 u Tv,
     ucommit nm,
     pin GLOB nm 1,
     nm))
   ; a run under one context and binders: (defvcs nm i cx (x A ..) goal proof ..) is nm-i, nm-i+1 ..
   (vcs-of l)
    (l @ (nm . i . c . bs . r)
     (: (names b) (two? b ? (<b . names >>b) ())
        (go i r) (two? r ? ([(intern "\(nm)-\(i)") ['under c ('pi . bs + [<r])] ['given c ('lam . names bs + [(r 1)])]] . go (i + 1) >>r) ())
      (go i r)))
   (defvcs l) (map (e \ defvc <e (e 1) (e 2)) (vcs-of l))
   (rejects th)
   (: r (call-cc (k \ (pin HELPC () (\ a b (k 'rejected)), th 0, 'accepted)))
    (pin HELPC () 0, r))

   ; k operands gathered, then g of them: as kernel lambdas, and as love ones for uu2l
   (kcur k acc g) (k @ 0 (g (rev acc)) ['lam ['clo (v \ kcur (k - 1) (v . acc) g)]])
   (lcur k acc g) (k @ 0 (g (rev acc)) (v \ lcur (k - 1) (v . acc) g))
   (pairup a b) (two? a ? ([<a <b] . pairup >a >b) ())
   ; a recursor's operands are params, motive, methods, indices, target. ct holds each
   ; constructor's [c k fields], a field [y 0] or, when recursive, [y [zs js]]: its pis and
   ; the indices it lands at. a hypothesis follows its field
   (rect-of xs nc ct stuck ap lm dec ixv lz)
   (: (full vs)
      (: np #xs pv (take np vs) P (vs np) ms (take nc (drop (np + 1) vs))
         (ihz zs js en a ys) (zs @ (z . u) (lm (v \ ihz u js ([z v] . en) a (ys + [v])))
                              (full (pv + [P] + ms + map (ixv en) js + [(foldl ap a ys)])))
         (go m en fs as) (fs @ ([y s] . fu)
                          (: a <as m1 (ap m a)
                           (go (s @ 0 m1 (ap m1 (lz m1 (_ \ ihz <s (s 1) en a ())))) ([y a] . en) fu >as))
                          m)
       (dec (vs (#vs - 1)) @ (c . as)
        (assq c ct @ [_ k fs] (#as = np + #fs ? (go (ms k) (pairup xs pv) fs (drop np as)) (stuck vs))
         (stuck vs))
        (stuck vs)))
    full)
   (kdec v) (: (u v acc) (v @ ['na f a] (u f (a . acc)) ['nv c] ((at? c ? (c 1) c) . acc) ['gl _ _ w] (u w acc) ()) (u v ()))

   ; (defind nm (x A ..) (i I ..) (c (y B ..) (nm x .. j ..)) ..): a family over params x and
   ; indices i; constructor c takes fields y and lands at indices j. nm and each c are names
   ; with no value, and nm_rect computes on a c. a field names nm only strictly positively, as
   ; (pi z C .. (nm x .. j ..)) with nm in no C or j, and no binder takes nm's or a param's name.
   ; indsig lays the declaration out for defind and the exporters: its telescopes, each
   ; constructor's method [c m fields ihs tel], nm_rect's type, and what is wrong with it if any
   (indsig nm ps0 is0 cs0)
   (: (pairs r) (r @ (x . A . u) ([x (sugar A)] . pairs u) ())
      ps (pairs ps0) is (pairs is0)
      cs (map (c \ [<c (pairs (c 1)) (sugar (c 2))]) cs0)
      np #ps ni #is nc #cs
      xs (map cap ps) iv (map cap is) cn (map cap cs)
      rnm (intern "\(nm)_rect")
      (sp h as) (two? as ? (two? h ? (h + as) (h . as)) h)
      (occ? t) (reads? nm t)
      (tapp t) (t == nm ? () (two? t && <t == nm ? >t 'no))
      (fam? A) (tapp A @ as (as != 'no && #as = np + ni && take np as = xs && !(occ? (drop np as))))
      (strict? A) (A @ ['pi _ C D] (!(occ? C) && strict? D) (fam? A))
      (spec A) (occ? A ? (A @ ['pi z _ D] (spec D @ [zs js] [(z . zs) js]) [() (drop np (tapp A))]) 0)
      (bnds t) (two? t ? ((two? (memq <t '(pi lam total2 let)) ? [(t 1)] ()) + bndl t) ())
      (bndl l) (foldl (\ a u (a + bnds u)) () l)
      (dup? l) (two? l && (two? (memq <l >l) || dup? >l))
      (syms t) (two? t ? (syms <t + syms >t) (nom? t ? [t] ()))
      used (syms [nm ps0 is0 cs0])
      (fr b) (: s (intern b) (two? (memq s used) ? (fr (b + "'")) s))
      Pn (fr "P") tn (fr "t")
      hd (sp nm xs) hi (sp hd iv)
      (ihT B y zs) (B @ ['pi z C D] ['pi z C (ihT D y (zs + [z]))] (sp Pn (drop np (tapp B) + [(sp y zs)])))
      (tel fs) (foldl (\ a f (a + [f] + (occ? (f 1) ? [[(fr "ih\(#a)") (ihT (f 1) <f ())]] ()))) () fs)
      ms (map (c \ c @ [c0 fs R]
               (: t (tel fs)
                [c0 (fr "m\(c0)") (map cap fs) (filter (b \ !(two? (memq b (map cap fs)))) (map cap t)) t
                 (cx-pis t (sp Pn (drop np (tapp R) + [(sp (sp c0 xs) (map cap fs))])))])) cs)
      famT (cx-pis ps (cx-pis is 'UU))
      rectT (cx-pis ps ['pi Pn (cx-pis is ['pi tn hi 'UU])
                        (cx-pis (map (m \ [(m 1) (m 5)]) ms)
                         (cx-pis is ['pi tn hi (sp Pn (iv + [tn]))]))])
      seen (iv + foldl (\ a c (a + map cap (c 1) + bndl (map (f \ f 1) (c 1)) + bnds (c 2))) (bndl (map (i \ i 1) is)) cs)
      bad (? (any (x \ GLOB x !== ()) (nm . (rnm . cn))) 'uu-defind-taken
             (dup? (nm . (rnm . cn)) || any (x \ two? (memq x (nm . (rnm . (xs + cn))))) seen) 'uu-defind-shadows
             (occ? [ps is] || !(all (c \ fam? (c 2)) cs)) 'uu-defind-index
             !(all (c \ all (f \ !(occ? (f 1)) || strict? (f 1)) (c 1)) cs) 'uu-defind-positivity
             ())
     {'ps ps 'is is 'cs cs 'xs xs 'iv iv 'rnm rnm 'Pn Pn 'tn tn 'ms ms 'famT famT 'rectT rectT 'bad bad
      'ct (map (k \ cs k @ [c fs _] [c k (map (f \ [<f (spec (f 1))]) fs)]) ^nc)})
   ; a family's fields live no higher than it: each field's sort at most the family's level
   (fields-le cx en d T k np f)
    (T @ ['pi x A B] (: l (usort cx en d A) fr ['nv d]
                      (k < np || ule l f, fields-le ([x (vog en A)] . cx) ([x fr] . en) (d + 1) B (k + 1) np f))
         1)
   (last-sort T) (T @ ['pi _ _ B] (last-sort B) ['UU l] l 0)
   (defind nm ps0 is0 cs0)
   (: g (indsig nm ps0 is0 cs0)
      xs (g 'xs) ps (g 'ps) cs (g 'cs) rnm (g 'rnm) ct (g 'ct)
      np #xs ni #(g 'is) nc #cs
      K (np + nc + ni + 2)
      _ (ureset nm)
      fT (ulabs (g 'famT)) f (last-sort fT)
      cTs (map ([c fs R] \ [c (ulabs (cx-pis ps (cx-pis fs R))) fs]) cs)
      rT (ulabs (g 'rectT))
      (pinax x T v) (pin GLOB x [(vog 0 T) v])
      ; the levels a constructor's fields and the indices it lands at show are held by every name here:
      ; any other only bounds a name's operands
      (body T k) (k = 0 ? T (body (T 3) (k - 1)))
      H (uon? 0 ? (foldl (\ a c (uvars (body (c 1) np) a)) () cTs) ())
      names (nm . (rnm . map cap cs))
      ; a name at the levels this declaration gives it, as the types kept for later say it
      (own x T) (two? H ? [x ['uu-at x (map (k \ two? (memq k H) ? ['lv k 0] 0) (uvars T H))]] [x x])
      owns (own nm fT . (own rnm rT . map (c \ own <c (c 1)) cTs))
      (self t) (? (nom? t) (assq t owns @ (_ y) y t) (two? t) (map self t) t)
      ; x's entry once the declaration is checked: T1 its type as written, T labelled, u labelled terms its value
      ; reads, mk that value from its neutral
      (keep x T1 T u mk) (uon? 0 ? (upoly x (self T) H u (unv x mk)) (pin UOFF x 1), pin GLOB x [(vog 0 T1) (mk ['nv x])])
      ; ct with each hypothesis' indices off the labelled types, f of each
      (lct f) (map (c \ c @ [c0 k fs]
                 [c0 k (map (i \ fs i @ [y s] [y (charm? s ? 0
                       (: r (body ((body (cTs k 1) (np + i)) 2) #<s) [<s (map (f * self) (two? r ? (drop (np + 1) r) ()))]))]) ^#fs)]) ct)
      ; the recursor from its neutral: one that shows levels reads them there, by H's places
      (recr h)
       (: L (at? (h 1) ? [['uu-lvls (h 1 2)]] ())
        (kcur K () (rect-of xs nc (two? L ? (lct (lvmap (lvto (rev H)))) ct) (vs \ foldl (\ f a ['na f a]) h vs) vapp
                    (f \ ['lam ['clo f]]) kdec (two? L ? (en \ vog (L + en)) vog) lzm)))
    (g 'bad != () ? (scare (g 'bad) nm)
     (trap (_ \
     (each names (x \ pin IND x 1),
      usort 0 0 0 fT,
      pinax nm fT ['nv nm],
      each cTs (c \ (usort 0 0 0 (c 1), fields-le 0 0 0 (c 1) 0 np f, pinax <c (c 1) ['nv <c])),
      usort 0 0 0 rT,
      ucommit nm,
       (keep nm (g 'famT) fT () id,
        each (zip cs cTs) (c \ keep <<c (cx-pis ps (cx-pis (<c 1) (<c 2))) (>c 1) () id),
        keep rnm (g 'rectT) rT (uon? 0 ? (lct id) ()) recr),
      pin RECT rnm [np nc ni ct],
      each cs (c \ pin CON <c (np + #(c 1))),
      pin BRIDGE nm ['hit (lcur (np + ni) () (_ \ ['ty nm]))],
      each cTs (c \ c @ [c _ fs] (pin BRIDGE c ['hit (lcur (np + #fs) () (as \ ('in . (c . as))))])),
      pin BRIDGE rnm ['hit (lcur K () (rect-of xs nc ct (vs \ ['nrec rnm]) (\ f a (f a)) (f \ f) (v \ v @ ('in . r) r ()) (en \ j \ 0) (m \ t \ t 0)))],
      nm)) 0 (a \ b \ (each names (x \ (pull IND x (), pull GLOB x ())), scare a b))))))

; --- uu2l: a closed term to a love form whose value is vof's answer (charms for nats,
; ('chain a b) for pairs); lof evaluates one. untrusted: chk/conv never use it, so a bug
; cannot fake a theorem. globals embed as quoted literals, so no uu binder can capture them.
; bridge maps names to native love; a defq or axm name compiles to its own neutral.
(: (qlit v) ['\ v]
   (kchain a b) ['chain a b]
   (kp1 v) (v @ ['chain a _] a ['np1 v])
   (kp2 v) (v @ ['chain _ b] b ['np2 v])
   (ksucc v) (v + 1)
   (ki1 a) ['i1 a]
   (ki2 a) ['i2 a]
   (krefl a) ['refl a]
   (kcrec f g v) (v @ ['i1 a] (f a) ['i2 b] (g b))
   (kseq e r) r

   (uglo nm)
   (CMEM nm @ (_ v) v
    (BRIDGE nm @ (_ v) v
     (SRC nm @ (src) (ev (u2 src ()) @ v (pin CMEM nm ['hit v], v))
               ['nv nm])))

   (u2app t bs) (map (a \ u2 a bs) t)
   ; a love primitive by its name, or by value where a uu binder shadows the name
   (kcap x) <x (kcup x) >x (kcons a b) (a . b) (keq a b) (a == b) (kplus a b) (a + b) (kminus a b) (a - b)
   (prim nm f bs) (two? (look nm bs) ? f nm)
   ; a binder in bs is its name, or [name form] when a method's operand is laid in its place;
   ; the nearest wins. answers [what x reads as], () when x is free
   (look x bs) (two? bs && (<bs == x ? [x] (two? <bs && <<bs == x ? [(<bs 1)] (look x >bs))))
   (lams t n) (n @ 0 [() t] (t @ ['lam x b] (lams b (n - 1) @ [xs u] [(x . xs) u]) 0))
   ; a spine: a family's recursor, over-applied or not; a small definition; a constructor in full
   ; ((f a) b) is (f a b), so a definition laid in place hands a recursor its whole spine
   (u2spine t bs)
   (: h <t r >t fr (nom? h && !(two? (look h bs))) m (fr ? (peep RECT h 0) 0) k (fr ? (peep CON h 0) 0)
    (? (two? h && nom? <h && !(memq <h U2KW)) (u2 (h + r) bs)
       (m && #r >= m 0 + m 1 + m 2 + 2)
        (: K (m 0 + m 1 + m 2 + 2) f (u2rect m (take K r) bs) (#r == K ? f (f . map (a \ u2 a bs) (drop K r))))
       (inl? h r bs) (u2 (inline h r) bs)
       (k && #r == k && src? 0 && lsh h != 0) (lsh h == 'nil ? () [(prim '. kcons bs) . map (a \ u2 a bs) (drop (#r - 2) r)])
       (k && #r == k) (foldr (a \ l \ [(prim '. kcons bs) a l]) () (['\ 'in] . (['\ h] . map (a \ u2 a bs) r)))
       (u2app t bs)))
   ; a small definition (under 120 nodes) applied in full is laid in place: its binders fresh,
   ; an argument read once and under no lambda substituted, so a lazy branch stays lazy; any
   ; other let-bound
   (tsize t) (two? t ? (tsize <t + tsize >t) 1)
   (nlams t) (t @ ['lam _ b] (1 + nlams b) 0)
   (inl? h r bs) (nom? h && !(two? (look h bs)) && BRIDGE h == () && (SRC h @ (src) (tsize src < peep U2S 2 120 && nlams src <= #r && nlams src > 0) 0))
   (fresh t m) (? (nom? t) (assq t m @ (_ v) v t)
                  (atom? t) t
                  (t @ ['lam x b]       (: y (mint 0) ['lam y (fresh b ([x y] . m))])
                       ['let x a b]     (: y (mint 0) ['let y (fresh a m) (fresh b ([x y] . m))])
                       [('pi || 'total2) x A B] (: y (mint 0) [<t y (fresh A m) (fresh B ([x y] . m))])
                       (map (u \ fresh u m) t)))
   (occ x t) (? (t == x) 1 (two? t) (occ x <t + occ x >t) 0)
   (underlam x t) (two? t && (t @ ['lam _ b] (occ x b > 0) (any (underlam x) t)))
   (tsubst x a t) (? (t == x) a (two? t) (map (tsubst x a) t) t)
   (inline h r)
   (: n (nlams (SRC h 0)) src (fresh (SRC h 0) ())
      (bind t as) (t @ ['lam x b]
                     (: a <as body (bind b >as)
                      (atom? a || occ x body < 2 && !(underlam x body) ? (tsubst x a body) ['let x a body]))
                     t)
      body (bind src (take n r))
    (#r == n ? body (body . drop n r)))
   ; nat_rect as a counting loop; a step that never reads its ih is a case, one step from n - 1
   (u2nrec z s n bs)
   (: nv (mint 0) eq (prim '== keq bs)
    (stepless? s
     ? [': nv (u2 n bs) ['? [eq nv 0] (u2 z bs) [(u2 s bs) [(prim '- kminus bs) nv 1] 0]]]
     (: sf (mint 0) go (mint 0) i (mint 0) acc (mint 0)
      [': sf (u2 s bs) nv (u2 n bs)
          go ['\ i acc ['? [eq i nv] acc [go [(prim '+ kplus bs) i 1] [sf i acc]]]]
        [go 0 (u2 z bs)]])))
   ; a projection of a pair in line; a neutral, which only an axiom makes, through the helper
   (u2proj w f k bs)
   (: x (mint 0) c (prim 'cap kcap bs) d (prim 'cup kcup bs)
    [': x (u2 w bs) ['? [(prim '== keq bs) [c x] ['\ 'chain]] [c (k @ 1 [d x] [d [d x]])] [f x]]])
   ; a family's recursor: one local recursion matching each constructor. a method that never
   ; reads an ih is handed 0 for it, so a case costs no descent
   (u2rect m r bs)
   (: np (m 0) nc (m 1) ct (m 3) ms (take nc (drop (np + 1) r))
      go (mint 0) v (mint 0) a (mint 0) c (mint 0) cu (prim 'cup kcup bs)
      nl (src? 0 && lshape? ct)
      (arm k) (ct k @ [c _ fs]
        (: mt (ms k) nf #fs nb (nf + #(filter (f \ f 1 != 0) fs)) ln (lams mt nb)
           (used i) (ln @ [xs b] (reads? (xs i) b) 1)
           ; a field by cap and cup, not by applying the list: glazed code declines that
           (fld i) (nl ? [(i == 0 ? (prim 'cap kcap bs) cu) v] [(prim 'cap kcap bs) (foldl (f \ _ \ [cu f]) a ^(np + i))])
           (ih i) ((fs i) 1 @ [zs _]
                      (: ns (map (_ \ mint 0) zs)
                         (two? ns ? ['\ . (ns + [[go (fld i . ns)]])] [go (fld i)])))
           (args i j) (i == nf ? ()
                       (fld i . (fs i 1 @ 0 (args (i + 1) (j + 1))
                                 ((used (j + 1) ? (ih i) 0) . args (i + 1) (j + 2)))))
           ; a literal method's operands laid in place: a field is a cheap index; an ih read once and
           ; under no lambda goes where it is read, so a lazy branch never runs it; else it is bound
           (lay xs b nf i j bs)
            (? (i == nf) (u2 b bs)
               (: e [(xs j) (fld i)]
                ((fs i) 1 == 0 ? (lay xs b nf (i + 1) (j + 1) (e . bs))
                 (: y (xs (j + 1)) f (ih i)
                  (? !(reads? y b) (lay xs b nf (i + 1) (j + 2) ([y 0] . (e . bs)))
                     (occ y b < 2 && !(underlam y b)) (lay xs b nf (i + 1) (j + 2) ([y f] . (e . bs)))
                     (: z (mint 0) [': z f (lay xs b nf (i + 1) (j + 2) ([y z] . (e . bs)))]))))))
         (ln @ [xs b] [c (lay xs b nf 0 0 bs)] [c ((u2 mt bs) . args 0 0)])))
      arms (map arm ^nc)
      (chain l) (#l == 1 ? [(<l 1)] ([(prim '== keq bs) c ['\ (<l 0)]] . (<l 1) . chain >l))
    [': go ['\ v (nl ? ['? ['atom? v] (arms 0 1) (arms 1 1)]
                        [': a [cu [cu v]] [': c [(prim 'cap kcap bs) [cu v]] ('? . chain arms)]])]
      [go (u2 (last r) bs)]])
   ; source mode lays a family of a fieldless constructor and a two-field one as love's list
   (src? _) (peep U2S 0 () != ())
   (lshape? ct) (#ct == 2 && (ct 0 @ [_ _ fs] (#fs == 0) 0) && (ct 1 @ [_ _ fs] (#fs == 2) 0))
   (lsh h) ((: (go ks) (? (atom? ks) 0
                          (: ct (RECT <ks 3)
                           (? (lshape? ct && ct 0 0 == h) 'nil (lshape? ct && ct 1 0 == h) 'cons (go >ks))))
             go) (keys RECT))

   ; the eliminators reorder their operands to the k- helpers'
   (u2 t bs)
   (? (charm? t) t
      (nom? t)
      (? (t = 'zero) 0
         (src? 0 && memq t '(true false)) (t == 'true ? 1 0)
         (memq t '(UU nat bool unit empty tt true false)) (qlit t)
         (two? (look t bs)) <(look t bs)
         (peep U2S 0 () @ () (qlit (uglo t)) f (pin U2S 1 (t . peep U2S 1 ()), f t)))
      (t @
         ['lam x b]   ['\ x (u2 b (x . bs))]
         ['let x a b] [': x (u2 a bs) (u2 b (x . bs))]
         ['the T u]   (u2 u bs)
         (('pi || 'total2 || 'coprod || 'paths) . _) (qlit ['ty <t])
         ['tpair a b] (src? 0 ? [(prim '. kcons bs) (u2 a bs) (u2 b bs)] [kchain (u2 a bs) (u2 b bs)])
         ['pr1 w]     (src? 0 ? [(prim 'cap kcap bs) (u2 w bs)] (u2proj w kp1 1 bs))
         ['pr2 w]     (src? 0 ? [(prim 'cup kcup bs) (u2 w bs)] (u2proj w kp2 2 bs))
         ['succ n]    (src? 0 ? [(prim '+ kplus bs) (u2 n bs) 1] [ksucc (u2 n bs)])
         ['ii1 a]     [ki1 (u2 a bs)]
         ['ii2 b]     [ki2 (u2 b bs)]
         ['idpath a]  [krefl (u2 a bs)]
         ['nat_rect _ z s n]     (u2nrec z s n bs)
         ['bool_rect _ x y w]    (src? 0 ? ['? (u2 w bs) (u2 x bs) (u2 y bs)]
                                  ['? [(prim '== keq bs) (u2 w bs) ['\ 'true]] (u2 x bs) (u2 y bs)])
         ['unit_rect _ u w]      [kseq (u2 w bs) (u2 u bs)]
         ['coprod_rect _ f g w]  [kcrec (u2 f bs) (u2 g bs) (u2 w bs)]
         ['paths_rect _ r e]     [kseq (u2 e bs) (u2 r bs)]
         ['empty_rect _ e]       [kseq (u2 e bs) (qlit 'ner)]
         (u2spine t bs)))

   (uu2l t) (u2 t ())
   (lof t) (ev (u2 t ()))
   (bridge nm f) (pin BRIDGE nm ['hit f], nm)

   ; uu2src: definitions laid as love source, a global read as (nf name). answers [[name form] ..]
   ; for nms, every global they reach and the k- helpers the forms call; a bridged name's form is
   ; () for the caller to supply. a mint becomes a plain name no form reads; nf lays names no binder spells
   KSRC [[kchain 'kchain '(\ a b (. 'chain (. a (. b ()))))]
         [kp1 'kp1 '(\ v (? (== (cap v) 'chain) (cap (cup v)) (. 'np1 (. v ()))))]
         [kp2 'kp2 '(\ v (? (== (cap v) 'chain) (cap (cup (cup v))) (. 'np2 (. v ()))))]
         [ksucc 'ksucc '(\ v (+ v 1))]
         [ki1 'ki1 '(\ a (. 'i1 (. a ())))] [ki2 'ki2 '(\ a (. 'i2 (. a ())))] [krefl 'krefl '(\ a (. 'refl (. a ())))]
         [kcrec 'kcrec '(\ f g v (? (== (cap v) 'i1) (f (cap (cup v))) (g (cap (cup v)))))]
         [kseq 'kseq '(\ e r r)]
         [kcap 'kcap '(\ x (cap x))] [kcup 'kcup '(\ x (cup x))] [kcons 'kcons '(\ a b (. a b))]
         [keq 'keq '(\ a b (== a b))] [kplus 'kplus '(\ a b (+ a b))] [kminus 'kminus '(\ a b (- a b))]]
   (uu2src nf lim nms)
   (: (lay nm) (SRC nm @ (src)
                  (: _ (pin U2S 0 nf) _ (pin U2S 1 ()) _ (pin U2S 2 lim)
                     f (trap (_ \ u2 src ()) 0 (a \ b \ (pin U2S 0 (), scare a b)))
                     _ (pin U2S 0 (), pin U2S 2 120)
                     ; the globals it reads, in the form's order, first meeting kept
                     img (foldl (t \ n \ pin t (nf n) n) {} (peep U2S 1 ()))
                     (met x acc) (? (two? x) (met >x (met <x acc)) (nom? x) (peep img x () @ () acc n (elem n acc ? acc (n . acc))) acc)
                   [f (met f ())])
                  (scare 'uu2src-nosrc nm))
      (go todo done out) (? (atom? todo) (rev out)
                            (elem <todo done) (go >todo done out)
                            (BRIDGE <todo @ (_ _) (go >todo (<todo . done) ([<todo ()] . out))
                             (lay <todo @ [f rs] (go (>todo + rev rs) (<todo . done) ([<todo f] . out)))))
      ds (go nms () ())
      (mint? x) (show x @ ("(mint " + _) 1 0)
      (kname x) ((: (k l) (atom? l ? () (<<l == x ? [(<l 1)] (k >l)))) KSRC)
      ks {}
      (kn x) (? (two? x) (kn <x . kn >x) (nom? x) x
                 (kname x @ [n] (pin ks n 1, nf n) (show x @ ("(\\" + _) (scare 'uu2src-closure x) x)))
      ; a global laid as a constant goes where it is read: a row would be read before it runs
      (const? d) (two? (d 1) && <(d 1) == '\ && #(d 1) == 2)
      cs (foldl (t \ d \ (const? d ? (pin t (nf (d 0)) (d 1)) t)) {} ds)
      (sub x) (? (two? x) (sub <x . sub >x) (nom? x) (peep cs x x) x)
      d1 (map (d \ [(d 0) (kn (sub (d 1)))]) (filter (d \ !(const? d)) ds))
      ; a let-bound lambda becomes a row of its own, the locals it reads leading its params, so
      ; the glaze compiles it once and no closure is built per call
      (lam? x) (two? x && <x == '\ && #x > 2)
      (quo? x) (two? x && <x == '\ && #x == 2)
      (let? x) (two? x && <x == ':)
      (pairs l) (atom? >l ? () ([<l <>l] . pairs >>l))
      (fv x bnd) (? (nom? x) (elem x bnd ? () [x]) (atom? x) () (quo? x) ()
                    (lam? x) (fv (last x) (init >x + bnd))
                    (let? x) (: b2 (map cap (pairs >x) + bnd) (catmap (r \ fv (r 1) b2) (pairs >x) + fv (last x) b2))
                    (catmap (e \ fv e bnd) x))
      (uniq l) (foldl (a \ v \ (elem v a ? a (a + [v]))) () l)
      ; n read in x as g with vs: applied in place, bare as the partial
      (call n g vs x) (? (x == n) (atom? vs ? g (g . vs))
                         (atom? x) x
                         (quo? x) x
                         (lam? x) (elem n (init >x) ? x ('\ . init >x + [(call n g vs (last x))]))
                         (let? x) (elem n (map cap (pairs >x)) ? x (map (call n g vs) x))
                         (<x == n) (g . vs + map (e \ call n g vs e) >x)
                         (map (call n g vs) x))
      LF {}
      (lf x sc own) (? (atom? x) x
                       (quo? x) x
                       (lam? x) ('\ . init >x + [(lf (last x) (init >x + sc) own)])
                       (let? x) (lflet x sc own)
                       (map (e \ lf e sc own) x))
      (lflet x sc own)
      (: rs (pairs >x) s2 (map cap rs + sc)
         rs1 (map (r \ [(r 0) (lf (r 1) s2 own)]) rs) b1 (lf (last x) s2 own)
         lns (map cap (filter (r \ lam? (r 1)) rs1))
         (go2 rs b todo)
         (? (atom? todo) [rs b]
            (: n <todo v ((filter (r \ r 0 == n) rs) 0 1)
               vs (uniq (filter (s \ elem s s2 && s != n) (fv v ())))
               (? (any (s \ elem s lns) vs) (go2 rs b >todo)
                  (: k (peep LF 0 0) _ (pin LF 0 (k + 1)) G (nom (show own + "/" + show k)) g (nf G)
                     _ (pin LF 1 ([G ('\ . vs + init >v + [(call n g vs (last v))])] . peep LF 1 ()))
                   (go2 (map (r \ [(r 0) (call n g vs (r 1))]) (filter (r \ r 0 != n) rs)) (call n g vs b) >todo)))))
         res (go2 rs1 b1 lns)
       (atom? (res 0) ? (res 1) (': . catmap 1 (res 0) + [(res 1)])))
      _ (pin LF 0 0, pin LF 1 ())
      ; (\ a (\ b t)) is (\ a b t); ((\ x t) y) with y a name or a number is t with y for x
      (unc x) (? (atom? x) x
                 (quo? x) x
                 (lam? x) (: b (unc (last x)) ps (init >x) (lam? b ? ('\ . ps + >b) ('\ . ps + [b])))
                 (: y (map unc x)
                  (lam? <y && #<y == 3 && #y == 2 && (nom? (y 1) || charm? (y 1))
                   ? (call (<y 1) (y 1) () (<y 2)) y)))
      d2 (map (d \ [(d 0) (lf (unc (d 1)) () (d 0))]) d1)
      d3 (d2 + rev (LF 1))
      (noms x) (? (two? x) (noms <x + noms >x) (nom? x) [x] ())
      used (foldl (t \ x \ pin t x 1) {} (noms d3))
      (fresh i) (: s (nom ("m" + show i)) (peep used s 0 ? (fresh (i + 1)) [s (i + 1)]))
      mm {}
      (mn x i) (? (two? x) (mn <x i @ [a j] (mn >x j @ [b k] [(a . b) k]))
                  (mint? x) (mm x @ () (fresh i @ [s j] (pin mm x s, [s j])) s [s i])
                  [x i])
      (mns l i) (atom? l ? [() i] (mn <l i @ [a j] (mns >l j @ [b k] [(a . b) k])))
    (map (e \ [(e 1) (e 2)]) (filter (e \ peep ks (e 1) 0) KSRC) + <(mns d3 0))))

; --- the elaborator: motives, endpoints and type arguments found from the goal. untrusted, as
; --- uu2l: it hands defq a term, so its bugs can only be refused. (elq nm T t) proves T by t
; and pins the term it made for the exporters to read.
;   (lam x b)  (tpair a b) (ii1 a) (ii2 b)   checked against the goal, as the kernel does
;   (f a _ b)  a spine; _ is an argument found by unifying with the goal or a later argument
;   (rev (h ..) t)   t proves the goal with h back under it, h applied after
;   (ind l n c)      induction on a list, or a family like it; c binds x, t, ih
;   (nind k z c)     induction on a nat; c binds j, ih
;   (cases w f g)    a coprod; (ifb c f g) a bool, f and g binding c's value as a path
;   (rw e h)         h proves the goal with e's right end read as its left
;   (sym p) (trans p q) (cong f p) rfl (absurd e) (let x a b) (the T t)
;   (by tac ..)      tactics, below
; a motive abstracts a term from the goal's normal form, so one a head's computation hides needs
; writing out. (elfold '(h ..)) names the heads a normal form reads back through, with the statement's
(: ELT {} EL {0 {} 1 {} 2 {}} ELH {} ELC {} EL-CAND {} EL-PM {} el-count {}
   (el-tick _) (: n (peep el-count 0 0) (pin el-count 0 (n + 1), n))
   (el-cat a b) (a @ (x . u) (x . el-cat u b) b)
   (el-app f a) (vog [['f f] ['a a]] '(f a))
   (el-fresh d) (intern ("ez" + show d))
   ; a level reads as the binder that holds it, else as a binder the readback made
   (el-nm en k) (en @ ([x v] . u) (v @ ['nv j] (j = k ? x (el-nm u k)) (el-nm u k)) (el-fresh k))

   ; --- readback; s is [value name], a scrutinee to abstract ---
   (el-rb en s d v) (el-rbw en s d v 1)
   ; w 0: a written term was already sought for this value, under a glue it wore
   (el-rbw en s d v w)
   (? (two? s && two? v && conv d v <s) (s 1)
      (atom? v) v
      (gl? v) (: u (ung v) (atom? u ? u (el-gl en s d v w)))
      (: R (el-rb en s d)
         wf (w && peep ELH 2 0 = 2 && !(two? s) && peep ELC 1 0 == en ? (el-wfold en d v) ())
         fd (two? wf || peep ELH 2 0 = 1 ? () (el-refold en R s d v))
       (? (two? wf) <wf
          (two? fd) <fd
       (: 
         (under c) (el-rb en s (d + 1) (c ['nv d]))
         ; a binder of known type, held for a checked refold under it
         (underA A c) (el-bind (el-fresh d) A ['nv d] (_ \ under c))
         ; a method's binders typed by its recursor, so a fold under them can be checked
         (lamA A f) (? (two? A && peep ELH 2 0 = 2) (ung f @ ['lam c] ['lam (el-fresh d) (underA A (capp c))] (R f)) (R f))
         (stepA P c)
         (? (peep ELH 2 0 = 2)
            (ung c @ ['lam c1]
             ['lam (el-fresh d) (el-bind (el-fresh d) 'nat ['nv d] (_ \ capp c1 ['nv d] @
               ['lam c2] ['lam (el-fresh (d + 1)) (el-bind (el-fresh (d + 1)) (el-app P ['nv d]) ['nv (d + 1)]
                                                    (_ \ el-rb en s (d + 2) (capp c2 ['nv (d + 1)])))]
               c2 (el-rb en s (d + 1) c2)))]
             (R c))
            (R c))
       (v @
        ['nv k] (charm? k ? (el-nm en k) (peep (EL 0) k 0 @ m (two? m ? (R <m) k)))
        ['lam c] ['lam (el-fresh d) (under (capp c))]
        ['pi A q] ['pi (el-fresh d) (R A) (underA A (capp q))]
        ['sig A q] ['total2 (el-fresh d) (R A) (underA A (capp q))]
        ['coprod A B] ['coprod (R A) (R B)]
        ['paths A a b] ['paths (R A) (R a) (R b)]
        ['succ n] ['succ (R n)]
        ['chain a b] ['tpair (R a) (R b)]
        ['i1 a] ['ii1 (R a)]
        ['i2 b] ['ii2 (R b)]
        ['refl a] ['idpath (R a)]
        ['na f a] (el-res f @ ['lam _] (R (el-app (el-res f) a)) [(R f) (R a)])
        ['np1 w] (el-res w @ ['chain a _] (R a) ['pr1 (R w)])
        ['np2 w] (el-res w @ ['chain _ b] (R b) ['pr2 (R w)])
        ['nnr P z c m] ['nat_rect (lamA 'nat P) (R z) (stepA P c) (R m)]
        ['nbr P x y w] ['bool_rect (lamA 'bool P) (R x) (R y) (R w)]
        ['nur P x w] ['unit_rect (R P) (R x) (R w)]
        ['ncr P f g w] (ung (el-vty en d w) @ ['coprod A B] ['coprod_rect (lamA ['coprod A B] P) (lamA A f) (lamA B g) (R w)]
                         ['coprod_rect (R P) (R f) (R g) (R w)])
        ['ner P w] ['empty_rect (R P) (R w)]
        ['njr P r e] ['paths_rect (R P) (R r) (R e)]
        ['U l] ['UU l]
        (scare 'el-readback v))))))

   ; --- refolds: a value that is a head's unfolding, its arguments found by matching, reads as
   ; --- that head: the statement's heads and those of elfold ---
   (el-m en d0 d p v)
   (: x (el-res p) y (el-res v)
    (x @ ['na f a] (el-res f @
           ['lam _] (el-m en d0 d (el-app (el-res f) a) y)
           g (el-pm? g ? (el-mho en d0 d g a y) (el-mst en d0 d x y)))
         (el-mst en d0 d x y)))
   (el-mst en d0 d x y)
   (? (el-same? x y) 1
      (el-pm? x) (el-esc d0 d d y ? 0 (el-solve x y))
      (two? x && two? y) (<x == <y && (<x = 'clo ? (el-m en d0 (d + 1) (<>x ['nv d]) (<>y ['nv d]))
                                        (: (go u w) (? (two? u && two? w) (el-m en d0 d <u <w && go >u >w) (u == w)) (go >x >y))))
      (x == y))
   ; ?f a: ?f is y with a abstracted, as a motive is
   (el-mho en d0 d g a y)
   (: z (el-fresh d)
      was (peep ELH 2 0)
      t (pin ELH 2 1, el-rb en [a z] (d + 1) y)
      v (pin ELH 2 was, el-vof (el-env en d) ['lam z t])
    (el-esc d0 d d v ? 0 (el-solve g v)))
   (el-env en d) (: (go j) (j < d ? ([(el-fresh j) ['nv j]] . go (j + 1)) en) (go 0))
   ; a level the match went under may not leave it. a name brings one only by its operands
   (el-esc d0 d e v0)
   (: v (gl? v0 && !(any (el-esc d0 d e) (gargs v0)) ? 0 (ung v0))
    (v @ ['nv j] (charm? j && d0 <= j && j < d)
         ('clo . f . _) (el-esc d0 d (e + 1) (f ['nv e]))
         (two? v && (el-esc d0 d e <v || el-esc d0 d e >v))))
   ; a head's pattern is built once, its metavariables cleared for each match
   (el-patc t f T)
   (: c (EL 1 t)
    (two? c ? (each (c 1) (m \ pin (EL 0) (m 1) 0), c) (el-pat f T @ r (pin (EL 1) t r, r))))
   (el-pat f T)
   (: (go f T i ms)
      (ung T @ ['pi _ q] (: m ['nv (el-pmv i)]
                      (pin (EL 0) (m 1) 0, go (el-app f m) (capp q m) (i + 1) (m . ms)))
           [(ung f) (rev ms)])
    (go f T 0 ()))
   ; a head whose own body holds the scrutinee would hide it from the motive
   ; conv is asked only of a value with s's own tag
   (el-has d s v)
   (? (gl? v) (el-has d s (ung v))
      (atom? v) 0
      (<v = 'clo) (el-has (d + 1) s (<>v ['nv d]))
      ((!(two? s) || <v == <(ung s)) && conv d v s || any (el-has d s) >v))
   (el-hides s d v ms) (two? s && el-has d <s v && !(any (el-has d <s) (map el-res ms)))
   (el-refold en R s d v)
   (: (go cs)
      (cs @ ([t f T tag _] . u)
       (? (two? v && <v == tag)
          (el-patc t f T @ [p ms]
           (? (el-m en d d p v && !(two? (filter (el-meta? * el-res) ms)) && !(el-hides s d v ms))
              (: ft (ms @ () t (el-cat (two? t ? t [t]) (map R (map el-res ms))))
               (el-tyok en d ft ? [ft] (go u)))
              (go u)))
          (go u))
       ())
    (two? v ? (go (el-cfor v)) ()))
   ; the candidates a value's head may refold to, in their order: by tag and the name heading an
   ; application or a constant, a pattern headed by its own variable tried with every name.
   ; laid once for each candidate list
   (el-hd x) (x @ ['na f _] (el-hd (el-res f)) ['nv k] (el-pm? x ? '* k) '*)
   (el-ckey v0) (: v (ung v0) (<v = 'na || <v = 'nv ? [<v (el-hd v)] [<v '*]))
   (el-cmerge a b) (? (atom? a) b (atom? b) a (<a 0 < <b 0) (<a . el-cmerge >a b) (<b . el-cmerge a >b))
   (el-cfor v)
   (: cs (ELH 0) c (ELH 'cfor)
      ix (two? c && <c == cs ? (c 1)
          (: t {}
             (lay i u) (u @ (e . w) (: k (el-patc (e 0) (e 1) (e 2) @ [p _] (el-ckey p))
                                     (pin t k ([i e] . peep t k ()), lay (i + 1) w)) ())
           (lay 0 cs, each (keys t) (k \ pin t k (rev (t k))), pin ELH 'cfor [cs t], t)))
      k (el-ckey v)
    (map caup (k 1 == '* ? (ix k) (el-cmerge (ix k) (ix [<k '*])))))
   ; a glue of a head the refolds may read as, given its operands and its value still of its
   ; unfolding's tag, reads as that head with no match. else its value reads back
   (el-gl en s d v w)
   (: nm (v 1) as (rev (gargs v))
      wt (w && peep ELH 2 0 = 2 && !(two? s) && peep ELC 1 0 == en ? (el-wfold en d v) ())
      g (peep ELH 2 0 = 1 ? () (el-garity nm))
      k (g @ [k tg] (: u (ung v) (two? u && <u == tg ? k ())) ())
      ft (two? wt || !(charm? k) || #as < k || el-hides s d (v 3) as ? () (as @ () nm (nm . map (el-rb en s d) as)))
    (? (two? wt) <wt
       (ft != () && el-tyok en d ft) ft
       (el-rbw en s d (v 3) 0)))
   ; each head's operand count and its unfolding's tag, a head the refolds name by itself
   (el-garity nm)
   (: cs (peep ELH 0 ()) c (peep ELH 'garity ())
      ix (two? c && <c == cs ? (c 1)
          (: t {} _ (each cs (e \ nom? (e 0) ? (el-patc (e 0) (e 1) (e 2) @ [p ms] (pin t (e 0) [#ms <p])) ()))
           (pin ELH 'garity [cs t], t)))
    (peep ix nm ()))
   ; under ELH 2 = 2 a refold stands only if it infers in the goal's context and the binders read
   ; back under it; a level of no known type refuses it
   ; a written term of the goal or a hypothesis, convertible to v: the smallest reads for it
   (el-wfold en d v)
   (: (go cs) (cs @ ([t w _ _] . u) (wtry (_ \ conv d v w && el-tyok en d t) ? [t] (go u)) ())
    (go (el-wfor v)))
   ; the written terms whose key may meet v's, smallest first: laid once for each list
   (el-wfor v)
   (: cs (peep ELC 3 ()) c (peep ELC 'wfor ())
      ix (two? c && <c == cs ? (c 1)
          (: t {}
             (put k x) (pin t k (x . peep t k ()))
             (lay i u) (u @ (e . w) (: k (e 2) (put k [i e], put <k [i e], lay (i + 1) w)) ())
           (lay 0 cs, each (keys t) (k \ pin t k (rev (t k))), pin ELC 'wfor [cs t], t)))
      k (el-wkey v)
    (map caup (k 1 @ '* (ix <k) (el-cmerge (ix k) (ix [<k '*])))))
   ; a value's tag, and a neutral's head variable as conv compares it: neutrals of two heads differ
   (el-wkey v) (: u (ung v) (? (atom? u) [u '*] (<u = 'na || <u = 'nv) [<u (el-whd u)] [<u '*]))
   (el-whd x) (ung x @ ['na f _] (el-whd f) ['nv k] k '*)
   (el-tyok en d t)
   (peep ELH 2 0 != 2 || (peep ELC 1 0 == en && (trap (_ \ (el-inf2 en d t, 1)) 0 (_ \ _ \ 0))))
   (el-inf2 en d t) (: bs (ELC 2) (inf (el-cat (map (b \ [<b (b 1)]) bs) (peep ELC 0 ())) (el-cat (map (b \ [<b (b 2)]) bs) en) d t))
   ; a neutral's type, where a script can say: its readback inferred in the goal's context
   (el-vty en d v)
   (? (peep ELH 2 0 = 2 && peep ELC 1 0 == en) (trap (_ \ el-inf2 en d (el-rb en 0 d v)) 0 (_ \ _ \ ())) ())
   ; a head's candidate is laid once while its definition stands: a name, its GLOB entry the key
   (el-cand t)
   (: g (peep GLOB (two? t ? <t t) 0) c (atom? t ? (peep EL-CAND t ()) ())
    (? (!(two? g)) ()
       (two? c && <c == g) (c 1)
     (: f (ung (vog 0 t)) T (el-ty 0 0 0 t)
        r (el-pat f T @ [p _] (two? p && !(el-meta? p) ? [[t f T <p (el-size 0 p)]] ()))
      (atom? t ? (pin EL-CAND t [g r]), r))))
   ; the larger unfolding first: a head reads before the heads it is made of
   ; a value's nodes, unfolded, counted no further than 20000: only an order is asked of it
   (el-size d v)
   (: (go d v n)
      (? (n >= 20000) n
         (gl? v) (go d (ung v) n)
         (atom? v) (n + 1)
         (<v = 'clo) (go (d + 1) (<>v ['nv d]) n)
         (go d >v (go d <v n)))
    (go d v 0))
   (el-ins c l) (l @ (x . u) (x 4 > c 4 ? (x . el-ins c u) (c . l)) [c])
   (el-heads t)
   (? (nom? t) (two? (peep GLOB t 0) ? [t] ())
      (atom? t) ()
      (catmap el-heads t))
   (el-uniq l) (l @ (x . u) (: w (el-uniq u) (memq x w ? w (x . w))) ())
   ; (bdec h ..): a bool goal b = true or false, or any goal a hypothesis refutes, from hypotheses
   ; e = true or false. the atoms are what andb, orb, negb and a bool-valued bool_rect leave; each
   ; is split by ifb, largest first, under the hypotheses generalized, until a leaf is rfl or absurd
   (el-bdec cx R G t hs)
   (: (nm? h) (atom? h && two? (assq h cx))
      zs (map (i \ intern ("bdh" + show i)) ^(#hs))
      (lets u v) (u @ (h . w) ['let <v h (lets w >v)] ('bdec . zs))
      (side T) (T @ ['paths 'bool e c] ((c = 'true || c = 'false) ? [e c] ()) ())
      (ite e) (e @ ['bool_rect ['lam _ 'bool] x y c] [c x y] ['andb a b] [a b 'false] ['orb a b] [a 'true b]
                   ['negb a] [a 'false 'true] ())
      (look e s) (s @ ([k v] . w) (k = e ? v (look e w)) 'u)
      (ev e s) (? (e = 'true) 1 (e = 'false) 0 (two? (ite e)) (ev3 (ite e) s) (look e s))
      ; an unknown condition leaves the term stuck, whatever its arms say
      (ev3 i s) (: c (ev <i s) (c @ 1 (ev (i 1) s) 0 (ev (i 2) s) 'u))
      (ats e) (? (e = 'true || e = 'false) () (two? (ite e)) (catmap ats (ite e)) [e])
      (uniq l) (l @ (x . u) (: w (uniq u) (any (= x) w ? w (x . w))) ())
      (lams u b) (u @ (h . w) ['lam h (lams w b)] b)
    (? (G == 0) (scare 'el-bdec-goal t)
       (any (h \ !(nm? h)) hs) (lets hs zs)
     (: hy (map (h \ side (R (assq h cx 1)) @ p (two? p ? (h . p) (scare 'el-bdec-shape [t h]))) hs)
        gl (side (R G))
        as (map (p \ p 1) (sort (map (a \ [(0 - #(show a)) a]) (uniq (catmap ats (el-cat (two? gl ? [<gl] ()) (map caup hy)))))))
        (bad u s) (u @ ([h e c] . w) (: v (ev e s) (? (v = 1 && c = 'false) ['absurd ['nopathstruetofalse h]]
                                                       (v = 0 && c = 'true) ['absurd ['nopathsfalsetotrue h]] (bad w s))) ())
        ; a leaf under a split takes the hypotheses it generalized; one at the top uses them in place
        (tree u s top)
        (: b (bad hy s) g (two? gl ? (ev <gl s) 'u) want (two? gl && gl 1 = 'true)
           (leaf x) (top ? x (lams hs x))
         (? (two? b) (leaf b)
            (two? gl && g = want) (leaf 'rfl)
            (two? gl && g = 1 - want && all (p \ ev (p 1) s != 'u) hy) (scare 'el-bdec-false [t s])
            (two? u) ['ifb <u ['lam 'bde (tree >u ([<u 1] . s) 0)] ['lam 'bde (tree >u ([<u 0] . s) 0)]]
            (scare (two? gl && g = 1 - want ? 'el-bdec-false 'el-bdec-stuck) [t s])))
        r (tree as () 1)
      (two? hs && two? r && <r == 'ifb ? ['rev hs (tree as () 0)] r))))
   ; (noconf h): any goal, from h : a = b where a and b start with different constructors.
   ; h goes through a map to bool that is true on a's constructor alone
   (el-noconf cx en d R G t h)
   (: h2 (el-inf cx en d h)
      (hd x) (two? x ? (hd <x) x)
      (spine x) (x @ [f a] (el-cat (spine f) [a]) [x])
      (con x) (charm? x ? (x @ 0 'zero 'succ) (hd x))
      (lams k b) (k < 1 ? b ['lam (intern ("ncv" + show k)) (lams (k - 1) b)])
      (tf c ca) (c == ca ? 'true 'false)
    (G @ 0 (scare 'el-noconf-goal t)
     (el-ty cx en d h2 @
      ['paths T a b]
       (: Ts (R T) ca (con (R a)) cb (con (R b)) Tn (hd Ts) ps >(spine Ts)
          P ['lam 'ncq 'bool]
          D (Tn @ 'nat ['nat_rect P (tf 'zero ca) (lams 2 (tf 'succ ca)) 'ncw]
                  'bool ['bool_rect P (tf 'true ca) (tf 'false ca) 'ncw]
               (peep RECT (intern "\(Tn)_rect") 0 @ [np nc ni ct]
                (ni > 0 ? (scare 'el-noconf-indexed t)
                 (el-cat ((intern "\(Tn)_rect") . ps)
                  (P . el-cat (map (k \ k @ [c _ fs] (lams (#fs + #(filter (f \ f 1 != 0) fs)) (tf c ca))) ct) ['ncw])))
                (scare 'el-noconf-type [t Ts])))
        (? (ca == cb) (scare 'el-noconf-same [t ca])
         ['absurd ['nopathstruetofalse ['maponpaths Ts 'bool ['lam 'ncw D] (R a) (R b) h]]]))
      (scare 'el-noconf t))))
   ; (lin h ..): a <= b, b < a or a = b over nat, as natgtb or paths, or any goal the facts refute,
   ; from facts of those forms. an atom is what add, succ, a numeral and a numeral's multiple
   ; leave; fourier-motzkin finds a multiple of each fact whose sum lsound shows impossible
   (el-lin cx en d R G t hs)
   (: (no w) (scare 'el-lin [t (R G) w])
      ; a term read back passes as it is, laid folded where a fold checks
      (fo a) (: was (peep ELH 2 0) r (trap (_ \ (pin ELH 2 0, R (el-vof en a))) 0 (_ \ _ \ a)) (pin ELH 2 was, r))
      (X e) (charm? e ? e ['el-raw (fo e)])
      (emb T) <(filter (conv d T * cap) (ELH 5))
      (fact h) (el-ty cx en d (el-inf cx en d h) @
                ['paths T a b]
                 (: Tr (R T) ar (R a) br (R b)
                  (Tr @ 'nat [['req ar br h] ['rqe ar br h]]
                        'bool (gtb ar @ [x y] (br @ 'false [['rle x y h]] 'true [['rgt x y h]] (no [h ar br])) (no [h ar br]))
                     (emb T @ [_ to _] (fact [to (X ar) (X br) h]) (no h))))
                (no h))
      ; natgtb n m reads back as its nat_rect over n applied to m, or with n a numeral k as k nat_rects
      ; down m and its predecessors
      (gtb e) (e @ ['natgtb x y] [x y] [['nat_rect ['lam _ ['pi _ 'nat 'bool]] ['lam _ 'false] _ x] y] [x y] ['nat_rect ['lam _ 'bool] 'true ['lam j ['lam _ u]] m] (gtk u j 1 @ 0 () k [k m]) ())
      (gtk u j k) (? (u == 'false) k
                     (u @ ['nat_rect ['lam _ 'bool] 'true ['lam i ['lam _ v]] q] (q == j ? (gtk v i (k + 1)) 0) 0))
      fs (catmap fact hs)
      (num? e) (charm? e && e >= 0)
      ; a value reads back normal: add's nat_rect over its first, and a numeral's multiple's
      (sstep? s) (s @ ['lam _ ['lam r ['succ q]]] (q == r) 0)
      (oc v e) (? (e == v) 1 (atom? e) 0 (any (oc v) e))
      ; binders renamed by their nesting, so an atom read at two depths is one atom
      (lk v m) (m @ ([a b] . r) (a == v ? b (lk v r)) v)
      (al e) (: (go e m k) (e @ ['lam v b] (: w (intern "lnb\(k)") ['lam w (go b ([v w] . m) (k + 1))])
                               [('pi || 'total2) v t b] (: w (intern "lnb\(k)") [(e 0) w (go t m k) (go b ([v w] . m) (k + 1))])
                               (atom? e ? (lk e m) (map (x \ go x m k) e)))
                (go e () 0))
      (cn e) (e @ ['succ x] ['succ (cn x)]
                  ['nat_rect ['lam _ 'nat] m s n]
                   (? (sstep? s) ['add (cn n) (cn m)]
                      (m == 0 && (s @ ['lam i ['lam pm ['nat_rect ['lam _ 'nat] k s2 q]]] (q == pm && sstep? s2 && !(oc i k) && !(oc pm k)) 0))
                       ['mul (cn n) (cn ((s 2) 2 2))]
                      e)
                  e)
      (ats e) (e @ ['succ x] (ats x) ['add a b] (el-cat (ats a) (ats b))
                   ['mul a b] (? (num? a) (ats b) (num? b) (ats a) [e])
                   (num? e ? () [e]))
      (uq l) (l @ (x . u) (: w (uq u) (any (= x) w ? w (x . w))) ())
      (ix e as k) (as @ (x . u) (x = e ? k (ix e u (k + 1))) (no e))
      (vadd u v) (u @ (x . w) (x + <v . vadd w >v) ())
      (vsc c v) (map (* c) v)
      (dn r) (: g (foldl gcd 0 (el-cat (r 0) (r 1))) (g > 1 ? [(map (x \ x // g) (r 0)) (map (x \ x // g) (r 1))] r))
      (ok? r) ((r 0) 0 < 0 && all (x \ x <= 0) >(r 0))
      (wt r) +(r 1)
      (best rs) (sort (map (r \ [(wt r) r]) rs) @ ([_ r] . _) r ())
      (comb p q j) (: a (p 0 j) b (0 - q 0 j) (dn [(vadd (vsc b (p 0)) (vsc a (q 0))) (vadd (vsc b (p 1)) (vsc a (q 1)))]))
      ; an equation, a row whose negation is also a row, eliminates j by substitution and adds no rows
      (twin pos neg) (pos @ (p . w) (: n (map (x \ 0 - x) (p 0)) (filter (q \ q 0 = n) neg) @ (q . _) [p q] (twin w neg)) ())
      (step rs j) (: pos (filter (r \ r 0 j > 0) rs) neg (filter (r \ r 0 j < 0) rs) z (filter (r \ r 0 j == 0) rs)
                    (twin pos neg @ [p q]
                     (el-cat z (el-cat (map (r \ comb p r j) (filter (r \ r != q) neg)) (map (r \ comb r q j) (filter (r \ r != p) pos))))
                     (two? pos ? (el-cat z (catmap (p \ map (q \ comb p q j) neg) pos)) (el-cat z neg))))
      (fm rs j n) (: ok (filter ok? rs)
                   (? (two? ok) ((best ok) 1) (j > n || #rs > 4000) () (fm (step rs j) (j + 1) n)))
      (lams k) (k < 1 ? () (k - 1 . lams (k - 1)))
      ; nlin: each product of non-numerals equals its ring normal form, pnormsound over one env, so a
      ; monomial reads back one way wherever it came from
      (nla e) (e @ ['succ x] (nla x) ['add a b] (el-cat (nla a) (nla b))
                  ['mul a b] (? (num? a) (nla b) (num? b) (nla a) [e]) ())
      (pas e) (e @ ['succ x] (pas x) ['add a b] (el-cat (pas a) (pas b)) ['mul a b] (el-cat (pas a) (pas b)) (num? e ? () [e]))
      ; the env is typed in place, then each proof names it lnenv, which the certificate's let binds
      (ring xs) (: ns (uq (catmap (f \ el-cat (nla (f 1)) (nla (f 2))) xs)) ps (uq (catmap pas ns))
                   (q e) (e @ ['succ x] ['qadd ['qnum 1] (q x)] ['add a b] ['qadd (q a) (q b)] ['mul a b] ['qmul (q a) (q b)]
                              (num? e ? ['qnum e] ['qvar (ix e ps 0)]))
                   pe (foldr (a \ e \ ['lcons 'nat (X a) e]) ['lnil 'nat] ps)
                 [pe (map (f \ nf [(f 0) (f 1) (f 2) ['pnormsound 'lnenv ((f 3) 2)]])
                          (catmap (e \ fact ['pnormsound pe (q e)]) ns))])
      ; a fact is [kind a b proof]; its row says lo <= hi
      (nf f) [(f 0) (al (cn (f 1))) (al (cn (f 2))) (f 3)]
      (lh f) (f 0 @ 'rgt [['succ (f 2)] (f 1)] 'rqe [(f 2) (f 1)] [(f 1) (f 2)])
      (body ex)
      (: xs0 (map nf (el-cat ex fs))
         rg (<t == 'nlin ? (ring xs0) [() ()])
         xs (el-cat xs0 (rg 1))
         as (uq (catmap (f \ el-cat (ats (f 1)) (ats (f 2))) xs))
         n #as m #xs
         (u k c) (map (i \ i = k ? c 0) ^(n + 1))
         (vec e) (e @ ['succ x] (vadd (u 0 1) (vec x)) ['add a b] (vadd (vec a) (vec b))
                      ['mul a b] (? (num? a) (vsc a (vec b)) (num? b) (vsc b (vec a)) (u (1 + ix e as 0) 1))
                      (num? e ? (u 0 e) (u (1 + ix e as 0) 1)))
         (rf e) (e @ ['succ x] ['lsucc (rf x)] ['add a b] ['ladd (rf a) (rf b)]
                     ['mul a b] (? (num? a) ['lmulc a (rf b)] (num? b) ['lmulr (rf a) b] ['lvar (ix e as 0)])
                     (num? e ? ['lnum e] ['lvar (ix e as 0)]))
         rs (map (k \ (: v (lh (xs k)) [(vadd (vec (v 1)) (vsc -1 (vec (v 0)))) (map (= k) ^m)])) ^m)
         c (fm rs 1 n)
         env (foldr (a \ e \ ['lcons 'nat (X a) e]) ['lnil 'nat] as)
         (cert ks) (foldr (k \ r \ [['lcons 'lrow [((xs k) 0) (rf ((xs k) 1)) (rf ((xs k) 2))] (r 0)] ['lcons 'nat (c k) (r 1)]
                                     ['tpair ((xs k) 3) (r 2)]])
                          [['lnil 'lrow] ['lnil 'nat] 'tt] ks)
       ; one lcert: the atoms once, each fact its own proof, the multiples checked by computation
       (c @ () (no ['none as rs])
        (cert (filter (k \ c k > 0) ^m) @ [rows cs H]
         (: p ['lcert env rows cs ['idpath 'true] H] (<t @ 'nlin ['let 'lnenv (rg 0) p] p)))))
      (le a b) ['negnatgthtoleh (X a) (X b) ['lam 'linq (body [['rgt a b 'linq]])]]
    (G @ 0 (scare 'el-lin-goal t)
     (: (ab _) ['absurd (body ())]
      ((R G) @ ['paths 'bool g c] (gtb g @ [a b] (c @ 'false (le a b)
                                                      'true ['lnle2gt (X a) (X b) ['lam 'linq (body [['rle a b 'linq]])]] (ab 0)) (ab 0))
               ['paths 'nat a b] ['isantisymmnatleh (X a) (X b) (le a b) (le b a)]
               'empty (body ())
               (G @ ['paths T _ _] (emb T @ [_ _ fr] ((R G) @ ['paths _ a b] [fr (X a) (X b) (<t . hs)] (ab 0)) (ab 0)) (ab 0))))))
   ; x by t in u; the readback names a binder by its depth, so none shadows x
   (el-subst x t u) (? (u == x) t (atom? u) u (map (el-subst x t) u))
   (elfold ts) (pin ELH 1 (map sugar ts), 1)
   ; (linembed T to from): lin reads a path in T as a nat path by (to a b e), and proves one from a nat
   ; path by (from a b p)
   (linembed T to from) (pin ELH 5 ([(el-vof () T) to from] . peep ELH 5 ()), 1)

   ; the goal with s read as a fresh binder: the motive of an eliminator of s
   (el-motive en d G s)
   (: z (el-fresh d) ['lam z (el-rb en [s z] (d + 1) G)])
   ; ..and in a script, s of type A, a fold under the binder checked by it
   (el-motA en d G s A) (: z (el-fresh d) ['lam z (el-bind z A s (_ \ el-rb en [s z] (d + 1) G))])
   ; ..and in a term, a motive whose folds do not infer under its binder reads back unfolded
   (el-motck cx en d G s A)
   (: M (el-motive en d G s)
    (trap (_ \ (inf ([(M 1) A] . cx) ([(M 1) ['nv d]] . en) (d + 1) (M 2), M)) 0
          (_ \ _ \ (: was (peep ELH 2 0)
                    (trap (_ \ (pin ELH 2 1, el-motive en d G s @ r (pin ELH 2 was, r))) 0
                          (a \ b \ (pin ELH 2 was, scare a b)))))))
   (el-bind x A v th) (: bs (peep ELC 2 ())
                       (trap (_ \ (pin ELC 2 ([x A v] . bs), th 0 @ r (pin ELC 2 bs, r))) 0
                             (a \ b \ (pin ELC 2 bs, scare a b))))

   ; --- the type of an elaborated term ---
   (el-ty cx en d t) (ung (el-ty0 cx en d t))
   (el-ty0 cx en d t)
   (: T (el-ty cx en d) V (el-vof en)
    (? (charm? t) 'nat
       (nom? t) (t @ ('UU || 'nat || 'bool || 'unit || 'empty) 'UU
                     'zero 'nat
                     'tt 'unit
                     ('true || 'false) 'bool
                     (assq t cx @ (_ A) A (GLOB t @ (g . _) g (scare 'uu-unbound t))))
       (atom? t) (scare 'uu-unbound t)
       (t @
        ['pr1 w] (ung (T w) @ ['sig A _] A (scare 'el-pr1 t))
        ['pr2 w] (ung (T w) @ ['sig _ q] (capp q (V ['pr1 w])) (scare 'el-pr2 t))
        ['succ _] 'nat
        ['the A _] (V A)
        ; a part with no type of its own to infer takes a metavariable, which the goal solves
        ['idpath a] (V a @ v ['paths (two? a && memq <a '(lam tpair ii1 ii2) ? (el-hole d) (T a)) v v])
        ['let x a b] (el-ty ([x (T a)] . cx) ([x (V a)] . en) d b)
        ['nat_rect P _ _ w] (el-app (V P) (V w))
        ['bool_rect P _ _ w] (el-app (V P) (V w))
        ['unit_rect P _ w] (el-app (V P) (V w))
        ['coprod_rect P _ _ w] (el-app (V P) (V w))
        ['empty_rect P w] (el-app (V P) (V w))
        (('pi || 'total2 || 'paths || 'coprod) . _) 'UU
        (: (go f as) (as @ (a . u) (ung f @ ['pi _ q] (go (capp q (V a)) u) (scare 'el-not-a-pi t)) f)
         (go (T <t) >t)))))

   ; --- metavariables: neutrals with a name, solved in EL 0 ---
   (el-meta? ['nv k]) (nom? k && peep (EL 0) k 1 = 0)
   (el-hole d) (intern ("em" + show (el-tick 0)) @ k (pin (EL 0) k 0, pin (EL 2) k d, ['nv k]))
   ; a match solves only its pattern's own: a hole solved by matching itself is a cycle
   (el-pm? v) (el-meta? v && peep EL-PM (v 1) 0)
   ; pattern metavariable i, er0 er1 ..: named once
   (el-pmv i) (peep EL-PM i 0 @ k (nom? k ? k (intern ("er" + show i) @ k (pin EL-PM i k, pin EL-PM k 1, k))))
   (el-res v0) (: v (ung v0) (v @ ['nv k] (nom? k ? (peep (EL 0) k 0 @ m (two? m ? (el-res <m) v)) v) v))
   (el-solve v w) (v @ ['nv k] (pin (EL 0) k [w], (peep EL 3 0 @ 0 0 l (pin EL 3 (k . l))), 1) 0)
   ; th's answer, what it solved unsolved again where that is no
   (el-try th) (: was (peep EL 3 0) _ (pin EL 3 ()) r (th 0) s (EL 3)
                (r ? (pin EL 3 (was == 0 ? 0 (el-cat s was)), 1) (each s (k \ pin (EL 0) k 0), pin EL 3 was, 0)))
   (el-same? ['nv k] ['nv j]) (k = j)
   ; a metavariable applied is not first order: it waits for its own argument
   (el-flex? v) (ung v @ ['na f _] (: g (el-res f) (el-meta? g || el-flex? g)) 0)
   ; one value, or one name glued with the very operands, is itself: nothing in it to solve
   (el-uni d a b) (el-un 1 d a b)
   ; two glues of one name try their operands first, unfolding nothing (u 0), then their values. not
   ; where one value alone is a glue: andb true (andb x y) is to match as andb x y
   (el-uns u d as bs) (two? as ? (two? bs && el-un u d <as <bs && el-uns u d >as >bs) (atom? bs))
   (el-un u d a b)
   (? (gl? a && gl? b && <>a == <>b &&
       (: p (gargs a) q (gargs b)
        (el-same-all? p q || gl? (a 3) == gl? (b 3) && #p = #q && el-try (_ \ el-uns 0 d p q)))) 1
   (: x (el-res a) y (el-res b)
    (? (x == y || el-same? x y) 1
       (el-meta? x) (el-solve x y)
       (el-meta? y) (el-solve y x)
       (u == 0 && (gl? a || gl? b)) 0
       (el-flex? x || el-flex? y) (el-flex? x && el-pu d x y || el-flex? y && el-pu d y x)
       (two? x && two? y && <x == <y)
        (<x = 'clo ? (el-un u (d + 1) (<>x ['nv d]) (<>y ['nv d]))
          u == 0 ? (el-uns 0 d >x >y)
          (: (go p w) (two? p && two? w ? (el-un 1 d <p <w, go >p >w) 0) (go >x >y)))
       0)))
   ; ?m x1 .. xn, the xs distinct levels: ?m is y with the xs abstracted, if y names no level
   ; past ?m's own and not ?m itself
   (el-spn v) (el-res v @ ['na f a] (el-spn f @ [m as] [m (el-cat as [a])] ()) g (el-meta? g ? [g ()] ()))
   (el-occ k t) (? (atom? t) (t == k) (any (el-occ k) t))
   (el-pu d x y)
   (el-spn x @ [m as]
    (: js (map (a \ el-res a @ ['nv j] (charm? j ? j -1) -1) as)
       dm (peep (EL 2) (m 1) -1)
       zs (map (i \ intern ("ew" + show i)) ^#js)
       (dist l) (l @ (j . u) (j >= 0 && nelem j u && dist u) 1)
       (lams u t) (u @ (z . w) ['lam z (lams w t)] t)
       (bind u w) (u @ (z . r) ([z ['nv <w]] . bind r >w) ())
     (? (dm < 0 || !(dist js)) 0
        (: was (peep ELH 2 0)
           t (pin ELH 2 1, el-rb (el-cat (bind zs js) (el-env () dm)) 0 d y)
           _ (pin ELH 2 was)
         (? (el-occ (m 1) t || any (j \ nelem j js && el-occ (el-fresh j) t) (map (+ dm) ^(d - dm))) 0
            (el-solve m (el-vof (el-env () dm) (lams zs t)))))))
    0)
   ; a term still naming an open metavariable reads it as that neutral
   (el-metas t) (? (nom? t) (peep (EL 0) t 1 = 0 ? [[t ['nv t]]] ())
                   (two? t) (catmap el-metas t)
                   ())
   (el-vof en t) (vog (el-cat (el-metas t) en) t)
   (el-open? t) (? (nom? t) (peep (EL 0) t 1 = 0)
                   (two? t) (el-open? <t || el-open? >t)
                   0)
   ; a value with its solved metavariables put in place, on the value: an eliminator or a recursor
   ; whose argument moved runs again, a closure zonks what it answers. unchanged, the value itself
   (el-vz v)
   (? (atom? v) v
      (<v = 'nv) (: k (v 1) (? (nom? k) (peep (EL 0) k 0 @ m (two? m ? (el-vz <m) v)) v))
      (<v = 'gl) (: w (el-vz (v 3)) (w == v 3 ? v ['gl (v 1) (_ \ map el-vz (v 2 0)) w]))
      (<v = 'clo) ('clo . el-vz * v 1 . >>v)
      (<v = 'na) (: f (el-vz (v 1)) a (el-vz (v 2)) (f == v 1 && a == v 2 ? v (el-vre f a)))
      (<v = 'succ) (vsucc (el-vz (v 1)))
      (: u (map el-vz v)
       (el-same-all? u v ? v
        (u @ ['nnr P z s m] (donr P z s m) ['nbr P x y w] (dobr P x y w) ['nur P x w] (dour P x w)
             ['ncr P f g w] (docr P f g w) ['njr P r e] (dojr P r e) ['np1 w] (dop1 w) ['np2 w] (dop2 w) u))))
   (el-same-all? u v) (? (two? u && two? v) (<u == <v && el-same-all? >u >v) (u == v))
   ; f a, a stuck recursor's spine applied afresh; a glue keeps its name
   (el-vre f a)
   (? (two? f && <f == 'gl) ['gl (f 1) (_ \ (a . (f 2) 0)) (el-vre (f 3) a)]
   (: (spn f as) (f @ ['na g b] (spn g (b . as)) h [h as])
    (spn f [a] @ [h as] (h @ ['nv k] (? (nom? k && two? (peep RECT k 0)) (foldl vapp (vof-sym () k) as) (vapp f a)) (vapp f a)))))
   ; the open metavariables a value's readback would name, found on the value: solved ones
   ; followed, a solved head applied, binders opened at fresh levels
   (el-vmetas d v)
   (: u (el-res v)
    (? (atom? u) ()
       (<u = 'nv) (el-meta? u ? [[(u 1) u]] ())
       (<u = 'clo) (el-vmetas (d + 1) (<>u ['nv d]))
       (<u = 'na) (el-res (u 1) @ ['lam _] (el-vmetas d (el-app (el-res (u 1)) (u 2)))
                    (el-cat (el-vmetas d (u 1)) (el-vmetas d (u 2))))
       (catmap (el-vmetas d) >u)))
   ; an unknown left in a value: a name brings one only by its operands
   (el-vopen? d v)
   (: u (gl? v && !(any (el-vopen? d) (gargs v)) ? 0 (el-res v))
    (? (atom? u) 0
       (<u = 'nv) (el-meta? u)
       (<u = 'clo) (el-vopen? (d + 1) (<>u ['nv d]))
       (<u = 'na) (el-res (u 1) @ ['lam _] (el-vopen? d (el-app (el-res (u 1)) (u 2))) (el-vopen? d (u 1) || el-vopen? d (u 2)))
       (any (el-vopen? d) >u)))

   ; --- a spine: every argument a metavariable, then the goal, then each argument as its type
   ; --- is known, and one that needs a goal waits for a later argument to give it ---
   (el-spine cx en d t G)
   (: h (el-inf cx en d <t) Ht (el-ty cx en d h) as >t
      ms (map (_ \ (intern ("em" + show (el-tick 0))) @ k (pin (EL 0) k 0, pin (EL 2) k d, ['nv k])) as)
      (at T vs) (vs @ (v . u) (ung T @ ['pi A q] (u @ () [A (capp q v)] (at (capp q v) u))
                                 (scare 'el-not-a-pi t)) T)
      (dom i) (: (go T vs j) (ung T @ ['pi A q] (j = i ? A (go (capp q <vs) >vs (j + 1))) (scare 'el-not-a-pi t))
               (go Ht ms 0))
      (res _) (: (go T vs) (vs @ (v . u) (ung T @ ['pi _ q] (go (capp q v) u) (scare 'el-not-a-pi t)) T)
             (go Ht ms))
      Z el-vz
      ts {}
      (hole? a) (a = '_)
      (needs-goal? a) (two? a && memq <a '(lam tpair ii1 ii2 rev ind nind cases ifb rw rfl absurd by))
      ; once nothing else moves, a lambda takes a goal open past its binder in this spine's
      ; holes alone: its body's type then solves them
      (hk _) (catmap 1 (map (i \ as i == '_ ? [((ms i) 1)] ()) (jot #as)))
      (late? D) (ung D @ ['pi A _] (!(el-vopen? d A) && (: k (hk 0) (two? k && all (m \ elem <m k) (el-vmetas d D)))) 0)
      (lam? a) (two? a && <a == 'lam)
      (try late i a)
      (? (two? (peep ts i 0) || hole? a || late && !(lam? a)) 0
         (: D0 (dom i) open (el-vopen? d D0)
          (? (open && !(late && late? D0)) (? (needs-goal? a || a = 'rfl) 0
               (: D (Z D0) b (el-inq cx en d a D) (pin ts i [b], el-uni d D (el-ty cx en d b), el-solve (ms i) (el-vof en b), 1)))
             (: b (el cx en d a (Z D0)) (pin ts i [b], el-solve (ms i) (el-vof en b), 1)))))
      (pass late) (: (go i u n) (u @ (a . w) (go (i + 1) w (n + try late i a)) n) (go 0 as 0))
      (loop _) (pass 0 > 0 || pass 1 > 0 ? (loop 0) 0)
      (arg i a) (peep ts i 0 @ b (two? b ? <b (hole? a ?
                   (el-rb en 0 d (Z (ms i)) @ b (el-open? b ? (scare 'el-hole [t i]) b))
                   (scare 'el-stuck [t i]))))
      (terms _) (: (go i u) (u @ (a . w) ((arg i a) . go (i + 1) w) ()) (go 0 as))
     (G == 0 ? 0 (el-uni d (res 0) G), loop 0, h . terms 0))

   ; a family's type, its name and params
   (el-fam v u) (el-res v @ ['na f a] (el-fam f (a . u)) ['nv nm] (charm? nm ? () [nm u]) ())

   (el-inf cx en d t) (el-inq cx en d t 0)
   (el-inq cx en d t G) (two? t && (!(memq <t '(pi total2 paths coprod succ idpath nat_rect bool_rect unit_rect coprod_rect empty_rect paths_rect)) || el-rec? t) ? (el cx en d t G) t)
   ; a recursor laid whole passes as it is, but one with a script inside checks its methods by its motive
   (el-by? t) (two? t && (memq <t '(by sym trans cong rw lin nlin) || el-by? <t || el-by? >t))
   (el-rec? t) (two? t && memq <t '(nat_rect bool_rect unit_rect coprod_rect paths_rect) && el-by? t)
   (el-rec cx en d t)
   (: M (x \ vog [['M (el-vof en x)]])
      (Mw P e) (vog (el-cat [['M (el-vof en P)]] e))
      (tyof w) (: w2 (el-inf cx en d w) [w2 (el-ty cx en d w2)])
    (t @ ['nat_rect P z s w] ['nat_rect P (el cx en d z (M P '(M 0))) (el cx en d s (M P '(pi j nat (pi ih (M j) (M (succ j))))))
                               (el cx en d w 'nat)]
         ['bool_rect P a b w] ['bool_rect P (el cx en d a (M P '(M true))) (el cx en d b (M P '(M false))) (el cx en d w 'bool)]
         ['unit_rect P a w] ['unit_rect P (el cx en d a (M P '(M tt))) (el cx en d w 'unit)]
         ['coprod_rect P f g w]
          (tyof w @ [w2 ['coprod A B]] ['coprod_rect P (el cx en d f (Mw P [['A A]] '(pi a A (M (ii1 a)))))
                                                       (el cx en d g (Mw P [['B B]] '(pi b B (M (ii2 b))))) w2]
                    (scare 'el-rec t))
         ['paths_rect P r e]
          (tyof e @ [e2 ['paths _ a _]] ['paths_rect P (el cx en d r (Mw P [['a a]] '(M a (idpath a)))) e2] (scare 'el-rec t))))

   ; --- check against the goal ---
   (el cx en d t G0)
   (: G (ung G0)
   (: R (el-rb en 0 d)
      A (x \ el-inf cx en d x)
      Ty (x \ el-ty cx en d x)
      Sp (x \ el-spine cx en d x G)
      V (el-vof en)
    (t @
     ['lam x b] (G @ ['pi A1 q] (['nv d] @ fr ['lam x (el ([x A1] . cx) ([x fr] . en) (d + 1) b (capp q fr))])
                     (scare 'el-lam-needs-pi t))
     ['tpair a b] (G @ ['sig A1 q] (el cx en d a A1 @ a2 ['tpair a2 (el cx en d b (capp q (V a2)))])
                       (scare 'el-tpair t))
     ['ii1 a] (G @ ['coprod A1 _] ['ii1 (el cx en d a A1)] (scare 'el-ii1 t))
     ['ii2 b] (G @ ['coprod _ B1] ['ii2 (el cx en d b B1)] (scare 'el-ii2 t))
     'rfl (G @ ['paths _ a _] ['idpath (R a)] (scare 'el-rfl t))
     ['absurd e] ['fromempty (R G) (el cx en d e 'empty)]
     ['sym p] (Sp ['pathsinv0 '_ '_ '_ p])
     ['trans p q] (Sp ['pathscomp0 '_ '_ '_ '_ p q])
     ['cong f p] (Sp ['maponpaths '_ '_ f '_ '_ p])
     ['rw e h] (: e2 (A e)
                (ung (Ty e2) @ ['paths A1 x y]
                 (: M (el-motck cx en d G y A1) Mv (V M)
                  ['transportf (R A1) M (R x) (R y) e2 (el cx en d h (el-app Mv x))])
                 (scare 'el-rw t)))
     ['rev hs b]
      (: ns (two? hs ? hs [hs])
         (wrap u) (u @ (h . w) ['pi h (R (assq h cx 1)) (wrap w)] (R G))
       (: Gt (wrap ns) (el cx en d b (V Gt) . ns)))
     ; the atoms are picked from an unfolded reading, where no definition hides one; the tree reads folded
     ('bdec . hs) (: was (peep ELH 2 0)
                     r (trap (_ \ (pin ELH 2 1, el-bdec cx R G t hs)) 0 (a \ b \ (pin ELH 2 was, scare a b)))
                   (pin ELH 2 was, el cx en d r G))
     ['noconf h] (el cx en d (el-noconf cx en d R G t h) G)
     ; read back unfolded: a normal form is one spelling, where a fold may hide what another shows
     (('lin || 'nlin) . hs) (: was (peep ELH 2 0)
                    r (trap (_ \ (pin ELH 2 1, el cx en d (el-lin cx en d R G t hs) G)) 0 (a \ b \ (pin ELH 2 was, scare a b)))
                  (pin ELH 2 was, r))
     'lin (el cx en d ['lin] G)
     'nlin (el cx en d ['nlin] G)
     ; a method per constructor, nat's and bool's too
     ('ind . lms)
      (: l <lms ms >lms l2 (A l) T (Ty l2) b (el-res T) M (el-motck cx en d G (V l2) T)
       (? (memq b '(nat bool)) (el-rec cx en d (el-cat [(intern "\(b)_rect") M] (el-cat ms [l2])))
        (el-fam T () @ [nm ps]
         (Sp (el-cat (intern "\(nm)_rect" . map R ps) (['el-raw M] . el-cat ms [l2])))
         (scare 'el-ind t))))
     ['cases w f g]
      (: w2 (A w)
       (ung (Ty w2) @ ['coprod A1 B1]
        (: M (el-motck cx en d G (V w2) ['coprod A1 B1]) Mv (V M)
           e2 [['A A1] ['B B1] ['M Mv]]
         ['coprod_rect M (el cx en d f (vog e2 '(pi a A (M (ii1 a)))))
                         (el cx en d g (vog e2 '(pi b B (M (ii2 b))))) w2])
        (scare 'el-cases t)))
     ['ifb c f g]
      (: c2 (A c)
       (Sp ['ldest c2 ['el-raw (el-motck cx en d G (V c2) 'bool)] f g]))
     ['nind n z c]
      (: n2 (A n) M (el-motck cx en d G (V n2) 'nat) Mv (V M) e2 [['M Mv]]
       ['nat_rect M (el cx en d z (vog e2 '(M 0))) (el cx en d c (vog e2 '(pi j nat (pi ih (M j) (M (succ j)))))) n2])
     ['let x a b] (: a2 (A a) ['let x a2 (el ([x (Ty a2)] . cx) ([x (V a2)] . en) d b G)])
     ['the T b] ['the T (el cx en d b (V T))]
     ['pr1 w] ['pr1 (A w)]
     ['pr2 w] ['pr2 (A w)]
     ['el-raw u] u
     ('by . ts) (: w (peep ELH 4 ()) _ (pin ELH 4 ()) (tclose ts [cx en d G [w ()]]))
     (? (atom? t) t
        (el-rec? t) (el-rec cx en d t)
        (memq <t '(pi total2 paths coprod succ idpath nat_rect bool_rect unit_rect coprod_rect empty_rect paths_rect)) t
        (Sp t)))))

   ; it elaborates with UU : UU, as it is untrusted; defq checks its term with universes
   (elq nm T0 t0)
   ; each its own metavariables and patterns, so none outlives it
   (: _ (pin EL 0 {}, pin EL 1 {}, pin EL 2 {}, pin EL 3 0, pin GLUE 0 1)
      was (univ 0)
      T (sugar T0)
      t (trap (_ \ (: G (chk 0 0 0 T 'UU, pin ELH 0 (foldl (l \ c \ el-ins c l) () (catmap el-cand (el-uniq (el-cat (el-heads T) (peep ELH 1 ()))))), vog 0 T)
                     (pin ELH 4 T, el 0 0 0 (sugar t0) G))) 0
               (a \ b \ (univ was, pin ELH 4 (), pin GLUE 0 0, scare a b)))
      _ (pin ELH 4 (), pin GLUE 0 0)
      _ (univ was)
      ; a level var read back stays bare in the term made: defq gives it its own
      (strip u) (? (two? u) (u @ ['UU l] (charm? l ? u 'UU) (map strip u)) u)
      t1 (strip t)
      dq defq                                      ; by value: the defq macro would quote nm T t1
    (pin ELT nm t1, dq nm T t1))

   ; --- tactics: a goal is [cx en d G W], a tactic answers [goals just], just the goal's term from
   ; --- its goals' terms in order. untrusted as the rest: (by t ..) is a term el lays for defq
   (tg-show g) (g @ [cx en d G _] (pin ELC 0 cx, pin ELC 1 en, el-rb en 0 d G))
   ; --- W is [Wg Wh]: the goal as written (() where none is known) and each hypothesis's written
   ; --- type. a value convertible to a written term reads back as it ---
   (wfree x t) (? (atom? t) (t == x) (any (wfree x) t))
   (wbind? t) (two? t && memq <t '(pi lam total2 let) && two? >t)
   ; y by t in u; a binder that would capture t's names scares
   (wsub y t u)
   (? (atom? u) (u == y ? t u)
      (wbind? u)
       (: x (u 1) ps >>u b <(rev ps) os (rev >(rev ps))
        (? (x == y) ([<u x] + map (wsub y t) os + [b])
           (wfree x t && wfree y b) (scare 'w-capture u)
           ([<u x] + map (wsub y t) ps)))
      (map (wsub y t) u))
   (wtry th) (trap th 0 (_ \ _ \ ()))
   (wapp M t) (M @ ['lam z b] (wtry (_ \ wsub z t b)) ())
   ; the compound subterms of t naming no binder of t's own
   (wsubs t)
   (: (go t bs) (? (atom? t) ()
                   (el-cat (any (b \ wfree b t) bs ? () [t])
                           (? (wbind? t) (: ps >>t (el-cat (catmap (p \ go p bs) (rev >(rev ps))) (go <(rev ps) (t 1 . bs))))
                              (catmap (k \ go k bs) >t))))
    (go t ()))
   ; a lambda laid in a head position is reduced, as the kernel infers no bare lambda
   (wbeta t) (? (atom? t) t
                (map wbeta t @ u (two? u && two? <u && <<u == 'lam && two? >u ? (: x (<u 1) b (<u 2) a <>u r >>u (wbeta (r == () ? (wsub x a b) ((wsub x a b) . r)))) u)))
   (winst T as) (as @ (a . r) (T @ ['pi x _ B] (winst (wbeta (wsub x a B)) r) ()) T)
   (wty Wh t)
   (wtry (_ \ (? (nom? t) (assq t Wh @ [_ T] T (STM t @ [T] T))
      (two? t) (t @
        ['sym p] (wty Wh p @ ['paths A x y] ['paths A y x] ())
        ['trans p q] (wty Wh p @ ['paths A x _] (wty Wh q @ ['paths _ _ z] ['paths A x z] ()) ())
        ['cong ['lam m b] p] (wty Wh p @ ['paths _ x y] ['paths '_ (wbeta (wsub m x b)) (wbeta (wsub m y b))] ())
        (f . as) (nom? f ? (wty Wh f @ T (T @ () () (winst T as))) ())
        ())
      ())))
   ; written types of t's parts naming no binder of t's own
   (wtys Wh t)
   (: (go t bs) (? (atom? t) ()
                   (el-cat (any (b \ wfree b t) bs ? () (wty Wh t @ T (T @ () () [T])))
                           (? (wbind? t) (: ps >>t (el-cat (catmap (p \ go p bs) (rev >(rev ps))) (go <(rev ps) (t 1 . bs))))
                              (catmap (k \ go k bs) >t))))
    (go t ()))
   (wcands en W t)
   (W @ [Wg Wh]
    (: ts (el-uniq (el-cat (Wg == () ? () (wsubs Wg)) (el-cat (catmap (h \ wsubs (h 1)) Wh) (catmap wsubs (wtys Wh (two? t ? (map (u \ wtry (_ \ sugar u)) t) t))))))
       cs (catmap (t \ wfree '_ t ? () (wtry (_ \ (: v (el-vof en t) [[t v (el-wkey v) (el-size 0 t)]])))) ts)
     (sort (map (c \ [(c 3) c]) cs) @ l (map caup l)))
    ())
   ; a written goal no longer the goal is dropped
   (wok g) (g @ [cx en d G [Wg Wh]] (? (Wg == () || wtry (_ \ conv d (el-vof en Wg) G)) g [cx en d G [() Wh]]) g)
   (tfail nm t g) (scare nm [t (tg-show g)])
   (tdone t) [() (_ \ t)]
   (tone g j) [[g] (ps \ j <ps)]
   (tid g) [[g] (ps \ <ps)]
   ; results run in order to one: their goals laid end to end, just answering a list
   (tcat rs) (rs @ ([s j] . u) (: q (tcat u) n #s
                                 [(s + <q) (ps \ (: a (j (take n ps)) b (q 1 (drop n ps)) (a . b)))])
                   [() (_ \ ())])
   (tfresh x g) (g @ [cx _ _ _ _] (? (!(nom? x) || x == '_) (tfail 'tac-intro-name x g)
                                   (two? (assq x cx) || GLOB x != ()) (tfail 'tac-intro-shadows x g)
                                   x))

   (tintro xs g)
   (xs @ (x . u)
    (g @ [cx en d G [Wg Wh]]
     (: _ (tfresh x g)
        W2 (Wg @ ['pi y A B] [(y == x ? B (wtry (_ \ wsub y x B))) ([x A] . Wh)] [() Wh])
      (ung G @ ['pi A q] (: fr ['nv d] r (tintro u [([x A] . cx) ([x fr] . en) (d + 1) (capp q fr) W2])
                      [<r (ps \ ['lam x ((r 1) ps)])])
           (tfail 'tac-intro-needs-pi x g))))
    (tid g))
   (texact t g) (g @ [cx en d G _] (tdone (el cx en d t G)))
   (tassum g)
   (g @ [cx en d G _]
    (: (go c) (c @ ([x A] . u) (conv d A G ? x (go u)) ())
     (go cx @ x (x @ () (tfail 'tac-assumption () g) (tdone x)))))
   (trefl g)
   (g @ [_ en d G _] (ung G @ ['paths A a b] (conv d a b ? (tdone ['idpath ['the (el-rb en 0 d A) (el-rb en 0 d a)]]) (tfail 'tac-refl-differs () g))
                        (tfail 'tac-refl-needs-paths () g)))
   (tsym g)
   (g @ [cx en d G [Wg Wh]] (: R (el-rb en 0 d)
    (ung G @ ['paths A a b] (tone [cx en d ['paths A b a] [(Wg @ ['paths A2 a2 b2] ['paths A2 b2 a2] ()) Wh]] (h \ ['pathsinv0 (R A) (R b) (R a) h]))
         (tfail 'tac-sym-needs-paths () g))))
   (tside k g)
   (g @ [cx en d G [Wg Wh]] (ung G @ ['coprod A B] (k = 1 ? (tone [cx en d A [(Wg @ ['coprod A2 _] A2 ()) Wh]] (h \ ['ii1 h]))
                                                    (tone [cx en d B [(Wg @ ['coprod _ B2] B2 ()) Wh]] (h \ ['ii2 h])))
                         (tfail 'tac-side-needs-coprod k g)))
   (texists t g)
   (g @ [cx en d G [Wg Wh]] (ung G @ ['sig A q] (: b (el cx en d t A) (tone [cx en d (capp q (el-vof en b)) [(Wg @ ['total2 y _ B] (wtry (_ \ wsub y b B)) ()) Wh]] (h \ ['tpair b h])))
                         (tfail 'tac-exists-needs-total2 t g)))
   (tchange T g) (g @ [cx en d G [_ Wh]] (: Tv (el-vof en T) (conv d Tv G ? (tone [cx en d Tv [T Wh]] (h \ h)) (tfail 'tac-change-differs T g))))
   ; a lemma: proved first, then held opaque under the rest
   (thave x T g)
   (g @ [cx en d G [Wg Wh]]
    (: _ (tfresh x g) Tv (el-vof en T) fr ['nv d]
     [[[cx en d Tv [T Wh]] [([x Tv] . cx) ([x fr] . en) (d + 1) G [Wg ([x T] . Wh)]]] (ps \ ['let x ['the T <ps] (ps 1)])]))
   ; a motive abstracting a term some type reads is ill typed: the kernel says, and the tactic fails
   (tmot M A t g) (g @ [cx en d _ _] (trap (_ \ chk cx en d M (vog [['A A]] '(pi z A UU))) 0 (_ \ _ \ tfail 'tac-motive t g)))
   ; e : x = y turns a goal of x into one of y; (sym e) the other way
   (trw e g)
   (g @ [cx en d G [_ Wh]]
    (: e2 (el-inf cx en d e) R (el-rb en 0 d)
     (ung (el-ty cx en d e2) @ ['paths A x y]
      (: _ (!(conv d x y) && el-has d x G ? 1 (tfail 'tac-rewrite-nothing e g))
         M (el-motA en d G x A) Mv (el-vof en M)
         _ (M @ ['lam z b] (reads? z b ? 1 (tfail 'tac-rewrite-nothing e g)) 0)
         _ (tmot M A e g)
       (tone [cx en d (el-app Mv y) [() Wh]] (h \ ['transportf (R A) M (R y) (R x) ['pathsinv0 (R A) (R x) (R y) e2] h])))
      (tfail 'tac-rewrite-needs-paths e g))))

   ; a case on b, a bool or a coprod, each branch given h : b = what it is there (and x, the
   ; coprod's part) and the goal with b laid by; its value is b's recursor applied to (idpath b)
   (tcase b h xs g) (tcase0 1 b h xs g)
   ; caseq: the goal kept whole, each arm given only b's value as h
   (tcase0 dep b h xs g)
   (g @ [cx en d G [Wg Wh]]
    (: b2 (el-inf cx en d b) R (el-rb en 0 d)
       T (el-ty cx en d b2)
       z (el-fresh d) a (el-fresh (d + 1))
       BW (nom? b2 && two? (assq b2 Wh) ? (assq b2 Wh 1) (R T))
       MW (? (Wg == ()) ()
             (!dep) ['lam z ['pi h ['paths BW b2 z] Wg]]
             (nom? b2 && two? (assq b2 cx)) (wtry (_ \ ['lam z ['pi h ['paths BW b2 z] (wsub b2 z Wg)]]))
             ())
       (mot BT) (? dep (el-motA en d G (el-vof en b2) T @ ['lam z B] ['lam z ['pi h ['paths BT b2 z] B]])
                   ['lam z ['pi h ['paths BT b2 z] (R G)]])
       (wof c) (MW == () ? () (ung T @ 'bool (wapp MW c) ['coprod A B] ['pi a (R (c = 'ii1 ? A B)) (wapp MW [c a])] ()))
       (go P ws k) (: _ (tmot P T b g) Pv (el-vof en P)
                      r (tcat (map (w \ tintro (xs + [h]) [cx en d ((w 1) Pv) [(wof <w) Wh]]) ws))
                    [<r (ps \ [(k P ((r 1) ps)) ['idpath ['the (R T) b2]]])])
     (ung T @ 'bool (xs @ () (go (mot 'bool) [['true (Pv \ el-app Pv 'true)] ['false (Pv \ el-app Pv 'false)]]
                              (P \ ms \ ['bool_rect P <ms (ms 1) b2]))
                            (tfail 'tac-case-name xs g))
          ['coprod A B] (#xs @ 1 (go (mot (R T)) [['ii1 (Pv \ vog [['A A] ['P Pv]] '(pi a A (P (ii1 a))))]
                                                 ['ii2 (Pv \ vog [['B B] ['P Pv]] '(pi b B (P (ii2 b))))]]
                                     (P \ ms \ ['coprod_rect P <ms (ms 1) b2]))
                                 (tfail 'tac-case-name xs g))
          (tfail 'tac-case-type b g))))
   ; split: a case on the first recursor the goal is stuck on, outside its lambdas
   (tsplit h xs g) (g @ [_ en d G _] (el-stuck d G @ r (two? r ? (tcase (el-rb en 0 d <r) h xs g) (tfail 'tac-split-none () g))))
   (el-stuck d v)
   (? (atom? v || <v = 'clo) ()
      (ung v @ ['ncr _ _ _ w] (el-stuck d w @ r (two? r ? r [w]))
           ['nbr _ _ _ w] (el-stuck d w @ r (two? r ? r [w]))
           ['pi A q] (el-stuck d A @ r (two? r ? r (el-stuck (d + 1) (capp q ['nv d]) @ r2
                                                    (two? r2 && !(el-esc d (d + 1) (d + 1) <r2) ? r2 ()))))
           (: (go l) (l @ (x . u) (el-stuck d x @ r (two? r ? r (go u))) ()) (go >v))))
   ; induction on h: the motive is the goal with h abstracted, each method a goal
   (tind h g) (g @ [cx en d _ _] (: h2 (el-inf cx en d h) (ung (el-ty cx en d h2) @ ['paths A a b] (tpind A a b h2 g) _ (tind0 h g))))
   (tind0 h g)
   (g @ [cx en d G [Wg Wh]]
    (: h2 (el-inf cx en d h) Th (el-ty cx en d h2) z (el-fresh d)
       MW (Wg != () && nom? h2 && two? (assq h2 cx) ? (wtry (_ \ (: m ['lam z (wsub h2 z Wg)] _ (tmot m Th h g) m))) ())
       M (MW == () ? (el-motA en d G (el-vof en h2) Th) MW) Mv (el-vof en M)
       _ (tmot M Th h g)
       (sub T w) [cx en d T [w Wh]]
       (tgs ms k) [(map (T \ sub T ()) ms) (ps \ k ps)]
       (tgw ms ws k) [(map (i \ sub (ms i) (MW @ () () (ws i))) ^#ms) k]
       j (intern ("ej" + show d)) ih (intern ("ei" + show d))
     (ung Th @
      'nat (tgw [(el-app Mv 0) (vog [['M Mv]] '(pi j nat (pi ih (M j) (M (succ j)))))]
                [(wapp MW 0) ['pi j 'nat ['pi ih (wapp MW j) (wapp MW ['succ j])]]] (ps \ ['nat_rect M <ps (ps 1) h2]))
      'bool (tgw [(el-app Mv 'true) (el-app Mv 'false)] [(wapp MW 'true) (wapp MW 'false)] (ps \ ['bool_rect M <ps (ps 1) h2]))
      'unit (tgw [(el-app Mv 'tt)] [(wapp MW 'tt)] (ps \ ['unit_rect M <ps h2]))
      'empty (tdone ['empty_rect M h2])
      ['coprod A B] (tgs [(vog [['A A] ['M Mv]] '(pi a A (M (ii1 a)))) (vog [['B B] ['M Mv]] '(pi b B (M (ii2 b))))]
                         (ps \ ['coprod_rect M <ps (ps 1) h2]))
      ; a pair by its parts: the goal at (tpair a b) is the goal at h by eta
      ['sig A q] (: T (vog [['A A] ['Q ['lam q]] ['M Mv]] '(pi a A (pi b (Q a) (M (tpair a b)))))
                    x (intern ("ep" + show d)) y (intern ("eq" + show d))
                    S ['the (el-rb en 0 d ['sig A q]) ['tpair x y]]
                    Ty (M @ ['lam z B] ['pi x (el-rb en 0 d A) ['pi y (el-subst (el-fresh d) x (el-rb en 0 (d + 1) (capp q ['nv d])))
                                                                 (el-subst z S B)]])
                  (tgs [T] (ps \ [['the Ty <ps] ['pr1 h2] ['pr2 h2]])))
      Tf (el-fam Tf () @ [nm vs] (tfam nm vs h2 M Mv g) (tfail 'tac-induction-type h g)))))
   ; induction on e : a = y, e and y hypotheses: the motive abstracts both, the one method is the
   ; goal at a and rfl
   (tpind A a b e g)
   (g @ [cx en d G [Wg Wh]]
    (: R (el-rb en 0 d) y (R b) ar (R a)
       _ (nom? e && two? (assq e cx) && nom? y && y != e && two? (assq y cx) && !(el-has d b a) ? 1 (tfail 'tac-induction-paths e g))
       y2 (intern ("eb" + show d)) e2 (intern ("ec" + show d))
       M ['lam y2 ['lam e2 (el-subst e e2 (el-subst y y2 (R G)))]]
       _ (trap (_ \ chk cx en d M (vog [['A A] ['a a]] '(pi b A (pi e (paths A a b) UU)))) 0 (_ \ _ \ tfail 'tac-motive e g))
       W2 (Wg @ () () (wtry (_ \ wsub e ['idpath ar] (wsub y ar Wg))))
     (tone [cx en d (el-app (el-app (el-vof en M) a) ['refl a]) [W2 Wh]] (h \ ['paths_rect M h e]))))
   ; revert x: the goal over x, x gone from the context; the proof is applied to x
   (trev1 x g)
   (g @ [cx en d G [Wg Wh]]
    (: A (assq x cx @ (_ A) A (tfail 'tac-revert-name x g))
       xv (assq x en 1) R (el-rb en 0 d)
       _ (any (c \ <c != x && el-has d xv (c 1)) cx ? (tfail 'tac-revert-needed x g) 1)
       T ['pi x (R A) (R G)]
       (out l) (filter (c \ <c != x) l)
       W2 (Wg @ () () ['pi x (assq x Wh @ (_ Tw) Tw (R A)) Wg])
     (tone [(out cx) (out en) d (el-vof en T) [W2 (out Wh)]] (h \ [h x]))))
   ; a declared family's recursor: params, motive, a goal per method, the target. the params
   ; end where a pi's domain is a motive, a pi per index and the target to a universe; an
   ; indexed family's motive abstracts its indices too, which one abstraction does not give
   (tfam nm vs h2 M Mv g)
   (g @ [cx en d G [_ Wh]]
    (: rnm (intern "\(nm)_rect") R (el-rb en 0 d)
       Rt (peep GLOB rnm () @ e (two? e ? <e (tfail 'tac-induction-type nm g)))
       z ['nv 'tac-z]
       (npi T) (ung T @ ['pi _ q] (1 + npi (capp q z)) 0)
       (plen T) (ung T @ ['pi _ q] (1 + plen (capp q z)) (univ? T ? 0 -999))
       (pars k T) (ung T @ ['pi D q] (? (plen D = #vs - k + 1) [k T] (k < #vs) (pars (k + 1) (capp q (vs k))) ()) ())
       (doms T k) (k = 0 ? () (ung T @ ['pi A q] (A . doms (capp q z) (k - 1)) ()))
     (pars 0 Rt @
      [np ['pi _ q]]
       (np < #vs ? (tfail 'tac-induction-indexed nm g)
        (: n (npi (capp q ['nv 'tac-P]))
         [(map (A \ [cx en d A [() Wh]]) (doms (capp q Mv) (n - 1)))
          (ps \ (rnm . map R vs) + [M] + ps + [h2])]))
      (tfail 'tac-induction-type nm g))))

   ; apply f: as few operands as close f's type on the goal, unified first order; an operand
   ; given or found is laid, one left open is a goal, unless another's type reads it
   (tapply f g)
   (g @ [cx en d G [_ Wh]]
    (: sp (two? f && nom? <f && !(memq <f '(pi total2 paths coprod succ idpath nat_rect bool_rect unit_rect coprod_rect
                                              empty_rect paths_rect pr1 pr2 the let lam tpair ii1 ii2)))
       hd (sp ? <f f) gv (sp ? >f ())
       h (el-inf cx en d hd) Ht (el-ty cx en d h) R (el-rb en 0 d)
       (tat k)
       (: ms (map (_ \ (intern ("em" + show (el-tick 0))) @ m (pin (EL 0) m 0, pin (EL 2) m d, ['nv m])) (jot k))
          (go T vs ds) (vs @ (v . u) (ung T @ ['pi A q] (go (capp q v) u (A . ds)) 'nopi) [T (rev ds)])
        ; el-uni solves what it can; the codomain with its solutions laid must then be the goal
        (go Ht ms () @ 'nopi 'nopi
         [res ds] (: _ (el-uni d res G) Zen (el-cat (map (m \ [(m 1) m]) ms) en)
                        (conv d (el-vof Zen (el-rb en 0 d res)) G ? (tfill ms ds) ()))))
       (tfill ms ds)
       (: Zen (el-cat (map (m \ [(m 1) m]) ms) en)
          (Z v) (el-vof Zen (el-rb en 0 d v))
          ts {}
          (targ i) (i < #gv ? (gv i) '_)
          (ttry i)
          (: a (targ i) D (Z (ds i)) open (el-open? (el-rb en 0 d D))
           (? (two? (peep ts i 0)) 0
              (a = '_) 0
              (open && two? a && memq <a '(lam tpair ii1 ii2 rev ind nind cases ifb rw rfl absurd by)) 0
              open (: b (el-inq cx en d a D) (pin ts i [b], el-uni d D (el-ty cx en d b), el-solve (ms i) (el-vof en b), 1))
              (: b (el cx en d a D) (pin ts i [b], el-solve (ms i) (el-vof en b), 1))))
          (pass _) (foldl (\ n i (n + ttry i)) 0 (jot #ms))
          (loop _) (pass 0 > 0 ? (loop 0) 0)
          _ (loop 0)
          (laid i) (peep ts i 0 @ b (two? b ? <b (el-meta? (el-res (ms i)) ? () (el-rb en 0 d (Z (ms i))))))
          ls (map laid ^#ms)
          gs (filter (i \ ls i == ()) ^#ms)
          _ (each ls (b \ b != () && el-open? b ? (tfail 'tac-apply-dependent f g) ()))
          _ (each gs (i \ el-open? (el-rb en 0 d (Z (ds i))) ? (tfail 'tac-apply-dependent f g) ()))
          (tlay ls ps) (ls @ (b . u) (b == () ? (<ps . tlay u >ps) (b . tlay u ps)) ())
        [(map (i \ [cx en d (Z (ds i)) [() Wh]]) gs) (ps \ (: as (tlay ls ps) (as @ () h (h . as))))])
       (tsearch k) (tat k @ r (? (r == 'nopi) (tfail 'tac-apply-mismatch f g) (r == ()) (tsearch (k + 1)) r))
     (tsearch #gv)))

   ; a tactic form on one goal; a list of them runs each on the first goal open
   (tstep t g0)
   (: g (wok g0) _ (g @ [cx en _ _ W] (pin ELC 0 cx, pin ELC 1 en, pin ELC 3 (wcands en W t)))
   (? (nom? t) (t @ 'assumption (tassum g) 'reflexivity (trefl g) 'symmetry (tsym g)
                    'left (tside 1 g) 'right (tside 2 g) 'idtac (tid g) (tfail 'tac-unknown t g))
      (two? t && two? <t) (tseq t g)
      (t @ ('intro . xs) (tintro xs g)
           ['exact u] (texact u g)
           ['apply f] (tapply f g)
           ['induction h] (tind h g)
           ('revert . xs) (#xs @ 1 (trev1 <xs g) (tseq (map (x \ ['revert x]) (rev xs)) g))
           ['case b h] (tcase b h () g)
           ['case b h x] (tcase b h [x] g)
           ['caseq b h] (tcase0 0 b h () g)
           ['caseq b h x] (tcase0 0 b h [x] g)
           ['split h] (tsplit h () g)
           ['split h x] (tsplit h [x] g)
           ['rewrite e] (trw e g)
           ['exists u] (texists u g)
           ['change T] (tchange T g)
           ['have x T] (thave x T g)
           ['then a b] (tstep a g @ [s j] (tcat (map (tstep b) s) @ [s2 k] [s2 (j * k)]))
           ['thenl a bs] (tstep a g @ [s j] (#s = #bs ? (tcat (tzip bs s) @ [s2 k] [s2 (j * k)])
                                                      (tfail 'tac-thenl-count [#s #bs] g)))
           ['orelse a b] (trap (_ \ tstep a g) 0 (_ \ _ \ tstep b g))
           ['try a] (trap (_ \ tstep a g) 0 (_ \ _ \ tid g))
           ['repeat a] (trepeat a 0 g)
           ('simp . es) (es @ () (tid g) (trepeat (tsimpf es) 0 g))
           (tfail 'tac-unknown t g))))
   ; simp: rewrite by any of es while one applies
   (tsimpf es) (#es < 2 ? ['rewrite <es] ['orelse ['rewrite <es] (tsimpf >es)])
   (tzip bs gs) (gs @ (h . w) (: r (tseq <bs h) (r . tzip >bs w)) ())   ; each branch a run
   (trepeat a n g)
   (n > 999 ? (tfail 'tac-repeat-bound a g)
    (trap (_ \ tstep a g) 0 (_ \ _ \ ()) @ r
     (r @ () (tid g) [s j] (: q (tcat (map (trepeat a (n + 1)) s)) [<q (j * q 1)]))))
   (tseq ts g)
   (: (go ts st) (ts @ (t . u)
                  (go u (st @ [gs j] (gs @ (h . w) (tstep t h @ [s k] [(s + w) (ps \ j (k (take #s ps) . drop #s ps))])
                                             (tfail 'tac-no-goal t g))))
                  st)
    (go ts (tid g)))
   ; a script's refolds are checked: one matches by value, blind to type, and an unfolding deep in
   ; a goal meets the heads whose type it is not
   ; a script reads back through the heads it and its statement name and those their definitions
   ; are made of, but projections
   (el-scand ts cs)
   (foldl (l \ c \ el-ins c l) cs
    (filter (c \ !(memq (c 3) '(np1 np2))) (catmap el-cand (filter (h \ !(any (c \ <c == h) cs)) (: hs (el-heads ts) (el-uniq (el-cat hs (catmap (n \ peep SRC n () @ (t) (el-heads t) ()) (el-cat hs (map (c \ <c) cs))))))))))
   (tclose ts g)
   (: was (peep ELH 2 0) cs (ELH 0)
      r (trap (_ \ (pin ELH 2 2, pin ELH 0 (el-scand ts cs), tseq ts g @ [gs j] (gs @ () (j ()) (scare 'tac-unsolved (map tg-show gs))))) 0
              (a \ b \ (pin ELH 2 was, pin ELH 0 cs, pin ELC 3 (), scare a b)))
    (pin ELH 2 was, pin ELH 0 cs, pin ELC 3 (), r))
)

; --- arity guards: curried defn/defq/axm given too few operands would answer a truthy
; closure and pin nothing. the macros scare on a wrong count in call position.
(: q (map qlit)
 (:: 'defn (l \ l @ [_ _ _] (defn . q l) (scare 'uu-defn-arity l)),
  :: 'defq (l \ l @ [_ _ _] (defq . q l) (scare 'uu-defq-arity l)),
  :: 'elq (l \ l @ [_ _ _] (elq . q l) (scare 'uu-elq-arity l)),
  :: 'defvc (l \ l @ [_ _ _] (defvc . q l) (scare 'uu-defq-arity l)),
  :: 'defvcs (l \ #l > 3 && #l % 2 = 0 ? [defvcs (qlit l)] (scare 'uu-defq-arity l)),
  :: 'axm  (l \ l @ [_ _]   (axm  . q l) (scare 'uu-axm-arity  l)),
  :: 'defind (l \ #l > 2 ? [defind (qlit <l) (qlit (l 1)) (qlit (l 2)) (qlit (drop 3 l))] (scare 'uu-defind-arity l)),
  :: 'defcx (l \ [defcx (qlit <l) (qlit >l)])))

) ; module uu
