; uu2coq: love's internal proof corpus (test/uu*.l), exported to Rocq.
; loads uu's kernel (certifying every defn against its type), re-reads the files as data,
; and translates each (defn/defq/defvc nm T t) in the MLTT fragment to Gallina. coqc re-checks
; them in a second kernel. skips are counted.
; a def exports iff it is translatable and every global it mentions exports. the one `axm`,
; univalence, is postulated as a universe-polymorphic Axiom, so the tower above it exports too.
; a defind is an Inductive, whose nm_rect rocq lays as uu does. a defvcs run's obligations lay as
; one section: the binders they share once, each obligation a sealed lemma.
; Run: out/love src/tools/uu2coq.l > test/proof/rocq/uugen.v   then  coqc test/proof/rocq/uugen.v

(borrow 'posix)
; the files below spell their laws `test`; here stdout is the artifact, so bind assert's:
; silent on success, a false law stops the run
(:: 'test (l \ (. 'assert l)))
(: ; the texts vc.l lays: the build's out/uu, or $UUVC
   uvd (getenv "UUVC" @ d ((string? d && 0 < #d ? d "out/uu") + "/"))
   _ (load (open "test/uu.l" "r"))
   _ (load (open "test/uuhom.l" "r"))
   _ (load (open "test/uuhomgen.l" "r"))
   _ (load (open "test/uuhomlaw.l" "r"))
   _ (load (open "test/uuinf.l" "r"))
   _ (load (open (uvd + "uuinfvc.l") "r"))
   _ (load (open "test/uuzb.l" "r"))
   _ (load (open (uvd + "uuzbvc.l") "r"))
   _ (load (open "test/uumag.l" "r"))
   _ (load (open (uvd + "uumagvc.l") "r"))
   _ (load (open "test/uuzx.l" "r"))
   _ (load (open (uvd + "uuzxvc.l") "r"))
   _ (load (open "test/uusplgen.l" "r"))
   _ (load (open "test/uuspllaw.l" "r"))
   _ (load (open "test/uulay.l" "r"))
   _ (load (open "test/uuel.l" "r"))
   _ (load (open "test/uugc.l" "r"))
   _ (load (open "test/uuind.l" "r"))
   _ (load (open "test/uupatch.l" "r"))
   _ (load (open "test/uuwm.l" "r"))
   _ (load (open "test/uuwmlaw.l" "r"))
   _ (load (open "test/uukind.l" "r"))
   _ (load (open "test/uumx.l" "r"))
   _ (load (open "test/uumxlaw.l" "r"))
   _ (load (open "test/uuval.l" "r"))
   _ (load (open "test/uuvalband.l" "r"))
   _ (load (open "test/uuvallaw.l" "r"))
   _ (load (open "test/uuenc.l" "r"))
   _ (load (open "test/uuencmem.l" "r"))
   _ (load (open "test/uuencli.l" "r"))
   _ (load (open "test/proof/uu/pull.l" "r"))
   _ (load (open "test/uukindlaw.l" "r"))          ; load + certify uu's corpus (populates GLOB)
   bs (intern "\\")
   sugar (cite 'uu 'sugar)
   vcs-of (cite 'uu 'vcs-of)
   (unq x) (two? x && <x = bs ? (x 1) x)   ; strip one ' (load shows quote as (\ ..))
   (cat l) (foldl (+) "" l)

   ; a uu name -> a Rocq identifier: uu_, '-' -> '_'
   (sanit s) (jug 0 @ j (each ^#s (i \ say j (string (s i @ c (c = 45 ? 95 c)))), slurp j))
   (rocqn nm) ("uu_" + sanit (string nm))
   ; a bound name as Gallina reads it: one that is a keyword there takes a trailing _
   gkw (foldl (t \ k \ pin t k 1) {} ["as" "at" "cofix" "else" "end" "exists" "fix" "for" "forall" "fun" "if" "in" "is" "let" "match" "return" "then" "with" "Prop" "Set" "Type" "SProp"])
   (bvar x) (: s (string x) (? (peep gkw s 0) (s + "_") s))

   ; --- collect (kind nm T t) entries (defns live inside asserts) ---
   (deq? c) (two? c && (<c = 'defn || <c = 'defq || <c = 'defvc))
   (elq? c) (two? c && <c = 'elq)
   (axq? c) (two? c && <c = 'axm)
   (inq? c) (two? c && <c = 'defind)
   ; an ind entry is [ind nm [ps is cs] () names], its telescopes as (x A) pairs
   (tel r) (r @ (x . A . u) ([x (sugar A)] . tel u) ())
   (entry c) (? (deq? c) ['def (unq (c 1)) (sugar (unq (c 2))) (sugar (unq (c 3)))]
                (elq? c) ['def (unq (c 1)) (sugar (unq (c 2))) ((ev 'ELT) (unq (c 1)))]
                (axq? c) ['axm (unq (c 1)) (sugar (unq (c 2))) ()]
                (inq? c) (: nm (c 1) cs (map (k \ [<k (tel (k 1)) (sugar (k 2))]) (drop 4 c))
                          ['ind nm [(tel (c 2)) (tel (c 3)) cs] () (nm . ((intern "\(nm)_rect") . (map cap cs)))]))
   (run-q? c) (two? c && <c = 'defvcs)
   ; a run's obligation keeps the run's key and how many binders it shares with the run, the
   ; context's and the run's own: its statement's depth less its goal's
   (pidepth t) (two? t && <t = 'pi ? (1 + pidepth (t 3)) 0)
   (run-of c acc)
    (: key (show (c 1) + "/" + show (c 2))
     (foldl (a \ e \ (: T (sugar (e 1)) (['def <e T (sugar (e 2)) [key (pidepth T - pidepth (sugar (last (e 1 2))))]] . a)))
            acc (vcs-of >c)))
   (kids ks acc) (two? ks ? (kids >ks (? (deq? <ks || elq? <ks || axq? <ks || inq? <ks) (entry <ks . acc) (run-q? <ks) (run-of <ks acc) acc)) acc)
   (gather fs acc) (two? fs ?
                      (gather >fs (<fs @ F
                        (? (two? F && <F = 'test) (kids >F acc)
                           (deq? F || elq? F || axq? F) (entry F . acc) acc)))
                      (rev acc))
   (app2 a b) (two? a ? (<a . app2 >a b) b)   ; not `cat`: the local cat is the string fold
   ents (gather (app2 (reads (open "test/uu.l" "r")) (app2 (reads (open "test/uuind.l" "r")) (app2 (reads (open "test/uuhom.l" "r")) (app2 (reads (open "test/uuhomgen.l" "r")) (app2 (reads (open "test/uuhomlaw.l" "r")) (app2 (app2 (reads (open "test/uuinf.l" "r")) (app2 (reads (open (uvd + "uuinfvc.l") "r")) (app2 (reads (open "test/uuzb.l" "r")) (app2 (reads (open (uvd + "uuzbvc.l") "r")) (app2 (reads (open "test/uumag.l" "r")) (app2 (reads (open (uvd + "uumagvc.l") "r")) (app2 (reads (open "test/uuzx.l" "r")) (reads (open (uvd + "uuzxvc.l") "r"))))))))) (app2 (reads (open "test/uusplgen.l" "r")) (app2 (reads (open "test/uuspllaw.l" "r")) (app2 (reads (open "test/uulay.l" "r")) (app2 (reads (open "test/uugc.l" "r")) (app2 (reads (open "test/uupatch.l" "r")) (app2 (reads (open "test/uuwm.l" "r")) (app2 (reads (open "test/uuwmlaw.l" "r")) (app2 (reads (open "test/uukind.l" "r")) (app2 (reads (open "test/uukindlaw.l" "r")) (app2 (reads (open "test/uumx.l" "r")) (app2 (reads (open "test/uumxlaw.l" "r")) (app2 (reads (open "test/uuval.l" "r")) (app2 (reads (open "test/uuvalband.l" "r")) (app2 (reads (open "test/uuvallaw.l" "r")) (app2 (reads (open "test/uuenc.l" "r")) (app2 (reads (open "test/uuencmem.l" "r")) (app2 (reads (open "test/uuencli.l" "r")) (reads (open "test/proof/uu/pull.l" "r"))))))))))))))))))))))))) ())

   ; a gathered def must be whole (a paren slip reads () as the term) and pinned (a partial
   ; defn is a truthy closure that pins nothing). `== ()`, not `!`: a term of 0 is legal.
   _ (map (e \ ((<e = 'def && e 3 = () || !(peep GLOB (e 1) 0)) ?
                  (puts "MALFORMED-OR-UNPINNED-DEF ", puts (string (e 1)), quit 1)
                  0))
        ents)

   ; corpus-wide names: a global reference vs a bound var
   (provs e) (<e = 'ind ? (e 4) [(e 1)])
   nt (tablet 0) _ (map (e \ each (provs e) (x \ pin nt x 1)) ents)
   (corpus? x) (peep nt x 0)

   ; explicit skips: type-in-type detonations coqc's universe check rejects
   bl (tablet 0)
   _ (map (n \ (pin bl n 1)) '(the_world_explodes but_seriously_the_world_explodes whoa irref))

   ; --- the translator: a uu term -> a Gallina string ---
   ; `un`: heads u2c can't translate (empty; the dependency closure + coqc filter)
   un (tablet 0)
   bases (tablet 0)
   _ (pin bases 'nat "nat") _ (pin bases 'UU "Type") _ (pin bases 'bool "bool")
   _ (pin bases 'unit "unit") _ (pin bases 'empty "Empty_set")
   _ (pin bases 'true "true") _ (pin bases 'false "false") _ (pin bases 'tt "tt")
   (atom-c t) (peep bases t (corpus? t ? (rocqn t) (bvar t)))   ; base type / global / bound var

   (spine-c l) (two? l ? (u2c <l + (two? >l ? " " "") + spine-c >l) "")
   (u2c t)
   (? (charm? t) (show t)
      (nom? t) (atom-c t)
      (two? t) (<t @ h
        (h @ 'pi        ("(forall " + (bvar (t 1)) + " : " + (u2c (t 2)) + ", " + (u2c (t 3)) + ")")
           'lam       ("(fun " + (bvar (t 1)) + " => " + (u2c (t 2)) + ")")
           'let       ("(let " + (string (t 1)) + " := " + (u2c (t 2)) + " in " + (u2c (t 3)) + ")")
           'succ      ("(S " + (u2c (t 1)) + ")")
           'idpath    ("(idpath " + (u2c (t 1)) + ")")
           'paths     ("(@paths " + (u2c (t 1)) + " " + (u2c (t 2)) + " " + (u2c (t 3)) + ")")
           'nat_rect  ("(nat_rect " + (u2c (t 1)) + " " + (u2c (t 2)) + " " + (u2c (t 3)) + " " + (u2c (t 4)) + ")")
           'bool_rect ("(bool_rect " + (u2c (t 1)) + " " + (u2c (t 2)) + " " + (u2c (t 3)) + " " + (u2c (t 4)) + ")")
           'unit_rect ("(unit_rect " + (u2c (t 1)) + " " + (u2c (t 2)) + " " + (u2c (t 3)) + ")")
           'empty_rect ("(Empty_set_rect " + (u2c (t 1)) + " " + (u2c (t 2)) + ")")
           ; Sigma -> a primitive-projection total2 record (preamble below), keeping uu's
           ; definitional eta. total2 mirrors pi; tpair's family is inferred from the stated type.
           'total2    ("(total2 (fun " + (bvar (t 1)) + " : " + (u2c (t 2)) + " => " + (u2c (t 3)) + "))")
           'tpair     ("(tpair " + (u2c (t 1)) + " " + (u2c (t 2)) + ")")
           'pr1       ("(pr1 " + (u2c (t 1)) + ")")
           'pr2       ("(pr2 " + (u2c (t 1)) + ")")
           ; coprod -> sum, ii1/ii2 -> inl/inr, the eliminator -> sum_rect_s, sum_rect with the
           ; target first, so its sides are known before a method's untyped binders
           'coprod    ("(sum " + (u2c (t 1)) + " " + (u2c (t 2)) + ")")
           'ii1       ("(inl " + (u2c (t 1)) + ")")
           'ii2       ("(inr " + (u2c (t 1)) + ")")
           'coprod_rect ("(sum_rect_s " + (u2c (t 4)) + " " + (u2c (t 1)) + " " + (u2c (t 2)) + " " + (u2c (t 3)) + ")")
           ; (the T t) is a type ascription -- emit it as one
           'the       ("(" + (u2c (t 2)) + " : " + (u2c (t 1)) + ")")
           ; path induction (J) -> a match on paths
           'paths_rect
             ("(match " + (u2c (t 3)) + " as ep0 in (paths _ bp0) return ("
              + (u2c (t 1)) + " bp0 ep0) with idpath _ => " + (u2c (t 2)) + " end)")
           ("(" + (spine-c t) + ")")))                              ; an application spine
      (show t))

   ; --- translatability: every head handled (no unhandled constructor anywhere) ---
   (alltr? l) (two? l ? (tr? <l && alltr? >l) 1)
   (tr? t) (? (charm? t) 1  (nom? t) 1
              (two? t) (peep un <t 0 ? 0 (alltr? >t))  1)

   ; --- the corpus names a term mentions, into a set ---
   (ment t acc) (? (nom? t) (corpus? t ? (pin acc t 1, acc) acc)
                   (two? t) (ment-l t acc)  acc)
   (ment-l l acc) (two? l ? (ment-l >l (ment <l acc)) acc)

   ; candidates: a def or an axm, translatable, not skipped, uu-certified
   (cand? e) ((<e = 'def || <e = 'axm || <e = 'ind) && !(peep bl (e 1) 0) && peep GLOB (e 1) 0 && tr? (e 2) && tr? (e 3))
   cands (foldl (\ a e (cand? e ? (e . a) a)) () ents)   ; reversed
   (mlist e) (keys (ment-l (. (e 2) (. (e 3) ())) (tablet 0)))

   ; --- dependency closure: keep defs all of whose mentions survive ---
   (allin? l ex) (two? l ? (peep ex <l 0 && allin? >l ex) 1)
   (pass cs ex) (foldl (\ a e (allin? (mlist e) ex ? (each (provs e) (x \ pin a x 1), a) a)) (tablet 0) cs)
   ; settled when the key COUNT stops moving (pass only shrinks). not glued $: it nets any
   ; tablet to 1 and would stop after one pass.
   (fix ex) (pass cands ex @ ex2 (? (#(keys ex2) = #(keys ex)) ex2 (fix ex2)))
   ex0 (foldl (\ a e (each (provs e) (x \ pin a x 1), a)) (tablet 0) cands)    ; seed: all candidates
   keep (fix ex0)                                                   ; the closed exportable set

   ; --- emit in source order: foldr keeps ents' order, definitions before uses ---
   (binds bs) (cat (map (b \ " (" + bvar <b + " : " + u2c (b 1) + ")") bs))
   (emit e) (? (<e = 'axm) (cat ["Axiom " (rocqn (e 1)) " : " (u2c (e 2)) ".\n"])
               (<e = 'ind) (e 2 @ [ps is cs]
                (cat ["Inductive " (rocqn (e 1)) (binds ps) " : " (two? is ? ("forall" + binds is + ", ") "") "Type :="
                      (cat (map (c \ "\n  | " + rocqn <c + " : " + (two? (c 1) ? ("forall" + binds (c 1) + ", ") "") + u2c (c 2)) cs))
                      ".\n"]))
               (cat ["Definition " (rocqn (e 1)) " : " (u2c (e 2)) " :=\n"
                     "  " (u2c (e 3)) ".\n"]))
   exports (foldr (\ e a (peep keep (e 1) 0 ? (e . a) a)) () ents)

   _ (dot (cat [
      "(* test/proof/rocq/uugen.v -- GENERATED from test/uu.l by src/tools/uu2coq.l. Do not edit;\n"
      "   regenerate with `make test_uugen`. uu's kernel type-checked each term below\n"
      "   against its theorem (test/uu.l, green under `make test`); this is the SAME term\n"
      "   translated to Gallina, which coqc re-checks -- the independent second witness.\n"
      "   Only the MLTT primitives\n"
      "   are mapped (nat/bool/unit/empty + recursors, paths<->a Type-valued Id type + J-match,\n"
      "   Sigma<->a primitive-projection total2 record with eta, coprod<->sum). uu's one axm,\n"
      "   univalence, is an Axiom here, universe polymorphic; Print Assumptions names it\n"
      "   wherever it is used. *)\n"
      "From Stdlib Require Import PeanoNat.\n"
      "Set Warnings \"-notation-overridden,-abstract-large-number\".\n"
      "(* universe polymorphism -- the faithful encoding of uu's structures (large Sigmas like\n"
      "   wfs/hProp reuse total2 AT the universe of UU). It does NOT re-enable type-in-type:\n"
      "   Type@{i} : Type@{i+1} stays strict, so the cheats below are still rightly rejected. *)\n"
      "Set Universe Polymorphism.\n"
      "(* a universe left free stays free, so a weq at bool can meet univalence's Type *)\n"
      "Unset Universe Minimization ToSet.\n"
      "Set Polymorphic Inductive Cumulativity.  (* Prop-valued paths flow into Type carriers *)\n"
      "(* uu's Sigma has definitional eta; the faithful Coq target is a primitive-projection\n"
      "   record (eta in the kernel, axiom-free), NOT stdlib sigT (no eta). pr1/pr2/tpair\n"
      "   mirror uu's own vocabulary; coprod stays stdlib sum (no eta needed). *)\n"
      "Set Primitive Projections.\n"
      "Record total2 {A : Type} (B : A -> Type) : Type := tpair { pr1 : A ; pr2 : B pr1 }.\n"
      "Unset Primitive Projections.\n"
      "Arguments tpair {A B} _ _.  Arguments pr1 {A B} _.  Arguments pr2 {A B} _.\n"
      "(* uu's paths is the Type-valued identity type (UniMath's `paths`), NOT Prop's eq:\n"
      "   a path can be a Sigma CARRIER (an element of UU), as in the hProp-valued nat order.\n"
      "   paths_to_eq (below) bridges it back to Coq's = for the Nat.* headline laws. *)\n"
      "Inductive paths {A : Type} (a : A) : A -> Type := idpath : paths a a.\n"
      "(* sum_rect, the target first: elaborated left to right, so its sides are fixed before the methods *)\n"
      "Definition sum_rect_s {A B : Type} (s : sum A B) (P : sum A B -> Type)\n"
      "  (f : forall a : A, P (inl a)) (g : forall b : B, P (inr b)) : P s := sum_rect P f g s.\n\n"]))
   ; --- a run of obligations: the binders they share said once as section variables,
   ; each obligation a lemma over the rest, sealed. `Proof using All` abstracts every variable
   ; at End, so each statement outside is the one uu checked ---
   (vcx e) (<e = 'def && #e > 4 ? (e 4) ())
   (ppeel k t) (k = 0 ? t (ppeel (k - 1) (t 3)))
   (lpeel k t) (k = 0 ? t (lpeel (k - 1) (t 2)))
   (cxvars k t) (k = 0 ? "" ("Variable " + bvar (t 1) + " : " + u2c (t 2) + ".\n" + cxvars (k - 1) (t 3)))
   (vclem k e) (cat ["Lemma " (rocqn (e 1)) " : " (u2c (ppeel k (e 2))) ".\n"
                     "Proof using All. exact (" (u2c (lpeel k (e 3))) "). Qed.\n"])
   ; a section variable is said once: a shared binder whose name an earlier one took is renamed
   ; by its place, the same in every obligation of the run, through what it scopes
   (sb x y t) (? (nom? t) (t = x ? y t)
                 !(two? t) t
                 (elem <t '(pi total2 let)) [<t (t 1) (sb x y (t 2)) (t 1 = x ? (t 3) (sb x y (t 3)))]
                 (<t = 'lam) ['lam (t 1) (t 1 = x ? (t 2) (sb x y (t 2)))]
                 (map (sb x y) t))
   (occ y t) (? (nom? t) (t = y) (two? t) (foldl (\ a u (a || occ y u)) 0 t) 0)
   (fresh x j T B) (: y (intern (string x + "_r" + show j))
                    (occ y T || occ y B ? (scare 'uu2coq-fresh y) y))
   (ren k j T B seen)
    (? (k = 0) [T B]
       (T 1 != B 1) (scare 'uu2coq-run-lam [(T 1) (B 1)])
       (: x (T 1)
          y (peep seen x 0 ? (fresh x j (T 3) (B 2)) x)
          T3 (y = x ? (T 3) (sb x y (T 3)))  B2 (y = x ? (B 2) (sb x y (B 2)))
          r (ren (k - 1) (j + 1) T3 B2 (pin seen y 1))
          [['pi y (T 2) <r] ['lam y (r 1)]]))
   (renamed k e) (ren k 0 (e 2) (e 3) {} @ [T B] [<e (e 1) T B])
   (section i c es)
    (: k (c 1) s ("uu_run" + show i) rs (map (renamed k) es)
     (cat [("Section " + s + ".\n") (cxvars k (<rs 2)) (cat (map (vclem k) rs)) ("End " + s + ".\n")]))
   ; consecutive exports of one run, in order: [c es], c () for a lone entry
   runs (foldr (\ e a (: c (vcx e)
                       (c != () && two? a && <<a != () && <<<a = <c ? ([c (e . <a 1)] . >a) ([c [e]] . a))))
               () exports)
   _ (foldl (\ i r (r @ [c es] (c = () ? (dot (emit <es), i) (dot (section i c es), i + 1)))) 0 runs)
   ; --- the bridge: uu's nat ops restated on Nat.* (spec.v's vocabulary), tactic proofs ---
   _ (dot (cat ["\n"
     "(* === bridge: uu's nat ops ARE Coq's standard ones, so the laws above land on\n"
     "   Nat.add / Nat.mul -- the operations spec.v's own laws speak. uu_add_std/uu_mul_std\n"
     "   (induction over the shared recursion) tie them to the standard vocabulary, by which\n"
     "   the headline arithmetic laws are RESTATED on Nat.* and discharged FROM love's exports. *)\n"
     "Lemma paths_to_eq : forall (A : Type) (a b : A), paths a b -> a = b.\n"
     "Proof. intros A a b p; destruct p; reflexivity. Qed.\n"
     "Lemma uu_add_std : forall n m, uu_add n m = Nat.add n m.\n"
     "Proof. intros n m; induction n as [|n IHn]; [reflexivity|].\n"
     "  change (uu_add (S n) m) with (S (uu_add n m)); rewrite IHn; reflexivity. Qed.\n"
     "Lemma uu_mul_std : forall n m, uu_mul n m = Nat.mul n m.\n"
     "Proof. intros n m; induction n as [|n IHn]; [reflexivity|].\n"
     "  change (uu_mul (S n) m) with (uu_add (uu_mul n m) m);\n"
     "  rewrite uu_add_std, IHn, Nat.add_comm; reflexivity. Qed.\n"
     "Theorem add_comm_std : forall n m, Nat.add n m = Nat.add m n.\n"
     "Proof. intros n m; rewrite <- (uu_add_std n m), <- (uu_add_std m n); apply paths_to_eq, uu_natpluscomm. Qed.\n"
     "Theorem add_assoc_std : forall n m k, Nat.add (Nat.add n m) k = Nat.add n (Nat.add m k).\n"
     "Proof. intros n m k; rewrite <- !uu_add_std; apply paths_to_eq, uu_natplusassoc. Qed.\n"
     "Theorem mul_comm_std : forall n m, Nat.mul n m = Nat.mul m n.\n"
     "Proof. intros n m; rewrite <- (uu_mul_std n m), <- (uu_mul_std m n); apply paths_to_eq, uu_natmultcomm. Qed.\n"]))
   _ (dot (cat ["\n" "Print Assumptions uu_natplusr0.\n"
"Print Assumptions uu_uu_boolbool.\n"
"Print Assumptions uu_zcountins.\n"
"Print Assumptions uu_zinsane.\n"
"Print Assumptions uu_rtwinsrow.\n"
"Print Assumptions uu_gbarriersound.\n"
"Print Assumptions uu_gminorloses.\n"
"Print Assumptions uu_gminorbounded.\n"
"Print Assumptions uu_gminorflat.\n"
"Print Assumptions uu_gdrainterminates.\n"
"Print Assumptions uu_gdrainonce.\n"
"Print Assumptions uu_gdrainsound.\n"
"Print Assumptions uu_gdraincomplete.\n"
"Print Assumptions uu_gdrainsecond.\n"
"Print Assumptions uu_commute_involutive.\n"
"Print Assumptions uu_invert_roundtrip.\n"
"Print Assumptions uu_commute_sound.\n"
"Print Assumptions uu_applall_swap.\n"
"Print Assumptions uu_hcommute_involutive.\n"
"Print Assumptions uu_hinv_roundtrip.\n"
"Print Assumptions uu_hcommute_sound.\n"
"Print Assumptions uu_hfold_swap.\n"
"Print Assumptions uu_etreeeta.\n"
"Print Assumptions uu_ekidsbeta.\n"
"Print Assumptions uu_ffindlay.\n"
"Print Assumptions uu_swal_involutive.\n"
"Print Assumptions uu_scell_comm.\n"
"Print Assumptions uu_splice_pad.\n"
"Print Assumptions uu_bubble_len.\n"
"Print Assumptions uu_mtch_sound.\n"
"Print Assumptions uu_reaim_involutive.\n"
"Print Assumptions uu_fid_swap.\n"
"Print Assumptions uu_repo_found.\n"
"Print Assumptions uu_repo_faithful.\n"
              "Print Assumptions add_comm_std.\n"
              "Print Assumptions add_assoc_std.\n"
              "Print Assumptions mul_comm_std.\n\n"
              "(* " (show #exports) " exported / " (show #ents) " corpus entries swept;\n"
              "   3 headline laws (add_comm, add_assoc, mul_comm) landed on Coq's Nat.* via the bridge *)\n"]))
   (quit 0))
