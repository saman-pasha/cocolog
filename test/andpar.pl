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
    operator, independent, shared, failing, world, errors,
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
    written(async_run(findall(X3, ( member(X3, [1,2]) & member(_, []) ), L), findall(_, _, L3)),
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
