%% LIBRARY 66 -- attributed variables: a goal that waits for a variable
%%
%%     ./cocolog run tutorials/library/66-attributed-variables.pl main
%%
%% A test needs its values. `X \== a' asked while X is unbound says yes, and says nothing
%% later, when X becomes `a'. So a program generates first and tests after, however soon the
%% test could have refused. Three predicates put the test FIRST, and it runs by itself when
%% there is something to ask:
%%
%%   freeze(X, G)       G when X is bound
%%   dif(X, Y)          X and Y are never the same term, now or later
%%   when(Cond, G)      G when Cond holds: nonvar(X), ground(T), ?=(X, Y), or a `,' or `;' of them
%%
%% Nothing is loaded for them: the first call does it. They run before the goal that comes
%% after the binding, and one that fails makes the binding fail, so the search turns back there.
%%
%% UNDERNEATH is a variable that carries values under names, `put_attr(X, Name, Value)', and one
%% hook: when such a variable is bound, `Name:attr_unify_hook(Value, Bound)' is asked whether it
%% may be. That is enough to write a small constraint solver, below in ten lines, and to run a
%% large one: library(clpfd), the next lesson.
%%
%% WHAT WAITS IS NOT AN ANSWER. A query that ends with goals still waiting says them:
%% copy_term/3 hands them over, frozen/2 asks for them, and the toplevel prints them.
%%
%% The attributes are the search's. findall/3, a global and a thrown ball carry them; a
%% channel, a thread's goal and a clause in the knowledge base are text, and do not.

:- set_prolog_flag(double_quotes, codes).

%% ---- generate and test, the test first --------------------------------------------------
%% three houses, their colours and their pets, all different: the red one is at neither end, and
%% the dog not in the last
houses(Hs) :-
    Hs = [house(C1, P1), house(C2, P2), house(C3, P3)],
    all_dif([C1, C2, C3]), all_dif([P1, P2, P3]),
    dif(C1, red), dif(C3, red), dif(P3, dog),
    member(house(red, cat), Hs), member(house(blue, dog), Hs), member(house(green, fox), Hs).

all_dif([]).
all_dif([X|Xs]) :- maplist(dif(X), Xs), all_dif(Xs).

%% ---- how much a test asked early saves ------------------------------------------------------
%% queens, the test after the board is full, and frozen on each pair of queens
late(N, Qs) :- numlist(1, N, Ns), length(Qs, N), maplist(among(Ns), Qs), safe(Qs, now).
early(N, Qs) :- numlist(1, N, Ns), length(Qs, N), safe(Qs, wait), maplist(among(Ns), Qs).

among(Ns, Q) :- member(Q, Ns).

safe([], _).
safe([Q|Qs], How) :- apart(Qs, Q, 1, How), safe(Qs, How).
apart([], _, _, _).
apart([R|Rs], Q, D, How) :-
    (   How == wait -> freeze(Q, freeze(R, free(Q, R, D))) ; free(Q, R, D) ),
    D1 is D+1, apart(Rs, Q, D1, How).
free(Q, R, D) :- Q =\= R, abs(Q-R) =\= D.

%% ---- a stream made as it is read ----------------------------------------------------------
nats(N, L) :- freeze(L, ( L = [N|T], N1 is N+1, nats(N1, T) )).
take(0, _, []) :- !.
take(N, [X|Xs], [X|Ys]) :- N1 is N-1, take(N1, Xs, Ys).

%% ---- an addition that runs whichever way it is asked --------------------------------------
plus3(X, Y, Z) :-
    when(ground(X-Y), Z is X+Y), when(ground(X-Z), Y is Z-X), when(ground(Y-Z), X is Z-Y).

%% ---- a solver: a variable that knows its domain -----------------------------------------------
%% bound to a value, the value is in the domain; to another with a domain, both are what
%% they share, and a domain of one value is that value
domain:attr_unify_hook(D1, Y) :-
    (   get_attr(Y, domain, D2)
    ->  ord_intersection(D1, D2, D), D \== [], ( D = [V] -> Y = V ; put_attr(Y, domain, D) )
    ;   var(Y) -> put_attr(Y, domain, D1)
    ;   ord_memberchk(Y, D1)
    ).
%% what copy_term/3 and the toplevel say of it
domain:attribute_goals(X) --> { get_attr(X, domain, D) }, [in(X, D)].

in(X, List) :- list_to_ord_set(List, D), put_attr(Y, domain, D), X = Y.

%% whether a goal holds, and nothing of it kept
holds(G, YN) :- ( \+ \+ call(G) -> YN = yes ; YN = no ).

main :-
    format("-- a test that is asked too early, and one that waits~n"),
    holds(( X1 \== a, X1 = a ), A1), must('X \\== a, and then X = a', A1, yes),
    holds(( dif(X2, a), X2 = a ), A2), must('dif(X, a), and then X = a', A2, no),
    dif(f(X3, Y3), f(1, 2)), X3 = 1,
    holds(( Y3 = 3 ), A3), must('of two terms, one part may be the same', A3, yes),
    holds(( Y3 = 2 ), B3), must('  and not both', B3, no),
    findall(H, houses(H), Hs),
    must('three houses', Hs, [[house(blue, dog), house(red, cat), house(green, fox)]]),

    format("-- what it saves~n"),
    call_metered(once(late(6, Q4)), 100000000, I4, _), call_metered(once(early(6, Q5)), 100000000, I5, _),
    must('six queens, tested last', Q4, [2, 4, 6, 1, 3, 5]),
    must('  tested as they come', Q5, [2, 4, 6, 1, 3, 5]),
    holds(( I5*10 < I4 ), A5), must('  for less than a tenth of the steps', A5, yes),

    format("-- run by what comes~n"),
    nats(1, N6), take(5, N6, L6), must('five of a list that has no end', L6, [1, 2, 3, 4, 5]),
    plus3(A7, 4, 9), plus3(3, B7, 9), plus3(3, 4, C7), must('a sum asked three ways', [A7, B7, C7], [5, 6, 7]),

    format("-- a solver of domains~n"),
    in(X8, [a, b, c]), in(X8, [b, c, d]), get_attr(X8, domain, D8), must('two domains, and what they share', D8, [b, c]),
    holds(( X8 = a ), A8), must('  a value outside it', A8, no),
    in(Y8, [c, e]), X8 = Y8, must('  one variable with another: one value is left', X8, c),

    format("-- what still waits~n"),
    freeze(X9, nl), dif(X9, b), copy_term(X9, Y9, G9), Y9 = 'X', must('copy_term/3 says it as goals', G9, [freeze('X', user:nl), dif('X', b)]),
    freeze(X10, nl), frozen(X10, F10), F10 = freeze(X10, W10), must('frozen/2 asks for the frozen', W10, user:nl),
    in(X11, [p, q]), copy_term(X11, Y11, G11), Y11 = 'X', must('a solver has its own way to say it', G11, [in('X', [p, q])]),
    dif(X12, r), findall(X12, true, [Y12]), holds(( Y12 = r ), A12), must('findall/3 carries them', A12, no),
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
