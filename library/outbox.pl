%% cocolog -- library(outbox): what a program's turn does outside the
%% store, asked for in the turn's own transaction and done after it.
%%
%% THE PROBLEM IT SOLVES. A turn is run at least once: a worker that dies
%% before its commit leaves the turn to be run again, and cocolog writes
%% each turn's answers once however often it ran (3.79.0). An effect a
%% turn makes on the world -- a mail, a call to a service -- is not a row,
%% and a turn run twice would make it twice, or a turn rolled back would
%% have made it and then not happened.
%%
%% THE OUTBOX IS A TABLE (3.82.0, cocolog::outbox). outbox_put/2,3 writes
%% the effect as a row in the transaction the program runs in -- a turn's,
%% under `cocolog step' or a pool -- so it is asked for exactly when the
%% turn commits: a turn rolled back asks for nothing, and a turn run again
%% after a failure asks for nothing its first run had committed. THE PUT
%% IS COMPILED IN, beside zigurat_call/3 (lib/zigurat-mod.cicili): a turn's
%% process loads no library its program named when it was consulted, so a
%% program calls outbox_put/2,3 with nothing loaded. This library is the
%% other half: a DISPATCHER, a program of its own, delivers the rows
%% afterwards (outbox_deliver/2,3,4): it claims a row, hands it to a goal
%% of the program's, and marks it done -- each step a transaction of its
%% own. A dispatcher that dies between the effect and the mark leaves the
%% row claimed by a process that is gone, and the next dispatcher delivers
%% it again: delivery is AT LEAST ONCE, and each row carries a KEY its
%% receiver can know a second delivery by.
%%
%% THE KEY names an effect: a second put of a key in a knowledge base is
%% the first's row, nothing added. outbox_put/2's is a hash of the topic
%% and the body as written canonically, so the same effect asked twice is
%% one; give outbox_put/3 a key of your own to ask for the same thing
%% twice. Checked at READ COMMITTED: two transactions that put one key at
%% once, neither committed, both write it, and the receiver's dedupe by
%% key absorbs the second.
%%
%% THE SURFACE (the knowledge base the program runs under, `zigurat_kb/1';
%% a server's store or an embedded one, never --local):
%%
%%   outbox_put(+Topic, +Body)            ask for an effect, its key a hash
%%   outbox_put(+Key, +Topic, +Body)      ask for an effect under a key
%%                                        (both compiled in: no library)
%%   outbox_deliver(+Worker, :Handler)    one round of delivery
%%   outbox_deliver(+Worker, :Handler, -Report)
%%   outbox_deliver(+Worker, :Handler, -Report, +Options)
%%   outbox_rows(-Rows)                   row(Id, Key, Topic, Body, State)
%%   outbox_forget_done                   forget the delivered rows
%%
%% Handler is called as call(Handler, Key, Topic, Body); a delivery that
%% fails or raises gives the row back to wait for the next round. Report
%% is [delivered(N), failed(N), held(N)] -- held, the rows another live
%% dispatcher holds. A claim is `by:WORKER@TIME inc=INCARNATION': a claim
%% whose process is gone is taken over at once, and one of another host's
%% (whose process this machine cannot ask after) once it is older than
%% lease(Secs) (60), outbox_deliver/4's option. State is waiting, held or
%% done.
%%
%% WHERE THE STORE REFUSES A COMMIT -- its disk is full, its standby is not
%% there -- the round ends with that error, rolled back, and the next one goes
%% on (4.1.0). A letter that was in hand then is delivered again by it, this
%% process's own claim or not (4.2.0).
%%
%% WHAT A HANDLER THAT FAILS OR RAISES HAD WRITTEN IS ROLLED BACK with its
%% delivery (4.2.0), so a handler may note the key, `assertz(sent(Key))', and
%% then send: the note stands when the letter was sent. A handler that wants
%% something kept of a delivery that fails commits it itself (zigurat_commit/0).
%%
%% Topic is an atom; Body is any term, kept as its canonical text and read
%% back as a term. A row is a page at most: a body longer than a clause
%% may be is refused by the store.

%% ---- reading -------------------------------------------------------------------

%% every row of the knowledge base's outbox, delivered or not, by id
outbox_rows(Rows) :-
    ob_list(Raw),
    findall(row(Id, Key, Topic, Body, State),
            ( member([Id, Key, Topic, BT, Note], Raw),
              ob_body(BT, Body),
              ob_state(Note, State) ),
            Rows0),
    msort(Rows0, Rows).

ob_list(Raw) :-
    zigurat_kb(KB),
    zigurat_call('cocolog::outbox_list', [KB], Raw).

%% a body is a text the engine wrote: a "..." in it is a string, whatever
%% the program's double_quotes says (4.0.0)
ob_body(BT, Body) :-
    current_prolog_flag(double_quotes, DQ),
    setup_call_cleanup(set_prolog_flag(double_quotes, string),
                       catch(term_to_atom(Body, BT), _, Body = BT),
                       set_prolog_flag(double_quotes, DQ)).

ob_state('-', waiting) :- !.
ob_state(Note, done) :- atom_concat(done, _, Note), !.
ob_state(_, held).

%% ---- delivering ----------------------------------------------------------------

:- meta_predicate outbox_deliver(+, 3), outbox_deliver(+, 3, -), outbox_deliver(+, 3, -, +).

outbox_deliver(Worker, Handler) :-
    outbox_deliver(Worker, Handler, _).

outbox_deliver(Worker, Handler, Report) :-
    outbox_deliver(Worker, Handler, Report, []).

%% ONE ROUND: the rows read as they stand, each that waits -- or that a
%% dispatcher which is gone holds -- claimed in a transaction of its own,
%% handed to Handler, and marked done or given back
outbox_deliver(Worker, Handler, Report, Options) :-
    (   memberchk(lease(Lease), Options) -> true ; Lease = 60 ),
    ob_commit,
    ob_list(Raw0),
    msort(Raw0, Raw),
    zigurat_incarnation(Inc),
    ob_round(Raw, Worker, Inc, Lease, Handler, 0-0-0, D-F-H),
    Report = [delivered(D), failed(F), held(H)].

ob_round([], _, _, _, _, R, R).
ob_round([[Id, Key, Topic, BT, Note]|Rows], Worker, Inc, Lease, Handler, R0, R) :-
    (   ob_state(Note, done)
    ->  R1 = R0
    ;   ob_takeable(Id, Note, Lease)
    ->  ob_take(Id, Key, Topic, BT, Note, Worker, Inc, Handler, R0, R1)
    ;   R0 = D-F-H0, H1 is H0 + 1, R1 = D-F-H1
    ),
    ob_round(Rows, Worker, Inc, Lease, Handler, R1, R).

%% a row nobody holds, or held by a dispatcher that is gone, or by a round of
%% this process's that ended with the letter in hand
ob_takeable(_, '-', _) :- !.
ob_takeable(Id, Note, _) :-
    ob_left(Id, Key),
    get_flag(Key, Left),
    Left == Note,
    !.
ob_takeable(_, Note, Lease) :-
    atomic_list_concat([Head, Inc], ' inc=', Note),
    atom_concat('by:', _, Head),
    (   zigurat_alive(Inc, dead)
    ->  true
    ;   zigurat_alive(Inc, alive)
    ->  fail
    ;   atomic_list_concat(Parts, '@', Head),
        last(Parts, TA),
        atom_number(TA, T),
        get_time(Now),
        Now - T > Lease
    ).

ob_take(Id, Key, Topic, BT, Note, Worker, Inc, Handler, D0-F0-H0, R) :-
    get_time(Now),
    S is truncate(Now),
    format(atom(Mine), "by:~w@~d inc=~w", [Worker, S, Inc]),
    zigurat_call('cocolog::outbox_mark', [Id, Note, Mine], [Got]),
    ob_commit,
    (   Got =:= 0
    ->  H1 is H0 + 1, R = D0-F0-H1          % another dispatcher took it first
    ;   catch(ob_hand(Id, Key, Topic, BT, Mine, Handler, Done), E,
              ( ob_leave(Id, Mine), throw(E) )),
        (   Done == true
        ->  D1 is D0 + 1, R = D1-F0-H0
        ;   F1 is F0 + 1, R = D0-F1-H0
        )
    ).

%% the letter in hand: delivered, and marked so, or given back. WHAT A HANDLER
%% THAT FAILED HAD WRITTEN IS ROLLED BACK FIRST (4.2.0): one that notes the key
%% and then sends -- `( sent(K) -> true ; assertz(sent(K)), send_mail(B) )' --
%% had its note committed with the letter's return, and the next round took the
%% letter for sent. What such a handler wants kept it commits itself. And one
%% that was refused a commit of its own has left the store refusing every
%% commit until a rollback
ob_hand(Id, Key, Topic, BT, Mine, Handler, Done) :-
    ob_body(BT, Body),
    (   catch(call(Handler, Key, Topic, Body), _, fail)
    ->  get_time(Then),
        T is truncate(Then),
        format(atom(Mark), "done@~d", [T]),
        ob_mark(Id, Mine, Mark),
        Done = true
    ;   catch(zigurat_rollback, _, true),
        ob_mark(Id, Mine, '-'),
        Done = false
    ).

ob_mark(Id, From, To) :-
    ob_call('cocolog::outbox_mark', [Id, From, To]),
    ob_commit.

ob_call(Proc, Args) :-
    catch(zigurat_call(Proc, Args, _), E,
          ( catch(zigurat_rollback, _, true), throw(E) )).

%% A CLAIM NOBODY IS AT WORK ON (4.2.0), the store having refused its mark: the
%% note names a process that lives, this one, and through 4.1.1 the letter
%% waited for it to end. Kept as a flag, which is the process's: two
%% dispatchers of one process are two threads, and the note is one round's
ob_left(Id, Key) :- format(atom(Key), "$outbox_left ~w", [Id]).

ob_leave(Id, Note) :- ob_left(Id, Key), set_flag(Key, Note).

%% a commit of this library's: refused, it is rolled back before the program
%% hears of it, so that its next round is not refused for this one (4.1.0)
ob_commit :-
    catch(zigurat_commit, E, ( catch(zigurat_rollback, _, true), throw(E) )).

%% ---- forgetting ----------------------------------------------------------------

outbox_forget_done :-
    zigurat_kb(KB),
    ob_call('cocolog::outbox_forget', [KB, 1]),
    ob_commit.
