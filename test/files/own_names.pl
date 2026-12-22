%  A name the system or a library defines, which the program defines for
%  itself (cocolog 4.0.0), held to swipl 9.0.4. Run by BOTH SWI-Prolog and
%  cocolog, output compared byte for byte.
%
%  The program's definition is the program's alone: its clauses, never the
%  library's beside them, and the library goes on calling its own. How the
%  program imported the name decides whether a load says anything: not at
%  all, nothing; with its whole library, a warning at the first clause; by
%  name, or by a call of it, each clause refused. An assert, a retract and
%  a retractall/1 of an imported one are permission errors, and an ISO
%  predicate is nobody's to define. Through 3.93.3 a program's clauses for
%  a library's name joined the library's -- `findall(X, member(X, [1, 2]),
%  L)' over a member/2 of one's own answered both sets, in one order under
%  `run' and another under `-s' -- and its clause for a loaded object's
%  name, or for an ISO predicate a library writes, was never called.
%
%  Everything is written to user_error, which both systems flush as each
%  message ends: the runner reads the two streams through one pipe.

:- use_module(library(pairs)).   % cocolint: T1 -- swipl runs this file too, and the import is what it tests
:- use_module(library(lists), [sum_list/2, max_list/2]).   % cocolint: T1 -- swipl runs this file too, and the import is what it tests
:- use_module(library(ugraphs), except([edges/2])).   % cocolint: T1 -- swipl runs this file too, and the import is what it tests
:- autoload(library(apply), [foldl/4]).

%% not imported: the program's, and nothing said
append(a, b, c).
append(d, e, f).
member(z, [_]).
member(y, [_]).
last(own, own).
between(1, 2, own).
ignore(x).
atomic_list_concat(a, b).
exclude(a, b, c) :- fail.

%% imported with its library: a warning at the first clause
pairs_keys(p, q).
pairs_keys(r, s).

%% by name: each clause refused
sum_list(a, b).
sum_list(c, d).

%% the library but for this one, and one of the rest
edges(u, v).
vertices(u, v).

%% named by autoload/2's list
foldl(a, b, c, d).

%% another library's, imported below by a goal
ord_subtract(a, b, c).

%% ISO's
atom_concat(a, b, zz).
sub_atom(a, b, c, d, e).

%% a grammar rule's predicate, and one a declaration makes
digits([H|T]) --> digit(H), digits(T).
digits([H]) --> digit(H).
digit(D) --> [D], { code_type(D, digit) }.

:- dynamic nth0/3.
:- discontiguous delete/3.
:- multifile reverse/2.
:- dynamic max_list/2.
:- meta_predicate maplist(1, ?).

%% a library's module names the library's
:- multifile error:has_type/2.
error:has_type(even, X) :- integer(X), 0 is X mod 2.

show(G) :- show(yes, G).

show(T, G) :-
    once(findnsols(5, T, G, L)),
    format(user_error, '~q~n', [L]).

err(G) :-
    (   catch(G, error(E, context(C, _)), true)   % cocolint: C2 -- the case holds the contexts themselves to swipl's
    ->  (   var(E) -> format(user_error, 'done~n', [])
        ;   var(C) -> format(user_error, '~q~n', [E])
        ;   format(user_error, '~q in ~q~n', [E, C])
        )
    ;   format(user_error, 'fails~n', [])
    ).

main :-
    %% its own clauses and no others
    show(X-Y-Z, append(X, Y, Z)),
    show(M, member(M, [k])),
    show(L1-L2, last(L1, L2)),
    show(B, between(1, 2, B)),
    show(ignore(_)),
    show(Al-Ac, atomic_list_concat(Al, Ac)),
    show(exclude(_, _, _)),
    show(K1-K2, pairs_keys(K1, K2)),
    show(E1-E2, edges(E1, E2)),
    show(V1-V2, vertices(V1, V2)),
    show(C, atom_concat(a, b, C)),
    %% the library's where it was refused
    show(S, sum_list([1, 2], S)),
    show(F, foldl([I, A0, A]>>(A is A0 + I), [1, 2], 0, F)),
    show(Mx, max_list([1, 2], Mx)),
    %% a non-terminal
    atom_codes('12', Cs), atom_codes('x', Xs),
    show(Ds, phrase(digits(Ds), Cs)),
    show(phrase(digits(_), Xs)),
    %% declared, and with no clause
    show(nth0(_, [a], _)),
    show(delete([a], a, _)),
    show(reverse([a], _)),
    %% a meta_predicate/1 alone defines nothing
    show(maplist([X1]>>(X1 > 0), [1, 2])),
    %% the libraries call their own: permutation/2 its select/3, subtract/3
    %% its memberchk/2, last/2's and append/3's callers, sumlist's
    show(P, permutation([1, 2], P)),
    show(Pr, pairs_values([a-1], Pr)),
    show(U, ( vertices_edges_to_ugraph([], [a-b], G0), transpose_ugraph(G0, U) )),
    show(W, aggregate_all(count, member(_, [k]), W)),
    show(Bs, nth1(_, [a], Bs)),
    %% by their module, whoever defined them for himself
    show(A1-A2, lists:append(A1, A2, [k])),
    show(M1, lists:member(M1, [j, k])),
    show(U1-U2-U3, user:append(U1, U2, U3)),
    %% has_type/2 is error's
    show(is_of_type(even, 4)),
    show(is_of_type(even, 3)),
    show(is_of_type(integer, 4)),
    err(must_be(even, 3)),
    %% an assert into the library's, imported or not
    err(assertz(sum_list(e, f))),
    err(asserta(sum_list(e, f))),
    err(assertz(pairs_values(e, f))),
    err(retract(sum_list(_, _))),
    err(retractall(sum_list(_, _))),
    show(S2, sum_list([1, 2], S2)),
    %% not imported yet: the program's from here on
    err(retract((select(_, _, _) :- _))),
    show(Sl, select(a, [a], Sl)),
    err(retractall(selectchk(_, _, _))),
    show(selectchk(a, [a], _)),
    err(assertz(subset(o, o))),
    show(S3-S4, subset(S3, S4)),
    show(Sb, union([a], [b], Sb)),
    %% called, and so imported
    err(assertz(union(o, o, o))),
    err(dynamic(union/3)),
    err(retract(union(_, _, _))),
    show(Sc, union([a], [b], Sc)),
    %% an own one abolished is no library's again
    err(abolish(append/3)),
    err(append([a], [b], _)),
    %% as a goal, an import says what it overrides, and what it may not
    use_module(library(ordsets)),
    show(O1-O2-O3, ord_subtract(O1, O2, O3)),
    show(O4, ord_union([a], [b], O4)),
    use_module(library(lists), [member/2]),
    show(M2, member(M2, [k])).
