%% The recorded database (5.3.0): recorda/2,3, recordz/2,3, recorded/2,3, erase/1, instance/2 and
%% current_key/1, run by swipl and by cocolog. A reference is each system's own, so it is
%% shown as `ref', and the keys an unbound one walks come in each system's order, so they
%% are sorted. Not here, because it is not the same: a walk of recorded/2 whose body adds to the key
%% ends in cocolog and goes on in swipl (COMPAT.md).
:- set_prolog_flag(double_quotes, string).

t(G) :- s(G, L), w(L).
o(G) :- s(G, L0), msort(L0, L), w(L).

s(G, L) :- catch(( findall(G, G, L0), shown(L0, L) ), error(E, C), ( who(C, W), L = [E, W] )).

who(C, W) :- ( nonvar(C), C = context(P, _), nonvar(P) -> W = P ; W = none ).

w(L) :- ( L == [] -> write(no) ; \+ \+ ( numbervars(L, 0, _), print(L) ) ), nl.

shown(X, Y) :-
    (   var(X) -> Y = X
    ;   blob(X, T), T \== text, T \== reserved_symbol -> Y = ref
    ;   compound(X), X = '$record'(_) -> Y = ref
    ;   X = [H|R] -> Y = [H1|R1], shown(H, H1), shown(R, R1)
    ;   compound(X), compound_name_arity(X, _, N), N > 0
    ->  compound_name_arguments(X, F, As), shown(As, Bs), compound_name_arguments(Y, F, Bs)
    ;   Y = X
    ).

put :-
    t(recordz(k, a, _)), t(recordz(k, f(X, X, _), _)), t(recorda(k, first)), t(recordz(k, "str")),
    t(recorded(k, _)), t(recorded(k, _, _)), t(recorded(k, f(1, _, 2))), t(recorded(nokey, _)).

keys :-
    t(recordz(f(1, 2), a)), t(recordz(f(b, c), b)), t(recorded(f(_, _), _)), t(recorded(f(z, y), _)), t(recorded(f, _)),
    t(recordz(5, five)), t(recorded(5, _)), t(recordz(-3, neg)), t(recorded(-3, _)), t(recordz([], nil)), t(recorded([], _)),
    t(recordz([a], list)), t(recorded([_], _)), t(recorded([b|c], _)), t(recordz(1.5, x)), t(recordz("s", x)), t(recordz(_, x)), t(recordz(_, _)),
    t(recorded(1.5, _)), t(recorded("s", _)), o(recorded(_, _)), o(recorded(_, a)), o(current_key(_)), o(recorded(_, _, _)),
    t(current_key(k)), t(current_key(f(_, _))), t(current_key(nokey)), t(current_key(1.5)),
    t(recordz(foo:k, x)), t(recorded(foo:k, _)), t(recorded(bar:k, _)), t(recorded(m:k, a)).

refs :-
    t(( recorded(k, first, R), erase(R) )), t(recorded(k, _)), t(( recordz(m, 1, R1), instance(R1, _) )),
    t(( recordz(m, 2, R2), erase(R2), instance(R2, _) )), t(( recordz(m, 2, R3), erase(R3), erase(R3) )),
    t(erase(_)), t(erase(foo)), t(erase(1)), t(instance(foo, _)), t(instance(_, _)), t(recorded(m, _)), t(recordz(k, _)), t(recorded(k, _)),
    t(recorda(k, z, bound)), t(recordz(k, z, bound)), t(recorded(k, _, foo)), t(( recorded(k, _, Ra), recorded(_, _, Ra) )),
    t(( recorded(k, a, Rb), recorded(m, _, Rb) )), t(( recorded(k, a, Rc), recorded(K, T, Rc), K == k, T == a )).

queue :-
    t(( recordz(q, 1), recordz(q, 2), recordz(q, 3) )), t(( recorda(q, a), recorda(q, b) )), t(recorded(q, _)),
    t(( recorded(q, N, R), integer(N), erase(R) )), t(recorded(q, _)), t(forall(recorded(q, _, R1), erase(R1))), t(recorded(q, _)), t(current_key(q)).

%% the attributes of its variables stand with a term
attributes :-
    put_attr(V, foo, bar(W)), recordz(att, V-W), recorded(att, X-Y, R), get_attr(X, foo, A), w([A, Y]),
    ( A = bar(Z), Z == Y -> w([same]) ; w([other]) ), instance(R, X1-_), ( attvar(X1) -> w([attvar]) ; w([plain]) ),
    ( attvar(V) -> w([still]) ; w([gone]) ).

main :- put, keys, refs, queue, attributes.
