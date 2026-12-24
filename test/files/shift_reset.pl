%  Delimited continuations (cocolog 5.1.0): reset/3, shift/1, shift_for_copy/1 and
%  call_continuation/1. A continuation is written nowhere here, as each system has its own.
%  Run by BOTH SWI-Prolog and cocolog, output compared byte for byte.
show(C) :- ( C == 0 -> write(done) ; callable(C) -> write(more) ; write(C) ).
p(T) :- \+ \+ ( numbervars(T, 0, _), print(T) ).
r(G) :- reset(G, Ball, C), p(Ball), write(' '), show(C), nl.

one :- shift(one), write(after), nl.
two(X) :- shift(ask(X)), write(got(X)), nl, shift(ask(Y)), write(also(X, Y)), nl.

%% a choice before the shift, a cut after it, a choice after it
pick :- member(X, [1, 2, 3]), shift(b(X)), write(x(X)), nl, X >= 2, !, write(done(X)), nl.
pick :- write(second), nl.
later :- shift(go), member(X, [1, 2, 3]), write(X), nl, X >= 2, !.
ite(X) :- ( shift(t(X)), X > 5 -> write(big) ; write(small) ), nl.

%% a catch around the shift is there again
guarded(X) :- catch(( shift(g(X)), X > 0, throw(oops) ), oops, ( write(inner), nl )).
unguarded(X) :- catch(true, _, true), shift(g(X)), X > 0, throw(oops).

%% effect handlers: a state, an iterator, a generator of several answers
incr :- shift(get(S)), S1 is S+1, shift(put(S1)).
count(0) :- !.
count(N) :- incr, N1 is N-1, count(N1).
state(G, S0, S) :- reset(G, B, C), ( C == 0 -> S = S0 ; B = get(S0) -> state(C, S0, S) ; B = put(S1) -> state(C, S1, S) ).
from(L) :- member(X, L), shift(yield(X)), fail.
from(_).
tree(nil).
tree(t(L, X, R)) :- tree(L), shift(yield(X)), tree(R).
collect(G, L) :- reset(G, B, C), ( C == 0 -> L = [] ; B = yield(X) -> L = [X|T], collect(C, T) ).
choose(X, L) :- shift(choose(X, L)).
pairs(A-B) :- choose(A, [1, 2]), choose(B, [x, y]).
allof(G, T, L) :- copy_term(G-T, G1-T1), run(G1, T1, L).
run(G, T, L) :- reset(G, B, C), ( C == 0 -> L = [T] ; B = choose(X, Xs), findall(Ls, ( member(X, Xs), run(C, T, Ls) ), Lss), append(Lss, L) ).

e(G) :- catch(( G -> true ; write(no), nl ), E, ( E = error(F, Ctx) -> p(F), write(' '), ( nonvar(Ctx), Ctx = context(P, M) -> p(P-M) ; true ), nl ; p(E), nl )).

main :-
    r(true), r(one), r(shift(x)), r(( one, one )), e(r(fail)),
    reset(one, B1, C1), print(B1), nl, call(C1),
    reset(two(1), B2, C2), print(B2), nl, reset(C2, ask(Z), C3), p(Z), nl, Z = z, call(C3),
    ( reset(pick, B4, C4), print(B4), nl, ( C4 == 0 -> true ; call(C4) ), B4 = b(3) -> true ; write(nomore), nl ),
    reset(later, _, C5), forall(call(C5), ( write(answer), nl )),
    forall(member(V, [7, 3]), ( reset(ite(X6), _, C6), X6 = V, ( C6 == 0 -> write(shown), nl ; call(C6) ) )),
    %% a continuation is called more than once
    reset(ite(X8), _, C8), X8 = 9, call(C8), call(C8),
    reset(guarded(X9), g(_), C9), X9 = 1, e(call(C9)),
    reset(unguarded(X10), g(_), C10), X10 = 1, e(call(C10)),
    state(count(5), 10, S11), print(S11), nl,
    collect(from([a, b]), L12), print(L12), nl,
    collect(tree(t(t(nil, 1, nil), 2, t(nil, 3, nil))), L13), print(L13), nl,
    allof(pairs(P), P, L14), print(L14), nl,
    %% the nearest reset/3 whose ball unifies
    reset(reset(shift(outer), inner, In), Out, C15), print(Out), nl, ( var(In) -> write(open) ; true ), nl, call(C15), print(In), nl,
    reset(( reset(shift(inner), inner, I2), show(I2), nl ), B16, C16), ( var(B16) -> write(none) ; true ), show(C16), nl,
    reset(shift_for_copy(k), B17, C17), print(B17), nl, call(C17),
    %% none, and a builtin's search between
    e(shift(nobody)), e(reset(findall(X18, ( member(X18, [1, 2]), shift(y(X18)) ), _), _, _)), e(reset(shift(a), b, _)),
    e(reset(_, _, _)), e(reset(3, _, _)), e(call_continuation([])),
    %% a continuation holds what the goal had, and no more than that
    reset(( X19 = f(Y19), shift(v), print(X19), nl ), v, C19), Y19 = 1, call(C19),
    reset(( nb_setval(k, 1), shift(w), nb_getval(k, V20), print(V20), nl ), w, C20), nb_setval(k, 2), call(C20),
    reset(deep(2000, N21), up, C21), call(C21), print(N21), nl.

deep(0, 0) :- !, shift(up).
deep(N, M) :- N1 is N-1, deep(N1, M1), M is M1+1.
