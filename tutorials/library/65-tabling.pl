%% LIBRARY 65 -- tabling: a predicate that keeps its answers
%%
%%     ./cocolog run tutorials/library/65-tabling.pl main
%%
%% `:- table path/2.' before a predicate's clauses gives each call of it a TABLE of its
%% answers. A call met again while its table is being filled does not run the clauses
%% again: it waits, and takes the answers as they come. Four things follow.
%%
%%   * a LEFT RECURSION ends. The rule can say what is meant, a path is a path and one more
%%     edge, on a graph with circles in it too
%%   * an answer comes ONCE, however many ways there are to it
%%   * the same call is worked out once: a Fibonacci written as it is defined takes as many
%%     steps as its number, not as its value
%%   * with a MODE an answer keeps one value of an argument: `sp(_, _, min)' the shortest,
%%     where the paths themselves have no end
%%
%% WHAT IT ASKS OF THE CLAUSES: their answers and no side effects, as they run once and in
%% an order of the engine's, and an end to the answers themselves -- `n(X) :- n(Y), X is
%% Y+1.' has none. The answers come in no order to count on.
%%
%% THE TABLES STAY until the process ends, or abolish_all_tables/0. They are not told that a
%% fact has changed: a program that changes one abolishes them. Each thread and each green
%% task has its own. In a knowledge base the declaration is kept beside the clauses, and
%% another process's calls are tabled too.
%%
%% Underneath are DELIMITED CONTINUATIONS, a program's to use: reset/3 calls a goal,
%% shift/1 stops it and hands what is left of it to that reset/3, as a goal to call.

:- set_prolog_flag(double_quotes, codes).

%% ---- a graph with a circle -----------------------------------------------------------
:- table path/2.
path(X, Y) :- path(X, Z), edge(Z, Y).
path(X, Y) :- edge(X, Y).

:- dynamic edge/2.
edge(rome, pisa).
edge(pisa, genoa).
edge(genoa, rome).
edge(genoa, turin).

%% ---- the shortest way, and one that shows it -----------------------------------------
:- table way(_, _, min), route(_, _, lattice(shorter/3)).
way(X, Y, 1) :- edge(X, Y).
way(X, Y, N) :- way(X, Z, M), edge(Z, Y), N is M+1.

route(X, Y, [X, Y]) :- edge(X, Y).
route(X, Y, R) :- route(X, Z, R0), edge(Z, Y), append(R0, [Y], R).

%% of two routes, the one to keep
shorter(A, B, S) :- length(A, La), length(B, Lb), ( La =< Lb -> S = A ; S = B ).

%% ---- a definition as it is written ---------------------------------------------------
:- table fib/2.
fib(0, 0).
fib(1, 1).
fib(N, F) :- N > 1, N1 is N-1, N2 is N-2, fib(N1, F1), fib(N2, F2), F is F1+F2.

%% ---- a grammar as it is written: `1-2-3' is (1-2)-3 -------------------------------------
:- table expr//1.
expr(X) --> expr(A), "-", digit(B), { X is A-B }.
expr(X) --> digit(X).
digit(D) --> [C], { C >= 0'0, C =< 0'9, D is C-0'0 }.

%% ---- negation of a tabled goal, its table filled first ---------------------------------
%% A position is won where some move leads to one that is not
:- table won/1.
won(X) :- move(X, Y), tnot(won(Y)).
move(1, 2). move(1, 3). move(2, 3). move(3, 4). move(4, 5).

%% ---- continuations: an iterator over anything that can walk --------------------------------
walk(leaf).
walk(node(L, X, R)) :- walk(L), shift(yield(X)), walk(R).

%% the first N things a walk yields. The walk is not finished: nobody calls the rest of it
first(0, _, []) :- !.
first(N, Walk, L) :-
    reset(Walk, Ball, Rest),
    (   Rest == 0 -> L = []
    ;   Ball = yield(X), L = [X|T], N1 is N-1, first(N1, Rest, T)
    ).

sorted(G, X, L) :- findall(X, G, L0), sort(L0, L).

main :-
    format("-- a left recursion that ends~n"),
    sorted(path(rome, X1), X1, L1),
    must('from rome', L1, [genoa, pisa, rome, turin]),
    findall(Y2, path(genoa, Y2), L2), length(L2, N2),
    must('each answer once', N2, 4),
    ( path(turin, _) -> A3 = somewhere ; A3 = nowhere ),
    must('from turin', A3, nowhere),

    format("-- one value of an argument~n"),
    way(rome, turin, N4),
    must('the shortest way', N4, 3),
    route(rome, turin, R5),
    must('  and which it is', R5, [rome, pisa, genoa, turin]),

    format("-- worked out once~n"),
    fib(80, F6),
    must('fib(80)', F6, 23416728348467685),

    format("-- a grammar that is left recursive~n"),
    phrase(expr(V7), "9-3-2"),
    must('9-3-2', V7, 4),

    format("-- tnot/1~n"),
    sorted(won(P8), P8, L8),
    must('won positions', L8, [1, 2, 4]),

    format("-- the tables stay till they are abolished~n"),
    assertz(edge(turin, milan)),
    sorted(path(rome, X9), X9, L9),
    must('from rome, by the table there is', L9, [genoa, pisa, rome, turin]),
    abolish_all_tables,
    sorted(path(rome, X10), X10, L10),
    must('  after abolish_all_tables', L10, [genoa, milan, pisa, rome, turin]),

    format("-- as a goal, and what the predicate says of itself~n"),
    table(move/2),
    ( predicate_property(move(_, _), tabled(H11)) -> true ; H11 = none ),
    must('move/2 is tabled', H11, variant),
    untable(move/2),
    ( predicate_property(move(_, _), tabled) -> A12 = yes ; A12 = no ),
    must('  and no more', A12, no),

    format("-- reset/3 and shift/1~n"),
    T = node(node(leaf, 1, leaf), 2, node(leaf, 3, node(leaf, 4, leaf))),
    first(3, walk(T), L13),
    must('the first three of a tree', L13, [1, 2, 3]),
    format("done~n").

%% ----
%% `must/3' is in every lesson, whole, so that a file can be copied
%% anywhere and still run: a tutorial that needs a library beside it is a
%% tutorial that stops working the moment it is moved.
%% `must/3' IS WHY THESE FILES ARE TESTS. Every claim a lesson makes is a
%% goal that has to hold: get it wrong and `main' FAILS, loudly, naming
%% both answers.
must(Label, Got, Want) :-
    (   Got == Want
    ->  format("   ~w = ~q~n", [Label, Got])
    ;   format("   ~w = ~q  BUT THIS LESSON SAYS ~q~n", [Label, Got, Want]),
        fail
    ).
