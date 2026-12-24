%% Attributed variables where swipl has nothing to compare with (5.2.0).
%%
%% What the predicates answer, when a hook runs, what is copied and how a constraint is
%% written are held to swipl 9.0.4 by test/files/attvar.pl and clpfd.pl. Here is the rest:
%%
%%   * programs of freeze/2, dif/2 and a small domain solver under a collection every 2000
%%     cells, with every collection putting the continuation through a freeze's form, with no
%%     environments and with none of the builtins done in place, and traced: one answer
%%   * the same, frozen every few inferences and taken up again; and library(clpfd), whose
%%     queue of what is still to be asked is a global that has to come with the machine
%%   * random constraints over small domains held to the answers found by trying every one
%%   * a thread, a green task and an isolated run; what a channel makes of an attribute
%%   * the toplevel's: the goals that wait are part of an answer
%%   * the knowledge base: a module's hook that another process consulted
%%   * a machine frozen inside a library's own helper, each turn a process that has loaded no
%%     library (5.3.1); and one term written very many times under one choice point
%%
%%     cocolog -s test/attvar.pl         from the checkout root
:- use_module('test/prelude.pl').

main :-
    scratch(D),
    programs(P), sh_join([D, '/p.pl'], F), fixture(F, P),
    one_answer(D, F),
    randoms(D),
    (   format(atom(Args), '--embed ~w/probe query true >/dev/null 2>&1', [D]), cocolog_run(Args, _, 0)
    ->  forall(member(N, [7, 60, 2000]), turns(D, F, N)), clp_turns(D), stored(D), helpers(D)
    ;   format("  SKIP this build carries no embedded store: make EMBED=0~n", [])
    ),
    apart(D), toplevel(D), globals(D), written(D),
    shl(['rm -rf ', D]),
    checks_done.

%% ---- the programs -----------------------------------------------------------------------
%%
%% q/1 is N queens by a goal that waits on two columns, r/1 a list of frozen sums, z/1 the
%% zebra by dif/2 and member/2 (three houses), d/1 the domains. Each builds what the
%% collector has to keep, and leaves garbage for it to take.
programs([ ':- set_prolog_flag(double_quotes, codes).',
      'dom:attr_unify_hook(D1, Y) :- ( attvar(Y), get_attr(Y, dom, D2) -> ord_intersection(D1, D2, D), D \\== [], ( D = [V] -> Y = V ; put_attr(Y, dom, D) ) ; var(Y) -> put_attr(Y, dom, D1) ; ord_memberchk(Y, D1) ).',
      'dom(X, L) :- list_to_ord_set(L, D), put_attr(Y, dom, D), X = Y.',
      'label([]).',
      'label([X|Xs]) :- ( get_attr(X, dom, D) -> member(X, D) ; true ), label(Xs).',
      'q(N, Qs) :- numlist(1, N, Is), length(Qs, N), doms(Qs, Is), safe(Qs), label(Qs).',
      'doms([], _).',
      'doms([X|Xs], L) :- dom(X, L), doms(Xs, L).',
      'safe([]).',
      'safe([Q|Qs]) :- apart(Qs, Q, 1), safe(Qs).',
      'apart([], _, _).',
      'apart([R|Rs], Q, D) :- freeze(Q, freeze(R, ( Q =\\= R, abs(Q-R) =\\= D ))), D1 is D+1, apart(Rs, Q, D1).',
      'r(N, S) :- sums(N, Xs, 0, S), freeze(S, true), bind(Xs, 1).',
      'sums(0, [], S, S) :- !.',
      'sums(N, [X|Xs], S0, S) :- freeze(X, S1 is S0+X), N1 is N-1, freeze(S1, sums(N1, Xs, S1, S)).',
      'bind(Xs, _) :- Xs == [], !.',
      'bind([X|Xs], I) :- X = I, I1 is I+1, ( var(Xs) -> true ; bind(Xs, I1) ).',
      'z(L) :- L = [_-A-X, _-B-Y, _-C-Z], alldif([A, B, C]), alldif([X, Y, Z]), member(_-red-dog, L), member(_-blue-U, L), dif(U, cat), member(_-green-_, L), member(_-_-cat, L), member(_-_-fox, L), dif(A, red), dif(C, blue).',
      'alldif([]).',
      'alldif([X|Xs]) :- maplist(dif(X), Xs), alldif(Xs).',
      'w(N) :- when(( ground(A+B) ; nonvar(C) ), Z = done), ( N > 1 -> A = 1, ( var(Z) -> true ; throw(early) ), B = 2 ; C = 3 ), Z == done.',
      'main :- findall(Q, q(5, Q), Qs), length(Qs, NQ), Qs = [Q1|_], findall(L, z(L), Ls), sort(Ls, Ss), length(Ss, NZ), r(60, S), w(1), w(2), print(a(NQ, Q1, NZ, S)), nl.',
      %% as a machine's: one goal whose state is attributed variables from end to end
      'm(Q, NZ, S) :- q(5, Q), z(L), ( L = [_-green-_|_] -> NZ = 1 ; NZ = 2 ), r(20, S), w(2).' ]).

one_answer(_, F) :-
    run_env('', F, main, A0), check('the programs answer', A0, 'a(10,[1,3,5,2,4],3,1830)'),
    forall(member(E-What, [ 'COCOLOG_GC_CELLS=2000'-'a collection every 2000 cells',
                            'COCOLOG_GC_CELLS=2000 COCOLOG_KMAT=1'-'each through a freeze''s form',
                            'COCOLOG_GC_CELLS=2000 COCOLOG_KMAT=2'-'each going on as a thawed one',
                            'COCOLOG_ENV=0'-'no environments', 'COCOLOG_INPLACE=0'-'no builtin in place',
                            'COCOLOG_FUSE=0 COCOLOG_GC_CELLS=5000'-'none fused' ]),
           ( run_env(E, F, main, A), check(What, A, A0) )),
    format(atom(T), '--trace run ~w main 2>/dev/null', [F]), cocolog_run(T, A9, _), check('traced', A9, A0).

run_env(E, F, G, A) :-
    cocolog(X), format(atom(C), '~w ~w run ~w ~w 2>&1', [E, X, F, G]), shell(C, A0, _), ( atom_concat(A, '\n', A0) -> true ; A = A0 ).

%% ---- constraints drawn at random, against every value tried --------------------------------------
%%
%% Five variables of domains within 0..4, ten constraints among them: dif/2 of two variables or
%% of two pairs, when/2 of a sum, a variable that is another, a value taken away, each put before
%% or after some of the variables are bound. The answers the constraints leave are those that a
%% plain search finds with each constraint asked once its variables are bound.
rnd([ ':- dynamic seed/1.',
      'r(N, X) :- retract(seed(S0)), S is (S0*1103515245 + 12345) mod 2147483648, assertz(seed(S)), X is (S // 65536) mod N.',
      'c(C) :- r(6, K), r(5, I), r(5, J), r(5, K1), r(5, K2), r(5, V), c(K, I, J, K1, K2, V, C).',
      'c(0, I, J, _, _, _, dif(I, J)) :- I =\\= J, !.',
      'c(1, I, J, K, L, _, dif2(I-J, K-L)) :- I-J \\== K-L, !.',
      'c(2, I, J, _, _, V, sum(I, J, V)) :- !.',
      'c(3, I, _, _, _, V, not(I, V)) :- !.',
      'c(4, I, J, _, _, _, less(I, J)) :- I =\\= J, !.',
      'c(_, I, J, _, _, V, either(I, J, V)).',
      'post(dif(I, J), T) :- arg2(I, J, T, X, Y), dif(X, Y).',
      'post(dif2(I-J, K-L), T) :- arg2(I, J, T, A, B), arg2(K, L, T, C, D), dif(f(A, B), f(C, D)).',
      'post(sum(I, J, V), T) :- arg2(I, J, T, X, Y), when(ground(X-Y), X+Y =\\= V).',
      'post(not(I, V), T) :- arg2(I, I, T, X, _), dif(X, V).',
      'post(less(I, J), T) :- arg2(I, J, T, X, Y), freeze(X, freeze(Y, X =\\= Y+1)).',
      'post(either(I, J, V), T) :- arg2(I, J, T, X, Y), when(( nonvar(X) ; nonvar(Y) ), ( integer(X), X =\\= V -> true ; integer(Y), Y =\\= V -> true ; dif(X-Y, V-V) )).',
      'ask(dif(I, J), T) :- arg2(I, J, T, X, Y), X \\== Y.',
      'ask(dif2(I-J, K-L), T) :- arg2(I, J, T, A, B), arg2(K, L, T, C, D), f(A, B) \\== f(C, D).',
      'ask(sum(I, J, V), T) :- arg2(I, J, T, X, Y), X+Y =\\= V.',
      'ask(not(I, V), T) :- arg2(I, I, T, X, _), X =\\= V.',
      'ask(less(I, J), T) :- arg2(I, J, T, X, Y), X =\\= Y+1.',
      'ask(either(I, J, V), T) :- arg2(I, J, T, X, Y), X-Y \\== V-V.',
      'arg2(I, J, T, X, Y) :- I1 is I+1, J1 is J+1, arg(I1, T, X), arg(J1, T, Y).',
      'bind([]). bind([X|Xs]) :- member(X, [0, 1, 2, 3, 4]), bind(Xs).',
      'one(S) :- retractall(seed(_)), assertz(seed(S)), findall(C, ( between(1, 10, _), c(C) ), Cs), length(Vs, 5), T =.. [t|Vs],',
      '    r(5, A), r(5, B), length(Before, 6), append(Before, After, Cs), rot(A, Vs, Order),',
      '    findall(T, ( maplist(at(T, post), Before), append(H, R, Order), length(H, B), !, bind(H), maplist(at(T, post), After), bind(R) ), L0),',
      '    findall(T, ( bind(Vs), maplist(at(T, ask), Cs) ), M0), sort(L0, L), sort(M0, M), length(L0, N0), length(M0, N1),',
      '    ( L == M, N0 =:= N1 -> true ; throw(wrong(S, Cs, N0, N1)) ).',
      'at(T, post, C) :- post(C, T).', 'at(T, ask, C) :- ask(C, T).',
      'rot(0, L, L) :- !.', 'rot(N, [H|T], L) :- append(T, [H], L1), N1 is N-1, rot(N1, L1, L).',
      'main(A, B) :- forall(between(A, B, S), one(S)), write(right(A, B)), nl.' ]).

randoms(D) :-
    section('constraints drawn at random, against every value tried'),
    sh_join([D, '/rnd.pl'], P), rnd(Ls), fixture(P, Ls),
    forall(member(Env-A-B-Says, [ ''-1-60-'60 sets of ten', 'COCOLOG_GC_CELLS=2000 '-61-75-'  a collection every 2000 cells',
                                  'COCOLOG_KMAT=2 COCOLOG_GC_CELLS=5000 '-76-85-'  and each going on as a thawed one' ]),
           (   cocolog(C), sh_join([Env, 'timeout 110 ', C, ' run ', P, ' "main(', A, ',', B, ')" 2>&1 | head -n 1'], Cmd),
               shell(Cmd, Got, _), sh_join(['right(', A, ',', B, ')'], Want), check(Says, Got, Want) )).

%% ---- turns ----------------------------------------------------------------------------------------
turns(D, F, N) :-
    sh_join(['a machine frozen every ', N, ' inferences among them'], T), section(T),
    cocolog(C), sh_join([D, '/t', N], K), sh_join([C, ' --embed ', K, ' '], Base),
    shl([Base, 'consult ', F, ' > /dev/null 2>&1']),
    ( N =:= 7 -> G = '( z(L), w(1), w(2) )' ; G = '( m(Q, NZ, S), freeze(X, true) )' ),
    sh_join([C, ' run ', F, ' "forall(', G, ', ( print(', G, '), nl ))" 2>&1 | sed "s/_G[0-9]*/_/g"'], Cw), shell(Cw, Want0, _), ( atom_concat(Want, '\n', Want0) -> true ; Want = Want0 ),
    shl([Base, 'start one "', G, '" > /dev/null 2>&1; timeout 110 ', Base, '--answers 0 --steps ', N, ' work w one > /dev/null 2>&1']),
    shl_atom([Base, 'answers one 2>&1 | sed -n "s/^ *[0-9][0-9]*\\. //p" | sed "s/_G[0-9]*/_/g"'], Got),
    check('the answers', Got, Want).

%% clpfd's test program under collections too, and a query of it turn by turn; and a program's own
%% globals of both kinds, over turns
clp_turns(D) :-
    section('library(clpfd), collected and turn by turn'),
    run_env('', 'test/files/clpfd.pl', main, A0),
    forall(member(E, ['COCOLOG_GC_CELLS=20000', 'COCOLOG_GC_CELLS=20000 COCOLOG_KMAT=2', 'COCOLOG_ENV=0']),
           ( run_env(E, 'test/files/clpfd.pl', main, A), ( A == A0 -> R = same ; R = other ), check(E, R, same) )),
    sh_join([D, '/clp.pl'], F),
    fixture(F, [ ':- use_module(library(clpfd)).', 'queens(N, Qs) :- length(Qs, N), Qs ins 1..N, safe(Qs), labeling([ff], Qs).', 'safe([]).', 'safe([Q|Qs]) :- no_attack(Q, Qs, 1), safe(Qs).',
                 'no_attack(_, [], _).', 'no_attack(Q, [Q1|Qs], D) :- Q #\\= Q1, abs(Q-Q1) #\\= D, D1 is D+1, no_attack(Q, Qs, D1).',
                 'count(0) :- !.', 'count(N) :- N1 is N-1, count(N1).',
                 'both(A, B, C, D) :- atom_string(s, S), nb_setval(kept, f(_, S, 1r3)), b_setval(linked, g(X)), nb_setval(ground, q([], 0)), nb_getval(ground, G), setarg(1, G, [X]),',
                 '    count(3000), X = 1, nb_getval(kept, A), b_getval(linked, B), nb_getval(ground, D), ( b_setval(linked, h), setarg(2, D, 7), count(3000), fail ; b_getval(linked, C), nb_getval(ground, D1), D1 == D ).' ]),
    cocolog(C), sh_join([C, ' --embed ', D, '/clp '], Base),
    shl([Base, '--quiet consult ', F, ' > /dev/null 2>&1']),
    forall(member(N-G-Want, [ 700-'use_module(library(clpfd)), queens(5, _)'-10, 5000-'use_module(library(clpfd)), queens(6, _)'-4 ]),
           (   shl([Base, 'start c "', G, '" > /dev/null 2>&1; timeout 110 ', Base, '--answers 0 --steps ', N, ' work w c > /dev/null 2>&1']),
               shl_atom([Base, 'answers c 2>&1 | grep -c "queens(.,\\["'], Got), sh_join([G, ', ', N, ' inferences a turn'], Says), atom_number(Got, NG), check(Says, NG, Want) )),
    shl([Base, 'start g "both(A, B, C, D)" > /dev/null 2>&1; timeout 60 ', Base, '--answers 0 --steps 500 work w g > /dev/null 2>&1']),
    shl_atom([Base, 'answers g 2>&1 | head -n 1 | sed "s/_G[0-9]*/_/g"'], Got2), check('globals of both kinds, linked, changed in place and undone', Got2, '  1. both(f(_,"s",1r3),g(1),g(1),q([1],0))').

%% ---- the knowledge base: the hooks are clauses, and another process's ------------------------------------
stored(D) :-
    section('the knowledge base'),
    sh_join([D, '/dom.pl'], F),
    fixture(F, [ ':- module(small, [dom/2]).', 'dom(X, L) :- put_attr(X, small, L).',
                 'attr_unify_hook(L, Y) :- ( var(Y) -> true ; memberchk(Y, L) ).', 'attribute_goals(X) --> { get_attr(X, small, L) }, [dom(X, L)].' ]),
    sh_join(['--embed ', D, '/kb'], E),
    sh_join([E, ' consult ', F], Run), cocolog_out(Run, _),
    q(E, 'findall(X, ( dom(X, [1, 2]), member(X, [0, 1, 2, 3]) ), L)', 'L', A1), check('a process that consulted nothing: a module''s hook', A1, '[1,2]'),
    q(E, 'dom(X, [1, 2]), copy_term(X, Y, G), G = [dom(Z, L)], ( Z == Y -> R = L ; R = other )', 'R', A2), check('  its goals', A2, '[1,2]'),
    q(E, 'freeze(X, true), assertz(kept(X)), kept(Y), ( attvar(Y) -> R = attributed ; R = plain )', 'R', A3), check('a clause keeps no attribute', A3, plain),
    q(E, 'freeze(X, assertz(woken(X))), X = 1, zigurat_rollback, ( catch(woken(_), _, fail) -> R = stays ; R = gone )', 'R', A4), check('what a hook wrote is rolled back', A4, gone),
    %% a record keeps its attributes, and a process that has not called dif/2 yet its hooks (5.3.0)
    q(E, 'dif(X, a), recordz(gone, 1), zigurat_rollback, recordz(kept, X), recordz(kept, b, R1), assertz(ref(R1)), ( recorded(gone, _) -> G = stays ; G = gone )', 'G', A5), check('a record goes with its transaction', A5, gone),
    q(E, 'recorded(kept, X), !, ( X = a -> R = took ; R = refused )', 'R', A6), check('and comes to the next process with what its variable waits for', A6, refused),
    q(E, 'ref(Ref), erase(Ref), findall(x, recorded(kept, _), L), length(L, R)', 'R', A7), check('which erases one by its reference', A7, '1'),
    q(E, 'use_module(library(clpfd)), in(X, ..(1, 3)), in(Y, ..(0, 5)), #>(X, Y), recordz(clp, X-Y)', 'yes', A8), check('a constraint among them', A8, yes),
    q(E, 'recorded(clp, X-Y), X = 1, R = Y', 'R', A9), check('answers in a process that did not load library(clpfd)', A9, '0').

%% ---- each turn a process of its own ------------------------------------------------------------
%%
%% A turn may end inside a library's helper, whose name the machine then holds: the next process
%% has read no library until somebody names one. Through 5.3.0 such a query ended with an unknown
%% procedure, dif:'...'/3 or clpfd_get/5. And a clause that library(clpfd) rewrote as the file was
%% read says clpfd:clpfd_in(X, D), which another process's query runs.
helpers(D) :-
    section('a machine frozen in a library''s helper, and taken up by another process'),
    sh_join([D, '/hp.pl'], F),
    fixture(F, [ ':- use_module(library(clpfd)).',
                 'w(X) :- dif(X, 2), when(ground(X), true), freeze(X, X > 1), member(X, [1, 2, 3, 4]).',
                 'd(X, Y) :- X in 1..3, Y #= X * 2, member(X, [2, 5, 3]).' ]),
    cocolog(C), sh_join([C, ' --embed ', D, '/hp '], Base),
    shl([Base, '--quiet consult ', F, ' > /dev/null 2>&1']),
    forall(member(N-G-Want, [ 7-'w(X)'-'w(3)\nw(4)', 23-'w(X)'-'w(3)\nw(4)', 97-'d(X,Y)'-'d(2,4)\nd(3,6)' ]),
           (   shl([Base, 'start m "', G, '" > /dev/null 2>&1']),
               shl_atom(['n=0; while [ $n -lt 400 ]; do n=$((n+1)); timeout 60 ', Base, '--steps ', N, ' step m 2>&1 | grep -q suspended || break; done; echo $n'], Ts),
               shl_atom([Base, 'answers m 2>&1 | sed -n "s/^ *[0-9][0-9]*\\. //p"'], Got),
               sh_join([G, ', ', N, ' inferences a turn'], Says), check(Says, Got, Want),
               ( atom_number(Ts, NT), NT > 8 -> T = many ; T = Ts ), check('  over many turns', T, many) )),
    sh_join(['--embed ', D, '/hp'], E),
    q(E, 'findall(X-Y, d(X, Y), L)', 'L', A1), check('and in a query', A1, '[2-4,3-6]').

%% ---- one term written very many times under one choice point ------------------------------------
%%
%% What a write put aside was kept for each of them, though backtracking puts back the first
%% alone (5.3.1): the trail and the heap grew with the writes.
written(D) :-
    section('one term written again and again under one choice point'),
    sh_join([D, '/wr.pl'], P),
    fixture(P, [ 'put(0, _) :- !.', 'put(N, X) :- length(L, 50), put_attr(X, m, N-L), N1 is N-1, put(N1, X).',
                 'set(0, _) :- !.', 'set(N, T) :- length(L, 50), setarg(1, T, N-L), N1 is N-1, set(N1, T).',
                 'main :- put_attr(X, m, first), T = f(first), t(X, T), get_attr(X, m, A), print(A-T), nl.',
                 't(X, T) :- ( put(100000, X), set(100000, T), garbage_collect, statistics(trailused, U), statistics(globalused, G), ( U < 100000, G < 4000000 -> print(small) ; print(U-G) ), nl, fail ; true ).' ]),
    sh_join(['run ', P, ' main'], Args), cocolog_out(Args, Out), atom_codes(OutA, Out),
    check('what it holds, and what is put back', OutA, 'small\nfirst-f(first)\n').

q(E, Goal, Var, Got) :- cocolog(C), shl_atom(['timeout 60 ', C, ' ', E, ' query "', Goal, ', write(', Var, '), nl" 2>&1 | head -n 1'], Got).

%% ---- a thread, a task, an isolated run ------------------------------------------------------------------
apart(D) :-
    section('threads, tasks and isolated runs'),
    sh_join([D, '/apart.pl'], P),
    fixture(P, [ ':- use_module(library(thread)).',
                 'solve(L) :- findall(X, ( dif(X, 2), freeze(X, X > 0), member(X, [0, 1, 2, 3]) ), L).',
                 'six(S) :- findall(F, ( member(_, [a, b, c, d, e, f]), go(( solve(L), yield, solve(L) ), F) ), Fs), findall(L, ( member(F, Fs), await(F, ( solve(L), _ )) ), Ls), sort(Ls, S).',
                 'sent(R) :- channel(2, C), freeze(X, true), channel_send(C, f(X)), channel_recv(C, f(Y)), ( attvar(Y) -> R = attributed ; R = plain ).',
                 'one(1) :- thread_create(( solve(L), L == [1, 3] ), T), thread_join(T, S), print(S), nl.',
                 'one(2) :- async_run(six(_), six(S)), print(S), nl.',
                 'one(3) :- run_isolated(( solve(L), L == [1, 3] ), S), print(S), nl.',
                 'one(4) :- async_run(sent(_), sent(R)), print(R), nl.',
                 'one(5) :- async_run(( freeze(X, ( yield, nb_setval(woken, X) )), yield, X = 7, yield ), _), nb_getval(woken, V), print(V), nl.',
                 'main :- use_module(library(attvar)), use_module(library(dif)), forall(between(1, 5, N), catch(one(N), E, ( print(E), nl ))).' ]),
    sh_join(['-s ', P], Args), cocolog_out(Args, Out), atom_codes(OutA, Out),
    check('each has its own', OutA, 'true\n[[1,3]]\ntrue\nattributed\n7\n'),
    %% a term that crosses as text takes the attributes of its variables along (5.3.0)
    sh_join([D, '/cross.pl'], P2),
    fixture(P2, [ ':- use_module(library(thread)).',
                  'takes(X, V, A) :- ( X = V -> A = took ; A = refused ).',
                  't(1, A) :- dif(X, a), thread_create(( takes(X, a, S), write(S), write(\' \') ), T), thread_join(T, A).',
                  't(2, S) :- async_run(( dif(X, a), channel(3, Ch), channel_send(Ch, f(X)), channel_recv(Ch, f(Y)), takes(Y, a, A), takes(Y, b, B), takes(X, a, C), nb_setval(two, A-B-C) )), nb_getval(two, S).',
                  't(3, S) :- async_run(( dif(X, Y), go(( X = 1, takes(Y, 1, A) ), F), await(F, ( _, takes(_, _, A) )), nb_setval(three, A) )), nb_getval(three, S).',
                  't(4, S) :- async_run(( dif(X, a), go(takes(X, a, _), F), await(F, takes(_, _, A)), nb_setval(four, A) )), nb_getval(four, S).',
                  't(5, A) :- async_run(( go(freeze(_, nb_setval(woke, yes)), F), await(F, freeze(Z, _)), ( attvar(Z) -> S = waits ; S = plain ), Z = 1, nb_getval(woke, W), nb_setval(five, S-W) )), nb_getval(five, A).',
                  't(6, A) :- thread_create(( dif(Q, a), throw(b(Q)) ), T), thread_join(T, exception(b(X))), takes(X, a, A).',
                  't(7, A) :- run_isolated(( dif(X, Y), X = 1, takes(Y, 1, A0), A0 == refused ), A).',
                  't(8, A) :- put_attr(X, foo, v(W)), thread_create(( W = 2, get_attr(X, foo, V), V == v(2) ), T), thread_join(T, A).',
                  'main :- forall(between(1, 8, N), ( catch(t(N, A), E, A = E) -> print(A), nl ; write(no), nl )).' ]),
    sh_join(['-s ', P2], Args2), cocolog_out(Args2, Out2), atom_codes(OutB, Out2),
    check('and what crosses keeps its attributes', OutB, 'refused true\nrefused-took-refused\nrefused\nrefused\nwaits-yes\nrefused\ntrue\ntrue\n').

%% ---- the toplevel ------------------------------------------------------------------------------------------
toplevel(D) :-
    section('the toplevel says what still waits'),
    sh_join([D, '/in'], I),
    fixture(I, [ 'freeze(X, foo(X)).', 'dif(X, a), Y = f(X).', 'when(ground(X+Z), true).', 'freeze(X, true), X = 1.' ]),
    cocolog(C), sh_join(['timeout 60 ', C, ' < ', I, ' 2>&1 | grep -v "^ *$"'], Cmd), shell(Cmd, Out, _),
    forall(member(W, [ 'freeze(X,foo(X))', 'Y = f(X)', 'dif(X,a)', 'when(ground(X+Z),true)', 'X = 1' ]),
           ( ( sub_atom(Out, _, _, _, W) -> G = said ; G = Out ), check(W, G, said) )).

%% ---- globals: exception/3 -------------------------------------------------------------------------------------
globals(D) :-
    section('exception/3, of a global that nobody set'),
    sh_join([D, '/ex.pl'], P),
    fixture(P, [ ':- multifile user:exception/3.', 'user:exception(undefined_global_variable, K, A) :- ex(K, A).',
                 'ex(made, retry) :- b_setval(made, 5).', 'ex(kept, retry) :- nb_setval(kept, 6).', 'ex(none, fail).', 'ex(lied, retry).',
                 't(G) :- catch(( G -> print(G) ; write(no) ), error(F, _), print(F)), nl.',
                 'main :- t(b_getval(made, _)), t(nb_getval(kept, _)), t(nb_getval(kept, _)), t(nb_getval(none, _)), t(b_getval(lied, _)), t(nb_getval(other, _)), t(nb_current(other2, _)).' ]),
    sh_join(['run ', P, ' main'], Args), cocolog_out(Args, Out), atom_codes(OutA, Out),
    check('it may set it, fail, or leave the error', OutA, 'b_getval(made,5)\nnb_getval(kept,6)\nnb_getval(kept,6)\nno\nexistence_error(variable,lied)\nexistence_error(variable,other)\nno\n').
