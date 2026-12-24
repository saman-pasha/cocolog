%% cocolog -- library(recorded): terms kept under a key, swipl's recorded database.
%%
%%     recordz(K, T), recordz(K, T, Ref)     T after what K has; Ref names this record
%%     recorda(K, T), recorda(K, T, Ref)     ... before it
%%     recorded(K, T), recorded(K, T, Ref)   each record of K, in order; K unbound, each key's
%%     erase(Ref), instance(Ref, T)          take it away; the term it is
%%     current_key(K)
%%
%% K is an atom, `[]', an integer of 64 bits or a compound, whose name and arity alone count.
%% T comes back with fresh variables, and with its attributes (library(attvar)).
%%
%% THE RECORDS ARE FACTS OF THE PROGRAM, `$record'/3, as an assertz/1's are: under a knowledge
%% base they are written to it, belong to the transaction, are rolled back with it, and are
%% another process's too. swipl keeps them in the process. A reference is `$record'(N), N a
%% number no other session draws, and names the same record in every process; swipl's prints as
%% <record>(0x...). A walk of recorded/2,3 sees the records that stood when it began, as a call
%% of any predicate does, where swipl's goes on to those it adds.
%%
%% (5.3.0; test/files/recorded.pl)
:- module(recorded,
          [ recorda/2, recorda/3, recordz/2, recordz/3, recorded/2, recorded/3,
            erase/1, instance/2, current_key/1
          ]).

:- set_prolog_flag(generate_debug_info, false).

:- dynamic('$record'/3).

recorda(K, T) :- '$rec_key'(K, Key, recorda/2), '$rec_put'(a, Key, T, _).
recordz(K, T) :- '$rec_key'(K, Key, recordz/2), '$rec_put'(z, Key, T, _).
recorda(K, T, R) :- '$rec_key'(K, Key, recorda/3), '$rec_unbound'(R, recorda/3), '$rec_put'(a, Key, T, R).
recordz(K, T, R) :- '$rec_key'(K, Key, recordz/3), '$rec_unbound'(R, recordz/3), '$rec_put'(z, Key, T, R).

'$rec_put'(Where, Key, T, '$record'(Id)) :-
    '$record_id'(Id),
    '$att_beside'(T, Kept),
    (   Where == a -> asserta('$record'(Key, Id, Kept)) ; assertz('$record'(Key, Id, Kept)) ).

%% a compound's key is its functor
'$rec_key'(K, Key, PI) :-
    (   atom(K) -> Key = K
    ;   K == [] -> Key = K
    ;   integer(K) -> Key = K
    ;   compound(K), \+ is_dict(K) -> compound_name_arity(K, N, A), Key = '$key'(N, A)
    ;   var(K) -> '$rec_error'(instantiation_error, PI)
    ;   '$rec_error'(type_error(key, K), PI)
    ).

'$rec_unbound'(R, PI) :- ( var(R) -> true ; '$rec_error'(uninstantiation_error(R), PI) ).

% cocolint: C2 -- the error swipl raises, made here and not matched
'$rec_error'(Formal, N/A) :- throw(error(Formal, context(system:N/A, _))).

recorded(K, T) :- '$rec_walk'(K, T, _, recorded/2).

recorded(K, T, R) :-
    (   var(R) -> '$rec_walk'(K, T, R, recorded/3)
    ;   '$rec_id'(R, Id, recorded/3),
        '$record'(Key, Id, Kept), !,
        '$rec_key_term'(Key, K0), K = K0,
        '$rec_term'(Kept, T0), T = T0
    ).

'$rec_walk'(K, T, '$record'(Id), PI) :-
    (   var(K)
    ->  '$rec_keys'(Keys), member(Key, Keys), '$rec_key_term'(Key, K)
    ;   '$rec_key'(K, Key, PI)
    ),
    '$record'(Key, Id, Kept),
    '$rec_term'(Kept, T0), T = T0.

%% the attributes that were kept beside the term
'$rec_term'(Kept, T) :-
    (   nonvar(Kept), Kept = '$attv'(T0, Atts) -> '$rec_attrs'(Atts), T = T0 ; T = Kept ).
'$rec_attrs'([]).
'$rec_attrs'([V-As|Vs]) :- put_attrs(V, As), '$rec_attrs'(Vs).

'$rec_keys'(Keys) :- findall(Key, '$record'(Key, _, _), Keys0), list_to_set(Keys0, Keys).
'$rec_key_term'(Key, K) :- ( Key = '$key'(N, A) -> compound_name_arity(K, N, A) ; K = Key ).

current_key(K) :-
    (   var(K) -> '$rec_keys'(Keys), member(Key, Keys), '$rec_key_term'(Key, K)
    ;   '$rec_key'(K, Key, current_key/1), '$record'(Key, _, _), !
    ).

erase(R) :- '$rec_id'(R, Id, erase/1), retract('$record'(_, Id, _)), !.

instance(R, T) :- '$rec_id'(R, Id, instance/2), '$record'(_, Id, Kept), !, '$rec_term'(Kept, T0), T = T0.

'$rec_id'(R, Id, PI) :-
    (   var(R) -> '$rec_error'(instantiation_error, PI)
    ;   R = '$record'(Id), integer(Id) -> true
    ;   '$rec_error'(type_error(db_reference, R), PI)
    ).
