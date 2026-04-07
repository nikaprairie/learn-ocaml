(*  Question 1.1 *)
let rec repeat (x : 'a) : 'a stream =
  { head = x; tail = { force = fun () -> repeat x } }

(* Question 1.2 *)
let rec filter (f : 'a -> bool) (s : 'a stream) : 'a stream =
  if f s.head then
    { head = s.head; tail = { force = fun () -> filter f (s.tail.force ()) } }
  else filter f (s.tail.force ())

(* Question 1.3 *)
let rec lucas1 = { head = 2; tail = { force = fun () -> lucas2 } }
and lucas2 = { head = 1; tail = { force = fun () -> zip_with ( + ) lucas1 lucas2 } }

(* Question 1.4 *)
let unfold (f : 'a -> 'b * 'a) (seed : 'a) : 'b stream =
  map fst @@ iterate (fun (_, s) -> f s) (f seed)

(* Question 1.5 *)
let unfold_lucas : int stream =
  unfold (fun (f0, f1) -> (f0, (f1, f0 + f1))) (2, 1)

(* SECTION 2 *)

(* Question 2.1 *)
let rec scale (s1 : int stream) (n : int) : int stream =
  { head = s1.head * n; tail = { force = fun () -> scale (s1.tail.force ()) n } }

(* Question 2.2 *)
let rec s =
  {
    head = 1;
    tail = { force = fun () -> merge (scale s 2) (merge (scale s 3) (scale s 5)) };
  }
