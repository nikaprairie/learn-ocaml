exception NotImplemented

type 'a thunk = { force : unit -> 'a }
type 'a stream = { head : 'a; tail : 'a stream thunk }

let rec take n (st : 'a stream thunk) : 'a list =
  if n = 0 then [] else
      let s = st.force () in
      s.head :: take (n - 1) s.tail

let rec zip_with (f : 'a -> 'b -> 'c) (s1 : 'a stream) (s2 : 'b stream) :
    'c stream =
  {
    head = f s1.head s2.head;
    tail = { force = fun () -> zip_with f (s1.tail.force()) (s2.tail.force()) };
  }

let rec map (f : 'a -> 'b) (s : 'a stream) : 'b stream =
  { head = f s.head; tail = { force = fun () -> (map f) (s.tail.force ()) } }

let rec iterate (f : 'a -> 'a) (x : 'a) : 'a stream =
  { head = x; tail = { force = fun () -> iterate f (f x) } }

let rec merge (s1 : 'a stream) (s2 : 'a stream) : 'a stream =
  if s1.head < s2.head then
    { head = s1.head; tail = { force = fun () -> merge (s1.tail.force ()) s2 } }
  else if s1.head > s2.head then
    { head = s2.head; tail = { force = fun () -> merge s1 (s2.tail.force ()) } }
  else
    {
      head = s1.head;
      tail = { force = fun () -> merge (s1.tail.force ()) (s2.tail.force ()) };
    }

let int_stream_not_implemented : int stream =
    { head = 0; tail = { force = fun () -> raise NotImplemented } }
