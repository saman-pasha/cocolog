%% argv: the engine flag, and library(main) over it.
%%
%% TWO HALVES, AND THE FIRST IS THE ONE THAT COULD NOT BE FAKED.
%% `current_prolog_flag(argv, V)' is answered by lib/library.cicili out of
%% main()'s own argv, and the rule is that `--' ends cocolog's arguments and
%% everything after belongs to the program. There has to be a separator
%% because `run FILE GOAL' reads the LAST argument as the goal: without one,
%% `run p.pl main --check' would try to prove `--check'. So the cases below
%% check what a program REACHES, never what the parser did.
%%
%% The second half is library/main.pl, whose guided parsing tutorial 38
%% covers. What is here and not there is UNGUIDED parsing -- the mode a
%% program gets when it defines no opt_type/3 -- which a lesson that defines
%% one cannot demonstrate from inside itself.
%%
%%     cocolog -s test/argv.pl        from the checkout root
%%
%% Every check IS a child, since what is pinned is a command line.

:- use_module('test/prelude.pl').

main :-
    scratch(D),
    the_flag(D), canonical_goal(D), unguided(D), main0(D), a_tool(D), dash_s(D), the_halt(D), the_version,
    shl(['rm -rf ', D]),
    checks_done.

%% `cocolog --local run FILE GOAL ...', both streams, as text
ran(Args, Got) :- sh_join(['--local run ', Args, ' 2>&1'], A), cocolog_run(A, Got, _).

the_flag(D) :-
    section('the flag'),
    atom_concat(D, '/av.pl', F),
    fixture(F,
            [ 'show :- current_prolog_flag(argv, [_Exe|A]), write(A), nl.',
              'os   :- current_prolog_flag(os_argv, V), length(V, N), write(N), nl.',
              'head :- current_prolog_flag(argv, [E|_]),',
              '        current_prolog_flag(executable, E2),',
              '        ( E == E2 -> write(same) ; write(differ) ), nl.' ]),
    sh_join([F, ' show -- --check --fix file.pl'], A1), ran(A1, G1),
    check('the tail after -- reaches the program', G1, '[--check,--fix,file.pl]'),
    sh_join([F, ' show'], A2), ran(A2, G2),
    check('no -- means an empty tail', G2, '[]'),
    sh_join([F, ' show --'], A3), ran(A3, G3),
    check('-- with nothing after it is also empty', G3, '[]'),
    %% THE ONE THAT MATTERS: an argument that reads as a cocolog option must
    %% NOT be eaten by cocolog's own option loop. If this fails, --embed would
    %% open a store the program meant to name as a file.
    sh_join([F, ' show -- --local --embed /nope --kb x'], A4), ran(A4, G4),
    check('cocolog''s own options pass through untouched', G4, '[--local,--embed,/nope,--kb,x]'),
    %% and a goal-shaped argument does not become the goal
    sh_join([F, ' show -- os'], A5), ran(A5, G5),
    check('an argument is not mistaken for the goal', G5, '[os]'),
    sh_join([F, ' head'], A6), ran(A6, G6),
    check('argv''s head is the executable flag', G6, same),
    %% os_argv is the LITERAL line: cocolog --local run FILE os -- a b  = 8
    sh_join([F, ' os -- a b'], A7), ran(A7, G7),
    check('os_argv is the whole command line', G7, '8').

%% A GOAL A PROGRAM WROTE (4.0.0): `--canonical' reads the command line's
%% goal as the text an engine writes a term in, where "..." is a string; a
%% goal typed is read as a program's text is, "..." a list of codes, and the
%% flag that says otherwise is a file's. library(distribute) and
%% library(kbs) send theirs so: through 3.93.3 a string in one came out a
%% list of codes on the other side.
canonical_goal(D) :-
    section('a goal a program wrote, --canonical'),
    Goal = '''X = "ab", ( string(X) -> write(string) ; write(X) ), nl''',
    sh_join(['--local query ', Goal, ' 2>&1 | head -1'], A1), cocolog_run(A1, G1, _),
    check('a goal typed: a list of codes', G1, '[97,98]'),
    sh_join(['--local --canonical query ', Goal, ' 2>&1 | head -1'], A2), cocolog_run(A2, G2, _),
    check('--canonical: a string', G2, string),
    atom_concat(D, '/canon.pl', F),
    fixture(F, ['s("cd").', 'k(X) :- ( string(X) -> write(string) ; write(X) ), nl.']),
    sh_join(['--local --canonical run ', F, ' ''s(X), k(X), k("ef")'' 2>&1'], A3), cocolog_run(A3, G3, _),
    check('the goal''s alone: the file''s text is read as ever', G3, '[99,100]\nstring').

unguided(D) :-
    section('library(main), unguided'),
    %% NO opt_type/3 IN THIS FILE, which is the whole point of it: tutorial
    %% 38 defines one and so can never reach this branch.
    atom_concat(D, '/ug.pl', F),
    fixture(F,
            [ ':- use_module(library(main)).',
              'main(Argv) :- argv_options(Argv, P, O), msort(O, S), write(P-S), nl.' ]),
    sh_join([F, ' main -- --name=value --count 7 --flag --no-colour f.pl'], A), ran(A, G),
    check('unguided: --name=value, --name value, --flag, --no-x', G,
          '[f.pl]-[colour(false),count(7),flag(true),name(value)]').

main0(D) :-
    section('main/0 is the library''s, main/1 is yours'),
    atom_concat(D, '/m0.pl', F),
    fixture(F, [':- use_module(library(main)).', 'main(Argv) :- write(Argv), nl.']),
    sh_join([F, ' main -- one two'], A), ran(A, G),
    check('main/0 hands main/1 the tail, not the executable', G, '[one,two]'),
    %% A main/0 OF THE PROGRAM'S OWN IS THE ONE THAT RUNS, however it is
    %% started, as in swipl (4.0.0). Through 3.93.3 library(main) was no
    %% module, its clause and the program's joined, and the library's ran
    %% first: `Unknown procedure: main/1'
    atom_concat(D, '/m1.pl', F1),
    fixture(F1, [':- use_module(library(main)).', 'main :- write(own), nl.']),
    sh_join([F1, ' main -- one two'], A1), ran(A1, G1),
    check('a main/0 of the program''s own is the program''s, under run', G1, own),
    sh_join(['-s ', F1, ' -- one two 2>&1'], A2), cocolog_run(A2, G2, _),
    check('and under -s', G2, own).

a_tool(D) :-
    section('a program that ACTS on its arguments'),
    %% END TO END, because everything above could pass over a flag nothing
    %% uses. This one counts its positional files and honours -n, which is
    %% what a real tool does with argv_options/3.
    atom_concat(D, '/tool.pl', F),
    fixture(F,
            [ ':- use_module(library(main)).',
              'opt_type(n, count, integer).',
              'opt_type(count, count, integer).',
              'opt_type(v, verbose, boolean).',
              'main(Argv) :-',
              '    argv_options(Argv, Files, Opts),',
              '    ( memberchk(count(N), Opts) -> true ; N = 1 ),',
              '    ( memberchk(verbose(true), Opts) -> V = loud ; V = quiet ),',
              '    length(Files, F),',
              '    format("~w files, n=~w, ~w~n", [F, N, V]).' ]),
    sh_join([F, ' main -- -v -n 5 a.pl b.pl c.pl'], A1), ran(A1, G1),
    check('a real tool reads its own command line', G1, '3 files, n=5, loud'),
    sh_join([F, ' main --'], A2), ran(A2, G2),
    check('and its defaults are the program''s, not invented', G2, '0 files, n=1, quiet').

dash_s(D) :-
    section('`-s'' is the form to use, and here is why'),
    %% `-s FILE' IS `use_module(FILE), main' AND `run FILE main' IS A
    %% CONSULT, and the difference is not brevity: consulting WRITES THROUGH.
    %% A tool run with `run' against a real knowledge base leaves its own
    %% source in the database. This is the case that says so, and it needs a
    %% store to say it -- --embed, so no server is required.
    %%
    atom_concat(D, '/tool.pl', Tool),
    sh_join(['-s ', Tool, ' -- -v -n 5 a.pl b.pl c.pl 2>&1'], A1), cocolog_run(A1, G1, _),
    check('-s runs a program and gives it argv', G1, '3 files, n=5, loud'),
    atom_concat(D, '/kb', KB),
    atom_concat(D, '/priv.pl', Priv),
    fixture(Priv, ['tool_private_fact(1).', 'main :- write(ran), nl.']),
    sh_join(['--embed ', KB, ' -s ', Priv, ' >/dev/null 2>&1'], A2), cocolog_run(A2, _, _),
    stored(KB, S2),
    check('-s leaves the program''s clauses OUT of the store', S2, absent),
    sh_join(['--embed ', KB, ' run ', Priv, ' main >/dev/null 2>&1'], A3), cocolog_run(A3, _, _),
    stored(KB, S3),
    check('and run CONSULTS, so the same clauses land in it', S3, stored).

%% WHETHER THE PRIVATE FACT IS IN THE STORE, AND IT IS THE EXISTENCE ERROR
%% THAT TELLS US, not a failure. `query' answers `false.' and exits 0 for a
%% goal that merely fails -- its own contract, pinned at the end of this
%% file -- so a zero here does NOT mean "it proved". It means the predicate
%% was there to ask. A non-zero means there was no such procedure at all,
%% which is what an empty store answers.
%%
%% The distinction is not pedantry: read as "exits 0 when it proved", this
%% check looks like it would call a predicate DECLARED and empty `absent',
%% and it would call it `stored'. The fixture never declares one -- it
%% writes a bare `tool_private_fact(1).' -- so the case is sound, and the
%% reason it is sound is this paragraph rather than the exit code.
stored(KB, S) :-
    sh_join(['--embed ', KB, ' query "tool_private_fact(_)" >/dev/null 2>&1'], A),
    cocolog_run(A, _, Rc),
    ( Rc =:= 0 -> S = stored ; S = absent ).

%% ---- halt/0,1 is the exit status --------------------------------------------
%%
%% `halt(N)' EXITS N, from `-s', `run' and `query' alike, and `halt' is
%% `halt(0)'. Until 1.2.4 every one of them exited 1 whatever N: the engine
%% reports a halted goal as "no more solutions" and the three commands read
%% that as `main' failing. Found by test/ray.pl skipping its windowed half
%% with `halt(0)' after every check had passed, and the runner counting the
%% case RED -- a wrong exit status is the one lie a script cannot catch.
the_halt(D) :-
    section('halt/0,1 is the exit status, and what came before it is printed'),
    atom_concat(D, '/halt3.pl', H3),
    fixture(H3, ['main :- write(before), nl, halt(3), write(after), nl.']),
    sh_join(['-s ', H3, ' 2>&1'], A1), cocolog_run(A1, T1, X1),
    check('-s: halt(3) exits 3', X1, 3),
    check('and what ran before it was printed, and nothing after', T1, before),
    atom_concat(D, '/halt0.pl', H0),
    fixture(H0, ['main :- halt(0).']),
    sh_join(['-s ', H0, ' 2>&1'], A2), cocolog_run(A2, _, X2),
    check('halt(0) exits 0', X2, 0),
    atom_concat(D, '/haltbare.pl', HB),
    fixture(HB, ['main :- halt.']),
    sh_join(['-s ', HB, ' 2>&1'], A3), cocolog_run(A3, _, X3),
    check('and a bare halt is halt(0)', X3, 0),
    sh_join(['--local run ', H3, ' main 2>&1'], A4), cocolog_run(A4, T4, X4),
    check('run FILE main: halt(3) exits 3 too', X4, 3),
    check('printing what came before', T4, before),
    cocolog_run('--local query "write(q), nl, halt(4)" 2>&1', T5, X5),
    check('query: halt(4) exits 4', X5, 4),
    check('and does not call the halt `false.''', T5, q),
    %% query's own contract, unchanged: `false.' is an ANSWER and exits 0,
    %% and only a goal that threw exits 1 -- which is how stored/2 above
    %% tells absent from present, through the existence error
    cocolog_run('--local query "fail" >/dev/null 2>&1', _, X6),
    check('while a query that merely answers false. still exits 0, as it always has', X6, 0).

%% ---- --version -----------------------------------------------------------
%%
%% ON STDOUT AND ALONE, so `V=$(cocolog --version)' is the whole answer.
%% `--help' explains and goes to stderr; a version is an ANSWER, and a
%% script asking which cocolog this is should not have to redirect.
%%
%% THE SHAPE IS PINNED AND THE NUMBER IS NOT. The version goes up with
%% every change to this repository, so a case that named it would be a
%% second place to edit -- and one somebody would forget, turning a
%% release into a red suite.

the_version :-
    section('--version'),
    cocolog_run('--version 2>/dev/null', T1, X1),
    check('exits 0', X1, 0),
    has('and answers on STDOUT, with the program''s name in front', 'cocolog ', T1),
    (   atom_concat('cocolog ', N1, T1), atomic_list_concat(Parts1, '.', N1),
        length(Parts1, 3), forall(member(P1, Parts1), atom_number(P1, _))
    ->  check('three dotted numbers, and nothing else on the line', yes, yes)
    ;   check('three dotted numbers, and nothing else on the line', T1, 'cocolog X.Y.Z')
    ),
    cocolog_run('--help 2>/dev/null', T2, X2),
    check('--help exits 0 too', X2, 0),
    check('but says nothing on stdout -- it is not an answer', T2, ''),
    cocolog_run('--version 2>&1 >/dev/null', T3, _),
    check('and --version says nothing on stderr', T3, '').
