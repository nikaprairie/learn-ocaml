---
title: "Infinite streams"
---

In this assignment, you'll do some exercises on a lazy, infinite sequence called a _stream._

The model of lazy programming in this assignment uses a record type to define a `thunk`. That is, a
value of type `A thunk` is a record with one field, called `force`, whose type is `unit -> A`.
Therefore, if `t : A thunk`, then `t.force ()` computes the (delayed) value of type `A`.

# Section 1

## Question 1.1 (Warm-up): generating a stream with recursion, `repeat`
Implement `repeat : 'a -> 'a stream` that, given an input `x`, creates a stream `s` that repeats
the input forever.

You can use the function `take : int -> 'a stream -> 'a list`, provided in the prelude, to test
your code, i.e., `take 5 (repeat 2)` should return you `[2; 2; 2; 2; 2]`.

## Question 1.2 (Ordinary): `filter` as a recursive HOF on streams
Implement `filter : ('a -> bool) -> 'a stream -> 'a stream` such that `filter p s` computes a
stream consisting of all those elements of `s` that satisfy `p`.

(Think: what happens if we call `filter (fun x < 0) (repeat 2)`?)

## Question 1.3 (Challenging): `lucas` as a recursive value
Recall the Lucas numbers `L(n)` from a much earlier homework exercise:
* `l(0) = 2`
* `l(1) = 1`
* `l(n) = L(n-1) + L(n-2)`

Let `L(n)` be the _sequence_ of Lucas numbers that begins at index `n`. Therefore,
* `L(0) = 2, 1, 3,  4,  7, ...`
* `L(1) = 1, 3, 4,  7, 11, ...`
* `L(2) = 3, 4, 7, 11, 18, ...

Then notice that `L(2) = L(1) + L(0)`. That is, the sequence of Lucas numbers starting from index 2
can be obtained by adding pointwise the corresponding sequences beginning at indices 1 and 0
respectively. You can see this by looking at `L(0)`, `L(1)`, and `L(2)` column by column.

In this problem, you need to make use of that observation in order to define directly the stream of
Lucas numbers in terms of itself.
You'll need to use the function `zip_with : ('a -> 'b -> 'c) -> 'a stream -> 'b stream -> 'c
stream` that combines two streams into one by applying a given function to corresponding pairs of
elements from the two input streams. (Use `(+)` as the function in this case.)

We have partially implemented the code for you, your job is to fix the heads and implement the
tails of both streams.

## Question 1.4 (Ordinary): use HOFs on streams to implement a HOF on streams
In this question, the goal is to implement the higher-order function
`unfold : ('s -> 'a * 's) -> 's -> 'a stream` that generates a stream from a given function and an
initial state.

The input function of type `'s -> 'a * 's` transforms a _state,_ of
type `'s` -- it takes in a current state and outputs an updated state -- while also producing an
output value, of type `'a`. The output values are collected into a stream as the state transforming
function is iterated forever.

To implement `unfold`, you must use a combination of the following higher-order functions, both of
whose definitions are available in the prelude.
* `map : ('a -> 'b) -> 'a stream -> 'b stream`, which (as usual for functions with that name,)
   transforms all elements of a stream according to a given function.
* `iterate : ('a -> 'a) -> 'a -> 'a stream` -- try `take 10 (iterate (fun x -> x + 1) 0)` in the
   toplevel to get a sense of what this function does.

**Your `unfold` function must not be recursive.**

Here's an example of using `unfold` to generate all the square integers:
`unfold (fun n -> (n*n, n+1)) 0`

The state is updated by incrementing, but the values emitted into the stream are all squared.

Hint: to implement `unfold`, first generate a sequence of (value, state) pairs, and then drop the
seeds.

## Question 1.5:
Now that you have implemented `unfold`, use it to generate a stream of Lucas numbers. You must use `unfold`.

# Section 2
The goal of this section is to tackle a famous problem first raised by Richard Hamming, a well
known mathematician. The goal is to enumerate, in ascending order and with no repetitions, all
positive integers with no prime factors other than 2, 3 or 5. One obvious way to do this is to test
each integer, but it is very inefficient since as the integers get larger, fewer of them fit the
requirement. In this homework, we will implement another way to solve this problem.

## Question 2.1 (warm-up): use HOFs to define a stream transformation
Implement `scale : int stream -> int -> int stream` that multiplies every value of a stream by a
constant. For example, if `ones` is an infinite stream of 1s, `scale ones 2` is an infinite stream
of 2s. You should use the function `map : ('a -> 'b) -> 'a stream -> 'b stream` given in the
prelude. (Or, you can try to use `unfold` to do this!)

## Question 2.2 (challenging): define a stream in terms of transformations of itself
For this problem, you'll need to use the function `merge : int stream -> int stream -> int
stream`, provided in the prelude, that combines two ordered streams and produces an ordered stream
free of duplicates containing the elements from the two streams.

For example, `take 20 (merge pow2 pow3)` where
* `take 10 pow2 : int list = [2; 4; 8; 16; 32; 64; 128; 256; 512; 1024]` -- `pow2` is all powers of 2, except `2^0`;
* `take 10 pow3 : int list = [3; 9; 27; 81; 243; 729; 2187; 6561; 19683; 59049]` -- you get the picture;
should return `[2; 3; 4; 8; 9; 16; 27; 32; 64; 81; 128; 243; 256; 512; 729; 1024; 2048; 2187; 4096; 6561]`.

Now that we have the functions `scale` and `merge`, we have all the tools we need to answer the
main question of this homework. Reminder: we want to enumerate, in ascending order with no
repetitions, all positive integers with no prime factors other than 2, 3 or 5. In other words, we
want to build an infinite stream of integers that fit this requirement.
Let's name this stream `s`. Note that `s` has the following properties:
* `s` contains and begins with 1, i.e., `s.head = 1`
* the elements of `scale s 2`, `scale s 3`, and `scale s 5` are elements of `s`
* these are all the elements of `s`

Using these properties, as well as the `scale` and `merge` functions, generate a stream that satisfies these requirements.
