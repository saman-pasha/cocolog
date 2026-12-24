%  THE UNIFICATIONS THAT BEGIN A SINGLE-SIDED RULE'S GUARD ARE ITS HEAD'S (5.3.1): `p(X), X = f(Y)
%  => ...' matches the call and binds none of its variables, so it is no rule for `p(_)'. By swipl
%  and by cocolog: which unifications are, the second of one argument, one after a test, variables
%  the head names, what listing/1 writes, a dynamic predicate's rules, and the flag that changes
%  none of it. Through 5.3.0 each bound the caller's variable and committed.
:- set_prolog_flag(double_quotes, codes).

a(X, Y), X = Y => true.
a(_, _) => w(second).
b(_, Y), Y = f(Z), atom(Z) => w(z(Z)).
b(_, _) => w(second).
c(X), X = 1, Y = X => w(y(Y)).
c(_) => w(second).
d(X, Y), Y = g => w(d(X,Y)).
d(_, _) => w(second).
e(X, Y), X == Y, X = 1 => w(e(X,Y)).
e(_, _) => w(second).

r(1, X), f(X) = f(1) => w(X).
r(2, X), f(X) = f(_) => w(X).
r(3, X), X = 1, true => w(X).
r(4, X), true, X = 1 => w(X).
r(5, X), Y = 2, X = Y => w(X-Y).
r(6, X), nonvar(a), X = 1 => w(X).
r(7, X), 1 = X => w(X).
r(8, X), Y = f(X), Y = f(1) => w(X-Y).
r(9, X), X = Y, Y = 1 => w(X-Y).
r(10, X), (X = 1 ; X = 2) => w(X).
r(11, X), ( true -> X = 1 ; true ) => w(X).
r(12, X), \+ X = 1 => w(X).
r(13, X), X = f(Y), Y = 1 => w(X-Y).
r(14, X), g(X, 1) = g(1, X) => w(X).
r(15, X), user:(X = 1) => w(X).
r(16, X), call(X = 1) => w(X).
r(17, X), X == X, X = 1 => w(X).
r(18, X), f(X, Y) = f(Z, Z), Y = 1 => w(X-Y).
r(19, g(X)), X = 1 => w(X).
r(20, X), Y = X, Y = 1 => w(X-Y).
r(21, X), [X|_] = [1|_] => w(X).
r(22, X), 1 = 1, X = 1 => w(X).
r(23, X), X = 1, foo(X) => w(X).
r(24, X), X = _ => w(X).
r(25, X), Y = 1, X = 2, Y = 1 => w(X-Y).
r(A, B) => w(none(A,B)).
foo(_).

s(X, Y), X = g(Z), Y = h(Z) => w(X-Y).
s(X, X), X = 1 => true.
s(_, _) => w(none).
:- dynamic dy/1.
dy(X), X = 1 => w(X).
dy(_) => w(none).
:- set_prolog_flag(optimise_unify, false).
q(X), X = 1 => w(X).
q(_) => w(none).
q2(1, X), X = f(Y), Y = 1, X = f(1) => w(X).
q2(2, X), X = f(_), X = f(1) => w(X).
q2(_, _) => w(none).
:- set_prolog_flag(optimise_unify, true).
p2(1, X), X = f(Y), Y = 1, X = f(1) => w(X).
p2(2, X), X = f(_), X = f(1) => w(X).
p2(3, X), X = f(_), X = g(1) => w(X).
p2(4, X), X = f(X) => w(X).
p2(5, X), X = "abc" => w(X).
p2(6, X), X = 1.5 => w(X).
p2(7, X), X = [A,B|C] => w(A-B-C).
p2(8, X), X = Y, w(Y) => w(X).
p2(9, f(X)), X = 1 => w(X).
p2(_, _) => w(none).

% a big list matched, its length no part of what a match costs
sum([], S0, S) => S = S0.
sum(L, S0, S), L = [X|T] => S1 is S0 + X, sum(T, S1, S).

w(T) :- \+ \+ ( numbervars(T, 0, _), print(T) ).

t(G) :- ( catch(G, E, (print_message(silent, E), w(ex(E)))) -> true ; write(failed) ), write(' '), \+ \+ ( numbervars(G, 0, _), print(G) ), nl.

main :-
    t(a(_, _)), t(a(1, _)), t(a(_, 1)), t(a(1,1)), t(b(_, _)), t(b(_, f(a))), t(b(_, f(_))), t(c(_)), t(c(1)),
    t(d(_, _)), t(d(_, g)), t(e(_, _)), Z = f(_), t(e(Z, Z)), t(a(f(_), f(1))),
    forall(between(1, 25, I), t(r(I, _))), t(r(19, g(_))),
    t(s(_, _)), t(s(g(1), h(1))), t(s(g(1), h(_))), t(s(g(_), h(1))), t(s(1, 1)), t(dy(_)), t(dy(1)),
    t(q(_)), t(q(1)), t(q2(1, f(_))), t(q2(1, f(1))), t(q2(2, f(_))), t(q2(2, f(1))),
    t(p2(1, f(_))), t(p2(1, f(1))), t(p2(2, f(_))), t(p2(3, f(_))), t(p2(3, g(1))), t(p2(4, f(_))), t(p2(5, _)), t(p2(5, "abc")),
    t(p2(6, 1.5)), t(p2(6, _)), t(p2(7, [1,2])), t(p2(7, [_])), t(p2(7, _)), t(p2(7, [_|_])), t(p2(7, [_,_|_])), t(p2(8, _)), t(p2(9, f(_))),
    numlist(1, 20000, L), sum(L, 0, S), print(S), nl,
    listing(r/2), listing(dy/1), listing(q/1), listing(q2/2), listing(p2/2),
    forall(( member(N, [2, 3, 4, 5]), clause(r(N, V), B) ), \+ \+ ( numbervars(V-B, 0, _), print(V-B), nl )).
