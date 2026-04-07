let two : 'b church = fun s z -> s (s z)
let three : 'b church = fun s z -> s (s (s z))
let four : 'b church = fun s z -> s (s (s (s z)))
let five : 'b church = fun s z -> s (s (s (s (s z))))
let six : 'b church = fun s z -> s (s (s (s (s (s z)))))
let seven : 'b church = fun s z -> s (s (s (s (s (s (s z))))))
let eight : 'b church = fun s z -> s (s (s (s (s (s (s (s z)))))))
let nine : 'b church = fun s z -> s (s (s (s (s (s (s (s (s z))))))))
let ten : 'b church = fun s z -> s (s (s (s (s (s (s (s (s (s z)))))))))

let rec i2c (n : int) : 'b church =
  match n with 0 -> fun s z -> z | _ -> fun s z -> s (i2c (n - 1) s z)

(* Question 1a: Church numeral to integer *)
let to_int_tests = [ (zero, 0); (one, 1); (two, 2); (five, 5); (six, 6) ]
let to_int (n : int church) : int = n (fun x -> x + 1) 0

(* Question 1b: Determine if a church numeral is zero *)
let is_zero_tests = [ (zero, true); (one, false); (two, false) ]
let is_zero (n : 'b church) : bool = n (fun x -> false) true

(* Question 1c: Add two church numerals *)
let add_tests : ((int church * int church) * int church) list =
  [
    ((zero, zero), zero);
    ((one, zero), one);
    ((zero, one), one);
    ((i2c 4, zero), i2c 4);
    ((zero, four), four);
    ((four, two), six);
    ((three, five), eight);
  ]

let add (n1 : 'b church) (n2 : 'b church) : 'b church = fun s z -> n1 s (n2 s z)

(* Question 2a: Multiply two church numerals *)
let mult_tests =
  [
    ((zero, zero), zero);
    ((five, zero), zero);
    ((zero, five), zero);
    ((three, one), three);
    ((one, three), three);
    ((four, two), eight);
  ]

let mult (n1 : 'b church) (n2 : 'b church) : 'b church = fun s -> n1 (n2 s)

(* Question 2b: Write a function taking an int and a church and returning the int to the power of the church *)
let int_pow_church_tests =
  [ ((0, two), 0); ((2, one), 2); ((2, two), 4); ((2, three), 8) ]

let int_pow_church (x : int) (n : 'b church) : int = n (( * ) x) 1
