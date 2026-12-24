%% cocolog -- library(tabling): a predicate that keeps its answers.
%%
%%     :- table path/2.
%%     path(X, Y) :- path(X, Z), edge(Z, Y).
%%     path(X, Y) :- edge(X, Y).
%%
%% A call of a tabled predicate has a TABLE, one for each variant of the call: its
%% answers, each once. A call that is met again while its table is being filled waits for
%% the answers instead of running the clauses again, so a left recursion ends, and a
%% later call of the variant reads them.
%%
%%     table(+Specs)               Name/Arity, Name//Arity, or a head with modes, sp(_,_,min)
%%     untable(+Specs)
%%     tnot(:Goal)                 no answer: of a ground tabled goal, completed first
%%     abolish_all_tables          the tables gone, to be filled again at the next call
%%     abolish_private_tables, abolish_shared_tables, abolish_module_tables(+Module),
%%     abolish_table_subgoals(:Goal)
%%     current_table(:Variant, -Table)
%%     start_tabling(+How, :Goal, :Clauses)    what a call of a tabled predicate is
%%
%% The modes: index, + and a variable an argument that tells two calls apart; min, max,
%% first, last, sum, -, lattice(PI) and po(PI) one of which each answer keeps ONE value.
%% `as subsumptive', `as private' and `as shared' are taken, and the answers are the same.
%%
%% THE ANSWERS ARE FOUND swipl's WAY (its boot/tabling.pl, whose clauses the declarations
%% are): the clauses run once each, and where one calls a table that is being filled,
%% what is left of it -- a continuation, shift/1's -- is kept with that table and run for
%% each answer that comes. The tables are the machine's (lib/solve-table.cicili): a
%% thread's, a green task's and run_isolated/2's their own.
%%
%% What is not swipl's (COMPAT.md): there are no undefined answers -- a tnot/1 that
%% depends on its own answer raises representation_error(well_founded_semantics) -- and no
%% incremental, monotonic or answer-limited tables, which table/1 refuses by name.
%%
%%     tutorials/library/65-tabling.pl
:- module(tabling,
          [ (table)/1, untable/1, tnot/1, start_tabling/3,
            abolish_all_tables/0, abolish_private_tables/0, abolish_shared_tables/0,
            abolish_module_tables/1, abolish_table_subgoals/1, current_table/2
          ]).

:- set_prolog_flag(generate_debug_info, false).

:- meta_predicate table(:), untable(:), tnot(0), start_tabling(+, 0, 0),
                  abolish_table_subgoals(:), current_table(:, -).

%% ---- the declaration, as swipl's wrappers//2 -----------------------------------------

table(Specs) :- '$tbl_table'(Specs, user, variant).

'$tbl_table'(Var, _, _) :- var(Var), !, throw(error(instantiation_error, _)).
'$tbl_table'(M:Spec, _, How) :- !, must_be(atom, M), '$tbl_table'(Spec, M, How).
'$tbl_table'(Spec as Options, M, How0) :- !, '$tbl_options'(Options, How0, How), '$tbl_table'(Spec, M, How).
'$tbl_table'((A, B), M, How) :- !, '$tbl_table'(A, M, How), '$tbl_table'(B, M, How).
'$tbl_table'(Name//Arity, M, How) :-
    atom(Name), integer(Arity), Arity >= 0, !,
    Arity1 is Arity + 2,
    '$tbl_table'(Name/Arity1, M, How).
'$tbl_table'(Name/Arity, _, How) :-
    atom(Name), integer(Arity), Arity >= 0, !,
    functor(Head, Name, Arity),
    '$tbl_declare'(How, Head, 1, ['$tabled'(Head, How), '$table_mode'(Head, Head, '')]).
'$tbl_table'(Spec, _, How) :-
    callable(Spec), !,
    functor(Spec, Name, Arity),
    functor(Head, Name, Arity),
    '$tbl_modes'(Spec, Head, Variant, Modes, Moded),
    '$tbl_updater'(Modes, Head, Updater),
    (   Modes == []
    ->  '$tbl_declare'(How, Head, 1, ['$tabled'(Head, How), '$table_mode'(Head, Head, '')])
    ;   '$tbl_declare'(How, Head, 2, ['$tabled'(Head, How), '$table_mode'(Head, Variant, Moded)|Updater])
    ).
'$tbl_table'(Spec, _, _) :- throw(error(type_error(table_desclaration, Spec), _)).

'$tbl_declare'(subsumptive, Head, Kind, Clauses) :- !, Kind1 is Kind + 4, '$tbl_declare'(Head, Kind1, Clauses).
'$tbl_declare'(_, Head, Kind, Clauses) :- '$tbl_declare'(Head, Kind, Clauses).

%% a directive's are its file's own, whatever the knowledge base holds of the file's text
%% before; a goal's are asserted, once
'$tbl_declare'(Head, Kind, Clauses) :- source_location(_, _), !, '$tbl_facts'(Head, Kind, Clauses).
'$tbl_declare'(Head, Kind, Clauses) :-
    '$tbl_is'(Head, Was), Was =:= Kind mod 4,
    forall(member(C, Clauses), '$tbl_said'(C)), !.
'$tbl_declare'(Head, Kind, Clauses) :- '$tbl_forget'(Head), '$tbl_facts'(Head, Kind, Clauses).

'$tbl_said'((H :- B)) :- !, clause(H, B0), B0 =@= B, !.
'$tbl_said'('$tabled'(H, W)) :- !, clause('$tabled'(H, W0), true), W0 == W, !.
'$tbl_said'('$table_mode'(H, V, M)) :- clause('$table_mode'(H, V0, M0), true), t(H, V0, M0) =@= t(H, V, M), !.

'$tbl_forget'(Head) :- \+ '$tbl_is'(Head, _), !.
'$tbl_forget'(Head) :-
    retractall('$tabled'(Head, _)),
    retractall('$table_mode'(Head, _, _)),
    (   '$tbl_is'(Head, 2) -> retractall('$table_update'(Head, _, _, _)) ; true ).

'$tbl_options'(Options, _, _) :- var(Options), !, throw(error(instantiation_error, _)).
'$tbl_options'((A, B), How0, How) :- !, '$tbl_options'(A, How0, How1), '$tbl_options'(B, How1, How).
'$tbl_options'(variant, _, variant) :- !.
'$tbl_options'(subsumptive, _, subsumptive) :- !.
'$tbl_options'(private, How, How) :- !.
'$tbl_options'(shared, How, How) :- !.
'$tbl_options'(opaque, How, How) :- !.
'$tbl_options'(Option, _, _) :- throw(error(domain_error(table_option, Option), _)).

'$tbl_modes'(Spec, Head, Variant, Modes, Moded) :-
    compound(Spec), !,
    compound_name_arguments(Spec, Name, SpecArgs),
    compound_name_arguments(Head, Name, HeadArgs),
    '$tbl_apart'(SpecArgs, HeadArgs, VariantArgs, Modes, ModedArgs),
    length(ModedArgs, Count),
    atomic_list_concat([$, Name, $, Count], VName),
    Variant =.. [VName|VariantArgs],
    (   ModedArgs = [One] -> Moded = One ; Moded =.. [s|ModedArgs] ).
'$tbl_modes'(Atom, Atom, Atom, [], '').

'$tbl_apart'([], [], [], [], []).
'$tbl_apart'([M|Ms], [H|Hs], [H|Vs], Modes, Moded) :- '$tbl_index'(M), !, '$tbl_apart'(Ms, Hs, Vs, Modes, Moded).
'$tbl_apart'([M|Ms], [H|Hs], Vs, [M|Modes], [H|Moded]) :- '$tbl_apart'(Ms, Hs, Vs, Modes, Moded).

'$tbl_index'(Mode) :- var(Mode), !.
'$tbl_index'(index).
'$tbl_index'(+).

'$tbl_updater'([], _, []) :- !.
'$tbl_updater'([P], Head, [('$table_update'(Head, S0, S1, S2) :- Body)]) :- !, '$tbl_update'(P, S0, S1, S2, Body).
'$tbl_updater'(Modes, Head, [('$table_update'(Head, S0, S1, S2) :- Body)]) :-
    length(Modes, Len),
    functor(S0, s, Len), functor(S1, s, Len), functor(S2, s, Len),
    S0 =.. [_|A0], S1 =.. [_|A1], S2 =.. [_|A2],
    '$tbl_update_all'(Modes, A0, A1, A2, true, Body).

'$tbl_update_all'([], _, _, _, Body, Body).
'$tbl_update_all'([P|Ps], [A0|T0], [A1|T1], [A2|T2], Body0, Body) :-
    '$tbl_update'(P, A0, A1, A2, Goal),
    (   Body0 == true -> Body1 = Goal ; Body1 = (Body0, Goal) ),
    '$tbl_update_all'(Ps, T0, T1, T2, Body1, Body).

%% the goal that makes S2 of the value there is, S0, and the one found, S1
'$tbl_arity'(_, N, Arity) :- Arity == N, !.
'$tbl_arity'(Domain, _, Arity) :- must_be(integer, Arity), throw(error(domain_error(Domain, Arity), _)).

'$tbl_update'(Var, _, _, _, _) :- var(Var), !, throw(error(instantiation_error, _)).
'$tbl_update'(lattice(M:PI), S0, S1, S2, M:Goal) :- !, must_be(atom, M), '$tbl_update'(lattice(PI), S0, S1, S2, Goal).
'$tbl_update'(lattice(Name/Arity), S0, S1, S2, Goal) :- !,
    '$tbl_arity'(lattice_arity, 3, Arity),
    must_be(atom, Name),
    Goal =.. [Name, S0, S1, S2].
'$tbl_update'(lattice(Head), S0, S1, S2, Goal) :-
    compound(Head), !,
    compound_name_arity(Head, Name, Arity),
    '$tbl_arity'(lattice_arity, 3, Arity),
    Goal =.. [Name, S0, S1, S2].
'$tbl_update'(lattice(Name), S0, S1, S2, Goal) :- !, must_be(atom, Name), Goal =.. [Name, S0, S1, S2].
'$tbl_update'(po(Name/Arity), S0, S1, S2, (Call -> S2 = S0 ; S2 = S1)) :- !,
    '$tbl_arity'(po_arity, 2, Arity),
    must_be(atom, Name),
    Call =.. [Name, S0, S1].
'$tbl_update'(po(M:Name/Arity), S0, S1, S2, (M:Call -> S2 = S0 ; S2 = S1)) :- !,
    must_be(atom, M),
    '$tbl_update'(po(Name/Arity), S0, S1, S2, (Call -> _ ; _)).
'$tbl_update'(po(M:Name), S0, S1, S2, Goal) :- !, must_be(atom, M), must_be(atom, Name), '$tbl_update'(po(M:Name/2), S0, S1, S2, Goal).
'$tbl_update'(po(Name), S0, S1, S2, Goal) :- !, must_be(atom, Name), '$tbl_update'(po(Name/2), S0, S1, S2, Goal).
'$tbl_update'(Alias, S0, S1, S2, Goal) :- '$tbl_alias'(Alias, Name), !, Goal =.. [Name, S0, S1, S2].
'$tbl_update'(Mode, _, _, _, _) :- throw(error(domain_error(tabled_mode, Mode), _)).

'$tbl_alias'(first, '$tbl_first').
'$tbl_alias'(-, '$tbl_first').
'$tbl_alias'(last, '$tbl_last').
'$tbl_alias'(min, '$tbl_min').
'$tbl_alias'(max, '$tbl_max').
'$tbl_alias'(sum, '$tbl_sum').

'$tbl_first'(S, _, S).
'$tbl_last'(_, S, S).
'$tbl_min'(S0, S1, S) :- ( S0 @< S1 -> S = S0 ; S = S1 ).
'$tbl_max'(S0, S1, S) :- ( S0 @> S1 -> S = S0 ; S = S1 ).
'$tbl_sum'(S0, S1, S) :- S is S0 + S1.

untable(Specs) :- '$tbl_untable'(Specs, user).

'$tbl_untable'(Var, _) :- var(Var), !, throw(error(instantiation_error, _)).
'$tbl_untable'(M:Spec, _) :- !, must_be(atom, M), '$tbl_untable'(Spec, M).
'$tbl_untable'((A, B), M) :- !, '$tbl_untable'(A, M), '$tbl_untable'(B, M).
'$tbl_untable'(Name//Arity, M) :-
    atom(Name), integer(Arity), Arity >= 0, !,
    Arity1 is Arity + 2,
    '$tbl_untable'(Name/Arity1, M).
'$tbl_untable'(Name/Arity, _) :- !,
    functor(Head, Name, Arity),
    (   '$tbl_is'(Head, _)
    ->  abolish_table_subgoals(Head),
        '$tbl_forget'(Head),
        '$tbl_facts'(Head, 0, [])
    ;   true
    ).
'$tbl_untable'(Head, M) :- callable(Head), !, functor(Head, Name, Arity), '$tbl_untable'(Name/Arity, M).
'$tbl_untable'(Spec, _) :- throw(error(type_error(table_desclaration, Spec), _)).

%% ---- a call ------------------------------------------------------------------------------
%%
%% `'$tbl'(Goal)' runs Goal's own clauses; `'$tbl'(T, Skel, Moded)' the answers of the
%% table T; `'$tbl'(T, Work)' what waits for an answer there is, in T's component. Skel is
%% `'$v'(V1, ...)' of the call's variables, Moded what its moded arguments are.

start_tabling(moded, G, Clauses) :- !,
    '$tbl_plain'(G, H),
    '$table_mode'(H, Variant, Moded), !,
    '$tbl_unbound'(Moded),
    '$tbl_variant'(Variant, 1, T, What, Skel),
    '$tbl_go'(What, T, Skel, Moded, H, Clauses).
start_tabling(_, G, Clauses) :-
    '$tbl_plain'(G, H),
    '$tbl_variant'(H, 0, T, What, Skel),
    '$tbl_go'(What, T, Skel, 0, 0, Clauses).

'$tbl_plain'(M:G, H) :- atom(M), !, '$tbl_plain'(G, H).
'$tbl_plain'(G, G).

'$tbl_unbound'(V) :- var(V), !.
'$tbl_unbound'(S) :- compound(S), S =.. [s|Vs], '$tbl_all_unbound'(Vs), !.
'$tbl_unbound'(S) :- compound(S), S =.. [s|Vs], !, member(V, Vs), nonvar(V), !, throw(error(uninstantiation_error(V), _)).
'$tbl_unbound'(V) :- throw(error(uninstantiation_error(V), _)).

'$tbl_all_unbound'([]).
'$tbl_all_unbound'([V|Vs]) :- var(V), '$tbl_all_unbound'(Vs).

%% 0: the table is complete. 1: it is being filled, by a call this one is inside of: this
%% one waits. 2: it is this call's to fill. 3: an exception ended the work on it, and its
%% clauses are run again for it to be whole
'$tbl_go'(0, T, Skel, Moded, _, _) :- '$tbl'(T, Skel, Moded).
'$tbl_go'(1, T, Skel, Moded, _, _) :- shift('$tbl'(T, Skel/Moded)).
'$tbl_go'(2, T, Skel, Moded, H, Clauses) :-
    '$tbl_run'(Clauses, T, Skel, Moded, H),
    '$tbl_drain'(T),
    '$tbl_complete'(T, What),
    '$tbl_go'(What, T, Skel, Moded, H, Clauses).
'$tbl_go'(3, T, Skel, Moded, H, Clauses) :-
    '$tbl_run'(Clauses, T, Skel, Moded, H),
    shift('$tbl'(T, Skel/Moded)).

%% Goal run for the table T, every way it can go
'$tbl_run'(Goal, T, Skel, Moded, H) :-
    '$tbl_enter'(T, Now),
    b_setval('$tbl_comp', Now),
    '$tbl_delim'(Goal, T, Skel, Moded, H),
    fail.
'$tbl_run'(_, T, _, _, _) :- '$tbl_ran'(T).

'$tbl_drain'(T) :-
    '$tbl'(T, s(_, Rest, T1, Skel, Moded, H)),
    '$tbl_run'(Rest, T1, Skel, Moded, H),
    fail.
'$tbl_drain'(_).

%% an answer of T's; or it waits for a table that is being filled. A goal with no
%% variable has one answer, and once it has it the rest of its clauses are not run
'$tbl_delim'(Goal, T, Skel, Moded, H) :-
    reset(Goal, Ball, Rest),
    (   Rest == 0
    ->  '$tbl_answer'(T, Skel, Moded, 0, R),
        '$tbl_better'(R, T, Skel, Moded, H),
        R == 2, !
    ;   '$tbl_wait'(Ball, Rest, T, Skel, Moded, H)
    ).

'$tbl_better'(old(Old), T, Skel, Moded, H) :- !,
    (   '$table_update'(H, Old, Moded, New), Old \=@= New
    ->  '$tbl_answer'(T, Skel, New, 1, _)
    ;   true
    ).
'$tbl_better'(_, _, _, _, _).

'$tbl_wait'(Ball, Rest, T, Skel, Moded, H) :-
    nonvar(Ball), Ball = '$tbl'(On, What), !,
    '$tbl_suspend'(On, s(What, Rest, T, Skel, Moded, H)).
'$tbl_wait'(Ball, _, _, _, _, _) :-
    throw(error(existence_error(reset, Ball), context(shift/1, 'Cannot catch continuation through a tabled call'))).

%% ---- negation ------------------------------------------------------------------------------

tnot(G0) :-
    '$tbl_plain'(G0, G),
    (   callable(G) -> true ; throw(error(type_error(callable, user:G), _)) ),
    (   '$tbl_is'(G, _)
    ->  true
    ;   functor(G, N, A), throw(error(permission_error(tnot, non_tabled_procedure, N/A), _))
    ),
    '$tbl_variant'(G, 0, T, What, Skel),
    '$tbl_not'(What, T, Skel, G),
    '$tbl_count'(T, 0).

%% the table complete first, or an answer in it already
'$tbl_not'(0, _, _, _) :- !.
'$tbl_not'(2, T, Skel, G) :-
    '$tbl_run'('$tbl'(G), T, Skel, 0, 0),
    '$tbl_drain'(T),
    '$tbl_complete'(T, 0), !.
'$tbl_not'(_, T, _, _) :- '$tbl_count'(T, N), N > 0, !.
'$tbl_not'(_, _, _, G) :- throw(error(representation_error(well_founded_semantics), context(system:tnot/1, G))).

%% ---- the tables ---------------------------------------------------------------------------

abolish_all_tables :- '$tbl_abolish'(-1).

abolish_private_tables :- '$tbl_abolish'(-1).

abolish_shared_tables.

abolish_module_tables(M) :- must_be(atom, M), ( M == user -> '$tbl_abolish'(-1) ; true ).

abolish_table_subgoals(G0) :-
    '$tbl_plain'(G0, G),
    (   callable(G), '$tbl_is'(G, _)
    ->  must_be(acyclic, G),
        '$table_mode'(G, Variant, _), !,
        '$tbl_list'(Ts),
        forall(( member(t(V, T, 2), Ts), \+ V \= Variant ), '$tbl_abolish'(T))
    ;   true
    ).

current_table(V0, T) :- '$tbl_split'(V0, user, M, V), '$tbl_current'(M, V, T).

'$tbl_split'(V, M, M, V) :- var(V), !.
'$tbl_split'(M:V0, _, M1, V) :- !, '$tbl_split'(V0, M, M1, V).
'$tbl_split'(V, M, M, V).

'$tbl_current'(M, V, T) :-
    ( var(V) ; var(M) ), !,
    '$tbl_list'(Ts),
    member(t(Variant, T, _), Ts),
    '$tbl_of'(Variant, V),
    ( var(M) -> M = user ; true ).
'$tbl_current'(_, V, T) :-
    '$tbl_is'(V, _),
    '$table_mode'(V, Variant, _), !,
    '$tbl_list'(Ts),
    member(t(V1, T, _), Ts), V1 =@= Variant, !,
    V1 = Variant.

%% the call whose table's variant is Variant: a table of modes has none of its moded arguments
'$tbl_of'(Variant, V) :- '$tbl_is'(Variant, 1), !, V = Variant.
'$tbl_of'(Variant, V) :- clause('$table_mode'(V, Variant, _), true), '$tbl_is'(V, 2).
