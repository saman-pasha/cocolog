%% The engine's COMPLEXITY, which no other case here checks.
%%
%% Every other test asks whether an answer is right. These ask whether it
%% arrives in the time the algorithm says it should -- and they exist because
%% a term representation can be perfectly correct and quadratic, which is
%% exactly what this one was until `coco_make' started dereferencing the
%% arguments it stores.
%%
%% THE GUARD IS A TIMEOUT WITH A HUNDRED-FOLD MARGIN, not a stopwatch with a
%% threshold. `between(1, 100000, _), fail' takes about 230ms here and took
%% MINUTES before the fix; a limit of 30 seconds passes on any machine that
%% can run the suite at all and fails the moment the chain comes back. A
%% ratio test between two sizes would be more precise and would also fail on
%% a loaded CI box, which is a worse trade for a property this coarse.
%%
%% WHAT WENT WRONG, so the next person recognises it: a compound's argument
%% was stored as a REF cell pointing at whatever index it was handed, and
%% `coco_arg' hands back a REF. So every structure built on a previous one --
%% the continuation `$k(Goal, Barrier, Rest)' above all -- added a link, and
%% `coco_deref' walked the whole chain on every engine step. A recursion
%% 3000 deep left a chain 8999 links long and 85% of the program's
%% instructions were in deref.
%%
%%     cocolog -s test/engine.pl        from the checkout root
%%
%% THE FOUR TIMED RUNS ARE STILL CHILDREN, on purpose: a goal that may never
%% return has to be run under something that can kill it, and proc_run/4's
%% timeout is that something -- in-process there would be nothing to stop a
%% quadratic engine but run.sh's hour. The four answer checks are in-process.

:- use_module('test/prelude.pl').
:- dynamic aix_g/3.

main :-
    scratch(D),
    linear_backtracking(D), deep_recursion(D), atom_table(D), sorting(D), any_argument(D), still_the_answers,
    in_registers, guards, environments(D), in_place(D), fused(D), mutable(D), shared_globals(D),
    small_steps, shifts, integers_only, integers_64(D), float_flags(D), variables(D),
    update_view(D), retractall_walks(D), sleeps(D), compiled(D), det_traced(D), det_guard_runs(D), repeat_runs(D), jit_runs(D),
    qk_runs(D),
    gvars_runs(D), gpin_runs(D), findnsols_runs(D), il_runs(D), dl_runs(D),
    btree_places, op_names_frozen(D), own_properties, own_current, own_too_long,
    clock_machine,
    shl(['rm -rf ', D]),
    checks_done.

%% THE CLOCK'S STAMPS PAST A LONG ARE x86-64'S ON EVERY MACHINE (3.77.0).
%% swipl's pl-tai.c makes a double a long in C, which leaves a NaN and a
%% value past the range undefined: x86-64's conversion answers the least
%% long, and so does `coco_ft_i64' on every machine, where AArch64's answers
%% the nearer end of the range, and a NaN 0. test/files/clock.pl holds these
%% lines to the reference swipl, which no Mac has, so the files case skips
%% there: here they are held wherever the suite runs. On x86-64 a plain
%% cast answers the same (the arm that took the range checks out was green
%% on the Linux box): Apple silicon's job is the one this holds.
clock_machine :-
    section('the clock''s stamps past a long are x86-64''s on every machine'),
    W1 = date(292277026596, 12, 4, 15, 30, 8.0, 0, 'UTC', -),
    findall(S1-D1, ( member(S1, [1.0Inf, -1.0Inf, 1.0e19, 9223372036854775807, -9223372036854775808]),
                     stamp_date_time(S1, D1, 'UTC'), D1 \== W1 ), L1),
    check('an infinity and a stamp past a long: the least long''s date', L1, []),
    stamp_date_time(1.5NaN, D2, 'UTC'),
    check('a NaN: the least long''s date, its seconds made from its fraction', D2,
          date(292277026596, 12, 4, 15, 30, 9223372044.854776, 0, 'UTC', -)),
    stamp_date_time(1.0e300, D3, 3600),
    check('past a long, an hour west', D3, date(292277026596, 12, 4, 14, 30, 8.0, 3600, -, -)),
    stamp_date_time(4.6e18, D4, 'UTC'),
    check('a long''s range but past TAI''s origin: libtai''s own arithmetic', D4,
          date(145768199101, 5, 2, 17, 46, 40.0, 0, 'UTC', -)).

%% AN IF-THEN'S ELSE GOAL IS REACHED: a clause's goal is a last call of a
%% guarded frame only where its guard frame is the frame's own and what
%% follows it is that frame's exit. A goal a construct hands over under a
%% choice point younger than the guard frame is no last call, and was one:
%% it cut the guard's exit marker and lost the goals after it, with the
%% backtracking into what came before. Each line here was a wrong answer
%% (or a lost answer) through 3.62.4.
qk_runs(D) :-
    section('an if-then''s else is reached, and what comes after it kept'),
    %% THE ELSE OF THE SECOND ANSWER (3.62.7): through 3.62.6 this check ran
    %% `( X == 1 -> true ; main )' -- a last call swipl runs for ever too --
    %% with the child's output sent to /dev/null, and read that output: it
    %% could not fail
    atom_concat(D, '/q1.pl', F1),
    fixture(F1, [ 'q(0). q(1).',
                  'main :- q(X), ( X == 0 -> write(z) ; write(e) ), X == 1, nl.' ]),
    last_line_of(F1, main, 30000, W1),
    check('the second solution of q/1 reaches the else', W1, ze),
    atom_concat(D, '/q2.pl', F2),
    fixture(F2, [ 'q(0). q(1).',
                  'main :- q(X), ( X == 0 -> write(z) ; true ), nl.' ]),
    last_line_of(F2, main, 30000, W2),
    check('...and nl runs after it', W2, z),
    atom_concat(D, '/q3.pl', F3),
    fixture(F3, [ 'q(0). q(1).', 'w(a) :- write(w0).', 'w(b) :- write(w1).',
                  'main :- ( ( q(X), ( X == 0 -> true ; true ) ; true ), q(_) ; true ),',
                  '    findall(Z, w(Z), L), write(L), nl.' ]),
    last_line_of(F3, main, 30000, W3),
    check('a findall after it collects every solution, and nothing else prints',
          W3, 'w0w1[a,b]'),
    atom_concat(D, '/q4.pl', F4),
    fixture(F4, [ 'p(1). p(2).',
                  't(G, R) :- catch(( G -> R = yes ; R = no ), error(E, _),',
                  '    ( E = determinism_error(_, _, W, _) -> R = W ; R = E )).',
                  'main :- findall(X-R, ( p(X), t(true, R) ), L), write(L), nl.' ]),
    last_line_of(F4, main, 30000, W4),
    check('and a guard after it reads the frame as swipl does', W4, '[1-yes,2-yes]').

%% ---- a list too long for the stack limit (3.42.3) -----------------------
%% swipl's nth0_det/3 and numlist_/3 build such a list a step at a time,
%% for ever where its collector takes the cells nobody holds, so
%% test/files/nth_open.pl cannot ask them; cocolog's C rows refuse before
%% they build a cell, as swipl's length/2 does (the file holds that one).
%% Through 3.42.2 nth0/3 of an unbound list failed, and numlist/3 failed
%% where its malloc(3) was refused.
own_too_long :-
    section('a list too long for the stack limit'),
    F = 1000000000000,
    ( catch(nth0(F, _, _), error(E1, _), true) -> true ; E1 = failed ),
    check('nth0/3 of an unbound list past the limit raises at once', E1,
          resource_error(stack)),
    ( catch(nth1(F, [a, b|_], _), error(E2, _), true) -> true ; E2 = failed ),
    check('...and nth1/3 of a partial one', E2, resource_error(stack)),
    ( catch(numlist(1, F, _), error(E3, _), true) -> true ; E3 = failed ),
    check('numlist/3 past the limit raises at once', E3, resource_error(stack)),
    ( catch(numlist(-9223372036854775808, 9223372036854775807, _), error(E4, _), true)
    -> true ; E4 = failed ),
    check('...and over the whole of 64 bits, whose count is past a u64', E4,
          resource_error(stack)),
    (   nth0(2, L5, c), L5 = [A5, B5, c|T5], var(A5), var(B5), var(T5),
        numlist(1, 3, N5)
    ->  R5 = N5
    ;   R5 = failed
    ),
    check('a list the limit holds is built', R5, [1, 2, 3]),
    %% with no limit, a count past what an array's bytes can say is memory
    %% no machine has, raised before anything is allocated: 2^64 wrapped to
    %% 0 and answered [], and 2^62 + 1 wrapped its bytes to 8 and wrote past
    %% them. An array whose bytes can be said, 2^58 + 1 cells, is past any
    %% address space, and malloc(3) refuses it: through 3.42.2 the call
    %% failed
    cocolog(C),
    sh_join(['COCOLOG_STACK_LIMIT=0 ', C, ' query "',
             'catch(numlist(-9223372036854775808, 9223372036854775807, _), error(F6, _), true), ',
             'catch(numlist(0, 4611686018427387904, _), error(F7, _), true), ',
             'catch(numlist(0, 288230376151711744, _), error(F8, _), true), ',
             'writeq(answer(F6, F7, F8)), nl" 2>&1'], Cmd),
    proc_run(Cmd, 120000, Out, _),
    ( re_first_atom('answer\\([^\n]*\\)', Out, A) -> term_to_atom(G, A) ; G = none ),
    check('...and with no limit, a count no array can hold raises resource_error(memory)', G,
          answer(resource_error(memory), resource_error(memory), resource_error(memory))).

%% ---- predicate_property/2 of a builtin swipl has none of (3.41.0) --------
%% swipl's table (lib/swipl-props.cicili) answers for what swipl has, and
%% test/files/predicate_property.pl holds those answers to swipl's. A C row
%% of cocolog's own answers what the engine knows of it: built_in and
%% nodebug, and foreign, as listing/1 writes it.
own_properties :-
    section('predicate_property/2 of a builtin swipl has none of'),
    findall(P, predicate_property(call_metered(_, _, _, _), P), Ps),
    check('call_metered/4 is built_in, foreign, static and nodebug', Ps,
          [visible, built_in, foreign, static, nodebug, defined]),
    ( predicate_property(call_metered(_, _, _, _), implementation_module(M1)) -> true ; M1 = none ),
    %% a library's helper user does not see is user's, no predicate of
    %% its own, as swipl's (3.48.0: through 3.47.0 assoc's)
    ( predicate_property(insert(_, _, _, _, _), implementation_module(M2)) -> true ; M2 = none ),
    check('a C row of cocolog''s own is system''s, and a library''s helper user''s', M1-M2,
          system-user),
    %% a library the path's `library' found is named by its absolute path,
    %% as every load names a file and swipl's file(F) names one
    cocolog(C),
    sh_join(['COCOLOG_LIBRARY=library ', C, ' query "predicate_property(go(_), file(F)), ',
             '( is_absolute_file_name(F) -> R = absolute ; R = F ), writeq(answer(R)), nl" 2>&1'], Cmd),
    proc_run(Cmd, 120000, Out, _),
    ( re_first_atom('answer\\([^\n]*\\)', Out, A) -> term_to_atom(G, A) ; G = none ),
    check('library(async), found through a relative library path, names its absolute file', G,
          answer(absolute)).

%% ---- current_predicate/1 of what swipl has no row for (3.42.0) -----------
%% test/files/current_library.pl holds the system's and the libraries'
%% predicates to swipl; what swipl has none of answers as through 3.41.0: a
%% C row of cocolog's own is the system's, a library's clauses are not.
own_current :-
    section('current_predicate/1 of what swipl has none of'),
    ( current_predicate(call_metered/4) -> C1 = yes ; C1 = no ),
    ( current_predicate(go/1) -> C2 = yes ; C2 = no ),
    check('call_metered/4, a C row, is current, and go/1, library(async)''s clause, not', C1-C2,
          yes-no).

%% ---- an operator name of any length, frozen and thawed (3.34.1) ----------
%% A FROZEN MACHINE CARRIES THE OPERATORS ITS PROGRAM DECLARED (lib/state.cicili,
%% section `O'), and a thaw defines each again through the table op/3 fills.
%% Through 3.34.0 that table held a name in 64 bytes: op/3 of a longer one
%% raised, and a thaw meeting one would have refused the whole machine. Here
%% a machine stepped 25 inferences a turn declares an operator of 200
%% letters in its first turns, and turns later -- thawed at each -- reads and
%% writes a term with it.
op_names_frozen(D) :-
    section('an operator name of any length, frozen and thawed'),
    cocolog(C),
    atom_concat(D, '/op_names.pl', F),
    fixture(F, [ 'opn :- length(L, 200), maplist(=(0''b), L), atom_codes(B, L), op(700, xfx, B), spin(40),',
                 '       atomic_list_concat([x, B, y], '' '', T), term_to_atom(R, T), R =.. [_|As],',
                 '       with_output_to(string(S), writeq(R)), string_length(S, N), print(As-N), nl.',
                 'spin(0) :- !.',
                 'spin(N) :- M is N - 1, spin(M).' ]),
    atom_concat(D, '/op_names_kb', Kb),
    sh_join([C, ' --embed ', Kb, ' consult ', F, ' >/dev/null 2>&1'], CCons),
    shl([CCons]),
    det_turns(C, Kb, opn, E1),
    check('frozen and thawed at each turn: the 200 letters read and written', E1,
          '[x,y]-204_').

%% ---- '$btree_find_node'/5 where swipl reads past the term (3.31.0) ------
%% A place equal to a node's arity passes swipl's check, and its walk then
%% reads the cell past the term (a segmentation fault, or whatever lies
%% there), so test/files/btree_system.pl cannot ask it. Here the key's place
%% is a type error, and a subtree's no subtree -- of a node functor/3 made
%% right before another of its name, whose header is that cell.
btree_places :-
    section('\'$btree_find_node\'/5 reads no place past a node'),
    catch(( '$btree_find_node'(m, t(m, 1, <, t, t), 0x060101, _, _), F1 = answered ),
          error(F1, _), true),
    check('the key\'s place equal to the arity is type_error(btree, T)', F1,
          type_error(btree, t(m, 1, <, t, t))),
    '$btree_find_node'(z, t(a, 1, 2, 3), 0x010405, N2, A2),
    check('a subtree\'s place equal to the arity is no subtree', N2-A2, t(a, 1, 2, 3)-(>)),
    functor(T3, t, 4), functor(U3, t, 4), arg(1, T3, a), arg(1, U3, b),
    '$btree_find_node'(z, T3, 0x010405, N3, A3),
    ( N3 == T3 -> R3 = the_node-A3 ; N3 == U3 -> R3 = the_next-A3 ; R3 = other-A3 ),
    check('...though the cell past it is a node of its name', R3, the_node-(>)).

%% a child `cocolog run FILE main' under a timeout, its last line
last_line_of(File, Goal, TimeoutMs, Last) :-
    cocolog(C),
    sh_join([C, ' run ', File, ' ', Goal, ' 2>/dev/null'], Cmd),
    proc_run(Cmd, TimeoutMs, Out, _),
    (   chomp(Out, Body), codes_lines(Body, Lines), Lines \== [], last(Lines, L), atom_codes(Last, L)
    ->  true
    ;   Last = nothing
    ).

%% milliseconds a child run took
ms_of(File, Goal, TimeoutMs, Ms) :-
    get_time(T0), last_line_of(File, Goal, TimeoutMs, _), get_time(T1),
    Ms is round((T1 - T0) * 1000).

linear_backtracking(D) :-
    section('deep backtracking stays linear'),
    atom_concat(D, '/between.pl', F1),
    fixture(F1, ['main :- ( between(1, 100000, _), fail ; true ), write(done), nl.']),
    last_line_of(F1, main, 30000, G1),
    check('100000 solutions from between/3 finish at all', G1, done),
    %% findall over the same range: the collection walks the continuation too,
    %% and was 9.2 SECONDS at 20000 where it is now 53ms.
    atom_concat(D, '/findall.pl', F2),
    fixture(F2, ['main :- findall(X, between(1, 100000, X), L), length(L, 100000), write(done), nl.']),
    last_line_of(F2, main, 30000, G2),
    check('and findall over 100000 collects them', G2, done),
    %% THE SHAPE, not just the total. Ten times the work in far less than a
    %% hundred times the time is the difference between linear and quadratic,
    %% and the bound is loose enough that only the quadratic case can fail it.
    atom_concat(D, '/s.pl', FS), fixture(FS, ['main :- ( between(1, 10000, _), fail ; true ).']),
    atom_concat(D, '/b.pl', FB), fixture(FB, ['main :- ( between(1, 100000, _), fail ; true ).']),
    ms_of(FS, main, 60000, Small), ms_of(FB, main, 120000, Big),
    format("     10000 in ~wms, 100000 in ~wms~n", [Small, Big]),
    ( Small > 0, Big < Small * 25 -> Shape = 'linear-ish' ; Shape = quadratic ),
    check('ten times the range costs well under ten times squared', Shape, 'linear-ish').

deep_recursion(D) :-
    section('deep recursion without backtracking'),
    %% This was always fast, and is here so a future fix to the above cannot
    %% quietly trade it away.
    atom_concat(D, '/deep.pl', F),
    fixture(F, [ 'count(0) :- !.',
                 'count(N) :- M is N - 1, count(M).',
                 'main :- count(500000), write(done), nl.' ]),
    last_line_of(F, main, 30000, G),
    check('500000 deep deterministic recursion still finishes', G, done).

%% THE ATOM TABLE STAYS A HASH (3.30.0). Its probe is linear, and the name's
%% djb2 alone put the names of one character past ASCII -- two to four
%% bytes that differ in the last -- into runs of neighbouring slots, so each
%% new one walked its run: 131 072 of them took 18 s, and char_type(C,
%% to_lower(_)) over every code point did not end in ten minutes. The hash
%% is spread (`coco_hash'), and the two take 0.05 s and 0.6 s.
atom_table(D) :-
    section('one-character atoms past ASCII are interned in linear time'),
    atom_concat(D, '/atoms.pl', F1),
    fixture(F1, ['main :- findall(A, ( between(0x10000, 0x2FFFF, C), char_code(A, C) ), L),',
                 '        length(L, N), write(N), nl.']),
    last_line_of(F1, main, 10000, G1),
    check('131072 atoms of one character each', G1, '131072'),
    atom_concat(D, '/walk.pl', F2),
    fixture(F2, ['main :- aggregate_all(count, char_type(_, to_lower(_)), N), write(N), nl.']),
    last_line_of(F2, main, 60000, G2),
    check('and char_type/2 walks every code point but the surrogates, an atom each', G2, '1112064').

%% sort/4 was an insertion sort -- "n is small in every use this has" --
%% and keysort/2 is sort/4 at key 1, so a keysort was quadratic: 20 000
%% pairs in a second, 35 000 in ten, and the tagger's judge
%% paid 42 seconds a process to build its lexicon. A merge sort since
%% 1.2.40; the guard is the same shape as the ones above, a child under
%% a timeout with a wide margin -- 60 000 pairs sort in about 20 ms and
%% took about ten seconds -- and the stability bagof/3 needs is pinned
%% in-process beside it.
sorting(D) :-
    section('sorting stays n log n'),
    atom_concat(D, '/ksort.pl', F),
    fixture(F, [ 'main :- numlist(1, 60000, L), findall(K-I, ( member(I, L), K is (I * 7919) mod 10007 ), Ps),',
                 '    keysort(Ps, S), length(S, N), S = [K1-_|_], last(S, Kn-_), ( K1 =< Kn -> write(N) ; write(unsorted) ), nl.' ]),
    last_line_of(F, main, 4000, G),
    check('60000 pairs keysort inside four seconds, the old sort needing ten', G, '60000'),
    sort(1, @=<, [b-1, a-1, b-2, a-2, c-1, a-3], Stable),
    check('and equal keys keep their arrival order', Stable, [a-1, a-2, a-3, b-1, b-2, c-1]),
    sort(1, @<, [b-1, a-1, b-2, a-2, c-1, a-3], First),
    check('without duplicates the first of a key stays', First, [a-1, b-1, c-1]),
    sort(1, @>=, [b-1, a-1, b-2, a-2, c-1, a-3], Desc),
    check('descending, still stable', Desc, [c-1, b-1, b-2, a-1, a-2, a-3]).

%% A CALL IS KEYED ON WHICHEVER BOUND ARGUMENT CHOOSES (1.9.1). The first
%% was the only one: a lookup by the second argument walked the predicate
%% head by head, and a table whose first argument most clauses share walked
%% that argument's whole chain -- from its head at every retry, so even
%% backtracking through one key's clauses was quadratic -- which once cost
%% a program four minutes a sentence. Children under a timeout with a
%% wide margin again: 50 000 lookups by the second argument take a fraction
%% of a second and took about forty, the same through a shared first
%% argument hours, and the walk through one key's 200 000 clauses minutes;
%% and (3.73.2) 40 000 lookups by a list in the second argument took some
%% fifty seconds.
any_argument(D) :-
    section('a call is keyed on whichever bound argument chooses'),
    atom_concat(D, '/aix.pl', F),
    fixture(F, [ ':- dynamic f/2, w/3.',
                 'fill(N) :- forall(between(1, N, I), ( atom_concat(k, I, K), assertz(f(I, K)),',
                 '    atom_concat(m, I, M), assertz(w(es, K, M)) )).',
                 'second :- fill(50000), forall(between(1, 50000, I), ( atom_concat(k, I, K), f(X, K), X =:= I )),',
                 '    write(done), nl.',
                 'shared :- fill(50000), forall(between(1, 50000, I), ( atom_concat(k, I, K), w(es, K, _) )),',
                 '    write(done), nl.',
                 'walk :- fill(200000), findall(K, w(es, K, _), Ks), length(Ks, 200000),',
                 '    findall(K, w(es, K, _), _), write(done), nl.',
                 ':- dynamic l/2, l2/2.',
                 'lfill(N) :- forall(between(1, N, I), ( atom_concat(k, I, K), atom_concat(w, I, W),',
                 '    assertz(l(K, [W])), assertz(l2(es, [W])) )).',
                 'later :- lfill(40000), forall(between(1, 20000, I), ( atom_concat(w, I, W), l(K, [W]),',
                 '    atom_concat(k, I, K) )), forall(between(1, 20000, I), ( atom_concat(w, I, W), l2(es, [W]) )),',
                 '    write(done), nl.' ]),
    last_line_of(F, second, 15000, G1),
    check('50000 lookups by the second argument of 50000 facts', G1, done),
    last_line_of(F, shared, 15000, G2),
    check('...and by the second when every first argument is the same', G2, done),
    last_line_of(F, walk, 15000, G3),
    check('backtracking through one key''s 200000 clauses stays linear', G3, done),
    %% A LIST IN A LATER ARGUMENT (3.73.2), the reasoning session's verb
    %% table: a lookup keyed by a one-element list whose first argument is
    %% unbound, or bound to a key every clause shares, walked all of the
    %% 40000 facts, 1.2 ms a lookup; it goes down into the list, as swipl's
    %% list index does. 40000 lookups took some 50 s and take under one.
    last_line_of(F, later, 15000, G3a),
    check('40000 lookups by a list in the second argument of 40000 facts', G3a, done),
    %% and the answers come in the program's order whichever argument chose:
    %% a clause whose indexed argument is a variable is a candidate for every
    %% key, and asserta, retract and assertz keep every table true
    forall(between(1, 10, I4), assertz(aix_g(I4, a, x))),
    assertz(aix_g(11, _, y)),
    forall(between(12, 20, I5), assertz(aix_g(I5, b, z))),
    assertz(aix_g(21, a, last)),
    findall(I6-T6, aix_g(I6, a, T6), L6),
    check('by the second argument, a variable head among them, in order', L6,
          [1-x, 2-x, 3-x, 4-x, 5-x, 6-x, 7-x, 8-x, 9-x, 10-x, 11-y, 21-last]),
    findall(I7, aix_g(I7, c, _), L7),
    check('a key no head has finds only the variable head', L7, [11]),
    asserta(aix_g(0, a, first)), findall(I8, aix_g(I8, a, _), L8),
    check('asserta puts its clause first in every table', L8, [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 21]),
    retract(aix_g(5, a, x)), findall(I9, aix_g(I9, a, _), L9),
    check('retract takes it out of every table', L9, [0, 1, 2, 3, 4, 6, 7, 8, 9, 10, 11, 21]),
    assertz(aix_g(22, a, z)), findall(I10, aix_g(I10, a, _), L10),
    check('assertz adds it to every table', L10, [0, 1, 2, 3, 4, 6, 7, 8, 9, 10, 11, 21, 22]),
    findall(I11, aix_g(I11, _, z), L11),
    check('and the third argument has a table of its own', L11, [12, 13, 14, 15, 16, 17, 18, 19, 20, 22]).

still_the_answers :-
    section('and the answers are still the answers'),
    %% A representation change that made everything fast and one thing wrong
    %% would pass every case above. sub_atom/5 and findall/3 both build terms
    %% on terms, which is where the dereferencing happens.
    written(( X1 = f(Y1), Y1 = 7, X1 = f(Z1) ), Z1, G1),
    check('a shared variable is still shared after building', G1, '7'),
    written(( T2 = p(A2, A2), T2 = p(1, B2) ), B2, G2),
    check('an unbound variable in a structure still binds later', G2, '1'),
    written(( member(X3, [1,2,3]), T3 = q(X3), T3 = q(2) -> R3 = X3 ; R3 = none ), R3, G3),
    check('and backtracking still unbinds through a structure', G3, '2'),
    written(findall(A4-B4, member(A4-B4, [1-x, 2-y]), L4), L4, G4),
    check('findall copies, so its answers outlive the search', G4, '[1-x,2-y]').

%% A CALL MADE IN REGISTERS IS THE CALL IT WAS (1.9.1). A clause whose first
%% goal is a plain predicate writes that goal's arguments into the engine's
%% registers instead of building it, and the next step tries the callee
%% from them; anything that needs the goal as a term -- a choice frame, an
%% error, a predicate with no clauses -- builds it from them first. Each
%% check below goes through one of those turns. A first goal whose callee
%% has two clauses or more with a variable first argument keeps its term
%% form (`cc_regs_worth'), so the callees here are keyed. AND ONLY A CALLEE
%% STAMPED AS A PLAIN PREDICATE is called from the registers, which its
%% first call does (`fgen'): so each goal is asked twice and the second
%% answer is the one checked (`twice/3') -- asked once, three of these
%% checks stayed green with the register path's choice frame skipping a
%% clause.
rg_p(X) :- rg_q(X).
rg_q(1).
rg_q(2).
rg_q(3).

rg_s(A, B) :- rg_t(f(A, [x|T], 2.5, "s"), T, B).
rg_t(f(1, [x, y], 2.5, S), [y], S).

rg_v(Y) :- rg_w(Z, Z, Y), Z == b.
rg_w(X, b, X).

rg_u :- rg_nowhere(1, f(x)).

rg_c(X) :- rg_d(k, X).
rg_d(k, X) :- rg_e(X), !.
rg_d(j, none).
rg_e(1).
rg_e(2).

rg_n(0, A, A) :- !.
rg_n(N, A0, A) :- rg_step(N, A0, N1, A1), rg_n(N1, A1, A).
rg_step(N, A0, N1, A1) :- N1 is N - 1, A1 is A0 + N.

%% every answer of GOAL as TEMPLATE, the second time it is asked
twice(Template, Goal, L) :- findall(Template, Goal, _), findall(Template, Goal, L).

in_registers :-
    section('a call made in registers is the call it was'),
    twice(X1, rg_p(X1), L1),
    check('a first goal with three clauses gives each answer, in order', L1, [1, 2, 3]),
    twice(A2-B2, rg_s(A2, B2), L2),
    check('nested structures, a float and a string reach the callee whole', L2, [1-"s"]),
    twice(Y3, rg_v(Y3), L3),
    check('a variable met first in the goal is one variable, bound by the callee', L3, [b]),
    catch(rg_u, error(existence_error(procedure, P4), _), true),
    catch(rg_u, error(existence_error(procedure, P5), _), true),
    check('a goal with no clauses raises naming itself', P4, rg_nowhere/2),
    check('...the second time too, when it is built from the registers', P5, rg_nowhere/2),
    twice(X6, call(rg_p, X6), L6),
    check('call/N reaches such a clause and gets every answer', L6, [1, 2, 3]),
    twice(X7, rg_c(X7), L7),
    check('a cut in the callee cuts its own choices and no more', L7, [1]),
    rg_n(100000, 0, S8),
    check('a deterministic loop through registers keeps its answer', S8, 5000050000).

%% THE GUARDS (1.9.1). The arithmetic and type tests a body starts with are
%% run as its clause is entered, over the clause's own variables, instead of
%% being built as goals and stepped through -- and they must answer exactly
%% what the step answers, including where they cannot and leave the goal to
%% it (a float, an unbound variable, a zero divisor). Each operator and each
%% test has a clause whose body is that one guard; the same goal is also
%% run through the step (`gd_ref/2', whose `is' is not the first goal, so
%% it is never a guard), and the two must agree for every pair of values,
%% errors included.
gd_bin(plus, X, Y, R) :- R is X + Y.
gd_bin(minus, X, Y, R) :- R is X - Y.
gd_bin(times, X, Y, R) :- R is X * Y.
gd_bin(intdiv, X, Y, R) :- R is X // Y.
gd_bin(div, X, Y, R) :- R is X div Y.
gd_bin(mod, X, Y, R) :- R is X mod Y.
gd_bin(rem, X, Y, R) :- R is X rem Y.
gd_bin(min, X, Y, R) :- R is min(X, Y).
gd_bin(max, X, Y, R) :- R is max(X, Y).
gd_bin(shr, X, Y, R) :- R is X >> Y.
gd_bin(shl, X, Y, R) :- R is X << Y.
gd_bin(and, X, Y, R) :- R is X /\ Y.
gd_bin(or, X, Y, R) :- R is X \/ Y.
gd_bin(xor, X, Y, R) :- R is X xor Y.
gd_bin(nest, X, Y, R) :- R is (X * 31 + Y) mod 1000003 - min(X, -Y).

gd_un(neg, X, R) :- R is -X.
gd_un(pos, X, R) :- R is +(X).
gd_un(not, X, R) :- R is \X.
gd_un(abs, X, R) :- R is abs(X).
gd_un(sign, X, R) :- R is sign(X).

gd_cmp(lt, X, Y) :- X < Y.
gd_cmp(gt, X, Y) :- X > Y.
gd_cmp(le, X, Y) :- X =< Y.
gd_cmp(ge, X, Y) :- X >= Y.
gd_cmp(eq, X, Y) :- X =:= Y.
gd_cmp(ne, X, Y) :- X =\= Y.
gd_cmp(sum, X, Y) :- X + 1 > Y - 1.

gd_type(var, X) :- var(X).
gd_type(nonvar, X) :- nonvar(X).
gd_type(atom, X) :- atom(X).
gd_type(integer, X) :- integer(X).
gd_type(number, X) :- number(X).
gd_type(atomic, X) :- atomic(X).
gd_type(compound, X) :- compound(X).

gd_expr(plus, X, Y, X + Y).        gd_expr(minus, X, Y, X - Y).
gd_expr(times, X, Y, X * Y).       gd_expr(intdiv, X, Y, X // Y).
gd_expr(div, X, Y, X div Y).       gd_expr(mod, X, Y, X mod Y).
gd_expr(rem, X, Y, X rem Y).       gd_expr(min, X, Y, min(X, Y)).
gd_expr(max, X, Y, max(X, Y)).     gd_expr(shr, X, Y, X >> Y).
gd_expr(shl, X, Y, X << Y).        gd_expr(and, X, Y, X /\ Y).
gd_expr(or, X, Y, X \/ Y).         gd_expr(xor, X, Y, X xor Y).
gd_expr(nest, X, Y, (X * 31 + Y) mod 1000003 - min(X, -Y)).
gd_uexpr(neg, X, -X).    gd_uexpr(pos, X, +(X)).    gd_uexpr(not, X, \X).
gd_uexpr(abs, X, abs(X)).    gd_uexpr(sign, X, sign(X)).
gd_cexpr(lt, X, Y, X < Y).    gd_cexpr(gt, X, Y, X > Y).
gd_cexpr(le, X, Y, X =< Y).   gd_cexpr(ge, X, Y, X >= Y).
gd_cexpr(eq, X, Y, X =:= Y).  gd_cexpr(ne, X, Y, X =\= Y).
gd_cexpr(sum, X, Y, X + 1 > Y - 1).

%% through the step: the first goal is not arithmetic, so none is a guard
gd_ref(E, R) :- true, R is E.
gd_test(G) :- true, call(G).

%% an outcome, errors included, with the error's context left out
gd_out(G, R, Out) :-
    catch(( call(G) -> Out = R ; Out = failed ), error(F, _), Out = error(F)).

gd_values([-7, -1, 0, 1, 3, 40, 1000000007, -1000000007, 1099511627776, 2.5, foo, _,
           1152921504606846976, -1152921504606846977, 9223372036854775807, -9223372036854775808]).

%% family F's clause of kind K over ARGS -- gd_bin/4 or ip_bin/4 (Stage 7,
%% below), and so on -- against the step's answer
gd_call(F, K, Args, G) :- atomic_list_concat([F, '_', K], P), G =.. [P|Args].

gd_mismatch(F, Kind, Name, X, Y) :-
    gd_values(Vs), member(X, Vs), member(Y, Vs),
    (   Kind = bin, gd_expr(Name, X, Y, E), gd_call(F, bin, [Name, X, Y, R1], G1),
        gd_out(G1, R1, O1), gd_out(gd_ref(E, R2), R2, O2)
    ;   Kind = cmp, gd_cexpr(Name, X, Y, E), gd_call(F, cmp, [Name, X, Y], G1),
        gd_out(G1, yes, O1), gd_out(gd_test(E), yes, O2)
    ),
    O1 \== O2.
gd_mismatch(F, un, Name, X, none) :-
    gd_values(Vs), member(X, Vs), gd_uexpr(Name, X, E), gd_call(F, un, [Name, X, R1], G1),
    gd_out(G1, R1, O1), gd_out(gd_ref(E, R2), R2, O2),
    O1 \== O2.
gd_mismatch(F, type, Name, X, none) :-
    member(X, [_, 3, 2.5, foo, "s", [], [a], f(x)]),
    member(Name, [var, nonvar, atom, integer, number, atomic, compound]),
    gd_call(F, type, [Name, X], G1),
    gd_out(G1, yes, O1), G =.. [Name, X], gd_out(gd_test(G), yes, O2),
    O1 \== O2.

%% falling through to the next clause, a bound left side, an integer on the
%% left, a variable a guard makes and the goals after it read
gd_cls(X, small) :- X < 10.
gd_cls(X, medium) :- X < 100.
gd_cls(_, large).
gd_eq(X, Y) :- X is Y + 1.
gd_four(Y) :- 4 is Y + 1.
gd_fresh(X, L) :- Y is X * 2, Z is Y + 1, L = [Y, Z].
gd_loop(0) :- !.
gd_loop(N) :- N > 0, N1 is N - 1, gd_loop(N1).

gd_inferences(G, I) :-
    statistics(inferences, I0), call(G), statistics(inferences, I1), I is I1 - I0.

guards :-
    section('guards: the arithmetic a body starts with, run as it is entered'),
    findall(K-N-X-Y, ( member(K, [bin, cmp, un, type]), gd_mismatch(gd, K, N, X, Y) ), L1),
    check('every operator and test answers as the step answers, errors included', L1, []),
    findall(C2, ( member(X2, [5, 50, 500]), gd_cls(X2, C2) ), L2),
    check('a guard that fails sends the call on to the next clause', L2,
          [small, medium, large, medium, large, large]),
    findall(T3, ( member(A3-B3, [4-3, 5-3, 4.0-3]), ( gd_eq(A3, B3) -> T3 = yes ; T3 = no ) ), L3),
    check('an is/2 whose left is bound compares, as unification does', L3, [yes, no, no]),
    findall(T4, ( member(B4, [3, 2]), ( gd_four(B4) -> T4 = yes ; T4 = no ) ), L4),
    check('...and an integer on its left the same', L4, [yes, no]),
    gd_fresh(3, L5), gd_fresh(3, L5b),
    check('a variable a guard makes is read by the goals after it', L5-L5b, [6, 7]-[6, 7]),
    %% 1.9.0 counted these, goal by goal, and so does this engine
    gd_inferences(gd_loop(1000), I6), gd_inferences(gd_loop(1000), I6b),
    check('each guard is still an inference', I6-I6b, 3004-3004),
    gd_inferences(findall(C7, ( member(X7, [5, 50, 500]), gd_cls(X7, C7) ), _), I7),
    check('a guard that fails is one too', I7, 23),
    %% an inference limit stops at the same goal whether it falls before,
    %% among or after the guards: 1.9.0's answers for every ceiling to 12
    findall(L8-U8-R8, ( between(1, 12, L8), call_metered(gd_loop(3), L8, U8, R8) ), M8),
    findall(L9-U9-inference_limit_exceeded, ( between(1, 11, L9), U9 is L9 + 1 ), E8a),
    append(E8a, [12-12-true], E8),
    check('an inference limit stops where it always stopped', M8, E8).

%% ENVIRONMENTS (Stages 5 and 6). A body with a construct among its goals
%% -- an if-then-else, `\+', `once/1', `ignore/1', a disjunction, a `,'
%% inside one -- writes ONE environment when it is entered, after its
%% guards and its first goal, and the goals from there on are reached from
%% it: a call written into the registers from the environment's slots, a
%% cut cut to its barrier, a construct taken apart by the step its goal
%% was, the rest built at entry as they always were. The environment names
%% the clause's compiled code, so a clause retracted while its body runs
%% goes on running the code it was entered with -- the logical update view
%% the copied body gave -- and a compaction of the store keys that code
%% again rather than freeing it.
:- dynamic ev_r/1.
:- dynamic ev_big/0.
ev_s(1, 2).
ev_t(2, 1).
ev_a(1).
ev_d(_).
ev_e(X) :- throw(boom(X)).
ev_c(R) :- ev_a(X), ( ev_d(X) -> catch(ev_e(X), E, R = caught(E)) ; R = none ).
ev_c2(R) :- ev_a(X), ( ev_e(X) ; true ), R = no.
ev_c3(R) :- ev_a(X), catch(ev_e(X), boom(Y), true), ( ev_d(Y) -> R = Y ; R = none ).
ev_k(X) :- ev_m(X), !, ( ev_d(X) -> true ; true ).
ev_k(none).
ev_m(1). ev_m(2).
ev_n.
ev_body(1, ( ev_n -> true ; true )) :- !.
ev_body(N, (ev_n, B)) :- N1 is N - 1, ev_body(N1, B).
%% THE CONSTRUCTS AS UNITS (Stage 6): a cut in a condition cuts the
%% condition alone, one in a branch the clause; a disjunction leaves its
%% other arm; `\+', `once/1' and `ignore/1' are if-then-elses; and a body
%% that starts with guards makes its environment after them.
ev_o(X) :- ev_a(_), ( ev_m(X), !, X > 1 -> true ; X = none ).
ev_p(X) :- ev_a(_), ( ev_d(x) -> ev_m(X), ! ; true ).
ev_p(other).
ev_q(X) :- ev_a(_), ( ev_m(X) ; X = 3 ), X > 0.
ev_u(X, Y) :- ev_m(X), \+ X = 2, once(ev_m(Y)), ignore(fail).
ev_g(X, Y) :- X > 0, Z is X * 2, ( Z > 2 -> Y = big(Z) ; Y = small(Z) ).

%% the same program run with environments and without (`COCOLOG_ENV=0',
%% the stage's arm): backtracking into a choice the environment's goals
%% follow, a cut and an if-then-else after the first goal, a term built
%% from variables the later goals made, and the inference count at the end
ev_both([ 'q(1). q(2). q(3). q(4). q(5). q(6).',
          'w(X, Y) :- Y is X * 10.',
          'add1(A, B) :- B is A + 1.',
          'id(A, A).',
          'v(Y, Z) :- add1(Y, Z0), id(Z0, Z).',
          'p(X, Z) :- q(X), w(X, Y), v(Y, Z), Z > 15.',
          's(X) :- q(X), X > 2, !, id(X, _).',
          't(X, Y) :- q(X), ( X > 3 -> id(X, Y) ; Y = small ).',
          'f(T) :- id(T, f(A, B)), A = 1, id(B, 2).',
          'main :- findall(X-Z, p(X, Z), L1), write(L1), nl, s(X2), write(X2), nl,',
          '        findall(X-Y, t(X, Y), L3), write(L3), nl, f(T4), write(T4), nl,',
          '        statistics(inferences, I), write(I), nl.' ]).

%% and one whose bodies start with guards (Stage 6): an environment after
%% them, a guard that cannot decide -- `2.5 > 1' -- building the body from
%% itself as it always did, a cut inside a disjunction, and a stop at every
%% ceiling to thirty in a recursion like the lookup benchmark's
ev_both6([ 'r(1). r(2). r(3). r(4). r(5).',
           'id(A, A).',
           'g1(X, Y) :- X > 2, ( r(X) -> Y = yes ; Y = no ).',
           'g2(X, L) :- X1 is X + 1, X1 > 0, ( id(X1, L) ; L = alt(X1) ).',
           'g4(X, Y) :- X > 1, ( X > 2 -> Y = a ; Y = b ).',
           'g5(X, Y) :- X >= 0, \\+ X =:= 3, ( r(X), ! ; Y = none ), id(X, Y).',
           'g9(X, Y) :- X > 0, Z is X * 3, ( Z > 9, !, Y = big ; Y = small(Z) ).',
           'g9(_, other).',
           'probe(0, _, A, A) :- !.',
           'probe(M, N, A0, A) :- K is ((M * 37) mod N) + 1, ( r(K) -> A1 is A0 + K ; A1 = A0 ),',
           '                      M1 is M - 1, probe(M1, N, A1, A).',
           'main :- findall(X-Y, (r(X), g1(X, Y)), L1), write(L1), nl,',
           '        findall(L, g2(3, L), L2), write(L2), nl,',
           '        findall(Y, g4(2.5, Y), L4), write(L4), nl,',
           '        findall(X-Y, (member(X, [0,1,2,3,4,7]), g5(X, Y)), L5), write(L5), nl,',
           '        findall(X-Y, (member(X, [0, 1, 5]), g9(X, Y)), L9), write(L9), nl,',
           '        probe(50, 7, 0, P), write(P), nl,',
           '        findall(Lm-U, (between(1, 30, Lm), call_metered(probe(3, 7, 0, _), Lm, U, _)), M),',
           '        write(M), nl, statistics(inferences, I), write(I), nl.' ]).

%% FILE run both ways, its two outputs into ON and OFF
ev_run_both(File, On, Off) :-
    cocolog(C),
    sh_join([C, ' -s ', File, ' 2>&1'], OnCmd), proc_run(OnCmd, 120000, OnOut, _),
    sh_join(['COCOLOG_ENV=0 ', C, ' -s ', File, ' 2>&1'], OffCmd), proc_run(OffCmd, 120000, OffOut, _),
    atom_codes(On, OnOut), atom_codes(Off, OffOut).

environments(D) :-
    section('environments: the goals after a body\'s first, reached from one record'),
    assertz((ev_r(X1) :- retract((ev_r(_) :- _)), garbage_collect,
                         ( ev_s(X1, Y1) -> ev_t(Y1, X1) ; X1 = none ))),
    ev_r(R1),
    check('a body whose clause is retracted as it runs, the store compacted, runs on', R1, 1),
    ( clause(ev_r(_), _) -> T1 = still ; T1 = gone ),
    check('...and the clause is gone', T1, gone),
    ev_c(R2),
    check('a catch after a goal reached from the environment catches', R2, caught(boom(1))),
    catch(ev_c2(_), E3, true),
    check('a throw from a call reached from it reaches the catch outside', E3, boom(1)),
    ev_c3(R4),
    check('the goals after a catch that recovered are reached from it', R4, 1),
    findall(X5, ev_k(X5), L5),
    check('a cut among them cuts to the clause\'s barrier', L5, [1]),
    %% 1.9.2's counts, goal by goal, but for the literal `true' and `=/2'
    %% that take no step since 1.12.2 (one less for each run): a body of
    %% more than 64 goals keeps the one `,' step its overflow was
    ev_body(65, B6), assertz((ev_big :- B6)),
    gd_inferences(ev_big, I6), gd_inferences(ev_big, I6b),
    check('a body of 65 goals counts the inferences it counted', I6-I6b, 71-71),
    gd_inferences(findall(X7, ev_k(X7), _), I7),
    check('...a cut reached from the environment too', I7, 10),
    gd_inferences(ev_c3(_), I8),
    check('...and a catch', I8, 10),
    findall(X10, ev_o(X10), L10),
    check('a cut in a condition cuts the condition, not the clause', L10, [none]),
    findall(X11, ev_p(X11), L11),
    check('a cut in a branch cuts the clause', L11, [1]),
    findall(X12, ev_q(X12), L12),
    check('a disjunction leaves its other arm to come back to', L12, [1, 2, 3]),
    findall(X13-Y13, ev_u(X13, Y13), L13),
    check('\\+, once/1 and ignore/1 answer as they did', L13, [1-1]),
    findall(X14-Y14, ( member(X14, [0, 1, 2]), ev_g(X14, Y14) ), L14),
    check('a body that starts with guards makes its environment after them', L14,
          [1-small(2), 2-big(4)]),
    gd_inferences(findall(X15, ev_o(X15), _), I15a),
    gd_inferences(findall(X15b, ev_p(X15b), _), I15b),
    gd_inferences(findall(X15c, ev_q(X15c), _), I15c),
    gd_inferences(findall(X15d-Y15d, ev_u(X15d, Y15d), _), I15d),
    gd_inferences(findall(X15e-Y15e, ( member(X15e, [0, 1, 2]), ev_g(X15e, Y15e) ), _), I15e),
    check('each construct counts the inferences it counted, its own step among them',
          [I15a, I15b, I15c, I15d, I15e], [11, 12, 13, 18, 23]),
    %% an inference limit stops at the same goal whether it falls among the
    %% guards, at a construct or inside one of its arms: 1.9.2's answers, but
    %% for ev_g/2's `Y = big(Z)', which takes no step since 1.12.2
    findall(L16-U16-R16, ( between(1, 9, L16), call_metered(ev_g(2, _), L16, U16, R16) ), M16),
    findall(L16e-U16e-inference_limit_exceeded, ( between(1, 6, L16e), U16e is L16e + 1 ), E16a),
    append(E16a, [7-7-true, 8-7-true, 9-7-true], E16),
    check('an inference limit stops where it always stopped, among guards and constructs', M16, E16),
    findall(L17-U17-R17, ( between(1, 12, L17), call_metered(ev_q(_), L17, U17, R17) ), M17),
    findall(L17e-U17e-inference_limit_exceeded, ( between(1, 5, L17e), U17e is L17e + 1 ), E17a),
    findall(L17t-6-true, between(6, 12, L17t), E17b),
    append(E17a, E17b, E17),
    check('...and in a disjunction that leaves a choice', M17, E17),
    atom_concat(D, '/both.pl', F9),
    ev_both(Lines9), fixture(F9, Lines9),
    ev_run_both(F9, A9, B9),
    check('a program answers and counts the same with environments and without', A9, B9),
    atom_codes(W9, "[2-21,3-31,4-41,5-51,6-61]\n3\n[1-small,2-small,3-small,4-4,5-5,6-6]\nf(1,2)\n"),
    ( atom_concat(W9, _, A9) -> T9 = yes ; T9 = A9 ),
    check('...and the answers are the ones it gave', T9, yes),
    atom_concat(D, '/both6.pl', F18),
    ev_both6(Lines18), fixture(F18, Lines18),
    ev_run_both(F18, A18, B18),
    check('so does one whose bodies start with guards', A18, B18),
    atom_codes(W18, "[3-yes,4-yes,5-yes]\n[4,alt(4)]\n[a]\n[1-1,2-2,4-4]\n[0-other,1-small(3),1-other,5-big]\n108\n[1-2,2-3,3-4,4-5,5-6,6-7,7-8,8-9,9-10,10-11,11-12,12-13,13-14,14-15,15-16,16-17,17-18,18-19,19-20,20-21,21-22,22-22,23-22,24-22,25-22,26-22,27-22,28-22,29-22,30-22]\n1075\n"),
    %% (probe/4's `A1 = A0' and the program's `Y = yes' and the like are no
    %% inference since 1.12.2: the probe costs 22, and the count was 1134;
    %% between/3's answers cost one inference fewer since 3.0.0, and the
    %% count was 1107; since 3.1.0 -s loads its file and then asks main/0
    %% apart, as swipl's -g main does, so the conjunction and use_module/1
    %% are no longer counted with main's: 1105; since 3.22.0 between/3
    %% counts its answers down, one guard fewer each, and its last leaves
    %% no choice point to retry: 1075)
    check('...and its answers, stops and count are 1.9.2\'s', A18, W18).

%% THE BUILTINS IN PLACE (Stage 7). A later goal of a body that makes an
%% environment, when it is a core builtin, is done where it stands: `is/2',
%% the six comparisons and the type tests run as Stage 4's guard program
%% over the environment's slots, `=/2', `==/2' and `\==/2' read their two
%% sides out of the slots, and any other builtin is called by its row on
%% the term built at entry -- each the one step its goal was. The guards'
%% families again, each goal after a construct so that it is one of its
%% environment's units, held to the step goal by goal, errors included.
ip_bin(plus, X, Y, R) :- once(true), R is X + Y.
ip_bin(minus, X, Y, R) :- once(true), R is X - Y.
ip_bin(times, X, Y, R) :- once(true), R is X * Y.
ip_bin(intdiv, X, Y, R) :- once(true), R is X // Y.
ip_bin(div, X, Y, R) :- once(true), R is X div Y.
ip_bin(mod, X, Y, R) :- once(true), R is X mod Y.
ip_bin(rem, X, Y, R) :- once(true), R is X rem Y.
ip_bin(min, X, Y, R) :- once(true), R is min(X, Y).
ip_bin(max, X, Y, R) :- once(true), R is max(X, Y).
ip_bin(shr, X, Y, R) :- once(true), R is X >> Y.
ip_bin(shl, X, Y, R) :- once(true), R is X << Y.
ip_bin(and, X, Y, R) :- once(true), R is X /\ Y.
ip_bin(or, X, Y, R) :- once(true), R is X \/ Y.
ip_bin(xor, X, Y, R) :- once(true), R is X xor Y.
ip_bin(nest, X, Y, R) :- once(true), R is (X * 31 + Y) mod 1000003 - min(X, -Y).

ip_un(neg, X, R) :- once(true), R is -X.
ip_un(pos, X, R) :- once(true), R is +(X).
ip_un(not, X, R) :- once(true), R is \X.
ip_un(abs, X, R) :- once(true), R is abs(X).
ip_un(sign, X, R) :- once(true), R is sign(X).

ip_cmp(lt, X, Y) :- once(true), X < Y.
ip_cmp(gt, X, Y) :- once(true), X > Y.
ip_cmp(le, X, Y) :- once(true), X =< Y.
ip_cmp(ge, X, Y) :- once(true), X >= Y.
ip_cmp(eq, X, Y) :- once(true), X =:= Y.
ip_cmp(ne, X, Y) :- once(true), X =\= Y.
ip_cmp(sum, X, Y) :- once(true), X + 1 > Y - 1.

ip_type(var, X) :- once(true), var(X).
ip_type(nonvar, X) :- once(true), nonvar(X).
ip_type(atom, X) :- once(true), atom(X).
ip_type(integer, X) :- once(true), integer(X).
ip_type(number, X) :- once(true), number(X).
ip_type(atomic, X) :- once(true), atomic(X).
ip_type(compound, X) :- once(true), compound(X).

%% the two sides, in place and through the step, over every pair of
%% values and the pairs that share a variable; what they bound is
%% compared as a variant, its variables numbered in order
ip_sides(eq, X, Y) :- once(true), X = Y.
ip_sides(same, X, Y) :- once(true), X == Y.
ip_sides(diff, X, Y) :- once(true), X \== Y.
ip_sref(eq, X, Y) :- gd_test(X = Y).
ip_sref(same, X, Y) :- gd_test(X == Y).
ip_sref(diff, X, Y) :- gd_test(X \== Y).

ip_svalues([_, 1, a, 2.5, "s", [], f(_), f(1), f(_, a), [1, 2], [_|_], g(f(a))]).

ip_spair(X-Y) :- ip_svalues(Vs), member(X, Vs), member(Y, Vs).
ip_spair(P) :- member(P, [A-A, f(A)-f(A), f(A, B)-f(B, A), f(A, A)-f(1, B), [A|B]-[1, 2]]).

ip_bound(G, T, Out) :-
    (   call(G)
    ->  copy_term(T, C), term_variables(C, Vs), ip_number(Vs, 0), Out = yes(C)
    ;   Out = no
    ).
ip_number([], _).
ip_number([v(N)|T], N) :- N1 is N + 1, ip_number(T, N1).

ip_sides_mismatch(Op, P) :-
    ip_spair(P), member(Op, [eq, same, diff]),
    copy_term(P, X1-Y1), copy_term(P, X2-Y2),
    ip_bound(ip_sides(Op, X1, Y1), X1-Y1, O1), ip_bound(ip_sref(Op, X2, Y2), X2-Y2, O2),
    O1 \== O2.

%% a variable a guard makes, and two a unification makes, read by the
%% goals after them; a guard that fails sending the call on; a loop
ip_fresh(X, L) :- once(true), Y is X * 2, Z is Y + 1, L = [Y, Z].
ip_struct(T, L) :- once(true), T = f(A, B), L = [B, A].
ip_cls(X, small) :- once(true), X < 10.
ip_cls(X, medium) :- once(true), X < 100.
ip_cls(_, large).
ip_loop(0) :- !.
ip_loop(N) :- once(true), N > 0, N1 is N - 1, ip_loop(N1).
ip_len(X, N) :- once(true), atom_length(X, N).

%% a program run with the builtins in place and without (`COCOLOG_INPLACE=0',
%% the stage's arm): guards that pass, fail and cannot decide -- a float,
%% an unbound variable, an atom -- two sides over a structure a guard
%% reads, builtins called by their row and raising, a stop at every ceiling
%% to forty, the count, and an error nothing catches
ip_both([ 'q(1). q(2). q(3). q(4).',
          'g(X, Y) :- q(X), ( X > 1 -> Y is X * 10 ; Y = small ), Y \\== 20.',
          's(T, L) :- once(true), T = f(A, B), A == 1, ( B = 2 -> L = yes(A, B) ; L = no ).',
          'l(A, N) :- once(true), atom_length(A, N), N >= 3.',
          'd(X, R) :- once(true), R is X / 2, R > 1.',
          'c(X, R) :- once(true), X = [H|T], atom(H), functor(R, H, 2), arg(1, R, T), arg(2, R, z).',
          'e(G, F) :- catch(G, error(F, _), true), ( var(F) -> F = none ; true ).',
          'main :- findall(X-Y, g(X, Y), L1), write(L1), nl,',
          '        findall(T-L, ( member(T, [f(1, 2), f(1, 3), f(2, 2), g(1)]), s(T, L) ), L2), write(L2), nl,',
          '        findall(A-N, ( member(A, [ab, abc, abcd]), l(A, N) ), L3), write(L3), nl,',
          '        findall(X-R, ( member(X, [1, 3, 4.0, 5]), d(X, R) ), L4), write(L4), nl,',
          '        findall(R, c([k, a, b], R), L5), write(L5), nl,',
          '        findall(F, ( member(G, [l(_, _), d(_, _), d(foo, _), c(_, _), c([1], _)]), e(G, F) ), L6),',
          '        write(L6), nl,',
          '        findall(Lm-U-Rm, ( between(1, 40, Lm), call_metered(findall(X-Y, g(X, Y), _), Lm, U, Rm) ), M),',
          '        write(M), nl,',
          '        statistics(inferences, I), write(I), nl,',
          '        l(_, _).' ]).

in_place(D) :-
    section('builtins in place: a later goal\'s arithmetic, tests and unification'),
    findall(K-N-X-Y, ( member(K, [bin, cmp, un, type]), gd_mismatch(ip, K, N, X, Y) ), L1),
    check('every operator and test at a later position answers as the step answers, errors included', L1, []),
    findall(Op-P, ip_sides_mismatch(Op, P), L2),
    check('=, == and \\== from the slots bind and answer as the step', L2, []),
    ip_fresh(3, L3), ip_struct(T3, L3b), T3 = f(1, 2),
    check('the variables they make are read by the goals after them', L3-L3b, [6, 7]-[2, 1]),
    findall(C4, ( member(X4, [5, 50, 500]), ip_cls(X4, C4) ), L4),
    check('a guard in place that fails sends the call on to the next clause', L4,
          [small, medium, large, medium, large, large]),
    catch(ip_len(_, _), error(E5, _), true),
    check('a builtin called in place raises as it did, to the catch outside', E5, instantiation_error),
    %% 1.9.4 counted these, unit by unit, and so does this engine -- but for
    %% the `true' of once(true) and a unification, no inference since 1.12.2
    %% (one each of ip_loop/1's turns: 7004 then)
    gd_inferences(ip_loop(1000), I6), gd_inferences(ip_loop(1000), I6b),
    check('each one is still an inference', I6-I6b, 6004-6004),
    gd_inferences(findall(C7, ( member(X7, [5, 50, 500]), ip_cls(X7, C7) ), _), I7),
    gd_inferences(ip_fresh(3, _), I7b), gd_inferences(ip_struct(_, _), I7c),
    gd_inferences(ip_len(abc, _), I7d),
    %% ([47, 10, 9, 8] through 1.12.1, when the six `true's and three `=' were)
    check('the one that fails too, and the builtins; a unification is none', [I7, I7b, I7c, I7d], [41, 8, 6, 7]),
    findall(L8-U8-R8, ( between(1, 18, L8), call_metered(ip_loop(2), L8, U8, R8) ), M8),
    findall(L8e-U8e-inference_limit_exceeded, ( between(1, 14, L8e), U8e is L8e + 1 ), E8a),
    append(E8a, [15-15-true, 16-15-true, 17-15-true, 18-15-true], E8),
    check('an inference limit stops where it always stopped', M8, E8),
    atom_concat(D, '/both7.pl', F9),
    ip_both(Lines9), fixture(F9, Lines9),
    cocolog(C),
    sh_join([C, ' -s ', F9, ' 2>&1; echo "exit $?"'], OnCmd), proc_run(OnCmd, 120000, OnOut, _),
    sh_join(['COCOLOG_INPLACE=0 ', C, ' -s ', F9, ' 2>&1; echo "exit $?"'], OffCmd), proc_run(OffCmd, 120000, OffOut, _),
    atom_codes(A9, OnOut), atom_codes(B9, OffOut),
    check('a program answers, raises, stops and counts the same in place and not', A9, B9),
    atom_codes(W9, "[1-small,3-30,4-40]\n[f(1,2)-yes(1,2),f(1,3)-no]\n[abc-3,abcd-4]\n[3-1.5,4.0-2.0,5-2.5]\n[k([a,b],z)]\n[instantiation_error,instantiation_error,type_error(evaluable,foo/0)]\n"),
    ( atom_concat(W9, _, A9) -> T9 = yes ; T9 = A9 ),
    %% but for what is not a function, named by its indicator since 1.10.6
    check('...and its answers are 1.9.4\'s', T9, yes),
    %% the error, then its backtrace (1.10.17), which the two runs above
    %% wrote alike
    %% (1164: between/3's answers one inference fewer since 3.0.0, and the
    %% message names atom_length/2; 1162 since 3.1.0, -s asking main/0 apart
    %% from its file's load; 1122 since 3.22.0, between/3 counting its
    %% answers down)
    W9e = '1122\nERROR: -s main: atom_length/2: Arguments are not sufficiently instantiated\nERROR: In:\n',
    ( sub_atom(A9, _, _, _, W9e), atom_concat(_, 'exit 2\n', A9) -> T9e = yes ; T9e = A9 ),
    check('...as are its count and the error nothing caught', T9e, yes).

%% THE FUSED GUARD WORDS (1.9.6). A guard in place whose two operands are
%% each a slot or an integer constant -- `X is A op B' over `+', `-' and
%% `*', and the six comparisons -- is one word and its two operands
%% (AG_ISX, AG_CMPX), its unit a GUARDX, where the stack program dispatched
%% four. Held to the step as Stage 7's families are, errors included, with
%% a constant on either side and on both, the same variable twice and the
%% integers' edges, where the arithmetic wraps as the step's does; what it
%% cannot decide -- a float, an atom, an unbound variable -- it hands to the
%% step as its term. The arm is `COCOLOG_FUSE=0'.
fx_bin(plus, X, Y, R) :- once(true), R is X + Y.
fx_bin(minus, X, Y, R) :- once(true), R is X - Y.
fx_bin(times, X, Y, R) :- once(true), R is X * Y.
fx_bin(addc, X, _, R) :- once(true), R is X + 7.
fx_bin(subc, X, _, R) :- once(true), R is 7 - X.
fx_bin(mulc, _, Y, R) :- once(true), R is -3 * Y.
fx_bin(negc, X, _, R) :- once(true), R is X - -5.
fx_bin(bigc, X, _, R) :- once(true), R is X + 1152921504606846975.
fx_bin(cc, _, _, R) :- once(true), R is 6 * 7.
fx_bin(same, X, _, R) :- once(true), R is X + X.
fx_bin(sq, _, Y, R) :- once(true), R is Y * Y.
fx_bin(flt, X, _, R) :- once(true), R is X + 2.5.

fx_expr(plus, X, Y, X + Y).        fx_expr(minus, X, Y, X - Y).
fx_expr(times, X, Y, X * Y).       fx_expr(addc, X, _, X + 7).
fx_expr(subc, X, _, 7 - X).        fx_expr(mulc, _, Y, -3 * Y).
fx_expr(negc, X, _, X - -5).       fx_expr(bigc, X, _, X + 1152921504606846975).
fx_expr(cc, _, _, 6 * 7).          fx_expr(same, X, _, X + X).
fx_expr(sq, _, Y, Y * Y).          fx_expr(flt, X, _, X + 2.5).

fx_cmp(lt, X, Y) :- once(true), X < Y.
fx_cmp(gt, X, Y) :- once(true), X > Y.
fx_cmp(le, X, Y) :- once(true), X =< Y.
fx_cmp(ge, X, Y) :- once(true), X >= Y.
fx_cmp(eq, X, Y) :- once(true), X =:= Y.
fx_cmp(ne, X, Y) :- once(true), X =\= Y.
fx_cmp(ltc, X, _) :- once(true), X < 3.
fx_cmp(gtc, _, Y) :- once(true), 3 > Y.
fx_cmp(lec, X, _) :- once(true), X =< -7.
fx_cmp(gec, _, Y) :- once(true), -7 >= Y.
fx_cmp(eqc, X, _) :- once(true), X =:= 7.
fx_cmp(nec, _, Y) :- once(true), 7 =\= Y.
fx_cmp(cc, _, _) :- once(true), 3 >= 3.
fx_cmp(ccf, _, _) :- once(true), 3 < 2.
fx_cmp(same, X, _) :- once(true), X < X.
fx_cmp(sameq, _, Y) :- once(true), Y =:= Y.
fx_cmp(flt, X, _) :- once(true), X < 2.5.

fx_cexpr(lt, X, Y, X < Y).         fx_cexpr(gt, X, Y, X > Y).
fx_cexpr(le, X, Y, X =< Y).        fx_cexpr(ge, X, Y, X >= Y).
fx_cexpr(eq, X, Y, X =:= Y).       fx_cexpr(ne, X, Y, X =\= Y).
fx_cexpr(ltc, X, _, X < 3).        fx_cexpr(gtc, _, Y, 3 > Y).
fx_cexpr(lec, X, _, X =< -7).      fx_cexpr(gec, _, Y, -7 >= Y).
fx_cexpr(eqc, X, _, X =:= 7).      fx_cexpr(nec, _, Y, 7 =\= Y).
fx_cexpr(cc, _, _, 3 >= 3).        fx_cexpr(ccf, _, _, 3 < 2).
fx_cexpr(same, X, _, X < X).       fx_cexpr(sameq, _, Y, Y =:= Y).
fx_cexpr(flt, X, _, X < 2.5).

%% a left side already bound -- compared, as unification compares -- and
%% one the guard binds that is also an operand
fx_left(eq, X, Y) :- once(true), X is Y + 1.
fx_left(self, X, _) :- once(true), X is X * 1.
fx_left(four, _, Y) :- once(true), 4 is Y + 1.
fx_lexpr(eq, X, Y, X is Y + 1).
fx_lexpr(self, X, _, X is X * 1).
fx_lexpr(four, _, Y, 4 is Y + 1).

fx_values([-7, 0, 3, 7, 1099511627776, 1152921504606846975, -1152921504606846976, 2.5, foo, _,
           1152921504606846976, 9223372036854775807, -9223372036854775808]).

fx_out(G, T, Out) :- catch(ip_bound(G, T, Out), error(F, _), Out = error(F)).

fx_mismatch(bin, Name, X, Y) :-
    fx_values(Vs), member(X, Vs), member(Y, Vs), fx_expr(Name, X, Y, E),
    gd_out(fx_bin(Name, X, Y, R1), R1, O1), gd_out(gd_ref(E, R2), R2, O2),
    O1 \== O2.
fx_mismatch(cmp, Name, X, Y) :-
    fx_values(Vs), member(X, Vs), member(Y, Vs), fx_cexpr(Name, X, Y, E),
    gd_out(fx_cmp(Name, X, Y), yes, O1), gd_out(gd_test(E), yes, O2),
    O1 \== O2.
fx_mismatch(left, Name, X0, Y0) :-
    fx_values(Vs), member(X0, Vs), member(Y0, Vs),
    copy_term(X0-Y0, X1-Y1), copy_term(X0-Y0, X2-Y2), fx_lexpr(Name, X2, Y2, E),
    fx_out(fx_left(Name, X1, Y1), X1-Y1, O1), fx_out(gd_test(E), X2-Y2, O2),
    O1 \== O2.

%% a body of four fused guards, and a loop that calls it
fx_k(X, R) :- once(true), 3 < X, R is 6 * 7, X =< 100, R =:= 42.
fx_kl(3) :- !.
fx_kl(N) :- fx_k(N, _), N1 is N - 1, fx_kl(N1).

%% a program run fused and not: guards that pass, fail and cannot decide,
%% a bound left side, the step's errors, a stop at every ceiling to thirty,
%% the count, and an error nothing catches
fx_both([ 'q(1). q(2). q(3). q(4).',
          'a(X, R) :- q(X), ( X > 2 -> R is 7 - X ; R is X * 3 ), R =\\= 6.',
          'b(X, Y, R) :- once(true), R is X + Y, 3 < R, R =< 1000000.',
          'c(X) :- once(true), R = 10, R is X + 6.',
          'k(R) :- once(true), R is 6 * 7, 42 =:= R.',
          'w(X, R) :- once(true), R is X * X.',
          'e(G, F) :- catch(G, error(F, _), true), ( var(F) -> F = none ; true ).',
          'main :- findall(X-R, a(X, R), L1), write(L1), nl,',
          '        findall(X-Y-R, ( member(X-Y, [1-1, 2-3, 2.5-1, 999999-2]), b(X, Y, R) ), L2), write(L2), nl,',
          '        findall(X, ( member(X, [4, 5, 4.0]), c(X) ), L3), write(L3), nl,',
          '        k(R4), write(R4), nl,',
          '        findall(R, ( member(X, [1000, -3, 7]), w(X, R) ), L5), write(L5), nl,',
          '        findall(F, ( member(G, [b(_, 1, _), b(foo, 1, _), c(_), w(a, _)]), e(G, F) ), L6), write(L6), nl,',
          '        findall(Lm-U-Rm, ( between(1, 30, Lm), call_metered(findall(X-R, a(X, R), _), Lm, U, Rm) ), M),',
          '        write(M), nl,',
          '        statistics(inferences, I), write(I), nl,',
          '        b(_, 2, _).' ]).

fused(D) :-
    section('fused guard words: a guard in place over two slots or constants, as one word'),
    findall(K-N-X-Y, ( member(K, [bin, cmp, left]), fx_mismatch(K, N, X, Y) ), L1),
    check('every fused operator and comparison answers as the step answers, errors included', L1, []),
    findall(T2, ( member(A2-B2, [4-3, 5-3, 4.0-3, a-3, f(x)-3]), ( fx_left(eq, A2, B2) -> T2 = yes ; T2 = no ) ), L2),
    check('a fused is/2 whose left is bound compares, as unification does', L2, [yes, no, no, no, no]),
    findall(T3, ( member(B3, [3, 2]), ( fx_left(four, _, B3) -> T3 = yes ; T3 = no ) ), L3),
    check('...and one with an integer on its left, which is not fused, the same', L3, [yes, no]),
    %% (once(true)'s `true' is no inference since 1.12.2: 11-1071 then)
    gd_inferences(fx_k(5, _), I4), gd_inferences(fx_kl(100), I4b),
    check('each fused word is still an inference', I4-I4b, 10-974),
    findall(L5-U5-R5, ( between(1, 12, L5), call_metered(fx_k(5, _), L5, U5, R5) ), M5),
    findall(L5e-U5e-inference_limit_exceeded, ( between(1, 8, L5e), U5e is L5e + 1 ), E5a),
    append(E5a, [9-9-true, 10-9-true, 11-9-true, 12-9-true], E5),
    check('an inference limit stops where it always stopped', M5, E5),
    findall(L6-U6-R6, ( between(1, 12, L6), call_metered(fx_k(200, _), L6, U6, R6) ), M6),
    findall(L6e-U6e-inference_limit_exceeded, ( between(1, 6, L6e), U6e is L6e + 1 ), E6a),
    findall(L6f-7-failed, between(7, 12, L6f), E6b),
    append(E6a, E6b, E6),
    check('...and where a fused guard fails', M6, E6),
    atom_concat(D, '/both8.pl', F7),
    fx_both(Lines7), fixture(F7, Lines7),
    cocolog(C),
    sh_join([C, ' -s ', F7, ' 2>&1; echo "exit $?"'], OnCmd), proc_run(OnCmd, 120000, OnOut, _),
    sh_join(['COCOLOG_FUSE=0 ', C, ' -s ', F7, ' 2>&1; echo "exit $?"'], OffCmd), proc_run(OffCmd, 120000, OffOut, _),
    atom_codes(A7, OnOut), atom_codes(B7, OffOut),
    check('a program answers, raises, stops and counts the same fused and not', A7, B7),
    atom_codes(W7, "[1-3,3-4,4-3]\n[2-3-5,2.5-1-3.5]\n[4]\n42\n[1000000,9,49]\n[instantiation_error,type_error(evaluable,foo/0),instantiation_error,type_error(evaluable,a/0)]\n"),
    ( atom_concat(W7, _, A7) -> T7 = yes ; T7 = A7 ),
    %% but for what is not a function, named by its indicator since 1.10.6
    check('...and its answers are 1.9.5\'s', T7, yes),
    %% the error, then its backtrace (1.10.17), which the two runs above
    %% wrote alike
    %% (836: between/3's answers one inference fewer since 3.0.0; 834 since
    %% 3.1.0, -s asking main/0 apart from its file's load; 804 since 3.22.0,
    %% between/3 counting its answers down)
    W7e = '804\nERROR: -s main: is/2: Arguments are not sufficiently instantiated\nERROR: In:\n',
    ( sub_atom(A7, _, _, _, W7e), atom_concat(_, 'exit 2\n', A7) -> T7e = yes ; T7e = A7 ),
    check('...as are its count and the error nothing caught', T7e, yes).

%% ---- setarg/3, nb_setarg/3 and nb_current/2 (1.12.0) ----------------------
%%
%% SWI 9.0.4's answers, asked of it: the errors in its order (the index
%% before the term, and an atom a failure but [] a type error), what
%% backtracking takes back -- setarg/3's write, through the trail's value
%% entry -- and what it leaves -- nb_setarg/3's, whose copy the marks are
%% raised over -- and nb_current/2, a failure where nb_getval/2 raises, and
%% enumerating with its key unbound. Then the same writes in a child under
%% the collector at every 2000 cells, and under the freeze's torture.

ma_try(G, R) :- catch(( G -> R = yes ; R = no ), error(E, _), R = E).

mutable(D) :-
    section('setarg/3, nb_setarg/3 and nb_current/2: SWI\'s answers, backtracking, the collector'),
    findall(R1, ( member(G1, [setarg(a, foo, z), setarg(0, 3, z), setarg(_, 3, z), setarg(-1, 3, z),
                              setarg(1, 1.5, z), setarg(1, [], z), setarg(1, foo, z), setarg(5, f(a), z),
                              setarg(1.0, f(a), z), setarg(-1, _, z), setarg(0, _, z), setarg(1, _, z)]),
                  ma_try(G1, R1) ), L1),
    check('setarg/3 checks the index, then the term, as SWI does', L1,
          [type_error(integer, a), no, instantiation_error, domain_error(not_less_than_zero, -1),
           type_error(compound, 1.5), type_error(compound, []), no, no,
           type_error(integer, 1.0), domain_error(not_less_than_zero, -1), no, instantiation_error]),
    findall(R2, ( member(G2, [nb_setarg(a, foo, z), nb_setarg(0, 3, z), nb_setarg(1, 1.5, z),
                              nb_setarg(1, [], z), nb_setarg(1, _, z), nb_setarg(-1, f(a), z),
                              nb_setarg(2, f(a), z)]),
                  ma_try(G2, R2) ), L2),
    check('...and nb_setarg/3 the same', L2,
          [type_error(integer, a), no, type_error(compound, 1.5), type_error(compound, []),
           instantiation_error, domain_error(not_less_than_zero, -1), no]),
    T3a = f(a), ( setarg(1, T3a, b), setarg(1, T3a, c), fail ; true ),
    T3b = f(a), ( nb_setarg(1, T3b, b), fail ; true ),
    T3c = f(a), ( nb_setarg(1, T3c, g(_)), fail ; true ),
    check('backtracking takes back setarg/3\'s writes, newest first, and leaves nb_setarg/3\'s', [T3a, T3b], [f(a), f(b)]),
    ( T3c = f(g(V3)), var(V3) -> R3 = yes ; R3 = T3c ),
    check('...a copy among them, its variable fresh', R3, yes),
    T4a = f(a), findall(x, setarg(1, T4a, h(1, 2)), _),
    T4b = f(a), findall(x, nb_setarg(1, T4b, h(1, 2)), _),
    T4c = f(a), \+ \+ setarg(1, T4c, k([1, 2])),
    T4d = f(a), \+ \+ nb_setarg(1, T4d, k([1, 2])),
    T4e = f(a), catch(( setarg(1, T4e, m(q)), throw(x) ), x, true),
    T4f = f(a), catch(( nb_setarg(1, T4f, m(q)), throw(x) ), x, true),
    check('...the same out of findall/3, \\+ and a throw', [T4a, T4b, T4c, T4d, T4e, T4f],
          [f(a), f(h(1, 2)), f(a), f(k([1, 2])), f(a), f(m(q))]),
    T5 = f(0), findall(X5, ( member(I5, [1, 2, 3]), setarg(1, T5, I5), arg(1, T5, X5) ), L5),
    check('each solution sees its own write, and after them all none', L5-T5, [1, 2, 3]-f(0)),
    T6 = c(0), ( between(1, 1000, I6), arg(1, T6, C6a), C6b is C6a + I6, nb_setarg(1, T6, C6b), fail ; true ),
    S7 = state(X7), ( member(X7, [3, 1, 4, 1, 5]), arg(1, S7, M7a), M7b is max(M7a, X7), nb_setarg(1, S7, M7b), fail ; arg(1, S7, Max7) ),
    ( var(X7) -> R7 = Max7 ; R7 = bound(X7) ),
    check('a counter, and SWI\'s aggregate_all(max(X), ...) keeping its state while X is bound and unbound', T6-R7, c(500500)-5),
    T8a = f(a, b), setarg(1, T8a, Q8), Q8 = 5,
    T8b = f(a), nb_setarg(1, T8b, g(W8)), W8 = 1,
    T8c = f(a), nb_setarg(1, T8c, B8), B8 = 1,
    T8d = f(a), ( nb_setarg(1, T8d, B8d), B8d = 1, fail ; true ),
    L8 = [1, 2, 3], setarg(1, L8, x),
    ( T8b = f(g(V8b)), var(V8b), T8d = f(V8d), var(V8d) -> R8 = yes ; R8 = T8b-T8d ),
    check('setarg/3 links its value; nb_setarg/3 copies a compound and links a variable, as SWI does', [T8a, T8c, L8, R8],
          [f(5, b), f(1), [x, 2, 3], yes]),
    %% NOT SWI'S, and said so in lib/solve.cicili: SWI makes X in f(X)'s
    %% argument and answers X == z
    T9 = f(X9), setarg(1, T9, z),
    ( var(X9) -> R9 = unbound ; R9 = X9 ),
    T9b = f(a), setarg(1, T9b, g(T9b)),
    ( cyclic_term(T9b) -> R9b = cyclic ; R9b = T9b ),
    check('the argument cell is written, not a variable it names, and a term may be made to hold itself', R9-R9b, unbound-cyclic),
    nb_setval(ma_k1, 1), nb_setval(ma_k2, f(x)),
    findall(R10, ( member(G10, [nb_current(ma_k1, 1), nb_current(ma_k1, 2), nb_current(ma_nope, _),
                                nb_current(1, _), nb_current(f(x), _)]),
                   ma_try(G10, R10) ), L10),
    check('nb_current/2 answers a global, fails for none, and names a key that is no atom', L10,
          [yes, no, no, type_error(atom, 1), type_error(atom, f(x))]),
    findall(K11-V11, ( nb_current(K11, V11), memberchk(K11, [ma_k1, ma_k2]) ), L11),
    findall(K11b, nb_current(K11b, f(x)), L11b),
    check('...and enumerates them with its key unbound, in the order made', L11-L11b, [ma_k1-1, ma_k2-f(x)]-[ma_k2]),
    %% nb_delete/1 (3.68.0): the globals after the one it takes keep the
    %% order they were made in, and the value it orphans is counted dead,
    %% so a big one is given back at the delete, not at the next growth
    nb_setval(md_k1, 1), nb_setval(md_k2, 2), nb_setval(md_k3, 3), nb_delete(md_k1),
    findall(K15, ( nb_current(K15, _), memberchk(K15, [md_k1, md_k2, md_k3]) ), L15),
    check('nb_delete/1 leaves the other globals in the order they were made', L15, [md_k2, md_k3]),
    numlist(1, 1500000, B16), nb_setval(md_big, B16), statistics(store_used, U16a),
    nb_delete(md_big), statistics(store_used, U16b),
    ( U16b * 2 < U16a -> R16 = given_back ; R16 = kept(U16a, U16b) ),
    check('...and the value it takes is dead at once: a big one compacts the store', R16, given_back),
    gd_inferences(nb_current(ma_k1, _), I12a), gd_inferences(nb_getval(ma_k1, _), I12b),
    gd_inferences(catch(nb_getval(ma_k1, _), _, true), I12c),
    %% each count carries the call/1 and the statistics/2 that measure it
    D12a is I12a - I12b, D12c is I12c - I12b,
    check('a bound key is one inference, as nb_getval/2 is, where catch/3 around it is three', [D12a, D12c], [0, 2]),
    atom_concat(D, '/setarg.pl', F13),
    fixture(F13, [
        'go :- T1 = c(s(0, [])), ( between(1, 20000, I), arg(1, T1, s(C0, _)), C is C0 + I, nb_setarg(1, T1, s(C, [I])), fail ; true ), writeq(T1), nl,',
        '      T2 = f(0), between(1, 3000, J), setarg(1, T2, g(J, [J, J])), J >= 3000, !, writeq(T2), nl,',
        '      T3 = f(a), ( setarg(1, T3, b), numlist(1, 5000, L3), length(L3, _), garbage_collect, fail ; true ), writeq(T3), nl,',
        '      T4 = f(a), findall(x, ( nb_setarg(1, T4, g([1, 2, 3])), numlist(1, 5000, _), garbage_collect ), _), writeq(T4), nl,',
        '      T5 = f(a), ( member(Z, [1, 2]), nb_setarg(1, T5, k(Z, [Z])), numlist(1, 3000, _), garbage_collect, Z >= 2 -> true ; true ), writeq(T5), nl,',
        '      statistics(heap_collections, N), ( N > 0 -> writeq(collected) ; writeq(none) ), nl.'
    ]),
    cocolog(C13),
    W13 = 'c(s(200010000,[20000]))\nf(g(3000,[3000,3000]))\nf(a)\nf(g([1,2,3]))\nf(k(2,[2]))\n',
    findall(Env13-O13, ( member(Env13, ['', 'COCOLOG_GC_CELLS=2000 ', 'COCOLOG_GC_CELLS=2000 COCOLOG_KMAT=2 ']),
                          sh_join([Env13, C13, ' run ', F13, ' go 2>&1'], Cmd13),
                          proc_run(Cmd13, 120000, Out13, _), atom_codes(O13, Out13) ), L13),
    atom_concat(W13, 'collected\n', W13c),
    check('in a child: the writes come back the same with no collection forced, under the collector at every 2000 cells, and under the freeze\'s torture', L13,
          [''-W13c, 'COCOLOG_GC_CELLS=2000 '-W13c, 'COCOLOG_GC_CELLS=2000 COCOLOG_KMAT=2 '-W13c]),
    mutable_frozen(D).

%% A FROZEN MACHINE CARRIES ITS TRAIL, value entries among them: a machine
%% started over a store and stepped 50 inferences at a time is frozen and
%% thawed some sixty times, the writes of each `member/2' branch on its
%% trail at every freeze, and each is put back as the branch fails
mutable_frozen(D) :-
    atom_concat(D, '/frozen.pl', F14), atom_concat(D, '/frozen-kb', K14),
    fixture(F14, [
        'go :- T = f(a), ( member(X, [1,2,3]), setarg(1, T, g(X)), spin(200), X >= 3 -> true ; true ), arg(1, T, A), write(A), nl,',
        '      T2 = f(a), ( member(Y, [1,2]), setarg(1, T2, h(Y)), spin(200), fail ; true ), write(T2), nl,',
        '      T3 = f(a), ( member(Z, [1,2]), nb_setarg(1, T3, k(Z, [Z])), spin(200), fail ; true ), write(T3), nl.',
        'spin(0) :- !.',
        'spin(N) :- M is N - 1, spin(M).'
    ]),
    cocolog(C14),
    sh_join([C14, ' --embed ', K14, ' consult ', F14, ' >/dev/null 2>&1; ',
             C14, ' --embed ', K14, ' --steps 50 start m go >/dev/null 2>&1; i=0; ',
             'while [ $i -lt 200 ]; do o=$(', C14, ' --embed ', K14, ' --steps 50 step m 2>&1); ',
             'printf ''%s\\n'' "$o" | grep -v ''^m: \\|^  [0-9]*\\. ''; ',
             'case "$o" in *finished*) echo "steps $i" >&2; break;; esac; i=$((i+1)); done'], Cmd14),
    proc_run(Cmd14, 300000, Out14, _), atom_codes(O14, Out14),
    check('a machine frozen and thawed at every 50 inferences puts each write back as its branch fails', O14,
          'g(3)\nf(a)\nf(k(2,[2]))\n').

%% ---- a ground global read without a copy (1.12.1) --------------------------
%%
%% nb_getval/2 copies a value as the block the store holds it in, and hands
%% a ground value's copy out shared for as long as it lives, as SWI hands
%% out its globals: SWI 9.0.4's answers to setarg/3 and nb_setarg/3 on it,
%% and to its counter idiom, but for a value with a variable, which is a
%% fresh copy at every read here (SWI shares that too). A copy that
%% backtracking, findall/3, \+, a throw or a window's wind-back takes away
%% is copied again, and nb_setarg/3 into one keeps it; a load's directive
%% keeps it -- each followed by enough new cells to write over a copy
%% wrongly kept, and a collection; and a repeated read costs the same
%% whatever the value's size.

sg_churn :- numlist(1, 3000, L), length(L, _).

shared_globals(D) :-
    section('a ground global read without a copy: SWI\'s answers, and the copy kept'),
    %% each step's answer copied as it stands: the reads are one term
    nb_setval(sg_k, f(a)), nb_getval(sg_k, A1), nb_getval(sg_k, B1), setarg(1, A1, z), copy_term(B1, S1a),
    nb_getval(sg_k, C1), copy_term(C1, S1b),
    ( nb_getval(sg_k, A1b), setarg(1, A1b, q), fail ; true ), nb_getval(sg_k, C1b), copy_term(C1b, S1c),
    nb_getval(sg_k, D1), nb_setarg(1, D1, w), nb_getval(sg_k, E1), copy_term(E1, S1d),
    ( nb_getval(sg_k, D1b), nb_setarg(1, D1b, v), fail ; true ), nb_getval(sg_k, E1b), copy_term(E1b, S1e),
    check('setarg/3 and nb_setarg/3 on what nb_getval/2 handed out change the global, as SWI\'s do',
          [S1a, S1b, S1c, S1d, S1e], [f(z), f(z), f(z), f(w), f(v)]),
    nb_setval(sg_cnt, c(0)),
    forall(between(1, 10, _), ( nb_getval(sg_cnt, Cn2), arg(1, Cn2, N2a), N2b is N2a + 1, nb_setarg(1, Cn2, N2b) )),
    nb_getval(sg_cnt, Cnt2),
    findall(F3, nb_getval(sg_k, F3), [F3a]), nb_getval(sg_k, F3b), setarg(1, F3b, r),
    nb_setval(sg_k, f(b)), nb_getval(sg_k, F3c),
    check('...SWI\'s counter, a findall/3 copy, and a value set again', [Cnt2, F3a, F3b, D1, F3c],
          [c(10), f(v), f(r), f(r), f(b)]),
    nb_setval(sg_t, g(_)), nb_getval(sg_t, T4a), T4a = g(1), nb_getval(sg_t, T4b),
    ( T4b = g(V4), var(V4) -> R4 = fresh ; R4 = T4b ),
    check('a value with a variable in it is copied at every read, as it always was (SWI shares it)', R4, fresh),
    Z11 = f(Z11), atom_string(s, Str11),
    nb_setval(sg_v, h(X11, X11, _, 1.5, Str11, [x, y|X11], -7)), nb_setval(sg_z, k(Z11)),
    nb_getval(sg_v, h(A11, B11, C11, F11, S11, L11, I11)), nb_getval(sg_z, k(Z11b)),
    ( A11 == B11, var(A11), A11 \== C11, L11 = [x, y|T11], T11 == A11 -> V11 = shared ; V11 = wrong ),
    ( string(S11), S11 == Str11 -> S11b = string ; S11b = S11 ),
    ( cyclic_term(Z11b), Z11b = f(Z11c), Z11c = f(_) -> Z11d = cyclic ; Z11d = Z11b ),
    check('...a value read as its block: its variables shared as they were set, a float, a string, an integer, a cyclic term',
          [V11, F11, S11b, I11, Z11d], [shared, 1.5, string, -7, cyclic]),
    W5 = [p(1, a), p(2, b), p(3, c)],
    nb_setval(sg_f, W5), findall(x, nb_getval(sg_f, _), _), sg_churn, nb_getval(sg_f, V5a),
    nb_setval(sg_n, W5), \+ \+ nb_getval(sg_n, _), sg_churn, nb_getval(sg_n, V5b),
    nb_setval(sg_b, W5), ( nb_getval(sg_b, _), fail ; true ), sg_churn, nb_getval(sg_b, V5c),
    nb_setval(sg_c, W5), catch(( nb_getval(sg_c, _), throw(x) ), x, true), sg_churn, nb_getval(sg_c, V5d),
    garbage_collect, sg_churn, nb_getval(sg_f, V5e),
    check('the copy first read in findall/3, \\+, a failed branch and a throw is the value still, after new cells and a collection',
          [V5a, V5b, V5c, V5d, V5e], [W5, W5, W5, W5, W5]),
    W12 = [q(1), q(2), q(3)], nb_setval(sg_g, W12),
    ( member(_, [a, b]), nb_getval(sg_g, _), garbage_collect, sg_churn, fail ; true ),
    sg_churn, nb_getval(sg_g, V12),
    check('...a copy read after a choice point, a collection, then backtracking to the choice point: copied again',
          V12, W12),
    nb_setval(sg_p, c(0)),
    ( between(1, 5, I13), nb_getval(sg_p, C13), ( I13 =:= 1 -> garbage_collect ; true ),
      arg(1, C13, N13a), N13b is N13a + 1, nb_setarg(1, C13, N13b), fail
    ; true ),
    sg_churn, nb_getval(sg_p, F13),
    check('...a counter whose copy a collection moved, written in a failure-driven loop', F13, c(5)),
    %% the condition runs over its choice point, a barrier older than the copy
    nb_setval(sg_s, f(a)),
    (   nb_getval(sg_s, A15), sg_churn, garbage_collect, sg_churn,
        nb_getval(sg_s, B15), setarg(1, A15, z), copy_term(B15, C15)
    ->  true
    ;   C15 = none
    ),
    check('...a copy read before a collection is the term read after it (its sentinel moved with the trail)',
          C15, f(z)),
    nb_setval(sg_w, [a, b, c, d, e, f, g, h]),
    '$trace_window'(sg_spin(50), [ask(( nb_getval(sg_w, L6), L6 = [a|_] ), H6)], _, _),
    sg_churn, nb_getval(sg_w, V6),
    check('...and the copy a window\'s question read first', H6-V6, true-[a, b, c, d, e, f, g, h]),
    T14 = f(a, b),
    '$trace_window'(sg_spin(50), [ask(( nb_setarg(1, T14, g([1, 2, 3])), true ), H14)], _, _),
    sg_churn, copy_term(T14, C14),
    check('nb_setarg/3 in a window\'s question, into a term older than the window: the copy outlives the window\'s wind-back',
          H14-C14, true-f(g([1, 2, 3]), b)),
    gd_inferences(nb_getval(sg_w, _), I7),
    check('a read is still one inference (with the call/1 and the statistics/2 that measure it)', I7, 3),
    atom_concat(D, '/sg-load.pl', F8),
    fixture(F8, [
        ':- nb_setval(dk, f([1,2,3,4,5])).',
        ':- nb_getval(dk, _).',
        ':- numlist(1, 3000, L), length(L, _).',
        ':- initialization((numlist(1, 3000, L), length(L, _))).',
        'go :- nb_getval(dk, V), writeq(V), nl.'
    ]),
    atom_concat(D, '/sg-loop.pl', F9),
    fixture(F9, [
        'go :- nb_setval(g1, [e(1, alpha), e(2, beta), e(3, gamma)]), nb_setval(g2, cnt(0)), loop(300),',
        '      nb_getval(g1, A), writeq(A), nl, nb_getval(g2, B), writeq(B), nl,',
        '      statistics(heap_collections, N), ( N > 0 -> writeq(collected) ; writeq(none) ), nl.',
        'loop(0) :- !.',
        'loop(N) :- nb_getval(g1, L), length(L, Len), ( member(e(I, _), L), I > Len, fail ; true ),',
        '           numlist(1, 50, Junk), sum_list(Junk, _), garbage_collect,',
        '           nb_getval(g2, C), arg(1, C, K0), K is K0 + 1, nb_setarg(1, C, K),',
        '           ( N mod 100 =:= 0 -> nb_getval(g1, L1), nb_setval(g1, [e(N, x)|L1]) ; true ),',
        '           N1 is N - 1, loop(N1).'
    ]),
    cocolog(C8),
    findall(E8-O8, ( member(E8, ['', 'COCOLOG_GC_CELLS=2000 ', 'COCOLOG_GC_CELLS=2000 COCOLOG_KMAT=2 ']),
                     sh_join([E8, C8, ' run ', F8, ' go 2>&1; ', E8, C8, ' run ', F9, ' go 2>&1'], Cmd8),
                     proc_run(Cmd8, 120000, Out8, _), atom_codes(O8, Out8) ), L8),
    W8 = 'f([1,2,3,4,5])\n[e(100,x),e(200,x),e(300,x),e(1,alpha),e(2,beta),e(3,gamma)]\ncnt(300)\ncollected\n',
    check('in a child: a copy read in one directive and kept through the next, and three hundred turns of reads, settings and a counter, the same plain, under the collector at every 2000 cells and under the freeze\'s torture',
          L8, [''-W8, 'COCOLOG_GC_CELLS=2000 '-W8, 'COCOLOG_GC_CELLS=2000 COCOLOG_KMAT=2 '-W8]),
    atom_concat(D, '/sg-time.pl', F10),
    fixture(F10, [
        'go :- numlist(1, 3000, L0), findall(e(X, word), member(X, L0), L), nb_setval(t, L), loop(200000), write(done), nl.',
        'loop(0) :- !.',
        'loop(K) :- nb_getval(t, _), K1 is K - 1, loop(K1).'
    ]),
    %% 1.12.0 read the 15 000 cells 200 000 times in about 20 s; one copy
    %% and 200 000 shared reads take about 30 ms
    last_line_of(F10, go, 10000, G10),
    check('200 000 reads of a value of 3 000 entries in less than ten seconds', G10, done).

%% ONE STEP FOR A SMALL BUILTIN, NONE FOR `true' AND `=/2' (1.12.2).
%% length/2, nth0/3, nth1/3, last/2, reverse/2 and atomic_list_concat/2,3
%% are C rows in every mode that answers once -- through 1.12.1 a clause
%% around '$len', '$nth0', '$rev', '$last' or '$atom_join' made each 2 to
%% 13 steps -- and the modes that can answer again are the clauses they
%% were (last/2's, a partial list, swipl's clause since 3.0.1: through
%% 3.0.0 the row failed it). A literal `true' and `=/2' are no inference,
%% as in SWI, wherever they stand: called, in a body, in an environment,
%% in a nested engine.
%% They are still steps of the clock a window numbers its goals by
%% (test/window.pl): statistics/2, call_metered/4, call_limited/3 and
%% `cocolog step' leave them out, and a limit in inferences lets them by.
ss_t(X) :- true, X = a, Y = b, true, Y == b.
ss_e(X, Y) :- atom(a), ( X = a -> true ; true ), Y = b, Y == b.
ss_f :- findall(X, ss_t(X), _).
ss_w(N) :- with_output_to(atom(_), ss_t(_)), findall(X, ss_t(X), _), call_metered(ss_t(_), 10, N, _).

small_steps :-
    section('one step for a small builtin, none for true and =/2'),
    gd_inferences(atom(a), B1),
    Gs1 = [ length([a, b, c], _), length(_, 3), length([a|_], 3), length([a, b], 2),
            nth0(1, [a, b, c], _), nth1(2, [a, b, c], _), last([a, b, c], _),
            reverse([a, b, c], _), atomic_list_concat([a, b, c], _),
            atomic_list_concat([a, b], '-', _), atomic_list_concat(_, '-', 'a-b'),
            atomic_list_concat([a, _], '-', 'a-b') ],
    findall(G1-I1, ( member(G1, Gs1), gd_inferences(G1, I1), I1 =\= B1 ), L1),
    check('each mode that answers once costs what atom/1 costs (with the call/1 and the statistics/2 that measure it)',
          B1-L1, 3-[]),
    findall(N2a, ( length(_, N2a), N2a >= 2, ! ), M2a),
    findall(N2b, ( length([a|_], N2b), N2b >= 3, ! ), M2b),
    findall(I2c-E2c, nth1(I2c, [a, b, c], E2c), M2c),
    findall(I2d, nth0(I2d, [a, b, a], a), M2d),
    findall(R2e, ( reverse([a, b|T2e], R2e), T2e = [x|_], ! ), M2e),
    check('...and each that can answer again enumerates as its clauses did',
          [M2a, M2b, M2c, M2d, M2e], [[2], [3], [1-a, 2-b, 3-c], [0, 2], [[x, b, a]]]),
    findall(N2f, ( last(L2f, z), length(L2f, N2f), N2f >= 3, ! ), M2f),
    findall(T2g-X2g, ( last([a|T2g], X2g), T2g = [b|_], ! ), M2g),
    findall(N2h, ( last([a, b|T2h], _), length(T2h, N2h), N2h >= 2, ! ), M2h),
    check('...and so does last/2 of a partial list, as swipl\'s: an unbound one, [a|T], [a, b|T]',
          [M2f, M2g, M2h], [[3], [[b]-b], [2]]),
    gd_inferences(true, I3a), gd_inferences(_ = a, I3b), gd_inferences(ss_t(_), I3c),
    gd_inferences(ss_e(_, _), I3d), gd_inferences(ss_w(_), I3e),
    %% beside the call/1 and the statistics/2: ss_t/1 and its `==/2';
    %% ss_e/2, atom/1, the if-then-else and the cut its `->' makes; ss_w/1,
    %% the three builtins, each ss_t/1's two and each nested engine's last
    %% step ([3, 3, 8, 10, 27] through 1.12.1)
    check('a literal true and =/2 are no inference: called, in a body, in an environment, in a nested engine',
          [I3a, I3b, I3c, I3d, I3e], [2, 2, 4, 7, 15]),
    findall(L4-U4-R4, ( between(1, 4, L4), call_metered(ss_t(_), L4, U4, R4) ), M4),
    findall(L4b-R4b, ( between(1, 4, L4b), call_limited(ss_t(_), L4b, R4b) ), M4b),
    check('a limit in inferences lets them by: the least limit that succeeds is the count',
          M4-M4b, [1-2-inference_limit_exceeded, 2-3-inference_limit_exceeded, 3-3-true, 4-3-true]-
                  [1-inference_limit_exceeded, 2-inference_limit_exceeded, 3-true, 4-true]),
    findall(L5-U5-R5, ( member(L5, [5, 6]), call_metered(ss_f, L5, U5, R5) ), M5),
    findall(L5b-U5b-R5b, ( member(L5b, [13, 14]), call_metered(ss_w(_), L5b, U5b, R5b) ), M5b),
    check('...and a nested engine spends its caller\'s inferences, not its steps',
          M5-M5b, [5-6-inference_limit_exceeded, 6-6-true]-[13-14-inference_limit_exceeded, 14-14-true]).

%% THE TWO SHIFTS BY ANY COUNT (1.14.0, cicilang's report). A C shift by a
%% count of 64 or more, or by a negative count, is UNDEFINED (C11 6.5.7/3),
%% and both this box's x86-64 and an aarch64 one take the count modulo 64:
%% `1 >> 64' answered 1, `1 << 1000000' answered 1, `1 >> -1' answered
%% `1 >> 63'. The answers are SWI's, as far as a 64-bit integer carries
%% them, and the three paths that evaluate arithmetic must all give them:
%% the step (gd_ref/2, whose first goal is not arithmetic), the GUARDS a
%% body starts with (gd_bin/4), and a goal done IN PLACE from an
%% environment (ip_bin/4).
%%
%% Each row is A, the count, and the answer. Every one of these is swipl
%% 9.0.4's own answer except `ovf': a left shift that loses a bit, where
%% swipl makes a bignum and cocolog, whose integers are 64 bits (2.0.0),
%% raises evaluation_error(int_overflow). Through 1.15.0 a cell kept 61
%% bits and those rows answered 0, as `1 << 61' did.
sh_row(shr, 1, 64, 0).
sh_row(shr, 1, 128, 0).
sh_row(shr, 1, 1000000, 0).
sh_row(shr, 255, 64, 0).
sh_row(shr, 5, 65, 0).
sh_row(shr, -5, 64, -1).
sh_row(shr, -256, 66, -1).
sh_row(shr, -1, 1000000, -1).
sh_row(shr, 0, 64, 0).
%% the counts C already answered for, 0 to 63, unmoved
sh_row(shr, 7, 1, 3).
sh_row(shr, -7, 1, -4).
sh_row(shr, 1, 63, 0).
sh_row(shr, -1, 63, -1).
sh_row(shr, -5, 63, -1).
%% a negative count shifts the other way, as SWI's does
sh_row(shr, 1, -1, 2).
sh_row(shr, 8, -2, 32).
sh_row(shr, -5, -1, -10).
%% ...and one whose magnitude is past 63 is the other direction's rule
sh_row(shr, 1, -64, ovf).       % SWI says 2^64
sh_row(shr, -1, -1000000, ovf).
sh_row(shr, 0, -1000000, 0).
sh_row(shl, 1, 64, ovf).        % SWI, unbounded, says 2^64
sh_row(shl, 1, 65, ovf).
sh_row(shl, 1, 1000000, ovf).
sh_row(shl, 255, 64, ovf).
sh_row(shl, -256, 66, ovf).
sh_row(shl, 0, 64, 0).
sh_row(shl, 7, 1, 14).
sh_row(shl, -7, 1, -14).
sh_row(shl, 1, 40, 1099511627776).
sh_row(shl, 1, 61, 2305843009213693952).
sh_row(shl, 1, 62, 4611686018427387904).
sh_row(shl, 1, 63, ovf).        % SWI says 2^63: one past the largest
sh_row(shl, -1, 63, -9223372036854775808).
sh_row(shl, 3, 62, ovf).
sh_row(shl, 1, -1, 0).
sh_row(shl, 4, -1, 2).
sh_row(shl, -1, -1, -1).
sh_row(shl, 1, -64, 0).
sh_row(shl, -1, -64, -1).

shifts :-
    section('the two shifts take any count, and a negative one shifts the other way'),
    findall(Op1-A1-N1-Got1-Want1,
            ( sh_row(Op1, A1, N1, W1), i6_want(W1, Want1), sh_expr(Op1, A1, N1, E1),
              gd_out(gd_ref(E1, R1), R1, Got1), Got1 \== Want1 ),
            L1),
    check('the step answers as SWI does, as far as 64 bits carry it', L1, []),
    findall(Op2-A2-N2-Got2-Want2,
            ( sh_row(Op2, A2, N2, W2), i6_want(W2, Want2),
              gd_out(gd_bin(Op2, A2, N2, R2), R2, Got2), Got2 \== Want2 ),
            L2),
    check('...a guard the same, run as the clause is entered', L2, []),
    findall(Op3-A3-N3-Got3-Want3,
            ( sh_row(Op3, A3, N3, W3), i6_want(W3, Want3),
              gd_out(ip_bin(Op3, A3, N3, R3), R3, Got3), Got3 \== Want3 ),
            L3),
    check('...and a goal done in place from an environment', L3, []),
    %% a float count is still a type error, and the shift of a float too,
    %% naming the float (1.15.0; through 1.14.0 heap cell 0, below)
    findall(O5, ( member(E5, [1 >> 1.0, 1.0 >> 1, 1 << 1.0, 1.0 << 1]),
                  gd_out(gd_ref(E5, R5), R5, O5) ), L5),
    check('a float is still a type error on either side', L5,
          [error(type_error(integer, 1.0)), error(type_error(integer, 1.0)),
           error(type_error(integer, 1.0)), error(type_error(integer, 1.0))]).

sh_expr(shr, A, N, A >> N).
sh_expr(shl, A, N, A << N).

%% WHAT IS NOT AN INTEGER IS NAMED BY ITS VALUE (1.15.0, cicilang's report).
%% Every function that takes integers alone -- `//', div, mod, rem, gcd,
%% the two shifts, the bitwise four, msb -- raised type_error(integer, P)
%% with P heap cell 0, whatever the machine had put there first: under -s
%% the loaded file's path. swipl names the float, the LEFT operand when
%% both are, and the value an expression came to, not the expression; and
%% msb/1 of an integer under 1 is outside its domain. Each row is swipl
%% 9.0.4's own answer (the context, which cocolog leaves unbound, apart).
ni_row(intdiv, 7.0, 2, type_error(integer, 7.0)).
ni_row(intdiv, 7, 2.0, type_error(integer, 2.0)).
ni_row(intdiv, 7.0, 0, type_error(integer, 7.0)).
ni_row(intdiv, 7, 0.0, type_error(integer, 0.0)).
ni_row(div, 7.0, 2, type_error(integer, 7.0)).
ni_row(div, 7, 2.5, type_error(integer, 2.5)).
ni_row(mod, 7.5, 2, type_error(integer, 7.5)).
ni_row(mod, 7, 2.0, type_error(integer, 2.0)).
ni_row(rem, 7.5, 2, type_error(integer, 7.5)).
ni_row(rem, 7, 2.0, type_error(integer, 2.0)).
ni_row(shr, 1.5, 1, type_error(integer, 1.5)).
ni_row(shr, 1, 1.5, type_error(integer, 1.5)).
ni_row(shr, 1.5, 2.5, type_error(integer, 1.5)).
ni_row(shl, 1.5, 1, type_error(integer, 1.5)).
ni_row(shl, 2, 2.0, type_error(integer, 2.0)).
ni_row(and, 1.0, 3, type_error(integer, 1.0)).
ni_row(or, 1, 3.0, type_error(integer, 3.0)).
ni_row(xor, 1.0, 3, type_error(integer, 1.0)).
ni_row(xor, 1, 3.5, type_error(integer, 3.5)).

%% the ones only the step evaluates: gcd and msb have no guard, and an
%% expression under an operator is the step's to evaluate first
ni_step(gcd(4.0, 2), type_error(integer, 4.0)).
ni_step(gcd(4, 2.0), type_error(integer, 2.0)).
ni_step(\ 1.5, type_error(integer, 1.5)).
ni_step(msb(1.5), type_error(integer, 1.5)).
ni_step(msb(2.0), type_error(integer, 2.0)).
ni_step(msb(0), domain_error(not_less_than_one, 0)).
ni_step(msb(-3), domain_error(not_less_than_one, -3)).
ni_step((1.0 + 0.5) >> 1, type_error(integer, 1.5)).
ni_step(7 mod (4 / 8), type_error(integer, 0.5)).

integers_only :-
    section('what is not an integer is named by its value'),
    findall(N1-X1-Y1-O1,
            ( ni_row(N1, X1, Y1, F1), gd_expr(N1, X1, Y1, E1),
              gd_out(gd_ref(E1, R1), R1, O1), O1 \== error(F1) ),
            L1),
    check('the step names the float, the left one first, as swipl does', L1, []),
    findall(N2-X2-Y2-O2,
            ( ni_row(N2, X2, Y2, F2),
              gd_out(gd_bin(N2, X2, Y2, R2), R2, O2), O2 \== error(F2) ),
            L2),
    check('...a guard the same, which hands a float to the step', L2, []),
    findall(N3-X3-Y3-O3,
            ( ni_row(N3, X3, Y3, F3),
              gd_out(ip_bin(N3, X3, Y3, R3), R3, O3), O3 \== error(F3) ),
            L3),
    check('...and a goal done in place from an environment', L3, []),
    findall(E4-O4,
            ( ni_step(E4, F4), gd_out(gd_ref(E4, R4), R4, O4), O4 \== error(F4) ),
            L4),
    check('gcd, the complement and msb, and an operand that is an expression', L4, []),
    gd_out(gd_un(not, 2.5, R5), R5, O5),
    gd_out(ip_un(not, 2.5, R5b), R5b, O5b),
    check('the complement of a float names it in a guard and in place', O5-O5b,
          error(type_error(integer, 2.5))-error(type_error(integer, 2.5))).


%% 64-BIT INTEGERS (2.0.0). A cell's payload keeps 60 bits (59 and a sign);
%% an integer past them is BOXED, a cell of its own tag naming an entry of
%% the machine's integer table, as a float is -- canonical by range, so two
%% INT cells are equal exactly when their words are and an INT never equals
%% a BIG. Arithmetic is 64 bits on every path, and a result past them raises
%% evaluation_error(int_overflow) where swipl, unbounded, makes a bignum:
%% that is the one answer here (`ovf') that is not swipl 9.0.4's own.
%% Through 1.15.0 a result wrapped at 61 bits with no word said
%% (`1152921504606846975 + 1' was the least integer) and a literal past
%% them was refused by the reader. Each binary row is held to the step,
%% to a guard run as the clause is entered, and to a goal done in place;
%% the three over `+', `-' and `*' to the fused word as well.
i6_want(ovf, error(evaluation_error(int_overflow))) :- !.
i6_want(W, W).

i6_bin(plus, 1152921504606846975, 1, 1152921504606846976).
i6_bin(minus, 1152921504606846976, 1, 1152921504606846975).
i6_bin(minus, -1152921504606846976, 1, -1152921504606846977).
i6_bin(plus, -1152921504606846977, 1, -1152921504606846976).
i6_bin(plus, 9223372036854775807, 1, ovf).
i6_bin(minus, -9223372036854775808, 1, ovf).
i6_bin(minus, 0, -9223372036854775808, ovf).
i6_bin(minus, 9223372036854775807, 9223372036854775807, 0).
i6_bin(plus, -9223372036854775808, 9223372036854775807, -1).
i6_bin(times, 3037000499, 3037000499, 9223372030926249001).
i6_bin(times, 3037000500, 3037000500, ovf).
i6_bin(times, 4611686018427387904, 2, ovf).
i6_bin(times, 4611686018427387904, -2, -9223372036854775808).
i6_bin(times, -4611686018427387904, 2, -9223372036854775808).
i6_bin(times, -4611686018427387905, 2, ovf).
i6_bin(times, 1152921504606846976, 8, ovf).
i6_bin(times, 1152921504606846976, 7, 8070450532247928832).
i6_bin(times, 1152921504606846975, 8, 9223372036854775800).
i6_bin(times, -1152921504606846976, 8, -9223372036854775808).
i6_bin(times, -1, -9223372036854775808, ovf).
i6_bin(intdiv, -9223372036854775808, -1, ovf).
i6_bin(div, -9223372036854775808, -1, ovf).
i6_bin(mod, -9223372036854775808, -1, 0).
i6_bin(rem, -9223372036854775808, -1, 0).
i6_bin(intdiv, 9223372036854775807, -1, -9223372036854775807).
i6_bin(intdiv, -9223372036854775808, 2, -4611686018427387904).
i6_bin(div, -9223372036854775808, 7, -1317624576693539402).
i6_bin(mod, -9223372036854775808, 7, 6).
i6_bin(mod, 9223372036854775807, -9223372036854775808, -1).
i6_bin(rem, 9223372036854775807, 10, 7).
i6_bin(shl, 1, 62, 4611686018427387904).
i6_bin(shl, 1, 63, ovf).
i6_bin(shl, -1, 63, -9223372036854775808).
i6_bin(shr, 9223372036854775807, 1, 4611686018427387903).
i6_bin(shr, -9223372036854775808, 63, -1).
i6_bin(shr, -9223372036854775808, 64, -1).
i6_bin(shr, 9223372036854775807, -1, ovf).
i6_bin(and, 9223372036854775807, 1152921504606846976, 1152921504606846976).
i6_bin(or, -9223372036854775808, 1, -9223372036854775807).
i6_bin(xor, 9223372036854775807, -1, -9223372036854775808).
i6_bin(min, 9223372036854775807, 9223372036854775806, 9223372036854775806).
i6_bin(max, -9223372036854775808, -9223372036854775807, -9223372036854775807).

i6_un(neg, -9223372036854775808, ovf).
i6_un(abs, -9223372036854775808, ovf).
i6_un(neg, 9223372036854775807, -9223372036854775807).
i6_un(neg, 1152921504606846976, -1152921504606846976).
i6_un(neg, -1152921504606846976, 1152921504606846976).
i6_un(not, 9223372036854775807, -9223372036854775808).
i6_un(not, -9223372036854775808, 9223372036854775807).
i6_un(abs, -9223372036854775807, 9223372036854775807).
i6_un(sign, -9223372036854775808, -1).

%% the ones the step alone evaluates: a power, gcd, msb, a float made an
%% integer and an integer made a float, `/'
i6_step(2 ** 60, 1152921504606846976).
i6_step(2 ** 62, 4611686018427387904).
i6_step(2 ** 63 - 1, ovf).                 % swipl: 2**63 is a bignum on the way
i6_step(2 ^ 63, ovf).
i6_step((-2) ^ 63, -9223372036854775808).
i6_step((-2) ^ 64, ovf).
i6_step(7 ^ 22, 3909821048582988049).
i6_step(7 ^ 23, ovf).
i6_step(3 ** 39, 4052555153018976267).
i6_step(3 ** 40, ovf).
i6_step((-1) ^ 9223372036854775807, -1).
i6_step(0 ^ 9223372036854775807, 0).
i6_step(gcd(-9223372036854775808, 0), ovf).
i6_step(gcd(-9223372036854775808, 6), 2).
i6_step(gcd(9223372036854775807, 7), 7).
i6_step(msb(9223372036854775807), 62).
i6_step(msb(4611686018427387904), 62).
i6_step(truncate(9.2e18), 9200000000000000000).
i6_step(truncate(-9.2e18), -9200000000000000000).
i6_step(truncate(9.3e18), ovf).            % swipl: a bignum
i6_step(integer(9.2e18), 9200000000000000000).
i6_step(integer(1.0e19), ovf).
i6_step(round(-9.3e18), ovf).
i6_step(floor(9.2e18), 9200000000000000000).
i6_step(ceiling(9.2e18), 9200000000000000000).
i6_step(truncate(-9223372036854775808.0), -9223372036854775808).
i6_step(integer(1.0Inf), 1.0Inf).          % handed back, as swipl's (2.2.0)
i6_step(truncate(1.5NaN), 1.5NaN).
i6_step(float(9223372036854775807), 9.223372036854776e18).
i6_step(float(-9223372036854775808), -9.223372036854776e18).
i6_step(9223372036854775807 / 7, 1317624576693539401).
i6_step(9223372036854775807 / 9223372036854775807, 1).
i6_step(9223372036854775806 / 2, 4611686018427387903).
i6_step(9223372036854775807 / 2, 4.611686018427388e18).
i6_step(-9223372036854775808 / -1, ovf).
i6_step(9223372036854775807 + 1.0, 9.223372036854776e18).
i6_step(- (-9223372036854775808), ovf).

i6_expr(Op, X, Y, E) :- gd_expr(Op, X, Y, E).
i6_uexpr(Op, X, E) :- gd_uexpr(Op, X, E).

%% the least integer made INSIDE a guard's program, from two cells' values,
%% and then taken where it has no answer in 64 bits: the guard must stop
%% there and leave the goal to the step, which raises
i6_g(1, X, R) :- R is (X * 8) // -1.
i6_g(2, X, R) :- R is -(X * 8).
i6_g(3, X, R) :- R is abs(X * 8).
i6_g(4, X, R) :- R is (X * 8) mod -1.
i6_g(5, X, R) :- R is (X * 8) div -1.
i6_g(6, X, R) :- R is (X * 4) * 2.
i6_g(7, X, R) :- R is (X * 8) - 1.
i6_g(8, X, R) :- R is \(X * 8).
i6_ip(1, X, R) :- once(true), R is (X * 8) // -1.
i6_ip(2, X, R) :- once(true), R is -(X * 8).
i6_ip(3, X, R) :- once(true), R is abs(X * 8).
i6_ip(4, X, R) :- once(true), R is (X * 8) mod -1.
i6_ip(5, X, R) :- once(true), R is (X * 8) div -1.
i6_ip(6, X, R) :- once(true), R is (X * 4) * 2.
i6_ip(7, X, R) :- once(true), R is (X * 8) - 1.
i6_ip(8, X, R) :- once(true), R is \(X * 8).
i6_gexpr(1, X, (X * 8) // -1, ovf).
i6_gexpr(2, X, -(X * 8), ovf).
i6_gexpr(3, X, abs(X * 8), ovf).
i6_gexpr(4, X, (X * 8) mod -1, 0).
i6_gexpr(5, X, (X * 8) div -1, ovf).
i6_gexpr(6, X, (X * 4) * 2, -9223372036854775808).
i6_gexpr(7, X, (X * 8) - 1, ovf).
i6_gexpr(8, X, \(X * 8), 9223372036854775807).

integers_64(D) :-
    section('integers are 64 bits, boxed past the 61 a cell keeps'),
    findall(Op1-X1-Y1-Got1,
            ( i6_bin(Op1, X1, Y1, W1), i6_want(W1, Want1), i6_expr(Op1, X1, Y1, E1),
              gd_out(gd_ref(E1, R1), R1, Got1), Got1 \== Want1 ),
            L1),
    check('the step answers as swipl does, and past 64 bits int_overflow', L1, []),
    findall(Op2-X2-Y2-Got2,
            ( i6_bin(Op2, X2, Y2, W2), i6_want(W2, Want2),
              gd_out(gd_bin(Op2, X2, Y2, R2), R2, Got2), Got2 \== Want2 ),
            L2),
    check('...a guard the same', L2, []),
    findall(Op3-X3-Y3-Got3,
            ( i6_bin(Op3, X3, Y3, W3), i6_want(W3, Want3),
              gd_out(ip_bin(Op3, X3, Y3, R3), R3, Got3), Got3 \== Want3 ),
            L3),
    check('...a goal done in place the same', L3, []),
    findall(Op4-X4-Y4-Got4,
            ( i6_bin(Op4, X4, Y4, W4), memberchk(Op4, [plus, minus, times]), i6_want(W4, Want4),
              gd_out(fx_bin(Op4, X4, Y4, R4), R4, Got4), Got4 \== Want4 ),
            L4),
    check('...and the fused word the same', L4, []),
    findall(Op5-X5-Got5,
            ( i6_un(Op5, X5, W5), i6_want(W5, Want5), i6_uexpr(Op5, X5, E5),
              (   gd_out(gd_ref(E5, R5), R5, Got5)
              ;   gd_out(gd_un(Op5, X5, R5b), R5b, Got5)
              ;   gd_out(ip_un(Op5, X5, R5c), R5c, Got5)
              ),
              Got5 \== Want5 ),
            L5),
    check('a negation, the complement, abs and sign, on all three paths', L5, []),
    findall(E6-Got6,
            ( i6_step(E6, W6), i6_want(W6, Want6), gd_out(gd_ref(E6, R6), R6, Got6),
              Got6 \== Want6 ),
            L6),
    check('a power, gcd, msb, and a float made an integer at 64 bits\' ends', L6, []),
    findall(K7-Got7,
            ( i6_gexpr(K7, -1152921504606846976, E7, W7), i6_want(W7, Want7),
              (   gd_out(gd_ref(E7, R7), R7, Got7)
              ;   gd_out(i6_g(K7, -1152921504606846976, R7b), R7b, Got7)
              ;   gd_out(i6_ip(K7, -1152921504606846976, R7c), R7c, Got7)
              ),
              Got7 \== Want7 ),
            L7),
    check('the least integer made inside a guard, then negated or divided by -1: the step raises', L7, []),
    i6_text, i6_order, i6_kept(D), i6_builtins.

%% THE FLOAT FLAGS (2.2.2), swipl's four. test/files/float_flags.pl holds
%% every answer under them to swipl's; here, what swipl cannot be asked:
%% the directive, which hands any flag but the reader's three to the goal
%% and reports a refusal as an ERROR naming it while the load goes on; a
%% thread made after the goal, whose machine takes the process's default;
%% and a machine frozen after the goal, which keeps its flags (`N') in a
%% process that reckons by swipl's defaults.
float_flags(D) :-
    section('the float flags: the directive, a thread, a frozen machine'),
    atom_concat(D, '/ffd.pl', F1),
    fixture(F1, [ ':- set_prolog_flag(float_overflow, infinity).',
                  ':- set_prolog_flag(float_zero_div, banana).',
                  ':- set_prolog_flag(occurs_check, error).',
                  'main :- X is 10.0 ** 400, current_prolog_flag(float_zero_div, Z), write(X-Z), nl.' ]),
    last_line_of(F1, main, 60000, G1),
    check('a directive sets float_overflow, and the load goes on past two refused', G1, '1.0Inf-error'),
    cocolog(C),
    sh_join([C, ' run ', F1, ' main 2>&1 >/dev/null'], Cmd2), shell(Cmd2, Out2, _),
    findall(W2, ( member(W2-N2, [domain-'Domain error: `flag_value\' expected, found `banana\'',
                                 existence-'prolog_flag `occurs_check\' does not exist']),
                  \+ sub_atom(Out2, _, _, _, N2) ),
            L2),
    check('...each refusal reported in swipl\'s words', L2, []),
    (   catch(use_module(library(thread)), _, fail)
    ->  answer(( set_prolog_flag(float_undefined, nan),
                 channel_new(Ch3), thread_create(( catch(X3 is 0.0 / 0.0, E3, X3 = E3), channel_send(Ch3, X3) ), I3),
                 thread_join(I3, _), channel_recv(Ch3, M3),
                 set_prolog_flag(float_undefined, error) ), M3, G3),
        check('a thread made after set_prolog_flag/2 reckons by it: 0.0 / 0.0 is the NaN', G3, 1.5NaN)
    ;   format("   (library(thread) is not built: sh modules/thread/build.sh)~n", [])
    ),
    atom_concat(D, '/ffz.pl', F4), atom_concat(D, '/ffz-kb', K4),
    fixture(F4, [ 'go :- set_prolog_flag(float_overflow, infinity), spin(3000), X is 10.0 ** 400, write(answer(X)), nl.',
                  'spin(0) :- !.',
                  'spin(N) :- M is N - 1, spin(M).' ]),
    %% `start' makes and freezes the machine and runs nothing: the first
    %% step, of 100 inferences, sets the flag and freezes it again, and the
    %% second, a process that reckons by swipl's defaults, thaws it
    sh_join([C, ' --embed ', K4, ' consult ', F4, ' >/dev/null 2>&1; ',
             C, ' --embed ', K4, ' start ff go >/dev/null 2>&1; ',
             C, ' --embed ', K4, ' --steps 100 step ff >/dev/null 2>&1; ',
             C, ' --embed ', K4, ' --steps 100000 step ff 2>&1'], Cmd4),
    proc_run(Cmd4, 120000, Out4, _),
    ( re_first_atom('answer\\([^\n]*\\)', Out4, A4) -> true ; atom_codes(A4, Out4) ),
    check('a machine frozen after set_prolog_flag/2 thaws reckoning by it, in a process that does not', A4,
          'answer(1.0Inf)').

%% TERM_VARIABLES/2 FINDS N VARIABLES IN TIME LINEAR IN N (2.1.0), and
%% subsumes_term/2 and =@=/2, which walk Specific's variables with it,
%% likewise. It looked each up by scanning the ones it had: 200 000
%% distinct variables took 6.8 seconds where swipl takes 0.07, and the two
%% new builtins 7.1 and 14.4. Past sixteen it asks the variable map, and
%% 400 000 take a few hundredths. Children under a timeout again, the
%% margin a hundredfold one way and fourfold the other. And =@=/2 copies
%% its first term to ask the question, and takes the copy back off the
%% heap: 20 000 variables leave no 80 000 cells behind. A child of its own,
%% because a collection in between would clear the copy anyway; under the
%% collector's floor of 4M cells none runs.
variables(D) :-
    section('term_variables/2, subsumes_term/2 and =@=/2 stay linear in the variables'),
    atom_concat(D, '/tv.pl', F1),
    fixture(F1, [ 'main :- length(L, 400000), term_variables(f(L, L), V), length(V, N),',
                  '    L = [A, B|_], ( V = [A1, B1|_], A == A1, B == B1 -> write(N) ; write(order) ), nl.' ]),
    last_line_of(F1, main, 6000, G1),
    check('400000 distinct variables found inside six seconds, in their order', G1, '400000'),
    atom_concat(D, '/sub.pl', F2),
    fixture(F2, [ 'main :- length(L, 200000), copy_term(L, L2),',
                  '    ( subsumes_term(L, L2), L =@= L2, \\+ L \\=@= L2 -> write(done) ; write(no) ), nl.' ]),
    last_line_of(F2, main, 8000, G2),
    check('subsumes_term/2 and =@=/2 over 200000 of them inside eight seconds', G2, done),
    atom_concat(D, '/left.pl', F3),
    fixture(F3, [ 'main :- length(L, 20000), copy_term(L, L2), statistics(globalused, U0),',
                  '    ( L =@= L2 -> true ; true ), ( L \\=@= L2 -> true ; true ),',
                  '    statistics(globalused, U1), Left is U1 - U0, write(Left), nl.' ]),
    last_line_of(F3, main, 30000, G3),
    ( atom_number(G3, N3), N3 < 8000 -> Left3 = nothing ; Left3 = G3 ),
    check('=@=/2 takes its copy back off the heap', Left3, nothing).

%% the reader and the writer: a literal to 2^63 - 1, and to -2^63 after a
%% minus; past them `integer out of range', in decimal and in a radix
i6_read(A, T) :- catch(term_to_atom(T0, A), _, T0 = refused), T = T0.

i6_text :-
    findall(T1, ( member(A1, ['9223372036854775807', '-9223372036854775808',
                              '0x7fffffffffffffff', '-0x8000000000000000',
                              '0b111111111111111111111111111111111111111111111111111111111111111',
                              '0o777777777777777777777']),
                  i6_read(A1, T1) ), L1),
    check('a literal reads to 64 bits\' ends, in decimal and in a radix', L1,
          [9223372036854775807, -9223372036854775808, 9223372036854775807,
           -9223372036854775808, 9223372036854775807, 9223372036854775807]),
    findall(T2, ( member(A2, ['9223372036854775808', '- 9223372036854775808',
                              '0x8000000000000000', '0o1000000000000000000000',
                              '99999999999999999999999999']),
                  i6_read(A2, T2) ), L2),
    check('...and past them is refused, a minus apart from its digits too', L2,
          [refused, refused, refused, refused, refused]),
    term_to_atom(f(9223372036854775807, -9223372036854775808, 1152921504606846976), A3),
    with_output_to(atom(B3), writeq(f(-9223372036854775808, - 9223372036854775807, 1 - -9223372036854775808))),
    check('the writer writes them whole', A3-B3,
          'f(9223372036854775807,-9223372036854775808,1152921504606846976)'-
          'f(-9223372036854775808,- 9223372036854775807,1- -9223372036854775808)'),
    format(atom(A4), "~d ~D ~2d ~8r ~16r ~e",
           [9223372036854775807, -9223372036854775808, -9223372036854775808,
            -9223372036854775808, 9223372036854775807, 9223372036854775807]),
    check('format/2 writes a boxed integer, and the least, in every column', A4,
          '9223372036854775807 -9,223,372,036,854,775,808 -92233720368547758.08 -1000000000000000000000 7fffffffffffffff 9.223372e+18'),
    atom_length(9223372036854775807, N5), atom_number('-9223372036854775808', X5),
    number_codes(Y5, "4611686018427387904"),
    ( atom_number('9223372036854775808', _) -> Z5 = read ; Z5 = refused ),
    check('atom_length/2, atom_number/2 and number_codes/2 take them too', N5-X5-Y5-Z5,
          19-(-9223372036854775808)-4611686018427387904-refused).

%% the standard order: two integers EXACTLY -- through 1.15.0 they went
%% through doubles, and two past 2^53 that differ in their last bits were
%% one term -- and an integer and a float as doubles, the float first when
%% equal, as swipl 9.0.4 orders them
i6_order :-
    compare(O1, 9007199254740993, 9007199254740992),
    ( 9007199254740993 == 9007199254740992 -> S1 = same ; S1 = differ ),
    compare(O1b, 9223372036854775807, 9223372036854775806),
    check('two integers are ordered exactly', O1-S1-O1b, (>)-differ-(>)),
    compare(O2, 9223372036854775807, 9.223372036854776e18),
    compare(O2b, -9223372036854775808, -9.223372036854776e18),
    compare(O2c, 9007199254740995, 9.007199254740996e15),
    check('an integer and a float as doubles, the float first when equal', O2-O2b-O2c, (>)-(>)-(>)),
    msort([9223372036854775807, 1.0e19, 3, -9223372036854775808, 9.0e18, 9007199254740993,
           9007199254740992], L3),
    check('msort/2 as swipl', L3,
          [-9223372036854775808, 3, 9007199254740992, 9007199254740993, 9.0e18,
           9223372036854775807, 1.0e19]),
    X4 is 2 ** 62, Y4 is 2 ** 61 * 2,
    sort([X4, Y4, 1152921504606846975], L4),
    ( X4 == Y4, X4 = Y4, X4 =:= Y4 -> S4 = one ; S4 = two ),
    check('two boxed integers made apart are one term, by value', L4-S4,
          [1152921504606846975, 4611686018427387904]-one),
    ( 4611686018427387904 = 4611686018427387905 -> S5 = wrong ; S5 = right ),
    X5 is 9223372036854775807 - 1,
    ( X5 < 9223372036854775807, X5 =\= 9223372036854775807 -> S5b = right ; S5b = wrong ),
    check('...and two values apart are two', S5-S5b, right-right).

%% a boxed integer kept: in a clause the index cannot key it (two equal
%% values may sit at two entries of the table, as two floats do) and a
%% call finds it by value, in a global, in a findall's results, through
%% the heap collector and the table's reclamation, in the freeze
:- dynamic i6_p/2.
i6_kept(D) :-
    X1 is 2 ** 62,
    forall(between(1, 9, K1), ( V1 is X1 + K1 - 5, assertz(i6_p(V1, K1)) )),
    Y1 is 2 ** 61 * 2, findall(K1b, i6_p(Y1, K1b), L1),
    Z1 is 1152921504606846975 + 1, findall(K1c, i6_p(Z1, K1c), L1c),
    check('a clause with a boxed integer is found by its value', L1-L1c, [5]-[]),
    retract(i6_p(4611686018427387905, K2)),
    check('...and retracted by it', K2, 6),
    X3 is 2 ** 62 + 3, nb_setval(i6_k, f(X3, 1.5)), nb_getval(i6_k, V3),
    findall(X3-Z3, member(Z3, [1, 2]), L3b), copy_term(g(X3, _), g(C3, W3)),
    ( var(W3) -> Fr3 = fresh ; Fr3 = W3 ),
    check('a global, a findall\'s results and a copy keep it', V3-L3b-C3-Fr3,
          f(4611686018427387907, 1.5)-[4611686018427387907-1, 4611686018427387907-2]-4611686018427387907-fresh),
    atom_concat(D, '/i6_gc.pl', F4),
    fixture(F4, [ 'big(N, X) :- X is 2 ** 62 + N.',
                  'spin(0, A, A) :- !.',
                  'spin(N, A0, A) :- big(N, X), Y is X - 4611686018427387904, A1 is A0 + Y, M is N - 1, spin(M, A1, A).',
                  'main :- spin(200000, 0, S), X is 2 ** 62 + 7, garbage_collect, Y is 2 ** 62 + 7,',
                  '        statistics(heap_collections, C), ( C > 0 -> G = collected ; G = none ),',
                  '        write(S-G), write(\' \'), ( X == Y -> write(same) ; write(differ) ), nl.' ]),
    cocolog(C4),
    sh_join(['COCOLOG_GC_CELLS=2000 ', C4, ' run ', F4, ' main 2>&1'], Cmd4),
    proc_run(Cmd4, 120000, Out4, _), atom_codes(O4, Out4),
    check('two hundred thousand boxed integers through the collector and the table\'s reclamation', O4,
          '20000100000-collected same\n'),
    %% a machine started over a store and stepped 20 inferences at a time is
    %% frozen and thawed at each step, a boxed integer on its heap
    atom_concat(D, '/i6_frozen.pl', F5), atom_concat(D, '/i6-kb', K5),
    fixture(F5, [ 'big(X) :- X is 2 ** 62 + 11.',
                  'count(0) :- !.',
                  'count(N) :- M is N - 1, count(M).',
                  'go :- big(X), count(50), Y is X + 1, Z is -(X) - 2, write(Y/Z), nl.' ]),
    sh_join([C4, ' --embed ', K5, ' consult ', F5, ' >/dev/null 2>&1; ',
             C4, ' --embed ', K5, ' --steps 20 start m go >/dev/null 2>&1; i=0; ',
             'while [ $i -lt 100 ]; do o=$(', C4, ' --embed ', K5, ' --steps 20 step m 2>&1); ',
             'printf ''%s\\n'' "$o" | grep -v ''^m: \\|^  [0-9]*\\. ''; ',
             'case "$o" in *finished*) break;; esac; i=$((i+1)); done'], Cmd5),
    proc_run(Cmd5, 300000, Out5, _), atom_codes(O5, Out5),
    check('a machine frozen and thawed with a boxed integer on its heap reads it back', O5,
          '4611686018427387916/ -4611686018427387917\n'),
    %% and the same walk with a rational: the table travels in the blob's R
    %% section, and the cells that name it are the heap's own (2.5.0)
    atom_concat(D, '/r_frozen.pl', F6), atom_concat(D, '/r-kb', K6),
    fixture(F6, [ 'count(0) :- !.',
                  'count(N) :- M is N - 1, count(M).',
                  'go :- X = 5r6, count(50), Y is X + 1r3, Z is Y * 2, writeq(Z), nl.' ]),
    sh_join([C4, ' --embed ', K6, ' consult ', F6, ' >/dev/null 2>&1; ',
             C4, ' --embed ', K6, ' --steps 20 start m go >/dev/null 2>&1; i=0; ',
             'while [ $i -lt 100 ]; do o=$(', C4, ' --embed ', K6, ' --steps 20 step m 2>&1); ',
             'printf ''%s\\n'' "$o" | grep -v ''^m: \\|^  [0-9]*\\. ''; ',
             'case "$o" in *finished*) break;; esac; i=$((i+1)); done'], Cmd6),
    proc_run(Cmd6, 300000, Out6, _), atom_codes(O6, Out6),
    check('a machine frozen and thawed with a rational on its heap reads it back', O6,
          '7r3\n').

%% succ/2, plus/3, sum_list/2, numlist/3 and between/3 at the ends; the
%% flags that say how wide an integer is
i6_builtins :-
    succ(9223372036854775806, S1), plus(9223372036854775806, 1, P1),
    findall(F1, ( member(G1, [succ(9223372036854775807, _), plus(9223372036854775807, 1, _),
                              plus(_, 1, -9223372036854775808), sum_list([9223372036854775807, 1], _)]),
                  catch(( G1, F1 = none ), error(F1, _), true) ), L1),
    check('succ/2, plus/3 and sum_list/2 are 64 bits, and past them int_overflow', S1-P1-L1,
          9223372036854775807-9223372036854775807-
          [evaluation_error(int_overflow), evaluation_error(int_overflow),
           evaluation_error(int_overflow), evaluation_error(int_overflow)]),
    %% aggregate_all/3's sum as sum_list/2's (2.1.2; through 2.1.1 in doubles,
    %% and two halves of 2^63 summed to the least integer). SWI makes a bignum
    %% past 64 bits, so test/files/float_arith.pl stops short of them.
    findall(F1b, ( member(G1b, [aggregate_all(sum(X1b), member(X1b, [9223372036854775807, 1]), _),
                                aggregate_all(sum(X1c), member(X1c, [-9223372036854775808, -1]), _)]),
                   catch(( G1b, F1b = none ), error(F1b, _), true) ), L1b),
    aggregate_all(sum(X1d), member(X1d, [4611686018427387904, 4611686018427387903]), S1b),
    aggregate_all(sum(X1e), member(X1e, [9223372036854775807, 1.0]), S1c),
    check('aggregate_all/3''s sum is 64 bits, and past them int_overflow', L1b-S1b-S1c,
          [evaluation_error(int_overflow), evaluation_error(int_overflow)]-
          9223372036854775807-9.223372036854776e18),
    findall(X2, between(9223372036854775805, 9223372036854775807, X2), L2),
    numlist(9223372036854775805, 9223372036854775807, L2b),
    sum_list([9223372036854775807, -1], S2), max_list([1, 9223372036854775807, 4611686018427387904], M2),
    check('between/3, numlist/3, sum_list/2 and max_list/2 at the largest', L2-L2b-S2-M2,
          [9223372036854775805, 9223372036854775806, 9223372036854775807]-
          [9223372036854775805, 9223372036854775806, 9223372036854775807]-
          9223372036854775806-9223372036854775807),
    findall(V3, ( member(F3, [bounded, max_integer, min_integer, max_tagged_integer, min_tagged_integer]),
                  current_prolog_flag(F3, V3) ), L3),
    check('the flags say so', L3,
          [true, 9223372036854775807, -9223372036854775808, 576460752303423487, -576460752303423488]),
    ( integer(4611686018427387904), number(4611686018427387904), atomic(4611686018427387904),
      \+ float(4611686018427387904), \+ compound(4611686018427387904) -> T4 = ok ; T4 = wrong ),
    functor(9223372036854775807, N4, A4),
    catch(functor(_, foo, 4611686018427387904), error(F4, _), true),
    ( arg(4611686018427387904, f(a, b), _) -> G4 = found ; G4 = none ),
    check('the type tests, functor/3 and arg/3 take a boxed integer', T4-N4-A4-F4-G4,
          ok-9223372036854775807-0-representation_error(max_arity)-none),
    %% divmod/4's quotient and bounded_number/3's neighbours past 64 bits
    %% (3.69.0), where swipl makes a bignum: test/files/arith_parts.pl stops
    %% short of them
    %% (Low is asked before High, so a Low that fails stops it first)
    findall(F5, ( member(G5, [divmod(-9223372036854775808, -1, _, _),
                              bounded_number(_, _, 9223372036854775807),
                              bounded_number(_, _, -9223372036854775808),
                              bounded_number(0, _, 9223372036854775807),
                              bounded_number(_, 0, -9223372036854775808),
                              bounded_number(9223372036854775807, _, 9223372036854775807),
                              bounded_number(_, 9223372036854775807, 9223372036854775807)]),
                  catch(( G5 -> F5 = yes ; F5 = no ), error(F5, _), true) ), L5),
    check('divmod/4 and bounded_number/3 are 64 bits, and past them int_overflow', L5,
          [evaluation_error(int_overflow), evaluation_error(int_overflow),
           evaluation_error(int_overflow), evaluation_error(int_overflow),
           evaluation_error(int_overflow), no, no]),
    %% bounded_number/3's Num that is no number is type_error(number, Num),
    %% as swipl's documentation says, where its 9.0.4 names Low (COMPAT.md)
    findall(F6, ( member(G6, [bounded_number(_, _, a), bounded_number(1, 5, a),
                              bounded_number(a, b, c), bounded_number(1, 2, _),
                              bounded_number(_, _, f(x))]),
                  catch(( G6 -> F6 = yes ; F6 = no ), error(F6, _), true) ), L6),
    check('bounded_number/3 names Num when it is no number', L6,
          [type_error(number, a), type_error(number, a), type_error(number, c),
           instantiation_error, type_error(number, f(x))]).

sg_spin(0) :- !.
sg_spin(N) :- M is N - 1, sg_spin(M).

%% ---- retractall/1 walks the predicate once (3.78.11) ----------------------
%%
%% RETRACTALL/1 TAKES ITS MATCHES IN ONE WALK, wherever they stand (the
%% reasoning session's finding, its own sizes): 20 000 clauses after 100 000
%% others took 70.8 s, the same before them 4.7 s, and under a call open on
%% the predicate the walk was the first again, from the predicate's first
%% clause at every match. Each retractall is timed by its own process's CPU
%% against two seconds, some fifty times what it takes now, in a child
%% under a minute's ceiling: through 3.78.10 `late' and `open' outlived the
%% ceiling, and `early' was slow. What test/files/retractall.pl holds to
%% swipl is what the walk takes; this is how long it takes.
retractall_walks(D) :-
    section('retractall/1 walks the predicate once, wherever its matches stand'),
    atom_concat(D, '/ra.pl', F),
    fixture(F, [
        ':- dynamic p/2.',
        'fill(T, A, B) :- forall(between(A, B, I), assertz(p(I, T))).',
        'cpu(G, S) :- statistics(cputime, T0), call(G), statistics(cputime, T1), S is T1 - T0.',
        'said(W, S) :- aggregate_all(count, p(_, _), N), ( S < 2.0 -> V = fast ; V = slow(S) ), write(W-V-N), nl.',
        'late :- retractall(p(_, _)), fill(a, 1, 100000), fill(b, 100001, 120000),',
        '        cpu(retractall(p(_, b)), S), said(late, S).',
        'early :- retractall(p(_, _)), fill(b, 1, 20000), fill(a, 20001, 120000),',
        '         cpu(retractall(p(_, b)), S), said(early, S).',
        'open :- retractall(p(_, _)), fill(a, 1, 100000), fill(b, 100001, 120000),',
        '        cpu(( p(X, _), X == 1 -> retractall(p(_, b)) ; true ), S), said(open, S).',
        'all :- retractall(p(_, _)), fill(a, 1, 120000), cpu(retractall(p(_, _)), S), said(all, S).',
        'main :- late, early, open, all, write(done), nl.']),
    cocolog(C),
    sh_join([C, ' run ', F, ' main 2>&1'], Cmd),
    proc_run(Cmd, 60000, Out, _), atom_codes(O, Out),
    check('20 000 matches after 100 000 clauses, before them, under an open call, and every one of 120 000: each fast',
          O, 'late-fast-100000\nearly-fast-100000\nopen-fast-100000\nall-fast-0\ndone\n'),
    keyed_removals(D).

%% A REMOVAL OF ONE KEY COSTS THE KEY, NOT THE PREDICATE (3.78.15,
%% `coco-tomb-many'; the reasoning session's finding, its own sizes): with
%% no call open, a retract took its clause out of the arrays and dropped
%% every index, which the next call built again over the whole predicate,
%% so 20 000 retractall/1 of one key each among 120 000 facts took 60.5 s
%% there (24.6 s here) where under an open call they took 0.09. The clause
%% dies in place now, and the dead go once they pass an eighth of the live.
%% Each shape is timed by its own process's CPU against two seconds, some
%% forty times what it takes now and a fifth of what the slowest took on
%% 3.78.14: retractall/1 of the first keys and of the last, retract/1 of
%% each key, two clauses a key, and an update -- a retract of a row, an
%% assertz of its new value -- in a child under two minutes' ceiling. And
%% the sweep the calls pay for (`coco-tomb-paid'): an update that finds
%% its row by a call first, where a call that swept whatever dead it met
%% would sweep at every update; 100 000 calls after 12 000 deaths at the
%% front, fewer than an eighth, which each call passed when only their
%% number called a sweep (4.3 s); and the same calls over a frame open
%% below 300 000 choices, where each try the calls pay for is turned down
%% after a walk of them all, and a try every ten calls took 6.6 s
%% (`tback' doubles what the next must pay). And every row of 120 000
%% deleted by key, after which the store holds less than a tenth of what
%% the rows took: the retract that makes the dead due sweeps them, where
%% nothing else would (no call or walk passes them), and the dead held
%% every cell. And a drain of 200 000 from the front by one retract/1 a
%% call, whose walks pay for the sweep the dead before them want: by their
%% number alone it was quadratic, 3.0 s.
%% test/files/retract_kept.pl holds what each takes and leaves to swipl.
keyed_removals(D) :-
    section('a retract or retractall/1 of one key costs the key, not the predicate'),
    atom_concat(D, '/rk.pl', F),
    fixture(F, [
        ':- dynamic p/2, u/2, q/1.',
        'fill(N) :- retractall(p(_, _)), forall(between(1, N, I), assertz(p(I, x))).',
        'cpu(G, S) :- statistics(cputime, T0), call(G), statistics(cputime, T1), S is T1 - T0.',
        'said(W, S, N) :- ( S < 2.0 -> V = fast ; V = slow(S) ), write(W-V-N), nl.',
        'first :- fill(120000), cpu(forall(between(1, 20000, K), retractall(p(K, _))), S),',
        '         aggregate_all(count, p(_, _), N), said(first, S, N).',
        'last :- fill(120000), cpu(forall(between(100001, 120000, K), retractall(p(K, _))), S),',
        '        aggregate_all(count, p(_, _), N), said(last, S, N).',
        'each :- fill(120000), cpu(forall(between(1, 20000, K), retract(p(K, _))), S),',
        '        aggregate_all(count, p(_, _), N), said(each, S, N).',
        'two :- retractall(p(_, _)), forall(between(1, 60000, I), ( assertz(p(I, x)), assertz(p(I, y)) )),',
        '       cpu(forall(between(1, 10000, K), retractall(p(K, _))), S),',
        '       aggregate_all(count, p(_, _), N), said(two, S, N).',
        'update :- retractall(u(_, _)), forall(between(1, 60000, I), assertz(u(I, 0))),',
        '          cpu(forall(between(1, 30000, J), ( K is (J * 7919) mod 60000 + 1, retract(u(K, V)),',
        '                                             W is V + 1, assertz(u(K, W)) )), S),',
        '          aggregate_all(sum(V), u(_, V), N), said(update, S, N).',
        'look :- retractall(u(_, _)), forall(between(1, 60000, I), assertz(u(I, 0))),',
        '        cpu(forall(between(1, 30000, J), ( K is (J * 7919) mod 60000 + 1, u(K, V), retract(u(K, V)),',
        '                                           W is V + 1, assertz(u(K, W)) )), S),',
        '        aggregate_all(sum(V), u(_, V), N), said(look, S, N).',
        'front :- fill(120000), forall(between(1, 12000, K), retract(p(K, _))),',
        '         cpu(forall(between(1, 100000, _), once(p(_, _))), S),',
        '         aggregate_all(count, p(_, _), N), said(front, S, N).',
        'cp(0) :- !.',
        'cp(N) :- ( true ; true ), N1 is N - 1, cp(N1).',
        'deep :- fill(300), forall(between(1, 30, I), retract(p(I, _))),',
        '        once(( p(A, _), A == 31, cp(300000), cpu(forall(between(1, 100000, _), once(p(_, _))), S) )),',
        '        aggregate_all(count, p(_, _), N), said(deep, S, N).',
        'drop :- retractall(p(_, _)), garbage_collect, statistics(store_used, B),',
        '        forall(between(1, 120000, I), assertz(p(I, f(I, I, I)))),',
        '        garbage_collect, statistics(store_used, U0),',
        '        cpu(forall(between(1, 120000, K), retractall(p(K, _))), S),',
        '        garbage_collect, statistics(store_used, U1),',
        '        ( (U1 - B) * 10 < U0 - B -> N = freed ; N = held(B, U0, U1) ), said(drop, S, N).',
        'drain :- retractall(q(_)), forall(between(1, 200000, I), assertz(q(I))), cpu(drain_, S),',
        '         aggregate_all(count, q(_), N), said(drain, S, N).',
        'drain_ :- retract(q(_)), !, drain_.',
        'drain_.',
        'main :- first, last, each, two, update, look, front, deep, drop, drain, write(done), nl.']),
    cocolog(C),
    sh_join([C, ' run ', F, ' main 2>&1'], Cmd),
    proc_run(Cmd, 120000, Out, _), atom_codes(O, Out),
    check('20 000 keys among 120 000 facts, first and last, by retractall/1 and by retract/1, two clauses a key, an update, one found by a call, calls past dead at the front, under a deep open frame, every row by key, its store freed, and a drain from the front: each fast',
          O, 'first-fast-100000\nlast-fast-100000\neach-fast-100000\ntwo-fast-100000\nupdate-fast-30000\nlook-fast-30000\nfront-fast-108000\ndeep-fast-270\ndrop-fast-freed\ndrain-fast-0\ndone\n'),
    rules_emptied(D).

%% RULES EMPTIED UNDER AN OPEN CALL TAKE A PLAIN CLAUSE OVER THEIR DEAD
%% (3.78.12, `coco_ssu_plain'): a guard's retractall/1 takes the rules while
%% their call is open, so they die in place and stay dead after it; the
%% plain clause asserted next takes the last clause away, which is found
%% once the dead are swept -- before the add, which would sweep them and
%% move the last clause out from under its place. Not held to swipl, whose
%% call kept the code it built as rules (S_SSU_DET) and raises after the
%% plain clause though `ssu' is gone (COMPAT.md)
rules_emptied(D) :-
    section('a plain clause asserted to rules a guard emptied under their own call'),
    atom_concat(D, '/re.pl', F),
    fixture(F, [
        ':- dynamic g/1.',
        'g(1) => true.',
        'g(_), retractall(g(_)) => true.',
        'r(G, R) :- catch(( G -> R = yes ; R = no ), error(E, _), ( E = existence_error(K, _) -> R = K ; R = E )).',
        'main :- r(g(2), A), r(g(9), Z), assertz(g(5)), r(g(5), B), r(g(1), C),',
        '        findall(H-Bd, clause(g(H), Bd), L), write(A-Z-B-C-L), nl.']),
    cocolog(C),
    sh_join([C, ' run ', F, ' main 2>&1'], Cmd),
    proc_run(Cmd, 60000, Out, _), atom_codes(O, Out),
    check('the guard''s call answers, the rules emptied raise, the plain clause is the predicate, and a call it does not match fails',
          O, 'yes-matching_rule-yes-no-[5-true]\n'),
    rules_read_on(D).

%% A CALL WHILE A FILE IS READ RAISES WHERE NO RULE READ SO FAR MATCHES, AND
%% A RULE READ AFTER IT IS REACHED (3.78.13, `coco_consult_ssu_settle'): the
%% same file under `-s', whose load is muted and settles under its own mute,
%% and under `run', which consults; and a rule asserted before a consult/1
%% that gives the predicate another, which goes in before the asserted rule's
%% last clause. test/files/ssu_read.pl holds the shapes to swipl; these two
%% are cocolog's own ways in, and swipl's consult would redefine rb/1, the
%% asserted rule gone (COMPAT.md's by-design row: cocolog keeps what each
%% wrote). Through 3.78.12 the directive's ra(2) failed and the consulted
%% rb(2) raised
rules_read_on(D) :-
    section('calls during a read reach the rules read so far, under -s and run'),
    atom_concat(D, '/ra.pl', F),
    atom_concat(D, '/rb.pl', B),
    fixture(B, ['rb(2) => true.']),
    sh_join(['main :- assertz((rb(1) => true)), consult(''', B, '''),'], M1),
    %% ru(1) is read after the file's last directive, and the after-load
    %% goal is the first goal to call it (the read's end closes it after)
    fixture(F, [
        ':- dynamic seen/1.',
        't(G) :- catch(( G -> R = yes ; R = no ), error(E, _), ( E = existence_error(K, _) -> R = K ; R = E )), assertz(seen(G-R)).',
        ':- initialization(t(ru(2))).',
        'ra(1) => true.',
        ':- t(ra(1)), t(ra(2)).',
        'ra(2) => true.',
        ':- t(ra(2)), t(ra(3)).',
        'ru(1) => true.',
        M1,
        '        t(rb(1)), t(rb(2)), t(rb(3)), assertz((rb(4) => true)), t(rb(4)),',
        '        findall(X, seen(X), L), write(L), nl.']),
    cocolog(C),
    %% rb(4), asserted after the consult, goes before the one last clause
    %% rb/1 has: a second, put by the consult's end, would stand after it
    W = '[ra(1)-yes,ra(2)-matching_rule,ra(2)-yes,ra(3)-matching_rule,ru(2)-matching_rule,rb(1)-yes,rb(2)-yes,rb(3)-matching_rule,rb(4)-yes]\n',
    sh_join([C, ' -s ', F, ' 2>&1'], Cmd1),
    proc_run(Cmd1, 60000, Out1, _), atom_codes(O1, Out1),
    check('under -s: the directive raises for ra(2) and reaches the ra(2) read after it, the after-load goal raises for ru(2), and rb(2) is reached', O1, W),
    sh_join([C, ' --local run ', F, ' main 2>&1'], Cmd2),
    proc_run(Cmd2, 60000, Out2, _), atom_codes(O2, Out2),
    check('and under run, which consults', O2, W),
    %% the program an initialization(G, main) runs is a goal of the read too:
    %% it runs at the outermost read's end, before its last clauses are put
    atom_concat(D, '/rc.pl', R),
    fixture(R, [
        't(G) :- catch(( G -> R = yes ; R = no ), error(E, _), ( E = existence_error(K, _) -> R = K ; R = E )), write(G-R), nl.',
        ':- initialization(rc_main, main).',
        'rc(1) => true.',
        'rc_main :- t(rc(1)), t(rc(2)).']),
    sh_join([C, ' -s ', R, ' 2>&1'], Cmd3),
    proc_run(Cmd3, 60000, Out3, _), atom_codes(O3, Out3),
    check('a main goal raises for a call no rule read before it matches, under -s', O3,
          'rc(1)-yes\nrc(2)-matching_rule\n'),
    sh_join([C, ' --local run ', R, ' true 2>&1'], Cmd4),
    proc_run(Cmd4, 60000, Out4, _), atom_codes(O4, Out4),
    check('and under run', O4, 'rc(1)-yes\nrc(2)-matching_rule\n'),
    %% a rule a consult nested in the read asserts: the -s file's load is
    %% muted and the consult's read is not, but the -s file's directive that
    %% starts the consult settles the file's rules first, under its own
    %% mute, so the assert goes in before the last clause and the -s file's
    %% next rule after it -- swipl's order, rp(5) asserted between rp(1) and
    %% rp(2). (A load a use_module/1 directive starts settles nothing first:
    %% test/files/ssu_read.pl's ip/1)
    atom_concat(D, '/re.pl', RE),
    fixture(RE, [':- assertz((rp(5) => true)).']),
    atom_concat(D, '/rd.pl', RD),
    sh_join([':- consult(''', RE, ''').'], CR),
    fixture(RD, [
        ':- dynamic rp/1.',
        't(G) :- catch(( G -> R = yes ; R = no ), error(E, _), ( E = existence_error(K, _) -> R = K ; R = E )), write(G-R), nl.',
        'rp(1) => true.',
        CR,
        'rp(2) => true.',
        ':- t(rp(1)), t(rp(2)), t(rp(5)), t(rp(3)).',
        'main :- t(rp(2)), t(rp(4)).']),
    WD = 'rp(1)-yes\nrp(2)-yes\nrp(5)-yes\nrp(3)-matching_rule\nrp(2)-yes\nrp(4)-matching_rule\n',
    sh_join([C, ' -s ', RD, ' 2>&1'], Cmd5),
    proc_run(Cmd5, 60000, Out5, _), atom_codes(O5, Out5),
    check('under -s, a nested consult''s assert of a rule goes between the -s file''s rules, and a call no rule matches raises', O5, WD),
    sh_join([C, ' --local run ', RD, ' main 2>&1'], Cmd6),
    proc_run(Cmd6, 60000, Out6, _), atom_codes(O6, Out6),
    check('and under run', O6, WD).

%% ---- the logical update view across a freeze and across processes --------
%%
%% A CALL OPEN OVER A PREDICATE KEEPS ITS PLACE AND ITS HORIZON THROUGH A
%% FREEZE, both counted among the LIVE clauses: the knowledge base a thaw
%% reloads holds no clause the call saw die, so the freeze writes the next
%% clause and the end of what the call sees as the live clauses before them
%% (lib/state.cicili). A run frozen and thawed at every 50 inferences then
%% answers what the whole run does for a clause retracted behind the call
%% and for the clauses the call asserts itself; a clause retracted AHEAD of
%% it is gone from the knowledge base it thaws on, as the owner's design has
%% it (README.md, `What is stored, and how'), so the whole run meets it and
%% the stepped one does not. And a clause retracted under a call the run
%% then cuts away is gone for the next process: the dead are not written.
%% sleep/1 (3.8.0) on every platform, where test/files/sleep.pl runs only
%% beside the reference swipl: a time that is no number of seconds the
%% clock can hold -- an infinity, a NaN, 1e300, a time past 2^63 -- returns
%% at once, asked before a conversion to time_t that C leaves undefined out
%% of range; in a child under a timeout, so a sleep that never ends is a
%% red line, not a hang
sleeps(D) :-
    section('sleep/1 returns at once from a time no clock holds'),
    atom_concat(D, '/sleeps.pl', F1),
    fixture(F1, [
        'main :- get_time(T0),',
        '        sleep(1.0Inf), sleep(-1.0Inf), sleep(1.5NaN), sleep(1.0e300), sleep(1.0e19),',
        '        sleep(-1), sleep(0), get_time(T1), S is T1 - T0,',
        '        ( S < 5 -> writeln(at_once) ; writeln(late(S)) ).'
    ]),
    last_line_of(F1, main, 30000, L1),
    check('an infinity, a NaN, 1e300, 2^63 seconds and less than none: no sleep', L1, at_once),
    atom_concat(D, '/sleept.pl', F2),
    fixture(F2, [
        'main :- get_time(T0), sleep(1r5), sleep(0.2), get_time(T1), S is T1 - T0,',
        '        ( S >= 0.39, S < 3 -> writeln(slept) ; writeln(off(S)) ).'
    ]),
    last_line_of(F2, main, 30000, L2),
    check('a rational and a float are seconds slept', L2, slept).

update_view(D) :-
    section('the logical update view across a freeze and across processes'),
    atom_concat(D, '/view.pl', F1),
    fixture(F1, [
        ':- dynamic q/1.',
        'q(1). q(2). q(3). q(4).',
        'behind :- ( q(X), write(X), nl, ( X == 2 -> retract(q(1)) ; true ), uv_spin(300), fail ; true ),',
        '          findall(Y, q(Y), L), write(L), nl.',
        'ahead :- ( q(X), write(X), nl, ( X == 1 -> retract(q(3)) ; true ), uv_spin(300), fail ; true ),',
        '         findall(Y, q(Y), L), write(L), nl.',
        'grow :- ( q(X), write(X), nl, ( X < 5 -> Y is X + 5, assertz(q(Y)) ; true ), uv_spin(300), fail ; true ),',
        '        findall(Z, q(Z), L), write(L), nl.',
        'cut :- q(X), retract(q(2)), X == 1, !.',
        'rwalk :- ( retract(q(X)), write(X), nl, ( X == 1 -> assertz(q(9)) ; true ), uv_spin(300), fail ; true ),',
        '         findall(Y, q(Y), L), write(L), nl.',
        'cwalk :- ( clause(q(X), true), write(X), nl, ( X == 2 -> retract(q(1)), assertz(q(9)) ; true ),',
        '           uv_spin(300), fail ; true ),',
        '         findall(Y, q(Y), L), write(L), nl.',
        'awalk :- ( arg(N, f(a, b, c, d), X), write(N-X), nl, uv_spin(300), fail ; true ), write(done), nl.',
        'twalk :- ( char_type(C, digit(W)), format("~w~n", [C-W]), uv_spin(300), fail ; true ), write(done), nl.',
        'kwalk :- ( code_type(0''a, T), format("~w~n", [T]), uv_spin(300), fail ; true ), write(done), nl.',
        'uv_spin(0) :- !.',
        'uv_spin(N) :- M is N - 1, uv_spin(M).'
    ]),
    cocolog(C),
    findall(G1-O1, ( member(G1, [behind, ahead, grow]), uv_whole(C, D, F1, G1, O1) ), L1),
    check('a whole run keeps the view: a clause retracted behind or ahead is met, an asserted one is not', L1,
          [behind-'1\n2\n3\n4\n[2,3,4]\n', ahead-'1\n2\n3\n4\n[1,2,4]\n',
           grow-'1\n2\n3\n4\n[1,2,3,4,6,7,8,9]\n']),
    findall(G2-O2, ( member(G2, [behind, ahead, grow]), uv_stepped(C, D, F1, G2, O2) ), L2),
    check('thawed at every 50 inferences: the place and the horizon among the live clauses, and the clause retracted ahead gone', L2,
          [behind-'1\n2\n3\n4\n[2,3,4]\n', ahead-'1\n2\n4\n[1,2,4]\n',
           grow-'1\n2\n3\n4\n[1,2,3,4,6,7,8,9]\n']),
    atom_concat(D, '/view-cut', K3),
    sh_join([C, ' --embed ', K3, ' run ', F1, ' cut >/dev/null 2>&1; ',
             C, ' --embed ', K3, ' query ''findall(X, q(X), L), write(L), nl'' 2>&1 | head -n 1'], Cmd3),
    proc_run(Cmd3, 60000, Out3, _), atom_codes(O3, Out3),
    check('a clause retracted under a call the run cuts away is gone for the next process', O3, '[1,3,4]\n'),
    %% A WALK OF retract/1's OR clause/2's IS SUCH A CALL (3.28.0): its DB
    %% frame keeps the predicate, its place and its horizon through a freeze
    %% as a clause frame does (lib/state.cicili's `C' and `L'); arg/3's
    %% walk of its term's places (3.29.0) its WALK frame its next place, and
    %% char_type/2's of the codes and code_type/2's of the classes (3.30.0)
    %% the code or the class (an answer's line written in one step: a turn
    %% stopped between write/1 and nl/0 puts its report on the open line)
    findall(G4-O4, ( member(G4, [rwalk, cwalk, awalk, twalk, kwalk]), uv_whole(C, D, F1, G4, O4) ), L4),
    check('retract/1 and clause/2 walk the clauses that stood when they began, arg/3 its places, char_type/2 the codes, code_type/2 the classes', L4,
          [rwalk-'1\n2\n3\n4\n[9]\n', cwalk-'1\n2\n3\n4\n[2,3,4,9]\n',
           awalk-'1-a\n2-b\n3-c\n4-d\ndone\n',
           twalk-'0-0\n1-1\n2-2\n3-3\n4-4\n5-5\n6-6\n7-7\n8-8\n9-9\ndone\n',
           kwalk-'alnum\nalpha\ncsym\ncsymf\nprolog_atom_start\nprolog_identifier_continue\ncsymf\nascii\nprint\ngraph\nlower\nlower(65)\nto_lower(65)\nto_upper(97)\nxdigit(10)\ndone\n']),
    findall(G5-O5, ( member(G5, [rwalk, cwalk, awalk, twalk, kwalk]), uv_stepped(C, D, F1, G5, O5) ), L5),
    check('...and thawed at every 50 inferences, the walk goes on where it stood', L5, L4).

%% the goal run whole, on an embedded store of its own
uv_whole(C, D, F, G, O) :-
    atomic_list_concat([D, '/view-', G, '-whole'], K),
    sh_join([C, ' --embed ', K, ' run ', F, ' ', G, ' 2>&1'], Cmd),
    proc_run(Cmd, 60000, Out, _), atom_codes(O, Out).

%% the goal started and stepped 50 inferences a turn, each turn a process
%% that thaws the machine and freezes it again; what the program wrote, the
%% start's and each turn's own lines left out
uv_stepped(C, D, F, G, O) :-
    atomic_list_concat([D, '/view-', G, '-kb'], K),
    sh_join([C, ' --embed ', K, ' consult ', F, ' >/dev/null 2>&1; ',
             'o=$(', C, ' --embed ', K, ' --steps 50 start m ', G, ' 2>&1); i=0; ',
             'while :; do printf ''%s\\n'' "$o" | grep -v ''^m: \\|^  [0-9]*\\. \\|^started ''; ',
             'case "$o" in *finished*) break;; esac; [ $i -lt 400 ] || break; i=$((i+1)); ',
             'o=$(', C, ' --embed ', K, ' --steps 50 step m 2>&1); done'], Cmd),
    proc_run(Cmd, 300000, Out, _), atom_codes(O, Out).

%% a static predicate of the case's own, which retractall/1 of a head no
%% clause of it matches must leave static
cc_static(1).

%% a conjunction N deep on its left: ((((a, a), a), ...), a)
compiled(D) :-
    section('the clause as the compiler keeps it: what swipl cannot be asked (3.15.0)'),
    %% swipl's compiler moves X = 1 into the head and shows the later goal
    %% on another variable, `cc_a(1) :- A = 2'; here the clause keeps the
    %% unification of a variable it names again, and means what it says
    assertz((cc_a(X1) :- X1 = 1, X1 = 2)),
    ( clause(cc_a(A1), B1), B1 = (V1 = 1, W1 = 2), V1 == A1, W1 == A1 -> R1 = kept ; R1 = moved ),
    ( cc_a(_) -> S1 = succeeded ; S1 = failed ),
    check('a head variable the body names again keeps its unification, and the clause fails', R1-S1, kept-failed),
    %% below 256 levels a body is made one, past it kept as it was written:
    %% the walk recurses, and a body 200 000 deep would take the C stack.
    %% In a child on 1 MB of it: assert's callable check recursed down the
    %% left arm through 3.15.0, past the 8 MB of GitHub's Apple silicon Mac
    %% (CI run 41316941760) and the 6 MB it needs here
    atom_concat(D, '/deep_body.pl', F2),
    fixture(F2, [ 'cc_nest(0, a) :- !.',
                  'cc_nest(N, (G, a)) :- N1 is N - 1, cc_nest(N1, G).',
                  'main :- cc_nest(200000, B), assertz((cc_deep :- B)),',
                  '    ( clause(cc_deep, C), C = (X, _), X = (_, _) -> write(nested) ; write(flat) ), nl.' ]),
    cocolog(C2),
    sh_join(['ulimit -s 1024; ', C2, ' run ', F2, ' main 2>&1'], Cmd2),
    proc_run(Cmd2, 60000, Out2, _), atom_codes(R2, Out2),
    check('a body nested 200 000 deep is stored on 1 MB of C stack, its depth past 256 levels as written', R2, 'nested\n'),
    %% retractall/1 declares only a predicate with no clauses that nothing
    %% implements: swipl raises for the other two, cocolog keeps facts
    %% under a builtin's name (`number(dos)') and leaves a static one so
    catch(retractall(atom(_)), _, true),
    %% named whole, current_predicate/1 answers for the system's atom/1 too
    %% (3.31.0); with its arity unbound it walks the program's alone
    ( current_predicate(atom/A3), A3 == 1 -> R3 = declared ; R3 = not_declared ),
    check('retractall/1 of a builtin\'s name declares nothing', R3, not_declared),
    retractall(cc_static(2)),
    ( predicate_property(cc_static(_), dynamic) -> R4 = (dynamic) ; R4 = static ),
    check('retractall/1 that takes no clause of a static predicate leaves it static', R4, static),
    %% a hook's head is the hook's to clause/2 and retractall/1, as to an
    %% assert (3.73.1, `coco_db_parts', `coco_retract_head'): swipl's
    %% prolog:message/3 is static, and its retractall/1 raises (COMPAT.md)
    assertz(prolog:message(cc_hook, [x|T6], T6)),
    ( clause(prolog:message(cc_hook, _, _), true) -> R6 = found ; R6 = none ),
    retractall(prolog:message(cc_hook, _, _)),
    ( clause(prolog:message(cc_hook, _, _), _) -> S6 = found ; S6 = none ),
    assertz(prolog:message(cc_hook, [y|V6], V6)),
    ( retract(prolog:message(cc_hook, _, _)) -> U6 = taken ; U6 = none ),
    check('clause/2, retractall/1 and retract/1 of a hook\'s head ask the hook', R6-S6-U6, found-none-taken),
    %% a dynamic predicate's clause is stored as written, and a second
    %% process that reads it back keeps it so, though the predicate's
    %% declaration is read after its rows
    atom_concat(D, '/compiled.pl', F5),
    fixture(F5, [':- dynamic cc_d/1.', 'cc_d(X) :- X = 1, true.']),
    atom_concat(D, '/compiled-kb', K5),
    cocolog(C5),
    sh_join([C5, ' --embed ', K5, ' consult ', F5, ' >/dev/null 2>&1; ',
             C5, ' --embed ', K5, ' query ''clause(cc_d(A), _), ( var(A) -> write(kept) ; write(moved) ), nl'' 2>&1 | head -n 1'], Cmd5),
    proc_run(Cmd5, 60000, Out5, _), atom_codes(O5, Out5),
    check('a dynamic clause read back by another process keeps its unification', O5, 'kept\n').

%% $/1 UNDER TRACE ANSWERS AS IT DOES UNTRACED (3.20.0). Trace keeps a
%% clause frame for every call, the last candidate's too, for its Fail
%% port; $/1's exit passes over a frame whose selection entered its last
%% candidate (`last' on the tracer's shadow frame), or every traced $(G)
%% would see a choice point an untraced run never made -- and over what
%% trace keeps around it: the catch frame a goal that exited left (DEAD)
%% and the frame above it that would retry the goal (CATCH_RETRY), and a
%% call's own frame its cut kept (SPENT). A disjunction's frame is one,
%% though its slot held a traced call's that had no clause left.
det_traced(D) :-
    section('$/1 under trace answers as it does untraced'),
    atom_concat(D, '/det_traced.pl', F),
    fixture(F, [ 'p(1). p(2). q(1). r(X) :- q(X). s(X) :- p(X), !.',
                 't(G, R) :- catch(( G -> R = yes ; R = no ), error(E, _),',
                 '    ( E = determinism_error(_, _, W, _) -> R = W ; R = E )).',
                 'main :- findall(R, ( member(G, [$(q(_)), $((true ; true)), $(p(1)), $((p(X), X > 1)),',
                 '                                $(r(_)), $(p(_)), $((q(Y), q(Y))), $(fail),',
                 '                                $(catch(q(_), _, true)), $(s(_))]), t(G, R) ), Rs),',
                 '    write(Rs), nl.' ]),
    last_line_of(F, main, 30000, U),
    check('untraced: deterministic, nondeterministic and failed', U,
          '[yes,nondet,yes,yes,yes,nondet,yes,fail,yes,yes]'),
    cocolog(C),
    sh_join([C, ' --trace run ', F, ' main 2>/dev/null'], Cmd),
    proc_run(Cmd, 30000, Out, _),
    (   chomp(Out, Body), codes_lines(Body, Lines), Lines \== [], last(Lines, L), atom_codes(T, L)
    ->  true
    ;   T = nothing
    ),
    check('traced: the same answers', T, '[yes,nondet,yes,yes,yes,nondet,yes,fail,yes,yes]'),
    %% a disjunction's frame is a choice point whatever its slot held before
    %% (`last' is a clause frame's alone)
    atom_concat(D, '/det_traced_or.pl', F5),
    fixture(F5, [ 'q(1).',
                  't(G, R) :- catch(( G -> R = yes ; R = no ), error(E, _),',
                  '    ( E = determinism_error(_, _, W, _) -> R = W ; R = E )).',
                  'main :- t($(q(_)), A), t($((true ; true)), B), t($(q(_)), C), t($((q(_) ; true)), D),',
                  '    t($((fail ; true ; true)), E), write([A, B, C, D, E]), nl.' ]),
    sh_join([C, ' --trace run ', F5, ' main 2>/dev/null'], Cmd5),
    proc_run(Cmd5, 30000, Out5, _),
    (   chomp(Out5, Body5), codes_lines(Body5, Lines5), Lines5 \== [], last(Lines5, L5),
        atom_codes(T5, L5)
    ->  true
    ;   T5 = nothing
    ),
    check('traced: a disjunction''s frame is a choice point', T5, '[yes,nondet,yes,nondet,nondet]'),
    %% and failing into $/1's own frame is no Redo of the clause it stands in
    atom_concat(D, '/det_redo.pl', F7),
    fixture(F7, [ 'p :- catch($(fail), _, true).', 'main :- p.' ]),
    sh_join([C, ' --trace run ', F7, ' main 2>&1'], Cmd7),
    proc_run(Cmd7, 30000, Out7, _), atom_codes(A7, Out7),
    ( sub_atom(A7, _, _, _, 'Redo') -> R7 = redo ; R7 = none ),
    check('failing into $/1''s own frame prints no Redo', R7, none),
    %% a body deeper than the store's compile walks (256 constructs) keeps
    %% its `@' where the walk stops, as a qualifier is kept there
    atom_concat(D, '/det_deep.pl', F6),
    fixture(F6, [ 'mk(0, G, G) :- !.', 'mk(N, G0, \\+ G) :- N1 is N - 1, mk(N1, G0, G).',
                  'has_at(T) :- compound(T), ( T = @(_, _) -> true ; T =.. [_|As], member(A, As), has_at(A) ).',
                  'main :- mk(300, p, B), assertz((deep :- @(B, m))), clause(deep, Body),',
                  '    ( has_at(Body) -> write(kept) ; write(lost) ), nl.' ]),
    last_line_of(F6, main, 30000, W6),
    check('a body deeper than the compile''s walk keeps its @ where the walk stops', W6, kept),
    %% trace/0 inside $(G): a frame pushed before it, retried to its last
    %% clause under the trace, is gone as it is untraced, and one that
    %% still has a clause to try is a choice point though its slot held a
    %% traced frame that had none (`last' is the traced push's)
    atom_concat(D, '/det_trace_on.pl', F2),
    fixture(F2, [ ':- dynamic d/1.', 'd(1). d(2). d(3).',
                  'p(1). p(2). q(1). on(1) :- trace, fail. on(2).',
                  'r :- q(_), q(_), q(_), q(_), q(_).',
                  't(G, R) :- catch(( G -> R = yes ; R = no ), error(E, _),',
                  '    ( E = determinism_error(_, _, W, _) -> R = W ; R = E )).',
                  'main :- t($((p(X), on(X))), A), notrace, trace, r, !, notrace,',
                  '    t($((p(_), trace)), B), notrace,',
                  '    d(Z), Z == 1, retract(d(3)), t($((d(Y), on(Y))), C), notrace,',
                  '    write([A, B, C]), nl.' ]),
    last_line_of(F2, main, 30000, V),
    check('trace/0 inside $(G): a spent frame goes, a live one stays', V, '[yes,nondet,yes]'),
    %% and a predicate with a dead clause (the logical update view) selects
    %% out of line, and says so of its last candidate too
    atom_concat(D, '/det_traced_dead.pl', F3),
    fixture(F3, [ ':- dynamic r/1.', 'r(1). r(2).',
                  't(G, R) :- catch(( G -> R = yes ; R = no ), error(E, _),',
                  '    ( E = determinism_error(_, _, W, _) -> R = W ; R = E )).',
                  'main :- r(X), X == 1, retract(r(2)), t($(r(_)), A), write(A), nl.' ]),
    last_line_of(F3, main, 30000, W1),
    check('untraced: a call that cannot see the dead clause is deterministic', W1, yes),
    sh_join([C, ' --trace run ', F3, ' main 2>/dev/null'], Cmd3),
    proc_run(Cmd3, 30000, Out3, _),
    (   chomp(Out3, Body3), codes_lines(Body3, Lines3), Lines3 \== [], last(Lines3, L3),
        atom_codes(T3, L3)
    ->  true
    ;   T3 = nothing
    ),
    check('traced: the same', T3, yes),
    %% the exit is the engine's own: one a program writes names no frame of
    %% `$/1''s, and cuts nothing
    atom_concat(D, '/det_marker.pl', F4),
    fixture(F4, [ 'm(C, R) :- ( member(X, [1, 2]), ''$det_exit''(C, $(true), x), X == 2 -> R = yes ; R = no ).',
                  'main :- m(0, A), m(99999999, B), write([A, B]), nl.' ]),
    last_line_of(F4, main, 30000, W4),
    check('a $/1 exit a program wrote cuts nothing', W4, '[yes,yes]').

%% $/0 ANSWERS AS IT DOES UNDER TRACE, UNDER A COLLECTOR THAT RUNS EVERY
%% 2000 CELLS, AND IN A MACHINE FROZEN AND THAWED EACH 25 INFERENCES
%% (3.21.0). test/files/det_guard.pl holds swipl's answers untraced; here
%% the same file's: a traced call keeps its frame, and the guard reads a
%% last call past the Exit marker the trace puts after it (`coco_det_kk');
%% a collection moves the guard frame's exit marker, and the guard on is
%% read again from it (`coco_det_top'); and a thaw finds the innermost
%% guard frame again, the topmost GOAL frame that is one
%% (`coco_det_unwound'). A guard frame is no Redo of anything.
det_guard_runs(D) :-
    section('$/0 under trace, a collector, and a freeze and a thaw'),
    cocolog(C),
    sh_join([C, ' --local run test/files/det_guard.pl main 2>/dev/null'], Cmd0),
    proc_run(Cmd0, 60000, Out0, _), atom_codes(U, Out0),
    ( sub_atom(U, _, _, _, 'caught(error(determinism_error(p/1,det,nondet,guard_in_caller)')
    ->  H = yes
    ;   H = no
    ),
    check('untraced: the case answers', H, yes),
    sh_join([C, ' --trace --local run test/files/det_guard.pl main 2>/dev/null'], Cmd1),
    proc_run(Cmd1, 120000, Out1, _), atom_codes(T, Out1),
    check('traced: the same answers', T, U),
    sh_join(['COCOLOG_GC_CELLS=2000 ', C, ' --local run test/files/det_guard.pl main 2>/dev/null'], Cmd2),
    proc_run(Cmd2, 60000, Out2, _), atom_codes(G, Out2),
    check('a collection every 2000 cells: the same answers', G, U),
    sh_join(['COCOLOG_GC_CELLS=2000 COCOLOG_KMAT=2 ', C,
             ' --local run test/files/det_guard.pl main 2>/dev/null'], Cmd3),
    proc_run(Cmd3, 60000, Out3, _), atom_codes(K, Out3),
    check('each collection a freeze''s materialisation: the same answers', K, U),
    %% a machine frozen and thawed each 25 inferences, its guard frames
    %% on the choice stack across every turn
    atom_concat(D, '/det_turns.pl', F),
    fixture(F, [ 'p(1). p(2).', 'cnt(0) :- !.', 'cnt(N) :- $, N1 is N - 1, cnt(N1).',
                 'g1 :- $, cnt(40), p(_).', 'g2 :- $, cnt(40), q2.', 'q2 :- cnt(30), fail.' ]),
    atom_concat(D, '/det_turns_kb', Kb),
    sh_join([C, ' --embed ', Kb, ' consult ', F, ' >/dev/null 2>&1'], CCons),
    shl([CCons]),
    det_turns(C, Kb, g1, E1),
    check('frozen and thawed: a last call''s nondet exit', E1,
          'error(determinism_error(p/1,det,nondet,guard_in_caller),context(p/1,_))'),
    det_turns(C, Kb, g2, E2),
    check('frozen and thawed: a last call''s failure', E2,
          'error(determinism_error(q2/0,det,fail,guard_in_caller),context(q2/0,_))'),
    %% and failing into a guard frame prints no Redo
    atom_concat(D, '/det_guard_redo.pl', F8),
    fixture(F8, [ 'q(1).', 'p :- catch(($, q(_), fail), _, true).', 'main :- p.' ]),
    sh_join([C, ' --trace run ', F8, ' main 2>&1'], Cmd8),
    proc_run(Cmd8, 30000, Out8, _), atom_codes(A8, Out8),
    ( sub_atom(A8, _, _, _, 'Redo') -> R8 = redo ; R8 = none ),
    check('failing into a guard frame prints no Redo', R8, none).

%% REPEAT/0 ANSWERS AS IT DOES UNDER TRACE, UNDER A COLLECTOR THAT RUNS
%% EVERY 2000 CELLS, AND IN A MACHINE FROZEN AND THAWED EACH 25 INFERENCES
%% (3.39.0). test/files/repeat.pl holds swipl's answers untraced; here the
%% same file's. Under trace a walk is still a guarded frame's last call,
%% though the trace puts its Exit marker after it (`coco_det_kk'). A
%% collection and a freeze's materialisation keep the WALK frame, whose
%% place is bit 49. A machine frozen and thawed each 25 inferences answers
%% again at each retry of the frame it thawed, its count kept by
%% nb_setarg/3.
repeat_runs(D) :-
    section('repeat/0 under trace, a collector, and a freeze and a thaw'),
    cocolog(C),
    sh_join([C, ' --local run test/files/repeat.pl main 2>/dev/null'], Cmd0),
    proc_run(Cmd0, 60000, Out0, _), atom_codes(U, Out0),
    (   sub_atom(U, _, _, _, 'clause_last-caught(error(determinism_error(repeat/0,det,nondet,guard_in_caller)')
    ->  H = yes
    ;   H = no
    ),
    check('untraced: the case answers', H, yes),
    sh_join([C, ' --trace --local run test/files/repeat.pl main 2>/dev/null'], Cmd1),
    proc_run(Cmd1, 120000, Out1, _), atom_codes(T, Out1),
    check('traced: the same answers', T, U),
    sh_join(['COCOLOG_GC_CELLS=2000 ', C, ' --local run test/files/repeat.pl main 2>/dev/null'], Cmd2),
    proc_run(Cmd2, 60000, Out2, _), atom_codes(G, Out2),
    check('a collection every 2000 cells: the same answers', G, U),
    sh_join(['COCOLOG_GC_CELLS=2000 COCOLOG_KMAT=2 ', C,
             ' --local run test/files/repeat.pl main 2>/dev/null'], Cmd3),
    proc_run(Cmd3, 60000, Out3, _), atom_codes(K, Out3),
    check('each collection a freeze''s materialisation: the same answers', K, U),
    atom_concat(D, '/repeat_turns.pl', F),
    fixture(F, [ 'cnt(0) :- !.', 'cnt(N) :- N1 is N - 1, cnt(N1).',
                 'rg :- T = c(0), repeat, arg(1, T, N), N1 is N + 1, nb_setarg(1, T, N1),',
                 '      cnt(5), N1 >= 8, !, write(N1), nl.' ]),
    atom_concat(D, '/repeat_turns_kb', Kb),
    sh_join([C, ' --embed ', Kb, ' consult ', F, ' >/dev/null 2>&1'], CCons),
    shl([CCons]),
    det_turns(C, Kb, rg, E1),
    check('frozen and thawed each 25 inferences: an answer at each retry', E1, '8_').

%% b_setval/2's boxes (3.52.0) under trace and under a collector that runs
%% every 2000 cells: test/files/global_vars.pl holds swipl's answers
%% untraced; here the same file's, the box of a live key a root of every
%% collection and its place moved with the slide (`coco_heap_collect'),
%% and with each collection a freeze's materialisation, kept and put back.
%% The case writes the files it loads, so each run has a sandbox of its own.
gvars_runs(D) :-
    section('b_setval/2 under trace and a collector'),
    cocolog(C),
    absolute_file_name('test/files/global_vars.pl', F),
    findall(Tag-Out,
            ( member(Tag-Pre-Opt, [ plain-''-'', trace-''-'--trace ',
                                    gc-'COCOLOG_GC_CELLS=2000 '-'',
                                    kmat1-'COCOLOG_GC_CELLS=2000 COCOLOG_KMAT=1 '-'',
                                    kmat2-'COCOLOG_GC_CELLS=2000 COCOLOG_KMAT=2 '-'' ]),
              atomic_list_concat([D, '/gvars_', Tag], SB),
              sh_join(['mkdir -p ', SB, ' && cd ', SB, ' && ', Pre, C, ' ', Opt,
                       '--local run ', F, ' main 2>/dev/null'], Cmd),
              proc_run(Cmd, 120000, O, _), atom_codes(Out, O) ),
            [_-U, _-T, _-G, _-K1, _-K2]),
    ( sub_atom(U, _, _, _, '-- a load''s hooks') -> H = yes ; H = no ),
    check('untraced: the case answers', H, yes),
    check('traced: the same answers', T, U),
    check('a collection every 2000 cells: the same answers', G, U),
    check('each collection a freeze''s materialisation put back: the same answers', K1, U),
    check('each collection a freeze''s materialisation kept: the same answers', K2, U),
    %% A DEAD BOX'S PLACE WRITTEN OVER IS NO BOX: a term built where it
    %% stood, each argument written the process's first box's serial, 1,
    %% holds its serial and a value that is no dead mark, and its header
    %% tells it apart
    atom_concat(D, '/gvars_header.pl', HF),
    fixture(HF, [ 'wide(_, I, N) :- I > N, !.',
                  'wide(T, I, N) :- setarg(I, T, 1), I1 is I + 1, wide(T, I1, N).',
                  'main :- ( b_setval(k, x), fail ; true ), functor(T, f, 30), wide(T, 1, 30),',
                  '        ( nb_current(k, V) -> write(V) ; write(unset) ), nl.' ]),
    sh_join([C, ' --local run ', HF, ' main 2>&1'], HCmd),
    shell(HCmd, HOut, HExit),
    check('a dead box''s place written over: no box', HOut-HExit, unset-0),
    %% A DIRECTIVE'S COPY OF A GROUND GLOBAL OUTLIVES IT: what the directive
    %% did ends with it, and the copy's sentinel stays, so the directives
    %% after it share the one copy. Undone with the rest, each directive
    %% copied the global again, 100 of them a list of 600 each; and each
    %% binds a variable of its own first -- the one that copies it too --
    %% so the undo moves the sentinel down over the binding's entry, and
    %% the copy is told where it went
    atom_concat(D, '/gvars_copies.pl', CF),
    findall(':- X = a, nb_getval(big, _), X == a.', between(1, 98, _), Mid),
    append([ [ ':- numlist(1, 600, L), nb_setval(big, L).',
               ':- X = a, nb_getval(big, _), X == a, statistics(globalused, U), nb_setval(u1, U).' ],
             Mid,
             [ ':- X = a, nb_getval(big, _), X == a, statistics(globalused, U), nb_setval(u2, U).',
               'main :- nb_getval(u1, A), nb_getval(u2, B), Dif is B - A,',
               '        ( Dif < 10000 -> write(shared) ; write(Dif) ), nl.' ] ], CLs),
    fixture(CF, CLs),
    sh_join(['COCOLOG_GC_CELLS=100000000 ', C, ' --local run ', CF, ' main 2>&1'], CCmd),
    shell(CCmd, COut, CExit),
    check('a directive''s copy of a ground global, shared by the directives after it', COut-CExit, shared-0).

%% A GROUND GLOBAL'S COPY, THE PIN AND THE COLLECTOR (3.78.16):
%% test/files/global_pin.pl holds swipl's answers untraced; here the same
%% file's under trace, under a collector that runs every 2000 cells and with
%% each collection a freeze's materialisation, put back and kept. And a
%% write into a fresh term built where a taken copy stood pins nothing: a
%% failure-driven loop whose every turn reads a global, fails past its copy,
%% builds a term there and nb_setarg/3s all of it keeps none of its turns --
%% the freeze raises only the marks over the term, its turn's own -- where a
%% write the pin took for one into the taken copy raised every mark, and two
%% thousand turns kept their cells.
gpin_runs(D) :-
    section('a global''s copy, the pin and the collector'),
    cocolog(C),
    absolute_file_name('test/files/global_pin.pl', F),
    findall(Tag-Out,
            ( member(Tag-Pre-Opt, [ plain-''-'', trace-''-'--trace ',
                                    gc-'COCOLOG_GC_CELLS=2000 '-'',
                                    kmat1-'COCOLOG_GC_CELLS=2000 COCOLOG_KMAT=1 '-'',
                                    kmat2-'COCOLOG_GC_CELLS=2000 COCOLOG_KMAT=2 '-'' ]),
              sh_join([Pre, C, ' ', Opt, '--local run ', F, ' main 2>/dev/null'], Cmd),
              proc_run(Cmd, 120000, O, _), atom_codes(Out, O) ),
            [_-U, _-T, _-G, _-K1, _-K2]),
    ( sub_atom(U, _, _, _, 'c7-yes([a,b,class,c])') -> H = yes ; H = no ),
    check('untraced: the case answers', H, yes),
    check('traced: the same answers', T, U),
    check('a collection every 2000 cells: the same answers', G, U),
    check('each collection a freeze''s materialisation put back: the same answers', K1, U),
    check('each collection a freeze''s materialisation kept: the same answers', K2, U),
    atom_concat(D, '/gpin_turns.pl', PF),
    fixture(PF, [ 'fill(_, I, N) :- I > N, !.',
                  'fill(T, I, N) :- nb_setarg(I, T, x), I1 is I + 1, fill(T, I1, N).',
                  'main :- nb_setval(g, [a, b, c]), statistics(globalused, U0),',
                  '        ( between(1, 2000, _), ( nb_getval(g, L), L = [_|_], fail ; true ),',
                  '          functor(T, f, 16), fill(T, 1, 16), fail',
                  '        ; true ),',
                  '        statistics(globalused, U1), Dif is U1 - U0,',
                  '        ( Dif < 4000 -> write(none_kept) ; write(Dif) ), nl.' ]),
    sh_join(['COCOLOG_GC_CELLS=100000000 ', C, ' --local run ', PF, ' main 2>&1'], PCmd),
    shell(PCmd, POut, PExit),
    check('a write into a fresh term where a taken copy stood: no turn kept', POut-PExit, none_kept-0).

%% FINDNSOLS/4,5'S BAGS (3.72.0) under trace, under a collector that runs
%% every 2000 cells and with each collection a freeze's materialisation:
%% test/files/findnsols.pl holds swipl's answers untraced; here the same
%% file's -- a chunk's answers wait in a store of their bag's own, outside
%% every heap a collection moves, and their floats and strings kept by the
%% table reclamation's mark. A machine frozen inside a findnsols/4 call
%% (`cocolog step') keeps no bag: the answer after the thaw raises
%% existence_error(findall_bag, B), and names no bag another call made
%% since. And what a call's cleanup gives back is given back: a hundred
%% thousand calls cut after their first chunk run under a ceiling a
%% hundred thousand bags would pass.
findnsols_runs(D) :-
    section('findnsols/4 under trace, a collector, a freeze and a thaw'),
    cocolog(C),
    findall(Tag-Out,
            ( member(Tag-Pre-Opt, [ plain-''-'', trace-''-'--trace ',
                                    gc-'COCOLOG_GC_CELLS=2000 '-'',
                                    kmat1-'COCOLOG_GC_CELLS=2000 COCOLOG_KMAT=1 '-'',
                                    kmat2-'COCOLOG_GC_CELLS=2000 COCOLOG_KMAT=2 '-'' ]),
              sh_join([Pre, C, ' ', Opt, '--local run test/files/findnsols.pl main 2>/dev/null'], Cmd),
              proc_run(Cmd, 120000, O, _), atom_codes(Out, O) ),
            [_-U, _-T, _-G, _-K1, _-K2]),
    ( sub_atom(U, _, _, _, 'c1-[11,12]-last') -> H = yes ; H = no ),
    check('untraced: the case answers', H, yes),
    check('traced: the same answers', T, U),
    check('a collection every 2000 cells: the same answers', G, U),
    check('each collection a freeze''s materialisation put back: the same answers', K1, U),
    check('each collection a freeze''s materialisation kept: the same answers', K2, U),
    atom_concat(D, '/fn_turns.pl', F),
    fixture(F, [ 'cnt(0) :- !.', 'cnt(N) :- N1 is N - 1, cnt(N1).',
                 'fz :- findnsols(3, X, ( between(1, 9, X), cnt(5) ), L), write(L), nl, fail.',
                 'fz.' ]),
    atom_concat(D, '/fn_turns_kb', Kb),
    sh_join([C, ' --embed ', Kb, ' consult ', F, ' >/dev/null 2>&1'], CCons),
    shl([CCons]),
    det_turns(C, Kb, fz, E1),
    ( sub_atom(E1, 0, _, _, 'error(existence_error(findall_bag,') -> R1 = raised ; R1 = E1 ),
    check('frozen and thawed: the bag gone, the next answer raises', R1, raised),
    %% and a bag the goal makes after the thaw, still open at that answer,
    %% has another handle: the machine it thawed into counts from its own
    %% seed, not from the first handle again. The turn of 600 inferences
    %% ends inside cnt(400), some 800 of them, once the outer bag is made
    %% and before the inner one is, and the next turn holds the inner call
    %% and the outer's next answer: a thawed machine that counted from 1
    %% again gave the inner bag the outer's handle, and the outer's chunk
    %% was the inner's answers (`[[p]]', then the raise)
    atom_concat(D, '/fn_turns2.pl', F2),
    fixture(F2, [ 'cnt(0) :- !.', 'cnt(N) :- N1 is N - 1, cnt(N1).',
                  'fy :- findnsols(2, Z, ( between(1, 3, _), cnt(400), findnsols(1, Y, member(Y, [p, q]), Z) ), L),',
                  '      write(L), nl, fail.',
                  'fy.' ]),
    atom_concat(D, '/fn_turns2_kb', Kb2),
    sh_join([C, ' --embed ', Kb2, ' consult ', F2, ' >/dev/null 2>&1'], CCons2),
    shl([CCons2]),
    det_turns(C, Kb2, fy, 600, E2),
    ( sub_atom(E2, 0, _, _, 'error(existence_error(findall_bag,') -> R2 = raised ; R2 = E2 ),
    check('frozen and thawed: a bag made after the thaw takes no stale handle', R2, raised),
    atom_concat(D, '/fn_loop.pl', LF),
    fixture(LF, [ 'main :- forall(between(1, 100000, _), once(findnsols(1, X, member(X, [a, b]), _))),',
                  '        findnsols(2, Y, member(Y, [c, d, e]), L), write(L), nl.' ]),
    sh_join(['ulimit -v 120000; ', C, ' --local run ', LF, ' main 2>&1'], LCmd),
    shell(LCmd, LOut, LExit),
    check('a hundred thousand calls cut: each bag given back', LOut-LExit, '[c,d]'-0).

%% CALL_WITH_INFERENCE_LIMIT/3 UNDER TRACE, A COLLECTOR, A FREEZE AND A THAW
%% (3.73.0). test/files/inference_limit.pl holds swipl's answers untraced;
%% here the same file's under trace -- which counts what an untraced run
%% counts -- and under a collection every 2000 cells, whose moves the limit
%% (a count, no cell) passes untouched. A machine frozen inside a call
%% (`cocolog step') keeps its limit (the `X' section): thawed, the goal
%% raises where it would have, a loop's limit two turns and a half away,
%% and a goal under it answers `!' and `true' as it would. And the limit
%% beside call_limited/3, cocolog's own: a limit raised inside its search
%% comes out of it, its stop inside a limit's goal is its own answer, and
%% a goal that raised spends what its limit gave it, not what the meter
%% around it would have let it.
il_runs(D) :-
    section('call_with_inference_limit/3 under trace, a collector, a freeze and a thaw'),
    cocolog(C),
    findall(Tag-Out,
            ( member(Tag-Pre-Opt, [ plain-''-'', trace-''-'--trace ',
                                    gc-'COCOLOG_GC_CELLS=2000 '-'',
                                    kmat1-'COCOLOG_GC_CELLS=2000 COCOLOG_KMAT=1 '-'',
                                    kmat2-'COCOLOG_GC_CELLS=2000 COCOLOG_KMAT=2 '-'' ]),
              sh_join([Pre, C, ' ', Opt, '--local run test/files/inference_limit.pl main 2>/dev/null'], Cmd),
              proc_run(Cmd, 300000, O, _), atom_codes(Out, O) ),
            [_-U, _-T, _-G, _-K1, _-K2]),
    ( sub_atom(U, _, _, _, 'n2-yes(call_with_inference_limit(call_with_inference_limit(loop,100000,inference_limit_exceeded),1000,!))') -> H = yes ; H = no ),
    check('untraced: the case answers', H, yes),
    check('traced: the same answers', T, U),
    check('a collection every 2000 cells: the same answers', G, U),
    check('each collection a freeze''s materialisation put back: the same answers', K1, U),
    check('each collection a freeze''s materialisation kept: the same answers', K2, U),
    atom_concat(D, '/il_turns.pl', F),
    fixture(F, [ 'cnt(0) :- !.', 'cnt(N) :- N1 is N - 1, cnt(N1).',
                 'loop :- loop.',
                 'il1 :- call_with_inference_limit(loop, 1500, R), write(R), nl.',
                 'il2 :- call_with_inference_limit(cnt(400), 1000, R), write(R), nl.',
                 'il3 :- call_with_inference_limit(member(X, [a,b]), 1000, R), write(X-R), nl, fail.',
                 'il3.' ]),
    atom_concat(D, '/il_turns_kb', Kb),
    sh_join([C, ' --embed ', Kb, ' consult ', F, ' >/dev/null 2>&1'], CCons),
    shl([CCons]),
    det_turns(C, Kb, il1, 600, E1),
    check('frozen and thawed: a loop raises at its limit', E1, 'inference_limit_exceeded_'),
    det_turns(C, Kb, il2, E2),
    check('frozen and thawed: a goal under its limit', E2, '!_'),
    det_turns(C, Kb, il3, E3),
    check('frozen and thawed: each answer of a goal that left a choice point', E3, 'a-trueb-!_'),
    atom_concat(D, '/il_metered.pl', MF),
    fixture(MF, [ 'loop :- loop.',
                  'pv(T) :- \\+ \\+ ( numbervars(T, 0, _), print(T) ), nl.',
                  'main :- call_with_inference_limit(call_limited(loop, 100000, R1), 1000, R2), pv(R1-R2),',
                  '        call_limited(call_with_inference_limit(loop, 100000, R3), 1000, R4), pv(R3-R4),',
                  '        call_metered(call_with_inference_limit(loop, 1000, R5), 100000, U5, S5),',
                  '        ( U5 < 1100 -> pv(R5-S5) ; pv(spent(U5)) ),',
                  '        call_with_inference_limit(call_limited(loop, 100, R6), 1000, R7), pv(R6-R7).' ]),
    sh_join([C, ' --local run ', MF, ' main 2>&1'], MCmd),
    proc_run(MCmd, 60000, MO, _), atom_codes(MA, MO),
    check('beside call_limited/3 and call_metered/4', MA,
          'A-inference_limit_exceeded\nA-inference_limit_exceeded\ninference_limit_exceeded-true\ninference_limit_exceeded-!\n').

%% CALL_WITH_DEPTH_LIMIT/3 UNDER TRACE, A COLLECTOR, A FREEZE AND A THAW
%% (3.74.0). test/files/depth_limit.pl holds swipl's answers untraced; here
%% the same file's under trace, whose ports no level counts, and under a
%% collection every 2000 cells, which moves each level marker the
%% continuation holds ('$dl'/1, a term like any goal), and under the
%% freeze's materialisation, which builds them as terms. A machine frozen
%% inside a call (`cocolog step', 25 inferences a turn) keeps its depth
%% state (the `D' section): thawed, a loop is failed at its limit eight
%% turns on, a count reaches the depth it would have, each answer of a goal
%% that left a choice point its own depth, and a nested call its own limit
%% under the outer's. Each answer is swipl 9.0.4's.
dl_runs(D) :-
    section('call_with_depth_limit/3 under trace, a collector, a freeze and a thaw'),
    cocolog(C),
    findall(Tag-Out,
            ( member(Tag-Pre-Opt, [ plain-''-'', trace-''-'--trace ',
                                    gc-'COCOLOG_GC_CELLS=2000 '-'',
                                    kmat1-'COCOLOG_GC_CELLS=2000 COCOLOG_KMAT=1 '-'',
                                    kmat2-'COCOLOG_GC_CELLS=2000 COCOLOG_KMAT=2 '-'' ]),
              sh_join([Pre, C, ' ', Opt, '--local run test/files/depth_limit.pl main 2>/dev/null'], Cmd),
              proc_run(Cmd, 300000, O, _), atom_codes(Out, O) ),
            [_-U, _-T, _-G, _-K1, _-K2]),
    ( sub_atom(U, _, _, _, 'n4-call_with_depth_limit((call_with_depth_limit(h3,10,3),h3),10,4)') -> H = yes ; H = no ),
    check('untraced: the case answers', H, yes),
    check('traced: the same answers', T, U),
    check('a collection every 2000 cells: the same answers', G, U),
    check('each collection a freeze''s materialisation put back: the same answers', K1, U),
    check('each collection a freeze''s materialisation kept: the same answers', K2, U),
    atom_concat(D, '/dl_turns.pl', F),
    fixture(F, [ 'cnt(0) :- !.', 'cnt(N) :- N1 is N - 1, cnt(N1).',
                 'loop :- loop.',
                 'dl1 :- call_with_depth_limit(loop, 200, R), write(R), nl.',
                 'dl2 :- call_with_depth_limit(cnt(100), 1000, R), write(R), nl.',
                 'dl3 :- call_with_depth_limit((member(X, [a,b,c]), cnt(10)), 30, R), write(X-R), nl, fail.',
                 'dl3.',
                 'dl4 :- call_with_depth_limit(call_with_depth_limit(cnt(50), 100, R1), 100, R2), write(R1-R2), nl.',
                 'dl5 :- call_with_depth_limit(cnt(100), 50, R), write(R), nl.' ]),
    atom_concat(D, '/dl_turns_kb', Kb),
    sh_join([C, ' --embed ', Kb, ' consult ', F, ' >/dev/null 2>&1'], CCons),
    shl([CCons]),
    det_turns(C, Kb, dl1, E1),
    check('frozen and thawed: a loop failed at its limit', E1, 'depth_limit_exceeded_'),
    det_turns(C, Kb, dl2, E2),
    check('frozen and thawed: a count reaches its depth', E2, '101_'),
    det_turns(C, Kb, dl3, E3),
    check('frozen and thawed: each answer of a goal that left a choice point', E3, 'a-12b-12c-12_'),
    det_turns(C, Kb, dl4, E4),
    check('frozen and thawed: a nested call under the outer one', E4, '51-2_'),
    det_turns(C, Kb, dl5, E5),
    check('frozen and thawed: a count past its limit', E5, 'depth_limit_exceeded_'),
    %% a last call's level is one deeper and its frame its parent's: two
    %% million levels of a count, a count through an if-then-else and one
    %% whose first clause fails, inside a stack limit of 60 MB, as swipl's
    %% runs them; a continuation that kept a marker a level held two
    %% million of them, past the limit
    atom_concat(D, '/dl_deep.pl', DF),
    fixture(DF, [ 'cnt(0) :- !.', 'cnt(N) :- N1 is N - 1, cnt(N1).',
                  'cnt2(N) :- ( N =:= 0 -> true ; N1 is N - 1, cnt2(N1) ).',
                  'cnt3(N) :- N > 0, !, N1 is N - 1, cnt3(N1).', 'cnt3(0).',
                  'main :- set_prolog_flag(stack_limit, 60000000),',
                  '        call_with_depth_limit(cnt(2000000), 10000000, R1),',
                  '        call_with_depth_limit(cnt2(2000000), 10000000, R2),',
                  '        call_with_depth_limit(cnt3(2000000), 10000000, R3),',
                  '        call_with_depth_limit(cnt(2000000), 1000000, R4),',
                  '        write(R1-R2-R3-R4), nl.' ]),
    sh_join([C, ' --local run ', DF, ' main 2>&1'], DCmd),
    proc_run(DCmd, 120000, DO, _), atom_codes(DA, DO),
    check('a recursion two million levels deep inside 60 MB', DA,
          '2000001-2000002-2000002-depth_limit_exceeded\n').

%% SWIPL'S JIT INDEX ANSWERS AS IT DOES UNDER TRACE, UNDER A COLLECTOR THAT
%% RUNS EVERY 2000 CELLS, AND AFTER THE CLAUSES CHANGE (3.24.0).
%% test/files/jit_index.pl holds swipl's answers untraced; here the same
%% file's under trace, where a traced call is keyed on the argument the
%% untraced one would be (`coco_trace_kpos'), and under the collector. And
%% the argument is chosen again once the clauses have changed
%% (`coco_jit_speedup', by `tver'): of `ja/2' the first argument promises
%% least at the first call and as much as the second after the assertz, so
%% the call goes back to it; of `jb/3' the second promises as much as the
%% third at the first call and less after. Each call leaves no choice point
%% here. Not swipl's (COMPAT.md): its index, once built at the first call,
%% is walked by every later call that can key it whatever the clauses come
%% to promise, and swipl leaves a choice point at the second of each pair.
jit_runs(D) :-
    section('the JIT index under trace, a collector, and after an assertz'),
    cocolog(C),
    sh_join([C, ' --local run test/files/jit_index.pl main 2>/dev/null'], Cmd0),
    proc_run(Cmd0, 60000, Out0, _), atom_codes(U, Out0),
    ( sub_atom(U, _, _, _, 'det(cw([''_''|''_'']))') -> H = yes ; H = no ),
    check('untraced: the case answers', H, yes),
    sh_join([C, ' --trace --local run test/files/jit_index.pl main 2>/dev/null'], Cmd1),
    proc_run(Cmd1, 120000, Out1, _), atom_codes(T, Out1),
    check('traced: the same answers', T, U),
    sh_join(['COCOLOG_GC_CELLS=2000 ', C, ' --local run test/files/jit_index.pl main 2>/dev/null'], Cmd2),
    proc_run(Cmd2, 60000, Out2, _), atom_codes(G, Out2),
    check('a collection every 2000 cells: the same answers', G, U),
    atom_concat(D, '/jit_again.pl', F),
    fixture(F, [ ':- dynamic ja/2, jb/3.',
                 'ja(a, x). ja(a, y).',
                 'jb(_, a, x). jb(_, b, y).',
                 'dd(G) :- $, G, true.',
                 'd(G) :- catch((dd(G) -> R = det ; R = fail), error(E, _), R = E), print(R), nl.',
                 'main :- d(ja(a, y)), assertz(ja(b, y)), d(ja(a, y)),',
                 '        d(jb(_, a, x)), assertz(jb(_, a, z)), d(jb(_, a, x)).' ]),
    sh_join([C, ' --local run ', F, ' main 2>&1'], Cmd3),
    proc_run(Cmd3, 30000, Out3, _), atom_codes(A3, Out3),
    check('the argument chosen again after an assertz', A3, 'det\ndet\ndet\ndet\n').

%% GOAL run as machine NAME of store KB, 25 inferences a turn, or STEPS:
%% what it printed, its variables `_'
det_turns(C, Kb, Goal, Printed) :-
    det_turns(C, Kb, Goal, 25, Printed).

det_turns(C, Kb, Goal, Steps, Printed) :-
    atom_concat(m_, Goal, Name),
    sh_join([C, ' --embed ', Kb, ' start ', Name, ' "catch(', Goal, ', E, true), print(E), nl" >/dev/null 2>&1'],
            Start),
    shl([Start]),
    det_turn(C, Kb, Name, Steps, 0, [], Cs),
    atom_codes(A0, Cs),
    det_text(A0, Printed).

det_turn(_, _, _, _, 40, Acc, Acc) :- !.
det_turn(C, Kb, Name, Steps, I, Acc, Cs) :-
    sh_join([C, ' --embed ', Kb, ' --steps ', Steps, ' step ', Name, ' 2>&1'], Cmd),
    proc_run(Cmd, 30000, Out, _),
    atom_codes(A, Out),
    (   sub_atom(A, B, _, _, ': suspended at')
    ->  sub_atom(A, 0, B, _, Before), det_before(Before, Name, Mine),
        atom_codes(Mine, MC), append(Acc, MC, Acc1),
        I1 is I + 1,
        det_turn(C, Kb, Name, Steps, I1, Acc1, Cs)
    ;   sub_atom(A, B, _, _, ': finished after')
    ->  sub_atom(A, 0, B, _, Before), det_before(Before, Name, Mine0),
        atom_codes(Mine0, MC0), append(Acc, MC0, Cs)
    ;   Cs = Acc
    ).

%% what a turn printed before its status line: the text before NAME, the
%% answer lines (`  1. ...') left out
det_before(Before, Name, Mine) :-
    (   sub_atom(Before, P, _, _, Name) -> sub_atom(Before, 0, P, _, B0) ; B0 = Before ),
    atomic_list_concat(Ls, '\n', B0),
    exclude([L]>>sub_atom(L, 0, _, _, '  '), Ls, Keep),
    atomic_list_concat(Keep, '', Mine).

%% the text with each `_G123' written `_'
det_text(A0, A) :-
    atom_codes(A0, Cs0),
    det_vars(Cs0, Cs),
    atom_codes(A, Cs).

det_vars([], []).
det_vars([0'_, 0'G|T0], [0'_|T]) :- !, det_digits(T0, T1), det_vars(T1, T).
det_vars([C|T0], [C|T]) :- det_vars(T0, T).

det_digits([C|T0], T) :- C >= 0'0, C =< 0'9, !, det_digits(T0, T).
det_digits(T, T).
