%% A knowledge base whole, carried from one store to another (3.81.0).
%%
%%   `cocolog dump FILE' WRITES A KNOWLEDGE BASE WHOLE as it stood at one
%%   moment -- its clauses and declarations, its suspended machines chunk
%%   for chunk, its queries' answer rows and its tensors -- and `cocolog
%%   restore FILE' makes a knowledge base that state, in one transaction.
%%   The file is canonical: a store restored from it dumps the same bytes,
%%   through an embedded store and a server alike, and a query restored
%%   part way finishes with every answer once, in Prolog's order.
%%
%%   A FILE CUT SHORT OR CHANGED IS REFUSED BEFORE ANYTHING IS WRITTEN: the
%%   knowledge base restored into dumps the same bytes after as before.
%%
%%   A MACHINE'S NAME IS THE STORE'S: a restore refuses one another
%%   knowledge base holds rather than put it over, and a piece a split
%%   draws passes by a name a restore brought (through 3.80.0 a split
%%   would have drawn it, and `machine_open' put the new piece over the
%%   restored one: its search, and its answers, gone).
%%
%%   library(replicate): rep_sync/3,4, rep_same/2, rep_follow/3 -- and the
%%   failover the feedback asked to see: a server's query worked by a pool,
%%   followed into an embedded replica, its workers and its follower
%%   killed -9 at once, its knowledge base lost, finishes on the replica
%%   with every answer once, in Prolog's order.
%%
%% Every child has a ceiling; the server's section SKIPs, indented, without
%% a server.
%%
%%     cocolog -s test/replicate.pl        from the checkout root
:- use_module('test/prelude.pl').
:- use_module(library(replicate)).

main :-
    scratch(D),
    sh_join([D, '/rep.pl'], Program),
    program(Program),
    round_trip(D),
    refusals(D),
    collision(D),
    pieces(D),
    tensors(D),
    library_embedded(D),
    server_failover(D),
    shl(['rm -rf ', D]),
    checks_done.

%% squares/1 does a little work under each of its 24 answers, so a turn of
%% some hundreds of inferences stops inside it; the rest are clauses whose
%% text a dump must carry as it is
program(File) :-
    fixture(File,
            [ 'spin(0) :- !.',
              'spin(K) :- K1 is K - 1, spin(K1).',
              'squares(X-Y) :- between(1, 24, X), spin(200), Y is X * X.',
              'slow(X-Y) :- between(1, 24, X), spin(6000), Y is X * X.',
              ':- dynamic(queue/1).',
              ':- dynamic(empty/2).',
              'queue(\'line one\\nline two\').',
              'odd(\'A b\', "it\'s", [1, 2|T], T, \'dár ∀\').'
            ]).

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

%% `work' with no machine named, until none of the knowledge base is left
work_all(Base) :-
    cocolog(C),
    sh_join(['timeout 120 ', C, ' ', Base, ' --steps 500 --answers 0 work W >/dev/null 2>&1'], Cmd),
    shell(Cmd, _, _, 130000).

%% a store's dump into FILE, its summary line the text
dump_to(Base, File, Out) :-
    sh_join([Base, ' dump \'', File, '\' 2>&1'], Cmd),
    cocolog_run(Cmd, Out, _, 60000).

same_bytes(F1, F2, Same) :-
    sh_join(['cmp -s \'', F1, '\' \'', F2, '\''], Cmd),
    shell(Cmd, _, Exit),
    ( Exit == 0 -> Same = same ; Same = different ).

%% ---- dump and restore ------------------------------------------------------------

round_trip(D) :-
    section('dump writes a knowledge base whole, and restore makes another that state'),
    sh_join(['--embed ', D, '/a'], A),
    sh_join(['--embed ', D, '/b'], B),
    sh_join([D, '/rep.pl'], Program),
    sh_join([A, ' consult ', Program, ' >/dev/null 2>&1'], Consult), cocolog_run(Consult, _, _, 30000),
    sh_join([A, ' start sq "squares(P)" >/dev/null 2>&1'], Start), cocolog_run(Start, _, _, 30000),
    sh_join([A, ' --steps 1300 --answers 0 step sq >/dev/null 2>&1'], Step), cocolog_run(Step, _, _, 30000),
    sh_join([A, ' split sq 2>&1'], Split), cocolog_run(Split, S0, R0, 30000),
    check('a query part way through, split in pieces', R0, 0),
    has('  its pieces named', '\'sq#1\' takes', S0),
    sh_join([D, '/a1.dump'], F1),
    dump_to(A, F1, O1),
    %% THE CHUNKS ARE A FACT ABOUT THE START, NOT THE QUERY: a frozen machine
    %% carries its atom and functor tables, every name the start interns, and
    %% the preloaded libraries' paths. 3.82.2 to 3.89.0 added 34 atoms and 31
    %% functors at start, and each of the three machines went from some 41 800
    %% bytes (11 chunks of 4000) to some 44 400 (12), its heap and every other
    %% section the same; a checkout's path moves it some 20 bytes a character
    has('dump says what it carried',
        %% the program's six, and since 4.0.0 what its file defined, a
        %% predicate of five facts (`$defs:...')
        ': 7 predicate(s), 11 clause(s), 2 declaration(s), 3 machine(s), 36 chunk(s), 3 answer row(s), 0 tensor piece(s), 0 outbox row(s)', O1),
    sh_join([B, ' restore \'', F1, '\' 2>&1'], Restore), cocolog_run(Restore, O2, R2, 30000),
    check('restore exits 0', R2, 0),
    rep_counts(O1, "dumped ", C1),
    rep_counts(O2, "restored ", C2),
    check('restore wrote what dump read', C2, C1),
    sh_join([D, '/b1.dump'], F2),
    dump_to(B, F2, _),
    same_bytes(F1, F2, S12),
    check('the restored store dumps the same bytes', S12, same),
    %% a second dump of a store nothing wrote to is the same bytes
    sh_join([D, '/a1b.dump'], F1b),
    dump_to(A, F1b, _),
    same_bytes(F1, F1b, S11),
    check('a dump is a function of the state', S11, same),
    %% standard output and standard input
    sh_join([D, '/a2.dump'], F3),
    sh_join([A, ' dump - > \'', F3, '\' 2>/dev/null'], Dump3), cocolog_run(Dump3, _, R3, 30000),
    check('dump - writes standard output', R3, 0),
    same_bytes(F1, F3, S13),
    check('  the same bytes', S13, same),
    sh_join(['--embed ', D, '/c restore - < \'', F1, '\' 2>&1'], Restore4), cocolog_run(Restore4, O4, R4, 30000),
    check('restore - reads standard input', R4, 0),
    has('  and says so', 'restored standard input into \'main\'', O4),
    %% the clauses as they were, and the declarations
    Q = ' query "queue(Q), writeq(Q), nl, odd(P, S, L, T, U), writeq(odd(P, S, L, T, U)), nl, ( catch(empty(_, _), error(E, _), (writeq(E), nl)) -> true ; write(no_clauses), nl )" 2>&1',
    sh_join([A, Q], QA), cocolog_run(QA, OA, _, 30000),
    sh_join([B, Q], QB), cocolog_run(QB, OB, _, 30000),
    has('the program answers in the primary', 'line one', OA),
    check('and the same in the restored store', OB, OA),
    has('a dynamic declaration with no clause is carried', no_clauses, OB),
    %% the query restored part way finishes there
    work_all(B),
    want(squares, Want),
    answers_of(B, sq, Texts, Last),
    check('the restored query finishes: every answer once, in Prolog\'s order', Texts, Want),
    check('  and it is done', Last, 'sq: 24 answer(s), finished').

refusals(D) :-
    section('a dump cut short or changed is refused, and nothing is written'),
    sh_join(['--embed ', D, '/b'], B),
    sh_join([D, '/a1.dump'], F1),
    sh_join([D, '/before.dump'], Before),
    dump_to(B, Before, _),
    read_file_to_codes(F1, Cs),
    length(Cs, N),
    Half is N // 2,
    length(Front, Half), append(Front, _, Cs),
    refused(B, D, 'cut short in the middle', Front, 'cut short or damaged'),
    %% the last line gone: everything to the newline before it
    reverse(Cs, [10|RevInit]),
    once(append(_, [10|RevBody], RevInit)),
    reverse([10|RevBody], Body),
    refused(B, D, 'its last line gone', Body, 'cut short'),
    append(Pre, Rest0, Cs), append("line one", Rest, Rest0), !,
    append(Pre, "line ONE", P1), append(P1, Rest, Changed),
    refused(B, D, 'one character changed', Changed, 'damaged: its last line'),
    append(Cs, "x\n", Extra),
    refused(B, D, 'something after its last line', Extra, 'follows its last line'),
    %% a place is `r' and a digit a split, one character a component: text
    %% order is the search tree's only so, and a row with any other place
    %% is refused before the hash is asked
    append(Pre2, Rest2, Cs), append("\nr\nsquares(1-1)", After2, Rest2), !,
    append(Pre2, "\nx\nsquares(1-1)", P2), append(P2, After2, NoPlace),
    refused(B, D, 'an answer row whose place is no region', NoPlace, 'a place that is no region of a search'),
    refused(B, D, 'no dump at all', "hello\n", 'no cocolog dump'),
    refused(B, D, 'an empty file', [], 'no cocolog dump'),
    sh_join([B, ' restore \'', D, '/no-such.dump\' 2>&1'], Missing), cocolog_run(Missing, OM, RM, 30000),
    check('a file that is not there', RM, 1),
    has('  said', 'cannot read', OM),
    sh_join([D, '/after.dump'], After),
    dump_to(B, After, _),
    same_bytes(Before, After, S),
    check('and the store is as it was, byte for byte', S, same),
    %% a whole file over a knowledge base that holds more -- the finished
    %% query's 24 answer rows -- replaces all of it
    sh_join([B, ' restore \'', F1, '\' >/dev/null 2>&1'], Again), cocolog_run(Again, _, RA, 30000),
    check('a restore over a knowledge base that holds more', RA, 0),
    sh_join([D, '/b2.dump'], F4),
    dump_to(B, F4, _),
    same_bytes(F1, F4, S4),
    check('  replaces all of it, answers and machines', S4, same).

refused(B, D, Label, Codes, Why) :-
    sh_join([D, '/bad.dump'], Bad),
    write_file_from_codes(Bad, Codes),
    sh_join([B, ' restore \'', Bad, '\' 2>&1'], R), cocolog_run(R, O, X, 30000),
    check(Label, X, 1),
    has('  said', Why, O),
    has('  nothing written', 'nothing was written', O).

%% ---- machine names are the store's ------------------------------------------------

collision(D) :-
    section('a machine another knowledge base holds is refused, never put over'),
    sh_join(['--embed ', D, '/c'], C),
    sh_join([D, '/a1.dump'], F1),
    sh_join([D, '/c-before.dump'], Before),
    dump_to(C, Before, _),
    sh_join([C, ' --kb other restore \'', F1, '\' 2>&1'], R), cocolog_run(R, O, X, 30000),
    check('restore refuses it', X, 1),
    has('  naming the machine and its knowledge base', 'machine sq belongs to knowledge base \'main\' in this store', O),
    sh_join([D, '/c-after.dump'], After),
    dump_to(C, After, _),
    same_bytes(Before, After, S),
    check('  and the knowledge base that holds it is as it was', S, same),
    sh_join([C, ' --kb other list 2>&1'], L), cocolog_run(L, OL, _, 30000),
    check('  and the other has nothing', OL, '  no suspended machines in \'other\'').

pieces(D) :-
    section('a piece a split draws passes by a name a restore brought'),
    sh_join(['--embed ', D, '/c'], C),
    machines(C, Before),
    check('the restored pieces, in a store whose own sequence begins at 1', Before, ['sq', 'sq#1', 'sq#2']),
    sh_join([C, ' split \'sq#1\' 2>&1'], Split), cocolog_run(Split, SO, SR, 30000),
    check('a restored piece splits', SR, 0),
    has('  into pieces of names the store did not hold', '\'sq#3\' takes the first 5 of a choice point\'s alternatives, \'sq#4\' the other 5', SO),
    machines(C, After),
    check('  the restored ones kept', After, ['sq', 'sq#1', 'sq#2', 'sq#3', 'sq#4']),
    work_all(C),
    want(squares, Want),
    answers_of(C, sq, Texts, Last),
    check('every answer once, in Prolog\'s order', Texts, Want),
    check('  and the query done', Last, 'sq: 24 answer(s), finished').

%% the machines `list' names, sorted
machines(Base, Names) :-
    sh_join([Base, ' list 2>&1'], Cmd), cocolog_run(Cmd, Out, _, 30000),
    atom_codes(Out, Cs), codes_lines(Cs, Ls),
    findall(N, ( member(L, Ls), atom_codes(A, L),
                 atomic_list_concat(Ws, ' ', A), exclude(==(''), Ws, [N, suspended|_]) ), Ns),
    msort(Ns, Names).

%% ---- tensors -------------------------------------------------------------------

tensors(D) :-
    section('a tensor\'s pieces go with it, every bit of every double'),
    sh_join(['--embed ', D, '/t'], T),
    sh_join([T, ' query "zigurat_call(\'cocolog::tensor_put\', [main, w, 0, vec([1.5, -0.0, 0.1, 1.0e-300])]), zigurat_call(\'cocolog::tensor_put\', [main, w, 1, vec([2, -1.0Inf])]), zigurat_call(\'cocolog::tensor_put\', [main, b, 0, vec([])])" 2>&1'], Put),
    cocolog_run(Put, PO, PR, 30000),
    check('a program writes a tensor\'s pieces, vec/1 a Vector<Double>', PR, 0),
    has('  the goal proved', '1 answer(s).', PO),
    sh_join([D, '/t1.dump'], F1),
    dump_to(T, F1, O1),
    has('dump carries them', ': 0 predicate(s), 0 clause(s), 0 declaration(s), 0 machine(s), 0 chunk(s), 0 answer row(s), 3 tensor piece(s)', O1),
    read_file_to_codes(F1, Cs), atom_codes(Text, Cs),
    has('  each double its bits', 'T 0 4\n3ff800000000000080000000000000003fb999999999999a01a56e1fc2f8f359\n', Text),
    has('  an infinity too', 'T 1 2\n4000000000000000fff0000000000000\n', Text),
    has('  and a piece of none', 'V 1\nb\nT 0 0\n\n', Text),
    sh_join(['--embed ', D, '/t2'], T2),
    sh_join([T2, ' restore \'', F1, '\' 2>&1'], R), cocolog_run(R, _, RR, 30000),
    check('restore writes them', RR, 0),
    sh_join([D, '/t2.dump'], F2),
    dump_to(T2, F2, _),
    same_bytes(F1, F2, S),
    check('  bit for bit', S, same),
    sh_join([D, '/a1.dump'], A1),
    sh_join([T2, ' restore \'', A1, '\' >/dev/null 2>&1'], R3), cocolog_run(R3, _, _, 30000),
    sh_join([D, '/t3.dump'], F3),
    dump_to(T2, F3, _),
    same_bytes(A1, F3, S3),
    check('a restore over them takes them away', S3, same).

%% ---- library(replicate) ----------------------------------------------------------

library_embedded(D) :-
    section('library(replicate) over embedded stores'),
    sh_join([D, '/a'], ADir),
    sh_join([D, '/f'], FDir),
    From = [embed(ADir)],
    To = [embed(FDir)],
    rep_sync(From, To, [dir(D)], Counts),
    check('rep_sync/4 says what it carried', Counts,
          [predicates(7), clauses(11), declarations(2), machines(3), chunks(36),
           answer_rows(3), tensor_pieces(0), outbox_rows(0), carried(whole)]),
    ( rep_same(From, To) -> S1 = same ; S1 = different ),
    check('rep_same/2: the two hold one state', S1, same),
    ( rep_same(From, [embed(FDir), kb(other)]) -> S2 = same ; S2 = different ),
    check('  and not a knowledge base that holds another', S2, different),
    sh_join([D, '/follow.log'], Log),
    rep_follow(From, To, [rounds(3), every(0), log(Log), dir(D)]),
    read_file_to_codes(Log, LCs), codes_lines(LCs, LLs), exclude(==([]), LLs, Ls),
    length(Ls, NL),
    check('rep_follow/3 makes its rounds, a line each', NL, 3),
    rep_follow(From, To, [every(0), until(true), dir(D)]),
    check('  and stops where until/1 holds', done, done),
    catch(( rep_sync(From, [embed(ADir)], []), R3 = none ),
          error(domain_error(another_store, _), _), R3 = refused),
    check('a store is no replica of itself', R3, refused),
    directory_files(D, Fs),
    ( member(F, Fs), sub_atom(F, 0, _, _, 'cocolog-rep-') -> Left = F ; Left = none ),
    check('and no sync leaves its file behind', Left, none).

%% ---- failover ------------------------------------------------------------------

server_failover(D) :-
    section('a server\'s query, its pool and its follower killed: it finishes on the replica'),
    ( getenv('ZIGURAT_HOST', Host) -> true ; Host = '127.0.0.1' ),
    ( getenv('ZIGURAT_PORT', Port) -> true ; Port = 2160 ),
    sh_join(['--kb replicate_test --host ', Host, ' --tcp ', Port, ' --timeout 10'], Base),
    sh_join([Base, ' list >/dev/null 2>&1'], Probe),
    (   cocolog_run(Probe, _, 0, 20000)
    ->  failover(D, Base, Host, Port)
    ;   format("  SKIP: no Zigurat server at ~w:~w~n", [Host, Port])
    ).

failover(D, Base, Host, Port) :-
    sh_join([D, '/rep.pl'], Program),
    sh_join([Base, ' drop sv >/dev/null 2>&1'], Drop0), cocolog_run(Drop0, _, _, 20000),
    sh_join([Base, ' forget >/dev/null 2>&1'], Forget0), cocolog_run(Forget0, _, _, 20000),
    sh_join([Base, ' consult ', Program, ' >/dev/null 2>&1'], Consult), cocolog_run(Consult, _, _, 20000),
    sh_join([Base, ' start sv "slow(P)" >/dev/null 2>&1'], Start), cocolog_run(Start, _, _, 20000),
    %% the primary's pool: three `work --split' processes
    cocolog(C),
    findall(Pid, ( member(W, [w1, w2, w3]),
                   sh_join([C, ' ', Base, ' --split --steps 300 --answers 0 work ', W,
                            ' > ', D, '/', W, '.log 2>&1'], Cmd),
                   spawn(Cmd, Pid) ), Workers),
    %% the follower: the server's knowledge base into an embedded replica,
    %% as often as it can
    sh_join([D, '/replica'], RDir),
    sh_join([D, '/follow.pl'], Follower),
    sh_join([D, '/failover.log'], Log),
    format(atom(FollowGoal), "main :- rep_follow([host('~w'), port(~w), kb(replicate_test)], [embed('~w')], [every(0.05), log('~w'), dir('~w')]).",
           [Host, Port, RDir, Log, D]),
    fixture(Follower, [':- use_module(library(replicate)).', FollowGoal]),
    sh_join([C, ' run ', Follower, ' main > ', D, '/follower.out 2>&1'], FCmd),
    spawn(FCmd, FPid),
    %% a sync that found the query part way -- some answers committed, a
    %% machine still at work -- then everything at once, whatever each was
    %% doing: the follower stopped first, so it starts no child, then its
    %% tree killed from the leaves -- a dump or a restore half done -- then
    %% the pool
    ( proc_until(synced_mid(Log), 60000, 20) -> Synced = yes ; Synced = no ),
    check('the follower synced the query part way', Synced, yes),
    ( proc_kill(FPid, 19) -> true ; true ),
    sh_join(['kt() { for c in $(pgrep -P $1); do kt $c; done; kill -9 $1 2>/dev/null; }; kt ', FPid], KillTree),
    shell(KillTree, _, _),
    forall(member(P, Workers), ( proc_kill(P, 9) -> true ; true )),
    forall(member(P2, [FPid|Workers]), ( proc_wait(P2, 5000, _) -> true ; true )),
    last_sync(Log, LastCounts),
    format("   the replica, as the last sync before the kill left it: ~w~n", [LastCounts]),
    ( memberchk(machines(M), LastCounts), M >= 1 -> Work = suspended ; Work = LastCounts ),
    check('  held the query, suspended', Work, suspended),
    ( memberchk(answer_rows(N), LastCounts), N >= 1, N < 24 -> Some = some ; Some = LastCounts ),
    check('  and some of its answers, not all', Some, some),
    %% the primary is lost
    cocolog_run(Drop0, _, _, 20000),
    cocolog_run(Forget0, _, _, 20000),
    %% and a pool finishes the query on the replica: one swarm, a thread a
    %% worker
    Replica = [embed(RDir), snapshot(false), workers(3), steps(3000), timeout(120)],
    dist_run(sv, Replica),
    want(slow, Want),
    sh_join(['--embed ', RDir], R),
    answers_of(R, sv, Texts, Last),
    check('every answer once, in Prolog\'s order, whatever the kill took', Texts, Want),
    check('  and the query done', Last, 'sv: 24 answer(s), finished').

%% the follower's last sync found the query part way: an answer row
%% committed, and a machine still at work
synced_mid(Log) :-
    exists_file(Log),
    last_sync(Log, Counts),
    memberchk(answer_rows(N), Counts), N >= 1,
    memberchk(machines(M), Counts), M >= 1.

%% the counts of the follower's last sync
last_sync(Log, Counts) :-
    read_file_to_codes(Log, Cs),
    codes_lines(Cs, Ls), exclude(==([]), Ls, Lines),
    last(Lines, L),
    append(_, [58, 32|Rest], L), \+ append(_, [58, 32|_], Rest), !,
    atom_codes(A, Rest),
    term_to_atom(Counts, A).
