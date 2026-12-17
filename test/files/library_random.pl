%  library(random), as swipl 9.0.4 answers it. Run by BOTH systems, output
%  compared byte for byte. Written by the reasoning's loop from the
%  specification of NOTDONE.md's item (its coding/repo/notdone.pl):
%  each goal is read as text by each system and its answer printed.

'$o_dq'(codes).
'$o_prelude'([]).
'$o_goals'([
    'random_between(3, 3, X)',
    'random_between(5, 1, X)',
    'catch(random_between(a, 3, X), error(E, _), true)',
    'findall(ok, ( between(1, 50, _), random_between(1, 6, X), between(1, 6, X) ), L), length(L, N)',
    'random(1, 2, X)',
    'catch(random(a, 2, X), error(E, _), true)',
    'findall(ok, ( between(1, 20, _), random(X), float(X), X > 0.0, X < 1.0 ), L), length(L, N)',
    'findall(ok, ( between(1, 20, _), random(1.0, 2.0, X), X > 1.0, X < 2.0 ), L), length(L, N)',
    'random_member(X, [a])',
    'random_member(X, [])',
    'catch(random_member(X, foo), error(E, _), true)',
    'random_select(X, [a], R)',
    'findall(S, ( random_select(b, L, [a]), msort(L, S) ), Ss)',
    'catch(random_select(X, L, R), error(E, _), true)',
    'random_permutation([], P)',
    'findall(S, ( random_permutation([3, 1, 2], P), msort(P, S) ), Ss)',
    'findall(S, ( random_permutation(P, [c, a, b]), msort(P, S) ), Ss)',
    'catch(random_permutation(A, B), error(E, _), true)',
    'randset(3, 3, S)',
    'randset(0, 5, S)',
    'randset(4, 3, S)',
    'findall(ok, ( randset(5, 100, S), length(S, 5), sort(S, S), forall(member(E, S), between(1, 100, E)) ), L)',
    'catch(randset(-1, 5, S), error(E, _), true)',
    'findall(S, ( randseq(3, 3, Q), msort(Q, S) ), Ss)',
    'random_subseq([], S, C)',
    'findall(A, ( random_subseq([1, 2, 3], S, C), append(S, C, A0), msort(A0, A) ), L)',
    'findall(S, ( random_perm2(a, b, X, Y), msort([X, Y], S) ), Ss)',
    'random_numlist(1.0, 1, 5, L)',
    'random_numlist(0.0, 1, 5, L)',
    'catch(random_numlist(2.0, 1, 5, L), error(E, _), true)',
    'maybe(0, 5)',
    'maybe(5, 5)',
    'maybe(0.0)',
    'catch(maybe(1.5), error(E, _), true)',
    'catch(maybe(-1, 5), error(E, _), true)',
    'catch(maybe(6, 5), error(E, _), true)',
    'findall(t, ( setrand(rand(1, 2, 3)), random_between(1, 1000000, A), setrand(rand(1, 2, 3)), random_between(1, 1000000, B), A == B ), L)',
    'findall(t, ( getrand(S), random_between(1, 1000000, A), setrand(S), random_between(1, 1000000, B), A == B ), L)'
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
