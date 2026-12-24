%% What cocolog RAISES, and what it no longer loses on the way.
%%
%% Four defects, all of the same shape: the interpreter knew something had
%% gone wrong and the program could not find out. Each is checked here in
%% the arrangement that showed it, because three of the four are invisible
%% under `--local' -- there is nothing behind the clauses to refuse them.
%%
%%     cocolog -s test/errors.pl        from the checkout root
%%
%% * A `catch/3' WHOSE GOAL SUCCEEDED went on catching. The frame was
%%   pushed and never taken down, so a `throw/1' AFTER the catch ran that
%%   catch's recovery and carried on from after it -- and the outer catch,
%%   the one the program wrote for exactly that ball, never heard. Found in
%%   cicili-lang, which worked around it by wrapping every catch in
%%   `once/1'. The fix is a marker goal after the catch's own goal and a
%%   retry frame above the goal's alternatives; see COCO_CH_CATCH_RETRY in
%%   lib/solve.cicili.
%%
%% * A `throw/1' INSIDE findall/3, forall/2 or aggregate_all/3 escaped the
%%   catch around it. Those three run the goal on a sub-engine with a
%%   choice stack of its own, so the ball found no catch frame there and
%%   came back as an error every caller turned into "end the query".
%%
%% * `atomic_list_concat/2,3' had an 8 KB output buffer and FAILED, with no
%%   error term at all, once the join outran it -- and its error path read
%%   the culprit out of an array it had already freed, so an unbound
%%   element named the wrong term or crashed outright. `atom_chars/2' and
%%   `number_chars/2' did the same, joining a list, until 1.11.8: an element
%%   that was not one character took the process down, and a list of 4096
%%   characters or more failed.
%%
%% * A CLAUSE TOO LONG FOR A ROW took every other clause of the transaction
%%   with it. Zigurat fits a row in one page and throws `allocation
%%   overflow' at COMMIT, by which time the process had already asserted
%%   everything else and answered about it. It is refused on the way in
%%   now, one clause at a time and named.
%%
%% * A GLOBAL READ AGAINST THE WRONG STORE, which is the fifth and the one
%%   that did not raise at all. `nb_setval/2' keeps a name and a store CELL,
%%   and the table was file-scope -- shared by every engine in the process --
%%   so a cell written under one store was read against another.
%%   `run_isolated/2' builds a fresh store, so a global set outside it and
%%   read inside indexed a store that had never heard of that cell: garbage
%%   when the index landed in range, SIGSEGV when it did not. Reported from a
%%   running game as an intermittent crash. The table is three members of
%%   `coco_store' now (1.2.8), so a global belongs to the store its cell does.
%%
%% * A LIST CELL KNOWN BY ITS NAME ALONE. `=..' took any cell named `.' for
%%   a list cell, so the tail of a '.'/1 was read from past its end and the
%%   walk never ended (1.9.1 reached 13 GB). Every list walk tests the
%%   functor's id since 1.9.2.

:- use_module('test/prelude.pl').

main :-
    catch_frame,
    all_solutions_throw,
    unbound_goal,
    join_and_split,
    chars_to_text,
    clause_too_long,
    globals_belong_to_a_store,
    with_output_to_fails,
    list_cell_is_dot_2,
    data_under_a_builtin_name,
    memory_refused,
    load_short,
    load_refused,
    list_refused,
    death_refused,
    note_refused,
    sources_refused,
    read_that_failed,
    mixed_rows,
    recursive_message,
    near_names,
    near_foreign,
    near_by_hand,
    text_read_here,
    text_read_own,
    no_rule_said,
    qualified_guard_said,
    det_said,
    stack_limit_said,
    shared_halves,
    portray_stops,
    file_no_ceiling,
    shell_signalled,
    checks_done.

%% ---- a shell/2 child a signal ended (3.70.0) --------------------------------
%%
%% swipl 9.0.4's shell/2 answers 1 for it and says on stderr that the
%% predicate `did not clear exception', the error it raised and lost; its
%% later releases raise it (pl-sys.c asks PL_exception(0) after System()),
%% and so does cocolog: error(shell(signal(N), Command), context(shell/2,
%% _)), said in messages.pl's sentence by print_message/2 and uncaught alike
%% (COMPAT.md). test/files/system_flags.pl holds the rest of shell/1,2 to
%% swipl.
shell_signalled :-
    section('a shell/2 child a signal ended raises, in swipl''s sentence'),
    % cocolint: C2 -- the ball is shell/2's own, whose context names it as swipl's
    written(catch(( shell('kill -9 $$', _), R1 = none ), error(F1, context(C1, _)), R1 = F1-C1),
            R1, G1),
    check('error(shell(signal(9), Command), context(shell/2, _))', G1,
          'shell(signal(9),kill -9 $$)-shell/2'),
    written(catch(( shell('kill -15 $$', S2), R2 = S2 ), error(shell(signal(N2), _), _), R2 = sig(N2)),
            R2, G2),
    check('a child SIGTERM ended is signal 15', G2, 'sig(15)'),
    scratch(D),
    atom_concat(D, '/said.pl', F),
    fixture(F, [ 'main :- catch(shell(''kill -9 $$''), E, print_message(error, E)), shell(''kill -9 $$'').' ]),
    cocolog(C),
    sh_join([C, ' --no-backtrace --local -s ', F, ' 2>&1'], Cmd),
    shell(Cmd, Out, Rc),
    check('the program ends with the uncaught error', Rc, 2),
    has('print_message/2 says swipl''s sentence',
        'ERROR: shell/2: Caught signal 9 on `kill -9 $$''\n', Out),
    has('and the uncaught error the same, the -s main line''s',
        'ERROR: -s main: shell/2: Caught signal 9 on `kill -9 $$''', Out),
    shl(['rm -rf ', D]).

%% ---- where a text would not read, uncaught (3.10.0) -------------------------
%%
%% An error(syntax_error(Id), string(Raw, Pos)) nothing caught is said as
%% swipl's -g main says it: the sentence, then the text before Pos, `** here
%% **' and the rest, the prefix before each line (messages.pl's
%% syntax_error_string//2; print_message/2's, which test/files/syntax_text.pl
%% holds to swipl, is library(print_message)'s and not this printer). Through
%% 3.9.0 the ball had no string(...) to say.
text_read_here :-
    section('a text that would not read is said with its ** here ** lines, uncaught'),
    scratch(D),
    atom_concat(D, '/here.pl', F),
    fixture(F, [ 'main :- term_to_atom(_, ''f(a b)'').' ]),
    cocolog(C),
    sh_join([C, ' --no-backtrace --local -s ', F, ' 2>&1'], Cmd),
    shell(Cmd, Out, Rc),
    check('the program ends with the uncaught error', Rc, 2),
    has('the sentence, the text before, ** here ** and the rest',
        'Syntax error: Operator expected\nERROR: f(a\nERROR: ** here **\nERROR:  b) . ', Out),
    here_said(D, 'punct.pl', 'a,',
              'an id with arguments is said with its characters',
              'Syntax error: Unexpected `,\' before `.\'\nERROR: a,\nERROR: ** here **\nERROR:  . '),
    here_said(D, 'chars.pl', 'f(''é'' b)',
              'the place is counted in characters',
              'Syntax error: Operator expected\nERROR: f(\'é\'\nERROR: ** here **\nERROR:  b) . '),
    shl(['rm -rf ', D]).

%% What test/files/syntax_text.pl leaves out because swipl answers it
%% otherwise (COMPAT.md), held to cocolog's answer: an integer past 64
%% bits, which swipl makes a bignum of, and a raw read's text quoted from
%% a letter past ASCII, which swipl quotes as its first byte. A letter past
%% ASCII before digits continues a name, so its quote opens a quoted item.
text_read_own :-
    section('a text that would not read where swipl answers otherwise'),
    own_read('99999999999999999999', R1),
    check('an integer past 64 bits is integer_overflow', R1,
          integer_overflow-"99999999999999999999 . "-0),
    own_read('á "b', R2),
    check('the raw read quotes a first letter past ASCII whole', R2,
          end_of_file_in_quoted('"')-"á"-0),
    own_read('é16\'a', R3),
    check('a letter past ASCII before 16\' makes no radix of it', R3,
          end_of_file_in_quoted('\'')-"é"-0),
    %% a prefix operator's atom too high for an infix operator is swipl's
    %% operator_expected, no clash -- and since 3.62.0 at swipl's place, the
    %% term after the infix operator, whose name is the prefix operator's
    %% operand (through 3.61.0 a token sooner; test/files/op_reduce.pl holds
    %% both balls to swipl)
    own_read('\\+ = a', Id4-_-Pos4),
    check('a prefix operator\'s atom before = is no clash', Id4-Pos4, operator_expected-4),
    own_read('dynamic ; a', Id5-_-Pos5),
    check('dynamic before ; is no clash either', Id5-Pos5, operator_expected-9).

%% the ball's id, its raw text's codes and its place
own_read(Text, Id-Codes-Pos) :-
    catch(term_to_atom(_, Text), error(syntax_error(Id), string(S, Pos)), true),
    string_codes(S, Codes).

%% swipl's -g main says each of these so (9.0.4, LANG=C.UTF-8)
here_said(D, Name, Text, What, Want) :-
    atomic_list_concat([D, '/', Name], F),
    format(atom(Line), 'main :- term_to_atom(_, ~q).', [Text]),
    fixture(F, [Line]),
    cocolog(C),
    sh_join([C, ' --no-backtrace --local -s ', F, ' 2>&1'], Cmd),
    shell(Cmd, Out, _),
    has(What, Want, Out).

%% ---- what an unknown procedure's name is near (3.3.0) -----------------------
%%
%% `However, there are definitions for:' and a line each, swipl's: what
%% test/files/dwim.pl holds to swipl's text cannot be held there. The report
%% of a goal at the top and of an initialization(G, main) goal put the
%% prefix before each line (`coco_say_lines'; swipl's -g main is the
%% comparison, and the files case runs main under catch/3); a list of fifty
%% names is printed whole, where the reports' buffers held 512 bytes; and a
%% name of swipl's system is offered only where cocolog defines it --
%% write/2 and its kin are library(stream)'s, never the engine's -- and
%% the program's after it: this one's own are the prelude's (written/3).
near_names :-
    section('an unknown procedure names what is near its name'),
    scratch(D),
    cocolog(C),
    atom_concat(D, '/near.pl', F1),
    fixture(F1, [ 'foo(1).', 'foo(1, 2).', 'main :- fooo(x).' ]),
    sh_join([C, ' --local --no-backtrace run ', F1, ' main 2>&1'], Cmd1),
    shell(Cmd1, Out1, Rc1),
    check('a goal at the top that raised ends 2', Rc1, 2),
    check('its report puts the prefix before each line, as swipl''s -g main', Out1,
          'ERROR: -g main: catch/3: Unknown procedure: fooo/1\nERROR:   However, there are definitions for:\nERROR:         foo/1\nERROR:         foo/2'),
    atom_concat(D, '/near_main.pl', F2),
    fixture(F2, [ 'foo(1).', ':- initialization(fooo(z), main).' ]),
    sh_join([C, ' --local --no-backtrace run ', F2, ' true 2>&1'], Cmd2),
    shell(Cmd2, Out2, _),
    atomic_list_concat(['ERROR: ', F2, ':2: user:fooo(z) catch/3: Unknown procedure: fooo/1\nERROR:   However, there are definitions for:\nERROR:         foo/1'], Want2),
    check('so does an initialization(G, main) goal''s', Out2, Want2),
    findall(L, ( member(Ch, [a,b,c,d,e,f,g,h,i,j,k,l,m,n,p,q,r,s,t,u,v,w,x,y,z]),
                 atom_concat(foo, Ch, N),
                 member(L, [N-'(1).', N-'(1, 2).']) ), Ps),
    findall(Line, ( member(N-T, Ps), atom_concat(N, T, Line) ), Lines),
    atom_concat(D, '/near_many.pl', F3),
    append(Lines, [ ':- fooo(x).', 'main :- fooo(x).' ], Lines3),
    fixture(F3, Lines3),
    sh_join([C, ' --local --no-backtrace run ', F3, ' main 2>&1'], Cmd3),
    shell(Cmd3, Out3, _),
    has('fifty names in a directive''s report, the last one too', 'ERROR:            fooz/2\nWarning:', Out3),
    has('...and at the top', 'ERROR:         fooa/2\nERROR:         foob/2\n', Out3),
    (   sub_atom(Out3, B3, _, 0, 'ERROR:         fooz/2'), B3 > 0 -> T3 = whole ; T3 = cut ),
    check('...the last one too', T3, whole),
    atom_concat(D, '/near_script.pl', F4),
    append(Lines, [ ':- fooo(x).', 'main.' ], Lines4),
    fixture(F4, Lines4),
    sh_join([C, ' --no-backtrace -s ', F4, ' 2>&1'], Cmd4),
    shell(Cmd4, Out4, _),
    has('...and a module''s load, -s FILE''s, reports them whole', 'ERROR:            fooz/2\nWarning:', Out4),
    atom_concat(D, '/near_load.pl', F5),
    append(Lines, [ ':- fooo(x).' ], Lines5),
    fixture(F5, Lines5),
    sh_join([C, ' --local --no-backtrace consult ', F5, ' 2>&1'], Cmd5),
    shell(Cmd5, Out5, _),
    has('...and cocolog consult''s', 'ERROR:            fooz/2\nWarning:', Out5),
    atom_concat(D, '/near_goal.pl', F6),
    atomic_list_concat(['main :- consult(''', F5, ''').'], Main6),
    fixture(F6, [ Main6 ]),
    sh_join([C, ' --local --no-backtrace run ', F6, ' main 2>&1'], Cmd6),
    shell(Cmd6, Out6, _),
    has('...and consult/1''s, as a goal', 'ERROR:            fooz/2\nWarning:', Out6),
    atom_concat(D, '/near_again.pl', F7),
    atomic_list_concat([':- use_module(''', F5, ''').'], Use7),
    fixture(F7, [ Use7, Main6 ]),
    sh_join([C, ' --no-backtrace -s ', F7, ' 2>&1'], Cmd7),
    shell(Cmd7, Out7, _),
    atomic_list_concat(Parts7, 'ERROR:            fooz/2\nWarning:', Out7),
    length(Parts7, N7),
    check('...and the read again of a file loaded as a module, both whole', N7, 3),
    %% a hundred and fifty names, past the 1600 bytes this report went
    %% through
    findall(L8, ( member(Ch8, [a,b,c,d,e,f,g,h,i,j,k,l,m,n,p,q,r,s,t,u,v,w,x,y,z]),
                  atom_concat(foo, Ch8, N8),
                  member(A8, ['(1).', '(1, 2).', '(1, 2, 3).', '(1, 2, 3, 4).',
                              '(1, 2, 3, 4, 5).', '(1, 2, 3, 4, 5, 6).']),
                  atom_concat(N8, A8, L8) ), Many8),
    atom_concat(D, '/near_init.pl', F8),
    append(Many8, [ ':- initialization(fooo(z), main).' ], Lines8),
    fixture(F8, Lines8),
    sh_join([C, ' --local --no-backtrace run ', F8, ' true 2>&1'], Cmd8),
    shell(Cmd8, Out8, _),
    (   sub_atom(Out8, B8, _, 0, '\nERROR:         fooz/6'), B8 > 0 -> T8 = whole ; T8 = cut ),
    check('...and a hundred and fifty in an initialization(G, main) goal''s', T8, whole),
    answer('$dwim_predicates'(writen, P4), P4, G4),
    check('a name of swipl''s system is offered where cocolog defines it, and only there',
          G4, [write/1, writeln/1, writeq/1, written/3]),
    answer('$dwim_predicates'(written(a, b, c), P9), P9, G9),
    check('a compound is a goal, and its own predicate is asked first', G9, [written/3]),
    yes_no('$dwim_predicates'(3, _), Y5),
    check('a name that is neither has none', Y5, no),
    shl(['rm -rf ', D]).

%% ---- what a loaded object defines is near too (3.89.0) ----------------------
%%
%% A `.so' module says the names it defines (`coco_library_names': its C
%% rows and its Coco half's heads), and once the program imported it they
%% are near an unknown procedure's name, among the program's, as a
%% library's export is (3.88.0); before the import none is. The toplevel
%% takes such a name for one that is defined, and corrects nothing. A
%% child, so that library(tcp) is no import of this process's.
near_foreign :-
    section('an unknown procedure names what a loaded object defines'),
    scratch(D),
    cocolog(C),
    atom_concat(D, '/near_so.pl', F1),
    fixture(F1, [ 'main :- t(tcp_lisen(a, b)), use_module(library(tcp)), t(tcp_lisen(a, b)),',
                  '    t(tcp_red_all(a, b)), ''$dwim_predicates''(tcp_conect(a, b), P),',
                  '    format(user_error, ''~w~n'', [P]).',
                  't(G) :- catch(G, E, true), ( var(E) -> true ; print_message(error, E) ).' ]),
    sh_join([C, ' --local --no-backtrace run ', F1, ' main 2>&1'], Cmd1),
    shell(Cmd1, Out1, Rc1),
    check('the program ends', Rc1, 0),
    has('before the import nothing is near',
        'ERROR: catch/3: Unknown procedure: tcp_lisen/2\nERROR: catch/3: Unknown procedure: tcp_lisen/2\n',
        Out1),
    has('after it a C row is',
        'tcp_lisen/2\nERROR:   However, there are definitions for:\nERROR:         tcp_listen/2\n', Out1),
    has('and a head of its Coco half',
        'tcp_red_all/2\nERROR:   However, there are definitions for:\nERROR:         tcp_read_all/2\n', Out1),
    has('each arity, in order', '[tcp_connect/2,tcp_connect/3]', Out1),
    sh_join(['printf ''use_module(library(tcp)).\\ntcp_sockets(X).\\n'' | ', C,
             ' --local --no-backtrace 2>&1'], Cmd2),
    shell(Cmd2, Out2, _),
    has('the toplevel runs a C row of it as it stands', 'X = [].', Out2),
    (   sub_atom(Out2, _, _, _, 'Correct to') -> T2 = asked ; T2 = none ),
    check('...asking no correction', T2, none),
    shl(['rm -rf ', D]).

%% ---- and so does a module whose entry is written by hand (3.91.1) -----------
%%
%% torch, tensorflow, opencv and bigint register themselves by a hand-written
%% `coco_library_entry', and through 3.91.0 said no names: once imported,
%% their predicates were never near. Each now says them, from the table its
%% dispatcher is made of (`coco-emit-dispatch-cond', `coco-library-names' in
%% lib/sdk.cicili). bigint is the one of the four a plain install builds; the
%% other three are held by their transpiled source alone.
near_by_hand :-
    section('an unknown procedure names what a hand-written module defines'),
    (   exists_file('library/bigint.so')
    ->  near_by_hand_bigint
    ;   format("     (skipped: no library/bigint.so -- sh modules/bigint/build.sh)~n", [])
    ).

near_by_hand_bigint :-
    scratch(D),
    cocolog(C),
    atom_concat(D, '/near_bi.pl', F1),
    fixture(F1, [ 'main :- t(bigint_ad(1, 2, _)), use_module(library(bigint)), t(bigint_ad(1, 2, _)),',
                  '    bigint_mod_pow(4, 13, 497, R), format(user_error, ''~w~n'', [R]),',
                  '    ''$dwim_predicates''(bigint_in(a, b), P), format(user_error, ''~w~n'', [P]).',
                  't(G) :- catch(G, E, true), ( var(E) -> true ; print_message(error, E) ).' ]),
    sh_join([C, ' --local --no-backtrace run ', F1, ' main 2>&1'], Cmd1),
    shell(Cmd1, Out1, Rc1),
    check('the program ends', Rc1, 0),
    has('before the import nothing is near',
        'ERROR: catch/3: Unknown procedure: bigint_ad/3\nERROR: catch/3: Unknown procedure: bigint_ad/3\n',
        Out1),
    has('after it a row of the table is',
        'bigint_ad/3\nERROR:   However, there are definitions for:\nERROR:         bigint_add/3\n', Out1),
    has('the table still answers', '445\n', Out1),
    has('each name of the arity, in the table\'s order', '[bigint_int/2]', Out1),
    shl(['rm -rf ', D]).

%% ---- a message printed while it is printed (2.16.0) -------------------------
%%
%% A message_hook/3 that prints its own term would print for ever: swipl's
%% print_message/2 keeps the messages in print and says one that comes round
%% again is recursive, once, and goes on -- `Recursive warning message: T',
%% then a backtrace of twenty frames, which is swipl's own and not compared
%% here. A child under a CPU ceiling, because without the guard the hook
%% calls itself until the process is killed; and the silent kind says
%% nothing, as swipl's. The hook's second term is another message, which
%% prints.
recursive_message :-
    section('a message printed while it is printed is said once'),
    scratch(D),
    atom_concat(D, '/rec.pl', F),
    fixture(F, [ ':- multifile user:message_hook/3.',
                 ':- dynamic user:message_hook/3.',
                 'user:message_hook(rec_msg(X), K, _) :- print_message(K, rec_msg(X)), print_message(K, other_msg(X)).',
                 'main :- print_message(warning, rec_msg(1)), print_message(silent, rec_msg(2)), write(done), nl.' ]),
    cocolog(C),
    sh_join(['ulimit -t 5; ', C, ' --local run ', F, ' main 2>&1'], Cmd),
    shell(Cmd, Out, Rc, 30000),
    check('the program ends', Rc, 0),
    has('the message that came round again is said to be recursive', 'Recursive warning message: rec_msg(1)\n', Out),
    has('...and the hook goes on: its other message prints', 'Warning: Unknown message: other_msg(1)\n', Out),
    (   sub_atom(Out, _, _, _, 'Recursive silent') -> S = yes ; S = no ),
    check('a silent one says nothing', S, no),
    has('and the program after it runs', 'other_msg(1)\ndone', Out),
    shl(['rm -rf ', D]).

%% ---- a read of the knowledge base that failed (2.11.1) ----------------------
%%
%% A READ IS ALL OF THE PREDICATE OR NONE, AND ONE THAT FAILED RAISES. Through
%% 2.11.0 the store marked a predicate read before it asked the backend, kept
%% what the read had put in, and nobody looked at the answer: a row this
%% binary could not read was passed over, the predicate answered with the
%% rest, and the next write rewrote it whole from that copy -- the row was gone
%% from the database (an outside review's finding; test/zigurat-lib.pl counts
%% the rows on a server). The row here is one no clause is ever written as,
%% `p(' at ordinal 1000, put in through the procedure the store's own writes
%% use. Every way a program reaches p/1 raises
%% error(resource_error(knowledge_base), context(p/1, Why)) -- a call as a
%% term, a call from a clause's body, the builtins that read a predicate
%% -- and so does a call of p/1 declared dynamic, which an empty predicate's
%% failure would hide, and of p/1 with a clause of the file's own, which
%% would answer that clause alone; a second call asks again rather than
%% remembering the failure; and a write refuses before it touches the
%% predicate. A process each, because the row has to be in the store before
%% anything reads it.
read_that_failed :-
    section('a read of the knowledge base that failed raises, and writes nothing'),
    scratch(D),
    atom_concat(D, '/KB', KB),
    atom_concat(D, '/write.pl', W),
    fixture(W, ['main :- assertz(p(1)), assertz(p(2)), assertz(p(3)).']),
    atom_concat(D, '/plant.pl', P),
    fixture(P, ['main :- zigurat_call(\'cocolog::assert_clause\', [main, p, int(1), 1000, text(\'p(\')]).']),
    Try = 'try(G) :- catch((G, B = none), error(F, C), B = error(F, C)), print(B), nl.',
    atom_concat(D, '/read.pl', R),
    fixture(R, [Try, 'q(X) :- p(X).',
                'main :- try(findall(X, p(X), _)), try(findall(X, p(X), _)), try(q(_)),',
                '        try(assertz(p(4))), try(retract(p(1))), try(clause(p(_), _)),',
                '        try(predicate_property(p(_), _)), try(abolish(p/1)), try(listing(p/1)).']),
    atom_concat(D, '/dyn.pl', Dy),
    fixture(Dy, [':- dynamic p/1.', Try, 'q(X) :- p(X).', 'main :- try(p(_)), try(q(_)).']),
    atom_concat(D, '/own.pl', O),
    fixture(O, ['p(0).', Try, 'q(X) :- p(X).', 'main :- try(p(_)), try(q(_)).']),
    atom_concat(D, '/uncaught.pl', U),
    fixture(U, ['main :- p(X), write(X), nl.']),
    atomic_list_concat(['--embed ', KB, ' -s ', W, ' 2>&1'], A1),
    cocolog_run(A1, _, X1),
    check('three clauses go in', X1, 0),
    atomic_list_concat(['--embed ', KB, ' -s ', P, ' 2>&1'], A2),
    cocolog_run(A2, _, X2),
    check('and a row no clause reads as goes in beside them', X2, 0),
    atomic_list_concat(['--embed ', KB, ' -s ', R, ' 2>&1'], A3),
    cocolog_run(A3, T3, _),
    Ball = 'error(resource_error(knowledge_base),context(p/1,\'the row at ordinal 1000 does not read as a clause\'))',
    atomic_list_concat([Ball, Ball, Ball, Ball, Ball, Ball, Ball, Ball, Ball], '\n', Nine),
    check('a call, a second call, a call from a body, assertz, retract, clause/2, predicate_property/2, abolish/1 and listing/1 each raise it',
          T3, Nine),
    atomic_list_concat([Ball, Ball], '\n', Two),
    atomic_list_concat(['--embed ', KB, ' -s ', Dy, ' 2>&1'], A5),
    cocolog_run(A5, T5, _),
    check('declared dynamic, it still raises, as a call and from a body', T5, Two),
    atomic_list_concat(['--embed ', KB, ' -s ', O, ' 2>&1'], A6),
    cocolog_run(A6, T6, _),
    check('with a clause of the file\'s own, it raises rather than answer that clause alone', T6, Two),
    atomic_list_concat(['--embed ', KB, ' -s ', U, ' 2>&1'], A4),
    cocolog_run(A4, T4, X4),
    has('uncaught, it is SWI\'s sentence with its context',
        'ERROR: -s main: p/1: Not enough resources: knowledge_base (the row at ordinal 1000 does not read as a clause)', T4),
    check('and the exit status of an error', X4, 2),
    shl(['rm -rf ', D]).

%% A STORE THAT HOLDS BOTH KINDS READS BACK WHOLE (3.65.0). An assert or a
%% load refuses a single-sided rule to a predicate of clauses, and a clause
%% to one of rules, as swipl's; but a store written through 3.64.8 may hold
%% both, and a fetch that refused a row would leave the database without it
%% at the predicate's next whole write. The rule's row is planted beside two
%% clauses as such a store holds it: a second process reads all three, an
%% assert of the predicate's own kind writes them back with its own, and a
%% third reads the rule still there
mixed_rows :-
    section('a store that holds both kinds of clause reads back whole'),
    scratch(D),
    atom_concat(D, '/KB', KB),
    atom_concat(D, '/write.pl', W),
    fixture(W, ['main :- assertz(om(1)), assertz(om(3)).']),
    atom_concat(D, '/plant.pl', P),
    fixture(P, ['main :- zigurat_call(\'cocolog::assert_clause\', [main, om, int(1), 1000, text(\'om(A):-\'\'$ssu\'\',!,A=2\')]).']),
    atom_concat(D, '/read.pl', R),
    fixture(R, ['main :- catch(findall(X, om(X), L), error(E, _), L = E), print(L), nl,',
                '        catch(assertz(om(4)), error(F, _), (print(F), nl)).']),
    atom_concat(D, '/count.pl', C),
    fixture(C, ['main :- aggregate_all(count, clause(om(_), _), N), findall(X, clause(om(X), true), L), print(N-L), nl.']),
    forall(member(F0, [W, P]), ( atomic_list_concat(['--embed ', KB, ' -s ', F0, ' 2>&1'], A0), cocolog_run(A0, _, _) )),
    atomic_list_concat(['--embed ', KB, ' -s ', R, ' 2>&1'], A1),
    cocolog_run(A1, T1, _),
    check('a second process reads the two clauses and the rule, and asserts beside them', T1, '[1,3,2]'),
    atomic_list_concat(['--embed ', KB, ' -s ', C, ' 2>&1'], A2),
    cocolog_run(A2, T2, _),
    check('and the write took the rule\'s row back with its own: four clauses, three of them facts', T2, '4-[1,3,4]'),
    shl(['rm -rf ', D]).

%% ---- a refused allocation raises resource_error(memory) (1.10.28) -----------
%%
%% Through 1.10.27 a heap, a choice stack or a store that would not double
%% ended the run with `out of memory', which nothing could catch, and a
%% findall whose store would not grow went on for ever retrying it (with
%% 2.5 minutes of system time in 3.3). Now a refused doubling is tried
%% again smaller, and given, the run raises error(resource_error(memory), _)
%% at its next step, with room left to unwind and recover in. Each fixture
%% runs in a child under a 600 MB address-space ceiling, which this process
%% must not share, and a CPU ceiling for the build that would spin. macOS
%% does not enforce `ulimit -v'.
memory_refused :-
    section('a refused allocation raises resource_error(memory), catchably'),
    shell('uname -s', Sys, _),
    (   Sys == 'Darwin'
    ->  format("   SKIP (macOS does not enforce ulimit -v)~n", [])
    ;   scratch(D),
        atom_concat(D, '/heap.pl', Heap),
        fixture(Heap, ['big(N, [N|T]) :- N1 is N+1, big(N1, T).',
                       'main :- catch((big(0, L), length(L, _)), error(F, _), true), write(caught(F)), nl,',
                       '        numlist(1, 1000, L2), sum_list(L2, S), write(after(S)), nl.']),
        atom_concat(D, '/choice.pl', Choice),
        fixture(Choice, ['deep(N) :- N1 is N+1, ( deep(N1) ; true ).',
                         'main :- catch(deep(0), error(F, _), true), write(caught(F)), nl,',
                         '        atom_length(hello, Len), write(after(Len)), nl.']),
        atom_concat(D, '/findall.pl', Fa),
        fixture(Fa, ['main :- catch(findall(X-[a,b,c,d], between(1, 1000000000, X), _), error(F, _), true),',
                     '        write(caught(F)), nl, findall(Y, between(1, 3, Y), Ys), write(after(Ys)), nl.']),
        atom_concat(D, '/uncaught.pl', Un),
        fixture(Un, ['big(N, [N|T]) :- N1 is N+1, big(N1, T).',
                     'main :- big(0, L), length(L, _).']),
        cocolog(C),
        mem_child(C, Heap, T1, _),
        check('a heap that would not double: caught, and the run goes on', T1,
              'caught(resource_error(memory))\nafter(500500)'),
        mem_child(C, Choice, T2, _),
        check('a choice stack that would not double: caught, and the run goes on', T2,
              'caught(resource_error(memory))\nafter(5)'),
        mem_child(C, Fa, T3, _),
        check('a findall whose store would not double: caught, not retried for ever', T3,
              'caught(resource_error(memory))\nafter([1,2,3])'),
        mem_child(C, Un, T4, X4),
        yes_no(sub_atom(T4, 0, _, _, 'ERROR: -s main: Not enough resources: memory'), V4),
        check('uncaught, it is SWI\'s sentence', V4, yes),
        check('and the exit status of an error', X4, 2)
    ).

mem_child(C, File, Text, Exit) :-
    sh_join(['ulimit -v 600000; ulimit -t 60; ', C, ' -s ', File, ' 2>&1'], Cmd),
    shell(Cmd, Text, Exit, 120000).

%% ---- a load short of memory ends, saying so once (3.63.2) -------------------
%%
%% A load refused memory -- its read, the store of a clause or of a
%% declaration, a machine a goal finished -- ends where it stands and says
%% `Not enough resources: memory' once, its machine finished
%% (lib/kb-consult.cicili, `coco_consult_short'). Through 3.63.1 it went on,
%% and every clause after the refusal was a syntax error or `not a clause':
%% `cocolog consult' of 400 000 facts under 100 MB said 276 141 lines and
%% exited 0, and the start-up's preload near the floor said 306 to 2 618.
%% Each child runs under an address-space ceiling this process must not
%% share; macOS does not enforce `ulimit -v'.
load_short :-
    section('a load short of memory ends, saying so once'),
    shell('uname -s', Sys, _),
    (   Sys == 'Darwin'
    ->  format("   SKIP (macOS does not enforce ulimit -v)~n", [])
    ;   scratch(D),
        atom_concat(D, '/big.awk', Awk),
        fixture(Awk, ['BEGIN { for (i = 1; i <= 400000; i++) printf "f(%d, ''a long atom to fill the store with text %d'').\\n", i, i }']),
        atom_concat(D, '/big.pl', Big),
        sh_join(['awk -f ', Awk, ' > ', Big], Gen),
        shell(Gen, _, GenExit),
        check('the 400 000 facts are written', GenExit, 0),
        atom_concat(D, '/lb.pl', Lb),
        fixture(Lb, ['main :- consult(''big.pl''), aggregate_all(count, f(_, _), N), write(N), nl.']),
        cocolog(C),
        sh_join(['cd ', D, ' && ulimit -v 100000 && ulimit -t 60 && ', C, ' consult big.pl 2>&1'], Cmd1),
        shell(Cmd1, T1, X1, 120000),
        check('cocolog consult of them under 100 MB says why once', T1-X1,
              'ERROR: Not enough resources: memory'-1),
        sh_join(['cd ', D, ' && ulimit -v 100000 && ulimit -t 60 && ', C, ' -s lb.pl 2>&1'], Cmd2),
        shell(Cmd2, T2, X2, 120000),
        check('...and a script''s consult/1 of them says it, and its run is out of memory', T2-X2,
              'ERROR: Not enough resources: memory\nERROR: -s main: out of memory'-2),
        %% the start-up's preload near the floor, a ceiling every 100 KB
        findall(L-T, ( between(0, 300, K), L is 40000 - 100 * K, ls_start(C, L, T) ), Starts),
        findall(L, ( member(L-T, Starts), ls_said_more(T) ), Bad),
        check('no start-up from 40 MB down to 10 MB says a syntax error, `not a clause'' or more than three lines',
              Bad, []),
        findall(L, ( member(L-T, Starts), sub_atom(T, _, _, _, 'out of memory') ), Short),
        length(Short, NShort),
        yes_no(NShort > 0, V3),
        check('...and some of them were the preload short of memory', V3, yes),
        shl(['rm -rf ', D])
    ).

%% --no-backtrace: a query a growth given short stopped says its one error
%% with no backtrace under it, and what is counted is the load's reports
ls_start(C, L, T) :-
    sh_join(['ulimit -v ', L, '; ulimit -t 10; ', C, ' --no-backtrace query true 2>&1'], Cmd),
    shell(Cmd, T, _, 60000).

ls_said_more(T) :-
    (   sub_atom(T, _, _, _, 'Syntax error')
    ->  true
    ;   sub_atom(T, _, _, _, 'not a clause')
    ->  true
    ;   split_string(T, "\n", "", Ls), length(Ls, N), N > 3
    ).

%% ---- a load each of whose allocations is refused in turn (3.63.2) -----------
%%
%% A ceiling refuses what is big; test/refuse.c refuses each request of a
%% load in turn, once (a growth asks again for less and is given it: the load
%% is whole) and twice in a row (a growth refused outright). The host loads
%% the file between the shim's marks -- `cocolog run FILE main', where no
%% engine runs while it is read -- a declaration of six hundred predicates,
%% clauses with a singleton, an atom of three hundred characters and ten
%% variables: every run must load the whole file (`ok', exit 0) or end the
%% load where it was refused (nothing printed, exit 1, `Not enough
%% resources: memory' its last line), and every other line it says must be
%% one of the file's two warnings, whole, or a report of one of the marks'
%% own goals. Through 3.63.1 a refusal there was a syntax error, `not a
%% clause' or `dynamic: out of memory' and the load went on without what was
%% refused, or a warning came out short of a piece (`Warning:    Z]') -- the
%% load has no engine to finish, and the count was all.
load_refused :-
    section('a load each of whose allocations is refused in turn'),
    shell('uname -s', Sys, _),
    shell('getconf GNU_LIBC_VERSION 2>/dev/null', Libc, _),
    (   ( Sys == 'Darwin' ; \+ sub_atom(Libc, 0, _, _, glibc) )
    ->  format("   SKIP (test/refuse.c interposes glibc's allocator)~n", [])
    ;   ( exists_file('tools/cc/cc') -> Compiler = 'tools/cc/cc' ; Compiler = clang ),
        sh_join(['command -v ', Compiler, ' >/dev/null 2>&1 || test -x ', Compiler], HaveCc),
        (   sh_exit(HaveCc, 0)
        ->  scratch(D),
            atom_concat(D, '/refuse.so', Shim),
            sh_join([Compiler, ' -shared -fPIC -O3 -o ', Shim, ' test/refuse.c 2>&1'], Cc),
            shell(Cc, Why, CcExit),
            check('test/refuse.c compiles', CcExit-Why, 0-''),
            (   CcExit =:= 0
            ->  atom_concat(D, '/lr.sh', Sweep), lr_sweep(Sweep),
                atom_concat(D, '/lr.pl', File), lr_fixture(File),
                cocolog(C),
                forall(member(Run-Title,
                              [1-'each request refused once: the file loaded whole, or its load ended saying so once',
                               2-'...and two in a row, a growth refused outright: the same']),
                       ( sh_join(['sh ', Sweep, ' ', C, ' ', Shim, ' ', File, ' ', Run], Cmd),
                         shell(Cmd, Out, _, 600000),
                         check(Title, Out, clean) ))
            ;   true
            ),
            shl(['rm -rf ', D])
        ;   format("   SKIP (no C compiler for test/refuse.c)~n", [])
        )
    ).

%% A LIST'S ARRAY THERE WAS NO MEMORY FOR IS NO `NOT A LIST' (3.64.7,
%% `coco_m_list_array'): the machine is finished, and the write that asked
%% writes nothing. Each request of 16 bytes format/2's arguments and
%% write_term/2's options and variable names ask for, refused in turn:
%% the text whole, or nothing and `out of memory', exit 2. Through 3.64.6
%% the array refused answered `not a list', and format/2 wrote its whole
%% argument list for its first directive (`[plain,ok](') and raised `not
%% enough arguments', and write_term/2 wrote with no options (`f(A b,_G)'),
%% or with its variables unnamed (`L1' the array, `L2' format/2, `L3'
%% write_term/2, `L4' the names' own arrays)
list_refused :-
    section('a list''s array refused its memory'),
    scratch(D),
    (   refuse_shim(D, Shim)
    ->  atom_concat(D, '/la.pl', F),
        fixture(F, [ 'rf_mark(N) :- catch(( getenv(N, _) -> true ; true ), _, true).',
                     'fa :- rf_mark(''REFUSE_ON''), format("~w(~q)~n", [plain, ok]), rf_mark(''REFUSE_OFF''), writeln(after).',
                     'fw :- T = f(''A b'', X), rf_mark(''REFUSE_ON''), write_term(T, [quoted(true), variable_names([''X''=X])]), nl, rf_mark(''REFUSE_OFF''), writeln(after).' ]),
        cocolog(C),
        forall(member(G-Want-Shown-Title,
                      [fa-'plain(ok)\nafter'-plain-'each request of 16 bytes format/2 makes refused in turn: its text whole, or nothing and out of memory (L1, L2)',
                       fw-'f(''A b'',X)\nafter'-'f('-'...and write_term/2 with its options and its variables'' names (L1, L3, L4)']),
               ( la_runs(C, Shim, F, G, Runs),
                 length(Runs, N),
                 findall(I-Exit-Text, ( member(I-Exit-Text, Runs), \+ la_good(Want, Shown, Exit, Text) ), Bad),
                 check(Title, N-Bad, N-[]),
                 ( N > 0 -> true ; check('...and its stretch made such a request', N, more) ) ))
    ;   true
    ),
    shl(['rm -rf ', D]).

%% each run of goal G of the fixture F with the I-th request of 16 bytes in
%% its stretch refused: I, its exit status and all it said
la_runs(C, Shim, F, G, Runs) :-
    sh_join(['env REFUSE_SIZE=16 REFUSE_REPORT=1 LD_PRELOAD=', Shim, ' ', C, ' run ', F, ' ', G, ' 2>&1 >/dev/null'], Count),
    shell(Count, CT, _),
    (   sub_atom(CT, B, _, _, 'REFUSE count '), B1 is B + 13, sub_atom(CT, B1, _, 0, Rest),
        split_string(Rest, "\n", " ", [S|_]), number_string(N0, S)
    ->  N = N0
    ;   N = 0
    ),
    findall(I-Exit-Text,
            ( between(1, N, I),
              sh_join(['env REFUSE_SIZE=16 REFUSE_N=', I, ' LD_PRELOAD=', Shim, ' ', C, ' run ', F, ' ', G, ' 2>&1'], Cmd),
              shell(Cmd, Text, Exit) ),
            Runs).

%% a run that wrote its text whole, or wrote none of it and said memory
la_good(Want, _, 0, Want).
la_good(_, Shown, 2, Text) :-
    sub_atom(Text, _, _, _, 'out of memory'),
    \+ sub_atom(Text, _, _, _, Shown).

%% A DEATH THERE WAS NO MEMORY TO KEEP FINISHES THE MACHINE (3.78.12): a
%% rule asserted where a call open on its predicate would see it kills the
%% last clause in place (shape 2 of `coco_ssu_add': here a guard's
%% assertz/1, its call with the last clause still to try -- a guarded
%% rule is a file's, as swipl's assert takes `(H, G => B)' for a clause of
%% (',')/2), and a plain clause to rules retractall/1 emptied kills it too
%% (`coco_ssu_plain'); the dead's
%% array is made at a predicate's first death, one request of four bytes a
%% clause the predicate has room for, which three hundred rules make a
%% kilobyte or more. Each such request in the stretch refused in turn: the
%% goal answers, or catches resource_error(memory), or the run ends `out of
%% memory', exit 2. Through 3.78.11 the refused death went up as the
%% assert's answer and assertz/1 FAILED, saying nothing: the guard that
%% made it failed, and its call raised existence_error(matching_rule, G)
%% (`D1'); the plain clause's own death is 3.78.12's (`D2')
death_refused :-
    section('a death refused its memory'),
    scratch(D),
    (   refuse_shim(D, Shim)
    ->  atom_concat(D, '/dr.pl', F),
        fixture(F, [ 'rf_mark(N) :- catch(( getenv(N, _) -> true ; true ), _, true).',
                     ':- dynamic t/1, u/1.',
                     'res(G, R) :- catch(( G -> R = ok ; R = failed ), error(E, _), ( E = resource_error(memory) -> R = memory ; R = E )).',
                     't(X), X == go, assertz((t(new) => true)) => true.',
                     'ta :- forall(between(1, 300, K), assertz((t(K) => true))), rf_mark(''REFUSE_ON''), res(t(go), R), rf_mark(''REFUSE_OFF''), writeln(R).',
                     'ua :- forall(between(1, 300, K), assertz((u(K) => true))), forall(between(1, 300, K), retractall(u(K))), rf_mark(''REFUSE_ON''), res(assertz(u(5)), R), rf_mark(''REFUSE_OFF''), writeln(R).' ]),
        cocolog(C),
        forall(member(G-Title,
                      [ta-'each request of a kilobyte or more a rule''s assert under an open call makes refused in turn: answered, memory caught, or out of memory (D1)',
                       ua-'...and a plain clause''s to rules retractall/1 emptied (D2)']),
               ( dr_runs(C, Shim, F, G, Runs),
                 length(Runs, N),
                 findall(I-Exit-Text, ( member(I-Exit-Text, Runs), \+ dr_good(Exit, Text) ), Bad),
                 check(Title, N-Bad, N-[]),
                 ( N > 0 -> true ; check('...and its stretch made such a request', N, more) ) ))
    ;   true
    ),
    shl(['rm -rf ', D]).

%% A NOTE OF A READ'S RULES THERE WAS NO MEMORY FOR FINISHES THE MACHINE
%% (3.78.13, `coco_ssu_note'): a read of 140 predicates' rules grows the
%% machine's list of them past a kilobyte, and each request of a kilobyte or
%% more the read makes is refused in turn. A run's directive calls every one
%% of the 140 with a goal no rule matches, so each raises, or a goal caught
%% memory, or the run ended out of memory -- never a call that FAILED, which
%% a note dropped in silence made: its predicate had no last clause. (Asked
%% of the last predicate alone, the check was green with the note dropped:
%% the note refused is the 33rd predicate's, the 65th's or the 129th's, at
%% the growth the refusal falls on, and the notes after it are made.)
note_refused :-
    section('a read''s note of its rules refused its memory'),
    scratch(D),
    (   refuse_shim(D, Shim)
    ->  atom_concat(D, '/nf.pl', NF),
        numlist(1, 140, Ks),
        findall(L, ( member(K, Ks), format(atom(L), 'nr~w(a) => true.', [K]) ), Rules),
        append(Rules, [':- nr_res(R), nb_setval(nr_res, R).'], NLines),
        fixture(NF, NLines),
        atom_concat(D, '/nr.pl', F),
        sh_join(['nr :- rf_mark(''REFUSE_ON''), catch(consult(''', NF, '''), error(resource_error(memory), _), ',
                 'nb_setval(nr_res, memory)), rf_mark(''REFUSE_OFF''), nb_getval(nr_res, R), writeln(R).'], Main),
        fixture(F, [ 'rf_mark(N) :- catch(( getenv(N, _) -> true ; true ), _, true).',
                     'nr_res(R) :- catch(nr_all(R), error(E, _), ( E = resource_error(memory) -> R = memory ; R = E )).',
                     'nr_all(R) :- ( between(1, 140, K), atom_concat(nr, K, N), G =.. [N, z], \\+ nr_raises(G) -> R = failed(N) ; R = raised ).',
                     'nr_raises(G) :- catch(( call(G) -> fail ; fail ), error(existence_error(matching_rule, _), _), true).',
                     Main ]),
        cocolog(C),
        dr_runs(C, Shim, F, nr, Runs),
        length(Runs, N),
        findall(I-Exit-Text, ( member(I-Exit-Text, Runs), \+ nr_good(Exit, Text) ), Bad),
        check('each request of a kilobyte or more a read of 140 predicates'' rules makes refused in turn: raised, memory caught, or out of memory', N-Bad, N-[]),
        ( N > 0 -> true ; check('...and its stretch made such a request', N, more) )
    ;   true
    ),
    shl(['rm -rf ', D]).

nr_good(0, raised).
nr_good(0, memory).
nr_good(2, Text) :- sub_atom(Text, _, _, _, 'out of memory').

%% each run of goal G of the fixture F with the I-th request of a kilobyte
%% or more in its stretch refused: I, its exit status and all it said
dr_runs(C, Shim, F, G, Runs) :-
    sh_join(['env REFUSE_MIN=1024 REFUSE_REPORT=1 LD_PRELOAD=', Shim, ' ', C, ' run ', F, ' ', G, ' 2>&1 >/dev/null'], Count),
    shell(Count, CT, _),
    (   sub_atom(CT, B, _, _, 'REFUSE count '), B1 is B + 13, sub_atom(CT, B1, _, 0, Rest),
        split_string(Rest, "\n", " ", [S|_]), number_string(N0, S)
    ->  N = N0
    ;   N = 0
    ),
    findall(I-Exit-Text,
            ( between(1, N, I),
              sh_join(['env REFUSE_MIN=1024 REFUSE_N=', I, ' LD_PRELOAD=', Shim, ' ', C, ' run ', F, ' ', G, ' 2>&1'], Cmd),
              shell(Cmd, Text, Exit) ),
            Runs).

%% a run whose goal answered or caught memory, or that ended out of memory
%% (shell/3 hands the text back with its last newline taken off)
dr_good(0, ok).
dr_good(0, memory).
dr_good(2, Text) :- sub_atom(Text, _, _, _, 'out of memory').

%% the file: its lines are numbered, as the sweep's warnings name them (4
%% and 6) and the marks' own goals (2 and 9)
lr_fixture(Path) :-
    numlist(1, 600, Ks),
    findall(PI, ( member(K, Ks), atom_concat(lr_d, K, N), atom_concat(N, '/1', PI) ), PIs),
    atomic_list_concat(PIs, ', ', Decls),
    atomic_list_concat([':- dynamic((', Decls, ')).'], Dynamic),
    length(As, 300), maplist(=(0'a), As), atom_codes(Long, As),
    atomic_list_concat(['lr_c(2, ', Long, ').'], LongClause),
    fixture(Path,
            [ 'rf_mark(N) :- catch(( getenv(N, _) -> true ; true ), _, true).',
              ':- rf_mark(''REFUSE_ON'').',
              Dynamic,
              'lr_c(1, t(X, Y, X)).',
              LongClause,
              'lr_c(3, t(A1, A2, A3, A4, A5, A6, A7, A8, A9, A1)).',
              'lr_sound :- findall(I, lr_c(I, _), [1, 2, 3]), lr_c(1, t(P, _, Q)), P == Q, lr_c(2, A), atom_length(A, 300), lr_c(3, t(B1, _, _, _, _, _, _, _, _, B2)), B1 == B2, forall(between(1, 600, K), ( atom_concat(lr_d, K, N), functor(H, N, 1), predicate_property(H, dynamic) )).',
              'main :- ( lr_sound -> write(ok) ; write(wrong) ), nl.',
              ':- rf_mark(''REFUSE_OFF'').' ]).

lr_sweep(Path) :-
    fixture(Path,
            [ '# lr.sh COCOLOG SHIM FILE RUN: `COCOLOG run FILE main'' once for each',
              '# allocation its load makes between its marks, that one and the RUN - 1',
              '# after it refused (test/refuse.c). Each run must say ok and exit 0, its',
              '# stderr the file''s warnings whole, or end its load short: nothing on',
              '# stdout, exit 1, the memory line last and every other line a warning',
              '# whole or a report at a mark''s line (2 or 9). Prints clean when both',
              '# were seen, ok or short when one was, else the runs that were neither.',
              'c=$1; shim=$2; f=$3; run=$4; e=$f.err',
              'n=$( REFUSE_REPORT=1 LD_PRELOAD=$shim $c run $f main 2>&1 >/dev/null | sed -n ''s/^REFUSE count //p'' )',
              '[ -n "$n" ] && [ "$n" -gt 0 ] || { echo nocount; exit 0; }',
              'bad=""; ok=0; short=0; i=1',
              'while [ $i -le $((n + 8)) ]; do',
              '  o=$( timeout 30 env REFUSE_N=$i REFUSE_RUN=$run LD_PRELOAD=$shim $c run $f main 2>$e ); x=$?',
              '  v=$( awk -v f="$f" -f ${0%.sh}.awk $e )',
              '  case "$o $x $v" in',
              '    "ok 0 whole") ok=1;;',
              '    " 1 short") short=1;;',
              '    *) bad="$bad #$i:$o $x $v";;',
              '  esac',
              '  i=$((i + 1))',
              'done',
              'if [ -n "$bad" ]; then echo "wrong of $n:$bad" | cut -c1-400',
              'elif [ $ok = 1 ] && [ $short = 1 ]; then echo clean',
              'elif [ $ok = 1 ]; then echo ok',
              'else echo short; fi' ]),
    sub_atom(Path, 0, _, 3, Base), atom_concat(Base, '.awk', Awk),
    fixture(Awk,
            [ '# what a run said on stderr: whole (the file''s warnings, each whole, and',
              '# reports at the marks'' lines), short (and the memory line last), or',
              '# the first line that is neither',
              'BEGIN { w[4] = "Warning:    Singleton variables: [Y]"',
              '        w[6] = "Warning:    Singleton variables: [A2,A3,A4,A5,A6,A7,A8,A9]" }',
              '{ s[NR] = $0 }',
              'END { v = "whole"',
              '      for (k = 1; k <= NR; k++) {',
              '        if (s[k] == "ERROR: Not enough resources: memory") {',
              '          if (k == NR) { v = "short"; break }',
              '          v = "memory_not_last"; break }',
              '        h = s[k]; tag = h; sub(/: .*/, "", tag)',
              '        if (tag != "Warning" && tag != "ERROR") { v = "line:" s[k]; break }',
              '        sub(/^(Warning|ERROR): /, "", h)',
              '        if (substr(h, 1, length(f) + 1) != f ":") { v = "line:" s[k]; break }',
              '        r = substr(h, length(f) + 2)',
              '        if (r !~ /^[0-9]+:$/) { v = "line:" s[k]; break }',
              '        n = r + 0; b = s[k + 1]; k++',
              '        if (n == 2 || n == 9) continue',
              '        if (tag == "Warning" && (n in w) && b == w[n]) continue',
              '        v = "report:" n ":" b; break }',
              '      gsub(/ /, "_", v); print v }' ]).

%% ---- the source files' table under a refusal (3.78.0) ----------------------
%%
%% EACH REQUEST REFUSED IN TURN, once and twice in a row, of a consult -- a
%% file of a multifile, a dynamic and a plain predicate that loads a module
%% with a clause of the multifile one -- and of source_file/1,2 and
%% current_module/1 asked of what it read, between the shim's marks: every
%% run prints the whole answer (exit 0), or ends saying memory, the answer
%% not printed. A record the table dropped in silence was a file, a
%% predicate or a module the three then answered none of -- an exit 0 short
%% of one, or the predicates out of their order (the first cut's, where a
%% refused copy appended nothing and a refused lookup failed). Through
%% 3.77.0 the consulted file's read refused its memory was its
%% existence_error, `source_sink ... does not exist' (`coco_source_text'),
%% the module's registration refused a failed directive that said `cannot
%% register' and loaded nothing (`lb_load_pl_as'), and its file's copy
%% refused read the module as a compiled-in text, no source file, as its
%% real path's copy left its clauses no origin (`coco_module_set_file').
sources_refused :-
    section('the source files'' table under a refusal'),
    scratch(D),
    (   refuse_shim(D, Shim)
    ->  atom_concat(D, '/srl.pl', L),
        fixture(L, [':- multifile srl_mf/1.', ':- dynamic srl_d/1.', 'srl_p(1).', 'srl_mf(1).', ':- use_module(srq).']),
        atom_concat(D, '/srq.pl', Q),
        fixture(Q, [':- module(srq, []).', 'user:srl_mf(2).']),
        atom_concat(D, '/srm.pl', F),
        format(atom(Go), 'go :- rf_mark(''REFUSE_ON''), consult(~q), absolute_file_name(~q, A), findall(B, ( source_file(X), file_base_name(X, B) ), Fs), findall(H, source_file(H, A), Hs), findall(B2, ( source_file(srl_p(_), X2), file_base_name(X2, B2) ), Ps), findall(B3, ( source_file(srl_mf(_), X3), file_base_name(X3, B3) ), Ms), findall(M, current_module(M), Mods0), msort(Mods0, Mods), rf_mark(''REFUSE_OFF''), \\+ \\+ ( numbervars(Fs-Hs-Ps-Ms-Mods, 0, _), print(Fs-Hs-Ps-Ms-Mods) ), nl.', [L, L]),
        fixture(F, [ 'rf_mark(N) :- catch(( getenv(N, _) -> true ; true ), _, true).', Go ]),
        cocolog(C),
        % shell/3 takes the last newline off
        Want = '[''srm.pl'',''srl.pl'',''srq.pl'']-[srl_p(A),srl_d(B),srl_mf(C)]-[''srl.pl'']-[''srl.pl'',''srq.pl'']-[prolog,srq,system,user]',
        forall(member(Run-Title,
                      [1-'each request of a consult and its lookups refused once: the whole answer, or memory said and none',
                       2-'...and two in a row, a growth refused outright: the same']),
               ( sr_runs(C, Shim, F, Run, Runs),
                 length(Runs, N),
                 findall(I-Exit-Text, ( member(I-Exit-Text, Runs), \+ sr_good(Want, Exit, Text) ), Bad),
                 check(Title, N-Bad, N-[]),
                 ( N > 0 -> true ; check('...and its stretch made such a request', N, more) ) ))
    ;   true
    ),
    shl(['rm -rf ', D]).

%% the requests the stretch makes, counted, and a run with each refused
sr_runs(C, Shim, F, Run, Runs) :-
    sh_join(['env REFUSE_REPORT=1 LD_PRELOAD=', Shim, ' ', C, ' --no-backtrace run ', F, ' go 2>&1 >/dev/null'], Count),
    shell(Count, CT, _),
    (   sub_atom(CT, B, _, _, 'REFUSE count '), B1 is B + 13, sub_atom(CT, B1, _, 0, Rest),
        split_string(Rest, "\n", " ", [S|_]), number_string(N0, S)
    ->  N = N0
    ;   N = 0
    ),
    findall(I-Exit-Text,
            ( between(1, N, I),
              sh_join(['env REFUSE_N=', I, ' REFUSE_RUN=', Run, ' LD_PRELOAD=', Shim, ' ', C,
                       ' --no-backtrace run ', F, ' go 2>&1'], Cmd),
              shell(Cmd, Text, Exit) ),
            Runs).

%% the whole answer, or a run that ended saying memory and printed none of
%% it (the backtrace is off: it would print the goal, answer and all)
sr_good(Want, 0, Want) :- !.
sr_good(_, Exit, Text) :-
    Exit =\= 0,
    sub_atom(Text, _, _, _, memory),
    \+ sub_atom(Text, _, _, _, '-[').

%% ---- what assert keeps, and what it refuses ---------------------------------
%%
%% 1.10.6 made assert and retract refuse what SWI refuses -- test/files/
%% catch.pl holds that to SWI's answers -- with one difference made on
%% purpose: a fact may share a CORE BUILTIN's name. The store is a database
%% of terms as well as a program, and a library keeps a lesson's
%% word classes there, `number(dos)' among them, read back with clause/2; a
%% call to number/1 is the builtin's and never reaches them. SWI raises
%% permission_error there, and the first build of 1.10.6 did too, which
%% stopped a library's tests at their lesson. A control construct is refused:
%% no one keeps data under `,'/2, and `assertz((a, b))' is a slip.

data_under_a_builtin_name :-
    section('a fact under a builtin\'s name is data; a control construct is refused'),
    answer(( assertz(number(dos)), clause(number(W1), true) ), W1, R1),
    check('assertz(number(dos)) keeps it, and clause/2 finds it', R1, dos),
    yes_no(number(dos), Y2),
    check('a call to number/1 is still the builtin\'s', Y2, no),
    answer(retract(number(dos)), yes, R3),
    check('and retract/1 takes it back', R3, yes),
    answer(catch(assertz((a, b)), error(E4, _), true), E4, R4),
    check('a clause for a control construct is refused, by name', R4,
          permission_error(modify, static_procedure, ','/2)),
    answer(catch(assertz((foo_body :- 3)), error(E5, _), true), E5, R5),
    check('and a body with a number where a goal stands', R5, type_error(callable, 3)).

%% ---- a catch that has finished catching ---------------------------------

:- dynamic ran/1.

catch_frame :-
    section('a catch/3 whose goal exited stops catching'),

    retractall(ran(_)),
    answer(( catch(( catch(true, _, assertz(ran(inner))), throw(b1) ), B1, true),
             findall(R1, ran(R1), L1) ), B1-L1, G1),
    check('a throw after the inner catch reaches the OUTER one', G1, b1-[]),

    retractall(ran(_)),
    answer(( catch(( catch(catch(true, _, assertz(ran(a2))), _, assertz(ran(b2))),
                     throw(c2) ), B2, true),
             findall(R2, ran(R2), L2) ), B2-L2, G2),
    check('and two nested exited catches stay out of the way', G2, c2-[]),

    %% the frame must come BACK when the goal is re-entered, or a catch
    %% around a nondeterministic goal would stop working on the second
    %% solution -- which is what a plain `mark it dead' would have done
    retractall(ran(_)),
    answer(( catch(( catch(member(_, [1,2]), _, assertz(ran(r3))), throw(z3) ), B3, true),
             findall(R3, ran(R3), L3) ), B3-L3, G3),
    check('a goal with alternatives left behind it, likewise', G3, z3-[]),

    answer(( member(X4, [1,2,3]),
             catch(( catch(throw(in4), in4, true), X4 > 2, throw(out4) ), B4, true)
           ), B4-X4, G4),
    check('and failing back INTO the goal makes the frame live again', G4, out4-3),

    answer(catch(throw(x5), E5, R5 = ran), E5-R5, G5),
    check('a goal that throws still runs its own recovery', G5, x5-ran),

    answer(( catch(p6(Y6), _, Y6 = caught), Y6 == 1 ), Y6, G6),
    check('and a catch that succeeded still hands its bindings out', G6, 1),

    %% with nothing above it to retry, the exited catch's frame goes (1.13.4,
    %% SWI's I_EXITCATCH): through 1.13.3 it stayed, DEAD, one per call, and
    %% a recursion catching around a deterministic goal grew without end
    answer(( statistics(choicepoints, C7a), cl7(10000), statistics(choicepoints, C7b),
             D7 is C7b - C7a ), D7, G7),
    check('a catch whose goal left nothing to retry leaves no choice point', G7, 0),

    yes_no(( statistics(choicepoints, C8a), catch(member(X8, [1,2]), _, true),
             statistics(choicepoints, C8b), X8 == 1, C8b > C8a ), G8),
    check('and one whose goal left an alternative keeps its frames', G8, yes).

p6(1).
p6(2).

cl7(0) :- !.
cl7(N) :- catch(true, _, true), N1 is N - 1, cl7(N1).

%% ---- a throw out of the three all-solutions predicates ------------------

all_solutions_throw :-
    section('a throw inside findall/forall/aggregate_all is catchable'),

    statistics(store_used, U1),
    answer(catch(findall(_, (member(X1, [1,2]), throw(f(X1))), _), E1, true), E1, G1),
    statistics(store_used, U2),
    D1 is U2 - U1,
    check('findall/3 lets the ball out to the catch around it', G1, f(1)),
    check('and does it without a write to the shared store', D1, 0),

    answer(catch(forall(member(X2, [1,2,3]), (X2 < 3 -> true ; throw(t(X2)))), E2, true),
           E2, G2),
    check('forall/2, the same', G2, t(3)),

    answer(catch(aggregate_all(count, (member(X3, [1,2]), throw(a(X3))), _), E3, true),
           E3, G3),
    check('aggregate_all/3, the same', G3, a(1)),

    %% and the goals that DON'T throw are unaffected: the whole point of a
    %% sub-engine is that the outer machine comes back as it was
    answer(findall(X4, member(X4, [1,2,3]), L4), L4, G4),
    check('and an ordinary findall still collects', G4, [1,2,3]),
    answer(forall(member(X5, [1,2,3]), X5 > 0), yes, G5),
    check('an ordinary forall still holds', G5, yes),
    answer(aggregate_all(sum(X6), member(X6, [1,2,3]), S6), S6, G6),
    check('an ordinary aggregate_all still sums', G6, 6).

%% ---- an unbound or non-callable goal, inside a catch --------------------
%%
%% The engine raised instantiation_error for a goal that was a variable and
%% type_error(callable, G) for one that was a number -- and RETURNED the
%% raise's answer from its loop. A caught raise answers 2, "the continuation
%% is the recovery goal already", and a 2 out of the loop reached the host
%% as the query's verdict: `catch(call(_), E, true)' printed nothing and the
%% process exited 2, from 1.8.41 through 1.8.45. Only a raise nobody caught
%% (-1) may leave the loop; a caught one goes round again (1.8.46).

unbound_goal :-
    section('an unbound or non-callable goal is catchable'),

    answer(catch(call(_), error(E1, _), true), E1, G1),
    check('call/1 of a variable raises instantiation_error, and it is caught',
          G1, instantiation_error),

    answer(catch(call(1), error(E2, _), true), E2, G2),
    check('call/1 of a number raises type_error(callable, 1)', G2, type_error(callable, 1)),

    answer(catch(call(1, x), error(E3, _), true), E3, G3),
    check('and so does call/2 of one', G3, type_error(callable, 1)),

    answer(catch(p7(_), error(E4, _), true), E4, G4),
    check('a clause whose body is its unbound argument, the same', G4, instantiation_error),

    answer(catch((true, _), error(E5, _), true), E5, G5),
    check('a variable inside a conjunction, the same', G5, instantiation_error),

    answer(catch(_, error(E6, _), true), E6, G6),
    check('and catch/3 of a variable is caught by that very catch', G6, instantiation_error),

    answer(( catch(call(_), _, R7 = recovered), R7 == recovered, X7 = after ), R7-X7, G7),
    check('the proof carries on after the recovery goal', G7, recovered-after).

p7(G) :- G.

%% ---- atomic_list_concat, past the buffer and past the errors ------------

join_and_split :-
    section('atomic_list_concat/2,3 has no 8 KB ceiling and names its culprit'),

    %% 6400 answered and 8320 did not, measured on the old buffer. The
    %% sizes here straddle it and go well past, because the ceiling was a
    %% `return 0' -- a FAILURE, indistinguishable from "these do not join"
    long_atom(3000, A1), atomic_list_concat([A1, A1, A1], '-', J1), atom_length(J1, N1),
    check('a 9002-character join answers', N1, 9002),
    long_atom(30000, A2), atomic_list_concat([A2, A2], '+', J2), atom_length(J2, N2),
    check('and so does a 60001-character one', N2, 60001),

    %% the split half had the same ceiling on its INPUT
    long_atom(20000, A3), atomic_list_concat([A3, A3, A3], '|', J3),
    atomic_list_concat(P3, '|', J3), length(P3, N3),
    check('a 60002-character atom splits into its three parts', N3, 3),
    nth0(0, P3, F3), atom_length(F3, FN3),
    check('and the first part is the whole 20000 characters', FN3, 20000),

    %% AN UNBOUND ELEMENT IS AN instantiation_error. It used to read the
    %% culprit out of a freed array, so the ball named the first element
    answer(catch(atomic_list_concat([a, _, c], '-', _), error(F4, _), true), F4, G4),
    check('an unbound element raises instantiation_error', G4, instantiation_error),
    answer(catch(atomic_list_concat([a, foo(1), c], '-', _), error(F5, _), true), F5, G5),
    %% swipl 9.0.4 reads each element as text (PL_get_text), and names it so
    check('and a compound names ITSELF, not the first element', G5,
          type_error(text, foo(1))),

    %% the small cases the fix must not have moved
    answer(atomic_list_concat([], '-', Z6), Z6, G6),
    check('the empty list still joins to the empty atom', G6, ''),
    answer(atomic_list_concat([one], '-', O7), O7, G7),
    check('one element still joins to itself', G7, one),
    answer(atomic_list_concat([a,b,c], '-', T8), T8, G8),
    check('three still join with the separator between them', G8, 'a-b-c'),
    answer(atomic_list_concat(S9, '-', 'a-b-c'), S9, G9),
    check('and the same atom splits back', G9, [a,b,c]),

    %% A LIST THAT IS MERELY NOT GROUND SPLITS TOO, which is SWI's rule.
    %% Only a BARE variable used to, so `atomic_list_concat([A,B], -, 'x-y')'
    %% -- what a caller writes when it knows how many parts it wants -- went
    %% to the join and raised instantiation_error about its own output.
    answer(atomic_list_concat([A10, B10], '-', 'x-y'), A10-B10, G10),
    check('a partial list SPLITS when the atom is bound', G10, x-y),
    answer(atomic_list_concat([a, B11], '-', 'a-b'), B11, G11),
    check('and a half-bound one splits into what is left', G11, b),
    answer(atomic_list_concat([_, _, _], '-', 'x-y'), yes, G12),
    check('the wrong number of parts FAILS rather than raising', G12, failed),
    %% and the join is still reached when there is nothing to split FROM
    answer(catch(atomic_list_concat([a, _, c], '-', _), error(F13, _), true), F13, G13),
    check('an unbound output still joins, and still raises', G13, instantiation_error).

long_atom(N, A) :- length(L, N), maplist(=(0'x), L), atom_codes(A, L).

%% ---- a list of characters into text (1.11.8) ------------------------------
%%
%% atom_chars/2 and number_chars/2, joining a list, freed the array of its
%% elements and then read the one that was no character out of it to name
%% in the error -- the bug of atomic_list_concat/2,3 above, a second time,
%% and ITS fix did not reach these two. Reported by the
%% profiling session: `atom_chars(X, [d,'á',r])' took the process down
%% (SIGSEGV, exit status 139), and so did any element that is not ONE
%% CHARACTER, which under bytes is one byte (`á' is two in UTF-8; SWI, whose
%% characters are letters, answers 'dár', as cocolog does in characters, the
%% default since 2.0.0: test/units.pl) -- where it stood first or second,
%% as glibc writes its free list over a freed block's first sixteen bytes.
%% Each such goal runs in a child, under `text_units = bytes', the units the
%% crash was in, so a crash is a red check and not the end of this case. AND
%% THE TEXT GROWS: through 1.11.7 it went through 4096 bytes, and a longer
%% list FAILED with no error, a longer atom's chars an instantiation error.
%% The letter is written bare, as swipl writes it (3.35.0; through 3.34.1
%% writeq/1 quoted every atom past ASCII, `'á'').
chars_to_text :-
    section('atom_chars/2 and number_chars/2 name the element that is no character'),
    chars_child('atom_chars(_, [d,\'á\',r])', T1),
    check('a letter of two bytes is no character: SWI\'s error, and no crash', T1,
          'type_error(character,á)'-0),
    chars_child('atom_chars(_, [\'á\'])', T2),
    %% a FIRST element that is neither a code nor a character is swipl's
    %% character_code, as `atom_chars(_, [ab])' is (PL_get_text decides the
    %% list's kind by its first element)
    check('and the first element is named as surely as the second', T2,
          'type_error(character_code,á)'-0),
    chars_child('atom_chars(_, [d,ab,r])', T3),
    check('an atom of two characters is no character', T3, 'type_error(character,ab)'-0),
    chars_child('atom_chars(_, [d,1,r])', T4),
    check('nor is a number', T4, 'type_error(character,1)'-0),
    chars_child('atom_chars(_, [d,_,r])', T5),
    check('an unbound element is SWI\'s instantiation_error', T5, instantiation_error-0),
    chars_child('number_chars(_, [\'1\',\'á\'])', T6),
    check('number_chars/2 reads its list the same way: the letter', T6,
          'type_error(character,á)'-0),
    chars_child('number_chars(_, [\'1\',23])', T7),
    check('the number', T7, 'type_error(character,23)'-0),
    chars_child('number_chars(_, [\'1\',_])', T8),
    check('and the unbound element', T8, instantiation_error-0),

    %% past the old buffer of 4096, both ways
    length(L9, 5000), maplist(=(x), L9),
    answer((atom_chars(A9, L9), atom_length(A9, N9)), N9, G9),
    check('a list of 5000 characters joins to an atom of 5000', G9, 5000),
    long_atom(5000, A10),
    answer((atom_chars(A10, L10), length(L10, N10)), N10, G10),
    check('and an atom of 5000 splits into 5000 characters', G10, 5000),
    length(Z11, 4998), maplist(=('0'), Z11), append(Z11, ['4','2'], L11),
    answer(number_chars(N11, L11), N11, G11),
    check('a number of 5000 characters is read', G11, 42),

    %% the cases the fix must not have moved
    answer(atom_chars(A12, [a,b,c]), A12, G12),
    check('three characters still join', G12, abc),
    answer(atom_chars(abc, L13), L13, G13),
    check('an atom still splits', G13, [a,b,c]),
    answer(atom_chars(A14, []), A14, G14),
    check('the empty list is the empty atom', G14, ''),
    answer(atom_chars(123, L15), L15, G15),
    check('a number\'s text splits too', G15, ['1','2','3']),
    answer((atom_chars('dár', L16), atom_chars(A16, L16)), A16, G16),
    check('a word with a letter of two bytes splits and joins back as itself', G16, 'dár'),
    answer(number_chars(N17, ['4','2']), N17, G17),
    check('number_chars/2 still reads a number', G17, 42).

%% GOAL, written, in a child under catch/3 and under bytes: the error it
%% raised, as writeq/1 writes it on the child's first line, and the child's
%% exit status -- 139 was the crash
chars_child(Goal, Line-Exit) :-
    cocolog(C),
    atomic_list_concat(['COCOLOG_TEXT_UNITS=bytes ', C, ' --local query "catch((', Goal,
                        '), error(E, _), true), writeq(E), nl" 2>&1'], Cmd),
    proc_run(Cmd, 120000, Out, Exit),
    chomp(Out, Body),
    atom_codes(Text, Body),
    (   sub_atom(Text, B, _, _, '\n') -> sub_atom(Text, 0, B, _, Line) ; Line = Text ).

%% ---- a clause too long for a row ----------------------------------------
%%
%% A SECOND PROCESS IS THE CHECK, and it has to be: the defect was that the
%% writing process saw everything it had asserted and the reader saw none of
%% it. `--embed' is the arrangement that has a row at all -- under `--local'
%% there is nothing behind the clauses and no length to exceed.

clause_too_long :-
    section('a clause too long for a row is refused, and takes nothing with it'),
    scratch(D),
    atom_concat(D, '/KB', KB),
    atom_concat(D, '/big.pl', Prog),

    %% asserted: the oversized one raises, the two beside it survive -- and
    %% a refusal of another kind just before it (3.65.0: a rule to a
    %% predicate of clauses, its own permission_error) is no reason of its
    %% (`kind_err', set by the one refusal and cleared at the next assert)
    fixture(Prog,
            [ ':- dynamic unit/2.',
              'main :- assertz(unit(before, small)),',
              '        catch(assertz((unit(r, s) => true)), _, true),',
              '        numlist(1, 15000, L),',
              '        catch(assertz(unit(big, L)), E, true),',
              '        format("raised ~q~n", [E]),',
              '        assertz(unit(after, small)).' ]),
    atomic_list_concat(['--embed ', KB, ' run ', Prog, ' main 2>&1'], A1),
    cocolog_run(A1, T1, X1),
    check('the writing process exits 0 -- the error was catchable', X1, 0),
    has('and the ball is resource_error(clause_length)',
        'raised error(resource_error(clause_length)', T1),

    atomic_list_concat(['--embed ', KB,
                        ' query "findall(K, unit(K,_), Ks), write(back(Ks)), nl" 2>&1'], A2),
    cocolog_run(A2, T2, _),
    has('and a SECOND process reads back the clauses beside it',
        'back([before,after])', T2),

    %% consulted: the file's other clauses still land, and the report names
    %% the file, the line, the predicate and both numbers
    atom_concat(D, '/KB2', KB2),
    atom_concat(D, '/wide.pl', Prog2),
    long_atom(70000, Big),
    atomic_list_concat(['p(big(', Big, ')).'], BigClause),
    fixture(Prog2, ['p(small1).', BigClause, 'p(small2).']),
    atomic_list_concat(['--embed ', KB2, ' run ', Prog2, ' true 2>&1'], A3),
    cocolog_run(A3, T3, _),
    has('the consult reports the refusal in SWI\'s shape', 'ERROR: ', T3),
    has('names the predicate and both numbers', 'p/1: a clause of ', T3),
    has('and says what to do about it', 'store it as several clauses', T3),

    atomic_list_concat(['--embed ', KB2,
                        ' query "findall(X, p(X), L), write(back(L)), nl" 2>&1'], A4),
    cocolog_run(A4, T4, _),
    has('and the rest of the file is in the store', 'back([small1,small2])', T4),

    %% THE BUDGET IS DERIVED, NOT A CONSTANT, and this is the boundary.
    %% `clause_max' is page - 190 - length(kb) - length(name), measured at
    %% three page sizes and three name lengths; the embedded engine makes a
    %% new store at 65536, so under `--kb main' a p/1 clause of 65341
    %% characters stores and one of 65342 does not (7997 and 7998 on a store
    %% made at 8192, before 1.10.0). Both halves are pinned, because a budget
    %% that only refuses is a budget nobody can tell from a broken store.
    atom_concat(D, '/KB3', KB3),
    boundary(D, KB3, 65338, In1),
    check('a clause at the budget stores', In1, stored),
    boundary(D, KB3, 65339, In2),
    has('and one character more raises, catchably',
        'error(resource_error(clause_length)', In2),

    %% and the predicate's NAME comes out of the same row: a name nineteen
    %% characters longer leaves nineteen characters less for the clause
    named(D, KB3, 65300, N1),
    check('a 20-character name at ITS budget stores', N1, stored),
    named(D, KB3, 65301, N2),
    has('and one more raises', 'error(resource_error(clause_length)', N2),

    shl(['rm -rf ', D]).

%% assert p(<N x's>) in a child against a fresh store; answers `stored' or
%% the ball, written. A child because the refusal is the STORE's, and a
%% --local run has no row to overflow.
boundary(D, KB, N, Got) :- one_clause(D, KB, p, N, Got).
named(D, KB, N, Got)    :- one_clause(D, KB, pppppppppppppppppppp, N, Got).

one_clause(D, KB, Name, N, Got) :-
    atom_concat(D, '/one.pl', Prog),
    atomic_list_concat(
        ['main :- length(L, ', N, '), maplist(=(0\'x), L), atom_codes(A, L),',
         ' catch((assertz(', Name, '(A)), R = stored), Ball, R = Ball),',
         ' print_message_(R).'], Line),
    fixture(Prog, [Line, 'print_message_(R) :- write(R), nl.']),
    shl(['rm -rf ', KB]), shl(['mkdir -p ', KB]),
    atomic_list_concat(['--embed ', KB, ' run ', Prog, ' main 2>&1'], Args),
    cocolog_run(Args, Text, _),
    (   sub_atom(Text, B, _, 0, Last), sub_atom(Text, B, 1, _, C), C \== '\n',
        ( B =:= 0 -> true ; Bm is B - 1, sub_atom(Text, Bm, 1, _, '\n') )
    ->  Got = Last
    ;   Got = Text
    ).

%% ---- a global belongs to the store its cell does ------------------------
%%
%% THE ONE THAT DID NOT RAISE. Every other defect in this file ends in an
%% error the program could not see; this one ended in an ANSWER that was not
%% true, or in a signal. What is pinned is the boundary: a fresh store does
%% not see the globals of the store around it, the store around it keeps its
%% own, and a sub-engine -- which SHARES its parent's store -- does.
%%
%% The last of those is why the table hangs off the store and not the engine.
%% `forall/2' runs its goal on a sub-engine, so globals keyed by engine would
%% be lost by every `nb_setval/2' written inside one, which is a working
%% program broken to fix a crash.
globals_belong_to_a_store :-
    section('a global belongs to the store its cell does'),
    (   catch(use_module(library(thread)), _, fail)
    ->  the_isolated_boundary, the_concurrent_table
    ;   format("     (skipped: no library/thread.so -- sh modules/thread/build.sh)~n", [])
    ),
    the_sub_engine,
    the_many_globals.

%% MANY GLOBALS, FOUND BY NAME (1.9.4). The table is hashed and doubles at
%% half full, so five thousand names cross nine rehashes. Each is read back,
%% a third are set again over their first value (which the store may
%% reclaim as an orphan in between), and a name never set still raises by
%% name.
the_many_globals :-
    written(( forall(between(1, 5000, I6), ( atom_concat(mg_, I6, K6), nb_setval(K6, v(I6)) )),
              forall(between(1, 5000, J6),
                     ( J6 mod 3 =:= 0 -> atom_concat(mg_, J6, L6), nb_setval(L6, w(J6)) ; true )),
              findall(N6, ( between(1, 5000, N6), atom_concat(mg_, N6, M6), nb_getval(M6, V6),
                            ( N6 mod 3 =:= 0 -> V6 == w(N6) ; V6 == v(N6) ) ), Ns6),
              length(Ns6, C6),
              catch(nb_getval(mg_none, _), error(existence_error(variable, mg_none), _), true) ),
            C6, X6),
    check('five thousand globals, a third set twice, each read back by name', X6, '5000').

%% A sub-engine SHARES the store, so a global set inside `forall/2' is still
%% there afterwards. Needs no thread module -- negation is the engine's own.
the_sub_engine :-
    written(( nb_setval(sub, 0),
              forall(member(N1, [1, 2, 3]), nb_setval(sub, N1)),
              nb_getval(sub, G1) ), G1, X1),
    check('a global set inside forall/2 survives it', X1, '3'),
    %% ASKS section 1: a caught raise is private too. Two thousand misses
    %% answer no cells more than before; only an uncaught ball is shared.
    statistics(store_used, U1),
    forall(between(1, 2000, _), catch(nb_getval(never_set_key, _), _, true)),
    statistics(store_used, U2),
    D1 is U2 - U1,
    check('a caught global read that raised writes no store cell', D1, 0).

the_isolated_boundary :-
    %% THE REPRODUCTION, and before 1.2.8 the inner read answered whatever
    %% the fresh store held at that index -- a clause term where an integer
    %% had been stored, or a signal.
    written(( nb_setval(iso, 111),
              run_isolated(( catch(nb_getval(iso, V2), error(E2, _), V2 = E2),
                             nb_setval(iso, inner_only) ), S2),
              nb_getval(iso, O2) ), S2-O2, X2),
    check('a fresh store neither reads nor overwrites the outer global', X2,
          'true-111'),
    %% AND THE INNER PROOF HEARS THE HONEST ANSWER, which is the half a
    %% boundary check can get wrong: "did not leak" must mean the read was
    %% REFUSED by name, not that it quietly failed. The inner goal throws
    %% unless the ball is the existence_error, so the status carries the
    %% verdict out of a proof that can only answer true/false/error.
    written(( nb_setval(iso2, 7),
              run_isolated(( catch(nb_getval(iso2, _), error(E3, _), true),
                             ( E3 = existence_error(variable, iso2) -> true
                             ; throw(wrong_ball(E3)) ) ), S3) ), S3, X3),
    check('and the inner read is refused by name, not silently', X3, true),
    %% NESTED, which is how it was first reproduced: two stores deep, each
    %% fresh, and neither may see the one outside it
    written(( nb_setval(deep, outer),
              run_isolated(( nb_setval(deep, middle),
                             run_isolated(( catch(nb_getval(deep, V4), _, V4 = none),
                                            ( V4 == middle -> throw(leaked) ; true ) ), S4),
                             nb_getval(deep, M4),
                             ( S4 == true, M4 == middle -> true ; throw(wrong(S4, M4)) ) ), S5),
              nb_getval(deep, O5) ), S5-O5, X5),
    check('nested isolated proofs each keep their own', X5, 'true-outer').

%% EIGHT THREADS APPENDING AT ONCE, which is the check the first shape of
%% this fix would have failed: it kept the table file-scope and keyed the
%% entries per store, so eight threads made 6 400 appends to one unguarded
%% `realloc' instead of eight, and the process ABORTED -- three runs of
%% three. A store per thread is what makes this quiet.
the_concurrent_table :-
    scratch(D),
    atom_concat(D, '/globals_worker.pl', W),
    fixture(W,
            [ ':- use_module(library(thread)).',
              'many(0) :- !.',
              'many(N) :- atom_concat(gk_, N, K), nb_setval(K, N), nb_getval(K, N),',
              '           M is N - 1, many(M).' ]),
    use_module(W),
    written(( thread_pool(8, many(400), Ids), thread_join_all(Ids),
              length(Ids, N6) ), N6, X6),
    check('eight threads writing 400 globals each do not corrupt the table', X6, '8'),
    shl(['rm -rf ', D]).

%% ---- a goal that failed inside with_output_to/2 --------------------------
%%
%% THE SIXTH, AND IT IS THE FIFTH INVERTED: every other defect here ended in
%% an error the program could not see, and this one ended in an ERROR THE
%% PROGRAM COULD SEE AND NOTHING HAD CAUSED. `coco_b_with_output_to' wrote
%% its two arms the wrong way round -- `(if C A B)' runs A when C holds -- so
%% a ball coming back from the nested engine was counted dead and never
%% rethrown, and a goal that merely FAILED fell into the else and threw the
%% term at cell ZERO of the store: whatever had been put there first, which
%% on this build is the first clause of library(files)'s Prolog half.
%% Measured before the fix, on every sink and with the library loaded or not:
%%
%%     ?- with_output_to(codes(C), fail).
%%     ERROR: Unknown message: file_base_name(A,B):-'$path_split'(A,C,B)
%%
%% It is catchable, so a caller that wrapped the call saw a ball naming a
%% library it had never called; a caller that did not lost its query. SWI's
%% with_output_to/2 fails when its goal fails, and so does this one now.
with_output_to_fails :-
    section('a goal that fails inside with_output_to/2 fails'),
    answer(with_output_to(codes(_C1), fail), got, R1),
    check('codes: it fails rather than throwing', R1, failed),
    answer(with_output_to(string(_S2), fail), got, R2),
    check('string: the same', R2, failed),
    answer(with_output_to(atom(_A3), fail), got, R3),
    check('atom: the same', R3, failed),
    %% the arm that was never reached: a ball still reaches the catch outside
    answer(with_output_to(atom(_A4), throw(my_ball)), got, R4),
    check('a throw inside still arrives outside, as itself', R4, error(my_ball)),
    %% yes_no/2 and not check/3 for this one: check/3 compares with `==' and
    %% the ball's second argument is a FRESH VARIABLE, so two variants read
    %% as a red check naming the same term twice with different `_G' numbers
    answer(with_output_to(atom(_A5), nosuch_goal_here), got, R5),
    yes_no(R5 = error(error(existence_error(procedure, nosuch_goal_here/0), _)), V5),
    check('and so does an error the goal itself raised', V5, yes),
    %% and the success path is untouched
    with_output_to(codes(C6), write(hello)),
    atom_codes(A6, C6),
    check('a goal that succeeds still gives what it printed', A6, hello),
    %% a failure inside must not leave stdout pointed at the temporary file:
    %% the check after it is what would go missing
    ( with_output_to(codes(_C7), fail) -> true ; true ),
    with_output_to(codes(C8), write(back)),
    atom_codes(A8, C8),
    check('and stdout is back afterwards, which a lost line would hide', A8, back),
    format_argument_overflow.

%% ---- format/2's digits past a C int --------------------------------------
%%
%% A NUMERIC ARGUMENT OF FORMAT/2 IS HELD TO A C INT (3.33.0): past 2^31 - 1
%% it is format('argument overflow'), the error swipl's pl-fmt.c raises
%% there -- in its source: swipl 9.0.4's check is compiled away, and the
%% number wraps (`~99999999999|' writes 1 215 752 191 spaces), so this is
%% held here and not to swipl (COMPAT.md). Through 3.32.0 the digits were a
%% long, and `~99999999999c' set out to write that many characters. The
%% directives here write nothing of their argument's size, so that a build
%% without the check answers at once: `~i' ignores, `~r' refuses its radix.
format_argument_overflow :-
    section('a numeric argument of format/2 past a C int is format(argument overflow)'),
    catch(( format(atom(_), "~99999999999i", [x]), R1 = wrote ), error(E1, _), R1 = E1),
    check('an argument past it', R1, format('argument overflow')),
    catch(( format(atom(_), "~2147483648r", [1]), R2 = wrote ), error(E2, _), R2 = E2),
    check('one past it, and no radix error after', R2, format('argument overflow')).

%% ---- a list cell is '.'/2 ----------------------------------------------------
%%
%% `=..' building from a list took any cell whose NAME was `.' for a list
%% cell, whatever its arity, so the tail of a '.'/1 was read from the cell
%% past its end -- and that walk found no end: 1.9.1 grew to 13 GB on
%% `X =.. '.'(f, '.'(a))' before the kernel killed it. Every walk along a
%% list tests the functor's id now (`coco_is_cons', 1.9.2). A child under a
%% CPU ceiling, because what this guards against is a runaway: under a
%% memory ceiling alone 1.9.1 printed its refusal once its array would not
%% grow (at 2 GB, in 1.4 s), and under one CPU second it is killed and
%% prints nothing. The refusal takes 12 ms. Since 1.10.6 it is SWI's
%% type_error(list, L), which a catch/3 sees; through 1.10.5 it was the
%% engine's own `=.. wants a proper non-empty list', which ended the query.
list_cell_is_dot_2 :-
    section('a list cell is \'.\'/2, not any cell named \'.\''),
    cocolog(C),
    sh_join(['ulimit -t 1; ulimit -v 8000000; ', C,
             ' --local query "X =.. \'.\'(f, \'.\'(a))" 2>&1'], Cmd1),
    shell(Cmd1, T1, _, 30000),
    yes_no(sub_atom(T1, _, _, _, 'Type error: `list\' expected'), V1),
    check('=.. refuses a \'.\'/1 in its list at once, rather than walk past it', V1, yes),
    answer(catch(_ =.. '.'(f, '.'(a)), error(E3, _), true), E3, R3),
    check('and a catch/3 sees the refusal: the list is not one', R3, type_error(list, '.'(f, '.'(a)))),
    answer(X2 =.. [f, a, b], X2, R2),
    check('and a proper list still builds its term', R2, f(a, b)).

%% ---- a single-sided predicate no rule of which matched, uncaught (3.19.0) --
%%
%% existence_error(matching_rule, Goal) is said as swipl's -g main says it:
%% the predicate, then `No rule matches' and the goal.
no_rule_said :-
    section('a call no rule of a single-sided predicate matched is said as swipl says it'),
    scratch(D),
    atom_concat(D, '/norule.pl', F),
    fixture(F, [ 'p(a) => true.', 'main :- p(b).' ]),
    cocolog(C),
    sh_join([C, ' --no-backtrace --local -s ', F, ' 2>&1'], Cmd),
    shell(Cmd, Out, Rc),
    check('the program ends with the uncaught error', Rc, 2),
    has('the predicate, then the goal no rule matched', 'p/1: No rule matches p(b)', Out),
    shl(['rm -rf ', D]).

%% ---- $(G) that failed or left a choice point, uncaught (3.20.0) ------------
%%
%% determinism_error(G, det, fail|nondet, goal) is said as swipl's -g main
%% says it: the clause, then `Goal G failed' or `Goal G succeeded with a
%% choice point' (test/files/det_at.pl holds print_message/2's to swipl),
%% and the backtrace says nothing of the engine's own `'$det_fail'' and
%% `'$det_exit'' (the G is G as it ran, where swipl's has the clause's
%% fresh variables: COMPAT.md).
det_said :-
    section('a $(G) that failed or left a choice point is said as swipl says it'),
    scratch(D),
    atom_concat(D, '/detfail.pl', F1),
    fixture(F1, [ 'main :- $(fail).' ]),
    atom_concat(D, '/detnondet.pl', F2),
    fixture(F2, [ 'p(1). p(2).', 'main :- $(p(_)), true.' ]),
    cocolog(C),
    sh_join([C, ' --local -s ', F1, ' 2>&1'], Cmd1),
    shell(Cmd1, Out1, Rc1),
    check('the program ends with the uncaught error', Rc1, 2),
    has('a failure: the clause, then the goal', 'main/0: Goal fail failed', Out1),
    has('the goal that raised is the $(G)', 'ERROR: In:\nERROR:   $fail\n', Out1),
    ( sub_atom(Out1, _, _, _, '$det_') -> Own1 = shown ; Own1 = hidden ),
    check('the backtrace hides the engine''s own goals', Own1, hidden),
    sh_join([C, ' --local -s ', F2, ' 2>&1'], Cmd2),
    shell(Cmd2, Out2, _),
    has('a choice point left: the goal as it exited',
        'main/0: Goal p(1) succeeded with a choice point', Out2),
    has('the goal that raised is the $(G), as it exited', 'ERROR: In:\nERROR:   $p(1)\n', Out2),
    ( sub_atom(Out2, _, _, _, '$det_') -> Own2 = shown ; Own2 = hidden ),
    check('and hides its exit', Own2, hidden),
    %% and G@M whose M is no module, the G@M the goal that raised
    atom_concat(D, '/atmodule.pl', F3),
    fixture(F3, [ 'main :- M = 3, @(writeln(x), M).' ]),
    sh_join([C, ' --local -s ', F3, ' 2>&1'], Cmd3),
    shell(Cmd3, Out3, _),
    has('a G@M whose M is no module', 'main/0: Type error: `module\' expected, found `3\' (an integer)', Out3),
    has('the goal that raised is the G@M', 'ERROR: In:\nERROR:   @(writeln(x),3)\n', Out3),
    %% and the determinism errors of swipl's other kinds, a program's ball
    forall(member(K-W-S, [ property-fail-'Procedure foo/0 called from a deterministic procedure failed',
                           property-nondet-'Procedure foo/0 called from a deterministic procedure succeeded with a choicepoint',
                           guard-fail-'Procedure foo/0 failed after $-guard',
                           guard_in_caller-fail-'Procedure foo/0 failed after $-guard in caller' ]),
           ( atomic_list_concat([D, '/det_', K, '_', W, '.pl'], F4),
             format(atom(L4), 'main :- throw(error(determinism_error(foo/0, det, ~w, ~w), _)).', [W, K]),
             fixture(F4, [L4]),
             sh_join([C, ' --no-backtrace --local -s ', F4, ' 2>&1'], Cmd4),
             shell(Cmd4, Out4, _),
             atomic_list_concat(['a determinism error of kind ', K, ', ', W], Label4),
             has(Label4, S, Out4) )),
    %% and one that is no `det' one is no sentence of swipl's
    atom_concat(D, '/det_semidet.pl', F5),
    fixture(F5, [ 'main :- throw(error(determinism_error(foo/0, semidet, fail, property), _)).' ]),
    sh_join([C, ' --no-backtrace --local -s ', F5, ' 2>&1'], Cmd5),
    shell(Cmd5, Out5, _),
    has('a determinism error that is no det one', 'Unknown error term: determinism_error(foo/0,semidet,fail,property)', Out5),
    shl(['rm -rf ', D]).

%% ---- a term of shared halves in a report (4.9.0) ----------------------------
%%
%% N cells may stand for a tree of 2^N parts. A backtrace shows 240 characters of
%% a goal and a message 500 of a culprit, and through 4.8.1 each was written whole
%% before it was cut: the stack limit ended `l(X) :- l([X|X]).' and the report of
%% it was never finished. swipl's prints a term of the backtrace to a depth.
shared_halves :-
    section('a report of a term whose tree is past counting ends'),
    scratch(D),
    cocolog(C),
    atom_concat(D, '/half.pl', F),
    fixture(F, [ 'l(X) :- l([X|X]).',
                 't(0, a) :- !.', 't(N, f(X, X)) :- M is N - 1, t(M, X).',
                 'u :- t(60, T), v(T, end).', 'v(_, _) :- atom_length(_, _).',
                 'w :- X = g(X, Y), t(60, Y), v(X, end).',
                 'x :- t(3, T), throw(T).', 'y :- t(17, T), atom_length(T, _).',
                 'c :- X = f(X), v(X, end).', 'n :- numlist(1, 300, L), v(L, end).' ]),
    forall(member(G-Say, [ 'l(a)'-'Stack limit (19.1Mb) exceeded', u-'v(f(f(', w-'@(v(S_1,end),[S_1=g(S_1,f(',
                           x-'Unknown message: f(f(f(a,a),f(a,a)),f(f(a,a),f(a,a)))', y-'atom_length(f(f(f(',
                           c-'@(v(S_1,end),[S_1=f(S_1)])', n-'v([1,2,3,4,5,6,7,8,9,10,', n-' ...' ]),
           ( sh_join(['COCOLOG_STACK_LIMIT=20000000 ', C, ' --backtrace --local run ', F, ' "', G, '" 2>&1'], Cmd),
             shell(Cmd, Out, Rc, 20000),
             atomic_list_concat([G, ' ends'], Ends), check(Ends, Rc, 2),
             has(Say, Say, Out) )).

%% ---- a search the stack limit stops (3.32.0) -------------------------------
%%
%% swipl's `stack_limit' flag: how many bytes a search may hold before it
%% is stopped with error(resource_error(stack), _) (test/files/stack_limit.pl
%% holds the flag and the stops to swipl). What swipl cannot be held to
%% here: the uncaught error's first line and print_message/2's, swipl's own,
%% which it writes from the dict it makes the context and cocolog from the
%% flag (COMPAT.md); COCOLOG_STACK_LIMIT, the process's default; a green
%% task's machine, which takes the program's limit; and a heap of garbage
%% that passes the limit, which the step collects and goes on from with
%% the inferences it had.
stack_limit_said :-
    section('a search the stack limit stops is said with swipl''s line'),
    scratch(D),
    cocolog(C),
    atom_concat(D, '/deep.pl', F1),
    fixture(F1, [ 'foo(N) :- N1 is N + 1, foo(N1), true.',
                  'main :- set_prolog_flag(stack_limit, 20000000), foo(0).' ]),
    sh_join([C, ' --no-backtrace --local -s ', F1, ' 2>&1'], Cmd1),
    shell(Cmd1, Out1, Rc1),
    check('the program ends with the uncaught error', Rc1, 2),
    has('uncaught, swipl''s first line', 'ERROR: -s main: Stack limit (19.1Mb) exceeded', Out1),
    forall(member(Lim-Size, [50000-'48Kb', 300000000-'0.3Gb', 1073741824-'1.0Gb']),
           ( atomic_list_concat([D, '/thrown', Lim, '.pl'], Ft),
             format(atom(Lt), 'main :- set_prolog_flag(stack_limit, ~w), throw(error(resource_error(stack), _)).', [Lim]),
             fixture(Ft, [Lt]),
             sh_join([C, ' --no-backtrace --local -s ', Ft, ' 2>&1'], Cmdt),
             shell(Cmdt, Outt, _),
             atomic_list_concat(['ERROR: -s main: Stack limit (', Size, ') exceeded'], Want),
             atomic_list_concat(['uncaught, the limit in swipl''s sizes: ', Size], Labelt),
             has(Labelt, Want, Outt) )),
    atom_concat(D, '/said.pl', F2),
    fixture(F2, [ 'foo(N) :- N1 is N + 1, foo(N1), true.',
                  'say(L) :- set_prolog_flag(stack_limit, L), print_message(error, error(resource_error(stack), _)).',
                  'main :- set_prolog_flag(stack_limit, 20000000), catch(foo(0), E, true), print_message(error, E),',
                  '        say(1073741824), say(50000), say(300000000).' ]),
    sh_join([C, ' --no-backtrace --local -s ', F2, ' 2>&1'], Cmd2),
    shell(Cmd2, Out2, _),
    check('print_message/2, the limit as it stands in swipl''s sizes', Out2,
          'ERROR: Stack limit (19.1Mb) exceeded\nERROR: Stack limit (1.0Gb) exceeded\nERROR: Stack limit (48Kb) exceeded\nERROR: Stack limit (0.3Gb) exceeded'),
    atom_concat(D, '/env.pl', F3),
    fixture(F3, [ 'foo(N) :- N1 is N + 1, foo(N1), true.',
                  'main :- current_prolog_flag(stack_limit, L), writeln(L), catch(foo(0), error(E, _), true), writeln(E).' ]),
    sh_join(['COCOLOG_STACK_LIMIT=30000000 ', C, ' --no-backtrace --local -s ', F3, ' 2>&1'], Cmd3),
    shell(Cmd3, Out3, _),
    check('COCOLOG_STACK_LIMIT is the process''s default', Out3, '30000000\nresource_error(stack)'),
    %% what the stacks held, the context's dict (5.3.0), in kilobytes
    atom_concat(D, '/held.pl', F31),
    fixture(F31, [ 'foo(N) :- N1 is N + 1, foo(N1), true.',
                   'bar(N) :- ( true ; true ), N1 is N + 1, bar(N1), true.',
                   'main :- set_prolog_flag(stack_limit, 4000000), said(foo(0)), said(bar(0)).',
                   'said(G) :- catch(G, error(resource_error(R), C), true), dict_pairs(C, T, Ps), pairs_keys(Ps, Ks), writeln(R-T-Ks),',
                   '    X is C.globalused + C.localused + C.trailused, ( X >= C.stack_limit -> writeln(over) ; writeln(X) ),',
                   '    ( C.choicepoints > 1000 -> writeln(many) ; writeln(few) ), writeln(C.stack_limit).' ]),
    sh_join([C, ' --no-backtrace --local -s ', F31, ' 2>&1'], Cmd31),
    shell(Cmd31, Out31, _),
    check('the context is swipl''s dict of what they held', Out31,
          'stack-stack_overflow-[choicepoints,globalused,localused,stack_limit,trailused]\nover\nfew\n3906\nstack-stack_overflow-[choicepoints,globalused,localused,stack_limit,trailused]\nover\nmany\n3906'),
    atom_concat(D, '/envflag.pl', F4),
    fixture(F4, [ 'main :- current_prolog_flag(stack_limit, L), writeln(L).' ]),
    sh_join(['COCOLOG_STACK_LIMIT=lots ', C, ' --no-backtrace --local -s ', F4, ' 2>&1'], Cmd4),
    shell(Cmd4, Out4, _),
    check('one that is no number is swipl''s 1 GB', Out4, '1073741824'),
    atom_concat(D, '/green.pl', F5),
    fixture(F5, [ 'foo(N) :- N1 is N + 1, foo(N1), true.',
                  'main :- set_prolog_flag(stack_limit, 30000000),',
                  '        async_run(( go(current_prolog_flag(stack_limit, _), F1), await(F1, R1), writeln(R1),',
                  '                    go(foo(0), F2), catch(await(F2, _), error(E, _), true), writeln(E) )).' ]),
    sh_join([C, ' --no-backtrace --local -s ', F5, ' 2>&1'], Cmd5),
    shell(Cmd5, Out5, _),
    check('a green task''s machine takes the program''s limit, and is stopped by it', Out5,
          'current_prolog_flag(stack_limit,30000000)\nresource_error(stack)'),
    %% a heap of garbage past the limit, in a fresh machine whose heap is
    %% small: a step's growth past the limit stops the run, the step
    %% collects, and the run goes on with the inferences it had, as a run
    %% under no limit counts them
    Garbage = [ 'g(0) :- !.',
                'g(N) :- numlist(1, 300000, _), N1 is N - 1, g(N1).',
                'count :- statistics(inferences, I0), g(40), statistics(inferences, I1), D is I1 - I0, writeln(D).' ],
    atom_concat(D, '/garbage.pl', F6),
    append(Garbage, [ 'main :- set_prolog_flag(stack_limit, 20000000), count.' ], L6),
    fixture(F6, L6),
    atom_concat(D, '/garbage_free.pl', F6f),
    append(Garbage, [ 'main :- count.' ], L6f),
    fixture(F6f, L6f),
    sh_join([C, ' --no-backtrace --local -s ', F6, ' 2>&1'], Cmd6),
    shell(Cmd6, Out6, _),
    sh_join([C, ' --no-backtrace --local -s ', F6f, ' 2>&1'], Cmd6f),
    shell(Cmd6f, Out6f, _),
    check('a heap of garbage past the limit is collected, its inferences the same', Out6, Out6f),
    %% HOW FAR A SEARCH GETS under 20 MB, each in a fresh machine: a heap of
    %% garbage stays near the limit (the collector waits for no more, the
    %% heap grows no further: a doubling would take it to 32 MB, where the
    %% collector's floor is); a recursion stops at about 40 bytes a level and
    %% one leaving a choice point a level, 72 bytes and the tracer's 24 of it
    %% counted, at about 240 (82 098 levels on 3.32.0), within a tenth: the
    %% choice stack's growth at 65 536 frames takes the room the limit
    %% leaves, and the growth after it, the stacks some 23 MB, stops the
    %% search -- a doubling would have let it run on to 31 MB and 108 659
    %% levels, where the heap's own collection asked; and a heap grown under
    %% a larger limit holds a search to the lowered one, the collector due
    %% at it from the set on. A level's cells are the engine's to change,
    %% and a change that moves them moves these bounds with it.
    Depth = [ 'deep(N) :- nb_setval(d, N), N1 is N + 1, deep(N1), true.',
              'cps(N) :- nb_setval(c, N), h, N1 is N + 1, cps(N1).',
              'h. h.',
              'junk(0) :- !.',
              'junk(N) :- numlist(1, 3000, _), N1 is N - 1, junk(N1).',
              'within(Name, X, Lo, Hi) :- ( X >= Lo, X =< Hi -> R = ok ; R = X ), writeln(Name-R).' ],
    atom_concat(D, '/depth.pl', F7),
    append(Depth, [ 'main :- set_prolog_flag(stack_limit, 20000000),',
                    '        junk(5000), statistics(globalcap, C3), within(junk_cap, C3, 0, 25000000),',
                    '        catch(deep(0), error(resource_error(stack), _), true), nb_getval(d, D1), within(deep, D1, 250000, 750000),',
                    '        catch(cps(0), error(resource_error(stack), _), true), nb_getval(c, D2), within(cps, D2, 74000, 90000).' ], L7),
    fixture(F7, L7),
    sh_join([C, ' --no-backtrace --local -s ', F7, ' 2>&1'], Cmd7),
    shell(Cmd7, Out7, _),
    check('a heap of garbage, a recursion and choice points, each held near the limit', Out7,
          'junk_cap-ok\ndeep-ok\ncps-ok'),
    atom_concat(D, '/lowered.pl', F8),
    append(Depth, [ 'main :- set_prolog_flag(stack_limit, 400000000), \\+ \\+ ( numlist(1, 8000000, L), length(L, _) ),',
                    '        statistics(globalcap, C0), set_prolog_flag(stack_limit, 20000000),',
                    '        catch(deep(0), error(resource_error(stack), _), true), nb_getval(d, D1), within(deep_lowered, D1, 250000, 750000),',
                    '        junk(5000), statistics(globalcap, C1), ( C1 =:= C0 -> writeln(cap_kept) ; writeln(C0-C1) ).' ], L8),
    fixture(F8, L8),
    sh_join([C, ' --no-backtrace --local -s ', F8, ' 2>&1'], Cmd8),
    shell(Cmd8, Out8, _),
    check('a heap grown under a larger limit holds a search to the lowered one', Out8,
          'deep_lowered-ok\ncap_kept'),
    %% CHOICE POINTS HELD, then a recursion: 60 000 of them and the heap
    %% they keep are some 16 MB of the 20, and the recursion after them
    %% gets the rest, some 104 000 levels -- where each collection waits for
    %% the heap that the trail and the choice frames leave it
    %% (`coco-room-left'), not for 20 MB of heap, which would let it run on
    %% to some 260 000 and the stacks to 26 MB; beside an explicit
    %% collection, and beside a limit lowered with them held
    atom_concat(D, '/held.pl', F9),
    append(Depth, [ 'mk(0, G) :- !, call(G).',
                    'mk(N, G) :- h, N1 is N - 1, mk(N1, G).',
                    'collected :- set_prolog_flag(stack_limit, 20000000),',
                    '        catch(mk(60000, (garbage_collect, deep(0))), error(resource_error(stack), _), true),',
                    '        nb_getval(d, D), within(collected, D, 94000, 115000).',
                    'lowered :- catch(mk(60000, (set_prolog_flag(stack_limit, 20000000), deep(0))), error(resource_error(stack), _), true),',
                    '        nb_getval(d, D), within(lowered, D, 94000, 115000).' ], L9),
    fixture(F9, L9),
    sh_join([C, ' --no-backtrace --local run ', F9, ' collected 2>&1'], Cmd9),
    shell(Cmd9, Out9, _),
    check('a collection beside choice points held waits for the heap they leave', Out9,
          'collected-ok'),
    sh_join([C, ' --no-backtrace --local run ', F9, ' lowered 2>&1'], Cmd9b),
    shell(Cmd9b, Out9b, _),
    check('a limit lowered beside choice points held leaves the heap what they leave', Out9b,
          'lowered-ok'),
    %% CHOICE POINTS AND A HEAP OF GARBAGE: what the search holds nears the
    %% limit, and the room a collection waits for shrinks with every one by
    %% the share of the garbage the search keeps; it waits for a sixteenth
    %% of the limit at the least, and the search is stopped after some 100
    %% collections, where with no least it took some 220 (swipl 9.0.4 takes
    %% 223 for this search under 1 GB, cocolog 277)
    atom_concat(D, '/churn.pl', F10),
    append(Depth, [ 'g :- numlist(1, 300, _).',
                    'cpsj(N) :- h, g, N1 is N + 1, cpsj(N1).',
                    'main :- set_prolog_flag(stack_limit, 20000000), statistics(heap_collections, G0),',
                    '        catch(cpsj(0), error(resource_error(stack), _), true),',
                    '        statistics(heap_collections, G1), G is G1 - G0, within(churn, G, 0, 150).' ], L10),
    fixture(F10, L10),
    sh_join([C, ' --no-backtrace --local -s ', F10, ' 2>&1'], Cmd10),
    shell(Cmd10, Out10, _),
    check('choice points beside a heap of garbage are stopped in some 100 collections', Out10,
          'churn-ok'),
    shl(['rm -rf ', D]).

%% A RULE A MODULE QUALIFIES HAS NO GUARD (3.19.2, swipl's): `foo:(p, g =>
%% b)' is a clause of `,'/2 and refused so, where through 3.19.1 the store
%% peeled the qualifier and split the guard after all. swipl says a second
%% line, where its boot file defines `,'/2, which test/files/ cannot hold.
qualified_guard_said :-
    section('a qualified single-sided rule''s guard is refused, a clause of '',''/2'),
    scratch(D),
    atom_concat(D, '/qguard.pl', F),
    fixture(F, [ 'foo:(p, g => a).',
                 'main :- ( catch(clause(p, _), _, fail) -> writeln(stored) ; writeln(none) ).' ]),
    cocolog(C),
    sh_join([C, ' --no-backtrace --local -s ', F, ' 2>&1'], Cmd),
    shell(Cmd, Out, _),
    has('the load says the permission error', 'No permission to modify static procedure `(\',\')/2\'', Out),
    has('and stores nothing', none, Out),
    shl(['rm -rf ', D]).

%% ---- a portray goal that throws ends write_term/2 (3.54.0) -------------------
%%
%% Its text kept, its ball raised, and no full stop or newline after it:
%% swipl 9.0.4's write_term/2 under fullstop(true) says its foreign predicate
%% `did not clear exception' and the catch around it binds nothing (COMPAT.md),
%% so this is held to cocolog's own answer
portray(zq_throw) :- write(before), throw(zq_boom).

portray_stops :-
    section('a portray goal that throws ends write_term/2'),
    with_output_to(atom(A1), catch(write_term(f(zq_throw), [portray(true), fullstop(true), nl(true)]),
                                   E1, true)),
    check('its text is kept, and no full stop or newline after it', A1, 'f(before'),
    check('and its ball is raised', E1, zq_boom).

%% ---- read_file_to_codes/2 has no ceiling of its own (3.62.2) ----------------
%%
%% Through 3.62.1 a file past 16 MiB FAILED, as a missing file does: a
%% ceiling from before the engine had a stack limit, and a program that read
%% a snapshot of 21 MB was told nothing (another project's report). The
%% file's codes are a list, three heap cells a code, and are asked of the
%% stack limit as a list a C row builds is: before a byte is read where no
%% text of that many bytes could fit, and by the count once the bytes are
%% read, each error(resource_error(stack), _) with no cell built -- which
%% the heap's own size says here, a limit passed in the building being
%% raised too, a step later, by the engine. A buffer refused is
%% error(resource_error(memory), _). A missing file and a directory fail,
%% as they did. The list is built where it stands, three cells a code in
%% one growth (through 3.62.1 four, consed from the end).
%%
%% The files are SPARSE (dd's seek): their size is all that is asked of the
%% disk, and what is read from one is NUL bytes. Each read is a child's, so
%% that the 430 MB a list of 17 million codes takes are not this process's.
file_no_ceiling :-
    section('read_file_to_codes/2 has no ceiling of its own: the stack limit\'s'),
    scratch(D),
    cocolog(C),
    atom_concat(D, '/read.pl', F),
    fixture(F, [ 'main :- current_prolog_flag(argv, [_, File|_]),',
                 '        statistics(globalcap, G0),',
                 '        (   catch(read_file_to_codes(File, Cs), error(E, _), true)',
                 '        ->  (   var(E) -> length(Cs, N), last(Cs, L), writeln(read(N, L))',
                 '            ;   statistics(globalcap, G1),',
                 '                ( G1 =:= G0 -> Heap = as_it_was ; Heap = grown ),',
                 '                writeln(E-Heap)',
                 '            )',
                 '        ;   writeln(failed)',
                 '        ).' ]),
    fnc_sparse(D, past, 17825797, Past),
    fnc_sparse(D, two, 2097152, Two),
    fnc_sparse(D, one, 1048576, One),
    fnc_sparse(D, big, 268435456, Big),
    fnc_read(C, '', F, Past, T1),
    check('a file of 17 MiB, past the old ceiling, is its 17825797 codes', T1, 'read(17825797,0)'),
    fnc_read(C, 'COCOLOG_TEXT_UNITS=bytes ', F, Past, T2),
    check('and its 17825797 bytes under text_units = bytes', T2, 'read(17825797,0)'),
    fnc_read(C, 'COCOLOG_STACK_LIMIT=33554432 ', F, Two, T3),
    check('2 MiB of codes under a limit of 32 MB: resource_error(stack), and no cell built', T3,
          'resource_error(stack)-as_it_was'),
    fnc_read(C, 'COCOLOG_STACK_LIMIT=33554432 COCOLOG_TEXT_UNITS=bytes ', F, Two, T4),
    check('the same of its bytes', T4, 'resource_error(stack)-as_it_was'),
    %% THREE CELLS A CODE: a MiB of codes is 24 MiB of list, which a limit
    %% of 32 holds; consed with a cell for each code beside its list cell,
    %% as through 3.62.1, it was 32 and did not fit
    fnc_read(C, 'COCOLOG_STACK_LIMIT=33554432 ', F, One, T5),
    check('a MiB of codes under the same limit is read: three cells a code', T5, 'read(1048576,0)'),
    fnc_read(C, '', F, Big, T6),
    check('256 MiB under swipl\'s 1 GB: resource_error(stack)', T6, 'resource_error(stack)-as_it_was'),

    %% what is no file to read is a failure still
    atom_concat(D, '/none', None),
    yes_no(read_file_to_codes(None, _), Y7),
    check('a missing file fails, as it did', Y7, no),
    yes_no(read_file_to_codes(D, _), Y8),
    check('and so does a directory', Y8, no),

    %% A CHARACTER A CODE: bytes that are UTF-8 beside bytes that are
    %% none, each of those a code of its own (U+DC00 and the byte) -- a
    %% continuation byte after a whole character, a character cut short by
    %% the file's end
    atom_concat(D, '/marks', Marks),
    write_file_from_codes(Marks, [0'a, 0xDCC3, 0xDCA9, 0xDC80, 0xDCE2, 0xDC82, 0xDCAC,
                                  0xDCF0, 0xDC9F, 0xDC98, 0xDC80, 0'z, 0xDCE2, 0xDC82]),
    read_file_to_codes(Marks, Cs9),
    check('a character a code, and a byte that is no UTF-8 a code of its own', Cs9,
          [0'a, 0xE9, 0xDC80, 0x20AC, 0x1F600, 0'z, 0xDCE2, 0xDC82]),

    %% THE LIST AS THE ENGINE'S WALKS MEET IT: a code stands in its list
    %% cell's own argument, where a list consed the usual way refers to a
    %% cell beside it. One of each, through unification, the order, the
    %% copy, the sorts, text, the store, a global, a setarg/3 undone -- and
    %% again with a collection every 2000 cells, each put through a
    %% freeze's materialisation first
    atom_concat(D, '/walks.pl', W),
    fixture(W, [ ':- dynamic kept/1.',
                 'ok(N, G) :- ( catch(G, _, fail) -> true ; writeln(differs(N)) ).',
                 'main :- current_prolog_flag(argv, [_, F|_]),',
                 '    numlist(0, 400, Ns),',
                 '    findall(C, ( member(N, Ns), C0 is (N * 7919) mod 0x10FFF + 1,',
                 '                 ( C0 >= 0xD800, C0 =< 0xDFFF -> C = 0''q ; C = C0 ) ), Cs),',
                 '    write_file_from_codes(F, Cs), read_file_to_codes(F, A),',
                 '    findall(X, member(X, Cs), B),',
                 '    ok(eq, A == B), ok(unify, A = B), ok(compare, compare(=, A, B)),',
                 '    ok(copy, ( copy_term(A, A2), A2 == B )),',
                 '    ok(msort, ( msort(A, SA), msort(B, SB), SA == SB )),',
                 '    ok(sort4, ( sort(0, @>=, A, RA), sort(0, @>=, B, RB), RA == RB )),',
                 '    ok(atom, ( atom_codes(At, A), atom_codes(Bt, B), At == Bt )),',
                 '    ok(reverse, ( reverse(A, R1), reverse(R1, A3), A3 == B )),',
                 '    ok(assert, ( assertz(kept(A)), kept(K), K == B )),',
                 '    ok(global, ( nb_setval(k, A), nb_getval(k, G), G == B )),',
                 '    ok(findall, ( findall(A, true, [FA]), FA == B )),',
                 '    ok(write, ( term_to_atom(A, TA), term_to_atom(B, TB), TA == TB )),',
                 '    ok(variant, ( A =@= B, subsumes_term(A, B) )),',
                 '    ok(univ, ( A =.. UA, B =.. UB, UA == UB )),',
                 '    garbage_collect, ok(collected, A == B),',
                 '    ok(setarg, ( read_file_to_codes(F, A4), setarg(1, A4, zz), A4 = [zz|T4], B = [_|TB4], T4 == TB4 )),',
                 '    ok(undone, ( read_file_to_codes(F, A6), ( setarg(1, A6, zz), fail ; true ), A6 == B )),',
                 '    ok(many, ( findall(Z, ( between(1, 200, _), read_file_to_codes(F, Z) ), Zs), last(Zs, ZL), ZL == B )),',
                 '    writeln(same).' ]),
    atom_concat(D, '/walks.bin', WB),
    fnc_read(C, '', W, WB, T14),
    check('a list read is a list consed, to every walk of the engine', T14, same),
    fnc_read(C, 'COCOLOG_GC_CELLS=2000 COCOLOG_KMAT=2 ', W, WB, T15),
    check('and with a collection every 2000 cells, materialised first', T15, same),

    %% A BUFFER REFUSED, under an address-space ceiling: with no stack
    %% limit, 1 GiB is asked for and not given; with swipl's limit, the
    %% file is refused before anything is asked for
    shell('uname -s', Sys, _),
    (   Sys == 'Darwin'
    ->  format("   SKIP (macOS does not enforce ulimit -v)~n", [])
    ;   fnc_sparse(D, giant, 1073741824, Giant),
        fnc_read(C, 'ulimit -v 600000; COCOLOG_STACK_LIMIT=0 ', F, Giant, T10),
        check('a buffer the system refuses: resource_error(memory)', T10, 'resource_error(memory)-as_it_was'),
        fnc_read(C, 'ulimit -v 600000; ', F, Giant, T11),
        check('and under the limit the file is refused before its buffer is asked for', T11,
              'resource_error(stack)-as_it_was'),
        %% WHAT NO READING COULD FIT is asked by the unit: under a limit of
        %% 2 GB, 256 MiB of bytes are 6 GB of list whatever they hold, and
        %% 256 MiB of text may be 64 million characters, which fit -- so
        %% its buffer is asked for, and here refused
        fnc_read(C, 'ulimit -v 250000; COCOLOG_STACK_LIMIT=2147483648 COCOLOG_TEXT_UNITS=bytes ', F, Big, T12),
        check('256 MiB of bytes under 2 GB: refused before the buffer', T12, 'resource_error(stack)-as_it_was'),
        fnc_read(C, 'ulimit -v 250000; COCOLOG_STACK_LIMIT=2147483648 ', F, Big, T13),
        check('256 MiB of text under 2 GB may fit: its buffer is asked for', T13,
              'resource_error(memory)-as_it_was')
    ),
    shl(['rm -rf ', D]).

fnc_sparse(D, Name, Bytes, Path) :-
    atomic_list_concat([D, '/', Name], Path),
    sh_join(['dd if=/dev/zero of=', Path, ' bs=1 count=0 seek=', Bytes, ' 2>/dev/null'], Cmd),
    shell(Cmd, _, _).

fnc_read(C, Env, F, File, Text) :-
    sh_join([Env, C, ' --no-backtrace --local -s ', F, ' -- ', File, ' 2>&1'], Cmd),
    shell(Cmd, Text, _).

