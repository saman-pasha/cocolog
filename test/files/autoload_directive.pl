%% autoload/1,2, as directives and as goals (cocolog 5.4.0), held to swipl 9.0.4. Run by
%% test/files.pl beside swipl, the two outputs compared byte for byte.
%%
%% The file named is read at the first call that nothing defines, not where the directive
%% stands: what it writes as it is read comes after what the program wrote before the call.
%% Through 5.3.1 cocolog took the directive and loaded nothing, so the call was an unknown
%% procedure, and autoload/1,2 as goals were unknown themselves. (swipl's own as a goal, where no
%% file is being read, stops at an instantiation error of its bookkeeping's: only what it refuses
%% before that is here.) `user:library(lists)' in any load is here too.

w(F, Lines) :- open(F, write, S), forall(member(L, Lines), ( write(S, L), nl(S) )), close(S).

q(G) :- catch((G -> R = yes ; R = no), E, ( E = error(F, _) -> R = ex(F) ; R = ball(E) )), \+ \+ ( numbervars(G-R, 0, _), print(G-R), nl ).

%% a file with a directive of each, and a file it names that names another
t_file :-
    w('one.pl', [ ':- module(one, [one/1]).', ':- autoload(two, [two/1]).', ':- write(reading_one), nl.', 'one(X) :- two(Y), X is Y + 1.' ]),
    w('two.pl', [ ':- module(two, [two/1]).', ':- write(reading_two), nl.', 'two(41).' ]),
    w('prog.pl', [ ':- module(prog, [prog/1]).', ':- autoload(one).', ':- write(read_prog), nl.', 'prog(X) :- write(before), nl, one(X).' ]),
    consult(prog), write(consulted), nl,
    q(prog(_)), q(prog(_)).

%% ...one with a list of predicates; the program's own definition of a name the file has too
t_list :-
    w('three.pl', [ ':- module(three, [three/1, mine/1]).', ':- write(reading_three), nl.', 'three(3).', 'mine(three).' ]),
    w('prog2.pl', [ ':- module(prog2, [prog2/1, mine/1]).', ':- autoload(three, [three/1]).', 'mine(prog2).', 'prog2(X) :- three(X).' ]),
    consult(prog2), q(mine(_)), q(prog2(_)).

%% inside a search, and under a catch; the file named by a path, beside the file that names it
t_search :-
    make_directory(sub),
    w('sub/five.pl', [ ':- module(five, [five/1]).', 'five(5).', 'five(55).' ]),
    w('sub/six.pl', [ ':- module(six, [six/1]).', 'six(6).' ]),
    w('sub/search.pl', [ ':- module(search, [fives/1, sixes/0]).', ':- autoload(five, [five/1]).', ':- autoload(''six.pl'').',
                           'fives(L) :- findall(X, five(X), L).', 'sixes :- forall(six(X), integer(X)).' ]),
    consult('sub/search'),
    q(fives(_)), q(sixes).

%% a library, with a module's name on it and without
t_library :-
    w('libs.pl', [ ':- module(libs, [both/2]).', ':- autoload(library(gensym), [gensym/2, reset_gensym/1]).', ':- autoload(library(option)).',
                   'both(X, Y) :- gensym(ad_, X), option(a(Y), [a(1)]).' ]),
    w('libs2.pl', [ ':- module(libs2, [two_of/1]).', ':- autoload(library(lists), [append/3, nextto//1, last/2]).', 'two_of(X) :- last([1, 2], X).' ]),
    consult(libs), q(both(_, _)), consult(libs2), q(two_of(_)),
    q(use_module(user:library(lists))), q(ensure_loaded(user:library(pairs))), q(use_module(user:library(lists), [append/3])),
    q(use_module(user:one)), q(use_module(user:nope)), q(use_module(user:[library(lists), one])).

%% a file that says one and nothing else is a source file
t_source :-
    w('only.pl', [ ':- autoload(library(lists)).' ]),
    consult(only), absolute_file_name(only, F, [file_type(prolog), access(read)]),
    ( source_file(F) -> write(source) ; write(none) ), nl.

t_errors :-
    q(autoload(_)), q(autoload(3)), q(autoload(1.5)), q(autoload([library(lists)])), q(autoload(a/b)), q(autoload(f(a, b))),
    q(autoload(user:_)), q(autoload(_, [a/1])), q(autoload(3, [a/1])),
    q(autoload(library(lists), foo)), q(autoload(library(lists), [foo|_])), q(autoload(library(lists), [foo/1|a])), q(autoload(library(lists), _)),
    q(autoload(library(lists), [3])), q(autoload(library(lists), [foo])), q(autoload(library(lists), [_])), q(autoload(library(lists), [lists:3])).

main :- t_source, t_file, t_list, t_search, t_library, t_errors.
