(* Question 1 *)

let q1a_nat_of_int_tests : (int * nat) list =
  [ (0, Z)
  ; (1, S Z)
  ; (2, S (S Z))
  ; (5, S (S (S (S (S Z)))))
  ; (7, S (S (S (S (S (S (S Z)))))))
  ]

let q1a_nat_of_int (n : int) : nat =
  if (n < 0) then raise Invalid_test_case;
  let rec aux (n : int) (acc : nat) : nat =
    match n with
    | 0 -> acc
    | _ -> (aux [@tailcall]) (n - 1) (S acc)
  in
  aux n Z

let q1b_int_of_nat_tests : (nat * int) list =
  [ (Z, 0)
  ; (S Z, 1)
  ; (S (S Z), 2)
  ; (S (S (S (S (S Z)))), 5)
  ; (S (S (S (S (S (S (S Z)))))), 7)
  ]

let q1b_int_of_nat (n : nat) : int =
  let rec aux (n : nat) (acc : int) : int =
    match n with
    | Z -> acc
    | S n' -> (aux [@tailcall]) n' (1 + acc)
  in
  aux n 0

let q1c_add_tests : ((nat * nat) * nat) list =
  [ ((Z, Z), Z)
  ; ((Z, S Z), S Z)
  ; ((S Z, Z), S Z)
  ; ((S Z, S Z), S (S Z))
  ; ((S (S Z), S (S (S (S Z)))), S (S (S (S (S (S Z))))))
  ]

let rec q1c_add (n : nat) (m : nat) : nat =
  match n with
  | Z -> m
  | S n -> S (q1c_add n m)


(* Question 2 *)

let q2a_neg (e : exp) : exp = Times (Const (-1.0), e)

let q2b_minus (e1 : exp) (e2 : exp) : exp = Plus (e1, q2a_neg e2)

let rec q2c_pow (e1 : exp) (n : nat) : exp =
  match n with
  | Z -> Const 1.
  | S n -> Times (e1, q2c_pow e1 n)

(* Question 3 *)

let eval_tests : ((float * exp) * float) list =
  [ ((1., Const 0.), 0.)
  ; ((2., Var), 2.)
  ; ((2., Plus (Var, Const 3.)), 5.)
  ; ((2., Plus (Times (Var, Const 3.), Var)), 8.)
  ; ((6., Div (Var, Const 3.)), 2.)
  ]

let rec eval (a : float) (e : exp) : float =
  match e with
  | Const k -> k
  | Var -> a
  | Plus (e1, e2) -> eval a e1 +. eval a e2
  | Times (e1, e2) -> eval a e1 *. eval a e2
  | Div (e1, e2) -> eval a e1 /. eval a e2


(* Question 4 *)

let diff_tests : (exp * exp) list =
  [ (Const 1., Const 0.)
  ; (Var, Const 1.)
  ; (Plus (Const 7., Var), Plus (Const 0., Const 1.))
  ; (Times (Const 2., Var), Plus (Times (Const 0., Var), Times (Const 2., Const 1.)))
  ; (Div (Var, Const 3.),
     Div (q2b_minus (Times (Const 1., Const 3.)) (Times (Var, Const 0.)),
          Times (Const 3., Const 3.)))
  ]

let rec diff (e : exp) : exp =
  match e with
  | Const _ -> Const 0.0
  | Var -> Const 1.0
  | Plus (e1, e2) -> Plus (diff e1, diff e2)
  | Times (e1, e2) -> Plus (Times (diff e1, e2), Times (e1, diff e2))
  | Div (e1, e2) -> Div (q2b_minus (Times (diff e1, e2)) (Times (e1, diff e2)), Times (e2,e2))
