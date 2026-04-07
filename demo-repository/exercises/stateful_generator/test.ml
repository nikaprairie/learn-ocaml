(* test.ml *)
open Test_lib
open Report
open Ast_iterator
open Parsetree

let sample_unit () = ()

let test_make_nats () =
  test_function_1_against_solution
    [%ty: unit -> int infinite_stream]
    "make_nats"
    ~gen:1 
    [ () ]
    ~test:(fun _return_ty ref_res student_res ->
      match ref_res, student_res with
      | Ok ref_gen, Ok student_gen ->
          (try
            let student_vals = List.init 5 (fun _ -> student_gen ()) in
            let ref_vals = List.init 5 (fun _ -> ref_gen ()) in
            
            if student_vals = ref_vals then
              [ Message ([Text "Correctly generates natural numbers sequentially."], Success 1) ]
            else
              [ Message ([Text "The infinite stream did not produce the correct sequence."], Failure) ]
          with _exn ->
            [ Message ([Text "Your stream crashed with an unexpected exception while generating values."], Failure) ]
          )
            
      | Ok _, Error _exn ->
          [ Message ([Text "Your setup function crashed with an unexpected exception."], Failure) ]
          
      | Error _, Ok _ ->
          [ Message ([Text "Your setup function should have raised an exception, but didn't."], Failure) ]
          
      | Error _, Error _ ->
          [ Message ([Text "Exception matched reference behavior."], Success 1) ]
    )

let test_make_list_gen () =
  test_function_1_against_solution
    [%ty: int list -> int finite_stream]
    "make_list_gen"
    ~gen:5
    [ []; [1; 2; 3]; [42] ]
    ~test:(fun _return_ty ref_res student_res ->
      match ref_res, student_res with
      | Ok ref_gen, Ok student_gen ->
          (* Added try...with to catch crashes during stream execution *)
          (try
            let student_vals = List.init 10 (fun _ -> student_gen ()) in
            let ref_vals = List.init 10 (fun _ -> ref_gen ()) in
            
            if student_vals = ref_vals then
              [ Message ([Text "Correctly generates finite sequence and stops."], Success 1) ]
            else
              [ Message ([Text "The finite stream failed to produce the correct sequence or didn't stop."], Failure) ]
          with _exn ->
            [ Message ([Text "Your stream crashed with an unexpected exception while generating values."], Failure) ]
          )
            
      | Ok _, Error _exn ->
          [ Message ([Text "Your setup function crashed with an unexpected exception."], Failure) ]
          
      | Error _, Ok _ ->
          [ Message ([Text "Your setup function should have raised an exception, but didn't."], Failure) ]
          
      | Error _, Error _ ->
          [ Message ([Text "Exception matched reference behavior."], Success 1) ]
    )

(* 2. Define the AST walker to hunt for List.nth *)
let check_for_list_nth () =
  let used_nth = ref false in
  let iterator = 
    let super = default_iterator in
    { super with
      expr = fun self e ->
        (* Check if the expression is an identifier matching our forbidden functions *)
        (match e.pexp_desc with
         | Pexp_ident {txt = Longident.Ldot (Longident.Lident "List", "nth"); _}
         | Pexp_ident {txt = Longident.Lident "nth"; _}
         | Pexp_ident {txt = Longident.Ldot (Longident.Lident "List", "nth_opt"); _}
         | Pexp_ident {txt = Longident.Lident "nth_opt"; _} -> 
             used_nth := true
         | _ -> ());
        (* Continue walking down the rest of the tree *)
        super.expr self e
    }
  in
  
  (* Execute the walker on the student's code_ast *)
  iterator.structure iterator code_ast;
  
  (* 3. Output the appropriate grade message *)
  if !used_nth then
    [ Message ([Text "Oops! You used `List.nth` or `nth_opt`. The goal of this exercise is to maintain state manually. Please rewrite `make_list_gen` without using indexed list lookups."], Failure) ]
  else
    [ Message ([Text "AST Check: Confirmed no use of List.nth."], Success 1) ]

let () =
  set_result @@
  ast_sanity_check code_ast @@ fun () ->
  [
    Section ([Text "Testing make_nats"], test_make_nats ());
    Section ([Text "Testing make_list_gen"], test_make_list_gen ());
    Section ([Text "Checking constraints (AST)"], check_for_list_nth ());
  ]