%% library(zigurat): the connection under the knowledge base, steered from
%% Prolog.
%%
%% WHAT IT IS CHECKING, and why each part is there:
%%
%%   THE TRANSACTION IS THE PROGRAM'S TO SHAPE. zigurat_begin,
%%   zigurat_isolation/1, zigurat_auto_commit/1 and zigurat_transaction_id/1
%%   answer on a live connection; an explicit zigurat_commit makes a write
%%   durable BEFORE the turn's own commit, and an explicit zigurat_rollback
%%   takes an uncommitted write back -- both proven ACROSS PROCESSES,
%%   because "committed" is a claim about what another process sees.
%%
%%   DML TRAVELS AS PROCEDURE CALLS. zigurat_call/3 calls a compiled
%%   procedure with typed arguments and hands back what came: a RETURNS
%%   value as itself, a cursor's rows as lists -- the same rows the
%%   knowledge base's own hooks ride.
%%
%%   DDL IS THE SERVER'S COMPILER, AND THE SERVER'S GATE. zigurat_compile/1
%%   ships Parsi source; a server with COMPILER/REMOTE_MODE FALSE -- the
%%   shipped default -- refuses it, and the refusal arrives as a catchable
%%   error. That the refusal is exact is what this suite can check against
%%   a default server; the positive road needs an operator who turned the
%%   gate, and is documented rather than assumed here.
%%
%%   A COMMIT AFTER EACH CALL IS THE PROGRAM'S CALLS' (4.0.5), and the same
%%   over the wire and in an embedded store: zigurat_auto_commit(true) holds
%%   until it says false, and what the knowledge base itself writes down the
%%   connection stays in its transaction.
%%
%%   --local HAS NO CONNECTION, and every predicate says so as a catchable
%%   error instead of pretending a local store has a transaction to steer.
%%
%% THERE IS NO `use_module(library(zigurat))' IN ANY CASE HERE, and that is
%% the point rather than an omission: zigurat is TIER 1 -- compiled in and
%% registered before the first goal, like lists, apply, dcg, files and
%% builtins -- so asking for it is a directive that does nothing. These
%% cases used to open with one, which made every query read as though the
%% import were doing some work. `test/library.pl' is where the fact that
%% `use_module' on a registered module succeeds at once is checked.
%%
%%     cocolog -s test/zigurat-lib.pl        from the checkout root
%%
%% Every check but the first IS a child: the claim is what another process
%% sees over its own connection. SKIPs without a server.

:- use_module('test/prelude.pl').

main :-
    local_refuses,
    ( getenv('ZIGURAT_HOST', Host) -> true ; Host = '127.0.0.1' ),
    ( getenv('ZIGURAT_PORT', Port) -> true ; Port = 2160 ),
    sh_join(['--kb ziglib_test --host ', Host, ' --tcp ', Port], Base),
    sh_join([Base, ' query "true" >/dev/null 2>&1'], Probe),
    (   cocolog_run(Probe, _, 0)
    ->  true
    ;   sh_join(['no Zigurat server at ', Host, ':', Port], Why), skip(Why)
    ),
    sh_join([Base, ' --timeout 10'], W),
    port_is_tcp(Host, Port),
    sh_join([W, ' forget >/dev/null 2>&1'], Forget),
    cocolog_run(Forget, _, _),
    the_verbs(W), commit(W), rollback(W), unreached(W), gone_away(Host, Port), dml(W), lost_nothing(W), ddl(W),
    each_call(W, 'over the wire'),
    cocolog_run(Forget, _, _),
    scratch(Dir), sh_join(['--embed ', Dir], E),
    each_call(E, 'in an embedded store'), each_task(E), each_turn(E),
    sh_join(['rm -rf ', Dir], Rm), shell(Rm, _, _),
    checks_done.

%% a child's stdout, and how many of its lines match an anchored pattern
lines(Args, Pat, N) :-
    sh_join([Args, ' 2>/dev/null'], A), cocolog_run(A, Text, _),
    atom_codes(Text, Cs), re_lines(Pat, Cs, Ls), length(Ls, N).

local_refuses :-
    section('--local refuses, catchably, with no server needed'),
    written(catch(zigurat_commit, error(cocolog_error(_), _), R1 = refused), R1, G1),
    check('--local refuses the connection verbs', G1, refused).

port_is_tcp(Host, Port) :-
    section('`--port'' is deprecated and still exactly `--tcp'''),
    %% It named a number when there was one transport; there are four now,
    %% and --tcp/--tls/--http/--https say WHICH as well as where. Nothing in
    %% this tree spells it any more -- but a script somewhere does, so it
    %% keeps working, and SILENTLY: a deprecation notice on stderr every run
    %% would land in the output of every pipeline that has one.
    sh_join(['--kb ziglib_test --host ', Host, ' --port ', Port, ' --timeout 10 query "true"'], A),
    lines(A, '^  1\\. true$', N1),
    check('--port still reaches the server', N1, 1),
    cocolog(C),
    sh_join([C, ' --kb ziglib_test --host ', Host, ' --port ', Port, ' --timeout 10 query "true" 2>&1 >/dev/null | wc -c | tr -d '' '''], Cmd),
    shell(Cmd, Bytes, _),
    check('--port says nothing on stderr', Bytes, '0').

the_verbs(W) :-
    section('the verbs answer'),
    sh_join([W, ' query "zigurat_begin, zigurat_isolation(serializable), zigurat_isolation(read_committed), zigurat_auto_commit(false), zigurat_transaction_id(T), integer(T), write(ok), nl"'], A),
    lines(A, '^ok$', N),
    check('begin, isolation, auto_commit, transaction_id', N, 1).

commit(W) :-
    section('an explicit commit is durable across processes'),
    sh_join([W, ' query "assert(zlib_c(1)), zigurat_commit, write(done), nl" >/dev/null 2>&1'], A1), cocolog_run(A1, _, _),
    sh_join([W, ' query "zlib_c(X), write(X), nl"'], A2), lines(A2, '^1$', N),
    check('an explicit commit is seen by a second process', N, 1).

rollback(W) :-
    section('an explicit rollback takes an uncommitted write back'),
    sh_join([W, ' query "assert(zlib_r(1)), zigurat_rollback, write(done), nl" >/dev/null 2>&1'], A1), cocolog_run(A1, _, _),
    %% an unknown procedure THROWS here (as in SWI) -- a rolled-back
    %% predicate is not merely false, it is not there at all
    sh_join([W, ' query "catch(( zlib_r(_) -> write(seen) ; write(clean) ), error(existence_error(_, _), _), write(clean)), nl"'], A2),
    lines(A2, '^clean$', N),
    check('an explicit rollback is invisible to a second process', N, 1),
    %% and to the program (4.2.0): a predicate was written back whole, so what
    %% the rollback had taken back came with the next change to it
    sh_join([W, ' query "assertz(zlib_rb(1)), zigurat_commit, assertz(zlib_rb(2)), retract(zlib_rb(1)), zigurat_rollback, findall(X, zlib_rb(X), L), assertz(zlib_rb(3)), writeq(L), nl"'], A3),
    lines(A3, '^\\[1\\]$', N3),
    check('     and to the program that made it', N3, 1),
    sh_join([W, ' query "findall(X, zlib_rb(X), L), writeq(L), nl"'], A4),
    lines(A4, '^\\[1,3\\]$', N4),
    check('     and does not come with the next change', N4, 1).

%% A RUN THAT CANNOT REACH THE KNOWLEDGE BASE IS NOT MADE (4.2.0): its
%% connection is one of its own, and where that could not be opened -- here no
%% file is left to open it with -- the goal ran on a store with no backend,
%% answered `true' and wrote nothing (through 4.1.1). Its caller goes on.
unreached(W) :-
    section('a run_isolated/2 that cannot open its connection'),
    ( exists_file('library/stream.so'), exists_file('library/thread.so') -> unreached_run(W) ; format("   SKIP (library/stream.so and thread.so are not built)~n") ).

unreached_run(W) :-
    scratch(D), sh_join([D, '/unreached.pl'], P),
    fixture(P,
            [ ':- use_module(library(stream)).', ':- use_module(library(thread)).',
              'opened([S|T]) :- catch(open(''/dev/null'', read, S), _, fail), !, opened(T).',
              'opened([]).',
              'main :- assertz(zlib_u(1)), opened(L), run_isolated(assertz(zlib_u(2)), S), forall(member(F, L), close(F)), run_isolated(assertz(zlib_v(3)), T), assertz(zlib_u(4)), writeq([S, T]), nl.' ]),
    cocolog(C),
    sh_join(['ulimit -n 40; ', C, ' ', W, ' run ', P, ' main 2>/dev/null | head -n 1'], Cmd),
    shell(Cmd, Said, _, 60000),
    check('is said, and the next one is made', Said, '[\'the knowledge base could not be opened\',true]'),
    sh_join([W, ' query "findall(X, zlib_u(X), L), findall(X, zlib_v(X), M), writeq(L-M), nl"'], A),
    lines(A, '^\\[1,4\\]-\\[3\\]$', N),
    check('     and what its caller wrote is kept', N, 1),
    shell_rm(D).

%% A WEB SERVER WHOSE KNOWLEDGE BASE GOES AWAY ANSWERS 503, AND SAYS SO (4.2.1):
%% the predicates that say it are library(httpd)'s, called first when the
%% knowledge base is gone, and each was asked of it. Through 4.2.0 the next
%% visitor's connection was closed with no reply and the server ended. The
%% server reaches the knowledge base through a forwarder of the case's own,
%% which is killed between two visitors.
gone_away(Host, Port) :-
    section('a web server whose knowledge base goes away'),
    (   exists_file('library/tcp.so'), exists_file('library/thread.so'), sh_exit('command -v curl >/dev/null 2>&1', 0)
    ->  scratch(D), gone_away_run(D, Host, Port), shell_rm(D)
    ;   format("   SKIP (library/tcp.so and thread.so are not built, or there is no curl)~n")
    ).

gone_away_run(D, Host, Port) :-
    Via = 18871,
    sh_join([D, '/forward.pl'], F),
    sh_join(['main :- tcp_listen(', Via, ', L), forward(L).'], FMain),
    sh_join(['forward(L) :- tcp_accept(L, 60000, C, _), tcp_connect(\'', Host, '\', ', Port, ', U), thread_create(pump(U, C), _), thread_create(pump(C, U), _), forward(L).'], FLoop),
    fixture(F, [ ':- use_module(library(tcp)).', ':- use_module(library(thread)).', FMain, FLoop,
                 'pump(A, B) :- ( catch(tcp_read(A, 65536, 60000, Cs), _, fail), Cs \\== [] -> tcp_write(B, Cs), pump(A, B) ; tcp_close(B) ).' ]),
    cocolog(C),
    sh_join([C, ' -s ', F, ' > ', D, '/forward.out 2>&1'], FCmd), spawn(FCmd, FPid),
    sh_join(['lsof -nP -iTCP:', Via, ' -sTCP:LISTEN >/dev/null 2>&1'], Listening),
    ( proc_until(sh_exit(Listening, 0), 8000, 100) -> true ; true ),
    sh_join([D, '/web.sock'], Sock), sh_join([D, '/web.pl'], S), sh_join([D, '/web.err'], Err),
    sh_join(['serve :- httpd_serve(unix(\'', Sock, '\'), [], 3).'], Serve),
    fixture(S, [ ':- use_module(library(httpd)).', 'httpd_page(\'/order\', _, reply(200, [], kept)) :- assertz(zlib_w(1)).', Serve ]),
    sh_join([C, ' --kb ziglib_test --host 127.0.0.1 --tcp ', Via, ' --timeout 10 run ', S, ' serve > /dev/null 2> ', Err], SCmd),
    spawn(SCmd, SPid),
    ( unix_listening(Sock) -> true ; true ),
    web_visit(Sock, V1), proc_stop(FPid), web_visit(Sock, V2), web_visit(Sock, V3),
    ( proc_wait(SPid, 10000, _) -> true ; proc_stop(SPid) ),
    check('is kept, and the two after it are told they were not', [V1, V2, V3], ['200', '503', '503']),
    shl_atom(['grep -c "refused and rolled back" ', Err, ' || true'], Told),
    check('     and so is the operator, once for each', Told, '2').

web_visit(Sock, Code) :-
    shl_atom(['timeout 30 curl -s -o /dev/null -w ''%{http_code}'' --unix-socket ', Sock, ' http://localhost/order || true'], Code).

shell_rm(D) :- sh_join(['rm -rf ', D], Rm), shell(Rm, _, _).

dml(W) :-
    section('DML: a compiled procedure, called with typed arguments'),
    sh_join([W, ' query "assert(zlib_q(41)), assert(zlib_q(42))" >/dev/null 2>&1'], A0), cocolog_run(A0, _, _),
    sh_join([W, ' query "zigurat_call(''cocolog::clause_count'', [ziglib_test, zlib_q, int(1)], [N]), write(N), nl"'], A1),
    lines(A1, '^2$', N1),
    check('zigurat_call answers a RETURNS value', N1, 1),
    sh_join([W, ' query "zigurat_call(''cocolog::clauses_of'', [ziglib_test, zlib_q, int(1)], Rows), length(Rows, N), write(N), nl"'], A2),
    lines(A2, '^2$', N2),
    check('and hands a cursor''s rows back as lists', N2, 1),
    sh_join([W, ' query "zigurat_call(''cocolog::clauses_of'', [ziglib_test, zlib_q, int(1)], [[_, B] | _]), write(B), nl"'], A3),
    lines(A3, 'zlib_q\\(41\\)', N3),
    check('with the fields readable in place', N3, 1).

%% A ROW THIS BINARY CANNOT READ IS NO REASON TO LOSE IT (2.11.1). The backend
%% wrote a predicate back whole -- every row out, every clause the store
%% held back in -- so through 2.11.0, which read a predicate as far as its
%% first bad row and kept what it had, the next assertz rewrote zlib_b/1
%% without the row, and a second process found it gone. Now the read fails,
%% the write raises before it touches the predicate, and the row is still in
%% the database for a binary that can read it (or a person who can mend it).
%% test/errors.pl holds every way a program reaches such a predicate to the
%% same ball under --embed.
lost_nothing(W) :-
    section('a row the store cannot read is kept, and a write over it refused'),
    sh_join([W, ' query "assert(zlib_b(1)), assert(zlib_b(2))" >/dev/null 2>&1'], A0), cocolog_run(A0, _, _),
    sh_join([W, ' query "zigurat_call(''cocolog::assert_clause'', [ziglib_test, zlib_b, int(1), 1000, text(''zlib_b('')]), write(planted), nl"'], A1),
    lines(A1, '^planted$', N1),
    check('a row no clause reads as goes in beside two clauses', N1, 1),
    sh_join([W, ' query "catch(assert(zlib_b(3)), error(F, _), true), write(F), nl"'], A2),
    lines(A2, '^resource_error\\(knowledge_base\\)$', N2),
    check('a write over the predicate raises resource_error(knowledge_base)', N2, 1),
    sh_join([W, ' query "zigurat_call(''cocolog::clauses_of'', [ziglib_test, zlib_b, int(1)], Rows), findall(B, member([_, B], Rows), Bs), msort(Bs, S), write(S), nl"'], A3),
    lines(A3, '^\\[zlib_b\\(,zlib_b\\(1\\),zlib_b\\(2\\)\\]$', N3),
    check('and a second process finds all three rows, the unread one too', N3, 1).

%% A COMMIT AFTER EACH CALL (4.0.5). Through 4.0.4 the setting went to the
%% server, which kept it for the next call alone, and an embedded store said
%% yes and did nothing: of three rows put before a rollback one was there, or
%% none. The knowledge base's own calls must NOT be committed one by one -- a
%% predicate is written back as a delete of its rows and their inserts -- so
%% an assertz a rollback takes back is taken back under the setting too.
each_call(W, Where) :-
    atom_concat('a commit after each call, ', Where, Title), section(Title),
    each_put(ec1, P1), each_put(ec2, P2), each_put(ec3, P3),
    each_query(W, ['zigurat_auto_commit(true), ', P1, ', ', P2, ', ', P3, ', zigurat_rollback']),
    each_keys(W, K1), check('said once, and three calls before a rollback stand', K1, 'ec1 ec2 ec3'),
    each_put(ec4, P4), each_put(ec5, P5),
    each_query(W, ['zigurat_auto_commit(true), ', P4, ', zigurat_auto_commit(false), ', P5, ', zigurat_rollback']),
    each_keys(W, K2), check('until it says false', K2, 'ec1 ec2 ec3 ec4'),
    each_put(ec6, P6),
    each_query(W, ['assertz(zlib_ec(1)), zigurat_auto_commit(true), ', P6, ', assertz(zlib_ec(2)), zigurat_rollback']),
    sh_join([W, ' query "findall(X, zlib_ec(X), L), write(L), nl"'], A3), lines(A3, '^\\[1\\]$', N3),
    check('a clause asserted before a call is committed with it, one after it is not', N3, 1),
    each_query(W, ['zigurat_auto_commit(true), outbox_put(ec7, ec, body), zigurat_rollback']),
    each_keys(W, K4), check('outbox_put/3 stays in the turn''s transaction', K4, 'ec1 ec2 ec3 ec4 ec6'),
    %% an argument that is none is refused before the call is sent: through
    %% 4.0.4 the server went on waiting for it, and read the next verb as one
    each_put(ec8, P8),
    each_query(W, ['zigurat_auto_commit(true), catch(zigurat_call(''cocolog::outbox_put'', [k, f(x)]), error(type_error(zigurat_argument, _), _), true), ', P8]),
    each_keys(W, K5), check('a call refused for its argument leaves the connection good', K5, 'ec1 ec2 ec3 ec4 ec6 ec8'),
    each_forget(W).

%% the tasks of a world each have a session of their own on the connection
each_task(E) :-
    section('and by every task of a world'),
    findall(P, ( member(K, [et1, et2, et3, et4, et5, et6, et7, et8]), each_put(K, P) ), Ps),
    findall(G, ( member(P, Ps), atomic_list_concat(['(yield, ', P, ')'], G) ), Gs),
    atomic_list_concat(Gs, ', ', Go),
    each_query(E, ['zigurat_auto_commit(true), async_run((findall(F, (member(G, [', Go, ']), async(G, F)), Fs), await_all(Fs)))']),
    each_keys(E, K), check('eight tasks'' calls are all there', K, 'et1 et2 et3 et4 et5 et6 et7 et8'),
    each_forget(E).

%% a worker keeps one connection for every machine it runs: the first one's
%% setting is not the second's, whose rollback takes its call back
each_turn(E) :-
    section('and in no machine but the one whose program asked'),
    each_put(eu1, P1), each_put(eu2, P2), each_put(eu3, P3),
    sh_join([E, ' start ea "zigurat_auto_commit(true), ', P1, ', ', P2, '" >/dev/null 2>&1'], S1), cocolog_run(S1, _, _),
    sh_join([E, ' start eb "', P3, ', zigurat_rollback" >/dev/null 2>&1'], S2), cocolog_run(S2, _, _),
    sh_join([E, ' work w1 >/dev/null 2>&1'], W1), cocolog_run(W1, _, _),
    each_keys(E, K1), check('one worker, two machines', K1, 'eu1 eu2'),
    each_forget(E).

each_put(K, P) :-
    sh_join(['zigurat_kb(', K, 'B), zigurat_call(''cocolog::outbox_put'', [', K, 'B, ', K, ', ec, text(body), ''-''], [_])'], P0),
    each_var(P0, K, P).
%% a clause has one scope, and so has a query: KB1, KB2, ... for the base
each_var(P0, K, P) :-
    atom_concat(K, 'B', V0), atom_concat('B', V0, V),
    atomic_list_concat(Parts, V0, P0), atomic_list_concat(Parts, V, P).

each_query(W, Gs) :-
    append([W, ' query "'|Gs], ['" >/dev/null 2>&1'], L), sh_join(L, A), cocolog_run(A, _, _).

each_keys(W, Keys) :-
    sh_join([W, ' query "zigurat_kb(B), zigurat_call(''cocolog::outbox_list'', [B], Rs), findall(K, (member([_, K|_], Rs)), Ks), msort(Ks, S), writeq(answer(S)), nl"'], A),
    cocolog_answer(A, Ans),
    ( Ans = answer(Ks) -> atomic_list_concat(Ks, ' ', Keys) ; Keys = Ans ).

each_forget(W) :-
    each_query(W, ['zigurat_kb(B), zigurat_call(''cocolog::outbox_list'', [B], Rs), forall(member([_, K|_], Rs), zigurat_call(''cocolog::outbox_forget_key'', [B, K]))']).

ddl(W) :-
    section('DDL: the compiler''s gate answers as an error'),
    %% The shipped default is COMPILER/REMOTE_MODE FALSE, and the refusal
    %% must arrive as a catchable error naming the server's reason -- not as
    %% a hang, not as a success. An operator who turned the gate on gets the
    %% compile instead, and then the catch simply never fires; either way the
    %% goal proves, which is what makes this checkable against any server.
    sh_join([W, ' query "catch((zigurat_compile(''SUITE zlib_ddl; CREATE TABLE cocolog::zlib_ddl (id Long NOT NULL); END SUITE;''), write(compiled)), error(cocolog_error(_), _), write(refused)), nl"'], A),
    lines(A, '^(refused|compiled)$', N),
    check('zigurat_compile answers, gate or compile', N, 1).
