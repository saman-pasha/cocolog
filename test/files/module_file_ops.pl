%  WHOSE AN OPERATOR IS THAT A MODULE'S FILE DECLARES (5.3.1), by swipl and by cocolog: one that stands is the module's
%  alone though it is declared twice, taken away and declared again, or declared inside a goal of the
%  file's; a plain file the module's loads is read into it, both ways; what a directive of its writes
%  is written with user's operators, and what it reads is read with its own. Through 5.3.0 each of
%  these changed the operator for every file read after.
:- use_module(g1_m).
p(X), X = 1 => true.
:- use_module(g2_m).
:- use_module(c2_m).
:- use_module(c3_m).
:- use_module(d1_m).

ops(Os) :- forall(member(O, Os), ( findall(P-T, current_op(P, T, O), L), print(O-L), nl )).

main :-
    ops([(=>), is, mod, rdiv, dynamic, discontiguous, initialization]),
    g(X1), print(X1), nl, g2(X2), write_canonical(X2), nl, mt(X3), write_canonical(X3), nl,
    mt3(X4), write_canonical(X4), nl, mtd(X5), writeq(X5), nl, write_canonical(X5), nl,
    ( p(1) -> print(yes) ; print(no) ), nl.
