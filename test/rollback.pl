%% A transaction that ends, and what the program and whoever shares its
%% process are left with (4.2.0).
%%
%%   - WHAT A ROLLBACK TAKES FROM THE STORE IT TAKES FROM THE PROGRAM. A
%%     predicate goals have changed since the last commit is read again after
%%     zigurat_rollback/0, or after the toplevel's or a server's own, as it is
%%     committed. A predicate is written back whole, so through 4.1.1 what a
%%     rollback had taken back came with the predicate's next change, and a
%%     retract that was rolled back was made after all. The program's own text
%%     stays, and a call that is open goes on over what it began with. What a
%%     load put off, `initialization(main, main)', is the program and not its
%%     text; retract/1's open walk takes a clause that is there again; and a
%%     green task's rollback takes nothing of its host's.
%%   - run_isolated/2 HAS A TRANSACTION OF ITS OWN in an embedded store, as it
%%     has on a server: its failure takes back nothing of its caller's, its
%%     commit keeps nothing of it, and a row its caller has in hand is refused
%%     at once.
%%   - A CLAIM IS A WRITE: a call refused after one holds the commit.
%%   - WHERE THE DISK REFUSES A COMMIT (test/cut.c, a preload) nothing of it is
%%     in the store later; a dispatcher's next round goes on, its letter
%%     delivered; what a handler that failed had written is not kept; a page is
%%     answered 503 and the next visitor is served, in a green pool too, a
%%     request that asks for a websocket and gets none among them; and after
%%     `drop' of one of two machines of a name the other has its pieces.
%%
%% All of it over embedded stores: a server's rollback is test/zigurat-lib.pl's.
%%
%%     cocolog -s test/rollback.pl        from the checkout root
:- use_module('test/prelude.pl').

main :-
    scratch(D),
    (   embedded(D)
    ->  taken_back(D), put_off(D), drains(D), a_task(D), nested(D), a_claim(D), failed_handler(D), full_disk(D)
    ;   skip('(this build carries no embedded store: make EMBED=0)')
    ),
    shl(['rm -rf ', D]),
    checks_done.

embedded(D) :-
    format(atom(Args), '--embed ~w/probe query true >/dev/null 2>&1', [D]),
    cocolog_run(Args, _, 0).

%% GOAL of the program PROG over the store K, under ENV: the first line it
%% writes that begins with a bracket
said(Env, K, Prog, Goal, Said) :-
    cocolog(C),
    sh_join([Env, ' ', C, ' --embed ', K, ' run ', Prog, ' ', Goal, ' 2>&1'], Cmd),
    shell(Cmd, Out, _, 60000),
    ( atomic_list_concat(Ls, '\n', Out), member(Said, Ls), sub_atom(Said, 0, 1, _, '[') -> true ; Said = Out ).

%% what another process finds: every X of GOAL
kept(K, X, Goal, Said) :-
    cocolog(C),
    format(atom(Q), "findall(~w, catch(~w, _, fail), L), writeq(L), nl", [X, Goal]),
    sh_join([C, ' --embed ', K, ' query "', Q, '" 2>/dev/null | head -n 1'], Cmd),
    shell(Cmd, Said, _, 60000).

letters(K, Keys) :-
    cocolog(C),
    sh_join([C, ' --embed ', K, ' query "use_module(library(outbox)), outbox_rows(Rs), findall(X, member(row(_, X, _, _, _), Rs), L), writeq(L), nl" 2>/dev/null | head -n 1'], Cmd),
    shell(Cmd, Keys, _, 60000).

%% ---- a rollback, and the program -----------------------------------------------

taken_back(D) :-
    section('what a rollback takes from the store it takes from the program'),
    sh_join([D, '/k_back'], K), sh_join([D, '/back.pl'], P),
    fixture(P,
            [ 'say(L) :- writeq(L), nl, flush_output.',
              'all(L) :- findall(X, catch(f(X), _, fail), L).',
              'data(1).', 'data(2).',
              'facts :- assertz(f(1)), zigurat_commit, assertz(f(2)), retract(f(1)), all(A), zigurat_rollback, all(B), assertz(f(3)), all(C), say([A, B, C]).',
              'new :- assertz(n(1)), zigurat_rollback, catch(( n(_), W = there ), E, true), ( nonvar(W) -> true ; E = error(W, _) ), assertz(n(2)), say([W]).',
              'open :- assertz(c(1)), assertz(c(2)), assertz(c(3)), zigurat_commit, findall(X, ( c(X), ( X =:= 1 -> assertz(c(4)), zigurat_rollback ; true ) ), A), findall(X, c(X), B), say([A, B]).',
              'text :- findall(X, data(X), A), assertz(g(1)), zigurat_rollback, findall(X, data(X), B), say([A, B]).',
              'wiped :- retractall(f(_)), abolish(c/1), zigurat_rollback, all(A), findall(X, c(X), B), say([A, B]).' ]),
    said('', K, P, facts, S1),
    check('an assert and a retract, rolled back', S1, '[[2],[1],[1,3]]'),
    kept(K, 'X', 'f(X)', K1),
    check('     and with the next change the store has what the program has', K1, '[1,3]'),
    said('', K, P, new, S2),
    check('a predicate that was made in it is none', S2, '[existence_error(procedure,n/1)]'),
    cocolog(C),
    sh_join([C, ' --embed ', K, ' query "retract(n(2))" > /dev/null 2>&1; ', C, ' --embed ', K, ' query "n(_)" 2>&1 | tail -n 1'], Cmd2),
    shell(Cmd2, D2, _, 60000),
    check('     and made again it is dynamic to the next process', D2, 'false.'),
    said('', K, P, open, S3),
    check('a call that is open goes on over what it began with', S3, '[[1,2,3],[1,2,3]]'),
    said('', K, P, text, S4),
    check('the program''s own text stays', S4, '[[1,2],[1,2]]'),
    said('', K, P, wiped, S5),
    check('retractall/1 and abolish/1 are taken back too', S5, '[[1,3],[1,2,3]]'),
    sh_join(['printf "%s\\n" "assertz(t(1))." "assertz(t(2)), X is a+1." "findall(X, t(X), L), writeq(L), nl." "assertz(t(3))." | ',
             C, ' --embed ', K, ' 2>/dev/null | grep -c "^\\[1\\]"'], Top),
    shell(Top, S6, _, 60000),
    check('at the toplevel a goal that raised leaves nothing', S6, '1'),
    kept(K, 'X', 't(X)', K6), check('     nor does it come with the next one', K6, '[1,3]').

%% the program as a load's own last goal: its writes are no text of the file's
put_off(D) :-
    section('a program that its file starts'),
    sh_join([D, '/main.pl'], P), sh_join([D, '/after.pl'], P2),
    fixture(P, [ ':- initialization(main, main).', 'text(1).',
                 'main :- assertz(order(1)), zigurat_rollback, assertz(order(2)), zigurat_commit, assertz(order(3)), zigurat_rollback, assertz(order(4)), findall(X, order(X), L), findall(X, text(X), T), writeq([L, T]), nl.' ]),
    fixture(P2, [ ':- initialization(( assertz(order(1)), zigurat_rollback, assertz(order(2)) )).', ':- assertz(told(1)).', 'told(2).',
                  'main :- zigurat_rollback, findall(X, told(X), L), writeq([L]), nl.' ]),
    forall(member(How-Args-Name, [ 'by run'-[' run ', P, ' true']-k_main, 'by -s'-[' -s ', P]-k_main2 ]),
           ( sh_join([D, '/', Name], K), cocolog(C), append([C, ' --embed ', K], Args, As), append(As, [' 2>&1 | head -n 1'], Bs), sh_join(Bs, Cmd),
             shell(Cmd, Said, _, 60000), atom_concat('initialization(main, main), ', How, Label),
             check(Label, Said, '[[2,4],[1]]'),
             kept(K, 'X', 'order(X)', Kept), check('     and the store has what it kept', Kept, '[2,4]') )),
    sh_join([D, '/k_after'], K2),
    said('', K2, P2, true, _), kept(K2, 'X', 'order(X)', K3),
    check('an initialization/1 goal''s', K3, '[2]'),
    sh_join([D, '/k_after2'], K4), said('', K4, P2, main, S4),
    check('     and what a directive asserts is the text', S4, '[[1,2]]').

%% a queue emptied by retract/1, whose one walk goes on over what is rolled back
drains(D) :-
    section('a queue that is drained, one job failing'),
    sh_join([D, '/k_drain'], K), sh_join([D, '/drain.pl'], P),
    fixture(P,
            [ ':- set_prolog_flag(double_quotes, string).',
              'say(L) :- writeq(L), nl, flush_output.',
              'fill(N, F) :- forall(between(1, N, I), ( G =.. [F, I], assertz(G) )).',
              'done(X) :- nb_getval(did, L), nb_setval(did, [X|L]).',
              'did(L) :- nb_getval(did, L0), reverse(L0, L).',
              'main :- nb_setval(did, []), fill(6, job), zigurat_commit, forall(retract(job(X)), ( X =:= 2 -> zigurat_rollback ; done(X), zigurat_commit )), did(L), findall(X, job(X), R), say([L, R]).',
              'mine :- nb_setval(did, []), fill(3, q), zigurat_commit, assertz(q(4)), forall(retract(q(X)), ( done(X), ( X =:= 1 -> zigurat_rollback ; true ) )), did(L), findall(X, q(X), R), say([L, R]).',
              'twice :- nb_setval(did, []), forall(member(X, [1, 7, 7, 8, 7]), assertz(t(X))), zigurat_commit, forall(retract(t(X)), ( done(X), ( X =:= 1 -> zigurat_rollback ; true ) )), did(L), findall(X, t(X), R), say([L, R]).',
              'rules :- nb_setval(did, []), forall(member(I, [1, 2, 3]), assertz((r(I, Y, Z) :- p(Y, I, "s"), \\+ q(Z, Y)))), zigurat_commit, forall(retract((r(I, _, _) :- B)), ( B = (p(_, _, S), _), done(I-S), ( I =:= 1 -> zigurat_rollback ; true ) )), did(L), findall(I, clause(r(I, _, _), _), R), say([L, R]).',
              'reads :- forall(member(X, [1, 2, 3]), assertz(s(X))), zigurat_commit, findall(X, ( clause(s(X), true), ( X =:= 1 -> retract(s(2)), zigurat_rollback ; true ) ), L), findall(X, s(X), R), say([L, R]).' ]),
    said('', K, P, main, S1),
    check('the ones after it are done, and gone', S1, '[[1,3,4,5,6],[2]]'),
    kept(K, 'X', 'job(X)', K1), check('     from the store too', K1, '[2]'),
    said('', K, P, mine, S2),
    check('one that was never committed is none of them', S2, '[[1,2,3],[1]]'),
    said('', K, P, twice, S3),
    check('three of a kind are three', S3, '[[1,7,7,8,7],[1]]'),
    said('', K, P, rules, S4),
    check('clauses with a body and variables', S4, '[[1-"s",2-"s",3-"s"],[1]]'),
    said('', K, P, reads, S5),
    check('clause/2 goes on over what it began with', S5, '[[1,2,3],[1,2,3]]').

%% a green task rolls back on a thread that is not the connection's
a_task(D) :-
    section('a green task''s rollback is its own'),
    sh_join([D, '/k_task'], K), sh_join([D, '/task.pl'], P),
    fixture(P,
            [ 'main :- assertz(order(1)), async_run(( go(catch(zigurat_rollback, _, true), T), await(T, _) )), findall(X, order(X), L), writeq(L), nl, flush_output.' ]),
    said('env COCOLOG_GREEN_WORKERS=2', K, P, main, S1), kept(K, 'X', 'order(X)', K1),
    check('what its host has asserted is there, and is kept', S1/K1, '[1]'/'[1]').

%% ---- a run inside a run --------------------------------------------------------

nested(D) :-
    section('run_isolated/2 has a transaction of its own'),
    (   exists_file('library/thread.so')
    ->  nested_runs(D)
    ;   format("     (skipped: no library/thread.so; sh modules/thread/build.sh)~n", [])
    ).

nested_runs(D) :-
    sh_join([D, '/k_nest'], K), sh_join([D, '/nest.pl'], P),
    fixture(P,
            [ ':- use_module(library(thread)).',
              'say(L) :- writeq(L), nl, flush_output.',
              'main :- outbox_put(first, t, b), run_isolated(fail, A), run_isolated(( assertz(half(1)), throw(oops) ), B), ( atom(B), B \\== true, B \\== false -> B1 = raised ; B1 = B ), run_isolated(run_isolated(( assertz(deep(1)), outbox_put(third, t, b) ), _), C), zigurat_commit, say([A, B1, C]).',
              'back :- outbox_put(second, t, b), run_isolated(assertz(own(1)), A), zigurat_rollback, say([A]).',
              'held :- zigurat_kb(KB), zigurat_call(\'cocolog::outbox_list\', [KB], [[Id|_]|_]), zigurat_call(\'cocolog::outbox_mark\', [Id, -, mine], [1]),',
              '    get_time(T0), run_isolated(( zigurat_kb(_), zigurat_call(\'cocolog::outbox_mark\', [Id, -, theirs], _) ), A), get_time(T1),',
              '    ( sub_atom(A, _, _, _, \'its own caller\') -> B = told ; B = A ), ( T1 - T0 < 3 -> W = at_once ; W = waited ), zigurat_commit, say([B, W]).',
              'after :- outbox_put(fourth, t, b), run_isolated(outbox_put(fifth, t, b), A), say([A]).' ]),
    said('', K, P, main, S1),
    check('two that fail and one inside another, in the middle of a turn', S1, '[false,raised,true]'),
    letters(K, L1),
    check('     the turn''s own letter is there, and the inner one''s', L1, '[first,third]'),
    kept(K, 'X', 'half(X)', H1), kept(K, 'X', 'deep(X)', E1),
    check('     and what the one that ended well wrote, alone', H1/E1, '[]'/'[1]'),
    said('', K, P, back, S2), check('one that succeeds in a turn that is rolled back', S2, '[true]'),
    kept(K, 'X', 'own(X)', O2), letters(K, L2),
    check('     keeps its own', O2, '[1]'), check('     and nothing of the turn', L2, L1),
    said('', K, P, held, S3),
    check('a row its caller has in hand is refused, and at once', S3, '[told,at_once]'),
    said('', K, P, after, S4), letters(K, L4),
    check('and both write', S4/L4, '[true]'/'[first,third,fourth,fifth]').

%% ---- a claim is a write --------------------------------------------------------

%% a letter's mark is a claim; the put after it is a few bytes longer than a page
a_claim(D) :-
    section('a call refused after a claim holds the commit'),
    sh_join([D, '/k_claim'], K), sh_join([D, '/claim.pl'], P),
    fixture(P,
            [ 'say(L) :- writeq(L), nl, flush_output.',
              'long(L) :- length(Cs, 65500), maplist(=(0\'a), Cs), atom_codes(L, Cs).',
              'main :- outbox_put(k, t, b), zigurat_commit, zigurat_kb(KB), zigurat_call(\'cocolog::outbox_list\', [KB], [[Id|_]]), zigurat_call(\'cocolog::outbox_mark\', [Id, -, mine], [N]),',
              '    long(L), catch(( outbox_put(m, t, L), B = put ), _, B = refused), catch(( zigurat_commit, A = stands ), _, A = refused), say([N, B, A]).',
              'none :- long(L), catch(( outbox_put(m, t, L), B = put ), _, B = refused), assertz(f(1)), catch(( zigurat_commit, A = stands ), _, A = refused), say([B, A]).' ]),
    said('', K, P, main, S1),
    check('the claim, a call refused, and the commit', S1, '[1,refused,refused]'),
    said('', K, P, none, S2),
    check('with nothing written before it, the commit stands', S2, '[refused,stands]').

%% ---- a handler that failed -----------------------------------------------------

failed_handler(D) :-
    section('what a handler that failed had written goes with its delivery'),
    sh_join([D, '/k_hand'], K), sh_join([D, '/hand.pl'], P),
    fixture(P,
            [ ':- use_module(library(outbox)).',
              'say(L) :- writeq(L), nl, flush_output.',
              'send(K) :- up, assertz(mailed(K)).',
              'once_only(K, _, _) :- ( sent(K) -> true ; assertz(sent(K)), send(K) ).',
              'raises(K, _, _) :- assertz(sent(K)), throw(no_server).',
              'counts(K, _, _) :- assertz(tried(K)), zigurat_commit, fail.',
              ':- dynamic up/0, sent/1, mailed/1.',
              'main :- outbox_put(a, t, b), zigurat_commit, outbox_deliver(d, once_only, R1), outbox_deliver(d, raises, R2), outbox_deliver(d, counts, _), assertz(up), outbox_deliver(d, once_only, R3), findall(K, mailed(K), L), say([R1, R2, R3, L]).' ]),
    said('', K, P, main, S1),
    check('its note of the letter is not kept, and the letter is sent', S1, '[[delivered(0),failed(1),held(0)],[delivered(0),failed(1),held(0)],[delivered(1),failed(0),held(0)],[a]]'),
    kept(K, 'X', 'tried(X)', K1), check('     what it committed itself is', K1, '[a]').

%% ---- a disk that is full -------------------------------------------------------

%% full(on) fills it, full(off) makes room
full_disk(D) :-
    section('where the disk refuses a commit'),
    (   shim(D, cut, Shim)
    ->  sh_join([D, '/disk-is-full'], Full),
        sh_join(['env LD_PRELOAD=', Shim, ' CUT_FULL=', Full], Env),
        full_rollback(D, Env), full_dispatcher(D, Env), full_server(D, Env, Full)
    ;   true
    ).

full_words([ 'full(on) :- getenv(\'CUT_FULL\', F), open(F, write, S), close(S).',
             'full(off) :- getenv(\'CUT_FULL\', F), delete_file(F).',
             'refused(A) :- catch(( zigurat_commit, A = stands ), _, A = refused).',
             'say(L) :- writeq(L), nl, flush_output.' ]).

full_rollback(D, Env) :-
    sh_join([D, '/k_full'], K), sh_join([D, '/full.pl'], P), full_words(Ws),
    append(Ws,
           [ 'main :- assertz(f(1)), outbox_put(first, t, b), full(on), refused(A), full(off), zigurat_rollback, assertz(f(2)), refused(B), say([A, B]).' ], Ls),
    fixture(P, Ls),
    said(Env, K, P, main, S1), kept(K, 'X', 'f(X)', K1), letters(K, L1),
    check('refused and rolled back, then a commit that stands', S1, '[refused,stands]'),
    check('     nothing of the first is there, the fact or the letter', K1/L1, '[2]'/'[]'),
    (   exists_file('library/thread.so')
    ->  sh_join([D, '/k_full2'], K2), sh_join([D, '/full2.pl'], P2),
        append([':- use_module(library(thread)).'|Ws],
               [ 'main :- outbox_put(first, t, b), full(on), run_isolated(assertz(f(1)), A), full(off), ( sub_atom(A, _, _, _, refused) -> B = refused ; B = A ), assertz(f(2)), refused(C), say([B, C]).' ], Ls2),
        fixture(P2, Ls2),
        said(Env, K2, P2, main, S2), kept(K2, 'X', 'f(X)', F2), letters(K2, L2),
        check('one inside a turn is refused, the turn''s own is not', S2, '[refused,stands]'),
        check('     and all of the turn is there', F2/L2, '[2]'/'[first]')
    ;   true
    ).

full_dispatcher(D, Env) :-
    sh_join([D, '/k_mail'], K), sh_join([D, '/mail.pl'], P), full_words(Ws),
    append([':- use_module(library(outbox)).'|Ws],
           [ 'deliver(H, R) :- catch(outbox_deliver(d, H, R), _, R = refused).',
             'good(_, _, _).',
             'fills(_, _, _) :- full(on).',
             'commits(_, _, _) :- assertz(sent(1)), full(on), catch(zigurat_commit, E, true), full(off), var(E).',
             'forgets :- outbox_put(a, t, b), zigurat_commit, deliver(good, _), outbox_put(b, t, b), zigurat_commit, full(on), catch(( outbox_forget_done, A = done ), _, A = refused), full(off), deliver(good, R), say([A, R]).',
             'marks :- outbox_put(c, t, b), zigurat_commit, deliver(fills, A), full(off), deliver(good, R), deliver(good, R2), say([A, R, R2]).',
             'gives :- outbox_put(e, t, b), zigurat_commit, deliver(commits, A), deliver(good, R), say([A, R]).' ], Ls),
    fixture(P, Ls),
    said(Env, K, P, forgets, S1),
    check('a dispatcher that could not forget goes on with its next round', S1, '[refused,[delivered(1),failed(0),held(0)]]'),
    said(Env, K, P, marks, S2),
    check('a letter whose mark was refused is delivered by the next, and once more by none', S2,
          '[refused,[delivered(1),failed(0),held(0)],[delivered(0),failed(0),held(0)]]'),
    said(Env, K, P, gives, S3),
    check('a handler whose own commit was refused has its letter given back', S3,
          '[[delivered(0),failed(1),held(0)],[delivered(1),failed(0),held(0)]]').

%% a server that keeps orders: one visitor while the disk is full, two after
full_server(D, Env, Full) :-
    (   \+ exists_file('library/tcp.so')
    ->  format("     (skipped: the server -- no library/tcp.so; sh modules/tcp/build.sh)~n", [])
    ;   \+ sh_exit('command -v curl >/dev/null 2>&1', 0)
    ->  format("     (skipped: the server -- no curl)~n", [])
    ;   sh_join([D, '/shop.pl'], Pages),
        fixture(Pages,
                [ 'httpd_page(\'/first\', _, reply(200, [], \'kept\')) :- assertz(order(1)).',
                  'httpd_page(\'/second\', _, reply(200, [], \'kept\')) :- assertz(order(2)).',
                  'httpd_page(\'/third\', _, reply(200, [], \'kept\')) :- assertz(order(3)).' ]),
        shop(D, Env, Full, Pages, one, '[]', 'one at a time'),
        shop(D, Env, Full, Pages, up, '[]', 'one at a time, the first asking for a websocket'),
        ( exists_file('library/thread.so') -> shop(D, Env, Full, Pages, pool, '[concurrency(thread(2))]', 'by a pool of two') ; true ),
        sh_join([D, '/shop2.pl'], Pages2),
        fixture(Pages2,
                [ 'put(K) :- outbox_put(K, t, b), zigurat_commit.',
                  'httpd_page(\'/first\', _, reply(200, [], \'kept\')) :- put(first).',
                  'httpd_page(\'/second\', _, reply(200, [], \'kept\')) :- put(second).',
                  'httpd_page(\'/third\', _, reply(200, [], \'kept\')) :- put(third).' ]),
        green_shop(D, Env, Full, Pages2)
    ).

shop(D, Env, Full, Pages, Name, Options, How) :-
    shop_visits(D, Env, Full, Pages, Name, Options, K, Codes, Told),
    sh_join(['a visitor while the disk is full, and two after, served ', How], Label),
    check(Label, Codes, ['503', '200', '200']),
    kept(K, 'X', 'order(X)', Orders),
    check('     the store has the two orders that were confirmed', Orders, '[2,3]'),
    check('     and the operator is told of the other', Told, '1').

green_shop(D, Env, Full, Pages) :-
    shop_visits(D, Env, Full, Pages, green, '[concurrency(green(1))]', K, Codes, _),
    check('in a green pool, whose page commits for itself', Codes, ['500', '200', '200']),
    letters(K, Keys),
    check('     the store has the two', Keys, '[second,third]').

shop_visits(D, Env, Full, Pages, Name, Options, K, [C1, C2, C3], Told) :-
    sh_join([D, '/', Name, '.sock'], Sock), sh_join([D, '/k_', Name], K),
    sh_join([D, '/', Name, '.pl'], Server), sh_join([D, '/', Name, '.err'], Err),
    sh_join([':- use_module(\'', Pages, '\').'], Use),
    sh_join(['serve :- httpd_serve(unix(\'', Sock, '\'), ', Options, ', 3).'], Serve),
    fixture(Server, [':- use_module(library(httpd)).', Use, Serve]),
    cocolog(C),
    sh_join([Env, ' timeout 60 ', C, ' --embed ', K, ' run ', Server, ' serve > /dev/null 2> ', Err], Cmd),
    spawn(Cmd, Pid),
    ( unix_listening(Sock) -> true ; true ),
    ( Name == up -> Asks = '-H ''Upgrade: websocket'' -H ''Connection: Upgrade'' ' ; Asks = '' ),
    shl(['touch ', Full]), visit(Sock, first, Asks, C1), shl(['rm -f ', Full]),
    visit(Sock, second, '', C2), visit(Sock, third, '', C3),
    ( proc_wait(Pid, 10000, _) -> true ; proc_stop(Pid) ),
    shl_atom(['grep -c "refused and rolled back" ', Err, ' || true'], Told).

visit(Sock, Page, Asks, Code) :-
    shl_atom(['timeout 30 curl ', Asks, '-s -o /dev/null -w ''%{http_code}'' --unix-socket ', Sock, ' http://localhost/', Page], Code).
