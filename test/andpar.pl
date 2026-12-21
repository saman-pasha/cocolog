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
    check('B sees A''s binding', G1, '[2,3]'),
    written(( andpar_independent(f(_), g(_)) -> R2 = yes ; R2 = no ), R2, G2),
    check('andpar_independent/2 holds of goals that share nothing', G2, yes),
    written(( andpar_independent(f(X3), g(X3)) -> R3 = yes ; R3 = no ), R3, G3),
    check('...and fails of goals that share a variable', G3, no),
    written(findall(X4-Y4, andpar(member(X4, [1,2]), member(Y4, [a,b])), L4), L4, G4),
    check('andpar/2 is A & B by name', G4, '[1-a,1-b,2-a,2-b]').

failing :-
    section('a failing B cuts the conjunction'),
    written(findall(X, ( member(X, [1,2,3]) & fail ), L1), L1, G1),
    check('no answers', G1, '[]'),
    written(( ( fail & member(_, [a]) ) -> R2 = yes ; R2 = no ), R2, G2),
    check('a failing A fails it', G2, no),
    written(async_run(findall(X3, ( member(X3, [1,2]) & member(_, []) ), _), findall(_, _, L3)),
            L3, G3),
    check('inside a world too', G3, '[]').

world :-
    section('inside a world, B is a green task'),
    written(async_run(findall(X-Y, ( member(X, [1,2]) & member(Y, [a,b]) ), _), findall(_, _, L1)),
            L1, G1),
    check('answers in Prolog order', G1, '[1-a,1-b,2-a,2-b]'),
    written(async_run(findall(N, ( between(1, 3, N) & ( between(1, 3, K), K > 3 ) ), _), findall(_, _, L2)),
            L2, G2),
    check('a failing B, nested search', G2, '[]').

errors :-
    section('an exception in B'),
    written(catch(( true & throw(boom) ), E, true), E, G1),
    check('is rethrown', G1, boom),
    written(fail_then_error(R2), R2, G2),
    check('is not seen past a failing A, as in (A, B)', G2, no),
    written(async_run(fail_then_error(_), fail_then_error(R3)), R3, G3),
    check('nor inside a world', G3, no),
    written(catch(( throw(first) & throw(second) ), E4, true), E4, G4),
    check('A''s error comes before B''s', G4, first).

fail_then_error(R) :-
    catch(( ( fail & throw(boom) ) -> R = yes ; R = no ), E, R = raised(E)).
