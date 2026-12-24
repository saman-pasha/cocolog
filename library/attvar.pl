%% cocolog -- library(attvar): goals that wait for a variable, over attributed variables.
%%
%%     freeze(X, G)                 G when X is bound; at once where it is
%%     frozen(T, G)                 the goals that wait on the variables of T, a conjunction
%%     copy_term(T, C, Gs)          C a copy of T without attributes, Gs the goals that give it them
%%     call_residue_vars(G, Vs)     G, and Vs the variables it left with attributes
%%     '$wakeup'(List)              the engine's: the hooks of the variables just bound
%%     portray_attvar(X)            write_term/2's attributes(portray)
%%     '$residual_goals'(T, Gs)     the toplevel's: what waits on the variables of T, a list
%%
%% An attributed variable is an unbound one with values under names: put_attr/3, get_attr/3,
%% del_attr/2, attvar/1, term_attvars/2 are built in. When one is bound, each of its values'
%% modules is asked: Name:attr_unify_hook(Value, Bound), before the next goal. A module may
%% say what its values mean as goals, Name:attribute_goals//1, for copy_term/3 and the toplevel.
%%
%% dif/2 and when/2 are swipl's own files, lib/swipl/dif.pl and lib/swipl/when.pl.
%%
%% swipl 9.0.4's boot/attvar.pl (5.2.0). What is not swipl's (COMPAT.md): no attribute goes
%% into a clause, as none does in swipl, and so none into the knowledge base but a record's
%% (library(recorded)). A thread, a green task and a channel carry them (5.3.0).
%%
%%     tutorials/library/66-attributed-variables.pl
/*  Part of SWI-Prolog

    Author:        Jan Wielemaker
    E-mail:        J.Wielemaker@vu.nl
    WWW:           http://www.swi-prolog.org
    Copyright (c)  2002-2023, University of Amsterdam
                              VU University Amsterdam
                              CWI, Amsterdam
                              SWI-Prolog Solutions b.v.
    All rights reserved.

    Redistribution and use in source and binary forms, with or without
    modification, are permitted provided that the following conditions
    are met:

    1. Redistributions of source code must retain the above copyright
       notice, this list of conditions and the following disclaimer.

    2. Redistributions in binary form must reproduce the above copyright
       notice, this list of conditions and the following disclaimer in
       the documentation and/or other materials provided with the
       distribution.

    THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS
    "AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT
    LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS
    FOR A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE
    COPYRIGHT OWNER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT,
    INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING,
    BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES;
    LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER
    CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT
    LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN
    ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE
    POSSIBILITY OF SUCH DAMAGE.
*/

:- module(attvar,
          [ freeze/2, frozen/2, copy_term/3, call_residue_vars/2,
            '$wakeup'/1, portray_attvar/1, '$att_show'/2, '$residual_goals'/2
          ]).

:- set_prolog_flag(generate_debug_info, false).

:- meta_predicate freeze(?, 0), call_residue_vars(0, -).

%% ---- the hooks of what was bound ---------------------------------------------------

'$wakeup'([]).
'$wakeup'(wakeup(Attribute, Value, Rest)) :-
    '$att_hooks'(Attribute, Value),
    '$wakeup'(Rest).

'$att_hooks'([], _).
'$att_hooks'(att(Module, AttVal, Rest), Value) :-
    '$att_uhook'(Module, AttVal, Value),
    '$att_hooks'(Rest, Value).

'$att_uhook'(freeze, Goal, Y) :- !,
    (   attvar(Y)
    ->  (   get_attr(Y, freeze, G2)
        ->  put_attr(Y, freeze, '$and'(G2, Goal))
        ;   put_attr(Y, freeze, Goal)
        )
    ;   '$att_unfreeze'(Goal)
    ).
'$att_uhook'(Module, AttVal, Value) :-
    Module:attr_unify_hook(AttVal, Value).

%% one by one: a conjunction of them would let a cut in one take the others' answers
'$att_unfreeze'('$and'(A, B)) :- !,
    '$att_unfreeze'(A),
    '$att_unfreeze'(B).
'$att_unfreeze'(Goal) :-
    Goal.

%% ---- freeze/2, frozen/2 ------------------------------------------------------------

freeze(Var, Goal) :-
    '$freeze'(Var, Goal),
    !.
freeze(_, Goal) :-
    Goal.

%% The goals are found in a copy, as a module's attribute_goals//1 may change the
%% attributes, and the copy's variables are then the term's again
frozen(Term, Goal) :-
    term_attvars(Term, AttVars),
    (   AttVars == []
    ->  Goal = true
    ;   sort(AttVars, AttVars2),
        '$att_keep'(Term, Keep),
        findall(Keep+Goal0, '$att_frozen'(AttVars2, Goal0), [Kept+Goal]),
        '$att_rebind'(1, Keep, Kept)
    ).

%% the variables of a term and of its attributes, as one term
'$att_keep'(Term, Keep) :-
    '$att_beside'(Term, Whole),
    term_variables(Whole, KVars),
    Keep =.. [v|KVars].

%% ... in the order of the variables, and no `user:' before a goal in them
'$residual_goals'(Term, Goals) :-
    term_attvars(Term, AttVars),
    '$att_keep'(Term, Keep),
    findall(Keep+Gs, ( phrase('$att_residuals'(AttVars), Gs0), '$att_users'(Gs0, Gs) ), [Kept+Goals]),
    '$att_rebind'(1, Keep, Kept).

'$att_users'([], []).
'$att_users'([G0|Gs0], [G|Gs]) :-
    (   compound(G0) -> G0 =.. [N|As0], '$att_users_'(As0, As), G =.. [N|As] ; G = G0 ),
    '$att_users'(Gs0, Gs).

'$att_users_'([], []).
'$att_users_'([A0|As0], [A|As]) :-
    (   nonvar(A0), A0 = M:A1, M == user -> A = A1 ; A = A0 ),
    '$att_users_'(As0, As).

'$att_frozen'(AttVars, Goal) :-
    phrase('$att_residuals'(AttVars), GoalList0),
    sort(GoalList0, GoalList),
    '$att_conjunction'(GoalList, Goal).

'$att_rebind'(I, KeepT, KeptT) :-
    arg(I, KeepT, Keep), !,
    arg(I, KeptT, Kept),
    (   attvar(Keep), attvar(Kept)
    ->  del_attrs(Kept),
        Keep = Kept
    ;   var(Kept)
    ->  Keep = Kept
    ;   true
    ),
    I2 is I+1,
    '$att_rebind'(I2, KeepT, KeptT).
'$att_rebind'(_, _, _).

'$att_conjunction'([], true).
'$att_conjunction'([H|T], Goal) :-
    (   T == []
    ->  Goal = H
    ;   Goal = (H, G),
        '$att_conjunction'(T, G)
    ).

%% ---- the attributes as goals -------------------------------------------------------

copy_term(Term, Copy, Gs) :-
    term_attvars(Term, Vs),
    (   Vs == []
    ->  Gs = [],
        copy_term(Term, Copy)
    ;   sort(Vs, Vs2),
        findall(Term-Gs,
                ( phrase('$att_residuals'(Vs2), Gs),
                  '$att_delete'(Term)
                ),
                [Copy-Gs])
    ).

'$att_residuals'([]) --> [].
'$att_residuals'([V|Vs]) -->
    (   { get_attrs(V, As) }
    ->  '$att_residual'(As, V)
    ;   []
    ),
    '$att_residuals'(Vs).

'$att_residual'([], _) --> [].
'$att_residual'(att(Module, Value, As), V) -->
    (   { nonvar(V) }
    ->  []
    ;   (   { Module == freeze }
        ->  '$att_frozen_goals'(Value, V)
        ;   { current_predicate(Module:attribute_goals//1),
              phrase(Module:attribute_goals(V), Goals)
            }
        ->  '$att_list'(Goals)
        ;   [put_attr(V, Module, Value)]
        )
    ),
    '$att_residual'(As, V).

'$att_list'([])     --> [].
'$att_list'([L|Ls]) --> [L], '$att_list'(Ls).

'$att_delete'(Term) :-
    term_attvars(Term, Vs),
    '$att_delete_'(Vs).

'$att_delete_'([]).
'$att_delete_'([V|Vs]) :-
    del_attrs(V),
    '$att_delete_'(Vs).

'$att_frozen_goals'('$and'(X, Y), V) --> !,
    '$att_frozen_goals'(X, V),
    '$att_frozen_goals'(Y, V).
'$att_frozen_goals'(X, V) -->
    [freeze(V, X)].

%% ---- what a goal left --------------------------------------------------------------

call_residue_vars(Goal, Vars) :-
    '$att_mark'(Mark),
    call(Goal),
    '$attvars_since'(Mark, Vars).

%% a compound made now: what the goal makes stands above it
'$att_mark'(Mark) :- functor(Mark, '$att_mark', 1).

%% ---- written -----------------------------------------------------------------------

'$att_show'(Var, _) :- portray_attvar(Var).      % the writer's, a portray goal

portray_attvar(Var) :-
    write('{'),
    get_attrs(Var, Attr),
    '$att_portray'(Attr, Var),
    write('}').

'$att_portray'([], _).
'$att_portray'(att(Name, Value, Rest), Var) :-
    '$att_portray1'(Name, Value, Var),
    (   Rest == []
    ->  true
    ;   write(', '),
        '$att_portray'(Rest, Var)
    ).

'$att_portray1'(freeze, Goal, Var) :- !,
    Options = [portray(true), quoted(true), attributes(ignore)],
    format('freeze(~W, ~W)', [Var, Options, Goal, Options]).
'$att_portray1'(Name, Value, Var) :-
    (   current_predicate(Name:attr_portray_hook/2),
        Name:attr_portray_hook(Value, Var)
    ->  true
    ;   format('~w = ...', [Name])
    ).
