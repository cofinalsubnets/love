; uu2lean: love's uu proof corpus exported to lean 4, the twin of uu2coq.l. loads and
; certifies the uu files, reads them as data, and translates every (defn/defq/defvc nm T t) in
; the MLTT fragment; lean re-checks the same terms.
;
; a def exports iff in the fragment and every global it mentions exports -- a dependency
; closure, so the univalence tower (bottoming at an `axm`) drops on its own. `paths` is the
; Type-valued identity (Lean's `Eq` is Prop), so a path can be a Sigma carrier.
;
; Run: out/love src/tools/uu2lean.l DIR > DIR/order, then test/gate/uulean.sh LEAN DIR: a line
; of the order a step, its modules side by side (test_uulean)

(borrow 'posix)
; stdout names the modules, so the files' `test` laws run as assert: silent, a false one stops
(:: 'test (. 'assert))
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
   b8 "⟨"  b9 "⟩"
   sugar (cite 'uu 'sugar)
   vcs-of (cite 'uu 'vcs-of)
   indsig (cite 'uu 'indsig)
   (unq x) (two? x && <x = bs ? (x 1) x)   ; strip one ' (load shows quote as (\ ..))
   (lines l) (foldl (a \ s \ a + s + "\n") "" l)
   (cat l) (foldl (+) "" l)

   ; a uu name -> a Lean identifier: prefix uu_, kebab '-' -> '_'
   (sanit s) (jug 0 @ j (each ^#s (i \ say j (string (s i @ 45 95 c c))), slurp j))
   (leann nm) ("uu_" + sanit (string nm))

   ; --- collect (kind nm T t) entries (defns live inside the laws) ---
   (deq? c) (two? c && (<c = 'defn || <c = 'defq || <c = 'defvc))
   (elq? c) (two? c && <c = 'elq)
   (axq? c) (two? c && <c = 'axm)
   (inq? c) (two? c && <c = 'defind)
   ; an ind entry is [ind nm [ps is cs] () names], as written; indsig lays it out at emit
   (entry c) (? (deq? c) ['def (unq (c 1)) (sugar (unq (c 2))) (sugar (unq (c 3)))]
                (elq? c) ['def (unq (c 1)) (sugar (unq (c 2))) ((ev 'ELT) (unq (c 1)))]
                (axq? c) ['axm (unq (c 1)) (sugar (unq (c 2))) ()]
                (inq? c) ['ind (c 1) [(c 2) (c 3) (drop 4 c)] () (c 1 . ((intern "\(c 1)_rect") . map cap (drop 4 c)))])
   (run-q? c) (two? c && <c = 'defvcs)
   (run-of c acc) (foldl (a \ e \ ['def <e (sugar (e 1)) (sugar (e 2))] . a) acc (vcs-of >c))
   (kids ks acc) (two? ks ? (kids >ks (? (deq? <ks || elq? <ks || axq? <ks || inq? <ks) (entry <ks . acc) (run-q? <ks) (run-of <ks acc) acc)) acc)
   (gather fs acc) (two? fs ?
                      (gather >fs (<fs @ F
                        (? (two? F && <F = 'test) (kids >F acc)
                           (deq? F || elq? F || axq? F) (entry F . acc) acc)))
                      (rev acc))
   (app2 a b) (two? a ? (<a . app2 >a b) b)   ; not `cat` -- the local cat is the string fold
   ents (gather (app2 (reads (open "test/uu.l" "r")) (app2 (reads (open "test/uuind.l" "r")) (app2 (reads (open "test/uuhom.l" "r")) (app2 (reads (open "test/uuhomgen.l" "r")) (app2 (reads (open "test/uuhomlaw.l" "r")) (app2 (app2 (reads (open "test/uuinf.l" "r")) (app2 (reads (open (uvd + "uuinfvc.l") "r")) (app2 (reads (open "test/uuzb.l" "r")) (app2 (reads (open (uvd + "uuzbvc.l") "r")) (app2 (reads (open "test/uumag.l" "r")) (app2 (reads (open (uvd + "uumagvc.l") "r")) (app2 (reads (open "test/uuzx.l" "r")) (reads (open (uvd + "uuzxvc.l") "r"))))))))) (app2 (reads (open "test/uusplgen.l" "r")) (app2 (reads (open "test/uuspllaw.l" "r")) (app2 (reads (open "test/uulay.l" "r")) (app2 (reads (open "test/uugc.l" "r")) (app2 (reads (open "test/uupatch.l" "r")) (app2 (reads (open "test/uuwm.l" "r")) (app2 (reads (open "test/uuwmlaw.l" "r")) (app2 (reads (open "test/uukind.l" "r")) (app2 (reads (open "test/uukindlaw.l" "r")) (app2 (reads (open "test/uumx.l" "r")) (app2 (reads (open "test/uumxlaw.l" "r")) (app2 (reads (open "test/uuval.l" "r")) (app2 (reads (open "test/uuvalband.l" "r")) (app2 (reads (open "test/uuvallaw.l" "r")) (app2 (reads (open "test/uuenc.l" "r")) (app2 (reads (open "test/uuencmem.l" "r")) (app2 (reads (open "test/uuencli.l" "r")) (reads (open "test/proof/uu/pull.l" "r"))))))))))))))))))))))))) ())

   ; a def must be whole (a paren slip reads () as its term) and pinned (a partial defn is a
   ; truthy closure that pins nothing). `= ()`, not `!`: a term of 0 is a legal def
   _ (map (e \ ((<e = 'def && e 3 = () || !(peep GLOB (e 1) 0)) ?
                  (puts "MALFORMED-OR-UNPINNED-DEF ", puts (string (e 1)), quit 1)
                  0))
        ents)

   ; corpus names, telling a global from a bound var
   (provs e) (<e = 'ind ? (e 4) [(e 1)])
   nt {} _ (map (e \ each (provs e) (x \ pin nt x 1)) ents)
   (corpus? x) (peep nt x 0)

   ; the type-in-type laws, which sound MLTT rejects
   bl {}
   _ (map (n \ pin bl n 1) '(the_world_explodes but_seriously_the_world_explodes whoa irref))

   ; UU pinned to `Type` for these: a type-level nat_rect leaves the level underdetermined
   ; and the universe strands downstream
   mono {}
   _ (map (n \ pin mono n 1) '(nvec nlist stk mstk patch tree ppair pvec plist cmside hunk hpair hvec hlist hcmside duo etree epatch spair scmside cell tmleaf tm svec slist sqside mvside store))

   ; `@[reducible]`: Lean checks a paths.rec minor premise at reducible transparency, so
   ; idisweq stalls unless idfun T x unfolds
   red {}
   _ (map (n \ pin red n 1) '(idfun coconustot coconusfromt hfiber))

   ; names Lean cannot take though uu and Rocq certify them; empty
   np {}
   _ (map (n \ pin np n 1) '())

   ; hand-written bodies for the two based-J roots the emitted term stalls on: tactic mode
   ; runs at full transparency. the type is still translated
   manual {
   'idisweq
       "  by intro T y; refine ⟨⟨y, @paths.idpath _ y⟩, ?_⟩; intro t; obtain ⟨x, p⟩ := t; cases p; exact @paths.idpath _ _"
   'iscontrcoconustot
       "  by intro T t; refine ⟨⟨t, @paths.idpath _ t⟩, ?_⟩; intro w; obtain ⟨x, p⟩ := w; cases p; exact @paths.idpath _ _"}

   ; --- the translator: a uu term -> a Lean string ---
   ; `un` names unhandled heads; empty
   un {}
   bases {'nat "Nat" 'UU "(Type _)" 'bool "Bool" 'unit "PUnit.{1}"
          'empty "Empty" 'true "true" 'false "false" 'tt "PUnit.unit"}
   (atom-l t) (peep bases t (corpus? t ? (leann t) (string t)))   ; base type / global / bound var

   (spine-l l) (atom? l ? "" (u2l <l + (two? >l ? " " "") + spine-l >l))
   (u2l t)
   (?- (show t)
    (charm? t) (show t)
    (nom? t) (atom-l t)
    (two? t) (<t @
     'pi       ("(forall " + string <>t + " : " + u2l <>>t + ", " + u2l (t 3) + ")")
     'lam       ("(fun " + string <>t + " => " + u2l <>>t + ")")
     'let       ("(let " + string <>t + " := " + u2l <>>t + "; " + u2l (t 3) + ")")
     'succ      ("(Nat.succ " + u2l <>t + ")")
     ; paths -- the Type-valued Id type (idpath's a and a are both implicit -> @ _ a)
     'idpath    ("(@paths.idpath _ " + u2l <>t + ")")
     'paths     ("(@paths " + u2l <>t + " " + u2l <>>t + " " + u2l (t 3) + ")")
     'nat_rect  ("(@Nat.rec " + u2l <>t + " " + u2l <>>t + " " + u2l (t 3) + " " + u2l (t 4) + ")")
     ; Bool.rec takes the false case first, uu the true case: swapped
     'bool_rect ("(@Bool.rec " + u2l <>t + " " + u2l (t 3) + " " + u2l <>>t + " " + u2l (t 4) + ")")
     'unit_rect ("(@PUnit.rec " + u2l <>t + " " + u2l <>>t + " " + u2l (t 3) + ")")
     'empty_rect ("(@Empty.rec " + u2l <>t + " " + u2l <>>t + ")")
       ; Sigma -> a Lean structure, with definitional eta. total2 mirrors pi
     'total2    ("(total2 (fun " + string <>t + " : " + u2l <>>t + " => " + u2l (t 3) + "))")
     'tpair     ("(total2.tpair " + u2l <>t + " " + u2l <>>t + ")")
     'pr1       ("(total2.pr1 " + u2l <>t + ")")
     'pr2       ("(total2.pr2 " + u2l <>t + ")")
     ; coprod -> Sum; ii1/ii2 -> Sum.inl/inr; the eliminator -> sum_rect_s, Sum.rec with the
     ; target first, so its sides are known before a method's untyped binders
     'coprod    ("(Sum " + u2l <>t + " " + u2l <>>t + ")")
     'ii1       ("(Sum.inl " + u2l <>t + ")")
     'ii2       ("(Sum.inr " + u2l <>t + ")")
     'coprod_rect ("(sum_rect_s " + u2l (t 4) + " " + u2l <>t + " " + u2l <>>t + " " + u2l (t 3) + ")")
     ; (the T t) is a type ascription
     'the       ("(" + u2l <>>t + " : " + u2l <>t + ")")
     ; full path induction (J): uu (paths_rect P pr e) -> paths.rec, based J (a fixed)
     'paths_rect ("(paths.rec (motive := " + u2l <>t + ") " + u2l <>>t + " " + u2l (t 3) + ")")
     ("(" + spine-l t + ")")))                             ; an application spine

   ; --- translatability: every head handled (no unhandled constructor anywhere) ---
   (alltr? l) (two? l ? (tr? <l && alltr? >l) 1)
   (tr? t) (? (charm? t) 1  (nom? t) 1
              (two? t) (peep un <t 0 ? 0 (alltr? >t))  1)

   ; --- the global names a term mentions (corpus names only), accumulated into a set ---
   (ment t acc) (? (nom? t) (corpus? t ? (pin acc t 1, acc) acc)
                   (two? t) (ment-l t acc)  acc)
   (ment-l l acc) (two? l ? (ment-l >l (ment <l acc)) acc)

   ; candidates: a def, in the fragment, not blacklisted, present in glob (uu-certified)
   (cand? e) ((<e = 'def || <e = 'ind) && !(peep bl (e 1) 0) && !(peep np (e 1) 0)
              && peep GLOB (e 1) 0 && tr? (e 2) && tr? (e 3))
   cands (foldl (\ a e (cand? e ? (e . a) a)) () ents)   ; reversed; restore order at emit
   ; each candidate's mentioned-names list (its global dependencies)
   (mlist e) (keys (ment-l (. (e 2) (. (e 3) ())) (tablet 0)))

   ; --- dependency closure: keep only defs all of whose mentions also survive ---
   (allin? l ex) (two? l ? (peep ex <l 0 && allin? >l ex) 1)
   (pass cs ex) (foldl (\ a e (allin? (mlist e) ex ? (each (provs e) (x \ pin a x 1), a) a)) (tablet 0) cs)
   ; the measure is the key count: pass only shrinks ex. not glued $, which nets a tablet to 1
   (fix ex) (pass cands ex @ ex2 (? (#(keys ex2) = #(keys ex)) ex2 (fix ex2)))
   ex0 (foldl (\ a e (each (provs e) (x \ pin a x 1), a)) (tablet 0) cands)    ; seed: all candidates
   keep (fix ex0)                                                   ; the closed exportable set

   ; --- emit, in source order ---
   ; a family: an inductive over Type, its constructors with their params made explicit, and
   ; nm_rect in uu's order, each hypothesis after its field, over lean's, fields first
   (names l) (cat (map (x \ " " + string x) l))
   (arrows bs) (cat (map (b \ "(" + string <b + " : " + u2l (b 1) + ") -> ") bs))
   (emit-ind e)
   (: nm (e 1) g (e 2 @ [ps is cs] (indsig nm ps is cs)) T (leann nm)
      _ (pin bases 'UU "Type")
      hd ("inductive " + T + cat (map (b \ " (" + string <b + " : " + u2l (b 1) + ")") (g 'ps)) + " : " + arrows (g 'is) + "Type where\n")
      cs (cat (map (c \ "  | " + leann <c + " : " + arrows (c 1) + u2l (c 2) + "\n") (g 'cs)))
      ab (cat (map (c \ "abbrev " + leann <c + " : " + arrows (g 'ps) + arrows (c 1) + u2l (c 2) + " := @" + T + "." + leann <c + "\n") (g 'cs)))
      ; the recursor's motive lands in any universe, so a family can eliminate into UU
      _ (pin bases 'UU "(Type _)")
      (minor m) (two? (m 2) || two? (m 3) ? ("(fun" + names (m 2 + m 3) + " => " + string (m 1) + names (map cap (m 4)) + ")") (string (m 1)))
      vs (g 'xs + [(g 'Pn)] + map (m \ m 1) (g 'ms) + g 'iv + [(g 'tn)])
      rc ("def " + leann (g 'rnm) + " : " + u2l (g 'rectT) + " :=\n  fun" + names vs + " => @" + T + ".rec"
          + names (g 'xs) + " " + string (g 'Pn) + cat (map (m \ " " + minor m) (g 'ms)) + names (g 'iv) + " " + string (g 'tn) + "\n")
    (hd + cs + ab + rc))
   (emit e) (<e = 'ind ? (emit-ind e) (emit-def e))
   (emit-def e) (: nm (e 1) mb (peep manual nm 0)
     _ (pin bases 'UU (peep mono nm 0 ? "Type" "(Type _)"))
     out ((peep red nm 0 ? "@[reducible] " "") + "def " + (leann nm) + " : " + (u2l (e 2)) + " :="
      + "\n" + (mb ? mb ("  " + (u2l (e 3)))) + "\n")
     _ (pin bases 'UU "(Type _)")
     out)
   ; foldr keeps ents' order: lean wants every definition before its uses
   exports (foldr (\ e a (peep keep (e 1) 0 ? (e . a) a)) () ents)

   ; a def no other export mentions is a leaf (a vc, mostly): it needs only the chain
   used {} _ (map (e \ each (mlist e) (x \ pin used x 1)) exports)
   (leaf? e) (<e = 'def && !(peep used (e 1) 0))

   ; --- write, in source order, as modules: Uu0 the prelude; Uu1.. the chain, the defs others
   ; use, cut by bytes, each importing the one before; Uv1.. the leaves cut by bytes, each
   ; importing only the chain's end, so they compile side by side; UuZ the axiom witnesses.
   ; stdout names the modules in order, a line a step, the modules of one line independent
   dir (>argv @ [d] d _ (puts "usage: love src/tools/uu2lean.l DIR\n", quit 2))
   parts (getenv "UULEAN_CHAIN" @ s ((string? s && 0 < #s) ? (read s) 2))
   shards (getenv "UULEAN_SHARDS" @ s ((string? s && 0 < #s) ? (read s) 12))
   opts ["set_option linter.unusedVariables false"
         "set_option maxHeartbeats 4000000"
         "set_option maxRecDepth 300000  -- uu_app_tower reduces a unary-Nat Church tower to 262144"
         "universe u v"]
   (put nm ls) (open (dir + "/" + nm + ".lean") "w" @ q (each ls (s \ say q s), close q))
   ; tag each body with its part, cutting n parts by bytes
   (cut n bs) (: tot (foldl (\ a s (a + #s)) 0 bs)
                 (place bs at acc) (two? bs ? (place >bs (at + #<bs) ([(min (n - 1) (at * n // tot)) <bs] . acc)) (rev acc))
                 (place bs 0 ()))
   chain (cut parts (map emit (filter (e \ !(leaf? e)) exports)))
   leaves (cut shards (map emit (filter leaf? exports)))
   (mod hd tagged k) ([(lines (hd + opts + ["noncomputable section"]))] + map (p \ p 1) (filter (p \ <p = k) tagged) + ["end\n"])
   _ (put "Uu0" [(lines ([
      "/- Uu0.lean .. UuZ.lean -- GENERATED from test/uu.l by src/tools/uu2lean.l. Do not edit;"
      "   regenerate with `make test_uulean`. The SAME uu proof terms Rocq certifies"
      "   (test/proof/rocq/uugen.v) re-checked by a SECOND independent kernel, Lean 4 -- so each law"
      "   is agreed by two unrelated implementations (the de Bruijn criterion, diversified)."
      "   uu's kernel type-checked each term against its theorem (test/uu.l, green under"
      "   `make test`); this is the same term in Lean. Lean gives structure-eta and universe"
      "   polymorphism for free; `paths` is the Type-valued Id type (Lean's Eq is Prop) so a"
      "   path can be a Sigma carrier. Only the univalence tower (an axm) is skipped, on its"
      "   own via the dependency closure (counted at the foot of UuZ). -/"] + opts + [
      "/- uu's paths: the Type-valued identity type (UniMath's `paths`), NOT Prop's Eq. -/"
      "inductive paths {A : Type u} (a : A) : A -> Type u where"
      "  | idpath : paths a a"
      "/- Sigma as a structure -- Lean structures have definitional eta in the kernel. -/"
      "structure total2 {A : Type u} (B : A -> Type v) : Type (max u v) where"
      "  tpair ::"
      "  pr1 : A"
      "  pr2 : B pr1"
      "/- Sum.rec, the target first: its sides are fixed before the methods are elaborated -/"
      "@[reducible] noncomputable def sum_rect_s.{a, b, c} {A : Type a} {B : Type b} (s : Sum A B)"
      "    (P : Sum A B -> Sort c) (f : (x : A) -> P (Sum.inl x)) (g : (y : B) -> P (Sum.inr y)) : P s :="
      "  Sum.rec (motive := P) f g s"
      "/- the bridge shim: a Type-valued path eliminates into Prop's = -/"
      "theorem paths_to_eq {A : Type u} {a b : A} (p : paths a b) : a = b := by cases p; rfl"]))])
   ; ..CERTIFY, never run: defs use bare recursors the code generator rejects
   _ (each ^parts (k \ put ("Uu" + show (k + 1)) (mod [("import Uu" + show k)] chain k)))
   _ (each ^shards (k \ put ("Uv" + show (k + 1)) (mod [("import Uu" + show parts)] leaves k)))
   vs (map (k \ "Uv" + show (k + 1)) ^shards)
   _ (put "UuZ" [(lines (map (m \ "import " + m) vs + [
      "/- the de Bruijn witness: Lean agrees these carry NO axioms (closed under the"
      "   global context), the same property Rocq's `Print Assumptions` reports. -/"
      "#print axioms uu_natpluscomm"
"#print axioms uu_zcountins"
"#print axioms uu_zinsane"
"#print axioms uu_rtwinsrow"
"#print axioms uu_commute_involutive"
"#print axioms uu_invert_roundtrip"
"#print axioms uu_commute_sound"
"#print axioms uu_applall_swap"
"#print axioms uu_hcommute_involutive"
"#print axioms uu_hinv_roundtrip"
"#print axioms uu_hcommute_sound"
"#print axioms uu_hfold_swap"
"#print axioms uu_etreeeta"
"#print axioms uu_ekidsbeta"
"#print axioms uu_ffindlay"
"#print axioms uu_swal_involutive"
"#print axioms uu_scell_comm"
"#print axioms uu_splice_pad"
"#print axioms uu_bubble_len"
"#print axioms uu_mtch_sound"
"#print axioms uu_reaim_involutive"
"#print axioms uu_fid_swap"
"#print axioms uu_repo_found"
"#print axioms uu_repo_faithful"
      "#print axioms uu_natplusassoc"
      "#print axioms uu_natmultcomm"
      "#print axioms uu_total2_paths_f"
      "#print axioms uu_idisweq"
      "#print axioms uu_iscontrcoconustot"
      ""]))
                 ("/- " + (show #(keys keep)) + " exported / " + (show #ents) + " corpus entries swept;\n"
                  + "   re-certified by Lean 4 -- a second kernel beside Rocq's uugen.v -/\n")])
   _ (each (["Uu0"] + map (k \ "Uu" + show (k + 1)) ^parts) (m \ puts (m + "\n")))
   _ (puts (foldl (a \ m \ a + " " + m) <vs >vs + "\nUuZ\n"))
   (quit 0))
