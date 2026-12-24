%% cocolog -- library(gensym): a new atom of a base each time, a1, a2, a3.
%%
%%     gensym(+Base, -Atom)       Base and the next number
%%     reset_gensym(+Base)        the count of Base from 1 again
%%     reset_gensym               ... and of every base
%%
%% swipl 9.0.4's (4.10.0), the counts flag/3's: the process's, one for every thread and
%% every green task, so no two of them are given one atom. swipl's keeps the bases it has
%% counted for as records; here they are the flags themselves.
%%
%%     tutorials/library/63-small-libraries.pl
:- module(gensym, [reset_gensym/0, reset_gensym/1, gensym/2]).

:- set_prolog_flag(generate_debug_info, false).

gensym(Base, Atom) :-
    atom_concat('$gs_', Base, Key),
    flag(Key, Old, Old + 1),
    New is Old + 1,
    atom_concat(Base, New, Atom).

reset_gensym :-
    forall(( current_flag(Key), atom(Key), sub_atom(Key, 0, _, _, '$gs_') ), set_flag(Key, 0)).

reset_gensym(Base) :-
    atom_concat('$gs_', Base, Key),
    set_flag(Key, 0).
