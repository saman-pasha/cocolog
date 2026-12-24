%% swipl 9.0.4's dicts as its reader reads them: Tag{Key:Value, ...} with
%% no layout before the brace, a key an atom or an integer of 57 bits, given
%% once, a value to 1200 ending at its comma; the errors of what is none,
%% each with its place; and the dot of functional notation, 100 yfx, as an
%% operator. A dict is printed as d(Tag, Pairs), its pairs in the standard
%% order, and a dot as dot(Left, Right): how the two are held is each
%% system's own.
%%
%% NOT HELD HERE: `{|', swipl's quasi quotation; an integer past 64 bits.
:- set_prolog_flag(double_quotes, codes).

texts([ '_{a:1}', '_{}', 'x{}', 'x{ }', 'x{b:2,a:1}', 'X{a:X}', '_X{a:_X,b:_Y}',
        'x{ a : 1 , b : 2 }', 'x{/*c*/a:1}', 'x{%c\na:1}', '\'A b\'{a:1}',
        'dynamic{a:1}', 'is{a:1}', '-{a:1}', '-{}', '- {}', '- {a:1}', '\'!\'{a:1}',
        'x{\'a b\':1}', 'x{[]:1,{}:2,\'[]\':3}', 'x{!:1,;:2,+ :3,is:4}',
        'x{1:1,-5:2,a:3,0x10:4,0\'a:5}', 'x{72057594037927935:a}', 'x{-72057594037927936:a}',
        'x{72057594037927936:a}', 'x{-72057594037927937:a}', 'x{1.0:a}', 'x{1r3:a}',
        'x{a:b:c}', 'x{a:(b,c)}', 'x{a:b:-c}', 'x{a:X=Y}', 'x{a:b|c}', 'x{a:1;b:2}',
        'x{a: -1}', 'x{a: -}', 'x{a: :}', 'x{a:_{b:_{c:1}}}', 'f(x{a:1},[y{}])',
        '-x{a:1}', 'x{a:1}+y{b:2}', 'a:x{b:1}', '{x{a:1}}', 'a={a:1}', 'a=b{a:1}',
        'a-->{b}', 'a-->b,{c}', '$ x{a:1}', 'x{a:1}, y', '{}(x)', '{a:1}',
        %% what is no dict
        'x {a:1}', '_ {a:1}', 'x{a:1,a:2}', 'x{b:1,a:2,b:3,a:4}', 'x{1:a,1:b}',
        'x{\'B c\':1,\'B c\':2}', 'x{a:1,}', 'x{,a:1}', 'x{a}', 'x{a,b}', 'x{a:1,b}',
        'x{a-1}', 'x{A:1}', 'x{"a":1}', 'x{f(x):1}', 'x{- 1:a}', 'x{-a:b}', 'x{(a):1}',
        'x{a:-1}', 'x{a::}', 'x{+:b}', 'x{a:}', 'x{a:1 b:2}', 'x{a:1)', 'x{a:1]', 'x{a:1',
        'x{', 'x{a', 'x{a:', 'x{a:1,', 'x{a:1. }', 'x{a: a= }', 'x{a: a:-b:-c}', 'x{a:(b}',
        'x{a:1,b:_{c:1,c:2}}', 'x{a:1}{b:2}', 'x{a:1}(b)', 'x{a:1}[b]', 'f(x){a:1}',
        '(x){a:1}', '"abc"{a:1}', '1{a:1}', '[]{a:1}', '{}{a:1}', '!{a:1}', ';{a:1}',
        '\\+{a}', '-{a}', 'a-->b{c}',
        %% the dot
        'X.a', 'X.Y', 'x.y', 'X.a.b', 'X .a', 'X. a', 'X.a.', 'X.\ny', 'x.%c', 'X.put(a,1)',
        'X.put(_{a:1}).a', 'x{a:1}.a', 'x{a:1}.b{c:2}', '1.e', '127.0.0.1', 'f(x).y', '[a].y',
        '{a}.y', '(X).y', 'X.1', 'X.\'A\'', 'X.[a]', 'X.(a)', 'X.{a}', 'X.a(1)', 'X.f()',
        '-X.a', '$a.b', 'X.a+1', 'a.b:c', 'a:b.c', 'X.a = Y.b', '[a|b.c]', 'f(X.a, Y)',
        'X.-', 'X.+a', 'a..b', 'a \'.\' b', 'a.b(c){d:1}', '.' ]).

main :- texts(L), forall(member(T, L), t(T)), current_op(P, Ty, '.'), print(P-Ty), nl.

t(T) :-
    catch(( term_to_atom(X, T), shape(X, E) ), error(F, C), ( E = err(F, W), where(C, W) )),
    \+ \+ ( numbervars(E, 0, _), print(T), write(' => '), print(E), nl ).

where(string(_, P), P) :- !.
where(_, none).

shape(X, Y) :- var(X), !, Y = X.
shape(X, d(T, Ps)) :- is_dict(X), !,
    dict_pairs(X, T0, Ps0), shape(T0, T), maplist(shape, Ps0, Ps).
shape(X, X) :- atomic(X), !.
shape(X, dot(A, B)) :- dot(X, A0, B0), !, shape(A0, A), shape(B0, B).
shape(X, Y) :- compound_name_arguments(X, N, As0), maplist(shape, As0, As),
    compound_name_arguments(Y, N, As).

%% a dot, by a text's own
dot(X, A, B) :-
    X \= [_|_], term_to_atom(D, 'p.q'), compound_name_arity(D, N, 2),
    compound_name_arguments(X, N, [A, B]).

:- initialization(main).
