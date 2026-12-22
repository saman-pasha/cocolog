%% A program's own definitions of a library's names, traced (4.0.0,
%% test/trace.pl): a call of one is the program's predicate, its ports and
%% its choice points; a call by the library's module (`lists:member/2') is
%% the library's, one port and nothing its clauses call; and a library
%% predicate that calls one of the names calls its own. member/2, append/3
%% and select/3 are defined before the file's first directive reads the
%% libraries, last/2 and nth1/3 after it.

member(z, [z]).
member(y, [z]).
append(x, y, z).
select(own, _, _).
:- use_module(library(lists), []).   % cocolint: T1 -- swipl runs this file too, and `lists:member/2' is the library's there only once it is loaded
last(_, mine).
nth1(own, _, _).

ow1(X) :- member(X, [z]).
ow2(X) :- lists:member(X, [1, 2]).
ow3(L) :- permutation([1, 2], L).
ow4(X) :- append(X, _, _).
ow5(X-Y) :- lists:append(X, Y, [1]).
ow6(X) :- select(X, [a], _).
ow7(X) :- last([1, 2], X).
ow8(X) :- lists:last([1, 2], X).
ow9 :- \+ member(a, [a]).
ow10(L) :- findall(X, member(X, [_]), L).
ow11(L) :- findall(X, lists:member(X, [1, 2]), L).
ow12(X) :- user:member(X, [z]).
ow13(X) :- subtract([a, b], [b], X).
ow14(I) :- nth1(I, [a], a).
ow15(E) :- lists:nth1(1, [a], E).
ow16(X) :- call(member, X, [z]).
ow17(X) :- lists:member(X, [1, 2]), X > 1.
