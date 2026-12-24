%% library(thread) -- threads that share nothing, channels that copy.
%%
%% THE TWO CLAIMS WORTH CHECKING are that it is really parallel and that
%% nothing is lost under contention. Everything else here is semantics --
%% what a closed channel does, what a failed thread reports -- and those are
%% cheap. The two that matter are the last two sections, and neither can be
%% checked by reading the code.
%%
%% CONTENTION IS CHECKED BY COUNTING, not by timing. Eight threads each send
%% a hundred terms into one channel; if the ring, the head index or the
%% condition variables were wrong the count comes out short or the run hangs,
%% and a count is a verdict where a stopwatch is an opinion.
%%
%% PARALLELISM IS CHECKED BY TIMING, because there is no other way. Four
%% threads doing the same work as one should take rather less than four times
%% as long, and the threshold here is deliberately loose: this proves the
%% threads are not taking turns, not that the scheduler is good.
%%
%%     cocolog -s test/thread.pl        from the checkout root
%%
%% ONE PROCESS FOR NINETEEN CHECKS, where test/thread.sh spawned one per
%% check (13.1 s on this machine). The timing pair is cleaner for it: the
%% .sh timed two whole processes, start-up included, and this times the
%% threads.

:- use_module('test/prelude.pl').

main :-
    (   catch(use_module(library(thread)), _, fail)
    ->  true
    ;   skip('(no library/thread.so -- sh modules/thread/build.sh)')
    ),
    scratch(D),
    %% A MODULE, loaded before any thread starts. This is how a thread sees
    %% a predicate at all: its store is empty, and what fills it is the
    %% process-wide module registry consulted on the first goal.
    atom_concat(D, '/work.pl', Work),
    fixture(Work,
            [ 'spin(0) :- !.',
              'spin(N) :- M is N - 1, spin(M).',
              '',
              '%% Sends Count terms into Ch, tagged with Who, then stops. The body of the',
              '%% contention case.',
              'flood(_, _, 0) :- !.',
              'flood(Ch, Who, N) :- channel_send(Ch, item(Who, N)), M is N - 1, flood(Ch, Who, M).',
              '',
              '%% Receive up to Want items, counting what actually arrived. The timeout is',
              '%% what turns a LOST message into a short count instead of a hung test --',
              '%% which is the difference between a failure that names itself and one that',
              '%% has to be killed and guessed at.',
              'th_drain_n(_, 0, N, N) :- !.',
              'th_drain_n(Ch, K, Acc, N) :-',
              '    channel_recv(Ch, 5000, _), !,',
              '    A is Acc + 1, K1 is K - 1,',
              '    th_drain_n(Ch, K1, A, N).',
              'th_drain_n(_, _, N, N).',
              '',
              '%% ---- what the lock section spawns ----',
              '%% Takes the lock, SAYS SO, and holds it until it is told to let go --',
              '%% which is what makes the exclusion check deterministic: the parent',
              '%% knows the child is inside before it tries.',
              'holder(M, Ready, Rel) :- mutex_lock(M), channel_send(Ready, in), channel_recv(Rel, _), mutex_unlock(M).',
              'named_holder(Ready, Rel) :- with_mutex(shared_name, ( channel_send(Ready, in), channel_recv(Rel, _) )).',
              '',
              '%% READY IS SENT WHILE THE MUTEX IS HELD, which is the whole of the',
              '%% lost-wakeup problem: the parent cannot take M to signal until this',
              '%% thread is inside cond_wait, because that is where M is released.',
              'waiter(C, M, Ready, Out) :- mutex_lock(M), channel_send(Ready, r), cond_wait(C, M), mutex_unlock(M), channel_send(Out, woke).',
              'nested(M, Out) :- with_mutex(M, with_mutex(M, true)), channel_send(Out, nested_ok).',
              '',
              '%% IS IT FREE? ONLY ANOTHER THREAD CAN SAY. A recursive mutex says yes to',
              '%% a trylock from the thread that already holds it -- that is what',
              '%% recursive MEANS -- so asking in the thread under test proves nothing.',
              'try_take(M, Out) :- ( mutex_trylock(M) -> mutex_unlock(M), channel_send(Out, free) ; channel_send(Out, still_held) ).',
              'leak(M, Out) :- catch(( mutex_lock(M), throw(x) ), _, true), channel_send(Out, leaked).',
              '',
              '%% Count up to K arrivals, or stop at the timeout -- a lost wakeup is a',
              '%% short count here rather than a suite that hangs.',
              'nrecv(_, 0, N, N) :- !.',
              'nrecv(Ch, K, A, N) :- channel_recv(Ch, 5000, _), !, A1 is A + 1, K1 is K - 1, nrecv(Ch, K1, A1, N).',
              'nrecv(_, _, N, N).',
              '',
              '%% ---- what the import section spawns ----',
              '%% Loads a library N times, each load noting its import, and asks',
              '%% current_predicate/1 of what it imported after each.',
              'loads(0) :- !.',
              'loads(N) :-',
              '    (   0 =:= N mod 2 -> use_module(library(lists), [append/3])',
              '    ;   use_module(library(lists))',
              '    ),',
              '    current_predicate(append/3),',
              '    M is N - 1, loads(M).',
              '',
              '%% ---- what the flags section spawns ----',
              '%% N updates of one flag, each read and written under the lock',
              'bump(0) :- !.',
              'bump(N) :- flag(th_count, C, C + 1), M is N - 1, bump(M).' ]),
    use_module(Work),
    a_thread, what_it_sees, a_channel, strings_cross, closed, backpressure, helpers, contention, imports,
    parallel, locks, conditions, message_refused(D), flags_shared, halt_hooks(D), bags_per_thread(D),
    limits_per_thread(D),
    depths_per_thread(D),
    sources_per_thread(D),
    thread_inits(D),
    thread_create_opts(D),
    shl(['rm -rf ', D]),
    at_once(D),
    checks_done.

a_thread :-
    section('a thread is a goal on a machine of its own'),
    written(( thread_create((X1 is 2+2, X1 =:= 4), I1), thread_join(I1, S1) ), S1, G1),
    check('it runs and joins', G1, true),
    %% A THREAD THAT FAILED IS A THREAD THAT RAN. Failing the join instead
    %% would make "it did not prove it" and "it never started" the same answer.
    written(( thread_create(fail, I2), thread_join(I2, S2) ), S2, G2),
    check('a goal that fails reports false, and join succeeds', G2, false),
    written(( thread_create((X3 is 1/0, write(X3)), I3), thread_join(I3, S3),
              ( S3 = exception(_) -> W3 = tagged ; W3 = S3 ) ), W3, G3),
    check('a goal that raises reports exception(Ball)', G3, tagged),
    written(( thread_create((X4 is 1/0, write(X4)), I4), thread_join(I4, S4),
              ( S4 = exception(error(evaluation_error(zero_divisor),
                                     context((/)/2, _))) -> W4 = named ; W4 = S4 ) ),
            W4, G4),
    check('and the ball is the term it raised, not its text', G4, named),
    written(( thread_create(throw(ball(B9a, B9a)), I9),
              thread_join(I9, exception(ball(V9a, V9b))),
              ( V9a == V9b -> W9 = shared ; W9 = not_shared ) ), W9, G9),
    check('a thrown ball comes back as the term, its variables shared', G9, shared),
    %% A THREAD'S GOAL IS STARTED FROM C, as swipl's thread_create/3 starts
    %% it: a structure's call/N is a frame of its own, `call/2', where a
    %% findall/3's would be compiled in place in its `'<meta-call>'/1'
    %% (3.43.0, test/files/meta_call_root.pl)
    written(( thread_create((true, call(no_such_pred, a)), I5),
              thread_join(I5, exception(error(E5, C5))),
              ( E5 = existence_error(procedure, no_such_pred/1),
                C5 = context(system:call/2, _) -> W5 = call2 ; W5 = E5-C5 ) ), W5, G5),
    check('a call/N in a thread goal''s structure names call/N', G5, call2),
    %% ...AND THE REST OF IT IS callProlog()'S (3.44.0, as with_output_to/2's,
    %% test/files/c_call_goals.pl): a plain goal is `'$c_call_prolog'/0''s,
    %% `\+ G' is the system's (\+)/1, G's qualifier naming what nothing
    %% defines, `(A, B)' compiled as ','/2 compiles it, each part user's.
    %% The goal is read into a machine of its own, where its module atom is
    %% heap cell 0: a qualifier was found by its cell, and lost there
    written(( thread_create(no_such_pred, I6),
              thread_join(I6, exception(error(E6, C6))),
              ( E6 = existence_error(procedure, no_such_pred/0),
                C6 = context(system:'$c_call_prolog'/0, _) -> W6 = c ; W6 = E6-C6 ) ),
            W6, G6),
    check('a plain goal is named by the C frame that calls it', G6, c),
    written(( thread_create(lists:(\+ no_such_pred), I7),
              thread_join(I7, exception(error(E7, C7))),
              ( E7 = existence_error(procedure, lists:no_such_pred/0),
                C7 = context(system:P7, _), P7 =.. [F7, N7, A7],
                F7 == '/', N7 == (\+), A7 == 1 -> W7 = not ; W7 = E7-C7 ) ), W7, G7),
    check('\\+ is the system''s (\\+)/1, and its goal its qualifier''s', G7, not),
    written(( thread_create((true, 1), I8),
              thread_join(I8, exception(error(E8, C8))),
              ( E8 = type_error(callable, (user:true, user:1)),
                C8 = context(system:P8, _), P8 =.. [F8, N8, A8],
                F8 == '/', N8 == ',', A8 == 2 -> W8 = and ; W8 = E8-C8 ) ), W8, G8),
    check('a conjunction is ,/2''s, its parts user''s', G8, and).

what_it_sees :-
    section('what a thread can see, and what it cannot'),
    %% The registry is process-wide, so a module loaded BEFORE the thread
    %% started is there. This is the whole reason a worker can be useful at all.
    written(( thread_create(spin(1000), I1), thread_join(I1, S1) ), S1, G1),
    check('a module loaded before it started is there', G1, true),
    %% ...and the parent's own clauses are NOT, because a thread's store is
    %% empty and clauses are shared through the database in this project, not
    %% memory. Documented rather than fixed: it is the share-nothing rule holding.
    written(( assertz(only_here(1)), thread_create(only_here(_), I2), thread_join(I2, S2),
              ( S2 = exception(_) -> A2 = unseen ; A2 = S2 ) ), A2, G2),
    check('a clause the PARENT asserted is not', G2, unseen).

a_channel :-
    section('a channel carries a term between two machines'),
    written(( channel_new(Ch1), thread_create(channel_send(Ch1, hello(world)), I1),
              channel_recv(Ch1, M1), thread_join(I1, _) ), M1, G1),
    check('a term crosses', G1, 'hello(world)'),
    %% STRUCTURE SURVIVES, which is what canonical form buys: quoted atoms and
    %% operators written as compounds, so the far machine reads the same term
    %% even having run no `op/3' of its own.
    written(( channel_new(Ch2),
              thread_create(channel_send(Ch2, f(1+2, 'an atom', [a,b|_], "xy")), I2),
              channel_recv(Ch2, f(A2, B2, C2, D2)), thread_join(I2, _),
              ( A2 == 1+2, B2 == 'an atom', C2 = [a,b|_], D2 == "xy" -> R2 = intact ; R2 = mangled ) ), R2, G2),
    check('and so does its structure, operators and all', G2, intact).

%% A STRING IS A STRING ON THE OTHER SIDE (4.0.0): a channel's message, a
%% thread's goal and the ball it raised, run_isolated/2's goal (its status is
%% a text for a person). Each crosses as text, in which "..." is a string and
%% nothing else -- a list of codes is written [104,105] -- and through 3.93.3
%% that text was read under the reader's default, so a string came back a
%% list of codes.
strings_cross :-
    section('a string is a string on the other side'),
    written(( atom_string(text, T1), atom_string('say "hi"', U1), channel_new(Ch1),
              thread_create(channel_send(Ch1, m(T1, [U1], "co", 'q"q')), I1),
              channel_recv(Ch1, m(A1, [B1], C1, D1)), thread_join(I1, _),
              ( string(A1), A1 == T1, string(B1), B1 == U1, C1 == "co", D1 == 'q"q' -> R1 = strings ; R1 = [A1,B1,C1,D1] ) ),
            R1, G1),
    check('a channel''s message: two strings, a list of codes and an atom', G1, strings),
    %% a zero character ended the text a message crosses as, through 3.93.3
    written(( string_codes(Z5, [0'a, 0, 0'b]), channel_new(Ch5), channel_send(Ch5, z(Z5, end)),
              catch(channel_recv(Ch5, 0, Y5), E5, Y5 = E5), ( Y5 == z(Z5, end) -> R5 = same ; R5 = Y5 ) ), R5, G5),
    check('one with a zero character in it', G5, same),
    written(( atom_string(text, T2),
              thread_create(( string(T2) -> throw(ball(T2)) ; throw(no_string(T2)) ), I2),
              thread_join(I2, exception(B2)),
              ( B2 = ball(X2), string(X2), X2 == T2 -> R2 = string ; R2 = B2 ) ), R2, G2),
    check('a thread''s goal holds one, and so does the ball it raised', G2, string),
    written(( atom_string(text, T3),
              run_isolated(( string(T3), atom_string(text, T3) ), S3),
              run_isolated(throw(ball(T3)), S4) ), S3-S4, G3),
    check('and run_isolated/2''s goal', G3, 'true-uncaught exception: ball("text")').

closed :-
    section('what a closed channel does'),
    written(( channel_new(Ch1), channel_close(Ch1),
              ( channel_recv(Ch1, _) -> R1 = got ; R1 = failed ) ), R1, G1),
    check('receiving from a closed empty channel FAILS', G1, failed),
    %% CLOSING DOES NOT DISCARD. Anything already queued comes out first, and
    %% only then does recv start saying no -- otherwise a close would silently
    %% drop whatever was in flight.
    written(( channel_new(Ch2), channel_send(Ch2, a), channel_send(Ch2, b),
              channel_close(Ch2), channel_recv(Ch2, X2), channel_recv(Ch2, Y2),
              ( channel_recv(Ch2, _) -> Z2 = more ; Z2 = done ),
              atomic_list_concat([X2,Y2,Z2], '-', R2) ), R2, G2),
    check('but what was queued before the close still comes out', G2, 'a-b-done'),
    written(( channel_new(Ch3), channel_close(Ch3),
              ( channel_send(Ch3, x) -> R3 = sent ; R3 = refused ) ), R3, G3),
    check('sending to a closed channel fails rather than raising', G3, refused),
    written(( channel_new(Ch4), ( channel_recv(Ch4, 300, _) -> R4 = got ; R4 = timed_out ) ), R4, G4),
    check('a timeout fails rather than hanging', G4, timed_out),
    written(( channel_new(Ch5), channel_send(Ch5, only), channel_recv(Ch5, 0, X5),
              ( channel_recv(Ch5, 0, _) -> Y5 = more ; Y5 = empty ),
              atomic_list_concat([X5,Y5], '-', R5) ), R5, G5),
    check('and zero means take only what is already there', G5, 'only-empty').

backpressure :-
    section('backpressure: a bounded channel makes the sender wait'),
    %% The sender fills the channel and then BLOCKS. If the bound were not
    %% enforced this would finish immediately with a size of 3; if the block
    %% were not released by the receive it would hang and time out.
    written(( channel_new(2, Ch1),
              thread_create((channel_send(Ch1,1), channel_send(Ch1,2), channel_send(Ch1,3), channel_send(Ch1,4)), I1),
              channel_recv(Ch1, _), channel_recv(Ch1, _), channel_recv(Ch1, _), channel_recv(Ch1, _),
              thread_join(I1, S1) ), S1, G1),
    check('a bounded channel holds no more than its capacity', G1, true).

helpers :-
    section('the helpers the Coco half adds'),
    %% The failure-driven consumer, and the reason `recv fails when closed and
    %% empty' is the right semantics: no sentinel value, no counting, the loop
    %% just ends. It runs in THIS thread, so assertz is the parent's own store.
    written(( channel_new(Ch1), channel_send(Ch1,1), channel_send(Ch1,2), channel_send(Ch1,3), channel_close(Ch1),
              channel_forall(Ch1, [T1]>>assertz(seen(T1))),
              findall(X1, seen(X1), L1), length(L1, N1) ), N1, G1),
    check('channel_forall reads until the channel is done', G1, '3'),
    written(( channel_new(Ch2), channel_send(Ch2,a), channel_send(Ch2,b),
              channel_drain(Ch2, L2), length(L2, N2) ), N2, G2),
    check('channel_drain takes what is queued without blocking', G2, '2'),
    written(( thread_pool(4, spin(1000), Ids3), thread_join_all(Ids3), length(Ids3, N3) ), N3, G3),
    check('thread_pool starts them and join_all waits', G3, '4').

contention :-
    section('NOTHING IS LOST UNDER CONTENTION, which is the channel''s real claim'),
    %% Eight threads, a hundred terms each, one channel. A wrong head index, a
    %% missed signal or a torn ring shows up as a short count or a hang -- and
    %% a count is a verdict where a stopwatch is an opinion.
    written(( channel_new(Ch1), thread_pool(8, flood(Ch1, w, 100), Ids1),
              th_drain_n(Ch1, 800, 0, N1), thread_join_all(Ids1) ), N1, G1),
    check('eight senders, 800 terms, all 800 arrive', G1, '800').

imports :-
    section('libraries loaded from eight threads at once'),
    %% EACH LOAD NOTES ITS IMPORT IN ONE LIST, the process's (current_
    %% predicate/1's, 3.42.0, swipl's module user), which grows as it goes.
    %% Through 3.42.1 nothing held it: two threads' loads grew it at once
    %% and freed it twice, and the process ended on `double free or
    %% corruption' or `realloc(): invalid old size' -- every run of this on
    %% the four-core Linux box. A crash ends the case with no verdict line.
    written(( thread_pool(8, loads(3000), Ids1),
              findall(S, ( member(I, Ids1), thread_join(I, S) ), Ss1) ), Ss1, G1),
    check('eight threads load 24 000 times, and each sees its import', G1,
          '[true,true,true,true,true,true,true,true]').

parallel :-
    section('and it is really parallel, not taking turns'),
    %% a million steps is about a second on this machine, and the claim is a
    %% RATIO -- the .sh spun three million to drown two process start-ups
    %% that are not in the measurement any more
    get_time(T0), thread_create(spin(1000000), I1), thread_join(I1, _), get_time(T1),
    One is round((T1 - T0) * 1000),
    get_time(T2), thread_pool(4, spin(1000000), Ids), thread_join_all(Ids), get_time(T3),
    Four is round((T3 - T2) * 1000),
    format("     one thread ~wms, four threads ~wms~n", [One, Four]),
    %% THE THRESHOLD IS LOOSE ON PURPOSE. Four times the work in under three
    %% times the time cannot happen if the threads are serialised; how much
    %% under depends on the machine, the allocator and what else is running,
    %% and this is not a benchmark.
    ( One > 0, Four < One * 3 -> R = parallel ; R = serial ),
    parallel_check('four times the work in well under four times the time', R).

%% ---- mutexes -------------------------------------------------------------
%%
%% THE CLAIM IS THAT IT EXCLUDES, and a lock that does not is indis-
%% tinguishable from one that does until the day it matters. It is checked
%% without a stopwatch: a child takes the lock and SAYS SO down a channel
%% before it lets go, so the parent knows it is inside, and `mutex_trylock'
%% either fails (right) or does not (wrong). No sleeps, no ratios.
%%
%% AND THAT IT ALWAYS RELEASES. Three ways out of `with_mutex/2' -- the goal
%% proves, fails, or throws -- and after each one another thread must be
%% able to take the lock. The throw is the one worth having: a bare
%% mutex_lock with a raising goal after it holds the lock for the life of
%% the process, and the deadlock that follows names whatever ran next.
locks :-
    section('mutexes: it excludes, and with_mutex always lets go'),
    written(( mutex_create(M1), channel_new(Rd1), channel_new(Rl1),
              thread_create(holder(M1, Rd1, Rl1), I1),
              channel_recv(Rd1, 5000, _),
              ( mutex_trylock(M1) -> R1 = taken ; R1 = blocked ),
              channel_send(Rl1, go), thread_join(I1, _) ), R1, G1),
    check('a lock another thread holds cannot be taken', G1, blocked),
    written(( mutex_create(M2), channel_new(Rd2), channel_new(Rl2),
              thread_create(holder(M2, Rd2, Rl2), I2),
              channel_recv(Rd2, 5000, _), channel_send(Rl2, go), thread_join(I2, _),
              ( mutex_trylock(M2) -> R2 = free ; R2 = still_held ) ), R2, G2),
    check('and once it lets go, it can', G2, free),
    %% ASKED FROM ANOTHER THREAD, ALWAYS. A recursive mutex says yes to a
    %% trylock from the thread that already holds it -- that is what recursive
    %% MEANS -- so `is it free?' asked here would answer yes either way, and
    %% these three checks would pass over a with_mutex that never unlocked at
    %% all. The last check in this section is the one that proves they bite.
    written(( mutex_create(M3), with_mutex(M3, true), channel_new(O3),
              thread_create(try_take(M3, O3), I3),
              ( channel_recv(O3, 5000, R3) -> true ; R3 = no_answer ),
              thread_join(I3, _) ), R3, G3),
    check('with_mutex unlocks after a goal that PROVED', G3, free),
    written(( mutex_create(M4), \+ with_mutex(M4, fail), channel_new(O4),
              thread_create(try_take(M4, O4), I4),
              ( channel_recv(O4, 5000, R4) -> true ; R4 = no_answer ),
              thread_join(I4, _) ), R4, G4),
    check('and after one that FAILED', G4, free),
    %% THE ONE THAT PAYS FOR THE PREDICATE. `mutex_lock(M), G, mutex_unlock(M)'
    %% with a raising G is a lock held until the process exits.
    written(( mutex_create(M5), catch(with_mutex(M5, throw(boom)), B5, true),
              channel_new(O5), thread_create(try_take(M5, O5), I5),
              ( channel_recv(O5, 5000, R5) -> true ; R5 = no_answer ),
              thread_join(I5, _),
              atomic_list_concat([B5, R5], '-', X5) ), X5, G5),
    check('and after one that THREW, with the ball still thrown', G5, 'boom-free'),
    written(( mutex_create(M6), findall(X6, with_mutex(M6, member(X6, [a,b,c])), L6) ), L6, G6),
    check('with_mutex is once/1, as SWI''s is', G6, '[a]'),
    %% A RECURSIVE MUTEX OR A DEADLOCK, and this check is the difference. It
    %% runs in a CHILD with a timeout on the answer, so a regression is a red
    %% line rather than a suite that has to be killed.
    written(( mutex_create(M7), channel_new(Out7),
              thread_create(nested(M7, Out7), I7),
              ( channel_recv(Out7, 5000, R7) -> true ; R7 = deadlocked ),
              thread_detach(I7) ), R7, G7),
    check('the mutexes are recursive: with_mutex nests', G7, nested_ok),
    %% THE SHAPE AND THE CULPRIT, NOT THE SLOT NUMBER. Which slot a mutex
    %% gets depends on how many the checks above made, so a pin on the number
    %% is a pin on the order of this case.
    written(( mutex_create(M8), catch(mutex_unlock(M8), error(E8, _), true),
              E8 = permission_error(A8, T8, C8),
              ( C8 == M8 -> S8 = the_one_we_passed ; S8 = somebody_else ),
              atomic_list_concat([A8, T8, S8], '-', X8) ), X8, G8),
    check('unlocking one you do not hold is a permission_error', G8,
          'unlock-mutex-the_one_we_passed'),
    %% A NAME IS A LOCK, and this is why it exists: nothing was handed to the
    %% child. An httpd page is proved on a machine given no handle at all.
    written(( channel_new(Rd9), channel_new(Rl9),
              thread_create(named_holder(Rd9, Rl9), I9),
              channel_recv(Rd9, 5000, _),
              ( mutex_trylock(shared_name) -> R9 = taken ; R9 = blocked ),
              channel_send(Rl9, go), thread_join(I9, _) ), R9, G9),
    check('an ATOM is a lock the whole process shares, no handle passed', G9, blocked),
    %% AND THE CHECK THAT THE THREE RELEASE CHECKS ARE NOT VACUOUS: the same
    %% question, asked the same way, of a thread that took the lock and let a
    %% throw carry it past the unlock. That is exactly what `with_mutex'
    %% exists to prevent, so this must answer the other way.
    written(( mutex_create(M10), channel_new(O10), channel_new(L10),
              thread_create(leak(M10, L10), I10),
              channel_recv(L10, 5000, _), thread_join(I10, _),
              thread_create(try_take(M10, O10), J10),
              ( channel_recv(O10, 5000, R10) -> true ; R10 = no_answer ),
              thread_join(J10, _) ), R10, G10),
    check('and a lock a throw carried past its unlock IS seen as held', G10, still_held).

%% ---- condition variables -------------------------------------------------
%%
%% WHAT A CHANNEL CANNOT SAY IS `EVERYBODY'. One message goes to one
%% receiver; a start gate wakes all of them, and that is `cond_broadcast/1'.
%% Both checks below spawn waiters that send READY while holding the mutex,
%% so the signaller cannot take it until they are genuinely inside the wait
%% -- a lost wakeup would otherwise be a test that passes most mornings.
conditions :-
    section('condition variables: one waiter woken, then all of them'),
    written(( cond_create(C1), mutex_create(M1), channel_new(Rd1), channel_new(Out1),
              thread_create(waiter(C1, M1, Rd1, Out1), I1),
              channel_recv(Rd1, 5000, _),
              mutex_lock(M1), cond_signal(C1), mutex_unlock(M1),
              ( channel_recv(Out1, 5000, R1) -> true ; R1 = never_woke ),
              thread_join(I1, _) ), R1, G1),
    check('a signal wakes a waiter, which takes the mutex back', G1, woke),
    written(( cond_create(C2), mutex_create(M2), channel_new(Rd2), channel_new(Out2),
              thread_pool(4, waiter(C2, M2, Rd2, Out2), Ids2),
              nrecv(Rd2, 4, 0, Ready2),
              mutex_lock(M2), cond_broadcast(C2), mutex_unlock(M2),
              nrecv(Out2, 4, 0, Woke2), thread_join_all(Ids2),
              atomic_list_concat([Ready2, Woke2], '-', X2) ), X2, G2),
    check('and ONE broadcast wakes all four of them', G2, '4-4'),
    written(( cond_create(C3), mutex_create(M3), mutex_lock(M3),
              ( cond_wait(C3, M3, 300) -> R3 = woke ; R3 = timed_out ),
              mutex_unlock(M3) ), R3, G3),
    check('a timed wait fails rather than hanging', G3, timed_out),
    written(( cond_create(C4), mutex_create(M4),
              catch(cond_wait(C4, M4), error(E4, _), true),
              E4 = permission_error(A4, T4, C4b),
              ( C4b == M4 -> S4 = the_mutex ; S4 = something_else ),
              atomic_list_concat([A4, T4, S4], '-', X4) ), X4, G4),
    check('waiting without the mutex is a permission_error', G4,
          'wait-mutex-the_mutex'),
    %% THE UNDEFINED BEHAVIOUR, REFUSED BY NAME. cond_wait releases the mutex
    %% ONCE; at depth two it would release nothing and sleep holding it.
    written(( cond_create(C5), mutex_create(M5), mutex_lock(M5), mutex_lock(M5),
              catch(cond_wait(C5, M5), error(E5, _), true),
              mutex_unlock(M5), mutex_unlock(M5),
              E5 = permission_error(A5, T5, C5b),
              ( C5b == M5 -> S5 = the_mutex ; S5 = something_else ),
              atomic_list_concat([A5, T5, S5], '-', X5) ), X5, G5),
    check('and waiting on one held TWICE is refused, not undefined', G5,
          'wait-recursive_mutex-the_mutex').

%% ---- a message with no memory for its text (3.64.6) -----------------------
%%
%% A CHANNEL CARRIES A TERM AS ITS TEXT, and a text whose buffer the
%% allocator refused room for, even as little as it needed, is short of a
%% piece: the machine that wrote it is finished, and through 3.64.5 the send
%% went on and put the short text in the channel for another thread to read
%% as some other term, or as none. A green task sends here, so that the
%% world goes on past the task its refusal finished, under one worker, so
%% that the N-th request is the same one in every run; test/refuse.c refuses
%% each request the send makes in turn, once and twice in a row. What
%% reaches the channel must be the message whole or nothing: the send
%% answered (`sent'), raised resource_error(memory) for a growth given less
%% than it asked (`late', the message whole) or for a request refused
%% (`refused', nothing sent), or the task was finished after its send
%% (`finished') or before it -- `withheld', which a text refused outright
%% must come to at least once; or the run ends as a host out of memory ends.
%% And the text is the buffer handed over, no copy of it: a copy refused
%% reached the task as a term that `would not write'.
message_refused(D) :-
    section('a message with no memory for its text'),
    atom_concat(D, '/mr', Dir),
    (   refuse_shim(Dir, Shim)
    ->  atom_concat(Dir, '/mr.pl', File), mr_fixture(File),
        atom_concat(Dir, '/mr.sh', Sweep), mr_sweep(Sweep),
        cocolog(C),
        sh_join(['sh ', Sweep, ' ', C, ' ', Shim, ' ', File], Cmd),
        shell(Cmd, Out, _, 300000),
        check('each request of a green send refused in turn, once and twice: the message whole or none (Z, K)', Out, clean)
    ;   true
    ).

%% the program: one line, what the task said and what reached the channel
mr_fixture(Path) :-
    fixture(Path,
            [ ':- use_module(library(thread)).',
              'rf_mark(N) :- catch(( getenv(N, _) -> true ; true ), _, true).',
              'mr_list(L) :- length(L, 600), maplist(=(x), L).',
              'mr_send(Ch, Ch2, L) :- catch(( rf_mark(''REFUSE_ON''), channel_send(Ch, m(L)), S = sent ), E, S = E), rf_mark(''REFUSE_OFF''), channel_send(Ch2, S).',
              'mr_world(Ch, Ch2, L) :- go(mr_send(Ch, Ch2, L), F), catch(await(F), _, true).',
              'mr_got(Ch, L, G) :- catch(( channel_recv(Ch, 0, M) -> ( M == m(L) -> G = whole ; G = other ) ; G = none ), _, G = unread).',
              'mr_said(sent, whole) :- !, write(sent).',
              'mr_said(error(resource_error(memory), _), whole) :- !, write(late).',
              'mr_said(error(resource_error(memory), _), none) :- !, write(refused).',
              'mr_said(none, whole) :- !, write(finished).',
              'mr_said(none, none) :- !, write(withheld).',
              'mr_said(S, G) :- writeq(S-G).',
              'main :- mr_list(L), channel_new(Ch), channel_new(Ch2), catch(async_run(mr_world(Ch, Ch2, L)), _, true), ( channel_recv(Ch2, 0, S) -> true ; S = none ), mr_got(Ch, L, G), mr_said(S, G), nl.' ]).

mr_sweep(Path) :-
    fixture(Path,
            [ '# mr.sh COCOLOG SHIM FILE: `COCOLOG run FILE main'' under one green',
              '# worker, once for each request the send between its marks makes, that',
              '# one refused, and again with that one and the next refused: a growth',
              '# refused outright. Prints clean when every run said the message reached',
              '# the channel whole or not at all, or ended as a host out of memory',
              '# ends, and one run withheld it; else what was wrong.',
              'c=$1; shim=$2; f=$3',
              'export COCOLOG_GREEN_WORKERS=1',
              'n=$( REFUSE_REPORT=1 LD_PRELOAD=$shim $c --local run $f main 2>&1 >/dev/null | sed -n ''s/^REFUSE count //p'' )',
              '[ -n "$n" ] && [ "$n" -gt 0 ] || { echo nocount; exit 0; }',
              'bad=""; seen=0',
              'for k in 1 2; do',
              '  i=1',
              '  while [ $i -le $((n + 1)) ]; do',
              '    o=$( timeout 30 env REFUSE_N=$i REFUSE_RUN=$k LD_PRELOAD=$shim $c --local run $f main 2>/dev/null ); x=$?',
              '    case "$o $x" in',
              '      "sent 0"|"late 0"|"refused 0"|"finished 0"|" 2") ;;',
              '      "withheld 0") seen=1;;',
              '      *) bad="$bad #$k.$i:$o $x";;',
              '    esac',
              '    i=$((i + 1))',
              '  done',
              'done',
              'if [ -n "$bad" ]; then echo "wrong of $n:$bad" | cut -c1-400',
              'elif [ $seen = 1 ]; then echo clean',
              'else echo "none withheld of $n"; fi' ]).

%% SWIPL'S FLAGS ARE THE PROCESS'S (3.70.0), as its GD->flags are: what a
%% thread sets the main thread reads after the join, and four threads'
%% flag/3 updates of one key are each read and written under the table's
%% lock, as swipl's with_mutex('$flag', _) makes them -- none is lost
flags_shared :-
    section('flags are the process''s, every thread''s'),
    written(( set_flag(th_seen, 0), thread_create(set_flag(th_seen, from_thread), I1),
              thread_join(I1, _), get_flag(th_seen, V1) ), V1, G1),
    check('a thread''s set_flag/2 is the main thread''s get_flag/2', G1, from_thread),
    written(( set_flag(th_count, 0),
              findall(I2, ( between(1, 4, _), thread_create(bump(5000), I2) ), Is2),
              forall(member(J2, Is2), thread_join(J2, _)),
              get_flag(th_count, V2) ), V2, G2),
    check('four threads'' 5000 flag/3 updates each are 20000', G2, '20000').

%% THE at_halt/1 HOOKS ARE THE PROCESS'S (3.71.0), as swipl's '$at_halt'/2
%% is one predicate every thread asserts into: a hook a thread registers
%% runs as the process ends. A library(thread) thread's halt is not the
%% process's here -- it ends the thread alone, where swipl's ends the
%% process -- so it runs none, and the main thread's hooks run at its own
%% end (COMPAT.md). A module's `:- at_halt(G)', read again into the store of
%% every thread that loads it and by every consult of it, registers once:
%% the same goal at the same place is the same hook
halt_hooks(D) :-
    section('the at_halt/1 hooks are the process''s, and a thread''s halt is its own'),
    atom_concat(D, '/hk_reg.pl', F1),
    fixture(F1, ['main :- thread_create(at_halt((write(from_thread), nl)), T),',
                 '        thread_join(T, S), print(S), nl.']),
    sh_join(['-s ', F1, ' 2>&1'], A1),
    cocolog_run(A1, Got1, Rc1),
    check('a hook a thread registers runs as the process ends', Got1-Rc1, 'true\nfrom_thread'-0),
    atom_concat(D, '/hk_halt.pl', F2),
    fixture(F2, ['main :- at_halt((write(main_hook), nl)), thread_create(halt(3), T),',
                 '        thread_join(T, S), print(S), nl.']),
    sh_join(['-s ', F2, ' 2>&1'], A2),
    cocolog_run(A2, Got2, Rc2),
    check('a thread''s halt ends the thread and runs no hook; main''s end does', Got2-Rc2,
          'false\nmain_hook'-0),
    atom_concat(D, '/hk_mod.pl', M3),
    fixture(M3, [':- module(hk_mod, [hk_go/0]).',
                 ':- at_halt((write(module_hook), nl)).',
                 'hk_go.']),
    atom_concat(D, '/hk_dup.pl', F3),
    %% the goals name the module by its path: a goal looks in the working
    %% directory, the checkout's root here
    format(atom(L3), 'main :- thread_create(use_module(~q), T), thread_join(T, S), print(S), nl.', [M3]),
    fixture(F3, [':- use_module(hk_mod).', L3]),
    sh_join(['-s ', F3, ' 2>&1'], A3),
    cocolog_run(A3, Got3, Rc3),
    check('a module''s directive read into a thread''s store as well runs once',
          Got3-Rc3, 'true\nmodule_hook'-0),
    atom_concat(D, '/hk_dup2.pl', F4),
    format(atom(L5), 'main :- thread_create(use_module(~q), T), thread_join(T, S), print(S), nl,', [M3]),
    format(atom(L6), '        consult(~q), consult(~q).', [M3, M3]),
    fixture(F4, [':- use_module(hk_mod).', L5, L6]),
    sh_join(['-s ', F4, ' 2>&1'], A4),
    cocolog_run(A4, Got4, Rc4),
    check('...and consulted twice after, once still', Got4-Rc4, 'true\nmodule_hook'-0).

%% FINDNSOLS/4'S BAGS ARE A MACHINE'S (3.72.0): a thread's chunks are its
%% own, beside the main thread's, and a thread whose goal ends with its
%% findnsols/4 call's frames open leaves its bag to its machine's free
%% (`coco_b_bags_free'), its next one made as before
bags_per_thread(D) :-
    section('findnsols/4 in a thread: its bags its machine''s'),
    atom_concat(D, '/fn_thread.pl', F1),
    fixture(F1, ['ch(N, M, Ls) :- findall(L, findnsols(N, X, between(1, M, X), L), Ls).',
                 'open(L) :- findnsols(2, X, between(1, 9, X), L).',
                 'main :- thread_create(ch(2, 5, _), T1), ch(3, 7, B),',
                 '        thread_join(T1, S1), print(S1-B), nl,',
                 '        findall(S, ( between(1, 20, _), thread_create(open(_), T), thread_join(T, S) ), Ss),',
                 '        print(Ss), nl, ch(4, 5, C), print(C), nl.']),
    sh_join(['-s ', F1, ' 2>&1'], A1),
    cocolog_run(A1, Got1, Rc1),
    check('a thread''s chunks and the main thread''s, and threads ended with a bag open',
          Got1-Rc1,
          'true-[[1,2,3],[4,5,6],[7]]\n[true,true,true,true,true,true,true,true,true,true,true,true,true,true,true,true,true,true,true,true]\n[[1,2,3,4],[5]]'-0),
    %% a thread that halts inside its findnsols/4 call ends with no cut, its
    %% cleanup never run: its machine's free gives the bag back, which
    %% memcheck counts. Where the box has no valgrind the check says so
    (   sh_exit('command -v valgrind >/dev/null 2>&1', 0)
    ->  atom_concat(D, '/fn_halt.pl', F2),
        fixture(F2, [':- use_module(library(thread)).',
                     'hl :- findnsols(2, X, between(1, 9, X), _), halt.',
                     'main :- findall(S, ( between(1, 5, _), thread_create(hl, T), thread_join(T, S) ), Ss),',
                     '        print(Ss), nl.']),
        cocolog(C),
        sh_join(['valgrind --leak-check=full --show-leak-kinds=definite --errors-for-leak-kinds=definite ',
                 '-q --error-exitcode=9 ', C, ' -s ', F2, ' 2>&1'], Cmd2),
        shell(Cmd2, Out2, Exit2),
        check('a thread halted inside findnsols/4: its bag freed with its machine',
              Out2-Exit2, '[false,false,false,false,false]'-0)
    ;   format("   SKIP (no valgrind here)~n", [])
    ).

%% CALL_WITH_INFERENCE_LIMIT/3'S LIMIT IS A THREAD'S (3.73.0), as swipl's is
%% its thread's: a thread's call raises in it, at its limit, and a thread a
%% limited goal starts spends none of its creator's limit -- its count is
%% its own machine's, from 0
limits_per_thread(D) :-
    section('call_with_inference_limit/3 in a thread: its limit its own'),
    atom_concat(D, '/il_thread.pl', F1),
    fixture(F1, ['loop :- loop.',
                 'cnt(0) :- !.', 'cnt(N) :- N1 is N - 1, cnt(N1).',
                 'main :- thread_create((call_with_inference_limit(loop, 1000, R), print(R), nl), T1),',
                 '        thread_join(T1, S1),',
                 '        call_with_inference_limit((thread_create(cnt(100000), T2), thread_join(T2, S2)), 1000, R2),',
                 '        print(S1-S2-R2), nl.']),
    sh_join(['-s ', F1, ' 2>&1'], A1),
    cocolog_run(A1, Got1, Rc1),
    check('a thread''s limit raises in it, and a thread spends none of its creator''s',
          Got1-Rc1, 'inference_limit_exceeded\ntrue-true-!'-0).

%% CALL_WITH_DEPTH_LIMIT/3'S LIMIT IS A THREAD'S (3.74.0), as swipl's
%% depth_info is its thread's: a thread's call is failed at its own limit,
%% a thread a limited goal starts runs with none (its count of 10 000
%% levels under a limit of 5), a thread's depth is its own, and the
%% creator's goal beside it reaches what it would alone. Each answer is
%% swipl 9.0.4's but the limited goal's own depth, 2, where swipl's is 3:
%% its thread_create/2 is a clause over thread_create/3, whose C runs a
%% frame below it, and cocolog's library(thread) is a module of its own
depths_per_thread(D) :-
    section('call_with_depth_limit/3 in a thread: its limit its own'),
    atom_concat(D, '/dl_thread.pl', F1),
    fixture(F1, ['loop :- loop.',
                 'cnt(0) :- !.', 'cnt(N) :- N1 is N - 1, cnt(N1).',
                 'main :- thread_create((call_with_depth_limit(loop, 100, R), print(R), nl), T1),',
                 '        thread_join(T1, S1),',
                 '        call_with_depth_limit((thread_create(cnt(10000), T2), thread_join(T2, S2)), 5, R2),',
                 '        thread_create((call_with_depth_limit(cnt(50), 1000, R3), print(R3), nl), T3),',
                 '        call_with_depth_limit(cnt(20), 1000, R4),',
                 '        thread_join(T3, S3),',
                 '        print(S1-S2-R2-S3-R4), nl.']),
    sh_join(['-s ', F1, ' 2>&1'], A1),
    cocolog_run(A1, Got1, Rc1),
    check('a thread''s limit fails in it, a thread runs free of its creator''s, and each depth is its own',
          Got1-Rc1, 'depth_limit_exceeded\n51\ntrue-true-2-true-21'-0).

%% THE SOURCE FILES ARE THE PROCESS'S (3.78.0), as swipl's records are: a
%% file a thread consults is one the main thread lists, beside the -s file,
%% and no library a thread's store preloads is one. Its predicates are
%% defined in the thread's store alone, so the thread finds the file of
%% one and the main thread none, where swipl's one database finds it in
%% both (COMPAT.md)
sources_per_thread(D) :-
    section('source_file/1,2 in a thread: the files the process''s'),
    atom_concat(D, '/sf_loaded.pl', F2),
    fixture(F2, ['sf_p(1).']),
    atom_concat(D, '/sf_thread.pl', F1),
    format(atom(L1), 'main :- thread_create((consult(~q), here(_)), T), thread_join(T, S),', [F2]),
    fixture(F1, ['b(L0, L) :- findall(B, ( member(F, L0), file_base_name(F, B) ), L).',
                 'here(R) :- findall(F, source_file(F), Fs), b(Fs, R1),',
                 '           findall(F, source_file(sf_p(_), F), Gs), b(Gs, R2),',
                 '           R = R1-R2, print(R), nl.',
                 L1,
                 '        here(_), print(S), nl.']),
    sh_join(['-s ', F1, ' 2>&1'], A1),
    cocolog_run(A1, Got1, Rc1),
    check('a thread''s file is the process''s, its predicates its store''s',
          Got1-Rc1,
          '[\'sf_thread.pl\',\'sf_loaded.pl\']-[\'sf_loaded.pl\']\n[\'sf_thread.pl\',\'sf_loaded.pl\']-[]\ntrue'-0).

%% THREAD_INITIALIZATION/1 RUNS ITS GOAL NOW AND IN EVERY LATER THREAD
%% (3.82.2, swipl's boot/toplevel.pl's '$at_thread_initialization'/1): a
%% thread made before it sees none of it, one made after it sees its
%% assertion from the start, goals run in registration order, a failing
%% goal is passed over, and a new thread takes a goal's first answer, as
%% swipl's '$thread_init' does: `( call(Goal) -> fail ; fail )'.
thread_inits(D) :-
    section('thread_initialization/1: now, and at the start of each later thread'),
    atom_concat(D, '/ti_mod.pl', Fm),
    fixture(Fm, [':- thread_initialization(assertz(ti_mod_ran)).']),
    format(atom(Lm), ':- use_module(~q).', [Fm]),
    atom_concat(D, '/ti.pl', F1),
    fixture(F1, [Lm,
                 'main :-',
                 '    thread_create(( (catch(ti(before), _, fail) -> R = present ; R = absent),',
                 '                    print(before(R)), nl ), T0),',
                 '    thread_join(T0, true),',
                 '    thread_initialization(assertz(ti(now))),',
                 '    ( ti(now) -> M = yes ; M = no ), print(now(M)), nl,',
                 '    thread_initialization(assertz(ti(order(a)))),',
                 '    thread_initialization(assertz(ti(order(b)))),',
                 '    ignore(thread_initialization(fail)),',
                 '    thread_initialization((member(Y, [1,2]), assertz(ti(many(Y))))),',
                 '    thread_create(( (ti(now) -> N1 = yes ; N1 = no),',
                 '                    findall(X, ti(order(X)), L2),',
                 '                    findall(X, ti(many(X)), L3),',
                 '                    findall(x, ti_mod_ran, L5),',
                 '                    print(N1-L2-L3-L5), nl ), T1),',
                 '    thread_join(T1, S1), print(S1), nl,',
                 '    thread_create(( findall(X, ti(order(X)), L4), print(L4), nl ), T2),',
                 '    thread_join(T2, S2), print(S2), nl.']),
    sh_join(['-s ', F1, ' 2>&1'], A1),
    cocolog_run(A1, Got1, Rc1),
    check('runs now, then in each later thread before its goal, a module directive once',
          Got1-Rc1,
          'before(absent)\nnow(yes)\nyes-[a,b]-[1]-[x]\ntrue\n[a,b]\ntrue'-0).

%% THREAD_CREATE/3 AND ITS OPTIONS (3.82.3, swipl 9.0.4's pl-thread.c and
%% pl-option.c): alias, detached, at_exit and c_stack (in bytes, 8 MB at
%% least) act; debug, stack_limit and queue_max_size are read and passed
%% over, and so is an option of one argument swipl does not name; `Name =
%% Value' and a boolean's bare name are options. The errors are swipl's in
%% swipl's order, each naming system:thread_create/3, a bound Id
%% thread_create/3 bare with its argument's place; thread_create/2 is
%% thread_create/3 with [].
thread_create_opts(D) :-
    section('thread_create/3: options'),
    atom_concat(D, '/tco.pl', F1),
    fixture(F1, [
        'raised(exception(Ball)) :-',
        '    Ball = error(F, _), print(F), nl.',
        'err(G) :-',
        '    catch((G, write(no_error)), error(F, context(P, M)),',
        '          ( print(F-P), ( var(M) -> true ; print(-M) ) )), nl.',
        'main :-',
        '    thread_create((_X = 1, true), I1, []),',
        '    thread_join(I1, S1), print(S1), nl,',
        '    channel_new(Ch), thread_create(channel_send(Ch, done), _, [detached(true)]),',
        '    channel_recv(Ch, M), print(M), nl,',
        '    thread_create(true, myworker, [alias(myworker)]),',
        '    thread_join(myworker, S2), print(S2), nl,',
        '    channel_new(Ch2),',
        '    thread_create(true, I3, [at_exit(channel_send(Ch2, exited))]),',
        '    channel_recv(Ch2, E), print(E), nl,',
        '    thread_join(I3, S3), print(S3), nl,',
        '    thread_create(true, I4, [debug(false), stack_limit(1000000), c_stack(512),',
        '                             queue_max_size(10), nosuch(1), inherit_from(main)]),',
        '    thread_join(I4, S4), print(S4), nl,',
        '    channel_new(Ch3),',
        '    thread_create(channel_send(Ch3, bare), _, [detached, debug = on, alias = bw]),',
        '    channel_recv(Ch3, B), print(B), nl,',
        '    channel_new(Ch4),',
        '    thread_create((statistics(c_stack, L), channel_send(Ch4, L)), I5,',
        '                  [c_stack(16777216)]),',
        '    channel_recv(Ch4, L5), thread_join(I5, _), print(L5), nl,',
        '    thread_create(_, I6), thread_join(I6, S6), raised(S6),',
        '    thread_create(1, I7), thread_join(I7, S7), raised(S7),',
        '    thread_create(user:_, I8, []), thread_join(I8, S8), raised(S8),',
        '    channel_new(Hold), channel_new(Ready),',
        '    thread_create((channel_send(Ready, up), channel_recv(Hold, _)), held, [alias(held)]),',
        '    channel_recv(Ready, _),',
        '    err(thread_create(true, _, [alias(held)])),',
        '    err(thread_create(true, _, [alias(main)])),',
        '    err(thread_create(true, _, [inherit_from(held)])),',
        '    channel_send(Hold, go), thread_join(held, _),',
        '    err(thread_create(true, _, [bad(1, 2)])),',
        '    err(thread_create(true, _, [nosuch])),',
        '    err(thread_create(true, _, [alias])),',
        '    err(thread_create(true, _, [7])),',
        '    err(thread_create(true, _, [_])),',
        '    err(thread_create(true, _, [f(a) = 1])),',
        '    err(thread_create(true, _, [detached(maybe)])),',
        '    err(thread_create(true, _, [detached(_)])),',
        '    err(thread_create(true, _, [c_stack(-1)])),',
        '    err(thread_create(true, _, [c_stack(1.5)])),',
        '    err(thread_create(true, _, [alias(1)])),',
        '    err(thread_create(true, _, [a(1)|b])),',
        '    err(thread_create(true, _, [a(1)|_])),',
        '    err(thread_create(true, _, nolist)),',
        '    err(thread_create(true, _, [at_exit(1)])),',
        '    err(thread_create(true, _, [inherit_from(nosuch_thread)])),',
        '    err(thread_create(true, _, [inherit_from(f(x))])),',
        '    err(thread_create(true, foo, [])),',
        '    err(thread_create(true, foo, [alias(bar)])),',
        '    err(thread_create(1, _, [bad(1, 2)])),',
        '    err(thread_create(true, foo)),',
        '    err(thread_create(1, _)),',
        '    err(thread_create(true, _, [bad(1, 2), _])),',
        '    err(thread_create(true, _, [detached(maybe)|b])).']),
    sh_join(['-s ', F1, ' 2>&1'], A1),
    cocolog_run(A1, Got1, Rc1),
    atomic_list_concat([
        true, done, true, exited, true, true, bare, 16777216,
        instantiation_error, 'type_error(callable,1)', instantiation_error,
        'permission_error(create,thread,held)-(system:thread_create/3)-\'Alias name already taken\'',
        'permission_error(create,thread,main)-(system:thread_create/3)-\'Alias name already taken\'',
        no_error,
        'type_error(option,bad(1,2))-(system:thread_create/3)',
        'type_error(option,nosuch)-(system:thread_create/3)',
        'type_error(option,alias)-(system:thread_create/3)',
        'type_error(option,7)-(system:thread_create/3)',
        'instantiation_error-(system:thread_create/3)',
        'type_error(option,f(a)=1)-(system:thread_create/3)',
        'type_error(bool,maybe)-(system:thread_create/3)',
        'instantiation_error-(system:thread_create/3)',
        'domain_error(not_less_than_zero,-1)-(system:thread_create/3)',
        'type_error(integer,1.5)-(system:thread_create/3)',
        'type_error(atom,1)-(system:thread_create/3)',
        'type_error(list,b)-(system:thread_create/3)',
        'instantiation_error-(system:thread_create/3)',
        'type_error(list,nolist)-(system:thread_create/3)',
        'type_error(callable,1)-(system:thread_create/3)',
        'existence_error(thread,nosuch_thread)-(system:thread_create/3)',
        'type_error(thread,f(x))-(system:thread_create/3)',
        'uninstantiation_error(foo)-thread_create/3-\'2-nd argument\'',
        'uninstantiation_error(foo)-thread_create/3-\'2-nd argument\'',
        'type_error(callable,1)-(system:thread_create/3)',
        'uninstantiation_error(foo)-thread_create/3-\'2-nd argument\'',
        no_error,
        'type_error(option,bad(1,2))-(system:thread_create/3)',
        'type_error(bool,maybe)-(system:thread_create/3)'], '\n', Want1),
    check('options, errors and their order, as swipl 9.0.4 answers', Got1-Rc1, Want1-0).

%% ---- what the process has one of, and every thread uses (4.7.1) -------------
%%
%% THREE THREADS THAT LOAD THE SAME THREE HUNDRED FILES, and three that declare
%% operators and read terms with them. The registry of modules and the table of
%% operators grew by moving, under whoever was walking them, and two threads that
%% loaded one new file at once each registered it. Through 4.7.0 45 runs of 60 of
%% the first ended in a crash or a clause twice, and 20 of 20 of the second: eight
%% runs of each say so all but surely
at_once(D) :-
    section('threads that load the same files, and that declare operators, at the same moment'),
    atom_concat(D, '/same', Same),
    sh_join(['mkdir -p ', Same, '; i=0; while [ $i -lt 300 ]; do echo "s$i(one)." > ', Same, '/s$i.pl; i=$((i+1)); done'], Mk), shl([Mk]),
    atom_concat(D, '/loads.pl', F1),
    sh_join(['w :- forall(between(0, 299, I), ( atomic_list_concat([\'', Same, '/s\', I, \'.pl\'], F), atom_concat(s, I, P), use_module(F), G =.. [P, X], findall(X, G, L), ( L == [one] -> true ; throw(wrong(I, L)) ) )).'], W1),
    fixture(F1, [ ':- use_module(library(thread)).', W1,
                  'main :- findall(T, ( member(_, [1,2,3]), thread_create(w, T, []) ), Ts), findall(S, ( member(T, Ts), thread_join(T, S) ), Ss), print(Ss), nl.' ]),
    eight(F1, R1), check('each finds each file\'s one clause, in eight runs', R1, []),
    atom_concat(D, '/ops.pl', F2),
    fixture(F2, [ ':- use_module(library(thread)).',
                  'w(K) :- forall(between(1, 400, I), ( atomic_list_concat([op_, K, \'_\', I], N), op(700, xfx, N), atomic_list_concat([\'a \', N, \' b\'], T), term_to_atom(X, T), X =.. [N, a, b], term_to_atom(p + q * r, \'p + q * r\') )).',
                  'main :- findall(T, ( member(K, [1,2,3]), thread_create(w(K), T, []) ), Ts), findall(S, ( member(T, Ts), thread_join(T, S) ), Ss), print(Ss), nl.' ]),
    eight(F2, R2), check('and each reads by its own operators and the system\'s, in eight', R2, []),
    %% swipl's autoloader, in whichever thread the call is made: through 4.7.1
    %% existence_error(procedure, open/3) while any other thread ran
    atom_concat(D, '/first.pl', F3), atom_concat(D, '/first.txt', T3), shl(['echo \'hello(there).\' > ', T3]),
    sh_join(['w :- open(\'', T3, '\', read, S), read(S, X), close(S), X == hello(there), predsort([O, A, B]>>compare(O, A, B), [c, a, b], [a, b, c]).'], W3),
    fixture(F3, [ ':- use_module(library(thread)).', W3,
                  'main :- findall(T, ( member(_, [1,2,3]), thread_create(w, T, []) ), Ts), findall(S, ( member(T, Ts), thread_join(T, S) ), Ss), print(Ss), nl.' ]),
    eight(F3, R3), check('and a first call of open/3 and of predsort/3 loads its library, in each', R3, []).

%% what eight runs of FILE said that is not three threads ended well
eight(File, Wrong) :-
    cocolog(C), sh_join([C, ' -s ', File, ' 2>&1 | tail -1'], Cmd),
    findall(O, ( between(1, 8, _), shell(Cmd, O, _), O \== '[true,true,true]' ), Wrong).
