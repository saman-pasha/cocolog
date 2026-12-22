%% The store's two hygiene verbs -- forget and the vacuum -- in both
%% arrangements, with the vacuum's gate.
%%
%% WHAT IT IS CHECKING, and why each part is there:
%%
%%   FORGET KEEPS ITS CONTRACT WHATEVER ITS SHAPE. The whole-base forget
%%   has been one DELETE, then predicate-at-a-time chunks, then one DELETE
%%   again (cmd_forget in cocolog.cicili tells that story); the count, the
%%   emptiness -- declarations included -- and idempotence must never
%%   depend on how the deleting is carved, and these checks are what held
%%   through both changes of shape.
%%
%%   THE VERB RECLAIMS AND ONLY RECLAIMS. `forget' deletes every clause; the
%%   vacuum after it must answer the same live count twice -- an unchanged
%%   second answer is the statement that there was nothing left to reclaim
%%   -- and a knowledge base consulted AFTER a vacuum must answer queries
%%   exactly as it would in a store that was never vacuumed. Live rows are
%%   untouched; that is what makes it a vacuum and not an emptying.
%%
%%   THE BUILTIN IS GATED. `vacuum_kb' without `--vacuum' must raise
%%   permission_error(vacuum, knowledge_base, _) -- a refusal, never a quiet
%%   success -- because the pass spends the store's point-in-time reads and
%%   that is the operator's decision, not the program's. With `--vacuum' it
%%   must succeed and answer the live count.
%%
%%   IT HAS EVERY TABLE. A row of the outbox is one more live row: through
%%   4.0.0 the server's vacuum passed the outbox by, and only the embedded
%%   store's took it.
%%
%%   NOBODY ELSE NOTICES IT (4.0.1, ZiguratIP 1.0.5). While a vacuum's
%%   transaction is open, everybody else's reads find every clause and their
%%   writes land; and so they do once it is rolled back, or its client is
%%   gone. Through 4.0.0 the indexes a vacuum rebuilt reached the store at its
%%   commit: beside one, 346 reads of 356 raised `Unknown procedure', and one
%%   that never committed left them empty for good. The engine's own test,
%%   ZiguratIP's MVCCS-cicili/vacuum-check.cpp, has the rest of it.
%%
%% The embedded half always runs, the store being in the one binary; the
%% wire half is skipped without a server, because "no server here" and "the
%% vacuum is wrong" are different findings.
%%
%%     cocolog -s test/vacuum.pl        from the checkout root
%%
%% Every check IS a child: the verbs are the command line's.

:- use_module('test/prelude.pl').

main :-
    scratch(D),
    atom_concat(D, '/facts.pl', Facts),
    fixture(Facts, ['p(1).', 'p(2).', 'p(3).', 'q(a).', 'q(b).', ':- dynamic d/1.']),
    embedded(D, Facts), wire(D, Facts),
    shl(['rm -rf ', D]),
    checks_done.

%% `cocolog PREFIX VERB ...', both streams, as text
verb(Prefix, Rest, Text) :- sh_join([Prefix, ' ', Rest, ' 2>&1'], Args), cocolog_run(Args, Text, _).

%% grep -c over the lines of Text: how many match the anchored pattern
count(Pat, Text, N) :- atom_codes(Text, Cs), re_lines(Pat, Cs, Ls), length(Ls, N).

%% One arrangement's whole story, parameterised on how to reach the store:
%% Label names it, Prefix is the cocolog command up to but excluding the verb.
%% THE VACUUM'S COST IS THE WHOLE STORE, NOT THIS BASE, which is why the
%% slow steps below get a prefix of their own. The verb TRUNCATEs and
%% rewrites every live row there is, so on a server shared with anything
%% real it takes as long as that server's contents: measured here at 16s
%% against a store holding CivV's 92 knowledge bases (~550 000 live rows,
%% and CivV's own prelude quotes `kb_vacuum 15s' as its normal cost),
%% while every other verb in this case stays under a second. A 10s client
%% timeout is right for those and simply wrong for these three -- the
%% failure it produced was `read failed: Resource temporarily unavailable'
%% from a pass that then completed correctly, which reads as a broken
%% backend and is a stopwatch.
exercise(Label, Prefix, Slow, Facts) :-
    %% FORGET'S CONTRACT FIRST. The contract that must survive whatever shape
    %% the deleting takes: the count is the clause count, everything goes --
    %% a declared-but-empty dynamic included, the half only the declarations
    %% know -- and a second forget finds nothing.
    sh_join([Prefix, ' consult ', Facts, ' >/dev/null 2>&1'], Consult),
    cocolog_run(Consult, _, _),
    verb(Prefix, forget, Forgot),
    %% the file's five, and the two facts that say it defined p/1 and q/1
    %% (4.0.0, `$defs:...'), which are clauses of the store as any are
    count('^forgot 7 clause', Forgot, N1),
    lbl(Label, 'forget answers the clause count', L1), check(L1, N1, 1),
    verb(Prefix, 'query "catch(p(_), error(existence_error(procedure, _), _), (write(gone), nl))"', Gone),
    count('^gone$', Gone, N2),
    lbl(Label, 'a forgotten predicate is gone, not empty', L2), check(L2, N2, 1),
    verb(Prefix, 'query "catch(d(_), error(existence_error(procedure, _), _), (write(gone), nl))"', DGone),
    count('^gone$', DGone, N3),
    lbl(Label, 'the declared-but-empty dynamic went too', L3), check(L3, N3, 1),
    verb(Prefix, forget, Again),
    count('^forgot 0 clause', Again, N4),
    lbl(Label, 'and a second forget finds nothing', L4), check(L4, N4, 1),
    cocolog_run(Consult, _, _),
    verb(Prefix, 'forget >/dev/null', _),
    verb(Slow, vacuum, First),
    verb(Slow, vacuum, Second),
    count('^vacuumed; ', First, N5),
    lbl(Label, 'the vacuum verb reclaims', L5), check(L5, N5, 1),
    ( First == Second -> Same = same ; Same = First-Second ),
    lbl(Label, 'and a second pass finds nothing more', L6), check(L6, Same, same),
    verb(Prefix, 'query "catch(vacuum_kb, error(permission_error(vacuum, knowledge_base, _), _), (write(refused), nl))"', Refused),
    count('^refused$', Refused, N7),
    lbl(Label, 'vacuum_kb without --vacuum is refused', L7), check(L7, N7, 1),
    verb(Slow, '--vacuum query "vacuum_kb(Live), integer(Live), write(allowed), nl"', Allowed),
    count('^allowed$', Allowed, N8),
    lbl(Label, 'and with --vacuum it answers the live count', L8), check(L8, N8, 1),
    verb(Slow, '--vacuum query "vacuum_kb(N0), outbox_put(vk, vt, vb), vacuum_kb(N1), zigurat_rollback, D is N1 - N0, write(more(D)), nl"', Boxed),
    count('^more\\(1\\)$', Boxed, N10),
    lbl(Label, 'an outbox row is one of them', L10), check(L10, N10, 1),
    cocolog_run(Consult, _, _),
    verb(Slow, '--vacuum query "vacuum_kb, findall(X, p(X), L), write(L), nl"', After),
    count('^\\[1,2,3\\]$', After, N9),
    lbl(Label, 'live clauses survive the pass', L9), check(L9, N9, 1),
    verb(Prefix, 'forget >/dev/null', _).

lbl(Label, Text, L) :- sh_join([Label, ': ', Text], L).

embedded(D, Facts) :-
    section('the embedded arrangement'),
    sh_join(['--kb vacuum_test --embed ', D, '/store'], Prefix),
    %% In process, with no client timeout to give: the two prefixes are one.
    exercise(embed, Prefix, Prefix, Facts),
    beside_threads(Prefix, D, Facts).

%% what p/1 holds to a process that has read nothing yet: PS, or not
holds(Prefix, Ps, YN) :-
    verb(Prefix, 'query "findall(X, p(X), L), write(p(L)), nl"', Text),
    sh_join(['^p\\(\\[', Ps, '\\]\\)$'], Pat), count(Pat, Text, N),
    ( N =:= 1 -> YN = yes ; YN = no(Text) ).

%% An embedded store is one process's, so another session of it is another
%% thread's: LOOK reads p/1 in a store of its own, and the main thread asks it
%% with its vacuum's transaction open and then with it rolled back.
beside_threads(Prefix, D, Facts) :-
    section('the embedded arrangement: another thread beside a vacuum'),
    sh_join([Prefix, ' consult ', Facts, ' >/dev/null 2>&1'], Consult), cocolog_run(Consult, _, _),
    atom_concat(D, '/beside.pl', Prog),
    fixture(Prog, [ ':- use_module(library(thread)).',
                    'look :- findall(X, p(X), [1, 2, 3]).',
                    'seen(R) :- thread_create(look, T), thread_join(T, S), ( S == true -> R = every ; R = S ).',
                    'main :- vacuum_kb, seen(A), write(open(A)), nl, zigurat_rollback, seen(B), write(back(B)), nl.' ]),
    sh_join([Prefix, ' --vacuum -s ', Prog, ' 2>&1'], Run), cocolog_run(Run, Text, _),
    count('^open\\(every\\)$', Text, T1), check('embed: with its transaction open, another thread reads every clause', T1, 1),
    count('^back\\(every\\)$', Text, T2), check('embed: and with it rolled back', T2, 1),
    holds(Prefix, '1,2,3', T3), check('embed: and so does the next process', T3, yes),
    verb(Prefix, 'forget >/dev/null', _).

%% The same over the wire, where the vacuum is another client's: it says when
%% its pass is done and then sits in its transaction, and it never commits --
%% it is killed.
beside_clients(Prefix, Slow, D, Facts) :-
    section('the wire arrangement: another client beside a vacuum'),
    sh_join([Prefix, ' consult ', Facts, ' >/dev/null 2>&1'], Consult), cocolog_run(Consult, _, _),
    cocolog(C), atom_concat(D, '/open.txt', Said),
    sh_join([C, ' ', Slow, ' --vacuum query "vacuum_kb, write(open), nl, flush_output, sleep(60)" > ', Said, ' 2>&1'], Hold),
    spawn(Hold, Pid),
    sh_join(['grep -q ''^open'' ', Said], Open),
    ( proc_until(sh_exit(Open, 0), 180000, 50) -> W1 = open ; W1 = never ),
    check('wire: a vacuum is done and its transaction is open', W1, open),
    holds(Prefix, '1,2,3', W2), check('wire: another client reads every clause', W2, yes),
    verb(Prefix, 'query "assertz(p(4))" >/dev/null', _),
    holds(Prefix, '1,2,3,4', W3), check('wire: and what another client writes then is kept', W3, yes),
    proc_kill(Pid, 9), ( proc_wait(Pid, 5000, _) -> true ; true ),
    %% the server hears of it and rolls the transaction back
    proc_sleep(500),
    holds(Prefix, '1,2,3,4', W4), check('wire: its client killed, every clause is still read', W4, yes),
    verb(Prefix, forget, Gone), count('^forgot ', Gone, W5), check('wire: and forgotten', W5, 1).

wire(D, Facts) :-
    section('the wire arrangement'),
    ( getenv('ZIGURAT_HOST', Host) -> true ; Host = '127.0.0.1' ),
    ( getenv('ZIGURAT_PORT', Port) -> true ; Port = 2160 ),
    cocolog(C),
    sh_join(['timeout 20 ', C, ' --kb vacuum_test --host ', Host, ' --tcp ', Port, ' --timeout 10 list >/dev/null 2>&1'], Probe),
    (   sh_exit(Probe, 0)
    ->  sh_join(['--kb vacuum_test --host ', Host, ' --tcp ', Port, ' --timeout 10'], Prefix),
        sh_join(['--kb vacuum_test --host ', Host, ' --tcp ', Port, ' --timeout 180'], Slow),
        exercise(wire, Prefix, Slow, Facts),
        beside_clients(Prefix, Slow, D, Facts)
    ;   format("     (skipped: no Zigurat server at ~w:~w)~n", [Host, Port])
    ).
