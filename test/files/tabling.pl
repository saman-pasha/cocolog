%  Tabling (cocolog 5.1.0): `:- table', its modes, what a call of a tabled predicate
%  answers and how often its clauses run, the declaration's errors, tnot/1, untable/1 and
%  the abolish_* predicates. swipl's answers come in its tries' order, so each list here is
%  sorted. Run by BOTH SWI-Prolog and cocolog, output compared byte for byte.
:- set_prolog_flag(double_quotes, codes).

:- table path/2.
path(X, Y) :- path(X, Z), edge(Z, Y).
path(X, Y) :- edge(X, Y).
:- table rpath/2.
rpath(X, Y) :- edge(X, Y).
rpath(X, Y) :- edge(X, Z), rpath(Z, Y).
edge(a, b). edge(b, c). edge(c, a). edge(c, d).

:- table fib/2.
fib(0, 0).
fib(1, 1).
fib(N, F) :- N > 1, N1 is N-1, N2 is N-2, fib(N1, F1), fib(N2, F2), F is F1+F2.

%% two predicates that wait for each other, and three
:- table even/1, odd/1.
even(0).
even(N) :- N > 0, M is N-1, odd(M).
odd(N) :- N > 0, M is N-1, even(M).
:- table a/1, b/1, c/1.
a(X) :- b(X). a(1).
b(X) :- c(Y), X is Y+1, X < 8.
c(X) :- a(X). c(X) :- b(Y), X is Y*2, X < 20.

%% ---- modes ----
:- table sp(_, _, min), lp(_, _, lattice(shortest/3)), po1(_, po(better/2)), both(_, min, max), idx(index, +, _, max).
sp(X, Y, 1) :- edge(X, Y).
sp(X, Y, N) :- sp(X, Z, M), edge(Z, Y), N is M+1.
shortest(P1, P2, P) :- length(P1, L1), length(P2, L2), ( L1 =< L2 -> P = P1 ; P = P2 ).
lp(X, Y, [X, Y]) :- edge(X, Y).
lp(X, Y, P) :- lp(X, Z, P0), edge(Z, Y), append(P0, [Y], P).
better(X, Y) :- X < Y.
po1(a, 1). po1(a, 3). po1(a, 2). po1(b, 0).
both(a, 1, 1). both(a, 0, 7). both(b, 3, 3).
idx(1, 2, 3, 4). idx(1, 2, 3, 9). idx(1, 2, 5, 1).
:- table f1(_, first), l1(_, last), s1(_, sum), m1(_, max), d1(_, -).
f1(a, 1). f1(a, 2). f1(b, 3).
l1(a, 1). l1(a, 2).
s1(a, 1). s1(a, 2). s1(a, 2). s1(b, 5).
m1(a, 1). m1(a, 5). m1(a, 3).
d1(a, 1). d1(a, 2).

%% ---- a left recursive grammar ----
:- table expr//1, term//1.
expr(X) --> expr(X0), "+", term(Y), { X is X0+Y }.
expr(X) --> expr(X0), "-", term(Y), { X is X0-Y }.
expr(X) --> term(X).
term(X) --> term(X0), "*", fact(Y), { X is X0*Y }.
term(X) --> fact(X).
fact(X) --> "(", expr(X), ")".
fact(X) --> [D], { D >= 0'0, D =< 0'9, X is D-0'0 }.

%% ---- answers that hold variables, and an answer once ----
:- table open/1, many/1, none/1, up/1.
open(X) :- open(_), X = f(_).
open(f(_)).
open(g(Y, Y, _)).
open(g(A, A, B)) :- B = B.
many(X) :- member(X, [1, 2, 1, 2, 3, 1]).
none(X) :- none(X).
up(X) :- between(1, 5, X).
up(X) :- up(Y), Y < 10, X is Y+1.

%% ---- how often the clauses run ----
:- table once/2, ground/0, said/1.
said(X) :- ( var(X) -> writeln(run) ; writeln(run(X)) ), member(X, [1, 2]).
ground :- write(first), nl.
ground :- write(second), nl.

%% ---- an exception, and what is left of the table ----
:- table ball/1, inner/1, outer/1.
:- dynamic armed/0.
ball(X) :- member(X, [1, 2]), ( X =:= 2, armed -> throw(boom) ; true ).
outer(X) :- catch(inner(X), oops, X = caught).
outer(1).
inner(X) :- member(X, [2, 3]), ( X =:= 3, armed -> throw(oops) ; true ).

%% ---- a dynamic one ----
:- dynamic fact/1.
:- table fact/1.

%% ---- negation ----
:- table win/1, reach/1.
win(X) :- move(X, Y), tnot(win(Y)).
move(1, 2). move(2, 3). move(3, 4). move(1, 4). move(4, 5). move(5, 6). move(2, 6).
reach(a).
reach(Y) :- reach(X), edge(X, Y).
unreached(X) :- member(X, [a, d, e]), tnot(reach(X)).

:- table undef/1.
plain(1).

s(G) :- catch(( findall(G, G, L0), msort(L0, L), p(L) ), E, p(caught(E))).
e(G) :- catch(( G -> writeln(yes) ; writeln(no) ), error(F, _), p(F)).
p(T) :- \+ \+ ( numbervars(T, 0, _), print(T), nl ).

main :-
    s(path(a, _)), s(path(_, _)), s(path(_, d)), s(path(d, _)), s(path(a, d)), s(path(d, a)), s(path(X, X)),
    s(rpath(a, _)), s(rpath(_, _)), s(rpath(c, c)),
    s(fib(30, _)), s(fib(80, _)), s(even(20)), s(odd(20)), s(even(_)),
    s(a(_)), s(b(_)), s(c(_)), s((a(P), b(P), c(P))),
    s(sp(a, _, _)), s(sp(a, d, _)), s(sp(_, _, _)), s(lp(a, _, _)), s(lp(a, a, _)), s(po1(_, _)), s(po1(a, _)), s(both(_, _, _)), s(idx(_, _, _, _)),
    s(f1(_, _)), s(l1(_, _)), s(s1(_, _)), s(m1(_, _)), s(d1(_, _)), s(sp(a, d, 3)), s(both(a, 0, _)),
    s(phrase(expr(_), "1+2*(3+4)-5")), s(phrase(expr(_), "1+")), s(( phrase(expr(V), "2*3+1", R), atom_codes(RA, R), V-RA = _ )),
    s(open(_)), s(many(_)), s(none(_)), s(up(_)), s((many(Z), Z > 1)), e(once(many(_))), s(\+ many(9)),
    s(said(_)), s(said(_)), s(said(1)), s(said(1)), s(ground), s(ground),
    abolish_all_tables, s(said(_)), abolish_table_subgoals(said(_)), s(said(_)), abolish_module_tables(user), s(ground),
    assertz(armed), s(ball(_)), s(ball(_)), s(outer(_)), retractall(armed), s(ball(_)), s(inner(_)),
    s(fact(_)), assertz(fact(1)), s(fact(_)), abolish_all_tables, s(fact(_)), retract(fact(1)), s(fact(_)), s(clause(fact(_), true)),
    s(win(_)), s(win(4)), s(unreached(_)), e(tnot(reach(d))), e(tnot(reach(zz))), e(tnot(plain(1))), e(tnot(_)),
    s(undef(_)),
    e(table(1)), e(table(_)), e(table(q1/_)), e(table(foo(a))), e(table(foo(_, zork))), e(table(foo(lattice(x/2)))), e(table(foo(po(x/3)))), e(table(foo/1 as zork)), e(table(foo/1 as _)),
    e(untable(1)), e(untable(_)), e(untable(never/3)), e(abolish_table_subgoals(plain(_))), e(abolish_private_tables), e(abolish_shared_tables),
    forall(member(H, [path(_, _), sp(_, _, _), plain(_), fact(_)]), ( findall(T, ( predicate_property(H, T0), ( T0 = tabled -> T = T0 ; T0 = tabled(_) -> T = T0 ) ), Ts), print(Ts), nl )),
    s(path(b, _)), e(current_table(path(b, _), _)), e(( current_table(user:path(b, A1), _), var(A1) )), e(current_table(path(d, _), _)), e(current_table(never(_), _)),
    table(plain/1), s(plain(_)), e(predicate_property(plain(_), tabled)), listing(plain/1), untable(plain/1), e(predicate_property(plain(_), tabled)), listing(plain/1),
    table((plain/1, plain//1) as subsumptive), e(predicate_property(plain(_), tabled(subsumptive))), e(predicate_property(plain(_, _, _), tabled(subsumptive))), s(plain(_)), listing(plain/1),
    listing(both/3),
    findall(Q-W, ( member(Q, [fact(_), both(_, _, _), idx(_, _, _, _)]), '$table_mode'(Q, W, _) ), QW), \+ \+ ( numbervars(QW, 0, _), print(QW), nl ).
