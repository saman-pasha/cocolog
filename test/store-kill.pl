%% A cocolog killed in the middle of its work leaves a store the next one
%% mends as it opens it (4.0.2, ZiguratIP 1.0.6).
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
%% What it checks, over one small store with dead rows, consulted clauses
%% and a suspended machine in it:
%%   - KILLED AT A CHOSEN WRITE (test/cut.c, a preload): asserts with a
%%     retract, a consult that changes, drops and adds clauses, a forget, a
%%     vacuum, a machine's turn and a machine started, each cut at a hundred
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
%%
%%     cocolog -s test/store-kill.pl        from the checkout root

:- use_module('test/prelude.pl').

main :-
    scratch(D),
    (   embedded(D)
    ->  base(D), cuts(D), kills(D)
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
%% its writes. Prints `whole' and how many stores were of the before and of
%% the after, or how many were neither and what the first said
cut_script(Path) :-
    fixture(Path,
            [ 'c=$1; preload="LD_PRELOAD=$2"; d=$3; kind=$4; cuts=$5; k=$d/k_$kind; p=$d/$kind; . $d/look.sh',
              'case $kind in',
              '  asserts) set -- query "assertz(f(1000, x)), retract(f(3, _)), assertz(g(new))" ;;',
              '  consult) set -- consult $d/p.pl ;;',
              '  forget)  set -- forget f 2 ;;',
              '  vacuum)  set -- vacuum ;;',
              '  turn)    set -- --steps 400 step m1 ;;',
              '  start)   set -- start m3 "true" ;;',
              '  page)    set -- query "format(atom(A), \'~*c\', [60000, 120]), assertz(g(A))"; preload="$preload CUT_LENGTH=1" ;;',
              'esac',
              'ready "$@"; n=$( sed -n "s/^CUT count //p" $p.n )',
              '[ -n "$n" ] && [ "$n" -gt 0 ] || { echo "no writes counted: $( cat $p.n $p.out | head -c 300 )"; exit 0; }',
              'step=$(( n / cuts | 1 )); i=$(( 1 + step / 2 ))',
              'while [ $i -le $n ]; do',
              '  fresh; why=""; at="write $i of $n"; half=""; [ $((tried % 2)) = 0 ] || half="CUT_HALF=1"',
              '  env CUT_N=$i $half $preload $c --embed $k "$@" > /dev/null 2>&1',
              '  [ $? = 137 ] || why=" it was not killed;"',
              '  judge; i=$(( i + step ))',
              'done',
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

%% KILLED AT A CHOSEN WRITE, the seven kinds of work side by side
cuts(D) :-
    section('killed at a chosen write, and the next cocolog asked'),
    (   shim(D, cut, Shim)
    ->  cocolog(C),
        Kinds = [asserts, consult, forget, vacuum, turn, start, page],
        findall(Part, ( member(K, Kinds),
                        sh_join(['sh ', D, '/cut.sh ', C, ' ', Shim, ' ', D, ' ', K, ' 100 > ', D, '/said_', K, ' 2>&1 & '], Part) ), Parts),
        sh_join(Parts, All), sh_join([All, 'wait'], Cmd),
        shell(Cmd, _, _, 1200000),
        forall(member(K, Kinds), cut_said(D, K))
    ;   true
    ).

cut_said(D, Kind) :-
    sh_join(['cat ', D, '/said_', Kind], Cat),
    shell(Cat, Said, _),
    cut_what(Kind, What),
    sh_join([What, ': a store of the before or of the after each time'], Label),
    whole(Said, Before, After, Got),
    check(Label, Got, whole),
    (   Got == whole
    ->  sh_join(['...and both were met (', Before, ' before, ', After, ' after)'], Both),
        (   Kind == vacuum -> true
        ;   ( Before > 0, After > 0 -> Met = yes ; Met = no ), check(Both, Met, yes)
        )
    ;   true
    ).

cut_what(asserts, 'two asserts and a retract, cut at a hundred of their writes').
cut_what(consult, 'a consult that changes, drops and adds clauses, cut at a hundred').
cut_what(forget, 'a forget, cut at a hundred').
cut_what(vacuum, 'a vacuum, cut at a hundred').
cut_what(turn, 'a machine''s turn, cut at a hundred').
cut_what(start, 'a machine started, cut at a hundred').
cut_what(page, 'an assert that makes a page, cut wherever a file grows or is cut back').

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
