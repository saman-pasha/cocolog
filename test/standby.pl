%% A store's standby, a sync that carries what changed, an outbox, and what
%% a dead worker leaves behind (3.82.0).
%%
%%   A STANDBY HOLDS EVERY COMMIT ITS PRIMARY REPORTS. `cocolog --embed S
%%   standby PORT' holds store S for a primary, and `cocolog --embed P
%%   replicate HOST:PORT' makes P ship each commit there FIRST: P commits
%%   nothing its standby does not hold, so a primary killed mid-work has
%%   lost no commit it reported. A standby takes no commit but its
%%   primary's; `promote' makes it a store of its own, and the old primary,
%%   its standby gone, commits nothing -- fenced -- until it stands by for
%%   the new one. A standby pinned to a store takes no other's.
%%
%%   WHO MAY SPEAK, WHICH COMMITS, AND SEVERAL OF THEM (4.7.0). With `--secret
%%   FILE' at both ends the wire is TLS 1.3 keyed by the file: a stranger, a
%%   false standby and another secret each get nothing, and nothing is said in
%%   the clear. A stranger on a clear wire is told no name, is heard on
%%   nothing before a greeting that is accepted, and holds the standby five
%%   seconds. A commit names the one before it, so two copies of one
%%   primary's directory are never mixed. `replicate A,B' has every standby
%%   hold a commit first.
%%
%%   A DELTA CARRIES WHAT CHANGED. `cocolog delta OLD NEW OUT' writes the
%%   units two dumps differ on, whole; `restore OUT' takes it only over the
%%   state OLD was -- exit 3, nothing written, over any other -- and leaves
%%   NEW's, byte for byte.
%%
%%   AN OUTBOX. outbox_put/2,3 asks for an effect in the transaction a turn
%%   commits, once a key; library(outbox) delivers it at least once: a
%%   dispatcher killed between an effect and its mark is followed by one
%%   that delivers it again, under the same key.
%%
%%   WHAT A DEAD WORKER LEAVES. A pool takes a dead worker's machine at
%%   once, not a minute later, and `cocolog reap' clears its hungry row and
%%   its owner's note.
%%
%% Every child has a ceiling. The standbys listen on 22180 and 22181
%% (COCOLOG_STANDBY_PORT moves both); a port something else holds skips the
%% standby's sections, indented.
%%
%%     cocolog -s test/standby.pl        from the checkout root
:- use_module('test/prelude.pl').

main :-
    scratch(D),
    ( getenv('COCOLOG_STANDBY_PORT', PA) -> atom_number(PA, Port) ; Port = 22180 ),
    Port2 is Port + 1,
    program(D),
    standbys(D, Port, Port2),
    delta(D),
    outbox(D),
    dead_workers(D),
    shl(['rm -rf ', D]),
    checks_done.

%% squares/1 does a little work under each of its 24 answers, so a turn of
%% some hundreds of inferences stops inside it; n/1 is a counter each commit
%% of count/1 moves on and says, a line a commit
program(D) :-
    sh_join([D, '/st.pl'], File),
    fixture(File,
            [ 'spin(0) :- !.',
              'spin(K) :- K1 is K - 1, spin(K1).',
              'squares(X-Y) :- between(1, 24, X), spin(200), Y is X * X.',
              ':- dynamic(n/1).',
              'n(0).',
              'bump(N) :- retract(n(N0)), N is N0 + 1, assertz(n(N)).',
              'count(Max) :- bump(N), zigurat_commit, format("~w~n", [N]), flush_output, ( N >= Max -> true ; count(Max) ).',
              'gone(1).',
              'gone(2).',
              'mail(X) :- between(1, 3, X), outbox_put(mail, sent(X, \'Dear Bob\')).'
            ]),
    sh_join([D, '/deliver.pl'], Deliver),
    %% a dispatcher: HOW its handler goes -- `plain', `failing' (it fails
    %% for the second letter) or `slow' (it sleeps after the effect) -- and
    %% the FILE its effects go to, a line each
    fixture(Deliver,
            [ ':- use_module(library(outbox)).',
              'main :- current_prolog_flag(argv, [_, How, File]), outbox_deliver(d, effect(How, File), R), format("~w~n", [R]).',
              'effect(How, _, _, _, sent(2, _)) :- How == failing, !, fail.',
              'effect(How, File, Key, Topic, Body) :- open(File, append, S), format(S, "~w ~w ~q~n", [Key, Topic, Body]), close(S), ( How == slow -> sleep(60) ; true ).'
            ]).

%% ---- the helpers -------------------------------------------------------------

store(D, Name, Base) :- sh_join(['--embed ', D, '/', Name], Base).

%% `cocolog BASE ARGS', its output and stderr the text, a minute's ceiling
run(Base, Args, Out, Exit) :-
    ( is_list(Args) -> sh_join(Args, A) ; A = Args ),
    sh_join([Base, ' ', A, ' 2>&1'], Cmd),
    cocolog_run(Cmd, Out, Exit, 60000).

%% the same under the environment ENV (`VAR=VALUE')
run_env(Base, Env, Args, Out, Exit) :-
    cocolog(C),
    sh_join([Env, ' ', C, ' ', Base, ' ', Args, ' 2>&1'], Cmd),
    shell(Cmd, Out, Exit, 60000).

refused(Exit, R) :- ( Exit =:= 0 -> R = committed ; R = refused ).

%% a store's dump into FILE, its summary line the text
dump_to(Base, File, Out) :-
    sh_join([Base, ' dump \'', File, '\' 2>&1'], Cmd),
    cocolog_run(Cmd, Out, _, 60000).

same_bytes(F1, F2, Same) :-
    sh_join(['cmp -s \'', F1, '\' \'', F2, '\''], Cmd),
    shell(Cmd, _, Exit),
    ( Exit == 0 -> Same = same ; Same = different ).

%% whether two stores dump the same bytes
same_store(D, A, B, Same) :-
    sh_join([D, '/same-a.dump'], FA),
    sh_join([D, '/same-b.dump'], FB),
    dump_to(A, FA, _),
    dump_to(B, FB, _),
    same_bytes(FA, FB, Same).

%% `cocolog --embed DIR replica', its `key value' lines as Key-Value
info(Base, Pairs) :-
    run(Base, replica, Out, _),
    atom_codes(Out, Cs),
    codes_lines(Cs, Ls),
    findall(K-V, ( member(L, Ls), atom_codes(A, L), atomic_list_concat([K, V], ' ', A) ), Pairs).

%% the counter n/1 a store holds
counter(Base, N) :-
    run(Base, 'query "n(N), write(n(N)), nl"', Out, _),
    (   re_first_atom('n\\([0-9]+\\)', Out, A) -> term_to_atom(n(N), A) ; N = none ).

file_has(File, Needle) :-
    exists_file(File),
    read_file_to_codes(File, Cs),
    atom_codes(A, Cs),
    sub_atom(A, _, _, _, Needle), !.

%% the whole lines FILE holds, its last if no newline ends it left out
whole_lines(File, Ls) :-
    read_file_to_codes(File, Cs),
    reverse(Cs, Rs),
    (   append(_, [10|RBody], Rs) -> true ; RBody = [] ), !,
    reverse(RBody, Body),
    codes_lines(Body, Ls).

lines_at_least(File, K) :-
    exists_file(File),
    whole_lines(File, Ls),
    length(Ls, N),
    N >= K.

%% the number on FILE's last whole line that is one
last_number(File, N) :-
    whole_lines(File, Ls),
    findall(K, ( member(L, Ls), catch(number_codes(K, L), _, fail) ), Ks),
    (   last(Ks, N) -> true ; N = none ).

%% `cocolog --embed D/NAME standby 127.0.0.1:PORT FOLLOW' spawned, what it
%% says in D/NAME.out: STATUS is `up' once it says `standby on', else what
%% it said before it ended, or in ten seconds. The last standby's file goes
%% first: the shell truncates it only once it runs, and a look before then
%% read the last standby's `standby on'
standby_up(D, Name, Port, Follow, Pid, Status) :-
    standby_up(D, Name, Port, Follow, '', Pid, Status).

%% the same under the environment ENV (`VAR=VALUE', or ''), set by env(1):
%% spawn/2 puts `exec' in front, and the pid is the standby's still
standby_up(D, Name, Port, Follow, Env, Pid, Status) :-
    standby_up(D, Name, Port, Follow, Env, '', Pid, Status).

%% and with the options OPTS (` --secret FILE', or '')
standby_up(D, Name, Port, Follow, Env, Opts, Pid, Status) :-
    cocolog(C),
    sh_join([D, '/', Name, '.out'], Out),
    ( exists_file(Out) -> delete_file(Out) ; true ),
    ( Env == '' -> Pre = '' ; sh_join(['env ', Env, ' '], Pre) ),
    sh_join([Pre, C, ' --embed ', D, '/', Name, Opts, ' standby 127.0.0.1:', Port, ' ', Follow,
             ' > ', Out, ' 2>&1'], Cmd),
    spawn(Cmd, Pid),
    ( proc_until(( file_has(Out, 'standby on') ; \+ proc_running(Pid) ), 10000, 50) -> true ; true ),
    (   file_has(Out, 'standby on')
    ->  Status = up
    ;   ( proc_running(Pid) -> proc_stop(Pid) ; true ),
        (   exists_file(Out) -> read_file_to_codes(Out, SCs), atom_codes(Status, SCs)
        ;   Status = 'it said nothing'
        )
    ).

listening(Port) :-
    sh_join(['lsof -iTCP:', Port, ' -sTCP:LISTEN >/dev/null 2>&1'], Cmd),
    sh_exit(Cmd, 0).

%% the 24 answers of G/1, in Prolog's order
want(G, Want) :-
    findall(A, ( between(1, 24, X), Y is X * X, format(atom(A), "~w(~w-~w)", [G, X, Y]) ), Want).

%% `cocolog answers NAME': its numbered lines' texts, in order, and its last
%% line
answers_of(Base, G, Texts, Last) :-
    sh_join([Base, ' answers \'', G, '\' 2>&1'], Cmd),
    cocolog_run(Cmd, Out, _, 60000),
    atom_codes(Out, Cs),
    codes_lines(Cs, Ls),
    findall(T, ( member(L, Ls), atom_codes(A, L),
                 re_match('^  [0-9]+\\. ', A),
                 re_replace_atom('^  [0-9]+\\. ', '', A, T) ), Texts),
    (   last(Ls, LastCs) -> atom_codes(Last, LastCs) ; Last = '' ).

%% ---- the standby ---------------------------------------------------------------

standbys(D, Port, Port2) :-
    (   ( listening(Port) ; listening(Port2) )
    ->  section('a standby holds every commit its primary reports'),
        format("  SKIP: something listens on ~w or ~w already~n", [Port, Port2])
    ;   standby_up(D, s, Port, '', Pid, Status),
        (   Status == up
        ->  mirror(D, Port, Pid),
            apart(D, Port),
            first_cut(D, Port2),
            thousands(D, Port),
            silent(D, Port),
            inside(D, Port),
            as_committed(D, Port),
            writers(D, Port),
            unread_replica(D, Port),
            other_counts(D, Port),
            killed_primary(D, Port),
            promotion(D, Port, Port2),
            pinned(D, Port2),
            whole_again(D, Port),
            copied_primary(D, Port),
            strangers(D, Port),
            never_answers(D, Port),
            several(D, Port, Port2),
            secret(D, Port, Port2)
        ;   section('a standby holds every commit its primary reports'),
            format("  SKIP: no standby would listen on ~w: ~w~n", [Port, Status])
        )
    ).

mirror(D, Port, Pid) :-
    section('a standby holds every commit, and dumps the bytes its primary dumps'),
    store(D, p, P),
    store(D, s, S),
    sh_join([D, '/st.pl'], Prog),
    run(P, ['consult ', Prog], _, X1),
    check('the primary holds a program before it replicates', X1, 0),
    run(P, ['replicate 127.0.0.1:', Port], O2, X2),
    check('replicate', X2, 0),
    has('  says so', 'commits nothing its standby at 127.0.0.1:', O2),
    run(P, 'start sq "squares(P)"', _, X3),
    check('a query started on the primary', X3, 0),
    run(P, '--steps 1300 --answers 0 step sq', O4, _),
    has('  a turn of it taken', 'suspended at', O4),
    run(P, 'query "bump(_)"', _, X5),
    check('  a fact rewritten', X5, 0),
    run(P, 'query "outbox_put(mail, hello(bob))"', _, X6),
    check('  an effect asked for', X6, 0),
    %% a pool of three threads finishes the query, each turn a commit
    run(P, '--split --steps 300 --answers 0 swarm w1 - w2 - w3 -', _, X7),
    check('  and a pool of three finishes it there', X7, 0),
    proc_stop(Pid),
    same_store(D, P, S, Same8),
    check('the standby, stopped, dumps the same bytes', Same8, same),
    want(squares, Want),
    answers_of(S, sq, Texts9, Last9),
    check('  the query\'s answers there, every one once, in Prolog\'s order', Texts9, Want),
    check('  and done', Last9, 'sq: 24 answer(s), finished'),
    info(P, PI),
    info(S, SI),
    memberchk(store-PS, PI),
    memberchk(follows-SF, SI),
    check('the standby follows the primary', SF, PS),
    memberchk(position-PP, PI),
    memberchk(position-SP, SI),
    check('  at the position it stands at', SP, PP),
    %% with its standby stopped, the primary commits nothing
    sh_join([D, '/p-before.dump'], PB),
    dump_to(P, PB, _),
    run_env(P, 'COCOLOG_STANDBY_WAIT=5', 'query "bump(_)"', O10, X10),
    refused(X10, R10),
    check('with its standby stopped, the primary commits nothing', R10, refused),
    has('  saying why', 'the standby did not take the commit, so it was rolled back', O10),
    sh_join([D, '/p-after.dump'], PA),
    dump_to(P, PA, _),
    same_bytes(PB, PA, Same11),
    check('  its store as it was', Same11, same),
    %% and the standby's store takes no commit but its primary's
    sh_join([D, '/s-before.dump'], SB),
    dump_to(S, SB, _),
    run(S, 'query "bump(_)"', O12, X12),
    refused(X12, R12),
    check('a standby\'s store takes no commit of its own', R12, refused),
    has('  saying what would make it one', 'takes no commit but its primary\'s', O12),
    sh_join([D, '/s-after.dump'], SA),
    dump_to(S, SA, _),
    same_bytes(SB, SA, Same13),
    check('  its store as it was', Same13, same),
    %% the standby restarted: the primary's next commit is carried again
    standby_up(D, s, Port, '', Pid14, St14),
    check('the standby restarted', St14, up),
    run(P, 'query "bump(_)"', _, X15),
    check('  the primary commits again', X15, 0),
    proc_stop(Pid14),
    same_store(D, P, S, Same16),
    check('  and the two dump the same bytes', Same16, same).

%% REPLICATE OFF, COMMITS, AND REPLICATE AGAIN (4.1.0). The commits made in
%% between are shipped to nobody and counted by nobody, so the counts of the
%% two stores met again as equal: through 4.0.6 the verb said that the store
%% commits nothing its standby does not hold first, and those five were on the
%% primary alone for ever
apart(D, Port) :-
    section('replicate off, five commits, and replicate again: the standby has them'),
    store(D, p, P),
    store(D, s, S),
    standby_up(D, s, Port, '', Pid1, St1),
    check('the standby is up', St1, up),
    run(P, 'replicate off', _, X2),
    check('replicate off', X2, 0),
    %% a predicate each: a second commit of one would write its rows again, and
    %% the standby, not finding those it names, would ask for the whole store
    findall(X, ( between(1, 5, I), sh_join(['query "assertz(apart', I, '(yes))"'], Q), run(P, Q, _, X) ), Xs),
    check('  five commits, to nobody', Xs, [0, 0, 0, 0, 0]),
    run(P, ['replicate 127.0.0.1:', Port], _, X3),
    check('replicate again', X3, 0),
    run(P, 'query "assertz(apart6(yes))"', _, X4),
    check('  and one more', X4, 0),
    proc_stop(Pid1),
    same_store(D, P, S, Same5),
    check('  the two dump the same bytes', Same5, same).

%% THE FIRST REPLICATE REFUSED PART WAY (4.1.0): the standby has taken the store
%% and follows it by its new name, and the primary's disk refuses to count that.
%% Through 4.0.6 the name was put back to none, and the standby refused the store
%% it had come from for ever: `this standby follows store ...'
first_cut(D, Port) :-
    section('a first replicate cut after the standby took the store: the next one goes through'),
    (   shim(D, cut, Shim)
    ->  store(D, r, Q),
        run(Q, 'query "assertz(q(1))"', _, X1),
        check('a store of its own', X1, 0),
        standby_up(D, rs, Port, '', Pid, St),
        check('and a standby', St, up),
        sh_join([D, '/r-full'], Full),
        shl(['touch ', Full]),
        sh_join(['LD_PRELOAD=', Shim, ' CUT_FULL=', Full], Env),
        sh_join(['replicate 127.0.0.1:', Port], Verb),
        run_env(Q, Env, Verb, O2, X2),
        shl(['rm -f ', Full]),
        refused(X2, R2),
        check('its disk refuses to count what the standby took', R2, refused),
        has('  and it says so', 'nothing was changed', O2),
        run(Q, Verb, O3, X3),
        ( X3 =:= 0 -> R3 = goes ; R3 = O3 ),
        check('asked again', R3, goes),
        run(Q, 'query "assertz(q(2))"', _, X4),
        check('  and a commit after it', X4, 0),
        proc_stop(Pid),
        store(D, rs, QS),
        same_store(D, Q, QS, Same),
        check('  the two dump the same bytes', Same, same)
    ;   true
    ).

%% A SHARED COMMIT COSTS WHAT IT COST (4.1.0). The count of them is one row, and
%% each leaves its last version behind for the next to walk past: the first
%% build's three thousandth commit took three times the first's time, here and on
%% the standby, which nobody can vacuum while it serves
thousands(D, Port) :-
    section('three thousand shared commits: the last cost what the first did'),
    store(D, p, P),
    standby_up(D, s, Port, '', Pid, St),
    check('the standby is up', St, up),
    sh_join([D, '/many.pl'], File),
    fixture(File,
            [ 'many :- forall(between(1, 6, K), ( statistics(cputime, T0), ( between(1, 500, I), atomic_list_concat([m, K, x, I], N), F =.. [N, I], assertz(F), zigurat_commit, fail ; true ), statistics(cputime, T1), T is T1 - T0, write(T), nl )).' ]),
    run(P, ['run ', File, ' many'], Out, X),
    check('they are committed', X, 0),
    atomic_list_concat(Ls, '\n', Out),
    findall(T, ( member(L, Ls), catch(atom_number(L, T), _, fail) ), Ts),
    (   Ts = [First|_], last(Ts, Last), First > 0
    ->  R is Last / First, ( R < 1.8 -> Got = alike ; Got = R )
    ;   Got = Out
    ),
    check('the last five hundred took the time of the first', Got, alike),
    proc_stop(Pid).

%% A CONNECTION THAT SAYS NOTHING -- what a primary whose host died leaves
%% open -- holds the standby half its wait at most (COCOLOG_STANDBY_WAIT=4
%% here: two seconds), and the next primary's greeting, queued behind it,
%% is answered before that primary's wait (twenty seconds) gives up. The
%% holder is a shell whose descriptor 3 is the connection, made `sleep' so
%% that stopping it closes it.
silent(D, Port) :-
    section('a connection that says nothing holds the standby half its wait at most'),
    store(D, p, P),
    store(D, s, S),
    standby_up(D, s, Port, '', 'COCOLOG_STANDBY_WAIT=4', Pid1, St1),
    check('a standby that waits four seconds', St1, up),
    sh_join(['bash -c "exec 3<>/dev/tcp/127.0.0.1/', Port, '; exec sleep 60"'], Hold),
    spawn(Hold, HPid),
    sh_join(['lsof -iTCP:', Port, ' -sTCP:ESTABLISHED >/dev/null 2>&1'], Est),
    ( proc_until(sh_exit(Est, 0), 5000, 20) -> H2 = open ; H2 = none ),
    check('a connection open first, saying nothing', H2, open),
    get_time(T0),
    run_env(P, 'COCOLOG_STANDBY_WAIT=20', 'query "bump(_)"', O3, X3),
    get_time(T1),
    Secs is T1 - T0,
    ( X3 =:= 0 -> R3 = carried ; R3 = O3 ),
    check('the primary\'s commit is carried all the same', R3, carried),
    ( Secs < 15 -> R4 = in_time ; R4 = Secs ),
    check('  the silent one dropped before the primary gave up', R4, in_time),
    proc_stop(HPid),
    proc_stop(Pid1),
    same_store(D, P, S, Same5),
    check('  and the two dump the same bytes', Same5, same).

%% COUNT/1 commits as fast as it can, saying each commit once it is made;
%% killed -9 part way, the last it said is in the standby -- or the one
%% after it, made and not yet said -- and nothing the primary holds is
%% missing there: the standby is never behind
%% A RUN INSIDE A TURN (4.2.0). run_isolated/2's connection has a transaction
%% of its own; through 4.1.1 it shared its caller's, and as it opened forgot
%% what of that was still to be shipped: the caller's letter was on the primary
%% alone, the two stores in step by their counts
inside(D, Port) :-
    section('what a turn wrote before a run_isolated/2 is shipped with it'),
    (   \+ exists_file('library/thread.so')
    ->  format("     (skipped: no library/thread.so; sh modules/thread/build.sh)~n", [])
    ;   store(D, in_p, P), store(D, in_s, S),
        standby_up(D, in_s, Port, '', Pid, St),
        check('the standby is up', St, up),
        run(P, ['replicate 127.0.0.1:', Port], _, X1), check('replicate', X1, 0),
        run(P, 'query "use_module(library(thread)), outbox_put(mail, one), run_isolated(true, _)"', _, X2),
        run(P, 'query "use_module(library(thread)), outbox_put(mail, two), run_isolated(assertz(in(2)), _), assertz(out(2))"', _, X3),
        run(P, 'query "use_module(library(thread)), outbox_put(mail, three), run_isolated(fail, _)"', _, X4),
        check('  three turns, each with one inside', [X2, X3, X4], [0, 0, 0]),
        proc_stop(Pid),
        outbox_lines(S, Rows), length(Rows, N5), check('  the standby has the three letters', N5, 3),
        same_store(D, P, S, Same6), check('  the two dump the same bytes', Same6, same)
    ).

%% THE WHOLE STORE IS SHIPPED AS IT IS COMMITTED (4.2.0), whatever the level of
%% the transaction whose commit carries it. The turn reads as of its beginning;
%% a thread's commit after that is in both stores; the standby is another by the
%% turn's own commit, an empty one, and is sent the whole store. Through 4.1.1
%% it was what the turn could see. And a turn at REPEATABLE READ, whose reads
%% wait for a row that another thread has in hand: that one could not commit
%% meanwhile, and what the wait threw in the end nobody took
as_committed(D, Port) :-
    section('a standby is sent the store as it is committed'),
    (   \+ exists_file('library/thread.so')
    ->  format("     (skipped: no library/thread.so; sh modules/thread/build.sh)~n", [])
    ;   as_committed_at(D, Port, snapshot, 'assertz(c(1))', ''),
        as_committed_at(D, Port, repeatable_read,
                        '(zigurat_kb(B), zigurat_call(\'cocolog::outbox_list\', [B], [[I|_]|_]), zigurat_call(\'cocolog::outbox_mark\', [I, -, held], [1]), sleep(4))',
                        'sleep(1), ')
    ).

as_committed_at(D, Port, Level, Work, Wait) :-
    atom_concat(sn_p_, Level, PN), atom_concat(sn_s_, Level, S1N), atom_concat(sn_t_, Level, S2N),
    store(D, PN, P), store(D, S2N, S2),
    standby_up(D, S1N, Port, '', Pid1, St1),
    check('the standby is up', St1, up),
    run(P, ['replicate 127.0.0.1:', Port], _, X1), check('replicate', X1, 0),
    run(P, 'query "assertz(a(0)), outbox_put(mail, one)"', _, X2), check('  and a commit', X2, 0),
    cocolog(C),
    sh_join([D, '/sn.pl'], File), sh_join([D, '/', S2N, '.log'], Log),
    sh_join(['other :- shell(\'kill ', Pid1, '; while lsof -iTCP:', Port, ' -sTCP:LISTEN >/dev/null 2>&1; do sleep 0.1; done; ',
             C, ' --embed ', D, '/', S2N, ' standby 127.0.0.1:', Port, ' > ', Log, ' 2>&1 & for i in $(seq 1 100); do grep -q "standby on" ', Log, ' 2>/dev/null && break; sleep 0.1; done\').'], Other),
    ( Wait == '' -> Join = 'thread_join(T, W), ' , After = '' ; Join = '', After = 'thread_join(T, W), ' ),
    sh_join(['main :- zigurat_isolation(', Level, '), findall(X, a(X), _), outbox_put(mail, ', Level, '), thread_create(', Work, ', T), ',
             Wait, Join, 'other, assertz(b(1)), get_time(T0), catch(( zigurat_commit, R = stands ), _, R = refused), get_time(T1), ( T1 - T0 < 3 -> L = at_once ; L = waited ), ',
             After, 'format("~w ~w ~w~n", [R, L, W]).'], Main),
    fixture(File, [':- use_module(library(thread)).', Other, Main]),
    run(P, ['run ', File, ' main'], O3, _),
    ( sub_atom(O3, _, _, _, 'stands at_once true') -> R3 = stands ; R3 = O3 ),
    sh_join(['a turn at ', Level, ' commits through one that has nothing yet'], Label),
    check(Label, R3, stands),
    sh_join(['kill $(lsof -tiTCP:', Port, ' -sTCP:LISTEN) 2>/dev/null; while lsof -iTCP:', Port, ' -sTCP:LISTEN >/dev/null 2>&1; do sleep 0.1; done'], Stop),
    shl([Stop]),
    same_store(D, P, S2, Same4), check('  the two dump the same bytes', Same4, same).

%% SEVERAL THREADS WRITE A STORE THAT REPLICATES (4.2.1, ZiguratIP 1.2.3). A
%% commit ships where each sequence stands and a write draws from one, and
%% through 1.2.2 the two took the sequence and the streams' guard the one before
%% the other: two threads that each wrote a letter and committed it waited for
%% one another for ever after some tens of letters. Threads of a program, whose
%% writes hold the guard as they draw, and a swarm's workers, whose turns save
%% their machines' states and draw first
writers(D, Port) :-
    section('several threads write a store that replicates'),
    (   \+ exists_file('library/thread.so')
    ->  format("     (skipped: no library/thread.so; sh modules/thread/build.sh)~n", [])
    ;   store(D, wr_p, P), store(D, wr_s, S),
        standby_up(D, wr_s, Port, '', Pid, St), check('the standby is up', St, up),
        run(P, ['replicate 127.0.0.1:', Port], _, X1), check('replicate', X1, 0),
        sh_join([D, '/wr.pl'], File),
        fixture(File,
                [ ':- use_module(library(thread)).',
                  'work(_, 0) :- !.',
                  'work(T, N) :- atom_concat(T, N, K), outbox_put(K, mail, hello), zigurat_commit, M is N - 1, work(T, M).',
                  'main :- findall(I, ( member(T, [a, b]), thread_create(work(T, 500), I) ), Is), forall(member(I, Is), thread_join(I, true)).' ]),
        sh_join([D, '/wr2.pl'], File2),
        fixture(File2,
                [ 'send(T, N) :- between(1, N, I), atomic_list_concat([T, \'-\', I], K), outbox_put(K, mail, hello), fail.',
                  'send(_, _).' ]),
        cocolog(C),
        sh_join(['timeout 30 ', C, ' ', P, ' -s ', File, ' > /dev/null 2>&1'], Cmd2), sh_exit(Cmd2, X2),
        check('two threads, a commit a letter', X2, 0),
        run(P, ['consult ', File2], _, _),
        forall(member(M, [m1, m2, m3, m4]), run(P, ['start ', M, ' "send(', M, ', 60)"'], _, _)),
        sh_join(['timeout 30 ', C, ' ', P, ' --steps 40 --answers 0 swarm w1 m1 w2 m2 w3 m3 w4 m4 > /dev/null 2>&1'], Cmd3), sh_exit(Cmd3, X3),
        check('four workers, each its machine, some turns a letter', X3, 0),
        proc_stop(Pid),
        outbox_lines(P, Rows), length(Rows, N), check('  the letters are there', N, 1240),
        same_store(D, P, S, Same), check('  the two dump the same bytes', Same, same)
    ).

%% WHETHER A STORE REPLICATES IS IN A FILE BESIDE IT, and one that is there and
%% cannot be read is no missing one (4.2.0). Through 4.1.1 a primary whose file
%% could not be opened -- no file handle left, no memory -- committed in its own
%% store alone, and said nothing
unread_replica(D, Port) :-
    section('a primary whose `replica'' cannot be read is not opened'),
    store(D, ur_p, P), store(D, ur_s, S),
    standby_up(D, ur_s, Port, '', Pid, St), check('the standby is up', St, up),
    run(P, ['replicate 127.0.0.1:', Port], _, X1), check('replicate', X1, 0),
    sh_join([D, '/ur_p/replica'], F),
    forall(member(Kind-Make, ['a loop of links'-'ln -s replica', 'a directory'-'mkdir']),
           ( sh_join(['mv ', F, ' ', F, '.kept; cd ', D, '/ur_p && ', Make, ' replica'], Do), shl([Do]),
             run(P, 'query "assertz(lost(1))" 2>&1', Out, X), check(Kind, X, 1),
             ( sub_atom(Out, _, _, _, 'whether it replicates is not known') -> Said = said ; Said = Out ), check('  and is told so', Said, said),
             sh_join(['rm -r ', F, '; mv ', F, '.kept ', F], Undo), shl([Undo]) )),
    run(P, 'query "assertz(a(1))"', _, X2), check('  the file put back, it commits', X2, 0),
    proc_stop(Pid),
    same_store(D, P, S, Same), check('  and the two dump the same bytes', Same, same).

%% A COUNT THAT ANOTHER RELEASE KEPT (4.2.0). Through 4.0.6 it was a line of
%% DIR/replica, written after the commit, so a standby killed between them holds
%% one it does not count; what was not its primary's stands here for that one.
%% Its count is taken for none, and the first commit brings the whole store
other_counts(D, Port) :-
    section('a standby that an older release counted for'),
    store(D, oc_p, P), store(D, oc_s, S),
    standby_up(D, oc_s, Port, '', Pid1, St1),
    check('the standby is up', St1, up),
    run(P, ['replicate 127.0.0.1:', Port], _, X1), check('replicate', X1, 0),
    run(P, 'query "assertz(a(1))"', _, X2), check('  and a commit', X2, 0),
    proc_stop(Pid1),
    info(P, IP), memberchk(position-Pos, IP), memberchk(store-Name, IP),
    sh_join(['grep "^position" ', D, '/oc_p/replica ', D, '/oc_s/replica | sed "s/.* //" | paste -sd " "'], Left),
    shl_atom([Left], Counts), check('  the files leave an older release two counts that differ', Counts, '-1 -2'),
    %% a commit of the standby's own, and the file as 4.0.6 wrote it
    sh_join(['rm ', D, '/oc_s/replica'], Rm), shl([Rm]),
    run(S, 'query "assertz(theirs(1))"', _, X3), check('  one more than it counted', X3, 0),
    sh_join(['printf "cocolog replica 1\\nstore -\\nrole standby\\nstandby -\\nfollows ', Name, '\\nposition ', Pos, '\\n" > ', D, '/oc_s/replica'], Old),
    shl([Old]),
    %% and none that a primary has whose file 4.1.1 read (-1, above)
    info(S, IS), memberchk(position-PosS, IS), check('its count, opened by this release, is nobody''s', PosS, '-3'),
    standby_up(D, oc_s, Port, '', Pid2, St2), check('the standby is up', St2, up),
    run(P, 'query "assertz(a(2))"', _, X4), check('  the primary commits', X4, 0),
    proc_stop(Pid2),
    same_store(D, P, S, Same5), check('  and the two dump the same bytes', Same5, same).

killed_primary(D, Port) :-
    section('a primary killed mid-work: its standby holds every commit it reported'),
    store(D, p, P),
    store(D, s, S),
    standby_up(D, s, Port, '', Pid1, St1),
    check('the standby is up', St1, up),
    cocolog(C),
    sh_join([D, '/count.out'], Out),
    sh_join([C, ' ', P, ' query "count(1000000000)" > ', Out, ' 2>&1'], Cmd),
    spawn(Cmd, CPid),
    ( proc_until(lines_at_least(Out, 40), 60000, 10) -> Went = yes ; Went = no ),
    check('the primary commits, a line a commit', Went, yes),
    ( proc_kill(CPid, 9) -> true ; true ),
    ( proc_wait(CPid, 5000, _) -> true ; true ),
    last_number(Out, L),
    proc_stop(Pid1),
    counter(S, SN),
    counter(P, PN),
    format("   the last commit said: ~w; the standby holds ~w, the primary ~w~n", [L, SN, PN]),
    (   integer(L), integer(SN), ( SN =:= L ; SN =:= L + 1 ) -> R2 = held ; R2 = L-SN ),
    check('the standby holds the last commit the primary said it made', R2, held),
    (   integer(PN), integer(SN), PN =< SN -> R3 = not_behind ; R3 = PN-SN ),
    check('  and is not behind it', R3, not_behind),
    %% the primary's next commit puts the standby where the primary
    %% stands, whatever the kill left it holding
    standby_up(D, s, Port, '', Pid4, St4),
    check('the standby restarted', St4, up),
    run(P, 'query "bump(_)"', _, X5),
    check('  the primary commits again', X5, 0),
    proc_stop(Pid4),
    same_store(D, P, S, Same6),
    check('  and the two dump the same bytes', Same6, same).

promotion(D, Port, Port2) :-
    section('promote: the standby its own store, the old primary fenced, then its standby'),
    store(D, p, P),
    store(D, s, S),
    standby_up(D, s, Port, '', Pid1, St1),
    check('the standby is up', St1, up),
    run(P, 'query "bump(_)"', _, X2),
    check('  a commit carried', X2, 0),
    proc_stop(Pid1),
    info(P, PI),
    memberchk(store-PS, PI),
    run(S, promote, O3, X3),
    check('promote', X3, 0),
    has('  says so', 'is a store of its own now', O3),
    info(S, SI),
    memberchk(store-SS, SI),
    (   SS \== PS, SS \== '-' -> R4 = renamed ; R4 = SS ),
    check('  under a name of its own', R4, renamed),
    memberchk(role-SR, SI),
    check('  a primary', SR, primary),
    memberchk(follows-SF, SI),
    check('  following none', SF, '-'),
    run(S, 'query "bump(_)"', _, X5),
    check('the promoted store commits', X5, 0),
    run_env(P, 'COCOLOG_STANDBY_WAIT=5', 'query "bump(_)"', O6, X6),
    refused(X6, R6),
    check('the old primary commits nothing: its standby is gone', R6, refused),
    has('  saying why', 'the standby did not take the commit', O6),
    %% the old primary stands by for the new one
    run(P, ['standby 127.0.0.1:', Port2], O7, X7),
    check('a store that ships its commits stands by for none', X7, 1),
    has('  until it ships none', 'replicate off', O7),
    run(P, 'replicate off', O8, X8),
    check('replicate off', X8, 0),
    has('  says so', 'ships its commits to no standby now', O8),
    standby_up(D, p, Port2, '', Pid9, St9),
    check('the old primary stands by for the new', St9, up),
    run(S, ['replicate 127.0.0.1:', Port2], _, X10),
    check('the new primary replicates to it', X10, 0),
    run(S, 'query "bump(_)"', _, X11),
    check('  and commits through it', X11, 0),
    proc_stop(Pid9),
    same_store(D, S, P, Same12),
    check('the two dump the same bytes: the old primary took the new one\'s store whole', Same12, same),
    counter(P, N13),
    counter(S, N14),
    check('  its counter the new one\'s', N13, N14),
    info(P, PI2),
    memberchk(follows-PF2, PI2),
    check('  and it follows the new one', PF2, SS),
    run(P, 'query "bump(_)"', O15, X15),
    refused(X15, R15),
    check('a standby\'s store, no standby running, takes no commit of its own', R15, refused),
    has('  saying what would make it one', 'promote', O15).

%% the promoted store ships to 127.0.0.1:PORT2, where a standby pinned to
%% another store now listens
pinned(D, Port2) :-
    section('a standby pinned to a store takes no other\'s'),
    store(D, s, S),
    store(D, q, Q),
    standby_up(D, q, Port2, '0123456789abcdef', Pid1, St1),
    check('a standby pinned to a store that is not here', St1, up),
    run_env(S, 'COCOLOG_STANDBY_WAIT=5', 'query "bump(_)"', O2, X2),
    refused(X2, R2),
    check('a primary of another store commits nothing through it', R2, refused),
    has('  told why', 'takes the commits of another store', O2),
    %% whose, it was told through 4.6.0 -- and a store that says it is that one
    %% was let in
    ( sub_atom(O2, _, _, _, '0123456789abcdef') -> N2 = named ; N2 = no_name ),
    check('  and not whose', N2, no_name),
    sh_join([D, '/q.out'], QO), ( file_has(QO, 'takes commits of store 0123456789abcdef alone') -> W2 = said ; W2 = silent ),
    check('  which the standby\'s own stderr says', W2, said),
    proc_stop(Pid1),
    sh_join([D, '/q.dump'], QF),
    dump_to(Q, QF, OQ),
    has('  and it holds nothing of it', ': 0 predicate(s), 0 clause(s)', OQ),
    info(S, SI),
    memberchk(store-SS, SI),
    standby_up(D, q, Port2, SS, Pid3, St3),
    check('a standby pinned to the primary\'s own name', St3, up),
    run(S, 'query "bump(_)"', _, X4),
    check('  takes its commits', X4, 0),
    proc_stop(Pid3),
    same_store(D, S, Q, Same5),
    check('  the whole store first', Same5, same).

%% THE WHOLE STORE OVER ONE THAT IS THERE (4.7.0): its rows are taken away newest
%% first. Oldest first, ten thousand took eight seconds and twenty thousand
%% thirty-two, and past some 28 000 the primary's minute was over before the
%% standby's answer, at that commit and at each one after it
whole_again(D, Port) :-
    section('the whole store, sent again over the same: ten thousand clauses'),
    store(D, w_p, P), store(D, w_s, S),
    sh_join([D, '/many.pl'], File),
    shl(['i=0; while [ $i -lt 10000 ]; do echo "w($i, some_words)."; i=$((i+1)); done > ', File]),
    run(P, ['consult ', File], _, X1), check('the primary holds them', X1, 0),
    standby_up(D, w_s, Port, '', Pid, St), check('a standby', St, up),
    run(P, ['replicate 127.0.0.1:', Port], _, X2), check('replicate', X2, 0),
    get_time(T0), run(P, ['replicate 127.0.0.1:', Port], _, X3), get_time(T1),
    check('  and again', X3, 0),
    Secs is T1 - T0, ( Secs < 4 -> R4 = soon ; R4 = Secs ),
    check('  the second in no more time than it takes to send', R4, soon),
    proc_stop(Pid),
    same_store(D, P, S, Same5), check('  and the two dump the same bytes', Same5, same).

%% A PRIMARY'S DIRECTORY COPIED, REPLICA AND ALL (4.7.0): two stores of one name at
%% one count, a commit in each. Through 4.6.0 the next commit of either was
%% taken on top of the other's, both sides saying that they were in step
copied_primary(D, Port) :-
    section('two copies of one primary: never a commit of the one on top of the other\'s'),
    store(D, c_a, A), store(D, c_b, B), store(D, c_s, S),
    run(A, 'query "assertz(first(1))"', _, X1), check('a primary', X1, 0),
    standby_up(D, c_s, Port, '', Pid, St), check('and its standby', St, up),
    run(A, ['replicate 127.0.0.1:', Port], _, X2), check('replicate', X2, 0),
    shl(['cp -r ', D, '/c_a ', D, '/c_b']),
    run(A, 'query "assertz(mine(1))"', _, X3),
    run(B, 'query "assertz(theirs(1))"', _, X4),
    run(A, 'query "assertz(mine(2))"', _, X5),
    check('a commit of the one, of the other, and of the one again', [X3, X4, X5], [0, 0, 0]),
    proc_stop(Pid),
    same_store(D, A, S, Same6), check('  the standby holds what the last one holds', Same6, same),
    run(S, 'query "current_predicate(theirs/1)"', O7, _),
    ( sub_atom(O7, _, _, _, 'theirs') -> R7 = mixed ; R7 = none ),
    check('  and nothing of the other', R7, none).

%% ---- strangers on a clear wire -------------------------------------------------

%% a frame: its byte, its length in eight, the lowest first, and its payload
frame(Type, Payload, Bytes) :- length(Payload, N), le(8, N, L), append([Type|L], Payload, Bytes).
le(0, _, []) :- !.
le(K, N, [B|Bs]) :- B is N /\ 255, N1 is N >> 8, K1 is K - 1, le(K1, N1, Bs).
named(Atom, [N|Cs]) :- atom_codes(Atom, Cs), length(Cs, N).

%% the greeting of a store NAME at POS, by TAG
greeting(Name, Pos, Tag, Bytes) :-
    le(4, 16909060, O), le(4, 2, V), le(8, Pos, P), named(Name, N), le(8, Tag, T),
    append([O, V, P, N, T], Payload), frame(0'H, Payload, Bytes).

%% what a connection answers in WAIT milliseconds, as an atom of its letters (an
%% atom ends at a byte of 0): `nothing' where it hung up, `silent' where it is
%% open and says none
says(C, Wait, A) :-
    hears(C, Wait, Cs),
    (   Cs = [_|_] -> findall(X, ( member(X, Cs), X >= 32, X < 127 ), Ls), atom_codes(A, Ls)
    ;   tcp_why(timeout) -> A = silent ; A = nothing ).

%% all it sends, till it hangs up or says no more
hears(C, Wait, Cs) :- ( tcp_read(C, 60000, Wait, Cs0) -> hears(C, 300, Cs1), append(Cs0, Cs1, Cs) ; Cs = [] ).

strangers(D, Port) :-
    section('a stranger on a clear wire: told no name, heard on nothing before a greeting, five seconds at most'),
    (   catch(use_module(library(tcp)), _, fail)
    ->  store(D, c_a, A), store(D, c_s, S),
        info(A, AI), memberchk(store-Name, AI),
        standby_up(D, c_s, Port, '', Pid, St), check('a standby that follows a store', St, up),
        %% another store's greeting
        greeting(feedfacefeedface, 1, 7, G1),
        tcp_connect('127.0.0.1', Port, C1), tcp_write(C1, G1), says(C1, 3000, A1), tcp_close(C1),
        has('another store is refused', 'this standby follows another store', A1),
        ( sub_atom(A1, _, _, _, Name) -> R2 = named ; R2 = no_name ), check('  and told no name', R2, no_name),
        %% a whole store with no greeting: somebody recorded it
        le(8, 1, P3), named(Name, N3), le(8, 0, W3), le(8, 99, T3), append([P3, N3, W3, T3], Y3), frame(0'B, Y3, B3),
        tcp_connect('127.0.0.1', Port, C3), tcp_write(C3, B3), says(C3, 3000, A3), tcp_close(C3),
        check('a whole store sent without a greeting: hung up on', A3, nothing),
        %% ...or with a greeting that was refused
        tcp_connect('127.0.0.1', Port, C4), tcp_write(C4, G1), says(C4, 3000, _), tcp_write(C4, B3), says(C4, 3000, A4), tcp_close(C4),
        check('  and after one that was refused', A4, nothing),
        %% eight gigabytes, says the length
        le(8, 8589934592, L5), append([0'H], L5, B5),
        tcp_connect('127.0.0.1', Port, C5), tcp_write(C5, B5), says(C5, 3000, A5), tcp_close(C5),
        check('a greeting of eight gigabytes: hung up on', A5, nothing),
        %% a byte now and then: through 4.6.0 for as long as it liked
        tcp_connect('127.0.0.1', Port, C6), get_time(T0), trickle(C6, 24), get_time(T1), tcp_close(C6),
        Held is T1 - T0, ( Held < 8 -> R6 = dropped ; R6 = Held ),
        check('one that greets a byte at a time is dropped in five seconds', R6, dropped),
        run(A, 'query "assertz(mine(3))"', O7, X7), ( X7 =:= 0 -> R7 = carried ; R7 = O7 ),
        check('and the primary\'s next commit is carried', R7, carried),
        proc_stop(Pid),
        same_store(D, A, S, Same8), check('  the two dump the same bytes', Same8, same)
    ;   format("     (skipped: no library/tcp.so; sh modules/tcp/build.sh)~n", [])
    ).

%% `H' again and again, half a second apart, till the other end is gone
trickle(_, 0) :- !.
trickle(C, N) :- ( catch(tcp_write(C, [0'H]), _, fail) -> proc_sleep(500), N1 is N - 1, trickle(C, N1) ; true ).

%% A STANDBY THAT TAKES NO CONNECTION ANY MORE (4.7.0): stopped, with its queue full.
%% The wait was asked of the answer and not of the dial, which waited for as
%% long as the kernel does, two minutes
never_answers(D, Port) :-
    section('the dial is as long as the wait, and no longer'),
    store(D, c_a, A),
    standby_up(D, c_s, Port, '', Pid, St), check('a standby', St, up),
    sh_join(['kill -STOP ', Pid], Stop), sh_exit(Stop, _),
    %% four seconds each, and gone before the next standby listens here: one that is
    %% dialing still would be the first that it serves
    sh_join([D, '/hold.sh'], HF),
    fixture(HF, [ 'for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14; do timeout 4 bash -c "exec 3<>/dev/tcp/127.0.0.1/$1; sleep 4" 2>/dev/null & done', wait ]),
    sh_join(['sh ', HF, ' ', Port], Hold), spawn(Hold, HPid), proc_sleep(700),
    get_time(T0), run_env(A, 'COCOLOG_STANDBY_WAIT=2', 'query "assertz(mine(4))"', _, X2), get_time(T1),
    refused(X2, R2), check('stopped, its queue full: the commit is refused', R2, refused),
    Secs is T1 - T0, ( Secs < 6 -> R3 = soon ; R3 = Secs ), check('  within the wait', R3, soon),
    sh_join(['kill -CONT ', Pid], Cont), sh_exit(Cont, _),
    ( proc_wait(HPid, 10000, _) -> true ; proc_stop(HPid) ), proc_stop(Pid).

%% ---- several standbys (4.7.0) ---------------------------------------------------

several(D, Port, Port2) :-
    section('replicate A,B: every standby holds a commit before it is made'),
    store(D, m_p, P), store(D, m_a, A), store(D, m_b, B),
    run(P, 'query "assertz(m(0))"', _, X0), check('a primary', X0, 0),
    standby_up(D, m_a, Port, '', PA, SA), standby_up(D, m_b, Port2, '', PB, SB),
    check('two standbys', SA-SB, up-up),
    run(P, ['replicate 127.0.0.1:', Port, ',127.0.0.1:', Port2], O1, X1),
    check('replicate to the two', X1, 0), has('  says so', 'do not all hold first', O1),
    run(P, 'query "assertz(m(1))"', _, X2), check('  a commit', X2, 0),
    %% the second one gone: nothing is made, and nothing is left with the first
    sh_join(['kill -9 ', PB], KB), sh_exit(KB, _), ( proc_until(\+ proc_running(PB), 5000, 20) -> true ; true ),
    run_env(P, 'COCOLOG_STANDBY_WAIT=5', 'query "assertz(m(2))"', O3, X3), refused(X3, R3),
    check('one of them gone: the commit is refused', R3, refused),
    sh_join(['cannot reach the standby at 127.0.0.1:', Port2], Which), has('  naming it', Which, O3),
    standby_up(D, m_b, Port2, '', PB2, SB2), check('back again', SB2, up),
    run(P, 'query "assertz(m(3))"', _, X4), check('  the next commit goes', X4, 0),
    proc_stop(PA), proc_stop(PB2),
    same_store(D, P, A, Same5), check('  the first dumps the same bytes', Same5, same),
    same_store(D, P, B, Same6), check('  and the second', Same6, same),
    info(P, PI), info(A, AI), info(B, BI), memberchk(position-PP, PI), memberchk(position-AP, AI), memberchk(position-BP, BI),
    check('  all three at one position', AP-BP, PP-PP),
    %% one of them promoted: the old primary commits nothing
    run(A, promote, _, X7), check('the first promoted', X7, 0),
    standby_up(D, m_b, Port2, '', PB3, SB3), check('  the second there still', SB3, up),
    run_env(P, 'COCOLOG_STANDBY_WAIT=5', 'query "assertz(m(4))"', _, X8), refused(X8, R8),
    check('  the old primary commits nothing', R8, refused),
    %% and with the one that is left, by the operator's word
    run(P, ['replicate 127.0.0.1:', Port2], _, X9), run(P, 'query "assertz(m(5))"', _, X10),
    check('replicate to the one that is left, and it commits', X9-X10, 0-0),
    proc_stop(PB3),
    same_store(D, P, B, Same11), check('  the two dump the same bytes', Same11, same),
    run(P, 'replicate 127.0.0.1:1,,127.0.0.1:2', O12, X12), check('no name between two commas', X12, 1),
    has('  says how they are written', 'several have a comma between two', O12).

%% ---- the secret (4.7.0) ---------------------------------------------------------

secret(D, Port, Port2) :-
    section('--secret FILE: the wire is for those who hold it'),
    sh_join([D, '/k'], K), sh_join([D, '/k2'], K2),
    secret_file(K), secret_file(K2),
    sh_join([' --secret ', K], By), sh_join([' --secret ', K2], By2),
    store(D, k_p, P0), store(D, k_s, S), sh_join([P0, By], P), sh_join([P0, By2], P2),
    run(P0, 'query "assertz(card(\'4111 1111 1111 1111\'))"', _, X0), check('a primary', X0, 0),
    standby_up(D, k_s, Port, '', '', By, Pid, St),
    (   sub_atom(St, _, _, _, 'without TLS')
    ->  format("     (skipped: this cocolog was built without TLS)~n", [])
    ;   check('a standby with a secret', St, up),
        sh_join(['replicate 127.0.0.1:', Port], Verb),
        run_env(P0, 'COCOLOG_STANDBY_WAIT=5', Verb, O1, X1), check('a primary without one is refused', X1, 1),
        has('  the wire says nothing', 'did not answer the greeting', O1),
        run(P2, Verb, O2, X2), check('one with another is refused', X2, 1),
        has('  saying so', 'holds another secret than the one in', O2),
        run(P, Verb, _, X3), check('one with the same goes through', X3, 0),
        run(P0, 'query "assertz(paid(1))"', _, X4), check('  and a commit after it, that names none', X4, 0),
        info(P0, PI), memberchk(standby-PS, PI), sh_join(['tls:127.0.0.1:', Port], Tls),
        check('  the store keeps it so that an older cocolog ships nothing', PS, Tls),
        memberchk(secret-PK, PI), ( sub_atom(PK, _, _, 0, '/k') -> R5 = its_name ; R5 = PK ),
        check('  and the file\'s name, not what is in it', R5, its_name),
        ( ( sh_join(['grep -rqf ', K, ' ', D, '/k_p ', D, '/k_s ', D, '/k_s.out'], Gr), sh_exit(Gr, 0) ) -> R6 = found ; R6 = nowhere ),
        check('  which is in no file of the two', R6, nowhere),
        %% the file as it must be
        sh_join([D, '/k.away'], Away),
        shl(['mv ', K, ' ', Away]), run(P0, 'query "assertz(paid(2))"', O7, X7), shl(['mv ', Away, ' ', K]),
        check('the file gone: nothing is committed', X7, 1), has('  nor said in the clear', 'cannot be read', O7),
        shl(['chmod 644 ', K]), run(P0, 'query "assertz(paid(3))"', O8, _), shl(['chmod 600 ', K]),
        has('  open to others: refused', 'chmod 600 it', O8),
        sh_join([D, '/k5'], K5), shl(['printf hello > ', K5, '; chmod 600 ', K5]),
        run(P0, ['--secret ', K5, ' ', Verb], O9, _), has('  five bytes: refused', '32 at least are wanted', O9),
        run(P0, 'query "assertz(paid(4))"', _, X10), check('  and as it was: committed', X10, 0),
        %% a stranger's greeting in the clear, and the standby goes on
        (   catch(use_module(library(tcp)), _, fail)
        ->  greeting(feedfacefeedface, 0, 0, G11), tcp_connect('127.0.0.1', Port, C11), tcp_write(C11, G11), says(C11, 3000, A11), tcp_close(C11),
            ( sub_atom(A11, _, _, _, follows) -> R11 = answered ; R11 = nothing_said ),
            check('a greeting in the clear is told nothing', R11, nothing_said),
            false_standby(D, P0, Port2, K)
        ;   format("     (skipped: no library/tcp.so)~n", []) ),
        false_certificate(D, Port2, By),
        run(P0, 'query "assertz(paid(5))"', _, X12), check('and the primary commits', X12, 0),
        proc_stop(Pid),
        same_store(D, P0, S, Same13), check('  the two dump the same bytes', Same13, same),
        run(S, promote, O14, X14), check('promoted', X14, 0), has('  it keeps the secret\'s name', '/k', O14),
        run(P0, '--secret none replicate off', _, _)
    ).

secret_file(F) :-
    shl(['umask 077; head -c 32 /dev/urandom | od -An -v -tx1 | tr -d " \\n" > ', F, '; echo >> ', F]).

%% A FALSE STANDBY, this process: it hears a handshake and nothing of the store. A
%% primary with no secret greets it by its name, in the clear
false_standby(D, P, Port, K) :-
    sh_join([D, '/k_q'], Q), sh_join([D, '/k_p'], Kp),
    shl(['cp -r ', Kp, ' ', Q]),
    info(P, PI), memberchk(store-Name, PI),
    heard(D, Port, ['--embed ', Q, ' --secret ', K, ' replicate 127.0.0.1:', Port], H1),
    ( H1 == [] -> R1 = no_word ; H1 = [B1|_], ( B1 =:= 22 -> R1 = handshake ; R1 = B1 ) ),
    check('a false standby hears a handshake', R1, handshake),
    ( ( member(W, [Name, '4111']), atom_codes(W, WC), append(_, T, H1), append(WC, _, T) ) -> R2 = W ; R2 = none ),
    check('  and nothing of the store in it', R2, none),
    heard(D, Port, ['--embed ', Q, ' --secret none replicate 127.0.0.1:', Port], H3),
    atom_codes(Name, NC), ( ( append(_, T3, H3), append(NC, _, T3) ) -> R3 = name ; R3 = none ),
    check('  where one without a secret says its name', R3, name).

%% ONE THAT ANSWERS WITH A CERTIFICATE. TLS lets a server pass the key by, and OpenSSL's
%% client believes any certificate unless it is told not to: the prototype sent
%% such a one the whole store
false_certificate(D, Port, By) :-
    (   \+ sh_exit('command -v openssl >/dev/null 2>&1', 0)
    ->  format("     (skipped: no openssl)~n", [])
    ;   sh_join(['openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 -nodes -keyout ', D, '/fk.pem -out ', D,
                 '/fc.pem -days 2 -subj /CN=localhost >/dev/null 2>&1'], Make), sh_exit(Make, _),
        %% its input a pipe that never ends: at the end of it s_server hangs up, now and
        %% then before the handshake is through
        shl(['mkfifo ', D, '/fs.in']),
        sh_join(['timeout 15 openssl s_server -accept ', Port, ' -cert ', D, '/fc.pem -key ', D, '/fk.pem -tls1_3 0<> ', D, '/fs.in > ', D, '/fs.out 2>&1'], Srv),
        spawn(Srv, Pid), ( proc_until(listening(Port), 5000, 50) -> true ; true ),
        sh_join(['env COCOLOG_STANDBY_WAIT=4'], Env), sh_join(['--embed ', D, '/k_q', By], Q),
        sh_join(['replicate 127.0.0.1:', Port], Verb), run_env(Q, Env, Verb, O1, X1), proc_stop(Pid),
        check('one that shows a certificate is no standby', X1, 1), has('  and is told so', 'holds another secret than the one in', O1),
        sh_join([D, '/fs.out'], FO), ( file_has(FO, '4111') -> R2 = the_store ; R2 = nothing ),
        check('  and hears nothing of the store', R2, nothing)
    ).

%% the bytes that cocolog ARGS sends to PORT, where this process listens, before it is
%% hung up on
heard(D, Port, Args, Cs) :-
    tcp_listen(Port, L),
    cocolog(C), sh_join(Args, A), sh_join(['env COCOLOG_STANDBY_WAIT=4 ', C, ' ', A, ' > ', D, '/heard.out 2>&1'], Cmd), spawn(Cmd, Pid),
    (   tcp_accept(L, 5000, S, _) -> hears(S, 2000, Cs), tcp_close(S) ; Cs = [] ),
    tcp_close(L),
    ( proc_wait(Pid, 15000, _) -> true ; proc_stop(Pid) ).

%% ---- the delta -----------------------------------------------------------------

delta(D) :-
    section('a delta carries what changed, and only over the state it was made against'),
    store(D, x, X),
    store(D, y, Y),
    store(D, z, Z),
    sh_join([D, '/st.pl'], Prog),
    run(X, ['consult ', Prog], _, _),
    run(X, 'start sq "squares(P)"', _, _),
    run(X, '--steps 1300 --answers 0 step sq', _, _),
    run(X, 'query "outbox_put(mail, hello(1)), outbox_put(mail, hello(2))"', _, _),
    sh_join([D, '/x0.dump'], F0),
    dump_to(X, F0, _),
    %% a change of every kind: a fact rewritten, a predicate new, one
    %% forgotten, the machine stepped and its answers grown, an effect asked
    %% for
    run(X, 'query "bump(_), assertz(extra(1))"', _, _),
    run(X, 'forget gone 1', _, _),
    run(X, '--steps 1300 --answers 0 step sq', _, _),
    run(X, 'query "outbox_put(mail, hello(3))"', _, _),
    sh_join([D, '/x1.dump'], F1),
    dump_to(X, F1, _),
    sh_join([D, '/x.delta'], FD),
    sh_join(['delta \'', F0, '\' \'', F1, '\' \'', FD, '\' 2>&1'], DC),
    cocolog_run(DC, O1, X1, 60000),
    check('delta', X1, 0),
    %% changed: n/1, the machine and its answers; added: extra/1 and the
    %% third effect; removed: gone/1; the same: the other five predicates
    %% and the first two effects
    has('  says what it carries',
        %% (what the program's file defined, since 4.0.0, is the eighth)
        ': 3 unit(s) changed, 2 added, 1 removed, 8 the same', O1),
    read_file_to_codes(FD, DCs), atom_codes(DText, DCs),
    has('  a predicate gone is named', 'X 80 1 4\ngone\n', DText),
    has('  an effect asked for is carried', 'O 0 ', DText),
    sh_join([D, '/x.delta.tmp'], Tmp),
    ( exists_file(Tmp) -> TmpLeft = left ; TmpLeft = none ),
    check('  and no file of its own is left', TmpLeft, none),
    %% Y in X's first state takes the delta, and is in X's second
    run(Y, ['restore \'', F0, '\''], _, X2),
    check('a store in the first state', X2, 0),
    run(Y, ['restore \'', FD, '\''], O3, X3),
    check('  takes the delta', X3, 0),
    has('  saying what it wrote', ': 5 unit(s) written, 1 removed', O3),
    sh_join([D, '/y1.dump'], FY1),
    dump_to(Y, FY1, _),
    same_bytes(F1, FY1, Same4),
    check('  and dumps the second state\'s bytes', Same4, same),
    %% the same delta again, over the state it made: refused
    run(Y, ['restore \'', FD, '\''], O5, X5),
    check('the delta over any other state is refused', X5, 3),
    has('  saying so', 'is not the state', O5),
    has('  and that nothing was written', 'nothing was written', O5),
    sh_join([D, '/y2.dump'], FY2),
    dump_to(Y, FY2, _),
    same_bytes(F1, FY2, Same6),
    check('  the store as it was', Same6, same),
    run(Z, ['restore \'', FD, '\''], _, X7),
    check('  over an empty one too', X7, 3),
    %% a delta is no dump to make a delta from
    sh_join(['delta \'', FD, '\' \'', F1, '\' \'', D, '/x2.delta\' 2>&1'], DC2),
    cocolog_run(DC2, O8, X8, 60000),
    check('a delta of a delta is refused', X8, 1),
    has('  saying so', 'a delta is made from two dumps', O8).

%% ---- the outbox ----------------------------------------------------------------

%% `cocolog outbox': its lines as [Id, State, Key, Topic]
outbox_lines(Base, Rows) :-
    run(Base, outbox, Out, _),
    atom_codes(Out, Cs),
    codes_lines(Cs, Ls),
    findall(W, ( member(L, Ls), L \== [], atom_codes(A, L), atomic_list_concat(W, ' ', A) ), Rows).

states(Rows, States) :- findall(S, member([_, S, _, _], Rows), States).

%% the lines of FILE whose key is KEY
key_lines(File, Key, N) :-
    whole_lines(File, Ls),
    atom_codes(Key, KCs),
    append(KCs, [32], Pre),
    findall(x, ( member(L, Ls), append(Pre, _, L) ), Xs),
    length(Xs, N).

outbox(D) :-
    section('an outbox: effects asked for in a turn, delivered at least once'),
    store(D, o, O),
    sh_join([D, '/st.pl'], Prog),
    sh_join([D, '/deliver.pl'], Deliver),
    sh_join([D, '/effects.txt'], Effects),
    run(O, ['consult ', Prog], _, _),
    run(O, 'start m "mail(X)"', _, _),
    run(O, '--steps 5000 --answers 0 step m', _, X1),
    check('a query\'s turn asks for three effects', X1, 0),
    outbox_lines(O, R2),
    states(R2, S2),
    check('  three rows, waiting, in the order they were put', S2, [waiting, waiting, waiting]),
    findall(Id, member([Id, _, _, _], R2), Ids2),
    check('  by id', Ids2, ['1', '2', '3']),
    run(O, 'query "outbox_put(mail, sent(2, \'Dear Bob\'))"', _, _),
    run(O, 'query "outbox_put(mail, never), zigurat_rollback"', _, _),
    run(O, 'query "outbox_put(k1, mail, first), outbox_put(k1, mail, second)"', _, _),
    outbox_lines(O, R3),
    length(R3, N3),
    check('one effect asked for twice is one row, and a rolled-back one none', N3, 4),
    ( memberchk([_, waiting, k1, mail], R3) -> K3 = k1 ; K3 = R3 ),
    check('  a key of the program\'s own, once', K3, k1),
    %% a round whose handler fails for one effect gives it back
    sh_join([Deliver, ' -- failing \'', Effects, '\''], A4),
    run(O, ['-s ', A4], O4, X4),
    check('a dispatcher', X4, 0),
    has('  delivers what it can and gives back what failed', '[delivered(3),failed(1),held(0)]', O4),
    outbox_lines(O, R5),
    states(R5, S5),
    msort(S5, M5),
    check('  three done, one waiting', M5, [done, done, done, waiting]),
    memberchk([_, waiting, WKey, _], R5),
    %% a dispatcher killed between the effect and its mark
    cocolog(C),
    sh_join([C, ' ', O, ' -s ', Deliver, ' -- slow \'', Effects, '\' > ', D, '/slow.out 2>&1'], SlowCmd),
    spawn(SlowCmd, SPid),
    ( proc_until(lines_at_least(Effects, 4), 30000, 20) -> E6 = yes ; E6 = no ),
    check('a dispatcher makes the last effect', E6, yes),
    ( proc_kill(SPid, 9) -> true ; true ),
    ( proc_wait(SPid, 5000, _) -> true ; true ),
    outbox_lines(O, R7),
    ( memberchk([_, held, WKey, _], R7) -> H7 = held ; H7 = R7 ),
    check('  killed before its mark, it holds the row still', H7, held),
    sh_join([Deliver, ' -- plain \'', Effects, '\''], A8),
    run(O, ['-s ', A8], O8, X8),
    check('the next dispatcher', X8, 0),
    has('  takes the dead one\'s row and delivers it', '[delivered(1),failed(0),held(0)]', O8),
    key_lines(Effects, WKey, N9),
    check('  at least once: twice, under one key', N9, 2),
    outbox_lines(O, R10),
    states(R10, S10),
    check('  every row done', S10, [done, done, done, done]),
    run(O, ['-s ', A8], O11, _),
    has('a round with nothing to do', '[delivered(0),failed(0),held(0)]', O11),
    run(O, 'outbox forget', O12, X12),
    check('outbox forget', X12, 0),
    has('  forgets the delivered rows', 'forgot 4 delivered row(s)', O12),
    outbox_lines(O, R13),
    check('  and none is left', R13, []).

%% ---- what a dead worker leaves ---------------------------------------------------

dead_workers(D) :-
    section('a dead worker: its machine taken at once, its rows reaped'),
    store(D, w, W),
    sh_join([D, '/st.pl'], Prog),
    run(W, ['consult ', Prog], _, _),
    run(W, 'start sq "squares(P)"', _, _),
    run(W, '--steps 1300 --answers 0 step sq', _, _),
    %% an incarnation whose process has ended
    run(W, 'query "zigurat_incarnation(I), write(inc(I)), nl"', IO, _),
    (   re_first_atom('inc\\([^\n]*\\)', IO, IA) -> sub_atom(IA, 4, _, 1, Dead) ; Dead = none ),
    ( Dead \== none -> R1 = an_incarnation ; R1 = IO ),
    check('a process says its incarnation', R1, an_incarnation),
    get_time(Now), T is truncate(Now),
    format(atom(Note), "by:ghost@~d inc=~w", [T, Dead]),
    format(atom(Row), "hungry inc=~w", [Dead]),
    format(atom(Q2), "query \"zigurat_call('cocolog::machine_note_set', [sq, '~w'], _), zigurat_kb(K), zigurat_call('cocolog::hungry_set', [K, '~w'], _), zigurat_call('cocolog::hungry_set', [K, old], _)\"", [Note, Row]),
    run(W, Q2, _, X2),
    check('a dead worker\'s note and hungry row, and a hungry row from before 3.82.0', X2, 0),
    run(W, reap, O3, X3),
    check('reap', X3, 0),
    check('  clears the dead worker\'s, never the row whose worker it cannot ask after',
          O3, 'reaped 1 hungry row(s) and 1 note(s) in \'main\''),
    run(W, 'query "zigurat_call(\'cocolog::machine_note\', [sq], [N]), write(note(N)), nl"', O4, _),
    has('  the note says whose it was', 'note(reaped from ghost)', O4),
    run(W, 'reap all', O5, _),
    check('reap all takes that one too', O5, 'reaped 1 hungry row(s) and 0 note(s) in \'main\''),
    run(W, reap, O6, _),
    check('  and a reap after finds nothing', O6, 'reaped 0 hungry row(s) and 0 note(s) in \'main\''),
    %% the note again, fresh: a pool takes the machine at once -- through
    %% 3.81.0 its owner's note was waited out for a minute
    get_time(Now7), T7 is truncate(Now7),
    format(atom(Note7), "by:ghost@~d inc=~w", [T7, Dead]),
    format(atom(Q7), "query \"zigurat_call('cocolog::machine_note_set', [sq, '~w'], _)\"", [Note7]),
    run(W, Q7, _, _),
    get_time(T8),
    sh_join([W, ' --split --steps 300 --answers 0 swarm w1 - w2 - 2>&1'], Pool),
    cocolog_run(Pool, _, X8, 45000),
    get_time(T9),
    Secs is T9 - T8,
    check('a pool over the store', X8, 0),
    ( Secs < 30 -> R9 = at_once ; R9 = Secs ),
    check('  takes the dead worker\'s machine at once', R9, at_once),
    want(squares, Want),
    answers_of(W, sq, Texts, Last),
    check('  and the query finishes: every answer once, in Prolog\'s order', Texts, Want),
    check('  done', Last, 'sq: 24 answer(s), finished').
