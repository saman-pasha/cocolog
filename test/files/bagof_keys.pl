%  bagof/3 and setof/3 where a free variable of the goal is left unbound: the
%  answers whose witnesses are variants of one another are one group, as
%  swipl's bind_bagof_keys/2 makes them (cocolog 5.0.0; through 4.10.0 each
%  answer's unbound variable was another, and `bagof(X, (member(X, [2,1,2]),
%  foo(_Z)), L)' answered three times). Run by BOTH SWI-Prolog and cocolog,
%  output compared byte for byte.
:- set_prolog_flag(double_quotes, codes).
foo(_).
row(2, f(_), a). row(1, f(_), b). row(2, g(_), a). row(3, f(1), _). row(4, Z, Z). row(5, f(X, _), X). row(6, f(Y, Y), _).

t(G) :- findall(G, G, L), \+ \+ ( numbervars(L, 0, _), print(L), nl ).

main :-
    t(setof(X, Z^(member(X, [2, 1, 2]), foo(Z)), _)),
    t(setof(X, (member(X, [2, 1, 2]), foo(_)), _)),
    t(bagof(X, (member(X, [2, 1, 2]), foo(_)), _)),
    t(bagof(X, member(X-_, [2-A, 1-_, 2-A]), _)),
    t(bagof(X, member(X-_, [2-f(_), 1-f(_), 2-g(_), 3-f(1)]), _)),
    t(setof(X-_, Y^member(X-Y, [2-f(_), 1-f(_), 2-g(_), 3-f(1)]), _)),
    t(bagof(X, member(X-_-_, [2-C-D, 1-D-C, 2-C-C]), _)),
    t(bagof(X, row(X, _, _), _)), t(setof(X, row(X, _, _), _)), t(setof(X-W, row(X, W, _), _)), t(setof(W, X^row(X, W, _), _)),
    t(setof(K-Vs, setof(V, row(V, K, _), Vs), _)), t(bagof(X, (member(X, [1, 2, 3]), foo(P-Q-P), Q = P), _)),
    t(aggregate_all(count, bagof(X, row(X, _, _), _), _)), t(bagof(X-B, member(X-B, [1-B, 2-B, 1-_]), _)),
    ( bagof(X, row(X, f(P1), _), L), print(L), ( var(P1) -> print(unbound) ; print(P1) ), nl, fail ; true ).
