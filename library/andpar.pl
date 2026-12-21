%% library(andpar) -- Ciao's independent AND-parallelism, `A & B'.
%%
%% TIER 2: `use_module(library(andpar))', clauses only, over library(async)'s
%% green threads (tier 1).
%%
%%     :- op(950, xfy, &).
%%     A & B                 the conjunction (A, B), B run in parallel with A
%%
%% THE PARTS, internal (`&' itself is the one export):
%%
%%     andpar_shared(+VarsA, +VarsB)        A and B share an unbound variable
%%     andpar_in(:A, +Task, ?VarsB)         inside a world: A in place, B awaited
%%     andpar_world(:A, ?VarsA, :B, ?VarsB) outside one: a world opened for the pair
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
%% there and given back in order once B's are.
%% When A has no answer B is not awaited, so `fail & throw(x)' fails as
%% (fail, throw(x)) does (3.93.2). Inside a world, A is lazy.
%%
%% THE LIMITS: B's answers are all collected (findall/3), so a B with
%% infinitely many answers never joins; B's bindings cross as copies, so
%% attributes on its variables are not carried; a task's side effects
%% happen in parallel with A's, in whatever order the workers make.
:- module(andpar, [(&)/2, op(950, xfy, &)]).
:- op(950, xfy, &).

:- meta_predicate &(0, 0).

A & B :-
    term_variables(A, VA),
    term_variables(B, VB),
    (   andpar_shared(VA, VB)
    ->  call(A), call(B)
    ;   catch(go(findall(VB, B, _), F), error(cocolog_error(_), _), fail)
    ->  andpar_in(A, F, VB)
    ;   andpar_world(A, VA, B, VB)
    ).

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

%% Outside a world: one opened for the pair.
andpar_world(A, VA, B, VB) :-
    async_run(( go(findall(VB, B, _), F),
                findall(VA, A, LA0),
                (   LA0 == []
                ->  true
                ;   await(F, findall(_, _, _LB0))
                ) ),
              (_, findall(_, _, LA), Joined)),
    LA \== [],
    Joined = (_ -> _ ; await(_, findall(_, _, LB))),
    LB \== [],
    member(VA, LA),
    member(VB, LB).
