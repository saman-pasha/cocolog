%% The whole suite.
%%
%%     cocolog -s test/run.pl                 everything
%%     cocolog -s test/run.pl -- solve        one .cicili case
%%     cocolog -s test/run.pl -- groups       one .pl case
%%
%% `make test' is the first line. THE RUNNER IS A COCOLOG SCRIPT, like every
%% case it runs: it stands on library(process) for the children and prints
%% the same forty-eight lines test/run.sh printed, each with its seconds.
%%
%% Two kinds of case:
%%
%%   .cicili   seven test BINARIES -- term syntax solve module state zigurat
%%             shared -- each transpiled by Cicili from test/<c>.cicili and
%%             built through tools/cc, then run; the last line of what it
%%             prints is GREEN, SKIP, or the failure, and it counts only
%%             from a binary that exited 0 (`binary_verdict/3').
%%   .pl       every other case, `cocolog -s test/<c>.pl' from this checkout
%%             root: THE EXIT CODE IS THE VERDICT, 0 exactly when its main
%%             proved, which checks_done withholds on any red check; a line
%%             beginning SKIP at column 0 is a skip. test/prelude.pl says
%%             what a case is made of.
%%
%% The database cases SKIP when there is no server, because "no server here"
%% and "the backend is wrong" are different findings. To run them, raise a
%% ZiguratIP server and compile the schema into its home first:
%%
%%   export ZIGURATIP_HOME=/path/to/ZiguratIP/home
%%   make schema
%%   $ZIGURATIP_HOME/bin/ziguratip &
%%
%% COUNT THE SKIPs. `red: 0' is printed over a run where nothing happened as
%% happily as over a real one -- read the case lines, not the last one.
%%
%% THE ENVIRONMENT THE CASES NEED IS SET HERE, once: COCOLOG_LIBRARY with
%% this checkout's library/ FIRST and whatever the caller had behind it (a
%% suite must not go green about somebody else's httpd.pl, and a path
%% somebody exported on purpose must not be thrown away), and tools/cc on
%% PATH, because Cicili names `gcc' -- `clang' on Darwin -- outright and the
%% shims there are how that name reaches the wrappers that carry each
%% platform's flags. The .cicili binaries used to be built with whatever the
%% bare name resolved to, which is how they came to fail on a Mac beside a
%% `make' that succeeded.

:- use_module('test/prelude.pl').

main :-
    root(Root),
    environment(Root),
    ( getenv('CICILI', Cicili) -> true ; getenv('HOME', H), atom_concat(H, '/cicili', Cicili) ),
    atom_concat(Cicili, '/cicili.lisp', Lisp),
    (   exists_file(Lisp)
    ->  true
    ;   format("cocolog: set CICILI to a Cicili checkout (looked in ~w)~n", [Cicili]), halt(1)
    ),
    ( getenv('SBCL', Sbcl) -> true ; Sbcl = sbcl ),
    ( current_prolog_flag(argv, [_, Only|_]) -> true ; Only = all ),
    cicili_cases(Only, Cicili, Sbcl, Red0),
    pl_cases(Only, Red0, Red),
    format("~nred: ~w~n", [Red]),
    Red =:= 0.

environment(Root) :-
    atom_concat(Root, '/library', Lib),
    (   getenv('COCOLOG_LIBRARY', Old), Old \== ''
    ->  sh_join([Lib, ':', Old], Path)
    ;   Path = Lib
    ),
    setenv('COCOLOG_LIBRARY', Path),
    atom_concat(Root, '/tools/cc', CC),
    ( getenv('PATH', OldPath) -> sh_join([CC, ':', OldPath], NewPath) ; NewPath = CC ),
    setenv('PATH', NewPath).

%% ---- the .cicili cases -------------------------------------------------------

cicili_names([term, syntax, solve, module, state, zigurat, shared]).

%% NAMING ONE CASE runs only it; a name that is not a .cicili case belongs to
%% the .pl loop below, and this loop runs nothing at all.
cicili_cases(Only, Cicili, Sbcl, Red) :-
    cicili_names(All),
    ( Only == all -> Cases = All ; memberchk(Only, All) -> Cases = [Only] ; Cases = [] ),
    cicili_each(Cases, Cicili, Sbcl, 0, Red).

%% `printf '%-10s '': a blank after a name that passes the width too, which
%% a column stop (format's since 3.33.0) would not leave
padded(Name, Width) :-
    atom_length(Name, L), Pad is max(1, Width - L),
    length(Spaces, Pad), maplist(=(0' ), Spaces), atom_codes(Blank, Spaces),
    format("~w~w", [Name, Blank]).

cicili_each([], _, _, Red, Red).
cicili_each([C|Cs], Cicili, Sbcl, Red0, Red) :-
    padded(C, 11),
    root(Root),
    %% Cicili takes the directory it starts in as where its own library
    %% lives, so it is run from its own checkout with the target named
    %% absolutely. --release, as the Makefile builds the interpreter: without
    %% it Cicili compiles -g -O0, and a test binary would prove the engine
    %% in a build nobody ships.
    sh_join(['cd ', Cicili, ' && ', Sbcl, ' --script cicili.lisp --release ', Root, '/test/', C, '.cicili 2>&1'], Build),
    build_ceiling(Ms),
    shell(Build, BuildOut, BuildRc, Ms),
    (   BuildRc =:= 0
    ->  sh_join([Root, '/test/cocolog_', C, '_test 2>&1'], Run),
        shell(Run, Out, RunRc),
        last_line(Out, Last),
        %% the exit status is half the verdict (`binary_verdict/3' in the
        %% prelude): a binary that said GREEN and then died is red, and
        %% the line says how it ended
        binary_verdict(Out, RunRc, V),
        (   V == green -> format("GREEN~n", []), Red1 = Red0
        ;   V == skip -> format("SKIP~n", []), Red1 = Red0
        ;   RunRc =\= 0 -> format("~w (exit status ~w)~n", [Last, RunRc]),
                          fail_lines(Out), Red1 is Red0 + 1
        ;   format("~w~n", [Last]), fail_lines(Out), Red1 is Red0 + 1
        )
    ;   build_failed(BuildRc, Ms),
        atom_codes(BuildOut, BCs), codes_lines(BCs, BL), tail_lines(5, BL, Tail),
        forall(member(L, Tail), ( atom_codes(LA, L), format("~w~n", [LA]) )),
        Red1 is Red0 + 1
    ),
    cicili_each(Cs, Cicili, Sbcl, Red1, Red).

%% A BUILD HAS A CEILING OF ITS OWN, ten minutes. The prelude's shell/3
%% gives a child two, and run 40975575257's Intel Mac, a slow runner of its
%% kind, met them in the four builds that compile the engine -- solve,
%% module, state, shared -- where the PR's run of the same tree 45 minutes
%% earlier built and ran all seven in 259 s. proc_run/4 kills a child at
%% its ceiling and hands back what it printed, which there ended on clang's
%% command line with no error after it. Seven builds at ten minutes each
%% still fit the CI suite step's 150.
build_ceiling(600000).

%% the build's exit status goes on its line: 124 is proc_run/4's kill at the
%% ceiling (coreutils' number), so a build that ran out of time says so
%% (through 2.14.1 the line read BUILD FAILED either way)
build_failed(124, Ms) :- !,
    S is Ms // 1000,
    format("BUILD FAILED (exit status 124: stopped at its ~w s ceiling)~n", [S]).
build_failed(Rc, _) :-
    format("BUILD FAILED (exit status ~w)~n", [Rc]).

last_line(Text, Last) :-
    atom_codes(Text, Cs),
    ( codes_lines(Cs, Ls), Ls \== [], last(Ls, L) -> atom_codes(Last, L) ; Last = '' ).

%% A FAILED CHECK'S DETAIL GOES WITH ITS FAIL LINE: the lines right after
%% it that begin with a space -- check/3's `got' and `want', and what a
%% case prints under them (test/tutorials.pl's last four lines of a
%% lesson, where a must/3 names both answers) -- eight at most a check,
%% for the first five checks. Through 3.48.2 the FAIL lines alone were
%% kept: run 42461896352's Intel Mac said `FAIL tutorials/library/54-async'
%% and nothing of what the lesson said, and the case was green when run
%% again alone, so nothing was left to find the cause by
fail_lines(Text) :-
    atom_codes(Text, Cs), codes_lines(Cs, Ls), fail_blocks(Ls, 5, Out),
    forall(member(L, Out), ( atom_codes(LA, L), format("~w~n", [LA]) )).

fail_blocks(_, 0, []) :- !.
fail_blocks([], _, []).
fail_blocks([L|Ls], K, Out) :-
    (   L = [0'F, 0'A, 0'I, 0'L|_]
    ->  detail_lines(Ls, 8, Ds, Rest), K1 is K - 1,
        append([L|Ds], Out1, Out), fail_blocks(Rest, K1, Out1)
    ;   fail_blocks(Ls, K, Out)
    ).

%% a line that begins with a space (code 32) is the check's detail
detail_lines([L|Ls], N, [L|Ds], Rest) :-
    N > 0, L = [32|_], !, N1 is N - 1, detail_lines(Ls, N1, Ds, Rest).
detail_lines(Ls, _, [], Ls).

%% A SKIPPED CASE'S REASON, its first SKIP line, under the case's line and
%% indented (tools/ci/verdict.sh takes a case's line for its verdict and
%% what follows it for its detail). The line alone said `httpd-tls  SKIP
%% 120s' on GitHub's Intel Mac (CI run 42109468644), and the case ran green
%% alone at once after, so the reason was gone
skip_reason(Text) :-
    atom_codes(Text, Cs), re_lines('^SKIP', Cs, Ls),
    ( Ls = [L|_] -> atom_codes(LA, L), format("    ~w~n", [LA]) ; true ).

%% A CASE THAT DID NOT END ON ITS OWN RED -- it raised, or a goal of it
%% failed -- has no FAIL line for what went wrong: a raise's last line is
%% the engine's, the foot of the backtrace, and the error is above it. Its
%% last lines go after its line, indented, so a run nobody can repeat (a
%% CI runner's) names the error: run 40942980399's flowdebug said only
%% `ERROR: run with --backtrace to see those.' and was green when run again
%% alone
raised_tail('RED', _) :- !.
raised_tail(_, '') :- !.
raised_tail(_, Text) :-
    atom_codes(Text, Cs), codes_lines(Cs, Ls), tail_lines(20, Ls, Tail),
    forall(member(L, Tail), ( atom_codes(LA, L), format("   | ~w~n", [LA]) )).

%% ---- the .pl cases -------------------------------------------------------------
%%
%% Each drives the built PROGRAM rather than a test binary. They run last
%% because they are the slowest and because everything above them has to be
%% right for them to mean anything.
%%
%%   files   the Files module, run against SWI-Prolog and compared line for line
%%   trace   the four-port tracer, run against SWI-Prolog's and compared
%%           port for port
%%   journal a run's portal calls journalled and a replay answered from
%%           them: nothing done twice, every divergence where it happens
%%   vacuum  the reclaim pass: the verb in both arrangements, and the gate
%%           on the vacuum_kb builtin
%%   repl    the toplevel, piped: SWI's answer shapes, one session one
%%           world, and a session's writes read by a second process
%%   script  `-s FILE': load a script, prove main, and say so in the
%%           EXIT CODE -- 0 exactly when main proved
%%   tunnel  the Zeytun reader behind a hostname-routing edge -- the local
%%           rehearsal of the Cloudflare tunnel in colab/COLAB.md
%%   tensors model parameters as Vector<Double> rows: the table on the
%%           wire, the paged tensor page over HTTP, the chunk fallback
%%   http    HTTP/1.1 as a grammar, held to written-out answers and to curl
%%   curl    the client half, over cicili's libcurl binding
%%   engine  the engine's COMPLEXITY: a timeout at a hundred-fold margin
%%   errors  what cocolog RAISES: the catch frame a later throw re-entered,
%%           a throw out of findall/forall/aggregate_all, atomic_list_concat
%%           past its buffer, and a clause too long for a row
%%   meter   `call_metered/4': a goal under a ceiling, and WHAT IT COST
%%   os      library(os), each answer held to the shell's own
%%   thread  threads that share nothing and channels that copy
%%   httpd   the server half: routing, the four ways a static file server
%%           leaks, keep-alive, the pool, pages that reach the knowledge base
%%   websocket  RFC 6455: frames and the handshake against the RFC's own
%%           bytes, sessions against an httpd page, two at once in a pool,
%%           and wss://
%%   tcp     the socket seam, and one process reaching another
%%   colab   the notebook and the scripts beside it, without a VM
%%   crypto  ZiguratIP's cryptography and its CA as cocolog predicates
%%   tutorials  all the tutorial files, as tests -- every claim a must/3
%%   lint    cocolint over the calibration corpus
%%   groups  twelve interpreters sharing four machine STATES
%%   distribute  one query shared through the store (3.79.0): a turn's
%%           answers as rows of its transaction, a split read back in
%%           Prolog's order, workers killed -9, and `work --split'
%%   replicate  a knowledge base whole, from one store into another
%%           (3.81.0): dump and restore byte for byte, a damaged file
%%           refused, and a query that finishes on the replica after its
%%           pool, its follower and its store are lost
%%   standby  a store's standby, every commit held first (3.82.0): a
%%           primary killed mid-work, promote, a fenced old primary and
%%           its rejoin; a delta of what changed; an outbox delivered at
%%           least once; a dead worker's machine and rows
%%   ruler   one interpreter writing the KNOWLEDGE BASE while eight read it
%%   store-lock  an embedded store one process's at a time: four writers
%%           at once, the holder named, a waiter in its turn, and a
%%           damaged store said to be
%%   store-kill  a cocolog killed in the middle of its work (4.0.2), at a
%%           chosen write into its store and at any moment: the next one
%%           finds the store of before or of after, and nothing between
%%   rollback  what a rollback takes from the store it takes from the program;
%%           a run_isolated/2's transaction is its own; a disk that refuses a
%%           commit, and the dispatcher, the visitor and the turn after it (4.2.0);
%%           and the program's text is as it was, random changes held to a
%%           model (4.2.1)
%%   writers  several sessions that write one predicate at the same moment
%%           (4.3.0): facts, jobs, counters, a server's visitors; the ball
%%           that refuses a commit; the clauses' order against a model; what a
%%           file consulted again writes. Embedded, and over the wire
%%   turns   a suspended machine's turns ending inside a findall/3, a
%%           forall/2 and their kin (4.2.1): the answers `run' finds, and
%%           what they write written once
pl_names([files, trace, backtrace, cyclic, window, journal, vacuum, repl, script, tunnel, reconsult, tensors,
          'torch-graph', 'torch-grad', 'torch-replay', tensorflow, library, bigint,
          'zigurat-lib', tcp, engine, errors, gc, meter, thread, process, text, regex, os, signal, async, kbs, http,
          curl, ray, clay, stream, numpy, opencv, hex, astar, andpar, serialize, flowchart, flowdebug, httpd, 'httpd-tls', websocket, crypto,
          cowork,
          tls, 'zigurat-tls', tutorials, colab, lint, static, argv, string, units, langs, tokens,
          directives, groups, distribute, replicate, standby, ruler, template, rationals, 'store-lock', 'store-kill', rollback, turns, writers, libcocolog, dicts, tabling, attvar]).

pl_cases(Only, Red0, Red) :-
    pl_names(All),
    ( Only == all -> Cases = All ; memberchk(Only, All) -> Cases = [Only] ; Cases = [] ),
    ( exists_file(cocolog) -> Binary = yes ; Binary = no ),
    pl_each(Cases, Binary, Red0, Red).

pl_each([], _, Red, Red).
pl_each([C|Cs], Binary, Red0, Red) :-
    padded(C, 11),
    sh_join(['test/', C, '.pl'], File),
    get_time(T0),
    (   Binary == no, C \== colab
    ->  Verdict = 'SKIP (build cocolog first)', Out = ''
    ;   \+ exists_file(File)
    ->  Verdict = 'RED: no test/<case>.pl', Out = ''
    ;   cocolog(Bin),
        sh_join([Bin, ' -s ', File, ' 2>&1'], Cmd),
        proc_run(Cmd, 3600000, OutCs, Rc),
        chomp(OutCs, Body), atom_codes(Out, Body),
        (   re_match('(^|\n)SKIP', OutCs) -> Verdict = 'SKIP'
        ;   Rc =:= 0 -> Verdict = 'GREEN'
        ;   Verdict = 'RED'
        )
    ),
    get_time(T1), Secs is round(T1 - T0),
    %% and how long it took, because a suite that is slow in one case and
    %% says nothing about which is a suite nobody times twice
    (   Verdict == 'GREEN' -> format("GREEN  ~ws~n", [Secs]), Red1 = Red0
    ;   sub_atom(Verdict, 0, _, _, 'SKIP') -> format("SKIP   ~ws~n", [Secs]), skip_reason(Out), Red1 = Red0
    ;   last_line(Out, Last), format("~w  ~ws~n", [Last, Secs]), fail_lines(Out),
        raised_tail(Last, Out), Red1 is Red0 + 1
    ),
    pl_each(Cs, Binary, Red1, Red).
