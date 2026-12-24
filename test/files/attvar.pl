%  Attributed variables (cocolog 5.2.0): put_attr/3 and its kin, when a hook runs and what it
%  is given, what copies them and what does not, freeze/2, frozen/2, dif/2, when/2,
%  copy_term/3, call_residue_vars/2, and the same after many collections. Run by BOTH
%  SWI-Prolog and cocolog, output compared byte for byte.
:- set_prolog_flag(double_quotes, codes).

dom:attr_unify_hook(D1, Y) :-
    (   attvar(Y), get_attr(Y, dom, D2) -> ord_intersection(D1, D2, D), D \== [], ( D = [V] -> Y = V ; put_attr(Y, dom, D) )
    ;   var(Y) -> put_attr(Y, dom, D1)
    ;   ord_memberchk(Y, D1) ).
dom:attribute_goals(X) --> { get_attr(X, dom, D) }, [dom(X, D)].
dom(X, D) :- var(D), !, get_attr(X, dom, D).
dom(X, L) :- list_to_ord_set(L, D), put_attr(Y, dom, D), X = Y.

log:attr_unify_hook(A, Y) :- write(hook(A)), ( var(Y) -> write(' var') ; write(' '), p(Y) ), nl.
no:attr_unify_hook(_, _) :- fail.
t:attr_unify_hook(_, _) :- throw(thrown).
two:attr_unify_hook(N, Y) :- member(M, [1, 2]), write(two(N, M)), nl, ( Y == 9 -> true ; true ).

p(T) :- \+ \+ ( copy_term_nat(T, C), numbervars(C, 0, _), print(C) ).
v(G) :- term_variables(G, Vs), copy_term(Vs, _), ( catch(G, E, ( p(E), nl, fail )) -> true ; write(no), nl ).
e(G) :- catch(( G -> p(G) ; write(no) ), E, ( E = error(F, C) -> p(F), write(' '), ( nonvar(C), C = context(P, _) -> p(P) ; true ) ; p(E) )), nl.
l(X, A) :- put_attr(X, log, A).
atts(X) :- ( get_attrs(X, A) -> p(A) ; write(none) ), nl.
dl(X) :- ( dom(X, D) -> p(D) ; write(none) ), nl.

%% a hook runs after the head and before the body, before a cut, and once for each
b(1, X) :- write(body), nl, X = 1.
cut(1) :- !, write(cut), nl.
cut(_) :- write(second), nl.
guard(X, Y) :- integer(Y), write(guarded(X, Y)), nl.
guard(_, _) :- write(unguarded), nl.
arith(X, Y) :- Y > 2, write(big(X)), nl.
arith(_, _) :- write(small), nl.
both(X, X, X).
s(f(X), X).

main :- part(1), part(2), part(3).

part(1) :-
    %% the predicates
    e(put_attr(a, d, 1)), e(put_attr(_, _, 1)), e(put_attr(_, 1, 1)), e(put_attr(a, 1, 1)), e(put_attr(_, [], 1)),
    e(get_attr(a, d, _)), e(get_attr(a, 1, _)), e(get_attr(_, 1, _)), e(get_attr(_, _, _)), e(( l(X1, 1), get_attr(X1, 1, _) )), e(( l(X1, 1), get_attr(X1, _, _) )),
    e(del_attr(a, d)), e(del_attr(_, 1)), e(del_attr(_, _)), e(( l(X2, 1), del_attr(X2, 1) )), e(del_attr(a, 1)),
    e(get_attrs(a, _)), e(get_attrs(_, _)), e(( l(X3, 1), get_attrs(X3, _) )), e(put_attrs(a, [])), e(del_attrs(a)), e(del_attrs(_)),
    e(( l(X4, 1), del_attrs(X4), \+ attvar(X4) )), e(attvar(a)), e(attvar(_)), e(( l(X4, 1), var(X4), \+ nonvar(X4), \+ atom(X4) )),
    e(( put_attr(X5, a, 1), put_attr(X5, b, 2), put_attr(X5, a, 3), get_attrs(X5, _) )),
    e(( put_attr(X6, a, 1), put_attr(X6, b, 2), put_attr(X6, c, 3), del_attr(X6, b), get_attrs(X6, _) )),
    e(( put_attr(X7, a, 1), ( put_attr(X7, a, 2), put_attr(X7, b, 2), fail ; get_attrs(X7, _) ) )),
    e(( put_attr(X8, a, Z8), Z8 = 5, get_attr(X8, a, _) )), e(( l(X9, 1), get_attr(X9, log, 2) )), e(( put_attrs(X10, att(q, 1, [])), get_attr(X10, q, _) )),
    e(( l(X11, 1), put_attr(Y11, dom, f(X11)), term_attvars(f(Y11, X11), L11), L11 == [Y11, X11] )), e(term_attvars(f(_), _)), e(( l(X12, 1), del_attr(X12, log), attvar(X12) )),
    %% what is bound, and to what
    v(( l(X20, 1), X20 = f(_) )), v(( l(X21, 1), l(Y21, 2), X21 = Y21, atts(X21) )), v(( l(X22, 1), X22 = Y22, write(plain), nl, Y22 = 3, write(done), nl )),
    v(( Y23 = f(Z23), l(X23, 1), X23 = Z23, attvar(Z23), Z23 == X23, Z23 = a, p(Y23), nl )),
    v(( l(X24, 1), l(Y24, 2), f(X24, Y24) = f(3, 4) )), v(( l(X25, 1), l(Y25, 2), both(X25, Y25, 7) )), v(( l(X26, 1), T26 = g(X26, X26), X26 = 5, p(T26), nl )),
    v(( put_attr(X27, log, 1), put_attr(X27, two, 5), X27 = 8, write(on), nl, fail )),
    v(( l(X28, 1), \+ X28 = 5 )), v(( put_attr(X29, no, 1), \+ X29 = 5, write(refused), nl )), v(( put_attr(X30, no, 1), ( X30 = 5 -> write(yes) ; write(no), atts(X30) ) )),
    v(( put_attr(X31, no, 1), X31 \= 5, write(apart), nl )), v(( l(X32, 1), X32 \= 5 )), v(( l(X33, 1), X33 \= _ )), v(( put_attr(X34, t, 1), X34 = 1 )), v(( put_attr(X35, t, 1), catch(X35 = 1, B35, true), p(B35), atts(X35) )),
    v(( put_attr(X36, nohook, 1), X36 = 1 )), v(( put_attr(X37, no, 1), member(X37, [1, 2]) )), v(( l(X38, 1), member(X38, [1, 2]), X38 > 1 )),
    v(( l(X39, 1), X39 == X39, X39 = X39, write(same), nl )), v(( l(X40, 1), s(X40, Z40), p(Z40), nl )), v(( l(X41, 1), T41 = t(X41, b), setarg(1, T41, z), p(T41), nl )),
    %% where in the clause
    v(( l(X50, 1), b(X50, Y50), p(Y50), nl )), v(( l(X51, 1), cut(X51) )), v(( put_attr(X52, no, 1), cut(X52) )), v(( freeze(X53, Y53 = 3), guard(X53, Y53) )), v(( freeze(X54, Y54 = 3), X54 = 1, guard(X54, Y54) )),
    v(( freeze(X55, Y55 = 3), both(X55, a, _), arith(X55, Y55) )), v(( freeze(X56, ( Y56 = 3 ; Y56 = 1 )), X56 = a, arith(X56, Y56) )), v(( freeze(X57, ( write(one), nl )), ( X57 = 1, write(two), nl ; true ) )),
    v(( findall(X58, ( freeze(X58, X58 > 1), member(X58, [1, 2, 3]) ), L58), p(L58), nl )), v(( freeze(X59, fail), ( member(X59, [1, 2]) ; write(neither), nl ) )), v(( forall(member(Z60, [1, 2]), ( freeze(X60, ( p(X60), nl )), X60 = Z60 )) )).
part(2) :-
    %% copies
    v(( l(X70, 1), copy_term(f(X70, Z70, X70), f(Y70, _, W70)), Y70 == W70, atts(Y70), Y70 \== X70, Z70 = 1 )), v(( l(X71, 1), findall(X71, true, [Y71]), atts(Y71), Y71 = 3 )), v(( l(X72, 1), bagof(X72-Z72, member(Z72, [1, 2]), [Y72-_|_]), atts(Y72) )),
    v(( l(X73, 1), nb_setval(attv, X73), nb_getval(attv, Y73), atts(Y73) )), v(( l(X74, 1), b_setval(attv, X74), b_getval(attv, Y74), Y74 == X74, atts(Y74) )), v(( l(X75, 1), catch(throw(b(X75)), b(Y75), true), atts(Y75) )),
    v(( l(X76, 1), assertz(fact(X76)), fact(Y76), atts(Y76) )), v(( put_attr(X77, a, f(Y77)), l(Y77, X77), copy_term(X77, Z77), get_attr(Z77, a, f(W77)), get_attr(W77, log, V77), ( V77 == Z77 -> write(knotted) ; write(loose) ), nl )),
    v(( l(X78, 1), copy_term_nat(X78, Y78), atts(Y78) )), v(( l(X79, 1), T79 = f(a), nb_setarg(1, T79, X79), arg(1, T79, Y79), var(Y79) )), v(( l(X80, 1), T80 = f(a), nb_setarg(1, T80, g(X80)), arg(1, T80, g(Y80)), atts(Y80) )),
    e(( l(X81, 1), numbervars(f(X81, _), 0, _) )), e(( l(X82, 1), numbervars(f(X82, _), 0, _, [attvar(skip)]) )), e(( l(X83, 1), numbervars(f(X83, _), 0, _, [attvar(error)]) )), e(nonground(f(a), _)), v(( nonground(f(a, P84, _), Q84), P84 == Q84 )),
    v(( l(X85, 1), l(Y85, 1), X85 =@= Y85 )), v(( l(X86, 1), unifiable(f(X86, b), f(a, Y86), U86), p(U86), nl, Y86 = 1 )), v(( l(X87, 1), length(L87, 2), L87 = [X87|_], length(X87, 1), p(L87), nl )),
    %% freeze/2 and frozen/2
    e(freeze(_, 3)), e(freeze(_, _)), e(freeze(a, _)), e(freeze(a, 3)), e(freeze(a, foo)), e(freeze(a, fail)), e(( freeze(X90, foo), X90 = 1 )), e(( freeze(X91, 3), X91 = 1 )), e(( freeze(X92, ( true, 3 )), X92 = 1 )), e(frozen(_, _)), e(frozen(a, _)),
    e(( freeze(X93, true), frozen(f(X93, _), _) )), v(( freeze(X94, ( write(a), nl )), freeze(X94, ( write(b), nl )), freeze(Y94, ( write(c), nl )), X94 = Y94, write(joined), nl, frozen(X94, G94), p(G94), nl, X94 = 1 )),
    v(( freeze(X95, member(X95, [1, 2])), findall(X95, X95 = 2, L95), p(L95), nl )), v(( freeze(X96, ( !, write(cut), nl ; write(not), nl )), X96 = 1, fail )), v(( freeze(X97, ( member(Z97, [1, 2]), p(Z97), nl )), X97 = 1, Z97 == 2 )),
    %% dif/2
    e(dif(a, a)), e(dif(a, b)), v(( dif(X100, Y100), X100 = Y100 )), v(( dif(X101, Y101), X101 = 1, Y101 = 2, write(ok), nl )), v(( dif(X102, Y102), X102 = 1, Y102 = 1 )), v(( dif(f(X103, Y103), f(b, c)), X103 = b, ( Y103 = c -> write(eq) ; write(neq) ), nl )),
    v(( dif(X104, a), findall(X104, ( X104 = a ; X104 = b ), L104), p(L104), nl )), v(( dif(X105, a), X105 \= a, \+ X105 = a, memberchk(X105, [a, b]), p(X105), nl )), v(( dif(X106, a), copy_term(X106, Y106), Y106 = a )), v(( dif(X107, a), findall(X107, true, [Y107]), Y107 = a )),
    v(( dif([X108|T108], [1, 2]), X108 = 1, T108 = [Y108], ( Y108 = 2 -> write(eq) ; write(neq) ), nl )), v(( dif(X109, Y109), dif(Y109, Z109), X109 = 1, Z109 = 3, member(Y109, [1, 3, 2]), p(Y109), nl )).
part(3) :-
    %% when/2
    e(when(_, true)), e(when(foo, true)), e(when(nonvar(_), 3)), e(when(( nonvar(_), 1 ), true)), v(( when(?=(a, b), ( write(x), nl )) )), v(( when(( nonvar(X110) ; ground(Y110) ), ( p(w(X110, Y110)), nl )), Y110 = f(Z110), Z110 = 3, X110 = 4 )),
    v(( when(( nonvar(X111), ground(Y111) ), ( write(now), nl )), Y111 = 1, write(half), nl, X111 = 1 )), v(( when(?=(X112, Y112), ( ( X112 == Y112 -> write(eq) ; write(neq) ), nl )), X112 = f(Z112), Y112 = f(W112), write(wait), nl, Z112 = W112 )),
    v(( when(ground(X113+Y113), ( Z113 is X113+Y113, p(Z113), nl )), X113 = 1, Y113 = 2 )), v(( when(nonvar(X114), ( write(first), nl )), when(nonvar(X114), ( write(then), nl )), X114 = 1 )),
    %% as goals
    e(copy_term(_, _, _)), e(copy_term(f(X120, X120, a), _, _)), v(( freeze(X121, true), dif(X121, a), copy_term(X121, Y121, G121), p(Y121-G121), nl )), v(( dif(f(X122, Y122), f(b, c)), copy_term(X122-Y122, Z122, G122), p(Z122-G122), nl )),
    v(( when(( nonvar(X123) ; ground(Y123) ), true), copy_term(X123-Y123, Z123, G123), p(Z123-G123), nl )), v(( when(( nonvar(X124), ( nonvar(Y124) ; ?=(X124, Y124) ) ), foo), copy_term(X124-Y124, Z124, G124), p(Z124-G124), nl )),
    v(( put_attr(X125, zork, 1), copy_term([X125], Z125, G125), p(Z125-G125), nl, attvar(X125) )), v(( dom(X126, [a, b]), copy_term(X126, Z126, G126), p(Z126-G126), nl, maplist(call, G126), dl(Z126) )),
    %% a small solver
    v(( dom(X130, [a, b]), X130 = c )), v(( dom(X131, [a, b]), dom(X131, [a, c]), p(X131), nl )), v(( dom(X132, [a, b, c]), dom(X132, [a, c]), dl(X132) )), v(( dom(X133, [a, b, c]), dom(Y133, [c, d]), X133 = Y133, p(f(X133, Y133)), nl )), v(( dom(X134, [a, b]), dom(Y134, [c, d]), X134 = Y134 )),
    %% what a goal leaves
    v(( call_residue_vars(( freeze(X140, true), freeze(_, true) ), Vs140), length(Vs140, N140), p(N140), nl, X140 = 1 )), v(( call_residue_vars(( freeze(X141, true), X141 = 1 ), Vs141), p(Vs141), nl )), v(( l(_, 0), call_residue_vars(true, Vs142), p(Vs142), nl )),
    %% written
    v(( l(X150, f('A b')), with_output_to(codes(C150), write_term(X150, [quoted(true), attributes(write)])), append(_, [0'{|T150], C150), format("{~s~n", [T150]) )), v(( l(X151, 1), freeze(X151, foo('X')), with_output_to(codes(C151), write_term(X151, [attributes(portray)])), append(_, [0'{|T151], C151), msort(T151, S151), length(S151, N151), ( N151 > 30 -> write(long) ; write(N151) ), nl )),
    many(20000).

%% ten thousand of them made, bound and thrown away beside three that stay
many(N) :-
    l(X, keep), freeze(Y, ( write(thawed), nl )), dif(Z, a), T = t(X, Y, Z),
    many(N, 0, S), p(S), nl, garbage_collect,
    arg(1, T, X1), atts(X1), ( arg(3, T, a) -> write(eq) ; write(neq) ), nl, arg(2, T, 1).
many(0, S, S) :- !.
many(N, S0, S) :- freeze(X, S1 is S0+X), dom(D, [1, 2, 3]), D \== X, X = 2, dom(D, [2]), N1 is N-1, many(N1, S1, S).
:- dynamic fact/1.
