%  normalize_space/2, as swipl 9.0.4 answers it. Run by BOTH systems, output
%  compared byte for byte. Written by the reasoning's loop from the
%  specification of NOTDONE.md's item (its coding/repo/notdone.pl):
%  each goal is read as text by each system and its answer printed.

'$o_dq'(codes).
'$o_prelude'([]).
'$o_goals'([
    'findall(E, catch((\\+ \\+ normalize_space(_, _), E = none), error(E, _), true), L)',
    'normalize_space(atom(A), \' a\\t\\tb\\n \')',
    'normalize_space(string(S), \'\\ta\\tb\\n c \')',
    'normalize_space(codes(Cs), \' x\\t y \')',
    'normalize_space(chars(Cs), ab)',
    'normalize_space(codes(Cs, T), \' a b\')',
    'normalize_space(atom(A), 123)',
    'normalize_space(atom(A), \'\')',
    'normalize_space(atom(\'a b\'), \' a\\t b \')',
    'normalize_space(atom(xy), \' a b \')',
    'normalize_space(atom(_), f(x))',
    'normalize_space(atom(_), _)',
    'normalize_space(foo(_), abc)',
    'normalize_space(_, abc)',
    'normalize_space(atom(_), [97, 32, 32, 98])'
]).
'$o_limit'(10).
'$o_forms'([formal]).
main :-
    '$o_dq'(DQ), set_prolog_flag(double_quotes, DQ),
    '$o_prelude'(Ps), '$o_each'(Ps, pre, 1),
    '$o_goals'(Gs), '$o_each'(Gs, goal, 1).
'$o_each'([], _, _).
'$o_each'([T|Ts], K, I) :-
    '$o_one'(T, R),
    '$o_forms'(Fs),
    ( memberchk(full, Fs) -> '$o_say'(full, K, I, R) ; true ),
    '$o_formal'(R, F),
    ( memberchk(formal, Fs) -> '$o_say'(formal, K, I, F) ; true ),
    I1 is I + 1,
    '$o_each'(Ts, K, I1).
'$o_one'(Text, R) :-
    catch(term_to_atom(G, Text), E, true),
    (   nonvar(E)
    ->  R = unread(E)
    ;   '$o_limit'(N),
        catch(with_output_to(string(O),
                             ( findnsols(N, G, G, L) -> true ; L = [] )),
              E2, true),
        (   nonvar(E2)
        ->  R = error(E2)
        ;   R = answers(L, O)
        )
    ).
'$o_formal'(error(error(F, _)), error(F)) :- !.
'$o_formal'(unread(error(F, _)), unread(F)) :- !.
'$o_formal'(R, R).
'$o_say'(Form, K, I, R) :-
    copy_term(R, C),
    numbervars(C, 0, _),
    nl,
    write(Form), write('('), write(K), write(','), write(I), write(','),
    write_term(C, [quoted(true), ignore_ops(true), numbervars(true)]),
    write(').'), nl,
    flush_output.
