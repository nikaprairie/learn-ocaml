open Test_lib
open Report

(*---------------------------------------------------------------*)
(* Analyze a sol_report for the number of test cases, the number passed, and
   (if available) the value of a pass. *)
type test_report_info = {
  num_passed : int;
  num_total : int;
  point_value : int option;
}

let empty_report_info = { num_passed = 0; num_total = 0; point_value = None }

let applied_threshold_msg rate =
  let int_rate = int_of_float (rate *. 100.) in
  "You have passed at least " ^ string_of_int int_rate
  ^ "% of our tests. You get full marks!"

let incomplete_info_msg1 =
  "LearnOCaml says the section is incomplete because of failing test(s)."

let incomplete_info_msg2 =
  "You may complete them if you like, but you have full marks."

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

(* WARNING: THIS IS NOT THE SAME CONCAT REPORTS AS USUAL SINCE THERE ARE NO MUTATIONS
   FOR THIS ASSIGNMENT. IT BASICALLY IGNORES THE MUTATION REPORT ARGUMENT *)
let concat_reports ?(threshold_rate = 0.9) mut_report ?(middle = []) sol_report
    =
  let sol_report = apply_thresholding ~threshold_rate sol_report in
  let sol_report = [ Section ([ Text "Our tests..." ], sol_report) ] in
  middle @ sol_report

(*---------------------------*)
let pp_int_stream_list ppf = function
  | [] -> Format.pp_print_string ppf "[...]"
  | l ->
      Format.fprintf ppf "[%a, ...]"
        (Format.pp_print_list
           ~pp_sep:(fun ppf () -> Format.pp_print_string ppf ", ")
           Format.pp_print_int)
        l

let typed_printer ty ppf v = Introspection.print_value ppf v ty

let test_generic_list eq canon ty va vb =
  let print_with ty = Format.asprintf "%a" (typed_printer ty) in
  let exn_to_string = print_with [%ty: exn] in
  let to_string =
    Format.asprintf "[%a]"
      (Format.pp_print_list
         ~pp_sep:(fun ppf () -> Format.pp_print_string ppf "; ")
         Format.pp_print_int)
  in
  if eq (canon va) (canon vb) then
    let txt_msg, code_msg =
      match va with
      | Ok v -> ("Correct value", to_string v)
      | Error exn -> ("Correct exception", exn_to_string exn)
    in
    Learnocaml_report.[ Message ([ Text txt_msg; Code code_msg ], Success 1) ]
  else
    let txt_msgs =
      match va with
      | Ok v -> Learnocaml_report.[ Text "Wrong value"; Code (to_string v) ]
      | Error (Failure s) when s = "EXCESS" ->
          Learnocaml_report.
            [ Text "Your code exceeded the output buffer size limit." ]
      | Error Stack_overflow ->
          Learnocaml_report.[ Text "Stack overflow. Too many recursions?" ]
      | Error (Timeout limit) ->
          Learnocaml_report.
            [
              Text
                (Format.sprintf
                   "Your code exceeded the time limit of %d seconds." limit);
            ]
      | Error exn ->
          Learnocaml_report.[ Text "Wrong exception"; Code (exn_to_string exn) ]
    in
    Learnocaml_report.[ Message (txt_msgs, Failure) ]

let test_eq_ok_list eq =
  let eq ra rb = match (ra, rb) with Ok a, Ok b -> eq a b | _ -> ra = rb in
  test_generic_list eq (fun x -> x)

let test_generic eq canon ty va vb =
  let print_with ty = Format.asprintf "%a" (typed_printer ty) in
  let exn_to_string = print_with [%ty: exn] in
  let to_string = Format.asprintf "%a" pp_int_stream_list in
  if eq (canon va) (canon vb) then
    let txt_msg, code_msg =
      match va with
      | Ok v -> ("Correct value", to_string v)
      | Error exn -> ("Correct exception", exn_to_string exn)
    in
    Learnocaml_report.[ Message ([ Text txt_msg; Code code_msg ], Success 1) ]
  else
    let txt_msgs =
      match va with
      | Ok v -> Learnocaml_report.[ Text "Wrong value"; Code (to_string v) ]
      | Error (Failure s) when s = "EXCESS" ->
          Learnocaml_report.
            [ Text "Your code exceeded the output buffer size limit." ]
      | Error Stack_overflow ->
          Learnocaml_report.[ Text "Stack overflow. Too many recursions?" ]
      | Error (Timeout limit) ->
          Learnocaml_report.
            [
              Text
                (Format.sprintf
                   "Your code exceeded the time limit of %d seconds." limit);
            ]
      | Error exn ->
          Learnocaml_report.[ Text "Wrong exception"; Code (exn_to_string exn) ]
    in
    Learnocaml_report.[ Message (txt_msgs, Failure) ]

let test_eq_ok eq =
  let eq ra rb = match (ra, rb) with Ok a, Ok b -> eq a b | _ -> ra = rb in
  test_generic eq (fun x -> x)

let result_k v ~success =
  match Test_lib.result v with
  | Ok r -> success r
  | Error (Failure s) when s = "EXCESS" ->
      Learnocaml_report.
        [
          Message
            ( [ Text "Your code exceeded the output buffer size limit." ],
              Failure );
        ]
  | Error Stack_overflow ->
      Learnocaml_report.
        [ Message ([ Text "Stack overflow. Too many recursions?" ], Failure) ]
  | Error (Timeout limit) ->
      Learnocaml_report.
        [
          Message
            ( [
                Text
                  (Format.sprintf
                     "Your code exceeded the time limit of %d seconds." limit);
              ],
              Failure );
        ]
  | Error exn ->
      Learnocaml_report.
        [
          Message
            ( [
                Text "Wrong exception";
                Code (Format.asprintf "%a" (typed_printer [%ty: exn]) exn);
              ],
              Failure );
        ]

let delay a = { force = fun () -> a }

let test_stream_eq ?(take_count = 10) ~list_type ~student ~solution =
  assert (take_count > 0);
  result_k
    (fun () -> take take_count (delay student))
    ~success:(fun student_elements ->
      (* The student's was observed in the allocated time *)
      let expected_elements = take take_count (delay solution) in
      test_eq_ok ( = ) list_type (Ok student_elements) (Ok expected_elements))

let lookup_stream_eq ?take_count ~stream_type ~list_type ~stream_name ~solution
    =
  test_value (lookup_student stream_type stream_name) (fun student ->
      test_stream_eq ?take_count ~list_type ~student ~solution)

let shuffleq d =
  let nd = List.map (fun c -> (Random.bits (), c)) d in
  let sond = List.sort compare nd in
  List.map snd sond

(*---------------------------------------------------------------*)
let natural_numbers : int stream =
  Solution.unfold (fun seed -> (seed, seed + 1)) 0

let susp_map (f : 'a -> 'b) (s : 'a thunk) : 'b thunk =
    { force = fun () -> f (s.force ()) }

let rec str_map (f : 'a -> 'b) (s : 'a stream) : 'b stream =
  { head = f s.head; tail = susp_map (str_map f) s.tail }

let test_stream1 = str_map (fun x -> x * 2) natural_numbers
let test_stream2 = str_map (fun x -> x * x) natural_numbers
let test_stream3 = str_map (fun x -> x * 5) natural_numbers
let test_stream4 = str_map (fun x -> 10 - x) natural_numbers
let test_stream5 = str_map (fun x -> (3 * x) + 1) natural_numbers
let always = ((fun _ -> true), "fun _ -> true")
let is_even = ((fun x -> x mod 2 = 0), "fun x -> x mod 2 = 0")
let is_gt_10 = ((fun x -> x > 10), "fun x -> x > 10")

(*---------------------------------------------------------------*)

let test_repeat () =
  let sample_n () = Random.int 200 in
  let report =
    test_value
      (lookup_student [%ty: 'a -> 'a stream] "repeat")
      (fun student_repeat ->
        [
          sample_n ();
          sample_n ();
          sample_n ();
          sample_n ();
          sample_n ();
          sample_n ();
        ]
        |> shuffleq
        |> List.map (fun n ->
               let report =
                 result_k
                   (fun () -> student_repeat n)
                   (fun student_output ->
                     let solution_output = Solution.repeat n in
                     let sol_output_list = take 10 (delay solution_output) in
                     let stu_output_list = take 10 (delay student_output) in
                     test_eq_ok_list ( = ) [%ty: 'a list] (Ok stu_output_list)
                       (Ok sol_output_list))
               in
               let open Learnocaml_report in
               Message
                 ( [ Text "Computing"; Code (Format.asprintf "repeat %n" n) ],
                   Informative )
               :: report)
        |> List.flatten)
  in
  Section ([ Text "Question 1.1:"; Code "repeat" ], apply_thresholding report)

let test_filter () =
  let report =
    test_value
      (lookup_student [%ty: ('a -> bool) -> 'a stream -> 'a stream] "filter")
      (fun student_filter ->
        [
          (always, test_stream1);
          (is_even, test_stream2);
          (is_gt_10, test_stream3);
          (is_even, test_stream4);
          (is_even, test_stream5);
        ]
        |> shuffleq
        |> List.map (fun ((f, f_str), s) ->
               let report =
                 result_k
                   (fun () -> student_filter f s)
                   (fun student_output ->
                     let solution_output = Solution.filter f s in
                     let sol_output_list = take 10 (delay solution_output) in
                     let stu_output_list = take 10 (delay student_output) in
                     test_eq_ok_list ( = ) [%ty: 'a list] (Ok stu_output_list)
                       (Ok sol_output_list))
               in
               let open Learnocaml_report in
               Message
                 ( [
                     Text "Computing";
                     Code
                       (Format.asprintf "filter %s %a" f_str pp_int_stream_list
                          (take 10 (delay s)));
                   ],
                   Informative )
               :: report)
        |> List.flatten)
  in
  Section ([ Text "Question 1.2:"; Code "filter" ], report)

let test_lucas () =
  let stream_type = [%ty: int stream]
  and list_type = [%ty: int list]
  and stream_name = "lucas1" in
  let take_count = 20 in
  let report =
    lookup_stream_eq ~take_count ~stream_type ~list_type ~stream_name
      ~solution:Solution.lucas1
  in
  let scaled_report = scale 2 report in
  Section ([ Text "Question 1.3:"; Code "lucas1" ], scaled_report)

let test_unfold_fn1 =
  ((fun seed -> (seed, seed + 1)), "fun seed -> (seed, seed + 1)")

let test_unfold_fn2 =
  ((fun seed -> (seed, seed + 2)), "fun seed -> (seed, seed + 2)")

let test_unfold_fn3 =
  ((fun seed -> (seed, seed * seed)), "(fun seed -> (seed, seed * seed))")

let test_unfold_fn4 =
  ((fun (f0, f1) -> (f0, (f1, f0 + f1))), "fun (f0, f1) -> (f0, (f1, f0 + f1))")

let test_unfold () =
  let sample_n () = Random.int 8 in
  let report =
    test_value
      (lookup_student [%ty: ('a -> 'b * 'a) -> 'a -> 'b stream] "unfold")
      (fun student_unfold ->
        [
          (test_unfold_fn1, 0);
          (test_unfold_fn2, 0);
          (test_unfold_fn3, 2);
          (test_unfold_fn3, 2);
        ]
        |> shuffleq
        |> List.map (fun ((f, f_str), seed) ->
               let report =
                 result_k
                   (fun () -> student_unfold f seed)
                   (fun student_output ->
                     let solution_output = Solution.unfold f seed in
                     let sol_output_list = take 10 (delay solution_output) in
                     let stu_output_list = take 10 (delay student_output) in
                     test_eq_ok_list ( = ) [%ty: int list] (Ok stu_output_list)
                       (Ok sol_output_list))
               in
               let open Learnocaml_report in
               Message
                 ( [
                     Text "Computing";
                     Code (Format.asprintf "unfold (%s) %d" f_str seed);
                   ],
                   Informative )
               :: report)
        |> List.flatten)
  in
  let report = concat_reports [] report in
  Section ([ Text "Question 1.4:"; Code "unfold" ], report)

let test_lucas_with_unfold () =
  let stream_type = [%ty: int stream]
  and list_type = [%ty: int list]
  and stream_name = "unfold_lucas" in
  let take_count = 10 + Random.int 10 in
  let report =
    lookup_stream_eq ~take_count ~stream_type ~list_type ~stream_name
      ~solution:Solution.unfold_lucas
  in
  let scaled_report = scale 4 report in
  Section ([ Text "Question 1.5:"; Code "unfold_lucas" ], scaled_report)

let test_scale () =
  let sample_n () = Random.int 8 in
  let report =
    test_value
      (lookup_student [%ty: int stream -> int -> int stream] "scale")
      (fun student_scale ->
        [
          (sample_n (), test_stream1);
          (sample_n (), test_stream2);
          (sample_n (), test_stream3);
          (sample_n (), test_stream4);
          (sample_n (), test_stream5);
        ]
        |> shuffleq
        |> List.map (fun (n, s) ->
               let report =
                 result_k
                   (fun () -> student_scale s n)
                   (fun student_output ->
                     let solution_output = Solution.scale s n in
                     let sol_output_list = take n (delay solution_output) in
                     let stu_output_list = take n (delay student_output) in
                     test_eq_ok_list ( = ) [%ty: int list] (Ok stu_output_list)
                       (Ok sol_output_list))
               in
               let open Learnocaml_report in
               Message
                 ( [
                     Text "Computing";
                     Code
                       (Format.asprintf "scale %d %a" n pp_int_stream_list
                          (take n (delay s)));
                   ],
                   Informative )
               :: report)
        |> List.flatten)
  in
  Section ([ Text "Question 2.1.1:"; Code "scale" ], report)

let test_merge () =
  let n = 5 in
  let report =
    test_value
      (lookup_student [%ty: 'a stream -> 'a stream -> 'a stream] "merge")
      (fun student_merge ->
        [
          (test_stream1, test_stream5);
          (test_stream2, test_stream2);
          (test_stream1, test_stream3);
          (test_stream3, test_stream5);
          (test_stream2, test_stream1);
        ]
        |> shuffleq
        |> List.map (fun (s1, s2) ->
               let report =
                 result_k
                   (fun () -> student_merge s1 s2)
                   (fun student_output ->
                     let solution_output = merge s1 s2 in
                     let sol_output_list = take (n * 2) (delay solution_output) in
                     let stu_output_list = take (n * 2) (delay student_output) in
                     test_eq_ok_list ( = ) [%ty: int list] (Ok stu_output_list)
                       (Ok sol_output_list))
               in
               let open Learnocaml_report in
               Message
                 ( [
                     Text "Computing";
                     Code
                       (Format.asprintf "take %d (merge %a %a) \n %a" (n * 2)
                          pp_int_stream_list
                          (take (n * 2) (delay s1))
                          pp_int_stream_list
                          (take (n * 2) (delay s2))
                          pp_int_stream_list
                          (take (n * 2) (delay (merge s1 s2))));
                   ],
                   Informative )
               :: report)
        |> List.flatten)
  in
  Section ([ Text "Question 2.1.2:"; Code "merge" ], report)

let test_hamming () =
  let stream_type = [%ty: int stream]
  and list_type = [%ty: int list]
  and stream_name = "s" in
  let take_count = 20 in
  let report =
    lookup_stream_eq ~take_count ~stream_type ~list_type ~stream_name
      ~solution:Solution.s
  in
  let scaled_report = scale 5 report in
  Section ([ Text "Question 2.2:"; Code "hamming" ], scaled_report)

(*---------------------------------------------------------------*)

let is_warning item =
  match item with Message (_, Warning) -> true | _ -> false

let style_failure_str =
  "Your code has received at least one style warning (yellow background) "
  ^ "that should be fixed for full marks."

let style_failure_msg = Message ([ Text style_failure_str ], Penalty 1)

let () =
  let tests =
    [
      ("Grading repeat", test_repeat);
      ("Grading filter", test_filter);
      ("Grading lucas", test_lucas);
      ("Grading unfold", test_unfold);
      ("Grading lucas with unfold", test_lucas_with_unfold);
      ("Grading scale", test_scale);
      ("Grading hamming", test_hamming);
    ]
  in
  set_result @@ ast_sanity_check code_ast @@ fun () ->
    tests
    |> List.fold_left
         (fun reports (test_label, test) ->
           set_progress test_label;
           let report = test () in
           report :: reports)
         []
    |> List.rev
