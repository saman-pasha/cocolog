%% cocolog in a C program (4.9.0): client/cocolog.h, libcocolog.so and libcocolog.a.
%%
%% test/libcocolog.c is the program. It is built twice, over the shared library and
%% over the archive, and asked for one thing a run: the answers of a goal one at a
%% time, and what an error, a halt or a goal that does not read comes to; C functions
%% as predicates, and the calls refused inside one; every goal of a list stopped at
%% every budget of inferences and gone on with, in place and from its text in
%% another engine, to one run's answers and inferences; a halt in a file being read,
%% which is not the process's end; a store, its commit refused, a query frozen in one
%% process and finished in another; calls out of their order and on another thread;
%% three engines on three threads that load the same files; a program whose locale
%% writes 1,5; a search past its stack's limit; and where the libraries are not
%% found.
%%
%% And what the library shows is the header's names and a loadable module's.
%%
%%     cocolog -s test/libcocolog.pl      from the checkout root
%%
%% It links the library first (`make lib'), out of the objects the binary was linked
%% from: seconds, and never one an earlier build left.
:- use_module('test/prelude.pl').

main :-
    (   shl_atom(['uname -s'], 'Darwin') -> skip('(on a Mac the library is linked and not tested yet: make lib)')
    ;   \+ exists_file('.libs/cocolog.o') -> skip('(no objects to link the library from -- make)')
    ;   shell('make -s lib 2>&1', Said, X, 300000), X =\= 0 -> check('make lib', X-Said, 0-''), checks_done
    ;   checks
    ).

checks :-
    scratch(D),
    shows,
    CC = 'tools/cc/cc',
    sh_join([D, '/host'], H),
    sh_join([CC, ' -O3 -Wall -Wextra -Iclient test/libcocolog.c -o ', H, ' -L. -lcocolog -lpthread -ldl -Wl,-rpath,"$PWD" 2>&1'], Build),
    shell(Build, Said, X, 120000), check('the program compiles, with no warning, and links the shared library', X-Said, 0-''),
    ( X == 0 -> runs(D, H, 'over libcocolog.so', ''), alone(D, CC) ; true ),
    (   exists_file('libcocolog.a')
    ->  sh_join([D, '/hosta'], HA), archive_libs(Libs),
        sh_join(['tools/cc/cxx -O3 -x c -Iclient test/libcocolog.c -x none libcocolog.a -rdynamic -o ', HA, ' ', Libs, ' 2>&1'], BuildA),
        shell(BuildA, SaidA, XA, 120000), check('and the archive, beside names the interpreter has too', XA-SaidA, 0-''),
        ( XA == 0 -> runs(D, HA, 'over libcocolog.a', '"$PWD"') ; true )
    ;   format("   (skipped: no libcocolog.a)~n", [])
    ),
    shl(['rm -rf ', D]),
    checks_done.

%% what the archive's program links beside it: as the binary's own link has it
archive_libs(Libs) :-
    ( getenv('ZIGURATIP', Z), Z \== '' -> true ; getenv('HOME', Home), atom_concat(Home, '/ZiguratIP', Z) ),
    ( sh_exit('nm libcocolog.a 2>/dev/null | grep -q " U SSL_new"', 0) -> S = '-lssl -lcrypto ' ; S = '' ),
    ( sh_exit('nm -C libcocolog.a 2>/dev/null | grep -q " U Zigurat::"', 0) -> sh_join(['-L', Z, '/home/lib -lCore -lStreamIO -Wl,-rpath,', Z, '/home/lib '], E) ; E = '' ),
    sh_join([E, S, '-lm -lpthread -ldl'], Libs).

%% THE LIBRARY SHOWS WHAT THE HEADER AND lib/sdk.cicili NAME, all of it, and nothing
%% else: the interpreter has a `usage' and an `opts', and so may a program
shows :-
    section('what the library shows'),
    shl_atom(['nm -D --defined-only libcocolog.so | awk "{print \\$3}" | grep -v "^cocolog_\\|^coco_m_\\|^coco_g_foreign_\\|^coco_module_register$\\|^coco_child_env$" | head -3 | tr "\\n" " "'], Others),
    check('no name of its own beside them', Others, ''),
    shl_atom(['nm -D --defined-only libcocolog.so | awk "{print \\$3}" | sort > /tmp/coco_shows_$$; ',
              '{ grep -o "cocolog_[a-z_]*(" client/cocolog.h | tr -d "("; grep -o "^(decl) (func [a-z_0-9]*" lib/sdk.cicili | sed "s/.* //"; grep -o "coco_m_[a-z_]*(" client/cocolog.h | tr -d "("; } | sort -u | comm -23 - /tmp/coco_shows_$$ | tr "\\n" " "; rm -f /tmp/coco_shows_$$'], Missing),
    check('and each of theirs', Missing, '').

%% LIB is where the archive's program is told the libraries are: it stands beside none
runs(D, H, How, Lib) :-
    nb_setval(host_library, Lib),
    sh_join(['a C program ', How], T), section(T),
    says(H, answers, D, Ls1),
    check('a goal''s answers, one a call; an error, a halt, a goal that does not read; an engine of its own', Ls1,
          [ '1 4', 'X=1 | X=''A b'' | X=[115] | no', 'X=1 Y=a | X=2 Y=b last | no',
            '-1 //2: Arithmetic: evaluation error: `zero_divisor'' [error(evaluation_error(zero_divisor),context((/)/2,_))]',
            '-1 Unknown message: mine(1) [mine(1)]', unread, 'halt(3)', 'X=after last | no', 'L=[] N=0 last | no',
            'X=1 | X=2 last | no', 'last | no', '-1', 'E=existence_error(procedure,p/1) last | no' ]),
    says(H, predicates, D, Ls2),
    check('a C function as a predicate, and what it may not call', Ls2,
          [ 'X=42 last | no', no, 'E=type_error(integer,foo) last | no',
            '-1 Unknown procedure: c_late/1 [error(existence_error(procedure,c_late/1),_)]',
            'refused inside: -3 -3 -3 -3', '3 calls; mine: 7 9' ]),
    says(H, budgets, D, Ls3), check('stopped at every budget and gone on with: one run''s answers and inferences', Ls3, ['0 differ, stopped']),
    says(H, elsewhere, D, Ls4), check('and from its text, in another engine at each stop', Ls4, ['0 differ, stopped']),
    halts(D, H), store(D, H),
    says(H, order, D, Ls5),
    check('what is out of its order', Ls5,
          [ 'on another thread: 1', 'a second query: a query is open: an engine has one at a time', 'a program: -3', 'closed with a query open: 1' ]),
    sh_join([D, '/same'], Same),
    sh_join(['mkdir -p ', Same, '; i=0; while [ $i -lt 200 ]; do echo "s$i(one)." > ', Same, '/s$i.pl; i=$((i+1)); done'], Mk), shl([Mk]),
    says(H, threads, Same, Ls6), check('three engines on three threads load the same two hundred files', Ls6, ['0 wrong']),
    locale(D, H),
    says(H, memory, D, Ls70),
    %% what the stacks held is the error's context (5.3.0), its numbers this machine's
    findall(L7, ( member(L70, Ls70), re_replace_atom('stack_overflow[{][^}]*[}]', 'stack_overflow', L70, L7) ), Ls7),
    check('a search past its stack''s limit is an error, and the engine goes on', Ls7,
          [ 'E=resource_error(stack) last | no', '-1 Stack limit (7.6Mb) exceeded [error(resource_error(stack),stack_overflow)]', 'X=after last | no' ]),
    says(H, nowhere, D, Ls8), check('no library/ and lib/swipl/ where it is told to look', Ls8, ['refused: names it']).

%% A HALT IN A FILE BEING READ ends that read and not the process, whichever goal of
%% the file's makes it and whoever asked for the file; and no catch/3 takes it
halts(D, H) :-
    forall(member(F-L, [ directive-':- halt.', condition-':- if(halt(4)).', later-':- initialization(halt(5)).',
                         now-':- initialization(halt(6), now).', main-':- initialization(main, main).\nmain :- halt(7).' ]),
           ( sh_join([D, '/', F, '.pl'], P), fixture(P, ['before(1).', L, 'after(1).']) )),
    sh_join([D, '/module.pl'], M), fixture(M, [':- module(hm, [hm/1]).', 'hm(1).', ':- halt(8).']),
    says(H, halts, D, Ls),
    check('a halt in a file being read', Ls,
          [ 'directive 3(0) halt(0)', 'X=1 last | no', 'condition 3(4) halt(4)', 'X=1 last | no', 'later 3(5) halt(5)', 'X=1 last | no',
            'now 3(6) halt(6)', 'X=1 last | no', 'main 3(7) halt(7)', 'X=1 last | no', 'halt(8)', 'halt(8)' ]).

store(D, H) :-
    (   format(atom(Args), '--embed ~w/probe query true >/dev/null 2>&1', [D]), cocolog_run(Args, _, 0)
    ->  shl(['rm -rf ', D, '/a ', D, '/b ', D, '/frozen']),
        says(H, store, D, Ls1),
        check('a store: committed, rolled back, refused where another session was first, and one a process', Ls1,
              [ 'last | no', 'commit 1', 'last | no', 'rollback 1', 'X=1 last | no', 'last | no', 'X=1 last | no', 'last | no', 'commit 1',
                'last | no', 'commit -1, another session was first', 'rollback 1', 'another store: refused' ]),
        says(H, thawed, D, Ls2),
        check('a query of it finished in another process', Ls2,
              [ '2 3 | cut in half: refused | this is no query that cocolog_freeze wrote', 'X=1 | X=2 | X=3 last | no' ]),
        says(H, owner, D, Ls3), check('an engine over it is its opener''s thread''s', Ls3, ['over a store, on another thread: -3']),
        cocolog(C), shl_atom([C, ' --embed ', D, '/a query "e(X)" 2>&1 | head -n 1'], W),
        check('and the command finds what it committed', W, '  1. e(1)')
    ;   format("   (skipped: a store -- this build carries none)~n", [])
    ).

%% 1.5 IS 1.5 WHATEVER THE PROGRAM'S LOCALE WRITES, in a thread the goal starts too, and
%% a C function called back is in the program's own
locale(D, H) :-
    (   sh_join([D, '/loc'], L), sh_join(['mkdir -p ', L, ' && localedef -i de_DE -f UTF-8 ', L, '/de_DE.UTF-8 >/dev/null 2>&1'], Mk), sh_exit(Mk, 0)
    ->  sh_join(['env LOCPATH=', L, ' ', H], HL), says(HL, locale, D, Ls),
        check('a program in a German locale', Ls,
              [ 'X=2.75 last | no', 'A=''1.50'' N=2.5 last | no', 'X=_ S=true last | no', 'P=''1,5'' last | no', 'and here 1,5' ])
    ;   format("   (skipped: a German locale -- localedef makes none here)~n", [])
    ).

%% A PROGRAM THAT OPENS THE LIBRARY FOR ITSELF ALONE, and a module's object that looks
%% for the interpreter's functions in what is global
alone(D, CC) :-
    section('a plugin''s way: dlopen, RTLD_LOCAL'),
    sh_join([D, '/plug.c'], P), sh_join([D, '/plug'], X),
    fixture(P, [ '#include <cocolog.h>', '#include <dlfcn.h>', '#include <stdio.h>',
                 'int main(void) { char err[500]; void *h = dlopen("./libcocolog.so", RTLD_NOW | RTLD_LOCAL);',
                 '  cocolog *(*open_)(const cocolog_options *, char *, size_t) = (cocolog *(*)(const cocolog_options *, char *, size_t)) dlsym(h, "cocolog_open");',
                 '  cocolog_query *(*ask)(cocolog *, const char *) = (cocolog_query *(*)(cocolog *, const char *)) dlsym(h, "cocolog_query_open");',
                 '  int (*next)(cocolog_query *, uint64_t) = (int (*)(cocolog_query *, uint64_t)) dlsym(h, "cocolog_next");',
                 '  cocolog *c = open_(NULL, err, sizeof err); if (!c) { puts(err); return 1; }',
                 '  printf("%d\\n", next(ask(c, "open(''/dev/null'', read, S), close(S)"), 0)); return 0; }' ]),
    sh_join([CC, ' -O3 -Iclient ', P, ' -o ', X, ' -ldl 2>&1 && ', X, ' 2>&1'], Cmd), shell(Cmd, Said, _, 60000),
    check('a goal that loads library(stream)', Said, '1').

%% the lines the program says of WORD, each thing that is a run's own made plain
says(H, Word, D, Ls) :-
    nb_getval(host_library, Lib),
    sh_join([H, ' ', Word, ' ', D, ' ', Lib, ' 2>', D, '/host.err'], Cmd), shell(Cmd, Out, X, 200000),
    ( Out == '' -> Ls0 = [] ; atomic_list_concat(Ls0, '\n', Out) ),
    ( X =:= 0 -> Ls1 = Ls0 ; append(Ls0, [exit(X)], Ls1) ),
    maplist(plain, Ls1, Ls).

plain(L, P) :-
    (   \+ atom(L) -> P = L
    ;   sub_atom(L, 0, _, _, 'not read: ') -> P = unread
    ;   var_names(L, P)
    ).
%% _G17 and its like, `_'
var_names(L, P) :-
    (   sub_atom(L, B, 2, A, '_G')
    ->  sub_atom(L, 0, B, _, Pre), sub_atom(L, _, A, 0, Rest), atom_codes(Rest, Cs), digits_off(Cs, Cs1), atom_codes(Rest1, Cs1),
        var_names(Rest1, P1), atomic_list_concat([Pre, '_', P1], P)
    ;   P = L
    ).
digits_off([C|Cs], Out) :- C >= 0'0, C =< 0'9, !, digits_off(Cs, Out).
digits_off(Cs, Cs).
