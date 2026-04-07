(* solution.ml *)
let make_nats () : int infinite_stream =
  let count = ref (-1) in
  fun () ->
    incr count;
    !count

let make_list_gen (lst : 'a list) : 'a finite_stream =
  let current = ref lst in
  fun () ->
    match !current with
    | [] -> None
    | x :: xs ->
        current := xs;
        Some x