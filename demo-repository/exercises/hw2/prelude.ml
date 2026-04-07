exception Not_implemented

(** The exception raised when a test case has an input outside the domain of
    the tested function. *)
exception Invalid_test_case

type nat =
  | Z
  | S of nat

type exp =
  | Const of float
  | Var
  | Plus of exp * exp
  | Times of exp * exp
  | Div of exp * exp
