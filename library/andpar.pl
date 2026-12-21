%% library(andpar) -- Ciao's independent AND-parallelism, `A & B'.
%%
%% TIER 2: `use_module(library(andpar))', clauses only, over library(async)'s
%% green threads (tier 1).
%%
%%     :- op(950, xfy, &).
%%     A & B                 the conjunction (A, B), B run in parallel with A
%%
%%   andpar(:A, :B)
%%       A & B by name, for a file that does not take the operator.
%%
%%   andpar_independent(?A, ?B)
%%       A and B share no unbound variable now: the test A & B makes.
%%
%% THE CHECK IS AT RUN TIME. When the call is made, A and B are tested for
%% a shared unbound variable (strict independence):
%%
%%   * they share one: `A & B' is the plain conjunction (A, B) -- running
%%     them apart would let each bind the variable its own way;
%%   * they share none: B is spawned as a green task (go/2) that collects
%%     all of B's answers, and A runs IN PLACE in the caller. At A's first
%%     answer the task is awaited once; each answer of A is then joined
%%     with each answer of B.
%%
%% THE ANSWERS COME IN PROLOG'S ORDER: A1-B1, A1-B2, ..., A2-B1, ... on
%% backtracking, exactly what (A, B) gives. A FAILING B CUTS THE WHOLE
%% CONJUNCTION: when B has no answer, A's remaining alternatives are cut
%% and `A & B' fails. An exception in B is rethrown at the await.
%%
%% OUTSIDE async_run/1,2 there is no world to spawn into, so `A & B' opens
%% one: B is its green task and A its main task, A's answers collected
%% there and given back in order once B's are. Inside a world, A is lazy.
%%
%% THE LIMITS: B's answers are all collected (findall/3), so a B with
%% infinitely many answers never joins; B's bindings cross as copies, so
%% attributes on its variables are not carried; a task's side effects
%% happen in parallel with A's, in whatever order the workers make.
:- module(andpar, [(&)/2, andpar/2, andpar_independent/2, op(950, xfy, &)]).
:- op(950, xfy, &).

:- meta_predicate &(0, 0), andpar(0, 0).

A & B :-
    term_variables(A, VA),
    term_variables(B, VB),
    (   andpar_shared(VA, VB)
    ->  call(A), call(B)
    ;   catch(go(findall(VB, B, _), F), error(cocolog_error(_), _), fail)
    ->  andpar_in(A, F, VB)
    ;   andpar_world(A, VA, B, VB)
    ).

andpar(A, B) :-
    A & B.

andpar_independent(A, B) :-
    term_variables(A, VA),
    term_variables(B, VB),
    \+ andpar_shared(VA, VB).

andpar_shared(VA, VB) :-
    member(X, VA), member(Y, VB), X == Y, !.

%% Inside a world: A in place, the task awaited once, at A's first answer.
andpar_in(A, F, VB) :-
    S = s(none),
    call(A),
    (   arg(1, S, none)
    ->  await(F, findall(_, _, LB)),
        nb_setarg(1, S, got(LB))
    ;   true
    ),
    arg(1, S, got(L)),
    (   L == []
    ->  !, fail
    ;   member(VB, L)
    ).

%% Outside a world: one opened for the pair. B's task is awaited only
%% where A has an answer, as (A, B) runs B only then: a failing A fails
%% the pair whatever B does, its error too (3.93.1; through 3.93.0 an
%% error of B's was raised past a failing A).
andpar_world(A, VA, B, VB) :-
    async_run(andpar_main(A, VA, B, VB, _, _), andpar_main(_, _, _, _, LA, LB)),
    LB \== [],
    member(VA, LA),
    member(VB, LB).

andpar_main(A, VA, B, VB, LA, LB) :-
    go(findall(VB, B, _), F),
    findall(VA, A, LA),
    (   LA == []
    ->  LB = []
    ;   await(F, findall(_, _, LB))
    ).
