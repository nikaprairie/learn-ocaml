open Test_lib
open Report
module Mutation = Mutation_test.Make (Test_lib)
open Mutation

let rec i2c (n : int) : 'b church =
  match n with 0 -> fun _s z -> z | _ -> fun s z -> s (i2c (n - 1) s z)

let c2i (n : 'b church) : int = n (fun x -> x + 1) 0
let random_church_nat bound = i2c (Random.int bound)

let random_church_nat_list size bound =
  let rec helper size bound l =
    if size = 0 then l
    else helper (size - 1) bound (random_church_nat bound :: l)
  in
  helper size bound []

let random_int_list size bound =
  let rec helper size bound l =
    if size = 0 then l else helper (size - 1) bound (Random.int bound :: l)
  in
  helper size bound []

(* Mutation exposes a function passed_mutation_testing but there's no room to configure
   it at all. So, we clone it, including private constants that it uses, and modify
   it ourselves. When possible, this should be moved into the Mutation module itself. *)
(* Consider: All but one, or >=80%? This is fine for now, at any rate. *)
let count_mutation_failures report =
  (* These are the magic constants. *)
  let section_header = "Your tests..." in
  (* Mutation.section_header, which is private *)
  let stud_header = "...against your implementation" in
  (* Mutation.stud_header `` *)
  let count_failures items =
    let rec do_report items =
      List.fold_left (fun c item -> c + do_item item) 0 items
    and do_item = function
      | Message (_text, status) -> (
          match status with
          | Penalty _ | Failure -> 1
          | Success _ | Warning | Informative | Important -> 0)
      | Section (_title, contents) -> do_report contents
      | SectionMin (_title, contents, _min) -> do_report contents
    in
    do_report items
  in
  match report with
  | [ Section ([ Text title ], items) ] when String.equal title section_header
    ->
      (* Remove the student implementation section, if present *)
      let report' =
        List.filter
          (function
            | Section ([ Text title ], _) ->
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
type test_report_info = {
  num_passed : int;
  num_total : int;
  point_value : int option;
}

let empty_report_info = { num_passed = 0; num_total = 0; point_value = None }

let solution_test_info report : test_report_info =
  let succeed (p : int) (t : test_report_info) : test_report_info =
    (match t.point_value with
    | Some p' ->
        if p <> p' then
          failwith
            "Tests worth different amount of points? I don't know how to \
             handle thresholding."
    | None -> ());
    {
      num_passed = t.num_passed + 1;
      num_total = t.num_total + 1;
      point_value = Some p;
    }
  in
  let fail (t : test_report_info) : test_report_info =
    { t with num_total = t.num_total + 1 }
  in
  let analyze items =
    let rec do_report items = List.fold_left do_item empty_report_info items
    and do_item t = function
      | Message (_text, status) -> (
          match status with
          | Penalty _ | Failure -> fail t
          | Success n -> succeed n t
          | Warning | Informative | Important -> t)
      | Section (_title, contents) -> do_report contents
      | SectionMin (_title, contents, _min) -> do_report contents
    in
    do_report items
  in
  analyze report (* I don't think there should be any section header here. *)

let applied_threshold_msg rate =
  let int_rate = int_of_float (rate *. 100.) in
  "You have passed at least " ^ string_of_int int_rate
  ^ "% of our tests. You get full marks!"

let incomplete_info_msg1 =
  "LearnOCaml says the section is incomplete because of failing test(s)."

let incomplete_info_msg2 =
  "You may complete them if you like, but you have full marks."

(* This is useful for positioning the thresholding message after an initial
   informative message in the report. *)
let insert_messages_after_info messages = function
  | (Message (_text, Informative) as msg) :: rest -> msg :: (messages @ rest)
  | report -> messages @ report

(* Workhorse for creating the user feedback about thresholding. *)
let give_free_points ?(threshold_rate = 0.9) num_failures points_per_failure
    report =
  if num_failures = 0 then report
  else if num_failures < 0 then failwith "Negative failure count?"
  else
    let points_per_failure =
      match points_per_failure with
      | Some p -> p
      | None -> failwith "Passed threshold tests but no point value?"
    in
    let reward = Success (points_per_failure * num_failures) in
    let reward_item =
      Message ([ Text (applied_threshold_msg threshold_rate) ], reward)
    in
    let mk_info msg = Message ([ Text msg ], Informative) in
    let messages =
      [
        mk_info incomplete_info_msg1; mk_info incomplete_info_msg2; reward_item;
      ]
    in
    insert_messages_after_info messages report

let apply_thresholding ?(threshold_rate = 0.9) sol_report =
  let { num_passed; num_total; point_value } = solution_test_info sol_report in
  let rate = float_of_int num_passed /. float_of_int num_total in
  if rate < threshold_rate then sol_report
  else
    give_free_points ~threshold_rate (num_total - num_passed) point_value
      sol_report

(* Helper function to hide solution report unless mutation testing passed,
   And to apply Grade Thresholding per Winter2024 policy. *)
let hidden_sol_msg =
  "The tests we have run on your code will be hidden "
  ^ "until you improve your test cases."

let concat_reports ?(threshold_rate = 0.9) mut_report ?(middle = []) sol_report
    =
  let mut_fails = count_mutation_failures mut_report in
  let sol_report =
    (* All but one, or >=80%? Going with all but one for now. *)
    if mut_fails <= 1 then sol_report
    else
      let score, _ = Report.result sol_report in
      [
        Message ([ Text hidden_sol_msg ], Important);
        Message ([ Text "[HIDDEN TESTS]" ], Success score);
      ]
  in
  let sol_report =
    if
      mut_fails = 0
      (* Only apply solution thresholding if ALL mutations were passed. *)
    then apply_thresholding ~threshold_rate sol_report
    else sol_report
  in
  let sol_report = [ Section ([ Text "Our tests..." ], sol_report) ] in
  mut_report @ middle @ sol_report

(* 1a:
    mut1 - constant 0, which can occur from poor design of succ (such as using identity)
    mut2 - 2 times the expected number (ill-formed succ)
    mut3 - Result greater than expected by 1 (wrong z)
*)
let to_int_mut1 (_ : int church) : int = 0
let to_int_mut2 (n : int church) : int = n (fun x -> x + 2) 0
let to_int_mut3 (n : int church) : int = n (fun x -> x + 1) 1

let q1a () =
  let mut_report =
    test_unit_tests_1 [%ty: int church -> int] "to_int"
      [
        ("Constant 0", 1, to_int_mut1);
        ("Double", 1, to_int_mut2);
        ("+1", 1, to_int_mut3);
      ]
  in
  let sol_report =
    test_function_1_against_solution [%ty: int church -> int] "to_int"
      ~sampler:(fun () -> random_church_nat 10)
      ~gen:7 []
  in
  let report = concat_reports mut_report sol_report in
  Section ([ Text "Question 1a:"; Code "to_int" ], report)

(* 1b: is zero
   mut1: always true
   mut2: is not zero
*)

let is_zero_mut_always_true (n : 'b church) = n (fun x -> true) true
let is_zero_mut_is_not_zero (n : 'b church) = n (fun x -> true) false

let q1b () =
  let mut_report =
    test_unit_tests_1 [%ty: bool church -> bool] "is_zero"
      [
        ("Always true", 1, is_zero_mut_always_true);
        ("That's is_NOT_zero", 1, is_zero_mut_is_not_zero);
      ]
  in
  let sol_report =
    test_function_1_against_solution [%ty: bool church -> bool] "is_zero"
      ~sampler:(fun () -> random_church_nat 15)
      ~gen:4 [ zero ]
  in
  let report = concat_reports mut_report sol_report in
  Section ([ Text "Question 1b:"; Code "is_zero" ], report)

(* 1c: add
    mut1 - ignores n2
    mut2 - ignores n1
    mut3 - n1 + n1 instead of n1 + n2
*)

let add_mut1 (n1 : 'b church) (n2 : 'b church) : 'b church = n1
let add_mut2 (n1 : 'b church) (n2 : 'b church) : 'b church = n2

let add_mut3 (n1 : 'b church) (n2 : 'b church) : 'b church =
 fun s z -> n1 s (n1 s z)

let q1c () =
  let mut_report =
    test_unit_tests_2 [%ty: int church -> int church -> int church] "add"
      ~test:(fun n1 n2 -> c2i n1 = c2i n2)
      [
        ("Ignores second argument", 1, add_mut1);
        ("Ignores first argument", 1, add_mut2);
        ("Uses first argument twice", 1, add_mut3);
      ]
  in
  let sol_report =
    test_function_2_against_solution [%ty: 'b church -> 'b church -> 'b church]
      "add"
      ~sampler:(fun () -> (random_church_nat 15, random_church_nat 15))
      ~test:(test_eq_ok (fun n1 n2 -> c2i n1 = c2i n2))
      ~gen:7 []
  in
  let report = concat_reports mut_report sol_report in
  Section ([ Text "Question 1c:"; Code "add" ], report)

(* 2a: mult
    mut1 - ignores right argument
    mut2 - ignores left argument
    mut3 - addition
    mut4 - n1*n2 + 1
*)

let mult_mut1 (n1 : 'b church) (n2 : 'b church) : 'b church = n1
let mult_mut2 (n1 : 'b church) (n2 : 'b church) : 'b church = n2

let mult_mut3 (n1 : 'b church) (n2 : 'b church) : 'b church =
 fun s z -> n1 s (n2 s z)

let mult_mut4 (n1 : 'b church) (n2 : 'b church) : 'b church =
 fun s z -> n1 (n2 s) (s z)

let q2a () =
  let mut_report =
    test_unit_tests_2 [%ty: int church -> int church -> int church] "mult"
      ~test:(fun n1 n2 -> c2i n1 = c2i n2)
      [
        ("Ignores second argument", 1, mult_mut1);
        ("Ignores first argument", 1, mult_mut2);
        ("That's addition", 1, mult_mut3);
        ("Off by 1", 1, mult_mut4);
      ]
  in
  let sol_report =
    test_function_2_against_solution [%ty: 'b church -> 'b church -> 'b church]
      "mult"
      ~sampler:(fun () -> (random_church_nat 10, random_church_nat 10))
      ~test:(test_eq_ok (fun n1 n2 -> c2i n1 = c2i n2))
      ~gen:6 []
  in
  let report = concat_reports mut_report sol_report in
  Section ([ Text "Question 2a:"; Code "mult" ], report)

(* 2b: int_pow_church
    mut1 - rises to the power of 0
    mut2 - wrong for x = 0
    mut3 - wrong for n = 0
    mut4 - squares n times
    mut5 - pow n + 1
*)

let int_pow_church_mut_pow0 (x : int) (n : 'b church) : int = n (fun a -> 1) 1

let int_pow_church_x_0 (x : int) (n : 'b church) : int =
  if x = 0 then 1 else n (fun a -> x * a) 1

let int_pow_church_n_0 (x : int) (n : 'b church) : int =
  if n = zero then 0 else n (fun a -> x * a) 1

let int_pow_church_square (x : int) (n : 'b church) : int = n (fun a -> a * a) 1
let int_pow_church_plus1 (x : int) (n : 'b church) : int = n (fun a -> a * x) x

let q2b () =
  let mut_report =
    test_unit_tests_2 [%ty: int -> int church -> int] "int_pow_church"
      [
        ("Rises to the power of 0", 1, int_pow_church_mut_pow0);
        ("Wrong for x = 0", 1, int_pow_church_x_0);
        ("Wrong for n = 0", 1, int_pow_church_n_0);
        ("Squares n times", 1, int_pow_church_square);
        ("Raises to the power of n+1", 1, int_pow_church_plus1);
      ]
  in
  let sol_report =
    test_function_2_against_solution [%ty: int -> int church -> int]
      "int_pow_church"
      ~sampler:(fun () -> (Random.int 20, random_church_nat 10))
      ~gen:5
      [ (2, zero); (0, Solution.two) ]
  in
  let report =
    concat_reports mut_report sol_report
  in
  Section ([ Text "Question 2b"; Code "int_pow_church" ], report)

(*---------------------------------------------------------------*)

let () =
  set_result @@ ast_sanity_check code_ast
  @@ fun () ->
  [ q1a (); q1b (); q1c (); q2a (); q2b () ]
