%% Tabling and delimited continuations, where swipl has nothing to compare with (5.1.0).
%%
%% What a tabled predicate answers, its modes, the declaration's errors, tnot/1, reset/3 and
%% shift/1 are held to swipl 9.0.4 by test/files/tabling.pl and shift_reset.pl. Here is the
%% rest:
%%
%%   * random programs of four predicates that call one another, each call's answers held to
%%     the fixpoint a bottom-up evaluation finds, each answer once; and again where an
%%     exception ends an evaluation at a random moment and the call is made again
%%   * the same under a collection every 2000 cells, and with every collection putting the
%%     continuation through a freeze's form
%%   * what an exception caught INSIDE an evaluation leaves of the tables it ended
%%   * a machine frozen at every step while its tables are being filled, by processes of
%%     their own
%%   * the knowledge base: a process that consulted nothing calls a tabled predicate, a file
%%     that no longer tables one, a declaration rolled back; embedded, over the wire and
%%     over HTTP, where the call itself is what finds it out
%%   * a goal that waits on a variable of a call the table suspends (5.3.1), which swipl loses
%%   * a green task's tables, a thread's and an isolated run's are their own
%%   * and a program that `initialization(main, main)' starts is not started again by the
%%     threads it makes
%%
%%     cocolog -s test/tabling.pl        from the checkout root
:- use_module('test/prelude.pl').
:- use_module(library(thread)).

main :-
    scratch(D),
    random_programs(D), given_up, waiting(D), tasks, continuations, started_once(D),
    (   format(atom(Args), '--embed ~w/probe query true >/dev/null 2>&1', [D]), cocolog_run(Args, _, 0)
    ->  sh_join([D, '/turns.pl'], P), program(Ls), fixture(P, Ls),
        forall(member(N, [3, 40, 2000]), turns(D, P, N)),
        sh_join(['--embed ', D, '/kb'], Embed), stored(D, embedded, Embed)
    ;   format("  SKIP this build carries no embedded store: make EMBED=0~n", [])
    ),
    over_the_wire(D),
    shl(['rm -rf ', D]),
    checks_done.

%% ---- random programs against a fixpoint -------------------------------------------------
%%
%% p0 to p3, each of one to three rules of one to three literals over them and two relations
%% of facts, a literal's arguments the other way round one time in four; and `trip', which
%% throws at a call of it that is drawn, or never. Twenty-four calls a program, the variant
%% of one answered from the table or inside another's.
rnd([ ':- dynamic([rule/2, fact/1, seed/1, left/1, e0/2, e1/2, p0/2, p1/2, p2/2, p3/2]).',
      ':- table p0/2, p1/2, p2/2, p3/2.',
      'r(N, X) :- retract(seed(S0)), S is (S0*1103515245 + 12345) mod 2147483648, assertz(seed(S)), X is (S // 65536) mod N.',
      'gen(Seed) :- retractall(seed(_)), assertz(seed(Seed)), retractall(rule(_, _)), retractall(fact(_)),',
      '    forall(member(P, [p0, p1, p2, p3, e0, e1]), ( H =.. [P, _, _], retractall(H) )),',
      '    forall(between(1, 6, _), ( r(5, A), r(5, B), assertz(e0(A, B)) )),',
      '    forall(between(1, 3, _), ( r(5, A), r(5, B), assertz(e1(A, B)) )),',
      '    forall(member(P, [p0, p1, p2, p3]), ( r(3, K), forall(between(0, K, _), mkrule(P)) )).',
      'mkrule(P) :- r(3, L0), L is L0 + 1, body(L, X, Y, B), H =.. [P, X, Y], assertz(rule(H, B)), assertz((H :- B)).',
      'body(1, X, Y, G) :- !, lit(X, Y, G).',
      'body(N, X, Y, (G, B)) :- lit(X, Z, G), N1 is N-1, body(N1, Z, Y, B).',
      'lit(X, Y, G) :- r(7, K), nth0(K, [e0, e1, p0, p1, p2, p3, e0], F), r(4, D), ( D =:= 0 -> G0 =.. [F, Y, X] ; G0 =.. [F, X, Y] ),',
      '    r(3, T), ( T =:= 0 -> G = (trip, G0) ; T =:= 1 -> G = (G0, trip) ; G = G0 ).',
      'trip :- left(N), N > 0, !, retract(left(N)), N1 is N-1, assertz(left(N1)), ( N1 =:= 0 -> throw(trip) ; true ).',
      'trip.',
      'fix :- findall(H, ( rule(H, B), holds(B), \\+ fact(H) ), L0), sort(L0, L), ( L == [] -> true ; forall(member(F, L), assertz(fact(F))), fix ).',
      'holds((A, B)) :- !, holds(A), holds(B).',
      'holds(trip) :- !.',
      'holds(G) :- functor(G, N, _), ( memberchk(N, [e0, e1]) -> call(G) ; fact(G) ).',
      'calls(Cs) :- findall(C, ( member(P, [p0, p1, p2, p3]), member(X-Y, [_-_, 1-_, _-2, 3-3, Z-Z, 0-_]), C =.. [P, X, Y] ), Cs).',
      'rot(0, L, L) :- !.',
      'rot(N, [H|T], L) :- append(T, [H], L1), N1 is N-1, rot(N1, L1, L).',
      'answers(C, L) :- r(60, K), retractall(left(_)), assertz(left(K)), again(C, L).',
      'again(C, L) :- catch(( ( r(2, 0) -> \\+ \\+ once(C) ; true ), findall(C, C, L0) ), trip, L0 = trip), !, ( L0 == trip -> again(C, L) ; L = L0 ).',
      'again(C, L) :- findall(C, C, L).',
      'one(Seed) :- gen(Seed), fix, abolish_all_tables, calls(Cs0), R is Seed mod 24, rot(R, Cs0, Cs), forall(member(C, Cs), right(Seed, C)).',
      'right(Seed, C) :- answers(C, L0), length(L0, N0), sort(L0, L1), length(L1, N1), findall(C, fact(C), M0), sort(M0, M1),',
      '    ( L1 == M1, N0 == N1 -> true ; throw(wrong(Seed, C, L0, M1)) ).',
      'main(A, B) :- forall(between(A, B, S), one(S)), write(right(A, B)), nl.' ]).

%% ---- what waits on a suspended call's variables ------------------------------------------
%%
%% The rest of a clause is kept where it calls the table it is filling, and goes on with each
%% answer: its variables keep what waits for them (5.3.1). Through 5.3.0, as in swipl, they
%% came back plain, and `dif(Y, 1)' let 1 by.
waiting(D) :-
    section('a goal that waits, across a call of the table being filled'),
    sh_join([D, '/w.pl'], P),
    fixture(P, [ ':- table p/1, q/1.', 'e(1,2). e(2,3). e(3,1).',
                 'p(X) :- dif(Y, 1), p(Z), e(Z,W), member(Y, [1,W]), X = Y.', 'p(1).',
                 'q(X) :- freeze(Y, assertz(woke(Y))), q(Z), Z < 3, Y is Z + 1, X = Y.', 'q(1).', ':- dynamic woke/1.',
                 'main :- findall(X, p(X), L), msort(L, S), findall(X, q(X), L1), msort(L1, S1), findall(X, woke(X), W), print([S, S1, W]), nl.' ]),
    sh_join(['run ', P, ' main'], A), cocolog_out(A, Out), atom_codes(OutA, Out),
    check('dif/2 and freeze/2', OutA, '[[1,2,3],[1,2,3],[2,3]]\n').

random_programs(D) :-
    section('random programs that call one another, against a bottom-up fixpoint'),
    sh_join([D, '/rnd.pl'], P), rnd(Ls), fixture(P, Ls),
    forall(member(Env-A-B-Says, [ ''-1-250-'250 programs, 24 calls of each',
                                  'COCOLOG_GC_CELLS=2000 '-251-310-'  a collection every 2000 cells',
                                  'COCOLOG_KMAT=1 COCOLOG_GC_CELLS=2000 '-311-350-'  each through a freeze''s form',
                                  'COCOLOG_KMAT=2 COCOLOG_GC_CELLS=2000 '-351-390-'  and going on from it' ]),
           (   cocolog(C), sh_join([Env, 'timeout 100 ', C, ' run ', P, ' "main(', A, ',', B, ')" 2>&1 | head -n 1'], Cmd),
               shell(Cmd, Got, _), sh_join(['right(', A, ',', B, ')'], Want), check(Says, Got, Want) )).

%% ---- an exception inside an evaluation --------------------------------------------------------
:- dynamic boom/0, calm/0.
:- table a/1, b/1, c/1, d/1, k/1.
%% b waits for a when an exception ends b's work; a goes on, and calls b again: b's clauses are
%% run again, as nobody knows what they had left
a(X) :- catch(b(X), big, fail).
a(X) :- retract(boom), b(X).
a(1).
b(X) :- a(Y), X is Y+1, X < 4.
b(X) :- ( boom -> throw(big) ; X = 7 ).
%% ... and does not: a's table is whole, d's is not kept, and a call of it after fills it
c(X) :- catch(d(X), big, fail).
c(1).
d(X) :- c(Y), X is Y+1, X < 4.
d(X) :- ( calm -> X = 9 ; throw(big) ).
k(X) :- member(X, [1, 2, 3]), ( X =:= 3, boom -> throw(big) ; true ).

given_up :-
    section('an exception that is caught inside an evaluation'),
    assertz(boom),
    all(a(_), A1), check('the table it ended is filled again where it is called again', A1, [a(1), a(2), a(3), a(7)]),
    all(b(_), B1), check('  and is whole', B1, [b(2), b(3), b(7)]),
    all(c(_), C1), check('where it is not, the one that caught it is whole', C1, [c(1)]),
    assertz(calm),
    all(d(_), D1), check('  and the other''s next call fills it', D1, [d(2), d(9)]),
    assertz(boom),
    catch(all(k(_), _), E, true), check('one that nobody caught', E, big),
    retractall(boom),
    all(k(_), K1), check('  and the call made again', K1, [k(1), k(2), k(3)]).
all(G, L) :- findall(G, G, L0), sort(L0, L).

%% ---- tasks, threads, isolated runs -------------------------------------------------------------
:- table hop/2, slow/1.
hop(X, Y) :- hop(X, Z), step(Z, Y).
hop(X, Y) :- step(X, Y).
step(X, Y) :- between(1, 40, X), Y is X mod 40 + 1.
%% a task that gives the others their turn in the middle of filling it
slow(X) :- between(1, 30, X), yield.
hops(I, N) :- findall(Y, hop(I, Y), L), length(L, N).
slows(N) :- findall(X, slow(X), L), length(L, N).

tasks :-
    section('each task, thread and isolated run has its own tables'),
    async_run(tasked(_), tasked(Rs)), check('eight tasks and three that yield', Rs, [40, 40, 40, 40, 40, 40, 40, 40, 30, 30, 30]),
    channel_new(C), findall(T, ( between(1, 4, I), thread_create(( hops(I, N), channel_send(C, N) ), T) ), Ts),
    findall(N, ( member(_, Ts), channel_recv(C, N) ), Ns), forall(member(T, Ts), thread_join(T, _)), check('four threads', Ns, [40, 40, 40, 40]),
    run_isolated(hops(7, 40), S), check('an isolated run', S, true).
tasked(Rs) :-
    findall(F, ( between(1, 8, I), go(hops(I, _), F) ), F1), findall(F, ( between(1, 3, _), go(slows(_), F) ), F2),
    append(F1, F2, Fs), findall(N, ( member(F, Fs), await(F, G), ( G = hops(_, N) ; G = slows(N) ) ), Rs).

%% ---- continuations ----------------------------------------------------------------------------
continuations :-
    section('continuations'),
    reset(deep(100000, N), up, C), call(C), check('one of a hundred thousand frames', N, 100000),
    ( reset(\+ ( shift(n(X)), X > 5 ), n(_), C2) -> true ; C2 = none ), X = 3, ( call(C2) -> A2 = holds ; A2 = 'does not' ), check('inside \\+/1: the rest of the negation, which holds of nothing', A2, 'does not'),
    catch(shift(nobody), E, true), E = error(F, _), check('one that nobody waits for', F, existence_error(reset, nobody)),
    findall(V, ( reset(( member(V, [1, 2, 3]), shift(v) ), v, C3), call(C3) ), Vs), check('its choices are the goal''s', Vs, [1, 2, 3]),
    garbage_collect, reset(( length(L, 3), shift(g), L = [a|_] ), g, C4), garbage_collect, call(C4), garbage_collect, L = [_, B5, C5], var(B5), var(C5), B5 = b, C5 = c, check('across collections', L, [a, b, c]) -> true ; check(continuations, failed, ran).
deep(0, 0) :- !, shift(up).
deep(N, M) :- N1 is N-1, deep(N1, M1), M is M1+1.

%% ---- a program's main, and its threads -----------------------------------------------------------
started_once(D) :-
    section('initialization(main, main) and the threads it starts'),
    sh_join([D, '/once.pl'], P),
    fixture(P, [ ':- initialization(go, main).', ':- use_module(library(thread)).',
                 'go :- write(go), nl, thread_create(one, T), thread_join(T, S), write(S), nl, run_isolated(one, S1), write(S1), nl.',
                 'one :- write(one), nl.' ]),
    cocolog(C), sh_join(['timeout 20 ', C, ' -s ', P, ' 2>&1 | head -n 12 | tr ''\\n'' '' '''], Cmd), shell(Cmd, Out, _),
    check('it runs once', Out, 'go one true one true ').

%% ---- turns -----------------------------------------------------------------------------------------
program([ ':- table path/2, sp(_, _, min), a/2, b/2.',
          'path(X, Y) :- path(X, Z), edge(Z, Y).', 'path(X, Y) :- edge(X, Y).',
          'sp(X, Y, 1) :- edge(X, Y).', 'sp(X, Y, N) :- sp(X, Z, M), edge(Z, Y), N is M+1.',
          'edge(a, b). edge(b, c). edge(c, a). edge(c, d). edge(d, "str"). edge("str", 3.5). edge(3.5, 1r3). edge(1r3, f(_, 999999999999999999)).',
          'a(X, Y) :- edge(X, Y). a(X, Y) :- b(X, Z), edge(Z, Y).', 'b(X, Y) :- a(X, Z), edge(Z, Y).',
          'q1(X) :- path(a, X).', 'q2(X-N) :- sp(a, X, N).', 'q3(X) :- b(a, X).', 'q4(X-Y) :- path(a, X), sp(X, Y, N), N =:= 2.' ]).
turns(D, P, N) :-
    sh_join(['a machine frozen every ', N, ' inferences while its tables are filled'], T), section(T),
    cocolog(C), sh_join([D, '/t', N], K), sh_join([C, ' --embed ', K, ' '], Base),
    shl([Base, 'consult ', P, ' > /dev/null 2>&1']),
    ( N =:= 3 -> Gs = [q1, q2] ; Gs = [q1, q2, q3, q4] ),
    forall(member(G, Gs),
           (   sh_join([C, ' run ', P, ' "forall(', G, '(X), ( print(', G, '(X)), nl ))" 2>&1 | sed "s/_G[0-9]*/_/g" | sort'], Cw), shell(Cw, Want, _),
               shl([Base, 'start ', G, ' "', G, '(X)" > /dev/null 2>&1; timeout 100 ', Base, '--answers 0 --steps ', N, ' work w ', G, ' > /dev/null 2>&1']),
               shl_atom([Base, 'answers ', G, ' 2>&1 | sed -n "s/^ *[0-9][0-9]*\\. //p" | sed "s/_G[0-9]*/_/g" | sort'], Got),
               check(G, Got, Want) )).

%% ---- the knowledge base ------------------------------------------------------------------------------
kb([ ':- table path/2, sp(_, _, min).',
     'path(X, Y) :- path(X, Z), edge(Z, Y).', 'path(X, Y) :- edge(X, Y).',
     'sp(X, Y, 1) :- edge(X, Y).', 'sp(X, Y, N) :- sp(X, Z, M), edge(Z, Y), N is M+1.',
     'edge(a, b).', 'edge(b, c).', 'edge(c, a).', 'edge(c, d).', 'main.' ]).
kb_less([ ':- table sp(_, _, min).',
     'path(X, Y) :- edge(X, Z), Z \\== a, path(Z, Y).', 'path(X, Y) :- edge(X, Y).',
     'sp(X, Y, 1) :- edge(X, Y).', 'sp(X, Y, N) :- sp(X, Z, M), edge(Z, Y), N is M+1.',
     'edge(a, b).', 'edge(b, c).', 'edge(c, a).', 'edge(c, d).', 'main.' ]).

stored(D, How, E) :-
    sh_join(['the knowledge base, ', How], T), section(T),
    sh_join([D, '/kb.pl'], F), kb(Ls), fixture(F, Ls), sh_join([E, ' run ', F, ' main'], Run), cocolog_out(Run, _),
    q(E, 'findall(X, path(a, X), L0), sort(L0, L)', 'L', A1), check('a process that consulted nothing: a left recursion', A1, '[a,b,c,d]'),
    q(E, 'findall(X-N, sp(a, X, N), L0), sort(L0, L)', 'L', A2), check('  a table of modes', A2, '[a-3,b-1,c-2,d-3]'),
    q(E, 'async_run(( go(( findall(X, path(a, X), L0), length(L0, N) ), F), await(F, ( _, length(_, M) )) ), ( _, await(_, ( _, length(_, M) )) ))', 'M', A3), check('  the first call a green task''s', A3, '4'),
    q(E, 'run_isolated(( findall(X, path(a, X), L0), length(L0, 4) ), S)', 'S', A4), check('  and an isolated run''s', A4, true),
    cocolog_out(Run, _),
    q(E, 'findall(X, clause(\'\\$tabled\'(X, _), true), L), length(L, N)', 'N', A5), check('consulted again, declared once', A5, '2'),
    q(E, 'findall(H, ( member(P, [path(_, _), edge(_, _)]), predicate_property(P, tabled(H)) ), L)', 'L', A6), check('the property', A6, '[variant]'),
    kb_less(Ls2), fixture(F, Ls2), cocolog_out(Run, _),
    q(E, '( predicate_property(path(_, _), tabled) -> A = tabled ; A = not ), findall(X, path(a, X), L0), sort(L0, L)', 'A-L', A7), check('the file no longer tables it', A7, 'not-[a,b,c,d]'),
    q(E, 'findall(X-N, sp(a, X, N), L0), sort(L0, L)', 'L', A8), check('  and does the other', A8, '[a-3,b-1,c-2,d-3]'),
    q(E, 'table(edge/2), zigurat_rollback, ( predicate_property(edge(_, _), tabled) -> A = tabled ; A = not ), findall(X, edge(c, X), L)', 'A-L', A9), check('declared by a goal and rolled back', A9, 'not-[a,d]'),
    q(E, 'table(edge/2)', 'yes', A10), check('declared by a goal', A10, yes),
    q(E, '( predicate_property(edge(_, _), tabled) -> A = tabled ; A = not ), untable(edge/2)', 'A', A11), check('  another process''s', A11, tabled),
    q(E, '( predicate_property(edge(_, _), tabled) -> A = tabled ; A = not )', 'A', A12), check('  which untabled it', A12, not).

q(E, Goal, Var, Got) :- cocolog(C), shl_atom(['timeout 60 ', C, ' ', E, ' query "', Goal, ', write(', Var, '), nl" 2>&1 | head -n 1'], Got).

over_the_wire(D) :-
    ( getenv('ZIGURAT_HOST', Host) -> true ; Host = '127.0.0.1' ),
    ( getenv('ZIGURAT_PORT', Port) -> true ; Port = 2160 ),
    ( getenv('ZEYTUN_PORT', Z) -> true ; Z = 2190 ),
    cocolog(C),
    sh_join(['timeout 20 ', C, ' --host ', Host, ' --tcp ', Port, ' --timeout 10 --kb tabling_case list >/dev/null 2>&1'], Probe),
    (   sh_exit(Probe, 0)
    ->  sh_join(['--host ', Host, ' --tcp ', Port, ' --timeout 60 --kb tabling_case'], E),
        sh_join(['timeout 60 ', C, ' ', E, ' forget >/dev/null 2>&1'], Forget),
        sh_exit(Forget, _), stored(D, 'over the wire', E),
        sh_exit(Forget, _), over_http(D, E, Host, Z),
        sh_exit(Forget, _)
    ;   section('over the wire'), format("     (skipped: no Zigurat server at ~w:~w)~n", [Host, Port])
    ).

%% the names come with the first answer, and the first call may be the tabled predicate's own
over_http(D, E, Host, Z) :-
    section('the knowledge base, over HTTP'),
    sh_join(['curl -s -o /dev/null -m 10 --noproxy ''*'' http://', Host, ':', Z, '/cocolog/kb.zt?kb=tabling_case'], Probe),
    (   sh_exit(Probe, 0)
    ->  sh_join([D, '/kb.pl'], F), kb(Ls), fixture(F, Ls), sh_join([E, ' run ', F, ' main'], Run), cocolog_out(Run, _),
        sh_join(['--host ', Host, ' --http ', Z, ' --timeout 60 --kb tabling_case'], H),
        q(H, 'findall(X, path(a, X), L0), sort(L0, L)', 'L', A1), check('the first goal its own call, in a search', A1, '[a,b,c,d]'),
        q(H, 'path(a, d)', 'yes', A2), check('  in the query', A2, yes),
        q(H, 'edge(a, X), findall(Y, path(X, Y), L0), sort(L0, L)', 'L', A3), check('  after another predicate''s', A3, '[a,b,c,d]'),
        q(H, 'findall(X-N, sp(a, X, N), L0), sort(L0, L)', 'L', A4), check('a table of modes', A4, '[a-3,b-1,c-2,d-3]')
    ;   format("     (skipped: no Zeytun at ~w:~w, or no curl)~n", [Host, Z])
    ).
