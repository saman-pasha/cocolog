%% One query's search shared by several workers through the store (3.79.0).
%%
%% A suspended machine is a row of the store, and a worker that takes it runs
%% a turn and puts it back. This case holds what 3.79.0 added on top of that:
%%
%%   A TURN'S ANSWERS ARE ROWS OF ITS OWN TRANSACTION. `cocolog answers NAME'
%%   reads them from the store, so an answer is there exactly when the turn
%%   that found it committed: a worker killed at any moment loses none and
%%   repeats none (through 3.78.22 a worker killed after its commit and
%%   before it printed lost that turn's answers, 2 runs in 9).
%%
%%   A SPLIT GIVES ONE CHOICE POINT TO A MACHINE OF ITS OWN. `cocolog split
%%   NAME' takes the oldest choice point no pending cut, catch or cleanup can
%%   reach; the pieces cover the search once between them, and their answers
%%   read back in Prolog's order whichever piece found them and whenever.
%%   between/3's and member/2's alternatives go to two pieces, half each.
%%
%%   THE FIRST ERROR ENDS THE QUERY WHERE A SEQUENTIAL RUN ENDS IT. What a
%%   piece found past it in Prolog's order is work a sequential run would
%%   never have done, and is not said.
%%
%%   `work --split' SHARES ONE QUERY AMONG WORKERS: a worker with nothing to
%%   do says so, and a busy one splits its machine for it at a turn's end.
%%
%% And what 3.80.0 added:
%%
%%   `cocolog copy NEW' IS A SNAPSHOT: every clause and declaration of the
%%   knowledge base, in one transaction read at SNAPSHOT, so a write
%%   committed while the copy runs is not in it.
%%
%%   library(distribute) PLACES THE WORK: dist_findall/4 is findall/3 by a
%%   pool, every piece of the query reading one snapshot, the first error
%%   raised; over a server and over an embedded store, where the pool is
%%   `swarm W -', a thread a worker, and waits on no lock it cannot get
%%   (through 3.79.0's procedures a take and a turn deadlocked there for
%%   the engine's ten seconds, three runs in four).
%%
%% Every child has a ceiling, and the database half SKIPs without a server,
%% as the other database cases do.
%%
%%     cocolog -s test/distribute.pl        from the checkout root
:- use_module('test/prelude.pl').
:- use_module(library(distribute)).

main :-
    ( getenv('ZIGURAT_HOST', Host) -> true ; Host = '127.0.0.1' ),
    ( getenv('ZIGURAT_PORT', Port) -> true ; Port = 2160 ),
    sh_join(['--kb distribute_test --host ', Host, ' --tcp ', Port, ' --timeout 10'], Base),
    sh_join([Base, ' list >/dev/null 2>&1'], Probe),
    (   cocolog_run(Probe, _, 0, 20000)
    ->  true
    ;   sh_join(['no Zigurat server at ', Host, ':', Port], Why), skip(Why)
    ),
    scratch(D),
    sh_join([D, '/dist.pl'], Program),
    program(Program),
    sh_join([Base, ' forget >/dev/null 2>&1'], Forget), cocolog_run(Forget, _, _, 20000),
    sh_join([Base, ' consult ', Program, ' >/dev/null 2>&1'], Consult), cocolog_run(Consult, _, _, 20000),
    forall(member(G, [fam, sq, pk, late, gd, killed, pool]), drop(Base, G)),
    answers_rows(Base),
    split_order(Base),
    member_halves(Base),
    error_order(Base),
    cut_refused(Base),
    killed_workers(Base, D),
    pool_split(Base, D),
    embedded(D),
    copy_snapshot(Base, D),
    library_server(Host, Port),
    embedded_pool(D),
    shl(['rm -rf ', D]),
    checks_done.

%% The program every section asks. squares/1 does real work under each of
%% its 24 answers, so a turn of a few dozen inferences stops inside it.
program(File) :-
    fixture(File,
            [ 'parent(tom, bob).', 'parent(tom, liz).', 'parent(bob, ann).',
              'parent(bob, pat).', 'parent(pat, jim).', 'parent(liz, zoe).',
              'ancestor(X, Y) :- parent(X, Y).',
              'ancestor(X, Z) :- parent(X, Y), ancestor(Y, Z).',
              'spin(0) :- !.',
              'spin(K) :- K1 is K - 1, spin(K1).',
              'squares(X-Y) :- between(1, 24, X), spin(200), Y is X * X.',
              'pick(X) :- member(X, [a, b, c, d, e, f, g]), spin(300).',
              'late(X) :- member(X, [1, 2, 3]), ( X == 1 -> spin(300), throw(late) ; true ).',
              'guarded(Y) :- ( between(1, 400, X), X >= 400 -> Y = X ; Y = none ).',
              'limit(5).',
              'small(X) :- limit(L), between(1, 9, X), X =< L, spin(300).',
              ':- dynamic(queue/1).',
              'odd(\'A b\', "it\'s", [1, 2|T], T).',
              %% a library's name the program defines for itself (4.0.0),
              %% beside a library predicate that calls the library's
              'select(a, b, mine).',
              'perm(P, S) :- permutation([1, 2, 3], P), select(a, b, S).',
              %% strings, integers past 60 bits and rationals, on the heap of
              %% the query and in the clauses its open call reads (4.0.0)
              ':- set_prolog_flag(double_quotes, string).',
              'tab("a b", 1152921504606846976, 1r3).',
              'tab("", 1152921504606846977, 2r3).',
              'tab("c\\nd", 1152921504606846978, 4r3).',
              'tabs(S, B, Q, S1, B1, Q1) :- S = "x \\"y\\"", spin(4), B is 2305843009213693952 + 1, Q is 5r7 + 1, tab(S1, B1, Q1), spin(4).'
            ]).

drop(Base, G) :-
    sh_join([Base, ' drop ', G, ' >/dev/null 2>&1'], Drop), cocolog_run(Drop, _, _, 20000).

%% `cocolog answers NAME': its numbered lines' texts, in order, and its last
%% line
answers_of(Base, G, Texts, Last) :-
    sh_join([Base, ' answers ', G, ' 2>&1'], Cmd),
    cocolog_run(Cmd, Out, _, 60000),
    atom_codes(Out, Cs),
    codes_lines(Cs, Ls),
    findall(T, ( member(L, Ls), atom_codes(A, L),
                 re_match('^  [0-9]+\\. ', A),
                 re_replace_atom('^  [0-9]+\\. ', '', A, T) ), Texts),
    (   last(Ls, LastCs) -> atom_codes(Last, LastCs) ; Last = '' ).

%% the 24 answers of squares/1, in Prolog's order
squares_want(Want) :-
    findall(A, ( between(1, 24, X), Y is X * X, format(atom(A), "squares(~w-~w)", [X, Y]) ), Want).

%% a child under `timeout SECS', which cocolog_run/4 cannot put in front of
%% the binary: its output and its exit status
timed(Secs, Args, Out, Rc) :-
    cocolog(C),
    sh_join(['timeout ', Secs, ' ', C, ' ', Args], Cmd),
    Ms is Secs * 1000 + 10000,
    shell(Cmd, Out, Rc, Ms).

%% runs `work' with no machine named until no machine of the knowledge base
%% is left suspended -- a pool of one
work_all(Base, Steps) :-
    sh_join([Base, ' --steps ', Steps, ' --answers 0 work W >/dev/null 2>&1'], Args),
    timed(120, Args, _, _).

%% ---- a turn's answers are rows of its transaction --------------------------

answers_rows(Base) :-
    section('a turn\'s answers are rows of its own transaction'),
    sh_join([Base, ' start fam "ancestor(tom,X)" 2>&1'], Start), cocolog_run(Start, S1, _, 20000),
    check('start says it started', S1, 'started \'fam\''),
    sh_join([Base, ' --steps 3 --answers 0 work A fam >/dev/null 2>&1'], Work),
    timed(60, Work, _, _),
    answers_of(Base, fam, Texts1, Last1),
    check('the answers read back from the store, in order', Texts1,
          ['ancestor(tom,bob)', 'ancestor(tom,liz)', 'ancestor(tom,ann)',
           'ancestor(tom,pat)', 'ancestor(tom,jim)', 'ancestor(tom,zoe)']),
    check('and the query is done', Last1, 'fam: 6 answer(s), finished'),
    %% `start' again under the name forgets the last run's answers
    cocolog_run(Start, _, _, 20000),
    answers_of(Base, fam, Texts2, _),
    check('a query started again starts with none', Texts2, []),
    drop(Base, fam),
    sh_join([Base, ' start "a#b" true 2>&1'], Hash), cocolog_run(Hash, H3, R3, 20000),
    check('a name holding # starts nothing', R3, 1),
    has('and says why', 'may not hold \'#\'', H3).

%% ---- a split covers the search once, in Prolog's order ---------------------

split_order(Base) :-
    section('a split covers the search once, in Prolog\'s order'),
    sh_join([Base, ' start sq "squares(P)" >/dev/null 2>&1'], Start), cocolog_run(Start, _, _, 20000),
    sh_join([Base, ' --steps 1300 --answers 0 step sq >/dev/null 2>&1'], Step), cocolog_run(Step, _, _, 20000),
    sh_join([Base, ' split sq 2>&1'], Split),
    cocolog_run(Split, S1, R1, 20000),
    check('split names the pieces it made', R1, 0),
    has('pieces of the query', 'split \'sq\'; \'sq#', S1),
    %% between/3's alternatives after the answer it is at go to two pieces
    halves(S1, sq, Halves1),
    (   Halves1 = K1-M1, M1 - K1 >= 0, M1 - K1 =< 1, K1 + M1 > 2
    ->  Even1 = halves
    ;   Even1 = Halves1
    ),
    check('between/3\'s alternatives go to two pieces, half each', Even1, halves),
    %% the piece that took the first half runs a while and is split in its
    %% turn, and so is the piece that took the first half of that: three
    %% splits deep before anything finishes
    split_on(Base, S1, 2, S3),
    has('a piece splits again, and its piece too', 'takes the first', S3),
    work_all(Base, 500),
    squares_want(Want),
    answers_of(Base, sq, Texts, Last),
    check('every answer once, in Prolog\'s order', Texts, Want),
    check('the query done when its pieces are', Last, 'sq: 24 answer(s), finished'),
    drop(Base, sq).

%% the two counts a divided split's output S says, as K-M: `'G#1' takes the
%% first K of a choice point's alternatives, 'G#2' the other M'
halves(S, G, Halves) :-
    format(atom(Re), "~w#[0-9]+' takes the first [0-9]+ of a choice point's alternatives, '~w#[0-9]+' the other [0-9]+", [G, G]),
    (   re_first_atom(Re, S, Said),
        re_first_atom('first [0-9]+', Said, F), sub_atom(F, 6, _, 0, KA), atom_number(KA, K),
        re_first_atom('other [0-9]+', Said, O), sub_atom(O, 6, _, 0, MA), atom_number(MA, M)
    ->  Halves = K-M
    ;   Halves = none
    ).

%% N times: the piece the last split's output S0 names first -- the one that
%% `takes the first' half, not the one split -- runs into its second answer
%% and is split; S the last split's output. Each answer is some 400
%% inferences, and halves shrink fast: at its third answer the piece three
%% deep holds its last alternative, and nothing is left to split
split_on(_, S, 0, S) :- !.
split_on(Base, S0, N, S) :-
    re_first_atom('sq#[0-9]+\' takes', S0, Taker),
    sub_atom(Taker, 0, _, 7, Piece),
    sh_join([Base, ' --steps 500 --answers 0 step ', Piece, ' >/dev/null 2>&1'], Step),
    cocolog_run(Step, _, _, 20000),
    sh_join([Base, ' split ', Piece, ' 2>&1'], Split),
    cocolog_run(Split, S1, R1, 20000),
    format(atom(Label), "a piece the split before made splits in its turn (~w to go)", [N]),
    check(Label, R1, 0),
    N1 is N - 1,
    split_on(Base, S1, N1, S).

%% ---- member/2's alternatives go to two pieces -----------------------------

member_halves(Base) :-
    section('member/2\'s alternatives go to two pieces, half each'),
    sh_join([Base, ' start pk "pick(X)" >/dev/null 2>&1'], Start), cocolog_run(Start, _, _, 20000),
    sh_join([Base, ' --steps 200 --answers 0 step pk >/dev/null 2>&1'], Step), cocolog_run(Step, _, _, 20000),
    sh_join([Base, ' split pk 2>&1'], Split), cocolog_run(Split, S1, R1, 20000),
    check('member/2\'s choice point splits', R1, 0),
    halves(S1, pk, Halves),
    check('its six alternatives after the first answer, three each', Halves, 3-3),
    work_all(Base, 500),
    answers_of(Base, pk, Texts, Last),
    check('every answer once, in Prolog\'s order', Texts,
          ['pick(a)', 'pick(b)', 'pick(c)', 'pick(d)', 'pick(e)', 'pick(f)', 'pick(g)']),
    check('the query done', Last, 'pk: 7 answer(s), finished'),
    drop(Base, pk).

%% ---- the first error ends the query where a sequential run ends it ---------

error_order(Base) :-
    section('the first error ends the query where a sequential run ends it'),
    %% late/1 throws under its first answer, after a while: a sequential run
    %% says the error and nothing else. Split while the error is still ahead,
    %% the two pieces that take member/2's other two answers find them --
    %% which a sequential run never reaches, so they are not said
    sh_join([Base, ' start late "late(X)" >/dev/null 2>&1'], Start), cocolog_run(Start, _, _, 20000),
    sh_join([Base, ' --steps 200 --answers 0 step late >/dev/null 2>&1'], Step), cocolog_run(Step, _, _, 20000),
    sh_join([Base, ' split late 2>&1'], Split), cocolog_run(Split, _, R1, 20000),
    check('the choice point under the error is split off', R1, 0),
    work_all(Base, 500),
    answers_of(Base, late, Texts, Last),
    check('no answer past the error is said', Texts, []),
    check('the error is the end', Last, 'late: 0 answer(s), then an error: a sequential run ends there'),
    drop(Base, late).

%% ---- a choice point a pending cut may take is not split --------------------

cut_refused(Base) :-
    section('a choice point a pending cut may take is not split'),
    %% the only choice point is between/3's, inside an if-then-else's
    %% condition: its `->' cuts it away at the condition's first success
    sh_join([Base, ' start gd "guarded(Y)" >/dev/null 2>&1'], Start), cocolog_run(Start, _, _, 20000),
    sh_join([Base, ' --steps 40 --answers 0 step gd >/dev/null 2>&1'], Step), cocolog_run(Step, _, _, 20000),
    sh_join([Base, ' split gd 2>&1'], Split), cocolog_run(Split, S1, R1, 20000),
    check('split refuses', R1, 1),
    has('and says why', 'has no choice point a split may take', S1),
    work_all(Base, 5000),
    answers_of(Base, gd, Texts, Last),
    check('the query is the one it was', Texts-Last, ['guarded(400)']-'gd: 1 answer(s), finished'),
    drop(Base, gd).

%% ---- a worker killed mid-run loses no answer and repeats none -------------

killed_workers(Base, D) :-
    section('a worker killed at any moment loses no answer and repeats none'),
    sh_join([Base, ' start killed "squares(P)" >/dev/null 2>&1'], Start), cocolog_run(Start, _, _, 20000),
    %% each worker is killed -9 a while into its run, at a different moment
    %% each time: mid-turn, its turn is rolled back; after a commit, its
    %% answers are in the store already
    forall(member(Ms-K, [150-1, 260-2, 90-3, 330-4]),
           ( sh_join([D, '/killed', K, '.log'], Log),
             cocolog(C),
             sh_join([C, ' ', Base, ' --steps 40 --answers 0 work K', K, ' killed > ', Log, ' 2>&1'], Cmd),
             spawn(Cmd, Pid),
             proc_sleep(Ms),
             ( proc_kill(Pid, 9) -> true ; true ),
             ( proc_wait(Pid, 5000, _) -> true ; true ) )),
    work_all(Base, 500),
    squares_want(Want),
    answers_of(Base, killed, Texts, Last),
    check('every answer once, in order, whoever died', Texts, Want),
    check('and the query done', Last, 'killed: 24 answer(s), finished'),
    drop(Base, killed).

%% ---- work --split shares one query among workers --------------------------

pool_split(Base, D) :-
    section('work --split shares one query among workers'),
    sh_join([Base, ' start pool "squares(P)" >/dev/null 2>&1'], Start), cocolog_run(Start, _, _, 20000),
    findall(W-Pid, ( member(W, [p1, p2, p3]),
                     cocolog(C),
                     sh_join(['timeout 120 ', C, ' ', Base, ' --split --steps 150 --answers 0 work ', W,
                              ' > ', D, '/', W, '.log 2>&1'], Cmd),
                     spawn(Cmd, Pid) ), Workers),
    forall(member(_-Pid, Workers), ( proc_wait(Pid, 130000, _) -> true ; proc_stop(Pid) )),
    squares_want(Want),
    answers_of(Base, pool, Texts, Last),
    check('every answer once, in Prolog\'s order', Texts, Want),
    check('the query done', Last, 'pool: 24 answer(s), finished'),
    findall(W, ( member(W-_, Workers), log_has(D, W, 'took \'pool') ), Took),
    length(Took, NTook),
    ( NTook >= 2 -> Shared = shared ; Shared = NTook ),
    check('more than one worker took a turn', Shared, shared),
    findall(W, ( member(W-_, Workers), log_has(D, W, ': split; ') ), Split),
    ( Split == [] -> Splits = none ; Splits = some ),
    check('a busy worker split its machine for the others', Splits, some),
    sh_join([Base, ' list 2>/dev/null | grep -cE \'^  pool\' || true'], Count),
    cocolog_run(Count, Left, _, 20000),
    check('and no piece is left', Left, '0'),
    drop(Base, pool).

log_has(D, W, Needle) :-
    sh_join([D, '/', W, '.log'], Log),
    exists_file(Log),
    read_file_to_codes(Log, Cs), atom_codes(A, Cs),
    sub_atom(A, _, _, _, Needle), !.

%% ---- the same, embedded ----------------------------------------------------

embedded(D) :-
    section('the same through an embedded store'),
    sh_join(['--embed ', D, '/store'], E),
    sh_join([D, '/dist.pl'], Program),
    sh_join([E, ' consult ', Program, ' >/dev/null 2>&1'], Consult), cocolog_run(Consult, _, _, 30000),
    sh_join([E, ' start sq "squares(P)" >/dev/null 2>&1'], Start), cocolog_run(Start, _, _, 30000),
    sh_join([E, ' --steps 1300 --answers 0 step sq >/dev/null 2>&1'], Step), cocolog_run(Step, _, _, 30000),
    sh_join([E, ' split sq 2>&1'], Split), cocolog_run(Split, S1, R1, 30000),
    check('an embedded machine splits', R1, 0),
    has('into pieces of the query', 'takes the first', S1),
    work_all(E, 500),
    squares_want(Want),
    answers_of(E, sq, Texts, Last),
    check('every answer once, in Prolog\'s order', Texts, Want),
    check('the query done', Last, 'sq: 24 answer(s), finished'),
    %% A QUERY STOPPED EVERY FEW INFERENCES ANSWERS WHAT ONE NEVER STOPPED
    %% DOES (4.0.0), its strings, big integers and rationals what they were.
    %% Through 3.93.3 a stop with a string on the heap ended the next turn in
    %% a segmentation fault, and the numbers came back as others: an open
    %% call's clauses, read as its frame was put back, took their entries
    sh_join([E, ' start tb "tabs(S, B, Q, S1, B1, Q1)" >/dev/null 2>&1'], Start3), cocolog_run(Start3, _, _, 30000),
    work_all(E, 5),
    answers_of(E, tb, Texts3, Last3),
    check('strings, big integers and rationals are what they were', Texts3,
          ['tabs("x \\"y\\"",2305843009213693953,12r7,"a b",1152921504606846976,1r3)',
           'tabs("x \\"y\\"",2305843009213693953,12r7,"",1152921504606846977,2r3)',
           'tabs("x \\"y\\"",2305843009213693953,12r7,"c\\nd",1152921504606846978,4r3)']),
    check('and that query done', Last3, 'tb: 3 answer(s), finished'),
    %% the program's own select/3 stays the program's and permutation/2 goes
    %% on calling the library's, in every turn's process
    sh_join([E, ' start pm "perm(P, S)" >/dev/null 2>&1'], Start4), cocolog_run(Start4, _, _, 30000),
    work_all(E, 7),
    answers_of(E, pm, Texts4, Last4),
    check('a library\'s name the program defined, across turns', Texts4,
          ['perm([1,2,3],mine)', 'perm([1,3,2],mine)', 'perm([2,1,3],mine)',
           'perm([2,3,1],mine)', 'perm([3,1,2],mine)', 'perm([3,2,1],mine)']),
    check('and that query done too', Last4, 'pm: 6 answer(s), finished').

%% ---- a copy is one moment of the knowledge base -----------------------------

copy_snapshot(Base, D) :-
    section('cocolog copy is a snapshot of the knowledge base'),
    sh_join([Base, ' --kb distribute_copy query "assertz(stale(1))" >/dev/null 2>&1'], Stale),
    cocolog_run(Stale, _, _, 20000),
    sh_join([Base, ' copy distribute_copy 2>&1'], Copy), cocolog_run(Copy, C1, R1, 60000),
    check('copy copies', R1, 0),
    has('and says what', 'clause(s) of', C1),
    sh_join([Base, ' --kb distribute_copy query "findall(X, ancestor(tom, X), L), length(L, N), write(n(N)), nl" 2>&1'], Q2),
    cocolog_run(Q2, O2, _, 20000),
    has('the copy answers as the original', 'n(6)', O2),
    sh_join([Base, ' --kb distribute_copy query "catch(stale(_), error(E, _), (write(e(E)), nl))" 2>&1'], Q3),
    cocolog_run(Q3, O3, _, 20000),
    has('what the copy held before is gone', 'e(existence_error(procedure,stale/1))', O3),
    sh_join([Base, ' --kb distribute_copy query "catch((queue(_) -> true ; write(empty), nl), error(E, _), (write(e(E)), nl))" 2>&1'], Q4),
    cocolog_run(Q4, O4, _, 20000),
    has('a declaration is copied: a dynamic predicate with no clause fails', 'empty', O4),
    sh_join([Base, ' copy distribute_test 2>&1'], Self), cocolog_run(Self, S5, R5, 20000),
    check('a copy into itself is refused', R5, 1),
    has('and says why', 'other than', S5),
    %% A WRITE COMMITTED WHILE THE COPY RUNS IS NOT IN IT. 400 predicates of
    %% 50 clauses, the copy taking them in name order, so p0400 last; the
    %% writer replaces p0400 at once. Read at READ COMMITTED (the arm, 3.80.0)
    %% the copy took the writer's p0400 beside the other 399 as they were
    sh_join([D, '/many.pl'], Many),
    findall(L, ( between(1, 400, P), between(1, 50, I),
                 N is 10000 + P, atom_number(NA, N), sub_atom(NA, 1, 4, 0, Pad),
                 format(atom(L), "p~w(~d, old).", [Pad, I]) ), Ls),
    fixture(Many, Ls),
    sh_join([Base, ' --kb distribute_many forget >/dev/null 2>&1'], F6), cocolog_run(F6, _, _, 20000),
    sh_join([Base, ' --kb distribute_many consult ', Many, ' >/dev/null 2>&1'], C6), cocolog_run(C6, _, _, 60000),
    cocolog(Bin),
    sh_join([Bin, ' ', Base, ' --kb distribute_many copy distribute_manyc > ', D, '/copy.out 2>&1'], CopyCmd),
    spawn(CopyCmd, Pid),
    sh_join([Base, ' --kb distribute_many query "retractall(p0400(_, _)), assertz(p0400(1, new))" >/dev/null 2>&1'], W6),
    cocolog_run(W6, _, _, 20000),
    ( proc_wait(Pid, 60000, _) -> true ; proc_stop(Pid) ),
    sh_join([Base, ' --kb distribute_manyc query "p0400(I, V), write(v(I, V)), nl" 2>&1'], Q6),
    cocolog_run(Q6, O6, _, 20000),
    has('the copy holds p0400 as the copy found it begun', 'v(1,old)', O6),
    sh_join([Base, ' --kb distribute_many query "p0400(I, V), write(v(I, V)), nl" 2>&1'], Q7),
    cocolog_run(Q7, O7, _, 20000),
    has('where the original holds the write', 'v(1,new)', O7),
    forall(member(K, [distribute_copy, distribute_many, distribute_manyc]),
           ( sh_join([Base, ' --kb ', K, ' forget >/dev/null 2>&1'], FK), cocolog_run(FK, _, _, 20000) )).

%% ---- library(distribute) over the server ------------------------------------

library_server(Host, Port) :-
    section('library(distribute): findall/3 by a pool, over the server'),
    O = [host(Host), port(Port), kb(distribute_test), workers(3), steps(150), timeout(120)],
    dist_findall(X-Y, squares(X-Y), L1, O),
    findall(A-B, ( between(1, 24, A), B is A * A ), Want),
    check('every answer once, in Prolog\'s order', L1, Want),
    dist_findall(odd(P, S, T, U), odd(P, S, T, U), L2, O),
    ( L2 = [odd(P2, S2, T2, U2)], T2 == [1, 2|U2] -> Shared = shared ; Shared = L2 ),
    check('an answer comes back as the term it was', P2-S2-Shared, 'A b'-"it's"-shared),
    %% a string in the query and in its answers (4.0.0; a list of codes
    %% through 3.93.3)
    atom_string('a "q" string', Str),
    dist_findall(V-Z, ( V = Str, string(V), member(Z, [Str, "codes"]) ), LS, O),
    ( LS = [V1-Z1, _-Z2], string(V1), V1 == Str, string(Z1), Z1 == Str, Z2 == "codes" -> Strings = strings ; Strings = LS ),
    check('a string in the query and in an answer is one', Strings, strings),
    %% THE SNAPSHOT: started at limit(5), the knowledge base changed under it
    dist_start(lib_q, small(_), O),
    ( dist_query((retract(limit(_)), assertz(limit(9))), O) -> Changed = yes ; Changed = no ),
    check('the knowledge base changes under the query', Changed, yes),
    dist_run(lib_q, O),
    dist_answers(lib_q, A3, E3, O),
    check('every piece read the snapshot the query began with', A3,
          [small(1), small(2), small(3), small(4), small(5)]),
    check('and the query is finished', E3, finished),
    dist_drop(lib_q, O),
    dist_query_kb(lib_q, O, QKB),
    sh_join([' --host ', Host, ' --tcp ', Port, ' --timeout 10 --kb \'', QKB, '\' query "catch(limit(X), error(E, _), (write(e(E)), nl))" 2>&1'], Q4),
    cocolog_run(Q4, O4, _, 20000),
    has('the snapshot went with the query', 'e(existence_error(procedure,limit/1))', O4),
    dist_findall(X5, small(X5), L5, [snapshot(false)|O]),
    check('without a snapshot, the knowledge base as it stands', L5, [1, 2, 3, 4, 5, 6, 7, 8, 9]),
    ( dist_query((retract(limit(_)), assertz(limit(5))), O) -> true ; true ),
    catch(( dist_findall(X6, late(X6), _, O), R6 = none ),
          error(query_error(_, M6), _), R6 = M6),
    ( atom(R6), sub_atom(R6, _, _, _, late) -> E6 = said ; E6 = R6 ),
    check('the first error ends the query, and is raised', E6, said).

%% ---- the pool over an embedded store -----------------------------------------

embedded_pool(D) :-
    section('a pool over an embedded store: a thread a worker'),
    sh_join([D, '/pool'], P),
    sh_join(['--embed ', P, '/store --kb pool'], E),
    shl(['mkdir -p ', P, '/logs']),
    sh_join([D, '/dist.pl'], Program),
    sh_join([E, ' consult ', Program, ' >/dev/null 2>&1'], Consult), cocolog_run(Consult, _, _, 30000),
    sh_join([E, ' start sq "squares(P)" >/dev/null 2>&1'], Start), cocolog_run(Start, _, _, 30000),
    sh_join([E, ' --split --steps 150 --answers 0 --out ', P, '/logs swarm p1 - p2 - p3 - 2>&1'], Swarm),
    cocolog_run(Swarm, S1, R1, 120000),
    check('three pool workers, threads of one process, finish', R1, 0),
    ( sub_atom(S1, _, _, _, 'lock wait') -> Waits = S1 ; Waits = none ),
    check('and none waits on a lock it cannot get', Waits, none),
    findall(W, ( member(W, [p1, p2, p3]), sh_join([P, '/logs'], LD), log_has(LD, W, ': took ') ), Took),
    length(Took, NTook),
    ( NTook >= 2 -> Shared = shared ; Shared = NTook ),
    check('the work is shared', Shared, shared),
    squares_want(Want),
    answers_of(E, sq, Texts, Last),
    check('every answer once, in Prolog\'s order', Texts, Want),
    check('the query done', Last, 'sq: 24 answer(s), finished'),
    sh_join([P, '/store'], Store),
    O = [embed(Store), workers(3), steps(150), kb(pool)],
    dist_findall(X-Y, squares(X-Y), L2, O),
    findall(A-B, ( between(1, 24, A), B is A * A ), Want2),
    check('dist_findall/4 over the embedded store', L2, Want2).
