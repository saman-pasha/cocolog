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
    forall(member(G, [fam, sq, pk, late, gd, killed, pool, two, early, hlt, dl, qu, many, bad, ga, qc, tb, nn, own]), drop(Base, G)),
    answers_rows(Base),
    split_order(Base),
    member_halves(Base),
    error_order(Base),
    other_ends(Base),
    cut_refused(Base),
    clause_halves(Base),
    counted_first(Base, D),
    left_machines(Base, D),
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
              %% what ends a query, and where (4.6.0)
              'two(X) :- member(X, [1, 2, 3]), ( X == 1 -> spin(900), throw(first) ; X == 2 -> throw(second) ; true ).',
              'early(X) :- member(X, [1, 2, 3, 4]), ( X == 2 -> spin(900), throw(at_two) ; spin(100) ).',
              'hlt(X) :- member(X, [1, 2, 3, 4]), ( X == 2 -> spin(900), halt(3) ; spin(20) ).',
              'dol(X) :- member(X, [1, 2, 3]), spin(200), $, true.',
              'qual(X) :- member(X, [1, 2, 3]), spin(200), user:(true, !).',
              'bad(X) :- member(X, [1, 2, 3, 4, 5]), ( X == 1 -> spin(300), throw(late) ; spin(5000) ).',
              'many(X, aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa) :- between(1, 3000, X).',
              %% a fact table, one an argument picks from, and clauses that cut
              'f(1). f(2). f(3). f(4). f(5). f(6). f(7). f(8). f(9). f(10). f(11). f(12).',
              'fact(X) :- f(X), spin(200).',
              'g(a, 1). g(b, 2). g(c, 3). g(a, 4). g(a, 5). g(a, 6). g(a, 7). g(a, 8). g(d, 9). g(e, 10).',
              'ga(Y) :- g(a, Y), spin(200).',
              'pc(1). pc(X) :- spin(50), X = 2. pc(X) :- spin(50), X = 3, !. pc(4). pc(5).',
              'qc(X) :- pc(X), spin(200).',
              'nn(I-X) :- nth0(I, [a, b, c, d, e, f, g, h], X), spin(200).',
              'naps(0) :- !.', 'naps(N) :- sleep(0.2), M is N - 1, naps(M).',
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

%% a query started, run for STEPS inferences and split: split's words and exit
split_at(Base, G, Goal, Steps, Said, Rc) :-
    sh_join([Base, ' start ', G, ' "', Goal, '" >/dev/null 2>&1'], Start), cocolog_run(Start, _, _, 20000),
    sh_join([Base, ' --steps ', Steps, ' --answers 0 step ', G, ' >/dev/null 2>&1'], Step), cocolog_run(Step, _, _, 20000),
    sh_join([Base, ' split ', G, ' 2>&1'], Split), cocolog_run(Split, Said, Rc, 20000).

%% `work' again and again until no machine is left: a turn that ends on the
%% program's error ends its worker too, and through 4.5.0 this section's one
%% worker stopped there, the pieces that hold the other answers never run --
%% so it was green over a query that said them
work_out(Base, Steps) :- work_out(Base, Steps, 12).
work_out(_, _, 0) :- !.
work_out(Base, Steps, N) :-
    work_all(Base, Steps),
    sh_join([Base, ' list 2>/dev/null'], List), cocolog_run(List, Out, _, 20000),
    (   sub_atom(Out, _, _, _, 'no suspended machines') -> true
    ;   M is N - 1, work_out(Base, Steps, M)
    ).

error_order(Base) :-
    section('the first error ends the query where a sequential run ends it'),
    %% late/1 throws under its first answer, after a while: a sequential run
    %% says the error and nothing else. Split while the error is still ahead,
    %% the two pieces that take member/2's other two answers find them --
    %% which a sequential run never reaches, so they are not said (4.6.0:
    %% through 4.5.0 they were, the error filed behind them)
    split_at(Base, late, 'late(X)', 200, _, R1),
    check('the choice point under the error is split off', R1, 0),
    work_out(Base, 500),
    answers_of(Base, late, Texts, Last),
    check('no answer past the error is said', Texts, []),
    check('the error is the end', Last, 'late: 0 answer(s), then an error: a sequential run ends there'),
    drop(Base, late).

%% ---- what else ends a query, and what is past it ---------------------------

other_ends(Base) :-
    section('two errors, a halt, and an answer before the error'),
    split_at(Base, two, 'two(X)', 200, _, _), work_out(Base, 300),
    sh_join([Base, ' answers two 2>&1'], A1), cocolog_run(A1, O1, _, 20000),
    ( sub_atom(O1, _, _, _, 'error: uncaught exception: first') -> R1 = first ; R1 = O1 ),
    check('of two errors in two pieces, the one that is first in Prolog\'s order', R1, first),
    drop(Base, two),
    split_at(Base, early, 'early(X)', 400, _, _), work_out(Base, 300),
    answers_of(Base, early, T2, L2),
    check('an answer before the error is said', T2-L2, ['early(1)']-'early: 1 answer(s), then an error: a sequential run ends there'),
    drop(Base, early),
    split_at(Base, hlt, 'hlt(X)', 150, _, _), work_out(Base, 300),
    answers_of(Base, hlt, T3, L3),
    check('a halt in a piece ends the query as an error does', T3-L3, ['hlt(1)']-'hlt: 1 answer(s), then a halt: a sequential run ends there'),
    drop(Base, hlt),
    %% THE PIECES PAST THE ERROR ARE DROPPED, NOT RUN: 410 turns through 4.5.0
    split_at(Base, bad, 'bad(X)', 100, _, _),
    work_turns(Base, 100, 60, Turns), ( Turns < 40 -> R4 = few ; R4 = Turns ),
    check('what is past the error is not run', R4, few),
    answers_of(Base, bad, T4, L4),
    check('     and the query ended there', T4-L4, []-'bad: 0 answer(s), then an error: a sequential run ends there'),
    drop(Base, bad).

%% workers one after the other till nothing is left, MOST of them at most:
%% the turns they took
work_turns(Base, Steps, Most, N) :- work_turns(Base, Steps, Most, 0, N).
work_turns(_, _, 0, N, N) :- !.
work_turns(Base, Steps, Most, N0, N) :-
    sh_join([Base, ' --steps ', Steps, ' --answers 0 work W 2>&1'], Args), timed(60, Args, Out, _),
    atomic_list_concat(Parts, ': took ', Out), length(Parts, P), N1 is N0 + P - 1,
    (   P =< 1 -> N = N1
    ;   M is Most - 1, work_turns(Base, Steps, M, N1, N)
    ).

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
    %% `$' cuts, and a cut under a qualifier is a cut (4.6.0; through 4.5.0
    %% either was split, and each piece gave an answer)
    split_at(Base, dl, 'dol(X)', 120, S2, R2),
    check('a `$\' ahead is a cut', R2, 1), has('     and says so', 'has no choice point a split may take', S2),
    split_at(Base, qu, 'qual(X)', 120, _, R3),
    check('user:(true, !) ahead is a cut', R3, 1),
    work_out(Base, 500),
    answers_of(Base, dl, T2, _), answers_of(Base, qu, T3, _),
    check('     and each has its one answer', T2/T3, ['dol(1)']/['qual(1)']),
    drop(Base, dl), drop(Base, qu),
    answers_of(Base, gd, Texts, Last),
    check('the query is the one it was', Texts-Last, ['guarded(400)']-'gd: 1 answer(s), finished'),
    drop(Base, gd).

%% ---- the clauses a call may still try are divided (4.6.0) -------------------

clause_halves(Base) :-
    section('a call\'s other clauses go to two pieces, and nth0/3\'s elements'),
    forall(member(q(G, Goal, Steps, Want, Texts),
                  [ q(tb, 'fact(X)', 250, 5-6, ['fact(1)','fact(2)','fact(3)','fact(4)','fact(5)','fact(6)','fact(7)','fact(8)','fact(9)','fact(10)','fact(11)','fact(12)']),
                    q(ga, 'ga(Y)', 250, 2-3, ['ga(1)','ga(4)','ga(5)','ga(6)','ga(7)','ga(8)']),
                    %% pc/1's third clause cuts, so the first piece ends before it
                    q(qc, 'qc(X)', 250, 1-3, ['qc(1)','qc(2)','qc(3)']),
                    q(nn, 'nn(X)', 250, 3-4, ['nn(0-a)','nn(1-b)','nn(2-c)','nn(3-d)','nn(4-e)','nn(5-f)','nn(6-g)','nn(7-h)']) ]),
           ( split_at(Base, G, Goal, Steps, Said, _), halves(Said, G, Halves),
             sh_join([Goal, ': the first of its alternatives, and the others'], L1), check(L1, Halves, Want),
             work_out(Base, 300), answers_of(Base, G, Got, Last),
             check('     every answer once, in Prolog\'s order', Got, Texts),
             length(Texts, N), sh_join([G, ': ', N, ' answer(s), finished'], Done), check('     and the query done', Last, Done),
             drop(Base, G) )).

%% HOW MANY MACHINES ARE LEFT IS COUNTED BEFORE THE ANSWERS ARE READ (4.6.0): a
%% reader that stops the pipe for a while, and the rest of the query found
%% meanwhile. Through 4.5.0 `1499 answer(s), finished'
counted_first(Base, D) :-
    section('a query is finished once every answer is said'),
    sh_join([Base, ' start many "many(X, P)" >/dev/null 2>&1'], Start), cocolog_run(Start, _, _, 20000),
    sh_join([Base, ' --steps 6000 --answers 0 step many >/dev/null 2>&1'], Step), cocolog_run(Step, _, _, 20000),
    cocolog(C),
    sh_join(['sh -c "', C, ' ', Base, ' answers many 2>&1 | ( sleep 1.5; tail -1 ) > ', D, '/many.last"'], Cmd), spawn(Cmd, Pid),
    proc_sleep(300), work_out(Base, 100000),
    ( proc_wait(Pid, 60000, _) -> true ; proc_stop(Pid) ),
    sh_join(['cat ', D, '/many.last'], Cat), shell(Cat, Last, _),
    ( sub_atom(Last, _, _, _, 'still at work') -> R = at_work ; R = Last ),
    check('one read while it was at work is said to be at work', R, at_work),
    answers_of(Base, many, T, L), length(T, N),
    check('     and read once it is, it is', N-L, 3000-'many: 3000 answer(s), finished'),
    drop(Base, many).

%% ---- a machine whose worker left it (4.6.0) --------------------------------
%%
%% WHOSE NOTE CANNOT BE ASKED ABOUT -- another host's -- is waited for by the
%% reader's own clock, two seconds, and by no other's: through 4.5.0 a minute
%% for a worker's own, five seconds for a split's, and as much more as the two
%% clocks were apart. One that lives and is in the middle of a turn keeps it
left_machines(Base, D) :-
    section('a machine that a worker of another host left'),
    get_time(Now), T0 is truncate(Now), Ahead is T0 + 600,
    forall(member(Kind-T, [by-T0, for-T0, by-Ahead]),
           ( sh_join([Base, ' start own "member(X, [1, 2])" >/dev/null 2>&1'], Start), cocolog_run(Start, _, _, 20000),
             format(atom(Note), "~w:gone@~w inc=elsewhere:0123abcd:77:88", [Kind, T]),
             note_set(Base, own, Note),
             get_time(A), sh_join([Base, ' --split --answers 0 work W 2>&1'], Work), timed(60, Work, _, _), get_time(B),
             Took is B - A, ( Took < 6, Took > 1.5 -> R = in_time ; R = Took ),
             ( T == Ahead -> Clock = ', its clock ten minutes ahead' ; Clock = '' ),
             sh_join(['a note `', Kind, '\'', Clock, ': taken once it has stood for two seconds'], L), check(L, R, in_time),
             answers_of(Base, own, Ts, _), check('     and its answers are there', Ts, ['member(1,[1,2])', 'member(2,[1,2])']),
             drop(Base, own) )),
    %% reap reads it twice
    sh_join([Base, ' start own "true" >/dev/null 2>&1'], Start2), cocolog_run(Start2, _, _, 20000),
    format(atom(Note2), "by:gone@~w inc=elsewhere:0123abcd:77:88", [T0]), note_set(Base, own, Note2),
    sh_join([Base, ' reap 2>&1'], Reap), cocolog_run(Reap, O2, _, 20000),
    ( sub_atom(O2, _, _, _, '1 note(s)') -> R2 = reaped ; R2 = O2 ),
    check('reap takes the note away', R2, reaped),
    drop(Base, own),
    %% a worker that lives, seen from where it cannot be asked after: its turn
    %% is its own, however long, and the other waits and takes nothing
    sh_join([Base, ' start own "naps(16)" >/dev/null 2>&1'], Start3), cocolog_run(Start3, _, _, 20000),
    note_set(Base, own, Note2),
    cocolog(C),
    sh_join([C, ' ', Base, ' --answers 0 work A > ', D, '/lives.log 2>&1'], CA), spawn(CA, PA), proc_sleep(500),
    sh_join(['timeout 60 ', C, ' ', Base, ' --split --answers 0 work B > ', D, '/thief.log 2>&1'], CB), spawn(CB, PB),
    ( proc_wait(PA, 60000, _) -> true ; proc_stop(PA) ), ( proc_wait(PB, 60000, _) -> true ; proc_stop(PB) ),
    answers_of(Base, own, T3, L3),
    check('a turn longer than that stays its worker\'s', T3-L3, ['naps(16)']-'own: 1 answer(s), finished'),
    ( log_has(D, thief, 'took ') -> R3 = took ; R3 = nothing ), check('     and another took nothing meanwhile', R3, nothing),
    drop(Base, own).

note_set(Base, G, Note) :-
    sh_join([Base, ' query "zigurat_call(\'cocolog::machine_note_set\', [', G, ', \'', Note, '\'], _)" >/dev/null 2>&1'], Q),
    cocolog_run(Q, _, _, 20000).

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
    check('the first error ends the query, and is raised', E6, said),
    %% of two pieces' errors the first, and a halt as what it is (4.6.0: through
    %% 4.5.0 `second', and three answers with no word of a halt)
    catch(( dist_findall(X7, two(X7), _, O), R7 = none ), error(query_error(_, M7), _), R7 = M7),
    ( atom(R7), sub_atom(R7, _, _, _, first) -> E7 = first ; E7 = R7 ),
    check('of the errors of two pieces, the first', E7, first),
    catch(( dist_findall(X8, hlt(X8), _, O), R8 = none ), error(query_error(_, M8), _), R8 = M8),
    check('a halt ends the query, and is said', R8, halt(3)).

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
