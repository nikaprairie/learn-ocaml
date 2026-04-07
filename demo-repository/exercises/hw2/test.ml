open Test_lib
open Report

module Mutation = Mutation_test.Make (Test_lib)
open Mutation

(* Mutation exposes a function passed_mutation_testing but there's no room to configure
   it at all. So, we clone it, including private constants that it uses, and modify
   it ourselves. When possible, this should be moved into the Mutation module itself. *)
(* Consider: All but one, or >=80%? This is fine for now, at any rate. *)
let count_mutation_failures report =
  (* These are the magic constants. *)
  let section_header = "Your tests..." in (* Mutation.section_header, which is private *)
  let stud_header = "...against your implementation" in (* Mutation.stud_header `` *)
  let count_failures items =
    let rec do_report items =
      List.fold_left (fun c item ->
          c + do_item item)
        0 items
    and do_item = function
      | Message (_text, status) ->
        begin match status with
          | Penalty _ | Failure -> 1
          | Success _ | Warning | Informative | Important -> 0
        end
      | Section (_title, contents) -> do_report contents
      | SectionMin (_title, contents, _min) -> do_report contents
    in do_report items
  in
  match report with
    | [Section ([Text title], items)] when String.equal title section_header ->
        (* Remove the student implementation section, if present *)
        let report' =
          List.filter
            (function
              | Section ([Text title], _) ->
                  not (String.equal title stud_header)
              | _ -> true)
            items
        in
        count_failures report'
    | _ -> 0

(* Next goal: process a solution report (student code against our tests) to
   determine (1) if the student achieved >=90% passrate, and (2) how many
   points each test was worth. Then, give them the missing points for free. *)

(* Analyze a sol_report for the number of test cases, the number passed, and
   (if available) the value of a pass. *)
type test_report_info = { num_passed : int; num_total : int; point_value : int option }
let empty_report_info = { num_passed = 0; num_total = 0; point_value = None }
let solution_test_info report : test_report_info =
  let succeed (p : int) (t : test_report_info) : test_report_info =
    begin match t.point_value with
      | Some p' -> if p <> p' then failwith "Tests worth different amount of points? I don't know how to handle thresholding."
      | None    -> ()
    end;
    { num_passed = t.num_passed + 1; num_total = t.num_total + 1; point_value = Some p }
  in
  let fail (t : test_report_info) : test_report_info =
    {t with num_total = t.num_total + 1}
  in
  let analyze items =
    let rec do_report items =
      List.fold_left do_item empty_report_info items
    and do_item t = function
      | Message (_text, status) ->
        begin match status with
          | Penalty _ | Failure -> fail t
          | Success n -> succeed n t
          | Warning | Informative | Important -> t
        end
      | Section (_title, contents) -> do_report contents
      | SectionMin (_title, contents, _min) -> do_report contents
    in do_report items
  in analyze report (* I don't think there should be any section header here. *);;

let applied_threshold_msg rate = 
  let int_rate = int_of_float (rate *. 100.) in
  "You have passed at least "
    ^ string_of_int int_rate
    ^ "% of our tests. You get full marks!"
let incomplete_info_msg1 =
  "LearnOCaml says the section is incomplete because of failing test(s)."
let incomplete_info_msg2 =
  "You may complete them if you like, but you have full marks."
(* This is useful for positioning the thresholding message after an initial
informative message in the report. *)
let insert_messages_after_info messages = function
  | (Message (_text, Informative) as msg) :: rest ->
    msg :: (messages @ rest)
  | report -> messages @ report

(* Workhorse for creating the user feedback about thresholding. *)
let give_free_points ?(threshold_rate = 0.9) num_failures
                     points_per_failure report =
  if num_failures = 0 then report
  else if num_failures < 0 then failwith "Negative failure count?"
  else
    let points_per_failure = match points_per_failure with
      | Some p -> p
      | None -> failwith "Passed threshold tests but no point value?"
    in
    let reward = Success (points_per_failure * num_failures) in
    let reward_item = Message ([Text (applied_threshold_msg threshold_rate)], reward) in
    let mk_info msg = Message ([Text msg], Informative) in
    let messages =
      [mk_info incomplete_info_msg1; mk_info incomplete_info_msg2; reward_item]
    in insert_messages_after_info messages report

let apply_thresholding ?(threshold_rate = 0.9) sol_report =
  let { num_passed; num_total; point_value } = solution_test_info sol_report in
  let rate = float_of_int num_passed /. float_of_int num_total in
  if rate < threshold_rate
    then sol_report
    else give_free_points ~threshold_rate 
                          (num_total - num_passed)
                          point_value
                          sol_report

(* Helper function to hide solution report unless mutation testing passed,
   And to apply Grade Thresholding per Winter2024 policy. *)
let hidden_sol_msg =
  "The tests we have run on your code will be hidden " ^
  "until you improve your test cases."
let concat_reports ?(threshold_rate = 0.9) mut_report ?(middle = []) sol_report =
  let mut_fails = count_mutation_failures mut_report in
  let sol_report =
    (* All but one, or >=80%? Going with all but one for now. *)
    if mut_fails <= 1 then sol_report
    else
      let (score, _) = Report.result sol_report in
      [Message ([Text hidden_sol_msg], Important);
       Message ([Text "[HIDDEN TESTS]"], Success score)]
  in
  let sol_report =
    if mut_fails = 0
      (* Only apply solution thresholding if ALL mutations were passed. *)
      then apply_thresholding ~threshold_rate sol_report
      else sol_report
  in
  let sol_report =
    [Section ([Text "Our tests..."], sol_report)]
  in
  mut_report @ middle @ sol_report

module Sampler = struct
  let rec nat_of_int (n : int) : nat =
    match n with
    | 0 -> Z
    | _ -> S (nat_of_int (n - 1))

  let sample_nat () =
    let x = Random.int 20 in
    nat_of_int x

  let sample_nat_pair () =
    (sample_nat (), sample_nat ())

  let sample_non_negative_int () =
    Random.int 30

  let choice choices () =
    let length = Array.length choices in
    let i = Random.int length in
    Array.get choices i ()

  let rec sample_exp ?(maximum_depth = 10) () =
    if maximum_depth = 1 then
      choice [| sample_const; sample_var |] ()
    else
      let maximum_depth = 1 + Random.int (maximum_depth - 1) in
      choice
        [| sample_const
        ; sample_var
        ; sample_plus ~maximum_depth
        ; sample_times ~maximum_depth
        ; sample_div ~maximum_depth
        |]
        ()

  and sample_const () =
    Const (sample_float ())

  and sample_var () =
    Var

  and sample_plus ?maximum_depth () =
    let x = sample_exp ?maximum_depth ()
    and y = sample_exp ?maximum_depth ()
    in Plus (x, y)

  and sample_times ?maximum_depth () =
    let x = sample_exp ?maximum_depth ()
    and y = sample_exp ?maximum_depth ()
    in Times (x, y)
  
  and sample_div ?maximum_depth () =
    let x = sample_exp ?maximum_depth ()
    and y = sample_exp ?maximum_depth ()
    in Div (x, y)

  let sample_exp_pair ?maximum_depth () =
    (sample_exp ?maximum_depth (), sample_exp ?maximum_depth ())
  
  let sample_float_exp_pair ?maximum_depth () =
    (sample_float (), sample_exp ?maximum_depth ())
end

(** Graders *)

let test_fn_1
  ty name
  ?(mut_compare = (=)) muts
  ?(sol_compare = test) sol_tests =
  let mut_report =
    test_unit_tests_1 ty name
      ~test: mut_compare
      muts
  in
  let sol_report =
    test_function_1_against_solution ty name
      ~test: sol_compare
      ~gen: 0
      sol_tests
  in
  concat_reports mut_report sol_report

let test_fn_2
  ty name
  ?(mut_compare = (=)) muts
  ?(sol_compare = test) sol_tests =
  let mut_report =
    test_unit_tests_2 ty name
      ~test: mut_compare
      muts
  in
  let sol_report =
    test_function_2_against_solution ty name
      ~test: sol_compare
      ~gen: 0
      sol_tests
  in
  concat_reports mut_report sol_report

let float_approximately_equal x y = abs_float (x -. y) < 0.0001

let rec exp_equal x y =
  match (x, y) with
  | Const v1, Const v2 -> float_approximately_equal v1 v2
  | Var, Var -> true
  | Plus (x1, x2), Plus (y1, y2) ->
    (exp_equal x1 y1 && exp_equal x2 y2)
    || (exp_equal x1 y2 && exp_equal x2 y1)
  | Times (x1, x2), Times (y1, y2) ->
    (exp_equal x1 y1 && exp_equal x2 y2)
    || (exp_equal x1 y2 && exp_equal x2 y1)
  (* | Pow (x, c), Pow (y, d) -> exp_equal x y && c = d *)
  | Div (x1, x2), Div (y1, y2) -> 
    (exp_equal x1 y1 && exp_equal x2 y2)
  | _ -> false

(** Question 1 *)

let rec q1a_nat_of_int_mut1 (n : int) : nat =
  if (n < 0) then raise Invalid_test_case;
  match n with
  | 0 | 1 -> Z
  | _ -> S (q1a_nat_of_int_mut1 (n - 1))

let test_q1a_nat_of_int () =
  let tests =
    sample_list
      ~min_size:4
      ~max_size:4
      ~dups:false
      Sampler.sample_non_negative_int
      ()
  in
  let report =
    test_fn_1
      [%ty: int -> nat] "q1a_nat_of_int"
      [ ("Incorrect base case", 1, q1a_nat_of_int_mut1) ]
      tests
  in
  Section ([Text "Question 1a:"; Code "q1a_nat_of_int"], report)

let rec q1b_int_of_nat_mut1 (n : nat) : int =
  let rec aux (n : nat) (acc : int) : int =
    match n with
    | Z -> acc
    | S n' -> aux n' (1 + acc)
  in
  aux n 1

let test_q1b_int_of_nat () =
  let tests =
    sample_list
      ~min_size:4
      ~max_size:4
      ~dups:false
      Sampler.sample_nat
      ()
  in
  let report =
    test_fn_1
      [%ty: nat -> int] "q1b_int_of_nat"
      [ ("Incorrect initial value for the accumulator", 1, q1b_int_of_nat_mut1)
      ]
      tests
  in
  Section ([Text "Question 1b:"; Code "q1b_int_of_nat"], report)

module List = struct
  include List

  let rec find_map f = function
    | [] -> None
    | x :: l ->
       begin match f x with
         | Some _ as result -> result
         | None -> find_map f l
       end
end

let find_binding (code_ast : Parsetree.structure) (function_identifier : string) : (Asttypes.rec_flag * Parsetree.expression) option =
  let open Parsetree in
  let find_target_in_structure_item (item : structure_item) : (Asttypes.rec_flag * Parsetree.expression) option =
    match item with
    | { pstr_desc = Pstr_value (rec_flag, bindings); _ } ->
      List.find_map
        (fun { pvb_pat = { ppat_desc; _ }; pvb_expr; _ } ->
          match ppat_desc with
          | Ppat_var { Asttypes.txt; _ } when function_identifier = txt -> Some (rec_flag, pvb_expr)
          | _ -> None
        )
        bindings
    | _ -> None
  in
  List.find_map find_target_in_structure_item (List.rev code_ast)

let longident_to_string longident =
  Format.asprintf "%a"
    (Format.pp_print_list
      ~pp_sep:(fun ppf () -> Format.pp_print_string ppf ".")
      Format.pp_print_string)
    (Longident.flatten longident)

let applies_only expression_ast function_identifier =
  (* OCaml 4.05 does not feature the [Ast_iterator] module. *)
  let open Parsetree in
  let open Ast_helper in
  let open Ast_mapper in
  let satisfies_criterion = ref true in
  let mapper =
    { default_mapper
      with expr =
        fun sub expr ->
          (match expr with
          | { pexp_desc = Pexp_apply (a, l); _ } -> (
            match a with
            | { pexp_desc = Pexp_ident { Asttypes.txt; _ }; _ } when longident_to_string txt = function_identifier -> ()
            | other -> satisfies_criterion := false
            );
          | _ -> ()
          );
          default_mapper.expr sub expr
    }
  in
  let _ = (mapper.expr mapper expression_ast) in
  !satisfies_criterion

let rec q1c_add_mut1 (n : nat) (m : nat) : nat =
  match n with
  | Z -> S (m)
  | S n -> S (q1c_add_mut1 n m)

let rec q1c_add_mut2 (n : nat) (m : nat) : nat =
  match n with
  | Z -> m
  | S n -> q1c_add_mut2 n m
  
let test_q1c_add () =
  match find_binding code_ast "q1c_add" with
  | Some (Asttypes.Nonrecursive, ast) ->
    Section
      ( [ Text "Question 1c:"; Code "q1c_add" ]
      , [ Message ([ Code "q1c_add"; Text " must be recursive"], Failure) ])
  | Some (Asttypes.Recursive, ast) when not (applies_only ast "q1c_add") ->
    Section
      ( [ Text "Question 1c:"; Code "q1c_add" ]
      , [ Message (
          [ Text "Your implementation of "
          ; Code "q1c_add"
          ; Text " must not apply functions other than "
          ; Code "q1c_add"
          ], Failure) ])
  | _ ->
    let tests =
      (Z, Z) ::
      sample_list
        ~min_size:8
        ~max_size:8
        ~dups:false
        Sampler.sample_nat_pair ()
    in
    let report =
      test_fn_2
        [%ty: nat -> nat -> nat] "q1c_add"
        [ ("Incorrect base case when n = Z", 1, q1c_add_mut1)
        ; ("Incorrect recursive case", 1, q1c_add_mut2)
        ]
        tests
    in
    Section ([ Text "Question 1c:"; Code "q1c_add" ], report)

(** Question 2 *)

let test_q2a_neg () =
  let tests =
    sample_list
      ~min_size:1
      ~max_size:1
      ~dups:false
      Sampler.sample_exp
      ()
  in
  let report =
    test_function_1_against_solution
      [%ty: exp -> exp] "q2a_neg"
      ~test:(test_eq_ok exp_equal)
      ~gen:0
      tests
  in
  Section ([ Text "Question 2a:"; Code "q2a_neg" ], report)

let test_q2b_minus () =
  let tests =
    sample_list
      ~min_size:1
      ~max_size:1
      ~dups:false
      Sampler.sample_exp_pair
      ()
  in
  let report =
    test_function_2_against_solution
      [%ty: exp -> exp -> exp] "q2b_minus"
      ~test:(test_eq_ok exp_equal)
      ~gen:0
      tests
  in
  Section ([ Text "Question 2b:"; Code "q2b_minus" ], report)

let test_q2c_pow () =
  let tests =
    sample_list
      ~min_size:1
      ~max_size:1
      ~dups:false
      (fun () -> (Sampler.sample_exp (), Sampler.sample_nat ()))
      ()
  in
  let report =
    test_function_2_against_solution
      [%ty: exp -> nat -> exp] "q2c_pow"
      ~test:(test_eq_ok exp_equal)
      ~gen:0
      tests
  in
  Section ([ Text "Question 2c:"; Code "q2c_pow" ], report)

(** Question 3 *)

let rec eval_mut_hates_const (a : float) (e : exp) : float =
  match e with
  | Const _ -> 0.
  | Var -> a
  | Plus (e1, e2) -> eval_mut_hates_const a e1 +. eval_mut_hates_const a e2
  | Times (e1, e2) -> eval_mut_hates_const a e1 *. eval_mut_hates_const a e2
  | Div (e1, e2) -> eval_mut_hates_const a e1 /. eval_mut_hates_const a e2

let rec eval_mut1 (a : float) (e : exp) : float =
  match e with
  | Const k -> k
  | Var -> 0.
  | Plus (e1, e2) -> eval_mut1 a e1 +. eval_mut1 a e2
  | Times (e1, e2) -> eval_mut1 a e1 *. eval_mut1 a e2
  | Div (e1, e2) -> eval_mut1 a e1 /. eval_mut1 a e2 

let rec eval_mut2 (a : float) (e : exp) : float =
  match e with
  | Const k -> k
  | Var -> a
  | Plus (e1, e2) -> eval_mut2 a e1 
  | Times (e1, e2) -> eval_mut2 a e1 *. eval_mut2 a e2
  | Div (e1, e2) -> eval_mut2 a e1 /. eval_mut2 a e2 

let rec eval_mut3 (a : float) (e : exp) : float =
  match e with
  | Const k -> k
  | Var -> a
  | Plus (e1, e2) -> eval_mut3 a e1 +. eval_mut3 a e2
  | Times (e1, e2) -> eval_mut3 1. e1 *. eval_mut3 0. e2
  | Div (e1, e2) -> eval_mut3 a e1 /. eval_mut3 a e2 

let rec eval_mut4 (a : float) (e : exp) : float =
  match e with
  | Const k -> k
  | Var -> a
  | Plus (e1, e2) -> eval_mut4 a e1 +. eval_mut4 a e2
  | Times (e1, e2) -> eval_mut4 a e1 *. eval_mut4 a e2
  | Div (e1, e2) -> eval_mut4 a e1 /. eval_mut4 a e1  

let test_eval () =
  let tests =
    sample_list
      ~min_size:8
      ~max_size:8
      ~dups:false
      Sampler.sample_float_exp_pair
      ()
  in
  let report =
    test_fn_2
      [%ty: float -> exp -> float] "eval"
      ~mut_compare:float_approximately_equal
      ~sol_compare:(test_eq_ok float_approximately_equal)
      [ ("Incorrect handling of Const", 1, eval_mut_hates_const)
      ; ("Incorrect substitution for Var", 1, eval_mut1)
      ; ("Incorrect evaluation of Plus", 1, eval_mut2)
      ; ("Incorrect recursive substitution for Var", 1, eval_mut3)
      ; ("Incorrect recursive evaluation of Div", 1, eval_mut4)
      ]
      tests
  in
  Section ([ Text "Question 3:"; Code "eval" ], report)

(** Question 4 *)

let q2a_neg (e : exp) : exp = Times (Const (-1.0), e)
let q2b_minus (e1 : exp) (e2 : exp) : exp = Plus (e1, q2a_neg e2)

let rec diff_mut1 (e : exp) : exp =
  match e with
  | Const _ -> Const 1.0
  | Var -> Const 1.0
  | Plus (e1, e2) -> Plus (diff_mut1 e1, diff_mut1 e2)
  | Times (e1, e2) -> Plus (Times (diff_mut1 e1, e2), Times (e1, diff_mut1 e2))
  | Div (e1, e2) -> Div (q2b_minus (Times (diff_mut1 e1, e2)) (Times (e1, diff_mut1 e2)), Times (e2, e2))

let rec diff_mut2 (e : exp) : exp =
  match e with
  | Const _ -> Const 0.0
  | Var -> Const 0.0
  | Plus (e1, e2) -> Plus (diff_mut2 e1, diff_mut2 e2)
  | Times (e1, e2) -> Plus (Times (diff_mut2 e1, e2), Times (e1, diff_mut2 e2))
  | Div (e1, e2) -> Div (q2b_minus (Times (diff_mut2 e1, e2)) (Times (e1, diff_mut2 e2)), Times (e2, e2))

let rec diff_mut3 (e : exp) : exp =
  match e with
  | Const _ -> Const 0.0
  | Var -> Const 1.0
  | Plus (e1, e2) -> Plus (diff_mut3 e1, diff_mut3 e2)
  | Times (e1, e2) -> Times (diff_mut3 e1, e2)
  | Div (e1, e2) -> Div (q2b_minus (Times (diff_mut3 e1, e2)) (Times (e1, diff_mut3 e2)), Times (e2, e2))

let rec diff_mut4 (e : exp) : exp =
  match e with
  | Const _ -> Const 0.0
  | Var -> Const 1.0
  | Plus (e1, e2) -> Plus (diff_mut4 e1, diff_mut4 e2)
  (* The error is `Times (diff_mut4 e1 e1)` *)
  | Times (e1, e2) -> Plus (Times (diff_mut4 e1, e1), Times (e1, diff_mut4 e1))
  | Div (e1, e2) -> Div (q2b_minus (Times (diff_mut4 e1, e2)) (Times (e1, diff_mut4 e2)), Times (e2, e2))

let rec diff_mut5 (e : exp) : exp =
  match e with
  | Const _ -> Const 0.0
  | Var -> Const 1.0
  | Plus (e1, e2) -> Plus (diff_mut5 e1, diff_mut5 e2)
  | Times (e1, e2) -> Plus (Times (diff_mut5 e1, e2), Times (e1, diff_mut5 e2))
  | Div (e1, e2) -> Div (Plus (Times (diff_mut5 e1, e2), Times (e1, diff_mut5 e2)), Times (e2, e2))

let test_diff () =
  let tests =
    sample_list
      ~min_size:10
      ~max_size:10
      ~dups:false
      Sampler.sample_exp
      ()
  in
  let report =
    test_fn_1
      [%ty: exp -> exp] "diff"
      ~mut_compare:exp_equal
      ~sol_compare:(test_eq_ok exp_equal)
      [ ("Incorrect derivative for Const", 1, diff_mut1)
      ; ("Incorrect derivative for Var", 1, diff_mut2)
      ; ("Incorrect derivative for Times", 1, diff_mut3)
      ; ("Incorrect recursive differentiation", 1, diff_mut4)
      ; ("Incorrect derivative for Div", 1, diff_mut5)
      ]
      tests
  in
  Section ([ Text "Question 4:"; Code "diff" ], report)

(** Main *)

let () =
  let tests =
    [ ("Grading q1a_nat_of_int", test_q1a_nat_of_int)
    ; ("Grading q1b_int_of_nat", test_q1b_int_of_nat)
    ; ("Grading q1c_add", test_q1c_add)
    ; ("Grading q2a_neg", test_q2a_neg)
    ; ("Grading q2b_minus", test_q2b_minus)
    ; ("Grading q2c_pow", test_q2c_pow)
    ; ("Grading eval", test_eval)
    ; ("Grading diff", test_diff)
    ]
  in
  set_result
  @@ ast_sanity_check code_ast
  @@ fun () ->
    tests
    |> List.fold_left
      (fun reports (test_label, test) ->
        set_progress test_label;
        let report = test () in
        report :: reports
      )
      []
    |> List.rev
