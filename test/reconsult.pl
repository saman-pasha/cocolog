%% Consulting a file REPLACES the clauses it put in the store last time.
%%
%% WHAT IS BEING PINNED. A tutorial is three processes -- train, test,
%% predict -- against one store, and each of them consults the same file.
%% The store used to APPEND, so the second process held two copies of every
%% clause and a generator without a cut answered once per copy: a batch of
%% three became twelve pictures (tutorials/tensor/README.md keeps the
%% story, and the cut convention it forced). Now every clause a consult
%% reads is owned by the file, under its real path, and the first clause
%% of each predicate the file defines takes the file's old clauses of it
%% out before going in. Three things follow, and each is checked:
%%
%%   THE SAME FILE TWICE IS ONE COPY. A second process counting the file's
%%   facts finds the number the file holds.
%%
%%   WHAT THE PROGRAM ASSERTED STAYS. An assertz into a predicate the file
%%   defines survives the next consult of the file, beside the file's own
%%   clauses -- where it stood, the file's coming back where theirs stood
%%   and a new one of the file's going in before it, as swipl's reload puts
%%   them (2.14.1; through 2.14.0 it came first, the file's after it). A
%%   model saved into the store is exactly this, under other names.
%%
%%   AN EDITED FILE IS THE NEW FILE. The previous version's clauses go with
%%   it; a reused store no longer answers with the file as it was.
%%
%% On the wire the owner travels with the clause as '$from'(Path, Clause)
%% in the same text column, which the fetch takes off again -- so the same
%% three claims hold against a Zigurat server, and are checked there when
%% one answers; a row written before this existed is a bare clause and
%% nobody's to replace, so an older store reads as it always did.
%%
%%     cocolog -s test/reconsult.pl        from the checkout root
%%
%% Every check IS a child: the claim is what a SECOND process reads.

:- use_module('test/prelude.pl').

main :-
    scratch(D),
    atom_concat(D, '/prog.pl', F),
    twice(D, F), survives(D, F), edited(D, F), two_spellings(D, F),
    a_librarys_clauses(D), abolished(D), rules_emptied(D), rules_read_on(D), listed(D), as_a_goal(D), loaded_once(D), when_changed(D), reports(D),
    module_reread(D), muted_read(D), over_the_wire(F),
    shl(['rm -rf ', D]),
    checks_done.

two(F) :-
    fixture(F, [ 'fact(1).', 'fact(2).',
                 'count(N) :- findall(X, fact(X), L), length(L, N).',
                 'facts(L) :- findall(X, fact(X), L).' ]).
three(F) :-
    fixture(F, [ 'fact(1).', 'fact(2).', 'fact(3).',
                 'count(N) :- findall(X, fact(X), L), length(L, N).',
                 'facts(L) :- findall(X, fact(X), L).' ]).

%% a process against the embedded store, consulting the file, proving Goal
q(D, F, Goal, Got) :-
    sh_join(['--kb reconsult --embed ', D, '/store run ', F, ' "', Goal, '"'], Args),
    cocolog_answer(Args, Got).

twice(D, F) :-
    section('the same file, twice, into one embedded store'),
    two(F),
    q(D, F, 'count(N), write(answer(N)), nl', G1),
    check('the first process counts the file''s two facts', G1, answer(2)),
    q(D, F, 'count(N), write(answer(N)), nl', G2),
    check('the second still counts two: replaced, not appended', G2, answer(2)).

survives(D, F) :-
    section('what the program asserted survives the next consult of the file'),
    q(D, F, 'assertz(fact(9)), count(N), write(answer(N)), nl', G1),
    check('a fact the program asserts joins the file''s two', G1, answer(3)),
    q(D, F, 'count(N), write(answer(N)), nl', G2),
    check('and is still there after the file is consulted again', G2, answer(3)).

edited(D, F) :-
    section('an edited file is the new file; the asserted clause stays where it stood'),
    three(F),
    q(D, F, 'count(N), write(answer(N)), nl', G1),
    check('three from the file now, and the asserted one', G1, answer(4)),
    q(D, F, 'facts(L), write(answer(L)), nl', G2),
    check('the old version''s clauses are gone, the new one goes in before the asserted one', G2,
          answer([1,2,3,9])).

two_spellings(D, _) :-
    section('one file under two spellings of its path is one file'),
    cocolog(C),
    sh_join(['cd ', D, ' && ', C, ' --kb reconsult --embed ', D, '/store run ./prog.pl "count(N), write(answer(N)), nl" 2>&1'], Cmd),
    proc_run(Cmd, 60000, Out, _),
    ( re_first_atom('answer\\([^\n]*\\)', Out, A) -> term_to_atom(G, A) ; G = none ),
    check('consulted as ./prog.pl from its own directory, nothing doubles', G, answer(4)).

%% A MODULE'S CLAUSES ARE NOT THE PROGRAM'S, AND THE STORE MUST NOT WRITE THEM.
%%
%% The backend rewrites a dirty predicate WHOLESALE -- every row of it
%% forgotten and every clause the store holds sent back -- and the store holds
%% a library's clauses beside the program's the moment anything asserts into a
%% name a library defines. So one `assertz(member(foo,[a]))' used to put THREE
%% rows in the knowledge base: the program's clause and both of
%% library(lists)'s own. The next process then fetched those two ON TOP of the
%% copy its own modules had already given it, and `member(X,[p,q])' answered
%% [p,q,q,p,q,q] -- five clauses where there should be three.
%%
%% THE SYMPTOM IS THE CHECK, not the row count, because the row count is only
%% visible from inside. A second process asking `member(X,[p,q])' is what any
%% program would do, and it is wrong by exactly the duplication.
a_librarys_clauses(D) :-
    section('a library''s own clauses never reach the knowledge base'),
    atom_concat(D, '/libstore', S),
    %% tier 1, compiled into the binary: library(lists) defines member/2, and
    %% its clauses carry origin 0 exactly as a runtime assertz does -- so
    %% nothing but the MUTE that put them there can tell them apart.
    sh_join(['--kb libclauses --embed ', S,
             ' query "assertz(member(foo,[a]))"'], W1),
    cocolog_out(W1, _),
    sh_join(['--kb libclauses --embed ', S,
             ' query "findall(X, member(X,[p,q]), L), write(answer(L)), nl"'], R1),
    cocolog_answer(R1, G1),
    check('member/2 answers two solutions, not six', G1, answer([p,q])),
    sh_join(['--kb libclauses --embed ', S,
             ' query "( member(foo,[a]) -> R = yes ; R = no ), write(answer(R)), nl"'], R2),
    cocolog_answer(R2, G2),
    check('and what the program asserted IS in the store', G2, answer(yes)),
    %% tier 2, a .pl file on the library path: its clauses carry a REAL origin,
    %% the file's own path, so `origins' cannot be the discriminator either.
    atom_concat(D, '/libstore2', S2),
    sh_join(['--kb libclauses2 --embed ', S2,
             ' query "use_module(library(http)), assertz(http_header(mine,a,b))"'], W3),
    cocolog_out(W3, _),
    sh_join(['--kb libclauses2 --embed ', S2,
             ' query "findall(A-B-Cc, clause(http_header(A,B,Cc), _), L), length(L, N), write(answer(N)), nl"'], R3),
    cocolog_answer(R3, G3),
    check('a tier-2 library''s clause is not written either', G3, answer(1)).

%% ABOLISH/1 TAKES THE PREDICATE OUT OF THE KNOWLEDGE BASE, ITS DECLARATION
%% WITH IT (3.36.0, swipl's): the clauses' rows and the `:- dynamic' row go,
%% so a second process's call of it raises existence_error, as the calling
%% process's does -- through 3.35.0 the declaration stayed and both calls
%% failed. The process that abolishes need not have known the predicate
%% dynamic: one that met its clauses first never read the row (the first
%% cut left it standing), nor a fresh store it makes after (run_isolated/2,
%% `coco_dynamic_known'). A library's clauses are never the program's to
%% take: abolish of member/2 takes the clause the program gave it.
abolished(D) :-
    section('abolish/1 takes the clauses and the declaration out of the knowledge base'),
    atom_concat(D, '/abstore', S),
    sh_join(['--kb abolished --embed ', S,
             ' query "dynamic(ab/1), assertz(ab(1)), assertz(ab(2)), dynamic(ae/1), dynamic(ai/1)"'], W1),
    cocolog_out(W1, _),
    sh_join(['--kb abolished --embed ', S,
             ' query "findall(X, ab(X), L), abolish(ab/1), abolish(ae/1), ',
             'catch(ab(_), error(E, _), true), write(answer(L-E)), nl"'], A1),
    cocolog_answer(A1, G1),
    check('a process that read the clauses abolishes them, and its call raises', G1,
          answer([1,2]-existence_error(procedure, ab/1))),
    sh_join(['--kb abolished --embed ', S,
             ' query "catch(ab(_), error(E1, _), true), catch(ae(_), error(E2, _), true), ',
             '( current_predicate(ab/1) -> C = yes ; C = no ), write(answer(E1-E2-C)), nl"'], A2),
    cocolog_answer(A2, G2),
    check('and a second process finds neither predicate, declared or not', G2,
          answer(existence_error(procedure, ab/1)-existence_error(procedure, ae/1)-no)),
    sh_join(['--kb abolished --embed ', S, ' query "use_module(library(thread)), ',
             '( catch(ai(_), _, fail) -> true ; true ), abolish(ai/1), ',
             'run_isolated(( catch(ai(_), error(E, _), true), ',
             '( E = existence_error(procedure, ai/1) -> true ; throw(wrong(E)) ) ), St), ',
             'write(answer(St)), nl"'], A3),
    cocolog_answer(A3, G3),
    check('a fresh store the process makes after finds it undefined too', G3, answer(true)),
    %% the clause committed by a process before: asserted and abolished in
    %% one, the end of its query rewrites member/2 from what it holds, and
    %% the backend is never asked whether it was told
    sh_join(['--kb abolished --embed ', S, ' query "assertz(member(foo, [a]))"'], W4),
    cocolog_out(W4, _),
    sh_join(['--kb abolished --embed ', S,
             ' query "abolish(member/2), findall(X, member(X, [p,q]), L), ',
             '( member(foo, [a]) -> R = yes ; R = no ), write(answer(L-R)), nl"'], A4),
    cocolog_answer(A4, G4),
    check('abolish of member/2 takes the program''s clause, and the library''s answer on', G4,
          answer([p,q]-no)),
    sh_join(['--kb abolished --embed ', S,
             ' query "( member(foo, [a]) -> R = yes ; R = no ), write(answer(R)), nl"'], A5),
    cocolog_answer(A5, G5),
    check('and the clause is out of the knowledge base', G5, answer(no)),
    %% what predicate_property/2 said of the file's clause goes with it
    %% (3.41.0): swipl's names that file until its clause collector reclaims
    %% the clause abolish/1 took (COMPAT.md), cocolog's none
    atom_concat(D, '/abfile.pl', AF),
    fixture(AF, [':- meta_predicate am(0).', 'am(G) :- call(G).']),
    sh_join(['--local query "consult(''', AF, '''), abolish(am/1), assertz(am(x)), ',
             'findall(P, ( predicate_property(am(_), P), ',
             'memberchk(P, [file(_), line_count(_), meta_predicate(_)]) ), Ps), ',
             'writeq(answer(Ps)), nl"'], A6),
    cocolog_answer(A6, G6),
    check('abolish/1 takes the file and the meta arguments predicate_property/2 told of', G6,
          answer([])).

%% RULES EMPTIED IN ONE PROCESS ARE RULES IN THE NEXT (3.78.12): retractall/1
%% keeps the last clause a set of rules ends on, in the knowledge base as in
%% the program, so a second process that read nothing raises for a call no
%% rule matches and says `ssu'; and a plain clause asserted there makes the
%% predicate plain for the next process too, the last clause gone from the
%% database with it (`coco_ssu_plain'). Through 3.78.11 the first process's
%% call failed, and every one after it
rules_emptied(D) :-
    section('rules retractall/1 emptied, across processes'),
    atom_concat(D, '/restore', S),
    sh_join(['--kb remptied --embed ', S,
             ' query "dynamic(re/1), assertz((re(1) => true)), assertz((re(2) => true))"'], W1),
    cocolog_out(W1, _),
    sh_join(['--kb remptied --embed ', S,
             ' query "retractall(re(_)), catch(re(1), error(E, _), true), write(answer(E)), nl"'], A1),
    cocolog_answer(A1, G1),
    check('the process that took the rules raises for a call no rule matches', G1,
          answer(existence_error(matching_rule, re(1)))),
    sh_join(['--kb remptied --embed ', S,
             ' query "catch(re(1), error(E, _), true), ',
             '( predicate_property(re(_), ssu) -> P = ssu ; P = no ), write(answer(E-P)), nl"'], A2),
    cocolog_answer(A2, G2),
    check('and so does a second process, the predicate still rules', G2,
          answer(existence_error(matching_rule, re(1))-ssu)),
    sh_join(['--kb remptied --embed ', S, ' query "assertz(re(5))"'], W3),
    cocolog_out(W3, _),
    sh_join(['--kb remptied --embed ', S,
             ' query "( re(1) -> R1 = yes ; R1 = no ), ( re(5) -> R5 = yes ; R5 = no ), ',
             '( predicate_property(re(_), ssu) -> P = ssu ; P = no ), write(answer(R1-R5-P)), nl"'], A4),
    cocolog_answer(A4, G4),
    check('a plain clause asserted there makes it plain for the next process', G4, answer(no-yes-no)).

%% A FILE'S RULES FOR A PREDICATE THE KNOWLEDGE BASE HOLDS GO IN BEFORE ITS
%% LAST CLAUSE (3.78.13): an asserted rule's (rq/1) or the one rules emptied
%% keep (re/1), read back at the file's first sight of the predicate, and the
%% one a directive's call put after the rules read so far (rp/1, its later
%% rule read after that call). The calls the file's directives make are
%% written as they answered (rr_seen/1), and a fourth process that read
%% nothing calls each again. Through 3.78.12 the file's rq(2) and re(2)
%% stood after the last clause, where no call reached them, and a directive's
%% call that no rule matched failed
rules_read_on(D) :-
    section('a file read into a knowledge base that holds rules, across processes'),
    atom_concat(D, '/rrstore', S),
    atom_concat(D, '/rrfile.pl', F),
    fixture(F, [ ':- dynamic rr_seen/1.', ':- discontiguous rp/1.',
                 'rr_t(G) :- catch(( G -> R = yes ; R = no ), error(E, _), R = E), assertz(rr_seen(G-R)).',
                 'rq(2) => true.', ':- rr_t(rq(1)), rr_t(rq(2)), rr_t(rq(9)).',
                 're(2) => true.', ':- rr_t(re(1)), rr_t(re(2)).',
                 'rp(2) => true.', ':- rr_t(rp(5)), rr_t(rp(2)).',
                 'rp(1) => true.', ':- rr_t(rp(3)).' ]),
    sh_join(['--kb rreadon --embed ', S,
             ' query "assertz((rq(1) => true)), assertz((re(1) => true)), retractall(re(_))"'], W1),
    cocolog_out(W1, _),
    sh_join(['--kb rreadon --embed ', S, ' run ', F, ' true'], W2),
    cocolog_out(W2, _),
    sh_join(['--kb rreadon --embed ', S, ' query "findall(X, rr_seen(X), L), writeq(answer(L)), nl"'], A3),
    cocolog_answer(A3, G3),
    check('the file\'s directives reached the rules read so far, and raised for none', G3,
          answer([rq(1)-yes, rq(2)-yes, rq(9)-existence_error(matching_rule, rq(9)),
                  re(1)-existence_error(matching_rule, re(1)), re(2)-yes,
                  rp(5)-existence_error(matching_rule, rp(5)), rp(2)-yes,
                  rp(3)-existence_error(matching_rule, rp(3))])),
    sh_join(['--kb rreadon --embed ', S,
             ' query "findall(G-R, ( member(G, [rq(1), rq(2), rq(3), re(1), re(2), rp(1), rp(2), rp(3)]), ',
             'catch(( G -> R = yes ; R = no ), error(E, _), R = E) ), L), writeq(answer(L)), nl"'], A4),
    cocolog_answer(A4, G4),
    check('and a process that read nothing calls each rule the file gave', G4,
          answer([rq(1)-yes, rq(2)-yes, rq(3)-existence_error(matching_rule, rq(3)),
                  re(1)-existence_error(matching_rule, re(1)), re(2)-yes,
                  rp(1)-yes, rp(2)-yes, rp(3)-existence_error(matching_rule, rp(3))])).

%% LISTING/1 READS WHAT IT LISTS FROM THE KNOWLEDGE BASE (3.37.0): a second
%% process that consulted nothing names a consulted predicate, by
%% Name/Arity or by name, and is shown its clauses -- the search reads each
%% predicate of the name first, where 3.37.0's first cut judged one by what
%% the process had read, found a consulted predicate with none and said it
%% was unknown -- and one the base does not hold is unknown.
listed(D) :-
    section('listing/1 reads the clauses it lists from the knowledge base'),
    atom_concat(D, '/lsstore', S),
    atom_concat(D, '/lsfile.pl', F),
    fixture(F, ['lsp(1).', 'lsp(2) :- lsp(1).']),
    sh_join(['--kb listed --embed ', S, ' run ', F, ' true'], W1),
    cocolog_out(W1, _),
    %% each listing caught and the answer writeq'd, so a raise or a text
    %% that differs is a FAIL of its own (and a newline in it no break)
    sh_join(['--kb listed --embed ', S,
             ' query "catch(with_output_to(string(T1), listing(lsp/1)), E1, T1 = E1), ',
             'catch(with_output_to(string(T2), listing(lsp)), E2, T2 = E2), ',
             'string_codes(W, [0''l,0''s,0''p,0''(,0''1,0''),0''.,10,0''l,0''s,0''p,0''(,0''2,0''),',
             '32,0'':,0''-,10,32,32,32,32,0''l,0''s,0''p,0''(,0''1,0''),0''.,10,10]), ',
             '( T1 == W -> R1 = ok ; R1 = T1 ), ( T2 == W -> R2 = ok ; R2 = T2 ), ',
             'catch(listing(lsq/1), error(E, _), true), writeq(answer(R1-R2-E)), nl"'], A1),
    cocolog_answer(A1, G1),
    check('a second process lists a consulted predicate by Name/Arity and by name', G1,
          answer(ok-ok-existence_error(procedure, lsq/1))).

%% CONSULT/1 AS A GOAL IS A CONSULT (2.13.0). A running program reads the
%% file into the knowledge base as `run' reads it: written through, so a
%% second process that consulted nothing finds the clauses, and replaced
%% the next time rather than appended. Through 2.12 none of consult/1,
%% load_files/2 and `[File]' was a goal (cicilang's report).
as_a_goal(D) :-
    section('consult/1, load_files/2 and [File] as goals write through, and replace'),
    atom_concat(D, '/goal.pl', G), atom_concat(D, '/gstore', S),
    fixture(G, ['gfact(1).', 'gfact(2).']),
    sh_join(['--kb goals --embed ', S, ' query "consult(''', G,
             '''), findall(X, gfact(X), L), write(answer(L)), nl"'], A1),
    cocolog_answer(A1, G1),
    check('consult/1 as a goal reads the file', G1, answer([1,2])),
    sh_join(['--kb goals --embed ', S, ' query "findall(X, gfact(X), L), write(answer(L)), nl"'], A2),
    cocolog_answer(A2, G2),
    check('a second process that consulted nothing finds its clauses', G2, answer([1,2])),
    sh_join(['--kb goals --embed ', S, ' query "load_files(''', G, ''', []), [''', G,
             '''], findall(X, gfact(X), L), write(answer(L)), nl"'], A3),
    cocolog_answer(A3, G3),
    check('load_files/2 and [File] read it again, and replace it', G3, answer([1,2])).

%% NO FILE IS LOADED TWICE BY TWO ROADS (2.13.0). Through 2.12 a file that
%% `run' had consulted and the program then ensure_loaded/1'd, or one
%% use_module/1'd under two spellings, was read a second time -- into the
%% store and as a module, or as two modules -- and each of its clauses
%% answered twice. The file counts its reads in a global, so a read that
%% should not happen shows even where it would add nothing new.
loaded_once(D) :-
    section('one file, loaded by two roads, is loaded once'),
    atom_concat(D, '/once.pl', O), atom_concat(D, '/once', Ob),
    fixture(O, [':- ( nb_current(oreads, N) -> M is N + 1 ; M = 1 ), nb_setval(oreads, M).',
                'ofact(1).', 'ofact(2).']),
    Count = 'findall(X, ofact(X), L), nb_getval(oreads, N), write(answer(L-N)), nl',
    sh_join(['--local run ', O, ' "ensure_loaded(''', Ob, '''), ', Count, '"'], A1),
    cocolog_answer(A1, G1),
    check('run consults it; ensure_loaded/1 of it then reads nothing', G1, answer([1,2]-1)),
    sh_join(['--local query "consult(''', O, '''), ensure_loaded(''', Ob, '''), load_files(''', O,
             ''', [if(not_loaded)]), load_files(''', O, ''', [if(changed)]), ', Count, '"'], A2),
    cocolog_answer(A2, G2),
    check('after consult/1: ensure_loaded/1, if(not_loaded) and if(changed) read nothing', G2, answer([1,2]-1)),
    sh_join(['--local query "consult(''', O, '''), consult(''', O, '''), ', Count, '"'], A3),
    cocolog_answer(A3, G3),
    check('consult/1 twice reads it twice and holds it once', G3, answer([1,2]-2)),
    %% A MODULE IS READ AGAIN BY consult/1 (2.14.0), as swipl reloads it,
    %% and held once; through 2.13 the module stood and nothing was read
    sh_join(['--local query "use_module(''', Ob, '''), use_module(''', O, '''), consult(''', O,
             '''), ', Count, '"'], A4),
    cocolog_answer(A4, G4),
    check('use_module/1 under two spellings, then consult/1: read again as the module, held once', G4, answer([1,2]-2)),
    atom_concat(D, '/self.pl', Self),
    fixture(Self, [':- ( nb_current(sreads, N) -> M is N + 1 ; M = 1 ), nb_setval(sreads, M).',
                   'sfact(1).',
                   'main :- consult(''self.pl''), findall(X, sfact(X), L), nb_getval(sreads, N), write(answer(L-N)), nl.']),
    cocolog(C),
    sh_join(['cd ', D, ' && ', C, ' -s self.pl 2>&1'], Cmd5),
    proc_run(Cmd5, 60000, Out5, _),
    ( re_first_atom('answer\\([^\n]*\\)', Out5, T5) -> term_to_atom(G5, T5) ; G5 = none ),
    check('a -s program that consults itself reads itself again, and holds it once', G5, answer([1]-2)),
    %% a consult INSIDE a module's load -- an `-s' file's initialization/1,
    %% run while the store is muted for that file -- is the program's: it
    %% owns its clauses, so the second consult replaces the first
    atom_concat(D, '/inmod.pl', IM), atom_concat(D, '/dm.pl', DM),
    fixture(DM, ['dm(1).']),
    fixture(IM, [':- initialization((consult(dm), consult(dm), findall(X, dm(X), L), write(answer(L)), nl)).',
                 'main.']),
    sh_join(['cd ', D, ' && ', C, ' -s inmod.pl 2>&1'], Cmd6),
    proc_run(Cmd6, 60000, Out6, _),
    ( re_first_atom('answer\\([^\n]*\\)', Out6, T6) -> term_to_atom(G6, T6) ; G6 = none ),
    check('consult/1 inside a module''s load: the second replaces the first', G6, answer([1])).

%% IF(CHANGED) ASKS THE FILE'S TIME, TO THE NANOSECOND (2.12.2, 2.13.0): the
%% file's stamp moves a quarter of a second, inside one whole second, and
%% the file is read again -- with time_file/2's whole seconds of 2.12.1 it
%% would not have been. The same stamp reads nothing.
when_changed(D) :-
    section('load_files(F, [if(changed)]) reads a file again only when its time moved'),
    atom_concat(D, '/chg.pl', F), atom_concat(D, '/chgprog.pl', P),
    fixture(F, [':- ( nb_current(creads, N) -> M is N + 1 ; M = 1 ), nb_setval(creads, M).', 'cfact(1).']),
    shl(['touch -d 2026-10-28T12:00:00.25Z ', F]),
    sh_join(['touch -d 2026-10-28T12:00:00.50Z ', F], Touch),
    atomic_list_concat(['main :- step(A), step(B), proc_run(''', Touch,
                        ''', 10000, _, _), step(C), step(E),'], MainLine),
    fixture(P, [':- use_module(library(process)).',
                'step(N) :- load_files(''chg.pl'', [if(changed)]), nb_getval(creads, N).',
                MainLine,
                '    findall(X, cfact(X), L), write(answer([A, B, C, E]-L)), nl.']),
    cocolog(C),
    sh_join(['cd ', D, ' && ', C, ' -s chgprog.pl 2>&1'], Cmd),
    proc_run(Cmd, 60000, Out, _),
    ( re_first_atom('answer\\([^\n]*\\)', Out, T) -> term_to_atom(G1, T) ; G1 = none ),
    check('read, not again, again once its stamp moved a quarter second, then not', G1,
          answer([1, 1, 2, 2]-[1])).

%% WHAT WILL NOT LOAD (2.13.0), as swipl 9.0.4 has it: a missing file alone
%% raises; one in a list is reported on stderr and the next file loads; a
%% syntax error is reported and the goal succeeds, the clause after it read
%% too, as swipl reads it (3.1.0; through 3.0.4 the consult ended there).
reports(D) :-
    section('what will not load: raised alone, reported in a list or for a syntax error'),
    atom_concat(D, '/nofile', NF), atom_concat(D, '/fine.pl', Fine), atom_concat(D, '/bad.pl', Bad),
    fixture(Fine, ['ffact(1).']),
    fixture(Bad, ['bfact(1).', 'broken( .', 'bfact(2).']),
    sh_join(['--local query "catch(consult(''', NF, '''), error(E, _), true), writeq(answer(E)), nl"'], A1),
    cocolog_answer(A1, G1),
    check('a missing file alone raises existence_error(source_sink, F)', G1,
          answer(existence_error(source_sink, NF))),
    sh_join(['--local query "consult([''', NF, ''', ''', Fine, ''']), findall(X, ffact(X), L), write(answer(L)), nl"'], A2),
    cocolog_out(A2, Out2),
    ( re_first_atom('answer\\([^\n]*\\)', Out2, T2) -> term_to_atom(G2, T2) ; G2 = none ),
    check('in a list, the next file loads', G2, answer([1])),
    ( re_first_atom('ERROR: [^\n]*', Out2, E2) -> true ; E2 = none ),
    format(atom(Want2), "ERROR: source_sink `~q' does not exist", [NF]),
    check('and the missing one is reported in SWI''s words', E2, Want2),
    sh_join(['--local query "consult(''', Bad, '''), findall(X, bfact(X), L), write(answer(L)), nl"'], A3),
    cocolog_out(A3, Out3),
    ( re_first_atom('answer\\([^\n]*\\)', Out3, T3) -> term_to_atom(G3, T3) ; G3 = none ),
    check('a syntax error: the goal succeeds with the clauses either side of it', G3, answer([1, 2])),
    ( re_first_atom('ERROR: [^\n]*Syntax error[^\n]*', Out3, _) -> R3 = reported ; R3 = silent ),
    check('and the error is reported', R3, reported).

%% A FILE LOADED AS A MODULE IS READ AGAIN AS THAT MODULE (2.14.0). The
%% re-read is the process's, as the first read was: the module's clauses
%% never reach the knowledge base, so a second process that consulted
%% nothing finds none of them -- and what the program ASSERTED into the
%% module's dynamic predicate is the program's, written through, kept by
%% the re-read and found by that second process. Through 2.13 consult/1 of
%% the edited file kept its old clauses (cicilang 0.223's report).
module_reread(D) :-
    section('a module read again by consult/1 is the process''s, and what the program asserted stays'),
    atom_concat(D, '/mod.pl', M), atom_concat(D, '/mod2.pl', M2), atom_concat(D, '/mstore', S),
    fixture(M, [':- dynamic mlog/1.', 'mfact(1).', 'mfact(2).', 'mgone(1).']),
    fixture(M2, [':- dynamic mlog/1.', 'mfact(3).']),
    Facts = 'catch(findall(X, mfact(X), L), error(existence_error(procedure, _), _), L = unknown), findall(Y, mlog(Y), G), catch((mgone(_) -> Z = yes ; Z = no), error(existence_error(procedure, _), _), Z = unknown)',
    sh_join(['--kb modre --embed ', S, ' query "use_module(''', M, '''), assertz(mlog(asserted)), rename_file(''',
             M2, ''', ''', M, '''), consult(''', M, '''), ', Facts, ', write(answer(L-G-Z)), nl"'], A1),
    cocolog_answer(A1, G1),
    check('the edited file read again: its new clause, the dropped predicate unknown, the assert kept', G1,
          answer([3]-[asserted]-unknown)),
    sh_join(['--kb modre --embed ', S, ' query "', Facts, ', write(answer(L-G-Z)), nl"'], A2),
    cocolog_answer(A2, G2),
    check('a second process finds the program''s assert and none of the module''s clauses', G2,
          answer(unknown-[asserted]-unknown)).

%% A ROW READ WHILE THE STORE IS MUTED IS THE DATABASE'S (3.82.1). A
%% predicate first read by a directive of a load -- the `-s' file's own, or
%% a module's -- came in through 3.82.0 as that load's clauses, which the
%% backend's write of a predicate passes by, and the next write of it left
%% the process's own rows alone: the rows of every process before it were
%% lost (the reasoning session's finding, on 3.78.21). Two processes write a
%% row each; a third reads them under the `-s' load's mute and writes its
%% own, a fourth under a module's; and a process that read nothing finds
%% all four -- in an embedded store, and over the wire when a server answers.
muted_read(D) :-
    section('rows read while the store is muted are kept by the next write'),
    atom_concat(D, '/mrfile.pl', F), atom_concat(D, '/mrmod.pl', M),
    fixture(F, [':- findall(X, mr(X), L), write(answer(L)), nl.', 'main :- assertz(mr(3)).']),
    fixture(M, [':- module(mrm, []).', ':- findall(X, mr(X), L), write(answer(L)), nl.']),
    atom_concat(D, '/mrstore', S),
    sh_join(['--kb mread --embed ', S], E),
    mr_rounds(E, F, M, embedded),
    ( getenv('ZIGURAT_HOST', Host) -> true ; Host = '127.0.0.1' ),
    ( getenv('ZIGURAT_PORT', Port) -> true ; Port = 2160 ),
    cocolog(C),
    sh_join(['timeout 20 ', C, ' --host ', Host, ' --tcp ', Port, ' --timeout 10 --kb reconsult_mread list >/dev/null 2>&1'], Probe),
    (   sh_exit(Probe, 0)
    ->  sh_join(['--host ', Host, ' --tcp ', Port, ' --timeout 60 --kb reconsult_mread'], W),
        sh_join(['timeout 60 ', C, ' ', W, ' forget >/dev/null 2>&1'], Forget),
        sh_exit(Forget, _),
        mr_rounds(W, F, M, wire),
        sh_exit(Forget, _)
    ;   format("     (skipped: no Zigurat server at ~w:~w -- the wire half not run)~n", [Host, Port])
    ).

%% the four processes and the two that read what they left, against E
mr_rounds(E, F, M, Where) :-
    sh_join([E, ' query "assertz(mr(1))"'], W1), cocolog_out(W1, _),
    sh_join([E, ' query "assertz(mr(2))"'], W2), cocolog_out(W2, _),
    sh_join([E, ' -s ', F], A3), cocolog_answer(A3, G3),
    mr_label(Where, 'the -s file''s load reads the two rows under its mute', L3),
    check(L3, G3, answer([1,2])),
    sh_join([E, ' query "findall(X, mr(X), L), write(answer(L)), nl"'], A4), cocolog_answer(A4, G4),
    mr_label(Where, 'and its main''s write kept them: a process that read nothing finds three', L4),
    check(L4, G4, answer([1,2,3])),
    sh_join([E, ' query "use_module(''', M, '''), assertz(mr(4))"'], A5), cocolog_answer(A5, G5),
    mr_label(Where, 'a module''s load reads the three under its mute', L5),
    check(L5, G5, answer([1,2,3])),
    sh_join([E, ' query "findall(X, mr(X), L), write(answer(L)), nl"'], A6), cocolog_answer(A6, G6),
    mr_label(Where, 'and the write after it kept them: four', L6),
    check(L6, G6, answer([1,2,3,4])).

mr_label(Where, Text, Label) :-
    atomic_list_concat([Where, ': ', Text], Label).

over_the_wire(F) :-
    section('and the same three claims over the wire, when a server answers'),
    ( getenv('ZIGURAT_HOST', Host) -> true ; Host = '127.0.0.1' ),
    ( getenv('ZIGURAT_PORT', Port) -> true ; Port = 2160 ),
    cocolog(C),
    sh_join(['timeout 20 ', C, ' --host ', Host, ' --tcp ', Port, ' --timeout 10 --kb reconsult_case list >/dev/null 2>&1'], Probe),
    (   sh_exit(Probe, 0)
    ->  sh_join(['timeout 60 ', C, ' --host ', Host, ' --tcp ', Port, ' --timeout 60 --kb reconsult_case forget >/dev/null 2>&1'], Forget),
        sh_exit(Forget, _),
        two(F),
        wire(Host, Port, F, 'count(N), write(answer(N)), nl', G1),
        check('wire: the first process counts two', G1, answer(2)),
        wire(Host, Port, F, 'count(N), write(answer(N)), nl', G2),
        check('wire: the second still counts two', G2, answer(2)),
        wire(Host, Port, F, 'assertz(fact(9)), count(N), write(answer(N)), nl', G3),
        check('wire: an asserted fact survives the third', G3, answer(3)),
        three(F),
        wire(Host, Port, F, 'facts(L), write(answer(L)), nl', G4),
        check('wire: the edited file replaces its own, keeps the asserted', G4, answer([1,2,3,9])),
        sh_exit(Forget, _)
    ;   format("     (skipped: no Zigurat server at ~w:~w -- the wire half not run)~n", [Host, Port])
    ).

wire(Host, Port, F, Goal, Got) :-
    sh_join(['--host ', Host, ' --tcp ', Port, ' --timeout 60 --kb reconsult_case run ', F, ' "', Goal, '"'], Args),
    cocolog_answer(Args, Got).
