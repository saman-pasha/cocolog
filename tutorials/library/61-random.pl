%% LIBRARY 61 -- library(random): Random numbers
%%
%%     ./cocolog run tutorials/library/61-random.pl main
%%
%% NO IMPORT NEEDED. swipl's own file, carried unedited in lib/swipl, and
%% read the first time one of its exports is called, as swipl's autoloader
%% reads it. Its exports:
%%
%% random/1, random_between/3, getrand/1, setrand/1, maybe/0, maybe/1,
%% maybe/2, random_perm2/4, random_member/2, random_select/3,
%% random_subseq/3, randseq/3, randset/3, random_permutation/2,
%% random_numlist/4, random/3
%%
%% EACH CLAIM IS A GOAL AND THE ANSWERS swipl 9.0.4 GIVES IT: the values of
%% the goal's variables that every answer binds, one list an answer (`yes'
%% where an answer binds none); a goal that fails has none. The reasoning
%% wrote this lesson from the task's specification (its
%% coding/repo/library_kind.pl), as it wrote the test that holds the same
%% goals to swipl.

main :-
    claim_1,
    claim_2,
    claim_3,
    claim_4,
    claim_5,
    claim_6,
    claim_7,
    claim_8,
    claim_9,
    claim_10,
    claim_11,
    claim_12,
    claim_13,
    claim_14,
    claim_15,
    claim_16,
    claim_17,
    claim_18,
    claim_19,
    claim_20,
    claim_21,
    claim_22,
    claim_23,
    claim_24,
    claim_25,
    claim_26,
    claim_27,
    claim_28,
    claim_29,
    claim_30,
    claim_31,
    claim_32,
    claim_33,
    claim_34,
    claim_35,
    claim_36,
    claim_37,
    claim_38,
    format("~ndone~n").

claim_1 :-
    format("~n-- ~w~n", ['random_between(3, 3, X)']),
    findall([X1], random_between(3, 3, X1), Got),
    must('random_between(3, 3, X): X', Got, [[3]]).

claim_2 :-
    format("~n-- ~w~n", ['random_between(5, 1, X)']),
    findall(yes, random_between(5, 1, _), Got),
    must('random_between(5, 1, X)', Got, []).

claim_3 :-
    format("~n-- ~w~n", ['catch(random_between(a, 3, X), error(E, _), true)']),
    findall([E3], catch(random_between(a, 3, _), error(E3, _), true), Got),
    must('catch(random_between(a, 3, X), error(E, _), true): E', Got, [[type_error(integer, a)]]).

claim_4 :-
    format("~n-- ~w~n", ['findall(ok, ( between(1, 50, _), random_between(1, 6, X), between(1, 6, X) ), L), length(L, N)']),
    findall([L4, N4], (findall(ok, (between(1, 50, _), random_between(1, 6, X4), between(1, 6, X4)), L4), length(L4, N4)), Got),
    must('findall(ok, ( between(1, 50, _), random_between(1, 6, X), between(1, 6, X) ), L), length(L, N): L, N', Got, [[[ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok], 50]]).

claim_5 :-
    format("~n-- ~w~n", ['random(1, 2, X)']),
    findall([X5], random(1, 2, X5), Got),
    must('random(1, 2, X): X', Got, [[1]]).

claim_6 :-
    format("~n-- ~w~n", ['catch(random(a, 2, X), error(E, _), true)']),
    findall([E6], catch(random(a, 2, _), error(E6, _), true), Got),
    must('catch(random(a, 2, X), error(E, _), true): E', Got, [[type_error(number, a)]]).

claim_7 :-
    format("~n-- ~w~n", ['findall(ok, ( between(1, 20, _), random(X), float(X), X > 0.0, X < 1.0 ), L), length(L, N)']),
    findall([L7, N7], (findall(ok, (between(1, 20, _), random(X7), float(X7), X7>0.0, X7<1.0), L7), length(L7, N7)), Got),
    must('findall(ok, ( between(1, 20, _), random(X), float(X), X > 0.0, X < 1.0 ), L), length(L, N): L, N', Got, [[[ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok], 20]]).

claim_8 :-
    format("~n-- ~w~n", ['findall(ok, ( between(1, 20, _), random(1.0, 2.0, X), X > 1.0, X < 2.0 ), L), length(L, N)']),
    findall([L8, N8], (findall(ok, (between(1, 20, _), random(1.0, 2.0, X8), X8>1.0, X8<2.0), L8), length(L8, N8)), Got),
    must('findall(ok, ( between(1, 20, _), random(1.0, 2.0, X), X > 1.0, X < 2.0 ), L), length(L, N): L, N', Got, [[[ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok, ok], 20]]).

claim_9 :-
    format("~n-- ~w~n", ['random_member(X, [a])']),
    findall([X9], random_member(X9, [a]), Got),
    must('random_member(X, [a]): X', Got, [[a]]).

claim_10 :-
    format("~n-- ~w~n", ['random_member(X, [])']),
    findall(yes, random_member(_, []), Got),
    must('random_member(X, [])', Got, []).

claim_11 :-
    format("~n-- ~w~n", ['catch(random_member(X, foo), error(E, _), true)']),
    findall([E11], catch(random_member(_, foo), error(E11, _), true), Got),
    must('catch(random_member(X, foo), error(E, _), true): E', Got, [[type_error(list, foo)]]).

claim_12 :-
    format("~n-- ~w~n", ['random_select(X, [a], R)']),
    findall([X12, R12], random_select(X12, [a], R12), Got),
    must('random_select(X, [a], R): X, R', Got, [[a, []]]).

claim_13 :-
    format("~n-- ~w~n", ['findall(S, ( random_select(b, L, [a]), msort(L, S) ), Ss)']),
    findall([Ss13], findall(S13, (random_select(b, L13, [a]), msort(L13, S13)), Ss13), Got),
    must('findall(S, ( random_select(b, L, [a]), msort(L, S) ), Ss): Ss', Got, [[[[a, b]]]]).

claim_14 :-
    format("~n-- ~w~n", ['catch(random_select(X, L, R), error(E, _), true)']),
    findall([E14], catch(random_select(_, _, _), error(E14, _), true), Got),
    must('catch(random_select(X, L, R), error(E, _), true): E', Got, [[instantiation_error]]).

claim_15 :-
    format("~n-- ~w~n", ['random_permutation([], P)']),
    findall([P15], random_permutation([], P15), Got),
    must('random_permutation([], P): P', Got, [[[]]]).

claim_16 :-
    format("~n-- ~w~n", ['findall(S, ( random_permutation([3, 1, 2], P), msort(P, S) ), Ss)']),
    findall([Ss16], findall(S16, (random_permutation([3, 1, 2], P16), msort(P16, S16)), Ss16), Got),
    must('findall(S, ( random_permutation([3, 1, 2], P), msort(P, S) ), Ss): Ss', Got, [[[[1, 2, 3]]]]).

claim_17 :-
    format("~n-- ~w~n", ['findall(S, ( random_permutation(P, [c, a, b]), msort(P, S) ), Ss)']),
    findall([Ss17], findall(S17, (random_permutation(P17, [c, a, b]), msort(P17, S17)), Ss17), Got),
    must('findall(S, ( random_permutation(P, [c, a, b]), msort(P, S) ), Ss): Ss', Got, [[[[a, b, c]]]]).

claim_18 :-
    format("~n-- ~w~n", ['catch(random_permutation(A, B), error(E, _), true)']),
    findall([E18], catch(random_permutation(_, _), error(E18, _), true), Got),
    must('catch(random_permutation(A, B), error(E, _), true): E', Got, [[instantiation_error]]).

claim_19 :-
    format("~n-- ~w~n", ['randset(3, 3, S)']),
    findall([S19], randset(3, 3, S19), Got),
    must('randset(3, 3, S): S', Got, [[[1, 2, 3]]]).

claim_20 :-
    format("~n-- ~w~n", ['randset(0, 5, S)']),
    findall([S20], randset(0, 5, S20), Got),
    must('randset(0, 5, S): S', Got, [[[]]]).

claim_21 :-
    format("~n-- ~w~n", ['randset(4, 3, S)']),
    findall(yes, randset(4, 3, _), Got),
    must('randset(4, 3, S)', Got, []).

claim_22 :-
    format("~n-- ~w~n", ['findall(ok, ( randset(5, 100, S), length(S, 5), sort(S, S), forall(member(E, S), between(1, 100, E)) ), L)']),
    findall([L22], findall(ok, (randset(5, 100, S22), length(S22, 5), sort(S22, S22), forall(member(E22, S22), between(1, 100, E22))), L22), Got),
    must('findall(ok, ( randset(5, 100, S), length(S, 5), sort(S, S), forall(member(E, S), between(1, 100, E)) ), L): L', Got, [[[ok]]]).

claim_23 :-
    format("~n-- ~w~n", ['catch(randset(-1, 5, S), error(E, _), true)']),
    findall([E23], catch(randset(-1, 5, _), error(E23, _), true), Got),
    must('catch(randset(-1, 5, S), error(E, _), true): E', Got, [[type_error(nonneg, -1)]]).

claim_24 :-
    format("~n-- ~w~n", ['findall(S, ( randseq(3, 3, Q), msort(Q, S) ), Ss)']),
    findall([Ss24], findall(S24, (randseq(3, 3, Q24), msort(Q24, S24)), Ss24), Got),
    must('findall(S, ( randseq(3, 3, Q), msort(Q, S) ), Ss): Ss', Got, [[[[1, 2, 3]]]]).

claim_25 :-
    format("~n-- ~w~n", ['random_subseq([], S, C)']),
    findall([S25, C25], random_subseq([], S25, C25), Got),
    must('random_subseq([], S, C): S, C', Got, [[[], []]]).

claim_26 :-
    format("~n-- ~w~n", ['findall(A, ( random_subseq([1, 2, 3], S, C), append(S, C, A0), msort(A0, A) ), L)']),
    findall([L26], findall(A26, (random_subseq([1, 2, 3], S26, C26), append(S26, C26, A026), msort(A026, A26)), L26), Got),
    must('findall(A, ( random_subseq([1, 2, 3], S, C), append(S, C, A0), msort(A0, A) ), L): L', Got, [[[[1, 2, 3]]]]).

claim_27 :-
    format("~n-- ~w~n", ['findall(S, ( random_perm2(a, b, X, Y), msort([X, Y], S) ), Ss)']),
    findall([Ss27], findall(S27, (random_perm2(a, b, X27, Y27), msort([X27, Y27], S27)), Ss27), Got),
    must('findall(S, ( random_perm2(a, b, X, Y), msort([X, Y], S) ), Ss): Ss', Got, [[[[a, b]]]]).

claim_28 :-
    format("~n-- ~w~n", ['random_numlist(1.0, 1, 5, L)']),
    findall([L28], random_numlist(1.0, 1, 5, L28), Got),
    must('random_numlist(1.0, 1, 5, L): L', Got, [[[1, 2, 3, 4, 5]]]).

claim_29 :-
    format("~n-- ~w~n", ['random_numlist(0.0, 1, 5, L)']),
    findall([L29], random_numlist(0.0, 1, 5, L29), Got),
    must('random_numlist(0.0, 1, 5, L): L', Got, [[[]]]).

claim_30 :-
    format("~n-- ~w~n", ['catch(random_numlist(2.0, 1, 5, L), error(E, _), true)']),
    findall([E30], catch(random_numlist(2.0, 1, 5, _), error(E30, _), true), Got),
    must('catch(random_numlist(2.0, 1, 5, L), error(E, _), true): E', Got, [[type_error(between(0.0, 1.0), 2.0)]]).

claim_31 :-
    format("~n-- ~w~n", ['maybe(0, 5)']),
    findall(yes, maybe(0, 5), Got),
    must('maybe(0, 5)', Got, []).

claim_32 :-
    format("~n-- ~w~n", ['maybe(5, 5)']),
    findall(yes, maybe(5, 5), Got),
    must('maybe(5, 5)', Got, [yes]).

claim_33 :-
    format("~n-- ~w~n", ['maybe(0.0)']),
    findall(yes, maybe(0.0), Got),
    must('maybe(0.0)', Got, []).

claim_34 :-
    format("~n-- ~w~n", ['catch(maybe(1.5), error(E, _), true)']),
    findall([E34], catch(maybe(1.5), error(E34, _), true), Got),
    must('catch(maybe(1.5), error(E, _), true): E', Got, [[type_error(between(0.0, 1.0), 1.5)]]).

claim_35 :-
    format("~n-- ~w~n", ['catch(maybe(-1, 5), error(E, _), true)']),
    findall([E35], catch(maybe(-1, 5), error(E35, _), true), Got),
    must('catch(maybe(-1, 5), error(E, _), true): E', Got, [[type_error(nonneg, -1)]]).

claim_36 :-
    format("~n-- ~w~n", ['catch(maybe(6, 5), error(E, _), true)']),
    findall([E36], catch(maybe(6, 5), error(E36, _), true), Got),
    must('catch(maybe(6, 5), error(E, _), true): E', Got, [[domain_error(not_less_than_zero, 5-6)]]).

claim_37 :-
    format("~n-- ~w~n", ['findall(t, ( setrand(rand(1, 2, 3)), random_between(1, 1000000, A), setrand(rand(1, 2, 3)), random_between(1, 1000000, B), A == B ), L)']),
    findall([L37], findall(t, (setrand(rand(1, 2, 3)), random_between(1, 1000000, A37), setrand(rand(1, 2, 3)), random_between(1, 1000000, B37), A37==B37), L37), Got),
    must('findall(t, ( setrand(rand(1, 2, 3)), random_between(1, 1000000, A), setrand(rand(1, 2, 3)), random_between(1, 1000000, B), A == B ), L): L', Got, [[[t]]]).

claim_38 :-
    format("~n-- ~w~n", ['findall(t, ( getrand(S), random_between(1, 1000000, A), setrand(S), random_between(1, 1000000, B), A == B ), L)']),
    findall([L38], findall(t, (getrand(S38), random_between(1, 1000000, A38), setrand(S38), random_between(1, 1000000, B38), A38==B38), L38), Got),
    must('findall(t, ( getrand(S), random_between(1, 1000000, A), setrand(S), random_between(1, 1000000, B), A == B ), L): L', Got, [[[t]]]).

%% ---- the helper every lesson here carries ------------------------------
%% REPEATED ON PURPOSE, in every file: a tutorial you can copy anywhere
%% and run. `must/3' IS WHY THESE FILES ARE TESTS: every claim is a goal
%% that has to hold, and `main' FAILS, naming both answers, where one
%% does not.
must(Label, Got, Want) :-
    (   Got == Want
    ->  format("   ~w = ~q~n", [Label, Got])
    ;   format("   ~w = ~q  BUT THIS LESSON SAYS ~q~n", [Label, Got, Want]),
        fail
    ).
