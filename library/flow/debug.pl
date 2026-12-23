%% library(flow/debug) -- what a query DID, drawn over the flowchart of what
%% it can do: the path it took, where it failed, the values that crossed
%% -- as an SVG for a person and an XML for an agent.
%%
%%     :- use_module(library(flow/debug)).
%%
%%     flow_debug(+Goal, +Base, +Options)          Base.svg and Base.xml
%%     flow_debug(+Goal, +Base, +Options, -Run)    and the run as a term
%%     flow_why(+Run, -Whys)                       why it failed (dbgwhy.pl)
%%     flow_why(+Run, -Whys, +Options)             own(all|Files): whose calls
%%                                                 it explains
%%     flow_why_call(+Run, +S, -Why)               why the call made at S failed
%%     flow_why_furthest(+Whys, -Path)             where a failed search got
%%                                                 furthest (dbgwhy.pl)
%%     flow_why_raised(+Run, -Raised)              the calls an exception
%%                                                 ended and the failure it
%%                                                 answered (dbgwhy.pl)
%%     flow_why_raised(+Run, -Raised, +Options)    own(...), and chose(C) and
%%                                                 caught(K): the branch a
%%                                                 choice took to raise it, the
%%                                                 exception a catch took
%%     flow_when(+Goal, +Cond, +Options, -When)    the first step at
%%                                                 which Cond holds (dbgwhen.pl)
%%     flow_diff(+RunA, +RunB, -Diff)              two runs compared: the same
%%                                                 inputs answered differently,
%%                                                 deepest first (dbgdiff.pl)
%%     flow_diff_text(+Diff, +PA, +PB, -Text)      the same as text
%%     flow_profile_text(+Profile, -Text)          profile(P) as text (dbgprof.pl)
%%     flow_steps_text(+Profile, -Text)            the window's steps by
%%                                                 what took them (dbgprof.pl)
%%     flow_callers_text(+Callers, -Text)          callers(C) as text
%%     flow_repeats_text(+Repeats, -Text)          repeats(R) as text
%%     flow_time_text(+Time, -Text)                time(T) as text (dbgprof.pl)
%%     flow_profile_merge(+RowLists, -P, -C, -R)   windows' profile_rows added
%%                                                 up (dbgprof.pl)
%%     flow_profile_merge(+RowLists, -P, -C, -R, -T)  and their time
%%     flow_run_end(+Goal, +Options, -End)         how the run ends, the probe
%%                                                 alone
%%     flow_run_time(+Goal, +Options, -RunTime)    each predicate's self time
%%                                                 over the WHOLE run, the
%%                                                 probe alone under a clock
%%                                                 read at every step (1.15.0)
%%     flow_run_time_text(+RunTime, -Text)         the same as text (dbgprof.pl)
%%     flow_debug_windows(+Goal, +Base, +Options, -Windows)
%%                                                 windows(N) windows along
%%                                                 one run, each by a process
%%                                                 of its own (below)
%%
%% The run flow_debug/4 hands back:
%%
%%     run(How, At, Answers, window(From, To), Calls, Bindings, Diverged, Journal)
%%
%% How the run ended -- answer, false, limit, exception(Ball), halt(Code),
%% error(Message), or diverged(I, Want, Got) where a replay left its
%% journal -- at step At, Answers the step of each answer; Calls
%% a call(S, Name/Arity, Depth, Parent, Box, Panel, Clauses, In, Out, Fate)
%% for each call the window saw (library/flow/dbgmatch.pl); Bindings an
%% x(I, Port, S, Name, Value, Box) for each value that crossed into a
%% variable the source names (library/flow/dbgdraw.pl); Diverged false, or
%% diverged(ProbeEnd, ReplayEnd); Journal none, or journal(Entries), each
%% entry j(I, Module, Name/Arity, CallText, Outcome) as the probe wrote it.
%%
%%     cocolog -s tools/flow/debug.pl -- GOAL FILE BASE [OPTION ...]
%%
%% Goal is a call of a predicate the program defines; its arguments, bound
%% or not, are its call pattern, and the chart is library(flow/chart)'s for
%% that pattern. Options:
%%
%%     source(File)     the program (required)
%%     until(Where)     end (default): the run's first answer, its failure or
%%                      its exception; answer(K): its K-th answer
%%     window(N)        the steps recorded, up to where the run stops
%%                      being explained (2000); a run that short is
%%                      recorded whole
%%     from(I), to(J)   the window by its steps instead
%%     discs(N)         how many crossings are numbered on the picture (24),
%%                      the last before the window closes
%%     text(N)          a value is written whole up to N characters (60)
%%     view(View)       flow (default): the chart, the run drawn over it;
%%                      tree: the calls themselves, a row each
%%     names(Names)     ['X'=X, ...]: the goal's variables by name
%%     timeout(Ms)      for each run of the program (600000)
%%     journal(Bool)    false (default), or true: the probe journals every
%%                      portal call it makes and the replay is answered
%%                      from the journal (below)
%%     journal_file(F)  the journal kept in F (and journal(true)); without
%%                      it the journal is a temporary file, deleted after
%%     txt(Bool)        false (default), or true: Base.txt as well, the run
%%                      one line a call -- its step, the goal at its
%%                      Call, how it ended, the clauses it entered, its box
%%                      and where that box is written, :LINE:COL in the file
%%                      a `% file:' line names once (dbgtext.pl): the
%%                      cheapest view of a run for an agent
%%     cache(Dir)       the chart kept in Dir and built once for a call
%%                      pattern of a file: Base.xml is then the <run> alone,
%%                      naming the chart's XML (below; needs library(sha))
%%     embed(Dir)       the program runs over the store in Dir, as
%%                      `cocolog --embed Dir' runs it; kb(Name) the
%%                      knowledge base of it (below)
%%     places(P)        an answer, not a choice: P is bound to where each
%%                      box and clause of the chart is written, an assoc of
%%                      its id (p2.c1.g2, p2.c1) to FILE:LINE:COL
%%     profile(P)       an answer too: P is bound to where the window's
%%                      steps went, each predicate's calls and the
%%                      steps spent inside them (dbgprof.pl)
%%     callers(C)       answers too (1.11.10, dbgprof.pl): each predicate's
%%     repeats(R)       callers, the goals asked more than once, and the
%%     profile_rows(Rs) window as rows windows are added up from
%%     time(T)          an answer too (1.13.3, dbgprof.pl): where the
%%                      window's TIME went, each predicate's inclusive and
%%                      self time -- the probe runs under a clock read at
%%                      every step of the window, untraced, and the
%%                      replay says whose each step was
%%     svg(Bool)        true (default), or false: Base.svg is not drawn
%%     xml(Bool)        true (default), or false: Base.xml is not written;
%%                      with both false the values that crossed are not
%%                      worked out either, the run's Bindings are [], and a
%%                      window costs its matching, its facts and what is
%%                      asked of it (1.11.10: 100 000 steps of the
%%                      sample program, 31 s where all of it took 73)
%%     own(Whose)       whose failed calls the why explains, on the picture,
%%                      in the XML and in Base.txt: chart (the default), a
%%                      call with a panel; all, a call of any predicate with
%%                      clauses; or Files, a file or a list, the predicates
%%                      they hold clauses of as well (1.11.4: a program of
%%                      several files debugged from a small top file has a
%%                      panel for the top's predicates alone)
%%
%% NOTHING HERE SLOWS THE RUN IT EXPLAINS (DESIGN-flow.md 9). The program
%% runs twice, each time in a child process of its own that reads it
%% afresh -- so what the first run asserted, or set as a global, cannot
%% change the second: a PROBE, untraced at full speed, learns how the run
%% ends and at which step; a REPLAY goes untraced at full speed to
%% the window's first step and records from there ('$trace_window'/4,
%% the engine's). The clock is the untraced run's in both, so the replay
%% must end where the probe did. Its unit is the STEP, a goal the engine
%% took: statistics/2 and call_metered/4 count INFERENCES, the steps less
%% each call of true/0 and =/2 (no inference since 1.12.2, as in SWI), and
%% each profile view says how many of a window's steps were inferences
%% (1.13.5; through 1.13.4 this library called its steps inferences).
%% One that does not end where the probe did is DIVERGED -- a
%% program that reads the time, a file or the knowledge base under --kb
%% can -- and is drawn all the same, a true recording of a run of the
%% program, under a red line that says both ends.
%%
%% DEBUG THE GOAL THE PROGRAM IS ENTERED BY, and narrow the window. Each
%% child starts afresh: it reads the program and calls Goal, and nothing ran
%% before it -- no earlier call set the globals, asserted the facts or
%% opened the streams a goal from the middle of a program may stand on. So
%% such a goal can fail in the child where it succeeds in the program: the
%% sample program's writer alone fails at step
%% 330, the language it writes having been set by the reading that comes
%% first in any real run. Give the entry goal (its own there),
%% and choose the part of its run to record with from(I) and to(J) -- the
%% steps are the untraced run's, the same in every run -- or let
%% flow_when/4 find the step at which something first holds.
%%
%% THE JOURNAL (journal(true), DESIGN-flow.md 9.2) takes what the program
%% reads out of that: the probe writes an entry for each PORTAL call it
%% makes -- the clock, the environment, a file, a stream, a process, a
%% thread, the knowledge base under --kb: a call of a module that reaches
%% the world -- with the step it was made at, its text and how it
%% went; the replay answers each from its entry and runs none of them, so
%% a file is not appended to twice, a thread not started again, and the
%% clock reads what it read. A replay that reaches a portal call at
%% another step, or another call where the journal holds one, or
%% that passes one by, stops there: How is diverged(I, Want, Got), the
%% journal's call (Want) and the replay's (Got) each portal(I, Module,
%% Name/Arity, CallText) or none. The boxes whose calls the journal
%% answered carry a mark, and the XML lists every entry.
%%
%% WHAT IS DRAWN. The chart (library(flow/chart)), with every box the run
%% reached drawn heavy, every one whose last call failed red, one that
%% raised an exception purple, and the boxes and panels it never reached
%% faded; a head that did not match is red too.
%% Numbered discs mark where a value crossed -- an argument a call was
%% given, a binding its exit made, a binding backtracking undid (hollow) --
%% and a legend under the chart lists each: the variable by its source
%% name, the value, the port, the clause and the step. view(tree)
%% draws the calls instead, a row each, deeper calls indented, a
%% recursion's middle elided.
%%
%% THE XML is the chart's, the same ids, and a <run> after its panels:
%% how the run ended and where, the window, a <call> for each call with the
%% box it is and the panel it entered, its arguments at its Call and at its
%% Exit, and every <event> in order -- a redo saying whether its call had
%% exited (exited="true": asked for another answer, the one Redo that
%% makes a call nondeterministic) or had not (a failed clause's retry,
%% which SWI's tracer prints as Redo too). So an agent can ask which goal
%% failed last, and with what.
%%
%% THE CHART, KEPT (cache(Dir)). Building the chart of a large program is
%% most of a run's cost -- the sample program's, 52 of a run's 57 seconds --
%% and the chart is most of the XML (26 MB of it). With cache(Dir) it is
%% built once for a call pattern of a file and kept in Dir as KEY.chart
%% (the graph) and KEY.xml (its XML), and a run that reads them takes 4.6
%% seconds. KEY is the sha256 of the pattern, the file's name and `cocolog
%% --version' (a new cocolog draws its own; library(flow/chart) edited
%% without a new version is not seen -- empty Dir). KEY.chart names each
%% file the chart holds a clause of with its sha256, and a file that
%% changed builds it again. Base.xml is then the run alone -- <flow
%% chart="Dir/KEY.xml" ...> with the chart's attributes, and the <run>
%% -- and its ids are the ones KEY.xml has.
%%
%% OVER A STORE (embed(Dir), kb(Name)). Without them each child runs `cocolog
%% run File Goal': the file consulted into a knowledge base of the child's
%% own. With them it runs `cocolog --embed Dir [--kb Name] query', loading
%% the file as -s does (use_module: its clauses never written through) and
%% calling the goal over what the store holds. What the run WRITES is
%% written: the probe's writes are in the store when the replay runs, and
%% stay -- debug a program that writes against a copy of its store.
%%
%% QUESTIONS OVER THE CLOCK (D4). A run that failed has WHY drawn under its
%% bindings and in the XML's <why>: each failed call of the program's own,
%% each clause it tried -- its head did not unify, or its body entered and
%% the calls it made -- down to the calls that failed with nothing of the
%% program's to say why; flow_why/2 hands the same tree back as a term.
%% Above the tree, and as <furthest> after <why> and at the foot of
%% Base.txt: WHERE IT GOT FURTHEST, at each failed call the clause whose
%% body got the most calls done, down to the call it failed at
%% (flow_why_furthest/2) -- in a search that backtracks, the last failure
%% is its last fallback's, and the cause is where it got furthest. Since
%% 1.13.7 the call a clause failed at is the one that spent the most before
%% it failed, not the last -- a clause holding a disjunction tries its
%% branches in order -- and a call that exited and failed only when asked
%% again is the trail of a later failure, shown exited (dbgwhy.pl). A run
%% that RAISED has its own (1.11.4): the calls the exception ended, from the
%% top down, and the failure it answered -- the last call that failed having
%% tried a clause before the raise, in the deepest body first -- with where
%% that got furthest and its tree (<raised> in the XML, flow_why_raised/2):
%% a compiler that gives up with an error raises because something failed.
%% Since 1.11.7, where a CHOICE made the raise -- in the then of a condition
%% that held, an else, a later branch -- the branch and every condition it
%% ran, builtins too, and the failure it answered among them; and where a
%% catch's RECOVERY raised it, the exception that catch took, told the same
%% way (flow_why_raised/3's chose(C) and caught(K), dbgwhy.pl). A throw/1,
%% which makes no call, is placed on the chart's box for it.
%% flow_when/4 answers WHEN: the first step at which a question holds,
%% asked of runs stopped part way -- a handful of them, each at full speed
%% and each a replay of the probe's journal (dbgwhen.pl says how, and what
%% "first" can mean for a question backtracking undoes).
%%
%% A WINDOW SEES THE CALLS MADE IN IT: one that began before the window
%% opened is placed in a panel of its predicate, not in its caller's
%% clause, and has no box.

:- use_module(library(process)).
:- use_module(library(stream)).
:- use_module(library(flow/chart)).
:- use_module(library(flow/dbgmatch)).
:- use_module(library(flow/dbgdraw)).
:- use_module(library(flow/dbgwhen)).
:- use_module(library(flow/dbgwhy)).
:- use_module(library(flow/dbgtext)).
:- use_module(library(flow/dbgdiff)).
:- use_module(library(flow/dbgprof)).

flow_debug(Goal, Base) :-
    flow_debug(Goal, Base, []).

flow_debug(Goal, Base, Opts) :-
    flow_debug(Goal, Base, Opts, _).

flow_debug(Goal, Base0, Opts, Out) :-
    flow_base(Base0, Base),
    flow_dbg_check(Goal, Opts, File),
    flow_dbg_spec(Goal, Spec),
    flow_dbg_chart(Spec, File, Opts, Graph, Fs, Chart),
    flow_dbg_src(File, Opts, Src),
    flow_dbg_run(Goal, Src, Opts, Run, Clock, Cpu),
    (   memberchk(cpu(CpuF), Opts) -> CpuF = Cpu ; true ),
    Run = run(_, _, Replay, _, Events, _),
    (   Replay = end(exception(_), _, _)
    ->  flow_dbg_match(Graph, Events, flow_dbg_source_bodies(File), Calls)
    ;   flow_dbg_match(Graph, Events, Calls)
    ),
    flow_dbg_names(Goal, Opts, Names),
    flow_dbg_facts(Graph, Run, Calls, Names, Opts, Facts),
    %% svg(false) and xml(false) leave a document out (1.11.10): a run's
    %% XML is a third of what a 100 000-step window costs, and a
    %% profile or BASE.txt needs neither
    (   memberchk(svg(false), Opts)
    ->  true
    ;   flow_dbg_svg(Graph, Fs, Facts, Opts, Svg),
        atom_concat(Base, '.svg', SvgFile),
        flow_write_doc(SvgFile, Svg, [])
    ),
    (   memberchk(xml(false), Opts)
    ->  (   Chart = cached(_, _, Places) -> true ; Places = none )
    ;   (   Chart = cached(CXF, CAs, Places)
        ->  flow_dbg_x_run(Facts, RunE),
            Xml = element(flow, [chart=CXF|CAs], [RunE])
        ;   flow_dbg_xml(Graph, Fs, Facts, Xml),
            Places = none
        ),
        atom_concat(Base, '.xml', XmlFile),
        flow_write_doc(XmlFile, Xml, [indent(2)])
    ),
    (   ( memberchk(txt(true), Opts) ; memberchk(places(_), Opts) )
    ->  (   Places \== none -> Places1 = Places
        ;   nonvar(Xml) -> flow_dbg_text_places_of(Xml, Places1)
        ;   flow_xml(Graph, Fs, CX),
            flow_dbg_text_places_of(CX, Places1)
        )
    ;   Places1 = none
    ),
    (   memberchk(txt(true), Opts)
    ->  flow_dbg_text(Places1, Facts, Text),
        atom_concat(Base, '.txt', TxtFile),
        open(TxtFile, write, TS),
        write(TS, Text),
        close(TS)
    ;   true
    ),
    (   memberchk(places(PO), Opts) -> PO = Places1 ; true ),
    (   memberchk(profile(PF), Opts) -> flow_dbg_profile(Facts, PF) ; true ),
    (   memberchk(callers(CF), Opts) -> flow_dbg_callers(Facts, CF) ; true ),
    (   memberchk(repeats(RF), Opts) -> flow_dbg_repeats(Facts, RF) ; true ),
    (   memberchk(time(TF), Opts) -> flow_dbg_time(Facts, Clock, TF) ; true ),
    (   memberchk(profile_rows(RowsF), Opts) -> flow_dbg_profile_rows(Facts, Clock, RowsF) ; true ),
    flow_dbg_out(Facts, Out).

%% THE PROBE ALONE (1.11.10): how the run of Goal ends and at which
%% step, end(How, At, Answers), as flow_debug/4's probe learns it --
%% a child at full speed, nothing recorded.
flow_run_end(Goal, Opts, End) :-
    flow_run_end(Goal, Opts, End, _).

%% ... and the seconds of CPU the probe took (1.13.7)
flow_run_end(Goal, Opts, End, Cpu) :-
    flow_dbg_check(Goal, Opts, File),
    flow_dbg_src(File, Opts, Src),
    (   memberchk(until(answer(K)), Opts) -> true ; K = 1 ),
    flow_option(timeout(Ms), Opts, 600000),
    flow_dbg_child(Src, Goal, [answers(K)], Ms, End0, _, cpu(_, Cpu)),
    flow_dbg_norm_end(End0, End).

%% THE WHOLE RUN'S TIME, BY PREDICATE (1.15.0, cicilang's ask: the windows
%% are a sample, "self time alone, by predicate over the whole run, would
%% serve us well"). The probe alone, a child running Goal untraced to its
%% end -- until(answer(K)) and to(J) as flow_debug/4 takes them -- under a
%% clock read at the top of EVERY step ('$trace_window'/4's run_time(R)),
%% each step's time charged to what its goal is named by, as the engine
%% reads it there: no replay, no chart, no window. RunTime is
%%
%%     run_time(End, total(Ns, Reads, ClockNs, GcNs, Gcs), Rows)
%%
%% End the probe's end(How, At, Answers); Ns the run's nanoseconds, its
%% collections' apart, Reads the steps the clock read, ClockNs what those
%% readings cost (measured as the probe began, and taken off each row),
%% GcNs and Gcs the collections; Rows an rt(Name/Arity, Steps, Self, Retry)
%% for each predicate, the most own time (Self + Retry) first: the steps
%% that took its goal, their time -- its head and the guards its clause ran
%% as it was entered (no step the clock reads: is/2 run as a guard is its
%% clause's), a builtin's whole run, findall/3's less the inner goals' own
%% -- and its RETRIES': backtracking into it for its next clause, the heads
%% tried and the guards of the clause entered. A control construct is a
%% row of its own (','/2, (;)/2, (->)/2, !/0), and `none' the steps that
%% handed a solution back. It costs a run untraced to its end once more,
%% about twice as long: a reading is some 30 ns, a step 15 to 60
flow_run_time(Goal, Opts, run_time(End, total(Ns, Reads, ClockNs, GcNs, Gcs), Rows)) :-
    flow_dbg_check(Goal, Opts, File),
    flow_dbg_src(File, Opts, Src),
    (   memberchk(until(answer(K)), Opts) -> true ; K = 1 ),
    flow_option(timeout(Ms), Opts, 600000),
    (   memberchk(to(Cap), Opts) -> WOs = [answers(K), to(Cap), run_time(_)] ; WOs = [answers(K), run_time(_)] ),
    flow_dbg_child(Src, Goal, WOs, Ms, End0, _, _, RT),
    flow_dbg_norm_end(End0, End),
    (   RT = run_time(Raw, Reads, CN, CNs, GcNs, Gcs, Rows0)
    ->  Per is CNs / max(1, CN),
        ClockNs is round(Per * Reads),
        Ns is max(0, Raw - ClockNs),
        flow_dbg_run_time_rows(Rows0, Per, Rows)
    ;   Ns = 0, Reads = 0, ClockNs = 0, GcNs = 0, Gcs = 0, Rows = []
    ).

%% THE ROWS BY PREDICATE: the engine keys a predicate of no arguments by
%% its functor where a call was in the registers and by its atom where it
%% was a term, and the two are one row; each row's readings' cost taken
%% off its steps' time, never below 0
flow_dbg_run_time_rows(Rows0, Per, Rows) :-
    findall(P-(S-N-R), member(r(P, S, N, R), Rows0), PVs0),
    keysort(PVs0, PVs),
    group_pairs_by_key(PVs, Groups),
    findall(NO-rt(P, S, Self, R),
            ( member(P-Vs, Groups),
              flow_dbg_run_time_add(Vs, 0, 0, 0, S, N, R),
              Self is max(0, round(N - Per * S)),
              NO is -(Self + R) ),
            KRs),
    keysort(KRs, SKRs),
    pairs_values(SKRs, Rows).

flow_dbg_run_time_add([], S, N, R, S, N, R).
flow_dbg_run_time_add([S1-N1-R1|Vs], S0, N0, R0, S, N, R) :-
    S2 is S0 + S1, N2 is N0 + N1, R2 is R0 + R1,
    flow_dbg_run_time_add(Vs, S2, N2, R2, S, N, R).

%% ======================================================================
%% Windows along one run (1.11.10)
%% ======================================================================
%%
%%     flow_debug_windows(+Goal, +Base, +Options, -Windows)
%%
%% windows(N) windows of window(W) steps (2000) spread along the run
%% -- over from(I) to to(J) when given, else over all of it: the K-th ends
%% at the K-th N-th of the span, so the last ends where the run does, and
%% windows the span cannot hold apart are cut to tile it -- each recorded
%% as flow_debug/4 records one (Base.K.svg, Base.K.xml and the rest of the
%% options) by a process of its own, jobs(J) of them at a time (the
%% machine's processors). Windows is windows(End, Ws): End the probe's
%% end(How, At, Answers), and Ws a window(K, BaseK, Run, Rows) for each:
%% Run as flow_debug/4 hands one back, its calls and bindings left out,
%% Rows its profile_rows (dbgprof.pl), which flow_profile_merge/4 adds up,
%% and its cpu(Probe, Before) (1.13.7): the CPU its probe took, to the
%% window's end, and its replay before the window opened, in seconds.
%% A cpu(Probe) option binds Probe to the CPU of the probe that found
%% where the run ends.
%%
%% WHAT IT COSTS: one probe learns where the run ends; then each window's
%% process runs the program twice to the window's end (its own probe and
%% the replay), at full speed, and records only its window. With
%% cache(Dir) the chart is built once, before any window's process starts,
%% and each reads it (tools/flow/debug.pl gives BASE.charts when no cache=
%% is given); without, each window's process builds its own. The profiling
%% session's point 8: windows of 100 000 steps far along the
%% sample program's runs took 71 s and 127 s each, and one at a time.
flow_debug_windows(Goal, Base0, Opts, windows(End, Ws)) :-
    flow_base(Base0, Base),
    (   memberchk(windows(N), Opts), integer(N), N >= 1 -> true
    ;   throw(error(domain_error(flow_debug_option, windows), flow_debug_windows/4))
    ),
    flow_option(jobs(J0), Opts, 0),
    (   integer(J0), J0 >= 1 -> J = J0 ; flow_dbg_cpus(J) ),
    flow_dbg_check(Goal, Opts, File),
    (   memberchk(cache(_), Opts)
    ->  flow_dbg_spec(Goal, Spec),
        flow_dbg_chart(Spec, File, Opts, _, _, _)
    ;   true
    ),
    flow_run_end(Goal, Opts, End, ECpu),
    (   memberchk(cpu(ECpuF), Opts) -> ECpuF = ECpu ; true ),
    End = end(_, At, _),
    flow_option(window(W), Opts, 2000),
    (   memberchk(from(I), Opts) -> Lo is max(1, I) ; Lo = 1 ),
    (   memberchk(to(T), Opts) -> Hi is min(T, At) ; Hi = At ),
    flow_dbg_spread(N, W, Lo, Hi, Spans),
    findall(O, ( member(O, Opts),
                 \+ memberchk(O, [windows(_), jobs(_), from(_), to(_), window(_), cpu(_)]) ),
            COpts),
    findall(t(K, Cmd, Out, Log, BK),
            ( nth1(K, Spans, F-To),
              atomic_list_concat([Base, '.', K], BK),
              tmp_file(flowwindow, Out),
              atom_concat(Out, '.log', Log),
              flow_dbg_window_cmd(Goal, BK, [from(F), to(To)|COpts], Out, Log, Cmd) ),
            Tasks),
    findall(K-Cmd, member(t(K, Cmd, _, _, _), Tasks), KCs),
    flow_dbg_jobs(KCs, J, Exits),
    findall(window(K, BK, Run, Rows),
            ( member(t(K, _, Out, Log, BK), Tasks),
              memberchk(K-X, Exits),
              flow_dbg_window_read(X, Out, Log, File, Run, Rows) ),
            Ws).

%% N spans of W steps in Lo..Hi, the K-th ending at the K-th N-th of
%% it; a span cut to begin after the one before, and an empty one dropped
flow_dbg_spread(N, W, Lo, Hi, Spans) :-
    L is Hi - Lo + 1,
    flow_dbg_spread_(1, N, W, Lo, L, Lo, Spans).

flow_dbg_spread_(K, N, _, _, _, _, []) :- K > N, !.
flow_dbg_spread_(K, N, W, Lo, L, Next, Spans) :-
    To is Lo - 1 + (K * L) // N,
    From is max(Next, To - W + 1),
    K1 is K + 1,
    (   From =< To
    ->  Spans = [From-To|Spans1], Next1 is To + 1
    ;   Spans = Spans1, Next1 = Next
    ),
    flow_dbg_spread_(K1, N, W, Lo, L, Next1, Spans1).

%% the machine's processors, library(os) asked; 2 when it cannot say
flow_dbg_cpus(J) :-
    (   catch(( use_module(library(os)), os_cpus(J0) ), _, fail), integer(J0), J0 >= 1
    ->  J = J0
    ;   J = 2
    ).

%% a window's process: `cocolog query' of the goal below, its output kept
%% in Log for the reason it gives if it fails. OVER A STORE (embed(Dir),
%% 3.0.3) it runs over a copy of it, made as the window's process starts
%% and taken away when it ends: a store is one process's at a time, and
%% jobs(J) windows run at once -- over the one store they would take turns,
%% and before 3.0.3 they wrote over each other's records in it -- and each
%% window's run begins from the store as it was. A copy of a store that ships
%% its commits to a standby ships its own there, in the store's name: it is
%% made to forget whom it has (4.2.0)
flow_dbg_window_cmd(Goal, Base, Opts0, Out, Log, Cmd) :-
    current_prolog_flag(executable, Exe),
    flow_dbg_shq(Exe, QExe),
    flow_dbg_shq(Log, QLog),
    (   select(embed(Dir), Opts0, embed(Copy), Opts)
    ->  tmp_file(flowstore, Copy),
        flow_dbg_shq(Dir, QDir),
        flow_dbg_shq(Copy, QCopy),
        atomic_list_concat(['rm -rf ', QCopy, '; cp -R ', QDir, ' ', QCopy, ' 2> ', QLog, ' && rm -f ', QCopy, '/replica && '], Pre),
        atomic_list_concat(['; x=$?; rm -rf ', QCopy, '; exit $x'], Post)
    ;   Opts = Opts0, Pre = '', Post = ''
    ),
    format(atom(G), '\\+ \\+ (use_module(library(flow/debug)), flow_dbg_window_child(~q, ~q, ~q, ~q))',
           [Goal, Base, Opts, Out]),
    flow_dbg_shq(G, QG),
    atomic_list_concat([Pre, QExe, ' query ', QG, ' > ', QLog, ' 2>&1', Post], Cmd).

%% IN THE WINDOW'S PROCESS: the window recorded, and its run -- without its
%% calls and bindings -- and its profile rows and its CPU written to Out a
%% term a line
flow_dbg_window_child(Goal, Base, Opts, Out) :-
    flow_debug(Goal, Base, [profile_rows(Rows), cpu(Cpu)|Opts], Run),
    Run = run(H, A, An, W, _, _, Dv, Jr),
    open(Out, write, S),
    format(S, '~q.~n', [run(H, A, An, W, [], [], Dv, Jr)]),
    forall(member(R, Rows), format(S, '~q.~n', [R])),
    format(S, '~q.~n', [Cpu]),
    close(S).

%% a window's process done: its run and rows, or its failure as
%% flow_debug/4's child's is reported
flow_dbg_window_read(X, Out, Log, File, Run, Rows) :-
    (   X =:= 0, exists_file(Out)
    ->  flow_dbg_read_terms(Out, [Run|Rows]),
        catch(delete_file(Out), _, true),
        catch(delete_file(Log), _, true)
    ;   (   exists_file(Log) -> read_file_to_codes(Log, Cs), atom_codes(Said, Cs) ; Said = '' ),
        catch(delete_file(Out), _, true),
        catch(delete_file(Log), _, true),
        throw(error(flow_debug_run(File, X, Said), flow_debug_windows/4))
    ).

%% K-Cmd run J at a time, each in a process of its own; K-Exit for each
flow_dbg_jobs(KCs, J, Exits) :-
    flow_dbg_jobs(KCs, [], J, [], Exits0),
    msort(Exits0, Exits).

flow_dbg_jobs([], [], _, Ex, Ex) :- !.
flow_dbg_jobs([K-Cmd|Todo], Run, J, Ex0, Ex) :-
    length(Run, NR), NR < J, !,
    proc_spawn(Cmd, Pid),
    flow_dbg_jobs(Todo, [K-Pid|Run], J, Ex0, Ex).
flow_dbg_jobs(Todo, Run, J, Ex0, Ex) :-
    (   select(K-Pid, Run, Run1), proc_wait(Pid, 0, X)
    ->  flow_dbg_jobs(Todo, Run1, J, [K-X|Ex0], Ex)
    ;   proc_sleep(100),
        flow_dbg_jobs(Todo, Run, J, Ex0, Ex)
    ).

%% ======================================================================
%% The chart, built or kept
%% ======================================================================
%%
%% WITHOUT cache(Dir) the chart is built for every run, and written into
%% the run's XML; WITH it, it is kept (the header says how). KEY.chart is
%% the graph ONE TERM A PART -- a panel, an id, a finding, where a box is
%% written: the sample program's whole graph as one term took longer to read
%% than to build, which the reader's cost per term (superlinear in its
%% size) makes so.
flow_dbg_chart(Spec, File, Opts, Graph, Fs, Chart) :-
    (   memberchk(cache(Dir), Opts)
    ->  flow_dbg_cache(Dir, Spec, File, Graph, Fs, Chart)
    ;   flow_graph(Spec, Graph, [source(File)]),
        flow_findings(Graph, Fs),
        Chart = none
    ).

flow_dbg_cache(Dir, Spec, File, Graph, Fs, cached(XF, As, Places)) :-
    flow_dbg_cache_paths(Dir, Spec, File, CF, XF),
    (   exists_file(CF), exists_file(XF),
        catch(flow_dbg_cache_read(CF, Spec, Graph, Fs, As, Places), _, fail)
    ->  true
    ;   sha_file(sha256, File, H0),
        flow_graph(Spec, Graph, [source(File)]),
        flow_findings(Graph, Fs),
        flow_xml(Graph, Fs, CX),
        CX = element(flow, As, _),
        flow_dbg_cache_tmp(Dir, XT),
        flow_write_doc(XT, CX, [indent(2)]),
        rename_file(XT, XF),
        flow_dbg_text_places_of(CX, Places),
        flow_dbg_cache_files(CX, FHs),
        %% a file changed while it was charted is not kept: the chart may
        %% be of either text, and the hash is of the new one
        (   memberchk(File-H1, FHs), H1 \== H0
        ->  true
        ;   flow_dbg_cache_tmp(Dir, CT),
            flow_dbg_cache_write(CT, Spec, FHs, Graph, Fs, As, Places),
            rename_file(CT, CF)
        )
    ).

%% EACH FILE IS WRITTEN BESIDE ITS NAME AND RENAMED IN, so a reader -- a
%% run beside this one -- sees all of it or none; KEY.chart ends with the
%% count of each part, so one cut short where a term ends is no entry
flow_dbg_cache_tmp(Dir, Tmp) :-
    tmp_file(flowcache, T0),
    file_base_name(T0, B),
    atomic_list_concat([Dir, '/', B, '.part'], Tmp).

%% KEY.chart and KEY.xml in Dir for a call pattern of a file, drawn by
%% this cocolog: `cocolog --version' is in the key, and a version is a
%% change to the binary or a library (CLAUDE.md), so a chart drawn by
%% another cocolog's library(flow/chart) is never read
flow_dbg_cache_paths(Dir, Spec, File, CF, XF) :-
    flow_dbg_sha_loaded,
    current_prolog_flag(executable, Exe),
    flow_dbg_shq(Exe, QExe),
    atom_concat(QExe, ' --version', VCmd),
    proc_run(VCmd, 60000, VCodes, _),
    atom_codes(Ver, VCodes),
    format(atom(KT), 'flow chart cache 1|~w|~q|~w', [Ver, Spec, File]),
    sha_hash(sha256, KT, Key),
    atomic_list_concat([Dir, '/', Key, '.chart'], CF),
    atomic_list_concat([Dir, '/', Key, '.xml'], XF).

%% the chart's XML a cached run names, for Goal and the options it was
%% given: none without cache(Dir)
flow_dbg_chart_xml(Goal, Opts, XF) :-
    (   memberchk(cache(Dir), Opts), memberchk(source(File), Opts)
    ->  flow_dbg_spec(Goal, Spec),
        flow_dbg_cache_paths(Dir, Spec, File, _, XF)
    ;   XF = none
    ).

%% library(sha), loaded when a cache is asked for: a cocolog built without
%% ZiguratIP has none, and refuses cache(Dir) by name
flow_dbg_sha_loaded :-
    (   catch(use_module(library(sha)), _, fail) -> true
    ;   throw(error(existence_error(library, sha), flow_debug/3))
    ).

%% every file the chart holds a clause of, with its sha256
flow_dbg_cache_files(CX, FHs) :-
    findall(F, flow_dbg_x_file(CX, F), Fs0),
    sort(Fs0, Fs),
    findall(F-H, ( member(F, Fs), sha_file(sha256, F, H) ), FHs).

flow_dbg_x_file(element(N, As, Cs), F) :-
    (   N == clause, memberchk(file=F, As)
    ;   member(C, Cs), nonvar(C), C = element(_, _, _), flow_dbg_x_file(C, F)
    ).

flow_dbg_cache_write(CF, Spec, FHs, graph(T, S, Ps, IdsA, DocsA), Fs, As, Places) :-
    assoc_to_list(IdsA, Ids),
    assoc_to_list(DocsA, Docs),
    assoc_to_list(Places, Ws),
    open(CF, write, O),
    flow_dbg_cache_put(O, flow_chart_cache(1, Spec, FHs)),
    flow_dbg_cache_put(O, h(T, S, As)),
    forall(member(P, Ps), flow_dbg_cache_put(O, p(P))),
    forall(member(I, Ids), flow_dbg_cache_put(O, i(I))),
    forall(member(D, Docs), flow_dbg_cache_put(O, d(D))),
    forall(member(F, Fs), flow_dbg_cache_put(O, f(F))),
    forall(member(W, Ws), flow_dbg_cache_put(O, w(W))),
    maplist(length, [Ps, Ids, Docs, Fs, Ws], Ns),
    flow_dbg_cache_put(O, n(Ns)),
    close(O).

%% writeq/2: quoted, so each term reads back as itself, its variables
%% shared as they were (`_G' names); with its operators, so a clause's text
%% stays a list and not a '.'/2 nest a thousand deep
flow_dbg_cache_put(O, T) :-
    writeq(O, T),
    write(O, '.\n').

%% an entry, when it is this call pattern's and its files are as they were
flow_dbg_cache_read(CF, Spec, graph(T, S, Ps, IdsA, DocsA), Fs, As, Places) :-
    flow_dbg_read_terms(CF, [flow_chart_cache(1, Spec0, FHs), h(T, S, As)|Ts]),
    format(atom(A0), '~q', [Spec0]), format(atom(A1), '~q', [Spec]), A0 == A1,
    forall(member(F-H, FHs), ( exists_file(F), sha_file(sha256, F, H1), H1 == H )),
    findall(P, member(p(P), Ts), Ps),
    findall(I, member(i(I), Ts), Ids), list_to_assoc(Ids, IdsA),
    findall(D, member(d(D), Ts), Docs), list_to_assoc(Docs, DocsA),
    findall(F, member(f(F), Ts), Fs),
    findall(W, member(w(W), Ts), Ws), list_to_assoc(Ws, Places),
    last(Ts, n(Ns)),
    maplist(length, [Ps, Ids, Docs, Fs, Ws], Ns).

%% ======================================================================
%% Where the program runs
%% ======================================================================
%%
%% Its file, and the store it opens: embed(Dir), and kb(Name) of it, as the
%% program would be run (`cocolog --embed Dir --kb Name ...'). The child
%% then LOADS the file as -s does -- use_module, its clauses muted and never
%% written through -- where `run' would consult them into the store. What
%% the run itself writes to the store is written: the probe's writes are
%% there for the replay, which then leaves the probe's run (diverged), and
%% they stay. Debug a run that writes against a copy of its store.
flow_dbg_src(File, Opts, Src) :-
    (   memberchk(embed(Dir), Opts)
    ->  ( memberchk(kb(K), Opts) -> true ; K = none ),
        Src = embedded(File, Dir, K)
    ;   Src = File
    ).

flow_dbg_src_file(embedded(File, _, _), File) :- !.
flow_dbg_src_file(File, File).

%% the child's command line, for GoalText, the driver. Over a store it is
%% `query', which writes the goal back as it was proved, and the driver's
%% goal holds the events it recorded -- 12.5 MB of them on the sample program,
%% which proc_run/4 kept as codes and threw away (reported from the
%% profiling session). Under \+ \+ the answer it writes is the goal with
%% its variables as they were: a line, whatever the run recorded (1.11.0).
flow_dbg_cmd(Src, GoalText, Cmd) :-
    current_prolog_flag(executable, Exe),
    flow_dbg_shq(Exe, QExe),
    (   Src = embedded(File, Dir, K)
    ->  format(atom(G2), '\\+ \\+ (use_module(~q), ~w)', [File, GoalText]),
        flow_dbg_shq(G2, QG), flow_dbg_shq(Dir, QD),
        (   K == none -> KA = ''
        ;   flow_dbg_shq(K, QK), atom_concat(' --kb ', QK, KA)
        ),
        atomic_list_concat([QExe, ' --embed ', QD, KA, ' query ', QG, ' 2>&1'], Cmd)
    ;   flow_dbg_shq(Src, QFile), flow_dbg_shq(GoalText, QGoal),
        atomic_list_concat([QExe, ' run ', QFile, ' ', QGoal, ' 2>&1'], Cmd)
    ).

flow_dbg_check(Goal, Opts, File) :-
    (   var(Goal) -> throw(error(instantiation_error, flow_debug/3)) ; true ),
    (   callable(Goal) -> true ; throw(error(type_error(callable, Goal), flow_debug/3)) ),
    (   memberchk(source(File), Opts) -> true
    ;   throw(error(existence_error(flow_option, source), flow_debug/3))
    ),
    (   memberchk(until(U), Opts), \+ ( U == end ; U = answer(K), integer(K), K >= 1 )
    ->  throw(error(domain_error(flow_until, U), flow_debug/3))
    ;   true
    ),
    forall(( member(O, Opts), memberchk(O, [window(_), discs(_), text(_), from(_), to(_), timeout(_)]) ),
           ( arg(1, O, V), integer(V), V >= 0 -> true
           ; throw(error(domain_error(flow_debug_option, O), flow_debug/3)) )),
    (   memberchk(view(V), Opts), \+ memberchk(V, [flow, tree])
    ->  throw(error(domain_error(flow_view, V), flow_debug/3))
    ;   true
    ),
    (   memberchk(journal(J), Opts), \+ memberchk(J, [true, false])
    ->  throw(error(domain_error(flow_debug_option, journal(J)), flow_debug/3))
    ;   true
    ),
    (   memberchk(journal_file(JF), Opts), \+ atom(JF)
    ->  throw(error(domain_error(flow_debug_option, journal_file(JF)), flow_debug/3))
    ;   true
    ),
    (   memberchk(txt(X), Opts), \+ memberchk(X, [true, false])
    ->  throw(error(domain_error(flow_debug_option, txt(X)), flow_debug/3))
    ;   true
    ),
    forall(( member(O2, Opts), memberchk(O2, [svg(_), xml(_)]) ),
           ( arg(1, O2, V2), memberchk(V2, [true, false]) -> true
           ; throw(error(domain_error(flow_debug_option, O2), flow_debug/3)) )),
    (   memberchk(own(OW), Opts),
        \+ ( OW == chart ; OW == all ; atom(OW), exists_file(OW)
           ; is_list(OW), forall(member(OF, OW), ( atom(OF), exists_file(OF) )) )
    ->  throw(error(domain_error(flow_debug_option, own(OW)), flow_debug/3))
    ;   true
    ),
    flow_dbg_check_where(Opts, flow_debug/3).

%% embed(Dir) a store that is there, kb(Name) a name of one in it (with
%% embed(Dir)), cache(Dir) a directory -- made when it is not there
flow_dbg_check_where(Opts, Who) :-
    (   Who == flow_when/4 -> Dom = flow_when_option ; Dom = flow_debug_option ),
    (   memberchk(embed(D), Opts), \+ ( atom(D), exists_directory(D) )
    ->  throw(error(existence_error(directory, D), Who))
    ;   true
    ),
    (   memberchk(kb(K), Opts)
    ->  (   atom(K) -> true ; throw(error(domain_error(Dom, kb(K)), Who)) ),
        (   memberchk(embed(_), Opts) -> true
        ;   throw(error(existence_error(flow_option, embed), Who))
        )
    ;   true
    ),
    (   memberchk(cache(C), Opts)
    ->  (   atom(C) -> true ; throw(error(domain_error(Dom, cache(C)), Who)) ),
        (   exists_directory(C) -> true
        ;   catch(make_directory(C), _, fail) -> true
        ;   throw(error(existence_error(directory, C), Who))
        )
    ;   true
    ).

%% THE CLAUSES AN EXCEPTION ENDED, READ FROM THE PROGRAM'S OWN FILES when
%% the chart does not draw them (1.11.7): the source and the files its
%% directives load, as the chart's declaration scan finds them (read.pl),
%% cocolog's own libraries not among them. Found is (Name/Arity-K)-Body for
%% each Name/Arity-K of Needed whose K-th clause the files hold, in the
%% order the files give a predicate's clauses -- the store's order for a
%% predicate one file defines.
flow_dbg_source_bodies(File, Needed, Found) :-
    absolute_file_name(File, FA),
    flow_scan_files([FA], [], Cls),
    findall(Pr, member(Pr-_, Needed), Prs0),
    sort(Prs0, Prs),
    findall(Pr-Bs, ( member(Pr, Prs), findall(B, member(c(Pr, _, _, B), Cls), Bs), Bs \== [] ), PBs),
    findall((Pr-K)-B, ( member(Pr-K, Needed), memberchk(Pr-Bs, PBs), nth1(K, Bs, B) ), Found).

%% the call pattern a goal is: an argument bound is +, unbound -, and one
%% partly bound ?
flow_dbg_spec(Goal, Spec) :-
    Goal =.. [N|As],
    findall(M, ( member(A, As), ( var(A) -> M = '-' ; ground(A) -> M = '+' ; M = '?' ) ), Ms),
    Spec =.. [N|Ms].

%% the goal's variables by name: given, or none
flow_dbg_names(_, Opts, Names) :-
    (   memberchk(names(Names), Opts) -> true ; Names = [] ).

%% ======================================================================
%% The two runs
%% ======================================================================
%%
%% run(Goal, Probe, Replay, window(From, To), Events, Journal): Probe and
%% Replay are '$trace_window'/4's end(How, Used, Answers) for each run;
%% Journal none, or journal(Entries) when the probe journalled (and the
%% replay was answered from it). Clock is none, or with time(T) asked the
%% probe's clock (1.13.3): clock(First, Last, PerReading, Ds, Gcs, Rts),
%% each step's nanoseconds from First to Last as the probe ran untraced,
%% what a reading of the clock cost, I-Ns for each collection, and
%% I-Ns-Name/Arity for each retry (1.13.7): Ns of step I's time that went
%% to backtracking into a clause frame of Name/Arity for its next clause.
%% Cpu is cpu(Probe, Before) (1.13.7): the seconds of CPU the probe's run
%% took, and those the replay took before its window opened -- how far
%% into the run, in time, the window is (none when there was no replay)

flow_dbg_run(Goal, Src, Opts, run(Goal, Probe, Replay, window(From, To), Events, Journal), Clock, Cpu) :-
    (   memberchk(until(answer(K)), Opts) -> true ; K = 1 ),
    flow_option(timeout(Ms), Opts, 600000),
    flow_option(text(TM), Opts, 60),
    flow_dbg_journal_file(Opts, JFile, Keep),
    (   JFile == none -> JR = [], JP = []
    ;   JR = [journal(record(JFile))], JP = [journal(replay(JFile))]
    ),
    (   memberchk(to(Cap), Opts) -> POpts0 = [answers(K), to(Cap)] ; POpts0 = [answers(K)] ),
    append(POpts0, JR, POpts1),
    (   memberchk(time(_), Opts)
    ->  flow_dbg_clock_option(Opts, CO), POpts = [CO|POpts1]
    ;   POpts = POpts1
    ),
    (   catch(flow_dbg_runs(Src, Goal, POpts, JP, K, TM, Ms, Opts, Probe, Replay, From, To, Events, Clock, Cpu),
              E, ( flow_dbg_journal_drop(JFile, Keep), throw(E) ))
    ->  true
    ;   flow_dbg_journal_drop(JFile, Keep), fail
    ),
    flow_dbg_journal_read(JFile, Keep, Journal).

%% THE PROBE'S CLOCK (1.13.3): the window's steps when from(I) says
%% where it begins, all of them from I; otherwise the run's last window(N),
%% which is where the window will be (flow_dbg_window/4)
flow_dbg_clock_option(Opts, time(F, K)) :-
    (   memberchk(from(I), Opts)
    ->  F is max(1, I), K = 0
    ;   flow_option(window(W), Opts, 2000),
        F = 1, K is max(1, W)
    ).

%% the probe, and the replay of the window it decides
flow_dbg_runs(Src, Goal, POpts, JP, K, TM, Ms, Opts, Probe, Replay, From, To, Events, Clock, cpu(PT, RO)) :-
    flow_dbg_child(Src, Goal, POpts, Ms, Probe0, PEs, cpu(_, PT)),
    (   memberchk(time(_, _), POpts) -> flow_dbg_clock(PEs, Clock) ; Clock = none ),
    flow_dbg_norm_end(Probe0, Probe),
    Probe = end(_, Used, _),
    flow_dbg_window(Opts, Used, From, To),
    (   From =< To, Used >= 1
    ->  append([from(From), to(To), answers(K), text(TM)], JP, ROpts),
        flow_dbg_child(Src, Goal, ROpts, Ms, Replay0, Events, cpu(RO, _)),
        flow_dbg_norm_end(Replay0, Replay)
    ;   Replay = Probe, Events = [], RO = none
    ).

%% the clock's events, as '$trace_window'/4 writes them, as one term: the
%% steps(I, Ds) come in order, a thousand steps each
flow_dbg_clock(PEs, clock(First, Last, Per, Ds, Gcs, Rts)) :-
    (   PEs = [time(First, Last, N, Ns)|Rest]
    ->  Per is Ns / max(1, N),
        findall(D0, member(steps(_, D0), Rest), DLs),
        append(DLs, Ds),
        findall(I-G, member(gc(I, G), Rest), Gcs),
        findall(I-R-P, member(retry(I, R, P), Rest), Rts)
    ;   First = 1, Last = 0, Per = 0.0, Ds = [], Gcs = [], Rts = []
    ).

%% a divergence's CallTexts as atoms: the child writes them as strings,
%% and they are read back here as codes
flow_dbg_norm_end(end(diverged(At, W, G), U, A), end(diverged(At, W1, G1), U, A)) :- !,
    flow_dbg_norm_side(W, W1),
    flow_dbg_norm_side(G, G1).
flow_dbg_norm_end(E, E).

flow_dbg_norm_side(portal(I, M, P, C), portal(I, M, P, CA)) :- !,
    flow_dbg_text_atom(C, CA).
flow_dbg_norm_side(S, S).

%% where the journal goes: journal_file(F), kept; journal(true), a
%% temporary file, deleted once read; or none
flow_dbg_journal_file(Opts, F, true) :-
    memberchk(journal_file(F), Opts), !.
flow_dbg_journal_file(Opts, F, false) :-
    memberchk(journal(true), Opts), !,
    tmp_file(flowjournal, F).
flow_dbg_journal_file(_, none, false).

%% the entries the probe wrote, each CallText an atom, and a temporary
%% journal deleted
flow_dbg_journal_read(none, _, none) :- !.
flow_dbg_journal_read(F, Keep, journal(Es)) :-
    (   exists_file(F)
    ->  flow_dbg_read_terms(F, Es0),
        findall(j(I, M, P, CA, O), ( member(j(I, M, P, C, O), Es0), flow_dbg_text_atom(C, CA) ), Es)
    ;   Es = []
    ),
    flow_dbg_journal_drop(F, Keep).

flow_dbg_journal_drop(none, _) :- !.
flow_dbg_journal_drop(_, true) :- !.
flow_dbg_journal_drop(F, false) :-
    catch(delete_file(F), _, true).

flow_dbg_text_atom(C, A) :-
    (   atom(C) -> A = C
    ;   string(C) -> atom_string(A, C)
    ;   atom_codes(A, C)
    ).

%% the window: from(I) and to(J) as given, else the last window(N)
%% steps up to where the run stopped
flow_dbg_window(Opts, Used, From, To) :-
    flow_option(window(W), Opts, 2000),
    (   memberchk(to(J), Opts) -> To is min(J, Used) ; To = Used ),
    (   memberchk(from(I), Opts) -> From is max(1, I)
    ;   From is max(1, To - W + 1)
    ).

%% THE PROGRAM RUN IN A CHILD: `cocolog run File Goal', where the goal is
%% the window and the writing of what it found, a term a line, into a file
%% this process reads back. `run' consults the file into a knowledge base
%% of its own, which is what makes a replay the run the probe was -- or,
%% over a store (embed(Dir)), `cocolog --embed Dir query' of the file
%% loaded and the goal (flow_dbg_cmd/3).
flow_dbg_child(Src, Goal, WOpts, Ms, End, Events) :-
    flow_dbg_child(Src, Goal, WOpts, Ms, End, Events, _).

%% ... and Cpu, cpu(Open, Total): the child's run in seconds of its CPU
%% clock where its window opened (none: a probe) and in all (1.13.7)
flow_dbg_child(Src, Goal, WOpts, Ms, End, Events, Cpu) :-
    flow_dbg_child(Src, Goal, WOpts, Ms, End, Events, Cpu, _).

%% ... and with run_time(_) among WOPTS, RunTime: what it was bound to, a
%% line of its own after the CPU's (1.15.0), `none' without
flow_dbg_child(Src, Goal, WOpts, Ms, End, Events, Cpu, RunTime) :-
    tmp_file(flowdebug, Out),
    Driver = ( use_module(library(stream)),
               '$trace_window'(Goal, [cpu(CO, CT)|WOpts], Es, E),
               open(Out, write, S),
               format(S, '~q.~n', [E]),
               format(S, '~q.~n', [cpu(CO, CT)]),
               ( memberchk(run_time(RT0), WOpts) -> format(S, '~q.~n', [RT0]) ; true ),
               forall(member(X, Es), format(S, '~q.~n', [X])),
               close(S) ),
    format(atom(GoalText), '~q', [Driver]),
    flow_dbg_cmd(Src, GoalText, Cmd),
    proc_run(Cmd, Ms, OutCodes, Exit),
    (   Exit =:= 0, exists_file(Out)
    ->  flow_dbg_read_terms(Out, [End, Cpu|Rest]),
        (   memberchk(run_time(_), WOpts), Rest = [RunTime|Events] -> true
        ;   RunTime = none, Events = Rest
        ),
        catch(delete_file(Out), _, true)
    ;   catch(delete_file(Out), _, true),
        atom_codes(Said, OutCodes),
        flow_dbg_src_file(Src, File),
        throw(error(flow_debug_run(File, Exit, Said), flow_debug/3))
    ).

flow_dbg_read_terms(File, Ts) :-
    open(File, read, S),
    read_term(S, T, []),
    flow_dbg_read_rest(T, S, Ts),
    close(S).

flow_dbg_read_rest(end_of_file, _, []) :- !.
flow_dbg_read_rest(T, S, [T|Ts]) :-
    read_term(S, T1, []),
    flow_dbg_read_rest(T1, S, Ts).

%% an argument for /bin/sh, in single quotes, each quote in it '\''
flow_dbg_shq(A, Q) :-
    atomic_list_concat(Parts, '''', A),
    atomic_list_concat(Parts, '''\\''''', Inner),
    atomic_list_concat(['''', Inner, ''''], Q).
