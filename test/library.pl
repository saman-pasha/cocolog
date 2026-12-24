%% use_module, like SWI's: libraries load at run time.
%%
%% WHAT IT IS CHECKING, and why each part is there:
%%
%%   A REGISTERED MODULE ANSWERS AT ONCE. `use_module(library(lists))'
%%   finds the linked-in module and succeeds without touching the disk.
%%
%%   A .pl LIBRARY LOADS FROM THE LIBRARY PATH -- as a goal and as a
%%   `:- use_module' directive in a consulted file -- and loading twice
%%   answers everything ONCE: the file registers as a clauses-only
%%   module, and a module's clauses never load twice into one store.
%%
%%   A .so LIBRARY IS THE WHOLE SEAM, REACHED LATER: a module written in
%%   Cicili against lib/sdk.cicili, compiled to a shared object, found on
%%   $COCOLOG_LIBRARY, dlopen'd, and both its halves answer -- the C
%%   predicate and the Coco clause on top of it. Skipped without sbcl and
%%   a Cicili checkout, because "no transpiler here" and "the loader is
%%   wrong" are different findings.
%%
%%   A LIBRARY IS PROCESS-LOCAL, exactly as in SWI: its clauses are muted
%%   and never written through, so a second process on the same knowledge
%%   base does not see them -- proven across processes, because that is
%%   the claim. Skipped without a server.
%%
%%   A MISSING LIBRARY THROWS A CATCHABLE ERROR as a goal, and as a
%%   directive warns and continues, so a borrowed file still reads.
%%
%%   THE VENDORED SWI LIBRARIES ARE ALWAYS PRESENT, and reachable from
%%   anywhere -- checked from a child with NO library path, run from
%%   /tmp, because from this checkout `./library' would find them by
%%   accident.
%%
%%     cocolog -s test/library.pl        from the checkout root
%%
%% ONE PROCESS FOR THE LOADER'S OWN CHECKS; the children that remain are
%% the ones whose claim is about another process -- a second process on
%% the wire, a process with no library path at all, a consult whose
%% directive warns on stderr.

:- use_module('test/prelude.pl').

main :-
    scratch(D),
    registered, from_the_path(D), held_store(D), keeps_builtins(D), joins_library(D), lends_ops(D), errors(D), includes(D),
    nested_loads(D), shared_object(D), across_processes(D),
    always_present, still_answers, expansions(D), module_names(D), first_calls(D), autoloads(D),
    shl(['rm -rf ', D]),
    checks_done.

%% AUTOLOAD/1,2 (5.4.0; lib/library.cicili, `lb_use_due'), what test/files/autoload_directive.pl has
%% no swipl answer for: a goal of one with no file being read, a call that failed before the
%% file was named, a script loaded as a module by -s and a thread of it, a green world, which
%% loads nothing, and a file that is not there. The script begins by `:- initialization(main).' and
%% then by -s, two mains and a thread of each: through 5.3.1 each thread ran main again, to the last slot.
autoloads(D) :-
    section('autoload/1,2 name a file for the first call that nothing defines'),
    atom_concat(D, '/al_mod.pl', M),
    fixture(M, [':- module(al_mod, [al/1]).', ':- write(reading), nl.', 'al(1).']),
    atom_concat(D, '/al.pl', F),
    fixture(F, [ 'q(G) :- catch(( G -> R = yes ; R = no ), error(R, _), true), print(R), nl.',
                 't_late :- q(al(_)), autoload(al_mod), write(named), nl, q(al(1)), q(al(2)).',
                 't_none :- autoload(no_file_of_the_name), autoload(library(no_library_of_the_name)), q(al(_)).',
                 't_green :- autoload(al_mod), async_run(( go(q(al(1)), T), await(T, _) )), q(al(1)).' ]),
    atom_concat(D, '/al_s.pl', S),
    fixture(S, [ ':- autoload(al_mod, [al/1]).', ':- initialization(main).',
                 'main :- write(main), nl, al(X), print(X), nl, thread_create(( al(Y), print(thread(Y)), nl ), Id), thread_join(Id, _).' ]),
    sh_join(['cd ', D, ' && '], Cd), cocolog(C),
    al_run([Cd, C, ' --local run ', F, ' t_late 2>&1'], 'existence_error(procedure,al/1)\nnamed\nreading\nyes\nno', 'a goal of one, and a call that failed before it'),
    al_run([Cd, C, ' --local run ', F, ' t_none 2>&1'], 'existence_error(procedure,al/1)', 'a file that is not there'),
    al_run([Cd, C, ' --local run ', F, ' t_green 2>&1'], 'existence_error(procedure,al/1)\nreading\nyes', 'a green world loads nothing'),
    al_run([Cd, C, ' --local -s ', S, ' 2>&1 | sort | uniq -c | tr -s \' \''], ' 2 1\n 2 main\n 3 reading\n 2 thread(1)',
           'a script loaded by -s, and its threads, which run no initialization(main)').

al_run(Parts, Want, Label) :- sh_join(Parts, Cmd), shell(Cmd, Got, _), check(Label, Got, Want).

%% A CALL OF A NAME ONE OF COCOLOG'S MODULES HOLDS LOADS THAT MODULE
%% (3.66.0, swipl's autoloader; lib/library.cicili, `lb_autoload'). What
%% swipl shows too -- a plain call, a qualified one, a guarded clause's last
%% call, current_predicate/1 before any load, library(readutil) -- is
%% test/files/autoload.pl's. Here what swipl has no way to show: an atom
%% goal's call; one Call port for it under trace, though the step takes it
%% twice; the inferences a first call counts, which are what they are with
%% the module loaded before; a program's own definition of a module's name,
%% which loads nothing; no load while another thread runs an engine -- a
%% library(thread) thread, a green task -- and the load once none does; a
%% module another thread loaded, which is still to load into this thread's
%% store; a binary whose library path holds no module, whose call raises as
%% through 3.65.0; a library in the module's place whose load a ball ends;
%% and the table the loader reads, which its generator writes.
first_calls(D) :-
    section('a first call loads the module that holds its name'),
    atom_concat(D, '/fc.pl', F),
    fixture(F, ['t_atom :- ( at_end_of_stream -> writeln(eof) ; writeln(more) ).',
                't_tr :- open(\'/dev/null\', read, S), close(S).',
                't_inf(D) :- statistics(inferences, I0), t_tr, statistics(inferences, I1), D is I1 - I0.',
                't_pre(D) :- use_module(library(stream)), t_inf(D).',
                't_thr :- thread_create(( catch(( open(\'/dev/null\', read, _), E = opened ), error(E, _), true), print(thread(E)), nl ), Id), thread_join(Id, _), t_tr, writeln(main_loaded).',
                't_green :- async_run(( go(catch(t_tr, error(E, _), (print(task(E)), nl)), T), await(T, _) )), t_tr, writeln(main_loaded).',
                't_thr2 :- thread_create(use_module(library(stream)), Id), thread_join(Id, _), t_tr, writeln(main_loaded).']),
    atom_concat(D, '/fc_own.pl', Own),
    fixture(Own, ['read_line_to_codes(_, own).',
                  't_own :- findall(X, read_line_to_codes(a, X), L), print(L), nl.']),
    sh_join(['--local run ', F, ' t_atom < /dev/null 2>&1'], A1), cocolog_run(A1, T1, _),
    check('an atom goal''s first call loads its module', T1, eof),
    sh_join(['--trace --local run ', F, ' t_tr < /dev/null 2>&1 | grep -c "Call: ([0-9]*) open("'], A2),
    cocolog_run(A2, T2, _),
    check('a first call has one Call port under trace', T2, '1'),
    sh_join(['--local run ', F, ' "t_inf(N), print(N), nl" < /dev/null 2>&1'], A3a), cocolog_run(A3a, T3a, _),
    sh_join(['--local run ', F, ' "t_pre(N), print(N), nl" < /dev/null 2>&1'], A3b), cocolog_run(A3b, T3b, _),
    check('a first call counts the inferences it counts with its module loaded before', T3a, T3b),
    sh_join(['--local run ', Own, ' t_own < /dev/null 2>&1'], A4), cocolog_run(A4, T4, _),
    check('a program''s own definition of a module''s name loads nothing', T4, '[own]'),
    sh_join(['--local run ', F, ' t_thr < /dev/null 2>&1'], A5), cocolog_run(A5, T5, _),
    check('a load in a thread, whose store is its own, and the main thread\'s after it',
          T5, 'thread(opened)\nmain_loaded'),
    sh_join(['--local run ', F, ' t_green < /dev/null 2>&1'], A6), cocolog_run(A6, T6, _),
    check('no load inside a green world, and the load once it ends',
          T6, 'task(existence_error(procedure,open/3))\nmain_loaded'),
    sh_join(['--local run ', F, ' t_thr2 < /dev/null 2>&1'], A7), cocolog_run(A7, T7, _),
    check('a module another thread loaded is loaded for this thread''s first call', T7, main_loaded),
    first_calls_nolib(D),
    first_calls_ball(D),
    sh_join(['-q --local run tools/cocolint/clauses.pl tools/cocolint/build.pl tools/autoload/tables.pl ',
             'at_main 2>&1 | cmp -s - lib/autoload.cicili && echo same'], A8),
    cocolog_run(A8, T8, _),
    check('lib/autoload.cicili is what tools/autoload/tables.pl writes', T8, same).

%% the binary alone in a directory with the preloaded libraries and no module,
%% no COCOLOG_LIBRARY, run from another: nothing to load, as through 3.65.0
first_calls_nolib(D) :-
    cocolog(C),
    working_directory(W, W),
    sh_join(['rm -rf ', D, '/nl && mkdir -p ', D, '/nl/bin/lib ', D, '/nl/bin/library ', D, '/nl/run',
             ' && cp ', C, ' ', D, '/nl/bin/ && ln -s ', W, 'lib/swipl ', D, '/nl/bin/lib/swipl',
             ' && cp ', W, 'library/async.pl ', W, 'library/print_message.pl ', D, '/nl/bin/library/'], Mk),
    shl([Mk]),
    atom_concat(D, '/nl/run/n.pl', N),
    fixture(N, ['t :- ( current_predicate(open/3) -> writeln(cp_yes) ; writeln(cp_no) ),',
                '     catch(open(\'/dev/null\', read, _), error(E, _), (print(E), nl)).']),
    sh_join(['cd ', D, '/nl/run && env -u COCOLOG_LIBRARY ', D, '/nl/bin/cocolog --local run n.pl t < /dev/null 2>&1'],
            Run),
    shell(Run, T, _),
    check('with no module on the path a first call raises as before, and current_predicate/1 says no',
          T, 'cp_no\nexistence_error(procedure,open/3)').

%% a library on the path in the module's place whose load a ball ends: the
%% call raises as before, and the ball is dropped -- kept on the machine
%% (`lball'), no consult after it compacted the store (the first cut's arm
%% L2: 0 compactions in twelve reads of 20 000 facts)
first_calls_ball(D) :-
    cocolog(C),
    working_directory(W, W),
    atom_concat(D, '/fcb_lib', FL),
    make_directory(FL),
    atom_concat(FL, '/stream.pl', FS),
    fixture(FS, [':- module(stream, [open/3]).', ':- throw(oops).']),
    atom_concat(D, '/fcb_big.pl', Big),
    with_output_to(codes(Cs),
                   forall(between(1, 20000, I), format("bf(~d, [a,b,c,d,e,f,g,h], x~d).~n", [I, I]))),
    write_file_from_codes(Big, Cs),
    atom_concat(D, '/fcb.pl', FB),
    format(atom(Body), 't_ball :- catch(open(\'/dev/null\', read, _), error(E, _), (print(E), nl)), forall(between(1, 12, _), consult(\'~w\')), statistics(compactions, N), ( N > 0 -> writeln(compacted) ; writeln(none) ).', [Big]),
    fixture(FB, [Body]),
    sh_join(['cd ', D, ' && COCOLOG_LIBRARY=', FL, ':', W, 'library ', C, ' --local run ', FB,
             ' t_ball < /dev/null 2>&1'], Run),
    shell(Run, T, _),
    check('a load a ball ended raises the call''s own error, and the ball is dropped',
          T, 'existence_error(procedure,open/3)\ncompacted').

%% A PREDICATE A module/2 READ GIVES ITS FIRST CLAUSE IS NAMED WITH THAT
%% MODULE (3.26.0, `pmod'): a determinism error and its context say
%% mn_mod:mn_q/1, and an unknown procedure's context mn_mod:mn_u/0, as
%% swipl's. One namespace, so a program's predicate the module's read then
%% joins keeps the program's name -- the first read that gave it a clause
%% names it -- which swipl's says too, of the program's own (its two
%% predicates are one here). swipl 9.0.4 gives these five lines
module_names(D) :-
    section('a module''s predicates named with the module'),
    atom_concat(D, '/mn_mod.pl', M),
    fixture(M, [':- module(mn_mod, [mn_q/1, mn_u/0]).', 'mn_q(1).', 'mn_q(2).',
                'mn_j(3).', 'mn_u :- mn_nosuch, true.']),
    atom_concat(D, '/mn_prog.pl', P),
    fixture(P, ['mn_j(1).', 'mn_j(2).', ':- use_module(mn_mod).',
                'a1 :- $, mn_q(_).', 'a2 :- $, mn_j(_).',
                't(G) :- catch(G, error(E, context(W, _)), (print(E), nl, print(W), nl)).',
                'u(G) :- catch(G, error(_, context(W, _)), (print(W), nl)).',
                'main :- t(a1), t(a2), u(mn_u).']),
    sh_join(['-s ', P, ' 2>&1'], A), cocolog_run(A, T, _),
    check('a determinism error and a context name the module; the program''s predicate keeps its own',
          T, 'determinism_error(mn_mod:mn_q/1,det,nondet,guard_in_caller)\nmn_mod:mn_q/1\ndeterminism_error(mn_j/1,det,nondet,guard_in_caller)\nmn_j/1\nmn_mod:mn_u/0').

%% THE PROGRAM'S EXPANSION HOOKS NEVER REACH COCOLOG'S OWN LIBRARIES
%% (3.14.0): a compiled-in module's Prolog text and the preloaded
%% libraries (the vendored swipl ones, async, print_message) are read with
%% no term_expansion/2 or goal_expansion/2 of the program's asked, though
%% under `run' they are read at the file's first directive, after the hooks
%% the file defined -- swipl's are read before any program is. A hook that
%% records every file it is asked from names the program's alone (a text
%% with no file, a compiled-in module's, as `nofile'), and one that breaks
%% copy_term_nat/2 leaves library(yall)'s lambdas working.
expansions(D) :-
    section('expansion hooks and the libraries'),
    expansions_libraries(D), expansions_place(D), expansions_heap(D).

expansions_libraries(D) :-
    atom_concat(D, '/xh.pl', Xh),
    fixture(Xh, [':- dynamic sf/1.',
                 'term_expansion(_, _) :- source_location(F, _), file_base_name(F, B), assertz(sf(B)), fail.',
                 'term_expansion(_, _) :- \\+ source_location(_, _), assertz(sf(nofile)), fail.',
                 'goal_expansion(copy_term_nat(_, _), fail).',
                 'a.',
                 ':- true.',
                 'main :- findall(B, sf(B), L), sort(L, S), ( call([X]>>(X == 1), 1) -> R = lambda_ok ; R = lambda_broken ), writeq(answer(S, R)), nl.']),
    sh_join(['run ', Xh, ' main'], A1),
    cocolog_answer(A1, G1),
    check('run: no library reaches the hooks', G1, answer(['xh.pl'], lambda_ok)),
    sh_join(['-s ', Xh], A2),
    cocolog_answer(A2, G2),
    check('-s: no library reaches the hooks', G2, answer(['xh.pl'], lambda_ok)).

expansions_place(D) :-
    %% a term's place counts characters, as swipl's does reading UTF-8
    %% (LANG=C.UTF-8 swipl answers the same; in the C locale it reads the
    %% file as Latin-1 and counts bytes)
    atom_concat(D, '/xp.pl', Xp),
    %% x, a bracket, a quote, e-acute, a tab, e-acute, a quote, a bracket, a stop
    atom_codes(X3, [120, 40, 39, 233, 9, 233, 39, 41, 46]),
    fixture(Xp, ['term_expansion(where, here(P)) :- prolog_load_context(term_position, P).',
                 X3,
                 'where.',
                 'main :- here(P), writeq(answer(P)), nl.']),
    sh_join(['-s ', Xp], A3),
    cocolog_answer(A3, G3),
    check('a term''s place counts characters', G3, answer('$stream_position'(83, 3, 0, 85))).

expansions_heap(D) :-
    %% the terms an expansion gives are read after its directive ran, and
    %% that directive collects nothing: its heap holds them, unregistered
    %% (COCOLOG_GC_CELLS=2000 collects every 2000 cells where it may)
    atom_concat(D, '/xg.pl', Xg),
    %% -- and a global's copy one of them reads is kept while the next
    %% reads it, as a plain directive's is
    fixture(Xg, [':- nb_setval(dk, f([1, 2, 3, 4, 5])).',
                 'term_expansion(dl, [(:- big), dl2(1), dl2(2), dl2(3), dl2(4)]).',
                 'term_expansion(dr, [(:- nb_getval(dk, _)), dr2]).',
                 'big :- numlist(1, 20000, L), msort(L, _), length(L, _).',
                 'dl.',
                 'dr.',
                 'main :- findall(X, dl2(X), L), nb_getval(dk, K), writeq(answer(L, K)), nl.']),
    setenv('COCOLOG_GC_CELLS', '2000'),
    sh_join(['run ', Xg, ' main'], A4),
    cocolog_answer(A4, G4),
    unsetenv('COCOLOG_GC_CELLS'),
    check('an expansion''s terms outlive its directive''s work', G4,
          answer([1, 2, 3, 4], f([1, 2, 3, 4, 5]))),
    %% and what the hook bound leaves no trail behind -- a load of 3000
    %% expanded terms left 24000 cells of it through the first cut, and the
    %% sentinel of a global the hook read would name cells the term's end
    %% winds back -- nor the terms it gave on the heap: 400 cells at the
    %% end, against 328 for a file of no expansion
    atom_concat(D, '/xt.pl', Xt),
    findall(L5, ( between(1, 3000, I5), format(atom(L5), 't(~d).', [I5]) ), Ts5),
    append([':- nb_setval(k, f([1, 2, 3])).',
            'term_expansion(t(N), [u(N, V)]) :- nb_getval(k, V).'|Ts5],
           [':- statistics(trailused, T), statistics(globalused, G), assertz(tr(T, G)).',
            'main :- tr(T, G), ( G < 2000 -> S = small ; S = G ), nb_getval(k, K), u(3000, U),',
            '        writeq(answer(T, S, K, U)), nl.'], Xt5),
    fixture(Xt, Xt5),
    sh_join(['run ', Xt, ' main'], A5),
    cocolog_answer(A5, G5),
    check('an expansion leaves no trail and no terms behind', G5,
          answer(0, small, f([1, 2, 3]), f([1, 2, 3]))).

registered :-
    section('a registered module'),
    written(( use_module(library(lists)), msort([b,a], [a,b]) ), ok, G1),
    check('a linked-in library answers at once', G1, ok).

%% the scratch directory goes on the library path -- read at every lookup,
%% so a setenv in this process is enough
from_the_path(D) :-
    section('a .pl library on the path'),
    atom_concat(D, '/plib', PLib), make_directory(PLib),
    atom_concat(PLib, '/greet.pl', Greet),
    fixture(Greet, ['greeting(hello_from_pl).']),
    ( getenv('COCOLOG_LIBRARY', Old) -> sh_join([PLib, ':', Old], New) ; New = PLib ),
    setenv('COCOLOG_LIBRARY', New),
    written(( use_module(library(greet)), greeting(G1v) ), G1v, G1),
    check('a .pl library loads as a goal', G1, hello_from_pl),
    written(( use_module(library(greet)), use_module(library(greet)),
              findall(G2v, greeting(G2v), L2), length(L2, N2) ), N2, G2),
    check('and loading twice answers once', G2, '1'),
    atom_concat(D, '/uses.pl', Uses),
    fixture(Uses, [':- use_module(library(greet)).', 'both(G) :- greeting(G).']),
    sh_join(['run ', Uses, ' "both(G), write(answer(G)), nl"'], Args3),
    cocolog_answer(Args3, G3),
    check('the :- use_module directive loads it too', G3, answer(hello_from_pl)).

%% A LIBRARY ANOTHER STORE READ (3.73.2): consult(library(Name)) reads a
%% file of the library path again in a store that read it
%% (test/files/library_reload.pl), and loads it once into a store that did
%% not -- here the outer one, after the store run_isolated/2 made read it
%% first -- so that the store's next load, which loads what the registry
%% holds and the store does not, reads it no more: read again there too,
%% the file's directives ran twice (its clauses, which the second read
%% replaces, once). The count is a global, which a store keeps its own of.
held_store(D) :-
    section('consult(library(Name)) of a file another store read'),
    (   catch(use_module(library(thread)), _, fail)
    ->  atom_concat(D, '/plib/held.pl', Held),
        fixture(Held, [':- dynamic hs/1.', 'hs(1).', 'hs(2).',
                       ':- ( nb_current(held_reads, K) -> K1 is K + 1 ; K1 = 1 ), nb_setval(held_reads, K1).']),
        written(( run_isolated(consult(library(held)), _), consult(library(held)),
                  consult(library(lists)), findall(X1, hs(X1), L1), nb_getval(held_reads, R1) ),
                L1-R1, G1),
        check('a module another store read loads once into this one, its directives once', G1, '[1,2]-1')
    ;   format("     (skipped: no library/thread.so -- sh modules/thread/build.sh)~n", [])
    ).

%% A LIBRARY KEEPS THE BUILTIN A PROGRAM FILE TAKES OVER (3.1.0): the
%% program's garbage_collect/0, msort/2 and not/1 answer the program's own
%% goals, and a library's clause calling the name still has the engine's --
%% as a swipl library module calls system's -- whether the library was
%% loaded before the program's clauses (its bodies are rewritten then) or
%% after them (as it loads). A library on the path is a library here; swipl
%% takes a directory a user added as the user's (COMPAT.md).
keeps_builtins(D) :-
    section('a library keeps the builtin a program file takes over'),
    atom_concat(D, '/plib/keep.pl', Keep),
    fixture(Keep, [ 'keep_gc(done) :- garbage_collect.',
                    'keep_sort(S) :- msort([b, a], S).',
                    'keep_not(yes) :- not(fail).' ]),
    Own = [ 'garbage_collect :- fail.', 'msort(_, mine).', 'not(_) :- fail.',
            'go :- keep_gc(A), keep_sort(B), keep_not(C),',
            '      ( garbage_collect -> E = gc_yes ; E = gc_no ), msort([b, a], F),',
            '      write(answer(A, B, C, E, F)), nl.' ],
    atom_concat(D, '/takes1.pl', T1), fixture(T1, [':- use_module(library(keep)).'|Own]),
    sh_join(['run ', T1, ' go'], Args1), cocolog_answer(Args1, G1),
    check('loaded first, its calls keep the builtins; the program''s are the program''s',
          G1, answer(done, [a, b], yes, gc_no, mine)),
    append(Own, [':- use_module(library(keep)).'], Own2),
    atom_concat(D, '/takes2.pl', T2), fixture(T2, Own2),
    sh_join(['run ', T2, ' go'], Args2), cocolog_answer(Args2, G2),
    check('loaded after the program''s clauses, the same',
          G2, answer(done, [a, b], yes, gc_no, mine)),
    %% A DIRECTIVE use_module/1 LOADS AT THE DIRECTIVE (3.6.0; through 3.5.0
    %% at the first goal, so both above loaded the library after the file
    %% was read), and a goal directive after it runs one of its clauses
    %% before the program's are read -- each call of a taken name made the
    %% system's then (`coco_sys_library'), not as the library is read
    atom_concat(D, '/takes3.pl', T3),
    fixture(T3, [':- use_module(library(keep)).', ':- keep_sort(_).'|Own]),
    sh_join(['run ', T3, ' go'], Args3), cocolog_answer(Args3, G3),
    check('loaded and run before the program''s clauses are read, the same',
          G3, answer(done, [a, b], yes, gc_no, mine)),
    %% AND BY A GOAL OF THE RUN THAT GOES ON INTO IT (4.0.0), or by a first
    %% call that loads a module of cocolog's, whose Prolog half calls
    %% member/2: the first cut of 4.0.0 named a library's calls as the next
    %% search started, and keep_gc/1 here ran the program's
    %% garbage_collect/0, stream_property/2 the program's member/2
    atom_concat(D, '/takes4.pl', T4),
    fixture(T4, [ 'member(mine, _).', 'go4 :- use_module(library(keep)), go.',
                  'go5 :- ( stream_property(_, alias(user_input)) -> F = found ; F = none ),',
                  '       findall(X, member(X, [1]), L), write(answer(F, L)), nl.'|Own]),
    sh_join(['run ', T4, ' go4'], Args4), cocolog_answer(Args4, G4),
    check('loaded by a goal, the goal after it runs the library''s clauses the same',
          G4, answer(done, [a, b], yes, gc_no, mine)),
    sh_join(['run ', T4, ' go5'], Args5), cocolog_answer(Args5, G5),
    check('and loaded by a first call', G5, answer(found, [mine])).

%% A PROGRAM'S CLAUSE IN A LIBRARY'S PREDICATE IS THE PROGRAM'S (4.0.5). A
%% library with no module/2 shares its predicates with the program -- a page is
%% a clause of library(httpd)'s httpd_page/3 -- and an `-s' file's clauses are
%% muted as a library's are. Through 4.0.4 such a clause's call of a name the
%% program defines and a library does too was made the library's, and the
%% page said `Unknown procedure: '$system:append'/1'.
joins_library(D) :-
    section('a program''s clause in a library''s predicate calls the program''s names'),
    atom_concat(D, '/plib/pages.pl', Lib),
    fixture(Lib, ['page_(none, _) :- fail.', 'page_(lib, L) :- append([1], [2], L).']),
    atom_concat(D, '/joins.pl', J),
    fixture(J, [ ':- use_module(library(pages)).',
                 'page_(a, L) :- append(L).', 'page_(b, L) :- findall(X, append(X), L).',
                 'page_(c, L) :- call(append, L).', 'page_(d, L) :- catch(append(L), _, true).',
                 'append(mine).', 'append(_, _, ours).',
                 'main :- findall(L, ( member(P, [a, b, c, d, lib]), page_(P, L) ), Ls), write(answer(Ls)), nl.' ]),
    sh_join(['-s ', J], Args1), cocolog_answer(Args1, G1),
    check('an -s file''s', G1, answer([mine, [mine], mine, mine, [1, 2]])),
    sh_join(['run ', J, ' main'], Args2), cocolog_answer(Args2, G2),
    check('and a consulted file''s, the library''s own clause keeping the library''s', G2,
          answer([mine, [mine], mine, mine, [1, 2]])).

%% A LIBRARY LENDS ITS OPERATORS to the file that names it (`lb_lend_ops'):
%% its text is walked for `:- op' before the file reads on, so the file's
%% own clauses parse with them. A clause of the library that will not read
%% is passed over there as its consult passes it over (3.1.0); through
%% 3.0.4 the walk ended at it, and an op declared after it was not lent.
lends_ops(D) :-
    section('a library lends its operators, past a clause that will not read'),
    atom_concat(D, '/plib/opsyn.pl', Lib),
    fixture(Lib, ['bad(x y).', ':- op(700, xfx, ===>).', 'rule(a ===> b).']),
    atom_concat(D, '/lends.pl', F),
    fixture(F, [':- use_module(library(opsyn)).', 'mine(c ===> d).']),
    sh_join(['run ', F, ' "(mine(X), rule(Y), write_canonical(answer(X, Y)), nl)"'], Args), cocolog_answer(Args, G),
    check('the file reads with the operator declared after the bad clause', G,
          answer('===>'(c, d), '===>'(a, b))).

errors(D) :-
    section('the errors'),
    %% swipl's term since 3.4.0, where it was cocolog_error('use_module: ...')
    written(catch(use_module(library(nosuch)),
                  error(existence_error(source_sink, library(nosuch)), _), C1 = caught), C1, G1),
    check('a missing library throws, catchably', G1, caught),
    atom_concat(D, '/warns.pl', Warns),
    fixture(Warns, [':- use_module(library(nosuch)).', 'still(here).']),
    sh_join(['run ', Warns, ' "still(X), write(answer(X)), nl"'], Args2),
    cocolog_answer(Args2, G2),
    check('as a directive it warns and the file still reads', G2, answer(here)),
    %% A DIRECTIVE'S UNBOUND SPEC, AND A LIST WHOSE TAIL IS UNBOUND (3.4.0),
    %% are swipl's instantiation_error said at the directive's place, the
    %% file named by its absolute path though `run' and `consult' were given
    %% it from its own directory, as swipl names it. swipl's lines to the
    %% letter but for the variables' names, which no two systems share, so
    %% the ERROR lines are what is held; the directory as getcwd sees it
    %% (`pwd -P': on a Mac /tmp is a link to /private/tmp)
    atom_concat(D, '/vars.pl', Vars),
    fixture(Vars, [':- use_module(_).', ':- ensure_loaded([library(lists)|_]).', 'still(vars).']),
    sh_join(['cd ', D, ' && pwd -P'], Pwd3), shell(Pwd3, Real3, _),
    cocolog(C3),
    sh_join(['cd ', D, ' && ', C3, ' --local run vars.pl "still(X), write(answer(X)), nl" 2>&1'], Run3),
    shell(Run3, Out3, _),
    vars_said(Real3, Out3, R3),
    check('run: a directive''s unbound spec and tail, swipl''s errors at the file''s absolute path',
          R3, said),
    sh_join(['cd ', D, ' && ', C3, ' --local consult vars.pl 2>&1'], Run4),
    shell(Run4, Out4, _),
    vars_said(Real3, Out4, R4),
    check('consult: the same', R4, said).

%% WHAT include/1 DOES THAT NO swipl CAN BE ASKED (3.5.0): an include of a
%% file already open on the way down to it, or one sixty-four files deep,
%% is refused -- swipl reads it again for ever -- with
%% error(permission_error(include, source_sink, Spec), _), and the load
%% ends there, what it read before standing; and a script whose include
%% names nothing ends its load as swipl's script does, `Prolog
%% initialisation failed' and exit 1 (test/files/include.pl holds the rest
%% to swipl's text)
includes(D) :-
    section('include/1: the refusals, and a script it ends'),
    atom_concat(D, '/self.pl', Self),
    fixture(Self, ['s(1).', ':- include(self).', 's(2).']),
    written(catch(consult(Self), error(E1v, _), true), E1v, G1),
    check('an include of the file it stands in is refused', G1,
          'permission_error(include,source_sink,self)'),
    written(findall(X2, s(X2), L2), L2, G2),
    check('...and what the file read before it stands', G2, '[1]'),
    forall(between(0, 70, I3),
           ( atom_concat(D, '/c', P3), atom_concat(P3, I3, B3), atom_concat(B3, '.pl', F3),
             format(atom(C3), "d(~d).", [I3]), J3 is I3 + 1,
             format(atom(N3), ":- include(c~d).", [J3]),
             ( I3 < 70 -> fixture(F3, [C3, N3]) ; fixture(F3, [C3]) ) )),
    atom_concat(D, '/c0.pl', C0),
    written(catch(consult(C0), error(E3v, _), true), E3v, G3),
    check('a sixty-fifth file deep is refused', G3, 'permission_error(include,source_sink,c64)'),
    written(aggregate_all(count, d(_), N4), N4, G4),
    check('...the sixty-four above it read', G4, '64'),
    atom_concat(D, '/script.pl', Script),
    fixture(Script, ['s5(0).', ':- include(nope).', 'main :- writeln(main_ran).']),
    sh_join(['-s ', Script, ' 2>&1'], A5), cocolog_run(A5, T5, X5),
    check('-s: a script its include ends says swipl''s two lines', T5,
          'ERROR: Prolog initialisation failed:\nERROR: source_sink `nope\' does not exist'),
    check('...and exits 1, as swipl''s', X5, 1),
    %% the report's whole text, a name of six hundred characters in it
    %% (through 3.4.0 the message was cut at 512 bytes)
    length(Cs6, 600), maplist(=(0'n), Cs6), atom_codes(Long6, Cs6),
    atom_concat(D, '/script6.pl', Script6),
    format(atom(Inc6), ":- include(~w).", [Long6]),
    fixture(Script6, [Inc6, 'main :- true.']),
    sh_join(['-s ', Script6, ' 2>&1'], A6), cocolog_run(A6, T6, _),
    ( sub_atom(T6, _, _, _, Long6), sub_atom(T6, _, _, _, 'does not exist') -> R6 = whole ; R6 = T6 ),
    check('...and says it whole', R6, whole),
    %% a script that is a directory is no script_file, as swipl's script
    %% load says, where an include of it keeps `(is a directory)' (3.88.1)
    atom_concat(D, '/sdir', SDir8), make_directory(SDir8),
    sh_join(['-s ', SDir8, ' 2>&1'], A8), cocolog_run(A8, T8, X8),
    format(atom(W8), "ERROR: Prolog initialisation failed:\nERROR: script_file `'~w'' does not exist", [SDir8]),
    check('-s: a script that is a directory says swipl''s script_file line', T8, W8),
    check('...and exits 1, as swipl''s', X8, 1),
    atom_concat(D, '/incdir.pl', IncDir9), format(atom(I9), ":- include('~w').", [SDir8]),
    fixture(IncDir9, [I9, 'main :- true.']),
    sh_join(['-s ', IncDir9, ' 2>&1'], A9), cocolog_run(A9, T9, _),
    ( sub_atom(T9, _, _, _, '(is a directory)') -> R9 = said ; R9 = T9 ),
    check('...where an include of the directory says it is one', R9, said),
    %% a library cocolog has no text of -- compiled in, an object -- is
    %% loaded where it is included, and the file goes on (4.5.0; through
    %% 4.4.0 existence_error ended its load)
    forall(member(Name10-V10, [lists-lists, 'dcg/basics'-dcg, error-error, process-process]),
           ( atomic_list_concat([D, '/inclib_', V10, '.pl'], IncLib10),
             format(atom(I10), ":- include(library(~w)).", [Name10]),
             format(atom(C10), "after(~q).", [V10]), fixture(IncLib10, [I10, C10]),
             written(( consult(IncLib10), after(V10) ), V10, G10),
             format(atom(L10), "include(library(~w)) loads it, and the file goes on", [Name10]),
             format(atom(W10), "~w", [V10]), check(L10, G10, W10) )),
    atom_concat(D, '/inclib_no.pl', IncNo10), fixture(IncNo10, [':- include(library(nope_at_all)).', 'after(no).']),
    written(catch(consult(IncNo10), error(E10, _), true), E10, GN10),
    check('...and of one that is nowhere, the error', GN10, 'existence_error(source_sink,library(nope_at_all))'),
    %% library(Name) names a file on the library path, read where the
    %% directive stands as any other
    atom_concat(D, '/plib/incl_lib.pl', Lib7), fixture(Lib7, ['from_lib(yes).']),
    atom_concat(D, '/incl.pl', Incl7), fixture(Incl7, [':- include(library(incl_lib)).', 'mine7(1).']),
    written(( consult(Incl7), from_lib(V7) ), V7, G7),
    check('an include of library(Name) reads the library''s file', G7, yes),
    %% a predicate of swipl's that cocolog has not, given by the program, is
    %% the one a library that calls it finds (4.5.0; through 4.4.0
    %% `Unknown procedure: '$system:is_dict'/1')
    atom_concat(D, '/plib/shim_lib.pl', Lib11), atom_concat(D, '/shim.pl', P11),
    fixture(Lib11, [':- module(shim_lib, [shim_ask/2]).', 'shim_ask(X, R) :- ( is_engine(X) -> R = yes ; R = no ).']),
    fixture(P11, [':- use_module(library(shim_lib)).', 'is_engine(d(_)).', 'main :- shim_ask(d(1), A), shim_ask(e, B), print(A-B), nl.']),
    cocolog(C11), getenv('COCOLOG_LIBRARY', L11),
    sh_join(['COCOLOG_LIBRARY=', D, '/plib:', L11, ' ', C11, ' -s ', P11, ' 2>&1'], Run11), shell(Run11, T11, _),
    check('a library calls the program''s own is_engine/1, which cocolog has not', T11, 'yes-no').

%% A LOAD DIRECTIVE'S LOAD RUNS AT THE DIRECTIVE (3.6.0), and what of it no
%% swipl can be asked (test/files/nested_load.pl holds the rest to swipl's
%% text): a script whose nested load a ball that is no error(_, _) ends says
%% swipl's two lines and exits 1; a store made after passes a module whose
%% read failed by and says nothing of it, where through 3.5.0 every next ask
%% read it again and threw its ball at whatever goal came next; a module that
%% had defined a clause before the ball is loaded, as swipl's, and named
%% again by another name for its file is not read again; one whose read
%% defined nothing before the ball is read again, whole, and a store made
%% after loads it; a file `run' consulted that defined nothing is read again
%% by the goal's load; and the collector runs inside the nested load, a
%% directive's list of files held over it while the heap below slides away
nested_loads(D) :-
    section('a load directive''s load runs at the directive'),
    atom_concat(D, '/nest', N), make_directory(N),
    atom_concat(N, '/ball.pl', Ball), fixture(Ball, [':- throw(my_ball).']),
    atom_concat(N, '/script1.pl', S1),
    fixture(S1, ['s1(0).', ':- ensure_loaded(ball).', 'main :- writeln(main_ran).']),
    sh_join(['-s ', S1, ' 2>&1'], A1), cocolog_run(A1, T1, X1),
    check('-s: a script whose nested load a ball ends says swipl''s two lines', T1,
          'ERROR: Prolog initialisation failed:\nERROR: Unknown message: my_ball'),
    check('...and exits 1, as swipl''s', X1, 1),
    atom_concat(N, '/fm.pl', FM),
    fixture(FM, [':- module(fm, [fm/1]).', 'fm(1).', ':- include(fm_part).', 'fm(2).']),
    (   catch(use_module(library(thread)), _, fail)
    ->  atom_concat(N, '/iso.pl', Iso),
        format(atom(I2), "main :- catch(use_module('~w'), error(E, _), true), findall(X, fm(X), L), writeln(E-L),", [FM]),
        fixture(Iso, [ ':- use_module(library(thread)).', I2,
                       '    run_isolated(( catch(fm(_), error(E2, _), true),',
                       '                   ( nonvar(E2), E2 = existence_error(procedure, fm/1) -> true',
                       '                   ; throw(seen(E2)) ) ), S),',
                       '    writeln(S).' ]),
        sh_join(['-s ', Iso, ' 2>&1'], A2), cocolog_run(A2, T2, _),
        check('a store made after passes a module whose read failed by, and says nothing of it',
              T2, 'existence_error(source_sink,fm_part)-[1]\ntrue'),
        Thread = yes
    ;   format("     (skipped: no library/thread.so -- sh modules/thread/build.sh)~n", []),
        Thread = no
    ),
    written(catch(use_module(FM), error(E3v, _), true), E3v, G3),
    check('...in this process too', G3, 'existence_error(source_sink,fm_part)'),
    atom_concat(N, '/fm_part.pl', Part), fixture(Part, ['fm(15).']),
    atom_concat(N, '/fm_link.pl', Link), shl(['ln -s ', FM, ' ', Link]),
    written(( use_module(Link), findall(X4, fm(X4), L4) ), L4, G4),
    check('one that defined a clause before the ball is loaded: named again, not read', G4, '[1]'),
    atom_concat(N, '/nm.pl', NM),
    fixture(NM, [ ':- include(nm_part).', 'nm(2).',
                  ':- ( nb_current(nm_reads, K) -> K1 is K + 1 ; K1 = 1 ), nb_setval(nm_reads, K1).' ]),
    written(catch(ensure_loaded(NM), error(E8v, _), true), E8v, G8),
    check('one that defined nothing before the ball...', G8, 'existence_error(source_sink,nm_part)'),
    atom_concat(N, '/nm_part.pl', NPart), fixture(NPart, ['nm(15).']),
    atom_concat(N, '/nm_link.pl', NLink), shl(['ln -s ', NM, ' ', NLink]),
    written(( ensure_loaded(NLink), findall(X9, nm(X9), L9) ), L9, G9),
    check('...named again by another name for its file, is read again, whole', G9, '[15,2]'),
    % by the name it was read by: swipl's reads nm.pl itself again, another
    % file to it (COMPAT.md)
    written(( ensure_loaded(NLink), nb_getval(nm_reads, R10) ), R10, G10),
    check('...and that read, which defined something, leaves it loaded', G10, '1'),
    (   Thread == yes
    ->  written(run_isolated(( nm(15) -> true ; throw(not_loaded) ), S5), S5, G5),
        check('...and a store made after loads it', G5, true)
    ;   true
    ),
    atom_concat(N, '/rg.pl', RG), fixture(RG, [':- writeln(rg_read).']),
    format(atom(A10), 'run ~w "ensure_loaded(\'~w\')" 2>&1', [RG, RG]),
    cocolog_run(A10, T10, _),
    check('a file `run\' consulted that defined nothing: the goal\'s load reads it again',
          T10, 'rg_read\nrg_read'),
    % the files `run' reads in turn count apart: what the first defined is
    % none of the second's (swipl -g ... rd.pl rg.pl says the same)
    atom_concat(N, '/rd.pl', RD), fixture(RD, ['rd(1).']),
    format(atom(A11), 'run ~w ~w "ensure_loaded(\'~w\')" 2>&1', [RD, RG, RG]),
    cocolog_run(A11, T11, _),
    check('...after a file that defined something, too', T11, 'rg_read\nrg_read'),
    atom_concat(N, '/gc1.pl', GC1),
    fixture(GC1, [ 'gc1_churn(0) :- !.',
                   'gc1_churn(K) :- length(_, 50), K1 is K - 1, gc1_churn(K1).',
                   ':- statistics(heap_collections, A), gc1_churn(4000), statistics(heap_collections, B),',
                   '   ( B > A -> writeln(collected) ; writeln(not_collected) ).' ]),
    atom_concat(N, '/gc2.pl', GC2), fixture(GC2, ['gc2_read(yes).']),
    atom_concat(N, '/gcs.pl', GCS), fixture(GCS, [':- ensure_loaded(gc1).', 'gcs_read(yes).']),
    atom_concat(N, '/gcl.pl', GCL), fixture(GCL, [':- ensure_loaded([gc1, gc2]).']),
    atom_concat(N, '/gcm.pl', GCM),
    % nothing live made before the consult: the collection in gc1 then moves
    % the list's cells, which the walk must read again where they went (a
    % numlist/3 here hid it, its list kept below the directive)
    format(atom(M7), "main :- consult('~w'), gc2_read(X), writeln(answer(X)).", [GCL]),
    fixture(GCM, [M7]),
    ( getenv('COCOLOG_GC_CELLS', Floor) -> true ; Floor = none ),
    setenv('COCOLOG_GC_CELLS', 2000),
    sh_join(['run ', GCS, ' "gcs_read(X), write(answer(X)), nl" 2>&1'], A6), cocolog_run(A6, T6, _),
    sh_join(['-s ', GCM, ' 2>&1'], A7), cocolog_run(A7, T7, _),
    ( Floor == none -> unsetenv('COCOLOG_GC_CELLS') ; setenv('COCOLOG_GC_CELLS', Floor) ),
    check('a directive''s nested load collects, as a goal of its file does', T6, 'collected\nanswer(yes)'),
    check('...and a list''s next file is read after the first collected', T7, 'collected\nanswer(yes)').

vars_said(Dir, Out, R) :-
    atomic_list_concat(['ERROR: ', Dir, '/vars.pl:1:\nERROR:    Arguments are not sufficiently instantiated\n'], W1),
    atomic_list_concat(['ERROR: ', Dir, '/vars.pl:2:\nERROR:    Arguments are not sufficiently instantiated\n'], W2),
    ( sub_atom(Out, _, _, _, W1), sub_atom(Out, _, _, _, W2) -> R = said ; R = Out ).

shared_object(D) :-
    section('a .so library: the seam, reached later'),
    ( getenv('CICILI', Cicili) -> true ; getenv('HOME', Home), atom_concat(Home, '/cicili', Cicili) ),
    atom_concat(Cicili, '/cicili.lisp', Lisp),
    (   sh_exit('command -v sbcl >/dev/null 2>&1', 0), exists_file(Lisp)
    ->  atom_concat(D, '/plib', PLib),
        working_directory(Root, Root),
        %% Cicili takes the directory it starts in as where its own library
        %% lives, so it runs from its checkout with the target named
        %% absolutely; --release and -O3 below, as every module is built
        shl(['cd ', Cicili, ' && sbcl --script cicili.lisp --release ', Root, '/test/hoot.cicili > ', D, '/transpile.log 2>&1 || true']),
        %% THE ONE COMPILER: tools/cc/cc is the wrapper every link here goes
        %% through, and on a Mac the one that knows a module may leave the
        %% interpreter's symbols undefined (-Wl,-undefined,dynamic_lookup)
        ( exists_file('tools/cc/cc') -> Compiler = 'tools/cc/cc' ; Compiler = clang ),
        (   sh_join(['command -v ', Compiler, ' >/dev/null 2>&1 || test -x ', Compiler], HaveCc), sh_exit(HaveCc, 0)
        ->  sh_join([Compiler, ' -shared -fPIC -O3 -o ', PLib, '/hoot.so test/hoot.c > ', D, '/cc.log 2>&1'], Cc),
            (   sh_exit(Cc, 0)
            ->  written(( use_module(library(hoot)), hoot(X1), double_hoot(X1, X1) ), X1, G1),
                check('a compiled Cicili module loads, both halves', G1, hoot_from_c),
                module_context,
                module_write_text
            ;   atom_concat(D, '/cc.log', Log), read_file_to_codes(Log, Cs), atom_codes(Why, Cs),
                check('the hoot fixture compiles', Why, compiled)
            )
        ;   format("     (skipped: no C compiler for the hoot fixture)~n", [])
        )
    ;   format("     (skipped: .so -- no sbcl or no CICILI checkout)~n", [])
    ).

%% A LOADED MODULE'S ERRORS NAME IT (3.0.2), as swipl names a foreign
%% predicate's by the module that defines it: hoot_bad/1 raises through the
%% SDK, and its context is hoot:hoot_bad/1 -- caught, and as the message of
%% an error nothing caught, in a child (test/files/module_context.pl holds
%% the caught ones and print_message/2's text to swipl). A compiled-in
%% module's predicate that no row of *error-contexts* names keeps its
%% context unbound, as swipl's library predicates written over must_be/2
%% do (nth0/3).
module_context :-
    use_module(library(hoot)),
    % cocolint: C2 -- the check reads the context a loaded module's raise names
    answer(catch(hoot_bad(f(x)), error(F2, context(C2, _)), true), [F2, C2], A2),
    format(atom(G2), "~q", [A2]),
    check('a loaded module''s error names it', G2, '[type_error(hoot,f(x)),hoot:hoot_bad/1]'),
    % cocolint: C2 -- and an unbound culprit's
    answer(catch(hoot_bad(_), error(F3, context(C3, _)), true), [F3, C3], A3),
    format(atom(G3), "~q", [A3]),
    check('and an unbound culprit''s, an instantiation error', G3, '[instantiation_error,hoot:hoot_bad/1]'),
    % cocolint: C2 -- and an atom goal's
    answer(catch(hoot_none, error(F6, context(C6, _)), true), [F6, C6], A6),
    format(atom(G6), "~q", [A6]),
    check('an atom goal''s too, which the modules are asked in turn', G6,
          '[existence_error(hoot,none),hoot:hoot_none/0]'),
    cocolog_out('query "use_module(library(hoot)), hoot_bad(f(x))"', Out4),
    atom_codes(O4, Out4),
    (   sub_atom(O4, _, _, _, 'hoot:hoot_bad/1: Type error: `hoot'' expected, found `f(x)'' (a compound)')
    ->  G4 = prefixed
    ;   G4 = O4
    ),
    check('uncaught, its message begins Module:Name/Arity', G4, prefixed),
    answer(catch(nth0(a, [x], _), error(_, C5), true), C5, A5),
    ( var(A5) -> G5 = unbound ; format(atom(G5), "~q", [A5]) ),
    check('a compiled-in module''s predicate names nothing new', G5, unbound).

%% WRITE_TERM/2 FOR A MODULE (3.90.0): hoot_write/3 writes through the
%% SDK's coco_m_write_term_text, each text the one write_term/2 writes with
%% the same options -- swipl's PL_get_text() forms among them, CVT_WRITE,
%% CVT_WRITEQ and CVT_WRITE_CANONICAL -- and an option that is wrong, or a
%% portray goal's ball, raises as write_term/2 raises it.
module_write_text :-
    T1 = f(x, 'A b', 'don''t', 1+2, '$VAR'(1), [a, b, c, d], "str", {x}, - 1, a:b:c),
    Os1 = [[], [quoted(true)], [ignore_ops(true)], [numbervars(true)], [quoted(true), numbervars(true)],
           [quoted(true), ignore_ops(true), numbervars(true)], [quoted(true), max_depth(3)],
           [portray_goal(hoot_pg), quoted(true)], [fullstop(true), nl(true)],
           [quoted(true), brace_terms(false), dotlists(true)], [spacing(next_argument), priority(999)],
           [partial(true)], [quoted(true), character_escapes(false)]],
    findall(O1-R1, ( member(O1, Os1), hoot_write(T1, O1, A1),
                     with_output_to(atom(W1), write_term(T1, O1)),
                     ( A1 == W1 -> R1 = same ; R1 = A1/W1 ) ), Rs1),
    findall(O2-same, member(O2, Os1), Want1),
    check('a module writes a term as write_term/2 does, with its options', Rs1, Want1),
    hoot_write(g(X3, Y3, X3), [variable_names(['X'=X3, 'Y'=Y3])], A3),
    check('...variable_names(L) among them', A3, 'g(X,Y,X)'),
    hoot_write('', [], A4),
    check('...and a write of nothing is the empty text', A4, ''),
    catch(( hoot_write(a, [quoted(maybe)], _), F5 = none ), error(F5, _), true),
    catch(( write_term(a, [quoted(maybe)]), F6 = none ), error(F6, _), true),
    check('an option that is wrong raises write_term/2''s error', F5-F6, type_error(bool, maybe)-type_error(bool, maybe)),
    catch(( hoot_write(a, _, _), F7 = none ), error(F7, _), true),
    check('...and an unbound list an instantiation error', F7, instantiation_error),
    catch(( hoot_write(f(x), [portray_goal(hoot_pg_throw)], _), B8 = none ), B8, true),
    check('a portray goal''s ball is raised', B8, hoot_ball).

hoot_pg(x, _) :- write('X!').

hoot_pg_throw(x, _) :- throw(hoot_ball).

across_processes(D) :-
    section('process-local, proven across processes'),
    ( getenv('ZIGURAT_HOST', Host) -> true ; Host = '127.0.0.1' ),
    ( getenv('ZIGURAT_PORT', Port) -> true ; Port = 2160 ),
    sh_join(['--kb library_test --host ', Host, ' --tcp ', Port, ' --timeout 15'], W),
    cocolog(C),
    sh_join(['timeout 20 ', C, ' ', W, ' list >/dev/null 2>&1'], Probe),
    (   sh_exit(Probe, 0)
    ->  sh_join(['timeout 60 ', C, ' ', W, ' forget >/dev/null 2>&1'], Forget),
        sh_exit(Forget, _),
        sh_join([W, ' query "use_module(library(greet)), greeting(G), write(answer(G)), nl"'], A1),
        cocolog_answer(A1, G1),
        check('wire: the loading process sees the library', G1, answer(hello_from_pl)),
        sh_join([W, ' query "catch(greeting(_), error(existence_error(procedure, _), _), (write(answer(clean)), nl))"'], A2),
        cocolog_answer(A2, G2),
        check('wire: a second process does not -- nothing leaked', G2, answer(clean)),
        %% THE OTHER SIDE OF THE SAME COIN. A library is process-local and must
        %% not leak, which is what the two checks above prove. A `:- dynamic'
        %% DECLARATION is the opposite: README says a declaration is about the
        %% knowledge base, so it has to outlive the process -- and it did not.
        %% The row was written and read back, but ordinary resolution loads a
        %% predicate lazily, one at a time, and that path learns clauses and
        %% not declarations. A predicate declared in one process and never
        %% written to had no clauses to fetch, so the next process raised
        %% existence_error where SWI simply fails.
        sh_exit(Forget, _),
        atom_concat(D, '/dyn.pl', Dyn),
        fixture(Dyn, [':- dynamic ledger_mark/2.']),
        sh_join(['timeout 60 ', C, ' ', W, ' consult ', Dyn, ' >/dev/null 2>&1'], Consult),
        sh_exit(Consult, _),
        sh_join([W, ' query "catch((ledger_mark(_,_) -> write(answer(unexpected)) ; write(answer(fails_cleanly))), error(existence_error(_,_),_), write(answer(raised))), nl"'], A3),
        cocolog_answer(A3, G3),
        check('wire: a dynamic declaration DOES outlive the process', G3, answer(fails_cleanly)),
        sh_join([W, ' query "catch(never_declared_at_all(_), error(existence_error(procedure,_),_), (write(answer(raised)), nl))"'], A4),
        cocolog_answer(A4, G4),
        check('wire: and an undeclared predicate still raises', G4, answer(raised)),
        sh_exit(Forget, _)
    ;   format("     (skipped: wire -- no Zigurat server at ~w:~w)~n", [Host, Port])
    ).

%% a child with COCOLOG_LIBRARY unset, run from /tmp: `ok' or not
plain(Goal, Got) :-
    cocolog(C),
    sh_join(['cd /tmp && env -u COCOLOG_LIBRARY timeout 60 ', C, ' query "', Goal, '" 2>/dev/null'], Cmd),
    proc_run(Cmd, 60000, Out, _),
    ( re_match('(^|\n)ok\n', Out) -> Got = ok ; Got = no ).

always_present :-
    %% THE VENDORED SWI LIBRARIES ARE ALWAYS PRESENT, and reachable from
    %% anywhere. Two separate claims, and both were false a commit ago.
    %%
    %% They were shipped, documented and listed in CLAUDE.md while sitting on
    %% NO default path: `use_module(library(assoc))' on a plain checkout
    %% answered "not found on the library path". It survived because every
    %% test that used one set COCOLOG_LIBRARY for its own reasons, so nothing
    %% ever asked the question a new user asks first.
    %%
    %% COCOLOG_LIBRARY IS UNSET AND THE DIRECTORY IS ELSEWHERE, on purpose.
    %% Running this from the checkout with the variable set would check
    %% nothing at all: `./library' would find them by accident.
    section('always present: no use_module, no COCOLOG_LIBRARY, and not even here'),
    plain('empty_assoc(A), put_assoc(k,A,v,B), get_assoc(k,B,v), write(ok), nl', G1),
    check('assoc, without being asked for', G1, ok),
    plain('pairs_keys_values(P,[a],[1]), P == [a-1], write(ok), nl', G2),
    check('pairs, without being asked for', G2, ok),
    plain('ord_union([a,c],[b],[a,b,c]), write(ok), nl', G3),
    check('ordsets, without being asked for', G3, ok),
    plain('maplist([X,Y]>>(Y is X*2), [1,2], [2,4]), write(ok), nl', G4),
    check('yall, without being asked for', G4, ok),
    plain('aggregate_all(count, member(_,[a,b]), 2), write(ok), nl', G5),
    check('aggregate, without being asked for', G5, ok),
    plain('vertices_edges_to_ugraph([a,b],[a-b],G), G \\== [], write(ok), nl', G6),
    check('ugraphs, without being asked for', G6, ok),
    plain('phrase(integer(42), \\"42\\"), write(ok), nl', G7),
    check('dcg_basics, without being asked for', G7, ok).

still_answers :-
    %% use_module STILL WORKS, because a program that says so is not wrong --
    %% a registered module answers the call at once and costs nothing.
    section('and use_module(library(X)) still answers, at once'),
    forall(member(L, [assoc, pairs, ordsets, yall, aggregate, ugraphs, dcg_basics, dcg_high_order]),
           ( sh_join(['use_module(library(', L, ')), write(ok), nl'], Goal),
             plain(Goal, G),
             sh_join(['use_module(library(', L, ')) is a no-op that succeeds'], Label),
             check(Label, G, ok) )).
