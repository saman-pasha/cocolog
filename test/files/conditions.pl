%  A condition runs its goal (cocolog 4.0.0), held to swipl 9.0.4. Run by
%  BOTH SWI-Prolog and cocolog, output compared byte for byte.
%
%  `:- if(Goal)' and `:- elif(Goal)' call Goal as a directive calls its own:
%  a predicate the file defined above, a library's, a control structure, one
%  with side effects. Through 3.93.3 only true, fail, false, \+ and
%  current_predicate(N/A) were answered, and anything else ended the load.
%  (What a condition that raises says is test/directives.pl's.)

note(X) :- format(user_error, 'asked ~q~n', [X]).

say(X) :- format(user_error, '~q~n', [X]).

:- dynamic seen/1.

small(X) :- X < 10.
fact(a).
fact(b).

%% a predicate defined above, a library's, arithmetic
:- if(small(3)).
c1(small).
:- else.
c1(large).
:- endif.

:- if(memberchk(c, [a, b])).
c2(there).
:- elif(length([a, b], 2)).
c2(two).
:- else.
c2(none).
:- endif.

:- if(4 =:= 2 + 2).
c3(four).
:- endif.

%% control structures, and a qualifier
:- if((fact(X), X == b)).
c4(b).
:- endif.

:- if((fact(z) ; fact(a))).
c5(either).
:- endif.

:- if((fact(z) -> true ; fact(b))).
c6(ite).
:- endif.

:- if(\+ fact(z)).
c7(none).
:- endif.

:- if(user:fact(a)).
c8(user).
:- endif.

:- if((true, \+ fail, call(fact, a))).
c9(all).
:- endif.

%% its side effects stay, and its bindings do not
:- if((assertz(seen(once)), fail)).
c10(no).
:- else.
c10(yes).
:- endif.

:- if(b_setval(cond_global, 1)).
:- endif.

:- if(nb_setval(cond_global2, kept)).
:- endif.

%% each condition asked once, and only where the answer is wanted
:- if((note(first), fail)).
c11(first).
:- elif((note(second), true)).
c11(second).
:- elif((note(third), true)).
c11(third).
:- else.
c11(fourth).
:- endif.

%% none in a region left out, and its nesting followed
:- if(fail).
:- if((note(inner), true)).
c12(inner).
:- elif((note(inner2), true)).
c12(inner2).
:- else.
c12(inner3).
:- endif.
:- else.
c12(outer).
:- endif.

:- if(true).
:- if(fact(q)).
c13(q).
:- elif(fact(b)).
:- if(fact(a)).
c13(ab).
:- endif.
:- endif.
c13(after).
:- else.
c13(no).
:- endif.

%% what the program's own hooks see: a condition's goal is expanded, the
%% directive is not
:- dynamic user:term_expansion/2, user:goal_expansion/2.
:- multifile user:term_expansion/2, user:goal_expansion/2.
user:term_expansion((:- if(X)), []) :- format(user_error, 'term ~q~n', [X]), fail.
user:goal_expansion(my_cond, fact(a)).

:- if(my_cond).
c14(expanded).
:- else.
c14(not_expanded).
:- endif.

%% what a flag, a file or an operator says
:- if(current_op(_, xfx, is)).
c15(op).
:- endif.

:- if((current_prolog_flag(double_quotes, DQ), atom(DQ))).
c16(flag).
:- endif.

:- if(exists_file('/no/such/file')).
c17(file).
:- else.
c17(no_file).
:- endif.

:- if((source_location(F, L), atom(F), integer(L))).
c18(located).
:- endif.

:- if((prolog_load_context(source, F1), atom(F1))).
c19(context).
:- endif.

main :-
    forall(( member(N, [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19]),
             atom_concat(c, N, P), G =.. [P, A] ),
           ( findall(A, G, As), say(N-As) )),
    findall(S, seen(S), Ss), say(Ss),
    ( nb_current(cond_global, V) -> say(set(V)) ; say(unset) ),
    nb_getval(cond_global2, V2), say(V2).
