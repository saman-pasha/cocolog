%% Sessions that write one predicate at the same moment (4.3.0).
%%
%% A session knows the row of every clause it read or wrote. Its commit deletes
%% the rows of the clauses it took, by their ids, and inserts the clauses it
%% made; a row it has never seen is another session's, and stays. Where another
%% session took a row first, the commit is refused:
%%
%%     error(permission_error(commit, predicate, count/1), _)
%%
%% and nothing of the turn can be committed until it is rolled back and made
%% again. Through 4.2.1 a commit wrote the whole predicate from the session's
%% own copy: of forty orders taken at once a server kept thirty-six, in 1 671
%% rows, and four workers that each added one twenty-five times counted to 25.
%%
%%   - facts added by four sessions at once are all there, once;
%%   - a job is taken by one worker; a counter counts every one; with others
%%     adding jobs meanwhile;
%%   - the ball, the commit held, the rollback, the turn made again; and with a
%%     procedure of the program's own called before the commit, which through the
%%     first cut of this release hid all of it;
%%   - a clause taken and put back in one turn, a file read again, and one that it
%%     comes to say or says no more;
%%   - a predicate that a rollback gives back out of memory, level with the store;
%%   - two that each wait for the other's row, and both turns made;
%%   - every green task's writes its own, whichever thread it runs on, and a file
%%     that one consults a single write;
%%   - a green task whose write was refused, which writes again; and what is its
%%     host's and what its own, whatever either's transaction comes to;
%%   - a turn of `work' that met another session's is made again, however many;
%%     and a machine whose program commits or rolls back for itself is run once;
%%   - the order of the clauses, whatever was put in where, held to a model over
%%     two sessions that take turns;
%%   - the end past what others have added, and the front before it;
%%   - rules two sessions gave one predicate, and their one last clause;
%%   - and one order for every reader, where two sessions gave two clauses one
%%     place: another process, a copy, a dump of a restored dump, and --http;
%%   - a file consulted again writes the clauses that changed, and no other;
%%     and one file that several sessions consult is there once, at the same
%%     moment too;
%%   - a predicate held to the end of a turn, so that what two sessions look for and
%%     do not find is added once; and a letter of one key, put by two;
%%   - a server's visitors, all at once.
%%
%% Over an embedded store, whose sessions are threads, and over a server's
%% connection where there is one.
%%
%%     cocolog -s test/writers.pl        from the checkout root
:- use_module('test/prelude.pl').

main :-
    scratch(D),
    (   format(atom(Args), '--embed ~w/probe query true >/dev/null 2>&1', [D]), cocolog_run(Args, _, 0)
    ->  sh_join(['--embed ', D, '/kb'], E), everything(D, E, 'in an embedded store')
    ;   format("   (skipped: the embedded store -- this build carries none)~n", [])
    ),
    ( getenv('ZIGURAT_HOST', Host) -> true ; Host = '127.0.0.1' ),
    ( getenv('ZIGURAT_PORT', Port) -> true ; Port = 2160 ),
    sh_join(['--kb writers_test --host ', Host, ' --tcp ', Port, ' --timeout 20'], W),
    sh_join([W, ' forget >/dev/null 2>&1'], Forget),
    (   cocolog_run(Forget, _, 0)
    ->  everything(D, W, 'over the wire'), cocolog_run(Forget, _, _)
    ;   sh_join(['no Zigurat server at ', Host, ':', Port], Why), format("   (skipped: over the wire -- ~w)~n", [Why])
    ),
    shl(['rm -rf ', D]),
    checks_done.

everything(D, W, How) :-
    ( exists_file('library/thread.so') -> at_once(D, W, How) ; format("   (skipped: at once ~w -- no library/thread.so)~n", [How]) ),
    the_ball(D, W, How), called(D, W, How), said_again(D, W, How), given_back(D, W, How),
    each_waits(D, W, How), a_task(D, W, How), whose(D, W, How), every_task(D, W, How), a_turn(D, W, How), for_itself(D, W, How),
    in_order(D, W, How), at_the_end(D, W, How), rules(D, W, How), one_order(D, W, How), consulted_again(D, W, How), one_file(D, W, How), held(D, W, How), letters(D, W, How),
    (   exists_file('library/thread.so'), exists_file('library/tcp.so'), sh_exit('command -v curl >/dev/null 2>&1', 0)
    ->  visitors(D, W, How), told(D, W, How), green_pool(D, W, How)
    ;   format("   (skipped: the visitors ~w -- no library/thread.so or tcp.so, or no curl)~n", [How])
    ).

%% GOAL of the program PROG, run as a script: what it writes that begins with a
%% bracket, the first line of it
says(W, Prog, Goal, Said) :-
    cocolog(C),
    sh_join(['GOAL="', Goal, '" ', C, ' ', W, ' -s ', Prog, ' 2>&1'], Cmd),
    shell(Cmd, Out, _, 100000),
    ( atomic_list_concat(Ls, '\n', Out), member(Said, Ls), sub_atom(Said, 0, 1, _, '[') -> true ; Said = Out ).

%% what another process finds of GOAL
finds(W, X, Goal, Said) :-
    cocolog(C),
    format(atom(Q), "findall(~w, catch((~w), _, fail), L), writeq(L), nl", [X, Goal]),
    sh_join([C, ' ', W, ' query "', Q, '" 2>/dev/null | head -n 1'], Cmd),
    shell(Cmd, Said, _, 60000).

%% what every program here begins with: a goal made again until its commit
%% stands, all of a list of goals at once, and a line
words([ ':- use_module(library(thread)).',
        'say(L) :- writeq(L), nl, flush_output.',
        'main :- getenv(\'GOAL\', A), term_to_atom(G, A), call(G).',
        'again(G) :- catch(( G -> R = true ; R = false ), E, R = ball(E)), ( R == true -> true ; zigurat_rollback, R = ball(B), ( B = error(permission_error(commit, predicate, _), _) -> flag(again, N, N+1), again(G) ; throw(B) ) ).',
        'at_once(Gs) :- findall(T, ( member(G, Gs), thread_create(G, T) ), Ts), findall(S, ( member(T, Ts), thread_join(T, S) ), Ss), ( member(S, Ss), S \\== true -> say(ended(Ss)) ; true ).',
        'times(0, _) :- !.',
        'times(N, G) :- \\+ \\+ again(G), M is N - 1, times(M, G).' ]).

%% ---- at once ---------------------------------------------------------------------

at_once(D, W, How) :-
    sh_join(['four sessions at once, ', How], Title), section(Title),
    sh_join([D, '/once.pl'], P), words(Ws),
    append(Ws,
           [ 'fact(T) :- flag(fact, N, N+1), assertz(fact(T, N)), zigurat_commit.',
             'facts :- assertz(fact(first, -1)), zigurat_commit, at_once([times(25, fact(a)), times(25, fact(b)), times(25, fact(c)), times(25, fact(d))]), say([done]).',
             'fronts :- at_once([times(20, front(a)), times(20, front(b)), times(20, front(c))]), say([done]).',
             'front(T) :- flag(front, N, N+1), asserta(front(T, N)), zigurat_commit.',
             'job(J, W) :- once(retract(job(J))), assertz(did(J, W)), zigurat_commit.',
             'works(W) :- ( catch(again(job(_, W)), _, fail) -> works(W) ; true ).',
             'waits(W, N) :- ( N =:= 0 -> true ; works(W), sleep(0.01), M is N - 1, waits(W, M) ).',
             'more(A, B) :- forall(between(A, B, J), ( assertz(job(J)), zigurat_commit )).',
             'jobs :- forall(between(1, 40, J), assertz(job(J))), zigurat_commit, at_once([works(a), works(b), works(c), works(d)]), say([done]).',
             'fed :- at_once([more(101, 130), more(131, 160), waits(a, 40), waits(b, 40)]), at_once([works(c)]), say([done]).',
             'one :- retract(count(C)), C1 is C + 1, assertz(count(C1)), zigurat_commit.',
             'counts :- assertz(count(0)), zigurat_commit, at_once([times(25, one), times(25, one), times(25, one), times(25, one)]), say([done]).' ], Ls),
    fixture(P, Ls),
    says(W, P, facts, S1),
    finds(W, 'N', 'fact(_, N)', F1), counted(F1, C1),
    check('a hundred facts, each committed as it was made, are there and none of them twice', S1/C1, '[done]'/(101-101)),
    says(W, P, fronts, S2),
    finds(W, 'N', 'front(_, N)', F2), counted(F2, C2),
    check('sixty put in front', S2/C2, '[done]'/(60-60)),
    says(W, P, jobs, S3),
    finds(W, 'J', 'did(J, _)', F3), counted(F3, C3), finds(W, 'J', 'job(J)', L3),
    check('forty jobs and four workers: each done once and none left', S3/C3/L3, '[done]'/(40-40)/'[]'),
    says(W, P, fed, S4),
    finds(W, 'J', 'did(J, _), J > 100', F4), counted(F4, C4), finds(W, 'J', 'job(J)', L4),
    check('sixty more that two others add as the workers take', S4/C4/L4, '[done]'/(60-60)/'[]'),
    says(W, P, counts, S5),
    finds(W, 'C', 'count(C)', L5),
    check('four times twenty-five are a hundred, in one row', S5/L5, '[done]'/'[100]').

%% how many a list's text holds, and how many of them differ
counted(Text, N-M) :- term_to_atom(L, Text), length(L, N), sort(L, S), length(S, M).

%% ---- the ball --------------------------------------------------------------------

%% MEANWHILE is another process's goal, committed while this one's turn is open
the_ball(D, W, How) :-
    sh_join(['a turn that met another session''s, ', How], Title), section(Title),
    sh_join([D, '/ball.pl'], P),
    fixture(P,
            [ 'say(L) :- writeq(L), nl, flush_output.',
              'main :- getenv(\'GOAL\', A), term_to_atom(G, A), call(G).',
              ':- use_module(library(thread)).',
              'meanwhile(G) :- run_isolated(( G, zigurat_commit ), S), ( S == true -> true ; say([meanwhile, S]) ).',
              'ball(G, B) :- catch(( G, B = none ), error(B, _), true).',
              'was(L) :- findall(X, b(X), L).',
              'taken :- assertz(b(1)), assertz(b(2)), assertz(c(1)), zigurat_commit, retract(b(1)), assertz(b(3)), assertz(c(2)), meanwhile(retract(b(1))), ball(zigurat_commit, B1), ball(zigurat_commit, B2), was(L1), zigurat_rollback, was(L2), findall(X, c(X), L3), say([B1, L1, L2, L3]), ( B2 == none -> say(held(not)) ; true ).',
              'changed :- was(L0), meanwhile(( retract(b(2)), assertz(b(9)) )), retract(b(2)), ball(zigurat_commit, B), zigurat_rollback, was(L), say([L0, B, L]).',
              'added :- was(L0), meanwhile(assertz(b(10))), assertz(b(11)), ball(zigurat_commit, B), say([L0, B]).',
              'other :- was(_), meanwhile(assertz(b(12))), retract(b(9)), ball(zigurat_commit, B), say([B]).',
              'all :- was(_), meanwhile(assertz(b(13))), retractall(b(_)), ball(zigurat_commit, B), say([B]).',
              'twice :- assertz(t(1)), assertz(t(1)), zigurat_commit, t(_), meanwhile(once(retract(t(1)))), once(retract(t(1))), ball(zigurat_commit, B), ( B == none -> true ; zigurat_rollback ), findall(X, t(X), L), say([B, L]).',
              'text :- assertz(d(1)), zigurat_commit, meanwhile(retract(d(1))), print_it.',
              'print_it :- retract(d(1)), catch(zigurat_commit, E, ( message_to_codes(E, T), say([T]) )).',
              'message_to_codes(E, T) :- message_to_string(E, S), atom_string(T, S).' ]),
    says(W, P, taken, S1),
    check('the clause it took was gone: the commit is refused, and all of it taken back', S1, '[permission_error(commit,predicate,b/1),[2,3],[2],[1]]'),
    finds(W, 'X', '( b(X) ; c(X) )', F1),
    check('     and none of it is in the store', F1, '[2,1]'),
    says(W, P, changed, S2),
    check('one it took was changed', S2, '[[2],permission_error(commit,predicate,b/1),[9]]'),
    says(W, P, added, S3),
    finds(W, 'X', 'b(X)', F3),
    check('one was added beside its own: both stand', S3/F3, '[[9],none]'/'[9,10,11]'),
    says(W, P, other, S4),
    finds(W, 'X', 'b(X)', F4),
    check('it takes one while another adds one', S4/F4, '[none]'/'[10,11,12]'),
    says(W, P, all, S5),
    finds(W, 'X', 'b(X)', F5),
    check('retractall/1 takes what this session has seen', S5/F5, '[none]'/'[13]'),
    says(W, P, twice, S6),
    check('of two clauses that say the same each session took the first: one is refused', S6, '[permission_error(commit,predicate,t/1),[1]]'),
    says(W, P, text, S7),
    check('it is said in words', S7, '[\'zigurat:zigurat_commit/0: No permission to commit predicate `d/1\\\' (another session changed d/1 since it was read)\']').

%% ---- a procedure called before the commit --------------------------------------------

%% WHAT THE ROWS ARE IS ASKED AGAIN after a call that takes some, cocolog's own
%% forget among them, and after no other: any call was one in this release's
%% first cut, a taken job was done twice, and one that another session had taken
%% came back
called(D, W, How) :-
    sh_join(['a procedure called before the commit, ', How], Title), section(Title),
    sh_join([D, '/called.pl'], P),
    fixture(P,
            [ 'say(L) :- writeq(L), nl, flush_output.',
              'main :- getenv(\'GOAL\', A), term_to_atom(G, A), call(G).',
              ':- use_module(library(thread)).',
              'meanwhile(G) :- run_isolated(( G, zigurat_commit ), S), ( S == true -> true ; say([meanwhile, S]) ).',
              'ball(G, B) :- catch(( G, B = none ), error(B, _), true).',
              'counted(N, A) :- zigurat_kb(KB), zigurat_call(\'cocolog::clause_count\', [KB, N, int(A)], _).',
              'job :- assertz(j(1)), assertz(j(2)), zigurat_commit, retract(j(1)), meanwhile(retract(j(1))), counted(j, 1), ball(zigurat_commit, B), zigurat_rollback, findall(X, j(X), L), say([B, L]).',
              'gone :- findall(X, j(X), L0), meanwhile(retract(j(2))), counted(j, 1), assertz(j(3)), ball(zigurat_commit, B), say([L0, B]).',
              'forgot :- assertz(w(1)), assertz(w(2)), assertz(v(1)), zigurat_commit, retract(w(1)), retract(v(1)), zigurat_kb(KB), zigurat_call(\'cocolog::forget\', [KB, w, int(1)]), ball(zigurat_commit, B), say([B]).' ]),
    says(W, P, job, S1),
    check('a job another session took first is refused all the same', S1, '[permission_error(commit,predicate,j/1),[2]]'),
    says(W, P, gone, S2),
    finds(W, 'X', 'j(X)', F2),
    check('one that this session holds still, and another took, does not come back', S2/F2, '[[2],none]'/'[3]'),
    says(W, P, forgot, S3),
    finds(W, 'X', '( w(X) ; v(X) )', F3),
    check('what the program had taken from the store by itself is no other session\'s doing', S3/F3, '[none]'/'[2]').

%% ---- the same said again -----------------------------------------------------------

%% A CLAUSE TAKEN AND PUT BACK IN ONE TURN IS WRITTEN AGAIN, or nobody would be
%% told that another session had taken it meanwhile: `retract(token), ...,
%% assertz(token)' is how a program holds one. A file's clause is said by the
%% file, and what another took of it comes back when the file is read again.
%% Through the first cut of this release either kept its row, gone or not, and a
%% clause whose commit had stood was in no store
said_again(D, W, How) :-
    sh_join(['a clause taken and said again, ', How], Title), section(Title),
    sh_join([D, '/said.pl'], P), sh_join([D, '/said_k.pl'], K),
    sh_join(['put(T) :- open(\'', K, '\', write, S), format(S, "~w", [T]), close(S), consult(\'', K, '\').'], Put),
    fixture(P,
            [ ':- use_module(library(thread)).',
              ':- dynamic light/1, token/1, sold/1, k9/1.',
              'say(L) :- writeq(L), nl, flush_output.',
              'main :- getenv(\'GOAL\', A), term_to_atom(G, A), call(G).',
              'meanwhile(G) :- run_isolated(( G, zigurat_commit ), S), ( S == true -> true ; say([meanwhile, S]) ).',
              'ball(G, B) :- catch(( G, B = none ), error(B, _), true).',
              'set(V) :- retractall(light(_)), assertz(light(V)).',
              'lights :- set(on), zigurat_commit, light(_), meanwhile(set(off)), set(on), ball(zigurat_commit, B), ( B == none -> true ; zigurat_rollback ), findall(X, light(X), L), say([B, L]).',
              'sell(W) :- retract(token(a)), assertz(sold(W)), assertz(token(a)).',
              'tokens :- assertz(token(a)), zigurat_commit, sell(me), meanwhile(sell(other)), ball(zigurat_commit, B), zigurat_rollback, findall(X, sold(X), L), say([B, L]).',
              Put,
              'file :- put(\'k9(1).\\nk9(2).\\n\'), zigurat_commit, meanwhile(retract(k9(2))), put(\'k9(1).\\nk9(2).\\nk9(3).\\n\'), zigurat_commit, findall(X, k9(X), L), say(L).',
              'adopts :- assertz(k9(4)), zigurat_commit, put(\'k9(1).\\nk9(4).\\n\'), zigurat_commit, findall(X, k9(X), L), say(L).',
              'fewer :- put(\'k9(1).\\n\'), zigurat_commit, findall(X, k9(X), L), say(L).',
              'less :- findall(X, k9(X), L0), meanwhile(retract(k9(1))), put(\'k9(7).\\n\'), ball(zigurat_commit, B), zigurat_rollback, ball(zigurat_commit, B2), findall(X, k9(X), L), say([L0, B, B2, L]).' ]),
    says(W, P, lights, S1), finds(W, 'X', 'light(X)', F1),
    check('a setting that another session changed: refused, and it reads theirs', S1/F1, '[permission_error(commit,predicate,light/1),[off]]'/'[off]'),
    says(W, P, tokens, S2), finds(W, 'X', 'sold(X)', F2),
    check('a token two sessions held at once is sold once', S2/F2, '[permission_error(commit,predicate,token/1),[other]]'/'[other]'),
    says(W, P, file, S3), finds(W, 'X', 'k9(X)', F3),
    check('a file read again says what another session took of it', S3/F3, '[1,2,3]'/'[1,2,3]'),
    says(W, P, adopts, S4), finds(W, 'X', 'k9(X)', F4),
    check('a clause of a goal\'s that a file comes to say is the file\'s', S4/F4, '[1,4]'/'[1,4]'),
    says(W, P, fewer, S5), finds(W, 'X', 'k9(X)', F5),
    check('     and goes when the file says it no more', S5/F5, '[1]'/'[1]'),
    says(W, P, less, S6), finds(W, 'X', 'k9(X)', F6),
    check('a file that no longer says what another session has taken: nobody is refused for it', S6/F6, '[[1],none,none,[7]]'/'[7]').

%% ---- what a rollback gives back ------------------------------------------------------

%% A PREDICATE THAT A ROLLBACK GIVES BACK OUT OF MEMORY -- a module's clauses are
%% among the rows', or the name is a library's -- is level with the store too.
%% Through the first cut of this release the clause another session had taken
%% came back with it, and the turn was refused for ever
given_back(D, W, How) :-
    sh_join(['what a rollback gives back, ', How], Title), section(Title),
    sh_join([D, '/back.pl'], P), sh_join([D, '/back_q.pl'], K), sh_join([D, '/back_r.pl'], K2),
    fixture(K, ['q9(12).', 'q9(13).']), fixture(K2, ['q9(15).']),
    sh_join(['abolished :- consult(\'', K, '\'), zigurat_commit, consult(\'', K2, '\'), abolish(q9/1), async_run(( go(( assertz(q9(0)), zigurat_commit ), T), await(T) )), zigurat_rollback, zigurat_commit, findall(X, q9(X), L), msort(L, M), say(M).'], Ab),
    fixture(P,
            [ ':- use_module(library(thread)).',
              ':- dynamic job9/1, delete/3, slow/1.',
              'job9(seed).',
              'slow(seed).',
              'say(L) :- writeq(L), nl, flush_output.',
              'main :- getenv(\'GOAL\', A), term_to_atom(G, A), call(G).',
              'meanwhile(G) :- run_isolated(( G, zigurat_commit ), S), ( S == true -> true ; say([meanwhile, S]) ).',
              'ball(G, B) :- catch(( G, B = none ), error(B, _), true).',
              'tries(0, _, given_up) :- !.',
              'tries(N, G, R) :- ball(( G -> zigurat_commit ; throw(error(none_left, _)) ), B), ( B = permission_error(commit, _, _) -> zigurat_rollback, M is N - 1, tries(M, G, R) ; R = B/N ).',
              'seeded :- assertz(job9(1)), assertz(job9(2)), zigurat_commit, meanwhile(( retract(job9(1)), assertz(job9(3)) )), tries(5, retract(job9(1)), R), findall(X, job9(X), L), say([R, L]).',
              'named :- assertz(delete(a, b, 1)), assertz(delete(a, b, 2)), zigurat_commit, meanwhile(retract(delete(a, b, 1))), tries(5, retract(delete(a, b, 1)), R), findall(X, delete(a, b, X), L), say([R, L]).',
              'packed :- assertz(delete(c, d, 1)), assertz(delete(c, d, 2)), zigurat_commit, retract(delete(c, d, 1)), garbage_collect, zigurat_rollback, meanwhile(retract(delete(c, d, 1))), tries(3, assertz(delete(c, d, 3)), R), findall(X, delete(c, d, X), L), say([R, L]).',
              'packed2 :- assertz(slow(1)), assertz(slow(2)), zigurat_commit, retract(slow(1)), garbage_collect, zigurat_rollback, assertz(slow(3)), zigurat_commit, findall(X, slow(X), L), say(L).',
              Ab,
              'tasks :- assertz(delete(e, f, 1)), assertz(delete(e, f, 2)), zigurat_commit, retract(delete(e, f, 1)), async_run(( go(( assertz(delete(e, f, 9)), zigurat_commit ), T), await(T) )), zigurat_rollback, assertz(delete(e, f, 3)), zigurat_commit, findall(X, delete(e, f, X), L), msort(L, M), say(M).',
              'stored(G, L) :- run_isolated(( findall(X, call(G, X), L0), throw(got(L0)) ), S), ( S = exception(got(L)) -> true ; atom_concat(\'uncaught exception: \', T, S), term_to_atom(got(L), T) ).',
              'apart :- assertz(pt(1)), assertz(pt(2)), zigurat_commit, retract(pt(1)), assertz(pt(5)), asserta(pt(0)), async_run(( go(( assertz(pt(9)), once(retract(pt(2))), zigurat_commit ), T), await(T) )), stored(pt, L1), zigurat_rollback, findall(X, pt(X), L2), retract(pt(1)), assertz(pt(6)), async_run(( go(( assertz(pt(7)), zigurat_commit ), T2), await(T2) )), zigurat_commit, stored(pt, L3), say([L1, L2, L3]).',
              'task(G) :- async_run(( go(G, T), await(T) )).',
              'moved :- assertz(pk(1)), assertz(pk(2)), assertz(pk(3)), zigurat_commit, assertz(pk(4)), task(( assertz(pk(5)), zigurat_commit )), garbage_collect, task(( once(retract(pk(2))), zigurat_commit )), stored(pk, L1), zigurat_commit, stored(pk, L2), say([L1, L2]).',
              'between :- assertz(bt(0)), zigurat_commit, assertz(bt(1)), task(( assertz(bt(2)), zigurat_commit )), meanwhile(retract(bt(2))), ball(zigurat_commit, B), stored(bt, L), say([B, L]).',
              'both :- assertz(lj(1)), assertz(lj(2)), zigurat_commit, retract(lj(1)), meanwhile(( retract(lj(1)), retract(lj(2)) )), task(( catch(retract(lj(2)), error(E, _), true), set_flag(refused, 0), ( nonvar(E) -> set_flag(refused, 1) ; true ) )), get_flag(refused, N), ball(zigurat_commit, B), zigurat_rollback, findall(X, lj(X), L), say([N, B, L]).' ]),
    says(W, P, seeded, S1), finds(W, 'X', 'job9(X)', F1),
    check('a job another session took is not there when the turn is made again', S1/F1, '[none_left/4,[seed,2,3]]'/'[2,3]'),
    says(W, P, named, S2), finds(W, 'X', 'delete(a, b, X)', F2),
    check('nor one in a predicate of a library\'s name', S2/F2, '[none_left/4,[2]]'/'[2]'),
    says(W, P, packed, S3), finds(W, 'X', 'delete(c, d, X)', F3),
    check('a compaction between the retract and its rollback changes nothing', S3/F3, '[none/3,[2,3]]'/'[2,3]'),
    says(W, P, packed2, S4), finds(W, 'X', 'slow(X)', F4),
    check('     and each clause is there once', S4/F4, '[seed,1,2,3]'/'[1,2,3]'),
    sh_join(['COCOLOG_GREEN_WORKERS=2'], G2),
    green_says(G2, W, P, abolished, S5), finds(W, 'X', 'q9(X)', F5), sorted(F5, M5),
    check('what a task committed beside an abolish/1 that is rolled back stays, and nothing is there twice', S5/M5, '[0,12,13,15]'/[0, 12, 13, 15]),
    green_says(G2, W, P, tasks, S6), finds(W, 'X', 'delete(e, f, X)', F6), sorted(F6, M6),
    check('     and beside a retract that is', S6/M6, '[1,2,3,9]'/[1, 2, 3, 9]),
    green_says(G2, W, P, apart, S7),
    check('a task commits what it changed, and its host commits or rolls back what it did', S7, '[[1,9],[1,9],[9,6,7]]'),
    green_says(G2, W, P, moved, S10),
    check('     nor is anything of the host\'s written where a compaction came between two tasks', S10, '[[1,3,5],[1,3,4,5]]'),
    green_says(G2, W, P, between, S8),
    check('     a clause that goes in front of a task\'s, which another session has taken since, is no clash', S8, '[none,[0,1]]'),
    green_says(G2, W, P, both, S9),
    check('     and the host is refused for its own job though its task was refused for another first', S9, '[1,permission_error(commit,predicate,lj/1),[]]').

%% ---- each waits for the other --------------------------------------------------------

%% ONE OF THE TWO IS TOLD TO ROLL BACK, and gives the other time to have the row
%% it waits for. Over a server the refusal ends the connection as well, and the
%% rollback makes another. TRIES is how many times the two were refused
each_waits(D, W, How) :-
    (   exists_file('library/thread.so')
    ->  sh_join(['two that wait for each other, ', How], Title), section(Title),
        sh_join([D, '/waits.pl'], P), words(Ws),
        append(Ws,
               [ 'turn(A, B) :- G1 =.. [A, N], retract(G1), sleep(0.05), G2 =.. [B, M], retract(G2), N1 is N + 1, M1 is M + 1, G3 =.. [A, N1], G4 =.. [B, M1], assertz(G3), assertz(G4), zigurat_commit.',
                 'both :- assertz(p(0)), assertz(q(0)), zigurat_commit, at_once([again(turn(p, q)), again(turn(q, p))]), get_flag(again, N), ( N < 8 -> say([done]) ; say([refused, N]) ).' ], Ls),
        fixture(P, Ls),
        says(W, P, both, S1),
        finds(W, 'X-Y', '( p(X), q(Y) )', F1),
        check('each turn is made, and once', S1/F1, '[done]'/'[2-2]')
    ;   true
    ).

%% ---- a green task's -----------------------------------------------------------------

%% A TASK'S WRITE IS COMMITTED WHERE IT IS MADE, by a worker that is not the
%% connection's owner, and one that is refused reads the predicate again. The
%% task runs on the second worker; OTHER is another process's commit
a_task(D, W, How) :-
    (   exists_file('library/thread.so')
    ->  sh_join(['a green task whose write is refused, ', How], Title), section(Title),
        sh_join([D, '/task.pl'], P),
        fixture(P,
                [ ':- use_module(library(thread)).',
                  'say(L) :- writeq(L), nl, flush_output.',
                  'main :- getenv(\'GOAL\', A), term_to_atom(G, A), call(G).',
                  'one :- retract(n(C)), C1 is C + 1, assertz(n(C1)), zigurat_commit.',
                  'tries(0, given_up) :- !.',
                  'tries(N, R) :- catch(( one, R0 = done ), error(E, _), R0 = E), ( R0 = permission_error(commit, predicate, _) -> zigurat_rollback, M is N - 1, tries(M, R) ; R = R0/N ).',
                  'other(G) :- run_isolated(( G, zigurat_commit ), S), ( S == true -> true ; say([other, S]) ).',
                  'ten :- retract(n(M)), M1 is M + 10, assertz(n(M1)).',
                  'elsewhere(G) :- async_run(( go(G, T), await(T) )).',
                  'task :- assertz(n(0)), zigurat_commit, elsewhere(( tries(5, A), other(ten), tries(5, B), findall(X, n(X), L), say([A, B, L]) )).',
                  'pending :- assertz(m(1)), assertz(m(2)), assertz(m(3)), zigurat_commit, elsewhere(( other(( retract(m(2)), asserta(m(0)), assertz(m(4)) )), catch(retract(m(2)), error(B, _), true), findall(X, m(X), L), assertz(m(5)), say([B, L]) )).' ]),
        sh_join(['COCOLOG_GREEN_WORKERS=2'], G2),
        green_says(G2, W, P, task, S1),
        finds(W, 'X', 'n(X)', F1),
        check('it is refused once, reads it again, and writes', S1/F1, '[done/5,done/4,[12]]'/'[12]'),
        green_says(G2, W, P, pending, S2),
        finds(W, 'X', 'm(X)', F2),
        check('what others took is gone from it, what they added is in its place', S2/F2, '[permission_error(commit,predicate,m/1),[0,1,3,4]]'/'[0,1,3,4,5]')
    ;   true
    ).

%% ---- what is the host's, and what the task's -------------------------------------------

%% A TASK'S WRITE IS ITS OWN AND NO MORE, whatever its host has done to the
%% predicate and not committed: a turn that was refused, or rolled back beside
%% it, or a file the task consults. LEFT is what another session finds of G and
%% this one, once the host has rolled back. Through the first cut of this
%% release a turn that had just been refused was committed by the next task's
%% assertz, and rolled back facts were gone in one run of three
whose(D, W, How) :-
    (   exists_file('library/thread.so')
    ->  sh_join(['the host''s and the task''s, ', How], Title), section(Title),
        sh_join([D, '/whose.pl'], P), sh_join([D, '/whosefile.pl'], F),
        fixture(F, [ 'o(file).' ]),
        sh_join(['file :- assertz(o(kept)), assertz(o(c)), zigurat_commit, assertz(o(host)), retract(o(c)), elsewhere(consult(\'', F, '\')), left(X, o(X)).'], File),
        fixture(P,
                [ ':- use_module(library(thread)).',
                  'say(L) :- writeq(L), nl, flush_output.',
                  'main :- getenv(\'GOAL\', A), term_to_atom(G, A), call(G).',
                  'other(G) :- run_isolated(( G, zigurat_commit ), S), ( S == true -> true ; say([other, S]) ).',
                  'elsewhere(G) :- async_run(( go(G, T), await(T) )).',
                  'found(X, G, L) :- findall(X, catch(G, _, fail), L).',
                  'left(X, G) :- zigurat_rollback, found(X, G, M), run_isolated(( found(X, G, L), say([L, M]) ), _).',
                  'refused(R) :- catch(( zigurat_commit, R = no ), error(E, _), R = E).',
                  'turn :- assertz(x(1)), assertz(wq(0)), assertz(wq(old)), zigurat_commit, other(retract(x(1))), retract(x(1)), assertz(wq(host)), retract(wq(old)), refused(_), elsewhere(assertz(wq(task))), left(X, wq(X)).',
                  'waits :- assertz(y(1)), assertz(y(2)), zigurat_commit, other(retract(y(1))), retract(y(1)), retract(y(2)), assertz(y(host)), refused(_), get_time(T0), elsewhere(assertz(y(task))), get_time(T1), ( T1 - T0 < 5 -> true ; say([waited]) ), left(X, y(X)).',
                  'front :- assertz(wp(1)), zigurat_commit, retract(wp(1)), elsewhere(asserta(wp(0))), left(X, wp(X)).',
                  'rule :- assertz((r(1) => true)), elsewhere(assertz((r(2) => true))), left(E, ( member(X, [1, 2, 3]), catch(( r(X), E = X ), error(existence_error(E, _), _), true) )).',
                  File,
                  'host(0) :- !.', 'host(N) :- retract(b(s, N)), zigurat_rollback, M is N - 1, host(M).',
                  'task(0) :- !.', 'task(N) :- assertz(b(t, N)), M is N - 1, task(M).',
                  'beside :- forall(between(1, 150, N), assertz(b(s, N))), zigurat_commit, async_run(( go(task(150), A), host(150), await(A) )), zigurat_rollback, run_isolated(( found(N, b(s, N), H), found(N, b(t, N), T), length(H, LH), length(T, LT), say([LH, LT]) ), _).',
                  'bad(G) :- ( catch(elsewhere(G), _, fail) -> true ; true ).',
                  'letters :- outbox_put(k1, t, host), elsewhere(outbox_put(k2, t, task)), bad(( outbox_put(k3, t, no), throw(oops) )), bad(( outbox_put(k4, t, no), fail )), zigurat_commit, say([done]).' ]),
        G2 = 'COCOLOG_GREEN_WORKERS=2',
        green_says(G2, W, P, turn, S1),
        check('a refused turn is not committed by the next task that writes', S1, '[[0,old,task],[0,old,task]]'),
        green_says(G2, W, P, waits, S2),
        check('     and no task waits for a row its own host has in hand', S2, '[[2,task],[2,task]]'),
        green_says(G2, W, P, front, S3),
        check('a task''s asserta/1 stands in front of what its host has taken', S3, '[[0,1],[0,1]]'),
        green_says(G2, W, P, rule, S4),
        check('a task''s rule has its last clause, and not with its host''s', S4, '[[matching_rule,2,matching_rule],[matching_rule,2,matching_rule]]'),
        green_says(G2, W, P, file, S5),
        check('a file that a task consults takes and gives its own clauses', S5, '[[kept,c,file],[kept,c,file]]'),
        green_says(G2, W, P, beside, S6),
        check('rolled back beside a task that writes: nothing of it is written', S6, '[150,150]'),
        green_says(G2, W, P, letters, S7),
        cocolog(C), sh_join([C, ' ', W, ' outbox 2>/dev/null | grep -o "k[0-9]" | sort | tr -d "\\n"'], Letters), shell(Letters, L7, _),
        check('a letter is kept with the task that put it, and gone with one that failed', S7/L7, '[done]'/k1k2),
        sh_join([W, ' outbox forget > /dev/null 2>&1; true'], Fg), cocolog_run(Fg, _, _)
    ;   true
    ).

%% ---- every task's --------------------------------------------------------------------

%% EVERY GREEN TASK HAS A TRANSACTION OF ITS OWN (4.4.0), the ones that run on
%% the program's own thread too. Through 4.3.0 those, each N-th of N workers,
%% wrote into the program's: of six tasks' facts, beside a host that rolled
%% back, none was left with one worker, three with two and four with three. And
%% what a task had called was committed by the next write of any task of its
%% worker. A FILE THAT A TASK CONSULTS IS ONE WRITE: its clauses that say what
%% they said keep their rows, and nobody finds half of it -- 540 looks of 547
%% did
every_task(D, W, How) :-
    (   exists_file('library/thread.so')
    ->  sh_join(['every green task''s, ', How], Title), section(Title),
        sh_join([D, '/every.pl'], P), sh_join([D, '/everyfile.pl'], F), sh_join([D, '/asks.pl'], A),
        fixture(F, [ ':- dynamic(fdyn/1).', 'tfc(1).', 'tfd(a, 1).', 'tfc(2).', 'tfc(3).', 'tfd(b, 2).' ]),
        fixture(A, [ 'gg(a).', ':- nb_getval(ch, C), channel_send(C, ask), channel_recv(C, _), assertz(gg(got)).',
                     'gg(b).', ':- initialization(assertz(gg(late))).' ]),
        sh_join([D, '/big'], Big), big_file(Big, 1), big_file(Big, 2),
        fixture(P,
                [ ':- use_module(library(thread)).',
                  'say(L) :- writeq(L), nl, flush_output.',
                  'main :- getenv(\'GOAL\', A), term_to_atom(G, A), call(G).',
                  'other(G) :- run_isolated(( G, zigurat_commit ), S), ( S == true -> true ; say([other, S]) ).',
                  'found(X, G, L) :- findall(X, catch(G, _, fail), L0), msort(L0, L).',
                  'stored(X, G) :- found(X, G, M), run_isolated(( found(X, G, L), say([L, M]) ), _).',
                  'each :- assertz(e(host)), async_run(( findall(T, ( member(I, [1, 2, 3, 4, 5, 6]), go(assertz(e(I)), T) ), Ts), await_all(Ts) )), zigurat_rollback, stored(X, e(X)), other(retractall(e(_))).',
                  'half :- async_run(( channel(C), channel(D), go(( outbox_put(h1, t, a), channel_send(C, go), channel_recv(D, _), fail ), T1), go(( channel_recv(C, _), assertz(half(b)), channel_send(D, on) ), T2), await(T2), ( catch(await(T1), _, true) -> true ; true ) )), stored(X, half(X)).',
                  'told :- assertz(n9(0)), zigurat_commit, async_run(( go(( outbox_put(r1, t, a), other(retract(n9(0))), catch(retract(n9(0)), _, true) ), T), ( catch(await(T), E, true) -> true ; E = failed ), ( nonvar(E) -> say([told]) ; say([nothing]) ) )).',
                  'taken(G) :- async_run(( go(G, T), await(T) )).',
                  'ids(K) :- run_isolated(( zigurat_call(\'cocolog::clause_rows\', [K, tfc, int(1)], R), findall(I, member([I|_], R), L), nb_setval(ids, L), nb_getval(ids, L1), term_to_atom(L1, At), assertz(idr(At)), zigurat_commit ), _).',
                  'keeps(F, K) :- taken(consult(F)), ids(K), taken(consult(F)), ids(K), run_isolated(( found(X, idr(X), [A|_]), findall(X, idr(X), Is), sort(Is, Js), length(Js, N), found(Y, tfc(Y), L), found(Y-Z, tfd(Y, Z), M), ( A == \'[]\' -> say([none]) ; say([N, L, M]) ) ), _).',
                  'asks(F) :- async_run(( channel(C), nb_setval(ch, C), go(consult(F), T), go(( channel_recv(C, _), assertz(asked(1)), channel_send(C, answer) ), T2), await_all([T, T2]) )), stored(X, gg(X)).',
                  'whole(B) :- to(B, 1), channel_new(1, C), thread_create(watch(C, 0, 0), W), turns(B, 24), channel_send(C, stop), thread_join(W, exception(looked(N, Odd))), ( N > 0 -> true ; say([no_look]) ), run_isolated(( findall(X, big(X, _), L), length(L, Len), say([Odd, Len]) ), _).',
                  'to(B, I) :- atomic_list_concat([\'cp \', B, I, \'.pl \', B, \'.pl\'], Cp), shell(Cp), atom_concat(B, \'.pl\', F), taken(consult(F)).',
                  'turns(_, 0) :- !.', 'turns(B, N) :- I is N mod 2 + 1, to(B, I), M is N - 1, turns(B, M).',
                  'watch(C, N, Odd) :- run_isolated(( findall(X, big(X, _), L), length(L, Len), member(Len, [0, 400]) ), S), N1 is N + 1, ( S == true -> Odd1 = Odd ; Odd1 is Odd + 1 ), ( channel_recv(C, 0, stop) -> throw(looked(N1, Odd1)) ; watch(C, N1, Odd1) ).',
                  'reclaimed :- assertz(v(1)), assertz(v(2)), zigurat_commit, retract(v(1)), vacuum_kb, run_isolated(( retract(v(1)), zigurat_commit ), S), say([S]).' ]),
        forall(member(N, [1, 2, 3]),
               (   sh_join(['COCOLOG_GREEN_WORKERS=', N], G), green_says(G, W, P, each, S),
                   sh_join(['six tasks beside a host that rolls back, workers: ', N], L),
                   check(L, S, '[[1,2,3,4,5,6],[1,2,3,4,5,6]]')
               )),
        forall(member(N, [1, 2]),
               (   sh_join(['COCOLOG_GREEN_WORKERS=', N], G), green_says(G, W, P, half, S),
                   cocolog(C), sh_join([C, ' ', W, ' outbox 2>/dev/null | grep -c "h1"'], Letters), shell(Letters, L7, _),
                   sh_join(['what a task called is not committed by another''s write, workers: ', N], L),
                   ( sub_atom(S, 0, 5, _, '[[b,b') -> S1 = '[[b],[b]]' ; S1 = S ),
                   check(L, S1/L7, '[[b],[b]]'/'0')
               )),
        G2 = 'COCOLOG_GREEN_WORKERS=2',
        green_says(G2, W, P, told, S3),
        check('a task whose write was refused is told that its call went with it', S3, '[told]'),
        kb_name(W, K), sh_join(['keeps(\'', F, '\', \'', K, '\')'], Keeps),
        green_says(G2, W, P, Keeps, S4),
        check('a file that a task reads again keeps the rows it says again', S4, '[1,[1,2,3],[a-1,b-2]]'),
        sh_join(['asks(\'', A, '\')'], Asks), green_says(G2, W, P, Asks, S5),
        check('     and may wait, in a goal of its own, for another task', S5, '[[a,b,got,late],[a,b,got,late]]'),
        sh_join(['whole(\'', Big, '\')'], Whole), green_says(G2, W, P, Whole, S6),
        check('     and nobody finds half of it', S6, '[0,400]'),
        cocolog(C2), sh_join([W, ' --vacuum'], WV), green_says(G2, WV, P, reclaimed, S8),
        check('a vacuum puts nothing of its turn into the knowledge base', S8, '[true]'),
        sh_join([C2, ' ', W, ' outbox forget > /dev/null 2>&1; true'], Fg), shell(Fg, _, _)
    ;   true
    ).

%% the name W's options give the knowledge base
kb_name(W, K) :- atomic_list_concat(Ws, ' ', W), ( append(_, ['--kb', K|_], Ws) -> true ; K = main ).

big_file(Big, V) :-
    findall(L, ( between(1, 400, I), ( I mod 3 =:= 0 -> X = V ; X = 0 ), format(atom(L), 'big(~w, v~w).', [I, X]) ), Ls),
    sh_join([Big, V, '.pl'], F), fixture(F, Ls).

green_says(Env, W, Prog, Goal, Said) :-
    cocolog(C),
    sh_join([Env, ' GOAL="', Goal, '" ', C, ' ', W, ' -s ', Prog, ' 2>&1'], Cmd),
    shell(Cmd, Out, _, 100000),
    ( atomic_list_concat(Ls, '\n', Out), member(Said, Ls), sub_atom(Said, 0, 1, _, '[') -> true ; Said = Out ).

%% ---- a turn of a machine -----------------------------------------------------------

%% THE TURN IS LOST, AND MADE AGAIN BY WHOEVER TAKES IT NEXT: three workers that
%% run a machine each, all counting in one row, and none gives up however many
%% of its turns meet another's (forty-one over a worker's life ended it once).
%% THE BUDGET IS EIGHT OF THESE TICKS, of five inferences each: a turn ends at
%% its budget wherever that falls, and one that ended between the retract and
%% the assertz would commit a row of no count
a_turn(D, W, How) :-
    sh_join(['machines that count in one row, ', How], Title), section(Title),
    sh_join([D, '/turn.pl'], P), sh_join([D, '/turn.err'], Err), sh_join([D, '/turn.out'], Out),
    fixture(P, [ 'tick(0) :- !.', 'tick(N) :- retract(ticks(C)), C1 is C + 1, assertz(ticks(C1)), M is N - 1, tick(M).',
                 'slow(0) :- !.', 'slow(N) :- M is N - 1, slow(M).',
                 'walk :- ( wk(X), slow(100), retract(wk(X)), assertz(wd(X)), Y is X + 100, assertz(wk(Y)), fail ; true ).' ]),
    cocolog(C),
    ( sub_atom(W, 0, _, _, '--embed') -> Workers = 'swarm w1 t1 w2 t2 w3 t3' ; sh_join(['work t1 & ', C, ' ', W, ' --steps 40 work t2 & ', C, ' ', W, ' --steps 40 work t3; wait'], Workers) ),
    sh_join([C, ' ', W, ' consult ', P, ' > /dev/null 2>&1 && ', C, ' ', W, ' query "assertz(ticks(0))" > /dev/null 2>&1; ',
             'for n in t1 t2 t3; do ', C, ' ', W, ' start $n "tick(400)" > /dev/null 2>&1; done; ( ', C, ' ', W, ' --steps 40 ', Workers, ' ) > ', Out, ' 2> ', Err], Cmd),
    shell(Cmd, _, _, 100000),
    finds(W, 'X', 'ticks(X)', Ticks),
    check('three that add four hundred each make twelve hundred', Ticks, '[1200]'),
    sh_join(['grep -c -e "giving up" -e "lost the turn" -e uncaught ', Err], G1), shell(G1, N1, _),
    check('     no worker took it for a lost connection, nor the program for a broken one', N1, '0'),
    %% suspended with a call open on the predicate it writes: the turn after
    %% reads that predicate as it takes the machine up
    sh_join([C, ' ', W, ' query "forall(member(X, [1,2,3,4]), assertz(wk(X)))" > /dev/null 2>&1; ', C, ' ', W, ' start wm walk > /dev/null 2>&1; ',
             C, ' ', W, ' --steps 40 work w4 > /dev/null 2>&1'], Cmd2),
    shell(Cmd2, _, _, 60000),
    finds(W, 'X', 'wk(X)', F1), finds(W, 'X', 'wd(X)', F2),
    check('a machine suspended in the middle of its walk writes each clause once', F1/F2, '[101,102,103,104]'/'[1,2,3,4]').

%% ---- a program that draws its own transactions in a worker's turn -----------------------

%% THE CLAIM RIDES THE TURN'S TRANSACTION, and a program that ends that one for
%% itself ends the claim with it: committed, no rollback of the turn's hands the
%% machine back; rolled back, another worker may take it. Either way the machine
%% is run once and to its end. Through the first cut of this release a machine
%% was run by two workers from its start, or by none; and over a server a
%% worker told of two that waited for each other never committed again
for_itself(D, W, How) :-
    (   exists_file('library/thread.so')
    ->  sh_join(['a program that commits for itself, run by a worker, ', How], Title), section(Title),
        sh_join([D, '/itself.pl'], P), sh_join([D, '/itself.out'], Out),
        fixture(P,
                [ ':- use_module(library(thread)).',
                  ':- dynamic([sc/1, sf/1, tl/1, tf/1, cc/1, cl/2, ca/1, cb/1]).',
                  'sc(0).', 'sf(yes).', 'tf(yes).', 'cc(0).', 'ca(0).', 'cb(0).',
                  'other :- retract(sf(yes)), retract(sc(N)), N1 is N + 100, assertz(sc(N1)).',
                  'met :- zigurat_commit, sc(N), ( sf(yes) -> run_isolated(( other, zigurat_commit ), _) ; true ), retract(sc(N)), N1 is N + 1, assertz(sc(N1)).',
                  'iso(G) :- run_isolated(( G, zigurat_commit ), R), ( R == true -> true ; throw(R) ).',
                  'release :- zigurat_call(\'cocolog::machine_release\', [ms2], _).',
                  'taken :- zigurat_commit, tf(yes), !, iso(( retract(tf(yes)), release, zigurat_call(\'cocolog::machine_claim_named\', [ms2, other], _) )), catch(zigurat_rollback, error(E, _), true), assertz(tl(E)), iso(release), catch(zigurat_commit, _, true).',
                  'taken :- assertz(tl(second)).',
                  'again(G) :- catch(( G -> zigurat_commit, R = done ; R = failed ), error(permission_error(commit, predicate, _), _), R = lost), ( R == done -> true ; zigurat_rollback, R == lost, again(G) ).',
                  'spin(0) :- !.', 'spin(N) :- N1 is N - 1, spin(N1).',
                  'add(M) :- retract(cc(N)), spin(1000), N1 is N + 1, assertz(cc(N1)), assertz(cl(M, N)).',
                  'self(0, _) :- !.', 'self(N, M) :- again(add(M)), N1 is N - 1, self(N1, M).',
                  'ia :- retract(ca(N)), N1 is N + 1, assertz(ca(N1)).', 'ib :- retract(cb(N)), N1 is N + 1, assertz(cb(N1)).',
                  'fill(P) :- forall(between(1, 1500, I), ( G =.. [P, I], assertz(G) )).',
                  'ab :- ia, fill(fa), ib.', 'ba :- ib, fill(fb), ia.' ]),
        sh_join([W, ' consult ', P, ' > /dev/null 2>&1'], Con), cocolog_run(Con, _, _),
        started(W, ms1, met), worked(W, Out, 'work w1 ms1', X1), finds(W, 'X', 'sc(X)', F1),
        check('a turn that had committed for itself and then met another''s is made again', X1/F1, 0/'[101]'),
        started(W, ms2, taken), worked(W, Out, 'work w1 ms2', X2), finds(W, 'X', 'tl(X)', F2),
        check('one that rolled back, and whose machine another had taken by then, is given up', X2/F2, 0/'[second]'),
        started(W, ms3, 'self(12, a)'), started(W, ms4, 'self(12, b)'),
        ( sub_atom(W, 0, _, _, '--embed') -> Four = 'swarm w1 ms3 w2 ms3 w3 ms4 w4 ms4'
        ; cocolog(C), sh_join(['work w1 ms3 & ', C, ' ', W, ' --steps 1000000 work w2 ms3 & ', C, ' ', W, ' --steps 1000000 work w3 ms4 & ', C, ' ', W, ' --steps 1000000 work w4 ms4; wait'], Four) ),
        worked(W, Out, Four, _), finds(W, 'X', 'cc(X)', F3), finds(W, 'M', 'cl(M, _)', F4), by_kind(F4, As-Bs),
        check('two machines that make their own turns again, and four workers: each is run once', F3/As/Bs, '[24]'/12/12),
        started(W, ms5, ab), started(W, ms6, ba),
        ( sub_atom(W, 0, _, _, '--embed') -> Two = 'swarm w1 ms5 w2 ms6'
        ; cocolog(C5), sh_join(['work w1 ms5 & ', C5, ' ', W, ' --steps 1000000 work w2 ms6; wait $!'], Two) ),
        worked(W, Out, Two, X5), finds(W, 'X-Y', '( ca(X), cb(Y) )', F5),
        check('two workers that wait for each other, and neither gives up', X5/F5, 0/'[2-2]')
    ;   true
    ).

started(W, M, G) :- cocolog(C), sh_join([C, ' ', W, ' start ', M, ' "', G, '" > /dev/null 2>&1'], Cmd), shell(Cmd, _, _, 60000).
worked(W, Out, What, X) :- cocolog(C), sh_join(['( ', C, ' ', W, ' --steps 1000000 ', What, ' ) > ', Out, ' 2>&1'], Cmd), shell(Cmd, _, X, 100000).
by_kind(Text, A-B) :- term_to_atom(L, Text), findall(x, member(a, L), As), length(As, A), findall(x, member(b, L), Bs), length(Bs, B).

%% ---- the order -------------------------------------------------------------------

%% TWO SESSIONS TAKE TURNS at one predicate, each reading it anew: what either
%% finds is the list the changes so far make, whoever made them
in_order(D, W, How) :-
    sh_join(['the order of the clauses, ', How], Title), section(Title),
    sh_join([D, '/order.pl'], P),
    fixture(P,
            [ ':- use_module(library(thread)).',
              'say(L) :- writeq(L), nl, flush_output.',
              'main :- getenv(\'GOAL\', A), term_to_atom(G, A), call(G).',
              'rnd(N, X) :- flag(seed, S0, (S0 * 1103515245 + 12345) mod 2147483648), X is (S0 >> 8) mod N.',
              'mixed(Seed) :- set_flag(seed, Seed), set_flag(new, 0), retractall(o(_)), zigurat_commit, turns(60, [], L), say([ok, L]).',
              'turns(0, L, L) :- !.',
              'turns(N, L0, L) :- rnd(5, K), ops(K, L0, L1, Os), run_isolated(( found(L0), do(Os), zigurat_commit ), S), ( S == true -> true ; say([wrong, N, S]), halt(1) ), M is N - 1, turns(M, L1, L).',
              'found(L0) :- findall(X, catch(o(X), _, fail), L), ( L == L0 -> true ; throw(found(L, for(L0))) ).',
              'ops(0, L0, L, [O]) :- !, change(L0, L, O).',
              'ops(K, L0, L, [O|Os]) :- change(L0, L1, O), J is K - 1, ops(J, L1, L, Os).',
              'change(L0, L, O) :- rnd(10, R), change(R, L0, L, O).',
              'change(R, L0, L, z(V)) :- ( R < 4 ; L0 == [] ), !, flag(new, V, V + 1), append(L0, [V], L).',
              'change(R, L0, [V|L0], a(V)) :- R < 7, !, flag(new, V, V + 1).',
              'change(_, L0, L, r(V)) :- length(L0, N), rnd(N, I), nth0(I, L0, V, L).',
              'do([]).', 'do([O|Os]) :- one(O), do(Os).',
              'one(z(V)) :- assertz(o(V)).', 'one(a(V)) :- asserta(o(V)).', 'one(r(V)) :- retract(o(V)).' ]),
    forall(member(Seed, [3, 1967, 20261223]),
           ( sh_join(['mixed(', Seed, ')'], G), says(W, P, G, S1),
             ( sub_atom(S1, 0, 4, _, '[ok,') -> R1 = ok, sub_atom(S1, 4, _, 1, L1) ; R1 = S1, L1 = none ),
             finds(W, 'X', 'o(X)', F1),
             sh_join(['sixty turns of two sessions in place of one another, from ', Seed], Label),
             check(Label, R1/F1, ok/L1) )).

%% ---- the end, and the front ------------------------------------------------------------

%% THE END IS AFTER WHAT OTHERS HAVE ADDED, however long ago a session read the
%% predicate: a queue that several feed serves the jobs in the order they came
at_the_end(D, W, How) :-
    sh_join(['the end is the end, ', How], Title), section(Title),
    sh_join([D, '/end.pl'], P),
    fixture(P, [ ':- use_module(library(thread)).',
                 'say(L) :- writeq(L), nl, flush_output.',
                 'main :- getenv(\'GOAL\', A), term_to_atom(G, A), call(G).',
                 'meanwhile(G) :- run_isolated(( G, zigurat_commit ), S), ( S == true -> true ; say([meanwhile, S]) ).',
                 'none :- \\+ catch(e0(_), _, fail), meanwhile(( assertz(e0(b1)), assertz(e0(b2)) )), assertz(e0(c1)), asserta(e0(c2)), asserta(e0(c3)), assertz(e0(c4)), retract(e0(c1)), garbage_collect, zigurat_commit, say([done]).',
                 'alone :- run_isolated(( assertz(e1(x)), zigurat_commit, retract(e1(x)), zigurat_commit, meanwhile(( assertz(e1(b1)), assertz(e1(b2)) )), asserta(e1(c1)), zigurat_commit ), S), say([S]).',
                 'end :- assertz(qe(first)), zigurat_commit, forall(member(X, [b1, b2, b3]), meanwhile(assertz(qe(X)))), assertz(qe(c1)), assertz(qe(c2)), zigurat_commit, meanwhile(assertz(qe(b4))), assertz(qe(c3)), zigurat_commit, say([done]).',
                 'front :- assertz(s(mid)), zigurat_commit, forall(member(X, [b1, b2]), meanwhile(asserta(s(X)))), asserta(s(c1)), asserta(s(c2)), zigurat_commit, meanwhile(( asserta(s(b3)), assertz(s(b4)) )), asserta(s(c3)), assertz(s(c4)), zigurat_commit, say([done]).' ]),
    says(W, P, end, S1), finds(W, 'X', 'qe(X)', F1),
    check('assertz/1: each after what was there', S1/F1, '[done]'/'[first,b1,b2,b3,c1,c2,b4,c3]'),
    says(W, P, front, S2), finds(W, 'X', 's(X)', F2),
    check('asserta/1: each before it', S2/F2, '[done]'/'[c3,b3,c2,c1,b2,b1,mid,b4,c4]'),
    says(W, P, none, S3), finds(W, 'X', 'e0(X)', F3),
    check('     and into a predicate that was empty when it was read', S3/F3, '[done]'/'[c3,c2,b1,b2,c4]'),
    says(W, P, alone, S4), finds(W, 'X', 'e1(X)', F4),
    check('     by a thread as well, which writes each clause as it is made', S4/F4, '[true]'/'[c1,b1,b2]').

%% ---- single-sided rules --------------------------------------------------------------

%% THE LAST CLAUSE OF RULES, which raises for a goal that none of them matches, is
%% one and is last, whoever gave the rules. Through the first cut of this
%% release the rules of a second session stood behind it, where no call came
rules(D, W, How) :-
    sh_join(['rules of two sessions, ', How], Title), section(Title),
    sh_join([D, '/rules.pl'], P),
    fixture(P, [ ':- use_module(library(thread)).',
                 'say(L) :- writeq(L), nl, flush_output.',
                 'main :- getenv(\'GOAL\', A), term_to_atom(G, A), call(G).',
                 'meanwhile(G) :- run_isolated(( G, zigurat_commit ), S), ( S == true -> true ; say([meanwhile, S]) ).',
                 'ball(G, B) :- catch(( G, B = none ), error(B, _), true).',
                 'first :- catch(rr(0, _), _, true), meanwhile(assertz((rr(1, Y) => Y = one))), assertz((rr(2, Y2) => Y2 = two)), assertz((rr(3, Y3) => Y3 = three)), ball(zigurat_commit, B), say([B]).',
                 'more :- catch(rr(0, _), _, true), meanwhile(assertz((rr(4, Y) => Y = four))), assertz((rr(5, Y5) => Y5 = five)), ball(zigurat_commit, B), say([B]).',
                 'asked(L) :- findall(X-R, ( member(X, [1, 2, 3, 4, 5, 6]), catch(rr(X, R), error(existence_error(E, _), _), R = E) ), L).',
                 'ask :- asked(L), say(L).',
                 'gone :- retractall(rr(_, _)), zigurat_commit, say([done]).',
                 'plain :- assertz((rp(1) => true)), zigurat_commit, meanwhile(assertz((rp(2) => true))), retractall(rp(_)), assertz(rp(4)), ball(zigurat_commit, B), run_isolated(( ball(rp(zz), B2), say([B, B2]) ), _).' ]),
    says(W, P, first, S1), says(W, P, more, S2),
    check('neither is refused for giving some', S1/S2, '[none]'/'[none]'),
    says(W, P, ask, S3),
    check('each answers, and a goal that none matches raises', S3, '[1-one,2-two,3-three,4-four,5-five,6-matching_rule]'),
    says(W, P, gone, _), says(W, P, ask, S4),
    check('and with every rule gone every goal does', S4, '[1-matching_rule,2-matching_rule,3-matching_rule,4-matching_rule,5-matching_rule,6-matching_rule]'),
    says(W, P, plain, S5),
    check('a session that is done with rules leaves the last clause to another''s', S5, '[none,existence_error(matching_rule,rp(zz))]').

%% ---- one order for every reader ------------------------------------------------------

%% TWO SESSIONS CAN GIVE TWO CLAUSES ONE PLACE, each putting one between two that
%% it had read. They stand by their rows' ids, and everything that reads or
%% carries them says so. The rows are written here by the procedure
one_order(D, W, How) :-
    sh_join(['two clauses of one place, ', How], Title), section(Title),
    sh_join([D, '/place.pl'], P), sh_join([D, '/one.dump'], D1), sh_join([D, '/two.dump'], D2),
    fixture(P, [ ':- use_module(library(thread)).',
                 'say(L) :- writeq(L), nl, flush_output.',
                 'main :- getenv(\'GOAL\', A), term_to_atom(G, A), call(G).',
                 'row(KB, Ord, A, N) :- format(atom(T), "f(~w,~w)", [A, N]), zigurat_call(\'cocolog::assert_clause\', [KB, f, int(2), Ord, text(T)]).',
                 'both :- assertz(f(base, 0)), zigurat_commit, zigurat_kb(KB), forall(member(A, [b, a]), forall(member(N, [1, 2, 3]), ( Ord is 1000000000 + N, row(KB, Ord, A, N) ))), zigurat_commit, say([true]).' ]),
    says(W, P, both, S1),
    finds(W, 'A-B', 'f(A, B)', F1),
    check('both stand', S1/F1, '[true]'/'[base-0,b-1,a-1,b-2,a-2,b-3,a-3]'),
    cocolog(C),
    ( sub_atom(W, B0, _, A0, writers_test) -> sub_atom(W, 0, B0, _, X0), sub_atom(W, _, A0, 0, Y0), sh_join([X0, writers_copy, Y0], W2) ; sh_join([W, ' --kb writers_copy'], W2) ),
    cocolog_run_quiet([W2, ' forget']),
    sh_join([C, ' ', W, ' copy writers_copy > /dev/null 2>&1; ', C, ' ', W, ' dump ', D1, ' > /dev/null 2>&1'], Cp), shell(Cp, _, _, 60000),
    finds(W2, 'A-B', 'f(A, B)', F2),
    check('a copy has them in their order', F2, F1),
    cocolog_run_quiet([W2, ' forget']),
    sh_join([C, ' ', W2, ' restore ', D1, ' > /dev/null 2>&1; ', C, ' ', W2, ' dump ', D2, ' > /dev/null 2>&1; cmp ', D1, ' ', D2, ' > /dev/null && echo same'], Rs), shell(Rs, Same, _, 60000),
    finds(W2, 'A-B', 'f(A, B)', F3),
    check('so has one restored from a dump, whose own dump is the same bytes', F3/Same, F1/same),
    cocolog_run_quiet([W2, ' forget']),
    (   sub_atom(W, 0, _, _, '--embed')
    ->  true
    ;   ( getenv('ZIGURAT_HOST', Host) -> true ; Host = '127.0.0.1' ),
        ( getenv('ZEYTUN_PORT', Zt) -> true ; Zt = 2190 ),
        sh_join(['--kb writers_test --host ', Host, ' --http ', Zt], H),
        finds(H, 'A-B', 'f(A, B)', F4),
        check('and who reads it over HTTP', F4, F1)
    ).

sorted(Text, Sorted) :- term_to_atom(L, Text), msort(L, Sorted).

cocolog_run_quiet(Args) :-
    append(Args, [' >/dev/null 2>&1'], Args1), sh_join(Args1, A), cocolog_run(A, _, _).

%% ---- a file consulted again ---------------------------------------------------------

%% the ids of a predicate's rows say which of them were written again
consulted_again(D, W, How) :-
    sh_join(['a file consulted again, ', How], Title), section(Title),
    sh_join([D, '/again.pl'], P),
    ( sub_atom(W, 0, _, _, '--embed') -> KB = main ; KB = writers_test ),
    fixture(P, [ 'k(1).', 'k(2).', 'k(X) :- X = 3, true.', 'k(4).', 'k(5).' ]),
    ids(W, P, KB, I1), ids(W, P, KB, I2),
    check('unchanged, its rows are the same rows', I2, I1),
    fixture(P, [ 'k(1).', 'k(2).', 'k(X) :- X = 33, true.', 'k(4).', 'k(5).' ]),
    ids(W, P, KB, I3), differ(I1, I3, N3),
    check('one clause changed: one row is new', N3, 5-1),
    fixture(P, [ 'k(2).', 'k(X) :- X = 33, true.', 'k(4).', 'k(5).', 'k(6).' ]),
    ids(W, P, KB, I4), differ(I3, I4, N4),
    check('one gone and one more', N4, 5-1),
    sh_join([W, ' query "asserta(k(0)), assertz(k(7))" > /dev/null 2>&1'], A), cocolog_run(A, _, _),
    ids(W, P, KB, I5), differ(I4, I5, N5),
    check('what a goal asserted beside them stays', N5, 7-2),
    finds(W, 'X', 'k(X)', F5),
    check('     and all of it in its order', F5, '[0,2,33,4,5,6,7]').

%% ONE FILE THAT SEVERAL SESSIONS CONSULT says each of its clauses once: what one
%% has written of it is the other's too, and what one has taken out of it as the
%% text has changed is gone for both. Through the first cut of this release two
%% processes that ran one program after an edit stored the new clause twice, or
%% one was refused over the clause both had dropped
one_file(D, W, How) :-
    (   exists_file('library/thread.so')
    ->  sh_join(['one file and several sessions, ', How], Title), section(Title),
        sh_join([D, '/several.pl'], P), sh_join([D, '/sevfile.pl'], F),
        sh_join(['f(\'', F, '\').'], TheFile),
        fixture(P, [ ':- use_module(library(thread)).', TheFile,
                     'say(L) :- writeq(L), nl, flush_output.',
                     'main :- getenv(\'GOAL\', A), term_to_atom(G, A), call(G).',
                     'text(N, L) :- f(F), open(F, write, S), forall(member(X, L), format(S, "~w(~q).~n", [N, X])), close(S).',
                     'load(N, L) :- text(N, L), f(F), consult(F).',
                     'other(G) :- run_isolated(( G, zigurat_commit ), S), ( S == true -> true ; say([other, S]) ).',
                     'ends(R) :- catch(( zigurat_commit, R = kept ), error(R, _), true).',
                     'there(N, L) :- G =.. [N, X], findall(X, catch(G, _, fail), L).',
                     'result(N, R) :- there(N, M), run_isolated(( there(N, L), say([R, L, M]) ), _).',
                     'same :- load(si, [1, 2]), zigurat_commit, f(F), consult(F), other(consult(F)), ends(R), result(si, R).',
                     'more :- load(sj, [1, 2]), zigurat_commit, text(sj, [1, 2, 3]), f(F), consult(F), other(consult(F)), ends(R), result(sj, R).',
                     'less :- load(fc, [1, 2, 3]), zigurat_commit, text(fc, [1, 3]), f(F), consult(F), other(consult(F)), ends(R), result(fc, R).',
                     'swept :- load(fd, [1, 2]), zigurat_commit, f(F), consult(F), garbage_collect, other(consult(F)), ends(R), result(fd, R).',
                     'back :- load(fe, [1, 2]), zigurat_commit, text(fe, [1, 2, 3]), f(F), consult(F), other(consult(F)), assertz(fe(x)), zigurat_rollback, ends(R), result(fe, R).',
                     'taken :- load(ff, [1, 2]), zigurat_commit, retract(ff(1)), garbage_collect, f(F), consult(F), other(retract(ff(1))), ends(R), result(ff, R).',
                     'again :- load(fi, [1, 2]), zigurat_commit, f(F), consult(F), other(retract(fi(1))), ends(R), result(fi, R).',
                     'open :- assertz(fg(0)), zigurat_commit, load(fg, [1]), other(retract(fg(0))), load(fg, [4, 1]), asserta(fg(5)), once(( retract(fg(_)), zigurat_commit, load(fg, [4, 1]), ends(R) )), result(fg, R).',
                     'moved :- load(fh, [1, 2, 3, 4]), zigurat_commit, ids(fh, A), load(fh, [2, 3, 4, 1]), ends(R), ids(fh, B), subtract(B, A, C), length(C, N), there(fh, L), say([R, L, new(N)]).',
                     'ids(N, Ids) :- zigurat_kb(KB), zigurat_call(\'cocolog::clause_rows\', [KB, N, int(1)], Rs), findall(I, member([I|_], Rs), Ids).',
                     'abol :- assertz(ha(1)), assertz(hb(1)), zigurat_commit, there(ha, _), there(hb, _), other(( retract(ha(1)), assertz(hb(2)) )), abolish(hb/1), assertz(hb(9)), ends(R1), abolish(ha/1), assertz(ha(9)), ends(R2), zigurat_rollback, run_isolated(( there(ha, La), there(hb, Lb), say([R1, R2, La, Lb]) ), _).',
                     'undone :- assertz(jo(1)), assertz(jo(2)), zigurat_commit, there(jo, _), zigurat_kb(KB), zigurat_call(\'cocolog::forget\', [KB, jo, int(1)], _), zigurat_rollback, other(retract(jo(1))), retract(jo(1)), ends(R), say([R]).' ]),
        forall(member(G-Says-Want,
                      [ same-'consulted by another meanwhile: its clauses are there once'-'[kept,[1,2],[1,2]]',
                        more-'     with a clause more, that both write'-'[kept,[1,2,3],[1,2,3]]',
                        less-'     with one less, that both take'-'[kept,[1,3],[1,3]]',
                        swept-'     and the store compacted between the two'-'[kept,[1,2],[1,2]]',
                        back-'     and given back by a rollback: read level, and once'-'[kept,[1,2,3],[1,2,3]]',
                        again-'     and a clause of it taken by another: the file says it'-'[kept,[1,2],[1,2]]',
                        taken-'a clause that a goal took, and another session, is told, though the file says it again'-'[permission_error(commit,predicate,ff/1),[2],[1,2]]',
                        open-'read again under an open walk, its neighbours keep their rows'-'[kept,[4,1],[4,0,1]]',
                        moved-'a clause that has moved to the end is one row written'-'[kept,[2,3,4,1],new(1)]',
                        abol-'abolish/1 takes what was read, and is refused where another took it'-'[kept,permission_error(commit,predicate,ha/1),[],[2,9]]',
                        undone-'a call that took rows and was rolled back hides nobody''s'-'[permission_error(commit,predicate,jo/1)]' ]),
               ( says(W, P, G, Said), check(Says, Said, Want) )),
        two_processes(D, W)
    ;   true
    ).

%% ...and as two processes run it, which an embedded store takes in turn
two_processes(D, W) :-
    (   sub_atom(W, 0, _, _, '--embed') -> true
    ;   sh_join([D, '/prog.pl'], P), sh_join([D, '/prog.out'], O), cocolog(C),
        Go = 'go :- sleep(1.5), findall(X, ga(X), L), writeq(L), nl.',
        fixture(P, [ 'ga(1).', 'ga(2).', 'gb(a).', Go ]),
        sh_join([W, ' consult ', P, ' > /dev/null 2>&1'], Con), cocolog_run(Con, _, _),
        fixture(P, [ 'ga(1).', 'ga(5).', 'gb(a).', 'gc(new).', Go ]),
        sh_join(['( ', C, ' ', W, ' run ', P, ' go > ', O, ' 2>&1; echo $? >> ', O, ' ) & sleep 0.4; ', C, ' ', W, ' run ', P, ' go 2>&1; echo $?; wait; cat ', O], Cmd),
        shell(Cmd, Said, _, 60000), atomic_list_concat(Ls, '\n', Said), msort(Ls, Sorted), atomic_list_concat(Sorted, ' ', Got),
        finds(W, 'X', 'ga(X)', F1), finds(W, 'X', 'gc(X)', F2),
        check('two processes that run it at once after an edit', Got/F1/F2, '0 0 [1,5] [1,5]'/'[1,5]'/'[new]')
    ).

ids(W, P, KB, Ids) :-
    sh_join([W, ' consult ', P, ' > /dev/null 2>&1'], A), cocolog_run(A, _, _),
    sh_join(['findall(Id, ( zigurat_call(\'cocolog::clause_rows\', [', KB, ', k, int(1)], Rs), member([Id|_], Rs) ), L), writeq(L), nl'], Q),
    cocolog(C),
    sh_join([C, ' ', W, ' query "', Q, '" 2>/dev/null | head -n 1'], Cmd),
    shell(Cmd, Said, _, 60000),
    term_to_atom(L, Said), msort(L, Ids).

differ(Old, New, N-M) :- length(New, N), subtract(New, Old, Ms), length(Ms, M).

%% WHAT TWO SESSIONS BOTH ADD (4.8.0). A commit is refused over a clause that both
%% took; where both only add, neither sees what the other has not committed, and
%% through 4.7.1 it was there twice: a file that two consulted at one moment, and a
%% fact that two looked for and did not find. A file is held by its name as its
%% clauses are written, and a predicate where the program asks (zigurat_hold/1): the
%% second waits, and looks after the first
held(D, W, How) :-
    (   exists_file('library/thread.so')
    ->  sh_join(['what two sessions both add, ', How], Title), section(Title),
        sh_join([D, '/held.pl'], P), sh_join([D, '/heldfile.pl'], F),
        sh_join(['f(\'', F, '\').'], TheFile), words(Ws),
        append(Ws,
               [ TheFile, ':- dynamic h_seen/1, h_other/1, h_tried/1.',
                 'text(L) :- f(F), open(F, write, S), forall(member(X, L), format(S, "~q.~n", [X])), close(S).',
                 'there(N, L) :- G =.. [N, X], findall(X, catch(G, _, fail), L0), msort(L0, L).',
                 'result(N) :- run_isolated(( there(N, L), say(L) ), _).',
                 'reads :- f(F), consult(F), sleep(0.3), zigurat_commit.',
                 'file :- text([hf(1), hf(2), hf(3)]), at_once([reads, reads, reads]), result(hf).',
                 'edited :- text([hg(1), hg(2)]), f(F), consult(F), zigurat_commit, text([hg(1), hg(3), hh(1)]), at_once([reads, reads]), run_isolated(( there(hg, L), there(hh, M), say([L, M]) ), _).',
                 'see(X) :- zigurat_hold(h_seen/1), ( h_seen(X) -> true ; sleep(0.002), assertz(h_seen(X)) ), zigurat_commit.',
                 'sees(N) :- forall(between(1, N, X), again(see(X))).',
                 'once :- at_once([sees(15), sees(15), sees(15), sees(15)]), run_isolated(( there(h_seen, L), length(L, N), sort(L, S), length(S, M), say([N, M]) ), _).',
                 'mine :- assertz(h_kept(0)), zigurat_commit, there(h_kept, _), assertz(h_kept(mine)), run_isolated(( assertz(h_kept(theirs)), zigurat_commit ), _), there(h_kept, A), zigurat_hold(h_kept/1), there(h_kept, B), zigurat_commit, run_isolated(( there(h_kept, C), say([A, B, C]) ), _).',
                 'both(A, B, X) :- zigurat_hold(A/1), sleep(0.3), zigurat_hold(B/1), G =.. [A, X], assertz(G), zigurat_commit.',
                 'circle :- at_once([again(both(h_seen, h_other, a)), again(both(h_other, h_seen, b))]), run_isolated(( there(h_seen, L), findall(X, ( member(X, L), atom(X) ), L1), there(h_other, M), say([L1, M]) ), _).',
                 'fault(G) :- catch(( G, E = none ), error(E, _), true), say([E]).',
                 'green :- async_run(( go(tries, T), await(T, tries), zigurat_hold(h_seen/1) ), _), there(h_tried, L), say(L).',
                 'tries :- catch(( zigurat_hold(h_seen/1), R = held ), error(cocolog_error(_), _), R = refused), assertz(h_tried(R)).' ], Ls),
        fixture(P, Ls),
        forall(member(G-Says-Want,
                      [ file-'a file that three consult at the same moment is there once'-'[1,2,3]',
                        edited-'     and what an edit of it adds'-'[[1,3],[1]]',
                        once-'fifteen facts that four look for, each under a hold, are fifteen'-'[15,15]',
                        mine-'a hold reads what others have committed, beside the program''s own'-'[[0,mine],[0,mine,theirs],[0,mine,theirs]]',
                        circle-'two that hold one and wait for the other''s: one is told, and made again'-'[[a],[b]]',
                        'fault(zigurat_hold(_))'-'zigurat_hold/1 of nothing'-'[instantiation_error]',
                        'fault(zigurat_hold(seen))'-'     of a name with no arity'-'[type_error(predicate_indicator,seen)]',
                        'fault(zigurat_hold(h_seen/a))'-'     of one that is no number'-'[type_error(integer,a)]',
                        'fault(zigurat_hold(3/1))'-'     of a number'-'[type_error(atom,3)]',
                        'fault(zigurat_hold(user:h_seen/1))'-'     under a module'-'[none]',
                        green-'a green task holds nothing, and is told; its world''s main task does'-'[refused]' ]),
               ( says(W, P, G, Said), check(Says, Said, Want) ))
    ;   true
    ).

%% ONE LETTER A KEY (4.8.0): two turns that put one key at one moment each wrote it,
%% and it was sent twice
letters(D, W, How) :-
    (   exists_file('library/thread.so')
    ->  sh_join(['a letter of one key, ', How], Title), section(Title),
        sh_join([D, '/letters.pl'], P), words(Ws),
        append(Ws,
               [ 'keys(T, L) :- zigurat_kb(KB), zigurat_call(\'cocolog::outbox_list\', [KB], Rs), findall(K-B, member([_, K, T, B, _], Rs), L0), msort(L0, L).',
                 'puts(K, B, End) :- outbox_put(K, letters, B), sleep(0.3), call(End).',
                 'late(K, B, End) :- sleep(0.1), outbox_put(K, letters, B), call(End).',
                 'two :- zigurat_kb(KB), zigurat_call(\'cocolog::outbox_forget\', [KB, 0], _), zigurat_commit, at_once([puts(la, a, zigurat_commit), late(la, b, zigurat_commit)]), run_isolated(( keys(letters, L), say(L) ), _).',
                 'back :- at_once([puts(lb, a, zigurat_rollback), late(lb, b, zigurat_commit)]), run_isolated(( keys(letters, L), say(L) ), _).',
                 'four(T) :- forall(between(1, 10, I), again(( outbox_put(I, many, T), zigurat_commit ))).',
                 'many :- at_once([four(a), four(b), four(c), four(d)]), run_isolated(( keys(many, L0), findall(K, member(K-_, L0), L), length(L, N), sort(L, S), length(S, M), say([N, M]) ), _).' ], Ls),
        fixture(P, Ls),
        forall(member(G-Says-Want,
                      [ two-'the second waits for the first, and its key has its row'-'[la-a]',
                        back-'the first rolled back, and the second''s is put'-'[la-a,lb-b]',
                        many-'ten letters that four put at once are ten'-'[10,10]' ]),
               ( says(W, P, G, Said), check(Says, Said, Want) ))
    ;   true
    ).

%% ---- a server's visitors --------------------------------------------------------------

visitors(D, W, How) :-
    sh_join(['forty visitors at once, ', How], Title), section(Title),
    sh_join([D, '/shop.pl'], Pages),
    fixture(Pages,
            [ 'httpd_page(\'/order\', request(_, _, Q, _, _, _), reply(200, [], \'kept\')) :- member(n-N, Q), assertz(order(N)).',
              'httpd_page(\'/hit\', _, reply(200, [], \'counted\')) :- retract(hits(N)), N1 is N + 1, assertz(hits(N1)).' ]),
    visited(D, W, Pages, '[concurrency(thread(4))]', 'order?n={}', '', Codes),
    check('each is told its order is kept', Codes, [200-40]),
    finds(W, 'N', 'order(N)', F), counted(F, Kept),
    check('     and the store has the forty', Kept, 40-40),
    cocolog(C),
    sh_join([C, ' ', W, ' query "assertz(hits(0))" > /dev/null 2>&1'], Zero), shell(Zero, _, _, 60000),
    visited(D, W, Pages, '[concurrency(thread(4)), again(200)]', hit, '-X POST', Codes2),
    finds(W, 'N', 'hits(N)', F2),
    check('forty that count themselves in one row are forty, each page run until it was', Codes2/F2, [200-40]/'[40]'),
    visited(D, W, Pages, '[concurrency(thread(4))]', hit, '-X POST', Codes3),
    finds(W, 'N', 'hits(N)', F3),
    ( memberchk(200-Yes, Codes3) -> true ; Yes = 0 ), ( memberchk(503-No, Codes3) -> true ; No = 0 ),
    All is Yes + No, term_to_atom([Hits], F3), Now is Hits - 40,
    check('a POST is run once, and one that another was before is told so: as many are counted as were told they are', All/Now, 40/Yes).

%% forty requests, eight at a time, to a server that takes forty: how many of each
%% answer there were
visited(D, W, Pages, Options, What, With, Codes) :-
    sh_join([D, '/shop.sock'], Sock), sh_join([D, '/serve.pl'], P), sh_join([D, '/shop.err'], Err),
    sh_join([':- use_module(\'', Pages, '\').'], Use),
    sh_join(['serve :- httpd_serve(unix(\'', Sock, '\'), ', Options, ', 40).'], Serve),
    fixture(P, [':- use_module(library(httpd)).', Use, Serve]),
    cocolog(C),
    sh_join(['timeout 100 ', C, ' ', W, ' run ', P, ' serve > /dev/null 2> ', Err], Cmd),
    spawn(Cmd, Pid),
    ( unix_listening(Sock) -> true ; true ),
    sh_join(['seq 1 40 | xargs -P 8 -I{} curl -s -m 60 ', With, ' -o /dev/null -w "%{http_code}\\n" --unix-socket ', Sock, ' "http://localhost/', What, '"'], Visit),
    shell(Visit, Out, _, 100000),
    ( proc_wait(Pid, 20000, _) -> true ; proc_stop(Pid) ),
    atomic_list_concat(Ls, '\n', Out),
    findall(N-L, ( member(L, Ls), atom_number(L, N) ), Ns), sort(Ns, Kinds),
    findall(N-Many, ( member(N-L, Kinds), aggregate_all(count, member(N-L, Ns), Many) ), Codes).

%% ---- a refusal is told ------------------------------------------------------------------

%% A PAGE THAT MEETS ANOTHER SESSION'S EVERY TIME IT RUNS: a GET is run four times
%% and answered 503, with one line; a request that asked for a websocket and got
%% an ordinary answer runs once, and has its line too -- which one after a GET on
%% the same connection had not
told(D, W, How) :-
    sh_join(['a refusal is told, ', How], Title), section(Title),
    sh_join([D, '/told.pl'], P), sh_join([D, '/told.sock'], Sock), sh_join([D, '/told.err'], Err),
    fixture(P,
            [ ':- use_module(library(httpd)).', ':- use_module(library(thread)).',
              'httpd_page(\'/met\', _, reply(200, [], \'never\')) :- flag(ran, N, N + 1), retract(z(X)), run_isolated(( retract(z(Y)), Y1 is Y + 1, assertz(z(Y1)), zigurat_commit ), _), assertz(z(X)).',
              'httpd_page(\'/ran\', _, reply(200, [], A)) :- get_flag(ran, N), set_flag(ran, 0), atom_number(A, N).',
              'serve_told(S) :- assertz(z(0)), zigurat_commit, httpd_serve(unix(S), [], 1).' ]),
    cocolog(C),
    sh_join(['timeout 60 ', C, ' ', W, ' run ', P, ' "serve_told(\'', Sock, '\')" > /dev/null 2> ', Err], Cmd),
    spawn(Cmd, Pid),
    ( unix_listening(Sock) -> true ; true ),
    U = 'http://localhost/',
    sh_join(['curl -s -m 60 -w " %{http_code}\n" --unix-socket ', Sock, ' -o /dev/null ', U, 'met --next -s -w " " --unix-socket ', Sock, ' ', U, 'ran --next -s -m 60 -w "%{http_code} " --unix-socket ', Sock,
             ' -o /dev/null -H "Connection: Upgrade" -H "Upgrade: websocket" ', U, 'met'], Visit),
    shell(Visit, Out, _, 100000),
    ( proc_wait(Pid, 20000, _) -> true ; proc_stop(Pid) ),
    split_string(Out, ' \n', ' \n', Ss), findall(A, ( member(S, Ss), S \== "", atom_string(A, S) ), As),
    check('a GET runs four times and is told; one that asks for a websocket once', As, ['503', '4', '503']),
    sh_join(['grep -c "writes were refused and rolled back" ', Err], G), shell(G, Lines, _),
    check('     and each has its line', Lines, '2').

%% ---- a green pool -------------------------------------------------------------------------

%% A TASK'S WRITES ARE KEPT AS IT MAKES THEM, down a connection of its worker's
%% own; one refused is that page's alone, and the next page writes. Over a
%% server's connection they all waited for the server's end, which one conflict
%% then took from them all
green_pool(D, W, How) :-
    sh_join(['a green pool, ', How], Title), section(Title),
    sh_join([D, '/green.pl'], P), sh_join([D, '/green.sock'], Sock),
    fixture(P,
            [ ':- use_module(library(httpd)).', ':- use_module(library(thread)).',
              'httpd_page(\'/order\', request(_, _, Q, _, _, _), reply(200, [], \'kept\')) :- member(n-A, Q), atom_number(A, N), assertz(gorder(N)).',
              'httpd_page(\'/hit\', _, reply(200, [], A)) :- retract(ghits(N)), N1 is N + 1, assertz(ghits(N1)), atom_number(A, N1).',
              'httpd_page(\'/kept\', _, reply(200, [], A)) :- other(L), term_to_atom(L, A).',
              'httpd_page(\'/ten\', _, reply(200, [], ok)) :- run_isolated(( retract(ghits(N)), N1 is N + 10, assertz(ghits(N1)), zigurat_commit ), true).',
              'httpd_page(\'/used\', _, reply(200, [], A)) :- statistics(store_used, N), atom_number(A, N).',
              'httpd_page(\'/hi\', _, reply(200, [], hi)).',
              'other(L) :- tmp_file(kept, F), run_isolated(( findall(X-o, catch(gorder(X), _, fail), L1), findall(X-g, catch(ghits(X), _, fail), L2), append(L1, L2, L0), open(F, write, S), format(S, "~q.~n", [L0]), close(S) ), _), open(F, read, R), read(R, L), close(R), delete_file(F).',
              'serve_green(S) :- assertz(ghits(0)), zigurat_commit, httpd_serve(unix(S), [concurrency(green(2))], 11).' ]),
    cocolog(C),
    sh_join(['env COCOLOG_GREEN_WORKERS=3 timeout 60 ', C, ' ', W, ' run ', P, ' "serve_green(\'', Sock, '\')" > /dev/null 2>&1'], Cmd),
    spawn(Cmd, Pid),
    ( unix_listening(Sock) -> true ; true ),
    asked(Sock, 'order?n=1', A1), asked(Sock, hit, A2),
    asked(Sock, kept, F1),
    check('what a page wrote is in the store while the server runs', A1/A2/F1, 'kept 200'/'1 200'/'[1-o,1-g] 200'),
    asked(Sock, ten, _), asked(Sock, hit, A3), asked(Sock, 'order?n=2', A4), asked(Sock, hit, A5),
    asked(Sock, kept, F2),
    check('one page is refused, another\'s write is kept, and the next that counts goes by what is there', A3/A4/A5/F2, 'another request was first 503'/'kept 200'/'12 200'/'[1-o,2-o,12-g] 200'),
    asked(Sock, used, U1),
    sh_join(['curl -s -m 60 -o /dev/null --unix-socket ', Sock, ' "http://localhost/hi?[1-50]"'], Many), shell(Many, _, _, 100000),
    asked(Sock, used, U2),
    check('a page that writes nothing leaves nothing in the store', U2, U1),
    ( proc_wait(Pid, 20000, _) -> true ; proc_stop(Pid) ).

asked(Sock, What, Said) :-
    sh_join(['curl -s -m 30 -w " %{http_code}" --unix-socket ', Sock, ' "http://localhost/', What, '"'], Cmd),
    shell(Cmd, Said, _, 60000).
