%  AN ATTRIBUTED VARIABLE AND A TABLE (5.3.1), by swipl and by cocolog: neither a tabled call nor an answer
%  may hold one, and what refuses it is swipl's type_error(free_of_attvar, T), T the call with its
%  module or the answer as its table keeps it; through 5.3.0 `type_error' named another type.
:- table a/1, m/2 as subsumptive, n(_,min), b/1, c/1, d(_,min).
a(1). a(2). a(3).
m(1,2). m(2,3).
n(1,2). n(1,1).
b(X) :- freeze(X, true).
c(f(X,Y)) :- dif(X,Y).
c(1).
d(X, 1) :- freeze(X, true).

t(G) :- ( catch(G, E, ( \+ \+ ( copy_term(E, E1, _), numbervars(E1, 0, _), print(E1) ), nl)) -> \+ \+ ( copy_term(G, G1, _), numbervars(G1, 0, _), print(G1) ), nl ; print(no), nl ).

main :-
    dif(X, 2), t(a(X)), t(m(X,_)), t(n(X,_)), findall(Y, a(Y), L0), msort(L0, L), print(L), nl, freeze(Z, true), t(a(f(Z))), t(n(1,Z)),
    t(b(_)), t((b(Y1), frozen(Y1, _))), t(c(_)), t((c(f(A,B)), frozen(A, _), B = B)), t(d(_,_)), t(tnot(b(_))), t(tnot(b(Z))), t(findall(P, c(P), _)).
