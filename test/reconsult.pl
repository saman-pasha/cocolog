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
    a_librarys_clauses(D), own_names(D), dropped(D), strings(D),
    abolished(D), rules_emptied(D), rules_read_on(D), listed(D), as_a_goal(D), loaded_once(D), when_changed(D), reports(D),
    module_reread(D), muted_read(D), asks_the_base(D), used(D), over_the_wire(F), own_over_the_wire(D),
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
%% The backend writes every clause of a changed predicate that has no row (and
%% through 4.2.1 all of them, every row forgotten first), and the store holds
%% a library's clauses beside the program's the moment anything asserts into a
%% name a library defines. So one `assertz(member(foo,[a]))' used to put THREE
%% rows in the knowledge base: the program's clause and both of
%% library(lists)'s own. The next process then fetched those two ON TOP of the
%% copy its own modules had already given it, and `member(X,[p,q])' answered
%% [p,q,q,p,q,q] -- five clauses where there should be three.
%%
%% THE SYMPTOM IS THE CHECK, not the row count, because the row count is only
%% visible from inside. A second process asking the library's member/2 is what
%% any program would do, and it was wrong by exactly the duplication.
%%
%% SINCE 4.0.0 THE PROGRAM'S member/2 IS THE PROGRAM'S ALONE, as swipl's: the
%% one clause asserted is what the second process's member/2 answers, and the
%% library's own is `lists:member/2' (through 3.93.3 the two were one
%% predicate, of three clauses).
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
             ' query "findall(X, lists:member(X,[p,q]), L), findall(Y, member(Y,[p,q]), M), write(answer(L-M)), nl"'], R1),
    cocolog_answer(R1, G1),
    check('the library''s member/2 answers two solutions, not six, and the program''s none', G1, answer([p,q]-[])),
    sh_join(['--kb libclauses --embed ', S,
             ' query "findall(X, member(X,_), L), write(answer(L)), nl"'], R2),
    cocolog_answer(R2, G2),
    check('and what the program asserted IS in the store, alone', G2, answer([foo])),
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

%% A PROGRAM'S DEFINITION OF A LIBRARY'S NAME IS THE PROGRAM'S IN EVERY
%% PROCESS (4.0.0). The knowledge base keeps the clauses, and which of the
%% names a library or the engine holds the program has taken -- a row of the
%% declarations' (`$own:NAME') -- so a process that consulted nothing calls
%% the program's: a library's clauses (append/3), a predicate the engine
%% writes in C (msort/2, last/2, whose rows a second process never looked at
%% through 3.93.3, the C half answering), and one of no clauses, declared.
%% The libraries go on calling their own. Taken away again -- a file read
%% again without it, abolish/1, `cocolog forget NAME ARITY' -- the next
%% process finds the library's.
own_names(D) :-
    section('a program''s own definition of a library''s name, across processes'),
    atom_concat(D, '/ownstore', S), sh_join(['--kb own --embed ', S], E),
    own_rounds(E, D, embedded).

own_rounds(E, D, Where) :-
    atom_concat(D, '/ownfile.pl', F), own_file(F),
    Ask = 'findall(X, append(X,_,_), A), findall(X, last(X,_), B), findall(X, msort(X,_), C), findall(X, delete([a],a,X), E), findall(X, permutation([1,2],X), P), findall(X, lists:last([1,2],X), Q), write(answer([A,B,C,E,P,Q])), nl',
    Own = answer([[own],[own],[own],[],[[1,2],[2,1]],[2]]),
    sh_join([E, ' run ', F, ' "', Ask, '"'], A1), cocolog_answer(A1, G1),
    where(Where, 'the process that consulted it calls the program''s, and the library its own', L1),
    check(L1, G1, Own),
    sh_join([E, ' query "', Ask, '"'], A2), cocolog_answer(A2, G2),
    where(Where, 'and so does one that consulted nothing', L2),
    check(L2, G2, Own),
    %% in a store of its own, run_isolated/2's
    sh_join([E, ' query "use_module(library(thread)), ',
             'run_isolated(( findall(X, append(X,_,_), [own]), findall(X, last(X,_), [own]) ), St), ',
             'write(answer(St)), nl"'], A3),
    cocolog_answer(A3, G3),
    where(Where, 'a store run_isolated/2 makes finds them the program''s too', L3),
    check(L3, G3, answer(true)),
    %% cocolog forget of one, and the next process has the library's
    sh_join([E, ' forget last 2'], W4), cocolog_out(W4, _),
    sh_join([E, ' query "findall(X, last([1,2],X), L), findall(X, msort([b,a],X), M), write(answer(L-M)), nl"'], A4),
    cocolog_answer(A4, G4),
    where(Where, 'forgotten by name, it is the library''s again; the rest stay', L4),
    check(L4, G4, answer([2]-[])),
    sh_join([E, ' query "abolish(msort/2), catch(msort([b,a],_), error(R,_), true), write(answer(R)), nl"'], A5),
    cocolog_answer(A5, G5),
    where(Where, 'abolished, the process that did it has none', L5),
    check(L5, G5, answer(existence_error(procedure, msort/2))),
    sh_join([E, ' query "msort([b,a],X), write(answer(X)), nl"'], A6),
    cocolog_answer(A6, G6),
    where(Where, 'and the next process has the engine''s', L6),
    check(L6, G6, answer([a,b])),
    %% the file read again without them
    fixture(F, ['other(2).']),
    sh_join([E, ' run ', F, ' "append([a],[b],X), other(Y), write(answer(X-Y)), nl"'], A7),
    cocolog_answer(A7, G7),
    where(Where, 'a file read again that defines them no more gives the library''s back', L7),
    check(L7, G7, answer([a,b]-2)),
    sh_join([E, ' query "append([a],[b],X), findall(Y, other(Y), L), write(answer(X-L)), nl"'], A8),
    cocolog_answer(A8, G8),
    where(Where, 'and in the next process', L8),
    check(L8, G8, answer([a,b]-[2])),
    own_later(E, D, Where),
    own_file(F), no_names(E, F, Where, Ask, Own),
    own_many(E, E, Where).

own_file(F) :-
    fixture(F, [ 'append(own, own, own).', 'last(own, own).', 'msort(own, own).',
                 'select(own, own, own).', ':- dynamic delete/3.', 'other(1).' ]).

%% FIFTY NAMES AT ONCE, and the libraries' predicates that call them:
%% test/files/own_many.pl, held to swipl there, says the same in the process
%% that consulted it (E) and in one that did not (Q)
own_many(E, Q, Where) :-
    sh_join([E, ' forget'], W0), cocolog_out(W0, _),
    sh_join([E, ' run test/files/own_many.pl main 2>&1'], A1), cocolog_run(A1, T1, _),
    sh_join([Q, ' query main 2>&1'], A2), cocolog_run(A2, T2, _),
    ( sub_atom(T1, 0, _, _, '[[1,2,3],'), sub_atom(T2, 0, _, _, T1) -> R = same ; R = T1-T2 ),
    where(Where, 'fifty names at once, and the next process says what the first did', L),
    check(L, R, same).

%% A LIBRARY'S HELPER THE PROGRAM NAMES TOO, the library loaded by a goal of
%% each process: the next process learns the name before the library is
%% there, and keeps the two apart when it comes. The first cut found no
%% library's predicate to keep apart and joined them there, where the
%% process that consulted had them apart.
own_later(E, D, Where) :-
    atom_concat(D, '/plib', PLib), shl(['mkdir -p ', PLib]),
    atom_concat(PLib, '/plm.pl', Lib),
    fixture(Lib, [':- module(plm, [plm_go/1]).', 'plm_helper(lib).', 'plm_go(X) :- plm_helper(X).']),
    atom_concat(D, '/plm_own.pl', F), fixture(F, ['plm_helper(own).']),
    ( getenv('COCOLOG_LIBRARY', Old) -> true ; Old = '' ),
    atomic_list_concat([PLib, ':', Old], New), setenv('COCOLOG_LIBRARY', New),
    Ask = 'use_module(library(plm)), findall(X, plm_helper(X), L), findall(Y, plm_go(Y), M), write(answer(L-M)), nl"',
    Want = answer([own]-[lib]),
    sh_join([E, ' run ', F, ' "', Ask], A1), cocolog_answer(A1, G1),
    where(Where, 'a library''s helper the program names too: the process that consulted has both apart', L1),
    check(L1, G1, Want),
    sh_join([E, ' query "', Ask], A2), cocolog_answer(A2, G2),
    where(Where, 'and the next one, which loads the library after it learned the name', L2),
    check(L2, G2, Want),
    sh_join([E, ' query "plm_helper(_), ', Ask], A3), cocolog_answer(A3, G3),
    where(Where, 'and one that called the program''s first', L3),
    check(L3, G3, Want),
    ( Old == '' -> unsetenv('COCOLOG_LIBRARY') ; setenv('COCOLOG_LIBRARY', Old) ),
    (   exists_file('library/tcp.so') -> own_object(E, D, Where)
    ;   format("     (skipped: no library/tcp.so -- a loadable object's name not run)~n", [])
    ).

%% and a loadable object's C predicate, whose name the next process learns
%% before the object is there: its dispatcher passes it by as it comes
own_object(E, D, Where) :-
    atom_concat(D, '/tcp_own.pl', F), fixture(F, ['tcp_connect(own, own).']),
    Ask = 'use_module(library(tcp)), findall(X, tcp_connect(X, _), L), write(answer(L)), nl"',
    sh_join([E, ' run ', F, ' "', Ask], A1), cocolog_answer(A1, G1),
    where(Where, 'a loadable object''s name the program''s in the process that consulted', L1),
    check(L1, G1, answer([own])),
    sh_join([E, ' query "', Ask], A2), cocolog_answer(A2, G2),
    where(Where, 'and in the next', L2),
    check(L2, G2, answer([own])),
    sh_join([E, ' query "tcp_connect(_, _), ', Ask], A3), cocolog_answer(A3, G3),
    where(Where, 'and in one that called it first', L3),
    check(L3, G3, answer([own])).

%% A KNOWLEDGE BASE AN OLDER COCOLOG WROTE holds the rows and no word that
%% their names are the program's. It answers as it did there -- the
%% library's clauses and the program's one predicate, the engine's last/2,
%% and each library's own call answered -- until the program changes one: a
%% retract, or the file consulted again. The first cut took a name over at
%% its rows, in the middle of the call that read them, so the library's
%% permutation/2 ran the program's select/3 and failed; and the file's own
%% clause, finding the name taken, never told the knowledge base, so its
%% last/2 stayed the engine's in every process after.
no_names(E, F, Where, Ask, Own) :-
    sh_join([E, ' forget'], W0), cocolog_out(W0, _),
    sh_join([E, ' run ', F, ' true'], W1), cocolog_out(W1, _),
    forall(member(N, ['append'' 3', 'last'' 2', 'msort'' 2', 'select'' 3', 'delete'' 3']),
           ( sh_join([E, ' forget ''$own:', N], W), cocolog_out(W, _) )),
    sh_join([E, ' query "findall(P, permutation([1,2],P), Ps), append([a],[b],X), append(own,own,Y), last([1,2],L), msort([b,a],M), lists:select(a,[a,b],S), write(answer([Ps,X,Y,L,M,S])), nl"'], A1),
    cocolog_answer(A1, G1),
    where(Where, 'a knowledge base that says no name answers as 3.93.3 did', L1),
    check(L1, G1, answer([[[1,2],[2,1]],[a,b],own,2,[a,b],[b]])),
    sh_join([E, ' query "( retract(select(own,own,own)) -> R = yes ; R = no ), findall(P, permutation([1,2],P), Ps), assertz(append(asserted,own,own)), findall(X, append(X,_,_), As), write(answer([R,Ps,As])), nl"'], A2),
    cocolog_answer(A2, G2),
    where(Where, 'a retract and an assert make the name the program''s', L2),
    check(L2, G2, answer([yes,[[1,2],[2,1]],[own,asserted]])),
    sh_join([E, ' query "findall(X, append(X,_,_), As), findall(P, permutation([1,2],P), Ps), retract(append(asserted,_,_)), write(answer([As,Ps])), nl"'], A3),
    cocolog_answer(A3, G3),
    where(Where, 'in the next process too', L3),
    check(L3, G3, answer([[own,asserted],[[1,2],[2,1]]])),
    sh_join([E, ' run ', F, ' true'], W4), cocolog_out(W4, _),
    sh_join([E, ' query "', Ask, '"'], A5), cocolog_answer(A5, G5),
    where(Where, 'and the file consulted again, every name of it is', L5),
    check(L5, G5, Own).

where(embedded, Text, Text) :- !.
where(Where, Text, Label) :- atomic_list_concat([Where, ': ', Text], Label).

%% A FILE READ AGAIN TAKES WITH IT WHAT IT NO LONGER SAYS (4.0.0), whichever
%% process read it: the knowledge base keeps which predicates each file
%% defined (`$defs:', facts of the store's own), so a process that never
%% called p/1 still drops the file's clauses of it. Through 3.93.3 a
%% predicate a consult dropped was dropped only where that process had read
%% it: the old rows stayed and answered in every process after. What a program
%% asserted into it stays, and so does another file's clause.
dropped(D) :-
    section('a file read again drops what it no longer defines, read here or not'),
    atom_concat(D, '/dropstore', S), sh_join(['--kb drop --embed ', S], E),
    drop_rounds(E, D, embedded).

drop_rounds(E, D, Where) :-
    atom_concat(D, '/dropfile.pl', F), atom_concat(D, '/dropother.pl', O),
    fixture(F, [':- multifile dm/1.', 'dp(1).', 'dp(2).', 'dq(1).', 'dm(file).', 'dk(1).']),
    fixture(O, [':- multifile dm/1.', 'dm(other).']),
    sh_join([E, ' run ', F, ' "assertz(dq(asserted))"'], W1), cocolog_out(W1, _),
    sh_join([E, ' run ', O, ' true'], W2), cocolog_out(W2, _),
    fixture(F, ['dk(2).']),
    sh_join([E, ' run ', F, ' true'], W3), cocolog_out(W3, _),
    Ask = 'catch(findall(X, dp(X), P), error(R,_), P = R), findall(X, dq(X), Q), findall(X, dm(X), M), findall(X, dk(X), K), write(answer([P,Q,M,K])), nl',
    Want = answer([existence_error(procedure, dp/1), [asserted], [other], [2]]),
    sh_join([E, ' query "', Ask, '"'], A4), cocolog_answer(A4, G4),
    where(Where, 'the file''s clauses gone, the assert''s and the other file''s kept', L4),
    check(L4, G4, Want),
    sh_join([E, ' run ', F, ' "', Ask, '"'], A5), cocolog_answer(A5, G5),
    where(Where, 'and read once more it is the same', L5),
    check(L5, G5, Want),
    %% none of the store's own facts are the program's to see
    %% (`$defs:', `$own:' written without the `$', which the shell would read)
    sh_join([E, ' query "findall(N, ( current_predicate(N/_), ( sub_atom(N, _, _, _, ''defs:'') ; sub_atom(N, _, _, _, ''own:'') ) ), L), ',
             'with_output_to(string(T), listing), ( sub_atom(T, _, _, _, ''defs:'') -> R = shown ; sub_atom(T, _, _, _, ''dk('') -> R = hidden ; R = no_listing ), write(answer(L-R)), nl"'], A6),
    cocolog_answer(A6, G6),
    where(Where, 'current_predicate/1 and listing/0 name none of the knowledge base''s own', L6),
    check(L6, G6, answer([]-hidden)).

%% A STRING IS A STRING IN THE NEXT PROCESS (4.0.0). A clause's row is text,
%% read back under the reader's default, which is `codes': through 3.93.3
%% every string a clause held came back a list of codes. The row says "..."
%% for a string alone, a list of codes being written [104, 105], so the
%% reader of rows takes it for one, whatever the flag says.
strings(D) :-
    section('a string is a string in the next process'),
    atom_concat(D, '/strstore', S), sh_join(['--kb str --embed ', S], E),
    str_rounds(E, D, embedded).

str_rounds(E, D, Where) :-
    atom_concat(D, '/strfile.pl', F),
    fixture(F, [ ':- set_prolog_flag(double_quotes, string).', 'st(1, "text").', 'st(2, f("a", ["b", c])).', 'st(3, "").',
                 'st(4, "say \\"hi\\" to\\nall").', 'st_rule(X) :- X = "in a body".',
                 ':- set_prolog_flag(double_quotes, codes).', 'st(5, "hi").', 'st(6, ''an atom'').', 'st(7, [0''h]).' ]),
    Kinds = 'findall(N-K, ( st(N, V), ( string(V) -> K = string(V) ; K = V ) ), L), st_rule(B), ( string(B) -> R = string ; R = B ), st(2, f(A, [C|_])), ( string(A), string(C) -> Q = strings ; Q = A-C ), writeq(answer(L,R,Q)), nl',
    sh_join(['--local run ', F, ' "', Kinds, '" 2>&1'], A0), answer_line(A0, T0),
    ( sub_atom(T0, _, _, _, '1-string("text")') -> R0 = yes ; R0 = T0 ),
    where(Where, 'a local run holds strings', L0),
    check(L0, R0, yes),
    sh_join([E, ' run ', F, ' "', Kinds, '" 2>&1'], A1), answer_line(A1, T1),
    where(Where, 'consulted into a knowledge base they are the same', L1),
    check(L1, T1, T0),
    sh_join([E, ' query "', Kinds, '" 2>&1'], A2), answer_line(A2, T2),
    where(Where, 'and a process that consulted nothing holds the same', L2),
    check(L2, T2, T0),
    sh_join([E, ' query "atom_string(hello, V), assertz(sta(V, [V, ''q''''q''])), retract(st(6, _))"'], W3), cocolog_out(W3, _),
    sh_join([E, ' query "sta(V, [W, A]), ( string(V), string(W), atom(A) -> R = kept ; R = V-W-A ), ',
             'findall(N, ( st(N, X), string(X) ), Ns), writeq(answer(R-Ns)), nl"'], A4),
    cocolog_answer(A4, G4),
    where(Where, 'one a goal asserts, and the rest of a predicate written again', L4),
    check(L4, G4, answer(kept-[1,3,4])),
    %% A ZERO CHARACTER IN ONE: a row is a C string on its way to the database
    %% and back, so the writer says the character by its code, "a\x0\b".
    %% Through 3.93.3 it was put as it is and ended the row: one such fact
    %% left every row of its predicate unread in the next process (`the row
    %% at ordinal 0 does not read as a clause')
    atom_concat(D, '/strzero.pl', Z),
    fixture(Z, [ ':- set_prolog_flag(double_quotes, string).', 'bin(1, "a\\0\\b").', 'bin(2, ok).' ]),
    sh_join([E, ' run ', Z, ' true'], W5), cocolog_out(W5, _),
    sh_join([E, ' query "string_codes(S, [0,1,0]), assertz(bin(3, f(S)))"'], W6), cocolog_out(W6, _),
    sh_join([E, ' query "catch(findall(N-Cs, ( bin(N, X), ( string(X) -> string_codes(X, Cs) ; X = f(S), string(S) -> string_codes(S, Cs) ; Cs = X ) ), L), error(L, _), true), write(answer(L)), nl"'], A7),
    cocolog_answer(A7, G7),
    where(Where, 'a zero character in one, and the facts beside it', L7),
    check(L7, G7, answer([1-[97,0,98],2-ok,3-[0,1,0]])).

%% the line of a run that begins `answer('
answer_line(Args, Line) :-
    cocolog_run(Args, Text, _),
    ( re_first_atom('answer\\([^\n]*\\)', Text, Line) -> true ; Line = Text ).

%% ABOLISH/1 TAKES THE PREDICATE OUT OF THE KNOWLEDGE BASE, ITS DECLARATION
%% WITH IT (3.36.0, swipl's): the clauses' rows and the `:- dynamic' row go,
%% so a second process's call of it raises existence_error, as the calling
%% process's does -- through 3.35.0 the declaration stayed and both calls
%% failed. The process that abolishes need not have known the predicate
%% dynamic: one that met its clauses first never read the row (the first
%% cut left it standing), nor a fresh store it makes after (run_isolated/2,
%% `coco_dynamic_known'). A library's clauses are never the program's to
%% take: abolish of member/2 takes the program's member/2, which is then
%% undefined in that process, as swipl's is (4.0.0), and the library's again
%% in the next.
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
             '( catch(ai(_), _, fail) -> true ; true ), abolish(ai/1), zigurat_commit, ',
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
             ' query "abolish(member/2), findall(X, lists:member(X, [p,q]), L), ',
             'catch(member(foo, [a]), error(R, _), true), write(answer(L-R)), nl"'], A4),
    cocolog_answer(A4, G4),
    check('abolish of member/2 takes the program''s, and the library''s own is untouched', G4,
          answer([p,q]-existence_error(procedure, member/2))),
    sh_join(['--kb abolished --embed ', S,
             ' query "findall(X, member(X, [p,q]), L), write(answer(L)), nl"'], A5),
    cocolog_answer(A5, G5),
    check('and it is out of the knowledge base: the next process''s is the library''s', G5, answer([p,q])),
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

%% WHETHER A PREDICATE IS THERE IS ASKED OF THE KNOWLEDGE BASE TOO (4.5.0):
%% through 4.4.0 a process that had not called a predicate yet was told that
%% there was none, and one that asked with predicate_property/2 read its own
%% file's old clauses: a file that defines a helper where there is none lost it
%% at every second run
asks_the_base(D) :-
    section('whether a predicate is there, asked by a process that has not read it'),
    atom_concat(D, '/abstore', S), sh_join(['--kb asks --embed ', S], E),
    ab_rounds(E, D, embedded),
    ( getenv('ZIGURAT_HOST', Host) -> true ; Host = '127.0.0.1' ),
    ( getenv('ZIGURAT_PORT', Port) -> true ; Port = 2160 ),
    cocolog(C),
    sh_join(['timeout 20 ', C, ' --host ', Host, ' --tcp ', Port, ' --timeout 10 --kb reconsult_asks list >/dev/null 2>&1'], Probe),
    (   sh_exit(Probe, 0)
    ->  sh_join(['--host ', Host, ' --tcp ', Port, ' --timeout 60 --kb reconsult_asks'], W),
        sh_join(['timeout 60 ', C, ' ', W, ' forget >/dev/null 2>&1'], Forget),
        sh_exit(Forget, _),
        ab_rounds(W, D, wire),
        sh_exit(Forget, _)
    ;   format("     (skipped: no Zigurat server at ~w:~w -- the wire half not run)~n", [Host, Port])
    ).

ab_rounds(E, D, Where) :-
    atom_concat(D, '/abprog.pl', P), atom_concat(D, '/abhelp.pl', H), atom_concat(D, '/abother.pl', O),
    fixture(P, [ ':- dynamic ab_dy/1.', 'ab_p(1).', 'ab_helper(2).', 'ab_dy(3).', ':- dynamic ab_dz/1.' ]),
    Says = 'findall(B, ( member(X, [ab_p/1, ab_helper/1, ab_dy/1, ab_dz/1, ab_nope/1]), ( current_predicate(X) -> B = yes ; B = no ) ), L), write(answer(L)), nl',
    sh_join([E, ' run ', P, ' "', Says, '"'], A1), cocolog_answer(A1, G1),
    mr_label(Where, 'the process that consulted', L1), check(L1, G1, answer([yes,yes,yes,yes,no])),
    sh_join([E, ' query "', Says, '"'], A2), cocolog_answer(A2, G2),
    mr_label(Where, 'and one that read nothing answers the same', L2), check(L2, G2, answer([yes,yes,yes,yes,no])),
    sh_join([E, ' query "findall(N/A, ( member(N, [ab_p, ab_dy, ab_nope]), current_predicate(N/A) ), L), findall(q, predicate_property(ab_dz(_), dynamic), Q), write(answer(L-Q)), nl"'], A3),
    cocolog_answer(A3, G3),
    mr_label(Where, 'by name alone, and a declaration\'s property', L3), check(L3, G3, answer([ab_p/1,ab_dy/1]-[q])),
    sh_join([E, ' query "catch(ab_helpr(1), E, print_message(error, E))" 2>&1'], A4), cocolog_run(A4, T4, _),
    ( sub_atom(T4, _, _, _, 'ab_helper/1') -> R4 = offered ; R4 = T4 ),
    mr_label(Where, 'a name near one that is there is offered', L4), check(L4, R4, offered),
    %% a file that gives a helper where there is none, run three times, and
    %% beside another that does the same
    fixture(H, [ ':- if(\\+ predicate_property(ab_h(_), defined)).', 'ab_h(mine).', ':- endif.', 'ab_hp(1).' ]),
    fixture(O, [ ':- if(\\+ current_predicate(ab_h/1)).', 'ab_h(other).', ':- endif.', 'ab_op(1).' ]),
    findall(G, ( member(F, [H, H, H, O, O, H]),
                 sh_join([E, ' run ', F, ' "findall(X, catch(ab_h(X), _, fail), L), write(answer(L)), nl"'], A5),
                 cocolog_answer(A5, G) ), Gs),
    mr_label(Where, 'a file that gives a helper where there is none gives it at every run', L5),
    check(L5, Gs, [answer([mine]),answer([mine]),answer([mine]),answer([mine]),answer([mine]),answer([mine])]).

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

%% ---- the libraries a program's files load (5.4.0) -------------------------------------------
%%
%% A file consulted into a knowledge base leaves its clauses there and nothing of the libraries
%% it loads, which each process reads for itself. The knowledge base says which they are, and a
%% process reads them at its first call that nothing defines: through 5.3.1 that call was an
%% unknown procedure, whose cure was a use_module/1 in the goal.
used(D) :-
    section('the libraries that a program''s files load, in the next process'),
    sh_join(['--embed ', D, '/used'], E),
    used_rounds(E, D, embedded),
    %% and with the knowledge base wherever it goes
    cocolog(C),
    sh_join([C, ' ', E, ' dump ', D, '/used.dump > /dev/null 2>&1 && ', C, ' --embed ', D, '/used2 restore ', D, '/used.dump > /dev/null 2>&1'], Carry),
    sh_exit(Carry, _),
    sh_join(['--embed ', D, '/used2'], E2),
    used_answer(E2, 'jp(T)', 'T', G), check('a dump restored: the same', G, answer([1,2])),
    used_roads(D), used_modules(D).

%% every way a file may load one, autoload/1,2 among them, which read nothing before a call does
used_roads(D) :-
    forall(( nth1(N, [ 'use_module(library(json), [json_parse/2])', 'use_module(user:library(json))', 'use_module(library(''json.pl''))',
                       'ensure_loaded([library(json)])', 'load_files(library(json), [])', 'load_files(library(json), [if(not_loaded)])',
                       'consult(library(json))', '[library(json)]', 'autoload(library(json))', 'autoload(library(json), [json_parse/2])',
                       'initialization(use_module(library(json)))', '(true, use_module(library(json)))' ], R) ),
           used_road(D, N, R)).

used_road(D, N, R) :-
    atomic_list_concat([D, '/road', N, '.pl'], F), sh_join([':- ', R, '.'], L),
    fixture(F, [ L, 'jp(T) :- json_parse(''[1, 2]'', T).' ]),
    atomic_list_concat(['--embed ', D, '/road', N], E),
    sh_join([E, ' run ', F, ' true'], W), cocolog_out(W, Said), used_answer(E, 'jp(T)', 'T', G), check(R, Said-G, []-answer([1,2])).

%% a module file of the program's own is read from where it was, one that it autoloads too; a file
%% consulted is in the knowledge base and is read by nobody again
used_modules(D) :-
    sh_join(['mkdir -p ', D, '/um'], Mk), sh_exit(Mk, _),
    atom_concat(D, '/um/helper.pl', H),
    fixture(H, [':- module(helper, [help/1]).', ':- write(user_error, reading_helper), nl(user_error).', 'help(helped).']),
    atom_concat(D, '/um/lazy.pl', Z), fixture(Z, [':- module(lazy, [lazy/1]).', 'lazy(read).']),
    atom_concat(D, '/um/plain.pl', P), fixture(P, [':- write(user_error, reading_plain), nl(user_error).', 'plain(1).']),
    atom_concat(D, '/um/main.pl', M),
    fixture(M, [ ':- use_module(helper).', ':- autoload(lazy).', ':- consult(plain).',
                 'go(X, Y, Z) :- plain(Z), help(X), lazy(Y).', 'far(X) :- plain(X).' ]),
    sh_join(['--embed ', D, '/umkb'], E),
    sh_join([E, ' run ', M, ' true'], W), cocolog_out(W, _),
    sh_join([E, ' query "go(X, Y, Z), write(answer(X-Y-Z)), nl" 2>&1 | grep -v "^ \\|answer(s)"'], Q1), cocolog_out(Q1, C1), atom_codes(O1, C1),
    check('a program''s own module file, where a call wants it', O1, 'reading_helper\nanswer(helped-read-1)\n'),
    sh_join([E, ' query "far(X), write(answer(X)), nl" 2>&1 | grep -v "^ \\|answer(s)"'], Q2), cocolog_out(Q2, C2), atom_codes(O2, C2),
    check('...and not before', O2, 'answer(1)\n'),
    %% ...one that somebody consults as well is in the knowledge base, and is not read beside it
    sh_join(['--embed ', D, '/umkb2'], E2),
    sh_join([E2, ' run ', M, ' true'], W2), cocolog_out(W2, _), sh_join([E2, ' run ', H, ' true'], W3), cocolog_out(W3, _),
    used_answer(E2, 'lazy(_), findall(X, help(X), L)', 'L', G2), check('one that is consulted as well answers once', G2, answer([helped])),
    sh_join(['rm ', H], Rm), sh_exit(Rm, _),
    used_answer(E, 'catch(go(_, _, _), error(Er, _), true)', 'Er', G3),
    check('a file that has gone: the call''s own error', G3, answer(existence_error(procedure, help/1))).

used_rounds(E, D, Says) :-
    atom_concat(D, '/used.pl', F),
    fixture(F, [ ':- use_module(library(json)).', ':- use_module(library(lists)).', ':- use_module([library(text)]).',
                 'jp(T) :- json_parse(''[1, 2]'', T).', 'first(A) :- re_first("b+", "abbc", M), atom_codes(A, M).',
                 'none :- nothing_defines_this(1).' ]),
    sh_join([E, ' run ', F, ' true'], W), cocolog_out(W, _),
    used_answer(E, 'jp(T)', 'T', G1), sh_join([Says, ': one of clauses'], S1), check(S1, G1, answer([1,2])),
    used_answer(E, 'first(A)', 'A', G2), sh_join([Says, ': one that is an object, named in a list'], S2), check(S2, G2, answer(bb)),
    used_answer(E, 'catch(none, error(Er, _), true), jp(T), first(A)', 'Er-T-A', G3), sh_join([Says, ': what nothing defines is unknown still'], S3),
    check(S3, G3, answer(existence_error(procedure, nothing_defines_this/1)-[1,2]-bb)),
    used_answer(E, 'findall(N/A, ( current_predicate(N/A), member(N, [jp, first, none]) ), L0), msort(L0, L), findall(N, ( current_predicate(N/0), sub_atom(N, _, _, _, use) ), U)', 'L-U', G4),
    sh_join([Says, ': no predicate of the program''s'], S4), check(S4, G4, answer([first/1,jp/1,none/0]-[])),
    %% the names are of what the files load, not of what a process has as it starts
    sh_join([E, ' list 2>&1 | grep -c "use:" || true'], L), cocolog(C), shl_atom([C, ' ', L], N), sh_join([Says, ': nor in `cocolog list'''], S5), check(S5, N, '0').

used_answer(E, Goal, Var, Got) :-
    sh_join([E, ' query "', Goal, ', write(answer(', Var, ')), nl"'], Q), cocolog_answer(Q, Got).

%% over HTTP the names come with the first answer
used_over_http(_, _, Host) :-
    ( getenv('ZEYTUN_PORT', Z) -> true ; Z = 2190 ),
    sh_join(['curl -s -o /dev/null -m 10 --noproxy ''*'' http://', Host, ':', Z, '/cocolog/kb.zt?kb=reconsult_own'], Probe),
    (   sh_exit(Probe, 0)
    ->  sh_join(['--host ', Host, ' --http ', Z, ' --timeout 60 --kb reconsult_own'], H),
        used_answer(H, 'jp(T), first(A)', 'T-A', G), check('http: both', G, answer([1,2]-bb))
    ;   format("     (skipped: no Zeytun at ~w:~w, or no curl)~n", [Host, Z])
    ).

%% the program's own names, what a file drops and the strings, over the wire
own_over_the_wire(D) :-
    section('own names, dropped predicates and strings over the wire, when a server answers'),
    ( getenv('ZIGURAT_HOST', Host) -> true ; Host = '127.0.0.1' ),
    ( getenv('ZIGURAT_PORT', Port) -> true ; Port = 2160 ),
    cocolog(C),
    sh_join(['timeout 20 ', C, ' --host ', Host, ' --tcp ', Port, ' --timeout 10 --kb reconsult_own list >/dev/null 2>&1'], Probe),
    (   sh_exit(Probe, 0)
    ->  sh_join(['--host ', Host, ' --tcp ', Port, ' --timeout 60 --kb reconsult_own'], E),
        sh_join(['timeout 60 ', C, ' ', E, ' forget >/dev/null 2>&1'], Forget),
        sh_exit(Forget, _), own_over_http(E, D, Host),
        sh_exit(Forget, _), own_rounds(E, D, wire),
        sh_exit(Forget, _), drop_rounds(E, D, wire),
        sh_exit(Forget, _), str_rounds(E, D, wire),
        sh_exit(Forget, _), used_rounds(E, D, wire), used_over_http(E, D, Host),
        sh_exit(Forget, _)
    ;   format("     (skipped: no Zigurat server at ~w:~w -- the wire half not run)~n", [Host, Port])
    ).

%% AND OVER HTTP, where a process asks a predicate at a time: the names
%% come with the first answer (`/cocolog/kb.zt''s O lines), before any
%% clause of a library's has run, whatever was asked for first -- a
%% library's predicate, one of the names, or the program's -- and a store
%% the process makes after its first is given them. The first cut learned a
%% name where its rows were read, and permutation/2 over HTTP failed.
own_over_http(E, D, Host) :-
    ( getenv('ZEYTUN_PORT', Z) -> true ; Z = 2190 ),
    sh_join(['curl -s -o /dev/null -m 10 --noproxy ''*'' http://', Host, ':', Z, '/cocolog/kb.zt?kb=reconsult_own'], Probe),
    (   sh_exit(Probe, 0)
    ->  atom_concat(D, '/ownhttp.pl', F),
        fixture(F, [ 'append(own, own, own).', 'last(own, own).', 'select(own, own, own).', 'other(1).' ]),
        sh_join([E, ' run ', F, ' true'], W0), cocolog_out(W0, _),
        sh_join(['curl -s -m 10 --noproxy ''*'' ''http://', Host, ':', Z, '/cocolog/kb.zt?kb=reconsult_own&name=other'' | grep -c ''^O '''], Page),
        shell(Page, Names, _),
        check('http: the page says the three names (make schema compiles the pages)', Names, '3'),
        sh_join(['--host ', Host, ' --http ', Z, ' --timeout 60 --kb reconsult_own query "'], H),
        Rest = 'findall(X, append(X,_,_), A), findall(X, last(X,_), B), findall(X, select(X,_,_), C), findall(X, lists:last([1,2],X), Q), write(answer([A,B,C,Q])), nl"',
        Want = answer([[own],[own],[own],[2]]),
        sh_join([H, 'findall(P, permutation([1,2],P), Ps), Ps == [[1,2],[2,1]], ', Rest], A1), cocolog_answer(A1, G1),
        check('http: a library''s predicate first', G1, Want),
        sh_join([H, 'lists:select(a,[a,b],S), S == [b], ', Rest], A5), cocolog_answer(A5, G5),
        check('http: a library''s own first, by its module', G5, Want),
        sh_join([H, Rest], A2), cocolog_answer(A2, G2),
        check('http: one of the names first', G2, Want),
        sh_join([H, 'other(_), last(own,own), ', Rest], A3), cocolog_answer(A3, G3),
        check('http: the program''s first', G3, Want),
        sh_join([H, 'use_module(library(thread)), other(_), run_isolated(( findall(P, permutation([1,2],P), [_,_]), last(own,own), append(own,own,own), \\+ append([],_,_) ), St), write(answer(St)), nl"'], A4),
        cocolog_answer(A4, G4),
        check('http: a store run_isolated/2 makes', G4, answer(true)),
        sh_join(['--host ', Host, ' --http ', Z, ' --timeout 60 --kb reconsult_own'], Q),
        own_many(E, Q, http)
    ;   format("     (skipped: no Zeytun at ~w:~w, or no curl -- own names over HTTP not run)~n", [Host, Z])
    ).

wire(Host, Port, F, Goal, Got) :-
    sh_join(['--host ', Host, ' --tcp ', Port, ' --timeout 60 --kb reconsult_case run ', F, ' "', Goal, '"'], Args),
    cocolog_answer(Args, Got).
