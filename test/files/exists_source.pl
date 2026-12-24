%  exists_source/1,2 and a load by the program's own search paths, as swipl
%  9.0.4 has them (cocolog 4.5.0).
%  Run by BOTH SWI-Prolog and cocolog, output compared byte for byte.
%
%  exists_source(S) holds where a load of S would find something: a library
%  by whatever cocolog keeps it in, a file as a load looks for it, an alias of
%  file_search_path/2. A qualified spec is none, as in swipl. A load looks
%  through the same paths, one alias through another, and a directory the
%  program gives `library' among them. Through 4.4.0 the predicate was an
%  unknown procedure and a load knew no alias but library, and of that only
%  cocolog's own directories.
%
%  Not compared: the path of a library with no file of its own (compiled in),
%  which cocolog gives as the spec, library(lists).
:- multifile user:file_search_path/2.
:- dynamic   user:file_search_path/2.
user:file_search_path(es_app, es_dir).
user:file_search_path(es_deep, es_app(sub)).
user:file_search_path(library, es_dir/lib).

mk(F, T) :- open(F, write, S), format(S, "~w", [T]), close(S).
md(D) :- ( exists_directory(D) -> true ; make_directory(D) ).
setup :- md(es_dir), md('es_dir/sub'), md('es_dir/lib'), md('es_dir/adir'), md('es_dir/bdir.pl'),
    mk('es_a.pl', 'a(1).\n'), mk('es_noext', 'n(1).\n'), mk('es_b.prolog', 'b(1).\n'),
    mk('es_c.txt', 'c'), mk('es_dir/mod.pl', ':- module(es_mod, [es_m/1]).\nes_m(1).\n'),
    mk('es_dir/sub/low.pl', ':- module(es_low, [es_l/1]).\nes_l(2).\n'),
    mk('es_dir/lib/es_lib.pl', ':- module(es_lib, [es_p/1]).\nes_p(3).\n'),
    mk('es_dir/inc.pl', 'es_i(4).\n'), mk('es_dir/two.pl', 'es_t(5).\n').
:- setup.

:- if(exists_source(library(lists))).
c(1, there).
:- else.
c(1, none).
:- endif.
:- if(exists_source(library(es_nope))).
c(2, there).
:- else.
c(2, none).
:- endif.
:- if(\+ exists_source(library(es_nope))).
c(3, none).
:- endif.
:- if(exists_source(library(es_lib))).
c(4, there).
:- endif.
:- use_module(es_app(mod)).
:- use_module(es_deep(low)).
:- use_module(library(es_lib)).
:- include(es_app(inc)).

s(S) :- copy_term(S, C), numbervars(C, 0, _), print(C), write(': '),
    catch(( exists_source(S) -> write(yes) ; write(no) ), error(E, Ctx), ( print(E), ctx(Ctx) )), nl.
ctx(C) :- ( nonvar(C), C = context(P, _), nonvar(P) -> write(' in '), print(P) ; true ).
p(S) :- writeq(S), write(' -> '),
    ( exists_source(S, P) -> ( atom(P) -> file_base_name(P, B), print(B), ( is_absolute_file_name(P) -> write(' absolute') ; true ) ; write(no_atom) ) ; write(no) ), nl.

main :-
    forall(c(N, W), ( print(N-W), nl )),
    forall(member(L, [lists, apply, error, assoc, pairs, ordsets, yall, aggregate, ugraphs, dcg/basics, dcg/high_order, sort, random, readutil, process, thread, listing, files, es_nope, lists/es_nope, 'lists', 12, .., '.', '', library(lists), user:lists]), s(library(L))),
    forall(member(S, [es_a, 'es_a.pl', './es_a', es_noext, es_b, 'es_b.prolog', es_c, 'es_c.txt', es_dir, 'es_dir/', es_dir/mod, 'es_dir/mod', es_mod, 'es_dir/adir', 'es_dir/bdir', '', [], [a], [es_a], a+b, 12, 1.5, user:es_a, user:library(lists), _:es_a, library(_), library(a/_), _, foo(bar), foo(a, b), es_app(mod), es_app(nope), es_deep(low), library(es_lib)]), s(S)),
    forall(member(S2, [es_a, 'es_a.pl', es_noext, es_b, es_app(mod), es_deep(low), library(es_lib), library(assoc), library(sort), es_nope]), p(S2)),
    ( es_m(X1), es_l(X2), es_p(X3), es_i(X4) -> print([X1, X2, X3, X4]) ; true ), nl,
    catch(use_module(es_app(nope)), error(E1, _), ( print(E1), nl )),
    catch(consult(es_app(nope)), error(E2, _), ( print(E2), nl )),
    load_files(es_app(nope), [if(exists)]), consult(es_app(two)), consult([es_app(two)]), ensure_loaded(es_app(two)), [es_app(two)],
    findall(I, es_t(I), Is), print(Is), nl.
