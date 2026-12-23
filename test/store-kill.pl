%% A cocolog killed in the middle of its work, or stopped with the machine
%% under it, leaves a store the next one mends as it opens it (4.0.2,
%% ZiguratIP 1.0.6; the machine's stop since 4.1.0, ZiguratIP 1.1.0).
%%
%% kill -9, or the kernel's own kill when memory is gone, ends a process
%% between two of the writes it makes into its embedded store, and every
%% write before that one is in the files. A commit is some thousands of
%% them. Through 4.0.1 a few in a hundred such moments left a store that was
%% neither the one before the commit nor the one after it: a predicate a
%% clause short, or with one twice, or an index that said so until the next
%% vacuum, and nothing told anybody. Each is a store of the before or of the
%% after now: a row, a page and a commit are written in an order the open
%% can finish or take back, and an index whose writer was cut is built again
%% from its rows (embed/embed.cicili's open; ZiguratIP's
%% MVCCS-cicili/README.md, 1.0.6, and its kill-check.cpp, which cuts a
%% transaction at EVERY write it makes).
%%
%% A MACHINE that stops -- its power gone -- keeps no such order: of the
%% store's two files, mapped, the kernel had written whatever pages it liked.
%% Since 4.1.0 a commit is one write and one sync of a journal, and the files
%% are written from it (ZiguratIP's StreamIO/storejournal.hpp and
%% MVCCS-cicili/journal-check.cpp, which stops an engine at every call).
%%
%% What it checks, over one small store with dead rows, consulted clauses
%% and a suspended machine in it:
%%   - KILLED, AND STOPPED, AT EVERY WRITE IT MAKES (test/cut.c, a preload):
%%     asserts with a retract, a consult that changes, drops and adds
%%     clauses, a forget, a vacuum, a machine's turn, a machine started and
%%     an assert that makes a page. At each call that writes, cuts or syncs
%%     one of the store's files the process is killed, or its machine
%%     stopped, twice, the files left with what was synced and any pages of
%%     what was not.
%%   - KILLED AT A CHOSEN WRITE WITHOUT A JOURNAL (ZIGURATIP_JOURNAL=0), as
%%     through 4.0.6: the same, each cut at thirty
%%     writes spread over all it makes, every other one with half of that
%%     write made. After each, what the next cocolog dumps is the dump of
%%     before or of after, to the byte; every predicate and every machine
%%     reads by its name as it does there; a vacuum changes neither; and the
%%     store takes a write and gives it back. On 4.0.1, of a hundred cuts of
%%     each, 3 of the asserts', 5 of the consult's, 19 of the forget's, 13 of
%%     the turn's and 12 of the start's left another store.
%%   - KILLED WHERE A FILE GROWS OR IS CUT BACK, each such moment of an
%%     assert whose clause wants a page the store has not. Through 4.0.1 the
%%     page's marks went into one file before the page was in the other, and
%%     a kill between them left a store no cocolog would open: `the store in
%%     DIR is damaged: its hexmap describes 23 pages ... and its data file
%%     holds ... 22 pages'.
%%   - KILLED AT ANY MOMENT, with no preload: consults that follow one
%%     another at once, the store looked at the same way after each.
%%   - A DISK THAT REFUSES A COMMIT (the same preload): the commit says so,
%%     and so does every one after it until the program rolls back; nothing of
%%     it is ever there, killed there or not; the toplevel's next goal and the
%%     next request of a server are not refused for it. Through 4.0.6 nobody
%%     asked the disk, and a commit after a refused one was told it stood.
%%   - A PROGRAM THAT LEAVES THE DIRECTORY its store was named from: the
%%     store's mark says that its journal holds commits, a killed one's too,
%%     and a thread reads its store and not another of that name.
%%
%%     cocolog -s test/store-kill.pl        from the checkout root

:- use_module('test/prelude.pl').

main :-
    scratch(D),
    (   embedded(D)
    ->  base(D), cuts(D), kills(D), refused_commits(D), elsewhere(D)
    ;   skip('(this build carries no embedded store: make EMBED=0)')
    ),
    shl(['rm -rf ', D]),
    checks_done.

%% whether this binary opens a store at all
embedded(D) :-
    format(atom(Args), '--embed ~w/probe query true >/dev/null 2>&1', [D]),
    cocolog_run(Args, _, 0).

%% The store every run is made over, and the file its consult will find
%% changed. Its machines are 128, the most a node of their name index holds:
%% the next one started splits it, some hundred and fifty writes in place
base(D) :-
    section('a small store: rows, some of them dead, a file''s clauses, a suspended machine'),
    cocolog(C),
    atom_concat(D, '/old.pl', Old), atom_concat(D, '/new.pl', New),
    atom_concat(D, '/base.sh', Sh), atom_concat(D, '/look.sh', Look),
    atom_concat(D, '/cut.sh', Cut), atom_concat(D, '/kill.sh', Kill),
    fixture(Old, ['a(1, one). a(2, two). a(3, three). a(4, four).',
                  'b(X) :- a(X, _), X > 1.',
                  'n(1). n(2). n(3).']),
    fixture(New, ['a(1, one). a(2, zwei). a(4, four). a(5, five).',
                  'b(X) :- a(X, _), X > 2.',
                  ':- dynamic(h/1).']),
    fixture(Sh, ['c=$1; d=$2; s="$c --embed $d/base"; cp $d/old.pl $d/p.pl',
                 '$s query "forall(between(1, 40, I), ( J is I mod 7, assertz(f(I, J)) )), assertz(g(a)), assertz(g(b))"',
                 '$s query "retract(f(7, _)), retract(f(8, _))"',
                 '$s consult $d/p.pl',
                 '$s start m1 "between(1, 3000, X), X mod 100 =:= 0, assertz(g(m(X))), X >= 2900, a(Y, _), assertz(g(Y))"',
                 '$s query "forall(between(1, 127, I), ( atom_concat(mm, I, M), zigurat_call(\'cocolog::machine_open\', [M, main, suspended, int(0), note], _) ))"',
                 '$s --steps 400 step m1',
                 'cp $d/new.pl $d/p.pl']),
    look_script(Look), cut_script(Cut), kill_script(Kill),
    sh_join(['sh ', Sh, ' ', C, ' ', D, ' 2>&1 | tail -n 1'], Cmd),
    shell(Cmd, Said, _),
    check('the machine is suspended part way', Said, 'm1: suspended at 400 inference(s), 0 answer(s) this turn').

%% look.sh: what both drivers ask of a store, its predicates and its machines
%% each by its name, which is an index of its own. `ready ARGS...' runs ARGS over
%% a copy that nothing kills, for the dump and the predicates of before ($p.b,
%% $p.lb) and of after ($p.a, $p.la); `judge' asks the store $k and puts what
%% is wrong with it in $why, nothing when it is the one or the other
look_script(Path) :-
    fixture(Path,
            [ 'look="forall(member(H, [f(_, _), g(_), a(_, _), b(_), n(_)]), ( findall(H, catch(H, _, fail), L), writeq(L), nl )), forall(( between(1, 127, I), atom_concat(mm, I, N) ; member(N, [m1, m3]) ), ( zigurat_call(\'cocolog::machine_find\', [N], R), writeq([N|R]), nl )), nl"',
              'limit=$( command -v timeout > /dev/null && echo "timeout 60" )',
              'one() { $limit $c --embed $k "$@" 2>&1; }',
              'rows() { one query "$1$look" | grep "^\\[" > $2; }',
              'fresh() { rm -rf $k; cp -r $d/base $k; }',
              'ready() {',
              '  fresh; one dump $p.b > /dev/null; rows "" $p.lb',
              '  env CUT_REPORT=1 $preload $c --embed $k "$@" > $p.out 2> $p.n',
              '  one dump $p.a > /dev/null; rows "" $p.la; before=0; after=0; tried=0; bad=0; first=""',
              '}',
              'judge() {',
              '  rm -f $p.now $p.then; one dump $p.now > $p.said; x=$?',
              '  if cmp -s $p.now $p.b; then t=$p.lb; before=$((before + 1))',
              '  elif cmp -s $p.now $p.a; then t=$p.la; after=$((after + 1))',
              '  else t=$p.lb; why="$why neither dump (exit $x): $( tail -n 1 $p.said | cut -c1-200 );"; fi',
              '  rows "" $p.l; cmp -s $p.l $t || why="$why read by name: $( diff $p.l $t | head -n 2 | cut -c1-70 | tr "\\n" " " );"',
              '  one vacuum > /dev/null; one dump $p.then > /dev/null; cmp -s $p.now $p.then || why="$why a vacuum changed it;"',
              '  one query "assertz(later(1))" > /dev/null; rows "later(1), " $p.l; cmp -s $p.l $t || why="$why after a later write;"',
              '  tried=$((tried + 1))',
              '  [ -z "$why" ] || { bad=$((bad + 1)); [ -n "$first" ] || first="$at:$why"; }',
              '}' ]).

%% cut.sh COCOLOG PRELOAD DIR KIND CUTS: one kind of work, killed at CUTS of
%% the writes it makes without a journal; CUTS 0, killed and stopped at every
%% one it makes with it. Prints `whole' and how many stores were of the before
%% and of the after, or how many were neither and what the first said
cut_script(Path) :-
    fixture(Path,
            [ 'c=$1; preload="LD_PRELOAD=$2"; d=$3; kind=$4; cuts=$5; k=$d/k_$kind$cuts; p=$d/$kind$cuts; . $d/look.sh',
              'length="CUT_LENGTH=1"; if [ $cuts = 0 ]; then length=""; else preload="$preload ZIGURATIP_JOURNAL=0"; fi',
              'case $kind in',
              '  asserts) set -- query "assertz(f(1000, x)), retract(f(3, _)), assertz(g(new))" ;;',
              '  consult) set -- consult $d/p.pl ;;',
              '  forget)  set -- forget f 2 ;;',
              '  vacuum)  set -- vacuum ;;',
              '  turn)    set -- --steps 400 step m1 ;;',
              '  start)   set -- start m3 "true" ;;',
              '  page)    set -- query "format(atom(A), \'~*c\', [60000, 120]), assertz(g(A))"; preload="$preload $length" ;;',
              'esac',
              'ready "$@"; n=$( sed -n "s/^CUT count //p" $p.n )',
              '[ -n "$n" ] && [ "$n" -gt 0 ] || { echo "no writes counted: $( cat $p.n $p.out | head -c 300 )"; exit 0; }',
              'cut() {',
              '  fresh; why=""; how=$1; shift; at="write $i of $n, $how"; env CUT_N=$i $how $preload $c --embed $k "$@" > /dev/null 2>&1',
              '  [ $? = 137 ] || why=" it was not killed;"',
              '  judge',
              '}',
              'if [ $cuts = 0 ]; then',
              '  i=1; while [ $i -le $n ]; do',
              '    cut "CUT_HALF=$((i % 2))" "$@"; cut "CUT_STOP=$((i * 7919))" "$@"; cut "CUT_STOP=$((i * 104729))" "$@"; i=$((i + 1))',
              '  done',
              'else',
              '  step=$(( n / cuts | 1 )); i=$(( 1 + step / 2 )); while [ $i -le $n ]; do',
              '    if [ $((tried % 2)) = 0 ]; then cut "A=1" "$@"; else cut "CUT_HALF=1" "$@"; fi; i=$(( i + step ))',
              '  done',
              'fi',
              'if [ $bad = 0 ]; then echo "whole $before $after"; else echo "$bad of $tried broken; $first"; fi',
              'rm -rf $k' ]).

%% kill.sh COCOLOG DIR ROUNDS: consults of the changed file and of the first
%% one by turns, each killed after some milliseconds and the store judged at
%% once
kill_script(Path) :-
    fixture(Path,
            [ 'c=$1; d=$2; rounds=$3; preload=""; k=$d/k_any; p=$d/any; . $d/look.sh',
              'ready consult $d/p.pl; r=0',
              'while [ $r -lt $rounds ]; do',
              '  fresh; why=""; ms=$(( 2 + r % 40 )); at="round $r, killed at $ms ms"',
              '  $c --embed $k consult $d/p.pl > /dev/null 2>&1 & w=$!',
              '  sleep $( printf "0.%03d" $ms ); kill -9 $w 2> /dev/null; wait $w 2> /dev/null',
              '  judge; r=$((r + 1))',
              'done 2> /dev/null',
              'if [ $bad = 0 ]; then echo "whole $before $after"; else echo "$bad of $tried broken; $first"; fi',
              'rm -rf $k' ]).

%% KILLED AT A CHOSEN WRITE, the seven kinds of work side by side; then
%% without a journal
cuts(D) :-
    section('killed, and stopped with its machine, at every write'),
    (   shim(D, cut, Shim)
    ->  cuts_of(D, Shim, 0, ', killed or its machine stopped at every one of its writes'),
        section('without a journal, killed at a chosen write'),
        cuts_of(D, Shim, 30, ', cut at thirty of its writes')
    ;   true
    ).

cuts_of(D, Shim, Cuts, How) :-
    cocolog(C),
    Kinds = [asserts, consult, forget, vacuum, turn, start, page],
    findall(Part, ( member(K, Kinds),
                    sh_join(['sh ', D, '/cut.sh ', C, ' ', Shim, ' ', D, ' ', K, ' ', Cuts, ' > ', D, '/said_', K, ' 2>&1 & '], Part) ), Parts),
    sh_join(Parts, All), sh_join([All, 'wait'], Cmd),
    shell(Cmd, _, _, 1200000),
    forall(member(K, Kinds), cut_said(D, K, How)).

cut_said(D, Kind, How) :-
    sh_join(['cat ', D, '/said_', Kind], Cat),
    shell(Cat, Said, _),
    cut_what(Kind, What),
    sh_join([What, How, ': a store of the before or of the after each time'], Label),
    whole(Said, Before, After, Got),
    check(Label, Got, whole),
    (   Got == whole
    ->  sh_join(['...and both were met (', Before, ' before, ', After, ' after)'], Both),
        (   Kind == vacuum -> true
        ;   ( Before > 0, After > 0 -> Met = yes ; Met = no ), check(Both, Met, yes)
        )
    ;   true
    ).

cut_what(asserts, 'two asserts and a retract').
cut_what(consult, 'a consult that changes, drops and adds clauses').
cut_what(forget, 'a forget').
cut_what(vacuum, 'a vacuum').
cut_what(turn, 'a machine''s turn').
cut_what(start, 'a machine started').
cut_what(page, 'an assert that makes a page').

%% `whole B A' as whole and the two counts; anything else as it stands
whole(Said, Before, After, whole) :-
    atomic_list_concat([whole, B, A], ' ', Said),
    atom_number(B, Before), atom_number(A, After), !.
whole(Said, 0, 0, Said).

%% KILLED AT ANY MOMENT, with the shell's own kill
kills(D) :-
    section('killed at any moment'),
    cocolog(C),
    sh_join(['sh ', D, '/kill.sh ', C, ' ', D, ' 60'], Cmd),
    shell(Cmd, Said, _, 600000),
    whole(Said, Before, After, Got),
    check('sixty consults killed within 42 ms of their start: a store of the before or of the after each time', Got, whole),
    format("     (~w of before, ~w of after)~n", [Before, After]).

%% A DISK THAT REFUSES A COMMIT. full(on) fills it, full(off) makes room
refused_commits(D) :-
    section('a commit the disk refuses'),
    (   shim(D, cut, Shim) -> refused_commits(D, Shim) ; true ).

refused_commits(D, Shim) :-
    sh_join([D, '/full.pl'], Prog), sh_join([D, '/disk-is-full'], Full), sh_join([D, '/k_full'], K),
    fixture(Prog,
            [ 'full(on) :- getenv(\'CUT_FULL\', F), open(F, write, S), close(S).',
              'full(off) :- getenv(\'CUT_FULL\', F), delete_file(F).',
              'refused(A) :- catch(( zigurat_commit, A = stands ), _, A = refused).',
              'say(L) :- writeq(L), nl, flush_output.',
              'twice :- assertz(f(1)), outbox_put(mail, hello), full(on), refused(A), full(off), assertz(f(2)), refused(B), refused(C), say([A, B, C]).',
              'again :- assertz(g(1)), full(on), refused(A), full(off), zigurat_rollback, assertz(g(2)), refused(B), say([A, B]).',
              'killed :- assertz(h(1)), full(on), refused(A), full(off), say([A]), shell(\'kill -9 $PPID\').',
              'last :- assertz(i(1)), full(on), say([]).' ]),
    sh_join(['env LD_PRELOAD=', Shim, ' CUT_FULL=', Full], Env),
    full_run(Env, K, Prog, twice, Said1, X1),
    check('refused; and refused after it, with what was written since', Said1, '[refused,refused,refused]'),
    ( X1 =:= 0 -> R1 = kept ; R1 = refused ), check('     the process''s own commit with them', R1, refused),
    full_look(K, 'findall(X, catch(f(X), _, fail), L), writeq(L)', Kept1),
    check('     and nothing of it is in the store, no fact', Kept1, '[]'),
    cocolog(C0), sh_join([C0, ' --embed ', K, ' outbox'], Letters), shell(Letters, Letter, _),
    check('     and no letter', Letter, ''),
    full_run(Env, K, Prog, again, Said2, X2),
    check('rolled back, the next stands', Said2-X2, '[refused,stands]'-0),
    full_look(K, '( catch(g(2), _, fail) -> write(there) ; write(gone) )', Kept2),
    check('     and is there', Kept2, there),
    full_run(Env, K, Prog, killed, Said3, _),
    check('refused, and the process killed there', Said3, '[refused]'),
    full_look(K, '( catch(h(_), _, fail) -> write(there) ; write(gone) )', Kept3),
    check('     it has not come back', Kept3, gone),
    full_run(Env, K, Prog, last, _, X4), shl(['rm -f ', Full]),
    ( X4 =:= 0 -> R4 = kept ; R4 = refused ), check('refused at the end of a run, the run says so', R4, refused),
    full_look(K, '( catch(i(_), _, fail) -> write(there) ; write(gone) )', Kept4),
    check('     and it is not there', Kept4, gone),
    cocolog(C),
    sh_join(['printf "%s\\n" "assertz(t(1)), getenv(\'CUT_FULL\', F), open(F, write, S), close(S)." "getenv(\'CUT_FULL\', F), delete_file(F)." "assertz(t(2))." | ',
             Env, ' ', C, ' --embed ', K, ' 2>&1 | grep -c "commit failed"'], Top),
    shell(Top, Said5, _),
    check('at the toplevel one goal''s commit is refused', Said5, '1'),
    full_look(K, '( catch(t(2), _, fail) -> write(there) ; write(gone) )', Kept5),
    check('     and the next goals'' stand', Kept5, there).

full_run(Env, K, Prog, Goal, Said, Exit) :-
    cocolog(C),
    sh_join([Env, ' ', C, ' --embed ', K, ' run ', Prog, ' ', Goal, ' 2>/dev/null'], Cmd),
    shell(Cmd, Out, Exit, 60000),
    ( atomic_list_concat(Ls, '\n', Out), member(Said, Ls), sub_atom(Said, 0, 1, _, '[') -> true ; Said = Out ).

full_look(K, Goal, Said) :-
    cocolog(C),
    sh_join([C, ' --embed ', K, ' query "', Goal, ', nl" 2>/dev/null | head -n 1'], Cmd),
    shell(Cmd, Said, _, 60000).

%% A PROGRAM THAT LEAVES THE DIRECTORY ITS STORE WAS NAMED FROM
elsewhere(D) :-
    section('a program that leaves the directory its store was named from'),
    cocolog(C0), absolute_file_name(C0, C, [relative_to('.')]),
    sh_join([D, '/here'], Here), sh_join([D, '/there'], There),
    sh_join(['mkdir -p ', Here, ' ', There, ' && cd ', There, ' && ', C, ' --embed KB query "assertz(a(theirs))" > /dev/null 2>&1; cd ', Here, ' && ', C, ' --embed KB query "assertz(a(mine))" > /dev/null 2>&1; echo $?'], Made),
    shell(Made, M, _), check('two stores of one name', M, '0'),
    sh_join([D, '/leave.pl'], Prog),
    fixture(Prog,
            [ ':- use_module(library(thread)).',
              'leave :- working_directory(_, \'../there\').',
              'read :- leave, thread_create(( findall(X, a(X), L), writeq(L), nl ), T), thread_join(T, _).',
              'end :- leave, assertz(b(1)).',
              'killed :- leave, assertz(b(2)), zigurat_commit, shell(\'kill -9 $PPID\').' ]),
    from_here(C, Here, Prog, read, Said1),
    check('a thread made there reads the store that was opened', Said1, '[mine]'),
    from_here(C, Here, Prog, end, _), mark_of(Here, Mark2),
    check('ended, the store''s mark says that its files are whole', Mark2, whole),
    from_here(C, Here, Prog, killed, _), mark_of(Here, Mark3),
    check('killed after a commit, that its journal has what they do not', Mark3, 'JOURNAL'),
    sh_join(['cd ', Here, ' && ', C, ' --embed KB query "findall(X, b(X), L), writeq(L), nl" 2>/dev/null | head -n 1'], Look),
    shell(Look, Kept, _), check('     and the next one has both', Kept, '[1,2]').

from_here(C, Here, Prog, Goal, Said) :-
    sh_join(['cd ', Here, ' && ', C, ' --embed KB run ', Prog, ' ', Goal, ' 2>/dev/null | grep "^\\[" | head -n 1'], Cmd),
    shell(Cmd, Said, _, 60000).

mark_of(Here, Mark) :-
    sh_join(['head -c 7 ', Here, '/KB/byteorder.bin | tr -cd "A-Z"'], Cmd),
    shell(Cmd, Said, _),
    ( Said == 'JOURNAL' -> Mark = Said ; Mark = whole ).
