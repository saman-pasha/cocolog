%% library(andpar) -- Ciao's `A & B', independent AND-parallelism.
%%
%%     cocolog -s test/andpar.pl        from the checkout root
%%
%% Each check holds `A & B' to what the plain (A, B) answers: the same
%% answers in the same order, inside a world and outside one, with B run
%% as a green task when the goals are independent.

:- use_module('test/prelude.pl').
:- use_module(library(andpar)).

main :-
    operator, independent, shared, strings, failing, world, errors,
    checks_done.

operator :-
    section('the operator'),
    written(( current_op(P, T, &) ), P-T, G1),
    check('& is op(950, xfy)', G1, '950-xfy').

independent :-
    section('independent goals, outside a world'),
    written(findall(X-Y, ( member(X, [1,2]) & member(Y, [a,b,c]) ), L1), L1, G1),
    check('answers in Prolog order', G1, '[1-a,1-b,1-c,2-a,2-b,2-c]'),
    written(( X2 = 3 & Y2 is 4*5 ), X2-Y2, G2),
    check('bindings of both goals come back', G2, '3-20'),
    written(findall(Z, ( true & member(Z, [p,q]) ), L3), L3, G3),
    check('a goal with no variables', G3, '[p,q]').

shared :-
    section('a shared variable falls back to (A, B)'),
    written(findall(X, ( member(X, [1,2,3]) & X > 1 ), L1), L1, G1),
    check('B sees A''s binding', G1, '[2,3]').

%% B's answers come back from its task as text: a string stays a string
%% (4.0.0; through 3.93.3 a list of codes, where the plain (A, B) gave the
%% string)
strings :-
    section('a string B answers is a string'),
    written(( atom_string(b, S0), ( X1 = S0 & Y1 = S0 ),
              ( string(X1), X1 == S0, string(Y1), Y1 == S0 -> R1 = strings ; R1 = X1-Y1 ) ), R1, G1),
    check('A''s and B''s, outside a world', G1, strings),
    written(( findall(Y2, ( member(_, [1,2]) & ( member(X2, [a,b]), atom_string(X2, Y2) ) ), L2),
              ( forall(member(E2, L2), string(E2)), length(L2, 4) -> R2 = strings ; R2 = L2 ) ), R2, G2),
    check('each of B''s answers', G2, strings),
    written(( async_run(findall(Y3, ( member(_, [1]) & ( member(X3, [a,b]), atom_string(X3, Y3) ) ), _), findall(_, _, L3)),
              ( forall(member(E3, L3), string(E3)), length(L3, 2) -> R3 = strings ; R3 = L3 ) ), R3, G3),
    check('and inside a world', G3, strings).

failing :-
    section('a failing B cuts the conjunction'),
    written(findall(X, ( member(X, [1,2,3]) & fail ), L1), L1, G1),
    check('no answers', G1, '[]'),
    written(( ( fail & member(_, [a]) ) -> R2 = yes ; R2 = no ), R2, G2),
    check('a failing A fails it', G2, no),
    written(catch(( ( fail & throw(x) ) -> R4 = yes ; R4 = no ), E4, R4 = thrown(E4)), R4, G4),
    check('a failing A fails it whatever B does, as (fail, throw(x))', G4, no),
    written(async_run(findall(x, ( fail & throw(x) ), _L), findall(_, _, L5)), L5, G5),
    check('and inside a world', G5, '[]'),
    written(async_run(findall(X3, ( member(X3, [1,2]) & member(_, []) ), _), findall(_, _, L3)),
            L3, G3),
    check('inside a world too', G3, '[]').

world :-
    section('inside a world, B is a green task'),
    written(async_run(findall(X-Y, ( member(X, [1,2]) & member(Y, [a,b]) ), L), findall(_, _, L1)),
            L1, G1),
    check('answers in Prolog order', G1, '[1-a,1-b,2-a,2-b]'),
    written(async_run(findall(N, ( between(1, 3, N) & ( between(1, 3, K), K > 3 ) ), L), findall(_, _, L2)),
            L2, G2),
    check('a failing B, nested search', G2, '[]').

errors :-
    section('an exception in B'),
    written(catch(( true & throw(boom) ), E, true), E, G1),
    check('is rethrown', G1, boom).
