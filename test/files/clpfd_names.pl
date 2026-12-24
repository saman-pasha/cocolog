%  A program whose own predicates have the names of library(clpfd)'s helpers (cocolog 5.2.0):
%  each its own. The library calls some of its helpers by name in a goal, some as a closure of
%  maplist/2 inside another, some through a predicate that calls what it is given, some through
%  a grammar's state, some as a list of goals. Run by both systems, output compared byte for
%  byte.
:- use_module(library(clpfd)).

selection(X) :- throw(mine(selection(X))).
choice(X) :- throw(mine(choice(X))).
optimisation(X) :- throw(mine(optimisation(X))).
clear_parent(X) :- throw(mine(clear_parent(X))).
fd_variable(X) :- throw(mine(fd_variable(X))).
sink(X) :- throw(mine(sink(X))).
g0_successors(X, Y) :- throw(mine(g0_successors(X, Y))).
gcc_successors(X, Y) :- throw(mine(gcc_successors(X, Y))).
neq_num(X, Y) :- throw(mine(neq_num(X, Y))).
trigger_once(X) :- throw(mine(trigger_once(X))).
make_propagator(X, Y) :- throw(mine(make_propagator(X, Y))).
fd_put(X, Y, Z) :- throw(mine(fd_put(X, Y, Z))).
distinct(X) :- throw(mine(distinct(X))).
label(X, Y, Z, U, V, W) :- throw(mine(label(X, Y, Z, U, V, W))).
state(X, Y, Z) :- throw(mine(state(X, Y, Z))).
insert(X, Y) :- Y = inserted(X).
domain(X, Y) :- Y = [X].

t(G, T) :- catch(( findall(T, G, L), numbervars(L, 0, _), print(L) ), E, print(E)), nl.
main :-
    t(( [X1, Y1, Z1] ins 1..3, all_distinct([X1, Y1, Z1]), X1 #< Y1, label([X1, Y1, Z1]) ), X1-Y1-Z1),
    t(( length(L2, 4), circuit(L2), labeling([ff, down], L2) ), L2),
    t(( global_cardinality([X3, Y3, Z3], [1-2, 5-1]), labeling([leftmost, enum, max(X3)], [X3, Y3, Z3]) ), X3-Y3-Z3),
    t(( X4 #> 3 #<==> B4, X4 in 2..5, label([X4]) ), X4-B4),
    t(( tuples_in([[X5, Y5]], [[1, 2], [1, 3], [2, 4]]), Y5 #\= 3, label([X5, Y5]) ), X5-Y5),
    t(( member(G, [selection(1), sink(2), neq_num(3, 4), insert(5, _), domain(6, _)]), catch(G, mine(M), true) ), G-M),
    t(maplist(selection, [1]), _), t(( length(L6, 3), maplist(domain, [a, b, c], L6) ), L6).
