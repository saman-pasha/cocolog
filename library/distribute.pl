%% cocolog -- library(distribute): one query's search, shared by a pool of
%% workers through the store.
%%
%% COCOLOG DISTRIBUTES EXECUTION, NOT STATE. A suspended proof is a row of
%% a transactional store, and any process that reaches the store resumes
%% it a turn at a time; a busy worker splits its machine for one with
%% nothing to do (STATUS.md, 3.79.0). This library is the layer above that
%% which PLACES the work: it starts a query in a snapshot of the knowledge
%% base, raises a pool of workers -- processes against a server, from
%% anywhere that reaches it, or threads of one process over an embedded
%% store -- waits for them, reads the answers back in Prolog's order and
%% drops what the query left. The engine knows nothing of it: every verb
%% here is one `cocolog' command, and another scheduler could drive the
%% same commands.
%%
%% WHAT IT PROMISES, and what makes each true:
%%
%%   EVERY ANSWER ONCE, IN PROLOG'S ORDER. A turn's answers are rows of
%%   its own transaction, each at its place in the search tree, and the
%%   pieces a split makes cover the search once. So the list is the one
%%   findall/3 over the same knowledge base makes, however many workers
%%   found it and whichever of them died on the way.
%%
%%   EXACTLY-ONCE EFFECTS IN THE STORE, AT-LEAST-ONCE EXECUTION. A turn
%%   rolled back -- its worker killed, its connection lost -- is run
%%   again, and what the lost run would have committed never was. What a
%%   goal does OUTSIDE the store (a file, a socket, the terminal) happens
%%   once per run of its turn: make it idempotent, or keep it out of a
%%   distributed goal.
%%
%%   ONE SNAPSHOT FOR EVERY PIECE (snapshot(true), the default). The query
%%   runs in a copy of the knowledge base taken in one transaction at
%%   SNAPSHOT isolation (`cocolog copy'), named KB@NAME: every piece is a
%%   machine of the copy, so all of them read the knowledge base as it
%%   stood when the query started, whatever is written to KB meanwhile,
%%   and the copy is forgotten with the query. snapshot(false) runs in KB
%%   itself, each turn reading it as it finds it -- and a pool there works
%%   every machine KB holds, not this query's alone.
%%
%%   THE FIRST ERROR ENDS IT, where a sequential run would end:
%%   dist_findall/4 raises error(query_error(Name, Message), _), the
%%   message as the worker said it. What a piece found past it in Prolog's
%%   order is work a sequential run never did, and is no answer.
%%
%% WHAT THE WORKERS PROVE AGAINST IS THE STORE: a goal's predicates must
%% be in the knowledge base (dist_consult/2 puts a file there), not in the
%% program that calls this. An answer comes back as text a worker wrote,
%% and is read with this program's operators. An embedded store is one
%% process's at a time, so the program that calls these must not hold it
%% open itself.
%%
%% THE SURFACE. Options are a list; Name names a query (an atom, no `#'):
%%
%%   dist_findall(+Template, +Goal, -List, +Options)  start, run, answers, drop: findall/3 by a pool
%%   dist_start(+Name, +Goal, +Options)               the query, in its snapshot
%%   dist_run(+Name, +Options)                        a pool of workers until the query is done
%%   dist_step(+Name, -Outcome, +Options)             one turn by one process: finished or more
%%   dist_answers(+Name, -Answers, -End, +Options)    the answers so far, terms in Prolog's order;
%%                                                    End: finished, running(Machines), error(Message), halt(Code)
%%   dist_drop(+Name, +Options)                       the query, its pieces, its answers, its snapshot
%%   dist_copy(+To, +Options)                         the knowledge base's snapshot, into To
%%   dist_consult(+Files, +Options)                   a program into the knowledge base
%%   dist_forget(+Options)                            the knowledge base emptied
%%   dist_query(+Goal, +Options)                      one goal in the knowledge base, one process
%%   dist_up(+Options)                                is the store there? -- the SKIP probe
%%   dist_query_kb(+Name, +Options, -KB)              the knowledge base a query runs in
%%   dist_cli(+KB, +Options, -Cmd)                    the command line every verb runs
%%
%% THE OPTIONS. embed(Dir), an embedded store; else the server at host(H)
%% and port(P) ($ZIGURAT_HOST and $ZIGURAT_PORT, else 127.0.0.1:2160).
%% kb(KB), the knowledge base (main). workers(N), the pool (3). steps(S),
%% the inferences a turn runs (1000000: a turn's store work is some
%% milliseconds, and a machine earns a split by two full turns).
%% snapshot(B) (true). timeout(Secs), the pool's ceiling (600), past which
%% its workers are stopped and the query is left as it stands. log(Dir),
%% where each worker writes what it did (none).
%%
%% WHICH COCOLOG RUNS THE WORKERS: $COCOLOG's checkout if set, else this
%% very binary, as library(kbs) chooses.

:- use_module(library(process)).

%% ---- options, the binary, the command line ----------------------------------

dist_opt(Options, Key, Default, Value) :-
    Probe =.. [Key, V],
    (   memberchk(Probe, Options) -> Value = V ; Value = Default ).

dist_kb(Options, KB) :-
    dist_opt(Options, kb, main, KB).

%% the knowledge base a query runs in: its snapshot's, or KB's own
dist_query_kb(Name, Options, QKB) :-
    dist_kb(Options, KB),
    (   dist_opt(Options, snapshot, true, true)
    ->  atomic_list_concat([KB, '@', Name], QKB)
    ;   QKB = KB
    ).

%% A $COCOLOG that names no cocolog is said, never fallen back from:
%% library(kbs)'s reason.
dist_binary(Bin) :-
    (   getenv('COCOLOG', D)
    ->  atom_concat(D, '/cocolog', Bin),
        (   exists_file(Bin)
        ->  true
        ;   throw(error(existence_error(cocolog_binary, Bin),
                        'the COCOLOG environment variable names no cocolog -- unset it to use the running one'))
        )
    ;   current_prolog_flag(executable, Bin)
    ).

dist_at(Options, Host, Port) :-
    (   memberchk(host(Host), Options) -> true
    ;   getenv('ZIGURAT_HOST', Host) -> true
    ;   Host = '127.0.0.1'
    ),
    (   memberchk(port(Port), Options) -> true
    ;   getenv('ZIGURAT_PORT', Port) -> true
    ;   Port = 2160
    ).

%% one word for /bin/sh: in single quotes, each quote in it closed,
%% escaped and opened again -- a goal's text may hold any character
dist_q(X, Q) :-
    (   atom(X) -> A = X ; format(atom(A), "~w", [X]) ),
    atomic_list_concat(Parts, '\'', A),
    atomic_list_concat(Parts, '\'\\\'\'', Inner),
    atomic_list_concat(['\'', Inner, '\''], Q).

dist_cli(KB, Options, Cli) :-
    dist_binary(Bin),
    dist_q(Bin, QBin),
    dist_q(KB, QKB),
    (   memberchk(embed(Dir), Options)
    ->  dist_q(Dir, QDir),
        atomic_list_concat([QBin, ' --embed ', QDir, ' --kb ', QKB, ' '], Cli)
    ;   dist_at(Options, Host, Port),
        dist_q(Host, QHost),
        atomic_list_concat([QBin, ' --host ', QHost, ' --tcp ', Port,
                            ' --timeout 60 --kb ', QKB, ' '], Cli)
    ).

%% ONE VERB, ONE PROCESS: its output, stderr with it; a verb that did not
%% exit 0 raises process_error(Verb, exit(Status)) with what it said.
dist_do(Verb, KB, Options, Out) :-
    dist_cli(KB, Options, Cli),
    atomic_list_concat([Cli, Verb, ' 2>&1'], Cmd),
    proc_run(Cmd, 3600000, Codes, Exit),
    atom_codes(Out, Codes),
    (   Exit == 0
    ->  true
    ;   throw(error(process_error(Verb, exit(Exit)), context(_, Out)))
    ).

%% ---- the knowledge base ------------------------------------------------------

dist_up(Options) :-
    dist_kb(Options, KB),
    catch(dist_do(list, KB, Options, _), _, fail).

dist_consult([], _) :- !.
dist_consult(Files, Options) :-
    dist_kb(Options, KB),
    findall(Q, ( member(F, Files), dist_q(F, Q) ), Qs),
    atomic_list_concat(['consult'|Qs], ' ', Verb),
    dist_do(Verb, KB, Options, _).

dist_forget(Options) :-
    dist_kb(Options, KB),
    dist_do(forget, KB, Options, _).

%% ONE GOAL IN THE KNOWLEDGE BASE, one process, one transaction: succeeds
%% when it proved. The verdict is a line the goal writes, as library(kbs)
%% reads it: `query' exits 0 on a goal that failed.
dist_query(Goal, Options) :-
    dist_kb(Options, KB),
    term_to_atom(( Goal -> write(dist_proved), nl ; write(dist_refused), nl ), GA),
    dist_q(GA, QG),
    atom_concat('--canonical query ', QG, Verb),
    catch(dist_do(Verb, KB, Options, Out), _, fail),
    atom_codes(Out, Cs),
    dist_lines(Cs, Lines),
    memberchk("dist_proved", Lines).

%% THE SNAPSHOT: `cocolog copy', every clause and declaration of KB into
%% To in one transaction read at SNAPSHOT, To's own replaced
dist_copy(To, Options) :-
    dist_kb(Options, KB),
    dist_q(To, QTo),
    atom_concat('copy ', QTo, Verb),
    dist_do(Verb, KB, Options, _).

%% ---- a query -----------------------------------------------------------------

dist_name(Name) :-
    (   atom(Name), \+ sub_atom(Name, _, _, _, '#')
    ->  true
    ;   throw(error(domain_error(query_name, Name), _))
    ).

%% a name no other round has: the clock's milliseconds, a draw and a count
dist_fresh_name(Name) :-
    flag(dist_rounds, N, N + 1),
    get_time(T),
    Ms is truncate(T * 1000),
    R is random(1000000),
    format(atom(Name), "dist_~w_~w_~w", [Ms, R, N]).

dist_start(Name, Goal, Options) :-
    dist_name(Name),
    dist_kb(Options, KB),
    dist_query_kb(Name, Options, QKB),
    (   QKB == KB -> true ; dist_copy(QKB, Options) ),
    term_to_atom(Goal, GA),
    dist_q(Name, QN),
    dist_q(GA, QG),
    atomic_list_concat(['--canonical start ', QN, ' ', QG], Verb),
    dist_do(Verb, QKB, Options, _).

%% THE POOL. Against a server, a process a worker, each `work' with no
%% machine named under --split; over an embedded store, which is one
%% process's at a time, one `swarm' process and a thread a worker. A pool
%% worker stops when its knowledge base holds no machine, and the pool
%% when every worker has stopped, or at the ceiling, its workers stopped.
dist_run(Name, Options) :-
    dist_name(Name),
    dist_query_kb(Name, Options, QKB),
    dist_opt(Options, workers, 3, N),
    dist_opt(Options, steps, 1000000, Steps),
    dist_opt(Options, timeout, 600, Secs),
    dist_cli(QKB, Options, Cli),
    findall(W, ( between(1, N, I), format(atom(W), "~w_w~w", [Name, I]) ), Ws),
    atomic_list_concat([Cli, '--split --steps ', Steps, ' --answers 0 '], Pool),
    (   memberchk(embed(_), Options)
    ->  findall(P, ( member(W, Ws), dist_q(W, QW), member(P, [QW, ' - ']) ), Ps),
        atomic_list_concat(Ps, Pairs),
        (   memberchk(log(Dir), Options)
        ->  dist_q(Dir, QDir),
            atomic_list_concat([Dir, '/swarm.log'], SL), dist_q(SL, QSL),
            atomic_list_concat(['exec ', Pool, '--out ', QDir, ' swarm ', Pairs, ' > ', QSL, ' 2>&1'], Cmd)
        ;   atomic_list_concat(['exec ', Pool, 'swarm ', Pairs, ' > /dev/null 2>&1'], Cmd)
        ),
        Cmds = [Cmd]
    ;   findall(Cmd, ( member(W, Ws), dist_q(W, QW), dist_log(Options, W, To),
                       atomic_list_concat(['exec ', Pool, 'work ', QW, ' > ', To, ' 2>&1'], Cmd) ),
                Cmds)
    ),
    findall(Pid, ( member(Cmd, Cmds), proc_spawn(Cmd, Pid) ), Pids),
    get_time(T0),
    Deadline is T0 + Secs,
    dist_wait(Pids, Deadline).

%% ONE TURN of the query, by one process (`cocolog step'): steps(S)
%% inferences (1000000), the machine NAME suspended again where they run
%% out. Outcome is finished, the machine done and gone, or more, suspended
%% with work left; any other end raises, as a verb's does. A pool is
%% dist_run/2; this is for stopping a query part way, on purpose (lesson
%% 59, library(replicate)'s).
dist_step(Name, Outcome, Options) :-
    dist_name(Name),
    dist_query_kb(Name, Options, QKB),
    dist_opt(Options, steps, 1000000, Steps),
    dist_cli(QKB, Options, Cli),
    dist_q(Name, QN),
    atomic_list_concat([Cli, '--steps ', Steps, ' --answers 0 step ', QN, ' 2>&1'], Cmd),
    proc_run(Cmd, 3600000, Codes, Exit),
    (   Exit == 0 -> Outcome = finished
    ;   Exit == 2 -> Outcome = more
    ;   atom_codes(Out, Codes),
        throw(error(process_error(step, exit(Exit)), context(_, Out)))
    ).

dist_log(Options, W, To) :-
    (   memberchk(log(Dir), Options)
    ->  atomic_list_concat([Dir, '/', W, '.log'], L), dist_q(L, To)
    ;   To = '/dev/null'
    ).

dist_wait([], _).
dist_wait([Pid|Pids], Deadline) :-
    get_time(Now),
    Ms is max(0, round((Deadline - Now) * 1000)),
    (   proc_wait(Pid, Ms, _) -> true ; proc_stop(Pid) ),
    dist_wait(Pids, Deadline).

%% THE ANSWERS, from `cocolog answers NAME': every piece's rows in
%% Prolog's order, each read back as the term a worker wrote (quoted,
%% 3.80.0), up to the first error; End says how the query stands.
dist_answers(Name, Answers, End, Options) :-
    dist_name(Name),
    dist_query_kb(Name, Options, QKB),
    dist_q(Name, QN),
    atom_concat('answers ', QN, Verb),
    dist_do(Verb, QKB, Options, Out),
    atom_codes(Out, Cs),
    dist_lines(Cs, Lines0),
    exclude(==([]), Lines0, Lines),
    dist_rows(Lines, Answers, Err),
    (   last(Lines, LastCs) -> atom_codes(Last, LastCs) ; Last = '' ),
    dist_end(Err, Last, End).

dist_lines([], [[]]).
dist_lines([10|Cs], [[]|Ls]) :- !, dist_lines(Cs, Ls).
dist_lines([C|Cs], [[C|L]|Ls]) :- dist_lines(Cs, [L|Ls]).

%% `  N. TEXT' an answer, `  error: TEXT' the error that ended the query
dist_rows([], [], none).
dist_rows([L|Ls], As, Err) :-
    (   append("  error: ", Text, L)
    ->  atom_codes(Err, Text), As = []
    ;   append("  halt: halt(", Text, L), append(Code, ")", Text)
    ->  number_codes(N, Code), Err = halt(N), As = []
    ;   append("  ", Rest, L), dist_numbered(Rest, Text)
    ->  atom_codes(TA, Text),
        dist_term(T, TA),
        As = [T|As1],
        dist_rows(Ls, As1, Err)
    ;   dist_rows(Ls, As, Err)
    ).

%% an answer's text is one the engine wrote: a "..." in it is a string,
%% whatever the program's double_quotes says (4.0.0)
dist_term(T, TA) :-
    current_prolog_flag(double_quotes, DQ),
    setup_call_cleanup(set_prolog_flag(double_quotes, string),
                       term_to_atom(T, TA),
                       set_prolog_flag(double_quotes, DQ)).

dist_numbered([D|Cs], Text) :-
    code_type(D, digit),
    dist_numbered_(Cs, Text).

%% the digits, then `. ' (46, 32) before the answer's text
dist_numbered_([D|Cs], Text) :- code_type(D, digit), !, dist_numbered_(Cs, Text).
dist_numbered_([46, 32|Text], Text).

%% An error, or a halt, is the end once no machine is left (4.6.0): an earlier
%% piece at work may still find answers, or an error before it.
dist_end(Err, Last, End) :-
    (   sub_atom(Last, B, _, _, 'so far, '),
        B1 is B + 8,
        sub_atom(Last, B1, _, 0, Rest),
        atomic_list_concat([MA|_], ' ', Rest),
        atom_number(MA, M)
    ->  End = running(M)
    ;   Err = halt(_)
    ->  End = Err
    ;   Err \== none
    ->  End = error(Err)
    ;   sub_atom(Last, _, _, 0, ', finished')
    ->  End = finished
    ;   End = unknown(Last)
    ).

dist_drop(Name, Options) :-
    dist_name(Name),
    dist_kb(Options, KB),
    dist_query_kb(Name, Options, QKB),
    dist_q(Name, QN),
    atom_concat('drop ', QN, Drop),
    catch(dist_do(Drop, QKB, Options, _), _, true),
    atomic_list_concat(['answers ', QN, ' forget'], Forget),
    catch(dist_do(Forget, QKB, Options, _), _, true),
    (   QKB == KB -> true
    ;   catch(dist_do(forget, QKB, Options, _), _, true)
    ).

%% ---- the whole round -----------------------------------------------------------

%% findall/3 by a pool: Template for each answer of Goal, in Prolog's order.
%% The query is dropped whatever happens; an error that ended it raises
%% query_error(Name, Message), and a pool stopped at its ceiling
%% query_unfinished(Name, Machines).
dist_findall(Template, Goal, List, Options) :-
    dist_fresh_name(Name),
    %% the start inside the goal, so a start that failed after its copy
    %% leaves no copy behind
    setup_call_cleanup(
        true,
        ( dist_start(Name, Goal, Options),
          dist_run(Name, Options),
          dist_answers(Name, Answers, End, Options) ),
        dist_drop(Name, Options)),
    dist_ended(End, Name),
    findall(Template, member(Goal, Answers), List).

dist_ended(finished, _).
dist_ended(error(Message), Name) :-
    throw(error(query_error(Name, Message), _)).
dist_ended(halt(Code), Name) :-
    throw(error(query_error(Name, halt(Code)), _)).
dist_ended(running(Machines), Name) :-
    throw(error(query_unfinished(Name, Machines), _)).
dist_ended(unknown(Said), Name) :-
    throw(error(query_unfinished(Name, Said), _)).
