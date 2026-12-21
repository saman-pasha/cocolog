%% LIBRARY 62 -- library(andpar): Ciao's `A & B', AND-parallelism
%%
%%     ./cocolog run tutorials/library/62-andpar.pl main
%%
%% TIER 2: `use_module(library(andpar))', clauses only, over library(async).
%% It gives the operator `&' (op 950, xfy): `A & B' means (A, B), with B
%% run as a green task while A runs in place -- when A and B share no
%% unbound variable at the moment of the call. When they share one, it is
%% the plain (A, B). Either way the answers are (A, B)'s, in its order.

:- use_module(library(andpar)).

main :-
    %% 1. Independent goals: B is a task, the answers in Prolog's order.
    findall(X-Y, ( member(X, [1,2]) & member(Y, [a,b]) ), L1),
    format("independent: ~w~n", [L1]),
    %% 2. Two computations at once, each binding its own variable.
    ( numlist(1, 1000, Ns), sum_list(Ns, S) ) & ( numlist(1, 10, Ms), max_list(Ms, M) ),
    format("sum ~w, max ~w~n", [S, M]),
    %% 3. A shared variable: the plain conjunction, B sees A's binding.
    findall(Z, ( member(Z, [1,2,3]) & Z > 1 ), L3),
    format("shared: ~w~n", [L3]),
    %% 4. A failing B fails the whole conjunction; A is not retried.
    ( ( member(_, [1,2,3]) & fail ) -> R = yes ; R = no ),
    format("failing B: ~w~n", [R]),
    %% 5. Inside async_run/1,2, A stays lazy in the caller's task.
    async_run(findall(P-Q, ( member(P, [x,y]) & member(Q, [1,2]) ), _L5), findall(_, _, L5r)),
    format("in a world: ~w~n", [L5r]),
    format("~ndone~n").
