%  Fifty names of the libraries' defined by one program for itself, and the
%  libraries' own predicates called beside them (cocolog 4.0.0), held to
%  swipl 9.0.4. Run by BOTH SWI-Prolog and cocolog, output compared byte
%  for byte; and test/reconsult.pl runs main again from a knowledge base, in
%  a process that consulted nothing, embedded and over HTTP.
%
%  Each name below has one clause of the program's, and each goal of the
%  battery is a library predicate whose clauses call some of them: they go
%  on calling the library's, as swipl's modules keep them apart. What the
%  program calls by such a name is its own clause, and nothing beside it.
%  The libraries are loaded first and nothing of them imported: swipl's
%  `apply:maplist(...)' of a module not loaded yet is user's maplist/3.

:- use_module(library(lists), []).      % cocolint: T1 -- swipl runs this file too, which has to load the module
:- use_module(library(apply), []).      % cocolint: T1 -- swipl runs this file too, which has to load the module
:- use_module(library(pairs), []).      % cocolint: T1 -- swipl runs this file too, which has to load the module
:- use_module(library(assoc), []).      % cocolint: T1 -- swipl runs this file too, which has to load the module
:- use_module(library(ordsets), []).    % cocolint: T1 -- swipl runs this file too, which has to load the module
:- use_module(library(ugraphs), []).    % cocolint: T1 -- swipl runs this file too, which has to load the module
:- use_module(library(aggregate), []).  % cocolint: T1 -- swipl runs this file too, which has to load the module

append(own, own, own).
append(own, own).
member(own, own).
memberchk(own, own).
select(own, own, own).
selectchk(own, own, own).
subtract(own, own, own).
intersection(own, own, own).
union(own, own, own).
delete(own, own, own).
last(own, own).
last_(own, own, own).
msort(own, own).
reverse(own, own).
nth0(own, own, own).
nth1(own, own, own).
numlist(own, own, own).
sum_list(own, own).
max_list(own, own).
is_set(own).
flatten(own, own).
exclude(own, own, own).
include(own, own, own).
partition(own, own, own, own).
maplist(own, own).
maplist(own, own, own).
maplist(own, own, own, own).
foldl(own, own, own, own).
foldl_(own, own, own, own).
pairs_keys(own, own).
pairs_values(own, own).
pairs_keys_values(own, own, own).
transpose_pairs(own, own).
empty_assoc(own).
put_assoc(own, own, own, own).
get_assoc(own, own, own).
list_to_assoc(own, own).
ord_union(own, own, own).
ord_union(own, own).
ord_subtract(own, own, own).
ord_memberchk(own, own).
ord_del_element(own, own, own).
vertices(own, own).
edges(own, own).
add_edges(own, own, own).
reachable(own, own, own).
aggregate_all(own, own, own).
ignore(own).
forall(own, own).
split_string(own, own, own, own).
string_code(own, own, own).
apply(own, own).
print_message_lines(own, own, own).

%  the library's predicate, by its module where the program has the name
lib(permutation([1, 2, 3], X), X).
lib(list_to_set([a, b, a], X), X).
lib(max_member(X, [1, 3, 2]), X).
lib(sumlist([1, 2], X), X).
lib(subset([a], [a, b]), yes).
lib(proper_length([a, b], X), X).
lib(clumped([a-1, a-2, b-3], X), X).
lib(predsort([O, A, B]>>compare(O, A, B), [c, a, b], X), X).
lib(select(b, [a, b, c], z, X), X).
lib(aggregate_all(count, fail, X, _), X).
lib(aggregate(count, Y^between(1, 3, Y), X), X).
lib(aggregate(max(Y), Y^between(1, 3, Y), X), X).
lib(foreach(between(1, 2, Y), Y > 0), yes).
lib(map_list_to_pairs(atom_length, [aa, b], X), X).
lib(assoc_to_list(t(k, v, <, t, t), X), X).
lib(assoc_to_keys(t(k, v, <, t, t), X), X).
lib(assoc_to_values(t(k, v, <, t, t), X), X).
lib(ord_intersection([a, b], [b, c], X), X).
lib(ord_add_element([a, c], b, X), X).
lib(ord_symdiff([a, b], [b, c], X), X).
lib(vertices_edges_to_ugraph([a, b, c], [a-b, b-c], X), X).
lib((vertices_edges_to_ugraph([a, b, c], [a-b, b-c], G), top_sort(G, X)), X).
lib((vertices_edges_to_ugraph([a, b], [a-b], G), transpose_ugraph(G, X)), X).
lib((vertices_edges_to_ugraph([a, b], [a-b], G), transitive_closure(G, X)), X).
lib((vertices_edges_to_ugraph([a, b], [a-b], G), del_edges(G, [a-b], X)), X).
lib(lists:append([a], [b], X), X).
lib(lists:append([[a], [b]], X), X).
lib(lists:select(a, [a, b], X), X).
lib(lists:subtract([1, 2, 3], [2], X), X).
lib(lists:last([1, 2], X), X).
lib(lists:reverse([1, 2], X), X).
lib(lists:nth1(X, [a, b], b), X).
lib(lists:flatten([1, [2, [3]]], X), X).
lib(apply:foldl([Y, A, B]>>(B is A+Y), [1, 2, 3], 0, X), X).
lib(apply:partition([Y]>>(Y > 1), [1, 2, 3], X, Z), X-Z).
lib(apply:maplist(succ, [1, 2], X), X).
lib(pairs:transpose_pairs([a-1, b-2], X), X).
lib(ordsets:ord_union([[a], [b], [a, c]], X), X).
lib(ordsets:ord_subtract([a, b], [b, c], X), X).
lib((assoc:list_to_assoc([a-1, b-2], A), assoc:put_assoc(c, A, 3, B), assoc_to_list(B, X)), X).
lib((vertices_edges_to_ugraph([a, b], [a-b], G), ugraphs:reachable(a, G, X)), X).
lib(system:msort([b, a], X), X).
lib(system:split_string("a,b", ",", "", [X, _]), X).

%  the program's, whose arguments are never a list
own(append(A, B, C), [A, B, C]).
own(member(A, B), [A, B]).
own(select(A, B, C), [A, B, C]).
own(last(A, B), [A, B]).
own(msort(A, B), [A, B]).
own(nth0(A, B, C), [A, B, C]).
own(maplist(A, B, C), [A, B, C]).
own(foldl(A, B, C, D), [A, B, C, D]).
own(ord_union(A, B), [A, B]).
own(get_assoc(A, B, C), [A, B, C]).
own(ignore(A), [A]).
own(forall(A, B), [A, B]).
own(aggregate_all(A, B, C), [A, B, C]).
own(call(select, A, B, C), [A, B, C]).

main :-
    ( lib(G, T), answers(G, T), fail ; true ),
    ( own(H, As), answers(H, As), fail ; true ).

answers(G, T) :-
    catch(( findnsols(4, T, G, L) -> true ; L = none ), error(E, _), L = raised(E)),
    !,
    \+ \+ ( numbervars(L, 0, _), format(user_error, '~q~n', [L]) ).
