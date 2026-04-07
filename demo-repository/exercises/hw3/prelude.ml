(* The code here will be added to the top of your code automatically.
   You do NOT need to copy it into your code if you use LearnOCaml.
*)

exception NotImplemented

let domain () =
  failwith "REMINDER: You should not be writing tests for undefined values."

type 'b church = ('b -> 'b) -> 'b -> 'b

let zero : 'b church = fun s z -> z
let one : 'b church = fun s z -> s z

