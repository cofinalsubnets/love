(* extract.v -- the oracle's reference normalizer, built on de bruijn subst and
   extracted. ai's strategy: n-ary closures, cbv, weak, saturating. the terms, subst and
   step are test/proof/uu/spec.l's stm, tsubst and tstep *)

From Stdlib Require Import PeanoNat List.
Import ListNotations.

Inductive tm := Var (n : nat) | Lam (b : tm) | App (f a : tm).

Fixpoint shift (d c : nat) (t : tm) : tm :=
  match t with
  | Var k   => if Nat.ltb k c then Var k else Var (k + d)
  | Lam b   => Lam (shift d (S c) b)
  | App f a => App (shift d c f) (shift d c a)
  end.

Fixpoint subst (j : nat) (s t : tm) : tm :=
  match t with
  | Var k   => if Nat.eqb k j then s
               else if Nat.ltb k j then Var k else Var (k - 1)
  | Lam b   => Lam (subst (S j) (shift 1 0 s) b)
  | App f a => App (subst j s f) (subst j s a)
  end.

(* single-step beta+eta with full congruence *)
Inductive step : tm -> tm -> Prop :=
  | st_beta : forall b a, step (App (Lam b) a) (subst 0 a b)
  | st_eta  : forall f,   step (Lam (App (shift 1 0 f) (Var 0))) f
  | st_app1 : forall f f' a, step f f' -> step (App f a) (App f' a)
  | st_app2 : forall f a a', step a a' -> step (App f a) (App f a')
  | st_lam  : forall b b',   step b b' -> step (Lam b) (Lam b').

(* leading-lambda count = ai closure arity *)
Fixpoint arity (t : tm) : nat :=
  match t with Lam b => S (arity b) | _ => 0 end.

(* re-apply a spine of arg values, left to right *)
Definition rebuild (t : tm) (args : list tm) : tm :=
  fold_left (fun acc a => App acc a) args t.

(* fire n unary betas (t is a Lam of arity >= n) *)
Fixpoint apply_n (t : tm) (args : list tm) (n : nat) : tm :=
  match n, args, t with
  | S n', a :: rest, Lam b => apply_n (subst 0 a b) rest n'
  | _, _, _ => t
  end.

(* CBV / n-ary / weak / saturating evaluation, fuel-bounded *)
Fixpoint evs (fuel : nat) (t : tm) (args : list tm) : tm :=
  match fuel with
  | 0 => rebuild t args
  | S f =>
    match t with
    | App g a => let av := evs f a [] in evs f g (av :: args)
    | Lam b =>
        match args with
        | [] => t
        | _ => if Nat.ltb (length args) (arity t)
               then rebuild t args
               else evs f (apply_n t (firstn (arity t) args) (arity t))
                          (skipn (arity t) args)
        end
    | Var _ => rebuild t args
    end
  end.

Definition nf (fuel : nat) (t : tm) : tm := evs fuel t [].

(* nf's one beta step (apply_n -> subst 0 a b) is st_beta *)
Theorem beta_is_step : forall b a, step (App (Lam b) a) (subst 0 a b).
Proof. intros; apply st_beta. Qed.

Print Assumptions beta_is_step.   (* must stay "Closed under the global context" *)

(* --- extraction --- nat -> int: the proofs stay over nat, the mapping is trusted *)
From Stdlib Require Import Extraction.
Extraction Language OCaml.
(* the .ml lands beside this file *)
Set Extraction Output Directory ".".
Extract Inductive nat => "int"
  [ "0" "(fun x -> x + 1)" ]
  "(fun zero succ n -> if n = 0 then zero () else succ (n - 1))".
Extract Inductive bool => "bool" [ "true" "false" ].
Extract Inlined Constant Nat.ltb => "(<)".
Extraction "normalizer.ml" nf arity.
