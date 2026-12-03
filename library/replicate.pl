%% cocolog -- library(replicate): a knowledge base, and the work suspended
%% in it, kept in a second store, so the loss of the first loses neither.
%%
%% WHAT IS CARRIED IS THE WHOLE STATE. A knowledge base is its clauses and
%% declarations, its machines -- the suspended proofs, every chunk of each
%% -- its queries' answer rows and its tensors (3.81.0). `cocolog dump'
%% writes all of it as it stood at one moment, one transaction read at
%% SNAPSHOT, and `cocolog restore' makes a knowledge base that state in
%% one transaction. rep_sync/3 is the two: a dump of one store restored
%% into another. Nothing of cocolog's engine or runtime knows of it.
%%
%% WHAT IT PROMISES, and what makes each true:
%%
%%   A REPLICA IS A STATE THE PRIMARY HAD. A dump reads one snapshot, so a
%%   turn that committed while it ran is all in it or none of it, and a
%%   restore is one transaction, so a replica is the last state it was
%%   given or the one before, never a mixture -- a follower killed in the
%%   middle of a restore leaves the one before.
%%
%%   THE WORK GOES ON WHERE IT STOOD. A replica's machines are the
%%   primary's, chunk for chunk, and its answer rows are the turns' that
%%   committed before the dump. A pool raised against the replica (library
%%   (distribute)'s dist_run/2) takes each machine up from there: a turn
%%   the primary committed after the dump is run again, which is cocolog's
%%   at-least-once execution, and its answers are written once, by the
%%   replica's run. So the answers read back are the ones a sequential run
%%   gives, in its order, however many turns the loss threw away.
%%
%%   A FILE CUT SHORT OR CHANGED IS REFUSED, before anything is written:
%%   its last line counts its records and hashes every byte before it.
%%
%%   THE SAME STATE IS THE SAME BYTES. A dump is canonical -- each section
%%   in one order, no row id, no knowledge base's name, no claim and no
%%   owner's note -- so rep_same/2 compares two stores by their dumps.
%%
%% WHAT IT IS NOT. It is asynchronous: a replica is as old as its last
%% sync, and what the primary committed after it is lost with the primary
%% -- not answers, which are found again, but writes a program made and a
%% replica never saw. Nothing here decides that the primary is gone or
%% points the workers elsewhere: the caller does both. A sync is the whole
%% knowledge base every time, not what changed since. The hungry workers'
%% rows are not carried, and a machine arrives unclaimed: the primary's
%% workers are not the replica's. Replication beneath the store --
%% ZiguratIP's own log shipped as it is written -- is not this library and
%% is not done (NOTDONE.md).
%%
%% THE SURFACE. A Store is a list of library(distribute)'s options:
%% embed(Dir), or host(H) and port(P) (127.0.0.1:2160), and kb(KB) (main).
%%
%%   rep_sync(+From, +To, +Options)           From's knowledge base made To's
%%   rep_sync(+From, +To, +Options, -Counts)  and what was carried
%%   rep_follow(+From, +To, +Options)         rep_sync/3 again and again
%%   rep_dump(+Store, +File, -Counts)         a store's knowledge base into File
%%   rep_restore(+File, +Store, -Counts)      File into a store's knowledge base
%%   rep_same(+Store1, +Store2)               the two hold one state
%%   rep_up(+Store)                           is the store there?
%%
%% Counts is [predicates(N), clauses(N), declarations(N), machines(N),
%% chunks(N), answer_rows(N), tensor_pieces(N)].
%%
%% THE OPTIONS. dir(Dir), where a sync's file is written ($TMPDIR, else
%% /tmp); keep(File), the file kept there rather than a fresh one deleted.
%% rep_follow/3 adds every(Secs), the pause after each sync (1); rounds(N),
%% the syncs it makes (inf); until(Goal), proved after each sync, which
%% ends it; and log(File), a line appended for each sync.
%%
%% AN EMBEDDED STORE IS ONE PROCESS'S AT A TIME: a dump of one that a pool
%% is working waits for the pool. Follow a server.

:- use_module(library(distribute)).
:- use_module(library(stream)).

%% ---- options and files -------------------------------------------------------

rep_opt(Options, Key, Default, Value) :-
    Probe =.. [Key, V],
    (   memberchk(Probe, Options) -> Value = V ; Value = Default ).

%% a file no other sync of this process or another names
rep_file(Options, File) :-
    (   memberchk(keep(File), Options)
    ->  true
    ;   (   memberchk(dir(Dir), Options) -> true
        ;   getenv('TMPDIR', Dir), Dir \== '' -> true
        ;   Dir = '/tmp'
        ),
        flag(rep_files, N, N + 1),
        get_time(T),
        Ms is truncate(T * 1000),
        R is random(1000000),
        format(atom(File), "~w/cocolog-rep-~w-~w-~w.dump", [Dir, Ms, R, N])
    ).

%% the same store and knowledge base twice is refused: a restore forgets
%% its knowledge base first
rep_distinct(From, To) :-
    dist_kb(From, KA),
    dist_kb(To, KB),
    (   KA == KB,
        (   memberchk(embed(D), From), memberchk(embed(D2), To) -> D == D2
        ;   \+ memberchk(embed(_), From), \+ memberchk(embed(_), To),
            dist_at(From, H, P), dist_at(To, H2, P2), H == H2, P == P2
        )
    ->  throw(error(domain_error(another_store, To), context(rep_sync/3, 'a store cannot be its own replica')))
    ;   true
    ).

%% ---- dump and restore ----------------------------------------------------------

rep_dump(Store, File, Counts) :-
    dist_kb(Store, KB),
    dist_q(File, QF),
    atom_concat('dump ', QF, Verb),
    dist_do(Verb, KB, Store, Out),
    rep_counts(Out, "dumped ", Counts).

rep_restore(File, Store, Counts) :-
    dist_kb(Store, KB),
    dist_q(File, QF),
    atom_concat('restore ', QF, Verb),
    dist_do(Verb, KB, Store, Out),
    rep_counts(Out, "restored ", Counts).

%% THE COUNTS a verb's summary line says, after its `: '
rep_counts(Out, Head, Counts) :-
    atom_codes(Out, Cs),
    dist_lines(Cs, Lines),
    (   member(L, Lines), append(Head, _, L),
        %% the last `: ' (58, 32): a file's name may hold one
        append(_, [58, 32|Rest], L), \+ append(_, [58, 32|_], Rest)
    ->  atom_codes(RA, Rest),
        atomic_list_concat(Parts, ', ', RA),
        maplist(rep_count, Parts, Counts)
    ;   atom_codes(HA, Head),
        throw(error(existence_error(summary_line, HA), context(_, Out)))
    ).

rep_count(Part, C) :-
    atomic_list_concat(Ws, ' ', Part),
    Ws = [NA|Words],
    atom_number(NA, N),
    atomic_list_concat(Words, ' ', What),
    rep_count_name(What, Name),
    C =.. [Name, N].

rep_count_name('predicate(s)', predicates).
rep_count_name('clause(s)', clauses).
rep_count_name('declaration(s)', declarations).
rep_count_name('machine(s)', machines).
rep_count_name('chunk(s)', chunks).
rep_count_name('answer row(s)', answer_rows).
rep_count_name('tensor piece(s)', tensor_pieces).

%% ---- a sync --------------------------------------------------------------------

rep_sync(From, To, Options) :-
    rep_sync(From, To, Options, _).

%% A RESTORE THAT WROTE OTHER THAN THE DUMP HELD IS AN ERROR, never a
%% replica: the two summaries count the same records.
rep_sync(From, To, Options, Counts) :-
    rep_distinct(From, To),
    rep_file(Options, File),
    (   memberchk(keep(_), Options) -> Clean = true
    ;   Clean = catch(delete_file(File), _, true)
    ),
    setup_call_cleanup(
        true,
        ( rep_dump(From, File, Counts),
          rep_restore(File, To, Counts2) ),
        Clean),
    (   Counts2 == Counts
    ->  true
    ;   throw(error(replication_error(dumped(Counts), restored(Counts2)), context(rep_sync/4, _)))
    ).

%% FOLLOWING: a sync, a pause, again, until rounds(N) are made or
%% until(Goal) holds after one. A sync that fails raises, and the replica
%% is the last one that succeeded.
rep_follow(From, To, Options) :-
    rep_opt(Options, every, 1, Every),
    rep_opt(Options, rounds, inf, Rounds),
    rep_round(1, Rounds, Every, From, To, Options).

rep_round(I, Rounds, Every, From, To, Options) :-
    (   Rounds \== inf, I > Rounds
    ->  true
    ;   rep_sync(From, To, Options, Counts),
        rep_log(Options, I, Counts),
        (   memberchk(until(Goal), Options), once(Goal)
        ->  true
        ;   sleep(Every),
            I1 is I + 1,
            rep_round(I1, Rounds, Every, From, To, Options)
        )
    ).

rep_log(Options, I, Counts) :-
    (   memberchk(log(File), Options)
    ->  get_time(T),
        setup_call_cleanup(open(File, append, S),
                           format(S, "sync ~w at ~3f: ~w~n", [I, T, Counts]),
                           close(S))
    ;   true
    ).

%% ---- comparing two stores ------------------------------------------------------

%% THE SAME STATE: their dumps are the same bytes, compared by cmp(1),
%% which holds neither file in memory
rep_same(A, B) :-
    rep_file([], FA),
    rep_file([], FB),
    setup_call_cleanup(
        true,
        ( rep_dump(A, FA, _),
          rep_dump(B, FB, _),
          dist_q(FA, QA), dist_q(FB, QB),
          atomic_list_concat(['cmp -s ', QA, ' ', QB], Cmd),
          proc_run(Cmd, 600000, _, Exit) ),
        ( catch(delete_file(FA), _, true),
          catch(delete_file(FB), _, true) )),
    Exit == 0.

rep_up(Store) :-
    dist_up(Store).
