%% LIBRARY 58 -- library(distribute): one query, a pool of workers
%%
%%     ./cocolog run tutorials/library/58-distribute.pl main
%%
%% TIER 2: `:- use_module(library(distribute)).', which loads
%% library(process) (`sh modules/process/build.sh'). This lesson needs no
%% server: its store is an EMBEDDED one, in a directory of its own under
%% /tmp, so it runs on any binary built with the embedded store (the
%% default `make'; `make EMBED=0' has none, and the lesson says so and
%% stops).
%%
%% WHAT IT IS. A cocolog query is a machine the store keeps between turns,
%% and any process that reaches the store can run its next turn. Ask for
%% the work to be shared and a busy worker gives a hungry one half of a
%% choice point's alternatives, at a turn's end, in the turn's own
%% transaction. This library is the part that PLACES the work: it starts
%% the query in a snapshot of the knowledge base, raises a pool of workers
%% (threads of one process over an embedded store, processes against a
%% server), waits for them, and reads the answers back IN PROLOG'S ORDER.
%%
%% FOUR THINGS TO KNOW:
%%   - The workers prove against the STORE, not this program: what a goal
%%     calls must be in the knowledge base. dist_consult/2 puts a file
%%     there.
%%   - The answers come back in the order findall/3 would give them, every
%%     one once, whoever found it and whatever died on the way: each turn
%%     writes its answers as rows of its own transaction, at their place in
%%     the search tree.
%%   - Every piece of a query reads ONE snapshot of the knowledge base,
%%     taken as the query starts (snapshot(true), the default): a write to
%%     the knowledge base after that is not seen. snapshot(false) runs in
%%     the knowledge base as each turn finds it.
%%   - The first error ends the query where a sequential run would end:
%%     dist_findall/4 raises query_error(Name, Message).

:- use_module(library(distribute)).

%% the program the workers prove: real work under every answer, so a turn
%% of 100000 inferences stops inside the search and the pool has a choice
%% point to share
program([ 'spin(0) :- !.',
          'spin(K) :- K1 is K - 1, spin(K1).',
          'square(X-Y) :- between(1, 12, X), spin(150000), Y is X * X.',
          'limit(5).',
          'small(X) :- limit(L), between(1, 9, X), X =< L, spin(100000).',
          'risky(X) :- member(X, [a, b, c, d]), spin(100000), ( X == c -> throw(stop_at(X)) ; true ).'
        ]).

main :-
    Dir = '/tmp/cocolog-distribute-lesson',
    shl(['rm -rf ', Dir]),
    make_directory(Dir),
    atom_concat(Dir, '/store', Store),
    atom_concat(Dir, '/program.pl', File),
    Opts = [embed(Store), workers(3), steps(100000)],
    (   dist_up(Opts)
    ->  lesson(Dir, File, Opts)
    ;   format("~nlesson 58: this binary has no embedded store (make EMBED=0?) -- skipped honestly~n")
    ),
    shl(['rm -rf ', Dir]),
    format("~ndone~n").

lesson(Dir, File, Opts) :-
    program(Clauses),
    atomic_list_concat(Clauses, '\n', Text),
    atom_codes(Text, Codes),
    write_file_from_codes(File, Codes),
    dist_consult([File], Opts),

    format("~n-- findall/3, by a pool of three~n"),
    dist_findall(X-Y, square(X-Y), Squares, Opts),
    findall(A-B, ( between(1, 12, A), B is A * A ), Want),
    must('every answer once, in Prolog''s order', Squares, Want),

    format("~n-- every piece of a query reads one snapshot~n"),
    dist_start(lesson_q, small(X1), Opts),
    show('the query', small(X1)),
    ( dist_query((retract(limit(_)), assertz(limit(9))), Opts) -> Changed = yes ; Changed = no ),
    must('the knowledge base changed after it started', Changed, yes),
    atom_concat(Dir, '/logs', Logs),
    make_directory(Logs),
    dist_run(lesson_q, [log(Logs)|Opts]),
    dist_answers(lesson_q, Smalls, End, Opts),
    must('the query read limit(5), as it stood when it started', Smalls,
         [small(1), small(2), small(3), small(4), small(5)]),
    must('and it is finished', End, finished),
    turns(Logs, Turns),
    show('turns each worker ran (this run''s; the answers are the claim)', Turns),
    dist_drop(lesson_q, Opts),
    dist_findall(X2, small(X2), Live, [snapshot(false)|Opts]),
    must('without a snapshot, the knowledge base as it stands', Live,
         [1, 2, 3, 4, 5, 6, 7, 8, 9]),

    format("~n-- the first error ends it~n"),
    catch(( dist_findall(X3, risky(X3), _, Opts), Raised = none ),
          error(query_error(_, Message), _),
          Raised = Message),
    ( sub_atom(Raised, _, _, _, 'stop_at(c)') -> Said = stop_at(c) ; Said = Raised ),
    must('dist_findall/4 raises what ended the query', Said, stop_at(c)),
    catch(( findall(X4, risky_here(X4), _), Here = none ), Ball, Here = Ball),
    must('as a sequential findall/3 raises it', Here, stop_at(c)).

%% risky/1 as this process would run it, for the comparison
risky_here(X) :- member(X, [a, b, c, d]), ( X == c -> throw(stop_at(X)) ; true ).

%% how many turns each worker of the pool took, from its log
turns(Logs, Turns) :-
    findall(W-N, ( member(W, [lesson_q_w1, lesson_q_w2, lesson_q_w3]),
                   atomic_list_concat([Logs, '/', W, '.log'], Log),
                   exists_file(Log),
                   read_file_to_codes(Log, Cs),
                   atom_codes(A, Cs),
                   atomic_list_concat(Parts, ': took ', A),
                   length(Parts, P), N is P - 1 ),
            Turns).

%% ---- the two helpers every lesson here carries ------------------------
%% REPEATED ON PURPOSE, in every file. A tutorial you can copy anywhere and
%% run is worth six duplicated lines; a tutorial that needs a support
%% library beside it is a tutorial that stops working the moment it is
%% moved.
show(Label, Value) :- format("   ~w = ~q~n", [Label, Value]).

%% `must/3' IS WHY THESE FILES ARE TESTS. Every claim a lesson makes is a
%% goal that has to hold: get it wrong and `main' FAILS, loudly, naming
%% both answers. A tutorial that prints whatever it computed is a tutorial
%% that goes quietly wrong the day the language changes underneath it.
must(Label, Got, Want) :-
    (   Got == Want
    ->  format("   ~w = ~q~n", [Label, Got])
    ;   format("   ~w = ~q  BUT THIS LESSON SAYS ~q~n", [Label, Got, Want]),
        fail
    ).
