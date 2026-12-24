%% A dict and a dot as swipl 9.0.4 writes them: keys in the standard order
%% whatever order they were written in, a value to 999 after a `:' that
%% takes a space before a symbol character and an opening parenthesis, a
%% tag as it is; ignore_ops, spacing(next_argument), max_depth, portray,
%% numbervars; portray_clause/1 and listing/1, a long one a key a line; and
%% that what writeq/1 writes reads back.
:- set_prolog_flag(double_quotes, codes).

v({b}). v((a:-b)). v('B'). v([]). v({}). v(-). v((*)). v(!). v(;). v(','). v('|'). v((a,b)).
v((a->b)). v(\+a). v(- - 1). v(1.5). v(-1.5). v([a|b]). v(f(x)). v('it''s'). v(''). v('$VAR'(1)).
v(a=b). v((:- a)). v(dynamic). v((dynamic a)). v(a:b). v((a|b)). v(x{b:1}). v('[]'). v('.'). v(?).

tag('A b'). tag([]). tag('[]'). tag(-). tag({}). tag(-1). tag(a+b). tag({x}). tag(f(x)). tag(y{b:2}). tag('$VAR'(1)).

w(T) :- writeq(T), sp, print(T), sp, write(T), sp, write_canonical(T), sp,
    write_term(T, [quoted(true), ignore_ops(true)]), sp,
    write_term(T, [quoted(true), spacing(next_argument)]), nl.
sp :- write('   ').

back(T) :- format(atom(A), '~q', [T]), term_to_atom(T2, A), ( T2 =@= T -> true ; writeq(not_back(T)), nl ).

main :-
    forall(v(V), ( dict_create(D, x, [a=V, 'B c'=V, 3=V, (+)=V]), w(D), back(D) )),
    forall(tag(T), ( dict_create(D, T, [a=1]), w(D), w(- D), w(p:D) )),
    dict_create(K, x, ['é'=1, []=3, {}=4, '[]'=5, '\n'=6, (!)=7, (;)=8, (',')=9, ('|')=10, ('.')=11, 'A'=12, a=13, (is)=16, 10=17, -3=18, 9=19]),
    w(K), back(K),
    w(x{}:-y{}), w((a:-x{b:1})), w(1-x{}), w((dynamic x{})), w(x{} is y{}), w([x{a:1}|y{}]), w(f(x{a:1},x{})),
    ( D1 = x{a:f(g(h(i))),b:y{c:z{d:1}}}, member(N, [1,2,3,4]), write_term(D1, [max_depth(N)]), nl, fail ; true ),
    write_term([x{a:1},x{b:2},x{c:3},x{d:3}], [max_depth(3)]), nl,
    write_term(x{a:'$VAR'(3),b:'$VAR'(x)}, [quoted(true),numbervars(true)]), nl,
    format("~t~w~20||~n", [x{a:1}]),
    %% the dot, made of its parts
    forall(member(L-R, [a-b, 1-2, a-1, "s"-b, f(x)-g(y), [a]-[b], (a+b)-c, a-(b+c), (-)-a, a-(-), 'A'-b, {x}-{y}, -1 - b, a - -1, (-a)-b, x{a:1}-b, '.'-b]),
           ( dot(L, R, T), writeq(T), sp, writeq(-T), sp, writeq(T+1), sp, writeq(f(T,[T])), nl, back(T) )),
    dot(a, b, T1), dot(T1, c, T2), dot(a, T1, T3), writeq(T2), sp, writeq(T3), sp, writeq((T1:-T2)), nl,
    writeq('.'), sp, writeq(['.']), sp, writeq(- '.'), sp, writeq(('.')=a), nl,
    portray_clause(x{b:X,a:X,c:_}), portray_clause((foo(_{a:X},Y) :- bar(x{k:X,l:"s"}), Y = 1)),
    findall(I-V, ( between(1, 12, I), atom_concat(value_, I, V) ), Ps), dict_pairs(Big, big, Ps),
    portray_clause(Big), portray_clause((foo :- bar(Big), baz(x{k:Big}))),
    listing(cl/1).

dot(A, B, X) :- term_to_atom(D, 'p.q'), compound_name_arity(D, N, 2), compound_name_arguments(X, N, [A, B]).

cl(_{zebra:1, apple:2, mango:A}) :- cl(A).
cl(x{a:"text"}).
cl(_{}).

:- initialization(main).
