%% swipl 9.0.4's predicates on dicts, each in every mode it takes and with
%% its errors: is_dict/1,2, dict_pairs/3, dict_create/3, get_dict/3,5,
%% put_dict/3,4, del_dict/4, select_dict/3, :</2, >:</2, b_set_dict/3,
%% nb_set_dict/3, sort/4 by a key, must_be/2's dict; library(dicts); and a
%% dict as a term: unification, copies, findall/3, a global, a clause, the
%% standard order, callable/1.
%%
%% NOT HELD HERE: the order get_dict/3 gives an unbound key's answers in,
%% and `=..', whose arguments are swipl's by its atoms' handles: the
%% answers are sorted.
:- set_prolog_flag(double_quotes, codes).
:- use_module(library(dicts)).

q(G, T) :-
    \+ \+ ( numbervars(G, 0, _, [singletons(true)]), print(G), nl ),
    copy_term(G-T, G1-T1),
    catch(( findall(T1, call(G1), L0), msort(L0, L), E = L ), error(F, C), ( E = err(F, W), ctx(C, W) )),
    \+ \+ ( numbervars(E, 0, _, [singletons(true)]), write('    '), print(E), nl ).
ctx(C, -) :- var(C), !.
ctx(context(P, _), P).

main :- forall(clause(t(G, T), true), q(G, T)).

t(is_dict(x{a:1}), y).  t(is_dict(x{}), y).  t(is_dict(dict(x,1,a)), y).  t(is_dict(_), y).  t(is_dict([]), y).
t(is_dict(x{a:1}, T), T).  t(is_dict(_{a:1}, T), T).  t(is_dict(x{}, y), y).  t(is_dict(f(x), T), T).
t(dict_pairs(x{b:1,a:2}, T, P), T-P).  t(dict_pairs(x{}, T, P), T-P).
t(dict_pairs(D, x, [b-1,a-2]), D).  t(dict_pairs(D, T, [b-1,a-2]), D-T).  t(dict_pairs(D, x, []), D).
t(dict_pairs(D, x, y{a:1}), D).  t(dict_pairs(x{a:1}, y, _), y).  t(dict_pairs(x{a:1,b:2}, x, [b-X,a-Y]), X/Y).
t(dict_pairs(D, x, [a-1,b-2,a-3]), D).  t(dict_pairs(D, x, [b=1]), D).  t(dict_pairs(D, x, [a-1|_]), D).
t(dict_pairs(D, x, _), D).  t(dict_pairs(D, x, foo), D).  t(dict_pairs(D, x, [_-1]), D).
t(dict_pairs(D, x, ["a"-1]), D).  t(dict_pairs(D, x, [1.0-1]), D).  t(dict_pairs(D, x, [f(x)-1]), D).
t(dict_pairs(D, x, [72057594037927936-1]), D).  t(dict_pairs(foo, _, _), y).  t(dict_pairs(f(x), _, _), y).
t(dict_create(D, x, [a=1,b-2,c:3,d(4)]), D).  t(dict_create(D, x, [a=1,a-2]), D).  t(dict_create(D, x, y{a:1}), D).
t(dict_create(D, x, foo), D).  t(dict_create(D, x, _), D).  t(dict_create(D, x, [a]), D).  t(dict_create(D, x, [a=1|b]), D).
t(get_dict(a, x{a:1}, V), V).  t(get_dict(b, x{a:1}, V), V).  t(get_dict(a, x{a:1}, 2), y).
t(get_dict(K, x{b:1,a:2}, V), K-V).  t(get_dict(K, x{b:1,a:2}, 1), K).  t(get_dict(_, x{}, _), y).
t(get_dict("a", x{a:1}, V), V).  t(get_dict(f(x), x{a:1}, V), V).  t(get_dict(a, foo, V), V).
t(get_dict(a, _, V), V).  t(get_dict(a, [a=1], V), V).
t(get_dict(a, x{a:1,b:2}, V, D, new), V/D).  t(get_dict(c, x{a:1}, V, D, new), V/D).  t(get_dict(a, x{a:1,b:2}, 9, D, new), D).
t(get_dict(_, x{a:1}, V, D, new), V/D).  t(get_dict(a, foo, V, D, new), V/D).
t(put_dict(y{a:9,c:3}, x{a:1,b:2}, D), D).  t(put_dict([a=9,c-3,d(4),e:5], x{a:1,b:2}, D), D).  t(put_dict([], x{a:1}, D), D).
t(put_dict([a=9,a=8], x{a:1}, D), D).  t(put_dict(foo, x{}, D), D).  t(put_dict(_, x{}, D), D).  t(put_dict([a=1], foo, D), D).
t(put_dict([foo], x{}, D), D).
t(put_dict(a, x{a:1,b:2}, 9, D), D).  t(put_dict(c, x{a:1,b:2}, 9, D), D).  t(put_dict(0, x{a:1}, 9, D), D).
t(put_dict(_, x{}, 9, D), D).  t(put_dict(f(c), x{}, 9, D), D).  t(put_dict(c, foo, 9, D), D).  t(put_dict(c, _, 9, D), D).
t(del_dict(a, x{a:1,b:2}, V, D), V/D).  t(del_dict(c, x{a:1}, V, D), V/D).  t(del_dict(a, x{a:1}, 2, D), D).
t(del_dict(_, x{a:1}, V, D), V/D).  t(del_dict(a, foo, V, D), V/D).  t(del_dict("a", x{}, V, D), V/D).
t(select_dict(x{a:X}, x{a:1,b:2}, R), X/R).  t(select_dict(T{a:X}, x{a:1,b:2}, R), T/X/R).
t(select_dict(x{a:_,c:_}, x{a:1,b:2}, R), R).  t(select_dict(y{a:_}, x{a:1}, R), R).  t(select_dict(foo, x{}, R), R).
t((x{a:X} :< x{a:1,b:2}), X).  t((T{a:X} :< x{a:1,b:2}), T/X).  t((x{a:_,c:_} :< x{a:1}), y).  t((x{a:2} :< x{a:1}), y).
t((y{} :< x{a:1}), y).  t((x{} :< x{a:1}), y).  t((foo :< x{}), y).  t((x{} :< foo), y).  t((_ :< x{}), y).
t((x{a:Y,b:X} >:< x{a:1,c:3}), X/Y).  t((x{a:2} >:< x{a:1}), y).  t((x{} >:< y{}), y).  t((T{a:1} >:< y{b:1}), T).  t((foo >:< y{}), y).
t((D = x{a:1,b:2}, b_set_dict(a, D, 9)), D).  t((D = x{a:1}, ( b_set_dict(a, D, 9), fail ; true )), D).
t((D = x{a:1}, b_set_dict(c, D, 9)), D).  t(b_set_dict(_, x{a:1}, 9), y).  t(b_set_dict(a, foo, 9), y).
t((D = x{a:1}, ( nb_set_dict(a, D, f(_)), fail ; true )), D).  t(nb_set_dict(c, x{a:1}, 9), y).
t((D = x{a:1}, get_dict(a, D, V), b_set_dict(a, D, 2)), V/D).
t(sort(a, @>=, [r{a:1},r{a:3},r{a:2}], L), L).  t(sort([a,b], @=<, [r{a:r{b:2}},r{a:r{b:1}}], L), L).
t(sort(a, @>=, [r{b:3}], L), L).  t(sort(a, @<, [f(x)], L), L).
t(must_be(dict, x{}), y).  t(must_be(dict, foo), y).  t(must_be(dict, _), y).  t(is_of_type(dict, x{a:1}), y).
%% library(dicts)
t(dict_keys(x{b:1,a:2}, K), K).  t(dict_size(x{b:1,a:2}, N), N).  t(dict_size(foo, N), N).
t(dicts_same_tag([r{x:1},r{y:2}], T), T).  t(dicts_same_keys([r{x:1,y:2},r{y:2,x:3}], K), K).
t(dicts_to_same_keys([r{x:1},r{y:2}], dict_fill(null), L), L).
t(dicts_to_same_keys([r{x:1},r{y:2}], dict_no_fill, L), L).
t(dicts_join(x, [r{x:1,y:2},r{x:1,z:3},r{x:2,y:4}], L), L).
t(dicts_join(x, [r{x:1,y:1},r{x:2,y:4}], [r{x:1,z:2},r{x:3,z:4}], L), L).
t(dicts_slice([x,q], [r{x:1,y:1},r{x:2,y:4,q:3}], L), L).
t(dicts_to_compounds([_{x:1},_{x:2,y:3}], [x,y], dict_fill(null), C), C).
t(dicts_to_compounds(D, [x,y], dict_fill(null), [point(1,1),point(2,4)]), D).
%% a dict is a term
t((x{a:X} = x{a:1}), X).  t((x{a:1,b:2} = x{b:X,a:Y}), X/Y).  t((x{a:1} = x{a:_,b:2}), y).  t((T{a:1} = x{a:1}), T).  t((x{a:1} = y{a:1}), y).
t((x{a:1,b:2} == x{b:2,a:1}), y).  t((_{a:1} == _{a:1}), y).  t((_{a:_} =@= _{a:_}), y).  t((x{a:1} \= x{b:1}), y).
t(copy_term(X{a:Y,b:Y}, C), C-X-Y).  t(term_variables(X{a:Y,b:X}, Vs), Vs-Y).  t(ground(x{a:_}), y).
t(findall(D, member(D, [x{a:1},_{b:_}]), L), L).
t((nb_setval(dk, x{a:f(X),b:X}), nb_getval(dk, V)), V).
t((assertz(df(x{b:2,a:1})), df(x{a:X,b:Y})), X/Y).  t((assertz(dg(_{a:X}, X)), dg(D, 1)), D).
t(compound(x{a:1}), y).  t(callable(x{a:1}), y).  t(atom(x{}), y).  t(call(x{a:1}), y).  t(assertz(x{a:1}), y).  t(assertz((dh :- x{a:1})), y).
t(functor(x{a:1,b:2}, _, N), N).  t(compound_name_arity(x{}, _, N), N).
t((x{a:1} =.. [F|_], E =.. [F, t, 1, a], is_dict(E)), E).  t((x{a:1} =.. [F|_], E =.. [F, t, 1], is_dict(E)), E).
t(sort([x{b:1},x{a:1},y{},x{},x{a:0},f(x),g(x,1,a),[],1], L), L).
t(compare(O, x{a:1}, x{b:0}), O).  t(compare(O, x{a:1,b:1}, x{c:1}), O).  t(compare(O, a{a:9}, b{a:1}), O).

:- dynamic df/1, dg/2.
:- initialization(main).
