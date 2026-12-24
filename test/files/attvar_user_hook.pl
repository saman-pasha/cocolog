%  A MODULE THAT HAS NO attr_unify_hook/2 HAS USER'S (5.3.1), by swipl and by cocolog, as a module looks in user for what
%  it has not got; and a second value written under one choice point many times, put back whole.
attr_unify_hook(A, V) :- write(user_hook(A, V)), nl.

many(0, _) :- !.
many(N, X) :- put_attr(X, m, N), N1 is N - 1, many(N1, X).
manys(0, _) :- !.
manys(N, T) :- setarg(1, T, N), N1 is N - 1, manys(N1, T).

main :-
    put_attr(X, nomod, foo), X = 3,
    put_attr(Y, nomod2, g(a)), put_attr(Y, nomod3, h), Y = z,
    put_attr(Z, m, first), T = f(first),
    (   ( true ; true ), get_attr(Z, m, V), print(V-T), nl,
        many(3000, Z), manys(3000, T), garbage_collect, get_attr(Z, m, V1), print(V1-T), nl,
        ( put_attr(Z, m, inner), setarg(1, T, inner), garbage_collect, fail ; get_attr(Z, m, V2), print(V2-T), nl ),
        fail
    ;   get_attr(Z, m, V3), print(V3-T), nl
    ).
