(* prelude.ml *)
(* An infinite stream returns a value every time it is called. *)
type 'a infinite_stream = unit -> 'a

(* A finite stream returns Some value, or None when it is exhausted. *)
type 'a finite_stream = unit -> 'a option