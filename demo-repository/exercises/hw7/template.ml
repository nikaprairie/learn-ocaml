(* SECTION 1 *)

(*  Question 1.1 *)
let repeat (x : 'a) : 'a stream = raise NotImplemented

(* Question 1.2 *)
let rec filter (f : 'a -> bool) (s : 'a stream) : 'a stream =
  raise NotImplemented

(* Question 1.3 *)
let rec lucas1 =
  {
    (* You should fix these *)
    head = 0;
    tail = { force = fun () -> raise NotImplemented };
  }

and lucas2 =
  {
    (* You should fix these *)
    head = 0;
    tail = { force = fun () -> raise NotImplemented };
  }

(* Question 1.4 *)
let unfold (f : 'a -> 'b * 'a) (seed : 'a) : 'b stream =
  raise NotImplemented

(* Question 1.5 *)
let unfold_lucas : int stream = int_stream_not_implemented

(* SECTION 2 *)

(* Question 2.1 *)
let rec scale (s1 : int stream) (n : int) : int stream = raise NotImplemented

(* Question 2.2 *)
let rec s = int_stream_not_implemented
