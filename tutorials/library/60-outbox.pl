%% LIBRARY 60 -- library(outbox): an effect a turn asks for, made after the
%% turn commits, at least once
%%
%%     ./cocolog run tutorials/library/60-outbox.pl main
%%
%% TIER 2: `:- use_module(library(outbox)).' in the DISPATCHER, the program
%% that delivers; a program a turn runs calls outbox_put/2,3, which is
%% compiled in beside zigurat_call/3 and needs nothing loaded. This lesson
%% drives an EMBEDDED store under /tmp through library(distribute) (lesson
%% 58), which loads library(process) (`sh modules/process/build.sh'), so it
%% needs no server; a binary built with `make EMBED=0' has no embedded
%% store, and the lesson says so and stops.
%%
%% WHAT IT IS. A turn of a query the store keeps may run more than once --
%% its worker killed before the commit, it is run again -- and a turn
%% rolled back never happened. A ROW it writes is right either way: it
%% commits with the turn, or not at all. An effect on the world -- a mail,
%% a payment, a call to a service -- is no row, and a turn that sent the
%% mail itself would send it twice, or send it and then never have
%% happened. So the turn does not send it: outbox_put/2 writes a row that
%% ASKS for it, in the turn's own transaction, and a DISPATCHER, a program
%% of its own, delivers the rows the store holds (outbox_deliver/2,3,4).
%%
%% THREE THINGS TO KNOW:
%%   - A row is asked for exactly when the turn commits: once however
%%     often the turn ran, and never by a turn rolled back. Each has a KEY,
%%     and an effect asked for again under its key is the same row.
%%   - Delivery is AT LEAST ONCE: the dispatcher marks a row done after
%%     its handler made the effect, and one that dies in between leaves the
%%     row to the next dispatcher, which makes the effect again -- under
%%     the same key, by which the receiver knows it.
%%   - A delivery that fails or raises gives its row back for the next
%%     round.

:- use_module(library(distribute)).

%% the program a turn runs: three invoices, each an effect asked for
program([ 'invoice(X) :- between(1, 3, X), outbox_put(mail, invoice(X, \'Dear customer\')).' ]).

%% the dispatcher, a process of its own. MODE `rows' lists the outbox and
%% `forget' forgets what was delivered; any other delivers one round, its
%% handler appending each mail to MAIL -- except that `refuse' turns the
%% second invoice down, and `die' sleeps once it has sent one, to be killed
%% before it can mark it
dispatcher([ ':- use_module(library(outbox)).',
             'main :- current_prolog_flag(argv, [_, Mode, Mail]), act(Mode, Mail).',
             'act(rows, _) :- !, outbox_rows(Rows), forall(member(row(_, _, _, Body, State), Rows), ( print(State-Body), nl )).',
             'act(forget, _) :- !, outbox_forget_done, write(forgot), nl.',
             'act(Mode, Mail) :- outbox_deliver(clerk, mail(Mode, Mail), Report), print(Report), nl.',
             'mail(refuse, _, _, _, invoice(2, _)) :- !, fail.',
             'mail(Mode, Mail, Key, Topic, Body) :- open(Mail, append, S), format(S, "~w ~w ~q~n", [Key, Topic, Body]), close(S), ( Mode == die -> sleep(60) ; true ).'
           ]).

main :-
    Dir = '/tmp/cocolog-outbox-lesson',
    shl(['rm -rf ', Dir]),
    make_directory(Dir),
    atom_concat(Dir, '/store', SDir),
    Store = [embed(SDir), snapshot(false), workers(2)],
    (   dist_up(Store)
    ->  lesson(Dir, Store)
    ;   format("~nlesson 60: this binary has no embedded store (make EMBED=0?) -- skipped honestly~n")
    ),
    shl(['rm -rf ', Dir]),
    format("~ndone~n").

lesson(Dir, Store) :-
    program(P), lines_file(Dir, 'program.pl', P, Program),
    dispatcher(Q), lines_file(Dir, 'dispatcher.pl', Q, Dispatcher),
    atom_concat(Dir, '/mail.txt', Mail),
    dist_consult([Program], Store),

    format("~n-- a query whose turns ask for three effects~n"),
    dist_start(q, invoice(_), Store),
    dist_run(q, Store),
    dist_answers(q, _, End, Store),
    must('the query is done', End, finished),
    rows(Dispatcher, Mail, Store, Rows0),
    show('the outbox', Rows0),
    must('three rows, each waiting', Rows0,
         [waiting-invoice(1, 'Dear customer'), waiting-invoice(2, 'Dear customer'),
          waiting-invoice(3, 'Dear customer')]),

    format("~n-- a round of delivery; the mail server turns the second down~n"),
    deliver(Dispatcher, refuse, Mail, Store, R1),
    must('two delivered, one given back', R1, [delivered(2), failed(1), held(0)]),
    mailed(Mail, M1),
    show('the mail sent', M1),

    format("~n-- a dispatcher killed after it sent the mail, before its mark~n"),
    killed(Dispatcher, Mail, Store),
    rows(Dispatcher, Mail, Store, Rows2),
    must('the row is held by a dispatcher that is gone',
         Rows2, [done-invoice(1, 'Dear customer'), held-invoice(2, 'Dear customer'),
                 done-invoice(3, 'Dear customer')]),
    deliver(Dispatcher, plain, Mail, Store, R3),
    must('the next dispatcher takes it over and delivers it', R3, [delivered(1), failed(0), held(0)]),
    mailed(Mail, M3),
    length(M3, N3),
    must('so four mails went out for three invoices', N3, 4),
    findall(K, member(K-_, M3), Ks), sort(Ks, Distinct),
    length(Distinct, ND),
    must('and the receiver knows the second by its key: three keys', ND, 3),

    format("~n-- the same effect asked for again is the same row~n"),
    ( dist_query(outbox_put(mail, invoice(1, 'Dear customer')), Store) -> true ; true ),
    rows(Dispatcher, Mail, Store, Rows4),
    length(Rows4, N4),
    must('still three rows', N4, 3),
    deliver(Dispatcher, plain, Mail, Store, R4),
    must('and nothing more to deliver', R4, [delivered(0), failed(0), held(0)]),

    format("~n-- the delivered rows forgotten~n"),
    run_dispatcher(Dispatcher, forget, Mail, Store, _),
    rows(Dispatcher, Mail, Store, Rows5),
    must('none is left', Rows5, []),
    dist_drop(q, Store).

%% ---- running the dispatcher -------------------------------------------------

%% the dispatcher against the store, its output's lines as terms
run_dispatcher(Dispatcher, Mode, Mail, Store, Terms) :-
    dist_cli(main, Store, Cli),
    sh_word(Dispatcher, QD),
    sh_word(Mail, QM),
    atomic_list_concat([Cli, '-s ', QD, ' -- ', Mode, ' ', QM, ' 2>&1'], Cmd),
    proc_run(Cmd, 120000, Codes, _),
    atom_codes(Out, Codes),
    atomic_list_concat(Lines, '\n', Out),
    findall(T, ( member(L, Lines), L \== '', catch(term_to_atom(T, L), _, fail) ), Terms).

deliver(Dispatcher, Mode, Mail, Store, Report) :-
    run_dispatcher(Dispatcher, Mode, Mail, Store, Terms),
    (   last(Terms, Report) -> true ; Report = none ).

rows(Dispatcher, Mail, Store, Rows) :-
    run_dispatcher(Dispatcher, rows, Mail, Store, Rows).

%% a dispatcher started, killed -9 once its mail is out
killed(Dispatcher, Mail, Store) :-
    dist_cli(main, Store, Cli),
    sh_word(Dispatcher, QD),
    sh_word(Mail, QM),
    atomic_list_concat(['exec ', Cli, '-s ', QD, ' -- die ', QM, ' >/dev/null 2>&1'], Cmd),
    proc_spawn(Cmd, Pid),
    ( proc_until(mail_count(Mail, 3), 60000, 20) -> true ; true ),
    ( proc_kill(Pid, 9) -> true ; true ),
    ( proc_wait(Pid, 10000, _) -> true ; true ).

%% the mail sent, a Key-Body pair a mail
mailed(Mail, Pairs) :-
    read_file_to_codes(Mail, Cs),
    atom_codes(A, Cs),
    atomic_list_concat(Lines, '\n', A),
    findall(K-B, ( member(L, Lines), L \== '',
                   atomic_list_concat(Words, ' ', L),
                   Words = [K, _Topic|Rest],
                   atomic_list_concat(Rest, ' ', BA), term_to_atom(B, BA) ), Pairs).

mail_count(Mail, N) :-
    exists_file(Mail),
    mailed(Mail, Pairs),
    length(Pairs, N0),
    N0 >= N.

%% one word for /bin/sh: in single quotes, each quote in it closed, escaped
%% and opened again
sh_word(X, Q) :-
    atomic_list_concat(Parts, '\'', X),
    atomic_list_concat(Parts, '\'\\\'\'', Inner),
    atomic_list_concat(['\'', Inner, '\''], Q).

lines_file(Dir, Name, Lines, Path) :-
    atomic_list_concat([Dir, '/', Name], Path),
    atomic_list_concat(Lines, '\n', Text),
    atom_concat(Text, '\n', Text1),
    atom_codes(Text1, Codes),
    write_file_from_codes(Path, Codes).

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
