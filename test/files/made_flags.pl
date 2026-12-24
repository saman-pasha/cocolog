%  create_prolog_flag/3, the flags set_prolog_flag/2 makes and current_predicate/2,
%  swipl 9.0.4's (cocolog 4.10.0). The case holds:
%  - a flag made of its value: a boolean, an atom, an integer (a float that is one
%    too), a float, any other term, ground; and of type(T), its value held to it;
%  - what sets it after: its own type, whatever a later create says; true for on and
%    1; access(read_only) and keep(B); a flag nobody has is made by
%    set_prolog_flag/2 too, `on' kept as it is written there;
%  - every error, its option's before its flag's; one of the system's own flags is
%    set, or refused, as set_prolog_flag/2 does;
%  - the walk of an unbound flag;
%  - current_predicate/2: a head given, one unbound under a name, a module's; what
%    is no name or no head is none.
%  Run by BOTH SWI-Prolog and cocolog, output compared byte for byte. Through 4.9.0
%  neither was there, and a program's own flag was existence_error(prolog_flag, F).
%  Not here, COMPAT.md's: a flag of swipl's that cocolog has not got is refused.
:- style_check(-singleton).
:- set_prolog_flag(double_quotes, string).

pv(T) :- \+ \+ ( term_variables(T, Vs), pb(Vs, 0), print(T) ).
pb([], _).
pb(['$VAR'(N)|Vs], N) :- N1 is N + 1, pb(Vs, N1).
t(L, G) :- catch(( G -> R = yes(G) ; R = no ), E, R = caught(E)),
    ( R = caught(error(F, C)) -> pv(L-caught(F, C)) ; pv(L-R) ), nl.
all(L, T, G) :- findall(T, G, Ts0), msort(Ts0, Ts), pv(L-Ts), nl.

:- dynamic foo/1, none/3.
foo(1).
bar(X) :- foo(X).
bar(_, _).

main :- made, typed, options, system, heads.

made :-
    t(a1, ( create_prolog_flag(f1, 10, []), current_prolog_flag(f1, X1) )), t(a2, ( set_prolog_flag(f1, 11), current_prolog_flag(f1, X2) )),
    t(a3, set_prolog_flag(f1, abc)), t(a4, set_prolog_flag(f1, _)), t(a5, set_prolog_flag(f1, 2.5)), t(a6, ( set_prolog_flag(f1, 6.0), current_prolog_flag(f1, X6) )),
    t(a7, set_prolog_flag(f1, "6")), t(a8, set_prolog_flag(f1, 1r3)), t(a9, current_prolog_flag(f1, zz)),
    t(b1, ( create_prolog_flag(f2, true, []), set_prolog_flag(f2, off), current_prolog_flag(f2, Y1) )), t(b2, ( set_prolog_flag(f2, on), current_prolog_flag(f2, Y2) )),
    t(b3, ( set_prolog_flag(f2, 0), current_prolog_flag(f2, Y3) )), t(b4, ( set_prolog_flag(f2, 1), current_prolog_flag(f2, Y4) )),
    t(b5, set_prolog_flag(f2, 2)), t(b6, set_prolog_flag(f2, abc)), t(b7, set_prolog_flag(f2, 1.0)), t(b8, set_prolog_flag(f2, "off")),
    t(b9, ( create_prolog_flag(f2b, on, []), current_prolog_flag(f2b, Y9), set_prolog_flag(f2b, on), current_prolog_flag(f2b, Z9) )),
    t(c1, create_prolog_flag(f3, foo(_), [])), t(c2, current_prolog_flag(f3, _)), t(c3, ( set_prolog_flag(f3, bar), current_prolog_flag(f3, V3) )), t(c4, set_prolog_flag(f3, g(1))),
    t(c5, ( create_prolog_flag(f5, f(x, "s", 'A b', [1, 2.5]), []), current_prolog_flag(f5, V5) )), t(c6, ( set_prolog_flag(f5, 1), current_prolog_flag(f5, V6) )),
    t(c7, ( create_prolog_flag(f6, 1r3, []), current_prolog_flag(f6, V7) )), t(c8, set_prolog_flag(f6, abc)), t(c9, ( create_prolog_flag(f7, 1.5, []), set_prolog_flag(f7, 2), current_prolog_flag(f7, V9) )),
    t(d1, ( create_prolog_flag(f8, "str", []), current_prolog_flag(f8, W1), set_prolog_flag(f8, abc), current_prolog_flag(f8, W2) )),
    t(d2, ( create_prolog_flag(f9, [], []), current_prolog_flag(f9, W3), set_prolog_flag(f9, a) )), t(d3, set_prolog_flag(f9, [a])),
    t(d4, ( create_prolog_flag(f10, 9223372036854775807, []), current_prolog_flag(f10, W4) )),
    t(e1, ( set_prolog_flag(g1, on), current_prolog_flag(g1, U1) )), t(e2, set_prolog_flag(g1, abc)), t(e3, ( set_prolog_flag(g2, 1), current_prolog_flag(g2, U3) )),
    t(e4, set_prolog_flag(g2, abc)), t(e5, ( set_prolog_flag(g3, f(x)), current_prolog_flag(g3, U5) )), t(e6, set_prolog_flag(g4, f(_))), t(e7, set_prolog_flag(g5, _)),
    t(e8, current_prolog_flag(g5, _)), t(e9, ( set_prolog_flag('a name longer than the sixty-four bytes that the engine keeps for one of its own', 1),
                                              current_prolog_flag('a name longer than the sixty-four bytes that the engine keeps for one of its own', U9) )).

typed :-
    t(h1, create_prolog_flag(h1, abc, [type(integer)])), t(h2, create_prolog_flag(h1, x, [type(boolean)])), t(h3, create_prolog_flag(h1, 3, [type(atom)])),
    t(h4, create_prolog_flag(h1, f(_), [type(integer)])), t(h5, create_prolog_flag(h1, f(_), [type(term)])), t(h6, create_prolog_flag(h1, _, [type(term)])), t(h7, create_prolog_flag(h1, x, [type(float)])),
    t(h8, ( create_prolog_flag(h2, 5.0, [type(integer)]), current_prolog_flag(h2, X2) )), t(h9, ( create_prolog_flag(h3, on, [type(boolean)]), current_prolog_flag(h3, X3) )),
    t(i1, ( create_prolog_flag(h4, 1, [type(boolean)]), current_prolog_flag(h4, X4) )), t(i2, ( create_prolog_flag(h5, 3, [type(float)]), current_prolog_flag(h5, X5) )),
    t(i3, ( create_prolog_flag(h6, x, [type(term)]), set_prolog_flag(h6, g(2)), current_prolog_flag(h6, X6) )), t(i4, set_prolog_flag(h6, g(_))),
    t(i5, ( create_prolog_flag(h7, true, [type(atom)]), set_prolog_flag(h7, zz), current_prolog_flag(h7, X7) )), t(i6, set_prolog_flag(h7, 1)), t(i7, ( set_prolog_flag(h7, []), current_prolog_flag(h7, Y7) )),
    t(i8, create_prolog_flag(h2, abc, [type(atom)])), t(i9, ( create_prolog_flag(h2, 7, [type(atom)]), current_prolog_flag(h2, Z2) )).

options :-
    t(k1, ( create_prolog_flag(k1, abc, [access(read_only)]), set_prolog_flag(k1, b) )), t(k2, create_prolog_flag(k1, c, [])), t(k3, create_prolog_flag(k1, c, [access(read_write)])),
    t(k4, ( create_prolog_flag(k1, c, [keep(true)]), current_prolog_flag(k1, X4) )), t(k5, ( create_prolog_flag(k2, 1, []), create_prolog_flag(k2, 2, [access(read_only)]), set_prolog_flag(k2, 3) )),
    t(k6, ( create_prolog_flag(k3, x, [keep(true)]), create_prolog_flag(k3, y, [keep(true)]), current_prolog_flag(k3, X6) )), t(k7, ( create_prolog_flag(k3, y, [keep(false)]), current_prolog_flag(k3, X7) )),
    t(k8, create_prolog_flag(k3, y, [keep(3)])), t(k9, create_prolog_flag(k3, y, [keep(_)])),
    t(l1, create_prolog_flag(k4, 2, [type(foo)])), t(l2, create_prolog_flag(k4, 2, [access(foo)])), t(l3, create_prolog_flag(k4, 2, [foo(foo)])), t(l4, create_prolog_flag(k4, 2, _)), t(l5, create_prolog_flag(k4, 2, foo)),
    t(l6, create_prolog_flag(k4, 2, [_])), t(l7, create_prolog_flag(k4, 2, [type(_)])), t(l8, create_prolog_flag(k4, 1, [type(integer)|_])), t(l9, create_prolog_flag(k4, 1, [type(integer)|x])),
    t(m1, create_prolog_flag(k4, 1, [type(1)])), t(m2, create_prolog_flag(k4, 1, [access(1)])), t(m3, create_prolog_flag(k5, 1, [type = atom])), t(m4, create_prolog_flag(k5, 1, [type = integer])),
    t(m5, create_prolog_flag(k4, 1, [type-integer])), t(m6, create_prolog_flag(k4, 1, [foo])), t(m7, create_prolog_flag(k4, 1, [type(integer, x)])), t(m8, create_prolog_flag(k4, 1, [1])),
    t(m9, ( create_prolog_flag(k6, 1, [access(read_only), access(read_write)]), set_prolog_flag(k6, 2) )),
    t(n1, create_prolog_flag(_, 2, [])), t(n2, create_prolog_flag(1, 2, [])), t(n3, create_prolog_flag("f", 2, [])), t(n4, create_prolog_flag(f(x), 2, [])), t(n5, create_prolog_flag(k7, _, [])),
    t(n6, create_prolog_flag(_, 2, [type(foo), keep(true)])), t(n7, create_prolog_flag(k7, _, [access(foo), type(foo)])), t(n8, create_prolog_flag(k1, 2, [type(foo), keep(true)])).

system :-
    t(o1, create_prolog_flag(bounded, x, [])), t(o2, ( create_prolog_flag(double_quotes, atom, []), current_prolog_flag(double_quotes, X2) )), t(o3, create_prolog_flag(double_quotes, foo, [])),
    t(o4, ( create_prolog_flag(double_quotes, codes, [keep(true)]), current_prolog_flag(double_quotes, X4) )),
    t(o5, current_prolog_flag(1, _)), t(o6, current_prolog_flag(f(x), _)), t(o7, set_prolog_flag(f(x), 1)),
    findall(F, ( current_prolog_flag(F, _), memberchk(F, [f1, f2, g1, k1, h6]) ), Fs0), msort(Fs0, Fs), pv(o8-Fs), nl,
    t(o9, clause(create_prolog_flag(_, _, _), _)).

heads :-
    all(p1, N-H, ( N = foo, current_predicate(N, H) )), all(p2, A, ( current_predicate(bar, H), functor(H, _, A) )), all(p3, N, current_predicate(N, foo(_))), all(p4, H, current_predicate(none, H)),
    all(p5, N, current_predicate(N, none(_, _, _))), all(p6, N, current_predicate(N, nosuch(_))), all(p7, H, current_predicate(nosuch, H)), all(p8, x, current_predicate(append, append(_, _, _))),
    all(p9, N, current_predicate(N, append(_, _, _))), all(q1, x, current_predicate(foo, bar(_))), all(q2, N, current_predicate(N, open(_, _, _))), all(q3, N, current_predicate(N, main)),
    all(q4, H, current_predicate(main, H)), all(q5, H, current_predicate(foo, user:H)), all(q6, M-H, current_predicate(foo, M:H)), all(q7, X, current_predicate(foo, user:foo(X))),
    all(q8, H, current_predicate(1, H)), all(q9, H, current_predicate(foo(x), H)), all(r1, N, current_predicate(N, 1)), all(r2, N, current_predicate(N, "s")), all(r3, H, current_predicate(foo, 1:H)),
    all(r4, N, current_predicate(N, (a, b))), all(r5, N, current_predicate(N, is_set(_))), all(r6, N, current_predicate(N, predsort(_, _, _))), all(r7, N, current_predicate(N, user:is_set(_))).
