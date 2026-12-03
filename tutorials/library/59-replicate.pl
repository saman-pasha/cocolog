%% LIBRARY 59 -- library(replicate): a knowledge base, and the work
%% suspended in it, kept in a second store
%%
%%     ./cocolog run tutorials/library/59-replicate.pl main
%%
%% TIER 2: `:- use_module(library(replicate)).', which loads
%% library(distribute) and library(process) (`sh modules/process/build.sh')
%% and library(stream). Both its stores are EMBEDDED ones, directories of
%% their own under /tmp, so it needs no server; a binary built with `make
%% EMBED=0' has no embedded store, and the lesson says so and stops.
%%
%% WHAT IT IS. A cocolog query is a machine its store keeps between turns
%% (lesson 58), so the store is where the work is: lose the store and the
%% work goes with it. rep_sync/3 carries a knowledge base WHOLE into a
%% second store -- its clauses and declarations, its suspended machines,
%% chunk for chunk, and the answers their turns have found -- as it stood
%% at ONE moment (`cocolog dump', one transaction read at SNAPSHOT) and
%% writes it there in ONE transaction (`cocolog restore'). rep_follow/3
%% does that again and again. Given the dump the replica was given last,
%% base(File), a sync carries only what changed since (`cocolog delta',
%% 3.82.0): each predicate, machine or query's answers that differ, whole.
%%
%% THREE THINGS TO KNOW:
%%   - A replica is a state the primary had, never a mixture: a turn that
%%     committed while the dump ran is all in it or none of it, and a
%%     restore is the old state or the new.
%%   - When the primary is lost, the work goes on from the replica: a pool
%%     raised against it takes each machine up where the last sync found
%%     it. A turn the primary ran after that sync is run again, and its
%%     answers are written once, so the answers read back are the ones a
%%     sequential run gives, in its order.
%%   - A dump cut short or changed is refused before anything is written,
%%     and the store keeps what it had.

:- use_module(library(replicate)).

%% the program the workers prove: a little work under every answer, so a
%% turn of 50000 inferences stops part way through the search
program([ 'spin(0) :- !.',
          'spin(K) :- K1 is K - 1, spin(K1).',
          'square(X-Y) :- between(1, 12, X), spin(20000), Y is X * X.'
        ]).

main :-
    Dir = '/tmp/cocolog-replicate-lesson',
    shl(['rm -rf ', Dir]),
    make_directory(Dir),
    atom_concat(Dir, '/primary', PDir),
    atom_concat(Dir, '/replica', RDir),
    %% snapshot(false): the query runs in main itself, so main is all
    %% there is to carry (with the default, it runs in main@q)
    Primary = [embed(PDir), snapshot(false), workers(3), steps(50000)],
    Replica = [embed(RDir), snapshot(false), workers(3), steps(50000)],
    (   dist_up(Primary)
    ->  lesson(Dir, PDir, Primary, Replica)
    ;   format("~nlesson 59: this binary has no embedded store (make EMBED=0?) -- skipped honestly~n")
    ),
    shl(['rm -rf ', Dir]),
    format("~ndone~n").

lesson(Dir, PDir, Primary, Replica) :-
    program(Clauses),
    atomic_list_concat(Clauses, '\n', Text),
    atom_codes(Text, Codes),
    atom_concat(Dir, '/program.pl', File),
    write_file_from_codes(File, Codes),
    dist_consult([File], Primary),
    findall(square(X-Y), ( between(1, 12, X), Y is X * X ), Want),

    format("~n-- a query in the primary, two turns into its work~n"),
    dist_start(q, square(_), Primary),
    dist_step(q, O1, Primary),
    dist_step(q, O2, Primary),
    must('two turns, and work left after each', O1-O2, more-more),
    dist_answers(q, Found, End0, Primary),
    show('the answers its turns found', Found),
    ( Found \== [], append(Found, _, Want) -> First = yes ; First = no ),
    must('the first of findall/3''s, in its order', First, yes),
    must('and its machine is suspended', End0, running(1)),

    format("~n-- the primary's knowledge base, made the replica's~n"),
    %% base(Base): the dump the replica was given, kept for the next sync
    atom_concat(Dir, '/base.dump', Base),
    rep_sync(Primary, Replica, [base(Base)], Counts),
    show('what one sync carried', Counts),
    ( memberchk(machines(1), Counts) -> Carried = yes ; Carried = no ),
    must('the suspended machine with it', Carried, yes),
    last(Counts, How),
    must('the whole knowledge base, the first time', How, carried(whole)),
    ( rep_same(Primary, Replica) -> Same = yes ; Same = no ),
    must('the two stores hold one state, byte for byte', Same, yes),

    format("~n-- a turn more in the primary; the next sync carries what changed~n"),
    dist_step(q, O3, Primary),
    must('a third turn, and work left', O3, more),
    rep_sync(Primary, Replica, [base(Base)], Counts3),
    last(Counts3, How3),
    must('the machine and its answers alone, written over the base', How3, carried(delta(2, 0))),
    ( rep_same(Primary, Replica) -> Same3 = yes ; Same3 = no ),
    must('and the two hold one state again', Same3, yes),

    format("~n-- a dump cut short is refused~n"),
    atom_concat(Dir, '/whole.dump', Whole),
    rep_dump(Replica, Whole, _),
    read_file_to_codes(Whole, Cs),
    length(Cs, Len),
    Half is Len // 2,
    length(Front, Half),
    append(Front, _, Cs),
    atom_concat(Dir, '/cut.dump', Cut),
    write_file_from_codes(Cut, Front),
    catch(( rep_restore(Cut, Replica, _), Refused = no ),
          error(process_error(_, exit(_)), context(_, Said)),
          ( sub_atom(Said, _, _, _, 'nothing was written') -> Refused = yes ; Refused = Said )),
    must('restore refuses it, writing nothing', Refused, yes),
    ( rep_same(Primary, Replica) -> Kept = yes ; Kept = no ),
    must('and the replica is as it was', Kept, yes),

    format("~n-- the primary is lost; a pool finishes the query on the replica~n"),
    shl(['rm -rf ', PDir]),
    dist_run(q, Replica),
    dist_answers(q, All, End, Replica),
    must('every answer once, in Prolog''s order', All, Want),
    must('and the query is finished', End, finished),
    dist_drop(q, Replica).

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
